extends RefCounted

const Q := preload("res://scripts/quest/warmer_quest.gd")
const Rail := preload("res://scripts/world/glove_rail.gd")
const Solo := preload("res://tests/test_loud_case.gd")
const Hands := preload("res://tests/test_hand_work.gd")
const Town := preload("res://tests/test_twelve_hundred_tall.gd")
const Offers := Solo.Offers
const ID := Q.ID
const ZONE := PolarDepth.ZONE
const TASKS := [[&"side_step", "talk", "asked"], [&"side_read", 0, "asked"], [&"side_read", 1, "asked"],
	[&"side_read", 2, "asked"], [&"side_read", 3, "ran"], [&"side_answer", 2.5, "hours"],
	[&"side_answer", Q.LESS, "why"], [&"side_answer", Q.COAT, "moved"], [&"side_choose", "both", "boxed"]]
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_numbers_on_the_card_and_meter() -> String:
	var d: Dictionary = DataManager.get_value(&"side_quests", "warmer")
	var warm: float = d.full_wh / d.power_w
	var cold: float = d.cold_wh / d.power_w
	if d.power_w != 4 or d.full_wh != 24 or d.cold_wh != 10 or d.warm_c != 20 or d.cold_c >= 0 or d.slip_h != 0.1:
		return "The test conditions changed."
	if cold != 2.5 or warm != 6 or Q.hours(false) != cold or Q.hours(true) != warm:
		return "The two times should be energy divided by power."
	for fact: Array in [["test", "24 Wh"], ["test", "4 W"], ["cold", SP811.integer(d.cold_c) + " °C"],
			["empty", "10 Wh"], ["time", "2.5 h"], ["cold", "20 °C"], ["result", "24 Wh"], ["result", "6 h"]]:
		if not Q.line(fact[0]).contains(fact[1]):
			return "Missing " + fact[1]
	return ""

func test_both_gates() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_warmer(farm)
		farm.zones_unlocked.erase(ZONE)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the Polar Caps opened."
		farm.zones_unlocked.append(ZONE)
		farm.quest_state.erase(GlowQuest.ID)
		farm.side_state[GlowQuest.ID] = SideCase.EMPTY.duplicate()
		farm.side_quests()
		return "Offered before the lamps." if farm.quest_state.has(ID) else "")

func _town(farm: Node, who: String) -> void:
	Offers._before_warmer(farm)
	farm.side_quests()
	Town.stand(farm, who, TownRounds.pose("fizz", GameClock.elapsed_days).at)

func _ice(farm: Node, who: String) -> void:
	farm.player_places[who] = [ZONE, 0]
	farm.rover_zone = ZONE
	farm.rover_transforms[farm.TUNNEL_ROVER] = farm.TUNNEL_START
	farm._walkers().on_moon.erase(who)
	farm._walkers().out.erase(who)
	var at := Q.stop() + Vector3(1.5, 0, -1)
	farm._walkers().in_zone[who] = {"zone": ZONE, "depth": 0, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}

func _run(farm: Node, who: String) -> bool:
	_town(farm, who)
	if not farm.side_step(ID, "talk").ok:
		return false
	_ice(farm, who)
	for i: int in 4:
		if not farm.side_read(ID, i).ok or farm.side_state[ID].found != (2 << i) - 1:
			return false
	return farm.side_state[ID].stage == "ran"

func test_each_ending_and_both_tolerance_limits() -> String:
	for i: int in 3:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			if not _run(farm, who):
				return "Could not read the meter."
			var expected := [farm.credits, farm.lab_xp + 80, QuestEngine.points_of(farm, who) + 1, 5.0]
			for answer: float in [[2.4, 2.5, 2.6][i], Q.LESS, Q.COAT]:
				if not farm.side_answer(ID, answer).ok:
					return "Rejected %s." % answer
			var pick: String = ["pocket", "ice", "both"][i]
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != pick or row.stage != "boxed" or reply.line != Q.line("end_" + pick) \
					or Q.card(row).lines != [Q.line(pick), reply.line]:
				return "Wrong ending for " + pick
			if not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, pick).ok:
				return "Did not finish exactly once."
			return "" if expected == [farm.credits, farm.lab_xp, QuestEngine.points_of(farm, who), GameClock.elapsed_days] else "Wrong reward or time.")
		if why != "":
			return why
	return ""

