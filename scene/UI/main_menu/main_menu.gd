extends Control
const LEVEL_1_SUB_BATTLE = preload("uid://bl6m2ggekg2de")
## 第 0 章：Eanaro 教程战
const EANARO_BATTLE = preload("res://scene/battle/levels/level0/level0.tscn")

enum Option{
	START,
	DIFFICULTY,
	MODIFIERS,
	SETTINGS,
	EXIT
}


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
	if !changing:
		确定.play()
		Global.change_scene_to_packed(EANARO_BATTLE)
		changing=true


## Practice 按钮：切难度（以前这个回调没实现，按下去会报错）
func _on_difficulty_label_pressed() -> void:
	确定.play()
	var next := (int(Global.difficulty) + 1) % 4
	Global.difficulty = next
	print("难度切换为：", Global.difficulty)



func _on_settings_label_pressed() -> void:
	确定.play()


func _on_exit_label_pressed() -> void:
	确定.play()
	get_tree().quit()


func _on_replay_label_pressed() -> void:
	if !changing:
		确定.play()
		var replays := BattleReplay.list_replays()
		if replays.is_empty():
			print("还没有回放。")
			return
		# 列表按日期倒序，第一份就是最近的
		var a: Dictionary = replays[0]
		var scene := load(str(a["scene"])) as PackedScene
		if scene == null:
			push_warning("回放对应的场景加载失败：%s" % str(a["scene"]))
			return
		if not BattleReplay.prepare_playback(str(a["path"])):
			push_warning("回放文件读取失败：%s" % str(a["path"]))
			return
		Global.change_scene_to_packed(scene)
		changing=true
