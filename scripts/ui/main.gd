extends Control

## 占位主场景脚本（T-001）。
## 仅展示项目名与版本号，不含业务逻辑；真正的菜单与路由在 T-010 实现。
## 视觉基线见 03-design.md §6：背景 #1B2230、文本 #F5EFE6。

@onready var _version_label: Label = $VersionLabel


func _ready() -> void:
	var version: String = str(ProjectSettings.get_setting("application/config/version", "0.1.0"))
	var game_name: String = str(ProjectSettings.get_setting("application/config/name", "LosandZaiye"))
	_version_label.text = "%s %s" % [game_name, version]
