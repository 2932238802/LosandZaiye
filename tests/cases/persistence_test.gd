extends "res://tests/test_case.gd"

## T-009 持久化测试：命名存档 round-trip、作品码编解码与损坏拒绝、进度读写、本地分享服务。
## 覆盖 AC-004-1（保存/读取）、AC-004-2（作品码 round-trip）、AC-004-3（损坏码不崩溃）、
## AC-004-4（schema_version 高版本拒绝）、AC-004-5（ShareService 接口）、AC-004-6（名称限制）。
## 全部使用注入的临时目录，不触碰 user://。

const CircuitGraphScript = preload("res://scripts/core/circuit_graph.gd")
const SaveManagerScript = preload("res://scripts/persistence/save_manager.gd")
const CodecScript = preload("res://scripts/persistence/codec.gd")
const ProgressScript = preload("res://scripts/persistence/progress.gd")
const LocalShareServiceScript = preload("res://scripts/services/local_share_service.gd")

var _temp_dirs: Array[String] = []


# ---------------------------------------------------------------------------
# AC-004-1 命名存档保存 / 读取 / 列表
# ---------------------------------------------------------------------------

func test_save_load_round_trip() -> void:
	var dir: String = _make_temp_dir("save_round_trip")
	var manager = SaveManagerScript.new(dir)
	var graph = _sample_graph("c-test", "测试电路")
	var save_result: Dictionary = manager.save(graph)
	assert_true(save_result["ok"], "保存成功")
	assert_eq(save_result["error"], "", "保存无错误")
	assert_eq(save_result["save_id"], "c-test", "save_id 来自文档 id")

	var save_path: String = manager.save_path("c-test")
	assert_true(FileAccess.file_exists(save_path), "存档文件存在")
	assert_false(FileAccess.file_exists(save_path + ".tmp"), "原子写不残留 .tmp")

	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	assert_true(typeof(stored) == TYPE_DICTIONARY, "存档是 JSON 对象")
	assert_eq(int(stored["schema_version"]), 1, "存档含 schema_version")

	var metadata: Array = manager.list()
	assert_eq(metadata.size(), 1, "列表包含 1 个存档")
	assert_eq(metadata[0]["save_id"], "c-test", "列表 id 正确")
	assert_eq(metadata[0]["name"], "测试电路", "列表名称正确")

	# 模拟重启：新实例从同一目录读取。
	var reopened = SaveManagerScript.new(dir)
	var loaded: Dictionary = reopened.load_doc("c-test")
	assert_eq(loaded["error"], "", "重启后读取成功")
	assert_eq(
		JSON.stringify(loaded["doc"].to_dict()),
		JSON.stringify(graph.to_dict()),
		"元件/位置/连线/开关状态 round-trip 相等"
	)
	assert_eq(loaded["doc"].get_component("sw1")["state"], true, "开关状态保留")
	_cleanup_temp_dirs()
	done()


func test_empty_id_save_writes_back_and_is_stable() -> void:
	# G3 P2-2：空 id 保存后生成 save_id，必须回写文档与存档文件，
	# 否则重载后再保存会生成新条目（同一存档出现重复）。
	var dir: String = _make_temp_dir("save_auto_id")
	var manager = SaveManagerScript.new(dir)
	var graph = _sample_graph("", "自动命名电路")
	assert_eq(graph.id, "", "初始 id 为空")

	var first: Dictionary = manager.save(graph)
	assert_true(first["ok"], "空 id 保存成功")
	var generated_id: String = str(first["save_id"])
	assert_true(generated_id.begins_with("c-"), "自动生成 save_id")
	assert_eq(graph.id, generated_id, "生成的 save_id 回写到文档对象")

	var reopened = SaveManagerScript.new(dir)
	var loaded: Dictionary = reopened.load_doc(generated_id)
	assert_eq(loaded["error"], "", "重载成功")
	assert_eq(loaded["doc"].id, generated_id, "存档文件内 id 已回写")

	var second: Dictionary = reopened.save(loaded["doc"])
	assert_eq(second["save_id"], generated_id, "重载后二次保存沿用同一 id")
	assert_eq(reopened.list().size(), 1, "列表仍为 1 条，无重复条目")

	assert_eq(manager.save(graph)["save_id"], generated_id, "原对象再保存 id 稳定")
	assert_eq(manager.list().size(), 1, "原对象再保存不新增条目")
	_cleanup_temp_dirs()
	done()


