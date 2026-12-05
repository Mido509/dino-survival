class_name Structure
extends StaticBody2D
## Placed structure: crafting station, palisade segment or gate. Shared by the whole team, saved
## with its era. Walls sit on the edges of a 16 px grid; rot 0 = horizontal, 1 = vertical.
## Gates are on their own collision layer: wild dinos collide with it, players and tamed dinos don't.

const GRID := 16
const LAYER_GATE := 4

var kind := ""
var rot := 0
var def := {}
## Work post: produced items waiting to be collected, fractions in progress, number of workers.
var stock := {}
var progress := {}
var workers := 0
## Outpost: own small force field. Energy reserve (charcoal) and mode (ForceField.ACTIVE / STANDBY / REST),
## simulated by the host and sent to every peer. Its chest uses `stock`.
var energy := 0.0
var field_mode := 2


func is_outpost() -> bool:
	return bool(def.get("outpost", false))


static func outpost_cfg() -> Dictionary:
	var f := FileAccess.open("res://data/ship.json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text()).get("outpost", {}) if f else {}


static var _ocfg := {}


static func ocfg() -> Dictionary:
	if _ocfg.is_empty():
		_ocfg = outpost_cfg()
	return _ocfg


## Outpost field: on while it has energy and someone (player or working dino) is around.
func field_up() -> bool:
	return is_outpost() and energy > 0.0 and field_mode != 2


func field_radius() -> float:
	return float(ocfg().get("field_radius", 150)) if field_up() else 0.0


func setup(node_name: String, k: String, r: int = 0) -> Structure:
	name = node_name
	kind = k
	rot = r
	return self


func _ready() -> void:
	add_to_group("structures")
	def = GameData.structures()[kind]
	collision_layer = LAYER_GATE if is_gate() else 1
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = size()
	cs.shape = rs
	add_child(cs)
	if is_wall():
		add_to_group("walls")
	if def.has("light") and DisplayServer.get_name() != "headless":
		var l := Ambience.make_light(Color(1.0, 0.65, 0.35), float(def["light"]), 0.9, true)
		l.position = Vector2(0, -4)
		add_child(l)


func is_wall() -> bool:
	return bool(def.get("wall", false))


func is_gate() -> bool:
	return bool(def.get("gate", false))


func size() -> Vector2:
	var s := Vector2(def["size"][0], def["size"][1])
	return Vector2(s.y, s.x) if rot == 1 else s


func is_post() -> bool:
	return bool(def.get("work", false))


func station_range() -> float:
	return float(def.get("range", 40))


## Grid edge this wall occupies: [cell_x, cell_y, rot] (see Enclosure).
func edge() -> Vector3i:
	if rot == 0:
		return Vector3i(floori((position.x - GRID / 2.0) / GRID), roundi(position.y / GRID), 0)
	return Vector3i(roundi(position.x / GRID), floori((position.y - GRID / 2.0) / GRID), 1)


## Where a wall goes when a player at `origin` aims along `facing`: perpendicular to the aim,
## on the nearest grid edge in front. Returns [position, rot].
static func wall_slot(origin: Vector2, facing: Vector2) -> Array:
	var target := origin + facing.normalized() * 14.0
	if absf(facing.x) > absf(facing.y):
		var cx := roundi(target.x / GRID)
		var cy := floori(target.y / GRID)
		return [Vector2(cx * GRID, cy * GRID + GRID / 2.0), 1]
	var cx2 := floori(target.x / GRID)
	var cy2 := roundi(target.y / GRID)
	return [Vector2(cx2 * GRID + GRID / 2.0, cy2 * GRID), 0]


func _draw() -> void:
	if def.is_empty():
		return
	var sz := size()
	var c: Array = def["color"]
	var col := Color(c[0], c[1], c[2])
	draw_rect(Rect2(-sz / 2.0, sz), col)
	draw_rect(Rect2(-sz / 2.0, sz), Color.BLACK, false, 1.0)
	if is_gate():
		draw_line(-sz / 2.0, sz / 2.0, Color(0.3, 0.2, 0.1), 1.0)
	elif is_wall():
		for i in 4:   # stakes
			var p := Vector2(-sz.x / 2.0 + 2 + i * 4, 0) if rot == 0 else Vector2(0, -sz.y / 2.0 + 2 + i * 4)
			draw_circle(p, 1.0, col.darkened(0.35))
	elif kind == "etabli":
		draw_line(Vector2(-sz.x / 2 + 2, -1), Vector2(sz.x / 2 - 2, -1), col.darkened(0.4), 1.0)
		draw_rect(Rect2(2, -sz.y / 2 - 3, 4, 3), Color(0.6, 0.6, 0.6))
	elif kind == "alchimie":
		draw_circle(Vector2(0, -1), 3.5, Color(0.25, 0.6, 0.4))
		draw_circle(Vector2(0, -1), 3.5, Color.BLACK, false, 1.0)
	elif is_post():
		draw_rect(Rect2(-sz.x / 2 + 2, -sz.y / 2 - 4, 3, 5), Color(0.4, 0.3, 0.2))
		draw_rect(Rect2(sz.x / 2 - 5, -sz.y / 2 - 4, 3, 5), Color(0.4, 0.3, 0.2))
		draw_line(Vector2(-sz.x / 2 + 2, -sz.y / 2 - 4), Vector2(sz.x / 2 - 2, -sz.y / 2 - 4), Color(0.7, 0.6, 0.3), 1.0)
		if WorkRules.stock_total(stock) > 0:
			draw_circle(Vector2(0, -sz.y / 2 - 8), 2.0, Color(1.0, 0.85, 0.3))
	elif is_outpost():
		var br := float(def.get("build_radius", 0))
		if br > 0.0:
			draw_arc(Vector2.ZERO, br, 0, TAU, 96, Color(1.0, 0.9, 0.5, 0.18), 1.0)
		if field_up():
			draw_circle(Vector2.ZERO, field_radius(), Color(0.5, 0.8, 1.0, 0.07))
			draw_arc(Vector2.ZERO, field_radius(), 0, TAU, 64, Color(0.6, 0.85, 1.0, 0.45), 1.0)
		# beacon mast with a light, and the passage rune on its base
		draw_rect(Rect2(-1.5, -sz.y / 2 - 10, 3, 10), Color(0.4, 0.42, 0.45))
		draw_circle(Vector2(0, -sz.y / 2 - 11), 2.5, Color(0.45, 0.9, 1.0) if energy > 0.0 else Color(0.35, 0.35, 0.4))
		draw_line(Vector2(0, -4), Vector2(0, 4), Color(0.45, 0.9, 1.0, 0.8), 1.0)
		draw_line(Vector2(-3, -2), Vector2(3, 2), Color(0.45, 0.9, 1.0, 0.8), 1.0)
		draw_line(Vector2(3, -2), Vector2(-3, 2), Color(0.45, 0.9, 1.0, 0.8), 1.0)
	elif kind == "feu_camp":
		for i in 5:   # ring of stones around the embers
			var a := TAU * i / 5.0
			draw_circle(Vector2(cos(a) * 4.5, sin(a) * 3.5), 1.4, Color(0.55, 0.55, 0.55))
		draw_circle(Vector2(0, -1), 2.5, Color(1.0, 0.45, 0.1))
		draw_circle(Vector2(0, -2), 1.2, Color(1.0, 0.85, 0.3))
	elif kind == "four":
		draw_circle(Vector2(0, 1), 3.0, Color(1.0, 0.5, 0.15))
