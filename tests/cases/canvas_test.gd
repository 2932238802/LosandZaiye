extends "res://tests/test_case.gd"

## 画布与连线交互用例（T-005 / CR-001 / R-002）。
## 覆盖 headless 可测部分：
## - 撤销/重做基于图快照、上限 20 步、新操作清空重做栈（AC-002-5）。
## - 删除导线后图结构变化（AC-002-3 / AC-001-4 的模型侧）。
## - 删除元件连带删除其导线（AC-002-3）。
## - 拖动已连接元件后端口坐标与导线端点一致、连线不断开（导线跟随）。
## - 单输入端口重复连线时替换旧线（AC-002-2 / AC-001-5 的编辑侧）。
## - 端口热区随缩放、屏幕热区不小于 24px（AC-002-7 的可测部分）。
## - 跨桥方向函数（水平/垂直各方向）与交叉插入、拓扑不变（AC-002-8）。
## 屏幕观感（颜色、光晕、拖动手感）与真机触屏仍需人工 UAT。

const CanvasScene: PackedScene = preload("res://scenes/editor/canvas.tscn")
const EditorScene: PackedScene = preload("res://scenes/editor/editor.tscn")
const WireViewScript = preload("res://scripts/editor/wire_view.gd")
const UndoStackScript = preload("res://scripts/editor/undo_stack.gd")
const ComponentRegistryScript = preload("res://scripts/core/component_registry.gd")
const CircuitGraphScript = preload("res://scripts/core/circuit_graph.gd")
const CircuitEvaluatorScript = preload("res://scripts/core/circuit_evaluator.gd")
const LevelDefScript = preload("res://scripts/levels/level_def.gd")
const TruthTableCheckerScript = preload("res://scripts/levels/truth_table_checker.gd")


func _new_canvas():
	var canvas = CanvasScene.instantiate()
	canvas.ensure_ready()
	return canvas


func _wire_id_by_from(canvas, component_id: String) -> String:
	for wire in canvas.get_graph().get_wires():
		if wire.from_component == component_id:
			return wire.id
	return ""


func test_undo_stack_caps_at_20_and_clears_redo() -> void:
	var stack = UndoStackScript.new(20)
	stack.reset({"n": 0})
	for index in range(1, 26):
		stack.commit({"n": index})
	assert_eq(stack.get_undo_count(), 20, "撤销栈封顶 20 步")
	assert_true(stack.can_undo(), "有可撤销项")
	for index in range(20):
		stack.undo()
	assert_eq(stack.get_current()["n"], 5, "撤销 20 步回到保留的最早快照")
	assert_eq(stack.get_undo_count(), 0, "撤销到底后撤销栈为空")
	assert_true(stack.can_redo(), "撤销后存在重做项")
	for index in range(20):
		stack.redo()
	assert_eq(stack.get_current()["n"], 25, "重做 20 步回到最新快照")
	stack.undo()
	assert_true(stack.can_redo(), "撤销后可重做")
	stack.commit({"n": 99})
	assert_false(stack.can_redo(), "新操作清空重做栈")
	done()


func test_canvas_undo_redo_uses_graph_snapshot() -> void:
	var canvas = _new_canvas()
	var component_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	assert_true(component_id != "", "元件放置成功")
	assert_eq(canvas.get_graph().get_component_count(), 1, "模型中有 1 个元件")
	assert_true(canvas.can_undo(), "放置后存在撤销步")
	assert_true(canvas.undo(), "撤销成功")
	assert_eq(canvas.get_graph().get_component_count(), 0, "撤销后模型为空")
	assert_true(canvas.redo(), "重做成功")
	assert_eq(canvas.get_graph().get_component_count(), 1, "重做后模型恢复")
	assert_true(canvas.get_graph().has_component(component_id), "重做后元件 id 一致")
	canvas.free()
	done()


func test_delete_wire_updates_graph() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 3))
	var result: Dictionary = canvas.connect_ports(switch_id, "out", lamp_id, "in")
	assert_true(bool(result["ok"]), "连线成功")
	assert_eq(canvas.get_wire_count(), 1, "存在 1 条导线")

	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	assert_true(wire_id != "", "可定位导线")
	canvas.select_wire(wire_id)
	assert_true(canvas.delete_selected(), "删除选中导线成功")
	assert_eq(canvas.get_wire_count(), 0, "导线已从模型移除")
	assert_true(canvas.get_graph().has_component(switch_id), "删线不删元件")
	assert_true(canvas.get_graph().has_component(lamp_id), "删线不删对端元件")
	canvas.free()
	done()


func test_delete_component_removes_attached_wires() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	assert_eq(canvas.get_wire_count(), 1, "先连 1 条线")

	canvas.select_component(switch_id)
	assert_true(canvas.delete_selected(), "删除选中元件成功")
	assert_false(canvas.get_graph().has_component(switch_id), "元件已删除")
	assert_eq(canvas.get_wire_count(), 0, "关联导线被连带删除")
	assert_true(canvas.get_graph().has_component(lamp_id), "其它元件保留")
	canvas.free()
	done()


func test_replace_existing_input_wire_and_reject_reverse() -> void:
	var canvas = _new_canvas()
	var switch_a: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var switch_b: String = canvas.add_component("input_switch", Vector2i(2, 6))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 4))

	var first: Dictionary = canvas.connect_ports(switch_a, "out", lamp_id, "in")
	assert_true(bool(first["ok"]), "第一条连线成功")
	var second: Dictionary = canvas.connect_ports(switch_b, "out", lamp_id, "in")
	assert_true(bool(second["ok"]), "第二条连线成功")
	assert_eq(canvas.get_wire_count(), 1, "同一输入端口只保留一条入线")
	var wires: Array = canvas.get_graph().get_wires()
	assert_eq(wires[0].from_component, switch_b, "旧线被替换为新线")

	var reverse: Dictionary = canvas.connect_ports(lamp_id, "in", switch_a, "out")
	assert_false(bool(reverse["ok"]), "输入→输出反向连线被拒绝")
	assert_eq(canvas.get_wire_count(), 1, "失败操作不破坏现有导线")
	canvas.free()
	done()


func test_move_connected_component_keeps_wire_endpoints() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)

	var from_before: Vector2 = canvas.get_port_world_position(switch_id, "out")
	var to_before: Vector2 = canvas.get_port_world_position(lamp_id, "in")
	var points_before: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_eq(points_before[0], from_before, "拖动前导线起点等于输出端口坐标")
	assert_eq(points_before[points_before.size() - 1], to_before, "拖动前导线终点等于输入端口坐标")

	assert_true(canvas.move_component(switch_id, Vector2i(2, 6)), "拖动移动元件成功")
	var from_after: Vector2 = canvas.get_port_world_position(switch_id, "out")
	assert_eq(from_after, from_before + Vector2(0, 3 * 32), "端口随元件移动 3 格")
	var points_after: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_eq(points_after[0], from_after, "拖动后导线起点跟随端口")
	assert_eq(points_after[points_after.size() - 1], to_before, "拖动后对端仍连接且坐标不变")
	assert_eq(canvas.get_wire_count(), 1, "拖动已连接元件不会自动断开导线")
	canvas.free()
	done()


func test_port_hotzone_scales_with_zoom() -> void:
	var canvas = _new_canvas()
	canvas.set_zoom(0.5)
	assert_eq(canvas.get_zoom(), 0.5, "可缩到 0.5x")
	assert_true(canvas.get_port_hotzone_screen_size() >= 23.999, "0.5x 下屏幕热区仍不小于 24px")
	canvas.set_zoom(2.0)
	assert_eq(canvas.get_zoom(), 2.0, "可放大到 2.0x")
	assert_true(canvas.get_port_hotzone_screen_size() >= 23.999, "2.0x 下屏幕热区不小于 24px")
	canvas.set_zoom(10.0)
	assert_eq(canvas.get_zoom(), 2.0, "缩放上限钳制 2.0")
	canvas.set_zoom(0.1)
	assert_eq(canvas.get_zoom(), 0.5, "缩放下限钳制 0.5")
	canvas.free()
	done()


func test_hop_direction_horizontal_and_vertical() -> void:
	var right: PackedVector2Array = WireViewScript.hop_detour(Vector2(100, 50), Vector2(200, 50), Vector2(150, 50))
	assert_eq(right.size(), 4, "水平向右跨桥有 4 个绕行点")
	assert_eq(right[0], Vector2(138, 50), "水平向右先从左入线侧绕出")
	assert_eq(right[1], Vector2(138, 38), "水平向右先上跨")
	assert_eq(right[2], Vector2(162, 38), "水平向右再回到右侧")
	assert_eq(right[3], Vector2(162, 50), "水平向右回到原线")

	var left: PackedVector2Array = WireViewScript.hop_detour(Vector2(200, 50), Vector2(100, 50), Vector2(150, 50))
	assert_eq(left[0], Vector2(162, 50), "水平向左先从右入线侧绕出")
	assert_eq(left[1], Vector2(162, 38), "水平向左先上跨")
	assert_eq(left[2], Vector2(138, 38), "水平向左再回到左侧")
	assert_eq(left[3], Vector2(138, 50), "水平向左回到原线")

	var down: PackedVector2Array = WireViewScript.hop_detour(Vector2(60, 50), Vector2(60, 150), Vector2(60, 100))
	assert_eq(down.size(), 4, "垂直向下跨桥有 4 个绕行点")
	assert_eq(down[0], Vector2(60, 88), "垂直向下先从上入线侧绕出")
	assert_eq(down[1], Vector2(48, 88), "垂直向下先向左跨")
	assert_eq(down[2], Vector2(48, 112), "垂直向下再回到下侧")
	assert_eq(down[3], Vector2(60, 112), "垂直向下回到原线")

	var up: PackedVector2Array = WireViewScript.hop_detour(Vector2(60, 150), Vector2(60, 50), Vector2(60, 100))
	assert_eq(up[0], Vector2(60, 112), "垂直向上先从下入线侧绕出")
	assert_eq(up[1], Vector2(48, 112), "垂直向上先向左跨")
	assert_eq(up[2], Vector2(48, 88), "垂直向上再回到上侧")
	assert_eq(up[3], Vector2(60, 88), "垂直向上回到原线")
	done()


func test_toggle_switch_state_and_undo() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	assert_false(canvas.get_component_state(switch_id), "开关默认关闭")
	assert_true(canvas.toggle_component_state(switch_id), "单击开关切换成功")
	assert_true(canvas.get_component_state(switch_id), "模型记录开关为开")
	assert_true(canvas.get_component_view(switch_id).is_high(), "视图电平同步为高")
	assert_false(canvas.toggle_component_state(lamp_id), "非开关元件不切换状态")
	assert_true(canvas.undo(), "撤销开关切换")
	assert_false(canvas.get_component_state(switch_id), "撤销后开关恢复关闭")
	canvas.free()
	done()


