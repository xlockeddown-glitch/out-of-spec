class_name DomePropArt
extends RefCounted
## Modelled furniture for the dome: assets/voxels_cute/prop_<id>.glb, made by
## tools/voxgen/prop497_dome.py. The shared models below come from cute_dome_bench.py.
##
## The old build stays in the tree under its own name, size and `visible`; it only stops being
## drawn. The art hangs on it, or beside it, as one still mesh, so whatever hides, moves or asks
## about the old piece goes on working.

const ART: StringName = &"Art"
const CABLE: StringName = &"Cable"
## The three hanging lamps, in the room's meters: where the old shades were, and their cable tops.
const LAMPS: Array[Vector3] = [Vector3(-2.9, 3.6, 0.1), Vector3(0.1, 3.6, -0.9), Vector3(3.1, 3.6, 0.1)]
const CABLE_TOPS: Array[float] = [5.06, 5.56, 5.0]
## The Sentinel's tank besides its stand and floor, node -> part of the model. The close view takes
## away what stands around her, so her hide and the painted back are not one mesh with the glass.
const CRIB_PARTS: Dictionary[StringName, String] = {&"Bed": "bed", &"Back": "back", &"Glass": "glass"}
const LAMP_TOP_M: float = 0.6
## The humidity generator is a robot, a cousin of the farm's: its panels, and its standby lamp.
const HUMID: String = "humid"
const HUMID_PAINT := Color("#a9d8d2")
const HUMID_LAMP := Color("#ffb347")
## Against the back wall, 0.3 m behind this point.
const AIRLOCK_AT := Vector3(0.0, 0.0, -3.7)

## These share a file with ModelSlot. The slot takes grid units, the art takes the bare mesh.
const SHARED: Dictionary[String, String] = {
	"calibration_bench": "lab_calibration_bench", "chamber_cart": "env_chamber_cart",
	"silk_winder": "silk_winding_spool", "mister_kit": "terrarium_mister_kit", "sentinel_crib": "sentinel_crib",
}

## Where the models are read from; a test points it elsewhere to see the boxes stay.
static var folder: String = "res://assets/voxels_cute/"
## Path -> part name -> mesh. As long as the list of props at most.
static var _read_parts: Dictionary[String, Dictionary] = {}
## Finish name -> the one material every prop uses for it.
static var _finishes: Dictionary[String, StandardMaterial3D] = {}


static func file(id: String) -> String:
	return SHARED.get(id, "prop_" + id) + ".glb"


## Hangs prop `id` on `parent` in place of `old`, `turn` radians about, its floor at `at`.
## False, with nothing changed, without a model to draw.
static func hang(parent: Node3D, id: String, old: Array[Node3D], turn: float = 0.0, at: Vector3 = Vector3.ZERO) -> bool:
	var body: Mesh = mesh(id)
	if body == null:
		return false
	for node: Node3D in old:
		_stop_drawing(node)
	_add(parent, ART, body, turn, at)
	return true


## The mesh of one part of a prop, or null when the boxes should stay.
static func mesh(id: String, part: String = "body") -> Mesh:
	var path: String = folder + file(id)
	if not _read_parts.has(path):
		var scene: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
		if scene == null:
			return null
		_read_parts[path] = _parts_of(scene, SHARED.has(id))
	# Care looks up the crib base as prop, even while the lens hides the glass.
	if id == "sentinel_crib" and part == "body":
		part = "prop"
	return _read_parts[path].get(part) as Mesh


## The dome's fixed furniture: its benches and cart, the stands under the tanks, the airlock
## and the lamps. `dome` is the dome's scene, its models loaded.
static func dress(dome: Node3D) -> void:
	_dress_slot(dome.get_node_or_null(^"LeftBenchModel") as ModelSlot, "terrarium_bench", 0.0)
	_dress_slot(dome.get_node_or_null(^"RightBenchModel") as ModelSlot, "calibration_bench", 0.0)
	_dress_slot(dome.get_node_or_null(^"EnvChamberCartModel") as ModelSlot, "chamber_cart", 0.0)
	_dress_crib(dome.get_node_or_null(^"SentinelTank/TankModel") as ModelSlot)
	_dress_slot(dome.get_node_or_null(^"SilkSpoolModel") as ModelSlot, "silk_winder", 0.0)
	_dress_slot(dome.get_node_or_null(^"MisterKitModel") as ModelSlot, "mister_kit", 0.0)
	_dress_robot(dome.get_node_or_null(^"HumidityGeneratorModel") as ModelSlot)
	for stand_name: String in ["SentinelStand", "SpinnerStand", "TerracottaStand", "SilkSpinnerStand", "CrystalWeaverStand"]:
		var stand := dome.get_node_or_null(stand_name) as CSGBox3D
		if stand != null:
			hang(stand, "tank_stand", [stand], 0.0, Vector3.DOWN * stand.size.y / 2.0)
	var room := dome.get_node_or_null(^"Room/RoomModel") as Node3D
	if room == null:
		return
	_dress_airlock(room)
	_dress_lamps(room)


