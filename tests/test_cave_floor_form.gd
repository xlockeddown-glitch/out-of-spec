extends RefCounted
## Crawlspaces and cave floors have real form (slice 469): one mesh of low relief to an area, over the same flat
## colliders, with the colours its cells had. The plain look keeps a box to a cell.

## The plain look's own checks, run in that look every time.
const CLASSIC_TESTS: Array[String] = ["test_plain_look_keeps_a_box_to_a_cell", "test_plain_look_has_no_round_stones"]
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


# These rooms build their own terrain. Check the surface under every cell against
# the real support, including raised ground where a flat cave floor would float.
func _own_ground(area: WalkArea, called: String) -> String:
	var previous: String = WalkAreaScene.area_id
	var arrival: Vector2i = WalkAreaScene.arrive_cell
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate()
	WalkAreaScene.area_id = area.id
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var ground := scene.find_child(called, true, false) as MeshInstance3D
	var drawn := TriangleMesh.new()
	var support := TriangleMesh.new()
	var supported: bool = false
	for part: CollisionShape3D in scene.find_children("*", "CollisionShape3D", true, false):
		if part.shape is BoxShape3D and part.get_parent().name == "Floor":
			supported = is_zero_approx(part.global_position.y + (part.shape as BoxShape3D).size.y * 0.5)
		if part.shape is ConcavePolygonShape3D and part.get_parent() is StaticBody3D:
			supported = true
			support.create_from_faces(part.global_transform * (part.shape as ConcavePolygonShape3D).get_faces())
	var laid: bool = ground != null and ground.mesh != null
	if laid:
		drawn.create_from_faces(ground.global_transform * ground.mesh.get_faces())
	scene.free()
	WalkAreaScene.area_id = previous
	WalkAreaScene.arrive_cell = arrival
	if not laid or not supported:
		return "Missing floor " + area.id
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			if area.is_solid(cell):
				continue
			var ray: Vector3 = area.cell_to_world(cell) + Vector3.UP * (0.04 if area.id == RelayHut.ID else 5.0)
			var hit: Dictionary = drawn.intersect_ray(ray, Vector3.DOWN)
			var at: float = 0.0
			if area.id != RelayHut.ID:
				var base: Dictionary = support.intersect_ray(ray, Vector3.DOWN)
				if base.is_empty():
					return "%s lacks support at %s" % [area.id, cell]
				at = base.position.y
			if hit.is_empty() or absf(hit.position.y - at) > 0.04:
				return "%s has a gap at %s" % [area.id, cell]
	return ""


func _floor_name(id: String) -> String:
	if UmbraStone.post_of(id) > 0:
		return "Ground"
	if id == WhiteWalk.ID:
		return "CrawlGroundSastrugi"
	if id == RelayHut.ID:
		return "CrawlGroundBoards"
	return "CrawlGround"


func test_ground_is_low_where_people_walk() -> String:
	for id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(id)
		var skin: String = _floor_name(id)
		if skin != "CrawlGround":
			var problem: String = _own_ground(area, skin)
			if problem != "":
				return problem
		var root: Node3D = _laid(area)
		if skin == "Ground":
			if root.get_child_count() != 0:
				root.free()
				return "Two ground builders in " + id
			root.free()
			continue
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
	for id: String in [MaybeShed.ID, BShift.ID, QuietHouse.ID, BurrowEnd.ID]:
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


## An area as the game builds it, in one look (1 cute, 0 plain). The caller frees it and puts the look back.
func _built(id: String, look: int) -> WalkAreaScene:
	CuteLook._forced = look
	WalkAreaScene.area_id = id
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	return scene


## Every solid of an area: its cell, place, size and layer, in order.
func _solids(scene: WalkAreaScene, area: WalkArea) -> Array[String]:
	var found: Array[String] = []
	for shape: CollisionShape3D in scene.find_children("*", "CollisionShape3D", true, false):
		var body := shape.get_parent() as StaticBody3D
		if body == null or shape.shape == null:
			continue
		var size: String = str((shape.shape as BoxShape3D).size.snapped(Vector3.ONE * 0.001)) if shape.shape is BoxShape3D else shape.shape.get_class()
		found.append("%s %s %s layer %d off %s" % [_cell_of(area, shape.global_position), shape.global_position.snapped(Vector3.ONE * 0.001), size, body.collision_layer, shape.disabled])
	found.sort()
	return found


## Loose floor tiles, a box to a cell, as the plain look lays them.
func _tiles(scene: WalkAreaScene) -> int:
	var tiles: int = 0
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var box: Vector3 = part.mesh.get_aabb().size if part.mesh != null else Vector3.ZERO
		if box.is_equal_approx(Vector3(WalkArea.CELL_M, 0.1, WalkArea.CELL_M)) and is_equal_approx(part.global_position.y, -0.05):
			tiles += 1
	return tiles


