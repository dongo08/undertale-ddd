extends Node

## Th15HeadLaser（光头按线速度 / 角速度移动）的无头自测：
##   godot --headless --path . res://tools/Th15HeadLaserTest.tscn
##
## 验的是“动的是光头，不是整条激光”：
##   * 发射点 position / rotation 全程固定，不随运行平移或旋转；
##   * WARNING 按线速度 / 角速度预测整条圆弧轨迹，但没有判定；
##   * ACTIVE 后 current_length = 已走过的弧长（按 60 tick/s 推进），光头坐标命中圆弧公式；
##   * 还没扫到的轨迹、旧直线路径都安全；站到已扫过的当前轨迹上正常扣血；
##   * 角速度为 0 时退化成直线；运行中改角速度不会改写已扫过的轨迹，只影响后续；
##   * 两次运行 60 tick 的相位 / 长度 / 光头坐标 / 多边形 / HP 轨迹逐 tick 一致。

const HEAD_LASER_SCENE := preload("res://scene/battle/bullets/th15_laser/th15_head_laser.tscn")
const SOUL_SCENE := preload("res://scene/battle/soul/soul.tscn")

var failures: int = 0


class DummyHeadManager extends BaseEnemyTurnManager:
	func get_visible_rect() -> Rect2:
		return Rect2(0, 0, 640, 480)


func _ready() -> void:
	await _test_warning_preview_and_fixed_origin()
	await _test_unreached_curve_and_hit()
	await _test_straight_head()
	await _test_world_velocity_vector()
	await _test_runtime_turn_change()
	await _test_angular_velocity_anytime()
	await _test_chunked_collision()
	await _test_deterministic_trace()

	print("=== %s ===" % ("全部通过" if failures == 0 else "有 %d 处问题" % failures))
	get_tree().quit(1 if failures > 0 else 0)


# ── 1. 预警预览 + 发射点固定 + 激活后光头按圆弧前进 ──

