extends Node2D

## 开发用：把 TouhouBullet 的所有弹型 × 黑白两版摆成一张图，画出判定圈并截图。
##
##   godot --path . res://tools/TouhouBulletShowcase.tscn
##
## 截图输出在 %TEMP%/touhou_bullet_shots/showcase.png。
## 每个格子里的绿圈就是该弹型实际生效的判定半径，绿十字是判定中心。
##
## 这里故意不写 `TouhouBullet.Kind`：工具可能在编辑器还没扫描到 class_name
## 的时候直接跑（比如刚加完脚本），所以用 load() + get_script_constant_map()
## 读枚举，顺便还能校验运行期真正挂上的 AtlasTexture 区域。

const BULLET := preload("res://scene/battle/bullets/touhou_bullet/touhou_bullet.tscn")
const SCRIPT_PATH := "res://scene/battle/bullets/touhou_bullet/touhou_bullet.gd"
const SHEET1 := preload("res://assets/sprites/UI/battle_screen/bullet/bullet1.png")
const SHEET2 := preload("res://assets/sprites/UI/battle_screen/bullet/bullet2.png")
const SHEET3 := preload("res://assets/sprites/UI/battle_screen/bullet/bullet3.png")

const OUT_DIR := "C:/Users/PC/AppData/Local/Temp/touhou_bullet_shots/"

const COLUMNS := 7
const CELL := Vector2(90, 90)
const ORIGIN := Vector2(5, 15)

## 先小弹、再中弹、最后大玉，这样格子里的贴图不会互相压到。
const ORDER_NAMES := [
	"POINT", "RING", "RICE", "SMALL_BALL", "CHAIN", "NEEDLE", "FIRE",
	"OFUDA", "SHELL", "SMALL_STAR", "MEDIUM_BALL", "SWORD", "BIG_STAR",
	"OVAL", "BUTTERFLY", "LIGHT_ORB", "BIG_BALL",
]

var _cells: Array[Dictionary] = []


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_smoke_test_new()
	_build()
	queue_redraw()
	_print_table()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	# HDR 2D 的视口纹理是线性的，直接存会比屏幕上暗；先转成 sRGB（>1 的部分会被裁掉）
	image.convert(Image.FORMAT_RGBA8)
	image.linear_to_srgb()
	image.save_png(OUT_DIR + "showcase.png")
	print("TOUHOU BULLET SHOWCASE saved: ", OUT_DIR + "showcase.png")


func _smoke_test_new() -> void:
	# 不用 .tscn，直接 new() 也应该能自己补节点 / 碰撞层 / 判定
	var script: Script = load(SCRIPT_PATH)
	var constants: Dictionary = script.get_script_constant_map()
	var bullet = script.new()
	bullet.kind = constants["Kind"]["FIRE"]
	bullet.variant = constants["Variant"]["BLACK"]
	add_child(bullet)
	var sprite: Sprite2D = bullet.get_node_or_null("Sprite2D")
	var shape: CollisionShape2D = bullet.get_node_or_null("CollisionShape2D")
	print("new() smoke: layer=%d mask=%d radius=%.1f can_destory=%s sprite=%s shape=%s" % [
		bullet.collision_layer,
		bullet.collision_mask,
		float(bullet.get_hitbox_radius()),
		bullet.hit_destory,
		sprite != null and sprite.texture != null,
		shape != null and shape.shape is CircleShape2D,
	])
	bullet.queue_free()


func _build() -> void:
	var script: Script = load(SCRIPT_PATH)
	var constants: Dictionary = script.get_script_constant_map()
	var kinds: Dictionary = constants["Kind"]
	var variants: Dictionary = constants["Variant"]

	var index := 0
	for kind_name in ORDER_NAMES:
		for variant_key in ["BLACK", "WHITE"]:
			var column := index % COLUMNS
			@warning_ignore("integer_division")
			var row := index / COLUMNS
			var center := ORIGIN + Vector2(CELL.x * (column + 0.5), CELL.y * (row + 0.5))
			var bullet = BULLET.instantiate()
			bullet.kind = kinds[kind_name]
			bullet.variant = variants[variant_key]
			bullet.position = center
			bullet.speed=0
			# TouhouNormalBullet 的位置是按 _center + 位移 算的（setup / 管理器会设 _center），
			# 这里不走 setup，直接给它，不然每帧都会被拉回 (0,0)。
			bullet._center = center
			bullet.direction = Vector2.ZERO
			bullet.autofree = false
			bullet.lifetime = 100000.0
			bullet.hit_destory = false
			bullet.z_index = 1
			add_child(bullet)

			var texture: AtlasTexture = bullet.get_node("Sprite2D").texture
			var shape: CollisionShape2D = bullet.get_node("CollisionShape2D")
			var sheet := 2
			if texture.atlas == SHEET1:
				sheet = 1
			elif texture.atlas == SHEET3:
				sheet = 3
			_cells.append({
				"pos": center,
				"name": kind_name,
				"variant": variant_key,
				"radius": float(bullet.get_hitbox_radius()),
				"offset": shape.position,
				"sheet": sheet,
				"region": texture.region,
			})
			index += 1


func _print_table() -> void:
	print("kind           variant sheet  region                 radius")
	for cell in _cells:
		var rect: Rect2 = cell["region"]
		print("%-14s %-7s %-6s %-22s %.1f" % [
			String(cell["name"]),
			String(cell["variant"]),
			"sheet%d" % int(cell["sheet"]),
			"(%.0f, %.0f, %.0f, %.0f)" % [rect.position.x, rect.position.y,
					rect.size.x, rect.size.y],
			float(cell["radius"]),
		])


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(640, 480)), Color(0.11, 0.11, 0.14))
	var font := ThemeDB.fallback_font

	for index in _cells.size():
		var column: int = index % COLUMNS
		@warning_ignore("integer_division")
		var row: int = index / COLUMNS
		var rect := Rect2(ORIGIN + Vector2(CELL.x * column, CELL.y * row), CELL)
		var fill := Color(0.21, 0.21, 0.25) if (column + row) % 2 == 0 else Color(0.16, 0.16, 0.20)
		draw_rect(rect, fill)
		draw_rect(rect, Color(0.32, 0.32, 0.38), false, 1.0)

	


func _on_node_2d_draw() -> void:
	var font := ThemeDB.fallback_font
	for cell in _cells:
		var pos: Vector2 = cell["pos"]
		var radius: float = cell["radius"]
		# 判定圈画在实际 CollisionShape2D 的位置上（火弹这种带偏移的才画得对）
		var center: Vector2 = pos + cell["offset"]
		$Node2D.draw_arc(center, radius, 0.0, TAU, 32, Color(0.30, 1.0, 0.45, 0.95), 1.0, true)
		# 判定中心
		$Node2D.draw_line(center - Vector2(3, 0), center + Vector2(3, 0), Color(0.30, 1.0, 0.45, 0.8), 1.0)
		$Node2D.draw_line(center - Vector2(0, 3), center + Vector2(0, 3), Color(0.30, 1.0, 0.45, 0.8), 1.0)
		# 标签
		$Node2D.draw_string(font, pos + Vector2(-44, 42), String(cell["name"]),
				HORIZONTAL_ALIGNMENT_CENTER, 88, 8, Color(0.82, 0.88, 1.0))
		$Node2D.draw_string(font, pos + Vector2(-44, 53), "%s  r%.1f" % [String(cell["variant"]), radius],
				HORIZONTAL_ALIGNMENT_CENTER, 88, 8, Color(0.55, 0.95, 0.65))
