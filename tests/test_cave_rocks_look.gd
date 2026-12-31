extends RefCounted
## Slice 554, second half: the rocks, arches, shores and huts of the cave zones. What is drawn stands on
## the ground, ends in a slope and not a cut edge, fills its solid where a player walks into it, and
## stays within its triangles. Nothing here may be a new solid.

const SEED: int = 424242
const TONES: Array[Color] = [Color(0.4, 0.3, 0.3), Color(0.5, 0.4, 0.4), Color(0.6, 0.5, 0.5)]
const DUST := Color(0.7, 0.5, 0.4)
## Heights at which a walker meets a solid, and how far most of the rock may stand from it there. Over
## a meter up the lower stones already round off to their tops.
const WALK: Dictionary[float, float] = { 0.3: 0.03, 0.7: 0.065, 1.1: 0.17 }
const STEEPEST: float = 1.75  # rise over run at a sheet's outer edge: 60 degrees


# ------------------------------------------------------------------ helpers

## Every triangle corner of one surface, or of all with -1.
func _corners(mesh: Mesh, surface: int = -1) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in mesh.get_surface_count():
		if surface >= 0 and i != surface:
			continue
		var arrays: Array = mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_INDEX] == null:
			out.append_array(points)
			continue
		for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			out.append(points[index])
	return out


## Of a triangle at `i`: twice its area along its outward side (Godot's front faces are clockwise).
func _out(points: PackedVector3Array, i: int) -> Vector3:
	return (points[i + 2] - points[i]).cross(points[i + 1] - points[i])


func _pile_corners(pile: CaveRocks.Pile) -> PackedVector3Array:
	var out := PackedVector3Array()
	for index: int in pile.indices:
		out.append(pile.vertices[index])
	return out


