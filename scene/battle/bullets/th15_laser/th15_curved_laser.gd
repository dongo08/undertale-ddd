extends Th15Laser
class_name Th15CurvedLaser

## TH15 六面纯狐「纯粹的疯狂」那种会拐弯的曲线激光（“へにょりレーザー”）。
##
## 和直线型 Th15Laser 共用同一套:
##   WARNING（沿整条曲线滚动的虚线预警） → ACTIVE（只对光束头已经扫过的那段曲线有判定）
##   → FADING（立刻关判定、淡出） → DONE（自动出队）
##
## 区别只在“路径”：
##   基础方向仍是本地 +X，但中心线相对 +X 做正弦横向偏移：
##
##       P(s) = (s, A × (sin(2πs / W + phase) − sin(phase)))
##
##   s        = 沿基础方向的推进距离（current_length 也是它）
##   A        = curve_amplitude（像素，往两侧摆多大）
##   W        = curve_wavelength（一个完整 S 弯的波长，像素）
##   phase    = curve_phase（弧度；改它能改变每个光头的起步摆动方向）
##   s = 0 时偏移永远是 0：所有光束都从同一个 origin 出发（适合从 Boss 中心放射）。
##
## 外观是一整条按中心线生成的三角带网格，仍然复用 th15_laser.gdshader；
## 判定是一个 CollisionPolygon2D，把所有“已扫过的曲线段 × 白芯宽”的多边形
## 每 tick 重新铺出来。因此光束头前面的弯道不会提前伤人，外圈辉光也不算判定。
##
## 想改曲线幅度 / 波长 / 相位，建议在 add_child 之前设好；运行中修改也会自动重建网格和判定。

const COLLISION_SAMPLE_STEP := 8.0
const MESH_SAMPLE_STEP := 4.0
const COLLISION_CHUNK_LENGTH := 24.0
const COLLISION_TIP_LENGTH := 48.0
## 转角超过这个阈值才展开成圆角 join；小转角用角平分线法线即可。
const JOIN_ANGLE_THRESHOLD := 0.08


## 盖在网格上方的圆角补丁层：硬拐角中心叠一枚圆形能量光球。
## 三角带在扇开的圆角处 UV.y 是“外弧点→内斜接点”的直线插值，白芯会被拉成尖形；
## 这枚光球把中心白芯补成圆的，视觉上才像一根被弯圆的粗光带。
class JoinCapLayer extends Node2D:
	var laser

	func _draw() -> void:
		if is_instance_valid(laser):
			laser._draw_join_caps(self)

@export_group("Curve")
## 横向摆动的幅度（像素）。0 = 退化成直线；正负号只是翻转摆动方向。
@export var curve_amplitude: float = 28.0:
	set(value):
		curve_amplitude = value
		_on_curve_shape_changed()
## 一个完整 S 弯的波长（沿基础方向每走这么多像素完成一次 sin 周期，最小 8）。
@export var curve_wavelength: float = 150.0:
	set(value):
		curve_wavelength = maxf(value, 8.0)
		_on_curve_shape_changed()
## 正弦相位（弧度）。phase 不同，光头出来的第一下弯向就不同。
@export var curve_phase: float = 0.0:
	set(value):
		curve_phase = value
		_on_curve_shape_changed()
## 可选：完全自定义中心线。设了它之后，上面三个正弦参数不再参与计算。
## 可以放一个在编辑器里画好的 Curve2D，或者用 set_custom_points() 从点列生成。
## 曲线会先平移到起点 (0,0)，再整体缩放到 beam_length 的弧长；此时 s / current_length
## 是沿自定义曲线的弧长（px），extend_speed 也是沿曲线每秒钟推进多少像素。
@export var custom_path: Curve2D = null:
	set(value):
		if custom_path != null and custom_path.changed.is_connected(_on_custom_path_resource_changed):
			custom_path.changed.disconnect(_on_custom_path_resource_changed)
		custom_path = value
		if custom_path != null and not custom_path.changed.is_connected(_on_custom_path_resource_changed):
			custom_path.changed.connect(_on_custom_path_resource_changed)
		_rebuild_custom_path_cache()
		if _built:
			_refresh_visuals()
			queue_redraw()

