extends "res://tests/test_case.gd"

## T-007 关卡系统用例（CR-001 / R-003 / AC-003-1、2、4、5、6 中可自动化的部分）。
## T-008 追加：验证 resources/levels 下 5 个正式教学关的结构、目录顺序与标题、
## 正确电路全组合通过、未搭/错误电路失败（AC-003-2、AC-003-3 的可自动化部分）。
## 覆盖：关卡 JSON 加载与拒绝、真值表全组合判定与失败定位、通关持久化、
## 重置不丢通关记录、4/5 与 5/5 解锁边界、玩法场景加载与规则限制。
## GUI 观感、真实拖拽与真机 UAT 仍需人工验证（见报告未验证项）。

const LevelDefScript = preload("res://scripts/levels/level_def.gd")
const LevelRunnerScript = preload("res://scripts/levels/level_runner.gd")
const TruthTableCheckerScript = preload("res://scripts/levels/truth_table_checker.gd")
const LevelCatalogScript = preload("res://scripts/ui/level_catalog.gd")
const ProgressScript = preload("res://scripts/persistence/progress.gd")
const ComponentPaletteScript = preload("res://scripts/editor/palette.gd")
const LevelPlayScript = preload("res://scripts/levels/level_play.gd")

const WIRE_LEVEL_PATH: String = "res://tests/fixtures/levels/wire_level.json"
const AND_LEVEL_PATH: String = "res://tests/fixtures/levels/and_level.json"
const LEVEL_PLAY_SCENE: String = "res://scenes/levels/level_play.tscn"
const BONUS_LEVEL_PATH: String = "res://resources/levels/06_half_adder.json"

## 正式 5 关（03-design §3.2）：id / 文件名 / 顺序 / 主题 / 允许元件 / 正确电路所需门。
const REAL_LEVELS: Array = [
	{ "id": "L01", "file": "01_wire.json", "order": 1, "title": "点亮灯泡", "allowed": [], "gate": "" },
	{ "id": "L02", "file": "02_and.json", "order": 2, "title": "与门", "allowed": ["and_gate"], "gate": "and_gate" },
	{ "id": "L03", "file": "03_or.json", "order": 3, "title": "或门", "allowed": ["or_gate"], "gate": "or_gate" },
	{ "id": "L04", "file": "04_not.json", "order": 4, "title": "非门", "allowed": ["not_gate"], "gate": "not_gate" },
	{ "id": "L05", "file": "05_xor.json", "order": 5, "title": "异或门", "allowed": ["xor_gate"], "gate": "xor_gate" },
]

var _temp_dirs: Array[String] = []


# ---------------------------------------------------------------------------
# AC-003-1 关卡数据独立定义，新增关卡不改核心
# ---------------------------------------------------------------------------

func test_level_def_loads_two_levels_from_json() -> void:
	var wire = _make_level_from_file(WIRE_LEVEL_PATH)
	assert_true(wire != null, "L01 关卡文件可加载")
	if wire != null:
		assert_eq(wire.id, "L01", "L01 id")
		assert_eq(wire.order, 1, "L01 order")
		assert_true(wire.title.contains("点亮灯泡"), "L01 标题")
		assert_eq(wire.allowed_components.size(), 0, "L01 只允许连线（无新增元件）")
		assert_eq(wire.fixed_components.size(), 2, "L01 预置开关与灯")
		assert_eq(wire.get_input_count(), 1, "L01 一个输入")
		assert_eq(wire.get_truth_table().size(), 2, "L01 两条真值表行")
		assert_eq(int(wire.find_table_row({"S": true})["row"]), 2, "L01 高电平对应第 2 行")

	var and_level = _make_level_from_file(AND_LEVEL_PATH)
	assert_true(and_level != null, "L02 关卡文件可加载")
	if and_level != null:
		assert_eq(and_level.id, "L02", "L02 id")
		assert_eq(and_level.fixed_components.size(), 3, "L02 预置 A/B/Y")
		assert_true(and_level.allowed_components.has("and_gate"), "L02 允许与门")
		assert_eq(and_level.get_input_count(), 2, "L02 两个输入")
		assert_eq(and_level.get_required_combinations(), 4, "L02 四种输入组合")
		assert_eq(and_level.get_truth_table().size(), 4, "L02 目标真值表 4 行")
		assert_eq(int(and_level.find_table_row({"A": false, "B": true})["row"]), 2, "L02 FT 对应第 2 行")

	assert_true(wire != null and and_level != null, "同一 LevelDef 解析两份关卡，无需改核心")
	done()


## T-045 / AC-002-22：关卡固定元件带 label（A/B/Y）时，元件名称沿用 label。
func test_fixed_component_names_use_level_labels() -> void:
	var level = _make_level_from_file(AND_LEVEL_PATH)
	assert_true(level != null, "L02 关卡可加载")
	if level == null:
		done()
		return
	var runner = LevelRunnerScript.new()
	assert_eq(runner.setup(level, null), "", "L02 初始图搭建成功")
	assert_eq(String(runner.graph.get_component("A")["name"]), "A", "固定开关 A 名称 A")
	assert_eq(String(runner.graph.get_component("B")["name"]), "B", "固定开关 B 名称 B")
	assert_eq(String(runner.graph.get_component("Y")["name"]), "Y", "固定灯 Y 名称 Y")
	done()


# ---------------------------------------------------------------------------
# AC-003-1 / AC-003-4 结构校验：未知元件/端口/表结构拒绝
# ---------------------------------------------------------------------------

func test_level_def_rejects_invalid_data() -> void:
	var base: Dictionary = _load_json(AND_LEVEL_PATH)

	var unknown_allowed: Dictionary = base.duplicate(true)
	unknown_allowed["allowed_components"] = ["magic_gate"]
	_assert_rejected(unknown_allowed, "未知元件类型", "allowed_components 未知类型被拒绝")

	var unknown_fixed: Dictionary = base.duplicate(true)
	unknown_fixed["fixed_components"][0]["type"] = "magic_gate"
	_assert_rejected(unknown_fixed, "未知元件类型", "固定元件未知类型被拒绝")

	var unknown_goal_component: Dictionary = base.duplicate(true)
	unknown_goal_component["goal"]["inputs"][0]["component"] = "Z"
	_assert_rejected(unknown_goal_component, "未知组件", "目标引用未知组件被拒绝")

	var unknown_port: Dictionary = base.duplicate(true)
	unknown_port["goal"]["inputs"][0]["port"] = "nope"
	_assert_rejected(unknown_port, "未知端口", "目标引用未知端口被拒绝")

	var wrong_port_direction: Dictionary = base.duplicate(true)
	wrong_port_direction["goal"]["inputs"][0]["port"] = "in"
	_assert_rejected(wrong_port_direction, "未知端口", "输入项引用不存在/方向不符的端口被拒绝")

	var bad_cell: Dictionary = base.duplicate(true)
	bad_cell["goal"]["table"][0]["A"] = "yes"
	_assert_rejected(bad_cell, "必须是布尔值", "真值表单元格非布尔被拒绝")

	var missing_combination: Dictionary = base.duplicate(true)
	missing_combination["goal"]["table"] = missing_combination["goal"]["table"].slice(0, 3)
	_assert_rejected(missing_combination, "全部 4 种输入组合", "真值表未覆盖全部组合被拒绝")

	var duplicate_component: Dictionary = base.duplicate(true)
	duplicate_component["fixed_components"][1]["id"] = "A"
	_assert_rejected(duplicate_component, "固定元件 id 重复", "固定元件重复 id 被拒绝")

	var high_version: Dictionary = base.duplicate(true)
	high_version["schema_version"] = 2
	_assert_rejected(high_version, "高于当前支持版本", "高版本关卡被拒绝")
	done()


# ---------------------------------------------------------------------------
# AC-003-2 / AC-003-4 全组合判定通过
# ---------------------------------------------------------------------------

func test_truth_table_checker_passes_all_combinations() -> void:
	var level = _make_level_from_file(AND_LEVEL_PATH)
	var runner = LevelRunnerScript.new()
	assert_eq(runner.setup(level, null), "", "L02 初始图搭建成功")
	assert_true(runner.graph.has_component("A") and runner.graph.has_component("B"), "固定输入存在")
	assert_true(runner.graph.has_component("Y"), "固定输出存在")
	assert_eq(runner.graph.get_wire_count(), 0, "初始无导线")

	assert_eq(runner.graph.add_component("G", "and_gate", Vector2i(5, 2)), "", "放置与门")
	assert_true(bool(runner.graph.connect_ports("A", "out", "G", "a")["ok"]), "A 接入与门 a")
	assert_true(bool(runner.graph.connect_ports("B", "out", "G", "b")["ok"]), "B 接入与门 b")
	assert_true(bool(runner.graph.connect_ports("G", "out", "Y", "in")["ok"]), "与门输出接灯")

	var result: Dictionary = runner.check()
	assert_true(bool(result["ok"]), "与门电路四组合全部通过")
	assert_eq(int(result["checked_combinations"]), 4, "遍历全部 4 种输入组合")
	assert_eq((result["failures"] as Array).size(), 0, "无失败项")

	var a_state: bool = bool(runner.graph.get_component("A")["state"])
	assert_false(a_state, "判定不改变玩家画布上的开关状态")
	done()


