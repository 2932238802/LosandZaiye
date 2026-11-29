class_name LevelDef
extends RefCounted

## 关卡定义（03-design §3.1 / D-003 / T-007）。
## - 一份关卡 JSON = 元数据 + 允许元件 + 固定元件 + 目标真值表。
## - 加载时完整校验：schema_version / 未知元件类型 / 重复 id / 未知组件或端口 /
##   真值表结构（覆盖全部输入组合、值为布尔）；失败返回可展示原因且不保留半成品。
## - 本类只做数据与校验，不建图、不判定、不写进度（分别归 LevelRunner / TruthTableChecker / Progress）。
##
## 校验补充（实现约定）：
## - goal.inputs[] / goal.outputs[] 的 port 为可选字段，默认分别是 out / in；
##   显式写 port 时必须是该元件已注册的对应方向端口，用于拒绝「未知端口」。

const SCHEMA_VERSION: int = 1
const GOAL_TYPE_TRUTH_TABLE: String = "truth_table"

## 输入组合 = 2^n；限制上限避免关卡数据异常导致指数级校验/判定。
const MAX_GOAL_INPUTS: int = 8

const ComponentRegistryScript = preload("res://scripts/core/component_registry.gd")

var schema_version: int = SCHEMA_VERSION
var id: String = ""
var order: int = 0
var title: String = ""
var hint: String = ""
var allowed_components: Array[String] = []
## 固定元件（归一化）：{id: String, type: String, pos: Vector2i, label: String, state: bool}
var fixed_components: Array[Dictionary] = []
## 目标（归一化）：{type: String, inputs: Array[Dictionary], outputs: Array[Dictionary], table: Array[Dictionary]}
## inputs/outputs 元素：{component: String, key: String, port: String}
var goal: Dictionary = {}


## 读取并校验关卡文件由 LevelRunner.load_level_file() 负责：本类不预加载自身，
## 避免在静态方法里引用同脚本 class_name 的编译顺序问题。

