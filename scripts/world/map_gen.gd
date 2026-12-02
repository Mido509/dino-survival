class_name MapGen
extends RefCounted
## Structured era map, deterministic from a seed (same result on every peer).
## Coarse grid of CELL px. Layers:
##  - biome per cell (river banks near the river, else arid / fern forest by moisture)
##  - river: impassable, with a few fords
##  - forest density: dense stands (blocking) and clearings
##  - points of interest, linked to the ship by paths (A* around obstacles)
##  - resources placed from all of the above
## Preview: tests/map_preview.gd renders it to a PNG.

const CELL := 32

var size := Vector2i(9600, 7200)
var cells := Vector2i.ZERO
var rng := RandomNumberGenerator.new()

var biome: PackedByteArray        # 0 arid, 1 forest, 2 banks
var river: PackedByteArray        # 1 water, 2 ford
var path: PackedByteArray         # 1 path
var clearing: PackedByteArray     # 1 clearing (no trees)
var dense: PackedByteArray        # 1 dense stand
var ship_cell := Vector2i.ZERO
var pois: Array[Dictionary] = []  # {kind, cell}
var nodes: Array[Dictionary] = [] # {kind, pos}

var _moist := FastNoiseLite.new()
var _dens := FastNoiseLite.new()
var _drift := FastNoiseLite.new()

const ARID := 0
const FOREST := 1
const BANKS := 2


func _init(world_seed: int, p_size := Vector2i(9600, 7200)) -> void:
	size = p_size
	cells = size / CELL
	rng.seed = world_seed
	for n in [_moist, _dens, _drift]:
		n.seed = world_seed + [_moist, _dens, _drift].find(n) * 7919
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_moist.frequency = 0.0004
	_moist.fractal_octaves = 3
	_dens.frequency = 0.0016
	_dens.fractal_octaves = 2
	_drift.frequency = 0.0006
	var n := cells.x * cells.y
	for arr in ["biome", "river", "path", "clearing", "dense"]:
		var a := PackedByteArray()
		a.resize(n)
		set(arr, a)
	_river()
	_biomes()
	_ship()
	_pois()
	_paths()
	_resources()


func idx(c: Vector2i) -> int:
	return c.y * cells.x + c.x


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < cells.x and c.y < cells.y


func world_of(c: Vector2i) -> Vector2:
	return Vector2(c) * CELL + Vector2(CELL, CELL) / 2.0


## River: crosses the map from left to right, meandering; 3 cells wide; 4 fords.
func _river() -> void:
	var y := cells.y * (0.3 + rng.randf() * 0.4)
	var ford_x: Array[int] = []
	for i in 4:
		ford_x.append(int(cells.x * (0.12 + 0.25 * i) + rng.randi_range(-6, 6)))
	for x in cells.x:
		y += _drift.get_noise_1d(x * CELL) * 1.6
		y = clampf(y, 12, cells.y - 12)
		for dy in range(-1, 2):
			var c := Vector2i(x, int(y) + dy)
			var is_ford := ford_x.any(func(f): return absi(f - x) <= 1)
			river[idx(c)] = 2 if is_ford else 1


func _dist_to_river(c: Vector2i, maxd: int) -> int:
	for d in range(0, maxd + 1):
		for s in [-1, 1]:
			var cc := c + Vector2i(0, d * s)
			if inside(cc) and river[idx(cc)] != 0:
				return d
	return 999


func _biomes() -> void:
	for y in cells.y:
		for x in cells.x:
			var c := Vector2i(x, y)
			var p := world_of(c)
			var i := idx(c)
			var m := _moist.get_noise_2d(p.x, p.y)
			var near := _dist_to_river(c, 12)
			if near <= 7 + int(m * 5.0):
				biome[i] = BANKS
			else:
				biome[i] = FOREST if m > -0.05 else ARID
			# dense stands: forest where the density noise is high, a few groves on the banks
			var d := _dens.get_noise_2d(p.x, p.y)
			if biome[i] == FOREST and d > 0.18:
				dense[i] = 1
			elif biome[i] == BANKS and d > 0.45:
				dense[i] = 1
			if river[i] != 0:
				dense[i] = 0


func _ship() -> void:
	ship_cell = cells / 2
	# never in the water: move away from the river
	while river[idx(ship_cell)] != 0 or _dist_to_river(ship_cell, 4) < 4:
		ship_cell.y += 1 if ship_cell.y < cells.y / 2 + 40 else -1
	_clear_circle(ship_cell, 7)


func _clear_circle(c: Vector2i, r: int) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cc := c + Vector2i(dx, dy)
			if inside(cc) and dx * dx + dy * dy <= r * r and river[idx(cc)] == 0:
				clearing[idx(cc)] = 1
				dense[idx(cc)] = 0


func _random_cell(want_biome: int, min_from_ship: float, tries := 400) -> Vector2i:
	for t in tries:
		var c := Vector2i(rng.randi_range(8, cells.x - 9), rng.randi_range(8, cells.y - 9))
		if biome[idx(c)] != want_biome or river[idx(c)] != 0:
			continue
		if Vector2(c - ship_cell).length() < min_from_ship:
			continue
		if pois.any(func(p): return Vector2(p["cell"] - c).length() < 18):
			continue
		return c
	return Vector2i(-1, -1)


