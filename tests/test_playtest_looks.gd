extends RefCounted
## The looks problems left from playtest round 1: the beam's hard end, the half-buried sinkhole,
## shapes that are round and whole, and dotted shadows.

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const WORLD_SEED: int = 357
const NOT_DUG: Dictionary[Vector2i, int] = {}


## Runs `check` on Frost Flats as world 357 builds it.
func _on_frost(check: Callable) -> String:
	var saved: int = GameState.world_seed
	GameState.world_seed = WORLD_SEED
	LookHelper.forget_models()
	var frost := FrostDressing.new()
	frost.build(NOT_DUG)
	var problem: String = check.call(frost)
	frost.free()
	GameState.world_seed = saved
	LookHelper.forget_models()
	return problem


static func _corners(mesh: Mesh) -> int:
	return mesh.get_faces().size()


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


func test_the_sinkhole_lies_over_the_ground() -> String:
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
	return problem


## A round shape made by the code, at its own place.
func _ball_at(piece: Node3D, radius: float, at: Vector3, size: Vector3) -> String:
	var drawing := piece as MeshInstance3D
	var ball := drawing.mesh as SphereMesh if drawing != null else null
	if ball == null:
		return "%s is not a round ball" % piece.name
	if ball.radius != radius or ball.height != radius * 2.0 or ball.radial_segments != 20 or ball.rings != 10:
		return "%s has another ball" % piece.name
	if not piece.position.is_equal_approx(at) and piece.position.distance_to(at) > 0.001:
		return "%s stands at %s, not %s" % [piece.name, piece.position, at]
	return "" if piece.scale.distance_to(size) < 0.001 else "%s is %s big, not %s" % [piece.name, piece.scale, size]


func test_frost_flats_shapes_are_round() -> String:
	return _on_frost(func(frost: FrostDressing) -> String:
		var split: Node3D = frost.get_node("Landmarks/SplitBoulder_0")
		var field: Node3D = frost.get_node("BoulderField_0")
		var cap: Node3D = frost.get_node("Landmarks/ProbeMast").get_child(0).get_node("Cap")
		var problems: Array[String] = [
			_ball_at(frost.get_node("Rock_0"), 1.0, Vector3(23.75, 1.195588, -82.25), Vector3(0.95, 0.805686, 0.8075)),
			_ball_at(split.get_child(0), 0.5, Vector3(-0.49, 0.22, 0.0), Vector3(1.25, 1.2, 1.6)),
			_ball_at(split.get_child(1), 0.5, Vector3(0.55, 0.16, -0.12), Vector3(1.0, 0.912, 1.45)),
			_ball_at(field.get_child(0), 0.5, Vector3(-0.646647, 1.469991, -0.91817), Vector3(0.332996, 0.276387, 0.259738)),
			_ball_at(cap, 0.5, Vector3(0.0, 9.32, 0.0), Vector3(0.65, 0.72, 0.65)),
		]
		for problem: String in problems:
			if problem != "":
				return problem
		if split.get_child_count() != 2 or field.get_child_count() != 7 or cap.get_parent().get_child_count() != 12:
			return "A boulder, a stone or a part of the mast is missing or new"
		for label: String in ["FrostHeave_0", "FrozenPool_0"]:
			var mesh: Mesh = (frost.get_node(label).get_child(0) as MeshInstance3D).mesh
			if _corners(mesh) != (540 if label == "FrostHeave_0" else 780) * 3:
				return "%s has %d triangles" % [label, _corners(mesh) / 3]
		return "")


## The mesh, its low corner, its size and its triangles, for the kinds that once were cubes and for glass.
func test_small_scatter_has_its_rounded_shapes() -> String:
	var wanted: Dictionary[StringName, Array] = {
		&"scrub": ["ArrayMesh", Vector3(-0.311987, -0.21875, -0.30672), Vector3(0.623975, 0.44, 0.61344), 344],
		&"dig_spoil": ["ArrayMesh", Vector3(-0.469872, -0.125, -0.343856), Vector3(0.939745, 0.25, 0.687712), 294],
		&"ice_chip": ["PrismMesh", Vector3(-0.25, -0.125, -0.15625), Vector3(0.5, 0.25, 0.3125), 8],
		&"glass_shard": ["SphereMesh", Vector3(-0.121866, -0.25, -0.121866), Vector3(0.243732, 0.5, 0.243732), 168],
	}
	var scatter := SurfaceScatter.new()
	var problem: String = ""
	for kind: StringName in wanted:
		var mesh: Mesh = scatter._mesh_of(kind)
		var box: AABB = mesh.get_aabb()
		var material := mesh.surface_get_material(0) as StandardMaterial3D
		if mesh.get_class() != wanted[kind][0] or _corners(mesh) != wanted[kind][3] * 3:
			problem = "%s is a %s of %d triangles" % [kind, mesh.get_class(), _corners(mesh) / 3]
		elif box.position.distance_to(wanted[kind][1]) > 0.001 or box.size.distance_to(wanted[kind][2]) > 0.001:
			problem = "%s fills %s" % [kind, box]
		elif material.vertex_color_use_as_albedo != (kind != &"glass_shard"):
			problem = "%s lost its tint" % kind
		elif material.albedo_color != (Color("#A094C6") if kind == &"glass_shard" else Color.WHITE):
			problem = "%s is painted %s" % [kind, material.albedo_color]
	scatter.free()
	return problem


