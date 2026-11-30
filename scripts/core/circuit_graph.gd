class_name CircuitGraph
extends RefCounted

## 电路模型（03-design §2.1/§2.2）：元件、端口、导线的增删查与 JSON 序列化。
## 只负责数据与校验；求值归 T-003，UI/存盘路径归 Editor/Persistence。
##
## 对外约定：
## - 修改类方法返回空字符串表示成功，非空字符串为可展示的失败原因（不抛异常）。
## - connect_ports() 返回 {ok, wire_id, error}。
## - 查询类 get_component()/get_components()/get_wire()/get_wires() 返回副本；
##   外部修改返回值不会改变内部图，写操作只能经本类公开方法。
## - from_dict() 先在临时结构上完整校验，全部通过才替换当前图；失败不污染原状态。
## - 反序列化只接受白名单字段与类型，未知字段忽略；高版本 / 未知类型 / 重复 id /
##   非法方向 / 同一输入端口多入线一律拒绝并给出原因。

const SCHEMA_VERSION: int = 1
const DOCUMENT_KIND: String = "circuit"
const NAME_MAX_LENGTH: int = 40
const AUTHOR_MAX_LENGTH: int = 24
## 元件备注（T-035 / AC-004-7）：可选、默认空、长度受限、拒绝控制字符。
const NOTE_MAX_LENGTH: int = 40
## 元件名称（T-045 / AC-002-22 / AC-004-8）：可选、≤24、拒绝控制字符；允许为空（不显示）。
const COMPONENT_NAME_MAX_LENGTH: int = 24
## 新建元件的默认名称前缀（03-design §6.2 类型标签）。
## 同类型序号 = 现有该类型默认名 `^CODE_\d+$` 的最大序号 + 1；删除后不回收。
const DEFAULT_NAME_CODES: Dictionary = {
	"input_switch": "SW",
	"output_lamp": "LAMP",
	"and_gate": "AND",
	"or_gate": "OR",
	"not_gate": "NOT",
	"xor_gate": "XOR",
}
## 默认名称序号上限（6 位十进制）。超出的 `CODE_n` 视为普通自定义名，不更新缓存；
## 递增饱和到上限，避免 int 溢出产生负数（T-045 G3 P2-1）。
const NAME_SEQUENCE_MAX: int = 999999
const NAME_SEQUENCE_MAX_DIGITS: int = 6
## 元件旋转四态（T-035 / AC-002-19 / D-026）：只允许 0/90/180/270。
const ROTATION_VALUES: Array[int] = [0, 90, 180, 270]
## 元件占位（T-020 / 03-design §6.2）：64×64 元件在 32px 网格上占 2×2 格，
## pos 是左上角格坐标。只做占位查询，不强制 add_component/from_dict 拒绝重叠：
## 关卡预置与旧存档允许固定元件占位，编辑器的放置/移动由 Canvas 层调用本类校验。
const COMPONENT_FOOTPRINT: Vector2i = Vector2i(2, 2)
## 名称/作者名中不允许出现的字符（控制字符另行按码点判断）。
const ILLEGAL_NAME_CHARS: String = "/\\:*?\"<>|"

const ComponentRegistryScript = preload("res://scripts/core/component_registry.gd")
const WireScript = preload("res://scripts/core/wire.gd")
const PortScript = preload("res://scripts/core/port.gd")

var id: String = ""
var name: String = ""
var author: String = ""
var created_at: String = ""
var updated_at: String = ""

## id -> {id, type, pos: Vector2i, rotation: int, state: bool}
var _components: Dictionary = {}
## id -> Wire
var _wires: Dictionary = {}
## 默认名称序号缓存：type -> 已用最大序号（T-045）。
## `from_dict` 一次性扫描初始化；add O(1) 递增；删除不回收；重命名到 `CODE_n` 时抬升。
var _name_sequences: Dictionary = {}


func _init(doc_id: String = "", doc_name: String = "", doc_author: String = "") -> void:
	id = doc_id
	name = doc_name
	author = doc_author
	var now: String = _now_iso()
	created_at = now
	updated_at = now


# ---------------------------------------------------------------------------
# 元数据与名称校验（AC-004-6 数据层）
# ---------------------------------------------------------------------------

static func validate_name(value: String) -> String:
	return _validate_display_text(value, "名称", NAME_MAX_LENGTH)


