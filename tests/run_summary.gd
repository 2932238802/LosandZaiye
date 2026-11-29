extends RefCounted

## 测试运行器汇总层（T-015，补 Review P2，无第三方依赖，见 D-006）。
## 把「方法结果 → 断言/失败总数 → 退出码」集中为纯逻辑，由 tests/run_tests.gd 调用，
## 并由 tests/cases/runner_aggregation_test.gd 独立回归；运行器内不再保留重复计数逻辑。
## 不变量：
## - 结构失败（零断言 / 未调用 done()）即使 delta_failures == 0 也必须计入 1 次失败；
## - 用例级结构失败（脚本加载/实例化/未继承基类）必须计入失败总数；
## - 失败总数 > 0 时退出码为 1，否则为 0。


## 汇总一批方法结果与用例级结构失败，返回打印与退码所需字段。
## method_results 中每项为 tests/runner_judge.gd `run_method()` 的返回字典。
static func summarize(method_results: Array, case_level_failures: int = 0, case_files: int = 0) -> Dictionary:
	var total_assertions: int = 0
	var total_failures: int = 0
	for result in method_results:
		total_assertions += int(result.get("delta_assertions", 0))
		total_failures += int(result.get("delta_failures", 0))
		if bool(result.get("structural_failure", false)):
			total_failures += 1
	total_failures += maxi(0, case_level_failures)
	return {
		"case_files": case_files,
		"total_assertions": total_assertions,
		"total_failures": total_failures,
		"exit_code": exit_code(total_failures),
	}


## 退出码映射：有任何失败即 1，否则 0。
static func exit_code(total_failures: int) -> int:
	return 1 if total_failures > 0 else 0
