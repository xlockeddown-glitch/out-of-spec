class_name ElevatorProps
extends Node3D
## The slowest elevator (slice 541a): its door in the canyon, its car and shaft, and the pieces every floor
## shares: ElevatorProps.make("car"). The front of every piece is +Z, so a Label3D hangs on a marker unturned.
## What stands has its origin on the floor; what is in HANGS has it on the wall, with the wall behind it.
## Nothing here is part of the game's rules: whoever places a piece also tells it what state it is in.

## Ground covered, in metres, with the origin in the middle.
const SIZES: Dictionary[String, Vector2] = {
	"door": Vector2(3.0, 0.6), "car": Vector2(6.45, 6.45), "shaft": Vector2(4.0, 1.0), "lever": Vector2(1.1, 0.5),
	"bell": Vector2(0.90, 0.5), "key_board": Vector2(1.04, 0.25), "drum_house": Vector2(4.0, 2.4), "tag_board": Vector2(0.5, 0.22),
	"weight_rack": Vector2(1.55, 0.72), "recorder": Vector2(0.8, 0.46), "barometer": Vector2(0.26, 0.12), "tubes": Vector2(1.55, 0.46),
	"port": Vector2(0.36, 0.66), "gauge": Vector2(0.48, 0.17), "plate": Vector2(1.04, 0.09), "call_button": Vector2(0.21, 0.17),
	"landing": Vector2(2.4, 0.5), "stairs_door": Vector2(1.38, 0.34),
}
const HANGS: Array[String] = ["bell", "key_board", "tag_board", "barometer", "tubes", "port", "gauge", "plate", "call_button"]
## Each piece's moving parts, and the joint each turns or slides on. Every piece has a "body" too.
const PARTS: Dictionary[String, Dictionary] = {
	"door": {"leaf_l": Vector3(0, 0, -0.06), "leaf_r": Vector3(0, 0, -0.06)},
	"car": {"lattice": Vector3.ZERO, "post": Vector3.ZERO},
	"shaft": {
		"rock_a": Vector3.ZERO, "rock_b": Vector3.ZERO, "rock_c": Vector3.ZERO, "stop_0": Vector3.ZERO, "stop_1": Vector3.ZERO,
		"stop_2": Vector3.ZERO, "stop_3": Vector3.ZERO, "stop_4": Vector3.ZERO,
	},
	"lever": {"arm": Vector3(0, 0.60, 0.10)},
	"bell": {"hammer": Vector3(0.27, -0.10, 0.085)},
	"drum_house": {"drum": Vector3(0.62, 1.05, 0.02), "sheave": Vector3(0.62, 2.32, 0.02)},
	"weight_rack": {"plate": Vector3.ZERO},
	"recorder": {"drum": Vector3(-0.17, 0.925, 0), "works": Vector3(0.10, 1.0, -0.105)},
	"barometer": {"needle": Vector3(0, -0.165, 0.036), "scuffs": Vector3.ZERO},
	"gauge": {"needle": Vector3(0, 0, 0.058)},
	"call_button": {"lamp": Vector3(0, 0.105, 0.03)},
	"landing": {"leaf_l": Vector3(0, 0, -0.045), "leaf_r": Vector3(0, 0, -0.045)},
}
## Where things go: the place and the turn. The car's wall markers take the pieces in HANGS as they are.
## "Stool" is a sitting figure's origin, at the height its feet would rest; "Merritt" is a standing one's.
const MARKERS: Dictionary[String, Dictionary] = {
	"door": {"Words": [Vector3(0.375, 1.36, 0.084), Vector3(0, 0, -0.05)], "Step": [Vector3(0, 0, 0.55), Vector3.ZERO]},
	"car": {
		"Lever": [Vector3(-2.20, 0.01, -2.60), Vector3.ZERO], "Bell": [Vector3(-2.25, 2.08, -2.978), Vector3.ZERO],
		"Keys": [Vector3(-2.978, 1.92, -2.25), Vector3(0, PI / 2, 0)], "Port": [Vector3(2.25, 1.52, -2.978), Vector3.ZERO],
		"Gauge": [Vector3(2.25, 2.20, -2.978), Vector3.ZERO], "Barometer": [Vector3(-2.926, 1.842, 0.75), Vector3(0, PI / 2, 0)],
		"Stool": [Vector3(-2.45, 0.22, 2.15), Vector3(0, -2.2, 0)], "Merritt": [Vector3(-2.45, 0.01, -1.45), Vector3(0, -2.1, 0)],
		"Words": [Vector3(0, 2.78, -2.974), Vector3.ZERO],
	},
	"drum_house": {"Card": [Vector3(-1.52, 1.42, 0.912), Vector3.ZERO], "TagBoard": [Vector3(-1.04, 1.18, 0.886), Vector3.ZERO]},
	"tag_board": {
		"Tag1": [Vector3(0.045, -0.462, 0.076), Vector3.ZERO], "Tag2": [Vector3(0.045, -0.237, 0.076), Vector3.ZERO],
		"Tag3": [Vector3(0.045, -0.012, 0.076), Vector3.ZERO], "Tag4": [Vector3(0.045, 0.213, 0.076), Vector3.ZERO],
		"Tag5": [Vector3(0.045, 0.438, 0.076), Vector3.ZERO],
	},
	"recorder": {"Tape": [Vector3(-0.17, 1.09, 0.112), Vector3.ZERO]},
	"tubes": {
		"Mouth1": [Vector3(-0.56, -0.03, 0.225), Vector3.ZERO], "Mouth2": [Vector3(-0.28, -0.03, 0.225), Vector3.ZERO],
		"Mouth3": [Vector3(0, -0.03, 0.225), Vector3.ZERO], "Mouth4": [Vector3(0.28, -0.03, 0.225), Vector3.ZERO],
		"Mouth5": [Vector3(0.56, -0.03, 0.225), Vector3.ZERO],
	},
	"port": {"Tap": [Vector3(0, -0.18, 0.285), Vector3.ZERO]},
	"plate": {"Words": [Vector3(0, 0, 0.038), Vector3.ZERO]},
	"stairs_door": {"Words": [Vector3(0, 1.37, 0.086), Vector3.ZERO]},
}
## The room for writing on a marker, in metres: the piece, then the marker.
const BOARDS: Dictionary[String, Dictionary] = {
	"door": {"Words": Vector2(0.54, 0.24)}, "car": {"Words": Vector2(2.10, 0.27)}, "drum_house": {"Card": Vector2(0.31, 0.45)},
	"plate": {"Words": Vector2(0.74, 0.20)}, "stairs_door": {"Words": Vector2(0.66, 0.14)},
}
## Where the shaft stands from the car's middle: behind the gate. It reaches 1.5 m below the floor.
const SHAFT_AT := Vector3(0, 0, -3.73)
const SHAFT_TOP_M: float = 5000.0
## Heights with a landing: the lobby, the five floors and the top.
const STOPS: Array[int] = [0, 800, 1900, 2600, 3700, 4660, 5000]
## The rock is laid in courses: how tall one is, and how many metres of canyon it stands for.
const COURSE_M: float = 0.5
const COURSE_CLIMB_M: float = 10.0
const FIRST_COURSE: int = -2
const COURSES: int = 8
const ROCKS: Array[String] = ["rock_a", "rock_c", "rock_b"]
const STOP_SLICES: int = 5
const NOTCHES: int = 6
const NOTCH_FIRST: float = 1.02  # The lever at rest, in radians left of upright.
const NOTCH_STEP: float = 0.32
const LIFT_TURN: float = -0.80
const STRIKE_TURN: float = 0.27
const STRIKE_S: float = 0.07
const BACK_S: float = 0.25
const PLATES: int = 40
const PLATE_M: float = 0.052
const PLATES_AT := Vector3(0.36, 0.137, 0)
const CLOCK_PACE: float = 0.12
const NEEDLE_SWING: float = 2.35
const SHEAVE_PACE: float = 2.5  # The wheel overhead is that much smaller than the drum.
## How far the leaves slide, and the gate: half its width, how little of it is left when folded, its posts.
const SLIDES: Dictionary[String, float] = {"door": 0.68, "landing": 0.50}
const GATE_M: float = 1.5
const GATE_FOLDED: float = 0.20
const GATE_Z: float = -3.09
const GATE_POSTS: int = 5
const LAMP := Color("#ffca81")
const CALLED := Color("#8ff0dc")
const NOT_CALLED := Color("#3d6d68")
## Finish: how rough it is.
const FINISHES: Dictionary[String, float] = {"cloth": 0.88, "satin": 0.50, "metal": 0.36, "gloss": 0.28, "glow": 0.5, "glass": 0.12}

