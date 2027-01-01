extends RefCounted

const D := preload("res://scripts/quest/dipstick_quest.gd")
const N := preload("res://scripts/world/number_nought.gd")
const Well := preload("res://tests/test_well_wandered.gd")
const ID: String = D.ID
const HOST: String = Well.Host

const Yard := preload("res://tests/test_maybe_yard.gd")
const Cup := preload("res://tests/test_airing_cupboard.gd")
var tray := preload("res://tests/test_tea_tray.gd").new()

static func offer(farm: Node) -> void:
	farm.quest_state.erase(ID)
	farm.side_state[ID] = SideCase.EMPTY.duplicate()
	Well.Offers._before_dipstick(farm)
	farm.side_quests()
	farm.side_changed.emit()

static func tank(farm: Node, who: String, cell: Vector2i = N.CELLS.tank) -> void:
	var at: Vector3 = WalkArea.get_area(N.ID).cell_to_world(cell)
	farm._walkers().enter_area(who, N.ID, [at.x, at.y, at.z, 0.0, 0.0])

# Sum horizontal strips of the actual circle, independently of the segment formula.
func _slices(cm: float) -> float:
	var total: float = 0.0
	for i: int in 10000:
		var y: float = (i + 0.5) * cm / 10000 - 60
		total += 2 * sqrt(3600 - y * y)
	return total * cm / 10000 * 2000 / (PI * 3600)

func test_round_tank_and_marks() -> String:
	for cm: int in [0, 30, 60, 90, 120]:
		if absf(D.litres(cm / 120.0) - _slices(cm)) > 0.002: return "Bad volume at %d cm" % cm
	if roundi(_slices(30)) != 391 or roundi(_slices(90)) != 1609 or D.litres(0.5) != 1000: return "Wrong quarters."
	var gap: float = INF
	for i: int in range(1, 6):
		var h: float = D.height(i)
		if absf(_slices(h) - i * 200) > 0.002 or h - D.height(i - 1) >= gap: return "Bad cut %d" % i
		gap = h - D.height(i - 1)
	var estimate: float = 200 + 200 * (30 - D.height(1)) / (D.height(2) - D.height(1))
	return "" if absf(estimate - 392) < 1 else "Can't read the answer off the marks."

func test_hint_edges() -> String:
	for center: float in [500.0, 109.0]:
		for offset: float in [-1.01, -1.0, 1.0, 1.01]:
			var exact: String = "even" if center == 500.0 else "gap"
			if D.hint(center + offset) != D.line(exact if absf(offset) <= 1 else "wide"):
				return "Wrong hint at %s L." % (center + offset)
	return ""

func test_limits_and_hints() -> String:
	return Well.First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		farm.side_quests()
		if farm.quest_state.has(ID): return "Early offer."
		offer(farm)
		tank(farm, HOST)
		for value: float in [380, 391, 391.5, 400, 379.9, 400.1, 500, 109]:
			farm.side_state[ID] = SideCase.EMPTY.merged({"stage": "marked", "found": 127, "by": HOST}, true)
			var start: float = GameClock.elapsed_days
			var result: Dictionary = farm.side_answer(ID, value)
			var right: bool = value in [380.0, 391.0, 391.5, 400.0]
			if result.ok != right or absf((GameClock.elapsed_days - start) * 1440 - (0 if right else 60)) > 1e-5: return "Cost at %s" % value
			var hint: String = D.line("even" if value == 500 else ("gap" if value == 109 else "wide"))
			if right:
				if not ("391 L" in result.line and "1609 L" in result.line): return result.line
			elif result.line != hint or not D.card(farm.side_state[ID]).lines.has(hint): return "Hint at %s" % value
		return "")

func test_only_one_edda_and_real_walk() -> String:
	return await tray.cloud._here(func(yard: Yard) -> String:
		offer(GameState)
		var patch := ClaimPatch.build()
		yard._tree().root.add_child(patch)
		var scene: WalkAreaScene = yard._scene(N.ID)
		scene.walker.set_physics_process(false)
		var issue: String = await _places(yard, scene, patch)
		patch.free()
		scene.free()
		return issue)

