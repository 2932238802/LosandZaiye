extends "res://tests/test_case.gd"

## T-002 核心数据模型测试：六类元件建图、序列化 round-trip、非法输入拒绝。
## 覆盖 AC-001-5（单输入端口）、AC-004-4（schema_version）、AC-004-6（名称限制）的数据层部分。
## T-016：导线访问返回副本，外部修改不影响内部图，拓扑只能经 CircuitGraph API 改变。

const CircuitGraphScript = preload("res://scripts/core/circuit_graph.gd")
const ComponentRegistryScript = preload("res://scripts/core/component_registry.gd")
const CodecScript = preload("res://scripts/persistence/codec.gd")

const SAMPLE_CREATED: String = "2026-11-29T12:00:00Z"
const SAMPLE_UPDATED: String = "2026-11-29T12:05:00Z"


func test_six_component_types_round_trip() -> void:
	var graph = CircuitGraphScript.new("c-1", "我的第一个电路", "作者")
	assert_eq(graph.add_component("sw1", "input_switch", Vector2i(2, 3), 0, true), "", "添加开关")
	assert_eq(graph.add_component("and1", "and_gate", Vector2i(4, 3)), "", "添加与门")
	assert_eq(graph.add_component("or1", "or_gate", Vector2i(6, 3)), "", "添加或门")
	assert_eq(graph.add_component("not1", "not_gate", Vector2i(6, 5)), "", "添加非门")
	assert_eq(graph.add_component("xor1", "xor_gate", Vector2i(8, 5)), "", "添加异或门")
	assert_eq(graph.add_component("lamp1", "output_lamp", Vector2i(10, 3)), "", "添加输出灯")

	assert_eq(graph.connect_ports("sw1", "out", "and1", "a")["ok"], true, "连接开关到与门")
	assert_eq(graph.connect_ports("and1", "out", "or1", "a")["ok"], true, "连接与门到或门")
	assert_eq(graph.connect_ports("or1", "out", "lamp1", "in")["ok"], true, "连接或门到灯")

	assert_eq(ComponentRegistryScript.get_all_types(), ["and_gate", "input_switch", "not_gate", "or_gate", "output_lamp", "xor_gate"], "六类元件白名单")

	var document: Dictionary = graph.to_dict()
	assert_eq(document["schema_version"], 1, "schema_version = 1")
	assert_eq(document["kind"], "circuit", "kind = circuit")

	# 走真实 JSON 文本，覆盖 JSON 数字被解析为 float 的路径。
	var parsed: Variant = JSON.parse_string(JSON.stringify(document))
	assert_true(parsed != null, "to_dict 结果可被 JSON 解析")
	var restored = CircuitGraphScript.new()
	var error: String = restored.from_dict(parsed)
	assert_eq(error, "", "反序列化成功")
	assert_eq(restored.get_component_count(), 6, "元件数一致")
	assert_eq(restored.get_wire_count(), 3, "导线数一致")
	assert_eq(JSON.stringify(restored.to_dict()), JSON.stringify(graph.to_dict()), "to_dict/from_dict round-trip 相等")

	var switch_data: Dictionary = restored.get_component("sw1")
	assert_eq(switch_data["state"], true, "开关状态保留")
	assert_eq(switch_data["pos"], Vector2i(2, 3), "网格整数坐标保留")
	var restored_wires: Array = restored.get_wires()
	assert_eq(restored_wires[0].from_component, "sw1", "导线按 id 排序：w1 起点")
	assert_eq(restored_wires[2].to_component, "lamp1", "导线按 id 排序：w3 终点")
	done()


func test_unknown_component_type_rejected() -> void:
	var graph = CircuitGraphScript.new()
	assert_eq(graph.add_component("keep", "input_switch", Vector2i.ZERO), "", "先放入一个合法元件")

	var document: Dictionary = _base_document([
		{"id": "x1", "type": "magic_gate", "pos": {"x": 0, "y": 0}},
	], [])
	var error: String = graph.from_dict(document)
	assert_true(error.contains("magic_gate"), "错误信息应指出未知类型名")
	assert_true(error.contains("未知元件类型"), "错误信息应说明拒绝原因")
	assert_eq(graph.get_component_count(), 1, "失败不污染当前图")
	assert_true(graph.has_component("keep"), "原有元件保留")
	done()


func test_high_schema_version_rejected() -> void:
	var document: Dictionary = _base_document([], [])
	document["schema_version"] = 2
	var graph = CircuitGraphScript.new()
	var error: String = graph.from_dict(document)
	assert_true(error.contains("高于当前支持版本"), "高版本必须拒绝")
	assert_true(error.contains("2"), "错误信息包含实际版本号")
	done()


func test_missing_or_wrong_typed_fields_rejected() -> void:
	var graph = CircuitGraphScript.new()

	var missing: Dictionary = _base_document([], [])
	missing.erase("components")
	assert_true(graph.from_dict(missing).contains("components"), "缺 components 被拒绝")

	var wrong_version: Dictionary = _base_document([], [])
	wrong_version["schema_version"] = "1"
	assert_true(graph.from_dict(wrong_version).contains("整数"), "schema_version 非整数被拒绝")

	var fractional_pos: Dictionary = _base_document([
		{"id": "lamp1", "type": "output_lamp", "pos": {"x": 1.5, "y": 0}},
	], [])
	assert_true(graph.from_dict(fractional_pos).contains("整数"), "非整数网格坐标被拒绝")

	var wrong_state: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}, "state": "on"},
	], [])
	assert_true(graph.from_dict(wrong_state).contains("布尔值"), "state 类型错误被拒绝")
	done()


