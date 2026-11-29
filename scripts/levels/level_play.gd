extends Control

## 关卡玩法场景（T-007 / R-003 / AC-003-1/2/4/5/6）。
## 单一事实来源：03-design §3「关卡定义」与 §5「编辑器交互规格」。
## - 挂载现有 EditorCanvas（与自由创造共用绘制/连线/撤销）；左侧元件栏由 Canvas 过滤。
## - 显示关卡标题、提示与目标真值表；「检查」调用 LevelRunner/TruthTableChecker；
##   「重置」回到关卡初始图且不改变通关记录。
## - 关卡内容来自 resources/levels/*.json（正式 5 关由 T-008 编写）；本场景不硬编码关卡文案。
## - 关卡选择页通过 AppState.pending_level_id 把目标关卡传入，加载后清空。

const LevelDefScript = preload("res://scripts/levels/level_def.gd")
const LevelRunnerScript = preload("res://scripts/levels/level_runner.gd")
const TruthTableCheckerScript = preload("res://scripts/levels/truth_table_checker.gd")

var runner = LevelRunnerScript.new()

var _ready_done: bool = false
var _canvas: Node = null
var _palette: Node = null
var _title_label: Label = null
var _hint_label: Label = null
var _goal_label: Label = null
var _status_label: Label = null
var _check_button: Button = null
var _reset_button: Button = null
var _back_button: Button = null


func _ready() -> void:
	ensure_ready()
	_load_pending_level()


## 幂等初始化；测试可在脱离场景树时直接调用（与 canvas/palette 同一模式）。
func ensure_ready() -> void:
	if _ready_done:
		return
	_ready_done = true
	_canvas = get_node_or_null("Canvas")
	_palette = get_node_or_null("Palette")
	_title_label = get_node_or_null("Title") as Label
	_hint_label = get_node_or_null("Hint") as Label
	_goal_label = get_node_or_null("GoalLabel") as Label
	_status_label = get_node_or_null("StatusLabel") as Label
	_check_button = get_node_or_null("CheckButton") as Button
	_reset_button = get_node_or_null("ResetButton") as Button
	_back_button = get_node_or_null("BackButton") as Button

	if _canvas != null and _palette != null:
		_canvas.bind_palette(_palette)
	if _check_button != null:
		_check_button.pressed.connect(_on_check_pressed)
	if _reset_button != null:
		_reset_button.pressed.connect(_on_reset_pressed)
	if _back_button != null:
		_back_button.pressed.connect(_on_back_pressed)
	_set_controls_enabled(false)


# ---------------------------------------------------------------------------
# 加载关卡
# ---------------------------------------------------------------------------

## 直接用已解析的 JSON 数据加载；返回 "" 或失败原因。
func load_level_data(data: Variant) -> String:
	ensure_ready()
	var level = LevelDefScript.new()
	var error: String = level.from_dict(data)
	if error != "":
		_set_status("关卡数据无效：%s" % error)
		_set_controls_enabled(false)
		return error
	return _start_level(level)


## 从 JSON 文件加载；返回 "" 或失败原因。
func load_level_file(path: String) -> String:
	ensure_ready()
	var loaded: Array = LevelRunnerScript.load_level_file(path)
	if loaded[0] != "":
		_set_status("关卡加载失败：%s" % loaded[0])
		_set_controls_enabled(false)
		return loaded[0]
	return _start_level(loaded[1])


func _start_level(level) -> String:
	var error: String = runner.setup(level, _get_progress())
	if error != "":
		_set_status(error)
		_set_controls_enabled(false)
		return error

	if _title_label != null:
		_title_label.text = "%d. %s" % [level.order, level.title]
	if _hint_label != null:
		_hint_label.text = level.hint
	if _goal_label != null:
		_goal_label.text = _format_truth_table(level)

	if _canvas != null:
		var load_error: String = _canvas.load_graph(runner.graph.to_dict())
		if load_error != "":
			_set_status("预置元件载入失败：%s" % load_error)
			_set_controls_enabled(false)
			return load_error
		_canvas.set_level_rules(runner.get_locked_component_ids(), level.allowed_components)
		# 判定以玩家正在编辑的画布图为唯一真相（load_graph 会复制一份）。
		runner.graph = _canvas.get_graph()

	_set_status("搭好电路后点「检查」")
	_set_controls_enabled(true)
	return ""