# ---------------------------------------------------------------------------
# AC-003-4 失败定位：行号 / 期望 / 实际 / 输入组合
# ---------------------------------------------------------------------------

func test_truth_table_checker_reports_row_expected_actual() -> void:
	var level = _make_level_from_file(AND_LEVEL_PATH)
	var runner = LevelRunnerScript.new()
	assert_eq(runner.setup(level, null), "", "L02 初始图搭建成功")
	assert_eq(runner.graph.add_component("G", "and_gate", Vector2i(5, 2)), "", "放置与门")
	assert_true(bool(runner.graph.connect_ports("A", "out", "G", "a")["ok"]), "只接 A")
	assert_true(bool(runner.graph.connect_ports("G", "out", "Y", "in")["ok"]), "与门输出接灯")
	# B 悬空 = false，与门永远输出 false；只有 A=B=true 那一行不符。

	var result: Dictionary = runner.check()
	assert_false(bool(result["ok"]), "缺 B 连线时判定失败")
	assert_eq(int(result["checked_combinations"]), 4, "仍遍历全部组合")
	var failures: Array = result["failures"]
	assert_eq(failures.size(), 1, "仅高-高组合不符")
	if failures.size() == 1:
		var failure: Dictionary = failures[0]
		assert_eq(int(failure["row"]), 4, "失败定位到真值表第 4 行")
		assert_eq(String(failure["output_key"]), "Y", "失败输出为 Y")
		assert_true(bool(failure["expected"]), "期望灯亮")
		assert_false(bool(failure["actual"]), "实际灯灭")
		assert_true(bool(failure["inputs"]["A"]), "失败组合 A=1")
		assert_true(bool(failure["inputs"]["B"]), "失败组合 B=1")
		var text: String = TruthTableCheckerScript.format_failure(failure)
		assert_true(text.contains("第 4 行"), "提示含行号：%s" % text)
		assert_true(text.contains("期望 1"), "提示含期望值")
		assert_true(text.contains("实际 0"), "提示含实际值")
	done()


# ---------------------------------------------------------------------------
# AC-003-5 / AC-003-6 通关持久化与重置保留记录
# ---------------------------------------------------------------------------

func test_runner_completion_persists_and_reset_keeps_record() -> void:
	var dir: String = _make_temp_dir("levels_runner")
	var progress = ProgressScript.new(dir.path_join("progress.json"))
	assert_eq(progress.load(), "", "首次读取进度无错误")

	var level = _make_level_from_file(WIRE_LEVEL_PATH)
	var runner = LevelRunnerScript.new()
	assert_eq(runner.setup(level, progress), "", "L01 初始图搭建成功")
	assert_true(bool(runner.graph.connect_ports("S", "out", "L", "in")["ok"]), "开关接灯")

	var result: Dictionary = runner.check()
	assert_true(bool(result["ok"]), "L01 判定通过")
	assert_eq(String(result.get("save_error", "")), "", "进度保存成功")
	assert_true(progress.is_completed("L01"), "内存进度记录 L01 通关")
	assert_true(FileAccess.file_exists(progress.path), "进度文件已落盘")

	var reopened = ProgressScript.new(progress.path)
	assert_eq(reopened.load(), "", "重启后读取进度无错误")
	assert_true(reopened.is_completed("L01"), "重启后保留通关记录（AC-003-5）")

	assert_eq(runner.reset(), "", "重置成功")
	assert_eq(runner.graph.get_wire_count(), 0, "重置后回到初始图（无导线）")
	assert_eq(runner.graph.get_component_count(), 2, "重置不丢固定元件")
	assert_true(progress.is_completed("L01"), "重置不改变通关记录（AC-003-6）")

	var after_reset: Dictionary = runner.check()
	assert_false(bool(after_reset["ok"]), "重置后未连线不能通关")
	assert_true(progress.is_completed("L01"), "重置后再次检查仍保留记录")

	assert_true(bool(runner.graph.connect_ports("S", "out", "L", "in")["ok"]), "重新接好线")
	var again: Dictionary = runner.check()
	assert_true(bool(again["ok"]), "再次通关成功")
	assert_eq(progress.get_completed_levels().count("L01"), 1, "重复通关不产生重复记录")
	_cleanup_temp_dirs()
	done()


func test_free_play_unlock_boundary() -> void:
	var progress = ProgressScript.new(_make_temp_dir("levels_unlock").path_join("progress.json"))
	for level_id in ["L01", "L02", "L03", "L04"]:
		assert_true(progress.mark_completed(level_id), "标记 %s 通关" % level_id)

	assert_false(
		LevelRunnerScript.is_free_play_unlocked(progress),
		"4/5 关时自由创造仍锁定"
	)
	assert_false(
		LevelCatalogScript.is_free_play_unlocked(progress.get_completed_levels()),
		"关卡目录同样判定 4/5 锁定"
	)
	assert_true(
		LevelCatalogScript.is_unlocked("L05", progress.get_completed_levels()),
		"4/5 时第 5 关已解锁"
	)

	assert_true(progress.mark_completed("L05"), "标记 L05 通关")
	assert_true(LevelRunnerScript.is_free_play_unlocked(progress), "5/5 关后自由创造解锁")
	assert_true(
		LevelCatalogScript.is_free_play_unlocked(progress.get_completed_levels()),
		"关卡目录同样判定 5/5 解锁"
	)
	_cleanup_temp_dirs()
	done()


# ---------------------------------------------------------------------------
# 玩法场景：加载关卡、规则限制、检查与重置
# ---------------------------------------------------------------------------

