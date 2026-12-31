extends Node

## TH15 激光组件的无头自测：
##   godot --headless --path . res://tools/Th15LaserTest.tscn
##
## 验的是“会伤人的是什么”而不是只验节点能创建：
##   * WARNING 无碰撞 → ACTIVE 有矩形判定 → FADING 无判定 → DONE 自动出队；
##   * 外圈辉光比白芯宽，但只有白芯（beam_width）算判定；
##   * extend_speed 推进时，碰撞矩形逐 tick 跟着光束头变长；
##   * 复用 BaseBullet.Type（用 ORANGE 验一下真的接进了 HitBox）；
##   * 同样的生成顺序跑两遍，逐 tick 的相位/长度/碰撞/HP 轨迹一致。

const LASER_SCENE := preload("res://scene/battle/bullets/th15_laser/th15_laser.tscn")
const SOUL_SCENE := preload("res://scene/battle/soul/soul.tscn")

var failures: int = 0


class DummyLaserManager extends BaseEnemyTurnManager:
	func get_visible_rect() -> Rect2:
		return Rect2(0, 0, 640, 480)


func _ready() -> void:
	await _test_lifecycle()
	await _test_hit_rules()
	await _test_glow_is_not_hitbox()
	await _test_extend_speed()
	await _test_bullet_type_is_passed_through()
	await _test_deterministic_trace()
	await _test_tail_retraction()

	print("=== %s ===" % ("全部通过" if failures == 0 else "有 %d 处问题" % failures))
	get_tree().quit(1 if failures > 0 else 0)


# ── 1. 生命周期 ──

func _test_lifecycle() -> void:
	print("--- 1. 生命周期 / 几何 / bullets 队列")
	var arena := _new_arena(Vector2(100, 400))
	var mgr: DummyLaserManager = arena["mgr"]
	var laser: Th15Laser = mgr.spawn_th15_laser(
		Vector2(20, 100), 0.0, 300.0, 16.0, 0.2, 0.3, 0.0, 2.0
	)
	var shape := laser.get_node("CollisionShape2D") as CollisionShape2D
	var rect := shape.shape as RectangleShape2D
	var beam := laser.get_node("Beam") as ColorRect

	_expect(mgr.bullets.has(laser), "spawn_th15_laser 会把激光放进 manager.bullets")
	_expect(laser.collision_layer == 4 and laser.collision_mask == 2, "碰撞层与其它子弹一致（layer 4 / mask 2）")
	_expect(laser.hit_destory == false and laser.autofree == false, "激光不是碰一下就碎的子弹，也不靠 Sprite2D 自动回收")
	_expect(laser.get("direction") == null, "没有 direction 属性 → SoulShield 不会把它弹回去")
	_expect(laser.phase == Th15Laser.Phase.WARNING and shape.disabled and not beam.visible,
		"WARNING：碰撞关闭、光束尚未显示")
	_expect(is_equal_approx(beam.size.y, 16.0 + 18.0 * 2.0), "可视高度 = 白芯宽 + 两侧辉光")
	_expect(is_equal_approx(beam.size.x, 300.0 + 16.0 + 18.0 * 2.0) and is_equal_approx(beam.position.y, -26.0),
		"光束节点多留一截画布给圆头，并按中心线摆放")

	await _wait_ticks(6)
	_expect(laser.phase == Th15Laser.Phase.WARNING and shape.disabled and laser.current_length == 0.0,
		"预警进行到一半：仍然没有判定")

	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 60)
	_expect(active_ok, "warn_time 到点后进入 ACTIVE")
	_expect(laser.is_dangerous() and not shape.disabled, "ACTIVE：碰撞启用")
	_expect(is_equal_approx(laser.current_length, 300.0), "extend_speed=0：进入 ACTIVE 的瞬间铺满整条")
	_expect(rect.size.is_equal_approx(Vector2(300.0, 16.0)) and shape.position.is_equal_approx(Vector2(150.0, 0.0)),
		"矩形判定 = 长 300 × 宽 16，原点在光束中点")
	_expect(beam.visible, "ACTIVE：光束节点显示")

	var fading_ok := await _wait_phase(laser, Th15Laser.Phase.FADING, 80)
	_expect(fading_ok, "fire_time 到点后进入 FADING")
	_expect(not laser.is_dangerous() and shape.disabled and beam.visible,
		"FADING：判定立刻关闭，但残留光束还会显示一小会儿")

	var finished := false
	for i in 40:
		if not is_instance_valid(laser) or laser.phase == Th15Laser.Phase.DONE:
			finished = true
			break
		await get_tree().physics_frame
	_expect(finished, "淡出结束后进入 DONE 并释放节点")
	await get_tree().process_frame
	_expect(mgr.bullets.is_empty(), "DONE 后自动从 manager.bullets 移除")
	await _free_arena(arena)


