extends RefCounted
## Slice 640: the water of the crawls, the outer corners of their rock and the things in the elevator lobby, measured
## on the meshes the live scenes draw.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const CELL: float = WalkArea.CELL_M
const HAND_M: float = 0.1
## No rock is farther than this from the nearest cell that is not rock, m: a corner is as deep as a wall.
const OUT_M: float = 2.05
## What each place drew before the slice, [surfaces, triangles], and how much more it may.
const BEFORE: Dictionary[String, Array] = {
	"mine_crawl": [112, 52659], "aquifer_crawl": [134, 72259], "lava_crawl": [144, 80352], "ice_crawl": [148, 88626],
	"olympus_crawl": [209, 191191], "polar_crawl": [208, 142644], "valles_crawl": [127, 84454], "elevator_lobby": [156, 77100],
}
const MORE_SURFACES: int = 5
const MORE_TRIS: int = 15000


## Runs `check(scene, area)` in the open scene of each area; the farm is as it was after.
func _in(ids: Array[String], check: Callable) -> String:
	var world: RefCounted = ClaimWorld.new()
	var held: Dictionary = world._saved()
	var states: Dictionary = GameState.walk_areas
	var previous: String = WalkAreaScene.area_id
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	var why: String = ""
	for id: String in ids:
		GameState.walk_areas = {}
		WalkAreaScene.area_id = id
		var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		(Engine.get_main_loop() as SceneTree).root.add_child(scene)
		var got: Variant = check.call(scene, WalkArea.get_area(id))
		scene.free()
		why = got if got is String else "the check stopped early"
		if why != "":
			why = "%s: %s" % [id, why]
			break
	GameState.walk_areas = states
	WalkAreaScene.area_id = previous
	world._put_back(held)
	return why