func _test_warning_preview_and_fixed_origin() -> void:
	print("--- 1. 固定发射点：预警预览圆弧，ACTIVE 后光头按线速度 / 角速度前进")
	var arena := _new_arena(Vector2(100, 430))
	var mgr: DummyHeadManager = arena["mgr"]
	var origin := Vector2(120, 190)
	var speed := 180.0
	var turn_speed := PI / 3.0
	var laser: Th15HeadLaser = mgr.spawn_th15_laser(
		origin, 0.0, 260.0, 12.0, 0.25, 1.2, 0.0, 2.0,
		Vector2(speed, 0.0), turn_speed,
		BaseBullet.Type.NORMAL, Color(1.0, 0.16, 0.38, 1.0), 14.0
	)
	var mesh := laser.get_node("CurveMesh") as MeshInstance2D
	var polygon := laser.get_node("CollisionPolygon2D") as CollisionPolygon2D

	_expect(laser is Th15Laser and laser is Th15CurvedLaser,
		"Th15HeadLaser 走的是 Th15 激光同一套状态机 / 曲线网格 / 多边形判定")
	_expect(mgr.bullets.has(laser), "spawn_th15_laser 会把头部激光放进 manager.bullets")
	_expect(laser.linear_velocity.is_equal_approx(Vector2(speed, 0.0))
		and is_equal_approx(laser.angular_velocity, turn_speed),
		"spawn_th15_laser 的线速度 / 角速度写进了 Th15HeadLaser 实例")
	_expect(laser.phase == Th15Laser.Phase.WARNING and polygon.disabled and not mesh.visible,
		"WARNING：没有碰撞、不显示光束网格")
	_expect(laser.position.is_equal_approx(origin) and is_zero_approx(laser.rotation),
		"发射点保持 origin / rotation=0，没有整条激光平移或旋转")

	# 匀速圆弧公式：半径 R=v/ω，转角 θ=ω·s/v，P(s)=(R·sinθ, R·(1-cosθ))。
	var preview_tip := laser.curve_point_at(laser.beam_length)
	var expected_preview := _arc_point(laser.beam_length, speed, turn_speed)
	_expect(preview_tip.distance_to(expected_preview) < 0.05,
		"预警预览路径末端 = 线速度 %.1f / 角速度 %.3f 对应的圆弧点（误差 %.4f）" % [
			speed, turn_speed, preview_tip.distance_to(expected_preview)
		])
	var tangent := laser.curve_tangent_at(laser.beam_length)
	var expected_tangent := Vector2.RIGHT.rotated(turn_speed * laser.beam_length / speed)
	_expect(tangent.dot(expected_tangent) > 0.9999, "圆弧末端的切向 = ω·s/v 对应的朝向")

	await _wait_active_ticks(laser, 8)
	_expect(laser.phase == Th15Laser.Phase.WARNING and polygon.disabled and laser.current_length == 0.0
		and laser.position.is_equal_approx(origin) and is_zero_approx(laser.rotation),
		"预警 8 tick：仍然安全，节点位置 / 旋转保持不变")

	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 60)
	_expect(active_ok, "warn_time 到点进入 ACTIVE")
	await _wait_active_ticks(laser, 12)
	var walked := speed * float(laser._state_tick) / 60.0
	var head_s := minf(laser.beam_length, walked)
	_expect(is_equal_approx(laser.current_length, head_s) and laser.current_length > 0.0,
		"ACTIVE 第 %d tick：current_length = 线速度 × 时间 = %.2fpx（按已走弧长推进）" % [
			laser._state_tick, laser.current_length
		])
	var expected_head := _arc_point(laser.current_length, speed, turn_speed)
	var actual_head := laser.curve_point_at(laser.current_length)
	_expect(actual_head.distance_to(expected_head) < 0.05,
		"当前光头位置命中圆弧公式（本地 %.3f,%.3f，实际 %.3f,%.3f）" % [
			expected_head.x, expected_head.y, actual_head.x, actual_head.y
		])
	_expect(laser.get_tip_global_position().is_equal_approx(laser.to_global(actual_head)),
		"get_tip_global_position 返回移动后的光头，而不是节点原点")
	_expect(laser.position.is_equal_approx(origin) and is_zero_approx(laser.rotation),
		"ACTIVE 中发射点仍固定在 (%.1f,%.1f)，节点没有整体移动 / 旋转" % [origin.x, origin.y])
	_expect(not polygon.disabled and laser.is_dangerous() and mesh.visible,
		"ACTIVE 已扫过的弧形段启用 CollisionPolygon2D 并显示网格")
	_expect(is_equal_approx(laser._get_head_speed(), speed),
		"头部推进速度来源是 linear_velocity 的长度（继承来的 extend_speed 不参与）")
	await _free_arena(arena)


# ── 2. 未扫到的弧线 / 旧直线安全，已扫到的当前弧线命中 ──

func _test_unreached_curve_and_hit() -> void:
	print("--- 2. 光头走过的地方才有判定；未扫到的弯道与旧直线路径安全")
	var arena := _new_arena(Vector2(100, 430))
	var mgr: DummyHeadManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var origin := Vector2(120, 190)
	var speed := 180.0
	var turn_speed := PI / 3.0
	var laser: Th15HeadLaser = mgr.spawn_th15_laser(
		origin, 0.0, 260.0, 12.0, 0.2, 1.5, 0.0, 2.0,
		Vector2(speed, 0.0), turn_speed
	)
	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 60)
	_expect(active_ok, "激光进入 ACTIVE")
	# 走到 s≈120 再看：此时后半段弯道还没被扫到，前段已经明显弯离直线。
	await _wait_active_ticks(laser, 40)
	_expect(laser.current_length > 100.0 and laser.current_length < 150.0,
		"约 40 tick 后光头沿弧线走了 %.1fpx" % laser.current_length)

	var unreached_s := 200.0
	var unreached_point := laser.position + _arc_point(unreached_s, speed, turn_speed)
	soul.position = unreached_point
	await _wait_active_ticks(laser, 6)
	_expect(laser.current_length < unreached_s - 20.0 and status.hp == 99,
		"s=200 的弯道还在光头前方（head≈%.1f），提前站在上面也安全" % laser.current_length)

	# 旧直线路径上的点 (100,0)：此时光头已经走过 s≈108，实际弧线在这里下偏约 30px。
	var old_straight_point := laser.to_global(Vector2(100.0, 0.0))
	soul.position = old_straight_point
	await _wait_active_ticks(laser, 4)
	_expect(status.hp == 99, "旧直线路径（实际弧线已弯走）不伤人")

	# 站到当前已经扫过、且仍然有效的弧段上：正常命中。
	soul.position = laser.to_global(laser.curve_point_at(laser.current_length - 12.0))
	var hit := await _wait_hp_at_most(status, 97, 10)
	_expect(hit, "站到 HEAD 已经扫过的当前弧线上正常扣血")
	_expect(laser.position.is_equal_approx(origin) and is_zero_approx(laser.rotation),
		"整个命中过程发射点始终固定在原点")
	await _free_arena(arena)


