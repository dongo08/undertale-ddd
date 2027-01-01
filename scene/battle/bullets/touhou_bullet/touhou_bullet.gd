extends BaseBullet
class_name TouhouBullet

## 东方 Project 风格子弹：按「弹型」自动换贴图和判定。
##
## 用法（和其它子弹一样挂在 BaseEnemyTurnManager 的 bullets 里）：
##
##     var b := TOUHOU_BULLET.instantiate() as TouhouBullet
##     b.kind = TouhouBullet.Kind.RING
##     b.variant = TouhouBullet.Variant.WHITE
##     b.position = pos
##     b.direction = Vector2.DOWN
##     b.speed = 180.0
##     manager.add_child(b)
##     manager.bullets.append(b)
##
## 也可以直接 `TouhouBullet.new()`：Sprite2D / CollisionShape2D 会自己补，
## 碰撞层自动设成 layer 4 / mask 2（和别的子弹一样能被 SOUL 的 Hitbox 检测到），
## can_destory 默认 true（碰到自机就消失，不会一帧一结算）。
##
## 贴图：bullet1.png / bullet2.png / bullet3.png 是同一套弹幕素材，本类**只取黑白两列**
## （最左一列 = 黑，最右一列 = 白），中间那些彩色列一律不用。
##   bullet1.png：16x16 一格、16 列；黑 = 第 0 列，白 = 第 15 列
##                （点弹那行是 12x12 的小圆点，光玉那行是 32x32；
##                  链弹那行的第 15 列是红紫色特例，不是白版，所以黑白都用第 0 列）
##   bullet2.png：32x32 一格、8 列；黑 = 第 0 列，白 = 第 7 列；
##                大玉是 64x64、只有 4 列彩色（第 0 列红、第 3 列黄）
##   bullet3.png：火弹在这里，32x32 一格、4 帧动画（第 i 帧在 x + i*cell）；
##                那一排只有彩色版，所以黑版去色成灰、白版压成白色剪影
##
## 判定：《东方红魔乡（新典）》的新圆判，数据是**半径**（像素），
##   自机中心到子弹中心距离 <= 子弹半径 + 自机半径 就 miss。
## 本项目自机那边的判定在 SOUL/Hitbox 的 CircleShape2D 上，所以这里只负责把
## 子弹自己的半径写进 CollisionShape2D，相交判定交给 Area2D 自己做。
##
## 红魔乡新典没有的弹型（札弹 / 铳弹 / 小星弹 / 大星弹 / 椭弹 / 蝶弹 / 光玉），
## 参考《神灵庙》《辉针城》等后续作品的圆判半径（那几作本来就是圆判，直接是半径）。
##
## 大玉：bullet2.png 里只有 4 种彩色大玉、没有黑白版，所以照 大玉.tscn 的做法给它
## 挂 additive_gray.gdshader（gray_amount=1）去色 + 加法混合，并像原版一样旋转。
## 黑 / 白的区别来自取哪一列彩色大玉：第 0 列（红）去色后偏灰，第 3 列（黄）最白。
##
## 自转：大玉（PI*8，和 大玉.tscn 一样）和星弹（小星弹 1 圈/秒、大星弹 0.5 圈/秒）
## 按弹型自带自转；spin_dir 可反向（-1）或关掉（0），spin_speed 再在基础上叠加。
##
## 透明度：除了大玉那种加法材质，其余弹型统一挂 srgb_alpha.gdshader 做 sRGB alpha
## 补偿（和 additive_gray 的 srgb_compensate 同一套换算），这样 HDR 2D 下子弹的
## 软边、淡入淡出不会发硬。项目关掉 HDR 2D 时会自动把补偿关掉，不用改代码。
##
## 移动方式沿用 NormalBullet 的「direction + speed 直线飞」，所以原来
## spawn_bullet_packed / spawn_base_bullet 里给 NormalBullet 设置参数的写法可以照抄。


enum Kind {
	POINT,        # 点弹
	RING,         # 环玉
	RICE,         # 米弹
	SMALL_BALL,   # 小玉
	CHAIN,        # 链弹
	NEEDLE,       # 针弹
	MEDIUM_BALL,  # 中玉
	FIRE,         # 火弹
	SWORD,        # 剑弹
	BIG_BALL,     # 大玉
	OFUDA,        # 札弹
	SHELL,        # 铳弹
	SMALL_STAR,   # 小星弹
	BIG_STAR,     # 大星弹
	OVAL,         # 椭弹
	BUTTERFLY,    # 蝶弹
	LIGHT_ORB,    # 光玉
	SQUAMA,       # 鳞弹
}

