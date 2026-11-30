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
const ComponentInspectorScene = preload("res://scenes/editor/component_inspector.tscn")
const InputRouterScript = preload("res://scripts/editor/input_router.gd")
const SaveManagerScript = preload("res://scripts/persistence/save_manager.gd")

const GRID_SIZE: int = PixelStyle.GRID_SIZE
const ZOOM_MIN: float = 0.5
const ZOOM_MAX: float = 2.0
const CANVAS_PADDING: float = 200.0
const DEFAULT_VIEW_SIZE: Vector2 = Vector2(960.0, 540.0)
const WIRE_HIT_RADIUS: float = 8.0
const HANDLE_HIT_RADIUS: float = 12.0
## 共线合并吸附容差（T-030 / AC-002-16）：拖动弯折点距相邻锚点所在行/列 ≤4px 时
## 先吸附到该行/列（拖动中实时预览直线），释放后删除冗余弯折点。
const MERGE_SNAP: float = 4.0
## 判定两点重合/锚点对齐的浮点容差（端口坐标为整数，正常应精确相等）。
const MERGE_EPS: float = 0.001
const DOUBLE_TAP_MS: int = 350
const DOUBLE_TAP_SLOP: float = 24.0
const HANDLE_MODE: String = "wire_handle"
## 无限平移安全边界（T-034 / AC-002-17 / D-024）：不再按内容包围盒钳制，
## 仅保留极大范围防止极端值导致浮点精度问题；正常扩展不受此限制。
const PAN_LIMIT: float = 1000000.0
## 「适应内容」时内容四周留白（T-034 / AC-002-17）。
const FIT_PADDING: float = 32.0
## 「适应内容」按钮尺寸与距画布边缘的留白（T-034）；用于布局与触摸命中同一来源。
const FIT_BUTTON_SIZE: float = 44.0
const FIT_BUTTON_MARGIN: float = 12.0
## 元件详情栏（T-035 / AC-002-18 / D-025）：右侧覆盖画布，宽度约 200px；
## 顶部让开 Fit 按钮（12+44），底部留 12px。位置与触摸过滤共用 get_inspector_rect()。
const INSPECTOR_WIDTH: float = 200.0
const INSPECTOR_MARGIN: float = 12.0
## 详情栏从画布顶部开始；打开时 Fit 按钮向左让位（见 _layout_fit_button），
## 因此详情栏可用满高、且不遮挡 Fit。底部留 8px。
const INSPECTOR_TOP: float = 12.0
const INSPECTOR_BOTTOM_MARGIN: float = 8.0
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
## 「适应内容」图标按钮（T-034 / AC-002-17）：画布内右上角，触屏可点。
var _fit_button: Button = null
## 元件详情栏（T-035 / AC-002-18）：画布内右侧覆盖层，选中元件时显示。
var _inspector: Variant = null
## 宿主 UI（齿轮菜单/设置弹层）在画布局部坐标中的触摸屏蔽矩形（T-035 返工 P2-1）。
## 首次按下落在这些矩形内时画布不处理，避免触摸穿透到下方元件/开关。
var _touch_block_rects: Array[Rect2] = []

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

## 导线编辑（T-025 / T-028）：双击/双触删除、三类手柄拖拽弯折。
var _pressed_wire_id: String = ""
var _last_wire_tap: Dictionary = {}
## 弯折点手柄独立双击窗口（T-028）：{id, index, time, position}。
## 与导线双击窗口分开，避免双击弯折点误删整条导线。
var _last_waypoint_tap: Dictionary = {}
var _handle_drag: Dictionary = {}

var _palette_type: String = ""
var _last_message: String = ""

## 指针输入（T-006）：鼠标与触摸统一经 InputRouter；_pointer_mode 记录起手意图。
var _router = InputRouterScript.new()
var _pointer_mode: String = ""
var _autosave_dir: String = AUTOSAVE_DIR
## 自动存档固定 id（T-022）：自由创造等「同一玩法多种种子/清空图」的宿主用它统一
## 存档文件名，避免 graph.id 随种子/清空变化导致恢复找不到；空串表示沿用 graph.id。
var _autosave_id: String = ""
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
	_create_fit_button()
	_create_inspector()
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


## 「适应内容」按钮（T-034 / AC-002-17）；供测试与宿主场景断言/摆放。
func get_fit_button() -> Button:
	ensure_ready()
	return _fit_button


## 「适应内容」按钮当前是否可见（控件随 Canvas 场景生效，关卡/编辑器共用）。
func is_fit_button_visible() -> bool:
	return _fit_button != null and is_instance_valid(_fit_button) and _fit_button.visible


## 宿主 UI（齿轮菜单）打开时临时隐藏 Fit，避免组合态遮挡（T-035 返工 2）。
func set_fit_button_visible(shown: bool) -> void:
	if _fit_button == null or not is_instance_valid(_fit_button):
		return
	_fit_button.visible = shown
	if shown:
		_layout_fit_button()
	queue_redraw()


## 「适应内容」按钮在画布局部坐标中的矩形（T-034）：触摸命中与按钮锚点布局共用同一
## 计算，避免依赖尚未完成的 Control 布局导致命中区域漂移。
func get_fit_button_rect() -> Rect2:
	var view_size: Vector2 = _viewport_size()
	var shift: float = INSPECTOR_WIDTH + INSPECTOR_MARGIN if is_inspector_visible() else 0.0
	var left: float = view_size.x - FIT_BUTTON_MARGIN - FIT_BUTTON_SIZE - shift
	return Rect2(
		Vector2(left, FIT_BUTTON_MARGIN),
		Vector2(FIT_BUTTON_SIZE, FIT_BUTTON_SIZE)
	)


## 元件详情栏（T-035 / AC-002-18）；供测试与宿主查询。
func get_inspector() -> Variant:
	ensure_ready()
	return _inspector


