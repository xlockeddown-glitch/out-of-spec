extends RefCounted
## Slice 481: the eight stages of Pucker Lake in both looks: what each one shows, the change
## from one to the next, and that everything stands where it should with the shore left open.

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const FarmHelper: GDScript = preload("res://tests/test_npc_view.gd")
const SETTINGS_PATH: String = "user://test_pucker_stages.cfg"
const BOARD: Array[String] = ["SOUR", "SOUR", "LESS SOUR", "LESS SOUR", "LESS SOUR", "CLOUDY", "CLOUDY", "OPEN"]
## What is new at each stage; everything stays but the white fluff, which is gone at the last.
const NEW: Array[Array] = [
	[], ["float_line"], ["blue_fan", "settling_pan"], ["reeds", "drum"], ["raft", "buoys", "cattails"],
	["fluff", "refuge"], ["lilies"], ["flowers", "dock", "umbrellas"],
]
const AFLOAT: Array[String] = ["float_line", "raft", "buoy"]


func _expected(stage: int, mark: String = "") -> Array[String]:
	var out: Array[String] = []
	for i: int in stage + 1:
		out.append_array(NEW[i])
	if stage >= 6 or mark == "door":
		out.append("fan")
	if stage == 7:
		out.erase("fluff")
	out.sort()
	return out


## Runs `body` in each look with the settings of its own and an empty root in the tree.
func _in_both_looks(body: Callable) -> String:
	var held_path: String = GameSettings.path
	var held_state: Dictionary = GameState.pucker_state.duplicate()
	GameSettings.path = SETTINGS_PATH
	var problem: String = ""
	for cute: bool in [true, false]:
		GameSettings.set_reduced_effects(false)
		CuteLook._forced = 1 if cute else 0
		var root := Node3D.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(root)
		var got: Variant = body.call(root, cute)
		root.free()
		CoopWalkers.forget()
		GameState.pucker_state = held_state.duplicate()
		problem = got if got is String else "the test stopped early."
		if problem != "":
			problem = "%s look: %s" % ["cute" if cute else "plain", problem]
			break
	CuteLook._forced = -1
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = held_path
	return problem


func _view(root: Node3D, cute: bool) -> PuckerLook.View:
	PuckerLook.add_to(root, cute)
	return root.get_node("PuckerView") as PuckerLook.View


## Moves the change on without waiting for it.
func _run(view: PuckerLook.View, seconds: float) -> void:
	for i: int in roundi(seconds / 0.05):
		view._process(0.05)


## The water's mean color, and that of its deepest third.
func _water(view: PuckerLook.View) -> Array[Color]:
	var arrays: Array = view._water.mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var all := Color(0, 0, 0, 0)
	var deep := Color(0, 0, 0, 0)
	var many: int = 0
	for i: int in colors.size():
		all += colors[i]
		if ((Vector2(spots[i].x, spots[i].z) - PuckerLake.CENTER) / PuckerLake.RADII).length() < 0.35:
			deep += colors[i]
			many += 1
	return [all / float(colors.size()), deep / float(maxi(many, 1))]


func _features(view: PuckerLook.View) -> Array[String]:
	var out: Array[String] = []
	for child: Node in view._stage_root.get_children():
		if child.get_child_count() == 0:
			out.append("nothing under " + child.name)
		out.append(child.name.trim_prefix("Feature_"))
	out.sort()
	return out


## All that a finished stage shows, to hold one way of getting there against another.
func _shown(view: PuckerLook.View) -> Dictionary:
	var sizes: Array[Vector3] = []
	for node: Node in view._stage_root.find_children("*", "Node3D", true, false):
		sizes.append((node as Node3D).scale.snappedf(0.001))
	var sheet := view._water.mesh.surface_get_material(0) as StandardMaterial3D
	return {
		"stage": view.current_stage, "features": _features(view), "sizes": sizes,
		"water": _water(view)[0].to_html(), "sheet": snappedf(sheet.albedo_color.a, 0.01), "bed": view._bed_mat.albedo_color.to_html(),
		"lamp": snappedf(view._hut.lit, 0.01), "radio": view._radio_on.visible, "moss": view._headwall.mossy,
		"moss_size": view._headwall.parts["moss"].scale.snappedf(0.001) if view._headwall.mossy else Vector3.ONE,
		"board": view._board_label.text, "old": view._old_water.visible,
	}


func test_each_stage_shows_its_own_things() -> String:
	return _in_both_looks(func(root: Node3D, cute: bool) -> String:
		var view: PuckerLook.View = _view(root, cute)
		var waters: Array[Array] = []
		var beds: Array[Color] = []
		for stage: int in 8:
			view.set_stage(stage, false)
			if _features(view) != _expected(stage):
				return "stage %d shows %s, not %s." % [stage, _features(view), _expected(stage)]
			if view._board_label.text != BOARD[stage] or view._word.text != BOARD[stage]:
				return "stage %d has '%s' on the board." % [stage, view._board_label.text]
			if (view._hut.lit > 0.5) != (stage >= 1) or view._radio_on.visible != (stage >= 1):
				return "the hut's lantern and radio are wrong at stage %d." % stage
			if view._headwall.mossy != (stage >= 6):
				return "the headwall's moss is wrong at stage %d." % stage
			for prop: PuckerProps in _props(view._stage_root):
				if (prop.id == "drum" and not prop.running) or (prop.id == "fan" and prop.running):
					return "the %s %s at stage %d." % [prop.id, "turns" if prop.running else "stands still", stage]
			waters.append(_water(view))
			beds.append(view._bed_mat.albedo_color)
			if stage > 1 and (waters[stage][0] as Color).is_equal_approx(waters[stage - 1][0]):
				return "the water did not change at stage %d." % stage
		if waters[0][0] != waters[1][0]:
			return "the water is still red at stage 1."
		var red: Color = waters[0][0]
		var milky: Color = waters[5][0]
		var green: Color = waters[6][0]
		var blue: Color = waters[7][0]
		if red.r <= red.g or red.r <= red.b or milky.g <= milky.r or blue.b <= blue.g or blue.b <= blue.r:
			return "the water's colors are not red, then turquoise, then blue."
		if not (blue.a < green.a and green.a < milky.a):
			return "the bed should come into sight from stage 5 to 7: %.2f, %.2f, %.2f." % [milky.a, green.a, blue.a]
		if beds[7].get_luminance() <= beds[0].get_luminance():
			return "the bed is not sandy at stage 7."
		if (waters[4][1] as Color).get_luminance() >= (waters[4][0] as Color).get_luminance():
			return "stage 4 should be darker in the deep."
		return "")


