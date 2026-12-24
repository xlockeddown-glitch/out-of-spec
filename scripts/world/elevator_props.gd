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
## The few colors of the emergency pieces.
const PLUM := Color("#7b3152")
const PLUM_LIT := Color("#96466a")
const BRASS := Color("#d9a043")
const BRASS_DARK := Color("#a06e30")
const BRIGHT := Color("#ffe79a")
const PAPER := Color("#fff6df")
const INK := Color("#3a2a33")
const RED := Color("#a33a2e")
const CREAM := Color("#efddbb")
const CORAL := Color("#cf5f50")
const WOOD := Color("#a9744a")
const DARK_WOOD := Color("#7a5136")
const STEEL := Color("#8a9296")
const IRON := Color("#59636a")
const STONE := Color("#bfa98f")
const FLOORS: Array[Color] = [Color("#6e9a55"), Color("#d6a23c"), Color("#b4533a"), Color("#4f7da6"), Color("#8563a6")]
const ROCK_TONES: Dictionary[String, float] = {"rock_a": 0.84, "rock_b": 0.93, "rock_c": 0.73}
## Finish: how rough it is.
const FINISHES: Dictionary[String, float] = {"cloth": 0.88, "satin": 0.50, "metal": 0.36, "gloss": 0.28, "glow": 0.5, "glass": 0.12}

## Not a const, so a test can take the models away.
static var folder: String = "res://assets/voxels_cute/"
static var _shared: Dictionary[String, StandardMaterial3D] = {}  # One a finish, two lamps, a band of rock: never more.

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
	if not prop._modelled():
		prop._recover()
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


## What stands in for a model that cannot be read: each part as a few rounded pieces, joined where the real
## ones are, on the same joints and markers. It is small on purpose; it only has to be safe to stand in.
func _recover() -> void:
	var joints: Dictionary = PARTS.get(id, {})
	for part: String in _wanted(id):
		var at: Vector3 = joints.get(part, Vector3.ZERO)
		_piece(part, _rebuilt(id, part, at), at)


## Sizes are in 0.1 m and measured from the piece's own origin; the part sits on its joint.
static func _rebuilt(piece_id: String, part: String, at: Vector3) -> ArrayMesh:
	var clay := StoryClay.new()
	clay.place = Transform3D(Basis.IDENTITY, -at / StoryClay.UNIT_M)
	match piece_id:
		"door": _door(clay, part)
		"car": _car(clay, part)
		"shaft": _shaft(clay, part)
		"lever": _lever(clay, part)
		"bell": _bell(clay, part)
		"key_board": _key_board(clay)
		"drum_house": _drum_house(clay, part)
		"tag_board": _tag_board(clay)
		"weight_rack": _weight_rack(clay, part)
		"recorder": _recorder(clay, part)
		"barometer": _barometer(clay, part)
		"tubes": _tubes(clay)
		"port": _port(clay)
		"gauge": _gauge(clay, part)
		"plate": _plate(clay)
		"call_button": _call_button(clay, part)
		"landing": _landing(clay, part)
		"stairs_door": _stairs_door(clay)
		_: _box(clay, Vector3(0, 2.5, 0), Vector3(5, 5, 5), WOOD)
	return clay.mesh()


static func _box(clay: StoryClay, at: Vector3, size: Vector3, tint: Color, turn := Vector3.ZERO) -> void:
	clay.ball(at, size, tint, turn, 8, 0.06)


static func _bar(clay: StoryClay, from: Vector3, to: Vector3, r: float, tint: Color, sides: int = 8) -> void:
	clay.tube([from, to], [r, r], tint, sides)


## Something round lying along `axis` (0 is x, 2 is z), or standing.
static func _roll(clay: StoryClay, at: Vector3, r: float, long: float, tint: Color, axis: int, sides: int = 14) -> void:
	var was: Transform3D = clay.place
	var lie := Basis.IDENTITY
	if axis == 0:
		lie = Basis(Vector3.BACK, -PI / 2)
	elif axis == 2:
		lie = Basis(Vector3.RIGHT, PI / 2)
	clay.place = was * Transform3D(lie, at)
	clay.disc(Vector3.ZERO, Vector2(r, r), long, tint, sides)
	clay.place = was


