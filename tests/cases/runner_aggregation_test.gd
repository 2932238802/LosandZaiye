extends "res://tests/test_case.gd"

## 汇总层回归（T-015，补 Review P2）。
## 覆盖：结构失败必须计入总失败数；失败数 > 0 → 退出码 1；全部通过 → 退出码 0；
##       并以子进程运行 run_tests.gd 验证「运行器 → 汇总层 → 退出码」整条链，
##       防止只测纯函数却漏掉运行器调用点回退（Review P2 的原始假绿路径）。

const RunSummary = preload("res://tests/run_summary.gd")
const RunnerJudge = preload("res://tests/runner_judge.gd")
const FAILURE_CASES_DIR: String = "res://tests/fixtures/runner_pipeline_cases"
const PARSE_ERROR_CASES_DIR: String = "user://t032_parse_error_cases"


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


func test_runner_subprocess_fails_on_parse_error_case() -> void:
	# 端到端（T-032）：临时目录写入含未声明标识符、无法解析的用例脚本；
	# 子进程运行 run_tests.gd 必须把它计为用例级失败（EXIT=1），并打印文件名与可读原因。
	# 用 user:// 临时目录而非 tests/cases/，避免把故意坏的 .gd 永久留在工程里。
	var probe_dir: String = PARSE_ERROR_CASES_DIR
	_remove_dir_recursive(probe_dir)
	var make_error: Error = DirAccess.make_dir_recursive_absolute(probe_dir)
	assert_eq(make_error, OK, "应能创建临时用例目录")
	var probe_path: String = probe_dir.path_join("_probe_parse_error_test.gd")
	var file: FileAccess = FileAccess.open(probe_path, FileAccess.WRITE)
	assert_true(file != null, "应能写入临时坏脚本")
	if file == null:
		_remove_dir_recursive(probe_dir)
		done()
		return
	file.store_string("extends \"res://tests/test_case.gd\"\n\nfunc test_never_runs() -> void:\n\tundefined_symbol_that_does_not_exist.call_me()\n")
	file.close()

	var output: Array = []
	var args: PackedStringArray = [
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/run_tests.gd",
		"--", "--cases-dir=" + probe_dir,
	]
	var exit_code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var stdout: String = str(output[0]) if output.size() > 0 else ""
	_remove_dir_recursive(probe_dir)

	assert_eq(exit_code, 1, "解析失败的用例脚本必须让运行器退出码为 1")
	assert_true(stdout.contains("_probe_parse_error_test.gd"), "输出应包含坏脚本文件名，便于定位")
	assert_true(stdout.contains("[FAIL]"), "输出应标记为失败")
	assert_false(stdout.contains("结果：全部通过"), "解析失败时不得输出「全部通过」")
	done()


static func _remove_dir_recursive(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	for dir_name in dir.get_directories():
		_remove_dir_recursive(path.path_join(dir_name))
	for file_name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)
