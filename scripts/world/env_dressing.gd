class_name EnvDressing
extends Node3D
## Renders EnvScatter permanent and seasonal voxel props on the Mars surface.
## Decorative only (no collision). Rebuilds the Season group when day/season/drift changes.

var _scene_cache: Dictionary[StringName, PackedScene] = {}
var _missing_models: Dictionary[StringName, bool] = {}
var _permanent: Node3D
var _season: Node3D
var _storm: Node3D
var _decals: Node3D
var _decal_spots: Dictionary[StringName, Array] = {}
var _decal_multis: Dictionary[StringName, MultiMesh] = {}
## Flat ground decals [PLACEHOLDER]: colour, roughness, alpha.
const DECAL_LOOK: Dictionary[StringName, Array] = {
	&"puddle": [Color(0.10, 0.14, 0.20, 0.8), 0.05],
	&"snow": [Color(0.93, 0.95, 1.0, 1.0), 1.0],
	&"sand": [Color(0.80, 0.60, 0.36, 1.0), 1.0],
}
const DECAL_THICK_M: float = 0.04
var _built_seed: int = -1
var _season_key: String = ""
var _seen_day: int = -1
var _seen_seed: int = -1
var _storm_key: String = ""


func _ready() -> void:
	build(GameState.world_seed, GameClock.get_day_index())
	GameState.world_seed_changed.connect(_rebuild_on_seed, CONNECT_DEFERRED)
	GameState.terrain_changed.connect(_refresh_visibility)
	GameState.stone_changed.connect(_refresh_visibility)


func _process(_delta: float) -> void:
	# Two ints per frame; the key string is only built when the day or seed moved.
	var day: int = GameClock.get_day_index()
	if day == _seen_day and GameState.world_seed == _seen_seed:
		return
	_seen_day = day
	_seen_seed = GameState.world_seed
	if _season_key_for(_seen_seed, day) != _season_key:
		_refresh_season(_seen_seed, day)
	# Storm presence flips with the day on its own, whatever the season key says.
	if _storm_key_for(_seen_seed, day) != _storm_key:
		_refresh_storm(_seen_seed, day)


func _rebuild_on_seed() -> void:
	if _built_seed != GameState.world_seed:
		build(GameState.world_seed, GameClock.get_day_index())


## Builds both the Permanent and Season child groups for `world_seed` and 1-based `day`.
func build(world_seed: int, day: int = 1) -> void:
	if is_instance_valid(_permanent):
		_permanent.free()
	if is_instance_valid(_season):
		_season.free()
	if is_instance_valid(_storm):
		_storm.free()
		_storm = null
	_built_seed = world_seed
	_permanent = Node3D.new()
	_permanent.name = "Permanent"
	add_child(_permanent)
	_populate(_permanent, EnvScatter.permanent_props(world_seed))
	_refresh_season(world_seed, day)
	_refresh_storm(world_seed, day)


## Beacon spots depend on the seed alone, so the key is the seed on storm days and "" otherwise.
func _storm_key_for(world_seed: int, day: int) -> String:
	return str(world_seed) if Weather.storm_on(world_seed, day) else ""


## Rebuilds the Storm group: beacons stand only on storm days.
func _refresh_storm(world_seed: int, day: int) -> void:
	if is_instance_valid(_storm):
		_storm.free()
	_storm = null
	_storm_key = _storm_key_for(world_seed, day)
	if Weather.storm_on(world_seed, day):
		_storm = Node3D.new()
		_storm.name = "Storm"
		add_child(_storm)
		_populate(_storm, EnvScatter.storm_props(world_seed, day))
	_refresh_visibility()


## Season key plus storm presence: seasonal props skip beacon cells on storm days.
static func _season_key_for(world_seed: int, day: int) -> String:
	return "%s|%s" % [EnvScatter.state_key(world_seed, day), "1" if Weather.storm_on(world_seed, day) else "0"]


func _refresh_season(world_seed: int, day: int) -> void:
	if is_instance_valid(_season):
		_season.free()
	_season = Node3D.new()
	_season.name = "Season"
	add_child(_season)
	_season_key = _season_key_for(world_seed, day)
	_populate(_season, EnvScatter.seasonal_props(world_seed, day))
	_build_decals(EnvScatter.season_decals(world_seed, day))
	_refresh_visibility()