static func _door(clay: StoryClay, part: String) -> void:
	if part != "body":
		var side: float = -1.0 if part == "leaf_l" else 1.0
		_box(clay, Vector3(side * 3.75, 10.4, -0.6), Vector3(7.4, 20.6, 0.7), BRASS)
		_box(clay, Vector3(side * 3.75, 4.2, -0.2), Vector3(5.6, 5.4, 0.3), PLUM)
		_bar(clay, Vector3(side * 0.62, 7.4, 0.3), Vector3(side * 0.62, 13.0, 0.3), 0.18, BRIGHT)
		_box(clay, Vector3(side * 0.62, 10.2, 0.0), Vector3(0.3, 1.0, 0.8), BRIGHT)
		if part == "leaf_r":
			_box(clay, Vector3(3.75, 13.6, 0.4), Vector3(6.2, 3.8, 0.8), PAPER, Vector3(0, 0, -0.05))
		return
	for i: int in 2:
		for side: float in NpcFigure.SIDES:
			_box(clay, Vector3(side * 12.0, i * 11.2 + 5.8, 0), Vector3(6.0, 11.6, 5.6), VallesLook.BANDS[i * 2])
	for i: int in 7:
		var a: float = PI * i / 6
		_box(clay, Vector3(cos(a) * 11.0, 21.6 + sin(a) * 10.3, 0), Vector3(4.0, 6.2, 5.4), VallesLook.BANDS[0 if i % 2 else 2], Vector3(0, 0, a))
	_box(clay, Vector3(0, 11.0, -2.5), Vector3(18.6, 22.0, 0.8), INK)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 8.7, 10.8, 1.4), Vector3(2.6, 21.6, 2.6), PLUM)
	_box(clay, Vector3(0, 21.3, 0.6), Vector3(15.4, 1.0, 2.0), BRASS)
	_box(clay, Vector3(0, 0.15, 1.0), Vector3(16.2, 0.3, 3.8), BRASS)


static func _car(clay: StoryClay, part: String) -> void:
	if part == "lattice":
		for i: int in 12:
			for face: float in NpcFigure.SIDES:
				var from := Vector3((i % 4) * 3.75, 4.9 + 7.3 * floori(i / 4.0) - face * 3.6, face * 0.1)
				_bar(clay, from, from + Vector3(3.75, face * 7.2, 0), 0.14, BRASS, 6)
		return
	if part == "post":
		_box(clay, Vector3(0, 12.1, 0), Vector3(0.42, 24.2, 0.5), BRASS)
		return
	_box(clay, Vector3(0, 0.0, 0), Vector3(64, 0.2, 64), PLUM)
	for k: int in 4:
		_bay(clay, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-30, 0, 22.5 - 15.0 * k)))
	for side: float in NpcFigure.SIDES:
		_bay(clay, Transform3D(Basis.IDENTITY, Vector3(side * 22.5, 0, -30)))
		_box(clay, Vector3(side * 16.2, 15.6, -29.9), Vector3(2.0, 31.0, 1.4), PLUM)
		_bar(clay, Vector3(30.9, 0, side * 30.8), Vector3(30.9, 8.6 if side > 0 else 31.4, side * 30.8), 0.45, BRASS)
	for z: float in [15.0, 0.0, -15.0]:
		_box(clay, Vector3(-29.9, 15.6, z), Vector3(1.4, 31.0, 2.0), PLUM)
	_box(clay, Vector3(0, 27.8, -31.0), Vector3(30.6, 6.6, 2.0), PLUM)
	_box(clay, Vector3(0, 27.8, -30.0), Vector3(23.0, 3.8, 0.4), CREAM)
	_box(clay, Vector3(0, 31.3, -30.7), Vector3(64, 1.4, 2.6), BRASS)
	_box(clay, Vector3(-30.7, 31.3, 0), Vector3(2.6, 1.4, 64), BRASS)
	_box(clay, Vector3(30.9, 2.0, 0), Vector3(1.6, 4.0, 63.4), PLUM)
	_box(clay, Vector3(0, 0.2, 31.2), Vector3(63.6, 0.4, 1.4), BRASS)
	_box(clay, Vector3(0, 0.12, -31.0), Vector3(30.4, 0.24, 2.2), BRASS)
	_bar(clay, Vector3(-29.9, 18.35, 7.5), Vector3(-28.9, 18.35, 7.5), 0.12, BRASS)
	for i: int in 4:
		var a: float = PI / 4 + i * PI / 2
		_bar(clay, Vector3(-24.5 + 2.1 * cos(a), 0, 21.5 + 2.1 * sin(a)), Vector3(-24.5 + 1.3 * cos(a), 3.6, 21.5 + 1.3 * sin(a)), 0.24, WOOD, 6)
	clay.disc(Vector3(-24.5, 3.85, 21.5), Vector2(2.1, 2.1), 0.7, PLUM_LIT, 14)


