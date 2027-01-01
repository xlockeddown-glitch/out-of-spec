extends RefCounted

const Q := preload("res://scripts/quest/sorry_bolt_quest.gd")
const ID := Q.ID
const ZONE := OlympusDepth.ZONE
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Hands := preload("res://tests/test_hand_work.gd")
const Pim := preload("res://tests/test_pims_big_tunnel.gd")
const Ground := preload("res://tests/test_groundfall_ui.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_turning_force() -> String:
	var t: Dictionary = DataManager.get_value(&"side_quests", "swing")
	var earth: float = t.mass_kg * t.earth_mps2 * t.arm_m
	var mars: float = t.mass_kg * MoonGravity.MARS_FALL_MPS2 * t.arm_m
	var loose: float = t.target_nm * mars / earth
	if not is_equal_approx(earth, 49.05) or not is_equal_approx(mars, 18.55) or t.tolerance_nm != 0.3:
		return "The check weight or the arm changed."
	if not Q.line("dial").contains("49 N·m") or not Q.line("result").contains(SP811.number(loose, 1) + " N·m"):
		return "The old setting no longer explains the loose bolts."
	return "" if Q.line("fix").contains("18.55 N·m") and Q.line("fix").contains("40 N·m") else "Check the repair."

func test_both_gates() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_peas(farm)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before Olympus."
		farm.zones_unlocked.append(ZONE)
		farm.quest_state.erase(HillQuests.ID)
		farm.side_state[HillQuests.ID] = SideCase.EMPTY.duplicate()
		farm.side_quests()
		return "Offered before the hill." if farm.quest_state.has(ID) else "")

func _arrive(farm: Node, who: String) -> void:
	farm.rover_zone = ZONE
	farm.rover_transforms[farm.TUNNEL_ROVER] = farm.TUNNEL_START
	farm.player_places[who] = [ZONE, 0]
	farm._walkers().out.erase(who)
	var at := Q.stop()
	farm._walkers().in_zone[who] = {"zone": ZONE, "depth": 0, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}

func _read(farm: Node, who: String) -> bool:
	Offers._before_bolt(farm)
	farm.side_quests()
	var at := GroundfallCamp.stand_at("ferro")
	farm._walkers().stand(who, Vector3(at.x, 0, at.y))
	if not farm.side_step(ID, "talk").ok:
		return false
	_arrive(farm, who)
	return farm.side_answer(ID, Q.BOLTS[Q.held(farm)]).ok and farm.side_step(ID, "play").ok and farm.side_read(ID, 0).ok

func _tighten(farm: Node) -> bool:
	for thing: int in [4, 2, 5, 3]:  # Two friends can take them in any order.
		if farm.side_choose(ID, "plank").ok or not farm.side_read(ID, thing).ok:
			return false
	return farm.side_state[ID].found & Q.ALL == Q.ALL

func test_the_bolt_that_held() -> String:
	var seen := {}
	for world: int in range(1, 40):
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			farm.world_seed = world
			var held := Q.held(farm)
			seen[held] = true
			Offers._before_bolt(farm)
			farm.side_quests()
			farm.side_state[ID].stage = "asked"
			_arrive(farm, who)
			if Q.straight(farm) != 1 << held:
				return "The paint shows another bolt."
			var miss: float = Q.BOLTS[(held + 1) % 4]
			var reply: Dictionary = farm.side_answer(ID, miss)
			if reply.ok or reply.line != Q.line("crooked") or farm.side_answer(ID, miss).ok or farm.side_step(ID, "play").ok:
				return "A turned bolt passed."
			if not farm.side_answer(ID, Q.BOLTS[held]).ok or farm.side_state[ID].stage != "loose" or farm.side_state[ID].found:
				return "The straight line was refused."
			return "")
		if why != "":
			return why
	return "" if seen.size() == 4 else "Every farm has the same bolt."

