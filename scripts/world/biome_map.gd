class_name BiomeMap
extends RefCounted
## Deterministic biome layout for one era map, from a seed and the era's JSON data.
## Host and clients build the same map from the same seed: only the seed is sent over the network.

var era_id := ""
var era := {}
var size := Vector2(1600, 1200)
var _noise := FastNoiseLite.new()
var _ids: Array[String] = []
## Structured map (relief, river, paths), or null for the classic noise map.
var gen: MapGen = null
const GEN_BIOMES := ["plaine_aride", "foret_fougeres", "berges", "plage"]   # MapGen.ARID, FOREST, BANKS, BEACH
## Debug/tests: force the classic map even for structured eras (--map=classic).
static var force_classic := false
## Tests: structured map at a smaller size (--map=small), so they start in a few seconds.
static var size_override := Vector2i.ZERO


## `p_gen`: a structured map already made (loaded from the save, received from the host,
## or generated in a thread); without it the map is generated here.
func _init(p_era_id: String, world_seed: int, p_gen: MapGen = null) -> void:
	era_id = p_era_id
	var f := FileAccess.open("res://data/eras/%s.json" % era_id, FileAccess.READ)
	era = JSON.parse_string(f.get_as_text())
	size = Vector2(era["size"][0], era["size"][1])
	if size_override != Vector2i.ZERO:
		size = Vector2(size_override)
	_noise.seed = world_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = float(era.get("noise_frequency", 0.004))
	_noise.fractal_octaves = 2
	for id in era["biomes"]:
		_ids.append(id)
	if era.get("generator", "") == "structured" and not force_classic:
		gen = p_gen if p_gen else MapGen.new(world_seed, Vector2i(size))
		size = Vector2(gen.size)
	elif era.get("generator", "") == "structured":
		size = Vector2(1600, 1200)   # classic layout keeps the old size


func biome_ids() -> Array[String]:
	return _ids


func moisture(pos: Vector2) -> float:
	return _noise.get_noise_2d(pos.x, pos.y)


func biome_at(pos: Vector2) -> String:
	if gen:
		var c := (Vector2i(pos) / MapGen.CELL).clamp(Vector2i.ZERO, gen.cells - Vector2i.ONE)
		return GEN_BIOMES[gen.biome[gen.idx(c)]]
	var m := moisture(pos)
	for id in _ids:
		var b: Dictionary = era["biomes"][id]
		if m >= float(b.get("moisture_min", -INF)) and m < float(b.get("moisture_max", INF)):
			return id
	return _ids[0]


func ship_position() -> Vector2:
	return gen.world_of(gen.ship_cell) if gen else size / 2.0


## River, pond or ford water at this world position (structured maps; never on classic maps).
func is_water(pos: Vector2) -> bool:
	if gen == null:
		return false
	var c := Vector2i(pos) / MapGen.CELL
	return gen.inside(c) and gen.river[gen.idx(c)] in [1, 2, 3]


## Sea water at this world position.
func is_ocean(pos: Vector2) -> bool:
	if gen == null:
		return false
	var c := Vector2i(pos) / MapGen.CELL
	return gen.inside(c) and gen.river[gen.idx(c)] >= 4


## Can a dino or a player stand here? (water and cliffs are blocked)
func walkable_at(pos: Vector2) -> bool:
	if not gen:
		return true
	var c := Vector2i(pos) / MapGen.CELL
	return gen.inside(c) and gen.walkable(c)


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
## One pixel per cell, R = biome index / 8 (for shaders/ground.gdshader).
func index_image(cell: int) -> Image:
	var w := int(size.x / cell)
	var h := int(size.y / cell)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var i := _ids.find(biome_at(Vector2(x * cell + cell / 2.0, y * cell + cell / 2.0)))
			img.set_pixel(x, y, Color(i / 8.0, 0, 0))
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


