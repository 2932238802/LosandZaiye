extends "res://tests/test_case.gd"

## 汇总层回归（T-015，补 Review P2）。
## 覆盖：结构失败必须计入总失败数；失败数 > 0 → 退出码 1；全部通过 → 退出码 0；
##       并以子进程运行 run_tests.gd 验证「运行器 → 汇总层 → 退出码」整条链，
##       防止只测纯函数却漏掉运行器调用点回退（Review P2 的原始假绿路径）。

const RunSummary = preload("res://tests/run_summary.gd")
const RunnerJudge = preload("res://tests/runner_judge.gd")
const FAILURE_CASES_DIR: String = "res://tests/fixtures/runner_pipeline_cases"


static func _method_result(delta_assertions: int, delta_failures: int, done_received: bool) -> Dictionary:
	var result: Dictionary = RunnerJudge.judge(delta_assertions, delta_failures, done_received)
	result["delta_assertions"] = delta_assertions
	result["delta_failures"] = delta_failures
	return result


func test_structural_failures_counted_in_total() -> void:
	var results: Array = [
		_method_result(0, 0, false),  # 零断言 + 未调用 done()
		_method_result(1, 0, false),  # 未调用 done()
		_method_result(2, 1, true),   # 断言失败
	]
	var summary: Dictionary = RunSummary.summarize(results, 0, 1)
	assert_eq(summary["total_failures"], 3, "2 次结构失败 + 1 次断言失败都必须计入总失败数")
	assert_eq(summary["total_assertions"], 3, "断言总数应累加")
	assert_eq(summary["exit_code"], 1, "有失败时退出码必须为 1")
	done()


func test_case_level_failures_counted() -> void:
	var summary: Dictionary = RunSummary.summarize([], 1, 0)
	assert_eq(summary["total_failures"], 1, "用例级结构失败（加载/实例化/未继承基类）必须计入总失败数")
	assert_eq(summary["exit_code"], 1, "用例级失败时退出码必须为 1")
	done()


func test_all_pass_maps_to_exit_zero() -> void:
	var results: Array = [_method_result(2, 0, true), _method_result(1, 0, true)]
	var summary: Dictionary = RunSummary.summarize(results, 0, 2)
	assert_eq(summary["total_failures"], 0, "全部通过时失败数应为 0")
	assert_eq(summary["exit_code"], 0, "全部通过时退出码必须为 0")
	assert_eq(summary["case_files"], 2, "用例文件数应保留")
	assert_eq(RunSummary.exit_code(0), 0, "exit_code(0) 应为 0")
	assert_eq(RunSummary.exit_code(1), 1, "exit_code(1) 应为 1")
	done()


func test_runner_subprocess_fails_on_structural_failure() -> void:
	# 端到端：子进程运行 run_tests.gd，指向只含结构失败夹具的目录；退出码必须为 1。
	# 该用例保护「运行器是否真的把结构失败交给汇总层」，纯函数测试覆盖不到调用点。
	var output: Array = []
	var args: PackedStringArray = [
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/run_tests.gd",
		"--", "--cases-dir=" + FAILURE_CASES_DIR,
	]
	var exit_code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var stdout: String = str(output[0]) if output.size() > 0 else ""
	assert_eq(exit_code, 1, "子进程运行结构失败用例时退出码必须为 1")
	assert_true(stdout.contains("_probe_structural_failure_test.gd"), "子进程应实际执行夹具用例，而非因未发现用例而失败")
	done()
