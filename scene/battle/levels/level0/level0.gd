extends BattleManager

const _01 = preload("uid://b6ieujrxj7pp1")


@onready var fade: ColorRect = $ScreenLayer/Fade
@onready var bg: Node2D = $bg/bg
@onready var tip_text_label: RichTextLabel = $TipTextLabel

var finish_tween:Tween
var color_tween:Tween
var tip_tween:Tween
var tip_text:Array[String]=[
	"[color=red]* 你想起来了\n要用[color=yellow][方向键][color=red]去移动。",
	"[color=red]* 你想起来了\n[color=yellow]静止不动[color=red]\n就不会受伤。",
	"[color=red]* 你想起来了\n[color=yellow]保持移动[color=red]\n就不会受伤。",
	"[color=red]* 你想起来了\n[color=yellow]按住[上方向键][color=red]\n去跳更高。",
	"[color=red]* 只靠点按是不够的，[color=yellow]按住[方向键][color=red]\n能显著改变角度。",
	"[color=red]* 你想起来了不能斜着移动所带来的挫折。",
	"[color=red]* 你想起来了\n[color=yellow]有些能被射击，\n有些不能……[color=red]",
]
func _ready() -> void:
	super._ready()
	tip_text_label.modulate=Color(1,1,1,0)
	BGM.play(_01,0,0)



func _on_enemy_round_start(index: int) -> void:
	enemy_illustration.change_expression("ATTACK")
	tip_text_label.text=tip_text[round_index]
	if tip_tween and tip_tween.is_running():
		tip_tween.kill()
	tip_tween=create_tween()
	tip_tween.tween_property(tip_text_label,"modulate:a",1.0,0.5)


	
func enemy_turn_finished(mgr:BaseEnemyTurnManager=null):
	enemy_illustration.change_expression("NORMAL")
	if finish_tween and finish_tween.is_running():
		finish_tween.kill()
	finish_tween=create_tween()
	finish_tween.tween_property(fade,"modulate:a",1.0,0.5)
	await BattleClock.wait_seconds(0.5)
	
	if color_tween and color_tween.is_running():
		color_tween.kill()
	color_tween=create_tween()
	color_tween.tween_property(bg,"modulate",Color(1.0, 1.0, 1.0, 1.0),1)
	
	super.enemy_turn_finished(mgr)
	
	if round_index==6:
		Global.change_scene_to_packed(load("uid://cq11mn75rwrnw"))
	
	finish_tween=create_tween()
	finish_tween.tween_property(fade,"modulate:a",0.0,0.5)
	
	if tip_tween and tip_tween.is_running():
		tip_tween.kill()
	tip_tween=create_tween()
	tip_tween.tween_property(tip_text_label,"modulate:a",0,0.5)


func _on_round_end(index: int) -> void:
	if color_tween and color_tween.is_running():
		color_tween.kill()
	color_tween=create_tween()
	match round_index:
		1:
			color_tween.tween_property(bg,"modulate",Color(0.5,1,1),1)
		2:
			color_tween.tween_property(bg,"modulate",Color(1.0, 0.75, 0.25, 1.0),1)
		3:
			color_tween.tween_property(bg,"modulate",Color(0.3, 0.5, 1.0, 1.0),1)
		4:
			color_tween.tween_property(bg,"modulate",Color(0.5, 1.0, 0.5, 1.0),1)
		5:
			color_tween.tween_property(bg,"modulate",Color(1,0.5,1),1)
		6:
			color_tween.tween_property(bg,"modulate",Color(1,1,0.3),1)