func test_duplicate_input_connection_rejected() -> void:
	var graph = CircuitGraphScript.new()
	assert_eq(graph.add_component("sw1", "input_switch", Vector2i(0, 0)), "", "添加开关 1")
	assert_eq(graph.add_component("sw2", "input_switch", Vector2i(0, 1)), "", "添加开关 2")
	assert_eq(graph.add_component("lamp1", "output_lamp", Vector2i(2, 0)), "", "添加灯")

	var first: Dictionary = graph.connect_ports("sw1", "out", "lamp1", "in")
	assert_eq(first["ok"], true, "第一条入线成功")
	var second: Dictionary = graph.connect_ports("sw2", "out", "lamp1", "in")
	assert_eq(second["ok"], false, "同一输入端口第二条入线被拒绝")
	assert_true(second["error"].contains("lamp1.in"), "错误信息指出冲突端口")
	assert_eq(graph.get_wire_count(), 1, "不出现双线叠加")

	var document: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}},
		{"id": "sw2", "type": "input_switch", "pos": {"x": 0, "y": 1}},
		{"id": "lamp1", "type": "output_lamp", "pos": {"x": 2, "y": 0}},
	], [
		{"id": "w1", "from": {"component": "sw1", "port": "out"}, "to": {"component": "lamp1", "port": "in"}},
		{"id": "w2", "from": {"component": "sw2", "port": "out"}, "to": {"component": "lamp1", "port": "in"}},
	])
	var error: String = CircuitGraphScript.new().from_dict(document)
	assert_true(error.contains("已有入线"), "反序列化拒绝重复入线")
	done()


func test_invalid_direction_and_unknown_port_rejected() -> void:
	var graph = CircuitGraphScript.new()
	graph.add_component("sw1", "input_switch", Vector2i(0, 0))
	graph.add_component("sw2", "input_switch", Vector2i(0, 1))
	graph.add_component("and1", "and_gate", Vector2i(2, 0))
	graph.add_component("lamp1", "output_lamp", Vector2i(4, 0))

	var input_as_source: Dictionary = graph.connect_ports("lamp1", "in", "and1", "a")
	assert_eq(input_as_source["ok"], false, "输入端口不能作为出线起点")
	assert_true(input_as_source["error"].contains("输入端口"), "错误信息说明端口方向")

	var output_as_target: Dictionary = graph.connect_ports("sw1", "out", "sw2", "out")
	assert_eq(output_as_target["ok"], false, "输出端口不能作为入线终点")
	assert_true(output_as_target["error"].contains("输出端口"), "错误信息说明端口方向")

	var unknown_port: Dictionary = graph.connect_ports("sw1", "out", "and1", "c")
	assert_eq(unknown_port["ok"], false, "未知端口被拒绝")
	assert_true(unknown_port["error"].contains("未知端口"), "错误信息指出未知端口")

	var document: Dictionary = _base_document([
		{"id": "and1", "type": "and_gate", "pos": {"x": 2, "y": 0}},
		{"id": "lamp1", "type": "output_lamp", "pos": {"x": 4, "y": 0}},
	], [
		{"id": "w1", "from": {"component": "lamp1", "port": "in"}, "to": {"component": "and1", "port": "a"}},
	])
	var error: String = CircuitGraphScript.new().from_dict(document)
	assert_true(error.contains("方向错误"), "反序列化拒绝输入→输入")
	done()


func test_duplicate_ids_rejected() -> void:
	var graph = CircuitGraphScript.new()
	assert_eq(graph.add_component("dup", "input_switch", Vector2i.ZERO), "", "首次添加成功")
	assert_true(graph.add_component("dup", "output_lamp", Vector2i.ONE).contains("重复"), "重复元件 id 被拒绝")

	var duplicate_components: Dictionary = _base_document([
		{"id": "dup", "type": "input_switch", "pos": {"x": 0, "y": 0}},
		{"id": "dup", "type": "output_lamp", "pos": {"x": 1, "y": 0}},
	], [])
	assert_true(graph.from_dict(duplicate_components).contains("元件 id 重复"), "反序列化拒绝重复元件 id")

	var duplicate_wires: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}},
		{"id": "and1", "type": "and_gate", "pos": {"x": 2, "y": 0}},
	], [
		{"id": "w1", "from": {"component": "sw1", "port": "out"}, "to": {"component": "and1", "port": "a"}},
		{"id": "w1", "from": {"component": "sw1", "port": "out"}, "to": {"component": "and1", "port": "b"}},
	])
	assert_true(graph.from_dict(duplicate_wires).contains("导线 id 重复"), "反序列化拒绝重复导线 id")
	done()


func test_name_and_author_limits_rejected() -> void:
	var graph = CircuitGraphScript.new()
	var long_name: String = "a".repeat(CircuitGraphScript.NAME_MAX_LENGTH + 1)
	var error: String = graph.set_name(long_name)
	assert_true(error.contains("最大长度"), "超长名称被拒绝")
	assert_eq(graph.name, "", "超长名称未写入")

	error = graph.set_name("bad/name")
	assert_true(error.contains("非法字符"), "含非法字符的名称被拒绝")

	error = graph.set_name("bad\nname")
	assert_true(error.contains("控制字符"), "含控制字符的名称被拒绝")

	var max_length_name: String = "a".repeat(CircuitGraphScript.NAME_MAX_LENGTH)
	assert_eq(graph.set_name(max_length_name), "", "最大长度边界可接受")

	var long_author: String = "x".repeat(CircuitGraphScript.AUTHOR_MAX_LENGTH + 1)
	assert_true(graph.set_author(long_author).contains("最大长度"), "超长作者名被拒绝")
	assert_true(graph.set_author("bad|author").contains("非法字符"), "作者名非法字符被拒绝")

	var document: Dictionary = _base_document([], [])
	document["name"] = long_name
	assert_true(CircuitGraphScript.new().from_dict(document).contains("最大长度"), "反序列化拒绝超长名称")
	done()


