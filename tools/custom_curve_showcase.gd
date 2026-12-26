extends Node2D

## 开发用展示：三种自定义路径（平滑拱形 / 硬折线 / 回旋）共用 Th15CurvedLaser 的网格与判定。
## 直接 F6 运行 `res://tools/CustomCurveShowcase.tscn`；约 2.25 秒后截屏到
## `screenshots/custom_curve.png` 并退出。想拿它当关卡素材，照抄下面的 points 即可。

const OUT_PATH := "res://screenshots/custom_curve.png"


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.035, 0.065)
	bg.size = Vector2(640, 480)
	add_child(bg)
	var mgr := BaseEnemyTurnManager.new()
	add_child(mgr)

	# 1) 平滑自定义拱形
	var arch := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		arch.append(Vector2(t * 500.0, -150.0 * sin(t * PI)))
	mgr.spawn_th15_custom_laser(
		Vector2(70, 360), 0.0, arch, 520.0, 10.0, 0.2, 4.0, 280.0, 2.0,
		BaseBullet.Type.NORMAL, Color(0.16, 0.56, 1.0, 1.0), 14.0, true
	)

	# 2) 折线：smooth=false
	var zigzag := PackedVector2Array([
		Vector2.ZERO, Vector2(90, -60), Vector2(180, 0), Vector2(270, -60), Vector2(360, 0)
	])
	mgr.spawn_th15_custom_laser(
		Vector2(110, 180), 0.0, zigzag, 470.0, 9.0, 0.2, 4.0, 300.0, 2.0,
		BaseBullet.Type.NORMAL, Color(1.0, 0.62, 0.16, 1.0), 12.0, false
	)

	# 3) 自由曲线：先绕后折的回旋（注意别让路径自交或急折到判定带左右边相交）
	var loop := PackedVector2Array([
		Vector2.ZERO, Vector2(55, 20), Vector2(110, 0), Vector2(165, 40),
		Vector2(170, 110), Vector2(110, 150), Vector2(40, 125), Vector2(10, 70),
		Vector2(45, 45), Vector2(95, 70), Vector2(100, 105), Vector2(65, 112)
	])
	mgr.spawn_th15_custom_laser(
		Vector2(300, 330), 0.0, loop, 430.0, 8.0, 0.2, 4.0, 230.0, 2.0,
		BaseBullet.Type.NORMAL, Color(1.0, 0.12, 0.55, 1.0), 13.0, true
	)

	await get_tree().create_timer(2.25).timeout
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.linear_to_srgb()
	image.save_png(ProjectSettings.globalize_path(OUT_PATH))
	print("CUSTOM_CURVE_CAPTURE_DONE")
	#get_tree().quit(0)
