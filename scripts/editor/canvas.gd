class_name EditorCanvas
extends Control

## 编辑器画布（T-005 / T-006 / CR-001 / R-002 / AC-002-1~8、AC-005-5）。
## 单一事实来源：
## - 03-design §5「编辑器交互规格」：32px 网格、端口吸附 ≥24px、缩放 0.5×–2.0×、
##   撤销/重做基于图快照（上限 20 步）、新操作清空重做栈。
## - 03-design §2.4「导线交叉绘制」：跨桥方向、光晕、不改变拓扑（绘制在 wire_view.gd）。
## - 03-design §6「视觉规范」：背景/网格/选中/导线配色取自 PixelStyle。
##
## 职责边界：输入 → 模型（CircuitGraph）→ 求值（CircuitEvaluator）→ 视图
## （ComponentView / WireView）。求值语义归 T-003，本类只负责在 graph_changed
## （放置/移动提交/连线/删线/开关切换/撤销重做/整图载入）后标记脏并求值一次，
## 把结果经 signal_evaluated/结果字典回写到视图；空闲帧不重算（T-019）。
## 鼠标与触摸统一经 `InputRouter` 归一为指针动作（T-006）：单指拖元件/端口连线，
## 双指平移/缩放画布；应用切后台时经 SaveManager / AppState 自动存档。

signal graph_changed
signal selection_changed
## 放置/移动因网格占用被拒绝时发出，供宿主场景显示可见提示（T-020）。
signal placement_rejected(message: String)

const PixelStyle = preload("res://scripts/ui/pixel_style.gd")
const ComponentRegistry = preload("res://scripts/core/component_registry.gd")
const CircuitGraphScript = preload("res://scripts/core/circuit_graph.gd")
const CircuitEvaluatorScript = preload("res://scripts/core/circuit_evaluator.gd")
const WireViewScript = preload("res://scripts/editor/wire_view.gd")
const SelectionScript = preload("res://scripts/editor/selection.gd")
const UndoStackScript = preload("res://scripts/editor/undo_stack.gd")
const ComponentViewScene = preload("res://scenes/editor/component_view.tscn")
const InputRouterScript = preload("res://scripts/editor/input_router.gd")
const SaveManagerScript = preload("res://scripts/persistence/save_manager.gd")

const GRID_SIZE: int = PixelStyle.GRID_SIZE
const ZOOM_MIN: float = 0.5
const ZOOM_MAX: float = 2.0
const CANVAS_PADDING: float = 200.0
const DEFAULT_VIEW_SIZE: Vector2 = Vector2(960.0, 540.0)
const WIRE_HIT_RADIUS: float = 8.0
const HANDLE_HIT_RADIUS: float = 12.0
const DOUBLE_TAP_MS: int = 350
const DOUBLE_TAP_SLOP: float = 24.0
const HANDLE_MODE: String = "wire_handle"
const UNDO_LIMIT: int = 20
const DOCUMENT_ID: String = "canvas"
const DOCUMENT_NAME: String = "未命名"
const AUTOSAVE_DIR: String = "user://autosave"
const AUTOSAVE_ID: String = "canvas"

var _graph = null
## 画布求值器（T-019）：图变更/开关切换后由画布标脏求值；视图只读结果。
var _evaluator = null
var _world: Node2D = null
var _wire_view = null
var _component_layer: Node2D = null
var _preview = null
var _views: Dictionary = {}
var _selection = SelectionScript.new()
var _undo = UndoStackScript.new(UNDO_LIMIT)
var _ready_done: bool = false

var _zoom: float = 1.0
var _pan: Vector2 = Vector2.ZERO
var _component_seq: int = 0

var _panning: bool = false
var _pan_button: int = MOUSE_BUTTON_NONE
var _pan_last: Vector2 = Vector2.ZERO

var _drag_id: String = ""
var _drag_offset: Vector2 = Vector2.ZERO
var _drag_moved: bool = false
var _drag_origin_grid: Vector2i = Vector2i.ZERO

var _connecting: bool = false
var _connect_from: Dictionary = {}
var _connect_start: Vector2 = Vector2.ZERO

## 导线编辑（T-025）：双击/双触删除、中点手柄拖拽弯折。
var _pressed_wire_id: String = ""
var _last_wire_tap: Dictionary = {}
var _handle_drag: Dictionary = {}

var _palette_type: String = ""
var _last_message: String = ""

## 指针输入（T-006）：鼠标与触摸统一经 InputRouter；_pointer_mode 记录起手意图。
var _router = InputRouterScript.new()
var _pointer_mode: String = ""
var _autosave_dir: String = AUTOSAVE_DIR
var _last_pause_save: Dictionary = {}

## 关卡规则（T-007）：仅当关卡显式设置时启用；普通编辑器默认不受限。
var _level_rules_enabled: bool = false
var _locked_components: Dictionary = {}
var _allowed_types: Array = []


func _ready() -> void:
	ensure_ready()


## 幂等初始化；测试可脱离场景树直接调用（与 palette.ensure_entries 同一模式）。
func ensure_ready() -> void:
	if _ready_done:
		return
	_ready_done = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL

	_world = get_node_or_null("World") as Node2D
	if _world == null:
		_world = Node2D.new()
		_world.name = "World"
		add_child(_world)

	_wire_view = get_node_or_null("World/Wires") as Node2D
	if _wire_view == null:
		_wire_view = Node2D.new()
		_wire_view.name = "Wires"
		_wire_view.set_script(WireViewScript)
		_world.add_child(_wire_view)

	_component_layer = get_node_or_null("World/Components") as Node2D
	if _component_layer == null:
		_component_layer = Node2D.new()
		_component_layer.name = "Components"
		_world.add_child(_component_layer)

	_preview = PreviewLayer.new()
	_preview.name = "Preview"
	_preview.line_color = PixelStyle.TEXT
	_world.add_child(_preview)

	if _graph == null:
		_graph = CircuitGraphScript.new(DOCUMENT_ID, DOCUMENT_NAME, "")
	if _evaluator == null:
		_evaluator = CircuitEvaluatorScript.new(_graph)
		_evaluator.signal_evaluated.connect(_on_signal_evaluated)
		graph_changed.connect(_on_graph_changed)
	_undo.reset(_snapshot())
	_apply_world_transform()
	resized.connect(_on_resized)


# ---------------------------------------------------------------------------
# 查询接口（供 UI / 测试 / 后续任务使用）
# ---------------------------------------------------------------------------

func get_graph() -> Variant:
	ensure_ready()
	return _graph


## 画布持有的求值器（T-019）；测试可读取求值次数、振荡标记与端口电平。
func get_evaluator() -> Variant:
	ensure_ready()
	return _evaluator


