extends SceneTree

## headless 测试运行器（T-012，汇总层 T-015，无第三方依赖，见 D-006）。
## 用法：godot --headless --path . --script tests/run_tests.gd
##       可选（供 T-015 子进程级回归）：... -- --cases-dir=res://tests/fixtures/xxx
## 约定：只发现 `<cases-dir>/*_test.gd`（其他脚本/辅助文件不会被当作用例执行）；
##       用例脚本继承 res://tests/test_case.gd，暴露 `test_*` 方法；
##       每个 `test_*` 方法最后必须调用 `done()`（完成哨兵）。
## 判定：零断言、未调用 done()、断言失败任一成立即判失败。
## 汇总：断言/失败计数与退出码统一由 tests/run_summary.gd 计算，运行器只负责收集结果。
## 退出码：全部通过 0；有失败 1。

const CASES_DIR: String = "res://tests/cases"
const CASES_DIR_ARG_PREFIX: String = "--cases-dir="
const CASE_SUFFIX: String = "_test.gd"
const RunnerJudge = preload("res://tests/runner_judge.gd")
const RunSummary = preload("res://tests/run_summary.gd")

var _method_results: Array = []
var _case_level_failures: int = 0
var _case_files: int = 0
var _cases_dir: String = CASES_DIR


func _init() -> void:
	print("== LosandZaiye headless 测试 ==")
	_cases_dir = _resolve_cases_dir()
	var case_paths: Array[String] = _discover_case_scripts()
	if case_paths.is_empty():
		print("[FAIL] 未发现用例脚本：%s/*%s" % [_cases_dir, CASE_SUFFIX])
		_case_level_failures += 1
	else:
		for path in case_paths:
			_run_case_script(path)

	# 汇总层（T-015）：所有计数/退码集中在 run_summary.gd，避免运行器内重复且可测性差的逻辑。
	var summary: Dictionary = RunSummary.summarize(_method_results, _case_level_failures, _case_files)
	print("----------------------------------------")
	print("用例文件：%d，断言：%d，失败：%d" % [summary["case_files"], summary["total_assertions"], summary["total_failures"]])
	if summary["exit_code"] == 0:
		print("结果：全部通过")
	else:
		print("结果：失败")
	quit(summary["exit_code"])


func _resolve_cases_dir() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(CASES_DIR_ARG_PREFIX):
			return arg.trim_prefix(CASES_DIR_ARG_PREFIX)
	return CASES_DIR


func _discover_case_scripts() -> Array[String]:
	var paths: Array[String] = []
	var dir: DirAccess = DirAccess.open(_cases_dir)
	if dir == null:
		push_error("无法打开测试目录：%s" % _cases_dir)
		return paths
	for file_name in dir.get_files():
		if file_name.ends_with(CASE_SUFFIX):
			paths.append(_cases_dir.path_join(file_name))
	paths.sort()
	return paths


func _run_case_script(path: String) -> void:
	# T-032：Godot 对含解析/编译错误的脚本，load() 仍返回非 null 的 invalid GDScript；
	# 直接 script.new() 会在运行期报错并中断本函数，导致失败未计数（假通过）。
	# 实测（Godot 4.7.2）：坏脚本 can_instantiate()==false，好脚本为 true，故实例化前先判。
	var loaded: Variant = load(path)
	var script: GDScript = loaded as GDScript
	if script == null:
		_record_case_failure(path, "无法加载用例脚本（load 返回 null 或非 GDScript）")
		return
	if not script.can_instantiate():
		_record_case_failure(path, "无法实例化用例脚本（解析/编译失败，见上方 SCRIPT ERROR）")
		return

	var case_instance: Variant = script.new()
	if case_instance == null:
		_record_case_failure(path, "实例化返回 null（脚本可能未继承 RefCounted）")
		return
	if case_instance.get("assertions") == null or case_instance.get("failures") == null:
		_record_case_failure(path, "用例脚本未继承 tests/test_case.gd")
		return

	var file_name: String = path.get_file()
	var test_methods: Array[String] = _collect_test_methods(case_instance)
	if test_methods.is_empty():
		# 被当作用例发现的脚本却没有任何 test_* 方法：它不会执行任何断言，同样不能假绿。
		_case_files += 1
		_record_case_failure(path, "未发现 test_* 方法（该用例脚本不会执行任何断言）")
		return

	_case_files += 1
	for method_name in test_methods:
		var result: Dictionary = RunnerJudge.run_method(case_instance, method_name)
		_method_results.append(result)
		var delta_assertions: int = result["delta_assertions"]
		var delta_failures: int = result["delta_failures"]
		if result["ok"]:
			print("[PASS] %s::%s（%d 断言）" % [file_name, method_name, delta_assertions])
		else:
			print("[FAIL] %s::%s（%d 失败 / %d 断言）" % [file_name, method_name, delta_failures, delta_assertions])
			for reason in result["reasons"]:
				print("       - %s" % reason)
			for index in range(result["failures_before"], case_instance.failures.size()):
				print("       - %s" % case_instance.failures[index])


func _record_case_failure(path: String, reason: String) -> void:
	_case_level_failures += 1
	print("[FAIL] %s：%s" % [path, reason])


func _collect_test_methods(case_instance: Object) -> Array[String]:
	var methods: Array[String] = []
	for method in case_instance.get_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("test_") and not methods.has(method_name):
			methods.append(method_name)
	methods.sort()
	return methods
