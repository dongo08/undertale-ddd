extends Area2D
class_name SoulBullet
@export var soul:Soul
@export var speed:float=300
@export var direction:Vector2=Vector2.UP
@export var sprite: Sprite2D
@export var snd_hit1: AudioStreamPlayer
var avaliable:bool=true
func _ready() -> void:
	hide()
	disable()
func spawn_bullet(pos:Vector2,dir:Vector2):
	position=pos
	direction=dir.normalized()
	show()
	avaliable=false
	monitorable=true
	monitoring=true

func _physics_process(delta: float) -> void:
	if in_visual(global_position) and !avaliable:
		
		position+=speed*direction*delta
	else:
		disable()
		hide()
		
func disable():
	avaliable=true
	set_deferred("monitorable",false)
	set_deferred("monitoring",false)

func in_visual(pos:Vector2):
	return Rect2(pos,sprite.get_rect().size).intersects(get_tree().root.get_visible_rect())
