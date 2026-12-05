class_name ResourceNode
extends StaticBody2D
## Harvestable node (tree, rock, bush, plants). Host-authoritative.
## Hit it to harvest; when empty it disappears and respawns later.

var kind := ""
var def := {}
## Structured maps: index in MapGen.nodes, and the field that owns this node (no network sync of its own).
var uid := -1
var field: ResourceField = null
var hits_left := 0
var depleted := false:
	set(v):
		depleted = v
		visible = not v
		if _shape:
			_shape.set_deferred("disabled", v)
var _respawn_t := 0.0
var _gfx: Sprite2D
var _shape: CollisionShape2D
var _shake := 0.0


func setup(node_name: String, k: String) -> ResourceNode:
	name = node_name
	kind = k
	return self


func _ready() -> void:
	add_to_group("resource_nodes")
	def = GameData.resource_nodes()[kind]
	hits_left = int(def["hits"])
	collision_layer = 1
	_shape = CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = float(def["radius"]) * 0.8
	_shape.shape = c
	add_child(_shape)
	var tex := texture_for(kind)
	if tex:
		_gfx = Sprite2D.new()
		_gfx.texture = tex
		_gfx.centered = false
		_gfx.offset = Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height() + radius() * 0.5 / float(def.get("scale", 1)))
		_gfx.material = Ambience.sway_material(kind)
		_gfx.scale = Vector2.ONE * float(def.get("scale", 1))   # Trias conifers tower over the player
		add_child(_gfx)
	if field:
		set_physics_process(false)   # regrowth is handled by the field; shaking re-enables it
		return
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg := SceneReplicationConfig.new()
	cfg.add_property(NodePath(".:depleted"))
	cfg.property_set_replication_mode(NodePath(".:depleted"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	sync.replication_config = cfg
	add_child(sync)


func radius() -> float:
	return float(def["radius"])


## Tool needed to break this node ("" = none): ore veins need a pickaxe of a given tier.
func required_tool() -> String:
	return String(def.get("requires", ""))


## Host only. Returns [item_id, amount] given to the harvester (amount 0 = nothing yet),
## plus a message when the right tool is missing.
func harvest(inv: Inventory) -> Array:
	if depleted:
		return ["", 0]
	var req := required_tool()
	if req != "" and inv.tool_tier(req) < int(def.get("tier", 1)):
		return ["", 0, "Il faut une pioche plus solide" if inv.tool_tier(req) > 0 else "Il faut une pioche"]
	var power := 1
	var tool: String = def.get("tool", "")
	if tool != "" and inv.has_tool(tool):
		power = int(def.get("tool_bonus", 1))
	hits_left -= power
	if field:
		field.shake.rpc(uid)
	else:
		_shake_fx.rpc()
	if hits_left > 0:
		return ["", 0]
	var amount := int(def["yield"]) * power
	depleted = true
	_respawn_t = float(def["respawn"])
	if field:
		field.on_depleted(uid, _respawn_t)
	return [def["item"], amount]


func _physics_process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta)
	if _shake > 0.0:
		queue_redraw()
	elif field:
		queue_redraw()
		set_physics_process(false)
		return
	if depleted and multiplayer.is_server() and not field:
		_respawn_t -= delta
		if _respawn_t <= 0.0:
			hits_left = int(def["hits"])
			depleted = false


@rpc("authority", "call_local", "unreliable")
func _shake_fx() -> void:
	shake_local()


func shake_local() -> void:
	_shake = 0.12
	set_physics_process(true)
	queue_redraw()


static var _textures := {}


## Sprite of a node kind (assets/decor/<kind>.png), or null to draw the placeholder shape.
static func texture_for(k: String) -> Texture2D:
	if not _textures.has(k):
		var path := "res://assets/decor/%s.png" % k
		_textures[k] = load(path) if ResourceLoader.exists(path) else null
	return _textures[k]


func _draw() -> void:
	if def.is_empty():
		return
	var tex := texture_for(kind)
	if tex:
		# feet of the sprite on the node position, with a soft shadow under it
		var sz := tex.get_size()
		if not depleted:
			draw_set_transform(Vector2(0, radius() * 0.5 - 1.0), 0.0, Vector2(1.0, 0.4))
			draw_circle(Vector2.ZERO, sz.x * 0.42 * float(def.get("scale", 1)), Color(0, 0, 0, 0.22))
			draw_set_transform(Vector2.ZERO)
		if _gfx:
			_gfx.position = Vector2(randf_range(-1, 1), 0).round() if _shake > 0.0 else Vector2.ZERO
		return
	var c: Array = def["color"]
	var col := Color(c[0], c[1], c[2])
	var off := Vector2(randf_range(-1, 1), 0) if _shake > 0.0 else Vector2.ZERO
	var r := radius()
	match kind:
		"arbre":
			draw_rect(Rect2(Vector2(-1.5, 0) + off, Vector2(3, r)), Color(0.4, 0.25, 0.1))
			draw_circle(Vector2(0, -2) + off, r, col)
		"rocher":
			draw_circle(off, r, col)
			draw_circle(Vector2(-2, -2) + off, r * 0.4, col.lightened(0.2))
		"filon_cuivre", "filon_fer":
			# grey boulder with veins of ore
			draw_circle(off, r, Color(0.45, 0.43, 0.42))
			draw_circle(Vector2(-2, -2) + off, r * 0.4, Color(0.55, 0.53, 0.52))
			for v in [Vector2(-2, 1), Vector2(2, -1), Vector2(1, 3), Vector2(-3, -3)]:
				draw_circle(v + off, 1.2, col)
			draw_circle(off, r, Color.BLACK, false, 1.0)
		_:
			draw_circle(off, r, col)
			draw_circle(off, r, Color.BLACK, false, 1.0)