static func validate_author(value: String) -> String:
	return _validate_display_text(value, "作者名", AUTHOR_MAX_LENGTH)


## 备注只限长度与控制字符（T-035 / AC-004-7）；允许中文、空格与常见标点。
static func validate_note(value: String) -> String:
	if value.length() > NOTE_MAX_LENGTH:
		return "备注超过最大长度 %d（实际 %d）" % [NOTE_MAX_LENGTH, value.length()]
	for index in range(value.length()):
		var code: int = value.unicode_at(index)
		if code < 32 or code == 127:
			return "备注含控制字符（第 %d 个字符，U+%04X）" % [index, code]
	return ""


## 元件名称只限长度与控制字符（T-045 / AC-004-8）；允许中文、空格与常见标点，空串合法。
static func validate_component_name(value: String) -> String:
	if value.length() > COMPONENT_NAME_MAX_LENGTH:
		return "元件名称超过最大长度 %d（实际 %d）" % [COMPONENT_NAME_MAX_LENGTH, value.length()]
	for index in range(value.length()):
		var code: int = value.unicode_at(index)
		if code < 32 or code == 127:
			return "元件名称含控制字符（第 %d 个字符，U+%04X）" % [index, code]
	return ""


## 类型 → 默认名称前缀（SW/LAMP/AND/OR/NOT/XOR）；未知类型返回空串。
static func default_component_name_code(component_type: String) -> String:
	return String(DEFAULT_NAME_CODES.get(component_type, ""))


## 解析 `CODE_<digits>` 名称对应的类型与序号；不匹配返回空字典。
static func _name_sequence_entry(candidate: String) -> Dictionary:
	for component_type in DEFAULT_NAME_CODES:
		var prefix: String = String(DEFAULT_NAME_CODES[component_type]) + "_"
		var sequence: int = _default_sequence_number(candidate, prefix)
		if sequence >= 0:
			return {"type": component_type, "sequence": sequence}
	return {}


## 把名称对应的类型序号缓存至少抬到该名称的序号（重命名/显式名称时调用）。
static func _raise_sequence_in(sequences: Dictionary, candidate: String) -> void:
	var entry: Dictionary = _name_sequence_entry(candidate)
	if entry.is_empty():
		return
	var component_type: String = String(entry["type"])
	var sequence: int = int(entry["sequence"])
	if sequence > int(sequences.get(component_type, 0)):
		sequences[component_type] = sequence


## 从缓存取下一个默认名称并 O(1) 递增；删除后不回收序号，+1 饱和到 NAME_SEQUENCE_MAX。
static func _take_next_name_in(sequences: Dictionary, component_type: String) -> String:
	var code: String = default_component_name_code(component_type)
	if code == "":
		return ""
	var next_sequence: int = mini(
		int(sequences.get(component_type, 0)) + 1, NAME_SEQUENCE_MAX
	)
	sequences[component_type] = next_sequence
	return "%s_%d" % [code, next_sequence]


## 实例侧：取下一个默认名称并更新本图序号缓存。
func _next_default_name(component_type: String) -> String:
	return _take_next_name_in(_name_sequences, component_type)


## 实例侧：重命名/显式名称后抬升对应类型序号缓存。
func _raise_name_sequence(candidate: String) -> void:
	_raise_sequence_in(_name_sequences, candidate)


## `CODE_<digits>` 的序号；不匹配、非数字后缀或超过 6 位十进制返回 -1（视为自定义名）。
static func _default_sequence_number(candidate: String, prefix: String) -> int:
	if not candidate.begins_with(prefix):
		return -1
	var suffix: String = candidate.substr(prefix.length())
	if suffix == "" or suffix.length() > NAME_SEQUENCE_MAX_DIGITS:
		return -1
	for index in range(suffix.length()):
		if not "0123456789".contains(suffix[index]):
			return -1
	return int(suffix)


static func is_valid_rotation(value: int) -> bool:
	return ROTATION_VALUES.has(value)


static func _validate_display_text(value: String, label: String, max_length: int) -> String:
	if value.length() > max_length:
		return "%s超过最大长度 %d（实际 %d）" % [label, max_length, value.length()]
	for index in range(value.length()):
		var code: int = value.unicode_at(index)
		if code < 32 or code == 127:
			return "%s含控制字符（第 %d 个字符，U+%04X）" % [label, index, code]
		var character: String = value[index]
		if ILLEGAL_NAME_CHARS.contains(character):
			return "%s含非法字符「%s」（第 %d 个字符）" % [label, character, index]
	return ""


