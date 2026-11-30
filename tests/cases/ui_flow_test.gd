extends "res://tests/test_case.gd"

## T-010 外壳 UI 用例（CR-001 / R-006 / AC-006-1 ~ AC-006-5 中可自动化的部分）。
## 覆盖：页面路由与返回、返回键在主菜单不退出、启动入口、自由创造 0/5 关锁定、
## 设置音量读写与截断、设置页控件（音量滑块 / 语言占位）、主菜单版本号与按钮、
## 关卡选择 5 关列表。GUI 观感与真机 Android 返回键仍需人工 UAT。

const RouterScript = preload("res://scripts/ui/router.gd")
const AppStateScript = preload("res://scripts/autoload/app_state.gd")
const LevelCatalogScript = preload("res://scripts/ui/level_catalog.gd")
const LevelSelectScript = preload("res://scripts/ui/level_select.gd")
const ProgressScript = preload("res://scripts/persistence/progress.gd")

const MAIN_MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const LEVEL_SELECT_SCENE: String = "res://scenes/ui/level_select.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/settings.tscn"
const LEVEL_PLAY_SCENE: String = "res://scenes/levels/level_play.tscn"

var _temp_dirs: Array[String] = []


# ---------------------------------------------------------------------------
# AC-006-4 路由与返回
# ---------------------------------------------------------------------------

func test_router_navigation_and_back() -> void:
	var router = RouterScript.new()
	assert_eq(router.current_page(), "main_menu", "初始页面为主菜单")
	assert_false(router.can_go_back(), "根页面不能继续返回")

	assert_true(router.navigate("level_select"), "跳转关卡选择")
	assert_eq(router.current_page(), "level_select", "当前页为关卡选择")
	assert_true(router.can_go_back(), "关卡选择可返回")
	assert_eq(router.back(), "main_menu", "返回上一级回到主菜单")
	assert_false(router.can_go_back(), "回到根页面后不能再返回")

	assert_true(router.navigate("settings"), "跳转设置")
	assert_eq(router.current_page(), "settings", "当前页为设置")
	assert_eq(router.back(), "main_menu", "设置返回主菜单")

	assert_false(router.navigate("not_a_page"), "未知页面被拒绝")
	assert_eq(router.current_page(), "main_menu", "未知页面不改变当前页")
	router.free()
	done()


func test_back_request_never_quits_at_main_menu() -> void:
	var router = RouterScript.new()
	assert_false(router.handle_back_request(), "主菜单返回键不返回、由宿主保持前台（不退出）")
	assert_eq(router.current_page(), "main_menu", "主菜单保持当前页")

	assert_true(router.navigate("level_select"), "进入关卡选择")
	assert_true(router.handle_back_request(), "关卡选择返回键回上一级")
	assert_eq(router.current_page(), "main_menu", "返回主菜单")
	assert_false(router.handle_back_request(), "再次按返回仍不退出")

	assert_true(router.navigate("settings"), "进入设置")
	assert_true(router.handle_back_request(), "设置页返回键回上一级")
	assert_eq(router.current_page(), "main_menu", "设置返回主菜单")
	router.free()
	done()


func test_launch_scene_and_page_paths() -> void:
	var router = RouterScript.new()
	assert_eq(router.page_scene_path("main_menu"), MAIN_MENU_SCENE, "主菜单场景路径")
	assert_eq(router.page_scene_path("level_select"), LEVEL_SELECT_SCENE, "关卡选择场景路径")
	assert_eq(router.page_scene_path("settings"), SETTINGS_SCENE, "设置场景路径")
	assert_eq(router.page_scene_path("play"), "res://scenes/levels/level_play.tscn", "玩法场景路径约定")
	assert_true(ResourceLoader.exists(MAIN_MENU_SCENE), "主菜单场景存在")
	assert_true(ResourceLoader.exists(LEVEL_SELECT_SCENE), "关卡选择场景存在")
	assert_true(ResourceLoader.exists(SETTINGS_SCENE), "设置场景存在")
	assert_eq(
		String(ProjectSettings.get_setting("application/run/main_scene")),
		MAIN_MENU_SCENE,
		"启动进入主菜单（AC-006-1）"
	)
	router.free()
	done()