static func _bay(clay: StoryClay, at: Transform3D) -> void:
	var was: Transform3D = clay.place
	clay.place = was * at
	_box(clay, Vector3(0, 15.6, -1.0), Vector3(15.0, 31.2, 2.0), PLUM)
	_box(clay, Vector3(0, 19.2, 0.0), Vector3(12.4, 14.4, 0.4), CREAM)
	_box(clay, Vector3(0, 5.4, 0.0), Vector3(12.4, 6.6, 0.4), PLUM_LIT)
	_box(clay, Vector3(0, 10.0, 0.0), Vector3(15.0, 0.6, 0.6), BRASS)
	clay.place = was


static func _shaft(clay: StoryClay, part: String) -> void:
	if part.begins_with("rock"):
		var tone: float = ROCK_TONES[part]
		var step: float = 0.6 if part == "rock_b" else 0.0
		for i: int in 5:
			var shade: float = tone * (1.0 - 0.09 * ((i + int(step * 5)) % 3))
			_box(clay, Vector3((i - 2) * 7.4 + step, 2.5, -3.9), Vector3(7.5, 5.0, 1.8), Color(shade, shade, shade))
		for side: float in NpcFigure.SIDES:
			_box(clay, Vector3(side * 18.4, 2.5, -0.2), Vector3(1.4, 5.0, 9.0), Color(tone, tone, tone))
		return
	if part.begins_with("stop"):
		if part == "stop_4":
			_box(clay, Vector3(0, 2.0, -1.0), Vector3(23.0, 4.0, 6.4), PLUM)
			_box(clay, Vector3(0, 0.5, 0.2), Vector3(23.4, 0.7, 5.0), BRASS)
			return
		for side: float in NpcFigure.SIDES:
			_box(clay, Vector3(side * 9.7, 2.5, -1.0), Vector3(3.6, 5.0, 6.4), PLUM)
			_box(clay, Vector3(side * 3.95, 2.5, -0.4), Vector3(8.1, 5.0, 1.2), PLUM_LIT)
			_box(clay, Vector3(side * 8.0, 2.5, 1.7), Vector3(0.5, 5.0, 1.2), BRASS)
		if part == "stop_0":
			_box(clay, Vector3(0, 0.5, -0.8), Vector3(24.0, 1.0, 7.4), STONE)
		return
	_box(clay, Vector3(0, 31.0, 0), Vector3(40, 2.0, 10), PLUM)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 19.5, 10.4, 0), Vector3(1.0, 41.0, 10), PLUM)
		_bar(clay, Vector3(side * 14.2, -14.8, 3.0), Vector3(side * 14.2, 30.4, 3.0), 0.35, BRASS)


