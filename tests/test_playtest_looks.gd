extends RefCounted
## The looks problems left from playtest round 1: the beam's hard end, the half-buried sinkhole,
## smooth shapes beside cube models, and dotted shadows.

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const CUBED: Array[StringName] = [&"scrub", &"dig_spoil", &"ice_chip"]


func _with_look(cute: bool, check: Callable) -> String:
	var was: int = CuteLook._forced
	CuteLook._forced = int(cute)
	LookHelper.forget_models()
	var problem: String = check.call(cute)
	CuteLook._forced = was
	LookHelper.forget_models()
	return problem


func _in_both_looks(check: Callable) -> String:
	for cute: bool in [false, true]:
		var problem: String = _with_look(cute, check)
		if problem != "":
			return "%s (cute %s)" % [problem, cute]
	return ""


## Whether every face looks straight along an axis, as cubes do.
static func _is_blocky(mesh: Mesh) -> bool:
	for surface: int in mesh.get_surface_count():
		for normal: Vector3 in (mesh.surface_get_arrays(surface)[Mesh.ARRAY_NORMAL] as PackedVector3Array):
			if maxf(absf(normal.x), maxf(absf(normal.y), absf(normal.z))) < 0.999:
				return false
	return mesh.get_surface_count() > 0


func test_the_uplink_beam_fades_out_at_its_tip() -> String:
	var beam := UplinkBeam.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(beam)
	var problem: String = ""
	var material := beam.material_override as StandardMaterial3D
	var fade := material.albedo_texture as GradientTexture2D
	var arrays: Array = beam.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	if fade == null:
		problem = "The beam has no fade"
	elif material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
		problem = "The beam does not blend"
	else:
		for i: int in points.size():
			# The texture runs from 0 at its top to 1 at its bottom, like v.
			var alpha: float = fade.gradient.sample(lerpf(fade.fill_from.y, fade.fill_to.y, uvs[i].y)).a
			var tip: bool = points[i].y > beam.length_m * 0.49
			if tip and alpha > 0.01:
				problem = "The tip is still drawn at %.2f" % alpha
			elif points[i].y < -beam.length_m * 0.49 and alpha < 0.99:
				problem = "The foot has faded to %.2f" % alpha
	beam.free()
	return problem


func test_the_sinkhole_lies_over_the_ground_in_both_looks() -> String:
	return _in_both_looks(func(_cute: bool) -> String:
		var world := Node3D.new()
		var rim := CSGCylinder3D.new()
		rim.name = "SinkholeRim"
		rim.radius = 2.6
		rim.height = 0.12
		rim.position = GameState.AQUIFER_PAD + Vector3(0.0, 0.06, 0.0)
		var hollow := CSGCylinder3D.new()
		hollow.name = "SinkholeHollow"
		hollow.radius = 1.8
		hollow.height = 0.14
		hollow.position = GameState.AQUIFER_PAD + Vector3(0.0, 0.07, 0.0)
		world.add_child(rim)
		world.add_child(hollow)
		CuteFloors.lift(world)
		var problem: String = ""
		for disc: CSGCylinder3D in [rim, hollow]:
			var top: float = disc.position.y + disc.height * 0.5
			for turn: int in 32:
				for share: float in [0.0, 0.5, 1.0]:
					var at := Vector2(disc.position.x, disc.position.z) + Vector2.from_angle(TAU * turn / 32.0) * disc.radius * share
					if Terrain.height(at, {}, true) >= top:
						problem = "%s is under the ground at %s" % [disc.name, at]
		if hollow.position.y + hollow.height * 0.5 <= rim.position.y + rim.height * 0.5:
			problem = "The rim covers the hollow"
		world.free()
		return problem)


func test_frost_flats_shapes_match_the_look() -> String:
	return _in_both_looks(func(cute: bool) -> String:
		var frost := FrostDressing.new()
		var none: Dictionary[Vector2i, int] = {}
		frost.build(none)
		var shapes: Dictionary[String, Mesh] = {"rock": (frost.get_node("Rock_0") as MeshInstance3D).mesh}
		for label: String in ["FrostHeave_0", "FrozenPool_0", "Landmarks/SplitBoulder_0"]:
			shapes[label] = (frost.get_node(label).get_child(0) as MeshInstance3D).mesh
		frost.free()
		for label: String in shapes:
			if _is_blocky(shapes[label]) == cute:
				return "%s does not follow the look" % label
		return "")


func test_small_scatter_is_cubes_in_the_classic_look() -> String:
	return _with_look(false, func(_cute: bool) -> String:
		var scatter := SurfaceScatter.new()
		var problem: String = ""
		for kind: StringName in CUBED:
			var mesh: Mesh = scatter._mesh_of(kind)
			var size: Vector3 = Vector3(SurfaceScatter.SMALL[kind][1]) / 16.0
			if not _is_blocky(mesh):
				problem = "%s is still a smooth shape" % kind
			elif not AABB(size * -0.5, size).grow(0.001).encloses(mesh.get_aabb()):
				problem = "%s grew past its old size" % kind
			elif not is_equal_approx(mesh.get_aabb().size.y, size.y):
				problem = "%s no longer stands on the ground" % kind
			elif not (mesh.surface_get_material(0) as StandardMaterial3D).vertex_color_use_as_albedo:
				problem = "%s lost its tint" % kind
		scatter.free()
		return problem)


