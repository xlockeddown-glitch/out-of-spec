extends RefCounted
## Slice 639: the modeled fittings on the two station decks and in the beds of Burrow End, in the live scenes.

const House: GDScript = preload("res://tests/test_burrow_bed_ui.gd")
const Larder: GDScript = preload("res://tests/test_larder.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const FLAT_M: float = 0.02
## Each click on Phobos' deck: the cell it is in, its middle over the floor and its size.
const PHOBOS_CLICKS: Dictionary[String, Array] = {
	"HatchUp": [PhobosDepth.HATCH_CELL, 1.2, Vector3(2.2, 2.6, 2.2), ["HatchUpProp/Ladder"]],
	"WipeStop": [PhobosDepth.WIPE_CELL, 0.8, Vector3(1.6, 1.6, 1.2), ["WipeStopProp/Basin"]],
	"LarderBulkheadClick": [Vector2i(4, 10), 1.8, Vector3(0.45, 3.6, 3.0), ["LarderBulkhead/Leaves"]],
	"Larder_dock": [Vector2i(3, 10), 0.6, Vector3(1.8, 1.2, 1.6), ["LarderDock", "LarderCrate"]],
	"Larder_release": [Vector2i(1, 11), 0.6, Vector3(1.8, 1.2, 1.6), ["LarderReleaseStand"]],
	"Larder_gauge": [Vector2i(1, 8), 0.6, Vector3(1.8, 1.2, 1.6), ["LarderGaugeStand"]],
	"Larder_thermometer": [Vector2i(2, 8), 0.6, Vector3(1.8, 1.2, 1.6), ["LarderThermometerStand"]],
	"Larder_scale": [Vector2i(3, 8), 0.6, Vector3(1.8, 1.2, 1.6), ["LarderScaleStand"]],
}
## What the pieces of a place may cost: triangles and surfaces. Together at most 20,000 and 10 more than the boxes were.
const PHOBOS_COST := Vector2i(17000, 21)
const DEIMOS_COST := Vector2i(1600, 1)  # Each canister.
const BED_COST := Vector2i(6000, 4)  # Each bed.


# --- Helpers -------------------------------------------------------------------------

func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _on_deck(script: GDScript, check: Callable) -> String:
	var scene: Node = (load(script.SCENE_PATH) as PackedScene).instantiate()
	_tree().root.add_child(scene)
	await _tree().process_frame
	var held: Array = [GameState.larder_state, GameState.quest_state]
	var problem: String = await check.call(scene)
	scene.free()
	GameState.larder_state = held[0]
	GameState.quest_state = held[1]
	return problem


## Puts the crate and the bed lights in a state in which they are shown.
func _set_larder(crate: String, calibrated: Array) -> void:
	GameState.larder_state = GameState.larder_state.duplicate(true)
	GameState.larder_state["crate"] = crate
	GameState.larder_state["calibrated"] = calibrated
	GameState.larder_changed.emit()


func _in_the_beds(check: Callable) -> String:
	return await House.new()._in_the_house("beds", func(world: RefCounted, scene: WalkAreaScene) -> String:
		return await check.call(world, scene.find_child("BurrowEndRoom", true, false)))


func _meshes(of: Node, shown_only: bool = true) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	if of is MeshInstance3D:
		found.append(of)
	for one: MeshInstance3D in of.find_children("*", "MeshInstance3D", true, false):
		found.append(one)
	return found.filter(func(one: MeshInstance3D) -> bool: return one.mesh != null and (one.is_visible_in_tree() or not shown_only))


## The triangles a node really draws, seen from `above`. Hidden meshes do not count.
func _faces(of: Node, above: Node3D) -> PackedVector3Array:
	var found: PackedVector3Array = []
	for one: MeshInstance3D in _meshes(of):
		found.append_array(above.global_transform.affine_inverse() * one.global_transform * one.mesh.get_faces())
	return found


func _bounds(faces: PackedVector3Array) -> AABB:
	var box := AABB(faces[0], Vector3.ZERO)
	for point: Vector3 in faces:
		box = box.expand(point)
	return box


## The highest surface over a point of the ground, or -1.
func _top(faces: PackedVector3Array, x: float, z: float) -> float:
	var best: float = -1.0
	var from := Vector3(x, 9, z)
	for i: int in range(0, faces.size(), 3):
		if minf(minf(faces[i].x, faces[i + 1].x), faces[i + 2].x) > x or maxf(maxf(faces[i].x, faces[i + 1].x), faces[i + 2].x) < x:
			continue
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			best = maxf(best, (hit as Vector3).y)
	return best


func _bare(of: Node) -> String:
	for one: MeshInstance3D in _meshes(of, false):
		if one.mesh is PrimitiveMesh and one.name != "Soil":
			return "%s is a bare %s." % [of.get_path_to(one), one.mesh.get_class()]
	return ""


func _cost(of: Array[Node]) -> Vector2i:
	var cost := Vector2i.ZERO
	for node: Node in of:
		for one: MeshInstance3D in _meshes(node, false):
			cost += Vector2i(one.mesh.get_faces().size() / 3, one.mesh.get_surface_count())
	return cost


func _click_fault(root: Node, title: String, at: Vector3, size: Vector3, layer: int = 8) -> String:
	var click := root.get_node_or_null(title) as Clickable
	if click == null:
		return "There is no click %s." % title
	var shape := click.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	if not click.position.is_equal_approx(at) or not (shape.shape as BoxShape3D).size.is_equal_approx(size) or not shape.position.is_zero_approx():
		return "%s is at %s, %s big." % [title, click.position, (shape.shape as BoxShape3D).size]
	if click.collision_mask != 0 or click.collision_layer != layer:
		return "%s is on layer %d, not %d." % [title, click.collision_layer, layer]
	return ""


# --- The decks -----------------------------------------------------------------------

func test_phobos_clicks_stay_and_each_has_its_modeled_piece() -> String:
	return await _on_deck(PhobosDeep, func(scene: PhobosDeep) -> String:
		var root: Node3D = scene._deck_root
		# The quest is not on the books, so the bulkhead is shut and nothing behind it can be used.
		GameState.quest_state = {}
		_set_larder("at_dock", [])
		for title: String in PHOBOS_CLICKS:
			var one: Array = PHOBOS_CLICKS[title]
			var cell: Vector3 = PhobosDepth.cell_to_world(one[0])
			var at: Vector3 = cell + Vector3.UP * one[1]
			var fault: String = _click_fault(root, title, at, one[2], 0 if title.begins_with("Larder_") else 8)
			if fault != "":
				return fault
			var faces: PackedVector3Array = []
			for path: String in one[3]:
				if root.get_node_or_null(path) == null:
					return "There is no %s." % path
				fault = _bare(root.get_node(path))
				if fault != "":
					return fault
				if _faces(root.get_node(path), root).is_empty():
					return "%s is not shown." % path
				faces.append_array(_faces(root.get_node(path), root))
			# Something is drawn in the middle half of the click box.
			var middle := AABB(at - one[2] * 0.25, one[2] * 0.5)
			var covered: bool = false
			for i: int in range(0, faces.size(), 3):
				covered = covered or middle.intersects(AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2]))
			if not covered:
				return "%s has nothing drawn in its middle." % title
			# And it leaves the way past it free: at most a hand past the box, on the floor.
			var box: AABB = _bounds(faces)
			var room: AABB = AABB(at - one[2] * 0.5, one[2]).grow(0.14)
			if title == "HatchUp":
				room = room.grow(0.3)
			if not room.encloses(box) or box.position.y < cell.y - 0.12:
				return "%s's piece is %s, and its box %s." % [title, box, room]
		return ""
	)