func test_misses_and_retries() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _run(farm, who):
			return "Could not run the warmer."
		for task: Array in [[{6.0: "six", 2.39: "divide", 2.61: "divide"}, 2.5],
				[{Q.MORE: "steady", Q.OFF: "alone"}, Q.LESS], [{Q.CUFF: "sleeve", Q.TWO: "double"}, Q.COAT]]:
			var stage: String = farm.side_state[ID].stage
			for miss: float in task[0]:
				var before := GameClock.elapsed_days
				for attempt: int in 2:
					var reply: Dictionary = farm.side_answer(ID, miss)
					var row: Dictionary = farm.side_state[ID]
					if reply.ok or row.stage != stage or reply.line != Q.line(task[0][miss]) or not Q.card(row).lines.has(reply.line):
						return "Missing explanation for %s." % miss
					if not is_equal_approx(GameClock.elapsed_days - before, SideCase.WRONG_DAYS):
						return "A repeated miss should cost no extra time."
			if not farm.side_answer(ID, task[1]).ok or farm.side_state[ID].found & Q.HINT:
				return "Could not correct " + stage
		return "")

func test_resume_with_a_hint_and_load_an_old_save() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _run(farm, who) or farm.side_answer(ID, 6.0).ok:
			return "No miss to save."
		var saved := Offers.new()._saved(farm)
		var copy := Offers.new()._farm()
		copy.walkers_node = farm.walkers_node
		var why: String = copy.farm_from_dict(saved.duplicate(true))
		if why == "":
			_ice(copy, who)
			if copy.side_state[ID] != farm.side_state[ID] or not Q.card(copy.side_state[ID]).lines.has(Q.line("six")) \
					or not copy.side_answer(ID, 2.5).ok:
				why = "Lost the hint or could not resume."
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		if why == "":
			why = copy.farm_from_dict(saved)
			if why == "" and copy.side_state.get(ID) != SideCase.EMPTY:
				why = "An old save needs a fresh row."
		copy.free()
		return why)

func test_wrong_place_order_and_late_answers() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_town(farm, who)
		Town.stand(farm, who, Vector2(16, 16))
		if farm.side_step(ID, "talk").ok or farm.side_answer(ID, 2.5).ok:
			return "Started away from Fizz."
		Town.stand(farm, who, HullabalooHub.FIZZ_AT)
		if not farm.side_step(ID, "talk").ok or farm.side_read(ID, 0).ok:
			return "The readings must wait for the ice."
		_ice(farm, who)
		farm._walkers().in_zone[who].pose[0] += 8
		if farm.side_read(ID, 0).ok:
			return "Read away from the rail."
		_ice(farm, who)
		for i: int in 4:
			if farm.side_read(ID, i + 1).ok or farm.side_answer(ID, 2.5).ok or not farm.side_read(ID, i).ok:
				return "Skipped a reading."
			var row: Dictionary = farm.side_state[ID].duplicate()
			var again: Dictionary = farm.side_read(ID, i)
			if not again.ok or again.line != Q.line(Q.READINGS[i]) or farm.side_state[ID] != row:
				return "A friend's second press of a reading must repeat it and change nothing."
		for answer: float in [2.5, Q.LESS, Q.COAT]:
			if not farm.side_answer(ID, answer).ok or farm.side_answer(ID, answer).ok or GameClock.elapsed_days != 5:
				return "A late answer counted again."
		return "")

