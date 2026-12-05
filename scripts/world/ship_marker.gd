class_name ShipMarker
extends Node2D
## Placeholder drawing of the crashed ship and its force field (radius follows the field).

var radius := 70.0
## Build zone: drawn only while the local player carries a station to place.
var build_radius := 600.0
var show_build := false


func _draw() -> void:
	if show_build and build_radius > 0.0:
		draw_circle(Vector2.ZERO, build_radius, Color(1.0, 0.9, 0.5, 0.05))
		draw_arc(Vector2.ZERO, build_radius, 0, TAU, 128, Color(1.0, 0.9, 0.5, 0.5), 1.5)
	if radius > 0.0:
		draw_circle(Vector2.ZERO, radius, Color(0.5, 0.8, 1.0, 0.07))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(0.6, 0.85, 1.0, 0.45), 1.0)
	draw_rect(Rect2(-14, -8, 28, 16), Color(0.75, 0.78, 0.82))
	draw_rect(Rect2(-14, -8, 28, 16), Color.BLACK, false, 1.0)
	draw_rect(Rect2(-4, -12, 8, 4), Color(0.4, 0.7, 0.9) if radius > 0.0 else Color(0.3, 0.3, 0.3))
