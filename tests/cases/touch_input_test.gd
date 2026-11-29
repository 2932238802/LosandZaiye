extends "res://tests/test_case.gd"

## 触屏手势与移动端适配用例（T-006 / CR-001 / R-002、R-005）。
## 覆盖 headless 可测部分：
## - 鼠标与触摸归一为同一套指针动作（AC-002-6）。
## - 单指拖/点击、双指手势分类与「双指开始取消单指动作」。
## - 起手命中优先级：端口 > 元件体 > 导线（03-design §5）。
## - 缩放后端口屏幕热区仍 ≥ 24px（AC-002-7）。
## - 画布端口优先起手、拖动元件、双指取消回位（AC-002-6）。
## - 切后台自动存档 / 恢复复用 SaveManager 与 AppState 格式（AC-005-5）。
## - 16:9 / 20:9 安全区矩形计算（AC-005-3）。
## 真机触屏手感、Android 安装启动与刘海实机观感仍需 T-011 / UAT。

const CanvasScene: PackedScene = preload("res://scenes/editor/canvas.tscn")
const InputRouterScript = preload("res://scripts/editor/input_router.gd")
const SafeAreaScript = preload("res://scripts/ui/safe_area.gd")
const AppStateScript = preload("res://scripts/autoload/app_state.gd")
const ProgressScript = preload("res://scripts/persistence/progress.gd")


func _new_canvas():
	var canvas = CanvasScene.instantiate()
	canvas.ensure_ready()
	return canvas


func _mouse_button(position: Vector2, pressed: bool, device: int = 0) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = position
	event.device = device
	return event


