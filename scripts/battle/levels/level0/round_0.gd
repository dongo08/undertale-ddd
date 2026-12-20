extends Level0EnemyTurnManager

@export var count:int=13
@export var spread:float=3
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,360))
	set_battleframe_polygon_trans([Vector2(200, 260), Vector2(440, 260), Vector2(440, 440), Vector2(200, 440)])
	await wait(1)
	for i in range(5):
		spawn_bullet()
		await wait(1)
	await wait(2)
	end()

func spawn_bullet():
	var dir=direction_to_soul(Vector2(320,160))
	for i in range(count):
		var angle = dir.rotated((i - (count - 1) / 2.0) * spread / float(count - 1))
		spawn_touhou_bullet(TouhouBullet.Kind.POINT,1,Vector2(320,120), angle, 200)
		self_play_sound(SE_TAN_00)
