extends "res://tests/coop_farm.gd"
# A dew tray must not be dealt under flowers or behind a rock while a spare has room.
# The dressing is measured by its drawn meshes. Headless MultiMesh reads return
# identity, so keep the poses used to write the batches.
const Clearance = preload("res://scripts/world/stand_clearance.gd")
const SUMMER_DAY := 8
const WINTER_DAY := 22
var _drawn: Dictionary[Vector2i, Array] = {}
var _vertices: Dictionary[Mesh, PackedVector3Array] = {}

func _points(mesh: Mesh) -> PackedVector3Array:
	if mesh not in _vertices:
		var points := PackedVector3Array()
		for i: int in mesh.get_surface_count():
			points.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		_vertices[mesh] = points
	return _vertices[mesh]

func _radius(mesh: Mesh) -> float:
	var radius := 0.0
	for v: Vector3 in _points(mesh):
		radius = maxf(radius, Vector2(v.x, v.z).length())
	return radius

func _piece(mesh: Mesh, pose: Transform3D, column := false, poppy := false, reserve := 0.0) -> void:
	var box := pose * mesh.get_aabb()
	var low := Vector2(box.position.x, box.position.z)
	var high := Vector2(box.end.x, box.end.z)
	var center := Vector2(pose.origin.x, pose.origin.z)
	var bounds := Rect2(low, high - low).merge(Rect2(center, Vector2.ZERO).grow(reserve)).grow(1.1)
	if column:
		bounds = bounds.grow_individual(4, 4, 0, 0)
	var row := {"mesh": mesh, "pose": pose, "bounds": bounds, "column": column, "poppy": poppy, "reserve": reserve}
	var start := Vector2i((bounds.position / 4).floor())
	var stop := Vector2i((bounds.end / 4).floor())
	for x: int in range(start.x, stop.x + 1):
		for z: int in range(start.y, stop.y + 1):
			_drawn.get_or_add(Vector2i(x, z), []).append(row)

func _dressing(world: int) -> void:
	_drawn.clear()
	var small := SurfaceScatter.new()
	small.build(world)
	var props := SurfaceScatter.props(world)
	for i: int in props.size():
		if i not in small._hidden:
			_piece(small._mesh_of(props[i].kind), small._transforms[i])
	for body: StaticBody3D in small.big._bodies:
		if body.visible:
			for child: Node in body.get_children():
				if child is MeshInstance3D:
					_piece(child.mesh, body.transform * child.transform, true)
	small.free()
	var hills := HillDressing.new()
	var radii: Dictionary[Mesh, float] = {}
	for plant: HillDressing.Placed in HillDressing.plants(world):
		var path: String = HillDressing.LOOSE_SHRUB_MODEL if plant.is_loose() else HillDressing.PLANT_MODELS[plant.plant]
		var mesh := hills._mesh_of(path)
		if mesh not in radii:
			radii[mesh] = _radius(mesh)
		var pose := plant.place()
		var radius := radii[mesh] * pose.basis.x.length()
		_piece(mesh, pose, false, plant.plant == HillDressing.Plant.POPPY, radius)
	hills.free()
	var fill := MapFillNear.new()
	fill.build(world)
	for group: int in fill._members.size():
		for i: int in fill._members[group]:
			if i not in fill._patch_data:
				_piece(fill._batches[group].mesh, fill._poses[i], false, false, fill.pieces[i].radius)
	fill.free()
	var outer := OuterFill.new()
	outer.build(world)
	for group: Dictionary in outer._groups.values():
		for index: int in group.ids:
			if index not in outer._hidden:
				var pose: Transform3D = outer.pieces[index].pose
				_piece(group.mesh, pose.translated(group.origin))
	outer.free()
	var borders := FarmBorders.new()
	borders.build(world)
	for i: int in borders.stones.size():
		var batch := borders._stones_drawn if i < borders._large else borders._pebbles_drawn
		_piece(batch.mesh, borders.stones[i].pose, false, false, borders.stones[i].size.x * 1.2)
	borders.free()