func test_level_play_scene_loads_level_and_enforces_rules() -> void:
	var packed: PackedScene = load(LEVEL_PLAY_SCENE) as PackedScene
	assert_true(packed != null, "关卡玩法场景可加载")
	if packed == null:
		done()
		return
	var scene: Node = packed.instantiate()
	scene.ensure_ready()

	var data: Dictionary = _load_json(WIRE_LEVEL_PATH)
	assert_eq(scene.load_level_data(data), "", "玩法场景加载 L01")
	var title := scene.get_node_or_null("Title") as Label
	assert_true(title != null and title.text == "点亮灯泡", "默认标题为冒号前短名称")
	if title != null:
		assert_true(title.text.length() <= 8, "短标题不超过 8 字")
	var wire_level = _make_level_from_file(WIRE_LEVEL_PATH)
	assert_true(wire_level != null, "L01 可解析用于目标短语")
	var phrase_text: String = ""
	if wire_level != null:
		phrase_text = LevelPlayScript.goal_phrase(wire_level)
		assert_eq(phrase_text, "把开关接到灯", "无冒号标题时从 hint 提炼 ≤16 字目标短语")
		assert_true(phrase_text.length() <= 16, "目标短语不超过 16 字")
	if title != null:
		assert_true(
			title.mouse_filter != Control.MOUSE_FILTER_IGNORE and title.tooltip_text != "",
			"标题可接收悬停且目标提示非空（避免 tooltip 永不显示）"
		)
		assert_eq(title.tooltip_text, phrase_text, "目标短语作为标题悬停提示")
	var goal_button := scene.get_node_or_null("GoalButton") as Button
	assert_true(goal_button != null and goal_button.text == "?", "顶栏按钮显示为 ?")
	if goal_button != null:
		assert_true(goal_button.tooltip_text.contains("把开关接到灯"), "帮助按钮悬停提示含目标短语")

	var hint := scene.get_node_or_null("HelpPanel/HelpScroll/HelpContent/Hint") as Label
	assert_true(hint != null and hint.text.contains("开关"), "保留完整提示文本供帮助面板")
	if hint != null:
		assert_false(hint.visible, "AC-003-7 默认隐藏长提示")
		assert_false(hint.text.contains("60 秒"), "提示不含倒计时文案")
		assert_false(hint.text.contains("检查"), "提示不再要求点检查")
	var goal := scene.get_node_or_null("HelpPanel/HelpScroll/HelpContent/GoalLabel") as Label
	assert_true(goal != null and goal.text.contains("目标真值表"), "目标真值表内容完整")
	assert_true(goal != null and not goal.visible, "AC-003-7 关卡模式默认隐藏真值表")
	if goal != null:
		assert_true(goal.text.contains("S=1"), "真值表展示输入组合")
	var help_panel := scene.get_node_or_null("HelpPanel") as Control
	assert_true(help_panel != null and help_panel is Panel, "帮助面板有背景")
	assert_true(help_panel != null and not help_panel.visible, "帮助面板默认隐藏")
	# AC-006-10 / D-035：默认不显示目标图形行，帮助面板也不再有顶部图标组。
	assert_true(scene.get_node_or_null("GoalIcons") == null, "AC-006-10 默认无 GoalIcons 目标图形行")
	assert_true(
		scene.get_node_or_null("HelpPanel/HelpScroll/HelpContent/HelpGoalIcons") == null,
		"AC-006-10 帮助面板无目标图标组"
	)
	assert_true(title != null and title.visible, "默认仍显示短标题")

	var status := scene.get_node_or_null("StatusLabel") as Label
	assert_true(status != null and status.text == "", "AC-003-7 初始状态栏为空")
	var check := scene.get_node_or_null("CheckButton") as Button
	assert_true(check != null and not check.visible, "AC-003-8 默认流程不再显示检查按钮")
	var next_button := scene.get_node_or_null("NextButton") as Button
	assert_true(next_button != null and not next_button.visible, "未通关时不显示下一关按钮")

	# T-031：顶栏「?」展开完整提示 + 真值表，再点关闭；面板不压元件栏/底部按钮。
	assert_true(goal_button != null and goal_button.text == "?", "顶栏按钮显示为 ?")
	var close_button := scene.get_node_or_null("HelpPanel/HelpCloseButton") as Button
	assert_true(close_button != null, "帮助面板有关闭按钮")
	if goal_button != null and help_panel != null:
		goal_button.pressed.emit()
		assert_true(help_panel.visible, "点击 ? 展开帮助面板")
		assert_true(hint != null and hint.visible, "帮助面板显示完整提示")
		assert_true(goal != null and goal.visible, "帮助面板显示真值表")
		assert_true(scene.get_node_or_null("GoalIcons") == null, "展开帮助仍无目标图形行")

		var palette_node = scene.get_node_or_null("Palette")
		assert_true(palette_node != null, "挂载元件栏")
		if palette_node != null:
			var panel_rect := Rect2(
				Vector2(help_panel.offset_left, help_panel.offset_top),
				Vector2(help_panel.offset_right - help_panel.offset_left, help_panel.offset_bottom - help_panel.offset_top)
			)
			var palette_rect := Rect2(
				Vector2(palette_node.offset_left, palette_node.offset_top),
				Vector2(palette_node.offset_right - palette_node.offset_left, palette_node.offset_bottom - palette_node.offset_top)
			)
			assert_false(panel_rect.intersects(palette_rect), "帮助面板不遮挡左侧工具栏")
			var canvas_node = scene.get_node_or_null("Canvas")
			assert_true(canvas_node != null, "挂载画布")
			if canvas_node != null:
				# T-037：画布全屏铺满，帮助面板作为浮层覆盖其上（绘制/输入顺序在画布之后），
				# 不再要求矩形互不相交；用节点顺序证明浮层在上层。
				assert_true(canvas_node.get_index() < help_panel.get_index(), "帮助面板作为浮层绘制在画布之上")
				assert_eq(canvas_node.anchor_right, 1.0, "画布右锚点铺满安全区")
				assert_eq(canvas_node.anchor_bottom, 1.0, "画布下锚点铺满安全区")
				assert_eq(canvas_node.offset_left, 0.0, "画布从 x=0 开始，不再留左栏")
				assert_eq(canvas_node.offset_top, 0.0, "画布从 y=0 开始")
			var reset_rect := Rect2(
				Vector2(scene.get_node("ResetButton").offset_left, scene.get_node("ResetButton").offset_top),
				Vector2(52, 52)
			)
			assert_false(panel_rect.intersects(reset_rect), "帮助面板不遮挡底部按钮")
			assert_eq(panel_rect.position, Vector2(64, 64), "帮助面板悬浮在顶栏下方、工具栏右侧")
			assert_eq(panel_rect.size, Vector2(320, 380), "帮助面板使用 320×380 浮层")
		var help_scroll := scene.get_node_or_null("HelpPanel/HelpScroll") as ScrollContainer
		assert_true(help_scroll != null, "帮助面板内部可滚动")
		var help_content := scene.get_node_or_null("HelpPanel/HelpScroll/HelpContent") as VBoxContainer
		assert_true(help_content != null, "帮助内容按 Hint→真值表 纵向排列")

		goal_button.pressed.emit()
		assert_false(help_panel.visible, "再次点击 ? 收起帮助面板")
		assert_true(hint != null and not hint.visible, "收起后提示重新隐藏")
		assert_true(goal != null and not goal.visible, "收起后真值表重新隐藏")

		# 返工 1：面板内 × 也能关闭。
		if close_button != null:
			goal_button.pressed.emit()
			assert_true(help_panel.visible, "再次展开帮助面板")
			close_button.pressed.emit()
			assert_false(help_panel.visible, "点击 × 关闭帮助面板")

	# AC-006-8 / T-037，T-047 / AC-006-11：左侧悬浮工具栏 6 个 52×52 方形图标竖排，
	# 间距 8，内容高 52×6 + 8×5 = 352px，与场景 Palette 高度一致；整条加 2px 外框。
	var palette = scene.get_node_or_null("Palette")
	assert_true(palette != null, "挂载元件栏")
	if palette != null:
		palette.ensure_entries()
		assert_eq(palette.get_entry_count(), 6, "工具栏保持 6 个元件图标")
		assert_eq(palette.get_entry_types().size(), 6, "六类元件数据完整")
		var content_height: float = 6.0 * ComponentPaletteScript.ENTRY_MIN_SIZE.y \
			+ 5.0 * float(ComponentPaletteScript.ENTRY_SEPARATION)
		assert_eq(ComponentPaletteScript.ENTRY_MIN_SIZE, Vector2(52, 52), "图标放大到 52×52（≥52px 触控）")
		assert_eq(ComponentPaletteScript.ENTRY_SEPARATION, 8, "图标间距 8px")
		assert_eq(content_height, 352.0, "6 项 52px + 5 个 8px 间距 = 352px")
		assert_true(palette.get_combined_minimum_size().y <= 352.0, "工具栏内容高不超过 352px")
		assert_eq(
			Rect2(
				Vector2(palette.offset_left, palette.offset_top),
				Vector2(palette.offset_right - palette.offset_left, palette.offset_bottom - palette.offset_top)
			),
			Rect2(Vector2(8, 88), Vector2(52, 352)),
			"工具栏悬浮在左侧 x=8、y=88"
		)
		assert_true(ComponentPaletteScript.FRAME_OUTLINE == 2.0, "工具栏外框 2px")

	var canvas = scene.get_node_or_null("Canvas")
	assert_true(canvas != null, "挂载画布")
	assert_eq(canvas.get_graph().get_component_count(), 2, "画布载入预置元件")
	assert_eq(canvas.get_component_ids().size(), 2, "画布生成元件视图")

	# 规则：L01 不允许新增元件；固定元件不可删除。
	assert_eq(canvas.add_component("and_gate", Vector2i(5, 5)), "", "不允许放置的元件被拒绝")
	assert_eq(canvas.get_graph().get_component_count(), 2, "被拒绝后图不变")
	assert_true(canvas.get_last_message().contains("不允许"), "拒绝原因可见")
	canvas.select_component("S")
	assert_false(canvas.delete_selected(), "固定元件不可删除")
	assert_true(canvas.get_graph().has_component("S"), "固定元件仍在")

	# AC-003-8：接好线后不发检查信号即自动通关，进度写入且只反馈一次。
	scene.runner.progress = ProgressScript.new(_make_temp_dir("levels_scene").path_join("progress.json"))
	assert_true(bool(canvas.connect_ports("S", "out", "L", "in")["ok"]), "场景内可连线")
	assert_true(scene.runner.progress.is_completed("L01"), "自动判定写入进度")
	assert_true(status != null and status.text.contains("灯亮了"), "自动判定显示成功反馈")
	assert_eq(scene.get_success_count(), 1, "成功反馈只出现一次")
	assert_true(next_button != null and next_button.visible, "成功后显示下一关按钮")
	if next_button != null:
		assert_eq(next_button.text, "▶", "非最后一关显示下一关符号")
		assert_true(next_button.tooltip_text.contains("下一关"), "下一关按钮有悬停说明")
	var success_icon := scene.get_node_or_null("SuccessIcon") as Node2D
	assert_true(success_icon != null and success_icon.visible, "成功反馈带灯的图形")
	if success_icon != null:
		assert_true(success_icon.get_child_count() > 0, "成功图标已生成")

	# 后续图变化不再重复成功反馈（同一关卡会话只一次）。
	canvas.set_component_state("S", true)
	assert_eq(scene.get_success_count(), 1, "后续图变化不重复成功反馈")

	scene.call("_on_reset_pressed")
	assert_eq(canvas.get_graph().get_wire_count(), 0, "场景重置清空玩家连线")
	assert_true(scene.runner.progress.is_completed("L01"), "场景重置不丢通关记录")
	assert_eq(status.text, "", "重置不显示常驻说明文字")
	assert_false(next_button.visible, "返工 1：重置后隐藏下一关按钮")
	assert_false(success_icon.visible, "返工 1：重置后隐藏成功图标")
	assert_false(scene.is_level_success(), "返工 1：重置后成功锁复位")
	# 重置后可再次搭好并再次反馈（进度不重复记录）。
	assert_true(bool(canvas.connect_ports("S", "out", "L", "in")["ok"]), "重置后重新接好线")
	assert_eq(scene.get_success_count(), 2, "重置后可再次反馈成功")
	assert_true(status.text.contains("灯亮了"), "重置后再次显示成功反馈")
	assert_true(next_button.visible, "重置后再次显示下一关按钮")
	assert_eq(scene.runner.progress.get_completed_levels().count("L01"), 1, "重复通关不重复记录")

	# 关卡目录取下一关。
	assert_eq(scene.next_level_id("L01"), "L02", "L01 的下一关为 L02")
	assert_eq(scene.next_level_id("L04"), "L05", "L04 的下一关为 L05")
	assert_eq(scene.next_level_id("L05"), "", "最后一关没有下一关")
	assert_eq(scene.next_level_id("L06"), "", "可选关之后返回")

	# L02：错误电路静默不报错；补齐后再次自动通关。
	var and_data: Dictionary = _load_json(AND_LEVEL_PATH)
	assert_eq(scene.load_level_data(and_data), "", "玩法场景加载 L02")
	assert_eq(title.text, "与门", "L02 短标题只显示冒号前名称")
	assert_eq(title.tooltip_text, "两个都按下才亮", "L02 冒号后短句作为标题目标提示")
	assert_false(scene.is_level_success(), "切换关卡重置成功态")
	assert_false(next_button.visible, "切换关卡隐藏下一关按钮")
	var gate_id: String = canvas.add_component("and_gate", Vector2i(5, 2))
	assert_true(gate_id != "", "L02 放置与门")
	assert_true(bool(canvas.connect_ports("A", "out", gate_id, "a")["ok"]), "只接 A")
	assert_true(bool(canvas.connect_ports(gate_id, "out", "Y", "in")["ok"]), "与门输出接灯")
	assert_eq(status.text, "", "错误电路不持续报错")
	assert_eq(scene.get_success_count(), 0, "错误电路不触发成功反馈")
	assert_true(bool(canvas.connect_ports("B", "out", gate_id, "b")["ok"]), "补接 B")
	assert_eq(scene.get_success_count(), 1, "补齐后自动通关一次")

	# L02 帮助面板：图标 + 提示 + 完整真值表，窄栏内换行并可滚动。
	if goal_button != null and help_panel != null:
		goal_button.pressed.emit()
		assert_true(goal.visible and hint.visible, "L02 帮助面板显示提示与真值表")
		var lines: int = goal.text.split("\n").size()
		assert_true(lines >= 6, "L02 真值表含表头与 4 行输入组合")
		assert_eq(goal.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART, "真值表在窄栏内自动换行")
		var help_scroll := scene.get_node_or_null("HelpPanel/HelpScroll") as ScrollContainer
		assert_true(help_scroll != null, "帮助面板内容可用滚动容器查看")
		if help_scroll != null:
			assert_eq(help_scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED, "帮助面板禁止横向滚动以强制换行")

	scene.free()
	_cleanup_temp_dirs()
	done()


