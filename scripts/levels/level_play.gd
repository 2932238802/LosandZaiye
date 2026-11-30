extends Control

## 关卡玩法场景（T-007 / R-003；T-031 去 PPT 化 / AC-003-7/8）。
## 单一事实来源：03-design §3「关卡定义」与 §5「编辑器交互规格」。
## - 挂载现有 EditorCanvas（与自由创造共用绘制/连线/撤销）；左侧元件栏由 Canvas 过滤。
## - 默认态只显示短标题与一句目标短语；完整提示与真值表收进「?」帮助面板。
## - 图变化后自动跑 TruthTableChecker：满足即写入通关、显示一次成功反馈与「下一关」；
##   未满足时不持续报错、不阻塞编辑；自由创造不判定。
## - 「重置」回到关卡初始图且不改变通关记录。
## - 关卡内容来自 resources/levels/*.json（正式 5 关由 T-008 编写）；本场景不硬编码关卡文案。
## - 关卡选择页通过 AppState.pending_level_id 把目标关卡传入，加载后清空。
## - 自由创造（T-024）：AppState.pending_free_play 为 true 时进入沙盒模式，预放半成品
##   种子电路、显示首个可选目标，不判定失败；「清空」一键清空画布。

const LevelDefScript = preload("res://scripts/levels/level_def.gd")
const LevelRunnerScript = preload("res://scripts/levels/level_runner.gd")
const TruthTableCheckerScript = preload("res://scripts/levels/truth_table_checker.gd")
const LevelCatalogScript = preload("res://scripts/ui/level_catalog.gd")
const ComponentViewScript = preload("res://scripts/editor/component_view.gd")

## 自由创造自动存档固定 id（T-022）：种子/清空会换 graph.id，用固定文件名保证可恢复。
const FREEPLAY_AUTOSAVE_ID: String = "freeplay"
## 「下一关」重载玩法场景（Router 不可用时兜底）。
const LEVEL_PLAY_SCENE_PATH: String = "res://scenes/levels/level_play.tscn"
## 默认态短标题 / 目标短语的长度上限（AC-003-7）。
const SHORT_TITLE_MAX_CHARS: int = 8
const GOAL_PHRASE_MAX_CHARS: int = 16
const SUCCESS_MESSAGE: String = "灯亮了！"
## 目标图标复用 ComponentView（64px）缩放到 32px，保持黑白灰 + 类型色带。
const GOAL_ICON_SCALE: Vector2 = Vector2(0.5, 0.5)
const GOAL_ICON_SIZE: float = 32.0
const GOAL_ICON_GAP: float = 4.0
const GOAL_ARROW_WIDTH: float = 20.0
## T-023：拒绝提示在状态栏停留时长（毫秒），到点自动清除，不打断成功态。
const STATUS_CLEAR_MS: int = 3000
## T-037 / AC-006-8 / D-030：全屏工作台浮层几何。
## 顶栏/底部条高度与详情栏预留宽度（详情栏 200 + 右侧 12）；用于触摸屏蔽与初始内容偏移。
const TOP_BAR_HEIGHT: float = 56.0
const BOTTOM_BAR_HEIGHT: float = 56.0
const INSPECTOR_RESERVE: float = 212.0
## 全屏画布下把预置内容整体偏移，避开左上工具栏与顶栏（不缩小画布）。
const WORKBENCH_CONTENT_OFFSET: Vector2 = Vector2(48, 48)
## 目标图标区顶部 y=8、高 44，避免盖住下移到 y≈80 的预置元件。
const GOAL_ICON_TOP: float = 8.0
const GOAL_ICON_ROW_HEIGHT: float = 44.0
## 帮助面板内部宽度（面板 320 宽，左右各 8px 内边距，再留滚动条）。
const HELP_CONTENT_MAX_WIDTH: float = 288.0

var runner = LevelRunnerScript.new()

