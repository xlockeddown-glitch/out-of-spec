extends RefCounted
## Slice 927. Check the drawn rock, including the rooms that share its shader.

const Zones := preload("res://tests/test_zone_rock.gd")
const VEINS: Dictionary[String, Color] = {
	"lava_crawl": Color("#ff8a3c"), "ice_crawl": Color("#dff6ff"), "polar_crawl": Color.WHITE,
	"aquifer_crawl": Color("#cfefff"), "singing_cave": Color("#ffc9f2"),
	"olympus_crawl": Color("#ffad73"), "valles_crawl": Color("#ffc08a"),
}


func test_only_the_crawl_mesh_uses_soft_rock() -> String:
	var met_white := false
	for id: String in WalkArea.ids():
		if UmbraStone.post_of(id) > 0 or id == CircusTank.ID:  # these draw their own ground
			continue
		var area: WalkArea = WalkArea.get_area(id)
		var root := Node3D.new()
		CrawlGround.lay(root, area, StandardMaterial3D.new())
		var part := root.get_node_or_null("CrawlGround") as MeshInstance3D
		var skin: ShaderMaterial = part.material_override as ShaderMaterial if part != null else null
		root.free()
		if skin == null or skin.shader == null or skin.shader.resource_path != RockLook.SHADER:
			return "Missing rock material in " + id
		if skin.get_shader_parameter("soft") != (0.0 if id == WhiteWalk.ID else 1.0):
			return "Wrong rock lighting in " + id
		if skin.get_shader_parameter("vein_color") != VEINS.get(id, Color("#e0a860")):
			return "Changed mineral color in " + id
		for key: String in ["warp_m", "lift_m", "flatten"]:
			if skin.get_shader_parameter(key) != 0.0:
				return "%s changes %s on the shared mesh" % [id, key]
		if id == WhiteWalk.ID:
			met_white = true
			if skin.get_shader_parameter("relief") != GroundRelief.picture() or not is_equal_approx(float(skin.get_shader_parameter("relief_deep")), 0.42):
				return "The White Walk lost its ground relief"
			var floor_tint := Color(0.55, 0.42, 0.33)
			var gain: float = clampf(0.17 / floor_tint.srgb_to_linear().get_luminance(), 1.0, 2.4)
			if not is_equal_approx(float(skin.get_shader_parameter("painted_gain")), gain):
				return "The White Walk changed its painted light"
			if skin.get_shader_parameter("painted") != 1.0 or skin.get_shader_parameter("roughness_value") != null:
				return "The White Walk changed its finish"
	return "" if met_white else "The White Walk was skipped"


func test_zone_rocks_and_ledges_keep_their_shader_default() -> String:
	var depths: Array[int] = [0]
	return Zones.new()._with_rocks(depths, 1, func(built: Array[Array]) -> String:
		for entry: Array in built:
			var rock: TunnelRock = entry[2]
			var skin: ShaderMaterial = RockLook.skin(rock)
			# Headless materials return null for a uniform left at its shader default.
			if skin == null or not skin.shader.code.contains("uniform float soft = 0.0;"):
				return "Missing rock shader or changed default in " + str(entry[0])
			var value: Variant = skin.get_shader_parameter("soft")
			if value != null and value != 0.0:
				return "Soft rock on zone blocks in " + str(entry[0])
			var ledge := rock.get_node_or_null("Blocks/Ledge") as MultiMeshInstance3D
			if ledge != null and (ledge.multimesh.mesh as PrimitiveMesh).material != skin:
				return "The ledge has different rock in " + str(entry[0])
		return "" if built.size() == RockLook.DRAWN.size() else "Missing zone rocks")


