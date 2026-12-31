extends BaseBullet
class_name Th15Laser

## TH15（东方绀珠传）风格的横向/纵向激光：
##   WARNING（细线预警 + 充能点） → ACTIVE（白芯彩边光束，有判定） → FADING（淡出，无判定） → DONE
##
## 和 TouhouBullet 一样继承 BaseBullet、放在 manager.bullets 里，碰撞交给 Soul/HitBox：
## 所以伤害/无敌帧/蓝橙红弹的类型规则全部沿用现有实现。
##
## 用法（也可以直接调 manager.spawn_th15_laser）：
##
##     var laser := TH15_LASER.instantiate() as Th15Laser
##     laser.position = Vector2(32, 240)   # 发射点
##     laser.rotation = 0.0               # 本地 +X 是光束方向
##     laser.beam_length = 500.0
##     laser.beam_width = 20.0            # 判定宽度 = 白色芯的宽度
##     laser.warn_time = 1.0
##     laser.fire_time = 2.0
##     laser.extend_speed = 180.0         # 0 = 瞬间铺满；>0 = 光头按 px/s 推进
##     manager.add_child(laser)
##     manager.bullets.append(laser)
##
## 关键约定：
##   * 只有 ACTIVE 且有长度时碰撞形状才启用；预警线、外圈辉光、淡出都不伤血。
##   * 判定用一条和光束同向的矩形（宽 = beam_width，长 = current_length），
##     不是逐帧移动的圆弹，所以高速推进也不会因为 1 tick 位移而穿过自机。
##   * 没有 direction 属性：绿魂的护盾只反弹带 direction 的子弹，不会把激光“弹回去”。
##   * 状态用整数物理帧推进，不 await、不用 Tween/随机数，回放可逐 tick 重现。
##     上面的 shader 用 TIME 只是视觉流动，不参与判定。


signal laser_finished(laser)

enum Phase {
	WARNING,
	ACTIVE,
	FADING,
	DONE,
}

const LASER_SHADER := preload("res://shader/th15_laser.gdshader")
const TICKS_PER_SECOND := 60.0


# 内部节点要放在 @export 之前：属性的 setter 可能会在对象构造/场景加载阶段被调用。
var phase: Phase = Phase.WARNING
var current_length: float = 0.0
## 拖尾（发射点一侧）已经收到哪里。可见/判定段是 [tail_length, current_length]。
## 默认 0；打开 tail_retract_speed 后它会沿光束向前追，光束随时间变短。
var tail_length: float = 0.0
var _state_tick: int = 0
var _warn_ticks: int = 0
var _fire_ticks: int = 0
var _fade_ticks: int = 0
var _beam: ColorRect = null
var _beam_material: ShaderMaterial = null
var _collision: CollisionShape2D = null
var _shape: RectangleShape2D = null
var _built := false


@export_group("Geometry")
## 光束从原点沿本地 +X 方向最多伸多远（像素）。
@export var beam_length: float = 900.0:
	set(value):
		beam_length = maxf(value, 1.0)
		_refresh_visuals()
## 实际判定宽度，也是白色核心的宽度（像素）。外圈辉光比它宽、但不算判定。
@export var beam_width: float = 18.0:
	set(value):
		beam_width = maxf(value, 1.0)
		_refresh_visuals()
## 单侧辉光在核心之外多画多少像素（只影响外观）。
@export var glow_width: float = 18.0:
	set(value):
		glow_width = maxf(value, 0.0)
		_refresh_visuals()

