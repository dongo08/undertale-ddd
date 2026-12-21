extends CharacterBody2D
class_name Soul
enum Type{
	RED,
	BLUE,
	GREEN,
	YELLOW,
	PURPLE
}
enum Dir{
	DOWN,
	RIGHT,
	UP,
	LEFT,
}

const DIRECTION:Array[String]=["down","right","up","left"]

## Type-specific heart textures. Red is the default used by every existing
## level; blue is needed by Chapter 0's gravity tutorial.
const TEX_RED = preload("res://assets/sprites/UI/battle_screen/SOUL/heart/spr_heart_0.png")
const TEX_BLUE = preload("res://assets/sprites/UI/battle_screen/SOUL/heart/spr_heartblue_0.png")
const TEX_GREEN = preload("res://assets/sprites/UI/battle_screen/SOUL/heart/spr_heartgreen_0.png")
const TEX_YELLOW = preload("res://assets/sprites/UI/battle_screen/SOUL/heart/spr_heartyellow_0.png")
const TEX_PURPLE = preload("uid://ddvi1lsw6rttf")
const SOUL_BULLET = preload("uid://dmaqn1rcjp3op")

const NORMAL_SPEED:float=150
const SLOW_SPEED:float=75
const JUMP_SPEED:float=160

@export var game:BattleManager
@export var battle_state:BattleManager.BattleState
@export var type:Type = Type.RED:
	set(value):
		type=value
		_update_type()
@export var g_dir:Dir
@export var yellow_dir:Vector2=Vector2.UP
@export var invincible_time:float=1
@export var player_status:PlayerStatus
@export var texture: Sprite2D
@export var hitbox:HitBox
@export var slow_effect: SlowEffect
@export var gravity:float=800
@export var jump_speed:float=160

@export var fx: GPUParticles2D
@export var snd_hurt: AudioStreamPlayer
@export var snd_bell: AudioStreamPlayer
@export var snd_heartshot: AudioStreamPlayer
@export var soul_bullet: SoulBullet
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var invincible:bool=false
var g_velosity:float
var movement_locked:bool=false

## Purple soul: three (or more) parallel strings. The heart is constrained to
## one line; left/right moves along the line, up/down changes lanes.
var purple_active:bool=false
var purple_center:=Vector2.ZERO
var purple_angle:float=0.0
var purple_offsets:Array[float]=[]
var purple_lane:int=1
var purple_along:float=0.0
var purple_min_along:float=-200.0
var purple_max_along:float=200.0
var purple_switch_cd:float=0.0
var is_slow:bool=false:
	set(value):
		if value!=is_slow:
			is_slow=value
			slow_effect.show_effect(is_slow)
			


signal dead()

func _ready() -> void:
	hitbox.apply_damage.connect(apply_damage)
	soul_bullet=SOUL_BULLET.instantiate()
	soul_bullet.soul=self
	soul_bullet.z_index=z_index+1
	add_sibling.call_deferred(soul_bullet)
	_update_type()


## Swap the heart sprite to match the current soul mode. Called by the type
## setter and once on ready (the exported value may be assigned before the
## sprite child exists).
func _update_type() -> void:
	if texture:
		texture.texture = _heart_texture(type)
		if type==Type.YELLOW:
			texture.rotation=yellow_dir.angle()-PI/2
		else:
			texture.rotation=0

func _physics_process(delta: float) -> void:
	if movement_locked:
		g_velosity=0
		return
	velocity=Vector2.ZERO
	if !game or game.state==game.BattleState.ENEMY_TURN:
		if BattleInput.pressed(&"slow"):
			is_slow=true
		else:
			is_slow=false
		if type==Type.BLUE:
			velocity=move_blue(delta)
		elif type==Type.PURPLE:
			velocity=move_purple(delta)
		elif type==Type.GREEN:
			velocity=Vector2.ZERO
			move_green(delta)
		else:
			velocity=move_normal(delta)
			
		if type==Type.YELLOW:
			if BattleInput.just_pressed("accept"):
				if soul_bullet.avaliable and soul_bullet.in_visual(position):
					soul_bullet.spawn_bullet(position,yellow_dir)
					snd_heartshot.play()
	
	
	if type!=Type.PURPLE and type!=Type.GREEN:
		move_and_slide()
	
	#print(is_on_floor())

