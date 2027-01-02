extends RefCounted

const Hill := preload("res://tests/test_hill_breathes.gd")
const ID: String = PeasQuest.ID
const HOST: String = GameState.HOST_PLAYER_ID

static func offer(farm: Node, ending: String) -> void:
	Hill.Offers._before_peas(farm)
	farm.groundfall_state.vote.choice = ending
	farm.quest_state.erase(ID)
	farm.side_state[ID] = SideCase.EMPTY.duplicate()
	farm.side_quests()

static func stand(walkers: Node, who: String, place: String) -> void:
	walkers.in_area.erase(who)
	if place == "wall":
		var p: Vector3 = WalkArea.get_area(AiringCupboard.ID).cell_to_world(AiringCupboard.CELLS.pea_wall)
		walkers.enter_area(who, AiringCupboard.ID, [p.x, p.y, p.z, 0.0, 0.0])
	else:
		Hill._stand(walkers, who, PeasQuest.CLOTH if place == "tray" else GroundfallCamp.stand_at(place))

func test_the_two_sources_of_uncertainty() -> String:
	var rate: float = 8.0 / 10
	var expected: float = rate * (40 - 10)
	var give: int = roundi(2 * Vector2(30 * sqrt(0.8 * 0.2 / 10), sqrt(30 * 0.8 * 0.2)).length())
	if PeasQuest.EXPECTED != expected or PeasQuest.give() != give or give != 9:
		return "Count just the tin, allowing for both the sample and the tin."
	return "" if PeasQuest.line("sure").contains("15, or all 30") else "Wrong bounds."

func test_turn_of_day_saves_and_both_harvests() -> String:
	for pick: String in ["all", "some"]:
		var why: String = Hill.First.new()._with_farm(_play.bind(pick))
		if why != "":
			return why
	return ""

func _play(farm: Node, walkers: Node, pick: String) -> String:
	offer(farm, "stay" if pick == "all" else "down")
	var before: Array = [farm.credits, farm.lab_xp]
	var start: float = GameClock.elapsed_days
	for deed: Array in [["posy", "step", "talk", "heard"], ["tray", "read", 0, "soaking"],
			["tray", "read", 1, "sprouted"], ["tray", "answer", 24.0, "counted"],
			["tray", "answer", 2.0, "sure"], ["wall", "choose", pick, "sown"]]:
		stand(walkers, HOST, deed[0])
		if deed[3] == "sprouted":
			var old: Dictionary = farm.side_state.duplicate(true)
			GameClock.elapsed_days = ceilf(start) - 0.000001
			if farm.side_read(ID, 1).line != PeasQuest.line("early") or old != farm.side_state:
				return "Read the cloth before the next farm day."
			if pick == "all":
				GameClock.skip_to_next_morning()
			else:
				GameClock.advance(ceilf(start) - GameClock.elapsed_days)
			start = ceilf(start)
		var reply: Dictionary = SideCase.act(farm, HOST, ID, deed[1], deed[2])
		if not reply.ok or farm.side_state[ID].stage != deed[3] or GameClock.elapsed_days != start:
			return "%s gave %s at %s" % [deed, reply, GameClock.elapsed_days]
		var copy: Node = Hill.Offers.new()._farm()
		var why: String = copy.farm_from_dict(Hill.Offers.new()._saved(farm))
		if copy.side_state != farm.side_state or copy.vote_choice != farm.vote_choice:
			why += " Lost progress at " + deed[3]
		copy.free()
		if why != "":
			return why
	if PeasQuest.line("sown_" + pick) not in PeasQuest.card(farm.side_state[ID]).lines:
		return "Sowing left the camp card blank."
	if not farm.side_choose(ID, "some" if pick == "all" else "all").ok or not farm.side_choose(ID, pick).ok:
		return "Cannot change our minds today."
	if not QuestEngine.is_done(farm, ID) or before != [farm.credits, farm.lab_xp - 60] or farm.quest_points.get(HOST, {}).get(ID) != 1:
		return "Wrong pay."
	for day: int in [0, 1, 2, 3, 40]:
		GameClock.elapsed_days = start + day
		var row: Dictionary = farm.side_state[ID]
		var key: String = "sown_" + pick if not day else "growing" if day < 3 else "grown_" + pick
		if PeasQuest.line(key) not in PeasQuest.card(row, true).lines or (day and farm.side_choose(ID, "all").ok):
			return "Wrong growth or late change on day %d" % day
	return ""