func test_dropped_components_full_ports_and_evaluate() -> void:
	var canvas = _new_canvas()
	# 走与 _drop_data 相同的放置入口，验证拖入元件与预置/重建同构。
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var gate_id: String = canvas.add_component("and_gate", Vector2i(6, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(10, 2))

	var gate_definition: Variant = ComponentRegistryScript.get_def("and_gate")
	var gate_view: Variant = canvas.get_component_view(gate_id)
	assert_true(gate_view != null, "拖入元件有视图")
	assert_eq(
		gate_view.get_port_positions().size(),
		gate_definition.input_ports.size() + gate_definition.output_ports.size(),
		"拖入 AND 具备完整端口"
	)
	assert_eq(gate_view.get_body_size(), Vector2(64, 64), "拖入元件与预置同样为 64x64")

	assert_true(bool(canvas.connect_ports(switch_id, "out", gate_id, "a")["ok"]), "拖入元件可与他人连线")
	assert_true(bool(canvas.connect_ports(gate_id, "out", lamp_id, "in")["ok"]), "拖入元件可输出到灯")

	var evaluator = CircuitEvaluatorScript.new(canvas.get_graph())
	canvas.set_component_state(switch_id, true)
	evaluator.evaluate_all()
	assert_eq(evaluator.get_value(gate_id, "out"), false, "与门 b 悬空为低，输出低")
	assert_eq(evaluator.get_value(lamp_id, "in"), false, "灯为灭")

	canvas.connect_ports(switch_id, "out", gate_id, "b")
	evaluator.mark_dirty()
	evaluator.evaluate_all()
	assert_eq(evaluator.get_value(gate_id, "out"), true, "两输入为高时与门输出高")
	assert_eq(evaluator.get_value(lamp_id, "in"), true, "灯点亮（拖入元件参与求值）")
	canvas.free()
	done()


func test_cross_bridge_inserted_without_topology_change() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_right: String = canvas.add_component("output_lamp", Vector2i(10, 2))
	var gate_id: String = canvas.add_component("and_gate", Vector2i(6, 6))
	var lamp_bottom: String = canvas.add_component("output_lamp", Vector2i(8, 0))

	canvas.connect_ports(switch_id, "out", lamp_right, "in")
	canvas.connect_ports(gate_id, "out", lamp_bottom, "in")
	assert_eq(canvas.get_wire_count(), 2, "两条导线都不改变拓扑")

	var horizontal_id: String = _wire_id_by_from(canvas, switch_id)
	var vertical_id: String = _wire_id_by_from(canvas, gate_id)
	var horizontal: PackedVector2Array = canvas.get_wire_points(horizontal_id)
	var vertical: PackedVector2Array = canvas.get_wire_points(vertical_id)
	assert_eq(horizontal.size(), 2, "同高度的水平导线为直线")
	assert_eq(horizontal[0].y, horizontal[1].y, "水平导线 y 相同")
	assert_eq(vertical.size(), 2, "同 x 的垂直导线为直线")
	assert_eq(vertical[0].x, vertical[1].x, "垂直导线 x 相同")

	var hopped: PackedVector2Array = WireViewScript.compute_hops(vertical, [horizontal])
	assert_true(hopped.size() > vertical.size(), "后绘制导线在交叉处插入跨桥点")
	assert_true(hopped.has(Vector2(256, 108)), "向上跨桥先向下再向左绕出")
	assert_true(hopped.has(Vector2(256, 84)), "向上跨桥后回到上侧")
	assert_eq(canvas.get_wire_count(), 2, "画桥不新增导线")
	assert_eq(canvas.get_graph().get_wire_count(), 2, "画桥不改变模型拓扑")
	canvas.free()
	done()


func test_cross_bridge_respects_hop_margin_boundary() -> void:
	var horizontal: PackedVector2Array = PackedVector2Array([Vector2(100, 50), Vector2(200, 50)])
	var margin: float = WireViewScript.HOP_MARGIN

	# 距起点 11px（< HOP_MARGIN）：不画桥。
	var near_start_x: float = 100.0 + margin - 1.0
	var near_start: PackedVector2Array = PackedVector2Array([
		Vector2(near_start_x, 0), Vector2(near_start_x, 100)
	])
	assert_eq(
		WireViewScript.compute_hops(horizontal, [near_start]).size(),
		2,
		"交点距起点 < HOP_MARGIN 时不插入跨桥点"
	)

	# 距起点恰好 12px（= HOP_MARGIN）：闭区间画桥。首个绕行点与起点重合被去重，
	# 因此是 5 个不重复点（起点 + 3 个桥点 + 终点），仍是桥而非直线。
	var at_start_x: float = 100.0 + margin
	var at_start: PackedVector2Array = PackedVector2Array([
		Vector2(at_start_x, 0), Vector2(at_start_x, 100)
	])
	var at_start_hops: PackedVector2Array = WireViewScript.compute_hops(horizontal, [at_start])
	assert_eq(at_start_hops.size(), 5, "交点距起点恰好 HOP_MARGIN 时画桥（去重后 5 点）")
	assert_true(at_start_hops.has(Vector2(100, 38)), "恰好 12px 时桥上抬到 y=38")
	assert_true(at_start_hops.has(Vector2(124, 38)), "恰好 12px 时桥再落回 y=50")

	# 距终点恰好 12px（= HOP_MARGIN）：闭区间画桥。
	var at_end_x: float = 200.0 - margin
	var at_end: PackedVector2Array = PackedVector2Array([
		Vector2(at_end_x, 0), Vector2(at_end_x, 100)
	])
	var at_end_hops: PackedVector2Array = WireViewScript.compute_hops(horizontal, [at_end])
	assert_eq(at_end_hops.size(), 5, "交点距终点恰好 HOP_MARGIN 时画桥（去重后 5 点）")
	assert_true(at_end_hops.has(Vector2(200, 38)), "恰好 12px 时桥上抬到 y=38")
	assert_true(at_end_hops.has(Vector2(176, 38)), "恰好 12px 时桥回到 y=50 前的高点")

	# 距终点 11px（< HOP_MARGIN）：不画桥。
	var near_end_x: float = 200.0 - margin + 1.0
	var near_end: PackedVector2Array = PackedVector2Array([
		Vector2(near_end_x, 0), Vector2(near_end_x, 100)
	])
	assert_eq(
		WireViewScript.compute_hops(horizontal, [near_end]).size(),
		2,
		"交点距终点 < HOP_MARGIN 时不插入跨桥点"
	)

	# 超出 HOP_MARGIN 1px：完整 4 个绕行点（基准 2 点 + 4 点）。
	var outside_x: float = 100.0 + margin + 1.0
	var outside: PackedVector2Array = PackedVector2Array([
		Vector2(outside_x, 0), Vector2(outside_x, 100)
	])
	assert_eq(
		WireViewScript.compute_hops(horizontal, [outside]).size(),
		6,
		"交点超出 HOP_MARGIN 后正常插入 4 个绕行点"
	)
	done()


func test_cross_bridge_skipped_for_collinear_overlap() -> void:
	var later: PackedVector2Array = PackedVector2Array([Vector2(100, 100), Vector2(300, 100)])
	var earlier: PackedVector2Array = PackedVector2Array([Vector2(150, 100), Vector2(250, 100)])
	var result: PackedVector2Array = WireViewScript.compute_hops(later, [earlier])
	assert_eq(result.size(), 2, "同向共线重叠不算交叉，不插入跨桥点")
	assert_eq(result[0], Vector2(100, 100), "同向重叠保留原起点")
	assert_eq(result[1], Vector2(300, 100), "同向重叠保留原终点")
	done()


# ---------------------------------------------------------------------------
# 元件不重叠（T-020 / AC-002-1）与编辑器场景装配（AC-002-9/10）
# ---------------------------------------------------------------------------

func test_same_cell_placement_rejected_and_different_cell_allowed() -> void:
	var canvas = _new_canvas()
	var gate_id: String = canvas.add_component("and_gate", Vector2i(2, 2))
	assert_true(gate_id != "", "首次放置成功")
	assert_true(canvas.is_cell_occupied(Vector2i(2, 2)), "左上格被占")
	assert_true(canvas.is_cell_occupied(Vector2i(3, 3)), "元件占满 2×2 格")
	assert_false(canvas.is_cell_occupied(Vector2i(4, 2)), "相邻格未被占")
	assert_false(canvas.can_place_at(Vector2i(2, 2)), "同格不可再放置")

	var same: String = canvas.add_component("or_gate", Vector2i(2, 2))
	assert_eq(same, "", "同一 2×2 格二次放置被拒绝")
	assert_true(canvas.get_last_message().contains("占用"), "拒绝原因可见")

	var overlap: String = canvas.add_component("or_gate", Vector2i(3, 3))
	assert_eq(overlap, "", "与已有元件部分重叠也被拒绝")

	var free: String = canvas.add_component("or_gate", Vector2i(4, 2))
	assert_true(free != "", "相邻不同格可放置")
	assert_eq(canvas.get_graph().get_component_count(), 2, "只有成功放置进入模型")
	canvas.free()
	done()


func test_move_into_occupied_cell_rejected() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	assert_true(switch_id != "" and lamp_id != "", "两个元件放置成功")

	assert_false(canvas.move_component(lamp_id, Vector2i(2, 2)), "移动到已占用格被拒绝")
	assert_eq(canvas.get_graph().get_component(lamp_id)["pos"], Vector2i(8, 2), "被拒绝后位置不变")
	assert_true(canvas.get_last_message().contains("占用"), "移动拒绝原因可见")

	assert_true(canvas.move_component(lamp_id, Vector2i(2, 5)), "移动到空闲格成功")
	assert_eq(canvas.get_graph().get_component(lamp_id)["pos"], Vector2i(2, 5), "移动后位置更新")
	canvas.free()
	done()


func test_preset_fixed_components_reserve_cells() -> void:
	var canvas = _new_canvas()
	var snapshot: Dictionary = {
		"schema_version": 1,
		"kind": "circuit",
		"id": "level",
		"name": "预置关卡",
		"author": "",
		"created_at": "",
		"updated_at": "",
		"components": [
			{"id": "fixed_and", "type": "and_gate", "pos": {"x": 6, "y": 2}, "rotation": 0},
		],
		"wires": [],
	}
	assert_eq(canvas.load_graph(snapshot), "", "固定元件预置可载入（不受占位校验拦截）")
	assert_eq(canvas.get_graph().get_component_count(), 1, "预置元件进入模型")
	assert_false(canvas.can_place_at(Vector2i(6, 2)), "预置元件左上格占位生效")
	assert_false(canvas.can_place_at(Vector2i(7, 2)), "预置元件右上格占位生效")
	assert_true(canvas.can_place_at(Vector2i(8, 2)), "预置元件右侧空闲格可放置")

	assert_eq(canvas.add_component("and_gate", Vector2i(6, 2)), "", "与固定元件同格放置被拒绝")
	assert_eq(canvas.get_graph().get_component_count(), 1, "被拒绝后图不变")
	assert_true(canvas.get_last_message().contains("占用"), "拒绝原因可见")
	canvas.free()
	done()


func test_editor_scene_binds_palette_and_drop_creates_full_component() -> void:
	var editor = EditorScene.instantiate()
	editor.ensure_ready()
	var palette = editor.get_palette()
	var canvas = editor.get_editor_canvas()
	assert_true(palette != null, "编辑器挂载元件栏")
	assert_true(canvas != null, "编辑器挂载画布")
	if palette == null or canvas == null:
		editor.free()
		done()
		return
	assert_eq(palette.get_entry_count(), 6, "元件栏 6 类条目")
	assert_true(
		palette.component_drag_started.is_connected(Callable(canvas, "_on_palette_drag_started")),
		"画布已绑定元件栏拖拽信号"
	)

	palette.request_drag("and_gate")
	canvas.call("_drop_data", Vector2(320, 320), {})
	var ids: Array = canvas.get_component_ids()
	assert_eq(ids.size(), 1, "元件栏拖入 AND 创建 1 个元件")
	var gate_id: String = String(ids[0])
	var gate_view: Variant = canvas.get_component_view(gate_id)
	assert_true(gate_view != null, "拖入元件有视图")
	var gate_def: Variant = ComponentRegistryScript.get_def("and_gate")
	assert_eq(
		gate_view.get_port_positions().size(),
		gate_def.input_ports.size() + gate_def.output_ports.size(),
		"拖入 AND 端口完整"
	)
	assert_eq(gate_view.get_body_size(), Vector2(64, 64), "拖入元件为 64x64")

	palette.request_drag("input_switch")
	canvas.call("_drop_data", Vector2(640, 320), {})
	assert_eq(canvas.get_component_ids().size(), 2, "可继续拖入开关")
	var switch_id: String = ""
	for component in canvas.get_graph().get_components():
		if String(component["type"]) == "input_switch":
			switch_id = String(component["id"])
	assert_true(switch_id != "", "可定位拖入的开关")
	assert_true(
		bool(canvas.connect_ports(switch_id, "out", gate_id, "a")["ok"]),
		"拖入元件的端口可连线"
	)

	# 同格再拖入被拒绝，并在编辑器状态栏显示可见提示。
	palette.request_drag("or_gate")
	canvas.call("_drop_data", Vector2(320, 320), {})
	assert_eq(canvas.get_component_ids().size(), 2, "同格二次拖入被拒绝")
	assert_true(editor.get_status_text().contains("占用"), "编辑器状态栏显示占用提示")
	editor.free()
	done()


# ---------------------------------------------------------------------------
# 关卡白名单与可见拒绝（T-023 / AC-002-13）
# ---------------------------------------------------------------------------

func test_add_component_rejects_disallowed_type_with_signal() -> void:
	var canvas = _new_canvas()
	canvas.set_level_rules([], [])
	var messages: Array[String] = []
	canvas.placement_rejected.connect(func(message: String) -> void: messages.append(message))

	assert_eq(canvas.add_component("and_gate", Vector2i(2, 2)), "", "L01 规则下拒绝与门")
	assert_eq(canvas.get_graph().get_component_count(), 0, "拒绝后图不变")
	assert_true(canvas.get_last_message().contains("不允许"), "内部消息含拒绝原因")
	assert_eq(messages.size(), 1, "规则拒绝发出 placement_rejected")
	assert_true(messages[0].contains("与"), "信号消息使用可读类型名：%s" % messages[0])

	# 提示清除后再次尝试（相同消息）仍须再次可见，不吃去抖。
	canvas.add_component("and_gate", Vector2i(2, 2))
	assert_eq(messages.size(), 2, "连续相同拒绝重复发出信号")

	# 白名单内类型可正常放置。
	canvas.set_level_rules([], ["and_gate"])
	assert_true(canvas.add_component("and_gate", Vector2i(2, 2)) != "", "白名单内可放置")
	canvas.free()
	done()


# ---------------------------------------------------------------------------
# 求值 → 视图绑定（T-019 / AC-001-1、AC-001-4、AC-002-10、AC-007-2）
# ---------------------------------------------------------------------------

func test_switch_toggle_updates_levels_and_wire_within_frame() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	assert_true(bool(canvas.connect_ports(switch_id, "out", lamp_id, "in")["ok"]), "开关→灯连线成功")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	assert_true(wire_id != "", "可定位导线")

	var switch_view: Variant = canvas.get_component_view(switch_id)
	var lamp_view: Variant = canvas.get_component_view(lamp_id)
	assert_false(switch_view.is_high(), "开关初始为低电平")
	assert_false(lamp_view.is_high(), "灯初始为灭")
	assert_false(canvas.get_wire_high(wire_id), "导线初始为低电平")

	var before: int = canvas.get_evaluator().get_evaluation_count()
	canvas.toggle_component_state(switch_id)

	# 开关切换同步触发脏求值，返回后同一帧（不跨帧）完成视图回写。
	assert_true(switch_view.is_high(), "开关切换后视图输出电平为高")
	assert_true(lamp_view.is_high(), "灯在同一帧点亮")
	assert_true(lamp_view.is_lamp_lit(), "灯点亮状态可读")
	assert_true(canvas.get_wire_high(wire_id), "导线切换为高电平颜色")
	assert_true(
		canvas.get_evaluator().get_evaluation_count() > before,
		"开关切换触发一次求值"
	)
	canvas.free()
	done()


func test_delete_wire_zeroes_downstream_views() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	canvas.toggle_component_state(switch_id)
	assert_true(canvas.get_component_view(lamp_id).is_high(), "删线前灯亮")

	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	canvas.select_wire(wire_id)
	assert_true(canvas.delete_selected(), "删除选中导线成功")

	assert_eq(canvas.get_wire_count(), 0, "导线已从模型移除")
	assert_false(canvas.get_component_view(lamp_id).is_high(), "删线后下游灯灭")
	assert_false(canvas.get_component_view(lamp_id).is_lamp_lit(), "删线后灯不再点亮")
	assert_true(canvas.get_component_view(switch_id).is_high(), "开关自身仍为开")

	# 重新连线后下游恢复（图的再次变更同样触发求值）。
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	assert_true(canvas.get_component_view(lamp_id).is_high(), "重新连线后灯再次点亮")
	canvas.free()
	done()


func test_gate_views_follow_evaluator() -> void:
	var cases: Array = [
		{"type": "and_gate", "a": false, "b": true, "expect": false},
		{"type": "and_gate", "a": true, "b": true, "expect": true},
		{"type": "or_gate", "a": false, "b": true, "expect": true},
		{"type": "or_gate", "a": false, "b": false, "expect": false},
		{"type": "not_gate", "a": false, "b": false, "expect": true},
		{"type": "not_gate", "a": true, "b": false, "expect": false},
		{"type": "xor_gate", "a": true, "b": false, "expect": true},
		{"type": "xor_gate", "a": true, "b": true, "expect": false},
	]
	for case in cases:
		var canvas = _new_canvas()
		var switch_a: String = canvas.add_component("input_switch", Vector2i(2, 2))
		var switch_b: String = canvas.add_component("input_switch", Vector2i(2, 6))
		var gate_id: String = canvas.add_component(String(case["type"]), Vector2i(6, 4))
		var lamp_id: String = canvas.add_component("output_lamp", Vector2i(10, 4))
		canvas.connect_ports(switch_a, "out", gate_id, "a")
		if String(case["type"]) != "not_gate":
			canvas.connect_ports(switch_b, "out", gate_id, "b")
		canvas.connect_ports(gate_id, "out", lamp_id, "in")

		canvas.set_component_state(switch_a, bool(case["a"]))
		canvas.set_component_state(switch_b, bool(case["b"]))
		assert_eq(
			canvas.get_component_view(gate_id).is_high(),
			bool(case["expect"]),
			"%s 门输出视图电平 a=%s b=%s" % [case["type"], case["a"], case["b"]]
		)
		assert_eq(
			canvas.get_component_view(lamp_id).is_high(),
			bool(case["expect"]),
			"%s 下游灯视图" % case["type"]
		)
		canvas.free()
	done()


func test_feedback_loop_marks_oscillating_without_hanging() -> void:
	var canvas = _new_canvas()
	var not_id: String = canvas.add_component("not_gate", Vector2i(2, 2))
	assert_true(bool(canvas.connect_ports(not_id, "out", not_id, "a")["ok"]), "允许 NOT 自反馈连线")

	assert_true(canvas.get_evaluator().is_oscillating(not_id), "反馈环被标记为振荡")
	assert_true(canvas.get_component_view(not_id).is_error(), "振荡元件显示红色边框")
	assert_true(canvas.get_evaluator().get_round_count() <= 50, "有限轮次内结束，不卡死")
	canvas.free()
	done()


func test_evaluator_caches_when_idle_and_recomputes_on_change() -> void:
	var canvas = _new_canvas()
	canvas.add_component("input_switch", Vector2i(2, 2))
	var evaluator: Variant = canvas.get_evaluator()
	assert_true(evaluator != null, "画布实例化求值器")
	var count_after_add: int = evaluator.get_evaluation_count()

	# 无图变更时重复读取只命中缓存，不触发全量重算（不每帧重算）。
	evaluator.evaluate_dirty()
	evaluator.evaluate_dirty()
	assert_eq(evaluator.get_evaluation_count(), count_after_add, "空闲读取命中缓存")

	canvas.add_component("output_lamp", Vector2i(8, 2))
	assert_true(evaluator.get_evaluation_count() > count_after_add, "图变更后重新求值")
	canvas.free()
	done()


func test_editor_and_level_scenes_bind_canvas_evaluator() -> void:
	# 编辑器场景：画布自带求值器，开关切换点亮灯。
	var editor = EditorScene.instantiate()
	editor.ensure_ready()
	var editor_canvas: Variant = editor.get_editor_canvas()
	assert_true(editor_canvas != null, "编辑器挂载画布")
	if editor_canvas != null:
		editor_canvas.ensure_ready()
		assert_true(editor_canvas.get_evaluator() != null, "编辑器画布持有求值器")
		var switch_id: String = editor_canvas.add_component("input_switch", Vector2i(2, 2))
		var lamp_id: String = editor_canvas.add_component("output_lamp", Vector2i(8, 2))
		editor_canvas.connect_ports(switch_id, "out", lamp_id, "in")
		editor_canvas.toggle_component_state(switch_id)
		assert_true(editor_canvas.get_component_view(lamp_id).is_high(), "编辑器画布灯随开关点亮")
	editor.free()

	# 关卡玩法场景：复用同一 canvas.tscn，同样获得求值绑定。
	var level_scene: PackedScene = preload("res://scenes/levels/level_play.tscn")
	var play = level_scene.instantiate()
	play.ensure_ready()
	var level_canvas: Variant = play.get_node_or_null("Canvas")
	assert_true(level_canvas != null, "关卡场景挂载画布")
	if level_canvas != null:
		level_canvas.ensure_ready()
		assert_true(level_canvas.get_evaluator() != null, "关卡画布持有求值器")
	play.free()
	done()


func test_level_judgment_uses_copy_and_keeps_canvas_views() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 2))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	canvas.toggle_component_state(switch_id)
	assert_true(canvas.get_component_view(lamp_id).is_high(), "玩家画布灯亮")

	var level = LevelDefScript.new()
	var level_error: String = level.from_dict({
		"schema_version": 1,
		"id": "T19",
		"order": 1,
		"title": "求值绑定测试",
		"hint": "开关接灯",
		"allowed_components": [],
		"fixed_components": [
			{"id": switch_id, "type": "input_switch", "pos": {"x": 2, "y": 2}, "state": false},
			{"id": lamp_id, "type": "output_lamp", "pos": {"x": 8, "y": 2}},
		],
		"goal": {
			"type": "truth_table",
			"inputs": [{"component": switch_id, "key": "A"}],
			"outputs": [{"component": lamp_id, "key": "Y"}],
			"table": [
				{"A": false, "Y": false},
				{"A": true, "Y": true},
			],
		},
	})
	assert_eq(level_error, "", "测试关卡数据可加载")

	var result: Dictionary = TruthTableCheckerScript.check(canvas.get_graph(), level)
	assert_true(bool(result.get("ok", false)), "判定在电路副本上通过")
	assert_true(canvas.get_component_state(switch_id), "判定不改变玩家开关状态")
	assert_true(canvas.get_component_view(lamp_id).is_high(), "判定不改变玩家画布视图")
	canvas.free()
	done()