var _ready_done: bool = false
var _free_play_mode: bool = false
## 本次进入玩法的起始来源（T-022）："level" / "autosave" / ""（未决定或失败）。
var _start_source: String = ""
var _canvas: Node = null
var _palette: Node = null
var _title_label: Label = null
var _goal_icons: Node2D = null
var _goal_phrase_label: Label = null
var _goal_tooltip: Control = null
var _hint_label: Label = null
var _goal_label: Label = null
var _help_goal_icons: Control = null
var _help_panel: Control = null
var _help_close_button: Button = null
var _goal_button: Button = null
var _status_label: Label = null
var _success_icon: Node2D = null
var _check_button: Button = null
var _next_button: Button = null
var _reset_button: Button = null
var _back_button: Button = null
## 右上角设置菜单（T-035 / AC-006-7）：齿轮按钮 + 「返回主页/设置/关闭」。
var _gear_button: Button = null
var _settings_menu: Control = null
var _menu_home_button: Button = null
var _menu_settings_button: Button = null
var _menu_fit_button: Button = null
var _menu_close_button: Button = null
## 顶栏/底部悬浮条的透明触摸拦截层（T-037 / AC-006-8）。
var _top_bar_blocker: Control = null
var _bottom_bar_blocker: Control = null
## 当前目标图标行宽度（用于随窗口宽度居中，T-037）。
var _goal_row_width: float = 0.0
## 关卡内设置弹层（T-035 返工 P2-3）：不切场景，关闭后保留画布/关卡状态。
var _settings_overlay: Control = null
var _settings_volume_slider: HSlider = null
var _settings_volume_label: Label = null
var _settings_status_label: Label = null
var _settings_close_button: Button = null
## load_graph/reset 期间置位，避免初始载入瞬间误触发自动判定。
var _suppress_auto_check: bool = false
## 同一关卡会话只反馈一次成功（AC-003-8）。
var _success_achieved: bool = false
var _success_feedback_count: int = 0
## T-023：状态栏短提示（放置被拒绝）的自动清除截止时间。
var _transient_message: String = ""
var _transient_until_ms: int = 0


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
	_goal_icons = get_node_or_null("GoalIcons") as Node2D
	_goal_phrase_label = get_node_or_null("GoalPhrase") as Label
	_goal_tooltip = get_node_or_null("GoalTooltip") as Control
	_hint_label = get_node_or_null("HelpPanel/HelpScroll/HelpContent/Hint") as Label
	_goal_label = get_node_or_null("HelpPanel/HelpScroll/HelpContent/GoalLabel") as Label
	_help_goal_icons = get_node_or_null("HelpPanel/HelpScroll/HelpContent/HelpGoalIcons") as Control
	_help_panel = get_node_or_null("HelpPanel") as Control
	_help_close_button = get_node_or_null("HelpPanel/HelpCloseButton") as Button
	_goal_button = get_node_or_null("GoalButton") as Button
	_status_label = get_node_or_null("StatusLabel") as Label
	_success_icon = get_node_or_null("SuccessIcon") as Node2D
	_check_button = get_node_or_null("CheckButton") as Button
	_next_button = get_node_or_null("NextButton") as Button
	_reset_button = get_node_or_null("ResetButton") as Button
	_back_button = get_node_or_null("BackButton") as Button
	_gear_button = get_node_or_null("GearButton") as Button
	_settings_menu = get_node_or_null("SettingsMenu") as Control
	_menu_home_button = get_node_or_null("SettingsMenu/MenuMargin/MenuList/MenuHomeButton") as Button
	_menu_settings_button = get_node_or_null("SettingsMenu/MenuMargin/MenuList/MenuSettingsButton") as Button
	_menu_fit_button = get_node_or_null("SettingsMenu/MenuMargin/MenuList/MenuFitButton") as Button
	_menu_close_button = get_node_or_null("SettingsMenu/MenuMargin/MenuList/MenuCloseButton") as Button
	_top_bar_blocker = get_node_or_null("TopBarBlocker") as Control
	_bottom_bar_blocker = get_node_or_null("BottomBarBlocker") as Control
	_settings_overlay = get_node_or_null("SettingsOverlay") as Control
	_settings_volume_slider = get_node_or_null("SettingsOverlay/OverlayMargin/OverlayList/VolumeSlider") as HSlider
	_settings_volume_label = get_node_or_null("SettingsOverlay/OverlayMargin/OverlayList/VolumeLabel") as Label
	_settings_status_label = get_node_or_null("SettingsOverlay/OverlayMargin/OverlayList/OverlayStatus") as Label
	_settings_close_button = get_node_or_null("SettingsOverlay/OverlayMargin/OverlayList/OverlayCloseButton") as Button

	if _canvas != null and _palette != null:
		_canvas.bind_palette(_palette)
	# T-023 / AC-002-13：画布拒绝放置时，把原因显示到玩法 UI 状态栏。
	if _canvas != null and _canvas.has_signal("placement_rejected"):
		var reject_callable := Callable(self, "_on_placement_rejected")
		if not _canvas.is_connected("placement_rejected", reject_callable):
			_canvas.connect("placement_rejected", reject_callable)
	# AC-003-8：图变化即自动判定；检查按钮退出默认流程（保留节点但隐藏）。
	if _canvas != null and _canvas.has_signal("graph_changed"):
		_canvas.graph_changed.connect(_on_canvas_graph_changed)
	if _reset_button != null:
		_reset_button.pressed.connect(_on_reset_pressed)
	if _back_button != null:
		_back_button.pressed.connect(_on_back_pressed)
	if _goal_button != null:
		_goal_button.pressed.connect(_on_goal_pressed)
	if _help_close_button != null:
		_help_close_button.pressed.connect(_on_help_close_pressed)
	if _next_button != null:
		_next_button.pressed.connect(_on_next_pressed)
	if _check_button != null:
		_check_button.visible = false
	# AC-006-7：右上角齿轮菜单，默认收起。
	if _gear_button != null:
		_gear_button.pressed.connect(_on_gear_pressed)
	if _menu_home_button != null:
		_menu_home_button.pressed.connect(_on_menu_home_pressed)
	if _menu_settings_button != null:
		_menu_settings_button.pressed.connect(_on_menu_settings_pressed)
	if _menu_fit_button != null:
		_menu_fit_button.pressed.connect(_on_menu_fit_pressed)
	if _menu_close_button != null:
		_menu_close_button.pressed.connect(_on_menu_close_pressed)
	if _settings_close_button != null:
		_settings_close_button.pressed.connect(_on_settings_overlay_close_pressed)
	if _settings_volume_slider != null:
		_settings_volume_slider.value_changed.connect(_on_settings_volume_changed)
	_set_settings_menu_visible(false)
	_set_settings_overlay_visible(false)
	if not resized.is_connected(_refresh_canvas_touch_blocks):
		resized.connect(_refresh_canvas_touch_blocks)
	_refresh_canvas_touch_blocks()
	# AC-003-7：长提示/真值表默认隐藏，经顶栏「?」按钮按需查阅。
	_set_help_visible(false)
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
	_free_play_mode = false
	_set_autosave_id("")
	_start_source = "level"
	_success_achieved = false
	_success_feedback_count = 0
	if _check_button != null:
		_check_button.visible = false
	if _next_button != null:
		_next_button.visible = false
	if _reset_button != null:
		_reset_button.text = "↺"
		_reset_button.tooltip_text = "重置关卡"
	var error: String = runner.setup(level, _get_progress())
	if error != "":
		_set_status(error)
		_set_controls_enabled(false)
		return error

	# AC-003-7：默认只显示冒号前短标题 + 目标图形；短语仅作悬停提示。
	if _title_label != null:
		_title_label.text = short_title(String(level.title))
	_apply_goal_text(goal_phrase(level))
	if _hint_label != null:
		_hint_label.text = display_hint(String(level.hint))
	if _goal_label != null:
		_goal_label.text = _format_truth_table(level)
	_populate_level_goal_icons(level)
	_set_success_icon_visible(false)
	_set_help_visible(false)

	if _canvas != null:
		var load_error: String = _load_canvas_graph(runner.graph.to_dict())
		if load_error != "":
			_set_status("预置元件载入失败：%s" % load_error)
			_set_controls_enabled(false)
			return load_error
		_canvas.set_level_rules(runner.get_locked_component_ids(), level.allowed_components)
		# 判定以玩家正在编辑的画布图为唯一真相（load_graph 会复制一份）。
		runner.graph = _canvas.get_graph()
		# T-037：全屏画布下把预置内容下移/右移，避开顶栏与左侧工具栏。
		_apply_workbench_pan()

	# T-023 / AC-002-13：元件栏只显示本关允许的元件；空白名单（L01）隐藏全部并给短提示。
	_apply_palette_filter(level.allowed_components)

	# 默认态不显示常驻操作说明（AC-003-7）。
	_set_status("")
	_set_controls_enabled(true)
	return ""


