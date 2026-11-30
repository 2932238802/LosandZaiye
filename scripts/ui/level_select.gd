extends Control

## 关卡选择（T-010 / R-006 / AC-006-2）。
## - 5 关列表：序号、主题、通关状态；未解锁关卡置灰且不可点击。
## - 已解锁关卡可点击：记录选中关卡并尝试进入玩法页（T-005/T-007 提供场景）。
##   玩法场景尚未接入时，在本页状态行提示，不崩溃。

const LevelCatalog = preload("res://scripts/ui/level_catalog.gd")
const PixelStyle = preload("res://scripts/ui/pixel_style.gd")

## T-037 返工 P2：按钮右侧的非文本状态图标（✓ 已通关 / 锁 未解锁）。
## 这样触屏无 tooltip 也能分辨状态，同时保持按钮文本只有「序号. 标题」。
const STATE_ICON_SIZE: float = 24.0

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
## T-037 / AC-006-8：按钮文本只显示序号与标题，不再追加「已通关/可游玩/未解锁」后缀；
## 状态改由禁用样式与短 tooltip 表达，避免小点/长文字换行。
static func build_level_button(entry: Dictionary) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(0, 48)
	button.theme_type_variation = &"SecondaryButton"
	button.text = "%d. %s" % [entry["order"], entry["title"]]
	button.disabled = not bool(entry["unlocked"])
	button.tooltip_text = _state_tooltip(entry)
	var state_icon: LevelStateIcon = _make_state_icon(entry)
	if state_icon != null:
		button.add_child(state_icon)
	return button


## 已完成/未解锁才加图标；可游玩不留图标，保持默认态干净。
static func _make_state_icon(entry: Dictionary) -> LevelStateIcon:
	if bool(entry["completed"]):
		return LevelStateIcon.new("completed")
	if not bool(entry["unlocked"]):
		return LevelStateIcon.new("locked")
	return null


## 状态图标：不换行、非交互，贴按钮右侧；自绘对勾/锁，避免 emoji 字体缺失。
class LevelStateIcon extends Control:
	var state: String = ""

	func _init(state_value: String) -> void:
		state = state_value
		name = "StateIcon"
		custom_minimum_size = Vector2(STATE_ICON_SIZE, STATE_ICON_SIZE)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		offset_left = -STATE_ICON_SIZE - 12.0
		offset_right = -12.0
		offset_top = -STATE_ICON_SIZE * 0.5
		offset_bottom = STATE_ICON_SIZE * 0.5

	func get_state() -> String:
		return state

	func _draw() -> void:
		var color: Color = PixelStyle.LEVEL_HIGH if state == "completed" else PixelStyle.TEXT_SECONDARY
		var center: Vector2 = size * 0.5
		if state == "completed":
			# 对勾：两段 3px 线条。
			draw_line(center + Vector2(-7, 0), center + Vector2(-2, 5), color, 3.0)
			draw_line(center + Vector2(-2, 5), center + Vector2(8, -7), color, 3.0)
		elif state == "locked":
			# 锁：锁体 + 锁梁，全部落在 24×24 内。
			draw_rect(Rect2(center + Vector2(-7, -1), Vector2(14, 10)), color, true)
			draw_polyline(
				PackedVector2Array([
					center + Vector2(-4, -1),
					center + Vector2(-4, -6),
					center + Vector2(4, -6),
					center + Vector2(4, -1),
				]),
				color,
				2.0
			)


static func _state_tooltip(entry: Dictionary) -> String:
	if not bool(entry["unlocked"]):
		return "先通关上一关解锁"
	if bool(entry["completed"]):
		return "已通关"
	return "可游玩"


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
