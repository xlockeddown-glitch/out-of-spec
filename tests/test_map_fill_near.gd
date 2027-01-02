extends RefCounted
## Independent samples from the road renderer and authored scene, with no live edits.

const FillSites: GDScript = preload("res://tests/helpers/fill_sites.gd")
const SEEDS := [1, 357, 9001, 369]
const FARM := "res://scenes/main_farm.tscn"
## The spots that looked bare: scene, a point in the middle of the spot, and how far off it may sit.
const SPOTS := [
	["mailstop", Vector2(98, 28), 18.0], ["homestead", Vector2(98, 4), 18.0], ["relics", Vector2(98, 4), 18.0],
	["potting", Vector2(38, 19), 7.0], ["apiary", Vector2(20, 45), 22.0], ["orchard", Vector2(20, 45), 22.0],
	["market", Vector2(-14, 84), 24.0], ["fair", Vector2(-14, 84), 24.0], ["nursery", Vector2(-14, 84), 24.0],
]

var _roads: Array[Array] = []
var _bounds: Array[Rect2] = []
var _boxes: Array[Rect2] = []
var _circles: Array[Vector3] = []


func _circle(at: Vector2, radius: float) -> void:
	_circles.append(Vector3(at.x, at.y, radius))


func _scene(node: Node3D, parent: Transform3D) -> void:
	var pose := parent * node.transform
	if node is CollisionShape3D and not node.disabled:
		var shape := (node as CollisionShape3D).shape
		if shape is BoxShape3D:
			var size: Vector3 = shape.size
			var box := pose * AABB(-size * 0.5, size)
			_boxes.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
		elif shape is CylinderShape3D:
			_circle(Vector2(pose.origin.x, pose.origin.z), shape.radius)
	for child: Node in node.get_children():
		if child is Node3D:
			_scene(child, pose)


func _geometry() -> void:
	# Read once: a second call would add every road and circle again.
	if not _roads.is_empty():
		return
	var farm := (load(FARM) as PackedScene).instantiate()
	_scene(farm.get_node("WorldView/WorldViewport/World"), Transform3D.IDENTITY)
	farm.free()
	# The strokes the renderer bakes, rather than the finished distance field the fill reads.
	for stroke: Array in DrawnPaths.strokes():
		_roads.append(stroke)
		_bounds.append(Rect2(stroke[0], Vector2.ZERO).expand(stroke[1]).grow(8))
	for plaza: Dictionary in StationLayout.plazas():
		_circle(StationLayout.point(plaza.at), DrawnPaths.plaza_m(plaza) + 0.6)
		_circle(StationPlazas.sign_at(plaza), 1.2)
		_circle(DrawnPosts.plaza_sign(plaza), 1.2)
		for at: Vector2 in DrawnPosts.plaza_lamps(plaza):
			_circle(at, 0.4)
	for id: StringName in BiomeMarkers.spoke_ids():
		_circle(BiomeData.marker(id) + Vector2.RIGHT * BiomeMarkers.SIGN_OFFSET_M, BiomeMarkers.BOARD_SIZE.x * 0.5)
	for entry: Dictionary in ExitSignposts.signs():
		_circle(entry.at, ExitSignposts.FOOTPRINT_HALF_M)
		_circle(DrawnPosts.exit_sign(entry), ExitSignposts.FOOTPRINT_HALF_M)
	for id: StringName in RoadLamps.lamp_ids():
		for lamp: Vector2 in RoadLamps.spots(id) + DrawnPosts.lamps(id):
			_circle(lamp, RoadLamps.HEAD_SIZE_M * 0.5)
	for door: Vector2 in PathNetwork.entrances():
		_circle(door, 4)
	for door: Vector3 in BigScatter.surface_ways_in():
		_circle(Vector2(door.x, door.z), 4)
	for pad: Vector2 in RoadLamps._pads():
		var half := Vector2.ONE * (BiomeData.PAD_HALF_M + 2)
		_boxes.append(Rect2(pad - half, half * 2))
	var plot := Vector2.ONE * (BiomeData.PLOT_HALF_M + 1)
	_boxes.append(Rect2(-plot, plot * 2))