func _mouse_motion(position: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.device = 0
	return event


func _touch(index: int, position: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	return event


func _touch_drag(index: int, position: Vector2) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	return event


func _action_types(actions: Array) -> Array:
	var types: Array = []
	for action in actions:
		types.append(String(action.get("type", "")))
	return types


func _cleanup_dir(dir_path: String) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir != null:
		for file_name in dir.get_files():
			dir.remove(file_name)
	DirAccess.remove_absolute(dir_path)


# ---------------------------------------------------------------------------
# 输入归一与手势分类
# ---------------------------------------------------------------------------

func test_mouse_and_touch_share_pointer_actions() -> void:
	var router = InputRouterScript.new()
	router.set_start_intent("component")

	var mouse_actions: Array = router.handle_mouse_button(_mouse_button(Vector2(10, 20), true))
	assert_eq(_action_types(mouse_actions), ["press"], "鼠标按下归一为 press")
	assert_eq(String(mouse_actions[0]["source"]), "mouse", "鼠标动作来源为 mouse")
	assert_eq(_action_types(router.handle_mouse_motion(_mouse_motion(Vector2(30, 20)))), ["move"], "鼠标移动归一为 move")
	var mouse_release: Array = router.handle_mouse_button(_mouse_button(Vector2(30, 20), false))
	assert_eq(_action_types(mouse_release), ["release"], "鼠标抬起归一为 release")
	assert_eq(String(mouse_release[0]["gesture"]), InputRouterScript.MODE_DRAG, "移动超过阈值判为拖动")

	router.reset()
	router.set_start_intent("component")
	var touch_press: Array = router.handle_touch_event(_touch(0, Vector2(10, 20), true), Vector2(10, 20))
	assert_eq(_action_types(touch_press), ["press"], "触摸按下归一为 press")
	assert_eq(String(touch_press[0]["source"]), "touch", "触摸动作来源为 touch")
	assert_eq(
		_action_types(router.handle_touch_event(_touch_drag(0, Vector2(30, 20)), Vector2(30, 20))),
		["move"],
		"触摸拖动归一为 move"
	)
	var touch_release: Array = router.handle_touch_event(_touch(0, Vector2(30, 20), false), Vector2(30, 20))
	assert_eq(_action_types(touch_release), ["release"], "触摸抬起归一为 release")
	assert_eq(String(touch_release[0]["gesture"]), InputRouterScript.MODE_DRAG, "触摸拖动同样判为拖动")
	done()


func test_emulated_mouse_is_ignored_while_raw_touch_is_handled() -> void:
	var router = InputRouterScript.new()
	assert_eq(router.handle_mouse_button(_mouse_button(Vector2(5, 5), true, -1)).size(), 0, "触摸模拟的鼠标事件被忽略")
	assert_false(router.has_pointer(), "忽略后不进入按下状态")
	router.handle_touch_event(_touch(0, Vector2(5, 5), true), Vector2(5, 5))
	assert_true(router.has_pointer(), "原始触摸事件正常驱动指针")
	assert_eq(String(router.get_pointer_source()), "touch", "来源记录为 touch")
	done()


func test_three_way_gesture_classification() -> void:
	assert_eq(InputRouterScript.classify_pointer("component", 1, false), InputRouterScript.MODE_TAP, "单指未移动=点击")
	assert_eq(InputRouterScript.classify_pointer("component", 1, true), InputRouterScript.MODE_DRAG, "单指移动=拖元件")
	assert_eq(InputRouterScript.classify_pointer("port", 1, true), InputRouterScript.MODE_LINK, "端口起手=拖线")
	assert_eq(InputRouterScript.classify_pointer("wire", 1, false), InputRouterScript.MODE_WIRE, "导线起手=选择导线")
	assert_eq(InputRouterScript.classify_pointer("component", 2, true), InputRouterScript.MODE_CANVAS, "双指=画布手势")
	assert_eq(InputRouterScript.classify_press("port"), InputRouterScript.MODE_LINK, "端口起手映射为拖线")
	assert_eq(InputRouterScript.classify_press("component"), InputRouterScript.MODE_DRAG, "元件起手映射为拖动")
	assert_eq(InputRouterScript.classify_press(""), InputRouterScript.MODE_EMPTY, "空白起手映射为空白")
	done()


func test_press_priority_port_component_wire() -> void:
	assert_eq(InputRouterScript.press_priority(true, true, true), "port", "端口优先于元件与导线")
	assert_eq(InputRouterScript.press_priority(false, true, true), "component", "无端口时元件优先于导线")
	assert_eq(InputRouterScript.press_priority(false, false, true), "wire", "无元件时命中导线")
	assert_eq(InputRouterScript.press_priority(false, false, false), "empty", "都未命中为空白")
	done()


func test_tap_vs_drag_threshold_through_router() -> void:
	var router = InputRouterScript.new()
	router.set_start_intent("component")
	router.handle_touch_event(_touch(0, Vector2(10, 10), true), Vector2(10, 10))
	router.handle_touch_event(_touch_drag(0, Vector2(13, 13)), Vector2(13, 13))
	var tap_release: Array = router.handle_touch_event(_touch(0, Vector2(13, 13), false), Vector2(13, 13))
	assert_eq(String(tap_release[0]["gesture"]), InputRouterScript.MODE_TAP, "位移小于阈值仍判点击")

	router.reset()
	router.set_start_intent("component")
	router.handle_touch_event(_touch(0, Vector2(10, 10), true), Vector2(10, 10))
	router.handle_touch_event(_touch_drag(0, Vector2(40, 10)), Vector2(40, 10))
	var drag_release: Array = router.handle_touch_event(_touch(0, Vector2(40, 10), false), Vector2(40, 10))
	assert_eq(String(drag_release[0]["gesture"]), InputRouterScript.MODE_DRAG, "位移超过阈值判拖动")
	done()


func test_two_finger_gesture_cancels_single_pointer() -> void:
	var router = InputRouterScript.new()
	router.set_start_intent("port")
	var press: Array = router.handle_touch_event(_touch(0, Vector2(100, 100), true), Vector2(100, 100))
	assert_eq(_action_types(press), ["press"], "单指起手")
	assert_eq(
		_action_types(router.handle_touch_event(_touch_drag(0, Vector2(110, 100)), Vector2(110, 100))),
		["move"],
		"单指拖动"
	)

	var second: Array = router.handle_touch_event(_touch(1, Vector2(200, 100), true), Vector2(200, 100))
	assert_eq(_action_types(second), ["cancel", "gesture_begin"], "第二指按下先取消单指动作再开始手势")
	assert_eq(String(second[0]["reason"]), "multi_touch", "取消原因标记为多点触摸")
	assert_true(router.is_gesture_active(), "进入双指手势")
	assert_false(router.has_pointer(), "双指手势期间不再有单指指针")

	# 第二指按下时两指距离 90；再各向外拖动后距离 130，中心右移 10。
	router.handle_touch_event(_touch_drag(0, Vector2(90, 100)), Vector2(90, 100))
	var gesture: Array = router.handle_touch_event(_touch_drag(1, Vector2(220, 100)), Vector2(220, 100))
	assert_eq(_action_types(gesture), ["gesture_update"], "双指拖动产生手势更新")
	assert_true(absf(float(gesture[0]["zoom_factor"]) - 130.0 / 110.0) < 0.001, "距离比换算缩放因子")
	assert_true(absf(Vector2(gesture[0]["pan"]).x - 10.0) < 0.001, "中心位移换算平移")

	var end: Array = router.handle_touch_event(_touch(1, Vector2(220, 100), false), Vector2(220, 100))
	assert_eq(_action_types(end), ["gesture_end"], "剩余一指时结束手势")
	assert_eq(
		router.handle_touch_event(_touch(0, Vector2(90, 100), false), Vector2(90, 100)).size(),
		0,
		"手势结束后剩余手指抬起不再触发单指动作"
	)
	done()


# ---------------------------------------------------------------------------
# 端口热区
# ---------------------------------------------------------------------------

func test_port_hotzone_stays_24px_after_zoom() -> void:
	assert_eq(InputRouterScript.port_hotzone_world_size(1.0), 24.0, "1x 世界热区 24px")
	assert_eq(InputRouterScript.port_hotzone_screen_size(1.0), 24.0, "1x 屏幕热区 24px")
	assert_true(InputRouterScript.port_hotzone_screen_size(0.5) >= 23.999, "0.5x 屏幕热区不小于 24px")
	assert_eq(InputRouterScript.port_hotzone_world_size(0.5), 48.0, "0.5x 世界热区放大到 48px")
	assert_true(InputRouterScript.port_hotzone_screen_size(2.0) >= 23.999, "2x 屏幕热区不小于 24px")
	assert_eq(InputRouterScript.port_hotzone_screen_size(2.0), 48.0, "2x 屏幕热区为 48px")
	done()


# ---------------------------------------------------------------------------
# 画布集成（headless，不依赖场景树）
# ---------------------------------------------------------------------------

func test_canvas_port_priority_and_component_drag() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var view: Variant = canvas.get_component_view(switch_id)
	var port_world: Vector2 = view.position + view.get_port_position("out")

	# 起手点在元件体内、同时在端口 24px 热区内：端口优先，不应拖动元件。
	canvas.apply_pointer_action({"type": "press", "position": port_world - Vector2(8, 0)})
	canvas.apply_pointer_action({"type": "move", "position": port_world + Vector2(56, 0)})
	canvas.apply_pointer_action({"type": "release", "position": port_world + Vector2(56, 0), "gesture": "wire_drag"})
	var data: Variant = canvas.get_graph().get_component(switch_id)
	assert_eq(data["pos"], Vector2i(2, 2), "端口优先起手，元件不被拖动")
	assert_eq(canvas.get_wire_count(), 0, "拖到空白取消连线")

	# 在元件体中心起手（离端口 32px）则拖动元件。
	canvas.apply_pointer_action({"type": "press", "position": view.position + Vector2(32, 32)})
	canvas.apply_pointer_action({"type": "move", "position": view.position + Vector2(96, 32)})
	canvas.apply_pointer_action({"type": "release", "position": view.position + Vector2(96, 32), "gesture": "component_drag"})
	var moved: Variant = canvas.get_graph().get_component(switch_id)
	assert_eq(moved["pos"], Vector2i(4, 2), "元件体起手拖动到新格")
	canvas.free()
	done()


func test_canvas_zoom_scaled_port_hotzone_drives_wire() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	canvas.set_zoom(0.5)
	var out_world: Vector2 = canvas.get_port_world_position(switch_id, "out")
	var in_world: Vector2 = canvas.get_port_world_position(lamp_id, "in")
	var out_local: Vector2 = out_world * 0.5
	var in_local: Vector2 = in_world * 0.5
	assert_true(out_local.distance_to(in_world * 0.5) > 0.0, "0.5x 下端口屏幕坐标可换算")

	canvas.apply_pointer_action({"type": "press", "position": out_local})
	canvas.apply_pointer_action({"type": "move", "position": in_local})
	canvas.apply_pointer_action({"type": "release", "position": in_local, "gesture": "wire_drag"})
	assert_eq(canvas.get_wire_count(), 1, "0.5x 下端口热区仍可点中并完成连线")
	canvas.free()
	done()


func test_canvas_gesture_cancel_restores_preview_and_drag() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var view: Variant = canvas.get_component_view(switch_id)
	var port_world: Vector2 = view.position + view.get_port_position("out")

	# 连线预览被双指手势取消。
	canvas.apply_pointer_action({"type": "press", "position": port_world})
	canvas.apply_pointer_action({"type": "cancel", "reason": "multi_touch"})
	canvas.apply_pointer_action({"type": "release", "position": port_world, "gesture": "wire_drag"})
	assert_eq(canvas.get_wire_count(), 0, "双指取消后松手不会补连线")
	assert_true(canvas.get_last_message().contains("取消"), "取消有可读提示")

	# 拖动中的元件被双指手势取消时回到起手格。
	canvas.apply_pointer_action({"type": "press", "position": view.position + Vector2(32, 32)})
	canvas.apply_pointer_action({"type": "move", "position": view.position + Vector2(96, 32)})
	canvas.apply_pointer_action({"type": "cancel", "reason": "multi_touch"})
	var data: Variant = canvas.get_graph().get_component(switch_id)
	assert_eq(data["pos"], Vector2i(2, 2), "双指取消后元件回到起手格")
	canvas.free()
	done()


# ---------------------------------------------------------------------------
# 切后台存档（AC-005-5）
# ---------------------------------------------------------------------------

func test_pause_save_and_restore_canvas() -> void:
	var autosave_dir: String = "user://test_t006_autosave_%d" % Time.get_ticks_usec()
	var canvas = _new_canvas()
	canvas.set_autosave_dir(autosave_dir)
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	assert_true(bool(canvas.connect_ports(switch_id, "out", lamp_id, "in")["ok"]), "测试图连线成功")

	var result: Dictionary = canvas.save_on_app_pause(false)
	assert_true(bool(result["ok"]), "切后台自动存档成功")
	assert_eq(String(result["progress"]), "skipped", "测试隔离进度文件时跳过进度写入")
	assert_true(FileAccess.file_exists(autosave_dir.path_join("canvas.json")), "自动存档使用电路文档格式落盘")

	var restored = _new_canvas()
	restored.set_autosave_dir(autosave_dir)
	assert_true(restored.restore_autosave(), "可从自动存档恢复")
	assert_eq(restored.get_graph().get_component_count(), 2, "恢复后元件数量一致")
	assert_eq(restored.get_wire_count(), 1, "恢复后连线数量一致")

	canvas.free()
	restored.free()
	_cleanup_dir(autosave_dir)
	done()


func test_app_state_save_progress_uses_existing_format() -> void:
	var temp_path: String = "user://test_t006_progress_%d.json" % Time.get_ticks_usec()
	var state = AppStateScript.new()
	state.progress = ProgressScript.new(temp_path)
	assert_eq(state.save_progress(), "", "进度保存成功")
	assert_true(FileAccess.file_exists(temp_path), "进度文件已写入")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(temp_path))
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "进度文件是 JSON 对象")
	assert_eq(int(parsed.get("schema_version", 0)), 1, "复用现有进度 schema_version")
	state.free()
	DirAccess.remove_absolute(temp_path)
	done()