## 校验并载入；成功返回 ""，失败返回原因且保持当前字段不变。
func from_dict(data: Variant) -> String:
	if typeof(data) != TYPE_DICTIONARY:
		return "关卡 JSON 必须是对象"
	var document: Dictionary = data

	if not document.has("schema_version"):
		return "关卡缺少字段 schema_version"
	if not _is_integral_number(document["schema_version"]):
		return "关卡 schema_version 必须是整数"
	var version: int = int(document["schema_version"])
	if version < 1:
		return "关卡 schema_version 必须大于等于 1（实际 %d）" % version
	if version > SCHEMA_VERSION:
		return "关卡 schema_version %d 高于当前支持版本 %d，拒绝读取" % [version, SCHEMA_VERSION]

	var id_field: Array = _read_string(document, "id", "关卡")
	if id_field[0] != "":
		return id_field[0]
	var level_id: String = id_field[1]
	if level_id == "":
		return "关卡 id 不能为空"

	if not document.has("order"):
		return "关卡缺少字段 order"
	if not _is_integral_number(document["order"]):
		return "关卡 order 必须是整数"
	var level_order: int = int(document["order"])
	if level_order < 1:
		return "关卡 order 必须大于等于 1（实际 %d）" % level_order

	var title_field: Array = _read_string(document, "title", "关卡")
	if title_field[0] != "":
		return title_field[0]
	var level_title: String = title_field[1]

	var hint_field: Array = _read_string(document, "hint", "关卡")
	if hint_field[0] != "":
		return hint_field[0]
	var level_hint: String = hint_field[1]

	# --- allowed_components ---
	if not document.has("allowed_components"):
		return "关卡缺少字段 allowed_components"
	if typeof(document["allowed_components"]) != TYPE_ARRAY:
		return "关卡 allowed_components 必须是数组"
	var new_allowed: Array[String] = []
	for raw_type in document["allowed_components"]:
		if typeof(raw_type) != TYPE_STRING:
			return "关卡 allowed_components 只能包含字符串"
		var component_type: String = raw_type
		if ComponentRegistryScript.get_def(component_type) == null:
			return "关卡 allowed_components 含未知元件类型：%s" % component_type
		if new_allowed.has(component_type):
			return "关卡 allowed_components 含重复类型：%s" % component_type
		new_allowed.append(component_type)

	# --- fixed_components ---
	if not document.has("fixed_components"):
		return "关卡缺少字段 fixed_components"
	if typeof(document["fixed_components"]) != TYPE_ARRAY:
		return "关卡 fixed_components 必须是数组"
	var new_fixed: Array[Dictionary] = []
	var fixed_by_id: Dictionary = {}
	var fixed_index: int = 0
	for raw_component in document["fixed_components"]:
		var context: String = "fixed_components[%d]" % fixed_index
		fixed_index += 1
		if typeof(raw_component) != TYPE_DICTIONARY:
			return "%s必须是对象" % context
		var component: Dictionary = raw_component

		var component_id_field: Array = _read_string(component, "id", context)
		if component_id_field[0] != "":
			return component_id_field[0]
		var component_id: String = component_id_field[1]
		if component_id == "":
			return "%s的 id 不能为空" % context
		if fixed_by_id.has(component_id):
			return "固定元件 id 重复：%s" % component_id

		var component_type_field: Array = _read_string(component, "type", context)
		if component_type_field[0] != "":
			return component_type_field[0]
		var component_type: String = component_type_field[1]
		var definition: Variant = ComponentRegistryScript.get_def(component_type)
		if definition == null:
			return "%s含未知元件类型：%s" % [context, component_type]

		if not component.has("pos"):
			return "%s缺少字段 pos" % context
		var grid_pos: Variant = _coerce_grid_pos(component["pos"])
		if grid_pos == null:
			return "%s的 pos 必须是网格整数坐标" % context

		var label: String = ""
		if component.has("label"):
			if typeof(component["label"]) != TYPE_STRING:
				return "%s的 label 必须是字符串" % context
			label = component["label"]

		var state: bool = false
		if component.has("state"):
			if typeof(component["state"]) != TYPE_BOOL:
				return "%s的 state 必须是布尔值" % context
			if not definition.stateful:
				return "%s的元件 %s（%s）不支持 state 字段" % [context, component_id, component_type]
			state = component["state"]

		var normalized: Dictionary = {
			"id": component_id,
			"type": component_type,
			"pos": grid_pos,
			"label": label,
			"state": state,
		}
		new_fixed.append(normalized)
		fixed_by_id[component_id] = normalized

	# --- goal ---
	if not document.has("goal"):
		return "关卡缺少字段 goal"
	if typeof(document["goal"]) != TYPE_DICTIONARY:
		return "关卡 goal 必须是对象"
	var raw_goal: Dictionary = document["goal"]

	var goal_type_field: Array = _read_string(raw_goal, "type", "goal")
	if goal_type_field[0] != "":
		return goal_type_field[0]
	var goal_type: String = goal_type_field[1]
	if goal_type != GOAL_TYPE_TRUTH_TABLE:
		return "goal.type 必须是 \"%s\"（实际 \"%s\"）" % [GOAL_TYPE_TRUTH_TABLE, goal_type]

	if not raw_goal.has("inputs"):
		return "goal 缺少字段 inputs"
	if typeof(raw_goal["inputs"]) != TYPE_ARRAY:
		return "goal.inputs 必须是数组"
	var raw_inputs: Array = raw_goal["inputs"]
	if raw_inputs.is_empty():
		return "goal.inputs 不能为空"
	if raw_inputs.size() > MAX_GOAL_INPUTS:
		return "goal.inputs 最多支持 %d 个输入（实际 %d）" % [MAX_GOAL_INPUTS, raw_inputs.size()]

	if not raw_goal.has("outputs"):
		return "goal 缺少字段 outputs"
	if typeof(raw_goal["outputs"]) != TYPE_ARRAY:
		return "goal.outputs 必须是数组"
	var raw_outputs: Array = raw_goal["outputs"]
	if raw_outputs.is_empty():
		return "goal.outputs 不能为空"

	var new_inputs: Array[Dictionary] = []
	var used_keys: Dictionary = {}
	var input_index: int = 0
	for raw_input in raw_inputs:
		var context: String = "goal.inputs[%d]" % input_index
		input_index += 1
		var parsed: Array = _read_goal_endpoint(raw_input, context, fixed_by_id, true, "out")
		if parsed[0] != "":
			return parsed[0]
		var endpoint: Dictionary = parsed[1]
		var key: String = endpoint["key"]
		if used_keys.has(key):
			return "goal 键重复：%s" % key
		used_keys[key] = true
		new_inputs.append(endpoint)

	var new_outputs: Array[Dictionary] = []
	var output_index: int = 0
	for raw_output in raw_outputs:
		var context: String = "goal.outputs[%d]" % output_index
		output_index += 1
		var parsed: Array = _read_goal_endpoint(raw_output, context, fixed_by_id, false, "in")
		if parsed[0] != "":
			return parsed[0]
		var endpoint: Dictionary = parsed[1]
		var key: String = endpoint["key"]
		if used_keys.has(key):
			return "goal 键重复：%s" % key
		used_keys[key] = true
		new_outputs.append(endpoint)

	if not raw_goal.has("table"):
		return "goal 缺少字段 table"
	if typeof(raw_goal["table"]) != TYPE_ARRAY:
		return "goal.table 必须是数组"
	var raw_table: Array = raw_goal["table"]
	if raw_table.is_empty():
		return "goal.table 不能为空"

	var expected_combinations: int = 1 << new_inputs.size()
	if raw_table.size() != expected_combinations:
		return "goal.table 必须覆盖全部 %d 种输入组合（实际 %d 行）" % [
			expected_combinations, raw_table.size()
		]

	var expected_keys: Array[String] = []
	for input_def in new_inputs:
		expected_keys.append(String(input_def["key"]))
	for output_def in new_outputs:
		expected_keys.append(String(output_def["key"]))

	var normalized_table: Array[Dictionary] = []
	var seen_combinations: Dictionary = {}
	var row_index: int = 0
	for raw_row in raw_table:
		var context: String = "goal.table[%d]" % row_index
		row_index += 1
		if typeof(raw_row) != TYPE_DICTIONARY:
			return "%s必须是对象" % context
		var row: Dictionary = raw_row
		for raw_key in row.keys():
			if not expected_keys.has(String(raw_key)):
				return "%s含未知字段：%s" % [context, raw_key]
		var normalized_row: Dictionary = {}
		for key in expected_keys:
			if not row.has(key):
				return "%s缺少字段 %s" % [context, key]
			if typeof(row[key]) != TYPE_BOOL:
				return "%s的 %s 必须是布尔值" % [context, key]
			normalized_row[key] = row[key]

		var combo_parts: Array[String] = []
		for input_def in new_inputs:
			combo_parts.append("1" if bool(normalized_row[String(input_def["key"])]) else "0")
		var combo_key: String = "".join(combo_parts)
		if seen_combinations.has(combo_key):
			return "%s的输入组合重复" % context
		seen_combinations[combo_key] = true
		normalized_table.append(normalized_row)

	for combination in range(expected_combinations):
		var parts: Array[String] = []
		for index in range(new_inputs.size()):
			var bit: int = (combination >> (new_inputs.size() - 1 - index)) & 1
			parts.append("1" if bit == 1 else "0")
		if not seen_combinations.has("".join(parts)):
			return "goal.table 缺少输入组合 %s" % "".join(parts)

	# 全部校验通过后才替换，避免半成品污染当前对象。
	schema_version = version
	id = level_id
	order = level_order
	title = level_title
	hint = level_hint
	allowed_components = new_allowed
	fixed_components = new_fixed
	goal = {
		"type": goal_type,
		"inputs": new_inputs,
		"outputs": new_outputs,
		"table": normalized_table,
	}
	return ""