func test_the_other_clicks_and_the_bulkhead_solid_stay() -> String:
	var fault: String = await _on_deck(PhobosDeep, func(scene: PhobosDeep) -> String:
		var root: Node3D = scene._deck_root
		var solid := root.get_node_or_null("LarderBulkhead") as StaticBody3D
		var at: Vector3 = PhobosDepth.cell_to_world(LarderWing.BULKHEAD) + Vector3.UP * 1.8
		if solid == null or solid.position + (solid.find_children("*", "CollisionShape3D", true, false)[0] as Node3D).position != at:
			return "The bulkhead's solid has moved."
		if ((solid.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D).shape as BoxShape3D).size != Vector3(0.45, 3.6, 3.0):
			return "The bulkhead's solid has another size."
		for title: String in ["LarderFrame", "LarderDock", "LarderCrate", "LarderReleaseStand", "LarderGaugeStand", "LarderThermometerStand", "LarderScaleStand"]:
			if not root.get_node(title).find_children("*", "CollisionObject3D", true, false).is_empty():
				return "%s has a body of its own." % title
		return _click_fault(root, "LiftDown", PhobosDepth.cell_to_world(PhobosDepth.LIFT_DOWN_CELL) + Vector3.UP * 0.8, Vector3(2.2, 1.6, 2.2))
	)
	if fault != "":
		return fault
	return await _on_deck(DeimosDeep, func(scene: DeimosDeep) -> String:
		var problem: String = _click_fault(scene._deck_root, "HatchUp", DeimosDepth.cell_to_world(DeimosDepth.HATCH_CELL) + Vector3.UP * 1.2, Vector3(2.2, 2.6, 2.2))
		return problem if problem != "" else _click_fault(scene._deck_root, "WipeStop", DeimosDepth.cell_to_world(DeimosDepth.WIPE_CELL) + Vector3.UP * 0.8, Vector3(1.6, 1.6, 1.4))
	)


