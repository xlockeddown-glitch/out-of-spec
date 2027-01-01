extends RefCounted

const Q := preload("res://scripts/quest/pea_lamp_quest.gd")
const Peas := preload("res://tests/test_geralds_thirty.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Art := preload("res://tests/test_frostline_art.gd")
const ID := Q.ID
const HOST := GameState.HOST_PLAYER_ID
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_two_meters_and_daily_light() -> String:
	var d := Q.tune()
	if [d.white_lux, d.pink_lux, d.white_umol, d.pink_umol, d.daily_mol, d.slip_h] != [14000.0, 6000.0, 200.0, 400.0, 18.0, 0.3]:
		return "Check the lamps, daily amount and tolerance."
	for rate: float in [d.pink_umol, d.white_umol]:
		var per_hour := rate * 60 * 60 / 1000000
		var total: float = d.daily_mol / per_hour
		if Q.hourly(rate) != per_hour or Q.hours(rate) != total or total != (12.5 if rate == d.pink_umol else 25.0):
			return "Wrong hours for " + str(rate)
		if SP811.number(per_hour) not in Q.line("rate" if rate == d.pink_umol else "day"):
			return "The hourly rate wasn't printed."
	return ""

func _offer(farm: Node) -> void:
	Offers._before_lamp(farm)
	farm.side_quests()

func _base(farm: Node, who: String = HOST, at: Vector3 = Q.stop()) -> void:
	farm.player_places[who] = [Q.ZONE, 0]
	farm._walkers().on_moon[who] = {"moon": Q.ZONE, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}

func _start(farm: Node, count: int = 4) -> bool:
	_offer(farm)
	Peas.stand(farm._walkers(), HOST, "posy")
	if not farm.side_step(ID, "talk").ok or farm.side_read(ID, 0).ok:
		return false
	_base(farm, HOST, FrostlineClock.AT)
	if farm.side_read(ID, 0).ok:
		return false
	_base(farm)
	if farm.side_read(ID, 2).ok:
		return false
	for i: int in count:
		if not farm.side_read(ID, i).ok or farm.side_state[ID].stage != ["asked", "pots", "seen", "leaf"][i]:
			return false
		if i == 1 and (farm.side_read(ID, 2).ok or not farm.side_answer(ID, Q.PINK).ok or farm.side_state[ID].found != 3):
			return false
	return true

func test_both_gates_without_olympus() -> String:
	return Peas.Hill.First.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		Offers._before_gerald(farm)
		farm.zones_unlocked.erase(OlympusDepth.ZONE)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered without the expedition permit."
		farm.lab_gates_kept.append("expedition_permit")
		var done: Dictionary = farm.quest_state[PeasQuest.ID].duplicate(true)
		var sown: Dictionary = farm.side_state[PeasQuest.ID]
		farm.quest_state[PeasQuest.ID].done = -1
		farm.quest_state[PeasQuest.ID].steps_done.clear()
		farm.side_state[PeasQuest.ID] = SideCase.EMPTY.duplicate()
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before Gerald's Thirty."
		farm.quest_state[PeasQuest.ID] = done
		farm.side_state[PeasQuest.ID] = sown
		farm.side_quests()
		return "" if Q.offered(farm) and not farm.quest_state.has(GeraldQuest.ID) else "Needs Olympus.")

func test_all_names_and_tolerance_edges() -> String:
	for i: int in 3:
		var why := Peas.Hill.First.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
			var pick: String = ["dot", "clover", "sunday"][i]
			if not _start(farm) or not farm.side_answer(ID, Q.EYES).ok or farm.side_answer(ID, Q.EYES).ok:
				return "Check the meters and the late radio answer."
			var before := [farm.credits, farm.lab_xp, farm.quest_point_total(HOST), GameClock.elapsed_days]
			if not farm.side_answer(ID, 12.2 + i * 0.3).ok or farm.side_choose(ID, pick).ok or not farm.side_step(ID, "open").ok:
				return "Check the timer for " + pick
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != pick or row.stage != "lit" or reply.line != Q.line("end_" + pick) \
					or reply.line not in Q.card(row).lines or Q.line(pick) not in reply.line or not QuestEngine.is_done(farm, ID):
				return "Wrong label for " + pick
			if farm.side_choose(ID, pick).ok or [farm.credits, farm.lab_xp - 80, farm.quest_point_total(HOST) - 1, GameClock.elapsed_days] != before:
				return "Wrong pay for " + pick
			return "")
		if why != "":
			return why
	return ""