func _cells(area: WalkArea, wanted: Callable) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in area.height():
		for x: int in area.width():
			if wanted.call(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


func _channels(area: WalkArea) -> Array[Vector2i]:
	return _cells(area, func(cell: Vector2i) -> bool: return area.char_at(cell) == WalkArea.LEDGE and not area.theme.is_empty())


## The areas with deep liquid.
func _wet() -> Array[String]:
	var out: Array[String] = []
	for id: String in WalkArea.ids():
		if not _channels(WalkArea.get_area(id)).is_empty():
			out.append(id)
	return out


func _mesh(scene: Node, called: String) -> MeshInstance3D:
	return scene.find_child(called, true, false) as MeshInstance3D


## A mesh's points and three numbers to a triangle, with or without an index.
func _parts(mesh: Mesh, surface: int = 0) -> Array:
	var parts: Array = mesh.surface_get_arrays(surface)
	if parts[Mesh.ARRAY_INDEX] == null or (parts[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		parts[Mesh.ARRAY_INDEX] = PackedInt32Array(range((parts[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
	return parts


## How far a place is from a cell's square, m.
func _off(area: WalkArea, cell: Vector2i, at: Vector3) -> float:
	var off: Vector3 = (at - area.cell_to_world(cell)).abs()
	return Vector2(maxf(0.0, off.x - CELL * 0.5), maxf(0.0, off.z - CELL * 0.5)).length()


func _off_any(area: WalkArea, cells: Array[Vector2i], at: Vector3) -> float:
	var least: float = INF
	for cell: Vector2i in cells:
		least = minf(least, _off(area, cell, at))
	return least


## True where a place touches some of the cells and is inside none.
func _on_rim(area: WalkArea, cells: Array[Vector2i], at: Vector3) -> bool:
	for cell: Vector2i in cells:
		var off: Vector3 = (at - area.cell_to_world(cell)).abs()
		if maxf(off.x, off.z) < CELL * 0.5 - 0.01:
			return false
	return true


## The heights of a crawl's rock mesh by grid point: x and z in steps from the area's corner. The stones on it are off
## the grid, so the lowest point at a spot is the ground's own.
func _ground(scene: Node, area: WalkArea) -> Dictionary[Vector2i, float]:
	var out: Dictionary[Vector2i, float] = {}
	var corner: Vector3 = area.cell_to_world(Vector2i.ZERO) - Vector3(1, 0, 1)
	for at: Vector3 in _parts(_mesh(scene, "CrawlGround").mesh)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		var spot := Vector2((at.x - corner.x) / CrawlGround.STEP, (at.z - corner.z) / CrawlGround.STEP)
		var key := Vector2i(spot.round())
		if spot.distance_to(Vector2(key)) < 0.004:
			out[key] = minf(out.get(key, INF), at.y)
	return out


# --- The channels ----------------------------------------------------------------------

func test_channel_water_covers_its_cells_below_the_floor() -> String:
	var ids: Array[String] = _wet()
	if not "aquifer_crawl" in ids:
		return "Only %s have deep water." % [ids]
	return _in(ids, func(scene: WalkAreaScene, area: WalkArea) -> String:
		var cells: Array[Vector2i] = _channels(area)
		var parts: Array = _parts(_mesh(scene, "CrawlWater").mesh)
		var verts: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = parts[Mesh.ARRAY_INDEX]
		var ground: Dictionary[Vector2i, float] = _ground(scene, area)
		var covered: Dictionary[Vector2i, float] = {}
		for i: int in range(0, index.size(), 3):
			var a: Vector3 = verts[index[i]]
			var b: Vector3 = verts[index[i + 1]]
			var c: Vector3 = verts[index[i + 2]]
			var cell: Vector2i = area.world_to_cell((a + b + c) / 3.0)
			if not cell in cells:
				if area.char_at(cell) != "~":
					return "water lies on %s, a dry cell" % cell
				continue
			covered[cell] = covered.get(cell, 0.0) + (b - a).cross(c - a).length() * 0.5
			for at: Vector3 in [a, b, c]:
				if _off_any(area, cells, at) > HAND_M:
					return "water runs %.2f m out of the channel at %s" % [_off_any(area, cells, at), at]
				# The floor beside it, at the nearest dry cell's own grid points.
				if at.y > -0.08:
					return "the channel's water stands at %.2f m at %s, not below the floor" % [at.y, at]
		for cell: Vector2i in cells:
			if absf(covered.get(cell, 0.0) - CELL * CELL) > 0.05:
				return "%.2f of 4 square meters of channel %s have water" % [covered.get(cell, 0.0), cell]
			var middle: float = ground.get(cell * CrawlGround.SIDES + Vector2i.ONE * CrawlGround.SIDES / 2, INF)
			if middle > CrawlWater.CHANNEL_M - 0.3:
				return "the ground at %.2f m fills channel %s" % [middle, cell]
			for side: Vector2i in CrawlGround.AROUND.slice(0, 4):
				if cell + side in cells or area.char_at(cell + side) == WalkArea.WALL or not ground.has((cell + side) * CrawlGround.SIDES + Vector2i.ONE * 3):
					continue
				# One step in from the rim, on the dry side.
				for k: int in range(1, CrawlGround.SIDES):
					var spot: Vector2i = cell * CrawlGround.SIDES + Vector2i(k if side.x == 0 else -1 if side.x < 0 else CrawlGround.SIDES + 1, k if side.y == 0 else -1 if side.y < 0 else CrawlGround.SIDES + 1)
					if ground.get(spot, INF) < CrawlWater.CHANNEL_M + 0.05:
						return "the floor at %s lies at %.2f m, no higher than the water beside it" % [cell + side, ground[spot]]
		return "")


## How far in from each point of the channels' straight sides the bank goes under the water, and where the water turns
## deep: [the bank's, the water's], m.
func _shores(scene: WalkAreaScene, area: WalkArea) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	var cells: Array[Vector2i] = _channels(area)
	var ground: Dictionary[Vector2i, float] = _ground(scene, area)
	var deep: Dictionary[Vector2i, float] = {}
	var corner: Vector3 = area.cell_to_world(Vector2i.ZERO) - Vector3(1, 0, 1)
	var parts: Array = _parts(_mesh(scene, "CrawlWater").mesh)
	for k: int in (parts[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var at: Vector3 = parts[Mesh.ARRAY_VERTEX][k]
		if at.y < 0.0:
			deep[Vector2i(roundi((at.x - corner.x) / CrawlWater.STEP), roundi((at.z - corner.z) / CrawlWater.STEP))] = (parts[Mesh.ARRAY_COLOR][k] as Color).r
	for cell: Vector2i in cells:
		for side: Vector2i in CrawlGround.AROUND.slice(0, 4):
			var along := Vector2i(absi(side.y), absi(side.x))
			# A straight side, dry all along, with water all along: no corner bends the line.
			if cell + side in cells or not cell + along in cells or not cell - along in cells or cell + side + along in cells or cell + side - along in cells:
				continue
			for which: int in 2:
				var sides: int = CrawlGround.SIDES if which == 0 else CrawlWater.SIDES
				var field: Dictionary[Vector2i, float] = ground if which == 0 else deep
				var level: float = CrawlWater.CHANNEL_M if which == 0 else 0.5
				@warning_ignore("integer_division")
				for k: int in sides:
					var rim: Vector2i = cell * sides + along * k + (Vector2i(maxi(side.x, 0), maxi(side.y, 0)) * sides)
					var last: float = field.get(rim, INF)
					for step: int in range(1, sides / 2 + 1):
						var here: float = field.get(rim - side * step, INF)
						if (last - level) * (here - level) <= 0.0 and last != here:
							out[which].append((step - 1 + (level - last) / (here - last)) * CELL / sides)
							break
						last = here
	return out


func test_no_bank_is_a_straight_line() -> String:
	var measured: Array[int] = [0]
	var why: String = _in(_wet(), func(scene: WalkAreaScene, area: WalkArea) -> String:
		var shores: Array[PackedFloat32Array] = _shores(scene, area)
		for which: int in 2:
			var line: PackedFloat32Array = shores[which]
			if line.size() < 12:
				continue
			measured[0] += 1
			line.sort()
			var wide: float = line[line.size() * 9 / 10] - line[line.size() / 10]
			if wide < 0.1:
				return "%s keeps within %.2f m of one line" % [["the bank", "the deep water's edge"][which], wide]
		return "")
	return why if why != "" or measured[0] >= 2 else "Only %d edges were long enough to measure." % measured[0]


# --- The flood -------------------------------------------------------------------------

func test_the_flood_is_there_shut_and_gone_when_drained() -> String:
	return _in(["aquifer_crawl"], func(scene: WalkAreaScene, area: WalkArea) -> String:
		var cells: Array[Vector2i] = _cells(area, func(cell: Vector2i) -> bool: return area.char_at(cell) == "F")
		var dry: Array[Vector2i] = _cells(area, func(cell: Vector2i) -> bool: return not area.char_at(cell) in ["F", WalkArea.WALL])
		if cells.is_empty() or scene.flood_bodies.size() != cells.size():
			return "%d floods on %d cells" % [scene.flood_bodies.size(), cells.size()]
		var shows := func(shown: bool) -> String:
			var met: Array[Vector2i] = []
			for body: StaticBody3D in scene.flood_bodies:
				var water := body.get_node_or_null("FloodWater") as MeshInstance3D
				if water == null or water.mesh == null:
					return "a flood has no water"
				if water.is_visible_in_tree() != shown or (body.collision_layer != 0) != shown:
					return "a flood at %s is %s" % [body.position, "gone while shut" if shown else "still there when drained"]
				var parts: Array = _parts(water.mesh)
				var here: Vector2i = area.world_to_cell(water.global_position)
				met.append(here)
				var box: AABB = water.mesh.get_aabb()
				if box.size.x < CELL - 0.01 or box.size.z < CELL - 0.01:
					return "the water at %s is only %s" % [here, box.size]
				var most: float = 0.0
				for k: int in (parts[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
					var at: Vector3 = water.global_transform * (parts[Mesh.ARRAY_VERTEX][k] as Vector3)
					if at.y < 0.06 or at.y > 0.3:
						return "the flood stands %.2f m high" % at.y
					var off: float = _off_any(area, cells, at)
					if off > CrawlWater.UNDER_M + 0.01 or (off > 0.01 and _off_any(area, dry, at) < 0.001 and not _on_rim(area, dry, at)):
						return "the flood runs %.2f m out at %s" % [off, at]
					most = maxf(most, (parts[Mesh.ARRAY_COLOR][k] as Color).a)
				if most < 0.9:
					return "the flood at %s cannot be seen" % here
			met.sort()
			var all: Array[Vector2i] = cells.duplicate()
			all.sort()
			return "" if met == all else "the floods lie on %s" % [met]
		var why: String = shows.call(true)
		if why != "":
			return why
		# The way a walker does it: the lever first, then a wrong turn, then the right two.
		if GameState.pull_walk_lever(area.id, "sluice_lever", "player_1") != "":
			return "the lever does not move"
		if GameState.use_walk_piece(area.id, "outlet", "", "player_1") == "":
			return "the outlet opens before the inlet"
		scene.refresh()
		why = shows.call(true)
		if why != "":
			return why
		for valve: String in ["inlet", "outlet"]:
			var said: String = GameState.use_walk_piece(area.id, valve, "", "player_1")
			if said != "":
				return "%s: %s" % [valve, said]
		scene.refresh()
		return shows.call(false))


# --- The rock's corners ----------------------------------------------------------------

func _rock_crawls() -> Array[String]:
	var out: Array[String] = []
	for id: String in WalkArea.ids():
		if id.ends_with("_crawl"):
			out.append(id)
	return out


## The sides and corners at which a cell of rock meets the floor.
func _turns(area: WalkArea, cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for side: Vector2i in CrawlGround.AROUND:
		if area.char_at(cell + side) != WalkArea.WALL:
			out.append(side)
	return out


func test_no_corner_of_the_rock_runs_out_or_gapes() -> String:
	var corners: Array[int] = [0]
	var why: String = _in(_rock_crawls(), func(scene: WalkAreaScene, area: WalkArea) -> String:
		var open: Array[Vector2i] = _cells(area, func(cell: Vector2i) -> bool: return area.char_at(cell) != WalkArea.WALL)
		var parts: Array = _parts(_mesh(scene, "CrawlGround").mesh)
		var verts: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = parts[Mesh.ARRAY_INDEX]
		for at: Vector3 in verts:
			var here: Vector2i = area.world_to_cell(at)
			if here in open:
				continue
			var near: Array[Vector2i] = []
			for x: int in range(-2, 3):
				for y: int in range(-2, 3):
					if here + Vector2i(x, y) in open:
						near.append(here + Vector2i(x, y))
			# Past a corner the way out is measured straight from the floor's corner, past a side straight out from it.
			var least: float = INF
			for cell: Vector2i in near:
				var off: Vector3 = (at - area.cell_to_world(cell)).abs() - Vector3.ONE * CELL * 0.5
				least = minf(least, _off(area, cell, at) if _turns(area, here).size() == 1 else maxf(off.x, off.z))
			if least > OUT_M:
				return "rock at %s stands %.2f m out from the floor" % [at, least]
		# Triangles by cell, for the look down on each corner.
		var over: Dictionary[Vector2i, PackedInt32Array] = {}
		for i: int in range(0, index.size(), 3):
			var middle: Vector3 = (verts[index[i]] + verts[index[i + 1]] + verts[index[i + 2]]) / 3.0
			over.get_or_add(area.world_to_cell(middle), PackedInt32Array()).append(i)
		for cell: Vector2i in _cells(area, func(one: Vector2i) -> bool: return not one in open):
			var turns: Array[Vector2i] = _turns(area, cell)
			if turns.size() != 1 or turns[0].x == 0 or turns[0].y == 0 or not over.has(cell):
				continue
			corners[0] += 1
			var hub: Vector3 = area.cell_to_world(cell) + Vector3(turns[0].x, 0, turns[0].y)
			for turn: int in 9:
				var way := Vector3(-turns[0].x * cos(PI * (turn + 0.5) / 18.0), 0, -turns[0].y * sin(PI * (turn + 0.5) / 18.0))
				var lowest: float = INF
				for step: int in range(1, 7):
					var at: Vector3 = hub + way * step * 0.2
					var top: float = -INF
					for i: int in over[cell]:
						var hit: Variant = Geometry3D.ray_intersects_triangle(at + Vector3.UP * 9.0, Vector3.DOWN, verts[index[i]], verts[index[i + 1]], verts[index[i + 2]])
						if hit != null:
							top = maxf(top, (hit as Vector3).y)
					if top == -INF:
						return "the rock's corner %s is open %.1f m out, at %s" % [cell, step * 0.2, at]
				for i: int in over[cell]:
					for k: int in 3:
						var foot: Vector3 = verts[index[i + k]]
						var off := Vector3(foot.x - hub.x, 0, foot.z - hub.z)
						if off.length() > 1.2 and off.normalized().dot(way) > 0.93:
							lowest = minf(lowest, foot.y)
				if lowest > -0.1:
					return "the foot of corner %s hangs at %.2f m" % [cell, lowest]
		return "")
	return why if why != "" or corners[0] >= 20 else "Only %d corners were met." % corners[0]


# --- The lobby -------------------------------------------------------------------------

func test_the_lobbys_things_leave_the_floor_and_the_clicks_free() -> String:
	return _in([ElevatorRooms.LOBBY_ID], func(scene: WalkAreaScene, area: WalkArea) -> String:
		var room := Vector2(area.width() - 2, area.height() - 2)  # Half of the floor is as many meters as it has cells.
		var clicks: Array[AABB] = []
		for part: CollisionShape3D in scene.find_children("*", "CollisionShape3D", true, false):
			var body := part.get_parent() as CollisionObject3D
			if body != null and body.input_ray_pickable and part.shape is BoxShape3D and not body.name.begins_with("Wall") and not body.name.begins_with("Floor"):
				var size: Vector3 = (part.shape as BoxShape3D).size
				if size.x < 4.0:
					clicks.append(part.global_transform * AABB(-size * 0.5, size))
		if clicks.size() < 4:
			return "only %d things to click" % clicks.size()
		var to_camera: Vector3 = scene.get_viewport().get_camera_3d().global_basis.z if scene.get_viewport().get_camera_3d() != null else Vector3(1, 1, 1).normalized()
		for called: String in ["LobbyJoinery", "LobbyThings"]:
			var shown: MeshInstance3D = _mesh(scene, called)
			if shown == null or not shown.is_visible_in_tree():
				return "there is no %s" % called
			if not shown.find_children("*", "CollisionObject3D", true, false).is_empty():
				return "%s has a body" % called
			for surface: int in shown.mesh.get_surface_count():
				var parts: Array = _parts(shown.mesh, surface)
				var verts: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
				var index: PackedInt32Array = parts[Mesh.ARRAY_INDEX]
				for k: int in verts.size():
					var at: Vector3 = shown.global_transform * verts[k]
					verts[k] = at
					# A foot steps over 6 cm. All that is higher hangs on a wall, and nobody's middle comes this near one.
					var out: float = minf(room.x - absf(at.x), room.y - absf(at.z))
					if at.y > 0.06 and out > 0.4:
						return "%s stands %.2f m out in the room at %s" % [called, out, at]
				for box: AABB in clicks:
					var middle: Vector3 = box.get_center()
					for i: int in range(0, index.size(), 3):
						if Geometry3D.segment_intersects_triangle(middle + to_camera * 12.0, middle, verts[index[i]], verts[index[i + 1]], verts[index[i + 2]]) != null:
							return "%s stands before the click box at %s" % [called, middle]
		return "")


# --- All of it -------------------------------------------------------------------------

## How a mesh is broken: a number that is none, a normal that has no length, or faces turned from their own light.
func _broken(mesh: Mesh) -> String:
	for surface: int in mesh.get_surface_count():
		var parts: Array = _parts(mesh, surface)
		var verts: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = parts[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = parts[Mesh.ARRAY_INDEX]
		for k: int in verts.size():
			if not verts[k].is_finite() or not normals[k].is_finite() or absf(normals[k].length() - 1.0) > 0.02:
				return "point %d is %s with normal %s" % [k, verts[k], normals[k]]
		if parts[Mesh.ARRAY_COLOR] != null:
			for tint: Color in parts[Mesh.ARRAY_COLOR] as PackedColorArray:
				if is_nan(tint.r + tint.g + tint.b + tint.a):
					return "a tint is no number"
		var away: int = 0
		var seen: int = 0
		for i: int in range(0, index.size(), 3):
			var a: Vector3 = verts[index[i]]
			# Clockwise is the front.
			var face: Vector3 = (verts[index[i + 2]] - a).cross(verts[index[i + 1]] - a)
			if face.length() < 0.00001:
				continue
			seen += 1
			if face.normalized().dot((normals[index[i]] + normals[index[i + 1]] + normals[index[i + 2]]).normalized()) < -0.1:
				away += 1
		if away > seen / 200:
			return "%d of %d faces are turned away" % [away, seen]
	return ""


func test_every_new_mesh_is_whole_and_faces_out() -> String:
	var ids: Array[String] = _rock_crawls()
	ids.append(ElevatorRooms.LOBBY_ID)
	return _in(ids, func(scene: WalkAreaScene, _area: WalkArea) -> String:
		var met: int = 0
		for called: String in ["CrawlGround", "CrawlWater", "FloodWater", "LobbyJoinery", "LobbyThings"]:
			var shown: MeshInstance3D = _mesh(scene, called)
			if shown == null:
				continue
			met += 1
			var why: String = _broken(shown.mesh)
			if why != "":
				return "%s: %s" % [called, why]
		return "" if met > 0 else "nothing to look at")


func test_no_place_costs_more_than_it_may() -> String:
	var ids: Array[String] = []
	ids.assign(BEFORE.keys())
	return _in(ids, func(scene: WalkAreaScene, area: WalkArea) -> String:
		var surfaces: int = 0
		var tris: int = 0
		for shown: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if shown.mesh != null:
				surfaces += shown.mesh.get_surface_count()
				tris += shown.mesh.get_faces().size() / 3
		var was: Array = BEFORE[area.id]
		if surfaces > int(was[0]) + MORE_SURFACES or tris > int(was[1]) + MORE_TRIS:
			return "%d surfaces and %d triangles, from %d and %d" % [surfaces, tris, was[0], was[1]]
		return "")
