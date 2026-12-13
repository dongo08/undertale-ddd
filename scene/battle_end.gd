extends Control
const FALLEN_DOWN = preload("uid://cmvxrrxxngr20")
var MAIN_MENU:PackedScene

func _ready() -> void:
	BGM.play(FALLEN_DOWN,0,0)
	BGM.set_slow(true,0)
	BGM.set_pitch_scale(0.5)
	MAIN_MENU=load("uid://p40nr6suok34")
	await BattleClock.wait_seconds(1)
	
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("accept"):
		set_process_input(false)
		BGM.stop()
		Global.change_scene_to_packed(MAIN_MENU)
		
