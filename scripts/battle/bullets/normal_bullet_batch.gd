extends Node2D
class_name NormalBulletBatch

## NormalBullet 的批量后端（lv1 的 round2/4/7/8/9 已接）。
## 一回合一个本节点；每 tick 从生弹脚本 append 进来的弹都放在数据数组里，
## 不再为每颗弹建 Area2D/Sprite2D/碰撞节点。
##
## 支持：
##   * 线速度、角速度、加速度（和 scripts/battle/bullets/normal_bullet.gd 同一套更新顺序）
##   * round2/round7 的弯弹 mover（Motion.ROUND3_CURVE / ROUND7_CURVE）
##   * 寿命、出屏裁剪；autofree=false 时不做屏幕裁剪，只等寿命
##   * NORMAL / BLUE / ORANGE / RED 命中规则；hit_destory=true 时命中的最高伤害候选当 tick 移除
##   * 逐颗 scale（同时缩视觉与判定半径）、rotation、modulate、type、damage
##   * 返回 BulletRef 句柄，运行中可改上面的逐颗参数
##   * 外观从 level1 的 normal_bullet.tscn 模板读取：贴图、Sprite2D 的 offset/scale、判定半径、
##     默认 damage（改模板后新进程/新场景首次建批次时自动读到）
## 暂不支持：多份不同模板/贴图同时在一个批次里（TEMPLATE 目前固定一份，换贴图要先加 spec 参数）；
## 多帧动画、非圆判定。


const TEMPLATE := preload("res://scene/battle/levels/level1/bullet/normal_bullet.tscn")
## MultiMesh 2D transform（8 float，2×4 行主序）+ instance color（4 float）
const STRIDE := 12
const MIN_CAPACITY := 64

## 轨迹类型：普通直弹 / round2 的 ROUND_2_BULLET（round3_bullet.gd）/ round7 的弯弹。
enum Motion { LINEAR, ROUND3_CURVE, ROUND7_CURVE }

var master: BattleManager

## 每颗批次弹的轻量句柄（RefCounted，不是 Node）。spawn_* 返回它，
## 之后的 delayed 变速/转向/改色/改类型就写句柄上的属性，直接落到数组里：
##     var b = spawn_normal_bullet_batch(pos, dir, 200)
##     ...
##     b.linear_velocity = b.linear_velocity.rotated(PI)
##     b.angular_velocity = 2.0
##     b.modulate = Color.ORANGE
##     b.type = BaseBullet.Type.BLUE
## 弹被寿命/出屏移除后句柄自动失效（alive=false），读写不再有副作用。
class BulletRef extends RefCounted:
	var slot: int = -1
	var alive: bool = true
	var _batch = null

	var linear_velocity: Vector2:
		get:
			return _batch._velocities[slot] if alive and _batch != null else Vector2.ZERO
		set(value):
			if alive and _batch != null:
				_batch._velocities[slot] = value
	var angular_velocity: float:
		get:
			return _batch._angular_velocities[slot] if alive and _batch != null else 0.0
		set(value):
			if alive and _batch != null:
				_batch._angular_velocities[slot] = value
	var acceleration: Vector2:
		get:
			return _batch._accelerations[slot] if alive and _batch != null else Vector2.ZERO
		set(value):
			if alive and _batch != null:
				_batch._accelerations[slot] = value
	var rotation: float:
		get:
			return _batch._rotations[slot] if alive and _batch != null else 0.0
		set(value):
			if alive and _batch != null:
				_batch._rotations[slot] = value
	var scale: float:
		get:
			return _batch._scales[slot] if alive and _batch != null else 1.0
		set(value):
			if alive and _batch != null:
				_batch._scales[slot] = value
	var type: int:
		get:
			return _batch._types[slot] if alive and _batch != null else BaseBullet.Type.NORMAL
		set(value):
			if alive and _batch != null:
				_batch._types[slot] = value
	var damage: float:
		get:
			return _batch._damages[slot] if alive and _batch != null else 0.0
		set(value):
			if alive and _batch != null:
				_batch._damages[slot] = value
	var lifetime: float:
		get:
			return _batch._lifetimes[slot] if alive and _batch != null else 0.0
		set(value):
			if alive and _batch != null:
				_batch._lifetimes[slot] = value
	var position: Vector2:
		get:
			return _batch._positions[slot] if alive and _batch != null else Vector2.ZERO
		set(value):
			if alive and _batch != null:
				_batch._positions[slot] = value
	var modulate: Color:
		get:
			if not alive or _batch == null:
				return Color.WHITE
			var c: Color = _batch._colors[slot]
			return c.linear_to_srgb() if _batch._hdr_2d else c
		set(value):
			if alive and _batch != null:
				_batch._colors[slot] = value.srgb_to_linear() if _batch._hdr_2d else value

	var hit_destory: bool:
		get:
			return _batch._hit_destory[slot] != 0 if alive and _batch != null else false
		set(value):
			if alive and _batch != null:
				_batch._hit_destory[slot] = 1 if value else 0
	var autofree: bool:
		get:
			return _batch._autofree[slot] != 0 if alive and _batch != null else true
		set(value):
			if alive and _batch != null:
				_batch._autofree[slot] = 1 if value else 0

	## 和节点版 BaseBullet.disable_collision() 同名：弯弹的 spawn 里会用到。
	func disable_collision() -> void:
		if alive and _batch != null:
			_batch._collidable[slot] = 0

	func _init(batch, index: int) -> void:
		_batch = batch
		slot = index


