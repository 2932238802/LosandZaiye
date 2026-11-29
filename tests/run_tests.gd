extends SceneTree

## headless 测试运行器（T-012，无第三方依赖，见 D-006）。
## 用法：godot --headless --path . --script tests/run_tests.gd
## 约定：只发现 `tests/cases/*_test.gd`（其他脚本/辅助文件不会被当作用例执行）；
##       用例脚本继承 res://tests/test_case.gd，暴露 `test_*` 方法；
##       每个 `test_*` 方法最后必须调用 `done()`（完成哨兵）。
## 判定：零断言、未调用 done()、断言失败任一成立即判失败。
## 退出码：全部通过 0；有失败 1。

const CASES_DIR: String = "res://tests/cases"
const CASE_SUFFIX: String = "_test.gd"
const RunnerJudge = preload("res://tests/runner_judge.gd")

var _total_assertions: int = 0
var _total_failures: int = 0
var _case_files: int = 0


func _init() -> void:
	print("== LosandZaiye headless 测试 ==")
	var case_paths: Array[String] = _discover_case_scripts()
	if case_paths.is_empty():
		print("[FAIL] 未发现用例脚本：%s/*%s" % [CASES_DIR, CASE_SUFFIX])
		quit(1)
		return

	for path in case_paths:
		_run_case_script(path)

	print("----------------------------------------")
	print("用例文件：%d，断言：%d，失败：%d" % [_case_files, _total_assertions, _total_failures])
	if _total_failures > 0:
		print("结果：失败")
		quit(1)
	else:
		print("结果：全部通过")
		quit(0)


func _discover_case_scripts() -> Array[String]:
	var paths: Array[String] = []
	var dir: DirAccess = DirAccess.open(CASES_DIR)
	if dir == null:
		push_error("无法打开测试目录：%s" % CASES_DIR)
		return paths
	for file_name in dir.get_files():
		if file_name.ends_with(CASE_SUFFIX):
			paths.append(CASES_DIR.path_join(file_name))
	paths.sort()
	return paths


func _run_case_script(path: String) -> void:
	var script: GDScript = load(path) as GDScript
	if script == null:
		_total_failures += 1
		print("[FAIL] 无法加载用例脚本：%s" % path)
		return

	var case_instance = script.new()
	if case_instance == null:
		_total_failures += 1
		print("[FAIL] 无法实例化用例脚本：%s" % path)
		return
	if case_instance.get("assertions") == null or case_instance.get("failures") == null:
		_total_failures += 1
		print("[FAIL] 用例脚本未继承 tests/test_case.gd：%s" % path)
		return

	var file_name: String = path.get_file()
	var test_methods: Array[String] = _collect_test_methods(case_instance)
	if test_methods.is_empty():
		print("[WARN] %s 没有 test_* 方法" % file_name)

	_case_files += 1
	for method_name in test_methods:
		var result: Dictionary = RunnerJudge.run_method(case_instance, method_name)
		var delta_assertions: int = result["delta_assertions"]
		var delta_failures: int = result["delta_failures"]
		_total_assertions += delta_assertions
		_total_failures += delta_failures
		if result["structural_failure"]:
			_total_failures += 1
		if result["ok"]:
			print("[PASS] %s::%s（%d 断言）" % [file_name, method_name, delta_assertions])
		else:
			print("[FAIL] %s::%s（%d 失败 / %d 断言）" % [file_name, method_name, delta_failures, delta_assertions])
			for reason in result["reasons"]:
				print("       - %s" % reason)
			for index in range(result["failures_before"], case_instance.failures.size()):
				print("       - %s" % case_instance.failures[index])


func _collect_test_methods(case_instance: Object) -> Array[String]:
	var methods: Array[String] = []
	for method in case_instance.get_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("test_") and not methods.has(method_name):
			methods.append(method_name)
	methods.sort()
	return methods
