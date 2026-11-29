class_name WireView
extends Node2D

## 导线视图（T-005 / R-002 / AC-002-2、AC-002-8）。
## 单一事实来源：03-design §2.4（跨桥 / hop）与 §6（导线配色、像素对齐）。
## 只负责把「导线端口折线」画出来；拓扑由 CircuitGraph 决定。
## 跨桥是纯视觉：两条线在交点处电气上仍不相连；本类不修改任何模型。
##
## 绘制顺序约定：数组下标越大越后绘制。后绘制的导线跨过先绘制的导线，
## 与 03-design §2.4「后绘制的一条在交点处做跨桥」一致。

const PixelStyle = preload("res://scripts/ui/pixel_style.gd")

const GRID_SIZE: int = PixelStyle.GRID_SIZE
const HOP_RADIUS: float = 8.0
const HOP_MARGIN: float = 12.0
const WIRE_WIDTH: float = 4.0
const HALO_WIDTH: float = 12.0
const SELECTION_WIDTH: float = 6.0
const SELECTION_DASH: float = 6.0
const HANDLE_SIZE: float = 10.0
const EPSILON: float = 0.01

var _wires: Array = []
var _selected_id: String = ""
var _handles: PackedVector2Array = PackedVector2Array()


## 设置导线折线。每项：{id: String, points: PackedVector2Array, high: bool}。
func set_wires(wires: Array) -> void:
	_wires.clear()
	for entry in wires:
		var points_value: Variant = entry.get("points", PackedVector2Array())
		var points: PackedVector2Array = PackedVector2Array()
		if points_value is PackedVector2Array:
			points = points_value
		_wires.append({
			"id": String(entry.get("id", "")),
			"points": points,
			"high": bool(entry.get("high", false)),
		})
	queue_redraw()


func get_wire_count() -> int:
	return _wires.size()


func get_wire_points(wire_id: String) -> PackedVector2Array:
	for entry in _wires:
		if String(entry["id"]) == wire_id:
			return entry["points"]
	return PackedVector2Array()


## 导线当前是否画为高电平色（由画布求值结果回写；测试可读）。
func get_wire_high(wire_id: String) -> bool:
	for entry in _wires:
		if String(entry["id"]) == wire_id:
			return bool(entry["high"])
	return false


func set_selected_wire(wire_id: String) -> void:
	_selected_id = wire_id
	queue_redraw()


func get_selected_wire() -> String:
	return _selected_id


## 选中导线的中点手柄（逻辑线段中点，未含跨桥）；由画布按 route_segments 计算后传入。
func set_handles(points: PackedVector2Array) -> void:
	_handles = points
	queue_redraw()


func get_handles() -> PackedVector2Array:
	return _handles


func _draw() -> void:
	for index in range(_wires.size()):
		var base: PackedVector2Array = _wires[index]["points"]
		if base.size() < 2:
			continue
		var earlier: Array = []
		for prior in range(index):
			earlier.append(_wires[prior]["points"])
		var points: PackedVector2Array = compute_hops(base, earlier)
		var color: Color = PixelStyle.LEVEL_HIGH if bool(_wires[index]["high"]) else PixelStyle.LEVEL_LOW
		# 6px 背景色光晕（casing）：先画宽背景色，再画导线，视觉上压住下方导线。
		draw_polyline(points, PixelStyle.CANVAS_BG, HALO_WIDTH)
		draw_polyline(points, color, WIRE_WIDTH)
		if String(_wires[index]["id"]) == _selected_id:
			_draw_dashed_polyline(points, PixelStyle.SELECTION, SELECTION_WIDTH, SELECTION_DASH)
	_draw_handles()


## draw.io 风格中点手柄：背景色方块 + 选中色描边，保证在导线与跨桥上仍可辨识。
func _draw_handles() -> void:
	var half: Vector2 = Vector2(HANDLE_SIZE, HANDLE_SIZE) * 0.5
	for point in _handles:
		var rect: Rect2 = Rect2(point - half, Vector2.ONE * HANDLE_SIZE)
		draw_rect(rect, PixelStyle.CANVAS_BG, true)
		draw_rect(rect, PixelStyle.SELECTION, false, 2.0)