## Record where the builder put each wall in the shared surface. Rubble and laid
## floors come first. Channel banks, nook roofs and ice points are separate props.
class RockGrid extends CrawlGround:
	var starts: Dictionary[Vector2i, int] = {}
	var corners: Array[Vector2i] = []
	var loose: Array[Vector2i] = []
	var heights: PackedFloat32Array

	func _rock_field(cells: Array[Vector2i], tops: PackedFloat32Array) -> void:
		heights = tops
		for i: int in cells.size():
			if _area.char_at(cells[i]) == WalkArea.WALL:
				starts[cells[i]] = _index.size() + i * 6 * SIDES * SIDES
		super._rock_field(cells, tops)

	func _plump(at: Vector3, size: float, tint: Color, close_base: bool) -> void:
		var begin: int = _index.size()
		super._plump(at, size, tint, close_base)
		var span := Vector2i(begin, _index.size())
		if close_base:
			corners.append(span)
		else:
			loose.append(span)


const STEPS: int = 6
const CELL_INDICES: int = STEPS * STEPS * 6
# The old loose stones lay up to 0.1 m in, with radius 0.13 m, stretched by 1.35 and 1.1.
const LOOSE_M: float = 0.1 + 0.13 * 1.35 * 1.1


func test_the_wall_surface_has_no_seams_or_overhang() -> String:
	var seams := 0
	var corners := 0
	var loose := 0
	for id: String in WalkArea.ids():
		if id == WhiteWalk.ID or id in CrawlGround.PLATED or UmbraStone.post_of(id) > 0:
			continue
		var area: WalkArea = WalkArea.get_area(id)
		var grid := RockGrid.new()
		var ground: ArrayMesh = grid._build(area).ground
		if grid.starts.is_empty():
			continue
		var root := Node3D.new()
		CrawlGround._show(root, "CrawlGround", ground, CrawlGround._skin(area))
		var part := root.get_node("CrawlGround") as MeshInstance3D
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = part.transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		root.free()
		if vertices.is_empty() or normals.size() != vertices.size() or index.is_empty():
			return "Missing rock surface in " + id
		for i: int in vertices.size():
			if not vertices[i].is_finite() or not normals[i].is_finite() or absf(normals[i].length() - 1.0) > 0.001:
				return "%s has a bad point or normal at %d" % [id, i]
		var broad: FastNoiseLite = MoonGround._noise(71, 0.09)
		var lumps: FastNoiseLite = MoonGround._noise(72, 0.32)
		var origin: Vector3 = area.cell_to_world(Vector2i.ZERO) - Vector3(1, 0, 1)
		var spans: Array[Vector2i] = grid.corners.duplicate()
		for cell: Vector2i in grid.starts:
			var start: int = grid.starts[cell]
			spans.append(Vector2i(start, start + CELL_INDICES))
			var center: Vector3 = vertices[_grid_point(index, start, 3, 3)]
			var home: Vector3 = area.cell_to_world(cell)
			var top: float = grid._top_at(grid.heights, cell.x, cell.y)
			var high: float = _old_center(area, cell, top, lumps.get_noise_2d(home.x, home.z), broad.get_noise_2d(home.x, home.z))
			if absf(center.y - high) > 0.001:
				return "%s moved the crown of %s to %s" % [id, cell, center]
			for side: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				if not grid.starts.has(cell + side):
					continue
				var other: int = grid.starts[cell + side]
				for step: int in STEPS + 1:
					var off := Vector2i(side.y, side.x) * step
					var a: int = _grid_point(index, start, off.x + side.x * STEPS, off.y + side.y * STEPS)
					var b: int = _grid_point(index, other, off.x, off.y)
					if vertices[a].distance_to(vertices[b]) > 0.0001 or normals[a].dot(normals[b]) < 0.9999:
						return "%s has a seam between %s and %s at %s" % [id, cell, cell + side, vertices[a]]
					if vertices[a].y > 0.1:
						seams += 1
		var why: String = _clearance(area, spans, index, vertices, 0.0)
		if why == "":
			why = _clearance(area, grid.loose, index, vertices, LOOSE_M)
		if why != "":
			return why
		var before: int = grid.starts.size() * 72 + grid.corners.size() * 18
		var drawn: int = 0
		for span: Vector2i in spans:
			drawn += (span.y - span.x) / 3
		if drawn > before * 1.1:
			return "%s has %d wall triangles, up from %d" % [id, drawn, before]
		corners += grid.corners.size()
		loose += grid.loose.size()
	if seams == 0 or corners == 0 or loose == 0:
		return "Missed the shared edges, the corner stones or the loose stones"
	return ""


