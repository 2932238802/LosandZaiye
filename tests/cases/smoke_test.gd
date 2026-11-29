extends "res://tests/test_case.gd"

## 测试基线自检用例（T-012）。
## 覆盖：断言正常路径、断言失败可被记录、工程基线配置就位。
## 正式用例必须全绿；失败路径通过独立的探针实例验证，不影响套件结果。


func test_assert_eq_passes() -> void:
	assert_eq(2 + 2, 4, "整数加法")
	assert_eq("a" + "b", "ab", "字符串拼接")
	assert_eq(true, true, "布尔相等")
	done()


func test_assert_true_and_false_pass() -> void:
	assert_true(true, "真值应为真")
	assert_false(false, "假值应为假")
	assert_true(1 < 2, "比较表达式应为真")
	done()


func test_assertion_failure_is_detected() -> void:
	var probe = load("res://tests/test_case.gd").new()
	probe.assert_eq(1, 2, "探针：故意不相等的整数")
	probe.assert_true(false, "探针：故意为假的条件")
	probe.assert_false(true, "探针：故意为真的条件")
	assert_eq(probe.failures.size(), 3, "探针应记录 3 条失败")
	assert_eq(probe.assertions, 3, "探针应累计 3 次断言")
	assert_eq(probe.failures[0].contains("assert_eq"), true, "失败信息应标注断言类型")
	done()


func test_project_baseline() -> void:
	assert_eq(String(ProjectSettings.get_setting("application/config/version")), "0.1.0", "版本号 0.1.0")
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_width")), 960, "基础宽度 960")
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_height")), 540, "基础高度 540")
	assert_eq(String(ProjectSettings.get_setting("display/window/stretch/mode")), "canvas_items", "拉伸模式 canvas_items")
	assert_eq(String(ProjectSettings.get_setting("display/window/stretch/aspect")), "expand", "纵横比 expand")
	assert_eq(String(ProjectSettings.get_setting("display/window/stretch/scale_mode")), "integer", "整数缩放")
	assert_eq(int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")), 0, "纹理过滤最近邻")
	assert_eq(String(ProjectSettings.get_setting("rendering/renderer/rendering_method")), "mobile", "移动端渲染器")
	assert_eq(int(ProjectSettings.get_setting("display/window/handheld/orientation")), 0, "Android 横屏")
	assert_true(not String(ProjectSettings.get_setting("application/run/main_scene")).is_empty(), "主场景已配置")
	done()
