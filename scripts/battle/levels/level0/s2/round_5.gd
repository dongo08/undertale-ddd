extends Level0EnemyTurnManager
const LASER_1 = preload("uid://byh0yvphupjf1")
const LASER_2 = preload("uid://5w6rgm6aiov8")

var a_v:float=-1
var r:float=0
var laser:BaseBullet
var f:bool=true
var process:int=0
# Called when the node enters the scene tree for the first time.
func start():
	set_battleframe_polygon_trans([Vector2(28, 345), Vector2(612, 345), Vector2(612, 435), Vector2(28, 435)])
	enter_purple_soul(Vector2(320,390),0,[-15,15],-288,288)
	await wait(1)
	spawn_laser()
	await wait(1.3)
	spawn_touhou_bullet(TouhouBullet.Kind.OVAL,1,Vector2(640, 405),Vector2.LEFT,150)
	await wait(1)
	spawn_touhou_bullet(TouhouBullet.Kind.OVAL,1,Vector2(640, 375),Vector2.LEFT,150)
	await wait(1)
	spawn_touhou_bullet(TouhouBullet.Kind.OVAL,1,Vector2(640, 405),Vector2.LEFT,150)
	await wait(1)
	spawn_touhou_bullet(TouhouBullet.Kind.OVAL,1,Vector2(640, 375),Vector2.LEFT,150)
	await wait(1)
	play_sound(SE_BOON_01)
	spawn_touhou_bullet(TouhouBullet.Kind.OVAL,1,Vector2(640, 405),Vector2.LEFT,150)
	await wait(1)
	spawn_touhou_bullet(TouhouBullet.Kind.OVAL,1,Vector2(0, 405),Vector2.RIGHT,150)
	await wait(1)
	spawn_touhou_bullet(TouhouBullet.Kind.OVAL,1,Vector2(0, 375),Vector2.RIGHT,150)
	await wait(1)
	spawn_touhou_bullet(TouhouBullet.Kind.OVAL,1,Vector2(0, 405),Vector2.RIGHT,150)
	await wait(1)
	spawn_touhou_bullet(TouhouBullet.Kind.OVAL,1,Vector2(0, 375),Vector2.RIGHT,150)
	await wait(3)
	play_sound(SE_BOON_00)
	laser.queue_free()
	change_expression()
	await wait(2)
	end()

func spawn_laser():
	laser=spawn_bullet_packed(LASER_1)
	laser.position=BULLET_CENTER
	var tween=create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	
	tween.tween_property(laser,"modulate:a",1,1).from(0)
	play_sound(SE_GUN_00,0,-12)
	
	#tween.parallel().tween_property(self,"r",-PI*0.72,5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	#tween.tween_property(self,"r",PI*0.72,10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	
func _physics_process(delta: float) -> void:
	process+=1
	if laser:
		if f:
			a_v+=0.24*delta
			if a_v>1:f=false
		else:
			if a_v>0:
				a_v-=0.24*delta
			else:
				a_v=0
		r+=a_v*delta
		laser.rotation=r
		var a=Geometry2D.line_intersects_line(BULLET_CENTER,Vector2.RIGHT.rotated(r),Vector2(0,480),Vector2.RIGHT)
		if a is Vector2 :
			if a.x>0 and a.x<640 and process%2==0:
				spawn_bullet(a)
				#for i in bullets:
				#	if i is NormalBullet:
				#		i.angular_velocity=a_v
				
func spawn_bullet(pos:Vector2):
	var bullet = LASER_2.instantiate() as NormalBullet
	var r1:float
	if f:
		r1=5.2-(5.2-(PI-r))**3
	else:
		r1=4.19-(4.19-(TAU-r))**3
	#print(r1)
	bullet.position=pos
	bullet.rotation=r1
	bullet.linear_velocity=Vector2(300,0).rotated(r1)
	#bullet.angular_velocity=-a_v
	bullet.manager=self
	add_child(bullet)
	bullets.append(bullet)
	return bullet