## A single diagonal opening turns the whole slope. With two, the center
## is already on the far slope, a little below the top.
func _old_center(area: WalkArea, cell: Vector2i, top: float, small: float, big: float) -> float:
	var high: float = top * (1.0 + 0.3 * small + 0.25 * big)
	var away := 2.0
	var openings := 0
	for side: Vector2i in CrawlGround.AROUND:
		if area.char_at(cell + side) != WalkArea.WALL:
			openings += 1
			away = minf(away, Vector2(side).length())
	if not area.id.ends_with("_crawl"):
		return high - 2.0 * pow(maxf(0.0, away - 1.3), 2.0)
	if openings == 1:
		return high
	return lerpf(high, -0.3 * (1.0 + small), pow(clampf((away - 1.25) / 0.75, 0.0, 1.0), 1.6))


## Both ways of splitting a square put a, b, d and c in slots 0, 1, 4 and 5.
func _grid_point(index: PackedInt32Array, start: int, x: int, z: int) -> int:
	var base: int = start + 6 * (mini(z, STEPS - 1) * STEPS + mini(x, STEPS - 1))
	if z == STEPS:
		return index[base + (4 if x == STEPS else 5)]
	return index[base + (1 if x == STEPS else 0)]


func _clearance(area: WalkArea, spans: Array[Vector2i], index: PackedInt32Array, vertices: PackedVector3Array, allowed: float) -> String:
	for span: Vector2i in spans:
		for i: int in range(span.x, span.y):
			var at: Vector3 = vertices[index[i]]
			var cell: Vector2i = area.world_to_cell(at)
			if area.is_solid(cell):
				continue
			var off: Vector3 = (at - area.cell_to_world(cell)).abs()
			var inside: float = 1.0 - maxf(off.x, off.z)
			if inside > allowed + 0.0001:
				return "%s rock at %s reaches %.4f m into %s" % [area.id, at, inside, cell]
	return ""