func move_init():
	g_velosity=0

func change_type(type_:Type):
	type=type_
	snd_bell.play()
	if type==Type.YELLOW:
		fx.rotation=yellow_dir.angle()-PI/2
	else:
		fx.rotation=0
	fx.texture= _heart_texture(type)
	fx.emitting=true

## Build centered lane offsets for `count` parallel strings.
## Soul.make_lane_offsets(1) -> [0.0]
## Soul.make_lane_offsets(3, 30) -> [-30.0, 0.0, 30.0]
static func make_lane_offsets(count: int, spacing: float = 30.0) -> Array[float]:
	var result: Array[float] = []
	var n := maxi(1, count)
	var start := -float(n - 1) * spacing * 0.5
	for i in n:
		result.append(start + float(i) * spacing)
	return result


## Put the soul on a set of parallel strings. `angle_deg` is measured from +X
## (positive = down-right); offsets are perpendicular lane offsets in pixels.
## `start_lane = -1` selects the middle string, which also works for one line.
func configure_purple(center: Vector2, angle_deg: float, offsets: Array[float],
		min_along: float, max_along: float, start_lane: int = -1) -> void:
	purple_center = center
	purple_angle = deg_to_rad(angle_deg)
	purple_offsets = offsets.duplicate()
	if purple_offsets.is_empty():
		purple_offsets.append(0.0)
	if start_lane < 0:
		start_lane = int(purple_offsets.size() / 2)
	purple_lane = clampi(start_lane, 0, purple_offsets.size() - 1)
	purple_min_along = min_along
	purple_max_along = max_along
	purple_along = 0.0
	purple_switch_cd = 0.0
	purple_active = true
	movement_locked = false
	change_type(Type.PURPLE)
	position = _purple_lane_origin(purple_lane)
	show()


func _purple_dir() -> Vector2:
	return Vector2.RIGHT.rotated(purple_angle)


func _purple_normal() -> Vector2:
	# Left normal: for a horizontal string this is (0, 1) (down), so a
	# negative offset is the upper lane, matching DDD's lineNO order.
	var dir := _purple_dir()
	return Vector2(-dir.y, dir.x)


func _purple_lane_origin(index: int) -> Vector2:
	if purple_offsets.is_empty():
		return purple_center
	return purple_center + _purple_normal() * purple_offsets[index]


## DDD's purple soul: no gravity, no diagonal movement. Left/right slides
## along the current string, up/down switches to the neighbouring string.
## The lane switch keeps the along-line coordinate and eases over ~3 frames.
func move_purple(delta: float) -> Vector2:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	if not purple_active or purple_offsets.is_empty():
		return Vector2.ZERO

	purple_switch_cd = maxf(0.0, purple_switch_cd - delta)
	var lane_count := purple_offsets.size()

	if BattleInput.just_pressed(&"up") and purple_lane > 0 and purple_switch_cd <= 0.0:
		purple_lane -= 1
		purple_switch_cd = 3.0 / 60.0
	elif BattleInput.just_pressed(&"down") and purple_lane < lane_count - 1 and purple_switch_cd <= 0.0:
		purple_lane += 1
		purple_switch_cd = 3.0 / 60.0

	var input_x := BattleInput.vector(&"left", &"right", &"up", &"down").x
	var speed := SLOW_SPEED if is_slow else NORMAL_SPEED
	purple_along = clampf(purple_along + input_x * speed * delta,
		purple_min_along, purple_max_along)

	var target := _purple_lane_origin(purple_lane) + _purple_dir() * purple_along
	# Snap horizontally, but ease the perpendicular lane change. This is the
	# direct equivalent of DDD's 3-frame Anim_Create on the y coordinate.
	if purple_switch_cd > 0.0:
		position = position.move_toward(target, 900.0 * delta)
	else:
		position = target
	return Vector2.ZERO

