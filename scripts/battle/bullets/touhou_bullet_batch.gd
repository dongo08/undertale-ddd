extends Node2D
class_name TouhouBulletBatch

## 东方弹幕批处理：一个敌人回合里只建一个 TouhouBulletBatch，
## 每波弹用数据数组保存（TouhouBulletBatch.Wave），不再为每颗弹建
## Area2D / Sprite2D / CollisionShape2D 节点。
##
## 目前支持 TouhouBullet.BULLETS 表里的全部弹型（黑白两版）：
##   * 静态贴图，以及会自转的 BIG_BALL / SMALL_STAR / BIG_STAR
##     （spin_angle 按弹型自带 spin * spin_dir + spin_speed 每 tick 累计）
##   * 多帧动画的 FIRE（frames / fps 推进，按帧裁贴图区域；gray 材质照旧由 material_for 选）
##   * 弹型自带 hitbox_offset（FIRE 的判定中心往上 4px）；大玉 0.2s 缩没的消失动画
##   * spawn_bullet 单颗：和 NormalBullet 同一套 linear_velocity / angular_velocity / acceleration
##   * spawn_ring 一圈：保留旧的圆心轨道模型（center/rel/angles + angular_v），旧 s2 关卡行为不变
##   * 圆形判定：NORMAL / BLUE / ORANGE（RED 只做了接触秒杀，没在 s2 用到）
##   * 贴图、材质、半径、自转、动画参数都从 TouhouBullet.BULLETS 里读，不在本文件再抄一份
##
## 设计上的边界：
##   * 不走物理服务器：每 tick 由本节点一个 _physics_process 统一推进，
##     然后只对 Soul 的 Hitbox 做一次距离平方比较——不再是每颗弹一个 Area2D。
##   * 渲染用 MultiMeshInstance2D：每组（弹型、材质）一个 MultiMesh；
##     每颗弹的 transform + color 直接写 MultiMesh.buffer。
##   * 每波弹的逐颗参数（类型、颜色、材质、速度等）是整波一起改：
##     原脚本里“for b in g: b.speed = x”的写法变成“g.speed = x”。
##     真要逐颗微调时再给 Wave 加 per-bullet 数组，别在热循环里用 GDScript 回调。
##   * 激光、可破坏弹、逐颗信号仍走原来的节点弹。
##   * 自转 / 动画按波统一推进（同波所有弹同相）；逐颗自定义 spin_speed 还不支持。


const BULLET := preload("res://scene/battle/bullets/touhou_bullet/touhou_bullet.gd")
## MultiMesh 2D transform（8 float，2×4 行主序）+ instance color（4 float）
const STRIDE := 12
const MIN_CAPACITY := 64

## 所在的战斗（用来取可见矩形和 Soul / Hitbox；生命周期跟着生它的回合 manager）
var master: BattleManager

var _waves: Array[Wave] = []
var _groups: Dictionary = {}
var _quad: QuadMesh
## HDR 2D 下普通 CanvasItem.modulate 会由引擎从 sRGB 转到线性再进 shader；
## MultiMesh 的 instance color 是裸数据，不经过这一步，所以要自己转，
## 否则黄色弹的绿通道会比旧节点弹明显偏亮（实测 old G=168 vs new G=228）。
var _hdr_2d := false

static var _region_texture_cache: Dictionary = {}


