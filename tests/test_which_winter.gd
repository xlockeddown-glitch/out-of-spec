extends RefCounted

const Q := preload("res://scripts/quest/which_winter_quest.gd")
const ID := Q.ID
const Solo := preload("res://tests/test_loud_case.gd")
const ZONE := PolarDepth.ZONE
const RIGHT := [5.0, 3.0, Q.EXTRA, 4.0]
const MISSES := [{4.0: "miss", 6.0: "rim"}, {1.0: "first", 2.0: "date"},
	{Q.DATE: "logs", Q.FLIP: "top"}, {3.0: "twice", 5.0: "all"}]
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_lines_and_winters() -> String:
	var data: Dictionary = DataManager.get_value(&"side_quests", "winter_core")
	var storm: int = data.lines.find("storm") + 1
	var extra: int = storm - data.storm_age
	var age: int = data.lines.size() - extra
	if [data.lines.size(), storm, extra, age] != [5, 3, 1, 4] or Q.age() != age or Q.storm() != storm:
		return "The count and the storm log disagree."
	if data.lines.slice(0, storm - 1).count("thaw") != extra or data.lines.count("dust") != age - 1:
		return "Only the line above the storm without dust should be left out."
	for i: int in RIGHT.size():
		var row := SideCase.EMPTY.duplicate()
		row.stage = Q.STAGES[i]
		var choices: Dictionary = Q.card(row).choices
		if choices.size() != 3 or not choices.has_all(MISSES[i].keys() + [RIGHT[i]]):
			return "Missing answer at " + row.stage
	return ""

func test_both_gates() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Solo.Offers._before_winter(farm)
		farm.zones_unlocked.erase(ZONE)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the Polar Caps opened."
		farm.zones_unlocked.append(ZONE)
		farm.quest_state.erase(WatchesQuest.ID)
		farm.side_state[WatchesQuest.ID] = SideCase.EMPTY.duplicate()
		farm.side_quests()
		return "Offered before Seven Watches." if farm.quest_state.has(ID) else "")

func _offer(farm: Node, who: String) -> void:
	Solo.Offers._before_winter(farm)
	farm.side_quests()
	var at := WalkArea.get_area(QuietHouse.ID).cell_to_world(QuietHouse.CELLS.philippa)
	farm._walkers().in_area[who] = {"area": QuietHouse.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0]}

func _arrive(farm: Node, who: String) -> void:
	farm.player_places[who] = [ZONE, 0]
	farm.rover_zone = ZONE
	farm.rover_transforms[farm.TUNNEL_ROVER] = farm.TUNNEL_START
	var at := Q.stop(farm.world_seed) + Vector3.BACK * 2
	farm._walkers().in_area.erase(who)
	farm._walkers().in_zone[who] = {"zone": ZONE, "depth": 0, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}

func _start(farm: Node, who: String) -> bool:
	_offer(farm, who)
	if not farm.side_step(ID, "talk").ok:
		return false
	_arrive(farm, who)
	return true

func test_each_delivery() -> String:
	for pick: String in ["read", "sealed", "weekly"]:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			if not _start(farm, who):
				return "Could not ask Philippa."
			var before := [farm.credits, farm.lab_xp + 80, QuestEngine.points_of(farm, who) + 1]
			for value: float in RIGHT:
				if not farm.side_answer(ID, value).ok:
					return "Stuck at " + farm.side_state[ID].stage
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != pick or row.stage != "opened" or reply.line != Q.line("end_" + pick):
				return "Wrong ending for " + pick
			if not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, pick).ok or GameClock.elapsed_days != 5:
				return "Did not finish exactly once for free."
			return "" if before == [farm.credits, farm.lab_xp, QuestEngine.points_of(farm, who)] else "Wrong payout.")
		if why != "":
			return why
	return ""

func test_every_miss_and_retry() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _start(farm, who):
			return "Could not start."
		for i: int in RIGHT.size():
			for miss: float in MISSES[i]:
				GameClock.elapsed_days = 5.0
				for attempt: int in 2:
					var reply: Dictionary = farm.side_answer(ID, miss)
					var row: Dictionary = farm.side_state[ID]
					if reply.ok or row.stage != Q.STAGES[i] or reply.line != Q.line(MISSES[i][miss]) or reply.line not in Q.card(row).lines:
						return "Missing explanation for %s at %s." % [miss, row.stage]
					if not is_equal_approx(GameClock.elapsed_days - 5, SideCase.WRONG_DAYS):
						return "Wrong cost for a repeated guess."
			if not farm.side_answer(ID, RIGHT[i]).ok or farm.side_state[ID].found != 0:
				return "Could not correct " + Q.STAGES[i]
		return "")

