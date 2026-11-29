class_name ComponentDef
extends RefCounted

## 元件类型定义（03-design §2.1）：显示名、输入/输出端口表、是否保存状态。
## 定义是只读数据；实例化后的具体元件由 CircuitGraph 保存。

const PortScript = preload("res://scripts/core/port.gd")

var type: String = ""
var display_name: String = ""
var input_ports: Array = []
var output_ports: Array = []
## 仅 input_switch 需要把开关状态写入存档；逻辑门/灯的状态由求值产生，不持久化。
var stateful: bool = false


func _init(
	component_type: String = "",
	component_display_name: String = "",
	inputs: Array = [],
	outputs: Array = [],
	is_stateful: bool = false
) -> void:
	type = component_type
	display_name = component_display_name
	input_ports = inputs.duplicate()
	output_ports = outputs.duplicate()
	stateful = is_stateful


func has_port(port_name: String) -> bool:
	return input_ports.has(port_name) or output_ports.has(port_name)


func has_input_port(port_name: String) -> bool:
	return input_ports.has(port_name)


func has_output_port(port_name: String) -> bool:
	return output_ports.has(port_name)


## 按名称返回 Port（含方向）；未知端口返回 null。
func find_port(port_name: String) -> Variant:
	if input_ports.has(port_name):
		return PortScript.new(port_name, PortScript.Direction.INPUT, port_name)
	if output_ports.has(port_name):
		return PortScript.new(port_name, PortScript.Direction.OUTPUT, port_name)
	return null


func get_input_port_defs() -> Array:
	var ports: Array = []
	for port_name in input_ports:
		ports.append(PortScript.new(port_name, PortScript.Direction.INPUT, port_name))
	return ports


func get_output_port_defs() -> Array:
	var ports: Array = []
	for port_name in output_ports:
		ports.append(PortScript.new(port_name, PortScript.Direction.OUTPUT, port_name))
	return ports