# ── 2. 预警安全 / ACTIVE 命中一次 / 淡出安全 ──

func _test_hit_rules() -> void:
	print("--- 2. 预警不伤、ACTIVE 命中一次、无敌帧沿用 Soul、淡出不伤")
	var arena := _new_arena(Vector2(150, 200))
	var mgr: DummyLaserManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var laser: Th15Laser = mgr.spawn_th15_laser(
		Vector2(20, 200), 0.0, 280.0, 16.0, 0.25, 0.4, 0.0, 2.0
	)

	await _wait_ticks(8)
	_expect(laser.phase == Th15Laser.Phase.WARNING and status.hp == 99,
		"预警线与自机重叠也不扣血")

	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 80)
	_expect(active_ok, "激光进入 ACTIVE")
	var hit := await _wait_hp_at_most(status, 97, 20)
	_expect(hit and status.hp == 97, "ACTIVE 与自机重叠后扣一次 2 血")
	await _wait_ticks(8)
	_expect(status.hp == 97 and soul.invincible, "无敌时间内持续照射不会连扣，沿用 Soul 的 1 秒无敌")

	var fading_ok := await _wait_phase(laser, Th15Laser.Phase.FADING, 80)
	_expect(fading_ok and not laser.is_dangerous(), "激光进入 FADING 后判定已关闭")
	await _wait_ticks(12)
	_expect(status.hp == 97, "淡出阶段不再扣血")
	await _free_arena(arena)


# ── 3. 辉光只是外观 ──

func _test_glow_is_not_hitbox() -> void:
	print("--- 3. 外圈辉光宽于白芯，但不算判定")
	var arena := _new_arena(Vector2(150, 215))
	var mgr: DummyLaserManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var laser: Th15Laser = mgr.spawn_th15_laser(
		Vector2(20, 200), 0.0, 280.0, 10.0, 0.05, 0.3, 0.0, 2.0,
		Vector2.ZERO, 0.0,
		BaseBullet.Type.NORMAL, Color(1.0, 0.16, 0.38, 1.0), 30.0
	)
	var beam := laser.get_node("Beam") as ColorRect
	_expect(is_equal_approx(beam.size.y, 70.0), "外观高度是 10 + 2×30 = 70（远宽于 10px 判定）")

	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "激光进入 ACTIVE")
	await _wait_ticks(6)
	_expect(status.hp == 99, "自机中心离光束中轴 15px：只吃到辉光，不扣血")

	# ACTIVE 的碰撞还在：把人挪进白芯（半径 5 + 自机半径 4，3px 足够重叠）。
	soul.position = Vector2(150, 203)
	var hit := await _wait_hp_at_most(status, 97, 15)
	_expect(hit, "挪进白芯后正常扣血")
	await _free_arena(arena)


# ── 4. extend_speed：光束头推进 + 矩形同步变长 ──

func _test_extend_speed() -> void:
	print("--- 4. extend_speed：只伤到光束头已经扫过的部分")
	var arena := _new_arena(Vector2(260, 300))
	var mgr: DummyLaserManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var laser: Th15Laser = mgr.spawn_th15_laser(
		Vector2(20, 300), 0.0, 400.0, 14.0, 0.08, 1.2, 240.0, 2.0
	)
	var shape := laser.get_node("CollisionShape2D") as CollisionShape2D
	var rect := shape.shape as RectangleShape2D

	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "激光进入 ACTIVE")
	_expect(laser.current_length == 0.0 and shape.disabled, "刚进入 ACTIVE 时光头在原点，尚未形成判定")

	await _wait_ticks(12)
	var len1 := laser.current_length
	_expect(len1 > 20.0 and len1 < 400.0, "240px/s 推进 12 tick 后只长出一小段（实际 %.1f）" % len1)
	_expect(is_equal_approx(rect.size.x, len1) and is_equal_approx(shape.position.x, len1 * 0.5),
		"碰撞矩形长度 / 中点每个 tick 都跟着光束头走")
	_expect(status.hp == 99, "自机在光束头前方（x=260），还没被扫到")

	await _wait_ticks(9)
	var len2 := laser.current_length
	_expect(len2 > len1, "继续推进：长度继续增长")
	_expect(status.hp == 99, "此时光束只到 x≈%.0f，仍未扫到 x=260" % (20.0 + len2))

	# 挪到已经亮起来的区段里，立刻应开始结算。
	soul.position = Vector2(60, 300)
	var hit := await _wait_hp_at_most(status, 97, 15)
	_expect(hit, "挪进已经点亮的光束段后正常扣血（证明不是整条 400px 从一开始就有判定）")
	await _free_arena(arena)


