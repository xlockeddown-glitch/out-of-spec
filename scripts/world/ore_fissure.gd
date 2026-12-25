class_name OreFissure
extends Node3D
## Crystal-ore outcrop on the Terracotta Plateau. The rover mines it
## with the drill/till action (Space) while parked on top. Regrows on a later
## morning (GameState). The rock and the crystals are a MagicaVoxel model;
## voxel crystals are built in code if that model is missing.

const MODEL_PATH: String = "res://assets/voxels/crystal_ore_fissure.glb"
const MINE_RADIUS_M: float = 2.0
## crystal_ore_fissure is 2 m across at 0.2. 0.16 keeps the 1.6 m footprint.
const MODEL_SCALE: float = 0.16 # [PLACEHOLDER]
## Half of that 1.6 m.
const FOOTPRINT_HALF_M: float = 0.8
## [PLACEHOLDER] Crystal glow is an accent. The stone stays lit by the sun.
const CRYSTAL_EMIT: float = 0.28
const FALLBACK_SIZE := Vector3(1.6, 0.9, 1.25) # [PLACEHOLDER]
const FALLBACK_TINT := Color(0.19, 0.55, 0.53) # [PLACEHOLDER]

@export var fissure_id: StringName = &""

## The model that is asked for. Tests change it.
static var model_path: String = MODEL_PATH

var _visual: Node3D


func _ready() -> void:
	if fissure_id == &"":
		fissure_id = StringName(name)
	_visual = _build_visual()
	add_child(_visual)
	GameState.fissures_changed.connect(_refresh)
	GameState.terrain_changed.connect(_settle)
	_settle()
	_refresh()


func is_available() -> bool:
	return GameState.is_fissure_available(fissure_id)


## Horizontal distance check against the rover's position.
func is_in_reach(world_pos: Vector3) -> bool:
	var d := Vector2(world_pos.x - global_position.x, world_pos.z - global_position.z)
	return d.length() <= MINE_RADIUS_M


## Sits on the ground as it is, with any digging (a fissure's spot is on the
## hills now, and an old save may have dug cells there). The scene's y is 0.
func _settle() -> void:
	var at: Vector3 = global_position
	global_position = Vector3(at.x, ground_y(at, GameState.dug), at.z)


## The lowest ground under a fissure's 1.6 m footprint at `at` (its x and z),
## given the digging, so no corner hangs in the air over a slope or a dug cell.
static func ground_y(at: Vector3, dug: Dictionary[Vector2i, int]) -> float:
	return HillDressing.lowest_under(Vector2(at.x, at.z), Vector2.ONE * FOOTPRINT_HALF_M, dug)


func _refresh() -> void:
	_visual.visible = is_available()


func _build_visual() -> Node3D:
	# The file that is drawn is worked out first: only that one has to exist.
	var path: String = CuteLook.model_path(model_path)
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		var model: Node3D = null
		if scene != null:
			var loaded: Node = scene.instantiate()
			model = loaded as Node3D
			if model == null:
				loaded.free()
		if model != null:
			model.scale = Vector3.ONE * MODEL_SCALE
			_accent_crystals(model)
			return model
		push_warning("OreFissure: %s is not a scene; using voxel fallback." % path)
	var crystals := VoxelRock.prop("find", FALLBACK_SIZE, FALLBACK_TINT)
	_accent_crystals(crystals, true)
	var root := Node3D.new()
	crystals.position.y = FALLBACK_SIZE.y * 0.5
	root.add_child(crystals)
	return root


static func _accent_crystals(root: Node, every_mesh: bool = false) -> void:
	var prefix: String = String(ModelSlot.EMIT_PREFIX).to_lower()
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		if not every_mesh and not String(node.name).to_lower().begins_with(prefix):
			continue
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for i: int in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.get_active_material(i) as StandardMaterial3D
			if source == null:
				continue
			var glow := source.duplicate() as StandardMaterial3D
			glow.emission_enabled = true
			glow.emission = glow.albedo_color
			glow.emission_texture = glow.albedo_texture
			glow.emission_energy_multiplier = CRYSTAL_EMIT
			mesh_instance.set_surface_override_material(i, glow)
