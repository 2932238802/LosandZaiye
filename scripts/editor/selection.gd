class_name CanvasSelection
extends RefCounted

## 画布选中状态（T-005 / R-002 / AC-002-3）。
## 只记录「当前选中的是元件还是导线」，不持有模型或视图；删除时由画布翻译成模型操作。

enum Kind {
	NONE,
	COMPONENT,
	WIRE,
}

var _kind: int = Kind.NONE
var _id: String = ""


func clear() -> void:
	_kind = Kind.NONE
	_id = ""


func select_component(component_id: String) -> void:
	_kind = Kind.COMPONENT
	_id = component_id


func select_wire(wire_id: String) -> void:
	_kind = Kind.WIRE
	_id = wire_id


func is_empty() -> bool:
	return _kind == Kind.NONE


func is_component() -> bool:
	return _kind == Kind.COMPONENT


func is_wire() -> bool:
	return _kind == Kind.WIRE


func get_kind() -> int:
	return _kind


func get_id() -> String:
	return _id


func has_id(candidate: String) -> bool:
	return _kind != Kind.NONE and _id == candidate


func kind_name() -> String:
	match _kind:
		Kind.COMPONENT:
			return "component"
		Kind.WIRE:
			return "wire"
		_:
			return "none"
