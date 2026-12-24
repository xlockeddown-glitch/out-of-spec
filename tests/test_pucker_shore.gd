extends RefCounted
## Slice 488: the shore of Pucker Lake: its bank, its stones, the three trickles that
## feed it and the shine on the water. Ranges only, so that the art can still be tuned.

const Stages: GDScript = preload("res://tests/test_pucker_stages.gd")
const PIECES: Array[String] = ["PuckerBank", "PuckerStones", "PuckerRust", "PuckerMoss"]
## Nothing people walk over stands more than this over the ground, meters.
const BANK_MOST_M: float = 0.12
const PADS: Array[Rect2] = [PuckerLake.PAD_SOUTH, PuckerLake.PAD_WEST]
## The whole shore with its shine, in triangles.
const SHORE_TRIANGLES: int = 30000
const STAGE_SURFACES: int = 110


func _on_a_lake(body: Callable) -> String:
	return Stages.new()._on_a_lake(body)


func _view(root: Node3D) -> PuckerLook.View:
	PuckerLook.add_to(root)
	return root.get_node("PuckerView") as PuckerLook.View


func _arrays(root: Node3D, called: String) -> Array:
	return ((root.find_child(called, true, false) as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)


func _spots(root: Node3D, called: String) -> PackedVector3Array:
	return _arrays(root, called)[Mesh.ARRAY_VERTEX]


## Where a person stands: the pads, the dock's shore end, the mats, Odile's chair and hut.
func _is_kept_clear(at: Vector2) -> bool:
	for pad: Rect2 in PADS:
		if pad.grow(-0.02).has_point(at):
			return true
	for spot: Vector2 in PuckerLook.UMBRELLAS_AT:
		if at.distance_to(spot) < 1.0:
			return true
	for spot: Vector2 in [PuckerLook.CHAIR_AT, PuckerLook.HUT_AT, PuckerLook.TOWEL_AT, PuckerLook.SIGN_AT]:
		if at.distance_to(spot) < 0.8:
			return true
	return false


func test_the_bank_covers_the_rim_unevenly_and_stays_low() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		_view(root)
		var least_m: float = INF
		var most_m: float = 0.0
		var covered: int = 0
		for turn: int in 180:
			var way: float = TAU * turn / 180.0
			var wide: float = PuckerLook.bank_in(way) + PuckerLook.bank_out(way)
			least_m = minf(least_m, wide)
			most_m = maxf(most_m, wide)
			if PuckerLook.bank_share(PuckerLook._on_shore(way, 0.0)) > 0.5:
				covered += 1
		if least_m < 0.3 or most_m < least_m * 1.8:
			return "the bank is %.2f to %.2f m wide, which is too even." % [least_m, most_m]
		if covered < 90:
			return "the bank covers only %d of 180 places on the rim." % covered
		var rim: Dictionary[int, bool] = {}
		var stones: PackedVector4Array = PuckerLook.stone_places()
		for called: String in ["PuckerBank", "PuckerRust", "PuckerMoss"]:
			for spot: Vector3 in _spots(root, called):
				var at := Vector2(spot.x, spot.z)
				var shore: float = PuckerLake.shore_m(at)
				if called == "PuckerBank" and absf(shore) < 0.3:
					rim[posmod(roundi(PuckerLook._round_at(at) / TAU * 60.0), 60)] = true
				# Moss and rust lie on the stones as well, which are no part of the bank.
				if called != "PuckerBank" and _on_a_stone(at, stones):
					continue
				var over: float = spot.y - maxf(PuckerLook._over(at, 0.18), PuckerLake.WATER_LEVEL_M)
				if over > BANK_MOST_M + 0.03:
					return "%s stands %.3f m over the ground at %s." % [called, over, at]
		return "" if rim.size() >= 45 else "the bank meets only %d of 60 parts of the rim." % rim.size())