# ---------------------------------------------------------------------------
# AC-006-1 自由创造锁定 / 解锁
# ---------------------------------------------------------------------------

func test_free_play_locked_with_zero_levels() -> void:
	var completed: Array = []
	assert_false(LevelCatalogScript.is_free_play_unlocked(completed), "0 关通关时自由创造锁定")
	assert_eq(LevelCatalogScript.count(), 5, "共 5 关")
	var entries: Array[Dictionary] = LevelCatalogScript.entries(completed)
	assert_eq(entries.size(), 5, "列表返回 5 关")
	assert_true(bool(entries[0]["unlocked"]), "第 1 关默认解锁")
	for index in range(1, entries.size()):
		assert_false(bool(entries[index]["unlocked"]), "第 %d 关未解锁" % (index + 1))
		assert_false(bool(entries[index]["completed"]), "第 %d 关未通关" % (index + 1))
	assert_eq(LevelCatalogScript.first_unfinished_level_id(completed), "L01", "从第 1 关开始")
	done()


func test_free_play_unlocked_after_five_levels() -> void:
	var partial: Array = ["L01"]
	assert_false(LevelCatalogScript.is_free_play_unlocked(partial), "仅第 1 关通关仍锁定")
	var partial_entries: Array[Dictionary] = LevelCatalogScript.entries(partial)
	assert_true(bool(partial_entries[1]["unlocked"]), "通关 L01 后 L02 解锁")
	assert_false(bool(partial_entries[2]["unlocked"]), "L03 仍需 L02")
	assert_eq(LevelCatalogScript.first_unfinished_level_id(partial), "L02", "下一关为 L02")

	var all: Array = ["L01", "L02", "L03", "L04", "L05"]
	assert_true(LevelCatalogScript.is_free_play_unlocked(all), "5 关全通后自由创造解锁")
	var entries: Array[Dictionary] = LevelCatalogScript.entries(all)
	for entry in entries:
		assert_true(bool(entry["completed"]), "%s 已通关" % entry["id"])
		assert_true(bool(entry["unlocked"]), "%s 已解锁" % entry["id"])
	assert_eq(LevelCatalogScript.first_unfinished_level_id(all), "", "全部通关无下一关")
	done()


# ---------------------------------------------------------------------------
# AC-006-3 音量读写、截断与持久化
# ---------------------------------------------------------------------------

func test_volume_setting_persists_and_clamps() -> void:
	var dir: String = _make_temp_dir("ui_volume")
	var path: String = dir.path_join("progress.json")
	var original_db: float = AudioServer.get_bus_volume_db(0)

	var app = AppStateScript.new()
	app.progress = ProgressScript.new(path)

	assert_true(app.set_volume(0.35), "设置音量 0.35 成功")
	assert_true(is_equal_approx(app.get_volume(), 0.35), "内存中音量为 0.35")
	assert_true(FileAccess.file_exists(path), "音量已写入进度文件")

	assert_true(app.set_volume(1.4), "超限音量截断为 1.0")
	assert_true(is_equal_approx(app.get_volume(), 1.0), "上限截断")
	assert_true(app.set_volume(-0.5), "负数音量截断为 0.0")
	assert_true(is_equal_approx(app.get_volume(), 0.0), "下限截断")
	assert_false(app.set_volume(INF), "非有限音量被拒绝")
	assert_true(is_equal_approx(app.get_volume(), 0.0), "拒绝后保持原值")

	var reopened = ProgressScript.new(path)
	assert_eq(reopened.load(), "", "重启后读取进度无错误")
	assert_true(is_equal_approx(reopened.get_volume(), 0.0), "音量持久化（截断后的值）")

	AudioServer.set_bus_volume_db(0, original_db)
	app.free()
	_cleanup_temp_dirs()
	done()


# ---------------------------------------------------------------------------
# AC-006-2 / AC-006-3 / AC-006-5 场景结构
# ---------------------------------------------------------------------------

