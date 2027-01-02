class_name DisplayTank
extends Node3D
## A tank whose spider is only there to look at. She is the size her tank has room for (TankRoom).

@export var species_id: String = ""


func _ready() -> void:
	var tank: ModelSlot = $TankModel
	TankRoom.furnish(tank, species_id)
	var spider: Node3D = PlushSpider.instead_of($SpiderModel, species_id)
	TankRoom.settle(spider, tank, species_id)
	spider.position = TankRoom.home(tank, species_id)
	_her = spider
	_faces = spider.rotation.y
	_habits = SpiderHabits.new(tank, species_id, TankRoom.leg_span(spider), SpiderHabits.feet_of(spider, 0.0))
	HomeDress.keep(self, tank, species_id)


# --- By day beside her hide, at dusk out in the open (SpiderHabits) ---

var _her: Node3D
var _faces: float = 0.0
var _habits: SpiderHabits


func _process(delta: float) -> void:
	var dish := get_node_or_null(^"SpiderDish") as SpiderDish
	if dish != null and dish._moved:
		return
	var calm: bool = not SpiderCare.has_meal(GameState, species_id) and not SpiderCare.has_loose(GameState, species_id)
	if _habits.step(delta, calm, calm and SpiderHabits.lens_near(self)):
		_her.position = _habits.at
		_her.rotation.y = _faces + deg_to_rad(_habits.turn)
	if _her is PlushSpider:
		(_her as PlushSpider).pace = _habits.pace
