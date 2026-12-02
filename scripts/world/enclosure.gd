class_name Enclosure
extends RefCounted
## Is an area fully closed by walls? Cells are 16 px; walls sit on cell edges.
## Edge (x, y, 0): horizontal, between cell (x, y-1) and (x, y).
## Edge (x, y, 1): vertical, between cell (x-1, y) and (x, y).
## Gates count as closed (wild dinos cannot pass them).


## Flood-fills from start_cell. Returns {enclosed: bool, cells: int}.
## Not enclosed if the fill escapes past max_cells or reaches the map border.
static func check(walls: Dictionary, start_cell: Vector2i, map_cells: Vector2i, max_cells: int = 1500) -> Dictionary:
	var seen := {start_cell: true}
	var todo: Array[Vector2i] = [start_cell]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if c.x <= 0 or c.y <= 0 or c.x >= map_cells.x - 1 or c.y >= map_cells.y - 1:
			return {"enclosed": false, "cells": seen.size()}
		if seen.size() > max_cells:
			return {"enclosed": false, "cells": seen.size()}
		var moves := [
			[Vector2i(1, 0), Vector3i(c.x + 1, c.y, 1)],
			[Vector2i(-1, 0), Vector3i(c.x, c.y, 1)],
			[Vector2i(0, 1), Vector3i(c.x, c.y + 1, 0)],
			[Vector2i(0, -1), Vector3i(c.x, c.y, 0)],
		]
		for m in moves:
			var n: Vector2i = c + m[0]
			if walls.has(m[1]) or seen.has(n):
				continue
			seen[n] = true
			todo.append(n)
	return {"enclosed": true, "cells": seen.size()}


static func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / Structure.GRID), floori(pos.y / Structure.GRID))
