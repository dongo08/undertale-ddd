extends BaseEnemyTurnManager


func start():

	move_soul(Vector2(320,352))
	await set_battleframe_polygon_trans()
	var emit_pos=Vector2(320,50)
	for i in range(36):
		var dir=direction_to_soul(emit_pos)
		spawn_bullet_fan(emit_pos,dir,TAU,27,500)
		await BattleClock.wait_seconds(0.2)
	await BattleClock.wait_seconds(3)
	end()
