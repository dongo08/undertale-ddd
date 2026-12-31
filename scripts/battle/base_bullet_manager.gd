extends Node2D
class_name BaseEnemyTurnManager
const BASE_BULLET = preload("uid://dc41q0lfey1qr")
const EXPLODE_EFFECT = preload("uid://djpv4bs5mo5ui")
const SE_TAN_00 = preload("uid://oie1o8543ko7")
const 弹幕嗡声 = preload("uid://xuishfumuwcu")
const SE_TAN_02 = preload("uid://bhbpd23lvqvvc")
const SE_KIRA_00 = preload("uid://cjbaxfyappa1v")
const SE_LAZER_00 = preload("uid://cugl77ucc30lu")
const TOUHOU_BULLET = preload("uid://crb6x0kcty3wy")
const TH15_LASER = preload("res://scene/battle/bullets/th15_laser/th15_laser.tscn")
const TH15_CURVED_LASER = preload("res://scene/battle/bullets/th15_laser/th15_curved_laser.tscn")
const TH15_HEAD_LASER = preload("res://scene/battle/bullets/th15_laser/th15_head_laser.tscn")

@export var master: BattleManager
var bullets: Array[BaseBullet]
var polygon_tween: Tween
## 战斗框过渡的代次号（同上：有更新的过渡时让位）
var _polygon_trans_id: int = 0

var lu: Vector2
var ru: Vector2
var rd: Vector2
var ld: Vector2

signal finished(mgr:BaseEnemyTurnManager)

var _self_player:AudioStreamPlayer


# ── 生命周期 ──

func _ready() -> void:
	_self_player=AudioStreamPlayer.new()
	_self_player.bus="Sounds"
	add_child(_self_player)
	z_index=10

func start():
	_init_corners()
	

func end():
	finished.emit(self)
	#queue_free()


# ── 快捷方法 ──

func wait(t: float):
	# 按物理帧等（tick 驱动，回放才能逐帧重现）
	await BattleClock.wait_seconds(t)


## 按物理帧把一个数值属性平滑插值（线性，跟 tween 默认的 TRANS_LINEAR 一致）。
## gameplay 用的数值不能用 tween 驱动：tween 的起点会落在两个物理帧之间，
## 实测两次同样输入的运行会差出 0.6 tick，弹幕就对不上了。
func ramp_property(property: StringName, from: float, to: float, seconds: float) -> void:
	var ticks := BattleClock.seconds_to_ticks(seconds)
	if ticks <= 0:
		set(property, to)
		return
	var step := (to - from) / float(ticks)
	var value := from
	for i in ticks:
		value += step
		set(property, value)
		await get_tree().physics_frame
	set(property, to)

func get_soul_pos() -> Vector2:
	return master.soul.global_position

func get_frame_center() -> Vector2:
	return (lu + rd) / 2.0

func get_frame_rect() -> Dictionary:
	return {"left": lu.x, "right": ru.x, "top": lu.y, "bottom": ld.y}

func _init_corners():
	var p = get_battleframe_polygon()
	lu = p[0]
	ru = p[1]
	rd = p[2]
	ld = p[3]


# ── 灵魂控制 ──

func move_soul(pos: Vector2):
	if master.soul:
		master.soul.position = pos

func set_soul_mode(mode: Soul.Type,fx:bool=true):
	if fx:
		master.soul.change_type(mode)
	else:
		master.soul.type=mode

func set_soul_gravity(dir: Soul.Dir):
	master.soul.g_dir = dir

func lock_soul(locked: bool):
	master.soul.movement_locked = locked


# ── 子弹生成 ──

func spawn_base_bullet(pos: Vector2, direction: Vector2, speed: float = 300,lifetime:float=16):
	var bullet = BASE_BULLET.instantiate() as BaseBullet
	bullet.position = pos
	bullet.manager=self
	if bullet.get("direction")==null or bullet.get("speed")==null:
		push_warning("尝试生成没有带direction或speed的子弹")
	else:
		bullet.direction=direction
		bullet.speed=speed
	bullet.lifetime=lifetime
	
	add_child(bullet)
	
	bullets.append(bullet)
	return bullet

func spawn_touhou_bullet(kind_value: TouhouBullet.Kind, variant_value: TouhouBullet.Variant = TouhouBullet.Variant.WHITE,
		pos: Vector2 = Vector2.ZERO, direction_value: Vector2 = Vector2.DOWN,
		speed_value: float = 300.0, damage_value: float = 2.0, type_value: TouhouBullet.Type = TouhouBullet.Type.NORMAL) -> TouhouBullet:
	var bullet = TOUHOU_BULLET.instantiate() as TouhouBullet
	bullet.setup(kind_value, variant_value, pos, direction_value,
		speed_value, type_value,
		damage_value)
	bullet.manager=self
	add_child(bullet)
	
	bullets.append(bullet)
	return bullet