class Wave extends RefCounted:
	## 一波同弹型、同材质、整波同参数的弹（= 旧 spawn_bullet_circle_packed 的一圈）。
	## 数组里前 count 个是活着的（含正在播放消失动画的 dying 弹）；
	## 删除会移位数组，索引没有稳定身份，外部只认这一整个 Wave。

	const HIT_TIME := 0.15
	const DYING_ALPHA_FROM := 0.5

	var kind: int = 0
	var variant: int = 0
	var center := Vector2.ZERO
	var modulate := Color.WHITE
	var speed: float = 300.0
	var angular_v: float = 0.0
	var type: int = 0
	var damage: float = 2.0
	var hit_destory: bool = true
	var material: Material
	var radius: float = 3.0
	var cell: int = 16
	## TouhouBullet 的同名接口：spin_dir=0 关掉弹型默认自转，spin_speed 在其上叠加。
	var spin_dir: float = 1.0
	var spin_speed: float = 0.0
	## 当前精灵自转（弧度）；由批次按 kind 自带 spin 每物理 tick 累计。
	var spin_angle: float = 0.0
	var _kind_spin: float = 0.0
	## 多帧动画（FIRE：4 帧横向排开）状态。
	var _frame_count: int = 1
	var _frame_fps: float = 8.0
	var _frame: int = 0
	var _frame_time: float = 0.0
	## 消失动画时长：大玉 0.2s 缩没，其它 0.15s 放大淡出。
	var hit_time: float = HIT_TIME
	## 弹型自带判定中心偏移（FIRE 是 (0,-4)）；和 TouhouBullet.kind_hitbox_offset 一致。
	var hitbox_offset := Vector2.ZERO

	var count: int = 0
	var dirs := PackedVector2Array()
	var rel := PackedVector2Array()
	var positions := PackedVector2Array()
	var angles := PackedFloat64Array()
	var lifetimes := PackedFloat64Array()
	var collidable := PackedByteArray()
	## < 0：活着；>= 0：已经命中、播放消失动画的已用时间
	var dying := PackedFloat64Array()
	## 单颗弹（spawn_bullet）用 NormalBullet 的线速度/角速度/加速度运动；
	## spawn_ring 的旧圆周 Wave 仍是原来的 center/rel/angles 模型（保持旧关卡行为）。
	var linear_motion: bool = false
	var linear_velocities := PackedVector2Array()
	var angular_velocities := PackedFloat64Array()
	var accelerations := PackedVector2Array()
	var _group = null

	func change_material(value: Material) -> void:
		material = value

	## 只让方向角落在这个区间的弹保留判定（和旧脚本里的 disable_collision 条件等价）。
	## 角度就是 direction.angle()（[-PI, PI]）。
	func keep_collision_in_angle_range(min_angle: float, max_angle: float) -> void:
		for i in count:
			var a := dirs[i].angle()
			collidable[i] = 1 if a >= min_angle and a <= max_angle else 0

	func set_collidable(index: int, enabled: bool) -> void:
		if index >= 0 and index < count:
			collidable[index] = 1 if enabled else 0

	func alive_count() -> int:
		var n := 0
		for i in count:
			if dying[i] < 0.0:
				n += 1
		return n

	## 先做 BaseBullet 的寿命/出屏裁剪（用上一 tick 的位置），再移动。
	## linear_motion=true 的单颗弹用 NormalBullet 的线速度/角速度/加速度；
	## false 的 spawn_ring 用旧的圆心轨道：_angle += angular_v*delta，
	## _pos += direction*speed*delta，position = _center + _pos.rotated(_angle)。
	func _step(visible_rect: Rect2, delta: float) -> void:
		var i := 0
		while i < count:
			if dying[i] >= 0.0:
				# 命中那一 tick 刚把 dying 置 0（本函数在判命中之后才跑）：
				# 用一个极小的“已开始”标记跳过这一 tick 的进度，否则会比旧版早 1 tick 移除。
				if dying[i] == 0.0:
					dying[i] = 0.000001
				else:
					dying[i] += delta
					# 9 个 1/60 tick 的浮点和可能略小于 0.15；留一点容差，
					# 让移除时机和旧版 BattleClock.wait_seconds(0.15) 的 9 tick 一致。
					if dying[i] >= hit_time - 0.00001:
						_remove(i)
						continue
				i += 1
				continue

			var life := lifetimes[i] - delta
			if life < 0.0:
				_remove(i)
				continue
			lifetimes[i] = life

			# BaseBullet 的出屏裁剪：sprite.get_rect() 是贴图格子大小（不含 scale / 旋转）
			var half := cell * 0.5
			var sprite_rect := Rect2(positions[i] - Vector2(half, half), Vector2(cell, cell))
			if not sprite_rect.intersects(visible_rect):
				_remove(i)
				continue

			if linear_motion:
				# 和 NormalBullet / TouhouNormalBullet 节点版同一套更新顺序：
				# 角速度先转线速度，加速度再叠上去，最后按线速度前进。
				var v := linear_velocities[i]
				var av := angular_velocities[i]
				if av != 0.0:
					v = v.rotated(av * delta)
				var acc := accelerations[i]
				if acc != Vector2.ZERO:
					v += acc * delta
				linear_velocities[i] = v
				positions[i] += v * delta
			else:
				angles[i] += angular_v * delta
				rel[i] = rel[i] + dirs[i] * speed * delta
				positions[i] = center + rel[i].rotated(angles[i])
			i += 1

	func _hit(index: int) -> void:
		dying[index] = 0.0
		collidable[index] = 0

	## 删除时保持剩余弹的原始顺序（不用 swap-remove）：绘制顺序尽量和旧节点版一致，
	## 加法混合的浮点舍入误差也小一点。每波最多 128 颗，移位成本远小于原来的 Area2D。
	func _remove(i: int) -> void:
		count -= 1
		for j in range(i, count):
			dirs[j] = dirs[j + 1]
			rel[j] = rel[j + 1]
			positions[j] = positions[j + 1]
			angles[j] = angles[j + 1]
			lifetimes[j] = lifetimes[j + 1]
			collidable[j] = collidable[j + 1]
			dying[j] = dying[j + 1]
			linear_velocities[j] = linear_velocities[j + 1]
			angular_velocities[j] = angular_velocities[j + 1]
			accelerations[j] = accelerations[j + 1]