# ---------------------------------------------------------------------------
# T-023 元件栏白名单过滤与可见拒绝（AC-002-13 / AC-003-2）
# ---------------------------------------------------------------------------

func test_level_palette_filters_by_allowed_and_shows_visible_rejection() -> void:
	var packed: PackedScene = load(LEVEL_PLAY_SCENE) as PackedScene
	assert_true(packed != null, "玩法场景可加载")
	if packed == null:
		done()
		return
	var scene: Node = packed.instantiate()
	scene.ensure_ready()
	var palette = scene.get_node_or_null("Palette")
	var canvas = scene.get_node_or_null("Canvas")
	var status := scene.get_node_or_null("StatusLabel") as Label
	assert_true(palette != null and canvas != null and status != null, "玩法场景挂载元件栏/画布/状态栏")
	if palette == null or canvas == null or status == null:
		scene.free()
		done()
		return
	palette.ensure_entries()
	assert_eq(palette.get_entry_count(), 6, "过滤只隐藏条目，不移除 6 项数据")

	# L01：allowed 为空 → 六项全部隐藏 + 「本关只需连线」短提示。
	assert_eq(scene.load_level_data(_load_json(WIRE_LEVEL_PATH)), "", "加载 L01")
	assert_eq(palette.get_visible_entry_types().size(), 0, "L01 元件栏无可见条目")
	for component_type in palette.get_entry_types():
		var entry = palette.get_entry(component_type)
		assert_false(entry.visible, "L01 隐藏 %s" % component_type)
		assert_false(entry.is_enabled(), "L01 禁用 %s" % component_type)
	assert_true(palette.is_hint_visible(), "L01 显示只需连线提示")
	assert_eq(palette.get_hint_text(), "本关只需连线", "提示短且明确")
	assert_false(palette.request_drag("and_gate"), "隐藏条目不可发起拖拽")

	# 兜底：绕过元件栏直接调用也被拒绝，并在玩法 UI 显示可见原因。
	var rejected: Array[String] = []
	canvas.placement_rejected.connect(func(message: String) -> void: rejected.append(message))
	assert_eq(canvas.add_component("and_gate", Vector2i(5, 5)), "", "绕过 UI 拖入不允许元件被拒绝")
	assert_eq(canvas.get_graph().get_component_count(), 2, "拒绝后画布仍只有预置元件")
	assert_eq(rejected.size(), 1, "规则拒绝发出 placement_rejected")
	assert_true(rejected[0].contains("不允许"), "拒绝消息说明原因：%s" % rejected[0])
	assert_true(status.text.contains("不允许"), "玩法 UI 显示可见原因：%s" % status.text)
	scene.expire_transient_status(Time.get_ticks_msec() + 10000)
	assert_eq(status.text, "", "数秒后清除拒绝提示")

	# L02：仅 and_gate 可见，其余隐藏，L01 提示消失。
	assert_eq(scene.load_level_data(_load_json(AND_LEVEL_PATH)), "", "加载 L02")
	assert_eq(",".join(palette.get_visible_entry_types()), "and_gate", "L02 只显示与门")
	assert_false(palette.is_hint_visible(), "L02 不显示 L01 提示")
	for hidden_type in ["input_switch", "output_lamp", "or_gate", "not_gate", "xor_gate"]:
		assert_false(palette.get_entry(hidden_type).visible, "L02 隐藏 %s" % hidden_type)

	# L03–L05：只显示对应门。
	var expected_gates: Dictionary = { "L03": "or_gate", "L04": "not_gate", "L05": "xor_gate" }
	for level_id in expected_gates.keys():
		var path: String = LevelRunnerScript.find_level_path(level_id)
		assert_true(path != "", "%s 关卡文件存在" % level_id)
		assert_eq(scene.load_level_file(path), "", "加载 %s" % level_id)
		assert_eq(
			",".join(palette.get_visible_entry_types()),
			String(expected_gates[level_id]),
			"%s 只显示对应门" % level_id
		)

	# 自由创造：六项全部恢复可见可拖。
	var dir: String = _make_temp_dir("palette_freeplay")
	var progress = ProgressScript.new(dir.path_join("progress.json"))
	for level_id in ["L01", "L02", "L03", "L04", "L05"]:
		progress.mark_completed(level_id)
	assert_eq(scene.load_free_play(progress), "", "进入自由创造")
	assert_eq(palette.get_visible_entry_types().size(), 6, "自由创造恢复六项")
	assert_false(palette.is_hint_visible(), "自由创造不显示关卡提示")
	for component_type in palette.get_entry_types():
		assert_true(palette.get_entry(component_type).visible, "自由创造可见 %s" % component_type)
		assert_true(palette.get_entry(component_type).is_enabled(), "自由创造可拖 %s" % component_type)
	assert_true(palette.request_drag("xor_gate"), "自由创造可发起任意类型拖拽")
	assert_true(canvas.add_component("or_gate", Vector2i(5, 5)) != "", "自由创造可放置任意门")

	# 切换回关卡后过滤状态正确重置。
	assert_eq(scene.load_level_data(_load_json(AND_LEVEL_PATH)), "", "切回 L02")
	assert_eq(",".join(palette.get_visible_entry_types()), "and_gate", "切回关卡后恢复白名单过滤")

	scene.free()
	_cleanup_temp_dirs()
	done()


# ---------------------------------------------------------------------------
# T-008 正式 5 关内容（AC-003-2、AC-003-3）
# ---------------------------------------------------------------------------