## Those of `places` that no triangle of `faces` lies over, seen from above.
func _uncovered(faces: PackedVector3Array, places: PackedVector2Array) -> Array[Vector2]:
	# Triangles by the square meters they reach over, so that each place looks at a few only.
	var near: Dictionary[Vector2i, PackedInt32Array] = {}
	for i: int in range(0, faces.size(), 3):
		var box := Rect2(faces[i].x, faces[i].z, 0.0, 0.0).expand(Vector2(faces[i + 1].x, faces[i + 1].z)).expand(Vector2(faces[i + 2].x, faces[i + 2].z))
		for x: int in range(floori(box.position.x), floori(box.end.x) + 1):
			for z: int in range(floori(box.position.y), floori(box.end.y) + 1):
				if not near.has(Vector2i(x, z)):
					near[Vector2i(x, z)] = PackedInt32Array()
				near[Vector2i(x, z)].append(i)
	var out: Array[Vector2] = []
	for at: Vector2 in places:
		var over: bool = false
		for i: int in near.get(Vector2i(at.floor()), PackedInt32Array()):
			over = over or Geometry2D.point_is_inside_triangle(at, Vector2(faces[i].x, faces[i].z), Vector2(faces[i + 1].x, faces[i + 1].z), Vector2(faces[i + 2].x, faces[i + 2].z))
		if not over:
			out.append(at)
	return out


func test_the_bank_has_no_hole() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		_view(root)
		var places := PackedVector2Array()
		for turn: int in 720:
			# Off the bank's own corners, which lie at whole parts of the round.
			var way: float = TAU * (turn + 0.37) / 720.0
			for share: float in [0.03, 0.2, 0.4, 0.6, 0.8, 0.97]:
				places.append(PuckerLook._on_shore(way, lerpf(-PuckerLook.bank_in(way), PuckerLook.bank_out(way), share)))
		var bare: Array[Vector2] = _uncovered((root.get_node("PuckerBank") as MeshInstance3D).mesh.get_faces(), places)
		return "" if bare.is_empty() else "the bank has a hole at %s, and %d more places." % [bare[0], bare.size() - 1])


func _on_a_stone(at: Vector2, stones: PackedVector4Array) -> bool:
	for stone: Vector4 in stones:
		if at.distance_to(Vector2(stone.x, stone.y)) < stone.z * 1.6 + 0.1:
			return true
	return false


func test_no_stone_or_bank_where_people_stand() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		_view(root)
		for stone: Vector4 in PuckerLook.stone_places():
			var at := Vector2(stone.x, stone.y)
			if _is_kept_clear(at) or PuckerLook.DOCK_CLEAR.has_point(at) or PuckerLake.groove_gap_m(at) < stone.z:
				return "a stone lies where someone walks, at %s." % at
		for called: String in PIECES:
			for spot: Vector3 in _spots(root, called):
				var at := Vector2(spot.x, spot.z)
				if PuckerLake.groove_gap_m(at) < 1.0:
					continue
				if (_is_kept_clear(at) or PuckerLook.DOCK_CLEAR.has_point(at)) and spot.y > maxf(PuckerLook._ground(at), PuckerLake.WATER_LEVEL_M) + 0.03:
					return "%s covers a place people stand, at %s." % [called, at]
				if PuckerLook.DOCK_CLEAR.has_point(at) and spot.y > maxf(PuckerLook._over(at, 0.2), PuckerLake.WATER_LEVEL_M) + 0.1:
					return "%s stands up through the dock at %s." % [called, at]
		for called: String in PIECES:
			if not (root.find_child(called, true, false) as Node).find_children("*", "CollisionObject3D", true, false).is_empty():
				return "%s stops a walker." % called
		return "")