## A farm saved before the bolts were tightened by hand still has all four to do.
func test_bolts_by_hand_and_an_older_row() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _read(farm, who):
			return "Missing card."
		farm.side_state[ID].merge({"stage": "worked", "found": 1, "value": 18.5}, true)
		if farm.side_choose(ID, "plank").ok or farm.side_read(ID, 1).ok or farm.side_read(ID, 6).ok:
			return "Skipped the bolts."
		var was := Q.straight(farm)
		for i: int in 4:
			if Q.card(farm.side_state[ID]).bench.read != i + 2 or not farm.side_read(ID, i + 2).ok or not Q.straight(farm) & 1 << i:
				return "Bolt %d stayed loose." % (i + 1)
			var row: Dictionary = farm.side_state[ID].duplicate()
			if not farm.side_read(ID, i + 2).ok or farm.side_state[ID] != row:
				return "A friend's late pull changed something."
		if was == 15 or Q.straight(farm) != 15 or Q.card(farm.side_state[ID]).has("bench"):
			return "The bolts aren't all tight."
		return "" if farm.side_choose(ID, "plank").ok else "No seat.")

func test_all_seats_and_inclusive_limits() -> String:
	for pick: String in ["plank", "tractor", "bucket"]:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			var answer: float = {"plank": 18.25, "tractor": 18.55, "bucket": 18.85}[pick]
			var before := [farm.lab_xp, farm.credits, farm.quest_point_total(who), GameClock.elapsed_days]
			if not _read(farm, who) or not farm.side_answer(ID, Q.EARTH).ok or not farm.side_answer(ID, answer).ok or not _tighten(farm):
				return "Stopped before %s at %s." % [pick, farm.side_state[ID]]
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or reply.line != Q.line("end_" + pick) or row.pick != pick or row.stage != "tight" \
					or Q.card(row).lines != [reply.line, Q.line("thanks")] or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, pick).ok:
				return "Wrong ending for " + pick
			if before != [farm.lab_xp - 80, farm.credits, farm.quest_point_total(who) - 1, GameClock.elapsed_days]:
				return "Check time or pay for " + pick
			return "")
		if why != "":
			return why
	return ""

func test_wrong_answers_and_retries() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _read(farm, who):
			return "Missing check card."
		var misses := {Q.ROCK: "solid", Q.MASS: "same", 49.0: "earth_hint", 49.05: "earth_hint", 18.24: "hint", 18.86: "hint"}
		for value: float in misses:
			if value == 49.0 and not farm.side_answer(ID, Q.EARTH).ok:
				return "Could not explain the card."
			var time: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, value)
			var row: Dictionary = farm.side_state[ID]
			if reply.ok or row.stage != ("hung" if value < 0 else "why") or reply.line != Q.line(misses[value]) \
					or not Q.card(row).lines.has(reply.line) or farm.side_answer(ID, value).ok \
					or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
				return "Check the hint and cost for %s: %s" % [value, reply]
		return "" if farm.side_answer(ID, 18.55).ok else "Could not correct the number.")

func test_resume_and_old_book() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _read(farm, who) or farm.side_answer(ID, Q.MASS).ok:
			return "Could not leave a hint."
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var before: Dictionary = farm.side_state[ID].duplicate()
		var why: String = farm.farm_from_dict(saved.duplicate(true))
		_arrive(farm, who)
		if why != "" or farm.side_state[ID] != before or not farm.side_answer(ID, Q.EARTH).ok:
			return "Lost the card or hint. " + why
		saved.quest_state.erase(ID)
		saved.side_state.erase(ID)
		saved.quests_known.erase(ID)
		why = farm.farm_from_dict(saved)
		return why if farm.side_state.get(ID) == SideCase.EMPTY else "An older book needs an empty row.")

