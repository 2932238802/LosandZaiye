class_name LevelRunner
extends RefCounted

## 关卡运行器（T-007 / R-003）：把关卡定义变成可玩电路，负责重置、判定与通关持久化。
## - setup(): 载入 LevelDef，按 fixed_components 建初始图（固定元件由关卡预置）。
## - reset(): 重建初始图，不触碰通关记录（AC-003-6）。
## - check(): 经 TruthTableChecker 判定；通过时写入 progress.completed_levels（AC-003-5）。
## - 固定元件 id 与关卡目标绑定，玩家新增元件不改变判定映射。
## 玩法 UI 在 scripts/levels/level_play.gd；本类不依赖场景树。

const CircuitGraphScript = preload("res://scripts/core/circuit_graph.gd")
const LevelDefScript = preload("res://scripts/levels/level_def.gd")
const TruthTableCheckerScript = preload("res://scripts/levels/truth_table_checker.gd")
const LevelCatalogScript = preload("res://scripts/ui/level_catalog.gd")

const LEVELS_DIR: String = "res://resources/levels"

var level: Variant = null
var graph: Variant = null
var progress: Variant = null
var last_check: Dictionary = {}


## 载入关卡并建立初始图；progress_ref 可为 null（纯判定）。返回 "" 或失败原因。
func setup(level_def: Variant, progress_ref: Variant = null) -> String:
	level = level_def
	progress = progress_ref
	last_check = {}
	return reset()


## 重置为关卡初始状态；只重建图，不改动 progress / 通关记录。
func reset() -> String:
	if level == null:
		return "关卡未加载"
	var new_graph: Variant = CircuitGraphScript.new(
		"level_%s" % level.id, "关卡 %s" % level.id, ""
	)
	for raw_component in level.fixed_components:
		var component: Dictionary = raw_component
		# 固定元件若带 label（A/B/Y），默认名沿用 label；否则由 CircuitGraph 按类型生成 CODE_n
		# （T-045 / AC-002-22 / D-036）。
		var error: String = new_graph.add_component(
			String(component["id"]),
			String(component["type"]),
			component["pos"],
			0,
			bool(component.get("state", false)),
			String(component.get("label", ""))
		)
		if error != "":
			return "关卡固定元件搭建失败：%s" % error
	graph = new_graph
	return ""


## 判定当前图。通过时写进度（首次通关才落盘），返回判定结果并附 save_error。
func check() -> Dictionary:
	if level == null or graph == null:
		return {
			"ok": false,
			"error": "关卡未就绪",
			"checked_combinations": 0,
			"failures": [],
		}
	var result: Dictionary = TruthTableCheckerScript.check(graph, level)
	last_check = result
	if bool(result.get("ok", false)):
		result["save_error"] = _record_completion()
	return result


func is_completed() -> bool:
	if level == null or progress == null:
		return false
	return progress.is_completed(level.id)


## 玩家能否放置该类型（关卡 allowed_components 白名单）。
func can_add_component(component_type: String) -> bool:
	if level == null:
		return false
	return level.allowed_components.has(component_type)


## 是否为关卡预置的固定元件（不可删除）。
func is_fixed_component(component_id: String) -> bool:
	if level == null:
		return false
	for raw_component in level.fixed_components:
		if String(raw_component["id"]) == component_id:
			return true
	return false


func get_locked_component_ids() -> Array[String]:
	var locked: Array[String] = []
	if level == null:
		return locked
	for raw_component in level.fixed_components:
		locked.append(String(raw_component["id"]))
	return locked


func _record_completion() -> String:
	if progress == null:
		return ""
	# 已通关时不重复落盘，避免每次检查都写文件。
	if not progress.mark_completed(level.id):
		return ""
	return progress.save()


# ---------------------------------------------------------------------------
# 关卡文件发现（正式 5 关内容由 T-008 写入 resources/levels/）
# ---------------------------------------------------------------------------

## 读取并校验关卡文件。返回 [error, LevelDef]；失败时 error 非空、第二项为 null。
static func load_level_file(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return ["关卡文件不存在：%s" % path, null]
	var text: String = FileAccess.get_file_as_string(path)
	if FileAccess.get_open_error() != OK:
		return ["关卡文件读取失败：%s（错误 %d）" % [path, FileAccess.get_open_error()], null]
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return [
			"关卡 JSON 解析失败（第 %d 行：%s）：%s" % [
				parser.get_error_line(), parser.get_error_message(), path
			],
			null,
		]
	var level: Variant = LevelDefScript.new()
	var error: String = level.from_dict(parser.data)
	if error != "":
		return [error, null]
	return ["", level]


## 返回 resources/levels 下全部 JSON 路径（已排序）。
static func level_file_paths() -> Array[String]:
	var paths: Array[String] = []
	var dir: DirAccess = DirAccess.open(LEVELS_DIR)
	if dir == null:
		return paths
	for file_name in dir.get_files():
		if file_name.ends_with(".json"):
			paths.append(LEVELS_DIR.path_join(file_name))
	paths.sort()
	return paths


## 按关卡 id 查找 JSON 路径；找不到返回 ""。
static func find_level_path(level_id: String) -> String:
	if level_id == "":
		return ""
	for path in level_file_paths():
		var loaded: Array = load_level_file(path)
		if loaded[0] == "" and loaded[1] != null and String(loaded[1].id) == level_id:
			return path
	return ""


## 第一份可用关卡文件；没有返回 ""。
static func first_level_path() -> String:
	var paths: Array[String] = level_file_paths()
	if paths.is_empty():
		return ""
	return paths[0]


## 5 关教学全部完成后自由创造解锁（D-003 / AC-003-5）。
static func is_free_play_unlocked(progress_ref: Variant) -> bool:
	if progress_ref == null:
		return false
	return LevelCatalogScript.is_free_play_unlocked(progress_ref.get_completed_levels())


# ---------------------------------------------------------------------------
# 自由模式种子电路（T-024 / 03-design §9.4）
# ---------------------------------------------------------------------------

## 半成品种子：A/B 开关 + 与门 + 灯，A→与门 a、与门→灯已接，B 留空。
## 玩家补上 B→与门 b 即达成首个可选目标「两个开关都开灯才亮」。
static func make_sandbox_seed_graph() -> Variant:
	var graph: Variant = CircuitGraphScript.new("sandbox_seed", "自由创造", "")
	graph.add_component("A", "input_switch", Vector2i(2, 2))
	graph.add_component("B", "input_switch", Vector2i(2, 5))
	graph.add_component("G", "and_gate", Vector2i(5, 3))
	graph.add_component("Y", "output_lamp", Vector2i(8, 3))
	graph.connect_ports("A", "out", "G", "a")
	graph.connect_ports("G", "out", "Y", "in")
	return graph


## 空白沙盒图（「清空」用）；仍是合法电路文档，可直接交给 Canvas.load_graph。
static func make_empty_sandbox_graph() -> Variant:
	return CircuitGraphScript.new("sandbox", "自由创造", "")
