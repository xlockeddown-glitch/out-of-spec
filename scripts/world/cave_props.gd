class_name CaveProps
extends RefCounted
## Modelled props for the caves, mines and moon holds, in the cute look: assets/voxels_cute/
## cave_<id>.glb, made by tools/voxgen/cute502_cave_props.py. The classic look keeps its boxes, and
## so does a prop whose model can't be read or lacks a part.
##
## `build` gives the prop, `set_state` shows how it stands: pulled, turned, pressed, read. The state
## always comes from what the farm saved, so a guest sees the same prop as the host. It is told by
## the prop's shape; color only helps.

const ART: StringName = &"Art"
const KIND: StringName = &"cave_prop"
const WANTED: StringName = &"cave_prop_wanted"
const SHOWN: StringName = &"cave_prop_shown"
const TURN_S: float = 0.2
const CRATE_KINDS: Array[String] = ["a", "b", "c"]
const HALF: float = 0.5
## How far a lever's handle leans: up, then pulled down.
const LEVER_UP: float = deg_to_rad(13.5)
const LEVER_DOWN: float = deg_to_rad(166.5)
const PLAIN_LEVER_LEAN: float = deg_to_rad(35.0)
## The classic look's other puzzle boxes, used: this much lower and darker.
const PLAIN_PRESSED: Array[String] = ["plate", "switch", "keypad", "jack"]
const PLAIN_SINK_M: float = 0.04
const PLAIN_DARKEN: float = 0.55
const AT_REST: StringName = &"cave_prop_at_rest"
const VALVE_LEAN: float = PI / 4.0
const WINCH_TURN: float = deg_to_rad(70.0)
const COVER_OPEN: float = -1.9
const JACK_REACH_M: float = 0.3
## A state that comes round again after this much, so the prop turns the short way.
const ROUND: Dictionary = {"valve": 1.0, "mirror": 4.0}

const _AT_ZERO := Vector3.ZERO
const _KEY_AT := Vector3(0.0, 1.03015, -0.0047)
const _CACHE_LID_AT := Vector3(-0.7, 1.0, -0.5)
const _CACHE_LOCK_SHUT := Vector3(-0.7, 0.72, 0.56)
const _CACHE_LOCK_OPEN := Vector3(-0.9, 0.09, 0.85)
## Prop -> its parts besides `body`, each with the joint it hangs on, in meters.
const JOINTS: Dictionary = {
	"lever": {"handle": Vector3(0.0, 0.60, -0.04)},
	"valve": {"wheel": Vector3(0.0, 0.60, 0.035)},
	"plate": {"top": Vector3(0.0, 0.05, 0.0), "clips": _AT_ZERO},
	"switch": {"plunger": Vector3(0.0, 0.80, 0.0)},
	"breaker": {"arm": Vector3(0.0, 0.84, 0.075), "sign": Vector3(0.0, 1.215, 0.10)},
	"keypad": {"ask": _KEY_AT, "ok": _KEY_AT},
	"jack": {"ram": Vector3(0.0, 0.56, 0.0), "bar": Vector3(0.0, 0.34, 0.07)},
	"log": {"cover": Vector3(0.0, 0.80, -0.185)},
	"mirror": {"head": Vector3(0.0, 0.62, 0.0)},
	"receiver": {"dark": _AT_ZERO, "lit": _AT_ZERO},
	"drop_ladder": {"fold": _AT_ZERO},
	"winch": {"crank": Vector3(0.26, 0.55, 0.0)},
	"door": {"frost": _AT_ZERO},
	"sled_pad": {"rail": _AT_ZERO},
	"dead_lamp": {"rod": _AT_ZERO, "hook": _AT_ZERO},
	"seal_valve": {"wheel": Vector3(0.0, 0.88, 0.0), "spout": Vector3(0.0, 0.48, 0.0)},
	"moon_crate": {"lock": Vector3(0.0, 0.44, 0.45)},
	"moon_stock": {"lock": Vector3(0.0, 0.44, 0.45)},
	"moon_cache": {"lid": _CACHE_LID_AT, "lock": _CACHE_LOCK_SHUT, "inside": Vector3(-0.7, 1.0, 0.0)},
}

## Where the models are read from; a test points it elsewhere to see the boxes stay.
static var folder: String = "res://assets/voxels_cute/"
## Path -> part name -> mesh, shared by every prop of a kind.
static var _read: Dictionary[String, Dictionary] = {}
## Finish name -> the one material every prop uses for it.
static var _finishes: Dictionary[String, StandardMaterial3D] = {}