## The fittings have their own quick builder. A triangle wound the wrong way would be a hole in the piece.
func test_every_face_looks_outward() -> String:
	var pieces: Dictionary[String, ArrayMesh] = {
		"frame": DeepFittings.door_frame(), "door": DeepFittings.cold_door(), "dock": DeepFittings.dock(), "crate": DeepFittings.store_crate(),
		"gauge": DeepFittings.bed("gauge"), "thermometer": DeepFittings.bed("thermometer"), "scale": DeepFittings.bed("scale"),
		"release": DeepFittings.release(), "canister": DeepFittings.canister(), "soil": DeepFittings.soil(), "dug": DeepFittings.dug(),
		"board": DeepFittings.board(Vector2(3.0, 1.06), Color.BROWN, Color.TAN), "post": DeepFittings.post(Color.BROWN), "bed light": DeepFittings.bed_light(),
	}
	for title: String in pieces:
		for surface: int in pieces[title].get_surface_count():
			var arrays: Array = pieces[title].surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i: int in range(0, index.size(), 3):
				var face: Vector3 = (points[index[i + 2]] - points[index[i]]).cross(points[index[i + 1]] - points[index[i]])
				var out: Vector3 = normals[index[i]] + normals[index[i + 1]] + normals[index[i + 2]]
				if not out.is_finite() or (face.length() > 0.000001 and face.dot(out) <= 0.0):
					return "The %s has a face that looks inward at %s." % [title, points[index[i]]]
	return ""


func _kit() -> DeepFittings.Kit:
	return DeepFittings.Kit.new(Color.GRAY)


## What a mesh holds. It is negative when the mesh is inside out, whatever its normals say.
func _volume(mesh: Mesh) -> float:
	var faces: PackedVector3Array = mesh.get_faces()
	var sum: float = 0.0
	for i: int in range(0, faces.size(), 3):
		sum += faces[i].dot(faces[i + 2].cross(faces[i + 1])) / 6.0
	return sum


## Each kind of part on its own, since the test above only compares a face with its own normal.
func test_no_part_is_inside_out() -> String:
	var hoop: DeepFittings.Kit = _kit()
	hoop.lathe(Vector3.ZERO, DeepFittings._hoop(0.3, 0.04), Color.RED, [], 20)
	var can: DeepFittings.Kit = _kit()
	can.can(Vector3.ZERO, 0.1, 0.5, Color.RED, 0.02, 20)
	var rod: DeepFittings.Kit = _kit()
	rod.rod(Vector3.ZERO, Vector3(0.3, 0.0, 0.4), 0.1, Color.RED, 20)
	var clump: DeepFittings.Kit = DeepFittings._lump(0.1, Color.RED)
	# A little under the full bodies: a ring, two drums and a ball in cubic meters.
	var parts: Dictionary[String, Array] = {
		"hoop": [hoop.finish(), 0.0075, 0.0095], "can": [can.finish(), 0.0135, 0.0158],
		"rod": [rod.finish(), 0.012, 0.0158], "clump": [clump.finish(), 0.002, 0.0042],
	}
	for title: String in parts:
		var volume: float = _volume(parts[title][0])
		if volume < parts[title][1] or volume > parts[title][2]:
			return "The %s holds %.5f cubic meters." % [title, volume]
	var arrays: Array = (parts["hoop"][0] as ArrayMesh).surface_get_arrays(0)
	for i: int in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		var middle: Vector3 = Vector3(at.x, 0, at.z).normalized() * 0.3
		if (at - middle).normalized().dot(arrays[Mesh.ARRAY_NORMAL][i]) < 0.85:
			return "The hoop's normal at %s looks into its rod." % at
	return ""


## A clump is a ball pressed flat. Its light has to fall as on the flat shape, painted or lit.
func test_a_flattened_part_keeps_true_normals() -> String:
	for glow: float in [0.0, 1.0]:
		var ball: DeepFittings.Kit = _kit()
		ball.ball(Vector3.ZERO, 0.2, Color.RED, 24, glow)
		var flat: DeepFittings.Kit = _kit()
		flat.join(ball, Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3(1.0, 0.4, 0.8)), Vector3(1, 2, 3)))
		# Read before the mesh is made, since a mesh stores only the direction.
		for normal: Vector3 in flat._bucket(Color.RED, glow).normals:
			if absf(normal.length() - 1.0) > 0.001:
				return "With glow %.0f a normal is %.3f long." % [glow, normal.length()]
		var mesh: ArrayMesh = flat.finish()
		var arrays: Array = mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if index.is_empty() or absf(mesh.get_aabb().size.y - 0.16) > 0.001:
			return "Setup: the ball is not flat."
		for i: int in range(0, index.size(), 3):
			var face: Vector3 = (points[index[i + 2]] - points[index[i]]).cross(points[index[i + 1]] - points[index[i]]).normalized()
			for k: int in 3:
				var normal: Vector3 = normals[index[i + k]]
				if normal.dot(face) < 0.98:
					return "With glow %.0f the normal %s stands on a face that looks to %s." % [glow, normal, face]
	return ""


func test_a_rod_reaches_its_end_in_every_direction() -> String:
	for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.BACK, Vector3(0.6, -0.8, 0)]:
		var kit: DeepFittings.Kit = _kit()
		kit.rod(Vector3.ZERO, way * 0.5, 0.02, Color.RED)
		var mesh: ArrayMesh = kit.finish()
		var least: float = 9.0
		var most: float = -9.0
		for point: Vector3 in mesh.get_faces():
			least = minf(least, point.dot(way))
			most = maxf(most, point.dot(way))
		if absf(least) > 0.001 or absf(most - 0.5) > 0.001 or _volume(mesh) <= 0.0:
			return "A rod to %s runs from %.3f to %.3f along its way." % [way, least, most]
	return ""