## 黑白两版：黑 = 深色描边的版本，白 = 全白剪影的版本。
enum Variant {
	BLACK,
	WHITE,
}


const SHEET1 := preload("res://assets/sprites/UI/battle_screen/bullet/bullet1.png")
const SHEET2 := preload("res://assets/sprites/UI/battle_screen/bullet/bullet2.png")
const SHEET3 := preload("res://assets/sprites/UI/battle_screen/bullet/bullet3.png")
const ADDITIVE_GRAY := preload("res://shader/additive_gray.gdshader")
const SRGB_ALPHA := preload("res://shader/srgb_alpha.gdshader")

## 大玉的自转速度（和 大玉.tscn 里 sprite_2d.rotate(PI*8*delta) 一致）
const BIG_BALL_SPIN := PI * 8.0
## 星弹的默认自转（弧度/秒）：小星弹转得快一点，大星弹慢一点
const SMALL_STAR_SPIN := TAU
const BIG_STAR_SPIN := TAU * 0.5

## kind -> { sheet: 1|2|3, y: 行像素, cell: 格子宽(=高), height: 可选格子高,
##           radius: 新圆判半径, x_black / x_white: 可选，指定取哪一列(默认第 0 列 / 最后一列),
##           shader: 可选，挂 additive_gray, spin: 可选，弹型自带的默认自转(弧度/秒),
##           frames: 可选，多帧动画帧数(横向排开，第 i 帧在 x + i*cell),
##           fps: 可选，动画帧率, gray: 可选，素材只有彩色版时去色,
##           hitbox_offset: 可选，弹型自带的判定偏移(贴图像素) }
const BULLETS := {
	# ── 红魔乡（新典）有数据的 10 种 ──
	Kind.POINT: {"sheet": 1, "y": 242, "cell": 12, "radius": 2.0, "x_black": 146, "x_white": 66},
	Kind.RING: {"sheet": 1, "y": 32, "cell": 16, "radius": 3.0},
	Kind.RICE: {"sheet": 1, "y": 64, "cell": 16, "radius": 2.0},
	Kind.SMALL_BALL: {"sheet": 1, "y": 48, "cell": 16, "radius": 3.0},
	Kind.CHAIN: {"sheet": 1, "y": 80, "cell": 16, "radius": 2.5, "x_white": 0},
	Kind.NEEDLE: {"sheet": 1, "y": 96, "cell": 16, "radius": 2.0},
	Kind.MEDIUM_BALL: {"sheet": 2, "y": 32, "cell": 32, "radius": 8.0},
	# 火弹是 bullet3 里 4 帧的火焰动画（那一排只有彩色，所以挂去色材质）
	# 贴图整格 32x32，但亮的“火球”在上方：亮心在格子 (15.5, 12) 左右，
	# 判定圈中心要往上挪 4px 才和看得见的火球重合（不然判定偏下，看着像没碰到就中弹）
	Kind.FIRE: {
		"sheet": 3, "y": 128, "cell": 32, "radius": 5.5,
		"frames": 4, "fps": 10.0, "gray": true, "x_black": 0, "x_white": 0,
		"hitbox_offset": Vector2(0.0, -4.0),
	},
	Kind.SWORD: {"sheet": 2, "y": 96, "cell": 32, "radius": 4.5},
	Kind.BIG_BALL: {
		"sheet": 2, "y": 192, "cell": 64, "radius": 16.0,
		"x_black": 0, "x_white": 192, "shader": true, "spin": BIG_BALL_SPIN,
	},
	# ── 新典没有，参考神灵庙 / 辉针城（半径） ──
	Kind.OFUDA: {"sheet": 1, "y": 112, "cell": 16, "radius": 2.5},
	Kind.SHELL: {"sheet": 1, "y": 128, "cell": 16, "radius": 2.0},
	Kind.SMALL_STAR: {"sheet": 1, "y": 160, "cell": 16, "radius": 3.0, "spin": SMALL_STAR_SPIN},
	Kind.BIG_STAR: {"sheet": 2, "y": 0, "cell": 32, "radius": 4.5, "spin": BIG_STAR_SPIN},
	Kind.OVAL: {"sheet": 2, "y": 128, "cell": 32, "radius": 4.5},
	Kind.BUTTERFLY: {"sheet": 2, "y": 64, "cell": 32, "radius": 4.5},
	Kind.LIGHT_ORB: {"sheet": 1, "y": 208, "cell": 32, "radius": 14.0},
	Kind.SQUAMA: {"sheet": 1, "y": 16, "cell": 16, "radius": 2.0},
}

