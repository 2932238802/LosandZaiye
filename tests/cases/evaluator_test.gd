extends "res://tests/test_case.gd"

## T-003 求值引擎测试（03-design §2.3、D-005）：
## 六类元件真值表全组合、悬空输入默认低、删线后下游归零、
## 反馈环有限轮次终止并标记振荡、200 元件链式电路性能、脏标记复用缓存。
## 覆盖 AC-001-1 / AC-001-2 / AC-001-3 / AC-001-4 / AC-001-6 / AC-001-7 的求值层。

const CircuitGraphScript = preload("res://scripts/core/circuit_graph.gd")
const CircuitEvaluatorScript = preload("res://scripts/core/circuit_evaluator.gd")

## 性能参考：03-design §2.5 目标 < 16ms（PC）；headless CI 机器波动大，断言放宽到 100ms。
const PC_TARGET_USEC: int = 16000
const CI_LIMIT_USEC: int = 100000


# ---------------------------------------------------------------------------
# AC-001-1：开关 ↔ 灯，结果 API 与结果信号
# ---------------------------------------------------------------------------

func test_switch_lamp_follows_state() -> void:
	for switch_state in [false, true]:
		var graph = CircuitGraphScript.new()
		assert_eq(graph.add_component("sw1", "input_switch", Vector2i(0, 0), 0, switch_state), "", "添加开关")
		assert_eq(graph.add_component("lamp1", "output_lamp", Vector2i(2, 0)), "", "添加输出灯")
		assert_eq(graph.connect_ports("sw1", "out", "lamp1", "in")["ok"], true, "开关连到灯")

		var evaluator = CircuitEvaluatorScript.new(graph)
		var emissions: Array = []
		evaluator.signal_evaluated.connect(
			func(component_id: String, outputs: Dictionary) -> void:
				emissions.append({"id": component_id, "outputs": outputs})
		)
		var result: Dictionary = evaluator.evaluate_all()

		assert_eq(result.size(), 2, "结果覆盖全部元件")
		assert_eq(evaluator.get_value("sw1", "out"), switch_state, "开关输出 = 状态")
		assert_eq(evaluator.get_value("lamp1", "in"), switch_state, "灯输入 = 开关状态")
		assert_eq(emissions.size(), 2, "每个元件发一次 signal_evaluated")
		assert_eq(emissions[0]["id"], "lamp1", "信号按组件 id 排序：先灯")
		assert_eq(emissions[0]["outputs"], {"in": switch_state}, "灯信号携带状态端口")
		assert_eq(emissions[1]["id"], "sw1", "信号按组件 id 排序：后开关")
		assert_eq(emissions[1]["outputs"], {"out": switch_state}, "开关信号携带输出端口")
	done()


# ---------------------------------------------------------------------------
# AC-001-2 / AC-001-3：逻辑门真值表全组合
# ---------------------------------------------------------------------------

func test_and_gate_truth_table() -> void:
	for value_a in [false, true]:
		for value_b in [false, true]:
			var result: Dictionary = _evaluate_two_input_gate("and_gate", value_a, value_b)
			var expected: bool = value_a and value_b
			assert_eq(result["gate"], expected, "AND a=%s b=%s 输出" % [value_a, value_b])
			assert_eq(result["lamp"], expected, "AND a=%s b=%s 灯" % [value_a, value_b])
	done()


func test_or_gate_truth_table() -> void:
	for value_a in [false, true]:
		for value_b in [false, true]:
			var result: Dictionary = _evaluate_two_input_gate("or_gate", value_a, value_b)
			var expected: bool = value_a or value_b
			assert_eq(result["gate"], expected, "OR a=%s b=%s 输出" % [value_a, value_b])
			assert_eq(result["lamp"], expected, "OR a=%s b=%s 灯" % [value_a, value_b])
	done()


func test_not_gate_truth_table() -> void:
	for value_a in [false, true]:
		var graph = CircuitGraphScript.new()
		graph.add_component("sw1", "input_switch", Vector2i(0, 0), 0, value_a)
		graph.add_component("not1", "not_gate", Vector2i(2, 0))
		graph.add_component("lamp1", "output_lamp", Vector2i(4, 0))
		graph.connect_ports("sw1", "out", "not1", "a")
		graph.connect_ports("not1", "out", "lamp1", "in")

		var evaluator = CircuitEvaluatorScript.new(graph)
		evaluator.evaluate_all()
		var expected: bool = not value_a
		assert_eq(evaluator.get_value("not1", "out"), expected, "NOT a=%s 输出" % value_a)
		assert_eq(evaluator.get_value("lamp1", "in"), expected, "NOT a=%s 灯" % value_a)
	done()


