class_name GuestTanks
extends Node3D
## Homes for the six tarantulas caught away from the farm: a row of small tanks hung from the dome's
## ceiling, either side of the middle lamp, in order of how far from Mars each was found. A tall home
## hangs by itself on the left. A shelf hangs there only once its spider is caught. Built from models the dome already has and plain shapes;
## Terrarium does the rest, from the species. Places, sizes and cards are [PLACEHOLDER].

## Species, the place along the row in metres, and the name card: who she is and where she came from.
## "card" is a card's own width, for a name too long for its board.
const GUESTS: Array[Dictionary] = [
	{ "id": "banded_regolith_runner", "x": -2.13, "long": LONGEST, "name": "RUNNER", "from": "Phobos" },
	{ "id": "low_g_titan_carapace", "x": -1.11, "long": LONGEST, "name": "TITAN", "from": "Deimos" },
	{ "id": "brass_glint_reticle", "x": 1.12, "name": "RETICLE", "from": "Deimos" },
	{ "id": "tin_can_drifter", "x": 1.96, "name": "DRIFTER", "from": "Asteroid Belt" },
	{ "id": "frostline_ember_knee", "x": 2.8, "card": 0.872, "name": "EMBER-KNEE", "from": "Outer moons" },
	# From Mars itself, so on a second shelf below the first of the row. (The status panel covers the
	# row's left end, and a lamp its right.)
	{ "id": "basalt_thermal_vent", "x": -2.13, "long": LONGEST, "below": 0.85, "name": "VENT", "from": "Lava Tubes" },
	# A climber's home is twice as tall, so it hangs over the left wall's stands, under the status panel.
	{ "id": "pinktoe", "x": -5.6, "below": 1.16, "back": 0.6, "long": 1.0, "name": "PINKTOE", "from": "Kestrel" },
]
const EXUVIA_MODEL: String = "res://assets/voxels/tarantula_exuvia.glb"
const SKEIN_MODEL: String = "res://assets/voxels/tarantula_silk_skein.glb"
const VOXEL: float = 0.05
## Those of the row live on or in the ground, so their tanks are long. The left end has the most room.
const LONG: float = 1.13
const LONGEST: float = 1.36
## How high the click box of a long tank is, and a tall home's height in voxels of its model.
const LOW: float = 0.6
const TALL_VOXELS: float = 12.0
## A board's height and depth, and how much longer than its tank it is.
const BOARD_SIZE := Vector3(0.01, 0.04, 0.8)
## How far the board sits toward the room, so that a finished spool has a place in front.
const BOARD_Z: float = 0.12
const CARD_HEIGHT: float = 0.265
## What part of the card's height each of its two lines may fill, the name above, and how far
## before the board they stand.
const NAME_PART: float = 0.56
const FROM_PART: float = 0.44
const CARD_OFF: float = 0.06
## The second line's letters, as a part of a sign's.
const FROM_SIZE: float = 0.72
## The rods go up out of the picture, to the dome's ceiling.
const ROD_LENGTH: float = 1.9
const ROD_WIDTH: float = 0.025
## In front, on the side toward the middle of the room: from the camera it would cover the next tank otherwise.
const SPOOL_AT := Vector3(0.22, 0.1, 0.4)
const SPOOL_RADIUS: float = 0.13

## Species id -> its tank.
var tanks: Dictionary[String, Terrarium] = {}


func _init() -> void:
	for guest: Dictionary in GUESTS:
		var tank: Terrarium = _tank(guest)
		tanks[guest["id"]] = tank
		add_child(tank)


func _ready() -> void:
	GameState.enclosures_changed.connect(refresh)
	refresh()


static func inspect_of(tank: Terrarium) -> Clickable:
	return tank.get_node("Inspect")


func refresh() -> void:
	for id: String in tanks:
		var caught: bool = GameState.is_caught(id)
		tanks[id].visible = caught
		if inspect_of(tanks[id]).enabled != caught:
			inspect_of(tanks[id]).enabled = caught