func validate_metadata() -> String:
	var name_error: String = validate_name(name)
	if name_error != "":
		return name_error
	return validate_author(author)


func set_name(new_name: String) -> String:
	var error: String = validate_name(new_name)
	if error != "":
		return error
	name = new_name
	return ""


func set_author(new_author: String) -> String:
	var error: String = validate_author(new_author)
	if error != "":
		return error
	author = new_author
	return ""


# ---------------------------------------------------------------------------
# 元件
# ---------------------------------------------------------------------------

func add_component(
	component_id: String,
	component_type: String,
	pos: Variant,
	rotation: int = 0,
	state: bool = false,
	component_name: String = ""
) -> String:
	if component_id == "":
		return "元件 id 不能为空"
	if _components.has(component_id):
		return "元件 id 重复：%s" % component_id
	if ComponentRegistryScript.get_def(component_type) == null:
		return "未知元件类型：%s" % component_type
	if not is_valid_rotation(rotation):
		return "rotation 必须是 0/90/180/270（实际 %d）" % rotation
	var grid_pos: Variant = _coerce_grid_pos(pos)
	if grid_pos == null:
		return "pos 必须是网格整数坐标"
	# 名称（T-045 / AC-002-22）：显式名称优先（关卡 label 经 level_runner 传入）；
	# 未提供时按类型从序号缓存 O(1) 取 `CODE_n`；显式 `CODE_n` 会把对应类型缓存抬到 n。
	var resolved_name: String = component_name
	if resolved_name == "":
		resolved_name = _next_default_name(component_type)
	else:
		var component_name_error: String = validate_component_name(resolved_name)
		if component_name_error != "":
			return component_name_error
		_raise_name_sequence(resolved_name)
	_components[component_id] = {
		"id": component_id,
		"type": component_type,
		"pos": grid_pos,
		"rotation": rotation,
		"state": state,
		"note": "",
		"name": resolved_name,
	}
	return ""


func remove_component(component_id: String) -> String:
	if not _components.has(component_id):
		return "元件不存在：%s" % component_id
	_components.erase(component_id)
	for wire_id in _wires.keys():
		var wire = _wires[wire_id]
		if wire.from_component == component_id or wire.to_component == component_id:
			_wires.erase(wire_id)
	return ""


## 移动元件到新的网格坐标（T-005 画布拖动）。成功返回 ""，失败返回原因。
## 只改位置，不动端口/导线拓扑；导线由视图按端口位置实时重算。
func move_component(component_id: String, pos: Variant) -> String:
	if not _components.has(component_id):
		return "元件不存在：%s" % component_id
	var grid_pos: Variant = _coerce_grid_pos(pos)
	if grid_pos == null:
		return "pos 必须是网格整数坐标"
	var component: Dictionary = _components[component_id]
	component["pos"] = grid_pos
	return ""


## 设置可保存状态的元件（目前为 input_switch）的开/关状态。
## 成功返回 true；元件不存在、类型不可保存状态或参数非法返回 false（不做部分修改）。
func set_component_state(component_id: String, state: Variant) -> bool:
	if typeof(state) != TYPE_BOOL:
		return false
	if not _components.has(component_id):
		return false
	var component: Dictionary = _components[component_id]
	var definition: Variant = ComponentRegistryScript.get_def(component["type"])
	if definition == null or not definition.stateful:
		return false
	component["state"] = bool(state)
	return true


## 写入元件备注（T-035 / AC-004-7）；成功返回 ""，校验失败返回原因且不修改原值。
func set_component_note(component_id: String, note: String) -> String:
	if not _components.has(component_id):
		return "元件不存在：%s" % component_id
	var note_error: String = validate_note(note)
	if note_error != "":
		return note_error
	var component: Dictionary = _components[component_id]
	component["note"] = note
	return ""


## 写入元件名称（T-045 / AC-002-22 / AC-004-8）；空串合法（不显示），重名不自动改。
## 成功返回 ""，校验失败返回原因且不修改原值。
func set_component_name(component_id: String, name_value: String) -> String:
	if not _components.has(component_id):
		return "元件不存在：%s" % component_id
	var name_error: String = validate_component_name(name_value)
	if name_error != "":
		return name_error
	var component: Dictionary = _components[component_id]
	component["name"] = name_value
	# 重命名为 `CODE_n` 时把该类型缓存至少抬到 n，避免后续默认名与之重复（T-045）。
	_raise_name_sequence(name_value)
	return ""


