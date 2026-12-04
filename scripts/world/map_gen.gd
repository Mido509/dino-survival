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
var river: PackedByteArray        # 1 water, 2 ford, 3 bridge deck
var path: PackedByteArray         # 1 path
var clearing: PackedByteArray     # 1 clearing (no trees)
var dense: PackedByteArray        # 1 dense stand
var level: PackedByteArray        # 0 valley, 1 mid, 2 plateau
var cliff: PackedByteArray        # 1 cliff (impassable), 2 ramp
var ship_cell := Vector2i.ZERO
var pois: Array[Dictionary] = []  # {kind, cell}
var nodes: Array[Dictionary] = [] # {kind, pos}
var trails: Array[PackedVector2Array] = []   # smoothed path lines, world px (for drawing)
var bridges: Array[Dictionary] = []
var settlements: Array[Dictionary] = []   # {people, cell}: villages of the 3 peoples
var village: PackedByteArray      # 1 inside a village (no resources, no decor, no wildlife spawn)   # {x, y0, y1}: deck column and its first / last cell

var _ford_x: Array[int] = []
var _raw_trails: Array[PackedVector2Array] = []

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
	_moist.frequency = 0.0007
	_moist.fractal_octaves = 3
	_dens.frequency = 0.0016
	_dens.fractal_octaves = 2
	_drift.frequency = 0.0006
	var n := cells.x * cells.y
	for arr in ["biome", "river", "path", "clearing", "dense", "level", "cliff", "village"]:
		var a := PackedByteArray()
		a.resize(n)
		set(arr, a)
	_river()
	_relief()
	_biomes()
	_ship()
	_pois()
	_paths()
	_connect_all()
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
	_ford_x = ford_x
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


## Height = distance to the river (valley) + noise, cut into 3 levels, smoothed.
func _relief() -> void:
	var dist := _river_distance()
	var h := PackedFloat32Array()
	h.resize(cells.x * cells.y)
	for y in cells.y:
		for x in cells.x:
			var c := Vector2i(x, y)
			var p := world_of(c)
			h[idx(c)] = minf(dist[idx(c)] / 60.0, 0.7) + _moist.get_noise_2d(p.x, p.y) * 1.6
	# levels by share of the map: 25 % valley, 45 % mid, 30 % plateau
	var sorted := h.duplicate()
	sorted.sort()
	var t1 := sorted[int(sorted.size() * 0.25)]
	var t2 := sorted[int(sorted.size() * 0.70)]
	for y in cells.y:
		for x in cells.x:
			var i := idx(Vector2i(x, y))
			level[i] = 0 if h[i] < t1 else (1 if h[i] < t2 else 2)
			if river[i] != 0:
				level[i] = 0
	for _round in 3:   # majority filter: no one-cell islands, smoother cliffs
		var copy := level.duplicate()
		for y in range(1, cells.y - 1):
			for x in range(1, cells.x - 1):
				var cnt := [0, 0, 0]
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						cnt[copy[idx(Vector2i(x + dx, y + dy))]] += 1
				var best := 0
				for l in 3:
					if cnt[l] > cnt[best]:
						best = l
				if cnt[best] >= 5:
					level[idx(Vector2i(x, y))] = best
	_basins()
	# cliff cells: the upper side of a level change
	for y in cells.y:
		for x in cells.x:
			var c := Vector2i(x, y)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var cc: Vector2i = c + d
				if inside(cc) and level[idx(cc)] < level[idx(c)]:
					cliff[idx(c)] = 1
					break


## Low basins away from the river: half become ponds (water in the middle, banks around), half are filled in.
func _basins() -> void:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var comp := PackedInt32Array()
	comp.resize(cells.x * cells.y)
	comp.fill(-1)
	var n_comp := 0
	for y in cells.y:
		for x in cells.x:
			var start := Vector2i(x, y)
			if level[idx(start)] != 0 or comp[idx(start)] != -1:
				continue
			var members: Array[Vector2i] = [start]
			comp[idx(start)] = n_comp
			var has_river := false
			var head := 0
			while head < members.size():
				var c := members[head]
				head += 1
				if river[idx(c)] != 0:
					has_river = true
				for d in dirs:
					var nb: Vector2i = c + d
					if inside(nb) and level[idx(nb)] == 0 and comp[idx(nb)] == -1:
						comp[idx(nb)] = n_comp
						members.append(nb)
			n_comp += 1
			if has_river:
				continue
			if members.size() < 40 or rng.randf() < 0.5:
				for c in members:
					level[idx(c)] = 1
				continue
			# pond: cells at least 2 away from the basin edge are water
			for c in members:
				var edge := false
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var nb := c + Vector2i(dx, dy)
						if not inside(nb) or level[idx(nb)] != 0:
							edge = true
				if not edge:
					river[idx(c)] = 1


