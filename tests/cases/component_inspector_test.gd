extends "res://tests/test_case.gd"

## T-035 元件详情工作台用例（CR-001 / R-002 AC-002-18/19、R-004 AC-004-7、R-006 AC-006-7）。
## 覆盖 headless 可测部分：
## - 选中元件显示详情栏，点空白/选导线/Esc 隐藏（AC-002-18）。
## - 备注保存记一步撤销、存档/作品码 round-trip、超长/控制字符拒绝、旧档兼容（AC-004-7）。
## - 四向旋转端口坐标、导线端点重路由、命中热区、节点/标签不整体旋转、撤销/重做、载入恢复（AC-002-19）。
## - 右上角齿轮菜单四项存在/可触发/不遮挡 Help/Back/详情栏，Esc 关闭（AC-006-7/8）。
## 视觉观感与真机触屏由 UAT 截图与人工验证补充。

const CanvasScene: PackedScene = preload("res://scenes/editor/canvas.tscn")
const LevelPlayScene: PackedScene = preload("res://scenes/levels/level_play.tscn")
const SaveManagerScript = preload("res://scripts/persistence/save_manager.gd")
const CircuitGraphScript = preload("res://scripts/core/circuit_graph.gd")
const CodecScript = preload("res://scripts/persistence/codec.gd")
const ComponentInspectorScript = preload("res://scripts/editor/component_inspector.gd")

var _temp_dirs: Array[String] = []


func _new_canvas():
	var canvas = CanvasScene.instantiate()
	canvas.ensure_ready()
	return canvas


func _wire_id_by_from(canvas, component_id: String) -> String:
	for wire in canvas.get_graph().get_wires():
		if wire.from_component == component_id:
			return wire.id
	return ""


func _key_event(keycode: int, shift: bool = false, ctrl: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	return event


func _press_touch(position: Vector2) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = position
	event.pressed = true
	return event


## 按锚点+offset 换算控件在父级尺寸下的矩形（脱离场景树断言用）。
static func _effective_rect(control: Control, parent_size: Vector2) -> Rect2:
	var left: float = control.anchor_left * parent_size.x + control.offset_left
	var top: float = control.anchor_top * parent_size.y + control.offset_top
	var right: float = control.anchor_right * parent_size.x + control.offset_right
	var bottom: float = control.anchor_bottom * parent_size.y + control.offset_bottom
	return Rect2(Vector2(left, top), Vector2(right - left, bottom - top))


func _is_orthogonal(points: PackedVector2Array) -> bool:
	for index in range(1, points.size()):
		if not (
			is_equal_approx(points[index - 1].x, points[index].x)
			or is_equal_approx(points[index - 1].y, points[index].y)
		):
			return false
	return true


# ---------------------------------------------------------------------------
# 详情栏显示/隐藏（AC-002-18）
# ---------------------------------------------------------------------------

func test_select_component_shows_inspector_and_blank_wire_or_escape_hides() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)

	var inspector = canvas.get_inspector()
	assert_true(inspector != null, "画布挂载详情栏")
	if inspector == null:
		canvas.free()
		done()
		return
	assert_false(canvas.is_inspector_visible(), "初始不显示详情栏")

	canvas.select_component(switch_id)
	assert_true(canvas.is_inspector_visible(), "选中元件显示详情栏")
	assert_eq(inspector.get_component_id(), switch_id, "详情栏显示选中元件")
	assert_true(inspector.get_id_text().contains(switch_id), "显示只读 ID")
	assert_true(inspector.get_type_text().contains("输入开关"), "显示类型")
	assert_eq(inspector.get_position_text(), "(2, 2)", "显示网格位置")
	assert_true(inspector.get_ports_text().contains("out(出)"), "显示端口")
	assert_eq(inspector.get_state_text(), "关", "显示开关状态")

	# 点空白：清除选中并隐藏详情栏。
	canvas.apply_pointer_action({"type": "press", "position": Vector2(420, 420)})
	canvas.apply_pointer_action({"type": "release", "position": Vector2(420, 420), "gesture": "tap"})
	assert_false(canvas.is_inspector_visible(), "点空白隐藏详情栏")
	assert_true(canvas.get_selection().is_empty(), "点空白清除选中")

	# 选导线：隐藏详情栏。
	canvas.select_component(switch_id)
	assert_true(canvas.is_inspector_visible(), "重新选中显示")
	canvas.select_wire(wire_id)
	assert_false(canvas.is_inspector_visible(), "选导线隐藏详情栏")

	# Esc：隐藏详情栏并取消选中。
	canvas.select_component(switch_id)
	assert_true(canvas.is_inspector_visible(), "再次选中显示")
	canvas._handle_key(_key_event(KEY_ESCAPE))
	assert_false(canvas.is_inspector_visible(), "Esc 隐藏详情栏")
	assert_true(canvas.get_selection().is_empty(), "Esc 取消选中")

	# 触摸落在详情栏内不交给画布（不抢选择）。
	canvas.select_component(switch_id)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.index = 0
	assert_false(
		canvas.should_handle_touch(touch, canvas.get_inspector_rect().get_center()),
		"详情栏内首次触摸由控件处理，画布不重复消费"
	)
	assert_true(canvas.get_selection().is_component(), "详情栏触摸不清空选择")
	canvas.free()
	done()


func test_inspector_shows_switch_state_and_switch_toggle_refresh() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()
	assert_eq(inspector.get_state_text(), "关", "未开时显示关")
	canvas.toggle_component_state(switch_id)
	assert_eq(inspector.get_state_text(), "开", "开关切换后详情栏刷新")
	canvas.free()
	done()


func test_inspector_floats_below_top_bar_and_blocks_touch() -> void:
	var canvas = _new_canvas()
	assert_true(canvas.get_node_or_null("FitButton") == null, "画布不再有 Fit 箭头")
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector_rect: Rect2 = canvas.get_inspector_rect()
	assert_eq(inspector_rect.size.x, 200.0, "详情栏宽约 200px")
	assert_true(inspector_rect.position.y >= 56.0, "详情栏从顶栏下方开始，不遮系统按钮")
	assert_true(inspector_rect.end.x <= 948.5, "详情栏右侧留 12px 安全边")
	var point: Vector2 = inspector_rect.get_center()
	assert_false(
		canvas.should_handle_touch(_press_touch(point), point),
		"详情栏区域触摸不穿透画布"
	)
	canvas.clear_selection()
	assert_true(canvas.should_handle_touch(_press_touch(point), point), "关闭详情栏后画布恢复处理")
	canvas.free()
	done()