# ---------------------------------------------------------------------------
# 撤销/重做与整图载入后的视图刷新（T-026 / AC-001-1、AC-002-10）
# 断言读取视图层：ComponentView 电平/灯状态、WireView 导线高电平与折线、手柄视图点。
# 目的：若「撤销/重做」「整图载入」只改模型而不刷视图，这些用例必须变红。
# ---------------------------------------------------------------------------

func _wire_view_of(canvas):
	canvas.ensure_ready()
	return canvas.get_node_or_null("World/Wires")


func test_undo_redo_refreshes_component_and_wire_views() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(10, 2))
	assert_true(bool(canvas.connect_ports(switch_id, "out", lamp_id, "in")["ok"]), "开关→灯连线成功")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	assert_true(wire_id != "", "可定位导线")
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(160, 96)]), "设置弯折点成功")
	canvas.toggle_component_state(switch_id)

	assert_true(canvas.get_component_view(switch_id).is_high(), "开关打开后视图为高")
	assert_true(canvas.get_component_view(lamp_id).is_high(), "灯视图为高")
	assert_true(canvas.get_component_view(lamp_id).is_lamp_lit(), "灯点亮")
	assert_true(canvas.get_wire_high(wire_id), "导线视图为高电平色")
	var wire_view: Variant = _wire_view_of(canvas)
	assert_true(wire_view != null, "可读取导线视图")
	assert_true(wire_view.get_wire_points(wire_id).has(Vector2(160, 96)), "导线视图含弯折点")

	var eval_before: int = canvas.get_evaluator().get_evaluation_count()

	# 撤销开关切换：回到关闭状态，导线仍在，组件/灯/导线视图立即回落。
	assert_true(canvas.undo(), "撤销开关切换")
	assert_true(canvas.get_evaluator().get_evaluation_count() > eval_before, "撤销后触发求值")
	assert_false(canvas.get_component_view(switch_id).is_high(), "撤销后开关视图回落为低")
	assert_false(canvas.get_component_view(lamp_id).is_high(), "撤销后灯视图回落为低")
	assert_false(canvas.get_component_view(lamp_id).is_lamp_lit(), "撤销后灯不再点亮")
	assert_false(canvas.get_wire_high(wire_id), "撤销后导线视图回落为低电平色")
	assert_eq(canvas.get_wire_count(), 1, "撤销开关切换不删除导线")
	assert_eq(canvas.get_wire_waypoints(wire_id)[0], Vector2i(160, 96), "撤销快照保留弯折点")
	assert_true(wire_view.get_wire_points(wire_id).has(Vector2(160, 96)), "撤销后导线视图仍含弯折点")

	# 撤销会清空选择；重新选中后手柄必须由视图层重建。
	canvas.select_wire(wire_id)
	assert_true(canvas.get_wire_handle_view_points().size() > 0, "重新选中后视图收到手柄")
	var found_waypoint: bool = false
	for entry in canvas.get_wire_handle_entries(wire_id):
		if String(entry["kind"]) == "waypoint" and Vector2(entry["position"]) == Vector2(160, 96):
			found_waypoint = true
	assert_true(found_waypoint, "弯折点手柄位置正确")
	# 视图实际收到的带类型手柄：端点 / 弯折点 / 中点各至少一条。
	var view_entries: Array = wire_view.get_handle_entries()
	var view_endpoint: bool = false
	var view_waypoint: bool = false
	var view_midpoint: bool = false
	for entry in view_entries:
		var kind: String = String(entry["kind"])
		var position: Vector2 = Vector2(entry["position"])
		if kind == "endpoint" and position == Vector2(128, 96):
			view_endpoint = true
		if kind == "waypoint" and position == Vector2(160, 96):
			view_waypoint = true
		if kind == "midpoint" and position == Vector2(144, 96):
			view_midpoint = true
	assert_true(view_endpoint, "视图手柄含输出端点")
	assert_true(view_waypoint, "视图手柄含弯折点")
	assert_true(view_midpoint, "视图手柄含首段中点")

	# 再撤销一步：弯折点被移除，视图折线回到默认直线。
	assert_true(canvas.undo(), "撤销弯折点")
	assert_false(wire_view.get_wire_points(wire_id).has(Vector2(160, 96)), "撤销后导线视图不含旧弯折点")
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 0, "模型弯折点已清空")

	# 再撤销一步：连线被移除，模型与导线视图都不残留旧导线。
	assert_true(canvas.undo(), "撤销连线")
	assert_eq(canvas.get_wire_count(), 0, "撤销连线后无导线")
	assert_eq(wire_view.get_wire_count(), 0, "导线视图不残留旧导线")
	assert_false(canvas.get_component_view(lamp_id).is_high(), "撤销连线后灯仍灭")

	# 重做三步：连线 → 弯折点 → 开关打开，视图逐步恢复，最终高电平。
	assert_true(canvas.redo(), "重做连线")
	assert_eq(canvas.get_wire_count(), 1, "重做后导线恢复")
	assert_eq(wire_view.get_wire_count(), 1, "导线视图恢复")
	assert_false(canvas.get_wire_high(wire_id), "开关仍关闭时导线为低")
	assert_true(canvas.redo(), "重做弯折点")
	assert_eq(canvas.get_wire_waypoints(wire_id)[0], Vector2i(160, 96), "重做后弯折点恢复")
	assert_true(canvas.redo(), "重做开关切换")
	assert_true(canvas.get_component_view(switch_id).is_high(), "重做后开关视图为高")
	assert_true(canvas.get_component_view(lamp_id).is_high(), "重做后灯视图为高")
	assert_true(canvas.get_component_view(lamp_id).is_lamp_lit(), "重做后灯点亮")
	assert_true(canvas.get_wire_high(wire_id), "重做后导线视图为高电平色")
	assert_true(wire_view.get_wire_points(wire_id).has(Vector2(160, 96)), "重做后导线视图含弯折点")
	canvas.free()
	done()