func test_listing_rebuilds_without_index() -> void:
	var dir: String = _make_temp_dir("save_listing")
	var manager = SaveManagerScript.new(dir)
	var older = _sample_graph("c-a", "旧作品")
	older.updated_at = "2026-11-29T12:05:00Z"
	var newer = _sample_graph("c-b", "新作品")
	newer.updated_at = "2026-11-29T13:00:00Z"
	assert_eq(manager.save(older)["error"], "", "保存旧作品")
	assert_eq(manager.save(newer)["error"], "", "保存新作品")

	var listed: Array = manager.list()
	assert_eq(listed.size(), 2, "列表 2 条")
	assert_eq(listed[0]["save_id"], "c-b", "按 updated_at 降序")
	assert_eq(listed[1]["save_id"], "c-a", "次新在后")

	# 索引丢失时按目录文件名重建（容错路径）。
	DirAccess.remove_absolute(dir.path_join("index.json"))
	var rebuilt: Array = manager.list()
	assert_eq(rebuilt.size(), 2, "索引丢失仍可列出存档")
	assert_eq(rebuilt[0]["name"], "新作品", "重建列表保留名称")
	_cleanup_temp_dirs()
	done()


func test_missing_and_invalid_save_ids() -> void:
	var dir: String = _make_temp_dir("save_ids")
	var manager = SaveManagerScript.new(dir)
	assert_eq(manager.list(), [], "空目录列表为空")

	var missing: Dictionary = manager.load_doc("nope")
	assert_false(missing["ok"], "不存在的存档读取失败")
	assert_true(str(missing["error"]).contains("不存在"), "错误说明不存在")

	var traversal = _sample_graph("../escape", "越权")
	var traversal_result: Dictionary = manager.save(traversal)
	assert_false(traversal_result["ok"], "路径穿越 id 被拒绝")
	assert_true(str(traversal_result["error"]).contains("非法字符"), "错误说明非法字符")
	assert_false(FileAccess.file_exists(dir.get_base_dir().path_join("escape.json")), "未写出目录外文件")

	var too_long = _sample_graph("a".repeat(65), "超长 id")
	assert_false(manager.save(too_long)["ok"], "超长 id 被拒绝")
	_cleanup_temp_dirs()
	done()


func test_non_object_inputs_return_failure_envelope() -> void:
	# G3 P2-3：Dictionary/Array/String/int 等非 Object 入参没有 has_method，
	# 必须先判类型，返回 {ok:false, error}，不得抛引擎 SCRIPT ERROR。
	var non_objects: Array = [{}, [], "x", 7, 1.5, true]
	for value in non_objects:
		var encoded: Dictionary = CodecScript.encode_doc(value)
		assert_false(encoded["ok"], "encode_doc(%s) 返回失败" % str(value))
		assert_true(
			str(encoded["error"]).contains("CircuitGraph"),
			"encode_doc(%s) 有可展示错误" % str(value)
		)

	var dir: String = _make_temp_dir("save_non_object")
	var manager = SaveManagerScript.new(dir)
	for value in non_objects:
		var saved: Dictionary = manager.save(value)
		assert_false(saved["ok"], "save(%s) 返回失败" % str(value))
		assert_true(
			str(saved["error"]).contains("CircuitGraph"),
			"save(%s) 有可展示错误" % str(value)
		)
	var null_saved: Dictionary = manager.save(null)
	assert_false(null_saved["ok"], "null 入参仍返回失败")
	assert_eq(manager.list().size(), 0, "拒绝对非 Object 入参不产生存档")
	_cleanup_temp_dirs()
	done()


