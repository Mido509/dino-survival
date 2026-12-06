class_name DinoRecord
extends Resource
## Standalone save record for one captured dino.
## Design rule: a dino can be exported from one world and imported into another
## later without refactoring, so it carries its own unique id and a STABLE owner id
## (Steam ID), never the network peer id of the session.

enum Access { TEAM, PRIVATE }

@export var uid: String = ""
@export var species_id: StringName
@export var owner_stable_id: String = ""   ## e.g. Steam ID as string
@export var nickname: String = ""
@export var level: int = 1
@export var traits: Array[StringName] = []
@export var access: Access = Access.TEAM
@export var health: float = -1.0           ## -1 = full
## Why the dino is in the ship: "" (in the field), "ko" (knocked out), "owner_away" (owner left).
@export var stasis: String = ""
## Knocked out: seconds left before it is back on its feet at the ship.
@export var ko_left: float = 0.0


static func create(species: StringName, owner: String) -> DinoRecord:
	var r := DinoRecord.new()
	r.uid = _new_uid()
	r.species_id = species
	r.owner_stable_id = owner
	return r


static func _new_uid() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	return bytes.hex_encode()


## Who may ride / command this dino.
func can_use(stable_id: String) -> bool:
	return access == Access.TEAM or stable_id == owner_stable_id


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"uid": uid,
		"species_id": String(species_id),
		"owner_stable_id": owner_stable_id,
		"nickname": nickname,
		"level": level,
		"traits": traits.map(func(t): return String(t)),
		"access": "team" if access == Access.TEAM else "private",
		"health": health,
		"stasis": stasis,
		"ko_left": ko_left,
	}


static func from_dict(d: Dictionary) -> DinoRecord:
	var r := DinoRecord.new()
	r.uid = d.get("uid", _new_uid())
	r.species_id = StringName(d.get("species_id", ""))
	r.owner_stable_id = d.get("owner_stable_id", "")
	r.nickname = d.get("nickname", "")
	r.level = int(d.get("level", 1))
	var t: Array[StringName] = []
	for s in d.get("traits", []):
		t.append(StringName(s))
	r.traits = t
	r.access = Access.PRIVATE if d.get("access", "team") == "private" else Access.TEAM
	r.health = float(d.get("health", -1.0))
	r.stasis = d.get("stasis", "")
	r.ko_left = float(d.get("ko_left", 0.0))
	return r
