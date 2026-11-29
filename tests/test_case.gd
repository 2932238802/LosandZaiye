extends RefCounted

## 极简断言基类（无第三方依赖，见 D-006）。
## 用例脚本统一 `extends "res://tests/test_case.gd"`，
## 由 tests/run_tests.gd 负责发现 `test_*` 方法并汇总结果。

var failures: Array[String] = []
var assertions: int = 0
## 完成哨兵：每个 `test_*` 方法最后必须调用 `done()`。
## 运行器在方法返回后若未收到，视为中途中断并判失败（覆盖“断言之后脚本错误”）。
var done_called: bool = false


func done() -> void:
	done_called = true


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	assertions += 1
	if actual != expected:
		failures.append(_describe("assert_eq", message, "期望 %s，实际 %s" % [str(expected), str(actual)]))


func assert_true(condition: bool, message: String = "") -> void:
	assertions += 1
	if not condition:
		failures.append(_describe("assert_true", message, "期望 true，实际 false"))


func assert_false(condition: bool, message: String = "") -> void:
	assertions += 1
	if condition:
		failures.append(_describe("assert_false", message, "期望 false，实际 true"))


func _describe(kind: String, message: String, detail: String) -> String:
	var label: String = message if message != "" else "(未命名断言)"
	return "%s：%s（%s）" % [label, detail, kind]
