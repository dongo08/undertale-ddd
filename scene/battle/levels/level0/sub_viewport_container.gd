extends SubViewport


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	get_tree().root.size_changed.connect(window_size_changed)
	await get_tree().process_frame
	window_size_changed()

func window_size_changed():
	size=get_tree().root.size