## 手动标记脏并求值一次（宿主在画布外改动图后调用）；返回 {component_id: {端口: bool}}。
## 正常的图变更由画布内部经 graph_changed 自动触发，无需手动调用。
func reevaluate() -> Dictionary:
	ensure_ready()
	if _evaluator == null:
		return {}
	_evaluator.mark_dirty()
	return _evaluate_dirty()


## 导线当前是否承载高电平（用于验证求值→导线颜色绑定）。
func get_wire_high(wire_id: String) -> bool:
	ensure_ready()
	if _wire_view != null and is_instance_valid(_wire_view):
		return _wire_view.get_wire_high(wire_id)
	return false


func get_selection() -> Variant:
	ensure_ready()
	return _selection


func get_zoom() -> float:
	return _zoom


func get_pan() -> Vector2:
	return _pan


func get_last_message() -> String:
	return _last_message


func get_component_ids() -> Array:
	ensure_ready()
	return _views.keys()


func get_component_view(component_id: String) -> Variant:
	ensure_ready()
	return _views.get(component_id, null)


## 以 grid_pos 为左上角放置元件是否与已有 2×2 占位冲突（T-020）。
## ignore_component_id 用于移动自身；关卡预置元件同样计入占用。
func can_place_at(grid_pos: Vector2i, ignore_component_id: String = "") -> bool:
	ensure_ready()
	return _graph.can_place_at(grid_pos, ignore_component_id)


func is_cell_occupied(cell: Vector2i, ignore_component_id: String = "") -> bool:
	ensure_ready()
	return _graph.is_cell_occupied(cell, ignore_component_id)


func get_wire_count() -> int:
	ensure_ready()
	return _graph.get_wire_count()


## 端口世界坐标（画布世界坐标系，未乘缩放/平移）。
func get_port_world_position(component_id: String, port_name: String) -> Vector2:
	ensure_ready()
	var view: Variant = _views.get(component_id, null)
	if view == null or not is_instance_valid(view):
		return Vector2.ZERO
	return view.position + view.get_port_position(port_name)


## 端口热区边长（世界单位）。屏幕热区始终 ≥ 24px：低缩放时世界热区变大，
## 保证 AC-002-7「不出现点不中的小端口」；1× 时严格为 24。
func get_port_hotzone_world_size() -> float:
	return InputRouterScript.port_hotzone_world_size(_zoom)


func get_port_hotzone_screen_size() -> float:
	return InputRouterScript.port_hotzone_screen_size(_zoom)


## 导线当前折线（世界坐标，未含跨桥）；不存在返回空数组。
## 含 waypoints（T-025）：弯折点按网格坐标换算到世界坐标后正交重排。
func get_wire_points(wire_id: String) -> PackedVector2Array:
	ensure_ready()
	for wire in _graph.get_wires():
		if wire.id == wire_id:
			return _route_wire_points(wire)
	return PackedVector2Array()


## 导线弯折点（网格坐标 copies）；不存在返回空数组。
func get_wire_waypoints(wire_id: String) -> Array:
	ensure_ready()
	var result: Array = []
	var wire: Variant = _graph.get_wire(wire_id)
	if wire == null:
		return result
	for waypoint in wire.waypoints:
		result.append(waypoint)
	return result


## 设置导线弯折点；成功返回 true（记录撤销并刷新导线/手柄）。
## 弯折点不改变电气拓扑：只刷新几何，不触发全量求值（P3-2）。
func set_wire_waypoints(wire_id: String, waypoints: Array, record_undo: bool = true) -> bool:
	ensure_ready()
	var error: String = _graph.set_wire_waypoints(wire_id, waypoints)
	if error != "":
		_last_message = error
		return false
	_refresh_wires()
	if record_undo:
		_commit_undo()
	queue_redraw()
	return true


## 选中导线各逻辑线段中点手柄（世界坐标，未含跨桥）。
## 跨桥是渲染行为，compute_hops 在此之后才加，因此带跨桥时每条逻辑线段仍只有一个手柄。
func get_wire_handle_points(wire_id: String) -> Array:
	ensure_ready()
	var handles: Array = []
	var wire: Variant = _graph.get_wire(wire_id)
	if wire == null:
		return handles
	for segment in WireViewScript.route_segments(
		get_port_world_position(wire.from_component, wire.from_port),
		_waypoints_to_world(wire.waypoints),
		get_port_world_position(wire.to_component, wire.to_port)
	):
		handles.append((Vector2(segment["from"]) + Vector2(segment["to"])) * 0.5)
	return handles


## 当前导线视图上实际绘制的手柄（世界坐标）；供交互集成测试断言「视图层收到手柄」。
func get_wire_handle_view_points() -> PackedVector2Array:
	ensure_ready()
	if _wire_view != null and is_instance_valid(_wire_view):
		return _wire_view.get_handles()
	return PackedVector2Array()


func get_undo_count() -> int:
	return _undo.get_undo_count()


func get_redo_count() -> int:
	return _undo.get_redo_count()


func can_undo() -> bool:
	return _undo.can_undo()


func can_redo() -> bool:
	return _undo.can_redo()


# ---------------------------------------------------------------------------
# 切后台自动存档（T-006 / AC-005-5）
# ---------------------------------------------------------------------------

## 应用切后台时保存当前画布与进度（复用 SaveManager 电路文档格式与 AppState 进度格式，
## 不新增存档格式）。返回 {ok, progress, canvas, save_id}；`save_progress=false` 仅供
## 测试隔离进度文件。
func save_on_app_pause(save_progress: bool = true) -> Dictionary:
	ensure_ready()
	var result: Dictionary = {"ok": true, "progress": "skipped", "canvas": "", "save_id": ""}
	if save_progress:
		var app_state: Variant = _find_app_state()
		if app_state != null and app_state.has_method("save_progress"):
			var progress_error: String = String(app_state.save_progress())
			result["progress"] = progress_error
			if progress_error != "":
				result["ok"] = false
	var save_result: Dictionary = _autosave_manager().save(_graph)
	if bool(save_result.get("ok", false)):
		result["save_id"] = String(save_result.get("save_id", ""))
	else:
		result["canvas"] = String(save_result.get("error", "自动存档失败"))
		result["ok"] = false
	_last_pause_save = result.duplicate(true)
	return result


## 从切后台自动存档恢复画布；成功返回 true。由玩法场景在启动时调用。
func restore_autosave() -> bool:
	ensure_ready()
	var save_id: String = String(_graph.id) if String(_graph.id) != "" else AUTOSAVE_ID
	var loaded: Dictionary = _autosave_manager().load_doc(save_id)
	if not bool(loaded.get("ok", false)):
		_last_message = String(loaded.get("error", "没有可恢复的自动存档"))
		return false
	var document: Variant = loaded.get("doc", null)
	if document == null:
		_last_message = "自动存档内容为空"
		return false
	if not _apply_snapshot(document.to_dict()):
		return false
	_undo.reset(_snapshot())
	graph_changed.emit()
	_last_message = "已恢复自动存档"
	return true