func test_high_schema_version_save_rejected() -> void:
	var dir: String = _make_temp_dir("save_high_version")
	var manager = SaveManagerScript.new(dir)
	var data: Dictionary = _sample_graph("c-future", "未来版本").to_dict()
	data["schema_version"] = 2
	assert_eq(
		SaveManagerScript.write_atomic_text(manager.save_path("c-future"), JSON.stringify(data)),
		"",
		"写入高版本存档文件"
	)
	var loaded: Dictionary = manager.load_doc("c-future")
	assert_false(loaded["ok"], "高版本存档被拒绝")
	assert_true(str(loaded["error"]).contains("高于当前支持版本"), "错误说明高版本")
	_cleanup_temp_dirs()
	done()


# ---------------------------------------------------------------------------
# AC-004-6 名称 / 作者名限制
# ---------------------------------------------------------------------------

func test_name_and_author_limits() -> void:
	assert_eq(CircuitGraphScript.validate_name("x".repeat(40)), "", "40 字符名称通过")
	assert_true(
		CircuitGraphScript.validate_name("x".repeat(41)).contains("最大长度"), "41 字符名称被拒绝"
	)
	assert_true(CircuitGraphScript.validate_name("bad<name").contains("非法字符"), "非法字符被拒绝")
	assert_eq(CircuitGraphScript.validate_author("y".repeat(24)), "", "24 字符作者名通过")
	assert_true(
		CircuitGraphScript.validate_author("y".repeat(25)).contains("最大长度"), "25 字符作者名被拒绝"
	)

	var dir: String = _make_temp_dir("save_names")
	var manager = SaveManagerScript.new(dir)
	var invalid_name = _sample_graph("c-name", "正常")
	invalid_name.name = "bad<name"
	var name_result: Dictionary = manager.save(invalid_name)
	assert_false(name_result["ok"], "非法名称存档被拒绝")
	assert_true(str(name_result["error"]).contains("非法字符"), "提示非法字符")
	assert_false(FileAccess.file_exists(manager.save_path("c-name")), "拒绝时不写文件")

	var invalid_author = _sample_graph("c-author", "正常")
	invalid_author.author = "y".repeat(25)
	assert_false(manager.save(invalid_author)["ok"], "超长作者名存档被拒绝")
	_cleanup_temp_dirs()
	done()


# ---------------------------------------------------------------------------
# AC-004-2 / AC-004-3 / AC-004-4 作品码
# ---------------------------------------------------------------------------

func test_codec_round_trip() -> void:
	var graph = _sample_graph("c-codec", "作品码电路")
	var encoded: Dictionary = CodecScript.encode_doc(graph)
	assert_true(encoded["ok"], "生成作品码成功")
	assert_eq(encoded["error"], "", "生成无错误")
	var code: String = encoded["code"]
	assert_true(code.begins_with("ZW1-"), "作品码前缀 ZW1-")
	assert_false(
		code.contains("+") or code.contains("/") or code.contains("="), "使用 base64url 字母表"
	)

	var canonical: String = CodecScript.canonical_json(graph.to_dict())
	assert_true(canonical.begins_with("{\"author\":"), "规范化 JSON 键排序")
	assert_false(canonical.contains(", "), "规范化 JSON 无多余空白")
	assert_eq(CodecScript.encode_dict(graph.to_dict())["code"], code, "同文档重复编码一致")

	var raw: Dictionary = CodecScript.decode(code)
	assert_true(raw["ok"], "CRC 校验通过")
	assert_eq(int(raw["data"]["schema_version"]), 1, "作品码含 schema_version")

	var decoded: Dictionary = CodecScript.decode_doc(code)
	assert_eq(decoded["error"], "", "作品码还原成功")
	assert_eq(
		JSON.stringify(decoded["doc"].to_dict()),
		JSON.stringify(graph.to_dict()),
		"跨设备导入逐项还原"
	)
	assert_eq(decoded["doc"].get_component("sw1")["state"], true, "开关状态还原")
	_cleanup_temp_dirs()
	done()