func is_inspector_visible() -> bool:
	return _inspector != null and is_instance_valid(_inspector) and _inspector.visible


## 详情栏在画布局部坐标中的矩形（T-035）：布局与触摸命中共用同一计算。
func get_inspector_rect() -> Rect2:
	var view_size: Vector2 = _viewport_size()
	var left: float = view_size.x - INSPECTOR_MARGIN - INSPECTOR_WIDTH
	var top: float = INSPECTOR_TOP
	var bottom: float = maxf(top, view_size.y - INSPECTOR_BOTTOM_MARGIN)
	return Rect2(Vector2(left, top), Vector2(INSPECTOR_WIDTH, bottom - top))


## 由宿主场景设置画布上的触摸屏蔽矩形（画布局部坐标，T-035 返工 P2-1）。
## 典型来源：齿轮菜单、关卡内设置弹层；空数组表示不屏蔽。
func set_touch_block_rects(rects: Array) -> void:
	_touch_block_rects.clear()
	for raw_rect in rects:
		if typeof(raw_rect) != TYPE_RECT2:
			continue
		var rect: Rect2 = raw_rect
		if rect.size.x > 0.0 and rect.size.y > 0.0:
			_touch_block_rects.append(rect)


func get_touch_block_rects() -> Array:
	return _touch_block_rects.duplicate()


## 画布局部坐标是否落在宿主 UI 屏蔽矩形内。
func is_touch_blocked(local_position: Vector2) -> bool:
	for rect in _touch_block_rects:
		if rect.has_point(local_position):
			return true
	return false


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


## 折叠共线弯折点（T-030 / AC-002-16）：删除「prev/cur/next 三点共线且 cur 位于中间」
## 的冗余弯折点（距相邻锚点行/列 ≤ MERGE_SNAP 视为共线吸附），并去除零长/重复点、
## 以及与两端口重合的点；连续多个共线点会在同一次调用内迭代折叠。
## 若折叠后导线可回到两端口默认路由，则清空 waypoints。
## 只改几何，不改变电气拓扑、不求值；不记录撤销（调用方在拖动/删除结束时统一 commit）。
## 返回 true 表示 waypoints 有变化。拖动中不要调用（会删掉正在拖的点、手柄消失）。
func simplify_wire_waypoints(wire_id: String) -> bool:
	ensure_ready()
	var wire: Variant = _graph.get_wire(wire_id)
	if wire == null:
		return false
	var original: Array = []
	for waypoint in wire.waypoints:
		original.append(Vector2i(waypoint))
	if original.is_empty():
		return false
	var from_point: Vector2 = get_port_world_position(wire.from_component, wire.from_port)
	var to_point: Vector2 = get_port_world_position(wire.to_component, wire.to_port)
	# 锚点链：[输出端口, 各弯折点..., 输入端口]，端口固定为端点、不参与删除。
	var anchors: Array = [from_point]
	for waypoint in original:
		anchors.append(Vector2(waypoint))
	anchors.append(to_point)
	# 迭代折叠：每次删除一个冗余点后重新检查，保证连续共线点一次折叠完。
	var collapsed: bool = true
	while collapsed:
		collapsed = false
		var index: int = 1
		while index < anchors.size() - 1:
			if _is_redundant_anchor(Vector2(anchors[index - 1]), Vector2(anchors[index]), Vector2(anchors[index + 1])):
				anchors.remove_at(index)
				collapsed = true
			else:
				index += 1
	var simplified: Array = []
	for index in range(1, anchors.size() - 1):
		var anchor: Vector2 = anchors[index]
		simplified.append(Vector2i(int(round(anchor.x)), int(round(anchor.y))))
	if not simplified.is_empty():
		var simplified_world: Array = []
		for waypoint in simplified:
			simplified_world.append(Vector2(waypoint))
		# 折叠后仍保留的点恰好复现默认路由时，按 AC-002-16 清空回默认。
		if _route_equals_default(from_point, to_point, simplified_world):
			simplified = []
	if _same_waypoint_list(original, simplified):
		return false
	var error: String = _graph.set_wire_waypoints(wire_id, simplified)
	if error != "":
		_last_message = error
		return false
	_refresh_wires()
	queue_redraw()
	return true


## 判定中间锚点 cur 是否为冗余弯折点（T-030 / AC-002-16）。
## 共线：prev/next 同一行（或同一列），cur 距该行/列 ≤ MERGE_SNAP 且落在两者之间。
## 零长/重复点（cur 与 prev 或 next 重合）一律视为冗余。
func _is_redundant_anchor(prev: Vector2, cur: Vector2, next: Vector2) -> bool:
	if _points_close(cur, prev) or _points_close(cur, next):
		return true
	if absf(prev.y - next.y) <= MERGE_EPS and absf(cur.y - prev.y) <= MERGE_SNAP:
		if cur.x >= minf(prev.x, next.x) - MERGE_EPS and cur.x <= maxf(prev.x, next.x) + MERGE_EPS:
			return true
	if absf(prev.x - next.x) <= MERGE_EPS and absf(cur.x - prev.x) <= MERGE_SNAP:
		if cur.y >= minf(prev.y, next.y) - MERGE_EPS and cur.y <= maxf(prev.y, next.y) + MERGE_EPS:
			return true
	return false


func _points_close(a: Vector2, b: Vector2) -> bool:
	return absf(a.x - b.x) <= MERGE_EPS and absf(a.y - b.y) <= MERGE_EPS