## The kit's own lathe cannot tilt a part. It has to refuse and not draw it upright. Its two errors in the log are meant.
func test_the_lathe_refuses_what_it_cannot_draw() -> String:
	var tilted: DeepFittings.Kit = _kit()
	tilted.can(Vector3.ZERO, 0.1, 0.5, Color.RED, 0.02, 8, 0.0, Color(0, 0, 0, 0), 1.0, Vector3(90, 0, 0))
	var thin: DeepFittings.Kit = _kit()
	thin.can(Vector3.ZERO, 0.1, 0.5, Color.RED, 0.02, 2)
	return "" if tilted._matte.vertices.is_empty() and thin._matte.vertices.is_empty() else "The lathe drew a part it cannot turn or close."


func test_each_piece_has_a_cache_key_of_its_own() -> String:
	if DeepFittings.bed_light() == DeepFittings.bed("light"):
		return "The bed light and a bed share one mesh."
	var size := Vector2(1.0, 0.5)
	var tint := Color(0.5, 0.4, 0.3)
	var near := Color(0.50001, 0.4, 0.3)
	if tint == near:
		return "Setup: the two colors are one."
	if DeepFittings.post(tint) == DeepFittings.post(near):
		return "Two posts of different colors share one mesh."
	var board: ArrayMesh = DeepFittings.board(size, tint, tint)
	if board in [DeepFittings.board(size, near, tint), DeepFittings.board(size, tint, near), DeepFittings.board(Vector2(1.000001, 0.5), tint, tint)]:
		return "Two different boards share one mesh."
	if DeepFittings.post(tint) != DeepFittings.post(Color(0.5, 0.4, 0.3)) or board != DeepFittings.board(size, tint, tint):
		return "The same piece is built twice."
	return ""


func test_the_bulkhead_frame_leaves_the_doorway_open() -> String:
	return await _on_deck(PhobosDeep, func(scene: PhobosDeep) -> String:
		var root: Node3D = scene._deck_root
		var frame: Node = root.get_node_or_null("LarderFrame")
		if frame == null or _bare(frame) != "" or not (frame as Node3D).visible:
			return "The bulkhead has no modeled frame."
		var at: Vector3 = PhobosDepth.cell_to_world(LarderWing.BULKHEAD)
		var way := AABB(at + Vector3(-1.5, 0.05, -1.3), Vector3(3.0, 3.0, 2.6))
		var faces: PackedVector3Array = _faces(frame, root)
		for i: int in range(0, faces.size(), 3):
			if way.intersects(AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])):
				return "The frame stands in the doorway."
		return ""
	)


func test_the_release_and_the_beds_do_not_look_alike() -> String:
	return await _on_deck(PhobosDeep, func(scene: PhobosDeep) -> String:
		var seen: Array[Mesh] = []
		for title: String in ["Release", "Gauge", "Thermometer", "Scale"]:
			var mesh: Mesh = (scene._deck_root.get_node("Larder%sStand" % title) as MeshInstance3D).mesh
			if seen.any(func(other: Mesh) -> bool: return other.get_faces() == mesh.get_faces()):
				return "%s has the shape of another control." % title
			seen.append(mesh)
		# The release is round. A bed is a broad desk.
		var release: Vector3 = seen[0].get_aabb().size
		for i: int in [1, 2, 3]:
			if seen[i].get_aabb().size.x < release.x + 0.1:
				return "A bed is no broader than the release: %s, %s." % [seen[i].get_aabb().size, release]
		return ""
	)


func test_each_bed_light_sits_in_its_console() -> String:
	return await _on_deck(PhobosDeep, func(scene: PhobosDeep) -> String:
		_set_larder("at_dock", ["gauge", "thermometer", "scale"])
		for instrument: String in GameState.LARDER_INSTRUMENTS:
			var light: MeshInstance3D = scene._larder_bed_lights[instrument]
			var at: Vector3 = PhobosDepth.cell_to_world(LarderWing.BEDS[instrument]) + Vector3(0.0, 0.86, 0.51)
			if light.name != "BedLight_" + instrument or not light.position.is_equal_approx(at) or _bare(light) != "":
				return "The %s light has moved or is a bare box." % instrument
			var stand: AABB = _bounds(_faces(scene._deck_root.get_node("Larder%sStand" % instrument.capitalize()), scene._deck_root))
			var lamp: AABB = _bounds(_faces(light, scene._deck_root))
			if not stand.grow(0.04).encloses(lamp):
				return "The %s light floats off its console: %s, %s." % [instrument, lamp, stand]
		return ""
	)