## The first rubble cell, or wall beside open ground, with nothing tall and solid in it. "" is none.
func _open_wall(scene: WalkAreaScene, area: WalkArea) -> String:
	var solid_at: Dictionary[Vector2i, bool] = {}
	for shape: CollisionShape3D in scene.find_children("*", "CollisionShape3D", true, false):
		if shape.get_parent() is StaticBody3D and not shape.disabled and shape.shape is BoxShape3D and (shape.shape as BoxShape3D).size.y > 1.0:
			solid_at[_cell_of(area, shape.global_position)] = true
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			var kind: String = area.char_at(cell)
			var solid: bool = kind == WalkArea.RUBBLE
			for side: Vector2i in CrawlGround.AROUND if kind == WalkArea.WALL else [] as Array[Vector2i]:
				solid = solid or area.char_at(cell + side) != WalkArea.WALL
			if solid and not solid_at.has(cell):
				return str(cell)
	return ""


func test_both_looks_have_the_same_solids() -> String:
	var look: int = CuteLook._forced
	var previous := WalkAreaScene.area_id
	var problem: String = ""
	for id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(id)
		var solids: Array = []
		for cute: int in [0, 1]:
			var scene: WalkAreaScene = _built(id, cute)
			solids.append(_solids(scene, area))
			var merged: int = scene.find_children(_floor_name(id) if _floor_name(id) != "CrawlGround" else "CrawlGround*", "MeshInstance3D", true, false).size()
			if cute == 1 and (merged != 1 or _tiles(scene) != 0):
				problem = "%s has %d floor meshes and %d loose tiles" % [id, merged, _tiles(scene)]
			var gap: String = _open_wall(scene, area)
			if gap != "":
				problem = "%s has nothing solid in cell %s" % [id, gap]
			scene.free()
		if solids[0].size() < 2 or solids[0] != solids[1]:
			var extra: Array = solids[1].filter(func(one: String) -> bool: return one not in solids[0])
			var gone: Array = solids[0].filter(func(one: String) -> bool: return one not in solids[1])
			problem = "%s has %d solids in the plain look and %d in the cute one; new %s, gone %s" % [id, solids[0].size(), solids[1].size(), extra.slice(0, 2), gone.slice(0, 2)]
		if problem != "":
			break
	WalkAreaScene.area_id = previous
	CuteLook._forced = look
	return problem


func test_plain_look_keeps_a_box_to_a_cell() -> String:
	var previous := WalkAreaScene.area_id
	var problem: String = ""
	for id: String in SOME:
		var area: WalkArea = WalkArea.get_area(id)
		var scene: WalkAreaScene = _built(id, 0)
		var merged: int = scene.find_children("Crawl*", "MeshInstance3D", true, false).size()
		var tiles: int = _tiles(scene)
		scene.free()
		var cells: int = 0
		for y: int in area.height():
			for x: int in area.width():
				cells += 0 if area.char_at(Vector2i(x, y)) == WalkArea.WALL else 1
		if merged != 0 or tiles < cells:
			problem = "%s in the plain look has %d merged meshes and %d tiles for %d cells" % [id, merged, tiles, cells]
			break
	WalkAreaScene.area_id = previous
	return problem


## The cells a merged mesh covers, from the middles of its triangles.
func _covers(scene: Node, called: String, area: WalkArea) -> Array[Vector2i]:
	var part := scene.find_child(called, true, false) as MeshInstance3D
	var cells: Array[Vector2i] = []
	if part == null:
		return cells
	var arrays: Array = (part.mesh as ArrayMesh).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i: int in range(0, index.size(), 3):
		var cell: Vector2i = _cell_of(area, (points[index[i]] + points[index[i + 1]] + points[index[i + 2]]) / 3.0)
		if cell not in cells:
			cells.append(cell)
	cells.sort()
	return cells


## Water, glowing cracks and the vent blast's grate lie on the cells that had them, and nowhere else.
func test_water_cracks_and_grate_are_where_they_belong() -> String:
	var look: int = CuteLook._forced
	var previous := WalkAreaScene.area_id
	var problem: String = ""
	var met: Dictionary[String, bool] = {}
	for id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(id)
		var wanted: Dictionary[String, Array] = {"CrawlWater": [], "CrawlCracks": [], "CrawlGrate": area.blast.get("cells", []).duplicate()}
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				var kind: String = area.char_at(cell)
				if kind == WalkArea.WALL or kind == "F" or cell in wanted.CrawlGrate:
					continue
				if kind == "~" or (kind == WalkArea.LEDGE and not area.theme.is_empty()):
					wanted.CrawlWater.append(cell)
				elif area.theme.has("cracks") and (x + y) % 3 == 0:
					wanted.CrawlCracks.append(cell)
		var scene: WalkAreaScene = _built(id, 1)
		for called: String in wanted:
			wanted[called].sort()
			var got: Array[Vector2i] = _covers(scene, called, area)
			if got != Array(wanted[called], TYPE_VECTOR2I, &"", null):
				problem = "%s: %s lies on %s, not %s" % [id, called, got, wanted[called]]
			if not got.is_empty():
				met[called] = true
		var grate := scene.find_child("CrawlGrate", true, false) as MeshInstance3D
		if grate != null:
			# The blast warns by this one material: the mesh must show the live one.
			scene._vents.phase("warn")
			var shown := grate.get_active_material(0) as StandardMaterial3D
			if shown != scene._vents.grate or shown.albedo_color != VentLook.WARN:
				problem = "%s: the grate does not show the blast's warning" % id
		scene.free()
		if problem != "":
			break
	WalkAreaScene.area_id = previous
	CuteLook._forced = look
	return problem if problem != "" or met.size() == 3 else "Only %s are in any area" % [met.keys()]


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
	return ""