var _positions := PackedVector2Array()
var _velocities := PackedVector2Array()
var _angular_velocities := PackedFloat64Array()
var _accelerations := PackedVector2Array()
var _lifetimes := PackedFloat64Array()
var _damages := PackedFloat64Array()
## 根节点 scale（等比，0.5/0.75 等；同时缩视觉和判定半径）、rotation（只影响贴图朝向）
var _scales := PackedFloat64Array()
var _rotations := PackedFloat64Array()
var _types := PackedInt32Array()
## 存的是已经按 HDR 2D 处理过、可以直接写进 instance color 的颜色
var _colors := PackedColorArray()
## 每颗弹从哪个物理帧开始可移动/命中。
## - 在 manager 的 _physics_process 里生弹（round4/8）：旧版新 add_child 的弹
##   本帧不会跑，所以从下一帧开始（defer_to_next_tick=true，默认）。
## - 在 physics_frame 信号里由协程生弹（round9 的 generate_circle_bullet）：
##   旧版新弹本帧就会跑，调用时传 defer_to_next_tick=false。
var _active_from_frame := PackedInt32Array()
## 命中从出生 frame+1 起才生效（物理服务器也要过一帧才把它交给旧 Hitbox）。
var _hittable_from_frame := PackedInt32Array()
## 弯弹 mover 的逐颗状态（直弹槽位里这些是默认值，不使用）。
var _motions := PackedInt32Array()
var _curve_directions := PackedVector2Array()
var _curve_speeds := PackedFloat64Array()
var _curve_offsets := PackedFloat64Array()
var _offset_speeds := PackedFloat64Array()
var _to_right := PackedByteArray()
var _off_v := PackedFloat64Array()
var _collidable := PackedByteArray()
## BaseBullet 的两个导出开关：命中是否销毁、是否按屏幕矩形自动裁剪。
var _hit_destory := PackedByteArray()
var _autofree := PackedByteArray()
## _step 里命中寿命/出屏裁剪的弹先标死，整轮扫完再一次性压实（避免同一 tick 大量
## 出屏弹逐颗 _remove 把数组反复移位成 O(k*N)）。
var _dead := PackedByteArray()
var _dead_count: int = 0
## 和数组同槽位（容量长度）；删除时移位并更新剩下句柄的 slot。
var _refs: Array = []
var _count: int = 0

var _mm: MultiMesh
var _buffer := PackedFloat32Array()
var _capacity: int = 0

var _texture_size := Vector2.ZERO
var _draw_size := Vector2.ZERO
var _sprite_offset := Vector2.ZERO
var _radius: float = 9.0
var _default_damage: float = 2.0
var _hdr_2d := false