func test_menu_fit_item_replaces_corner_button() -> void:
	var scene: Node = LevelPlayScene.instantiate()
	scene.ensure_ready()
	var canvas = scene.get_node_or_null("Canvas")
	assert_true(canvas != null, "关卡场景挂载画布")
	if canvas == null:
		scene.free()
		done()
		return
	canvas.ensure_ready()
	assert_true(canvas.get_node_or_null("FitButton") == null, "画布右上角无 Fit 箭头")
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	assert_true(canvas.is_inspector_visible(), "详情栏打开")

	scene.open_settings_menu()
	assert_true(scene.is_settings_menu_visible(), "齿轮菜单打开")
	var fit_item := scene.get_node_or_null("SettingsMenu/MenuMargin/MenuList/MenuFitButton") as Button
	assert_true(fit_item != null, "菜单包含适应内容项")
	if fit_item == null:
		scene.free()
		done()
		return
	assert_eq(fit_item.text, "适应内容", "菜单项文案")
	canvas.set_pan(Vector2(9000, 9000))
	fit_item.pressed.emit()
	assert_true(canvas.get_pan() != Vector2(9000, 9000), "菜单项触发适应内容")
	assert_false(scene.is_settings_menu_visible(), "触发后菜单收起")
	assert_true(canvas.is_inspector_visible(), "收起菜单不关闭详情栏")
	scene.free()
	done()


func test_escape_commits_pending_note_before_hiding() -> void:
	var scene: Node = LevelPlayScene.instantiate()
	scene.ensure_ready()
	var canvas = scene.get_node_or_null("Canvas")
	assert_true(canvas != null, "关卡场景挂载画布")
	if canvas == null:
		scene.free()
		done()
		return
	canvas.ensure_ready()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()
	inspector.get_note_edit().text = "Esc 保存"

	assert_true(scene.handle_escape(), "Esc 关闭详情栏")
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "Esc 保存", "Esc 前提交未失焦备注")
	assert_false(canvas.is_inspector_visible(), "Esc 后详情栏隐藏")

	# _input 路径同样先提交。
	canvas.select_component(switch_id)
	inspector.get_note_edit().text = "Esc input"
	scene.call("_input", _key_event(KEY_ESCAPE))
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "Esc input", "_input Esc 先提交备注")

	# 关闭 × 路径同样先提交。
	canvas.select_component(switch_id)
	inspector.get_note_edit().text = "关闭 ×"
	inspector.get_close_button().pressed.emit()
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "关闭 ×", "关闭 × 先提交备注")
	assert_false(canvas.is_inspector_visible(), "关闭 × 隐藏详情栏")
	scene.free()
	done()


# ---------------------------------------------------------------------------
# 备注（AC-004-7 / AC-002-18）
# ---------------------------------------------------------------------------

func test_inspector_note_saves_one_undo_and_round_trips() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()
	var note_edit: LineEdit = inspector.get_note_edit()
	assert_true(note_edit != null, "详情栏有备注输入框")
	if note_edit == null:
		canvas.free()
		done()
		return
	assert_eq(note_edit.max_length, 40, "备注输入框限制 40 字")

	var undo_before: int = canvas.get_undo_count()
	note_edit.text = "主开关"
	inspector.commit_note()
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "主开关", "失焦/回车写入模型")
	assert_eq(canvas.get_undo_count(), undo_before + 1, "一次保存记一步撤销")
	assert_eq(inspector.get_note_error_text(), "", "合法备注无错误提示")

	# 重复保存相同备注不产生多余撤销步。
	inspector.commit_note()
	assert_eq(canvas.get_undo_count(), undo_before + 1, "相同备注不重复记撤销")

	# 超长/控制字符经画布接口被拒绝，模型保持原值。
	assert_false(canvas.set_component_note(switch_id, "a".repeat(41)), "超长备注被拒绝")
	assert_true(canvas.get_last_message().contains("最大长度"), "拒绝原因可见")
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "主开关", "拒绝后原备注不变")
	assert_false(canvas.set_component_note(switch_id, "bad\nnote"), "控制字符被拒绝")
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "主开关", "控制字符拒绝后原备注不变")

	# 本地存档 round-trip（备注 + 旋转）。
	assert_true(canvas.rotate_component(switch_id, 2), "旋转 180° 供存档验证")
	var dir: String = _make_temp_dir("inspector_save")
	var manager = SaveManagerScript.new(dir)
	var save_result: Dictionary = manager.save(canvas.get_graph())
	assert_true(bool(save_result.get("ok", false)), "含备注/旋转的电路可保存")
	if bool(save_result.get("ok", false)):
		var loaded: Dictionary = manager.load_doc(String(save_result["save_id"]))
		assert_true(bool(loaded.get("ok", false)), "含备注/旋转的存档可读取")
		if bool(loaded.get("ok", false)):
			assert_eq(loaded["doc"].get_component(switch_id)["note"], "主开关", "存档保留备注")
			assert_eq(int(loaded["doc"].get_component(switch_id)["rotation"]), 180, "存档保留旋转")

	# 旧档无 note 字段默认空。
	var legacy: Dictionary = {
		"schema_version": 1,
		"kind": "circuit",
		"id": "legacy",
		"name": "旧档",
		"author": "",
		"created_at": "",
		"updated_at": "",
		"components": [
			{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}},
		],
		"wires": [],
	}
	assert_eq(loaded_graph_from(legacy), "", "旧档无 note 可读取")
	canvas.free()
	_cleanup_temp_dirs()
	done()


func loaded_graph_from(data: Dictionary) -> String:
	var graph = CircuitGraphScript.new()
	return graph.from_dict(data)


