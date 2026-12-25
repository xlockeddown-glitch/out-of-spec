extends RefCounted
## Site pads and the bridge as rounded, worn things that sit in the ground (slice 632). Drawn meshes are
## measured from above with rays. What a rover or walker meets is held to numbers written down before the slice.

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const CuteProps := preload("res://scripts/world/cute_props.gd")
const HALF_M: float = 2.0
## How far past its old 4 by 4 m a pad may be drawn, and how far short of it the drawing may stop at mid side.
const PAD_OUT_M: float = 0.10
const PAD_IN_M: float = 0.10
## Tops above a pad's own middle, as they were: a marker's slab, and the two pads that lie on flat ground.
const MARKER_TOP_M: float = 0.1625
const FLAT_TOP_M: float = 0.058
## The field pad's round target already stood this far over its top; nothing else may.
const TARGET_OVER_M: float = 0.045
const PAINT_OVER_M: float = 0.032
const RIM_OVER_M: float = 0.03
const JOINT_DEEP_M: float = 0.035
const BOARD_GAP_M: float = 0.05
const NAIL_OVER_M: float = 0.012
const CLEAT_OVER_M: float = 0.03
const JOIN_M: float = 0.62  # Half the steel plate at the deck's middle, with bolts on it.
const BOLT_OVER_M: float = 0.04
## Where snow lay before the slice: x, z of each heap's middle.
const HEAPS: Array[Vector2] = [Vector2(84.6, -57.3), Vector2(84.0, -56.0), Vector2(84.9, -54.4), Vector2(84.5, -50.0),
	Vector2(85.1, -47.7), Vector2(84.4, -43.3), Vector2(84.9, -41.5), Vector2(79.3, -57.4), Vector2(79.6, -55.9),
	Vector2(79.1, -51.2), Vector2(79.9, -49.0), Vector2(79.2, -46.2), Vector2(79.5, -41.3), Vector2(82.0, -57.0),
	Vector2(82.2, -49.4), Vector2(81.6, -43.6), Vector2(81.4, -52.7)]
## The bridge's solids before the slice: size, then middle in the world.
const SOLIDS: Array[Array] = [
	[Vector3(4, 2.621, 24), Vector3(81, 0.775, -49)], [Vector3(4, 1, 4.053), Vector3(81, 1.265, -62.919)],
	[Vector3(4, 1, 4.056), Vector3(81, 1.257, -35.083)], [Vector3(0.6, 1.5, 24.8), Vector3(81, 2.015, -49)],
	[Vector3(1.2, 2.2, 2.4), Vector3(79.75, 3.186, -49)], [Vector3(1.8, 0.5, 0.8), Vector3(79.65, 2.336, -46.6)],
	[Vector3(1.6, 0.8, 0.8), Vector3(85, 1.805, -34.6)], [Vector3(2.4, 2.1, 1.6), Vector3(84.7, 2.491, -38.5)],
	[Vector3(0.2, 0.9, 0.2), Vector3(79.2, 1.93, -64.7)], [Vector3(0.2, 0.9, 0.2), Vector3(80.4, 1.93, -64.7)],
	[Vector3(0.2, 0.9, 0.2), Vector3(81.6, 1.93, -64.7)], [Vector3(0.2, 0.9, 0.2), Vector3(82.8, 1.93, -64.7)],
	[Vector3(0.2, 0.9, 0.2), Vector3(79.2, 1.915, -33.3)], [Vector3(0.2, 0.9, 0.2), Vector3(80.4, 1.915, -33.3)],
	[Vector3(0.2, 0.9, 0.2), Vector3(81.6, 1.915, -33.3)], [Vector3(0.2, 0.9, 0.2), Vector3(82.8, 1.915, -33.3)]]
## Most triangles and meshes a piece may be drawn with.
const COST: Dictionary[String, Vector2i] = {
	"marker": Vector2i(2600, 2), "field": Vector2i(3000, 1), "entrance": Vector2i(3000, 1),
	"deck": Vector2i(13500, 1), "ramp": Vector2i(3300, 1), "frost": Vector2i(7500, 1)}


