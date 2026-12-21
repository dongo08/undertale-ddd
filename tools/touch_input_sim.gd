extends Node

## TouchInput（全局自动加载的触摸层）的行为验收，用合成触摸事件驱动：
##   1) 初始收起；鼠标不会把它叫出来
##   2) 摸一下屏幕 -> 摇杆和右下角功能键一起出现
##   3) 摇杆四个方向 -> left / right / up / down，松手全松开
##   4) Z / X / C 三个 TouchScreenButton -> accept / cancel / skip
##   5) 键鼠输入收起控件，不留“按住不放”的幽灵输入
## 用法：godot --headless --path . res://tools/TouchInputSim.tscn

const DIRS := [&"up", &"down", &"left", &"right"]

var ti: CanvasLayer
var control: Control
var control_2: Control
var vj: Control
var _fail := 0
var _checked := 0


func _ready() -> void:
	ti = get_node("/root/TouchInput")
	control = ti.get_node("Control")
	control_2 = ti.get_node("Control2")
	vj = control.get_node("VirtualJoystick")

	print("### 起始（无触摸设备）: 可见=", control.visible, "/", control_2.visible, " (期望 false/false)")
	_check(not control.visible and not control_2.visible, "摇杆和功能键起始都收起")

	# ---- 1) 鼠标输入不该把它叫出来 ----
	_mouse(Vector2(300, 300), true)
	await _tick(2)
	_check(not control.visible, "鼠标不该叫出触摸控件")

	# ---- 2) 摸一下 -> 摇杆 + 功能键一起弹出 ----
	var center := vj.get_global_rect().get_center()
	print("### 摇杆区域=", vj.get_global_rect(), " 中心=", center)
	await _touch(0, center, true, "第一次触摸")
	_check(control.visible, "触摸后摇杆应该弹出")
	_check(control_2.visible, "触摸后功能键应该一起弹出")

	# ---- 3) 摇杆四个方向 ----
	await _drag(0, center + Vector2(50, 0), "向右")
	_check_dir("向右", [&"right"])
	await _drag(0, center + Vector2(-50, 0), "向左")
	_check_dir("向左", [&"left"])
	await _drag(0, center + Vector2(0, -50), "向上")
	_check_dir("向上", [&"up"])
	await _drag(0, center + Vector2(0, 50), "向下")
	_check_dir("向下", [&"down"])
	await _touch(0, center + Vector2(0, 50), false, "松手")
	_check_dir("松手", [])

	# ---- 4) 三个功能键 ----
	var key_cases := [
		[&"skip", "TouchScreenButton3", 1],
		[&"accept", "TouchScreenButton", 2],
		[&"cancel", "TouchScreenButton2", 3],
	]
	for item in key_cases:
		var action: StringName = item[0]
		var button: TouchScreenButton = control_2.get_node(item[1])
		var pos := button.get_global_transform() * (button.texture_normal.get_size() * 0.5)
		await _touch(item[2], pos, true, "按 %s 键（%s）" % [action, item[1]])
		_check_action("按下 %s" % action, action, true)
		await _touch(item[2], pos, false, "松开 %s 键" % action)
		_check_action("松开 %s" % action, action, false)

	# 双指：accept 和 cancel 同时按，互不吞掉
	var accept_button: TouchScreenButton = control_2.get_node("TouchScreenButton")
	var cancel_button: TouchScreenButton = control_2.get_node("TouchScreenButton2")
	var accept_pos := accept_button.get_global_transform() * (accept_button.texture_normal.get_size() * 0.5)
	var cancel_pos := cancel_button.get_global_transform() * (cancel_button.texture_normal.get_size() * 0.5)
	await _touch(4, accept_pos, true, "双指按 accept")
	await _touch(5, cancel_pos, true, "双指按 cancel")
	_check_action("双指时 accept 按下", &"accept", true)
	_check_action("双指时 cancel 按下", &"cancel", true)
	await _touch(4, accept_pos, false, "松开 accept")
	await _touch(5, cancel_pos, false, "松开 cancel")
	_check_action("双指松开后 accept 弹起", &"accept", false)
	_check_action("双指松开后 cancel 弹起", &"cancel", false)

	# ---- 5) 键鼠输入把控件收起来，并确保不留幽灵输入 ----
	# 先在摇杆上按住一个方向、再用另一根手指按住 accept，然后敲键盘：
	# 控件收起的同时，触摸按下的方向 / 按钮都必须被松开
	await _touch(6, center, true, "重新召出摇杆")
	await _drag(6, center + Vector2(50, 0), "按住右")
	_check_dir("收起前方向", [&"right"])
	await _touch(7, accept_pos, true, "再按住 accept")
	_check_action("收起前 accept", &"accept", true)
	_key(KEY_A)
	await _tick(2)
	print("### 键盘输入后: 可见=", control.visible, "/", control_2.visible, " (期望 false/false)")
	_check(not control.visible and not control_2.visible, "键盘输入后摇杆和功能键都收起")
	_check_dir("收起后方向", [])
	_check_action("收起后 accept", &"accept", false)
	await _touch(6, center + Vector2(50, 0), false, "松开手指")
	await _touch(7, accept_pos, false, "松开 accept 手指")

	print("### ===== 结果: 检查 ", _checked, " 项，失败 ", _fail, " 项 =====")
	get_tree().quit(1 if _fail > 0 else 0)


# ---------------------------------------------------------------- 断言

func _check(ok: bool, label: String) -> void:
	_checked += 1
	if ok:
		print("    [OK] ", label)
	else:
		_fail += 1
		print("    [FAIL] ", label)


func _check_dir(label: String, expected: Array) -> void:
	var now := _pressed_dirs()
	var want := expected.duplicate()
	want.sort()
	now.sort()
	_check(now == want, "%s -> 按着=%s 期望=%s" % [label, now, want])


func _check_action(label: String, action: StringName, expected: bool) -> void:
	var now := Input.is_action_pressed(action)
	_check(now == expected, "%s (实际=%s 期望=%s)" % [label, now, expected])


func _pressed_dirs() -> Array:
	var out := []
	for d in DIRS:
		if Input.is_action_pressed(d):
			out.append(d)
	return out


# ---------------------------------------------------------------- 事件注入

func _tick(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## 触摸坐标用画布坐标给；注入时换算成窗口坐标（真实平台上事件就是窗口坐标，
## 引擎再按拉伸比例换算回画布坐标）。
func _to_window(pos: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * pos


func _inject(event: InputEvent) -> void:
	get_viewport().push_input(event)


func _touch(index: int, pos: Vector2, pressed: bool, label: String) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = _to_window(pos)
	e.pressed = pressed
	_inject(e)
	await _tick(3)
	print("### ", label, " -> 摇杆=", control.visible, " 功能键=", control_2.visible,
			" 方向=", _pressed_dirs())


func _drag(index: int, pos: Vector2, label: String) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = _to_window(pos)
	_inject(e)
	await _tick(3)
	print("### 拖动 ", label, " -> 方向=", _pressed_dirs())


func _mouse(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = _to_window(pos)
	_inject(e)


func _key(keycode: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.physical_keycode = keycode
	e.pressed = true
	_inject(e)
