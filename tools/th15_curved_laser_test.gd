extends Node

## TH15 曲线激光（「纯粹的疯狂」那种拐弯激光）的无头自测：
##   godot --headless --path . res://tools/Th15CurvedLaserTest.tscn
##
## 重点验“弯的”这件事真的生效，而不只是画了一条曲线：
##   * 中心线公式 / s=0 必在原点 / 切向量和法向量；
##   * 曲线上的点会被命中，同 x 的“直线路径点”反而不被命中；
##   * 外圈辉光和光束头还没扫到的弯道不算判定；
##   * CollisionPolygon2D 随 current_length 逐 tick 变长（extend_speed）；
##   * 两次运行 60 tick 的相位 / 长度 / 多边形顶点数 / HP 轨迹一致。

const CURVED_LASER_SCENE := preload("res://scene/battle/bullets/th15_laser/th15_curved_laser.tscn")
const SOUL_SCENE := preload("res://scene/battle/soul/soul.tscn")

var failures: int = 0


class DummyCurvedManager extends BaseEnemyTurnManager:
	func get_visible_rect() -> Rect2:
		return Rect2(0, 0, 640, 480)


func _ready() -> void:
	await _test_math_and_lifecycle()
	await _test_hit_follows_the_wave()
	await _test_glow_and_unreached_curve_are_safe()
	await _test_extend_speed_grows_curved_polygon()
	await _test_deterministic_trace()
	await _test_custom_polyline_and_collision()
	await _test_custom_smooth_curve()
	await _test_tail_with_extending_curve()
	await _test_custom_chunked_collision()

	print("=== %s ===" % ("全部通过" if failures == 0 else "有 %d 处问题" % failures))
	get_tree().quit(1 if failures > 0 else 0)


# ── 1. 曲线数学 + 生命周期 ──

func _test_math_and_lifecycle() -> void:
	print("--- 1. 中心线公式 / s=0 原点 / 切法向量 / 生命周期")
	var arena := _new_arena(Vector2(100, 420))
	var mgr: DummyCurvedManager = arena["mgr"]
	var laser: Th15CurvedLaser = mgr.spawn_th15_curved_laser(
		Vector2(20, 100), 0.0, 360.0, 36.0, 160.0, 0.7, 12.0, 0.2, 0.3, 0.0, 2.0,
		BaseBullet.Type.ORANGE
	)
	var mesh := laser.get_node("CurveMesh") as MeshInstance2D
	var polygon := laser.get_node("CollisionPolygon2D") as CollisionPolygon2D
	var k := TAU / 160.0
	var expected := Vector2(200.0, 36.0 * (sin(k * 200.0 + 0.7) - sin(0.7)))
	var tangent := laser.curve_tangent_at(200.0)
	var normal := laser.curve_normal_at(200.0)

	_expect(laser is Th15Laser, "Th15CurvedLaser 继承直线型 Th15Laser 的状态机与 BaseBullet 接入")
	_expect(mgr.bullets.has(laser), "spawn_th15_curved_laser 会进 manager.bullets")
	_expect(laser.collision_layer == 4 and laser.collision_mask == 2, "碰撞层与其它子弹一致")
	_expect(laser.get("direction") == null, "没有 direction 属性 → 绿魂护盾不会把它弹回去")
	_expect(laser.type == BaseBullet.Type.ORANGE, "type 参数传进去了")
	_expect(laser.curve_point_at(0.0).is_equal_approx(Vector2.ZERO),
		"curve_phase=0.7 时 s=0 仍严格在 origin（相位只改变起步摆动）")
	_expect(laser.curve_point_at(200.0).is_equal_approx(expected), "curve_point_at(200) 命中正弦横向偏移公式")
	_expect(tangent.is_equal_approx(Vector2(1.0, 36.0 * k * cos(k * 200.0 + 0.7)).normalized()),
		"curve_tangent_at 是公式的导数方向")
	_expect(absf(tangent.dot(normal)) < 0.0001 and absf(tangent.length() - 1.0) < 0.0001,
		"切向量、法向量正交且归一")

	_expect(laser.phase == Th15Laser.Phase.WARNING and polygon.disabled and not mesh.visible,
		"WARNING：没有碰撞、还没有显示光束网格")
	_expect(mesh.mesh is ArrayMesh and (mesh.mesh as ArrayMesh).get_surface_count() == 1,
		"整条曲线的三角带网格已预先生成")
	await _wait_ticks(5)
	_expect(laser.phase == Th15Laser.Phase.WARNING and polygon.disabled and laser.current_length == 0.0,
		"预警进行中仍然安全")

	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 60)
	_expect(active_ok, "warn_time 到点进入 ACTIVE")
	_expect(laser.is_dangerous() and not polygon.disabled and mesh.visible,
		"ACTIVE：CollisionPolygon2D 启用、曲线网格可见")
	_expect(is_equal_approx(laser.current_length, 360.0), "extend_speed=0：整条曲线瞬间点亮")
	_expect(polygon.polygon.size() >= 10, "判定多边形包含整条弯曲带的左右两条边")
	_expect(laser.get_tip_global_position().is_equal_approx(Vector2(20, 100) + laser.curve_point_at(360.0)),
		"get_tip_global_position 返回的确实是曲线头，不是旋转后的 +X 终点")

	var fading_ok := await _wait_phase(laser, Th15Laser.Phase.FADING, 80)
	_expect(fading_ok and not laser.is_dangerous() and polygon.disabled and mesh.visible,
		"FADING：立刻关判定，但网格还显示淡出")
	var finished := false
	for i in 40:
		if not is_instance_valid(laser) or laser.phase == Th15Laser.Phase.DONE:
			finished = true
			break
		await get_tree().physics_frame
	_expect(finished, "淡出结束 → DONE 并释放")
	await get_tree().process_frame
	_expect(mgr.bullets.is_empty(), "DONE 后自动从 manager.bullets 移除")
	await _free_arena(arena)


