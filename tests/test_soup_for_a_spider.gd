extends RefCounted

const Tray := preload("res://tests/test_tea_tray.gd")
const Cloud := Tray.Cloud
const Yard := Cloud.Yard
const ID: String = SoupQuest.ID
const SPOT: String = "thimble_kitchen"
const TASKS: Array[Array] = [
	[&"side_step", "talk", "tibby", "asked"],
	[&"side_step", "serve", SPOT, "refused"],
	[&"side_read", 0, SPOT, "read"],
	[&"side_answer", float(32), SPOT, "known"],
	[&"side_answer", 29.0, SPOT, "set"],
	[&"side_step", "serve", SPOT, "served"],
]
var tray := Tray.new()

static func offer(farm: Node) -> void:
	Cloud.Offers._before_soup(farm)
	farm.side_quests()

# Divide the missing heat between both bodies, then carry the warmed thermometer forward.
func test_each_heat_transfer() -> String:
	var gained: float = 4.2 * (30 - 20)
	var original: float = 30 + gained / 21
	var first: float = 30 - gained / 25.2
	var second: float = 30 - (30 - first) * 4.2 / 25.2
	for pair: Array in [[SoupQuest.untouched(30), original], [SoupQuest.reading(30), first],
			[SoupQuest.reading(30, first), second], [SoupQuest.untouched(first), 30]]:
		if not is_equal_approx(pair[0], pair[1]):
			return "Heat balance: got %s, expected %s." % pair
	var lines: Array = SoupQuest.card({"stage": "served"}).lines
	if lines[1] != SoupQuest.line("better").format({"second": "%.1f" % second}) or second >= 30:
		return "The second dip still cools the soup."
	return ""

func test_heat_margin_dial_range_and_every_hint() -> String:
	for setting: float in [27.5, 28, 283.0 / 10, 29, 31 - 11 * 4.2 / 25.2]:
		var why: String = Cloud.Duel.new()._with(_solve.bind(setting))
		if why != "":
			return why
	return ""

func _solve(farm: Node, who: String, setting: float) -> String:
	Tray.offer(farm)
	if farm.quest_state.has(ID):
		return "The tray wasn't done."
	offer(farm)
	for task: Array in TASKS:
		Cloud.stand(farm, who, task[2])
		var misses: Array = []
		var arg: Variant = task[1]
		if task[3] == "known":
			misses = [[30, "left"], [28, "cooler"], [36, "zero"], [0, "general"], [31.69, "general"], [32.31, "general"]]
			arg = 31.7 if setting < 29 else 32.3
		elif task[3] == "set":
			misses = [[27.4, "low"], [29.3, "high"], [30, "hot"], [32, "high"], [27.499, "low", "28.9988"], [29.167, "high", "31.0004"], [29.2, "high", "31.04"]]
			arg = setting
		for miss: Array in misses:
			var before: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, miss[0], who)
			var expected: String = SoupQuest.line(miss[1]).format({"true": miss[2] if miss.size() == 3 else "%.1f" % (1.2 * miss[0] - 4)})
			if miss[1] == "hot" and "again" in reply.line:
				return "The hot hint says the new temperature twice."
			if reply.ok or reply.line != expected or absf((GameClock.elapsed_days - before) * 1440 - 60) > 1e-6:
				return "Hint or time for %s: %s." % [miss, reply]
			var copy: Node = Cloud.Offers.new()._farm()
			var why: String = copy.farm_from_dict(Cloud.Offers.new()._saved(farm))
			var notes: Array = SoupQuest.card(copy.side_state[ID]).lines
			copy.free()
			if why != "" or not notes.has(expected):
				return "Lost paid hint at %s: %s %s." % [miss, why, notes]
		var start: float = GameClock.elapsed_days
		var got: Dictionary = farm.call(task[0], ID, arg, who)
		if not got.ok or start != GameClock.elapsed_days or farm.side_state[ID].stage != task[3]:
			return "Expected %s for %s, got %s." % [task[3], arg, got]
		if task[3] == "set" and got.line != SoupQuest.line("set").format({"dial": str(setting), "true": "%.1f" % (1.2 * setting - 4)}):
			return "Lost the player's own reading: " + got.line
	return "" if QuestEngine.is_done(farm, ID) else "Didn't finish."

