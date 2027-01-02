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
## One entry per variant mesh: {multi, spots}.
var _decal_groups: Array[Dictionary] = []
## Base colour and roughness [PLACEHOLDER]. Mottling is per vertex.
const DECAL_LOOK: Dictionary[StringName, Array] = {
	&"puddle": [Color(0.08, 0.12, 0.16, 0.78), 0.08],
	&"snow": [Color(0.90, 0.93, 0.96, 1.0), 1.0],
	&"sand": [Color(0.72, 0.52, 0.32, 1.0), 1.0],
}
const CAMP_GAP_M: float = 1.0  ## Nothing is drawn this close to the Umbra camp, about half a prop.
const DECAL_THICK_M: float = 0.04
const DECAL_VARIANTS: int = 4 # [PLACEHOLDER] Seeded outlines per kind.
const DECAL_SEGMENTS: int = 18 # [PLACEHOLDER]
const PUDDLE_METALLIC: float = 0.42 # [PLACEHOLDER]
const SNOW_LUMP_M: float = 0.16 # [PLACEHOLDER]
const PUDDLE_RIM := Color(0.43, 0.54, 0.59, 0.36) # [PLACEHOLDER]
const SNOW_SPECK := Color(0.70, 0.74, 0.80, 1.0) # [PLACEHOLDER]
const SAND_SPECK := Color(0.50, 0.36, 0.22, 1.0) # [PLACEHOLDER]
## [PLACEHOLDER] Edge jitter, relief and colour variation.
const DECAL_MIN_RADIUS: float = 0.55
const DECAL_CENTRE_LIFT: float = 0.25
const PUDDLE_RIM_LIFT: float = 0.85
const PUDDLE_RIM_BLEND: float = 0.25
const SNOW_CENTRE_LIFT: float = 0.35
const SNOW_CENTRE_MOTTLE: float = 0.15
const SNOW_EDGE_MOTTLE: float = 0.55
const SAND_EDGE_LIFT: float = 0.50
const SAND_MOTTLE: float = 0.45
## Share the actual placements, including the path veto, with the farm's Look prompt.
signal weather_changed
var permanent: Array[Dictionary] = []
var seasonal: Array[Dictionary] = []
var beacons: Array[Dictionary] = []
var half_sizes: Dictionary[StringName, Vector2] = {}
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
	refresh_day()


func refresh_day() -> void:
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
	weather_changed.emit()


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
	_seen_day = day
	_seen_seed = world_seed
	_built_seed = world_seed
	_permanent = Node3D.new()
	_permanent.name = "Permanent"
	add_child(_permanent)
	_populate(_permanent, EnvScatter.permanent_props(world_seed), permanent)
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
	beacons.clear()
	_storm_key = _storm_key_for(world_seed, day)
	if Weather.storm_on(world_seed, day):
		_storm = Node3D.new()
		_storm.name = "Storm"
		add_child(_storm)
		_populate(_storm, EnvScatter.storm_props(world_seed, day), beacons)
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
	_populate(_season, EnvScatter.seasonal_props(world_seed, day), seasonal)
	_build_decals(EnvScatter.season_decals(world_seed, day))
	_refresh_visibility()


## One MultiMesh per kind and outline. The shape is an irregular patch, not a disc.
func _build_decals(list: Array[Dictionary]) -> void:
	if is_instance_valid(_decals):
		_decals.free()
	_decals = Node3D.new()
	_decals.name = "Decals"
	add_child(_decals)
	_decal_groups.clear()
	var buckets: Dictionary[String, Array] = {}
	var order: PackedStringArray = []
	for decal: Dictionary in list:
		if DrawnPaths.on_dealt_path(decal["at"], maxf(decal.rx, decal.rz)):
			continue
		var kind := StringName(decal["kind"])
		var variant: int = _decal_variant(decal["at"])
		var key := "%s:%d" % [kind, variant]
		if not buckets.has(key):
			order.append(key)
			buckets[key] = []
		(buckets[key] as Array).append(decal)
	for key: String in order:
		var kind := StringName(key.get_slice(":", 0))
		var variant: int = key.get_slice(":", 1).to_int()
		var spots: Array = buckets[key]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = _decal_mesh(kind, variant)
		multi.instance_count = spots.size()
		var drawing := MultiMeshInstance3D.new()
		drawing.multimesh = multi
		drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_decals.add_child(drawing)
		_decal_groups.append({"multi": multi, "spots": spots})