## spawn_bullet 返回的单颗句柄：轻量 RefCounted，不是 Node。
## 可以实时改 position / linear_velocity / angular_velocity / acceleration /
## lifetime / type / damage / hit_destory / collidable / modulate / spin_dir / spin_speed。
## 命中进入消失动画后 alive=false，写属性无副作用。
class BulletRef extends RefCounted:
	var _batch = null
	var _wave: Wave = null
	var _index: int = 0

	var alive: bool:
		get:
			return _batch != null and is_instance_valid(_batch) and _wave != null \
				and _index < _wave.count and _wave.dying[_index] < 0.0

	var position: Vector2:
		get:
			return _wave.positions[_index] if alive else Vector2.ZERO
		set(value):
			if alive:
				_wave.positions[_index] = value
	var linear_velocity: Vector2:
		get:
			return _wave.linear_velocities[_index] if alive else Vector2.ZERO
		set(value):
			if alive:
				_wave.linear_velocities[_index] = value
	var angular_velocity: float:
		get:
			return _wave.angular_velocities[_index] if alive else 0.0
		set(value):
			if alive:
				_wave.angular_velocities[_index] = value
	var acceleration: Vector2:
		get:
			return _wave.accelerations[_index] if alive else Vector2.ZERO
		set(value):
			if alive:
				_wave.accelerations[_index] = value
	var lifetime: float:
		get:
			return _wave.lifetimes[_index] if alive else 0.0
		set(value):
			if alive:
				_wave.lifetimes[_index] = value
	var type: int:
		get:
			return _wave.type if alive else BaseBullet.Type.NORMAL
		set(value):
			if alive:
				_wave.type = value
	var damage: float:
		get:
			return _wave.damage if alive else 0.0
		set(value):
			if alive:
				_wave.damage = value
	var hit_destory: bool:
		get:
			return _wave.hit_destory if alive else false
		set(value):
			if alive:
				_wave.hit_destory = value
	var collidable: bool:
		get:
			return _wave.collidable[_index] != 0 if alive else false
		set(value):
			if alive:
				_wave.collidable[_index] = 1 if value else 0
	var modulate: Color:
		get:
			return _wave.modulate if alive else Color.WHITE
		set(value):
			if alive:
				_wave.modulate = value
	var spin_dir: float:
		get:
			return _wave.spin_dir if alive else 1.0
		set(value):
			if alive:
				_wave.spin_dir = value
	var spin_speed: float:
		get:
			return _wave.spin_speed if alive else 0.0
		set(value):
			if alive:
				_wave.spin_speed = value

	func _init(batch, wave: Wave, index: int) -> void:
		_batch = batch
		_wave = wave
		_index = index

	func disable_collision() -> void:
		if alive:
			_wave.collidable[_index] = 0

	func change_material(value: Material) -> void:
		if alive:
			_wave.change_material(value)


class RenderGroup extends RefCounted:
	var mm: MultiMesh
	var mmi: MultiMeshInstance2D
	var buffer := PackedFloat32Array()
	var capacity: int = 0
	var used: int = 0


