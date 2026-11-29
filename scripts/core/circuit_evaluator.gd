class_name CircuitEvaluator
extends RefCounted

## 信号求值引擎（03-design §2.3、D-005）。
## - 值为 bool；未连接输入 = false。
## - 不自动每帧重算：调用方在图结构/开关状态/判定输入变化后调用 mark_dirty()，
##   再调用 evaluate_dirty()（干净时直接返回缓存）；evaluate_all() 为强制全量求值。
## - 读取电路一律经 CircuitGraph 的公开只读 API（返回副本），不依赖对象同一性。
## - 求值顺序：强连通分量（SCC）按拓扑序处理，DAG 部分每个元件只算一次；
##   含环分量内按组件 ID 排序逐轮迭代，DAG 一轮完成，环最多 max(50, N*2) 轮。
## - 环未收敛时标记该分量内元件为 oscillating，并保持最后一次的值，不卡死。
## - 结果：signal_evaluated(component_id, outputs) 逐个元件发出；outputs 为
##   {端口名: bool}，逻辑门/开关为输出端口，输出灯为状态端口 "in"。
## - 只读模型、不写 UI、不写存盘。

signal signal_evaluated(component_id: String, outputs: Dictionary)

const ComponentRegistryScript = preload("res://scripts/core/component_registry.gd")

const MIN_ROUND_LIMIT: int = 50
const ROUNDS_PER_COMPONENT: int = 2
const DEFAULT_VALUE: bool = false
## 端口组合键分隔符（仅内部使用，避免组件 id/端口名简单拼接冲突）。
const PORT_KEY_SEPARATOR: String = "\u001f"

var _graph: Variant = null
var _dirty: bool = true
var _has_result: bool = false
var _outputs: Dictionary = {}
var _input_values: Dictionary = {}
var _oscillating: Dictionary = {}
var _last_round_count: int = 0
var _evaluation_count: int = 0


func _init(graph: Variant = null) -> void:
	_graph = graph


func set_graph(graph: Variant) -> void:
	_graph = graph
	_reset_result()


func get_graph() -> Variant:
	return _graph


## 图结构、开关状态或判定输入变化后调用；下次 evaluate_dirty() 会重算。
func mark_dirty() -> void:
	_dirty = true


func is_dirty() -> bool:
	return _dirty or not _has_result


## 脏时全量求值，干净时返回上次结果副本（不再遍历图，满足「不每帧全图重算」）。
func evaluate_dirty() -> Dictionary:
	if not _has_result or _dirty:
		return evaluate_all()
	return _outputs.duplicate(true)


## 强制全量求值并返回 {component_id: {端口名: bool}}。
func evaluate_all() -> Dictionary:
	_dirty = false
	_has_result = true
	_evaluation_count += 1
	_outputs = {}
	_input_values = {}
	_oscillating = {}
	_last_round_count = 0

	var components: Dictionary = _index_components()
	if _graph == null or components.is_empty():
		return {}

	var adjacency: Dictionary = _build_adjacency(components, _graph.get_wires())
	var input_sources: Dictionary = _index_input_sources(_graph.get_wires())

	var component_ids: Array = components.keys()
	component_ids.sort()
	for component_id in component_ids:
		_outputs[component_id] = _default_outputs(components[component_id])

	var round_limit: int = maxi(MIN_ROUND_LIMIT, components.size() * ROUNDS_PER_COMPONENT)
	var sccs: Array = _tarjan_scc(component_ids, adjacency)
	# Tarjan 完成顺序是逆拓扑序，反向即为「上游先算」的拓扑序。
	for scc_index in range(sccs.size() - 1, -1, -1):
		var members: Array = sccs[scc_index]
		members.sort()
		if _is_acyclic_singleton(members, adjacency):
			_evaluate_component(members[0], components, input_sources)
			continue
		var converged: bool = false
		for round_index in range(round_limit):
			var changed: bool = false
			for component_id in members:
				var before: Dictionary = _outputs[component_id]
				_evaluate_component(component_id, components, input_sources)
				if not _outputs_equal(before, _outputs[component_id]):
					changed = true
			_last_round_count = maxi(_last_round_count, round_index + 1)
			if not changed:
				converged = true
				break
		if not converged:
			for component_id in members:
				_oscillating[component_id] = true

	for component_id in component_ids:
		_input_values[component_id] = _resolve_inputs(components[component_id], input_sources)

	for component_id in component_ids:
		signal_evaluated.emit(component_id, (_outputs[component_id] as Dictionary).duplicate())

	return _outputs.duplicate(true)


## 端口电平：输出端口返回输出值；输入端口返回本次求值的有效输入值；
## 未知元件/端口或尚未求值返回 false。
func get_value(component_id: String, port_name: String) -> bool:
	if _outputs.has(component_id):
		var outputs: Dictionary = _outputs[component_id]
		if outputs.has(port_name):
			return bool(outputs[port_name])
	if _input_values.has(component_id):
		var inputs: Dictionary = _input_values[component_id]
		if inputs.has(port_name):
			return bool(inputs[port_name])
	return DEFAULT_VALUE


func is_oscillating(component_id: String) -> bool:
	return _oscillating.get(component_id, false)


## 本次求值中环分量使用的最大轮数；纯 DAG 为 0（NFR 可观测性）。
func get_round_count() -> int:
	return _last_round_count


## 实际执行的全量求值次数（用于验证脏标记未每帧重算）。
func get_evaluation_count() -> int:
	return _evaluation_count


# ---------------------------------------------------------------------------
# 建索引
# ---------------------------------------------------------------------------

func _reset_result() -> void:
	_dirty = true
	_has_result = false
	_outputs = {}
	_input_values = {}
	_oscillating = {}
	_last_round_count = 0