static func _lever(clay: StoryClay, part: String) -> void:
	if part == "arm":
		_bar(clay, Vector3(0, 6.0, 1.2), Vector3(0, 11.0, 1.2), 0.28, BRASS)
		clay.ball(Vector3(0, 11.3, 1.2), Vector3(1.6, 1.6, 1.6), BRASS, Vector3.ZERO, 12)
		return
	_box(clay, Vector3(0, 0.35, 0), Vector3(8.6, 0.7, 4.6), BRASS_DARK)
	_box(clay, Vector3(0, 3.2, 0), Vector3(7.8, 5.6, 3.8), PLUM)
	_box(clay, Vector3(0, 6.0, -0.2), Vector3(8.2, 0.5, 4.0), BRASS)
	for i: int in 9:
		var a: float = -1.2 + 0.3 * i
		_box(clay, Vector3(sin(a) * 2.6, 6.0 + cos(a) * 2.6, -0.8), Vector3(1.15, 5.2, 0.8), PLUM, Vector3(0, 0, -a))
	clay.ball(Vector3(0, 6.2, 0.2), Vector3(2.6, 2.0, 1.4), BRASS, Vector3.ZERO, 12)


static func _bell(clay: StoryClay, part: String) -> void:
	if part == "hammer":
		_bar(clay, Vector3(2.7, -1.0, 0.85), Vector3(2.25, 1.1, 0.85), 0.13, BRASS, 6)
		_bar(clay, Vector3(1.75, 1.12, 0.85), Vector3(2.5, 1.29, 0.85), 0.32, DARK_WOOD, 8)
		_roll(clay, Vector3(2.7, -1.0, 0.85), 0.3, 0.3, BRASS, 2, 8)
		return
	_box(clay, Vector3(0, 0, 0.15), Vector3(6.8, 5.2, 0.3), PLUM)
	_roll(clay, Vector3(-0.7, 0.1, 0.95), 2.04, 0.5, BRASS, 2, 18)
	clay.ball(Vector3(-0.7, 0.1, 1.1), Vector3(3.3, 3.3, 1.8), BRASS, Vector3.ZERO, 14)
	_roll(clay, Vector3(2.7, -1.0, 0.4), 0.4, 0.8, BRASS, 2, 8)


static func _key_board(clay: StoryClay) -> void:
	_box(clay, Vector3(0, -0.1, 0.17), Vector3(10.0, 4.6, 0.34), DARK_WOOD)
	_box(clay, Vector3(0, -0.1, 0.33), Vector3(9.0, 3.9, 0.12), PLUM)
	for i: int in 6:
		var x: float = -4.0 + 1.6 * i
		_bar(clay, Vector3(x, 0.95, 0.3), Vector3(x, 0.85, 0.95), 0.1, BRASS, 6)
		if i == 5:
			_box(clay, Vector3(x, -0.35, 0.85), Vector3(1.28, 2.6, 0.3), PAPER)
		else:
			_bar(clay, Vector3(x, 0.85, 0.8), Vector3(x, -1.5, 0.8), 0.1, BRASS, 6)
			_box(clay, Vector3(x - 0.1, -0.35, 0.92), Vector3(0.48, 0.9, 0.16), FLOORS[i])


static func _drum_house(clay: StoryClay, part: String) -> void:
	if part == "drum":
		_roll(clay, Vector3(6.2, 10.5, 0.2), 5.9, 14.2, STEEL, 0, 18)
		for side: float in NpcFigure.SIDES:
			_roll(clay, Vector3(6.2 + side * 7.4, 10.5, 0.2), 7.6, 0.8, BRASS, 0, 18)
		_bar(clay, Vector3(-5.4, 10.5, 0.2), Vector3(17.2, 10.5, 0.2), 0.7, BRASS)
		return
	if part == "sheave":
		_roll(clay, Vector3(6.2, 23.2, 0.2), 2.5, 1.4, BRASS, 0, 14)
		_bar(clay, Vector3(3.6, 23.2, 0.2), Vector3(8.8, 23.2, 0.2), 0.32, BRASS, 8)
		return
	_box(clay, Vector3(0, 0.6, 0), Vector3(40, 1.2, 24), STONE)
	_box(clay, Vector3(0, 1.2, 0), Vector3(37, 0.3, 21), WOOD)
	for x: float in [-4.2, 16.6]:
		for side: float in NpcFigure.SIDES:
			_bar(clay, Vector3(x, 1.2, side * 9.2), Vector3(x, 10.5, side * 1.6), 1.0, PLUM)
			_bar(clay, Vector3(x, 10.5, side), Vector3(x, 26.0, side), 0.55, PLUM)
		_roll(clay, Vector3(x, 10.5, 0.2), 1.9, 2.0, BRASS, 0, 14)
	_box(clay, Vector3(6.2, 26.2, 0), Vector3(21.0, 1.3, 2.4), PLUM)
	for x: float in [3.6, 8.8]:
		_box(clay, Vector3(x, 24.2, 0.2), Vector3(0.6, 4.2, 1.4), BRASS)
	_box(clay, Vector3(-12.8, 4.2, -5.0), Vector3(8.6, 6.0, 8.0), PLUM_LIT)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(-12.8 + side * 5.2, 10.6, 8.4), Vector3(0.9, 19.0, 1.0), DARK_WOOD)
	_box(clay, Vector3(-12.8, 11.5, 8.6), Vector3(10.0, 16.0, 0.5), WOOD)
	_box(clay, Vector3(-15.2, 14.2, 8.9), Vector3(4.2, 5.6, 0.3), PAPER)


