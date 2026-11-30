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
## T-029 / AC-006-6：6 项 ×44px + 5×4px = 284px ≤ 场景 Palette 的 292px 高，
## 保证单列 6 项完整落在元件栏区域内，不再压住下方目标真值表。
const ENTRY_MIN_SIZE: Vector2 = Vector2(160, 44)
const ENTRY_SEPARATION: int = 4

var _entries: Array = []
var _built: bool = false


func _ready() -> void:
	ensure_entries()


## 幂等：测试可脱离场景树直接调用。
func ensure_entries() -> void:
	if _built:
		return
	_built = true
	add_theme_constant_override("separation", ENTRY_SEPARATION)
	for component_type in ENTRY_ORDER:
		var entry := PaletteEntry.new(component_type, self)
		entry.custom_minimum_size = ENTRY_MIN_SIZE
		entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(entry)
		_entries.append(entry)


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


## 校验类型后广播拖拽开始；未知类型不广播并返回 false。
func request_drag(component_type: String) -> bool:
	if not ComponentRegistry.is_known_type(component_type):
		return false
	component_drag_started.emit(component_type)
	return true


class PaletteEntry extends Control:
	var component_type: String = ""
	var _palette = null
	var _hovered: bool = false

	func _init(type: String, palette) -> void:
		component_type = type
		_palette = palette
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_DRAG
		mouse_entered.connect(_on_hover_changed.bind(true))
		mouse_exited.connect(_on_hover_changed.bind(false))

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
		# 类型色带只占左侧 6px，保持彩色小面积。
		draw_rect(Rect2(Vector2.ZERO, Vector2(6, size.y)), ComponentViewScript.get_type_color_for(component_type), true)
		var font: Font = get_theme_default_font()
		var baseline: float = round(size.y * 0.5 + float(PixelStyle.FONT_SIZE_BODY) * 0.35)
		draw_string(
			font,
			Vector2(16, baseline),
			ComponentRegistry.get_display_name(component_type),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			PixelStyle.FONT_SIZE_BODY,
			PixelStyle.TEXT
		)
		draw_rect(rect, PixelStyle.OUTLINE, false, 2.0)