## 载入整图时抑制自动判定，避免初始载入/重置瞬间误触发成功或报错。
func _load_canvas_graph(snapshot: Dictionary) -> String:
	if _canvas == null:
		return "画布未挂载"
	_suppress_auto_check = true
	var error: String = _canvas.load_graph(snapshot)
	_suppress_auto_check = false
	return error


## 启动来源决策（T-022，可测）：显式待加载关卡且文件存在 → level（关卡初始状态优先）；
## 显式关卡但文件缺失 → error；未指定关卡（自由模式/直接进入）→ autosave。
static func resolve_start_source(pending_level_id: String, level_path: String) -> String:
	if pending_level_id != "":
		return "level" if level_path != "" else "error"
	return "autosave"


func _load_pending_level() -> void:
	var app = _get_app_state()
	if app != null and bool(app.pending_free_play):
		# 自由创造：优先恢复上次自动存档；无存档时由 load_free_play 放种子电路。
		_set_autosave_id(FREEPLAY_AUTOSAVE_ID)
		if not _try_restore_autosave():
			load_free_play(_get_progress())
		app.clear_pending_level()
		return
	var level_id: String = ""
	if app != null:
		level_id = String(app.pending_level_id)

	var path: String = ""
	if level_id != "":
		path = LevelRunnerScript.find_level_path(level_id)
	if resolve_start_source(level_id, path) == "error":
		_set_status("关卡数据未找到：%s（正式关卡由 T-008 提供）" % level_id)
		_set_controls_enabled(false)
		return
	if level_id != "":
		# 有关卡待加载：关卡初始状态优先，不恢复自动存档（T-022 优先级）。
		_start_source = "level"
		if load_level_file(path) == "" and app != null:
			app.clear_pending_level()
		return

	# 无显式待加载关卡：进入自由模式，优先恢复自动存档；没有则回退首关。
	_set_autosave_id(FREEPLAY_AUTOSAVE_ID)
	if _try_restore_autosave():
		return
	_start_source = "level"
	path = LevelRunnerScript.first_level_path()
	if path == "":
		_set_status("关卡内容尚未提供（正式 5 关由 T-008 编写）")
		_set_controls_enabled(false)
		return
	if load_level_file(path) == "" and app != null:
		app.clear_pending_level()


func _set_autosave_id(save_id: String) -> void:
	if _canvas != null and _canvas.has_method("set_autosave_id"):
		_canvas.set_autosave_id(save_id)


## T-023：把关卡白名单应用到元件栏。
func _apply_palette_filter(allowed_types: Array) -> void:
	if _palette != null and _palette.has_method("set_allowed_types"):
		_palette.set_allowed_types(allowed_types)
	_refresh_canvas_touch_blocks()


## T-023：自由创造撤销白名单与画布规则，恢复全部元件。
func _reset_palette_filter() -> void:
	if _palette != null and _palette.has_method("show_all_types"):
		_palette.show_all_types()
	if _canvas != null and _canvas.has_method("clear_level_rules"):
		_canvas.clear_level_rules()
	_refresh_canvas_touch_blocks()


## 从自动存档进入自由创造；成功返回 true 并切换自由模式 UI。
func _try_restore_autosave() -> bool:
	ensure_ready()
	if _canvas == null or not _canvas.has_method("restore_autosave"):
		return false
	var progress_ref: Variant = _get_progress()
	if progress_ref != null:
		var completed: Array = progress_ref.get_completed_levels()
		if not LevelCatalogScript.is_free_play_unlocked(completed):
			return false
	if not _canvas.restore_autosave():
		return false
	_start_source = "autosave"
	_apply_free_play_chrome()
	_apply_workbench_pan()
	runner.level = null
	runner.graph = _canvas.get_graph()
	_set_controls_enabled(true)
	_set_status("已恢复上次的自由创造进度")
	return true


