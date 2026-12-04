class_name SpeciesData
extends Resource
## Data for one species. Adding a species = adding a .tres file, no code.

enum Era { TRIAS, JURASSIQUE, CRETACE }
enum Diet { HERBIVORE, CARNIVORE, PISCIVORE }
enum Role { MONTURE, RECOLTE, COMBAT, EXPLORATION, BASE }
enum Acquisition { CAPTURE, OEUF }
enum Activity { ALWAYS, DAY, NIGHT }
enum Habitat { LAND, WATER, AIR, OCEAN }

@export var id: StringName
@export var display_name: String
@export var era: Era = Era.TRIAS
@export var diet: Diet = Diet.CARNIVORE
@export var roles: Array[Role] = []
@export var acquisition: Acquisition = Acquisition.CAPTURE
## When it can be met in the wild (spawns only at that time).
@export var activity: Activity = Activity.ALWAYS

@export_group("Stats")
@export var max_health: float = 50.0
@export var move_speed: float = 60.0  ## pixels / second
@export var attack_damage: float = 5.0
@export var aggressive: bool = false
## Herbivores: chance to flee when hit (Eoraptor 1.0 = always, Desmatosuchus 0.0 = never).
@export_range(0.0, 1.0) var flee_chance: float = 0.5
## Herbivores: fight back when hit instead of fleeing (armored species).
@export var retaliates: bool = false

@export_group("Taming")
## Carnivores: base taming chance once weakened (0..1). Herbivores are tamed peacefully.
@export_range(0.0, 1.0) var capture_base: float = 0.6
## Optional special brew for this species. Empty = the brew of its diet.
@export var special_brew: StringName = &""


## Brew that tames this species: special recipe if any, else the diet recipe.
func brew_id() -> StringName:
	if special_brew != &"":
		return special_brew
	match diet:
		Diet.HERBIVORE:
			return &"breuvage_herbivore"
		Diet.CARNIVORE:
			return &"breuvage_carnivore"
		_:
			return &"breuvage_piscivore"


## Herbivores can be tamed without being weakened.
func texture() -> Texture2D:
	var path := "res://assets/dinos/%s.png" % id
	return load(path) if ResourceLoader.exists(path) else null


func peaceful_taming() -> bool:
	return diet == Diet.HERBIVORE

@export_group("Atlas")
## Number in the Trias atlas (journal order), and the atlas text shown in the journal.
@export var atlas_no: int = 0
@export var size_text: String = ""
@export var diet_text: String = ""
@export var fossils: String = ""
@export var period: String = ""
@export_multiline var description: String = ""
## Known only from fragments: its look in game is a guess.
@export var fragmentary: bool = false
## LAND walks, WATER stays in rivers and ponds, OCEAN in the sea, AIR flies over everything.
@export var habitat: Habitat = Habitat.LAND
@export var tameable: bool = true
## Hidden species: spawn rule id ("" = ordinary species, see World.hidden_rules).
@export var hidden: String = ""
## Sprite scale in game (sprites live in assets/dinos/<id>.png).
@export var sprite_scale: float = 1.0

@export_group("Placeholder visuals")
@export var placeholder_color: Color = Color.WHITE
@export var placeholder_size: Vector2 = Vector2(16, 12)


## Big predators: deadly face to face, the player is meant to run from them early on
## (rare near the ship, slower than a walking player).
func is_apex() -> bool:
	return aggressive and attack_damage >= 12.0