## 生成一圈弹（等价于旧 spawn_bullet_circle_packed(TOUHOU_BULLET, ...) 的批量版）。
## 返回的 Wave 可改 modulate / speed / angular_v / type / material 等整波参数。
func spawn_ring(kind_value: int, center: Vector2, count: int, speed_value: float = 300.0,
		offset_angle: float = 0.0, lifetime_value: float = 16.0,
		variant_value: int = BULLET.Variant.WHITE) -> Wave:
	if not is_kind_supported(kind_value):
		push_error("TouhouBulletBatch: 未知弹型 %d" % kind_value)
		return null
	if count <= 0:
		return null

	var w := Wave.new()
	w.kind = kind_value
	w.variant = variant_value
	w.center = center
	w.speed = speed_value
	w.type = BaseBullet.Type.NORMAL
	w.damage = 2.0
	w.hit_destory = true
	w.material = BULLET.material_for(kind_value, variant_value)

	var info: Dictionary = BULLET.BULLETS.get(kind_value, BULLET.BULLETS[BULLET.Kind.SMALL_BALL])
	w.radius = float(info.get("radius", 2.0))
	w.cell = int(info.get("cell", 16))
	w.hitbox_offset = BULLET.kind_hitbox_offset(kind_value)
	w._kind_spin = float(info.get("spin", 0.0))
	w._frame_count = maxi(1, int(info.get("frames", 1)))
	w._frame_fps = float(info.get("fps", 8.0))
	w.hit_time = 0.2 if kind_value == BULLET.Kind.BIG_BALL else Wave.HIT_TIME

	w.count = count
	w.dirs.resize(count)
	w.rel.resize(count)
	w.positions.resize(count)
	w.angles.resize(count)
	w.lifetimes.resize(count)
	w.collidable.resize(count)
	w.dying.resize(count)
	w.linear_velocities.resize(count)
	w.angular_velocities.resize(count)
	w.accelerations.resize(count)
	w.collidable.fill(1)
	w.dying.fill(-1.0)
	w.lifetimes.fill(lifetime_value)
	w.positions.fill(center)

	var step := TAU / count
	for i in count:
		# 和旧 spawn_bullet_circle_packed 完全相同的方向算式
		w.dirs[i] = Vector2.RIGHT.rotated(i * step + offset_angle)

	_waves.append(w)
	return w


## 生成单颗 Touhou 弹，返回可实时改参数的句柄。
## 运动是 NormalBullet 的线速度/角速度/加速度模型（不是 spawn_ring 的旧圆心轨道）：
##   linear_velocity = direction_value * speed_value 起步；
##   每 tick：linear_velocity 按 angular_velocity 转向 → += acceleration*delta → position += velocity*delta。
## 句柄上还可以改 position / lifetime / type / damage / modulate / hit_destory / spin_dir / spin_speed。
func spawn_bullet(kind_value: int, pos: Vector2, direction_value: Vector2 = Vector2.DOWN,
		speed_value: float = 300.0, lifetime_value: float = 16.0,
		variant_value: int = BULLET.Variant.WHITE,
		type_value: int = BaseBullet.Type.NORMAL, damage_value: float = 2.0) -> BulletRef:
	if not is_kind_supported(kind_value):
		push_error("TouhouBulletBatch: 未知弹型 %d" % kind_value)
		return null

	var w := Wave.new()
	w.kind = kind_value
	w.variant = variant_value
	w.center = pos
	w.type = type_value
	w.damage = damage_value
	w.hit_destory = true
	w.material = BULLET.material_for(kind_value, variant_value)
	var info: Dictionary = BULLET.BULLETS.get(kind_value, BULLET.BULLETS[BULLET.Kind.SMALL_BALL])
	w.radius = float(info.get("radius", 2.0))
	w.cell = int(info.get("cell", 16))
	w.hitbox_offset = BULLET.kind_hitbox_offset(kind_value)
	w._kind_spin = float(info.get("spin", 0.0))
	w._frame_count = maxi(1, int(info.get("frames", 1)))
	w._frame_fps = float(info.get("fps", 8.0))
	w.hit_time = 0.2 if kind_value == BULLET.Kind.BIG_BALL else Wave.HIT_TIME
	w.linear_motion = true

	w.count = 1
	w.dirs.resize(1)
	w.rel.resize(1)
	w.positions.resize(1)
	w.angles.resize(1)
	w.lifetimes.resize(1)
	w.collidable.resize(1)
	w.dying.resize(1)
	w.linear_velocities.resize(1)
	w.angular_velocities.resize(1)
	w.accelerations.resize(1)
	w.positions[0] = pos
	w.lifetimes[0] = lifetime_value
	w.collidable[0] = 1
	w.dying[0] = -1.0
	w.linear_velocities[0] = direction_value * speed_value

	_waves.append(w)
	return BulletRef.new(self, w, 0)


