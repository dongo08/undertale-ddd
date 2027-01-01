extends BreakableBullet
const SPR_SHIMO_0 = preload("uid://btjjkg3c4rmpw")
const SPR_SHIMO_1 = preload("uid://crqax0moi5y26")
const SPR_SHIMO_2 = preload("uid://csg4cwxinbr5h")
const SPR_SHIMO_3 = preload("uid://b5i8dyefgqngq")
const SPR_SHIMO_4 = preload("uid://lskjv6b7nh37")
const SPR_SHIMO_5 = preload("uid://bf4vn87ynj5bl")



@export var interval:int=6
@export var kind:int=0
var f=true
var f2=false
var is_hit=false
var angle:float
var minn:float=0
var maxx:float=0
var a:float=0
var process:int=0
func on_hit():
	disable_collision()
	is_hit=true
	modulate=Color(1,1,1,0.2)
	
	

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	match kind:
		0:
			maxx=PI
		1:
			minn=-PI
			a=80
		2:
			maxx=999999999
		3:
			maxx=999999999
		4:
			minn=-PI
			a=80
		5:
			maxx=PI
	_sprite_cache.texture=get("SPR_SHIMO_"+str(kind))
	super._physics_process(delta)
	process+=1
	if !is_hit and process%interval==0 and manager and f2:
		if f:
			var b=manager.spawn_touhou_bullet_batch(TouhouBullet.Kind.RING,position,Vector2.RIGHT.rotated(angle+BattleRNG.randf_range(-0.05,0.05)),150)
			b.acceleration=Vector2(0,a)
			angle+=PI*(interval*delta*0.5)
			if angle>maxx:f=false
		else:
			var b=manager.spawn_touhou_bullet_batch(TouhouBullet.Kind.RING,position,Vector2.RIGHT.rotated(angle+BattleRNG.randf_range(-0.05,0.05)),150)
			b.acceleration=Vector2(0,a)
			angle-=PI*(interval*delta*0.5)
			if angle<minn:f=true