# ── 3. 角速度为 0：光头直行 ──

func _test_straight_head() -> void:
	print("--- 3. angular_velocity=0：光头沿初始朝向直行")
	var arena := _new_arena(Vector2(100, 430))
	var mgr: DummyHeadManager = arena["mgr"]
	var origin := Vector2(80, 110)
	var speed := 240.0
	var laser: Th15HeadLaser = mgr.spawn_th15_laser(
		origin, 0.0, 220.0, 12.0, 0.05, 1.2, 0.0, 2.0,
		Vector2(speed, 0.0), 0.0
	)
	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "直行头部激光进入 ACTIVE")
	await _wait_active_ticks(laser, 10)
	var expected_len := speed * float(laser._state_tick) / 60.0
	var head := laser.curve_point_at(laser.current_length)
	_expect(is_equal_approx(laser.current_length, expected_len) and absf(head.x - expected_len) < 0.02
		and absf(head.y) < 0.02,
		"10 tick 后光头沿 +X 直行 %.1fpx（线速度 %.1f px/s）" % [laser.current_length, speed])
	_expect(laser.curve_tangent_at(laser.current_length).dot(Vector2.RIGHT) > 0.9999,
		"直行时切向一直是 +X")
	await _free_arena(arena)


# ── 4. linear_velocity 是世界坐标向量：朝向由它决定，不要求与 angle 相同 ──

func _test_world_velocity_vector() -> void:
	print("--- 4. linear_velocity=(0,100) 向下：节点 rotation=PI/2 时本地轨迹沿 +X")
	var arena := _new_arena(Vector2(100, 430))
	var mgr: DummyHeadManager = arena["mgr"]
	var origin := Vector2(320, 150)
	var laser: Th15HeadLaser = mgr.spawn_th15_laser(
		origin, PI * 0.5, 200.0, 12.0, 0.05, 1.0, 0.0, 2.0,
		Vector2(0.0, 100.0), 0.0
	)
	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "线速度向下的头部激光进入 ACTIVE")
	await _wait_active_ticks(laser, 12)
	var expected_s := 100.0 * float(laser._state_tick) / 60.0
	var local_head := laser.curve_point_at(laser.current_length)
	var global_head := laser.get_tip_global_position()
	_expect(is_equal_approx(laser.current_length, expected_s)
		and local_head.distance_to(Vector2(expected_s, 0.0)) < 0.03,
		"世界速度 (0,100) 换到 rotation=PI/2 的节点本地后沿 +X：本地光头 %.2f,%.2f" % [
			local_head.x, local_head.y
		])
	_expect(global_head.distance_to(origin + Vector2(0.0, expected_s)) < 0.05,
		"世界坐标光头 = 发射点 + (0,100)px/s × 时间（实际 %.2f,%.2f）" % [
			global_head.x, global_head.y
		])
	_expect(laser.position.is_equal_approx(origin) and is_equal_approx(laser.rotation, PI * 0.5),
		"发射点与节点 rotation=PI/2 都没有随头部移动而改变")
	await _free_arena(arena)


# ── 5. 运行中改角速度：已扫过的轨迹保持不变，后续按新角速度走 ──

