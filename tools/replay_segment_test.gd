extends Node

## 临时测试：回放分段表 + "跳过当前场景"（快进）

const PATH := "user://replays/_segment_test.rpy"
const TICKS := 300
const SPLIT := 150

var failures := 0


func _ready() -> void:
	print("--- 分段表存/取")
	var frames := PackedInt32Array()
	for i in TICKS:
		frames.append(0)
	var header := {
		"scene": "res://scene/a.tscn",
		"difficulty": 1,
		"seed": 4242,
		"ticks": TICKS,
		"result": 1,
		"dropped": false,
		"date": "2026-01-01 00:00:00",
		"engine": "test",
		"checksum": 777,
		"segments": [
			{"tick": 0, "scene": "res://scene/a.tscn"},
			{"tick": SPLIT, "scene": "res://scene/b.tscn"},
		],
	}
	_expect(BattleReplay.save_replay(PATH, header, frames) == OK, "写档成功")
	var data := BattleReplay.load_replay(PATH)
	var segs: Array = data["header"].get("segments", [])
	_expect(segs.size() == 2, "读回 2 段（实际 %d）" % segs.size())
	_expect(int(segs[1]["tick"]) == SPLIT, "第 2 段起点 tick 对（%d）" % int(segs[1]["tick"]))
	_expect(str(segs[1]["scene"]) == "res://scene/b.tscn", "第 2 段场景对")

	print("--- v1 旧档兼容（没有分段表 -> 读成 1 段）")
	var v1 := "user://replays/_segment_v1.rpy"
	_expect(_write_v1(v1, frames) == OK, "手写一个 v1 档")
	var old := BattleReplay.load_replay(v1)
	_expect(not old.is_empty(), "v1 档还能读")
	var old_segs: Array = old["header"].get("segments", [])
	_expect(old_segs.size() == 1 and int(old_segs[0]["tick"]) == 0, "v1 档被当成 1 段（%d 段）" % old_segs.size())

	print("--- 跳到下一段（快进）")
	_expect(BattleReplay.prepare_playback(PATH), "开始播放 2 段档")
	_expect(BattleReplay.segment_count() == 2, "播放时也知道有 2 段")
	var battle: Node = (load("res://scene/battle/battle.tscn") as PackedScene).instantiate()
	add_child(battle)
	await BattleClock.wait_ticks(20)
	_expect(BattleReplay.current_segment_index() == 0, "现在在第 1 段（progress=%d）" % BattleInput.progress_ticks())
	_expect(BattleReplay.next_segment_tick() == SPLIT, "下一段起点是 %d" % BattleReplay.next_segment_tick())
	_expect(BattleReplay.segment_label(1).begins_with("2/2"), "段名显示：%s" % BattleReplay.segment_label(1))

	var saved_scale := Engine.time_scale
	var saved_steps := Engine.max_physics_steps_per_frame
	_expect(BattleReplay.skip_to_next_segment(), "发起跳过")
	_expect(BattleReplay.is_skipping() and Engine.time_scale > 1.0, "进入快进（time_scale=%s）" % Engine.time_scale)
	var waited := 0
	while BattleReplay.is_skipping() and waited < 3000:
		await get_tree().process_frame
		waited += 1
	_expect(not BattleReplay.is_skipping(), "快进结束（等了 %d 帧）" % waited)
	_expect(BattleInput.progress_ticks() >= SPLIT, "已经跑过第 2 段起点（progress=%d）" % BattleInput.progress_ticks())
	_expect(is_equal_approx(Engine.time_scale, saved_scale), "时间倍速已还原（%s）" % Engine.time_scale)
	_expect(Engine.max_physics_steps_per_frame == saved_steps, "物理步上限已还原（%d）" % Engine.max_physics_steps_per_frame)
	_expect(BattleReplay.current_segment_index() == 1, "现在算第 2 段")
	_expect(not BattleReplay.skip_to_next_segment() or BattleReplay.is_skipping(), "已经在最后一段：再跳要么无效、要么跳到结尾")

	print("=== %s ===" % ("全部通过" if failures == 0 else "有 %d 处问题" % failures))
	get_tree().quit(1 if failures > 0 else 0)


## 手写一个"v1 格式"档（没有分段表），验证旧档还能读
func _write_v1(path: String, frames: PackedInt32Array) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	_put_string(file, BattleReplay.MAGIC)
	file.store_32(1)                                  # v1
	file.store_32(0)
	_put_string(file, "res://scene/old.tscn")
	file.store_32(0)
	file.store_64(999)
	file.store_32(frames.size())
	file.store_8(1)
	file.store_8(0)
	_put_string(file, "2025-12-31 23:59:59")
	_put_string(file, "old-engine")
	file.store_32(0)
	var bytes := BattleReplay.encode_frames(frames)
	file.store_32(bytes.size())
	file.store_buffer(bytes)
	file.close()
	return OK


func _put_string(file: FileAccess, text: String) -> void:
	var bytes := text.to_utf8_buffer()
	file.store_32(bytes.size())
	file.store_buffer(bytes)


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("  [通过] ", message)
		return
	failures += 1
	push_error(message)
	print("  [失败] ", message)
