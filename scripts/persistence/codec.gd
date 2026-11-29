class_name Codec
extends RefCounted

## 作品码编解码（03-design §4.2）：ZW1-<base64url(utf8(compact_json))>-<crc32_hex>
## - compact_json 使用 JSON.stringify(data, "", true)：键排序、无多余空白，跨设备稳定。
## - CRC32（IEEE 802.3，多项式 0xEDB88320）覆盖 compact_json 的 UTF-8 字节，输出小写 8 位十六进制。
## - 解码顺序：格式 → 长度上限 → base64url → CRC → JSON → CircuitGraph.from_dict（含 schema_version 校验）。
## - 所有失败返回 {ok:false, error:"可展示原因"}，不抛异常、不返回空码。

const PREFIX: String = "ZW1"
## 作品码字符串上限（03-design §4.2「建议 ≤ 64KB」）。
const MAX_CODE_LENGTH: int = 64 * 1024
const BASE64URL_ALPHABET: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

const CircuitGraphScript = preload("res://scripts/core/circuit_graph.gd")


## 由 CircuitGraph 生成作品码。返回 {ok, code, error}。
static func encode_doc(doc: Variant) -> Dictionary:
	# 非 Object（Dictionary/Array/String/int 等）没有 has_method，必须先判类型，
	# 否则会抛引擎 SCRIPT ERROR 并破坏 {ok:false, error} 失败信封（G3 P2-3）。
	if not (doc is Object) or not doc.has_method("to_dict"):
		return _failure("作品码生成失败：需要 CircuitGraph 文档")
	if doc.has_method("validate_metadata"):
		var metadata_error: String = doc.validate_metadata()
		if metadata_error != "":
			return _failure("作品码生成失败：%s" % metadata_error)
	var raw: Variant = doc.to_dict()
	if typeof(raw) != TYPE_DICTIONARY:
		return _failure("作品码生成失败：电路文档无法序列化")
	var data: Dictionary = raw
	if data.is_empty():
		return _failure("作品码生成失败：电路文档为空或无法序列化")
	return encode_dict(data)


## 由文档字典生成作品码（不做数据校验，版本校验在解码侧）。返回 {ok, code, error}。
static func encode_dict(data: Dictionary) -> Dictionary:
	var compact: String = canonical_json(data)
	var compact_bytes: PackedByteArray = compact.to_utf8_buffer()
	var payload: String = _to_base64url(compact_bytes)
	var checksum: String = "%08x" % crc32_bytes(compact_bytes)
	var code: String = "%s-%s-%s" % [PREFIX, payload, checksum]
	if code.length() > MAX_CODE_LENGTH:
		return _failure("电路过大，无法生成作品码（%d 字节，上限 %d 字节）" % [code.length(), MAX_CODE_LENGTH])
	return {"ok": true, "code": code, "error": ""}


## 解码作品码为文档字典（仅校验格式/长度/CRC/JSON）。返回 {ok, data, error}。
static func decode(code: Variant) -> Dictionary:
	if typeof(code) != TYPE_STRING:
		return _failure("作品码格式无效：必须是字符串")
	var text: String = code
	if text.length() > MAX_CODE_LENGTH:
		return _failure("作品码过大（%d 字节，上限 %d 字节）" % [text.length(), MAX_CODE_LENGTH])
	if not text.begins_with(PREFIX + "-"):
		return _failure("作品码格式无效：应以 %s- 开头" % PREFIX)
	var body: String = text.substr(PREFIX.length() + 1)
	# base64url 字母表含 "-"，因此从右侧找最后一个 "-" 作为校验和分隔符。
	var separator: int = body.rfind("-")
	if separator <= 0 or separator == body.length() - 1:
		return _failure("作品码损坏或不完整：缺少内容或校验和")
	var payload: String = body.substr(0, separator)
	var checksum: String = body.substr(separator + 1)
	if checksum.length() != 8 or not checksum.is_valid_hex_number():
		return _failure("作品码损坏或不完整：校验和格式错误")
	var decoded_bytes: Variant = _from_base64url(payload)
	if decoded_bytes == null:
		return _failure("作品码损坏或不完整：内容无法解码")
	var bytes: PackedByteArray = decoded_bytes
	if ("%08x" % crc32_bytes(bytes)) != checksum.to_lower():
		return _failure("作品码损坏或不完整：校验和不匹配")
	var parsed: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return _failure("作品码内容无法解析为电路文档")
	return {"ok": true, "data": parsed, "error": ""}


## 解码作品码并还原 CircuitGraph（含 schema_version / 白名单校验）。返回 {ok, doc, error}。
static func decode_doc(code: Variant) -> Dictionary:
	var decoded: Dictionary = decode(code)
	if not decoded["ok"]:
		return {"ok": false, "doc": null, "error": decoded["error"]}
	var graph = CircuitGraphScript.new()
	var graph_error: String = graph.from_dict(decoded["data"])
	if graph_error != "":
		return {"ok": false, "doc": null, "error": "作品码内容无效：%s" % graph_error}
	return {"ok": true, "doc": graph, "error": ""}


## 规范化 JSON：键排序 + 无多余空白（作品码可复现的前提）。
static func canonical_json(data: Dictionary) -> String:
	return JSON.stringify(data, "", true)


## 标准 CRC32（反射多项式 0xEDB88320），返回 32 位无符号整数。
static func crc32_bytes(bytes: PackedByteArray) -> int:
	var crc: int = 0xFFFFFFFF
	for byte in bytes:
		crc ^= byte
		for bit in range(8):
			if crc & 1:
				crc = (crc >> 1) ^ 0xEDB88320
			else:
				crc >>= 1
	return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF


static func _to_base64url(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").replace("=", "")


## 失败返回 null（区分于合法的空解码结果，空内容已在调用侧拒绝）。
static func _from_base64url(text: String) -> Variant:
	if text == "":
		return null
	for index in range(text.length()):
		if not BASE64URL_ALPHABET.contains(text[index]):
			return null
	var normalized: String = text.replace("-", "+").replace("_", "/")
	# base64 未补位长度余数：0/2/3 合法（补 0/2/1 个 "="），余数 1 才非法。
	# 修复 G3 P1：原实现把余数 3（应补 1 个 "="）误判为非法，导致约 1/3 合法作品码解码失败。
	var remainder: int = normalized.length() % 4
	if remainder == 1:
		return null
	if remainder > 0:
		normalized += "=".repeat(4 - remainder)
	var bytes: PackedByteArray = Marshalls.base64_to_raw(normalized)
	if bytes.is_empty():
		return null
	return bytes


static func _failure(message: String) -> Dictionary:
	return {"ok": false, "code": "", "data": {}, "doc": null, "error": message}
