extends Level0EnemyTurnManager

var count:int=32
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,360))
	set_battleframe_polygon_trans([Vector2(200, 290), Vector2(440, 290), Vector2(440, 410), Vector2(200, 410)])
	set_soul_mode(Soul.Type.BLUE)
	create_build_up_fx(Vector2(320,120))
	play_sound(MUS_SFX_SPELLCAST)
	await wait(1.2)
	create_explode_effect(Vector2(320,120),Vector2(0.5,0.5))
	play_sound(SE_ENEP_02,0,-12)
	change_expression("ATTACK2")
	spawn(Vector2(320,120),Vector2(0,200),1.8)
	spawn(Vector2(320,120),Vector2(0,200),-1.8)
	spawn(Vector2(320,120),Vector2(0,-200),1.8)
	spawn(Vector2(320,120),Vector2(0,-200),-1.8)
	spawn(Vector2(320,120),Vector2(200,0),1.8)
	spawn(Vector2(320,120),Vector2(200,0),-1.8)
	spawn(Vector2(320,120),Vector2(-200,0),1.8)
	spawn(Vector2(320,120),Vector2(-200,0),-1.8)
	await wait(4.6)
	play_sound(SE_BOON_01,0,-12)
	await wait(1.8)
	play_sound(SE_LAZER_00,0,-12)
	spawn(Vector2(320,120),Vector2(0,200),1.8)
	spawn(Vector2(320,120),Vector2(0,200),-1.8)
	spawn(Vector2(320,120),Vector2(0,-200),1.8)
	spawn(Vector2(320,120),Vector2(0,-200),-1.8)
	spawn(Vector2(320,120),Vector2(200,0),1.8)
	spawn(Vector2(320,120),Vector2(200,0),-1.8)
	spawn(Vector2(320,120),Vector2(-200,0),1.8)
	spawn(Vector2(320,120),Vector2(-200,0),-1.8)
	await wait(4.6)
	change_expression("ATTACK")
	play_sound(SE_BOON_01,0,-12)
	await wait(1.5)
	change_expression()
	play_sound(SE_BOON_00,0,-12)
	await wait(0.5)
	end()

func spawn(c:Vector2=Vector2(320,120),v:Vector2=Vector2(0,200),a:float=1):
	var l=spawn_th15_laser(c,PI/2,1220,24,0,6.7,0,2,v,a,BaseBullet.Type.NORMAL,Color(1,1,1,1),0,200,1,100) as Th15HeadLaser
	var d:float=a/305.0
	for i in range(180):
		l.angular_velocity-=d
		await wait(0)
	for i in range(180):
		l.angular_velocity+=d
		await wait(0)