## 折叠后的弯折点路由是否与两端口默认路由（无 waypoints）完全一致（T-030 / AC-002-16）。
func _route_equals_default(from_point: Vector2, to_point: Vector2, waypoint_worlds: Array) -> bool:
	var default_points: PackedVector2Array = WireViewScript.route_through(from_point, [], to_point)
	var routed_points: PackedVector2Array = WireViewScript.route_through(from_point, waypoint_worlds, to_point)
	if default_points.size() != routed_points.size():
		return false
	for index in range(default_points.size()):
		if default_points[index].distance_to(routed_points[index]) > 0.5:
			return false
	return true


func _same_waypoint_list(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for index in range(a.size()):
		if Vector2i(a[index]) != Vector2i(b[index]):
			return false
	return true


## 选中导线各逻辑线段中点手柄（世界坐标，未含跨桥）。
## 保留 T-025 语义：只返回中点，供 `get_wire_handle_view_points()` 与旧测试使用。
## 跨桥是渲染行为，compute_hops 在此之后才加，因此带跨桥时每条逻辑线段仍只有一个手柄。
func get_wire_handle_points(wire_id: String) -> Array:
	ensure_ready()
	var handles: Array = []
	for entry in get_wire_handle_entries(wire_id):
		if String(entry["kind"]) == "midpoint":
			handles.append(Vector2(entry["position"]))
	return handles


## 选中导线的三类手柄（T-028 / AC-002-15）：每项 {kind, position, index}。
## - endpoint：两端端口位置，index 0=输出端、1=输入端；只标示、不参与拖动。
## - waypoint：已有弯折点（整数像素坐标转世界坐标），index 为 waypoints 下标。
## - midpoint：每条逻辑线段中点，index 为 route_segments 下标（插入时据此取 gap）。
## 顺序：两端点 → 各弯折点 → 各中点。
func get_wire_handle_entries(wire_id: String) -> Array:
	ensure_ready()
	var entries: Array = []
	var wire: Variant = _graph.get_wire(wire_id)
	if wire == null:
		return entries
	var from_point: Vector2 = get_port_world_position(wire.from_component, wire.from_port)
	var to_point: Vector2 = get_port_world_position(wire.to_component, wire.to_port)
	var waypoint_points: Array = _waypoints_to_world(wire.waypoints)
	entries.append({"kind": "endpoint", "position": from_point, "index": 0})
	entries.append({"kind": "endpoint", "position": to_point, "index": 1})
	for index in range(waypoint_points.size()):
		entries.append({"kind": "waypoint", "position": Vector2(waypoint_points[index]), "index": index})
	var segments: Array = WireViewScript.route_segments(from_point, waypoint_points, to_point)
	for index in range(segments.size()):
		var midpoint: Vector2 = (Vector2(segments[index]["from"]) + Vector2(segments[index]["to"])) * 0.5
		entries.append({"kind": "midpoint", "position": midpoint, "index": index})
	return entries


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
	var save_result: Dictionary = _save_autosave()
	if bool(save_result.get("ok", false)):
		result["save_id"] = String(save_result.get("save_id", ""))
	else:
		result["canvas"] = String(save_result.get("error", "自动存档失败"))
		result["ok"] = false
	_last_pause_save = result.duplicate(true)
	return result


## 按固定 id（若设置）保存；临时借用 graph.id 让 SaveManager 决定文件名，保存后原样还原。
func _save_autosave() -> Dictionary:
	var original_id: String = String(_graph.id)
	var store_id: String = _effective_autosave_id()
	if store_id != original_id:
		_graph.id = store_id
	var save_result: Dictionary = _autosave_manager().save(_graph)
	if store_id != original_id:
		_graph.id = original_id
	return save_result


## 从切后台自动存档恢复画布；成功返回 true。由玩法场景在启动时调用。
func restore_autosave() -> bool:
	ensure_ready()
	var save_id: String = _effective_autosave_id()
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


## 固定自动存档 id（T-022）：空串表示沿用 graph.id。自由创造传固定值以稳定文件名。
func set_autosave_id(save_id: String) -> void:
	_autosave_id = save_id


func get_autosave_id() -> String:
	return _autosave_id


func _effective_autosave_id() -> String:
	if _autosave_id != "":
		return _autosave_id
	var graph_id: String = String(_graph.id)
	return graph_id if graph_id != "" else AUTOSAVE_ID


func get_last_pause_save() -> Dictionary:
	return _last_pause_save.duplicate(true)


## 当前已登记的触摸索引数量（诊断与测试用）。
func get_active_touch_count() -> int:
	return _router.get_active_touch_count()


## 指定触摸索引是否仍被 InputRouter 跟踪（诊断与测试用，T-034 触摸过滤回归）。
func is_touch_tracked(index: int) -> bool:
	return _router.is_touch_tracked(index)


## 复位所有临时指针/拖拽状态但不改已提交的图（T-022 / AC-005-5）。
## 未提交的拖动回退到起手格、连线预览清除、触摸索引清空；不记撤销、不求值、无提示。
## 切后台时调用，避免系统回收后残留触摸索引把下一次触摸误判为双指。
func reset_input_state() -> void:
	if not _handle_drag.is_empty() and bool(_handle_drag.get("moved", false)):
		var original: Array = _handle_drag.get("original", [])
		_graph.set_wire_waypoints(String(_handle_drag["wire"]), original)
		_refresh_wires()
	_handle_drag = {}
	if _connecting:
		_connecting = false
		_connect_from = {}
		_clear_preview()
	if _drag_id != "":
		var view: Variant = _views.get(_drag_id, null)
		if view != null and is_instance_valid(view) and _drag_moved:
			_graph.move_component(_drag_id, _drag_origin_grid)
			view.position = Vector2(_drag_origin_grid) * float(GRID_SIZE)
			_refresh_wires()
		_drag_id = ""
		_drag_moved = false
	_pointer_mode = ""
	_pressed_wire_id = ""
	_last_wire_tap = {}
	_last_waypoint_tap = {}
	_router.reset()
	queue_redraw()


## 应用切后台的统一入口：先复位输入状态（未提交拖动回退），再自动存档。
## `save_progress=false` 仅供测试隔离进度文件（与 save_on_app_pause 一致）。
func handle_app_paused(save_progress: bool = true) -> Dictionary:
	reset_input_state()
	return save_on_app_pause(save_progress)


func _autosave_manager() -> Variant:
	return SaveManagerScript.new(_autosave_dir)


func _find_app_state() -> Variant:
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		return (loop as SceneTree).root.get_node_or_null("AppState")
	return null


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		handle_app_paused()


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


## 撤销关卡规则（自由创造）：恢复为不限制元件类型、无锁定元件。
func clear_level_rules() -> void:
	_level_rules_enabled = false
	_locked_components.clear()
	_allowed_types.clear()


## 载入整张电路图（关卡预置/外部快照）并重建视图与撤销基线。
## 成功返回 ""；失败返回原因且保持原图不变。
func load_graph(snapshot: Dictionary) -> String:
	ensure_ready()
	# 整图载入/关卡重置：屏蔽备注写回，避免旧详情栏文本污染新图（T-035 返工 P1）。
	_set_note_save_suppressed(true)
	var error: String = _graph.from_dict(snapshot)
	if error != "":
		_last_message = error
		_set_note_save_suppressed(false)
		return error
	_selection.clear()
	_connecting = false
	_connect_from = {}
	_drag_id = ""
	_drag_moved = false
	_handle_drag = {}
	_last_wire_tap = {}
	_last_waypoint_tap = {}
	_clear_preview()
	_rebuild_component_views()
	_refresh_wires()
	_undo.reset(_snapshot())
	graph_changed.emit()
	selection_changed.emit()
	queue_redraw()
	_set_note_save_suppressed(false)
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
		# T-023 / AC-002-13：绕过元件栏直接调用也要拒绝，并让宿主场景显示可见原因。
		# 不走 _reject_placement 的去抖，保证提示清除后再次尝试仍能看到原因。
		var message: String = "本关不允许放置该元件：%s" % ComponentRegistry.get_display_name(component_type)
		_last_message = message
		placement_rejected.emit(message)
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
	_refresh_inspector()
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


## 写入元件备注（T-035 / AC-002-18 / AC-004-7）：失焦/回车入口，一次保存记一步撤销。
## 备注不变时不产生多余撤销步；校验失败返回 false 且模型不变。
func set_component_note(component_id: String, note: String) -> bool:
	ensure_ready()
	var component: Variant = _graph.get_component(component_id)
	if component == null:
		_last_message = "元件不存在：%s" % component_id
		return false
	if String(component.get("note", "")) == note:
		return true
	var error: String = _graph.set_component_note(component_id, note)
	if error != "":
		_last_message = error
		return false
	_commit_undo()
	_refresh_inspector()
	_last_message = "已保存备注"
	queue_redraw()
	return true


## 旋转元件（T-035 / AC-002-19 / D-026）：delta_steps 为 90° 步数（正=顺时针）。
## 端口位置随视图旋转，导线重路由，命中热区读取同一端口坐标；记一步撤销。
func rotate_component(component_id: String, delta_steps: int) -> bool:
	ensure_ready()
	var component: Variant = _graph.get_component(component_id)
	if component == null:
		_last_message = "元件不存在：%s" % component_id
		return false
	if delta_steps == 0:
		return false
	var current: int = int(component.get("rotation", 0))
	var next: int = _normalize_rotation(current + delta_steps * 90)
	if next == current:
		return false
	var error: String = _graph.set_component_rotation(component_id, next)
	if error != "":
		_last_message = error
		return false
	var view: Variant = _views.get(component_id, null)
	if view != null and is_instance_valid(view):
		view.set_view_rotation(next)
	_refresh_wires()
	_commit_undo()
	_refresh_inspector()
	_last_message = "已旋转到 %d°" % next
	queue_redraw()
	return true


static func _normalize_rotation(value: int) -> int:
	return ((value % 360) + 360) % 360


## 清空选择（T-035：点空白/选导线/Esc 隐藏详情栏共用入口）。
func clear_selection() -> void:
	ensure_ready()
	_selection.clear()
	_apply_selection_visuals()
	selection_changed.emit()
	queue_redraw()


## 关闭详情栏并先提交未失焦备注（T-035 返工 2：Esc / 关闭 × 不丢输入）。
## 提交仍受详情栏内部「同一元件 + 文本变化 + 未抑制」约束。
func close_inspector_and_commit() -> void:
	ensure_ready()
	if _inspector != null and is_instance_valid(_inspector) and _inspector.has_method("commit_note"):
		_inspector.commit_note()
	clear_selection()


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
	_last_waypoint_tap = {}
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


## 删除单个弯折点并合并相邻线段（T-028 / AC-002-15）：记录撤销并刷新导线/手柄。
## 只改几何，不改电气拓扑，不触发全量求值。成功返回 true。
func delete_wire_waypoint(wire_id: String, index: int) -> bool:
	ensure_ready()
	var wire: Variant = _graph.get_wire(wire_id)
	if wire == null:
		return false
	if index < 0 or index >= wire.waypoints.size():
		return false
	var waypoints: Array = []
	for waypoint_index in range(wire.waypoints.size()):
		if waypoint_index != index:
			waypoints.append(wire.waypoints[waypoint_index])
	var error: String = _graph.set_wire_waypoints(wire_id, waypoints)
	if error != "":
		_last_message = error
		return false
	# 删除一个弯折点后，若相邻点因此变共线则一并折叠（T-030 / AC-002-16）。
	simplify_wire_waypoints(wire_id)
	_last_waypoint_tap = {}
	_last_wire_tap = {}
	_handle_drag = {}
	_refresh_wires()
	_commit_undo()
	queue_redraw()
	_last_message = "已删除弯折点"
	return true


## 记录一次弯折点手柄点击（触屏双击判定，T-028 / AC-002-15）。
## 同一导线同一下标、距上次点击 ≤ DOUBLE_TAP_MS 且位置接近 → 删除该弯折点，返回 true。
## 与导线双击窗口独立：中点/导线体双击仍按 AC-002-11 删除整条导线。
func register_waypoint_tap(wire_id: String, index: int, now_ms: int, world_position: Vector2) -> bool:
	ensure_ready()
	if wire_id == "" or index < 0:
		_last_waypoint_tap = {}
		return false
	var previous_id: String = String(_last_waypoint_tap.get("id", ""))
	var previous_index: int = int(_last_waypoint_tap.get("index", -1))
	var previous_time: int = int(_last_waypoint_tap.get("time", -1000000))
	var previous_position: Vector2 = _last_waypoint_tap.get("position", Vector2.ZERO)
	var is_double: bool = (
		previous_id == wire_id
		and previous_index == index
		and now_ms >= previous_time
		and now_ms - previous_time <= DOUBLE_TAP_MS
		and world_position.distance_to(previous_position) <= DOUBLE_TAP_SLOP
	)
	if is_double:
		_last_waypoint_tap = {}
		return delete_wire_waypoint(wire_id, index)
	_last_waypoint_tap = {"id": wire_id, "index": index, "time": now_ms, "position": world_position}
	return false


## 拖拽导线中点手柄：在该逻辑线段插入弯折点；此后继续拖动同一手柄则移动该弯折点。
## 返回 true 表示路径已更新。record_undo=false 用于拖动过程中的连续更新。
func drag_wire_handle(wire_id: String, segment_index: int, pixel_pos: Vector2i, record_undo: bool = true) -> bool:
	return drag_wire_handle_entry(wire_id, "midpoint", segment_index, pixel_pos, record_undo)


## 按手柄类型拖动（T-028 / AC-002-15）：waypoint 直接移动；midpoint 首次插入后转为移动。
## 一次调用只提交一次撤销；record_undo=false 用于拖动过程中的连续更新。
func drag_wire_handle_entry(wire_id: String, kind: String, index: int, pixel_pos: Vector2i, record_undo: bool = true) -> bool:
	ensure_ready()
	if not _begin_handle_drag(wire_id, kind, index):
		return false
	var changed: bool = _apply_handle_drag(pixel_pos)
	var moved: bool = bool(_handle_drag.get("moved", false))
	_handle_drag = {}
	if not changed:
		return false
	if record_undo:
		if moved:
			# 拖动结束后统一折叠共线冗余点，再提交一步撤销（T-030 / AC-002-16）。
			simplify_wire_waypoints(wire_id)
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


## 适应内容（T-034 / AC-002-17 / D-024）：把全部元件包围盒居中框入视口，
## 四周留 FIT_PADDING；缩放限制在 0.5×–2.0×。空图恢复 zoom=1、pan=0。
## 内容被平移到任意空白区后，用本方法可一键找回，不依赖平移钳制。
func fit_content_to_view() -> void:
	ensure_ready()
	var view_size: Vector2 = _viewport_size()
	if _views.is_empty():
		_zoom = 1.0
		_pan = Vector2.ZERO
		_apply_world_transform()
		queue_redraw()
		return
	var content: Rect2 = _get_content_world_rect()
	var padded: Rect2 = content.grow(FIT_PADDING)
	var fit_zoom: float = minf(
		view_size.x / maxf(padded.size.x, 1.0),
		view_size.y / maxf(padded.size.y, 1.0)
	)
	_zoom = clampf(fit_zoom, ZOOM_MIN, ZOOM_MAX)
	_pan = view_size * 0.5 - content.get_center() * _zoom
	_clamp_pan()
	_apply_world_transform()
	queue_redraw()


## 创建画布内右上角的「适应内容」图标按钮（只建一次，幂等）。
func _create_fit_button() -> void:
	if _fit_button != null and is_instance_valid(_fit_button):
		return
	_fit_button = Button.new()
	_fit_button.name = "FitButton"
	_fit_button.text = "⤢"
	_fit_button.tooltip_text = "适应内容 (F)"
	_fit_button.theme_type_variation = &"SecondaryButton"
	# 不抢焦点：键盘 F/Home 始终交给画布处理（AC-002-17）。
	_fit_button.focus_mode = Control.FOCUS_NONE
	_fit_button.custom_minimum_size = Vector2(FIT_BUTTON_SIZE, FIT_BUTTON_SIZE)
	_fit_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fit_button.pressed.connect(_on_fit_button_pressed)
	add_child(_fit_button)
	_layout_fit_button()


## 详情栏打开时把 Fit 按钮向左移一个详情栏宽度，避免被覆盖（T-035 返工）。
func _layout_fit_button() -> void:
	if _fit_button == null or not is_instance_valid(_fit_button):
		return
	var shift: float = INSPECTOR_WIDTH + INSPECTOR_MARGIN if is_inspector_visible() else 0.0
	_fit_button.offset_left = -FIT_BUTTON_MARGIN - FIT_BUTTON_SIZE - shift
	_fit_button.offset_top = FIT_BUTTON_MARGIN
	_fit_button.offset_right = -FIT_BUTTON_MARGIN - shift
	_fit_button.offset_bottom = FIT_BUTTON_MARGIN + FIT_BUTTON_SIZE


func _on_fit_button_pressed() -> void:
	fit_content_to_view()
	if is_inside_tree():
		grab_focus()


## 创建画布内右侧元件详情栏（T-035 / AC-002-18）：只建一次，编辑器/关卡共用。
func _create_inspector() -> void:
	if _inspector != null and is_instance_valid(_inspector):
		return
	_inspector = ComponentInspectorScene.instantiate()
	if _inspector == null:
		return
	_inspector.name = "Inspector"
	_inspector.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_inspector)
	_layout_inspector()
	if _inspector.has_signal("visibility_changed"):
		var visibility_callable := Callable(self, "_on_inspector_visibility_changed")
		if not _inspector.is_connected("visibility_changed", visibility_callable):
			_inspector.connect("visibility_changed", visibility_callable)
	if _inspector.has_method("bind_canvas"):
		_inspector.bind_canvas(self)
	if _inspector.has_method("hide_inspector"):
		_inspector.hide_inspector()
	_on_inspector_visibility_changed()