func _test_runtime_turn_change() -> void:
	print("--- 5. 运行中把 angular_velocity 改成 0：已扫过的弧线不变，后续直行")
	var arena := _new_arena(Vector2(100, 430))
	var mgr: DummyHeadManager = arena["mgr"]
	var origin := Vector2(100, 200)
	var speed := 240.0
	var laser: Th15HeadLaser = mgr.spawn_th15_laser(
		origin, 0.0, 400.0, 12.0, 0.05, 1.5, 0.0, 2.0,
		Vector2(speed, 0.0), PI * 0.5
	)
	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "激光进入 ACTIVE")
	await _wait_active_ticks(laser, 20)
	var change_s := laser.current_length
	var old_segment_point := laser.curve_point_at(40.0)
	var head_at_change := laser.curve_point_at(change_s)
	var heading_at_change := Vector2.RIGHT.rotated(PI * 0.5 * change_s / speed)

	laser.angular_velocity = 0.0
	await _wait_active_ticks(laser, 20)
	var after_s := laser.current_length
	var travelled_after := after_s - change_s
	_expect(travelled_after > 50.0 and is_equal_approx(after_s, speed * float(laser._state_tick) / 60.0),
		"改角速度后光头仍按线速度继续前进 %.1fpx" % travelled_after)
	_expect(laser.curve_point_at(40.0).distance_to(old_segment_point) < 0.02,
		"已经扫过的 s=40 弧线点没有被改写")
	_expect(laser.curve_tangent_at(after_s).dot(heading_at_change) > 0.999,
		"改成 0 后后续轨迹沿改速度时的朝向前进")
	_expect(laser.curve_point_at(after_s).distance_to(head_at_change + heading_at_change * travelled_after) < 0.05,
		"后续轨迹 = 改速度时的光头位置 + 新朝向 × 继续走的距离")
	await _free_arena(arena)


# ── 6. 任意时刻改角速度：预警预览即时更新，激活后多次改也是分段圆弧 ──

func _test_angular_velocity_anytime() -> void:
	print("--- 6. angular_velocity 随时可改：预警即时改预览，激活中连续变向也只改后续轨迹")
	var arena := _new_arena(Vector2(100, 430))
	var mgr: DummyHeadManager = arena["mgr"]
	var origin := Vector2(100, 200)
	var speed := 240.0
	var laser: Th15HeadLaser = mgr.spawn_th15_laser(
		origin, 0.0, 500.0, 12.0, 0.2, 2.0, 0.0, 2.0,
		Vector2(speed, 0.0), 0.0
	)
	_expect(laser.phase == Th15Laser.Phase.WARNING and laser.curve_point_at(80.0).distance_to(Vector2(80.0, 0.0)) < 0.03,
		"初始 angular_velocity=0：预警预览是直线")

	laser.angular_velocity = PI * 0.5
	_expect(laser.curve_point_at(80.0).distance_to(_arc_point(80.0, speed, PI * 0.5)) < 0.05,
		"WARNING 中把角速度改成 PI/2：预览曲线立刻变成对应圆弧")
	laser.angular_velocity = -PI * 0.5
	_expect(laser.curve_point_at(80.0).distance_to(_arc_point(80.0, speed, -PI * 0.5)) < 0.05,
		"WARNING 中再改成 -PI/2：预览立刻向反方向弯")
	laser.angular_velocity = PI / 3.0
	_expect(laser.curve_point_at(80.0).distance_to(_arc_point(80.0, speed, PI / 3.0)) < 0.05
		and laser.position.is_equal_approx(origin) and is_zero_approx(laser.rotation),
		"WARNING 中第三次改成 PI/3：预览更新，发射点 / 节点 rotation 不变")

	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 60)
	_expect(active_ok, "连续改过角速度的激光正常进入 ACTIVE")
	await _wait_active_ticks(laser, 10)
	var s1 := laser.current_length
	var old_point := laser.curve_point_at(20.0)
	var head1 := laser.curve_point_at(s1)
	var heading1 := Vector2.RIGHT.rotated((PI / 3.0) * s1 / speed)

	laser.angular_velocity = -2.0
	await _wait_active_ticks(laser, 5)
	var s2 := laser.current_length
	var ds2 := s2 - s1
	var expected2 := _advance_arc(head1, heading1.angle(), ds2, speed, -2.0)
	_expect(laser.curve_point_at(s2).distance_to(expected2) < 0.08,
		"ACTIVE 中改成 -2.0rad/s 再走 5 tick：新光头落在分段圆弧上（s=%.1f→%.1f）" % [s1, s2])
	_expect(laser.curve_point_at(20.0).distance_to(old_point) < 0.02,
		"ACTIVE 中改角速度没有改写已经扫过的 s=20 轨迹")
	var head2 := laser.curve_point_at(s2)
	var heading2 := Vector2.RIGHT.rotated((PI / 3.0) * s1 / speed - 2.0 * ds2 / speed)

	laser.angular_velocity = 0.0
	await _wait_active_ticks(laser, 5)
	var s3 := laser.current_length
	var ds3 := s3 - s2
	_expect(laser.curve_point_at(s3).distance_to(head2 + heading2 * ds3) < 0.08,
		"ACTIVE 中改成 0 再走 5 tick：从改速度时的位置 / 朝向继续直行")
	_expect(laser.curve_point_at(20.0).distance_to(old_point) < 0.02
		and laser.position.is_equal_approx(origin) and is_zero_approx(laser.rotation),
		"多次改角速度后旧轨迹、发射点、节点 rotation 都保持不变")
	await _free_arena(arena)