static var _template_info_cache: Dictionary = {}
static var _render_texture: ImageTexture


static func _template_info() -> Dictionary:
	if _template_info_cache.is_empty():
		var t = TEMPLATE.instantiate()
		var spr := t.get_node("Sprite2D") as Sprite2D
		var col := t.get_node("CollisionShape2D") as CollisionShape2D
		var circle := col.shape as CircleShape2D
		_template_info_cache = {
			"texture": spr.texture,
			"texture_size": spr.texture.get_size(),
			"sprite_offset": spr.position,
			"sprite_scale": spr.scale,
			"radius": circle.radius,
			"damage": float(t.get("damage")),
		}
		t.free()
	return _template_info_cache


func _ready() -> void:
	var info := _template_info()
	_texture_size = info.texture_size
	_draw_size = info.texture_size * info.sprite_scale
	_sprite_offset = info.sprite_offset
	_radius = info.radius
	_default_damage = info.damage
	_hdr_2d = bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", true))

	if _render_texture == null:
		var img: Image = (info.texture as Texture2D).get_image()
		# QuadMesh 的 V 方向和 Sprite2D 相反，不翻的话火焰贴图会上下颠倒
		img.flip_y()
		_render_texture = ImageTexture.create_from_image(img)

	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm.mesh = quad
	_mm.instance_count = 0
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance2D.new()
	mmi.name = "NormalBatchRender"
	mmi.multimesh = _mm
	mmi.texture = _render_texture
	add_child(mmi)


## 追加一颗直弹。velocity = direction * speed（旧方向不一定归一化）。
## 返回 BulletRef 句柄：弹还活着时可以随时改
## linear_velocity / angular_velocity / acceleration / rotation / scale / type /
## modulate / damage / lifetime / position。
func spawn_bullet(pos: Vector2, velocity: Vector2, lifetime: float = 16.0,
		damage: float = -1.0, angular_velocity: float = 0.0,
		acceleration: Vector2 = Vector2.ZERO, scale: float = 1.0,
		rotation: float = 0.0, type: int = BaseBullet.Type.NORMAL,
		modulate: Color = Color.WHITE, defer_to_next_tick: bool = true,
		motion: int = Motion.LINEAR, curve_direction: Vector2 = Vector2.ZERO,
		curve_speed: float = 0.0, to_right: bool = true, offset_speed: float = 1.0,
		collidable: bool = true, hit_destory: bool = false,
		autofree: bool = true) -> BulletRef:
	var i := _count
	if damage < 0.0:
		damage = _default_damage
	# 旧 Sprite2D.modulate 在 HDR 2D 下由引擎线性化；MultiMesh.instance color 是裸数据。
	var render_color := modulate.srgb_to_linear() if _hdr_2d else modulate
	var frame := Engine.get_physics_frames()
	var active_from := frame + (1 if defer_to_next_tick else 0)
	var hit_from := frame + 1
	var initial_off_v := 0.08 if motion == Motion.ROUND7_CURVE else 0.0
	if i < _positions.size():
		_positions[i] = pos
		_velocities[i] = velocity
		_angular_velocities[i] = angular_velocity
		_accelerations[i] = acceleration
		_lifetimes[i] = lifetime
		_damages[i] = damage
		_scales[i] = scale
		_rotations[i] = rotation
		_types[i] = type
		_colors[i] = render_color
		_active_from_frame[i] = active_from
		_hittable_from_frame[i] = hit_from
		_motions[i] = motion
		_curve_directions[i] = curve_direction
		_curve_speeds[i] = curve_speed
		_curve_offsets[i] = 0.0
		_offset_speeds[i] = offset_speed
		_to_right[i] = 1 if to_right else 0
		_off_v[i] = initial_off_v
		_collidable[i] = 1 if collidable else 0
		_hit_destory[i] = 1 if hit_destory else 0
		_autofree[i] = 1 if autofree else 0
		_dead[i] = 0
	else:
		_positions.append(pos)
		_velocities.append(velocity)
		_angular_velocities.append(angular_velocity)
		_accelerations.append(acceleration)
		_lifetimes.append(lifetime)
		_damages.append(damage)
		_scales.append(scale)
		_rotations.append(rotation)
		_types.append(type)
		_colors.append(render_color)
		_active_from_frame.append(active_from)
		_hittable_from_frame.append(hit_from)
		_motions.append(motion)
		_curve_directions.append(curve_direction)
		_curve_speeds.append(curve_speed)
		_curve_offsets.append(0.0)
		_offset_speeds.append(offset_speed)
		_to_right.append(1 if to_right else 0)
		_off_v.append(initial_off_v)
		_collidable.append(1 if collidable else 0)
		_hit_destory.append(1 if hit_destory else 0)
		_autofree.append(1 if autofree else 0)
		_dead.append(0)
	var ref := BulletRef.new(self, i)
	if i < _refs.size():
		_refs[i] = ref
	else:
		_refs.append(ref)
	_count += 1
	return ref


