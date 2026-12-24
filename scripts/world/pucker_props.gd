class_name PuckerProps
extends Node3D
## The things on Pucker Lake's south beach and at the North Drain (slice 491): PuckerProps.make("chair").
## Every prop stands on its origin, looks along -Z and stays inside SIZES up to a tall hat's height.
## Nothing here is part of the game's rules: whoever places a prop also tells it what state it is in.

## Ground covered, in metres, with the origin in the middle.
const SIZES: Dictionary[String, Vector2] = {
	"chair": Vector2(1.7, 2.0), "hut": Vector2(1.7, 1.6), "towel_rack": Vector2(1.6, 0.7), "sign": Vector2(1.4, 0.4),
	"float_line": Vector2(6.0, 0.4), "buoy": Vector2(0.6, 0.6), "settling_pan": Vector2(2.6, 1.6), "drum": Vector2(2.4, 1.9),
	"raft": Vector2(2.1, 2.1), "headwall": Vector2(4.3, 2.2), "fan": Vector2(1.8, 0.9), "dock": Vector2(1.7, 6.1),
	"umbrella": Vector2(2.4, 2.4), "float_ring": Vector2(1.3, 1.3), "bathing_cap": Vector2(1.0, 1.0),
}
## Each prop's moving parts, and the joint each turns on. Every prop has a "body" too.
const PARTS: Dictionary[String, Dictionary] = {
	"hut": {"flame": Vector3(0.70, 1.555, -0.64)},
	"drum": {"wheel": Vector3(-0.12, 0.86, 0), "stones": Vector3(-0.12, 0.86, 0), "trickle": Vector3(0.86, 1.4, 0.1)},
	"raft": {"reel": Vector3(0.45, 0.90, 0.60)},
	"headwall": {"door": Vector3(1.565, 0, -0.285), "moss": Vector3.ZERO},
	"fan": {"blades": Vector3(0, 1.0, 0)},
	"umbrella": {
		"open_0": Vector3.ZERO, "open_1": Vector3.ZERO, "open_2": Vector3.ZERO, "furled_0": Vector3.ZERO, "furled_1": Vector3.ZERO,
		"furled_2": Vector3.ZERO, "towel_0": Vector3.ZERO, "towel_1": Vector3.ZERO, "towel_2": Vector3.ZERO,
	},
}
## Where things go: the place and the turn. Whatever is written on a board hangs on its marker unturned
## (a Label3D reads from the front). "Seat" is a sitting figure's origin, at the height of the footrest.
const MARKERS: Dictionary[String, Dictionary] = {
	"chair": {"Seat": [Vector3(0, 1.25, 0.05), Vector3.ZERO], "Foot": [Vector3(0, 0, -0.98), Vector3.ZERO]},
	"hut": {"Board": [Vector3(0, 1.985, -0.604), Vector3(0, PI, 0)], "Lantern": [Vector3(0.70, 1.60, -0.64), Vector3.ZERO], "Radio": [Vector3(-0.13, 1.105, -0.68), Vector3.ZERO]},
	"towel_rack": {"Take": [Vector3(0, 1.0, -0.30), Vector3.ZERO]},
	"sign": {"Words": [Vector3(0, 1.156, -0.069), Vector3(0, PI, 0)]},
	"float_line": {"EndL": [Vector3(-2.95, 0.09, 0), Vector3.ZERO], "EndR": [Vector3(2.95, 0.09, 0), Vector3.ZERO]},
	"buoy": {"Number": [Vector3(0, 0.401, -0.242), Vector3(-0.327, PI, 0)], "NumberBack": [Vector3(0, 0.401, 0.242), Vector3(-0.327, 0, 0)]},
	"settling_pan": {"Inlet": [Vector3(-1.05, 0.30, 0.30), Vector3.ZERO], "Mud": [Vector3(0.28, 0.14, -0.06), Vector3.ZERO]},
	"drum": {"Feed": [Vector3(0.83, 1.52, 0.80), Vector3.ZERO]},
	"raft": {"Deck": [Vector3(0, 0.496, 0), Vector3.ZERO], "Lead": [Vector3(0.45, 0.74, -0.948), Vector3.ZERO]},
	"headwall": {
		"Pipe1": [Vector3(-1.42, 0.80, -0.68), Vector3.ZERO], "Pipe2": [Vector3(-0.60, 0.80, -0.76), Vector3.ZERO],
		"Pipe3": [Vector3(0.22, 0.80, -0.70), Vector3.ZERO], "Doorway": [Vector3(1.185, 0, -0.30), Vector3.ZERO],
	},
	"fan": {"Tag": [Vector3(0.44, 0.530, -0.274), Vector3(0, PI, -0.06)]},
	"dock": {"End": [Vector3(0, 0.72, -2.4), Vector3.ZERO], "Ladder": [Vector3(0, 0, -2.98), Vector3.ZERO]},
	"umbrella": {"Towel": [Vector3(0.45, 0.05, -0.1), Vector3.ZERO]},
	"float_ring": {"Middle": [Vector3(0, 0.18, 0), Vector3.ZERO]},
	"bathing_cap": {},
}
## The room for writing round a marker, in metres.
const BOARDS: Dictionary[String, Vector2] = {
	"Board": Vector2(0.60, 0.23), "Words": Vector2(1.16, 0.76), "Number": Vector2(0.14, 0.11), "NumberBack": Vector2(0.14, 0.11), "Tag": Vector2(0.22, 0.10),
}
## What goes round while it runs: the part, its axle and its pace in radians a second.
const SPINS: Dictionary[String, Array] = {
	"drum": ["wheel", Vector3.LEFT, 0.9], "fan": ["blades", Vector3.BACK, 5.0], "raft": ["reel", Vector3.RIGHT, 2.0],
}
const COLOR_SETS: int = 3
const START_S: float = 1.6
const DOOR_TURN: float = -1.45
const LAMP := Color("#ffb75e")
## The recovery shapes' colors.
const WHITE := Color("#f6eedf")
const CORAL := Color("#cf5f50")
const TEAL := Color("#3f9290")
const SUN := Color("#e9b24a")
const WOOD := Color("#a9744a")
const DARK_WOOD := Color("#7a5136")
const ROPE := Color("#d9bb88")
const STEEL := Color("#8a9296")
const IRON := Color("#59636a")
const STONE := Color("#bfa98f")
const INSIDE := Color("#2a2428")
## Finish: how rough it is.
const FINISHES: Dictionary[String, float] = {"cloth": 0.88, "satin": 0.55, "metal": 0.40, "gloss": 0.30, "glow": 0.5, "glass": 0.12}

