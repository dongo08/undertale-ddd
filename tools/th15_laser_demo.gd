extends Node

## 独立演示场景：F6 运行 `res://tools/Th15LaserDemo.tscn`。
##
## 不改正式章节 / test.tres 的内容：运行时把 test.tres 深拷贝一份，
## 只把第 0 轮换成 TH15 激光演示脚本，再交给真正的 BattleManager。
## 演示结束后会回到行动菜单（round_index 会夹在 0）。

const BATTLE_SCENE := preload("res://scene/battle/battle.tscn")
const TEST_DATA := preload("res://resource/battle_data/test.tres")
const DEMO_ROUND := preload("res://scripts/battle/levels/test/th15_laser_demo.gd")


func _ready() -> void:
	var data := TEST_DATA.duplicate(true) as BattleData
	var round_set := EnemyRoundSet.new()
	round_set.normal = DEMO_ROUND
	round_set.battleframe_text = BaseDialog.new()
	round_set.battleframe_text.content = "* TH15 风激光演示"
	data.rounds.clear()
	data.rounds.append(round_set)

	var battle := BATTLE_SCENE.instantiate() as BattleManager
	battle.battle_data = data
	battle.autostart = true
	# battle.tscn 里留了两个旧测试立绘（在屏幕顶部只露出一点白边），演示时藏掉。
	for illustration_name in ["Eanaro1", "Eanaro2"]:
		var illustration := battle.get_node_or_null(illustration_name) as CanvasItem
		if illustration:
			illustration.hide()
	add_child(battle)