# ── 2. 命中点真的跟着波浪走 ──

func _test_hit_follows_the_wave() -> void:
	print("--- 2. 曲线上的点被命中，同 x 的“直线路径点”不被命中")
	# anchor=(20,240), s=200 ⇒ 中心线点 (220, 240 + 36×sin(2π×200/160))
	# x 坐标等于 s，所以“同 x”只可能是 s=200；此时波浪把光带移到了 y=276。
	var wave_arena := _new_arena(Vector2(220, 276))
	var wave_mgr: DummyCurvedManager = wave_arena["mgr"]
	var wave_laser: Th15CurvedLaser = wave_mgr.spawn_th15_curved_laser(
		Vector2(20, 240), 0.0, 340.0, 36.0, 160.0, 0.0, 12.0, 0.05, 0.4
	)
	_expect((wave_laser.position + wave_laser.curve_point_at(200.0)).is_equal_approx(Vector2(220, 276)),
		"预设命中点 (220,276) 确实在 s=200 的曲线中心线上")
	var active_ok := await _wait_phase(wave_laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "波浪激光进入 ACTIVE")
	var wave_hit := await _wait_hp_at_most(wave_arena["status"], 97, 20)
	_expect(wave_hit, "站在弯曲中心线上的自机被扣血")
	await _free_arena(wave_arena)

	# 同一个 x=220、但站在直线路径 y=240 上：直线激光会命中，曲线激光到这里能躲开。
	var line_arena := _new_arena(Vector2(220, 240))
	var line_mgr: DummyCurvedManager = line_arena["mgr"]
	var line_laser: Th15CurvedLaser = line_mgr.spawn_th15_curved_laser(
		Vector2(20, 240), 0.0, 340.0, 36.0, 160.0, 0.0, 12.0, 0.05, 0.4
	)
	var line_active := await _wait_phase(line_laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(line_active, "直线对照组激光进入 ACTIVE")
	await _wait_ticks(10)
	_expect(line_arena["status"].hp == 99,
		"站在同 x 的旧直线路径 (220,240)：曲线已弯走 36px，所以不被命中")
	await _free_arena(line_arena)


# ── 3. 辉光 / 未扫到的弯道不算判定 ──

func _test_glow_and_unreached_curve_are_safe() -> void:
	print("--- 3. 外圈辉光不算判定；光束头还没扫到的弯道也不算")
	var anchor := Vector2(20, 240)
	var arena := _new_arena(Vector2(100, 420))
	var mgr: DummyCurvedManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var laser: Th15CurvedLaser = mgr.spawn_th15_curved_laser(
		anchor, 0.0, 340.0, 36.0, 160.0, 0.0, 10.0, 0.05, 0.35, 0.0, 2.0,
		BaseBullet.Type.NORMAL, Color(1.0, 0.16, 0.38, 1.0), 30.0
	)
	var s := 200.0
	var center := anchor + laser.curve_point_at(s)
	soul.position = center + laser.curve_normal_at(s) * 15.0
	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "激光进入 ACTIVE")
	await _wait_ticks(6)
	_expect(status.hp == 99, "在曲线法线方向偏 15px：只吃到 30px 辉光，不扣血")

	soul.position = center
	var hit := await _wait_hp_at_most(status, 97, 15)
	_expect(hit, "挪到曲线白芯中心后扣血")
	await _free_arena(arena)

	# 带光束头推进：远端的弯道要等光头真的走到才会伤人。
	var grow_arena := _new_arena(Vector2(100, 420))
	var grow_mgr: DummyCurvedManager = grow_arena["mgr"]
	var grow_soul: Soul = grow_arena["soul"]
	var grow_status: PlayerStatus = grow_arena["status"]
	var grow_laser: Th15CurvedLaser = grow_mgr.spawn_th15_curved_laser(
		Vector2(20, 300), 0.0, 400.0, 32.0, 160.0, 0.0, 12.0, 0.05, 1.2, 180.0
	)
	var polygon := grow_laser.get_node("CollisionPolygon2D") as CollisionPolygon2D
	# 远端 s=300 的曲线点先算出来，光头 180px/s 要 ~1.67s 才能走到。
	var far_point := grow_laser.position + grow_laser.curve_point_at(300.0)
	grow_soul.position = far_point
	var grow_active := await _wait_phase(grow_laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(grow_active, "推进型曲线激光进入 ACTIVE")
	await _wait_ticks(14)
	_expect(grow_laser.current_length > 20.0 and grow_laser.current_length < 80.0,
		"约 14 tick 后光头只走了 %.1fpx" % grow_laser.current_length)
	_expect(grow_status.hp == 99, "s=300 的远端弯道还没被光头扫到：安全")
	var max_poly_x := -INF
	for point in polygon.polygon:
		max_poly_x = maxf(max_poly_x, point.x)
	_expect(max_poly_x <= grow_laser.current_length + grow_laser.beam_width,
		"判定多边形的最大 x 只到当前光头附近（max_x=%.1f, length=%.1f）" % [max_poly_x, grow_laser.current_length])

	grow_soul.position = grow_laser.position + grow_laser.curve_point_at(30.0)
	var grow_hit := await _wait_hp_at_most(grow_status, 97, 15)
	_expect(grow_hit, "挪进已经点亮的前段曲线后正常扣血")
	await _free_arena(grow_arena)


# ── 4. extend_speed 的额外同步检查 ──

func _test_extend_speed_grows_curved_polygon() -> void:
	print("--- 4. extend_speed：曲线判定多边形逐 tick 沿曲线生长")
	var arena := _new_arena(Vector2(100, 420))
	var mgr: DummyCurvedManager = arena["mgr"]
	var laser: Th15CurvedLaser = mgr.spawn_th15_curved_laser(
		Vector2(20, 300), 0.0, 400.0, 24.0, 120.0, 0.4, 12.0, 0.05, 1.0, 240.0
	)
	var polygon := laser.get_node("CollisionPolygon2D") as CollisionPolygon2D
	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "激光进入 ACTIVE")
	_expect(laser.current_length == 0.0 and polygon.disabled, "刚进 ACTIVE：光头还在原点，没有判定")
	await _wait_ticks(12)
	var len1 := laser.current_length
	var poly1_count := polygon.polygon.size()
	_expect(len1 > 20.0 and len1 < 400.0, "12 tick 后光头只走了一小段（实际 %.1f）" % len1)
	_expect(not polygon.disabled and poly1_count > 0, "这一段已经形成碰撞多边形")
	await _wait_ticks(8)
	var len2 := laser.current_length
	_expect(len2 > len1 and polygon.polygon.size() >= poly1_count,
		"再走 8 tick：光头继续前进、判定多边形继续变长")
	await _free_arena(arena)