func test_dangling_ports_serialize_without_error() -> void:
	var graph = CircuitGraphScript.new()
	assert_eq(graph.add_component("sw1", "input_switch", Vector2i(0, 0)), "", "添加悬空输出开关")
	assert_eq(graph.add_component("or1", "or_gate", Vector2i(1, 0)), "", "添加悬空输入与门")
	assert_eq(graph.add_component("lamp1", "output_lamp", Vector2i(3, 0)), "", "添加悬空输入灯")

	var document: Dictionary = graph.to_dict()
	var restored = CircuitGraphScript.new()
	var error: String = restored.from_dict(JSON.parse_string(JSON.stringify(document)))
	assert_eq(error, "", "悬空端口不报错")
	assert_eq(restored.get_component_count(), 3, "悬空元件全部保留")
	assert_eq(restored.get_wire_count(), 0, "没有导线")
	done()


func test_unknown_fields_ignored_for_forward_compat() -> void:
	var document: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 1, "y": 2}, "future_component": true},
	], [])
	document["future_top"] = {"x": 1}
	document["components"][0]["pos"]["z"] = 9

	var graph = CircuitGraphScript.new()
	assert_eq(graph.from_dict(document), "", "未知字段被忽略")
	assert_eq(graph.get_component("sw1")["state"], false, "省略 state 时默认为 false")
	assert_eq(graph.get_component("sw1")["pos"], Vector2i(1, 2), "忽略 pos 的未知子字段")
	done()


func test_connect_disconnect_and_cascade_remove() -> void:
	var graph = CircuitGraphScript.new()
	graph.add_component("sw1", "input_switch", Vector2i(0, 0))
	graph.add_component("lamp1", "output_lamp", Vector2i(2, 0))

	var result: Dictionary = graph.connect_ports("sw1", "out", "lamp1", "in")
	assert_eq(result["ok"], true, "连接成功")
	assert_eq(result["wire_id"], "w1", "自动生成导线 id")
	assert_true(graph.get_wire("w1") != null, "导线可查询")

	assert_eq(graph.disconnect_ports("sw1", "out", "lamp1", "in"), "", "断开成功")
	assert_eq(graph.get_wire_count(), 0, "断开后无导线")
	assert_true(graph.disconnect_ports("sw1", "out", "lamp1", "in") != "", "重复断开返回失败")

	graph.connect_ports("sw1", "out", "lamp1", "in")
	assert_eq(graph.remove_component("lamp1"), "", "删除元件成功")
	assert_eq(graph.get_wire_count(), 0, "删除元件级联删除关联导线")
	done()


func test_wire_access_returns_defensive_copies() -> void:
	var graph = CircuitGraphScript.new()
	graph.add_component("sw1", "input_switch", Vector2i(0, 0))
	graph.add_component("lamp1", "output_lamp", Vector2i(2, 0))
	assert_eq(graph.connect_ports("sw1", "out", "lamp1", "in")["ok"], true, "先建立一条导线")

	var wire = graph.get_wire("w1")
	assert_true(wire != null, "导线可查询")
	assert_eq(wire.from_component, "sw1", "副本保留原起点")
	wire.from_component = "hacked"
	wire.from_port = "hacked"
	wire.to_component = "hacked"
	wire.to_port = "hacked"
	assert_eq(graph.get_wire("w1").from_component, "sw1", "修改副本不影响内部图起点")
	assert_eq(graph.get_wire("w1").from_port, "out", "修改副本不影响内部图起点端口")
	assert_eq(graph.get_wire("w1").to_component, "lamp1", "修改副本不影响内部图终点")
	assert_eq(graph.get_wire("w1").to_port, "in", "修改副本不影响内部图终点端口")

	var wires: Array = graph.get_wires()
	assert_eq(wires.size(), 1, "导线列表包含一条")
	wires[0].to_component = "hacked"
	assert_eq(graph.get_wire("w1").to_component, "lamp1", "修改 get_wires 返回值不影响内部图")
	assert_true(graph.get_wire("w1") != graph.get_wire("w1"), "每次查询返回新的副本对象")
	assert_true(graph.get_wire("missing") == null, "未知导线返回 null")
	done()