func _check(piece: Dictionary) -> String:
	var at: Vector2 = piece.at
	var radius: float = piece.radius
	if radius <= 0 or piece.scale <= 0:
		return "empty footprint"
	var site: String = FillSites.problem(at, radius)
	if not site.is_empty():
		return site
	for box: Rect2 in _boxes:
		if at.distance_to(at.clamp(box.position, box.end)) <= radius:
			return "pad, plot or scene shape %s" % box
	for circle: Vector3 in _circles:
		if at.distance_to(Vector2(circle.x, circle.y)) < circle.z + radius:
			return "lamp, door, sign or plaza %s" % circle
	# Distance from each segment to the entire disk, plus samples around its rim.
	var margin := 0.6 if piece.place == &"" else 1.2
	for i: int in _roads.size():
		if not _bounds[i].has_point(at):
			continue
		var stroke := _roads[i]
		var gap := -DrawnPaths.stroke_inset(at, stroke[0], stroke[1], stroke[2], stroke[3])
		# The baked field is a few centimetres coarse.
		if gap < radius + margin - 0.05:
			return "drawn path %d" % i
	for apron: Dictionary in DrawnPaths.aprons():
		if -DrawnPaths.apron_inset(apron, at) < radius + margin - 0.05:
			return "doorstep %s" % apron.id
	for i: int in 17:
		var sample := at if i == 16 else at + Vector2.from_angle(i * TAU / 16) * radius
		if BiomeData.biome_at(sample) in [&"basalt_ridge", &"frost_flats"]:
			return "outer biome"
	return ""


## One metre samples of a full-size grass tuft, before any near decoration.
## Count each eligible 10 m square once regardless of bed size.
func _coverage(pieces: Array[Dictionary], world_seed: int) -> String:
	var occupied := {}
	for piece: Dictionary in pieces:
		occupied[Vector2i((piece.at / 10.0).floor())] = true
	var eligible := 0
	var filled := 0
	for x: int in range(-12, 12):
		for z: int in range(-12, 12):
			var square := Vector2i(x, z)
			var corner := Vector2(square * 10)
			var accepted := 0
			for j: int in 100:
				var at := corner + Vector2(j % 10, floori(j / 10.0)) + Vector2.ONE * 0.5
				if not MapFillNear._region(at, 0.0):
					continue
				var tuft := MapFillNear._piece(&"grass_a", at, 0, 1)
				if MapFillNear.problem(tuft, world_seed).is_empty():
					accepted += 1
				if accepted >= 25:
					eligible += 1
					if occupied.has(square):
						filled += 1
					break
	print("Near %d coverage %d/%d eligible squares" % [world_seed, filled, eligible])
	if eligible == 0 or filled * 100 < 45 * eligible:
		return "Seed %d covered fewer than 45%% of eligible squares" % world_seed
	return ""


func test_layout() -> String:
	_geometry()
	var held := SaveGame.snapshot()
	var issue := ""
	for world_seed: int in SEEDS:
		# LandingDressing and the fixed hill mask use the active farm seed.
		GameState.set_world_seed(world_seed)
		SurfaceScatter.reset()
		EnvScatter.reset()
		issue = _check_seed(world_seed)
		if not issue.is_empty():
			break
	SaveGame.restore(held)
	SurfaceScatter.reset()
	EnvScatter.reset()
	MapFillNear.reset()
	return issue