func test_place_and_order() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		Offers._before_bolt(farm)
		farm.side_quests()
		if farm.side_step(ID, "talk").ok:
			return "Borrowed the wrench away from Ferro."
		_arrive(farm, who)
		farm.side_state[ID].stage = "hung"
		if farm.side_answer(ID, Q.EARTH).ok or farm.side_choose(ID, "plank").ok:
			return "Skipped the card."
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Q.stop())
		farm._walkers().in_zone[who].pose[0] += 5
		if farm.side_read(ID, 0).ok:
			return "The parked rover read the card."
		farm._walkers().in_zone.erase(who)
		farm._walkers().in_area[who] = {"area": OlympusCrawl.ID}
		if farm.side_read(ID, 0).ok:
			return "Read from the crawl."
		farm._walkers().in_area.clear()
		if not farm.side_read(ID, 0).ok or not farm.side_answer(ID, Q.EARTH).ok:
			return "Could not use the wrench from the rover."
		var before: Dictionary = farm.side_state[ID].duplicate()
		var late: Dictionary = farm.side_answer(ID, Q.ROCK)
		return "" if not late.ok and late.line == Q.line("negative") and before == farm.side_state[ID] else "Charged a late button.")

func test_guest_from_ferro_to_the_last_choice() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_bolt(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		net._walk(who, GroundfallCamp.stand_at("ferro"))
		for task: Array in [[&"side_step", "talk", "asked"], [&"side_answer", Q.BOLTS[Q.held(farm)], "loose"], [&"side_step", "play", "hung"],
				[&"side_read", 0, "hung"], [&"side_answer", Q.EARTH, "why"], [&"side_answer", 18.55, "worked"],
				[&"side_read", 2, "worked"], [&"side_read", 3, "worked"], [&"side_read", 4, "worked"], [&"side_read", 5, "worked"], [&"side_choose", "bucket", "tight"]]:
			var args := [ID, task[1]]
			if task[2] != "asked":
				_arrive(farm, who)
				var before: Dictionary = farm.side_state[ID].duplicate()
				for away: String in ["home", "transit", "camp"]:
					if away == "home":
						farm.player_places[who] = [ZonePresence.FARM, 0]
					elif away == "transit":
						farm._in_transit[who] = 1
					else:
						farm._campers[who] = true
						farm._beds().in_bed.append(who)
					var bad: Variant = farm.callv(task[0], args + [who]) if away == "camp" else net._ask(guest, task[0], args)
					farm.player_places[who] = [ZONE, 0]
					farm._in_transit.erase(who)
					farm._campers.erase(who)
					farm._beds().in_bed.erase(who)
					if not bad is Dictionary or bad.ok or before != farm.side_state[ID]:
						return "Guest at %s got %s for %s." % [away, bad, args]
			var reply: Variant = net._ask(guest, task[0], args)
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row.by != who or row.stage != task[2] \
					or (task[0] == &"side_answer" and row.value != task[1]):
				return "Host missed %s: %s, %s" % [task, reply, row]
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "Guest missed " + task[2]
		return "" if QuestEngine.is_done(farm, ID) and farm.side_state[ID].pick == "bucket" else "Guest lost the seat.")

func test_hall_clear_in_every_layout() -> String:
	var held := [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout.duplicate(true), CoopWalkers.out.duplicate(true)]
	var result: String = await Pim.StateHelper.new()._with_state(func() -> String:
		GameState.rover_zone = ZONE
		GameState.rover_depth = 0
		GameState.camps_open.assign([ZONE])
		GameState.side_state[PimMapQuest.ID].merge({"stage": "named", "found": 15, "pick": "rock"}, true)
		CoopWalkers.out.clear()
		ZoneDepth.set_local(0, {})
		for world: int in Pim._seeds():
			GameState.world_seed = world
			GameState.rover_fuel[GameState._tank_id(GameState.TUNNEL_ROVER)] = 1.0
			var hub: OlympusHub = load("res://scenes/olympus_caves.tscn").instantiate()
			(Engine.get_main_loop() as SceneTree).root.add_child(hub)
			await hub.get_tree().process_frame  # Let the cave ledges finish painting.
			var why := _hall(hub, world)
			hub.free()
			if why != "":
				return "Layout %d: %s" % [ZoneDepth.hub_variant(ZONE, world), why]
		return "")
	ZoneDepth.local_zone = held[0]
	ZoneDepth.local_depth = held[1]
	ZoneDepth.local_layout = held[2]
	CoopWalkers.out = held[3]
	return result

