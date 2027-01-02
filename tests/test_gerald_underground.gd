extends RefCounted

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/gerald_quest.gd")
const Peas := preload("res://tests/test_geralds_thirty.gd")
const Pim := preload("res://tests/test_pims_big_tunnel.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const HOST := GameState.HOST_PLAYER_ID
const ID := Q.ID
var net := preload("res://tests/test_burrow_coop.gd").new()
const Hub := preload("res://tests/test_flag_rope_scene.gd")
const Which := preload("res://tests/test_which_winter.gd")

func test_dry_weight_and_water() -> String:
	var d := Q.tune()
	var lost: float = d.wet_g - d.dry_g
	var dry: float = d.dry_g - d.tin_g
	var pct := lost / dry * 100
	var add: float = d.pot_kg * 1000 * (d.target_pct / 100.0 - lost / dry)
	if [d.probe_pct, d.wet_g, d.dry_g, d.tin_g, d.target_pct, d.pot_kg] != [38.0, 162.0, 150.0, 50.0, 25.0, 2.0]:
		return "Check the probe, tin and pot."
	if pct != 12 or Q.percent() != pct or add != 260 or Q.water_g() != add:
		return "Divide by the dry soil alone."
	return "" if "dry soil" in Q.line("percent") and "volume" in Q.line("reading") else "Which percent?"

func _offer(farm: Node) -> void:
	Offers._before_gerald(farm)
	farm.side_quests()

func _arrive(farm: Node, who: String = HOST) -> void:
	var p := Q.stop()
	farm.rover_zone = Q.ZONE
	farm.player_places[who] = [Q.ZONE, 0]
	farm._walkers()._put_in_zone(who, Q.ZONE, 0, [p.x, 0.0, p.z, 0.0, 0.0])

func _start(farm: Node, count: int = 4) -> bool:
	_offer(farm)
	Peas.stand(farm._walkers(), HOST, "posy")
	if not farm.side_step(ID, "talk").ok:
		return false
	_arrive(farm)
	for i: int in count:
		if not farm.side_read(ID, i).ok or farm.side_state[ID].stage != ("weighed" if i == 3 else "asked"):
			return false
	return true

func test_both_gates() -> String:
	return Peas.Hill.First.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		Offers._before_gerald(farm)
		farm.zones_unlocked.erase(Q.ZONE)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before Olympus opened."
		farm.zones_unlocked.append(Q.ZONE)
		farm.quest_state[PeasQuest.ID].done = -1
		farm.quest_state[PeasQuest.ID].steps_done.clear()
		farm.side_state[PeasQuest.ID] = SideCase.EMPTY.duplicate()
		farm.side_quests()
		return "Offered before Gerald's Thirty." if farm.quest_state.has(ID) else "")

func test_all_names_and_tolerance_edges() -> String:
	for i: int in 3:
		var why := Peas.Hill.First.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
			var pick: String = ["geraldine", "second", "other"][i]
			if not _start(farm):
				return "Could not weigh the soil."
			var before := [farm.credits, farm.lab_xp, farm.quest_point_total(HOST), GameClock.elapsed_days]
			for answer: float in [11.5 + i * 0.5, Q.SALT]:
				if not farm.side_answer(ID, answer).ok:
					return "Rejected %s for %s." % [answer, pick]
			if farm.side_read(ID, Q.POUR).ok or farm.side_read(ID, Q.HOLD).ok or farm.side_answer(ID, 260.0).ok:
				return "Poured through the leaves, or held them with nobody to pour."
			if not farm.side_read(ID, Q.TIE).ok or not farm.side_read(ID, Q.POUR).ok or farm.side_state[ID].stage != "watered":
				return "Could not water the pot alone."
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != pick or row.stage != "named" or reply.line != Q.line("end_" + pick) \
					or reply.line not in Q.card(row).lines or Q.line(pick) not in reply.line or not QuestEngine.is_done(farm, ID):
				return "Missing ending for " + pick
			if farm.side_choose(ID, pick).ok or [farm.credits, farm.lab_xp - 80, farm.quest_point_total(HOST) - 1, GameClock.elapsed_days] != before:
				return "Wrong pay for " + pick
			return "")
		if why != "":
			return why
	return ""

