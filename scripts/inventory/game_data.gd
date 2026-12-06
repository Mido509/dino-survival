class_name GameData
extends RefCounted
## Read-only access to the JSON data files (items, recipes, resource nodes).
## Content stays in data: balancing = editing JSON, no code.

static var _cache := {}


static func _load(name: String) -> Dictionary:
	if not _cache.has(name):
		var f := FileAccess.open("res://data/%s.json" % name, FileAccess.READ)
		_cache[name] = JSON.parse_string(f.get_as_text()) if f else {}
	return _cache[name]


static func items() -> Dictionary:
	return _load("items")


static func recipes() -> Dictionary:
	return _load("recipes")


static func resource_nodes() -> Dictionary:
	return _load("resource_nodes")


## Hunger settings (data/survival.json).
static func survival() -> Dictionary:
	return _load("survival")


## Fauna settings (data/fauna.json): allies, elites, groups, mini-bosses.
static func fauna() -> Dictionary:
	return _load("fauna")


## Boss settings (data/boss.json), by species id.
static func boss(id: String) -> Dictionary:
	return _load("boss").get(id, {})


## Food values of an item ({hunger, hp, sated_s}), empty if it cannot be eaten.
static func food(id: String) -> Dictionary:
	return items().get(id, {}).get("food", {})


## Name of an item in the player's language.
static func item_name(id: StringName) -> String:
	return Lang.t(items().get(String(id), {}).get("name", String(id)))


static func recipe_for_key(key: int) -> String:
	for id in recipes():
		if int(recipes()[id].get("key", -1)) == key:
			return id
	return ""


## Weapon stats for an item id ("poing" when unarmed). Empty dict if not a weapon.
static func weapon(id: String) -> Dictionary:
	return items().get(id, {}).get("weapon", {})


## Weapon family of an item (lance_cuivre -> lance); the item itself when it has none.
static func family(id: String) -> String:
	return String(items().get(id, {}).get("family", id))


static func is_weapon(id: String) -> bool:
	return not weapon(id).is_empty()


static func structures() -> Dictionary:
	return _load("structures")


## Station a recipe needs ("" = by hand).
static func recipe_station(recipe_id: String) -> String:
	return recipes().get(recipe_id, {}).get("station", "")


static func station_name(station: String) -> String:
	return Lang.t("À la main" if station == "" else structures().get(station, {}).get("name", station))



static func eras_index() -> Dictionary:
	var f := FileAccess.open("res://data/eras/index.json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


static func era_name(id: String) -> String:
	var f := FileAccess.open("res://data/eras/%s.json" % id, FileAccess.READ)
	return Lang.t(JSON.parse_string(f.get_as_text())["name"]) if f else id
