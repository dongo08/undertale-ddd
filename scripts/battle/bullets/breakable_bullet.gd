extends BaseBullet
class_name BreakableBullet

signal hit()

func _ready() -> void:
	super._ready()
	area_entered.connect(_on_area_entered)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	super._physics_process(delta)


func _on_area_entered(area: Area2D) -> void:
	if area is SoulBullet:
		area.snd_hit1.play()
		area.disable()
		hit.emit()
		on_hit()

func on_hit():
	destroy()
