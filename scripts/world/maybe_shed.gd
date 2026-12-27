class_name MaybeShed
extends RefCounted
## The Maybe in the Lab Quarter (slice 376).
## Positions, sizes, colors and copy are [PLACEHOLDER].

const ID: String = MaybeCase.AREA
const ENTRANCE_AT := Vector2(-63, -43)
const PARK_AT := Vector2(-56, -43)
const PARK_REACH_M: float = ColonyRuin.PARK_REACH_M
const PARK_STOPPED_MPS: float = ColonyRuin.PARK_STOPPED_MPS
const PARK_PAD_SIZE := ColonyRuin.PARK_PAD_SIZE
const FOOTPRINT_AT := Vector2(-59, -43)
const FOOTPRINT_HALF := Vector2(9, 6)
## The Test Yard's gate behind the pad, and where people come out of it (slice 604). A rover that so
## much as touches the pad counts as parked, so the spot lies a whole rover's length clear of it.
const GATE_AT := Vector2(-51.4, -48.8)
const GATE_SPOT := Vector2(-51.4, -48.25)
const DIG_REFUSAL: String = "Leave the ground under The Maybe clear."
const VERB: String = "Visit The Maybe"
const SIGN_COLORS := {"maybe": Color("#764728"), "yes": Color("#166745"), "oops": Color("#b03347")}


## Both sides of the door read the farm's sign, including on a guest.
class DoorSign extends Label3D:
	func _init() -> void:
		name = "DoorSign"
		font_size = 64
		pixel_size = 0.006
		outline_size = 0
		GameState.maybe_changed.connect(refresh)
		refresh()

	func refresh() -> void:
		var word: String = GameState.maybe_state.sign
		text = word.to_upper()
		modulate = SIGN_COLORS[word]


## One wisp per chimney, also used for the kettle.
class Puffs extends Node3D:
	var age: float = 0.0
	var starts: Array[Vector3] = []

	func _ready() -> void:
		GameSettings.bus().reduced_effects_changed.connect(_reduce)
		_reduce(GameSettings.reduced_effects())

	func _reduce(enabled: bool) -> void:
		visible = not enabled
		set_process(not enabled)

	func add_puff(at: Vector3, color: Color) -> void:
		var sphere := TunnelLook.sphere(0.21)
		sphere.radial_segments = 10
		sphere.rings = 5
		add_child(TunnelLook.part(sphere, at, TunnelLook.flat_mat(color)))
		starts.append(at)

	func _process(delta: float) -> void:
		age = fmod(age + delta * 0.45, 1.0)
		for i: int in get_child_count():
			var puff := get_child(i) as Node3D
			var t := fmod(age + float(i) / starts.size(), 1.0)
			puff.position = starts[i] + Vector3(t * 0.4, t * 1.5, 0)
			puff.scale = Vector3.ONE * sin(PI * t)


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = "THE MAYBE"
	area.rows = PackedStringArray([
		"#########",
		"##.....##",
		"#.......#",
		"#.......#",
		"#.......#",
		"#.......#",
		"##.....##",
		"#########",
	])
	area.spawn_cell = Vector2i(2, 4)
	area.hatch_cell = Vector2i(1, 4)
	area.exit_scene = SceneSwitcher.FARM_SCENE
	area.exit_text = "Back to the rover"
	area.look = {"wall": Color("#ffe8bb"), "floor": Color("#d99c56"),
		"ambient": Color("#fff0d8"), "bg": Color("#573842")}
	return area


static func footprint() -> Rect2:
	return LandmarkDressing.footprint(FOOTPRINT_AT, FOOTPRINT_HALF)


static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"MaybeShed": footprint()}


static func on_footprint(at: Vector2i) -> bool:
	var center := (Vector2(at) + Vector2.ONE * 0.5) * Terrain.CELL_M
	return footprint().has_point(center)


static func take_arrival() -> bool:
	if not ZoneDepth.arrive_pending or ZoneDepth.arrive_from != ID:
		return false
	ZoneDepth.arrive_pending = false
	ZoneDepth.arrive_from = ""
	return true