# ---------------------------------------------------------------------------
# 查询（供 LevelRunner / TruthTableChecker / 玩法场景使用）
# ---------------------------------------------------------------------------

func get_goal_type() -> String:
	return String(goal.get("type", ""))


func get_goal_inputs() -> Array:
	return goal.get("inputs", [])


func get_goal_outputs() -> Array:
	return goal.get("outputs", [])


func get_truth_table() -> Array:
	return goal.get("table", [])


func get_input_count() -> int:
	return get_goal_inputs().size()


func get_required_combinations() -> int:
	return 1 << get_input_count()


## 按输入值查找真值表行。返回 {row: 1-based 行号, data: 行副本}；未找到返回 {}。
func find_table_row(values_by_key: Dictionary) -> Dictionary:
	var row_index: int = 0
	for raw_row in get_truth_table():
		var row: Dictionary = raw_row
		var matches: bool = true
		for input_def in get_goal_inputs():
			var key: String = String(input_def["key"])
			if not values_by_key.has(key) or bool(row.get(key, false)) != bool(values_by_key[key]):
				matches = false
				break
		if matches:
			return {"row": row_index + 1, "data": row.duplicate(true)}
		row_index += 1
	return {}


# ---------------------------------------------------------------------------
# 内部校验工具
# ---------------------------------------------------------------------------