## Not a const, so a test can take the models away.
static var folder: String = "res://assets/voxels_cute/"
static var _shared: Dictionary[String, StandardMaterial3D] = {}  # One a finish, never more.

var id: String
var parts: Dictionary[String, MeshInstance3D] = {}
## 0 is out, 1 is the hut's lantern at its brightest.
var lit: float = 0.0: set = set_lit
## The headwall's door: 0 is shut, 1 is open.
var open: float = 0.0: set = set_open
## The drum, the fan or the raft's reel turns.
var running: bool = false: set = set_running
## The headwall with moss and flowers on it.
var mossy: bool = false: set = set_mossy
## The beach umbrella: put away, and which of its COLOR_SETS.
var furled: bool = false: set = set_furled
var colors: int = 0: set = set_colors
var _pace: float = 0.0
var _turned: float = 0.0
var _lamp: OmniLight3D


static func make(prop_id: String) -> PuckerProps:
	var prop := PuckerProps.new()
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
	if prop_id == "hut":
		prop._light_up()
	prop._show_state()
	return prop


## The engine starts every _process when a node enters the tree; only what turns may keep it.
func _ready() -> void:
	set_process(SPINS.has(id) and (running or _pace > 0.0))


func set_lit(value: float) -> void:
	lit = clampf(value, 0.0, 1.0)
	_show_state()


func set_open(value: float) -> void:
	open = clampf(value, 0.0, 1.0)
	_show_state()


func set_running(value: bool) -> void:
	running = value
	_show_state()
	set_process(SPINS.has(id) and (running or _pace > 0.0))


func set_mossy(value: bool) -> void:
	mossy = value
	_show_state()


func set_furled(value: bool) -> void:
	furled = value
	_show_state()


func set_colors(value: int) -> void:
	colors = posmod(value, COLOR_SETS)
	_show_state()


func _process(delta: float) -> void:
	advance(delta)


## Stops at once, with no run-down: for a state that was already so.
func halt() -> void:
	running = false
	_pace = 0.0
	set_process(false)


## Turns what turns. It gathers pace and runs down softly; with reduced effects it stands still.
func advance(delta: float) -> void:
	if not SPINS.has(id):
		return
	_pace = 0.0 if GameSettings.reduced_effects() else move_toward(_pace, 1.0 if running else 0.0, delta / START_S)
	var spin: Array = SPINS[id]
	_turned = fmod(_turned + float(spin[2]) * _pace * delta, TAU)
	parts[spin[0]].basis = Basis(spin[1], _turned)
	if id == "drum":  # The stones ride a little way up, and slide back.
		parts["stones"].rotation.x = -_pace * (0.30 + 0.07 * sin(_turned * 5.0) + 0.04 * sin(_turned * 11.0))
	if not running and _pace == 0.0:
		set_process(false)


