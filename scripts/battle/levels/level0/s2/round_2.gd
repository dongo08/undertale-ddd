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
		for b in l:
			if f:
				b.angular_v=-0.3
			else:
				b.angular_v=0.3
			if b.direction.angle()<0:
				b.disable_collision()
		f=!f
		play_sound(SE_LAZER_00,0,-12)
		for j in range(3):
			var g=spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count*1.5,s,a)
			for b in g:
				b.kind=TouhouBullet.Kind.RING
				if b.direction.angle()>2.5 or b.direction.angle()<0.5:
					b.disable_collision()
				b.angular_v=-0.2
			g=spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count,s*0.5,a)
			for b in g:
				b.kind=TouhouBullet.Kind.RING
				if b.direction.angle()>2.5 or b.direction.angle()<0.5:
					b.disable_collision()
				b.angular_v=0.1
			g=spawn_bullet_circle_packed(TOUHOU_BULLET,Vector2(320,120),count/2,s*0.75,a)
			for b in g:
				b.kind=TouhouBullet.Kind.BIG_BALL
				b.variant=0
				if b.direction.angle()>2.5 or b.direction.angle()<0.5:
					b.disable_collision()
			play_sound(SE_TAN_00)
			await wait(1)
			a+=PI/16-0.01
	await wait(2)
	end()