# ── 5. BaseBullet.Type 真的传进去了 ──

func _test_bullet_type_is_passed_through() -> void:
	print("--- 5. 复用 BaseBullet.Type（ORANGE 站着不动会受伤）")
	var arena := _new_arena(Vector2(150, 380))
	var mgr: DummyLaserManager = arena["mgr"]
	var status: PlayerStatus = arena["status"]
	var laser: Th15Laser = mgr.spawn_th15_laser(
		Vector2(20, 380), 0.0, 280.0, 16.0, 0.05, 0.3, 0.0, 2.0,
		Vector2.ZERO, 0.0,
		BaseBullet.Type.ORANGE
	)
	_expect(laser.type == BaseBullet.Type.ORANGE, "spawn_th15_laser 的 type 参数写进了 Th15Laser.type")
	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "橙色激光进入 ACTIVE")
	var hit := await _wait_hp_at_most(status, 97, 20)
	_expect(hit, "站着不动被 ORANGE 激光命中，说明走了 HitBox 原有规则")
	await _free_arena(arena)


# ── 6. 逐 tick 可复现 ──

func _test_deterministic_trace() -> void:
	print("--- 6. 同配置两次运行，逐 tick 轨迹一致")
	var a := await _simulate_trace()
	var b := await _simulate_trace()
	var diff := _first_diff(a, b)
	_expect(a.size() == 60 and diff < 0, "两次 60 tick 的 HP / 激光相位 / 长度 / 碰撞开关 / 队列数量完全一致")
	if diff >= 0:
		print("      A: ", a[diff])
		print("      B: ", b[diff])


func _simulate_trace() -> Array[String]:
	var arena := _new_arena(Vector2(160, 240))
	var mgr: DummyLaserManager = arena["mgr"]
	var status: PlayerStatus = arena["status"]
	# 第一发：固定光束，会打到自机；第二发：另一排，不会打到；
	# 第三发：从屏幕下方往上推进的光束头，测试 extend_speed 的 tick 轨迹。
	mgr.spawn_th15_laser(Vector2(20, 240), 0.0, 260.0, 16.0, 0.12, 0.45, 0.0, 2.0)
	mgr.spawn_th15_laser(Vector2(20, 300), 0.0, 260.0, 12.0, 0.08, 0.45, 0.0, 2.0)
	mgr.spawn_th15_laser(Vector2(100, 492), -PI * 0.5, 300.0, 14.0, 0.12, 0.45, 200.0, 2.0)

	var trace: Array[String] = []
	for i in 60:
		await get_tree().physics_frame
		var parts := PackedStringArray()
		parts.append("hp=%d" % status.hp)
		parts.append("nb=%d" % mgr.bullets.size())
		for b in mgr.bullets:
			if b is Th15Laser:
				var laser := b as Th15Laser
				var shape := laser.get_node("CollisionShape2D") as CollisionShape2D
				parts.append("%d:%.5f:%.5f:%s" % [
					laser.phase, laser.current_length, laser.position.x, shape.disabled
				])
		trace.append("|".join(parts))
	await _free_arena(arena)
	return trace


# ── 7. 拖尾随时间变短 ──