func _show_state() -> void:
	if parts.has("flame"):
		parts["flame"].visible = lit > 0.0
		parts["flame"].scale = Vector3.ONE * (0.55 + 0.45 * lit)
		(parts["flame"].material_override as StandardMaterial3D).emission_energy_multiplier = 0.6 + 2.4 * lit
		_lamp.visible = lit > 0.0
		_lamp.light_energy = 1.4 * lit
	if parts.has("door"):
		parts["door"].rotation.y = DOOR_TURN * open
		parts["moss"].visible = mossy
	if parts.has("trickle"):
		parts["trickle"].visible = running
	if parts.has("open_0"):
		for i: int in COLOR_SETS:
			parts["open_%d" % i].visible = i == colors and not furled
			parts["furled_%d" % i].visible = i == colors and furled
			parts["towel_%d" % i].visible = i == colors


func _light_up() -> void:
	var flame := StandardMaterial3D.new()  # This hut's own: another hut may be dark.
	flame.albedo_color = LAMP
	flame.emission_enabled = true
	flame.emission = LAMP
	parts["flame"].material_override = flame
	_lamp = OmniLight3D.new()
	_lamp.name = "Lamp"
	_lamp.light_color = LAMP
	_lamp.omni_range = 3.5
	_lamp.position = MARKERS["hut"]["Lantern"][0]
	add_child(_lamp)


static func _wanted(prop_id: String) -> Array:
	return ["body"] + (PARTS.get(prop_id, {}) as Dictionary).keys()


func _modelled() -> bool:
	var path: String = folder + "pucker_%s.glb" % id
	var scene := load(path) as PackedScene if SIZES.has(id) and ResourceLoader.exists(path) else null
	if scene == null or not scene.can_instantiate():
		return false
	var model: Node = scene.instantiate()
	for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface: int in piece.mesh.get_surface_count():
			var finish: Material = piece.mesh.surface_get_material(surface)
			if finish != null and FINISHES.has(finish.resource_name):
				piece.mesh.surface_set_material(surface, _finish(finish.resource_name))
		_piece(String(piece.name), piece.mesh, piece.position)
	model.free()
	if parts.has_all(_wanted(id)):
		return true
	for part: MeshInstance3D in parts.values():
		part.free()
	parts.clear()
	return false


## Stands in for a model that cannot be read, on the same joints.
func _recover() -> void:
	var joints: Dictionary = PARTS.get(id, {})
	for part: String in _wanted(id):
		var at: Vector3 = joints.get(part, Vector3.ZERO)
		var clay := StoryClay.new()
		clay.place = Transform3D(Basis.IDENTITY, -at / StoryClay.UNIT_M)
		_rebuild(clay, part)
		_piece(part, clay.mesh(), at)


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
			finish.albedo_color = Color(1, 1, 1, 0.35)
		else:
			OperatorArt.edged(finish)
		_shared[title] = finish
	return _shared[title]


