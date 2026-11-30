extends "res://tests/test_case.gd"

## 元件视觉与元件栏用例（T-004、T-021 / R-001、R-002、R-007）。
## 覆盖：64x64 统一矩形体与视觉常量、类型标签与端口编号、端口数量/位置来自 ComponentDef、
## 六类类型色、高/低电平与灯点亮、选中/错误态接口、元件栏六条目与拖拽信号（AC-002-1 的来源侧）。
## 实际绘制观感（颜色在屏幕上的效果）仍需 PC 运行与 UAT 截图，不在本用例内声称通过。

const PixelStyle = preload("res://scripts/ui/pixel_style.gd")
const ComponentRegistry = preload("res://scripts/core/component_registry.gd")

const COMPONENT_VIEW_SCENE: String = "res://scenes/editor/component_view.tscn"
const PALETTE_SCENE: String = "res://scenes/editor/palette.tscn"

const TYPES: Array[String] = [
	"input_switch",
	"output_lamp",
	"and_gate",
	"or_gate",
	"not_gate",
	"xor_gate",
]


func test_component_size_and_visual_tokens() -> void:
	var view = load(COMPONENT_VIEW_SCENE).instantiate()
	assert_true(view != null, "元件视图场景可实例化")
	if view == null:
		done()
		return

	assert_true(view.setup("and_gate"), "AND 视图初始化成功")
	assert_eq(view.get_body_size(), Vector2(64, 64), "元件体 64x64")
	assert_eq(PixelStyle.to_hex(view.get_body_color()), "#ffffff", "元件体白色")
	assert_eq(PixelStyle.to_hex(view.get_outline_color()), "#000000", "元件体黑色描边")
	assert_eq(view.get_outline_width(), 2, "描边 2px")
	assert_eq(view.get_type_strip_height(), 10, "顶部类型色带 10px")
	assert_eq(view.get_port_diameter(), 8, "端口直径 8px")
	assert_eq(view.get_port_hotzone_size(), 24, "端口热区 24px")
	view.free()
	done()


## AC-007-7 / D-015：六类元件统一 64x64 矩形体；
## 类型只由标签、顶部色带与端口数量/编号区分，外轮廓没有异形 path。
func test_uniform_rectangular_body() -> void:
	var view = load(COMPONENT_VIEW_SCENE).instantiate()
	assert_true(view != null, "元件视图场景可实例化")
	if view == null:
		done()
		return

	var expected_labels: Dictionary = {
		"input_switch": "SW",
		"output_lamp": "LAMP",
		"and_gate": "AND",
		"or_gate": "OR",
		"not_gate": "NOT",
		"xor_gate": "XOR",
	}
	var expected_outline: PackedVector2Array = PackedVector2Array([
		Vector2(0, 0), Vector2(64, 0), Vector2(64, 64), Vector2(0, 64),
	])

	for component_type in TYPES:
		assert_true(view.setup(component_type), "%s 视图初始化成功" % component_type)
		assert_eq(view.get_body_size(), Vector2(64, 64), "%s 统一 64x64" % component_type)
		assert_eq(view.get_body_shape(), "rect", "%s 矩形体形状" % component_type)
		assert_eq(view.get_body_outline(), expected_outline, "%s 外轮廓只有 4 个矩形角点" % component_type)
		assert_eq(view.get_label(), expected_labels[component_type], "%s 类型标签" % component_type)
		assert_eq(view.get_type_strip_height(), 10, "%s 顶部色带 10px" % component_type)
		assert_eq(view.get_outline_width(), 2, "%s 黑色描边 2px" % component_type)
		assert_eq(view.get_port_diameter(), 8, "%s 端口 8px" % component_type)
		assert_eq(view.get_port_hotzone_size(), 24, "%s 端口热区 24px" % component_type)

		var definition: Variant = ComponentRegistry.get_def(component_type)
		assert_true(definition != null, "%s 在注册表中" % component_type)
		if definition == null:
			continue
		var numbers: Dictionary = view.get_port_numbers()
		var expected_total: int = definition.input_ports.size() + definition.output_ports.size()
		assert_eq(numbers.size(), expected_total, "%s 端口编号数量与 ComponentDef 一致" % component_type)
		assert_eq(view.get_port_positions().size(), expected_total, "%s 端口数量与 ComponentDef 一致" % component_type)
		for index in range(definition.input_ports.size()):
			var port_name: String = String(definition.input_ports[index])
			assert_eq(numbers.get(port_name, ""), str(index + 1), "%s 输入端口 %s 编号" % [component_type, port_name])
		for index in range(definition.output_ports.size()):
			var port_name: String = String(definition.output_ports[index])
			assert_eq(numbers.get(port_name, ""), str(index + 1), "%s 输出端口 %s 编号" % [component_type, port_name])

	view.free()
	done()


