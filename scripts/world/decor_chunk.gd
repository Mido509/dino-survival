class_name DecorChunk
extends Node2D
## Small ground details of one 512 px chunk (grass, flowers, pebbles...). Purely visual:
## no collision, no network. Positions come from the seed and the chunk, so every peer sees the same.

const TABLE := {
	MapGen.ARID: {"herbe_seche": 0.04, "cailloux": 0.022, "os": 0.003, "brindilles": 0.01},
	MapGen.FOREST: {"herbe1": 0.05, "herbe2": 0.04, "mousse": 0.02, "feuilles": 0.015, "champignons": 0.007,
		"fleurs_violettes": 0.008, "brindilles": 0.008},
	MapGen.BANKS: {"roseaux": 0.04, "herbe2": 0.035, "cailloux": 0.015, "fleurs_jaunes": 0.01},
	MapGen.BEACH: {"plage1": 0.008, "plage2": 0.008, "cailloux": 0.01, "herbe_seche": 0.006},
}
const STEP := 10

static var _tex := {}
var _items: Array = []   # [Texture2D, Vector2] that never move
var _layers := {}        # sway material -> _Layer drawing the plants that bend with it


static func tex(kind: String) -> Texture2D:
	if not _tex.has(kind):
		_tex[kind] = load("res://assets/decor/petits/%s.png" % kind)
	return _tex[kind]


func setup(gen: MapGen, world_seed: int, chunk: Vector2i, chunk_px: int, terrains := PackedByteArray()) -> DecorChunk:
	name = "Decor_%d_%d" % [chunk.x, chunk.y]
	z_index = -1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, chunk.x, chunk.y])
	var origin := chunk * chunk_px
	for y in range(0, chunk_px, STEP):
		for x in range(0, chunk_px, STEP):
			var p := Vector2(origin + Vector2i(x, y)) + Vector2(rng.randf() * STEP, rng.randf() * STEP)
			var c := Vector2i(p) / MapGen.CELL
			if not gen.inside(c):
				continue
			var i := gen.idx(c)
			if gen.river[i] != 0 or gen.cliff[i] != 0 or gen.path[i] == 1 \
					or (not terrains.is_empty() and terrains[i] == BiomeMap.T_SENTIER):
				rng.randf()
				continue
			var roll := rng.randf()
			var acc := 0.0
			for k in TABLE[gen.biome[i]]:
				acc += TABLE[gen.biome[i]][k]
				if roll < acc:
					var t := tex(k)
					var at := (p - Vector2(origin)).floor() - Vector2(floorf(t.get_width() / 2.0), t.get_height())
					var mat := Ambience.sway_material(k)
					if mat == null:
						_items.append([t, at])
					else:
						if not _layers.has(mat):
							var layer := _Layer.new()
							layer.material = mat
							_layers[mat] = layer
							add_child(layer)
						_layers[mat].items.append([t, at])
					break
	_cliff_decor(gen, world_seed, chunk, chunk_px)
	position = Vector2(origin)
	return self


## Life around the cliffs: scree and boulders at the foot of the faces, tufts on the rim. One roll per cell, seeded like the rest.
func _cliff_decor(gen: MapGen, world_seed: int, chunk: Vector2i, chunk_px: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, chunk.x, chunk.y, "falaises"])
	var origin := chunk * chunk_px
	var n := chunk_px / MapGen.CELL
	for cy in n:
		for cx in n:
			var c := chunk * n + Vector2i(cx, cy)
			var roll := rng.randf()
			var rx := rng.randf()
			var pick := rng.randi() % 2 + 1
			if not gen.inside(c) or not gen.inside(c + Vector2i(0, 1)) or not gen.inside(c - Vector2i(0, 1)):
				continue
			var i := gen.idx(c)
			var top := Vector2(c * MapGen.CELL - origin)
			var x := floorf(top.x + 4.0 + rx * 24.0)
			var above := gen.idx(c - Vector2i(0, 1))
			var below := gen.idx(c + Vector2i(0, 1))
			var wall := gen.cliff[i] == 1 and gen.level[below] < gen.level[i]
			if wall:
				if roll < 0.12:
					var t := tex("touffe_falaise%d" % pick)
					_put(t, Vector2(x - 16.0, top.y + 14.0 - t.get_height()))
			elif gen.cliff[i] == 0 and gen.river[i] == 0 and gen.path[i] != 1 \
					and gen.cliff[above] == 1 and gen.level[above] > gen.level[i]:
				if roll < 0.22:
					_put(tex("eboulis%d" % pick), Vector2(x - 16.0, top.y - 4.0))
				elif roll < 0.3:
					_put(tex("rocher_falaise%d" % pick), Vector2(x - 24.0, top.y - 14.0))


func _put(t: Texture2D, at: Vector2) -> void:
	_items.append([t, at])


func _draw() -> void:
	for it in _items:
		draw_texture(it[0], it[1])



class _Layer:
	extends Node2D
	var items: Array = []

	func _draw() -> void:
		for it in items:
			draw_texture(it[0], it[1])