var _curve_mesh: MeshInstance2D = null
var _curve_material: ShaderMaterial = null
var _polygon: CollisionPolygon2D = null
var _mesh_signature: Array = []
var _polygon_length: float = -1.0
var _polygon_start_length: float = -1.0
var _polygon_revision: int = -1
var _collision_chunks: Array[Dictionary] = []
var _collision_committed_to: float = 0.0
var _collision_path_revision: int = -1
var _chunks_disabled: bool = false
var _last_hit_start: float = -1.0
var _last_head: float = -1.0
var _drawn_head: float = -1.0
var _drawn_tail: float = -1.0
var _drawn_strength: float = -1.0
var _join_cap_layer: JoinCapLayer = null
var _mesh_join_centers: PackedVector2Array = PackedVector2Array()
var _mesh_join_arcs: PackedFloat32Array = PackedFloat32Array()
# 自定义路径的缓存：_custom_points 已平移到起点 0 并按总弧长归一化（总长 = 1）。
# _custom_cumulative[i] 是第 i 个点在 [0,1] 弧长上的位置。
var _custom_valid: bool = false
var _custom_points: PackedVector2Array = PackedVector2Array()
var _custom_cumulative: PackedFloat32Array = PackedFloat32Array()
var _custom_revision: int = 0


# ── 曲线数学（local 坐标；本地 +X 是基础方向） ──

## 曲线中心线上 s 处的本地坐标。s=0 永远是 (0, 0)。
func curve_point_at(s: float) -> Vector2:
	if _custom_valid:
		var u := clampf(s / maxf(beam_length, 0.0001), 0.0, 1.0)
		return _custom_point_at_u(u) * beam_length
	var k := TAU / curve_wavelength
	var offset := curve_amplitude * (sin(k * s + curve_phase) - sin(curve_phase))
	return Vector2(s, offset)


## 曲线中心线上 s 处的单位切向量。
func curve_tangent_at(s: float) -> Vector2:
	if _custom_valid:
		var u := clampf(s / maxf(beam_length, 0.0001), 0.0, 1.0)
		var index := _custom_segment_index(u)
		var direction := _custom_points[index + 1] - _custom_points[index]
		return direction.normalized() if direction.length_squared() > 0.0 else Vector2.RIGHT
	var k := TAU / curve_wavelength
	var slope := curve_amplitude * k * cos(k * s + curve_phase)
	return Vector2(1.0, slope).normalized()


## 曲线中心线上 s 处的单位法向量（+Y 方向一侧）。
func curve_normal_at(s: float) -> Vector2:
	var tangent := curve_tangent_at(s)
	return Vector2(-tangent.y, tangent.x)


func get_tip_global_position() -> Vector2:
	return to_global(curve_point_at(current_length))


func get_tail_global_position() -> Vector2:
	return to_global(curve_point_at(tail_length))


func get_collision_start_global_position() -> Vector2:
	return to_global(curve_point_at(get_collision_start()))


func get_hit_segment_global() -> PackedVector2Array:
	# 对曲线来说“命中中心线”不是两点一线，而是从透明渐变结束处到光头的一条折线。
	var from := clampf(get_collision_start(), 0.0, current_length)
	var until := maxf(current_length, 0.0)
	if until - from <= 0.0001:
		return PackedVector2Array()
	return _sample_curve_global(from, until, COLLISION_SAMPLE_STEP)


# ── 自定义曲线 ──

## 用一串本地坐标点定义中心线。第一个点会被平移到发射点 (0,0)，整条曲线再均匀缩放到
## `beam_length` 的弧长。smooth=true 时用 Catmull-Rom 式三次贝塞尔手柄平滑连接各点；
## smooth=false 时是逐段直线（折线）。至少 2 个点；少于 2 个点会清掉自定义曲线、退回正弦模式。
##
## 想画圈、回旋、心形都没问题——只要整条路径不自交或急折到让左右判定边相交即可。
func set_custom_points(points: PackedVector2Array, smooth: bool = true) -> void:
	if points.size() < 2:
		custom_path = null
		return
	var curve := Curve2D.new()
	var count := points.size()
	curve.bake_interval = 2.0 if smooth else 4.0
	if smooth:
		for i in count:
			var prev := points[maxi(i - 1, 0)]
			var next := points[mini(i + 1, count - 1)]
			var handle: Vector2
			if i == 0:
				handle = (next - points[i]) / 3.0
			elif i == count - 1:
				handle = (points[i] - prev) / 3.0
			else:
				handle = (next - prev) / 6.0
			curve.add_point(points[i], -handle, handle)
	else:
		for point in points:
			curve.add_point(point)
	custom_path = curve


func _on_custom_path_resource_changed() -> void:
	_rebuild_custom_path_cache()
	if _built:
		_refresh_visuals()
		queue_redraw()