func test_wrong_answers() -> String:
	return Peas.Hill.First.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		if not _start(farm):
			return "Could not reach the questions."
		for group: Array in [["weighed", 12, {8.0: "with_tin", 7.4: "wet_tin", 10.7: "wet_soil", 11.49: "loss", 12.51: "loss"}],
				["percent", Q.SALT, {Q.TIN: "no_tin", Q.STOVE: "no_stove"}]]:
			for guess: float in group[2]:
				var time := GameClock.elapsed_days
				var answer: Dictionary = farm.side_answer(ID, guess)
				var row: Dictionary = farm.side_state[ID]
				if row.stage != group[0] or answer.ok or answer.line != Q.line(group[2][guess]) or answer.line not in Q.card(row).lines:
					return "Missing hint for %s: %s" % [guess, answer]
				if farm.side_answer(ID, guess).ok or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
					return "Wrong time charge for %s." % guess
			if not farm.side_answer(ID, group[1]).ok or farm.side_state[ID].found != Q.ALL:
				return "Could not correct " + group[0]
		return "")

func test_the_pour_is_the_water_peas_need() -> String:
	var pour: Dictionary = Q.tune().pour
	return "" if (pour.from + pour.to) / 2.0 == Q.water_g() and SP811.integer(Q.water_g()) + " g" in Q.line("pot") else "The scale is wrong."

## Nobody can hold the leaves and pour at once, and the one who holds them has to stay.
func test_two_at_the_pot() -> String:
	var held := CoopSession.players.duplicate()
	CoopSession.players.append("pal")
	var why := Peas.Hill.First.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		if not _start(farm) or not farm.side_answer(ID, 12).ok or not farm.side_answer(ID, Q.SALT).ok:
			return "Could not reach the pot."
		if farm.side_read(ID, Q.HOLD).ok:
			return "The friend is not at the pot yet."
		_arrive(farm, "pal")
		if not farm.side_read(ID, Q.HOLD, "pal").ok or farm.side_read(ID, Q.POUR, "pal").ok:
			return "The friend needs both hands for the leaves."
		farm._walkers().in_zone["pal"].pose[0] += 6
		if farm.side_read(ID, Q.POUR).ok:
			return "The friend walked away with the leaves."
		_arrive(farm, "pal")
		if not farm.side_read(ID, Q.POUR).ok or farm.side_state[ID].stage != "watered":
			return "Could not pour while the friend holds the leaves."
		return "")
	CoopSession.players.assign(held)
	return why

## Books from before the pour can wait at the old sum, with or without its hint.
func test_books_from_the_old_sum() -> String:
	return Peas.Hill.First.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		if not _start(farm) or not farm.side_answer(ID, 12).ok or not farm.side_answer(ID, Q.SALT).ok:
			return "Could not reach the pot."
		for found: int in [Q.ALL, Q.ALL | Q.HINT]:
			farm.side_state[ID].merge({"stage": "why", "found": found, "value": 500.0}, true)
			var why: String = farm.farm_from_dict(Offers.new()._saved(farm))
			_arrive(farm)
			var page := Q.card(farm.side_state[ID])
			if why != "" or Q.TIE not in page.choices or page.cost or not farm.side_read(ID, Q.TIE).ok or not farm.side_read(ID, Q.POUR).ok \
					or farm.side_state[ID].stage != "watered" or Q.card(farm.side_state[ID]).lines != [Q.line("up")]:
				return "Could not go on from %d. %s" % [found, why]
		return "")

func test_wrong_place_and_order() -> String:
	return Peas.Hill.First.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		if not _start(farm, 0) or farm.side_read(ID, 1).ok or farm.side_answer(ID, 12).ok:
			return "Skipped the probe."
		farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Q.stop())
		walkers.in_zone[HOST].pose[0] += 5
		if farm.side_read(ID, 0).ok:
			return "Used the parked rover."
		_arrive(farm)
		walkers.in_area[HOST] = {"area": OlympusCrawl.ID}
		return "Read from below." if farm.side_read(ID, 0).ok else "")

func test_save_midway_and_an_old_book() -> String:
	return Peas.Hill.First.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		if not _start(farm, 2):
			return "No wet sample."
		var saved := Offers.new()._saved(farm)
		var why: String = farm.farm_from_dict(saved.duplicate(true))
		_arrive(farm)
		if why != "" or farm.side_state[ID].found != 3 or not farm.side_read(ID, 2).ok:
			return "Lost the wet sample. " + why
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		why = farm.farm_from_dict(saved)
		return why if farm.side_state[ID] == SideCase.EMPTY else "Old book had progress.")