static func _dress_slot(slot: ModelSlot, id: String, turn: float) -> void:
	if slot != null and slot.has_model():
		hang(slot, id, _drawn_in(slot), turn)


static func _dress_crib(slot: ModelSlot) -> void:
	if slot == null or not slot.has_model():
		return
	for part: String in CRIB_PARTS.values():
		if mesh("sentinel_crib", part) == null:
			return
	if not hang(slot, "sentinel_crib", _drawn_in(slot), PI):
		return
	for called: StringName in CRIB_PARTS:
		_add(slot.get_node(NodePath(ART)) as Node3D, called, mesh("sentinel_crib", CRIB_PARTS[called]), 0.0, Vector3.ZERO)


static func _dress_robot(slot: ModelSlot) -> void:
	if slot == null:
		return
	# A broken shared file can also leave the generator without its underlying cabinet.
	if not slot.has_model() and ResourceLoader.exists(slot.model_path):
		var cabinet := load(slot.model_path) as PackedScene
		if cabinet != null:
			slot._model = cabinet.instantiate() as Node3D
			slot._model.scale = Vector3.ONE * slot.model_scale
			ModelSlot.apply_emission(slot._model)
			slot.add_child(slot._model)
	if not slot.has_model() or not RobotArt.complete(HUMID):
		return
	for node: Node3D in _drawn_in(slot):
		_stop_drawing(node)
	# A stand's robots face +Z; this one's place in the room is turned about.
	var holder: Node3D = _holder(slot, ART, Vector3.ZERO)
	holder.rotation.y = PI
	RobotArt.build(holder, HUMID, HUMID_PAINT, HUMID_LAMP, false)


static func _drawn_in(slot: ModelSlot) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for piece: Node in slot.find_children("*", "MeshInstance3D", true, false):
		found.append(piece as Node3D)
	return found


static func _dress_airlock(room: Node3D) -> void:
	var door := room.find_child("airlock", true, false) as Node3D
	var ring := room.find_child("emit_airlock_ring", true, false) as Node3D
	if door != null and ring != null and mesh("airlock") != null:
		hang(_holder(room, &"AirlockArt", AIRLOCK_AT), "airlock", [door, ring])


static func _dress_lamps(room: Node3D) -> void:
	var caps := room.find_child("lamps", true, false) as Node3D
	var lit := room.find_child("emit_lamps", true, false) as Node3D
	var cable: Mesh = mesh("dome_lamp", "cable")
	if caps == null or lit == null or cable == null or mesh("dome_lamp") == null:
		return
	for i: int in LAMPS.size():
		var lamp: Node3D = _holder(room, StringName("LampArt%d" % (i + 1)), LAMPS[i])
		hang(lamp, "dome_lamp", [caps, lit])
		var line: MeshInstance3D = _add(lamp, CABLE, cable, 0.0, Vector3.UP * (LAMP_TOP_M - 0.01))
		line.scale.y = CABLE_TOPS[i] - LAMPS[i].y - LAMP_TOP_M + 0.01


## A place for art that belongs to no single old node. Only made when there is art to hang.
static func _holder(parent: Node3D, called: StringName, at: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.name = called
	holder.position = at
	parent.add_child(holder)
	return holder


static func _add(parent: Node3D, called: StringName, shape: Mesh, turn: float, at: Vector3) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = called
	piece.mesh = shape
	piece.rotation.y = turn
	piece.position = at
	parent.add_child(piece)
	return piece


## Off every layer and without a shadow, but still there for whoever asks for it by name.
static func _stop_drawing(node: Node3D) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).layers = 0
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _parts_of(scene: PackedScene, shared: bool = false) -> Dictionary:
	var found: Dictionary = {}
	var model: Node = scene.instantiate()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		# Keep the dome's finishes off the original mesh used in other rooms.
		if shared:
			piece.mesh = piece.mesh.duplicate() as Mesh
		for surface: int in piece.mesh.get_surface_count():
			var read := piece.mesh.surface_get_material(surface) as StandardMaterial3D
			if read != null:
				piece.mesh.surface_set_material(surface, _finish(read))
		found[String(piece.name)] = piece.mesh
	model.free()
	return found


## One material per finish, colored by the meshes' own vertices.
static func _finish(read: StandardMaterial3D) -> StandardMaterial3D:
	var called: String = read.resource_name
	if not _finishes.has(called):
		read.vertex_color_use_as_albedo = true
		read.vertex_color_is_srgb = true
		match called:
			"glow":
				# Lit glass keeps its own color; a shared glow would wash it to white.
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