func test_a_change_nearby_takes_its_time_and_ends_right() -> String:
	return _in_both_looks(func(root: Node3D, cute: bool) -> String:
		var other := Node3D.new()
		root.add_child(other)
		var plainly: PuckerLook.View = _view(other, cute)
		var view: PuckerLook.View = _view(root, cute)
		view.set_stage(3, false)
		var bed_before: Color = view._bed_mat.albedo_color
		view.set_stage(7, true)
		if not view._old_water.visible or not view._bed_mat.albedo_color.is_equal_approx(bed_before):
			return "the change jumped at its start."
		_run(view, PuckerLook.CHANGE_S * 0.5)
		var raft: PuckerProps = null
		for prop: PuckerProps in _props(view._stage_root):
			raft = prop if prop.id == "raft" else raft
		plainly.set_stage(7, false)
		var half: Color = view._bed_mat.albedo_color
		if half.is_equal_approx(bed_before) or half.is_equal_approx(plainly._bed_mat.albedo_color) or not view._old_water.visible:
			return "nothing is halfway in the middle of the change."
		if raft.scale.x < 0.1 or raft.scale.x > 0.9:
			return "the raft does not grow in: %.2f." % raft.scale.x
		_run(view, PuckerLook.CHANGE_S * 0.5 + 0.2)
		if _shown(view) != _shown(plainly):
			return "a change does not end as a load would: %s, %s" % [_shown(view), _shown(plainly)]
		view.set_stage(7, true)
		if view._old_water.visible or _shown(view) != _shown(plainly):
			return "the same stage again played the change again."
		# Two changes, the second in the middle of the first; then one cut short by a load.
		view.set_stage(0, false)
		view.set_stage(5, true)
		_run(view, 1.0)
		var on_the_way: Color = view._bed_mat.albedo_color
		view.set_stage(6, true)
		if not view._bed_mat.albedo_color.is_equal_approx(on_the_way):
			return "the second change did not start from where the first had come to."
		_run(view, 1.0)
		view.set_stage(7, true)
		_run(view, PuckerLook.CHANGE_S + 0.2)
		if _shown(view) != _shown(plainly):
			return "quick changes do not end on the last stage: %s, %s" % [_shown(view), _shown(plainly)]
		view.set_stage(2, true)
		view.set_stage(7, true)
		_run(view, 1.0)
		view.set_stage(7, false)
		if _shown(view) != _shown(plainly):
			return "a load does not finish a change that is playing."
		return "")


func test_reduced_effects_change_at_once() -> String:
	return _in_both_looks(func(root: Node3D, cute: bool) -> String:
		var view: PuckerLook.View = _view(root, cute)
		view.set_stage(4, true)
		_run(view, 1.0)
		GameSettings.set_reduced_effects(true)
		view._process(0.05)
		if view._old_water.visible:
			return "a change went on playing with reduced effects."
		view.set_stage(6, true)
		return "" if not view._old_water.visible and view._growing.is_empty() else "reduced effects still played the change.")


## The farm's own node: it plays the change only for a player near the lake, never for a load.
func test_only_a_player_nearby_sees_it_change() -> String:
	return _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		var me: String = GameState.local_player_id
		GameState.pucker_state = {"mark": "q2", "day": 1}
		var lake := PuckerLake.new()
		root.add_child(lake)
		var view := lake.view as PuckerLook.View
		if view.current_stage != 2 or view._old_water.visible:
			return "a farm at stage 2 came up at %d, or played a change." % view.current_stage
		CoopWalkers.stand(me, PuckerLook.on_ground(PuckerCase.ODILE_AT))
		GameState.pucker_state = {"mark": "q3", "day": 1}
		GameState.pucker_changed.emit()
		if view.current_stage != 3 or not view._old_water.visible:
			return "the change did not play for a player on the beach."
		GameState.pucker_state = {"mark": "q5", "day": 1}
		GameState.farm_loaded.emit()
		if view.current_stage != 5 or view._old_water.visible:
			return "a load played the change."
		CoopWalkers.stand(me, Vector3.ZERO)
		GameState.pucker_state = {"mark": "q6", "day": 1}
		GameState.pucker_changed.emit()
		if view.current_stage != 6 or view._old_water.visible:
			return "a change far away was played."
		return "")


func test_changes_do_not_pile_up() -> String:
	return _in_both_looks(func(root: Node3D, cute: bool) -> String:
		var view: PuckerLook.View = _view(root, cute)
		view.set_stage(7, false)
		var many: int = root.find_children("*", "", true, false).size()
		for i: int in 20:
			view.set_stage((i * 3) % 8, i % 2 == 0)
			view._process(0.1)
		view.set_stage(7, false)
		var now: int = root.find_children("*", "", true, false).size()
		return "" if now == many else "%d nodes became %d after 20 changes." % [many, now])


func _props(under: Node) -> Array[PuckerProps]:
	var out: Array[PuckerProps] = []
	for node: Node in under.find_children("*", "", true, false):
		if node is PuckerProps:
			out.append(node)
	return out


## A thing's ground as turned and placed, at full size.
func _footprint(prop: PuckerProps) -> PackedVector2Array:
	var half: Vector2 = PuckerProps.SIZES[prop.id] * 0.5
	var out := PackedVector2Array()
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	if prop.id == "umbrella":  # Its mat is round.
		corners.clear()
		for i: int in 16:
			corners.append(Vector2.from_angle(TAU * i / 16.0))
	for corner: Vector2 in corners:
		var at: Vector3 = prop.global_transform * Vector3(corner.x * half.x, 0.0, corner.y * half.y)
		out.append(Vector2(at.x, at.z))
	return out


func test_things_stand_where_they_should() -> String:
	return _in_both_looks(func(root: Node3D, cute: bool) -> String:
		var view: PuckerLook.View = _view(root, cute)
		for stage: int in 8:
			view.set_stage(stage, false)
			var props: Array[PuckerProps] = _props(root)
			for i: int in props.size():
				var id: String = props[i].id
				var at: Vector3 = props[i].global_position
				var ground: PackedVector2Array = _footprint(props[i])
				for j: int in i:
					if id == "float_line" and props[j].id == id:
						continue  # One string, joined end to end.
					if [id, props[j].id] in [["fan", "headwall"], ["headwall", "fan"]]:
						continue  # It hangs in the doorway, checked below.
					if not Geometry2D.intersect_polygons(ground, _footprint(props[j])).is_empty():
						return "stage %d: %s and %s stand in each other." % [stage, id, props[j].id]
				if id in AFLOAT:
					if absf(at.y - PuckerLake.WATER_LEVEL_M) > 0.3 or PuckerLake.depth_m(Vector2(at.x, at.z)) < 0.3:
						return "the %s does not float at stage %d." % [id, stage]
					continue
				if id == "dock":
					if PuckerLake.depth_m(Vector2(at.x, at.z)) < 0.3 or props[i].find_child("End", true, false).global_position.y < PuckerLake.WATER_LEVEL_M:
						return "the dock's deck is not over the water."
					continue
				if id == "fan":
					# Only in the doorway: 0.8 m wide, 0.6 m deep, under its 1.45 m top on the
					# headwall's model, all as much bigger as the headwall is drawn.
					var big: float = PuckerLook.HEADWALL_SCALE
					var room := Rect2(PuckerLook.doorway_at() - Vector2(0.4, 0.6) * big, Vector2(0.8, 0.6) * big)
					var up: float = at.y - PuckerLook.headwall_pose().origin.y
					var tall: float = 1.8 * props[i].global_basis.get_scale().y
					if up <= 0.01 * big or up + tall > 1.45 * big or not Array(ground).all(func(corner: Vector2) -> bool: return room.has_point(corner)):
						return "the fan is not inside the doorway at stage %d: %s, %.2f m up, %.2f m tall." % [stage, ground, up, tall]
					continue
				for corner: Vector2 in ground:
					if PuckerLake.depth_m(corner) > 0.1:
						return "the %s stands in the water at stage %d." % [id, stage]
					if absf(ClaimPatch.ground(corner).y - at.y) > 0.35:
						return "the %s is buried or hangs in the air by %.2f m." % [id, ClaimPatch.ground(corner).y - at.y]
		return "")


