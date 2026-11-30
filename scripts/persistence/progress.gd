class_name Progress
extends RefCounted

## 本地进度与设置（03-design §4.1）：
##   { "schema_version": 1, "completed_levels": ["L01"], "settings": { "volume": 0.8 },
##     "graduation_seen": false }
## - graduation_seen 为 T-024 新增的可选字段：旧存档缺省 false，读取容错。
## - 默认路径 user://progress.json，可注入临时路径供测试。
## - 读写容错：文件缺失视为首次启动（默认值）；JSON 损坏 / 高版本 / 字段类型错误
##   返回可展示提示并保留默认值，不崩溃、不静默覆盖原文件（下次 save() 才重写）。
## - 写入与存档共用 SaveManager.write_atomic_text（先 .tmp 再替换）。

const SCHEMA_VERSION: int = 1
const DEFAULT_PATH: String = "user://progress.json"
const DEFAULT_VOLUME: float = 0.8

const SaveManagerScript = preload("res://scripts/persistence/save_manager.gd")

var path: String
var schema_version: int = SCHEMA_VERSION
var completed_levels: Array[String] = []
var settings: Dictionary = {"volume": DEFAULT_VOLUME}
## 是否已显示过「装机完成」毕业反馈（T-024）；旧存档缺省为 false。
var graduation_seen: bool = false


func _init(file_path: String = DEFAULT_PATH) -> void:
	path = file_path


## 读取；成功（含首次启动）返回 ""，容错场景返回提示文本（已回落默认值）。
func load() -> String:
	_apply_defaults()
	if not FileAccess.file_exists(path):
		return ""
	var text: String = FileAccess.get_file_as_string(path)
	if FileAccess.get_open_error() != OK:
		return "进度文件读取失败：%s（错误 %d），已使用默认值" % [path, FileAccess.get_open_error()]
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return "进度文件损坏，无法解析（第 %d 行：%s），已使用默认值" % [
			parser.get_error_line(), parser.get_error_message()
		]
	return from_dict(parser.data)


## 校验并应用；失败时保持默认值/原状态。返回 "" 或提示文本。
func from_dict(data: Variant) -> String:
	if typeof(data) != TYPE_DICTIONARY:
		return "进度数据必须是 JSON 对象，已使用默认值"
	var document: Dictionary = data

	if not document.has("schema_version") or not _is_integral_number(document["schema_version"]):
		return "进度文件缺少有效的 schema_version，已使用默认值"
	var version: int = int(document["schema_version"])
	if version < 1:
		return "进度文件 schema_version 必须大于等于 1（实际 %d），已使用默认值" % version
	if version > SCHEMA_VERSION:
		return "进度文件 schema_version %d 高于当前支持版本 %d，已使用默认值并保留原文件" % [
			version, SCHEMA_VERSION
		]

	var notes: Array[String] = []
	var new_levels: Array[String] = []
	if document.has("completed_levels"):
		if typeof(document["completed_levels"]) != TYPE_ARRAY:
			return "进度文件 completed_levels 必须是数组，已使用默认值"
		for raw_level in document["completed_levels"]:
			if typeof(raw_level) != TYPE_STRING:
				if not notes.has("已忽略非字符串关卡 id"):
					notes.append("已忽略非字符串关卡 id")
				continue
			var level_id: String = raw_level
			if level_id == "" or new_levels.has(level_id):
				continue
			new_levels.append(level_id)

	var new_volume: float = DEFAULT_VOLUME
	if document.has("settings"):
		if typeof(document["settings"]) != TYPE_DICTIONARY:
			return "进度文件 settings 必须是对象，已使用默认值"
		var raw_settings: Dictionary = document["settings"]
		if raw_settings.has("volume"):
			if not _is_number(raw_settings["volume"]):
				return "进度文件 settings.volume 必须是数字，已使用默认值"
			var volume: float = float(raw_settings["volume"])
			if not is_finite(volume):
				return "进度文件 settings.volume 不是有限数字，已使用默认值"
			if volume < 0.0 or volume > 1.0:
				notes.append("音量超出 0~1，已截断")
			new_volume = clampf(volume, 0.0, 1.0)

	var new_graduation_seen: bool = false
	if document.has("graduation_seen"):
		if typeof(document["graduation_seen"]) != TYPE_BOOL:
			return "进度文件 graduation_seen 必须是布尔值，已使用默认值"
		new_graduation_seen = bool(document["graduation_seen"])

	# 全部字段校验通过后才替换，避免半成品污染当前进度。
	completed_levels = new_levels
	settings = {"volume": new_volume}
	graduation_seen = new_graduation_seen
	return "；".join(notes)


func save() -> String:
	var parent: String = path.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent):
		var make_error: Error = DirAccess.make_dir_recursive_absolute(parent)
		if make_error != OK and not DirAccess.dir_exists_absolute(parent):
			return "无法创建进度目录 %s（错误 %d）" % [parent, make_error]
	return SaveManagerScript.write_atomic_text(path, JSON.stringify(to_dict(), "  ", true))


func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"completed_levels": completed_levels.duplicate(),
		"settings": {"volume": get_volume()},
		"graduation_seen": graduation_seen,
	}


## 首次通关返回 true；已通关返回 false。
func mark_completed(level_id: String) -> bool:
	if level_id == "" or completed_levels.has(level_id):
		return false
	completed_levels.append(level_id)
	return true


func is_completed(level_id: String) -> bool:
	return completed_levels.has(level_id)


## 首次标记「装机完成」反馈已显示返回 true；已显示过返回 false。
func mark_graduation_seen() -> bool:
	if graduation_seen:
		return false
	graduation_seen = true
	return true


func is_graduation_seen() -> bool:
	return graduation_seen


func get_completed_levels() -> Array[String]:
	return completed_levels.duplicate()


func get_volume() -> float:
	return clampf(float(settings.get("volume", DEFAULT_VOLUME)), 0.0, 1.0)


## 音量限制在 0~1；非有限数字返回 false 且不修改。
func set_volume(value: float) -> bool:
	if not is_finite(value):
		return false
	settings["volume"] = clampf(value, 0.0, 1.0)
	return true


func _apply_defaults() -> void:
	completed_levels = []
	settings = {"volume": DEFAULT_VOLUME}
	graduation_seen = false


static func _is_number(value: Variant) -> bool:
	var value_type: int = typeof(value)
	return value_type == TYPE_INT or value_type == TYPE_FLOAT


static func _is_integral_number(value: Variant) -> bool:
	var value_type: int = typeof(value)
	if value_type == TYPE_INT:
		return true
	if value_type == TYPE_FLOAT:
		var number: float = value
		return is_finite(number) and is_equal_approx(number, round(number))
	return false