## 现在 BULLETS 表里的 Touhou 弹型整批支持，包括会自转的
## BIG_BALL / SMALL_STAR / BIG_STAR 和 4 帧动画的 FIRE。
static func is_kind_supported(kind_value: int) -> bool:
	return BULLET.BULLETS.has(kind_value)


func _ready() -> void:
	_hdr_2d = bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", true))


func _physics_process(delta: float) -> void:
	if master == null:
		return
	var visible_rect: Rect2 = master.get_visible_rect()
	# 先按“上一 tick 移动完的位置”判命中，再推进本 tick：
	# 旧链路的 Hitbox 在子弹移动前就结算了上一 tick 的 area_entered，这样命中的
	# 那一 tick 才能和旧版对齐（放到 _step 后再判会早 1 个 tick）。
	_resolve_hits()
	for w in _waves:
		if w.count > 0:
			w._step(visible_rect, delta)
	_prune_empty_waves()


## 清空本批次所有弹（含正在播 die 动画的）。返回清掉多少颗还活着的弹。
## play_anim=true 时：活着的弹先进入正常命中消失动画（大玉缩没 / 其它放大淡出），
## 等动画播完再移除；已经在播 dying 的弹继续播完。默认 false = 瞬间全部消失。
func clear(play_anim: bool = false) -> int:
	var removed := 0
	if play_anim:
		for w in _waves:
			for i in w.count:
				if w.dying[i] < 0.0:
					w._hit(i)
					removed += 1
		return removed
	for w in _waves:
		removed += w.alive_count()
		w.count = 0
	_waves.clear()
	return removed


## 兼容 GDScript 容器风格的别名。
func clear_all(play_anim: bool = false) -> int:
	return clear(play_anim)


## 删除“子弹判定圆（含 hitbox_offset）”和清除圆有重叠的弹，dying 中的也一并去掉。
## 参数是炸弹圆心 / 半径（世界坐标）。不看 collidable。
## 返回删除的还活着的弹数（不含已经在播消失动画的）。
## play_anim=true 时不立即移数组，而是让命中的活弹进入正常消失动画（自动关判定），
## 已经在播 dying 的弹不打断。默认 false = 立刻消失。
func erase_circle(center: Vector2, radius: float, play_anim: bool = false) -> int:
	var removed := 0
	var changed := false
	for w in _waves:
		var reach := radius + w.radius
		var reach_sq := reach * reach
		var i := w.count - 1
		while i >= 0:
			if (w.positions[i] + w.hitbox_offset).distance_squared_to(center) <= reach_sq:
				if play_anim:
					if w.dying[i] < 0.0:
						w._hit(i)
						removed += 1
				else:
					if w.dying[i] < 0.0:
						removed += 1
					w._remove(i)
					changed = true
			i -= 1
	if changed:
		_prune_empty_waves()
	return removed


## spawn_bullet 一颗一个 Wave；清掉 count 归零的 Wave，避免单颗弹多了以后
## 每 tick 还在遍历几千个死 Wave。外部仍拿着的 Wave/BulletRef 只是 count=0，读写无害。
func _prune_empty_waves() -> void:
	var w := 0
	for i in _waves.size():
		var wave = _waves[i]
		if wave.count > 0:
			if w != i:
				_waves[w] = wave
			w += 1
	if w != _waves.size():
		_waves.resize(w)


func _process(delta: float) -> void:
	_animate(delta)
	_paint(delta)


## TouhouBullet 的 _process 里做的两件事：多帧动画推进、精灵自转。
## 批次在物理 tick 里按同样总角速度/帧率推进（固定 60Hz 下逐帧对齐；高刷新下总量一致）。
func _animate(delta: float) -> void:
	for w in _waves:
		if w.count == 0:
			continue
		if w._frame_count > 1:
			w._frame_time += delta * w._frame_fps
			while w._frame_time >= 1.0:
				w._frame_time -= 1.0
				w._frame = (w._frame + 1) % w._frame_count
		var spin := w._kind_spin * w.spin_dir + w.spin_speed
		if not is_zero_approx(spin):
			w.spin_angle += spin * delta