## More than nothing when a closed solid's faces look outward.
func _volume(points: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in range(0, points.size(), 3):
		total += _out(points, i).dot(points[i])
	return total / 6.0


## The points of `mesh` that are painted as white as snow.
func _snow(mesh: Mesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(i)
		if arrays[Mesh.ARRAY_COLOR] == null:
			continue
		var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for j: int in paint.size():
			if minf(paint[j].r, paint[j].g) > 0.8:
				out.append((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[j])
	return out


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points:
		box = box.expand(point)
	return box


## How far a ray from `from` runs along `way` before it meets the front of a triangle.
func _reach(points: PackedVector3Array, from: Vector3, way: Vector3) -> float:
	var best: float = INF
	for i: int in range(0, points.size(), 3):
		if _out(points, i).dot(way) >= 0.0:
			continue
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, way, points[i], points[i + 1], points[i + 2])
		if hit != null:
			best = minf(best, from.distance_to(hit))
	return best


## The rock against the solid `size` about `at` on its `axes` sides, at walking height.
func _fills(points: PackedVector3Array, at: Vector3, size: Vector3, axes: Array[int], what: String) -> String:
	for y: float in WALK:
		var gaps: Array[float] = []
		for axis: int in axes:
			var across: int = 2 - axis
			for out: float in [-1.0, 1.0]:
				for i: int in 21:
					var from := Vector3(0, y, 0)
					from[across] = at[across] + size[across] * (i / 20.0 - 0.5) * 0.84
					from[axis] = at[axis] + out * (size[axis] * 0.5 + 1.0)
					var way := Vector3.ZERO
					way[axis] = -out
					gaps.append(_reach(points, from, way) - 1.0)
		gaps.sort()
		if gaps[0] < -0.01:
			return "%s stands %.2f m out of its solid." % [what, -gaps[0]]
		# A joint between two stones may be deeper than the faces.
		var most: float = gaps[int(gaps.size() * 0.85)]
		if most > WALK[y] or gaps[-1] > 0.6:
			return "%s leaves %.2f m of its solid empty %.1f m up, %.2f at worst." % [what, most, y, gaps[-1]]
	return ""


## The ground sheet `points` faces up, and each edge it does not share with another triangle lies in the
## ground and comes down to it in a slope. What lies below `hidden` may fold over itself.
func _sheet(points: PackedVector3Array, what: String, hidden: float = -INF) -> String:
	var edges: Dictionary = {}
	for i: int in range(0, points.size(), 3):
		var out: Vector3 = _out(points, i)
		if out.length() < 0.00001:
			continue
		var top: float = maxf(points[i].y, maxf(points[i + 1].y, points[i + 2].y))
		if out.y <= 0.0 and top > hidden:
			return "%s has a triangle that faces down near %s." % [what, points[i]]
		for j: int in 3:
			var a: Vector3i = Vector3i((points[i + j] * 1000.0).round())
			var b: Vector3i = Vector3i((points[i + (j + 1) % 3] * 1000.0).round())
			var key: Array = [a, b] if a < b else [b, a]
			if edges.has(key):
				edges.erase(key)
			else:
				edges[key] = out.normalized() if top > hidden else Vector3.UP
	for key: Array in edges:
		for end: Vector3i in key:
			if end.y > 5:
				return "%s ends %.2f m above the ground at %s." % [what, end.y / 1000.0, end]
		var normal: Vector3 = edges[key]
		if Vector2(normal.x, normal.z).length() / normal.y > STEEPEST:
			return "%s ends in an upright edge at %s." % [what, key[0]]
	return ""


func _solids(node: Node) -> int:
	# The mine cart's own blocks stop no player, so they don't count.
	var body := node as CollisionObject3D
	var count: int = 1 if body != null and body.collision_layer != MineCart.PROP_LAYER else 0
	for child: Node in node.get_children():
		count += _solids(child)
	return count


func _arch(width: float, key: int) -> ArrayMesh:
	return CaveRocks.arch(width, TunnelRock.PILLAR_M, TunnelRock.ARCH_LOW_M, TunnelRock.ARCH_HIGH_M, key)


func _block_sizes() -> Array[Vector3]:
	return [Vector3(4, 3, 3), Vector3(2, 2.4, 2), Vector3(6, 3.2, 4), Vector3(8, 3.5, 6)]


## The aquifer shore of a depth or of the hub (0), as the zone builds it: the pools, then the lake.
func _shores(depth: int, day: int) -> Array[ArrayMesh]:
	var held: Dictionary = ZoneDepth.local_layout
	var held_depth: int = ZoneDepth.local_depth
	ZoneDepth.local_depth = depth
	ZoneDepth.local_layout = AquiferDepth.layout(SEED, depth, day) if depth > 0 else {}
	var rects: Array = [AquiferDepth.HUB_POOL] if depth == 0 else ZoneDepth.local_layout["pools"].map(func(pool: Dictionary) -> Rect2i: return pool["rect"])
	var holder := Node3D.new()
	for rect: Rect2i in rects:
		var trim := Node3D.new()
		trim.position.y = AquiferDepth.HUB_WATER_Y - 0.03 if depth == 0 else 0.0
		holder.add_child(trim)
		AquiferLook.add_pool_trim(trim, AquiferDepth.pool_metres({ "rect": rect }), rect, false, false)
	if not (ZoneDepth.local_layout.get("basins", []) as Array).is_empty():
		AquiferLook.add_basin_shore(holder, ZoneDepth.local_layout["basins"], ZoneDepth.local_layout["pools"])
	var out: Array[ArrayMesh] = []
	for mesh: Node in holder.find_children("*", "MeshInstance3D", true, false):
		out.append((mesh as MeshInstance3D).mesh)
	var bodies: int = _solids(holder)
	holder.free()
	ZoneDepth.local_layout = held
	ZoneDepth.local_depth = held_depth
	return out if bodies == 0 else [] as Array[ArrayMesh]


# ------------------------------------------------------------------ the tests

func test_every_stone_and_beam_is_drawn_from_outside() -> String:
	for shape: int in 4:
		var ready: Array = CaveRocks.loose(shape, TONES[0], DUST)
		if _volume(ready[0]) <= 0.01:
			return "Stone %d is drawn inside out." % shape
	var pile := CaveRocks.Pile.new(DUST)
	pile.beam(Vector3(0.2, 0.0, 0.1), Vector3(1.0, 2.0, -0.4), 0.12, TONES[0])
	if _volume(_pile_corners(pile)) <= 0.01:
		return "A beam is drawn inside out."
	pile = CaveRocks.Pile.new(DUST)
	CaveRocks._course(pile, 5, Vector3.ZERO, Vector3(1.0, 0.6, 0.8), 0.07)
	var laid: float = _volume(_pile_corners(pile))
	return "" if laid > 0.35 and laid < 0.48 else "A laid stone fills %.2f of its 0.48 cubic meters." % laid


func test_scree_leans_on_the_wall_and_thins_out_over_the_floor() -> String:
	for shape: int in CaveRocks.HEAPS:
		var mesh: ArrayMesh = CaveRocks.scree(shape, VallesLook.TALUS_TONES, VallesLook.TALUS_DUST)
		var points: PackedVector3Array = _corners(mesh)
		# The slope itself comes first in the mesh. Its back row lies inside the wall.
		var slope := PackedVector3Array()
		var last: float = 0.0
		for i: int in 14 * 6 * 6:
			slope.append(points[i])
		for i: int in range(0, slope.size(), 3):
			if _out(slope, i).y <= 0.0:
				return "Scree %d has a slope triangle that faces down." % shape
			for j: int in 3:
				var p: Vector3 = slope[i + j]
				if absf(p.z - CaveRocks.HEAP_FRONT_M) < 0.001 or absf(p.x) > CaveRocks.HEAP_WIDTH_M * 0.5 + 0.34:
					last = maxf(last, p.y)
		if last > 0.005:
			return "Scree %d ends %.2f m above the floor." % [shape, last]
		var highest: float = 0.0
		for i: int in 41:
			var x: float = (i / 40.0 - 0.5) * CaveRocks.HEAP_WIDTH_M
			for z: float in [0.3, 0.6]:
				var fall: float = (CaveRocks.scree_height(shape, x, z) - CaveRocks.scree_height(shape, x, z + 0.05)) / 0.05
				if fall > STEEPEST:
					return "Scree %d drops off at %.1f, %.1f." % [shape, x, z]
			highest = maxf(highest, CaveRocks.scree_height(shape, x, -CaveRocks.HEAP_BACK_M))
		if highest < 0.9 or _bounds(points).end.z > 1.1:
			return "Scree %d leans %.2f m up its wall and reaches %.2f m out." % [shape, highest, _bounds(points).end.z]
		if points.size() / 3 > 2600:
			return "Scree %d takes %d triangles." % [shape, points.size() / 3]
	return ""


func test_a_fallen_block_fills_its_solid_and_has_a_soft_foot() -> String:
	for size: Vector3 in _block_sizes():
		for key: int in [3, 40, 77]:
			var points: PackedVector3Array = _corners(CaveRocks.block(size, TONES, DUST, key))
			var box: AABB = _bounds(points)
			if not box.size.is_equal_approx(size) or box.get_center().length() > 0.01:
				return "A block of %s is drawn %s large." % [size, box.size]
			for i: int in points.size():
				points[i].y += size.y * 0.5
			var problem: String = _fills(points, Vector3.ZERO, size, [0, 2], "A block of %s (%d)" % [size, key])
			if problem != "":
				return problem
			var level: float = 0.0
			var all: float = 0.0
			for i: int in range(0, points.size(), 3):
				var out: Vector3 = _out(points, i)
				var straight: float = maxf(absf(out.x), maxf(absf(out.y), absf(out.z)))
				all += out.length()
				if points[i].y > CaveRocks.WALK_M and straight > out.length() * 0.9999:
					level += out.length()
			if level > all * 0.1:
				return "A block of %s still has square brick faces (%.2f of it)." % [size, level / all]
			var foot := CaveRocks.Pile.new(DUST)
			CaveRocks._bank(foot, size, key)
			var skirt: PackedVector3Array = _pile_corners(foot)
			for i: int in range(0, skirt.size(), 3):
				if _out(skirt, i).y < 0.0:
					return "The bank round a block faces down."
			var rest: PackedVector3Array = _corners(CaveRocks.block_rubble(size, TONES, DUST, key))
			for p: Vector3 in rest:
				var beyond := Vector2(maxf(0.0, absf(p.x) - size.x * 0.5), maxf(0.0, absf(p.z) - size.z * 0.5))
				if p.y > 0.4 and p.y < CaveRocks.WALK_M and beyond.length() > 0.1:
					return "Rubble by a block of %s stands %.2f m high where a player walks." % [size, p.y]
				if beyond.length() > 0.8:
					return "Rubble by a block of %s lies %.2f m from it." % [size, beyond.length()]
			if (points.size() + rest.size()) / 3 > 6500:
				return "A block of %s takes %d triangles." % [size, (points.size() + rest.size()) / 3]
	return ""


func test_an_arch_fills_its_pillars_and_leaves_the_way_through_open() -> String:
	for width: float in [3.0, 4.0, 6.0, 9.0]:
		for key: int in 2:
			var mesh: ArrayMesh = _arch(width, key)
			var pillars: PackedVector3Array = _corners(mesh, 0)
			for out: float in [-1.0, 1.0]:
				var problem: String = _fills(pillars, Vector3(out * width * 0.5, 0, 0), Vector3(TunnelRock.PILLAR_M, 1, 2.0), [2], "A pillar")
				if problem != "":
					return problem
			var inner: float = (width - TunnelRock.PILLAR_M) * 0.5
			var highest: float = 0.0
			for p: Vector3 in _corners(mesh):
				highest = maxf(highest, p.y)
				if absf(p.x) < inner - 0.02 and p.y < TunnelRock.ARCH_LOW_M - 0.01:
					return "Rock hangs in the way through an arch at %s." % p
			if highest < TunnelRock.ARCH_HIGH_M:
				return "An arch is only %.2f m high." % highest
			if _corners(mesh).size() / 3 > 4500 or mesh.get_surface_count() != 3:
				return "An arch takes %d triangles." % (_corners(mesh).size() / 3)
	return ""


func test_a_support_arch_keeps_the_space_under_it() -> String:
	for span: Vector2 in [Vector2(2.4, 2.4), Vector2(3.0, 2.8)]:
		var holder := Node3D.new()
		TunnelLook.add_support_arch(holder, Vector3.ZERO, span.x, span.y)
		var points: PackedVector3Array = _corners((holder.get_child(0) as MeshInstance3D).mesh)
		var bodies: int = _solids(holder)
		holder.free()
		if bodies != 0:
			return "A support arch became solid."
		for p: Vector3 in points:
			if absf(p.x) < span.x * 0.5 - 0.24 and p.y < span.y - 0.72:
				return "Something stands under a support arch at %s." % p
		if _bounds(points).position.y > 0.0:
			return "A support arch hangs above the floor."
	return ""


func test_rubble_and_scatter_are_broken_stones_on_the_floor() -> String:
	var points: PackedVector3Array = _corners(CaveRocks.rubble(TONES, DUST, TONES[2]))
	if _bounds(points).position.y > 0.0 or points.size() / 3 > 1400:
		return "A rubble pile starts at %.2f m and takes %d triangles." % [_bounds(points).position.y, points.size() / 3]
	for kind: StringName in ZoneScatter.VOXEL_KINDS:
		var size: Vector3 = Vector3(ZoneScatter.RECIPES[kind][1]) / ZoneScatter.PARTS
		var stones: PackedVector3Array = _corners(CaveRocks.scatter(kind, size, TONES, DUST))
		if not _bounds(stones).size.is_equal_approx(size):
			return "%s is drawn %s large, not %s." % [kind, _bounds(stones).size, size]
		var square: int = 0
		for i: int in range(0, stones.size(), 3):
			var out: Vector3 = _out(stones, i).normalized()
			if maxf(absf(out.x), maxf(absf(out.y), absf(out.z))) > 0.9999:
				square += 1
		if square > stones.size() / 3 / 5:
			return "%s is still made of bricks: %d of %d faces are square." % [kind, square, stones.size() / 3]
	return ""


func test_a_pool_has_a_shore_that_slopes_into_the_water_and_the_floor() -> String:
	for depth: int in [0, 2, 3, 4, 5, 6]:
		for day: int in ([5] if depth == 0 else [1, 5, 9]):
			var shores: Array[ArrayMesh] = _shores(depth, day)
			if shores.is_empty():
				return "Depth %d has no shore, or a solid one." % depth
			var count: int = 0
			for mesh: ArrayMesh in shores:
				var film: PackedVector3Array = _corners(mesh, 1)
				# In a tight corner a few of its triangles fold over each other.
				var up: float = 0.0
				var down: float = 0.0
				for i: int in range(0, film.size(), 3):
					up += maxf(0.0, _out(film, i).y)
					down -= minf(0.0, _out(film, i).y)
				if down > up * 0.05:
					return "The shelf at depth %d is drawn from below (%.1f of %.1f)." % [depth, down, up]
				var rock: PackedVector3Array = _corners(mesh, 0)
				count += (film.size() + rock.size()) / 3
				if depth == 0:
					# The bank comes before its stones and has as many triangles as the shelf and the margin.
					var problem: String = _sheet(rock.slice(0, film.size()), "The hub pool's bank", AquiferDepth.HUB_WATER_Y + 0.03)
					if problem != "":
						return problem
				var box: AABB = _bounds(rock)
				if box.end.y > 0.55 or box.position.y > -0.01:
					return "A shore at depth %d stands from %.2f to %.2f m." % [depth, box.position.y, box.end.y]
			if count > (12000 if depth == 0 else 34000):
				return "The shores of depth %d take %d triangles on day %d." % [depth, count, day]
	return ""


func test_the_walkway_beside_the_hub_pool_is_clear_of_stones() -> String:
	for mesh: ArrayMesh in _shores(0, 5):
		for p: Vector3 in _corners(mesh, 0):
			for spot: Vector3 in AquiferLook.WALKWAY_SPOTS:
				if p.y > 0.12 and Vector2(p.x, p.z).distance_to(Vector2(spot.x, spot.y)) < 0.6:
					return "A stone stands in the walkway at %s." % p
	return ""


func test_the_huts_and_the_drift_stand_on_the_ground_and_are_not_solid() -> String:
	var holder := Node3D.new()
	MineLook.add_winch_house(holder, Vector3.ZERO)
	PolarCrawl.build_hub_hatch(holder)
	PolarLook.add_snow_drift(holder, Vector3.ZERO, 1.1)
	var bodies: int = _solids(holder)
	var labels: Array = holder.find_children("*", "Label3D", true, false).map(func(label: Node) -> String: return (label as Label3D).text)
	holder.free()
	if bodies != 0 or labels != ["WINCH HOUSE", "DRILL HUT"]:
		return "The huts have %d solids and read %s." % [bodies, labels]
	var house: AABB = _bounds(_corners(CaveHuts.winch_house()))
	if house.size.x > 2.85 or house.size.z > 2.72 or house.end.y > 2.8 or house.position.y > 0.0:
		return "The winch house grew past its old place: %s." % house
	for mesh: ArrayMesh in [CaveHuts.winch_house(), CaveHuts.drill_hut()]:
		if _corners(mesh).size() / 3 > 9000 or mesh.get_surface_count() > 2:
			return "A hut takes %d triangles in %d surfaces." % [_corners(mesh).size() / 3, mesh.get_surface_count()]
	# The lid is 1.2 m square round (-0.3, -0.3). Over it stand only its hinges and its handle.
	for point: Vector3 in _corners(CaveHuts.drill_hut()):
		if point.y > 0.26 and absf(point.x + 0.3) < 0.6 and absf(point.z + 0.3) < 0.6:
			return "The drill hut covers its hatch at %s." % point
	var snow: PackedVector3Array = _snow(CaveHuts.drill_hut())
	if snow.size() < 300:
		return "The drill hut has almost no snow (%d points)." % snow.size()
	for point: Vector3 in snow:
		if absf(point.x + 0.3) < 0.6 and absf(point.z + 0.3) < 0.6:
			return "Snow lies on the drill hut's hatch at %s." % point
	for radius: float in [1.1, 1.2]:
		var problem: String = _sheet(_corners(CaveHuts.drift(radius)), "A snow drift")
		if problem != "":
			return problem
	return ""


func test_the_heaps_in_valles_are_no_new_solids() -> String:
	var holder := Node3D.new()
	for spot: Array in VallesHub.talus_spots(VallesDepth.plan()):
		VallesLook.add_talus(holder, spot[0], spot[1], spot[2])
	var heaps: int = holder.get_child_count()
	var bodies: int = _solids(holder)
	var block: Node3D = OlympusLook.add_breakdown_block(holder, Vector3.ZERO, Vector3(4, 3, 3))
	var box := (block.get_node("BlockBody").get_child(0) as CollisionShape3D).shape as BoxShape3D
	var solid: Vector3 = box.size
	var grid: Node3D = OlympusLook.add_breakdown_block(holder, Vector3.ZERO, Vector3(4, 3, 4), 0, true)
	var extra: int = _solids(grid)
	holder.free()
	if heaps == 0 or bodies != 0 or extra != 0:
		return "%d heaps, %d solids, %d on a block of the grid." % [heaps, bodies, extra]
	return "" if solid == Vector3(4, 3, 3) else "The solid of a fallen block is %s." % solid
