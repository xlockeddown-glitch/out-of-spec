extends RefCounted

const Cloud := preload("res://tests/test_small_cloud.gd")
const Keys := preload("res://tests/test_side_card_ui.gd")
const Yard := Cloud.Yard
const ID: String = TrayQuest.ID
const RPM: float = 8.0 * 60.0
const TASKS: Array[Array] = [
	[&"side_step", "talk", "tibby", "asked"],
	[&"side_step", "open", "tea_tray", "thrown"],
	[&"side_read", 0, "yard_lamp", "still"],
	[&"side_read", 1, "yard_lamp", "doubled"],
	[&"side_answer", 8.0, "tea_tray", "named"],
	[&"side_answer", RPM, "tea_tray", "braked"],
]
var cloud := Cloud.new()
var keys := Keys.new()

static func offer(farm: Node) -> void:
	Cloud.Offers._before_tray(farm)
	farm.side_quests()

func test_both_photographs() -> String:
	var fits: Array[int] = []
	for rate: int in range(13):
		for lamp: int in [24, 16]:
			var steps: float = rate * 6.0 / lamp
			if TrayQuest.still(rate, lamp) != (steps == floorf(steps)) or not is_equal_approx(absf(TrayQuest.offset(rate, lamp)), absf(steps - roundf(steps)) / 6.0):
				return "%d turns at %d blinks should advance %s spokes." % [rate, lamp, steps]
		if TrayQuest.still(rate, 24) and TrayQuest.still(rate, 16):
			fits.append(rate)
	return "" if fits == [0, 8] else "Both still at %s." % [fits]

func test_each_hint_cost_and_saved_number() -> String:
	return Cloud.Duel.new()._with(func(farm: Node, who: String) -> String:
		Cloud.offer(farm)
		if farm.quest_state.has(ID):
			return "Offered before the cloud was settled."
		offer(farm)
		for task: Array in TASKS:
			Cloud.stand(farm, who, task[2])
			var misses: Array = []
			if task[3] == "named":
				misses = [[RPM, "minute"], [0.0, "zero"], [12.5, "limit"], [4.0, "jump"], [12.0, "jump"], [3.25, "creep"], [0.0001, "creep"], [8.0001, "creep"], [7.9999, "creep"]]
			elif task[3] == "braked":
				misses = [[8.0, "second"], [RPM - 0.5, "low"], [RPM + 0.5, "high"]]
			for miss: Array in misses:
				var free: bool = miss[1] in ["minute", "second"]
				var before: float = GameClock.elapsed_days
				var old: Dictionary = farm.side_state.duplicate(true)
				var reply: Dictionary = farm.side_answer(ID, miss[0], who)
				var expected: String = TrayQuest.line(miss[1]).format({"n": str(miss[0]).trim_suffix(".0")})
				if miss[1] in ["limit", "jump", "creep"]:
					expected = expected % {"limit": [12], "jump": [24, 16], "creep": [24]}[miss[1]]
				if reply.ok or reply.line != expected or absf((GameClock.elapsed_days - before) * 1440.0 - (0.0 if free else 60.0)) > 1e-6:
					return "Cost or hint for %s: %s." % [miss, reply]
				if free and farm.side_state != old:
					return "A unit slip changed the book."
				var saved: Dictionary = Cloud.Offers.new()._saved(farm)
				var copy: Node = Cloud.Offers.new()._farm()
				var why: String = copy.farm_from_dict(saved)
				var lines: Array = TrayQuest.card(copy.side_state[ID]).lines
				copy.free()
				if why != "" or lines.has(expected) == free:
					return "Reopened %s: %s %s." % [miss, why, lines]
			var start: float = GameClock.elapsed_days
			if not farm.call(task[0], ID, task[1], who).ok or farm.side_state[ID].stage != task[3] or start != GameClock.elapsed_days:
				return "Failed or charged for %s." % [task]
		return "" if QuestEngine.is_done(farm, ID) else "No payout.")

func test_keys_and_pad_at_large_text() -> String:
	keys.root = (Engine.get_main_loop() as SceneTree).root
	var root: Window = keys.root
	var held: Array = [root.size, root.content_scale_size, root.content_scale_aspect, root.content_scale_factor, Controls.last_device]
	root.size = Vector2i(1280, 800)
	GameSettings.fill(root)
	root.content_scale_factor = 1.25
	var issue: String = ""
	for pad: bool in [false, true]:
		issue = await cloud._here(_play.bind(pad))
		if issue != "":
			break
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	root.content_scale_factor = held[3]
	Controls.last_device = held[4]
	return issue