func test_load_graph_replaces_views_without_stale_state_and_keeps_hops_and_waypoints() -> void:
	var canvas = _new_canvas()
	var old_switch: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var old_lamp: String = canvas.add_component("output_lamp", Vector2i(10, 2))
	canvas.connect_ports(old_switch, "out", old_lamp, "in")
	var old_wire: String = _wire_id_by_from(canvas, old_switch)
	canvas.toggle_component_state(old_switch)
	assert_true(canvas.get_wire_high(old_wire), "旧图导线为高电平")
	var old_ids: Array = canvas.get_component_ids()
	assert_eq(old_ids.size(), 2, "旧图 2 个元件")
	var wire_view: Variant = _wire_view_of(canvas)
	assert_true(wire_view != null, "可读取导线视图")

	# 另一份图：开着的开关 → 灯 A（高），AND → 灯 B（低）的竖线正交跨过水平线；
	# 水平线带一个弯折点，用于验证载入后 waypoints/手柄/跨桥几何都随视图刷新。
	var doc_graph = CircuitGraphScript.new("loaded_doc", "载入测试", "")
	assert_eq(doc_graph.add_component("new_switch", "input_switch", Vector2i(2, 2), 0, true), "", "新图开关")
	assert_eq(doc_graph.add_component("new_lamp_a", "output_lamp", Vector2i(10, 2)), "", "新图灯 A")
	assert_eq(doc_graph.add_component("new_gate", "and_gate", Vector2i(6, 6)), "", "新图与门")
	assert_eq(doc_graph.add_component("new_lamp_b", "output_lamp", Vector2i(8, 0)), "", "新图灯 B")
	assert_true(
		bool(doc_graph.connect_ports("new_switch", "out", "new_lamp_a", "in", "new_wire_h")["ok"]),
		"新图水平线"
	)
	assert_true(
		bool(doc_graph.connect_ports("new_gate", "out", "new_lamp_b", "in", "new_wire_v")["ok"]),
		"新图竖线"
	)
	assert_eq(doc_graph.set_wire_waypoints("new_wire_h", [Vector2i(160, 96)]), "", "新图弯折点")

	var eval_before: int = canvas.get_evaluator().get_evaluation_count()
	assert_eq(canvas.load_graph(doc_graph.to_dict()), "", "整图载入成功")
	assert_true(canvas.get_evaluator().get_evaluation_count() > eval_before, "整图载入触发求值")

	# 旧图元件/导线视图不残留（尤其旧灯与旧导线）。
	assert_eq(canvas.get_component_view(old_switch), null, "旧开关视图已移除")
	assert_eq(canvas.get_component_view(old_lamp), null, "旧灯视图已移除")
	var ids: Array = canvas.get_component_ids()
	assert_eq(ids.size(), 4, "视图只剩新图 4 个元件")
	for old_id in old_ids:
		assert_false(ids.has(old_id), "旧元件视图不残留：%s" % old_id)
	assert_eq(canvas.get_wire_count(), 2, "模型只剩新图 2 条导线")
	assert_eq(wire_view.get_wire_count(), 2, "导线视图只剩新图 2 条导线")
	assert_false(canvas.get_wire_high(old_wire), "旧导线不再承载高电平")
	assert_true(canvas.get_wire_points(old_wire).is_empty(), "旧导线折线已清空（模型）")
	assert_true(wire_view.get_wire_points(old_wire).is_empty(), "旧导线折线已清空（WireView 视图）")

	# 新图视图电平/灯/导线颜色与新图一致。
	assert_true(canvas.get_component_view("new_switch").is_high(), "新开关视图为高")
	assert_true(canvas.get_component_view("new_lamp_a").is_high(), "新灯 A 视图为高")
	assert_true(canvas.get_component_view("new_lamp_a").is_lamp_lit(), "新灯 A 点亮")
	assert_false(canvas.get_component_view("new_gate").is_high(), "新与门输入悬空输出低")
	assert_false(canvas.get_component_view("new_lamp_b").is_high(), "新灯 B 灭")
	assert_true(canvas.get_wire_high("new_wire_h"), "新高电平导线为高电平色")
	assert_false(canvas.get_wire_high("new_wire_v"), "新低电平导线为低电平色")

	# 弯折点 + 手柄：载入后未选中无手柄，选中后由视图层重建。
	assert_eq(canvas.get_wire_waypoints("new_wire_h")[0], Vector2i(160, 96), "载入保留弯折点")
	assert_eq(canvas.get_wire_handle_view_points().size(), 0, "载入后未选中无残留手柄")
	canvas.select_wire("new_wire_h")
	assert_true(canvas.get_wire_handle_view_points().size() > 0, "选中新导线后视图收到手柄")
	var found_waypoint: bool = false
	for entry in canvas.get_wire_handle_entries("new_wire_h"):
		if String(entry["kind"]) == "waypoint" and Vector2(entry["position"]) == Vector2(160, 96):
			found_waypoint = true
	assert_true(found_waypoint, "载入后弯折点手柄位置正确")
	# 视图实际收到的带类型手柄：端点 / 弯折点 / 中点各至少一条。
	var view_entries: Array = wire_view.get_handle_entries()
	var view_endpoint: bool = false
	var view_waypoint: bool = false
	var view_midpoint: bool = false
	for entry in view_entries:
		var kind: String = String(entry["kind"])
		var position: Vector2 = Vector2(entry["position"])
		if kind == "endpoint" and position == Vector2(128, 96):
			view_endpoint = true
		if kind == "waypoint" and position == Vector2(160, 96):
			view_waypoint = true
		if kind == "midpoint" and position == Vector2(144, 96):
			view_midpoint = true
	assert_true(view_endpoint, "载入后视图手柄含输出端点")
	assert_true(view_waypoint, "载入后视图手柄含弯折点")
	assert_true(view_midpoint, "载入后视图手柄含首段中点")

	# 跨桥：视图层折线（含弯折点）仍构成正交交叉，后绘制竖线可插入跨桥。
	var horizontal: PackedVector2Array = wire_view.get_wire_points("new_wire_h")
	var vertical: PackedVector2Array = wire_view.get_wire_points("new_wire_v")
	assert_true(horizontal.has(Vector2(160, 96)), "视图层水平线含弯折点")
	var hopped: PackedVector2Array = WireViewScript.compute_hops(vertical, [horizontal])
	assert_true(hopped.size() > vertical.size(), "载入后跨桥几何仍成立")
	assert_true(hopped.has(Vector2(256, 108)), "载入后跨桥绕行点正确")
	canvas.free()
	done()


# ---------------------------------------------------------------------------
# 导线双击删除与中点弯折（T-025 / AC-002-11、AC-002-12、AC-002-8 手柄不因桥增加）
# ---------------------------------------------------------------------------

func _wire_midpoint(canvas, wire_id: String) -> Vector2:
	var points: PackedVector2Array = canvas.get_wire_points(wire_id)
	if points.size() < 2:
		return Vector2.ZERO
	return (points[0] + points[1]) * 0.5


func test_mouse_double_click_wire_deletes_and_undo_restores() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	assert_eq(canvas.get_wire_count(), 1, "先建立一条导线")
	canvas.toggle_component_state(switch_id)
	assert_true(canvas.get_component_view(lamp_id).is_high(), "双击删除前灯亮")

	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.double_click = true
	event.position = _wire_midpoint(canvas, wire_id)
	canvas._gui_input(event)

	assert_eq(canvas.get_wire_count(), 0, "鼠标双击导线直接删除")
	assert_false(canvas.get_component_view(lamp_id).is_high(), "删除后触发求值刷新、下游灯灭")
	assert_true(canvas.can_undo(), "双击删除进入撤销栈")
	assert_true(canvas.undo(), "可撤销双击删除")
	assert_eq(canvas.get_wire_count(), 1, "撤销后导线恢复")
	assert_true(canvas.get_graph().has_wire(wire_id), "撤销后导线 id 一致")
	assert_true(canvas.redo(), "可重做双击删除")
	assert_eq(canvas.get_wire_count(), 0, "重做后导线再次删除")
	canvas.free()
	done()


func test_touch_double_tap_wire_respects_interval_threshold() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	var point: Vector2 = _wire_midpoint(canvas, wire_id)

	assert_false(canvas.register_wire_tap(wire_id, 1000, point), "首次点击只选中，不删除")
	assert_eq(canvas.get_wire_count(), 1, "单次点击保留导线")
	assert_false(canvas.register_wire_tap(wire_id, 2000, point), "间隔超过阈值不视为双击")
	assert_eq(canvas.get_wire_count(), 1, "超时点击不删除导线")
	assert_true(canvas.register_wire_tap(wire_id, 2200, point), "阈值内二次点击删除导线")
	assert_eq(canvas.get_wire_count(), 0, "触屏双触删除该导线")
	assert_true(canvas.undo(), "触屏删除可撤销")
	assert_eq(canvas.get_wire_count(), 1, "撤销后导线恢复")
	canvas.free()
	done()


func test_handle_drag_inserts_and_moves_waypoint_with_undo() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	canvas.select_wire(wire_id)

	var points: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_eq(canvas.get_wire_handle_points(wire_id).size(), points.size() - 1, "每条逻辑线段一个中点手柄")
	var insert_point: Vector2i = Vector2i(145, 73)
	assert_true(canvas.drag_wire_handle(wire_id, 0, insert_point), "拖动第一段中点插入弯折点")
	var waypoints: Array = canvas.get_wire_waypoints(wire_id)
	assert_eq(waypoints.size(), 1, "插入一个弯折点")
	assert_eq(waypoints[0], insert_point, "弯折点为整数像素坐标，不吸附 32px 网格")

	points = canvas.get_wire_points(wire_id)
	assert_eq(canvas.get_wire_handle_points(wire_id).size(), points.size() - 1, "弯折后手柄数跟随逻辑线段")
	for index in range(1, points.size()):
		assert_true(
			is_equal_approx(points[index - 1].x, points[index].x)
			or is_equal_approx(points[index - 1].y, points[index].y),
			"弯折后折线保持正交（第 %d 段）" % index
		)

	# 直接拖动弯折点手柄：移动同一个 waypoints[0]，不新增点（T-028 / AC-002-15）。
	assert_true(
		canvas.drag_wire_handle_entry(wire_id, "waypoint", 0, Vector2i(160, 96)),
		"直接拖动弯折点手柄移动该点"
	)
	waypoints = canvas.get_wire_waypoints(wire_id)
	assert_eq(waypoints.size(), 1, "移动弯折点不新增弯折点")
	assert_eq(waypoints[0], Vector2i(160, 96), "弯折点移动到新整数像素坐标")

	assert_true(canvas.undo(), "可撤销移动弯折点")
	assert_eq(canvas.get_wire_waypoints(wire_id)[0], insert_point, "撤销回到上一个弯折位置")
	assert_true(canvas.undo(), "可撤销插入弯折点")
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 0, "撤销后恢复默认路由")
	assert_true(canvas.redo(), "可重做插入弯折点")
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 1, "重做后弯折点恢复")
	canvas.free()
	done()