func test_real_teaching_levels_load_and_match_catalog() -> void:
	var paths: Array = LevelRunnerScript.level_file_paths()
	assert_eq(paths.size(), 6, "resources/levels 含 5 份教学关 + 1 份可选半加器")
	assert_eq(LevelCatalogScript.count(), 5, "关卡目录仍固定 5 关教学")

	for index in range(REAL_LEVELS.size()):
		var spec: Dictionary = REAL_LEVELS[index]
		var level_id: String = String(spec["id"])
		var expected_path: String = LevelRunnerScript.LEVELS_DIR.path_join(String(spec["file"]))
		assert_eq(
			String(LevelRunnerScript.find_level_path(level_id)),
			expected_path,
			"%s 可按 id 定位到 %s" % [level_id, spec["file"]]
		)

		var loaded: Array = LevelRunnerScript.load_level_file(expected_path)
		assert_eq(String(loaded[0]), "", "%s 通过结构校验" % level_id)
		if loaded[0] != "":
			continue
		var level = loaded[1]
		assert_eq(String(level.id), level_id, "%s id" % level_id)
		assert_eq(int(level.order), int(spec["order"]), "%s order" % level_id)
		assert_true(level.title.contains(String(spec["title"])), "%s 中文标题：%s" % [level_id, level.title])
		assert_false(level.hint.strip_edges().is_empty(), "%s 有中文提示" % level_id)
		assert_eq(
			level.get_truth_table().size(),
			level.get_required_combinations(),
			"%s 目标真值表覆盖全部输入组合" % level_id
		)

		var allowed: Array = spec["allowed"]
		assert_eq(level.allowed_components.size(), allowed.size(), "%s 允许元件数量" % level_id)
		for component_type in allowed:
			assert_true(level.allowed_components.has(String(component_type)), "%s 允许 %s" % [level_id, component_type])

		assert_eq(String(LevelCatalogScript.LEVEL_IDS[index]), level_id, "目录第 %d 关 id 一致" % (index + 1))
		assert_true(
			String(LevelCatalogScript.LEVEL_TITLES[index]).contains(String(spec["title"])),
			"目录第 %d 关标题与关卡一致" % (index + 1)
		)
	done()


func test_real_levels_pass_truth_table_with_correct_circuit() -> void:
	for spec in REAL_LEVELS:
		var level_id: String = String(spec["id"])
		var level = _load_real_level(level_id)
		assert_true(level != null, "%s 可加载" % level_id)
		if level == null:
			continue

		var runner = LevelRunnerScript.new()
		assert_eq(runner.setup(level, null), "", "%s 初始图搭建成功" % level_id)
		assert_true(
			_build_correct_circuit(runner, String(spec["gate"])),
			"%s 正确电路搭建完成" % level_id
		)

		var result: Dictionary = runner.check()
		assert_true(bool(result["ok"]), "%s 正确电路全组合通过" % level_id)
		assert_eq(
			int(result["checked_combinations"]),
			int(level.get_required_combinations()),
			"%s 遍历全部输入组合" % level_id
		)
		assert_eq((result["failures"] as Array).size(), 0, "%s 无失败项" % level_id)
	done()


func test_real_levels_reject_wrong_circuit() -> void:
	for spec in REAL_LEVELS:
		var level_id: String = String(spec["id"])
		var level = _load_real_level(level_id)
		assert_true(level != null, "%s 可加载" % level_id)
		if level == null:
			continue

		var runner = LevelRunnerScript.new()
		assert_eq(runner.setup(level, null), "", "%s 初始图搭建成功" % level_id)
		var result: Dictionary = runner.check()
		assert_false(bool(result["ok"]), "%s 未搭电路时判定失败" % level_id)
		assert_eq(
			int(result["checked_combinations"]),
			int(level.get_required_combinations()),
			"%s 失败时仍遍历全部组合" % level_id
		)
		assert_true((result["failures"] as Array).size() > 0, "%s 返回失败项" % level_id)

	# 语义错误的电路：L05 用「或」替代「异或」，只在 A、B 同为高时暴露差异。
	var xor_level = _load_real_level("L05")
	var xor_runner = LevelRunnerScript.new()
	assert_eq(xor_runner.setup(xor_level, null), "", "L05 初始图搭建成功")
	assert_eq(xor_runner.graph.add_component("G", "or_gate", Vector2i(5, 2)), "", "L05 放置或门")
	assert_true(bool(xor_runner.graph.connect_ports("A", "out", "G", "a")["ok"]), "L05 A 接入或门")
	assert_true(bool(xor_runner.graph.connect_ports("B", "out", "G", "b")["ok"]), "L05 B 接入或门")
	assert_true(bool(xor_runner.graph.connect_ports("G", "out", "Y", "in")["ok"]), "L05 或门输出接灯")

	var wrong_result: Dictionary = xor_runner.check()
	assert_false(bool(wrong_result["ok"]), "L05 用或门替代异或门判定失败")
	var wrong_failures: Array = wrong_result["failures"]
	assert_eq(wrong_failures.size(), 1, "L05 仅高-高组合不符")
	if wrong_failures.size() == 1:
		var failure: Dictionary = wrong_failures[0]
		assert_eq(int(failure["row"]), 4, "L05 失败定位到真值表第 4 行")
		assert_false(bool(failure["expected"]), "L05 第 4 行期望灯灭")
		assert_true(bool(failure["actual"]), "L05 第 4 行实际灯亮")
	done()


# ---------------------------------------------------------------------------
# T-024 教学节奏：L01 单线快启、L02–L05 先放门、可选半加器、沙盒种子
# ---------------------------------------------------------------------------

func test_l01_is_single_wire_and_teaching_hints_put_gate_first() -> void:
	var l01 = _load_real_level("L01")
	assert_true(l01 != null, "L01 可加载")
	if l01 != null:
		assert_eq(l01.allowed_components.size(), 0, "L01 不堆元件库（只连线）")
		assert_eq(l01.fixed_components.size(), 2, "L01 只预置开关与灯")
		assert_eq(l01.get_input_count(), 1, "L01 只有一个输入、目标只需一根线")
		assert_true(l01.hint.contains("一根线"), "L01 提示强调只需要一根线：%s" % l01.hint)
		# 返工 1：真实 L01 文案清洗后不重复、不残留倒计时/检查说法。
		var cleaned: String = LevelPlayScript.display_hint(l01.hint)
		assert_false(cleaned.contains("60 秒"), "真实 L01 帮助提示无倒计时：%s" % cleaned)
		assert_false(cleaned.contains("检查"), "真实 L01 帮助提示不再要求点检查：%s" % cleaned)
		assert_eq(_count_text(cleaned, "电路对了会自动通关"), 1, "真实 L01 自动通关说明只出现一次：%s" % cleaned)

	for level_id in ["L02", "L03", "L04", "L05"]:
		var level = _load_real_level(level_id)
		assert_true(level != null, "%s 可加载" % level_id)
		if level != null:
			assert_true(
				level.hint.contains("先放门"),
				"%s 提示补「先放门，再接线」：%s" % [level_id, level.hint]
			)
	done()


func test_half_adder_bonus_level_is_optional_and_passes() -> void:
	assert_eq(
		String(LevelRunnerScript.find_level_path("L06")),
		BONUS_LEVEL_PATH,
		"L06 可按 id 定位到可选半加器文件"
	)
	var loaded: Array = LevelRunnerScript.load_level_file(BONUS_LEVEL_PATH)
	assert_eq(String(loaded[0]), "", "L06 通过结构校验")
	if loaded[0] != "":
		done()
		return
	var level = loaded[1]
	assert_eq(String(level.id), "L06", "L06 id")
	assert_eq(int(level.order), 6, "L06 排在 5 关之后")
	assert_true(level.title.contains("半加器"), "L06 中文标题")
	assert_true(level.hint.contains("先放门"), "L06 提示先放门")
	assert_eq(level.allowed_components.size(), 2, "L06 允许两种门")
	assert_true(level.allowed_components.has("and_gate"), "L06 允许与门")
	assert_true(level.allowed_components.has("xor_gate"), "L06 允许异或门")
	assert_eq(level.fixed_components.size(), 4, "L06 预置 A/B/S/C")
	assert_eq(level.get_goal_outputs().size(), 2, "L06 目标两个输出 S/C")
	assert_eq(level.get_truth_table().size(), 4, "L06 覆盖 4 种输入组合")

	# 正确电路：异或得到 S（和）、与门得到 C（进位）。
	var runner = LevelRunnerScript.new()
	assert_eq(runner.setup(level, null), "", "L06 初始图搭建成功")
	assert_eq(runner.graph.add_component("X", "xor_gate", Vector2i(5, 1)), "", "放置异或门")
	assert_eq(runner.graph.add_component("G", "and_gate", Vector2i(5, 4)), "", "放置与门")
	assert_true(bool(runner.graph.connect_ports("A", "out", "X", "a")["ok"]), "A 接异或 a")
	assert_true(bool(runner.graph.connect_ports("B", "out", "X", "b")["ok"]), "B 接异或 b")
	assert_true(bool(runner.graph.connect_ports("X", "out", "S", "in")["ok"]), "异或输出接灯 S")
	assert_true(bool(runner.graph.connect_ports("A", "out", "G", "a")["ok"]), "A 接与门 a")
	assert_true(bool(runner.graph.connect_ports("B", "out", "G", "b")["ok"]), "B 接与门 b")
	assert_true(bool(runner.graph.connect_ports("G", "out", "C", "in")["ok"]), "与门输出接灯 C")
	var result: Dictionary = runner.check()
	assert_true(bool(result["ok"]), "L06 正确电路 4 种组合全部通过")
	assert_eq(int(result["checked_combinations"]), 4, "L06 遍历全部组合")

	# 解锁：L06 不进入 5 关主线，也不替代 L05 参与自由创造判定。
	assert_false(LevelCatalogScript.LEVEL_IDS.has("L06"), "L06 不在 5 关教学目录")
	assert_true(LevelCatalogScript.has_level("L06"), "目录允许进入可选关")
	var four: Array = ["L01", "L02", "L03", "L04"]
	var optional_locked: Array[Dictionary] = LevelCatalogScript.optional_entries(four)
	assert_eq(optional_locked.size(), 1, "一个可选挑战入口")
	assert_false(bool(optional_locked[0]["unlocked"]), "4/5 关时半加器仍锁定")
	assert_false(LevelCatalogScript.is_free_play_unlocked(four), "4/5 关自由创造仍锁定")
	four.append("L05")
	var optional_unlocked: Array[Dictionary] = LevelCatalogScript.optional_entries(four)
	assert_true(bool(optional_unlocked[0]["unlocked"]), "5 关教学后半加器解锁")
	assert_true(LevelCatalogScript.is_free_play_unlocked(four), "5 关教学后自由创造解锁")
	assert_false(LevelCatalogScript.is_free_play_unlocked(["L06"]), "只通 L06 不解锁自由创造")
	done()