func test_slips_cost_one_hour_and_survive_reopening() -> String:
	return Hill.First.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		offer(farm, "stay")
		stand(walkers, HOST, "tray")
		for value: float in [23.0, 24.0, 25.0]:
			farm.side_state[ID].stage = "sprouted"
			if not farm.side_answer(ID, value).ok or farm.side_state[ID].stage != "counted":
				return "Refused %s." % value
		for slip: Array in [[22.9, "part"], [25.1, "part"], [8.0, "cloth"], [80.0, "cloth"],
				[30.0, "every"], [32.0, "both"], [1.0, "lucky"], [3.0, "only"]]:
			var stage: String = "counted" if slip[0] < 4 else "sprouted"
			farm.side_state[ID].stage = stage
			var before: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, slip[0])
			var row: Dictionary = farm.side_state[ID]
			if reply.ok or row.stage != stage or reply.line != PeasQuest.line(slip[1]) or not row.found & (1 << 7) \
					or reply.line not in PeasQuest.card(row).lines or not is_equal_approx((GameClock.elapsed_days - before) * 1440, 60):
				return "Wrong hint or cost for %s: %s." % [slip, reply]
		return "")

const Keys := preload("res://tests/test_side_card_ui.gd")
const Room := preload("res://tests/test_airing_cupboard.gd")
var keys := Keys.new()
var pad: bool

func _press(card: SideCardUI, steps: int) -> void:
	card._hold_until = 0
	for i: int in steps:
		keys._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if pad else -1)
	keys._press(KEY_ENTER, JOY_BUTTON_A if pad else -1)

func test_keys_and_pad_at_large_type() -> String:
	keys.root = (Engine.get_main_loop() as SceneTree).root
	var size: float = GameSettings.text_size()
	GameSettings.set_text_size(1.25)
	var why: String = ""
	for use_pad: bool in [false, true]:
		pad = use_pad
		why = await Hill.Ground.new()._on_the_farm(_screen, offer.bind(GameState, "down" if pad else "stay"))
		if why != "":
			break
	GameSettings.set_text_size(size)
	return why