## The highest point of a mesh over the squares that stop a walker, as [height, where], and in `mouths`
## how far each groove's mouth is from the nearest of its tops that stand out of the water.
func _highest_over(mesh: ArrayMesh, blocks: Array[Rect2], mouths: Array[float]) -> Array:
	var arrays: Array = mesh.surface_get_arrays(0)
	var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var highest: Array = [-INF, Vector2.ZERO]
	for i: int in range(0, order.size(), 3):
		var a: Vector3 = spots[order[i]]
		var b: Vector3 = spots[order[i + 1]]
		var c: Vector3 = spots[order[i + 2]]
		if maxf(a.y, maxf(b.y, c.y)) <= PuckerLake.WATER_LEVEL_M:
			continue
		for groove: int in mouths.size():
			mouths[groove] = minf(mouths[groove], Vector2(a.x, a.z).distance_to(PuckerLake.GROOVES[groove][0]))
		var flat := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
		# An upright face has a top beside it, which is looked at instead.
		if absf((flat[1] - flat[0]).cross(flat[2] - flat[0])) < 0.00001:
			continue
		var box := Rect2(flat[0], Vector2.ZERO).expand(flat[1]).expand(flat[2])
		var lean := Plane(a, b, c)
		for block: Rect2 in blocks:
			if not block.intersects(box):
				continue
			var square := PackedVector2Array([block.position, Vector2(block.end.x, block.position.y), block.end, Vector2(block.position.x, block.end.y)])
			for part: PackedVector2Array in Geometry2D.intersect_polygons(flat, square):
				for at: Vector2 in part:
					var y: float = (lean.d - lean.normal.x * at.x - lean.normal.z * at.y) / lean.normal.y
					if y > highest[0]:
						highest = [y, at]
	return highest


## The first mouth with no fan, or -1. A fan is ground above the water, over the water by the mouth. The bank is
## let down under the water there; only the end of the groove's lining is left, which is less than `least_m2`.
func _bare_mouth(mesh: ArrayMesh, least_m2: float) -> int:
	var faces: PackedVector3Array = mesh.get_faces()
	for groove: int in PuckerLake.GROOVES.size():
		var area_m2: float = 0.0
		for i: int in range(0, faces.size(), 3):
			var middle: Vector3 = (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
			var at := Vector2(middle.x, middle.z)
			if middle.y <= PuckerLake.WATER_LEVEL_M or at.distance_to(PuckerLake.GROOVES[groove][0]) > 0.8 or PuckerLake.shore_m(at) > -0.1:
				continue
			var one: Vector3 = faces[i + 1] - faces[i]
			var two: Vector3 = faces[i + 2] - faces[i]
			area_m2 += absf(Vector2(one.x, one.z).cross(Vector2(two.x, two.z))) / 2.0
		if area_m2 < least_m2:
			return groove
	return -1


## Where the deep water stops a walker nothing of the shore looks like ground: it stays under the water.
func test_no_ground_is_drawn_where_the_water_stops_a_walker() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		var blocks: Array[Rect2] = PuckerLake.blocks()
		if blocks.size() < 20:
			return "only %d rows of the deep water stop a walker." % blocks.size()
		var seen: Dictionary[Mesh, Array] = {}
		for stage: int in 8:
			view.set_stage(stage, false)
			for called: String in PIECES + ["PuckerShine"]:
				var piece := root.find_child(called, true, false) as MeshInstance3D
				if not piece.visible:
					continue
				if not piece.global_transform.is_equal_approx(Transform3D.IDENTITY):
					return "%s is moved at stage %d." % [called, stage]
				if not seen.has(piece.mesh):
					var mouths: Array[float] = [INF, INF, INF]
					seen[piece.mesh] = _highest_over(piece.mesh as ArrayMesh, blocks, mouths)
					if called == "PuckerBank" and mouths.max() > 0.4:
						return "no fan stands out of the water at one of the mouths: %s m." % [mouths]
					# Without its fan a mouth has 0 there; with it 0.128 or more.
					var bare: int = _bare_mouth(piece.mesh as ArrayMesh, 0.06) if called == "PuckerBank" else -1
					if bare >= 0:
						return "the mouth of groove %d has no fan." % bare
				# The shine, with the trickles in it, is a film of water, so it may lie on it.
				var most_m: float = 0.03 if called == "PuckerShine" else 0.0
				var over: float = seen[piece.mesh][0] - PuckerLake.WATER_LEVEL_M
				if over > most_m + 0.001:
					return "stage %d: %s stands %.3f m out of the water at %s, where nobody can walk." % [stage, called, over, seen[piece.mesh][1]]
		return "")