## 设置元件旋转（T-035 / AC-002-19 / D-026）：只接受 0/90/180/270。
## 成功返回 ""，元件不存在或角度非法返回原因且不修改原值。
func set_component_rotation(component_id: String, rotation: int) -> String:
	if not _components.has(component_id):
		return "元件不存在：%s" % component_id
	if not is_valid_rotation(rotation):
		return "rotation 必须是 0/90/180/270（实际 %d）" % rotation
	var component: Dictionary = _components[component_id]
	component["rotation"] = rotation
	return ""


func has_component(component_id: String) -> bool:
	return _components.has(component_id)


## 返回副本；不存在返回 null。
func get_component(component_id: String) -> Variant:
	if not _components.has(component_id):
		return null
	var component: Dictionary = _components[component_id]
	return component.duplicate(true)


## 按 id 排序返回副本，保证序列化与遍历确定性。
func get_components() -> Array:
	var result: Array = []
	var ids: Array = _components.keys()
	ids.sort()
	for component_id in ids:
		result.append((_components[component_id] as Dictionary).duplicate(true))
	return result


func get_component_count() -> int:
	return _components.size()


# ---------------------------------------------------------------------------
# 占位查询（T-020 / AC-002-1「元件不重叠」）
# ---------------------------------------------------------------------------

