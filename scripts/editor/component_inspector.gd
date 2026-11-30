class_name ComponentInspector
extends Panel

## 元件详情栏（T-035 / T-045 / AC-002-18 / AC-002-19 / AC-002-22 / AC-002-23 / D-025、D-026、D-036）。
## 单一事实来源：03-design §5「元件详情（工作台）」与 §2.2 数据模型。
## 只做展示与编辑入口：选中元件时显示只读 ID/类型/位置/旋转/端口/状态，
## 名称与备注仅在 LineEdit 回车/失焦且当前仍显示同一元件时写模型（一次保存一步撤销），
## 旋转经 Canvas.rotate_component。画布选择归 Canvas；点击本栏控件不清空选择。
## 隐藏详情栏本身不回写字段：撤销/整图载入期间由 Canvas 设置抑制标记，避免旧文本污染。
## 触屏聚焦名称/备注时按软键盘高度收缩内容区并滚动到字段，保证输入框不被键盘遮挡
## （T-045 / AC-002-23）；PC 无软键盘高度时不改变布局。

const ComponentRegistry = preload("res://scripts/core/component_registry.gd")
const NOTE_MAX_LENGTH: int = 40
const NAME_MAX_LENGTH: int = 24
## 软键盘遮挡的兜底高度（T-045 / AC-002-23）：移动端报 0 时按此预留。
const KEYBOARD_FALLBACK_HEIGHT: int = 280
## 场景 Margin 默认下边距（与 component_inspector.tscn 一致）。
const BASE_MARGIN_BOTTOM: int = 4
## 键盘收缩后至少保留的内容高度：下边距 4 + 标题 44 + 间隔 2 + 一个 44px 输入框。
const KEYBOARD_MIN_CONTENT_HEIGHT: int = 4 + 44 + 2 + 44

var _canvas: Variant = null
var _component_id: String = ""
var _ready_done: bool = false
## Canvas 在撤销/重做/整图载入/重置期间置位，禁止名称/备注写回（T-035 返工 P1）。
var _suppress_note_save: bool = false
## 当前应用的键盘预留高度与测试注入值（-1 = 读取真实 DisplayServer）。
var _applied_keyboard_inset: int = 0
var _keyboard_height_override: int = -1

var _title_label: Label = null
var _close_button: Button = null
var _id_value: Label = null
var _type_value: Label = null
var _position_value: Label = null
var _rotation_value: Label = null
var _ports_value: Label = null
var _state_value: Label = null
var _margin: MarginContainer = null
var _scroll: ScrollContainer = null
var _name_edit: LineEdit = null
var _name_error_label: Label = null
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
	_margin = get_node_or_null("Margin") as MarginContainer
	_scroll = get_node_or_null("Margin/Root/Scroll") as ScrollContainer
	_name_edit = get_node_or_null("Margin/Root/Scroll/Content/NameEdit") as LineEdit
	_name_error_label = get_node_or_null("Margin/Root/Scroll/Content/NameError") as Label
	_note_edit = get_node_or_null("Margin/Root/Scroll/Content/NoteEdit") as LineEdit
	_note_error_label = get_node_or_null("Margin/Root/Scroll/Content/NoteError") as Label
	_rotate_ccw_button = get_node_or_null("Margin/Root/Scroll/Content/RotateRow/RotateCcw") as Button
	_rotate_cw_button = get_node_or_null("Margin/Root/Scroll/Content/RotateRow/RotateCw") as Button
	_hint_label = get_node_or_null("Margin/Root/Scroll/Content/HintLabel") as Label

	if _name_edit != null:
		_name_edit.max_length = NAME_MAX_LENGTH
		_name_edit.text_submitted.connect(_on_name_submitted)
		_name_edit.focus_entered.connect(_on_name_focus_entered)
		_name_edit.focus_exited.connect(_on_name_focus_exited)
	if _note_edit != null:
		_note_edit.max_length = NOTE_MAX_LENGTH
		_note_edit.text_submitted.connect(_on_note_submitted)
		_note_edit.focus_entered.connect(_on_note_focus_entered)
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