## Prop `id` with its floor at `at`: the model, or today's box of `size` and `color`, its middle
## `middle_m` over the floor (half its height, unless it is given).
static func build(id: String, at: Vector3, size: Vector3, color: Color, middle_m: float = -1.0) -> Node3D:
	var prop: Node3D = model(id)
	if prop == null:
		prop = Node3D.new()
		prop.set_meta(KIND, id)
		prop.add_child(TunnelLook.part(TunnelLook.box(size), Vector3.UP * (middle_m if middle_m >= 0.0 else size.y / 2.0), TunnelLook.flat_mat(color)))
	prop.position = at
	return prop


## The modelled prop at rest, its parts named and on their joints; null when the boxes should stay.
static func model(id: String) -> Node3D:
	var meshes: Dictionary = _parts(id)
	if meshes.is_empty():
		return null
	var prop := Node3D.new()
	prop.name = ART
	prop.set_meta(KIND, id)
	_hang(prop, "body", meshes["body"], _AT_ZERO)
	var joints: Dictionary = JOINTS.get(id, {})
	for part: String in joints:
		_hang(prop, part, meshes[part], joints[part])
	_pose(prop, 0.0)
	return prop


## Draws prop `id` over `old`, an old piece others hold on to: the piece stays, but is no longer
## drawn. False, with nothing changed, when the boxes should stay.
static func cover(old: GeometryInstance3D, id: String, at: Vector3) -> bool:
	var prop: Node3D = model(id)
	if prop == null:
		return false
	undraw(old)
	prop.position = at
	old.add_child(prop)
	return true


## Off every layer and without a shadow, but still there for whoever asks for it.
static func undraw(node: Node) -> void:
	var old := node as GeometryInstance3D
	if old == null:
		return
	# Hidden while its layers change: the engine cannot let go of a lamp it paired on other layers.
	var shown: bool = old.visible
	old.visible = false
	old.layers = 0
	old.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	old.visible = shown


static func is_model(prop: Node3D) -> bool:
	return prop != null and prop.has_node(^"Body")


## One of a prop's three looks, by where it stands, so a place looks the same on every screen.
static func variant(id: String, cell: Vector2i) -> String:
	return "%s_%s" % [id, CRATE_KINDS[posmod(cell.x * 7 + cell.y * 13, CRATE_KINDS.size())]]


## Shows `prop` (or the art over an old piece) in `state`: 0 at rest and 1 used for most, the part of
## a whole turn for a valve, the part of its heaves for a jack, the way it faces for a mirror and the
## turns cranked for a winch. The first state is simply there; a later one moves, or snaps under
## reduced effects.
static func set_state(prop: Node3D, state: float) -> void:
	if prop != null and not prop.has_meta(KIND):
		prop = _inside(prop)
	if prop == null or prop.get_meta(WANTED, -1.0) == state:
		return
	var first: bool = not prop.has_meta(WANTED)
	prop.set_meta(WANTED, state)
	if first or not prop.is_inside_tree() or GameSettings.reduced_effects():
		_pose(prop, state)
		return
	var from: float = prop.get_meta(SHOWN, 0.0)
	var way: float = state - from
	var round_after: float = ROUND.get(prop.get_meta(KIND), 0.0)
	if round_after > 0.0:
		way = wrapf(way, -round_after / 2.0, round_after / 2.0)
	var turn: Tween = prop.create_tween()
	turn.tween_method(func(done: float) -> void:
		if prop.get_meta(WANTED) == state:  # A newer state has its own turn.
			_pose(prop, from + way * done), 0.0, 1.0, TURN_S).set_trans(Tween.TRANS_SINE)


## The prop hung in `holder`, model or box; null when it holds none.
static func _inside(holder: Node3D) -> Node3D:
	for child: Node in holder.get_children():
		if child.has_meta(KIND):
			return child as Node3D
	return null