## Not a const, so a test can take the models away.
static var folder: String = "res://assets/voxels_cute/"
static var _shared: Dictionary[String, StandardMaterial3D] = {}  # One a finish, two lamps, a band of rock a look: never more.

var id: String
var parts: Dictionary[String, MeshInstance3D] = {}
## What the calls below were last told.
var opened: float = 0.0
var height_m: float = 0.0
var notched: float = 0.0
var lifted: float = 0.0
var stacked: int = 0
var running: bool = false
var _struck: float = -1.0  # Seconds since the hammer fell; below 0 it hangs still.
var _fell_from: float = 0.0
var _leaves: Array[MeshInstance3D] = []
var _posts: Array[MeshInstance3D] = []
var _rock: Array[MeshInstance3D] = []
var _stop: Array[MeshInstance3D] = []
var _stack: MultiMesh


static func make(prop_id: String) -> ElevatorProps:
	var prop := ElevatorProps.new()
	prop.id = prop_id
	prop.name = prop_id.to_pascal_case() if prop_id != "" else "Prop"
	if not (CuteLook.enabled() and prop._modelled()):
		prop._plain()
	var places: Dictionary = MARKERS.get(prop_id, {})
	for title: String in places:
		var marker := Marker3D.new()
		marker.name = title
		marker.position = places[title][0]
		marker.rotation = places[title][1]
		prop.add_child(marker)
	match prop_id:
		"car": prop._hang_gate()
		"shaft": prop._lay_courses()
		"weight_rack": prop._stack_plates()
		"lever": prop.notch(0)
		"barometer":
			prop.second(false)
			prop.needle(0.5)
		"gauge": prop.needle(0.5)
		"call_button": prop.lamp(false)
	return prop


