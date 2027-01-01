extends Level1EnemyTurnManager
var sin_speed:float=120

const ROUND_2_BULLET = preload("uid://dphe4qnwkf38j")
var pos=Vector2(320,150)
var distance=50
var rad:float=0
var process:int=0
var f=false

func start():
	
	move_soul(Vector2(320,360))
	set_battleframe_polygon_trans([Vector2(180, 280), Vector2(460, 280), Vector2(460, 440), Vector2(180, 440)])
	await wait(1)
	f=true
	generate_circle_bullet()
	
	
	
func _physics_process(delta: float) -> void:
	if f:
		process+=1
		rad+=delta*-3.72
		if process%3==0:
			var p1=pos+Vector2.RIGHT.rotated(rad)*distance
			var p2=pos+Vector2.RIGHT.rotated(rad-PI)*distance
			spawn_normal_bullet_batch(p1,Vector2.RIGHT.rotated(rad+PI/2),100,5,0.0,Vector2.ZERO,0.5)
			spawn_normal_bullet_batch(p1,Vector2.RIGHT.rotated(rad),100,5,0.0,Vector2.ZERO,0.5)
			spawn_normal_bullet_batch(p2,Vector2.RIGHT.rotated(rad-PI+PI/2),100,5,0.0,Vector2.ZERO,0.5)
			spawn_normal_bullet_batch(p2,Vector2.RIGHT.rotated(rad-PI),100,5,0.0,Vector2.ZERO,0.5)
			self_play_sound(SE_TAN_00,0,-6)
func generate_circle_bullet():
	
	var bullet_interval=TAU/16
	for i in range(2):
		for j in range(24):
			var speed:float=300
			for k in range(16):
				spawn_2_bullet(pos,Vector2.RIGHT.rotated(bullet_interval*k),speed+i*100,i,0.7 if i else 1)
			if j%2:
				play_sound(SE_TAN_00)
			await wait(0.1)
		await wait(0.8)
	for j in range(24):
		var speed:float=300
		for k in range(16):
			spawn_2_bullet(pos,Vector2.RIGHT.rotated(bullet_interval*k-bullet_interval),speed+100,true)
			spawn_2_bullet(pos,Vector2.RIGHT.rotated(bullet_interval*k+bullet_interval),speed,false)
		if j%2:
			play_sound(SE_TAN_00)
		await wait(0.1)
	f=false
	await wait(2)
	end()
	
func spawn_2_bullet(pos,direction,speed,to_right:bool=true,ofspeed:float=1):
	# 原来 instantiate ROUND_2_BULLET（round3_bullet.gd）+ 事后设参数；
	# 现在把同样的轨迹/初始参数一次性交给弯弹 mover。生成处是协程，当帧就会动。
	# 旧版 direction.y<0 的那些弹关判定，这里等价成 collidable=direction.y>=0。
	return spawn_curved_bullet_batch(NormalBulletBatch.Motion.ROUND3_CURVE,pos,direction,speed,3.0,
		to_right,ofspeed,1.0,0.0,BaseBullet.Type.NORMAL,Color.WHITE,direction.y>=0.0,false)
