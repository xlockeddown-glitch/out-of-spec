extends RefCounted
## Slice 317: the crisp road ribbon.

## The cute look paints its roads on the ground and draws no ribbons.
const CLASSIC_TESTS: Array[String] = ["test_ribbon_in_the_farm_is_display_only"]


func test_bands_are_crisp_and_ordered() -> String:
	var bands: Array[Array] = RoadSurface.bands(false)
	var edge: float = -RoadSurface.reach_m(false)
	for band: Array in bands:
		if not is_equal_approx(band[0], edge) or band[1] <= band[0]:
			return "The bands leave a gap or overlap at %.2f" % edge
		edge = band[1]
	if not is_equal_approx(edge, RoadSurface.reach_m(false)):
		return "The bands end at %.2f, not %.2f" % [edge, RoadSurface.reach_m(false)]
	var body: Array = bands[2]
	if bands[1][3] == body[3] or bands[0][3] == body[3] or bands[0][3] == bands[1][3]:
		return "Body, edge line and kerb need three colours"
	if bands[1][3].get_luminance() >= body[3].get_luminance() or bands[0][3].get_luminance() <= body[3].get_luminance():
		return "The edge line should be darker and the kerb lighter than the body"
	if body[2] <= bands[1][2] or bands[1][2] < bands[0][2] or bands[0][2] <= 0.0:
		return "The body must sit highest, then the lines, then the kerb, all above the ground"
	if RoadSurface.reach_m(false) > BiomeData.ROAD_HALF_M + BiomeData.ROAD_EDGE_M:
		return "The ribbon reaches past the road's reserved strip"
	return ""


func test_ribbon_follows_the_ground_and_every_road() -> String:
	var lines: Array[Array] = BiomeData.road_lines()
	if lines.is_empty():
		return "No roads"
	for line: Array in lines:
		var rows: Array[Array] = RoadSurface.samples(line, false)
		for i: int in range(1, rows.size()):
			if (rows[i][0] as Vector2).distance_to(rows[i - 1][0]) > RoadSurface.STEP_M + 0.001:
				return "Ribbon samples are more than %.1f m apart" % RoadSurface.STEP_M
		var mesh: ArrayMesh = RoadSurface.line_mesh(line, {}, null, false)
		if mesh == null:
			return "A road line has no ribbon"
		var arrays: Array = mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var cache: Dictionary[Vector2i, float] = {}
		for k: int in range(0, points.size(), 7):
			var p: Vector3 = points[k]
			var lift: float = p.y - RoadSurface.ground_m(Vector2(p.x, p.z), {}, cache)
			var bilinear: float = p.y - Terrain.height(Vector2(p.x, p.z), {})
			if absf(lift - bilinear) > 0.25:
				return "The drawn ground and Terrain.height part by %.2f m at %s" % [absf(lift - bilinear), p]
			if lift < 0.02 or lift > 0.06:
				return "A ribbon point at %s sits %.3f m over the ground" % [p, lift]
			if normals[k].y <= 0.0:
				return "A ribbon face looks down at %s" % p
			for pad: Rect2 in RoadSurface.pad_rects():
				if pad.grow(-0.01).has_point(Vector2(p.x, p.z)):
					return "The ribbon covers a marker pad at %s" % p
			var gap: float = BiomeData._gap_to(Vector2(p.x, p.z), [line])
			if gap > BiomeData.ROAD_HALF_M + BiomeData.ROAD_EDGE_M + 0.01:
				return "A ribbon point at %s is %.2f m off its road" % [p, gap]
	return ""


func test_ribbon_in_the_farm_is_display_only() -> String:
	var farm := (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var ground := farm.get_node_or_null("WorldView/WorldViewport/World/Ground") as TerrainGround
	if ground == null or not (ground.material is ShaderMaterial):
		farm.free()
		return "The farm's Ground has no ground material to share"
	var surface := RoadSurface.new()
	surface.material = ground.material
	var holder := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	holder.add_child(surface)
	var fail: String = ""
	if surface.get_child_count() != BiomeData.road_lines().size():
		fail = "Expected one ribbon per road line, got %d" % surface.get_child_count()
	if fail == "" and not surface.find_children("*", "CollisionObject3D", true, false).is_empty():
		fail = "The ribbon has collision"
	for ribbon: Node in surface.get_children():
		var mesh := ribbon as MeshInstance3D
		if fail == "" and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			fail = "%s casts a shadow" % ribbon.name
		if fail == "" and mesh.material_override != ground.material:
			fail = "%s does not use the ground's material" % ribbon.name
	holder.free()
	farm.free()
	return fail


func test_dug_cells_cut_the_ribbon() -> String:
	var line: Array = BiomeData.road_lines()[0]
	var whole: ArrayMesh = RoadSurface.line_mesh(line, {}, null, false)
	var mid: Vector2 = (line[0] as Vector2).lerp(line[1], 0.5)
	var cell: Vector2i = Terrain.cell_at(mid)
	var cut: ArrayMesh = RoadSurface.line_mesh(line, {cell: 1}, null, false)
	var before: int = (whole.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var after: int = (cut.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if after >= before:
		return "A dug cell under the road left the ribbon whole"
	for p: Vector3 in cut.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if Terrain.cell_at(Vector2(p.x, p.z)) == cell:
			var other: bool = true
			# A vertex on the cell's border belongs to a quad outside it.
			var inside: Vector2 = Vector2(p.x, p.z) - Vector2(cell) * Terrain.CELL_M
			if inside.x > 0.01 and inside.y > 0.01:
				other = false
			if not other:
				return "The ribbon still covers the dug cell at %s" % p
	return ""