## 详情栏显示/隐藏时让 Fit 按钮让位或复位。
func _on_inspector_visibility_changed() -> void:
	_layout_fit_button()
	queue_redraw()


## 详情栏位置与尺寸来自 get_inspector_rect()，与触摸过滤共用同一来源。
func _layout_inspector() -> void:
	if _inspector == null or not is_instance_valid(_inspector):
		return
	var rect: Rect2 = get_inspector_rect()
	_inspector.position = rect.position
	_inspector.size = rect.size


## 选中元件数据变化时刷新详情栏（备注/旋转/开关状态/位置）。
func _refresh_inspector() -> void:
	if _inspector != null and is_instance_valid(_inspector) and _inspector.has_method("refresh"):
		_inspector.refresh()


## 撤销/重做/整图载入/重置期间禁止详情栏把旧备注写回模型（T-035 返工 P1）。
func _set_note_save_suppressed(value: bool) -> void:
	if _inspector != null and is_instance_valid(_inspector) and _inspector.has_method("set_suppress_note_save"):
		_inspector.set_suppress_note_save(value)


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
			# 鼠标双击（T-025 / T-028）：先查弯折点手柄，有则只删该弯折点；
			# 否则删除整条导线（中点/导线体仍按 AC-002-11）。
			if event.pressed and event.double_click:
				var double_world: Vector2 = _local_to_world(event.position)
				var double_handle: Dictionary = _find_handle_at(double_world)
				if not double_handle.is_empty() and String(double_handle["kind"]) == "waypoint":
					delete_wire_waypoint(String(double_handle["wire"]), int(double_handle["index"]))
					accept_event()
					return
				var double_click_wire: String = _find_wire_at(double_world)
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
##
## 画布外过滤（T-022 / P2-3）：只有「首次按下」要求在画布内；已登记的触摸
## （在画布内按下）其 move/release 即使移出画布也要继续上报，否则抬起事件丢失、
## InputRouter 残留索引，下一次触摸会被误判为第二指并触发取消。
func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var local_position: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if not should_handle_touch(event, local_position):
		return
	handle_touch_event(event, local_position)