func test_note_not_written_back_on_hide_but_saved_on_focus_exit() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()
	inspector.get_note_edit().text = "未提交"
	# 隐藏详情栏本身不回写备注（T-035 返工 P1）。
	canvas.select_wire(wire_id)
	assert_false(canvas.is_inspector_visible(), "选导线后详情栏隐藏")
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "", "隐藏详情栏不回写未提交备注")

	# 只有失焦且当前仍显示同一元件时才保存。
	canvas.select_component(switch_id)
	inspector.get_note_edit().text = "失焦保存"
	inspector.call("_on_note_focus_exited")
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "失焦保存", "失焦保存当前元件备注")
	canvas.select_wire(wire_id)
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "失焦保存", "再次隐藏不重复写回")
	canvas.free()
	done()


func test_note_undo_redo_does_not_rewrite_and_stacks_intact() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()
	inspector.get_note_edit().text = "hello"
	inspector.commit_note()
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "hello", "提交备注")
	var undo_before: int = canvas.get_undo_count()
	assert_true(undo_before >= 2, "备注保存进入撤销栈")

	# 真实 Ctrl+Z：备注回到空，详情栏隐藏且不再把旧文本写回。
	canvas._handle_key(_key_event(KEY_Z, false, true))
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "", "Ctrl+Z 撤销备注为空")
	assert_false(canvas.is_inspector_visible(), "撤销后详情栏隐藏")
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "", "隐藏不再写回旧备注")
	assert_eq(canvas.get_undo_count(), undo_before - 1, "撤销栈未清空")
	assert_true(canvas.get_redo_count() >= 1, "撤销后重做栈保留")

	# 真实 Ctrl+Y：备注恢复 hello。
	canvas._handle_key(_key_event(KEY_Y, false, true))
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "hello", "Ctrl+Y 重做恢复备注")
	assert_eq(canvas.get_undo_count(), undo_before, "重做后撤销栈恢复")
	canvas.free()
	done()


func test_note_load_graph_does_not_write_back_pending_text() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()
	inspector.get_note_edit().text = "旧详情栏文本"
	# 模拟重置/整图载入：干净快照不含备注，旧文本不得写回。
	var clean = CircuitGraphScript.new("canvas", "未命名", "")
	assert_eq(clean.add_component(switch_id, "input_switch", Vector2i(2, 2)), "", "构造干净图")
	assert_eq(canvas.load_graph(clean.to_dict()), "", "载入干净图")
	assert_false(canvas.is_inspector_visible(), "载入后详情栏隐藏")
	assert_eq(canvas.get_graph().get_component(switch_id)["note"], "", "整图载入不写回旧备注")
	canvas.free()
	done()


## 名称（AC-002-22 / AC-004-8）

func test_inspector_name_edit_saves_one_undo_and_round_trips() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()
	var name_edit: LineEdit = inspector.get_name_edit()
	assert_true(name_edit != null, "详情栏有名称输入框")
	if name_edit == null:
		canvas.free()
		done()
		return
	assert_eq(name_edit.max_length, 24, "名称输入框限制 24 字")
	assert_eq(name_edit.text, "SW_1", "详情栏显示默认名称 SW_1")

	var undo_before: int = canvas.get_undo_count()
	name_edit.text = "主开关"
	inspector.commit_name()
	assert_eq(String(canvas.get_graph().get_component(switch_id)["name"]), "主开关", "失焦/回车写入名称")
	assert_eq(canvas.get_undo_count(), undo_before + 1, "一次名称保存记一步撤销")
	assert_eq(inspector.get_name_error_text(), "", "合法名称无错误提示")
	assert_eq(
		canvas.get_component_view(switch_id).get_display_name(),
		"主开关",
		"改名即时刷新元件上方小字"
	)

	# 相同名称不产生多余撤销步。
	inspector.commit_name()
	assert_eq(canvas.get_undo_count(), undo_before + 1, "相同名称不重复记撤销")

	# 超长/控制字符经画布接口被拒绝，模型保持原值。
	assert_false(canvas.set_component_name(switch_id, "a".repeat(25)), "超长名称被拒绝")
	assert_true(canvas.get_last_message().contains("最大长度"), "拒绝原因可见")
	assert_eq(String(canvas.get_graph().get_component(switch_id)["name"]), "主开关", "拒绝后原名称不变")
	assert_false(canvas.set_component_name(switch_id, "bad\nname"), "控制字符被拒绝")
	assert_eq(String(canvas.get_graph().get_component(switch_id)["name"]), "主开关", "控制字符拒绝后原名称不变")

	# 本地存档 round-trip。
	var dir: String = _make_temp_dir("inspector_name")
	var manager = SaveManagerScript.new(dir)
	var save_result: Dictionary = manager.save(canvas.get_graph())
	assert_true(bool(save_result.get("ok", false)), "含名称的电路可保存")
	if bool(save_result.get("ok", false)):
		var loaded: Dictionary = manager.load_doc(String(save_result["save_id"]))
		assert_true(bool(loaded.get("ok", false)), "含名称的存档可读取")
		if bool(loaded.get("ok", false)):
			assert_eq(String(loaded["doc"].get_component(switch_id)["name"]), "主开关", "存档保留名称")

	# 作品码 round-trip。
	var encoded: Dictionary = CodecScript.encode_doc(canvas.get_graph())
	assert_true(bool(encoded["ok"]), "含名称可生成作品码")
	var decoded: Dictionary = CodecScript.decode_doc(encoded["code"])
	assert_true(bool(decoded["ok"]), "含名称作品码可解码")
	assert_eq(String(decoded["doc"].get_component(switch_id)["name"]), "主开关", "作品码保留名称")

	# 撤销恢复默认名，视图同步。
	assert_true(canvas.undo(), "可撤销改名")
	assert_eq(String(canvas.get_graph().get_component(switch_id)["name"]), "SW_1", "撤销恢复默认名称")
	assert_eq(
		canvas.get_component_view(switch_id).get_display_name(),
		"SW_1",
		"撤销后元件小字恢复"
	)
	canvas.free()
	_cleanup_temp_dirs()
	done()


