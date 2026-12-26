extends Node3D
@onready var mesh_instance_3d: MeshInstance3D = $MeshInstance3D
@export var state:int=0
@export var amp:float=1
var r_progress:float=0
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	mesh_instance_3d.position.z+=delta*10
	if mesh_instance_3d.position.z>8:
		mesh_instance_3d.position.z-=8
	if state==1:
		r_progress+=delta*0.5
		$Camera3D.rotation.z=sin(r_progress)*0.1*amp