func test_wire_topology_only_mutable_through_graph_api() -> void:
	var graph = CircuitGraphScript.new()
	graph.add_component("sw1", "input_switch", Vector2i(0, 0))
	graph.add_component("sw2", "input_switch", Vector2i(0, 1))
	graph.add_component("lamp1", "output_lamp", Vector2i(2, 0))
	assert_eq(graph.connect_ports("sw1", "out", "lamp1", "in")["ok"], true, "第一条入线成功")

	# 用返回副本伪造拓扑：既不能替换内部导线，也不能绕过单输入端口校验。
	var forged = graph.get_wire("w1")
	forged.to_component = "hacked"
	forged.to_port = "hacked"
	var second: Dictionary = graph.connect_ports("sw2", "out", "lamp1", "in")
	assert_eq(second["ok"], false, "副本伪造后单输入端口校验仍然生效")
	assert_eq(graph.get_wire_count(), 1, "内部导线数不变")
	assert_true(graph.has_wire("w1"), "原导线仍在")

	# 公开 API 不提供「整根 Wire 直接写入」入口，绕过 connect_ports 的写路径不存在。
	assert_false(graph.has_method("add_wire"), "不存在 add_wire(Wire) 写入入口")
	assert_false(graph.has_method("set_wire"), "不存在 set_wire(Wire) 写入入口")
	assert_false(graph.has_method("set_wires"), "不存在 set_wires(Array) 写入入口")
	done()


func test_move_and_switch_state_api() -> void:
	var graph = CircuitGraphScript.new("c-move", "移动与开关", "tester")
	assert_eq(graph.add_component("sw1", "input_switch", Vector2i(2, 3), 0, false), "", "添加开关")
	assert_eq(graph.add_component("lamp1", "output_lamp", Vector2i(8, 3)), "", "添加灯")
	assert_eq(graph.connect_ports("sw1", "out", "lamp1", "in")["ok"], true, "连接开关到灯")

	# 移动元件：只改位置，导线拓扑不变。
	assert_eq(graph.move_component("sw1", Vector2i(4, 6)), "", "移动开关成功")
	assert_eq(graph.get_component("sw1")["pos"], Vector2i(4, 6), "位置已更新")
	assert_eq(graph.get_wire_count(), 1, "移动不影响导线")
	assert_eq(graph.move_component("missing", Vector2i(1, 1)), "元件不存在：missing", "移动不存在的元件失败")
	assert_true(graph.move_component("sw1", Vector2(1.5, 2.0)) != "", "非整数网格坐标被拒绝")

	# 开关状态：只有 stateful 元件可设置；非法参数与不存在元件返回 false。
	assert_true(graph.set_component_state("sw1", true), "设置开关为开")
	assert_eq(graph.get_component("sw1")["state"], true, "状态写入模型")
	assert_true(graph.set_component_state("sw1", false), "设置开关为关")
	assert_eq(graph.get_component("sw1")["state"], false, "状态再次写入")
	assert_false(graph.set_component_state("lamp1", true), "非 stateful 元件拒绝设置状态")
	assert_false(graph.set_component_state("missing", true), "不存在的元件返回 false")
	assert_false(graph.set_component_state("sw1", 1), "非布尔状态值被拒绝")
	done()


## T-025 / AC-002-12：waypoints 数据模型、校验、旧数据兼容与作品码保留。
func test_wire_waypoints_round_trip_and_validation() -> void:
	var graph = CircuitGraphScript.new("c-wp", "弯折点电路", "tester")
	assert_eq(graph.add_component("sw1", "input_switch", Vector2i(0, 0)), "", "添加开关")
	assert_eq(graph.add_component("lamp1", "output_lamp", Vector2i(2, 1)), "", "添加灯")
	assert_eq(graph.connect_ports("sw1", "out", "lamp1", "in")["ok"], true, "连接开关到灯")
	assert_eq(graph.set_wire_waypoints("w1", [Vector2i(5, 4), Vector2i(5, 8)]), "", "设置弯折点成功")
	var wps: Array = graph.get_wire("w1").waypoints
	assert_eq(wps.size(), 2, "模型保留两个弯折点")
	assert_eq(wps[0], Vector2i(5, 4), "弯折点 1 为网格坐标")

	var document: Dictionary = graph.to_dict()
	var wire_dict: Dictionary = document["wires"][0]
	var serialized: Array = wire_dict["waypoints"]
	assert_eq(serialized.size(), 2, "to_dict 输出 waypoints")
	assert_eq(serialized[0], {"x": 5, "y": 4}, "弯折点序列化为 {x,y}")

	var restored = CircuitGraphScript.new()
	assert_eq(restored.from_dict(JSON.parse_string(JSON.stringify(document))), "", "含 waypoints 可反序列化")
	var restored_wps: Array = restored.get_wire("w1").waypoints
	assert_eq(restored_wps[0], Vector2i(5, 4), "JSON float 被还原为整数网格坐标")
	assert_eq(restored_wps[1], Vector2i(5, 8), "第二个弯折点保留")

	# 旧数据没有 waypoints 字段仍可读，等价于空数组。
	var legacy: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}},
		{"id": "lamp1", "type": "output_lamp", "pos": {"x": 2, "y": 0}},
	], [
		{"id": "w1", "from": {"component": "sw1", "port": "out"}, "to": {"component": "lamp1", "port": "in"}},
	])
	var legacy_graph = CircuitGraphScript.new()
	assert_eq(legacy_graph.from_dict(legacy), "", "旧数据（无 waypoints）可读取")
	assert_eq(legacy_graph.get_wire("w1").waypoints.size(), 0, "缺失 waypoints 默认为空数组")

	# 非法弯折点被拒绝，且不修改原导线。
	assert_true(graph.set_wire_waypoints("w1", [Vector2(1.5, 2.0)]) != "", "非整数弯折点被拒绝")
	assert_eq(graph.get_wire("w1").waypoints.size(), 2, "拒绝后原弯折点不变")
	var fractional: Dictionary = document.duplicate(true)
	fractional["wires"][0]["waypoints"] = [{"x": 1.5, "y": 0}]
	assert_true(CircuitGraphScript.new().from_dict(fractional).contains("整数"), "反序列化拒绝非整数弯折点")
	var wrong_shape: Dictionary = document.duplicate(true)
	wrong_shape["wires"][0]["waypoints"] = [{"x": 1}]
	assert_true(CircuitGraphScript.new().from_dict(wrong_shape).contains("waypoints"), "反序列化拒绝缺 y 的弯折点")
	var wrong_type: Dictionary = document.duplicate(true)
	wrong_type["wires"][0]["waypoints"] = "nope"
	assert_true(CircuitGraphScript.new().from_dict(wrong_type).contains("数组"), "waypoints 非数组被拒绝")
	done()