## Distance (in cells) from every cell to the river, breadth-first.
func _river_distance() -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(cells.x * cells.y)
	d.fill(1e9)
	var q: Array[Vector2i] = []
	for y in cells.y:
		for x in cells.x:
			if river[idx(Vector2i(x, y))] != 0:
				d[idx(Vector2i(x, y))] = 0
				q.append(Vector2i(x, y))
	var head := 0
	while head < q.size():
		var c := q[head]
		head += 1
		for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + dd
			if inside(n) and d[idx(n)] > d[idx(c)] + 1:
				d[idx(n)] = d[idx(c)] + 1
				q.append(n)
	return d


func _biomes() -> void:
	for y in cells.y:
		for x in cells.x:
			var c := Vector2i(x, y)
			var p := world_of(c)
			var i := idx(c)
			biome[i] = [BANKS, FOREST, ARID][level[i]]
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
	var best := ship_cell
	var best_d := INF
	for y in range(8, cells.y - 8, 2):
		for x in range(8, cells.x - 8, 2):
			var c := Vector2i(x, y)
			if level[idx(c)] != 1 or _dist_to_river(c, 4) < 4 or _near_cliff(c, 7):
				continue
			var dd := Vector2(c - cells / 2).length()
			if dd < best_d:
				best_d = dd
				best = c
	ship_cell = best
	_clear_circle(ship_cell, 7)


func _near_cliff(c: Vector2i, r: int) -> bool:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cc := c + Vector2i(dx, dy)
			if inside(cc) and cliff[idx(cc)] == 1:
				return true
	return false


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
		if biome[idx(c)] != want_biome or river[idx(c)] != 0 or _near_cliff(c, 5):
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
	_add_poi("arene_boss", _random_cell(ARID, 90), 8)   # arid = plateau level
	# the three peoples, each in its own land: castaways on the banks, saurians in the forest,
	# the Resonants on the arid plateau. Paths reach them like any other point of interest.
	for spec in [["egares", BANKS], ["sauriens", FOREST], ["resonants", ARID]]:
		var c := _random_cell(spec[1], 45)
		if c.x >= 0:
			settlements.append({"people": spec[0], "cell": c})
			_add_poi("village_" + spec[0], c, 6)
			for dy in range(-6, 7):
				for dx in range(-6, 7):
					var cc := c + Vector2i(dx, dy)
					if inside(cc) and dx * dx + dy * dy <= 36:
						village[idx(cc)] = 1
						dense[idx(cc)] = 0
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
				var key := x / 8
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
			elif cliff[i] == 1:
				astar.set_point_weight_scale(c, 40.0)   # crossed only where needed: becomes a ramp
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
	# main trails (the tree) that cross the river at a ford get a bridge there
	for fx in _ford_x:
		var rows := _river_rows(fx)
		if rows.is_empty():
			continue
		var y0: int = rows[0]
		var y1: int = rows[rows.size() - 1]
		if _path_near(fx, y0 - 1) or _path_near(fx, y1 + 1):
			bridges.append({"x": fx, "y0": y0, "y1": y1})
	# a few loops: link each point to its 2nd nearest neighbour when close, so there are shortcuts
	for a in pts.size():
		var order := range(pts.size())
		order.sort_custom(func(u, v): return Vector2(pts[u] - pts[a]).length() < Vector2(pts[v] - pts[a]).length())
		if order.size() > 2 and Vector2(pts[order[2]] - pts[a]).length() < 45 and rng.randf() < 0.5:
			_carve(astar, pts[a], pts[order[2]])
	_build_bridges()
	for line in _raw_trails:
		trails.append(_chaikin(_chaikin(line)))


## Where to head for when walking from `from` to `to`: the bridge to use if the river lies between them
## (its near end, then its far end once on the deck), else `to` itself. For allies following the player.
func bridge_waypoint(from: Vector2, to: Vector2) -> Vector2:
	for b in bridges:
		var bx := float(b["x"]) * CELL + CELL / 2.0
		var top := float(b["y0"]) * CELL
		var bottom := float(b["y1"] + 1) * CELL
		if absf(from.x - bx) > 400.0 or absf(to.x - bx) > 400.0:
			continue
		var from_up := from.y < top + CELL / 2.0
		var to_up := to.y < top + CELL / 2.0
		var on_deck := absf(from.x - bx) < 12.0 and from.y >= top - 20.0 and from.y <= bottom + 20.0
		if on_deck:
			if to.y > bottom:
				return Vector2(bx, bottom + 24.0)
			if to.y < top:
				return Vector2(bx, top - 24.0)
			continue
		var from_down := from.y > bottom - CELL / 2.0
		var to_down := to.y > bottom - CELL / 2.0
		if (from_up and to_down) or (from_down and to_up):
			return Vector2(bx, top - 16.0 if from_up else bottom + 16.0)
	return to


## Settlement whose village covers this world position, or {}.
func settlement_at(pos: Vector2, radius := 6.0 * CELL) -> Dictionary:
	for st in settlements:
		if world_of(st["cell"]).distance_to(pos) < radius:
			return st
	return {}