func _draw_dashed_polyline(points: PackedVector2Array, color: Color, width: float, dash: float) -> void:
	for index in range(1, points.size()):
		draw_dashed_line(points[index - 1], points[index], color, width, dash)


# ---------------------------------------------------------------------------
# 纯函数：端口折线、跨桥方向、交叉点、命中距离（均可 headless 测试）
# ---------------------------------------------------------------------------

## 弯折点导线（T-025 / AC-002-12）：按 waypoints（世界坐标）正交重排。
## - 无弯折点：完全沿用 route_between 的默认三段路由（03-design §2.2）。
## - 有弯折点：逐个锚点走「正交折线」，从输出端口水平离开、进入输入端口前保持水平。
## 返回每段 {from, to, gap}，gap 是该段所属的锚点区间下标（0 = from→第一个弯折点）。
## 手柄与弯折点插入/移动都基于这些「逻辑线段」，跨桥（compute_hops）在此之后才加，不参与。
static func route_segments(from_point: Vector2, waypoint_points: Array, to_point: Vector2) -> Array:
	var segments: Array = []
	if waypoint_points.is_empty():
		var straight: PackedVector2Array = route_between(from_point, to_point)
		for index in range(1, straight.size()):
			segments.append({"from": straight[index - 1], "to": straight[index], "gap": 0})
		return segments

	var anchors: Array = [from_point]
	for waypoint in waypoint_points:
		anchors.append(waypoint)
	anchors.append(to_point)

	var current: Vector2 = anchors[0]
	for anchor_index in range(1, anchors.size()):
		var target: Vector2 = anchors[anchor_index]
		var gap: int = anchor_index - 1
		if current.is_equal_approx(target):
			# 重合锚点（相邻弯折点相同）不产生零长线段与手柄。
			continue
		if _same(current.x, target.x) or _same(current.y, target.y):
			segments.append({"from": current, "to": target, "gap": gap})
		else:
			# 末段用「先竖后横」，保证水平进入输入端口；其余段先横后竖，水平离开输出端口。
			var corner: Vector2
			if anchor_index == anchors.size() - 1:
				corner = Vector2(current.x, target.y)
			else:
				corner = Vector2(target.x, current.y)
			if not current.is_equal_approx(corner):
				segments.append({"from": current, "to": corner, "gap": gap})
			segments.append({"from": corner, "to": target, "gap": gap})
		current = target
	return segments


