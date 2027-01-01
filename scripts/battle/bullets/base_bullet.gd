extends Area2D
class_name BaseBullet

enum Type{
	NORMAL,
	BLUE,
	ORANGE,
	RED
}

@export var damage:float=2
@export var lifetime:float=16
@export var type:Type
@export var autofree:bool=true
@export var bomb_destory:bool=true
@export var hit_destory:bool=false
var is_shielded:bool=false
var manager: BaseEnemyTurnManager

var _sprite_cache:Sprite2D
var _rect_cache:Rect2
var _collision_cache:CollisionShape2D

func _ready() -> void:
	for i in get_children():
		if i is Sprite2D:
			_sprite_cache=i
		if i is CollisionShape2D:
			_collision_cache=i
	_rect_cache=get_visible_rect()
func _physics_process(delta: float) -> void:
	lifetime-=delta
	if lifetime<0:
		clear()
	if autofree:
		if _sprite_cache and !(Rect2(position+_sprite_cache.get_rect().position,_sprite_cache.get_rect().size)).intersects(_rect_cache):
			clear()

func disable_collision():
	if _collision_cache:
		_collision_cache.set_deferred("disabled",true)
		return
	for i in get_children():
		if i is CollisionShape2D:
			i.disabled=true
			

func destroy():
	disable_collision()
	set_physics_process(false)
	await destroy_animate()
	clear()
	
func destroy_animate():
	pass
	
	
func clear():
	if manager:
		manager.bullets.erase(self)
	queue_free()
	
func get_visible_rect()->Rect2:
	if manager:
		return manager.get_visible_rect()
	return Rect2(0,0,640,480)