## 生成一发 TH15 风激光：预警 warn_time 秒 → 光束 fire_time 秒 → 淡出 fade_time 秒。
## origin 是发射点，angle 是光束方向（弧度，0 = 向右，PI/2 = 向下）；
## beam_width 既是判定宽度也是白色核心宽度；extend_speed > 0 时，光束头按该速度推进。
## linear_velocity（世界坐标 px/s）与 angular_velocity（rad/s）是“光头移动”参数：
## 两者任一非零时生成 Th15HeadLaser，发射点固定、光头按线速度前进并按角速度转向，
## 扫过的轨迹成为光束；都为零时仍是原来的直线型 Th15Laser。
## 颜色只是外观：glow_color 是外圈彩色，白芯用 Th15Laser 的 core_color。
func spawn_th15_laser(origin: Vector2, angle: float, beam_length: float,
		beam_width: float = 18.0, warn_time: float = 1.0, fire_time: float = 1.6,
		extend_speed: float = 0.0, damage: float = 2.0,
		linear_velocity: Vector2 = Vector2.ZERO, angular_velocity: float = 0.0,
		type: BaseBullet.Type = BaseBullet.Type.NORMAL,
		glow_color: Color = Color(1.0, 1.0, 1.0, 1.0), glow_width: float = 18.0,
		tail_retract_speed: float = 0.0, tail_delay: float = 0.0,
		tail_fade_length: float = 0.0) -> Th15Laser:
	var laser: Th15Laser
	if linear_velocity != Vector2.ZERO or not is_zero_approx(angular_velocity):
		var head := TH15_HEAD_LASER.instantiate() as Th15HeadLaser
		head.linear_velocity = linear_velocity
		head.angular_velocity = angular_velocity
		laser = head
	else:
		laser = TH15_LASER.instantiate() as Th15Laser
	laser.position = origin
	laser.rotation = angle
	laser.beam_length = beam_length
	laser.beam_width = beam_width
	laser.warn_time = warn_time
	laser.fire_time = fire_time
	laser.extend_speed = extend_speed
	laser.damage = damage
	laser.type = type
	laser.glow_color = glow_color
	laser.glow_width = glow_width
	laser.tail_retract_speed = tail_retract_speed
	laser.tail_delay = tail_delay
	laser.tail_fade_length = tail_fade_length
	laser.manager = self
	add_child(laser)
	bullets.append(laser)
	return laser


## 生成一发会拐弯的 TH15 曲线激光（「纯粹的疯狂」那种“へにょりレーザー”）。
## 中心线 = 基础方向 + 横向正弦偏移：
##   P(s) = (s, curve_amplitude * (sin(2πs / curve_wavelength + curve_phase) - sin(curve_phase)))
## curve_amplitude=0 就退化成直线；curve_phase 可让每条光线的起步弯向不同。
## 其余参数和 spawn_th15_laser 一致：预警 → 光束 → 淡出，extend_speed>0 时光头沿曲线推进。
func spawn_th15_curved_laser(origin: Vector2, angle: float, beam_length: float,
		curve_amplitude: float = 28.0, curve_wavelength: float = 150.0, curve_phase: float = 0.0,
		beam_width: float = 12.0, warn_time: float = 1.0, fire_time: float = 2.4,
		extend_speed: float = 0.0, damage: float = 2.0,
		type: BaseBullet.Type = BaseBullet.Type.NORMAL,
		glow_color: Color = Color(1.0, 0.16, 0.38, 1.0), glow_width: float = 14.0,
		tail_retract_speed: float = 0.0, tail_delay: float = 0.0,
		tail_fade_length: float = 0.0) -> Th15CurvedLaser:
	var laser := TH15_CURVED_LASER.instantiate() as Th15CurvedLaser
	laser.position = origin
	laser.rotation = angle
	laser.beam_length = beam_length
	laser.curve_amplitude = curve_amplitude
	laser.curve_wavelength = curve_wavelength
	laser.curve_phase = curve_phase
	laser.beam_width = beam_width
	laser.warn_time = warn_time
	laser.fire_time = fire_time
	laser.extend_speed = extend_speed
	laser.damage = damage
	laser.type = type
	laser.glow_color = glow_color
	laser.glow_width = glow_width
	laser.tail_retract_speed = tail_retract_speed
	laser.tail_delay = tail_delay
	laser.tail_fade_length = tail_fade_length
	laser.manager = self
	add_child(laser)
	bullets.append(laser)
	return laser


