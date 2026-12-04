extends Node
## Quests (--bot=quest, host, structured map, with --give=pierre:10,fibre:6). First run: bring quest,
## distance and reputation checks, hunting quest, quest that costs reputation with another people,
## hint. Second run: everything came back from the save.

var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _quest_run := 1
var _t := 0.0
var _step := 0


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _kill(world: Node, me: Player, sid: StringName, n: int) -> void:
	for i in n:
		var d: Dino = world.spawn_wild(sid, me.position + Vector2(30 + i * 8, 30))
		d.take_hit(100000.0, me)


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null or world.biomes == null:
		return
	var q: Quests = world.quests
	_t += delta
	match _step:
		0:
			if _t < 1.0:
				return
			_step = -1
			if q.status("egares_pieces") == "done":
				_quest_run = 2
				_log("saved", q.rep("egares") == 10 and q.rep("sauriens") == -5 and q.hints.has("nageur_riviere"))
				return
			me.position = world.villager_home("egares", "Tomás Ibarra")
			me.request_quest("accept", "egares_pieces")
			_log("accepted", q.status("egares_pieces") == "active")
			me.request_quest("turn_in", "egares_pieces")
			_log("bring_done", q.status("egares_pieces") == "done" and me.inventory.count("pierre") == 0
				and me.inventory.count("balise_renvoi") == 1 and q.rep("egares") == 10)
			me.request_quest("accept", "egares_carnets")
			_log("needs_reputation", q.status("egares_carnets") == "")
			me.position = world.ship_position()
			me.request_quest("accept", "egares_aube")
			_log("needs_presence", q.status("egares_aube") == "")
			me.position = world.villager_home("sauriens", "Vethi")
			me.request_quest("accept", "sauriens_lance")
			_kill(world, me, &"coelophysis", 2)
			_t = 0.0
			_step = 1
		1:
			if _t < 0.4:
				return
			me.request_quest("turn_in", "sauriens_lance")
			_log("hunt_not_yet", q.status("sauriens_lance") == "active")
			_kill(world, me, &"coelophysis", 1)
			_t = 0.0
			_step = 2
		2:
			if _t < 0.4:
				return
			me.request_quest("turn_in", "sauriens_lance")
			_log("hunt_done", q.status("sauriens_lance") == "done" and q.rep("sauriens") == 10)
			q.reputation["resonants"] = 15
			me.position = world.villager_home("resonants", "Le Muet")
			me.request_quest("accept", "resonants_silence")
			_kill(world, me, &"plateosaurus", 2)
			_t = 0.0
			_step = 3
		3:
			if _t < 0.4:
				return
			me.request_quest("turn_in", "resonants_silence")
			_log("rivalry", q.rep("resonants") == 30 and q.rep("sauriens") == -5)
			_log("hint", q.hints.has("nageur_riviere"))
			world.save_world()
			_step = 9