func test_settings_scene_controls() -> void:
	var packed: PackedScene = load(SETTINGS_SCENE) as PackedScene
	assert_true(packed != null, "设置场景可加载")
	if packed == null:
		done()
		return
	var scene: Node = packed.instantiate()
	var slider := scene.get_node_or_null("Panel/VolumeSlider") as HSlider
	assert_true(slider != null, "存在音量滑块")
	if slider != null:
		assert_eq(slider.min_value, 0.0, "音量下限 0")
		assert_eq(slider.max_value, 1.0, "音量上限 1")
		assert_true(is_equal_approx(slider.step, 0.01), "音量步进 0.01")
	var language := scene.get_node_or_null("Panel/LanguageOption") as OptionButton
	assert_true(language != null, "存在语言占位")
	if language != null:
		assert_eq(language.item_count, 1, "语言占位仅 1 项")
		assert_eq(language.get_item_text(0), "中文（v0.1）", "v0.1 中文占位")
		assert_true(language.disabled, "语言占位禁用")
	assert_true(scene.get_node_or_null("Panel/Instructions") is Label, "存在玩法说明")
	scene.free()
	done()


func test_main_menu_scene_version_and_buttons() -> void:
	var packed: PackedScene = load(MAIN_MENU_SCENE) as PackedScene
	assert_true(packed != null, "主菜单场景可加载")
	if packed == null:
		done()
		return
	var scene: Node = packed.instantiate()
	var expected_version: String = "v" + str(ProjectSettings.get_setting("application/config/version", "0.1.0"))
	var version_label := scene.get_node_or_null("VersionLabel") as Label
	assert_true(version_label != null, "主菜单存在版本号标签")
	if version_label != null:
		assert_eq(version_label.text, expected_version, "主菜单显示版本号（AC-006-5）")
	assert_eq("v%s" % scene.call("_version"), expected_version, "版本号读取 ProjectSettings")
	for path in ["Buttons/StartButton", "Buttons/LevelSelectButton", "Buttons/FreePlayButton", "Buttons/SettingsButton"]:
		assert_true(scene.get_node_or_null(path) is Button, "主菜单存在按钮：%s" % path)
	assert_true(scene.get_node_or_null("StatusLabel") is Label, "主菜单存在状态/锁定提示行")
	scene.free()
	done()


func test_level_select_lists_five_levels() -> void:
	var packed: PackedScene = load(LEVEL_SELECT_SCENE) as PackedScene
	assert_true(packed != null, "关卡选择场景可加载")
	if packed == null:
		done()
		return
	var scene: Node = packed.instantiate()
	assert_true(scene.get_node_or_null("List") is VBoxContainer, "存在关卡列表")
	assert_true(scene.get_node_or_null("BackButton") is Button, "关卡选择存在返回按钮")
	scene.free()

	var buttons: Array[Button] = []
	for entry in LevelCatalogScript.entries([]):
		buttons.append(LevelSelectScript.build_level_button(entry))
	assert_eq(buttons.size(), 5, "关卡按钮构建 5 个")
	assert_true(buttons[0].text.contains("点亮灯泡"), "第 1 关标题正确")
	# T-037 / AC-006-8：按钮文本不再追加状态后缀，状态由禁用样式/短 tooltip 表达。
	assert_eq(buttons[0].text, "1. 点亮灯泡", "第 1 关按钮只显示序号与标题")
	assert_false(buttons[0].text.contains("可游玩"), "不再显示「可游玩」后缀")
	assert_false(buttons[0].text.contains("已通关"), "不再显示「已通关」后缀")
	assert_false(buttons[0].text.contains("未解锁"), "不再显示「未解锁」后缀")
	assert_eq(buttons[0].tooltip_text, "可游玩", "可游玩状态放进短 tooltip")
	assert_false(buttons[0].disabled, "第 1 关可点击")
	for index in range(1, buttons.size()):
		assert_true(buttons[index].disabled, "第 %d 关置灰（未解锁）" % (index + 1))
		assert_false(buttons[index].text.contains("未解锁"), "第 %d 关不再显示状态后缀" % (index + 1))
		assert_eq(buttons[index].tooltip_text, "先通关上一关解锁", "未解锁状态放进短 tooltip")
		# 触屏可见：未解锁按钮右侧有锁形状态图标，不依赖 tooltip。
		var locked_icon = buttons[index].get_node_or_null("StateIcon")
		assert_true(locked_icon != null and locked_icon.visible, "第 %d 关有可见锁定图标" % (index + 1))
		if locked_icon != null:
			assert_eq(locked_icon.get_state(), "locked", "第 %d 关状态图标=锁定" % (index + 1))
			assert_true(locked_icon.custom_minimum_size.x >= 24.0 and locked_icon.custom_minimum_size.y >= 24.0, "状态图标不换行且可辨识")
	assert_true(buttons[0].get_node_or_null("StateIcon") == null, "可游玩关卡不显示状态图标")
	for button in buttons:
		button.free()

	var completed_entry: Dictionary = LevelCatalogScript.entries(["L01"])[0]
	var completed_button: Button = LevelSelectScript.build_level_button(completed_entry)
	assert_eq(completed_button.text, "1. 点亮灯泡", "已通关按钮也不追加后缀")
	assert_false(completed_button.text.contains("已通关"), "完成状态不写进按钮文本")
	assert_false(completed_button.text.contains("✓"), "完成图标不混入按钮文本")
	assert_eq(completed_button.tooltip_text, "已通关", "完成状态放进短 tooltip")
	var completed_icon = completed_button.get_node_or_null("StateIcon")
	assert_true(completed_icon != null and completed_icon.visible, "已通关按钮右侧有可见对勾图标")
	if completed_icon != null:
		assert_eq(completed_icon.get_state(), "completed", "完成状态图标=对勾")
		assert_true(completed_icon.custom_minimum_size.x >= 24.0, "对勾图标不换行且可辨识")
	completed_button.free()
	done()