# ── 7. 分段判定的正确性：已提交的旧段 / 尾巴收掉后的旧段 ──

func _test_chunked_collision() -> void:
	print("--- 7. 分段判定：旧段（已提交 chunk）能命中，尾巴收过 / 透明渐变区安全")
	var arena := _new_arena(Vector2(80, 430))
	var mgr: DummyHeadManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var origin := Vector2(80, 200)
	var speed := 240.0
	var laser: Th15HeadLaser = mgr.spawn_th15_laser(
		origin, 0.0, 300.0, 12.0, 0.05, 1.5, 0.0, 2.0,
		Vector2(speed, 0.0), 0.0
	)
	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "分段判定测试：激光进入 ACTIVE")
	await _wait_active_ticks(laser, 40)
	_expect(laser.current_length > 150.0 and laser._collision_chunks.size() >= 4,
		"40 tick 后已有 %d 个固定 chunk，光头在 %.1fpx" % [
			laser._collision_chunks.size(), laser.current_length
		])
	# s=60 落在很早就提交、之后不再重建的固定 chunk 里。
	soul.position = laser.to_global(Vector2(60.0, 0.0))
	var old_chunk_hit := await _wait_hp_at_most(status, 97, 10)
	_expect(old_chunk_hit, "站在已提交的旧 chunk（s=60）上正常扣血")
	await _free_arena(arena)

	# 尾巴收过旧段 + 透明渐变不算判定；这里会触发 chunk 回收 / 裁剪。
	var tail_arena := _new_arena(Vector2(80, 430))
	var tail_mgr: DummyHeadManager = tail_arena["mgr"]
	var tail_soul: Soul = tail_arena["soul"]
	var tail_status: PlayerStatus = tail_arena["status"]
	var tail_laser: Th15HeadLaser = tail_mgr.spawn_th15_laser(
		origin, 0.0, 400.0, 12.0, 0.05, 3.0, 0.0, 2.0,
		Vector2(speed, 0.0), 0.0, BaseBullet.Type.NORMAL,
		Color(1.0, 0.16, 0.38, 1.0), 14.0, 180.0, 0.2, 24.0
	)
	var tail_active := await _wait_phase(tail_laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(tail_active, "带尾巴的头部激光进入 ACTIVE")
	await _wait_active_ticks(tail_laser, 60)
	var hit_start := tail_laser.get_collision_start()
	_expect(hit_start > 60.0 and tail_laser.current_length > hit_start + 20.0,
		"60 tick 后有效判定段是 [%.1f, %.1f]，s=60 已经被尾巴收掉" % [
			hit_start, tail_laser.current_length
		])
	tail_soul.position = tail_laser.to_global(Vector2(60.0, 0.0))
	await _wait_active_ticks(tail_laser, 4)
	_expect(tail_status.hp == 99, "被尾巴收掉 / 透明渐变覆盖的旧 chunk 位置不再伤人")
	tail_soul.position = tail_laser.to_global(Vector2(tail_laser.current_length - 16.0, 0.0))
	var tail_hit := await _wait_hp_at_most(tail_status, 97, 10)
	_expect(tail_hit, "尾巴收过之后，当前有效段（含末端 tip）仍正常命中")
	await _free_arena(tail_arena)


# ── 8. 逐 tick 可复现 ──

func _test_deterministic_trace() -> void:
	print("--- 8. 同配置两次运行，60 tick 的相位 / 光头 / 多边形 / HP 轨迹一致")
	var a := await _simulate_trace()
	var b := await _simulate_trace()
	var diff := _first_diff(a, b)
	_expect(a.size() == 60 and diff < 0, "两次运行的头部激光状态逐 tick 完全一致")
	if diff >= 0:
		print("      A: ", a[diff])
		print("      B: ", b[diff])


func _simulate_trace() -> Array[String]:
	var arena := _new_arena(Vector2(320, 430))
	var mgr: DummyHeadManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var speed := 210.0
	var turn_speed := 1.1
	var laser: Th15HeadLaser = mgr.spawn_th15_laser(
		Vector2(100, 120), 0.0, 280.0, 12.0, 0.08, 0.6, 0.0, 2.0,
		Vector2(speed, 0.0), turn_speed
	)
	soul.position = laser.position + _arc_point(100.0, speed, turn_speed)

	var trace: Array[String] = []
	for i in 60:
		await get_tree().physics_frame
		var parts := PackedStringArray()
		parts.append("hp=%d" % status.hp)
		parts.append("nb=%d" % mgr.bullets.size())
		for b in mgr.bullets:
			if b is Th15HeadLaser:
				var head := b as Th15HeadLaser
				var polygon := head.get_node("CollisionPolygon2D") as CollisionPolygon2D
				var tip := head.get_tip_global_position()
				parts.append("%d:%.5f:%.4f:%.4f:%.4f:%.4f:%d:%s" % [
					head.phase, head.current_length, head.position.x, head.position.y,
					tip.x, tip.y, polygon.polygon.size(), polygon.disabled
				])
		trace.append("|".join(parts))
	await _free_arena(arena)
	return trace


# ── 测试工具 ──

## 匀速圆弧中心线上的点（本地坐标；起点原点、初始朝 +X，正角速度在屏幕里顺时针）。
func _arc_point(s: float, linear_speed: float, angular_speed: float) -> Vector2:
	if absf(angular_speed) < 0.000001:
		return Vector2(s, 0.0)
	var turn := angular_speed * s / linear_speed
	var radius := linear_speed / angular_speed
	return Vector2(radius * sin(turn), radius * (1.0 - cos(turn)))


## 从 start 位置、heading 朝向出发，按线速度 / 角速度再走 ds 弧长后的位置。
func _advance_arc(start: Vector2, heading: float, ds: float, linear_speed: float, angular_speed: float) -> Vector2:
	if absf(angular_speed) < 0.000001:
		return start + Vector2.RIGHT.rotated(heading) * ds
	var turn := angular_speed * ds / linear_speed
	var radius := linear_speed / angular_speed
	var local_delta := Vector2(radius * sin(turn), radius * (1.0 - cos(turn)))
	return start + local_delta.rotated(heading)


func _new_arena(soul_position: Vector2) -> Dictionary:
	var root := Node2D.new()
	root.name = "HeadLaserTestArena"
	add_child(root)
	var mgr := DummyHeadManager.new()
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


func _wait_phase(laser: Th15Laser, target: int, max_ticks: int = 240) -> bool:
	for i in max_ticks:
		if laser.phase == target:
			return true
		await get_tree().physics_frame
	return laser.phase == target


## 等激光自身的状态机再走 count 个物理 tick（避免测试协程恢复时机造成 ±1 tick 偏差）。
func _wait_active_ticks(laser: Th15Laser, count: int) -> void:
	var target := laser._state_tick + count
	for i in 1200:
		if laser._state_tick >= target:
			return
		await get_tree().physics_frame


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