## The quest by its real calls. After each one the live deck shows what the farm's books say.
func test_the_larder_shows_each_state_of_the_quest() -> String:
	var larder: RefCounted = Larder.new()
	# After each step: the larder's state, the quests, whether the bulkhead is shut, and the step's name.
	var seen: Array[Array] = []
	return await _on_deck(PhobosDeep, func(scene: PhobosDeep) -> String:
		var fault: String = larder._with_farm(func(farm: GameStateScript, commands: Node) -> String:
			var root: Node3D = scene._deck_root
			var steps: Array[Array] = [
				["", [], true, false, 0], ["larder_crate", [], false, false, 0], ["larder_dock", [], false, true, 0],
				["larder_calibrate", ["gauge"], false, true, 1], ["larder_calibrate", ["thermometer"], false, true, 2],
				["larder_calibrate", ["scale"], false, true, 3], ["larder_release", [], false, false, 3],
			]
			for step: Array in steps:
				if step[0] == "larder_crate":
					larder._colony(farm)
				elif step[0] == "larder_dock":
					farm._set_place(HOST, Shuttle.PHOBOS, 0)
					if commands.execute(HOST, &"enter_phobos_deep", []) != "":
						return "Setup: go down to the deck."
				elif step[0] == "larder_calibrate":
					commands.execute(HOST, &"larder_wing_presence", [true])
					var unit: DriftingSensor = larder._larder_reference(farm, step[1][0])
					unit.last_cal_day = GameClock.get_day_index()
					unit.cal_due_day = GameClock.get_day_index()
				if step[0] != "" and commands.execute(HOST, StringName(step[0]), step[1]) != "":
					return "%s %s was refused." % [step[0], step[1]]
				GameState.larder_state = farm.larder_state
				GameState.quest_state = farm.quest_state
				GameState.larder_changed.emit()
				var name_now: String = "After %s %s" % [step[0], step[1]]
				var leaves: bool = (root.get_node("LarderBulkhead/Leaves") as Node3D).is_visible_in_tree()
				var click := root.get_node("LarderBulkheadClick") as Clickable
				if leaves != step[2] or click.enabled != step[2]:
					return "%s the door is wrong." % name_now
				if (root.get_node("LarderCrate") as Node3D).is_visible_in_tree() != step[3]:
					return "%s the crate is wrong." % name_now
				for i: int in 3:
					if (root.get_node("BedLight_" + GameState.LARDER_INSTRUMENTS[i]) as Node3D).is_visible_in_tree() != (i < step[4]):
						return "%s the %s light is wrong." % [name_now, GameState.LARDER_INSTRUMENTS[i]]
				# A click never stands over nothing, whatever is hidden.
				for title: String in ["LarderFrame", "LarderDock", "LarderReleaseStand", "LarderGaugeStand", "LarderThermometerStand", "LarderScaleStand"]:
					if not (root.get_node(title) as Node3D).is_visible_in_tree():
						return "%s %s is gone." % [name_now, title]
				seen.append([farm.larder_state.duplicate(true), farm.quest_state.duplicate(true), step[2], name_now])
			return ""
		)
		if fault != "":
			return fault
		if seen.size() != 7:
			return "Setup: %d steps were seen." % seen.size()
		# Once more with a frame between, since the solid changes its layer at the end of one.
		for one: Array in seen:
			GameState.larder_state = one[0]
			GameState.quest_state = one[1]
			GameState.larder_changed.emit()
			await _tree().process_frame
			fault = _layer_fault(scene._deck_root, one[2])
			if fault != "":
				return "%s %s" % [one[3], fault]
		return ""
	)


## The layers of all bodies on the deck with the bulkhead shut or open. 1 stops the walker, 8 takes a click.
func _layer_fault(root: Node, shut: bool) -> String:
	var layers: Dictionary[String, int] = { "HatchUp": 8, "LiftDown": 8, "WipeStop": 8, "LarderBulkhead": 1 if shut else 0, "LarderBulkheadClick": 8 if shut else 0 }
	for title: String in ["dock", "release", "gauge", "thermometer", "scale"]:
		layers["Larder_" + title] = 0 if shut else 8
		if (root.get_node("Larder_" + title) as Clickable).enabled == shut:
			return "Larder_%s is enabled wrongly." % title
	for title: String in layers:
		var layer: int = (root.get_node(title) as CollisionObject3D).collision_layer
		if layer != layers[title]:
			return "%s is on layer %d, not %d." % [title, layer, layers[title]]
	return ""


func test_the_crate_stands_on_the_dock() -> String:
	return await _on_deck(PhobosDeep, func(scene: PhobosDeep) -> String:
		var root: Node3D = scene._deck_root
		_set_larder("at_dock", [])
		var dock: AABB = _bounds(_faces(root.get_node("LarderDock"), root))
		var crate: AABB = _bounds(_faces(root.get_node("LarderCrate"), root))
		var plate: float = 0.0
		for i: int in 23:
			plate = maxf(plate, _top(_faces(root.get_node("LarderDock"), root), crate.get_center().x, crate.get_center().z + 0.01 * i))
		if dock.end.y > 0.35 or plate < 0.03 or absf(crate.position.y - plate) > 0.04:
			return "The crate starts at %.3f, the dock's rollers at %.3f and its lip at %.3f." % [crate.position.y, plate, dock.end.y]
		return ""
	)