func test_which_pea_grew() -> String:
	return Peas.Hill.First.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		if not _start(farm, 1) or farm.side_answer(ID, Q.PINK).ok or not farm.side_read(ID, 1).ok:
			return "Compared the peas before the readings."
		if farm.side_answer(ID, Q.EYES).ok or farm.side_answer(ID, Q.WHITE).ok:
			return "The pale pea passed."
		var row: Dictionary = farm.side_state[ID]
		if Q.line("leaves") not in Q.card(row).lines or farm.side_state[ID].stage != "pots":
			return "No help with the leaves."
		var why: String = farm.farm_from_dict(Offers.new()._saved(farm))
		_base(farm)
		if why != "" or not farm.side_answer(ID, Q.PINK).ok or farm.side_state[ID].found != 3 or farm.side_state[ID].stage != "seen":
			return "Stuck at the peas. " + why
		return "" if farm.side_read(ID, 2).ok else "The plant meter was refused.")

func test_wrong_answers() -> String:
	return Peas.Hill.First.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		if not _start(farm):
			return "Could not reach the questions."
		for group: Array in [["leaf", Q.EYES, {Q.DISTANCE: "distance", Q.HEAT: "heat"}],
				["why", 12.5, {25.0: "white_time", 12.19: "divide", 12.81: "divide"}]]:
			for guess: float in group[2]:
				var time := GameClock.elapsed_days
				var answer: Dictionary = farm.side_answer(ID, guess)
				var row: Dictionary = farm.side_state[ID]
				if row.stage != group[0] or answer.ok or answer.line != Q.line(group[2][guess]) or answer.line not in Q.card(row).lines:
					return "Wrong hint for %s: %s" % [guess, answer]
				if farm.side_answer(ID, guess).ok or absf(GameClock.elapsed_days - time - SideCase.WRONG_DAYS) > 1e-9:
					return "Check the time charged for a repeated answer."
			if not farm.side_answer(ID, group[1]).ok:
				return "Stuck after a miss."
		return "")

func test_save_mid_reading_and_old_book() -> String:
	return Peas.Hill.First.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		if not _start(farm, 3):
			return "Could not take three readings."
		var saved := Offers.new()._saved(farm)
		var why: String = farm.farm_from_dict(saved.duplicate(true))
		_base(farm)
		if why != "" or farm.side_state[ID].found != 7 or not farm.side_read(ID, 3).ok or farm.side_state[ID].stage != "leaf":
			return "Lost the readings. " + why
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		why = farm.farm_from_dict(saved)
		farm.update_quests_on_load()
		return why if farm.side_state[ID] == SideCase.EMPTY and Q.offered(farm) else "Old save missed the offer. " + why)