func _load_pending_level() -> void:
	var app = _get_app_state()
	var level_id: String = ""
	if app != null:
		level_id = String(app.pending_level_id)

	var path: String = ""
	if level_id != "":
		path = LevelRunnerScript.find_level_path(level_id)
		if path == "":
			_set_status("关卡数据未找到：%s（正式关卡由 T-008 提供）" % level_id)
			_set_controls_enabled(false)
			return
	else:
		path = LevelRunnerScript.first_level_path()
		if path == "":
			_set_status("关卡内容尚未提供（正式 5 关由 T-008 编写）")
			_set_controls_enabled(false)
			return

	if load_level_file(path) == "" and app != null:
		app.clear_pending_level()


# ---------------------------------------------------------------------------
# 按钮回调
# ---------------------------------------------------------------------------

func _on_check_pressed() -> void:
	if runner.level == null:
		_set_status("关卡未加载")
		return
	var result: Dictionary = runner.check()
	if not bool(result.get("ok", false)):
		var failures: Array = result.get("failures", [])
		if failures.is_empty():
			_set_status("判定失败：%s" % String(result.get("error", "未知原因")))
			return
		var text: String = "未通过：%s" % TruthTableCheckerScript.format_failure(failures[0])
		if failures.size() > 1:
			text += "（共 %d 处不符）" % failures.size()
		_set_status(text)
		return

	var message: String = "通关！"
	var save_error: String = String(result.get("save_error", ""))
	if save_error != "":
		message += "（进度保存失败：%s）" % save_error
	elif runner.progress == null:
		message += "（未接入进度存档）"
	else:
		message += "已记录通关进度"
	_set_status(message)


func _on_reset_pressed() -> void:
	var error: String = runner.reset()
	if error != "":
		_set_status(error)
		return
	if _canvas != null:
		_canvas.load_graph(runner.graph.to_dict())
		runner.graph = _canvas.get_graph()
	_set_status("已重置为关卡初始状态（通关记录保留）")


func _on_back_pressed() -> void:
	var app = _get_app_state()
	if app != null:
		app.clear_pending_level()
	var router = _get_router()
	if router != null and router.go_back():
		return
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/ui/level_select.tscn")


# ---------------------------------------------------------------------------
# 展示与辅助
# ---------------------------------------------------------------------------

func _format_truth_table(level) -> String:
	var input_defs: Array = level.get_goal_inputs()
	var output_defs: Array = level.get_goal_outputs()
	var input_keys: Array[String] = []
	var output_keys: Array[String] = []
	for input_def in input_defs:
		input_keys.append(String(input_def["key"]))
	for output_def in output_defs:
		output_keys.append(String(output_def["key"]))

	var lines: Array[String] = []
	lines.append("目标真值表")
	lines.append("%s  →  %s" % [", ".join(input_keys), ", ".join(output_keys)])
	for raw_row in level.get_truth_table():
		var row: Dictionary = raw_row
		var input_cells: Array[String] = []
		var output_cells: Array[String] = []
		for key in input_keys:
			input_cells.append("%s=%s" % [key, _bit_text(bool(row.get(key, false)))])
		for key in output_keys:
			output_cells.append("%s=%s" % [key, _bit_text(bool(row.get(key, false)))])
		lines.append("%s  ⇒  %s" % [" ".join(input_cells), " ".join(output_cells)])
	return "\n".join(lines)


func _get_progress() -> Variant:
	var app = _get_app_state()
	if app == null:
		return null
	if app.has_method("ensure_progress"):
		app.ensure_progress()
	return app.progress


## autoload 只能从活动场景树访问；测试中脱离场景树时返回 null（不报错）。
func _get_app_state() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/AppState")


func _get_router() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/Router")


func _set_status(text: String) -> void:
	if _status_label != null:
		_status_label.text = text


func _set_controls_enabled(enabled: bool) -> void:
	if _check_button != null:
		_check_button.disabled = not enabled
	if _reset_button != null:
		_reset_button.disabled = not enabled


static func _bit_text(value: bool) -> String:
	return "1" if value else "0"
