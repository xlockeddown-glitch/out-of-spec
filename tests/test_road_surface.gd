extends RefCounted
## Slice 317: the roads. In play they are painted on the ground's own shader; a ground without a
## shader gets a sand ribbon with a darker rim along every road line instead.

## The road as it must look, written down: half its width, its lift over the ground in the middle
## and at the edge, and its two swatches.
const HALF_M: float = 1.5
const MIDDLE_LIFT_M: float = 0.08
const EDGE_LIFT_M: float = 0.025
const SAND := Color("#F0CD8C")
const RIM := Color("#C58F55")


func _near(a: Color, b: Color) -> bool:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) <= 1.0 / 255.0


func test_bands_are_crisp_and_ordered() -> String:
	var bands: Array[Array] = RoadSurface.bands()
	if bands.is_empty() or RoadSurface.reach_m() != HALF_M:
		return "The road reaches %.2f m, not %.2f" % [RoadSurface.reach_m(), HALF_M]
	var edge: float = -HALF_M
	for band: Array in bands:
		if not is_equal_approx(band[0], edge) or band[1] <= band[0]:
			return "The bands leave a gap or overlap at %.2f" % edge
		if band[2] <= 0.0:
			return "The band from %.2f does not lie over the ground" % edge
		edge = band[1]
	if not is_equal_approx(edge, HALF_M):
		return "The bands end at %.2f, not %.2f" % [edge, HALF_M]
	if RoadSurface.reach_m() > BiomeData.ROAD_HALF_M + BiomeData.ROAD_EDGE_M:
		return "The ribbon reaches past the road's reserved strip"
	# Across a straight road: sand to 1.16 m, then the darker rim, and lower the further out.
	var arrays: Array = RoadSurface.line_mesh([Vector2(-8, 0), Vector2(8, 0)], {}, null).surface_get_arrays(0)
	var lifts: Dictionary[float, float] = {}
	for i: int in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		if absf(p.x) > 6.0:
			continue
		var offset: float = snappedf(absf(p.z), 0.01)
		lifts[offset] = p.y - RoadSurface.ground_m(Vector2(p.x, p.z), {}, {})
		var tint: Color = arrays[Mesh.ARRAY_COLOR][i]
		if offset <= 1.16 and not _near(tint, SAND.srgb_to_linear()):
			return "%.2f m from the middle is %s, not sand" % [offset, tint]
		if offset > 1.2 and offset < HALF_M and not _near(tint, RIM.srgb_to_linear()):
			return "%.2f m from the middle is %s, not the rim" % [offset, tint]
	if RIM.get_luminance() >= SAND.get_luminance():
		return "The rim should be darker than the sand"
	var offsets: Array = lifts.keys()
	offsets.sort()
	if offsets != [0.0, 0.45, 1.16, 1.26, 1.5]:
		return "The ribbon's rows lie at %s" % [offsets]
	for i: int in range(1, offsets.size()):
		if lifts[offsets[i]] >= lifts[offsets[i - 1]] or lifts[offsets[i]] <= 0.0:
			return "The ribbon must fall from the middle to the edge and stay over the ground: %s" % [lifts]
	return ""