func test_stones_lie_in_clusters_with_open_shore_between() -> String:
	var stones: PackedVector4Array = PuckerLook.stone_places()
	var rounds: Array[float] = []
	var least: float = INF
	var most: float = 0.0
	var many: Dictionary[int, int] = {}
	for stone: Vector4 in stones:
		rounds.append(PuckerLook._round_at(Vector2(stone.x, stone.y)))
		least = minf(least, stone.z)
		most = maxf(most, stone.z)
		many[int(stone.w)] = many.get(int(stone.w), 0) + 1
	if stones.size() < 24 or most < least * 2.0:
		return "%d stones from %.2f to %.2f m." % [stones.size(), least, most]
	for cluster: int in many:
		if many[cluster] < 2 or many[cluster] > 9:
			return "cluster %d has %d stones." % [cluster, many[cluster]]
	rounds.sort()
	var gaps: Array[float] = []
	for i: int in rounds.size():
		gaps.append(rad_to_deg(fposmod(rounds[(i + 1) % rounds.size()] - rounds[i], TAU)))
	gaps.sort()
	var middle: float = gaps[gaps.size() >> 1]
	if gaps[-1] < 25.0 or gaps[-4] < 9.0 or gaps[-4] < middle * 3.0:
		return "the stones are too evenly spread: gaps %.1f at the middle, %.1f and %.1f at the top." % [middle, gaps[-4], gaps[-1]]
	return ""


func test_each_trickle_runs_down_its_groove_to_the_water() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		_view(root)
		var drawn: PackedVector3Array = _spots(root, "PuckerShine")
		for groove: int in PuckerLake.GROOVES.size():
			var line: PackedVector3Array = PuckerLook.trickle_line(groove)
			var head := Vector2(line[-1].x, line[-1].z)
			if PuckerLake.shore_m(Vector2(line[0].x, line[0].z)) > -0.1 or head.distance_to(PuckerLake.GROOVES[groove][-1]) > 1.2:
				return "trickle %d runs from %s to %s, not from its groove's head to the water." % [groove, head, line[0]]
			for i: int in line.size():
				var at := Vector2(line[i].x, line[i].z)
				var bed: float = maxf(PuckerLook._ground(at), PuckerLake.WATER_LEVEL_M)
				if line[i].y < bed - 0.001 or line[i].y > bed + 0.25:
					return "trickle %d is %.2f m off the land at %s." % [groove, line[i].y - bed, at]
				if i > 0 and (at.distance_to(Vector2(line[i - 1].x, line[i - 1].z)) > 0.9 or line[i].y < line[i - 1].y - 0.061):
					return "trickle %d breaks or runs uphill at %s." % [groove, at]
				var near: float = INF
				for spot: Vector3 in drawn:
					near = minf(near, line[i].distance_squared_to(spot))
				if sqrt(near) > 0.35:
					return "trickle %d is not drawn at %s." % [groove, at]
		return "")


## The three mouths are told apart by their fans' reach, their color and what lies in them.
func test_the_three_grooves_differ() -> String:
	for i: int in 3:
		for other: int in range(i + 1, 3):
			if PuckerLook.TRICKLES[i].is_equal_approx(PuckerLook.TRICKLES[other]) or PuckerLook.GROOVE_BEDS[i].is_equal_approx(PuckerLook.GROOVE_BEDS[other]) \
					or is_equal_approx(PuckerLook.FAN_M[i], PuckerLook.FAN_M[other]) or PuckerLook.GRAVEL_TONES[i] == PuckerLook.GRAVEL_TONES[other]:
				return "grooves %d and %d look the same." % [i, other]
	return ""


func _shine(view: PuckerLook.View) -> Dictionary:
	var out: Dictionary = {}
	for called: String in ["shallow", "deep", "foam", "cloudy"]:
		out[called] = view._shine_mat.get_shader_parameter(called)
	out["bank"] = view._bank_mat.albedo_color
	out["rust"] = (view._rust.material_override as StandardMaterial3D).alpha_scissor_threshold
	return out


func _is_between(low: float, at: float, high: float) -> bool:
	return at > minf(low, high) + 0.001 and at < maxf(low, high) - 0.001