## 自由模式文案/按钮（自动恢复与种子电路共用）。
func _apply_free_play_chrome() -> void:
	_free_play_mode = true
	_success_achieved = false
	# T-023：自由创造恢复全部六种元件。
	_reset_palette_filter()
	if _title_label != null:
		_title_label.text = "自由创造"
	_apply_goal_text("两个都开才亮")
	if _hint_label != null:
		_hint_label.text = "自由创造：随便搭，不会失败；连错了改掉就好。"
	if _goal_label != null:
		_goal_label.text = "可选目标\n两个开关都开灯才亮\n（不计失败）"
	_populate_free_goal_icons()
	_set_success_icon_visible(false)
	_set_help_visible(false)
	if _check_button != null:
		_check_button.visible = false
	if _next_button != null:
		_next_button.visible = false
	if _reset_button != null:
		_reset_button.text = "清空"
		_reset_button.tooltip_text = "清空画布"


## 本次进入玩法的起始来源（测试/诊断）：level / autosave。
func get_start_source() -> String:
	return _start_source


# ---------------------------------------------------------------------------
# 自由创造（T-024 / 03-design §9.4）
# ---------------------------------------------------------------------------

## 进入自由创造：预放半成品电路，显示首个可选目标，不判定失败。
## progress_ref 用于解锁校验与一次性毕业反馈；脱离场景树测试可直接传入 Progress。
## 返回 "" 或失败/未解锁原因。
func load_free_play(progress_ref: Variant = null) -> String:
	ensure_ready()
	_free_play_mode = true
	_success_achieved = false
	_success_feedback_count = 0
	_set_autosave_id(FREEPLAY_AUTOSAVE_ID)
	# T-023：自由创造恢复全部六种元件。
	_reset_palette_filter()
	runner.level = null
	runner.graph = null

	if _title_label != null:
		_title_label.text = "自由创造"
	_apply_goal_text("两个都开才亮")
	if _hint_label != null:
		_hint_label.text = "自由创造：随便搭，不会失败；连错了改掉就好。"
	if _goal_label != null:
		_goal_label.text = "可选目标\n两个开关都开灯才亮\n（不计失败）"
	_populate_free_goal_icons()
	_set_success_icon_visible(false)
	_set_help_visible(false)
	if _check_button != null:
		_check_button.visible = false
	if _next_button != null:
		_next_button.visible = false
	if _reset_button != null:
		_reset_button.text = "清空"
		_reset_button.tooltip_text = "清空画布"

	if progress_ref != null:
		var completed: Array = progress_ref.get_completed_levels()
		if not LevelCatalogScript.is_free_play_unlocked(completed):
			_set_status("自由创造尚未解锁：先通关 5 关教学")
			_set_controls_enabled(false)
			return "自由创造尚未解锁"

	if _canvas != null:
		var seed: Variant = LevelRunnerScript.make_sandbox_seed_graph()
		var load_error: String = _load_canvas_graph(seed.to_dict())
		if load_error != "":
			_set_status("种子电路载入失败：%s" % load_error)
			_set_controls_enabled(false)
			return load_error
		_apply_workbench_pan()

	_set_controls_enabled(true)
	# 自由模式不判定，隐藏「检查」；「重置」改为「清空」。
	if _check_button != null:
		_check_button.visible = false
	if _reset_button != null:
		_reset_button.text = "清空"

	var message: String = "自由创造：A、B 都打开时灯才亮——把 B 接到「与」门看看。"
	if progress_ref != null and progress_ref.mark_graduation_seen():
		message = "装机完成！自由创造已解锁。把 B 接到「与」门试试。"
		_save_progress_if_possible()
	_set_status(message)
	return ""


func _save_progress_if_possible() -> void:
	var app = _get_app_state()
	if app != null and app.has_method("save_progress"):
		app.save_progress()


# ---------------------------------------------------------------------------
# 按钮回调
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# 自动判定（AC-003-8）
# ---------------------------------------------------------------------------

## 画布图变化后自动判定；未满足时静默，不持续报错、不阻塞编辑。
func _on_canvas_graph_changed() -> void:
	if _suppress_auto_check or _free_play_mode or _success_achieved:
		return
	if runner.level == null or _canvas == null:
		return
	# 画布图是唯一真相；TruthTableChecker 在副本上判定，不改变玩家开关状态。
	runner.graph = _canvas.get_graph()
	var result: Dictionary = runner.check()
	if bool(result.get("ok", false)):
		_on_level_success(result)


## 成功只反馈一次（同一关卡会话）；写进度由 runner.check() 完成。
func _on_level_success(result: Dictionary) -> void:
	if _success_achieved:
		return
	_success_achieved = true
	_success_feedback_count += 1
	var message: String = SUCCESS_MESSAGE
	if String(result.get("save_error", "")) != "":
		message += "（进度未保存）"
	_set_status(message)
	_set_success_icon_visible(true)
	_update_next_button()
	if _next_button != null:
		_next_button.visible = true


func _update_next_button() -> void:
	if _next_button == null:
		return
	var level_id: String = "" if runner.level == null else String(runner.level.id)
	if next_level_id(level_id) != "":
		_next_button.text = "▶"
		_next_button.tooltip_text = "进入下一关"
	else:
		_next_button.text = "◀"
		_next_button.tooltip_text = "返回关卡选择"


