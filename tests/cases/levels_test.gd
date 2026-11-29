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

const WIRE_LEVEL_PATH: String = "res://tests/fixtures/levels/wire_level.json"
const AND_LEVEL_PATH: String = "res://tests/fixtures/levels/and_level.json"
const LEVEL_PLAY_SCENE: String = "res://scenes/levels/level_play.tscn"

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
	assert_true(title != null and title.text.contains("点亮灯泡"), "显示关卡标题")
	var hint := scene.get_node_or_null("Hint") as Label
	assert_true(hint != null and hint.text.contains("开关"), "显示关卡提示")
	var goal := scene.get_node_or_null("GoalLabel") as Label
	assert_true(goal != null and goal.text.contains("目标真值表"), "显示目标真值表")
	if goal != null:
		assert_true(goal.text.contains("S=1"), "真值表展示输入组合")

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

	# 接线后从场景按钮路径检查；用临时进度避免污染真实存档。
	scene.runner.progress = ProgressScript.new(_make_temp_dir("levels_scene").path_join("progress.json"))
	assert_true(bool(canvas.connect_ports("S", "out", "L", "in")["ok"]), "场景内可连线")
	scene.call("_on_check_pressed")
	var status := scene.get_node_or_null("StatusLabel") as Label
	assert_true(status != null and status.text.contains("通关"), "场景检查显示通关")
	assert_true(scene.runner.progress.is_completed("L01"), "场景检查写入进度")

	scene.call("_on_reset_pressed")
	assert_eq(canvas.get_graph().get_wire_count(), 0, "场景重置清空玩家连线")
	assert_true(status.text.contains("重置"), "场景重置有提示")
	assert_true(scene.runner.progress.is_completed("L01"), "场景重置不丢通关记录")

	scene.free()
	_cleanup_temp_dirs()
	done()


# ---------------------------------------------------------------------------
# T-008 正式 5 关内容（AC-003-2、AC-003-3）
# ---------------------------------------------------------------------------

func test_real_teaching_levels_load_and_match_catalog() -> void:
	var paths: Array = LevelRunnerScript.level_file_paths()
	assert_eq(paths.size(), 5, "resources/levels 恰好 5 份教学关")
	assert_eq(LevelCatalogScript.count(), 5, "关卡目录固定 5 关")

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