## Clutter that lands on a drawn path is left out of what is drawn. The world this test builds rolls none there, so
## one piece of scrub is put on the middle of a path, and one 6 m beside it, which stays.
func test_no_clutter_is_drawn_on_a_path() -> String:
	var saved: int = GameState.world_seed
	GameState.world_seed = WORLD_SEED
	LookHelper.forget_models()
	var tried: int = 0
	var problem: String = ""
	for number: int in PathNetwork.lines().size():
		var line: Array[Vector2] = DrawnPaths.line(number)
		if line.size() < 2 or problem != "" or tried == 5:
			continue
		var on: Vector2 = line[line.size() / 2 - 1].lerp(line[line.size() / 2], 0.5)
		var beside: Vector2 = on + (line[line.size() / 2] - on).normalized().orthogonal() * 6.0
		if DrawnPaths.on_drawn_path(beside, 0.4) or not DrawnPaths.on_drawn_path(on):
			continue
		SurfaceScatter.reset()
		var rolled: Array[Dictionary] = SurfaceScatter.props(WORLD_SEED)
		for at: Vector2 in [on, beside]:
			rolled.append({"kind": &"scrub", "at": at, "yaw": 0.0, "scale": 1.0, "cells": [Terrain.cell_at(at)]})
		SurfaceScatter._kept = rolled
		var scatter := SurfaceScatter.new()
		scatter.build(WORLD_SEED)
		var count: int = scatter._transforms.size()
		if count != rolled.size():
			problem = "The planted scrub was not built"
		elif not scatter._hidden.has(count - 2):
			problem = "Clutter is drawn on the path at %s" % on
		else:
			tried += int(not scatter._hidden.has(count - 1))
		for group: Vector3i in scatter._drawings:
			var shown: int = Array(scatter._groups[group]).filter(func(index: int) -> bool: return not scatter._hidden.has(index)).size()
			if scatter._drawings[group].visible_instance_count != shown:
				problem = "Clutter that is to be hidden is drawn"
		scatter.free()
	GameState.world_seed = saved
	LookHelper.forget_models()
	return problem if problem != "" or tried == 5 else "Clutter beside a path was shown only %d times" % tried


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
	return _on_frost(func(frost: FrostDressing) -> String:
		# The first corner of a patch is its middle, this far over the ground.
		var over: Dictionary[String, float] = {"FrozenPool_0": 0.03, "FrostHeave_0": 0.23}
		for label: String in over:
			var patch := frost.get_node(label).get_child(0) as MeshInstance3D
			var middle: Vector2 = Vector2(frost.get_node(label).position.x, frost.get_node(label).position.z)
			var first: Mesh = patch.mesh
			frost.settle({Terrain.cell_at(Vector2.ZERO): 1} as Dictionary[Vector2i, int])
			var kept: bool = patch.mesh == first
			var near: Dictionary[Vector2i, int] = {Terrain.cell_at(middle): 1}
			frost.settle(near)
			var moved: bool = patch.mesh != first
			var low: float = patch.mesh.get_aabb().position.y
			var hole_y: float = _middle_y(patch.mesh)
			var problem: String = _sheet_problem(patch.mesh, middle, near)
			frost.settle(NOT_DUG)
			if not kept:
				return "Digging far away built %s again" % label
			if label == "FrozenPool_0" and low >= first.get_aabb().position.y:
				return "The pool did not follow a hole in its middle"
			var ground: float = RoadSurface.ground_m(middle, near, {} as Dictionary[Vector2i, float])
			if not moved or absf(hole_y - ground - over[label]) > 0.001:
				return "%s lies at %.2f over a hole at %.2f" % [label, hole_y, ground]
			if problem != "":
				return "%s over a hole: %s" % [label, problem]
			if patch.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != first.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				return "%s did not come back" % label
		return "")


static func _middle_y(mesh: Mesh) -> float:
	return (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)[0].y


