extends "res://tests/test_case.gd"

## 管线级回归夹具（T-015）：故意判为结构失败（断言后不调用 done()）。
## 仅当 run_tests.gd 以 `-- --cases-dir=res://tests/fixtures/runner_pipeline_cases` 启动时执行；
## 不在 tests/cases/ 下，因此不会进入正式套件，也不会留下故意失败用例。


func test_always_structural_failure() -> void:
	assert_true(true, "该夹具故意在断言后中断，不调用 done()")
