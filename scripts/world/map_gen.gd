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
## Bump when the generator changes what it produces: saved maps keep their old layout,
## the number only tells which generator made them.
const VERSION := 3   # 2: impassable forest band along the land edges. 3: copper and iron veins
## Ore veins (chantier 05): copper at the foot of cliffs, iron on the arid plateau, far from the ship.
const COPPER_MIN_PX := 2500.0
const IRON_MIN_PX := 7000.0
## Phase of the generation in progress, for the loading screen (written by the generating
## thread, read by the main thread).
static var progress := ""

var size := Vector2i(9600, 7200)
var cells := Vector2i.ZERO
var rng := RandomNumberGenerator.new()

var biome: PackedByteArray        # 0 arid, 1 forest, 2 banks
var river: PackedByteArray        # 1 water, 2 ford, 3 bridge deck, 4 sea (shallow), 5 sea (deep)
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
## 1 = edge of the world: a band of impassable old forest along the land borders
## (the map ends in trees, not in a void).
var edge: PackedByteArray
const EDGE_CELLS := 5
var village: PackedByteArray      # 1 inside a village (no resources, no decor, no wildlife spawn)   # {x, y0, y1}: deck column and its first / last cell

var _fords: Array[Vector2i] = []   # (column, row) at the middle of each ford
var _raw_trails: Array[PackedVector2Array] = []

var _moist := FastNoiseLite.new()
var _dens := FastNoiseLite.new()
var _drift := FastNoiseLite.new()

const ARID := 0
const FOREST := 1
const BANKS := 2
const BEACH := 3

## Water you cannot walk in (river, pond, sea).
static func is_deep(r: int) -> bool:
	return r == 1 or r == 4 or r == 5


var coast: PackedInt32Array      # per row: first sea column
var _area_k := 1.0               # map area compared to the original 300 x 225 cells


func _init(world_seed: int, p_size := Vector2i(9600, 7200), generate := true) -> void:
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
	for arr in ["biome", "river", "path", "clearing", "dense", "level", "cliff", "village", "edge"]:
		var a := PackedByteArray()
		a.resize(n)
		set(arr, a)
	_area_k = float(cells.x * cells.y) / 67500.0
	if not generate:
		return
	progress = "Océans"
	_ocean()
	progress = "Rivières"
	_river()
	progress = "Relief"
	_relief()
	progress = "Biomes"
	_biomes()
	_edges()
	_ship()
	progress = "Sentiers"
	_pois()
	_paths()
	_connect_all()
	progress = "Ressources"
	_resources()
	_ores(world_seed)


## Whole map as compressed bytes: saved with the world and sent to joining players,
## so a map is generated once and never changes afterwards.
func to_bytes() -> PackedByteArray:
	var d := {"version": VERSION}
	for p in get_property_list():
		if not (p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE) or p["name"] == "nodes":
			continue
		var v = get(p["name"])
		if v is Object:
			continue
		d[p["name"]] = v
	# 250 000 resources: packed arrays instead of dictionaries (15 MB -> 2 MB before compression)
	var kinds: Array[String] = []
	var kind_of := PackedByteArray()
	var pos := PackedVector2Array()
	kind_of.resize(nodes.size())
	pos.resize(nodes.size())
	for i in nodes.size():
		var k: String = nodes[i]["kind"]
		var ki := kinds.find(k)
		if ki < 0:
			ki = kinds.size()
			kinds.append(k)
		kind_of[i] = ki
		pos[i] = nodes[i]["pos"]
	d["node_kinds"] = kinds
	d["node_kind"] = kind_of
	d["node_pos"] = pos
	var raw := var_to_bytes(d)
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, raw.size())
	return out + raw.compress(FileAccess.COMPRESSION_ZSTD)


