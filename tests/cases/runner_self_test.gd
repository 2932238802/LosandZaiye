extends "res://tests/test_case.gd"

## 运行器自检用例（T-012 返工）。
## 覆盖：零断言判失败、未调用 done() 判失败、正常路径通过、断言失败判失败。
## 这些自检用例本身必须通过；故意失败的“用例”放在 tests/fixtures/，不会被运行器当成用例执行。

const RunnerJudge = preload("res://tests/runner_judge.gd")
const ZERO_ASSERT_CASE = preload("res://tests/fixtures/case_zero_assert.gd")
const MISSING_DONE_CASE = preload("res://tests/fixtures/case_missing_done.gd")
const OK_CASE = preload("res://tests/fixtures/case_ok.gd")


func test_zero_assertion_case_is_failure() -> void:
	var case_instance = ZERO_ASSERT_CASE.new()
	var result: Dictionary = RunnerJudge.run_method(case_instance, "test_zero_assertions")
	assert_false(result["ok"], "零断言用例应判失败")
	assert_true(result["structural_failure"], "零断言应标记为结构性失败")
	assert_eq(result["delta_assertions"], 0, "零断言用例的断言数应为 0")
	assert_true(result["reasons"].has(RunnerJudge.REASON_ZERO_ASSERTIONS), "失败原因应说明零断言")
	done()


func test_missing_done_case_is_failure() -> void:
	var case_instance = MISSING_DONE_CASE.new()
	var result: Dictionary = RunnerJudge.run_method(case_instance, "test_without_done")
	assert_false(result["ok"], "未调用 done() 的用例应判失败")
	assert_true(result["structural_failure"], "未调用 done() 应标记为结构性失败")
	assert_eq(result["delta_assertions"], 1, "该夹具应执行 1 条断言")
	assert_true(result["reasons"].has(RunnerJudge.REASON_MISSING_DONE), "失败原因应说明缺少 done()")
	done()


func test_normal_case_passes() -> void:
	var case_instance = OK_CASE.new()
	var result: Dictionary = RunnerJudge.run_method(case_instance, "test_with_assertion_and_done")
	assert_true(result["ok"], "正常用例（有断言且调用 done()）应通过")
	assert_false(result["structural_failure"], "正常用例不应标记为结构性失败")
	assert_eq(result["delta_assertions"], 1, "正常用例的断言数应为 1")
	done()


func test_assertion_failure_stays_failure() -> void:
	var result: Dictionary = RunnerJudge.judge(3, 1, true)
	assert_false(result["ok"], "有断言失败时应判失败")
	assert_false(result["structural_failure"], "断言失败不是结构性失败")
	done()