## 撤销/重做/整图载入期间由 Canvas 调用；抑制名称/备注写回（T-035 返工 P1 / T-045）。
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


func get_name_edit() -> LineEdit:
	ensure_ready()
	return _name_edit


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


func get_name_error_text() -> String:
	ensure_ready()
	return _name_error_label.text if _name_error_label != null else ""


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
	if _name_edit != null:
		# 正在输入时不覆盖用户内容；其余情况与模型一致。
		if not _name_edit.has_focus():
			_name_edit.text = String(component.get("name", ""))
	if _note_edit != null:
		# 正在输入时不覆盖用户内容；其余情况与模型一致。
		if not _note_edit.has_focus():
			_note_edit.text = String(component.get("note", ""))
	_clear_name_error()
	_clear_note_error()
	return true


## 回车/失焦保存入口（测试可直接调用）。
func commit_note() -> void:
	_commit_pending_note()


## 名称回车/失焦保存入口（测试可直接调用）。
func commit_name() -> void:
	_commit_pending_name()


## 提交两个文本字段（Esc / 关闭 × 前调用），避免丢输入。
## 先快照两个输入框文本，避免先提交一方触发的 refresh 覆盖另一方未提交内容。
func commit_fields() -> void:
	var name_text: String = _name_edit.text if _name_edit != null else ""
	var note_text: String = _note_edit.text if _note_edit != null else ""
	_commit_pending_name(name_text)
	_commit_pending_note(note_text)


func _state_text(component: Dictionary, definition: Variant) -> String:
	if definition != null and definition.stateful:
		return "开" if bool(component.get("state", false)) else "关"
	var view: Variant = _canvas.get_component_view(_component_id) if _canvas != null else null
	var high: bool = view != null and is_instance_valid(view) and view.is_high()
	return "高" if high else "低"


## 只在「当前仍显示同一元件 + 文本确实变化 + 未抑制」时保存名称（T-045 / AC-002-22）。
func _commit_pending_name(text_override: Variant = null) -> void:
	if _suppress_note_save:
		return
	if not visible:
		return
	if _canvas == null or _component_id == "" or _name_edit == null:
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
	var text: String = String(text_override) if text_override != null else _name_edit.text
	if text == String(component.get("name", "")):
		return
	var ok: bool = bool(_canvas.set_component_name(_component_id, text))
	if ok:
		_clear_name_error()
	else:
		_show_name_error(String(_canvas.get_last_message()))
		_reset_name_text()


## 只在「当前仍显示同一元件 + 文本确实变化 + 未抑制」时保存备注（T-035 返工 P1）。
func _commit_pending_note(text_override: Variant = null) -> void:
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
	var text: String = String(text_override) if text_override != null else _note_edit.text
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


func _reset_name_text() -> void:
	if _canvas == null or _component_id == "" or _name_edit == null:
		return
	var graph: Variant = _canvas.get_graph()
	var component: Variant = graph.get_component(_component_id) if graph != null else null
	if component != null:
		_name_edit.text = String(component.get("name", ""))


func _show_name_error(message: String) -> void:
	if _name_error_label != null:
		_name_error_label.text = message
		_name_error_label.visible = message != ""


func _clear_name_error() -> void:
	if _name_error_label != null:
		_name_error_label.text = ""
		_name_error_label.visible = false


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
	_release_keyboard_inset()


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


func _on_note_focus_entered() -> void:
	_apply_keyboard_inset(_note_edit)


func _on_note_focus_exited() -> void:
	_commit_pending_note()
	_release_keyboard_inset()


func _on_name_submitted(_text: String) -> void:
	_commit_pending_name()


func _on_name_focus_entered() -> void:
	_apply_keyboard_inset(_name_edit)


func _on_name_focus_exited() -> void:
	_commit_pending_name()
	_release_keyboard_inset()


