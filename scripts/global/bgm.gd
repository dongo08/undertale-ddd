extends Node
## 全局 BGM 管理系统（autoload：BGM）
##
## 用法示例：
##   BGM.play(preload("res://assets/audio/battle/level1/Fallen Down.ogg"), -6.0, 1.0)
##   BGM.play(stream, 0.0, 0.0, false)   # 立即播放、不循环
##   BGM.set_slow(true)                  # 切到 SlowBGM 总线（Undertale 慢速变奏）
##   BGM.set_pitch_scale(0.8)            # 变调（配合慢速使用，模拟慢速版 BGM）
##   BGM.set_volume_db(-10.0, 1.0)       # 1 秒渐变到 -10 dB
##   BGM.stop(1.5)                       # 1.5 秒淡出后停止
##   BGM.is_playing() / BGM.get_player() # 查询状态 / 拿到底层播放器
##   # 有前奏的音乐：前奏只播一遍，播完自动接循环的主曲
##   BGM.play(intro_stream, 0.0, 0.0, false)
##   BGM.enqueue(main_stream)            # 默认 loop=true、fade=0（无缝接歌）
##
## 说明：
## - 使用全局单例后，场景内无需再挂 AudioStreamPlayer 播 BGM。
## - BGM / SlowBGM 两条总线已在 default_bus_layout.tres 中定义，
##   SlowBGM 带 HighPassFilter，可自行在总线上挂其他效果。

signal started(stream: AudioStream)  ## 开始播放（含循环重播）
signal stopped                       ## 停止播放
signal finished                      ## 一首 loop=false 的曲子自然播完（队列自动接下一首前也会发）

const BUS_BGM: StringName = &"BGM"
const BUS_SLOW: StringName = &"SlowBGM"

const DEFAULT_VOLUME_DB: float = 0.0
const DEFAULT_FADE: float = 0.5
## 淡入/淡出的起点音量（-60 dB 视为静音）
const MUTE_DB: float = -60.0

var _player: AudioStreamPlayer
var _volume_db: float = DEFAULT_VOLUME_DB
var _loop: bool = true
var _slow: bool = false
var _fade_tween: Tween
## 播放请求的代次号：play() / stop() 每发起一次就 +1。
## 已经挂在 await 上的旧协程醒来发现号变了，就不许再动播放器。
var _request_id: int = 0
## 待播队列：每项 {"stream", "volume_db", "fade", "loop"}
var _queue: Array[Dictionary] = []
## stop() 的淡出还没结束。这期间曲目自然播完不能循环 / 开始队列，等 stop() 收尾再说。
var _stopping: bool = false

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "BGMPlayer"
	_player.bus = BUS_BGM
	_player.finished.connect(_on_finished)
	add_child(_player)

# ── 播放控制 ──

## 播放 BGM。fade > 0 时从静音淡入；loop 为 true 时循环播放。
func play(stream: AudioStream, volume_db: float = DEFAULT_VOLUME_DB, fade: float = DEFAULT_FADE, loop: bool = true) -> void:
	if stream == null:
		push_warning("BGM.play: stream 为 null，已忽略")
		return
	_request_id += 1
	_stopping = false
	_queue.clear()              # 手动换歌：旧的待播队列作废
	# 新的一首歌从普通、原速、BGM 总线开始：
	# 上一首（比如 battle_end 的慢速 / 降调）的状态不能泄漏到下一局。
	_start_stream(stream, volume_db, fade, loop, true)


## 把一首歌加到队列末尾。
## - 当前没有歌在播放（或正在淡出停止）时，空闲情况下会立刻开始这一首；
##   淡出中排入的歌会等 stop() 收尾后再开始。
## - 前一首以 loop=false 自然播完后，队列里的下一首自动开始。
## - 队列里的曲子如果 loop=true 会一直循环，后面的队列项不会开始；
##   想接下一首的曲子传 loop=false，通常只把最后一首设成 loop=true。
## - fade 默认是 0（play 的默认是 0.5）：自动接歌时不要多出一段从静音淡入。
func enqueue(stream: AudioStream, volume_db: float = DEFAULT_VOLUME_DB, fade: float = 0.0, loop: bool = true) -> void:
	if stream == null:
		push_warning("BGM.enqueue: stream 为 null，已忽略")
		return
	if _stopping:
		_queue.append({"stream": stream, "volume_db": volume_db, "fade": fade, "loop": loop})
		return
	if not _player.playing:
		play(stream, volume_db, fade, loop)
		return
	_queue.append({"stream": stream, "volume_db": volume_db, "fade": fade, "loop": loop})


## 清空还没开始播放的队列（正在播的这首不受影响）。
func clear_queue() -> void:
	_queue.clear()