# ── 5. 两次运行逐 tick 一致 ──

func _test_deterministic_trace() -> void:
	print("--- 5. 两次运行 60 tick：相位 / 长度 / 多边形 / HP 轨迹一致")
	var a := await _simulate_trace()
	var b := await _simulate_trace()
	var diff := _first_diff(a, b)
	_expect(a.size() == 60 and diff < 0, "两次运行的曲线激光状态逐 tick 完全一致")
	if diff >= 0:
		print("      A: ", a[diff])
		print("      B: ", b[diff])


func _simulate_trace() -> Array[String]:
	var arena := _new_arena(Vector2(100, 420))
	var mgr: DummyCurvedManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var first: Th15CurvedLaser = mgr.spawn_th15_curved_laser(
		Vector2(20, 240), 0.0, 260.0, 24.0, 120.0, 0.0, 12.0, 0.08, 0.35, 0.0
	)
	mgr.spawn_th15_curved_laser(
		Vector2(100, 492), -PI * 0.5, 300.0, 18.0, 90.0, 1.1, 10.0, 0.12, 0.45, 200.0
	)
	# 让自机站在第一发已点亮曲线段的中心线上（x=160 → s=140）。
	soul.position = first.position + first.curve_point_at(140.0)

	var trace: Array[String] = []
	for i in 60:
		await get_tree().physics_frame
		var parts := PackedStringArray()
		parts.append("hp=%d" % status.hp)
		parts.append("nb=%d" % mgr.bullets.size())
		for b in mgr.bullets:
			if b is Th15CurvedLaser:
				var laser := b as Th15CurvedLaser
				var polygon := laser.get_node("CollisionPolygon2D") as CollisionPolygon2D
				parts.append("%d:%.4f:%d:%s" % [
					laser.phase, laser.current_length, polygon.polygon.size(), polygon.disabled
				])
		trace.append("|".join(parts))
	await _free_arena(arena)
	return trace


