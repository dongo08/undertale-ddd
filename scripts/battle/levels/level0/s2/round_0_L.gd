extends Level0EnemyTurnManager

var count:int=64
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,360))
	set_battleframe_polygon_trans([Vector2(200, 260), Vector2(440, 260), Vector2(440, 440), Vector2(200, 440)])
	await wait(1)
	for i in range(13):
		var a=BattleRNG.randf()*PI
		var g=spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count,200,a)
		for b in g:
			b.kind=TouhouBullet.Kind.RING
			if b.direction.angle()>2 or b.direction.angle()<0.8:
				b.disable_collision()
		g=spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count,100,a)
		for b in g:
			b.kind=TouhouBullet.Kind.RING
			if b.direction.angle()>2 or b.direction.angle()<0.8:
				b.disable_collision()
		g=spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count/2,150,a)
		for b in g:
			b.kind=TouhouBullet.Kind.MEDIUM_BALL
			if b.direction.angle()>2 or b.direction.angle()<0.8:
				b.disable_collision()
		play_sound(SE_TAN_00)
		await wait(0.8)
	await wait(2)
	end()