## The same thing in a few rounded pieces, in 0.1 m from the prop's own origin.
func _rebuild(clay: StoryClay, part: String) -> void:
	match id:
		"chair": _rebuild_chair(clay)
		"hut": _rebuild_hut(clay, part)
		"drum": _rebuild_drum(clay, part)
		"raft": _rebuild_raft(clay, part)
		"headwall": _rebuild_headwall(clay, part)
		"fan": _rebuild_fan(clay, part)
		"umbrella": _rebuild_umbrella(clay, part)
		"towel_rack":
			for i: int in 4:
				_box(clay, Vector3(i % 2 * 14.8 - 7.4, 7.85, i / 2 * 5.0 - 2.5), Vector3(0.7, 15.7, 0.7), WHITE)
				_box(clay, Vector3(0, 2.35 + i * 3.35, 0), Vector3(14.6, 0.3, 4.8), WOOD)
				for pile: int in 3:
					_box(clay, Vector3((pile - 1) * 4.7, 3.55 + i * 3.35, -0.05), Vector3(4.5, 2.2, 4.3), [TEAL, WHITE, SUN, WHITE, CORAL][(pile + i * 2) % 5])
			_box(clay, Vector3(0, 15.8, 0), Vector3(15.6, 0.6, 5.8), CORAL)
		"sign":
			for side: float in NpcFigure.SIDES:
				_box(clay, Vector3(side * 5.2, 8.35, 0.3), Vector3(1.0, 17.3, 0.9), WHITE)
				clay.ball(Vector3(side * 5.2, 0.5, 0.3), Vector3(1.8, 1.2, 2.8), WHITE, Vector3.ZERO, 8)
				clay.ball(Vector3(side * 5.2, 17.2, 0.3), Vector3.ONE * 1.2, CORAL, Vector3.ZERO, 8)
			_box(clay, Vector3(0, 11.56, -0.36), Vector3(13.4, 9.3, 0.5), TEAL)
			_box(clay, Vector3(0, 11.56, -0.45), Vector3(12.4, 8.3, 0.44), WHITE)
		"float_line":
			_bar(clay, Vector3(-29.0, 1.0, 0), Vector3(29.0, 1.0, 0), 0.13, ROPE)
			for i: int in 13:
				clay.ball(Vector3((i - 6) * 4.5, 1.05, 0.5 * sin((i - 6) * 0.495)), Vector3(3.0, 2.1, 2.1), [CORAL, WHITE, TEAL, SUN, WHITE][i % 5], Vector3.ZERO, 8, 0.8)
		"buoy":
			clay.disc(Vector3(0, 1.1, 0), Vector2(2.45, 2.45), 2.2, TEAL, 14)
			clay.disc(Vector3(0, 2.5, 0), Vector2(2.6, 2.6), 0.7, WHITE, 14)
			clay.tube([Vector3(0, 2.9, 0), Vector3(0, 6.3, 0)], [2.35, 1.2], CORAL, 14)
			for back: float in NpcFigure.SIDES:
				clay.ball(Vector3(0, 3.95, back * 2.15), Vector3(1.9, 1.9, 0.5), WHITE, Vector3(-back * 0.327, 0, 0), 12)
			clay.hoop(Vector3(0, 7.4, 0), Vector2(1.2, 1.2), 0.16, STEEL, Vector3.ZERO, 10)
		"settling_pan":
			_box(clay, Vector3(0, 0.4, 0), Vector3(23.2, 0.8, 13.8), IRON)
			for side: float in NpcFigure.SIDES:
				_box(clay, Vector3(0, 2.1, side * 6.9), Vector3(24.0, 3.4, 0.6), STEEL)
				_box(clay, Vector3(side * 11.7, 2.1, 0), Vector3(0.6, 3.4, 14.0), STEEL)
			for band: int in 4:  # the mud's lines, one inside the other
				clay.disc(Vector3(0.4 * band, 1.2 + 0.07 * band, 0), Vector2(11.4 - band * 2.4, 6.7 - band * 1.4), 0.8, [Color("#c0673a"), Color("#ebb274")][band % 2], 16)
			_roll(clay, Vector3(-12.3, 3.05, 3.0), Vector3(-10.1, 3.05, 3.0), 0.6, IRON)
		"dock":
			for i: int in 9:
				_box(clay, Vector3(0, 6.9, (i - 4) * 6.5 + 0.6), Vector3(15.2, 0.6, 6.3), WOOD.lightened(0.09 * (i % 2)))
			for side: float in NpcFigure.SIDES:
				_box(clay, Vector3(side * 5.0, 6.1, 0.6), Vector3(1.0, 1.1, 57.0), DARK_WOOD)
				for z: float in [-27.2, 0.0, 27.2]:
					_bar(clay, Vector3(side * 7.1, 0.6, z), Vector3(side * 7.1, 10.0, z), 0.8, DARK_WOOD)
				clay.tube([Vector3(side * 2.2, 0.2, -29.5), Vector3(side * 2.2, 10.2, -29.5), Vector3(side * 2.2, 7.2, -27.0)], [0.24, 0.24, 0.24], WHITE, 6)
			for i: int in 3:
				_box(clay, Vector3(0, 1.2 + i * 2.0, -29.4), Vector3(4.4, 0.4, 0.75), WHITE)
		"float_ring":
			for band: int in 8:
				var path: Array = []
				for i: int in 3:
					path.append(Vector3(4.25, 0, 0).rotated(Vector3.UP, TAU * (band + i / 2.0) / 8) + Vector3(0, 1.8, 0))
				clay.tube(path, [1.8, 1.8, 1.8], SUN if band % 2 else WHITE, 8)
		"bathing_cap":
			clay.disc(Vector3(0, -3.7, 0.15), Vector2(4.2, 4.3), 2.4, WHITE, 14)
			clay.ball(Vector3(0, -2.2, 0.15), Vector3(8.2, 5.4, 8.2), WHITE, Vector3.ZERO, 12)
			for i: int in 27:  # frills, in three rows
				var up: float = [-0.1, 0.45, 1.0][i / 9]
				var way: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK, up).rotated(Vector3.UP, TAU * (i + i / 9 * 0.5) / 9)
				clay.ball(Vector3(0, -3.5, 0.15) + way * 3.7, Vector3(2.2, 1.3, 2.2), WHITE, Vector3.ZERO, 6)
			clay.ball(Vector3(3.9, -2.2, -1.7), Vector3(1.0, 1.4, 1.4), CORAL, Vector3(0, 0.4, 0), 8)
		_:
			clay.ball(Vector3(0, 2.5, 0), Vector3.ONE * 5.0, WOOD, Vector3.ZERO, 14, 0.75)


