class_name Quests
extends RefCounted
## Quests of the three peoples, shared by the group (host owns them, clients get copies).
## A quest is offered by one villager, accepted, then handed in to the same villager once its
## objective is met. Objectives: "bring" items (taken from the player who hands in), "kill" a number
## of a species after accepting, "codex" / "codex_all" (journal level reached). Rewards: reputation
## with the people (some quests cost reputation with another), items, a hint on a hidden species.
## Definitions in data/quests.json.

static var _data := {}

var state := {}        # quest id -> {"s": "active" | "done", "kills": n}
var reputation := {}   # people id -> int
var hints: Array = []  # hint ids, in the order they were found


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests.json"))
	return _data


static func def(qid: String) -> Dictionary:
	return data()["quests"].get(qid, {})


## Quests a villager gives.
static func of_giver(people: String, giver: String) -> Array[String]:
	var out: Array[String] = []
	for qid in data()["quests"]:
		var q: Dictionary = data()["quests"][qid]
		if q["people"] == people and q["giver"] == giver:
			out.append(qid)
	return out


func rep(people: String) -> int:
	return int(reputation.get(people, 0))


static func rep_label(value: int) -> String:
	var out := ""
	for lv in data()["reputation_levels"]:
		if value >= int(lv[0]):
			out = lv[1]
	return Lang.t(out if out != "" else "hostile")


func status(qid: String) -> String:
	return state.get(qid, {}).get("s", "")


## Can the group take this quest now?
func can_accept(qid: String) -> bool:
	var q := def(qid)
	return not q.is_empty() and status(qid) == "" and rep(q["people"]) >= int(q.get("requires", 0))


func accept(qid: String) -> bool:
	if not can_accept(qid):
		return false
	state[qid] = {"s": "active", "kills": 0}
	return true


## Host: a wild dino of this species was killed by the group.
func on_kill(species: String) -> void:
	for qid in state:
		var o: Dictionary = def(qid)["objective"]
		if state[qid]["s"] == "active" and o["type"] == "kill" and o["species"] == species:
			state[qid]["kills"] = int(state[qid]["kills"]) + 1


## Is the objective met? `items` = inventory counts of the player handing in.
func met(qid: String, items: Dictionary, codex: Codex) -> bool:
	if status(qid) != "active":
		return false
	var o: Dictionary = def(qid)["objective"]
	match o["type"]:
		"bring":
			for id in o["items"]:
				if int(items.get(id, 0)) < int(o["items"][id]):
					return false
			return true
		"kill":
			return int(state[qid]["kills"]) >= int(o["count"])
		"codex":
			return codex.level(o["species"]) >= int(o["level"])
		"codex_all":
			return (o["species"] as Array).all(func(s): return codex.level(s) >= int(o["level"]))
	return false


## Objective as text, with the progress.
func progress_text(qid: String, items: Dictionary, codex: Codex) -> String:
	var o: Dictionary = def(qid)["objective"]
	match o["type"]:
		"bring":
			var parts: Array[String] = []
			for id in o["items"]:
				parts.append("%s %d/%d" % [GameData.item_name(StringName(id)), mini(int(items.get(id, 0)), int(o["items"][id])), int(o["items"][id])])
			return Lang.t("Rapporter : ") + ", ".join(parts)
		"kill":
			return Lang.t("Chasser %s : %d/%d") % [_species_name(o["species"]), mini(int(state.get(qid, {}).get("kills", 0)), int(o["count"])), int(o["count"])]
		"codex":
			return Lang.t("Journal : %s %s") % [_species_name(o["species"]), Lang.t("observé" if int(o["level"]) == 1 else "complet")]
		"codex_all":
			return Lang.t("Journal : observer ") + ", ".join((o["species"] as Array).map(func(s): return _species_name(s)))
	return ""


static func _species_name(sid: String) -> String:
	var sp: SpeciesData = load("res://data/species/%s.tres" % sid)
	return sp.display_name if sp else sid


## Hands the quest in (call met() first). Returns the items to give and to take from the player.
func turn_in(qid: String) -> Dictionary:
	var q := def(qid)
	var r: Dictionary = q["reward"]
	state[qid]["s"] = "done"
	reputation[q["people"]] = rep(q["people"]) + int(r.get("reputation", 0))
	for other in r.get("penalty", {}):
		reputation[other] = rep(other) - int(r["penalty"][other])
	if r.has("hint") and not hints.has(r["hint"]):
		hints.append(r["hint"])
	var take := {}
	if q["objective"]["type"] == "bring":
		take = q["objective"]["items"]
	return {"give": r.get("items", {}), "take": take}


func to_dict() -> Dictionary:
	return {"state": state.duplicate(true), "reputation": reputation.duplicate(), "hints": hints.duplicate()}


func load_dict(d: Dictionary) -> void:
	state = d.get("state", {}).duplicate(true)
	reputation = d.get("reputation", {}).duplicate()
	for k in reputation:
		reputation[k] = int(reputation[k])
	hints = d.get("hints", []).duplicate()