# Project the whole column, including the space between its vertices.
func _covers(box: AABB, at: Vector2, y: float, gap: float) -> bool:
	var ends := PackedVector2Array()
	for x: float in [box.position.x, box.end.x]:
		for z: float in [box.position.z, box.end.z]:
			ends.append(Vector2(x, z))
			ends.append(Vector2(x, z) - Vector2.ONE * maxf(0, box.end.y - y))
	var hull := Geometry2D.convex_hull(ends)
	for i: int in range(1, hull.size()):
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, hull[i - 1], hull[i])) < gap:
			return true
	return Geometry2D.is_point_in_polygon(at, hull)

func _touches(at: Vector2, gap: float, day: int) -> bool:
	var y := Terrain.height(at, {}, true)
	for row: Dictionary in _drawn.get(Vector2i((at / 4).floor()), []):
		if not row.bounds.has_point(at) or (row.poppy and EnvScatter.season_for_day(day) == &"winter"):
			continue
		var mesh: Mesh = row.mesh
		var pose: Transform3D = row.pose
		if row.column:
			if _covers(pose * mesh.get_aabb(), at, y, gap):
				return true
			continue
		for v: Vector3 in _points(mesh):
			var p := pose * v
			if Vector2(p.x, p.z).distance_to(at) < gap:
				return true
	return false

func test_trays_stand_in_the_open() -> String:
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var kept: int = GameState.world_seed
	var problem := _sweep([0, 1, 357])
	GameState.world_seed = kept
	GameState.dug.clear()
	_drawn.clear()
	_vertices.clear()
	return problem

func _sweep(worlds: Array) -> String:
	for world: int in worlds:
		GameState.world_seed = world
		_dressing(world)
		for day: int in range(1, 11) + [WINTER_DAY]:
			var sites := DewTrays.spots(world, day)
			var placed: Array[Vector2] = []
			for slot: int in DewTrays.COUNT:
				var at := DewTrays.place(GameState, slot, day)
				placed.append(at)
				if not at.is_finite() or not _touches(at, 0.4, day):
					continue
				for i: int in range(slot, sites.size(), DewTrays.COUNT):
					if OldShapes.open(GameState, sites[i]) and not _touches(sites[i], 1.0, day):
						return "Seed %d day %d: the tray at %s is covered and %s has room." % [world, day, at, sites[i]]
			for at: Vector2 in placed:
				if at.is_finite():
					GameState.dug[Terrain.cell_at(at) + Vector2i.RIGHT] = 1
			for slot: int in DewTrays.COUNT:
				if DewTrays.place(GameState, slot, day) != placed[slot]:
					return "Seed %d day %d: a dig moved the tray at %s." % [world, day, placed[slot]]
			GameState.dug.clear()
	return ""

func test_winter_leaves_no_poppy_in_the_way() -> String:
	if EnvScatter.season_for_day(SUMMER_DAY) != &"summer" or EnvScatter.season_for_day(WINTER_DAY) != &"winter":
		return "The season days are wrong."
	Clearance._index(357)
	for plant: HillDressing.Placed in HillDressing.plants(357):
		if plant.plant != HillDressing.Plant.POPPY:
			continue
		var origin := plant.place().origin
		var at := Vector2(origin.x, origin.z)
		if not Clearance._room(at, 0.0, SUMMER_DAY) and Clearance._room(at, 0.0, WINTER_DAY):
			return ""
	return "No poppy gives up its spot in winter."

# Scatter the other season keeps for itself is not drawn, so it moves no tray.
func test_only_the_scatter_drawn_that_day_takes_room() -> String:
	Clearance._index(357)
	var drawn: Dictionary[Vector2, bool] = {}
	for prop: Dictionary in EnvScatter.seasonal_props(357, 1):
		drawn[prop.at] = true
	var freed := 0
	for prop: Dictionary in EnvScatter._seasonal_for(357, &"winter", true):
		if prop.at not in drawn and Clearance._room(prop.at, 0.0, 1):
			freed += 1
	if freed == 0:
		return "Winter scatter still takes room on a spring day."
	for prop: Dictionary in EnvScatter.seasonal_props(357, WINTER_DAY):
		if not DrawnPaths.on_drawn_path(prop.at, EnvScatter.path_gap(prop.model, float(prop.scale))) and Clearance._room(prop.at, 0.0, WINTER_DAY):
			return "Scatter drawn on a winter day takes no room at %s." % [prop.at]
	return ""