## What is drawn under `root` cut through at height `y`, as pairs of ends from above.
func _cut(root: Node3D, y: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var points: PackedVector3Array = mesh.global_transform * mesh.mesh.get_faces()
		for i: int in range(0, points.size(), 3):
			var ends: Array[Vector2] = []
			for j: int in 3:
				var a: Vector3 = points[i + j]
				var b: Vector3 = points[i + (j + 1) % 3]
				if (a.y < y) != (b.y < y):
					var at: Vector3 = a.lerp(b, (y - a.y) / (b.y - a.y))
					ends.append(Vector2(at.x, at.z))
			if ends.size() == 2:
				out.append_array(ends)
	return out


## Meters from `at` to the nearest box solid under `root`.
func _solid_gap_m(root: Node3D, at: Vector2, but: Node = null) -> float:
	var gap: float = INF
	for node: Node in root.find_children("*", "CollisionShape3D", true, false):
		if node == but or not (node as CollisionShape3D).shape is BoxShape3D:
			continue
		var shape := node as CollisionShape3D
		var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
		var here: Vector3 = shape.global_transform.affine_inverse() * Vector3(at.x, shape.global_position.y, at.y)
		gap = minf(gap, Vector2(maxf(absf(here.x) - half.x, 0.0), maxf(absf(here.z) - half.z, 0.0)).length())
	return gap


## Slice 550. The headwall stops a walker where it is drawn, within 5 cm, door shut and open.
func test_headwall_is_solid_where_it_is_drawn() -> String:
	return _in_both_looks(func(root: Node3D, cute: bool) -> String:
		var view: PuckerLook.View = _view(root, cute)
		var solids := root.find_child("NorthDrainSolids", true, false) as Node3D
		if solids == null:
			return "the headwall is not solid."
		for open: float in [0.0, 1.0]:
			view.set_stage(7 if open == 1.0 else 2, false)
			if not is_equal_approx(view._headwall.open, open):
				return "the door is %.2f open." % view._headwall.open
			var fan: Node3D = view._features.get("fan")
			var behind := PackedVector2Array()
			var drawn := PackedVector2Array()
			for up: float in [0.3, 0.6, 0.9, 1.0, 1.1, 1.2, 1.5]:
				drawn.append_array(_cut(view._headwall, PuckerLook.headwall_pose().origin.y + up))
				if fan != null:
					behind.append_array(_cut(fan, PuckerLook.headwall_pose().origin.y + up))
			for at: Vector2 in drawn:
				if _solid_gap_m(solids, at) > 0.05:
					return "door %d: drawn %.2f m outside its solids at %s." % [open, _solid_gap_m(solids, at), at]
				if PuckerLook.headwall_gap_m(at, open == 1.0) > 0.05:
					return "door %d: a save is not checked at %s." % [open, at]
			for shape: CollisionShape3D in solids.find_children("*", "CollisionShape3D", true, false):
				var size: Vector3 = (shape.shape as BoxShape3D).size
				for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
					var edge: Vector3 = shape.global_transform * (side * size * 0.5)
					var spot := Vector2(edge.x, edge.z)
					var outward: Vector3 = (shape.global_basis * side).normalized() * 0.31
					if _solid_gap_m(solids, spot + Vector2(outward.x, outward.z)) < 0.3:
						continue  # Nobody gets to this side.
					var gap: float = INF
					for ends: PackedVector2Array in [drawn, behind]:
						for i: int in range(0, ends.size(), 2):
							gap = minf(gap, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, ends[i], ends[i + 1])))
					if gap > 0.05:
						return "door %d: solid with nothing drawn within %.2f m at %s." % [open, gap, spot]
		return "")


## Slice 550. Whoever stands or is parked where the iron door swings can leave afterward, whether it
## swings or is open at once (reduced effects, or nobody near). Each is tried alone: none meets another.
func test_nobody_is_stuck_by_the_swinging_door() -> String:
	var problem: String = ""
	for at_once: bool in [false, true]:
		if problem == "":
			problem = await _swing_into_them(at_once)
	CuteLook._forced = -1
	return problem


func _swing_into_them(at_once: bool) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	tree.root.add_child(root)
	CuteLook._forced = 1
	var view: PuckerLook.View = _view(root, true)
	view.set_process(false)
	view.set_stage(2, false)
	var pad_m: float = PuckerLook.on_ground(PuckerLook.doorway_at()).y
	ClaimPatch.solid(root, Vector3(30.0, 1.0, 30.0), Vector3(PuckerLook.HEADWALL_AT.x, pad_m - 1.0, PuckerLook.HEADWALL_AT.y))
	var hinge: Vector3 = PuckerLook.headwall_pose() * (PuckerProps.PARTS["headwall"]["door"] as Vector3)
	var movers: Array[CharacterBody3D] = []
	for far: float in [0.4, 0.7, 1.0, 1.3, 1.8]:
		for turn: int in range(-10, 180, 10):
			var at: Vector2 = Vector2(hinge.x, hinge.z) + Vector2.from_angle(deg_to_rad(turn)) * far
			if PuckerLook.headwall_gap_m(at, false) >= Walker.RADIUS_M + 0.01:
				var walker := Walker.new()
				movers.append(walker)
				root.add_child(walker)
				walker.set_physics_process(false)
				walker.position = Vector3(at.x, pad_m + 0.02, at.y)
			for way: int in (4 if turn % 30 == 0 and far > 1.0 else 0):
				var pose := Transform3D(Basis(Vector3.UP, TAU * way / 4.0), Vector3(at.x, pad_m + 0.02, at.y))
				if PuckerLook.headwall_plan(false).any(func(plan: PackedVector2Array) -> bool: return RiverSave._touches(plan, at, 0.01, pose.basis)):
					continue
				var rover := CharacterBody3D.new()
				rover.collision_layer = 0
				var shape := CollisionShape3D.new()
				shape.shape = BoxShape3D.new()
				(shape.shape as BoxShape3D).size = Vector3(1.6, 1.0, 2.4)
				shape.position.y = 0.5
				rover.add_child(shape)
				movers.append(rover)
				root.add_child(rover)
				rover.transform = pose
	await _step(movers, Vector3.ZERO, 3)
	var began: Array = movers.map(func(body: CharacterBody3D) -> Vector3: return body.position)
	view.set_stage(7, false)
	view._swing(1.0 if at_once else 0.0)
	for i: int in 80:
		if not at_once:
			view._swing(minf(1.0, i / 72.0))
		await _step(movers, Vector3.ZERO, 1)
	var stood: Array = movers.map(func(body: CharacterBody3D) -> Vector3: return body.position)
	var went: Array[float] = []
	went.resize(movers.size())
	went.fill(0.0)
	for way: int in 8:
		for i: int in movers.size():
			movers[i].position = stood[i]
			movers[i].velocity = Vector3.ZERO
		await _step(movers, Vector3.FORWARD.rotated(Vector3.UP, TAU * way / 8.0), 20)
		for i: int in movers.size():
			went[i] = maxf(went[i], Vector2(movers[i].position.x, movers[i].position.z).distance_to(Vector2(stood[i].x, stood[i].z)))
	var problem: String = "" if movers.size() > 60 else "only %d were tried." % movers.size()
	for i: int in movers.size():
		if went[i] < 1.0:
			problem = "at once %s: %s from %s is stuck at %s, it goes %.2f m." % [at_once, "a walker" if movers[i] is Walker else "a rover", began[i], stood[i], went[i]]
	root.free()
	return problem