## T-025：作品码（codec）保留 waypoints。
func test_wire_waypoints_codec_round_trip() -> void:
	var graph = CircuitGraphScript.new("c-wp-code", "作品码弯折点", "tester")
	graph.add_component("sw1", "input_switch", Vector2i(0, 0))
	graph.add_component("lamp1", "output_lamp", Vector2i(2, 1))
	graph.connect_ports("sw1", "out", "lamp1", "in")
	assert_eq(graph.set_wire_waypoints("w1", [Vector2i(4, 3)]), "", "设置作品码测试弯折点")

	var encoded: Dictionary = CodecScript.encode_doc(graph)
	assert_true(bool(encoded["ok"]), "含 waypoints 可生成作品码")
	var decoded: Dictionary = CodecScript.decode_doc(encoded["code"])
	assert_true(bool(decoded["ok"]), "含 waypoints 作品码可解码")
	var decoded_wps: Array = decoded["doc"].get_wire("w1").waypoints
	assert_eq(decoded_wps.size(), 1, "作品码保留弯折点数量")
	assert_eq(decoded_wps[0], Vector2i(4, 3), "作品码保留弯折点坐标")
	done()


## T-035 / AC-004-7、AC-002-19：元件备注与旋转的数据层、序列化与旧档兼容。
func test_component_note_and_rotation_round_trip() -> void:
	var graph = CircuitGraphScript.new("c-note", "备注与旋转", "tester")
	assert_eq(graph.add_component("sw1", "input_switch", Vector2i(0, 0)), "", "添加开关")
	assert_eq(graph.get_component("sw1")["note"], "", "备注默认空")
	assert_eq(graph.get_component("sw1")["rotation"], 0, "旋转默认 0")
	var add_graph = CircuitGraphScript.new()
	assert_true(
		add_graph.add_component("bad", "input_switch", Vector2i(1, 0), 45).contains("0/90/180/270"),
		"add_component 拒绝非四态 rotation"
	)
	assert_eq(add_graph.add_component("rot", "input_switch", Vector2i(1, 0), 90), "", "add_component 接受四态 rotation")
	assert_eq(int(add_graph.get_component("rot")["rotation"]), 90, "add_component 写入 rotation")

	assert_eq(graph.set_component_note("sw1", "主开关"), "", "写入备注成功")
	assert_eq(graph.get_component("sw1")["note"], "主开关", "备注写入模型")
	assert_true(
		graph.set_component_note("sw1", "a".repeat(CircuitGraphScript.NOTE_MAX_LENGTH + 1)).contains("最大长度"),
		"超长备注被拒绝"
	)
	assert_eq(graph.get_component("sw1")["note"], "主开关", "拒绝后原备注不变")
	assert_true(graph.set_component_note("sw1", "bad\nnote").contains("控制字符"), "备注拒绝控制字符")
	assert_true(graph.set_component_note("missing", "x").contains("元件不存在"), "不存在的元件返回原因")
	assert_eq(
		graph.set_component_note("sw1", "a".repeat(CircuitGraphScript.NOTE_MAX_LENGTH)),
		"",
		"最大长度边界可接受"
	)

	assert_eq(graph.set_component_rotation("sw1", 90), "", "设置旋转 90")
	assert_eq(graph.get_component("sw1")["rotation"], 90, "旋转写入模型")
	assert_true(graph.set_component_rotation("sw1", 45).contains("0/90/180/270"), "非法旋转被拒绝")
	assert_eq(graph.get_component("sw1")["rotation"], 90, "非法旋转不改原值")
	assert_true(graph.set_component_rotation("missing", 90).contains("元件不存在"), "旋转不存在的元件失败")

	var document: Dictionary = graph.to_dict()
	assert_eq(document["components"][0]["rotation"], 90, "to_dict 输出 rotation")
	assert_eq(document["components"][0]["note"], "a".repeat(CircuitGraphScript.NOTE_MAX_LENGTH), "to_dict 输出 note")
	var restored = CircuitGraphScript.new()
	assert_eq(restored.from_dict(JSON.parse_string(JSON.stringify(document))), "", "含备注/旋转可反序列化")
	assert_eq(
		restored.get_component("sw1")["note"],
		"a".repeat(CircuitGraphScript.NOTE_MAX_LENGTH),
		"备注 JSON round-trip"
	)
	assert_eq(restored.get_component("sw1")["rotation"], 90, "旋转 JSON round-trip")
	assert_eq(JSON.stringify(restored.to_dict()), JSON.stringify(document), "备注/旋转 round-trip 相等")

	# 旧存档无 note/rotation 字段：默认空与 0，不报错。
	var legacy: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}},
	], [])
	var legacy_graph = CircuitGraphScript.new()
	assert_eq(legacy_graph.from_dict(legacy), "", "旧档无 note/rotation 可读取")
	assert_eq(legacy_graph.get_component("sw1")["note"], "", "缺失 note 默认为空")
	assert_eq(legacy_graph.get_component("sw1")["rotation"], 0, "缺失 rotation 默认为 0")

	# 空备注是可选字段：不写入序列化，避免旧档无谓膨胀。
	var empty_graph = CircuitGraphScript.new()
	empty_graph.add_component("sw1", "input_switch", Vector2i(0, 0))
	assert_false(empty_graph.to_dict()["components"][0].has("note"), "空备注不写入可选字段")

	var wrong_note: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}, "note": 5},
	], [])
	assert_true(
		CircuitGraphScript.new().from_dict(wrong_note).contains("note 必须是字符串"),
		"反序列化拒绝非字符串备注"
	)
	var long_note: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}, "note": "a".repeat(41)},
	], [])
	assert_true(
		CircuitGraphScript.new().from_dict(long_note).contains("最大长度"),
		"反序列化拒绝超长备注"
	)
	var bad_rotation: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}, "rotation": 45},
	], [])
	assert_true(
		CircuitGraphScript.new().from_dict(bad_rotation).contains("0/90/180/270"),
		"反序列化拒绝非四态旋转"
	)
	done()


