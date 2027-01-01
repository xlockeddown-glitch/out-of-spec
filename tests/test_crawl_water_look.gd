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
## The drip bowl of slice 930 came later and is counted by itself. test_drip_marbles limits its triangles.
const BOWL_SURFACES: int = 5
## Wet grit piles have their own cap, leaving the room budget in place.
const SIEVE_PILE_TRIS: int = 1800
## Somebody may be there to talk to (slice 1054): one person, with a cap of their own.
const PERSON_SURFACES: int = 35
const PERSON_TRIS: int = 32000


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


## A mesh's triangles by the cell their middle is in.
func _by_cell(area: WalkArea, verts: PackedVector3Array, index: PackedInt32Array) -> Dictionary[Vector2i, PackedInt32Array]:
	var out: Dictionary[Vector2i, PackedInt32Array] = {}
	for i: int in range(0, index.size(), 3):
		out.get_or_add(area.world_to_cell((verts[index[i]] + verts[index[i + 1]] + verts[index[i + 2]]) / 3.0), PackedInt32Array()).append(i)
	return out


## The highest point of some triangles over or under a place, -INF where none is.
func _height(verts: PackedVector3Array, index: PackedInt32Array, tris: PackedInt32Array, at: Vector3) -> float:
	var top: float = -INF
	for i: int in tris:
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(at.x, 9.0, at.z), Vector3.DOWN, verts[index[i]], verts[index[i + 1]], verts[index[i + 2]])
		if hit != null:
			top = maxf(top, (hit as Vector3).y)
	return top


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
				if cell + side in cells or area.char_at(cell + side) == WalkArea.WALL:
					continue
				if not ground.has((cell + side) * CrawlGround.SIDES + Vector2i.ONE * 3):
					# Boards and plates have their own shapes. Bare rock has this point.
					if CrawlGround.is_laid_floor(area, cell + side):
						continue
					return "there is no floor at %s, beside a channel" % (cell + side)
				# One step in from the rim, on the dry side.
				for k: int in range(1, CrawlGround.SIDES):
					# The floor lies at most 0.036 m under the flat one a foot stands on.
					var spot: Vector2i = cell * CrawlGround.SIDES + Vector2i(k if side.x == 0 else -1 if side.x < 0 else CrawlGround.SIDES + 1, k if side.y == 0 else -1 if side.y < 0 else CrawlGround.SIDES + 1)
					if ground.get(spot, INF) < CrawlWater.CHANNEL_M + 0.05:
						return "the floor at %s lies at %.2f m, no higher than the water beside it" % [cell + side, ground[spot]]
					if not ground.has(spot):
						return "the floor at %s has a hole at its bank" % (cell + side)
					if ground[spot] < -0.041:
						return "the floor at %s sags to %.3f m at its bank" % [cell + side, ground[spot]]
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


## Beside a wall the flood goes on under the rock's foot, and it never comes out over that rock: a spur of one cell has
## slopes on both sides.
func test_the_flood_stays_under_the_rock_it_stands_against() -> String:
	return _in(["aquifer_crawl"], func(scene: WalkAreaScene, area: WalkArea) -> String:
		var cells: Array[Vector2i] = _cells(area, func(cell: Vector2i) -> bool: return area.char_at(cell) == "F")
		var parts: Array = _parts(_mesh(scene, "CrawlGround").mesh)
		var verts: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = parts[Mesh.ARRAY_INDEX]
		var over: Dictionary[Vector2i, PackedInt32Array] = _by_cell(area, verts, index)
		for body: StaticBody3D in scene.flood_bodies:
			var water := body.get_node("FloodWater") as MeshInstance3D
			var here: Vector2i = area.world_to_cell(water.global_position)
			var walls: int = 0
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				walls += 1 if area.char_at(here + side) == WalkArea.WALL else 0
			var under: int = 0
			for point: Vector3 in _parts(water.mesh)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				var at: Vector3 = water.global_transform * point
				var off: float = _off_any(area, cells, at)
				if off < 0.01:
					continue
				if off > 0.41:
					return "the flood runs %.2f m under the rock at %s" % [off, at]
				var rock: float = _height(verts, index, over.get(area.world_to_cell(at), PackedInt32Array()), at)
				if rock < at.y:
					return "the flood lies %.3f m over the rock at %s" % [at.y - rock, at]
				under += 1 if off > 0.38 else 0
			# The middle meter of a side, 7 points of it.
			if walls == 0 or under < walls * 7:
				return "only %d points of the flood %s go under its %d walls" % [under, here, walls]
		return "")