func test_guest_from_posy_to_the_tag() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		var who: String = net._id(guest)
		var posy := GroundfallCamp.stand_at("posy")
		net._walk(who, posy)
		for how: String in ["away", "travelling", "camping"]:
			var before: Dictionary = farm.side_state[ID].duplicate()
			var said: Variant
			if how == "away":
				net._walk(who, posy + Vector2(0, 12))
				said = net._ask(guest, &"side_step", [ID, "talk"])
				net._walk(who, posy)
			elif how == "travelling":
				farm._in_transit[who] = 1
				said = net._ask(guest, &"side_step", [ID, "talk"])
				farm._in_transit.erase(who)
			else:
				farm._campers[who] = true
				farm._beds().in_bed.append(who)
				said = farm.callv(&"side_step", [ID, "talk", who])
				farm._beds().in_bed.erase(who)
				farm._campers.erase(who)
			if not said is Dictionary or said.ok or farm.side_state[ID] != before:
				return "Posy answered a player %s: %s" % [how, said]
		for job: Array in [[&"side_step", "talk", "asked"], [&"side_read", 0, "asked"], [&"side_read", 1, "asked"],
				[&"side_read", 2, "asked"], [&"side_read", 3, "weighed"], [&"side_answer", 12.0, "percent"],
				[&"side_answer", Q.SALT, "why"], [&"side_read", Q.TIE, "why"], [&"side_read", Q.POUR, "watered"], [&"side_choose", "other", "named"]]:
			var args := [ID, job[1]]
			var before: Dictionary = farm.side_state[ID].duplicate()
			if job[0] != &"side_step":
				_arrive(farm, who)
				farm.player_places[who] = [ZonePresence.FARM, 0]
				var home: Variant = net._ask(guest, job[0], args)
				_arrive(farm, who)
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
		return "" if QuestEngine.is_done(farm, ID) and farm.side_state[ID].pick == "other" else "Lost the tag.")

func test_pot_and_tow_in_each_hall() -> String:
	var held := [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout, CoopWalkers.out.duplicate(true)]
	var result := await Pim.StateHelper.new()._with_state(func() -> String:
		GameState.rover_zone = Q.ZONE
		GameState.rover_depth = 0
		GameState.camps_open.assign([Q.ZONE])
		GameState.side_state[PimMapQuest.ID].merge({"stage": "named", "found": 15, "pick": "rock"}, true)
		CoopWalkers.out.clear()
		ZoneDepth.set_local(0, {})
		for world: int in Pim._seeds():
			GameState.world_seed = world
			GameState.rover_fuel[GameState._tank_id(GameState.TUNNEL_ROVER)] = 1.0
			var hub: OlympusHub = load("res://scenes/olympus_caves.tscn").instantiate()
			(Engine.get_main_loop() as SceneTree).root.add_child(hub)
			await hub.get_tree().process_frame  # The ledges paint on the next frame.
			var why := _check_hall(hub, world)
			hub.free()
			if why != "":
				return "Hall %d: %s" % [world, why]
		return "")
	ZoneDepth.local_zone = held[0]
	ZoneDepth.local_depth = held[1]
	ZoneDepth.local_layout = held[2]
	CoopWalkers.out = held[3]
	return result

