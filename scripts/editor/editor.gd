extends Control

## 编辑器场景装配（T-020 / CR-001 / R-002 / AC-002-1/9/10）。
## 单一事实来源：03-design §5「编辑器交互规格」——元件栏拖入 = 创建完整元件实例。
## 同时挂载 `Palette` 与 `Canvas` 并调用 `canvas.bind_palette(palette)`，
## 使引擎拖拽从元件栏到画布可创建带完整端口的 `ComponentView`；
## 画布的 placement_rejected 显示到 StatusLabel，作为「位置已被占用」的可见提示。
## 本场景只做装配，不做求值绑定（T-019）与关卡内容（T-008）。

var _canvas: Node = null
var _palette: Node = null
var _status_label: Label = null
var _ready_done: bool = false


func _ready() -> void:
	ensure_ready()


## 幂等初始化；测试可脱离场景树直接调用（与 canvas/palette 同一模式）。
func ensure_ready() -> void:
	if _ready_done:
		return
	_ready_done = true
	_palette = get_node_or_null("Palette")
	_canvas = get_node_or_null("Canvas")
	_status_label = get_node_or_null("StatusLabel") as Label
	if _canvas == null:
		return
	if _canvas.has_method("ensure_ready"):
		_canvas.ensure_ready()
	if _palette != null and _canvas.has_method("bind_palette"):
		_canvas.bind_palette(_palette)
	var callable := Callable(self, "_on_placement_rejected")
	if _canvas.has_signal("placement_rejected") and not _canvas.is_connected("placement_rejected", callable):
		_canvas.connect("placement_rejected", callable)


## 与 CanvasItem.get_canvas()（返回 RID）区分，避免覆盖引擎原生方法。
func get_editor_canvas() -> Node:
	ensure_ready()
	return _canvas


func get_palette() -> Node:
	ensure_ready()
	return _palette


func get_status_text() -> String:
	ensure_ready()
	return _status_label.text if _status_label != null else ""


func _on_placement_rejected(message: String) -> void:
	if _status_label != null:
		_status_label.text = message