func set_autosave_dir(path: String) -> void:
	_autosave_dir = path if path != "" else AUTOSAVE_DIR


func get_autosave_dir() -> String:
	return _autosave_dir


func get_last_pause_save() -> Dictionary:
	return _last_pause_save.duplicate(true)


func _autosave_manager() -> Variant:
	return SaveManagerScript.new(_autosave_dir)


func _find_app_state() -> Variant:
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		return (loop as SceneTree).root.get_node_or_null("AppState")
	return null


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		save_on_app_pause()


# ---------------------------------------------------------------------------
# 关卡规则与整图载入（T-007）
# ---------------------------------------------------------------------------

## 设置关卡规则：固定元件不可删除，玩家只能放置 allowed_component_types 中的元件。
## 显式调用后才启用；空 allowed 列表表示「本关不允许放置任何元件」。
func set_level_rules(locked_component_ids: Array, allowed_component_types: Array) -> void:
	_level_rules_enabled = true
	_locked_components.clear()
	for component_id in locked_component_ids:
		_locked_components[String(component_id)] = true
	_allowed_types.clear()
	for component_type in allowed_component_types:
		_allowed_types.append(String(component_type))


## 载入整张电路图（关卡预置/外部快照）并重建视图与撤销基线。
## 成功返回 ""；失败返回原因且保持原图不变。
func load_graph(snapshot: Dictionary) -> String:
	ensure_ready()
	var error: String = _graph.from_dict(snapshot)
	if error != "":
		_last_message = error
		return error
	_selection.clear()
	_connecting = false
	_connect_from = {}
	_drag_id = ""
	_drag_moved = false
	_handle_drag = {}
	_last_wire_tap = {}
	_clear_preview()
	_rebuild_component_views()
	_refresh_wires()
	_undo.reset(_snapshot())
	graph_changed.emit()
	selection_changed.emit()
	queue_redraw()
	return ""


# ---------------------------------------------------------------------------
# 模型操作（画布对外入口）
# ---------------------------------------------------------------------------

## 在网格坐标放置元件；成功返回新元件 id，失败返回 ""。
func add_component(component_type: String, grid_pos: Vector2i, record_undo: bool = true) -> String:
	ensure_ready()
	if not ComponentRegistry.is_known_type(component_type):
		_last_message = "未知元件类型：%s" % component_type
		return ""
	if _level_rules_enabled and not _allowed_types.has(component_type):
		_last_message = "本关不允许放置该元件：%s" % component_type
		return ""
	if not _graph.can_place_at(grid_pos):
		_reject_placement("该位置已被占用，无法放置元件")
		return ""
	var component_id: String = _alloc_component_id()
	var error: String = _graph.add_component(component_id, component_type, grid_pos)
	if error != "":
		_last_message = error
		return ""
	_rebuild_component_views()
	_refresh_wires()
	if record_undo:
		_commit_undo()
	graph_changed.emit()
	queue_redraw()
	return component_id


## 移动元件到网格坐标；成功返回 true。record_undo=false 用于拖动过程中的连续更新，
## 松手时再提交一次快照。
func move_component(component_id: String, grid_pos: Vector2i, record_undo: bool = true) -> bool:
	ensure_ready()
	if not _graph.can_place_at(grid_pos, component_id):
		_reject_placement("该位置已被占用，无法移动元件")
		return false
	var error: String = _graph.move_component(component_id, grid_pos)
	if error != "":
		_last_message = error
		return false
	var view: Variant = _views.get(component_id, null)
	if view != null and is_instance_valid(view):
		view.position = Vector2(grid_pos) * float(GRID_SIZE)
	_refresh_wires()
	if record_undo:
		_commit_undo()
		graph_changed.emit()
	queue_redraw()
	return true


## 连线；目标输入端口已有入线时替换旧线（03-design §2.3 第 6 条）。
## 返回 CircuitGraph.connect_ports 风格的 {ok, wire_id, error}。
func connect_ports(from_component: String, from_port: String, to_component: String, to_port: String) -> Dictionary:
	ensure_ready()
	var endpoint_error: String = _validate_connection(from_component, from_port, to_component, to_port)
	if endpoint_error != "":
		_last_message = endpoint_error
		return {"ok": false, "wire_id": "", "error": endpoint_error}
	for wire in _graph.get_wires():
		if wire.to_component == to_component and wire.to_port == to_port:
			if wire.from_component == from_component and wire.from_port == from_port:
				return {"ok": true, "wire_id": wire.id, "error": ""}
			_graph.remove_wire(wire.id)
	var result: Dictionary = _graph.connect_ports(from_component, from_port, to_component, to_port)
	if bool(result.get("ok", false)):
		_last_message = "已连接 %s.%s → %s.%s" % [from_component, from_port, to_component, to_port]
		_refresh_wires()
		_commit_undo()
		graph_changed.emit()
		queue_redraw()
	else:
		_last_message = String(result.get("error", "连线失败"))
	return result


func select_component(component_id: String) -> void:
	ensure_ready()
	if not _graph.has_component(component_id):
		return
	_selection.select_component(component_id)
	_apply_selection_visuals()
	selection_changed.emit()
	queue_redraw()


## 设置开关状态（记录撤销快照并发 graph_changed，供求值器重算）。
func set_component_state(component_id: String, state: bool, record_undo: bool = true) -> bool:
	ensure_ready()
	if not _graph.set_component_state(component_id, state):
		return false
	_sync_component_state_view(component_id)
	if record_undo:
		_commit_undo()
		graph_changed.emit()
	else:
		# 不记撤销时不会发 graph_changed，但下游灯/导线仍须跟着开关变化。
		_request_evaluation()
	queue_redraw()
	return true


## 点击可保存状态的元件（input_switch）切换开/关；其它元件返回 false。
func toggle_component_state(component_id: String, record_undo: bool = true) -> bool:
	ensure_ready()
	var component: Variant = _graph.get_component(component_id)
	if component == null:
		return false
	var definition: Variant = ComponentRegistry.get_def(String(component["type"]))
	if definition == null or not definition.stateful:
		return false
	return set_component_state(component_id, not bool(component.get("state", false)), record_undo)


func get_component_state(component_id: String) -> bool:
	ensure_ready()
	var component: Variant = _graph.get_component(component_id)
	if component == null:
		return false
	return bool(component.get("state", false))