func test_name_and_note_are_independent_and_not_written_back_on_load() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()

	inspector.get_name_edit().text = "自定义名"
	inspector.commit_name()
	assert_eq(String(canvas.get_graph().get_component(switch_id)["name"]), "自定义名", "名称提交")
	assert_eq(String(canvas.get_graph().get_component(switch_id)["note"]), "", "名称不覆盖备注")

	inspector.get_note_edit().text = "备注保留"
	inspector.commit_note()
	assert_eq(String(canvas.get_graph().get_component(switch_id)["note"]), "备注保留", "备注提交")
	assert_eq(String(canvas.get_graph().get_component(switch_id)["name"]), "自定义名", "备注不覆盖名称")

	# 未提交文本在整图载入时不得写回（沿用 T-035 抑制逻辑）。
	inspector.get_name_edit().text = "未提交名称"
	inspector.get_note_edit().text = "未提交备注"
	var clean = CircuitGraphScript.new("canvas", "未命名", "")
	assert_eq(clean.add_component(switch_id, "input_switch", Vector2i(2, 2)), "", "构造干净图")
	assert_eq(canvas.load_graph(clean.to_dict()), "", "载入干净图")
	assert_false(canvas.is_inspector_visible(), "载入后详情栏隐藏")
	assert_eq(String(canvas.get_graph().get_component(switch_id)["name"]), "SW_1", "整图载入不写回未提交名称")
	assert_eq(String(canvas.get_graph().get_component(switch_id)["note"]), "", "整图载入不写回未提交备注")
	canvas.free()
	done()


func test_close_and_escape_commit_name_then_note() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()
	inspector.get_name_edit().text = "Esc 名称"
	inspector.get_note_edit().text = "Esc 备注"
	canvas.close_inspector_and_commit()
	assert_eq(String(canvas.get_graph().get_component(switch_id)["name"]), "Esc 名称", "关闭前提交名称")
	assert_eq(String(canvas.get_graph().get_component(switch_id)["note"]), "Esc 备注", "关闭前提交备注")
	assert_false(canvas.is_inspector_visible(), "关闭后详情栏隐藏")
	canvas.free()
	done()


## 软键盘安全（AC-002-23）

func test_keyboard_inset_pure_function_and_visible_rect() -> void:
	assert_eq(ComponentInspectorScript.keyboard_reserved_height(0, false), 0, "PC 无键盘预留 0")
	assert_eq(ComponentInspectorScript.keyboard_reserved_height(0, true), 280, "移动端报 0 用 280 兜底")
	assert_eq(ComponentInspectorScript.keyboard_reserved_height(300, true), 300, "移动端自定义高度直接用")
	assert_eq(ComponentInspectorScript.keyboard_reserved_height(240, false), 240, "报正值优先于平台判断")
	assert_eq(ComponentInspectorScript.keyboard_reserved_height(-1, true), 280, "无有效高度按移动端兜底")
	assert_eq(ComponentInspectorScript.keyboard_reserved_height(380, true), 380, "380 高度原样返回")
	assert_eq(ComponentInspectorScript.keyboard_reserved_height(428, true), 428, "428 高度原样返回")

	var panel := Rect2(Vector2(0, 60), Vector2(200, 472))
	assert_eq(ComponentInspectorScript.visible_content_rect(panel, 0).size.y, 472.0, "无键盘时内容全高")
	assert_eq(ComponentInspectorScript.visible_content_rect(panel, 280).size.y, 192.0, "280 键盘后可见 192")
	assert_eq(ComponentInspectorScript.visible_content_rect(panel, 300).size.y, 172.0, "300 键盘后可见 172")
	assert_eq(ComponentInspectorScript.visible_content_rect(panel, 380).size.y, 92.0, "380 键盘后可见 92")
	assert_eq(ComponentInspectorScript.visible_content_rect(panel, 428).size.y, 44.0, "428 键盘后可见 44")
	assert_eq(ComponentInspectorScript.visible_content_rect(panel, -5).size.y, 472.0, "负 inset 视为 0")
	done()


func test_keyboard_inset_applied_on_focus_and_released_on_blur() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()
	var margin := inspector.get_node_or_null("Margin") as MarginContainer
	assert_true(margin != null, "详情栏有 Margin 容器")
	var name_edit: LineEdit = inspector.get_name_edit()
	var note_edit: LineEdit = inspector.get_note_edit()

	# PC 无键盘：聚焦不改变布局（headless 无软键盘高度）。
	inspector.set_keyboard_height_override(0)
	name_edit.focus_entered.emit()
	assert_eq(inspector.get_applied_keyboard_inset(), 0, "PC 聚焦不预留键盘高度")
	assert_eq(margin.get_theme_constant("margin_bottom"), 4, "PC 聚焦不改下边距")
	name_edit.focus_exited.emit()

	# 模拟移动端键盘 300px：收缩内容区、底部上移。
	inspector.set_keyboard_height_override(300)
	name_edit.focus_entered.emit()
	assert_eq(inspector.get_applied_keyboard_inset(), 300, "聚焦名称预留键盘高度")
	assert_eq(margin.get_theme_constant("margin_bottom"), 304, "下边距 = 基础 4 + 键盘 300")
	var visible_rect: Rect2 = ComponentInspectorScript.visible_content_rect(
		canvas.get_inspector_rect(), inspector.get_applied_keyboard_inset()
	)
	assert_eq(
		visible_rect.end.y,
		canvas.get_inspector_rect().end.y - 300.0,
		"详情栏可见区域底部上移 300px"
	)
	name_edit.focus_exited.emit()
	assert_eq(inspector.get_applied_keyboard_inset(), 0, "失焦释放键盘预留")
	assert_eq(margin.get_theme_constant("margin_bottom"), 4, "失焦恢复下边距")

	# 备注输入同样生效。
	inspector.set_keyboard_height_override(280)
	note_edit.focus_entered.emit()
	assert_eq(inspector.get_applied_keyboard_inset(), 280, "聚焦备注同样预留键盘高度")
	note_edit.focus_exited.emit()
	assert_eq(inspector.get_applied_keyboard_inset(), 0, "备注失焦恢复")

	# 极端键盘高度夹取：详情栏高 472，至少保留 4+44+2+44=94，预留上限 378。
	inspector.set_keyboard_height_override(380)
	name_edit.focus_entered.emit()
	assert_eq(inspector.get_applied_keyboard_inset(), 378, "380 键盘夹取到 378")
	assert_eq(margin.get_theme_constant("margin_bottom"), 382, "夹取后下边距 4+378")
	name_edit.focus_exited.emit()
	inspector.set_keyboard_height_override(428)
	note_edit.focus_entered.emit()
	assert_eq(inspector.get_applied_keyboard_inset(), 378, "428 键盘同样夹取到 378")
	assert_eq(margin.get_theme_constant("margin_bottom"), 382, "夹取后下边距仍 382")
	note_edit.focus_exited.emit()
	inspector.clear_keyboard_height_override()
	canvas.free()
	done()