## Every triangle of the live shapes on Frost Flats faces out: front faces wind clockwise from outside.
## A patch lies on the ground, so out is up; a ball's out is away from its middle.
func test_live_shapes_face_outwards() -> String:
	return _on_frost(func(frost: FrostDressing) -> String:
		var seen: Dictionary[String, int] = {}
		for piece: MeshInstance3D in _shapes(frost):
			var flat: bool = piece.mesh is ArrayMesh
			var corners: PackedVector3Array = piece.mesh.get_faces()
			var faced: int = 0
			for i: int in range(0, corners.size(), 3):
				var out: Vector3 = -(corners[i + 1] - corners[i]).cross(corners[i + 2] - corners[i])
				# A ball's rows end in triangles of no width at its two ends.
				if out.length() < 0.0000001:
					continue
				faced += 1
				if out.dot(Vector3.UP if flat else corners[i] + corners[i + 1] + corners[i + 2]) <= 0.0:
					return "%s has a face inside out at %s" % [frost.get_path_to(piece), corners[i]]
			if faced != (corners.size() / 3 if flat else 400):
				return "%s shows %d of its triangles" % [frost.get_path_to(piece), faced]
			var arrays: Array = piece.mesh.surface_get_arrays(0)
			for i: int in arrays[Mesh.ARRAY_VERTEX].size():
				if (arrays[Mesh.ARRAY_NORMAL][i] as Vector3).dot(Vector3.UP if flat else arrays[Mesh.ARRAY_VERTEX][i]) <= 0.0:
					return "%s is lit from inside at %s" % [frost.get_path_to(piece), arrays[Mesh.ARRAY_VERTEX][i]]
			seen["patch" if flat else "ball"] = seen.get("patch" if flat else "ball", 0) + 1
		return "" if seen.get("patch", 0) > 1 and seen.get("ball", 0) > 1 else "Only %s was looked at" % seen)


## Neighbouring triangles share every edge, so there is no seam and no gap. A patch ends in one ring
## of 60 edges, under the ground.
func test_live_shapes_have_no_seam_or_gap() -> String:
	return _on_frost(func(frost: FrostDressing) -> String:
		for piece: MeshInstance3D in _shapes(frost):
			var problem: String = ""
			if piece.mesh is ArrayMesh:
				var middle: Vector3 = (piece.get_parent() as Node3D).position
				problem = _sheet_problem(piece.mesh, Vector2(middle.x, middle.z), NOT_DUG)
			elif not _open_edges(piece.mesh).is_empty():
				problem = "%d open edges" % _open_edges(piece.mesh).size()
			if problem != "":
				return "%s: %s" % [frost.get_path_to(piece), problem]
		return "")


## Every pool, heave, loose rock, field boulder and split boulder.
func _shapes(frost: FrostDressing) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for piece: Node in frost.get_children():
		if String(piece.name).begins_with("Rock_"):
			out.append(piece)
		for start: String in ["FrozenPool_", "FrostHeave_", "BoulderField_"]:
			if String(piece.name).begins_with(start):
				out.append_array(piece.get_children())
	for piece: Node in frost.get_node("Landmarks").get_children():
		if String(piece.name).begins_with("SplitBoulder_"):
			out.append_array(piece.get_children().filter(func(child: Node) -> bool: return child is MeshInstance3D))
	return out


## The edges that no triangle on the other side shares, start and end to a tenth of a millimeter.
static func _open_edges(mesh: Mesh) -> Dictionary[Array, bool]:
	var corners: PackedVector3Array = mesh.get_faces()
	var open: Dictionary[Array, bool] = {}
	for i: int in range(0, corners.size(), 3):
		var ends: Array[Vector3i] = []
		for turn: int in 3:
			ends.append(Vector3i((corners[i + turn] * 10000.0).round()))
		# A ball's rows end in triangles of no width at its two ends.
		if ends[0] == ends[1] or ends[1] == ends[2] or ends[2] == ends[0]:
			continue
		for turn: int in 3:
			if not open.erase([ends[(turn + 1) % 3], ends[turn]]):
				open[[ends[turn], ends[(turn + 1) % 3]]] = true
	return open


static func _sheet_problem(mesh: Mesh, middle: Vector2, dug: Dictionary[Vector2i, int]) -> String:
	var open: Dictionary[Array, bool] = _open_edges(mesh)
	if open.size() != 60:
		return "%d open edges, not the 60 of its rim" % open.size()
	var next: Dictionary[Vector3i, Vector3i] = {}
	for edge: Array in open:
		next[edge[0]] = edge[1]
		var at: Vector3 = Vector3(edge[0]) / 10000.0
		if at.y > RoadSurface.ground_m(middle + Vector2(at.x, at.z), dug, {} as Dictionary[Vector2i, float]) - 0.05:
			return "The rim is over the ground at %s" % at
	var start: Vector3i = next.keys()[0]
	var here: Vector3i = next[start]
	var steps: int = 1
	while here != start and steps < 61 and next.has(here):
		here = next[here]
		steps += 1
	return "" if steps == 60 and here == start else "The rim is not one ring"


## Wider than this, the default shadow filter breaks up into dots.
func test_shadows_stay_narrow_enough_to_be_solid() -> String:
	var check := func() -> String:
		var world := Node3D.new()
		var sun := DirectionalLight3D.new()
		var camera := Camera3D.new()
		world.add_child(sun)
		world.add_child(camera)
		CuteLook.install(camera)
		var blur: float = sun.shadow_blur
		world.free()
		return "" if blur < 0.61 else "The sun's shadow blur is %.1f" % blur
	for cute: bool in [true, false]:
		var problem: String = LookHelper.with_look(cute, check)
		if problem != "":
			return problem
	return ""