## On foot they go `way`; a rover goes ahead for half of the ways, else back.
func _step(movers: Array[CharacterBody3D], way: Vector3, ticks: int) -> void:
	for i: int in ticks:
		await (Engine.get_main_loop() as SceneTree).physics_frame
		for body: CharacterBody3D in movers:
			if body is Walker:
				(body as Walker).walk(way, 1.0 / 60.0)
				continue
			var along: float = 0.0 if way == Vector3.ZERO else (1.0 if way.x + way.z < 0.0 else -1.0)
			body.velocity = -body.global_basis.z * along * Walker.SPEED_MPS + Vector3.DOWN * 0.2
			body.move_and_slide()


## Slice 550. Somebody 0.3 m round walks up to each thing at the North Drain and the drum,
## stands clear of what is solid there, and is near enough to use it.
func test_north_drain_spots_can_be_reached() -> String:
	return _in_both_looks(func(root: Node3D, cute: bool) -> String:
		var view: PuckerLook.View = _view(root, cute)
		for stage: int in [2, 7]:
			view.set_stage(stage, false)
			var from := Vector2i(710, -890)
			var reached: Dictionary[Vector2i, bool] = {from: true}
			var next: Array[Vector2i] = [from]
			while not next.is_empty():
				var cell: Vector2i = next.pop_back()
				for step: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
					var to: Vector2i = cell + step
					var at: Vector2 = Vector2(to) * 0.1
					if reached.has(to) or not Rect2(65.0, -98.0, 14.0, 10.0).has_point(at) or not Walker._is_free(at) or _solid_gap_m(root, at) < 0.3:
						continue
					reached[to] = true
					next.append(to)
			var spots: Dictionary[String, Array] = {
				"door": [PuckerLook.doorway_at(), 1.4], "pan": [PuckerLook.PAN_AT, 1.6], "drum": [PuckerLook.DRUM_AT, 2.0],
			}
			for id: String in PuckerLook.PIPE_MARKERS:
				spots["pipe " + id] = [PuckerLook.pipe_at(id), 1.4]
			for title: String in spots:
				var least: float = INF
				for cell: Vector2i in reached:
					least = minf(least, (Vector2(cell) * 0.1).distance_to(spots[title][0]))
				if least > spots[title][1]:
					return "stage %d: nobody gets nearer than %.2f m to the %s." % [stage, least, title]
		return "")


## Slice 550. The space the blades sweep in a whole turn touches nothing of the cage.
func test_fan_blades_clear_the_cage() -> String:
	return _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		var fan: PuckerProps = PuckerProps.make("fan")
		root.add_child(fan)
		var hub: Vector3 = PuckerProps.PARTS["fan"]["blades"]
		var round_m: float = 0.0
		var deep_m: float = 0.0
		var cage := PackedVector3Array()
		for node: Node in fan.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			var points: PackedVector3Array = mesh.global_transform * mesh.mesh.get_faces()
			if mesh.name != "Blades" and mesh.get_parent().name != "Blades":
				cage.append_array(points)
				continue
			for point: Vector3 in points:
				var out: float = Vector2(point.x - hub.x, point.y - hub.y).length()
				round_m = maxf(round_m, out)
				if out > 0.15:  # Nearer is the axle, which sits in the frame.
					deep_m = maxf(deep_m, absf(point.z - hub.z))
		if round_m < 0.5 or cage.is_empty():
			return "the fan has no blades or no cage."
		for i: int in range(0, cage.size(), 3):
			for a: int in 7:
				for b: int in 7 - a:
					var point: Vector3 = cage[i] + (cage[i + 1] - cage[i]) * a / 6.0 + (cage[i + 2] - cage[i]) * b / 6.0
					var out: float = Vector2(point.x - hub.x, point.y - hub.y).length()
					if out > 0.15 and out < round_m and absf(point.z - hub.z) < deep_m:
						return "the blades (%.2f m, %.2f m) hit the cage at %s." % [round_m, deep_m, point]
		return "")


## All the way round at every stage, for somebody half a meter wide and more.
func test_shore_stays_open() -> String:
	return _in_both_looks(func(root: Node3D, cute: bool) -> String:
		var view: PuckerLook.View = _view(root, cute)
		for stage: int in 8:
			view.set_stage(stage, false)
			var why: String = _shore_blocked(root)
			if why != "":
				return "stage %d: %s" % [stage, why]
		return "")


## "" when somebody can walk all the way round what stands under `root`.
func _shore_blocked(root: Node3D) -> String:
	var solids: Array = root.find_children("*", "CollisionShape3D", true, false).filter(func(node: Node) -> bool:
		return node.get_parent() is StaticBody3D and (node as CollisionShape3D).shape is BoxShape3D)
	if solids.size() < 5:
		return "the beach is not solid."
	for turn: int in 180:
		var way: Vector2 = Vector2.from_angle(TAU * turn / 180.0)
		var at: Vector2 = PuckerLake.CENTER + PuckerLake.RADII * way + (way / PuckerLake.RADII).normalized() * 0.6
		if Terrain.is_deep(at):
			return "the shore is under water at %s." % at
		for node: CollisionShape3D in solids:
			var here: Vector3 = node.global_transform.affine_inverse() * Vector3(at.x, node.global_position.y, at.y)
			var half: Vector3 = (node.shape as BoxShape3D).size * 0.5
			if Vector2(maxf(absf(here.x) - half.x, 0.0), maxf(absf(here.z) - half.z, 0.0)).length() < 0.35:
				return "%s is in the way at %s." % [node.get_parent().get_parent().name, at]
	return ""


## The fish's home drawn on the lake: "cove", "drip", "both" or "".
func _home_drawn(view: PuckerLook.View) -> String:
	var cove: bool = view._features.has("refuge") and (view._features["refuge"] as Node).get_node_or_null("RefugeWall") != null
	var drip: bool = view._features.has("refuge_drip") and (view._features["refuge_drip"] as Node).get_node_or_null("DripRoof") != null
	if cove and drip:
		return "both"
	return "cove" if cove else ("drip" if drip else "")


## Check the actual meshes, including the part of the pool over deep water. The strip of
## pipe extends back to the mouth. Only the masonry needs the deep-water barrier.
func _check_home(view: PuckerLook.View, home: String) -> String:
	var drip: bool = home == "drip"
	var holder: Node3D = view._features["refuge_drip" if drip else "refuge"]
	var pool := holder.get_node("RefugePool") as MeshInstance3D
	var top: float = pool.position.y + pool.mesh.get_aabb().end.y - PuckerLake.WATER_LEVEL_M
	if top < 0.04 - 0.00001 or top - PuckerLook.SHINE_UP_M <= 0.01:
		return "%s is too low over the water at %.3f m." % [home, top]
	var stone := holder.get_node("DripRoof" if drip else "RefugeWall") as MeshInstance3D
	var surface: Array = stone.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = surface[Mesh.ARRAY_COLOR]
	var piped: bool = false
	for i: int in points.size():
		var point: Vector3 = points[i] + stone.position
		var at := Vector2(point.x, point.z)
		var tint: Color = colors[i] - PuckerLook.REFUGE_PIPE
		if Vector3(tint.r, tint.g, tint.b).length() < 0.01:
			piped = piped or at.distance_to(PuckerLake.GROOVES[0][0]) < 0.25
			continue
		if PuckerLake.gap_m(at) > 0.001:
			return "A stone of %s is in the shallows at %s." % [home, at]
	if not piped:
		return "The pipe to %s doesn't reach the Rust Trickle." % home
	# Each swimmer goes all the way around its own circuit in at most 45 seconds.
	for tick: int in 450:
		view._swim(0.1)
		for fish: Node3D in [view.commodore, view.dace[0], view.dace[1]]:
			var at := Vector2(fish.position.x, fish.position.z)
			if at.distance_to(PuckerLook.REFUGE_AT) < PuckerLook.REFUGE_WALL_M + 0.5 or at.distance_to(PuckerLook.DRIP_AT) < 1.7:
				return "%s swims through a refuge at %s." % [fish.name, at]
	return ""


