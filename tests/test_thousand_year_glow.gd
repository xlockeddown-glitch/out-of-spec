extends RefCounted

const G := preload("res://scripts/quest/glow_quest.gd")
const ID := G.ID
const HOST := GameState.HOST_PLAYER_ID
const Offers := preload("res://tests/test_load_offers.gd")
const Town := preload("res://tests/test_twelve_hundred_tall.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Art := preload("res://tests/test_frostline_art.gd")
const Phone := preload("res://tests/test_phone_readable.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_numbers_from_the_tube_and_cap() -> String:
	var d := G.tune()
	var now: float = d.lit_lux - d.cap_lux
	var light: float = d.new_lux
	var past := 0
	var future := 0
	while light > now:
		light *= 0.5
		past += 1
	while light > d.min_lux:
		light *= 0.5
		future += 1
	var half: float = d.age_years / past
	if now != 160 or light != 10 or past != 2 or future != 4 or half != 12.3 or d.lit_lux != 180 \
			or G.brightness() != now or not is_equal_approx(G.half_years(), half) or not is_equal_approx(G.years_left(), half * future):
		return "The readings must give two halvings so far and four to go."
	return ""

func _solo(body: Callable) -> String:
	return Offers.new()._with(func() -> String:
		var farm := Offers.new()._farm()
		farm.walkers_node = Walkers.new()
		Offers._before_glow(farm)
		farm.side_quests()
		Town.stand(farm, HOST, HullabalooHub.FIZZ_AT)
		var why: Variant = body.call(farm)
		farm.walkers_node.free()
		farm.free()
		return why if why is String else "Run stopped early.")

func _base(farm: Node, who: String, at: Vector3 = G.AT) -> void:
	farm.player_places[who] = [G.ZONE, 0]
	farm._walkers().on_moon[who] = {"moon": G.ZONE, "pose": [at.x, at.y, at.z, 0.0, 0.0]}

func _read(farm: Node) -> bool:
	if not farm.side_step(ID, "talk").ok:
		return false
	_base(farm, HOST)
	for i: int in 3:
		if not farm.side_read(ID, i).ok or farm.side_state[ID].found != (2 << i) - 1:
			return false
	return farm.side_state[ID].stage == "read"

func test_both_gates() -> String:
	return _solo(func(farm: Node) -> String:
		farm.quest_state.erase(ID)
		farm.lab_gates_kept.erase("expedition_permit")
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the permit."
		farm.lab_gates_kept.append("expedition_permit")
		farm.quest_state.erase(FizzSurvey.ID)
		farm.side_state[FizzSurvey.ID] = SideCase.EMPTY.duplicate()
		farm.side_quests()
		return "Offered before the survey." if farm.quest_state.has(ID) else "")

func test_three_boxes_pay_once() -> String:
	for i: int in G.PICKS.size():
		var why := _solo(func(farm: Node) -> String:
			var pick := G.PICKS[i]
			var xp: int = farm.lab_xp
			var credits: int = farm.credits
			if not _read(farm) or not farm.side_answer(ID, 160.0).ok or not farm.side_answer(ID, 12.1 + i * 0.2).ok \
					or not farm.side_answer(ID, 48.2 + i).ok:
				return "Stopped before " + pick
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.stage != "boxed" or row.pick != pick or reply.line != G.words("end_" + pick) \
					or G.card(row, true).lines != [G.words(pick), reply.line] or farm.side_choose(ID, pick).ok:
				return "Wrong ending for " + pick
			if not QuestEngine.is_done(farm, ID) or farm.lab_xp != xp + 80 or farm.credits != credits \
					or farm.quest_points.get(HOST, {}).get(ID) != 1 or GameClock.elapsed_days != 5.0:
				return "Wrong reward for " + pick
			return "")
		if why != "":
			return why
	return ""

func test_misses_and_repeat_cost() -> String:
	return _solo(func(farm: Node) -> String:
		if not _read(farm):
			return "Missing readings."
		for question: Array in [[160.0, {180.0: "total", 161.0: "subtract"}],
				[12.3, {24.6: "age", 12.51: "divide"}], [49.2, {48.19: "count", 50.21: "count"}]]:
			for miss: float in question[1]:
				var before := GameClock.elapsed_days
				var hint := G.words(question[1][miss])
				var reply: Dictionary = farm.side_answer(ID, miss)
				if reply.ok or reply.line != hint or not G.card(farm.side_state[ID], true).lines.has(hint) \
						or farm.side_answer(ID, miss).ok or not is_equal_approx(GameClock.elapsed_days - before, SideCase.WRONG_DAYS):
					return "Wrong hint or cost for " + str(miss)
			if not farm.side_answer(ID, question[0]).ok:
				return "Could not correct the answer."
		return "")

func test_place_and_order() -> String:
	return _solo(func(farm: Node) -> String:
		Town.stand(farm, HOST, HullabalooHub.ARRIVE_FLAT)
		if farm.side_step(ID, "talk").ok:
			return "Spoke from across town."
		Town.stand(farm, HOST, HullabalooHub.FIZZ_AT)
		if not farm.side_step(ID, "talk").ok or farm.side_read(ID, 0).ok:
			return "Read from Ta-Dah."
		_base(farm, HOST, FrostlineClock.AT)
		if farm.side_read(ID, 0).ok:
			return "Read at the clock."
		_base(farm, HOST)
		farm.player_places[HOST] = [G.ZONE, 1]
		if farm.side_read(ID, 0).ok:
			return "Read below deck."
		_base(farm, HOST)
		if farm.side_read(ID, 1).ok or not farm.side_read(ID, 0).ok or farm.side_read(ID, 2).ok \
				or farm.side_answer(ID, 160.0).ok or GameClock.elapsed_days != 5.0:
			return "Skipped a reading."
		return "")

func test_two_players_at_once() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_glow(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		farm.side_state[ID].merge({"stage": "asked", "by": HOST}, true)
		_base(farm, HOST)
		_base(farm, who)
		for i: int in 3:
			if not farm.side_read(ID, i).ok:
				return "The host could not take reading %d." % i
			if not net._see([guest]):
				return "The guest did not receive reading %d." % i
			var again: Variant = net._ask(guest, &"side_read", [ID, i])
			if not again is Dictionary or not again.ok or farm.side_state[ID].found != (2 << i) - 1:
				return "A friend's second press of reading %d was refused: %s" % [i, again]
		var shown: String = SideCase.stage_of(guest.commands.state, ID)
		if shown != "read":
			return "The guest did not see the first question."
		var days: float = GameClock.elapsed_days
		if not farm.side_answer(ID, 160.0).ok:
			return "The host could not answer."
		# The special reply lasts one second of wall time. Hold it open however slow the link is.
		G._last_ms = Time.get_ticks_msec() + 60000
		var together: Variant = net._ask(guest, &"side_answer", [ID, 160.0])
		if not together is Dictionary or together.ok or together.line != G.line("together") or GameClock.elapsed_days != days \
				or farm.side_state[ID].stage != "clean" or farm.side_state[ID].found & G.HINT:
			return "A late copy of the right answer cost an hour: %s" % [together]
		# After that window, a packet from the first page must still leave the next one alone.
		G._last_ms = Time.get_ticks_msec() - 1000
		var late: Variant = net._ask(guest, &"side_answer", [ID, 160.0, shown])
		if not late is Dictionary or late.ok or late.line != SideCase.words("moved_on") or GameClock.elapsed_days != days \
				or farm.side_state[ID].stage != "clean" or farm.side_state[ID].found & G.HINT:
			return "A stale answer from the first page touched the next one: %s" % [late]
		if not net._see([guest]):
			return "The guest did not receive the next question."
		var next: Variant = net._ask(guest, &"side_answer", [ID, 12.3])
		return "" if next is Dictionary and next.ok else "The friend could not answer next: %s" % [next])

func test_bars_only_on_the_last_sum_and_pages_fit() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var kept: Array = [root.size, root.content_scale_size, GameState.side_state[ID]]
	var why := ""
	for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = dim
		root.content_scale_size = GameSettings.units_for(dim)
		for stage: Array in [["read", 161.0], ["clean", 20.0], ["halved", 12.0]]:
			GameState.side_state[ID] = SideCase.EMPTY.merged({"stage": stage[0], "found": G.READINGS | G.HINT, "value": stage[1]}, true)
			var yard := Node.new()
			root.add_child(yard)
			G.open(yard, true)
			var page := yard.get_child(-1) as SideCardUI
			why = "No page." if page == null else await Phone._until_the_phone_looks([page])
			if why == "":
				why = _page_problem(page, stage[0] == "halved")
			yard.free()
			if why != "":
				why = "%s at %s: %s" % [stage[0], dim, why]
				break
		if why != "":
			break
	root.size = kept[0]
	root.content_scale_size = kept[1]
	GameState.side_state[ID] = kept[2]
	return why

func _page_problem(page: SideCardUI, bars: bool) -> String:
	if (page._actions.get_child(0) is G.Bars) != bars:
		return "The bars are on the wrong page."
	var root := page.get_tree().root
	var units := root.get_visible_rect().size
	var scale := minf(root.size.x / units.x, root.size.y / units.y)
	var screen := root.get_visible_rect().grow(0.5)
	if not screen.encloses(page._shell.panel.get_global_rect()):
		return "The page is larger than the window: panel %s, window %s, screen %s, note '%s'." % [page._shell.panel.get_global_rect(), root.size, units, page._shell.note.text]
	for stop: Control in page._stops:
		if stop.size.x * scale < 47.9 or stop.size.y * scale < 47.9:
			return "'%s' is under 48 px: %s" % [stop.text, stop.size * scale]
		if page._scroll.is_ancestor_of(stop) and not page._scroll.get_global_rect().grow(0.5).encloses(stop.get_global_rect()):
			return "'%s' needs scrolling." % stop.text
	return ""

func test_resume_and_old_save() -> String:
	return _solo(func(farm: Node) -> String:
		if not _read(farm) or not farm.side_answer(ID, 160.0).ok:
			return "No reading to save."
		var saved := Offers.new()._saved(farm)
		var copy := Offers.new()._farm()
		copy.walkers_node = Walkers.new()
		var why: String = copy.farm_from_dict(saved.duplicate(true))
		if why == "":
			_base(copy, HOST)
			if copy.side_state[ID] != farm.side_state[ID] or not copy.side_answer(ID, 12.3).ok:
				why = "Lost the reading."
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		if why == "":
			why = copy.farm_from_dict(saved)
			if why == "" and copy.side_state.get(ID) != SideCase.EMPTY:
				why = "Old save did not get an empty row."
		copy.walkers_node.free()
		copy.free()
		return why)

func test_guest_at_every_step() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_glow(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		Town.stand(farm, who, TownRounds.pose("fizz", GameClock.elapsed_days).at)
		for task: Array in [[&"side_step", "talk", "asked"], [&"side_read", 0, "asked"], [&"side_read", 1, "asked"],
				[&"side_read", 2, "read"], [&"side_answer", 160.0, "clean"], [&"side_answer", 12.3, "halved"],
				[&"side_answer", 49.2, "lasts"], [&"side_choose", "boots", "boxed"]]:
			if task[0] != &"side_step":
				_base(farm, who)
			var place: Array = farm.player_places[who]
			var before: Dictionary = farm.side_state[ID].duplicate()
			for away: String in ["home", "travel", "camp"]:
				match away:
					"home": farm.player_places[who] = [ZonePresence.FARM, 0]
					"travel": farm._in_transit[who] = place
					"camp":
						farm._campers[who] = true
						farm._beds().in_bed.append(who)
				var denied: Variant = farm.callv(task[0], [ID, task[1], who]) if away == "camp" \
					else net._ask(guest, task[0], [ID, task[1]])
				farm._beds().in_bed.erase(who)
				farm._campers.erase(who)
				farm._in_transit.erase(who)
				farm.player_places[who] = place
				if not denied is Dictionary or denied.ok or farm.side_state[ID] != before:
					return "Played during %s at %s." % [away, task]
			var reply: Variant = net._ask(guest, task[0], [ID, task[1]])
			var row: Dictionary = farm.side_state[ID]
			if not reply is Dictionary or not reply.ok or row.by != who or row.stage != task[2] or row == before:
				return "Guest failed at %s with %s." % [task, reply]
		net._host_sync.send_farm()
		var copy: Node = guest.commands.state
		return "" if net._both(func() -> bool: return copy.side_state[ID] == farm.side_state[ID] \
			and copy.side_state[ID].pick == "boots" and QuestEngine.is_done(copy, ID)) else "Guest missed the box.")

func test_fizz_in_town() -> String:
	return await Town.TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var rounds := preload("res://tests/test_town_rounds.gd").new()
		rounds._talk(hub, "fizz", 8.0)
		Offers._before_glow(GameState)
		GameState.side_quests()
		rounds._talk(hub, "fizz", 8.0)
		if rounds._close(hub) != "fizz" or hub.get_child(-1) is SideCardUI:
			return "The lamp page covered another conversation."
		var shows: Dictionary = GameState.hullabaloo_state.duplicate(true)
		var quests: Dictionary = GameState.quest_state.duplicate(true)
		GameState.quest_state[LoudCase.QUEST_ID] = {"steps_done": [], "done_by": []}
		GameState.hullabaloo_state[LoudCase.KEY] = {"stage": "lent"}
		rounds._talk(hub, "fizz", 15.5)
		if hub.get_child(-1) is SideCardUI or rounds._close(hub) != "fizz":
			return "The lamp page covered Fizz's words about BIG LOUD."
		GameState.hullabaloo_state = shows
		GameState.quest_state = quests
		rounds._talk(hub, "fizz", 15.5)
		var page := hub.get_child(-1) as SideCardUI
		if page == null or page.quest != ID:
			return "Daily words took the lamp offer."
		page._hold_until = 0
		page._stops.back().pressed.emit()
		if GameState.side_state[ID].stage != "asked":
			return "Fizz's own button did not start the quest."
		page._shell.note.text = "Still here."
		GameState.side_changed.emit()
		if page._shell.note.text != "Still here." or page._actions.get_child_count() != 0:
			return "Other news changed the page in town."
		page.free()
		rounds._talk(hub, "fizz", 8.0)
		return "" if rounds._close(hub) == "fizz" else "Fizz lost his ordinary talk.")

func test_lamps_leave_the_walks_clear() -> String:
	return Art.Look.with_fresh_models(func() -> String:
		var scene := Art.new()
		var hub := scene._open(Art.FROSTLINE) as MoonHub
		var why := _clearance(hub)
		scene._drop(hub)
		return why) as String

func _clearance(hub: MoonHub) -> String:
	# Outer Moons uses a single fixed deck for every seed.
	if MoonPlans.has_plans(G.ZONE):
		return "Check every new Frostline layout."
	var lamps := hub.get_node("PathLamps") as FrostlineLamps
	hub.walker.position = G.AT
	if not hub._near_lamps() or lamps.position != G.AT or not lamps.find_children("*", "CollisionObject3D", true, false).is_empty():
		return "The lamp stop moved or became solid."
	var saved: Dictionary = GameState.side_state[ID]
	GameState.side_state[ID] = SideCase.EMPTY.merged({"stage": "asked"}, true)
	hub.lamp_click.activate()
	var page := hub.get_child(-1) as SideCardUI
	var opened: bool = page != null and page.quest == ID and page._shown[1] == &"side_read"
	if page:
		page.free()
	for pick: String in G.PICKS:
		GameState.side_state[ID].merge({"stage": "boxed", "pick": pick}, true)
		GameState.side_changed.emit()
		opened = opened and lamps.writing.text == G.words(pick)
	GameState.side_state[ID] = saved
	if not opened:
		return "The lamp prompt or the printed line did not follow the book."
	var spots := hub._spots().values() + [Camp.position(G.ZONE), MoonHub.SHELTER_AT, SuitPatches.AT, FrostlineClock.AT]
	for area: Area3D in hub.find_children("*", "Area3D", true, false):
		# A bubble is somewhere else every day; test_ice_bubbles.gd keeps it out of this one's own reach.
		if area is Clickable and area != hub.lamp_click and not area.name.begins_with("LumpClick"):
			spots.append(hub.to_local(area.global_position))
	for goal: Vector3 in spots:
		goal.y = 0
		if G.AT.distance_to(goal) <= PhobosHub.REACH_M:
			return "Another prompt reaches the box from " + str(goal)
		for start: Vector3 in [BeltHub.DOCK_ARRIVE_AT, BeltHub.BELT_SPOTS.Hatch + PhobosHub.HATCH_ARRIVE_OFFSET]:
			for part: MeshInstance3D in lamps.get_children():
				var box := (lamps.transform * part.transform * part.get_aabb()).grow(ZoneTrailsOpen.BODY_M)
				if box.intersects_segment(start, goal) != null:
					return "%s blocks %s to %s." % [part.name, start, goal]
	return ""
