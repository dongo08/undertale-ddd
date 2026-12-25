extends Node

## BGM 状态回归测试（无头可跑）：
##   1) play() 复位 slow / bus / pitch（battle_end 的慢速降调不能泄漏到下一局）
##   2) stop() 淡出途中 play 新歌，旧 stop 不能把新歌掐掉
##   3) stop() 之后状态复位
##   4) set_slow() 等待途中换歌，旧请求不能改新歌的总线
##   5) 连续 stop，stopped 信号只发一次
##   6) 队列：前一首播完自动接下一首、started 顺序、自然停止
##   7) 队列：空闲时 enqueue 直接开播、loop=true 的尾曲循环
##   8) 队列：clear_queue / play / stop 清理待播项
##   9) 队列：自动续播保留 slow / pitch；stop 淡出中自然播完不重启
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

	# 6) 队列：前奏（loop=false）播完自动接下一首
	print("--- 队列：前奏播完自动接下一首")
	var intro := _make_wav(0.15)
	var main_track := _make_wav(0.30)
	var started_log := []
	var started_cb := func(s): started_log.append(s)
	BGM.started.connect(started_cb)
	BGM.play(intro, -3.0, 0.0, false)
	BGM.enqueue(main_track, -6.0, 0.0, false)
	_check(BGM.get_queue_size() == 1, "enqueue 后队列里排着 1 首")
	_check(BGM.get_player().stream == intro and BGM.is_playing(), "当前先播前奏")
	var advanced := await _wait_until(func(): return BGM.get_player().stream == main_track, 2.0)
	_check(advanced, "前奏自然播完后自动切到队列里的下一首")
	_check(BGM.is_playing(), "自动切歌后正在播放")
	_check(BGM.get_queue_size() == 0, "切歌后队列已出队")
	_check(started_log.size() == 2 and started_log[0] == intro and started_log[1] == main_track,
			"started 按顺序发出（实际 %d 次）" % started_log.size())
	_check(is_equal_approx(BGM.get_volume_db(), -6.0), "队列项自己的 volume_db 生效（%s）" % BGM.get_volume_db())
	var ended := await _wait_until(func(): return not BGM.is_playing(), 2.0)
	_check(ended, "最后一首 loop=false 播完后自然停止")
	BGM.started.disconnect(started_cb)

	# 7) 空闲时 enqueue 直接开播；loop=true 的尾曲循环
	print("--- 队列：空闲时 enqueue 直接开播；loop=true 的尾曲循环")
	var intro2 := _make_wav(0.15)
	var loop_track := _make_wav(0.15)
	BGM.enqueue(intro2, 0.0, 0.0, false)
	_check(BGM.is_playing() and BGM.get_player().stream == intro2 and BGM.get_queue_size() == 0,
			"空闲时 enqueue 直接开播这一首")
	BGM.enqueue(loop_track) # 默认 loop=true、fade=0
	_check(BGM.get_queue_size() == 1, "后一首排进队列")
	advanced = await _wait_until(func(): return BGM.get_player().stream == loop_track, 2.0)
	_check(advanced, "前奏结束后自动进入循环尾曲")
	if advanced:
		await BattleClock.wait_seconds(0.35)
		_check(BGM.is_playing() and BGM.get_player().stream == loop_track, "尾曲 loop=true 持续循环，不会停")
	BGM.stop(0)
	_check(not BGM.is_playing(), "stop 停止循环尾曲")

	# 8) clear_queue / play / stop 清理待播项
	print("--- 队列：clear_queue / play / stop 清理待播项")
	var long_track := _make_wav(0.6)
	BGM.play(long_track, 0, 0, true)
	BGM.enqueue(_make_wav(0.1), 0, 0, false)
	BGM.enqueue(_make_wav(0.1), 0, 0, false)
	_check(BGM.get_queue_size() == 2, "排了两首")
	BGM.clear_queue()
	_check(BGM.get_queue_size() == 0 and BGM.is_playing(), "clear_queue 只清待播项，当前曲目继续播")
	BGM.enqueue(_make_wav(0.1), 0, 0, false)
	BGM.play(long_track, 0, 0, true)
	_check(BGM.get_queue_size() == 0, "手动 play() 清空旧队列")
	BGM.enqueue(_make_wav(0.1), 0, 0, false)
	BGM.stop(0)
	_check(not BGM.is_playing() and BGM.get_queue_size() == 0, "stop() 停止并清空队列")

	# 9) 自动续播保留 slow / pitch（前奏和主曲是同一段 BGM）
	print("--- 队列：自动续播保留 slow / pitch")
	var intro3 := _make_wav(0.15)
	var main3 := _make_wav(0.5)
	BGM.play(intro3, 0, 0, false)
	BGM.enqueue(main3)
	BGM.set_slow(true, 0)
	BGM.set_pitch_scale(0.75)
	advanced = await _wait_until(func(): return BGM.get_player().stream == main3, 2.0)
	_check(advanced, "进入队列下一首")
	_check(BGM.is_slow() and BGM.get_player().bus == BGM.BUS_SLOW and is_equal_approx(BGM.get_player().pitch_scale, 0.75),
			"自动续播保留 slow / pitch / bus")
	BGM.stop(0)
	_check(not BGM.is_slow(), "stop 后复位")

	# 10) stop 淡出期间曲目自然播完：不能因为 loop=true 又重启
	var short_loop := _make_wav(0.15)
	var start_count := [0]
	var loop_cb := func(_s): start_count[0] += 1
	BGM.started.connect(loop_cb)
	BGM.play(short_loop, 0, 0, true)
	BGM.stop(0.4)
	await BattleClock.wait_seconds(0.25)
	_check(not BGM.is_playing(), "stop 淡出期间曲目自然播完不会因 loop 重启")
	_check(start_count[0] == 1, "淡出期间没有再次触发 started（实际 %d 次）" % start_count[0])
	await BattleClock.wait_seconds(0.3)
	BGM.started.disconnect(loop_cb)

	print("=== BGM 状态测试：%s ===" % ("全部通过" if fails == 0 else "失败 %d 项" % fails))
	get_tree().quit(1 if fails > 0 else 0)


## 生成一个很短的内存 WAV，用来测"自然播完"（不用等真实歌曲几分钟）
func _make_wav(seconds: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	var frames := int(round(seconds * float(wav.mix_rate)))
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var sample := int(sin(TAU * 440.0 * float(i) / float(wav.mix_rate)) * 6000.0)
		data.encode_s16(i * 2, sample)
	wav.data = data
	return wav


## 轮询等到条件成立（按物理帧让出，超时按真实毫秒算）
func _wait_until(cond: Callable, timeout_sec: float = 2.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_sec * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if cond.call():
			return true
		await BattleClock.wait_ticks(1)
	return cond.call()
