extends Level0EnemyTurnManager
const BREAKABLE_BULLET = preload("uid://3q8pkykrj24c")

@export var count:int=13
@export var spread:float=3
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,360))
	set_soul_mode(Soul.Type.YELLOW)
	set_battleframe_polygon_trans([Vector2(304, 260), Vector2(336, 260), Vector2(336, 440), Vector2(304, 440)])
	await wait(1)
	for i in range(5):
		spawn_bullet()
		await wait(1)
	await wait(2)
	end()

func spawn_bullet():
	var bullet=spawn_bullet_packed(BREAKABLE_BULLET) as BreakableNormalBullet
	bullet.position=Vector2(320,0)
	bullet.direction=Vector2.DOWN
	bullet.speed=150