## 弯弹入口（兼容 round2 的 ROUND_2_BULLET / round7 的 ROUND_7_BULLET）。
## motion 选 Motion.ROUND3_CURVE 或 Motion.ROUND7_CURVE；轨迹公式和对应节点脚本逐 tick 一致。
func spawn_curved_bullet(motion_kind: int, pos: Vector2, direction: Vector2, speed: float,
		lifetime: float, to_right: bool = true, offset_speed: float = 1.0,
		scale: float = 1.0, rotation: float = 0.0,
		type: int = BaseBullet.Type.NORMAL, modulate: Color = Color.WHITE,
		collidable: bool = true, defer_to_next_tick: bool = true,
		hit_destory: bool = false, autofree: bool = true) -> BulletRef:
	return spawn_bullet(pos, direction * speed, lifetime, -1.0, 0.0, Vector2.ZERO,
		scale, rotation, type, modulate, defer_to_next_tick, motion_kind,
		direction, speed, to_right, offset_speed, collidable, hit_destory, autofree)


func active_count() -> int:
	return _count


func _physics_process(delta: float) -> void:
	if master == null:
		return
	# 和旧链路同一 tick 对位：先判上一 tick 位置有没有重叠（Hitbox 在子弹移动前结算），
	# 再推进本 tick 的寿命/裁剪/运动。
	_resolve_hits()
	_step(delta)
	_paint()