func test_xor_gate_truth_table() -> void:
	for value_a in [false, true]:
		for value_b in [false, true]:
			var result: Dictionary = _evaluate_two_input_gate("xor_gate", value_a, value_b)
			var expected: bool = value_a != value_b
			assert_eq(result["gate"], expected, "XOR a=%s b=%s 输出" % [value_a, value_b])
			assert_eq(result["lamp"], expected, "XOR a=%s b=%s 灯" % [value_a, value_b])
	done()


# ---------------------------------------------------------------------------
# AC-001-7：悬空输入默认低；悬空输出不影响其他元件
# ---------------------------------------------------------------------------

func test_dangling_inputs_default_low() -> void:
	var graph = CircuitGraphScript.new()
	graph.add_component("s_hi", "input_switch", Vector2i(0, 0), 0, true)
	graph.add_component("s_lo", "input_switch", Vector2i(0, 2), 0, false)
	graph.add_component("and1", "and_gate", Vector2i(2, 0))
	graph.add_component("or1", "or_gate", Vector2i(2, 2))
	graph.add_component("not1", "not_gate", Vector2i(2, 4))
	graph.add_component("xor1", "xor_gate", Vector2i(2, 6))
	graph.add_component("lamp_bare", "output_lamp", Vector2i(4, 8))
	# 只连 a 输入，b 悬空；not1 完全没有入线。
	graph.connect_ports("s_hi", "out", "and1", "a")
	graph.connect_ports("s_lo", "out", "or1", "a")
	graph.connect_ports("s_hi", "out", "xor1", "a")

	var evaluator = CircuitEvaluatorScript.new(graph)
	evaluator.evaluate_all()

	assert_eq(evaluator.get_value("and1", "out"), false, "AND 悬空 b 视为 false")
	assert_eq(evaluator.get_value("or1", "out"), false, "OR 悬空 b 视为 false")
	assert_eq(evaluator.get_value("not1", "out"), true, "NOT 悬空 a 视为 false 后取反")
	assert_eq(evaluator.get_value("xor1", "out"), true, "XOR 悬空 b 视为 false")
	assert_eq(evaluator.get_value("lamp_bare", "in"), false, "无入线的灯为低电平")
	assert_eq(evaluator.get_value("s_hi", "out"), true, "悬空输出仍保留自身电平，不影响其他元件")
	done()


# ---------------------------------------------------------------------------
# AC-001-4：删除导线后下游回到默认低电平（含脏标记与缓存）
# ---------------------------------------------------------------------------

func test_disconnect_wire_resets_downstream() -> void:
	var graph = CircuitGraphScript.new()
	graph.add_component("sw1", "input_switch", Vector2i(0, 0), 0, true)
	graph.add_component("lamp1", "output_lamp", Vector2i(2, 0))
	assert_eq(graph.connect_ports("sw1", "out", "lamp1", "in")["ok"], true, "初始连线")

	var evaluator = CircuitEvaluatorScript.new(graph)
	var initial: Dictionary = evaluator.evaluate_dirty()
	assert_eq(initial["lamp1"]["in"], true, "初始灯亮")

	assert_eq(graph.disconnect_ports("sw1", "out", "lamp1", "in"), "", "按端点断线")
	evaluator.mark_dirty()
	var after_disconnect: Dictionary = evaluator.evaluate_dirty()
	assert_eq(after_disconnect["lamp1"]["in"], false, "删线后下游归零，不残留旧高电平")
	assert_eq(evaluator.get_value("lamp1", "in"), false, "get_value 同步为低")

	assert_eq(graph.connect_ports("sw1", "out", "lamp1", "in")["ok"], true, "重新连线")
	evaluator.mark_dirty()
	assert_eq(evaluator.evaluate_dirty()["lamp1"]["in"], true, "重连后恢复高电平")

	var wire_id: String = graph.get_wires()[0].id
	assert_eq(graph.remove_wire(wire_id), "", "按 id 删线")
	evaluator.mark_dirty()
	assert_eq(evaluator.evaluate_dirty()["lamp1"]["in"], false, "remove_wire 后同样归零")
	done()


# ---------------------------------------------------------------------------
# AC-001-6：反馈环有限轮次终止 + 振荡标记
# ---------------------------------------------------------------------------

