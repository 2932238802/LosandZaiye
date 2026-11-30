class_name InputRouter
extends RefCounted

## 指针输入路由（T-006 / CR-001 / R-002、R-005 / AC-002-6、AC-002-7、AC-005-5）。
## 单一事实来源：
## - 03-design §5「编辑器交互规格」：单指拖元件/端口连线、双指拖平移、双指捏合缩放；
##   双指手势开始后取消当前单指连线预览；端口吸附半径 ≥ 24px（1x），命中优先于元件体。
##
## 职责：把鼠标与触摸统一成同一套指针动作（press / move / release / cancel /
## gesture_begin / gesture_update / gesture_end），供 `EditorCanvas` 消费。
## 不负责：命中测试（画布）、缩放平移数值落地（画布）、模型修改（画布 + CircuitGraph）。
##
## 触摸与鼠标去重：Android 上 Godot 默认会把触摸模拟成鼠标事件（device == -1）。
## 本类处理原始 `InputEventScreenTouch/Drag`，并忽略模拟鼠标事件，避免单指动作执行两次；
## 项目不关闭 `emulate_mouse_from_touch`，因此按钮等其它 Control 不受影响。

const PORT_HOTZONE_MIN: float = 24.0
const TAP_SLOP: float = 8.0
const ZOOM_FACTOR_MIN: float = 0.25
const ZOOM_FACTOR_MAX: float = 4.0
const EMULATED_DEVICE_ID: int = -1

## 手势分类结果（同时作为画布指针模式）。
const MODE_NONE: String = "none"
const MODE_EMPTY: String = "empty"
const MODE_LINK: String = "wire_drag"
const MODE_DRAG: String = "component_drag"
const MODE_TAP: String = "tap"
const MODE_WIRE: String = "select_wire"
const MODE_CANVAS: String = "canvas_gesture"

var _pointer_down: bool = false
var _pointer_source: String = ""
var _press_position: Vector2 = Vector2.ZERO
var _pointer_moved: bool = false
var _start_kind: String = "empty"

var _touch_index: int = -1
var _touches: Dictionary = {}
var _gesture_active: bool = false
var _gesture_center: Vector2 = Vector2.ZERO
var _gesture_distance: float = 0.0


# ---------------------------------------------------------------------------
# 纯函数（headless 可测）
# ---------------------------------------------------------------------------

## 端口热区世界尺寸：屏幕热区始终 ≥ 24px（AC-002-7）。
static func port_hotzone_world_size(zoom: float) -> float:
	var safe_zoom: float = zoom if is_finite(zoom) and zoom > 0.0 else 1.0
	return maxf(PORT_HOTZONE_MIN, PORT_HOTZONE_MIN / safe_zoom)


static func port_hotzone_screen_size(zoom: float) -> float:
	var safe_zoom: float = zoom if is_finite(zoom) and zoom > 0.0 else 1.0
	return port_hotzone_world_size(safe_zoom) * safe_zoom


## 起手命中优先级：端口 > 元件体 > 导线 > 空白（03-design §5）。
static func press_priority(has_port: bool, has_component: bool, has_wire: bool) -> String:
	if has_port:
		return "port"
	if has_component:
		return "component"
	if has_wire:
		return "wire"
	return "empty"


## 起手意图 → 画布指针模式。
static func classify_press(start_kind: String) -> String:
	match start_kind:
		"port":
			return MODE_LINK
		"component":
			return MODE_DRAG
		"wire":
			return MODE_WIRE
		_:
			return MODE_EMPTY


## 单指是点击还是拖动、双指是否进入画布手势。
static func classify_pointer(start_kind: String, touch_count: int, moved: bool) -> String:
	if touch_count >= 2:
		return MODE_CANVAS
	match start_kind:
		"port":
			return MODE_LINK
		"component":
			return MODE_DRAG if moved else MODE_TAP
		"wire":
			return MODE_WIRE
		_:
			return MODE_NONE


# ---------------------------------------------------------------------------
# 状态查询
# ---------------------------------------------------------------------------

func has_pointer() -> bool:
	return _pointer_down


func get_pointer_source() -> String:
	return _pointer_source


func get_active_touch_count() -> int:
	return _touches.size()


## 该触摸索引是否已登记（按下发生在画布内）。
## 画布用它区分「首次按下」（可被画布外过滤）与「已登记的拖动/抬起」
## （即使移出画布也要继续上报，避免索引残留误判为第二指）。
func is_touch_tracked(index: int) -> bool:
	return _touches.has(index)


func is_gesture_active() -> bool:
	return _gesture_active


func get_start_kind() -> String:
	return _start_kind


## 画布在起手命中后回填意图，供 release 时判定点击 / 拖动。
func set_start_intent(kind: String) -> void:
	_start_kind = kind


func reset() -> void:
	_pointer_down = false
	_pointer_source = ""
	_pointer_moved = false
	_start_kind = "empty"
	_touch_index = -1
	_touches.clear()
	_gesture_active = false
	_gesture_center = Vector2.ZERO
	_gesture_distance = 0.0


# ---------------------------------------------------------------------------
# 鼠标
# ---------------------------------------------------------------------------