func _rebuild_custom_path_cache() -> void:
	_custom_valid = false
	_custom_points = PackedVector2Array()
	_custom_cumulative = PackedFloat32Array()
	_custom_revision += 1
	if custom_path == null:
		return
	var baked := custom_path.get_baked_points()
	if baked.size() < 2:
		return
	var origin := baked[0]
	var unique := PackedVector2Array()
	for point in baked:
		if unique.is_empty() or point.distance_to(unique[unique.size() - 1]) > 0.0001:
			unique.append(point)
	if unique.size() < 2:
		return
	var cumulative := PackedFloat32Array()
	cumulative.resize(unique.size())
	cumulative[0] = 0.0
	var total := 0.0
	for i in range(1, unique.size()):
		total += unique[i].distance_to(unique[i - 1])
		cumulative[i] = total
	if total <= 0.0001:
		return
	for i in unique.size():
		cumulative[i] /= total
		unique[i] = (unique[i] - origin) / total
	_custom_points = unique
	_custom_cumulative = cumulative
	_custom_valid = true


func _custom_segment_index(u: float) -> int:
	var lo := 0
	var hi := _custom_points.size() - 1
	while lo + 1 < hi:
		var mid := (lo + hi) >> 1
		if _custom_cumulative[mid] <= u:
			lo = mid
		else:
			hi = mid
	return lo


func _custom_point_at_u(u: float) -> Vector2:
	var index := _custom_segment_index(u)
	var span := _custom_cumulative[index + 1] - _custom_cumulative[index]
	var local_t := 0.0 if span <= 0.0 else clampf((u - _custom_cumulative[index]) / span, 0.0, 1.0)
	return _custom_points[index].lerp(_custom_points[index + 1], local_t)


## 自定义路径专供渲染的左右边界行（判定另由 _build_collision_polygon 的 offset_polyline 生成）。
## 小转角：用角平分线法线合成一根法线；硬拐角：两段直带在拐点各自收尾，把连接记在 breaks 里，
## 断口由 JoinCapLayer 在拐角中心盖一枚圆形光球补成标准圆角（round join）。
## 不把扇形三角形硬拧过拐角，就不会因为 UV 在圆角处被拉成尖形而出现放射状尖刺。
## 返回值：left / right（本地坐标，行数相同方便三角带）/ arcs（像素弧长）/
## joins + join_arcs（要补圆角的中心和弧长）/ breaks（跳过连接的行索引）。
func _custom_band_rows(upto: float) -> Dictionary:
	var u_limit := clampf(upto / maxf(beam_length, 0.0001), 0.0, 1.0)
	var base_centers := PackedVector2Array()
	var base_arcs := PackedFloat32Array()
	var count := _custom_points.size()
	for i in count:
		var cu := _custom_cumulative[i]
		if cu < u_limit - 0.0000001:
			base_centers.append(_custom_points[i] * beam_length)
			base_arcs.append(cu * beam_length)
		elif absf(cu - u_limit) <= 0.0000001:
			base_centers.append(_custom_points[i] * beam_length)
			base_arcs.append(u_limit)
			break
		else:
			var prev_u := _custom_cumulative[i - 1]
			var span := cu - prev_u
			var t := 0.0 if span <= 0.0 else (u_limit - prev_u) / span
			base_centers.append(_custom_points[i - 1].lerp(_custom_points[i], t) * beam_length)
			base_arcs.append(u_limit)
			break
	if base_centers.is_empty():
		base_centers.append(Vector2.ZERO)
		base_arcs.append(0.0)

	# 这是给渲染网格用的，宽度要含两侧辉光（判定带另由 offset_polyline 按 beam_width 生成）。
	var half_width := (beam_width + glow_width * 2.0) * 0.5
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var arcs := PackedFloat32Array()
	var joins := PackedVector2Array()
	var join_arcs := PackedFloat32Array()
	var breaks := PackedInt32Array()
	var base_count := base_centers.size()
	for j in base_count:
		var center := base_centers[j]
		var arc := base_arcs[j]
		var incoming := Vector2.ZERO
		var outgoing := Vector2.ZERO
		if j > 0:
			incoming = base_centers[j] - base_centers[j - 1]
			if incoming.length_squared() > 0.0:
				incoming = incoming.normalized()
		if j < base_count - 1:
			outgoing = base_centers[j + 1] - base_centers[j]
			if outgoing.length_squared() > 0.0:
				outgoing = outgoing.normalized()
		if incoming == Vector2.ZERO:
			incoming = outgoing
		if outgoing == Vector2.ZERO:
			outgoing = incoming
		if incoming == Vector2.ZERO:
			left.append(center - Vector2.DOWN * half_width)
			right.append(center + Vector2.DOWN * half_width)
			arcs.append(arc)
			continue
		var n_in := Vector2(-incoming.y, incoming.x)
		var n_out := Vector2(-outgoing.y, outgoing.x)
		var turn_angle := atan2(n_in.cross(n_out), n_in.dot(n_out))
		if absf(turn_angle) <= JOIN_ANGLE_THRESHOLD:
			var bisector := n_in + n_out
			var smooth_normal := bisector.normalized() if bisector.length_squared() > 0.000001 else n_out
			left.append(center - smooth_normal * half_width)
			right.append(center + smooth_normal * half_width)
			arcs.append(arc)
		else:
			# 两段条带各自在本拐角中心收尾，不把它们用三角形硬连起来（那会扭成蝴蝶结、
			# 让白芯在圆角处被 UV 拉出尖刺）。断口由 JoinCapLayer 的圆头光球盖住，
			# 等宽描边的并集 = 原来的直带 + 拐角圆盘，就是标准的圆角（round join）。
			joins.append(center)
			join_arcs.append(arc)
			left.append(center - n_in * half_width)
			right.append(center + n_in * half_width)
			arcs.append(arc)
			breaks.append(left.size() - 1)
			left.append(center - n_out * half_width)
			right.append(center + n_out * half_width)
			arcs.append(arc)
	return {
		"left": left, "right": right, "arcs": arcs,
		"joins": joins, "join_arcs": join_arcs, "breaks": breaks
	}