## Structured map: R = terrain (0..2 biome, 3 water, 4 path, 5 cliff), G = level, one pixel per MapGen cell.
func terrain_image() -> Image:
	var key: String = "terrain"
	if not _memo.has(key):
		_memo[key] = _make_terrain_image()
	return _memo[key]


func _make_terrain_image() -> Image:
	# R = terrain (0..2 biome, 3 water, 4 ramp, 5 ford), G = level / 2,
	# B = cliff: 1 wall seen from the south (drop below it), 0.5 other cliff edge.
	var img := Image.create(gen.cells.x, gen.cells.y, false, Image.FORMAT_RGB8)
	for y in gen.cells.y:
		for x in gen.cells.x:
			var c := Vector2i(x, y)
			var i := gen.idx(c)
			var t := int(gen.biome[i]) if gen.biome[i] != MapGen.BEACH else MapGen.BANKS
			var wall := 0.0
			if gen.cliff[i] == 2:
				t = 4
			elif gen.cliff[i] == 1:
				var below := c + Vector2i(0, 1)
				wall = 1.0 if gen.inside(below) and gen.level[gen.idx(below)] < gen.level[i] else 0.5
			if gen.river[i] == 5:
				t = 6   # deep sea (water, darker)
			elif MapGen.is_deep(gen.river[i]) or gen.river[i] == 3:
				t = 3   # water (a bridge deck is drawn over it)
			elif gen.river[i] == 2:
				t = 5   # ford: shallow water
			img.set_pixel(x, y, Color(t / 8.0, gen.level[i] / 2.0, wall))
	return img


## Paths at 8 px: discs stamped along the smoothed trails (R = 1 on a path).
const TRAIL_PX := 8
func trail_image() -> Image:
	var key: String = "trail"
	if not _memo.has(key):
		_memo[key] = _make_trail_image()
	return _memo[key]


func _make_trail_image() -> Image:
	var w := int(size.x) / TRAIL_PX
	var h := int(size.y) / TRAIL_PX
	var img := Image.create(w, h, false, Image.FORMAT_L8)
	for line in gen.trails:
		for i in line.size() - 1:
			var a := line[i] / TRAIL_PX
			var b := line[i + 1] / TRAIL_PX
			var steps := maxi(1, int(a.distance_to(b) * 2.0))
			for k in steps + 1:
				var p := a.lerp(b, float(k) / steps)
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var q := Vector2i(p) + Vector2i(dx, dy)
						if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h:
							img.set_pixelv(q, Color.WHITE)
	return img


## Terrain names of the tile atlas, per cell (paths made 4-connected so they read as continuous).
const T_EAU := 0
const T_BERGES := 1
const T_SENTIER := 2
const T_TERRE := 3
const T_FORET := 4
const T_NAMES := ["eau", "berges", "sentier", "terre", "foret"]


## with_paths false: trails are left out (the ground shader draws them as smooth curves), ramps and fords stay.
func cell_terrains(with_paths := true) -> PackedByteArray:
	var t := PackedByteArray()
	t.resize(gen.cells.x * gen.cells.y)
	for y in gen.cells.y:
		for x in gen.cells.x:
			var i := gen.idx(Vector2i(x, y))
			var v: int = [T_TERRE, T_FORET, T_BERGES, T_SENTIER][gen.biome[i]]   # beach: sand
			if not with_paths and gen.river[i] == 3:
				v = T_EAU   # under a bridge
			elif not with_paths and gen.river[i] == 2:
				v = T_EAU   # ford: water in the atlas, the shader draws the shallow crossing along the trail
			elif (with_paths and gen.path[i] == 1) or gen.cliff[i] == 2 or gen.river[i] == 2:
				v = T_SENTIER
			elif MapGen.is_deep(gen.river[i]):
				v = T_EAU
			t[i] = v
	if not with_paths:
		return t
	# diagonal steps of a path get an extra cell, so the autotile draws a continuous trail
	var add: Array[int] = []
	for y in range(gen.cells.y - 1):
		for x in range(gen.cells.x - 1):
			var a := t[gen.idx(Vector2i(x, y))] == T_SENTIER
			var b := t[gen.idx(Vector2i(x + 1, y))] == T_SENTIER
			var c := t[gen.idx(Vector2i(x, y + 1))] == T_SENTIER
			var d := t[gen.idx(Vector2i(x + 1, y + 1))] == T_SENTIER
			if a and d and not b and not c:
				add.append(gen.idx(Vector2i(x + 1, y)))
			elif b and c and not a and not d:
				add.append(gen.idx(Vector2i(x, y)))
	for i in add:
		if t[i] != T_EAU and gen.cliff[i] == 0:
			t[i] = T_SENTIER
	return t