static func check_room(scene: WalkAreaScene, stage: String) -> String:
	var room := scene.find_child("MaybeYardRoom", true, false) as MaybeYardRoom
	var guest: PlushSpider = room._guest
	var away: bool = stage in ["refused", "read", "known", "set"]
	var camera: Camera3D = scene.camera
	var front: Vector3 = -guest.global_basis.z.normalized()
	var table: Node3D = room.get_node("Scenery/ThimbleStove/Table")
	var left: Node3D = table.get_node("Left")
	var right: Node3D = table.get_node("Right")
	if not left.is_visible_in_tree() or not right.is_visible_in_tree() or camera.unproject_position(left.global_position).x >= camera.unproject_position(right.global_position).x:
		return "The two thimbles aren't left and right at " + stage
	var stove := table.get_parent().get_node("Solid") as MeshInstance3D
	var points: PackedVector3Array = stove.mesh.get_faces()
	for cup: Node3D in [left, right]:
		var syrup: bool = false
		for point: Vector3 in points:
			var local: Vector3 = cup.to_local(stove.to_global(point))
			if local.y > 0.23 and local.length() < 0.29:
				syrup = true
				break
		if not syrup:
			return "Missing syrup in " + cup.name
	if guest.visible != (stage != "") or (front.dot(camera.global_basis.z) < 0) != away:
		return "Wrong guest or facing at " + stage
	if (guest.position.distance_to(right.global_position) > 0.52) != away:
		return "The guest should change seats at " + stage
	if room._web.get_child_count() != 1 or (room._web.get_child(0) as MeshInstance3D).mesh.get_faces().is_empty():
		return "Missing silk."
	if room._web.visible != (stage == "served") or room._web.global_basis.x.dot(camera.global_basis.x) < 0.99:
		return "Review missing, early or reversed at " + stage
	return ""

## The "told" reminder shows once in a visit, Tibby chats after it, and a new visit reminds again.
func test_told_reminder_once_per_visit() -> String:
	for stage: String in ["asked", "refused", "read", "known", "set"]:
		var issue: String = await tray.cloud._here(_told.bind(stage))
		if issue != "":
			return stage + " " + issue
	return ""

func _told(yard: Yard, stage: String) -> String:
	offer(GameState)
	GameState.side_state[ID].stage = stage
	var reminder: String = SoupQuest.line("told" if stage in ["known", "set"] else "asked")
	var issue: String = ""
	var shed: WalkAreaScene = yard._scene(MaybeShed.ID)
	tray.cloud._go(shed, "tibby")
	shed.use_nearest()
	if shed._hint.text != reminder:
		issue = "No reminder on the first talk."
	shed.use_nearest()
	var talk: Node = shed.get_tree().get_first_node_in_group(ConversationUI.GROUP)
	if not talk:
		issue = "The reminder repeated in the same visit."
	else:
		talk.free()
	shed.free()
	shed = yard._scene(MaybeShed.ID)
	tray.cloud._go(shed, "tibby")
	shed.use_nearest()
	if shed._hint.text != reminder:
		issue = "A new visit gave no reminder."
	shed.free()
	return issue

func test_keys_and_pad_at_large_text() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	tray.keys.root = root
	var held: Array = [root.size, root.content_scale_size, root.content_scale_aspect, root.content_scale_factor, Controls.last_device]
	root.size = Vector2i(1280, 800)
	GameSettings.fill(root)
	root.content_scale_factor = 1.25
	var issue: String = ""
	for pad: bool in [false, true]:
		issue = await tray.cloud._here(_play.bind(pad))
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
	GameSettings.set_reduced_effects(pad)
	var shed: WalkAreaScene = yard._scene(MaybeShed.ID)
	var wall := shed.find_child("MaybeRoom", true, false) as MaybeRoom
	tray.cloud._go(shed, "tibby")
	shed.use_nearest()
	var issue: String = ""
	if shed._hint.text != SoupQuest.line("asked") or wall._soup_card.visible:
		issue = "Tibby or the wall before soup."
	shed.use_nearest()
	var talk: Node = shed.get_tree().get_first_node_in_group(ConversationUI.GROUP)
	if not talk:
		issue = "Tibby kept repeating the soup line."
	else:
		talk.free()
	shed.visible = false
	for child: Node in shed.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false
	var scene: WalkAreaScene = yard._scene(MaybeYard.ID)
	tray.cloud._go(scene, SPOT)
	scene.camera._process(1.0)
	if issue == "":
		issue = await _card(scene, wall, pad)
	scene.free()
	shed.free()
	if issue != "":
		return issue
	scene = yard._scene(MaybeYard.ID)
	issue = check_room(scene, "served")
	scene.free()
	shed = yard._scene(MaybeShed.ID)
	wall = shed.find_child("MaybeRoom", true, false) as MaybeRoom
	for other: Node3D in wall.sorry_cards.values() + [wall._frame, wall._weather_card, wall._scone_card]:
		if not wall._soup_card.visible or tray.cloud._box_of(wall._soup_card).intersects(tray.cloud._box_of(other)):
			issue = "Missing apology or covers " + other.name
	shed.free()
	return issue