func _populate(parent: Node3D, props: Array[Dictionary], drawn: Array[Dictionary]) -> void:
	drawn.clear()
	for prop: Dictionary in props:
		if DrawnPaths.on_dealt_path(prop["at"], EnvScatter.path_gap(prop.model, float(prop.scale))):
			continue
		var scene: PackedScene = _load_scene(prop["model"])
		if scene == null:
			continue
		var instance: Node = scene.instantiate()
		var node := instance as Node3D
		if node == null:
			instance.free()
			continue
		var at: Vector2 = prop["at"]
		if not half_sizes.has(prop.model):
			var span: Vector3 = RelayArchLandmarks._model_bounds(node).size
			half_sizes[prop.model] = Vector2(span.x, span.z) * 0.5
		drawn.append(prop)
		if prop.model == &"env_wind_sock_mast":
			node.name = "WindSock"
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
	# Keyed by the loaded path: several names may share one model file.
	var path: String = CuteLook.model_path(EnvScatter.model_path(model))
	var key := StringName(path)
	if _scene_cache.has(key):
		return _scene_cache[key]
	if _missing_models.has(key):
		return null
	if not ResourceLoader.exists(path):
		_missing_models[key] = true
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		_missing_models[key] = true
		return null
	_scene_cache[key] = scene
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
	for group: Dictionary in _decal_groups:
		var multi: MultiMesh = group["multi"]
		var shown: int = 0
		for decal: Dictionary in group["spots"]:
			var at: Vector2 = decal["at"]
			if _footprint_disturbed(at, float(decal["rx"])) or Structures.Lots.covers(at, maxf(decal["rx"], decal["rz"])) or UmbraCamp.covers(at, maxf(decal["rx"], decal["rz"])) or CupboardCrack.covers(at, maxf(decal["rx"], decal["rz"])) or SnowBank.covers(at, maxf(decal["rx"], decal["rz"])) or SnowPlay.covers(at, maxf(decal["rx"], decal["rz"])):
				continue
			var basis := Basis(Vector3.UP, float(decal["yaw"])) * Basis.from_scale(Vector3(decal["rx"], 1.0, decal["rz"]))
			multi.set_instance_transform(shown, Transform3D(basis, Vector3(at.x, Terrain.height(at, {}, true) + DECAL_THICK_M * DECAL_CENTRE_LIFT, at.y)))
			shown += 1
		multi.visible_instance_count = shown


static func _decal_variant(at: Vector2) -> int:
	var x: int = int(round(at.x * 16.0))
	var z: int = int(round(at.y * 16.0))
	return absi((x * 73856093) ^ (z * 19349663)) % DECAL_VARIANTS


static func _decal_hash(a: int, b: int, salt: int) -> int:
	var h: int = (a * 73856093) ^ (b * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) & 0x7fffffff
	return h


static func _decal_salt(kind: StringName) -> int:
	match kind:
		&"puddle":
			return 3
		&"snow":
			return 5
		_:
			return 7


static func _decal_color(kind: StringName, base: Color, i: int, variant: int, centre: bool) -> Color:
	var speck: float = float(_decal_hash(i, variant, _decal_salt(kind)) % 100) / 99.0
	if kind == &"puddle":
		return base if centre else PUDDLE_RIM.lerp(base, speck * PUDDLE_RIM_BLEND)
	if kind == &"snow":
		return base.lerp(SNOW_SPECK, speck * (SNOW_CENTRE_MOTTLE if centre else SNOW_EDGE_MOTTLE))
	return base.lerp(SAND_SPECK, speck * SAND_MOTTLE)


## Unit patch (radius about 1) so the instance scale rx, 1, rz still sizes it.
static var _decal_meshes: Dictionary[String, ArrayMesh] = {}


static func _decal_mesh(kind: StringName, variant: int) -> ArrayMesh:
	var cache_key := "%s|%d" % [kind, variant]
	if _decal_meshes.has(cache_key):
		return _decal_meshes[cache_key]
	var look: Array = DECAL_LOOK[kind]
	var base: Color = look[0]
	var salt: int = _decal_salt(kind)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre_y := DECAL_THICK_M * DECAL_CENTRE_LIFT
	if kind == &"snow":
		centre_y = SNOW_LUMP_M * SNOW_CENTRE_LIFT
	tool.set_color(_decal_color(kind, base, 0, variant, true))
	tool.add_vertex(Vector3(0.0, centre_y, 0.0))
	for i: int in DECAL_SEGMENTS:
		var radius: float = lerpf(DECAL_MIN_RADIUS, 1.0, float(_decal_hash(i, variant, salt) % 100) / 99.0)
		var angle: float = TAU * float(i) / float(DECAL_SEGMENTS)
		var y: float
		if kind == &"puddle":
			y = DECAL_THICK_M * PUDDLE_RIM_LIFT
		elif kind == &"snow":
			y = SNOW_LUMP_M * float(_decal_hash(i, variant + 3, salt) % 100) / 99.0
		else:
			y = DECAL_THICK_M * (SAND_EDGE_LIFT + float(_decal_hash(i, variant + 1, salt) % 100) / 99.0)
		tool.set_color(_decal_color(kind, base, i + 1, variant, false))
		tool.add_vertex(Vector3(cos(angle) * radius, y, sin(angle) * radius))
	for i: int in DECAL_SEGMENTS:
		var nxt: int = (i + 1) % DECAL_SEGMENTS
		tool.add_index(0)
		tool.add_index(1 + i)
		tool.add_index(1 + nxt)
	tool.generate_normals()
	var mesh: ArrayMesh = tool.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = float(look[1])
	if kind == &"puddle":
		material.metallic = PUDDLE_METALLIC
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.surface_set_material(0, material)
	_decal_meshes[cache_key] = mesh
	return mesh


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
			node.visible = (GameState.dug.get(cell, 0) <= 0 and not GameState.stone_pieces.has(cell)
					and not CupboardCrack.covers(Vector2(node.position.x, node.position.z), CAMP_GAP_M)
					and not SnowBank.covers(Vector2(node.position.x, node.position.z), CAMP_GAP_M) and not SnowPlay.covers(Vector2(node.position.x, node.position.z), CAMP_GAP_M)
					and not Structures.Lots.covers(Vector2(node.position.x, node.position.z), CAMP_GAP_M)
					and not UmbraCamp.covers(Vector2(node.position.x, node.position.z), CAMP_GAP_M)
					and not Fishing.covers_bench(Vector2(node.position.x, node.position.z), CAMP_GAP_M))