func _check_hall(hub: OlympusHub, world: int) -> String:
	var at := Q.stop()
	var r: float = Q.tune().reach_m
	if absf(at.x - GameState.TUNNEL_START.origin.x) < r + TunnelRock.ROVER_HALF_M.x or at.distance_to(GameState.TUNNEL_START.origin) < 5 \
			or OlympusLook.in_hub_block(world, at, r) or at.distance_to(GameState.TUNNEL_EXIT) < r + 4:
		return "Pot in a lane, arrival or rock."
	for route: Array in ZoneTrails.routes(Q.ZONE, 0, world, 1):
		for i: int in range(1, route.size()):
			if at.distance_to(Geometry3D.get_closest_point_to_segment(at, route[i - 1], route[i])) < r + TunnelRock.ROVER_HALF_M.x:
				return "The lamp stands in a driving lane."
	for spot: Vector3 in [OlympusDepth.hatch_position(), OlympusDepth.sign_position(), OlympusCrawl.hub_position(), Camp.position(Q.ZONE)]:
		if at.distance_to(spot) <= r + ZoneDepth.REACH_M:
			return "Shared prompt with " + str(spot)
	for spot: Vector3 in [PimChalk.board_at(), PimMapQuest.stop(0), PimMapQuest.stop(1), PimMapQuest.stop(2), PimMapQuest.stop(3)]:
		if at.distance_to(spot) <= r + PimMapQuest.tune().reach_m:
			return "Shared a chalk mark."
	# Ferro's planned swing is on the west side of the landing.
	if at.distance_to(Vector3(-6.1, 0, 20.4)) <= r + 1.55:
		return "Shared the swing."
	for i: int in 32:
		if not Pim._floor(world, at + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 32) * r):
			return "Stop reaches into the wall."
	GameState.side_state[ID] = SideCase.EMPTY.merged({"stage": "asked"}, true)
	GameState.side_changed.emit()
	hub._rover.global_position = at
	var pot := hub._decor.find_children("*", "GeraldPot", false, false).front() as GeraldPot
	if not pot or not pot.visible or pot.position != at or hub._olympus_near().get("kind") != "seedling":
		return "Missing plant or prompt."
	hub._use_hub(hub._olympus_near())
	var page := Peas.Hill._card(hub)
	if not page or page.quest != ID or PlayerText.glue(Q.line("arrive")) not in page._said:
		return "The pot did not open the radio."
	page.free()
	var wilted := pot.plant.mesh
	GameState.side_state[ID].merge({"stage": "named", "pick": "second"}, true)
	GameState.side_changed.emit()
	if pot.tag.text != "Gerald the Second" or pot.plant.mesh == wilted:
		return "Lost the name or the new leaves."
	GameState.rover_fuel[GameState._tank_id(hub._rover.rover_id)] = 0.0
	hub._hub_near = hub._olympus_near()
	hub._resolve_hub()
	return "" if str(hub.verb_target().get("verb", "")).begins_with(hub.VERB_TOW) else "No tow."

func test_posy_and_daily_talk() -> String:
	return await Peas.Hill.Ground.new()._on_the_farm(_talk, _offer.bind(GameState))

func _talk(world: RefCounted, farm: Node) -> String:
	await world._stand(GroundfallCamp.stand_at("posy"))
	var keys := Peas.Keys.new()
	keys.root = world._tree().root
	keys._press(KEY_E)
	await world._frames()
	var talk := world._tree().get_first_node_in_group(GroundfallUI.GROUP) as GroundfallUI
	if not talk or not talk.button_for("posy"):
		return "E at Posy should open the camp page with her daily words."
	talk.button_for("posy").pressed.emit()
	if not talk.button_for(ID):
		return "No way from the daily words to the seedling."
	talk.button_for(ID).pressed.emit()
	await world._frames(4)
	var page := Peas.Hill._card(farm)
	if not page or not RoverController.input_blocked:
		return "No card after the daily words."
	page._shell.note.text = "Keep this message."
	GameState.side_changed.emit()
	if page._shell.note.text == "":
		return "Other news erased the message."
	page._hold_until = 0
	page._stops.back().pressed.emit()
	await world._frames()
	if GameState.side_state[ID].stage != "asked" or not page._actions.get_children().is_empty():
		return "The home page should stop at the directions."
	keys._press(KEY_ESCAPE)
	await world._frames()
	return "The farm stayed blocked." if RoverController.input_blocked else ""

func test_e_further_off_is_the_camps_and_up_close_is_peas() -> String:
	return await Peas.Hill.Ground.new()._on_the_farm(_near_and_far, _offer.bind(GameState))

func _near_and_far(world: RefCounted, farm: Node) -> String:
	var posy := GroundfallCamp.stand_at("posy")
	var far := posy + Vector2(0, 2.2)
	await world._stand(far)
	if GroundfallCamp.person_near(far) != "posy" or not GeraldQuest.can_ask() or farm.verb_target().has("peas"):
		return "A step back from Posy E should be the camp's: %s" % farm.verb_target()
	var keys := Peas.Keys.new()
	keys.root = world._tree().root
	keys._press(KEY_E)
	await world._frames(3)
	var talk := world._tree().get_first_node_in_group(GroundfallUI.GROUP) as GroundfallUI
	if Peas.Hill._card(farm) or not talk or talk._said.text != PlayerText.glue(VoteCase.daily_line(GameState, "posy", GameClock.get_day_index())) \
			or not talk.button_for(ID):
		return "Further off E should open the daily talk, not the seedling."
	talk.free()
	await world._stand(posy)
	if not GameState.side_step(ID, "talk").ok:
		return "Could not accept."
	await world._frames(3)
	if farm.verb_target().get("peas", "") != "posy_some":
		return "No peas remark waiting: %s" % farm.verb_target()
	keys._press(KEY_E)
	await world._frames(3)
	if Peas.Hill._card(farm) or world._tree().get_first_node_in_group(GroundfallUI.GROUP):
		return "E after accepting opened a screen."
	return "" if PlayerText.glue(PeasQuest.line("posy_some")) in world._log(farm) else "Missing the peas remark."