## T-035：作品码保留 note 与 rotation（AC-004-7 / AC-002-19）。
func test_component_note_and_rotation_codec_round_trip() -> void:
	var graph = CircuitGraphScript.new("c-note-code", "作品码备注", "tester")
	graph.add_component("sw1", "input_switch", Vector2i(0, 0))
	graph.add_component("lamp1", "output_lamp", Vector2i(2, 1))
	graph.connect_ports("sw1", "out", "lamp1", "in")
	assert_eq(graph.set_component_note("lamp1", "输出灯"), "", "写入备注")
	assert_eq(graph.set_component_rotation("lamp1", 270), "", "写入旋转")

	var encoded: Dictionary = CodecScript.encode_doc(graph)
	assert_true(bool(encoded["ok"]), "含备注/旋转可生成作品码")
	var decoded: Dictionary = CodecScript.decode_doc(encoded["code"])
	assert_true(bool(decoded["ok"]), "含备注/旋转作品码可解码")
	var lamp: Variant = decoded["doc"].get_component("lamp1")
	assert_eq(String(lamp["note"]), "输出灯", "作品码保留备注")
	assert_eq(int(lamp["rotation"]), 270, "作品码保留旋转")
	done()


## T-045 / AC-002-22：新建元件按类型生成 `CODE_n`，同类型序号 +1、删除不回收；label 优先。
func test_component_default_names_sequence_and_label_priority() -> void:
	var graph = CircuitGraphScript.new("c-name", "默认命名", "tester")
	assert_eq(graph.add_component("sw1", "input_switch", Vector2i(0, 0)), "", "放置开关 1")
	assert_eq(String(graph.get_component("sw1")["name"]), "SW_1", "首个开关 SW_1")
	assert_eq(graph.add_component("sw2", "input_switch", Vector2i(2, 0)), "", "放置开关 2")
	assert_eq(String(graph.get_component("sw2")["name"]), "SW_2", "第二个开关 SW_2")
	assert_eq(graph.add_component("and1", "and_gate", Vector2i(4, 0)), "", "放置与门 1")
	assert_eq(String(graph.get_component("and1")["name"]), "AND_1", "与门从 AND_1 起")
	assert_eq(graph.add_component("and2", "and_gate", Vector2i(6, 0)), "", "放置与门 2")
	assert_eq(String(graph.get_component("and2")["name"]), "AND_2", "第二个与门 AND_2")
	assert_eq(graph.add_component("lamp1", "output_lamp", Vector2i(8, 0)), "", "放置灯")
	assert_eq(String(graph.get_component("lamp1")["name"]), "LAMP_1", "灯 LAMP_1")
	assert_eq(graph.add_component("or1", "or_gate", Vector2i(10, 0)), "", "放置或门")
	assert_eq(String(graph.get_component("or1")["name"]), "OR_1", "或门 OR_1")
	assert_eq(graph.add_component("not1", "not_gate", Vector2i(12, 0)), "", "放置非门")
	assert_eq(String(graph.get_component("not1")["name"]), "NOT_1", "非门 NOT_1")
	assert_eq(graph.add_component("xor1", "xor_gate", Vector2i(14, 0)), "", "放置异或门")
	assert_eq(String(graph.get_component("xor1")["name"]), "XOR_1", "异或门 XOR_1")

	# 删除 SW_1 后不回收序号：新增开关取现存最大序号 +1。
	assert_eq(graph.remove_component("sw1"), "", "删除 SW_1")
	assert_eq(graph.add_component("sw3", "input_switch", Vector2i(0, 2)), "", "再放开关")
	assert_eq(String(graph.get_component("sw3")["name"]), "SW_3", "删除后不回收，得 SW_3")

	# 重名不自动改：允许两个元件同名。
	assert_eq(graph.set_component_name("sw2", "SW_3"), "", "允许重名")
	assert_eq(String(graph.get_component("sw2")["name"]), "SW_3", "重名写入成功")
	assert_eq(graph.add_component("sw4", "input_switch", Vector2i(2, 2)), "", "重名后再放开关")
	assert_eq(String(graph.get_component("sw4")["name"]), "SW_4", "序号只看最大数字，不因重名冲突")

	# 删除后新增：缓存保留最大序号，不回收（已覆盖 sw1 删除）。
	# 重命名后新增：把名称改成更大的 CODE_n 时抬升该类型缓存。
	assert_eq(graph.set_component_name("sw2", "SW_9"), "", "重命名为 SW_9")
	assert_eq(graph.add_component("sw5", "input_switch", Vector2i(4, 2)), "", "重命名后再放开关")
	assert_eq(String(graph.get_component("sw5")["name"]), "SW_10", "重命名 SW_9 后新增得 SW_10")

	# 跨类型重命名只抬升名称代码对应的类型：把与门改成 OR_7，不影响后续与门序号。
	assert_eq(graph.set_component_name("and1", "OR_7"), "", "把与门改名为 OR_7")
	assert_eq(graph.add_component("and3", "and_gate", Vector2i(6, 2)), "", "跨类型改名后再放与门")
	assert_eq(String(graph.get_component("and3")["name"]), "AND_3", "与门序号不受 OR_7 影响")
	assert_eq(graph.add_component("or2", "or_gate", Vector2i(8, 2)), "", "跨类型改名后放或门")
	assert_eq(String(graph.get_component("or2")["name"]), "OR_8", "OR_7 抬升或门序号到 OR_8")

	# 显式名称（如关卡 label / 导入）也抬升序号缓存。
	assert_eq(
		graph.add_component("sw6", "input_switch", Vector2i(10, 2), 0, false, "SW_20"),
		"",
		"显式名称 SW_20 可用"
	)
	assert_eq(graph.add_component("sw7", "input_switch", Vector2i(12, 2)), "", "显式名称后放开关")
	assert_eq(String(graph.get_component("sw7")["name"]), "SW_21", "显式 SW_20 后新增得 SW_21")

	# 溢出防护：21 位后缀视为普通自定义名，不进入序号缓存，不会产生负数默认名。
	var overflow_graph = CircuitGraphScript.new()
	assert_eq(overflow_graph.add_component("o1", "input_switch", Vector2i(0, 0)), "", "溢出用例添加开关")
	assert_eq(String(overflow_graph.get_component("o1")["name"]), "SW_1", "溢出用例初始 SW_1")
	assert_eq(
		overflow_graph.set_component_name("o1", "SW_" + "9".repeat(21)),
		"",
		"21 位后缀可作为自定义名"
	)
	assert_eq(overflow_graph.add_component("o2", "input_switch", Vector2i(2, 0)), "", "改名后再加开关")
	assert_eq(
		String(overflow_graph.get_component("o2")["name"]),
		"SW_2",
		"超长后缀不更新缓存，默认名仍为正数 SW_2"
	)

	# 上限饱和：SW_999999 后新增仍为 SW_999999，不回绕成 1000000/负数。
	var cap_graph = CircuitGraphScript.new()
	assert_eq(cap_graph.add_component("p1", "input_switch", Vector2i(0, 0)), "", "上限用例添加开关")
	assert_eq(cap_graph.set_component_name("p1", "SW_999999"), "", "改名为上限 SW_999999")
	assert_eq(cap_graph.add_component("p2", "input_switch", Vector2i(2, 0)), "", "上限后再加开关")
	assert_eq(String(cap_graph.get_component("p2")["name"]), "SW_999999", "序号 +1 饱和到上限")

	# 7 位后缀超出 6 位限制，同样视为自定义名。
	var seven_digit = CircuitGraphScript.new()
	assert_eq(seven_digit.add_component("q1", "input_switch", Vector2i(0, 0)), "", "7 位用例添加开关")
	assert_eq(seven_digit.set_component_name("q1", "SW_1000000"), "", "7 位后缀可作为自定义名")
	assert_eq(seven_digit.add_component("q2", "input_switch", Vector2i(2, 0)), "", "7 位后缀后加开关")
	assert_eq(String(seven_digit.get_component("q2")["name"]), "SW_2", "7 位后缀不更新缓存")

	var labeled = CircuitGraphScript.new()
	assert_eq(
		labeled.add_component("A", "input_switch", Vector2i(1, 1), 0, false, "A"),
		"",
		"显式名称（label）可用"
	)
	assert_eq(String(labeled.get_component("A")["name"]), "A", "label 优先生成名称 A")
	assert_eq(
		labeled.add_component("B", "input_switch", Vector2i(1, 4), 0, false, "B"),
		"",
		"第二个 label"
	)
	assert_eq(String(labeled.get_component("B")["name"]), "B", "label B 保留")
	done()