func test_save_with_a_hint_and_old_save() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _start(farm, who) or not farm.side_answer(ID, 5).ok or farm.side_answer(ID, 2).ok:
			return "Could not check the log."
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var copy := Solo.State.new()
		copy._set_up_farm(431)
		copy.walkers_node = farm.walkers_node
		var why := copy.farm_from_dict(saved.duplicate(true))
		if why == "":
			_arrive(copy, who)
			if copy.side_state[ID] != farm.side_state[ID] or not copy.side_answer(ID, 3).ok:
				why = "Could not resume at the storm."
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		if why == "":
			why = copy.farm_from_dict(saved)
			if why == "" and copy.side_state.get(ID) != SideCase.EMPTY:
				why = "An old save needs a clean row."
		copy.free()
		return why)

func test_wrong_stop_and_stale_answers() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		var walkers: Node = farm._walkers()
		walkers.in_area[who].pose[0] += 12
		if farm.side_step(ID, "talk").ok:
			return "Spoke to Philippa across the room."
		walkers.in_area[who].pose[0] -= 12
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 14)
		if farm.side_step(ID, "talk").ok:
			return "Interrupted the sisters in the garden."
		GameClock.elapsed_days = 5.0
		if not farm.side_step(ID, "talk").ok:
			return "The lounge needs Philippa."
		_arrive(farm, who)
		farm.player_places[who] = [ZONE, 1]
		if farm.side_answer(ID, 5).ok:
			return "Read the core below the hub."
		farm.player_places[who] = [ZONE, 0]
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Q.stop(farm.world_seed) + Vector3.BACK * 2)
		walkers.in_zone[who].pose[0] += 12
		if farm.side_answer(ID, 5).ok:
			return "Answered from a parked rover."
		walkers.in_zone.erase(who)
		if not farm.side_answer(ID, 5).ok or farm.side_answer(ID, 5).ok or farm.side_choose(ID, "read").ok:
			return "Wrong stage in the rover."
		return "" if GameClock.elapsed_days == 5 else "Charged for a stale answer.")

func test_guest_from_lounge_to_delivery() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		_offer(farm, who)
		if not net._ask(guest, &"side_step", [ID, "talk"]).ok or farm.side_state[ID].stage != "asked":
			return "The guest couldn't ask."
		_arrive(farm, who)
		for i: int in Q.STAGES.size() - 1:
			var act := &"side_answer" if i < RIGHT.size() else &"side_choose"
			var args := [ID, RIGHT[i] if i < RIGHT.size() else "weekly"]
			for away: String in ["home", "transit", "camp"]:
				var previous: Dictionary = farm.side_state[ID].duplicate()
				match away:
					"home": farm.player_places[who] = [ZonePresence.FARM, 0]
					"transit": farm._in_transit[who] = 1
					"camp":
						farm._campers[who] = true
						farm._beds().in_bed.append(who)
				var refused: Variant = net._ask(guest, act, args)
				var woke: bool = away == "camp" and not farm.is_camping(who)
				farm._campers.erase(who)
				farm._beds().in_bed.erase(who)
				farm._in_transit.erase(who)
				farm.player_places[who] = [ZONE, 0]
				if woke or not refused is Dictionary or refused.ok or farm.side_state[ID] != previous:
					return "Guest could answer from %s: %s at %s" % [away, refused, farm.side_state[ID]]
			var reply: Variant = net._ask(guest, act, args)
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row.stage != Q.STAGES[i + 1] or row.by != who:
				return "Guest stopped at %s with %s." % [row.stage, reply]
			if (row.value if i < RIGHT.size() else row.pick) != args[1]:
				return "Host recorded another answer."
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "Guest missed " + row.stage
		return "" if QuestEngine.is_done(guest.commands.state, ID) else "Guest didn't finish.")