func test_one_canister_stands_where_each_drum_stood() -> String:
	return await _on_deck(DeimosDeep, func(scene: DeimosDeep) -> String:
		var grid: PackedStringArray = scene.layout_data["grid"]
		var places: Array[Vector3] = []
		for y: int in DeimosDepth.HEIGHT - 1:
			for x: int in DeimosDepth.WIDTH:
				if grid[y][x] != "." and scene._touches_floor(grid, Vector2i(x, y)) and (x + y) % 5 == 0:
					places.append(DeimosDepth.cell_to_world(Vector2i(x, y)) + Vector3.UP * 3.65)
		var mesh: ArrayMesh = DeepFittings.canister()
		var found: int = 0
		var used: Array[Vector3] = []
		for one: MeshInstance3D in _meshes(scene._deck_root):
			if one.mesh != mesh:
				if one.position.y > 3.3 and places.any(func(at: Vector3) -> bool: return one.position.distance_to(at) < 1.0):
					return "Another piece stands in a canister's place: %s." % one.mesh.get_class()
				continue
			found += 1
			if not places.any(func(at: Vector3) -> bool: return one.position.is_equal_approx(at)):
				return "A canister stands at %s." % one.position
			if used.any(func(at: Vector3) -> bool: return one.position.is_equal_approx(at)):
				return "Two canisters stand at %s." % one.position
			used.append(one.position)
			var box: AABB = one.transform * mesh.get_aabb()
			if absf(box.position.y - 3.2) > 0.03 or maxf(box.size.x, box.size.z) > 2.0:
				return "A canister does not stand on its wall: %s." % box
		if places.is_empty() or found != places.size():
			return "%d canisters for %d places." % [found, places.size()]
		return ""
	)


# --- The beds ------------------------------------------------------------------------