func _play(yard: Yard, pad: bool) -> String:
	offer(GameState)
	var shed: WalkAreaScene = yard._scene(MaybeShed.ID)
	cloud._go(shed, "tibby")
	shed.use_nearest()
	var told: String = shed._hint.text
	var early: bool = shed.find_child("SconeCard", true, false).visible
	shed.free()
	if early or told != TrayQuest.line("asked"):
		return "Tibby or the wall before the throw: " + told
	GameSettings.set_reduced_effects(pad)
	var scene: WalkAreaScene = yard._scene(MaybeYard.ID)
	var issue: String = await _yard(scene, pad)
	scene.free()
	if issue != "":
		return issue
	scene = yard._scene(MaybeYard.ID)
	var room := scene.find_child("MaybeYardRoom", true, false) as MaybeYardRoom
	var top := room._tray.get_node("Pedestal/Top") as Node3D
	var start: float = top.rotation.y
	room._process(1.0)
	if not is_equal_approx(top.rotation.y - start, TAU / 60.0) or top.get_node("Blur").visible or not top.get_node("Spokes").visible or room._tray.get_node("Crumbs").visible:
		issue = "Revisit lost the slow, sharp tray."
	scene.free()
	shed = yard._scene(MaybeShed.ID)
	var wall := shed.find_child("MaybeRoom", true, false) as MaybeRoom
	var card: Node3D = wall._scone_card
	if not card.visible:
		issue = "No apology."
	for other: Node3D in wall.sorry_cards.values() + [wall._frame, wall._weather_card]:
		if cloud._box_of(card).intersects(cloud._box_of(other)):
			issue = "Apology covers " + other.name
	shed.free()
	return issue

func _yard(scene: WalkAreaScene, pad: bool) -> String:
	var room := scene.find_child("MaybeYardRoom", true, false) as MaybeYardRoom
	var tray: Node3D = room._tray
	var dial := tray.get_node("Lamp/Face/Dial") as Label3D
	var crumbs := tray.get_node("Crumbs") as Node3D
	var top := tray.get_node("Pedestal/Top") as Node3D
	if crumbs.visible or not top.get_node("Blur").visible or top.get_node("Spokes").visible or top.get_node("Spokes").get_child_count() != 6:
		return "The tray before the throw."
	for task: Array in TASKS.slice(1, 4):
		cloud._go(scene, task[2])
		scene.use_nearest()
		if TrayQuest.stage_now() != task[3] or dial.text != ("16" if task[3] == "doubled" else "24"):
			return "Dial or stage at %s." % [task]
		if task[3] == "thrown":
			var start: Vector3 = crumbs.position
			room._process(0.4)
			if not crumbs.visible or (crumbs.position.y > start.y) == pad or (pad and start != MaybeYardRoom.LAND):
				return "Missing arc or motion with reduced effects."
			room._process(0.6)
			if not crumbs.position.is_equal_approx(MaybeYardRoom.LAND):
				return "The scone never landed."
	cloud._go(scene, "tea_tray")
	scene.use_nearest()
	var page: SideCardUI = cloud._card_of(scene)
	if page == null or page._pictures.views.size() != 2:
		return "Missing photographs."
	for i: int in 2:
		var view: Dictionary = page._pictures.views[i]
		if view.turn != 0.0 or view.caption != "%d blinks a second" % [24, 16][i]:
			return "Wrong observation at %s." % view
	var earlier: Dictionary = Cloud.Offers.new()._saved(GameState)
	var start_day: float = GameClock.elapsed_days
	var xp: int = GameState.lab_xp
	for value: int in [4, 8, int(RPM)]:
		await scene.get_tree().process_frame
		page._hold_until = 0
		_type(page, str(value), pad)
		if page.is_queued_for_deletion() or page.get_viewport().gui_get_focus_owner() != page._again:
			return "A quick second press at %d." % value
		if value == 4:
			if page._number.text != "4":
				return "The new picture rebuilt the entry."
			page.free()
			scene.use_nearest()
			page = cloud._card_of(scene)
			if page._pictures.views.size() != 3 or not page._said.has(PlayerText.glue(TrayQuest.hint("doubled", value))):
				return "Pad %s lost the guess: %s, %s." % [pad, GameState.side_state[ID], page._said]
			page._number.text = "17"
			var issue: String = await _sample(room, page, pad)
			if issue != "":
				return issue
			if not pad:
				var why: String = GameState.farm_from_dict(earlier)
				if why != "" or page._number.text != "" or page._shell.note.text != "" or page._pictures.views.size() != 2 or page._said.has(PlayerText.glue(TrayQuest.hint("doubled", value))):
					return "Earlier save left a draft or hint. " + why
				cloud._go(scene, "tea_tray")
			else:
				page._number.clear()
		elif value == 8 and (TrayQuest.stage_now() != "named" or not page._said.has(PlayerText.glue(TrayQuest.line("brake")))):
			return "Missing brake question."
	if not QuestEngine.is_done(GameState, ID) or GameState.lab_xp != xp + 80 or absf((GameClock.elapsed_days - start_day) * 1440.0 - 60.0) > 1e-6:
		return "Expected one miss, one reward. Got %s." % GameState.side_state[ID]
	return "" if not crumbs.visible and top.get_node("Spokes").visible else "Brake did not catch."