# ── 节点构建 ──

func _build_nodes() -> void:
	if _built:
		return
	_curve_material = ShaderMaterial.new()
	_curve_material.shader = LASER_SHADER
	_curve_material.set_shader_parameter("ribbon_mode", true)
	_curve_material.set_shader_parameter(
		"srgb_compensate",
		bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", true))
	)

	_curve_mesh = MeshInstance2D.new()
	_curve_mesh.name = "CurveMesh"
	_curve_mesh.z_index = 1
	_curve_mesh.material = _curve_material
	add_child(_curve_mesh)

	_join_cap_layer = JoinCapLayer.new()
	_join_cap_layer.name = "JoinCapLayer"
	_join_cap_layer.z_index = 2
	_join_cap_layer.laser = self
	_join_cap_layer.visible = false
	add_child(_join_cap_layer)

	_polygon = CollisionPolygon2D.new()
	_polygon.name = "CollisionPolygon2D"
	_polygon.build_mode = CollisionPolygon2D.BUILD_SOLIDS
	_polygon.disabled = true
	add_child(_polygon)
	_built = true


# ── 外观 / 判定同步 ──

func _on_curve_shape_changed() -> void:
	if _built:
		_refresh_visuals()
		queue_redraw()


## 路径几何的代次号。正弦 / 自定义路径用 _custom_revision；子类（比如头部按
## 线速度、角速度逐 tick 生长的 Th15HeadLaser）可以覆盖成自己的路径版本号，
## 这样父类的网格缓存和判定缓存都知道该重建了。
func _path_revision() -> int:
	return _custom_revision


## 是否使用自定义点列的圆角条带网格。头部运动学激光的路径是逐帧生成的，
## 即使继承了 custom_path 也不走这一套，而是走通用的 curve_point_at 采样。
func _uses_custom_path_rows() -> bool:
	return _custom_valid


func _enter_active() -> void:
	_reset_collision_chunks()
	super._enter_active()


## 判定几何一旦整体换形状（正弦参数 / 自定义路径改变）就要丢掉旧 chunk；
## Th15HeadLaser 的路径只是逐 tick 追加，覆盖成固定值即可保持增量更新。
func _collision_geometry_revision() -> int:
	return hash([
		_custom_revision, curve_amplitude, curve_wavelength, curve_phase,
		beam_length, beam_width
	])


