extends Level0EnemyTurnManager

const CENTER := Vector2(320, 360)
const ANGLE_DEG := 0
const OFFSETS: Array[float] = [-40.0, 0, 40.0]
const ALONG := 120.0
# Called when the node enters the scene tree for the first time.
func start():
	move_soul(Vector2(320,360))
	set_battleframe_polygon_trans([Vector2(200, 280), Vector2(440, 280), Vector2(440, 440), Vector2(200, 440)])
	enter_purple_soul(CENTER,ANGLE_DEG,OFFSETS,-ALONG,ALONG)
	await wait(1)
	for i in range(8):
		var b=spawn_touhou_bullet(TouhouBullet.Kind.SMALL_BALL,1,Vector2(CENTER.x+ALONG,CENTER.y+OFFSETS[0]),Vector2.LEFT,60)
		b.lifetime=4
		b=spawn_touhou_bullet(TouhouBullet.Kind.SMALL_BALL,1,Vector2(CENTER.x+ALONG,CENTER.y+OFFSETS[2]),Vector2.LEFT,60)
		b.lifetime=4
		b=spawn_touhou_bullet(TouhouBullet.Kind.SMALL_BALL,1,Vector2(CENTER.x-ALONG,CENTER.y+OFFSETS[1]),Vector2.RIGHT,80)
		b.lifetime=3
		await wait(1)
	await wait(2)
	end()