func select_wire(wire_id: String) -> void:
	ensure_ready()
	if not _graph.has_wire(wire_id):
		return
	_selection.select_wire(wire_id)
	_apply_selection_visuals()
	selection_changed.emit()
	queue_redraw()


## 直接删除一条导线（双击/双触入口，T-025 / AC-002-11）：记录撤销并触发求值刷新。
## 删除后两端端口自然恢复未连接（模型里不再有该入线）。
func delete_wire(wire_id: String) -> bool:
	ensure_ready()
	if not _graph.has_wire(wire_id):
		_last_message = "导线不存在：%s" % wire_id
		return false
	_graph.remove_wire(wire_id)
	if _selection.is_wire() and _selection.get_id() == wire_id:
		_selection.clear()
	_last_wire_tap = {}
	_handle_drag = {}
	_refresh_wires()
	_commit_undo()
	graph_changed.emit()
	selection_changed.emit()
	queue_redraw()
	_last_message = "已断开导线 %s" % wire_id
	return true


## 记录一次导线点击（触屏双击判定，T-025 / AC-002-11）。
## 同一导线、距上次点击 ≤ DOUBLE_TAP_MS 且位置接近 → 视为双击并删除，返回 true。
func register_wire_tap(wire_id: String, now_ms: int, world_position: Vector2) -> bool:
	ensure_ready()
	if wire_id == "":
		_last_wire_tap = {}
		return false
	var previous_id: String = String(_last_wire_tap.get("id", ""))
	var previous_time: int = int(_last_wire_tap.get("time", -1000000))
	var previous_position: Vector2 = _last_wire_tap.get("position", Vector2.ZERO)
	var is_double: bool = (
		previous_id == wire_id
		and now_ms >= previous_time
		and now_ms - previous_time <= DOUBLE_TAP_MS
		and world_position.distance_to(previous_position) <= DOUBLE_TAP_SLOP
	)
	if is_double:
		_last_wire_tap = {}
		return delete_wire(wire_id)
	_last_wire_tap = {"id": wire_id, "time": now_ms, "position": world_position}
	return false


## 拖拽导线中点手柄：在该逻辑线段插入弯折点；此后继续拖动同一手柄则移动该弯折点。
## 返回 true 表示路径已更新。record_undo=false 用于拖动过程中的连续更新。
func drag_wire_handle(wire_id: String, segment_index: int, grid_pos: Vector2i, record_undo: bool = true) -> bool:
	ensure_ready()
	if not _begin_handle_drag(wire_id, segment_index):
		return false
	var changed: bool = _apply_handle_drag(grid_pos)
	var moved: bool = bool(_handle_drag.get("moved", false))
	_handle_drag = {}
	if not changed:
		return false
	if record_undo:
		if moved:
			# 弯折点不改变电气拓扑：只提交撤销，不求值（P3-2）。
			_commit_undo()
		return true
	# 拖动中的连续更新已由 _apply_handle_drag 刷新导线与手柄，无需再次求值。
	return true


## 删除当前选中项（元件连带其导线）；成功返回 true。
func delete_selected() -> bool:
	ensure_ready()
	if _selection.is_component():
		var component_id: String = _selection.get_id()
		if not _graph.has_component(component_id):
			_selection.clear()
			return false
		if _level_rules_enabled and _locked_components.has(component_id):
			_last_message = "固定元件不可删除：%s" % component_id
			return false
		_graph.remove_component(component_id)
		_selection.clear()
		_rebuild_component_views()
		_refresh_wires()
		_commit_undo()
		graph_changed.emit()
		selection_changed.emit()
		queue_redraw()
		_last_message = "已删除元件 %s 及其导线" % component_id
		return true
	if _selection.is_wire():
		return delete_wire(_selection.get_id())
	return false


func undo() -> bool:
	ensure_ready()
	if not _undo.can_undo():
		return false
	var snapshot: Dictionary = _undo.undo()
	if not _apply_snapshot(snapshot):
		return false
	graph_changed.emit()
	queue_redraw()
	return true


func redo() -> bool:
	ensure_ready()
	if not _undo.can_redo():
		return false
	var snapshot: Dictionary = _undo.redo()
	if not _apply_snapshot(snapshot):
		return false
	graph_changed.emit()
	queue_redraw()
	return true


# ---------------------------------------------------------------------------
# 缩放 / 平移
# ---------------------------------------------------------------------------

