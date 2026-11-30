class_name ComponentInspector
extends Panel

## 元件详情栏（T-035 / AC-002-18 / AC-002-19 / D-025、D-026）。
## 单一事实来源：03-design §5「元件详情（工作台）」与 §2.2 数据模型。
## 只做展示与编辑入口：选中元件时显示只读 ID/类型/位置/旋转/端口/状态，
## 备注仅在 LineEdit 回车/失焦且当前仍显示同一元件时写模型（一次保存一步撤销），
## 旋转经 Canvas.rotate_component。画布选择归 Canvas；点击本栏控件不清空选择。
## 隐藏详情栏本身不回写备注：撤销/整图载入期间由 Canvas 设置抑制标记，避免旧文本污染。

const ComponentRegistry = preload("res://scripts/core/component_registry.gd")
const NOTE_MAX_LENGTH: int = 40

var _canvas: Variant = null
var _component_id: String = ""
var _ready_done: bool = false
## Canvas 在撤销/重做/整图载入/重置期间置位，禁止备注写回（T-035 返工 P1）。
var _suppress_note_save: bool = false

var _title_label: Label = null
var _close_button: Button = null
var _id_value: Label = null
var _type_value: Label = null
var _position_value: Label = null
var _rotation_value: Label = null
var _ports_value: Label = null
var _state_value: Label = null
var _note_edit: LineEdit = null
var _note_error_label: Label = null
var _rotate_ccw_button: Button = null
var _rotate_cw_button: Button = null
var _hint_label: Label = null


func _ready() -> void:
	ensure_ready()


## 幂等初始化；测试可脱离场景树直接调用（与 canvas/palette 同一模式）。
func ensure_ready() -> void:
	if _ready_done:
		return
	_ready_done = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_title_label = get_node_or_null("Margin/Root/Header/Title") as Label
	_close_button = get_node_or_null("Margin/Root/Header/CloseButton") as Button
	_id_value = get_node_or_null("Margin/Root/Scroll/Content/BasicGrid/IdValue") as Label
	_type_value = get_node_or_null("Margin/Root/Scroll/Content/BasicGrid/TypeValue") as Label
	_position_value = get_node_or_null("Margin/Root/Scroll/Content/BasicGrid/PositionValue") as Label
	_rotation_value = get_node_or_null("Margin/Root/Scroll/Content/BasicGrid/RotationValue") as Label
	_state_value = get_node_or_null("Margin/Root/Scroll/Content/PortGrid/StateValue") as Label
	_ports_value = get_node_or_null("Margin/Root/Scroll/Content/PortGrid/PortsValue") as Label
	_note_edit = get_node_or_null("Margin/Root/Scroll/Content/NoteEdit") as LineEdit
	_note_error_label = get_node_or_null("Margin/Root/Scroll/Content/NoteError") as Label
	_rotate_ccw_button = get_node_or_null("Margin/Root/Scroll/Content/RotateRow/RotateCcw") as Button
	_rotate_cw_button = get_node_or_null("Margin/Root/Scroll/Content/RotateRow/RotateCw") as Button
	_hint_label = get_node_or_null("Margin/Root/Scroll/Content/HintLabel") as Label

	if _note_edit != null:
		_note_edit.max_length = NOTE_MAX_LENGTH
		_note_edit.text_submitted.connect(_on_note_submitted)
		_note_edit.focus_exited.connect(_on_note_focus_exited)
	if _close_button != null:
		_close_button.pressed.connect(_on_close_pressed)
	if _rotate_ccw_button != null:
		_rotate_ccw_button.pressed.connect(_on_rotate_ccw)
	if _rotate_cw_button != null:
		_rotate_cw_button.pressed.connect(_on_rotate_cw)
	if _hint_label != null:
		_hint_label.text = "R 顺转 · Shift+R 逆转 · Esc 关闭"


