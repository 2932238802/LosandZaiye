class_name LocalShareService
extends "res://scripts/services/share_service.gd"

## 本地分享实现（03-design §4.3 / D-002）：publish/fetch 走作品码，list 返回本地存档。
## v0.1 不出网、不写剪贴板（复制由 UI 调用系统剪贴板完成），便于 headless 测试。

const CodecScript = preload("res://scripts/persistence/codec.gd")

## SaveManager 实例（可注入；为 null 时 list() 返回空）。
var _save_manager: Variant


func _init(save_manager: Variant = null) -> void:
	_save_manager = save_manager


func publish(doc: Variant) -> Dictionary:
	return CodecScript.encode_doc(doc)


func fetch(code: String) -> Dictionary:
	return CodecScript.decode_doc(code)


## query 支持 "name_contains"（字符串，可选）。
func list(query: Dictionary = {}) -> Array:
	if _save_manager == null or not _save_manager.has_method("list"):
		return []
	var entries: Array = _save_manager.list()
	var name_filter: String = str(query.get("name_contains", ""))
	if name_filter == "":
		return entries
	var filtered: Array = []
	for entry in entries:
		if str(entry.get("name", "")).contains(name_filter):
			filtered.append(entry)
	return filtered