func test_handle_count_ignores_cross_bridge_decorations() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_right: String = canvas.add_component("output_lamp", Vector2i(10, 2))
	var gate_id: String = canvas.add_component("and_gate", Vector2i(6, 6))
	var lamp_bottom: String = canvas.add_component("output_lamp", Vector2i(8, 0))
	canvas.connect_ports(switch_id, "out", lamp_right, "in")
	canvas.connect_ports(gate_id, "out", lamp_bottom, "in")

	var horizontal_id: String = _wire_id_by_from(canvas, switch_id)
	var vertical_id: String = _wire_id_by_from(canvas, gate_id)
	var horizontal: PackedVector2Array = canvas.get_wire_points(horizontal_id)
	var logical: PackedVector2Array = canvas.get_wire_points(vertical_id)
	var hopped: PackedVector2Array = WireViewScript.compute_hops(logical, [horizontal])
	assert_true(hopped.size() > logical.size(), "后绘制导线在交叉处插入跨桥点")

	canvas.select_wire(vertical_id)
	assert_eq(canvas.get_wire_handle_points(vertical_id).size(), 1, "带跨桥的直线导线仍只有一个中点手柄")
	assert_eq(
		canvas.get_wire_handle_points(vertical_id).size(),
		logical.size() - 1,
		"手柄数等于逻辑线段数，不因跨桥增加"
	)
	canvas.free()
	done()


# ---------------------------------------------------------------------------
# 导线手柄对齐 draw.io（T-028 / AC-002-15）
# ---------------------------------------------------------------------------

func _entries_of_kind(entries: Array, kind: String) -> Array:
	var result: Array = []
	for entry in entries:
		if String(entry["kind"]) == kind:
			result.append(entry)
	return result


func _is_orthogonal(points: PackedVector2Array) -> bool:
	for index in range(1, points.size()):
		if not (
			is_equal_approx(points[index - 1].x, points[index].x)
			or is_equal_approx(points[index - 1].y, points[index].y)
		):
			return false
	return true


func test_handle_entries_include_three_kinds_with_correct_positions() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(145, 73)]), "设置 1 个像素弯折点")
	canvas.select_wire(wire_id)

	var entries: Array = canvas.get_wire_handle_entries(wire_id)
	var endpoints: Array = _entries_of_kind(entries, "endpoint")
	var waypoints: Array = _entries_of_kind(entries, "waypoint")
	var midpoints: Array = _entries_of_kind(entries, "midpoint")
	assert_eq(endpoints.size(), 2, "两端各一个端点手柄")
	assert_eq(waypoints.size(), 1, "已有弯折点各有独立手柄")
	assert_eq(midpoints.size(), canvas.get_wire_points(wire_id).size() - 1, "每条逻辑线段一个中点手柄")

	assert_eq(Vector2(endpoints[0]["position"]), canvas.get_port_world_position(switch_id, "out"), "输出端端点坐标正确")
	assert_eq(Vector2(endpoints[1]["position"]), canvas.get_port_world_position(lamp_id, "in"), "输入端端点坐标正确")
	assert_eq(Vector2(waypoints[0]["position"]), Vector2(145, 73), "弯折点手柄落在整数像素坐标")
	assert_eq(int(waypoints[0]["index"]), 0, "弯折点手柄带 waypoints 下标")

	# 中点位置正确：每个中点都落在导线上（到某段距离为 0）。
	var points: PackedVector2Array = canvas.get_wire_points(wire_id)
	for entry in midpoints:
		var mid: Vector2 = Vector2(entry["position"])
		var on_wire: bool = false
		for seg in range(1, points.size()):
			if WireViewScript.distance_to_segment(mid, points[seg - 1], points[seg]) <= 0.001:
				on_wire = true
				break
		assert_true(on_wire, "中点手柄位于导线上")

	# 旧语义保留：只返回中点，且视图收到的也是中点（不含端点/弯折点）。
	assert_eq(canvas.get_wire_handle_points(wire_id).size(), midpoints.size(), "get_wire_handle_points 仍只返回中点")
	assert_eq(canvas.get_wire_handle_view_points().size(), midpoints.size(), "视图手柄点仍只含中点")
	for point in canvas.get_wire_handle_points(wire_id):
		assert_true(Vector2(point).distance_to(Vector2(145, 73)) > 0.001, "中点集合不含弯折点")
	canvas.free()
	done()


func test_handle_priority_waypoint_over_midpoint() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(10, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	# 直线导线上把弯折点放在靠近输入端的位置，使末段中点与弯折点命中区重叠。
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(315, 128)]), "设置靠近端口的弯折点")
	canvas.select_wire(wire_id)

	var handle: Dictionary = canvas.call("_find_handle_at", Vector2(316, 128))
	assert_false(handle.is_empty(), "重叠区域命中手柄")
	assert_eq(String(handle["kind"]), "waypoint", "弯折点优先于中点")
	assert_eq(int(handle["index"]), 0, "命中正确弯折点下标")

	var endpoint_hit: Dictionary = canvas.call("_find_handle_at", canvas.get_port_world_position(switch_id, "out"))
	assert_true(endpoint_hit.is_empty() or String(endpoint_hit["kind"]) != "endpoint", "端点手柄不参与拖动命中")
	canvas.free()
	done()


func test_drag_waypoint_handle_moves_point_without_adding_and_undo() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(200, 150)]), "预置弯折点")
	canvas.select_wire(wire_id)

	# 真实指针路径：按在弯折点手柄上 → 拖到整数像素 → 松手。
	canvas.apply_pointer_action({"type": "press", "position": Vector2(200, 150)})
	canvas.apply_pointer_action({"type": "move", "position": Vector2(145, 73)})
	canvas.apply_pointer_action({"type": "release", "position": Vector2(145, 73), "gesture": "select_wire"})

	var waypoints: Array = canvas.get_wire_waypoints(wire_id)
	assert_eq(waypoints.size(), 1, "直接拖弯折点不新增弯折点")
	assert_eq(waypoints[0], Vector2i(145, 73), "弯折点移动到光标下的整数像素坐标")
	assert_true(_is_orthogonal(canvas.get_wire_points(wire_id)), "拖弯折点后路径保持正交")
	assert_eq(canvas.get_wire_count(), 1, "拖弯折点不删导线")

	assert_true(canvas.undo(), "可撤销弯折点移动")
	assert_eq(canvas.get_wire_waypoints(wire_id)[0], Vector2i(200, 150), "撤销回到原弯折位置")
	canvas.free()
	done()


func test_drag_midpoint_inserts_once_then_same_handle_follows() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	canvas.select_wire(wire_id)
	var handles: Array = canvas.get_wire_handle_points(wire_id)
	assert_true(handles.size() >= 1, "选中后有中点手柄")
	var undo_before: int = canvas.get_undo_count()

	canvas.apply_pointer_action({"type": "press", "position": Vector2(handles[0])})
	canvas.apply_pointer_action({"type": "move", "position": Vector2(145, 73)})
	var after_first: Array = canvas.get_wire_waypoints(wire_id)
	assert_eq(after_first.size(), 1, "第一次 move 只插入 1 个弯折点")
	assert_eq(after_first[0], Vector2i(145, 73), "插入点为整数像素，不被吸到 32px 网格")

	canvas.apply_pointer_action({"type": "move", "position": Vector2(160, 96)})
	var after_second: Array = canvas.get_wire_waypoints(wire_id)
	assert_eq(after_second.size(), 1, "同一手柄继续跟手，不叠加第二个点")
	assert_eq(after_second[0], Vector2i(160, 96), "同一弯折点跟随光标移动")

	canvas.apply_pointer_action({"type": "release", "position": Vector2(160, 96), "gesture": "select_wire"})
	assert_eq(canvas.get_undo_count(), undo_before + 1, "一次完整拖动只提交一步撤销")
	assert_true(_is_orthogonal(canvas.get_wire_points(wire_id)), "插入后路径保持正交")
	canvas.free()
	done()


# --- T-028 用户实测痛点：抓取不跳变 / 插入后不重复描线 ---

func _segment_overlap_length(a1: Vector2, a2: Vector2, b1: Vector2, b2: Vector2) -> float:
	var a_horizontal: bool = is_equal_approx(a1.y, a2.y)
	var b_horizontal: bool = is_equal_approx(b1.y, b2.y)
	if a_horizontal != b_horizontal:
		return 0.0
	if a_horizontal:
		if not is_equal_approx(a1.y, b1.y):
			return 0.0
		var a_low: float = minf(a1.x, a2.x)
		var a_high: float = maxf(a1.x, a2.x)
		var b_low: float = minf(b1.x, b2.x)
		var b_high: float = maxf(b1.x, b2.x)
		return maxf(0.0, minf(a_high, b_high) - maxf(a_low, b_low))
	if not is_equal_approx(a1.x, b1.x):
		return 0.0
	var a_low_y: float = minf(a1.y, a2.y)
	var a_high_y: float = maxf(a1.y, a2.y)
	var b_low_y: float = minf(b1.y, b2.y)
	var b_high_y: float = maxf(b1.y, b2.y)
	return maxf(0.0, minf(a_high_y, b_high_y) - maxf(a_low_y, b_low_y))


## 任意两段非相邻线段是否沿同一直线重叠（含反向折返），重叠长度 > 0.01 即视为重复描线。
func _has_repeated_segment(points: PackedVector2Array) -> bool:
	for i in range(1, points.size()):
		for j in range(i + 1, points.size()):
			if _segment_overlap_length(points[i - 1], points[i], points[j - 1], points[j]) > 0.01:
				return true
	return false


func test_midpoint_grab_keeps_handle_under_pointer_without_grid_snap() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(10, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	canvas.select_wire(wire_id)
	var handles: Array = canvas.get_wire_handle_points(wire_id)
	assert_eq(handles.size(), 1, "直线导线一个中点手柄")
	var midpoint: Vector2 = Vector2(handles[0])

	# 按下瞬间不改模型：手柄不跳走、不吸网格。
	canvas.apply_pointer_action({"type": "press", "position": midpoint})
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 0, "按下中点手柄不立即插入/跳变")
	canvas.apply_pointer_action({"type": "move", "position": Vector2(200.4, 90.6)})
	var waypoints: Array = canvas.get_wire_waypoints(wire_id)
	assert_eq(waypoints.size(), 1, "移动后才插入一个弯折点")
	assert_eq(waypoints[0], Vector2i(200, 91), "坐标为四舍五入后的整数像素，不是 32px 网格")

	# 拖动中弯折点手柄始终在（取整后的）指针下。
	var waypoint_entries: Array = _entries_of_kind(canvas.get_wire_handle_entries(wire_id), "waypoint")
	assert_eq(waypoint_entries.size(), 1, "拖动中弯折点手柄存在")
	assert_eq(Vector2(waypoint_entries[0]["position"]), Vector2(200, 91), "弯折点手柄跟随指针")

	canvas.apply_pointer_action({"type": "move", "position": Vector2(201.6, 89.4)})
	waypoints = canvas.get_wire_waypoints(wire_id)
	assert_eq(waypoints.size(), 1, "继续跟手不叠加第二个点")
	assert_eq(waypoints[0], Vector2i(202, 89), "同一弯折点随指针更新")
	canvas.apply_pointer_action({"type": "release", "position": Vector2(202, 89), "gesture": "select_wire"})
	assert_true(canvas.undo(), "可撤销该拖动")
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 0, "撤销后回到无弯折点")
	canvas.free()
	done()


func test_waypoint_grab_keeps_handle_under_pointer() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(10, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(200, 90)]), "预置弯折点")
	canvas.select_wire(wire_id)

	canvas.apply_pointer_action({"type": "press", "position": Vector2(200, 90)})
	assert_eq(canvas.get_wire_waypoints(wire_id)[0], Vector2i(200, 90), "按下弯折点手柄不跳走")
	canvas.apply_pointer_action({"type": "move", "position": Vector2(205.7, 95.2)})
	assert_eq(canvas.get_wire_waypoints(wire_id)[0], Vector2i(206, 95), "弯折点跟手到整数像素")
	canvas.apply_pointer_action({"type": "release", "position": Vector2(206, 95), "gesture": "select_wire"})
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 1, "拖弯折点不新增点")
	canvas.free()
	done()


