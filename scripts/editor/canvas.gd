class_name EditorCanvas
extends Control

## 编辑器画布（T-005 / CR-001 / R-002 / AC-002-1~5、AC-002-7、AC-002-8）。
## 单一事实来源：
## - 03-design §5「编辑器交互规格」：32px 网格、端口吸附 ≥24px、缩放 0.5×–2.0×、
##   撤销/重做基于图快照（上限 20 步）、新操作清空重做栈。
## - 03-design §2.4「导线交叉绘制」：跨桥方向、光晕、不改变拓扑（绘制在 wire_view.gd）。
## - 03-design §6「视觉规范」：背景/网格/选中/导线配色取自 PixelStyle。
##
## 职责边界：输入 → 模型（CircuitGraph）→ 视图（ComponentView / WireView）。
## 求值不在本类（T-003）；删除导线后仅发出 graph_changed 并刷新视图，由求值器订阅后重算。
## 触屏手势不在本类（T-006）；这里只处理鼠标/键盘与引擎拖放。

signal graph_changed
signal selection_changed

const PixelStyle = preload("res://scripts/ui/pixel_style.gd")
const ComponentRegistry = preload("res://scripts/core/component_registry.gd")
const CircuitGraphScript = preload("res://scripts/core/circuit_graph.gd")
const WireViewScript = preload("res://scripts/editor/wire_view.gd")
const SelectionScript = preload("res://scripts/editor/selection.gd")
const UndoStackScript = preload("res://scripts/editor/undo_stack.gd")
const ComponentViewScene = preload("res://scenes/editor/component_view.tscn")

const GRID_SIZE: int = PixelStyle.GRID_SIZE
const PORT_SNAP: int = PixelStyle.PORT_HOTZONE
const ZOOM_MIN: float = 0.5
const ZOOM_MAX: float = 2.0
const CANVAS_PADDING: float = 200.0
const DEFAULT_VIEW_SIZE: Vector2 = Vector2(960.0, 540.0)
const WIRE_HIT_RADIUS: float = 8.0
const UNDO_LIMIT: int = 20
const DOCUMENT_ID: String = "canvas"
const DOCUMENT_NAME: String = "未命名"

var _graph = null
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

var _connecting: bool = false
var _connect_from: Dictionary = {}
var _connect_start: Vector2 = Vector2.ZERO

var _palette_type: String = ""
var _last_message: String = ""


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
	_undo.reset(_snapshot())
	_apply_world_transform()
	resized.connect(_on_resized)


# ---------------------------------------------------------------------------
# 查询接口（供 UI / 测试 / 后续任务使用）
# ---------------------------------------------------------------------------

func get_graph() -> Variant:
	ensure_ready()
	return _graph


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
	var zoom: float = _zoom if _zoom > 0.0 else 1.0
	return maxf(float(PORT_SNAP), float(PORT_SNAP) / zoom)


func get_port_hotzone_screen_size() -> float:
	return get_port_hotzone_world_size() * _zoom


## 导线当前折线（世界坐标，未含跨桥）；不存在返回空数组。
func get_wire_points(wire_id: String) -> PackedVector2Array:
	ensure_ready()
	for wire in _graph.get_wires():
		if wire.id == wire_id:
			var from_point: Vector2 = get_port_world_position(wire.from_component, wire.from_port)
			var to_point: Vector2 = get_port_world_position(wire.to_component, wire.to_port)
			return WireViewScript.route_between(from_point, to_point)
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
# 模型操作（画布对外入口）
# ---------------------------------------------------------------------------

## 在网格坐标放置元件；成功返回新元件 id，失败返回 ""。
func add_component(component_type: String, grid_pos: Vector2i, record_undo: bool = true) -> String:
	ensure_ready()
	if not ComponentRegistry.is_known_type(component_type):
		_last_message = "未知元件类型：%s" % component_type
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