func test_free_play_seed_graph_is_half_built_and_clearable() -> void:
	var seed = LevelRunnerScript.make_sandbox_seed_graph()
	assert_eq(seed.get_component_count(), 4, "种子电路 4 个元件")
	for component_id in ["A", "B", "G", "Y"]:
		assert_true(seed.has_component(component_id), "种子包含元件 %s" % component_id)
	assert_eq(String(seed.get_component("G")["type"]), "and_gate", "种子含一个与门")
	assert_eq(seed.get_wire_count(), 2, "种子只接了两根线（半成品）")
	assert_true(
		bool(seed.connect_ports("B", "out", "G", "b")["ok"]),
		"B 尚未接入与门，玩家可补接"
	)

	var empty = LevelRunnerScript.make_empty_sandbox_graph()
	assert_eq(empty.get_component_count(), 0, "清空后无元件")
	assert_eq(empty.get_wire_count(), 0, "清空后无导线")
	assert_eq(String(empty.to_dict().get("kind", "")), "circuit", "空沙盒仍是合法电路文档")
	done()


## T-037 / AC-006-8：960×540 全屏工作台布局。
## 画布铺满安全区；左方 52×52 图标、右详情、右上系统按钮、底部操作均为浮层；
## 预置元件经初始 pan 偏移后不被顶栏/工具栏遮挡；默认不显示目标图形行（AC-006-10）。
func test_fullscreen_workbench_layout_does_not_cover_presets() -> void:
	var packed: PackedScene = load(LEVEL_PLAY_SCENE) as PackedScene
	assert_true(packed != null, "玩法场景可加载")
	if packed == null:
		done()
		return
	var scene: Node = packed.instantiate()
	scene.ensure_ready()
	assert_eq(scene.load_level_data(_load_json(AND_LEVEL_PATH)), "", "加载 L02")
	var canvas = scene.get_node_or_null("Canvas")
	assert_true(canvas != null, "挂载画布")
	if canvas == null:
		scene.free()
		done()
		return

	# 全屏画布：四边锚点铺满安全区，offset 归零，不再 x=232 起。
	assert_eq(canvas.anchor_left, 0.0, "画布左锚点 0")
	assert_eq(canvas.anchor_top, 0.0, "画布上锚点 0")
	assert_eq(canvas.anchor_right, 1.0, "画布右锚点 1")
	assert_eq(canvas.anchor_bottom, 1.0, "画布下锚点 1")
	assert_eq(Vector2(canvas.offset_left, canvas.offset_top), Vector2.ZERO, "画布从安全区左上角开始")
	assert_eq(Vector2(canvas.offset_right, canvas.offset_bottom), Vector2.ZERO, "画布右/下 offset 归零")

	# 左侧悬浮工具栏：6 个 52×52 图标，x=8、y=88、间距 8（T-047 放大）。
	var palette = scene.get_node_or_null("Palette")
	assert_true(palette != null, "挂载左侧工具栏")
	if palette != null:
		assert_eq(Vector2(palette.offset_left, palette.offset_top), Vector2(8, 88), "工具栏悬浮在 x=8、y=88")
		assert_eq(palette.offset_right - palette.offset_left, 52.0, "工具栏宽 52px")
		assert_eq(palette.offset_bottom - palette.offset_top, 352.0, "6 个 52px 图标 + 5×8px 间距")

	# 系统按钮固定右上角，T-047 放大到 52×52（≥52px 触控）。
	var back := scene.get_node_or_null("BackButton") as Button
	var goal := scene.get_node_or_null("GoalButton") as Button
	var gear := scene.get_node_or_null("GearButton") as Button
	assert_true(back != null and goal != null and gear != null, "系统按钮挂载")
	if back != null and goal != null and gear != null:
		for button in [back, goal, gear]:
			var rect := _effective_rect(button, Vector2(960, 540))
			assert_true(rect.size.x >= 52.0 and rect.size.y >= 52.0, "系统按钮触控目标 ≥52px")
			assert_true(rect.position.y >= 0.0 and rect.end.y <= 60.0, "系统按钮固定在顶栏")
		var back_rect := _effective_rect(back, Vector2(960, 540))
		var gear_rect := _effective_rect(gear, Vector2(960, 540))
		var goal_rect := _effective_rect(goal, Vector2(960, 540))
		assert_eq(back_rect.end, Vector2(948, 60), "返回按钮贴右上角")
		assert_true(gear_rect.end.x <= back_rect.position.x, "齿轮在返回左侧")
		assert_true(goal_rect.end.x <= gear_rect.position.x, "帮助在齿轮左侧")

	# AC-006-10 / D-035：顶部不再显示目标图形行。
	assert_true(scene.get_node_or_null("GoalIcons") == null, "默认无 GoalIcons 目标图形行")
	assert_true(
		scene.get_node_or_null("HelpPanel/HelpScroll/HelpContent/HelpGoalIcons") == null,
		"帮助面板无目标图标组"
	)

	# 预置元件经初始 pan 偏移后避开顶栏（y<56）与工具栏（x<56）。
	var zoom: float = canvas.get_zoom()
	var pan: Vector2 = canvas.get_pan()
	assert_eq(pan, Vector2(48, 48), "全屏画布初始 pan 下移/右移预置内容")
	for component_id in canvas.get_component_ids():
		var view = canvas.get_component_view(component_id)
		assert_true(view != null, "元件视图存在：%s" % component_id)
		if view == null:
			continue
		var top_left: Vector2 = view.position * zoom + pan
		assert_true(top_left.x >= 56.0, "%s 不被左侧工具栏遮挡" % component_id)
		assert_true(top_left.y >= 56.0, "%s 不被顶栏遮挡" % component_id)

	# 底部操作悬浮：重置/下一关在左下，状态栏避开右侧详情栏。
	var reset := scene.get_node_or_null("ResetButton") as Button
	var next := scene.get_node_or_null("NextButton") as Button
	var status := scene.get_node_or_null("StatusLabel") as Label
	assert_true(reset != null and next != null and status != null, "底部操作挂载")
	if reset != null and next != null and status != null:
		var workbench := Vector2(960, 540)
		var reset_rect := _effective_rect(reset, workbench)
		var next_rect := _effective_rect(next, workbench)
		var status_rect := _effective_rect(status, workbench)
		assert_true(reset_rect.size.x >= 52.0 and reset_rect.size.y >= 52.0, "重置按钮 ≥52px 触控")
		assert_true(next_rect.size.x >= 52.0 and next_rect.size.y >= 52.0, "下一关按钮 ≥52px 触控")
		assert_eq(reset_rect.end.y, 528.0, "重置悬浮在底部（贴底 12px）")
		assert_eq(next_rect.end.y, 528.0, "下一关悬浮在底部")
		assert_true(status_rect.end.x <= 748.0, "状态栏不压右侧详情栏")
		assert_true(reset_rect.end.x <= next_rect.position.x, "重置与下一关不重叠")
	# 菜单/帮助浮层按钮同步放大到 52px（T-047 返工）。
	var help_close := scene.get_node_or_null("HelpPanel/HelpCloseButton") as Button
	assert_true(help_close != null, "帮助面板有关闭按钮")
	if help_close != null:
		var close_rect := _effective_rect(help_close, Vector2(320, 380))
		assert_true(close_rect.size.x >= 52.0 and close_rect.size.y >= 52.0, "帮助关闭按钮 ≥52×52")
	assert_true(scene.get_node_or_null("FitButton") == null, "画布右上角 Fit 箭头已移除")
	scene.free()
	done()


