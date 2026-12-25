extends RefCounted
## The ice sheets, the frost and the aquifer pools have real form (slice 636): slippery ice covers just the
## slippery cells, frost can't be taken for it, and a rock shore hides the straight edge of a pool's slab.

const SEED: int = 424242
const CELL_M: float = TunnelRock.CELL_M
## The game's camera looks down along (-1, -1, -1), so what stands `y` high hides the ground this far behind it.
const LEAN := Vector2(1.0, 1.0)


## Every triangle of some meshes, seen along one direction, sorted into squares of ground for a quick look-up.
class View extends RefCounted:
	const SQUARE_M: float = 0.5
	var lean: Vector2
	var corners: Array[PackedVector2Array] = []
	var heights: Array[Vector3] = []
	var colors: Array[PackedColorArray] = []
	var squares: Dictionary[Vector2i, PackedInt32Array] = {}

	func _init(leaning: Vector2 = Vector2.ZERO) -> void:
		lean = leaning

	func add(mesh: Mesh, at: Vector3, plain: Color = Color.WHITE, surface: int = -1, turn: Basis = Basis.IDENTITY) -> void:
		for s: int in mesh.get_surface_count():
			if surface >= 0 and s != surface:
				continue
			var arrays: Array = mesh.surface_get_arrays(s)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var tones := PackedColorArray()
			if arrays[Mesh.ARRAY_COLOR] != null:
				tones = arrays[Mesh.ARRAY_COLOR]
			var order := PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] != null:
				order = arrays[Mesh.ARRAY_INDEX]
			else:
				order = PackedInt32Array(range(points.size()))
			for i: int in range(0, order.size(), 3):
				var flat := PackedVector2Array()
				var high := Vector3.ZERO
				var tone := PackedColorArray()
				for c: int in 3:
					var point: Vector3 = turn * points[order[i + c]] + at
					flat.append(Vector2(point.x, point.z) - lean * point.y)
					high[c] = point.y
					tone.append(tones[order[i + c]] if not tones.is_empty() else plain)
				if absf((flat[1] - flat[0]).cross(flat[2] - flat[0])) < 1e-7:
					continue
				var low: Vector2 = flat[0].min(flat[1]).min(flat[2])
				var top: Vector2 = flat[0].max(flat[1]).max(flat[2])
				for y: int in range(floori(low.y / SQUARE_M), floori(top.y / SQUARE_M) + 1):
					for x: int in range(floori(low.x / SQUARE_M), floori(top.x / SQUARE_M) + 1):
						if not squares.has(Vector2i(x, y)):
							squares[Vector2i(x, y)] = PackedInt32Array()
						squares[Vector2i(x, y)].append(corners.size())
				corners.append(flat)
				heights.append(high)
				colors.append(tone)

	## What lies at `at`, from the top down: [height, color].
	func hits(at: Vector2) -> Array[Array]:
		var out: Array[Array] = []
		for i: int in squares.get(Vector2i((at / SQUARE_M).floor()), PackedInt32Array()):
			var p: PackedVector2Array = corners[i]
			var whole: float = (p[1] - p[0]).cross(p[2] - p[0])
			var b: float = (at - p[0]).cross(p[2] - p[0]) / whole
			var c: float = (p[1] - p[0]).cross(at - p[0]) / whole
			var a: float = 1.0 - b - c
			if minf(a, minf(b, c)) < -0.0001:
				continue
			var tone: PackedColorArray = colors[i]
			out.append([heights[i].dot(Vector3(a, b, c)), tone[0] * a + tone[1] * b + tone[2] * c])
		out.sort_custom(func(one: Array, two: Array) -> bool: return one[0] > two[0])
		return out

	## The color seen at `at` over a floor of color `ground`.
	func seen(at: Vector2, ground: Color) -> Color:
		var stack: Array[Array] = hits(at)
		stack.reverse()
		var out: Color = ground
		for hit: Array in stack:
			var tone: Color = hit[1]
			out = out.lerp(Color(tone, 1.0), clampf(tone.a, 0.0, 1.0))
		return out


# ------------------------------------------------------------------ helpers

## How far apart two colors are in lightness, as a screen reader's contrast: 1 is the same.
func _contrast(one: Color, two: Color) -> float:
	var a: float = one.srgb_to_linear().get_luminance() + 0.05
	var b: float = two.srgb_to_linear().get_luminance() + 0.05
	return maxf(a, b) / minf(a, b)


