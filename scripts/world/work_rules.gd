class_name WorkRules
extends RefCounted
## Production of dinos at a work post (data/work.json). Pure functions, so they can be unit-tested.
## A worker produces from the first role of its species that has an entry in "roles".
## Away from the post (offline, or in another era) production is computed on return:
## capped in time and by stock, and part of it is lost to raids unless the post is protected.

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/work.json"))
	return _data


static func species(id: StringName) -> SpeciesData:
	return load("res://data/species/%s.tres" % id) as SpeciesData


## The role entry this species works with, or {} if it does nothing.
static func role_of(sp: SpeciesData) -> Dictionary:
	for r in sp.roles:
		var e: Dictionary = data()["roles"].get(str(r), {})
		if not e.is_empty():
			return e
	return {}


## Items per minute for one worker in a biome: {item: rate}.
static func rates(sp: SpeciesData, biome: String) -> Dictionary:
	var role := role_of(sp)
	if role.is_empty():
		return {}
	var parts: Dictionary = {}
	if role.has("by_biome"):
		parts[role["by_biome"].get(biome, "fibre")] = 3
		for k in role.get("extra", {}):
			parts[k] = parts.get(k, 0) + int(role["extra"][k])
	else:
		parts = role["items"].duplicate()
	var total := 0.0
	for k in parts:
		total += float(parts[k])
	var out := {}
	for k in parts:
		out[k] = float(role["per_minute"]) * float(parts[k]) / total
	return out


static func is_guard(sp: SpeciesData) -> bool:
	return bool(role_of(sp).get("guard", false))


## Share of aggressive species in a biome's spawn weights (0 = safe, 1 = only predators).
static func danger(biome_def: Dictionary) -> float:
	var total := 0.0
	var bad := 0.0
	for id in biome_def.get("species", {}):
		var w := float(biome_def["species"][id])
		total += w
		if species(StringName(id)).aggressive:
			bad += w
	return bad / total if total > 0.0 else 0.0


## Fraction of the production kept while nobody is around.
static func kept_share(biome_danger: float, enclosed: bool, guarded: bool) -> float:
	var p: Dictionary = data()["protection"]
	var exposure := float(p["enclosed"]) if enclosed else (float(p["guard"]) if guarded else float(p["open"]))
	return clampf(1.0 - biome_danger * exposure, 0.0, 1.0)


## Adds `minutes` of production to `stock` (in place) and returns what was added.
## `rates` is the summed {item: per minute} of the workers; `progress` keeps the fractions.
static func produce(stock: Dictionary, progress: Dictionary, rates_sum: Dictionary, minutes: float, share := 1.0) -> Dictionary:
	var cap := int(data()["stock_cap"])
	var added := {}
	for k in rates_sum:
		progress[k] = float(progress.get(k, 0.0)) + float(rates_sum[k]) * minutes * share
		var whole := int(floor(progress[k]))
		if whole <= 0:
			continue
		var room := cap - stock_total(stock)
		var n := mini(whole, maxi(room, 0))
		progress[k] -= whole   # beyond the cap, production is lost
		if n > 0:
			stock[k] = int(stock.get(k, 0)) + n
			added[k] = n
	return added


static func stock_total(stock: Dictionary) -> int:
	var t := 0
	for k in stock:
		t += int(stock[k])
	return t


static func offline_minutes(seconds: float) -> float:
	return minf(seconds, float(data()["offline_cap_hours"]) * 3600.0) / 60.0