## Dual grid: one tile per cell corner, chosen from the 4 cells around it.
## Returns an RG8 image of (cells + 1): R = atlas column, G = atlas row (raw bytes).
## low_only: tiles that straddle a level change are built from the lowest cells only (the higher cells take the
## terrain of a low one), for the ground seen at the foot of a cliff.
func dual_tile_image(atlas: Dictionary, low_only := false) -> Image:
	var key: String = "dual%d" % int(low_only)
	if not _memo.has(key):
		_memo[key] = _make_dual_tile_image(atlas, low_only)
	return _memo[key]


func _make_dual_tile_image(atlas: Dictionary, low_only := false) -> Image:
	if _terrains_cache.is_empty():
		_terrains_cache = cell_terrains(false)
	var t := _terrains_cache
	var sets: Array = atlas["sets"]
	var masks: Dictionary = atlas["masks"]
	var rows := int(atlas["rows_per_set"])
	var w := gen.cells.x + 1
	var h := gen.cells.y + 1
	var cw := gen.cells.x
	var img := Image.create(w, h, false, Image.FORMAT_RG8)
	var data := PackedByteArray()
	data.resize(w * h * 2)
	var memo := {}   # 4 corner terrains (+ variant) -> [column, row]
	for y in h:
		var y0 := maxi(y - 1, 0)
		var y1 := mini(y, gen.cells.y - 1)
		for x in w:
			var x0 := maxi(x - 1, 0)
			var x1 := mini(x, cw - 1)
			var ids := [y0 * cw + x0, y0 * cw + x1, y1 * cw + x0, y1 * cw + x1]
			var cs := [t[ids[0]], t[ids[1]], t[ids[2]], t[ids[3]]]
			if low_only:
				var lv := []
				var minl := 9
				for k in 4:
					var l: int = -1 if gen.cliff[ids[k]] == 2 else gen.level[ids[k]]   # ramps keep their path
					lv.append(l)
					if l >= 0 and l < minl:
						minl = l
				var low_t: int = cs[lv.find(minl)] if minl < 9 else cs[0]
				for k in 4:
					if lv[k] > minl:
						cs[k] = low_t
			var variant := (x * 7 + y * 13)
			var key: int = cs[0] | (cs[1] << 3) | (cs[2] << 6) | (cs[3] << 9) | ((variant % 6) << 12)
			var tile: Array = memo.get(key, [])
			if tile.is_empty():
				tile = _dual_tile(cs, variant, sets, masks, rows)
				memo[key] = tile
			var o := (y * w + x) * 2
			data[o] = tile[0]
			data[o + 1] = tile[1]
	img.set_data(w, h, false, Image.FORMAT_RG8, data)
	return img


var _terrains_cache := PackedByteArray()
## Ground images already built (they take seconds on the big map, so the loading thread makes them).
var _memo := {}


## Builds every ground image ahead of time. Safe to call from a thread: images only, no nodes.
func prepare_ground() -> void:
	if gen == null:
		return
	map_image()
	terrain_image()
	trail_image()
	var atlas_json := "res://assets/tiles/%s_atlas.json" % era_id
	if FileAccess.file_exists(atlas_json):
		var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(atlas_json))
		dual_tile_image(atlas)
		dual_tile_image(atlas, true)