func _test_tail_retraction() -> void:
	print("--- 7. 拖尾：尾端收缩 + 透明渐变，判定只覆盖不透明段 [tail+fade, head]")
	var arena := _new_arena(Vector2(100, 420))
	var mgr: DummyLaserManager = arena["mgr"]
	var soul: Soul = arena["soul"]
	var status: PlayerStatus = arena["status"]
	var laser: Th15Laser = mgr.spawn_th15_laser(
		Vector2(20, 200), 0.0, 300.0, 16.0, 0.05, 3.0, 0.0, 2.0,
		Vector2.ZERO, 0.0,
		BaseBullet.Type.NORMAL, Color(1.0, 0.16, 0.38, 1.0), 18.0,
		300.0, 0.2, 60.0
	)
	var shape := laser.get_node("CollisionShape2D") as CollisionShape2D
	var rect := shape.shape as RectangleShape2D

	var active_ok := await _wait_phase(laser, Th15Laser.Phase.ACTIVE, 40)
	_expect(active_ok, "带拖尾的直线激光进入 ACTIVE")
	_expect(laser.tail_length == 0.0 and is_equal_approx(rect.size.x, 240.0)
		and is_equal_approx(shape.position.x, 180.0),
		"ACTIVE 刚开始：可见 300px，但尾端 60px 透明渐变不算碰撞（矩形 60..300）")
	_expect(is_equal_approx(float(laser._beam_material.get_shader_parameter("tail_fade")), 60.0),
		"shader 的 tail_fade=60，透明渐变和判定起点对齐")
	await _wait_ticks(10)
	_expect(laser.tail_length == 0.0 and is_equal_approx(rect.size.x, 240.0),
		"tail_delay=0.2s 内：尾巴还不动（10 tick ≈ 0.167s）")

	await _wait_ticks(28)
	var tail_now := laser.tail_length
	_expect(tail_now > 70.0 and tail_now < 190.0,
		"约 38 tick 后尾端已前进 %.1fpx（300px/s 收尾）" % tail_now)
	_expect(is_equal_approx(laser.current_length, 300.0), "光头没动（extend_speed=0）")
	var hit_start := tail_now + 60.0
	var hit_span := 300.0 - hit_start
	_expect(is_equal_approx(laser.get_collision_start(), hit_start),
		"透明渐变结束处（tail+60=%.1f）才是判定起点" % hit_start)
	_expect(is_equal_approx(rect.size.x, hit_span) and is_equal_approx(shape.position.x, (hit_start + 300.0) * 0.5),
		"碰撞矩形长度是 head-tail-fade=%.1f，不再覆盖透明渐变 %.1fpx" % [hit_span, 60.0])
	_expect(is_equal_approx(float(laser._beam_material.get_shader_parameter("tail_fade")), 60.0),
		"有效段还比渐变长，shader 的 tail_fade 保持 60")

	# 站到已经收掉的旧光束区（s=tail×0.3）：不再伤血。
	soul.position = Vector2(20.0 + tail_now * 0.3, 200.0)
	await _wait_ticks(3)
	_expect(status.hp == 99, "尾端收过的地方已经安全（旧光束区不再有判定）")
	# 站到透明渐变区里（当前 tail < s < tail+60；尾巴还在动，选 margin 让它留在渐变内）。
	soul.position = Vector2(20.0 + laser.tail_length + 30.0, 200.0)
	await _wait_ticks(3)
	_expect(status.hp == 99, "透明渐变区（tail 与碰撞起点之间）也不伤血")
	# 再站到仍在的有效段（靠近光头 x=300）：正常命中。
	soul.position = Vector2(20.0 + 280.0, 200.0)
	var hit := await _wait_hp_at_most(status, 97, 15)
	_expect(hit, "仍然有效的后半段照常命中")

	# fire_time=3s，但尾巴 1.2s 就追上光头，所以应该提前收完，而不是等 3 秒。
	var finished := false
	for i in 80:
		if not is_instance_valid(laser) or laser.phase == Th15Laser.Phase.DONE:
			finished = true
			break
		await get_tree().physics_frame
	_expect(finished, "尾端追上光头后激光提前结束（不必等到 fire_time=3s）")
	await get_tree().process_frame
	_expect(mgr.bullets.is_empty(), "提前结束后自动从 manager.bullets 出队")
	await _free_arena(arena)


# ── 测试工具 ──

func _new_arena(soul_position: Vector2) -> Dictionary:
	var root := Node2D.new()
	root.name = "LaserTestArena"
	add_child(root)
	var mgr := DummyLaserManager.new()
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
