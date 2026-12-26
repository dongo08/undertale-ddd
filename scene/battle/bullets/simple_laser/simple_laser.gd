extends BaseBullet
class_name SimpleLaser
@export var direction: Vector2 = Vector2.DOWN
@export var speed: float = 300.0
@export var angular_v:float=0
@export var tail:PackedScene
var _angle:float=0
var _pos:float=0
var _time:float=0
var _center:Vector2

var i:int=0
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	i+=1
	_angle+=angular_v*delta
	_pos+=speed*delta
	position=_center+direction.rotated(_angle)*_pos
	rotation=_angle
	if manager and i%4==0:
		var b=manager.spawn_bullet_packed(tail)
		b.position=position
		b.rotation=rotation
		b.rotate(BattleRNG.randf_range(-0.1,0.1))
		if _collision_cache.disabled:
			b.disable_collision()
	