## At the pour the raft goes to the middle, the water through white, then both settle.
func _check_pour(view: PuckerLook.View) -> String:
	var raft: Node3D = view._features["raft"].get_node("RaftSpot")
	var home: Vector3 = raft.position
	_run(view, PuckerLook.RAFT_DROP_S * 0.5)
	if Vector2(raft.position.x, raft.position.z).distance_to(PuckerLake.CENTER) > 0.05:
		return "The pour didn't send the raft to the middle."
	_run(view, (PuckerLook.CHANGE_S - PuckerLook.RAFT_DROP_S) * 0.5)
	var white: Color = view._colors_now()[0]
	if minf(white.r, minf(white.g, white.b)) < 0.85 or not view._old_water.visible:
		return "The water missed white at the pour: %s." % white
	_run(view, PuckerLook.CHANGE_S * 0.5 + 0.2)
	if not raft.position.is_equal_approx(home) or view._raft_s >= 0.0:
		return "The raft didn't come home after the pour."
	if view._old_water.visible or not view._colors_now()[0].is_equal_approx(PuckerLook.colors_of(5)[0]):
		return "The water didn't settle to turquoise."
	return ""


## The live lake driven by pucker_do alone: the fish's home appears, moves and is kept at the pour.
func test_do_job_draws_the_refuge_and_pours() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var problem: String = _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		var me: String = GameState.local_player_id
		for first: String in ["cove", "drip"]:
			var other: String = "drip" if first == "cove" else "cove"
			GameState.pucker_state = {"mark": "dosed", "day": GameClock.get_day_index()}
			GameState.quest_state["one_drop_at_a_time"] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
			var lake := PuckerLake.new()
			root.add_child(lake)
			var view := lake.view as PuckerLook.View
			if _home_drawn(view) != "":
				return "a home is drawn before one was chosen."
			CoopWalkers.stand(me, PuckerLook.on_ground(PuckerCase.ODILE_AT))
			if GameState.pucker_do("refuge", first, me) != "" or _home_drawn(view) != first or view.current_stage != 4:
				return "choosing '%s' drew '%s' at stage %d." % [first, _home_drawn(view), view.current_stage]
			var home_problem: String = _check_home(view, first)
			if home_problem != "":
				return home_problem
			if GameState.pucker_do("refuge", other, me) != "" or _home_drawn(view) != other:
				return "moving to '%s' drew '%s'." % [other, _home_drawn(view)]
			if GameState.pucker_do("guess", "half", me) != "":
				return "the guess was refused."
			CoopWalkers.stand(me, PuckerLook.on_ground(PuckerCase.sound_at()))
			if GameState.pucker_do("pour", "", me) != "":
				return "the pour was refused."
			var pour_problem: String = _check_pour(view)
			if pour_problem != "":
				return pour_problem
			if view.current_stage != 5 or _home_drawn(view) != other:
				return "the pour left stage %d with '%s', not 5 with '%s'." % [view.current_stage, _home_drawn(view), other]
			var why: String = _shore_blocked(root)
			lake.free()
			if why != "":
				return "with the home at '%s': %s" % [other, why]
		return "")
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


## A guest's lake is drawn from the farm's updates alone.
func test_a_farm_update_draws_the_refuge() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var held_guest: bool = FarmCommands.guest
	var host: Farm = Farm.new()
	host._set_up_farm(485)
	var problem: String = _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		CoopWalkers.stand(GameState.local_player_id, PuckerLook.on_ground(PuckerCase.ODILE_AT))
		for first: String in ["cove", "drip"]:
			var other: String = "drip" if first == "cove" else "cove"
			var day: int = GameClock.get_day_index()
			GameState.pucker_state = {"mark": "dosed", "day": day}
			var refused: String = host.farm_from_dict(GameState.farm_to_dict())
			if refused != "":
				return "the host's farm was not made: %s" % refused
			var lake := PuckerLake.new()
			root.add_child(lake)
			var view := lake.view as PuckerLook.View
			for row: Array in [["refuge", first, 4], ["refuge", other, 4], ["q5", other, 5]]:
				host.pucker_state = {"mark": row[0], "day": day, "refuge": row[1]}
				var bytes: PackedByteArray = FarmSync.capture(host)
				FarmCommands.guest = true
				var why: String = FarmSync.update(bytes, GameState)
				FarmCommands.guest = held_guest
				if why != "":
					return "the update was refused: %s" % why
				if row[0] == "q5":
					why = _check_pour(view)
					if why != "":
						return "Guest: " + why
				if _home_drawn(view) != row[1] or view.current_stage != row[2]:
					return "after %s the guest sees '%s' at stage %d." % [row, _home_drawn(view), view.current_stage]
			var blocked: String = _shore_blocked(root)
			lake.free()
			if blocked != "":
				return "with the home at '%s': %s" % [other, blocked]
		return "")
	FarmCommands.guest = held_guest
	host.free()
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


## "" when the headwall's door and Fan 9 are drawn as `mark` says.
func _fan_drawn(view: PuckerLook.View, mark: String, off: bool, loaded: bool = false) -> String:
	if not loaded:
		_run(view, PuckerLook.CHANGE_S + 0.2)
	if _features(view) != _expected(view.current_stage, mark):
		return "at %s the lake shows %s." % [mark, _features(view)]
	var door: int = PuckerCase.ORDER.find("door")
	var at: int = PuckerCase.ORDER.find(mark)
	var open: bool = at >= door
	var fan: PuckerProps = null
	for prop: PuckerProps in _props(view._stage_root):
		if prop.id == "fan":
			fan = prop
	if not is_equal_approx(view._headwall.open, 1.0 if open else 0.0) or (fan != null) != open:
		return "at %s the door is %.2f open and the fan there: %s." % [mark, view._headwall.open, fan != null]
	if fan != null and fan.running != (at == door and not off):
		return "at %s, switched off %s, the blades turn: %s." % [mark, off, fan.running]
	if fan != null:
		var shut: bool = at >= PuckerCase.ORDER.find("q6")
		var alcove: Node = view._features["fan"].get_node("DrainAlcove")
		var gate: Node3D = alcove.get_node("DrainGate")
		if (gate.position.y < 0.3) != shut or alcove.get_node("DrainWater").visible != shut or fan.get_node("Tag/TagStrike").visible != shut:
			return "the water gate, still water or struck tag is wrong at %s." % mark
		if loaded and not fan.running and fan.is_processing():
			return "the fan ran down on load at %s." % mark
		var blades: MeshInstance3D = fan.parts["blades"]
		if off and not loaded and not GameSettings.reduced_effects():
			# The switch cuts power while the rotor still has momentum.
			if fan._pace <= 0.0:
				return "the blades stopped abruptly at the switch."
			for tick: int in 40:
				fan.advance(0.05)
		var before: Basis = blades.basis
		fan.advance(0.1)
		var spinning: bool = fan.running and not GameSettings.reduced_effects()
		if spinning == before.is_equal_approx(blades.basis):
			return "the blades should %s at %s." % ["turn" if spinning else "stand still", mark]
		if spinning:
			fan.advance(PuckerProps.START_S)
	return ""


