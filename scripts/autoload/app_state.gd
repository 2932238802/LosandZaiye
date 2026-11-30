extends Node

## 全局应用状态（autoload 名 `AppState`，T-010 / R-006）。
## - 持有本地进度 `Progress`（`user://progress.json`）与设置音量。
## - 设置音量写入进度并同步到 Master 总线（03-design §4.1）。
## - 关卡选择页把选中的关卡 id 暂存在这里，供 T-005 / T-007 的玩法场景读取。
## 业务规则（解锁判定）在 LevelCatalog；本脚本只做状态编排，不写文件（经 Progress）。

const ProgressScript = preload("res://scripts/persistence/progress.gd")
const LevelCatalogScript = preload("res://scripts/ui/level_catalog.gd")

const FALLBACK_VOLUME: float = 0.8
const MIN_VOLUME_DB: float = -80.0

var progress: Variant = null
## 最近一次 load() 的容错提示（"" 表示正常）。
var last_load_notice: String = ""
## 最近一次 save() 的错误（"" 表示成功）。
var last_save_error: String = ""
## 关卡选择页选中的关卡 id；空串表示「自由创造」。
var pending_level_id: String = ""
## 是否请求进入自由创造（T-024）；与空 pending_level_id 配合区分「自由模式」与「直接启动玩第一关」。
var pending_free_play: bool = false


func _ready() -> void:
	_apply_platform_stretch()
	ensure_progress()
	apply_volume()


## T-047 / AC-006-11：移动端把 stretch 的整数缩放改为分数缩放，让 20:9 机型
## （2664×1200）的 expand 逻辑视口（约 1199×540）按 ≈2.22× 铺满整块屏幕，
## 而不是整数 2× 居中留下左右约 133px、上下 60px 黑边。
## PC 保留 project.godot 的 integer（AC-007-1 像素硬边）；纹理仍为最近邻。
## 只改缩放方式，不改 content_scale_size / aspect 与基础分辨率 960×540。
func _apply_platform_stretch() -> void:
	if not is_inside_tree():
		return
	var window: Window = get_window()
	if window == null:
		return
	window.content_scale_stretch = content_scale_stretch_for(OS.has_feature("mobile"))


## 平台 → 拉伸方式（可测）：移动端分数铺满，桌面整数缩放。
static func content_scale_stretch_for(is_mobile: bool) -> int:
	if is_mobile:
		return Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	return Window.CONTENT_SCALE_STRETCH_INTEGER


## 首次访问或测试注入前初始化进度。
func ensure_progress() -> void:
	if progress != null:
		return
	progress = ProgressScript.new()
	last_load_notice = progress.load()


func get_completed_levels() -> Array:
	ensure_progress()
	return progress.get_completed_levels()


func is_level_completed(level_id: String) -> bool:
	ensure_progress()
	return progress.is_completed(level_id)


func is_level_unlocked(level_id: String) -> bool:
	ensure_progress()
	return LevelCatalogScript.is_unlocked(level_id, progress.get_completed_levels())


func is_free_play_unlocked() -> bool:
	ensure_progress()
	return LevelCatalogScript.is_free_play_unlocked(progress.get_completed_levels())


func first_unfinished_level_id() -> String:
	ensure_progress()
	return LevelCatalogScript.first_unfinished_level_id(progress.get_completed_levels())


func get_volume() -> float:
	ensure_progress()
	return float(progress.get_volume())


## 把当前进度写入 user://progress.json；返回 "" 或可展示错误（T-006 切后台自动保存）。
func save_progress() -> String:
	ensure_progress()
	last_save_error = progress.save()
	return last_save_error


## 设置并持久化音量；值由 Progress 截断到 0~1，非有限值被拒绝。
## 返回 false 表示未写入（非法值或保存失败），此时 `last_save_error` 有原因。
func set_volume(value: float) -> bool:
	ensure_progress()
	if not progress.set_volume(value):
		last_save_error = "音量必须是有限数字"
		return false
	apply_volume()
	last_save_error = progress.save()
	return last_save_error == ""


## 选中教学关（校验 id 合法性）。
func request_level(level_id: String) -> bool:
	if not LevelCatalogScript.has_level(level_id):
		return false
	pending_level_id = level_id
	pending_free_play = false
	return true


## 选中自由创造。
func request_free_play() -> void:
	pending_level_id = ""
	pending_free_play = true


## 清空待进入目标（玩法场景消费后调用）。
func clear_pending_level() -> void:
	pending_level_id = ""
	pending_free_play = false


## 把当前音量应用到 Master 总线；0 用 -80dB 代替 -inf。
func apply_volume() -> void:
	var bus_index: int = AudioServer.get_bus_index("Master")
	if bus_index < 0:
		return
	var volume: float = _current_volume()
	var db: float = MIN_VOLUME_DB if volume <= 0.0 else linear_to_db(volume)
	AudioServer.set_bus_volume_db(bus_index, db)


func _current_volume() -> float:
	if progress == null:
		return FALLBACK_VOLUME
	return float(progress.get_volume())
