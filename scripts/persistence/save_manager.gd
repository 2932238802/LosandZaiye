class_name SaveManager
extends RefCounted

## 命名存档管理（03-design §4.1）：
## - 作品：<base_dir>/<save_id>.json（内容为 03-design §2.2 电路文档）；
## - 索引：<base_dir>/index.json，记录 {save_id, name, author, updated_at}，仅用于列表；
## - 写入：先写 <file>.tmp 再同目录 rename 原子替换；索引损坏或缺失时按文件名重建列表。
## - base_dir 默认 user://saves，可注入临时目录供测试与跨设备模拟。
## - 所有公开方法用返回值报告失败（{ok:false, error} / 错误字符串），不抛异常。

const INDEX_SCHEMA_VERSION: int = 1
const DEFAULT_BASE_DIR: String = "user://saves"
const INDEX_FILE_NAME: String = "index.json"
const SAVE_ID_MAX_LENGTH: int = 64
const SAVE_ID_ALLOWED_CHARS: String = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"

const CircuitGraphScript = preload("res://scripts/core/circuit_graph.gd")

var base_dir: String


func _init(dir_path: String = DEFAULT_BASE_DIR) -> void:
	base_dir = dir_path


# ---------------------------------------------------------------------------
# 公开 API
# ---------------------------------------------------------------------------

## 保存电路文档。返回 {ok, save_id, error}。doc.id 为空时自动生成 save_id。
func save(doc: Variant) -> Dictionary:
	# 非 Object（Dictionary/Array/String/int 等）没有 has_method；先判类型以保持失败信封（G3 P2-3）。
	if not (doc is Object) or not doc.has_method("to_dict"):
		return _save_failure("保存失败：需要 CircuitGraph 文档")
	if doc.has_method("validate_metadata"):
		var metadata_error: String = doc.validate_metadata()
		if metadata_error != "":
			return _save_failure("保存失败：%s" % metadata_error)
	var raw: Variant = doc.to_dict()
	if typeof(raw) != TYPE_DICTIONARY:
		return _save_failure("保存失败：电路文档无法序列化")
	var data: Dictionary = raw
	if data.is_empty():
		return _save_failure("保存失败：电路文档为空或无法序列化")

	var save_id: String = ""
	if doc.get("id") != null:
		save_id = str(doc.get("id"))
	if save_id == "":
		save_id = _generate_save_id()
		# 回写文档与待写入数据，保证同一存档重载后再保存不会生成新条目（G3 P2-2）。
		if doc.get("id") != null:
			doc.set("id", save_id)
		data["id"] = save_id
	var id_error: String = validate_save_id(save_id)
	if id_error != "":
		return _save_failure("保存失败：%s" % id_error)

	var directory_error: String = ensure_directory()
	if directory_error != "":
		return _save_failure(directory_error)

	var write_error: String = write_atomic_text(
		save_path(save_id), JSON.stringify(data, "  ", true)
	)
	if write_error != "":
		return _save_failure(write_error)

	var index_error: String = _upsert_index_entry(save_id, data)
	if index_error != "":
		return _save_failure("存档已写入，但索引更新失败：%s" % index_error)
	return {"ok": true, "save_id": save_id, "error": ""}


## 读取存档。返回 {ok, doc, error}；高版本/损坏/不存在均返回可展示原因。
func load_doc(save_id: String) -> Dictionary:
	var id_error: String = validate_save_id(save_id)
	if id_error != "":
		return _load_failure(id_error)
	var path: String = save_path(save_id)
	if not FileAccess.file_exists(path):
		return _load_failure("存档不存在：%s" % save_id)
	var text: String = FileAccess.get_file_as_string(path)
	if FileAccess.get_open_error() != OK:
		return _load_failure("存档读取失败：%s（错误 %d）" % [path, FileAccess.get_open_error()])
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return _load_failure(
			"存档损坏：无法解析（第 %d 行：%s）" % [parser.get_error_line(), parser.get_error_message()]
		)
	if typeof(parser.data) != TYPE_DICTIONARY:
		return _load_failure("存档损坏：内容必须是 JSON 对象")
	var graph = CircuitGraphScript.new()
	var graph_error: String = graph.from_dict(parser.data)
	if graph_error != "":
		return _load_failure("存档读取失败：%s" % graph_error)
	return {"ok": true, "doc": graph, "error": ""}


## 列出存档元数据（按 updated_at 降序、save_id 升序），元素：
## {save_id, name, author, updated_at}。
func list() -> Array:
	var entries: Array = _read_index_entries()
	var result: Array = []
	for entry in entries:
		if FileAccess.file_exists(save_path(entry["save_id"])):
			result.append(entry.duplicate(true))
	if result.is_empty():
		result = _scan_directory_entries()
	result.sort_custom(_compare_entries)
	return result


func has(save_id: String) -> bool:
	if validate_save_id(save_id) != "":
		return false
	return FileAccess.file_exists(save_path(save_id))


func save_path(save_id: String) -> String:
	return base_dir.path_join(save_id + ".json")


## save_id 只允许 [A-Za-z0-9_-]，长度 1~64，且不得与索引文件同名。
static func validate_save_id(save_id: String) -> String:
	if save_id == "":
		return "存档 id 不能为空"
	if save_id.length() > SAVE_ID_MAX_LENGTH:
		return "存档 id 超过最大长度 %d（实际 %d）" % [SAVE_ID_MAX_LENGTH, save_id.length()]
	if save_id.to_lower() == INDEX_FILE_NAME.get_basename():
		return "存档 id 不能为 index（与索引文件冲突）"
	for index in range(save_id.length()):
		var character: String = save_id[index]
		if not SAVE_ID_ALLOWED_CHARS.contains(character):
			return "存档 id 含非法字符「%s」（第 %d 个字符）" % [character, index]
	return ""