## The palest the ice caves' floor is ever drawn. IceRock paints a block white, pale or blue (1, 2 and 2 of
## five) by 0.36 to 0.58, and the cute look's rock draws each block nine tenths as the mean of them all.
func _palest_floor() -> Color:
	var paint: Color = IceLook.FROST_WHITE * 0.2 + IceLook.ICE_PALE * 0.4 + IceLook.ICE_BLUE * 0.4
	var mean: Color = TunnelRock.BASALT_FLOOR.lerp(paint, 0.47)
	return mean.lerp(TunnelRock.BASALT_FLOOR.lerp(IceLook.FROST_WHITE, 0.58), 0.12) * IceLook.ROCK_TINT


func _mean(view: View, box: Rect2, step: float, ground: Color) -> Color:
	var sum := Color(0, 0, 0, 0)
	var many: int = 0
	for y: int in int(box.size.y / step):
		for x: int in int(box.size.x / step):
			sum += view.seen(box.position + (Vector2(x, y) + Vector2.ONE * 0.5) * step, ground)
			many += 1
	return Color(sum.r / many, sum.g / many, sum.b / many)


func _same(one: Mesh, two: Mesh) -> bool:
	if one.get_surface_count() != two.get_surface_count():
		return false
	for s: int in one.get_surface_count():
		if one.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] != two.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] \
				or one.surface_get_arrays(s)[Mesh.ARRAY_COLOR] != two.surface_get_arrays(s)[Mesh.ARRAY_COLOR]:
			return false
	return true


## The slippery cells of real floors, then small shapes of every sort: alone, in line, round a corner, by a corner.
func _sheets() -> Array[Array]:
	var out: Array[Array] = []
	for day: int in range(1, 4):
		out.append(IceSlick.slick_cells(SEED, 1, day))
	for at: Vector2i in [Vector2i(3, 5), Vector2i(12, 8), Vector2i(17, 2)]:
		for shape: Array in [[Vector2i.ZERO], [Vector2i.ZERO, Vector2i.RIGHT], [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN],
				[Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE], [Vector2i.ZERO, Vector2i.ONE]]:
			var cells: Array[Vector2i] = []
			for cell: Vector2i in shape:
				cells.append(cell + at)
			out.append(cells)
	return out


## Draws one pool as the zone does and gives its slab, then the shore's meshes: [node, place].
func _pool(rect: Rect2i, id: String, kind: String) -> Dictionary:
	var zone := FloodedAquifer.new()
	zone._water = Node3D.new()
	zone.add_child(zone._water)
	zone._draw_pool({ "rect": rect, "drained": kind == "drained", "depth_m": 0.4 if kind == "shallow" else 1.0 }, id)
	var out: Dictionary = { "zone": zone, "slab": zone._water.get_node("Pool_" + id), "shore": [] as Array[MeshInstance3D] }
	for part: Node in zone._water.get_node("PoolTrim_" + id).find_children("*", "MeshInstance3D", true, false):
		out["shore"].append(part)
	return out


func _place(part: MeshInstance3D) -> Vector3:
	return part.position + (part.get_parent() as Node3D).position


## The hub's pool and those of two floors.
func _pools() -> Array[Array]:
	var out: Array[Array] = [[AquiferDepth.HUB_POOL, ""]]
	for depth: int in [1, 3]:
		for pool: Dictionary in AquiferDepth.layout(SEED, depth, 1)["pools"]:
			out.append([pool["rect"], "p%d" % out.size()])
	return out


# ------------------------------------------------------------------ the ice

