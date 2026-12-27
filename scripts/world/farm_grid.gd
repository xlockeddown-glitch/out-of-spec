class_name FarmGrid
extends GridMap
## Soil plot on a GridMap. Single layer at cell y = 0.
##
## Week 1 builds a greybox MeshLibrary in code. Week 4: export the MagicaVoxel
## tiles to a MeshLibrary with the SAME item IDs as `Tile` and assign it to
## `mesh_library_override` (or straight to `mesh_library`); no code changes.
##
## Tilled cells live in GameState.tilled_cells, changed only by
## the till command, so they survive farm <-> dome scene swaps. The grid shows
## them, whoever tilled them.

signal tile_changed(cell: Vector3i, tile: int)
## The first ready crop of a day stands there with corners: the instrument Glitches blames.
signal corners_grew(id: String)

## CROP_* are tilled cells with a crop (GameState.plantings) growing or ready.
enum Tile { SOIL_UNTILLED = 0, SOIL_TILLED = 1 }
enum TillResult { TILLED, ALREADY_TILLED, NOT_SOIL, REFUSED }

@export var mesh_library_override: MeshLibrary

## Filled in with the crop's model set, then 0 to 3 or "wilted".
const CROP_MODEL := "res://assets/voxels/%s_%s.glb"
## Model set of a crop with no "model" in data/crops.json.
const DEFAULT_CROP_MODEL_SET := "crop_stage"
## Crop models use 0.1 m voxels.
const CROP_VOXEL_M := 0.1

## One mesh for every old crop outside the fence, built when the first is shown.
var _mound_mesh: ArrayMesh
var _crop_models: Dictionary[Vector3i, Node3D] = {}
## How far the soil tiles (and the crops on them) sit below the voxel tiles.
var _soil_drop_m: float = 0.0
## The side of a turnip with corners [PLACEHOLDER], and how far its leaves are lifted onto it.
const SQUARE_M: float = 0.62
const SQUARE_LEAVES_UP_M: float = 0.26
const SQUARE_CHECK_S: float = 0.5
## What Glitches.corners() last said here. The farm day it was last told is GameState.corners_told_day.
var _corners: String = ""
var _soil := FieldSoil.new()
## The soil tiles' top over their cell's middle.
var _soil_top: float = 0.0
var _any_square: bool = false


func _ready() -> void:
	if mesh_library_override:
		mesh_library = mesh_library_override
	elif mesh_library == null:
		mesh_library = _build_greybox_library()
	_soften_soil_tiles()
	_soil.build_clods(self, map_to_local(Vector3i.ZERO).y + _soil_top)
	_cute_border()
	_fill_plot()
	GameState.crops_changed.connect(refresh_crops)
	GameState.farm_loaded.connect(_fill_plot)
	GameState.soil_tilled.connect(_on_soil_tilled)
	# The probe's date, its tag and the day all move the corners, and a guest hears of them by many
	# signals: ask now and then, as the other glitches do.
	var ask := Timer.new()
	ask.wait_time = SQUARE_CHECK_S
	ask.autostart = true
	ask.timeout.connect(check_corners)
	add_child(ask)


## Draws the crops again when the corners come or go, and says so once a day.
func check_corners() -> void:
	var day: int = GameClock.get_day_index()
	if Glitches.corners(GameState, day) != _corners:
		refresh_crops()
	if _any_square and GameState.corners_told_day != day:
		GameState.corners_told_day = day
		corners_grew.emit(_corners)


func world_to_cell(world_pos: Vector3) -> Vector3i:
	var cell: Vector3i = local_to_map(to_local(world_pos))
	cell.y = 0
	return cell


func till_cell(cell: Vector3i) -> TillResult:
	if GameState.plantings.has(cell):
		return TillResult.ALREADY_TILLED
	if GameState.field_problem(cell) != "":
		return TillResult.NOT_SOIL
	match get_cell_item(cell):
		Tile.SOIL_UNTILLED:
			if not await FarmCommands.request(&"till", [cell]) and not GameState.tilled_cells.has(cell):
				return TillResult.REFUSED
			_on_soil_tilled(cell)  # a guest's own record comes later
			return TillResult.TILLED
		Tile.SOIL_TILLED:
			return TillResult.ALREADY_TILLED
		_:
			return TillResult.NOT_SOIL