## The engine starts every _process when a node enters the tree; only what moves by itself may keep it.
func _ready() -> void:
	set_process(_moving())


## The canyon door, or a floor's elevator door: 0 is shut, 1 is open.
func open(value: float) -> void:
	if not SLIDES.has(id):
		return
	opened = clampf(value, 0.0, 1.0)
	var joints: Dictionary = PARTS[id]
	parts["leaf_l"].position = joints["leaf_l"] + Vector3.LEFT * SLIDES[id] * opened
	parts["leaf_r"].position = joints["leaf_r"] + Vector3.RIGHT * SLIDES[id] * opened
	if id == "door":  # The card hangs on the right leaf.
		(get_node("Words") as Node3D).position = MARKERS["door"]["Words"][0] + Vector3.RIGHT * SLIDES[id] * opened


## The car's folding gate: 0 is shut, 1 is folded away to both sides.
func gate(value: float) -> void:
	if id != "car":
		return
	opened = clampf(value, 0.0, 1.0)
	var wide: float = GATE_M * lerpf(1.0, GATE_FOLDED, opened)
	for leaf: int in 2:
		_leaves[leaf].scale.x = wide / GATE_M
		_leaves[leaf].position = Vector3(-GATE_M if leaf == 0 else GATE_M - wide, 0, GATE_Z)
		for i: int in GATE_POSTS:
			var from_jamb: float = lerpf(0.024, wide - 0.022, float(i) / (GATE_POSTS - 1))
			_posts[leaf * GATE_POSTS + i].position = Vector3((GATE_M - from_jamb) * (-1 if leaf == 0 else 1), 0, GATE_Z)


## How high the car is over the canyon's floor, 0 to 5000 m. The rock follows; a landing's sill is level at each stop.
func height(metres: float) -> void:
	if id != "shaft":
		return
	height_m = clampf(metres, 0.0, SHAFT_TOP_M)
	var climbed: float = height_m / COURSE_CLIMB_M
	var low: int = floori(climbed)
	for i: int in COURSES:
		var course: int = low + FIRST_COURSE + i
		var y: float = (course - climbed) * COURSE_M
		_rock[i].mesh = parts[ROCKS[posmod(course, ROCKS.size())]].mesh
		_rock[i].set_surface_override_material(0, _rock_finish(band_at(course * COURSE_CLIMB_M)))
		_rock[i].position.y = y
		_stop[i].visible = false
		for stop: int in STOPS:
			var piece: int = course - int(stop / COURSE_CLIMB_M)
			if piece >= 0 and piece < STOP_SLICES:
				_stop[i].mesh = parts["stop_%d" % piece].mesh
				_stop[i].position.y = y
				_stop[i].visible = true


## Which of the canyon's colors the rock has at a height.
static func band_at(metres: float) -> int:
	return clampi(floori(metres * VallesLook.BANDS.size() / SHAFT_TOP_M), 0, VallesLook.BANDS.size() - 1)