static func _tag_board(clay: StoryClay) -> void:
	_box(clay, Vector3(0, 0, 0.15), Vector3(4.6, 13.0, 0.3), DARK_WOOD)
	_box(clay, Vector3(0, 0, 0.3), Vector3(3.8, 12.0, 0.12), CREAM)
	for i: int in 6:
		_box(clay, Vector3(-1.45, -5.0 + 2.0 * i, 0.38), Vector3(0.55, 1.95, 0.1), VallesLook.BANDS[i])
	_box(clay, Vector3(-0.85, 0, 0.4), Vector3(0.12, 11.6, 0.1), BRASS_DARK)
	for i: int in 5:
		var y: float = -4.7 + 2.25 * i
		clay.ball(Vector3(0.45, y + 0.35, 0.38), Vector3(0.6, 0.8, 0.2), BRASS, Vector3.ZERO, 8)
		_bar(clay, Vector3(0.45, y + 0.3, 0.36), Vector3(0.45, y + 0.04, 0.78), 0.07, BRASS, 6)
		_bar(clay, Vector3(0.45, y + 0.04, 0.78), Vector3(0.45, y + 0.28, 0.96), 0.07, BRASS, 6)


static func _weight_rack(clay: StoryClay, part: String) -> void:
	if part == "plate":
		_box(clay, Vector3(0, 0.26, 0), Vector3(5.8, 0.5, 4.6), IRON)
		return
	_box(clay, Vector3(0, 0.68, 0), Vector3(15.0, 1.36, 7.0), PLUM)
	for z: float in [-2.9, 2.9]:
		for x: float in [-7.2, 7.2]:
			_box(clay, Vector3(x, 7.4, z), Vector3(0.55, 12.8, 0.5), PLUM)
		_box(clay, Vector3(0, 13.6, z), Vector3(14.8, 0.7, 0.6), BRASS)
	for x: float in [-3.6, 3.6]:
		_bar(clay, Vector3(x, 1.2, 0), Vector3(x, 14.6, 0), 0.28, BRASS)
		_box(clay, Vector3(x, 13.6, 0), Vector3(1.0, 0.5, 6.0), BRASS)


static func _recorder(clay: StoryClay, part: String) -> void:
	if part == "drum":
		clay.disc(Vector3(-1.7, 10.85, 0), Vector2(1.05, 1.05), 3.1, PAPER, 16)
		clay.disc(Vector3(-1.7, 12.45, 0), Vector2(1.12, 1.12), 0.2, BRASS, 16)
		return
	if part == "works":
		_roll(clay, Vector3(1.0, 10.0, -1.05), 0.66, 0.12, BRASS, 2, 10)
		_box(clay, Vector3(1.0, 10.0, -0.97), Vector3(0.2, 1.2, 0.1), BRASS_DARK)
		return
	for x: float in [-3.1, 3.1]:
		for z: float in [-1.5, 1.5]:
			_bar(clay, Vector3(x, 0, z), Vector3(x, 7.6, z), 0.28, DARK_WOOD)
	_box(clay, Vector3(0, 7.8, 0), Vector3(7.6, 0.9, 4.4), WOOD)
	_box(clay, Vector3(0, 8.65, 0), Vector3(7.2, 1.0, 4.0), PLUM)
	for x: float in [-3.45, 3.45]:
		for z: float in [-1.85, 1.85]:
			_bar(clay, Vector3(x, 8.6, z), Vector3(x, 13.3, z), 0.12, BRASS, 6)
	clay.disc(Vector3(2.2, 10.0, 0.2), Vector2(0.72, 0.72), 1.9, BRASS, 12)
	_bar(clay, Vector3(2.2, 10.7, 0.3), Vector3(2.2, 10.8, 1.35), 0.08, BRASS, 6)
	_box(clay, Vector3(1.0, 9.6, -1.35), Vector3(0.5, 1.3, 0.6), BRASS_DARK)
	_box(clay, Vector3(-1.7, 9.2, 0), Vector3(2.4, 0.34, 2.4), BRASS_DARK)