const KIND_NAMES := {
	Kind.POINT: "点弹",
	Kind.RING: "环玉",
	Kind.RICE: "米弹",
	Kind.SMALL_BALL: "小玉",
	Kind.CHAIN: "链弹",
	Kind.NEEDLE: "针弹",
	Kind.MEDIUM_BALL: "中玉",
	Kind.FIRE: "火弹",
	Kind.SWORD: "剑弹",
	Kind.BIG_BALL: "大玉",
	Kind.OFUDA: "札弹",
	Kind.SHELL: "铳弹",
	Kind.SMALL_STAR: "小星弹",
	Kind.BIG_STAR: "大星弹",
	Kind.OVAL: "椭弹",
	Kind.BUTTERFLY: "蝶弹",
	Kind.LIGHT_ORB: "光玉",
	Kind.SQUAMA: "鳞弹",
}


@export var kind: Kind = Kind.SMALL_BALL:
	set(value):
		kind = value
		_refresh()

## 黑白两版（默认白，和现有的 小玉 / 中玉 场景一致）
@export var variant: Variant = Variant.WHITE:
	set(value):
		variant = value
		_refresh()

## 判定圈相对贴图的额外偏移，叠在弹型自带的偏移上（比如火弹的判定要往上挪 4px，
## 对齐看得见的火球）。默认 0，即只按弹型自带偏移。
@export var hitbox_offset: Vector2 = Vector2.ZERO:
	set(value):
		hitbox_offset = value
		if is_node_ready():
			_collision.position = value + kind_hitbox_offset(kind)

## 自转方向：1 = 弹型默认方向，-1 = 反向，0 = 不转（只影响弹型自带的那份自转）
@export var spin_dir: float = 1.0:
	set(value):
		spin_dir = value
		_update_process()

## 在弹型默认自转之上再叠加的自转（弧度/秒），负数反向。
## 大玉（PI*8）和星弹（小星弹 1 圈/秒、大星弹 0.5 圈/秒）本身就会转，这里是在那基础上再加。
@export var spin_speed: float = 0.0:
	set(value):
		spin_speed = value
		_update_process()



var _sprite: Sprite2D
var _collision: CollisionShape2D
# change_material() 设的材质覆盖；null = 按弹型 / 黑白版自动选
var _material_override: Material = null

# 当前贴图状态（多帧动画靠这几个字段切区域）
var _sheet := 1
var _cell := 16
var _height := 16
var _row_y := 0
var _base_x := 0
var _frame_count := 1
var _frame_fps := 8.0
var _frame := 0
var _frame_time := 0.0

static var _atlas_cache: Dictionary = {}
static var _shape_cache: Dictionary = {}
static var _big_ball_material: ShaderMaterial
static var _srgb_material: ShaderMaterial
static var _gray_material: ShaderMaterial
static var _silhouette_material: ShaderMaterial


# ── 生命周期 ──

func _init() -> void:
	# 和 touhou_bullet.tscn 的默认值保持一致：碰到自机就消失，
	# 否则子弹停在自机身上会每个物理帧反复结算伤害。
	# （场景里显式存了 can_destory，所以实例化 .tscn 时以场景值为准）
	hit_destory = true


func _ready() -> void:
	# 直接 TouhouBullet.new() 时没有子节点、碰撞层也是默认值，这里补齐，
	# 这样 new() 和实例化 touhou_bullet.tscn 两种用法都能直接用。
	if collision_layer == 1 and collision_mask == 1:
		collision_layer = 4
		collision_mask = 2
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite2D"
		add_child(_sprite)
	_collision = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _collision == null:
		_collision = CollisionShape2D.new()
		_collision.name = "CollisionShape2D"
		add_child(_collision)
	_refresh()
	# 放在最后：BaseBullet._ready() 会缓存 Sprite2D，new() 的补节点要先建好
	super._ready()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)


func _process(delta: float) -> void:
	if _sprite == null:
		return
	# 多帧动画（火弹那种），到点就换下一帧
	if _frame_count > 1:
		_frame_time += delta * _frame_fps
		var changed := false
		while _frame_time >= 1.0:
			_frame_time -= 1.0
			_frame = (_frame + 1) % _frame_count
			changed = true
		if changed:
			_apply_frame()
	var spin := _kind_spin(kind) * spin_dir + spin_speed
	if !is_zero_approx(spin):
		_sprite.rotate(spin * delta)


# ── 对外的便捷方法 ──