func test_do_job_opens_the_door_and_stops_the_fan() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var clock: Array = [GameClock.elapsed_days, GameClock.morning_waits]
	var problem: String = _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		var me: String = GameState.local_player_id
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 10.0)
		GameClock.morning_waits = false
		GameState.pucker_state = {"mark": "q5", "day": GameClock.get_day_index()}
		GameState.quest_state["fan_nine"] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		var lake := PuckerLake.new()
		root.add_child(lake)
		var view := lake.view as PuckerLook.View
		var why: String = _fan_drawn(view, "q5", false)
		var chair: Vector2 = PuckerCase.ODILE_AT
		var door: Vector2 = PuckerLook.doorway_at() + Vector2(0.0, 1.1)
		# The left side of the pad is clear of the settling pan. E skips each measured drain.
		var pad := Vector2(69.45, -93.25)
		for row: Array in [
			["log", "9", chair, "log", false], ["probe", "4", pad, "log", false],
			["probe", "7", pad, "log", false], ["probe", "9", pad, "drains", false],
			["door", "9", chair, "door", false], ["fan", "", door, "door", true], ["gate", "", door, "q6", false],
		]:
			if why != "":
				return why
			CoopWalkers.stand(me, PuckerLook.on_ground(row[2]))
			if row[0] in ["probe", "fan", "gate"]:
				var use: Dictionary = PuckerCase.use_at(GameState, row[2])
				if use.get("job") != row[0] or use.get("value") != row[1]:
					return "E at %s offered %s instead of %s." % [row[2], use, row]
			var refused: String = GameState.pucker_do(row[0], row[1], me)
			if refused != "":
				return "%s was refused: %s" % [row[0], refused]
			why = _fan_drawn(view, row[3], row[4])
			if why == "" and row[0] == "fan" and view.current_stage != 5:
				why = "the fan moved the lake to stage %d." % view.current_stage
		lake.free()
		return why)
	GameClock.elapsed_days = clock[0]
	GameClock.morning_waits = clock[1]
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_load_sets_the_door_and_blades_immediately() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var problem: String = _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		GameState.pucker_state = {"mark": "drains", "day": 1}
		var lake := PuckerLake.new()
		root.add_child(lake)
		var view := lake.view as PuckerLook.View
		for row: Array in [["door", false], ["door", true], ["drains", false], ["door", false], ["q6", false], ["q7", false]]:
			var saved: Dictionary = GameState.farm_to_dict()
			saved["pucker_state"] = {"mark": row[0], "day": 1}
			if row[1]:
				saved["pucker_state"]["fan_off"] = true
			var why: String = GameState.farm_from_dict(saved)
			if why == "":
				why = _fan_drawn(view, row[0], row[1], true)
			if why != "":
				return "Load: " + why
		return "")
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_a_farm_update_opens_the_door_and_stops_the_fan() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var held_guest: bool = FarmCommands.guest
	var host: Farm = Farm.new()
	host._set_up_farm(486)
	var problem: String = _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		var day: int = GameClock.get_day_index()
		CoopWalkers.stand(GameState.local_player_id, PuckerLook.on_ground(PuckerCase.ODILE_AT))
		GameState.pucker_state = {"mark": "q4", "day": day}
		var refused: String = host.farm_from_dict(GameState.farm_to_dict())
		if refused != "":
			return "the host's farm was not made: %s" % refused
		var lake := PuckerLake.new()
		root.add_child(lake)
		var view := lake.view as PuckerLook.View
		for row: Array in [["q5", false], ["log", false], ["drains", false], ["door", false], ["door", true], ["q6", false], ["q7", false]]:
			host.pucker_state = {"mark": row[0], "day": day}
			if row[1]:
				host.pucker_state["fan_off"] = true
			var bytes: PackedByteArray = FarmSync.capture(host)
			FarmCommands.guest = true
			var why: String = FarmSync.update(bytes, GameState)
			FarmCommands.guest = held_guest
			if why != "":
				return "the update was refused: %s" % why
			why = _fan_drawn(view, row[0], row[1])
			if why != "":
				return "Guest: " + why
		lake.free()
		return "")
	FarmCommands.guest = held_guest
	host.free()
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


