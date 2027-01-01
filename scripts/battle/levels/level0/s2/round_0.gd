extends Level0EnemyTurnManager

var count:int=32
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,360))
	set_battleframe_polygon_trans([Vector2(200, 260), Vector2(440, 260), Vector2(440, 440), Vector2(200, 440)])
	await wait(1)
	for i in range(11):
		var a=BattleRNG.randf()*PI
		var g=spawn_touhou_ring_batch(TouhouBullet.Kind.RING,BULLET_CENTER,count,200,a)#spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count,200,a)
		g.keep_collision_in_angle_range(0.8,2)
		a=BattleRNG.randf()*PI
		g=spawn_touhou_ring_batch(TouhouBullet.Kind.RING,BULLET_CENTER,count,100,a)#spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count,100,a)
		g.keep_collision_in_angle_range(0.8,2)
		a=BattleRNG.randf()*PI
		g=spawn_touhou_ring_batch(TouhouBullet.Kind.MEDIUM_BALL,BULLET_CENTER,count,150,a)
		g.keep_collision_in_angle_range(0.8,2)
		play_sound(SE_TAN_00)
		await wait(1)
	await wait(2)
	end()