static func parked_at_entrance(rover_at: Vector3, speed_mps: float) -> bool:
	return Vector2(rover_at.x, rover_at.z).distance_to(PARK_AT) <= PARK_REACH_M and absf(speed_mps) <= PARK_STOPPED_MPS


static func model(parent: Node3D, file: String, voxel_m: float) -> Node3D:
	if ResourceLoader.exists(CuteLook.model_path("res://assets/voxels/" + file + ".glb")):
		return LandmarkDressing.model(parent, file, voxel_m)
	return null


static func build_entrance() -> Node3D:
	var root := Node3D.new()
	root.name = "MaybeShedEntrance"
	root.position = Vector3(ENTRANCE_AT.x, Terrain.height(ENTRANCE_AT, {}, true), ENTRANCE_AT.y)
	root.rotation.y = -PI / 2.0  # The model's door faces -Z. The pad is east.
	# The ground slopes down a little under the front steps.
	var base := TunnelLook.part(TunnelLook.box(Vector3(5.2, 0.4, 4.6)), Vector3(0, -0.2, 0), TunnelLook.flat_mat(TunnelLook.TIMBER))
	base.name = "Base"
	root.add_child(base)
	if model(root, "maybe_shed", 0.1) == null:
		root.add_child(TunnelLook.part(TunnelLook.box(Vector3(6, 3, 4)), Vector3(0, 1.5, 0), TunnelLook.flat_mat(TunnelLook.CREAM)))
		root.add_child(TunnelLook.part(TunnelLook.box(Vector3(6.6, 0.6, 5)), Vector3(0, 3.3, 0), TunnelLook.flat_mat(TunnelLook.HOSE)))
		root.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.6, 2.2, 0.2)), Vector3(0, 1.1, -2), TunnelLook.flat_mat(TunnelLook.TIMBER)))
		root.add_child(TunnelLook.part(TunnelLook.box(Vector3(2, 0.7, 0.5)), Vector3(0, 2.6, -2.15), TunnelLook.flat_mat(TunnelLook.CREAM)))
	var body := StaticBody3D.new()
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.2, 3.2, 4.6)
	shape.shape = box
	shape.position.y = 1.6
	body.add_child(shape)
	root.add_child(body)
	var sign := DoorSign.new()
	sign.position = Vector3(0, 2.6, -2.66)
	sign.pixel_size = 0.0075
	sign.rotation.y = PI
	root.add_child(sign)
	var smoke := Puffs.new()
	smoke.add_puff(Vector3(-1.9, 4.7, 0.6), Color("#ffafcd"))
	smoke.add_puff(Vector3(0.1, 5, 0.5), Color("#a6efca"))
	smoke.add_puff(Vector3(1.6, 4.5, 0.1), Color("#d9bcff"))
	root.add_child(smoke)
	return root


static func build_pad() -> ParkingPad:
	var pad := ParkingPad.new()
	pad.name = "MaybeShedPad"
	pad.verb = VERB
	pad.collision_layer = 0
	pad.collision_mask = 2
	pad.position = Vector3(PARK_AT.x, Terrain.height(PARK_AT, {}, true), PARK_AT.y)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = PARK_PAD_SIZE
	shape.shape = box
	shape.position.y = PARK_PAD_SIZE.y * 0.5
	pad.add_child(shape)
	for side: int in [-1, 1]:
		LandmarkDressing.paint(pad, Vector2(0, side * 2.3), Vector2(2.3, 0.12), Color("#ffdc8c"))
	# The yard's gate comes with the pad, so it stands wherever the pad is built.
	var gate := MaybeYardProps.farm_gate()
	gate.position = Vector3(GATE_AT.x, Terrain.height(GATE_AT, {}, true), GATE_AT.y) - pad.position
	pad.add_child(gate)
	return pad


## Where a player stands who comes out at the yard's gate.
static func gate_spot() -> Vector3:
	return Vector3(GATE_SPOT.x, Terrain.height(GATE_SPOT, {}, true), GATE_SPOT.y)
