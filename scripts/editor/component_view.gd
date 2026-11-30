class_name ComponentView
extends Node2D

## 元件视图（T-004、T-021 / R-001、R-002、R-007）。
## 单一事实来源：LosAngelousDocs/03-design.md §2.1（端口）与 §6（视觉规范）。
## 只负责把模型数据画出来；不参与求值、拖放、连线或存档（分别归 T-003/T-005/T-009）。
## 六类元件统一 64x64 矩形体（AC-007-7 / D-015）：类型只由顶部 10px 色带、标签与
## 端口数量/编号区分，不使用 D 形/三角/盾形等异形外轮廓；原点在左上角。
## 端口位置一律从 ComponentDef 读取，不硬编码端口数。

const PixelStyle = preload("res://scripts/ui/pixel_style.gd")
const ComponentRegistry = preload("res://scripts/core/component_registry.gd")

## 统一矩形体契约：所有已注册元件的 get_body_shape() 都返回该值。
const BODY_SHAPE_RECT: String = "rect"

## 类型标签（03-design §6.2）：唯一的文字类型标识，居中绘制在色带下方。
const TYPE_LABELS: Dictionary = {
	"input_switch": "SW",
	"output_lamp": "LAMP",
	"and_gate": "AND",
	"or_gate": "OR",
	"not_gate": "NOT",
	"xor_gate": "XOR",
}

const LABEL_FONT_SIZE: int = 16
const LABEL_BASELINE_Y: int = 34
const PORT_NUMBER_FONT_SIZE: int = 12
## 元件名称小字（T-045 / AC-002-22）：元件正上方、居中、不随旋转，空名不绘制。
const NAME_FONT_SIZE: int = 12
## 常规基线：元件体顶部上方 10px，避开选中虚线框（grow 4px）。
const NAME_BASELINE_Y: float = -10.0
## 元件贴近元件层顶部（position.y 很小时）把名称下移，避免被画布顶部裁剪；
## 保证字形顶端至少在元件层 y=3 以上。
const NAME_TOP_SAFE: float = 12.0

var component_type: String = ""
var _def: Variant = null
var _port_positions: Dictionary = {}
var _high: bool = false
var _selected: bool = false
var _error: bool = false
## 元件显示名称（T-045 / AC-002-22）；空串表示不显示。
var _display_name: String = ""
## 视图旋转（T-035 / AC-002-19 / D-026）：0/90/180/270，仅端口位置随动，标签保持正向。
var _rotation: int = 0


## 按类型初始化视图；未知类型返回 false 并清空端口。
func setup(type: String) -> bool:
	var definition: Variant = ComponentRegistry.get_def(type)
	if definition == null:
		component_type = ""
		_def = null
		_port_positions.clear()
		queue_redraw()
		return false
	component_type = type
	_def = definition
	_high = false
	_selected = false
	_error = false
	_rotation = 0
	_display_name = ""
	_rebuild_port_positions()
	queue_redraw()
	return true


## 设置元件名称小字（T-045 / AC-002-22）；空串不显示，节点本身不旋转。
func set_display_name(value: String) -> void:
	if _display_name == value:
		return
	_display_name = value
	queue_redraw()


func get_display_name() -> String:
	return _display_name


func get_name_font_size() -> int:
	return NAME_FONT_SIZE


## 名称基线 y：常规在元件体顶部上方 10px；元件贴近顶部时下移避免裁剪。
func get_name_baseline_y() -> float:
	return maxf(NAME_BASELINE_Y, NAME_TOP_SAFE - position.y)


## 设置视图旋转（T-035 / AC-002-19）：0/90/180/270 循环；只重建端口位置，标签仍正向绘制。
## 命名避开 Node2D 原生 set_rotation/get_rotation，元件节点本身保持 0°。
func set_view_rotation(value: int) -> void:
	var normalized: int = _normalize_rotation(value)
	if _rotation == normalized:
		return
	_rotation = normalized
	_rebuild_port_positions()
	queue_redraw()


func get_view_rotation() -> int:
	return _rotation


static func _normalize_rotation(value: int) -> int:
	return ((value % 360) + 360) % 360