func test_no_crate_or_rack_stands_in_a_boulder() -> String:
	var saved: int = GameState.world_seed
	var problem: String = ""
	var hidden: int = 0
	for world_seed: int in 60:
		GameState.world_seed = world_seed
		var yard := FarmYard.new()
		yard.build({})
		for piece: Node3D in yard._feet:
			var clash: bool = false
			for id: StringName in FarmBoulders.ROCKS:
				var half: Vector2 = FarmBoulders.half_size(id)
				clash = clash or yard._feet[piece].intersects(Rect2(FarmBoulders.position_of(id) - half, half * 2.0))
			clash = clash and piece.name != &"RobotBay"
			hidden += int(clash)
			if piece.visible == clash:
				problem = "Seed %d: %s is %s" % [world_seed, piece.name, "in a boulder" if clash else "hidden for nothing"]
		yard.free()
	GameState.world_seed = saved
	if problem == "" and hidden == 0:
		return "No seed here puts a boulder in the yard, so this shows nothing"
	return problem


func test_only_digging_near_a_pool_reshapes_it() -> String:
	return _in_both_looks(func(_cute: bool) -> String:
		var frost := FrostDressing.new()
		var none: Dictionary[Vector2i, int] = {}
		frost.build(none)
		var pool := frost.get_node("FrozenPool_0").get_child(0) as MeshInstance3D
		var middle: Vector2 = FrostDressing.feature_footprints()["FrozenPool_0"].get_center()
		var first: Mesh = pool.mesh
		var far: Dictionary[Vector2i, int] = {Terrain.cell_at(Vector2.ZERO): 1}
		frost.settle(far)
		var kept: bool = pool.mesh == first
		var near: Dictionary[Vector2i, int] = {Terrain.cell_at(middle): 1}
		frost.settle(near)
		var moved: bool = pool.mesh != first
		var low: float = pool.mesh.get_aabb().position.y
		frost.settle(none)
		var back: bool = is_equal_approx(pool.mesh.get_aabb().position.y, first.get_aabb().position.y)
		frost.free()
		if not kept:
			return "Digging far away built the pool again"
		if not moved or low >= first.get_aabb().position.y:
			return "The pool did not follow a hole in its middle"
		return "" if back else "The pool did not come back")


## Front faces wind clockwise from outside, or the shape would be drawn inside out.
func test_cube_shapes_face_outwards() -> String:
	var tops: Dictionary[Vector2i, float] = {Vector2i(0, 0): 0.2, Vector2i(1, 0): 0.1}
	var tints: Dictionary[Vector2i, Color] = {Vector2i(0, 0): Color.WHITE, Vector2i(1, 0): Color.WHITE}
	for mesh: ArrayMesh in [VoxelShapes.ball(1.0, 8), VoxelShapes.stub(Vector3.ONE, 0.6), VoxelShapes.ridge(Vector3.ONE), VoxelShapes.columns(tops, tints, 0.2, 0.3)]:
		var arrays: Array = mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if points.is_empty():
			return "A shape is empty"
		for i: int in range(0, points.size(), 3):
			if (points[i + 1] - points[i]).cross(points[i + 2] - points[i]).dot(normals[i]) >= 0.0:
				return "A face is inside out at %s" % points[i]
	return ""


## A ball's faces add up to the same area seen from both ends of each axis, so none is missing.
func test_joined_rows_leave_no_holes() -> String:
	var arrays: Array = VoxelShapes.ball(1.0, 8).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var seen: Dictionary[Vector3, float] = {}
	for i: int in range(0, points.size(), 3):
		seen[normals[i].round()] = seen.get(normals[i].round(), 0.0) + (points[i + 1] - points[i]).cross(points[i + 2] - points[i]).length() * 0.5
	# 52 of the 64 squares across the middle of an 8-cube ball are inside it.
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		if absf(seen.get(way, 0.0) - 52.0 / 64.0) > 0.001:
			return "The ball shows %.3f m2 towards %s" % [seen.get(way, 0.0), way]
	return ""


## Wider than this, the default shadow filter breaks up into dots.
func test_shadows_stay_narrow_enough_to_be_solid() -> String:
	return _in_both_looks(func(_cute: bool) -> String:
		var world := Node3D.new()
		var sun := DirectionalLight3D.new()
		var camera := Camera3D.new()
		world.add_child(sun)
		world.add_child(camera)
		CuteLook.install(camera)
		var blur: float = sun.shadow_blur
		world.free()
		return "" if blur < 0.61 else "The sun's shadow blur is %.1f" % blur)