## Map rebuilt from to_bytes(), without generating anything. Null if the data is unreadable.
static func from_bytes(data: PackedByteArray, world_seed: int) -> MapGen:
	if data.size() < 8:
		return null
	var raw := data.slice(4).decompress(data.decode_u32(0), FileAccess.COMPRESSION_ZSTD)
	var d = bytes_to_var(raw)
	if not d is Dictionary or not d.has("size"):
		return null
	var g := MapGen.new(world_seed, d["size"], false)
	for k in d:
		if k in ["version", "node_kinds", "node_kind", "node_pos"]:
			continue
		g.set(k, d[k])
	var kinds: Array = d["node_kinds"]
	var kind_of: PackedByteArray = d["node_kind"]
	var pos: PackedVector2Array = d["node_pos"]
	g.nodes.resize(pos.size())
	for i in pos.size():
		g.nodes[i] = {"kind": kinds[kind_of[i]], "pos": pos[i]}
	if int(d.get("version", 1)) < 3:
		g._ores(world_seed)   # older saved maps get their veins, appended: other uids do not move
	return g


func idx(c: Vector2i) -> int:
	return c.y * cells.x + c.x


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < cells.x and c.y < cells.y


func world_of(c: Vector2i) -> Vector2:
	return Vector2(c) * CELL + Vector2(CELL, CELL) / 2.0


## Sea along the east edge: a wavy coast, shallow water first, then deep water. A sandy beach inland.
func _ocean() -> void:
	coast.resize(cells.y)
	for y in cells.y:
		# broad bays and headlands, plus a little detail
		var cx := int(cells.x * 0.84 + _drift.get_noise_1d(y * CELL * 0.18 + 9000.0) * cells.x * 0.08
			+ _drift.get_noise_1d(y * CELL * 0.9 + 3000.0) * cells.x * 0.012)
		coast[y] = clampi(cx, int(cells.x * 0.7), cells.x - 20)
		for x in range(coast[y], cells.x):
			river[y * cells.x + x] = 4 if x < coast[y] + 7 else 5
	# a second sea in the bottom-left corner: a wide bay drawn as a wavy quarter circle
	var r0 := cells.y * 0.32
	for y in range(cells.y - int(r0 * 1.3), cells.y):
		for x in range(0, int(r0 * 1.3)):
			var v := Vector2(x, cells.y - 1 - y)
			var ang := atan2(v.y, v.x)
			var r := r0 * (1.0 + 0.1 * _drift.get_noise_1d(ang * 4000.0 + 777.0)) + _drift.get_noise_1d(ang * 20000.0 + 55.0) * 4.0
			var d := v.length()
			if d < r:
				river[y * cells.x + x] = 4 if d > r - 7.0 else 5
	_sea_distance()


var _sea_d := PackedByteArray()   # distance to the sea in cells, capped at 255


func _sea_distance() -> void:
	var w := cells.x
	var n := cells.x * cells.y
	_sea_d.resize(n)
	_sea_d.fill(255)
	var q := PackedInt32Array()
	q.resize(n)
	var tail := 0
	for i in n:
		if river[i] >= 4:
			_sea_d[i] = 0
			q[tail] = i
			tail += 1
	var head := 0
	while head < tail:
		var i := q[head]
		head += 1
		if _sea_d[i] >= 14:
			continue
		var x := i % w
		var nd := _sea_d[i] + 1
		for j in [i + 1 if x + 1 < w else -1, i - 1 if x > 0 else -1, i + w if i + w < n else -1, i - w]:
			if j >= 0 and _sea_d[j] > nd:
				_sea_d[j] = nd
				q[tail] = j
				tail += 1