## 绑定画布（T-035）：订阅选择/图变化；初始隐藏。
func bind_canvas(canvas: Variant) -> void:
	ensure_ready()
	_canvas = canvas
	if canvas == null:
		return
	if canvas.has_signal("selection_changed"):
		var selection_callable := Callable(self, "_on_selection_changed")
		if not canvas.is_connected("selection_changed", selection_callable):
			canvas.connect("selection_changed", selection_callable)
	if canvas.has_signal("graph_changed"):
		var graph_callable := Callable(self, "_on_graph_changed")
		if not canvas.is_connected("graph_changed", graph_callable):
			canvas.connect("graph_changed", graph_callable)
	hide_inspector()


## 撤销/重做/整图载入期间由 Canvas 调用；抑制备注写回（T-035 返工 P1）。
func set_suppress_note_save(value: bool) -> void:
	_suppress_note_save = value


func is_note_save_suppressed() -> bool:
	return _suppress_note_save


func is_showing() -> bool:
	return visible


func get_component_id() -> String:
	return _component_id


func get_note_edit() -> LineEdit:
	ensure_ready()
	return _note_edit


func get_close_button() -> Button:
	ensure_ready()
	return _close_button


func get_title_text() -> String:
	ensure_ready()
	return _title_label.text if _title_label != null else ""


func get_rotate_cw_button() -> Button:
	ensure_ready()
	return _rotate_cw_button


func get_rotate_ccw_button() -> Button:
	ensure_ready()
	return _rotate_ccw_button


func get_id_text() -> String:
	ensure_ready()
	return _id_value.text if _id_value != null else ""


func get_type_text() -> String:
	ensure_ready()
	return _type_value.text if _type_value != null else ""


func get_position_text() -> String:
	ensure_ready()
	return _position_value.text if _position_value != null else ""


func get_rotation_text() -> String:
	ensure_ready()
	return _rotation_value.text if _rotation_value != null else ""


func get_ports_text() -> String:
	ensure_ready()
	return _ports_value.text if _ports_value != null else ""


func get_state_text() -> String:
	ensure_ready()
	return _state_value.text if _state_value != null else ""


func get_note_error_text() -> String:
	ensure_ready()
	return _note_error_label.text if _note_error_label != null else ""


## 显示指定元件（内部入口）；选择变化时由 Canvas.selection_changed 驱动。
func show_component(component_id: String) -> void:
	ensure_ready()
	_component_id = component_id
	if not refresh():
		_hide_without_commit()
		return
	visible = true


## 隐藏详情栏（选中清空/选导线/Esc）；不回写备注（只在失焦/回车保存）。
func hide_inspector() -> void:
	ensure_ready()
	_hide_without_commit()


## 从模型读取当前元件并刷新所有只读字段；元件不存在返回 false。
func refresh() -> bool:
	ensure_ready()
	if _canvas == null or _component_id == "":
		return false
	var graph: Variant = _canvas.get_graph()
	if graph == null:
		return false
	var component: Variant = graph.get_component(_component_id)
	if component == null:
		return false
	var component_type: String = String(component["type"])
	var definition: Variant = ComponentRegistry.get_def(component_type)
	if _title_label != null:
		_title_label.text = "元件详情"
	if _id_value != null:
		_id_value.text = _component_id
	if _type_value != null:
		_type_value.text = ComponentRegistry.get_display_name(component_type)
	if _position_value != null:
		var grid_pos: Vector2i = component["pos"]
		_position_value.text = "(%d, %d)" % [grid_pos.x, grid_pos.y]
	if _rotation_value != null:
		_rotation_value.text = "%d°" % int(component.get("rotation", 0))
	if _ports_value != null:
		var port_names: Array[String] = []
		if definition != null:
			for port_name in definition.input_ports:
				port_names.append("%s(入)" % String(port_name))
			for port_name in definition.output_ports:
				port_names.append("%s(出)" % String(port_name))
		_ports_value.text = " ".join(port_names) if not port_names.is_empty() else "无"
	if _state_value != null:
		_state_value.text = _state_text(component, definition)
	if _note_edit != null:
		# 正在输入时不覆盖用户内容；其余情况与模型一致。
		if not _note_edit.has_focus():
			_note_edit.text = String(component.get("note", ""))
	_clear_note_error()
	return true