# ── 6. 自定义折线 ──

func _test_custom_polyline_and_collision() -> void:
	print("--- 6. 自定义路径：点列 → 曲线 / 弧长缩放 / 拐弯判定")
	var arena := _new_arena(Vector2(100, 420))
	var mgr: DummyCurvedManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var points := PackedVector2Array([Vector2.ZERO, Vector2(100, 0), Vector2(100, 100)])
	var laser: Th15CurvedLaser = mgr.spawn_th15_custom_laser(
		Vector2(20, 80), 0.0, points, 400.0, 12.0, 0.05, 0.35, 0.0, 2.0,
		BaseBullet.Type.NORMAL, Color(1.0, 0.16, 0.38, 1.0), 14.0, false
	)
	_expect(laser.custom_path is Curve2D, "spawn_th15_custom_laser 会创建并挂上自定义 Curve2D")
	_expect(laser.curve_point_at(0.0).is_equal_approx(Vector2.ZERO), "s=0 仍固定在发射点")
	_expect(laser.curve_point_at(200.0).is_equal_approx(Vector2(200, 0)),
		"原长 200 的折线等比缩放到 beam_length=400：s=200 正好在转角 (200,0)")
	_expect(laser.curve_point_at(400.0).is_equal_approx(Vector2(200, 200)),
		"s=400 到达自定义路径末端 (200,200)")
	_expect(laser.curve_point_at(210.0).is_equal_approx(Vector2(200, 10)),
		"第二段按弧长推进：s=210 在竖直段上 10px 处")
	_expect(laser.curve_tangent_at(100.0).is_equal_approx(Vector2.RIGHT)
		and laser.curve_tangent_at(300.0).is_equal_approx(Vector2.DOWN),
		"切线在水平段向右、竖直段向下")

	# 自机放到拐角之后的竖直段（s=300 ⇒ 本地 (200,100)）。
	soul.position = laser.position + laser.curve_point_at(300.0)
	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "自定义曲线激光进入 ACTIVE")
	var hit := await _wait_hp_at_most(status, 97, 20)
	_expect(hit, "站在自定义折线的第二段（竖直段）上被命中")
	await _free_arena(arena)