func _check_seed(world_seed: int) -> String:
	var saved := GameState.farm_to_dict()
	var scatter := SurfaceScatter.new()
	scatter.build(world_seed)
	var env := EnvDressing.new()
	env.build(world_seed)
	MapFillNear.reset()
	var start := Time.get_ticks_msec()
	MapFillNear._prepare(world_seed, scatter)
	var prepare := Time.get_ticks_msec() - start
	start = Time.get_ticks_msec()
	var pieces := MapFillNear.layout(world_seed)
	var elapsed := Time.get_ticks_msec() - start
	var node := MapFillNear.new()
	start = Time.get_ticks_msec()
	node.build(world_seed)
	var build_ms := Time.get_ticks_msec() - start
	env.free()
	scatter.free()
	var batches := node.get_child_count()
	# Other suites may leave farm edits. Count allocated instances here.
	var drawn := 0
	var shadow_batches := 0
	for drawing: MultiMeshInstance3D in node.get_children():
		drawn += drawing.multimesh.instance_count
		if drawing.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadow_batches += 1
		if drawing.visibility_range_end > 0 and drawing.visibility_range_end < 150:
			node.free()
			return "Overview would cull decoration"
	node.free()
	print("Near %d prepare %d, layout %d, build %d, total %d ms, %d batches (%d casting shadows)" % [
		world_seed, prepare, elapsed, build_ms, prepare + elapsed + build_ms, batches, shadow_batches])
	MapFillNear.reset()
	if pieces != MapFillNear.layout(world_seed):
		return "Seed %d changed after reset or without live scatter" % world_seed
	if drawn != pieces.size():
		return "Seed %d lost pieces while building" % world_seed
	var places := {}
	var counts := {}
	var kinds := {}
	var patches := 0
	var large := 0
	var cafes := {}
	var plazas := {}
	for piece: Dictionary in pieces:
		var issue := _check(piece)
		if issue.is_empty():
			issue = MapFillNear.problem(piece, world_seed)
		if not issue.is_empty():
			return "Seed %d %s at %s hits %s" % [world_seed, piece.kind, piece.at, issue]
		if piece.place != &"" and not places.has(piece.place):
			var theme := String(piece.place).get_slice("_", 0)
			for other: StringName in places:
				if String(other).get_slice("_", 0) == theme and piece.at.distance_to(places[other]) < 22:
					return "Repeated %s within 22 m" % theme
			places[piece.place] = piece.at
			kinds[theme] = int(kinds.get(theme, 0)) + 1
			if kinds[theme] > 3:
				return "Repeated %s more than three times" % theme
		if piece.place != &"":
			counts[piece.place] = int(counts.get(piece.place, 0)) + 1
		if String(piece.place).begins_with("cafe_"):
			cafes.get_or_add(piece.place, []).append(piece.kind)
			if piece.kind == &"cute_fill_cafe_table":
				for plaza: Dictionary in StationLayout.plazas():
					if piece.at.distance_to(StationLayout.point(plaza.at)) <= 17:
						plazas[plaza.id] = true
		if piece.patch:
			patches += 1
			if piece.radius >= 2.5:
				large += 1
		elif piece.place == &"" and (piece.scale < 0.8 or piece.scale > 2.3):
			return "Filler scale outside 0.8 to 2.3"
	if plazas.size() < 3:
		return "Expected cafes at three different plazas"
	for cafe: Array in cafes.values():
		var stools := cafe.count(&"cute_fill_cafe_stool")
		if stools < 2 or stools > 3 or not (cafe.has(&"cute_fill_parasol") or cafe.has(&"cute_fill_pot_tree")) or not cafe.has(&"cute_fill_flower_b"):
			return "Incomplete cafe"
	for count: int in counts.values():
		if count < 3 or count > 10:
			return "Invalid group size on seed %d" % world_seed
	print("Near %d, %d pieces, %d patches (%d large), %d places" % [
		world_seed, pieces.size(), patches, large, places.size()])
	for area: Rect2 in [Rect2(-30, 25, 70, 20), Rect2(-60, -10, 35, 55), Rect2(76, 14, 28, 28), Rect2(35, 30, 50, 30)]:
		var local := 0
		for piece: Dictionary in pieces:
			if area.has_point(piece.at):
				local += 1
		print(area, " pieces ", local)
	# The roll still lays at least 28 places. FillTidy leaves out those that belong nowhere (slice 1254).
	var rolled := {}
	for piece: Dictionary in MapFillNear.dealt_layout(world_seed):
		if piece.place != &"" and not rolled.has(piece.place):
			rolled[piece.place] = piece.at
	var issue := _clashes(pieces, world_seed)
	if not issue.is_empty():
		return "Seed %d: %s" % [world_seed, issue]
	issue = _coverage(pieces, world_seed)
	if issue.is_empty():
		issue = _clumps(MapFillNear.dealt_layout(world_seed), true)
	# Tidying can take the soil that joined two halves of a clump, so the clear ground is asked of the roll only.
	if issue.is_empty():
		issue = _clumps(pieces, false)
	if issue.is_empty():
		issue = _spots(places, rolled)
	if not issue.is_empty():
		return "Seed %d: %s" % [world_seed, issue]
	if rolled.size() < 28 or places.size() < 22 or kinds.size() < 8 or kinds.get("cafe", 0) < 3:
		return "Too few places or cafes on seed %d" % world_seed
	if patches < 70 or patches > 130 or large < 8 or pieces.size() < 480 or pieces.size() > 1000:
		return "Wrong decoration density on seed %d" % world_seed
	return "" if saved == GameState.farm_to_dict() else "Layout changed world state or RNG"