## In her chair, within reach of its foot, and the mouse meets her before the chair.
func test_odile_sits_in_her_chair() -> String:
	return _in_both_looks(func(root: Node3D, cute: bool) -> String:
		var view: PuckerLook.View = _view(root, cute)
		var beach: Node = root.get_node("PuckerBeach")
		var chair := beach.get_node("LifeguardChair") as Node3D
		if view.odile.global_position.distance_to((chair.get_node("Seat") as Node3D).global_position) > 0.05:
			return "Odile is not on the seat."
		if not view.odile.get_children().any(func(node: Node) -> bool: return node is NameTag):
			return "Odile has no name tag."
		if (view.odile.global_basis * Vector3.FORWARD).z < 0.8 or (chair.global_basis * Vector3.FORWARD).z < 0.8:
			return "Odile or her chair faces away from her visitors."
		var foot: Vector3 = (chair.get_node("Foot") as Node3D).global_position
		if Vector2(foot.x, foot.z).distance_to(PuckerCase.ODILE_AT) > 0.5:
			return "the talking spot is not at the foot of the chair."
		var click: Vector3 = ((view.odile_click.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
		var hull: Vector3 = PuckerLook.CHAIR_SOLID
		if click.x <= hull.x or click.y <= hull.y or click.z <= hull.z or view.odile_click.collision_layer != PuckerLook.CLICK_LAYER:
			return "the chair is in the way of a click on Odile."
		return "")


func test_a_change_downward_and_a_view_freed() -> String:
	return _in_both_looks(func(root: Node3D, cute: bool) -> String:
		var other := Node3D.new()
		root.add_child(other)
		var plainly: PuckerLook.View = _view(other, cute)
		var here := Node3D.new()
		root.add_child(here)
		var view: PuckerLook.View = _view(here, cute)
		view.set_stage(6, false)
		view.set_stage(0, true)
		_run(view, 1.0)
		if not view._old_water.visible or _features(view) != _expected(0):
			return "the change from 6 to 0 does not play, or leaves things standing."
		var on_the_way: Color = view._bed_mat.albedo_color
		view.set_stage(3, true)
		if not view._bed_mat.albedo_color.is_equal_approx(on_the_way):
			return "the change jumped when another cut it short."
		_run(view, PuckerLook.CHANGE_S + 0.2)
		plainly.set_stage(3, false)
		if _shown(view) != _shown(plainly):
			return "6 to 0 to 3 does not end as a load would: %s, %s" % [_shown(view), _shown(plainly)]
		view.set_stage(6, true)
		_run(view, PuckerLook.CHANGE_S + 0.2)
		plainly.set_stage(6, false)
		var many: int = here.find_children("*", "", true, false).size()
		var want: int = other.find_children("*", "", true, false).size()
		if many != want or not view._growing.is_empty() or view._old_water.mesh != null:
			return "a change that ran to its end left something: %d nodes, not %d." % [many, want]
		# The lake goes in the middle of a change: nothing of it still listens.
		var listening: int = GameState.pucker_changed.get_connections().size()
		CoopWalkers.stand(GameState.local_player_id, PuckerLook.on_ground(PuckerCase.ODILE_AT))
		GameState.pucker_state = {"mark": "q2", "day": 1}
		var lake := PuckerLake.new()
		root.add_child(lake)
		GameState.pucker_state = {"mark": "q5", "day": 1}
		GameState.pucker_changed.emit()
		var its_view := lake.view as PuckerLook.View
		_run(its_view, 1.0)
		if not its_view._old_water.visible or its_view._growing.is_empty():
			return "the lake was not in the middle of a change."
		lake.free()
		GameState.pucker_changed.emit()
		if is_instance_valid(its_view) or GameState.pucker_changed.get_connections().size() != listening:
			return "a freed lake still listens."
		return "")


## Live PuckerLake driven by pucker_do alone: never calls emit or set_stage.
func test_do_job_drives_live_lake_stages_and_drum() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var problem: String = _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		var me: String = GameState.local_player_id
		GameState.pucker_state = {"mark": "why", "day": 1}
		GameState.quest_state["the_stone_that_quit"] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		GameState.quest_state["how_much_lake"] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		var lake := PuckerLake.new()
		root.add_child(lake)
		var view := lake.view as PuckerLook.View
		CoopWalkers.stand(me, PuckerLook.on_ground(PuckerLook.DRUM_AT + Vector2(0.0, PuckerCase.PAN_CLEAR_M + 0.5)))
		if GameState.pucker_do("drum", "", me) != "":
			return "drum job was refused."
		var drum: PuckerProps = null
		for prop: PuckerProps in _props(view._stage_root):
			if prop.id == "drum":
				drum = prop
		if drum == null or not drum.running:
			return "the drum should stand and turn at mark drum."
		GameClock.elapsed_days += 1.0
		if GameState.pucker_do("weigh", "", me) != "":
			return "weigh at drum was refused."
		if view.current_stage != 3:
			return "last weigh left stage at %d, not 3." % view.current_stage
		GameState.pucker_state = {"mark": "drops", "day": GameClock.get_day_index()}
		CoopWalkers.stand(me, PuckerLook.on_ground(PuckerCase.ODILE_AT))
		if GameState.pucker_do("volume", "339", me) != "":
			return "volume 339 was refused."
		if view.current_stage != 4 or view._volume_label.text != PuckerCase.volume_label():
			return "volume 339 left stage %d, label '%s'." % [view.current_stage, view._volume_label.text]
		return "")
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


## The room a painted line takes up on its board.
func _painted_on(label: Label3D) -> Rect2:
	var size: Vector2 = ThemeDB.fallback_font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size) * label.pixel_size
	return Rect2(Vector2(label.position.x, label.position.y) - size * 0.5, size)


## What comes between two stages: the basket until the drum takes its place, the drum before stage 3
## and the raft before stage 4, each standing at full size on a load.
func test_things_between_the_stages() -> String:
	return _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		for mark: String in PuckerCase.ORDER:
			var idx: int = PuckerCase.ORDER.find(mark)
			var has: Array = PuckerCase.features({"mark": mark, "day": 1})
			var want: Dictionary = {
				"basket": mark in ["q2", "basket", "why"], "drum": idx >= PuckerCase.ORDER.find("drum"), "raft": idx >= PuckerCase.ORDER.find("line"),
			}
			for id: String in want:
				if has.count(id) != int(want[id]):
					return "%s at '%s': %s." % [id, mark, has]
		for row: Array in [["why", "basket"], ["drum", "drum"], ["line", "raft"], ["q4", "raft"]]:
			GameState.pucker_state = {"mark": row[0], "day": 1}
			var lake := PuckerLake.new()
			root.add_child(lake)
			var view := lake.view as PuckerLook.View
			var why: String = ""
			var holder: Node3D = view._features.get(row[1])
			if holder == null or not view._growing.is_empty():
				why = "%s should stand at '%s' after a load, with nothing growing." % [row[1], row[0]]
			else:
				for node: Node in holder.find_children("*", "Node3D", true, false):
					if (node as Node3D).scale.x < 0.99 and node is PuckerProps:
						why = "%s is half grown at '%s'." % [row[1], row[0]]
				if row[1] == "basket" and not holder.find_children("*", "CollisionObject3D", true, false).is_empty():
					why = "The basket should not be solid: the drum is set down over it."
				if row[1] == "drum" and view._features.has("basket"):
					why = "The basket is still there under the drum."
			if why == "" and view._volume_label.text != (PuckerCase.volume_label() if row[0] == "q4" else ""):
				why = "At '%s' the hut says '%s'." % [row[0], view._volume_label.text]
			if why == "" and row[0] == "q4":
				# Both lines on the board, one under the other.
				var word: Rect2 = _painted_on(view._board_label)
				var volume: Rect2 = _painted_on(view._volume_label)
				var board := Rect2(PuckerProps.BOARDS["Board"] * -0.5, PuckerProps.BOARDS["Board"])
				if not board.encloses(word) or not board.encloses(volume) or volume.size.y < 0.08 or word.position.y < volume.end.y - 0.02:
					why = "The two lines don't fit the hut's board: %s, %s." % [word, volume]
			lake.free()
			if why != "":
				return why
		return "")


## A square is sounded: the raft goes out to it and is home again after three seconds.
func test_the_raft_goes_out_and_comes_home() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var problem: String = _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		var me: String = GameState.local_player_id
		GameState.quest_state["how_much_lake"] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		GameState.pucker_state = {"mark": "line", "day": 1}
		var lake := PuckerLake.new()
		root.add_child(lake)
		var view := lake.view as PuckerLook.View
		var raft: Node3D = view._features["raft"].get_node("RaftSpot")
		var home: Vector3 = raft.position
		CoopWalkers.stand(me, PuckerLook.on_ground(PuckerCase.sound_at()))
		if GameState.pucker_do("drop", "a", me) != "":
			return "the first drop was refused."
		_run(view, 1.5)
		var a: Vector2 = PuckerCase.square_at("a")
		if Vector2(raft.position.x, raft.position.z).distance_to(a) > 0.05:
			return "halfway the raft is at %s, not over square A %s." % [raft.position, a]
		# The next square before it is home.
		_run(view, 0.5)
		if GameState.pucker_do("drop", "b", me) != "":
			return "the second drop was refused."
		_run(view, 1.5)
		if Vector2(raft.position.x, raft.position.z).distance_to(PuckerCase.square_at("b")) > 0.05:
			return "the raft did not go on to square B."
		_run(view, 1.6)
		if not raft.position.is_equal_approx(home) or view._raft_s >= 0.0:
			return "the raft drifted off: %s, not %s." % [raft.position, home]
		# The last square, which also moves the mark on.
		for sq: String in ["c", "d", "e"]:
			if GameState.pucker_do("drop", sq, me) != "":
				return "%s was refused." % sq
		_run(view, 1.5)
		if GameState.pucker_stage != "drops" or Vector2(raft.position.x, raft.position.z).distance_to(PuckerCase.square_at("e")) > 0.05:
			return "the last drop did not send the raft out."
		_run(view, 1.6)
		if not raft.position.is_equal_approx(home):
			return "after the last drop the raft is not home."
		GameSettings.set_reduced_effects(true)
		view.sound_square(a)
		_run(view, 1.5)
		return "" if raft.position.is_equal_approx(home) else "the raft slides with reduced effects.")
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


