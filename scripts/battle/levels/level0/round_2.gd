extends Level0EnemyTurnManager


var center:Vector2=Vector2(Vector2(320,120))
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,320))
	set_battleframe_polygon_trans([Vector2(220, 300), Vector2(420, 300), Vector2(420, 360), Vector2(220, 360)])
	await wait(1)
	play()
	for i in range(200):
		var bullet=spawn_touhou_bullet(TouhouBullet.Kind.POINT,1,center,Vector2.DOWN.rotated(BattleRNG.randf_range(-1,1)),300+BattleRNG.randf_range(0,200),2,BaseBullet.Type.ORANGE)
		bullet.modulate=Color(1,0.7,0)
		bullet=spawn_touhou_bullet(TouhouBullet.Kind.POINT,1,center,Vector2.DOWN.rotated(BattleRNG.randf_range(-1,1)),300+BattleRNG.randf_range(0,200),2,BaseBullet.Type.ORANGE)
		bullet.modulate=Color(1,0.7,0)
		await wait(0)
	await wait(2)
	end()

func play():
	for i in range(100):
		self_play_sound(SE_TAN_00,0,-6)
		await wait(0)
		await wait(0)