func _resolve_hits() -> void:
	if master == null or master.soul == null:
		return
	var hitbox = master.soul.hitbox
	if hitbox == null or not is_instance_valid(hitbox):
		return
	var shape_node := hitbox.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		return
	var hit_circle := shape_node.shape as CircleShape2D
	if hit_circle == null:
		return
	var hit_scale := shape_node.global_transform.get_scale()
	var hit_radius := hit_circle.radius * maxf(absf(hit_scale.x), absf(hit_scale.y))
	var hit_center: Vector2 = shape_node.global_position
	var body = hitbox.master
	var is_move := false
	if body != null:
		is_move = body.get_real_velocity().length() > 0.01
	var normal_damage := 0.0
	var orange_damage := 0.0
	var blue_damage := 0.0
	# 每类最高伤害候选的下标；旧 Hitbox 的 hit_destory 就发生在“选中它”的那一下。
	var normal_candidate := -1
	var orange_candidate := -1
	var blue_candidate := -1
	var has_red := false
	var frame := Engine.get_physics_frames()
	for i in _count:
		if frame < _hittable_from_frame[i]:
			continue
		if _collidable[i] == 0:
			continue
		var bullet_type := _types[i]
		if bullet_type == BaseBullet.Type.BLUE and not is_move:
			continue
		if bullet_type == BaseBullet.Type.ORANGE and is_move:
			continue
		# 根节点 scale 同时缩碰撞圆：旧版 scale *= 0.75 的判定半径也是 9*0.75
		var reach := _radius * _scales[i] + hit_radius
		if _positions[i].distance_squared_to(hit_center) > reach * reach:
			continue
		match bullet_type:
			BaseBullet.Type.NORMAL:
				if normal_candidate < 0 or _damages[i] > normal_damage:
					normal_damage = _damages[i]
					normal_candidate = i
			BaseBullet.Type.ORANGE:
				if orange_candidate < 0 or _damages[i] > orange_damage:
					orange_damage = _damages[i]
					orange_candidate = i
			BaseBullet.Type.BLUE:
				if blue_candidate < 0 or _damages[i] > blue_damage:
					blue_damage = _damages[i]
					blue_candidate = i
			BaseBullet.Type.RED:
				has_red = true
	if has_red:
		hitbox.apply_damage.emit(99999999.0)
		return
	var damage := normal_damage
	if orange_damage > damage:
		damage = orange_damage
	if blue_damage > damage:
		damage = blue_damage
	# 旧 Hitbox 对每类只选最高伤害的一颗（等伤取先遇到的）；hit_destory 的当场销毁。
	# 所以每 tick 每类最多删一颗，剩下的等下一 tick，和旧的逐 tick 节奏一致。
	var to_remove: Array[int] = []
	if normal_candidate >= 0 and _hit_destory[normal_candidate] != 0:
		to_remove.append(normal_candidate)
	if orange_candidate >= 0 and _hit_destory[orange_candidate] != 0:
		to_remove.append(orange_candidate)
	if blue_candidate >= 0 and _hit_destory[blue_candidate] != 0:
		to_remove.append(blue_candidate)
	if not to_remove.is_empty():
		to_remove.sort()
		for k in range(to_remove.size() - 1, -1, -1):
			_remove(to_remove[k])
	# damage 用删之前的候选值；hit_destory=false 的弹下一 tick 还在，会继续命中，
	# 但 Soul.apply_damage 在无敌帧里会忽略，和旧版一致。
	if damage > 0.0:
		hitbox.apply_damage.emit(damage)


func _step(delta: float) -> void:
	var visible_rect: Rect2 = master.get_visible_rect()
	var cull_half := _texture_size * 0.5
	var cull_size := _texture_size
	var frame := Engine.get_physics_frames()
	var i := 0
	while i < _count:
		if frame < _active_from_frame[i]:
			# 生弹当 tick 还未轮到它（见 _active_from_frame 的注释）
			i += 1
			continue
		var motion := _motions[i]
		if motion == Motion.LINEAR:
			# NormalBullet：先 super（寿命/出屏裁剪），再走线速度/角速度/加速度
			var life := _lifetimes[i] - delta
			if life < 0.0:
				_dead[i] = 1
				_dead_count += 1
				i += 1
				continue
			_lifetimes[i] = life
			var pos := _positions[i]
			# BaseBullet 的旧出屏裁剪：Rect2(position + sprite.get_rect().position, size)，
			# sprite.get_rect() 不含 Sprite2D 的 offset/scale/rotation。
			if _autofree[i] != 0 and not Rect2(pos - cull_half, cull_size).intersects(visible_rect):
				_dead[i] = 1
				_dead_count += 1
				i += 1
				continue
			var vel := _velocities[i]
			var av := _angular_velocities[i]
			if av != 0.0:
				vel = vel.rotated(av * delta)
			var acc := _accelerations[i]
			if acc != Vector2.ZERO:
				vel += acc * delta
			_velocities[i] = vel
			_positions[i] = pos + vel * delta
			i += 1
			continue

		# round3_bullet.gd / round_7_bullet.gd：先按 offset 弯轨迹移动并转向，再 super（寿命/裁剪）。
		var dir := _curve_directions[i]
		var bullet_speed := _curve_speeds[i]
		var offset := _curve_offsets[i]
		var sign := -1.0 if _to_right[i] != 0 else 1.0
		var curve_pos := _positions[i]
		if motion == Motion.ROUND3_CURVE:
			offset += delta * 0.018 * bullet_speed * _offset_speeds[i]
			var heading := dir.rotated(offset * sign)
			curve_pos += (dir * bullet_speed + heading * 100.0) * delta
			_rotations[i] = heading.angle()
		else:
			var off_v := _off_v[i]
			offset += delta * off_v * bullet_speed * _offset_speeds[i]
			off_v = maxf(0.0, off_v * 0.981)
			_off_v[i] = off_v
			var off_angle := offset * sign
			curve_pos += (dir * bullet_speed + Vector2.DOWN.rotated(off_angle) * bullet_speed * 25.0 * off_v) * delta
			_rotations[i] = dir.rotated(off_angle).angle()
		_curve_offsets[i] = offset
		_positions[i] = curve_pos
		var curve_life := _lifetimes[i] - delta
		if curve_life < 0.0:
			_dead[i] = 1
			_dead_count += 1
			i += 1
			continue
		_lifetimes[i] = curve_life
		if _autofree[i] != 0 and not Rect2(curve_pos - cull_half, cull_size).intersects(visible_rect):
			_dead[i] = 1
			_dead_count += 1
			i += 1
			continue
		i += 1
	if _dead_count > 0:
		_compact()