# ── 7. 平滑点列 / 直接放 Curve2D / 回退正弦 ──

func _test_custom_smooth_curve() -> void:
	print("--- 7. 平滑自定义曲线 / 直接赋 Curve2D / 清空后回退正弦")
	var arena := _new_arena(Vector2(100, 420))
	var mgr: DummyCurvedManager = arena["mgr"]
	var points := PackedVector2Array([Vector2.ZERO, Vector2(120, -80), Vector2(240, 0)])
	var laser: Th15CurvedLaser = mgr.spawn_th15_custom_laser(
		Vector2(20, 300), 0.0, points, 360.0, 10.0, 0.05, 0.2, 0.0, 2.0,
		BaseBullet.Type.NORMAL, Color(1.0, 0.16, 0.38, 1.0), 12.0, true
	)
	var raw_length := laser.custom_path.get_baked_length()
	_expect(raw_length > 240.0, "smooth=true 用贝塞尔手柄把三点连成了比折线弦更长的曲线")
	_expect(laser.curve_point_at(180.0).y < -20.0, "smooth 曲线弧长中点向上鼓起（不是折线）")
	_expect(laser.curve_point_at(360.0).is_equal_approx(points[2] * (360.0 / raw_length)),
		"平滑曲线末端 = 原始终点按总弧长等比缩放")

	# 直接给一个自己建的 Curve2D（这里是一段有来有回的自定义路径）。
	var path := Curve2D.new()
	path.add_point(Vector2(0, 0), Vector2.ZERO, Vector2(80, 0))
	path.add_point(Vector2(200, 80), Vector2(-80, 0), Vector2(80, 0))
	path.add_point(Vector2(400, 0), Vector2(-80, 0), Vector2.ZERO)
	laser.custom_path = path
	_expect(laser.custom_path == path and laser.custom_path.get_baked_length() > 0.0,
		"可以直接替换成自己建的 Curve2D")
	_expect(laser.curve_point_at(0.0).is_equal_approx(Vector2.ZERO),
		"替换自定义路径后起点仍在发射点")

	laser.custom_path = null
	var sine_point := Vector2(123.0, laser.curve_amplitude * (
		sin(TAU * 123.0 / laser.curve_wavelength + laser.curve_phase) - sin(laser.curve_phase)
	))
	_expect(laser.curve_point_at(123.0).is_equal_approx(sine_point),
		"custom_path = null 后自动退回正弦公式")
	await _free_arena(arena)


# ── 8. 曲线 + 光头推进 + 拖尾收缩 ──