## The lever's notch, 0 (at rest) to 6. Between two whole numbers it is on its way.
func notch(value: float) -> void:
	if id != "lever":
		return
	notched = clampf(value, 0.0, NOTCHES)
	parts["arm"].rotation.z = NOTCH_FIRST - NOTCH_STEP * notched


## Draws the bell's hammer back, with nobody near it: 0 is at rest, 1 is as far as it goes.
func lift(value: float) -> void:
	if id != "bell":
		return
	lifted = clampf(value, 0.0, 1.0)
	_struck = -1.0
	parts["hammer"].rotation.z = LIFT_TURN * lifted


## Lets the hammer fall on the bell, from wherever it is, and swing back to rest. The sound is the caller's.
func strike() -> void:
	if id != "bell":
		return
	_fell_from = parts["hammer"].rotation.z
	lifted = 0.0
	_struck = 0.0
	if GameSettings.reduced_effects():
		lift(0.0)
	set_process(_moving())


## The winding drum, in radians; the wheel overhead goes with it.
func turn(radians: float) -> void:
	if id != "drum_house":
		return
	parts["drum"].rotation.x = fmod(radians, TAU)
	parts["sheave"].rotation.x = fmod(radians * SHEAVE_PACE, TAU)


## How many 50 kg plates hang in the rack, 0 to 40, shared between its two sides.
func plates(count: int) -> void:
	if id != "weight_rack":
		return
	stacked = clampi(count, 0, PLATES)
	_stack.visible_instance_count = stacked


## The recorder's clockwork goes, or stands.
func run(on: bool) -> void:
	running = on and id == "recorder"
	set_process(_moving())


## The other barometer: dented, scratched and patched.
func second(on: bool) -> void:
	if id == "barometer":
		parts["scuffs"].visible = on


## A dial's needle, 0 at its left end to 1 at its right.
func needle(value: float) -> void:
	if parts.has("needle"):
		parts["needle"].rotation.z = NEEDLE_SWING * (1.0 - 2.0 * clampf(value, 0.0, 1.0))


## The call button's lamp.
func lamp(on: bool) -> void:
	if id == "call_button":
		parts["lamp"].material_override = _lamp_finish(on)


func _moving() -> bool:
	return running or _struck >= 0.0


func _process(delta: float) -> void:
	advance(delta)


## Moves what moves by itself: a falling hammer and a running clock. With reduced effects both stand still.
func advance(delta: float) -> void:
	if _struck >= 0.0:
		_struck += delta
		if GameSettings.reduced_effects() or _struck >= STRIKE_S + BACK_S:
			lift(0.0)
		elif _struck < STRIKE_S:
			var fall: float = _struck / STRIKE_S
			parts["hammer"].rotation.z = lerpf(_fell_from, STRIKE_TURN, fall * fall)
		else:
			parts["hammer"].rotation.z = STRIKE_TURN * (1.0 - smoothstep(0.0, 1.0, (_struck - STRIKE_S) / BACK_S))
	if running and not GameSettings.reduced_effects():
		parts["drum"].rotation.y = fmod(parts["drum"].rotation.y + CLOCK_PACE * delta, TAU)
		parts["works"].rotation.z = fmod(parts["works"].rotation.z - CLOCK_PACE * 6.0 * delta, TAU)
	if not _moving():
		set_process(false)


## The car's own two lamps. With them out the room's light still shows the lever.
func lamps(on: bool) -> void:
	for light: Node in find_children("Lamp*", "OmniLight3D", false, false):
		(light as OmniLight3D).visible = on


func _hang_gate() -> void:
	_leaves = [parts["lattice"], _copy("lattice")]
	_posts = [parts["post"]]
	for i: int in GATE_POSTS * 2 - 1:
		_posts.append(_copy("post"))
	gate(0.0)
	for at: Vector3 in [Vector3(-1.3, 2.6, 0.6), Vector3(0.7, 2.5, -1.7)]:
		var light := OmniLight3D.new()
		light.name = "Lamp"
		light.light_color = LAMP
		light.light_energy = 0.9
		light.omni_range = 6.0
		light.position = at
		add_child(light, true)


func _lay_courses() -> void:
	for part: String in PARTS["shaft"]:
		parts[part].visible = false
	for i: int in COURSES:
		_rock.append(_copy("rock_a"))
		_stop.append(_copy("stop_0"))
	height(0.0)


