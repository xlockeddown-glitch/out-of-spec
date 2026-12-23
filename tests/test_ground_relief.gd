extends RefCounted
## The ground's form (slice 467) is light, not land: heights and normals stay as they were, and the only new
## relief is past the edge, where it meets the land's own points.


func test_one_picture_that_tiles() -> String:
	var picture: ImageTexture = GroundRelief.picture()
	var world: int = GameState.world_seed
	GameState.world_seed = world + 1
	var again: ImageTexture = GroundRelief.picture()
	GameState.world_seed = world
	if again != picture:
		return "A second picture was made for another world"
	var image: Image = picture.get_image()
	if not image.has_mipmaps():
		return "No mipmaps: the ground would shimmer"
	var last: int = GroundRelief.SIDE - 1
	var inside: float = 0.0
	var seam: float = 0.0
	var low: float = 1.0
	var high: float = 0.0
	for i: int in GroundRelief.SIDE:
		for j: int in last:
			inside = maxf(inside, absf(image.get_pixel(j, i).b - image.get_pixel(j + 1, i).b))
			inside = maxf(inside, absf(image.get_pixel(i, j).b - image.get_pixel(i, j + 1).b))
			low = minf(low, image.get_pixel(j, i).b)
			high = maxf(high, image.get_pixel(j, i).b)
		seam = maxf(seam, absf(image.get_pixel(last, i).b - image.get_pixel(0, i).b))
		seam = maxf(seam, absf(image.get_pixel(i, last).b - image.get_pixel(i, 0).b))
	if seam > inside + 0.005:
		return "The picture has a seam: %s against %s inside" % [seam, inside]
	if high - low <= 0.3:
		return "The picture is flat: %s to %s" % [low, high]
	# Nor the slopes, nor any smaller copy the far ground is drawn from.
	for level: int in 4:
		var small: Image = image if level == 0 else _smaller(image, level)
		var problem: String = _seam(small)
		if problem != "":
			return "Copy %d %s" % [level, problem]
	return ""


## One mipmap level as a picture of its own.
func _smaller(image: Image, level: int) -> Image:
	var side: int = image.get_width() >> level
	var from: int = image.get_mipmap_offset(level)
	return Image.create_from_data(side, side, false, image.get_format(), image.get_data().slice(from, from + side * side * 4))


func _seam(image: Image) -> String:
	var last: int = image.get_width() - 1
	for channel: int in 3:
		var inside: float = 0.0
		var seam: float = 0.0
		for i: int in last + 1:
			for j: int in last:
				inside = maxf(inside, absf(image.get_pixel(j, i)[channel] - image.get_pixel(j + 1, i)[channel]))
				inside = maxf(inside, absf(image.get_pixel(i, j)[channel] - image.get_pixel(i, j + 1)[channel]))
			seam = maxf(seam, absf(image.get_pixel(last, i)[channel] - image.get_pixel(0, i)[channel]))
			seam = maxf(seam, absf(image.get_pixel(i, last)[channel] - image.get_pixel(i, 0)[channel]))
		if seam > inside + 0.005:
			return "has a seam in channel %d: %s against %s inside" % [channel, seam, inside]
	return ""


func test_apron_hangs_from_the_edge_and_rolls() -> String:
	const HALF: int = 16
	var edge := PackedVector3Array()
	var leans := PackedVector3Array()
	var ring: Array[Vector2i] = TerrainGround.apron_ring(HALF)
	for p: Vector2i in ring:
		edge.append(Vector3(p.x, 0.1 * p.x, p.y))
		leans.append(Vector3(-0.1, 1.0, 0.0).normalized())
	var mesh: ArrayMesh = GroundRelief.apron(edge, leans, HALF, func(at: Vector2) -> float: return 0.1 * clampf(at.x, -HALF, HALF),
		func(_at: Vector2) -> Color: return Color.WHITE)
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	if points.size() / 3 > 80 * HALF:
		return "%d triangles for an edge of %d points" % [points.size() / 3, ring.size()]
	for i: int in ring.size():
		if not points[i * 6].is_equal_approx(edge[i]) or normals[i * 6].distance_to(leans[i]) > 0.01:
			return "The apron leaves the land at %s" % ring[i]
	for n: Vector3 in normals:
		if n.y <= 0.0:
			return "The apron faces down"
	# Each side of each triangle is shared by two, except along the land and along the far end: no holes.
	var sides: Dictionary[Array, int] = {}
	for t: int in range(0, points.size(), 3):
		for k: int in 3:
			var pair: Array = [points[t + k].snappedf(0.001), points[t + (k + 1) % 3].snappedf(0.001)]
			pair.sort()
			sides[pair] = sides.get(pair, 0) + 1
	var rolls: float = 0.0
	for pair: Array in sides:
		var far: float = maxf(absf(pair[0].x), absf(pair[0].z))
		if sides[pair] == 1 and absf(far - HALF) > 0.01 and absf(far - HALF - TerrainGround.APRON_M) > 0.01:
			return "A hole in the apron at %s" % pair[0]
		rolls = maxf(rolls, absf(pair[0].y - 0.1 * clampf(pair[0].x, -HALF, HALF)))
	return "" if rolls > 0.4 and rolls < 3.0 else "The apron rises %s m" % rolls