func test_guest_from_posy_to_label() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		var who: String = net._id(guest)
		net._walk(who, GroundfallCamp.stand_at("posy"))
		for job: Array in [[&"side_step", "talk", "asked"], [&"side_read", 1, "asked"], [&"side_read", 0, "pots"], [&"side_answer", Q.PINK, "seen"],
				[&"side_read", 3, "seen"], [&"side_read", 2, "leaf"], [&"side_answer", Q.EYES, "why"],
				[&"side_answer", 12.5, "hours"], [&"side_step", "open", "hours"], [&"side_choose", "dot", "lit"]]:
			var args := [ID, job[1]]
			var before: Dictionary = farm.side_state[ID].duplicate()
			if before.stage != "":
				_base(farm, who)
				farm.player_places[who] = [ZonePresence.FARM, 0]
				var home: Variant = net._ask(guest, job[0], args)
				_base(farm, who)
				farm._in_transit[who] = 1
				var transit: Variant = net._ask(guest, job[0], args)
				farm._in_transit.erase(who)
				farm._campers[who] = true
				farm._beds().in_bed.append(who)
				var camp: Dictionary = farm.call(job[0], ID, job[1], who)
				farm._beds().in_bed.erase(who)
				farm._campers.erase(who)
				if not home is Dictionary or home.ok or not transit is Dictionary or transit.ok or camp.ok or farm.side_state[ID] != before:
					return "Remote answer at %s: %s" % [job, [home, transit, camp]]
			var reply: Variant = net._ask(guest, job[0], args)
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row == before or row.by != who or row.stage != job[2] \
					or (job[0] == &"side_answer" and row.value != job[1]):
				return "Host missed %s: %s" % [job, reply]
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "Guest missed " + job[2]
		return "" if QuestEngine.is_done(farm, ID) and farm.side_state[ID].pick == "dot" else "Missing label.")

func test_posy_offers_both_in_either_order() -> String:
	for first: String in [ID, GeraldQuest.ID]:
		var why := await Peas.Hill.Ground.new()._on_the_farm(_talk.bind(first), _offer.bind(GameState))
		if why != "":
			return why
	return ""

func _talk(world: RefCounted, farm: Node, first: String) -> String:
	await world._stand(GroundfallCamp.stand_at("posy"))
	var keys := Peas.Keys.new()
	keys.root = world._tree().root
	for quest: String in [first, GeraldQuest.ID if first == ID else ID]:
		keys._press(KEY_E)
		await world._frames()
		var talk := world._tree().get_first_node_in_group(GroundfallUI.GROUP) as GroundfallUI
		if not talk or not talk.button_for("posy"):
			return "No daily talk at Posy."
		talk.button_for("dov").pressed.emit()
		var other: String = talk._said.text
		talk.button_for("posy").pressed.emit()
		if talk._said.text in ["", other]:
			return "Posy's daily words did not show."
		var tight := await _check_fit(world, talk) if quest == first else ""
		if tight != "":
			return tight
		if not talk.button_for(quest) or (quest == first and not talk.button_for(ID if first == GeraldQuest.ID else GeraldQuest.ID)):
			return "Missing choice at camp."
		talk.button_for(quest).pressed.emit()
		await world._frames(4)
		var page := Peas.Hill._card(farm)
		if not page or page.quest != quest or not RoverController.input_blocked:
			return "Missing offer for " + quest
		page._shell.note.text = "Keep this message."
		GameState.side_changed.emit()
		if page._shell.note.text == "":
			return "Other news erased the message."
		page._hold_until = 0
		page._stops.back().pressed.emit()
		await world._frames()
		if GameState.side_state[quest].stage != "asked" or page._actions.get_child_count() != 0:
			return "Could not accept " + quest
		keys._press(KEY_ESCAPE)
		await world._frames()
		if RoverController.input_blocked:
			return "Camp stayed blocked."
	return ""

## One offer and two, on a computer and on a phone.
func _check_fit(world: RefCounted, talk: GroundfallUI) -> String:
	var root: Window = world._tree().root
	var was := root.size
	var why := ""
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = size
		for alone: bool in [false, true]:
			await world._frames(3)
			talk._refresh()
			if alone:
				talk._buttons[GeraldQuest.ID].visible = false
			talk._fit()
			await world._frames(3)
			var shown := talk.get_viewport().get_visible_rect()
			if not shown.encloses(talk._panel.get_global_rect()):
				why = "The camp page left the screen at %s." % size
			for key: String in ["posy", ID] if alone else ["posy", ID, GeraldQuest.ID]:
				var box: Rect2 = talk._buttons[key].get_global_rect()
				if box.size.y * root.get_screen_transform().get_scale().y < 48.0 or box.end.x > talk._panel.get_global_rect().end.x:
					why = "%s is too small or cut off at %s." % [key, size]
	root.size = was
	talk._refresh()
	talk._fit()
	await world._frames(3)
	return why