static func _barometer(clay: StoryClay, part: String) -> void:
	if part == "needle":
		_box(clay, Vector3(0, -1.4, 0.49), Vector3(0.1, 0.9, 0.08), RED)
		_roll(clay, Vector3(0, -1.65, 0.49), 0.1, 0.12, BRASS, 2, 8)
		return
	if part == "scuffs":
		_box(clay, Vector3(0.74, -2.43, 0.5), Vector3(0.62, 0.26, 0.12), CORAL, Vector3(0, 0, 0.85))
		_box(clay, Vector3(-0.85, -2.1, 0.46), Vector3(0.4, 0.05, 0.08), INK, Vector3(0, 0, -0.8))
		_box(clay, Vector3(-0.3, -1.45, 0.465), Vector3(0.05, 0.6, 0.04), STEEL, Vector3(0, 0, 0.7))
		return
	clay.hoop(Vector3(0, -0.22, 0.14), Vector2(0.44, 0.44), 0.055, BRASS, Vector3.ZERO, 12)
	_box(clay, Vector3(0, -0.50, 0.14), Vector3(0.3, 0.34, 0.24), BRASS)
	_roll(clay, Vector3(0, -1.65, 0.22), 1.2, 0.44, BRASS, 2, 20)
	_roll(clay, Vector3(0, -1.65, 0.30), 0.93, 0.32, PAPER, 2, 20)


static func _tubes(clay: StoryClay) -> void:
	_box(clay, Vector3(0, 0, 0.17), Vector3(15.0, 4.4, 0.34), DARK_WOOD)
	for i: int in 5:
		var x: float = -5.6 + 2.8 * i
		_bar(clay, Vector3(x, 7.0, 0.5), Vector3(x, 0.0, 0.5), 0.26, BRASS, 8)
		_bar(clay, Vector3(x, -0.05, 0.4), Vector3(x, -0.3, 1.6), 0.26, BRASS, 8)
		clay.tube([Vector3(x, -0.3, 1.4), Vector3(x, -0.3, 1.72)], [0.35, 0.76], BRASS, 12)


static func _port(clay: StoryClay) -> void:
	_roll(clay, Vector3(0, 0, 0.15), 1.7, 0.3, BRASS_DARK, 2, 16)
	_roll(clay, Vector3(0, 0, 1.2), 0.42, 2.2, BRASS, 2, 10)
	clay.ball(Vector3(0, 0, 2.0), Vector3(1.3, 1.3, 1.3), BRASS, Vector3.ZERO, 10)
	_bar(clay, Vector3(0, 0, 2.0), Vector3(0, -0.3, 2.9), 0.3, BRASS)
	_bar(clay, Vector3(0, -0.1, 2.85), Vector3(0, -1.4, 2.85), 0.36, BRASS)


static func _gauge(clay: StoryClay, part: String) -> void:
	if part == "needle":
		_box(clay, Vector3(0, 0.5, 0.64), Vector3(0.14, 1.7, 0.08), RED)
		_roll(clay, Vector3(0, 0, 0.62), 0.18, 0.24, BRASS, 2, 8)
		return
	_roll(clay, Vector3(0, 0, 0.25), 2.35, 0.5, BRASS, 2, 22)
	_roll(clay, Vector3(0, 0, 0.35), 1.85, 0.42, PAPER, 2, 22)
	_box(clay, Vector3(0, -2.8, 0.35), Vector3(0.7, 1.0, 0.7), BRASS)


