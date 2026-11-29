extends "res://tests/test_case.gd"

## 视觉基线用例（T-014 / R-007 / AC-007-1~6）。
## 覆盖：调色板与尺寸常量对齐 03-design §6、工程渲染设置、主题像素化样式、主场景基线。
## 像素锐利度与 UI 观感需人工/UAT 截图验证，不在本用例内声称通过。

const PixelStyle = preload("res://scripts/ui/pixel_style.gd")
const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const THEME_PATH: String = "res://resources/theme/theme.tres"


func test_palette_matches_design() -> void:
	_assert_palette(PixelStyle.CANVAS_BG, "F4F5F2", "画布背景")
	_assert_palette(PixelStyle.PAGE_BG, "E9EBE7", "页面背景")
	_assert_palette(PixelStyle.GRID, "D7DAD5", "网格点")
	_assert_palette(PixelStyle.OUTLINE, "000000", "描边")
	_assert_palette(PixelStyle.COMPONENT_BODY, "FFFFFF", "元件体")
	_assert_palette(PixelStyle.PANEL, "FFFFFF", "面板")
	_assert_palette(PixelStyle.FILL_SECONDARY, "E8EAE7", "次级填充")
	_assert_palette(PixelStyle.TEXT, "111315", "正文")
	_assert_palette(PixelStyle.TEXT_SECONDARY, "5F6670", "次要文本")
	_assert_palette(PixelStyle.LEVEL_HIGH, "16A34A", "高电平")
	_assert_palette(PixelStyle.LEVEL_LOW, "A8ADB3", "低电平")
	_assert_palette(PixelStyle.TYPE_SWITCH, "E0A800", "开关类型")
	_assert_palette(PixelStyle.TYPE_LIGHT, "E8730C", "灯类型")
	_assert_palette(PixelStyle.TYPE_AND, "2E9E5B", "AND 类型")
	_assert_palette(PixelStyle.TYPE_OR, "1E88C7", "OR 类型")
	_assert_palette(PixelStyle.TYPE_NOT, "8B4BC2", "NOT 类型")
	_assert_palette(PixelStyle.TYPE_XOR, "D64545", "XOR 类型")
	_assert_palette(PixelStyle.SELECTION, "111315", "选中")
	_assert_palette(PixelStyle.ERROR, "D93025", "错误/振荡")
	done()


func test_sizes_match_design() -> void:
	assert_eq(PixelStyle.GRID_SIZE, 32, "网格 32px")
	assert_eq(PixelStyle.COMPONENT_SIZE, 64, "元件 64x64")
	assert_eq(PixelStyle.PORT_SIZE, 8, "端口 8px")
	assert_eq(PixelStyle.PORT_HOTZONE, 24, "端口热区 24px")
	assert_eq(PixelStyle.OUTLINE_WIDTH, 2, "描边 2px")
	assert_eq(PixelStyle.SELECTION_WIDTH, 4, "选中描边 4px")
	assert_eq(PixelStyle.TYPE_STRIP_HEIGHT, 10, "类型色带 10px")
	assert_true(PixelStyle.FONT_SIZE_BODY >= 16, "正文字号 >= 16px 等效")
	assert_eq(PixelStyle.FONT_SIZE_TITLE, 32, "标题字号整数 32px")
	done()