func test_self_feedback_loop_oscillates_within_limit() -> void:
	var graph = CircuitGraphScript.new()
	graph.add_component("not1", "not_gate", Vector2i(0, 0))
	assert_eq(graph.connect_ports("not1", "out", "not1", "a")["ok"], true, "自反馈连线合法")

	var evaluator = CircuitEvaluatorScript.new(graph)
	var started: int = Time.get_ticks_usec()
	var result: Dictionary = evaluator.evaluate_all()
	var elapsed: int = Time.get_ticks_usec() - started

	assert_true(result.has("not1"), "求值覆盖环内元件")
	assert_true(evaluator.is_oscillating("not1"), "NOT 自反馈标记为振荡")
	assert_true(evaluator.get_round_count() >= 1, "环至少迭代一轮")
	assert_true(evaluator.get_round_count() <= 50, "轮次不超过 max(50, N*2)=50")
	assert_true(typeof(evaluator.get_value("not1", "out")) == TYPE_BOOL, "保持最后一次的布尔值")
	assert_true(elapsed < 1000000, "有限轮次内返回，不卡死")
	done()


func test_two_component_feedback_loop_terminates() -> void:
	# NOT 与 AND 组成奇数次取反的环：固定点不存在，必然振荡。
	var graph = CircuitGraphScript.new()
	graph.add_component("not1", "not_gate", Vector2i(0, 0))
	graph.add_component("and1", "and_gate", Vector2i(2, 0))
	graph.add_component("sw1", "input_switch", Vector2i(2, 2), 0, true)
	graph.add_component("lamp1", "output_lamp", Vector2i(4, 0))
	assert_eq(graph.connect_ports("not1", "out", "and1", "a")["ok"], true, "not1 → and1")
	assert_eq(graph.connect_ports("and1", "out", "not1", "a")["ok"], true, "and1 → not1 成环")
	assert_eq(graph.connect_ports("sw1", "out", "and1", "b")["ok"], true, "AND 另一输入为高")
	assert_eq(graph.connect_ports("not1", "out", "lamp1", "in")["ok"], true, "环输出接灯")

	var evaluator = CircuitEvaluatorScript.new(graph)
	var result: Dictionary = evaluator.evaluate_all()

	assert_eq(result.size(), 4, "结果覆盖全部元件")
	assert_true(evaluator.is_oscillating("not1"), "环内 not1 标记振荡")
	assert_true(evaluator.is_oscillating("and1"), "环内 and1 标记振荡")
	assert_false(evaluator.is_oscillating("lamp1"), "环外下游不标记振荡")
	assert_false(evaluator.is_oscillating("sw1"), "环外输入不标记振荡")
	assert_true(evaluator.get_round_count() <= 50, "轮次不超过 max(50, 2*4)=50")
	done()


# ---------------------------------------------------------------------------
# DAG 一轮完成：源 id 排在汇之后也不依赖 ID 顺序
# ---------------------------------------------------------------------------

func test_dag_evaluates_once_regardless_of_id_order() -> void:
	var graph = CircuitGraphScript.new()
	# 升序 id：a_lamp < b_not < z_switch，信号从 z_switch 流向 a_lamp。
	graph.add_component("a_lamp", "output_lamp", Vector2i(4, 0))
	graph.add_component("b_not", "not_gate", Vector2i(2, 0))
	graph.add_component("z_switch", "input_switch", Vector2i(0, 0), 0, true)
	graph.connect_ports("z_switch", "out", "b_not", "a")
	graph.connect_ports("b_not", "out", "a_lamp", "in")

	var evaluator = CircuitEvaluatorScript.new(graph)
	evaluator.evaluate_all()

	assert_eq(evaluator.get_value("b_not", "out"), false, "NOT 输出正确")
	assert_eq(evaluator.get_value("a_lamp", "in"), false, "下游灯同步正确")
	assert_eq(evaluator.get_round_count(), 0, "DAG 不进入环迭代轮次")
	done()


# ---------------------------------------------------------------------------
# 脏标记：干净时复用缓存，不每帧全图重算
# ---------------------------------------------------------------------------