## 先写 .tmp 再同目录 rename；成功返回 ""。供存档、索引与进度共用。
static func write_atomic_text(path: String, text: String) -> String:
	var parent: String = path.get_base_dir()
	var dir: DirAccess = DirAccess.open(parent)
	if dir == null:
		var make_error: Error = DirAccess.make_dir_recursive_absolute(parent)
		if make_error != OK:
			return "无法创建目录 %s（错误 %d）" % [parent, make_error]
		dir = DirAccess.open(parent)
		if dir == null:
			return "无法打开目录 %s" % parent
	var file_name: String = path.get_file()
	var tmp_name: String = file_name + ".tmp"
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return "无法写入临时文件 %s（错误 %d）" % [path + ".tmp", FileAccess.get_open_error()]
	file.store_string(text)
	file.flush()
	file.close()
	var rename_error: Error = dir.rename(tmp_name, file_name)
	if rename_error != OK:
		dir.remove(tmp_name)
		return "无法替换文件 %s（错误 %d）" % [path, rename_error]
	return ""


func ensure_directory() -> String:
	if DirAccess.dir_exists_absolute(base_dir):
		return ""
	var make_error: Error = DirAccess.make_dir_recursive_absolute(base_dir)
	if make_error != OK and not DirAccess.dir_exists_absolute(base_dir):
		return "无法创建存档目录 %s（错误 %d）" % [base_dir, make_error]
	return ""


# ---------------------------------------------------------------------------
# 索引与目录扫描
# ---------------------------------------------------------------------------

func _read_index_entries() -> Array:
	var index_path: String = base_dir.path_join(INDEX_FILE_NAME)
	if not FileAccess.file_exists(index_path):
		return []
	var parser: JSON = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(index_path)) != OK:
		return []
	if typeof(parser.data) != TYPE_DICTIONARY:
		return []
	var data: Dictionary = parser.data
	if not data.has("schema_version") or not _is_integral_number(data["schema_version"]):
		return []
	if int(data["schema_version"]) > INDEX_SCHEMA_VERSION:
		return []
	if not data.has("saves") or typeof(data["saves"]) != TYPE_ARRAY:
		return []
	var entries: Array = []
	for raw_entry in data["saves"]:
		if typeof(raw_entry) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw_entry
		var save_id: String = str(entry.get("save_id", ""))
		if validate_save_id(save_id) != "":
			continue
		entries.append({
			"save_id": save_id,
			"name": str(entry.get("name", "")),
			"author": str(entry.get("author", "")),
			"updated_at": str(entry.get("updated_at", "")),
		})
	return entries


func _upsert_index_entry(save_id: String, data: Dictionary) -> String:
	var entries: Array = _read_index_entries()
	var replaced: bool = false
	for index in range(entries.size()):
		if entries[index]["save_id"] == save_id:
			entries[index] = _entry_from_data(save_id, data)
			replaced = true
			break
	if not replaced:
		entries.append(_entry_from_data(save_id, data))
	entries.sort_custom(_compare_entries)
	var payload: Dictionary = {"schema_version": INDEX_SCHEMA_VERSION, "saves": entries}
	return write_atomic_text(base_dir.path_join(INDEX_FILE_NAME), JSON.stringify(payload, "  ", true))


## 索引缺失/损坏/过期时的容错路径：按目录内 *.json 文件名重建列表。
func _scan_directory_entries() -> Array:
	var entries: Array = []
	var dir: DirAccess = DirAccess.open(base_dir)
	if dir == null:
		return entries
	for file_name in dir.get_files():
		if not file_name.ends_with(".json") or file_name.ends_with(".tmp"):
			continue
		var save_id: String = file_name.get_basename()
		if save_id == INDEX_FILE_NAME.get_basename() or validate_save_id(save_id) != "":
			continue
		var parser: JSON = JSON.new()
		if parser.parse(FileAccess.get_file_as_string(base_dir.path_join(file_name))) != OK:
			continue
		if typeof(parser.data) != TYPE_DICTIONARY:
			continue
		entries.append(_entry_from_data(save_id, parser.data))
	return entries


static func _entry_from_data(save_id: String, data: Dictionary) -> Dictionary:
	return {
		"save_id": save_id,
		"name": str(data.get("name", "")),
		"author": str(data.get("author", "")),
		"updated_at": str(data.get("updated_at", "")),
	}


static func _compare_entries(a: Dictionary, b: Dictionary) -> bool:
	var a_updated: String = a["updated_at"]
	var b_updated: String = b["updated_at"]
	if a_updated == b_updated:
		return a["save_id"] < b["save_id"]
	return a_updated > b_updated


static func _generate_save_id() -> String:
	return "c-%d-%04d" % [int(Time.get_unix_time_from_system()), Time.get_ticks_msec() % 10000]


static func _is_integral_number(value: Variant) -> bool:
	var value_type: int = typeof(value)
	if value_type == TYPE_INT:
		return true
	if value_type == TYPE_FLOAT:
		var number: float = value
		return is_finite(number) and is_equal_approx(number, round(number))
	return false


static func _save_failure(message: String) -> Dictionary:
	return {"ok": false, "save_id": "", "error": message}


static func _load_failure(message: String) -> Dictionary:
	return {"ok": false, "doc": null, "error": message}