## 画布外过滤（可测，不依赖场景树）：只有「首次按下」要求落在画布内；
## 已登记的触摸（在画布内按下）其 move/release 即使移出画布或落到「适应内容」按钮上
## 也必须继续上报，否则 release 丢失会让 InputRouter 残留 tracked，下一指被误判双指。
func should_handle_touch(event: InputEvent, local_position: Vector2) -> bool:
	if event is InputEventScreenTouch and event.pressed:
		# 首次按下：按钮/详情栏/宿主 UI 区域交给控件自己处理，画布不重复消费。
		if _fit_button != null and is_instance_valid(_fit_button) and _fit_button.visible:
			if get_fit_button_rect().has_point(local_position):
				return false
		if is_inspector_visible() and get_inspector_rect().has_point(local_position):
			return false
		if is_touch_blocked(local_position):
			return false
		return Rect2(Vector2.ZERO, _viewport_size()).has_point(local_position)
	# move/release：已登记触摸一律继续上报（不依赖当前位置，避免半途丢失）。
	return is_touch_tracked(event.index)


## 把已换算到画布局部坐标的触摸交给 InputRouter 并分发（_input 与测试共用）。
func handle_touch_event(event: InputEvent, local_position: Vector2) -> void:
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
	# 详情栏上的滚轮不缩放画布（T-035 返工：ScrollContainer 到边界也不冒泡）。
	if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		if is_inspector_visible() and get_inspector_rect().has_point(position):
			accept_event()
			return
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
	# 起手命中优先级：端口 > 元件体 > 导线手柄（弯折点 > 中点） > 导线 > 空白（03-design §5）。
	var port: Dictionary = _find_port_at(world_point, 0)
	var component_id: String = "" if not port.is_empty() else _find_component_at(world_point)
	if port.is_empty() and component_id == "":
		var handle: Dictionary = _find_handle_at(world_point)
		if not handle.is_empty():
			_pointer_mode = HANDLE_MODE
			_router.set_start_intent("wire")
			var handle_kind: String = String(handle["kind"])
			# 弯折点手柄双击窗口独立于导线；中点仍走导线双击（AC-002-11）。
			if handle_kind == "waypoint":
				_last_wire_tap = {}
			else:
				_last_waypoint_tap = {}
			_begin_handle_drag(String(handle["wire"]), handle_kind, int(handle["index"]))
			return
	var wire_id: String = "" if (not port.is_empty() or component_id != "") else _find_wire_at(world_point)
	var start_kind: String = InputRouterScript.press_priority(
		not port.is_empty(), component_id != "", wire_id != ""
	)
	# 非手柄起手：清空弯折点双击窗口。P2-2：非导线起手再清空导线双击窗口，
	# 避免「导线→空白→导线」在阈值内被误判为双击而删除。
	_last_waypoint_tap = {}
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
	clear_selection()