## There are fewer areas than the materials' cache holds, so this asks for more under made-up names.
func test_materials_are_bounded() -> String:
	var area: WalkArea = WalkArea.get_area("mine_crawl")
	var id: String = area.id
	var problem: String = ""
	for k: int in 40:
		area.id = "made_up_%d" % k
		var skin: ShaderMaterial = CrawlGround._skin(area)
		if skin == null or CrawlGround._skin(area) != skin:
			problem = "Material %d was not kept for a second visit" % k
		elif CrawlGround._skins.size() > 16:
			problem = "%d materials are kept" % CrawlGround._skins.size()
		if problem != "":
			break
	area.id = id
	CrawlGround._skins.clear()
	return problem


func _rock() -> TunnelRock:
	var rock := TunnelRock.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(rock)
	return rock


func test_plain_look_has_no_round_stones() -> String:
	var rock: TunnelRock = _rock()
	var stones: bool = rock.get_node("Blocks").has_node("Pebbles")
	rock.free()
	return "The plain look has the round stones" if stones else ""


## A cave's loose stones are round and low.
func test_cave_stones_are_round() -> String:
	var look: int = CuteLook._forced
	CuteLook._forced = 1
	var rock: TunnelRock = _rock()
	var stones: MultiMeshInstance3D = rock.get_node("Blocks").get_node_or_null("Pebbles")
	var problem: String = ""
	if stones == null or stones.multimesh.instance_count == 0:
		problem = "No stones on the floor"
	elif stones.multimesh.mesh.get_aabb().size.y * TunnelRock.PEBBLES_M.max() * 1.25 > 0.2:
		problem = "The stones stand too high to walk among"
	elif (stones.multimesh.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() > 16:
		problem = "The stones have too many points"
	rock.free()
	CuteLook._forced = look
	return problem


## Where the stones stand now, or a problem: just one set of them, all on open floor.
func _stones_of(rock: TunnelRock, places: PackedVector3Array) -> String:
	var sets: Array[Node] = rock.find_children("*Pebbles*", "MultiMeshInstance3D", true, false)
	if sets.size() != 1:
		return "%d sets of stones" % sets.size()
	places.append_array(sets[0].get_meta(&"places"))
	if places.size() != (sets[0] as MultiMeshInstance3D).multimesh.instance_count:
		return "%d stones, %d places" % [(sets[0] as MultiMeshInstance3D).multimesh.instance_count, places.size()]
	for at: Vector3 in places:
		if TunnelRock.tile(TunnelRock.cell_of(at)) != ".":
			return "A stone stands in the rock or a hazard at %s, cell %s" % [at, TunnelRock.cell_of(at)]
	return ""


## The rebuild of a cleared rockfall takes the old stones away and lays them for the floor as it is now.
func test_cave_stones_go_with_the_blocks() -> String:
	var look: int = CuteLook._forced
	var held: Array = [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout]
	CuteLook._forced = 1
	# Added first: a new child of the root counts as a change of scene, which puts the depth back to 0.
	var rock: TunnelRock = _rock()
	var open: PackedStringArray = TunnelRock.MAP.duplicate()
	ZoneDepth.local_zone = ZoneDepth.ZONE
	ZoneDepth.local_depth = 1
	ZoneDepth.local_layout = {"grid": open}
	rock.rebuild_from_layout()
	var first := PackedVector3Array()
	var problem: String = _stones_of(rock, first)
	if problem == "":
		# Rock falls on a cell that has stones...
		var cell: Vector2i = TunnelRock.cell_of(first[floori(first.size() / 2.0)])
		var shut: PackedStringArray = open.duplicate()
		shut[cell.y] = shut[cell.y].substr(0, cell.x) + "#" + shut[cell.y].substr(cell.x + 1)
		ZoneDepth.local_layout = {"grid": shut}
		var old: Node = rock.get_node("Blocks/Pebbles")
		rock.rebuild_from_layout()
		var buried := PackedVector3Array()
		problem = _stones_of(rock, buried)
		if problem == "" and (is_instance_valid(old) or buried.size() >= first.size()):
			problem = "The stones stayed when the rock fell on them"
		# ...and is cleared away again.
		if problem == "":
			old = rock.get_node("Blocks/Pebbles")
			ZoneDepth.local_layout = {"grid": open}
			rock.rebuild_from_layout()
			var again := PackedVector3Array()
			problem = _stones_of(rock, again)
			if problem == "" and (is_instance_valid(old) or again != first):
				problem = "The opened floor has other stones than it had before the fall"
	rock.free()
	ZoneDepth.local_zone = held[0]
	ZoneDepth.local_depth = held[1]
	ZoneDepth.local_layout = held[2]
	CuteLook._forced = look
	return problem
