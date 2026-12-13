extends NormalBullet
@onready var sprite_2d: Sprite2D = $Sprite2D2



func destroy_animate():
	var tween=create_tween()
	tween.tween_property(sprite_2d,"scale",Vector2(2,2),0.2)
	tween.parallel().tween_property(sprite_2d,"modulate:a",0,0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await BattleClock.wait_seconds(0.2)