## Everything drawn under a node, in that node's own space.
class Drawn:
	var faces := PackedVector3Array()
	var tints := PackedColorArray()
	var meshes: int = 0
	var boxes: int = 0
	var mesh := TriangleMesh.new()

	func _init(root: Node3D, only: Array[String] = []) -> void:
		_add(root, Transform3D.IDENTITY, only)
		mesh.create_from_faces(faces)

	func _add(node: Node3D, pose: Transform3D, only: Array[String]) -> void:
		var drawn := node as MeshInstance3D
		if drawn != null and drawn.mesh != null and (only.is_empty() or String(node.name) in only):
			meshes += 1
			boxes += int(drawn.mesh is PrimitiveMesh)
			for surface: int in drawn.mesh.get_surface_count():
				_surface(drawn, surface, pose)
		for child: Node in node.get_children():
			if child is Node3D and (child as Node3D).visible:
				_add(child, pose * (child as Node3D).transform, only)

	func _surface(drawn: MeshInstance3D, surface: int, pose: Transform3D) -> void:
		var arrays: Array = drawn.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var mat := drawn.get_active_material(surface) as StandardMaterial3D
		var paint: Color = mat.albedo_color if mat != null else Color.WHITE
		var colored: bool = arrays[Mesh.ARRAY_COLOR] != null and mat != null and mat.vertex_color_use_as_albedo
		var order: PackedInt32Array = PackedInt32Array(range(points.size())) if arrays[Mesh.ARRAY_INDEX] == null else arrays[Mesh.ARRAY_INDEX]
		for i: int in order.size():
			faces.append(pose * points[order[i]])
			if i % 3 == 0:
				tints.append(paint * (arrays[Mesh.ARRAY_COLOR][order[i]] as Color) if colored else paint)

	## The highest thing drawn at `x`, `z`: its height and color, or an empty dictionary.
	func seen(x: float, z: float) -> Dictionary:
		var hit: Dictionary = mesh.intersect_ray(Vector3(x, 60, z), Vector3.DOWN)
		return {} if hit.is_empty() else { "y": (hit["position"] as Vector3).y, "tint": tints[hit["face_index"]] }

	func high(x: float, z: float) -> float:
		var hit: Dictionary = seen(x, z)
		return -INF if hit.is_empty() else float(hit["y"])

	func over_cost(piece: String) -> String:
		var most: Vector2i = COST[piece]
		if boxes > 0 or meshes > most.y or faces.size() / 3 > most.x or faces.is_empty():
			return "The %s is drawn with %d triangles in %d meshes, %d of them bare shapes" % [piece, faces.size() / 3, meshes, boxes]
		return ""


static func _world_of(node: Node3D) -> Transform3D:
	var pose: Transform3D = node.transform
	while node.get_parent() is Node3D:
		node = node.get_parent()
		pose = node.transform * pose
	return pose


