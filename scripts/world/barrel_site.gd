class_name BarrelSite
extends Node3D
## First Barrel on the capped well (slice 385). Only the shared readings move the
## beam, weight and needle. Sizes, colours and timings are [PLACEHOLDER].

const PUMP_SIZE := Vector3(1.4, 1.7, 1.4)
const BEAM_SIZE := Vector3(1.2, 0.35, 0.25)
const TANK_SIZE := Vector3(1.6, 2.1, 1.6)
const WEIGHT_SIZE := Vector3(0.3, 0.4, 0.3)
## The orange cap rises half a metre above the plate. Its top carries the pump.
const PUMP_AT := Vector3(0, WellSite.PLATE_SIZE.y + 0.5, 0)
const TANK_AT := Vector3(-2, WellSite.PLATE_SIZE.y, 0.3)
const WEIGHT_AT := Vector3(-1.5, 0, -2.1)
const HANG_AT := TANK_AT + Vector3(0.48, 0.14, -1.0)
const DIAL_AT := Vector3(0, 1.0, -0.75)
const NEEDLE_SIZE := Vector3(0.19, 0.018, 0.012)
const FULL_SCALE_KG: float = 600.0
const ROCK_DEG: float = 12.0
const PERIOD_S: float = 3.0

var _root: Node3D
var _beam: Node3D
var _needle: Node3D
var _weight: Node3D
var _sold: Label3D
var _drum: ModelSlot
var _pump_solid: StaticBody3D
var _tank_solid: StaticBody3D
var _phase: float = 0.0


static func build() -> BarrelSite:
	var site: BarrelSite = BarrelSite.new()
	site.name = "BarrelSite"
	site._root = Node3D.new()
	site._root.name = "Pad"
	site._root.rotation.y = ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG)
	site.add_child(site._root)
	var pump: Node3D = _piece(site._root, "Pump", PUMP_AT, "barrel_pump", PUMP_SIZE)
	site._beam = _piece(pump, "Beam", Vector3(0, 1.5, 0), "barrel_beam", BEAM_SIZE)
	var tank: Node3D = _piece(site._root, "Tank", TANK_AT, "barrel_tank", TANK_SIZE)
	# Continue the plate under the outboard half of the scale, clear of the bolts.
	site._root.add_child(TunnelLook.part(TunnelLook.box(Vector3(1, TANK_AT.y, 1.6)),
		Vector3(-2.3, TANK_AT.y * 0.5, TANK_AT.z), TunnelLook.flat_mat(WellSite.PLATE)))
	site._dial(tank)
	site._sold = _label(tank, "Sold", BarrelCase.line("mark_sold"), Vector3(0, 1.54, -0.73), 0.004)
	site._weight = _piece(site._root, "Weight", WEIGHT_AT, "barrel_weight", WEIGHT_SIZE)
	_label(site._weight, "Stamp", BarrelCase.line("mark_weight") % SP811.number(BarrelCase.num("WEIGHT_KG"), 0),
		Vector3(0, 0.13, -0.155), 0.00085)
	# A crook from the platform's low front hook holds the ring clear of the lip.
	site._bar(TANK_AT + Vector3(0.48, 0.03, -0.8), HANG_AT + Vector3(0, 0.32, 0.15), 0.035, WellSite.STEEL)
	site._bar(HANG_AT + Vector3(0, 0.32, 0.15), HANG_AT + Vector3(0, 0.32, -0.07), 0.035, WellSite.STEEL)
	var outlet: Vector3 = PUMP_AT + Vector3(-0.70, 1.20, 0.30)
	var filler: Vector3 = TANK_AT + Vector3(0.55, 2.10, 0)
	var elbow: Vector3 = Vector3(-0.95, outlet.y, outlet.z)
	var bend: Vector3 = Vector3(elbow.x, filler.y + 0.16, elbow.z)
	var top: Vector3 = Vector3(filler.x, bend.y, filler.z)
	site._bar(outlet, elbow, 0.13, WellSite.ORANGE)
	site._bar(elbow, bend, 0.13, WellSite.ORANGE)
	site._bar(bend, top, 0.13, WellSite.ORANGE)
	site._bar(top, filler, 0.13, WellSite.ORANGE)
	site.visible = false
	site.set_process(false)
	return site


## The model is 14 × 20 × 14 voxels, resting on its base.
static func make_drum() -> ModelSlot:
	var drum := ModelSlot.new()
	drum.name = "MarmaladeDrum"
	drum.model_path = "res://assets/voxels/river_plant_drum.glb"
	drum.model_scale = 0.05
	return drum


static func _piece(parent: Node3D, node_name: String, at: Vector3, file: String, size: Vector3) -> Node3D:
	var piece: Node3D = Node3D.new()
	piece.name = node_name
	piece.position = at
	parent.add_child(piece)
	ClaimPatch.model(piece, file, 0.05, size)
	return piece