func test_stand_on_the_walked_deck() -> String:
	return Art.Look.with_fresh_models(func() -> String:
		var scene := Art.new()
		var hub := scene._open(Art.FROSTLINE) as MoonHub
		var saved: Dictionary = GameState.side_state[ID]
		GameState.side_state[ID] = SideCase.EMPTY.merged({"stage": "asked"}, true)
		GameState.side_changed.emit()
		var why := _check_walk(hub)
		GameState.side_state[ID] = saved
		scene._drop(hub)
		return why) as String

func _check_walk(hub: MoonHub) -> String:
	# Every seed has this same walking deck. Reserve the planned ice map flag too.
	var at := Q.stop()
	var stand := hub.get_node("PlantLamps") as Node3D
	if MoonPlans.has_plans(Q.ZONE) or stand.position != at or not stand.find_children("*", "CollisionObject3D", true, false).is_empty():
		return "Check deck layouts and solids."
	var spots := hub._spots().values() + [Camp.position(Q.ZONE), MoonHub.SHELTER_AT, SuitPatches.AT,
		FrostlineClock.AT, GlowQuest.AT, Vector3(11, 0, 14.6)]
	for click: Clickable in hub.find_children("*", "Clickable", true, false):
		# A bubble is somewhere else every day; test_ice_bubbles.gd keeps it out of this one's own reach.
		# Whoever is out today is checked below, with their own shorter reach.
		if click != hub.pea_click and click != hub.chance_person.click and not click.name.begins_with("LumpClick"):
			spots.append(hub.to_local(click.global_position))
	var reach: float = Q.tune().reach_m
	for cell: Vector2 in FarTalks.cells(Q.ZONE):
		if at.distance_to(Vector3(cell.x, 0, cell.y)) <= WalkArea.REACH_M + reach:
			return "Shared prompt with whoever stands at " + str(cell)
	for rock: Vector3 in Art.ROCKS:
		if at.distance_to(Vector3(rock.x, 0, rock.z)) < reach + rock.y * 0.5:
			return "Rock by the pot."
	for goal: Vector3 in spots:
		goal.y = 0
		# The shelf of finds has its own, shorter reach.
		var theirs: float = DriftField.RACK_REACH_M if goal == MoonHub.SHELF_AT else PhobosHub.REACH_M
		if at.distance_to(goal) <= theirs + reach:
			return "Shared prompt with " + str(goal)
		for start: Vector3 in [BeltHub.DOCK_ARRIVE_AT, BeltHub.BELT_SPOTS.Hatch + PhobosHub.HATCH_ARRIVE_OFFSET]:
			if at.distance_to(Geometry3D.get_closest_point_to_segment(at, start, goal)) <= reach + ZoneTrailsOpen.BODY_M:
				return "Blocked walk to " + str(goal)
	hub.walker.position = at
	if hub._nearby_pick() != hub.pea_click:
		return "Missing lamp prompt."
	hub.pea_click.activate()
	var page := hub.get_child(-1) as SideCardUI
	if not page or page.quest != ID or page._shown[1] != &"side_read":
		return "No meter at the stand."
	page.free()
	var row: Dictionary = GameState.side_state[ID]
	row.merge({"stage": "lit", "pick": "clover", "wait_until": GameClock.get_day_index()}, true)
	GameState.side_changed.emit()
	var pale: Mesh = stand.plant.mesh
	var was: float = GameClock.elapsed_days
	# A guest only sees the host's time move.
	GameClock.elapsed_days = was + 1.0
	GameClock.guest_time_shown.emit()
	var for_guest: Mesh = stand.plant.mesh
	GameClock.elapsed_days = was
	stand.refresh()
	if for_guest == pale or stand.plant.mesh != pale:
		return "The pea did not grow for a guest."
	GameClock.advance(1.0)
	var grown: Mesh = stand.plant.mesh
	GameClock.elapsed_days = was
	if stand.tag.text != "Clover" or not stand.pot.visible or not stand.other.visible or stand._pools[0].light_color != stand.get_script().PINK or grown != for_guest:
		return "Lost the label, pink lamp or new growth."
	return ""
