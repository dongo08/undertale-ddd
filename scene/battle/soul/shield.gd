extends Area2D
class_name SoulShield
@onready var spr_shield: AnimatedSprite2D = $SprShield0
@export var snd_bell: AudioStreamPlayer



func _on_area_entered(area: Area2D) -> void:
	if area.get("direction")!=null and area.get("is_shielded")==false:
		area.direction=-area.direction
		area.is_shielded=true
		spr_shield.play("shield")
		snd_bell.play()
