class_name Wire
extends RefCounted

## 导线数据：两端各指向「元件 + 端口」（03-design §2.2 wires[]）。
## 方向合法性、单输入端口约束与 id 唯一性由 CircuitGraph 校验。
## waypoints（T-025 / T-028 / AC-002-12、AC-002-15）：玩家拖拽出的弯折点，
## 整数像素坐标（不强制 32px 网格，见 03-design §2.2）；空数组表示默认三段路由。

var id: String = ""
var from_component: String = ""
var from_port: String = ""
var to_component: String = ""
var to_port: String = ""
var waypoints: Array[Vector2i] = []


func _init(
	wire_id: String = "",
	from_component_id: String = "",
	from_port_name: String = "",
	to_component_id: String = "",
	to_port_name: String = ""
) -> void:
	id = wire_id
	from_component = from_component_id
	from_port = from_port_name
	to_component = to_component_id
	to_port = to_port_name


## 返回独立副本。CircuitGraph 对外的导线访问一律返回副本，
## 外部修改副本不会影响内部图（写操作只能经 CircuitGraph 的公开方法）。
func duplicate() -> Wire:
	var copy: Wire = get_script().new(id, from_component, from_port, to_component, to_port)
	copy.waypoints.assign(waypoints)
	return copy


func to_dict() -> Dictionary:
	var waypoint_dicts: Array = []
	for waypoint in waypoints:
		waypoint_dicts.append({"x": waypoint.x, "y": waypoint.y})
	return {
		"id": id,
		"from": {"component": from_component, "port": from_port},
		"to": {"component": to_component, "port": to_port},
		"waypoints": waypoint_dicts,
	}


func connects_input(component_id: String, port_name: String) -> bool:
	return to_component == component_id and to_port == port_name