## 一次性把参数设好，返回自己，方便链式调用。
func setup(kind_value: Kind, variant_value: Variant = Variant.WHITE,
		pos: Vector2 = Vector2.ZERO, direction_value: Vector2 = Vector2.DOWN,
		speed_value: float = 300.0, type_value: Type = Type.NORMAL,
		damage_value: float = 2.0) -> TouhouBullet:
	kind = kind_value
	variant = variant_value
	position = pos
	type = type_value
	damage = damage_value
	return self


## 当前弹型的新圆判半径（像素）
func get_hitbox_radius() -> float:
	return kind_radius(kind)


static func kind_radius(value: Kind) -> float:
	var info: Dictionary = BULLETS.get(value, {})
	return float(info.get("radius", 2.0))


static func kind_name(value: Kind) -> String:
	return KIND_NAMES.get(value, "?")


## 弹型用到的贴图区域（黑白两版各一个），主要给工具 / 调试用。
static func get_regions(value: Kind) -> Dictionary:
	var info: Dictionary = BULLETS.get(value, {})
	var cell: int = int(info.get("cell", 16))
	var height: int = int(info.get("height", cell))
	return {
		"sheet": int(info.get("sheet", 1)),
		"black": Rect2(int(info.get("x_black", 0)), int(info.get("y", 0)), cell, height),
		"white": Rect2(int(info.get("x_white", 256 - cell)), int(info.get("y", 0)), cell, height),
	}


## 换这颗子弹贴图（Sprite2D）的材质。
##   传 Material：一直用它（之后改 kind / variant 也不会被自动选的材质顶掉）
##   传 null（默认）：恢复成按弹型 / 黑白版自动选的那份
## 例：
##   b.change_material(TouhouBullet._get_big_ball_material())   # 换成大玉那种加法发光
##   b.change_material(my_shader_material)                      # 自己的 ShaderMaterial
##   b.change_material(null)                                    # 恢复自动
## 在 add_child 之前调用也行（会先记下来，进树时用）。
func change_material(material: Material = null) -> void:
	_material_override = material
	if !is_node_ready() or _sprite == null:
		return
	if material != null:
		_sprite.material = material
	else:
		_sprite.material = material_for(kind, variant)


# ── 贴图 / 判定 ──

func _refresh() -> void:
	if !is_node_ready():
		return
	if _sprite == null or _collision == null:
		push_warning("TouhouBullet 需要 Sprite2D / CollisionShape2D 子节点，请用 touhou_bullet.tscn")
		return
	var info: Dictionary = BULLETS.get(kind, BULLETS[Kind.SMALL_BALL])
	_cell = int(info["cell"])
	_height = int(info.get("height", _cell))
	_row_y = int(info["y"])
	_sheet = int(info["sheet"])
	if variant == Variant.BLACK:
		_base_x = int(info.get("x_black", 0))
	else:
		_base_x = int(info.get("x_white", 256 - _cell))
	_frame_count = maxi(1, int(info.get("frames", 1)))
	_frame_fps = float(info.get("fps", 8.0))
	_frame = 0
	_frame_time = 0.0

	_apply_frame()
	_sprite.material = _material_override if _material_override != null else material_for(kind, variant)

	_collision.shape = _circle(float(info["radius"]))
	_collision.position = hitbox_offset + kind_hitbox_offset(kind)

	_update_process()


## 弹型自带的判定偏移（贴图像素），没写就是 Vector2.ZERO（居中）
static func kind_hitbox_offset(value: Kind) -> Vector2:
	var info: Dictionary = BULLETS.get(value, {})
	return Vector2(info.get("hitbox_offset", Vector2.ZERO))


## 按当前帧号刷新贴图区域（多帧动画就是横向排开，第 i 帧在 x + i*cell）
func _apply_frame() -> void:
	_sprite.texture = _atlas(_sheet, _base_x + _frame * _cell, _row_y, _cell, _height)


func _update_process() -> void:
	var spinning := !is_zero_approx(_kind_spin(kind) * spin_dir + spin_speed)
	set_process(_frame_count > 1 or spinning)


## 弹型自带的默认自转速度（弧度/秒），没写就是 0（不转）
static func _kind_spin(value: Kind) -> float:
	var info: Dictionary = BULLETS.get(value, {})
	return float(info.get("spin", 0.0))


static func _atlas(sheet: int, x: int, y: int, w: int, h: int) -> AtlasTexture:
	var key := "%d:%d:%d:%d:%d" % [sheet, x, y, w, h]
	if !_atlas_cache.has(key):
		var texture := AtlasTexture.new()
		match sheet:
			2: texture.atlas = SHEET2
			3: texture.atlas = SHEET3
			_: texture.atlas = SHEET1
		texture.region = Rect2(x, y, w, h)
		_atlas_cache[key] = texture
	return _atlas_cache[key]


