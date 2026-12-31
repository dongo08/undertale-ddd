extends Th15CurvedLaser
class_name Th15HeadLaser

## 光头按线速度 / 角速度移动的 TH15 激光（“带头激光”）。
##
## 和 Th15CurvedLaser 的区别只在“路径由什么决定”：
##   * 发射点固定在节点的 origin（position / rotation 不再随运行改变）；
##   * 光头从本地原点出发，初始朝向由 linear_velocity 决定（世界坐标的速度向量，
##     会换算到节点本地坐标；向量为零时退回本地 +X）；
##   * 激活后，光头每个物理帧先按 linear_velocity 的长度（像素/秒）沿当前朝向前进，
##     同时朝向按 angular_velocity（弧度/秒）旋转，于是扫出一条圆弧 / 螺旋轨迹；
##   * 光头已经走过的轨迹就是光束中心线：`current_length` 是沿轨迹的弧长，
##     网格与判定只覆盖已经扫过、且不透明的部分。
##
## 匀速时转弯半径 = linear_velocity.length() / abs(angular_velocity)（角速度为 0 时就是直线）。
## 预警期间 `_draw()` 会沿“按当前线速度 / 角速度预测出的整条轨迹”画滚动虚线；
## angular_velocity 可以在任意时刻直接改：预警预览会重算，激活后只影响光头后续方向，
## 已经扫过的轨迹 / 判定不会改变。
##
## 用法（也可以直接调 manager.spawn_th15_laser 并在 damage 后传入线速度 / 角速度）：
##
##     var laser := TH15_HEAD_LASER.instantiate() as Th15HeadLaser
##     laser.position = Vector2(32, 240)          # 固定发射点
##     laser.rotation = 0.0                       # 节点朝向（决定本地 +X 的世界方向）
##     laser.beam_length = 500.0                  # 轨迹最大弧长
##     laser.linear_velocity = Vector2(180, 0)    # 头部线速度（世界坐标向量，px/s）
##     laser.angular_velocity = deg_to_rad(35.0)  # 头部转向角速度 rad/s
##     manager.add_child(laser)
##     manager.bullets.append(laser)
##
## 注意：路径是逐 tick 积分出来的，不是预烘焙的正弦 / 自定义曲线；继承来的
## curve_amplitude / curve_wavelength / curve_phase / custom_path 对本类无效。
## 线速度向量的长度决定前进速度（为零时退回 extend_speed，仍为零则按 1px/s 兜底），
## 角速度正数在屏幕坐标里顺时针。运行中改速度建议只改角速度：线速度参与
## current_length = |v| × t 的计算，中途改长度会让本 tick 的弧长重新按总时间结算。
##
## 性能：网格只按已经扫过的轨迹生成，不再预测整条 beam_length；判定用一串小段
## CollisionPolygon2D 追加（每 24px 提交一段），每 tick 只重算靠近光头的短 tip 段。
## 原来的整条 CollisionPolygon2D 节点保留下来当 tip，避免每帧重建整条长凹多边形。

const HEAD_SAMPLE_STEP := 4.0
const HEAD_EPSILON := 0.0001

# 实际已经扫过的轨迹（弧长 = current_length 的前缀）。先于 @export 声明，
# 避免属性 setter 在构造阶段访问到还没初始化的成员。
var _trace_points := PackedVector2Array([Vector2.ZERO])
var _trace_cumulative := PackedFloat32Array([0.0])
var _trace_heading: float = 0.0
var _trace_length: float = 0.0
# 预警预览路径（整条预测轨迹）。只有 WARNING 的 _draw / 外部查询会用到。
var _preview_points := PackedVector2Array([Vector2.ZERO])
var _preview_cumulative := PackedFloat32Array([0.0])
var _preview_dirty: bool = true
var _head_path_revision: int = 0


@export_group("Head Motion")
## 光头的线速度（世界坐标，像素/秒）。长度决定前进速度，方向决定初始朝向；
## angular_velocity 会让这个方向随时间旋转。继承来的 extend_speed 只在它为零时兜底。
@export var linear_velocity: Vector2 = Vector2(180.0, 0.0):
	set(value):
		if linear_velocity == value:
			return
		linear_velocity = value
		_on_head_motion_changed()