@export_group("Timing")
## 预警细线的持续时间（秒，换算成物理帧，至少 0）。
@export var warn_time: float = 1.0
## 光束持续伤害的时间（秒，至少 1 tick）。
@export var fire_time: float = 1.6
## 熄火后的视觉淡出时间（秒，至少 1 tick；淡出期间没有判定）。
@export var fade_time: float = 0.2
## 0 = 进入 ACTIVE 的瞬间整条光束就位；>0 = 光束头按这个速度（像素/秒）从原点推进。
@export_range(0.0, 4000.0, 1.0, "suffix:px/s") var extend_speed: float = 0.0
## 拖尾收缩速度（像素/秒）：>0 时，进入 ACTIVE 并等 tail_delay 秒后，
## 尾端从发射点沿光束向前追，可见/判定段变成 [tail_length, current_length]。
## 尾端追上光束头时光束消失并提前结束（不会等到 fire_time 满）。0 = 关闭，尾巴一直留在原点。
@export_range(0.0, 4000.0, 1.0, "suffix:px/s") var tail_retract_speed: float = 0.0
## 进入 ACTIVE 后先等多少秒再开始收尾（比如 0.25 = 先完整亮 0.25 秒，再让尾巴追上去）。
@export var tail_delay: float = 0.0
## 尾端透明渐变长度（像素）：>0 时，tail_length 处 alpha=0，沿光束向光头方向用 smoothstep
## 渐变回完全不透明；尾端不再画实心圆球。0 = 关闭（原来的实心圆头）。
## 超过当前有效段长度时会自动夹到有效段长度，保证光头始终不透明。
@export_range(0.0, 4000.0, 1.0, "suffix:px") var tail_fade_length: float = 0.0

@export_group("Looks")
@export var glow_color: Color = Color(1.0, 0.16, 0.38, 1.0):
	set(value):
		glow_color = value
		_refresh_visuals()
		if _built:
			queue_redraw()
@export var core_color: Color = Color(1.0, 0.96, 0.90, 1.0):
	set(value):
		core_color = value
		_refresh_visuals()


func _init() -> void:
	# 激光是一整条持续判定，不能像普通点弹那样 hit_destory；也不让 BaseBullet 按
	# 贴图包围盒自动 clear（我们用的是自绘的 ColorRect，没有可缓存的 Sprite2D）。
	hit_destory = false
	autofree = false
	collision_layer = 4
	collision_mask = 2


func _ready() -> void:
	_build_nodes()
	_configure_timers()
	_state_tick = 0
	if _warn_ticks > 0:
		_enter_warning()
	else:
		_enter_active()
	# 放在最后：BaseBullet._ready() 会缓存子节点 / 可视范围
	super._ready()


func _physics_process(_delta: float) -> void:
	if phase == Phase.DONE:
		return
	match phase:
		Phase.WARNING:
			_state_tick += 1
			if _state_tick >= _warn_ticks:
				_enter_active()
			else:
				queue_redraw()
		Phase.ACTIVE:
			_state_tick += 1
			var active_seconds := float(_state_tick) / TICKS_PER_SECOND
			var head_speed := _get_head_speed()
			if head_speed > 0.0:
				current_length = minf(beam_length, head_speed * active_seconds)
			if tail_retract_speed > 0.0:
				var tail_seconds := maxf(active_seconds - tail_delay, 0.0)
				tail_length = minf(current_length, tail_retract_speed * tail_seconds)
				# 尾巴真的开始收之后追上光头 = 整条光束已经消失，直接结束。
				if active_seconds > tail_delay and tail_length >= current_length - 0.0001:
					_finish()
					return
			if _state_tick >= _fire_ticks:
				if head_speed > 0.0:
					current_length = minf(beam_length, head_speed * float(_fire_ticks) / TICKS_PER_SECOND)
				_enter_fading()
			else:
				_refresh_visuals()
		Phase.FADING:
			_state_tick += 1
			if _state_tick >= _fade_ticks:
				_finish()
			else:
				_refresh_visuals()


# ── 对外查询 ──

## 当前有效判定段的起点（沿光束的 s）：尾端的透明渐变部分不算判定。
## tail_fade_length=0 时就是 tail_length；渐变长度超过可见段时返回 current_length（整条透明 → 无判定）。
func get_collision_start() -> float:
	var head := maxf(current_length, 0.0)
	var tail := clampf(tail_length, 0.0, head)
	var visible_span := head - tail
	return tail + clampf(tail_fade_length, 0.0, visible_span)