## T-037 / AC-006-8：所有浮层首触不穿透画布；菜单「适应内容」可用，F 快捷键保留。
func test_workbench_overlays_block_touch_and_menu_fit_works() -> void:
	var packed: PackedScene = load(LEVEL_PLAY_SCENE) as PackedScene
	assert_true(packed != null, "玩法场景可加载")
	if packed == null:
		done()
		return
	var scene: Node = packed.instantiate()
	scene.ensure_ready()
	assert_eq(scene.load_level_data(_load_json(AND_LEVEL_PATH)), "", "加载 L02")
	var canvas = scene.get_node_or_null("Canvas")
	assert_true(canvas != null, "挂载画布")
	if canvas == null:
		scene.free()
		done()
		return

	# 手指按下在浮层上的首次触摸不得交给画布。
	assert_false(canvas.should_handle_touch(_touch_event(Vector2(32, 120), true), Vector2(32, 120)), "左侧工具栏触摸不穿透")
	assert_false(canvas.should_handle_touch(_touch_event(Vector2(480, 20), true), Vector2(480, 20)), "顶栏触摸不穿透")
	assert_false(canvas.should_handle_touch(_touch_event(Vector2(100, 500), true), Vector2(100, 500)), "底部操作触摸不穿透")
	assert_true(canvas.should_handle_touch(_touch_event(Vector2(420, 300), true), Vector2(420, 300)), "空画画布触摸仍由画布处理")
	# L02 只显示与门图标：图标区屏蔽，空白工具栏不屏蔽（T-037 返工 P2）。
	assert_true(canvas.is_touch_blocked(Vector2(32, 110)), "可见工具图标区屏蔽触摸")
	assert_false(canvas.is_touch_blocked(Vector2(32, 200)), "过滤后空白工具栏不屏蔽触摸")

	# 帮助浮层打开：面板区域触摸不穿透。
	var goal_button := scene.get_node_or_null("GoalButton") as Button
	assert_true(goal_button != null, "帮助按钮挂载")
	if goal_button != null:
		goal_button.pressed.emit()
		assert_false(canvas.should_handle_touch(_touch_event(Vector2(200, 200), true), Vector2(200, 200)), "帮助面板触摸不穿透")
		goal_button.pressed.emit()

	# 齿轮菜单：菜单项含「适应内容」，触发后收起菜单并改变 pan。
	scene.open_settings_menu()
	var menu := scene.get_node_or_null("SettingsMenu") as Control
	assert_true(menu != null and menu.visible, "齿轮菜单打开")
	assert_false(canvas.should_handle_touch(_touch_event(Vector2(600, 100), true), Vector2(600, 100)), "菜单触摸不穿透")
	var fit_button := scene.get_node_or_null("SettingsMenu/MenuMargin/MenuList/MenuFitButton") as Button
	assert_true(fit_button != null, "菜单包含适应内容项")
	if fit_button != null:
		assert_eq(fit_button.text, "适应内容", "适应内容菜单项文案")
		assert_true(fit_button.custom_minimum_size.y >= 52.0, "适应内容项触控目标 ≥52px")
		canvas.set_pan(Vector2(9000, 9000))
		fit_button.pressed.emit()
		assert_true(canvas.get_pan() != Vector2(9000, 9000), "菜单项触发适应内容")
		assert_false(scene.is_settings_menu_visible(), "触发后收起菜单")
		canvas.set_pan(Vector2(9000, 9000))
		canvas._handle_key(_key_event(KEY_F))
		assert_true(canvas.get_pan() != Vector2(9000, 9000), "PC F 快捷键仍触发适应内容")

	# 详情栏打开：右侧详情区域触摸不穿透。
	var component_id: String = String(canvas.get_component_ids()[0])
	canvas.select_component(component_id)
	var inspector_rect: Rect2 = canvas.get_inspector_rect()
	var inspector_point: Vector2 = inspector_rect.get_center()
	assert_false(canvas.should_handle_touch(_touch_event(inspector_point, true), inspector_point), "详情栏触摸不穿透")
	scene.free()
	done()


