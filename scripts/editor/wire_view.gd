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
## 跨桥尺寸（T-027 / AC-002-14）：960×540 实机截图中 8px 桥过低不可辨，调至 12px。
## 桥间距要求见 03-design §2.4（连续跨桥 ≥ 32px，12px 半径仍满足）。
const HOP_RADIUS: float = 12.0
const HOP_MARGIN: float = 12.0
const WIRE_WIDTH: float = 4.0
## 导线两侧各 6px 背景色 casing（16 - 4 = 12，均分两侧），与 03-design §2.4 一致。
const HALO_WIDTH: float = 16.0
const SELECTION_WIDTH: float = 6.0
const SELECTION_DASH: float = 6.0
const HANDLE_SIZE: float = 10.0
const EPSILON: float = 0.01

var _wires: Array = []
var _selected_id: String = ""
var _handles: PackedVector2Array = PackedVector2Array()
## 带类型的手柄（T-028 / AC-002-15）：每项 {kind, position, index}。
## kind 取 "endpoint"（只标示）/ "waypoint"（可直接拖动）/ "midpoint"（插入新弯折点）。
var _handle_entries: Array = []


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


## 设置带类型手柄（端点 / 弯折点 / 中点），供按类型绘制与命中（T-028）。
func set_handle_entries(entries: Array) -> void:
	_handle_entries.clear()
	for entry in entries:
		_handle_entries.append({
			"kind": String(entry.get("kind", "")),
			"position": Vector2(entry.get("position", Vector2.ZERO)),
			"index": int(entry.get("index", -1)),
		})
	queue_redraw()


func get_handle_entries() -> Array:
	return _handle_entries.duplicate(true)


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


## draw.io 风格三类手柄（T-028 / AC-002-15），按类型绘制不同形状，保证视觉可区分：
## - 端点：空心小方，只标示连接位置（v1 不可拖动重接）。
## - 弯折点：实心方 + 背景色白心，表示可直接拖动。
## - 中点：空心圆，拖动插入新弯折点。
## 未提供带类型手柄时回退到旧的中点方块，保持 T-025 行为。
func _draw_handles() -> void:
	if not _handle_entries.is_empty():
		for entry in _handle_entries:
			_draw_handle(String(entry["kind"]), Vector2(entry["position"]))
		return
	var half: Vector2 = Vector2(HANDLE_SIZE, HANDLE_SIZE) * 0.5
	for point in _handles:
		var rect: Rect2 = Rect2(point - half, Vector2.ONE * HANDLE_SIZE)
		draw_rect(rect, PixelStyle.CANVAS_BG, true)
		draw_rect(rect, PixelStyle.SELECTION, false, 2.0)


## 单个手柄的绘制。尺寸略大于命中半径的一半，触屏上三类形状仍可区分。
func _draw_handle(kind: String, point: Vector2) -> void:
	match kind:
		"endpoint":
			# 16×16 空心方框：大于 8px 端口，端口盖住中心后仍能看到一圈方框，
			# 明确「这里是端点、不可拖动重接」。
			var endpoint_half: Vector2 = Vector2(8.0, 8.0)
			var endpoint_rect: Rect2 = Rect2(point - endpoint_half, endpoint_half * 2.0)
			draw_rect(endpoint_rect, PixelStyle.CANVAS_BG, true)
			draw_rect(endpoint_rect, PixelStyle.SELECTION, false, 2.0)
		"waypoint":
			var waypoint_half: Vector2 = Vector2(6.0, 6.0)
			draw_rect(Rect2(point - waypoint_half, waypoint_half * 2.0), PixelStyle.SELECTION, true)
			draw_rect(Rect2(point - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), PixelStyle.CANVAS_BG, true)
		"midpoint":
			draw_circle(point, 6.0, PixelStyle.CANVAS_BG)
			draw_arc(point, 6.0, 0.0, TAU, 24, PixelStyle.SELECTION, 2.0, true)
		_:
			pass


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

	# 单个弯折点且 x 与输入端口（≈）对齐、又落在来向另一侧时：
	# 简单的「横—竖—横」让格会与入口横段重叠，改走「越过弯折点」的干净绕行，
	# 朝来源侧让格，既不穿入目标元件，也不重复描线（T-028 返工 1）。
	if waypoint_points.size() == 1:
		var only_waypoint: Vector2 = Vector2(waypoint_points[0])
		if _needs_aligned_detour(from_point, only_waypoint, to_point):
			return _aligned_waypoint_detour(from_point, only_waypoint, to_point)

	var current: Vector2 = anchors[0]
	for anchor_index in range(1, anchors.size()):
		var target: Vector2 = anchors[anchor_index]
		var gap: int = anchor_index - 1
		if current.is_equal_approx(target):
			# 重合锚点（相邻弯折点相同）不产生零长线段与手柄。
			continue
		var last_pair: bool = anchor_index == anchors.size() - 1
		if last_pair and _last_segment_reverses(segments, current, target):
			# 末段若直接「先竖后横」，竖线会和上一段重合（上去再下来），
			# 视觉上同一段被画两遍。改为「横—竖—横」在另一 x 处折返，
			# 只保留必要拐角且不重复描线（T-028 用户实测痛点 2）。
			var source_x: float = Vector2(anchors[anchor_index - 2]).x
			var jog_x: float = _step_x(current.x, target.x, source_x)
			var jog_start: Vector2 = Vector2(jog_x, current.y)
			var jog_end: Vector2 = Vector2(jog_x, target.y)
			if not current.is_equal_approx(jog_start):
				segments.append({"from": current, "to": jog_start, "gap": gap})
			if not jog_start.is_equal_approx(jog_end):
				segments.append({"from": jog_start, "to": jog_end, "gap": gap})
			if not jog_end.is_equal_approx(target):
				segments.append({"from": jog_end, "to": target, "gap": gap})
			current = target
			continue
		if _same(current.x, target.x) or _same(current.y, target.y):
			segments.append({"from": current, "to": target, "gap": gap})
		else:
			# 末段用「先竖后横」，保证水平进入输入端口；其余段先横后竖，水平离开输出端口。
			var corner: Vector2
			if last_pair:
				corner = Vector2(current.x, target.y)
			else:
				corner = Vector2(target.x, current.y)
			if not current.is_equal_approx(corner):
				segments.append({"from": current, "to": corner, "gap": gap})
			segments.append({"from": corner, "to": target, "gap": gap})
		current = target
	return segments