func _index_components() -> Dictionary:
	var result: Dictionary = {}
	if _graph == null:
		return result
	for component in _graph.get_components():
		result[component["id"]] = component
	return result


func _build_adjacency(components: Dictionary, wires: Array) -> Dictionary:
	var adjacency: Dictionary = {}
	for component_id in components.keys():
		adjacency[component_id] = []
	for wire in wires:
		if not adjacency.has(wire.from_component) or not components.has(wire.to_component):
			continue
		var downstream: Array = adjacency[wire.from_component]
		if not downstream.has(wire.to_component):
			downstream.append(wire.to_component)
	for component_id in adjacency.keys():
		(adjacency[component_id] as Array).sort()
	return adjacency


func _index_input_sources(wires: Array) -> Dictionary:
	var sources: Dictionary = {}
	for wire in wires:
		sources[_port_key(wire.to_component, wire.to_port)] = [wire.from_component, wire.from_port]
	return sources


# ---------------------------------------------------------------------------
# 逐元件求值
# ---------------------------------------------------------------------------

func _default_outputs(component: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var definition: Variant = ComponentRegistryScript.get_def(component["type"])
	if definition == null:
		return result
	if definition.output_ports.is_empty():
		# 纯输入元件（输出灯）没有输出端口，用输入端口承载「灯是否点亮」的状态。
		for port_name in definition.input_ports:
			result[port_name] = DEFAULT_VALUE
	else:
		for port_name in definition.output_ports:
			result[port_name] = DEFAULT_VALUE
	return result


func _evaluate_component(
	component_id: String,
	components: Dictionary,
	input_sources: Dictionary
) -> void:
	var component: Dictionary = components[component_id]
	var input_values: Dictionary = _resolve_inputs(component, input_sources)
	_outputs[component_id] = _compute_outputs(component, input_values)


func _compute_outputs(component: Dictionary, input_values: Dictionary) -> Dictionary:
	var value_a: bool = bool(input_values.get("a", DEFAULT_VALUE))
	var value_b: bool = bool(input_values.get("b", DEFAULT_VALUE))
	match String(component["type"]):
		ComponentRegistryScript.INPUT_SWITCH:
			return {"out": bool(component["state"])}
		ComponentRegistryScript.OUTPUT_LAMP:
			return {"in": bool(input_values.get("in", DEFAULT_VALUE))}
		ComponentRegistryScript.AND_GATE:
			return {"out": value_a and value_b}
		ComponentRegistryScript.OR_GATE:
			return {"out": value_a or value_b}
		ComponentRegistryScript.NOT_GATE:
			return {"out": not value_a}
		ComponentRegistryScript.XOR_GATE:
			return {"out": value_a != value_b}
	return {}


func _resolve_inputs(component: Dictionary, input_sources: Dictionary) -> Dictionary:
	var values: Dictionary = {}
	var definition: Variant = ComponentRegistryScript.get_def(component["type"])
	if definition == null:
		return values
	for port_name in definition.input_ports:
		var key: String = _port_key(component["id"], port_name)
		if input_sources.has(key):
			var source: Array = input_sources[key]
			var source_outputs: Dictionary = _outputs.get(source[0], {})
			values[port_name] = bool(source_outputs.get(source[1], DEFAULT_VALUE))
		else:
			values[port_name] = DEFAULT_VALUE
	return values


static func _port_key(component_id: String, port_name: String) -> String:
	return component_id + PORT_KEY_SEPARATOR + port_name


static func _outputs_equal(left: Dictionary, right: Dictionary) -> bool:
	if left.size() != right.size():
		return false
	for port_name in left.keys():
		if not right.has(port_name):
			return false
		if bool(left[port_name]) != bool(right[port_name]):
			return false
	return true


# ---------------------------------------------------------------------------
# 环检测：Tarjan 强连通分量
# ---------------------------------------------------------------------------

func _is_acyclic_singleton(members: Array, adjacency: Dictionary) -> bool:
	if members.size() != 1:
		return false
	var downstream: Array = adjacency.get(members[0], [])
	return not downstream.has(members[0])


## 返回 SCC 列表（每个分量内 id 已排序）；列表顺序为逆拓扑序。
func _tarjan_scc(component_ids: Array, adjacency: Dictionary) -> Array:
	var state: Dictionary = {
		"next_index": 0,
		"indices": {},
		"lowlinks": {},
		"on_stack": {},
		"stack": [],
		"sccs": [],
	}
	for component_id in component_ids:
		if not (state["indices"] as Dictionary).has(component_id):
			_strong_connect(component_id, adjacency, state)
	return state["sccs"]


func _strong_connect(node: String, adjacency: Dictionary, state: Dictionary) -> void:
	var indices: Dictionary = state["indices"]
	var lowlinks: Dictionary = state["lowlinks"]
	var on_stack: Dictionary = state["on_stack"]
	var stack: Array = state["stack"]

	indices[node] = int(state["next_index"])
	lowlinks[node] = int(state["next_index"])
	state["next_index"] = int(state["next_index"]) + 1
	stack.append(node)
	on_stack[node] = true

	for neighbor in adjacency.get(node, []):
		if not indices.has(neighbor):
			_strong_connect(neighbor, adjacency, state)
			lowlinks[node] = mini(int(lowlinks[node]), int(lowlinks[neighbor]))
		elif bool(on_stack.get(neighbor, false)):
			lowlinks[node] = mini(int(lowlinks[node]), int(indices[neighbor]))

	if int(lowlinks[node]) == int(indices[node]):
		var component: Array = []
		while true:
			var member: String = stack.pop_back()
			on_stack[member] = false
			component.append(member)
			if member == node:
				break
		component.sort()
		(state["sccs"] as Array).append(component)