func _tank(guest: Dictionary) -> Terrarium:
	var id: String = guest["id"]
	var full_name: String = Substrates.species_name(id)
	var tank := Terrarium.new()
	tank.name = id.to_pascal_case()
	tank.species_id = id
	tank.position = Vector3(guest["x"], -float(guest.get("below", 0.0)), -float(guest.get("back", 0.0)))
	_hang_shelf(tank, guest)
	var glass: ModelSlot = _model("")  # Terrarium gives each its own home
	glass.model_scale = VOXEL * float(guest.get("long", LONG)) / TankRoom.STRETCH[TankRoom.habit_of(id)].x
	glass.name = "TankModel"  # Terrarium lays the bed by this name
	tank.add_child(glass)
	var spider := Node3D.new()
	spider.name = "Tarantula"
	# Terrarium itself adds a rare look, so nothing else may stand in that tank.
	if not RareSpiderLook.has_look(id):
		spider.add_child(PairingTank.spider(id))
	tank.add_child(spider)
	tank.tarantula = spider
	var husk := Node3D.new()
	husk.name = "Exuvia"
	husk.visible = false
	husk.add_child(_model(EXUVIA_MODEL))
	tank.add_child(husk)
	tank.exuvia = husk
	var led := MeshInstance3D.new()
	led.name = "StatusLED"
	var bulb := SphereMesh.new()
	bulb.radius = 0.03
	bulb.height = 0.06
	led.mesh = bulb
	tank.add_child(led)
	tank.status_led = led
	var lamp := OmniLight3D.new()
	lamp.name = "HeatLamp"
	lamp.light_color = Terrarium.LAMP_WARM
	lamp.light_energy = 0.3
	lamp.omni_range = 1.2
	var high: float = LOW
	if TankRoom.habit_of(id) == TankRoom.Habit.TREE:
		high = TALL_VOXELS * glass.model_scale * TankRoom.STRETCH[TankRoom.Habit.TREE].y
	lamp.position = Vector3(0.0, high - 0.1, 0.0)
	tank.add_child(lamp)
	tank.heat_lamp = lamp
	var box := BoxShape3D.new()
	# Seen from the side a tank reaches past its neighbor, so its box is a little shorter than it.
	box.size = Vector3(_outside(guest) - 0.09, high, 0.45)
	tank.add_child(_click("Inspect", "Inspect the " + full_name, box, Vector3(0.0, high / 2.0, 0.0)))
	var ball := SphereShape3D.new()
	ball.radius = SPOOL_RADIUS
	var spool: Clickable = _click("SpoolPickup", "Collect %s silk" % full_name, ball,
		SPOOL_AT * Vector3(-signf(guest["x"]), 1.0, 1.0))
	spool.visible = false
	var skein: ModelSlot = _model(SKEIN_MODEL)
	skein.model_scale = VOXEL * 0.8
	skein.position.y = -SPOOL_AT.y
	spool.add_child(skein)
	tank.add_child(spool)
	tank.spool_pickup = spool
	return tank


## How long the tank is from outside: 14 voxels of its model.
func _outside(guest: Dictionary) -> float:
	return 14.0 * VOXEL * float(guest.get("long", LONG))


static func card_width(guest: Dictionary) -> float:
	return float(guest.get("card", BOARD_SIZE.x + 14.0 * VOXEL * float(guest.get("long", LONG))))


## The board the tank stands on, its rods, and the name card along its front edge.
func _hang_shelf(tank: Terrarium, guest: Dictionary) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.16, 0.09)
	var board: Vector3 = BOARD_SIZE + Vector3(_outside(guest), 0.0, 0.0)
	_box(tank, board, Vector3(0.0, -board.y / 2.0, BOARD_Z), wood)
	var front: float = BOARD_Z + BOARD_SIZE.z / 2.0
	var card: float = card_width(guest)
	_box(tank, Vector3(card, CARD_HEIGHT, 0.03), Vector3(0.0, -CARD_HEIGHT / 2.0, front), wood)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.45, 0.42, 0.38)
	var rod: float = ROD_LENGTH + float(guest.get("below", 0.0))
	for side: float in [-1.0, 1.0]:
		_box(tank, Vector3(ROD_WIDTH, rod, ROD_WIDTH), Vector3(side * (board.x - ROD_WIDTH) / 2.0, rod / 2.0, -0.26), metal)
	tank.add_child(CardLine.new(guest["name"], Vector2(card, CARD_HEIGHT * NAME_PART), 1.0, Color(1.0, 0.86, 0.62), Vector3(0.0, -CARD_HEIGHT * NAME_PART * 0.5, front + CARD_OFF)))
	tank.add_child(CardLine.new(guest["from"], Vector2(card, CARD_HEIGHT * FROM_PART), FROM_SIZE, Color(0.85, 0.8, 0.72), Vector3(0.0, -CARD_HEIGHT * (1.0 - FROM_PART * 0.5), front + CARD_OFF)))


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)


func _model(path: String) -> ModelSlot:
	var slot := ModelSlot.new()
	slot.model_path = path
	slot.model_scale = VOXEL
	return slot


func _click(click_name: String, hint: String, shape: Shape3D, at: Vector3) -> Clickable:
	var click := Clickable.new()
	click.name = click_name
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = hint
	click.enabled = false
	click.position = at
	var collision := CollisionShape3D.new()
	collision.shape = shape
	click.add_child(collision)
	return click


## A line on a tank's card: a dome sign's letters and size (LabFloor.station_sign), or as large as its
## board holds. It lies on the board, so it isn't one of the signs that give way to each other.
class CardLine extends ZoomLabel:
	## A capital letter's height with its edge, as a part of the font's size.
	const TALL: float = 0.71 + EDGE_PART * 0.5
	var _room: Vector2
	var _part: float

	func _init(words: String, room: Vector2, part: float, color: Color, at: Vector3) -> void:
		text = words
		position = at
		_room = room
		_part = part
		LabFloor.dress(self, color)
		remove_from_group(GROUP)
		no_depth_test = false  # What stands before the board hides it.

	func _fit(camera: Camera3D) -> void:
		super(camera)
		# The letters fit the board; their dark edge may reach over its end.
		var full: Vector2 = Vector2(_words_px().x - outline_size * 0.5, font_size * TALL) * pixel_size * _base_scale.x
		scale = _base_scale * minf(scale.x / _base_scale.x * _part, minf(_room.x / full.x, _room.y / full.y))