## 复刻 Hitbox._check_bullet 的规则（NORMAL / BLUE / ORANGE）：
##   * BLUE 只对“正在移动”的自机造成伤害并消失；站着不动就穿过去
##   * ORANGE 只对“站着不动”的自机造成伤害并消失；移动中穿过去
##   * NORMAL 无条件命中
##   * 同一 tick、同一类弹只结算伤害最高的一颗（等伤取最靠前的那个候选；
##     s2 里每波都是 2 点等伤，和旧 Hitbox 的逐 tick 节奏一致）
## 不同类之间取最大伤害，一 tick 只 emit 一次，和旧 Hitbox 的合账一样。
func _resolve_hits() -> void:
	if master == null or master.soul == null:
		return
	var hitbox = master.soul.hitbox
	if hitbox == null or not is_instance_valid(hitbox):
		return
	var shape_node := hitbox.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		return
	var circle := shape_node.shape as CircleShape2D
	if circle == null:
		return
	var hit_center: Vector2 = hitbox.global_position
	var hit_radius: float = circle.radius
	var body = hitbox.master
	var is_move := false
	if body != null:
		is_move = body.get_real_velocity().length() > 0.01

	# 先收集每类里伤害最高的候选；这时不改数组，等扫完再统一标记命中
	var best_wave: Array[Wave] = [null, null, null, null]
	var best_index := PackedInt32Array([-1, -1, -1, -1])
	var best_damage := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var has_red := false

	for w in _waves:
		if w.count == 0:
			continue
		if w.type == BaseBullet.Type.BLUE and not is_move:
			continue
		if w.type == BaseBullet.Type.ORANGE and is_move:
			continue
		if w.type == BaseBullet.Type.RED:
			# 旧的 Hitbox 碰到红弹直接结算 99999999 并 return（不销毁）
			for i in w.count:
				if w.dying[i] < 0.0 and w.collidable[i] != 0 and _overlaps(w, i, hit_center, hit_radius):
					has_red = true
					break
			continue
		if w.type < 0 or w.type > BaseBullet.Type.ORANGE:
			continue

		# 同一波里每颗伤害一样；找到第一颗碰撞的就够了
		var hit_index := -1
		for i in w.count:
			if w.dying[i] >= 0.0 or w.collidable[i] == 0:
				continue
			if _overlaps(w, i, hit_center, hit_radius):
				hit_index = i
				break
		if hit_index < 0:
			continue
		var t: int = w.type
		if w.damage > best_damage[t]:
			best_damage[t] = w.damage
			best_wave[t] = w
			best_index[t] = hit_index

	if has_red:
		hitbox.apply_damage.emit(99999999.0)
		return

	var damage := 0.0
	for t in range(0, 4):
		var w := best_wave[t]
		if w == null:
			continue
		if w.hit_destory:
			w._hit(best_index[t])
		if w.damage > damage:
			damage = w.damage
	if damage > 0.0:
		hitbox.apply_damage.emit(damage)


func _overlaps(w: Wave, index: int, hit_center: Vector2, hit_radius: float) -> bool:
	var r := w.radius + hit_radius
	return (w.positions[index] + w.hitbox_offset).distance_squared_to(hit_center) <= r * r