## 现在是否会造成伤害（ACTIVE 且不透明判定段还有长度）。
func is_dangerous() -> bool:
	return phase == Phase.ACTIVE and current_length > get_collision_start() + 0.0001


## 光束头当前的世界坐标（给调试 / 测试画判定用）。
func get_tip_global_position() -> Vector2:
	return to_global(Vector2(current_length, 0.0))


## 尾端当前的世界坐标（没开拖尾时就是发射点）。
func get_tail_global_position() -> Vector2:
	return to_global(Vector2(tail_length, 0.0))


## 当前生效的矩形判定起点（透明渐变结束、开始不透明的位置）。
func get_collision_start_global_position() -> Vector2:
	return to_global(Vector2(get_collision_start(), 0.0))


## 当前生效的矩形判定的世界坐标端点（判定起点 → 光头；不含宽度）。
func get_hit_segment_global() -> PackedVector2Array:
	return PackedVector2Array([get_collision_start_global_position(), get_tip_global_position()])


# ── 生命周期 ──

func _build_nodes() -> void:
	if _built:
		return
	_beam = ColorRect.new()
	_beam.name = "Beam"
	_beam.color = Color.WHITE
	_beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_beam.focus_mode = Control.FOCUS_NONE
	_beam.z_index = 1
	_beam_material = ShaderMaterial.new()
	_beam_material.shader = LASER_SHADER
	_beam_material.set_shader_parameter(
		"srgb_compensate",
		bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", true))
	)
	_beam.material = _beam_material
	add_child(_beam)

	_collision = CollisionShape2D.new()
	_collision.name = "CollisionShape2D"
	_shape = RectangleShape2D.new()
	_shape.size = Vector2(1.0, beam_width)
	_collision.shape = _shape
	_collision.disabled = true
	add_child(_collision)
	_built = true


func _configure_timers() -> void:
	_warn_ticks = maxi(0, roundi(warn_time * TICKS_PER_SECOND))
	_fire_ticks = maxi(1, roundi(fire_time * TICKS_PER_SECOND))
	_fade_ticks = maxi(1, roundi(fade_time * TICKS_PER_SECOND))


## 光束头每秒沿路径前进多少像素。默认就是 extend_speed；子类可以覆盖成自己的
## “头部线速度”来源（比如按线速度 / 角速度移动光头的 Th15HeadLaser）。
func _get_head_speed() -> float:
	return extend_speed


func _enter_warning() -> void:
	phase = Phase.WARNING
	_state_tick = 0
	current_length = 0.0
	tail_length = 0.0
	_refresh_visuals()
	queue_redraw()


func _enter_active() -> void:
	phase = Phase.ACTIVE
	_state_tick = 0
	current_length = beam_length if _get_head_speed() <= 0.0 else 0.0
	tail_length = 0.0
	_refresh_visuals()
	queue_redraw()


func _enter_fading() -> void:
	phase = Phase.FADING
	_state_tick = 0
	_refresh_visuals()
	queue_redraw()


func _finish() -> void:
	phase = Phase.DONE
	if _collision:
		_collision.disabled = true
	if _beam:
		_beam.visible = false
	set_physics_process(false)
	laser_finished.emit(self)
	clear()


# ── 外观 / 形状同步 ──