## 末段起点若会与上一段竖线反向重合（上去再下来），判定为「折返」。
## 只在上一段是竖线且目标 y 位于来向的另一侧时成立，此时直接「先竖后横」会重复描线。
static func _last_segment_reverses(segments: Array, current: Vector2, target: Vector2) -> bool:
	if segments.is_empty():
		return false
	var previous_from: Vector2 = segments[segments.size() - 1]["from"]
	if not _same(previous_from.x, current.x):
		return false
	var arrive: float = signf(current.y - previous_from.y)
	var leave: float = signf(target.y - current.y)
	return arrive != 0.0 and leave != 0.0 and arrive * leave < 0.0


## 折返段另起竖线的 x。
## 对齐（≈）时：v1 所有输入端口都在元件左侧（component_view.gd:224-231），
## 安全让格侧恒为 target_x - GRID_SIZE，与来源在左/右无关（T-028 返工 2）。
## 非对齐时取区间中点；太窄时朝来源侧让 1px。
static func _step_x(current_x: float, target_x: float, source_x: float) -> float:
	if _same(current_x, target_x):
		return target_x - float(GRID_SIZE)
	var middle: float = round((current_x + target_x) * 0.5)
	if not _same(middle, current_x) and not _same(middle, target_x):
		return middle
	var source_side: float = signf(source_x - current_x)
	if source_side == 0.0:
		source_side = signf(target_x - current_x)
	return current_x + source_side


## 单个弯折点与输入端口 x 对齐（允许 ±1px）、且位于来向另一侧（会折返）时，需要绕行。
static func _needs_aligned_detour(from_point: Vector2, waypoint: Vector2, to_point: Vector2) -> bool:
	if absf(waypoint.x - to_point.x) > 1.0:
		return false
	if _same(waypoint.y, to_point.y):
		return false
	# 来向是横线（同一 y）时不会折返，按普通路由处理。
	if _same(from_point.y, waypoint.y):
		return false
	var arrive: float = signf(waypoint.y - from_point.y)
	var leave: float = signf(to_point.y - waypoint.y)
	return arrive * leave < 0.0


## 干净绕行：越过弯折点后从输入端口安全侧（左侧）折回，落点不进入元件。
## 形状：from → 上行（在来源与端口之间）→ 横到弯折点 x → 下/上到弯折点
##       → 回让格 x（target_x - GRID_SIZE）→ 下/上到端口 y → 水平进端口。
## 前提：v1 所有输入端口都在元件左侧（component_view.gd:224-231），所以安全侧恒为左；
## 上行竖线放在来源与端口之间，避免入口/出口横段重叠（T-028 返工 2 镜像修正）。
static func _aligned_waypoint_detour(from_point: Vector2, waypoint: Vector2, to_point: Vector2) -> Array:
	var descent_x: float = _step_x(to_point.x, to_point.x, from_point.x)
	var source_right: bool = from_point.x > to_point.x
	var ascent_x: float = 0.0
	if source_right:
		# 来源在右：上行放在来源与端口之间，下行在端口左侧，两段横线不重叠。
		ascent_x = round((from_point.x + to_point.x) * 0.5)
	else:
		ascent_x = round((from_point.x + descent_x) * 0.5)
	if _same(ascent_x, from_point.x):
		ascent_x = from_point.x + signf(from_point.x - to_point.x)
	if _same(ascent_x, descent_x):
		ascent_x = (from_point.x + descent_x) * 0.5
	var detour_y: float = waypoint.y + signf(waypoint.y - to_point.y) * float(GRID_SIZE)
	var points: Array = [
		from_point,
		Vector2(ascent_x, from_point.y),
		Vector2(ascent_x, detour_y),
		Vector2(waypoint.x, detour_y),
		waypoint,
		Vector2(descent_x, waypoint.y),
		Vector2(descent_x, to_point.y),
		to_point,
	]
	var segments: Array = []
	for index in range(1, points.size()):
		var segment_from: Vector2 = points[index - 1]
		var segment_to: Vector2 = points[index]
		if segment_from.is_equal_approx(segment_to):
			continue
		# 到弯折点为止属于 from→waypoint 区间（gap 0），之后属于 waypoint→to（gap 1）。
		var gap: int = 0 if index <= 4 else 1
		segments.append({"from": segment_from, "to": segment_to, "gap": gap})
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


## 判定坐标落在闭区间（距端点 ≥ HOP_MARGIN，含恰好 12px；AC-002-8「≥12px」）。
## 线段太短（2×HOP_MARGIN 不足）时 low > high，自然不画桥。
static func _within(value: float, end_a: float, end_b: float) -> bool:
	var low: float = minf(end_a, end_b) + HOP_MARGIN
	var high: float = maxf(end_a, end_b) - HOP_MARGIN
	return value >= low and value <= high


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
