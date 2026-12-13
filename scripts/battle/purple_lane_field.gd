extends Node2D
class_name PurpleLaneField

## Draws one set of parallel purple strings, clipped to the battle frame.
## Reusable by later levels. The easiest entry point is:
##
##   master.enter_purple_soul(center, angle_deg, offsets, -along, along)
##
## which creates this node and switches the soul to PURPLE in one call.
## You can also use it directly:
##
##   var lanes := PurpleLaneField.new()
##   add_child(lanes)
##   lanes.setup(center, angle_deg, [-30.0, 0.0, 30.0],
##       battle_frame_border.collision.polygon)
##
## The visual is deliberately separate from Soul: the Soul owns movement, this
## node only draws strings. Bullets added after this node draw on top.

var center := Vector2.ZERO
var angle_deg := 0.0
var offsets: Array[float] = []
var polygon := PackedVector2Array()
var line_color := Color(0.72, 0.30, 0.95, 0.95)
var line_width := 2.0
var glow_width := 6.0


func setup(line_center: Vector2, line_angle_deg: float, lane_offsets: Array[float],
		frame_polygon: PackedVector2Array, color: Color = Color(0.72, 0.30, 0.95, 0.95)) -> void:
	center = line_center
	angle_deg = line_angle_deg
	offsets = lane_offsets.duplicate()
	polygon = frame_polygon
	line_color = color
	z_index = 1
	queue_redraw()


func set_polygon(frame_polygon: PackedVector2Array) -> void:
	polygon = frame_polygon
	queue_redraw()


func _draw() -> void:
	if polygon.size() < 3 or offsets.is_empty():
		return
	var dir := Vector2.RIGHT.rotated(deg_to_rad(angle_deg))
	# Left normal: for angle 0 this points down, so offset -30 is the upper
	# string. This matches Soul._purple_lane_origin().
	var normal := Vector2(-dir.y, dir.x)
	for offset in offsets:
		var origin := center + normal * offset
		var pieces := Geometry2D.intersect_polyline_with_polygon(
			PackedVector2Array([origin - dir * 1000.0, origin + dir * 1000.0]),
			polygon)
		for piece in pieces:
			draw_polyline(piece, Color(line_color, 0.16), glow_width, true)
			draw_polyline(piece, line_color, line_width, true)
