class_name ShareService
extends RefCounted

## 分享服务抽象（03-design §4.3 / D-002）。v0.1 无网络，由 LocalShareService 实现。
## UI 只依赖本接口，后续替换 HttpShareService 不改 UI（AC-004-5）。
##
## 返回值统一用 Dictionary 信封（v0.1 不新增 ShareResult/ShareMeta 资源类）：
##   publish(doc)  -> {ok: bool, code: String, error: String}
##   fetch(code)   -> {ok: bool, doc: Variant|null, error: String}
##   list(query)   -> Array[Dictionary]，元素为元数据 {save_id, name, author, updated_at}


## 上传/导出作品，返回可分享的作品码。
func publish(_doc: Variant) -> Dictionary:
	return {"ok": false, "code": "", "error": "ShareService.publish 未实现"}


## 通过作品码获取作品。
func fetch(_code: String) -> Dictionary:
	return {"ok": false, "doc": null, "error": "ShareService.fetch 未实现"}


## 列出可用作品；query 由实现定义（v0.1 本地实现支持 name_contains）。
func list(_query: Dictionary = {}) -> Array:
	return []