func _screen(world: RefCounted, farm: Node) -> String:
	for i: int in 10:
		await world._tree().physics_frame
	var camp: GroundfallCamp = farm._groundfall_camp
	var space: PhysicsDirectSpaceState3D = camp.get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = Walker.capsule()
	var spots: Array = GroundfallCamp.STAND_AT.values() + [GroundfallCase.HATCH_AT, RingCase.RADIO_AT,
		CampBarometer.AT, PeasQuest.CLOTH, GroundfallCamp.PLANTER_AT, VoteCase.TABLE_AT, CupboardCrack.FRONT]
	for spot: Vector2 in spots:
		var free: bool = false
		for i: int in 16:
			var here: Vector2 = spot + Vector2.from_angle(i * TAU / 16) * 1.28
			ask.transform.origin = ClaimPatch.ground(here) + Vector3.UP
			if space.intersect_shape(ask).is_empty():
				free = true
				break
		if not free:
			return "No approach to %s." % spot
	for i: int in 32:
		var rim: Vector2 = PeasQuest.CLOTH + Vector2.from_angle(i * TAU / 32) * 0.55
		if not GroundfallCamp.footprint().has_point(rim) or absf(ClaimPatch.ground(rim).y - camp._tray.global_position.y) > 0.035:
			return "Tray beyond the flat ground."
	for spot: Vector2 in [RingCase.RADIO_AT, VoteCase.TABLE_AT, CupboardCrack.FRONT]:
		await world._stand(spot)
		if not farm.verb_target().has({RingCase.RADIO_AT: "ring", VoteCase.TABLE_AT: "vote", CupboardCrack.FRONT: "cupboard"}[spot]):
			return "Old prompt lost at %s." % spot
	for person: String in GroundfallCase.PEOPLE:
		await world._stand(GroundfallCamp.stand_at(person))
		if not farm.verb_target().has("peas" if person == "posy" else "groundfall") or world._verb(farm) != GroundfallUI.verb():
			return "Lost " + person
	await world._stand(GroundfallCamp.stand_at("posy"))
	keys._press(KEY_E)
	await world._frames()
	if GameState.side_state[ID].stage != "heard":
		return "No offer at Posy."
	var said: SideCardUI = Hill._card(farm)
	if said == null:
		return "Posy's words should be on a card."
	said.free()
	await world._stand(PeasQuest.CLOTH + Vector2(0.65, 0.4))
	keys._press(KEY_E)
	await world._frames()
	var card: SideCardUI = Hill._card(farm)
	if card == null:
		return "No card by Gerald: %s" % farm.verb_target()
	_press(card, 1)
	if not camp._tray.get_node("Ten").visible or camp._tray.get_node("Tails").visible:
		return "Wrong peas on day one."
	card.free()
	var watched: String = await _camp_line(world, farm, "watch")
	if watched != "": return watched
	await world._stand(PeasQuest.CLOTH)
	keys._press(KEY_E)
	await world._frames()
	card = Hill._card(farm)
	if not card: return "Could not return to the soaking cloth."
	GameClock.skip_to_next_morning()
	_press(card, 1)
	await world._frames()
	if not camp._tray.get_node("Tails").visible or not card._number or card._pictures.views != [10, 30]:
		return "Missing sprouts or tin."
	if card._lines.get_child_count() != 2:
		return "The sprout count and the question should both be there."
	for note: Label in card._lines.get_children():
		if note.has_theme_stylebox_override(&"normal"):
			return "The note looks like a key: " + note.text
	var saved: Dictionary = Hill.Offers.new()._saved(GameState)
	card._number.text = "8"
	var before: float = GameClock.elapsed_days
	_press(card, 1)
	keys._press(KEY_ENTER)
	if not is_equal_approx((GameClock.elapsed_days - before) * 1440, 60) or not card._again.has_focus():
		return "Repeat press charged or closed."
	card.free()
	PeasQuest.open_card(farm)
	card = Hill._card(farm)
	var hint: String = PlayerText.glue(PeasQuest.line("cloth"))
	if hint not in card._said:
		return "Lost the paid hint."
	card._number.text = "80"
	var why: String = GameState.farm_from_dict(saved)
	if why != "" or card._number.text != "" or hint in card._said:
		return "Earlier save kept the mistake. " + why
	await world._stand(PeasQuest.CLOTH)
	card._again.grab_focus()
	if pad:
		_press(card, 3)
		_press(card, 2)
		_press(card, 10)
	else:
		keys._press(KEY_DOWN)
		keys._press(KEY_2)
		keys._press(KEY_4)
		card._hold_until = 0
		keys._press(KEY_ENTER)
	if GameState.side_state[ID].stage != "counted" or not card._again.has_focus():
		return "Count failed: " + card._shell.note.text
	_press(card, 2)
	await world._frames()
	if GameState.side_state[ID].stage != "sure" or camp._tray.get_node("Ten").visible:
		return "Promise failed."
	card.free()
	why = await _camp_line(world, farm, "tin")
	if why != "": return why
	var old: String = WalkAreaScene.area_id
	var room: Room = Room.new()
	var scene: WalkAreaScene = room._visit(AiringCupboard.ID)
	why = await _sow(room, scene, camp)
	scene.free()
	WalkAreaScene.area_id = old
	CoopWalkers.forget()
	if why != "": return why
	why = await _camp_line(world, farm, "posy_some" if pad else "posy_all")
	if why != "": return why
	if pad:
		why = await _camp_line(world, farm, "frame")
		if why != "": return why
	# Step just outside Posy's pea prompt for her ordinary camp card.
	var posy: Vector2 = GroundfallCamp.stand_at("posy") + Vector2.DOWN * 1.9
	for visit: Array in [[VoteCase.TABLE_AT, VoteUI.GROUP], [RingCase.RADIO_AT, RingUI.GROUP], [posy, GroundfallUI.GROUP]]:
		await world._stand(visit[0])
		keys._press(KEY_E)
		await world._frames()
		var screen: Node = world._tree().get_first_node_in_group(visit[1])
		if screen == null:
			return "Lost %s after sowing: %s." % [visit[1], farm.verb_target()]
		if screen is GroundfallUI:
			var today: String = VoteCase.daily_line(GameState, "posy", GameClock.get_day_index())
			if screen._said.text != PlayerText.glue(today) or not screen.button_for("posy"):
				why = "Lost Posy's own card."
		screen.free()
	return why