## 解析 goal.inputs/outputs 的一项。is_input=true 表示开关输入（默认 out 端口），
## 否则为输出灯（默认 in 端口）；未知组件 / 未知端口 / 方向不符一律拒绝。
static func _read_goal_endpoint(
	raw: Variant,
	context: String,
	fixed_by_id: Dictionary,
	is_input: bool,
	default_port: String
) -> Array:
	if typeof(raw) != TYPE_DICTIONARY:
		return ["%s必须是对象" % context, {}]
	var endpoint: Dictionary = raw

	var component_field: Array = _read_string(endpoint, "component", context)
	if component_field[0] != "":
		return [component_field[0], {}]
	var component_id: String = component_field[1]
	if not fixed_by_id.has(component_id):
		return ["%s引用了未知组件：%s" % [context, component_id], {}]

	var key_field: Array = _read_string(endpoint, "key", context)
	if key_field[0] != "":
		return [key_field[0], {}]
	var key: String = key_field[1]
	if key == "":
		return ["%s的 key 不能为空" % context, {}]

	var port: String = default_port
	if endpoint.has("port"):
		if typeof(endpoint["port"]) != TYPE_STRING:
			return ["%s的 port 必须是字符串" % context, {}]
		port = endpoint["port"]

	var fixed: Dictionary = fixed_by_id[component_id]
	var definition: Variant = ComponentRegistryScript.get_def(String(fixed["type"]))
	if definition == null:
		return ["%s的元件 %s 类型未知" % [context, component_id], {}]
	var port_def: Variant = definition.find_port(port)
	if port_def == null:
		return ["%s引用了未知端口：%s.%s" % [context, component_id, port], {}]
	if is_input:
		if not definition.stateful:
			return ["%s的元件 %s（%s）不是可切换输入" % [context, component_id, fixed["type"]], {}]
		if not port_def.is_output():
			return ["%s的端口 %s.%s 不是输出端口" % [context, component_id, port], {}]
	else:
		if String(fixed["type"]) != ComponentRegistryScript.OUTPUT_LAMP:
			return ["%s的元件 %s（%s）不是输出灯" % [context, component_id, fixed["type"]], {}]
		if not port_def.is_input():
			return ["%s的端口 %s.%s 不是输入端口" % [context, component_id, port], {}]

	return ["", {"component": component_id, "key": key, "port": port}]


static func _read_string(data: Dictionary, key: String, context: String) -> Array:
	if not data.has(key):
		return ["%s缺少字段 %s" % [context, key], ""]
	var value: Variant = data[key]
	if typeof(value) != TYPE_STRING:
		return ["%s字段 %s 必须是字符串" % [context, key], ""]
	return ["", value]


static func _is_integral_number(value: Variant) -> bool:
	var value_type: int = typeof(value)
	if value_type == TYPE_INT:
		return true
	if value_type == TYPE_FLOAT:
		var number: float = value
		return is_finite(number) and is_equal_approx(number, round(number))
	return false


static func _coerce_grid_pos(value: Variant) -> Variant:
	if typeof(value) != TYPE_DICTIONARY:
		return null
	var raw: Dictionary = value
	if not raw.has("x") or not raw.has("y"):
		return null
	if not _is_integral_number(raw["x"]) or not _is_integral_number(raw["y"]):
		return null
	return Vector2i(int(raw["x"]), int(raw["y"]))