func test_ice_is_drawn_on_every_slippery_cell_and_on_no_other() -> String:
	var many: int = 0
	for cells: Array in _sheets():
		var slick: Array[Vector2i] = []
		slick.assign(cells)
		many += slick.size()
		var view := View.new()
		for cell: Vector2i in slick:
			var mesh: ArrayMesh = IceSheets.slick_mesh(cell, slick)
			view.add(mesh, Vector3(cell.x, 0, cell.y) * CELL_M)
			for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				var at: Vector2 = Vector2(point.x, point.z) + Vector2(cell) * CELL_M
				var off: float = INF
				for other: Vector2i in slick:
					off = minf(off, ((at - Vector2(other) * CELL_M).abs() - Vector2.ONE * CELL_M * 0.5).max(Vector2.ZERO).length())
				if off > IceSheets.OVER_M + 0.001:
					return "the ice of %s reaches %.2f m over a floor that isn't slippery." % [cell, off]
				if point.y < 0.0 or point.y > 0.08:
					return "the ice of %s stands %.3f m high." % [cell, point.y]
		for cell: Vector2i in slick:
			for y: int in 31:
				for x: int in 31:
					var local := (Vector2(x, y) / 30.0 - Vector2.ONE * 0.5) * (CELL_M - 0.002)
					if not view.hits(Vector2(cell) * CELL_M + local).is_empty():
						continue
					var way := Vector2i(1 if local.x > 0.0 else -1, 1 if local.y > 0.0 else -1)
					var gap: Vector2 = Vector2.ONE * CELL_M * 0.5 - local.abs()
					var free_x: bool = not cell + Vector2i(way.x, 0) in slick
					var free_y: bool = not cell + Vector2i(0, way.y) in slick
					if (free_x and gap.x <= IceSheets.SHORT_M) or (free_y and gap.y <= IceSheets.SHORT_M):
						continue
					# A free corner is rounded: bare only outside the circle that leaves CORNER_M of the diagonal.
					var bend: float = (IceSheets.CORNER_M - IceSheets.SHORT_M) / (sqrt(2.0) - 1.0)
					if free_x and free_y and maxf(gap.x, gap.y) < bend and (Vector2.ONE * bend - gap).length() >= bend - IceSheets.SHORT_M:
						continue
					return "%s is slippery %s from its middle, and no ice is drawn there (sheet %s)." % [cell, local, slick]
	return "" if many > 40 else "only %d slippery cells looked at." % many


func test_an_ice_sheet_has_a_natural_line_and_no_seam() -> String:
	for i: int in 12:
		var cell := Vector2i(i * 5 % 17, i * 3)
		var line: PackedVector2Array = IceSheets.outline(cell, [cell] as Array[Vector2i])
		# A square has 3 m of straight side; here no piece of the line stays straight for long.
		var longest: float = 0.0
		for from: int in line.size():
			var run: float = 0.0
			var way: Vector2 = line[(from + 1) % line.size()] - line[from]
			for step: int in line.size():
				var next: Vector2 = line[(from + step + 1) % line.size()] - line[(from + step) % line.size()]
				if absf(way.angle_to(next)) > deg_to_rad(4.0):
					break
				run += next.length()
			longest = maxf(longest, run)
		if longest > 1.2:
			return "the ice of %s has %.2f m of straight side." % [cell, longest]
		var box := Rect2(line[0], Vector2.ZERO)
		var area: float = 0.0
		for p: int in line.size():
			box = box.expand(line[p])
			area += line[p].cross(line[(p + 1) % line.size()]) * 0.5
		if absf(area) > box.get_area() * 0.93:
			return "the ice of %s fills %.0f %% of its box, as a square does." % [cell, 100.0 * absf(area) / box.get_area()]
		for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			var reach: float = 0.0
			for point: Vector2 in line:
				reach = maxf(reach, point.dot(way.normalized()))
			if reach > CELL_M * 0.5 * sqrt(2.0) - 0.08:
				return "the ice of %s has a sharp corner toward %s." % [cell, way]
	# Two neighbors have the same points on the edge they share.
	var pair: Array[Vector2i] = [Vector2i(4, 4), Vector2i(5, 4)]
	var one: PackedVector2Array = IceSheets.outline(pair[0], pair)
	var two: PackedVector2Array = IceSheets.outline(pair[1], pair)
	var shared: int = 0
	for point: Vector2 in one:
		if point.x > CELL_M * 0.5 - 0.001 and absf(point.y) < CELL_M * 0.5 - 0.2:
			var twin: bool = false
			for other: Vector2 in two:
				twin = twin or other.distance_to(point - Vector2(CELL_M, 0)) < 0.001
			if not twin:
				return "the ice of two neighbors comes apart at %s." % point
			shared += 1
	return "" if shared >= 5 else "two neighbors share only %d points." % shared