# ---------------------------------------------------------------------------
# 安全区（AC-005-3）
# ---------------------------------------------------------------------------

func test_safe_area_16_9_and_20_9() -> void:
	var full: Rect2 = SafeAreaScript.compute_safe_rect(Vector2(960, 540), {})
	assert_eq(full, Rect2(0, 0, 960, 540), "16:9 无刘海时全屏可用")

	var wide: Rect2 = SafeAreaScript.compute_safe_rect(
		Vector2(2400, 1080), {"left": 96, "right": 96, "top": 0, "bottom": 0}
	)
	assert_eq(wide.position, Vector2(96, 0), "20:9 横屏左侧避让刘海")
	assert_eq(wide.size, Vector2(2208, 1080), "20:9 安全区宽度扣除两侧")
	assert_true(wide.size.x > 0.0 and wide.size.y > 0.0, "20:9 安全区尺寸有效")

	var rounded: Rect2 = SafeAreaScript.compute_safe_rect(
		Vector2(960, 540), {"left": 48, "top": 24, "right": 48, "bottom": 24}
	)
	assert_eq(rounded, Rect2(48, 24, 864, 492), "四角圆角时四边同时内缩")

	var insets: Dictionary = SafeAreaScript.insets_from_safe_rect(
		Vector2(2400, 1080), Rect2(96, 0, 2208, 1080)
	)
	assert_eq(int(insets["left"]), 96, "安全区换算左内边距")
	assert_eq(int(insets["right"]), 96, "安全区换算右内边距")
	assert_eq(int(insets["top"]), 0, "安全区换算上内边距")
	assert_eq(int(insets["bottom"]), 0, "安全区换算下内边距")
	done()


func test_safe_area_rejects_invalid_and_oversized_insets() -> void:
	var oversized: Rect2 = SafeAreaScript.compute_safe_rect(
		Vector2(100, 50), {"left": 200, "right": 200, "top": 100, "bottom": 100}
	)
	assert_eq(oversized.position, Vector2(100, 50), "过大 insets 被钳制到视口边缘")
	assert_eq(oversized.size, Vector2(0, 0), "过大 insets 不产生负尺寸")
	var sanitized: Dictionary = SafeAreaScript.sanitize_insets(
		{"left": -10, "top": NAN, "right": "bad", "bottom": INF}
	)
	assert_eq(sanitized, {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}, "非法 insets 一律归零")
	done()
