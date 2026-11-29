extends RefCounted

## 用例方法与结果判定（T-012 返工）。
## 与 tests/run_tests.gd 共用同一套判定，便于运行器自检用例直接验证“假绿”路径：
## - 零断言：方法未执行到任何断言（断言前运行期错误 / 内置 assert 中断）；
## - 未调用 done()：方法有断言但中途中断，未走到完成哨兵；
## - 断言失败：由基类记录的具体失败信息。
## 三类任一成立即判失败。

const REASON_ZERO_ASSERTIONS: String = "0 断言（方法未执行到断言或中途出错）"
const REASON_MISSING_DONE: String = "未调用 done()（方法可能中途中断）"


## 纯判定函数：给定一次方法执行的增量，返回是否通过及失败原因。
static func judge(delta_assertions: int, delta_failures: int, done_received: bool) -> Dictionary:
	var reasons: Array[String] = []
	if delta_assertions == 0:
		reasons.append(REASON_ZERO_ASSERTIONS)
	if not done_received:
		reasons.append(REASON_MISSING_DONE)
	var structural_failure: bool = not reasons.is_empty()
	return {
		"ok": not structural_failure and delta_failures == 0,
		"structural_failure": structural_failure,
		"reasons": reasons,
	}


## 执行一个 `test_*` 方法并判定结果。
## 若方法在断言前/中途发生运行期错误，GDScript 只会中断该方法并返回本函数，
## 因此这里能稳定观察到 `done_called == false` 或断言数为 0。
static func run_method(case_instance: Object, method_name: String) -> Dictionary:
	var assertions_before: int = case_instance.get("assertions")
	var failures_before: int = case_instance.get("failures").size()
	case_instance.set("done_called", false)
	case_instance.call(method_name)
	var delta_assertions: int = case_instance.get("assertions") - assertions_before
	var delta_failures: int = case_instance.get("failures").size() - failures_before
	var done_received: bool = case_instance.get("done_called") == true
	var result: Dictionary = judge(delta_assertions, delta_failures, done_received)
	result["delta_assertions"] = delta_assertions
	result["delta_failures"] = delta_failures
	result["failures_before"] = failures_before
	return result
