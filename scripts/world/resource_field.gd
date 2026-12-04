class_name ResourceField
extends Node
## Resources of a structured map. Every peer computes the full list from the seed (MapGen.nodes),
## and only creates the ResourceNodes of the chunks near the players. The network only carries
## which resources are harvested (uid -> seconds before regrowth), never the resources themselves.
## Host: chunks near every player (it simulates them all). Client: chunks near its own player.

const CHUNK := 512
const RADIUS := 1          # chunks around a player: 3 x 3
const REFRESH := 0.4

var world: Node
var gen: MapGen
var chunks := {}           # Vector2i -> Array[int] (uids)
var loaded := {}           # Vector2i -> Array[ResourceNode]
var depleted := {}         # uid -> seconds before it grows back (host); clients only use the keys
var decor := {}            # Vector2i -> DecorChunk (visual only)
var _terrains := PackedByteArray()
var _t := 0.0


func setup(p_world: Node, p_gen: MapGen) -> ResourceField:
	world = p_world
	gen = p_gen
	name = "ResourceField"
	for uid in gen.nodes.size():
		var c := chunk_of(gen.nodes[uid]["pos"])
		if not chunks.has(c):
			chunks[c] = []
		chunks[c].append(uid)
	return self


static func chunk_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CHUNK), floori(pos.y / CHUNK))


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = REFRESH
	if not world._online():
		return
	if multiplayer.is_server():
		_tick_regrowth(REFRESH)
	_refresh_chunks()


func _centres() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in world.players_root.get_children():
		if multiplayer.is_server() or (p as Player).is_local():
			out.append((p as Node2D).position)
	return out


func _refresh_chunks() -> void:
	var want := {}
	for pos in _centres():
		var c := chunk_of(pos)
		for dy in range(-RADIUS, RADIUS + 1):
			for dx in range(-RADIUS, RADIUS + 1):
				want[c + Vector2i(dx, dy)] = true
	for c in loaded.keys():
		if not want.has(c):
			for n in loaded[c]:
				if is_instance_valid(n):
					n.queue_free()
			loaded.erase(c)
			if decor.has(c):
				decor[c].queue_free()
				decor.erase(c)
	for c in want:
		if not loaded.has(c):
			_load_chunk(c)


func _load_chunk(c: Vector2i) -> void:
	var list: Array = []
	for uid in chunks.get(c, []):
		var d: Dictionary = gen.nodes[uid]
		var n := ResourceNode.new().setup("R%d" % uid, d["kind"])
		n.uid = uid
		n.field = self
		n.position = d["pos"]
		world.nodes_root.add_child(n)
		n.depleted = depleted.has(uid)
		list.append(n)
	loaded[c] = list
	if DisplayServer.get_name() != "headless":
		if _terrains.is_empty():
			_terrains = world.biomes.cell_terrains()
		var d := DecorChunk.new().setup(gen, world.world_seed, c, CHUNK, _terrains)
		world.add_child(d)
		decor[c] = d


func node_for(uid: int) -> ResourceNode:
	var c := chunk_of(gen.nodes[uid]["pos"])
	for n in loaded.get(c, []):
		if is_instance_valid(n) and n.uid == uid:
			return n
	return null


## Host: a resource was emptied by a harvest.
func on_depleted(uid: int, respawn: float) -> void:
	depleted[uid] = respawn
	_set_state.rpc(uid, true)


func _tick_regrowth(dt: float) -> void:
	var back: Array[int] = []
	for uid in depleted:
		depleted[uid] -= dt
		if depleted[uid] <= 0.0:
			back.append(uid)
	for uid in back:
		depleted.erase(uid)
		_set_state.rpc(uid, false)


@rpc("authority", "call_local", "reliable")
func _set_state(uid: int, is_depleted: bool) -> void:
	if not multiplayer.is_server():
		if is_depleted:
			depleted[uid] = 1.0
		else:
			depleted.erase(uid)
	var n := node_for(uid)
	if n:
		n.depleted = is_depleted
		if not is_depleted:
			n.hits_left = int(n.def["hits"])


@rpc("authority", "call_local", "unreliable")
func shake(uid: int) -> void:
	var n := node_for(uid)
	if n:
		n.shake_local()


## Host -> a client that just joined: everything harvested so far.
func send_full_state(peer: int) -> void:
	_full_state.rpc_id(peer, PackedInt32Array(depleted.keys()))


@rpc("authority", "reliable")
func _full_state(uids: PackedInt32Array) -> void:
	depleted.clear()
	for uid in uids:
		depleted[uid] = 1.0
	for c in loaded:
		for n in loaded[c]:
			if is_instance_valid(n):
				n.depleted = depleted.has(n.uid)


func save_state() -> Dictionary:
	var out := {}
	for uid in depleted:
		out[str(uid)] = depleted[uid]
	return out


func load_state(d: Dictionary) -> void:
	depleted.clear()
	for k in d:
		depleted[int(k)] = float(d[k])


func clear() -> void:
	for c in decor:
		if is_instance_valid(decor[c]):
			decor[c].queue_free()
	decor.clear()
	for c in loaded:
		for n in loaded[c]:
			if is_instance_valid(n):
				n.queue_free()
	loaded.clear()