func test_midpoint_insert_on_straight_wire_has_no_repeated_segment() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(10, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	canvas.select_wire(wire_id)

	# 拖前：直线导线 2 点、1 个中点手柄。
	var before: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_eq(before.size(), 2, "拖前直线导线为 2 点")
	assert_true(_is_orthogonal(before), "拖前保持水平直线")
	var midpoint: Vector2 = Vector2(canvas.get_wire_handle_points(wire_id)[0])

	canvas.apply_pointer_action({"type": "press", "position": midpoint})
	canvas.apply_pointer_action({"type": "move", "position": Vector2(200, 90)})

	# 拖中：只形成用户拖出的弯折点，路径正交且无重复描线。
	var during: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_eq(canvas.get_wire_waypoints(wire_id), [Vector2i(200, 90)], "拖中只有用户拖出的一个弯折点")
	assert_true(_is_orthogonal(during), "拖中路径保持正交")
	assert_false(_has_repeated_segment(during), "拖中没有任何一段被画两遍（无折返/重叠）")
	assert_true(during.has(Vector2(200, 90)), "拖中路径经过弯折点")
	assert_eq(during.size(), 6, "正交 + 水平进端口下只产生必要拐角（4 个）")

	canvas.apply_pointer_action({"type": "release", "position": Vector2(200, 90), "gesture": "select_wire"})
	var after: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_true(_is_orthogonal(after), "拖后路径保持正交")
	assert_false(_has_repeated_segment(after), "拖后没有任何一段被画两遍")
	assert_eq(after.size(), during.size(), "松手后路径不再变化")
	canvas.free()
	done()


func _point_inside_target_body(point: Vector2, port: Vector2) -> bool:
	# 输入端口在 64×64 灯体左边中点：灯体 x∈[port.x, port.x+64]，y∈[port.y-32, port.y+32]。
	return (
		point.x > port.x + 0.01
		and point.y > port.y - 32.0 + 0.01
		and point.y < port.y + 32.0 - 0.01
	)


func test_aligned_waypoint_detour_stays_outside_component_without_repeats() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(10, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	var input_port: Vector2 = canvas.get_port_world_position(lamp_id, "in")
	assert_eq(input_port, Vector2(320, 128), "反例输入端口在 x=320")
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(320, 88)]), "弯折点与端口 x 对齐")
	canvas.select_wire(wire_id)

	var points: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_true(_is_orthogonal(points), "对齐折返后仍正交")
	assert_false(_has_repeated_segment(points), "对齐折返后没有重复描线")
	assert_true(points.has(Vector2(320, 88)), "路径经过弯折点")
	for point in points:
		assert_false(_point_inside_target_body(point, input_port), "折线不进入目标元件矩形：%s" % point)
	assert_eq(points[points.size() - 1], input_port, "终点为输入端口")
	assert_true(
		is_equal_approx(points[points.size() - 1].y, points[points.size() - 2].y),
		"末段水平进入端口"
	)

	# 反例的新点序列：让格竖线在来源侧 x=288，不进入灯体。
	var expected: PackedVector2Array = PackedVector2Array([
		Vector2(128, 128), Vector2(208, 128), Vector2(208, 56), Vector2(320, 56),
		Vector2(320, 88), Vector2(288, 88), Vector2(288, 128), Vector2(320, 128),
	])
	assert_eq(points.size(), expected.size(), "绕行点数为 8")
	for index in range(expected.size()):
		assert_eq(points[index], expected[index], "绕行第 %d 点" % index)
	assert_true(points.has(Vector2(288, 88)) and points.has(Vector2(288, 128)), "让格在 x=288（来源侧）")
	canvas.free()
	done()


func test_aligned_waypoint_detour_handles_one_pixel_offset() -> void:
	for waypoint_x in [319, 321]:
		var canvas = _new_canvas()
		var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
		var lamp_id: String = canvas.add_component("output_lamp", Vector2i(10, 3))
		canvas.connect_ports(switch_id, "out", lamp_id, "in")
		var wire_id: String = _wire_id_by_from(canvas, switch_id)
		var input_port: Vector2 = canvas.get_port_world_position(lamp_id, "in")
		assert_true(
			canvas.set_wire_waypoints(wire_id, [Vector2i(int(waypoint_x), 88)]),
			"设置差 1px 的弯折点 %d" % waypoint_x
		)
		canvas.select_wire(wire_id)

		var points: PackedVector2Array = canvas.get_wire_points(wire_id)
		assert_true(_is_orthogonal(points), "差 1px 时仍正交")
		assert_false(_has_repeated_segment(points), "差 1px 时没有重复描线")
		assert_true(points.has(Vector2(float(waypoint_x), 88)), "差 1px 时路径经过弯折点")
		for point in points:
			assert_false(_point_inside_target_body(point, input_port), "差 1px 时不进入元件：%s" % point)
		assert_eq(points[points.size() - 1], input_port, "差 1px 时终点为输入端口")
		assert_true(
			is_equal_approx(points[points.size() - 1].y, points[points.size() - 2].y),
			"差 1px 时末段仍水平进端口"
		)
		canvas.free()
	done()


## 输入端口在元件左侧：灯体矩形 = x∈[port.x, port.x+64]、y∈[port.y-32, port.y+32]。
func _target_body_rect(port: Vector2) -> Rect2:
	return Rect2(Vector2(port.x, port.y - 32.0), Vector2(64.0, 64.0))


func _point_in_body_interior(point: Vector2, port: Vector2) -> bool:
	var body: Rect2 = _target_body_rect(port)
	return (
		point.x > body.position.x + 0.01
		and point.x < body.end.x - 0.01
		and point.y > body.position.y + 0.01
		and point.y < body.end.y - 0.01
	)


## 任一轴对齐线段是否穿过元件矩形内部（沿边/端点接触不算）。
func _segment_crosses_body_interior(a: Vector2, b: Vector2, port: Vector2) -> bool:
	var body: Rect2 = _target_body_rect(port)
	if is_equal_approx(a.y, b.y):
		if a.y <= body.position.y + 0.01 or a.y >= body.end.y - 0.01:
			return false
		var lo: float = minf(a.x, b.x)
		var hi: float = maxf(a.x, b.x)
		return minf(hi, body.end.x) - maxf(lo, body.position.x) > 0.01
	if is_equal_approx(a.x, b.x):
		if a.x <= body.position.x + 0.01 or a.x >= body.end.x - 0.01:
			return false
		var lo_y: float = minf(a.y, b.y)
		var hi_y: float = maxf(a.y, b.y)
		return minf(hi_y, body.end.y) - maxf(lo_y, body.position.y) > 0.01
	return false


func _segments_cross_body_interior(points: PackedVector2Array, port: Vector2) -> bool:
	for index in range(1, points.size()):
		if _segment_crosses_body_interior(points[index - 1], points[index], port):
			return true
	return false


func _any_point_in_body_interior(points: PackedVector2Array, port: Vector2) -> bool:
	for point in points:
		if _point_in_body_interior(point, port):
			return true
	return false


## 镜像反例：SW(10,3)→LAMP(4,3)，来源在右，输入端口 (128,128)、灯体 x∈[128,192]。
## 对齐让格必须固定走端口安全侧（左侧 x=96），不能按来源侧跑到灯体里。
func test_aligned_waypoint_detour_mirror_stays_outside_component() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(10, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(4, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	var input_port: Vector2 = canvas.get_port_world_position(lamp_id, "in")
	assert_eq(input_port, Vector2(128, 128), "镜像反例输入端口在 x=128")
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(128, 88)]), "设置对齐弯折点")
	canvas.select_wire(wire_id)

	var points: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_true(_is_orthogonal(points), "镜像绕行正交")
	assert_false(_has_repeated_segment(points), "镜像绕行无重复描线")
	assert_false(_segments_cross_body_interior(points, input_port), "镜像绕行线段不穿过灯体内部")
	assert_true(points.has(Vector2(128, 88)), "路径经过弯折点")
	assert_eq(points[points.size() - 1], input_port, "终点为输入端口")
	assert_true(
		is_equal_approx(points[points.size() - 1].y, points[points.size() - 2].y),
		"末段水平入端口"
	)
	var expected: PackedVector2Array = PackedVector2Array([
		Vector2(384, 128), Vector2(256, 128), Vector2(256, 56), Vector2(128, 56),
		Vector2(128, 88), Vector2(96, 88), Vector2(96, 128), Vector2(128, 128),
	])
	assert_eq(points.size(), expected.size(), "镜像绕行点数为 8")
	for index in range(expected.size()):
		assert_eq(points[index], expected[index], "镜像绕行第 %d 点" % index)
	assert_true(points.has(Vector2(96, 88)) and points.has(Vector2(96, 128)), "让格在安全侧 x=96")
	assert_true(points.has(Vector2(256, 56)), "上行在来源侧 x=256")
	assert_false(_any_point_in_body_interior(points, input_port), "所有顶点不在灯体内部")
	canvas.free()
	done()


## 来源与端口同 x：垂直方向的导线，弯折点仍对齐端口 x，来源侧判据不能用。
func test_aligned_waypoint_detour_source_same_x_outside_component() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 6))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(4, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	var input_port: Vector2 = canvas.get_port_world_position(lamp_id, "in")
	var from_port: Vector2 = canvas.get_port_world_position(switch_id, "out")
	assert_eq(from_port.x, input_port.x, "来源与输入端口同 x")
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(128, 88)]), "设置对齐弯折点")
	canvas.select_wire(wire_id)

	var points: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_true(_is_orthogonal(points), "同 x 绕行正交")
	assert_false(_has_repeated_segment(points), "同 x 绕行无重复描线")
	assert_false(_segments_cross_body_interior(points, input_port), "同 x 绕行线段不穿过灯体内部")
	assert_true(points.has(Vector2(128, 88)), "路径经过弯折点")
	assert_eq(points[points.size() - 1], input_port, "终点为输入端口")
	assert_true(
		is_equal_approx(points[points.size() - 1].y, points[points.size() - 2].y),
		"末段水平入端口"
	)
	assert_true(points.has(Vector2(96, 88)) and points.has(Vector2(96, 128)), "让格在安全侧 x=96")
	assert_false(_any_point_in_body_interior(points, input_port), "所有顶点不在灯体内部")
	canvas.free()
	done()


func test_mouse_double_click_waypoint_deletes_only_that_waypoint() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(200, 150)]), "预置弯折点")
	canvas.select_wire(wire_id)

	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.double_click = true
	event.position = Vector2(200, 150)
	canvas._gui_input(event)

	assert_eq(canvas.get_wire_count(), 1, "双击弯折点不删除整条导线")
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 0, "双击弯折点只删除该弯折点")
	assert_true(canvas.undo(), "可撤销弯折点删除")
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 1, "撤销后弯折点恢复")
	canvas.free()
	done()


func test_mouse_double_click_body_with_waypoint_still_deletes_wire() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(200, 150)]), "预置弯折点")
	canvas.select_wire(wire_id)

	# (180,96) 在水平首段上，距最近手柄（中点 164 / 弯折点 200,150）均 > 12px。
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.double_click = true
	event.position = Vector2(180, 96)
	canvas._gui_input(event)

	assert_eq(canvas.get_wire_count(), 0, "双击导线体（非手柄）删除整条导线（AC-002-11）")
	assert_true(canvas.undo(), "可撤销导线删除")
	assert_eq(canvas.get_wire_count(), 1, "撤销后导线恢复")
	canvas.free()
	done()


func test_waypoints_keep_color_binding_and_component_follow() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	canvas.toggle_component_state(switch_id)
	assert_true(canvas.get_wire_high(wire_id), "连线且开关打开时导线为高电平")

	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(5, 2)]), "设置弯折点成功")
	assert_true(canvas.get_wire_high(wire_id), "改弯折点后导线仍为高电平颜色")

	assert_true(canvas.move_component(switch_id, Vector2i(2, 5)), "拖动已连接元件成功")
	var points: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_eq(points[0], canvas.get_port_world_position(switch_id, "out"), "弯折后起点仍跟随输出端口")
	assert_eq(
		points[points.size() - 1],
		canvas.get_port_world_position(lamp_id, "in"),
		"弯折后终点仍跟随输入端口"
	)
	assert_eq(canvas.get_wire_waypoints(wire_id)[0], Vector2i(5, 2), "拖动元件不丢弯折点")
	assert_true(canvas.get_wire_high(wire_id), "拖动元件后导线电平颜色仍正确")

	assert_true(canvas.delete_wire(wire_id), "删除导线成功")
	assert_false(canvas.get_component_view(lamp_id).is_high(), "删线后下游灯灭")
	assert_eq(canvas.get_wire_count(), 0, "导线已移除")
	canvas.free()
	done()


