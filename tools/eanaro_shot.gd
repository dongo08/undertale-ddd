extends Node

## 临时验收工具：把 Eanaro 战每一回合跑起来并截图。
## 用法：godot --path . res://tools/EanaroShot.tscn

const BATTLE = preload("res://scene/battle/levels/level0/eanaro_battle.tscn")
const OUT_DIR := "C:/Users/PC/AppData/Local/Temp/eanaro_shots/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	if "--play" in OS.get_cmdline_user_args():
		await _play_test()
		print("PLAY DONE")
		get_tree().quit()
		return
	if "--menu" in OS.get_cmdline_user_args():
		await _menu_test()
		print("MENU DONE")
		get_tree().quit()
		return
	await _capture_intro()
	for r in range(0, 9):
		await _capture_round(r)
	await _capture_ending()
	print("SHOTS DONE")
	get_tree().quit()


## 菜单专项：ITEM / ACT 查看 / MERCY 三个界面各拍一张
func _menu_test() -> void:
	var b := BATTLE.instantiate()
	b.debug_skip_intro = true
	b.debug_high_hp = true
	add_child(b)
	await _wait(1.4)
	b._item1()
	await _wait(0.7)
	await _shot("menu_item")
	b._return_button()
	await _wait(0.4)
	b._act1()
	await _wait(0.5)
	b._act2(0)
	await _wait(0.4)
	await _shot("menu_act")
	b._act3(0)
	await _wait(1.6)
	await _shot("menu_check")
	b.battle_frame_text.skip()
	await _wait(0.3)
	b._return_button()
	await _wait(0.3)
	b._mercy1()
	await _wait(0.7)
	await _shot("menu_mercy")
	b.queue_free()
	await _wait(0.3)


## 全流程试玩：高血量 + 轮换四个按钮，看回合能不能一路推进到结局
func _play_test() -> void:
	var b := BATTLE.instantiate()
	b.debug_high_hp = true
	add_child(b)
	for i in 90:
		await _wait(0.9)
		# 轮着选 FIGHT / ACT / ITEM / MERCY
		var picks := i % 4
		for k in picks:
			Input.action_press("right")
			await _wait(0.08)
			Input.action_release("right")
			await _wait(0.08)
		await _press()
		if not is_instance_valid(b):
			print("t=%d battle freed (scene changed)" % i)
			break
		print("t=%02d round=%d state=%s hp=%d ending=%s" % [
			i, b.round_index, str(b.state), int(b.battle_data.player_status.hp),
			str(b.get("_ending"))])
		if i % 6 == 0:
			await _shot("play_%02d" % i)


func _capture_ending() -> void:
	var b := BATTLE.instantiate()
	b.debug_skip_intro = true
	b.debug_start_round = 8
	b.debug_high_hp = true
	add_child(b)
	await _wait(1.5)
	await _press()
	await _wait(0.5)
	await _press()
	for i in 18:
		await _wait(1.7)
		await _shot("end_%02d" % i)
		if not is_instance_valid(b):
			break
	if is_instance_valid(b):
		b.queue_free()
	await _wait(0.5)


func _capture_intro() -> void:
	var b := BATTLE.instantiate()
	add_child(b)
	await _wait(1.4)
	await _shot("intro_0")
	for i in 5:
		await _press()
		await _wait(1.6)
		await _shot("intro_%d" % (i + 1))
	b.queue_free()
	await _wait(0.4)


func _capture_round(index: int) -> void:
	var b := BATTLE.instantiate()
	b.debug_skip_intro = true
	b.debug_start_round = index
	add_child(b)
	# 等气泡打完字，再按两下把对白推过去，攻击才会开始
	await _wait(1.5)
	await _press()
	await _wait(0.5)
	await _press()
	for i in 5:
		await _wait(1.4)
		await _shot("r%d_%d" % [index, i])
	b.queue_free()
	await _wait(0.5)


func _press() -> void:
	Input.action_press("accept")
	await _wait(0.12)
	Input.action_release("accept")
	await _wait(0.12)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR + shot_name + ".png")
