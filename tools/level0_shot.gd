extends Node

## Dev-only screenshot harness for Chapter 0. Run with:
##   godot --path . res://tools/Level0Shot.tscn -- --intro
##   godot --path . res://tools/Level0Shot.tscn -- --round 0
##   godot --path . res://tools/Level0Shot.tscn -- --menu
##   godot --path . res://tools/Level0Shot.tscn -- --purple
## Images land in %TEMP%/level0_shots.

const BATTLE = preload("res://scene/battle/levels/level0/eanaro_battle.tscn")
const OUT_DIR := "C:/Users/PC/AppData/Local/Temp/level0_shots/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var args := OS.get_cmdline_user_args()
	if "--intro" in args:
		await _capture_intro()
	elif "--menu" in args:
		await _capture_menu()
	elif "--purple" in args:
		await _capture_purple()
	elif "--single" in args:
		await _capture_single_string()
	elif "--mainmenu" in args:
		var menu = preload("res://scene/UI/main_menu/main_menu.tscn").instantiate()
		add_child(menu)
		await _wait(1.2)
		await _shot("08_main_menu")
	elif "--ending" in args:
		await _capture_ending()
	else:
		var round_index := 0
		var idx := args.find("--round")
		if idx >= 0 and idx + 1 < args.size():
			round_index = int(args[idx + 1])
		await _capture_round(round_index)
	print("LEVEL0 SHOTS DONE")
	get_tree().quit()


func _capture_intro() -> void:
	var battle := BATTLE.instantiate()
	add_child(battle)
	await _wait(3.0)
	await _shot("00_intro_a")
	await _press()
	await _wait(1.2)
	await _press()
	await _wait(2.5)
	await _shot("01_intro_b")
	battle.queue_free()
	await _wait(0.4)


func _capture_menu() -> void:
	var battle := BATTLE.instantiate()
	battle.debug_skip_intro = true
	battle.debug_high_hp = true
	add_child(battle)
	await _wait(1.4)
	await _shot("02_menu")
	battle._item1()
	await _wait(0.5)
	await _shot("03_item")
	battle._return_button()
	battle._act1()
	await _wait(0.4)
	battle._act2(0)
	await _wait(0.4)
	await _shot("04_act")
	battle._return_button()
	battle._mercy1()
	await _wait(0.4)
	await _shot("05_mercy")
	battle.queue_free()
	await _wait(0.4)


func _capture_single_string() -> void:
	var battle := BATTLE.instantiate()
	battle.debug_skip_intro = true
	battle.debug_high_hp = true
	add_child(battle)
	await _wait(1.2)
	var lanes: Array[float] = [0.0]
	battle.enter_purple_soul(Vector2(320, 360), 0.0, lanes, -150.0, 150.0, -1)
	await _wait(0.6)
	await _shot("10_single_string")
	battle.exit_purple_soul()
	await _wait(0.2)
	battle.queue_free()
	await _wait(0.3)


func _capture_purple() -> void:
	var battle := BATTLE.instantiate()
	battle.debug_skip_intro = true
	battle.debug_high_hp = true
	battle.debug_start_round = 4
	add_child(battle)
	await _wait(1.0)
	battle.dialog_director.close_all()
	battle.enemy_turn_bullet()
	await _wait(1.2)
	Input.action_press("right")
	await _wait(0.7)
	Input.action_release("right")
	await _wait(0.1)
	Input.action_press("up")
	await _wait(0.1)
	Input.action_release("up")
	await _wait(0.3)
	await _shot("09_purple_lane")
	battle.queue_free()
	await _wait(0.3)


func _capture_round(round_index: int) -> void:
	var battle := BATTLE.instantiate()
	battle.debug_skip_intro = true
	battle.debug_high_hp = true
	battle.debug_start_round = round_index
	add_child(battle)
	await _wait(0.8)
	battle.dialog_director.close_all()
	battle.enemy_turn_bullet()
	await _wait(2.4)
	await _shot("round_%d_a" % round_index)
	await _wait(2.0)
	await _shot("round_%d_b" % round_index)
	battle.queue_free()
	await _wait(0.4)


func _capture_ending() -> void:
	var battle := BATTLE.instantiate()
	battle.debug_skip_intro = true
	battle.debug_high_hp = true
	add_child(battle)
	await _wait(1.4)
	print("ENDING TEST start")
	battle._start_ending(null)
	print("ENDING TEST called")
	await _wait(2.2)
	await _shot("06_ending_flash")
	for i in 5:
		await _press()
		await _wait(0.35)
	await _wait(0.8)
	await _shot("07_ending_dialog")
	print("ENDING TEST shots done")
	battle.queue_free()
	await _wait(0.3)


func _press() -> void:
	Input.action_press("accept")
	await _wait(0.12)
	Input.action_release("accept")
	await _wait(0.12)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR + name + ".png")