## 生成一发中心线完全自定义的 TH15 激光（同样有预警 → 光束 → 淡出、曲线判定）。
## points 是一串本地坐标的控制点；第一个点平移到发射点 origin，整条路径均匀缩放到
## beam_length 的弧长。smooth=true 用平滑的三次贝塞尔手柄，false 则按折线直连。
## points 至少 2 个；路径不要自交或急折到让判定带左右边相交。
func spawn_th15_custom_laser(origin: Vector2, angle: float, points: PackedVector2Array,
		beam_length: float, beam_width: float = 12.0, warn_time: float = 1.0,
		fire_time: float = 2.4, extend_speed: float = 0.0, damage: float = 2.0,
		type: BaseBullet.Type = BaseBullet.Type.NORMAL,
		glow_color: Color = Color(1.0, 0.16, 0.38, 1.0), glow_width: float = 14.0,
		smooth: bool = true, tail_retract_speed: float = 0.0, tail_delay: float = 0.0,
		tail_fade_length: float = 0.0) -> Th15CurvedLaser:
	var laser := TH15_CURVED_LASER.instantiate() as Th15CurvedLaser
	laser.position = origin
	laser.rotation = angle
	laser.beam_length = beam_length
	laser.set_custom_points(points, smooth)
	laser.beam_width = beam_width
	laser.warn_time = warn_time
	laser.fire_time = fire_time
	laser.extend_speed = extend_speed
	laser.damage = damage
	laser.type = type
	laser.glow_color = glow_color
	laser.glow_width = glow_width
	laser.tail_retract_speed = tail_retract_speed
	laser.tail_delay = tail_delay
	laser.tail_fade_length = tail_fade_length
	laser.manager = self
	add_child(laser)
	bullets.append(laser)
	return laser


func spawn_bullet_packed(packed:PackedScene):
	var bullet = packed.instantiate() as BaseBullet
	bullet.manager=self
	add_child(bullet)
	bullets.append(bullet)
	return bullet



func spawn_bullet_fan(origin: Vector2, dir: Vector2, spread: float, count: int, speed: float = 300, even:bool=false,lifetime:float=16)->Array[BaseBullet]:
	var group:Array[BaseBullet]
	if even and count>0:
		dir=dir.rotated(spread / float(count - 1)/2)
		for i in range(count-1): 
			var angle = dir.rotated((i - (count - 1) / 2.0) * spread / float(count - 1))
			group.append(spawn_base_bullet(origin, angle, speed,lifetime))
	else:
		for i in range(count):
			var angle = dir.rotated((i - (count - 1) / 2.0) * spread / float(count - 1))
			group.append(spawn_base_bullet(origin, angle, speed,lifetime))
	return group

func spawn_bullet_fan_packed(packed:PackedScene,origin: Vector2, dir: Vector2, spread: float, count: int, speed: float = 300, even:bool=false,lifetime:float=16)->Array[BaseBullet]:
	var group:Array[BaseBullet]
	if even and count>0:
		dir=dir.rotated(spread / float(count - 1)/2)
		for i in range(count-1): 
			var angle = dir.rotated((i - (count - 1) / 2.0) * spread / float(count - 1))
			var bullet = packed.instantiate() as BaseBullet
			bullet.position = origin
			bullet.manager=self
			if bullet.get("direction")==null or bullet.get("speed")==null:
				push_warning("尝试生成没有带direction或speed的子弹")
			else:
				bullet.direction=angle
				bullet.speed=speed
			if bullet.get("_center")!=null: 
				bullet._center=origin
			bullet.lifetime=lifetime
			add_child(bullet)
			bullets.append(bullet)
			group.append(bullet)

	else:
		for i in range(count):
			var angle = dir.rotated((i - (count - 1) / 2.0) * spread / float(count - 1))
			var bullet = packed.instantiate() as BaseBullet
			bullet.position = origin
			bullet.manager=self
			if bullet.get("direction")==null or bullet.get("speed")==null:
				push_warning("尝试生成没有带direction或speed的子弹")
			else:
				bullet.direction=angle
				bullet.speed=speed
			if bullet.get("_center")!=null: 
				bullet._center=origin
			bullet.lifetime=lifetime
			add_child(bullet)
			bullets.append(bullet)
			group.append(bullet)
	return group