func _stack_plates() -> void:
	parts["plate"].visible = false
	parts["plate"].name = "Weight"  # "Plate" is the sign on a floor's wall.
	_stack = MultiMesh.new()
	_stack.transform_format = MultiMesh.TRANSFORM_3D
	_stack.mesh = parts["plate"].mesh
	_stack.instance_count = PLATES
	for i: int in PLATES:
		_stack.set_instance_transform(i, plate_at(i))
	var pile := MultiMeshInstance3D.new()
	pile.name = "Plates"
	pile.multimesh = _stack
	add_child(pile)
	plates(18)


## Where a plate lies. No two lie quite alike, but the guides hold them all.
static func plate_at(i: int) -> Transform3D:
	var at := Vector3(PLATES_AT.x * (-1 if i % 2 == 0 else 1), PLATES_AT.y + PLATE_M * floori(i / 2.0), PLATES_AT.z)
	return Transform3D(Basis(Vector3.UP, 0.012 * sin(i * 2.4)), at)


## One more of a part, sharing its mesh.
func _copy(part: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part.to_pascal_case() + "Copy"
	node.mesh = parts[part].mesh
	add_child(node, true)
	return node


static func _wanted(prop_id: String) -> Array:
	return ["body"] + (PARTS.get(prop_id, {}) as Dictionary).keys()


func _modelled() -> bool:
	var path: String = folder + "elevator_%s.glb" % id
	var scene := load(path) as PackedScene if SIZES.has(id) and ResourceLoader.exists(path) else null
	if scene == null or not scene.can_instantiate():
		return false
	var model: Node = scene.instantiate()
	var found: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	var titles: Array = found.map(func(piece: MeshInstance3D) -> String: return String(piece.name) if piece.mesh != null else "")
	# Only a whole model is used, so nothing of a broken one has to be taken away again.
	if "" in titles or not _wanted(id).all(func(part: String) -> bool: return part in titles):
		model.free()
		return false
	for piece: MeshInstance3D in found:
		for surface: int in piece.mesh.get_surface_count():
			var finish: Material = piece.mesh.surface_get_material(surface)
			if finish != null and FINISHES.has(finish.resource_name):
				piece.mesh.surface_set_material(surface, _finish(finish.resource_name))
		_piece(String(piece.name), piece.mesh, piece.position)
	model.free()
	return true


## The plain look, and what stands in for a model that cannot be read.
func _plain() -> void:
	var joints: Dictionary = PARTS.get(id, {})
	for part: String in _wanted(id):
		var at: Vector3 = joints.get(part, Vector3.ZERO)
		_piece(part, ElevatorPropsPlain.piece(id, part, at), at)


func _piece(part: String, mesh: Mesh, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.name = part.to_pascal_case()
	node.mesh = mesh
	node.position = at
	add_child(node)
	parts[part] = node


static func _finish(title: String) -> StandardMaterial3D:
	if not _shared.has(title):
		var finish := StandardMaterial3D.new()
		finish.resource_name = title
		finish.vertex_color_use_as_albedo = true
		finish.vertex_color_is_srgb = true
		finish.roughness = FINISHES[title]
		if title == "glass":
			finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			finish.albedo_color = Color(1, 1, 1, 0.22)
		else:
			OperatorArt.edged(finish)
		_shared[title] = finish
	return _shared[title]


## The courses are painted in shades of white; the band gives them their color.
func _rock_finish(band: int) -> StandardMaterial3D:
	var cute: bool = parts["rock_a"].mesh.surface_get_material(0) != StoryClay.matte()
	var title: String = "rock_%d%s" % [band, "" if cute else "_plain"]
	if not _shared.has(title):
		var finish: StandardMaterial3D = (_finish("cloth") if cute else StoryClay.matte()).duplicate()
		finish.resource_name = title
		finish.albedo_color = VallesLook.BANDS[band]
		_shared[title] = finish
	return _shared[title]


static func _lamp_finish(on: bool) -> StandardMaterial3D:
	var title: String = "called" if on else "not_called"
	if not _shared.has(title):
		var finish := StandardMaterial3D.new()
		finish.resource_name = title
		finish.albedo_color = CALLED if on else NOT_CALLED
		finish.roughness = 0.25
		finish.emission_enabled = on
		finish.emission = CALLED
		finish.emission_energy_multiplier = 0.7
		_shared[title] = finish
	return _shared[title]
