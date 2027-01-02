extends RefCounted
## The built walls of the colony ruin and the vent maze, the water of an open seal and the cave arches have form
## (slice 629). Only the look changed: the solids, the heights and the ways through are those written down here.

const SEED: int = 77
const IDS: Array[String] = ["colony_ruin", "colony_ruin_upper", "vent_maze"]
## Measured in the game before the walls were redrawn. `map`: every solid by its cell, # a box as wide as the cell
## and 1.5 m high, D the same as a shut door, a dot nothing. `more`: the solids that are none of these. `drawn`: all
## triangles in the scene. `surfaces`: the surfaces of all its meshes. The upper ruin also counts the greenhouse plants (slice 714).
const BEFORE: Dictionary = {
	"colony_ruin": {
		"map": [
			"##########################",
			"#....#...#....#......#...#",
			"#....#...#....#......#...#",
			"#....#........#......#...#",
			"##.####.####.####D#####.##",
			"#........##..............#",
			"#........##..............#",
			"#################D########",
			"..............#......#....",
			"..............#......#....",
			"..............#......#....",
			"..............########....",
		],
		"more": [
			"Area3D (1.6, 2.0, 1.6) (-11.0, 1.0, -9.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-17.0, 1.0, -1.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-17.0, 1.0, -9.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-21.0, 1.0, -9.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (1.0, 1.0, -7.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (11.0, 1.0, 1.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (13.0, 1.0, -7.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (13.0, 1.0, 7.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (21.0, 1.0, -9.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (5.0, 1.0, -1.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (5.0, 1.0, 9.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (7.0, 1.0, -9.0) false 8 true",
			"CharacterBody3D CapsuleShape3D (-21.0, 0.8, -5.0) false 0 true",
			"StaticBody3D (54.0, 1.0, 26.0) (0.0, -0.5, 0.0) false 1 true",
		],
		"drawn": 107850,
		"surfaces": 187,
	},
	"colony_ruin_upper": {
		"map": [
			"####################",
			"#...#.#......#.....#",
			"#...#........#.....#",
			"#...#........#.....#",
			"#...#........#.....#",
			"##.#####.#######D###",
			"#..................#",
			"#.........##.......#",
			"####################",
		],
		"more": [
			"Area3D (1.2, 1.3, 1.2) (5.0, 0.65, 0.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-1.0, 1.0, -4.0) false 0 false",
			"Area3D (1.6, 2.0, 1.6) (-15.0, 1.0, -6.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-17.0, 1.0, 0.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-3.0, 1.0, -6.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-5.0, 1.0, -4.0) false 0 false",
			"Area3D (1.6, 2.0, 1.6) (-5.0, 1.0, 0.0) false 0 false",
			"Area3D (1.6, 2.0, 1.6) (-9.0, 1.0, 0.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (11.0, 1.0, -6.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (15.0, 1.0, 4.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (17.0, 1.0, -4.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (3.0, 1.0, -2.0) false 0 false",
			"Area3D (1.6, 2.0, 1.6) (3.0, 1.0, -6.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (9.0, 1.0, 4.0) false 8 true",
			"CharacterBody3D CapsuleShape3D (-15.0, 0.8, -4.0) false 0 true",
			"StaticBody3D (42.0, 1.0, 20.0) (0.0, -0.5, 0.0) false 1 true",
		],
		"drawn": 97208,
		"surfaces": 178,
	},
	"vent_maze": {
		"map": [
			"#########################",
			"#...#...#...#...#.......#",
			"###.#.###.#.#.#.#.#.#.#.#",
			"#...#.........#.......#.#",
			"#.###.#####.#.#####.#.###",
			"#.#.#.#...#...#...#.#...#",
			"#.#.#.###.#####.#.###.#.#",
			"#.#.......#.............#",
			"#.#.#######.###########.#",
			"#.#.#...D...#.........#.#",
			"#.###.###.#.#.#####.###.#",
			"#.....#.#...#.#.....#...#",
			"#######.#####.#####.#.###",
			"#.#......D....#...#.#.#.#",
			"#.#.#######.#.#.#.###.#.#",
			"#.........#.............#",
			"#########################",
		],
		"more": [
			"Area3D (1.6, 2.0, 1.6) (-10.0, 1.0, -14.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-10.0, 1.0, 10.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-10.0, 1.0, 2.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-10.0, 1.0, 6.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-18.0, 1.0, -6.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-22.0, 1.0, -14.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-22.0, 1.0, -4.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-6.0, 1.0, 14.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (-8.0, 1.0, 14.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (14.0, 1.0, -6.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (16.0, 1.0, -2.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (22.0, 1.0, -10.0) false 8 true",
			"Area3D (1.6, 2.0, 1.6) (22.0, 1.0, 10.0) false 8 true",
			"CharacterBody3D CapsuleShape3D (-20.0, 0.8, -14.0) false 0 true",
			"StaticBody3D (52.0, 1.0, 36.0) (0.0, -0.5, 0.0) false 1 true",
		],
		"drawn": 89258,
		"surfaces": 156,
	},
}
const MORE_TRIANGLES: int = 20000
## The old player model's triangles. This limit is for the walls, so whoever is played counts as this many.
const PLAYER_TRIANGLES: int = 31034
## More layouts of the vent maze, whose walls differ from game to game.
const MAZES: Array[int] = [SEED, 1, 5, 40]
## `drawn` of the vent maze in each of them, measured like BEFORE.
const MAZE_DRAWN: Dictionary[int, int] = {SEED: 89258, 1: 89272, 5: 90116, 40: 89280}


