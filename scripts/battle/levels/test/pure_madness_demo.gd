extends BaseEnemyTurnManager

## TH15 六面纯狐「纯粹的疯狂」风的曲线激光演示（改编，不是原符卡数值）：
##   1. 14 道波浪激光从场地中心向四周放射，光束头沿曲线向外推进；
##   2. 再放一圈相位相反的波浪激光（弯的方向/波长都变）；
##   3. 最后一圈直线光束从中心放射，收个尾。
##
## 三圈都避开正下方（base angle 偏半格），所以演示开场的心可以安全站在底部。
## 真实符卡还有“从屏幕下方收束到纯狐”的直线阶段，这里用直线环代替，重点展示曲线激光。
##
## 只给 tools/PureMadnessDemo.tscn 用，不接正式章节。全部用固定参数 / 整数物理帧，不含 RNG。

const ARENA := [Vector2(44, 44), Vector2(596, 44), Vector2(596, 436), Vector2(44, 436)]
const CENTER := Vector2(320, 198)
const START_POS := Vector2(320, 398)

const RAY_COUNT := 14
## 让相邻两道的中间正好对着正下方（99° 那边留出缺口）。间隔 = TAU/14，半格 = PI/14。
const RAY_BASE_ANGLE := -PI * 0.5 + PI / 14.0
const RAY_LENGTH := 390.0
const RAY_WIDTH := 9.0
const RAY_GLOW_WIDTH := 12.0

const WAVE_WARN := 1.30
const WAVE_FIRE := 2.75
const WAVE_FADE := 0.25
const WAVE_PAUSE := 0.40

const STRAIGHT_WARN := 1.05
const STRAIGHT_FIRE := 1.75
const STRAIGHT_FADE := 0.22
const STRAIGHT_PAUSE := 0.40
const STRAIGHT_SPEED := 225.0

const WAVE_GLOW_A := Color(1.0, 0.12, 0.46, 1.0)
const WAVE_GLOW_B := Color(0.88, 0.18, 0.96, 1.0)
const STRAIGHT_GLOW := Color(1.0, 0.35, 0.22, 1.0)


func start() -> void:
	set_soul_mode(Soul.Type.RED, false)
	move_soul(START_POS)
	await set_battleframe_polygon_trans(ARENA, 0.35)
	await wait(0.20)

	# 两圈波浪：“正 S”与“反 S”，分别用洋红和紫红，光束头从中心往外扫出去。
	# 波长别短于约 10×幅度：曲率半径太小的话，粗辉光带会在波峰折叠出尖角。
	await _run_wavy_ring(20.0, 126.0, 0.0, 180.0, WAVE_GLOW_A)
	await _run_wavy_ring(22.0, 132.0, PI, 190.0, WAVE_GLOW_B)
	# 收尾：直线环也留同一个正下方缺口。
	await _run_straight_ring()

	await wait(0.45)
	end()


func _run_wavy_ring(amplitude: float, wavelength: float, phase: float,
		extend_speed: float, glow_color: Color) -> void:
	for i in RAY_COUNT:
		var angle := RAY_BASE_ANGLE + TAU * float(i) / float(RAY_COUNT)
		spawn_th15_curved_laser(
			CENTER, angle, RAY_LENGTH,
			amplitude, wavelength, phase,
			RAY_WIDTH, WAVE_WARN, WAVE_FIRE, extend_speed, 2.0,
			BaseBullet.Type.NORMAL, glow_color, RAY_GLOW_WIDTH
		)
	await wait(WAVE_WARN)
	self_play_sound(SE_TAN_00)
	await wait(WAVE_FIRE + WAVE_FADE + WAVE_PAUSE)


func _run_straight_ring() -> void:
	for i in RAY_COUNT:
		var angle := RAY_BASE_ANGLE + TAU * float(i) / float(RAY_COUNT)
		spawn_th15_laser(
			CENTER, angle, RAY_LENGTH,
			RAY_WIDTH, STRAIGHT_WARN, STRAIGHT_FIRE, STRAIGHT_SPEED, 2.0,
			Vector2.ZERO, 0.0,
			BaseBullet.Type.NORMAL, STRAIGHT_GLOW, RAY_GLOW_WIDTH
		)
	await wait(STRAIGHT_WARN)
	self_play_sound(SE_TAN_00)
	await wait(STRAIGHT_FIRE + STRAIGHT_FADE + STRAIGHT_PAUSE)
