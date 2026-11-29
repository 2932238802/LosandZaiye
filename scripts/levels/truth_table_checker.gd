class_name TruthTableChecker
extends RefCounted

## 真值表判定器（03-design §3.1 / AC-003-4 / T-007）。
## - 遍历该关全部输入组合（2^n），逐个设置固定输入开关 → 经 CircuitEvaluator 求值 →
##   读取指定输出端口 → 与目标真值表对应行比对。
## - 判定在「电路副本」上进行，不改变玩家画布上的开关状态与图。
## - 全部组合符合才通过；失败返回行号、期望值、实际值与输入组合，便于 UI 精确提示。
## - 本类只判定，不写进度、不建图。

const CircuitGraphScript = preload("res://scripts/core/circuit_graph.gd")
const CircuitEvaluatorScript = preload("res://scripts/core/circuit_evaluator.gd")


## 返回：
## {
##   ok: bool,
##   error: String,                 # 结构性错误（缺图/关卡结构不完整等）
##   checked_combinations: int,
##   failures: Array[Dictionary],   # 每项 {row, inputs, output_key, expected, actual, reason}
## }
static func check(graph: Variant, level: Variant) -> Dictionary:
	if graph == null:
		return _failure_result("电路图为空，无法判定")
	if level == null:
		return _failure_result("关卡未加载，无法判定")

	var input_defs: Array = level.get_goal_inputs()
	var output_defs: Array = level.get_goal_outputs()
	var table: Array = level.get_truth_table()
	if input_defs.is_empty() or output_defs.is_empty() or table.is_empty():
		return _failure_result("关卡目标真值表结构不完整")

	var work_graph: Variant = _clone_graph(graph)
	if work_graph == null:
		return _failure_result("电路图复制失败，无法判定")
	for input_def in input_defs:
		if not work_graph.has_component(String(input_def["component"])):
			return _failure_result("关卡输入元件缺失：%s" % input_def["component"])
	for output_def in output_defs:
		if not work_graph.has_component(String(output_def["component"])):
			return _failure_result("关卡输出元件缺失：%s" % output_def["component"])

	var evaluator = CircuitEvaluatorScript.new(work_graph)
	var failures: Array[Dictionary] = []
	var checked_combinations: int = 0
	var total_combinations: int = 1 << input_defs.size()

	for combination in range(total_combinations):
		var values: Dictionary = _combination_values(input_defs, combination)
		for input_def in input_defs:
			var component_id: String = String(input_def["component"])
			if not work_graph.set_component_state(component_id, bool(values[String(input_def["key"])])):
				return _failure_result("无法设置输入开关 %s 的状态" % component_id)

		evaluator.evaluate_all()
		checked_combinations += 1

		var row: Dictionary = level.find_table_row(values)
		if row.is_empty():
			failures.append({
				"row": 0,
				"inputs": values.duplicate(),
				"output_key": "",
				"expected": false,
				"actual": false,
				"reason": "真值表缺少该输入组合",
			})
			continue

		var row_number: int = int(row["row"])
		var row_data: Dictionary = row["data"]
		for output_def in output_defs:
			var output_key: String = String(output_def["key"])
			var actual: bool = bool(evaluator.get_value(
				String(output_def["component"]), String(output_def["port"])
			))
			var expected: bool = bool(row_data.get(output_key, false))
			if actual != expected:
				failures.append({
					"row": row_number,
					"inputs": values.duplicate(),
					"output_key": output_key,
					"expected": expected,
					"actual": actual,
					"reason": "输出不符",
				})

	return {
		"ok": failures.is_empty(),
		"error": "",
		"checked_combinations": checked_combinations,
		"failures": failures,
	}


## 把失败项格式化为可展示文本：行号 + 输入组合 + 期望/实际。
static func format_failure(failure: Dictionary) -> String:
	var row: int = int(failure.get("row", 0))
	var inputs: Dictionary = failure.get("inputs", {})
	var keys: Array = inputs.keys()
	keys.sort()
	var parts: Array[String] = []
	for key in keys:
		parts.append("%s=%s" % [String(key), _bit_text(bool(inputs[key]))])
	var prefix: String = "第 %d 行" % row if row > 0 else "未匹配组合"
	return "%s（%s）：%s 期望 %s，实际 %s" % [
		prefix,
		"，".join(parts),
		String(failure.get("output_key", "")),
		_bit_text(bool(failure.get("expected", false))),
		_bit_text(bool(failure.get("actual", false))),
	]


# ---------------------------------------------------------------------------
# 内部
# ---------------------------------------------------------------------------

static func _clone_graph(graph: Variant) -> Variant:
	var snapshot: Dictionary = graph.to_dict()
	if snapshot.is_empty():
		return null
	var clone: Variant = CircuitGraphScript.new()
	if clone.from_dict(snapshot) != "":
		return null
	return clone


## 组合位序：第一个输入为最高位，与 LevelDef 的覆盖校验保持一致。
static func _combination_values(input_defs: Array, combination: int) -> Dictionary:
	var values: Dictionary = {}
	var count: int = input_defs.size()
	for index in range(count):
		var key: String = String(input_defs[index]["key"])
		var bit: int = (combination >> (count - 1 - index)) & 1
		values[key] = bit == 1
	return values


static func _failure_result(message: String) -> Dictionary:
	return {
		"ok": false,
		"error": message,
		"checked_combinations": 0,
		"failures": [],
	}


static func _bit_text(value: bool) -> String:
	return "1" if value else "0"