## A soft box.
static func _box(clay: StoryClay, at: Vector3, size: Vector3, tint: Color, turn := Vector3.ZERO) -> void:
	clay.ball(at, size, tint, turn, 8, 0.06)


## A straight round bar, `r` thick.
static func _bar(clay: StoryClay, from: Vector3, to: Vector3, r: float, tint: Color, sides: int = 6) -> void:
	clay.tube([from, to], [r, r], tint, sides)


## A thick round piece from one end to the other, with flat ends.
static func _roll(clay: StoryClay, from: Vector3, to: Vector3, r: float, tint: Color, sides: int = 12) -> void:
	var was: Transform3D = clay.place
	clay.place = was * Transform3D(Basis(Quaternion(Vector3.UP, from.direction_to(to))), (from + to) / 2)
	clay.disc(Vector3.ZERO, Vector2(r, r), from.distance_to(to), tint, sides)
	clay.place = was


## An open umbrella: eight gores in turn.
static func _canopy(clay: StoryClay, top: Vector3, r: float, high: float, tint: Color, turn := Vector3.ZERO) -> void:
	var was: Transform3D = clay.place
	clay.place = was * Transform3D(Basis.from_euler(turn), top)
	for i: int in 8:
		var loops: Array[PackedVector3Array] = []
		for at: Vector2 in [Vector2(0.02, 0), Vector2(0.6, 0.35), Vector2(1, 1)]:
			var one: Vector3 = Vector3(r * at.x, -high * at.y, 0).rotated(Vector3.DOWN, TAU * i / 8)
			var two: Vector3 = Vector3(r * at.x, -high * at.y, 0).rotated(Vector3.DOWN, TAU * (i + 1) / 8)
			loops.append(PackedVector3Array([one, two, two + Vector3.DOWN * 0.4, one + Vector3.DOWN * 0.4]))
		clay.skin(loops, WHITE if i % 2 else tint)
	clay.place = was


static func _rebuild_chair(clay: StoryClay) -> void:
	for side: float in NpcFigure.SIDES:
		_bar(clay, Vector3(side * 7.2, 0.4, -6.0), Vector3(side * 4.1, 17.0, -1.4), 0.55, WHITE)
		_bar(clay, Vector3(side * 7.2, 0.4, 7.8), Vector3(side * 4.1, 17.0, 3.8), 0.55, WHITE)
		_box(clay, Vector3(side * 3.55, 17.25, 0.2), Vector3(1.35, 0.5, 6.6), WHITE)
		_bar(clay, Vector3(side * 4.75, 14.0, -2.2), Vector3(side * 4.75, 14.0, 4.5), 0.3, WHITE)
		_bar(clay, Vector3(side * 2.5, 0.3, -9.3), Vector3(side * 2.5, 12.5, -4.7), 0.3, WHITE)
	_bar(clay, Vector3(-5.1, 11.6, 5.1), Vector3(5.1, 11.6, 5.1), 0.3, WHITE)
	_box(clay, Vector3(0, 14.25, 1.4), Vector3(9.6, 0.5, 5.6), WHITE)
	_box(clay, Vector3(0, 12.25, -2.8), Vector3(9.8, 0.5, 3.4), WOOD)
	_box(clay, Vector3(0, 18.1, 4.0), Vector3(6.9, 8.6, 0.4), WHITE, Vector3(0.15, 0, 0))
	for i: int in 5:
		var up: float = (i + 0.75) / 5.4
		_box(clay, Vector3(0, 12.7 * up, -9.3 + 4.6 * up), Vector3(5.0, 0.4, 0.8), WOOD)
	_bar(clay, Vector3(0, 11.0, 5.5), Vector3(0, 35.0, 6.0), 0.3, DARK_WOOD)
	_canopy(clay, Vector3(0, 34.8, 7.0), 10.0, 4.0, CORAL, Vector3(0.24, 0, 0))