func _paint(delta: float) -> void:
	for g in _groups.values():
		g.used = 0
		if g.mm.visible_instance_count != 0:
			g.mm.visible_instance_count = 0

	for w in _waves:
		if w.count == 0:
			continue
		var g: RenderGroup = _group_for_wave(w)
		if g == null:
			continue
		w._group = g
		g.used += w.count

	for g in _groups.values():
		if g.used <= 0:
			continue
		_ensure_capacity(g, g.used)
		var buf: PackedFloat32Array = g.buffer
		var slot := 0
		for w in _waves:
			if w.count == 0 or w._group != g:
				continue
			var color := w.modulate.srgb_to_linear() if _hdr_2d else w.modulate
			var cr := color.r
			var cg := color.g
			var cb := color.b
			var ca := color.a
			var base_scale := float(w.cell)
			var cs := cos(w.spin_angle)
			var sn := sin(w.spin_angle)
			for i in w.count:
				var pos := w.positions[i]
				var scl := base_scale
				var alpha := ca
				if w.dying[i] >= 0.0:
					# 大玉的 destroy_animate 在命中的同一渲染帧 tween 已推进一个 delta；其它弹的
					# 放大淡出要按 dying 原值算才对得上（实测截图对比），所以只给大玉补这一帧。
					var visual_dying := w.dying[i] + (delta if w.kind == BULLET.Kind.BIG_BALL else 0.0)
					var p := clampf(visual_dying / w.hit_time, 0.0, 1.0)
					if w.kind == BULLET.Kind.BIG_BALL:
						# 大玉的 destroy_animate：0.2s 内 scale 1→0 线性缩没，不改 alpha。
						scl *= 1.0 - p
					else:
						# 其它弹：0.15s 内 scale 1→2（cubic ease-out），
						# modulate.a 从 0.5 收到 0；位置冻结。
						var inv := 1.0 - p
						scl *= 1.0 + (1.0 - inv * inv * inv)
						alpha = Wave.DYING_ALPHA_FROM * inv
				var o := slot * STRIDE
				buf[o] = cs * scl
				buf[o + 1] = -sn * scl
				buf[o + 2] = 0.0
				buf[o + 3] = pos.x
				buf[o + 4] = sn * scl
				buf[o + 5] = cs * scl
				buf[o + 6] = 0.0
				buf[o + 7] = pos.y
				buf[o + 8] = cr
				buf[o + 9] = cg
				buf[o + 10] = cb
				buf[o + 11] = alpha
				slot += 1
		g.buffer = buf
		g.mm.buffer = buf
		g.mm.visible_instance_count = slot


func _group_for_wave(w: Wave) -> RenderGroup:
	var mat: Material = w.material
	if mat == null:
		mat = BULLET.material_for(w.kind, w.variant)
	# FIRE 等多帧弹的每一帧要裁不同的贴图区域，所以 frame 也进 key。
	var key := "%d:%d:%d:%d" % [w.kind, w.variant, mat.get_instance_id(), w._frame]
	var g: RenderGroup = _groups.get(key)
	if g != null:
		return g

	g = RenderGroup.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = false
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(1.0, 1.0)
	mm.mesh = _quad
	mm.instance_count = 0
	mm.visible_instance_count = 0
	g.mm = mm

	var mmi := MultiMeshInstance2D.new()
	mmi.name = "TouhouBatchRender%d" % _groups.size()
	mmi.multimesh = mm
	mmi.texture = _region_texture(w.kind, w.variant, w._frame)
	mmi.material = mat
	add_child(mmi)
	g.mmi = mmi
	_groups[key] = g
	return g


func _ensure_capacity(g: RenderGroup, needed: int) -> void:
	if needed <= g.capacity:
		return
	var cap := maxi(MIN_CAPACITY, g.capacity)
	while cap < needed:
		cap *= 2
	g.capacity = cap
	g.mm.instance_count = cap
	g.buffer.resize(cap * STRIDE)
	g.buffer.fill(0.0)
	g.mm.visible_instance_count = 0


## MultiMeshInstance2D.texture 不走 AtlasTexture 的 region（会画整张图集），
## 所以按弹型 / 黑白版把图集区域裁成独立 ImageTexture 并缓存。
func _region_texture(kind_value: int, variant_value: int, frame: int = 0) -> Texture2D:
	var key := "%d:%d:%d" % [kind_value, variant_value, frame]
	if _region_texture_cache.has(key):
		return _region_texture_cache[key]

	var info: Dictionary = BULLET.BULLETS[kind_value]
	var sheet: Texture2D = BULLET.SHEET1
	match int(info.get("sheet", 1)):
		2: sheet = BULLET.SHEET2
		3: sheet = BULLET.SHEET3
	var regions: Dictionary = BULLET.get_regions(kind_value)
	var region: Rect2 = regions["white"] if variant_value == BULLET.Variant.WHITE else regions["black"]
	# 多帧动画：第 frame 帧紧挨着第一帧横排（x + frame * cell）。
	var frame_x := int(region.position.x) + frame * int(info.get("cell", region.size.x))
	var img := sheet.get_image().get_region(Rect2i(frame_x, int(region.position.y), int(region.size.x), int(region.size.y)))
	# QuadMesh 的 V 方向和 Sprite2D 相反，裁出来的区域不翻的话上下会颠倒
	# （实心中心看不太出来，软边/高光会变成上下镜像）。
	img.flip_y()
	var tex := ImageTexture.create_from_image(img)
	_region_texture_cache[key] = tex
	return tex