## 元件覆盖的 2×2 网格单元；元件不存在返回空数组。
func get_component_cells(component_id: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if not _components.has(component_id):
		return cells
	var grid_pos: Vector2i = _components[component_id]["pos"]
	for dx in range(COMPONENT_FOOTPRINT.x):
		for dy in range(COMPONENT_FOOTPRINT.y):
			cells.append(grid_pos + Vector2i(dx, dy))
	return cells


## 该网格单元是否被任一元件（可排除 ignore_component_id 自身）占据。
func is_cell_occupied(cell: Vector2i, ignore_component_id: String = "") -> bool:
	for component_id in _components:
		if String(component_id) == ignore_component_id:
			continue
		var grid_pos: Vector2i = _components[component_id]["pos"]
		if (
			cell.x >= grid_pos.x and cell.x < grid_pos.x + COMPONENT_FOOTPRINT.x
			and cell.y >= grid_pos.y and cell.y < grid_pos.y + COMPONENT_FOOTPRINT.y
		):
			return true
	return false


## 以 pos 为左上角放置 2×2 元件是否与已有元件重叠；ignore_component_id 用于移动自身。
func can_place_at(pos: Vector2i, ignore_component_id: String = "") -> bool:
	for dx in range(COMPONENT_FOOTPRINT.x):
		for dy in range(COMPONENT_FOOTPRINT.y):
			if is_cell_occupied(pos + Vector2i(dx, dy), ignore_component_id):
				return false
	return true


# ---------------------------------------------------------------------------
# 导线
# ---------------------------------------------------------------------------

## 连接输出端口到输入端口。成功：{ok:true, wire_id, error:""}；
## 失败：{ok:false, wire_id:"", error:"原因"}。
func connect_ports(
	from_component: String,
	from_port: String,
	to_component: String,
	to_port: String,
	wire_id: String = ""
) -> Dictionary:
	var error: String = _validate_endpoint_in(
		_components, from_component, from_port, PortScript.Direction.OUTPUT
	)
	if error != "":
		return _connection_failure(error)
	error = _validate_endpoint_in(
		_components, to_component, to_port, PortScript.Direction.INPUT
	)
	if error != "":
		return _connection_failure(error)
	if wire_id == "":
		wire_id = _next_wire_id()
	elif _wires.has(wire_id):
		return _connection_failure("导线 id 重复：%s" % wire_id)
	for existing_id in _wires.keys():
		var existing = _wires[existing_id]
		if existing.connects_input(to_component, to_port):
			return _connection_failure(
				"输入端口 %s.%s 已有入线（%s），拒绝重复连接"
				% [to_component, to_port, existing_id]
			)
	_wires[wire_id] = WireScript.new(wire_id, from_component, from_port, to_component, to_port)
	return {"ok": true, "wire_id": wire_id, "error": ""}


func disconnect_ports(
	from_component: String,
	from_port: String,
	to_component: String,
	to_port: String
) -> String:
	for wire_id in _wires.keys():
		var wire = _wires[wire_id]
		if (
			wire.from_component == from_component
			and wire.from_port == from_port
			and wire.to_component == to_component
			and wire.to_port == to_port
		):
			_wires.erase(wire_id)
			return ""
	return "未找到匹配导线：%s.%s -> %s.%s" % [from_component, from_port, to_component, to_port]


func remove_wire(wire_id: String) -> String:
	if not _wires.has(wire_id):
		return "导线不存在：%s" % wire_id
	_wires.erase(wire_id)
	return ""


## 设置导线弯折点（T-025 / T-028 / AC-002-12、AC-002-15）。
## waypoints 为整数像素坐标（Vector2i 或整数 Vector2），不要求 32px 网格；
## 空数组表示恢复默认三段路由。成功返回 ""，失败返回原因且不修改原导线。
func set_wire_waypoints(wire_id: String, waypoints: Array) -> String:
	if not _wires.has(wire_id):
		return "导线不存在：%s" % wire_id
	var coerced: Array[Vector2i] = []
	for index in range(waypoints.size()):
		var grid_point: Variant = _coerce_grid_pos(waypoints[index])
		if grid_point == null:
			return "导线 %s 的 waypoints[%d] 必须是整数像素坐标" % [wire_id, index]
		coerced.append(grid_point)
	_wires[wire_id].waypoints = coerced
	return ""


func has_wire(wire_id: String) -> bool:
	return _wires.has(wire_id)


## 返回 Wire 副本；不存在返回 null。修改返回值不会影响内部图，
## 导线拓扑只能经 connect_ports() / disconnect_ports() / remove_wire() / from_dict() 改变。
func get_wire(wire_id: String) -> Variant:
	var wire: Variant = _wires.get(wire_id, null)
	if wire == null:
		return null
	return wire.duplicate()


## 按 id 排序返回 Wire 副本，保证序列化确定性；修改返回值不影响内部图。
func get_wires() -> Array:
	var result: Array = []
	var wire_ids: Array = _wires.keys()
	wire_ids.sort()
	for wire_id in wire_ids:
		result.append(_wires[wire_id].duplicate())
	return result


func get_wire_count() -> int:
	return _wires.size()


# ---------------------------------------------------------------------------
# 序列化
# ---------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var metadata_error: String = validate_metadata()
	if metadata_error != "":
		push_error("CircuitGraph.to_dict 拒绝序列化：%s" % metadata_error)
		return {}

	var component_dicts: Array = []
	var component_ids: Array = _components.keys()
	component_ids.sort()
	for component_id in component_ids:
		component_dicts.append(_component_to_dict(_components[component_id]))

	var wire_dicts: Array = []
	var wire_ids: Array = _wires.keys()
	wire_ids.sort()
	for wire_id in wire_ids:
		wire_dicts.append(_wires[wire_id].to_dict())

	return {
		"schema_version": SCHEMA_VERSION,
		"kind": DOCUMENT_KIND,
		"id": id,
		"name": name,
		"author": author,
		"created_at": created_at,
		"updated_at": updated_at,
		"components": component_dicts,
		"wires": wire_dicts,
	}


## 校验并载入；成功返回 ""，失败返回原因且保持当前图不变。
func from_dict(data: Variant) -> String:
	if typeof(data) != TYPE_DICTIONARY:
		return "电路文档必须是 JSON 对象"
	var document: Dictionary = data

	if not document.has("schema_version"):
		return "缺少字段 schema_version"
	var version_value: Variant = document["schema_version"]
	if not _is_integral_number(version_value):
		return "schema_version 必须是整数"
	var version: int = int(version_value)
	if version < 1:
		return "schema_version 必须大于等于 1（实际 %d）" % version
	if version > SCHEMA_VERSION:
		return "schema_version %d 高于当前支持版本 %d，拒绝读取" % [version, SCHEMA_VERSION]

	if not document.has("kind"):
		return "缺少字段 kind"
	if typeof(document["kind"]) != TYPE_STRING:
		return "kind 必须是字符串"
	var document_kind: String = document["kind"]
	if document_kind != DOCUMENT_KIND:
		return "kind 必须为 \"%s\"（实际 \"%s\"）" % [DOCUMENT_KIND, document_kind]

	var id_field: Array = _read_string(document, "id", "文档")
	if id_field[0] != "":
		return id_field[0]
	var document_id: String = id_field[1]

	var name_field: Array = _read_string(document, "name", "文档")
	if name_field[0] != "":
		return name_field[0]
	var document_name: String = name_field[1]
	var name_error: String = validate_name(document_name)
	if name_error != "":
		return name_error

	var author_field: Array = _read_string(document, "author", "文档")
	if author_field[0] != "":
		return author_field[0]
	var document_author: String = author_field[1]
	var author_error: String = validate_author(document_author)
	if author_error != "":
		return author_error

	var created_field: Array = _read_string(document, "created_at", "文档")
	if created_field[0] != "":
		return created_field[0]
	var document_created_at: String = created_field[1]

	var updated_field: Array = _read_string(document, "updated_at", "文档")
	if updated_field[0] != "":
		return updated_field[0]
	var document_updated_at: String = updated_field[1]

	if not document.has("components"):
		return "缺少字段 components"
	if typeof(document["components"]) != TYPE_ARRAY:
		return "字段 components 必须是数组"
	var temp_components: Dictionary = {}
	var temp_name_sequences: Dictionary = {}
	var component_index: int = 0
	for raw_component in document["components"]:
		var context: String = "元件[%d]" % component_index
		component_index += 1
		if typeof(raw_component) != TYPE_DICTIONARY:
			return "%s必须是对象" % context
		var component: Dictionary = raw_component

		var component_id_field: Array = _read_string(component, "id", context)
		if component_id_field[0] != "":
			return component_id_field[0]
		var component_id: String = component_id_field[1]
		if component_id == "":
			return "%s的 id 不能为空" % context
		if temp_components.has(component_id):
			return "元件 id 重复：%s" % component_id

		var component_type_field: Array = _read_string(component, "type", context)
		if component_type_field[0] != "":
			return component_type_field[0]
		var component_type: String = component_type_field[1]
		if ComponentRegistryScript.get_def(component_type) == null:
			return "未知元件类型：%s（元件 %s）" % [component_type, component_id]

		if not component.has("pos"):
			return "%s缺少字段 pos" % context
		if typeof(component["pos"]) != TYPE_DICTIONARY:
			return "%s的 pos 必须是对象" % context
		var raw_pos: Dictionary = component["pos"]
		var x_field: Array = _read_grid_number(raw_pos, "x", context)
		if x_field[0] != "":
			return x_field[0]
		var y_field: Array = _read_grid_number(raw_pos, "y", context)
		if y_field[0] != "":
			return y_field[0]

		var rotation: int = 0
		if component.has("rotation"):
			if not _is_integral_number(component["rotation"]):
				return "%s的 rotation 必须是整数" % context
			rotation = int(component["rotation"])
			if not is_valid_rotation(rotation):
				return "%s的 rotation 必须是 0/90/180/270（实际 %d）" % [context, rotation]

		var state: bool = false
		if component.has("state"):
			if typeof(component["state"]) != TYPE_BOOL:
				return "%s的 state 必须是布尔值" % context
			state = component["state"]

		# note 可选（03-design §2.2 / AC-004-7）：旧档缺失时默认空，存在时按字符串校验。
		var note: String = ""
		if component.has("note"):
			if typeof(component["note"]) != TYPE_STRING:
				return "%s的 note 必须是字符串" % context
			note = component["note"]
			var note_error: String = validate_note(note)
			if note_error != "":
				return "%s：%s" % [context, note_error]

		# name 可选（T-045 / AC-004-8）：旧档缺失时按类型从本地序号缓存生成默认名；
		# 显式空串保留为空；显式 `CODE_n` 抬升对应类型缓存。全部校验通过后才写回实例缓存。
		var component_name: String = ""
		if component.has("name"):
			if typeof(component["name"]) != TYPE_STRING:
				return "%s的 name 必须是字符串" % context
			component_name = component["name"]
			var component_name_error: String = validate_component_name(component_name)
			if component_name_error != "":
				return "%s：%s" % [context, component_name_error]
			_raise_sequence_in(temp_name_sequences, component_name)
		else:
			component_name = _take_next_name_in(temp_name_sequences, component_type)

		temp_components[component_id] = {
			"id": component_id,
			"type": component_type,
			"pos": Vector2i(int(x_field[1]), int(y_field[1])),
			"rotation": rotation,
			"state": state,
			"note": note,
			"name": component_name,
		}

	if not document.has("wires"):
		return "缺少字段 wires"
	if typeof(document["wires"]) != TYPE_ARRAY:
		return "字段 wires 必须是数组"
	var temp_wires: Dictionary = {}
	var occupied_inputs: Dictionary = {}
	var wire_index: int = 0
	for raw_wire in document["wires"]:
		var context: String = "导线[%d]" % wire_index
		wire_index += 1
		if typeof(raw_wire) != TYPE_DICTIONARY:
			return "%s必须是对象" % context
		var wire_data: Dictionary = raw_wire

		var wire_id_field: Array = _read_string(wire_data, "id", context)
		if wire_id_field[0] != "":
			return wire_id_field[0]
		var wire_id: String = wire_id_field[1]
		if wire_id == "":
			return "%s的 id 不能为空" % context
		if temp_wires.has(wire_id):
			return "导线 id 重复：%s" % wire_id

		if not wire_data.has("from"):
			return "%s缺少字段 from" % context
		var from_field: Array = _read_endpoint(wire_data["from"], "%s的 from" % context)
		if from_field[0] != "":
			return from_field[0]
		if not wire_data.has("to"):
			return "%s缺少字段 to" % context
		var to_field: Array = _read_endpoint(wire_data["to"], "%s的 to" % context)
		if to_field[0] != "":
			return to_field[0]
		var from_endpoint: Dictionary = from_field[1]
		var to_endpoint: Dictionary = to_field[1]

		var endpoint_error: String = _validate_endpoint_in(
			temp_components, from_endpoint["component"], from_endpoint["port"], PortScript.Direction.OUTPUT
		)
		if endpoint_error != "":
			return "导线 %s：%s" % [wire_id, endpoint_error]
		endpoint_error = _validate_endpoint_in(
			temp_components, to_endpoint["component"], to_endpoint["port"], PortScript.Direction.INPUT
		)
		if endpoint_error != "":
			return "导线 %s：%s" % [wire_id, endpoint_error]

		var input_key: String = JSON.stringify([to_endpoint["component"], to_endpoint["port"]])
		if occupied_inputs.has(input_key):
			return (
				"输入端口 %s.%s 已有入线（%s），拒绝重复连接"
				% [to_endpoint["component"], to_endpoint["port"], occupied_inputs[input_key]]
			)
		occupied_inputs[input_key] = wire_id

		# waypoints 可选（03-design §2.2）：缺失或空数组按默认三段路由；存在时逐点校验整数像素。
		var wire_waypoints: Array[Vector2i] = []
		if wire_data.has("waypoints"):
			if typeof(wire_data["waypoints"]) != TYPE_ARRAY:
				return "%s的 waypoints 必须是数组" % context
			var waypoint_index: int = 0
			for raw_waypoint in wire_data["waypoints"]:
				var waypoint_field: Array = _read_waypoint(
					raw_waypoint, "%s的 waypoints[%d]" % [context, waypoint_index]
				)
				waypoint_index += 1
				if waypoint_field[0] != "":
					return waypoint_field[0]
				wire_waypoints.append(waypoint_field[1])

		var wire = WireScript.new(
			wire_id,
			from_endpoint["component"],
			from_endpoint["port"],
			to_endpoint["component"],
			to_endpoint["port"]
		)
		wire.waypoints.assign(wire_waypoints)
		temp_wires[wire_id] = wire

	# 全部校验通过后才替换，避免半成品污染当前图（事务边界，见 02-architecture）。
	_components = temp_components
	_wires = temp_wires
	_name_sequences = temp_name_sequences
	id = document_id
	name = document_name
	author = document_author
	created_at = document_created_at
	updated_at = document_updated_at
	return ""


# ---------------------------------------------------------------------------
# 内部工具
# ---------------------------------------------------------------------------

func _component_to_dict(component: Dictionary) -> Dictionary:
	var position: Vector2i = component["pos"]
	var item: Dictionary = {
		"id": component["id"],
		"type": component["type"],
		"pos": {"x": position.x, "y": position.y},
		"rotation": component["rotation"],
	}
	var definition: Variant = ComponentRegistryScript.get_def(component["type"])
	if definition != null and definition.stateful:
		item["state"] = component["state"]
	var component_name: String = String(component.get("name", ""))
	# 名称始终写入（含空串）：旧档缺字段由 from_dict 补默认名，显式空名必须保留为空，
	# 否则「清空名称后存档/作品码再载入」会误生成默认名（T-045 / AC-004-8）。
	item["name"] = component_name
	var note: String = String(component.get("note", ""))
	if note != "":
		item["note"] = note
	return item


func _validate_endpoint_in(
	components: Dictionary,
	component_id: String,
	port_name: String,
	expected_direction: int
) -> String:
	if not components.has(component_id):
		return "元件不存在：%s" % component_id
	var component: Dictionary = components[component_id]
	var definition: Variant = ComponentRegistryScript.get_def(component["type"])
	var port: Variant = definition.find_port(port_name)
	if port == null:
		return "未知端口：%s.%s" % [component_id, port_name]
	if expected_direction == PortScript.Direction.INPUT and not port.is_input():
		return "端口方向错误：%s.%s 是输出端口，不能作为入线终点" % [component_id, port_name]
	if expected_direction == PortScript.Direction.OUTPUT and not port.is_output():
		return "端口方向错误：%s.%s 是输入端口，不能作为出线起点" % [component_id, port_name]
	return ""


func _connection_failure(message: String) -> Dictionary:
	return {"ok": false, "wire_id": "", "error": message}


func _next_wire_id() -> String:
	var index: int = _wires.size() + 1
	while _wires.has("w%d" % index):
		index += 1
	return "w%d" % index


static func _read_string(data: Dictionary, key: String, context: String) -> Array:
	if not data.has(key):
		return ["%s缺少字段 %s" % [context, key], ""]
	var value: Variant = data[key]
	if typeof(value) != TYPE_STRING:
		return ["%s字段 %s 必须是字符串" % [context, key], ""]
	return ["", value]


static func _read_endpoint(raw_endpoint: Variant, context: String) -> Array:
	if typeof(raw_endpoint) != TYPE_DICTIONARY:
		return ["%s必须是对象" % context, {}]
	var endpoint: Dictionary = raw_endpoint
	var component_field: Array = _read_string(endpoint, "component", context)
	if component_field[0] != "":
		return [component_field[0], {}]
	var port_field: Array = _read_string(endpoint, "port", context)
	if port_field[0] != "":
		return [port_field[0], {}]
	return ["", {"component": component_field[1], "port": port_field[1]}]


static func _read_grid_number(data: Dictionary, key: String, context: String) -> Array:
	if not data.has(key):
		return ["%s的 pos 缺少 %s" % [context, key], 0]
	var value: Variant = data[key]
	if not _is_integral_number(value):
		return ["%s的 pos.%s 必须是整数" % [context, key], 0]
	return ["", int(value)]


## 解析一个弯折点 {x, y}；返回 [错误信息, Vector2i]。
static func _read_waypoint(raw_waypoint: Variant, context: String) -> Array:
	if typeof(raw_waypoint) != TYPE_DICTIONARY:
		return ["%s必须是对象" % context, Vector2i.ZERO]
	var waypoint: Dictionary = raw_waypoint
	if not waypoint.has("x"):
		return ["%s缺少 x" % context, Vector2i.ZERO]
	if not _is_integral_number(waypoint["x"]):
		return ["%s.x 必须是整数" % context, Vector2i.ZERO]
	if not waypoint.has("y"):
		return ["%s缺少 y" % context, Vector2i.ZERO]
	if not _is_integral_number(waypoint["y"]):
		return ["%s.y 必须是整数" % context, Vector2i.ZERO]
	return ["", Vector2i(int(waypoint["x"]), int(waypoint["y"]))]


## JSON 数字统一解析为 float，因此整数校验同时接受 int 与「值为整数」的 float。
static func _is_integral_number(value: Variant) -> bool:
	var value_type: int = typeof(value)
	if value_type == TYPE_INT:
		return true
	if value_type == TYPE_FLOAT:
		var number: float = value
		return is_finite(number) and is_equal_approx(number, round(number))
	return false


static func _coerce_grid_pos(pos: Variant) -> Variant:
	if pos is Vector2i:
		return pos
	if pos is Vector2:
		var vector: Vector2 = pos
		if is_equal_approx(vector.x, round(vector.x)) and is_equal_approx(vector.y, round(vector.y)):
			return Vector2i(int(round(vector.x)), int(round(vector.y)))
		return null
	return null


static func _now_iso() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"