func _card(scene: WalkAreaScene, wall: MaybeRoom, pad: bool) -> String:
	var room := scene.find_child("MaybeYardRoom", true, false) as MaybeYardRoom
	var xp: int = GameState.lab_xp
	var start: float = GameClock.elapsed_days
	var earlier: Dictionary
	var keys: RefCounted = tray.keys
	for stage: String in ["asked", "refused", "read", "read", "known", "known", "set", "served"]:
		var issue: String = check_room(scene, stage)
		if issue != "" or SoupQuest.stage_now() != stage or wall._soup_card.visible != (stage == "served"):
			return "Expected %s, got %s. %s" % [stage, SoupQuest.stage_now(), issue]
		scene.use_nearest()
		var page: SideCardUI = tray.cloud._card_of(scene)
		await scene.get_tree().process_frame
		if page == null or not keys.root.get_visible_rect().encloses(page._shell.panel.get_global_rect()):
			return "Missing or clipped page at " + stage
		if stage in ["asked", "refused", "set", "served"]:
			var face: Vector2 = scene.camera.unproject_position(room._guest.global_position + Vector3.UP * 0.35)
			if page._shell.panel.get_global_rect().has_point(face):
				return "The card hides the guest at " + stage
		if stage == "served":
			if not page._said.has(SoupQuest.line("served")) or not page._said.has(SoupQuest.line("after")):
				return "Lost the review."
			break
		if stage in ["read", "known"]:
			if not page._said.has(PlayerText.glue(SoupQuest.line("heat" if stage == "read" else "dial"))):
				return "Missing question at " + stage
			for note: String in ["A thimble of syrup needs 21 J for each degree.", "The thermometer needs 4.2 J for each degree.",
					"Its hook says: Kept at 20 °C.", "The guest likes 30 °C, give or take 1."]:
				if not page._said.has(PlayerText.glue(note)):
					return "Missing note: " + note
			var missed: bool = GameState.side_state[ID].found & SoupQuest.MISS != 0
			if not missed:
				earlier = Cloud.Offers.new()._saved(GameState)
			else:
				var hint: String = SoupQuest.hint(stage, 30)
				if not page._said.has(PlayerText.glue(hint)):
					return "Lost the hint on reopening " + stage
				if not pad:
					page._number.text = "17"
					var why: String = GameState.farm_from_dict(earlier)
					if why != "" or page._number.text != "" or page._shell.note.text != "" or page._said.back() != SoupQuest.line("cost"):
						return "Earlier save kept a draft or hint. " + why
					tray.cloud._go(scene, SPOT)
			page._hold_until = 0
			tray._type(page, "30" if not missed else "32" if stage == "read" else "28" if pad else str(283.0 / 10), pad)
		else:
			if stage == "asked" and not page._said.has(SoupQuest.line("table")):
				return "Serve without explaining both thimbles."
			keys._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if pad else -1)
			for repeat: int in 2:
				keys._press(KEY_ENTER, JOY_BUTTON_A if pad else -1)
			if stage == "asked" and not page._said.has(PlayerText.glue(SoupQuest.line("refused"))):
				return "Missing first serve."
			if stage != "refused":
				if pad != (room._move == null):
					return "Unexpected motion setting."
				if not pad:
					room._move.custom_step(0.5)
		if page.is_queued_for_deletion() or keys.root.gui_get_focus_owner() != page._again:
			return "Second press unsafe at " + stage
		page.free()
	if not QuestEngine.is_done(GameState, ID) or GameState.lab_xp != xp + 80 or absf((GameClock.elapsed_days - start) * 1440 - 120) > 1e-5:
		return "Expected one payout and two misses."
	return ""

func test_walk_and_point_at_the_kitchen() -> String:
	return await tray.cloud._here(func(yard: Yard) -> String:
		var scene: WalkAreaScene = yard._scene(MaybeYard.ID)
		await yard._physics()
		var seen: Dictionary = yard._flood(scene, yard._flat(scene.area.cell_to_world(MaybeYard.DOOR_LAND)), Yard.WALKER_M)
		var why: String = check_room(scene, "")
		for cell: Vector2i in MaybeYard.CELLS.values() + [Vector2i(13, 2)]:
			if not yard._gets_to(seen, scene.area.cell_to_world(cell), 0.5):
				why = "Can't walk to %s." % cell
		tray.cloud._go(scene, SPOT)
		scene.camera._process(1.0)
		var click: Clickable = scene._interactions["maybe_yard:" + SPOT][1]
		var pixel: Vector2 = scene.camera.unproject_position(click.global_position)
		var ray := PhysicsRayQueryParameters3D.create(scene.camera.project_ray_origin(pixel), click.global_position, 8)
		ray.collide_with_areas = true
		if scene.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != click:
			why = "Cannot point at the kitchen."
		scene.free()
		return why)

func test_read_the_apology() -> String:
	var pages := Cloud.Pages.new()
	return await pages._run(func() -> void:
		for stage: String in SoupQuest.new().stages():
			GameState.side_state[ID].stage = stage
			pages._open("wall")
			if pages._shows("Sorry about the temperature. I only asked.") != (stage == "served"):
				pages._problems.append("Wrong apology at " + stage))