func test_ice_and_frost_and_the_palest_floor_can_be_told_apart() -> String:
	var ground: Color = _palest_floor()
	for i: int in 4:
		var cell := Vector2i(3 + i * 4, 7 + i)
		var ice := View.new()
		ice.add(IceSheets.slick_mesh(cell, [cell] as Array[Vector2i]), Vector3.ZERO)
		var frost := View.new()
		frost.add(IceSheets.frost_mesh(Vector2(2.4, 1.8), cell), Vector3.ZERO)
		var clear: Color = _mean(ice, Rect2(-0.9, -0.9, 1.8, 1.8), 0.1, ground)
		var rim: Color = _mean(ice, Rect2(-1.4, -0.4, 0.1, 0.8), 0.05, ground)
		var white: Color = _mean(frost, Rect2(-0.6, -0.45, 1.2, 0.9), 0.1, ground)
		for pair: Array in [["ice and frost", clear, white, 1.5], ["the ice and the floor", clear, ground, 1.12], ["the ice's edge and the floor", rim, ground, 1.5],
				["frost and the floor", white, ground, 1.3], ["the ice's edge and its middle", rim, clear, 1.4]]:
			var far: float = _contrast(pair[1], pair[2])
			if far < float(pair[3]):
				return "%s are too alike at %s: %.2f, at least %.2f wanted (%s, %s)." % [pair[0], cell, far, pair[3], pair[1], pair[2]]
		# The ice is blue and the frost white, whatever the light does to both.
		if clear.s < white.s + 0.2:
			return "ice has as little color as frost: %.2f and %.2f." % [clear.s, white.s]
	return ""


func test_ice_and_frost_are_not_solid_and_never_flicker() -> String:
	var host := Node3D.new()
	var cell := Vector2i(6, 6)
	var problem: String = ""
	IceLook.add_slick_patch(host, Vector3.ZERO, cell, [cell] as Array[Vector2i])
	IceLook.add_frost_patch(host, Vector3(3, 0, 0), Vector2(2.4, 1.8), 30.0)
	if not host.find_children("*", "CollisionObject3D", true, false).is_empty() or not host.find_children("*", "CollisionShape3D", true, false).is_empty():
		problem = "ice or frost is solid."
	elif not host.find_children("*", "Light3D", true, false).is_empty():
		problem = "ice or frost brings a light."
	elif host.get_child_count() != 2 or not str(host.get_child(0).name).begins_with("SlickPatch") or not str(host.get_child(1).name).begins_with("FrostPatch"):
		problem = "SlickPatch and FrostPatch have other names."
	host.free()
	# Where a frost patch runs under the ice, the ice is clearly on top: the sheets keep 2 cm apart.
	if problem == "" and IceSheets.ICE_TOP_M - IceSheets.FROST_TOP_M < 0.02:
		problem = "frost and ice lie at nearly the same height."
	return problem


func test_cracks_bubbles_and_shine_stay_inside_the_ice() -> String:
	var shapes: Array[Array] = [[], [Vector2i.RIGHT], [Vector2i.UP, Vector2i.DOWN], [Vector2i.LEFT, Vector2i.DOWN, Vector2i(-1, 1)],
			[Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT], [Vector2i.ONE, Vector2i.LEFT]]
	var places: Array[Vector2i] = [Vector2i(12, 7)]  # alone, its cracks once ran far over the edge
	for y: int in 14:
		for x: int in 24:
			places.append(Vector2i(x, y))
	var many: int = 0
	for shape: Array in shapes:
		var long: float = 0.0
		for cell: Vector2i in places:
			var slick: Array[Vector2i] = [cell]
			for side: Vector2i in shape:
				slick.append(cell + side)
			var line: PackedVector2Array = IceSheets.outline(cell, slick)
			var points: PackedVector3Array = IceSheets.slick_mesh(cell, slick).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var marks: int = 0
			var far: float = 0.0
			for point: Vector3 in points:
				if point.y < 0.0555:
					continue  # the sheet itself, 5 cm high
				marks += 1
				var at := Vector2(point.x, point.z)
				far = maxf(far, at.length())
				# A side is shared where the line runs on the cell's straight edge toward slippery ice.
				var room: float = INF
				var shared: bool = false
				for i: int in line.size():
					var near: float = at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[(i + 1) % line.size()]))
					if near < room:
						room = near
						shared = cell + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][i / 9] in slick
				if not Geometry2D.is_point_in_polygon(at, line):
					return "a crack, bubble or shine of %s lies %.3f m outside its ice (with %s)." % [cell, room, shape]
				if not shared and room < 0.02:
					return "a crack, bubble or shine of %s lies only %.3f m inside the ice's line (with %s)." % [cell, room, shape]
			# Three cracks of two pieces or more, six bubbles of 9 points, the shine of 13.
			if marks < 3 * 2 * 4 + 6 * 9 + 13:
				return "the ice of %s has lost its cracks: %d points." % [cell, marks]
			many += marks
			long += far
		if long / places.size() < 1.3:
			return "the cracks reach only %.2f m from the middle on average (with %s)." % [long / places.size(), shape]
	return "" if many > 200000 else "only %d points looked at." % many