# ---------------------------------------------------------------------------
# T-024 可选半加器、自由模式毕业反馈与沙盒种子
# ---------------------------------------------------------------------------

func test_optional_half_adder_unlocks_after_five_levels() -> void:
	assert_eq(LevelCatalogScript.count(), 5, "5 关教学数量不变")
	var before: Array[Dictionary] = LevelCatalogScript.optional_entries(
		["L01", "L02", "L03", "L04"]
	)
	assert_eq(before.size(), 1, "一个可选挑战入口")
	assert_eq(String(before[0]["id"]), "L06", "可选入口为 L06")
	assert_eq(int(before[0]["order"]), 6, "可选入口排在 5 关之后")
	assert_false(bool(before[0]["unlocked"]), "4/5 关时半加器锁定")

	var after: Array[Dictionary] = LevelCatalogScript.optional_entries(
		["L01", "L02", "L03", "L04", "L05"]
	)
	assert_true(bool(after[0]["unlocked"]), "5 关教学后半加器解锁")
	var button: Button = LevelSelectScript.build_level_button(after[0])
	assert_true(button.text.contains("半加器"), "可选按钮显示半加器：%s" % button.text)
	assert_false(button.disabled, "解锁后可点击")
	button.free()

	assert_true(
		LevelCatalogScript.is_free_play_unlocked(["L01", "L02", "L03", "L04", "L05"]),
		"5 关教学仍解锁自由创造"
	)
	assert_false(
		LevelCatalogScript.is_free_play_unlocked(["L01", "L02", "L03", "L04", "L06"]),
		"L06 不能替代 L05，不进入 5 关解锁条件"
	)
	done()


func test_app_state_free_play_request_distinguishes_level() -> void:
	var app = AppStateScript.new()
	assert_true(app.request_level("L02"), "请求教学关 L02")
	assert_eq(app.pending_level_id, "L02", "记录待进入关卡")
	assert_false(app.pending_free_play, "请求教学关时不是自由模式")
	assert_true(app.request_level("L06"), "可选关也可请求")
	assert_eq(app.pending_level_id, "L06", "记录可选关")
	assert_false(app.request_level("L99"), "未知关卡仍被拒绝")

	app.request_free_play()
	assert_eq(app.pending_level_id, "", "自由模式清空待进入关卡")
	assert_true(app.pending_free_play, "自由模式标志置位")
	app.clear_pending_level()
	assert_false(app.pending_free_play, "消费后清空自由模式标志")
	app.free()
	done()