func get_body_size() -> Vector2:
	return Vector2(PixelStyle.COMPONENT_SIZE, PixelStyle.COMPONENT_SIZE)


func get_body_color() -> Color:
	return PixelStyle.COMPONENT_BODY


func get_outline_color() -> Color:
	return PixelStyle.OUTLINE


func get_outline_width() -> int:
	return PixelStyle.OUTLINE_WIDTH


func get_type_strip_height() -> int:
	return PixelStyle.TYPE_STRIP_HEIGHT


func get_port_diameter() -> int:
	return PixelStyle.PORT_SIZE


func get_port_hotzone_size() -> int:
	return PixelStyle.PORT_HOTZONE


## 六类元件的类型色（03-design §6.1）。未知类型回退为次要文本灰。
static func get_type_color_for(type: String) -> Color:
	match type:
		"input_switch":
			return PixelStyle.TYPE_SWITCH
		"output_lamp":
			return PixelStyle.TYPE_LIGHT
		"and_gate":
			return PixelStyle.TYPE_AND
		"or_gate":
			return PixelStyle.TYPE_OR
		"not_gate":
			return PixelStyle.TYPE_NOT
		"xor_gate":
			return PixelStyle.TYPE_XOR
		_:
			return PixelStyle.TEXT_SECONDARY


func get_type_color() -> Color:
	return get_type_color_for(component_type)


## 类型标签（SW/LAMP/AND/OR/NOT/XOR）；未知类型返回空串。
static func get_label_for(type: String) -> String:
	return String(TYPE_LABELS.get(type, ""))


func get_label() -> String:
	return get_label_for(component_type)


## 元件体外轮廓形状；所有已注册元件统一为 "rect"（AC-007-7 / D-015）。
func get_body_shape() -> String:
	return BODY_SHAPE_RECT if component_type != "" else ""


## 元件体外轮廓角点（左上、右上、右下、左下），共 4 个矩形角点；
## 未初始化时为空数组。异形轮廓会在这里暴露为更多/非矩形点。
func get_body_outline() -> PackedVector2Array:
	if component_type == "":
		return PackedVector2Array()
	var size: Vector2 = get_body_size()
	return PackedVector2Array([
		Vector2.ZERO,
		Vector2(size.x, 0.0),
		size,
		Vector2(0.0, size.y),
	])


## 端口名 → 编号：输入按 ComponentDef 顺序为 "1".."n"，输出为 "1".."m"。
func get_port_numbers() -> Dictionary:
	var numbers: Dictionary = {}
	if _def == null:
		return numbers
	for index in range(_def.input_ports.size()):
		numbers[String(_def.input_ports[index])] = str(index + 1)
	for index in range(_def.output_ports.size()):
		numbers[String(_def.output_ports[index])] = str(index + 1)
	return numbers


## 端口名 → 元件局部坐标（左上角为原点）；无端口时为空字典。
func get_port_positions() -> Dictionary:
	return _port_positions.duplicate()


func has_port(port_name: String) -> bool:
	return _port_positions.has(port_name)


func get_port_position(port_name: String) -> Vector2:
	return _port_positions.get(port_name, Vector2.ZERO)


## 端口热区（>= 24x24，03-design §6.2）；未知端口返回空 Rect2。
func get_port_hotzone(port_name: String) -> Rect2:
	if not _port_positions.has(port_name):
		return Rect2()
	var half: float = float(PixelStyle.PORT_HOTZONE) * 0.5
	var position: Vector2 = _port_positions[port_name]
	return Rect2(position - Vector2(half, half), Vector2.ONE * float(PixelStyle.PORT_HOTZONE))


## 高/低电平（03-design §6.1）：高 #16A34A / 低 #A8ADB3。
func set_level(is_high: bool) -> void:
	if _high == is_high:
		return
	_high = is_high
	queue_redraw()


func is_high() -> bool:
	return _high


func get_level_color() -> Color:
	return PixelStyle.LEVEL_HIGH if _high else PixelStyle.LEVEL_LOW


