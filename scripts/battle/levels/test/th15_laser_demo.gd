extends BaseEnemyTurnManager

## TH15 风激光演示回合（只给 tools/Th15LaserDemo.tscn 用，不会接进正式章节）：
##   1. “条纹深渊”：五排左右交替、中间留折线缺口的水平激光；
##   2. 三波纵向激光雨：每根都有预警，光束头按 extend_speed 从屏幕外推进，
##      每一波故意留一个缺口，缺口会换边，逼玩家在预警期横向转移。
##
## 整个回合只用整数物理帧计时，不读随机数、不 await Tween，回放可复现。

const ARENA := [Vector2(44, 44), Vector2(596, 44), Vector2(596, 436), Vector2(44, 436)]
const STRIPE_GLOW := Color(1.0, 0.14, 0.36, 1.0)
const COLD_GLOW := Color(0.18, 0.46, 1.0, 1.0)

const STRIPE_WARN := 1.25
const STRIPE_FIRE := 7.0
const STRIPE_FADE := 0.22
const STRIPE_PAUSE := 0.45
const STRIPE_GAP_WIDTH := 128.0
const STRIPE_Y := [426.0, 334.0, 242.0, 150.0, 58.0]   # 从下往上
const STRIPE_GAP_X := [464.0, 184.0, 464.0, 184.0, 464.0]

# 左右锚点放在战斗框(44..596)外一点，这样光束在框边缘不会留出断口。
const BEAM_LEFT := 32.0
const BEAM_RIGHT := 608.0
const BEAM_WIDTH := 20.0
const GLOW_WIDTH := 22.0

const GATE_WARN := 1.05
const GATE_FIRE := 3.0
const GATE_FADE := 0.2
const GATE_PAUSE := 0.4
const GATE_SPEED := 180.0
const GATE_LENGTH := 504.0
const GATE_START_TOP := -12.0
const GATE_START_BOTTOM := 492.0
const GATE_WIDTH := 22.0
const GATE_GLOW_WIDTH := 20.0
## 10 条纵向光束的 x 坐标，间距 56、宽 22 → 正常缝隙 34px；跳过其中一条会得到 90px 的缺口。
const GATE_X := [72.0, 128.0, 184.0, 240.0, 296.0, 352.0, 408.0, 464.0, 520.0, 576.0]


func start() -> void:
	# 起点在第一排缺口的正上方（两排水平激光之间的安全缝）。
	# battle.tscn 默认的 Soul 是蓝魂，演示回合明确切回红魂。
	set_soul_mode(Soul.Type.RED, false)
	move_soul(Vector2(464, 386))
	await set_battleframe_polygon_trans(ARENA, 0.35)
	await wait(0.20)

	await _run_stripe_field()

	# 第一波缺口直接在自机头顶，后面两波故意换到对面，逼自机移动。
	await _run_chase_gate(true, _nearest_gate_index(get_soul_pos().x))
	await _run_chase_gate(false, _opposite_gate_index())
	await _run_chase_gate(true, _opposite_gate_index())

	await wait(0.45)
	end()


# ── 1. 水平条纹阵 ──

func _run_stripe_field() -> void:
	for i in STRIPE_Y.size():
		_spawn_stripe_row(float(STRIPE_Y[i]), float(STRIPE_GAP_X[i]))
	await wait(STRIPE_WARN)
	self_play_sound(SE_TAN_00)
	await wait(STRIPE_FIRE + STRIPE_FADE + STRIPE_PAUSE)


## 一排水平激光：左半段从左往右，右半段从右往左，中间留 gap_width 的缺口。
func _spawn_stripe_row(y: float, gap_x: float) -> void:
	var gap_half := STRIPE_GAP_WIDTH * 0.5
	var left_stop := gap_x - gap_half
	var right_stop := gap_x + gap_half
	spawn_th15_laser(
		Vector2(BEAM_LEFT, y), 0.0, left_stop - BEAM_LEFT,
		BEAM_WIDTH, STRIPE_WARN, STRIPE_FIRE, 0.0, 2.0,
		Vector2.ZERO, 0.0,
		BaseBullet.Type.NORMAL, STRIPE_GLOW, GLOW_WIDTH
	)
	spawn_th15_laser(
		Vector2(BEAM_RIGHT, y), PI, BEAM_RIGHT - right_stop,
		BEAM_WIDTH, STRIPE_WARN, STRIPE_FIRE, 0.0, 2.0,
		Vector2.ZERO, 0.0,
		BaseBullet.Type.NORMAL, STRIPE_GLOW, GLOW_WIDTH
	)


# ── 2. 带光束头的纵向激光雨 ──

func _run_chase_gate(from_top: bool, skip_index: int) -> void:
	var angle := PI * 0.5 if from_top else -PI * 0.5
	var start_y := GATE_START_TOP if from_top else GATE_START_BOTTOM
	var color := STRIPE_GLOW if from_top else COLD_GLOW
	for i in GATE_X.size():
		if i == skip_index:
			continue
		spawn_th15_laser(
			Vector2(float(GATE_X[i]), start_y), angle, GATE_LENGTH,
			GATE_WIDTH, GATE_WARN, GATE_FIRE, GATE_SPEED, 2.0,
			Vector2.ZERO, 0.0,
			BaseBullet.Type.NORMAL, color, GATE_GLOW_WIDTH
		)
	await wait(GATE_WARN)
	self_play_sound(SE_TAN_00)
	await wait(GATE_FIRE + GATE_FADE + GATE_PAUSE)


## 离给定 x 最近的纵向光束列（跳过它就能留下一条缺口）。
func _nearest_gate_index(x: float) -> int:
	return clampi(roundi((x - float(GATE_X[0])) / 56.0), 1, GATE_X.size() - 2)


## 换到自机对面的那一侧：自机在右半边就空左边，反之亦然。
func _opposite_gate_index() -> int:
	return 1 if get_soul_pos().x >= 320.0 else GATE_X.size() - 2