## The shader draws all of a sheet whose vertex alpha is over 0.32, and nothing of it under 0.22.
const SEEN: float = 0.33


func test_a_flood_is_seen_right_up_to_its_barrier() -> String:
	var ids: Array[String] = []
	for id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(id)
		if not _cells(area, func(cell: Vector2i) -> bool: return area.char_at(cell) == "F").is_empty():
			ids.append(id)
	if not "aquifer_crawl" in ids:
		return "Only %s have a flood." % [ids]
	return _in(ids, func(scene: WalkAreaScene, area: WalkArea) -> String:
		var pale: int = 0
		var clear: int = 0
		for body: StaticBody3D in scene.flood_bodies:
			var barrier := body.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
			var size: Vector3 = (barrier.shape as BoxShape3D).size
			var water := body.get_node("FloodWater") as MeshInstance3D
			var parts: Array = _parts(water.mesh)
			# As they lie to the barrier, wherever the game has put the two.
			var verts: PackedVector3Array = barrier.global_transform.affine_inverse() * water.global_transform * (parts[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var before: Array[int] = [pale, clear]
			var tints: PackedColorArray = parts[Mesh.ARRAY_COLOR]
			var index: PackedInt32Array = parts[Mesh.ARRAY_INDEX]
			# Points all over the barrier, and a finger's width inside its four sides and corners.
			for x: int in 21:
				for z: int in 21:
					var at := Vector2((x / 10.0 - 1.0) * (size.x * 0.5 - 0.005), (z / 10.0 - 1.0) * (size.z * 0.5 - 0.005))
					var met: float = -1.0
					for i: int in range(0, index.size(), 3):
						var a: Vector3 = verts[index[i]]
						var b: Vector3 = verts[index[i + 1]]
						var c: Vector3 = verts[index[i + 2]]
						var part: Vector3 = Geometry3D.get_triangle_barycentric_coords(Vector3(at.x, 0, at.y), Vector3(a.x, 0, a.z), Vector3(b.x, 0, b.z), Vector3(c.x, 0, c.z))
						if part.x > -0.001 and part.y > -0.001 and part.z > -0.001:
							met = tints[index[i]].a * part.x + tints[index[i + 1]].a * part.y + tints[index[i + 2]].a * part.z
							break
					if met < SEEN:
						return "the flood %s stops a walker at %s, where its water has alpha %.2f" % [area.world_to_cell(body.global_position), at, met]
					pale += 1 if met < 0.5 else 0
					clear += 1 if met > 0.9 else 0
			if pale - before[0] < 30 or clear - before[1] < 60:
				return "%d places of the flood %s have foam and %d open water" % [pale - before[0], area.world_to_cell(body.global_position), clear - before[1]]
		# Foam along the rim, open water inside: no tile of one color.
		if pale < 60 or clear < 120:
			return "%d places have foam and %d open water" % [pale, clear]
		return "")


func test_a_pool_still_thins_out_inside_its_cells() -> String:
	return _in(["aquifer_crawl"], func(scene: WalkAreaScene, area: WalkArea) -> String:
		var pools: Array[Vector2i] = _cells(area, func(cell: Vector2i) -> bool: return area.char_at(cell) == "~")
		var parts: Array = _parts(_mesh(scene, "CrawlWater").mesh)
		var rim: int = 0
		for k: int in (parts[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			var at: Vector3 = parts[Mesh.ARRAY_VERTEX][k]
			if at.y < 0.0:
				continue
			for side: Vector2i in CrawlGround.AROUND.slice(0, 4):
				# Just past the point: dry floor.
				var past: Vector2i = area.world_to_cell(at + Vector3(side.x, 0, side.y) * 0.02)
				if not past in pools and area.char_at(past) != WalkArea.WALL and _off_any(area, pools, at) < 0.001:
					rim += 1
					if (parts[Mesh.ARRAY_COLOR][k] as Color).a > 0.2:
						return "a pool ends in a cut line at %s" % at
		return "" if rim >= 20 else "only %d points on the pools' rims" % rim)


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
				# Nor does it come in over the floor. Only rubble lies there.
				var room: Vector3 = Vector3.ONE * CELL * 0.5 - (at - area.cell_to_world(here)).abs()
				if at.y > 0.15 and minf(room.x, room.z) > 0.3 and area.char_at(here) != WalkArea.RUBBLE:
					return "rock stands %.2f m high in the open cell %s, at %s" % [at.y, here, at]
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
			if turns.size() != 1 or turns[0].x == 0 or turns[0].y == 0:
				continue
			if not over.has(cell):
				return "corner %s has no rock" % cell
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
			if body != null and body.input_ray_pickable and part.shape is BoxShape3D:
				var size: Vector3 = (part.shape as BoxShape3D).size
				if size.x < CELL - 0.1:  # A wall fills its cell.
					clicks.append(part.global_transform * AABB(-size * 0.5, size))
		if clicks.size() < 4:
			return "only %d things to click" % clicks.size()
		for called: String in ["LobbyJoinery", "LobbyThings"]:
			var shown: MeshInstance3D = _mesh(scene, called)
			if shown == null or not shown.is_visible_in_tree():
				return "there is no %s" % called
			if not shown.find_children("*", "CollisionObject3D", true, false).is_empty():
				return "%s has a body" % called
			for surface: int in shown.mesh.get_surface_count():
				var parts: Array = _parts(shown.mesh, surface)
				for k: int in (parts[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
					var at: Vector3 = shown.global_transform * (parts[Mesh.ARRAY_VERTEX][k] as Vector3)
					# A foot steps over 6 cm. All that is higher hangs on a wall, and nobody's middle comes this near one.
					var out: float = minf(room.x - absf(at.x), room.y - absf(at.z))
					if at.y > 0.06 and out > 0.4:
						return "%s stands %.2f m out in the room at %s" % [called, out, at]
					# Paneling runs on behind a door; a bench or a coat does not share its place.
					for box: AABB in clicks:
						if called == "LobbyThings" and box.grow(0.21).has_point(at):
							return "%s stands in the click box at %s" % [called, box.get_center()]
					# The boards' backs are left out, so none looks to its wall. Where the walls meet, one's end looks at the other.
					var off := Vector2(room.x + at.x, room.y + at.z)
					if called == "LobbyJoinery" and at.y > 0.06 and maxf(off.x, off.y) > 0.1:
						var normal: Vector3 = parts[Mesh.ARRAY_NORMAL][k]
						if (normal.z if off.y < off.x else normal.x) < -0.5:
							return "%s has a face to the wall at %s" % [called, at]
		return "")


func test_no_two_boards_of_the_lobby_end_in_one_plane() -> String:
	return _in([ElevatorRooms.LOBBY_ID], func(scene: WalkAreaScene, _area: WalkArea) -> String:
		var parts: Array = _parts(_mesh(scene, "LobbyJoinery").mesh)
		var verts: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = parts[Mesh.ARRAY_NORMAL]
		# The upright faces, four corners each as two triangles: [the way it looks, where it lies, its box].
		var faces: Array[Array] = []
		for i: int in range(0, verts.size(), 6):
			var axis: int = 0 if absf(normals[i].x) > 0.99 else 2 if absf(normals[i].z) > 0.99 else -1
			if axis < 0:
				continue
			var low := Vector2(INF, INF)
			var high := Vector2(-INF, -INF)
			for k: int in 6:
				var flat := Vector2(verts[i + k][2 - axis], verts[i + k].y)
				low = low.min(flat)
				high = high.max(flat)
			faces.append([axis, signf(normals[i][axis]), verts[i][axis], Rect2(low, high - low)])
		# What lies on the runner: its squares, and the pattern over them, never at the runner's own height.
		var flats: Array[Array] = []
		for i: int in range(0, verts.size(), 6):
			if normals[i].y < 0.9 or minf(9.0 - absf(verts[i].x), 4.0 - absf(verts[i].z)) < 0.4:
				continue
			var low := Vector2(INF, INF)
			var high := Vector2(-INF, -INF)
			for k: int in 6:
				low = low.min(Vector2(verts[i + k].x, verts[i + k].z))
				high = high.max(Vector2(verts[i + k].x, verts[i + k].z))
			flats.append([i, Rect2(low, high - low)])
		var laid: int = 0
		for one: Array in flats:
			for other: Array in flats:
				if int(one[0]) <= int(other[0]) or not (one[1] as Rect2).grow(-0.002).intersects(other[1] as Rect2):
					continue
				# The middle of each half of the later one, over or under the other.
				for tri: int in [0, 3]:
					var at: Vector3 = (verts[int(one[0]) + tri] + verts[int(one[0]) + tri + 1] + verts[int(one[0]) + tri + 2]) / 3.0
					for half: int in [0, 3]:
						var i: int = int(other[0]) + half
						var hit: Variant = Geometry3D.ray_intersects_triangle(at + Vector3.UP, Vector3.DOWN, verts[i], verts[i + 1], verts[i + 2])
						if hit == null:
							continue
						laid += 1
						if absf(at.y - (hit as Vector3).y) < 0.003:
							return "two pieces of the runner share one height at %s" % at
		if laid < 40:
			return "only %d places of the runner's pattern were met" % laid
		if faces.size() < 60:
			return "only %d upright faces" % faces.size()
		for a: int in faces.size():
			for b: int in a:
				if faces[a][0] == faces[b][0] and faces[a][1] == faces[b][1] and absf(faces[a][2] - faces[b][2]) < 0.003:
					var both: Rect2 = (faces[a][3] as Rect2).intersection(faces[b][3])
					if both.size.x > 0.002 and both.size.y > 0.002:
						return "two boards share the plane %s = %.3f at %s" % ["x" if faces[a][0] == 0 else "z", faces[a][2], both]
		return "")


func test_the_runner_lies_on_the_lobbys_floor() -> String:
	return _in([ElevatorRooms.LOBBY_ID], func(scene: WalkAreaScene, area: WalkArea) -> String:
		var floor_parts: Array = _parts(_mesh(scene, "CrawlGround").mesh)
		var ground: PackedVector3Array = floor_parts[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = floor_parts[Mesh.ARRAY_INDEX]
		var over: Dictionary[Vector2i, PackedInt32Array] = {}
		for i: int in range(0, index.size(), 3):
			over.get_or_add(area.world_to_cell((ground[index[i]] + ground[index[i + 1]] + ground[index[i + 2]]) / 3.0), PackedInt32Array()).append(i)
		var parts: Array = _parts(_mesh(scene, "LobbyJoinery").mesh)
		var verts: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var met: int = 0
		for i: int in range(0, verts.size(), 3):
			var at: Vector3 = (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
			if (parts[Mesh.ARRAY_NORMAL][i] as Vector3).y < 0.9 or minf(9.0 - absf(at.x), 4.0 - absf(at.z)) < 0.4:
				continue
			if at.y > 0.08:
				return "the runner hangs at %.2f m at %s" % [at.y, at]
			if _height(ground, index, over.get(area.world_to_cell(at), PackedInt32Array()), at) == -INF:
				return "there is no floor under the runner at %s" % at
			if at.y - _height(ground, index, over[area.world_to_cell(at)], at) > 0.07:
				return "the runner at %s hangs %.3f m over the floor" % [at, at.y - _height(ground, index, over[area.world_to_cell(at)], at)]
			for k: int in over.get(area.world_to_cell(at), PackedInt32Array()):
				var hit: Variant = Geometry3D.ray_intersects_triangle(at + Vector3.UP, Vector3.DOWN, ground[index[k]], ground[index[k + 1]], ground[index[k + 2]])
				if hit != null:
					met += 1
					if at.y - (hit as Vector3).y < 0.005:
						return "the runner at %s lies only %.4f m over the floor" % [at, at.y - (hit as Vector3).y]
		return "" if met > 1200 else "only %d places of the runner were met" % met)


## The rooms that are cut in rock and are no crawl, as they were before the slice: how many points their rock and floor
## have, and the sums of how far each lies from the middle and how high. Ledges and beams rest on that rock.
const ROOMS: Dictionary[String, Array] = {
	"airing_cupboard": [8663, 74081.1, 5018.7, 53767.5], "deep_lockers": [6739, 47524.9, 1340.2, 34442.3],
	"lower_gallery": [11256, 105418.8, 4068.1, 72080.7], "number_nought": [8383, 71875.1, 4046.4, 46397.2],
	"relay_hut": [1528, 5593.8, 583.7, 3857.4], "singing_cave": [8821, 76726.9, 4275.1, 55202.5],
	"white_walk": [14161, 138974.7, 1880.6, 138625.0], "winter_garden": [6377, 42426.1, 2849.6, 36400.0],
	"maybe_yard": [9418, 83520.5, 2464.6, 58691.6],
}


func test_the_rock_of_the_other_rooms_is_as_it_was() -> String:
	for id: String in ROOMS:
		var verts: PackedVector3Array = (CrawlGround.new()._build(WalkArea.get_area(id)).ground as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if id == LowerGallery.ID:
			verts = verts.slice(0, ROOMS[id][0])  # The stones round its pit (PitStones) come after the rock.
		var sum := Vector3.ZERO
		for at: Vector3 in verts:
			sum += Vector3(absf(at.x), at.y, absf(at.z))
		var was := Vector3(ROOMS[id][1], ROOMS[id][2], ROOMS[id][3])
		if verts.size() != int(ROOMS[id][0]) or sum.distance_to(was) > 5.0:
			return "%s has %d points that sum to %s, not %d and %s" % [id, verts.size(), sum, ROOMS[id][0], was]
	return ""


## The crawls built once more, from nothing, against the ones on show.
func test_a_crawl_is_the_same_every_time() -> String:
	var cracks: int = 0
	for id: String in _rock_crawls() + ["elevator_lobby", "colony_ruin", "colony_ruin_upper", "vent_maze"]:
		var root := Node3D.new()
		var area: WalkArea = WalkArea.get_area(id)
		CrawlGround.lay(root, area, null)
		var shown: Array = (root.get_node("CrawlGround") as MeshInstance3D).mesh.surface_get_arrays(0)
		var water: Array = (root.get_node("CrawlWater") as MeshInstance3D).mesh.surface_get_arrays(0) if root.has_node("CrawlWater") else []
		var others: Dictionary[String, Array] = {}
		for called: String in ["walls", "cracks", "grate"]:
			var part := root.get_node_or_null("Crawl" + called.capitalize()) as MeshInstance3D
			if part != null:
				others[called] = part.mesh.surface_get_arrays(0)
		root.free()
		var made: Dictionary = CrawlGround.new()._build(area)
		for called: String in ["walls", "cracks", "grate"]:
			if made.has(called) != others.has(called) or (made.has(called) and others[called] != (made[called] as ArrayMesh).surface_get_arrays(0)):
				return "a second visit shows other %s in %s" % [called, id]
		if id in ["colony_ruin", "colony_ruin_upper", "vent_maze"] and not others.has("walls"):
			return "%s has no walls" % id
		cracks += 1 if others.has("cracks") else 0
		if (shown[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() < 100:
			return "%s has no ground" % id
		if shown != (made.ground as ArrayMesh).surface_get_arrays(0):
			return "a second visit shows another rock in %s" % id
		if not water.is_empty() and water != (made.water as ArrayMesh).surface_get_arrays(0):
			return "a second visit shows other water in %s" % id
	if cracks == 0:
		return "no crawl has cracks"
	# The lobby's things are kept from the first visit on: made anew, they are the same.
	var lobby := Node3D.new()
	ElevatorLobby.lay(lobby)
	var kept: Array[Array] = []
	for called: String in ["LobbyJoinery", "LobbyThings"]:
		kept.append((lobby.get_node(called) as MeshInstance3D).mesh.surface_get_arrays(0))
	lobby.free()
	var maker := ElevatorLobby.new()
	if kept[0] != maker._joinery().surface_get_arrays(0) or kept[1] != maker._things().surface_get_arrays(0):
		return "the lobby's things are others when they are made anew"
	return _in(["aquifer_crawl"], func(scene: WalkAreaScene, area: WalkArea) -> String:
		for body: StaticBody3D in scene.flood_bodies:
			var water := body.get_node("FloodWater") as MeshInstance3D
			var again: MeshInstance3D = CrawlWater.flood(area, area.world_to_cell(water.global_position))
			var same: bool = water.mesh.surface_get_arrays(0) == again.mesh.surface_get_arrays(0)
			again.free()
			if not same:
				return "a second visit shows another flood"
		return "" if scene.flood_bodies.size() == 2 else "%d floods" % scene.flood_bodies.size())


func test_no_other_room_gets_the_lobbys_things() -> String:
	var met: int = 0
	for id: String in WalkArea.ids():
		var root := Node3D.new()
		CrawlGround.lay(root, WalkArea.get_area(id), null)
		var lobby: bool = root.has_node("LobbyJoinery") and root.has_node("LobbyThings")
		var some: bool = root.has_node("LobbyJoinery") or root.has_node("LobbyThings")
		root.free()
		met += 1
		if lobby != (id == "elevator_lobby") or some != lobby:
			return "%s %s the lobby's things" % [id, "has" if some else "lacks"]
	return "" if met > 20 else "only %d rooms" % met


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
		# A stone's pole ends in faces without a size. Most of a mesh has one.
		if seen == 0 or seen < index.size() / 3 * 0.7:
			return "only %d of %d faces have a size" % [seen, index.size() / 3]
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
		# Each flood is a mesh of its own.
		for body: StaticBody3D in scene.flood_bodies:
			var why: String = _broken((body.get_node("FloodWater") as MeshInstance3D).mesh)
			if why != "":
				return "the flood at %s: %s" % [body.position, why]
		return "" if met > 0 else "nothing to look at")


func test_no_place_costs_more_than_it_may() -> String:
	var ids: Array[String] = []
	ids.assign(BEFORE.keys())
	return _in(ids, func(scene: WalkAreaScene, area: WalkArea) -> String:
		var surfaces: int = 0
		var tris: int = 0
		var bowl: int = 0
		var sieve_piles := 0
		var person := Vector2i.ZERO
		for shown: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if shown.mesh == null:
				continue
			if scene.marbles != null and scene.marbles.is_ancestor_of(shown):
				bowl += shown.mesh.get_surface_count()
				continue
			if shown.get_parent() is CaveSieveView:
				sieve_piles += 1
				if shown.mesh.get_surface_count() > 1 or shown.mesh.get_faces().size() > SIEVE_PILE_TRIS * 3:
					return "a wet grit pile exceeds its mesh budget"
				continue
			if scene.chance_person != null and scene.chance_person.is_ancestor_of(shown):
				person += Vector2i(shown.mesh.get_surface_count(), shown.mesh.get_faces().size() / 3)
				continue
			surfaces += shown.mesh.get_surface_count()
			tris += shown.mesh.get_faces().size() / 3
		if person.x > PERSON_SURFACES or person.y > PERSON_TRIS:
			return "the person has %d surfaces and %d triangles" % [person.x, person.y]
		if bowl > BOWL_SURFACES:
			return "the drip bowl has %d surfaces" % bowl
		if sieve_piles > CaveSieve.COUNT:
			return "too many wet grit meshes"
		var was: Array = BEFORE[area.id]
		if surfaces > int(was[0]) + MORE_SURFACES or tris > int(was[1]) + MORE_TRIS:
			return "%d surfaces and %d triangles, from %d and %d" % [surfaces, tris, was[0], was[1]]
		return "")