func test_guest_from_fizz_to_the_new_box() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		_town(farm, who)
		for task: Array in TASKS:
			if task[0] == &"side_read" and task[1] == 0:
				_ice(farm, who)
			var place: Array = farm.player_places[who]
			var before: Dictionary = farm.side_state[ID].duplicate()
			for away: String in ["home", "travel", "camp"]:
				match away:
					"home": farm.player_places[who] = [ZonePresence.FARM, 0]
					"travel": farm._in_transit[who] = place
					"camp":
						farm._campers[who] = true
						farm._beds().in_bed.append(who)
				# A network command wakes the sender before the farm gets it.
				var denied: Variant = farm.callv(task[0], [ID, task[1], who]) if away == "camp" \
					else net._ask(guest, task[0], [ID, task[1]])
				farm._beds().in_bed.erase(who)
				farm._campers.erase(who)
				farm._in_transit.erase(who)
				farm.player_places[who] = place
				if not denied is Dictionary or denied.ok or farm.side_state[ID] != before:
					return "Expected refusal during %s at %s, got %s." % [away, task, denied]
			var reply: Variant = net._ask(guest, task[0], [ID, task[1]])
			var row: Dictionary = farm.side_state[ID]
			if not reply is Dictionary or not reply.ok or row.by != who or row.stage != task[2] or row == before:
				return "Guest failed at %s with %s." % [task, reply]
			if task[0] == &"side_answer" and row.value != task[1]:
				return "Host missed the guest's answer."
			var copy: Node = guest.commands.state
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return copy.side_state[ID] == row):
				return "Guest missed " + str(task)
		return "" if farm.side_state[ID].pick == "both" and QuestEngine.is_done(farm, ID) else "Missing label.")

func test_fizz_keeps_his_other_talk_and_the_quest_key() -> String:
	return await Town.TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var rounds := preload("res://tests/test_town_rounds.gd").new()
		rounds._talk(hub, "fizz", 8.0)
		Offers._before_warmer(GameState)
		GameState.side_quests()
		rounds._talk(hub, "fizz", 8.0)
		if rounds._close(hub) != "fizz" or hub.get_child(-1) is SideCardUI:
			return "The letter covered another conversation."
		rounds._talk(hub, "fizz", 15.5)
		var page := hub.get_child(-1) as SideCardUI
		if page == null or page.quest != ID:
			return "Daily words took the offer."
		page.free()
		rounds._talk(hub, "fizz", 15.5)
		if hub.get_child(-1) is SideCardUI:
			return "Fizz can talk about nothing but the hand warmer."
		rounds._close(hub)
		rounds._talk(hub, "fizz", 15.5)
		page = hub.get_child(-1) as SideCardUI
		if page == null:
			return "Fizz did not ask again."
		hub._fizz_asked = GlowQuest.ID  # As if his last talk was the quest before this one.
		page.free()
		rounds._talk(hub, "fizz", 15.5)
		page = hub.get_child(-1) as SideCardUI
		if page == null:
			return "A new quest had to wait for a second talk."
		page._hold_until = 0
		page._stops.back().pressed.emit()
		if GameState.side_state[ID].stage != "asked":
			return "Fizz's button did not start the quest."
		page._shell.note.text = "Still here."
		GameState.side_changed.emit()
		if page._shell.note.text != "Still here." or page._actions.get_child_count() != 0:
			return "Other news changed the page in town."
		page.free()
		rounds._talk(hub, "fizz", 8.0)
		return "" if rounds._close(hub) == "fizz" else "Fizz lost his ordinary talk.")

func test_rail_and_prompts_in_every_layout() -> String:
	var held := GameState.world_seed
	var seen := {}
	var why := ""
	var rail := Rail.new()
	rail._ready()
	for world: int in range(1, 100):
		var plan := ZoneDepth.hub_variant(ZONE, world)
		if seen.has(plan):
			continue
		seen[plan] = true
		GameState.world_seed = world
		var at := Q.stop()
		var approach := Transform3D(Basis.IDENTITY, at + Vector3(1.5, 0, -1))
		if not TunnelRock.holds_body_in(PolarDepth.hub_grid(), approach) or at.distance_to(approach.origin) > Q.tune().reach_m:
			why = "The rover cannot reach the rail in layout %d." % plan
		for other: Vector3 in [PolarDepth.hatch_position(), PolarCrawl.hub_position(), Camp.position(ZONE),
				PolarDepth.sign_position(), FlagRopeQuest.post(), GameState.TUNNEL_EXIT, PolarDepth.centre_position()]:
			if at.distance_to(other) <= ZoneDepth.REACH_M + Q.tune().reach_m:
				why = "Another prompt overlaps the rail in layout %d at %s." % [plan, other]
		var rope := PolarHub.Rope.new()
		rope._build("knot")
		for part: MeshInstance3D in rail.find_children("*", "MeshInstance3D", false, false):
			var bounds := rail.transform * part.transform * part.get_aabb()
			if bounds.end.x >= -4.9 or bounds.grow(3).has_point(GameState.TUNNEL_START.origin):
				why = "The rail blocks the way in for layout %d." % plan
			for pose: Transform3D in rope._poses:
				if bounds.grow(0.4).has_point(pose.origin):
					why = "The rail touches the rope in layout %d." % plan
			if bounds.grow(2).has_point(Camp.position(ZONE)) or bounds.grow(4).has_point(PolarDepth.centre_position()):
				why = "The rail touches the tent or core rack."
		rope.free()
	rail.free()
	GameState.world_seed = held
	return why if seen.size() == PolarDepth.HUB_PLANS.size() else "Missed a layout."

