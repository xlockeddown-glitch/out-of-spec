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
	return "" if high - low > 0.3 else "The picture is flat: %s to %s" % [low, high]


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
	for z: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1):
		for x: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1):
			var at := Vector2i(x, z)
			if fail == "" and not river.has_point(at) and not hole.has_point(at) and not hollow.has_point(at) and ground._wall(x, z) > 0.3:
				fail = "The hill at %s is painted as a wall: %s" % [at, ground._wall(x, z)]
	ground.free()
	GameState.dug = saved
	return fail