func _places(yard: Yard, scene: WalkAreaScene, patch: ClaimPatch) -> String:
	var room: Node3D = scene._root.get_node("NumberNought")
	for stage: String in [""] + D.STAGES:
		GameState.side_state[ID].stage = stage
		GameState.side_state[ID].found = 127 if stage in ["marked", "known", "given"] else 3 if stage in ["caught", "looked"] else 0
		GameState.side_changed.emit()
		for hour: float in [19.49, 19.51, 4.49, 4.51]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, hour)
			if hour > 6: GameClock.time_advanced.emit(0.0)
			else: GameClock.guest_time_shown.emit()
			var night: bool = hour > 19.5 or hour < 4.5
			var here: bool = stage in ["caught", "marked", "known"] or (stage == "looked" and night)
			var outside: Node = patch.find_child("Edda", true, false)
			if (outside != null) != (not night and not here) or room.has_node("Visitor/Edda") != here:
				return "Edda in the wrong place at %s, %s" % [stage, hour]
			if room.has_node("Visitor/Jar") != (stage == "looked" and night): return "Wrong jar."
			if stage == "given" and outside:
				var stick := outside.find_child("Dipstick", true, false) as MeshInstance3D
				var bounds: AABB = outside.global_transform.affine_inverse() * stick.global_transform * stick.get_aabb()
				if outside._poses.pose != "sit" or bounds.position.y < 0 or bounds.position.x < 0.28 or bounds.end.y < 2: return "Seated rule %s" % bounds
				if not _cuts(stick, 5): return "Missing marks on the new stick."
			if here and hour > 19.5 and stage in ["looked", "known"]:
				var cost: String = Cup.new()._cost(scene._root, 60000, 4)
				if cost != "": return cost
	await yard._physics()
	var flood: Dictionary = yard._flood(scene, yard._flat(scene.area.cell_to_world(N.LADDER)), Yard.WALKER_M)
	for spot: String in N.CELLS:
		var at: Vector3 = scene.area.cell_to_world(N.CELLS[spot])
		if not yard._gets_to(flood, at, 0.5): return "Can't reach " + spot
		scene.walker.position = at
		scene.camera._process(1.0)
		var click: Clickable = scene._interactions["nought:" + spot][1]
		var pixel: Vector2 = scene.camera.unproject_position(click.global_position)
		var ray := PhysicsRayQueryParameters3D.create(scene.camera.project_ray_origin(pixel), click.global_position, 8)
		ray.collide_with_areas = true
		if scene.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != click: return "Can't point at " + spot
	return ""

# Count the dark bands on the actual mesh, from the foot of the rule.
func _cuts(stick: MeshInstance3D, count: int) -> bool:
	var arrays: Array = stick.mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var seen: Dictionary = {}
	for i: int in points.size():
		if colors[i].to_html() != MaybeYardProps.INK.to_html(): continue
		for mark: int in range(1, 6):
			if absf(points[i].y * 100 - D.height(mark)) <= 1.71:
				seen[mark] = true
	return seen.keys() == range(1, count + 1)

func test_the_patch_stays_clear() -> String:
	if not ClaimCase.in_footprint(D.PATCH, -0.9): return "Seat off kept ground."
	for point: Vector2 in [ClaimCase.ROZ_AT, ClaimCase.ROVER_AT, ClaimCase.BOARD_AT, PatchQuests.HATCH_AT]:
		if point.distance_to(D.PATCH) < 3.5: return "Crowded spot at %s" % point
	return Well.First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		for seed_value: int in range(1, 51):
			farm.set_world_seed(seed_value)
			for seam: Array in ClaimCase.draw_secret(seed_value).seams:
				farm.claim_state.stake = {"good": true, "seam": seam}
				var site: Vector2 = WellRig.pad_for(farm).site
				farm.well_state = {"stage": "done", "site": [site.x, site.y]}
				if site.distance_to(D.PATCH) < 5 or PatchQuests.stake_at(farm).distance_to(D.PATCH) < D.REACH:
					return "Well or stake too near Edda at seed %d." % seed_value
		return "")

func test_keys_and_pad_at_large_text() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	tray.keys.root = root
	var held: Array = [root.size, root.content_scale_size, root.content_scale_aspect, root.content_scale_factor, Controls.last_device, Controls.pad_present_override]
	root.size = Vector2i(1280, 800)
	GameSettings.fill(root)
	root.content_scale_factor = 1.25
	var why: String = ""
	for pad: bool in [false, true]:
		why = await tray.cloud._here(_play.bind(pad))
		if why != "": break
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	root.content_scale_factor = held[3]
	Controls.last_device = held[4]
	Controls.pad_present_override = held[5]
	return why

func _play(yard: Yard, pad: bool) -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	offer(GameState)
	var farm: Node = await world._open_farm()
	await world._stand(PatchQuests.HATCH_AT + Vector2.LEFT)
	var why: String = "" if farm.verb_target().get("patch") == "enter" else "Lost hatch."
	await world._stand(ClaimCase.ROZ_AT + Vector2.RIGHT)
	if farm.verb_target().get("npc") != "roz": why += "Lost Roz."
	await world._stand(D.PATCH + Vector2(1.3, -0.4))
	if farm.verb_target().get("patch") != "edda": why += "Lost Edda."
	tray.keys._press(KEY_E, JOY_BUTTON_A if pad else -1)
	await world._frames()
	tray.keys._press(KEY_ESCAPE) # Put her speech card away.
	await world._frames()
	tray.keys._press(KEY_E, JOY_BUTTON_A if pad else -1)
	await world._frames()
	if PlayerText.glue(D.line("calm")) not in world._log(farm): why += " Lost Edda's reminder."
	world._end_farm(farm)
	if why != "" or GameState.side_state[ID].stage != "asked": return why + " Missed greeting."
	var scene: WalkAreaScene = yard._scene(N.ID, N.CELLS.tank)
	scene.walker.set_physics_process(false)
	why = await _use(scene, pad)
	scene.free()
	if why != "": return why
	GameClock.elapsed_days = GameClock.elapsed_at_hour(8, 8)
	farm = await world._open_farm()
	await world._stand(D.PATCH + Vector2(1.3, -0.4))
	tray.keys._press(KEY_E, JOY_BUTTON_A if pad else -1)
	await world._frames()
	if farm.verb_target().get("patch") != "edda" or PlayerText.glue(D.line("seat")) not in world._log(farm):
		why = "Edda at her seat lost her line."
	world._end_farm(farm)
	return why