func test_dirty_flag_reuses_cached_result() -> void:
	var graph = CircuitGraphScript.new()
	graph.add_component("sw1", "input_switch", Vector2i(0, 0), 0, true)
	graph.add_component("lamp1", "output_lamp", Vector2i(2, 0))
	graph.connect_ports("sw1", "out", "lamp1", "in")

	var evaluator = CircuitEvaluatorScript.new(graph)
	assert_true(evaluator.is_dirty(), "新建求值器为脏")
	var first: Dictionary = evaluator.evaluate_dirty()
	assert_eq(evaluator.get_evaluation_count(), 1, "首次 evaluate_dirty 求值一次")
	assert_eq(first["lamp1"]["in"], true, "首次结果正确")
	assert_false(evaluator.is_dirty(), "求值后变干净")

	var second: Dictionary = evaluator.evaluate_dirty()
	assert_eq(evaluator.get_evaluation_count(), 1, "干净时不再遍历图")
	assert_eq(second["lamp1"]["in"], true, "缓存结果一致")

	evaluator.mark_dirty()
	evaluator.evaluate_dirty()
	assert_eq(evaluator.get_evaluation_count(), 2, "mark_dirty 后重新求值")
	done()


# ---------------------------------------------------------------------------
# 性能：200 元件链式电路（03-design §2.5）
# ---------------------------------------------------------------------------

func test_200_component_chain_performance() -> void:
	var graph = CircuitGraphScript.new()
	# id 逆序于信号方向（c199 源头 → c000 灯），避免「ID 顺序恰好等于拓扑序」的偏置。
	graph.add_component("c199", "input_switch", Vector2i(0, 0), 0, true)
	for index in range(1, 199):
		graph.add_component("c%03d" % index, "not_gate", Vector2i(index, 0))
	graph.add_component("c000", "output_lamp", Vector2i(199, 0))
	graph.connect_ports("c199", "out", "c198", "a")
	for index in range(198, 1, -1):
		graph.connect_ports("c%03d" % index, "out", "c%03d" % (index - 1), "a")
	graph.connect_ports("c001", "out", "c000", "in")

	assert_eq(graph.get_component_count(), 200, "200 个元件")
	assert_eq(graph.get_wire_count(), 199, "199 条导线")

	var evaluator = CircuitEvaluatorScript.new(graph)
	var started: int = Time.get_ticks_usec()
	var result: Dictionary = evaluator.evaluate_all()
	var elapsed: int = Time.get_ticks_usec() - started

	assert_eq(result.size(), 200, "结果覆盖 200 个元件")
	assert_eq(evaluator.get_value("c000", "in"), true, "198 次取反后灯亮（链式传播正确）")
	print("       [INFO] 200 元件链式求值耗时：%d μs（PC 目标 < %d μs）" % [elapsed, PC_TARGET_USEC])
	assert_true(elapsed < CI_LIMIT_USEC, "求值耗时 < 100ms（PC 目标 16ms，CI 放宽）")
	done()


# ---------------------------------------------------------------------------
# 未知输入容错
# ---------------------------------------------------------------------------

func test_unknown_component_and_port_return_false() -> void:
	var graph = CircuitGraphScript.new()
	graph.add_component("sw1", "input_switch", Vector2i(0, 0), 0, true)
	var evaluator = CircuitEvaluatorScript.new(graph)
	evaluator.evaluate_all()

	assert_false(evaluator.get_value("missing", "out"), "未知元件返回 false")
	assert_false(evaluator.get_value("sw1", "missing"), "未知端口返回 false")
	assert_false(evaluator.is_oscillating("missing"), "未知元件不振荡")
	done()


# ---------------------------------------------------------------------------
# 辅助
# ---------------------------------------------------------------------------

## 两输入门：两个开关 → 门 → 灯；返回门输出与灯状态。
func _evaluate_two_input_gate(gate_type: String, value_a: bool, value_b: bool) -> Dictionary:
	var graph = CircuitGraphScript.new()
	graph.add_component("s1", "input_switch", Vector2i(0, 0), 0, value_a)
	graph.add_component("s2", "input_switch", Vector2i(0, 2), 0, value_b)
	graph.add_component("g1", gate_type, Vector2i(2, 1))
	graph.add_component("lamp1", "output_lamp", Vector2i(4, 1))
	graph.connect_ports("s1", "out", "g1", "a")
	graph.connect_ports("s2", "out", "g1", "b")
	graph.connect_ports("g1", "out", "lamp1", "in")

	var evaluator = CircuitEvaluatorScript.new(graph)
	evaluator.evaluate_all()
	return {
		"gate": evaluator.get_value("g1", "out"),
		"lamp": evaluator.get_value("lamp1", "in"),
	}