func _built(id: String) -> WalkAreaScene:
	WalkAreaScene.area_id = id
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	return scene


## Builds each area on a new game with a known maze, and hands it over; in the other layouts only the maze. The first
## problem ends it.
func _each(mazes: Array[int], check: Callable) -> String:
	var previous: String = WalkAreaScene.area_id
	var states: Dictionary = GameState.walk_areas
	var world_seed: int = GameState.world_seed
	var problem: String = ""
	for maze: int in mazes:
		GameState.world_seed = maze
		for id: String in IDS:
			if problem != "" or (maze != SEED and id != "vent_maze"):
				continue
			GameState.walk_areas = {}
			var scene: WalkAreaScene = _built(id)
			problem = check.call(WalkArea.get_area(id), scene)
			scene.free()
			if problem != "":
				problem = "%s, layout %d: %s" % [id, maze, problem]
	GameState.world_seed = world_seed
	GameState.walk_areas = states
	WalkAreaScene.area_id = previous
	return problem


func _measured(area: WalkArea, scene: Node) -> Dictionary:
	var rows: Array[String] = []
	for y: int in area.height():
		rows.append(".".repeat(area.width()))
	var doors: Array = area.doors.map(func(door: Dictionary) -> Vector2i: return door["cell"])
	var more: Array[String] = []
	for part: CollisionShape3D in scene.find_children("*", "CollisionShape3D", true, false):
		var body := part.get_parent() as CollisionObject3D
		var at: Vector3 = part.global_position
		var box := part.shape as BoxShape3D
		var cell := Vector2i(-1, -1)
		for y: int in area.height():
			for x: int in area.width():
				if area.cell_to_world(Vector2i(x, y)).distance_to(at - Vector3.UP * 0.75) < 0.005:
					cell = Vector2i(x, y)
		var plain: bool = body is StaticBody3D and not part.disabled and body.collision_layer == 1 and body.input_ray_pickable
		if box != null and box.size.is_equal_approx(Vector3(2.0, 1.5, 2.0)) and cell.x >= 0 and plain and rows[cell.y][cell.x] == ".":
			rows[cell.y][cell.x] = "D" if cell in doors else "#"
		else:
			more.append("%s %s %s %s %d %s" % [body.get_class(), box.size if box != null else part.shape.get_class(), at.snapped(Vector3.ONE * 0.01), part.disabled, body.collision_layer, body.input_ray_pickable])
	more.sort()
	var surfaces: int = 0
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		surfaces += part.mesh.get_surface_count() if part.mesh != null else 0
	return {"map": rows, "more": more, "surfaces": surfaces, "drawn": _triangles(scene) - _triangles(scene.walker) + PLAYER_TRIANGLES}


func _triangles(root: Node) -> int:
	var count: int = 0
	var parts: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		parts.append(root)
	for part: MeshInstance3D in parts:
		count += part.mesh.get_faces().size() / 3
	return count


## The points of a part's triangles, in the area's own meters.
func _faces(root: Node, called: String) -> PackedVector3Array:
	var part := root.find_child(called, true, false) as MeshInstance3D
	return part.global_transform * part.mesh.get_faces() if part != null else PackedVector3Array()


func test_solids_are_the_ones_from_before() -> String:
	return _each([SEED], func(area: WalkArea, scene: WalkAreaScene) -> String:
		var now: Dictionary = _measured(area, scene)
		var before: Dictionary = BEFORE[area.id]
		for y: int in area.height():
			if now.map[y] != before.map[y]:
				return "row %d of the solids is %s, not %s" % [y, now.map[y], before.map[y]]
			for x: int in area.width():
				if not area.is_solid(Vector2i(x, y)) and now.map[y][x] == "#":
					return "the way through is shut at %s" % Vector2i(x, y)
		if now.more != before.more:
			return "the other solids are %s" % [now.more]
		return "")