func _add_poi(kind: String, c: Vector2i, clear_r: int) -> void:
	if c.x < 0:
		return
	pois.append({"kind": kind, "cell": c})
	_clear_circle(c, clear_r)


func _pois() -> void:
	_add_poi("arene_boss", _random_cell(ARID, 80), 8)
	for i in 14:
		_add_poi("clairiere", _random_cell(FOREST, 25), rng.randi_range(4, 6))
	for i in 6:
		_add_poi("carriere", _random_cell(ARID, 25), 4)
	for i in 5:
		_add_poi("prairie_prele", _random_cell(BANKS, 25), 4)
	# fords are points of interest too: paths cross the river there
	var seen := {}
	for y in cells.y:
		for x in cells.x:
			if river[idx(Vector2i(x, y))] == 2:
				var key := x / 5
				if not seen.has(key):
					seen[key] = true
					pois.append({"kind": "gue", "cell": Vector2i(x + 1, y + 1)})


## Paths: minimum spanning tree over ship + points of interest, each edge routed with A*.
func _paths() -> void:
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, cells)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in cells.y:
		for x in cells.x:
			var c := Vector2i(x, y)
			var i := idx(c)
			if river[i] == 1:
				astar.set_point_solid(c)
			elif dense[i] == 1:
				astar.set_point_weight_scale(c, 6.0)
			else:
				# a little noise so paths wind instead of running straight
				var p := world_of(c)
				astar.set_point_weight_scale(c, 1.0 + 1.5 * absf(_drift.get_noise_2d(p.x * 3.0, p.y * 3.0)))
	var pts: Array[Vector2i] = [ship_cell]
	for p in pois:
		pts.append(p["cell"])
	# Prim's MST on straight-line distance
	var in_tree := {0: true}
	while in_tree.size() < pts.size():
		var best := [-1, -1, INF]
		for a in in_tree:
			for b in pts.size():
				if in_tree.has(b):
					continue
				var d := Vector2(pts[a] - pts[b]).length()
				if d < best[2]:
					best = [a, b, d]
		in_tree[best[1]] = true
		_carve(astar, pts[best[0]], pts[best[1]])
	# a few loops: link each point to its 2nd nearest neighbour when close, so there are shortcuts
	for a in pts.size():
		var order := range(pts.size())
		order.sort_custom(func(u, v): return Vector2(pts[u] - pts[a]).length() < Vector2(pts[v] - pts[a]).length())
		if order.size() > 2 and Vector2(pts[order[2]] - pts[a]).length() < 45 and rng.randf() < 0.5:
			_carve(astar, pts[a], pts[order[2]])


func _carve(astar: AStarGrid2D, a: Vector2i, b: Vector2i) -> void:
	for c in astar.get_id_path(a, b):
		path[idx(c)] = 1
		dense[idx(c)] = 0


## Resources, on a 16 px sub-grid: dense stands are packed with trees, the rest is scattered.
func _resources() -> void:
	var step := 16
	var bands := {
		ARID: {"arbre": 0.004, "rocher": 0.018, "cycas": 0.012, "buisson": 0.008},
		FOREST: {"arbre": 0.02, "fougere": 0.03, "buisson": 0.012, "rocher": 0.003},
		BANKS: {"prele": 0.035, "buisson": 0.012, "arbre": 0.006},
	}
	for y in range(0, size.y, step):
		for x in range(0, size.x, step):
			var c := Vector2i(x / CELL, y / CELL)
			var i := idx(c)
			if river[i] != 0 or path[i] == 1:
				continue
			# keep a margin around paths so they read as corridors
			if _near_path(c):
				continue
			var p := Vector2(x, y) + Vector2(rng.randf_range(2, 14), rng.randf_range(2, 14))
			if dense[i] == 1 and clearing[i] == 0:
				if (x / step + y / step) % 2 == 0 and rng.randf() < 0.8:
					nodes.append({"kind": "arbre", "pos": p})
				elif rng.randf() < 0.08:
					nodes.append({"kind": "fougere", "pos": p})
				continue
			var table: Dictionary = bands[biome[i]].duplicate()
			if clearing[i] == 1:
				table.erase("arbre")
				if _poi_kind_at(c) == "carriere":
					table["rocher"] = 0.12
				elif _poi_kind_at(c) == "prairie_prele":
					table["prele"] = 0.2
				elif _poi_kind_at(c) == "clairiere":
					table["fougere"] = 0.08
			for k in table:
				if rng.randf() < table[k]:
					nodes.append({"kind": k, "pos": p})
					break


func _near_path(c: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var cc: Vector2i = c + d
		if inside(cc) and path[idx(cc)] == 1:
			return true
	return false


func _poi_kind_at(c: Vector2i) -> String:
	for p in pois:
		if Vector2(p["cell"] - c).length() <= 8:
			return p["kind"]
	return ""
