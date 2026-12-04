class_name MapView
extends Control
## Map screen [M]: the drawn map of the era, the fog where nobody has been yet ("explored"
## mode), and markers: ship, villages, passage stones, boss arena, players.

var world: Node
var _map_tex: ImageTexture
var _fog_tex: ImageTexture
var _fog_dirty := true
var _map_for: Object   # the BiomeMap the texture was made from


func fog_changed() -> void:
	_fog_dirty = true


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


## Area of the screen the map is drawn in (whole map, aspect kept, small margin).
func _map_rect() -> Rect2:
	var ws: Vector2 = world.world_size
	var avail := size - Vector2(16, 30)
	var k := minf(avail.x / ws.x, avail.y / ws.y)
	var s := ws * k
	return Rect2((size - s) / 2.0 + Vector2(0, 6), s)


func _to_screen(r: Rect2, p: Vector2) -> Vector2:
	return r.position + p / world.world_size * r.size


func _draw() -> void:
	if world == null or world.biomes == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.04, 0.92))
	var r := _map_rect()
	if world.biomes.gen:
		if _map_for != world.biomes or _map_tex == null:
			_map_tex = ImageTexture.create_from_image(world.biomes.map_image())
			_map_for = world.biomes
			_fog_dirty = true
		draw_texture_rect(_map_tex, r, false)
	else:
		draw_rect(r, Color(0.35, 0.45, 0.28))   # classic test maps: no drawn map
	var fog: bool = world.map_mode == "explored" and world.exploration != null
	if fog:
		if _fog_dirty or _fog_tex == null:
			_fog_tex = ImageTexture.create_from_image(world.exploration.fog_image())
			_fog_dirty = false
		draw_texture_rect(_fog_tex, r, false)
	draw_rect(r, Color(0.7, 0.6, 0.4), false, 1.0)
	var seen := func(p: Vector2) -> bool:
		return not fog or world.exploration.is_explored(p)
	# places
	_marker(r, world.ship_position(), Color(0.85, 0.95, 1.0), "Vaisseau", 3.0)
	var g: MapGen = world.biomes.gen
	if g:
		for st in g.settlements:
			var at: Vector2 = g.world_of(st["cell"])
			if seen.call(at):
				_marker(r, at, Color(1.0, 0.8, 0.4), String(world.peoples()[st["people"]]["name"]), 2.5)
		for poi in g.pois:
			if poi["kind"] == "arene_boss" and seen.call(g.world_of(poi["cell"])):
				_marker(r, g.world_of(poi["cell"]), Color(0.9, 0.25, 0.2), "Arène", 2.5)
	if world._waystones:
		for w in world._waystones.get_children():
			if (w as Waystone).active:
				var p := _to_screen(r, (w as Node2D).position)
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(0.45, 0.9, 1.0))
	# players (always shown: the group knows where its own members are)
	var me: Node = world.local_player()
	for pl in world.players_root.get_children():
		var player := pl as Player
		var col: Color = Player.PEER_COLORS[0] if player.peer_id == 1 else Player.PEER_COLORS[1 + player.peer_id % 3]
		var p := _to_screen(r, player.position)
		var rad := 3.5 if player == me else 2.5
		draw_circle(p, rad + 1.0, Color.BLACK)
		draw_circle(p, rad, col)
	var font := get_theme_default_font()
	var help := "[%s] fermer" % Controls.key_name("ui_map")
	if fog:
		help += "   Exploré : %s %%" % String.num(100.0 * world.exploration.count() / maxf(1.0, world.exploration.explored.size()), 1).replace(".", ",")
	draw_string(font, Vector2(r.position.x, size.y - 6), help, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.9, 0.85, 0.7))


func _marker(r: Rect2, at: Vector2, col: Color, label: String, rad: float) -> void:
	var p := _to_screen(r, at)
	draw_circle(p, rad + 1.0, Color.BLACK)
	draw_circle(p, rad, col)
	draw_string(get_theme_default_font(), p + Vector2(rad + 2, 3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
