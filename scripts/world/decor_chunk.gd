class_name DecorChunk
extends Node2D
## Small ground details of one 512 px chunk (grass, flowers, pebbles...). Purely visual:
## no collision, no network. Positions come from the seed and the chunk, so every peer sees the same.

const TABLE := {
	MapGen.ARID: {"herbe_seche": 0.04, "cailloux": 0.022, "os": 0.003, "brindilles": 0.01},
	MapGen.FOREST: {"herbe1": 0.05, "herbe2": 0.04, "mousse": 0.02, "feuilles": 0.015, "champignons": 0.007,
		"fleurs_violettes": 0.008, "brindilles": 0.008},
	MapGen.BANKS: {"roseaux": 0.04, "herbe2": 0.035, "cailloux": 0.015, "fleurs_jaunes": 0.01},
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
	position = Vector2(origin)
	return self


func _draw() -> void:
	for it in _items:
		draw_texture(it[0], it[1])



class _Layer:
	extends Node2D
	var items: Array = []

	func _draw() -> void:
		for it in items:
			draw_texture(it[0], it[1])