## 灯只在自身为 output_lamp 且输入为高电平时点亮（光晕 + 亮色）。
func is_lamp_lit() -> bool:
	return component_type == ComponentRegistry.OUTPUT_LAMP and _high


func set_selected(value: bool) -> void:
	if _selected == value:
		return
	_selected = value
	queue_redraw()


func is_selected() -> bool:
	return _selected


## 错误态视觉钩子；T-003 的振荡标记也复用该接口。
func set_error(value: bool) -> void:
	if _error == value:
		return
	_error = value
	queue_redraw()


func set_oscillating(value: bool) -> void:
	set_error(value)


func is_error() -> bool:
	return _error


func _rebuild_port_positions() -> void:
	_port_positions.clear()
	if _def == null:
		return
	var body_size: Vector2 = get_body_size()
	var inputs: Array = _def.input_ports
	for index in range(inputs.size()):
		var port_name: String = String(inputs[index])
		_port_positions[port_name] = _rotate_about_center(Vector2(0.0, _port_offset(body_size.y, index, inputs.size())))
	var outputs: Array = _def.output_ports
	for index in range(outputs.size()):
		var port_name: String = String(outputs[index])
		_port_positions[port_name] = _rotate_about_center(Vector2(body_size.x, _port_offset(body_size.y, index, outputs.size())))


## 绕 64×64 中心 (32,32) 按 90° 步进顺时针旋转端口（T-035 / AC-002-19）。
## 屏幕坐标 y 向下：顺时针 90° 把 (dx,dy) 映射为 (-dy,dx)。方形元件旋转后端口仍落在边上。
func _rotate_about_center(point: Vector2) -> Vector2:
	var center: Vector2 = get_body_size() * 0.5
	var offset: Vector2 = point - center
	var steps: int = int(_rotation / 90) % 4
	for _index in range(steps):
		offset = Vector2(-offset.y, offset.x)
	return center + offset


## 在边上均匀分布端口并取整，保证 1x 下落在整数像素。
static func _port_offset(length: float, index: int, count: int) -> float:
	return round(length * float(index + 1) / float(count + 1))


func _draw() -> void:
	if component_type == "" or _def == null:
		return
	var body: Rect2 = Rect2(Vector2.ZERO, get_body_size())

	# 灯点亮光晕：画在元件体外的 2px 环，不遮挡主体。
	if is_lamp_lit():
		draw_rect(body.grow(4.0), PixelStyle.TYPE_LIGHT, false, 2.0)

	draw_rect(body, PixelStyle.COMPONENT_BODY, true)
	# 顶部类型色带（10px），只作类型提示的小面积彩色。
	draw_rect(Rect2(Vector2.ZERO, Vector2(body.size.x, float(PixelStyle.TYPE_STRIP_HEIGHT))), get_type_color(), true)

	# 统一矩形体：内部只有标签与状态小图元，没有异形轮廓。
	_draw_label()
	_draw_state_indicator()

	# 统一 2px 黑色描边，最后画以盖住内部图形溢出的部分。
	draw_rect(body, PixelStyle.OUTLINE, false, float(PixelStyle.OUTLINE_WIDTH))

	_draw_ports()
	_draw_port_numbers()
	_draw_name()

	if _selected:
		_draw_dashed_rect(body.grow(4.0), PixelStyle.SELECTION, float(PixelStyle.SELECTION_WIDTH))
	if _error:
		draw_rect(body.grow(6.0), PixelStyle.ERROR, false, 3.0)


## 类型标签居中绘制在色带下方，是六类元件唯一的文字类型标识。
func _draw_label() -> void:
	var text: String = get_label()
	if text == "":
		return
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, LABEL_FONT_SIZE)
	var position: Vector2 = Vector2(
		round((get_body_size().x - text_size.x) * 0.5),
		float(LABEL_BASELINE_Y)
	)
	draw_string(font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, LABEL_FONT_SIZE, PixelStyle.TEXT)


