class_name OreFissure
extends Node3D
## Crystal-ore outcrop on the Terracotta Plateau. The rover mines it
## with the drill/till action (Space) while parked on top. Regrows on a later
## morning (GameState). The rock and the crystals are a MagicaVoxel model;
## voxel crystals are built in code if that model is missing.

const MODEL_PATH: String = "res://assets/voxels/crystal_ore_fissure.glb"
const CLUSTER_MODELS: Array[String] = [
	MODEL_PATH,
	"res://assets/voxels/crystal_ore_fan.glb",
	"res://assets/voxels/crystal_ore_split.glb",
	"res://assets/voxels/crystal_ore_seam.glb",
	"res://assets/voxels/crystal_ore_arch.glb",
]
## Fixed per-spot shape, turn and size so every start, host and guest match,
## and no two neighbours share a cluster shape.
const SPOT_CLUSTERS: Dictionary[StringName, Dictionary] = {
	&"FissureA": {"shape": 0, "turn_deg": 18.0, "size": 1.04},
	&"FissureB": {"shape": 2, "turn_deg": 128.0, "size": 0.96},
	&"FissureC": {"shape": 1, "turn_deg": 236.0, "size": 1.10},
	&"FissureD": {"shape": 3, "turn_deg": 64.0, "size": 0.92},
	&"FissureE": {"shape": 4, "turn_deg": 308.0, "size": 1.06},
	&"FissureF": {"shape": 2, "turn_deg": 282.0, "size": 1.13},
	&"FissureG": {"shape": 0, "turn_deg": 196.0, "size": 0.91},
	&"FissureH": {"shape": 1, "turn_deg": 42.0, "size": 1.00},
}
const MINE_RADIUS_M: float = 2.0
## Where the spots are (the scene's FissureA..H), so ground dressing can keep clear
## before the scene is loaded.
const SPOTS: Array[Vector2] = [
	Vector2(46, 8), Vector2(52, 14), Vector2(46, 20), Vector2(56, 22),
	Vector2(50, 28), Vector2(44, 32), Vector2(58, 30), Vector2(52, 36),
]
## How far from its spot a cluster's art can reach along an axis: the footprint at the
## largest spot size (SPOT_CLUSTERS).
const REACH_M: float = 1.2
## The cluster models are drawn at 0.16 m per unit (an old fissure was 1.6 m).
const MODEL_SCALE: float = 0.16 # [PLACEHOLDER]
## Half the footprint. The widest cluster (the seam, the fan, the 1.13 split)
## reaches about 1.04 m from its centre, so 1.05 m: the 2.1 m square.
const FOOTPRINT_HALF_M: float = 1.05
## The most a cluster sinks beyond the tilted plane. Small, so stumps (about
## 0.19 m tall) are never buried: the model's skirt covers dug-away ground.
const MAX_EXTRA_DROP_M: float = 0.05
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
	GameState.farm_loaded.connect(_reset_view)
	_reset_view()


func _reset_view() -> void:
	_settle()
	_refresh()


func is_available() -> bool:
	return GameState.is_fissure_available(fissure_id)


func spot_shape() -> int:
	var key: StringName = _spot_key()
	if SPOT_CLUSTERS.has(key):
		return int(SPOT_CLUSTERS[key]["shape"])
	if key == &"":
		return 0
	return absi(String(key).hash()) % CLUSTER_MODELS.size()


func spot_turn_deg() -> float:
	var key: StringName = _spot_key()
	if SPOT_CLUSTERS.has(key):
		return float(SPOT_CLUSTERS[key]["turn_deg"])
	return 0.0 if key == &"" else float((absi(String(key).hash()) * 73) % 360)


func spot_size() -> float:
	var key: StringName = _spot_key()
	if SPOT_CLUSTERS.has(key):
		return float(SPOT_CLUSTERS[key]["size"])
	return 1.0


func cluster_model_path() -> String:
	if model_path != MODEL_PATH:
		return model_path
	return CLUSTER_MODELS[clampi(spot_shape(), 0, CLUSTER_MODELS.size() - 1)]


func _spot_key() -> StringName:
	return fissure_id if fissure_id != &"" else StringName(name)


## Whether a square of half-size `grow` around `at` touches a cluster's art.
static func covers(at: Vector2, grow: float = 0.0) -> bool:
	for spot: Vector2 in SPOTS:
		if absf(at.x - spot.x) < REACH_M + grow and absf(at.y - spot.y) < REACH_M + grow:
			return true
	return false


## Horizontal distance check against the rover's position.
func is_in_reach(world_pos: Vector3) -> bool:
	var d := Vector2(world_pos.x - global_position.x, world_pos.z - global_position.z)
	return d.length() <= MINE_RADIUS_M


