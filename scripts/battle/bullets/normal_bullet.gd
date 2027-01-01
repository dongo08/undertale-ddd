extends BaseBullet
class_name NormalBullet

## 普通直线弹。旧写法（direction + speed）照旧可用；
## 想要更一般的运动时用下面三个参数：
##   linear_velocity（世界坐标线速度向量，px/s）
##   angular_velocity（让线速度方向转向的角速度，rad/s；正数在屏幕坐标里顺时针）
##   acceleration（世界坐标加速度向量，px/s²）
## 语义和 Th15HeadLaser 的 linear_velocity / angular_velocity 保持一致；
## angular_velocity 只转运动方向，不改节点的 rotation（贴图朝向仍由脚本自己设）。
##
## 每个物理 tick 的顺序：
##   1. linear_velocity 按 angular_velocity * delta 旋转
##   2. linear_velocity += acceleration * delta
##   3. position += linear_velocity * delta
## 运行中可以直接改这三个值（每 tick 读最新值），不需要重新生成子弹。

@export var direction:Vector2=Vector2.DOWN
@export var speed:float=300

## 线速度。_ready 时如果还是 ZERO，就沿用旧的 direction * speed 作为初始值；
## 设了非零 linear_velocity 就以它为准（旧的两个字段只作为初始值来源）。
@export var linear_velocity:Vector2=Vector2.ZERO
## 速度方向的角速度（rad/s），正数顺时针；0 = 直线。
@export var angular_velocity:float=0.0
## 世界坐标加速度（px/s²）。要沿当前朝向加速就传 linear_velocity.normalized() * a。
@export var acceleration:Vector2=Vector2.ZERO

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
