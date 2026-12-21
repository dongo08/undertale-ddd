extends Node

## BGM 状态回归测试（无头可跑）：
##   1) play() 复位 slow / bus / pitch（battle_end 的慢速降调不能泄漏到下一局）
##   2) stop() 淡出途中 play 新歌，旧 stop 不能把新歌掐掉
##   3) stop() 之后状态复位
##   4) set_slow() 等待途中换歌，旧请求不能改新歌的总线
##   5) 连续 stop，stopped 信号只发一次
## 用法：godot --headless --path . res://tools/BgmStateTest.tscn

var fails := 0

func _check(ok: bool, label: String) -> void:
	if ok:
		print("  [OK] ", label)
	else:
		fails += 1
		print("  [FAIL] ", label)

func _ready() -> void:
	var stream := load("res://assets/audio/battle/level1/Fallen Down.ogg")
	# 1) 上一首（battle_end）的 slow / pitch 不能泄漏到下一首
	BGM.play(stream, 0, 0)
	BGM.set_slow(true, 0)
	BGM.set_pitch_scale(0.5)
	_check(BGM.is_slow() and BGM.get_player().bus == BGM.BUS_SLOW and is_equal_approx(BGM.get_player().pitch_scale, 0.5), "end 状态生效")
	BGM.play(stream, 0, 0)
	_check(not BGM.is_slow() and BGM.get_player().bus == BGM.BUS_BGM and is_equal_approx(BGM.get_player().pitch_scale, 1.0), "play() 复位 slow/bus/pitch")
	_check(BGM.is_playing(), "新歌确实在播")

	# 2) stop 淡出途中 play 新歌：旧的 stop 协程不能把新歌掐掉
	BGM.stop(0.3)
	await BattleClock.wait_seconds(0.05)
	BGM.play(stream, 0, 0)
	_check(BGM.is_playing(), "淡出期间 play：刚播时 playing=true")
	await BattleClock.wait_seconds(0.6)
	_check(BGM.is_playing(), "淡出时间过后新歌还在播")

	# 3) stop() 之后状态复位
	BGM.set_slow(true, 0)
	BGM.set_pitch_scale(0.5)
	BGM.stop(0)
	_check(not BGM.is_slow() and BGM.get_player().bus == BGM.BUS_BGM and is_equal_approx(BGM.get_player().pitch_scale, 1.0), "stop() 后 slow/bus/pitch 复位")

	# 4) set_slow 的等待途中换歌：旧请求不能改新歌总线
	BGM.play(stream, 0, 0)
	BGM.set_slow(true, 0.3)
	await BattleClock.wait_seconds(0.05)
	BGM.play(stream, 0, 0)
	await BattleClock.wait_seconds(0.5)
	_check(not BGM.is_slow() and BGM.get_player().bus == BGM.BUS_BGM, "set_slow 等待途中换歌：新歌仍在 BGM 总线、原速")

	# 5) stop 淡出途中再次 stop：后一次生效，不会重复 stopped
	var count := [0]
	var cb := func(): count[0] += 1
	BGM.stopped.connect(cb)
	BGM.play(stream, 0, 0)
	BGM.stop(0.2)
	await BattleClock.wait_seconds(0.05)
	BGM.stop(0.1)
	await BattleClock.wait_seconds(0.4)
	_check(not BGM.is_playing(), "连续 stop：最终停止")
	_check(count[0] == 1, "stopped 只发一次（实际 %d）" % count[0])
	BGM.stopped.disconnect(cb)

	print("=== BGM 状态测试：%s ===" % ("全部通过" if fails == 0 else "失败 %d 项" % fails))
	get_tree().quit(1 if fails > 0 else 0)
