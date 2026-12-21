extends SubBattleManager

const LEVEL_1_SCENE := "res://scene/battle/levels/level1/level1.tscn"

@export var dialog1:Array[BaseDialog]
@export var dialog2:Array[BaseDialog]
func _ready() -> void:
	#await get_tree().create_timer(2).timeout
	_hide_soul()
	BattleReplay.begin_battle("res://scene/battle/levels/level1/level1_sub_battle.tscn")
	super._ready()
	await dialog_director.finished
	battle_frame_text.show_dialog(dialog1)
	await battle_frame_text.finished
	battle_frame_text.hide_all()
	dialog_director.play(dialog2)
	dialog_director.main_panel().dialog_processed.connect(change_scene)
	
func change_scene(index:int):
	if index==2:
		# 用同步 load：load_threaded_request 在 4.7.2 / 4.8 上加载 level1.tscn 时，
		# 工作线程里的脚本预加载会失败并一直卡在 IN_PROGRESS，随后 load_threaded_get 把主线程挂死。
		battle_scene=load(LEVEL_1_SCENE) as PackedScene
		if battle_scene==null:
			push_warning("第 1 章战斗场景加载失败：%s" % LEVEL_1_SCENE)
			return
		BGM.play(preload("uid://cebhob2kiur6x"))
		Global.change_scene_to_packed(battle_scene)
		
# 立绘表情不再需要手写映射：round 的 dialog_list 和 dialog2 里的 ExpressionDialog 自带表情，
# Toriel 立绘节点绑定自己的对话框后会自动切换（见 scene/battle/enemy_illustration.gd）。