func test_flat_rover_keeps_the_tow_and_the_box_keeps_its_label() -> String:
	var saved := SaveGame.snapshot()
	Offers._before_warmer(GameState)
	GameState.side_quests()
	var row: Dictionary = GameState.side_state[ID]
	row.stage = "asked"
	GameState.rover_zone = ZONE
	var hub := PolarHub.new()
	hub._rover = RoverController.new()
	hub._rover.rover_id = GameState.TUNNEL_ROVER
	hub._rover._zone = ZONE
	hub._rover.position = Q.stop() + Vector3(1.5, 0, -1)
	hub._exit_pad = ParkingPad.new()
	var ok: bool = hub._polar_near().get("kind") == ID
	GameState.rover_fuel[GameState.TUNNEL_ROVER] = 0.0
	hub._hub_near = hub._polar_near()
	ok = ok and hub._hub_near.is_empty() and hub.verb_target().get("verb") == hub._tow_verb()
	hub._exit_pad.free()
	hub._rover.free()
	hub.free()
	var rail := Rail.new()
	rail._ready()
	ok = ok and rail.writing.text == Q.line("original") and not rail._test.visible
	for found: int in [1, 3, 15]:
		row.found = found
		GameState.side_changed.emit()
		ok = ok and rail._test.visible == (found > 1)
	ok = ok and rail.find_children("*", "ZoomLabel", true, false).any(func(sign: Label3D) -> bool: return sign.text == "HAND WARMERS")
	for pick: String in Q.PICKS:
		row.merge({"stage": "boxed", "pick": pick}, true)
		GameState.side_changed.emit()
		ok = ok and rail.visible and not rail._test.visible and rail.writing.text == Q.line(pick)
	rail.free()
	var restore := SaveGame.restore(saved)
	return restore if ok else "Missing rail prompt, tow or printed label."

## The rail in the real polar hub, opened and read with the player's own interact key.
func test_the_rail_at_the_polar_hub() -> String:
	var hub := preload("res://tests/test_flag_rope_scene.gd").new()
	return await hub._in_hub(Vector2i(1280, 720), "", func(scene: Node) -> String:
		Offers._before_warmer(GameState)
		GameState.side_quests()
		var rail := Q.stop() + Vector3(1.5, 0, -1)
		GameState.side_state[ID].stage = ""
		await hub._drive(scene, rail)
		if scene._hub_near.get("kind") == ID:
			return "The rail has a prompt before Fizz asks."
		GameState.side_state[ID].stage = "asked"
		await hub._drive(scene, rail)
		if scene._hub_near.get("kind") != ID or scene.verb_target().get("verb", "") != Q.line("verb"):
			return "There is no prompt at the rail."
		await hub._press_interact()
		var page: SideCardUI = hub._card(scene)
		if page == null or not page._said.has(PlayerText.glue(Q.line("start"))):
			return "The key did not open the warmer page."
		if not await hub._press(page, Q.line("card")) or GameState.side_state[ID].found != 1:
			return "The test card could not be read."
		page.free()
		return "")

func test_ice_page_keys_and_hints() -> String:
	for size: Vector2i in [Vector2i(844, 390), Vector2i(1280, 720)]:
		var why := await _page_at(size)
		if why != "":
			return "%s: %s" % [size, why]
	return ""

