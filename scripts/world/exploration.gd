class_name Exploration
extends RefCounted
## What the group has explored on the current era map, for the map screen [M]: a coarse grid
## (one square = FOG_CELLS x FOG_CELLS map cells), shared by every player, saved per era.
## The host reveals squares around the players and sends the new ones to everyone.

const FOG_CELLS := 4        # 4 map cells = 128 px per square
const REVEAL_RADIUS := 420.0 # px around a player, a bit more than the screen's half width

var grid := Vector2i.ZERO
var explored := PackedByteArray()   # 1 = seen


func setup(world_size: Vector2) -> Exploration:
	var sq := float(FOG_CELLS * MapGen.CELL)
	grid = Vector2i(ceili(world_size.x / sq), ceili(world_size.y / sq))
	explored = PackedByteArray()
	explored.resize(grid.x * grid.y)
	return self


func square_px() -> float:
	return float(FOG_CELLS * MapGen.CELL)


func is_explored(pos: Vector2) -> bool:
	var c := Vector2i(pos / square_px())
	if c.x < 0 or c.y < 0 or c.x >= grid.x or c.y >= grid.y:
		return false
	return explored[c.y * grid.x + c.x] == 1


## Marks the squares around `pos` as seen. Returns the ones that were not seen before.
func reveal(pos: Vector2, radius := REVEAL_RADIUS) -> PackedInt32Array:
	var out := PackedInt32Array()
	var sq := square_px()
	var r := ceili(radius / sq)
	var c0 := Vector2i(pos / sq)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := c0 + Vector2i(dx, dy)
			if c.x < 0 or c.y < 0 or c.x >= grid.x or c.y >= grid.y:
				continue
			var centre := (Vector2(c) + Vector2(0.5, 0.5)) * sq
			if centre.distance_to(pos) > radius + sq * 0.5:
				continue
			var i := c.y * grid.x + c.x
			if explored[i] == 0:
				explored[i] = 1
				out.append(i)
	return out


func apply(indices: PackedInt32Array) -> void:
	for i in indices:
		if i >= 0 and i < explored.size():
			explored[i] = 1


func count() -> int:
	return explored.count(1)


## Compressed and base64, for the JSON save.
func to_save() -> String:
	return Marshalls.raw_to_base64(explored.compress(FileAccess.COMPRESSION_DEFLATE))


func load_save(s: String) -> void:
	if s == "":
		return
	var raw := Marshalls.base64_to_raw(s).decompress(explored.size(), FileAccess.COMPRESSION_DEFLATE)
	if raw.size() == explored.size():
		explored = raw


## Fog over the map screen: opaque where nothing was seen yet (one pixel per square).
func fog_image() -> Image:
	var data := PackedByteArray()
	data.resize(explored.size() * 2)
	for i in explored.size():
		data[i * 2] = 18                                    # dark parchment
		data[i * 2 + 1] = 0 if explored[i] == 1 else 255    # alpha
	return Image.create_from_data(grid.x, grid.y, false, Image.FORMAT_LA8, data)
