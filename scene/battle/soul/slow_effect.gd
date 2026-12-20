extends Node2D
class_name SlowEffect
@onready var slow_effect: Sprite2D = $SlowEffect
@onready var slow_effect_2: Sprite2D = $SlowEffect2

const SLOW_DURATION:float=0.3
var slow_tween:Tween

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	show()
	slow_effect.modulate=Color(1,1,1,0)
	slow_effect_2.modulate=Color(1,1,1,0)

func _process(delta: float) -> void:
	slow_effect.rotate(PI*delta*0.8)
	slow_effect_2.rotate(-PI*delta*0.5)

func show_effect(s:bool=true):
	if slow_tween and slow_tween.is_running():
		slow_tween.kill()
	slow_tween=create_tween()
	slow_tween.set_parallel()
	if s:
		slow_effect.modulate=Color(1,1,1,1)
		slow_tween.tween_property(slow_effect,"scale",Vector2(1,1),SLOW_DURATION).from(Vector2(0.2,0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		slow_tween.tween_property(slow_effect_2,"modulate:a",1,SLOW_DURATION)
	else:
		slow_tween.tween_property(slow_effect,"modulate:a",0,SLOW_DURATION)
		slow_tween.tween_property(slow_effect_2,"modulate:a",0,SLOW_DURATION)
		

func hide_effect():
	if slow_tween and slow_tween.is_running():
		slow_tween.kill()
	slow_tween=create_tween()
	slow_tween.tween_property(slow_effect,"modulate:a",0,SLOW_DURATION)
	slow_tween.tween_property(slow_effect_2,"modulate:a",0,SLOW_DURATION)