## 同一半径的 CircleShape2D 只建一次，子弹多了也不会一直 new 形状资源。
## （形状只是被读，不会改，所以可以共用）
static func _circle(radius: float) -> CircleShape2D:
	var key := str(radius)
	if !_shape_cache.has(key):
		var circle := CircleShape2D.new()
		circle.radius = radius
		_shape_cache[key] = circle
	return _shape_cache[key]


## 按弹型配置选材质：大玉 = 加法去色，只有彩色素材的弹型（火弹）= 黑版去色 / 白版压成
## 白色剪影，其余 = 普通（只做 alpha 补偿）。
## 节点版和批量版共用这一份选择（批量版不用再抄一遍“哪些弹型用加法材质”）。
static func material_for(kind_value: Kind, variant_value: Variant) -> ShaderMaterial:
	var info: Dictionary = BULLETS.get(kind_value, BULLETS[Kind.SMALL_BALL])
	if info.get("shader", false):
		return _get_big_ball_material()
	if info.get("gray", false):
		return _get_silhouette_material() if variant_value == Variant.WHITE else _get_gray_material()
	return _get_srgb_material()


## 普通弹型的贴图材质：只做 alpha 补偿（blend_mix），颜色原样保留。
## 和 SrgbFade / additive_gray 的 srgb_compensate 是同一套换算。
static func _get_srgb_material() -> ShaderMaterial:
	if _srgb_material == null:
		_srgb_material = ShaderMaterial.new()
		_srgb_material.shader = SRGB_ALPHA
		_srgb_material.set_shader_parameter("srgb_compensate", true)
	return _srgb_material


## 素材只有彩色版时（bullet3 的火弹动画）黑版用的去色材质，别的和普通材质一样。
static func _get_gray_material() -> ShaderMaterial:
	if _gray_material == null:
		_gray_material = ShaderMaterial.new()
		_gray_material.shader = SRGB_ALPHA
		_gray_material.set_shader_parameter("srgb_compensate", true)
		_gray_material.set_shader_parameter("gray_amount", 1.0)
	return _gray_material


## 白版用的白色剪影材质：颜色统一压成白色，形状/透明度和别的弹型的白版一致。
static func _get_silhouette_material() -> ShaderMaterial:
	if _silhouette_material == null:
		_silhouette_material = ShaderMaterial.new()
		_silhouette_material.shader = SRGB_ALPHA
		_silhouette_material.set_shader_parameter("srgb_compensate", true)
		_silhouette_material.set_shader_parameter("color_amount", 1.0)
		_silhouette_material.set_shader_parameter("target_color", Color(1, 1, 1, 1))
	return _silhouette_material


## 大玉去色用的加法材质：贴图先去色成灰白（gray_amount=1），
## 想要别的颜色就 set modulate（additive_gray 里 modulate 的颜色是去色之后才乘的，
## 所以 modulate = Color(0,1,1) 就是青色大玉，不会被去色吃掉）。
static func _get_big_ball_material() -> ShaderMaterial:
	if _big_ball_material == null:
		var material := ShaderMaterial.new()
		material.shader = ADDITIVE_GRAY
		material.set_shader_parameter("gray_amount", 1.0)
		material.set_shader_parameter("perceptual_luma", true)
		material.set_shader_parameter("target_color", Color(1, 1, 1, 1))
		material.set_shader_parameter("color_amount", 0.0)
		material.set_shader_parameter("brightness", 1.0)
		material.set_shader_parameter("alpha_scale", 1.0)
		material.set_shader_parameter("luma_weight", 0.0)
		# 大玉的 alpha 是当亮度用的，HDR 2D 下要走 srgb 补偿
		material.set_shader_parameter("srgb_compensate", true)
		material.set_shader_parameter("alpha_compensate", true)
		_big_ball_material = material
	return _big_ball_material


# ── 销毁 ──

## 和 大玉.gd / 中玉.gd 的消失动画一致：大玉缩没，其它弹先放大再淡出。
func destroy_animate() -> void:
	if _sprite == null:
		return
	var tween := create_tween()
	if kind == Kind.BIG_BALL:
		tween.tween_property(_sprite, "scale", Vector2.ZERO, 0.2)
		await BattleClock.wait_seconds(0.2)
	else:
		tween.tween_property(_sprite, "scale", Vector2(2, 2), 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_sprite, "modulate:a", 0.0, 0.15).from(0.5)
		await BattleClock.wait_seconds(0.15)