func _refresh_visuals() -> void:
	if not _built:
		return
	var signature := [
		beam_length, beam_width, glow_width,
		curve_amplitude, curve_wavelength, curve_phase, _path_revision()
	]
	var mesh_changed := _mesh_signature != signature
	if mesh_changed:
		_rebuild_curve_mesh()
		_mesh_signature = signature

	var visual_height := beam_width + glow_width * 2.0
	var head := clampf(current_length, 0.0, beam_length)
	var tail := clampf(tail_length, 0.0, head)
	var visible_span := head - tail
	var show_beam := (phase == Phase.ACTIVE or phase == Phase.FADING) and visible_span > 0.0001
	_curve_mesh.visible = show_beam
	_join_cap_layer.visible = show_beam and not _mesh_join_centers.is_empty()

	var strength := 1.0
	if phase == Phase.FADING:
		strength = clampf(1.0 - float(_state_tick) / float(maxi(1, _fade_ticks)), 0.0, 1.0)
	elif phase == Phase.DONE:
		strength = 0.0

	_curve_material.set_shader_parameter("core_color", core_color)
	_curve_material.set_shader_parameter("glow_color", glow_color)
	_curve_material.set_shader_parameter("core_width", beam_width)
	_curve_material.set_shader_parameter("visual_height", visual_height)
	_curve_material.set_shader_parameter("beam_length", beam_length)
	_curve_material.set_shader_parameter("canvas_length", beam_length)
	_curve_material.set_shader_parameter("tail_length", tail if show_beam else 0.0)
	_curve_material.set_shader_parameter("tail_fade", minf(tail_fade_length, visible_span) if show_beam else 0.0)
	_curve_material.set_shader_parameter("visible_length", head if show_beam else 0.0)
	_curve_material.set_shader_parameter("strength", strength)

	# 透明渐变部分不算判定：碰撞多边形从 tail + 渐变长度（夹到 head）开始。
	var hit_start := tail + clampf(tail_fade_length, 0.0, visible_span)
	var hit_span := head - hit_start
	var dangerous := phase == Phase.ACTIVE and hit_span > 0.0001
	_update_collision(hit_start, head, dangerous)
	# 圆头光球只在头 / 尾 / 淡出强度真的变了才重画；静态整条曲线不用每帧重绘。
	if show_beam and (
		mesh_changed
		or not is_equal_approx(_drawn_head, head)
		or not is_equal_approx(_drawn_tail, tail)
		or not is_equal_approx(_drawn_strength, strength)
	):
		_drawn_head = head
		_drawn_tail = tail
		_drawn_strength = strength
		queue_redraw()
		if _join_cap_layer.visible:
			_join_cap_layer.queue_redraw()


## 同步判定形状：把有效弧段 [hit_start, head] 按 24px 拆成小段 CollisionPolygon2D
## 追加。已提交的旧段不再重建，尾巴收过时只回收 / 裁剪最前面的一段；原来的
## CollisionPolygon2D 节点保留下来覆盖末端不足 24px 的 tip，每 tick 只重算这一小段。
## 曲线、自定义路径和头部运动学激光共用这一套，避免每帧重建整条长凹多边形。
func _update_collision(hit_start: float, head: float, dangerous: bool) -> void:
	if not dangerous:
		_polygon.disabled = true
		if not _chunks_disabled:
			for chunk in _collision_chunks:
				(chunk["node"] as CollisionPolygon2D).disabled = true
			_chunks_disabled = true
		_last_hit_start = -1.0
		_last_head = -1.0
		return
	var geometry_revision := _collision_geometry_revision()
	if _collision_path_revision != geometry_revision:
		_reset_collision_chunks()
		_collision_path_revision = geometry_revision
	if not _chunks_disabled \
		and is_equal_approx(hit_start, _last_hit_start) \
		and is_equal_approx(head, _last_head):
		return
	_chunks_disabled = false

	# 尾巴（或透明渐变起点）已经扫过的小段整段回收。
	while not _collision_chunks.is_empty():
		var first: Dictionary = _collision_chunks[0]
		if float(first["s1"]) <= hit_start + 0.0001:
			var dead := first["node"] as CollisionPolygon2D
			dead.disabled = true
			dead.queue_free()
			_collision_chunks.pop_front()
		else:
			break
	# 第一段只被尾巴切掉一部分时，只重建这一小段。
	if not _collision_chunks.is_empty():
		var first: Dictionary = _collision_chunks[0]
		if float(first["s0"]) < hit_start - 0.0001:
			var end_s := float(first["s1"])
			var clipped := _build_collision_polygon(hit_start, end_s)
			var node := first["node"] as CollisionPolygon2D
			if clipped.size() >= 3:
				node.polygon = clipped
				first["s0"] = hit_start
			else:
				node.disabled = true
				node.queue_free()
				_collision_chunks.pop_front()

	# 把已经走完一个整段的弧长提交成固定的小 CollisionPolygon2D，以后不再改它。
	while head - _collision_committed_to >= COLLISION_CHUNK_LENGTH - 0.0001:
		var chunk_start := maxf(_collision_committed_to, hit_start)
		var chunk_end := _collision_committed_to + COLLISION_CHUNK_LENGTH
		if chunk_end - chunk_start > 0.0001:
			_append_collision_chunk(chunk_start, chunk_end)
		_collision_committed_to = chunk_end

	# tip：只覆盖末端最多 48px 的一小截（每个 tick 只重算这一个小多边形）。
	# 它与最后两个 chunk 有重叠，但同属一个 Area2D，只是多覆盖一层，避免出现
	# 刚好落在 chunk 边界时 _polygon 空掉 / 外部查询看到“没有判定形状”的情况。
	var tip_start := maxf(hit_start, head - COLLISION_TIP_LENGTH)
	if head - tip_start > 0.0001:
		var tip_polygon := _build_collision_polygon(tip_start, head)
		if tip_polygon.size() >= 3:
			_polygon.polygon = tip_polygon
			_polygon.disabled = false
		else:
			_polygon.disabled = true
	else:
		_polygon.disabled = true
	_last_hit_start = hit_start
	_last_head = head