# ---------------------------------------------------------------------------
# 旋转（AC-002-19）
# ---------------------------------------------------------------------------

func test_rotation_four_states_ports_wires_hotzones_and_label_upright() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)

	assert_eq(canvas.get_port_world_position(switch_id, "out"), Vector2(128, 96), "0° 输出端口在右侧")
	assert_eq(canvas.get_port_world_position(lamp_id, "in"), Vector2(256, 96), "0° 输入端口在左侧")

	assert_true(canvas.rotate_component(switch_id, 1), "顺时针旋转 90° 成功")
	assert_eq(canvas.get_component_view(switch_id).get_view_rotation(), 90, "视图记录旋转 90")
	assert_eq(canvas.get_port_world_position(switch_id, "out"), Vector2(96, 128), "90° 顺时针：右侧输出端口转到底部")
	assert_eq(canvas.get_port_world_position(lamp_id, "in"), Vector2(256, 96), "未旋转元件端口不变")
	var points: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_eq(points[0], Vector2(96, 128), "导线起点随旋转端口重路由")
	assert_eq(points[points.size() - 1], Vector2(256, 96), "导线终点仍连接输入端口")
	assert_true(_is_orthogonal(points), "旋转后导线保持正交")

	# 命中热区读取旋转后的端口坐标。
	var hit: Dictionary = canvas.call("_find_port_at", Vector2(96, 128), 1)
	assert_eq(String(hit.get("component", "")), switch_id, "旋转后端口热区命中元件")
	assert_eq(String(hit.get("port", "")), "out", "旋转后端口热区命中正确端口")

	# 标签保持正向：节点本身不整体旋转，标签文本不变。
	var switch_view: Variant = canvas.get_component_view(switch_id)
	assert_eq(switch_view.rotation, 0.0, "元件节点未整体旋转（标签保持正向）")
	assert_eq(switch_view.get_label(), "SW", "类型标签仍为正向 SW")

	assert_true(canvas.rotate_component(switch_id, 1), "再顺时针 90° → 180°")
	assert_eq(canvas.get_port_world_position(switch_id, "out"), Vector2(64, 96), "180° 输出端口到左侧")
	assert_true(canvas.rotate_component(switch_id, 1), "再顺时针 90° → 270°")
	assert_eq(canvas.get_port_world_position(switch_id, "out"), Vector2(96, 64), "270° 输出端口到顶部")
	assert_true(canvas.rotate_component(switch_id, 1), "再顺时针 90° → 0°")
	assert_eq(canvas.get_port_world_position(switch_id, "out"), Vector2(128, 96), "四态循环回 0°")
	assert_eq(int(canvas.get_graph().get_component(switch_id)["rotation"]), 0, "模型旋转循环回 0")

	# 逆时针 90° 等价于顺时针 270°。
	assert_true(canvas.rotate_component(switch_id, -1), "逆时针旋转 90°")
	assert_eq(int(canvas.get_graph().get_component(switch_id)["rotation"]), 270, "逆时针一步为 270°")
	canvas.free()
	done()


func test_rotation_repositions_all_multi_port_gate_ports() -> void:
	var canvas = _new_canvas()
	var gate_id: String = canvas.add_component("and_gate", Vector2i(4, 4))
	# 元件左上角世界坐标 (128,128)；AND 基座端口 a(0,21) b(0,43) out(64,32)。
	assert_eq(canvas.get_port_world_position(gate_id, "a"), Vector2(128, 149), "0° 输入 a 在左")
	assert_eq(canvas.get_port_world_position(gate_id, "b"), Vector2(128, 171), "0° 输入 b 在左")
	assert_eq(canvas.get_port_world_position(gate_id, "out"), Vector2(192, 160), "0° 输出在右")

	assert_true(canvas.rotate_component(gate_id, 1), "AND 顺时针 90°")
	assert_eq(canvas.get_port_world_position(gate_id, "a"), Vector2(171, 128), "90° a 转到顶部右侧")
	assert_eq(canvas.get_port_world_position(gate_id, "b"), Vector2(149, 128), "90° b 转到顶部左侧")
	assert_eq(canvas.get_port_world_position(gate_id, "out"), Vector2(160, 192), "90° out 转到底部")

	assert_true(canvas.rotate_component(gate_id, 1), "AND 再顺时针 90° → 180°")
	assert_eq(canvas.get_port_world_position(gate_id, "a"), Vector2(192, 171), "180° a 转到右侧下方")
	assert_eq(canvas.get_port_world_position(gate_id, "b"), Vector2(192, 149), "180° b 转到右侧上方")
	assert_eq(canvas.get_port_world_position(gate_id, "out"), Vector2(128, 160), "180° out 转到左侧")
	canvas.free()
	done()


func test_rotation_undo_redo_and_load_restores_ports() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)

	assert_true(canvas.rotate_component(switch_id, 1), "旋转 90°")
	assert_eq(canvas.get_port_world_position(switch_id, "out"), Vector2(96, 128), "旋转后端口在底部")
	assert_true(canvas.undo(), "可撤销旋转")
	assert_eq(int(canvas.get_graph().get_component(switch_id)["rotation"]), 0, "撤销恢复 rotation 0")
	assert_eq(canvas.get_port_world_position(switch_id, "out"), Vector2(128, 96), "撤销恢复端口位置")
	assert_eq(canvas.get_wire_points(wire_id)[0], Vector2(128, 96), "撤销恢复导线端点")
	assert_true(canvas.redo(), "可重做旋转")
	assert_eq(int(canvas.get_graph().get_component(switch_id)["rotation"]), 90, "重做恢复 rotation 90")
	assert_eq(canvas.get_port_world_position(switch_id, "out"), Vector2(96, 128), "重做恢复端口位置")

	# 载入存档（含 rotation）恢复端口位置。
	var snapshot: Dictionary = canvas.get_graph().to_dict()
	assert_eq(canvas.load_graph(snapshot), "", "载入含旋转的电路")
	assert_eq(int(canvas.get_graph().get_component(switch_id)["rotation"]), 90, "载入恢复 rotation")
	assert_eq(canvas.get_port_world_position(switch_id, "out"), Vector2(96, 128), "载入恢复旋转后的端口")
	assert_eq(canvas.get_wire_points(wire_id)[0], Vector2(96, 128), "载入后导线端点跟随")
	canvas.free()
	done()


