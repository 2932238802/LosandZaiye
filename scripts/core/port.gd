class_name Port
extends RefCounted

## 端口数据：名称与方向（03-design §2.1）。
## 仅描述「端口是什么」，不承载电平值；求值结果由 CircuitEvaluator 负责（T-003）。

enum Direction {
	INPUT,
	OUTPUT,
}

var id: String = ""
var direction: int = Direction.INPUT
var display_name: String = ""


func _init(port_id: String = "", port_direction: int = Direction.INPUT, port_display_name: String = "") -> void:
	id = port_id
	direction = port_direction
	display_name = port_display_name if port_display_name != "" else port_id


func is_input() -> bool:
	return direction == Direction.INPUT


func is_output() -> bool:
	return direction == Direction.OUTPUT


func direction_name() -> String:
	return "input" if is_input() else "output"
