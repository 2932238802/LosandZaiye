class_name LevelCatalog
extends RefCounted

## UI 关卡目录（T-010）：5 关的展示信息与解锁判定。
## 单一事实来源：03-design §3.2「关卡列表」。
## 只放展示层数据与纯函数；关卡加载、判定与进度写入分别归 T-007 / T-008 / Progress。

const LEVEL_IDS: Array[String] = ["L01", "L02", "L03", "L04", "L05"]
const LEVEL_TITLES: Array[String] = ["点亮灯泡", "与门", "或门", "非门", "异或门"]

## 可选挑战关（T-024）：L05 后的「半加器」顶点关。
## 不加入 LEVEL_IDS，因此不影响 5 关解锁条件与自由创造判定；通关 5 关教学后可选。
const OPTIONAL_LEVEL_IDS: Array[String] = ["L06"]
const OPTIONAL_LEVEL_TITLES: Array[String] = ["半加器（可选）"]


## 关卡总数（仅教学关）。
static func count() -> int:
	return LEVEL_IDS.size()


## 是否为已知关卡 id（含可选挑战关）。
static func has_level(level_id: String) -> bool:
	return LEVEL_IDS.has(level_id) or OPTIONAL_LEVEL_IDS.has(level_id)


## 是否为可选挑战关（不参与 5 关解锁链）。
static func is_optional_level(level_id: String) -> bool:
	return OPTIONAL_LEVEL_IDS.has(level_id)


## 解锁规则：第 1 关始终解锁；其余关卡需上一关已通关；已通关一定视为解锁。
## 可选挑战关需 5 关教学全部通关（与自由创造同一门槛）。
static func is_unlocked(level_id: String, completed_levels: Array) -> bool:
	if is_optional_level(level_id):
		return is_free_play_unlocked(completed_levels)
	var index: int = LEVEL_IDS.find(level_id)
	if index < 0:
		return false
	if index == 0 or completed_levels.has(level_id):
		return true
	return completed_levels.has(LEVEL_IDS[index - 1])


## 自由创造（沙盒）在 5 关教学全部通关后解锁。
static func is_free_play_unlocked(completed_levels: Array) -> bool:
	for level_id in LEVEL_IDS:
		if not completed_levels.has(level_id):
			return false
	return true


## 关卡列表视图：id / order / title / completed / unlocked。
static func entries(completed_levels: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in range(LEVEL_IDS.size()):
		var level_id: String = LEVEL_IDS[index]
		result.append({
			"id": level_id,
			"order": index + 1,
			"title": LEVEL_TITLES[index],
			"completed": completed_levels.has(level_id),
			"unlocked": is_unlocked(level_id, completed_levels),
		})
	return result


## 可选挑战关列表视图（字段同 entries）；order 接在 5 关教学之后。
static func optional_entries(completed_levels: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in range(OPTIONAL_LEVEL_IDS.size()):
		var level_id: String = OPTIONAL_LEVEL_IDS[index]
		result.append({
			"id": level_id,
			"order": LEVEL_IDS.size() + index + 1,
			"title": OPTIONAL_LEVEL_TITLES[index],
			"completed": completed_levels.has(level_id),
			"unlocked": is_unlocked(level_id, completed_levels),
			"optional": true,
		})
	return result


## 第一个未通关的教学关；全部通关返回 ""。
static func first_unfinished_level_id(completed_levels: Array) -> String:
	for level_id in LEVEL_IDS:
		if not completed_levels.has(level_id):
			return level_id
	return ""
