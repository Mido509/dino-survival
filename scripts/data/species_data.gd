class_name SpeciesData
extends Resource
## Data for one species. Adding a species = adding a .tres file, no code.

enum Era { TRIAS, JURASSIQUE, CRETACE }
enum Diet { HERBIVORE, CARNIVORE, PISCIVORE }
enum Role { MONTURE, RECOLTE, COMBAT, EXPLORATION, BASE }
enum Acquisition { CAPTURE, OEUF }

@export var id: StringName
@export var display_name: String
@export var era: Era = Era.TRIAS
@export var diet: Diet = Diet.CARNIVORE
@export var roles: Array[Role] = []
@export var acquisition: Acquisition = Acquisition.CAPTURE

@export_group("Stats")
@export var max_health: float = 50.0
@export var move_speed: float = 60.0  ## pixels / second
@export var attack_damage: float = 5.0
@export var aggressive: bool = false

@export_group("Capture")
## Base capture chance at near-zero health with a basic tool (0..1).
@export_range(0.0, 1.0) var capture_base: float = 0.6
## Capture tools this species responds to (ids of items).
@export var accepted_tools: Array[StringName] = [&"lasso"]

@export_group("Placeholder visuals")
@export var placeholder_color: Color = Color.WHITE
@export var placeholder_size: Vector2 = Vector2(16, 12)
