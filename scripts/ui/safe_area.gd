class_name SafeArea
extends MarginContainer

## 安全区适配（T-006 / CR-001 / R-005 / AC-005-3）。
## 16:9 与 20:9 横屏设备（刘海/圆角/手势条）下，把关键 UI 收进安全矩形。
##
## 单一事实来源：03-design §7（Android 横屏）；矩形计算是纯函数，便于 headless 断言。
## 运行时：把本节点作为 UI 根容器，`_ready` 与尺寸变化时从 DisplayServer 读取安全区并
## 转换成四边 margin；桌面/无刘海设备 insets 为 0，不影响现有布局。

const DEFAULT_INSETS: Dictionary = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}


func _ready() -> void:
	_apply_display_insets()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_apply_display_insets()


## 安全矩形：viewport 内扣除四边 insets；insets 非法时按 0 处理，且不会产生负尺寸。
static func compute_safe_rect(viewport_size: Vector2, insets: Dictionary) -> Rect2:
	var width: float = maxf(viewport_size.x, 0.0) if is_finite(viewport_size.x) else 0.0
	var height: float = maxf(viewport_size.y, 0.0) if is_finite(viewport_size.y) else 0.0
	var safe: Dictionary = sanitize_insets(insets)
	var left: float = minf(float(safe["left"]), width)
	var right: float = minf(float(safe["right"]), width - left)
	var top: float = minf(float(safe["top"]), height)
	var bottom: float = minf(float(safe["bottom"]), height - top)
	return Rect2(Vector2(left, top), Vector2(width - left - right, height - top - bottom))


## DisplayServer 安全区（屏幕坐标）→ 四边 insets；用于真机与测试注入。
static func insets_from_safe_rect(screen_size: Vector2, safe_rect: Rect2) -> Dictionary:
	var width: float = maxf(screen_size.x, 0.0) if is_finite(screen_size.x) else 0.0
	var height: float = maxf(screen_size.y, 0.0) if is_finite(screen_size.y) else 0.0
	var left: float = clampf(safe_rect.position.x, 0.0, width)
	var top: float = clampf(safe_rect.position.y, 0.0, height)
	var right: float = clampf(width - safe_rect.end.x, 0.0, width - left)
	var bottom: float = clampf(height - safe_rect.end.y, 0.0, height - top)
	return {"left": left, "top": top, "right": right, "bottom": bottom}


## 当前设备的安全区 insets；非移动平台或读取失败时返回 0。
static func display_insets() -> Dictionary:
	if not OS.has_feature("mobile"):
		return DEFAULT_INSETS.duplicate()
	var screen: Vector2i = DisplayServer.screen_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	return insets_from_safe_rect(Vector2(screen), Rect2(safe))


## 把 insets 写成 MarginContainer 的四个 margin；取整到像素。
static func apply_insets(container: MarginContainer, insets: Dictionary) -> void:
	var safe: Dictionary = sanitize_insets(insets)
	container.add_theme_constant_override("margin_left", int(round(float(safe["left"]))))
	container.add_theme_constant_override("margin_top", int(round(float(safe["top"]))))
	container.add_theme_constant_override("margin_right", int(round(float(safe["right"]))))
	container.add_theme_constant_override("margin_bottom", int(round(float(safe["bottom"]))))


## 归一化：负数、非有限值、缺失键一律按 0。
static func sanitize_insets(insets: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key in DEFAULT_INSETS:
		var value: Variant = insets.get(key, 0.0)
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			result[key] = 0.0
			continue
		var number: float = float(value)
		result[key] = number if is_finite(number) and number > 0.0 else 0.0
	return result


func _apply_display_insets() -> void:
	apply_insets(self, display_insets())