## The White Walk has a rectangular rim, one floor color, and loose stones.
## Replay those parts of the pre-927 builder to get an independent fingerprint
## with this engine's noise, RNG and mesh packing.
class WhiteReference extends CrawlGround:
	func _rock_field(cells: Array[Vector2i], tops: PackedFloat32Array) -> void:
		if _far.is_empty():
			_measure()
		var broad: FastNoiseLite = MoonGround._noise(71, 0.09)
		var lumps: FastNoiseLite = MoonGround._noise(72, 0.32)
		var row: int = _wide * 6 + 1
		var corner: Vector3 = _area.cell_to_world(Vector2i.ZERO) - Vector3(1, 0, 1)
		var slot := PackedInt32Array()
		slot.resize(row * (_deep * 6 + 1))
		slot.fill(-1)
		var seen := PackedFloat32Array()
		var spots := PackedInt32Array()
		var wall := Color(0.36, 0.28, 0.24)
		var floor_tint := Color(0.55, 0.42, 0.33)
		for cell: Vector2i in cells:
			var walled: bool = _area.char_at(cell) == "#"
			var near: Array[PackedFloat32Array] = []
			for side: int in 8:
				if (_area.char_at(cell + AROUND[side]) == "#") != walled:
					near.append(_far[side])
			for j: int in 7:
				for i: int in 7:
					var spot: int = (cell.y * 6 + j) * row + cell.x * 6 + i
					if slot[spot] >= 0:
						continue
					var at := Vector3(corner.x + (cell.x * 6 + i) * STEP, 0.0, corner.z + (cell.y * 6 + j) * STEP)
					var away := 2.0
					for far: PackedFloat32Array in near:
						away = minf(away, far[j * 7 + i])
					var big: float = broad.get_noise_2d(at.x, at.z)
					var small: float = lumps.get_noise_2d(at.x, at.z)
					var form: float = 0.5 * big + 0.3 * small
					at.y = clampf(form / 14.0 - 0.036 * 0.5, -0.036, 0.0)
					var light: float = form
					var tint: Color
					if walled:
						var up: float = smoothstep(0.0, 0.72, away - 0.16 * clampf(0.5 + small, 0.0, 1.0))
						var high: float = _top_at(tops, (at - corner).x / WalkArea.CELL_M - 0.5, (at - corner).z / WalkArea.CELL_M - 0.5) * (1.0 + 0.3 * small + 0.25 * big)
						at.y = lerpf(at.y, high, up)
						at.y -= 2.0 * pow(maxf(0.0, away - 1.3), 2.0)
						light = lerpf(form, at.y, up)
						tint = wall.lightened(clampf(0.18 * up + 0.35 * small, 0.0, 0.36)).darkened(0.35 * (1.0 - smoothstep(0.0, 0.5, up)))
					else:
						tint = floor_tint.lightened(clampf(0.22 * form, 0.0, 0.12)).darkened(clampf(-0.3 * form, 0.0, 0.14) + 0.30 * (1.0 - smoothstep(0.0, 0.55, away)))
					slot[spot] = _verts.size()
					spots.append(spot)
					_verts.append(at)
					_tints.append(tint)
					seen.append(light)
		for k: int in spots.size():
			var spot: int = spots[k]
			var west: float = seen[slot[spot - 1]] if spot % row > 0 else seen[k]
			var east: float = seen[slot[spot + 1]] if spot % row < row - 1 else seen[k]
			var north: float = seen[slot[spot - row]] if spot >= row else seen[k]
			var south: float = seen[slot[spot + row]] if spot + row < slot.size() else seen[k]
			_normals.append(Vector3(west - east, STEP * 2.0, north - south).normalized())
		for cell: Vector2i in cells:
			for j: int in 6:
				for i: int in 6:
					var spot: int = (cell.y * 6 + j) * row + cell.x * 6 + i
					var a: int = slot[spot]
					var b: int = slot[spot + 1]
					var c: int = slot[spot + row]
					var d: int = slot[spot + row + 1]
					_index.append_array([a, b, c, b, d, c] if (i + j) % 2 == 0 else [a, b, d, a, d, c])
		for cell: Vector2i in cells:
			if _area.char_at(cell) != ".":
				continue
			for side: int in 4:
				if _area.char_at(cell + AROUND[side]) != "#" or _rng.randf() < 0.45:
					continue
				var out := Vector3(AROUND[side].x, 0.0, AROUND[side].y)
				for k: int in _rng.randi_range(1, 3):
					var size: float = _rng.randf_range(0.05, 0.13)
					var at: Vector3 = _area.cell_to_world(cell) + out * (1.0 - _rng.randf_range(0.0, 0.10)) + Vector3(out.z, 0.0, out.x) * _rng.randf_range(-0.85, 0.85)
					var color: Color = wall.lightened(_rng.randf_range(0.05, 0.25))
					MoonGround._stone(_verts, _normals, _tints, _index, at - Vector3.UP * 0.03, size, color, _rng)


