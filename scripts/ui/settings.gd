extends Control

## 设置页（T-010 / R-006 / AC-006-3）。
## - 音量滑块 0~1（步进 0.01），即时生效并持久化到 Progress（user://progress.json）。
## - 语言占位：v0.1 仅中文，选项禁用。
## - 玩法说明为静态文本，不依赖关卡/画布模块。

@onready var _volume_slider: HSlider = $Panel/VolumeSlider
@onready var _volume_label: Label = $Panel/VolumeLabel
@onready var _status_label: Label = $StatusLabel


func _ready() -> void:
	$BackButton.pressed.connect(_on_back_pressed)
	_volume_slider.value_changed.connect(_on_volume_changed)
	var app = get_node_or_null("/root/AppState")
	var volume: float = 0.8 if app == null else app.get_volume()
	_volume_slider.set_value_no_signal(volume)
	_update_volume_label(volume)


func _on_volume_changed(value: float) -> void:
	_update_volume_label(value)
	var app = get_node_or_null("/root/AppState")
	if app == null:
		_status_label.text = "设置暂不可用"
		return
	if app.set_volume(value):
		_status_label.text = ""
	else:
		_status_label.text = "音量已调整，但保存失败"


func _update_volume_label(value: float) -> void:
	_volume_label.text = "音量：%d%%" % int(round(value * 100.0))


func _on_back_pressed() -> void:
	var router = get_node_or_null("/root/Router")
	if router != null and router.go_back():
		return
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