func test_codec_round_trip_multiple_lengths() -> void:
	# G3 P1 回归：base64url 未补位长度余数 0/2/3 都合法（分别补 0/2/1 个 "="），
	# 原实现把余数 3 误判为非法，导致约 1/3 合法作品码解码失败。40 例覆盖三种余数。
	var seen_remainders: Dictionary = {}
	var round_trip_ok: int = 0
	for extra in range(40):
		var graph = _sample_graph("c-pad", "n" + "x".repeat(extra))
		var encoded: Dictionary = CodecScript.encode_doc(graph)
		assert_true(encoded["ok"], "第 %d 例生成成功" % extra)
		if not encoded["ok"]:
			continue
		var code: String = encoded["code"]
		var body: String = code.substr(4)
		var payload: String = body.substr(0, body.rfind("-"))
		var remainder: int = payload.length() % 4
		seen_remainders[remainder] = true
		var decoded: Dictionary = CodecScript.decode_doc(code)
		assert_eq(decoded["error"], "", "第 %d 例（payload mod4=%d）还原成功" % [extra, remainder])
		if decoded["ok"]:
			assert_eq(
				JSON.stringify(decoded["doc"].to_dict()),
				JSON.stringify(graph.to_dict()),
				"第 %d 例逐项相等" % extra
			)
			round_trip_ok += 1
	assert_eq(round_trip_ok, 40, "40 例全部 round-trip 成功")
	assert_true(seen_remainders.has(0), "覆盖 payload 长度 mod 4 == 0")
	assert_true(seen_remainders.has(2), "覆盖 payload 长度 mod 4 == 2")
	assert_true(seen_remainders.has(3), "覆盖 payload 长度 mod 4 == 3（P1 原失败分支）")
	assert_false(seen_remainders.has(1), "合法 base64url 不会产生 mod 4 == 1")

	# 余数 1 属非法长度，应返回可展示错误而非崩溃。
	var illegal: Dictionary = CodecScript.decode("ZW1-A-00000000")
	assert_false(illegal["ok"], "payload 长度 mod 4 == 1 被拒绝")
	assert_true(str(illegal["error"]).contains("内容无法解码"), "非法长度有可展示错误")
	_cleanup_temp_dirs()
	done()


func test_codec_damaged_rejected() -> void:
	var code: String = CodecScript.encode_doc(_sample_graph("c-damaged", "损坏测试"))["code"]

	var truncated: Dictionary = CodecScript.decode(code.substr(0, code.length() - 6))
	assert_false(truncated["ok"], "截断码被拒绝")
	assert_true(str(truncated["error"]).contains("损坏"), "截断错误可展示")

	var bad_checksum: Dictionary = CodecScript.decode(
		code.substr(0, code.rfind("-") + 1) + "00000000"
	)
	assert_false(bad_checksum["ok"], "错误 CRC 被拒绝")
	assert_true(str(bad_checksum["error"]).contains("校验和"), "校验和错误有说明")

	var target_index: int = 6
	var replacement: String = "A" if code[target_index] != "A" else "B"
	var corrupted_code: String = (
		code.substr(0, target_index) + replacement + code.substr(target_index + 1)
	)
	var corrupted: Dictionary = CodecScript.decode(corrupted_code)
	assert_false(corrupted["ok"], "内容被篡改的码被拒绝")
	assert_true(str(corrupted["error"]).contains("校验和"), "篡改表现为校验和不匹配")

	assert_true(str(CodecScript.decode("not-a-code")["error"]).contains("格式"), "非法格式有说明")
	assert_true(str(CodecScript.decode("ZW1-")["error"]).contains("损坏"), "空载荷有说明")
	assert_true(str(CodecScript.decode(123)["error"]).contains("格式"), "非字符串输入被拒绝")
	_cleanup_temp_dirs()
	done()