func _camp_line(world: RefCounted, farm: Node, job: String) -> String:
	var at: Vector2 = GroundfallCamp.stand_at("posy")
	if job == "frame":
		var photo: Vector3 = farm._groundfall_camp._photo.global_position
		at = Vector2(photo.x, photo.z)
	await world._stand(at)
	var verb: String = PeasQuest.line("frame") if job == "frame" else GroundfallUI.verb()
	if farm.verb_target().get("peas") != job or world._verb(farm) != verb:
		return "Missing %s prompt: %s." % [job, farm.verb_target()]
	keys._press(KEY_E)
	await world._frames()
	var line: String = PeasQuest.line("photo" if job == "frame" else job)
	return "" if PlayerText.glue(line) in world._log(farm) else "Missing " + job

func _sow(room: Room, scene: WalkAreaScene, camp: GroundfallCamp) -> String:
	scene.walker.set_physics_process(false)
	var wall: Vector3 = room.area.cell_to_world(AiringCupboard.CELLS.pea_wall)
	scene.walker.position = wall
	await keys.root.get_tree().physics_frame
	stand(CoopWalkers, HOST, "wall")
	scene.use_nearest()
	await keys.root.get_tree().process_frame
	var card: SideCardUI = Hill._card(scene)
	if card == null or not card._again.has_focus() or not keys.root.get_visible_rect().encloses(card._shell.panel.get_global_rect()):
		return "Missing, clipped or unsafe choice."
	_press(card, 2 if pad else 1)
	if GameState.side_state[ID].pick != ("some" if pad else "all") or camp._photo.visible != pad:
		return "Wrong supper or pick."
	card.free()
	var props: AiringCupboardProps = scene.find_child("PeaPlants", true, false).get_parent()
	var start: float = GameClock.elapsed_days
	var last: Mesh
	for day: int in [0, 1, 2, 3, 40]:
		GameClock.elapsed_days = start + day
		props._process(0.1)
		var vines: Mesh = props._vines.mesh
		if (last == vines) != (day == 40) or props._age != mini(day, 3):
			return "Wrong plant age."
		last = vines
		if day == 3:
			var why: String = room._cost(scene._root, 60000, 2)
			if why != "":
				return why
			var reduced: bool = GameSettings.reduced_effects()
			GameSettings.set_reduced_effects(true)
			props._process(0.1)
			GameSettings.set_reduced_effects(reduced)
			if props._vines.rotation != Vector3.ZERO:
				return "Peas still moving with reduced effects."
			var gap: bool = true
			for p: Vector3 in vines.get_faces():
				if absf(p.x) < 0.18 and p.y > 0.3:
					gap = false
			for cell: Vector2i in AiringCupboard.CELLS.values() + [AiringCupboard.HOLE, AiringCupboard.EXIT]:
				var foot: Vector3 = room.area.cell_to_world(cell) + Vector3.UP * 0.02
				var head: Vector3 = props._vines.to_local(foot + Vector3.UP * 1.45)
				if scene.walker.test_move(Transform3D(Basis.IDENTITY, foot), Vector3.UP * 0.01) \
						or vines.get_aabb().intersects_segment(head, head + scene.camera.global_basis.z * 30) != null:
					return "Old spot blocked at %s." % cell
			if gap != pad:
				return "Wrong gap."
	return ""