## Water cells of a column around its ford, top to bottom (one unbroken run, ponds elsewhere left out).
func _river_rows(x: int) -> Array[int]:
	var out: Array[int] = []
	var mid := -1
	for y in cells.y:
		if river[idx(Vector2i(x, y))] == 2:
			mid = y
			break
	if mid < 0:
		return out
	var y0 := mid
	while y0 > 0 and river[idx(Vector2i(x, y0 - 1))] != 0:
		y0 -= 1
	var y1 := mid
	while y1 < cells.y - 1 and river[idx(Vector2i(x, y1 + 1))] != 0:
		y1 += 1
	for y in range(y0, y1 + 1):
		out.append(y)
	return out


func _path_near(x: int, y: int) -> bool:
	for dx in range(-2, 3):
		var c := Vector2i(x + dx, y)
		if inside(c) and path[idx(c)] == 1:
			return true
	return false


## A bridge replaces the ford: only its middle column can be crossed (the deck), the rest is water again.
## Trails passing there are pulled onto the deck so the drawn path meets the bridge head-on.
func _build_bridges() -> void:
	for b in bridges:
		var fx: int = b["x"]
		var runs := [_river_rows(fx - 1), _river_rows(fx), _river_rows(fx + 1)]
		for k in 3:
			var x := fx - 1 + k
			for y in runs[k]:
				var i := idx(Vector2i(x, y))
				river[i] = 3 if x == fx else 1
				path[i] = 1 if x == fx else 0
		# the trail runs straight over the deck and a little onto both banks
		var deck := PackedVector2Array()
		for y in range(int(b["y0"]) - 2, int(b["y1"]) + 3):
			var c := Vector2i(fx, y)
			if not inside(c):
				continue
			deck.append(world_of(c))
			if river[idx(c)] == 0:
				path[idx(c)] = 1
				dense[idx(c)] = 0
				if cliff[idx(c)] == 1:
					_ramp(c)
		_raw_trails.append(deck)
		var cx := world_of(Vector2i(fx, 0)).x
		for li in _raw_trails.size():
			var line := _raw_trails[li]
			for k in line.size():
				var c := Vector2i(line[k]) / CELL
				if absi(c.x - fx) <= 2 and c.y >= int(b["y0"]) - 2 and c.y <= int(b["y1"]) + 2:
					line[k] = Vector2(cx, line[k].y)
			_raw_trails[li] = line


func _carve(astar: AStarGrid2D, a: Vector2i, b: Vector2i) -> void:
	var line := PackedVector2Array()
	for c in astar.get_id_path(a, b):
		line.append(world_of(c))
	_raw_trails.append(line)
	for c in astar.get_id_path(a, b):
		path[idx(c)] = 1
		dense[idx(c)] = 0
		if cliff[idx(c)] != 0:
			_ramp(c)
			astar.set_point_weight_scale(c, 1.0)


func walkable(c: Vector2i) -> bool:
	var i := idx(c)
	return river[i] != 1 and cliff[i] != 1


## Every area must be reachable from the ship: add ramps until it is.
func _connect_all() -> void:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for _round in 200:
		var seen := PackedByteArray()
		seen.resize(cells.x * cells.y)
		var q: Array[Vector2i] = [ship_cell]
		seen[idx(ship_cell)] = 1
		var head := 0
		while head < q.size():
			var c := q[head]
			head += 1
			for d in dirs:
				var n: Vector2i = c + d
				if inside(n) and seen[idx(n)] == 0 and walkable(n):
					seen[idx(n)] = 1
					q.append(n)
		# a cliff cell between a reached cell and an unreached walkable one becomes a ramp
		var added := 0
		var done := {}
		for y in range(1, cells.y - 1):
			for x in range(1, cells.x - 1):
				var c := Vector2i(x, y)
				if cliff[idx(c)] != 1:
					continue
				var reach := false
				var other := false
				for d in dirs:
					var n: Vector2i = c + d
					if seen[idx(n)] == 1:
						reach = true
					elif walkable(n):
						other = true
				if reach and other:
					var key := Vector2i(x / 40, y / 40)   # at most one ramp per area and round
					if not done.has(key):
						done[key] = true
						_ramp(c)
						added += 1
		if added == 0:
			return


## Corner cutting: turns a grid staircase into a smooth curve.
static func _chaikin(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var out := PackedVector2Array([pts[0]])
	for i in pts.size() - 1:
		out.append(pts[i].lerp(pts[i + 1], 0.25))
		out.append(pts[i].lerp(pts[i + 1], 0.75))
	out.append(pts[pts.size() - 1])
	return out


## A ramp is 3 cells wide along the cliff.
func _ramp(c: Vector2i) -> void:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cc := c + Vector2i(dx, dy)
			if inside(cc) and cliff[idx(cc)] != 0:
				cliff[idx(cc)] = 2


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
			if river[i] != 0 or path[i] == 1 or cliff[i] != 0:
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
			if village[i] == 1:
				continue   # villages are kept clear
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