## Rivers cross the land from the west edge to the sea, meandering, 3 cells wide, with fords.
## One river on the original map size, more on bigger maps.
func _river() -> void:
	var count := maxi(1, int(round(sqrt(_area_k) * 0.6)))
	_fords = []
	for r in count:
		var y := cells.y * ((r + 0.5) / count + (rng.randf() - 0.5) * 0.3 / count)
		var mouth := int(cells.x * 0.84)
		var fords := maxi(4, int(round(4.0 * sqrt(_area_k) / count * 0.9)))
		var ford_x: Array[int] = []
		for i in fords:
			ford_x.append(int(mouth * (0.08 + 0.84 * i / maxf(1.0, fords - 1.0)) + rng.randi_range(-6, 6)))
		for x in cells.x:
			y += _drift.get_noise_1d(x * CELL + r * 50000.0) * 1.6
			y = clampf(y, 12, cells.y - 12)
			if x >= coast[clampi(int(y), 0, cells.y - 1)]:
				break   # the river reaches the sea
			if river[clampi(int(y), 0, cells.y - 1) * cells.x + x] >= 4:
				continue   # still in the western bay: the river starts on its shore
			var is_ford := ford_x.any(func(f): return absi(f - x) <= 1)
			if ford_x.has(x):
				_fords.append(Vector2i(x, int(y)))
			for dy in range(-1, 2):
				var i := (int(y) + dy) * cells.x + x
				if river[i] == 0 or river[i] == 1:
					river[i] = 2 if is_ford else 1
					_sea_d[i] = maxi(_sea_d[i], 1)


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
	var w := cells.x
	var n := cells.x * cells.y
	var h := PackedFloat32Array()
	h.resize(n)
	for y in cells.y:
		for x in cells.x:
			var i := y * w + x
			h[i] = minf(dist[i] / 60.0, 0.7) + _moist.get_noise_2d(x * CELL + CELL / 2.0, y * CELL + CELL / 2.0) * 1.6
	# levels by share of the map: 25 % valley, 45 % mid, 30 % plateau
	var sorted := h.duplicate()
	sorted.sort()
	var t1 := sorted[int(sorted.size() * 0.25)]
	var t2 := sorted[int(sorted.size() * 0.70)]
	for i in n:
		level[i] = 0 if h[i] < t1 else (1 if h[i] < t2 else 2)
		if river[i] != 0:
			level[i] = 0
	# the coast is low ground: beach and the strip behind it
	for i in n:
		if _sea_d[i] <= 12:
			level[i] = 0
	for _round in 3:   # majority filter: no one-cell islands, smoother cliffs
		var copy := level.duplicate()
		for y in range(1, cells.y - 1):
			for x in range(1, cells.x - 1):
				var i := y * w + x
				var c0 := 0
				var c1 := 0
				var c2 := 0
				for j in [i - w - 1, i - w, i - w + 1, i - 1, i, i + 1, i + w - 1, i + w, i + w + 1]:
					var l := copy[j]
					if l == 0:
						c0 += 1
					elif l == 1:
						c1 += 1
					else:
						c2 += 1
				if c0 >= 5:
					level[i] = 0
				elif c1 >= 5:
					level[i] = 1
				elif c2 >= 5:
					level[i] = 2
	_basins()
	# cliff cells: the upper side of a level change
	for y in cells.y:
		for x in cells.x:
			var i := y * w + x
			var l := level[i]
			if (x + 1 < w and level[i + 1] < l) or (x > 0 and level[i - 1] < l) \
					or (y + 1 < cells.y and level[i + w] < l) or (y > 0 and level[i - w] < l):
				cliff[i] = 1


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


## Distance (in cells) from every cell to water (river, pond, sea), breadth-first.
func _river_distance() -> PackedFloat32Array:
	var w := cells.x
	var n := cells.x * cells.y
	var d := PackedFloat32Array()
	d.resize(n)
	d.fill(1e9)
	var q := PackedInt32Array()
	q.resize(n)
	var tail := 0
	for i in n:
		if river[i] != 0:
			d[i] = 0
			q[tail] = i
			tail += 1
	var head := 0
	while head < tail:
		var i := q[head]
		head += 1
		var x := i % w
		var nd := d[i] + 1
		for j in [i + 1 if x + 1 < w else -1, i - 1 if x > 0 else -1, i + w if i + w < n else -1, i - w]:
			if j >= 0 and d[j] > nd:
				d[j] = nd
				q[tail] = j
				tail += 1
	return d


## Land cells close to the map border become impassable old forest (dense, no clearing).
## The sea edges stay open water: the deep sea already blocks.
func _edges() -> void:
	for y in cells.y:
		for x in cells.x:
			var d := mini(mini(x, y), mini(cells.x - 1 - x, cells.y - 1 - y))
			if d >= EDGE_CELLS:
				continue
			var i := y * cells.x + x
			if river[i] >= 4:
				continue   # sea
			edge[i] = 1
			river[i] = 0   # rivers end in the forest, not in the void
			dense[i] = 1
			clearing[i] = 0
			cliff[i] = 0