## 队列里还有几首待播（不含正在播的这首）。
func get_queue_size() -> int:
	return _queue.size()


## 停止播放，可选淡出（秒）。
func stop(fade: float = DEFAULT_FADE) -> void:
	_request_id += 1
	var my_id := _request_id
	_kill_fade()
	_queue.clear()
	_stopping = true
	_loop = false              # 淡出期间曲目自然播完不要重播 / 接着播队列
	if not _player.playing:
		_stopping = false
		_reset_effect_state()
		return
	if fade > 0.0:
		_fade_volume(MUTE_DB, fade)
		await BattleClock.wait_seconds(fade)
		if my_id != _request_id:
			return              # 淡出期间又 play()/stop() 了：这次停止作废，不能掐掉新歌
	_player.stop()
	_reset_effect_state()
	_stopping = false
	stopped.emit()
	# 淡出途中新排进来的队列项：stop 收尾后开始
	if not _queue.is_empty():
		_play_next_in_queue()

## 暂停（保留播放位置）。
func pause() -> void:
	_player.stream_paused = true

## 从暂停处继续。
func resume() -> void:
	_player.stream_paused = false

## 跳转到指定秒数（从该位置播放）。
func seek(position_sec: float) -> void:
	_player.play(position_sec)

# ── 变奏 / 音量 ──

## 切换慢速变奏：在 BGM 与 SlowBGM 总线之间平滑切换（保持播放同步）。
func set_slow(enabled: bool, fade: float = DEFAULT_FADE) -> void:
	if enabled == _slow:
		return
	_slow = enabled
	_kill_fade()
	if not _player.playing or fade <= 0.0:
		_player.bus = BUS_SLOW if enabled else BUS_BGM
		return
	var my_id := _request_id
	# 先淡出 → 切总线 → 再淡回目标音量，避免切换爆音
	_fade_volume(MUTE_DB, fade / 2.0)
	await BattleClock.wait_seconds(fade / 2.0)
	if my_id != _request_id:
		return                  # 切换途中换歌 / 停止了：不要拿旧请求改新歌的总线
	_player.bus = BUS_SLOW if _slow else BUS_BGM
	_fade_volume(_volume_db, fade / 2.0)

## 变调播放（1.0 = 原速，<1 更慢更低沉）。
func set_pitch_scale(value: float) -> void:
	_player.pitch_scale = value

## 渐变音量到指定 dB。
func set_volume_db(db: float, fade: float = DEFAULT_FADE) -> void:
	_volume_db = db
	_fade_volume(db, fade)

# ── 查询 ──

func is_playing() -> bool:
	return _player.playing

func is_slow() -> bool:
	return _slow

func get_volume_db() -> float:
	return _volume_db

## 拿到底层 AudioStreamPlayer（例如需要 stream 本身时）。
func get_player() -> AudioStreamPlayer:
	return _player

# ── 内部 ──

func _fade_volume(target: float, duration: float) -> void:
	if _fade_tween and _fade_tween.is_running():
		_fade_tween.kill()
	if duration <= 0.0:
		_player.volume_db = target
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(_player, "volume_db", target, duration)
		

func _kill_fade() -> void:
	if _fade_tween and _fade_tween.is_running():
		_fade_tween.kill()


## 真正开始播放一首歌（play() 和队列自动续播共用）。
## reset_effects：手动 play 传 true（复位 slow / pitch / bus）；
## 队列自动续播传 false，前奏和主曲属于同一段 BGM，变奏 / 变调要接着生效。
func _start_stream(stream: AudioStream, volume_db: float, fade: float, loop: bool, reset_effects: bool) -> void:
	_kill_fade()
	if reset_effects:
		_reset_effect_state()
	_player.stream = stream
	_player.volume_db = MUTE_DB if fade > 0.0 else volume_db
	_player.play()
	_volume_db = volume_db
	_loop = loop
	_fade_volume(volume_db, fade)
	started.emit(stream)


## 自然播完一首后开始队列里的下一首
func _play_next_in_queue() -> void:
	if _stopping or _queue.is_empty():
		return
	var entry: Dictionary = _queue.pop_front()
	_start_stream(entry["stream"], entry["volume_db"], entry["fade"], entry["loop"], false)


## 回到"普通 / 原速 / BGM 总线 / 未暂停"的初始播放状态（不动当前 stream 和音量）。
func _reset_effect_state() -> void:
	_slow = false
	_player.bus = BUS_BGM
	_player.pitch_scale = 1.0
	_player.stream_paused = false

func _on_finished() -> void:
	if _stopping:
		finished.emit()
		return
	if _loop and _player.stream:
		_player.play()
		started.emit(_player.stream)
	else:
		finished.emit()
		if not _queue.is_empty():
			_play_next_in_queue()
