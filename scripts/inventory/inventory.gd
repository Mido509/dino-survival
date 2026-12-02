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


func to_dict() -> Dictionary:
	return items.duplicate()