static func _rebuild_hut(clay: StoryClay, part: String) -> void:
	if part == "flame":
		clay.ball(Vector3(7.0, 15.9, -6.4), Vector3(0.7, 1.2, 0.7), SUN, Vector3.ZERO, 8)
		return
	_box(clay, Vector3(0, 0.5, 0), Vector3(13.4, 1.0, 12.4), DARK_WOOD)
	_box(clay, Vector3(0, 10.6, 0), Vector3(12.0, 20.0, 10.8), WHITE)
	for side: float in NpcFigure.SIDES:  # stripes right through, front to back and side to side
		_box(clay, Vector3(side * 3.6, 10.6, 0), Vector3(2.4, 19.8, 11.2), TEAL)
		_box(clay, Vector3(0, 10.6, side * 2.4), Vector3(12.4, 19.8, 2.2), TEAL)
		_box(clay, Vector3(side * 3.7, 23.1, 0), Vector3(9.5, 0.7, 14.6), CORAL, Vector3(0, 0, -side * 0.60))
	var gables: Array[PackedVector3Array] = []
	for z: float in [-5.5, 5.5]:
		gables.append(PackedVector3Array([Vector3(-6.4, 20.4, z), Vector3(0, 25.2, z), Vector3(6.4, 20.4, z)]))
	clay.skin(gables, WHITE)
	_box(clay, Vector3(0, 13.4, -5.4), Vector3(8.0, 7.2, 0.8), Color("#4b3a38"))
	_box(clay, Vector3(0, 10.05, -6.1), Vector3(8.6, 0.5, 2.2), WOOD)
	_box(clay, Vector3(-1.3, 11.0, -6.6), Vector3(2.7, 1.5, 1.1), CORAL)
	_box(clay, Vector3(0, 19.85, -5.75), Vector3(6.8, 3.1, 0.5), WHITE)
	_bar(clay, Vector3(5.5, 18.0, -5.2), Vector3(7.0, 17.4, -6.4), 0.15, IRON)
	_bar(clay, Vector3(7.0, 14.9, -5.8), Vector3(7.0, 17.2, -5.8), 0.12, IRON)
	_roll(clay, Vector3(7.0, 14.7, -6.4), Vector3(7.0, 15.4, -6.4), 0.7, IRON, 8)
	_bar(clay, Vector3(7.0, 15.3, -6.4), Vector3(7.0, 15.75, -6.4), 0.2, WHITE)
	_roll(clay, Vector3(7.0, 17.0, -6.4), Vector3(7.0, 17.5, -6.4), 0.8, IRON, 8)


static func _rebuild_drum(clay: StoryClay, part: String) -> void:
	var axle := Vector3(-1.2, 8.6, 0)
	match part:
		"body":
			for side: float in NpcFigure.SIDES:
				for x: float in [-9.2, 10.6]:
					_bar(clay, Vector3(x, 0.45, side * 6.2), Vector3(x, 9.0, side * 0.7), 0.5, WOOD)
				_box(clay, Vector3(0.7, 1.25, side * 5.65), Vector3(21.2, 0.8, 0.8), DARK_WOOD)
				_box(clay, Vector3(8.28 + side * 1.05, 15.1, 4.2), Vector3(0.3, 1.1, 9.5), WOOD)
				_bar(clay, Vector3(8.28 + side * 1.2, 0.4, 8.2), Vector3(8.28 + side * 0.9, 14.8, 7.4), 0.27, DARK_WOOD)
			_box(clay, Vector3(-9.2, 8.7, 0), Vector3(0.8, 1.3, 2.0), WOOD)
			_box(clay, Vector3(10.6, 8.7, 0), Vector3(0.8, 1.3, 2.0), WOOD)
			_box(clay, Vector3(8.28, 2.7, 8.07), Vector3(3.2, 0.6, 0.6), WOOD)
			_box(clay, Vector3(8.28, 14.7, 4.2), Vector3(2.1, 0.3, 9.5), WOOD)
		"wheel":
			_bar(clay, Vector3(-10.0, 8.6, 0), Vector3(11.4, 8.6, 0), 0.36, IRON)
			for i: int in 8:
				var a: float = TAU * i / 8
				_box(clay, axle + Vector3(0, cos(a), sin(a)) * 4.75, Vector3(13.0, 0.4, 1.7), WOOD, Vector3(a, 0, 0))
				if i % 2 == 0:
					_box(clay, Vector3(8.28, 8.6, 0) + Vector3(0, cos(a), sin(a)) * 5.4, Vector3(2.2, 1.7, 0.6), WHITE if i else CORAL, Vector3(a, 0, 0))
			for x: float in [-7.3, 5.0, 8.28]:
				clay.hoop(Vector3(x, 8.6, 0), Vector2(10.0, 10.0), 0.35, TEAL, Vector3(0, PI / 2, 0), 12)
				for i: int in 2:
					_box(clay, Vector3(x, 8.6, 0), Vector3(0.4, 9.8, 0.5), DARK_WOOD, Vector3(i * PI / 2, 0, 0))
		"stones":
			for i: int in 7:
				clay.ball(axle + Vector3(-5.1 + i * 1.7, -3.85, 0.5 * sin(i * 2.4)), Vector3(2.4, 1.8, 2.2), STONE.lightened(0.4), Vector3(0, i, 0), 8, 0.8)
		"trickle":
			_box(clay, Vector3(8.28, 15.0, 4.2), Vector3(1.8, 0.2, 9.4), Color("#d98a72"))
			_box(clay, Vector3(8.28, 13.2, -1.5), Vector3(1.6, 3.2, 0.3), Color("#e2a088"))