func spawn_bullet_circle(center: Vector2, count: int, speed: float = 300, offset_angle: float = 0.0, bscale:Vector2=Vector2.ONE,change_rotate:bool=false,lifetime:float=16)->Array[BaseBullet]:
	var group:Array[BaseBullet]
	var step = TAU / count
	for i in range(count):
		var dir = Vector2.RIGHT.rotated(i * step + offset_angle)
		var a=spawn_base_bullet(center, dir, speed,lifetime)
		if change_rotate:
			a.rotation=i * step + offset_angle-PI/2
		a.scale=bscale
		group.append(a)
	return group

func spawn_bullet_circle_packed(packed:PackedScene,center: Vector2, count: int, speed: float = 300, offset_angle: float = 0.0, bscale:Vector2=Vector2.ONE,change_rotate:bool=false,lifetime:float=16)->Array[BaseBullet]:
	var group:Array[BaseBullet]
	var step = TAU / count
	for i in range(count):
		var dir = Vector2.RIGHT.rotated(i * step + offset_angle)
		var bullet = packed.instantiate() as BaseBullet
		bullet.position = center
		bullet.manager=self
		if bullet.get("direction")==null or bullet.get("speed")==null:
			push_warning("尝试生成没有带direction或speed的子弹")
		else:
			bullet.direction=dir
			bullet.speed=speed
		if bullet.get("_center")!=null: 
			bullet._center=center
		bullet.lifetime=lifetime
		if change_rotate:
			bullet.rotation=i * step + offset_angle-PI/2
		bullet.scale=bscale
		add_child(bullet)
		bullets.append(bullet)
		group.append(bullet)
	return group

# ── 战斗框 ──

func direction_to_soul(pos: Vector2) -> Vector2:
	return master.direction_to_soul(pos)

func get_battleframe_polygon() -> PackedVector2Array:
	return master.battle_frame_border.collision.polygon

func set_battleframe_polygon(polygon: PackedVector2Array):
	master.set_battleframe_polygon(polygon)

func set_battleframe_polygon_trans(
	polygon: PackedVector2Array = [Vector2(100, 260), Vector2(540, 260), Vector2(540, 440), Vector2(100, 440)],
	duration: float = 0.8
):
	if polygon_tween and polygon_tween.is_running():
		polygon_tween.kill()
	# 碰撞多边形是 gameplay（灵魂会撞它），逐 tick 插值，不能由 tween 驱动
	_polygon_trans_id += 1
	var my_id := _polygon_trans_id
	var from = get_battleframe_polygon()
	var ticks := BattleClock.seconds_to_ticks(duration)
	for i in ticks:
		if _polygon_trans_id != my_id:
			return
		var t := float(i + 1) / float(ticks)
		var eased := 1.0 - pow(1.0 - t, 2.0)
		if from.size() == polygon.size():
			var points := PackedVector2Array()
			for k in from.size():
				points.append(from[k].lerp(polygon[k], eased))
			set_battleframe_polygon(points)
		await get_tree().physics_frame
	set_battleframe_polygon(polygon)

func play_sound(stream: AudioStream, from_offset: float = 0, volume_db: float = 0, pitch_scale: float = 1.0):
	master.play_bullet_sound(stream,from_offset,volume_db,pitch_scale)

func self_play_sound(stream: AudioStream, from_offset: float = 0, volume_db: float = 0, pitch_scale: float = 1.0):
	_self_player.stream=stream
	_self_player.volume_db=volume_db
	_self_player.pitch_scale=pitch_scale
	_self_player.play(from_offset)

func create_explode_effect(pos:Vector2 ,explode_scale:Vector2=Vector2.ONE):
	var ex=EXPLODE_EFFECT.instantiate() as Node2D
	ex.scale=explode_scale
	ex.position=pos
	add_child(ex)

func create_physics_tween()->Tween:
	return create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	
func get_visible_rect()->Rect2:
	if master:
		return master.get_visible_rect()
	return get_tree().root.get_visible_rect()
	
func shake_camera(strength: float = 6.0, seconds: float = 0.4)->void:
	if master:
		master.shake_camera(strength,seconds)

func enter_purple_soul(center: Vector2, angle_deg: float, offsets: Array[float],min_along: float, max_along: float, start_lane: int = -1) -> Node2D:
	if master:
		return master.enter_purple_soul(center, angle_deg, offsets,min_along, max_along, start_lane)
	return null

func enter_green_soul() -> void:
	if master:
		master.enter_green_soul()
