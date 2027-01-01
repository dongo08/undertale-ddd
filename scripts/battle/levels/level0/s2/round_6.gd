extends Level0EnemyTurnManager
const BAGUA = preload("uid://dcibox7e4ar5h")

var count:int=64
var t_a:float=TAU
var a:float=0
var d=500
var hit_count:int=0
# Called when the node enters the scene tree for the first time.
func start():
	set_battleframe_polygon_trans([Vector2(70, 300), Vector2(570, 300), Vector2(570, 420), Vector2(70, 420)])
	await wait(0)
	move_soul(Vector2(320,360))
	set_soul_mode(Soul.Type.YELLOW)
	create_build_up_fx(BULLET_CENTER)
	play_sound(MUS_SFX_SPELLCAST)
	await wait(1)
	change_expression("ATTACK2")
	create_explode_effect(BULLET_CENTER,Vector2.ONE*0.5)
	play_sound(SE_ENEP_02,0,-12)
	for i in range(6):
		spawn(i)


func spawn(kind:int):
	var b=spawn_bullet_packed(BAGUA)
	b.position=BULLET_CENTER
	var pos:Vector2
	b.kind=kind
	match kind:
		0:pos=Vector2(80,120)
		1:pos=Vector2(160,150)
		2:pos=Vector2(240,120)
		3:pos=Vector2(400,120)
		4:pos=Vector2(480,150)
		5:pos=Vector2(560,120)
	var tween=create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(b,"position",pos,1)
	await wait(1.2)
	b.f2=true
	b.hit.connect(_on_hit)
	
func _on_hit():
	hit_count+=1
	if hit_count==6:
		clear_batched_bullets(true)
		await wait(1)
		end()