static func _label(parent: Node3D, node_name: String, text: String, at: Vector3, pixel: float) -> Label3D:
	var label: Label3D = ClaimPatch.label(text, 40, pixel)
	label.name = node_name
	label.position = at
	label.rotation.y = PI
	parent.add_child(label)
	return label


func _bar(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var tube := TunnelLook.cylinder(width * 0.5, a.distance_to(b) + width * 0.6)
	tube.radial_segments = 12
	tube.rings = 0
	var bar := TunnelLook.part(tube, (a + b) * 0.5, TunnelLook.flat_mat(color))
	bar.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	_root.add_child(bar)


## Seen from -Z, the viewer's right is -X. Turn the stick and each tick to face that way.
func _dial(tank: Node3D) -> void:
	for i: int in 13:
		var kg: float = i * 50.0
		var full: bool = kg == BarrelCase.num("FULL_KG")
		var turn: Basis = Basis.from_euler(Vector3(0, PI, needle_roll(kg)))
		var size: Vector3 = Vector3(0.05 if full else 0.032, 0.022 if full else 0.012, 0.008)
		var tick: MeshInstance3D = TunnelLook.part(TunnelLook.box(size), DIAL_AT + turn * Vector3(0.211, 0, 0.01),
			TunnelLook.flat_mat(PressureDial.BAND if full else PressureDial.INK))
		tick.basis = turn
		tank.add_child(tick)
		if full:
			_label(tank, "Full", BarrelCase.line("mark_full"), DIAL_AT + turn * Vector3(0.32, 0, 0.06), 0.0012)
	_needle = Node3D.new()
	_needle.name = "Needle"
	_needle.position = DIAL_AT + Vector3(0, 0, -0.03)
	_needle.rotation.y = PI
	tank.add_child(_needle)
	var stick: MeshInstance3D = TunnelLook.part(TunnelLook.box(NEEDLE_SIZE), Vector3(NEEDLE_SIZE.x * 0.5, 0, 0), TunnelLook.flat_mat(PressureDial.NEEDLE))
	stick.name = "NeedleStick"
	_needle.add_child(stick)


static func needle_roll(kg: float) -> float:
	return -PressureDial.angle_for(kg, FULL_SCALE_KG)


func _ready() -> void:
	GameState.barrel_changed.connect(_on_changed)
	GameState.marmalade_changed.connect(_on_changed)
	GameState.well_changed.connect(_on_changed)
	_on_changed()


func _on_changed() -> void:
	refresh(GameState.barrel_state, GameState.well_state)
	var on_pad: bool = GameState.marmalade_state.get("drum_at") == "pad"
	if on_pad and _drum == null:
		_drum = make_drum()
		_drum.position = Vector3(1.25, WellSite.PLATE_SIZE.y, -0.6)
		_root.add_child(_drum)
	if _drum != null:
		_drum.visible = on_pad


func refresh(state: Dictionary, well_state: Dictionary) -> void:
	visible = BarrelCase.has_barrel(state) and well_state.get("stage") == "done"
	set_process(visible and state.stage == "set" and state.pumping)
	if not is_processing():
		_phase = 0.0
		_beam.rotation.z = 0.0
	if not visible:
		if is_instance_valid(_pump_solid):
			_pump_solid.free()
			_tank_solid.free()
		return
	position = ClaimPatch.ground(Vector2(well_state.site[0], well_state.site[1]))
	_sold.visible = state.stage == "sold"
	_weight.position = HANG_AT if state.weight else WEIGHT_AT
	_needle.rotation.z = needle_roll(state.reads + (state.weight_reads if state.weight else 0.0))
	if not is_instance_valid(_pump_solid):
		_pump_solid = ClaimPatch.solid(_root, PUMP_SIZE + PUMP_AT)
		_pump_solid.name = "PumpSolid"
		_tank_solid = ClaimPatch.solid(_root, TANK_SIZE, TANK_AT)
		_tank_solid.name = "TankSolid"


func _process(delta: float) -> void:
	if GameSettings.reduced_effects():  # Perhaps switched on mid-stroke: rest level.
		_phase = 0.0
		_beam.rotation.z = 0.0
		return
	if GameClock.paused:
		return
	_phase = fmod(_phase + delta * TAU / PERIOD_S, TAU)
	_beam.rotation.z = sin(_phase) * deg_to_rad(ROCK_DEG)


## What E does on foot at the capped well: { barrel, at, verb }, or {}.
static func use_at(state: Dictionary, at: Vector2, well_state: Dictionary) -> Dictionary:
	if well_state.get("stage") != "done":
		return {}
	var site: Vector2 = Vector2(well_state.site[0], well_state.site[1])
	if not at.is_finite() or at.distance_to(site) > WellRig.REACH_M:
		return {}
	var job: String = "pump" if BarrelCase.has_barrel(state) else "setup"
	return { "barrel": job, "at": site, "verb": BarrelCase.line("verb_" + job) }