## 删除当前选中项（元件连带其导线）；成功返回 true。
func delete_selected() -> bool:
	ensure_ready()
	if _selection.is_component():
		var component_id: String = _selection.get_id()
		if not _graph.has_component(component_id):
			_selection.clear()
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
		var wire_id: String = _selection.get_id()
		if not _graph.has_wire(wire_id):
			_selection.clear()
			return false
		_graph.remove_wire(wire_id)
		_selection.clear()
		_refresh_wires()
		_commit_undo()
		graph_changed.emit()
		selection_changed.emit()
		queue_redraw()
		_last_message = "已断开导线 %s" % wire_id
		return true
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
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)
	elif event is InputEventKey:
		_handle_key(event)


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
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				_on_left_press(position)
			else:
				_on_left_release(position)
			accept_event()


func _on_left_press(local_position: Vector2) -> void:
	grab_focus()
	var world_point: Vector2 = _local_to_world(local_position)
	# 端口命中优先于元件体（03-design §5）。
	var port: Dictionary = _find_port_at(world_point, 0)
	if not port.is_empty():
		if bool(port["is_output"]):
			_connecting = true
			_connect_from = {"component": String(port["component"]), "port": String(port["port"])}
			_connect_start = port["position"]
			_update_preview(world_point)
		else:
			select_component(String(port["component"]))
		return
	var component_id: String = _find_component_at(world_point)
	if component_id != "":
		select_component(component_id)
		var view: Variant = _views.get(component_id, null)
		if view != null and is_instance_valid(view):
			_drag_id = component_id
			_drag_offset = world_point - view.position
			_drag_moved = false
		return
	var wire_id: String = _find_wire_at(world_point)
	if wire_id != "":
		select_wire(wire_id)
		return
	_selection.clear()
	_apply_selection_visuals()
	selection_changed.emit()
	queue_redraw()


func _on_left_release(local_position: Vector2) -> void:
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
		return
	if _drag_id != "":
		if _drag_moved:
			_commit_undo()
			graph_changed.emit()
		else:
			# 单击（未拖动）开关时切换开/关；其它元件仅选中。
			toggle_component_state(_drag_id)
		_drag_id = ""
		_drag_moved = false


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	var position: Vector2 = event.position
	if _panning:
		_pan += position - _pan_last
		_pan_last = position
		_clamp_pan()
		_apply_world_transform()
		queue_redraw()
		return
	if _connecting:
		_update_preview(_local_to_world(position))
		return
	if _drag_id != "":
		_drag_component_to(position)


func _drag_component_to(local_position: Vector2) -> void:
	var view: Variant = _views.get(_drag_id, null)
	if view == null or not is_instance_valid(view):
		return
	var world_point: Vector2 = _local_to_world(local_position) - _drag_offset
	var grid_pos: Vector2i = _snap_to_grid(world_point)
	var current: Vector2i = Vector2i(int(round(view.position.x / float(GRID_SIZE))), int(round(view.position.y / float(GRID_SIZE))))
	if current == grid_pos:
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


func _refresh_wires() -> void:
	var entries: Array = []
	for wire in _graph.get_wires():
		var from_point: Vector2 = get_port_world_position(wire.from_component, wire.from_port)
		var to_point: Vector2 = get_port_world_position(wire.to_component, wire.to_port)
		entries.append({
			"id": wire.id,
			"points": WireViewScript.route_between(from_point, to_point),
			"high": false,
		})
	if _wire_view != null and is_instance_valid(_wire_view):
		_wire_view.set_wires(entries)
		_wire_view.set_selected_wire(_selection.get_id() if _selection.is_wire() else "")


func _apply_selection_visuals() -> void:
	for component_id in _views:
		var view: Variant = _views[component_id]
		if is_instance_valid(view):
			view.set_selected(_selection.is_component() and _selection.get_id() == String(component_id))
	if _wire_view != null and is_instance_valid(_wire_view):
		_wire_view.set_selected_wire(_selection.get_id() if _selection.is_wire() else "")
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
		var points: PackedVector2Array = WireViewScript.route_between(
			get_port_world_position(wire.from_component, wire.from_port),
			get_port_world_position(wire.to_component, wire.to_port)
		)
		for segment in range(1, points.size()):
			if WireViewScript.distance_to_segment(world_point, points[segment - 1], points[segment]) <= WIRE_HIT_RADIUS:
				return wire.id
	return ""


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