## Whether till_cell() and what follows it change this cell now: soil not tilled yet, tilled
## soil with nothing in it, or a crop that is ready. A crop still growing takes nothing.
func takes_work(cell: Vector3i) -> bool:
	if GameState.plantings.has(cell):
		return GameState.is_crop_ready(cell)
	return GameState.field_problem(cell) == "" and get_cell_item(cell) != INVALID_CELL_ITEM


func _on_soil_tilled(cell: Vector3i) -> void:
	if get_cell_item(cell) == Tile.SOIL_UNTILLED:
		set_cell_item(cell, Tile.SOIL_TILLED)
		_soil.mark(cell, true)
		_soil.show_cells()
		_soil.lay_clods(cell)
		tile_changed.emit(cell, Tile.SOIL_TILLED)


func _fill_plot() -> void:
	for x: int in range(GameState.FIELD.position.x, GameState.FIELD.end.x):
		for z: int in range(GameState.FIELD.position.y, GameState.FIELD.end.y):
			var cell := Vector3i(x, 0, z)
			set_cell_item(cell, Tile.SOIL_UNTILLED)
	for tilled: Variant in GameState.tilled_cells:
		if get_cell_item(tilled as Vector3i) == Tile.SOIL_UNTILLED:
			set_cell_item(tilled as Vector3i, Tile.SOIL_TILLED)
	for cell: Vector3i in get_used_cells():
		_soil.mark(cell, get_cell_item(cell) == Tile.SOIL_TILLED)
		_soil.lay_clods(cell)
	_soil.show_cells()
	refresh_crops()


## Places a crop model on each planted cell: growth stages 0 to 2 while it
## grows, stage 3 when ready, and the wilted model once its soil has left the
## moisture band (the harvest will be off spec).
func refresh_crops() -> void:
	var day: int = GameClock.get_day_index()
	_corners = Glitches.corners(GameState, day)
	_any_square = false
	for cell: Vector3i in _crop_models.keys():
		if not GameState.plantings.has(cell):
			_crop_models[cell].queue_free()
			_crop_models.erase(cell)
	for key: Variant in GameState.plantings:
		var cell: Vector3i = key
		# The path actually loaded, so a crop is swapped when its model is another one.
		var path: String = CuteLook.model_path(_crop_model_path(cell))
		var square: bool = Glitches.is_square(GameState, cell, day)
		_any_square = _any_square or square
		var shown: Node3D = _crop_models.get(cell, null)
		if shown != null and shown.get_meta(&"model_path", "") == path and shown.get_meta(&"square", false) == square:
			continue
		if shown != null:
			shown.queue_free()
		var model: Node3D = _make_square_model(path) if square else _make_crop_model(path)
		if GameState.field_problem(cell) != "":
			model = _on_mound(model)
		model.set_meta(&"model_path", path)
		model.set_meta(&"square", square)
		model.position = map_to_local(cell) + Vector3(0.0, cell_size.y * 0.5 - _soil_drop_m, 0.0)
		add_child(model)
		_crop_models[cell] = model


## An old crop and its soil leave together, including on a guest's next crop update.
func _on_mound(crop: Node3D) -> Node3D:
	var mound := MeshInstance3D.new()
	mound.name = "TurnedSoil"
	if _mound_mesh == null:
		_mound_mesh = FieldSoil.mound_mesh()
	mound.mesh = _mound_mesh
	mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crop.position.y = FieldSoil.MOUND_M - FieldSoil.CROP_IN_MOUND_M
	mound.add_child(crop)
	return mound


func _crop_model_path(cell: Vector3i) -> String:
	var planting: Dictionary = GameState.plantings[cell]
	var crop: Dictionary = GameState.crop(planting["crop_id"])
	var model_set: String = str(crop.get("model", DEFAULT_CROP_MODEL_SET))
	# One with corners is drawn from the ripe model, whatever its soil was.
	if Glitches.is_square(GameState, cell, GameClock.get_day_index()):
		return CROP_MODEL % [model_set, 3]
	if int(planting["out_of_band_days"]) > 0 or planting.get("out_today", false):
		return CROP_MODEL % [model_set, "wilted"]
	if GameState.is_crop_ready(cell):
		return CROP_MODEL % [model_set, 3]
	var growth_days: int = maxi(1, int(crop.get("growth_days", 1)))
	var stage: int = clampi(floori(float(int(planting["days_grown"]) * 3) / float(growth_days)), 0, 2)
	return CROP_MODEL % [model_set, stage]


