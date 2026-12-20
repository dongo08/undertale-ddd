extends Level0EnemyTurnManager

@export var count:int=13
@export var spread:float=3
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,360))
	set_soul_mode(Soul.Type.BLUE)
	set_battleframe_polygon_trans([Vector2(200, 260), Vector2(440, 260), Vector2(440, 420), Vector2(200, 420)])
	await wait(1)
	for i in range(5):
		var bullet=spawn_touhou_bullet(TouhouBullet.Kind.SMALL_BALL,1,Vector2(200,390),Vector2.RIGHT,80)
		bullet.hit_destory=false
		bullet.scale=Vector2(0.5,6)
		await wait(2)
	await wait(3)
	end()
