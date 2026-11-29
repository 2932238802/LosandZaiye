extends Node

## 页面路由（autoload 名 `Router`，T-010 / R-006）。
## - 维护页面栈：主菜单为根，进入关卡选择/设置后「返回上一级」回到栈顶前一项。
## - 场景切换只发生在本 autoload 中；UI 页面只调用 `open` / `go_back`。
## - Android 返回键与桌面 Esc 交给 `handle_back_request`：在主菜单时保持前台，
##   不调用 `quit()`，避免直接退出游戏（AC-006-4）。
## - 栈操作方法（`navigate` / `back`）为纯状态操作，可在无场景树的测试中直接校验。

const PAGE_MAIN_MENU: String = "main_menu"
const PAGE_LEVEL_SELECT: String = "level_select"
const PAGE_SETTINGS: String = "settings"
const PAGE_PLAY: String = "play"

## 页面 → 场景路径。`play` 由 T-005 / T-007 提供；缺失时 `open` 返回 false，
## 页面显示「即将开放」提示而不是崩溃（见 D-014 建议）。
const SCENE_PATHS: Dictionary = {
	PAGE_MAIN_MENU: "res://scenes/ui/main_menu.tscn",
	PAGE_LEVEL_SELECT: "res://scenes/ui/level_select.tscn",
	PAGE_SETTINGS: "res://scenes/ui/settings.tscn",
	PAGE_PLAY: "res://scenes/levels/level_play.tscn",
}

var _stack: Array[String] = []


func _ready() -> void:
	set_process_unhandled_input(true)
	var tree: SceneTree = get_tree()
	if tree != null:
		# Android 返回键默认会退出应用；由本路由决定返回/停留。
		tree.set_quit_on_go_back(false)


## 页面是否已登记（无论场景是否已存在）。
func is_known_page(page: String) -> bool:
	return SCENE_PATHS.has(page)


func page_scene_path(page: String) -> String:
	return str(SCENE_PATHS.get(page, ""))


## 当前页面；栈为空视为主菜单（启动即主菜单）。
func current_page() -> String:
	if _stack.is_empty():
		return PAGE_MAIN_MENU
	return _stack.back()


func can_go_back() -> bool:
	return _stack.size() > 1


## 把页面压入栈（重复进入当前页不重复入栈）。返回 false 表示未知页面。
func navigate(page: String) -> bool:
	if not is_known_page(page):
		return false
	if _stack.is_empty():
		_stack.append(PAGE_MAIN_MENU)
	if _stack.back() != page:
		_stack.append(page)
	return true


## 弹出当前页并返回上一页；已到根页面返回 ""。
func back() -> String:
	if not can_go_back():
		return ""
	_stack.pop_back()
	return _stack.back()


## 打开页面并切换场景。场景缺失或不在场景树中时返回 false 且不改变页面栈。
func open(page: String) -> bool:
	var path: String = page_scene_path(page)
	if path == "" or not ResourceLoader.exists(path):
		return false
	if not is_inside_tree():
		return false
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	if tree.change_scene_to_file(path) != OK:
		return false
	navigate(page)
	return true


## 返回上一级并切换场景。
func go_back() -> bool:
	var target: String = back()
	if target == "":
		return false
	_change_scene(target)
	return true


## 返回键语义：能返回则回上一级；否则回主菜单；已在主菜单返回 false（调用方不得退出）。
func handle_back_request() -> bool:
	if can_go_back():
		return go_back()
	if current_page() != PAGE_MAIN_MENU:
		_stack.clear()
		_stack.append(PAGE_MAIN_MENU)
		_change_scene(PAGE_MAIN_MENU)
		return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# 主菜单按返回键只保持前台；绝不 quit。
		handle_back_request()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		handle_back_request()


## 切换场景；无场景树（测试中直接 new）时静默返回 false。
func _change_scene(page: String) -> bool:
	var path: String = page_scene_path(page)
	if path == "":
		return false
	if not is_inside_tree():
		return false
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	return tree.change_scene_to_file(path) == OK
