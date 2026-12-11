class_name EnvDressing
extends Node3D
## Renders EnvScatter permanent and seasonal voxel props on the Mars surface.
## Decorative only (no collision). Rebuilds the Season group when day/season/drift changes.

var _scene_cache: Dictionary[StringName, PackedScene] = {}
var _missing_models: Dictionary[StringName, bool] = {}
var _permanent: Node3D
var _season: Node3D
var _storm: Node3D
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
	_refresh_visibility()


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


func _refresh_visibility() -> void:
	for group: Node3D in [_permanent, _season, _storm]:
		if not is_instance_valid(group):
			continue
		for child: Node in group.get_children():
			var node := child as Node3D
			if node == null:
				continue
			var cell: Vector2i = Terrain.cell_at(Vector2(node.position.x, node.position.z))
			node.visible = GameState.dug.get(cell, 0) <= 0 and not GameState.stone_pieces.has(cell)
