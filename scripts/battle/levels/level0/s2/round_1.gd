extends Level0EnemyTurnManager

var count:int=128
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,360))
	set_battleframe_polygon_trans([Vector2(220, 300), Vector2(420, 300), Vector2(420, 420), Vector2(220, 420)])
	await wait(1)
	for i in range(21):
		spawn()
		await wait(0.33)
	await wait(3.5)
	end()

func spawn():
	var g=spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count,50)
	var type=BattleRNG.randi_range(1,2)
	for b in g:
		b.kind=TouhouBullet.Kind.SMALL_BALL
		b.type=type
		b.change_material(TouhouBullet._get_big_ball_material())
		if type==1:
			b.modulate=Color(0.0, 1.0, 1.0, 0.784)
		else:
			b.modulate=Color(1.0, 0.784, 0.0, 0.78)
		if b.direction.angle()>2.2 or b.direction.angle()<1:
			b.disable_collision()
		
	play_sound(SE_TAN_00)
	await wait(2)
	var a=BattleRNG.randf_range(-0.1,0.1)
	for b in g:
		if is_instance_valid(b):
			b.speed=100
			b.angular_v=a
	self_play_sound(SE_KIRA_00,0,-12)