func test_ribbon_follows_the_ground_and_every_road() -> String:
	var lines: Array[Array] = BiomeData.road_lines()
	if lines.is_empty():
		return "No roads"
	for line: Array in lines:
		var rows: Array[Array] = RoadSurface.samples(line)
		if rows[0][0] != line[0] or rows.back()[0] != line.back():
			return "The ribbon of %s does not run from end to end" % [line]
		for i: int in range(1, rows.size()):
			if (rows[i][0] as Vector2).distance_to(rows[i - 1][0]) > RoadSurface.STEP_M + 0.001:
				return "Ribbon samples are more than %.1f m apart" % RoadSurface.STEP_M
		for corner: Vector2 in line:
			# A rounded bend passes inside its corner, by one metre at the sharpest today.
			if not rows.any(func(row: Array) -> bool: return corner.distance_to(row[0]) < 1.1):
				return "The ribbon misses the corner at %s" % corner
		var mesh: ArrayMesh = RoadSurface.line_mesh(line, {}, null)
		if mesh == null:
			return "A road line has no ribbon"
		var arrays: Array = mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var cache: Dictionary[Vector2i, float] = {}
		# Where the ribbon has a vertex, to the centimetre.
		var laid: Dictionary[Vector2i, bool] = {}
		for k: int in points.size():
			var p: Vector3 = points[k]
			var flat := Vector2(p.x, p.z)
			laid[Vector2i((flat * 100.0).round())] = true
			var lift: float = p.y - RoadSurface.ground_m(flat, {}, cache)
			var bilinear: float = p.y - Terrain.height(flat, {})
			if absf(lift - bilinear) > 0.25:
				return "The drawn ground and Terrain.height part by %.2f m at %s" % [absf(lift - bilinear), p]
			# The mesh keeps each vertex's own distance from the middle in uv.y.
			var offset: float = HALF_M - uv[k].y
			var want: float = lerpf(MIDDLE_LIFT_M, EDGE_LIFT_M, offset * offset / (HALF_M * HALF_M))
			if absf(lift - want) > 0.001:
				return "A ribbon point at %s sits %.3f m over the ground, not %.3f" % [p, lift, want]
			if uv[k].x != (0.0 if offset > HALF_M - 0.001 else 1.0):
				return "The coverage at %s, %.2f m from the middle, is %.1f" % [p, offset, uv[k].x]
			if normals[k].y <= 0.0:
				return "A ribbon face looks down at %s" % p
			for pad: Rect2 in RoadSurface.pad_rects():
				if pad.grow(-0.01).has_point(flat):
					return "The ribbon covers a marker pad at %s" % p
			var gap: float = BiomeData._gap_to(flat, [line])
			if gap > BiomeData.ROAD_HALF_M + BiomeData.ROAD_EDGE_M + 0.03:
				return "A ribbon point at %s is %.2f m off its road" % [p, gap]
		# Every row is there from edge to edge, corners too, but for those beside a pad.
		for row: Array in rows:
			for s: float in [-HALF_M, 0.0, HALF_M]:
				var at: Vector2 = (row[0] as Vector2) + (row[1] as Vector2) * s
				if RoadSurface.pad_rects().any(func(pad: Rect2) -> bool: return pad.grow(1.0).has_point(at)):
					continue
				var spot := Vector2i((at * 100.0).round())
				var found: bool = false
				for dx: int in range(-1, 2):
					for dz: int in range(-1, 2):
						found = found or laid.has(spot + Vector2i(dx, dz))
				if not found:
					return "The ribbon has a hole at %s, %.1f m from the middle" % [at, s]
	return ""


class CountingRoads extends RoadSurface:
	var paints: int = 0

	func _update_mask() -> void:
		paints += 1
		super()