## 按关卡目录取下一关；最后一关/可选关/未知关卡返回 ""。
static func next_level_id(level_id: String) -> String:
	var index: int = LevelCatalogScript.LEVEL_IDS.find(level_id)
	if index < 0 or index + 1 >= LevelCatalogScript.LEVEL_IDS.size():
		return ""
	return LevelCatalogScript.LEVEL_IDS[index + 1]


func _on_next_pressed() -> void:
	var level_id: String = "" if runner.level == null else String(runner.level.id)
	var next_id: String = next_level_id(level_id)
	if next_id == "":
		_on_back_pressed()
		return
	var app = _get_app_state()
	if app != null:
		app.request_level(next_id)
	var router = _get_router()
	if router != null and router.open("play"):
		return
	if is_inside_tree():
		get_tree().change_scene_to_file(LEVEL_PLAY_SCENE_PATH)


# ---------------------------------------------------------------------------
# 重置 / 返回 / 帮助
# ---------------------------------------------------------------------------

func _on_reset_pressed() -> void:
	if _free_play_mode:
		if _canvas != null:
			var empty: Variant = LevelRunnerScript.make_empty_sandbox_graph()
			var load_error: String = _load_canvas_graph(empty.to_dict())
			if load_error != "":
				_set_status("清空失败：%s" % load_error)
				return
		_set_status("已清空，随意搭建（不会失败）")
		return
	var error: String = runner.reset()
	if error != "":
		_set_status(error)
		return
	if _canvas != null:
		_load_canvas_graph(runner.graph.to_dict())
		runner.graph = _canvas.get_graph()
	# 返工 1：重置回到可再次挑战的状态；进度保留，但成功 UI/锁复位。
	_success_achieved = false
	_set_success_icon_visible(false)
	if _next_button != null:
		_next_button.visible = false
	_set_status("")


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
# 右上角设置菜单（T-035 / AC-006-7）
# ---------------------------------------------------------------------------

## 齿轮按钮：打开/收起菜单；菜单内「关闭」与 Esc 同样收起。
func _on_gear_pressed() -> void:
	_set_settings_menu_visible(not is_settings_menu_visible())


func open_settings_menu() -> void:
	_set_settings_menu_visible(true)


func close_settings_menu() -> void:
	_set_settings_menu_visible(false)


func is_settings_menu_visible() -> bool:
	return _settings_menu != null and _settings_menu.visible


func _set_settings_menu_visible(shown: bool) -> void:
	if _settings_menu != null:
		_settings_menu.visible = shown
	if shown:
		_set_settings_overlay_visible(false)
	_refresh_canvas_touch_blocks()


# ---------------------------------------------------------------------------
# 关卡内设置弹层（T-035 返工 P2-3：不切场景，保留画布/关卡会话）
# ---------------------------------------------------------------------------

func open_settings_overlay() -> void:
	_set_settings_menu_visible(false)
	_set_settings_overlay_visible(true)


func close_settings_overlay() -> void:
	_set_settings_overlay_visible(false)


func is_settings_overlay_visible() -> bool:
	return _settings_overlay != null and _settings_overlay.visible


func _set_settings_overlay_visible(shown: bool) -> void:
	if _settings_overlay != null:
		_settings_overlay.visible = shown
	if shown:
		_sync_settings_volume()
	_refresh_canvas_touch_blocks()


func _sync_settings_volume() -> void:
	var volume: float = 0.8
	var app = _get_app_state()
	if app != null and app.has_method("get_volume"):
		volume = float(app.get_volume())
	if _settings_volume_slider != null:
		_settings_volume_slider.set_value_no_signal(volume)
	_update_settings_volume_label(volume)
	if _settings_status_label != null:
		_settings_status_label.text = ""


func _on_settings_volume_changed(value: float) -> void:
	_update_settings_volume_label(value)
	var app = _get_app_state()
	if app == null or not app.has_method("set_volume"):
		if _settings_status_label != null:
			_settings_status_label.text = "设置暂不可用"
		return
	if bool(app.set_volume(value)):
		if _settings_status_label != null:
			_settings_status_label.text = ""
	else:
		if _settings_status_label != null:
			_settings_status_label.text = "音量已调整，但保存失败"


func _update_settings_volume_label(value: float) -> void:
	if _settings_volume_label != null:
		_settings_volume_label.text = "音量：%d%%" % int(round(value * 100.0))


func _on_settings_overlay_close_pressed() -> void:
	close_settings_overlay()


## 宿主 UI（顶栏/底部/工具栏/帮助/菜单/设置弹层）在画布上的触摸屏蔽矩形
## （T-037 / AC-006-8，沿用 T-035 返工 P2-1 机制）。详情栏由画布自身按
## get_inspector_rect() 屏蔽。
func _refresh_canvas_touch_blocks() -> void:
	if _canvas == null or not _canvas.has_method("set_touch_block_rects"):
		return
	_layout_workbench_blockers()
	var rects: Array = []
	if _top_bar_blocker != null:
		rects.append(_control_rect_in_canvas(_top_bar_blocker))
	if _bottom_bar_blocker != null:
		rects.append(_control_rect_in_canvas(_bottom_bar_blocker))
	if _palette != null:
		# 工具栏空白区不屏蔽触摸；只屏蔽可见图标/提示区（T-037 返工 P2）。
		var palette_rect: Rect2 = _control_rect_in_canvas(_palette)
		if _palette.has_method("get_touch_block_rects_local"):
			for raw_local_rect in _palette.get_touch_block_rects_local():
				var local_rect: Rect2 = raw_local_rect
				rects.append(Rect2(palette_rect.position + local_rect.position, local_rect.size))
		else:
			rects.append(palette_rect)
	if _is_help_visible() and _help_panel != null:
		rects.append(_control_rect_in_canvas(_help_panel))
	if is_settings_menu_visible() and _settings_menu != null:
		rects.append(_control_rect_in_canvas(_settings_menu))
	if is_settings_overlay_visible() and _settings_overlay != null:
		rects.append(_control_rect_in_canvas(_settings_overlay))
	_canvas.set_touch_block_rects(rects)