func test_inspector_rotate_buttons_and_keyboard_shortcuts_keep_selection() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()
	var cw: Button = inspector.get_rotate_cw_button()
	var ccw: Button = inspector.get_rotate_ccw_button()
	assert_true(cw != null and ccw != null, "详情栏有顺/逆时针按钮")
	if cw == null or ccw == null:
		canvas.free()
		done()
		return
	assert_true(cw.custom_minimum_size.y >= 44.0, "顺转按钮触控目标 ≥44px")
	assert_true(ccw.custom_minimum_size.y >= 44.0, "逆转按钮触控目标 ≥44px")

	cw.pressed.emit()
	assert_eq(int(canvas.get_graph().get_component(switch_id)["rotation"]), 90, "顺转按钮旋转 90°")
	assert_true(canvas.get_selection().is_component(), "点击详情控件不清空选择")
	assert_true(canvas.is_inspector_visible(), "旋转后详情栏仍显示")
	assert_true(inspector.get_rotation_text().contains("90"), "详情栏刷新旋转值")

	ccw.pressed.emit()
	assert_eq(int(canvas.get_graph().get_component(switch_id)["rotation"]), 0, "逆转按钮回到 0°")

	canvas._handle_key(_key_event(KEY_R))
	assert_eq(int(canvas.get_graph().get_component(switch_id)["rotation"]), 90, "R 键顺时针旋转")
	canvas._handle_key(_key_event(KEY_R, true))
	assert_eq(int(canvas.get_graph().get_component(switch_id)["rotation"]), 0, "Shift+R 逆时针旋转")
	canvas.free()
	done()


# ---------------------------------------------------------------------------
# 详情栏视觉结构与滚轮保护（T-035 返工）
# ---------------------------------------------------------------------------

func test_inspector_visual_structure_and_touch_targets() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector = canvas.get_inspector()
	assert_eq(inspector.get_title_text(), "元件详情", "标题栏为元件详情")
	var close_button: Button = inspector.get_close_button()
	assert_true(close_button != null and close_button.text == "×", "标题栏有关闭 ×")
	assert_true(close_button != null and close_button.custom_minimum_size.x >= 44.0, "关闭按钮触控目标 ≥44px")
	assert_true(
		inspector.get_note_edit() != null and inspector.get_note_edit().custom_minimum_size.y >= 44.0,
		"备注框高度 ≥44px"
	)
	var cw: Button = inspector.get_rotate_cw_button()
	var ccw: Button = inspector.get_rotate_ccw_button()
	assert_true(cw.text.begins_with("↻"), "顺转按钮使用 ↻ + 短文字")
	assert_true(ccw.text.begins_with("↺"), "逆转按钮使用 ↺ + 短文字")
	assert_true(cw.custom_minimum_size.y >= 44.0 and ccw.custom_minimum_size.y >= 44.0, "旋转按钮 44px")

	var type_name := inspector.get_node_or_null("Margin/Root/Scroll/Content/BasicGrid/TypeName") as Label
	var type_value := inspector.get_node_or_null("Margin/Root/Scroll/Content/BasicGrid/TypeValue") as Label
	assert_true(type_name != null and type_name.has_theme_color_override("font_color"), "字段名使用灰色")
	assert_true(type_value != null and type_value.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT, "字段值右对齐")

	close_button.pressed.emit()
	assert_false(canvas.is_inspector_visible(), "点击 × 关闭详情栏")
	assert_true(canvas.get_selection().is_empty(), "关闭 × 同时取消选中")
	canvas.free()
	done()


func test_inspector_wheel_does_not_zoom_canvas_and_canvas_wheel_works() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.select_component(switch_id)
	var inspector_point: Vector2 = canvas.get_inspector_rect().get_center()
	var zoom_before: float = canvas.get_zoom()

	var wheel_over_inspector := InputEventMouseButton.new()
	wheel_over_inspector.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_over_inspector.pressed = true
	wheel_over_inspector.position = inspector_point
	canvas._gui_input(wheel_over_inspector)
	assert_eq(canvas.get_zoom(), zoom_before, "详情栏滚轮不缩放画布")

	var wheel_on_canvas := InputEventMouseButton.new()
	wheel_on_canvas.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_on_canvas.pressed = true
	wheel_on_canvas.position = Vector2(100, 100)
	canvas._gui_input(wheel_on_canvas)
	assert_true(canvas.get_zoom() > zoom_before, "画布空白处滚轮仍正常缩放")

	# 详情栏上的触摸拖动不平移画布。
	canvas.set_pan(Vector2(10, 10))
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.index = 0
	touch.position = inspector_point
	assert_false(canvas.should_handle_touch(touch, inspector_point), "详情栏首次触摸不交给画布")
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = inspector_point + Vector2(40, 40)
	assert_false(
		canvas.should_handle_touch(drag, inspector_point + Vector2(40, 40)),
		"详情栏拖动不平移画布"
	)
	assert_eq(canvas.get_pan(), Vector2(10, 10), "详情栏触摸后画布 pan 不变")
	canvas.free()
	done()


# ---------------------------------------------------------------------------
# 设置菜单触摸穿透 / Esc / 会话保留（T-035 返工 P2）
# ---------------------------------------------------------------------------

