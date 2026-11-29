extends Control

## 主菜单（T-010 / R-006 / AC-006-1、AC-006-5）。
## - 入口按钮：开始游戏 / 关卡选择 / 自由创造 / 设置；版本号右下角。
## - 自由创造在 5 关教学未全部通关时置灰，并提示「通关教学后解锁」。
## - 进度读取容错提示（AppState.last_load_notice）显示在状态行，不阻塞进入菜单。
## 视觉使用 theme.tres（黑底白字主按钮 / 浅灰次按钮），不引入外部贴图。

const LevelCatalog = preload("res://scripts/ui/level_catalog.gd")

@onready var _free_play_button: Button = $Buttons/FreePlayButton
@onready var _status_label: Label = $StatusLabel
@onready var _version_label: Label = $VersionLabel


func _ready() -> void:
	_version_label.text = "v%s" % _version()
	$Buttons/StartButton.pressed.connect(_on_start_pressed)
	$Buttons/LevelSelectButton.pressed.connect(_on_level_select_pressed)
	_free_play_button.pressed.connect(_on_free_play_pressed)
	$Buttons/SettingsButton.pressed.connect(_on_settings_pressed)
	_refresh_lock_state()


func _version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.1.0"))


func _refresh_lock_state() -> void:
	var app = get_node_or_null("/root/AppState")
	var completed: Array = []
	var notice: String = ""
	if app != null:
		completed = app.get_completed_levels()
		notice = app.last_load_notice
	var unlocked: bool = LevelCatalog.is_free_play_unlocked(completed)
	_free_play_button.disabled = not unlocked
	_free_play_button.tooltip_text = "自由创造已解锁" if unlocked else "通关教学后解锁"
	if notice != "":
		_status_label.text = notice
	elif not unlocked:
		_status_label.text = "自由创造：通关教学后解锁"
	else:
		_status_label.text = "自由创造已解锁"


func _on_start_pressed() -> void:
	var app = get_node_or_null("/root/AppState")
	var completed: Array = [] if app == null else app.get_completed_levels()
	var next_level: String = LevelCatalog.first_unfinished_level_id(completed)
	if next_level == "":
		_status_label.text = "教学关卡已全部通关，可进入自由创造"
		return
	if app != null:
		app.request_level(next_level)
	_open_page("play", "关卡玩法即将开放")


func _on_level_select_pressed() -> void:
	_open_page("level_select", "无法打开关卡选择")


func _on_free_play_pressed() -> void:
	if _free_play_button.disabled:
		_status_label.text = "自由创造：通关教学后解锁"
		return
	var app = get_node_or_null("/root/AppState")
	if app != null:
		app.request_free_play()
	_open_page("play", "自由创造即将开放")


func _on_settings_pressed() -> void:
	_open_page("settings", "无法打开设置")


func _open_page(page: String, fallback: String) -> void:
	var router = get_node_or_null("/root/Router")
	if router != null and router.open(page):
		return
	_status_label.text = fallback