static func _rebuild_raft(clay: StoryClay, part: String) -> void:
	if part == "reel":
		_roll(clay, Vector3(3.1, 9.0, 6.0), Vector3(5.9, 9.0, 6.0), 1.25, ROPE, 10)
		for x: float in [3.05, 5.95]:
			_roll(clay, Vector3(x - 0.15, 9.0, 6.0), Vector3(x + 0.15, 9.0, 6.0), 1.7, CORAL, 12)
		_bar(clay, Vector3(1.9, 9.0, 6.0), Vector3(7.4, 9.0, 6.0), 0.18, IRON)
		_box(clay, Vector3(7.4, 9.6, 6.0), Vector3(0.3, 1.5, 0.4), WOOD)
		return
	for side: float in NpcFigure.SIDES:
		for z: float in [-9.1, 0.5]:
			_roll(clay, Vector3(side * 6.6, 2.1, z), Vector3(side * 6.6, 2.1, z + 8.6), 2.1, CORAL if side * z > 0 else TEAL, 12)
		_bar(clay, Vector3(4.5 + side * 2.1, 4.8, 6.0), Vector3(4.5 + side * 2.1, 9.3, 6.0), 0.3, WOOD)
	for i: int in 5:
		_box(clay, Vector3(0, 4.46, (i - 2) * 3.95), Vector3(19.6, 1.0, 3.85), WOOD.lightened(0.08 * (i % 2)))
	clay.tube([Vector3(4.5, 4.8, 1.6), Vector3(4.5, 11.0, 0.4), Vector3(4.5, 12.1, -4.5), Vector3(4.5, 12.1, -9.4)], [0.35, 0.35, 0.32, 0.3], DARK_WOOD, 6)
	_bar(clay, Vector3(4.5, 12.0, -9.3), Vector3(4.5, 8.5, -9.3), 0.09, ROPE)
	clay.ball(Vector3(4.5, 8.1, -9.3), Vector3(0.8, 1.5, 0.8), IRON, Vector3.ZERO, 8)
	_box(clay, Vector3(-4.8, 6.4, 4.2), Vector3(4.8, 3.3, 4.0), WHITE)


static func _rebuild_headwall(clay: StoryClay, part: String) -> void:
	match part:
		"body":
			for i: int in 18:  # four courses of stones, every other one shifted by half
				var left: float = -20.2 + (i % 5) * 6.8 - (i / 5 % 2) * 3.4
				var right: float = minf(left + 6.9, 7.1)
				left = maxf(left, -20.2)
				if right - left > 1.0:
					clay.ball(Vector3((left + right) / 2, 1.85 + i / 5 * 3.7, 1.2), Vector3(right - left, 3.95, 7.0), STONE.darkened(0.06 * (i * 3 % 4)), Vector3.ZERO, 8, 0.3)
			clay.ball(Vector3(18.2, 7.4, 1.2), Vector3(4.2, 15.0, 7.0), STONE, Vector3.ZERO, 8, 0.3)
			clay.ball(Vector3(0, 16.6, 1.2), Vector3(40.4, 4.2, 7.0), STONE.darkened(0.08), Vector3.ZERO, 8, 0.1)
			_box(clay, Vector3(0, 19.0, 1.2), Vector3(40.6, 1.9, 8.2), STONE.lightened(0.3))
			_box(clay, Vector3(11.8, 7.5, 3.4), Vector3(9.6, 15.0, 0.6), INSIDE)
			for y: float in [3.0, 11.6]:
				_box(clay, Vector3(16.3, y, -2.3), Vector3(1.6, 0.9, 1.2), IRON)
			for at: Vector3 in [Vector3(-14.2, 8, -6.8), Vector3(-6.0, 8, -7.6), Vector3(2.2, 8, -7.0)]:
				_roll(clay, at + Vector3(0, 0, 0.7), Vector3(at.x, 8, -1.6), 2.35, STEEL, 12)
				_roll(clay, at + Vector3(0, 0, 0.2), at + Vector3(0, 0, 0.8), 2.95, STEEL, 12)
				_roll(clay, at + Vector3(0, 0, 0.1), at + Vector3(0, 0, 0.4), 2.15, INSIDE, 12)
		"door":
			_box(clay, Vector3(11.85, 7.4, -2.85), Vector3(7.8, 14.0, 0.5), STEEL)
			for y: float in [3.0, 11.6]:
				_box(clay, Vector3(12.0, y, -3.2), Vector3(7.2, 0.9, 0.3), IRON)
			_roll(clay, Vector3(10.2, 7.4, -3.0), Vector3(10.2, 7.4, -3.7), 0.9, CORAL, 10)
		"moss":
			for i: int in 8:
				clay.ball(Vector3(-17.5 + i * 5.0, 19.8, 1.0 + 1.6 * sin(i * 2.1)), Vector3(4.2, 1.0, 3.4), Color("#7ba657"), Vector3.ZERO, 8)
				if i < 5:
					clay.ball(Vector3(-17.5 + i * 5.0, 18.0, -2.7), Vector3(1.9, 2.6, 1.6), Color("#86ae58"), Vector3.ZERO, 8)