func test_project_render_baseline() -> void:
	assert_eq(String(ProjectSettings.get_setting("application/config/version")), "0.1.0", "版本号 0.1.0")
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_width")), 960, "基础宽度 960")
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_height")), 540, "基础高度 540")
	assert_eq(String(ProjectSettings.get_setting("display/window/stretch/mode")), "canvas_items", "拉伸模式 canvas_items")
	assert_eq(String(ProjectSettings.get_setting("display/window/stretch/aspect")), "expand", "纵横比 expand")
	assert_eq(String(ProjectSettings.get_setting("display/window/stretch/scale_mode")), "integer", "整数缩放")
	assert_eq(int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")), 0, "纹理过滤最近邻")
	assert_eq(String(ProjectSettings.get_setting("rendering/renderer/rendering_method")), "mobile", "移动端渲染器")
	assert_eq(int(ProjectSettings.get_setting("display/window/handheld/orientation")), 0, "Android 横屏")
	assert_eq(int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_2d")), 0, "2D 多重采样关闭")
	assert_true(bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel")), "2D 变换对齐像素")
	assert_true(bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_vertices_to_pixel")), "2D 顶点对齐像素")
	done()


func test_theme_resource_is_pixel_style() -> void:
	var theme := load(THEME_PATH) as Theme
	assert_true(theme != null, "theme.tres 可加载为 Theme")
	if theme == null:
		done()
		return

	assert_eq(theme.default_font_size, 16, "主题默认字号为整数 16")
	assert_eq(theme.get_font_size("font_size", "Label"), 16, "Label 字号 16")
	_assert_palette(theme.get_color("font_color", "Label"), "111315", "Label 正文色")

	var button_normal := theme.get_stylebox("normal", "Button") as StyleBoxFlat
	assert_true(button_normal != null, "Button normal 为 StyleBoxFlat")
	if button_normal != null:
		assert_eq(button_normal.get_border_width(SIDE_LEFT), 2, "Button 左描边 2px")
		assert_eq(button_normal.get_border_width(SIDE_TOP), 2, "Button 上描边 2px")
		assert_eq(button_normal.get_border_width(SIDE_RIGHT), 2, "Button 右描边 2px")
		assert_eq(button_normal.get_border_width(SIDE_BOTTOM), 2, "Button 下描边 2px")
		_assert_palette(button_normal.border_color, "000000", "Button 描边色")
		assert_false(button_normal.anti_aliasing, "Button 关闭圆角抗锯齿")
		assert_eq(button_normal.corner_radius_top_left, 0, "Button 无圆角")
		assert_eq(button_normal.shadow_size, 2, "Button 硬阴影 2px")
		assert_eq(button_normal.shadow_offset, Vector2(2, 2), "Button 阴影偏移 2px")
	_assert_palette(theme.get_color("font_color", "Button"), "111315", "Button 黑字")

	var panel := theme.get_stylebox("panel", "Panel") as StyleBoxFlat
	assert_true(panel != null, "Panel 拥有 StyleBoxFlat")
	if panel != null:
		assert_eq(panel.get_border_width(SIDE_LEFT), 2, "Panel 左描边 2px")
		_assert_palette(panel.bg_color, "FFFFFF", "Panel 白底")
		assert_false(panel.anti_aliasing, "Panel 关闭圆角抗锯齿")

	assert_true(theme.is_type_variation("PrimaryButton", "Button"), "PrimaryButton 继承 Button")
	var primary_normal := theme.get_stylebox("normal", "PrimaryButton") as StyleBoxFlat
	assert_true(primary_normal != null, "PrimaryButton normal 为 StyleBoxFlat")
	if primary_normal != null:
		_assert_palette(primary_normal.bg_color, "000000", "主按钮黑底")
	_assert_palette(theme.get_color("font_color", "PrimaryButton"), "FFFFFF", "主按钮白字")

	assert_true(theme.is_type_variation("SecondaryButton", "Button"), "SecondaryButton 继承 Button")
	var secondary_normal := theme.get_stylebox("normal", "SecondaryButton") as StyleBoxFlat
	assert_true(secondary_normal != null, "SecondaryButton normal 为 StyleBoxFlat")
	if secondary_normal != null:
		_assert_palette(secondary_normal.bg_color, "E8EAE7", "次按钮浅灰底")
	_assert_palette(theme.get_color("font_color", "SecondaryButton"), "111315", "次按钮黑字")
	done()


func test_main_scene_baseline() -> void:
	var packed := load(MAIN_SCENE_PATH) as PackedScene
	assert_true(packed != null, "主场景可加载")
	if packed == null:
		done()
		return

	var scene := packed.instantiate()
	assert_true(scene.theme is Theme, "主场景已应用 theme.tres")

	var background := scene.get_node("Background") as ColorRect
	assert_true(background != null, "主场景存在 Background")
	if background != null:
		_assert_palette(background.color, "F4F5F2", "主场景背景")

	var frame := scene.get_node("Frame") as Panel
	assert_true(frame != null, "主场景存在 Frame")
	if frame != null:
		var frame_box := frame.get_theme_stylebox("panel") as StyleBoxFlat
		assert_true(frame_box != null, "Frame 拥有 StyleBoxFlat")
		if frame_box != null:
			assert_eq(frame_box.get_border_width(SIDE_LEFT), 2, "Frame 左描边 2px")
			_assert_palette(frame_box.border_color, "000000", "Frame 描边色")

	var label := scene.get_node("VersionLabel") as Label
	assert_true(label != null, "主场景存在 VersionLabel")
	if label != null:
		assert_eq(label.text, "LosandZaiye 0.1.0", "主场景文本")
		assert_eq(label.get_theme_font_size("font_size"), 32, "主场景标题字号整数 32")

	scene.free()
	done()


func _assert_palette(color: Color, expected_hex: String, label: String) -> void:
	assert_eq(PixelStyle.to_hex(color), "#" + expected_hex.to_lower(), label + "色值")
