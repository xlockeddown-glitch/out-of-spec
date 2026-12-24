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
	if not (CuteLook.enabled() and prop._modelled()):
		prop._plain()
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


## The plain look, and what stands in for a model that cannot be read.
func _plain() -> void:
	var joints: Dictionary = PARTS.get(id, {})
	for part: String in _wanted(id):
		var at: Vector3 = joints.get(part, Vector3.ZERO)
		_piece(part, PuckerPropsPlain.piece(id, part, at), at)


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
