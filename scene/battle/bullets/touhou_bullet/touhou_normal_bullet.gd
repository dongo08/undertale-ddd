extends TouhouBullet
class_name TouhouNormalBullet

## 和 NormalBullet / NormalBulletBatch 同一套运动参数：
##   linear_velocity（世界坐标线速度向量，px/s）
##   angular_velocity（让线速度方向转向的角速度，rad/s；正数在屏幕坐标里顺时针）
##   acceleration（世界坐标加速度，px/s²）
## 旧写法 direction + speed 仍可用作初始线速度来源（linear_velocity 为 ZERO 时）。
## 每个物理 tick 的顺序：角速度转线速度 → 加速度叠加 → position += 线速度*delta。
@export var direction: Vector2 = Vector2.DOWN
@export var speed: float = 300.0
@export var linear_velocity: Vector2 = Vector2.ZERO
@export var angular_velocity: float = 0.0
@export var acceleration: Vector2 = Vector2.ZERO

func _ready() -> void:
	super._ready()
	if linear_velocity == Vector2.ZERO:
		linear_velocity = direction * speed

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if angular_velocity != 0.0:
		linear_velocity = linear_velocity.rotated(angular_velocity * delta)
	if acceleration != Vector2.ZERO:
		linear_velocity += acceleration * delta
	position += linear_velocity * delta
	if kind==Kind.SQUAMA:
		rotation=linear_velocity.rotated(PI/2).angle()

func setup(kind_value: Kind, variant_value: Variant = Variant.WHITE,
		pos: Vector2 = Vector2.ZERO, direction_value: Vector2 = Vector2.DOWN,
		speed_value: float = 300.0, type_value: Type = Type.NORMAL,
		damage_value: float = 2.0) -> TouhouBullet:
	kind = kind_value
	variant = variant_value
	position = pos
	direction = direction_value
	speed = speed_value
	linear_velocity = direction_value * speed_value
	angular_velocity = 0.0
	acceleration = Vector2.ZERO
	type = type_value
	damage = damage_value
	return self