func test_settings_menu_touch_does_not_pass_through_canvas() -> void:
	var scene: Node = LevelPlayScene.instantiate()
	scene.ensure_ready()
	var canvas = scene.get_node_or_null("Canvas")
	assert_true(canvas != null, "关卡场景挂载画布")
	if canvas == null:
		scene.free()
		done()
		return
	canvas.ensure_ready()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(12, 3))
	assert_true(switch_id != "", "菜单下方放置开关")
	canvas.select_component(switch_id)
	var state_before: bool = canvas.get_component_state(switch_id)

	scene.open_settings_menu()
	var menu := scene.get_node_or_null("SettingsMenu") as Control
	assert_true(menu != null, "场景挂载设置菜单")
	var point := Vector2.ZERO
	if menu != null:
		point = _effective_rect(menu, Vector2(960, 540)).get_center()
	assert_true(canvas.is_touch_blocked(point), "菜单打开时该点被触摸屏蔽")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.index = 0
	touch.position = point
	var handled: bool = canvas.should_handle_touch(touch, point)
	assert_false(handled, "菜单上的触摸不交给画布")
	if handled:
		canvas.handle_touch_event(touch, point)
	assert_true(canvas.get_selection().is_component(), "菜单触摸不清空画布选中")
	assert_eq(canvas.get_selection().get_id(), switch_id, "选中仍是菜单下方元件")
	assert_eq(canvas.get_component_state(switch_id), state_before, "菜单触摸不切换下方开关")

	scene.close_settings_menu()
	assert_false(canvas.is_touch_blocked(point), "菜单关闭后解除触摸屏蔽")
	assert_true(canvas.should_handle_touch(touch, point), "菜单关闭后画布恢复处理该点")
	scene.free()
	done()


func test_escape_closes_panels_and_preserves_level_session() -> void:
	var scene: Node = LevelPlayScene.instantiate()
	scene.ensure_ready()
	var canvas = scene.get_node_or_null("Canvas")
	assert_true(canvas != null, "关卡场景挂载画布")
	if canvas == null:
		scene.free()
		done()
		return
	canvas.ensure_ready()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	canvas.select_component(switch_id)
	assert_true(canvas.is_inspector_visible(), "详情栏已打开")

	# 菜单打开时 Esc 只关菜单，详情栏保留；_input 早于 GUI 焦点处理。
	scene.open_settings_menu()
	assert_true(scene.handle_escape(), "Esc 消费菜单")
	assert_false(scene.is_settings_menu_visible(), "Esc 关闭齿轮菜单")
	assert_true(canvas.is_inspector_visible(), "菜单关闭不影响详情栏")

	# 再次 Esc 只关详情栏，不返回关卡选择、不丢会话。
	assert_true(scene.handle_escape(), "Esc 消费详情栏")
	assert_false(canvas.is_inspector_visible(), "Esc 关闭详情栏")
	assert_eq(canvas.get_graph().get_component_count(), 2, "Esc 不丢关卡元件")
	assert_eq(canvas.get_wire_count(), 1, "Esc 不丢关卡连线")
	assert_false(scene.handle_escape(), "无面板时不消费，交回 Router")

	# 真实 _input 路径：菜单打开时消费 Esc（与焦点在画布/按钮/备注框无关）。
	canvas.select_component(switch_id)
	scene.open_settings_menu()
	scene.call("_input", _key_event(KEY_ESCAPE))
	assert_false(scene.is_settings_menu_visible(), "_input 路径关闭菜单")
	assert_true(canvas.is_inspector_visible(), "_input 路径保留详情栏")

	# 设置弹层优先于详情栏。
	scene.open_settings_overlay()
	assert_true(scene.handle_escape(), "Esc 消费设置弹层")
	assert_false(scene.is_settings_overlay_visible(), "Esc 关闭设置弹层")
	assert_true(canvas.is_inspector_visible(), "关闭设置弹层保留详情栏")
	scene.free()
	done()


## headless 运行器在 SceneTree 根就绪前执行，无法授予真实 GUI 焦点；
## 这里直接走 LevelPlay._input 路径（引擎保证 _input 早于 GUI 焦点处理），
## 覆盖备注框/旋转按钮存在时的面板关闭路径。
func test_escape_input_path_handles_note_and_button_controls() -> void:
	var scene: Node = LevelPlayScene.instantiate()
	scene.ensure_ready()
	var canvas = scene.get_node_or_null("Canvas")
	assert_true(canvas != null, "关卡场景挂载画布")
	if canvas == null:
		scene.free()
		done()
		return
	canvas.ensure_ready()
	canvas.add_component("input_switch", Vector2i(2, 2))
	canvas.add_component("output_lamp", Vector2i(8, 2))
	canvas.connect_ports("c1", "out", "c2", "in")
	canvas.select_component("c1")
	var inspector = canvas.get_inspector()
	assert_true(inspector.get_note_edit() != null, "备注框存在")
	assert_true(inspector.get_rotate_cw_button() != null, "旋转按钮存在")

	# 菜单打开时 Esc 关闭菜单，详情栏保留。
	scene.open_settings_menu()
	scene.call("_input", _key_event(KEY_ESCAPE))
	assert_false(scene.is_settings_menu_visible(), "备注框路径 Esc 关闭菜单")
	assert_true(canvas.is_inspector_visible(), "关闭菜单不影响详情栏")

	# Esc 关闭详情栏；不返回关卡选择、不丢会话。
	scene.call("_input", _key_event(KEY_ESCAPE))
	assert_false(canvas.is_inspector_visible(), "旋转按钮路径 Esc 关闭详情栏")
	assert_eq(canvas.get_graph().get_component_count(), 2, "Esc 不丢会话元件")
	assert_eq(canvas.get_wire_count(), 1, "Esc 不丢会话连线")
	scene.free()
	done()


func test_in_game_settings_overlay_preserves_canvas_and_selection() -> void:
	var scene: Node = LevelPlayScene.instantiate()
	scene.ensure_ready()
	var canvas = scene.get_node_or_null("Canvas")
	assert_true(canvas != null, "关卡场景挂载画布")
	if canvas == null:
		scene.free()
		done()
		return
	canvas.ensure_ready()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	canvas.select_component(switch_id)
	var components_before: int = canvas.get_graph().get_component_count()

	scene.open_settings_menu()
	scene.call("_on_menu_settings_pressed")
	assert_true(scene.is_settings_overlay_visible(), "关卡内设置弹层打开")
	assert_false(scene.is_settings_menu_visible(), "打开设置后齿轮菜单收起")
	assert_eq(canvas.get_graph().get_component_count(), components_before, "打开设置不改关卡图")
	assert_true(canvas.get_selection().is_component(), "打开设置保留选中")
	assert_eq(canvas.get_selection().get_id(), switch_id, "选中仍是原元件")

	var slider := scene.get_node_or_null("SettingsOverlay/OverlayMargin/OverlayList/VolumeSlider") as HSlider
	var volume_label := scene.get_node_or_null("SettingsOverlay/OverlayMargin/OverlayList/VolumeLabel") as Label
	assert_true(slider != null and volume_label != null, "设置弹层有音量控件")
	if slider != null:
		# Range 程序化赋值不自动发 value_changed；模拟用户拖动后发信号。
		slider.value = 0.5
		slider.value_changed.emit(0.5)
		assert_eq(volume_label.text, "音量：50%", "音量滑块即时更新标签")

	scene.call("_on_settings_overlay_close_pressed")
	assert_false(scene.is_settings_overlay_visible(), "关闭设置弹层")
	assert_eq(canvas.get_graph().get_component_count(), components_before, "关闭设置保留关卡图")
	assert_eq(canvas.get_selection().get_id(), switch_id, "关闭设置保留选中")
	assert_eq(canvas.get_wire_count(), 1, "关闭设置保留连线")
	scene.free()
	done()