func _on_pointer_move(local_position: Vector2) -> void:
	if not _handle_drag.is_empty():
		# 弯折点使用整数像素坐标（T-028 / AC-002-15），不吸附 32px 网格。
		if _apply_handle_drag(_pixel_of_world(_local_to_world(local_position))):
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
		var handle_kind: String = String(_handle_drag.get("kind", ""))
		var origin_index: int = int(_handle_drag.get("origin_index", -1))
		_handle_drag = {}
		_pointer_mode = ""
		if moved:
			# 共线合并（T-030 / AC-002-16）：释放时折叠冗余弯折点，再提交一步撤销；
			# 撤销恢复的是拖动前快照（含 `_handle_drag["original"]` 的全部 waypoints）。
			simplify_wire_waypoints(handle_wire_id)
			# 弯折点不改变电气拓扑：只提交撤销，不求值（P3-2）。
			_commit_undo()
			return
		# P1-2：手柄按下未拖动也参与双击/双触判定。
		# T-028：弯折点登记独立双击窗口（只删该点）；中点仍登记导线双击（AC-002-11）。
		if handle_wire_id != "":
			var release_world: Vector2 = _local_to_world(local_position)
			if handle_kind == "waypoint":
				register_waypoint_tap(handle_wire_id, origin_index, Time.get_ticks_msec(), release_world)
			else:
				register_wire_tap(handle_wire_id, Time.get_ticks_msec(), release_world)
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