## Plants grow in separate masses: each soil patch either runs into its own neighbours or
## leaves clear ground before the next clump. No filler plant stands outside a patch.
func _clumps(pieces: Array[Dictionary], apart: bool) -> String:
	var patches := pieces.filter(func(piece: Dictionary) -> bool: return piece.patch)
	var clump: Array[int] = []
	clump.resize(patches.size())
	clump.fill(-1)
	var count := 0
	for i: int in patches.size():
		if clump[i] >= 0:
			continue
		var reached := [i]
		clump[i] = count
		while not reached.is_empty():
			var from: int = reached.pop_back()
			for j: int in patches.size():
				if clump[j] < 0 and patches[from].at.distance_to(patches[j].at) < patches[from].radius + patches[j].radius:
					clump[j] = count
					reached.append(j)
		count += 1
	print("Near clumps %d" % count)
	if count < 25 or count > 55:
		return "%d clumps is too few or too many" % count
	for i: int in patches.size():
		for j: int in i:
			var gap: float = patches[i].at.distance_to(patches[j].at) - patches[i].radius - patches[j].radius
			if apart and clump[i] != clump[j] and gap < MapFillNear.CLEAR_GAP - 0.1:
				return "Clumps at %s and %s are only %.1f m apart" % [patches[i].at, patches[j].at, gap]
	for piece: Dictionary in pieces:
		if piece.patch or piece.place != &"":
			continue
		if not patches.any(func(patch: Dictionary) -> bool: return piece.at.distance_to(patch.at) + piece.radius <= patch.radius + 0.001):
			return "Loose %s at %s" % [piece.kind, piece.at]
	var parasols := 0
	for piece: Dictionary in pieces:
		if piece.kind == &"harvest_crate":
			return "Orange crates are back"
		if piece.kind == &"cute_fill_parasol":
			parasols += 1
	return "%d parasols" % parasols if parasols > 2 else ""


## The roll puts every one of these scenes at its spot, and each spot still shows at least one once tidied.
func _spots(places: Dictionary, rolled: Dictionary) -> String:
	var bare := {}
	for spot: Array in SPOTS:
		if not _stands(spot, rolled):
			return "No %s near %s" % [spot[0], spot[1]]
		bare[spot[1]] = bare.get(spot[1], true) and not _stands(spot, places)
	for at: Vector2 in bare:
		if bare[at]:
			return "Tidying left %s bare" % at
	return ""


func _stands(spot: Array, places: Dictionary) -> bool:
	for place: StringName in places:
		if String(place).get_slice("_", 0) == spot[0] and places[place].distance_to(spot[1]) <= spot[2]:
			return true
	return false


## A model wider than its footprint would reach over a path or into its neighbour.
func test_models_fit_their_footprint() -> String:
	for key: StringName in MapFillNear.SIZE:
		var kind := key if key in MapFillNear.LIBRARY else StringName("cute_fill_" + String(key))
		var mesh := MapFillNear._model((load(MapFillNear.model_path(kind)) as PackedScene).instantiate())
		# The lean allowance is for slopes, so leave it out here.
		var radius: float = MapFillNear._piece(key, Vector2.ZERO, 0, 1).radius - (0.4 if key in MapFillNear.TALL else 0.0)
		var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var reach := 0.0
		for vertex: Vector3 in vertices:
			reach = maxf(reach, Vector2(vertex.x, vertex.z).length())
		if vertices.is_empty() or reach > radius + 0.005:
			return "%s reaches %.3f m, past its %.3f m footprint" % [key, reach, radius]
	return ""


