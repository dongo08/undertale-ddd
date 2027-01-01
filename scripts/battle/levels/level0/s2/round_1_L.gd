extends Level0EnemyTurnManager

var count:int=128
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,360))
	set_battleframe_polygon_trans([Vector2(220, 300), Vector2(420, 300), Vector2(420, 420), Vector2(220, 420)])
	await wait(1)
	for i in range(25):
		spawn()
		await wait(0.26)
	await wait(2)
	end()

func spawn():
	# 整波走批量后端（一轮 128 颗中玉 → 一个 Wave，而不是 128 个 Area2D）
	var g=spawn_touhou_ring_batch(TouhouBullet.Kind.MEDIUM_BALL,BULLET_CENTER,count,70)
	var type=BattleRNG.randi_range(1,2)
	g.type=type
	g.change_material(TouhouBullet._get_big_ball_material())
	if type==1:
		g.modulate=Color(0.0, 1.0, 1.0, 0.784)
	else:
		g.modulate=Color(1.0, 0.784, 0.0, 0.78)
	g.keep_collision_in_angle_range(1.0,2.2)

	play_sound(SE_TAN_00)
	await wait(2)
	var a=BattleRNG.randf_range(-0.1,0.1)
	g.speed=150
	g.angular_v=a
	self_play_sound(SE_KIRA_00,0,-12)