func test_all_surface_layouts() -> String:
	var held: int = GameState.world_seed
	var seen := {}
	var why := ""
	for world: int in range(60):
		var plan := ZoneDepth.hub_variant(ZONE, world)
		if seen.has(plan):
			continue
		seen[plan] = true
		GameState.world_seed = world
		var grid := PolarDepth.hub_grid()
		var at := Q.stop(world)
		if PolarDepth.centre_cell() not in ZoneDepth.reachable(grid, ZoneDepth.START_CELL) or not GameState.within_reach(at, PolarDepth.centre_position()):
			why = "The rack isn't in reach."
		for other: Vector3 in [PolarDepth.hatch_position(), PolarDepth.sign_position(), PolarCrawl.hub_position(),
				Camp.position(ZONE), FlagRopeQuest.post(), GameState.TUNNEL_EXIT, GameState.TUNNEL_START.origin]:
			if at.distance_to(other) <= 2 * ZoneDepth.REACH_M:
				why = "Prompts overlap in layout %d." % plan
		var prop := preload("res://scripts/world/winter_core.gd").new()
		prop._ready()
		var box := AABB()
		for part: MeshInstance3D in prop.get_children():
			box = box.merge(part.transform * part.get_aabb())
		box.position += at
		for corner: int in 8:
			var foot := box.get_endpoint(corner) * Vector3(1, 0, 1)
			if not TunnelRock.holds_in(grid, foot) or foot.z >= 8:
				why = "Display off the floor or in the drive in layout %d." % plan
		var rope := PolarHub.Rope.new()
		rope._build("pocket")
		for pose: Transform3D in rope._poses:
			if box.grow(0.4).has_point(pose.origin):
				why = "The bag touches Nana's rope in layout %d." % plan
		rope.free()
		prop.free()
	GameState.world_seed = held
	return why if seen.size() == PolarDepth.HUB_PLANS.size() else "Missed a layout."

func test_flat_rover_keeps_the_tow() -> String:
	var saved := SaveGame.snapshot()
	Solo.Offers._before_winter(GameState)
	GameState.side_quests()
	GameState.side_state[ID].stage = "asked"
	GameState.rover_zone = ZONE
	var hub := PolarHub.new()
	hub._rover = RoverController.new()
	hub._rover.rover_id = GameState.TUNNEL_ROVER
	hub._rover._zone = ZONE
	hub._rover.position = Q.stop(GameState.world_seed) + Vector3.BACK * 2
	hub._exit_pad = ParkingPad.new()
	var ok: bool = hub._polar_near().get("kind") == ID
	GameState.rover_fuel[GameState.TUNNEL_ROVER] = 0.0
	hub._hub_near = hub._polar_near()
	ok = ok and hub._hub_near.is_empty() and hub.verb_target().get("verb") == hub._tow_verb()
	hub._exit_pad.free()
	hub._rover.free()
	hub.free()
	var restore := SaveGame.restore(saved)
	return restore if ok else "The driver needs the ice prompt, then the tow."

func test_philippas_other_page_and_the_lounge_key() -> String:
	var rooms := preload("res://tests/test_winter_garden.gd").new()
	var saved := SaveGame.snapshot()
	var why: String = await rooms.held(func() -> String:
		GameClock.elapsed_days = 5.0
		_offer(GameState, GameState.local_player_id)
		var scene := rooms.yard._scene(QuietHouse.ID, QuietHouse.CELLS.philippa)
		CoopWalkers.area_moved(QuietHouse.ID, scene.walker.position, 0, 0)
		scene.use_nearest()
		var page := scene.get_child(-1) as SideCardUI
		if page == null or page.quest != ID:
			scene.free()
			return "Philippa didn't offer the letter."
		page._stops[-1].pressed.emit()
		for i: int in 3:
			await scene.get_tree().process_frame
		var chat := scene.get_tree().get_first_node_in_group(QuietUI.GROUP) as QuietUI
		scene.use_nearest()
		if chat == null or chat.station != "philippa" or scene.get_child(-1) is SideCardUI:
			scene.free()
			return "The usual conversation must stay available on its own."
		chat.free()
		scene.use_nearest()
		page = scene.get_child(-1) as SideCardUI
		var ok := page != null and page.quest == ID
		if ok:
			page._shell.note.text = "Please wait."
			GameState.side_state[FlagRopeQuest.ID].stage = "asked"
			GameState.side_changed.emit()
			ok = page._shell.note.text == "Please wait."
			page._hold_until = 0
			page._stops[2].pressed.emit()
			ok = ok and GameState.side_state[ID].stage == "asked" and page._stops.size() == 3
		scene.free()
		return "" if ok else "The offer or message was lost.")
	return SaveGame.restore(saved) + why