func test_models_exist() -> String:
	for key: StringName in MapFillNear.SIZE:
		var kind := key if key in MapFillNear.LIBRARY else StringName("cute_fill_" + String(key))
		var path := MapFillNear.model_path(kind)
		if not FileAccess.file_exists(path):
			return "Missing near decoration %s" % path
		if not ResourceLoader.exists(path):
			return "Cannot load near decoration %s" % path
	return ""


func _shown(node: MapFillNear) -> int:
	var total := 0
	for child: MultiMeshInstance3D in node.get_children():
		total += child.multimesh.visible_instance_count
	return total


## Read the other scatter straight from its own tables, not from the mask that
## placed these pieces, and compare every small place with everything around it.
func _clashes(pieces: Array[Dictionary], world_seed: int) -> String:
	var taken: Dictionary[Vector2i, String] = {}
	for prop: Dictionary in SurfaceScatter.props(world_seed) + BigScatter.props(world_seed):
		for cell: Vector2i in prop.cells:
			taken[cell] = "scatter prop"
	for cell: Vector2i in SurfaceScatter.lab_quarter_blocked():
		taken[cell] = "lab quarter"
	for cell: Vector2i in OrePocket.cells(world_seed):
		taken[cell] = "ore"
	for piece: Dictionary in pieces:
		var at: Vector2 = piece.at
		for cell: Vector2i in MapFillNear._cells(at, piece.radius):
			if taken.has(cell):
				return "%s at %s sits on a %s" % [piece.kind, at, taken[cell]]
		for box: Vector4 in BiomeData.spots(world_seed):
			var half := Vector2(box.z, box.w)
			var centre := Vector2(box.x, box.y)
			if at.distance_to(at.clamp(centre - half, centre + half)) < piece.radius:
				return "%s at %s sits on a dig spot" % [piece.kind, at]
		for id: StringName in FarmBoulders.ROCKS:
			var half := FarmBoulders.half_size(id)
			var rock := FarmBoulders.position_of(id, world_seed)
			if at.distance_to(at.clamp(rock - half, rock + half)) < piece.radius:
				return "%s at %s sits on a boulder" % [piece.kind, at]
	for piece: Dictionary in pieces:
		if piece.place == &"":
			continue
		for other: Dictionary in pieces:
			# Since slice 1254 a small scene may stand on the soil of a bed.
			if not other.patch and other.place != piece.place and piece.at.distance_to(other.at) < piece.radius + other.radius - 0.001:
				return "%s at %s overlaps %s" % [other.kind, other.at, piece.place]
	return ""


func _edits(node: MapFillNear) -> String:
	for child: Node in node.get_children():
		if not child.get_groups().is_empty() or child.get_script() != null:
			return "Decoration joined a group or runs a script"
	if not node.find_children("*", "CollisionObject3D", true, false).is_empty() or not node.find_children("*", "CollisionShape3D", true, false).is_empty():
		return "Decoration has physics or interaction nodes"
	var before := _shown(node)
	var pieces := MapFillNear.layout(GameState.world_seed)
	# The empty lots and the sand castle bucket (a 6 m square and 2 m around it, at (-44, -22)) are kept clear:
	# the pieces that touch one are hidden from the start, and no others.
	var sand: Array[Vector2i] = []
	for i: int in 36:
		sand.append(Vector2i(-25 + i % 6, -14 + i / 6))
	pieces = pieces.filter(func(piece: Dictionary) -> bool:
		return not (Structures.Lots.cells().keys() + sand).any(func(cell: Vector2i) -> bool: return _touches(piece, cell)))
	if before == 0 or before != pieces.size():
		return "Expected every piece off the lots to draw before edits (%d/%d)" % [before, pieces.size()]
	var edge := false
	for chosen: Dictionary in pieces:
		var cell := Terrain.cell_at(chosen.at + Vector2.RIGHT * chosen.radius)
		if (edge and not chosen.patch) or cell == Terrain.cell_at(chosen.at):
			continue
		var issue := _edit_cell(node, pieces, before, cell)
		if not issue.is_empty():
			return issue
		if chosen.patch:
			return "" if edge else "No prop tested before patch"
		edge = true
	return "Missing patch crossing a cell boundary"


