extends Node
## Era jump scenario (--bot=jump, with --defeated=postosuchus --give=etabli:1,table_alchimie:1).
## Trias: place a workbench, jump to the Jurassic (vote), place an alchemy table there,
## jump back to the Trias, then quit. The test checks each era kept its own structures.

var wanted_dir := Vector2.ZERO
var phase := 0
var _cool := 0.0
var auto_vote := true
var log_lines: Array[String] = []
var phase_note_pending := true


func _ready() -> void:
	add_to_group("bot")


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null or world.biomes == null:
		return
	_cool -= delta
	match phase:
		0:   # place the workbench a bit away from the ship, then come back
			if _cool > 0.0:
				return
			if world.structures_root.get_child_count() == 0:
				me.request_place("etabli")
				_cool = 0.5
			else:
				_note(world)
				phase = 1
		1:
			wanted_dir = Vector2.ZERO
			# wait for the second player so the vote is really exercised
			if world.players_root.get_child_count() < 2 and Engine.get_physics_frames() < 600:
				return
			if _cool <= 0.0:
				_cool = 3.0
				me.request_jump("jurassique")
			if world.era_id == "jurassique" and world.biomes.era["name"] == "Jurassique":
				_cool = 2.0
				phase = 2
		2:   # place the alchemy table; if the spot is taken, step aside and retry
			if _cool > 0.0:
				return
			if phase_note_pending:
				_note(world)
				phase_note_pending = false
			var placed := false
			for st in world.structures_root.get_children():
				if (st as Structure).kind == "alchimie":
					placed = true
			if placed:
				wanted_dir = Vector2.ZERO
				phase = 3
				_cool = 0.5
			else:
				wanted_dir = Vector2.from_angle(randf() * TAU)
				me.request_place("table_alchimie")
				_cool = 0.4
		3:
			var to_ship: Vector2 = world.ship_position() - me.position
			if to_ship.length() > 25.0:
				wanted_dir = to_ship.normalized()   # back to the ship console
				return
			wanted_dir = Vector2.ZERO
			if _cool <= 0.0:
				_note(world)
				me.request_ship_deposit()   # the first jump used 20 energy: refuel before going back
				_cool = 1.0
				phase = 35
		35:
			if _cool <= 0.0:
				me.request_jump("trias")
				_cool = 3.0
				phase = 4
		4:
			if world.era_id == "trias" and _cool <= 0.0:
				_note(world)
				phase = 5


func _note(world: Node) -> void:
	var kinds := []
	for s in world.structures_root.get_children():
		kinds.append((s as Structure).kind)
	log_lines.append("%s:[%s]" % [world.era_id, ",".join(kinds)])