func _biomes() -> void:
	for y in cells.y:
		for x in cells.x:
			var c := Vector2i(x, y)
			var p := world_of(c)
			var i := idx(c)
			biome[i] = [BANKS, FOREST, ARID][level[i]]
			if river[i] == 0 and _sea_d[i] <= 5:
				biome[i] = BEACH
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
	# nearest suitable spot to the centre, searched in rings so the search stops early
	var centre := Vector2i(int(cells.x * 0.42), cells.y / 2)   # west of the centre: the sea is east
	ship_cell = centre
	for r in range(0, maxi(cells.x, cells.y), 2):
		if best_d < INF:
			break
		for k in range(-r, r + 1, 2):
			for c in [centre + Vector2i(k, -r), centre + Vector2i(k, r), centre + Vector2i(-r, k), centre + Vector2i(r, k)]:
				if c.x < 8 or c.y < 8 or c.x >= cells.x - 8 or c.y >= cells.y - 8:
					continue
				if level[idx(c)] != 1 or _dist_to_river(c, 4) < 4 or _near_cliff(c, 7):
					continue
				var dd := Vector2(c - centre).length()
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
		var c := Vector2i(rng.randi_range(EDGE_CELLS + 10, cells.x - EDGE_CELLS - 11), rng.randi_range(EDGE_CELLS + 10, cells.y - EDGE_CELLS - 11))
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
	for i in int(14 * _area_k):
		_add_poi("clairiere", _random_cell(FOREST, 25), rng.randi_range(4, 6))
	for i in int(6 * _area_k):
		_add_poi("carriere", _random_cell(ARID, 25), 4)
	for i in int(5 * _area_k):
		_add_poi("prairie_prele", _random_cell(BANKS, 25), 4)
	# fords are points of interest too: paths cross the river there
	var seen := {}
	for y in cells.y:
		for x in cells.x:
			if river[idx(Vector2i(x, y))] == 2:
				var key := Vector2i(x / 8, y / 16)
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
			if is_deep(river[i]):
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
	for f in _fords:
		var fx := f.x
		var rows := _river_rows(fx, f.y)
		if rows.is_empty():
			continue
		var y0: int = rows[0]
		var y1: int = rows[rows.size() - 1]
		if _path_near(fx, y0 - 1) or _path_near(fx, y1 + 1):
			bridges.append({"x": fx, "y0": y0, "y1": y1, "y": f.y})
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
## Walkable land cell nearest to `from`, between r_min and r_max cells away (paths preferred).
func free_spot(from: Vector2, r_min: int, r_max: int) -> Vector2:
	var c0 := Vector2i(from / MapGen.CELL)
	var best := from
	var best_d := INF
	for dy in range(-r_max, r_max + 1):
		for dx in range(-r_max, r_max + 1):
			var r := Vector2(dx, dy).length()
			var c := c0 + Vector2i(dx, dy)
			if r < r_min or r > r_max or not inside(c):
				continue
			var i := idx(c)
			if not walkable(c) or river[i] != 0 or cliff[i] != 0:
				continue
			var d := r - (r_max if path[i] and r_min > 0 else 0)
			if d < best_d:
				best_d = d
				best = world_of(c)
	return best


func settlement_at(pos: Vector2, radius := 6.0 * CELL) -> Dictionary:
	for st in settlements:
		if world_of(st["cell"]).distance_to(pos) < radius:
			return st
	return {}


## Water cells of a column around its ford, top to bottom (one unbroken run, ponds elsewhere left out).
func _river_rows(x: int, near_y: int) -> Array[int]:
	var out: Array[int] = []
	var mid := -1
	for d in 12:
		for yy in [near_y - d, near_y + d]:
			if mid < 0 and yy >= 0 and yy < cells.y and river[idx(Vector2i(x, yy))] == 2:
				mid = yy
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
		var fy: int = b["y"]
		var runs := [_river_rows(fx - 1, fy), _river_rows(fx, fy), _river_rows(fx + 1, fy)]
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
	return not is_deep(river[i]) and cliff[i] != 1 and (edge.is_empty() or edge[i] == 0)