func _touches(piece: Dictionary, cell: Vector2i) -> bool:
	var low := Vector2(cell * Terrain.CELL_M)
	return piece.at.distance_to(piece.at.clamp(low, low + Vector2.ONE * Terrain.CELL_M)) <= piece.radius + 0.001


func _edit_cell(node: MapFillNear, pieces: Array[Dictionary], before: int, cell: Vector2i) -> String:
	var expected := before
	for piece: Dictionary in pieces:
		if _touches(piece, cell):
			expected -= 1
	for edit: Array in [[GameState.dug, GameState.terrain_changed, 1], [GameState.stone_pieces, GameState.stone_changed, 1], [GameState.structures, GameState.structures_changed, {"kind": "fence", "rot": 0}]]:
		var store: Dictionary = edit[0]
		var changed: Signal = edit[1]
		store[cell] = edit[2]
		changed.emit()
		var hidden := _shown(node)
		store.erase(cell)
		changed.emit()
		if hidden >= before or hidden != expected or _shown(node) != before:
			return "Wrong visibility on %s at %s" % [changed.get_name(), cell]
	return ""


class CountingFill extends MapFillNear:
	var draws: int = 0

	func _refresh() -> void:
		draws += 1
		super()


func test_drawing_and_edits() -> String:
	var held := SaveGame.snapshot()
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(357)
	SurfaceScatter.reset()
	EnvScatter.reset()
	var saved := GameState.farm_to_dict()
	MapFillNear.reset()
	var world := Node3D.new()
	var scatter := SurfaceScatter.new()
	scatter.name = "SurfaceScatter"
	world.add_child(scatter)
	world.add_child(EnvDressing.new())
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	var node := CountingFill.new()
	var start := Time.get_ticks_msec()
	world.add_child(node)
	print("Near first build with neighbours %d ms, %d batches" % [Time.get_ticks_msec() - start, node.get_child_count()])
	var issue := _edits(node)
	var draws: int = node.draws
	var shown: int = _shown(node)
	GameState.stone_changed.emit()
	GameState.structures_changed.emit()
	if node.draws != draws + 1 or _shown(node) != shown:
		issue = "Spending stone for a structure must leave just one scenery refresh."
	MapFillNear.reset()
	start = Time.get_ticks_msec()
	node.build(GameState.world_seed)
	print("Near rebuild with cached models %d ms" % [Time.get_ticks_msec() - start])
	world.free()
	if saved != GameState.farm_to_dict():
		issue = "Build or edits changed the farm or RNG"
	SaveGame.restore(held)
	SurfaceScatter.reset()
	EnvScatter.reset()
	MapFillNear.reset()
	return issue


