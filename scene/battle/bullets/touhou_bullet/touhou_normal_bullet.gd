extends TouhouBullet
class_name TouhouNormalBullet

## 直线飞行，和 NormalBullet / 大玉 的用法一致
@export var direction: Vector2 = Vector2.DOWN
@export var speed: float = 300.0
@export var angular_v:float=0
var _angle:float=0
var _pos:Vector2
var _time:float=0
var _center:Vector2

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	
	_angle+=angular_v*delta
	_pos+=direction*speed*delta
	position=_center+_pos.rotated(_angle)
	
	
func setup(kind_value: Kind, variant_value: Variant = Variant.WHITE,
		pos: Vector2 = Vector2.ZERO, direction_value: Vector2 = Vector2.DOWN,
		speed_value: float = 300.0, type_value: Type = Type.NORMAL,
		damage_value: float = 2.0) -> TouhouBullet:
	kind = kind_value
	variant = variant_value
	_center = pos
	direction = direction_value
	speed = speed_value
	type = type_value
	damage = damage_value
	return self