func test_codec_high_version_rejected() -> void:
	var data: Dictionary = _sample_graph("c-v2", "高版本").to_dict()
	data["schema_version"] = 2
	var encoded: Dictionary = CodecScript.encode_dict(data)
	assert_true(encoded["ok"], "可编码高版本文档（编码不做版本校验）")

	var raw: Dictionary = CodecScript.decode(encoded["code"])
	assert_true(raw["ok"], "高版本码 CRC 有效")

	var decoded: Dictionary = CodecScript.decode_doc(encoded["code"])
	assert_false(decoded["ok"], "高版本作品码被拒绝")
	assert_true(str(decoded["error"]).contains("高于当前支持版本"), "错误说明高版本")
	_cleanup_temp_dirs()
	done()


func test_codec_size_limit() -> void:
	var data: Dictionary = _sample_graph("c-big", "超大").to_dict()
	data["blob"] = "x".repeat(70000)
	var encoded: Dictionary = CodecScript.encode_dict(data)
	assert_false(encoded["ok"], "超过 64KB 拒绝生成")
	assert_true(str(encoded["error"]).contains("过大"), "提示电路过大")
	_cleanup_temp_dirs()
	done()


# ---------------------------------------------------------------------------
# 进度读写
# ---------------------------------------------------------------------------

func test_progress_round_trip() -> void:
	var dir: String = _make_temp_dir("progress")
	var path: String = dir.path_join("progress.json")
	var progress = ProgressScript.new(path)
	assert_eq(progress.load(), "", "首次启动无文件使用默认值")
	assert_eq(progress.get_completed_levels().size(), 0, "默认无通关关卡")
	assert_true(is_equal_approx(progress.get_volume(), 0.8), "默认音量 0.8")

	assert_true(progress.mark_completed("L01"), "首次标记通关返回 true")
	assert_false(progress.mark_completed("L01"), "重复标记返回 false")
	assert_true(progress.set_volume(0.5), "设置音量成功")
	assert_eq(progress.save(), "", "进度保存成功")
	assert_true(FileAccess.file_exists(path), "进度文件存在")
	assert_false(FileAccess.file_exists(path + ".tmp"), "原子写不残留 .tmp")

	var reopened = ProgressScript.new(path)
	assert_eq(reopened.load(), "", "重启后读取成功")
	assert_true(reopened.is_completed("L01"), "通关状态保留")
	assert_true(is_equal_approx(reopened.get_volume(), 0.5), "音量持久化")

	assert_true(reopened.set_volume(-3.0), "设置负数音量返回 true（截断）")
	assert_true(is_equal_approx(reopened.get_volume(), 0.0), "音量下限截断")
	assert_true(reopened.set_volume(9.0), "设置超限音量返回 true（截断）")
	assert_true(is_equal_approx(reopened.get_volume(), 1.0), "音量上限截断")
	assert_false(reopened.set_volume(INF), "非有限音量被拒绝")

	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert_eq(int(stored["schema_version"]), 1, "进度含 schema_version")
	_cleanup_temp_dirs()
	done()


func test_progress_tolerates_corrupt_data() -> void:
	var dir: String = _make_temp_dir("progress_corrupt")
	var path: String = dir.path_join("progress.json")
	var progress = ProgressScript.new(path)

	_write_text(path, "not json {{")
	var warning: String = progress.load()
	assert_true(warning.contains("损坏"), "损坏文件给出提示")
	assert_eq(progress.get_completed_levels().size(), 0, "损坏时使用默认值")
	assert_true(is_equal_approx(progress.get_volume(), 0.8), "损坏时默认音量")
	assert_eq(
		FileAccess.get_file_as_string(path), "not json {{", "损坏文件不被静默覆盖"
	)

	var high_version: Dictionary = {
		"schema_version": 99,
		"completed_levels": ["L01"],
		"settings": {"volume": 0.1},
	}
	_write_text(path, JSON.stringify(high_version))
	warning = progress.load()
	assert_true(warning.contains("高于当前支持版本"), "高版本进度给出提示")
	assert_false(progress.is_completed("L01"), "高版本不应用旧字段")
	assert_true(is_equal_approx(progress.get_volume(), 0.8), "高版本回落默认音量")

	var mixed: Dictionary = {
		"schema_version": 1,
		"completed_levels": ["L01", 7, "L02", "L01"],
		"settings": {"volume": 5},
	}
	_write_text(path, JSON.stringify(mixed))
	warning = progress.load()
	assert_true(warning.contains("截断"), "超限音量给出提示")
	assert_true(warning.contains("忽略"), "非字符串关卡 id 给出提示")
	assert_true(progress.is_completed("L01"), "有效关卡保留")
	assert_true(progress.is_completed("L02"), "第二个有效关卡保留")
	assert_eq(progress.get_completed_levels().size(), 2, "去重并忽略非法项")
	assert_true(is_equal_approx(progress.get_volume(), 1.0), "音量截断到 1.0")
	_cleanup_temp_dirs()
	done()


