extends Level0EnemyTurnManager


var center:Vector2=Vector2(Vector2(320,120))
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,320))
	set_battleframe_polygon_trans([Vector2(220, 300), Vector2(420, 300), Vector2(420, 360), Vector2(220, 360)])
	await wait(1)
	play()
	for i in range(60):
		var bullet=spawn_touhou_bullet(TouhouBullet.Kind.POINT,1,center,Vector2.DOWN.rotated((i-30)/20.0+BattleRNG.randf_range(-0.05,0.05)),300,2,BaseBullet.Type.BLUE)
		bullet.modulate=Color(0,1,1)
		await wait(0)
	for i in range(60):
		var bullet=spawn_touhou_bullet(TouhouBullet.Kind.POINT,1,center,Vector2.DOWN.rotated((-i+30)/20.0+BattleRNG.randf_range(-0.05,0.05)),300,2,BaseBullet.Type.BLUE)
		bullet.modulate=Color(0,1,1)
		await wait(0)
	for i in range(60):
		var bullet=spawn_touhou_bullet(TouhouBullet.Kind.POINT,1,center,Vector2.DOWN.rotated((i-30)/20.0+BattleRNG.randf_range(-0.05,0.05)),300,2,BaseBullet.Type.BLUE)
		bullet.modulate=Color(0,1,1)
		await wait(0)
	for i in range(60):
		var bullet=spawn_touhou_bullet(TouhouBullet.Kind.POINT,1,center,Vector2.DOWN.rotated((-i+30)/20.0+BattleRNG.randf_range(-0.05,0.05)),300,2,BaseBullet.Type.BLUE)
		bullet.modulate=Color(0,1,1)
		await wait(0)
	for i in range(60):
		var bullet=spawn_touhou_bullet(TouhouBullet.Kind.POINT,1,center,Vector2.DOWN.rotated((i-30)/20.0+BattleRNG.randf_range(-0.05,0.05)),300,2,BaseBullet.Type.BLUE)
		bullet.modulate=Color(0,1,1)
		await wait(0)
	await wait(2)
	end()

func play():
	for i in range(150):
		self_play_sound(SE_TAN_00,0,-6)
		await wait(0)
		await wait(0)
