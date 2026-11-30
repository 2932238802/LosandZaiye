class_name SafeArea
extends Control

## 安全区适配（T-006 / T-022 / CR-001 / R-005 / AC-005-3）。
## 16:9 与 20:9 横屏设备（刘海/圆角/手势条）下，把关键 UI 收进安全矩形。
##
## 单一事实来源：03-design §7（Android 横屏）；矩形计算是纯函数，便于 headless 断言。
##
## 两种用法：
## 1. 作为 MarginContainer 包装（`apply_insets`）：适合子节点由容器管理的布局。
## 2. 作为场景内的挂载节点（T-022 的菜单/关卡场景）：这些场景的 UI 用绝对 offset /
##    anchor 摆放，若用 Container 包裹会被强制拉满、破坏布局。因此本节点挂为场景根
##    的子节点，`_ready` 与尺寸变化时把 DisplayServer 安全区换算成四边 insets，
##    直接收缩父级全屏 Control 的 offsets，并让同名 `Background` 反向扩展铺满物理
##    屏幕，保证关键 UI 避开刘海且不出现未绘制的窄条。桌面/无刘海设备 insets 为 0，
##    不改变现有布局与节点路径。

const DEFAULT_INSETS: Dictionary = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}

## T-047 / AC-006-11：是否收缩父级场景根。
## true（默认）：菜单类场景整页避让刘海，背景反扩铺满物理屏幕。
## false：关卡玩法场景让画布全屏铺到物理边缘，只把悬浮 UI 交给宿主
##        `apply_safe_insets(insets)` 偏移，避免刘海侧出现整条未绘制灰边。
@export var constrain_parent: bool = true

## 最近一次应用到父级的 insets，避免设置 offsets 触发的 resized 造成重复应用。
var _last_applied: Dictionary = {}


func _ready() -> void:
	apply_display_insets()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		apply_display_insets()


## 读取当前设备安全区并换算到逻辑视口单位后应用到父级（T-047 / AC-006-11）。
## DisplayServer 给出的是屏幕物理像素，而场景 Control 使用 stretch 后的逻辑坐标；
## 直接套用会把刘海避让放大数倍（2664×1200 物理 → ~1199×540 逻辑约 2.22×）。
func apply_display_insets() -> void:
	var viewport_size: Vector2 = Vector2.ZERO
	if is_inside_tree():
		viewport_size = get_viewport_rect().size
	var insets: Dictionary = display_insets_for_viewport(viewport_size)
	if constrain_parent:
		apply_to_parent(insets)
		return
	var parent: Node = get_parent()
	if parent != null and parent.has_method("apply_safe_insets"):
		parent.apply_safe_insets(insets)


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


## 安全区物理像素 insets → 逻辑视口 insets（T-047 / AC-006-11）。
## 只缩放实际存在的边（刘海/圆角），不会额外整体内缩。
static func scale_insets_to_viewport(
	insets: Dictionary, screen_size: Vector2, viewport_size: Vector2
) -> Dictionary:
	var safe: Dictionary = sanitize_insets(insets)
	if screen_size.x <= 0.0 or screen_size.y <= 0.0:
		return safe
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return DEFAULT_INSETS.duplicate()
	var scale_x: float = viewport_size.x / screen_size.x
	var scale_y: float = viewport_size.y / screen_size.y
	return {
		"left": float(safe["left"]) * scale_x,
		"top": float(safe["top"]) * scale_y,
		"right": float(safe["right"]) * scale_x,
		"bottom": float(safe["bottom"]) * scale_y,
	}


## 读取设备安全区并换算到给定逻辑视口尺寸；非移动平台为 0。
static func display_insets_for_viewport(viewport_size: Vector2) -> Dictionary:
	if not OS.has_feature("mobile"):
		return DEFAULT_INSETS.duplicate()
	var screen: Vector2 = Vector2(DisplayServer.screen_get_size())
	return scale_insets_to_viewport(display_insets(), screen, viewport_size)


## 把 insets 写成 MarginContainer 的四个 margin；取整到像素。
static func apply_insets(container: MarginContainer, insets: Dictionary) -> void:
	var safe: Dictionary = sanitize_insets(insets)
	container.add_theme_constant_override("margin_left", int(round(float(safe["left"]))))
	container.add_theme_constant_override("margin_top", int(round(float(safe["top"]))))
	container.add_theme_constant_override("margin_right", int(round(float(safe["right"]))))
	container.add_theme_constant_override("margin_bottom", int(round(float(safe["bottom"]))))


## 把 insets 应用到铺满窗口的 Control：左/上内缩、右/下反向内缩。
## 仅适用于 anchors 全屏（left/top=0，right/bottom=1）的场景根。
static func apply_safe_offsets(control: Control, insets: Dictionary) -> void:
	var safe: Dictionary = sanitize_insets(insets)
	control.offset_left = float(safe["left"])
	control.offset_top = float(safe["top"])
	control.offset_right = -float(safe["right"])
	control.offset_bottom = -float(safe["bottom"])


## 让全屏背景反向扩展，覆盖到物理屏幕边缘（安全区外不出现未绘制窄条）。
static func expand_background(background: Control, insets: Dictionary) -> void:
	var safe: Dictionary = sanitize_insets(insets)
	background.offset_left = -float(safe["left"])
	background.offset_top = -float(safe["top"])
	background.offset_right = float(safe["right"])
	background.offset_bottom = float(safe["bottom"])


## 把 insets 应用到父级场景根（及其 `Background` 子节点）。供场景挂载与测试调用。
func apply_to_parent(insets: Dictionary) -> void:
	var parent: Control = get_parent() as Control
	if parent == null:
		return
	var safe: Dictionary = sanitize_insets(insets)
	if _last_applied == safe:
		return
	_last_applied = safe
	apply_safe_offsets(parent, safe)
	var background: Control = parent.get_node_or_null("Background") as Control
	if background != null:
		expand_background(background, safe)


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