## The game's own ground out of the farm scene, or with `shader` false one that has none, with the
## roads beside it, both ready.
func _roads(shader: bool) -> Node3D:
	var holder := Node3D.new()
	var ground: TerrainGround
	if shader:
		var farm := (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
		ground = farm.get_node("WorldView/WorldViewport/World/Ground") as TerrainGround
		ground.owner = null
		ground.get_parent().remove_child(ground)
		farm.free()
	else:
		ground = TerrainGround.new()
		ground.name = "Ground"
		ground.half_m = 8
		ground.material = StandardMaterial3D.new()
	holder.add_child(ground)
	var surface := CountingRoads.new()
	surface.name = "Roads"
	holder.add_child(surface)
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	return holder


func test_ribbon_in_the_farm_is_display_only() -> String:
	var holder: Node3D = _roads(true)
	var fail: String = _painted_fault(holder)
	holder.free()
	if fail != "":
		return fail
	holder = _roads(false)
	fail = _ribbons_fault(holder)
	holder.free()
	return fail


## In play the roads are the three pictures on the ground's own shader, and nothing else.
func _painted_fault(holder: Node3D) -> String:
	var ground := holder.get_node("Ground") as TerrainGround
	var surface := holder.get_node("Roads") as RoadSurface
	var shader := ground.material as ShaderMaterial
	if shader == null or shader.shader != load("res://assets/shaders/ground.gdshader"):
		return "The farm's Ground has no ground shader to paint on"
	if surface.material != shader:
		return "The roads are not painted on the farm's own ground"
	var wanted: Dictionary[String, Image] = {
		"path_field": DrawnPaths.field_image(), "path_plazas": DrawnPaths.stone_image(), "path_cuts": DrawnPaths.cut_image(),
	}
	for key: String in wanted:
		var texture := shader.get_shader_parameter(key) as Texture2D
		if texture == null or texture.get_image().get_data() != wanted[key].get_data():
			return "The ground does not show the drawn %s" % key
	if surface.get_child_count() != 0:
		return "The painted roads also draw %d nodes" % surface.get_child_count()
	if surface.transform != Transform3D.IDENTITY:
		return "The roads stand off their place"
	var roads := surface as CountingRoads
	var paints: int = roads.paints
	var original: PackedByteArray = roads._mask.get_image().get_data()
	# Paying stone and then announcing the fence should paint once.
	GameState.stone_changed.emit()
	if roads.paints != paints:
		return "Loose stone repainted the road."
	# Headless runs only show the initial image, so require a fresh mask for each repaint.
	roads._mask = null
	GameState.structures_changed.emit()
	if roads.paints != paints + 1 or roads._mask == null or roads._mask.get_image().get_data() != original:
		return "Announcing the fence must repaint once with the same cuts."
	var cell: Vector2i = Terrain.cell_at(Vector2(15.5, -24.5)) # On the frost road.
	var cut: Image = wanted["path_cuts"].duplicate()
	var corner := Vector2i((Vector2(cell * Terrain.CELL_M) + RoadSurface.ORIGIN) * RoadSurface.SCALE)
	cut.fill_rect(Rect2i(corner, Vector2i.ONE * Terrain.CELL_M * RoadSurface.SCALE), Color.WHITE)
	if cut.get_data() == original:
		return "The wall cell was already cut out of the road."
	var held := GameState.stone_pieces
	GameState.stone_pieces = {cell: StonePieces.WALL}
	roads._mask = null
	GameState.stone_changed.emit()
	var covered: bool = roads._mask != null and roads._mask.get_image().get_data() == cut.get_data()
	GameState.stone_pieces = held
	roads._mask = null
	GameState.stone_changed.emit()
	if not covered or roads.paints != paints + 3 or roads._mask == null or roads._mask.get_image().get_data() != original:
		return "A wall must cut the road mask and lifting it must undo the cut."
	return ""


## Without the shader: one ribbon per road line, each exactly line_mesh at its own place.
func _ribbons_fault(holder: Node3D) -> String:
	var ground := holder.get_node("Ground") as TerrainGround
	var surface := holder.get_node("Roads") as RoadSurface
	var lines: Array[Array] = BiomeData.road_lines()
	if surface.get_child_count() != lines.size():
		return "Expected one ribbon per road line, got %d" % surface.get_child_count()
	if not surface.find_children("*", "CollisionObject3D", true, false).is_empty() or not surface.find_children("*", "CollisionShape3D", true, false).is_empty():
		return "The ribbon has collision"
	for i: int in lines.size():
		var mesh := surface.get_node_or_null("Road_%d" % i) as MeshInstance3D
		if mesh == null or mesh.get_child_count() != 0:
			return "Road %d is not one plain ribbon" % i
		if mesh.global_transform != Transform3D.IDENTITY:
			return "%s stands off its road" % mesh.name
		if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return "%s casts a shadow" % mesh.name
		if mesh.material_override != ground.material:
			return "%s does not use the ground's material" % mesh.name
		if _vertices(mesh.mesh) != _vertices(RoadSurface.line_mesh(lines[i], GameState.dug, ground)):
			return "%s is not the ribbon of its road" % mesh.name
	return ""


func _vertices(mesh: Mesh) -> PackedVector3Array:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


func test_dug_cells_cut_the_ribbon() -> String:
	var line: Array = BiomeData.road_lines()[0]
	var mid: Vector2 = (line[0] as Vector2).lerp(line[1], 0.5)
	var cell: Vector2i = Terrain.cell_at(mid)
	var whole: ArrayMesh = RoadSurface.line_mesh(line, {}, null)
	var cut: ArrayMesh = RoadSurface.line_mesh(line, {cell: 1}, null)
	var fail: String = _cut_fault(whole, cut, cell)
	if fail != "":
		return fail
	# The ribbons in the scene follow a dig and a fill, and only near the pit.
	var saved: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var holder: Node3D = _roads(false)
	var surface := holder.get_node("Roads") as RoadSurface
	var before: Array[PackedVector3Array] = []
	for ribbon: MeshInstance3D in surface.get_children():
		before.append(_vertices(ribbon.mesh))
	var far: Mesh = (surface.get_node("Road_%d" % (before.size() - 1)) as MeshInstance3D).mesh
	GameState.dug[cell] = 1
	GameState.terrain_changed.emit()
	fail = _cut_fault(whole, (surface.get_node("Road_0") as MeshInstance3D).mesh, cell)
	if fail == "" and (surface.get_node("Road_%d" % (before.size() - 1)) as MeshInstance3D).mesh != far:
		fail = "A pit under one road rebuilt a road far from it"
	GameState.dug = saved
	GameState.terrain_changed.emit()
	for i: int in before.size():
		var ribbon := surface.get_node_or_null("Road_%d" % i) as MeshInstance3D
		if fail == "" and (ribbon == null or _vertices(ribbon.mesh) != before[i]):
			fail = "Filling the pit did not bring road %d back" % i
	holder.free()
	return fail


func _cut_fault(whole: Mesh, cut: Mesh, cell: Vector2i) -> String:
	if _vertices(cut).size() >= _vertices(whole).size():
		return "A dug cell under the road left the ribbon whole"
	for p: Vector3 in _vertices(cut):
		# A vertex on the cell's border belongs to a quad outside it.
		var inside: Vector2 = Vector2(p.x, p.z) - Vector2(cell) * Terrain.CELL_M
		if Terrain.cell_at(Vector2(p.x, p.z)) == cell and inside.x > 0.01 and inside.y > 0.01:
			return "The ribbon still covers the dug cell at %s" % p
	return ""
