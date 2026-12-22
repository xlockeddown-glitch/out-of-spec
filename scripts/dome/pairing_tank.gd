class_name PairingTank
extends Node3D
## The pairing tank in the dome, drawn from GameState.pairing_state alone: the mother, the male on
## loan while they court, her egg sac, and a tray of slings waiting for Kestrel. Built from models the dome
## already has and plain shapes. Its light goes by the calibration dates, never by the true climate.
## Sizes and places are [PLACEHOLDER].

signal clicked

const HINT: String = "Pairing tank"
const VERB: String = "Raise a clutch"
const TANK_MODEL: String = "res://assets/voxels/terrarium.glb"
const RIG: Script = preload("res://scripts/world/tarantula_rig.gd")
## The dome's own models for each species' tank; the rare ones have RareSpiderLook, the rest the rig.
const MODELS: Dictionary = {
	"curlyhair": "res://assets/voxels/curlyhair.glb",
	"tin_can_drifter": "res://assets/voxels/curlyhair.glb",
	"crystal_weaver": "res://assets/voxels/curlyhair.glb",
	"terracotta_knee": "res://assets/voxels/mexican_redknee.glb",
	"frostline_ember_knee": "res://assets/voxels/mexican_redknee.glb",
	"orbital_silk_spinner": "res://assets/voxels/brazilian_black.glb",
}
const STAND_SIZE := Vector3(1.7, 0.75, 0.8)
const TANK_SCALE: float = 0.075
## A real tarantula wants room for three times her leg span, corner to corner of her stance (Ryan,
## Dec 22): along the ground for one that lives on it or under it, and upward for a climber.
const ROOM_SPANS: float = 3.0
## How far the dome's own tank model is stretched: longer for the ground, taller for a climber.
const LONG := Vector3(1.2, 1.0, 1.0)
const TALL := Vector3(1.0, 1.35, 1.0)
## The model's room in its own voxels: a bed 12 long with its top 3 up, and glass to 11 up.
const BED_LONG: float = 12.0
const BED_TOP: float = 3.0
const GLASS_TOP: float = 11.0
## The most slings the tray shows.
const TRAY: int = 6
## A grown male is the slighter of the two.
const MALE_SCALE: float = 0.8
## Seconds between looks at the clock.
const LOOK_S: float = 0.5

var click: Clickable
var _tank := ModelSlot.new()
var _pair := Node3D.new()
var _sac := MeshInstance3D.new()
var _tray := Node3D.new()
var _led_mat := StandardMaterial3D.new()
var _shown: Array = []
var _until_look: float = 0.0


func _ready() -> void:
	var stand := CSGBox3D.new()
	stand.name = "Stand"
	stand.size = STAND_SIZE
	stand.position.y = STAND_SIZE.y / 2.0
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.16, 0.09)
	stand.material = wood
	add_child(stand)
	_tank.name = "TankModel"
	_tank.model_path = TANK_MODEL
	_tank.model_scale = TANK_SCALE
	_tank.emit_energy_overrides = { "emit_heat_lamp": 0.5 }
	_tank.position = Vector3(-0.2, STAND_SIZE.y, 0.0)
	_tank.scale = LONG
	add_child(_tank)
	_pair.name = "Pair"
	add_child(_pair)
	_sac.name = "EggSac"
	var ball := SphereMesh.new()
	ball.radius = 0.075
	ball.height = 0.13
	_sac.mesh = ball
	var silk := StandardMaterial3D.new()
	silk.albedo_color = Color(0.95, 0.93, 0.86)
	silk.roughness = 0.95
	_sac.material_override = silk
	add_child(_sac)
	_tray.name = "SlingTray"
	_tray.position = Vector3(0.68, STAND_SIZE.y, 0.12)
	add_child(_tray)
	var led := MeshInstance3D.new()
	led.name = "StatusLED"
	var bulb := SphereMesh.new()
	bulb.radius = 0.035
	bulb.height = 0.07
	led.mesh = bulb
	_led_mat.emission_enabled = true
	_led_mat.emission_energy_multiplier = ModelSlot.EMIT_ENERGY
	led.material_override = _led_mat
	led.position = Vector3(0.48, STAND_SIZE.y + 0.05, 0.36)
	add_child(led)
	var lamp := OmniLight3D.new()
	lamp.name = "HeatLamp"
	lamp.light_color = Terrarium.LAMP_WARM
	lamp.light_energy = 0.4
	lamp.omni_range = 1.4
	lamp.position = _tank.position + Vector3(0.0, 0.62, 0.14)
	add_child(lamp)
	var title := Label3D.new()
	title.name = "Title"
	title.text = "PAIRING TANK"
	title.pixel_size = 0.004
	title.font_size = 48
	title.modulate = Color(1.0, 0.86, 0.62)
	# Over the sling tray: the stand's front is behind the bench from the dome's camera.
	title.position = Vector3(1.25, STAND_SIZE.y + 0.42, -0.3)
	add_child(title)
	click = Clickable.new()
	click.name = "PairingTankClick"
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = HINT
	click.verb = VERB
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(STAND_SIZE.x, 1.5, STAND_SIZE.z)
	shape.shape = box
	shape.position.y = 0.75
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.pairing_changed.connect(refresh)
	GameState.calibration_recorded.connect(refresh.unbind(1))
	refresh()