## The voxel model at `path`, or a small green box if it can't load.
func _make_crop_model(path: String) -> Node3D:
	var scene: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene != null:
		var instance: Node3D = scene.instantiate() as Node3D
		if instance != null:
			instance.scale = Vector3.ONE * CROP_VOXEL_M
			return instance
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(cell_size.x * 0.4, 0.4, cell_size.z * 0.4)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.55, 0.22)
	mesh.material = mat
	box.mesh = mesh
	box.position.y = 0.2
	var holder := Node3D.new()
	holder.add_child(box)
	return holder


## A cube in the ripe model's own strongest color that is not a leaf's, with that model's leaves on it.
func _make_square_model(path: String) -> Node3D:
	var holder := Node3D.new()
	var color := Color(0.79, 0.54, 0.29)
	var leaves := ArrayMesh.new()
	var plant: Node3D = _make_crop_model(path)
	var parts: Array[Node] = plant.find_children("*", "MeshInstance3D", true, false)
	if plant is MeshInstance3D:
		parts.append(plant)
	var strongest: float = 0.0
	for part: MeshInstance3D in parts:
		for i: int in part.mesh.get_surface_count():
			var paint := part.mesh.surface_get_material(i) as BaseMaterial3D
			if paint == null:
				continue
			var c: Color = paint.albedo_color
			if c.g > c.r and c.g > c.b:
				leaves.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.mesh.surface_get_arrays(i))
				leaves.surface_set_material(leaves.get_surface_count() - 1, paint)
			elif c.s * c.v > strongest:
				strongest = c.s * c.v
				color = c
	plant.free()
	var cube := MeshInstance3D.new()
	cube.name = "Cube"
	var size := Vector3.ONE * SQUARE_M
	cube.mesh = CuteLook.box_mesh(size, 0.08)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mat.disable_receive_shadows = true  # flat sides this close to the light's own angle stripe
	cube.material_override = mat
	cube.position.y = SQUARE_M * 0.5
	holder.add_child(cube)
	if leaves.get_surface_count() > 0:
		var top := MeshInstance3D.new()
		top.name = "Leaves"
		top.mesh = leaves
		top.scale = Vector3.ONE * CROP_VOXEL_M
		top.position.y = SQUARE_LEAVES_UP_M
		holder.add_child(top)
	return holder


func _build_greybox_library() -> MeshLibrary:
	var lib := MeshLibrary.new()
	_add_box_item(lib, Tile.SOIL_UNTILLED, "soil_untilled", Color(0.47, 0.35, 0.24))
	_add_box_item(lib, Tile.SOIL_TILLED, "soil_tilled", Color(0.24, 0.16, 0.10))
	return lib