func _reset_collision_chunks() -> void:
	for chunk in _collision_chunks:
		var node := chunk["node"] as CollisionPolygon2D
		if is_instance_valid(node):
			node.queue_free()
	_collision_chunks.clear()
	_collision_committed_to = 0.0
	_collision_path_revision = -1
	_chunks_disabled = false
	_last_hit_start = -1.0
	_last_head = -1.0


func _append_collision_chunk(s0: float, s1: float) -> void:
	var polygon := _build_collision_polygon(s0, s1)
	if polygon.size() < 3:
		return
	var node := CollisionPolygon2D.new()
	node.name = "CollisionChunk"
	node.build_mode = CollisionPolygon2D.BUILD_SOLIDS
	node.polygon = polygon
	add_child(node)
	_collision_chunks.append({"node": node, "s0": s0, "s1": s1})


func _finish() -> void:
	if _polygon:
		_polygon.disabled = true
	for chunk in _collision_chunks:
		var node := chunk["node"] as CollisionPolygon2D
		if is_instance_valid(node):
			node.disabled = true
	if _curve_mesh:
		_curve_mesh.visible = false
	if _join_cap_layer:
		_join_cap_layer.visible = false
	super._finish()


# ── 网格生成 ──

func _rebuild_curve_mesh() -> void:
	if _curve_mesh == null:
		return
	var visual_height := beam_width + glow_width * 2.0
	var half_width := visual_height * 0.5

	# 普通正弦：每 4px 采一行，法线用解析导数。
	# 自定义路径：直接用烘焙好的左右边界；硬拐角处条带断开，由 JoinCapLayer 的
	# 圆头光球补出圆角（两段直带 + 拐角圆盘 = 等宽圆角 join）。
	var left_points := PackedVector2Array()
	var right_points := PackedVector2Array()
	var arcs := PackedFloat32Array()
	var breaks := PackedInt32Array()
	if _uses_custom_path_rows():
		var rows := _custom_band_rows(beam_length)
		left_points = rows["left"]
		right_points = rows["right"]
		arcs = rows["arcs"]
		_mesh_join_centers = rows["joins"]
		_mesh_join_arcs = rows["join_arcs"]
		breaks = rows["breaks"]
	else:
		_mesh_join_centers = PackedVector2Array()
		_mesh_join_arcs = PackedFloat32Array()
		var sample_count := clampi(ceili(beam_length / MESH_SAMPLE_STEP), 8, 800)
		for i in sample_count + 1:
			var s := beam_length * float(i) / float(sample_count)
			var center := curve_point_at(s)
			var offset := curve_normal_at(s) * half_width
			left_points.append(center - offset)
			right_points.append(center + offset)
			arcs.append(s)

	var row_count := left_points.size()
	if row_count < 2:
		return

	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(row_count * 2)
	uvs.resize(row_count * 2)
	colors.resize(row_count * 2)

	for i in row_count:
		var v := i * 2
		vertices[v] = left_points[i]
		vertices[v + 1] = right_points[i]
		var u := arcs[i] / beam_length
		uvs[v] = Vector2(u, 0.0)
		uvs[v + 1] = Vector2(u, 1.0)
		colors[v] = Color.WHITE
		colors[v + 1] = Color.WHITE

	var break_cursor := 0
	for i in row_count - 1:
		if break_cursor < breaks.size() and breaks[break_cursor] == i:
			break_cursor += 1
			continue
		var a := i * 2
		var b := a + 1
		var c := a + 2
		var d := a + 3
		indices.append(a)
		indices.append(c)
		indices.append(b)
		indices.append(c)
		indices.append(d)
		indices.append(b)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_curve_mesh.mesh = mesh
	# 几何一变，旧的碰撞缓存就不能再用了。
	_polygon_length = -1.0
	_polygon_revision = -1


# ── 判定多边形 ──

