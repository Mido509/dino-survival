class_name SpeciesData
extends Resource
## Data for one species. Adding a species = adding a .tres file, no code.

enum Era { TRIAS, JURASSIQUE, CRETACE }
enum Diet { HERBIVORE, CARNIVORE, PISCIVORE }
enum Role { MONTURE, RECOLTE, COMBAT, EXPLORATION, BASE }
enum Acquisition { CAPTURE, OEUF }
enum Activity { ALWAYS, DAY, NIGHT }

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
func peaceful_taming() -> bool:
	return diet == Diet.HERBIVORE

@export_group("Placeholder visuals")
@export var placeholder_color: Color = Color.WHITE
@export var placeholder_size: Vector2 = Vector2(16, 12)