func _test_tail_with_extending_curve() -> void:
	print("--- 8. 曲线拖尾：透明渐变不算判定，碰撞只看不透明段 [tail+fade, head]")
	var arena := _new_arena(Vector2(100, 420))
	var mgr: DummyCurvedManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var laser: Th15CurvedLaser = mgr.spawn_th15_curved_laser(
		Vector2(20, 300), 0.0, 360.0, 24.0, 120.0, 0.0,
		12.0, 0.05, 3.0, 220.0, 2.0, BaseBullet.Type.NORMAL,
		Color(1.0, 0.16, 0.38, 1.0), 14.0, 120.0, 0.25, 100.0
	)
	var polygon := laser.get_node("CollisionPolygon2D") as CollisionPolygon2D
	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "带拖尾的曲线激光进入 ACTIVE")

	# 30 tick：active_seconds=0.5，head=110，tail=30，可见段 80 < 透明渐变 100。
	await _wait_ticks(30)
	_expect(absf(laser.current_length - 110.0) <= 8.0,
		"约 30 tick 后光头推进到 ≈110px（实际 %.1f）" % laser.current_length)
	_expect(laser.tail_length > 15.0 and laser.tail_length < laser.current_length - 20.0,
		"tail_delay=0.25s 后尾端已往前追到 %.1fpx，仍有可见段" % laser.tail_length)
	_expect(is_equal_approx(float(laser._curve_material.get_shader_parameter("tail_length")), laser.tail_length),
		"shader 的 tail_length uniform 与模拟 tail_length 同步")
	_expect(is_equal_approx(float(laser._curve_material.get_shader_parameter("tail_fade")),
		laser.current_length - laser.tail_length),
		"tail_fade_length=100 > 有效段时会夹到 head-tail：整段都是透明渐变")
	_expect(laser.get_collision_start() == laser.current_length and not laser.is_dangerous() and polygon.disabled,
		"整段都在透明渐变里时碰撞形状禁用（透明部分不伤人）")
	_expect(laser.get_hit_segment_global().is_empty(), "没有不透明段时命中折线为空")

	# 再等 30 tick：t=1.0s，head=220，tail=90，可见 130；渐变 100 → 碰撞起点 190，不透明段 190..220。
	await _wait_ticks(30)
	_expect(absf(laser.current_length - 220.0) <= 8.0 and absf(laser.tail_length - 90.0) <= 8.0,
		"60 tick 后 head≈220、tail≈90（实际 %.1f / %.1f）" % [laser.current_length, laser.tail_length])
	var hit_start := laser.get_collision_start()
	var hit_span := laser.current_length - hit_start
	_expect(hit_span > 10.0 and hit_span < laser.current_length - laser.tail_length,
		"碰撞起点 = tail + min(fade, 可见段)，不透明判定段只占 %.1fpx" % hit_span)
	_expect(laser.is_dangerous() and not polygon.disabled, "有非透明段后碰撞恢复，且只覆盖不透明段")

	var segment := laser.get_hit_segment_global()
	_expect(segment.size() >= 2 and segment[0].is_equal_approx(laser.get_collision_start_global_position())
		and segment[segment.size() - 1].is_equal_approx(laser.get_tip_global_position()),
		"get_hit_segment_global 返回 [透明渐变结束处, 光头] 这段曲线")
	_expect(not segment[0].is_equal_approx(laser.get_tail_global_position()),
		"命中折线不再从可见尾端开始")
	var min_x := INF
	var max_x := -INF
	for point in polygon.polygon:
		min_x = minf(min_x, point.x)
		max_x = maxf(max_x, point.x)
	_expect(min_x >= hit_start - laser.beam_width and max_x <= laser.current_length + laser.beam_width,
		"判定多边形只覆盖 [hit_start, head] 附近（x %.1f..%.1f，hit_start %.1f，head %.1f）" % [
			min_x, max_x, hit_start, laser.current_length
		])

	# 站到尾巴后方的旧弯道：安全。
	soul.position = laser.position + laser.curve_point_at(laser.tail_length * 0.3)
	await _wait_ticks(3)
	_expect(status.hp == 99, "弯道上已经被尾巴收掉的旧位置不再有判定")

	# 站到当前透明渐变区的曲线中心线：仍然安全（尾巴和碰撞起点都在向前走，用中点保证仍在渐变区）。
	var gradient_s := laser.tail_length + (laser.get_collision_start() - laser.tail_length) * 0.5
	soul.position = laser.position + laser.curve_point_at(gradient_s)
	await _wait_ticks(3)
	_expect(status.hp == 99, "曲线激光的透明渐变区（tail 与 hit_start 之间）不伤血")

	# 挪到当前不透明段（靠近光头）：正常命中。
	soul.position = laser.position + laser.curve_point_at(laser.current_length - 12.0)
	var hit := await _wait_hp_at_most(status, 97, 15)
	_expect(hit, "不透明段（hit_start 到 head 之间）仍然正常命中")
	await _free_arena(arena)