## 光头朝向的旋转角速度（弧度/秒）。0 = 一直直行；正数在屏幕坐标里顺时针转。
## 与线速度组合成圆弧轨迹，转弯半径 = linear_velocity.length() / abs(angular_velocity)。
@export_range(-24.0, 24.0, 0.01, "suffix:rad/s") var angular_velocity: float = 0.0:
	set(value):
		if is_equal_approx(angular_velocity, value):
			return
		angular_velocity = value
		_on_head_motion_changed()


func _get_head_speed() -> float:
	var speed := linear_velocity.length()
	if speed > HEAD_EPSILON:
		return speed
	return maxf(extend_speed, 1.0)


## linear_velocity 是节点外部的世界坐标速度；轨迹存在节点本地坐标里，
## 所以初始朝向要把速度向量反向旋转回节点本地。节点没进场景树时用 rotation。
func _initial_local_heading() -> float:
	if linear_velocity.length_squared() <= HEAD_EPSILON * HEAD_EPSILON:
		return 0.0
	var node_rotation := global_rotation if is_inside_tree() else rotation
	return linear_velocity.rotated(-node_rotation).angle()


func _path_revision() -> int:
	return _head_path_revision


## 头部路径只是逐 tick 追加，不会整体换形状；固定 0 让父类的分段判定保持增量。
func _collision_geometry_revision() -> int:
	return 0


## 头部运动学路径不使用父类按 custom_path 点列生成圆角条带的那套。
func _uses_custom_path_rows() -> bool:
	return false


func _enter_active() -> void:
	_reset_active_trace()
	super._enter_active()


func _refresh_visuals() -> void:
	if not _built:
		return
	if phase == Phase.WARNING:
		if _preview_dirty:
			_rebuild_preview_path()
	elif phase == Phase.ACTIVE or phase == Phase.FADING:
		if _extend_active_trace_to(current_length):
			_head_path_revision += 1
	super._refresh_visuals()


## 改角速度只记脏数据，不在这里同步重建：
##   * WARNING：下一次 _draw / 查询时会重算预览；
##   * ACTIVE / FADING：已扫过的轨迹不变，下个物理 tick 新追加的轨迹直接按新角速度走。
## 这样外部每 tick 改一次 angular_velocity 不会额外触发一次整条网格 / 判定重建。
func _on_head_motion_changed() -> void:
	_preview_dirty = true
	if _built and phase == Phase.WARNING:
		queue_redraw()


# ── 头部运动学轨迹 ──

func _reset_active_trace() -> void:
	_trace_points = PackedVector2Array([Vector2.ZERO])
	_trace_cumulative = PackedFloat32Array([0.0])
	_trace_heading = _initial_local_heading()
	_trace_length = 0.0


## 把已经扫过的轨迹延长到 target_length（沿弧长）；每段最多 HEAD_SAMPLE_STEP 像素。
## 轨迹只追加不改写，所以运行中改速度也不会把已经亮过的光束扭变形。
func _extend_active_trace_to(target_length: float) -> bool:
	var target := clampf(target_length, 0.0, beam_length)
	if target <= _trace_length + HEAD_EPSILON:
		return false
	var head_speed := maxf(_get_head_speed(), 0.0001)
	var appended := false
	while _trace_length < target - HEAD_EPSILON:
		var step := minf(target - _trace_length, HEAD_SAMPLE_STEP)
		var turn := angular_velocity * step / head_speed
		var middle_heading := _trace_heading + turn * 0.5
		var chord_scale := _arc_chord_scale(turn)
		var next_point := _trace_points[_trace_points.size() - 1] \
			+ Vector2.RIGHT.rotated(middle_heading) * step * chord_scale
		var next_length := _trace_cumulative[_trace_cumulative.size() - 1] + step
		_trace_points.append(next_point)
		_trace_cumulative.append(next_length)
		_trace_length = next_length
		_trace_heading += turn
		appended = true
	return appended