func test_walls_are_marked_and_hills_are_not() -> String:
	var saved: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	GameState.dug[Vector2i(17, 14)] = 1
	var ground := TerrainGround.new()
	ground._ready()
	var side: float = maxf(ground._wall(34, 29), ground._wall(36, 29))
	var fail: String = "" if side > 0.9 else "The side of a hole is not a wall: %s" % side
	var river: Rect2i = WestRiver.AREA.grow(2)
	var hole := Rect2i(30, 24, 11, 11)
	# The one place with steep sides of its own.
	var hollow := Rect2i(54, -4, 22, 18)
	# The pucker lake's rim and the raised banks of its three grooves are steep on purpose too.
	# Only that land is left out (the west pad's edge eases out a little further, too gently to
	# be a wall), with the points
	# right beside it, as a wall mark is worked out from the four points round it.
	var bowl: Callable = func(at: Vector2) -> bool:
		return [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN].any(func(side: Vector2) -> bool:
			return minf(PuckerLake.shore_m(at + side), PuckerLake.groove_gap_m(at + side)) < PuckerLake.LAND_M)
	for z: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1):
		for x: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1):
			var at := Vector2i(x, z)
			if fail == "" and not river.has_point(at) and not hole.has_point(at) and not hollow.has_point(at) and not bowl.call(Vector2(at)) and ground._wall(x, z) > 0.3:
				fail = "The hill at %s is painted as a wall: %s" % [at, ground._wall(x, z)]
	ground.free()
	GameState.dug = saved
	return fail


## A hole dug later puts the wall marks into the drawn ground as well, on both sides of a square's edge,
## and the ground one walks on is the ground that is drawn.
func test_a_new_hole_marks_the_drawn_ground() -> String:
	var ground := TerrainGround.new()
	ground._ready()
	var before: float = _highest_mark(ground)
	var dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	dug[Vector2i(17, 14)] = 1
	ground.show_dug(dug)
	var fail: String = ""
	if ground.cute and (before > 0.3 or _highest_mark(ground) < 0.9):
		fail = "The new hole's sides carry no mark: %s, and %s before" % [_highest_mark(ground), before]
	if not ground.cute and before >= 0.0:
		fail = "The plain look carries wall marks"
	var seen: Dictionary[Vector2i, Vector2] = {}
	for chunk: Vector2i in ground._chunks:
		var arrays: Array = ground._chunks[chunk].mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for n: int in points.size():
			var at := Vector2i(roundi(points[n].x), roundi(points[n].z))
			var mark: float = arrays[Mesh.ARRAY_TEX_UV2][n].x if ground.cute else 0.0
			var here := Vector2(points[n].y, mark)
			if fail == "" and not seen.get(at, here).is_equal_approx(here):
				fail = "Two squares disagree at %s: %s and %s" % [at, seen[at], here]
			if fail == "" and absf(points[n].y - ground._shape.map_data[ground._index(at.x, at.y)]) > 0.001:
				fail = "Drawn and walked ground differ at %s" % at
			seen[at] = here
	ground.free()
	return fail


## The strongest mark by the hole, or -1 without any.
func _highest_mark(ground: TerrainGround) -> float:
	var arrays: Array = ground._chunks[ground._chunk_of(Vector2i(34, 28))].mesh.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_TEX_UV2] == null:
		return -1.0
	var most: float = 0.0
	for n: int in arrays[Mesh.ARRAY_VERTEX].size():
		var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][n]
		if at.x >= 33.0 and at.x <= 37.0 and at.z >= 27.0 and at.z <= 31.0:
			most = maxf(most, arrays[Mesh.ARRAY_TEX_UV2][n].x)
	return most
