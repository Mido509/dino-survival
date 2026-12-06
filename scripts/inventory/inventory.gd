class_name Inventory
extends RefCounted
## A player's inventory. Lives on the host; the owner receives a copy to display.

var items := {}   # item id (String) -> count


func count(id: String) -> int:
	return int(items.get(id, 0))


func add(id: String, n: int = 1) -> void:
	if n > 0:
		items[id] = count(id) + n


func remove(id: String, n: int = 1) -> bool:
	if count(id) < n:
		return false
	items[id] = count(id) - n
	if items[id] == 0:
		items.erase(id)
	return true


func can_craft(recipe_id: String) -> bool:
	var r: Dictionary = GameData.recipes().get(recipe_id, {})
	if r.is_empty():
		return false
	for input in r["inputs"]:
		if count(input) < int(r["inputs"][input]):
			return false
	return true


## Returns true if crafted. Consumes inputs atomically.
func craft(recipe_id: String) -> bool:
	if not can_craft(recipe_id):
		return false
	var r: Dictionary = GameData.recipes()[recipe_id]
	for input in r["inputs"]:
		remove(input, int(r["inputs"][input]))
	add(recipe_id, int(r.get("count", 1)))
	return true


func has_tool(tool: String) -> bool:
	for id in items:
		if GameData.items().get(id, {}).get("tool", "") == tool:
			return true
	return false


## Best tier of a tool kind carried (0 = none). Items without a tier count as tier 1.
func tool_tier(tool: String) -> int:
	var best := 0
	for id in items:
		var def: Dictionary = GameData.items().get(id, {})
		if def.get("tool", "") == tool and count(id) > 0:
			best = maxi(best, int(def.get("tier", 1)))
	return best


## Tier of the best lethal weapon carried (1 stone, 2 copper, 3 iron); fists count as 1.
func best_weapon_tier() -> int:
	var best := 1
	for id in items:
		if count(id) <= 0:
			continue
		var def: Dictionary = GameData.items().get(id, {})
		if def.has("weapon") and not bool(def["weapon"].get("nonlethal", false)):
			best = maxi(best, int(def.get("tier", 1)))
	return best


## Best item of a weapon family carried ("lance" -> lance_fer, lance_cuivre or lance), "" if none.
func best_of_family(family: String) -> String:
	var best := ""
	var best_t := -1
	for id in items:
		if count(id) <= 0:
			continue
		var def: Dictionary = GameData.items().get(id, {})
		if String(def.get("family", id)) == family and def.has("weapon"):
			var t := int(def.get("tier", 1))
			if t > best_t:
				best = id
				best_t = t
	return best


## Best ammunition of a kind carried ("fleche" -> fleche_cuivre before fleche), "" if none.
func best_ammo(kind: String) -> String:
	var best := ""
	var best_b := -INF
	for id in items:
		var def: Dictionary = GameData.items().get(id, {})
		if def.get("ammo_of", "") == kind and count(id) > 0 and float(def.get("damage_bonus", 0)) > best_b:
			best = id
			best_b = float(def.get("damage_bonus", 0))
	return best


func to_dict() -> Dictionary:
	return items.duplicate()