## The farm carries the near fill once, right after the scatter it reads its places from, with every piece of
## the seed's own layout drawn at its spot and none on a pad or road. Leaving and coming back changes nothing.
func test_farm_has_it_once() -> String:
	_geometry()
	var held := SaveGame.snapshot()
	SurfaceScatter.reset()
	EnvScatter.reset()
	MapFillNear.reset()
	var issue := ""
	var first: Array[Transform3D] = []
	var layers := 0
	for visit: int in 2:
		var farm := (load(FARM) as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(farm)
		var world := farm.get_node("WorldView/WorldViewport/World")
		var fills: Array[MapFillNear] = []
		for child: Node in world.find_children("*", "", true, false):
			if child is MapFillNear:
				fills.append(child)
		if fills.size() != 1 or fills[0].name != &"MapFillNear" or fills[0].get_parent() != world:
			issue = "The farm has %d near fills, not one" % fills.size()
		elif fills[0].get_index() != world.get_node("SurfaceScatter").get_index() + 1:
			issue = "The near fill must come right after the scatter"
		else:
			issue = _whole(fills[0])
			if issue.is_empty() and visit == 0:
				first = fills[0]._poses.duplicate()
				layers = fills[0].get_child_count()
			elif issue.is_empty() and (first != fills[0]._poses or layers != fills[0].get_child_count()):
				issue = "Coming back changed the near fill"
		farm.free()
		if not issue.is_empty():
			break
	SaveGame.restore(held)
	SurfaceScatter.reset()
	EnvScatter.reset()
	MapFillNear.reset()
	return issue


func _whole(node: MapFillNear) -> String:
	var pieces := MapFillNear.layout(GameState.world_seed)
	if pieces.is_empty() or node._poses.size() != pieces.size() or node.get_child_count() == 0:
		return "The farm draws %d of %d near pieces" % [node._poses.size(), pieces.size()]
	for layer: Node in node.get_children():
		if not layer is MultiMeshInstance3D or not layer.visible or layer.multimesh == null or layer.multimesh.mesh == null:
			return "A layer of the near fill draws nothing"
	for i: int in pieces.size():
		var at := Vector2(node._poses[i].origin.x, node._poses[i].origin.z)
		if not at.is_equal_approx(pieces[i].at):
			return "Near piece %d stands at %s, not %s" % [i, at, pieces[i].at]
		var hit := _check(pieces[i])
		if not hit.is_empty():
			return "Near piece %d hits %s" % [i, hit]
	return ""


func test_new_seed() -> String:
	var held := SaveGame.snapshot()
	var farm := (load(FARM) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var node := farm.get_node_or_null("WorldView/WorldViewport/World/MapFillNear") as MapFillNear
	var issue := "" if node != null and node.get_child_count() > 0 else "Cute farm must build MapFillNear"
	if issue.is_empty():
		GameState.set_world_seed(GameState.world_seed + 1)
		await (Engine.get_main_loop() as SceneTree).process_frame
		await (Engine.get_main_loop() as SceneTree).process_frame
		# Read the seed first: layout() would switch to the new seed by itself.
		var rebuilt_for := MapFillNear._seed
		# Compare the drawn poses with the new seed's own layout.
		var pieces := MapFillNear.layout(GameState.world_seed)
		if rebuilt_for != GameState.world_seed or node._poses.size() != pieces.size():
			issue = "New seed kept the old decoration"
		for i: int in mini(node._poses.size(), pieces.size()):
			if not Vector2(node._poses[i].origin.x, node._poses[i].origin.z).is_equal_approx(pieces[i].at):
				issue = "New seed kept the old decoration"
				break
	farm.free()
	SaveGame.restore(held)
	SurfaceScatter.reset()
	EnvScatter.reset()
	MapFillNear.reset()
	return issue


## The fill starts from other systems' masks. Writing into their cached tables
## would move solid rocks for players with the cute look on.
func test_shared_masks_are_untouched() -> String:
	var world_seed := GameState.world_seed
	MapFillNear.reset()
	# Copy every reference first: a cached table would compare equal to itself.
	var keep := SurfaceScatter.shared_keep_clear(world_seed, true).duplicate()
	var lab := SurfaceScatter.lab_quarter_blocked().duplicate()
	var lanes := BigScatter.lane_cells().duplicate()
	var props := EnvScatter.permanent_props(world_seed).duplicate(true)
	var reserved := EnvScatter.reserved_cells(world_seed).duplicate()
	var branches := BigScatter.branch_cells().duplicate()
	MapFillNear.layout(world_seed)
	var issue := ""
	if SurfaceScatter.shared_keep_clear(world_seed, true) != keep:
		issue = "Fill changed the shared keep-clear mask"
	elif SurfaceScatter.lab_quarter_blocked() != lab:
		issue = "Fill changed the Lab Quarter mask"
	elif BigScatter.lane_cells() != lanes:
		issue = "Fill changed the rover lanes"
	elif EnvScatter.permanent_props(world_seed) != props:
		issue = "Fill changed the permanent props"
	elif EnvScatter.reserved_cells(world_seed) != reserved:
		issue = "Fill changed the reserved cells"
	elif BigScatter.branch_cells() != branches:
		issue = "Fill changed the branch cells"
	MapFillNear.reset()
	return issue
