extends RefCounted
## Crawlspaces and cave floors have real form (slice 469): one mesh of low relief to an area, over the same flat
## colliders, with the colours its cells had. The plain look keeps a box to a cell.

const SOME: Array[String] = ["mine_crawl", "olympus_crawl", "polar_crawl", "colony_ruin", "vent_maze", SingingCave.ID]


## The meshes CrawlGround makes for an area, in either look.
func _laid(area: WalkArea) -> Node3D:
	var root := Node3D.new()
	CrawlGround.lay(root, area, StandardMaterial3D.new())
	return root


func _arrays(root: Node3D, called: String) -> Array:
	return ((root.get_node(called) as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)


func _cell_of(area: WalkArea, at: Vector3) -> Vector2i:
	var from: Vector3 = at - area.cell_to_world(Vector2i.ZERO)
	return Vector2i(roundi(from.x / WalkArea.CELL_M), roundi(from.z / WalkArea.CELL_M))


func test_ground_is_low_where_people_walk() -> String:
	for id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(id)
		var root: Node3D = _laid(area)
		var points: PackedVector3Array = _arrays(root, "CrawlGround")[Mesh.ARRAY_VERTEX]
		root.free()
		var seen: Dictionary[Vector2i, bool] = {}
		for at: Vector3 in points:
			var cell: Vector2i = _cell_of(area, at)
			var kind: String = area.char_at(cell)
			var off: Vector3 = (at - area.cell_to_world(cell)).abs()
			# The edge strip belongs to the walls' feet and their stones; a body's middle never comes there.
			if kind in [WalkArea.WALL, WalkArea.LEDGE, WalkArea.RUBBLE] or maxf(off.x, off.z) > 1.0 - CrawlGround.EDGE_M:
				continue
			seen[cell] = true
			if at.y < -0.04 or at.y > 0.04:
				return "%s has ground at %.3f m in cell %s" % [id, at.y, cell]
		var blast: Array = area.blast.get("cells", [])
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				if not seen.has(cell) and cell not in blast and area.char_at(cell) not in [WalkArea.WALL, WalkArea.LEDGE, WalkArea.RUBBLE] and not CrawlGround.is_laid_floor(area, cell):
					return "%s has no ground in cell %s" % [id, cell]
	return ""


## Rooms with their own cutaway walls get floor and nothing else: no rock round them, no stones on the boards.
func test_rooms_with_own_walls_get_no_rock() -> String:
	for id: String in [MaybeShed.ID, BShift.ID, QuietHouse.ID]:
		var root: Node3D = _laid(WalkArea.get_area(id))
		var arrays: Array = _arrays(root, "CrawlGround")
		root.free()
		for at: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			if at.y > 0.04:
				return "%s has something %.2f m high on its floor" % [id, at.y]
		for tint: Color in arrays[Mesh.ARRAY_COLOR]:
			if tint.a > 0.0:
				return "%s has rock in its floor" % id
	return ""


func test_colliders_same_and_plain_look_unchanged() -> String:
	var previous := WalkAreaScene.area_id
	var problem: String = ""
	for id: String in SOME:
		WalkAreaScene.area_id = id
		var area: WalkArea = WalkArea.get_area(id)
		var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		(Engine.get_main_loop() as SceneTree).root.add_child(scene)
		var grounds: Array[Node] = scene.find_children("CrawlGround*", "MeshInstance3D", true, false)
		var tiles: int = 0
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var box: Vector3 = part.mesh.get_aabb().size if part.mesh != null else Vector3.ZERO
			if box.is_equal_approx(Vector3(WalkArea.CELL_M, 0.1, WalkArea.CELL_M)) and is_equal_approx(part.global_position.y, -0.05):
				tiles += 1
		var solid_at: Dictionary[Vector2i, bool] = {}
		for body: StaticBody3D in scene.find_children("*", "StaticBody3D", true, false):
			var shape: CollisionShape3D = body.get_node_or_null("CollisionShape3D")
			if shape == null and body.get_child_count() > 0:
				shape = body.get_child(0) as CollisionShape3D
			if shape != null and shape.shape is BoxShape3D and (shape.shape as BoxShape3D).size.y > 1.0:
				solid_at[_cell_of(area, body.global_position)] = true
		scene.free()
		var cells: int = 0
		var open: Array[Vector2i] = []
		for y: int in area.height():
			for x: int in area.width():
				var kind: String = area.char_at(Vector2i(x, y))
				cells += 0 if kind == WalkArea.WALL else 1
				var solid: bool = kind == WalkArea.RUBBLE
				for side: Vector2i in CrawlGround.AROUND if kind == WalkArea.WALL else [] as Array[Vector2i]:
					solid = solid or area.char_at(Vector2i(x, y) + side) != WalkArea.WALL
				if solid and not solid_at.has(Vector2i(x, y)):
					open.append(Vector2i(x, y))
		if CuteLook.enabled() and (grounds.size() != 1 or tiles != 0):
			problem = "%s has %d floor meshes and %d loose tiles" % [id, grounds.size(), tiles]
		elif not CuteLook.enabled() and (grounds.size() != 0 or tiles < cells):
			problem = "%s in the plain look has %d merged meshes and %d tiles for %d cells" % [id, grounds.size(), tiles, cells]
		elif not open.is_empty():
			problem = "%s has nothing solid in cell %s" % [id, open[0]]
		if problem != "":
			break
	WalkAreaScene.area_id = previous
	return problem


## What a cell's own tile showed before slice 469, from the area's data and not from CrawlGround.
func _old_color(area: WalkArea, cell: Vector2i) -> Color:
	if area.thin_air.has(cell):
		return VentLook.THIN
	if cell in area.high_cells:
		return Color(0.85, 0.5, 0.35)
	var level: int = area.level_of(cell)
	var base: Color = area.levels[level]["tint"] if level >= 0 else area.look.get("floor", area.theme.get("floor", WalkAreaScene.FLOOR_COLOR))
	return area.room_at(cell).get("floor", base)


func test_cells_keep_their_colours() -> String:
	for id: String in SOME:
		var area: WalkArea = WalkArea.get_area(id)
		var root: Node3D = _laid(area)
		var parts: Array = _arrays(root, "CrawlGround")
		root.free()
		var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var tints: PackedColorArray = parts[Mesh.ARRAY_COLOR]
		var sums: Dictionary[Vector2i, Color] = {}
		for i: int in points.size():
			var cell: Vector2i = _cell_of(area, points[i])
			var off: Vector3 = (points[i] - area.cell_to_world(cell)).abs()
			if area.char_at(cell) in [WalkArea.WALL, WalkArea.LEDGE, WalkArea.RUBBLE] or maxf(off.x, off.z) > 0.7:
				continue
			sums[cell] = sums.get(cell, Color(0, 0, 0, 0)) + Color(tints[i].r, tints[i].g, tints[i].b, 1.0)
		for cell: Vector2i in sums:
			var mean: Color = sums[cell] / sums[cell].a
			var own: Color = _old_color(area, cell)
			# Lighter or darker as the ground rolls (and by its seams), but of the same colour.
			var gain: float = (mean.r + mean.g + mean.b) / (own.r + own.g + own.b)
			var off: float = maxf(absf(mean.r - own.r * gain), maxf(absf(mean.g - own.g * gain), absf(mean.b - own.b * gain)))
			if off > 0.06 or gain < 0.5 or gain > 1.35:
				return "%s cell %s is %s, not %s" % [id, cell, mean.to_html(false), own.to_html(false)]
	return ""


func test_same_mesh_twice_and_bounded() -> String:
	for id: String in SOME:
		var area: WalkArea = WalkArea.get_area(id)
		CrawlGround._laid.clear()
		var one: Node3D = _laid(area)
		var kept: Node3D = _laid(area)
		CrawlGround._laid.clear()
		var two: Node3D = _laid(area)
		var shared: bool = (one.get_child(0) as MeshInstance3D).mesh == (kept.get_child(0) as MeshInstance3D).mesh
		var same: bool = one.get_child_count() == two.get_child_count()
		for part: Node in one.get_children():
			same = same and _arrays(one, part.name) == _arrays(two, part.name)
		one.free()
		kept.free()
		two.free()
		if not shared:
			return "%s was built again for a second visit" % id
		if not same:
			return "%s came out different the second time" % id
	for id: String in WalkArea.ids():
		_laid(WalkArea.get_area(id)).free()
	if CrawlGround._laid.size() > CrawlGround.MOST_LAID:
		return "%d areas are kept" % CrawlGround._laid.size()
	return "" if CrawlGround._skins.size() <= 16 else "%d materials are kept" % CrawlGround._skins.size()


## A cave's loose stones are round, low, and go with the blocks; the plain look has none.
func test_cave_stones_are_round() -> String:
	var rock := TunnelRock.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(rock)
	var stones: MultiMeshInstance3D = rock.get_node("Blocks").get_node_or_null("Pebbles")
	var problem: String = ""
	if not CuteLook.enabled():
		problem = "" if stones == null else "The plain look has the round stones"
	elif stones == null or stones.multimesh.instance_count == 0:
		problem = "No stones on the floor"
	elif stones.multimesh.mesh.get_aabb().size.y * TunnelRock.PEBBLES_M.max() * 1.25 > 0.2:
		problem = "The stones stand too high to walk among"
	elif (stones.multimesh.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() > 16:
		problem = "The stones have too many points"
	rock.free()
	return problem
