extends Level1EnemyTurnManager
var sin_speed:float=120

const ROUND_7_BULLET = preload("uid://cas06lfdkcj87")

var pos1=Vector2(230,40)
var pos2=Vector2(410,40)
var distance=50
var rad:float=0
var process:int=0
var fan_count:int=32
func start():
	
	move_soul(Vector2(320,360))
	set_battleframe_polygon_trans([Vector2(180, 280), Vector2(460, 280), Vector2(460, 440), Vector2(180, 440)])
	await wait(2)

	generate_circle_bullet()
	await wait(1)
	generate_fan_bullet()
	
	
	
func generate_fan_bullet():
	var interval:float=PI/fan_count
	
	for i in range(3):
		for j in range(-1,2,2):
			for k in range(fan_count):
				for l in range(2):
					# 这里是协程里生弹：旧版新弹当帧就会跑（defer_to_next_tick=false）
					spawn_normal_bullet_batch(pos1,Vector2.LEFT.rotated(rad),100*(l+1),16,0.0,Vector2.ZERO,0.5,0.0,BaseBullet.Type.NORMAL,Color.WHITE,false)
					spawn_normal_bullet_batch(pos2,Vector2.RIGHT.rotated(-rad),100*(l+1),16,0.0,Vector2.ZERO,0.5,0.0,BaseBullet.Type.NORMAL,Color.WHITE,false)
				rad+=PI/fan_count*j
				self_play_sound(SE_TAN_00,0,-6)
				await wait(0.06)
			rad+=0.05
func generate_circle_bullet():
	
	var bullet_interval=TAU/16
	for i in range(112):
		var speed:float=200
		for k in range(16):
			var d1=Vector2.RIGHT.rotated(bullet_interval*k+bullet_interval/2.5)
			var b=spawn_7_bullet(pos1,d1,speed,true)
			if d1.angle()<0:
				b.disable_collision()
			var d2=Vector2.RIGHT.rotated(bullet_interval*k-bullet_interval/2.5)
			b=spawn_7_bullet(pos2,d2,speed,false)
			if d2.angle()>PI:
				b.disable_collision()
		play_sound(SE_TAN_00,0,-6)
		await wait(0.12)
	await wait(2)
	end()
	
func spawn_7_bullet(pos,direction,speed,to_right:bool=true,ofspeed:float=1):
	# 原来 instantiate ROUND_7_BULLET + 事后设参数；现在进弯弹 mover。
	# 这里由协程调用：旧版新弹当帧就会动，所以 defer_to_next_tick=false。
	return spawn_curved_bullet_batch(NormalBulletBatch.Motion.ROUND7_CURVE,pos,direction,speed,6.0,
		to_right,ofspeed,1.0,0.0,BaseBullet.Type.NORMAL,Color.WHITE,true,false)
