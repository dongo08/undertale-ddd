extends Level0EnemyTurnManager
const LASER = preload("uid://c75rutq2h8q2t")

var count:int=32
var a:float=0
var s:float=180
var f:bool=false
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,360))
	set_battleframe_polygon_trans([Vector2(200, 260), Vector2(440, 260), Vector2(440, 440), Vector2(200, 440)])
	await wait(1)
	for i in range(4):
		var l=spawn_bullet_circle_packed(LASER,Vector2(320,120),count,s*0.9,a)
		for ll in l:
			if f:
				ll.angular_v=-0.3
			else:
				ll.angular_v=0.3
			if ll.direction.angle()<0:
				ll.disable_collision()
		f=!f
		play_sound(SE_LAZER_00,0,-12)
		for j in range(3):
			var g=spawn_touhou_ring_batch(TouhouBullet.Kind.RING,Vector2(320,120),count*1.5,s,a)#spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count*1.5,s,a)
			g.angular_v=-0.2
			g.keep_collision_in_angle_range(0.5,2.5)
			g=spawn_touhou_ring_batch(TouhouBullet.Kind.RING,Vector2(320,120),count,s*0.5,a)#spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count,s*0.5,a)
			g.angular_v=0.1
			g.keep_collision_in_angle_range(0.5,2.5)
			g=spawn_touhou_ring_batch(TouhouBullet.Kind.BIG_BALL,Vector2(320,120),count/2,s*0.75,a,8,0)#spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count/2,s*0.75,a)
			g.keep_collision_in_angle_range(0.5,2.5)
			play_sound(SE_TAN_00)
			await wait(1)
			a+=PI/16-0.01
	await wait(2)
	end()
