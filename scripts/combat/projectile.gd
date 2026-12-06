class_name Projectile
extends Node2D
## Arrow. Moves in a straight line on every peer (no sync needed);
## only the host checks hits and frees it (the spawner then removes it everywhere).

const HIT_RADIUS := 4.0

var dir := Vector2.RIGHT
var speed := 220.0
var max_range := 160.0
var damage := 7.0
var shooter_peer := 0
var _travelled := 0.0


func setup(node_name: String, pos: Vector2, d: Vector2, spd: float, rng: float, dmg: float, peer: int) -> Projectile:
	name = node_name
	position = pos
	dir = d.normalized()
	speed = spd
	max_range = rng
	damage = dmg
	shooter_peer = peer
	rotation = dir.angle()
	return self


func _physics_process(delta: float) -> void:
	var step := speed * delta
	position += dir * step
	_travelled += step
	if not multiplayer.is_server():
		return
	if _travelled >= max_range:
		queue_free()
		return
	for d in get_tree().get_nodes_in_group("dinos"):
		var dino := d as Dino
		if dino.is_tamed():
			continue
		if dino.global_position.distance_to(global_position) <= HIT_RADIUS + dino.species.placeholder_size.x * 0.4:
			var shooter := dino._find_player(shooter_peer)
			dino.take_hit(damage, shooter if shooter else self, dir * 20.0, true)   # arrows pierce armour
			if shooter:
				shooter.assist_target = dino
			queue_free()
			return
	for n in get_tree().get_nodes_in_group("resource_nodes"):
		var node := n as ResourceNode
		if not node.depleted and node.kind in ["arbre", "rocher"] and node.global_position.distance_to(global_position) <= node.radius():
			queue_free()   # arrows stop on trees and rocks
			return


func _draw() -> void:
	draw_line(Vector2(-5, 0), Vector2(3, 0), Color(0.55, 0.35, 0.15), 1.0)
	draw_line(Vector2(3, 0), Vector2(5, 0), Color(0.8, 0.8, 0.8), 1.0)