## The points of the line round the ice of `slick` that no other slippery cell shares, on a floor of `grid`.
func _free_line(slick: Array[Vector2i], grid: PackedStringArray) -> PackedVector2Array:
	var out := PackedVector2Array()
	for cell: Vector2i in slick:
		var middle: Vector3 = TunnelRock.at_in(grid, cell)
		var line: PackedVector2Array = IceSheets.outline(cell, slick)
		for i: int in line.size():
			if not cell + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][i / 9] in slick:
				out.append(line[i] + Vector2(middle.x, middle.z))
	return out


## Looks at every place where the drawn ice and frost under `decor` meet. `line` is the ice's free line. Adds to
## `counts`: places with both, points of the line over frost, tufts.
func _meeting(decor: Node3D, line: PackedVector2Array, counts: Array[int]) -> String:
	var ice := View.new()
	var feet := PackedVector2Array()
	for patch: Node3D in decor.find_children("SlickPatch*", "Node3D", true, false):
		var skin: MeshInstance3D = patch.get_child(0)
		ice.add(skin.mesh, patch.position)
		for point: Vector3 in skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			if point.y < 0.001:
				feet.append(Vector2(point.x + patch.position.x, point.z + patch.position.z))
	for patch: Node3D in decor.find_children("FrostPatch*", "Node3D", true, false):
		var frost := View.new()
		frost.add((patch.get_child(0) as MeshInstance3D).mesh, patch.position, Color.WHITE, -1, patch.basis)
		var places := PackedVector2Array()
		var middle := Vector2(patch.position.x, patch.position.z)
		for y: int in range(-34, 35):
			for x: int in range(-34, 35):
				places.append(middle + Vector2(x, y) * 0.05)
		# The rim is the thinnest part of the ice: look just inside its line as well.
		for at: Vector2 in line:
			if at.distance_to(middle) > 2.5 or frost.hits(at).is_empty():
				continue
			counts[1] += 1
			for way: int in 8:
				places.append(at + Vector2.from_angle(TAU * way / 8.0) * 0.004)
			var closed: bool = false
			for foot: Vector2 in feet:
				closed = closed or foot.distance_to(at) < 0.001
			if not closed:
				return "the ice's edge hangs open over the frost at %s." % at
		for at: Vector2 in places:
			var under: Array[Array] = frost.hits(at)
			var over: Array[Array] = ice.hits(at)
			if under.is_empty() or over.is_empty():
				continue
			counts[0] += 1
			if float(over[-1][0]) < float(under[0][0]) + 0.008:
				return "the ice stands %.3f m and the frost %.3f m high at %s." % [over[-1][0], under[0][0], at]
		for part: Node in patch.get_children().slice(1):
			counts[2] += 1
			var tuft: MeshInstance3D = part
			for point: Vector3 in tuft.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				var at: Vector3 = patch.transform * (tuft.transform * point)
				if not ice.hits(Vector2(at.x, at.z)).is_empty():
					return "a tuft of frost stands in the ice at %s." % at
	return ""


func test_the_zone_draws_its_ice_over_its_frost() -> String:
	var old_seed: int = GameState.world_seed
	var old_layout: Dictionary = ZoneDepth.local_layout
	var problem: String = ""
	var counts: Array[int] = [0, 0, 0]
	for number: int in 24:
		var day: int = 1 + number % 3  # the slippery cells and the frost change with the day
		GameState.world_seed = SEED + number / 3
		ZoneDepth.local_layout = IceDepth.layout(GameState.world_seed, 1, day)
		var grid: PackedStringArray = ZoneDepth.local_layout["grid"]
		var zone := IceCaves.new()
		zone._decor = Node3D.new()
		zone.add_child(zone._decor)
		zone._below = true
		zone._built_depth = 1
		zone._built_day = day
		zone._build_ice_hazards()
		zone._add_frost_and_icicles(grid, ZoneDepth.local_layout, IceDressing.HANG_M)
		problem = _meeting(zone._decor, _free_line(zone._slick, grid), counts)
		zone.free()
		if problem != "":
			problem = "seed %d, day %d: %s" % [GameState.world_seed, day, problem]
			break
	GameState.world_seed = old_seed
	ZoneDepth.local_layout = old_layout
	if problem == "" and (counts[0] < 5000 or counts[2] < 250):
		problem = "too little looked at: %s." % [counts]
	return problem