func _on_close_pressed() -> void:
	# 关闭 × 等同 Esc：先提交未失焦的名称/备注（受同一元件/文本变化/抑制约束），再隐藏。
	commit_fields()
	if _canvas != null and _canvas.has_method("clear_selection"):
		_canvas.clear_selection()
	else:
		hide_inspector()


## 软键盘安全（T-045 / AC-002-23）

## 纯函数：软键盘需要预留的高度。报正值直接用；移动端报 0 时用 280px 兜底；PC 为 0。
static func keyboard_reserved_height(display_height: int, is_mobile: bool) -> int:
	if display_height > 0:
		return display_height
	if is_mobile:
		return KEYBOARD_FALLBACK_HEIGHT
	return 0


## 纯函数：详情栏在键盘遮挡后仍可见的内容矩形（底部按 reserved 上移）。
static func visible_content_rect(panel_rect: Rect2, keyboard_inset: int) -> Rect2:
	var inset: float = float(maxi(0, keyboard_inset))
	return Rect2(
		panel_rect.position,
		Vector2(panel_rect.size.x, maxf(0.0, panel_rect.size.y - inset))
	)


## 测试注入键盘高度（>=0 覆盖真实值）；不改变 PC 路径之外的判定逻辑。
func set_keyboard_height_override(value: int) -> void:
	_keyboard_height_override = value


func clear_keyboard_height_override() -> void:
	_keyboard_height_override = -1


func get_applied_keyboard_inset() -> int:
	return _applied_keyboard_inset


func _query_keyboard_height() -> int:
	if _keyboard_height_override >= 0:
		return _keyboard_height_override
	if not DisplayServer.has_method("virtual_keyboard_get_height"):
		return 0
	var reported: int = int(DisplayServer.virtual_keyboard_get_height())
	if reported <= 0:
		return 0
	# DisplayServer 返回物理像素；UI 使用 canvas_items 逻辑坐标，按最终变换缩放换算。
	return _physical_to_logical_height(reported)


func _physical_to_logical_height(pixels: int) -> int:
	if not is_inside_tree():
		return pixels
	var transform: Transform2D = get_viewport().get_final_transform()
	var scale_y: float = absf(transform.get_scale().y)
	if scale_y <= 0.0 or is_equal_approx(scale_y, 1.0):
		return pixels
	return int(round(float(pixels) / scale_y))


func _is_mobile_platform() -> bool:
	return OS.has_feature("mobile")


## 聚焦文本字段：按键盘高度收缩内容区并滚动字段到可见区域；键盘关闭后恢复。
func _apply_keyboard_inset(field: Control) -> void:
	var reserved: int = keyboard_reserved_height(_query_keyboard_height(), _is_mobile_platform())
	# 至少保留「下边距 + 标题 + 间隔 + 一个输入框」，避免极端键盘高度把内容区压成 0。
	var panel_height: float = size.y if size.y > 0.0 else 472.0
	reserved = mini(reserved, maxi(0, int(panel_height) - KEYBOARD_MIN_CONTENT_HEIGHT))
	_applied_keyboard_inset = reserved
	if _margin != null:
		_margin.add_theme_constant_override("margin_bottom", BASE_MARGIN_BOTTOM + reserved)
	if reserved > 0 and field != null:
		_ensure_field_visible(field)


func _release_keyboard_inset() -> void:
	if _applied_keyboard_inset == 0:
		return
	_applied_keyboard_inset = 0
	if _margin != null:
		_margin.add_theme_constant_override("margin_bottom", BASE_MARGIN_BOTTOM)


## 等容器按新下边距完成布局，再把字段滚入可视区；失焦后不再滚动。
func _ensure_field_visible(field: Control) -> void:
	if _scroll == null or not is_inside_tree():
		return
	# 容器 sort 是延迟执行的，等两帧确保 ScrollContainer 已被压缩到键盘上方。
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(field) and field.has_focus():
		_scroll.ensure_control_visible(field)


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
