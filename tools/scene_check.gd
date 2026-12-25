extends Node

## 场景验收：把战斗场景都实例化一遍，检查
##   1) 场景能加载、没有解析错误
##   2) 全局触摸层 TouchInput（autoload）在，摇杆 / 四个功能键接线正确
##   3) 场景里不再挂旧的 TouchControls 叠层（否则会和全局 TouchInput 重叠成两套摇杆）
##   4) 旧节点路径（black = ...ColorRect）还能解析
## 触摸事件本身的行为测试见 tools/TouchInputSim.tscn。
## 用法：godot --headless --path . res://tools/SceneCheck.tscn

const SCENES := [
	"res://scene/battle/battle.tscn",
	"res://scene/battle/sub_battle.tscn",
	"res://scene/battle/levels/level1/level1_sub_battle.tscn",
	"res://scene/battle/levels/level1/level1.tscn",
	"res://scene/battle/levels/level0/level0.tscn",
]

var fails := 0

func _ready() -> void:
	_check_touch_input()
	for path in SCENES:
		await _check(path)
	print("===== 结果：失败 ", fails, " 项 =====")
	get_tree().quit(1 if fails > 0 else 0)


func _check_touch_input() -> void:
	print("--- 全局 TouchInput（autoload）")
	var ti := get_node_or_null("/root/TouchInput")
	if ti == null:
		_fail("没有 /root/TouchInput 自动加载")
		return
	var control: Control = ti.get_node_or_null("Control")
	var control_2: Control = ti.get_node_or_null("Control2")
	if control == null or control_2 == null:
		_fail("TouchInput 缺 Control / Control2")
		return
	var vj := control.get_node_or_null("VirtualJoystick")
	if vj == null:
		_fail("TouchInput/Control 下没找到 VirtualJoystick")
	else:
		print("    摇杆: actions=", vj.action_left, "/", vj.action_right, "/",
				vj.action_up, "/", vj.action_down,
				" mode=", vj.joystick_mode, " mouse_filter=", vj.mouse_filter)
		_ok(vj.action_left == &"left" and vj.action_right == &"right"
				and vj.action_up == &"up" and vj.action_down == &"down",
				"摇杆四个方向接对了")
		_ok(vj.mouse_filter != Control.MOUSE_FILTER_IGNORE, "摇杆没收不到输入（mouse_filter 正确）")
	var buttons: Array = control_2.get_children().filter(func(c): return c is TouchScreenButton)
	print("    功能键: ", buttons.map(func(b): return b.name + "->" + b.action))
	_ok(buttons.size() == 4, "四个功能键都在（accept / cancel / skip / slow）")
	if buttons.size() == 4:
		var actions := buttons.map(func(b): return b.action)
		_ok("accept" in actions and "cancel" in actions and "skip" in actions and "slow" in actions,
				"四个键分别接了 accept / cancel / skip / slow")
	_ok(not control.visible and not control_2.visible, "摇杆和功能键初始都收起（触摸后再显示）")


func _check(path: String) -> void:
	print("--- ", path)
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		_fail("场景加载失败")
		return
	var root := packed.instantiate()
	if root == null:
		_fail("实例化失败")
		return
	add_child(root)
	await get_tree().process_frame
	await get_tree().process_frame

	var legacy := root.get_node_or_null("TouchControls")
	if legacy == null:
		print("    [OK] 没有旧的 TouchControls 叠层（触摸统一走全局 TouchInput）")
	else:
		_fail("场景里还挂着旧的 TouchControls 叠层（会和全局 TouchInput 重叠）")

	# 旧路径检查：black 属性指到的 ColorRect
	var black = root.get("black")
	if black == null:
		# 有的场景没这个属性
		pass
	elif black is Node:
		print("    black -> ", black.get_path())
	else:
		_fail("black 没解析成 ColorRect: " + str(black))

	root.queue_free()
	await get_tree().process_frame


func _ok(cond: bool, label: String) -> void:
	if cond:
		print("      [OK] ", label)
	else:
		_fail(label)


func _fail(label: String) -> void:
	fails += 1
	print("      [FAIL] ", label)