## Frost laid across the ice's line on every side, which real floors seldom show.
func test_ice_lies_on_frost_along_its_whole_line() -> String:
	var grid := PackedStringArray()
	for y: int in 12:
		grid.append(".".repeat(12))
	var counts: Array[int] = [0, 0, 0]
	for number: int in 24:
		var cell := Vector2i(3 + number % 5, 3 + number / 5)
		var slick: Array[Vector2i] = [cell]
		if number % 2 == 1:
			slick.append(cell + Vector2i.RIGHT)
		var middle: Vector3 = TunnelRock.at_in(grid, cell)
		var way: Vector2 = Vector2.from_angle(TAU * number / 24.0) * (1.2 + 0.1 * (number % 5))
		var at: Vector3 = middle + Vector3(way.x, 0.0, way.y)
		var size := Vector2(2.2 + 0.2 * (number % 6), 2.0 + 0.2 * (number % 5))
		var yaw: float = -20.0 + 7.0 * (number % 6)
		var decor := Node3D.new()
		var ground: Array[Transform2D] = [IceSheets.frost_ground(Vector2(at.x, at.z), size, yaw)]
		var lines: Array[PackedVector2Array] = []
		for other: Vector2i in slick:
			var there: Vector3 = TunnelRock.at_in(grid, other)
			IceLook.add_slick_patch(decor, there, other, slick, ground)
			lines.append(Transform2D(0.0, Vector2(there.x, there.z)) * IceSheets.outline(other, slick))
		IceLook.add_frost_patch(decor, at, size, yaw, lines)
		var problem: String = _meeting(decor, _free_line(slick, grid), counts)
		decor.free()
		if problem != "":
			return "patch %d: %s" % [number, problem]
	return "" if counts[0] > 5000 and counts[1] > 100 and counts[2] > 10 else "too little looked at: %s." % [counts]


# ------------------------------------------------------------------ the pools

func test_a_pool_keeps_its_bounds_and_its_water() -> String:
	var problem: String = ""
	for entry: Array in _pools():
		for kind: String in ["deep", "shallow", "drained"]:
			var rect: Rect2i = entry[0]
			var drawn: Dictionary = _pool(rect, entry[1], kind)
			var slab: MeshInstance3D = drawn["slab"]
			var box: Rect2 = AquiferDepth.pool_metres({ "rect": rect })
			var size: Vector3 = (slab.mesh as BoxMesh).size
			if not Vector2(size.x, size.z).is_equal_approx(box.size) or not Vector2(slab.position.x, slab.position.z).is_equal_approx(box.get_center()):
				problem = "the water of %s isn't as large as the pool." % rect
			elif not is_equal_approx(slab.position.y, AquiferDepth.HUB_WATER_Y if entry[1] == "" else 0.03):
				problem = "the water of %s stands at %.2f m." % [rect, slab.position.y]
			elif not (drawn["zone"] as Node).find_children("*", "CollisionObject3D", true, false).is_empty():
				problem = "the pool %s has a new solid." % rect
			# Most of the pool stays open: rock takes a rim of it, never the middle.
			var rock := View.new()
			for part: MeshInstance3D in drawn["shore"]:
				rock.add(part.mesh, _place(part), Color.WHITE, 0)
			var open: int = 0
			var all: int = 0
			var top: float = slab.position.y + 0.025
			for y: int in int(box.size.y / 0.25):
				for x: int in int(box.size.x / 0.25):
					var hits: Array[Array] = rock.hits(box.position + (Vector2(x, y) + Vector2.ONE * 0.5) * 0.25)
					open += int(hits.is_empty() or float(hits[0][0]) <= top + 0.08)
					all += 1
			(drawn["zone"] as Node).free()
			if problem == "" and float(open) / all < 0.6:
				problem = "rock covers the %s pool %s: %.0f %% is open." % [kind, rect, 100.0 * open / all]
			if problem != "":
				return problem
	return ""


