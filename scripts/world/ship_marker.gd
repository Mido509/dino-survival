class_name ShipMarker
extends Node2D
## Placeholder drawing of the crashed ship and its safe zone.


func _draw() -> void:
	draw_circle(Vector2.ZERO, 90.0, Color(1, 1, 1, 0.06))
	draw_arc(Vector2.ZERO, 90.0, 0, TAU, 48, Color(1, 1, 1, 0.25), 1.0)
	draw_rect(Rect2(-14, -8, 28, 16), Color(0.75, 0.78, 0.82))
	draw_rect(Rect2(-14, -8, 28, 16), Color.BLACK, false, 1.0)
	draw_rect(Rect2(-4, -12, 8, 4), Color(0.4, 0.7, 0.9))
