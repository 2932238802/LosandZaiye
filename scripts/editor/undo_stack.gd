class_name EditorUndoStack
extends RefCounted

## 基于图快照的撤销/重做栈（T-005 / R-002 / AC-002-5）。
## 单一事实来源：03-design §5「撤销/重做基于图快照（JSON dict），上限 20 步；新操作清空重做栈」。
## 只保存快照字典，不持有 CircuitGraph；由画布负责把快照 apply 回模型。

const DEFAULT_LIMIT: int = 20

var limit: int = DEFAULT_LIMIT
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _current: Dictionary = {}


func _init(stack_limit: int = DEFAULT_LIMIT) -> void:
	limit = maxi(1, stack_limit)


## 重置为一份已提交的快照（不产生撤销步）。
func reset(state: Dictionary) -> void:
	_undo.clear()
	_redo.clear()
	_current = state.duplicate(true)


## 记录一次新操作。与当前快照相同则忽略（拖动未移动、点击未改动等）。
## 新操作会清空重做栈；超过上限时丢弃最早的撤销快照。
func commit(state: Dictionary) -> void:
	var next: Dictionary = state.duplicate(true)
	if _equals(next, _current):
		return
	_undo.append(_current.duplicate(true))
	if _undo.size() > limit:
		_undo.pop_front()
	_redo.clear()
	_current = next


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


## 返回要恢复的快照；没有可撤销项时返回空字典。
func undo() -> Dictionary:
	if _undo.is_empty():
		return {}
	_redo.append(_current.duplicate(true))
	_current = _undo.pop_back().duplicate(true)
	return _current.duplicate(true)


## 返回要恢复的快照；没有可重做项时返回空字典。
func redo() -> Dictionary:
	if _redo.is_empty():
		return {}
	_undo.append(_current.duplicate(true))
	if _undo.size() > limit:
		_undo.pop_front()
	_current = _redo.pop_back().duplicate(true)
	return _current.duplicate(true)


func get_current() -> Dictionary:
	return _current.duplicate(true)


func get_undo_count() -> int:
	return _undo.size()


func get_redo_count() -> int:
	return _redo.size()


## 快照只含 JSON 兼容值（由 CircuitGraph.to_dict 生成），用稳定序列化比较内容。
func _equals(a: Dictionary, b: Dictionary) -> bool:
	return JSON.stringify(a) == JSON.stringify(b)