# --- 真实指针路径的交互集成用例（T-025 返工 / P1-1、P1-2、P2-1、P2-2、P3-2） ---
# 约定：headless 默认 zoom=1、pan=0，世界坐标与画布局部坐标一致，
# 因此直接把世界坐标作为 apply_pointer_action 的 position。

func _pointer_tap(canvas, world_point: Vector2, gesture: String = "select_wire") -> void:
	canvas.apply_pointer_action({"type": "press", "position": world_point})
	canvas.apply_pointer_action({"type": "release", "position": world_point, "gesture": gesture})


func test_select_wire_via_pointer_shows_handles_and_blank_clears() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	var mid: Vector2 = _wire_midpoint(canvas, wire_id)

	_pointer_tap(canvas, mid)
	assert_true(canvas.get_selection().is_wire(), "真实点击选中导线")
	assert_eq(canvas.get_selection().get_id(), wire_id, "选中的是这条导线")
	assert_eq(canvas.get_wire_handle_view_points().size(), 1, "选中后视图收到中点手柄（P1-1）")

	_pointer_tap(canvas, Vector2(420, 420))
	assert_false(canvas.get_selection().is_wire(), "点空白清除选中")
	assert_eq(canvas.get_wire_handle_view_points().size(), 0, "取消选中后视图手柄清空")
	canvas.free()
	done()


func test_touch_double_tap_at_midpoint_deletes_wire() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	var mid: Vector2 = _wire_midpoint(canvas, wire_id)

	_pointer_tap(canvas, mid)
	assert_true(canvas.get_selection().is_wire(), "首触选中导线")
	assert_eq(canvas.get_wire_handle_view_points().size(), 1, "首触后中点手柄可见，第二次落在手柄上")
	_pointer_tap(canvas, mid)
	assert_eq(canvas.get_wire_count(), 0, "中点双触删除导线（手柄命中不吞掉双击，P1-2）")
	assert_true(canvas.can_undo(), "双触删除进入撤销栈")
	assert_true(canvas.undo(), "可撤销双触删除")
	assert_eq(canvas.get_wire_count(), 1, "撤销后导线恢复")
	canvas.free()
	done()


func test_touch_double_tap_off_midpoint_deletes_wire() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	var off: Vector2 = _wire_midpoint(canvas, wire_id) + Vector2(24, 0)

	_pointer_tap(canvas, off)
	assert_true(canvas.get_selection().is_wire(), "非中点首触选中导线")
	_pointer_tap(canvas, off)
	assert_eq(canvas.get_wire_count(), 0, "非中点双触删除导线")
	canvas.free()
	done()


func test_wire_blank_wire_taps_do_not_delete() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	var mid: Vector2 = _wire_midpoint(canvas, wire_id)

	_pointer_tap(canvas, mid)
	assert_eq(canvas.get_wire_count(), 1, "首触不删除")
	_pointer_tap(canvas, Vector2(420, 420))
	assert_eq(canvas.get_wire_count(), 1, "点空白不删除导线")
	_pointer_tap(canvas, mid)
	assert_eq(canvas.get_wire_count(), 1, "空白点击清空双击窗口，再点导线不误删（P2-2）")
	assert_true(canvas.get_selection().is_wire(), "再次点击重新选中导线")
	canvas.free()
	done()


func test_handle_drag_via_pointer_inserts_waypoint_and_undo() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	canvas.select_wire(wire_id)
	var handles: Array = canvas.get_wire_handle_points(wire_id)
	assert_true(handles.size() >= 1, "选中后有可拖拽手柄")
	var handle_point: Vector2 = Vector2(handles[0])
	var target_world: Vector2 = Vector2(145, 73)

	canvas.apply_pointer_action({"type": "press", "position": handle_point})
	canvas.apply_pointer_action({"type": "move", "position": target_world})
	canvas.apply_pointer_action({"type": "release", "position": target_world, "gesture": "select_wire"})

	var waypoints: Array = canvas.get_wire_waypoints(wire_id)
	assert_eq(waypoints.size(), 1, "按下手柄→move→release 后插入一个弯折点")
	assert_eq(waypoints[0], Vector2i(145, 73), "弯折点为整数像素坐标，不被吸到 32px 网格")
	assert_true(canvas.can_undo(), "拖拽弯折进入撤销栈")
	assert_true(canvas.undo(), "可撤销弯折插入")
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 0, "撤销后恢复默认路由")
	canvas.free()
	done()


func test_waypoint_change_does_not_trigger_full_evaluation() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	var before: int = canvas.get_evaluator().get_evaluation_count()

	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(5, 2)]), "设置弯折点成功")
	assert_eq(
		canvas.get_evaluator().get_evaluation_count(),
		before,
		"弯折点变更不触发全量求值（P3-2）"
	)
	canvas.free()
	done()


# ---------------------------------------------------------------------------
# 共线线段拖动合并（T-030 / AC-002-16）
# ---------------------------------------------------------------------------

## 水平直线导线：开关 (2,3).out = (128,128)，灯 (10,3).in = (320,128)，同一行。
func _straight_wire_canvas() -> Array:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 3))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(10, 3))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	return [canvas, _wire_id_by_from(canvas, switch_id)]


func test_simplify_folds_consecutive_collinear_waypoints_to_default() -> void:
	var context: Array = _straight_wire_canvas()
	var canvas = context[0]
	var wire_id: String = context[1]
	# 三个弯折点都在 from(128,128)→to(320,128) 的同一行上，彼此冗余。
	assert_true(
		canvas.set_wire_waypoints(wire_id, [Vector2i(160, 128), Vector2i(192, 128), Vector2i(224, 128)]),
		"预置连续共线弯折点"
	)
	assert_true(canvas.get_wire_points(wire_id).size() >= 4, "合并前路径含冗余弯折点")
	assert_true(canvas.simplify_wire_waypoints(wire_id), "简化确实改动了 waypoints")
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 0, "连续共线弯折点一次折叠并清空回默认路由")
	var points: PackedVector2Array = canvas.get_wire_points(wire_id)
	assert_eq(points.size(), 2, "合并后只剩两端口直线")
	assert_true(_is_orthogonal(points), "合并后路径仍为正交直线")
	canvas.free()
	done()


func test_drag_waypoint_onto_line_merges_on_release_and_undo_restores() -> void:
	var context: Array = _straight_wire_canvas()
	var canvas = context[0]
	var wire_id: String = context[1]
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(200, 32)]), "预置一个弯折点")
	canvas.select_wire(wire_id)
	assert_eq(
		_entries_of_kind(canvas.get_wire_handle_entries(wire_id), "waypoint").size(),
		1,
		"合并前有一个弯折点手柄"
	)
	var undo_before: int = canvas.get_undo_count()

	canvas.apply_pointer_action({"type": "press", "position": Vector2(200, 32)})
	canvas.apply_pointer_action({"type": "move", "position": Vector2(200, 130)})
	# 拖动中：距同一行 2px（≤4）先吸附，实时预览直线，且正被拖的手柄不消失。
	assert_eq(canvas.get_wire_waypoints(wire_id)[0], Vector2i(200, 128), "拖动中 ≤4px 吸附到同一行")
	assert_true(_is_orthogonal(canvas.get_wire_points(wire_id)), "吸附后拖动中路径保持正交")
	assert_eq(
		_entries_of_kind(canvas.get_wire_handle_entries(wire_id), "waypoint").size(),
		1,
		"拖动中弯折点手柄仍在，不会突然消失"
	)

	canvas.apply_pointer_action({"type": "release", "position": Vector2(200, 130), "gesture": "select_wire"})
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 0, "释放后删除冗余弯折点")
	assert_eq(canvas.get_wire_points(wire_id).size(), 2, "释放后回到两端口直线")
	assert_eq(
		_entries_of_kind(canvas.get_wire_handle_entries(wire_id), "waypoint").size(),
		0,
		"释放后弯折点手柄随之减少"
	)
	assert_eq(canvas.get_undo_count(), undo_before + 1, "一次拖动只提交一步撤销")
	assert_true(canvas.undo(), "可撤销合并")
	assert_eq(
		canvas.get_wire_waypoints(wire_id),
		[Vector2i(200, 32)],
		"撤销恢复合并前的全部 waypoints"
	)
	canvas.free()
	done()


func test_cancel_handle_drag_restores_original_without_merge() -> void:
	var context: Array = _straight_wire_canvas()
	var canvas = context[0]
	var wire_id: String = context[1]
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(200, 32)]), "预置弯折点")
	canvas.select_wire(wire_id)
	var undo_before: int = canvas.get_undo_count()

	canvas.apply_pointer_action({"type": "press", "position": Vector2(200, 32)})
	canvas.apply_pointer_action({"type": "move", "position": Vector2(200, 130)})
	assert_eq(canvas.get_wire_waypoints(wire_id)[0], Vector2i(200, 128), "拖动中吸附预览直线")
	canvas.apply_pointer_action({"type": "cancel", "reason": "multi_touch"})

	assert_eq(canvas.get_wire_waypoints(wire_id), [Vector2i(200, 32)], "双指取消恢复拖动前的 waypoints")
	assert_eq(canvas.get_undo_count(), undo_before, "取消不产生撤销步")
	canvas.free()
	done()


func test_merge_snap_threshold_four_merges_five_keeps() -> void:
	# 距同一行 4px：吸附并合并。
	var merged_context: Array = _straight_wire_canvas()
	var merged_canvas = merged_context[0]
	var merged_wire: String = merged_context[1]
	assert_true(merged_canvas.set_wire_waypoints(merged_wire, [Vector2i(200, 32)]), "4px 场景预置弯折点")
	merged_canvas.select_wire(merged_wire)
	merged_canvas.apply_pointer_action({"type": "press", "position": Vector2(200, 32)})
	merged_canvas.apply_pointer_action({"type": "move", "position": Vector2(200, 132)})
	merged_canvas.apply_pointer_action({"type": "release", "position": Vector2(200, 132), "gesture": "select_wire"})
	assert_eq(merged_canvas.get_wire_waypoints(merged_wire).size(), 0, "差 4px 吸附合并")
	merged_canvas.free()

	# 距同一行 5px：不吸附、不合并。
	var kept_context: Array = _straight_wire_canvas()
	var kept_canvas = kept_context[0]
	var kept_wire: String = kept_context[1]
	assert_true(kept_canvas.set_wire_waypoints(kept_wire, [Vector2i(200, 32)]), "5px 场景预置弯折点")
	kept_canvas.select_wire(kept_wire)
	kept_canvas.apply_pointer_action({"type": "press", "position": Vector2(200, 32)})
	kept_canvas.apply_pointer_action({"type": "move", "position": Vector2(200, 133)})
	kept_canvas.apply_pointer_action({"type": "release", "position": Vector2(200, 133), "gesture": "select_wire"})
	assert_eq(kept_canvas.get_wire_waypoints(kept_wire), [Vector2i(200, 133)], "差 5px 不吸附，保留弯折点")
	kept_canvas.free()
	done()


func test_simplify_keeps_step_points_but_folds_collinear_middle() -> void:
	# 阶梯型：中间 (160,150) 与上下两点同一列，折叠后只余两个必要拐角。
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	assert_true(
		canvas.set_wire_waypoints(wire_id, [Vector2i(160, 96), Vector2i(160, 150), Vector2i(160, 224)]),
		"预置阶梯弯折点"
	)
	assert_true(canvas.simplify_wire_waypoints(wire_id), "简化改动了 waypoints")
	assert_eq(
		canvas.get_wire_waypoints(wire_id),
		[Vector2i(160, 96), Vector2i(160, 224)],
		"只折叠共线的中间点，保留两个必要拐角"
	)
	canvas.free()
	done()


func test_simplify_clears_waypoints_that_reproduce_default_route() -> void:
	# 斜向导线默认 mid_x=192；写入的拐点恰好等于默认路由时按 AC 清空。
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)
	assert_true(
		canvas.set_wire_waypoints(wire_id, [Vector2i(192, 96), Vector2i(192, 224)]),
		"预置默认路由拐点"
	)
	assert_true(canvas.simplify_wire_waypoints(wire_id), "简化改动了 waypoints")
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 0, "可回到默认路由时清空 waypoints")
	canvas.free()
	done()