## 状态小图元（开关拨片、灯亮指示）：只改变内部小方块的颜色/位置，
## 不改变 64x64 矩形外轮廓（D-015）。选中/错误/电平钩子保持不变。
func _draw_state_indicator() -> void:
	match component_type:
		"input_switch":
			var track: Rect2 = Rect2(Vector2(18, 46), Vector2(28, 12))
			draw_rect(track, PixelStyle.FILL_SECONDARY, true)
			draw_rect(track, PixelStyle.OUTLINE, false, 2.0)
			var knob_x: float = 34.0 if _high else 20.0
			draw_rect(Rect2(Vector2(knob_x, 47), Vector2(10, 10)), get_level_color(), true)
		"output_lamp":
			var lamp: Rect2 = Rect2(Vector2(46, 46), Vector2(12, 12))
			draw_rect(lamp, PixelStyle.TYPE_LIGHT if is_lamp_lit() else PixelStyle.FILL_SECONDARY, true)
			draw_rect(lamp, PixelStyle.OUTLINE, false, 2.0)


func _draw_ports() -> void:
	var radius: float = float(PixelStyle.PORT_SIZE) * 0.5
	for port_name in _port_positions:
		var position: Vector2 = _port_positions[port_name]
		draw_circle(position, radius + 1.0, PixelStyle.OUTLINE)
		draw_circle(position, radius, get_level_color())


## 端口编号：按端口所在边贴边绘制（T-035 返工 P3：旋转后编号随边）。
## 左/右端口贴左/右边缘；上/下端口居中于端口 x 并收进元件体内。
func _draw_port_numbers() -> void:
	var numbers: Dictionary = get_port_numbers()
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var body_size: Vector2 = get_body_size()
	var inset: float = 4.0
	for port_name in _port_positions:
		var number: String = String(numbers.get(port_name, ""))
		if number == "":
			continue
		var text_size: Vector2 = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1.0, PORT_NUMBER_FONT_SIZE)
		var port_position: Vector2 = _port_positions[port_name]
		var draw_position: Vector2
		if port_position.x <= 0.5:
			draw_position = Vector2(inset, round(port_position.y + float(PORT_NUMBER_FONT_SIZE) * 0.35))
		elif port_position.x >= body_size.x - 0.5:
			draw_position = Vector2(round(body_size.x - inset - text_size.x), round(port_position.y + float(PORT_NUMBER_FONT_SIZE) * 0.35))
		elif port_position.y <= 0.5:
			draw_position = Vector2(round(port_position.x - text_size.x * 0.5), inset + float(PORT_NUMBER_FONT_SIZE))
		else:
			draw_position = Vector2(round(port_position.x - text_size.x * 0.5), round(body_size.y - inset))
		draw_string(font, draw_position, number, HORIZONTAL_ALIGNMENT_LEFT, -1.0, PORT_NUMBER_FONT_SIZE, PixelStyle.TEXT_SECONDARY)


## 名称绘制基线位置（T-045 / AC-002-22）：水平居中、默认在元件体顶部上方 10px；
## 贴近元件层顶部时下移。供测试断言位置，绘制与查询共用同一计算。
func get_name_draw_position() -> Vector2:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return Vector2.ZERO
	var text_size: Vector2 = font.get_string_size(
		_display_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, NAME_FONT_SIZE
	)
	return Vector2(
		round((get_body_size().x - text_size.x) * 0.5),
		get_name_baseline_y()
	)


## 元件名称小字（T-045 / AC-002-22）：居中绘制在元件体正上方，
## 只随元件位置移动、不随视图旋转；空名不绘制；顶部元件下移避免画布裁剪。
func _draw_name() -> void:
	if _display_name == "":
		return
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	draw_string(
		font,
		get_name_draw_position(),
		_display_name,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		NAME_FONT_SIZE,
		PixelStyle.TEXT_SECONDARY
	)


func _draw_dashed_rect(rect: Rect2, color: Color, width: float) -> void:
	var dash: float = 6.0
	draw_dashed_line(rect.position, Vector2(rect.end.x, rect.position.y), color, width, dash)
	draw_dashed_line(Vector2(rect.end.x, rect.position.y), rect.end, color, width, dash)
	draw_dashed_line(rect.end, Vector2(rect.position.x, rect.end.y), color, width, dash)
	draw_dashed_line(Vector2(rect.position.x, rect.end.y), rect.position, color, width, dash)
