extends BattleManager

const _02 = preload("uid://bavwfx4ts68pb")
const _02_BEGINNING = preload("uid://iwpy0q3vvws6")

var finish_tween:Tween
var color_tween:Tween
var tip_tween:Tween
@onready var fade: ColorRect = $ScreenLayer/Fade
@onready var warp_effect: Node3D = $bg/SubViewport/WarpEffect
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	fade.color=Color(0.0, 0.0, 0.0, 1.0)
	fade.modulate=Color(1,1,1,1)
	# 前奏只播一遍，播完自动接循环的主曲（队列默认 fade=0，不插入淡入的停顿）
	
	BGM.play(_02_BEGINNING,0,0,false)
	BGM.enqueue(_02,0,0,true)
	await BattleClock.wait_seconds(3.1)
	super._ready()
	finish_tween=create_tween()
	finish_tween.tween_property(fade,"modulate:a",0.0,0.5)
	finish_tween.tween_property(fade,"color",Color(1,1,1,1),0.1)


func enemy_turn_finished(mgr:BaseEnemyTurnManager=null):
	enemy_illustration.change_expression("NORMAL")
	if finish_tween and finish_tween.is_running():
		finish_tween.kill()
	finish_tween=create_tween()
	finish_tween.tween_property(fade,"modulate:a",1.0,0.5)
	await BattleClock.wait_seconds(0.5)
	
	
	super.enemy_turn_finished(mgr)
	
	finish_tween=create_tween()
	finish_tween.tween_property(fade,"modulate:a",0.0,0.5)
	


func _on_enemy_round_start(index: int) -> void:
	enemy_illustration.change_expression("ATTACK")


func _on_round_start(index: int) -> void:
	match index:
		1:
			warp_effect.state=1
