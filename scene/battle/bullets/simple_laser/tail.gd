extends BaseBullet


var a:float=1.0
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	a-=delta
	modulate.a=Tween.interpolate_value(0.0,1.0,a,1.0,Tween.TRANS_EXPO,Tween.EASE_IN)
	if modulate.a<0.2:
		disable_collision()
	if modulate.a<=0:
		clear()