# ---------------------------------------------------------------------------
# 右上角设置菜单（AC-006-7）
# ---------------------------------------------------------------------------

func test_gear_menu_items_navigation_and_escape_close() -> void:
	var scene: Node = LevelPlayScene.instantiate()
	scene.ensure_ready()
	var gear := scene.get_node_or_null("GearButton") as Button
	var menu := scene.get_node_or_null("SettingsMenu") as Control
	var home := scene.get_node_or_null("SettingsMenu/MenuMargin/MenuList/MenuHomeButton") as Button
	var settings := scene.get_node_or_null("SettingsMenu/MenuMargin/MenuList/MenuSettingsButton") as Button
	var fit_item := scene.get_node_or_null("SettingsMenu/MenuMargin/MenuList/MenuFitButton") as Button
	var close := scene.get_node_or_null("SettingsMenu/MenuMargin/MenuList/MenuCloseButton") as Button
	assert_true(gear != null, "右上角有齿轮按钮")
	assert_true(menu != null, "场景挂载设置菜单")
	assert_true(home != null and settings != null and fit_item != null and close != null, "菜单包含四项按钮")
	if gear == null or menu == null or home == null or settings == null or fit_item == null or close == null:
		scene.free()
		done()
		return

	assert_eq(gear.text, "⚙", "齿轮图标")
	assert_true(gear.tooltip_text.contains("菜单"), "齿轮有悬停提示")
	assert_true(gear.offset_bottom - gear.offset_top >= 52.0, "齿轮触控目标 ≥52px")
	assert_false(menu.visible, "菜单默认收起")
	assert_eq(home.text, "返回主页", "菜单项：返回主页")
	assert_eq(settings.text, "设置", "菜单项：设置")
	assert_eq(fit_item.text, "适应内容", "菜单项：适应内容")
	assert_eq(close.text, "关闭", "菜单项：关闭")
	assert_true(home.custom_minimum_size.y >= 52.0, "菜单项触控目标 ≥52px")

	gear.pressed.emit()
	assert_true(scene.is_settings_menu_visible(), "点击齿轮打开菜单")
	close.pressed.emit()
	assert_false(scene.is_settings_menu_visible(), "点击关闭收起菜单")

	gear.pressed.emit()
	assert_true(scene.is_settings_menu_visible(), "再次打开菜单")
	scene.call("_input", _key_event(KEY_ESCAPE))
	assert_false(scene.is_settings_menu_visible(), "Esc 关闭菜单")

	# 返回主页/设置按钮可触发且先收起菜单（headless 无场景树时安全返回）。
	gear.pressed.emit()
	home.pressed.emit()
	assert_false(scene.is_settings_menu_visible(), "返回主页后菜单收起")
	gear.pressed.emit()
	settings.pressed.emit()
	assert_false(scene.is_settings_menu_visible(), "设置后菜单收起")
	assert_true(scene.is_settings_overlay_visible(), "设置打开关卡内设置弹层")
	scene.close_settings_overlay()
	assert_false(scene.is_settings_overlay_visible(), "设置弹层可关闭")

	# 菜单不遮挡顶栏系统按钮与右侧详情栏；系统按钮固定在右上角。
	var view_size := Vector2(960, 540)
	var menu_rect := _effective_rect(menu, view_size)
	var goal_button := scene.get_node("GoalButton") as Button
	var back_button := scene.get_node("BackButton") as Button
	var goal_rect := _effective_rect(goal_button, view_size)
	var back_rect := _effective_rect(back_button, view_size)
	var gear_rect := _effective_rect(gear, view_size)
	var canvas := scene.get_node("Canvas")
	var inspector_left: float = canvas.get_inspector_rect().position.x
	assert_false(menu_rect.intersects(goal_rect), "菜单不遮挡 Help")
	assert_false(menu_rect.intersects(back_rect), "菜单不遮挡 Back")
	assert_true(menu_rect.end.x <= inspector_left, "菜单不与详情栏重叠")
	assert_true(goal_rect.end.x <= gear_rect.position.x, "帮助在齿轮左侧")
	assert_true(gear_rect.end.x <= back_rect.position.x, "齿轮在返回左侧")
	assert_true(back_rect.end.x <= view_size.x, "返回按钮贴右上角")
	assert_true(gear_rect.size.x >= 52.0 and gear_rect.size.y >= 52.0, "齿轮 ≥52px 触控（T-047）")
	assert_true(gear_rect.position.y >= 0.0 and gear_rect.end.y <= 60.0, "齿轮固定在顶栏")
	scene.free()
	done()


# ---------------------------------------------------------------------------
# 测试辅助
# ---------------------------------------------------------------------------

func _make_temp_dir(label: String) -> String:
	var dir_path: String = OS.get_temp_dir().path_join(
		"losandzaiye_%s_%d_%d" % [label, Time.get_ticks_usec(), randi()]
	)
	DirAccess.make_dir_recursive_absolute(dir_path)
	_temp_dirs.append(dir_path)
	return dir_path


func _cleanup_temp_dirs() -> void:
	for dir_path in _temp_dirs:
		_remove_dir_recursive(dir_path)
	_temp_dirs.clear()


func _remove_dir_recursive(dir_path: String) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir != null:
		for file_name in dir.get_files():
			dir.remove(file_name)
		for sub_name in dir.get_directories():
			_remove_dir_recursive(dir_path.path_join(sub_name))
	DirAccess.remove_absolute(dir_path)
