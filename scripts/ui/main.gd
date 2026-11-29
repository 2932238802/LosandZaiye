extends Control

## 占位主场景脚本（T-001 创建，T-014 视觉基线）。
## 仅展示项目名与版本号，不含业务逻辑；真正的菜单与路由在 T-010 实现。
## 视觉基线见 03-design.md §6：背景 #F4F5F2、文本 #111315、2px #000000 描边；
## 调色板与尺寸常量集中定义在 scripts/ui/pixel_style.gd，主题见 resources/theme/theme.tres。

@onready var _version_label: Label = $VersionLabel


func _ready() -> void:
	var version: String = str(ProjectSettings.get_setting("application/config/version", "0.1.0"))
	var game_name: String = str(ProjectSettings.get_setting("application/config/name", "LosandZaiye"))
	_version_label.text = "%s %s" % [game_name, version]