func _add_box_item(lib: MeshLibrary, id: int, item_name: String, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(cell_size.x * 0.94, cell_size.y, cell_size.z * 0.94)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mesh.material = mat
	lib.create_item(id)
	lib.set_item_name(id, item_name)
	lib.set_item_mesh(id, mesh)


## Replace the voxel tiles on a private library with packed soil and with rows, inside the same outer size.
func _soften_soil_tiles() -> void:
	mesh_library = mesh_library.duplicate() as MeshLibrary
	for id: int in [Tile.SOIL_UNTILLED, Tile.SOIL_TILLED]:
		var source: Mesh = mesh_library.get_item_mesh(id)
		if source == null:
			continue
		var original := mesh_library.get_item_mesh_transform(id)
		var bounds: AABB = original * source.get_aabb()
		# The hairline between the meshes is closed by the shader, which draws each tile out to its cell's edge.
		var size := Vector3(cell_size.x - 0.012, bounds.size.y, cell_size.z - 0.012)
		var mesh: ArrayMesh = FieldSoil.tile_mesh(id == Tile.SOIL_TILLED, size)
		var material := ShaderMaterial.new()
		material.shader = load("res://assets/shaders/ground.gdshader") as Shader
		material.set_shader_parameter("cute_amount", 1.0)
		material.set_shader_parameter("farm_tile", true)
		material.set_shader_parameter("farm_shade", 0.9 if id == Tile.SOIL_TILLED else 1.0)
		material.set_shader_parameter("tilled_cells", _soil.texture)
		material.set_shader_parameter("soil_top", size.y * 0.5)
		material.set_shader_parameter("furrow_m", FieldSoil.FURROW_M)
		material.set_shader_parameter("packed_m", FieldSoil.PACKED_M + FieldSoil.WORN_M)
		material.set_shader_parameter("packed_swell_m", FieldSoil.PACKED_M)
		mesh.surface_set_material(0, material)
		mesh_library.set_item_mesh(id, mesh)
		# Nothing lies under the soil for its shade to fall on.
		mesh_library.set_item_mesh_cast_shadow(id, RenderingServer.SHADOW_CASTING_SETTING_OFF)
		# Tops just over the ground, so tyres and boots stand on the soil, not in it.
		_soil_drop_m = CuteLook.SOIL_DROP_M
		_soil_top = bounds.end.y - _soil_drop_m
		mesh_library.set_item_mesh_transform(id, Transform3D(Basis.IDENTITY, bounds.get_center() + Vector3.DOWN * _soil_drop_m))

## A low lip of earth round the plot, and one batch of stones and fanned leaves outside it.
func _cute_border() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 357
	var plot: Rect2i = GameState.FIELD
	var first := map_to_local(Vector3i(plot.position.x, 0, plot.position.y))
	var stands: Vector3 = global_position if is_inside_tree() else position
	var corner := Vector3(first.x - cell_size.x * 0.5, -stands.y, first.z - cell_size.z * 0.5)
	var span := Vector3(plot.size.x * cell_size.x, 0, plot.size.y * cell_size.z)
	var pieces: Array[Transform3D] = []
	var colors: Array[Color] = []
	for side: int in 4:
		var along := Vector3.RIGHT if side < 2 else Vector3.BACK
		var outward := Vector3.BACK if side < 2 else Vector3.RIGHT
		var start := corner
		if side % 2 == 0:
			outward = -outward
		else:
			start += outward * span
		var frame := Basis(along, Vector3.UP, along.cross(Vector3.UP))
		var distance := 0.0
		while distance < along.dot(span):
			var edge := start + along * distance
			rng.randf_range(0.12, 0.46)
			# The lip lies here (FieldSoil.lip_mesh). These throws keep the grass and stones where they were.
			rng.randf_range(0.7, 1.65)
			rng.randf_range(0.0, 0.14)
			var at := edge + outward * rng.randf_range(0.36, 1.15)
			if rng.randf() < 0.52:
				for blade: int in range(-2, 3):
					var length_m := rng.randf_range(0.22, 0.46)
					var lean := frame * Basis(Vector3.BACK, blade * 0.44)
					var size := Vector3(0.095, length_m, 0.08)
					pieces.append(Transform3D(lean * Basis.from_scale(size), at + lean.y * length_m * 0.43))
					colors.append(Color("#7CB33F").darkened(rng.randf_range(0.0, 0.25)))
			else:
				for stone: int in rng.randi_range(1, 3):
					var size := Vector3(1.0, 0.62, 0.78) * rng.randf_range(0.1, 0.32)
					pieces.append(Transform3D(Basis.from_scale(size), at + along * stone * 0.2))
					colors.append(Color("#79647B").lightened(rng.randf_range(0.0, 0.25)))
			distance += rng.randf_range(0.45, 1.65)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color("#CECECE")
	material.roughness = 0.94
	var shape := SphereMesh.new()
	shape.radial_segments = 7
	shape.rings = 3
	shape.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = shape
	batch.instance_count = pieces.size()
	for i: int in pieces.size():
		batch.set_instance_transform(i, pieces[i])
		batch.set_instance_color(i, colors[i].srgb_to_linear())
	var border := MultiMeshInstance3D.new()
	border.multimesh = batch
	border.name = "FieldBorder"
	add_child(border)
	var lip := MeshInstance3D.new()
	lip.name = "FieldLip"
	lip.mesh = FieldSoil.lip_mesh(Vector2(stands.x + corner.x, stands.z + corner.z), Vector2(span.x, span.z))
	lip.position = corner
	lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lip)