# ---------------------------------------------------------------------------
# AC-004-5 ShareService 接口与本地实现
# ---------------------------------------------------------------------------

func test_local_share_service() -> void:
	var dir: String = _make_temp_dir("share")
	var manager = SaveManagerScript.new(dir)
	var service = LocalShareServiceScript.new(manager)
	assert_true(service.has_method("publish"), "实现 publish")
	assert_true(service.has_method("fetch"), "实现 fetch")
	assert_true(service.has_method("list"), "实现 list")

	var graph = _sample_graph("c-share", "分享电路")
	assert_eq(manager.save(graph)["error"], "", "先保存到本地作品集")

	var published: Dictionary = service.publish(graph)
	assert_eq(published["error"], "", "publish 生成作品码")
	assert_true(str(published["code"]).begins_with("ZW1-"), "publish 返回作品码")

	var fetched: Dictionary = service.fetch(published["code"])
	assert_eq(fetched["error"], "", "fetch 还原作品")
	assert_eq(
		JSON.stringify(fetched["doc"].to_dict()),
		JSON.stringify(graph.to_dict()),
		"fetch 结果与发布一致"
	)

	var listed: Array = service.list({})
	assert_eq(listed.size(), 1, "list 返回本地作品")
	assert_eq(listed[0]["name"], "分享电路", "list 元数据正确")
	assert_eq(service.list({"name_contains": "不存在"}).size(), 0, "list 支持名称过滤")

	var bad: Dictionary = service.fetch("ZW1-abc-00000000")
	assert_false(bad["ok"], "fetch 损坏码返回失败")
	_cleanup_temp_dirs()
	done()


# ---------------------------------------------------------------------------
# 测试辅助
# ---------------------------------------------------------------------------

func _sample_graph(doc_id: String, doc_name: String) -> Variant:
	var graph = CircuitGraphScript.new(doc_id, doc_name, "")
	assert_eq(graph.add_component("sw1", "input_switch", Vector2i(2, 3), 0, true), "", "添加开关")
	assert_eq(graph.add_component("lamp1", "output_lamp", Vector2i(8, 3)), "", "添加灯")
	assert_eq(graph.connect_ports("sw1", "out", "lamp1", "in")["ok"], true, "连接开关到灯")
	graph.created_at = "2026-11-29T12:00:00Z"
	graph.updated_at = "2026-11-29T12:05:00Z"
	return graph


func _make_temp_dir(label: String) -> String:
	var dir_path: String = OS.get_temp_dir().path_join(
		"losandzaiye_%s_%d_%d" % [label, Time.get_ticks_usec(), randi()]
	)
	DirAccess.make_dir_recursive_absolute(dir_path)
	_temp_dirs.append(dir_path)
	return dir_path


func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	assert_true(file != null, "临时测试文件可写：%s" % path)
	if file == null:
		return
	file.store_string(text)
	file.close()


func _cleanup_temp_dirs() -> void:
	for dir_path in _temp_dirs:
		_remove_dir_recursive(dir_path)
	_temp_dirs.clear()


func _remove_dir_recursive(dir_path: String) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir != null:
		for file_name in dir.get_files():
			dir.remove(file_name)
		for sub_name in dir.get_directories():
			_remove_dir_recursive(dir_path.path_join(sub_name))
	DirAccess.remove_absolute(dir_path)
