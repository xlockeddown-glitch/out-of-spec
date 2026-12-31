extends RefCounted
## Slice 557: the colony mine's rockfall and shored arch, and what stands in the Groundfall camp's yard.
## Round things that stand on the ground and hold together, inside their budgets, with every solid and
## every free step where it was.

const SPAN: float = ColonyMine.ARCH_SPAN_M
const HIGH: float = ColonyMine.ARCH_HEIGHT_M
## Pieces of the yard, and how deep a foot may be sunk in the ground.
const YARD: Array[String] = ["Hut1/Hut", "Hut2/Hut", "Hut3/Hut", "Hut4/Hut", "Hut5/Hut", "RingStaysUp/ClothesLine", "EveryoneDown/Flags",
	"EveryoneDown/QuadesBeans", "Camp/CampRadio"]
const SUNK_M: float = 0.2
## What the boxes cost: draws and triangles, before this slice. A mine draws at most three rockfalls.
const RUBBLE_WAS := Vector2i(10, 120)
const ARCH_WAS := Vector2i(13, 156)
const CAMP_WAS := Vector2i(262, 203444)
const MORE_TRIANGLES: int = 20000
## What a quest has set down in the camp since (Gerald's Thirty's tray and photo, Ferro's water tank), and the most it may cost.
const CAMP_QUEST_PROPS: Array[String] = ["PeaTray", "Supper", "CampTank"]
const QUEST_PROP_DRAWS: int = 5
const QUEST_PROP_TRIANGLES: int = 7500
const HUT_COUNT: int = 5


# ------------------------------------------------------------------ helpers

