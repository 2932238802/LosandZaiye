extends "res://tests/test_case.gd"

## 测试夹具（T-012 返工）：有断言但未调用 done() 的用例。
## 仅用于 tests/cases/runner_self_test.gd 验证运行器判定，不属于正式用例。


func test_without_done() -> void:
	assert_eq(1, 1, "夹具：断言通过但未调用 done()")