## 已点亮的曲线段 [from_length, length] × 判定宽 的碰撞轮廓。
## 用 Geometry2D.offset_polyline 给中心线做“圆角 join、平头 end”的等宽描边：
## 它会在内弯自动裁掉自交的偏移环，比手写左右边界稳定得多（手写 miter 或 bevel
## 都会在硬拐角的内侧卷出小环，CollisionPolygon2D 的凸分解会直接失败）。
## Clipper 的输出偶尔会带相距 1e-5 的重合点，先清洗掉再交给 Area2D，否则同样会炸凸分解。
func _build_collision_polygon(from_length: float, length: float) -> PackedVector2Array:
	if length - from_length <= 0.0001:
		return PackedVector2Array()
	var sample_count := maxi(2, ceili((length - from_length) / COLLISION_SAMPLE_STEP))
	var centerline := PackedVector2Array()
	centerline.resize(sample_count + 1)
	for i in sample_count + 1:
		var s := lerpf(from_length, length, float(i) / float(sample_count))
		centerline[i] = curve_point_at(s)
	var polygons := Geometry2D.offset_polyline(
		centerline, beam_width * 0.5, Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT
	)
	var best := PackedVector2Array()
	var best_area := 0.0
	for raw_polygon in polygons:
		var cleaned := _clean_collision_polygon(raw_polygon)
		if cleaned.size() < 3:
			continue
		var area := absf(_polygon_area(cleaned))
		if area > best_area:
			best_area = area
			best = cleaned
	if best.size() >= 3:
		return best
	# 极短的光束（offset 失败）兜底成一根小矩形，别让 Area2D 拿到空 polygon。
	var tail_point := curve_point_at(from_length)
	var tip := curve_point_at(length)
	var direction := tip - tail_point
	if direction.length_squared() < 0.000001:
		direction = curve_tangent_at(length)
	direction = direction.normalized()
	var normal := Vector2(-direction.y, direction.x) * (beam_width * 0.5)
	return PackedVector2Array([tail_point - normal, tip - normal, tip + normal, tail_point + normal])


## 清掉 Clipper 输出里距离过近的重复点 / 首尾重合点（否则凸分解可能失败）。
func _clean_collision_polygon(points: PackedVector2Array) -> PackedVector2Array:
	var cleaned := PackedVector2Array()
	for point in points:
		if cleaned.is_empty() or point.distance_to(cleaned[cleaned.size() - 1]) > 0.01:
			cleaned.append(point)
	while cleaned.size() > 1 and cleaned[0].distance_to(cleaned[cleaned.size() - 1]) <= 0.01:
		cleaned.remove_at(cleaned.size() - 1)
	return cleaned


func _polygon_area(points: PackedVector2Array) -> float:
	var area := 0.0
	var count := points.size()
	for i in count:
		var a := points[i]
		var b := points[(i + 1) % count]
		area += a.x * b.y - b.x * a.y
	return area * 0.5


func _sample_curve_global(from_s: float, to_s: float, step: float) -> PackedVector2Array:
	var span := maxf(to_s - from_s, 0.0)
	var count := maxi(1, ceili(span / step))
	var points := PackedVector2Array()
	points.resize(count + 1)
	for i in count + 1:
		var s := lerpf(from_s, to_s, float(i) / float(count))
		points[i] = to_global(curve_point_at(s))
	return points


func _curve_local_polyline(from_s: float, to_s: float, step: float) -> PackedVector2Array:
	var span := maxf(to_s - from_s, 0.0)
	var count := maxi(1, ceili(span / step))
	var points := PackedVector2Array()
	points.resize(count + 1)
	for i in count + 1:
		var s := lerpf(from_s, to_s, float(i) / float(count))
		points[i] = curve_point_at(s)
	return points


# ── 预警绘制：沿曲线滚动 ──

func _draw() -> void:
	if phase == Phase.ACTIVE or phase == Phase.FADING:
		_draw_end_caps()
		return
	if phase != Phase.WARNING or _warn_ticks <= 0:
		return
	var progress := clampf(float(_state_tick) / float(_warn_ticks), 0.0, 1.0)
	var pulse := 0.65 + 0.35 * sin(progress * TAU * 2.5)
	var alert := Color(glow_color.r, glow_color.g, glow_color.b, 1.0)
	var hot := Color(core_color.r, core_color.g, core_color.b, 1.0)

	# 整条弯曲路径的淡辉光，让玩家提前看到它会怎么拐。
	var preview := _curve_local_polyline(0.0, beam_length, 8.0)
	draw_polyline(preview, Color(alert.r, alert.g, alert.b, 0.28), 5.0, true)

	# 沿曲线滚动的虚线。参数 s 均匀铺，不做逐段弧长重采样（省 CPU，观感足够）。
	var dash_length := 11.0
	var gap_length := 8.0
	var step := dash_length + gap_length
	var offset := fmod(float(_state_tick) / TICKS_PER_SECOND * 58.0, step)
	var cursor := -offset
	while cursor < beam_length:
		var a := maxf(cursor, 0.0)
		var b := minf(cursor + dash_length, beam_length)
		if b > a:
			draw_polyline(_curve_local_polyline(a, b, 5.0),
				Color(hot.r, hot.g, hot.b, 0.55 + 0.35 * pulse), 1.8, true)
		cursor += step

	var charge_radius := 2.5 + 3.5 * progress
	draw_circle(Vector2.ZERO, charge_radius + 4.0, Color(alert.r, alert.g, alert.b, 0.22))
	draw_circle(Vector2.ZERO, charge_radius, Color(hot.r, hot.g, hot.b, 0.90))