## Atlas tile (column, row) for 4 corner terrains.
func _dual_tile(cs: Array, variant: int, sets: Array, masks: Dictionary, rows: int) -> Array:
	var up: int = cs.max()
	var low: int = -1
	for v in cs:
		if v != up and v > low:
			low = v
	var key := ""
	var mask := ""
	if low == -1:
		# one terrain: a full tile from any set where it appears
		for k in sets:
			var parts: PackedStringArray = k.split("_")
			if parts[0] == T_NAMES[up]:
				key = k
				mask = "1111"
				break
			if parts[1] == T_NAMES[up]:
				key = k
				mask = "0000"
				break
	else:
		key = "%s_%s" % [T_NAMES[up], T_NAMES[low]]
		if not key in sets:
			key = "%s_berges" % T_NAMES[up]   # rare pairs fall back on banks
			if not key in sets:
				key = sets[0]
		for v in cs:
			mask += "1" if v == up else "0"
	var choices: Array = masks[mask]
	var pick: Array = choices[variant % choices.size()]
	return [int(pick[0]), sets.find(key) * rows + int(pick[1])]


## Structured map without shaders (headless, tests): flat colours.
## Drawn map for the map screen [M]: one pixel per cell, biomes, water, relief, cliffs, paths.
func map_image() -> Image:
	if not _memo.has("map"):
		_memo["map"] = _make_map_image()
	return _memo["map"]


func _make_map_image() -> Image:
	var base := [Color(0.72, 0.58, 0.40), Color(0.28, 0.42, 0.20), Color(0.42, 0.50, 0.32), Color(0.86, 0.78, 0.56)]
	var water := {1: Color(0.27, 0.50, 0.72), 2: Color(0.42, 0.62, 0.78), 3: Color(0.55, 0.40, 0.24),
		4: Color(0.24, 0.47, 0.70), 5: Color(0.11, 0.25, 0.44)}
	var path_col := Color(0.86, 0.76, 0.55)
	var n := gen.cells.x * gen.cells.y
	var data := PackedByteArray()
	data.resize(n * 3)
	for i in n:
		var c: Color
		var r := gen.river[i]
		if r != 0:
			c = water[r]
		elif gen.edge.size() == n and gen.edge[i] == 1:
			c = Color(0.13, 0.22, 0.12)
		elif gen.path[i] == 1:
			c = path_col
		else:
			c = base[gen.biome[i]]
			if gen.dense[i] == 1 and gen.clearing[i] == 0:
				c = c.darkened(0.25)
			c = c.lightened(0.07 * gen.level[i])
			if gen.cliff[i] == 1:
				c = c.darkened(0.45)
		data[i * 3] = int(c.r * 255.0)
		data[i * 3 + 1] = int(c.g * 255.0)
		data[i * 3 + 2] = int(c.b * 255.0)
	return Image.create_from_data(gen.cells.x, gen.cells.y, false, Image.FORMAT_RGB8, data)


func terrain_color_image() -> Image:
	var cols := [Color(0.62, 0.45, 0.33), Color(0.30, 0.40, 0.20), Color(0.42, 0.45, 0.38),
		Color(0.22, 0.42, 0.62), Color(0.78, 0.68, 0.48), Color(0.3, 0.25, 0.22), Color(0.1, 0.22, 0.38)]
	var src := terrain_image()
	var img := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGB8)
	for y in src.get_height():
		for x in src.get_width():
			img.set_pixel(x, y, cols[int(round(src.get_pixel(x, y).r * 8.0))])
	return img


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


## True when this era uses the structured generator (the long one, worth saving and threading).
static func is_structured(p_era_id: String) -> bool:
	if force_classic:
		return false
	var e: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/eras/%s.json" % p_era_id))
	return e.get("generator", "") == "structured"


static func map_size(p_era_id: String) -> Vector2i:
	if size_override != Vector2i.ZERO:
		return size_override
	var e: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/eras/%s.json" % p_era_id))
	return Vector2i(int(e["size"][0]), int(e["size"][1]))
