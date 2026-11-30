class_name ComponentPalette
extends VBoxContainer

## 元件栏（T-004 / R-002 / AC-002-1）。
## 只作为拖拽来源：条目被按下或开始引擎拖拽时发出 component_drag_started(type)，
## 画布放置、吸附、撤销由 T-005 负责。视觉遵循 03-design §6：黑白灰为主，彩色只作类型色带。

signal component_drag_started(component_type: String)

const PixelStyle = preload("res://scripts/ui/pixel_style.gd")
const ComponentRegistry = preload("res://scripts/core/component_registry.gd")
const ComponentViewScript = preload("res://scripts/editor/component_view.gd")

## 教学与调色顺序固定，便于玩家形成空间记忆。
const ENTRY_ORDER: Array[String] = [
	"input_switch",
	"output_lamp",
	"and_gate",
	"or_gate",
	"not_gate",
	"xor_gate",
]
## T-037 / AC-006-8 / D-030：悬浮工具栏只保留方形图标，名称放 tooltip。
## T-047 / AC-006-11：图标触控尺寸放大到 52×52，并给整条工具栏加 2px 外框悬浮面板；
## 6 项 ×52px + 5×8px = 352px，落在场景 Palette 的 352px 高区域内。
const ENTRY_MIN_SIZE: Vector2 = Vector2(52, 52)
const ENTRY_SEPARATION: int = 8
## 图标内缩与顶部/左侧类型色带尺寸（像素规范见 03-design §6.2）。
const ENTRY_ICON_INSET: float = 10.0
const ENTRY_ICON_SCALE: float = 0.5
const ENTRY_TYPE_BAND: float = 4.0
## T-047：整条工具栏外框：面板内边距 4px + 2px 描边（画在条目矩形之外，不参与布局）。
const FRAME_PADDING: float = 4.0
const FRAME_OUTLINE: float = 2.0
## L01 空栏提示的触摸屏蔽高度（提示为文字，仅按短行高度屏蔽）。
const HINT_BLOCK_HEIGHT: float = 56.0
## T-023 / AC-002-13：关卡白名单为空（如 L01 只需连线）时的短提示。
const EMPTY_FILTER_HINT: String = "本关只需连线"

var _entries: Array = []
var _built: bool = false
var _hint_label: Label = null
## 是否处于关卡白名单过滤状态；默认（编辑器/自由创造）全部可见。
var _filter_active: bool = false


func _ready() -> void:
	ensure_entries()
	if not resized.is_connected(queue_redraw):
		resized.connect(queue_redraw)


## T-047：整条工具栏的悬浮面板背景 + 2px 外框。矩形由确定性布局计算（不依赖
## VBox 子项 position 的更新时机），不改变 Palette 的布局矩形与触摸屏蔽区域。
func _draw() -> void:
	var frame: Rect2 = get_frame_rect_local()
	if frame.size.x <= 0.0 or frame.size.y <= 0.0:
		return
	draw_rect(frame, PixelStyle.PANEL, true)
	draw_rect(frame, PixelStyle.OUTLINE, false, FRAME_OUTLINE)


## 外框在 Palette 局部坐标中的矩形：可见图标/提示并集 + 4px 内边距。
## 过滤关只框住当前可见项；无可见项返回空 Rect2（不画框）。
func get_frame_rect_local() -> Rect2:
	var rects: Array = get_visible_item_rects_local()
	if rects.is_empty():
		return Rect2()
	var content: Rect2 = rects[0]
	for index in range(1, rects.size()):
		content = content.merge(rects[index])
	return Rect2(
		content.position - Vector2(FRAME_PADDING, FRAME_PADDING),
		content.size + Vector2(FRAME_PADDING * 2.0, FRAME_PADDING * 2.0)
	)


## 可见图标/提示的局部矩形：与触摸屏蔽同一套 y 累积布局，保证外框与命中区一致。
func get_visible_item_rects_local() -> Array:
	ensure_entries()
	var rects: Array = []
	var y: float = 0.0
	for entry in _entries:
		if not entry.visible:
			continue
		rects.append(Rect2(Vector2(0.0, y), ENTRY_MIN_SIZE))
		y += ENTRY_MIN_SIZE.y + float(ENTRY_SEPARATION)
	if is_hint_visible():
		rects.append(Rect2(Vector2(0.0, y), Vector2(ENTRY_MIN_SIZE.x, HINT_BLOCK_HEIGHT)))
	return rects


## 幂等：测试可脱离场景树直接调用。
func ensure_entries() -> void:
	if _built:
		return
	_built = true
	add_theme_constant_override("separation", ENTRY_SEPARATION)
	for component_type in ENTRY_ORDER:
		var entry := PaletteEntry.new(component_type, self)
		entry.custom_minimum_size = ENTRY_MIN_SIZE
		# T-037：固定 52×52 方形图标，不再随容器拉宽成文字条（T-047 放大）。
		entry.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		entry.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		add_child(entry)
		_entries.append(entry)
	# T-023：空白名单时显示一句短提示，保持 T-031 少文字风格。
	_hint_label = Label.new()
	_hint_label.text = EMPTY_FILTER_HINT
	_hint_label.visible = false
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", PixelStyle.TEXT_SECONDARY)
	add_child(_hint_label)