## Every area must be reachable from the ship: add ramps until it is.
func _connect_all() -> void:
	var w := cells.x
	var n := cells.x * cells.y
	var walk := PackedByteArray()
	walk.resize(n)
	for _round in 200:
		for i in n:
			walk[i] = 1 if not is_deep(river[i]) and cliff[i] != 1 else 0
		var seen := PackedByteArray()
		seen.resize(n)
		var q := PackedInt32Array()
		q.resize(n)
		var start := idx(ship_cell)
		q[0] = start
		seen[start] = 1
		var tail := 1
		var head := 0
		while head < tail:
			var i := q[head]
			head += 1
			var x := i % w
			for j in [i + 1 if x + 1 < w else -1, i - 1 if x > 0 else -1, i + w if i + w < n else -1, i - w]:
				if j >= 0 and seen[j] == 0 and walk[j] == 1:
					seen[j] = 1
					q[tail] = j
					tail += 1
		# a cliff cell between a reached cell and an unreached walkable one becomes a ramp
		var added := 0
		var done := {}
		for y in range(1, cells.y - 1):
			for x in range(1, cells.x - 1):
				var i := y * w + x
				if cliff[i] != 1:
					continue
				var reach := false
				var other := false
				for j in [i + 1, i - 1, i + w, i - w]:
					if seen[j] == 1:
						reach = true
					elif walk[j] == 1:
						other = true
				if reach and other:
					var key := Vector2i(x / 40, y / 40)   # at most one ramp per area and round
					if not done.has(key):
						done[key] = true
						_ramp(Vector2i(x, y))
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
		BEACH: {"rocher": 0.004, "cycas": 0.004},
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


## Ore veins, from their own random stream so the other resources stay as they were.
## Copper: lower side of a cliff, beyond COPPER_MIN_PX from the ship. Iron: arid plateau,
## beyond IRON_MIN_PX. Each vein is 2 or 3 nodes. Appended after every other resource.
func _ores(world_seed: int) -> void:
	var orng := RandomNumberGenerator.new()
	orng.seed = world_seed * 31 + 104729
	var ship := world_of(ship_cell)
	var copper: Array[Vector2i] = []
	var iron: Array[Vector2i] = []
	for y in range(EDGE_CELLS + 1, cells.y - EDGE_CELLS - 1):
		for x in range(EDGE_CELLS + 1, cells.x - EDGE_CELLS - 1):
			var c := Vector2i(x, y)
			var i := idx(c)
			if cliff[i] != 0 or river[i] != 0 or path[i] == 1 or village[i] == 1 or (not edge.is_empty() and edge[i] == 1):
				continue
			var d := world_of(c).distance_to(ship)
			if d > COPPER_MIN_PX:
				for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var cc: Vector2i = c + n
					if inside(cc) and cliff[idx(cc)] == 1 and level[idx(cc)] > level[i]:
						copper.append(c)
						break
			if d > IRON_MIN_PX and biome[i] == ARID and level[i] == 2 and dense[i] == 0 and not _near_cliff(c, 2):
				iron.append(c)
	_place_veins(orng, copper, "filon_cuivre", int(16 * _area_k), 6)
	_place_veins(orng, iron, "filon_fer", int(10 * _area_k), 10)


func _place_veins(orng: RandomNumberGenerator, cand: Array[Vector2i], kind: String, count: int, spacing: int) -> void:
	var chosen: Array[Vector2i] = []
	var tries := 0
	while chosen.size() < count and not cand.is_empty() and tries < count * 40:
		tries += 1
		var c: Vector2i = cand[orng.randi_range(0, cand.size() - 1)]
		if chosen.any(func(o): return absi(o.x - c.x) < spacing and absi(o.y - c.y) < spacing):
			continue
		chosen.append(c)
		var centre := world_of(c)
		for k in orng.randi_range(2, 3):
			nodes.append({"kind": kind, "pos": centre + Vector2(orng.randf_range(-12, 12), orng.randf_range(-10, 10))})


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
