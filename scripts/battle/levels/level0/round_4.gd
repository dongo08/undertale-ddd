extends Level0EnemyTurnManager

var count:int=13
var spread:float=3
var distance:float=320
# Called when the node enters the scene tree for the first time.
func start():
	enter_green_soul()
	await wait(1)
	for i in range(4):
		for j in range(4):
			var bullet=spawn_touhou_bullet(TouhouBullet.Kind.POINT,1,BattleManager.SCREEN_CENTER+ Vector2.DOWN.rotated(-i*PI*0.5)*distance,-Vector2.DOWN.rotated(-i*PI*0.5),120)
			bullet.autofree=false
			await wait(0.5)
	await wait(3)
	end()