func test_the_card_fits_beside_or_over_the_phone() -> String:
	var rope := Hub.new()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		var why: String = await rope._in_hub(size, "", _pages.bind(size.x == 1280))
		if why != "":
			return "%s: %s" % [size, why]
	return ""

func _pages(scene: Node, wide: bool) -> String:
	var tree := scene.get_tree()
	var phones := tree.root.find_children("*", "FieldPhoneHUD", true, false).filter(
		func(hud: FieldPhoneHUD) -> bool: return hud.is_visible_in_tree() and not hud.put_away)
	if phones.is_empty():
		return "The phone is not out."
	_offer(GameState)
	var rows: Array = [["", 0, "", 0.0, true], ["asked", 0, "", 0.0, true]]
	for found: int in [0, 1, 3, 7]:
		rows.append(["asked", found, "", 0.0, false])
	for job: Array in [["weighed", [8.0, 7.4, 10.7, 11.49]], ["percent", [Q.TIN, Q.STOVE]]]:
		var longest: float = job[1][0]
		for value: float in job[1]:
			if Q.hint(job[0], value).length() > Q.hint(job[0], longest).length():
				longest = value
		rows.append([job[0], Q.HINT, "", longest, false])
	for found: int in [Q.ALL, Q.ALL | 1 << Q.TIE]:
		rows.append(["why", found, "", 0.0, false])
	rows.append(["watered", Q.ALL, "", 0.0, false])
	for pick: String in Q.PICKS:
		rows.append(["named", Q.ALL, pick, 0.0, false])
	for row: Array in rows:
		GameState.side_state[ID].merge({"stage": row[0], "found": row[1], "pick": row[2], "value": row[3]}, true)
		SideCardUI.open_for(scene, ID, Q.card.bind(row[4]))
		var page := scene.get_child(-1) as SideCardUI
		if page == null:
			return "No page at " + row[0]
		var why: String = await PhonePages._until_the_phone_looks([page])
		if why == "":
			why = await Which.new()._fits(page, false)
		for stop: Control in page._stops:
			if page._scroll.is_ancestor_of(stop):
				page._scroll.ensure_control_visible(stop)
			await tree.process_frame
			for other: Control in page._stops:
				if stop != other and stop.get_global_rect().intersects(other.get_global_rect()):
					why = "Two buttons overlap."
		for hud: FieldPhoneHUD in phones:
			# A small screen lays the card over the phone; a wide one keeps them apart.
			if wide and page._shell.panel.get_global_rect().intersects(hud.get_global_rect()):
				why = "The card covers the phone."
		page.free()
		if why != "":
			return "'%s' %s %s: %s" % [row[0], row[1], row[2], why]
	return ""


## The step says "Tell Posy", so she takes the answer at her pod and not only by radio.
func test_posy_hears_why_at_her_pod() -> String:
	return Peas.Hill.First.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		if not _start(farm):
			return "Could not weigh the soil."
		Peas.stand(walkers, HOST, "posy")
		if Q.can_ask() or farm.side_answer(ID, 12).ok:
			return "The sum is done at the pot."
		_arrive(farm)
		farm.side_answer(ID, 12)
		var stage: String = farm.side_state[ID].stage
		farm.player_places[HOST] = [ZonePresence.FARM, 0]
		walkers.on_moon.erase(HOST)
		Peas.Hill._stand(walkers, HOST, GroundfallCamp.stand_at("posy") + Vector2(0, 12))
		if stage != "percent" or farm.side_answer(ID, Q.SALT).ok:
			return "Told Posy from across the camp."
		Peas.stand(walkers, HOST, "posy")
		var card: Dictionary = Q.card(farm.side_state[ID], true)
		return "" if card.in_person and card.cost and farm.side_answer(ID, Q.SALT).ok else "Posy would not hear why.")