## 全屏工作台尺寸：优先用画布实际尺寸，脱离场景树时回退 960×540。
func _workbench_size() -> Vector2:
	if _canvas != null:
		var canvas_size: Vector2 = _canvas.size
		if canvas_size.x > 0.0 and canvas_size.y > 0.0:
			return canvas_size
	return Vector2(960.0, 540.0)


## 顶栏铺满宽度；底部条贴底、只铺到详情栏左侧，避免压住详情栏交互（T-037）。
func _layout_workbench_blockers() -> void:
	var workbench: Vector2 = _workbench_size()
	if _top_bar_blocker != null:
		_top_bar_blocker.offset_left = 0.0
		_top_bar_blocker.offset_top = 0.0
		_top_bar_blocker.offset_right = 0.0
		_top_bar_blocker.offset_bottom = TOP_BAR_HEIGHT
	if _bottom_bar_blocker != null:
		_bottom_bar_blocker.offset_left = 0.0
		_bottom_bar_blocker.offset_top = -BOTTOM_BAR_HEIGHT
		_bottom_bar_blocker.offset_right = maxf(0.0, workbench.x - INSPECTOR_RESERVE)
		_bottom_bar_blocker.offset_bottom = 0.0
	if _success_icon != null:
		_success_icon.position = Vector2(132.0, workbench.y - 54.0)
	if _goal_row_width > 0.0:
		_center_goal_icons()


## 全屏画布初始视图：整体偏移配置内容，避开左上工具栏/顶栏；不缩小画布。
func _apply_workbench_pan() -> void:
	if _canvas != null and _canvas.has_method("set_pan"):
		_canvas.set_pan(WORKBENCH_CONTENT_OFFSET)


## 把 LevelPlay 子控件矩形换算到画布局部坐标；在树内用全局坐标，
## 脱离场景树时按锚点 + 父级尺寸换算（T-037 返工 P2：右上/底部为右/下锚点）。
func _control_rect_in_canvas(control: Control) -> Rect2:
	if control == null or _canvas == null:
		return Rect2()
	var position: Vector2
	var size: Vector2
	if is_inside_tree() and control.is_inside_tree() and _canvas.is_inside_tree():
		position = control.global_position - _canvas.global_position
		size = control.size
	else:
		var parent_size: Vector2 = _workbench_size()
		var left: float = control.anchor_left * parent_size.x + control.offset_left
		var top: float = control.anchor_top * parent_size.y + control.offset_top
		var right: float = control.anchor_right * parent_size.x + control.offset_right
		var bottom: float = control.anchor_bottom * parent_size.y + control.offset_bottom
		position = Vector2(left, top) - Vector2(_canvas.offset_left, _canvas.offset_top)
		size = Vector2(right - left, bottom - top)
	return Rect2(position, size)


## 「返回主页」：清空待进入关卡、把 Router 栈退回根后回主菜单；无 Router/场景树时安全返回。
func _on_menu_home_pressed() -> void:
	close_settings_menu()
	var app = _get_app_state()
	if app != null:
		app.clear_pending_level()
	var router = _get_router()
	if router != null:
		# 回主页视为回到根页面：清掉中间栈，避免主页按返回又回到玩法。
		while router.can_go_back():
			router.back()
		if router.open("main_menu"):
			return
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


## 「设置」：在关卡内打开设置弹层，关闭后保留画布与关卡状态（T-035 返工 P2-3）。
func _on_menu_settings_pressed() -> void:
	open_settings_overlay()


## 「适应内容」（T-037 / AC-006-8）：替代画布右上角 Fit 箭头，菜单项触发后收起菜单，
## 并把焦点还给画布，保证 F/Home 立即可用。
func _on_menu_fit_pressed() -> void:
	if _canvas != null and _canvas.has_method("fit_content_to_view"):
		_canvas.fit_content_to_view()
	close_settings_menu()
	if _canvas != null and _canvas.has_method("grab_focus") and is_inside_tree():
		_canvas.grab_focus()


func _on_menu_close_pressed() -> void:
	close_settings_menu()


## Esc 统一拦截（T-035 返工 P2-2）：设置弹层 > 齿轮菜单 > 详情栏；
## 关闭面板后消费事件，不让 Router 返回关卡选择、不丢当前会话。
func handle_escape() -> bool:
	if is_settings_overlay_visible():
		close_settings_overlay()
		return true
	if is_settings_menu_visible():
		close_settings_menu()
		return true
	if _canvas != null and _canvas.has_method("is_inspector_visible") and _canvas.is_inspector_visible():
		if _canvas.has_method("close_inspector_and_commit"):
			_canvas.close_inspector_and_commit()
		elif _canvas.has_method("clear_selection"):
			_canvas.clear_selection()
		return true
	return false


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event
	if not key_event.pressed or key_event.echo:
		return
	if key_event.keycode != KEY_ESCAPE:
		return
	if not handle_escape():
		return
	if is_inside_tree():
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


## 顶栏「?」切换帮助面板（图标目标 + 完整提示 + 真值表），再点关闭。
func _on_goal_pressed() -> void:
	_set_help_visible(not _is_help_visible())