static func _pose(prop: Node3D, state: float) -> void:
	prop.set_meta(SHOWN, state)
	var id: String = prop.get_meta(KIND)
	if not is_model(prop):
		if id == "lever":
			prop.rotation.x = PLAIN_LEVER_LEAN * state
		elif id in PLAIN_PRESSED:
			_press_box(prop.get_child(0) as MeshInstance3D, state)
		return
	var used: bool = state > HALF
	match id:
		"lever":
			_part(prop, "Handle").rotation.x = lerpf(LEVER_UP, LEVER_DOWN, state)
		"valve":
			_part(prop, "Wheel").basis = Basis(Vector3.RIGHT, VALVE_LEAN) * Basis(Vector3.UP, -TAU * state)
		"plate":
			_part(prop, "Top").position.y = lerpf(0.05, 0.018, state)
			_part(prop, "Clips").visible = used
		"switch":
			_part(prop, "Plunger").position.y = lerpf(0.80, 0.65, state)
		"breaker":
			_part(prop, "Arm").rotation.x = lerpf(PI, 0.0, state)
			_part(prop, "Sign").visible = used
		"keypad":
			for face: String in ["Ask", "Ok"]:
				_part(prop, face).rotation.x = -0.32
				_part(prop, face).visible = used == (face == "Ok")
		"jack":
			_part(prop, "Ram").position.y = 0.56 + JACK_REACH_M * state
			_part(prop, "Bar").rotation.x = 0.2
		"log":
			_part(prop, "Cover").rotation.x = lerpf(COVER_OPEN, 0.0, state)
		"mirror":
			_part(prop, "Head").rotation.y = PI - state * PI / 2.0  # WalkAreaState.DIRS, a quarter each.
		"receiver":
			_part(prop, "Dark").visible = not used
			_part(prop, "Lit").visible = used
		"drop_ladder":
			_part(prop, "Fold").visible = not used
		"winch":
			_part(prop, "Crank").rotation.x = WINCH_TURN * state
		"door":
			_part(prop, "Frost").visible = used
		"moon_crate", "moon_stock":
			_part(prop, "Lock").visible = not used
		"seal_valve":
			_part(prop, "Wheel").rotation.x = 0.31
		"moon_cache":
			_part(prop, "Lid").rotation.x = -1.75 * state
			_part(prop, "Lock").position = _CACHE_LOCK_OPEN if used else _CACHE_LOCK_SHUT
			_part(prop, "Lock").rotation.x = PI / 2.0 if used else 0.0
			_part(prop, "Inside").visible = used


## The box's material is shared by color, so it gets one of its own before it is darkened.
static func _press_box(slab: MeshInstance3D, state: float) -> void:
	if not slab.has_meta(AT_REST):
		var color: Color = (slab.material_override as StandardMaterial3D).albedo_color
		slab.material_override = TunnelLook.flat_mat_unique(color)
		slab.set_meta(AT_REST, [slab.position.y, color])
	var rest: Array = slab.get_meta(AT_REST)
	slab.position.y = rest[0] - PLAIN_SINK_M * state
	(slab.material_override as StandardMaterial3D).albedo_color = (rest[1] as Color).darkened(PLAIN_DARKEN * state)


static func _part(prop: Node3D, called: String) -> Node3D:
	return prop.get_node(called) as Node3D


static func _hang(prop: Node3D, part: String, shape: Mesh, at: Vector3) -> void:
	var piece := MeshInstance3D.new()
	piece.name = part.to_pascal_case()
	piece.mesh = shape
	piece.position = at
	prop.add_child(piece)


## Every mesh of prop `id`, or nothing at all when one is missing: half a prop is worse than a box.
static func _parts(id: String) -> Dictionary:
	if not CuteLook.enabled():
		return {}
	var path: String = folder + "cave_%s.glb" % id
	if not _read.has(path):
		var scene: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
		_read[path] = _open(scene) if scene != null else {}
	var found: Dictionary = _read[path]
	return found if found.has("body") and found.has_all((JOINTS.get(id, {}) as Dictionary).keys()) else {}


static func _open(scene: PackedScene) -> Dictionary:
	var found: Dictionary = {}
	var read_model: Node = scene.instantiate()
	for piece: MeshInstance3D in read_model.find_children("*", "MeshInstance3D", true, false):
		if piece.mesh == null:
			continue
		for surface: int in piece.mesh.get_surface_count():
			var read := piece.mesh.surface_get_material(surface) as StandardMaterial3D
			if read != null:
				piece.mesh.surface_set_material(surface, _finish(read))
		found[String(piece.name)] = piece.mesh
	read_model.free()
	return found


## One material per finish, colored by the meshes' own vertices.
static func _finish(read: StandardMaterial3D) -> StandardMaterial3D:
	var called: String = read.resource_name
	if not _finishes.has(called):
		read.vertex_color_use_as_albedo = true
		read.vertex_color_is_srgb = true
		match called:
			"glow":
				# The small bright mark on a thing to use: seen in the dark, but lights nothing.
				read.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			"metal":
				read.metallic = 0.35
				OperatorArt.edged(read)
			"glass", "water":
				read.metallic_specular = 0.6
			_:
				OperatorArt.edged(read)
		_finishes[called] = read
	return _finishes[called]