## A guest is told of the drops by the farm's updates. One new square sends the raft there;
## several in one update send it nowhere.
func test_the_raft_stays_when_several_squares_come_at_once() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var problem: String = _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		CoopWalkers.stand(GameState.local_player_id, PuckerLook.on_ground(PuckerCase.sound_at()))
		for row: Array in [
			[["a"], "line", ["a", "b"], "b"], [["b"], "line", ["b", "c", "a"], ""], [[], "line", ["d", "a"], ""], [[], "line", ["c"], "c"],
			[["a", "b", "c", "e"], "drops", [], "d"], [["a", "b", "c"], "drops", [], ""], [["a", "b"], "line", ["a", "b"], ""],
		]:
			GameState.pucker_state = {"mark": "line", "day": 1}
			if not row[0].is_empty():
				GameState.pucker_state["drops"] = row[0]
			var lake := PuckerLake.new()
			root.add_child(lake)
			var view := lake.view as PuckerLook.View
			var raft: Node3D = view._features["raft"].get_node("RaftSpot")
			var want: Vector3 = raft.position
			GameState.pucker_state = {"mark": row[1], "day": 1}
			if not row[2].is_empty():
				GameState.pucker_state["drops"] = row[2]
			GameState.pucker_changed.emit()
			_run(view, 1.5)
			if row[3] != "":
				want = PuckerLook.on_water(PuckerCase.square_at(row[3]), 0.0)
			var off: float = Vector2(raft.position.x, raft.position.z).distance_to(Vector2(want.x, want.z))
			var at: Vector3 = raft.position
			lake.free()
			if off > 0.05:
				return "%s: the raft is at %s, not %s." % [row, at, want]
		return "")
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


## A real load, with somebody by the lake: farm_loaded, then pucker_changed, and nothing plays.
func test_a_real_load_does_not_play_the_change() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var problem: String = _in_both_looks(func(root: Node3D, _cute: bool) -> String:
		GameState.pucker_state = {"mark": "q5", "day": 1}
		var farm: Dictionary = GameState.farm_to_dict()
		GameState.pucker_state = {"mark": "q1", "day": 1}
		var lake := PuckerLake.new()
		root.add_child(lake)
		var view := lake.view as PuckerLook.View
		var order: Array[String] = []
		var loaded: Callable = func() -> void:
			order.append("loaded at %d" % view.current_stage)
			CoopWalkers.stand(GameState.local_player_id, PuckerLook.on_ground(PuckerCase.ODILE_AT))
		var changed: Callable = func() -> void: order.append("changed, near" if lake._local_player_near() else "changed, far")
		GameState.farm_loaded.connect(loaded)
		GameState.pucker_changed.connect(changed)
		var refused: String = GameState.farm_from_dict(farm)
		GameState.farm_loaded.disconnect(loaded)
		GameState.pucker_changed.disconnect(changed)
		if refused != "" or order != ["loaded at 5", "changed, near"]:
			return "the load went %s %s." % [order, refused]
		return "" if view.current_stage == 5 and not view._old_water.visible else "a real load played the change.")
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


## Counts how often the thing it hangs on is moved or turned.
class Moves extends Node3D:
	var many: int = 0

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED:
			many += 1


func test_odile_turns_to_visitors_and_then_rests() -> String:
	return _in_both_looks(func(root: Node3D, cute: bool) -> String:
		var view: PuckerLook.View = _view(root, cute)
		var me: String = GameState.local_player_id
		CoopWalkers.stand(me, Vector3.ZERO)
		var moves := Moves.new()
		view.odile.add_child(moves)
		moves.set_notify_transform(true)
		var turns: Callable = func(seconds: float) -> int:
			moves.force_update_transform()
			moves.many = 0
			for i: int in roundi(seconds / 0.05):
				view._process(0.05)
				moves.force_update_transform()
			return moves.many
		if turns.call(2.0) != 0:
			return "Odile is turned %d times with nobody near." % moves.many
		var ahead: float = view.odile.rotation.y
		var side: Vector3 = PuckerLook.on_ground(PuckerCase.ODILE_AT + Vector2(3.0, 0.0))
		CoopWalkers.stand(me, side)
		view._look_left_s = 0.0
		view._process(0.05)
		var first: float = absf(angle_difference(ahead, view.odile.rotation.y))
		if turns.call(6.0) == 0 or absf(angle_difference(ahead, view.odile.rotation.y)) < first * 1.5:
			return "Odile does not turn to a visitor little by little."
		var turned: float = view.odile.rotation.y
		if turns.call(2.0) != 0:
			return "Odile faces her visitor and is still turned each frame."
		GameSettings.set_reduced_effects(true)
		CoopWalkers.stand(me, Vector3.ZERO)
		view._look_left_s = 0.0
		view._process(0.05)
		if absf(angle_difference(ahead, view.odile.rotation.y)) > 0.001:
			return "with reduced effects she does not face ahead at once."
		CoopWalkers.stand(me, side)
		view._look_left_s = 0.0
		view._process(0.05)
		return "" if absf(angle_difference(turned, view.odile.rotation.y)) < 0.001 else "with reduced effects she does not turn at once.")


## On the whole farm: the rover by her chair, and E is for her.
func test_e_picks_odile_at_her_chair() -> String:
	var helper: RefCounted = FarmHelper.new()
	var saved: Dictionary = helper._saved()
	var made: Array = await helper._open_farm(7.0)
	var farm: Node = made[0]
	var rover: RoverController = farm.get(&"_rover")
	var problem: String = ""
	var spots: Dictionary[Vector2, bool] = {Vector2(0.0, 1.5): true, Vector2(1.8, 1.0): true, Vector2(0.0, 5.0): false}
	for off: Vector2 in spots:
		var at: Vector3 = PuckerLook.on_ground(PuckerCase.ODILE_AT + off)
		rover.global_position = at + Vector3.UP * 0.6
		await helper._frames()
		var target: Dictionary = farm.verb_target()
		if problem == "" and (str(target.get("npc", "")) == PuckerCase.NPC) != spots[off]:
			problem = "With the rover %s from her chair E is for %s." % [off, target]
	rover.global_position = PuckerLook.on_ground(PuckerCase.ODILE_AT + Vector2(0.0, 1.5)) + Vector3.UP * 0.6
	await helper._frames()
	(Engine.get_main_loop() as SceneTree).root.push_input(helper._press(KEY_E))
	await helper._frames(3)
	var talks: Array[String] = helper._shut_conversations()
	if problem == "" and (talks != [PuckerCase.NPC] or GameState.pucker_stage != "met"):
		problem = "E by her chair opened %s, and the lake is at '%s'." % [talks, GameState.pucker_stage]
	helper._end_farm(made)
	helper._put_back(saved)
	return problem
