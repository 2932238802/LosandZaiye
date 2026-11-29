extends "res://tests/test_case.gd"

## 测试夹具（T-012 返工）：正常用例（有断言且调用 done()）。
## 仅用于 tests/cases/runner_self_test.gd 验证运行器判定，不属于正式用例。


func test_with_assertion_and_done() -> void:
	assert_eq(1, 1, "夹具：正常断言")
	done()