static func _plate(clay: StoryClay) -> void:
	_box(clay, Vector3(0, 0, 0.12), Vector3(10.2, 4.2, 0.24), BRASS)
	_box(clay, Vector3(0, 0, 0.2), Vector3(9.6, 3.6, 0.16), PLUM)
	_box(clay, Vector3(0, 0, 0.27), Vector3(8.6, 2.7, 0.16), CREAM)


static func _call_button(clay: StoryClay, part: String) -> void:
	if part == "lamp":
		clay.ball(Vector3(0, 1.05, 0.4), Vector3(0.8, 0.8, 0.7), Color.WHITE, Vector3.ZERO, 12)
		return
	_box(clay, Vector3(0, 0, 0.13), Vector3(2.0, 4.2, 0.26), BRASS)
	_roll(clay, Vector3(0, 1.05, 0.3), 0.52, 0.2, BRASS_DARK, 2, 14)
	_roll(clay, Vector3(0, -0.55, 0.3), 0.56, 0.22, BRASS_DARK, 2, 14)
	_roll(clay, Vector3(0, -0.55, 0.42), 0.38, 0.4, CREAM, 2, 14)


static func _landing(clay: StoryClay, part: String) -> void:
	if part != "body":
		var side: float = -1.0 if part == "leaf_l" else 1.0
		_box(clay, Vector3(side * 3.0, 10.3, -0.45), Vector3(5.9, 20.4, 0.6), PLUM_LIT)
		_box(clay, Vector3(side * 3.0, 13.0, -0.1), Vector3(4.4, 12.4, 0.2), INK)
		return
	_box(clay, Vector3(0, 11.0, -1.7), Vector3(22.8, 22.0, 1.4), PLUM)
	_box(clay, Vector3(0, 10.3, -0.95), Vector3(12.2, 20.6, 0.2), PLUM_LIT)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 8.7, 10.5, 0.6), Vector3(5.2, 21.0, 2.6), PLUM)
		_bar(clay, Vector3(side * 11.15, 0.42, 1.6), Vector3(side * 11.15, 20.6, 1.6), 0.6, BRASS)
	_box(clay, Vector3(0, 24.0, -1.0), Vector3(15.0, 6.6, 1.4), PLUM)
	var hood: Array = []
	for i: int in 9:
		hood.append(Vector3(cos(PI * i / 8) * 9.6, 21.0 + sin(PI * i / 8) * 7.0, 0.6))
	clay.tube(hood, [1.2, 1.2, 1.2, 1.2, 1.2, 1.2, 1.2, 1.2, 1.2], PLUM, 8)
	_box(clay, Vector3(0, 21.0, 0.9), Vector3(23.6, 1.0, 2.4), BRASS)
	_box(clay, Vector3(0, 0.12, 0.6), Vector3(12.6, 0.24, 2.8), BRASS)


static func _stairs_door(clay: StoryClay) -> void:
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 5.9, 11.0, 0.6), Vector3(1.3, 22.0, 1.6), DARK_WOOD)
	_box(clay, Vector3(0, 22.3, 0.6), Vector3(13.6, 1.5, 1.8), DARK_WOOD)
	for i: int in 5:
		_box(clay, Vector3(-4.2 + 2.1 * i, 11.0, 0.3), Vector3(2.06, 21.6, 0.6), WOOD)
	_roll(clay, Vector3(0, 17.0, 0.6), 1.85, 0.4, BRASS, 2, 18)
	_box(clay, Vector3(0, 13.7, 0.65), Vector3(7.4, 2.1, 0.22), CREAM)
	_bar(clay, Vector3(4.0, 9.0, 0.5), Vector3(4.0, 9.0, 1.35), 0.16, BRASS, 6)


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
	var title: String = "rock_%d" % band
	if not _shared.has(title):
		var finish: StandardMaterial3D = _finish("cloth").duplicate()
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
