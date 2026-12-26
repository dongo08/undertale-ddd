extends Node

## F6 直接运行：`res://tools/PureMadnessDemo.tscn`
## 用 test.tres 的深拷贝把第 0 轮换成 PureMadnessDemo；不改正式章节资源。
## 想看成片效果 / 截图可以看 screenshots/pure_madness_*.jpg。

const BATTLE_SCENE := preload("res://scene/battle/battle.tscn")
const TEST_DATA := preload("res://resource/battle_data/test.tres")
const DEMO_ROUND := preload("res://scripts/battle/levels/test/pure_madness_demo.gd")


func _ready() -> void:
	var data := TEST_DATA.duplicate(true) as BattleData
	var round_set := EnemyRoundSet.new()
	round_set.normal = DEMO_ROUND
	round_set.battleframe_text = BaseDialog.new()
	round_set.battleframe_text.content = "* 纯粹的疯狂（TH15 风曲线激光演示）"
	data.rounds.clear()
	data.rounds.append(round_set)

	var battle := BATTLE_SCENE.instantiate() as BattleManager
	battle.battle_data = data
	battle.autostart = true
	# battle.tscn 里还留着 test 场景的旧立绘，只露出顶部白边，演示里藏掉。
	for illustration_name in ["Eanaro1", "Eanaro2"]:
		var illustration := battle.get_node_or_null(illustration_name) as CanvasItem
		if illustration:
			illustration.hide()
	add_child(battle)
