extends Camera2D
class_name BattleCamera
const SCREEN_CENTER:=Vector2(320,240)
var _shake_strength:float
var _shake_time:float
var _shake_clock:float
var _shake_duration:float
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

func shake_screen(strength: float = 6.0, seconds: float = 0.4) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_time = maxf(_shake_time, seconds)
	_shake_duration = maxf(_shake_duration, seconds)
	
func _physics_process(delta: float) -> void:
	if _shake_time <= 0.0:
		return
	_shake_time -= delta
	_shake_clock += delta
	var k := clampf(_shake_time / maxf(0.001, _shake_duration), 0.0, 1.0)
	var amp := _shake_strength * k
	var offset := Vector2(sin(_shake_clock * 97.0), cos(_shake_clock * 81.0)) * amp
	position=SCREEN_CENTER+offset
	