func test_free_play_graduation_feedback_once_and_seed_circuit() -> void:
	var dir: String = _make_temp_dir("ui_freeplay")
	var progress = ProgressScript.new(dir.path_join("progress.json"))
	for level_id in ["L01", "L02", "L03", "L04", "L05"]:
		assert_true(progress.mark_completed(level_id), "标记 %s 通关" % level_id)

	var packed: PackedScene = load(LEVEL_PLAY_SCENE) as PackedScene
	assert_true(packed != null, "玩法场景可加载")
	if packed == null:
		_cleanup_temp_dirs()
		done()
		return
	var scene: Node = packed.instantiate()
	scene.ensure_ready()
	assert_eq(scene.load_free_play(progress), "", "5 关全通后进入自由创造")

	var title := scene.get_node_or_null("Title") as Label
	assert_true(title != null and title.text.contains("自由创造"), "标题显示自由创造")
	# T-023：自由创造元件栏恢复全部六项，不残留关卡白名单过滤。
	var palette = scene.get_node_or_null("Palette")
	assert_true(palette != null, "自由创造挂载元件栏")
	if palette != null:
		palette.ensure_entries()
		assert_eq(
			",".join(palette.get_visible_entry_types()),
			"input_switch,output_lamp,and_gate,or_gate,not_gate,xor_gate",
			"自由创造元件栏显示全部六项"
		)
		assert_false(palette.is_hint_visible(), "自由创造不显示关卡提示")
	var hint := scene.get_node_or_null("HelpPanel/HelpScroll/HelpContent/Hint") as Label
	assert_true(hint != null and hint.text.contains("不会失败"), "提示自由模式不计失败")
	assert_true(hint != null and not hint.visible, "自由模式默认也隐藏长提示")
	assert_true(title.tooltip_text.contains("两个都开才亮"), "自由模式目标短语仅作标题悬停提示（AC-006-10）")
	assert_true(scene.get_node_or_null("GoalIcons") == null, "自由创造也不显示目标图标（AC-006-10）")
	var goal := scene.get_node_or_null("HelpPanel/HelpScroll/HelpContent/GoalLabel") as Label
	assert_true(goal != null and goal.text.contains("两个开关"), "可选目标内容完整")
	assert_true(goal != null and not goal.visible, "自由模式可选目标默认隐藏")
	var goal_button := scene.get_node_or_null("GoalButton") as Button
	assert_true(goal_button != null and goal_button.text == "?", "自由模式帮助按钮显示为 ?")
	if goal != null and goal_button != null:
		goal_button.pressed.emit()
		assert_true(goal.visible, "自由模式点击帮助按钮可查阅可选目标")
		goal_button.pressed.emit()
		assert_false(goal.visible, "自由模式再次点击收起可选目标")

	var status := scene.get_node_or_null("StatusLabel") as Label
	assert_true(status != null and status.text.contains("装机完成"), "首次进入显示毕业反馈")
	assert_true(progress.is_graduation_seen(), "毕业标志已记录")
	assert_eq(progress.save(), "", "毕业标志写入进度")
	var reopened = ProgressScript.new(progress.path)
	assert_eq(reopened.load(), "", "重启后读取进度无错误")
	assert_true(reopened.is_graduation_seen(), "毕业标志重启后保留")

	var canvas = scene.get_node_or_null("Canvas")
	assert_true(canvas != null, "挂载画布")
	if canvas != null:
		assert_eq(canvas.get_graph().get_component_count(), 4, "预放种子电路 4 个元件")
		assert_eq(canvas.get_graph().get_wire_count(), 2, "种子半成品只接两根线")
		assert_true(canvas.get_graph().has_component("A"), "种子含开关 A")
		assert_true(canvas.get_graph().has_component("B"), "种子含开关 B")
		assert_eq(String(canvas.get_graph().get_component("G")["type"]), "and_gate", "种子含与门")

	# AC-003-8：自由模式不自动判定；补全与门目标也不触发成功反馈。
	assert_eq(scene.get_success_count(), 0, "自由模式初始不判定")
	assert_true(bool(canvas.connect_ports("B", "out", "G", "b")["ok"]), "自由模式补接 B")
	assert_eq(scene.get_success_count(), 0, "自由模式图变化不触发成功反馈")
	assert_false(scene.is_level_success(), "自由模式无成功态")
	var next_button := scene.get_node_or_null("NextButton") as Button
	assert_true(next_button != null and not next_button.visible, "自由模式不显示下一关")
	assert_false(status.text.contains("灯亮了"), "自由模式不显示通关反馈")

	var check := scene.get_node_or_null("CheckButton") as Button
	assert_true(check != null and not check.visible, "自由模式隐藏检查按钮")
	var reset := scene.get_node_or_null("ResetButton") as Button
	assert_true(reset != null and reset.text == "清空", "重置按钮改为清空")

	scene.call("_on_reset_pressed")
	if canvas != null:
		assert_eq(canvas.get_graph().get_component_count(), 0, "一键清空画布")
		assert_eq(canvas.get_graph().get_wire_count(), 0, "清空后无导线")
	assert_true(status.text.contains("清空"), "清空有提示")

	assert_eq(scene.load_free_play(progress), "", "再次进入自由创造")
	assert_false(status.text.contains("装机完成"), "毕业反馈只显示一次")
	assert_true(status.text.contains("与"), "之后显示沙盒引导提示")

	scene.free()
	_cleanup_temp_dirs()
	done()