## One MultiMesh per decal kind: flat discs lying on the ground.
func _build_decals(list: Array[Dictionary]) -> void:
	if is_instance_valid(_decals):
		_decals.free()
	_decals = Node3D.new()
	_decals.name = "Decals"
	add_child(_decals)
	_decal_spots.clear()
	_decal_multis.clear()
	for decal: Dictionary in list:
		_decal_spots.get_or_add(decal["kind"], []).append(decal)
	for kind: StringName in _decal_spots:
		var look: Array = DECAL_LOOK[kind]
		var disc := CylinderMesh.new()
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		disc.height = DECAL_THICK_M
		disc.radial_segments = 14
		disc.rings = 1
		var material := StandardMaterial3D.new()
		material.albedo_color = look[0]
		material.roughness = look[1]
		if (look[0] as Color).a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.metallic = 0.3
		disc.material = material
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = disc
		multi.instance_count = _decal_spots[kind].size()
		var drawing := MultiMeshInstance3D.new()
		drawing.multimesh = multi
		drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_decals.add_child(drawing)
		_decal_multis[kind] = multi


func _populate(parent: Node3D, props: Array[Dictionary]) -> void:
	for prop: Dictionary in props:
		var scene: PackedScene = _load_scene(prop["model"])
		if scene == null:
			continue
		var instance: Node = scene.instantiate()
		var node := instance as Node3D
		if node == null:
			instance.free()
			continue
		var at: Vector2 = prop["at"]
		node.position = Vector3(at.x, Terrain.height(at, {}, true), at.y)
		node.rotation.y = float(prop["yaw"])
		# The glb is one unit per voxel; draw it at its metres-per-voxel (EnvScatter.voxel_m).
		var s: float = draw_scale(prop)
		node.scale = Vector3(s, s, s)
		parent.add_child(node)


## Uniform node scale for `prop`: its own factor times metres per voxel of its model.
static func draw_scale(prop: Dictionary) -> float:
	return float(prop["scale"]) * EnvScatter.voxel_m(prop["model"])


func _load_scene(model: StringName) -> PackedScene:
	if _scene_cache.has(model):
		return _scene_cache[model]
	if _missing_models.has(model):
		return null
	var path: String = EnvScatter.model_path(model)
	if not ResourceLoader.exists(path):
		_missing_models[model] = true
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		_missing_models[model] = true
		return null
	_scene_cache[model] = scene
	return scene


## True when a dug or stone cell lies under any 1 m point of the decal's footprint.
func _footprint_disturbed(at: Vector2, reach: float) -> bool:
	var steps: int = int(ceilf(reach / EnvScatter.FOOTPRINT_GRID_M))
	for dz: int in range(-steps, steps + 1):
		for dx: int in range(-steps, steps + 1):
			var off := Vector2(dx, dz) * EnvScatter.FOOTPRINT_GRID_M
			if off.length() > reach:
				off = off.normalized() * reach # pull outer lattice points onto the rim
			var cell: Vector2i = Terrain.cell_at(at + off)
			if GameState.dug.get(cell, 0) > 0 or GameState.stone_pieces.has(cell):
				return true
	return false


func _refresh_decals() -> void:
	for kind: StringName in _decal_spots:
		var multi: MultiMesh = _decal_multis[kind]
		var shown: int = 0
		for decal: Dictionary in _decal_spots[kind]:
			var at: Vector2 = decal["at"]
			if _footprint_disturbed(at, float(decal["rx"])):
				continue
			var basis := Basis(Vector3.UP, float(decal["yaw"])) * Basis.from_scale(Vector3(decal["rx"], 1.0, decal["rz"]))
			multi.set_instance_transform(shown, Transform3D(basis, Vector3(at.x, Terrain.height(at, {}, true) + DECAL_THICK_M * 0.25, at.y)))
			shown += 1
		multi.visible_instance_count = shown


func _refresh_visibility() -> void:
	_refresh_decals()
	for group: Node3D in [_permanent, _season, _storm]:
		if not is_instance_valid(group):
			continue
		for child: Node in group.get_children():
			var node := child as Node3D
			if node == null:
				continue
			var cell: Vector2i = Terrain.cell_at(Vector2(node.position.x, node.position.z))
			node.visible = GameState.dug.get(cell, 0) <= 0 and not GameState.stone_pieces.has(cell)
