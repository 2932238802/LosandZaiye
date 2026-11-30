extends Control

## 关卡选择（T-010 / R-006 / AC-006-2）。
## - 5 关列表：序号、主题、通关状态；未解锁关卡置灰且不可点击。
## - 已解锁关卡可点击：记录选中关卡并尝试进入玩法页（T-005/T-007 提供场景）。
##   玩法场景尚未接入时，在本页状态行提示，不崩溃。

const LevelCatalog = preload("res://scripts/ui/level_catalog.gd")

@onready var _list: VBoxContainer = $List
@onready var _status_label: Label = $StatusLabel


func _ready() -> void:
	$BackButton.pressed.connect(_on_back_pressed)
	_rebuild()


func _rebuild() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.free()
	var app = get_node_or_null("/root/AppState")
	var completed: Array = [] if app == null else app.get_completed_levels()
	for entry in LevelCatalog.entries(completed):
		var button: Button = build_level_button(entry)
		button.pressed.connect(_on_level_pressed.bind(String(entry["id"])))
		_list.add_child(button)
	# 可选挑战关（T-024）：5 关教学全部通关后出现，不替代 5 关主线。
	for entry in LevelCatalog.optional_entries(completed):
		if not bool(entry["unlocked"]):
			continue
		var bonus_button: Button = build_level_button(entry)
		bonus_button.pressed.connect(_on_level_pressed.bind(String(entry["id"])))
		_list.add_child(bonus_button)


## 构建单个关卡按钮（静态以便 headless 用例直接校验展示与锁定态）。
static func build_level_button(entry: Dictionary) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(0, 48)
	button.theme_type_variation = &"SecondaryButton"
	button.text = "%d. %s%s" % [entry["order"], entry["title"], _state_suffix(entry)]
	button.disabled = not bool(entry["unlocked"])
	if button.disabled:
		button.tooltip_text = "先通关上一关解锁"
	return button


static func _state_suffix(entry: Dictionary) -> String:
	if bool(entry["completed"]):
		return " · 已通关"
	if bool(entry["unlocked"]):
		return " · 可游玩"
	return " · 未解锁"


func _on_level_pressed(level_id: String) -> void:
	var app = get_node_or_null("/root/AppState")
	if app != null:
		app.request_level(level_id)
	var router = get_node_or_null("/root/Router")
	if router != null and router.open("play"):
		return
	_status_label.text = "关卡玩法即将开放"


func _on_back_pressed() -> void:
	var router = get_node_or_null("/root/Router")
	if router != null and router.go_back():
		return
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
