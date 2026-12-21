extends CanvasLayer

@onready var control: Control = $Control
@onready var control_2: Control = $Control2

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		# 摸到屏幕就算数：有些设备 / 导出配置下 is_touchscreen_available() 会骗人
		# 摇杆和右下角的 Z / X / C 三个功能键要一起出现，只弹摇杆的话手机玩家没法确认。
		control.show()
		control_2.show()
		return
	
	if event is InputEventKey or event is InputEventJoypadButton \
			or event is InputEventJoypadMotion:
		# 只在控件确实显示着的时候才处理：桌面端纯键盘玩家控件本来就是收起的，
		# 不能在按 Z / 方向键时去松 action，否则会把正在按的键盘输入松掉。
		if control.visible or control_2.visible:
			_hide_controls()


func _hide_controls() -> void:
	control.hide()
	control_2.hide()
	# 隐藏控件时把触摸按下的 action 一并松开，免得留下“按住不放”的幽灵输入。
	for action in [&"left", &"right", &"up", &"down"]:
		if Input.is_action_pressed(action):
			Input.action_release(action)
	for child in control_2.get_children():
		if child is TouchScreenButton and child.is_pressed():
			Input.action_release(String(child.action))
