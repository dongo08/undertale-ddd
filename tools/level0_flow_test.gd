extends Node

## Headless flow check: run all five Chapter 0 rounds without needing a human.
## It starts each enemy turn directly, waits for the round's fixed duration, and
## prints the state between rounds. Exits before the ending dialogue needs input.

const BATTLE = preload("res://scene/battle/levels/level0/eanaro_battle.tscn")


func _ready() -> void:
	var battle = BATTLE.instantiate()
	if "--purpleend" in OS.get_cmdline_user_args():
		battle.debug_skip_intro = true
		battle.debug_high_hp = true
		battle.debug_start_round = 4
		add_child(battle)
		await _wait(1.0)
		battle.dialog_director.close_all()
		battle.enemy_turn_bullet()
		await _wait(9.5)
		print("PURPLE END state=", battle.state, " round=", battle.round_index,
			" ending=", battle.get("_ending"), " hp=", battle.battle_data.player_status.hp)
		get_tree().quit()
		return
	if "--purple" in OS.get_cmdline_user_args():
		battle.debug_skip_intro = true
		battle.debug_high_hp = true
		battle.debug_start_round = 4
		add_child(battle)
		await _wait(1.0)
		battle.dialog_director.close_all()
		battle.enemy_turn_bullet()
		await _wait(1.0)
		print("PURPLE start lane=", battle.soul.purple_lane, " pos=", battle.soul.position)
		Input.action_press("right")
		await _wait(0.7)
		Input.action_release("right")
		await _wait(0.1)
		print("PURPLE right lane=", battle.soul.purple_lane, " pos=", battle.soul.position)
		Input.action_press("up")
		await _wait(0.1)
		Input.action_release("up")
		await _wait(0.2)
		print("PURPLE up lane=", battle.soul.purple_lane, " pos=", battle.soul.position)
		Input.action_press("down")
		await _wait(0.1)
		Input.action_release("down")
		await _wait(0.2)
		print("PURPLE down lane=", battle.soul.purple_lane, " pos=", battle.soul.position)
		get_tree().quit()
		return
	if "--intro" in OS.get_cmdline_user_args():
		add_child(battle)
		for i in 30:
			Input.action_press("accept")
			await _wait(0.12)
			Input.action_release("accept")
			await _wait(0.28)
		print("INTRO FLOW state=", battle.state, " round=", battle.round_index,
			" intro=", battle.get("_intro_running"))
		get_tree().quit()
		return
	battle.debug_skip_intro = true
	battle.debug_high_hp = true
	add_child(battle)
	await _wait(1.4)

	for i in 5:
		var before_round: int = battle.round_index
		print("FLOW before round ", before_round, " state=", battle.state)
		battle.enemy_turn_start()
		await _wait(0.25)
		battle.dialog_director.close_all()
		battle.enemy_turn_bullet()
		var guard := 0
		while battle.round_index == before_round and not battle.get("_ending") and guard < 40:
			await _wait(0.5)
			guard += 1
		print("FLOW after round ", battle.round_index, " state=", battle.state,
			" hp=", battle.battle_data.player_status.hp, " ending=", battle.get("_ending"))
		if battle.get("_ending"):
			break
	await _wait(1.0)
	print("FLOW DONE")
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
