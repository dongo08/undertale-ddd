extends Node2D


## 透明背景截图：SubViewport 必须开 transparent_bg（这里也开了 use_hdr_2d）。
func _ready() -> void:
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	var image: Image = $SubViewportContainer/SubViewport.get_texture().get_image()

	# HDR 2D 下拿到的是 RGBAH：线性 + 预乘 alpha。
	# 1) 先在线性空间里去掉预乘，否则半透明边缘会发黑
	#_unpremultiply_alpha(image)
	# 2) 转 RGBA8：RGBAH 直接 save_png 会把 alpha 丢掉；HDR 高光也在这里裁到 1
	image.convert(Image.FORMAT_RGBA8)
	# 3) 线性 → sRGB，和屏幕上看到的一致
	image.linear_to_srgb()

	print(image.save_png("res://assets/sprites/levels/level0/BG/gird.png"))


## 预乘 alpha → 直通 alpha（alpha 为 0 的像素不动）
func _unpremultiply_alpha(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.0:
				image.set_pixel(x, y, Color(c.r / c.a, c.g / c.a, c.b / c.a, c.a))


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_node_2d_draw() -> void:
	var a=$SubViewportContainer/SubViewport/Node2D
	var size=$SubViewportContainer/SubViewport.size.x
	var lw:float=8
	a.draw_line(Vector2(lw/2+1,0),Vector2(lw/2+1,size),Color(1,1,1),lw)
	a.draw_line(Vector2(size-(lw/2+1),0),Vector2(size-(lw/2+1),size),Color(1,1,1),lw)
	a.draw_line(Vector2(1,0),Vector2(size-1,0),Color(1,1,1),lw)
	a.draw_line(Vector2(1,size),Vector2(size-1,size),Color(1,1,1),lw)