static func route_through(from_point: Vector2, waypoint_points: Array, to_point: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for segment in route_segments(from_point, waypoint_points, to_point):
		if points.is_empty():
			points.append(segment["from"])
		points = _append_distinct(points, segment["to"])
	return points


## 两端口的正交折线：同轴直线；否则在中间列走竖线（3 段，最多 4 点）。
static func route_between(from_point: Vector2, to_point: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	points.append(from_point)
	if _same(from_point.y, to_point.y) or _same(from_point.x, to_point.x):
		points.append(to_point)
		return points
	var mid_x: float = round((from_point.x + to_point.x) * 0.5 / float(GRID_SIZE)) * float(GRID_SIZE)
	if _same(mid_x, from_point.x):
		mid_x = from_point.x + float(GRID_SIZE)
	if _same(mid_x, to_point.x):
		mid_x = to_point.x - float(GRID_SIZE)
	points.append(Vector2(mid_x, from_point.y))
	points.append(Vector2(mid_x, to_point.y))
	points.append(to_point)
	return points


## 单个交叉点的跨桥绕行点（03-design §2.4 方向规则）：
## - 水平线：向右走先左后右，向左走先右后左；绕在上方。
## - 垂直线：向下走先上后下，向上走先下后上；绕在左侧。
## 返回 4 个绕行点，先于被跨点、后于被跨点，方向保证不回穿。
static func hop_detour(from_point: Vector2, to_point: Vector2, cross: Vector2, radius: float = HOP_RADIUS) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	if _same(from_point.y, to_point.y):
		if to_point.x >= from_point.x:
			# 向右：从左侧绕出，先左后右（跨在上方）。
			points.append(cross + Vector2(-radius, 0.0))
			points.append(cross + Vector2(-radius, -radius))
			points.append(cross + Vector2(radius, -radius))
			points.append(cross + Vector2(radius, 0.0))
		else:
			# 向左：从右侧绕出，先右后左（跨在上方）。
			points.append(cross + Vector2(radius, 0.0))
			points.append(cross + Vector2(radius, -radius))
			points.append(cross + Vector2(-radius, -radius))
			points.append(cross + Vector2(-radius, 0.0))
	else:
		if to_point.y >= from_point.y:
			# 向下：从上侧绕出，先上后下（跨在左侧）。
			points.append(cross + Vector2(0.0, -radius))
			points.append(cross + Vector2(-radius, -radius))
			points.append(cross + Vector2(-radius, radius))
			points.append(cross + Vector2(0.0, radius))
		else:
			# 向上：从下侧绕出，先下后上（跨在左侧）。
			points.append(cross + Vector2(0.0, radius))
			points.append(cross + Vector2(-radius, radius))
			points.append(cross + Vector2(-radius, -radius))
			points.append(cross + Vector2(0.0, -radius))
	return points


## 在 base 折线的每个交叉点插入跨桥绕行点。earlier 是先生成的导线折线数组。
static func compute_hops(base: PackedVector2Array, earlier: Array) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	if base.is_empty():
		return result
	result.append(base[0])
	for index in range(1, base.size()):
		var from_point: Vector2 = base[index - 1]
		var to_point: Vector2 = base[index]
		var crossings: Array = crossings_on_segment(from_point, to_point, earlier)
		for cross in crossings:
			var detour: PackedVector2Array = hop_detour(from_point, to_point, cross)
			for point in detour:
				result = _append_distinct(result, point)
		result = _append_distinct(result, to_point)
	return result


## 一条线段与若干折线的所有有效交叉点，按行进方向排序；靠近端点（端口）的交叉忽略。
static func crossings_on_segment(from_point: Vector2, to_point: Vector2, earlier: Array) -> Array:
	var crossings: Array = []
	var horizontal: bool = _same(from_point.y, to_point.y)
	for poly_value in earlier:
		if typeof(poly_value) != TYPE_PACKED_VECTOR2_ARRAY:
			continue
		var poly: PackedVector2Array = poly_value
		for index in range(1, poly.size()):
			var a: Vector2 = poly[index - 1]
			var b: Vector2 = poly[index]
			var other_horizontal: bool = _same(a.y, b.y)
			if horizontal == other_horizontal:
				continue
			var cross: Variant = _segment_intersection(from_point, to_point, a, b)
			if cross == null:
				continue
			if not crossings.has(cross):
				crossings.append(cross)
	crossings.sort_custom(func(p: Vector2, q: Vector2) -> bool:
		return from_point.distance_squared_to(p) < from_point.distance_squared_to(q)
	)
	return crossings


static func _segment_intersection(from_point: Vector2, to_point: Vector2, a: Vector2, b: Vector2) -> Variant:
	if _same(from_point.y, to_point.y):
		# from→to 水平，a→b 垂直。
		if not _same(a.x, b.x):
			return null
		var x: float = a.x
		var y: float = from_point.y
		if _within(x, from_point.x, to_point.x) and _within(y, a.y, b.y):
			return Vector2(x, y)
	else:
		# from→to 垂直，a→b 水平。
		if not _same(a.y, b.y):
			return null
		var x: float = from_point.x
		var y: float = a.y
		if _within(x, a.x, b.x) and _within(y, from_point.y, to_point.y):
			return Vector2(x, y)
	return null


## 判定坐标落在开区间（两端各留 HOP_MARGIN），避免在端口附近画桥。
static func _within(value: float, end_a: float, end_b: float) -> bool:
	var low: float = minf(end_a, end_b) + HOP_MARGIN
	var high: float = maxf(end_a, end_b) - HOP_MARGIN
	return value > low and value < high


static func _append_distinct(points: PackedVector2Array, point: Vector2) -> PackedVector2Array:
	if points.is_empty() or not points[points.size() - 1].is_equal_approx(point):
		points.append(point)
	return points


static func _same(a: float, b: float) -> bool:
	return absf(a - b) <= EPSILON


## 点到线段的最短距离；用于点击命中导线。
static func distance_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var length_squared: float = ab.length_squared()
	if length_squared <= 0.0001:
		return point.distance_to(a)
	var t: float = clampf((point - a).dot(ab) / length_squared, 0.0, 1.0)
	return point.distance_to(a + ab * t)