func _page_at(size: Vector2i) -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var saved := SaveGame.snapshot()
	var held := [root.size, root.content_scale_size, root.content_scale_aspect, Controls.last_device, GameState.player_places.duplicate(true)]
	root.size = size
	GameSettings.fill(root)
	GameClock.elapsed_days = 5.25
	Offers._before_warmer(GameState)
	GameState.side_quests()
	GameState.side_state[ID].stage = "asked"
	GameState.player_places[GameState.local_player_id] = [ZONE, 0]
	GameState.rover_zone = ZONE
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Q.stop() + Vector3(1.5, 0, -1))
	var keys := preload("res://tests/test_frostline_clock.gd").new()
	var why := ""
	for stage: String in ["", "asked"]:
		GameState.side_state[ID].stage = stage
		SideCardUI.open_for(root, ID, Q.card.bind(true))
		var town := keys._page(root)
		var fit: String = "no page" if town == null else await keys._fits(town)
		if fit != "":
			why = "Fizz's page at stage '%s': %s" % [stage, fit]
		if town:
			town.free()
	SideCardUI.open_for(root, ID, Q.card)
	var page := keys._page(root)
	if page == null and why == "":
		why = "Missing warmer page."
	var labels := [Q.line("card"), Q.line("probe"), Q.line("run"), Q.line("meter"),
		"6", SideCase.words("answer"), SideCase.words("clear"), "2", ".", "5", SideCase.words("answer"),
		Q.line("off"), Q.line("less"), Q.line("two"), Q.line("cuff"), Q.line("coat"), Q.line("ice")]
	for i: int in labels.size():
		if why != "":
			break
		await keys._frames()
		for stop: Control in page._stops:
			var pixels := stop.get_global_rect().size * Vector2(root.size) / root.get_visible_rect().size
			if minf(pixels.x, pixels.y) < 47.9:
				why = "Key under 48 pixels before " + labels[i]
				break
		if why != "":
			break
		if page._scroll.get_v_scroll_bar().visible:
			why = "The page needs scrolling before " + labels[i]
			break
		if labels[i] == Q.line("run"):
			why = await Hands.finish(page)
			continue
		why = await keys._use_button(page, labels[i], ["keys", "pad", "mouse"][i % 3])
	if why == "" and (GameState.side_state[ID].pick != "ice" or not page._said.has(Q.line("end_ice"))):
		why = "Buttons did not reach the ice label."
	if page:
		page.free()
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	Controls.last_device = held[3]
	GameState.player_places = held[4]
	return why + SaveGame.restore(saved)


## The steps say "Tell Fizz", so he takes both answers at his stand and not only by radio.
func test_fizz_hears_both_answers_at_his_stand() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _run(farm, who):
			return "Could not run the warmer."
		Town.stand(farm, who, HullabalooHub.FIZZ_AT)
		if Q.wants_talk(farm) or farm.side_answer(ID, 2.5).ok:
			return "The sum is done at the rail."
		_ice(farm, who)
		farm.side_answer(ID, 2.5)
		Town.stand(farm, who, HullabalooHub.FIZZ_AT)
		var card: Dictionary = Q.card(farm.side_state[ID], true)
		if not Q.wants_talk(farm) or not card.in_person or not card.cost or not farm.side_answer(ID, Q.LESS).ok:
			return "Fizz would not hear why it went cold."
		if Q.wants_talk(farm) or farm.side_answer(ID, Q.COAT).ok:
			return "The sleeve is moved at the rail."
		_ice(farm, who)
		farm.side_answer(ID, Q.COAT)
		Town.stand(farm, who, Vector2(16, 16))
		if farm.side_choose(ID, "both").ok:
			return "Chose a line away from Fizz."
		Town.stand(farm, who, HullabalooHub.FIZZ_AT)
		if not Q.wants_talk(farm) or not farm.side_choose(ID, "both").ok or Q.wants_talk(farm):
			return "Fizz would not take the line for the box."
		return "" if Q.card(farm.side_state[ID], true).lines.has(Q.line("end_both")) else "Fizz did not answer.")
