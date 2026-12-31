extends Node2D

## 开发展示：拖尾随时间变短。F6 运行 `res://tools/LaserTailShowcase.tscn` 后，
## 会在 t=1.35 / 2.10 / 2.80 秒各截一张图到 `screenshots/laser_tail_{1,2,3}.png` 并退出：
## 上面是边前进边收尾的曲线激光，下面是同速度收尾的直线激光，用来对比 [tail, head] 的效果。

var _capture_times := [1.35, 2.10, 2.80]


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.045)
	bg.size = Vector2(640, 480)
	add_child(bg)
	var mgr := BaseEnemyTurnManager.new()
	add_child(mgr)

	# 一条整条亮起后收尾、尾端透明渐变的长波浪：t=1.35 / 2.10 / 2.80 各截一张。
	mgr.spawn_th15_curved_laser(
		Vector2(55, 245), 0.0, 500.0, 32.0, 150.0, 0.0,
		11.0, 0.30, 4.0, 0.0, 2.0, BaseBullet.Type.NORMAL,
		Color(1.0, 0.12, 0.46, 1.0), 15.0, 180.0, 0.35, 130.0
	)
	# 另一条直线激光做对照：同速度收尾，前段是平直的。
	mgr.spawn_th15_laser(
		Vector2(55, 405), 0.0, 500.0, 10.0, 0.30, 4.0, 0.0, 2.0,
		Vector2.ZERO, 0.0,
		BaseBullet.Type.NORMAL, Color(0.16, 0.55, 1.0, 1.0), 13.0, 180.0, 0.35, 130.0
	)
	for i in _capture_times.size():
		var wait_time: float = _capture_times[i] if i == 0 else _capture_times[i] - _capture_times[i - 1]
		await get_tree().create_timer(wait_time).timeout
		await _capture("res://screenshots/laser_tail_%d.png" % (i + 1))
	print("TAIL_CAPTURE_DONE")
	get_tree().quit(0)


func _capture(path: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.linear_to_srgb()
	image.save_png(ProjectSettings.globalize_path(path))
	print("capture ", path)
