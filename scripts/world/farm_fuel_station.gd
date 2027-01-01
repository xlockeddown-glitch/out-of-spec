class_name FarmFuelStation
extends Node3D
## The farm's fuel tank, pump and prover can as world props (slice 375).
## The tank and the pump are solid; the prover can sits on a crate beside the pump.
## The pump's +Z face shows the meter's last run. Read-only view of GameState.

const TANK_MODEL: String = "res://assets/voxels/farm_fuel_tank.glb"
const PUMP_MODEL: String = "res://assets/voxels/farm_fuel_pump.glb"
const PROVER_MODEL: String = "res://assets/voxels/prover_can.glb"
## 0.05 m voxels, like the fuel can.
const MODEL_SCALE: float = 0.05
## Footprints and heights of the models, in meters (x, height, z).
const TANK_SIZE := Vector3(2.0, 1.4, 1.1)
const PUMP_SIZE := Vector3(0.6, 1.5, 0.5)
## Same layers as Bram's fuel stand: rovers and walkers both stop at it.
const SOLID_LAYER: int = 5
## [PLACEHOLDER] The prover's crate, on the pump's +X side.
const CRATE_OFFSET := Vector3(0.6, 0.0, 0.0)
const CRATE_SIZE := Vector3(0.45, 0.4, 0.45)
## [PLACEHOLDER] Meter readout on the pump's +Z face.
const READOUT_AT := Vector3(0.0, 1.2, 0.27)
const READOUT_PIXEL_M: float = 0.004
const READOUT_FONT: int = 28

## Liters the meter showed on its last run (0 until it runs).
var meter_l: float = 0.0

## Optional injected farm state for tests; defaults to GameState.
var _farm: Node = null
var _readout: Label3D
var _seen_tank: float = 0.0
var _seen_proving: Dictionary = {}


func _ready() -> void:
	_build()
	var farm: Node = _state()
	farm.farm_fuel_changed.connect(_on_fuel_changed)
	farm.farm_loaded.connect(reset)
	farm.drift_exposure_changed.connect(_show_meter)
	reset()


func set_farm(farm: Node) -> void:
	_farm = farm


func _state() -> Node:
	return _farm if _farm != null else GameState


## The meter text for the pump face and the pump screen.
static func meter_text(liters: float) -> String:
	return SP811.number(maxf(0.0, liters), 1) + " L"


## Zeroes the meter and takes the farm's tank as the starting point.
func reset() -> void:
	var farm: Node = _state()
	meter_l = 0.0
	_seen_tank = float(farm.farm_fuel_tank)
	_seen_proving = (farm.farm_fuel_proving as Dictionary).duplicate()
	_show_meter()


## The meter shows what left the tank (as the meter counts it), or the proving run.
## Every player's screen works this out from the farm it is shown, so guests see it too.
func _on_fuel_changed() -> void:
	var farm: Node = _state()
	var tank: float = float(farm.farm_fuel_tank)
	var proving: Dictionary = farm.farm_fuel_proving
	var drop: float = _seen_tank - tank
	if drop > FarmFuel.RESIDUE:
		var meter: DriftingSensor = farm.get_sensor(FarmFuel.METER_ID)
		var temp_c: float = FarmFuel.ambient_temp_c(GameClock.get_hour())
		meter_l = FarmFuel.meter_reading_for_15(drop, temp_c, meter.error if meter != null else 0.0)
	elif not proving.is_empty() and proving != _seen_proving:
		meter_l = float(proving.get("meter_reading", 0.0))
	_seen_tank = tank
	_seen_proving = proving.duplicate()
	_show_meter()


func _show_meter() -> void:
	if _readout != null:
		_readout.text = TagOut.NO_READING if _state().is_tagged(FarmFuel.METER_ID) else meter_text(meter_l)


func _build() -> void:
	var tank: StaticBody3D = _solid("FarmFuelTank", FarmFuel.TANK_SPOT, TANK_SIZE, TANK_MODEL)
	add_child(tank)
	var pump: StaticBody3D = _solid("FarmFuelPump", FarmFuel.PUMP_SPOT, PUMP_SIZE, PUMP_MODEL)
	add_child(pump)
	_readout = Label3D.new()
	_readout.name = "MeterReadout"
	_readout.position = READOUT_AT
	_readout.pixel_size = READOUT_PIXEL_M
	_readout.font_size = READOUT_FONT
	_readout.modulate = ScopeTheme.TEAL
	_readout.outline_modulate = ScopeTheme.SHADOW
	pump.add_child(_readout)
	BoardWords.over([_readout])
	RedTag.hang(pump, FarmFuel.METER_ID, READOUT_AT + Vector3(0.2, -0.16, 0.05), 1.3)
	# The prover can on its crate: looked at, never walked into.
	var stand := Node3D.new()
	stand.name = "ProverStand"
	stand.position = FarmFuel.PUMP_SPOT + CRATE_OFFSET
	add_child(stand)
	var crate := MeshInstance3D.new()
	crate.name = "Crate"
	var box := BoxMesh.new()
	box.size = CRATE_SIZE
	crate.mesh = box
	crate.position = Vector3(0.0, CRATE_SIZE.y * 0.5, 0.0)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = ScopeTheme.SHADOW
	wood.roughness = 0.85
	crate.material_override = wood
	stand.add_child(crate)
	var prover := ModelSlot.new()
	prover.name = "ProverCan"
	prover.model_path = PROVER_MODEL
	prover.model_scale = MODEL_SCALE
	prover.position = Vector3(0.0, CRATE_SIZE.y, 0.0)
	stand.add_child(prover)


func _solid(node_name: String, at: Vector3, size: Vector3, model: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = at
	body.collision_layer = SOLID_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.add_child(shape)
	var slot := ModelSlot.new()
	slot.name = "Model"
	slot.model_path = model
	slot.model_scale = MODEL_SCALE
	body.add_child(slot)
	return body