## _step 标记的寿命/裁剪死弹一次性压实：保持数组顺序、更新存活句柄的 slot。
func _compact() -> void:
	var old_count := _count
	var w := 0
	for i in old_count:
		if _dead[i] != 0:
			var dead_ref = _refs[i]
			if dead_ref != null:
				dead_ref.alive = false
				dead_ref.slot = -1
				dead_ref._batch = null
			continue
		if w != i:
			_positions[w] = _positions[i]
			_velocities[w] = _velocities[i]
			_angular_velocities[w] = _angular_velocities[i]
			_accelerations[w] = _accelerations[i]
			_lifetimes[w] = _lifetimes[i]
			_damages[w] = _damages[i]
			_scales[w] = _scales[i]
			_rotations[w] = _rotations[i]
			_types[w] = _types[i]
			_colors[w] = _colors[i]
			_active_from_frame[w] = _active_from_frame[i]
			_hittable_from_frame[w] = _hittable_from_frame[i]
			_motions[w] = _motions[i]
			_curve_directions[w] = _curve_directions[i]
			_curve_speeds[w] = _curve_speeds[i]
			_curve_offsets[w] = _curve_offsets[i]
			_offset_speeds[w] = _offset_speeds[i]
			_to_right[w] = _to_right[i]
			_off_v[w] = _off_v[i]
			_collidable[w] = _collidable[i]
			_hit_destory[w] = _hit_destory[i]
			_autofree[w] = _autofree[i]
			_refs[w] = _refs[i]
		_dead[w] = 0
		var moved = _refs[w]
		if moved != null:
			moved.slot = w
		w += 1
	for j in range(w, old_count):
		_refs[j] = null
		_dead[j] = 0
	_count = w
	_dead_count = 0


func _remove(i: int) -> void:
	var dead = _refs[i]
	if dead != null:
		dead.alive = false
		dead.slot = -1
		dead._batch = null
	_count -= 1
	for j in range(i, _count):
		_positions[j] = _positions[j + 1]
		_velocities[j] = _velocities[j + 1]
		_angular_velocities[j] = _angular_velocities[j + 1]
		_accelerations[j] = _accelerations[j + 1]
		_lifetimes[j] = _lifetimes[j + 1]
		_damages[j] = _damages[j + 1]
		_scales[j] = _scales[j + 1]
		_rotations[j] = _rotations[j + 1]
		_types[j] = _types[j + 1]
		_colors[j] = _colors[j + 1]
		_active_from_frame[j] = _active_from_frame[j + 1]
		_hittable_from_frame[j] = _hittable_from_frame[j + 1]
		_motions[j] = _motions[j + 1]
		_curve_directions[j] = _curve_directions[j + 1]
		_curve_speeds[j] = _curve_speeds[j + 1]
		_curve_offsets[j] = _curve_offsets[j + 1]
		_offset_speeds[j] = _offset_speeds[j + 1]
		_to_right[j] = _to_right[j + 1]
		_off_v[j] = _off_v[j + 1]
		_collidable[j] = _collidable[j + 1]
		_hit_destory[j] = _hit_destory[j + 1]
		_autofree[j] = _autofree[j + 1]
		_dead[j] = _dead[j + 1]
		_refs[j] = _refs[j + 1]
		var moved = _refs[j]
		if moved != null:
			moved.slot = j
	if _count < _refs.size():
		_refs[_count] = null
		_dead[_count] = 0