func test_port_layout_matches_registry() -> void:
	var view = load(COMPONENT_VIEW_SCENE).instantiate()
	assert_true(view != null, "元件视图场景可实例化")
	if view == null:
		done()
		return

	for component_type in TYPES:
		assert_true(view.setup(component_type), "%s 视图初始化成功" % component_type)
		var definition: Variant = ComponentRegistry.get_def(component_type)
		assert_true(definition != null, "%s 在注册表中" % component_type)
		if definition == null:
			continue
		var positions: Dictionary = view.get_port_positions()
		var expected_count: int = definition.input_ports.size() + definition.output_ports.size()
		assert_eq(positions.size(), expected_count, "%s 端口数量来自 ComponentDef" % component_type)

		for port_name in definition.input_ports:
			var name: String = String(port_name)
			assert_true(positions.has(name), "%s 有输入端口 %s" % [component_type, name])
			if not positions.has(name):
				continue
			var position: Vector2 = positions[name]
			assert_eq(position.x, 0.0, "%s 输入端口 %s 在左边缘" % [component_type, name])
			assert_true(position.y > 0.0 and position.y < 64.0, "%s 输入端口 %s 在元件高度内" % [component_type, name])
			assert_eq(position.x, round(position.x), "%s 端口 %s 横坐标整数像素" % [component_type, name])
			assert_eq(position.y, round(position.y), "%s 端口 %s 纵坐标整数像素" % [component_type, name])
			var hotzone: Rect2 = view.get_port_hotzone(name)
			assert_eq(hotzone.size, Vector2(24, 24), "%s 端口 %s 热区 24x24" % [component_type, name])
			assert_true(hotzone.has_point(position), "%s 端口 %s 热区覆盖端口中心" % [component_type, name])

		for port_name in definition.output_ports:
			var name: String = String(port_name)
			assert_true(positions.has(name), "%s 有输出端口 %s" % [component_type, name])
			if not positions.has(name):
				continue
			var position: Vector2 = positions[name]
			assert_eq(position.x, 64.0, "%s 输出端口 %s 在右边缘" % [component_type, name])
			assert_true(position.y > 0.0 and position.y < 64.0, "%s 输出端口 %s 在元件高度内" % [component_type, name])

	view.free()
	done()


func test_type_colors_match_design() -> void:
	var view = load(COMPONENT_VIEW_SCENE).instantiate()
	assert_true(view != null, "元件视图场景可实例化")
	if view == null:
		done()
		return

	var expectations: Dictionary = {
		"input_switch": "#e0a800",
		"output_lamp": "#e8730c",
		"and_gate": "#2e9e5b",
		"or_gate": "#1e88c7",
		"not_gate": "#8b4bc2",
		"xor_gate": "#d64545",
	}
	for component_type in TYPES:
		view.setup(component_type)
		assert_eq(PixelStyle.to_hex(view.get_type_color()), expectations[component_type], "%s 类型色" % component_type)
	view.free()
	done()


func test_level_and_lamp_state() -> void:
	var view = load(COMPONENT_VIEW_SCENE).instantiate()
	assert_true(view != null, "元件视图场景可实例化")
	if view == null:
		done()
		return

	view.setup("output_lamp")
	assert_false(view.is_high(), "默认低电平")
	assert_eq(PixelStyle.to_hex(view.get_level_color()), "#a8adb3", "低电平灰色")
	assert_false(view.is_lamp_lit(), "低电平灯不点亮")

	view.set_level(true)
	assert_true(view.is_high(), "切换到高电平")
	assert_eq(PixelStyle.to_hex(view.get_level_color()), "#16a34a", "高电平绿色")
	assert_true(view.is_lamp_lit(), "高电平灯点亮")

	view.setup("and_gate")
	assert_false(view.is_high(), "重新初始化回到默认低电平")
	view.set_level(true)
	assert_false(view.is_lamp_lit(), "非灯元件不点亮")

	view.free()
	done()