func test_the_shore_changes_with_the_water_and_ends_like_a_load() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		if (root.get_node("PuckerShine") as MeshInstance3D).material_override != view._shine_mat:
			return "the shine is not drawn with the finish that changes."
		var before: int = root.find_children("*", "", true, false).size()
		view.set_stage(4, false)
		var from_rust: float = (view._rust.material_override as StandardMaterial3D).alpha_scissor_threshold
		var from: Dictionary = _shine(view)
		view.set_stage(5, true)
		if _shine(view) != from:
			return "the shine jumps as the change starts."
		Stages.new()._run(view, PuckerLook.CHANGE_S * 0.5)
		var half_rust: float = (view._rust.material_override as StandardMaterial3D).alpha_scissor_threshold
		var half: Dictionary = _shine(view)
		Stages.new()._run(view, PuckerLook.CHANGE_S)
		var played_rust: float = (view._rust.material_override as StandardMaterial3D).alpha_scissor_threshold
		if not _is_between(from_rust, half_rust, played_rust):
			return "the rust goes at once: %.2f, %.2f, %.2f." % [from_rust, half_rust, played_rust]
		var played: Dictionary = _shine(view)
		if not _is_between(from["cloudy"], half["cloudy"], played["cloudy"]) or not _is_between((from["shallow"] as Color).r, (half["shallow"] as Color).r, (played["shallow"] as Color).r):
			return "the shine does not fade with the water."
		view.set_stage(0, false)
		view.set_stage(5, false)
		var loaded: Dictionary = _shine(view)
		for called: String in loaded:
			if not (loaded[called].is_equal_approx(played[called]) if loaded[called] is Color else is_equal_approx(loaded[called], played[called])):
				return "%s ends at %s when played, at %s when loaded." % [called, played[called], loaded[called]]
		view.set_stage(0, false)
		var after: int = root.find_children("*", "", true, false).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion()).size()
		return "" if after == before else "%d nodes before the changes, %d after." % [before, after])


## All of the shore that changes with the stage.
func _shore(view: PuckerLook.View) -> Dictionary:
	var out: Dictionary = _shine(view)
	out["bank"] = view._bank_mat.albedo_color
	out["stones"] = view._stone_mat.albedo_color
	for patchy: Array in [["rust", view._rust], ["moss", view._moss]]:
		out[patchy[0]] = ((patchy[1] as MeshInstance3D).material_override as StandardMaterial3D).alpha_scissor_threshold
		out[patchy[0] + " shown"] = float((patchy[1] as MeshInstance3D).visible)
	return out


func _unlike(a: Dictionary, b: Dictionary) -> String:
	for called: String in a:
		if not (a[called].is_equal_approx(b[called]) if a[called] is Color else is_equal_approx(a[called], b[called])):
			return "%s is %s, not %s" % [called, a[called], b[called]]
	return ""


## A change that starts while another is still going on takes over from what is shown and ends like a load.
func test_a_shore_change_cut_short_by_another_ends_right() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		for last: int in [7, 2]:
			view.set_stage(last, false)
			var loaded: Dictionary = _shore(view)
			view.set_stage(4, false)
			var start: Dictionary = _shore(view)
			view.set_stage(5, true)
			Stages.new()._run(view, PuckerLook.CHANGE_S * 0.5)
			var half: Dictionary = _shore(view)
			if _unlike(half, start) == "":
				return "halfway from 4 to 5 the shore has not changed."
			view.set_stage(last, true)
			var wrong: String = _unlike(_shore(view), half)
			if wrong != "":
				return "from 4 to 5 and then %d the shore jumps: %s." % [last, wrong]
			Stages.new()._run(view, PuckerLook.CHANGE_S + 0.1)
			wrong = _unlike(_shore(view), loaded)
			if wrong != "":
				return "from 4 to 5 and then %d the shore ends wrong: %s." % [last, wrong]
		return "")