## 清空本批次所有子弹（soul bomb 的全屏清弹）。返回删除的弹数；句柄全部失效。
## play_anim 是 API 对称参数：NormalBullet 节点的 destroy_animate() 是空实现
## （旧节点版命中也是瞬间消失），所以这里没有可播的销毁动画，仍然立即移除。
func clear(play_anim: bool = false) -> int:
	if play_anim:
		pass
	var removed := _count
	for i in _count:
		var ref = _refs[i]
		if ref != null:
			ref.alive = false
			ref.slot = -1
			ref._batch = null
			_refs[i] = null
		_dead[i] = 0
	_count = 0
	_dead_count = 0
	if _mm != null:
		_mm.visible_instance_count = 0
	return removed


## 兼容 GDScript 容器风格的别名。
func clear_all(play_anim: bool = false) -> int:
	return clear(play_anim)


## 删除“子弹判定圆”和清除圆有重叠的弹（炸弹圈）。参数是炸弹的圆心 / 半径（世界坐标）。
## 不看 collidable：已被关判定但还在飞、还在画面里的弹也会被清掉。
## 一次扫描标记 + 一次 _compact，批量删也是 O(N)；返回删除的弹数，存活句柄 slot 会更新。
## play_anim 同 clear()：NormalBullet 没有销毁动画，true 也只做立即移除。
func erase_circle(center: Vector2, radius: float, play_anim: bool = false) -> int:
	if play_anim:
		pass
	if _count == 0:
		return 0
	var old_count := _count
	var marked := 0
	for i in old_count:
		var reach := radius + _radius * _scales[i]
		if _positions[i].distance_squared_to(center) <= reach * reach:
			_dead[i] = 1
			marked += 1
	if marked == 0:
		return 0
	_dead_count = marked
	_compact()
	return old_count - _count


func _exit_tree() -> void:
	# 回合结束时还拿着句柄的协程/脚本不会崩：句柄失效，读默认值、写无害。
	for r in _refs:
		if r != null:
			r.alive = false
			r.slot = -1
			r._batch = null


func _paint() -> void:
	if _count == 0:
		if _mm != null:
			_mm.visible_instance_count = 0
		return
	_ensure_capacity(_count)
	var buf: PackedFloat32Array = _buffer
	var base_w := _draw_size.x
	var base_h := _draw_size.y
	for i in _count:
		var s := _scales[i]
		var rot := _rotations[i]
		var cs := cos(rot)
		var sn := sin(rot)
		var w := base_w * s
		var h := base_h * s
		# 旧 Sprite2D：子弹根节点 rotation 旋转子节点 offset 和贴图；scale 等比缩放两者。
		var origin := _positions[i] + (_sprite_offset * s).rotated(rot)
		var color := _colors[i]
		var o := i * STRIDE
		# MultiMesh buffer 2D：row0 = [xx, yx, 0, ox]，row1 = [xy, yy, 0, oy]
		buf[o] = cs * w
		buf[o + 1] = -sn * h
		buf[o + 2] = 0.0
		buf[o + 3] = origin.x
		buf[o + 4] = sn * w
		buf[o + 5] = cs * h
		buf[o + 6] = 0.0
		buf[o + 7] = origin.y
		buf[o + 8] = color.r
		buf[o + 9] = color.g
		buf[o + 10] = color.b
		buf[o + 11] = color.a
	_buffer = buf
	_mm.buffer = buf
	_mm.visible_instance_count = _count


func _ensure_capacity(needed: int) -> void:
	if needed <= _capacity:
		return
	var cap := maxi(MIN_CAPACITY, _capacity)
	while cap < needed:
		cap *= 2
	_capacity = cap
	_mm.instance_count = cap
	_buffer.resize(cap * STRIDE)
	_buffer.fill(0.0)
	_mm.visible_instance_count = 0