func test_the_soil_is_uneven_and_never_reaches_the_glass() -> String:
	return await _in_the_beds(func(_world: RefCounted, room: Node3D) -> String:
		for i: int in 6:
			var bay: Node3D = room.get_node("Bay%d" % (i + 1))
			for title: String in ["Soil", "Mound", "Glass", "Dug", "Tag", "Tag/Board"]:
				if bay.get_node_or_null(title) == null:
					return "Bay%d has no %s." % [i + 1, title]
			if (bay.get_node("Soil") as Node3D).visible or not (bay.get_node("Mound") as Node3D).is_visible_in_tree():
				return "Bay%d shows the plain block." % (i + 1)
			for title: String in ["Mound", "Dug", "Tag"]:
				var fault: String = _bare(bay.get_node(title))
				if fault != "":
					return "Bay%d: %s" % [i + 1, fault]
			var faces: PackedVector3Array = _faces(bay.get_node("Mound"), bay)
			var all: AABB = _bounds(faces)
			var dug: AABB = _bounds(_faces(bay.get_node("Dug"), bay))
			if maxf(all.end.y, dug.end.y) > DeepFittings.BED_HIGHEST_M:
				return "Bay%d reaches %.2f m, close to the glass at %.2f." % [i + 1, maxf(all.end.y, dug.end.y), BurrowEndRoom.GLASS_M]
			if all.position.x < -1.95 or all.end.x > 1.95 or all.position.z < -1.95 or all.end.z > 1.95:
				return "Bay%d's soil leaves its bed: %s." % [i + 1, all]
			if i > 0:
				continue
			var low: float = 9.0
			var high: float = 0.0
			for x: int in range(-18, 19, 3):
				for z: int in range(-18, 19, 3):
					var top: float = _top(faces, x * 0.1, z * 0.1)
					if top < 0.0:
						return "There is a hole in the soil at %.1f, %.1f." % [x * 0.1, z * 0.1]
					low = minf(low, top)
					high = maxf(high, top)
			if high - low < 0.12:
				return "The soil is a flat slab: from %.3f to %.3f." % [low, high]
			# The drawn colors have a damp side and a dry one.
			var arrays: Array = (bay.get_node("Mound") as MeshInstance3D).mesh.surface_get_arrays(0)
			var damp: float = 0.0
			var dry: float = 0.0
			for k: int in DeepFittings.BED_STEPS + 1:
				damp += (arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[_vertex_near(arrays, Vector2(-1.7, -1.7 + k * 0.02))].get_luminance()
				dry += (arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[_vertex_near(arrays, Vector2(1.5, 1.2 + k * 0.02))].get_luminance()
			if damp > dry * 0.75:
				return "The soil has no damp side: %.2f, %.2f." % [damp, dry]
		return ""
	)


## Where the glass of a bed begins, read from the drawn panes: the inner faces and how high they stand.
func _panes(bay: Node3D) -> Dictionary[String, float]:
	var inner: Dictionary[String, float] = {}
	for one: MeshInstance3D in _meshes(bay.get_node("Glass")):
		for surface: int in one.mesh.get_surface_count():
			var paint := one.get_active_material(surface) as BaseMaterial3D
			if paint == null or paint.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var arrays: Array = one.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = bay.global_transform.affine_inverse() * one.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i: int in range(0, index.size(), 3):
				var box: AABB = AABB(points[index[i]], Vector3.ZERO).expand(points[index[i + 1]]).expand(points[index[i + 2]])
				for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
					if box.size[axis] > 0.001 or box.size[2 - axis] < 2.0:
						continue
					var side: String = "%s%s" % ["x" if axis == Vector3.AXIS_X else "z", "+" if box.position[axis] > 0.0 else "-"]
					inner[side] = minf(inner.get(side, 9.0), absf(box.position[axis]))
					inner["low"] = minf(inner.get("low", 9.0), box.position.y)
					inner["high"] = maxf(inner.get("high", -9.0), box.end.y)
	return inner


## How far the part of `faces` between the pane's foot and its top stays off the nearest pane. Negative is through it.
func _off_the_glass(faces: PackedVector3Array, panes: Dictionary[String, float]) -> float:
	var least: float = 9.0
	for i: int in range(0, faces.size(), 3):
		var part: PackedVector3Array = Geometry3D.clip_polygon(faces.slice(i, i + 3), Plane(Vector3.UP, panes["high"]))
		part = Geometry3D.clip_polygon(part, Plane(Vector3.DOWN, -panes["low"]))
		for point: Vector3 in part:
			least = minf(least, minf(minf(panes["x+"] - point.x, panes["x-"] + point.x), minf(panes["z+"] - point.z, panes["z-"] + point.z)))
	return least


func test_nothing_in_a_bed_goes_through_its_glass() -> String:
	return await _in_the_beds(func(_world: RefCounted, room: Node3D) -> String:
		for i: int in 6:
			var bay: Node3D = room.get_node("Bay%d" % (i + 1))
			var panes: Dictionary[String, float] = _panes(bay)
			if not panes.has_all(["x+", "x-", "z+", "z-"]) or panes["high"] - panes["low"] < 0.2:
				return "Setup: Bay%d has no four panes: %s." % [i + 1, panes]
			for title: String in ["Mound", "Dug", "Tag/Post", "Tag/Board"]:
				var faces: PackedVector3Array = _faces(bay.get_node(title), bay)
				if faces.is_empty():
					return "Setup: Bay%d does not show its %s." % [i + 1, title]
				var off: float = _off_the_glass(faces, panes)
				if off > 8.0 or off < 0.01:
					return "Bay%d's %s is %.3f m off the glass." % [i + 1, title, off]
		return ""
	)


func _vertex_near(arrays: Array, at: Vector2) -> int:
	var best: int = 0
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i: int in (DeepFittings.BED_STEPS + 1) * (DeepFittings.BED_STEPS + 1):
		if Vector2(points[i].x, points[i].z).distance_squared_to(at) < Vector2(points[best].x, points[best].z).distance_squared_to(at):
			best = i
	return best


## The ground under the young, along their way and under each door, and then the real feet.
func test_the_young_and_the_doors_stand_on_the_soil() -> String:
	return await _in_the_beds(func(world: RefCounted, room: Node3D) -> String:
		var bay: Node3D = room.get_node("Bay1")
		var faces: PackedVector3Array = _faces(bay.get_node("Mound"), bay)
		var spots: Array[Vector2] = [BurrowHomes.START]
		for off: Vector2 in BurrowEndRoom.TOGETHER:
			for reach: Vector2 in [Vector2.ZERO, Vector2(0.2, 0), Vector2(-0.2, 0), Vector2(0, 0.2), Vector2(0, -0.2)]:
				spots.append(BurrowHomes.START + off + reach)
		var last: Vector2 = BurrowHomes.START
		for next: Vector2 in BurrowHomes.PATH:
			for step: int in 9:
				var on: Vector2 = last.lerp(next, step / 8.0)
				var aside: Vector2 = (next - last).normalized().orthogonal() * 0.2
				spots.append_array([on, on + aside, on - aside])
			last = next
		for mouth: Vector2 in BurrowHomes.MOUTHS:
			spots.append_array([mouth, mouth + Vector2(0.13, 0), mouth - Vector2(0.13, 0), mouth + Vector2(0, 0.13), mouth - Vector2(0, 0.13)])
		for spot: Vector2 in spots:
			var top: float = _top(faces, spot.x, spot.y)
			if absf(top - BurrowEndRoom.SOIL_TOP_M) > FLAT_M or top > BurrowEndRoom.SOIL_TOP_M + 0.004:
				return "The soil is at %.3f under %s, and feet at %.2f." % [top, spot, BurrowEndRoom.SOIL_TOP_M]
		# By night the young are out of their burrow.
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 22.0)
		for kind: String in BurrowSoil.KINDS:
			GameState.burrow_end_state["homes"][kind] = { "count": 6, "day": GameClock.get_day_index() - 1, "walk": -1.0 }
		GameState.burrow_end_changed.emit()
		await world._frames(3)
		for title: String in ["Door", "Young1", "Young2", "Young3", "Young4", "Young5", "Young6"]:
			var node: Node3D = bay.get_node_or_null("Home/" + title)
			if node == null:
				return "There is no %s." % title
			if _faces(node, bay).is_empty():
				return "%s is not shown." % title
			var feet: AABB = _bounds(_faces(node, bay))
			var ground: float = _top(faces, feet.get_center().x, feet.get_center().z)
			# The silk ring lies half in the soil, so the door is measured at its middle.
			var foot: float = node.position.y if title == "Door" else feet.position.y
			if absf(foot - ground) > FLAT_M:
				return "%s stands at %.3f and the soil under it is at %.3f." % [title, foot, ground]
		return ""
	)


func test_a_dug_bed_differs_by_its_shape() -> String:
	return await _in_the_beds(func(_world: RefCounted, room: Node3D) -> String:
		var bay: Node3D = room.get_node("Bay2")
		var soil: PackedVector3Array = _faces(bay.get_node("Mound"), bay)
		var dug: PackedVector3Array = _faces(bay.get_node("Dug"), bay)
		var at: Vector2 = BurrowHomes.START
		var ground: float = _top(soil, at.x, at.y)
		var hole: float = _top(dug, at.x, at.y) - ground
		var back: float = _top(dug, at.x - 0.24, at.y - 0.24) - ground
		var front: float = _top(dug, at.x + 0.24, at.y + 0.24) - ground
		if hole < 0.0 or hole > 0.03 or back < 0.12 or front > back - 0.06:
			return "The burrow has no mouth open to the camera: hole %.3f, back %.3f, front %.3f." % [hole, back, front]
		if _top(dug, at.x + 0.56, at.y + 0.52) - ground < 0.08:
			return "No earth is thrown out before the mouth."
		var kind: String = BurrowSoil.KINDS[1]
		var shown: Array[bool] = []
		for tried: bool in [false, true]:
			GameState.burrow_end_state["bays"].erase(kind)
			if tried:
				GameState.burrow_end_state["bays"][kind] = House.SoilTest.new()._bed(kind)
			GameState.burrow_end_changed.emit()
			shown.append((bay.get_node("Dug/Burrow") as Node3D).is_visible_in_tree())
		return "" if shown == [false, true] else "The burrow shows wrongly: %s." % [shown]
	)


## The words lie on the plate, and the frame has round corners.
func test_the_board_is_a_round_cornered_frame() -> String:
	return await _in_the_beds(func(_world: RefCounted, room: Node3D) -> String:
		var board: Node3D = room.get_node("Bay1/Tag/Board")
		var plate := board.get_node_or_null("Plate") as MeshInstance3D
		if plate == null or not board.get_child(-1) is Label3D:
			return "The board has no plate or no words."
		var faces: PackedVector3Array = plate.mesh.get_faces()
		var box: AABB = plate.mesh.get_aabb()
		if absf(box.size.x - 3.0) > 0.02 or absf(box.size.y - 1.06) > 0.02:
			return "The board is %s big." % box.size
		var front: float = -1.0
		var corner: float = 9.0
		for point: Vector3 in faces:
			if absf(point.x) < 1.4 and absf(point.y) < 0.44:
				front = maxf(front, point.z)
			corner = minf(corner, Vector2(point.x, point.y).distance_to(Vector2(1.5, 0.53)))
		if front >= (board.get_child(-1) as Label3D).position.z or corner < 0.04:
			return "The words sink into the plate or its corner is sharp: %.3f, %.3f." % [front, corner]
		return ""
	)


# --- The cost ------------------------------------------------------------------------

func test_the_pieces_keep_their_budget() -> String:
	var fault: String = await _on_deck(PhobosDeep, func(scene: PhobosDeep) -> String:
		var root: Node3D = scene._deck_root
		var pieces: Array[Node] = [root.get_node("LarderFrame")]
		for title: String in PHOBOS_CLICKS:
			for path: String in PHOBOS_CLICKS[title][3]:
				pieces.append(root.get_node(path))
		for instrument: String in GameState.LARDER_INSTRUMENTS:
			pieces.append(root.get_node("BedLight_" + instrument))
		return _over("Phobos' deck", _cost(pieces), PHOBOS_COST)
	)
	if fault != "":
		return fault
	fault = _over("A canister", Vector2i(DeepFittings.canister().get_faces().size() / 3, DeepFittings.canister().get_surface_count()), DEIMOS_COST)
	if fault != "":
		return fault
	return await _in_the_beds(func(_world: RefCounted, room: Node3D) -> String:
		if (room.get_node("Bay1/Mound") as MeshInstance3D).mesh != (room.get_node("Bay6/Mound") as MeshInstance3D).mesh:
			return "Each bed builds its own soil."
		return _over("A bed", _cost([room.get_node("Bay1/Mound"), room.get_node("Bay1/Dug"), room.get_node("Bay1/Tag")] as Array[Node]), BED_COST)
	)


func _over(title: String, cost: Vector2i, most: Vector2i) -> String:
	return "" if cost.x <= most.x and cost.y <= most.y else "%s costs %d triangles in %d surfaces, over %s." % [title, cost.x, cost.y, most]
