extends Node
const RAND_UPDATE = preload("uid://chkncv4h7lp48")

var fade_tween:Tween

## 当前难度，战斗里按它取每轮的弹幕脚本。
## 主菜单的 Difficulty 按钮以后改这里就行，现在默认普通。
var difficulty:EnemyRoundSet.Difficulty=EnemyRoundSet.Difficulty.NORMAL

var fade_layer:CanvasLayer
## 场景切换请求的代次号：连点 / 两处同时触发时，只有最新一次请求可以真正切场景。
var _scene_change_id: int = 0

#func _ready() -> void:
	#TranslationServer.set_locale("en")


func create_rand_update_effect(node:Node)->Node:
	var rand_update=RAND_UPDATE.instantiate()
	get_tree().root.add_child(rand_update)
	node.reparent(rand_update.screen_viewport)
	return node


func change_scene_to_packed(scene:PackedScene,fade_duration:float=2,fade_color:Color=Color.WHITE):
	if scene == null:
		push_warning("change_scene_to_packed: 场景为空，已忽略")
		return
	_scene_change_id += 1
	var my_id := _scene_change_id
	if fade_layer and is_instance_valid(fade_layer):
		fade_layer.queue_free()
	fade_layer=CanvasLayer.new()
	fade_layer.layer=100
	var fade:=ColorRect.new()
	fade.size=Vector2(10000,10000)
	fade.color=fade_color
	get_tree().root.add_child(fade_layer)
	fade_layer.add_child(fade)
	if fade_tween and fade_tween.is_running():
		fade_tween.kill()
	fade_tween=create_tween()
	fade_tween.tween_property(fade,"modulate:a",1,fade_duration/2).from(0)
	# 切场景这一步按物理帧等：放在 tween 回调里的话，落在哪一 tick 不确定，
	# 跨场景的战斗回放就会错开（淡入淡出本身仍然交给 tween 做画面）
	_switch_after_fade(scene,fade,fade_duration,my_id)


func _switch_after_fade(scene:PackedScene,fade:ColorRect,fade_duration:float,my_id:int) -> void:
	if !is_zero_approx(fade_duration) :
		await BattleClock.wait_seconds(fade_duration/2.0)
		if my_id != _scene_change_id:
			return                 # 已经有更新的切换请求了，这一次作废
	print("changing scene -> %s" %scene.resource_path)
	get_tree().change_scene_to_packed(scene)
	fade_tween=create_tween()
	fade_tween.tween_property(fade,"modulate:a",0,fade_duration/2)
	if !is_zero_approx(fade_duration) :
		await BattleClock.wait_seconds(fade_duration/2.0)
		if my_id != _scene_change_id:
			return                 # 新的请求已经接管 fade_layer，别把它的黑幕释放掉
	if is_instance_valid(fade_layer):
		fade_layer.queue_free()
	