## T-045 / AC-004-8：名称长度/控制字符校验、空名合法、存档与作品码 round-trip、旧档兼容。
func test_component_name_validation_round_trip_and_legacy() -> void:
	var graph = CircuitGraphScript.new("c-name-rt", "名称持久化", "tester")
	assert_eq(graph.add_component("sw1", "input_switch", Vector2i(0, 0)), "", "添加开关")
	assert_eq(String(graph.get_component("sw1")["name"]), "SW_1", "默认名 SW_1")

	assert_eq(
		graph.set_component_name("sw1", "a".repeat(CircuitGraphScript.COMPONENT_NAME_MAX_LENGTH)),
		"",
		"最大长度边界可接受"
	)
	assert_true(
		graph.set_component_name(
			"sw1", "a".repeat(CircuitGraphScript.COMPONENT_NAME_MAX_LENGTH + 1)
		).contains("最大长度"),
		"超长名称被拒绝"
	)
	assert_true(graph.set_component_name("sw1", "bad\nname").contains("控制字符"), "控制字符被拒绝")
	assert_true(graph.set_component_name("missing", "x").contains("元件不存在"), "不存在的元件返回原因")
	assert_eq(graph.set_component_name("sw1", ""), "", "允许清空名称为空串")
	assert_eq(String(graph.get_component("sw1")["name"]), "", "空名称写入模型")

	assert_eq(graph.set_component_name("sw1", "主开关"), "", "写入自定义名称")
	var document: Dictionary = graph.to_dict()
	assert_eq(String(document["components"][0]["name"]), "主开关", "to_dict 输出 name")
	var restored = CircuitGraphScript.new()
	assert_eq(restored.from_dict(JSON.parse_string(JSON.stringify(document))), "", "含 name 可反序列化")
	assert_eq(String(restored.get_component("sw1")["name"]), "主开关", "name JSON round-trip")
	assert_eq(JSON.stringify(restored.to_dict()), JSON.stringify(document), "name round-trip 相等")

	var encoded: Dictionary = CodecScript.encode_doc(graph)
	assert_true(bool(encoded["ok"]), "含 name 可生成作品码")
	var decoded: Dictionary = CodecScript.decode_doc(encoded["code"])
	assert_true(bool(decoded["ok"]), "含 name 作品码可解码")
	assert_eq(String(decoded["doc"].get_component("sw1")["name"]), "主开关", "作品码保留 name")

	# 旧档缺 name：按类型生成默认名，不报错。
	var legacy: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}},
		{"id": "sw2", "type": "input_switch", "pos": {"x": 2, "y": 0}},
		{"id": "and1", "type": "and_gate", "pos": {"x": 4, "y": 0}},
	], [])
	var legacy_graph = CircuitGraphScript.new()
	assert_eq(legacy_graph.from_dict(legacy), "", "旧档缺 name 可读取")
	assert_eq(String(legacy_graph.get_component("sw1")["name"]), "SW_1", "旧档第一个开关补 SW_1")
	assert_eq(String(legacy_graph.get_component("sw2")["name"]), "SW_2", "旧档第二个开关补 SW_2")
	assert_eq(String(legacy_graph.get_component("and1")["name"]), "AND_1", "旧档与门补 AND_1")

	# 显式空串保留为空，不被自动生成覆盖。
	var empty_name: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}, "name": ""},
	], [])
	var empty_graph = CircuitGraphScript.new()
	assert_eq(empty_graph.from_dict(empty_name), "", "显式空名称可读取")
	assert_eq(String(empty_graph.get_component("sw1")["name"]), "", "显式空名称保持为空")
	assert_true(empty_graph.to_dict()["components"][0].has("name"), "空名称仍写入 name 字段")
	assert_eq(String(empty_graph.to_dict()["components"][0]["name"]), "", "空名称序列化为空串")
	var empty_restored = CircuitGraphScript.new()
	assert_eq(
		empty_restored.from_dict(JSON.parse_string(JSON.stringify(empty_graph.to_dict()))),
		"",
		"空名称可再次反序列化"
	)
	assert_eq(String(empty_restored.get_component("sw1")["name"]), "", "空名称 round-trip 不被补成默认名")

	var wrong_name: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}, "name": 5},
	], [])
	assert_true(
		CircuitGraphScript.new().from_dict(wrong_name).contains("name 必须是字符串"),
		"反序列化拒绝非字符串 name"
	)
	var long_name: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}, "name": "a".repeat(25)},
	], [])
	assert_true(
		CircuitGraphScript.new().from_dict(long_name).contains("最大长度"),
		"反序列化拒绝超长 name"
	)

	# from_dict 一次性扫描初始化序号缓存：载入含 SW_9 的档案后新增取 SW_10。
	var cached_doc: Dictionary = _base_document([
		{"id": "sw9", "type": "input_switch", "pos": {"x": 0, "y": 0}, "name": "SW_9"},
	], [])
	var cached_graph = CircuitGraphScript.new()
	assert_eq(cached_graph.from_dict(cached_doc), "", "含 SW_9 的档案可载入")
	assert_eq(cached_graph.add_component("sw10", "input_switch", Vector2i(2, 0)), "", "载入后新增开关")
	assert_eq(String(cached_graph.get_component("sw10")["name"]), "SW_10", "载入后序号缓存从 SW_9 续接")

	# 导入含超长后缀名称的文档/作品码：视为自定义名，不更新缓存，不溢出。
	var overflow_doc: Dictionary = _base_document([
		{"id": "sw1", "type": "input_switch", "pos": {"x": 0, "y": 0}, "name": "SW_" + "9".repeat(21)},
	], [])
	var overflow_graph = CircuitGraphScript.new()
	assert_eq(overflow_graph.from_dict(overflow_doc), "", "含 21 位后缀名称的档案可载入")
	assert_eq(overflow_graph.add_component("sw2", "input_switch", Vector2i(2, 0)), "", "导入后新增开关")
	assert_eq(String(overflow_graph.get_component("sw2")["name"]), "SW_1", "导入超长后缀不污染序号缓存")
	done()


func _base_document(components: Array = [], wires: Array = []) -> Dictionary:
	return {
		"schema_version": 1,
		"kind": "circuit",
		"id": "c-test",
		"name": "测试电路",
		"author": "tester",
		"created_at": SAMPLE_CREATED,
		"updated_at": SAMPLE_UPDATED,
		"components": components,
		"wires": wires,
	}