func _models(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		out.append(node as MeshInstance3D)
	return out


## Every triangle corner drawn under `root`, seen from `root`'s own place.
func _drawn(root: Node3D, only: MeshInstance3D = null) -> PackedVector3Array:
	var out := PackedVector3Array()
	for part: MeshInstance3D in _models(root):
		if only != null and part != only:
			continue
		var at: Transform3D = part.transform
		var up: Node = part.get_parent()
		while up != root:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		out.append_array(at * part.mesh.get_faces())
	return out


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points:
		box = box.expand(point)
	return box


## Which lump each corner belongs to: triangles that hang together by their corners are one lump.
func _lump_of(corners: PackedVector3Array) -> PackedInt32Array:
	var ids: Dictionary[Vector3i, int] = {}
	var up := PackedInt32Array()
	var of := PackedInt32Array()
	for corner: Vector3 in corners:
		var key := Vector3i((corner * 5000.0).round())
		if key not in ids:
			ids[key] = up.size()
			up.append(up.size())
		of.append(ids[key])
	var top: Callable = func(id: int) -> int:
		while up[id] != id:
			up[id] = up[up[id]]
			id = up[id]
		return id
	for i: int in range(0, of.size(), 3):
		up[top.call(of[i + 1])] = top.call(of[i])
		up[top.call(of[i + 2])] = top.call(of[i])
	for i: int in of.size():
		of[i] = top.call(of[i])
	return of


## The box of every lump.
func _lumps(corners: PackedVector3Array) -> Array[AABB]:
	var of: PackedInt32Array = _lump_of(corners)
	var boxes: Dictionary[int, AABB] = {}
	for i: int in of.size():
		var id: int = of[i]
		boxes[id] = boxes[id].expand(corners[i]) if id in boxes else AABB(corners[i], Vector3.ZERO)
	return Array(boxes.values(), TYPE_AABB, &"", null)


func _cost(root: Node) -> Vector2i:
	var out := Vector2i.ZERO
	for part: MeshInstance3D in _models(root):
		out += Vector2i(part.mesh.get_surface_count(), part.mesh.get_faces().size() / 3)
	return out


func _rubble() -> Node3D:
	var hold := Node3D.new()
	MineLook.add_mine_rubble(hold, Vector3.ZERO, ColonyMine.RUBBLE_SCALE)
	return hold


func _arch() -> Node3D:
	var hold := Node3D.new()
	MineLook.add_shored_arch(hold, Vector3.ZERO, SPAN, HIGH)
	return hold


## Runs `check(name, piece)` on every piece of this slice; it returns what is wrong, or nothing.
func _each(check: Callable) -> String:
	var problems: Array[String] = []
	var rubble: Node3D = _rubble()
	var arch: Node3D = _arch()
	var camp: GroundfallCamp = GroundfallCamp.build()
	problems.append(check.call("rockfall", rubble))
	problems.append(check.call("arch", arch))
	for path: String in YARD:
		problems.append(check.call(path, camp.get_node(path)))
	rubble.free()
	arch.free()
	camp.free()
	return " ".join(problems.filter(func(p: String) -> bool: return p != ""))


# ------------------------------------------------------------------ what is drawn

func test_every_piece_stands_on_the_ground() -> String:
	return _each(func(what: String, piece: Node3D) -> String:
		var low: float = _bounds(_drawn(piece)).position.y
		return "" if low <= 0.005 and low >= -SUNK_M else "%s starts %.3f m from the ground." % [what, low])


func test_no_part_hangs_in_the_air() -> String:
	return _each(func(what: String, piece: Node3D) -> String:
		var loose: Array[String] = []  # The part each lump is drawn in, and its box.
		var boxes: Array[AABB] = []
		var held: Array[AABB] = []
		for part: MeshInstance3D in _models(piece):
			for box: AABB in _lumps(_drawn(piece, part)):
				if box.position.y <= 0.005:
					held.append(box)
				else:
					loose.append(str(part.name))
					boxes.append(box)
		var i: int = 0
		while i < held.size():
			for n: int in range(boxes.size() - 1, -1, -1):
				if boxes[n].grow(0.005).intersects(held[i]):
					held.append(boxes[n])
					boxes.remove_at(n)
					loose.remove_at(n)
			i += 1
		return "" if loose.is_empty() else "%s: %d lumps hang in the air, one of %s at %s." % [what, loose.size(), loose[0], boxes[0]])


func test_no_bare_box_is_left() -> String:
	return _each(func(what: String, piece: Node3D) -> String:
		for part: MeshInstance3D in _models(piece):
			if part.mesh is PrimitiveMesh:
				return "%s/%s is a bare %s." % [what, part.name, part.mesh.get_class()]
		return "")


func test_the_huts_door_window_and_roof_sit_on_its_walls() -> String:
	var hut := Node3D.new()
	CampYard.hut(hut, GroundfallCamp.STRIPES[0], GroundfallCamp.HUT_SIZE)
	var front: float = -GroundfallCamp.HUT_SIZE.z * 0.5
	var problems: Array[String] = []
	for part: String in ["Door", "Window"]:
		var box: AABB = _bounds(_drawn(hut, hut.get_node(part)))
		if box.position.z > front - 0.01 or box.end.z < front:
			problems.append("%s runs from %.3f to %.3f, the wall is at %.3f." % [part, box.position.z, box.end.z, front])
	for x: float in [0.0, 0.4, 0.8, 1.1, 1.3] as Array[float]:  # The canvas hangs, and still clears the wall's top.
		if x <= GroundfallCamp.HUT_SIZE.x * 0.5 and CampYard.roof_y(x) < GroundfallCamp.HUT_SIZE.y + 0.05:
			problems.append("The roof is down at %.2f m, %.1f m out." % [CampYard.roof_y(x), x])
	var gable: float = 0.0
	for p: Vector3 in _drawn(hut, hut.get_node("Walls")):
		gable = maxf(gable, p.y - CampYard.roof_y(p.x))
	if gable > 0.03:
		problems.append("The walls stand %.3f m out of the roof." % gable)
	hut.free()
	return " ".join(problems)


func test_the_shirts_hang_on_the_line() -> String:
	var line := Node3D.new()
	CampYard.clothes_line(line, GroundfallCamp.STRIPES)
	var problems: Array[String] = []
	var last: float = -INF
	var rope: PackedVector3Array = _drawn(line, line.get_node("Line"))
	for i: int in 4:
		var shirt: MeshInstance3D = line.get_node("Shirt%d" % (i + 1))
		var high: float = -INF  # The top of the rope that is drawn over this shirt.
		for p: Vector3 in rope:
			if absf(p.x - shirt.position.x) < 0.2:
				high = maxf(high, p.y)
		if absf(high - shirt.position.y) > 0.04:
			problems.append("Shirt %d is at %.2f m, the drawn rope at %.2f." % [i + 1, shirt.position.y, high])
		var box: AABB = _bounds(_drawn(line, shirt))
		if box.end.y < shirt.position.y or box.position.y < 0.9:
			problems.append("Shirt %d hangs from %.2f to %.2f m, the rope is at %.2f." % [i + 1, box.end.y, box.position.y, shirt.position.y])
		if box.position.x < last:
			problems.append("Shirt %d is in the one before it." % (i + 1))
		last = box.end.x
	line.free()
	return " ".join(problems)


func test_the_radio_set_reaches_its_mast() -> String:
	var hold := Node3D.new()
	CampYard.radio_set(hold, Vector3(0, 0.85, -0.3), GroundfallCamp.STRIPES[0])
	var set_box: AABB = _bounds(_drawn(hold, hold.get_node("RadioSet")))
	var speaker: AABB = _bounds(_drawn(hold, hold.get_node("RadioSet/Speaker")))
	hold.free()
	if set_box.end.z < -0.02:
		return "The set ends %.2f m short of the mast." % -set_box.end.z
	return "" if speaker.intersects(set_box) else "The speaker is off the set."


## The kit keeps every shape it made: another size or color must not get the first one back.
func test_another_size_or_color_is_another_shape() -> String:
	var problems: Array[String] = []
	var reds: Array[Color] = [Color.DARK_RED, Color.FIREBRICK, Color.CRIMSON]
	var size: Vector3 = GroundfallCamp.HUT_SIZE
	var stripe: Color = GroundfallCamp.STRIPES[0]
	var pairs: Dictionary[String, Array] = {
		"Walls": [CampYard.hut.bind(stripe, size), CampYard.hut.bind(stripe, size + Vector3(0.2, 0, 0))],
		"Shirt1": [CampYard.clothes_line.bind(GroundfallCamp.STRIPES), CampYard.clothes_line.bind(reds)],
		"Flags": [CampYard.flags.bind(GroundfallCamp.STRIPES), CampYard.flags.bind(reds)],
		"Beans": [CampYard.beans.bind(0.6), CampYard.beans.bind(0.8)],
	}
	for part: String in pairs:
		var shapes: Array[Mesh] = []
		for build: Callable in pairs[part]:
			var hold := Node3D.new()
			build.call(hold)
			shapes.append((hold.get_node(part) as MeshInstance3D).mesh)
			hold.free()
		if shapes[0] == shapes[1]:
			problems.append("%s: the second one is the first one's shape." % part)
	return " ".join(problems)


## The kit's skins: closed shapes look outward, and a face's light comes from the side it faces.
func test_round_shapes_face_outward() -> String:
	var kit := RoundKit.new()
	var shapes: Dictionary[String, Callable] = {
		"ball": func(k: RoundKit) -> void: k.ball(Vector3(1, 0.6, 0.8), Color.RED, Vector3(2, 1, 0), Vector3(20, 30, 0)),
		"box": func(k: RoundKit) -> void: k.box(Vector3(1, 0.6, 0.8), Color.RED, Vector3(2, 1, 0)),
		"can": func(k: RoundKit) -> void: k.can(0.4, 0.3, 1.0, Color.RED),
		"log": func(k: RoundKit) -> void: MineProps.timber(k, Vector3.ZERO, Vector3(1, 2, 0), 0.2),
	}
	for shape: String in shapes:
		kit = RoundKit.new()
		shapes[shape].call(kit)
		var arrays: Array = kit.mesh().surface_get_arrays(0)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var light: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var volume: float = 0.0
		var against: int = 0
		for i: int in range(0, order.size(), 3):
			var out: Vector3 = (at[order[i + 2]] - at[order[i]]).cross(at[order[i + 1]] - at[order[i]])
			volume += out.dot(at[order[i]])
			if out.dot(light[order[i]] + light[order[i + 1]] + light[order[i + 2]]) < 0.0:
				against += 1
		if volume <= 0.0 or against > 0:
			return "The %s has volume %.3f and %d faces lit from behind." % [shape, volume / 6.0, against]
		# The same for each loose part, a sawn end or a knot, seen from the shape's middle.
		var corners: PackedVector3Array = kit.mesh().get_faces()
		var middle: Vector3 = _bounds(corners).get_center()
		var of: PackedInt32Array = _lump_of(corners)
		var parts: Dictionary[int, float] = {}
		for i: int in range(0, of.size(), 3):
			var out: Vector3 = (corners[i + 2] - corners[i]).cross(corners[i + 1] - corners[i])
			parts[of[i]] = parts.get(of[i], 0.0) + out.dot(corners[i] - middle)
		for id: int in parts:
			if parts[id] <= 0.0:
				return "A part of the %s is inside out, at %s." % [shape, corners[of.find(id)]]
	return ""


# ------------------------------------------------------------------ what stops a player

func test_the_looks_bring_no_solid() -> String:
	return _each(func(what: String, piece: Node3D) -> String:
		# A body on the cart's own layer stops no player.
		var bodies: int = piece.find_children("*", "CollisionObject3D", true, false).filter(
				func(body: CollisionObject3D) -> bool: return body.collision_layer != MineCart.PROP_LAYER).size()
		var was: int = 1 if what.ends_with("/Hut") else 0
		return "" if bodies == was else "%s has %d solids, not %d." % [what, bodies, was])


## A hut stops a player with the same box as before, and nothing drawn at knee to head height stands
## outside it by more than a corner post, but for the step and the flower box in front.
func test_the_huts_solids_are_the_same_and_hold_what_is_drawn() -> String:
	var camp: GroundfallCamp = GroundfallCamp.build()
	var problems: Array[String] = []
	var half := Vector3(1.1, 0.0, 1.15)
	for i: int in HUT_COUNT:
		var hut: Node3D = camp.get_node("Hut%d/Hut" % (i + 1))
		var shape: CollisionShape3D = hut.find_children("*", "CollisionShape3D", true, false)[0]
		var body: Node3D = shape.get_parent()
		if not (shape.shape as BoxShape3D).size.is_equal_approx(Vector3(2.2, 2.0, 2.3)) or not (body.position + shape.position).is_equal_approx(Vector3(0, 1, 0)):
			problems.append("Hut %d's solid is %s at %s." % [i + 1, (shape.shape as BoxShape3D).size, body.position + shape.position])
		for p: Vector3 in _drawn(hut):
			if p.y > 0.2 and p.y < 1.7 and (absf(p.x) > half.x + 0.1 or p.z > half.z + 0.1 or p.z < -half.z - 0.25):
				problems.append("Hut %d is drawn at %s, outside its solid." % [i + 1, p])
				break
	camp.free()
	return " ".join(problems)


## The ground a player could walk before: all of the yard but the boxes of its solids.
func test_every_free_spot_in_the_yard_is_still_free() -> String:
	var camp: GroundfallCamp = GroundfallCamp.build()
	var boxes: Array[Array] = []
	var body_count: int = 0
	for node: Node in camp.find_children("*", "CollisionShape3D", true, false):
		body_count += 1
		var at: Transform3D = (node as Node3D).transform
		var up: Node = node.get_parent()
		while up != camp:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		boxes.append([at.affine_inverse(), ((node as CollisionShape3D).shape as BoxShape3D).size * 0.5])
	camp.free()
	var was: Array[Array] = [[VoteCase.TABLE_AT, GroundfallCamp.TABLE_SIZE], [CampBarometer.AT, CampBarometer.SIZE],
		[GroundfallCamp.POD_AT, GroundfallCamp.POD_SIZE], [GroundfallCamp.SHELTER_AT, GroundfallCamp.SHELTER_SIZE], [GroundfallCamp.PLANTER_AT, GroundfallCamp.PLANTER_SIZE]]
	for at: Vector2 in GroundfallCamp.LONG_TABLE_AT:
		was.append([at, GroundfallCamp.TABLE_SIZE])
	for at: Vector2 in GroundfallCamp.HUTS_AT:
		was.append([at, Vector3(2.2, 2.0, 2.3)])
	if body_count != was.size():
		return "The camp has %d solids, not %d." % [body_count, was.size()]
	var turn := Basis(Vector3.UP, ClaimPatch.yaw_for(GroundfallCamp.FACE_VIEW_DEG)).inverse()
	var yard: Rect2 = GroundfallCamp.YARD
	for i: int in int(yard.size.x * 4.0):
		for j: int in int(yard.size.y * 4.0):
			var at: Vector2 = yard.position + Vector2(i + 0.5, j + 0.5) * 0.25
			var spot: Vector3 = ClaimPatch.ground(at) + Vector3.UP * 0.5
			var free_before: bool = was.all(func(old: Array) -> bool:
				var from: Vector3 = turn * Vector3(at.x - old[0].x, 0, at.y - old[0].y)
				return absf(from.x) > old[1].x * 0.5 or absf(from.z) > old[1].z * 0.5)
			var free_now: bool = boxes.all(func(box: Array) -> bool:
				var from: Vector3 = box[0] * spot
				return absf(from.x) > box[1].x or absf(from.z) > box[1].z)
			if free_before and not free_now:
				return "A player can no longer walk at %s." % at
	return ""


## The corners, and points on every triangle between them: a beam has corners only at its ends.
func _filled(corners: PackedVector3Array) -> PackedVector3Array:
	var out: PackedVector3Array = corners.duplicate()
	for i: int in range(0, corners.size(), 3):
		var a: Vector3 = corners[i]
		var ab: Vector3 = corners[i + 1] - a
		var ac: Vector3 = corners[i + 2] - a
		var steps: int = maxi(1, ceili(maxf(maxf(ab.length(), ac.length()), (ac - ab).length()) / 0.1))
		for j: int in steps + 1:
			for k: int in steps + 1 - j:
				out.append(a + ab * (float(j) / steps) + ac * (float(k) / steps))
	return out


func test_the_filled_points_reach_over_a_triangle_and_stand_an_empty_one() -> String:
	var flat: Vector3 = Vector3(1.0, 2.0, 3.0)
	for p: Vector3 in _filled(PackedVector3Array([flat, flat, flat])):
		if not p.is_equal_approx(flat):
			return "A triangle without a size gives the point %s." % p
	var middle: Vector3 = Vector3(1.0, 1.0, 0.0)
	for p: Vector3 in _filled(PackedVector3Array([Vector3.ZERO, Vector3(3.0, 0.0, 0.0), Vector3(0.0, 3.0, 0.0)])):
		if p.distance_to(middle) < 0.1:
			return ""
	return "No point near the middle of a triangle."


func test_the_way_under_the_arch_is_as_wide_and_high_as_before() -> String:
	var arch: Node3D = _arch()
	var problem: String = ""
	for p: Vector3 in _filled(_drawn(arch)):
		var in_from_post: float = SPAN * 0.5 - absf(p.x)
		# Clear of the shoes low down, of the logs up to the braces, and of the braces under the cap.
		var room: float = 0.215 if p.y < 0.25 else (0.17 if p.y < HIGH - 0.7 else 0.62)
		if p.y < HIGH - 0.05 and in_from_post > room:
			problem = "Something is drawn in the way at %s." % p
			break
	arch.free()
	return problem


# ------------------------------------------------------------------ budgets

func test_the_budgets_hold() -> String:
	var problems: Array[String] = []
	var camp: GroundfallCamp = GroundfallCamp.build()
	var dial: Node = camp.get_node("Called/DailyDial")
	var glass: Vector2i = _cost(dial)
	if glass.x != 1 or glass.y > 1100:
		problems.append("The daily glass costs %s." % glass)
	dial.free()
	var props := Vector2i.ZERO
	for prop_name: String in CAMP_QUEST_PROPS:
		var prop: Node = camp.find_child(prop_name, true, false)
		if prop == null:
			problems.append("%s is not in the camp." % prop_name)
			continue
		# A bare holder, so that a prop that is itself a mesh is counted too.
		var hold := Node3D.new()
		prop.get_parent().remove_child(prop)
		hold.add_child(prop)
		props += _cost(hold)
		hold.free()
	if props.x > QUEST_PROP_DRAWS or props.y > QUEST_PROP_TRIANGLES:
		problems.append("The quest's props cost %d draws and %d triangles." % [props.x, props.y])
	for made: Array in [["Rockfalls", _rubble(), RUBBLE_WAS, 3], ["Arches", _arch(), ARCH_WAS, 3], ["The camp", camp, CAMP_WAS, 1]]:
		var cost: Vector2i = _cost(made[1])
		(made[1] as Node).free()
		var more: Vector2i = (cost - (made[2] as Vector2i)) * int(made[3])
		if more.x > 0 or more.y > MORE_TRIANGLES:
			problems.append("%s cost %d more draws and %d more triangles." % [made[0], more.x, more.y])
	return " ".join(problems)