func test_free_play_requires_five_levels() -> void:
	var dir: String = _make_temp_dir("ui_freeplay_locked")
	var progress = ProgressScript.new(dir.path_join("progress.json"))
	progress.mark_completed("L01")

	var packed: PackedScene = load(LEVEL_PLAY_SCENE) as PackedScene
	var scene: Node = packed.instantiate()
	scene.ensure_ready()
	assert_eq(scene.load_free_play(progress), "自由创造尚未解锁", "未通关 5 关时进入自由模式被拒绝")
	var status := scene.get_node_or_null("StatusLabel") as Label
	assert_true(status != null and status.text.contains("尚未解锁"), "显示未解锁提示")
	assert_false(progress.is_graduation_seen(), "未解锁不触发毕业反馈")
	scene.free()
	_cleanup_temp_dirs()
	done()


# ---------------------------------------------------------------------------
# T-047 / AC-006-11：移动端真全屏（分数缩放）与桌面整数缩放
# ---------------------------------------------------------------------------

func test_mobile_uses_fractional_stretch_to_fill_screen() -> void:
	# 手机 20:9（2664×1200）在 expand 下逻辑视口约 1199×540；整数 2× 会留黑边，
	# 移动端改用分数缩放铺满整屏；PC 保持整数缩放与最近邻硬像素（AC-007-1）。
	assert_eq(
		AppStateScript.content_scale_stretch_for(true),
		Window.CONTENT_SCALE_STRETCH_FRACTIONAL,
		"移动端使用分数缩放铺满屏幕"
	)
	assert_eq(
		AppStateScript.content_scale_stretch_for(false),
		Window.CONTENT_SCALE_STRETCH_INTEGER,
		"桌面保持整数缩放"
	)
	done()


# ---------------------------------------------------------------------------
# 测试辅助
# ---------------------------------------------------------------------------

func _make_temp_dir(label: String) -> String:
	var dir_path: String = OS.get_temp_dir().path_join(
		"losandzaiye_%s_%d_%d" % [label, Time.get_ticks_usec(), randi()]
	)
	DirAccess.make_dir_recursive_absolute(dir_path)
	_temp_dirs.append(dir_path)
	return dir_path


func _cleanup_temp_dirs() -> void:
	for dir_path in _temp_dirs:
		_remove_dir_recursive(dir_path)
	_temp_dirs.clear()


func _remove_dir_recursive(dir_path: String) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir != null:
		for file_name in dir.get_files():
			dir.remove(file_name)
		for sub_name in dir.get_directories():
			_remove_dir_recursive(dir_path.path_join(sub_name))
	DirAccess.remove_absolute(dir_path)