## 回车/失焦保存入口（测试可直接调用）。
func commit_note() -> void:
	_commit_pending_note()


func _state_text(component: Dictionary, definition: Variant) -> String:
	if definition != null and definition.stateful:
		return "开" if bool(component.get("state", false)) else "关"
	var view: Variant = _canvas.get_component_view(_component_id) if _canvas != null else null
	var high: bool = view != null and is_instance_valid(view) and view.is_high()
	return "高" if high else "低"


## 只在「当前仍显示同一元件 + 文本确实变化 + 未抑制」时保存备注（T-035 返工 P1）。
func _commit_pending_note() -> void:
	if _suppress_note_save:
		return
	if not visible:
		return
	if _canvas == null or _component_id == "" or _note_edit == null:
		return
	var selection: Variant = _canvas.get_selection()
	if selection == null or not selection.is_component():
		return
	if String(selection.get_id()) != _component_id:
		return
	var graph: Variant = _canvas.get_graph()
	var component: Variant = graph.get_component(_component_id) if graph != null else null
	if component == null:
		return
	var text: String = _note_edit.text
	if text == String(component.get("note", "")):
		return
	var ok: bool = bool(_canvas.set_component_note(_component_id, text))
	if ok:
		_clear_note_error()
	else:
		_show_note_error(String(_canvas.get_last_message()))
		_reset_note_text()


func _reset_note_text() -> void:
	if _canvas == null or _component_id == "" or _note_edit == null:
		return
	var graph: Variant = _canvas.get_graph()
	var component: Variant = graph.get_component(_component_id) if graph != null else null
	if component != null:
		_note_edit.text = String(component.get("note", ""))


func _show_note_error(message: String) -> void:
	if _note_error_label != null:
		_note_error_label.text = message
		_note_error_label.visible = message != ""


func _clear_note_error() -> void:
	if _note_error_label != null:
		_note_error_label.text = ""
		_note_error_label.visible = false


func _hide_without_commit() -> void:
	_component_id = ""
	visible = false


## 详情栏上的滚轮由本栏消费，避免冒泡到画布触发缩放（T-035 返工）。
func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mouse: InputEventMouseButton = event
	if not mouse.pressed:
		return
	if mouse.button_index == MOUSE_BUTTON_WHEEL_UP or mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		accept_event()


func _on_selection_changed() -> void:
	ensure_ready()
	if _canvas == null:
		hide_inspector()
		return
	var selection: Variant = _canvas.get_selection()
	if selection != null and selection.is_component():
		show_component(String(selection.get_id()))
	else:
		hide_inspector()


func _on_graph_changed() -> void:
	if not visible or _canvas == null or _component_id == "":
		return
	var graph: Variant = _canvas.get_graph()
	if graph == null or graph.get_component(_component_id) == null:
		_hide_without_commit()
		return
	refresh()


func _on_note_submitted(_text: String) -> void:
	_commit_pending_note()


func _on_note_focus_exited() -> void:
	_commit_pending_note()


func _on_close_pressed() -> void:
	# 关闭 × 等同 Esc：先提交未失焦备注（受同一元件/文本变化/抑制约束），再隐藏。
	_commit_pending_note()
	if _canvas != null and _canvas.has_method("clear_selection"):
		_canvas.clear_selection()
	else:
		hide_inspector()


func _on_rotate_cw() -> void:
	if _canvas == null or _component_id == "":
		return
	_canvas.rotate_component(_component_id, 1)
	refresh()


func _on_rotate_ccw() -> void:
	if _canvas == null or _component_id == "":
		return
	_canvas.rotate_component(_component_id, -1)
	refresh()