func test_no_more_draws_and_few_more_triangles() -> String:
	return _each(MAZES, func(area: WalkArea, scene: WalkAreaScene) -> String:
		var now: Dictionary = _measured(area, scene)
		if now.surfaces > BEFORE[area.id].surfaces:
			return "%d surfaces are drawn, %d before" % [now.surfaces, BEFORE[area.id].surfaces]
		var drawn: int = MAZE_DRAWN[GameState.world_seed] if area.id == "vent_maze" else BEFORE[area.id].drawn
		if now.drawn > drawn + MORE_TRIANGLES:
			return "%d triangles are drawn, %d before" % [now.drawn, drawn]
		return "")


## Seen from above, every wall cell is covered at its own height; its open sides reach the floor; nothing stands higher
## than the wall did or out into the way.
func test_walls_cover_their_cells() -> String:
	return _each(MAZES, func(area: WalkArea, scene: WalkAreaScene) -> String:
		var faces: PackedVector3Array = _faces(scene, "CrawlWalls")
		var by_cell: Dictionary[Vector2i, PackedVector3Array] = {}
		for i: int in range(0, faces.size(), 3):
			var heart: Vector3 = (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
			for x: float in [-0.5, 0.5]:
				for z: float in [-0.5, 0.5]:
					var cell: Vector2i = _cell_of(area, heart + Vector3(x, 0.0, z))
					if not by_cell.has(cell):
						by_cell[cell] = PackedVector3Array()
					by_cell[cell].append_array(faces.slice(i, i + 3))
			for k: int in 3:
				var at: Vector3 = faces[i + k]
				var top: float = 0.0
				# Stones and trays at the foot stand out by up to 0.29 m, higher up nothing does by more than 0.1 m.
				var out: float = 0.3 if at.y < 0.5 else 0.1
				for x: float in [-out, out]:
					for z: float in [-out, out]:
						top = maxf(top, CrawlGround.wall_top(area, _cell_of(area, at + Vector3(x, 0.0, z))))
				if at.y > top + 0.01:
					return "the wall stands at %s, where %.2f m was the top" % [at, top]
		var walls: int = 0
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				var top: float = CrawlGround.wall_top(area, cell)
				if top <= 0.0:
					continue
				walls += 1
				var middle: Vector3 = area.cell_to_world(cell)
				var near: PackedVector3Array = by_cell.get(cell, PackedVector3Array())
				for dx: float in [-0.8, 0.0, 0.8]:
					for dz: float in [-0.8, 0.0, 0.8]:
						var high: float = _height(near, middle + Vector3(dx + 0.003, 0.0, dz + 0.007))
						if high < top - 0.6:
							return "cell %s is open to %.2f m at %.1f, %.1f" % [cell, high, dx, dz]
				# Between two walls there is no slit either.
				for side: Vector2i in CrawlWalls.SIDE:
					if CrawlGround.wall_top(area, cell + side) <= 0.0:
						continue
					for along: float in [-0.7, -0.35, 0.0, 0.35, 0.7]:
						var spot := Vector3(side.x, 0.0, side.y) * 0.97 + Vector3(-side.y, 0.0, side.x) * along
						var high: float = _height(near, middle + spot + Vector3(0.003, 0.0, 0.007))
						if high < minf(top, CrawlGround.wall_top(area, cell + side)) - 0.6:
							return "between cell %s and %s the wall is open to %.2f m" % [cell, cell + side, high]
				for side: Vector2i in CrawlGround.AROUND:
					var next: Vector2i = cell + side
					if CrawlGround.wall_top(area, next) > 0.0:
						continue
					var low: float = INF
					for at: Vector3 in near:
						var off: Vector3 = at - middle
						if off.x * side.x + off.z * side.y > 0.85:
							low = minf(low, at.y)
					if low > 0.0:
						return "the side of cell %s toward %s hangs at %.2f m" % [cell, side, low]
					# The eaves are rounded, not a bare edge.
					var eaves: float = _height(near, middle + Vector3(side.x, 0.0, side.y) * 0.985 + Vector3(0.003, 0.0, 0.003))
					if eaves > top - 0.1:
						return "the eaves of cell %s toward %s are square" % [cell, side]
		return "" if walls > 40 else "only %d walls" % walls)


## Where rock has grown over part of a duct, the rock and the bare duct have the same section on both sides of the joint.
## The flange over the joint hides a few centimeters, no more.
func test_rock_and_duct_meet() -> String:
	var joints: int = 0
	for maze: int in MAZES:
		var area: WalkArea = VentMaze.for_seed(maze)
		var by_cell: Dictionary[Vector2i, PackedVector3Array] = _by_cell(area, CrawlWalls.build(area, _tops(area)).get_faces())
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				var top: float = CrawlGround.wall_top(area, cell)
				if top <= 0.0 or not CrawlWalls.is_grown(cell):
					continue
				for side: Vector2i in CrawlWalls.SIDE:
					var next: Vector2i = cell + side
					if CrawlWalls.is_grown(next) or CrawlGround.wall_top(area, next) != top:
						continue
					joints += 1
					var over := Vector3(side.x, 0.0, side.y)
					var along := Vector3(-side.y, 0.0, side.x)
					var joint: Vector3 = area.cell_to_world(cell) + over
					var rock: PackedVector3Array = by_cell[cell]
					var duct: PackedVector3Array = by_cell[next]
					for step: float in [-0.93, -0.8, -0.5, 0.0, 0.5, 0.8, 0.93]:
						var spot: Vector3 = joint + along * (step + 0.003)
						var high: float = _height(rock, spot - over * 0.13)
						var beside: float = _height(duct, spot + over * 0.13)
						# Where the edge goes straight on along one of them and turns inward on the other, the two fall off
						# differently. Two bare ducts do as well, by up to 0.18 m.
						var way := Vector2i(Vector2(-side.y, side.x) * signf(step))
						var turns: bool = (CrawlGround.wall_top(area, cell + way) > 0.0) != (CrawlGround.wall_top(area, next + way) > 0.0)
						if absf(high - beside) > (0.22 if turns and absf(step) > 0.6 else 0.06):
							return "maze %d: the rock on %s is %.2f m high, the duct on %s %.2f m, %.2f m along" % [maze, cell, high, next, beside, step]
					for hand: int in [-1, 1]:
						var way := Vector2i(-side.y, side.x) * hand
						if CrawlGround.wall_top(area, cell + way) > 0.0 or CrawlGround.wall_top(area, next + way) > 0.0:
							continue
						for up: float in [0.03, 0.08, 0.15, 0.3, 0.5]:
							var from: Vector3 = joint + along * hand * 1.6 + Vector3.UP * (up + 0.002)
							var out: float = _reach(rock, from - over * 0.13, -along * hand)
							var by: float = _reach(duct, from + over * 0.13, -along * hand)
							if absf(out - by) > 0.07:
								return "maze %d: %.2f m up, the rock on %s stands %.2f m further out than the duct on %s" % [maze, up, cell, by - out, next]
	return "" if joints > 40 else "only %d joints" % joints


## CrawlGround's height of every cell.
func _tops(area: WalkArea) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for y: int in area.height():
		for x: int in area.width():
			out.append(CrawlGround.wall_top(area, Vector2i(x, y)))
	return out


## The triangles on and close to each cell.
func _by_cell(area: WalkArea, faces: PackedVector3Array) -> Dictionary[Vector2i, PackedVector3Array]:
	var out: Dictionary[Vector2i, PackedVector3Array] = {}
	for i: int in range(0, faces.size(), 3):
		var heart: Vector3 = (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		var cells: Array[Vector2i] = []
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				var cell: Vector2i = _cell_of(area, heart + Vector3(x, 0.0, z))
				if cell not in cells:
					cells.append(cell)
		for cell: Vector2i in cells:
			if not out.has(cell):
				out[cell] = PackedVector3Array()
			out[cell].append_array(faces.slice(i, i + 3))
	return out


## How far the nearest triangle is from a spot, INF for none.
func _reach(faces: PackedVector3Array, from: Vector3, way: Vector3) -> float:
	var best: float = INF
	for i: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, way, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			best = minf(best, from.distance_to(hit as Vector3))
	return best


func _cell_of(area: WalkArea, at: Vector3) -> Vector2i:
	var from: Vector3 = area.cell_to_world(Vector2i.ZERO)
	return Vector2i(roundi((at.x - from.x) / WalkArea.CELL_M), roundi((at.z - from.z) / WalkArea.CELL_M))


## The highest point drawn over a spot, -1 for none.
func _height(faces: PackedVector3Array, over: Vector3) -> float:
	var best: float = -1.0
	for i: int in range(0, faces.size(), 3):
		if maxf(faces[i].x, maxf(faces[i + 1].x, faces[i + 2].x)) < over.x or minf(faces[i].x, minf(faces[i + 1].x, faces[i + 2].x)) > over.x:
			continue
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(over.x, 5.0, over.z), Vector3.DOWN, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			best = maxf(best, (hit as Vector3).y)
	return best


func test_no_bare_boxes_left() -> String:
	var seen: Dictionary[String, int] = {}
	var problem: String = _each([SEED], func(_area: WalkArea, scene: WalkAreaScene) -> String:
		for called: String in ["CrawlWalls", "RuinStairs*", "Fan*"]:
			for part: MeshInstance3D in scene.find_children(called, "MeshInstance3D", true, false):
				seen[called] = seen.get(called, 0) + 1
				if part.mesh is PrimitiveMesh:
					return "%s is a %s" % [part.name, part.mesh.get_class()]
		return "")
	return problem if problem != "" or seen.size() == 3 else "only %s were seen" % seen


## The same maze is drawn the same way, whatever was drawn before it.
func test_same_walls_twice() -> String:
	var area: WalkArea = VentMaze.for_seed(SEED)
	var tops := PackedFloat32Array()
	for y: int in area.height():
		for x: int in area.width():
			tops.append(CrawlGround.wall_top(area, Vector2i(x, y)))
	var one: PackedVector3Array = CrawlWalls.build(area, tops).get_faces()
	CrawlWalls._pieces.clear()
	return "" if one == CrawlWalls.build(area, tops).get_faces() else "The same maze is drawn in two ways."


func test_seal_water_stays_in_its_room() -> String:
	for room: int in AquiferDepth.ROOMS.size():
		var box: Rect2 = AquiferDepth.room_metres(room).grow(-0.35)
		var sheet: MeshInstance3D = AquiferLook.seal_sheet(box, room)
		var at: Vector3 = sheet.position
		var mesh: Mesh = sheet.mesh
		var clear: bool = (sheet.mesh.surface_get_material(0) if sheet.material_override == null else sheet.material_override).vertex_color_use_as_albedo
		sheet.free()
		if mesh is PrimitiveMesh or mesh.get_surface_count() != 1 or not clear:
			return "The water of room %d is a bare sheet." % room
		var parts: Array = mesh.surface_get_arrays(0)
		var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var tints: PackedColorArray = parts[Mesh.ARRAY_COLOR]
		var nearest: float = INF
		var farthest: float = 0.0
		for i: int in points.size():
			var spot := Vector2(points[i].x + at.x, points[i].z + at.z)
			if not box.grow(0.001).has_point(spot) or points[i].y + at.y > 0.03:
				return "The water of room %d leaves its room at %s." % [room, spot]
			# Only along the middle of each side: near the corners a plain rounded sheet is far from the box as well.
			var off: Vector2 = (spot - box.get_center()).abs() / (box.size * 0.5)
			if tints[i].a < 0.01 and minf(off.x, off.y) < 0.24 and maxf(off.x, off.y) > 0.3:
				var gap: float = (1.0 - off.x) * box.size.x * 0.5 if off.x > off.y else (1.0 - off.y) * box.size.y * 0.5
				nearest = minf(nearest, gap)
				farthest = maxf(farthest, gap)
		if not farthest - nearest > 0.5:
			return "The edge of the water of room %d is straight." % room
		var area: float = 0.0
		var faces: PackedVector3Array = mesh.get_faces()
		for i: int in range(0, faces.size(), 3):
			area += (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length() * 0.5
		if area < box.get_area() * 0.6 or area > box.get_area():
			return "The water of room %d covers %.0f of %.0f square meters." % [room, area, box.get_area()]
	return ""


## An arch is paler than the wall of any cave it stands in is likely to be, with dark bands on it.
func test_arches_stand_out() -> String:
	var holder := Node3D.new()
	TunnelLook.add_support_arch(holder, Vector3.ZERO, 2.4, 2.4)
	var mesh: Mesh = (holder.get_child(0) as MeshInstance3D).mesh
	holder.free()
	var pale: int = 0
	var bands: int = 0
	for surface: int in mesh.get_surface_count():
		var parts: Array = mesh.surface_get_arrays(surface)
		for i: int in parts[Mesh.ARRAY_VERTEX].size():
			var light: float = parts[Mesh.ARRAY_COLOR][i].get_luminance()
			pale += 1 if light > 0.55 else 0
			# The feet are dark stone, so the bands count only above them.
			bands += 1 if light < 0.4 and parts[Mesh.ARRAY_VERTEX][i].y > 1.0 else 0
	return "" if pale > 100 and bands > 60 else "An arch has %d pale points and %d dark ones above its feet." % [pale, bands]