## 世界坐标 → 整数像素（T-028）：弯折点不吸附 32px 网格，只四舍五入到整数像素。
func _pixel_of_world(world_position: Vector2) -> Vector2i:
	return Vector2i(int(round(world_position.x)), int(round(world_position.y)))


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
	# 详情栏隐藏（T-035 / AC-002-18）：Esc 先提交备注再取消选中并收起详情栏。
	if key == KEY_ESCAPE:
		if _selection.is_component() or is_inspector_visible():
			close_inspector_and_commit()
			accept_event()
		return
	# 旋转快捷键（T-035 / AC-002-19）：R 顺时针 / Shift+R 逆时针。
	if key == KEY_R and not event.ctrl_pressed and not event.alt_pressed:
		if _selection.is_component():
			rotate_component(_selection.get_id(), -1 if event.shift_pressed else 1)
			accept_event()
		return
	# 「适应内容」快捷键（T-034 / AC-002-17）：仅在画布聚焦时处理（_gui_input 已保证）。
	if (key == KEY_F or key == KEY_HOME) and not event.ctrl_pressed and not event.alt_pressed:
		fit_content_to_view()
		accept_event()
		return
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
		# 载入/撤销快照时恢复旋转（T-035 / AC-002-19）：端口位置随 rotation 重建。
		view.set_view_rotation(int(component.get("rotation", 0)))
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


## 选中状态变化与导线刷新共用的手柄同步点（P1-1 / T-028）：
## 选中导线时写入三类带类型手柄（端点 / 弯折点 / 中点），其它情况清空，
## 避免「选中后视图无手柄」或「取消选中残留旧手柄」。
## 同时写入仅中点位置的 `_handles`，保持 `get_handles()` / `get_wire_handle_view_points()` 旧语义。
func _refresh_handles() -> void:
	if _wire_view == null or not is_instance_valid(_wire_view):
		return
	var entries: Array = []
	var midpoints: PackedVector2Array = PackedVector2Array()
	if _selection.is_wire():
		entries = get_wire_handle_entries(_selection.get_id())
		for entry in entries:
			if String(entry["kind"]) == "midpoint":
				midpoints.append(Vector2(entry["position"]))
	_wire_view.set_handle_entries(entries)
	_wire_view.set_handles(midpoints)


## 导线折线（含 waypoints 正交重排，未含跨桥）。
func _route_wire_points(wire) -> PackedVector2Array:
	return WireViewScript.route_through(
		get_port_world_position(wire.from_component, wire.from_port),
		_waypoints_to_world(wire.waypoints),
		get_port_world_position(wire.to_component, wire.to_port)
	)


## 弯折点 → 世界坐标（T-028 / AC-002-15）：waypoints 直接存整数像素坐标，不再乘网格。
## 元件仍按 32px 网格，只有弯折点使用整数像素。
func _waypoints_to_world(waypoints: Array) -> Array:
	var result: Array = []
	for waypoint in waypoints:
		result.append(Vector2(waypoint))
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
	# 撤销/重做：屏蔽详情栏旧备注写回（T-035 返工 P1）。
	_set_note_save_suppressed(true)
	if snapshot.is_empty():
		_set_note_save_suppressed(false)
		return false
	var error: String = _graph.from_dict(snapshot)
	if error != "":
		push_error("画布还原图快照失败：%s" % error)
		_set_note_save_suppressed(false)
		return false
	_selection.clear()
	_connecting = false
	_connect_from = {}
	_drag_id = ""
	_handle_drag = {}
	_last_wire_tap = {}
	_last_waypoint_tap = {}
	_clear_preview()
	_rebuild_component_views()
	_refresh_wires()
	selection_changed.emit()
	queue_redraw()
	_set_note_save_suppressed(false)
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


## 选中导线的手柄命中（T-028 / AC-002-15）：返回 {wire, kind, index} 或空字典。
## 优先级：弯折点 > 中点 > 导线体；端点手柄只标示，不参与拖动命中。
## 弯折点优先于中点，即使中点更近也选弯折点。
func _find_handle_at(world_point: Vector2) -> Dictionary:
	if not _selection.is_wire():
		return {}
	var wire_id: String = _selection.get_id()
	var best_waypoint: Dictionary = {}
	var best_waypoint_distance: float = INF
	var best_midpoint: Dictionary = {}
	var best_midpoint_distance: float = INF
	for entry in get_wire_handle_entries(wire_id):
		var kind: String = String(entry["kind"])
		if kind == "endpoint":
			continue
		var distance: float = world_point.distance_to(Vector2(entry["position"]))
		if distance > HANDLE_HIT_RADIUS:
			continue
		if kind == "waypoint" and distance < best_waypoint_distance:
			best_waypoint_distance = distance
			best_waypoint = {"wire": wire_id, "kind": "waypoint", "index": int(entry["index"])}
		elif kind == "midpoint" and distance < best_midpoint_distance:
			best_midpoint_distance = distance
			best_midpoint = {"wire": wire_id, "kind": "midpoint", "index": int(entry["index"])}
	if not best_waypoint.is_empty():
		return best_waypoint
	return best_midpoint