func set_zoom(value: float, anchor_local: Variant = null) -> void:
	ensure_ready()
	var clamped: float = clampf(value, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(clamped, _zoom):
		return
	var anchor: Vector2 = _viewport_size() * 0.5
	if anchor_local != null:
		anchor = anchor_local
	var world_before: Vector2 = _local_to_world(anchor)
	_zoom = clamped
	if anchor_local != null:
		_pan = anchor - world_before * _zoom
	_clamp_pan()
	_apply_world_transform()
	queue_redraw()


func set_pan(new_pan: Vector2) -> void:
	ensure_ready()
	_pan = new_pan
	_clamp_pan()
	_apply_world_transform()
	queue_redraw()


# ---------------------------------------------------------------------------
# 元件栏对接
# ---------------------------------------------------------------------------

## 引擎拖拽是唯一消费的放置路径（T-004 已知事项建议）；同时接上
## component_drag_started 仅作类型兜底，避免单击即放置或重复预览。
func bind_palette(palette: Node) -> void:
	ensure_ready()
	if palette == null:
		return
	if not palette.has_signal("component_drag_started"):
		return
	var callable := Callable(self, "_on_palette_drag_started")
	if not palette.is_connected("component_drag_started", callable):
		palette.connect("component_drag_started", callable)


func _on_palette_drag_started(component_type: String) -> void:
	_palette_type = component_type


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	ensure_ready()
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var payload: Dictionary = data
	if not payload.has("type"):
		return false
	return ComponentRegistry.is_known_type(String(payload["type"]))


func _drop_data(at_position: Vector2, data: Variant) -> void:
	ensure_ready()
	if typeof(data) != TYPE_DICTIONARY:
		return
	var payload: Dictionary = data
	var component_type: String = String(payload.get("type", _palette_type))
	if not ComponentRegistry.is_known_type(component_type):
		return
	var world_point: Vector2 = _local_to_world(at_position)
	var grid_pos: Vector2i = _snap_to_grid(world_point)
	var component_id: String = add_component(component_type, grid_pos)
	if component_id != "":
		select_component(component_id)
		_last_message = "已放置 %s" % component_type


# ---------------------------------------------------------------------------
# 输入
# ---------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	ensure_ready()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			# 鼠标双击导线直接删除（T-025 / AC-002-11）。
			if event.pressed and event.double_click:
				var double_click_wire: String = _find_wire_at(_local_to_world(event.position))
				if double_click_wire != "":
					delete_wire(double_click_wire)
					accept_event()
					return
			if not _panning:
				_dispatch_pointer_actions(_router.handle_mouse_button(event))
			accept_event()
			return
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		if _router.has_pointer() and _router.get_pointer_source() == "mouse":
			_dispatch_pointer_actions(_router.handle_mouse_motion(event))
			return
		_handle_mouse_motion(event)
	elif event is InputEventKey:
		_handle_key(event)


## 触摸走 _input：原始多点触摸可稳定区分单指/双指。
## 触摸模拟出的鼠标事件（device == -1）由 InputRouter 忽略，避免单指动作执行两次；
## 项目不关闭 emulate_mouse_from_touch，按钮等其它 Control 不受影响。
func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var local_position: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if not Rect2(Vector2.ZERO, size).has_point(local_position):
		return
	_dispatch_pointer_actions(_router.handle_touch_event(event, local_position))


func _dispatch_pointer_actions(actions: Array) -> void:
	for action in actions:
		apply_pointer_action(action)


## 指针动作入口：鼠标与触摸共用（headless 测试可直接调用）。
func apply_pointer_action(action: Dictionary) -> void:
	var action_type: String = String(action.get("type", ""))
	if action_type == "press":
		_on_pointer_press(action.get("position", Vector2.ZERO))
	elif action_type == "move":
		_on_pointer_move(action.get("position", Vector2.ZERO))
	elif action_type == "release":
		_on_pointer_release(
			action.get("position", Vector2.ZERO),
			String(action.get("gesture", ""))
		)
	elif action_type == "cancel":
		_cancel_pointer_action(String(action.get("reason", "")))
	elif action_type == "gesture_update":
		_apply_canvas_gesture(action)


## 滚轮缩放与中/右键平移；左键指针动作由 InputRouter 分发。
func _handle_mouse_button(event: InputEventMouseButton) -> void:
	var position: Vector2 = event.position
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				set_zoom(_zoom * 1.1, position)
				accept_event()
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				set_zoom(_zoom / 1.1, position)
				accept_event()
		MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_panning = true
				_pan_button = event.button_index
				_pan_last = position
			elif _panning and event.button_index == _pan_button:
				_panning = false
				_pan_button = MOUSE_BUTTON_NONE
			accept_event()


func _on_pointer_press(local_position: Vector2) -> void:
	if is_inside_tree():
		grab_focus()
	_pressed_wire_id = ""
	var world_point: Vector2 = _local_to_world(local_position)
	# 起手命中优先级：端口 > 元件体 > 导线中点手柄 > 导线 > 空白（03-design §5）。
	var port: Dictionary = _find_port_at(world_point, 0)
	var component_id: String = "" if not port.is_empty() else _find_component_at(world_point)
	if port.is_empty() and component_id == "":
		var handle: Dictionary = _find_handle_at(world_point)
		if not handle.is_empty():
			_pointer_mode = HANDLE_MODE
			_router.set_start_intent("wire")
			_begin_handle_drag(String(handle["wire"]), int(handle["segment"]))
			return
	var wire_id: String = "" if (not port.is_empty() or component_id != "") else _find_wire_at(world_point)
	var start_kind: String = InputRouterScript.press_priority(
		not port.is_empty(), component_id != "", wire_id != ""
	)
	# P2-2：非导线起手（端口/元件/空白）清空双击/双触窗口，
	# 避免「导线→空白→导线」在阈值内被误判为双击而删除。
	if start_kind != "wire":
		_last_wire_tap = {}
	_pointer_mode = InputRouterScript.classify_press(start_kind)
	_router.set_start_intent(start_kind)

	if _pointer_mode == InputRouterScript.MODE_LINK:
		if bool(port.get("is_output", false)):
			_connecting = true
			_connect_from = {"component": String(port["component"]), "port": String(port["port"])}
			_connect_start = port["position"]
			_update_preview(world_point)
		else:
			select_component(String(port["component"]))
		return
	if _pointer_mode == InputRouterScript.MODE_DRAG:
		select_component(component_id)
		var view: Variant = _views.get(component_id, null)
		if view != null and is_instance_valid(view):
			_drag_id = component_id
			_drag_offset = world_point - view.position
			_drag_moved = false
			_drag_origin_grid = _grid_of_world(view.position)
		return
	if _pointer_mode == InputRouterScript.MODE_WIRE:
		_pressed_wire_id = wire_id
		select_wire(wire_id)
		return

	_pointer_mode = ""
	_selection.clear()
	_apply_selection_visuals()
	selection_changed.emit()
	queue_redraw()


func _on_pointer_move(local_position: Vector2) -> void:
	if not _handle_drag.is_empty():
		if _apply_handle_drag(_grid_of_world(_local_to_world(local_position))):
			queue_redraw()
		return
	if _connecting:
		_update_preview(_local_to_world(local_position))
		return
	if _drag_id != "":
		_drag_component_to(local_position)


func _on_pointer_release(local_position: Vector2, gesture: String = "") -> void:
	if _pointer_mode == HANDLE_MODE or not _handle_drag.is_empty():
		var moved: bool = bool(_handle_drag.get("moved", false))
		var handle_wire_id: String = String(_handle_drag.get("wire", ""))
		_handle_drag = {}
		_pointer_mode = ""
		if moved:
			# 弯折点不改变电气拓扑：只提交撤销，不求值（P3-2）。
			_commit_undo()
			return
		# P1-2：手柄按下未拖动也参与双击/双触判定，
		# 使逻辑线段中点（手柄所在处）同样能双触删除导线。
		if handle_wire_id != "":
			register_wire_tap(handle_wire_id, Time.get_ticks_msec(), _local_to_world(local_position))
		return
	if _connecting:
		var world_point: Vector2 = _local_to_world(local_position)
		var target: Dictionary = _find_port_at(world_point, 2)
		if target.is_empty():
			_last_message = "已取消连线"
		else:
			var result: Dictionary = connect_ports(
				String(_connect_from["component"]),
				String(_connect_from["port"]),
				String(target["component"]),
				String(target["port"])
			)
			if not bool(result.get("ok", false)):
				_last_message = String(result.get("error", "连线失败"))
		_connecting = false
		_connect_from = {}
		_clear_preview()
		_pointer_mode = ""
		return
	if _drag_id != "":
		if _drag_moved:
			_commit_undo()
			graph_changed.emit()
		elif gesture == InputRouterScript.MODE_TAP or gesture == "":
			# 单击（未拖动）开关时切换开/关；其它元件仅选中。
			toggle_component_state(_drag_id)
		_drag_id = ""
		_drag_moved = false
	elif _pointer_mode == InputRouterScript.MODE_WIRE:
		# 触屏双击判定（T-025 / AC-002-11）：同一导线 350ms 内再次点击即删除。
		register_wire_tap(
			_pressed_wire_id,
			Time.get_ticks_msec(),
			_local_to_world(local_position)
		)
	_pressed_wire_id = ""
	_pointer_mode = ""


## 双指手势开始：取消单指连线预览/拖动，拖动中的元件回到起手格（不记撤销）。
func _cancel_pointer_action(_reason: String) -> void:
	var canceled: bool = false
	if not _handle_drag.is_empty():
		if bool(_handle_drag.get("moved", false)):
			var original: Array = _handle_drag.get("original", [])
			_graph.set_wire_waypoints(String(_handle_drag["wire"]), original)
			_refresh_wires()
		_handle_drag = {}
		_pointer_mode = ""
		canceled = true
		_pressed_wire_id = ""
	if _connecting:
		_connecting = false
		_connect_from = {}
		_clear_preview()
		canceled = true
	if _drag_id != "":
		var view: Variant = _views.get(_drag_id, null)
		if view != null and is_instance_valid(view) and _drag_moved:
			_graph.move_component(_drag_id, _drag_origin_grid)
			view.position = Vector2(_drag_origin_grid) * float(GRID_SIZE)
			_refresh_wires()
		_drag_id = ""
		_drag_moved = false
		canceled = true
	_pointer_mode = ""
	if canceled:
		_last_message = "双指手势：已取消当前操作"
		queue_redraw()


## 双指：中心平移 + 距离比缩放，缩放以双指中心为锚点。
func _apply_canvas_gesture(action: Dictionary) -> void:
	var center: Vector2 = action.get("center", _viewport_size() * 0.5)
	var factor: float = float(action.get("zoom_factor", 1.0))
	if is_finite(factor) and factor > 0.0 and not is_equal_approx(_zoom * factor, _zoom):
		set_zoom(_zoom * factor, center)
	var pan_delta: Vector2 = action.get("pan", Vector2.ZERO)
	if pan_delta != Vector2.ZERO:
		_pan += pan_delta
		_clamp_pan()
		_apply_world_transform()
		queue_redraw()


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if not _panning:
		return
	var position: Vector2 = event.position
	_pan += position - _pan_last
	_pan_last = position
	_clamp_pan()
	_apply_world_transform()
	queue_redraw()


func _grid_of_world(world_position: Vector2) -> Vector2i:
	return Vector2i(
		int(round(world_position.x / float(GRID_SIZE))),
		int(round(world_position.y / float(GRID_SIZE)))
	)


func _drag_component_to(local_position: Vector2) -> void:
	var view: Variant = _views.get(_drag_id, null)
	if view == null or not is_instance_valid(view):
		return
	var world_point: Vector2 = _local_to_world(local_position) - _drag_offset
	var grid_pos: Vector2i = _snap_to_grid(world_point)
	var current: Vector2i = Vector2i(int(round(view.position.x / float(GRID_SIZE))), int(round(view.position.y / float(GRID_SIZE))))
	if current == grid_pos:
		return
	if not _graph.can_place_at(grid_pos, _drag_id):
		_reject_placement("该位置已被占用，无法移动元件")
		return
	if _graph.move_component(_drag_id, grid_pos) != "":
		return
	view.position = Vector2(grid_pos) * float(GRID_SIZE)
	_refresh_wires()
	_drag_moved = true
	queue_redraw()


func _handle_key(event: InputEventKey) -> void:
	if not event.pressed:
		return
	var key: int = event.keycode
	if key == KEY_DELETE or key == KEY_BACKSPACE:
		if delete_selected():
			accept_event()
		return
	if event.ctrl_pressed and key == KEY_Z:
		if event.shift_pressed:
			redo()
		else:
			undo()
		accept_event()
		return
	if event.ctrl_pressed and key == KEY_Y:
		redo()
		accept_event()


# ---------------------------------------------------------------------------
# 视图同步
# ---------------------------------------------------------------------------

func _rebuild_component_views() -> void:
	for view in _views.values():
		if is_instance_valid(view):
			view.free()
	_views.clear()
	for component in _graph.get_components():
		var view = ComponentViewScene.instantiate()
		if view == null:
			continue
		var component_type: String = String(component["type"])
		if not view.setup(component_type):
			view.free()
			continue
		var grid_pos: Vector2i = component["pos"]
		view.position = Vector2(grid_pos) * float(GRID_SIZE)
		_component_layer.add_child(view)
		_views[String(component["id"])] = view
		var definition: Variant = ComponentRegistry.get_def(component_type)
		if definition != null and definition.stateful:
			view.set_level(bool(component.get("state", false)))
	_apply_selection_visuals()


## 把模型里的开关状态同步到视图电平（求值结果仍由 T-003 驱动）。
func _sync_component_state_view(component_id: String) -> void:
	var view: Variant = _views.get(component_id, null)
	var component: Variant = _graph.get_component(component_id)
	if view == null or not is_instance_valid(view) or component == null:
		return
	var definition: Variant = ComponentRegistry.get_def(String(component["type"]))
	if definition != null and definition.stateful:
		view.set_level(bool(component.get("state", false)))


# ---------------------------------------------------------------------------
# 求值 → 视图绑定（T-019 / R-001、R-002 / AC-001-1、AC-001-4、AC-002-10）
# ---------------------------------------------------------------------------

## 图变更后标脏并求值一次；空闲帧不重算（03-design §2.3 第 2、5 条）。
func _on_graph_changed() -> void:
	_request_evaluation()


func _request_evaluation() -> void:
	if _evaluator == null:
		return
	_evaluator.mark_dirty()
	_evaluate_dirty()


## 脏时全量求值，干净时命中缓存。元件电平经 signal_evaluated 逐元件回写；
## 求值后统一刷新振荡标记与导线高/低电平。
func _evaluate_dirty() -> Dictionary:
	if _evaluator == null:
		return {}
	var results: Dictionary = _evaluator.evaluate_dirty()
	_apply_oscillation_views()
	_refresh_wires()
	return results


func _on_signal_evaluated(component_id: String, outputs: Dictionary) -> void:
	var view: Variant = _views.get(component_id, null)
	if view == null or not is_instance_valid(view):
		return
	view.set_level(_output_level(outputs))


## 反馈环元件标红（沿用 ComponentView 的错误/振荡边框，不卡死、不闪烁抖动）。
func _apply_oscillation_views() -> void:
	for component_id in _views:
		var view: Variant = _views[component_id]
		if is_instance_valid(view):
			view.set_oscillating(_evaluator.is_oscillating(String(component_id)))


## 结果字典的「代表电平」：门/开关取输出端口 out，输出灯取状态端口 in。
static func _output_level(outputs: Dictionary) -> bool:
	if outputs.has("out"):
		return bool(outputs["out"])
	if outputs.has("in"):
		return bool(outputs["in"])
	return false


func _refresh_wires() -> void:
	var entries: Array = []
	for wire in _graph.get_wires():
		var high: bool = false
		if _evaluator != null:
			high = bool(_evaluator.get_value(wire.from_component, wire.from_port))
		entries.append({
			"id": wire.id,
			"points": _route_wire_points(wire),
			"high": high,
		})
	if _wire_view != null and is_instance_valid(_wire_view):
		_wire_view.set_wires(entries)
		_wire_view.set_selected_wire(_selection.get_id() if _selection.is_wire() else "")
		_refresh_handles()


## 选中状态变化与导线刷新共用的手柄同步点（P1-1）：选中导线时按逻辑线段写入中点手柄，
## 其它情况清空，避免「选中后视图无手柄」或「取消选中残留旧手柄」。
func _refresh_handles() -> void:
	if _wire_view == null or not is_instance_valid(_wire_view):
		return
	var handles: PackedVector2Array = PackedVector2Array()
	if _selection.is_wire():
		for point in get_wire_handle_points(_selection.get_id()):
			handles.append(point)
	_wire_view.set_handles(handles)


## 导线折线（含 waypoints 正交重排，未含跨桥）。
func _route_wire_points(wire) -> PackedVector2Array:
	return WireViewScript.route_through(
		get_port_world_position(wire.from_component, wire.from_port),
		_waypoints_to_world(wire.waypoints),
		get_port_world_position(wire.to_component, wire.to_port)
	)


## 网格弯折点 → 世界坐标（与元件/端口同一画布世界坐标系）。
func _waypoints_to_world(waypoints: Array) -> Array:
	var result: Array = []
	for waypoint in waypoints:
		result.append(Vector2(waypoint) * float(GRID_SIZE))
	return result


func _apply_selection_visuals() -> void:
	for component_id in _views:
		var view: Variant = _views[component_id]
		if is_instance_valid(view):
			view.set_selected(_selection.is_component() and _selection.get_id() == String(component_id))
	if _wire_view != null and is_instance_valid(_wire_view):
		_wire_view.set_selected_wire(_selection.get_id() if _selection.is_wire() else "")
		_refresh_handles()
	queue_redraw()


func _apply_snapshot(snapshot: Dictionary) -> bool:
	if snapshot.is_empty():
		return false
	var error: String = _graph.from_dict(snapshot)
	if error != "":
		push_error("画布还原图快照失败：%s" % error)
		return false
	_selection.clear()
	_connecting = false
	_connect_from = {}
	_drag_id = ""
	_handle_drag = {}
	_last_wire_tap = {}
	_clear_preview()
	_rebuild_component_views()
	_refresh_wires()
	selection_changed.emit()
	queue_redraw()
	return true


func _snapshot() -> Dictionary:
	return _graph.to_dict()


func _commit_undo() -> void:
	_undo.commit(_snapshot())


## 统一处理放置/移动被拒绝：记录消息并通知宿主显示提示；重复消息不重复刷屏。
func _reject_placement(message: String) -> void:
	if _last_message == message:
		return
	_last_message = message
	placement_rejected.emit(message)


# ---------------------------------------------------------------------------
# 命中测试与坐标
# ---------------------------------------------------------------------------

func _alloc_component_id() -> String:
	_component_seq += 1
	while _graph.has_component("c%d" % _component_seq):
		_component_seq += 1
	return "c%d" % _component_seq


func _snap_to_grid(world_point: Vector2) -> Vector2i:
	return Vector2i(
		int(round(world_point.x / float(GRID_SIZE))),
		int(round(world_point.y / float(GRID_SIZE)))
	)


## direction_filter：0=任意，1=仅输出，2=仅输入。
func _find_port_at(world_point: Vector2, direction_filter: int) -> Dictionary:
	var best: Dictionary = {}
	var best_distance: float = INF
	var half: float = get_port_hotzone_world_size() * 0.5
	for component_id in _views:
		var view: Variant = _views[component_id]
		if not is_instance_valid(view):
			continue
		var definition: Variant = ComponentRegistry.get_def(view.component_type)
		if definition == null:
			continue
		var positions: Dictionary = view.get_port_positions()
		for port_name in positions:
			var is_output: bool = definition.output_ports.has(port_name)
			if direction_filter == 1 and not is_output:
				continue
			if direction_filter == 2 and is_output:
				continue
			var center: Vector2 = view.position + positions[port_name]
			if absf(world_point.x - center.x) > half or absf(world_point.y - center.y) > half:
				continue
			var distance: float = world_point.distance_squared_to(center)
			if distance < best_distance:
				best_distance = distance
				best = {
					"component": String(component_id),
					"port": String(port_name),
					"is_output": is_output,
					"position": center,
				}
	return best


func _find_component_at(world_point: Vector2) -> String:
	for component_id in _views:
		var view: Variant = _views[component_id]
		if not is_instance_valid(view):
			continue
		var rect: Rect2 = Rect2(view.position, Vector2(PixelStyle.COMPONENT_SIZE, PixelStyle.COMPONENT_SIZE))
		if rect.has_point(world_point):
			return String(component_id)
	return ""


func _find_wire_at(world_point: Vector2) -> String:
	var wires: Array = _graph.get_wires()
	for index in range(wires.size() - 1, -1, -1):
		var wire = wires[index]
		var points: PackedVector2Array = _route_wire_points(wire)
		for segment in range(1, points.size()):
			if WireViewScript.distance_to_segment(world_point, points[segment - 1], points[segment]) <= WIRE_HIT_RADIUS:
				return wire.id
	return ""


## 选中导线的中点手柄命中：返回 {wire, segment} 或空字典。
func _find_handle_at(world_point: Vector2) -> Dictionary:
	if not _selection.is_wire():
		return {}
	var wire_id: String = _selection.get_id()
	var handles: Array = get_wire_handle_points(wire_id)
	for index in range(handles.size()):
		if world_point.distance_to(Vector2(handles[index])) <= HANDLE_HIT_RADIUS:
			return {"wire": wire_id, "segment": index}
	return {}


## 记录手柄拖动起点：判断该线段是「移动已有弯折点」还是「插入新弯折点」。
func _begin_handle_drag(wire_id: String, segment_index: int) -> bool:
	ensure_ready()
	var wire: Variant = _graph.get_wire(wire_id)
	if wire == null:
		return false
	var segments: Array = WireViewScript.route_segments(
		get_port_world_position(wire.from_component, wire.from_port),
		_waypoints_to_world(wire.waypoints),
		get_port_world_position(wire.to_component, wire.to_port)
	)
	if segment_index < 0 or segment_index >= segments.size():
		return false
	var gap: int = int(segments[segment_index]["gap"])
	# gap g 的起点锚点是第 g-1 个弯折点（g>=1）：拖动该线段视为移动该弯折点；
	# 否则在该区间插入新弯折点（列表下标 = g）。
	var mode: String = "move" if gap >= 1 else "insert"
	var waypoint_index: int = gap - 1 if gap >= 1 else gap
	var original: Array = []
	for waypoint in wire.waypoints:
		original.append(waypoint)
	_handle_drag = {
		"wire": wire_id,
		"mode": mode,
		"index": waypoint_index,
		"moved": false,
		"original": original,
	}
	return true


## 应用手柄拖动到网格位置；返回路径是否变化。首次插入后转为移动同一弯折点。
func _apply_handle_drag(grid_pos: Vector2i) -> bool:
	if _handle_drag.is_empty():
		return false
	var wire_id: String = String(_handle_drag.get("wire", ""))
	var wire: Variant = _graph.get_wire(wire_id)
	if wire == null:
		_handle_drag = {}
		return false
	var waypoints: Array = []
	for waypoint in wire.waypoints:
		waypoints.append(waypoint)
	var index: int = int(_handle_drag.get("index", 0))
	if String(_handle_drag.get("mode", "")) == "insert":
		index = clampi(index, 0, waypoints.size())
		waypoints.insert(index, grid_pos)
		_handle_drag["mode"] = "move"
		_handle_drag["index"] = index
	else:
		if index < 0 or index >= waypoints.size():
			return false
		if waypoints[index] == grid_pos:
			return false
		waypoints[index] = grid_pos
	var error: String = _graph.set_wire_waypoints(wire_id, waypoints)
	if error != "":
		_last_message = error
		return false
	_handle_drag["moved"] = true
	_refresh_wires()
	queue_redraw()
	return true


func _validate_connection(from_component: String, from_port: String, to_component: String, to_port: String) -> String:
	var from_data: Variant = _graph.get_component(from_component)
	if from_data == null:
		return "元件不存在：%s" % from_component
	var to_data: Variant = _graph.get_component(to_component)
	if to_data == null:
		return "元件不存在：%s" % to_component
	var from_def: Variant = ComponentRegistry.get_def(String(from_data["type"]))
	var to_def: Variant = ComponentRegistry.get_def(String(to_data["type"]))
	var from_endpoint: Variant = from_def.find_port(from_port)
	if from_endpoint == null or not from_endpoint.is_output():
		return "端口方向错误：%s.%s 不是输出端口" % [from_component, from_port]
	var to_endpoint: Variant = to_def.find_port(to_port)
	if to_endpoint == null or not to_endpoint.is_input():
		return "端口方向错误：%s.%s 不是输入端口" % [to_component, to_port]
	return ""


# ---------------------------------------------------------------------------
# 世界变换 / 网格
# ---------------------------------------------------------------------------

func _local_to_world(local_point: Vector2) -> Vector2:
	var zoom: float = _zoom if _zoom > 0.0 else 1.0
	return (local_point - _pan) / zoom


func _world_to_local(world_point: Vector2) -> Vector2:
	return world_point * _zoom + _pan


func _apply_world_transform() -> void:
	if _world != null and is_instance_valid(_world):
		_world.position = _pan
		_world.scale = Vector2(_zoom, _zoom)
	queue_redraw()


func _viewport_size() -> Vector2:
	if size.x > 0.0 and size.y > 0.0:
		return size
	return DEFAULT_VIEW_SIZE


func _get_content_world_rect() -> Rect2:
	var rect: Rect2 = Rect2()
	var first: bool = true
	for view in _views.values():
		if not is_instance_valid(view):
			continue
		var view_rect: Rect2 = Rect2(view.position, Vector2(PixelStyle.COMPONENT_SIZE, PixelStyle.COMPONENT_SIZE))
		if first:
			rect = view_rect
			first = false
		else:
			rect = rect.merge(view_rect)
	return rect


## 限制平移，保证内容不会完全移出视口（AC-002-4「内容不出界到无法找回」）。
func _clamp_pan() -> void:
	if _views.is_empty():
		return
	var content: Rect2 = _get_content_world_rect()
	var view_size: Vector2 = _viewport_size()
	var scaled_position: Vector2 = content.position * _zoom
	var scaled_end: Vector2 = content.end * _zoom
	_pan.x = clampf(_pan.x, -scaled_end.x, view_size.x - scaled_position.x)
	_pan.y = clampf(_pan.y, -scaled_end.y, view_size.y - scaled_position.y)


func _on_resized() -> void:
	_clamp_pan()
	_apply_world_transform()
	queue_redraw()


func _draw() -> void:
	var view_size: Vector2 = size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		view_size = DEFAULT_VIEW_SIZE
	draw_rect(Rect2(Vector2.ZERO, view_size), PixelStyle.CANVAS_BG, true)
	_draw_grid(view_size)


func _draw_grid(view_size: Vector2) -> void:
	var spacing: float = float(GRID_SIZE) * _zoom
	if spacing < 8.0:
		return
	var start_x: float = fmod(_pan.x, spacing)
	if start_x > 0.0:
		start_x -= spacing
	var start_y: float = fmod(_pan.y, spacing)
	if start_y > 0.0:
		start_y -= spacing
	var dot: float = 2.0 if _zoom >= 1.0 else 1.0
	var x: float = start_x
	while x <= view_size.x:
		var y: float = start_y
		while y <= view_size.y:
			draw_rect(Rect2(Vector2(round(x), round(y)), Vector2(dot, dot)), PixelStyle.GRID, true)
			y += spacing
		x += spacing


func _update_preview(world_point: Vector2) -> void:
	if _preview == null or not is_instance_valid(_preview):
		return
	_preview.set_points(WireViewScript.route_between(_connect_start, world_point))


func _clear_preview() -> void:
	if _preview != null and is_instance_valid(_preview):
		_preview.clear_points()


## 连线拖拽预览层（最上层）。只做视觉，不参与命中与模型。
class PreviewLayer extends Node2D:
	var points: PackedVector2Array = PackedVector2Array()
	var line_color: Color = Color("#111315")

	func set_points(value: PackedVector2Array) -> void:
		points = value
		queue_redraw()

	func clear_points() -> void:
		points = PackedVector2Array()
		queue_redraw()

	func _draw() -> void:
		if points.size() < 2:
			return
		for index in range(1, points.size()):
			draw_dashed_line(points[index - 1], points[index], line_color, 3.0, 6.0)
		draw_circle(points[0], 3.0, line_color)
