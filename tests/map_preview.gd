extends SceneTree
## Renders MapGen to a PNG (1 px = 8 world px). Usage:
##   godot --headless --path . --script res://tests/map_preview.gd -- --seed=7 --out=/tmp/map.png


func _init() -> void:
	var seed := 7
	var out := "/tmp/map.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="): seed = int(a.get_slice("=", 1))
		if a.begins_with("--out="): out = a.get_slice("=", 1)
	var t0 := Time.get_ticks_msec()
	var era: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/eras/trias.json"))
	var g := MapGen.new(seed, Vector2i(int(era["size"][0]), int(era["size"][1])))
	var ms := Time.get_ticks_msec() - t0
	var px := 32
	var img := Image.create(g.size.x / px, g.size.y / px, false, Image.FORMAT_RGB8)
	var col := {0: Color(0.62, 0.45, 0.33), 1: Color(0.30, 0.40, 0.20), 2: Color(0.42, 0.45, 0.38), 3: Color(0.85, 0.78, 0.55)}
	for y in img.get_height():
		for x in img.get_width():
			var c := Vector2i(x * px / MapGen.CELL, y * px / MapGen.CELL)
			var i := g.idx(c)
			var k: Color = col[g.biome[i]]
			if g.dense[i]: k = k.darkened(0.35)
			if g.clearing[i]: k = k.lightened(0.12)
			k = k.lightened(0.09 * g.level[i])
			# shadow at the foot of a cliff (light from the north)
			var up := c + Vector2i(0, -1)
			if g.inside(up) and g.level[g.idx(up)] > g.level[i]: k = k.darkened(0.25)
			# light from the top-left: cliffs facing down/right are in shadow
			if g.cliff[i] == 1: k = Color(0.25, 0.2, 0.17) if g.biome[i] != 0 else Color(0.3, 0.3, 0.28)
			if g.path[i]: k = Color(0.78, 0.68, 0.48)
			if g.cliff[i] == 2: k = Color(0.85, 0.75, 0.55)
			if g.river[i] == 1: k = Color(0.22, 0.42, 0.62)
			if g.river[i] == 2: k = Color(0.45, 0.62, 0.72)
			if g.river[i] == 3: k = Color(0.55, 0.35, 0.2)
			if g.river[i] == 4: k = Color(0.25, 0.5, 0.68)
			if g.river[i] == 5: k = Color(0.1, 0.22, 0.38)
			img.set_pixel(x, y, k)
	var nc := {"arbre": Color(0.05, 0.2, 0.05), "rocher": Color(0.75, 0.75, 0.75), "buisson": Color(0.5, 0.7, 0.3),
		"fougere": Color(0.1, 0.5, 0.2), "prele": Color(0.75, 0.75, 0.3), "cycas": Color(0.2, 0.6, 0.6)}
	var counts := {}
	for n in g.nodes:
		counts[n["kind"]] = counts.get(n["kind"], 0) + 1
		var p: Vector2 = n["pos"] / px
		if n["kind"] == "arbre" and (int(p.x) + int(p.y)) % 3 != 0: continue
		img.set_pixelv(Vector2i(p).clamp(Vector2i.ZERO, Vector2i(img.get_width() - 1, img.get_height() - 1)), nc[n["kind"]])
	for p in g.pois + [{"kind": "vaisseau", "cell": g.ship_cell}]:
		var c: Vector2 = g.world_of(p["cell"]) / px
		var k := Color.WHITE if p["kind"] == "vaisseau" else (Color.RED if p["kind"] == "arene_boss" else (Color.MAGENTA if String(p["kind"]).begins_with("village") else Color(1, 0.9, 0.2)))
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if absi(dx) + absi(dy) <= 3:
					img.set_pixelv((Vector2i(c) + Vector2i(dx, dy)).clamp(Vector2i.ZERO, Vector2i(img.get_width() - 1, img.get_height() - 1)), k)
	img.save_png(out)
	for p in g.pois:
		if p["kind"] in ["arene_boss"] or String(p["kind"]).begins_with("village"):
			print("POI %s %s" % [p["kind"], g.world_of(p["cell"])])
	print("SHIP %s" % g.world_of(g.ship_cell))
	print("MAP seed=%d gen_ms=%d nodes=%d %s pois=%d" % [seed, ms, g.nodes.size(), str(counts), g.pois.size()])
	quit()
