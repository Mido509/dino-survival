class_name Waystone
extends StaticBody2D
## Passage stone at a key place of the map (villages, boss arena). Walking up to it switches it on;
## once on, F next to it (or the ship console) lets players travel between the stones and the ship.
## Same layout on every peer (it only depends on the map); the "on" state comes from the host.

const ACTIVATE_RANGE := 48.0
const USE_RANGE := 30.0

var id := ""
var label := ""
var active := false
var _t := 0.0
var _light: PointLight2D


func setup(p_id: String, p_label: String, pos: Vector2) -> Waystone:
	id = p_id
	label = p_label
	name = "Pierre_" + p_id
	position = pos.floor()
	return self


func _ready() -> void:
	collision_layer = 1
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(12, 6)
	cs.shape = r
	cs.position = Vector2(0, -3)
	add_child(cs)
	if DisplayServer.get_name() != "headless":
		_light = Ambience.make_light(Color(0.45, 0.85, 1.0), 70.0, 0.0, false)
		_light.position = Vector2(0, -14)
		add_child(_light)


func set_active(on: bool) -> void:
	active = on
	if _light:
		_light.set_meta("base", 0.7 if on else 0.0)   # the ambience scales it with the darkness
	queue_redraw()


func _process(delta: float) -> void:
	if active:
		_t += delta
		queue_redraw()


func _draw() -> void:
	# shadow, then a standing stone with a carved rune that glows once the stone is on
	draw_circle(Vector2(0, 0), 7.0, Color(0, 0, 0, 0.25))
	var body := PackedVector2Array([Vector2(-6, 0), Vector2(-7, -14), Vector2(-4, -24), Vector2(2, -26),
		Vector2(6, -20), Vector2(7, -8), Vector2(6, 0)])
	draw_colored_polygon(body, Color(0.42, 0.40, 0.38))
	draw_polyline(body + PackedVector2Array([body[0]]), Color(0.16, 0.15, 0.14), 1.0)
	draw_line(Vector2(-4, -22), Vector2(-5, -4), Color(0.55, 0.53, 0.5), 1.0)   # lit edge
	var glow := Color(0.45, 0.9, 1.0, 0.65 + 0.35 * sin(_t * 2.5)) if active else Color(0.2, 0.2, 0.22)
	for seg in [[Vector2(0, -20), Vector2(0, -8)], [Vector2(-3, -17), Vector2(3, -11)], [Vector2(3, -17), Vector2(-3, -11)]]:
		draw_line(seg[0], seg[1], glow, 1.0)
