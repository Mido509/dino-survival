class_name Codex
extends RefCounted
## The expedition's field journal, shared by the whole group (host owns it, clients get copies).
## Each species or plant has a level: 0 unknown, 1 observed (partial entry), 2 complete.
## Fauna: observed by staying near it a moment; complete when tamed, or when a sample taken from a
## kill is analysed in the ship's lab (one at a time, takes time and ship energy). Boss samples need
## the lab upgrade. Flora: complete on first harvest. Tuning in data/codex.json.

const OBSERVED := 1
const COMPLETE := 2
const SAMPLE_PREFIX := "echantillon_"

static var _data := {}

var entries := {}   # id -> level ("coelophysis", "flore:arbre")
var lab_level := 1
var lab := {}       # {sample, left, total} while an analysis runs


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/codex.json"))
	return _data


static func sample_of(species_id: String) -> String:
	return SAMPLE_PREFIX + species_id


static func species_of_sample(item_id: String) -> String:
	return item_id.substr(SAMPLE_PREFIX.length()) if item_id.begins_with(SAMPLE_PREFIX) else ""


static func flora_id(kind: String) -> String:
	return "flore:" + kind


static func is_flora(kind: String) -> bool:
	return data()["flora"].has(kind)


func level(id: String) -> int:
	return int(entries.get(id, 0))


## Returns true when this raised the entry to "observed".
func observe(id: String) -> bool:
	if level(id) >= OBSERVED:
		return false
	entries[id] = OBSERVED
	return true


## Returns true when the entry was not complete yet.
func complete(id: String) -> bool:
	if level(id) >= COMPLETE:
		return false
	entries[id] = COMPLETE
	return true


func busy() -> bool:
	return not lab.is_empty()


func cost_of(is_boss: bool) -> float:
	return float(data()["lab"]["energy"]["boss" if is_boss else "normal"])


## Why this sample cannot be analysed now ("" = it can).
func refusal(item_id: String, is_boss: bool, energy: float) -> String:
	var sid := species_of_sample(item_id)
	if sid == "":
		return "Ce n'est pas un échantillon"
	if busy():
		return "Le labo analyse déjà un échantillon"
	if level(sid) >= COMPLETE:
		return "Cette espèce est déjà documentée"
	if is_boss and lab_level < int(data()["lab"]["boss_level"]):
		return "Il faut améliorer le labo pour analyser un spécimen de boss"
	if energy < cost_of(is_boss):
		return Lang.t("Pas assez d'énergie (%d nécessaires)") % int(cost_of(is_boss))
	return ""


## Starts an analysis (call refusal() first). Returns the energy it costs.
func start(item_id: String, is_boss: bool) -> float:
	var secs := float(data()["lab"]["seconds"]["boss" if is_boss else "normal"])
	lab = {"sample": item_id, "left": secs, "total": secs}
	return cost_of(is_boss)


## Advances the analysis. Returns the species id it just completed, or "".
func tick(delta: float) -> String:
	if lab.is_empty():
		return ""
	lab["left"] = float(lab["left"]) - delta
	if float(lab["left"]) > 0.0:
		return ""
	var sid := species_of_sample(lab["sample"])
	lab = {}
	complete(sid)
	return sid


func progress() -> float:
	return 0.0 if lab.is_empty() else 1.0 - float(lab["left"]) / maxf(1.0, float(lab["total"]))


## Completed / known entries among a list of ids.
func count(ids: Array, at_least: int) -> int:
	return ids.filter(func(i): return level(i) >= at_least).size()


func to_dict() -> Dictionary:
	return {"entries": entries.duplicate(), "lab_level": lab_level, "lab": lab.duplicate()}


func load_dict(d: Dictionary) -> void:
	entries = d.get("entries", {}).duplicate()
	for k in entries:
		entries[k] = int(entries[k])
	lab_level = int(d.get("lab_level", 1))
	lab = d.get("lab", {}).duplicate()