func test_the_shore_hides_the_straight_edge_of_the_slab() -> String:
	for entry: Array in _pools():
		for kind: String in ["deep", "drained"]:
			var rect: Rect2i = entry[0]
			var drawn: Dictionary = _pool(rect, entry[1], kind)
			var box: Rect2 = AquiferDepth.pool_metres({ "rect": rect })
			var top: float = (drawn["slab"] as MeshInstance3D).position.y + 0.025
			var rock := View.new(LEAN)
			rock.add((drawn["shore"][0] as MeshInstance3D).mesh, _place(drawn["shore"][0]), Color.WHITE, 0)
			(drawn["zone"] as Node).free()
			var ends: Array[Vector2] = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
			for side: int in 4:
				var long: float = ends[side].distance_to(ends[(side + 1) % 4])
				for step: int in int(long / 0.1) + 1:
					var at: Vector2 = ends[side].lerp(ends[(side + 1) % 4], minf(1.0, step * 0.1 / long))
					# The top of the slab's side and its foot.
					for high: float in [top, top - 0.045]:
						var hits: Array[Array] = rock.hits(at - LEAN * high)
						if hits.is_empty() or float(hits[0][0]) < high:
							return "the slab's edge of the %s pool %s shows at %s." % [kind, rect, at]
	return ""


func test_the_waterline_is_uneven_and_stays_inside_the_slab() -> String:
	for entry: Array in _pools():
		var rect: Rect2i = entry[0]
		var box: Rect2 = AquiferDepth.pool_metres({ "rect": rect })
		var least: float = INF
		var most: float = 0.0
		for spoke: Dictionary in PoolShore.waterline(rect, AquiferDepth.pool_metres({ "rect": Rect2i(0, 0, 1, 1) }).position):
			var pull: float = spoke["pull"]
			var at: Vector2 = (spoke["rim"] as Vector2) + (spoke["in"] as Vector2) * pull
			if not box.has_point(at) or pull < PoolShore.PULL_MIN_M or pull > PoolShore.PULL_MAX_M:
				return "the water of %s ends at %s, outside its slab." % [rect, at]
			least = minf(least, pull)
			most = maxf(most, pull)
		if most - least < 0.4:
			return "the waterline of %s runs straight along the slab: it wanders %.2f m." % [rect, most - least]
	return ""


func test_deep_shallow_and_drained_pools_can_be_told_apart() -> String:
	for entry: Array in _pools():
		if entry[1] == "":
			continue  # the hub's pool is always deep
		var rect: Rect2i = entry[0]
		var tones: Dictionary[String, Color] = {}
		for kind: String in ["deep", "shallow", "drained"]:
			var drawn: Dictionary = _pool(rect, entry[1], kind)
			var view := View.new()
			var slab: MeshInstance3D = drawn["slab"]
			view.add(slab.mesh, slab.position, (slab.get_active_material(0) as StandardMaterial3D).albedo_color)
			var under: int = (slab.get_active_material(0) as StandardMaterial3D).render_priority
			var tint: int = (drawn["shore"][0] as MeshInstance3D).get_active_material(1).render_priority
			if tint >= 0 or (kind != "drained" and under >= tint):
				return "the %s pool %s is drawn in the wrong order (water %d, band %d): the band must lie on the water and under its label (0)." % [kind, rect, under, tint]
			for part: MeshInstance3D in drawn["shore"]:
				view.add(part.mesh, _place(part))
			(drawn["zone"] as Node).free()
			var box: Rect2 = AquiferDepth.pool_metres({ "rect": rect })
			tones[kind] = _mean(view, box.grow(-minf(box.size.x, box.size.y) * 0.25), 0.2, AquiferLook.FLOOR_SLICK)
		if _contrast(tones["deep"], tones["shallow"]) < 1.8 or tones["shallow"].get_luminance() < tones["deep"].get_luminance():
			return "deep and shallow water are too alike in %s: %.2f." % [rect, _contrast(tones["deep"], tones["shallow"])]
		# A drained bed is brown, puddles, stones and all; water is blue.
		for wet: String in ["deep", "shallow"]:
			var warmer: float = (tones["drained"].r - tones["drained"].b) - (tones[wet].r - tones[wet].b)
			if warmer < 0.18:
				return "the drained bed of %s has nearly the color of %s water: %.2f, %s and %s." % [rect, wet, warmer, tones["drained"], tones[wet]]
	return ""