## The days left and the due dates move with the clock, on a guest's screen too.
func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = LOOK_S
		_show_time()


func _show_time() -> void:
	var progress: String = Pairing.progress_text(GameState)
	click.hint = HINT if progress == "" else "%s: %s" % [HINT, progress]
	var in_date: bool = Pairing.judged(GameState).all(func(quantity: String) -> bool: return Pairing.instrument_problem(GameState, quantity) == "")
	var color: Color = DriftingSensor.COLOR_IN_BAND if in_date else DriftingSensor.COLOR_GUARDBAND
	_led_mat.albedo_color = color
	_led_mat.emission = color


func refresh() -> void:
	var state: Dictionary = GameState.pairing_state
	_sac.visible = state["stage"] == Pairing.SAC
	_show_time()
	var babies: Array[String] = []
	for key: Variant in state["slings"]:
		var line_of: PackedStringArray = str(key).split("+")
		for i: int in int(state["slings"][key]):
			if babies.size() < TRAY:
				babies.append(line_of[i % line_of.size()])
	var courting: bool = state["stage"] == Pairing.COURTING
	var now: Array = [state["parents"].duplicate(), courting, babies]
	if now == _shown:
		return
	_shown = now
	for old: Node in _pair.get_children() + _tray.get_children():
		old.get_parent().remove_child(old)
		old.queue_free()
	var mother: String = "" if (state["parents"] as Array).is_empty() else str(state["parents"][0])
	_furnish(climbs(mother))
	if mother != "":
		for i: int in 2 if courting else 1:
			var one: Node3D = spider(mother)
			# Clear of the rocks on the left. Side by side and turned toward each other while they court; then she has it to herself.
			one.position = Vector3((-0.06 if i == 0 else 0.32) if courting else 0.06, 0.0, 0.0)
			one.rotation.y = PI + ((-0.5 if i == 0 else 0.5) if courting else -0.3)
			_pair.add_child(one)
			one.scale *= fit(one, room()) * (MALE_SCALE if i == 1 else 1.0)
			one.global_position.y += _pair.global_position.y - _feet(one)
	for i: int in babies.size():
		var baby: Node3D = spider(babies[i])
		@warning_ignore("integer_division")
		baby.position = Vector3(-0.09 + 0.18 * (i % 2), 0.01, -0.2 + 0.19 * (i / 2))
		baby.rotation.y = PI + 0.7 * (i - 2)
		baby.scale *= 0.22 if MODELS.has(babies[i]) else 0.33
		_tray.add_child(baby)


## A long tank for one that lives on the ground or in it, a tall one for a climber.
func _furnish(tall: bool) -> void:
	_tank.scale = TALL if tall else LONG
	_pair.position = _tank.position + Vector3(0.0, BED_TOP * TANK_SCALE * _tank.scale.y, 0.04)
	_sac.position = _pair.position + Vector3(0.2, 0.05, 0.17)


## STUB
static func climbs(species_id: String) -> bool:
	return species_id == "crystal_weaver"


## The room she has the way she needs it, in metres.
func room() -> float:
	if _tank.scale == TALL:
		return (GLASS_TOP - BED_TOP) * TANK_SCALE * TALL.y
	return BED_LONG * TANK_SCALE * LONG.x


## What to scale a spider in the tree by, so that `room_m` is at least three of her leg spans.
static func fit(look: Node3D, room_m: float) -> float:
	var span: float = leg_span(look)
	return minf(1.0, room_m / ROOM_SPANS / span) if span > 0.0 else 1.0


## Her leg span as she stands: the farthest two points of her are apart, seen from above. In metres.
static func leg_span(look: Node3D) -> float:
	var points := PackedVector2Array()
	for corner: Vector3 in _corners(look):
		points.append(Vector2(corner.x, corner.z))
	var hull: PackedVector2Array = Geometry2D.convex_hull(points)
	var span: float = 0.0
	for a: Vector2 in hull:
		for b: Vector2 in hull:
			span = maxf(span, a.distance_to(b))
	return span


## How high her feet are: some of the models have their middle at the origin.
static func _feet(look: Node3D) -> float:
	var low: float = INF
	for corner: Vector3 in _corners(look):
		low = minf(low, corner.y)
	return low if is_finite(low) else look.global_position.y


## Every corner she is drawn with, in the world.
static func _corners(look: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for part: Node in look.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh.mesh != null:
			out.append_array(mesh.global_transform * mesh.mesh.get_faces())
	return out


## A species as its own tank shows it.
static func spider(species_id: String) -> Node3D:
	if RareSpiderLook.has_look(species_id):
		return RareSpiderLook.build(species_id)
	if not MODELS.has(species_id):
		var rig: Node3D = RIG.new()
		rig.scale = Vector3.ONE * 0.75
		return rig
	var slot := ModelSlot.new()
	slot.model_path = MODELS[species_id]
	slot.model_scale = 0.05
	return slot
