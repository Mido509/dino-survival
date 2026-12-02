class_name BiomeMap
extends RefCounted
## Deterministic biome layout for one era map, from a seed and the era's JSON data.
## Host and clients build the same map from the same seed: only the seed is sent over the network.

var era_id := ""
var era := {}
var size := Vector2(1600, 1200)
var _noise := FastNoiseLite.new()
var _ids: Array[String] = []


func _init(p_era_id: String, world_seed: int) -> void:
	era_id = p_era_id
	var f := FileAccess.open("res://data/eras/%s.json" % era_id, FileAccess.READ)
	era = JSON.parse_string(f.get_as_text())
	size = Vector2(era["size"][0], era["size"][1])
	_noise.seed = world_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = float(era.get("noise_frequency", 0.004))
	_noise.fractal_octaves = 2
	for id in era["biomes"]:
		_ids.append(id)


func biome_ids() -> Array[String]:
	return _ids


func moisture(pos: Vector2) -> float:
	return _noise.get_noise_2d(pos.x, pos.y)


func biome_at(pos: Vector2) -> String:
	var m := moisture(pos)
	for id in _ids:
		var b: Dictionary = era["biomes"][id]
		if m >= float(b.get("moisture_min", -INF)) and m < float(b.get("moisture_max", INF)):
			return id
	return _ids[0]


func biome(id: String) -> Dictionary:
	return era["biomes"].get(id, {})


## Picks a key of a {key: weight} dictionary.
static func weighted_pick(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var r := rng.randf() * total
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			return k
	return weights.keys().back()


## Ground image: one pixel per cell, drawn scaled up. Slight checker for texture.
## One pixel per cell, R = biome index / 4 (for shaders/ground.gdshader).
func index_image(cell: int) -> Image:
	var w := int(size.x / cell)
	var h := int(size.y / cell)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var i := _ids.find(biome_at(Vector2(x * cell + cell / 2.0, y * cell + cell / 2.0)))
			img.set_pixel(x, y, Color(i / 4.0, 0, 0))
	return img


## Ground textures of this era (assets/decor/sol_<biome>.png), or [] if one is missing.
func ground_textures() -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for id in _ids:
		var path := "res://assets/decor/sol_%s.png" % id
		if not ResourceLoader.exists(path):
			return []
		out.append(load(path))
	return out


func ground_image(cell: int) -> Image:
	var w := int(size.x / cell)
	var h := int(size.y / cell)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var b := biome(biome_at(Vector2(x * cell + cell / 2.0, y * cell + cell / 2.0)))
			var c: Array = b["ground"] if (x + y) % 2 == 0 else b.get("ground_alt", b["ground"])
			img.set_pixel(x, y, Color(c[0], c[1], c[2]))
	return img