## 记录手柄拖动起点（T-028）：按手柄类型决定移动已有弯折点还是插入新弯折点。
## - kind == "waypoint"：mode=move，index=对应 waypoints 下标。
## - kind == "midpoint"：mode=insert，index=该线段所属锚点区间 gap（插入下标）。
func _begin_handle_drag(wire_id: String, kind: String, handle_index: int) -> bool:
	ensure_ready()
	var wire: Variant = _graph.get_wire(wire_id)
	if wire == null:
		return false
	var original: Array = []
	for waypoint in wire.waypoints:
		original.append(waypoint)
	var mode: String = ""
	var index: int = handle_index
	if kind == "waypoint":
		if handle_index < 0 or handle_index >= wire.waypoints.size():
			return false
		mode = "move"
	elif kind == "midpoint":
		var segments: Array = WireViewScript.route_segments(
			get_port_world_position(wire.from_component, wire.from_port),
			_waypoints_to_world(wire.waypoints),
			get_port_world_position(wire.to_component, wire.to_port)
		)
		if handle_index < 0 or handle_index >= segments.size():
			return false
		mode = "insert"
		index = int(segments[handle_index]["gap"])
	else:
		return false
	_handle_drag = {
		"wire": wire_id,
		"kind": kind,
		"origin_index": handle_index,
		"mode": mode,
		"index": index,
		"moved": false,
		"original": original,
	}
	return true


## 应用手柄拖动到整数像素位置（T-028 / AC-002-15、T-030 / AC-002-16）：返回路径是否变化。
## 首次 insert 后转为 move 同一 index，让同一手柄继续跟手，不叠加第二个点。
## 拖动中只做 ≤MERGE_SNAP 吸附预览（不删点，保证手柄不消失）；释放时再统一简化。
func _apply_handle_drag(pixel_pos: Vector2i) -> bool:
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
	var inserting: bool = String(_handle_drag.get("mode", "")) == "insert"
	if inserting:
		index = clampi(index, 0, waypoints.size())
		waypoints.insert(index, pixel_pos)
		_handle_drag["mode"] = "move"
		_handle_drag["index"] = index
	else:
		if index < 0 or index >= waypoints.size():
			return false
	# 吸附：拖动点距相邻锚点所在行/列 ≤4px 时先贴到该行/列，实时预览为直线（AC-002-16）。
	var snapped: Vector2i = _snap_handle_pixel(wire, waypoints, index, pixel_pos)
	if not inserting:
		if waypoints[index] == snapped:
			return false
	waypoints[index] = snapped
	var error: String = _graph.set_wire_waypoints(wire_id, waypoints)
	if error != "":
		_last_message = error
		return false
	_handle_drag["moved"] = true
	_refresh_wires()
	queue_redraw()
	return true


## 拖动中的共线吸附（T-030 / AC-002-16）：仅当被拖点相邻的两个锚点已在同一行/列，
## 且拖动点距该行/列 ≤ MERGE_SNAP、水平/垂直落在两锚点之间（含容差）时，贴到该行/列。
## 只吸附当前拖动点，保持手柄跟手；不删除任何点。
func _snap_handle_pixel(wire: Variant, waypoints: Array, index: int, pixel_pos: Vector2i) -> Vector2i:
	if index < 0 or index >= waypoints.size():
		return pixel_pos
	var from_point: Vector2 = get_port_world_position(wire.from_component, wire.from_port)
	var to_point: Vector2 = get_port_world_position(wire.to_component, wire.to_port)
	var chain: Array = [from_point]
	for waypoint in waypoints:
		chain.append(Vector2(waypoint))
	chain.append(to_point)
	var chain_index: int = index + 1
	if chain_index < 1 or chain_index > chain.size() - 2:
		return pixel_pos
	var prev: Vector2 = chain[chain_index - 1]
	var next: Vector2 = chain[chain_index + 1]
	var result: Vector2i = pixel_pos
	if absf(prev.y - next.y) <= MERGE_EPS and absf(float(pixel_pos.y) - prev.y) <= MERGE_SNAP:
		if float(pixel_pos.x) >= minf(prev.x, next.x) - MERGE_SNAP and float(pixel_pos.x) <= maxf(prev.x, next.x) + MERGE_SNAP:
			result.y = int(round(prev.y))
	if absf(prev.x - next.x) <= MERGE_EPS and absf(float(pixel_pos.x) - prev.x) <= MERGE_SNAP:
		if float(pixel_pos.y) >= minf(prev.y, next.y) - MERGE_SNAP and float(pixel_pos.y) <= maxf(prev.y, next.y) + MERGE_SNAP:
			result.x = int(round(prev.x))
	return result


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


## 无限平移（T-034 / AC-002-17 / D-024）：不再按内容包围盒钳制，可平移到任意空白区；
## 仅限制在 ±PAN_LIMIT 的极大安全范围内防浮点异常。内容移出视口后由
## fit_content_to_view() 一键找回，而不是强制回弹。
func _clamp_pan() -> void:
	_pan.x = clampf(_pan.x, -PAN_LIMIT, PAN_LIMIT)
	_pan.y = clampf(_pan.y, -PAN_LIMIT, PAN_LIMIT)


func _on_resized() -> void:
	_clamp_pan()
	_apply_world_transform()
	_layout_inspector()
	_layout_fit_button()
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