func _touch_event(position: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = position
	event.pressed = pressed
	return event


func _key_event(keycode: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


## T-047 / AC-006-11：关卡页画布保持全屏铺到物理边缘，只有悬浮 UI 避让刘海/圆角；
## 右侧/底部 insets 同样只作用于 UI 与触摸拦截层，画布不整体内缩。
func test_level_play_full_bleed_canvas_and_safe_ui_insets() -> void:
	var packed: PackedScene = load(LEVEL_PLAY_SCENE) as PackedScene
	assert_true(packed != null, "玩法场景可加载")
	if packed == null:
		done()
		return
	var scene: Node = packed.instantiate()
	scene.ensure_ready()
	assert_eq(scene.load_level_data(_load_json(AND_LEVEL_PATH)), "", "加载 L02")
	var canvas = scene.get_node("Canvas")
	var palette = scene.get_node("Palette")
	var title := scene.get_node("Title") as Label
	var back := scene.get_node("BackButton") as Button
	var reset := scene.get_node("ResetButton") as Button
	var top_blocker := scene.get_node("TopBarBlocker") as Control
	var bottom_blocker := scene.get_node("BottomBarBlocker") as Control

	# 左侧刘海：画布仍从物理 x=0 开始，工具栏/标题贴进安全区。
	scene.apply_safe_insets({"left": 54.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
	assert_eq(Vector2(canvas.offset_left, canvas.offset_top), Vector2.ZERO, "画布不因刘海整体内缩（全屏）")
	assert_eq(canvas.anchor_right, 1.0, "画布仍铺满右边缘")
	assert_eq(palette.offset_left, 62.0, "工具栏左移避让刘海（8+54）")
	assert_eq(title.offset_left, 62.0, "标题避让刘海")
	assert_eq(back.offset_left, -64.0, "右侧无刘海时返回按钮不移动")
	assert_eq(top_blocker.offset_left, 54.0, "顶栏触摸层避让刘海左侧")
	assert_eq(top_blocker.offset_right, 0.0, "顶栏触摸层仍贴右")

	# 四边 insets：只增量偏移 UI/拦截层，不改变画布全屏。
	scene.apply_safe_insets({"left": 54.0, "top": 20.0, "right": 10.0, "bottom": 30.0})
	assert_eq(Vector2(canvas.offset_left, canvas.offset_right), Vector2.ZERO, "画布四边 offset 仍为 0")
	assert_eq(palette.offset_top, 108.0, "工具栏避让上刘海（88+20）")
	assert_eq(back.offset_left, -74.0, "返回避让右刘海（-64-10）")
	assert_eq(back.offset_top, 28.0, "返回避让上刘海（8+20）")
	assert_eq(reset.offset_top, -94.0, "重置避让下安全区（-64-30）")
	assert_eq(top_blocker.offset_bottom, 80.0, "顶栏触摸层高度随上 insets 增加")
	assert_eq(bottom_blocker.offset_top, -94.0, "底栏触摸层避让下安全区")
	assert_eq(bottom_blocker.offset_bottom, -30.0, "底栏触摸层贴安全区底")
	scene.free()
	done()


## T-047 返工 P1：工具栏外框必须用确定性布局覆盖全部可见图标，与触摸屏蔽同源；
## 过滤关只框当前可见项，无可见项不画框。
func test_palette_frame_rect_covers_visible_items() -> void:
	var packed: PackedScene = load(LEVEL_PLAY_SCENE) as PackedScene
	assert_true(packed != null, "玩法场景可加载")
	if packed == null:
		done()
		return
	var scene: Node = packed.instantiate()
	scene.ensure_ready()
	var palette = scene.get_node("Palette")
	assert_true(palette != null, "挂载工具栏")
	if palette == null:
		scene.free()
		done()
		return
	palette.ensure_entries()

	# L02 只允许与门：外框 52×52 + 4px 内边距。
	assert_eq(scene.load_level_data(_load_json(AND_LEVEL_PATH)), "", "加载 L02")
	assert_eq(
		palette.get_frame_rect_local(),
		Rect2(Vector2(-4, -4), Vector2(60, 60)),
		"L02 仅 1 个可见图标时外框为 60×60"
	)
	_assert_frame_encloses_visible_items(palette, "L02")

	# 自由创造：6 个图标，外框高 6×52+5×8+8=360。
	palette.show_all_types()
	assert_eq(
		palette.get_frame_rect_local(),
		Rect2(Vector2(-4, -4), Vector2(60, 360)),
		"自由创造 6 个可见图标时外框为 60×360"
	)
	_assert_frame_encloses_visible_items(palette, "自由创造")

	# L01 空栏：只有短提示，外框 52×56 + 4px 内边距。
	assert_eq(scene.load_level_data(_load_json(WIRE_LEVEL_PATH)), "", "加载 L01")
	assert_eq(
		palette.get_frame_rect_local(),
		Rect2(Vector2(-4, -4), Vector2(60, 64)),
		"L01 仅提示时外框为 60×64"
	)
	_assert_frame_encloses_visible_items(palette, "L01")

	# 无可见图标且无提示：不画框。
	var empty_palette = ComponentPaletteScript.new()
	empty_palette.ensure_entries()
	for component_type in empty_palette.get_entry_types():
		empty_palette.get_entry(component_type).set_enabled(false)
	assert_eq(empty_palette.get_frame_rect_local(), Rect2(), "无可见项时不画外框")
	empty_palette.free()
	scene.free()
	done()


func _assert_frame_encloses_visible_items(palette, label: String) -> void:
	var frame: Rect2 = palette.get_frame_rect_local()
	var rects: Array = palette.get_touch_block_rects_local()
	assert_true(not rects.is_empty(), "%s 有可见项" % label)
	for raw_rect in rects:
		var rect: Rect2 = raw_rect
		assert_true(frame.encloses(rect), "%s 外框覆盖可见项 %s" % [label, rect])


## T-037 返工 P2：锚点布局在 960×540 与 1200×540（expand/20:9 逻辑宽）都保持
## 系统按钮贴右、详情贴右、底部贴底、互不重叠；底部触摸拦截层同步。
## 说明：headless 测试在 SceneTree._init 中同步执行，拿不到可布局的主循环；
## 因此这里按锚点 + 父级尺寸换算（与入树布局同一套 anchor/offset），
## 真实窗口 960/1200 的入树效果另由 UAT 截图覆盖。
func test_workbench_anchors_hold_at_960_and_1200() -> void:
	var packed: PackedScene = load(LEVEL_PLAY_SCENE) as PackedScene
	assert_true(packed != null, "玩法场景可加载")
	if packed == null:
		done()
		return
	var scene: Node = packed.instantiate()
	scene.ensure_ready()
	assert_eq(scene.load_level_data(_load_json(AND_LEVEL_PATH)), "", "加载 L02")
	_assert_workbench_geometry(scene, Vector2(960, 540))
	_assert_workbench_geometry(scene, Vector2(1199, 540))
	_assert_workbench_geometry(scene, Vector2(1200, 540))
	scene.free()
	done()


## 锚点布局断言：模拟父级尺寸，按 anchor/offset 换算矩形后检查贴边与不重叠。
func _assert_workbench_geometry(scene: Node, view_size: Vector2) -> void:
	var canvas = scene.get_node_or_null("Canvas")
	assert_true(canvas != null, "挂载画布 (%s)" % view_size)
	if canvas == null:
		return
	# 让画布的“视口尺寸”与模拟父级一致，便于复用 get_inspector_rect / 触摸层布局。
	canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
	canvas.size = view_size
	scene.call("_refresh_canvas_touch_blocks")
	var back := scene.get_node("BackButton") as Button
	var goal := scene.get_node("GoalButton") as Button
	var gear := scene.get_node("GearButton") as Button
	var reset := scene.get_node("ResetButton") as Button
	var status := scene.get_node("StatusLabel") as Label
	var top_blocker := scene.get_node("TopBarBlocker") as Control
	var bottom_blocker := scene.get_node("BottomBarBlocker") as Control
	var back_rect: Rect2 = _effective_rect(back, view_size)
	var goal_rect: Rect2 = _effective_rect(goal, view_size)
	var gear_rect: Rect2 = _effective_rect(gear, view_size)
	assert_eq(back_rect.end, Vector2(view_size.x - 12.0, 60.0), "返回贴右 (%s)" % view_size)
	assert_eq(gear_rect.end.x, view_size.x - 72.0, "齿轮贴右")
	assert_eq(goal_rect.end.x, view_size.x - 132.0, "帮助贴右")
	assert_true(back_rect.size.x >= 52.0 and back_rect.size.y >= 52.0, "返回 ≥52px (%s)" % view_size)
	assert_true(goal_rect.end.x <= gear_rect.position.x, "帮助/齿轮不重叠 (%s)" % view_size)
	assert_true(gear_rect.end.x <= back_rect.position.x, "齿轮/返回不重叠 (%s)" % view_size)

	var inspector: Rect2 = canvas.get_inspector_rect()
	assert_eq(inspector.end.x, view_size.x - 12.0, "详情栏贴右 (%s)" % view_size)
	assert_eq(inspector.position.y, 60.0, "详情栏在顶栏下方")
	assert_false(inspector.intersects(back_rect), "详情栏不遮返回 (%s)" % view_size)
	assert_false(inspector.intersects(gear_rect), "详情栏不遮齿轮")
	assert_false(inspector.intersects(goal_rect), "详情栏不遮帮助")

	var reset_rect: Rect2 = _effective_rect(reset, view_size)
	var status_rect: Rect2 = _effective_rect(status, view_size)
	assert_eq(reset_rect.position.y, view_size.y - 64.0, "重置贴底 (%s)" % view_size)
	assert_eq(reset_rect.end.y, view_size.y - 12.0, "重置底部留白 12px")
	assert_true(reset_rect.size.x >= 52.0 and reset_rect.size.y >= 52.0, "重置 ≥52px (%s)" % view_size)
	assert_eq(status_rect.end.y, view_size.y - 12.0, "状态栏贴底")
	assert_true(status_rect.end.x <= inspector.position.x, "状态栏不压详情栏 (%s)" % view_size)
	assert_false(reset_rect.intersects(inspector), "重置不压详情栏 (%s)" % view_size)

	var top_rect: Rect2 = _effective_rect(top_blocker, view_size)
	var bottom_rect: Rect2 = _effective_rect(bottom_blocker, view_size)
	assert_eq(top_rect.size, Vector2(view_size.x, 60.0), "顶栏触摸层铺满宽度 (%s)" % view_size)
	assert_eq(bottom_rect.position, Vector2(0.0, view_size.y - 64.0), "底部触摸层贴底 (%s)" % view_size)
	assert_eq(bottom_rect.size, Vector2(view_size.x - 212.0, 64.0), "底部触摸层避开详情栏 (%s)" % view_size)


## 按锚点+offset 换算控件在父级尺寸下的矩形（脱离场景树断言用）。
static func _effective_rect(control: Control, parent_size: Vector2) -> Rect2:
	var left: float = control.anchor_left * parent_size.x + control.offset_left
	var top: float = control.anchor_top * parent_size.y + control.offset_top
	var right: float = control.anchor_right * parent_size.x + control.offset_right
	var bottom: float = control.anchor_bottom * parent_size.y + control.offset_bottom
	return Rect2(Vector2(left, top), Vector2(right - left, bottom - top))


## 按关卡类型搭出正确电路：L01 直连；其余接线到对应门后接灯。
func _build_correct_circuit(runner: Variant, gate_type: String) -> bool:
	if runner == null or runner.graph == null:
		return false
	if gate_type == "":
		return bool(runner.graph.connect_ports("A", "out", "Y", "in")["ok"])
	if runner.graph.add_component("G", gate_type, Vector2i(5, 2)) != "":
		return false
	var ok: bool = bool(runner.graph.connect_ports("A", "out", "G", "a")["ok"])
	if gate_type != "not_gate":
		ok = ok and bool(runner.graph.connect_ports("B", "out", "G", "b")["ok"])
	return ok and bool(runner.graph.connect_ports("G", "out", "Y", "in")["ok"])


func _load_real_level(level_id: String) -> Variant:
	var path: String = LevelRunnerScript.find_level_path(level_id)
	if path == "":
		return null
	var loaded: Array = LevelRunnerScript.load_level_file(path)
	if loaded[0] != "":
		return null
	return loaded[1]


# ---------------------------------------------------------------------------
# 测试辅助
# ---------------------------------------------------------------------------

func _make_level_from_file(path: String) -> Variant:
	var loaded: Array = LevelRunnerScript.load_level_file(path)
	if loaded[0] != "":
		return null
	return loaded[1]


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func _assert_rejected(data: Dictionary, expected_fragment: String, message: String) -> void:
	var level = LevelDefScript.new()
	var error: String = level.from_dict(data)
	assert_true(error.contains(expected_fragment), "%s（实际：%s）" % [message, error])


func _count_text(text: String, needle: String) -> int:
	if needle == "":
		return 0
	var count: int = 0
	var from: int = 0
	while true:
		var found: int = text.find(needle, from)
		if found < 0:
			break
		count += 1
		from = found + needle.length()
	return count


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