# ── 9. 自定义路径也走分段判定 ──

func _test_custom_chunked_collision() -> void:
	print("--- 9. 自定义路径：延长时按 24px 追加判定小段，旧段照常命中")
	var arena := _new_arena(Vector2(80, 430))
	var mgr: DummyCurvedManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var origin := Vector2(80, 200)
	var laser: Th15CurvedLaser = mgr.spawn_th15_custom_laser(
		origin, 0.0,
		PackedVector2Array([Vector2.ZERO, Vector2(400.0, 0.0)]),
		400.0, 12.0, 0.05, 2.0, 240.0, 2.0,
		BaseBullet.Type.NORMAL, Color(1.0, 0.16, 0.38, 1.0), 14.0, false
	)
	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "自定义路径推进激光进入 ACTIVE")
	await _wait_active_ticks(laser, 40)
	_expect(laser.current_length > 150.0 and laser._collision_chunks.size() >= 4,
		"自定义路径 40 tick 后已有 %d 个固定判定 chunk（head=%.1f）" % [
			laser._collision_chunks.size(), laser.current_length
		])
	# s=60 不在末端 48px 的 tip 里，只能靠已提交的固定 chunk 命中。
	soul.position = origin + laser.curve_point_at(60.0)
	var hit := await _wait_hp_at_most(status, 97, 10)
	_expect(hit, "站在自定义路径已提交的旧 chunk（s=60）上正常扣血")
	await _free_arena(arena)


# ── 测试工具 ──

func _new_arena(soul_position: Vector2) -> Dictionary:
	var root := Node2D.new()
	root.name = "CurvedLaserTestArena"
	add_child(root)
	var mgr := DummyCurvedManager.new()
	root.add_child(mgr)
	var status := PlayerStatus.new()
	status.max_hp = 99
	status.hp = 99
	var soul := SOUL_SCENE.instantiate() as Soul
	soul.player_status = status
	soul.position = soul_position
	soul.invincible_time = 1.0
	root.add_child(soul)
	return {"root": root, "mgr": mgr, "soul": soul, "status": status}


func _free_arena(arena: Dictionary) -> void:
	(arena["root"] as Node).queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _wait_ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _wait_active_ticks(laser: Th15Laser, count: int) -> void:
	var target := laser._state_tick + count
	for i in 1200:
		if laser._state_tick >= target:
			return
		await get_tree().physics_frame


func _wait_phase(laser: Th15Laser, target: int, max_ticks: int = 240) -> bool:
	for i in max_ticks:
		if laser.phase == target:
			return true
		await get_tree().physics_frame
	return laser.phase == target


func _wait_hp_at_most(status: PlayerStatus, target: int, max_ticks: int = 30) -> bool:
	for i in max_ticks:
		if status.hp <= target:
			return true
		await get_tree().physics_frame
	return status.hp <= target


func _first_diff(a: Array, b: Array) -> int:
	var n := mini(a.size(), b.size())
	for i in n:
		if a[i] != b[i]:
			return i
	return -1 if a.size() == b.size() else n


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("  [通过] ", message)
		return
	failures += 1
	push_error(message)
	print("  [失败] ", message)