## Sits on the ground as it is, with any digging (a fissure's spot is on the
## hills now, and an old save may have dug cells there). The scene's y is 0.
func _settle() -> void:
	var at: Vector3 = global_position
	var dug: Dictionary[Vector2i, int] = GameState.dug
	var base_y: float = ground_y(at, dug)
	global_position = Vector3(at.x, base_y, at.z)
	if _visual == null:
		return
	var center := Vector2(at.x, at.z)
	var center_y: float = Terrain.height(center, dug)
	var step: float = FOOTPRINT_HALF_M
	var tx := Vector3(2.0 * step, Terrain.height(center + Vector2(step, 0.0), dug) - Terrain.height(center - Vector2(step, 0.0), dug), 0.0)
	var tz := Vector3(0.0, Terrain.height(center + Vector2(0.0, step), dug) - Terrain.height(center - Vector2(0.0, step), dug), 2.0 * step)
	var up: Vector3 = tz.cross(tx).normalized()
	if up.y <= 0.0:
		up = Vector3.UP
	var extra_drop: float = 0.0
	for i: int in 8:
		var angle: float = float(i) * (TAU / 8.0)
		var offset := Vector2(cos(angle), sin(angle)) * 1.0
		var plane_y: float = center_y - (up.x * offset.x + up.z * offset.y) / up.y
		var drop: float = plane_y - Terrain.height(center + offset, dug)
		if drop > 0.03:
			extra_drop = maxf(extra_drop, minf(drop - 0.03, MAX_EXTRA_DROP_M))
	var use_spot: bool = model_path == MODEL_PATH and _spot_key() != &""
	var size_scale: float = spot_size() if use_spot else 1.0
	var yaw_rad: float = deg_to_rad(spot_turn_deg()) if use_spot else 0.0
	var x_axis: Vector3 = (tx - up * tx.dot(up)).normalized()
	var z_axis: Vector3 = x_axis.cross(up).normalized()
	var unit_scale: float = (MODEL_SCALE if _visual.scene_file_path != "" else 1.0) * size_scale
	_visual.position = Vector3(0.0, center_y - extra_drop - base_y, 0.0)
	_visual.basis = (Basis(x_axis, up, z_axis) * Basis(Vector3.UP, yaw_rad)).scaled(Vector3.ONE * unit_scale)


## The lowest ground under a fissure's footprint (FOOTPRINT_HALF_M each way) at `at` (its x and z),
## given the digging, so no corner hangs in the air over a slope or a dug cell.
static func ground_y(at: Vector3, dug: Dictionary[Vector2i, int]) -> float:
	return HillDressing.lowest_under(Vector2(at.x, at.z), Vector2.ONE * FOOTPRINT_HALF_M, dug)


func _refresh() -> void:
	if _visual == null:
		return
	var available: bool = is_available()
	var crystals := _visual.find_child("emit_crystals", true, false) as Node3D
	var stumps := _visual.find_child("stumps", true, false) as Node3D
	var rock := _visual.find_child("rock", true, false) as Node3D
	if crystals != null and stumps != null:
		_visual.visible = true
		if rock != null:
			rock.visible = true
		crystals.visible = available
		stumps.visible = not available
	else:
		_visual.visible = available


func _build_visual() -> Node3D:
	# The file that is drawn is worked out first: only that one has to exist.
	var asked: String = cluster_model_path()
	var path: String = CuteLook.model_path(asked)
	var use_spot: bool = model_path == MODEL_PATH and _spot_key() != &""
	var size_scale: float = spot_size() if use_spot else 1.0
	var yaw_rad: float = deg_to_rad(spot_turn_deg()) if use_spot else 0.0
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		var model: Node3D = null
		if scene != null:
			var loaded: Node = scene.instantiate()
			model = loaded as Node3D
			if model == null:
				loaded.free()
		if model != null:
			model.scale = Vector3.ONE * (MODEL_SCALE * size_scale)
			model.rotation.y = yaw_rad
			var stumps := model.find_child("stumps", true, false) as Node3D
			if stumps != null:
				stumps.visible = false
			_accent_crystals(model)
			return model
		push_warning("OreFissure: %s is not a scene; using voxel fallback." % path)
	var crystals := VoxelRock.prop("find", FALLBACK_SIZE, FALLBACK_TINT)
	_accent_crystals(crystals, true)
	var root := Node3D.new()
	crystals.position.y = FALLBACK_SIZE.y * 0.5
	root.scale = Vector3.ONE * size_scale
	root.rotation.y = yaw_rad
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