## 只处理左键；滚轮/中键/右键平移缩放仍由画布处理。
func handle_mouse_button(event: InputEventMouseButton) -> Array:
	var actions: Array = []
	if event.button_index != MOUSE_BUTTON_LEFT or event.device == EMULATED_DEVICE_ID:
		return actions
	if event.pressed:
		if _pointer_down:
			return actions
		_pointer_down = true
		_pointer_source = "mouse"
		_press_position = event.position
		_pointer_moved = false
		actions.append(_action("press", event.position, "mouse"))
		return actions
	if not _pointer_down or _pointer_source != "mouse":
		return actions
	_pointer_down = false
	_pointer_source = ""
	actions.append(_action("release", event.position, "mouse"))
	return actions


func handle_mouse_motion(event: InputEventMouseMotion) -> Array:
	if event.device == EMULATED_DEVICE_ID:
		return []
	if not _pointer_down or _pointer_source != "mouse":
		return []
	_update_moved(event.position)
	return [_action("move", event.position, "mouse")]


# ---------------------------------------------------------------------------
# 触摸
# ---------------------------------------------------------------------------

## `local_position` 已由画布换算到画布局部坐标。
func handle_touch_event(event: InputEvent, local_position: Vector2) -> Array:
	if event is InputEventScreenTouch:
		if event.pressed:
			return _touch_pressed(event.index, local_position)
		return _touch_released(event.index, local_position)
	if event is InputEventScreenDrag:
		return _touch_dragged(event.index, local_position)
	return []


func _touch_pressed(index: int, position: Vector2) -> Array:
	var actions: Array = []
	_touches[index] = position
	var count: int = _touches.size()
	if count == 1:
		if _pointer_down and _pointer_source == "mouse":
			actions.append(_cancel("touch_takes_over"))
		_pointer_down = true
		_pointer_source = "touch"
		_touch_index = index
		_press_position = position
		_pointer_moved = false
		actions.append(_action("press", position, "touch"))
	elif count == 2:
		# 双指手势开始：先取消单指连线预览/拖动（AC-002-6）。
		if _pointer_down and _pointer_source == "touch":
			actions.append(_cancel("multi_touch"))
		_pointer_down = false
		_pointer_source = ""
		_gesture_active = true
		_gesture_center = _touches_center()
		_gesture_distance = _touches_distance()
		actions.append({
			"type": "gesture_begin",
			"center": _gesture_center,
			"distance": _gesture_distance,
			"source": "touch",
		})
	return actions


func _touch_released(index: int, position: Vector2) -> Array:
	if not _touches.has(index):
		return []
	_touches.erase(index)
	var actions: Array = []
	if _gesture_active:
		if _touches.size() < 2:
			_gesture_active = false
			_gesture_center = Vector2.ZERO
			_gesture_distance = 0.0
			_pointer_down = false
			_pointer_source = ""
			_touch_index = -1
			actions.append({"type": "gesture_end", "source": "touch"})
		return actions
	if index != _touch_index:
		return actions
	_pointer_down = false
	_pointer_source = ""
	_touch_index = -1
	actions.append(_action("release", position, "touch"))
	return actions


func _touch_dragged(index: int, position: Vector2) -> Array:
	if not _touches.has(index):
		return []
	_touches[index] = position
	if _gesture_active:
		if _touches.size() < 2 or _gesture_distance <= 0.001:
			return []
		var center: Vector2 = _touches_center()
		var distance: float = _touches_distance()
		var factor: float = clampf(distance / _gesture_distance, ZOOM_FACTOR_MIN, ZOOM_FACTOR_MAX)
		var action: Dictionary = {
			"type": "gesture_update",
			"center": center,
			"distance": distance,
			"pan": center - _gesture_center,
			"zoom_factor": factor,
			"source": "touch",
		}
		_gesture_center = center
		_gesture_distance = distance
		return [action]
	if not _pointer_down or _pointer_source != "touch" or index != _touch_index:
		return []
	_update_moved(position)
	return [_action("move", position, "touch")]


# ---------------------------------------------------------------------------
# 内部
# ---------------------------------------------------------------------------

func _action(action_type: String, position: Vector2, source: String) -> Dictionary:
	var action: Dictionary = {
		"type": action_type,
		"position": position,
		"source": source,
	}
	if action_type == "release":
		action["gesture"] = classify_pointer(_start_kind, 1, _pointer_moved)
	return action


func _cancel(reason: String) -> Dictionary:
	var action: Dictionary = {"type": "cancel", "reason": reason, "source": _pointer_source}
	return action


func _update_moved(position: Vector2) -> void:
	if _press_position.distance_to(position) > TAP_SLOP:
		_pointer_moved = true


func _touches_center() -> Vector2:
	var total: Vector2 = Vector2.ZERO
	for index in _touches:
		total += _touches[index]
	return total / float(maxi(_touches.size(), 1))


func _touches_distance() -> float:
	if _touches.size() < 2:
		return 0.0
	var points: Array = _touches.values()
	return Vector2(points[0]).distance_to(Vector2(points[1]))