func move_blue(delta:float)->Vector2:
	motion_mode=CharacterBody2D.MOTION_MODE_GROUNDED
	var horizon_vel:float
	var g=gravity
	var soul_up:bool
	var soul_down:bool
	var soul_left:bool
	var soul_right:bool
	match g_dir:
		Dir.DOWN:
			up_direction=Vector2.UP
			soul_up=BattleInput.pressed(&"up")
			soul_down=BattleInput.pressed(&"down")
			soul_left=BattleInput.pressed(&"left")
			soul_right=BattleInput.pressed(&"right")
		Dir.UP:
			up_direction=Vector2.DOWN
			soul_up=BattleInput.pressed(&"down")
			soul_down=BattleInput.pressed(&"up")
			soul_left=BattleInput.pressed(&"right")
			soul_right=BattleInput.pressed(&"left")
		Dir.LEFT:
			up_direction=Vector2.RIGHT
			soul_up=BattleInput.pressed(&"right")
			soul_down=BattleInput.pressed(&"left")
			soul_left=BattleInput.pressed(&"up")
			soul_right=BattleInput.pressed(&"down")
		Dir.RIGHT:
			up_direction=Vector2.LEFT
			soul_up=BattleInput.pressed(&"left")
			soul_down=BattleInput.pressed(&"right")
			soul_left=BattleInput.pressed(&"down")
			soul_right=BattleInput.pressed(&"up")
	
	if soul_right:
		horizon_vel+=1
	if soul_left:
		horizon_vel+=-1
	if is_on_floor():
		if soul_up:
			g_velosity=-jump_speed
	else:
		if is_on_ceiling():
			g_velosity=0
		if  soul_up and g_velosity<0:
			g_velosity+=g*((g_velosity+jump_speed*1.05)/(jump_speed*1.05))*delta
		else:
			if g_velosity<0:
				g_velosity+=g*delta*2
			else:
				g_velosity+=g*delta
	
	if is_slow:
		horizon_vel*=SLOW_SPEED
	else:
		horizon_vel*=NORMAL_SPEED
		
	#print(soul_up,is_on_floor(),is_on_ceiling(),g_velosity)
	match g_dir:
		Dir.DOWN:
			return Vector2(horizon_vel,g_velosity)
		Dir.UP:
			return Vector2(-horizon_vel,-g_velosity)
		Dir.LEFT:
			return Vector2(-g_velosity,horizon_vel)
		Dir.RIGHT:
			return Vector2(g_velosity,-horizon_vel)
		_:
			return Vector2.ZERO


func move_normal(_delta)->Vector2:
	motion_mode=CharacterBody2D.MOTION_MODE_FLOATING
	var vel:Vector2
	vel=BattleInput.vector(&"left",&"right",&"up",&"down")

	if is_slow:
		vel*=SLOW_SPEED
	else:
		vel*=NORMAL_SPEED
	return vel
	
	
func move_green(delta)->void:
	motion_mode=CharacterBody2D.MOTION_MODE_FLOATING
	var vel:=BattleInput.vector(&"left",&"right",&"up",&"down").x

	if is_slow:
		vel*=SLOW_SPEED/NORMAL_SPEED
	else:
		vel*=NORMAL_SPEED/NORMAL_SPEED
	if game:
		game.shield_1.rotate(vel*delta*PI)

func _heart_texture(htype:Type)->Texture2D:
	match type:
		Type.BLUE:
			return TEX_BLUE
		Type.GREEN:
			return TEX_GREEN
		Type.YELLOW:
			return TEX_YELLOW
		Type.PURPLE:
			return TEX_PURPLE
		_:
			return TEX_RED


func apply_damage(damage:float):
	if !invincible:
		_hurt(damage)


func _hurt(damage:float):
	if damage>=player_status.hp:
		if damage/2<player_status.hp:
			player_status.hp=1
		else:
			player_status.hp-=damage
	else:
		player_status.hp-=damage
	if player_status.hp<=0:
		dead.emit()
		animation_player.play("dead")
		set_process_input(false)
		set_physics_process(false)
		await BattleClock.wait_seconds(4)
		queue_free()
		return
	snd_hurt.play()
	modulate.v=0.5
	invincible=true
	await BattleClock.wait_seconds(invincible_time)
	modulate.v=1
	invincible=false
