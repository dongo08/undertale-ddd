extends Control
const LEVEL_1_SUB_BATTLE = preload("uid://bl6m2ggekg2de")
## 第 0 章：Eanaro 教程战
const EANARO_BATTLE = preload("res://scene/battle/levels/level0_vibe/eanaro_battle.tscn")

enum Option{
	START,
	DIFFICULTY,
	MODIFIERS,
	SETTINGS,
	EXIT
}


@onready var line_particles: GPUParticles2D = $GPUParticles2D2
@onready var 确定: AudioStreamPlayer = $确定
@onready var 选择: AudioStreamPlayer = $选择
@export var start_label: Button

var changing:bool=false
var option_index:int=0

func _ready() -> void:
	start_label.grab_focus()
	
	

func _on_button_focused():
	选择.play()


func _on_start_label_pressed() -> void:
	if !changing:
		确定.play()
		Global.change_scene_to_packed(LEVEL_1_SUB_BATTLE)
		changing=true


func _on_eanaro_label_pressed() -> void:
	确定.play()
	Global.change_scene_to_packed(EANARO_BATTLE)


## Practice 按钮：切难度（以前这个回调没实现，按下去会报错）
func _on_difficulty_label_pressed() -> void:
	if !changing:
		确定.play()
		var next := (int(Global.difficulty) + 1) % 4
		Global.difficulty = next
		print("难度切换为：", Global.difficulty)
		changing=true



func _on_settings_label_pressed() -> void:
	确定.play()


func _on_exit_label_pressed() -> void:
	确定.play()
	get_tree().quit()


func _on_replay_label_pressed() -> void:
	if !changing:
		#print(Time.get_ticks_msec())
		var a=BattleReplay.list_replays()[0]
		print(a)
		#print(Time.get_ticks_msec())
		BattleReplay.prepare_playback(a["path"])
		Global.change_scene_to_packed(load(a["scene"]))
		changing=true
