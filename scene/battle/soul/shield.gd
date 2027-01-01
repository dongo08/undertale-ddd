extends Area2D
class_name SoulShield
@onready var spr_shield: AnimatedSprite2D = $SprShield0
@export var snd_bell: AudioStreamPlayer



func _on_area_entered(area: Area2D) -> void:
	if area.get("direction")!=null and area.get("is_shielded")==false:
		area.direction=-area.direction
		# NormalBullet 的线性速度是独立字段；盾牌反弹时也要把速度翻过来。
		var lv = area.get("linear_velocity")
		if lv != null:
			area.set("linear_velocity", -lv)
		area.is_shielded=true
		spr_shield.stop()
		spr_shield.play("shield")
		snd_bell.play()
