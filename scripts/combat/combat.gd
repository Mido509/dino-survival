class_name Combat
extends RefCounted
## Pure combat helpers, kept static for unit tests.


## True if a target at target_pos is hit by a melee swing from origin, aimed along aim.
static func in_melee_arc(origin: Vector2, aim: Vector2, target_pos: Vector2, target_radius: float, weapon: Dictionary) -> bool:
	var to := target_pos - origin
	var dist := to.length()
	if dist - target_radius > float(weapon.get("range", 0.0)):
		return false
	if dist < 6.0:
		return true   # point blank always hits
	var half_arc := deg_to_rad(float(weapon.get("arc", 90.0)) / 2.0)
	var angle := absf(aim.angle_to(to))
	# be generous for wide targets: allow the angle covered by the target's radius
	return angle <= half_arc + atan2(target_radius, dist)


## Damage actually applied; non-lethal weapons never take a target below 1 HP.
static func damage_for(weapon: Dictionary, target_health: float) -> float:
	var dmg := float(weapon.get("damage", 0.0))
	if bool(weapon.get("nonlethal", false)):
		return clampf(minf(dmg, target_health - 1.0), 0.0, dmg)
	return dmg