func get_entry_count() -> int:
	ensure_entries()
	return _entries.size()


func get_entry_types() -> Array[String]:
	ensure_entries()
	var types: Array[String] = []
	for entry in _entries:
		types.append(entry.component_type)
	return types


func get_entry(component_type: String) -> Variant:
	ensure_entries()
	for entry in _entries:
		if entry.component_type == component_type:
			return entry
	return null


# ---------------------------------------------------------------------------
# 关卡白名单过滤（T-023 / AC-002-13）
# ---------------------------------------------------------------------------

## 按关卡 `allowed_components` 只显示/启用白名单内条目；空列表保持 6 项数据但全部隐藏。
func set_allowed_types(allowed_types: Array) -> void:
	ensure_entries()
	_filter_active = true
	var allowed: Dictionary = {}
	for component_type in allowed_types:
		allowed[String(component_type)] = true
	for entry in _entries:
		entry.set_enabled(allowed.has(entry.component_type))
	_hint_label.visible = allowed.is_empty()
	queue_redraw()


## 撤销过滤（自由创造/编辑器）：六项全部可见可拖，隐藏提示。
func show_all_types() -> void:
	ensure_entries()
	_filter_active = false
	for entry in _entries:
		entry.set_enabled(true)
	_hint_label.visible = false
	queue_redraw()


func get_visible_entry_types() -> Array[String]:
	ensure_entries()
	var types: Array[String] = []
	for entry in _entries:
		if entry.is_enabled():
			types.append(entry.component_type)
	return types


func is_filter_active() -> bool:
	return _filter_active


func is_hint_visible() -> bool:
	ensure_entries()
	return _hint_label != null and _hint_label.visible


func get_hint_text() -> String:
	ensure_entries()
	return _hint_label.text if _hint_label != null else ""


## T-037 返工 P2：工具栏空白区不参与触摸屏蔽；只返回可见图标与可见提示的局部矩形。
## T-047：与 `get_frame_rect_local()` 共用同一套确定性布局，脱离场景树（测试）与入树结果一致。
func get_touch_block_rects_local() -> Array:
	return get_visible_item_rects_local()


## 校验类型后广播拖拽开始；未知或当前关卡不允许的类型不广播并返回 false。
func request_drag(component_type: String) -> bool:
	if not ComponentRegistry.is_known_type(component_type):
		return false
	var entry: Variant = get_entry(component_type)
	if entry != null and not entry.is_enabled():
		return false
	component_drag_started.emit(component_type)
	return true


class PaletteEntry extends Control:
	var component_type: String = ""
	var _palette = null
	var _hovered: bool = false
	var _enabled: bool = true

	func _init(type: String, palette) -> void:
		component_type = type
		_palette = palette
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_DRAG
		tooltip_text = ComponentRegistry.get_display_name(component_type)
		mouse_entered.connect(_on_hover_changed.bind(true))
		mouse_exited.connect(_on_hover_changed.bind(false))
		# T-037：方形按钮内画一个小号元件图标（64→32px），只用图形识别类型。
		var icon: Node2D = ComponentViewScript.new()
		icon.setup(component_type)
		icon.scale = Vector2(ENTRY_ICON_SCALE, ENTRY_ICON_SCALE)
		icon.position = Vector2(ENTRY_ICON_INSET, ENTRY_ICON_INSET)
		add_child(icon)

	## 关卡过滤：隐藏并禁用条目；隐藏项不接收输入，也不能作为拖拽来源。
	func set_enabled(enabled: bool) -> void:
		_enabled = enabled
		visible = enabled
		mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
		mouse_default_cursor_shape = Control.CURSOR_DRAG if enabled else Control.CURSOR_ARROW
		if _palette != null:
			_palette.queue_redraw()
		queue_redraw()

	func is_enabled() -> bool:
		return _enabled

	func _on_hover_changed(hovered: bool) -> void:
		_hovered = hovered
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var button := event as InputEventMouseButton
			if button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
				if _palette != null:
					_palette.request_drag(component_type)
				accept_event()

	## 引擎拖拽协议：返回的类型字典由 T-005 的画布在 drop 时读取。
	func _get_drag_data(_at_position: Vector2) -> Variant:
		var preview := ColorRect.new()
		preview.color = PixelStyle.COMPONENT_BODY
		preview.custom_minimum_size = Vector2(PixelStyle.COMPONENT_SIZE, PixelStyle.COMPONENT_SIZE)
		set_drag_preview(preview)
		return get_drag_payload()

	func get_drag_payload() -> Dictionary:
		return {"type": component_type, "source": "palette"}

	func _draw() -> void:
		var rect: Rect2 = Rect2(Vector2.ZERO, size)
		var background: Color = PixelStyle.FILL_SECONDARY if _hovered else PixelStyle.PANEL
		draw_rect(rect, background, true)
		# T-037：类型色带只占左侧 4px，小面积彩色；名称放 tooltip，按钮内不再排文字。
		draw_rect(
			Rect2(Vector2.ZERO, Vector2(ENTRY_TYPE_BAND, size.y)),
			ComponentViewScript.get_type_color_for(component_type),
			true
		)
		draw_rect(rect, PixelStyle.OUTLINE, false, 2.0)