## The shine lies clear of the bed's color, so that the two never flicker, and close to the land at its edge.
func test_the_shine_lies_clear_of_the_bed() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		_view(root)
		var arrays: Array = _arrays(root, "PuckerShine")
		for i: int in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			if (arrays[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[i].x > 0.5:
				continue
			var spot: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
			var at := Vector2(spot.x, spot.z)
			var over: float = spot.y - PuckerLook._ground(at) - PuckerLook.BED_LIFT_M
			if over < 0.0105:
				return "the shine is only %.3f m over the bed at %s." % [over, at]
			if spot.y > maxf(PuckerLook._ground(at), PuckerLake.WATER_LEVEL_M) + 0.045:
				return "the shine hangs over the shore at %s." % at
		return "")


func test_the_shine_is_still_with_reduced_effects() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		view._process(0.05)
		if view._shine_mat.get_shader_parameter("moving") != 1.0:
			return "the shine does not move."
		GameSettings.set_reduced_effects(true)
		view._process(0.05)
		var still: bool = view._shine_mat.get_shader_parameter("moving") == 0.0
		view.set_stage(5, true)
		var ended: bool = view._blend >= 1.0 and is_equal_approx(view._shine_mat.get_shader_parameter("cloudy"), PuckerLook.shore_of(5)[2].a)
		GameSettings.set_reduced_effects(false)
		return "" if still and ended else "with reduced effects the shine moves on (still %s, ended %s)." % [still, ended])


## Rust is thick at first and gone at the end; moss comes only once the water is clean.
func test_rust_goes_and_moss_comes() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		var last: float = -1.0
		for stage: int in 8:
			view.set_stage(stage, false)
			var hold: float = (view._rust.material_override as StandardMaterial3D).alpha_scissor_threshold
			if hold < last or view._moss.visible != (stage >= 6) or view._rust.visible != (stage < 7):
				return "stage %d: rust %s at %.2f, moss %s." % [stage, view._rust.visible, hold, view._moss.visible]
			last = hold
		return "")


## A second farm gets the very same shore, drawn from the same meshes, and no other dice are thrown.
func test_the_shore_is_built_the_same_each_time() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var made: Array[Callable] = [PuckerLook._banks, PuckerLook._stones, PuckerLook._rust, PuckerLook._moss, PuckerLook._shine]
		seed(488)
		var expected: int = randi()
		seed(488)
		var first: Array = made.map(func(make: Callable) -> Variant: return make.call())
		if randi() != expected:
			return "building the shore takes from the game's own random numbers."
		for i: int in made.size():
			var again: Variant = made[i].call()
			if again.spots != first[i].spots or again.colors != first[i].colors or again.order != first[i].order:
				return "%s comes out different the second time." % made[i].get_method()
		_view(root)
		var other := Node3D.new()
		root.add_child(other)
		PuckerLook.add_to(other)
		var seen: Array[Mesh] = []
		for called: String in PIECES + ["PuckerShine"]:
			var kept: Mesh = (root.get_node(called) as MeshInstance3D).mesh
			if kept in seen:
				return "%s is drawn from another piece's mesh." % called
			seen.append(kept)
			if (root.get_node(called) as MeshInstance3D).mesh != (other.get_node(called) as MeshInstance3D).mesh:
				return "%s is built again for a second farm." % called
		return "")


func test_the_shore_stays_cheap() -> String:
	return _on_a_lake(func(root: Node3D) -> String:
		var view: PuckerLook.View = _view(root)
		view.set_stage(7, false)
		var triangles: int = 0
		var shadows: int = 0
		for called: String in PIECES + ["PuckerShine"]:
			var piece := root.find_child(called, true, false) as MeshInstance3D
			if piece.mesh.get_surface_count() != 1:
				return "%s takes %d draws." % [called, piece.mesh.get_surface_count()]
			@warning_ignore("integer_division")
			triangles += (_arrays(root, called)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			shadows += int(piece.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if triangles > SHORE_TRIANGLES or shadows > 1:
			return "the shore has %d triangles and %d shadows." % [triangles, shadows]
		var surfaces: int = 0
		for node: Node in view._stage_root.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (node as MeshInstance3D).mesh
			surfaces += mesh.get_surface_count() if mesh != null else 0
		return "" if surfaces <= STAGE_SURFACES else "the last stage's props take %d draws." % surfaces)