func test_white_walk_matches_the_original_rock() -> String:
	var area: WalkArea = WalkArea.get_area(WhiteWalk.ID)
	var reference: ArrayMesh = WhiteReference.new()._build(area).ground
	var root := Node3D.new()
	CrawlGround.lay(root, area, null)
	var drawn := root.get_node("CrawlGround") as MeshInstance3D
	var mesh: Mesh = drawn.mesh
	var placed: Transform3D = drawn.transform
	root.free()
	if placed != Transform3D.IDENTITY or mesh.get_surface_count() != 1:
		return "The White Walk rock moved or changed batches"
	var before: Array = reference.surface_get_arrays(0)
	var now: Array = mesh.surface_get_arrays(0)
	# Total vertex count recorded independently in test_crawl_water_look.gd.
	if (now[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() != 14161:
		return "The White Walk has a different number of rock points"
	for channel: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
		if before[channel] != now[channel]:
			return "White Walk rock changed in mesh channel %d" % channel
	return ""


# --- The three standing stones ------------------------------------------------------

const Visits := preload("res://tests/test_umbra_stone_scene.gd")
const Surfaces := preload("res://tests/test_crawl_water_look.gd")
const SOLIDS: Dictionary[String, Vector3] = {
	"SocietyRover": Vector3(1.75, 1.45, 2.4), "Shelf": Vector3(0.5, 1.2, 0.3),
}
const FEET: Dictionary[String, Array] = {
	"SocietyRover": [Vector2(-0.709, -0.8), Vector2(0.709, -0.8), Vector2(-0.709, 0.8), Vector2(0.709, 0.8)],
	"Shelf": [Vector2(-0.206, 0), Vector2(0.206, 0)],
	"SunCard": [Vector2(-0.33, 0.03), Vector2(0.33, 0.03), Vector2(0, -0.45)],
}


func test_each_stone_has_its_own_grounded_camp() -> String:
	var seen: Array[Mesh] = []
	var visits := Visits.new()
	return await visits._at_each(_camp.bind(seen))


func _camp(scene: WalkAreaScene, place: UmbraStonePlace, post: int, seen: Array[Mesh]) -> String:
	if place == null or place.post != post:
		return "Missing stone place"
	if place._meter == null or place._meter != place.get_node_or_null("Shelf/Meter"):
		return "Wrong meter node"
	for out: bool in [false, true]:
		GameState.umbra_state["out"] = 1 << post if out else 0
		GameState.umbra_changed.emit()
		if place._meter.is_visible_in_tree() != out:
			return "The meter did not follow its shelf"
	var ground := place.get_node_or_null("Ground") as MeshInstance3D
	if ground == null or ground.mesh == null:
		return "Missing ground"
	var terrain := TriangleMesh.new()
	terrain.create_from_faces(ground.global_transform * ground.mesh.get_faces())
	var sites: Dictionary[String, Vector3] = {
		"SocietyRover": scene.area.cell_to_world(UmbraStone.ROVER),
		"Shelf": scene.area.cell_to_world(UmbraStone.SHELF) + Vector3(0, 0, -0.65),
		"SunCard": scene.area.cell_to_world(UmbraStone.CARD) + Vector3(0, 0, -0.6),
	}
	for key: String in sites:
		var part := place.get_node_or_null(key) as Node3D
		var site: Vector3 = sites[key]
		site.y = UmbraStonePlace.height(Vector2(site.x, site.z), post)
		if part == null or not part.position.is_equal_approx(site):
			return "Moved or missing " + key
		var why: String = _fitting(part, key, terrain, seen)
		if why != "":
			return why
	var clicks: Dictionary[String, Vector2i] = {"umbra:meter": UmbraStone.SHELF, "umbra:now": UmbraStone.CARD}
	for key: String in clicks:
		var target: Clickable = place.click if key == "umbra:meter" else place._card_click
		if not scene._interactions.has(key) or target == null or scene._interactions[key][1] != target:
			return "Lost the click for " + key
		var at: Vector3 = scene.area.cell_to_world(clicks[key]) + Vector3.UP
		if not target.position.is_equal_approx(at) or target.clicked.get_connections().is_empty() or target.hint.is_empty():
			return "Moved or disconnected " + key
	var reading: String = _reading(place._meter)
	return _lamps_and_budget(place) if reading == "" else reading


func _fitting(part: Node3D, key: String, terrain: TriangleMesh, seen: Array[Mesh]) -> String:
	var solids: Array[Node] = part.find_children("*", "CollisionShape3D", true, false)
	var bounds := AABB()
	if SOLIDS.has(key):
		if solids.size() != 1 or not part.has_node("Solid") or solids[0].get_parent() != part.get_node("Solid"):
			return "Missing or extra solid on " + key
		var holder := solids[0] as CollisionShape3D
		var box := holder.shape as BoxShape3D
		if box == null or box.size != SOLIDS[key] or holder.position != Vector3.UP * box.size.y * 0.5:
			return "Changed solid on " + key
		bounds = (holder.global_transform * AABB(-box.size * 0.5, box.size)).grow(0.05)
	elif not solids.is_empty():
		return "The Sun card has a new solid"
	var shape := part.get_node_or_null("Shape") as MeshInstance3D
	if shape == null or not shape.is_visible_in_tree() or shape.mesh == null or shape.mesh in seen:
		return "Missing shape or a mesh borrowed from another post on " + key
	seen.append(shape.mesh)
	var checks := Surfaces.new()
	var feet := PackedVector2Array(FEET[key])
	var lowest := PackedVector3Array()
	lowest.resize(feet.size())
	lowest.fill(Vector3.ONE * INF)
	var all_low := Vector3.ONE * INF
	for shown: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
		if shown.mesh == null or shown.mesh.get_surface_count() != 1:
			return "Missing batch on " + key
		var problem: String = checks._broken(shown.mesh)
		if problem != "":
			return "%s/%s %s" % [key, shown.name, problem]
		var points: PackedVector3Array = shown.global_transform * shown.mesh.get_faces()
		for at: Vector3 in points:
			if SOLIDS.has(key) and not bounds.has_point(at):
				return "%s/%s goes outside its solid at %s" % [key, shown.name, at]
			if shown != shape:
				continue
			if at.y < all_low.y:
				all_low = at
			var local: Vector3 = part.to_local(at)
			if local.y > 0.12:
				continue
			for i: int in feet.size():
				if Vector2(local.x, local.z).distance_to(feet[i]) < 0.15 and at.y < lowest[i].y:
					lowest[i] = at
	lowest.append(all_low)
	for foot: Vector3 in lowest:
		if not foot.is_finite():
			return "Missing foot on " + key
		var hit: Dictionary = terrain.intersect_ray(foot + Vector3.UP * 2.0, Vector3.DOWN)
		if hit.is_empty() or absf(foot.y - (hit.position as Vector3).y) > 0.03:
			return "%s foot at %s misses the drawn ground" % [key, foot]
	return ""


## The red hand still runs from the old pin to the old reading.
func _reading(meter: MeshInstance3D) -> String:
	var arrays: Array = meter.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = meter.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var pin: Vector3 = (meter.get_parent() as Node3D).to_global(Vector3(0, 1.15, 0.075))
	var tip: Vector3 = pin + Vector3(0.05, 0.06, 0)
	var start := false
	var end := false
	for i: int in colors.size():
		if colors[i].r < 0.8 or colors[i].g > 0.4 or colors[i].b > 0.2:
			continue
		start = start or points[i].distance_to(pin) < 0.008
		end = end or points[i].distance_to(tip) < 0.008
	return "" if start and end else "The dial shows a different reading"


func _lamps_and_budget(place: UmbraStonePlace) -> String:
	var lights: Array[Node] = place.find_children("*", "Light3D", true, false)
	if lights.size() != 1 or lights[0] != place.sun:
		return "Expected only the Sun at the stone"
	if place.find_children("RingLamp*", "MeshInstance3D", false, false).size() != 10:
		return "Wrong lamp count"
	for i: int in 10:
		var lamp := place.get_node_or_null("RingLamp%d" % i) as MeshInstance3D
		var angle: float = TAU * (i + 0.5) / 10.0
		var at := Vector3(sin(angle), 0, cos(angle)) * 5.0
		at.y = UmbraStonePlace.height(Vector2(at.x, at.z), place.post) + 0.15
		if lamp == null or not lamp.position.is_equal_approx(at) or lamp.material_override != TunnelLook.glow_mat(UmbraCamp.LAMP, 1.8):
			return "Missing, moved or unlit lamp %d" % i
	var total := 0
	var stone := 0
	for shown: MeshInstance3D in place.find_children("*", "MeshInstance3D", true, false):
		if shown.mesh == null or shown.mesh.get_surface_count() == 0:
			return "Empty mesh on " + str(shown.name)
		var triangles: int = shown.mesh.get_faces().size() / 3
		if shown.name == &"Stone":
			stone = triangles
		total += triangles
	if stone == 0 or stone > 6000 or total > 40000:
		return "%d triangles on the stone, %d in the place" % [stone, total]
	return ""
