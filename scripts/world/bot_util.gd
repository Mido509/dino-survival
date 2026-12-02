class_name BotUtil
extends RefCounted
## Shared helpers for the test bots.


## Returns a move direction to get within range of a station of this kind, placing one if
## the player carries it. Vector2.ZERO = already in range (craft now). null-like INF = impossible.
static func go_to_station(me: Player, world: Node, kind: String, item_id: String) -> Vector2:
	if world.near_station(me.position, kind):
		return Vector2.ZERO
	var best: Node2D = null
	var best_d := INF
	for s in world.structures_root.get_children():
		if (s as Structure).kind == kind and (s as Node2D).position.distance_to(me.position) < best_d:
			best = s
			best_d = (s as Node2D).position.distance_to(me.position)
	if best:
		return (best.position - me.position).normalized()
	if int(me.inv_view.get(item_id, 0)) > 0:
		me.request_place(item_id)
		return Vector2(0.001, 0)   # wait for the placement
	return Vector2.INF