static func _rebuild_fan(clay: StoryClay, part: String) -> void:
	var mid := Vector3(0, 10, 0)
	if part == "blades":
		_bar(clay, mid, mid + Vector3(0, 0, 2.0), 0.35, IRON)
		_roll(clay, mid - Vector3(0, 0, 1.2), mid + Vector3(0, 0, 1.2), 2.0, CORAL, 12)
		for i: int in 6:
			var a: float = TAU * i / 6
			clay.ball(mid + Vector3(0, 4.4, 0).rotated(Vector3.BACK, a), Vector3(4.6, 6.2, 0.5), Color("#a6d2ff") if i % 2 else Color("#2f88ff"), Vector3(0, 0, a), 10)
		return
	for z: float in [-1.6, 0.0, 1.6]:
		clay.hoop(mid + Vector3(0, 0, z), Vector2(16.6, 16.6), 0.5, WHITE if z else TEAL, Vector3.ZERO, 20)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 6.9, 2.4, 0), Vector3(1.4, 4.6, 2.8), TEAL)
		_box(clay, Vector3(side * 7.2, 0.35, 0), Vector3(2.4, 0.7, 5.6), TEAL)
		for i: int in 3:  # the guard
			var way: Vector3 = Vector3(8.3, 0, 0).rotated(Vector3.BACK, i * PI / 3 + 0.13)
			_bar(clay, mid - way + Vector3(0, 0, side * 2.0), mid + way + Vector3(0, 0, side * 2.0), 0.12, STEEL)
	_bar(clay, Vector3(3.4, 5.55, -2.0), Vector3(3.4, 5.55, -2.65), 0.12, ROPE)
	_box(clay, Vector3(4.4, 5.45, -2.65), Vector3(2.7, 1.7, 0.14), WHITE, Vector3(0, 0, 0.06))


static func _rebuild_umbrella(clay: StoryClay, part: String) -> void:
	if part == "body":
		clay.disc(Vector3(0, 0.12, 0), Vector2(10.6, 10.6), 0.24, ROPE, 20)
		clay.ball(Vector3(0, 0.6, 0), Vector3(3.4, 1.2, 3.4), STONE, Vector3.ZERO, 8)
		_bar(clay, Vector3(0, 0.3, 0), Vector3(0, 23.8, 0), 0.28, DARK_WOOD)
		return
	var tint: Color = [TEAL, CORAL, SUN][int(part.get_slice("_", 1))]
	match part.get_slice("_", 0):
		"open":
			_canopy(clay, Vector3(0, 23.4, 0), 11.2, 4.2, tint)
		"furled":
			clay.tube([Vector3(0, 11.0, 0), Vector3(0, 12.5, 0), Vector3(0, 16.5, 0), Vector3(0, 23.4, 0)], [1.0, 1.25, 0.8, 0.3], tint, 8)
		"towel":
			_box(clay, Vector3(4.3, 0.32, -1.4), Vector3(5.8, 0.2, 13.0), WHITE, Vector3(0, 0.12, 0))
			_box(clay, Vector3(4.3, 0.38, -1.4), Vector3(2.4, 0.2, 12.8), tint, Vector3(0, 0.12, 0))
			_bar(clay, Vector3(1.4, 1.1, 5.2), Vector3(5.8, 1.1, 5.2), 0.75, tint)