func _refresh_visuals() -> void:
	if not _built:
		return
	var visual_height := beam_width + glow_width * 2.0
	_beam.position = Vector2(0.0, -visual_height * 0.5)
	# 着色器里的光束头会向 x=beam_length 之外再画半圈圆头和辉光；ColorRect 要多留一截
	# 画布，否则 beam_length 正好到最大长度时，圆头会被节点右边界硬生生切平。
	# UV.x 会超过 1（x = UV.x × beam_length 仍等于实际像素），shader 的 SDF 不受影响。
	_beam.size = Vector2(beam_length + beam_width + glow_width * 2.0, visual_height)
	var head := clampf(current_length, 0.0, beam_length)
	var tail := clampf(tail_length, 0.0, head)
	var visible_span := head - tail
	var show_beam := (phase == Phase.ACTIVE or phase == Phase.FADING) and visible_span > 0.0001
	_beam.visible = show_beam

	var strength := 1.0
	if phase == Phase.FADING:
		strength = clampf(1.0 - float(_state_tick) / float(maxi(1, _fade_ticks)), 0.0, 1.0)
	elif phase == Phase.DONE:
		strength = 0.0

	_beam_material.set_shader_parameter("core_color", core_color)
	_beam_material.set_shader_parameter("glow_color", glow_color)
	_beam_material.set_shader_parameter("core_width", beam_width)
	_beam_material.set_shader_parameter("visual_height", visual_height)
	_beam_material.set_shader_parameter("beam_length", beam_length)
	_beam_material.set_shader_parameter("canvas_length", _beam.size.x)
	_beam_material.set_shader_parameter("tail_length", tail if show_beam else 0.0)
	_beam_material.set_shader_parameter("tail_fade", minf(tail_fade_length, visible_span) if show_beam else 0.0)
	_beam_material.set_shader_parameter("visible_length", head if show_beam else 0.0)
	_beam_material.set_shader_parameter("strength", strength)

	# 碰撞只覆盖不透明段 [tail + 渐变长度, head]；透明渐变区不算判定。
	var hit_start := tail + clampf(tail_fade_length, 0.0, visible_span)
	var hit_span := head - hit_start
	var dangerous := phase == Phase.ACTIVE and hit_span > 0.0001
	_collision.disabled = not dangerous
	if dangerous:
		_shape.size = Vector2(maxf(hit_span, 1.0), beam_width)
		_collision.position = Vector2((hit_start + head) * 0.5, 0.0)


## 预览用的静态绘制：只画预警时的细线和充能点；光束本体由子节点 Beam 的 shader 绘制。
func _draw() -> void:
	if phase != Phase.WARNING or _warn_ticks <= 0:
		return
	var progress := clampf(float(_state_tick) / float(_warn_ticks), 0.0, 1.0)
	var pulse := 0.65 + 0.35 * sin(progress * TAU * 2.5)
	var alert := Color(glow_color.r, glow_color.g, glow_color.b, 1.0)
	var hot := Color(core_color.r, core_color.g, core_color.b, 1.0)

	# 一条很淡的预热线，帮玩家看清激光最终会覆盖哪里。
	draw_line(Vector2.ZERO, Vector2(beam_length, 0.0), Color(alert.r, alert.g, alert.b, 0.28), 5.0, true)

	# 朝发射方向滚动的虚线，像 TH15 的“预警条”。
	var dash_length := 11.0
	var gap_length := 8.0
	var step := dash_length + gap_length
	var offset := fmod(float(_state_tick) / TICKS_PER_SECOND * 58.0, step)
	var cursor := -offset
	while cursor < beam_length:
		var a := maxf(cursor, 0.0)
		var b := minf(cursor + dash_length, beam_length)
		if b > a:
			draw_line(Vector2(a, 0.0), Vector2(b, 0.0),
				Color(hot.r, hot.g, hot.b, 0.55 + 0.35 * pulse), 1.8, true)
		cursor += step

	# 发射点上的充能点：预警越接近结束，越大越亮。
	var charge_radius := 2.5 + 3.5 * progress
	draw_circle(Vector2.ZERO, charge_radius + 4.0, Color(alert.r, alert.g, alert.b, 0.22))
	draw_circle(Vector2.ZERO, charge_radius, Color(hot.r, hot.g, hot.b, 0.90))