func _hall(hub: OlympusHub, world: int) -> String:
	var at := Q.stop()
	var reach: float = Q.tune().reach_m
	for other: Vector3 in [OlympusDepth.hatch_position(), OlympusCrawl.hub_position(), OlympusDepth.sign_position(),
			Camp.position(ZONE), GameState.TUNNEL_EXIT]:
		if at.distance_to(other) <= reach + ZoneDepth.REACH_M:
			return "The swing shares a prompt at %s." % other
	for i: int in 5:
		var chalk := PimChalk.board_at() if i == 4 else PimMapQuest.stop(i)
		if at.distance_to(chalk) <= reach + PimMapQuest.tune().reach_m:
			return "The swing overlaps Pim's mark %d." % i
	var swing := hub._swing
	hub._rover.global_position = at
	if OlympusLook.in_hub_block(world, at, 3.0):
		return "The swing meets a breakdown block."
	var meshes := []
	for pick: String in ["", "plank", "tractor", "bucket"]:
		GameState.side_state[ID] = SideCase.EMPTY.merged({"stage": "asked" if pick == "" else "tight", "pick": pick}, true)
		GameState.side_changed.emit()
		if hub._olympus_near().get("kind") != ID or swing.seat.mesh in meshes:
			return "Missing stop or seat for " + pick
		meshes.append(swing.seat.mesh)
		for part: MeshInstance3D in [swing.seat, swing._mount]:
			for vertex: Vector3 in part.mesh.get_faces():
				var point := part.to_global(vertex)
				if point.x >= -4.9 or not Pim._floor(world, point) \
						or point.distance_to(GameState.TUNNEL_START.origin) < 3.0:
					return "Swing in the lane or rock at %s." % point
	Offers._done(GameState, ID)
	hub._use_hub(hub._olympus_near())
	if not swing._motion or not swing._motion.is_running():
		return "The finished swing cannot be pushed."
	GameState.rover_fuel[GameState._tank_id(hub._rover.rover_id)] = 0.0
	hub._hub_near = hub._olympus_near()
	hub._resolve_hub()
	return "" if str(hub.verb_target().get("verb", "")).begins_with(hub.VERB_TOW) else "A flat rover needs a tow."

func test_camp_talk_and_daily_words() -> String:
	var before := func() -> void:
		GameState.side_state = SideCase.clean()
		Offers._before_bolt(GameState)
		GameState.side_quests()
	return await Ground.new()._on_the_farm(_camp, before)

func _camp(world: RefCounted, farm: Node) -> String:
	await world._stand(GroundfallCamp.stand_at("ferro"))
	for daily: bool in [false, true]:
		world._tree().root.push_input(world._press(KEY_E))
		await world._frames(3)
		var camp := Ground.new()._screen(world)
		if not camp or not camp.button_for(ID):
			return "Ferro's daily talk hid the swing."
		if daily:
			camp.button_for("dov").pressed.emit()
			camp.button_for("ferro").pressed.emit()
		camp.button_for(ID).pressed.emit()
		await world._frames(4)
		var page := farm.get_child(-1) as SideCardUI
		if not page or page.quest != ID or page._actions.get_child_count() != 1:
			return "The swing page did not open."
		if daily:
			page._actions.get_child(0).pressed.emit()
			await world._frames(3)
			if GameState.side_state[ID].stage != "asked" or page._actions.get_child_count() != 0:
				return "Ferro didn't lend the wrench."
			page._shell.note.text = Q.line("go")
			GameState.side_state[PimMapQuest.ID].stage = "asked"
			GameState.side_changed.emit()
			if page._shell.note.text != Q.line("go"):
				return "News from Pim cleared Ferro's message."
		page.queue_free()
		await world._frames(2)
	return "The camp left input blocked." if RoverController.input_blocked else ""