func test_a_drained_bed_is_uneven_and_a_wet_pool_has_none() -> String:
	for entry: Array in _pools():
		var wet: Dictionary = _pool(entry[0], entry[1], "deep")
		var dry: Dictionary = _pool(entry[0], entry[1], "drained")
		var counts := Vector2i(wet["shore"].size(), dry["shore"].size())
		var low: float = INF
		var high: float = -INF
		var tones: Dictionary[Color, bool] = {}
		var top: float = (dry["slab"] as MeshInstance3D).position.y + 0.025
		var arrays: Array = (dry["shore"][-1] as MeshInstance3D).mesh.surface_get_arrays(0)
		for i: int in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			var over: float = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i].y + _place(dry["shore"][-1]).y - top
			low = minf(low, over)
			high = maxf(high, over)
			tones[(arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[i]] = true
		(wet["zone"] as Node).free()
		(dry["zone"] as Node).free()
		if counts != Vector2i(1, 2):
			return "%s has %s parts, wet and drained." % [entry[0], counts]
		if low < 0.001 or high - low < 0.03 or tones.size() < 20:
			return "the bed of %s is a flat plate (%.3f to %.3f m, %d colors)." % [entry[0], low, high, tones.size()]
	return ""


func test_overlapping_puddles_never_share_a_height() -> String:
	var rects: Dictionary[Rect2i, bool] = {}
	for number: int in 24:
		for pool: Dictionary in AquiferDepth.layout(SEED + number, 1 + number % 6, 1)["pools"]:
			rects[pool["rect"]] = true
	var crossed: int = 0
	for rect: Rect2i in rects:
		var arrays: Array = PoolShore.bed(rect, Vector2.ZERO, 0.0, null).surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		# The puddles are the flat ovals over the mud's cracks (5 cm), each a fan round its first point.
		var ovals: Dictionary[int, PackedVector2Array] = {}
		for i: int in range(0, order.size(), 3):
			if points[order[i]].y > 0.051:
				if not ovals.has(order[i]):
					ovals[order[i]] = PackedVector2Array()
				ovals[order[i]].append(Vector2(points[order[i + 1]].x, points[order[i + 1]].z))
		var starts: Array[int] = ovals.keys()
		if starts.size() != 10:
			return "the bed of %s has %d ovals of water, not two puddles of five." % [rect, starts.size()]
		for a: int in starts.size():
			for b: int in a:
				if Geometry2D.intersect_polygons(ovals[starts[a]], ovals[starts[b]]).is_empty():
					continue
				crossed += int(a >= 5 and b < 5)
				var apart: float = absf(points[starts[a]].y - points[starts[b]].y)
				if apart < 0.0015:
					return "two ovals of water in the bed of %s overlap %.4f m apart." % [rect, apart]
	return "" if crossed >= 20 else "puddles meet only %d times in %d pools." % [crossed, rects.size()]


func test_the_same_place_gives_the_same_shape() -> String:
	var cell := Vector2i(5, 9)
	var slick: Array[Vector2i] = [cell, cell + Vector2i.RIGHT]
	var rect := Rect2i(4, 6, 3, 2)
	var makes: Array[Callable] = [
		func(by: int) -> Mesh: return IceSheets.slick_mesh(cell + Vector2i(by, 0), slick),
		func(by: int) -> Mesh: return IceSheets.frost_mesh(Vector2(2.2, 1.6), cell + Vector2i(by, 0)),
		func(by: int) -> Mesh: return PoolShore.mesh(Rect2i(rect.position + Vector2i(by, 0), rect.size), Vector2.ZERO, 0.05, false, false, [], [], null, null),
		func(by: int) -> Mesh: return PoolShore.bed(Rect2i(rect.position + Vector2i(by, 0), rect.size), Vector2.ZERO, 0.05, null),
	]
	for i: int in makes.size():
		if not _same(makes[i].call(0), makes[i].call(0)):
			return "shape %d comes out another way the second time." % i
		if _same(makes[i].call(0), makes[i].call(1)):
			return "shape %d is the same everywhere." % i
	return ""