func _on_help_close_pressed() -> void:
	_set_help_visible(false)


func _is_help_visible() -> bool:
	return _help_panel != null and _help_panel.visible


func _set_help_visible(shown: bool) -> void:
	if _help_panel != null:
		_help_panel.visible = shown
	if _hint_label != null:
		_hint_label.visible = shown
	if _goal_label != null:
		_goal_label.visible = shown
	if _help_goal_icons != null:
		_help_goal_icons.visible = shown
	if _help_close_button != null:
		_help_close_button.visible = shown
	_refresh_canvas_touch_blocks()


func _set_success_icon_visible(shown: bool) -> void:
	if _success_icon == null:
		return
	if shown and _success_icon.get_child_count() == 0:
		var lamp: Node2D = ComponentViewScript.new()
		lamp.setup("output_lamp")
		lamp.set_level(true)
		lamp.scale = GOAL_ICON_SCALE
		_success_icon.add_child(lamp)
	_success_icon.visible = shown


# ---------------------------------------------------------------------------
# 目标图标（T-031 补充：多用图案，少用纯文字）
# ---------------------------------------------------------------------------

func _apply_goal_text(phrase: String) -> void:
	if _goal_phrase_label != null:
		# 默认态不显示短语；文字只放在悬停提示与「?」面板里。
		_goal_phrase_label.text = phrase
		_goal_phrase_label.visible = false
	if _title_label != null:
		_title_label.tooltip_text = phrase
	if _goal_tooltip != null:
		_goal_tooltip.tooltip_text = "目标：%s" % phrase
	if _goal_button != null:
		_goal_button.tooltip_text = "目标与提示：%s" % phrase


## 关卡图标：输入开关 → 允许的门 → 输出灯；默认区与帮助面板共用同一组类型。
func _populate_level_goal_icons(level) -> void:
	var inputs: Array[String] = []
	var outputs: Array[String] = []
	for raw_component in level.fixed_components:
		var component: Dictionary = raw_component
		var type_name: String = String(component["type"])
		if type_name == "input_switch":
			inputs.append(type_name)
		elif type_name == "output_lamp":
			outputs.append(type_name)
	var gates: Array[String] = []
	for gate_type in level.allowed_components:
		var gate_name: String = String(gate_type)
		if not gates.has(gate_name):
			gates.append(gate_name)
	_apply_goal_icons(inputs, gates, outputs)


## 自由创造的可选目标：两个开关 → 与门 → 灯。
func _populate_free_goal_icons() -> void:
	_apply_goal_icons(
		["input_switch", "input_switch"],
		["and_gate"],
		["output_lamp"]
	)


func _apply_goal_icons(inputs: Array, gates: Array, outputs: Array) -> void:
	if _goal_icons != null:
		_goal_row_width = _build_icon_row(_goal_icons, inputs, gates, outputs)
		_center_goal_icons()
	if _help_goal_icons != null:
		_build_help_icon_row(_help_goal_icons, inputs, gates, outputs)


## 目标图标行居中到顶栏中部（T-037 / AC-006-8），y=8..52，避开预置元件。
func _center_goal_icons() -> void:
	if _goal_icons == null:
		return
	var width: float = _workbench_size().x
	var left: float = maxf(0.0, (width - _goal_row_width) * 0.5)
	_goal_icons.position = Vector2(left, GOAL_ICON_TOP)
	if _goal_tooltip != null:
		_goal_tooltip.offset_left = maxf(0.0, left - 4.0)
		_goal_tooltip.offset_top = GOAL_ICON_TOP
		_goal_tooltip.offset_right = left + _goal_row_width + 4.0
		_goal_tooltip.offset_bottom = GOAL_ICON_TOP + GOAL_ICON_ROW_HEIGHT


## 在容器内从左到右排布图标与箭头，返回占用宽度。
func _build_icon_row(container: Node2D, inputs: Array, gates: Array, outputs: Array) -> float:
	for child in container.get_children():
		child.free()
	var x: float = 0.0
	x = _append_icon_group(container, inputs, x)
	if not gates.is_empty():
		x = _append_arrow(container, x)
		x = _append_icon_group(container, gates, x, "+")
	if not outputs.is_empty():
		x = _append_arrow(container, x)
		x = _append_icon_group(container, outputs, x)
	return x


func _append_icon_group(container: Node2D, types: Array, start_x: float, separator: String = "") -> float:
	var x: float = start_x
	for index in range(types.size()):
		if index > 0:
			x = _append_separator(container, x, separator)
		var icon: Node2D = ComponentViewScript.new()
		icon.setup(String(types[index]))
		icon.scale = GOAL_ICON_SCALE
		icon.position = Vector2(x, 0.0)
		container.add_child(icon)
		x += GOAL_ICON_SIZE
	return x


func _append_arrow(container: Node2D, start_x: float) -> float:
	return _append_separator(container, start_x, "→", GOAL_ICON_GAP, GOAL_ARROW_WIDTH)


func _append_separator(container: Node2D, start_x: float, text: String, gap: float = GOAL_ICON_GAP, width: float = GOAL_ARROW_WIDTH) -> float:
	if text == "":
		return start_x + gap
	var label: Label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 20)
	label.position = Vector2(start_x, 2.0)
	container.add_child(label)
	return start_x + width