## Runs `check` with every marker pad and the farm's two pads in the cute look: name to node.
func _with_pads(check: Callable) -> String:
	return LookHelper.with_fresh_models(func() -> String:
		var markers := BiomeMarkers.new()
		markers.build({})
		var farm := (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
		var world: Node = farm.get_node("WorldView/WorldViewport/World")
		CuteProps.cal_pad(world.get_node("TunnelPad"), true)
		CuteProps.cal_pad(world.get_node("FieldCalPad"), false)
		var pads: Dictionary[String, Node3D] = { "entrance": world.get_node("TunnelPad"), "field": world.get_node("FieldCalPad") }
		for id: StringName in BiomeMarkers.spoke_ids():
			pads["marker " + id] = markers.get_node("Pad_%s" % id)
		var problem: String = check.call(pads)
		markers.free()
		farm.free()
		return problem)


## The pad itself: the field's area also holds a parasol and the like beside it.
func _pad(pads: Dictionary[String, Node3D], pad: String) -> Drawn:
	var only: Array[String] = []
	if not pad.begins_with("marker"):
		only.append("PadBody")
	return Drawn.new(pads[pad], only)


func test_pads_keep_their_size_and_stand_in_the_ground() -> String:
	return _with_pads(func(pads: Dictionary[String, Node3D]) -> String:
		if pads.size() < 4:
			return "Only %d pads" % pads.size()
		for pad: String in pads:
			var drawn: Drawn = _pad(pads, pad)
			var problem: String = drawn.over_cost(pad.get_slice(" ", 0))
			if problem != "":
				return problem
			var pose: Transform3D = _world_of(pads[pad])
			var reach := Vector4(INF, -INF, INF, -INF)
			for p: Vector3 in drawn.faces:
				reach = Vector4(minf(reach.x, p.x), maxf(reach.y, p.x), minf(reach.z, p.z), maxf(reach.w, p.z))
			for side: float in [-reach.x, reach.y, -reach.z, reach.w]:
				if side > HALF_M + PAD_OUT_M or side < HALF_M - PAD_IN_M:
					return "%s reaches %.3f m from its middle" % [pad, side]
			# All round, the lowest thing drawn near the edge is under the ground there.
			for i: int in 24:
				var way := Vector2.from_angle(TAU * i / 24.0)
				var low := Vector3.INF
				for p: Vector3 in drawn.faces:
					var flat := Vector2(p.x, p.z)
					if flat.length() > 1.7 and absf(flat.angle_to(way)) < 0.14 and p.y < low.y:
						low = p
				var foot: Vector3 = pose * low
				var ground: float = Terrain.height(Vector2(foot.x, foot.z), {}) if pad.begins_with("marker") else 0.0
				if low == Vector3.INF or foot.y > ground - 0.005:
					return "%s hangs %.3f m over the ground toward %s" % [pad, foot.y - ground, way]
		return "")


## The ground a pad's top hides must stay under it, and nothing on it may be high enough to swallow a wheel.
func test_pad_tops_stay_at_their_old_height() -> String:
	return _with_pads(func(pads: Dictionary[String, Node3D]) -> String:
		for pad: String in pads:
			var drawn: Drawn = _pad(pads, pad)
			var top: float = MARKER_TOP_M if pad.begins_with("marker") else FLAT_TOP_M
			var level: int = 0
			var all: int = 0
			for ix: int in range(-19, 20):
				for iz: int in range(-19, 20):
					var at := Vector2(ix, iz) * 0.1
					var over: float = drawn.high(at.x, at.y) - top
					if maxf(absf(at.x), absf(at.y)) > 1.6 or at.length() > 2.1:
						if over > RIM_OVER_M:
							return "%s has a lip %.3f m high at %s" % [pad, over, at]
						continue
					all += 1
					level += int(absf(over) < 0.012)
					var most: float = TARGET_OVER_M if pad == "field" else PAINT_OVER_M
					if over > most or over < -JOINT_DEEP_M:
						return "%s is %.3f m off its height at %s" % [pad, over, at]
			if pad != "field" and level < all * 0.6:
				return "Only %d of %d places on %s are at its height" % [level, all, pad]
		return "")


## Seen from above, two kinds of pad must differ over a good part of their face, and the way in by its rim too.
func test_the_three_kinds_of_pad_differ() -> String:
	return _with_pads(func(pads: Dictionary[String, Node3D]) -> String:
		var faces: Dictionary[String, PackedColorArray] = {}
		for pad: String in ["entrance", "field", "marker landing_field"]:
			var drawn: Drawn = _pad(pads, pad)
			var grid := PackedColorArray()
			for ix: int in 24:
				for iz: int in 24:
					var hit: Dictionary = drawn.seen((ix - 11.5) / 6.0, (iz - 11.5) / 6.0)
					grid.append(Color.BLACK if hit.is_empty() else hit["tint"])
			faces[pad] = grid
			# Worn stone, not a bright plate: the middle of the face is no lighter than this.
			var light: float = 0.0
			for i: int in grid.size():
				light += grid[i].get_luminance() / grid.size()
			if light > 0.62:
				return "The top of %s is too bright: %.2f" % [pad, light]
		for pair: Array in [["entrance", "field", 0.25], ["entrance", "marker landing_field", 0.25], ["field", "marker landing_field", 0.12]]:
			var apart: int = 0
			for i: int in faces[pair[0]].size():
				var a: Color = faces[pair[0]][i]
				var b: Color = faces[pair[1]][i]
				apart += int(Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() > 0.25)
			var share: float = float(apart) / faces[pair[0]].size()
			if share < float(pair[2]):
				return "%s and %s differ over only %.2f of their face" % [pair[0], pair[1], share]
		return "")


func test_pads_have_the_same_areas_and_no_new_solids() -> String:
	return _with_pads(func(pads: Dictionary[String, Node3D]) -> String:
		for pad: String in pads:
			if pad.begins_with("marker"):
				if not pads[pad].find_children("*", "CollisionObject3D", true, false).is_empty():
					return "%s gained a solid" % pad
				continue
			var area := pads[pad] as Area3D
			var shape := area.get_node("Shape") as CollisionShape3D
			var at: Vector3 = _world_of(shape).origin
			var was := Vector3(20.5, 1.5, -15.5) if pad == "entrance" else Vector3(13.5, 1.5, 15)
			if not at.is_equal_approx(was) or not (shape.shape as BoxShape3D).size.is_equal_approx(Vector3(4, 3, 4)) or area.collision_layer != 0:
				return "The area of the %s pad changed: %s at %s" % [pad, (shape.shape as BoxShape3D).size, at]
			if not area.find_children("*", "StaticBody3D", true, false).is_empty() or area.find_children("*", "CollisionShape3D", false, false).size() != 1:
				return "The %s pad gained a solid" % pad
		return "")


func _with_site(check: Callable) -> String:
	return LookHelper.with_fresh_models(func() -> String:
		var site: SticksBridge = SticksBridge.build()
		(Engine.get_main_loop() as SceneTree).root.add_child(site)
		var problem: String = check.call(site)
		site.free()
		return problem)


func test_the_bridge_has_the_same_solids() -> String:
	return _with_site(func(site: SticksBridge) -> String:
		var left: Array[Array] = SOLIDS.duplicate()
		for shape: CollisionShape3D in site.find_children("*", "CollisionShape3D", true, false):
			var same: Array[Array] = left.filter(func(was: Array) -> bool:
				return ((shape.shape as BoxShape3D).size - was[0]).length() < 0.003 and (shape.global_position - was[1]).length() < 0.003)
			if same.is_empty():
				return "New solid %s at %s" % [(shape.shape as BoxShape3D).size, shape.global_position]
			left.erase(same[0])
		return "" if left.is_empty() else "Lost solids: %s" % [left])


func test_boards_lie_close_and_at_walking_height() -> String:
	return _with_site(func(site: SticksBridge) -> String:
		var deck: Node3D = site.get_node("Bridge/Deck")
		if not is_equal_approx(deck.global_position.y, SticksBridge.deck_top()):
			return "The deck is not at its walking height"
		var plates := Drawn.new(deck, ["Plates"] as Array[String])
		var problem: String = plates.over_cost("deck")
		if problem != "":
			return problem
		for x: float in [-1.4, -0.9, 0.0, 0.9, 1.4]:
			problem = _walk(plates, x, Vector2(-11.95, 11.95), 0.0, NAIL_OVER_M, Vector2(-JOIN_M, JOIN_M))
			if problem != "":
				return "Deck: " + problem
		var ramps: int = 0
		for node: Node in deck.find_children("Ramp*", "MeshInstance3D", true, false) + deck.find_children("@*", "MeshInstance3D", false, false):
			var ramp := node as MeshInstance3D
			if ramp.rotation.x == 0.0:
				continue
			ramps += 1
			# It is drawn where its solid is, at the same slope.
			var solids: Array[Node] = site.find_children("*", "CollisionShape3D", true, false).filter(func(shape: CollisionShape3D) -> bool:
				return shape.global_position.distance_to(ramp.global_position) < 0.003 and shape.global_basis.is_equal_approx(ramp.global_basis))
			if solids.size() != 1:
				return "The ramp drawn at %s has no solid just there" % ramp.global_position
			# In the ramp's own level its top is half a meter up; its sill end lies in the earth.
			ramp.transform = Transform3D.IDENTITY
			var drawn := Drawn.new(ramp)
			problem = drawn.over_cost("ramp")
			if problem != "":
				return problem
			var end: float = 1.0 if drawn.high(0.0, 2.2) > drawn.high(0.0, -2.2) else -1.0
			for x: float in [-1.4, -0.9, 0.0, 0.9, 1.4]:
				problem = _walk(drawn, x, Vector2(-1.95, 1.2) if end > 0.0 else Vector2(-1.2, 1.95), 0.5, CLEAT_OVER_M)
				if problem != "":
					return "Ramp: " + problem
		return "" if ramps == 2 else "%d ramps" % ramps)


## Steps along a line of `x` from `way.x` to `way.y`: how wide the gaps are and how high things stand over `top`.
func _walk(drawn: Drawn, x: float, way: Vector2, top: float, over: float, join := Vector2.ZERO) -> String:
	const STEP_M: float = 0.005
	var gap: float = 0.0
	var gaps: int = 0
	var z: float = way.x
	while z < way.y:
		var high: float = drawn.high(x, z) - top
		var most: float = BOLT_OVER_M if z > join.x and z < join.y else over
		if high > most:
			return "Something stands %.3f m over the boards at (%.2f, %.2f)" % [high, x, z]
		if high < -0.03:
			gaps += int(gap == 0.0)
			gap += STEP_M
			if gap > BOARD_GAP_M:
				return "A gap wider than %.2f m at (%.2f, %.2f)" % [BOARD_GAP_M, x, z]
		else:
			gap = 0.0
		z += STEP_M
	# Boards about 0.4 m wide: far fewer gaps would be one plate with lines on it.
	return "" if gaps > (way.y - way.x) * 1.8 else "Only %d gaps between boards at x %.2f" % [gaps, x]


## The deck is carried: from both sides a painted beam shows under the boards, set back beneath their ends.
func test_beams_show_from_both_sides() -> String:
	return _with_site(func(site: SticksBridge) -> String:
		var plates := Drawn.new(site.get_node("Bridge/Deck"), ["Plates"] as Array[String])
		for side: float in [-1.0, 1.0]:
			var ends := Vector2(INF, -INF)
			for z: float in range(-110, 111, 4).map(func(i: int) -> float: return i * 0.1):
				if absf(z) < 0.8:
					continue
				var beam: Dictionary = plates.mesh.intersect_ray(Vector3(side * 5.0, -0.22, z), Vector3(-side, 0, 0))
				var board: Dictionary = plates.mesh.intersect_ray(Vector3(side * 5.0, -0.06, z), Vector3(-side, 0, 0))
				if beam.is_empty() or absf((beam["position"] as Vector3).x) < 1.8:
					return "No beam under the boards on side %d at %.1f" % [side, z]
				if board.is_empty() or absf((board["position"] as Vector3).x) < 1.8:
					continue  # Between two boards.
				var out: float = absf((board["position"] as Vector3).x)
				ends = Vector2(minf(ends.x, out), maxf(ends.y, out))
			if ends.y > SticksBridge.DECK_HALF_X or ends.y - ends.x < 0.05:
				return "Board ends run from %.3f to %.3f m on side %d" % [ends.x, ends.y, side]
		return "")


func test_snow_lies_in_drifts_at_the_same_places() -> String:
	return _with_site(func(site: SticksBridge) -> String:
		var node := site.get_node("Called/Frost") as MeshInstance3D
		var frost := Drawn.new(node)
		var problem: String = frost.over_cost("frost")
		if problem != "":
			return problem
		for heap: Vector2 in HEAPS:
			var skin: float = frost.high(heap.x, heap.y) - CuteNearLook._ground_m(heap)
			if skin < 0.02:
				return "No snow at %s" % heap
		# Off the deck a drift has a round back and a short steep side, then a thin skin round it.
		var blue: int = 0
		var white: int = 0
		var thin: int = 0
		for ix: int in 30:
			for iz: int in 200:
				var at := Vector2(83.1 + ix * 0.1, -59.9 + iz * 0.1)
				var hit: Dictionary = frost.seen(at.x, at.y)
				if hit.is_empty():
					continue
				var deep: float = float(hit["y"]) - CuteNearLook._ground_m(at)
				var tint: Color = hit["tint"]
				if tint.r - tint.b > 0.05:
					continue  # A rock.
				white += int(deep > 0.09)
				thin += int(deep < 0.035)
				blue += int(tint.b - tint.r > 0.18)
		if white < 500 or thin < 200 or blue < 150:
			return "Snow has %d thick places, %d thin and %d in blue shade" % [white, thin, blue]
		# The steep side: over one short step the back falls by a third of its height or more.
		var steep: int = 0
		for heap: Vector2 in HEAPS.slice(3, 6):
			for i: int in 16:
				var way := Vector2.from_angle(TAU * i / 16.0)
				for step: int in 24:
					var a: Vector2 = heap + way * step * 0.1
					var fall: float = frost.high(a.x, a.y) - CuteNearLook._ground_m(a) - frost.high(a.x + way.x * 0.25, a.y + way.y * 0.25) + CuteNearLook._ground_m(a + way * 0.25)
					if fall > 0.045 and fall < 1.0:
						steep += 1
						break
		if steep < 16:
			return "Only %d of 48 ways off the drifts are steep" % steep
		return "")


## People walk down the middle and into the hut: the snow is a skin there and deep only beside the way.
func test_snow_stays_low_where_people_walk() -> String:
	return _with_site(func(site: SticksBridge) -> String:
		var frost := Drawn.new(site.get_node("Called/Frost"))
		var hut := Rect2(SticksBridge.HUT_AT, Vector2.ZERO).grow_individual(1.2, 0.8, 1.2, 0.8)
		var most: Dictionary[String, float] = { "way": 0.0, "west": 0.0, "east": 0.0 }
		var spots: Dictionary[String, int] = { "way": 0, "west": 0, "east": 0 }
		for ix: int in 90:
			for iz: int in 240:
				var at := Vector2(78.05 + ix * 0.1, -61.0 + iz * 0.1)
				var hit: Dictionary = frost.seen(at.x, at.y)
				if hit.is_empty():
					continue
				if hut.has_point(at):
					return "Snow lies in the hut at %s" % at
				if (hit["tint"] as Color).r - (hit["tint"] as Color).b > 0.05:
					continue  # A rock.
				var side: String = "west" if at.x < 78.98 else ("way" if at.x < 83.1 else "east")
				spots[side] += 1
				most[side] = maxf(most[side], float(hit["y"]) - CuteNearLook._ground_m(at))
		if spots["way"] < 3000 or spots["west"] < 500 or spots["east"] < 2000:
			return "Too little snow to judge: %s" % spots
		if most["way"] > 0.05:
			return "Snow lies %.3f m deep where people walk" % most["way"]
		if most["west"] < 0.07 or most["east"] < 0.12:
			return "The drifts beside the way are only %.3f and %.3f m deep" % [most["west"], most["east"]]
		return "")


## Drawn pieces are kept by name for the next caller, so another size or color has to be another piece.
func test_another_size_or_color_is_another_piece() -> String:
	var red := Color(0.8, 0.3, 0.3)
	var blue := Color(0.3, 0.3, 0.8)
	var pairs: Dictionary[String, Array] = {
		"marker body": [PadProps.marker_body(red, 0.1), PadProps.marker_body(blue, 0.1), PadProps.marker_body(red, 0.2)],
		"marker top": [PadProps.marker_top(red, blue, blue, 0.1), PadProps.marker_top(blue, blue, blue, 0.1), PadProps.marker_top(red, red, blue, 0.1), PadProps.marker_top(red, blue, red, 0.1)],
		"farm pad": [PadProps.cal_pad(red, blue, blue), PadProps.cal_pad(blue, blue, blue), PadProps.cal_pad(red, red, blue), PadProps.cal_pad(red, blue, red)],
		"way in": [PadProps.entrance_pad(red, blue), PadProps.entrance_pad(blue, blue), PadProps.entrance_pad(red, red)]}
	var hosts: Array[Node3D] = [Node3D.new(), Node3D.new()]
	for i: int in 2:
		var x: float = 1.0 + 0.5 * i
		BridgeProps.post(hosts[i], Vector3(0.2, x, 0.2))
		BridgeProps.table(hosts[i], Vector3(x, 0.1, 0.8))
		BridgeProps.pin_rest(hosts[i], x, Vector3.ZERO)
		BridgeProps.deck(hosts[i], x, 4.0, 0.3)
		BridgeProps.ramp(hosts[i], Vector3(3, x, 4), red, Vector3.ZERO, Vector3.ZERO)
	for piece: String in ["PostBody", "TableTop", "PinRest", "Plates", "Ramp"]:
		pairs[piece] = hosts.map(func(host: Node3D) -> Mesh: return (host.get_node(piece) as MeshInstance3D).mesh)
	for host: Node3D in hosts:
		host.free()
	for piece: String in pairs:
		for i: int in pairs[piece].size():
			if pairs[piece].find(pairs[piece][i]) != i:
				return "Two different kinds of %s share one drawing" % piece
	return "" if PadProps.marker_body(red, 0.1) == pairs["marker body"][0] else "The same marker is drawn twice"


## Snow comes and goes with the same steps of the story.
func test_snow_shows_in_the_same_stages() -> String:
	return _with_site(func(site: SticksBridge) -> String:
		var was: Dictionary = GameState.sticks_state
		var problem: String = ""
		var fresh: Dictionary = { "step": 0, "gaps": 0, "matched": false, "temps": false, "cause": false, "cut": 0,
			"bridged": false, "heard_b": false, "heard_s": false, "choice": "", "by": "", "day": -1, "signed": -1 }
		var steps: Dictionary[String, Dictionary] = { "": {}, "misfit": fresh, "bridged": fresh.merged({ "bridged": true }, true),
			"chosen": fresh.merged({ "choice": "shim" }, true), "relieved": fresh.merged({ "signed": 1 }, true) }
		for stage: String in steps:
			GameState.sticks_state = { "bridge": steps[stage] } if stage != "" else {}
			site.refresh()
			if GameState.bridge_stage != stage:
				problem = "The test asked for stage '%s' and got '%s'" % [stage, GameState.bridge_stage]
			elif site.get_node("Called/Frost").is_visible_in_tree() != (stage != ""):
				problem = "Snow is wrong in stage '%s'" % stage
		GameState.sticks_state = was
		return problem)