func _type(page: SideCardUI, digits: String, pad: bool) -> void:
	page._number.grab_focus()
	for digit: String in digits:
		if pad:
			var stop: int = page._stops.find(page._number) + 1 + "1234567890".find(digit)
			for push: int in posmod(stop - page._stops.find(keys.root.gui_get_focus_owner()), page._stops.size()):
				keys._push(JOY_AXIS_LEFT_Y, [0.9, 1.0, 0.0])
			keys._press(KEY_ENTER, JOY_BUTTON_A)
		else:
			keys._press(digit.unicode_at(0) as Key)
	if pad:
		for push: int in page._stops.size() - 1 - page._stops.find(keys.root.gui_get_focus_owner()):
			keys._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	for repeat: int in 2:
		keys._press(KEY_ENTER, JOY_BUTTON_A if pad else -1)

func _sample(room: MaybeYardRoom, page: SideCardUI, reduced: bool) -> String:
	var nodes: Array[Node] = room.find_children("*", "Node3D", true, false)
	nodes.append_array(page.find_children("*", "Control", true, false))
	var strip: SideCardUI.Pictures = page._pictures
	if not is_equal_approx(absf(strip.views.back().next), 0.5 / 6.0):
		return "The guess should move by half a spoke."
	var previous: Array = []
	var changes: Array[float] = []
	var elapsed: float = 0.0
	while elapsed < 3.0:
		await room.get_tree().process_frame
		elapsed += room.get_process_delta_time()
		var sample: Array = []
		for node: Node in nodes:
			sample.append(node.visible)
			if node is Light3D:
				sample.append([node.light_energy, node.light_color])
			if node is MeshInstance3D and node.material_override is StandardMaterial3D:
				var mat := node.material_override as StandardMaterial3D
				sample.append([mat.albedo_color, mat.emission_enabled, mat.emission, mat.emission_energy_multiplier])
			if node is Node3D and (reduced or room._tray.is_ancestor_of(node)):
				sample.append(node.transform)
		for view: Dictionary in strip.views:
			sample.append(strip.angles(view))
		if not previous.is_empty() and previous != sample:
			changes.append(elapsed)
			if reduced or (changes.size() >= 3 and elapsed - changes[-3] < 1.0):
				return "Unsafe changes at %s." % [changes]
		previous = sample
	if reduced and strip.angles(strip.views.back()).size() != 2 or not reduced and changes.size() < 3:
		return "Missing comparison photographs."
	if page._number.text != "17" or not keys.root.get_visible_rect().encloses(page._shell.panel.get_global_rect()):
		return "Draft lost or panel clipped at 1.25."
	return ""

func test_walk_and_point_at_every_spot() -> String:
	return await cloud._here(func(yard: Yard) -> String:
		var scene: WalkAreaScene = yard._scene(MaybeYard.ID)
		await yard._physics()
		var seen: Dictionary = yard._flood(scene, yard._flat(scene.area.cell_to_world(MaybeYard.DOOR_LAND)), Yard.WALKER_M)
		var why: String = ""
		for spot: String in MaybeYard.CELLS:
			var at: Vector3 = scene.area.cell_to_world(MaybeYard.CELLS[spot])
			if not yard._gets_to(seen, at, 0.5):
				why = "No walk to " + spot
			if spot in ["tea_tray", "yard_lamp"]:
				cloud._go(scene, spot)
				scene.camera._process(1.0)
				var click: Clickable = scene._interactions["maybe_yard:" + spot][1]
				var pixel: Vector2 = scene.camera.unproject_position(click.global_position)
				var ray := PhysicsRayQueryParameters3D.create(scene.camera.project_ray_origin(pixel), click.global_position, 8)
				ray.collide_with_areas = true
				if scene.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != click:
					why = "Cannot point at " + spot
		scene.free()
		return why)

func test_read_the_apology() -> String:
	var pages := Cloud.Pages.new()
	return await pages._run(func() -> void:
		for stage: String in ["named", "braked"]:
			GameState.side_state[ID].stage = stage
			pages._open("wall")
			if pages._shows("Sorry about the scones.") != (stage == "braked"):
				pages._problems.append("Wrong apology at " + stage))