func _press(page: SideCardUI, pad: bool, index: int = 2) -> void:
	page._hold_until = 0
	page._again.grab_focus()
	for i: int in range(1, index):
		if pad: tray.keys._push(JOY_AXIS_LEFT_Y, [0.9, 1.0, 0.0])
		else: tray.keys._press(KEY_DOWN)
	for i: int in 2: tray.keys._press(KEY_ENTER, JOY_BUTTON_A if pad else -1)

func _use(scene: WalkAreaScene, pad: bool) -> String:
	CoopWalkers.area_moved(N.ID, scene.walker.position, 0, 0)
	scene.use_nearest()
	var page: SideCardUI = tray.cloud._card_of(scene)
	if page == null or page._pictures == null: return "Missing tank card."
	var start: float = GameClock.elapsed_days
	await scene.get_tree().process_frame
	_press(page, pad, 3 if pad else 2)
	if GameState.side_state[ID].found != (2 if pad else 1): return "First reading."
	_press(page, pad)
	if GameState.side_state[ID].stage != "looked" or "109 L" not in " ".join(page._said): return "Book and dip."
	_press(page, pad)
	if GameClock.elapsed_days != start or page._shell.note.text != D.line("day"): return "Day visitor."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 20)
	GameClock.time_advanced.emit(0.0)
	_press(page, pad)
	if GameState.side_state[ID].stage != "caught" or not page._said.has(D.line("eyes")): return "No visitor."
	start = GameClock.elapsed_days
	for i: int in 5:
		_press(page, pad)
		if not _cuts(scene._root.get_node("NumberNought/Rule"), i + 1): return "Wrong cut."
		if D.marks(GameState.side_state[ID]) != i + 1 or not page._said.has(PlayerText.glue(D.line("pour", i + 1))): return "Pour %d" % i
	if GameClock.elapsed_days != start or page._number == null: return "No question or charged early."
	await scene.get_tree().process_frame
	var earlier: Dictionary = Well.Offers.new()._saved(GameState)
	page._number.text = "39"
	page._number.grab_focus()
	page._number.caret_column = 1
	GameState.side_state[ID].merge({"by": "player_2", "value": 109.0, "found": 127 | D.HINT}, true)
	GameState.side_changed.emit()
	if not page._number.has_focus() or page._number.text != "39" or page._number.caret_column != 1 \
			or PlayerText.glue(D.line("gap")) not in page._said:
		return "A friend's slip moved the caret, lost the number or hid the hint."
	page._number.clear()
	var xp: int = GameState.lab_xp
	page._hold_until = 0
	tray._type(page, "500", pad)
	if absf((GameClock.elapsed_days - start) * 1440 - 60) > 1e-5: return "Wrong cost."
	page.free()
	scene.use_nearest()
	page = tray.cloud._card_of(scene)
	await scene.get_tree().process_frame
	if not page._said.has(PlayerText.glue(D.line("even"))): return "Lost the paid hint."
	if not tray.keys.root.get_visible_rect().encloses(page._shell.panel.get_global_rect()): return "Clipped card."
	page._number.text = "5"
	if D._last_farm != GameState.get_instance_id(): return "Missing answer before reload."
	# Loading another instance must leave this race alone.
	var other: Node = Well.Offers.new()._farm()
	var load_problem: String = other.farm_from_dict(earlier)
	other.free()
	if load_problem != "" or D._last_farm != GameState.get_instance_id(): return "Another farm cleared our mark."
	var why: String = GameState.farm_from_dict(earlier)
	if D._last_farm != 0 or D._last_ms != 0: return "An answer before the load still blocks a friend."
	if why != "" or page._number.text != "" or page._shell.note.text != "" or page._said.has(PlayerText.glue(D.line("even"))): return "Stale draft or hint. " + why
	CoopWalkers.area_moved(N.ID, scene.walker.position, 0, 0)
	page._hold_until = 0
	tray._type(page, "392", pad)
	if GameState.side_state[ID].stage != "known" or page.get_viewport().gui_get_focus_owner() != page._again: return "Lost focus or answer."
	_press(page, pad)
	if not QuestEngine.is_done(GameState, ID) or GameState.lab_xp != xp + 80 or not page._said.has(D.line("roz")): return "No handover."
	return ""