## 预警预览：从原点、初始朝向出发，按当前线速度 / 角速度算出整条 beam_length
## 轨迹。激活后不改速度的话，光头走的就是这条预测路径。
func _rebuild_preview_path() -> void:
	var points := PackedVector2Array([Vector2.ZERO])
	var cumulative := PackedFloat32Array([0.0])
	var length := 0.0
	var heading := _initial_local_heading()
	var head_speed := maxf(_get_head_speed(), 0.0001)
	while length < beam_length - HEAD_EPSILON:
		var step := minf(beam_length - length, HEAD_SAMPLE_STEP)
		var turn := angular_velocity * step / head_speed
		var middle_heading := heading + turn * 0.5
		var chord_scale := _arc_chord_scale(turn)
		var next_point := points[points.size() - 1] \
			+ Vector2.RIGHT.rotated(middle_heading) * step * chord_scale
		points.append(next_point)
		cumulative.append(length + step)
		length += step
		heading += turn
	_preview_points = points
	_preview_cumulative = cumulative
	_preview_dirty = false
	_head_path_revision += 1


## 一段圆弧用弦长近似弧长时的缩放：弦长 = 弧长 × sin(Δθ/2)/(Δθ/2)。
func _arc_chord_scale(turn: float) -> float:
	if absf(turn) < 0.0001:
		return 1.0
	return sin(turn * 0.5) / (turn * 0.5)


func _sample_path(points: PackedVector2Array, cumulative: PackedFloat32Array, s: float) -> Vector2:
	var count := cumulative.size()
	if count == 0:
		return Vector2.ZERO
	if count == 1:
		return points[0]
	var total := cumulative[count - 1]
	var target := clampf(s, 0.0, maxf(total, 0.0))
	var lo := 0
	var hi := count - 1
	while lo + 1 < hi:
		var mid := (lo + hi) >> 1
		if cumulative[mid] <= target:
			lo = mid
		else:
			hi = mid
	var span := cumulative[lo + 1] - cumulative[lo]
	var t := 0.0 if span <= 0.0 else clampf((target - cumulative[lo]) / span, 0.0, 1.0)
	return points[lo].lerp(points[lo + 1], t)


func curve_point_at(s: float) -> Vector2:
	if phase == Phase.WARNING:
		if _preview_dirty:
			_rebuild_preview_path()
		return _sample_path(_preview_points, _preview_cumulative, s)
	return _sample_path(_trace_points, _trace_cumulative, s)


## 用中心差分求当前路径在 s 处的切向量；比直接取某一段折线方向更平滑，
## 避免采样点处法线左右跳变让光束边缘出现锯齿。
func curve_tangent_at(s: float) -> Vector2:
	var cumulative := _preview_cumulative if phase == Phase.WARNING else _trace_cumulative
	var total := cumulative[cumulative.size() - 1] if not cumulative.is_empty() else 0.0
	if total <= HEAD_EPSILON:
		return Vector2.RIGHT
	var eps := minf(1.0, total * 0.25)
	var before := curve_point_at(maxf(s - eps, 0.0))
	var after := curve_point_at(minf(s + eps, total))
	var direction := after - before
	return direction.normalized() if direction.length_squared() > 0.0 else Vector2.RIGHT


# ── 网格：只生成已经扫过的那段，不预测看不见的 beam_length 远端 ──

func _rebuild_curve_mesh() -> void:
	if _curve_mesh == null:
		return
	# 预警期网格是隐藏的，只画 _draw 的预警线，不需要提前生成整条 beam_length 的网格。
	if phase == Phase.WARNING or _trace_points.size() < 2:
		_polygon_length = -1.0
		_polygon_revision = -1
		return
	var visual_height := beam_width + glow_width * 2.0
	var half_width := visual_height * 0.5
	var row_count := _trace_points.size()
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(row_count * 2)
	uvs.resize(row_count * 2)
	colors.resize(row_count * 2)
	for i in row_count:
		var previous := _trace_points[maxi(i - 1, 0)]
		var following := _trace_points[mini(i + 1, row_count - 1)]
		var direction := following - previous
		var tangent := direction.normalized() if direction.length_squared() > 0.0 else Vector2.RIGHT
		var offset := Vector2(-tangent.y, tangent.x) * half_width
		var center := _trace_points[i]
		var v := i * 2
		vertices[v] = center - offset
		vertices[v + 1] = center + offset
		var u := _trace_cumulative[i] / beam_length
		uvs[v] = Vector2(u, 0.0)
		uvs[v + 1] = Vector2(u, 1.0)
		colors[v] = Color.WHITE
		colors[v + 1] = Color.WHITE
	for i in row_count - 1:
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
	_polygon_length = -1.0
	_polygon_revision = -1