## 曲线网格是整条预先生成的，shader 只在 x=current_length 处硬切；
## 这里在起点和光束头各叠一个由外到内的光球，把切口补成和直线型一样的圆头。
## 注意父节点的 _draw() 会画在 CurveMesh 子节点下面：所以光球只在网格缺口外露出来，
## 进入网格范围的部分会被更亮的 shader 网格盖住，接缝不会重复叠亮。
func _draw_end_caps() -> void:
	var head := current_length
	var tail := clampf(tail_length, 0.0, head)
	if head - tail <= 0.0001:
		return
	var strength := 1.0
	if phase == Phase.FADING:
		strength = clampf(1.0 - float(_state_tick) / float(maxi(1, _fade_ticks)), 0.0, 1.0)
	if strength <= 0.0:
		return
	# 尾端开了透明渐变就不再叠实心圆球；渐变本身让 tail 处的 alpha 到 0。
	if tail_fade_length <= 0.0001:
		_draw_energy_cap_on(self, curve_point_at(tail), strength)
	_draw_energy_cap_on(self, curve_point_at(head), strength)


## JoinCapLayer 的 _draw 回调：在网格上方补圆硬拐角中心的白芯 / 辉光。
## 只画光束头已经越过的拐角（arc <= current_length），不提前泄露未来弯道。
func _draw_join_caps(canvas: CanvasItem) -> void:
	if _mesh_join_centers.is_empty():
		return
	var strength := 1.0
	if phase == Phase.FADING:
		strength = clampf(1.0 - float(_state_tick) / float(maxi(1, _fade_ticks)), 0.0, 1.0)
	if strength <= 0.0:
		return
	var fade_end := tail_length + minf(tail_fade_length, maxf(current_length - tail_length, 0.0))
	for i in _mesh_join_centers.size():
		if _mesh_join_arcs[i] >= tail_length - 0.0001 and _mesh_join_arcs[i] <= current_length + 0.0001:
			var cap_strength := strength
			if tail_fade_length > 0.0001 and _mesh_join_arcs[i] < fade_end:
				cap_strength *= smoothstep(tail_length, fade_end, _mesh_join_arcs[i])
			if cap_strength > 0.001:
				_draw_energy_cap_on(canvas, _mesh_join_centers[i], cap_strength)


func _draw_energy_cap_on(canvas: CanvasItem, position: Vector2, strength: float) -> void:
	var half_core := beam_width * 0.5
	# 辉光用 16 层由外到内的同心圆近似 shader 的径向 alpha 曲线：
	# 第 i 层的 alpha 按“把累计覆盖率准确推到目标覆盖率”反解，而不是各层随便叠。
	# 这样拐角圆盘和旁边光带的辉光强度一致，不会多出一圈亮珠子。
	if glow_width > 0.01:
		var rings := 16
		var previous_coverage := 0.0
		for i in range(1, rings + 1):
			var t := 1.0 - float(i) / float(rings)
			var radius := half_core + glow_width * t
			var target := _cap_glow_coverage(radius)
			if target > previous_coverage + 0.0001:
				var layer_alpha := (target - previous_coverage) / maxf(1.0 - previous_coverage, 0.0001)
				canvas.draw_circle(position, radius,
					Color(glow_color.r, glow_color.g, glow_color.b, layer_alpha * strength))
				previous_coverage = target
	canvas.draw_circle(position, half_core, Color(core_color.r, core_color.g, core_color.b, strength))
	if half_core > 1.5:
		canvas.draw_circle(position, half_core * 0.5, Color(1.0, 1.0, 1.0, 0.35 * strength))


## 和 th15_laser.gdshader 的辉光 alpha 相同的径向覆盖率（核心边界外、辉光半径内）。
func _cap_glow_coverage(radius: float) -> float:
	var half_core := maxf(beam_width * 0.5, 0.5)
	var d := maxf(radius - half_core, 0.0)
	if d >= glow_width:
		return 0.0
	var t := d / maxf(glow_width, 0.0001)
	var halo := pow(1.0 - t, 2.6)
	var mid := exp(-pow(d / maxf(half_core * 1.45, 1.0), 2.0) * 2.0)
	return 1.0 - (1.0 - halo * 0.62) * (1.0 - mid * 0.30)