func test_simplify_removes_duplicate_and_zero_length_waypoints() -> void:
	var context: Array = _straight_wire_canvas()
	var canvas = context[0]
	var wire_id: String = context[1]

	assert_true(
		canvas.set_wire_waypoints(wire_id, [Vector2i(200, 150), Vector2i(200, 150)]),
		"预置重复弯折点"
	)
	assert_true(canvas.simplify_wire_waypoints(wire_id), "重复点被移除")
	assert_eq(canvas.get_wire_waypoints(wire_id), [Vector2i(200, 150)], "重复/零长点只保留一个")

	assert_true(
		canvas.set_wire_waypoints(wire_id, [Vector2i(200, 128), Vector2i(200, 128)]),
		"预置行上重复点"
	)
	assert_true(canvas.simplify_wire_waypoints(wire_id), "行上重复点被折叠")
	assert_eq(canvas.get_wire_waypoints(wire_id).size(), 0, "重复且共线的点全部折叠回默认路由")
	canvas.free()
	done()


func test_simplify_does_not_remove_non_collinear_or_near_port_point() -> void:
	var canvas = _new_canvas()
	var switch_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var lamp_id: String = canvas.add_component("output_lamp", Vector2i(8, 6))
	canvas.connect_ports(switch_id, "out", lamp_id, "in")
	var wire_id: String = _wire_id_by_from(canvas, switch_id)

	# from=(128,96)→to=(256,224)：一个明显不在同列/同行的点不被误删。
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(200, 150)]), "预置不共线弯折点")
	assert_false(canvas.simplify_wire_waypoints(wire_id), "不共线点不触发简化")
	assert_eq(canvas.get_wire_waypoints(wire_id), [Vector2i(200, 150)], "不共线弯折点保留")

	# 端口附近但不在共线行/列上的点也不合并（不做端口吸附式删除）。
	assert_true(canvas.set_wire_waypoints(wire_id, [Vector2i(131, 100)]), "预置贴近端口的非共线点")
	assert_false(canvas.simplify_wire_waypoints(wire_id), "端口附近非共线点不简化")
	assert_eq(canvas.get_wire_waypoints(wire_id), [Vector2i(131, 100)], "端口附近非共线点保留")
	canvas.free()
	done()


# ---------------------------------------------------------------------------
# 无限平移与适应内容（T-034 / AC-002-17 / D-024）
# ---------------------------------------------------------------------------

func _key_event(keycode: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


## 把元件世界矩形换算到画布局部坐标（headless 默认 zoom/pan 用 canvas 当前值）。
func _view_local_rect(canvas, component_id: String) -> Rect2:
	var view: Variant = canvas.get_component_view(component_id)
	var zoom: float = canvas.get_zoom()
	var corner: Vector2 = view.position * zoom + canvas.get_pan()
	return Rect2(corner, Vector2(64.0, 64.0) * zoom)


func test_pan_is_not_clamped_to_content_bounds() -> void:
	var canvas = _new_canvas()
	assert_true(canvas.add_component("input_switch", Vector2i(2, 2)) != "", "先放一个元件")

	canvas.set_pan(Vector2(100000, -50000))
	assert_eq(canvas.get_pan(), Vector2(100000, -50000), "平移到远离内容的空白区不被拉回")

	# 内容完全移出视口（默认视口 960×540）后 pan 仍保持，不回弹。
	canvas.set_pan(Vector2(-5000, 5000))
	assert_eq(canvas.get_pan(), Vector2(-5000, 5000), "内容完全移出视口后 pan 保持")

	# 安全范围仍存在，但远大于正常扩展所需。
	canvas.set_pan(Vector2(2000000, -2000000))
	assert_eq(canvas.get_pan(), Vector2(1000000, -1000000), "仅 ±1,000,000 安全范围生效")
	canvas.free()
	done()


func test_far_pan_world_coordinates_and_placement() -> void:
	var canvas = _new_canvas()
	var pan := Vector2(100000, -50000)
	canvas.set_pan(pan)

	var local := Vector2(10, 20)
	var world: Vector2 = canvas._local_to_world(local)
	assert_eq(world, local - pan, "远平移下局部坐标正确换算世界坐标")

	# 在平移后的空白区放置元件：世界坐标吸附网格后添加。
	var grid := Vector2i(int(round(world.x / 32.0)), int(round(world.y / 32.0)))
	var component_id: String = canvas.add_component("input_switch", grid)
	assert_true(component_id != "", "远平移后的空白区可放置元件")
	var view: Variant = canvas.get_component_view(component_id)
	assert_eq(view.position, Vector2(grid) * 32.0, "元件落在远处世界坐标")
	canvas.free()
	done()


func test_fit_content_centers_all_components_in_viewport() -> void:
	var canvas = _new_canvas()
	var first_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	var second_id: String = canvas.add_component("output_lamp", Vector2i(20, 15))
	assert_true(first_id != "" and second_id != "", "放置两个元件")

	# 先把内容移到很远，验证 Fit 能找回。
	canvas.set_pan(Vector2(8000, -4000))
	canvas.fit_content_to_view()

	var zoom: float = canvas.get_zoom()
	assert_true(zoom >= 0.5 and zoom <= 2.0, "适应后 zoom 在 0.5–2.0 内")

	var view_rect := Rect2(Vector2.ZERO, Vector2(960.0, 540.0))
	for component_id in [first_id, second_id]:
		var local_rect: Rect2 = _view_local_rect(canvas, component_id)
		assert_true(local_rect.position.x >= -0.5 and local_rect.position.y >= -0.5, "元件左/上在视口内")
		assert_true(local_rect.end.x <= view_rect.end.x + 0.5, "元件右侧在视口内")
		assert_true(local_rect.end.y <= view_rect.end.y + 0.5, "元件底部在视口内")

	# 内容中心应映射到视口中心。
	var first_view: Variant = canvas.get_component_view(first_id)
	var second_view: Variant = canvas.get_component_view(second_id)
	var min_corner := Vector2(
		minf(first_view.position.x, second_view.position.x),
		minf(first_view.position.y, second_view.position.y)
	)
	var max_corner := Vector2(
		maxf(first_view.position.x, second_view.position.x) + 64.0,
		maxf(first_view.position.y, second_view.position.y) + 64.0
	)
	var content_center: Vector2 = (min_corner + max_corner) * 0.5
	var center_local: Vector2 = content_center * zoom + canvas.get_pan()
	assert_true(center_local.distance_to(view_rect.size * 0.5) <= 0.5, "内容居中显示")
	canvas.free()
	done()


func test_fit_content_on_empty_graph_resets_zoom_and_pan() -> void:
	var canvas = _new_canvas()
	canvas.set_pan(Vector2(1234, -5678))
	canvas.set_zoom(2.0)
	canvas.fit_content_to_view()
	assert_eq(canvas.get_zoom(), 1.0, "空图适应后 zoom 复位为 1")
	assert_eq(canvas.get_pan(), Vector2.ZERO, "空图适应后 pan 复位为 0")
	canvas.free()
	done()


func test_zoom_anchor_stays_under_pointer_at_far_pan() -> void:
	var canvas = _new_canvas()
	assert_true(canvas.add_component("input_switch", Vector2i(2, 2)) != "", "放置元件供内容存在")
	canvas.set_pan(Vector2(100000, -50000))
	var anchor := Vector2(300, 200)
	var world_before: Vector2 = canvas._local_to_world(anchor)
	canvas.set_zoom(1.5, anchor)
	var world_after: Vector2 = canvas._local_to_world(anchor)
	assert_true(world_before.distance_to(world_after) < 0.001, "远平移下缩放锚点指针下世界坐标不变")
	assert_eq(canvas.get_zoom(), 1.5, "缩放生效")
	canvas.free()
	done()


func test_fit_button_and_shortcuts_trigger_fit() -> void:
	var canvas = _new_canvas()
	assert_true(canvas.add_component("input_switch", Vector2i(2, 2)) != "", "放置元件")
	assert_true(canvas.is_fit_button_visible(), "Fit 按钮可见")
	var button: Button = canvas.get_fit_button()
	assert_true(button != null and button.tooltip_text == "适应内容 (F)", "Fit 按钮存在且带提示")

	canvas.set_pan(Vector2(9000, 9000))
	button.pressed.emit()
	assert_true(canvas.get_pan() != Vector2(9000, 9000), "点击按钮触发适应内容")

	canvas.set_pan(Vector2(9000, 9000))
	canvas._handle_key(_key_event(KEY_F))
	assert_true(canvas.get_pan() != Vector2(9000, 9000), "F 快捷键触发适应内容")

	canvas.set_pan(Vector2(9000, 9000))
	canvas._handle_key(_key_event(KEY_HOME))
	assert_true(canvas.get_pan() != Vector2(9000, 9000), "Home 快捷键触发适应内容")
	canvas.free()
	done()


# --- 右键 / 中键拖拽平移真实事件路径（T-034 / AC-002-17 / 03-design §5） ---

func _mouse_button_event(button_index: int, pressed: bool, position: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button_index
	event.pressed = pressed
	event.position = position
	return event


func _mouse_motion_event(position: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = position
	return event


func test_right_drag_pans_canvas_and_release_stops() -> void:
	var canvas = _new_canvas()
	canvas._gui_input(_mouse_button_event(MOUSE_BUTTON_RIGHT, true, Vector2(100, 100)))
	canvas._gui_input(_mouse_motion_event(Vector2(160, 140)))
	assert_eq(canvas.get_pan(), Vector2(60, 40), "右键拖动平移画布")

	canvas._gui_input(_mouse_button_event(MOUSE_BUTTON_RIGHT, false, Vector2(160, 140)))
	canvas._gui_input(_mouse_motion_event(Vector2(260, 240)))
	assert_eq(canvas.get_pan(), Vector2(60, 40), "右键释放后移动不再平移")
	canvas.free()
	done()


func test_right_drag_does_not_move_or_select_component() -> void:
	var canvas = _new_canvas()
	var component_id: String = canvas.add_component("input_switch", Vector2i(2, 2))
	assert_true(component_id != "", "先放一个元件")
	var center := Vector2(96, 96)  # (2,2) 格元件中心

	canvas._gui_input(_mouse_button_event(MOUSE_BUTTON_RIGHT, true, center))
	canvas._gui_input(_mouse_motion_event(center + Vector2(128, 0)))
	canvas._gui_input(_mouse_button_event(MOUSE_BUTTON_RIGHT, false, center + Vector2(128, 0)))

	assert_eq(canvas.get_graph().get_component(component_id)["pos"], Vector2i(2, 2), "右键拖动不移动元件")
	assert_true(canvas.get_selection().is_empty(), "右键拖动不选中元件")
	assert_eq(canvas.get_pan(), Vector2(128, 0), "右键拖动只平移画布")
	canvas.free()
	done()


func test_right_drag_can_pan_content_fully_out_of_view() -> void:
	var canvas = _new_canvas()
	assert_true(canvas.add_component("input_switch", Vector2i(2, 2)) != "", "先放一个元件")
	# 远距离右键拖动：无钳制后 pan 不再被内容包围盒拉回。
	canvas._gui_input(_mouse_button_event(MOUSE_BUTTON_RIGHT, true, Vector2.ZERO))
	canvas._gui_input(_mouse_motion_event(Vector2(5000, 3000)))
	assert_eq(canvas.get_pan(), Vector2(5000, 3000), "右键可把内容拖出视口且不被拉回")

	# 一键适应内容找回。
	canvas.fit_content_to_view()
	var zoom: float = canvas.get_zoom()
	var view: Variant = canvas.get_component_view(canvas.get_component_ids()[0])
	var local: Vector2 = view.position * zoom + canvas.get_pan()
	assert_true(local.x >= -0.5 and local.y >= -0.5, "适应后内容回到视口内（左/上）")
	assert_true(local.x + 64.0 * zoom <= 960.5 and local.y + 64.0 * zoom <= 540.5, "适应后内容回到视口内（右/下）")
	canvas.free()
	done()


func test_middle_drag_still_pans_canvas() -> void:
	var canvas = _new_canvas()
	canvas._gui_input(_mouse_button_event(MOUSE_BUTTON_MIDDLE, true, Vector2(50, 50)))
	canvas._gui_input(_mouse_motion_event(Vector2(90, 70)))
	assert_eq(canvas.get_pan(), Vector2(40, 20), "中键拖动仍可平移画布")
	canvas._gui_input(_mouse_button_event(MOUSE_BUTTON_MIDDLE, false, Vector2(90, 70)))
	canvas._gui_input(_mouse_motion_event(Vector2(150, 120)))
	assert_eq(canvas.get_pan(), Vector2(40, 20), "中键释放后移动不再平移")
	canvas.free()
	done()


