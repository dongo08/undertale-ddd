extends Level0EnemyTurnManager

var count:int=64
var t_a:float=TAU
var a:float=0
var d=500
# Called when the node enters the scene tree for the first time.
func start():
	enter_green_soul()
	#await wait(1)
	for i in range(count):
		spawn()
		await wait(0.15)
	await wait(3.5)
	end()

func spawn():
	var b=spawn_touhou_bullet(TouhouBullet.Kind.SQUAMA,1,Vector2(320,240)+Vector2.LEFT.rotated(-a)*500,Vector2.LEFT.rotated(-a-PI),150)
	b.autofree=false
	a+=t_a/count
	await wait(2)
	b.autofree=true
