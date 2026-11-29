class_name ComponentRegistry
extends RefCounted

## 元件类型注册表（03-design §2.1）：白名单 + 按 type 取定义。
## 未知类型一律返回 null，由调用方拒绝并给出类型名。

const ComponentDefScript = preload("res://scripts/core/component_def.gd")

const INPUT_SWITCH: String = "input_switch"
const OUTPUT_LAMP: String = "output_lamp"
const AND_GATE: String = "and_gate"
const OR_GATE: String = "or_gate"
const NOT_GATE: String = "not_gate"
const XOR_GATE: String = "xor_gate"

static var _definitions: Dictionary = {}


static func _defs() -> Dictionary:
	if _definitions.is_empty():
		_definitions = {
			INPUT_SWITCH: ComponentDefScript.new(INPUT_SWITCH, "输入开关", [], ["out"], true),
			OUTPUT_LAMP: ComponentDefScript.new(OUTPUT_LAMP, "输出灯", ["in"], [], false),
			AND_GATE: ComponentDefScript.new(AND_GATE, "与", ["a", "b"], ["out"], false),
			OR_GATE: ComponentDefScript.new(OR_GATE, "或", ["a", "b"], ["out"], false),
			NOT_GATE: ComponentDefScript.new(NOT_GATE, "非", ["a"], ["out"], false),
			XOR_GATE: ComponentDefScript.new(XOR_GATE, "异或", ["a", "b"], ["out"], false),
		}
	return _definitions


## 未知类型返回 null。
static func get_def(component_type: String) -> Variant:
	return _defs().get(component_type, null)


static func is_known_type(component_type: String) -> bool:
	return _defs().has(component_type)


## 全部合法类型名，按字母序返回，便于确定性遍历。
static func get_all_types() -> Array:
	var types: Array = _defs().keys()
	types.sort()
	return types


static func get_display_name(component_type: String) -> String:
	var definition: Variant = get_def(component_type)
	return definition.display_name if definition != null else ""
