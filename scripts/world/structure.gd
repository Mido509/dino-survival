class_name Structure
extends StaticBody2D
## Placed structure (crafting station). Shared by the whole team, saved with the world.

var kind := ""
var def := {}


func setup(node_name: String, k: String) -> Structure:
	name = node_name
	kind = k
	return self


func _ready() -> void:
	add_to_group("structures")
	def = GameData.structures()[kind]
	collision_layer = 1
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(def["size"][0], def["size"][1])
	cs.shape = rs
	add_child(cs)


func station_range() -> float:
	return float(def.get("range", 40))


func _draw() -> void:
	if def.is_empty():
		return
	var sz := Vector2(def["size"][0], def["size"][1])
	var c: Array = def["color"]
	var col := Color(c[0], c[1], c[2])
	draw_rect(Rect2(-sz / 2.0, sz), col)
	draw_rect(Rect2(-sz / 2.0, sz), Color.BLACK, false, 1.0)
	if kind == "etabli":
		draw_line(Vector2(-sz.x / 2 + 2, -1), Vector2(sz.x / 2 - 2, -1), col.darkened(0.4), 1.0)
		draw_rect(Rect2(2, -sz.y / 2 - 3, 4, 3), Color(0.6, 0.6, 0.6))
	else:
		draw_circle(Vector2(0, -1), 3.5, Color(0.25, 0.6, 0.4))
		draw_circle(Vector2(0, -1), 3.5, Color.BLACK, false, 1.0)