func test_selected_and_error_hooks() -> void:
	var view = load(COMPONENT_VIEW_SCENE).instantiate()
	assert_true(view != null, "元件视图场景可实例化")
	if view == null:
		done()
		return

	view.setup("not_gate")
	assert_false(view.is_selected(), "默认未选中")
	view.set_selected(true)
	assert_true(view.is_selected(), "set_selected(true) 生效")
	view.set_selected(false)
	assert_false(view.is_selected(), "set_selected(false) 生效")

	assert_false(view.is_error(), "默认无错误态")
	view.set_error(true)
	assert_true(view.is_error(), "set_error(true) 生效")
	view.set_error(false)
	assert_false(view.is_error(), "set_error(false) 生效")

	view.set_oscillating(true)
	assert_true(view.is_error(), "set_oscillating 复用错误态视觉")
	view.set_oscillating(false)
	assert_false(view.is_error(), "set_oscillating(false) 清除错误态")

	view.free()
	done()


func test_unknown_type_rejected() -> void:
	var view = load(COMPONENT_VIEW_SCENE).instantiate()
	assert_true(view != null, "元件视图场景可实例化")
	if view == null:
		done()
		return

	assert_false(view.setup("magic_gate"), "未知类型初始化失败")
	assert_eq(view.component_type, "", "未知类型不写入 component_type")
	assert_eq(view.get_port_positions().size(), 0, "未知类型没有端口")
	view.free()
	done()


## T-045 / AC-002-22：名称小字绘制在元件正上方、水平居中、字号 12，不随视图旋转。
func test_component_display_name_above_body_and_upright() -> void:
	var view = load(COMPONENT_VIEW_SCENE).instantiate()
	assert_true(view != null, "元件视图场景可实例化")
	if view == null:
		done()
		return

	view.setup("and_gate")
	assert_eq(view.get_display_name(), "", "默认无名称")
	view.set_display_name("AND_1")
	assert_eq(view.get_display_name(), "AND_1", "名称写入视图")
	assert_eq(view.get_name_font_size(), 12, "名称小字 12px")
	view.position = Vector2(0, 96)
	assert_eq(view.get_name_baseline_y(), -10.0, "常规名称基线在元件顶部上方 10px，避开选中框")
	var position: Vector2 = view.get_name_draw_position()
	assert_true(position.y < 0.0, "名称绘制在元件体上方")
	assert_true(position.x >= 0.0 and position.x <= 64.0, "名称水平位于元件范围内（居中）")

	# 旋转只改端口位置，名称节点与绘制基线不变（不随旋转）。
	view.set_view_rotation(90)
	assert_eq(view.rotation, 0.0, "元件节点不整体旋转")
	assert_eq(view.get_name_draw_position(), position, "旋转后名称绘制位置不变")
	assert_eq(view.get_display_name(), "AND_1", "旋转后名称保留")

	# 贴近元件层顶部（y=0）时名称下移，避免被画布顶部裁剪。
	view.position = Vector2(0, 0)
	assert_eq(view.get_name_baseline_y(), 12.0, "顶部元件名称下移到元件层内")
	assert_true(view.get_name_draw_position().y >= 0.0, "顶部元件名称绘制 y 不为负")

	# 空名不显示。
	view.set_display_name("")
	assert_eq(view.get_display_name(), "", "空名清空显示")
	view.free()
	done()


func test_palette_entries_and_drag_source() -> void:
	var packed := load(PALETTE_SCENE) as PackedScene
	assert_true(packed != null, "元件栏场景可加载")
	if packed == null:
		done()
		return

	var palette = packed.instantiate()
	assert_true(palette != null, "元件栏场景可实例化")
	if palette == null:
		done()
		return

	assert_eq(palette.get_entry_count(), 6, "元件栏六个条目")
	assert_eq(
		",".join(palette.get_entry_types()),
		"input_switch,output_lamp,and_gate,or_gate,not_gate,xor_gate",
		"条目顺序与元件注册顺序一致"
	)

	var and_entry = palette.get_entry("and_gate")
	assert_true(and_entry != null, "可按类型取得条目")
	if and_entry != null:
		assert_true(and_entry is Control, "条目是可交互 Control")
		assert_eq(and_entry.get_drag_payload(), {"type": "and_gate", "source": "palette"}, "引擎拖拽载荷携带类型")

	var received: Array = []
	palette.component_drag_started.connect(func(component_type: String) -> void: received.append(component_type))
	assert_true(palette.request_drag("or_gate"), "合法类型触发拖拽")
	assert_eq(received, ["or_gate"], "信号携带元件类型")
	assert_false(palette.request_drag("magic_gate"), "未知类型不触发拖拽")
	assert_eq(received.size(), 1, "未知类型没有额外信号")

	palette.free()
	done()