## 帮助面板在窄栏内自动换行的图标行（图标 → Hint → 真值表），返回所需高度。
func _build_help_icon_row(container: Control, inputs: Array, gates: Array, outputs: Array) -> float:
	for child in container.get_children():
		child.free()
	var tokens: Array = []
	_append_icon_tokens(tokens, inputs, "")
	if not gates.is_empty():
		tokens.append({ "kind": "arrow", "width": 18.0 })
		_append_icon_tokens(tokens, gates, "+")
	if not outputs.is_empty():
		tokens.append({ "kind": "arrow", "width": 18.0 })
		_append_icon_tokens(tokens, outputs, "")

	var max_width: float = HELP_CONTENT_MAX_WIDTH
	var x: float = 0.0
	var y: float = 0.0
	for raw_token in tokens:
		var token: Dictionary = raw_token
		var kind: String = String(token["kind"])
		var width: float = float(token.get("width", 34.0))
		if kind != "gap" and x > 0.0 and x + width > max_width:
			x = 0.0
			y += 36.0
		match kind:
			"icon":
				var icon: Node2D = ComponentViewScript.new()
				icon.setup(String(token["value"]))
				icon.scale = GOAL_ICON_SCALE
				icon.position = Vector2(x, y)
				container.add_child(icon)
			"arrow", "plus":
				var label: Label = Label.new()
				label.text = "→" if kind == "arrow" else "+"
				label.mouse_filter = Control.MOUSE_FILTER_IGNORE
				label.add_theme_font_size_override("font_size", 18)
				label.position = Vector2(x, y + 4.0)
				container.add_child(label)
			_:
				pass
		x += width
	container.custom_minimum_size = Vector2(0.0, y + 34.0)
	return y + 34.0


func _append_icon_tokens(tokens: Array, types: Array, separator: String) -> void:
	for index in range(types.size()):
		if index > 0:
			tokens.append({
				"kind": "plus" if separator == "+" else "gap",
				"width": 18.0 if separator == "+" else 2.0,
			})
		tokens.append({ "kind": "icon", "value": String(types[index]), "width": 34.0 })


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


# ---------------------------------------------------------------------------
# 文案提炼（AC-003-7）
# ---------------------------------------------------------------------------

## 拆分「名称：短句」；无冒号时短句为空。
static func split_title(full_title: String) -> Array:
	var title: String = full_title.strip_edges()
	for separator in ["：", ":"]:
		var index: int = title.find(separator)
		if index >= 0:
			return [
				title.substr(0, index).strip_edges(),
				title.substr(index + separator.length()).strip_edges(),
			]
	return [title, ""]


## 默认态短标题：冒号前名称，最多 8 字。
static func short_title(full_title: String) -> String:
	return _truncate(String(split_title(full_title)[0]), SHORT_TITLE_MAX_CHARS)


## 默认态目标短语：优先用冒号后短句；否则从 hint 第一句提炼；最多 16 字。
static func goal_phrase(level) -> String:
	var parts: Array = split_title(String(level.title))
	var phrase: String = String(parts[1])
	if phrase == "":
		phrase = _first_clause(String(level.hint))
	return _truncate(phrase, GOAL_PHRASE_MAX_CHARS)


## 帮助面板里的提示：一次性去掉倒计时与已移除的「检查」按钮说法（T-031 返工 1）。
static func display_hint(raw_hint: String) -> String:
	var text: String = raw_hint
	text = text.replace("连好后点「检查」，60 秒内就能点亮", "连好后电路对了会自动通关")
	text = text.replace("连好后点「检查」", "连好后电路对了会自动通关")
	text = text.replace("点「检查」", "电路对了会自动通关")
	text = text.replace("60 秒内就能点亮", "电路对了会自动通关")
	text = text.replace("60 秒", "")
	return text


static func _first_clause(text: String) -> String:
	var clause: String = text.strip_edges()
	for separator in ["：", ":", "。", "；", "！", "？", "，", ",", "、"]:
		var index: int = clause.find(separator)
		if index > 0:
			clause = clause.substr(0, index)
	return clause.strip_edges()


static func _truncate(text: String, max_chars: int) -> String:
	if max_chars <= 0:
		return ""
	if text.length() <= max_chars:
		return text
	return text.substr(0, max_chars)


func get_success_count() -> int:
	return _success_feedback_count


func is_level_success() -> bool:
	return _success_achieved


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


# ---------------------------------------------------------------------------
# 可见拒绝提示（T-023 / AC-002-13）
# ---------------------------------------------------------------------------

func _process(_delta: float) -> void:
	expire_transient_status(Time.get_ticks_msec())


## 画布拒绝放置时显示可见原因；成功态下不覆盖成功反馈。
func _on_placement_rejected(message: String) -> void:
	if _success_achieved:
		return
	_show_transient_status(message)


func _show_transient_status(message: String) -> void:
	_set_status(message)
	_transient_message = message
	_transient_until_ms = Time.get_ticks_msec() + STATUS_CLEAR_MS


## 到点清除短提示（主循环与测试共用），不误清成功/其他文案。
func expire_transient_status(now_ms: int) -> void:
	if _transient_message == "":
		return
	if now_ms < _transient_until_ms:
		return
	if _success_achieved:
		return
	if _status_label != null and _status_label.text == _transient_message:
		_status_label.text = ""
	_transient_message = ""


func _set_status(text: String) -> void:
	if text != _transient_message:
		_transient_message = ""
	if _status_label != null:
		_status_label.text = text


func _set_controls_enabled(enabled: bool) -> void:
	if _check_button != null:
		_check_button.disabled = not enabled
	if _reset_button != null:
		_reset_button.disabled = not enabled


static func _bit_text(value: bool) -> String:
	return "1" if value else "0"
