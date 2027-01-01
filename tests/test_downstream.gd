extends "res://tests/coop_farm.gd"
## Downstream: Rick Stewart and the seven river quests (slice 391).

const HOST: String = GameState.HOST_PLAYER_ID
const WD1: String = "reference_gauge"
const WalkersOnFoot: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")


func _open(farm: GameStateScript, id: String) -> bool:
	return DownstreamCase.is_open(farm, id)


## The first quest offered on this farm, as its fourth morning does.
func _begin(farm: GameStateScript) -> void:
	QuestEngine.update(farm, farm.players_present(), true, {}, ["somethings_biting"] as Array[String])


func _log_fish(farm: GameStateScript, who: String) -> void:
	Fishing.record_catch(farm, who, {"species": _river_fish(), "length_cm": 20.0, "weight_kg": 0.5, "stars": 1})


func _river_fish() -> String:
	for name: StringName in Fishing.species_ids():
		var id: String = String(name)
		if id != DownstreamCase.OLD_ONE and Fishing.WEST_RIVER in (Fishing.species(id).get("spots", []) as Array):
			return id
	return ""


func _pump_done(farm: GameStateScript) -> void:
	var test: Dictionary = {"ref": [62.5, 125.0, 187.5], "dial": [62.5, 125.0, 187.5], "ok": true}
	farm.river_state.on = true
	farm.river_state.speed = 15
	farm.river_state.tests = {"before": test.duplicate(true), "after": test.duplicate(true)}
	RiverPump._settle(farm)


func _meter_done(farm: GameStateScript) -> void:
	farm.river_state.proof = {"seconds": 180.0, "tare_kg": 20.0, "gross_kg": 110.0, "meter_l": 90.0, "spilled": false, "ok": true, "error_pct": 0.0}


func _plant_done(farm: GameStateScript) -> void:
	farm.river_secret["plant"] = {"clog": 0.04, "stuck": false, "urv": 60.0, "gain": 0.0, "tank": 250.0, "dir": 1}
	var plant: Dictionary = farm.river_state.plant
	plant.filter.ok = true
	plant.panel.ok = true
	plant.level.ok = true
	plant.balance = {"in": 100.0, "clean": 70.0, "waste": 30.0, "gap": 0.0, "ok": true}
	WaterPlant._settle(farm)


func _to_rill(who: String) -> void:
	_walk(who, DownstreamCase.RILL_AT + Vector2(1.0, 1.0))


## Everything up to the quest `until`, by the host alone. "" or what went wrong.
func _story(farm: GameStateScript, until: String) -> String:
	_begin(farm)
	_to_rill(HOST)
	var steps: Dictionary = {
		"somethings_biting": func() -> String:
			_log_fish(farm, HOST)
			farm.update_quests()
			return farm.downstream_talk("smell", HOST),
		"says_its_fine": func() -> String:
			return farm.downstream_talk("panel", HOST) + farm.downstream_talk("tap", HOST),
		"two_gauges_one_pipe": func() -> String:
			var why: String = farm.downstream_talk("gauge", HOST)
			_pump_done(farm)
			farm.update_quests()
			return why + farm.downstream_talk("pump_told", HOST),
		"bucket_and_stopwatch": func() -> String:
			_meter_done(farm)
			farm.update_quests()
			return farm.downstream_talk("meter_told", HOST),
		"what_the_panel_heard": func() -> String:
			farm.river_state.plant.panel.ok = true
			farm.update_quests()
			return farm.downstream_talk("range_told", HOST),
		"in_equals_out": func() -> String:
			_plant_done(farm)
			farm.update_quests()
			var why: String = farm.downstream_water("farm", HOST)
			farm.cistern_liters = 0.0
			_walk(HOST, WaterPlant.TANK_AT)
			var sent: Dictionary = farm.plant_deliver("farm", 40, HOST)
			_to_rill(HOST)
			return why + ("" if sent.ok else str(sent.line)),
	}
	for id: String in DownstreamCase.QUESTS:
		if id == until:
			break
		if not _open(farm, id):
			return "%s was not offered." % id
		var why: String = steps[id].call()
		farm.update_quests()
		if why != "" or not QuestEngine.is_done(farm, id):
			return "%s did not finish: '%s', beat %s." % [id, why, farm.downstream_stage]
	return "" if until == "" or _open(farm, until) else "%s was not offered." % until


func test_the_quests_are_sound_and_every_line_is_there() -> String:
	var seen: Array[String] = []
	for quest: Dictionary in QuestEngine.quests():
		if quest.get("giver", "") != DownstreamCase.NPC or QuestEngine.is_daily(quest):
			continue
		seen.append(quest["id"])
		if QuestEngine.data_problem(quest) != "":
			return "%s: %s" % [quest["id"], QuestEngine.data_problem(quest)]
	if seen != DownstreamCase.QUESTS + [RiverSpeedQuest.ID]:
		return "Rick should give the seven quests in order, and then the boat: %s" % [seen]
	var keys: Array[String] = ["not_host", "not_now", "too_far", "players_only", "now_done", "reply_tap_running", "ask_read", "read_line", "read_trust", "read_check",
		"ask_clean", "reply_clean", "roe_line"]
	for mark: String in DownstreamCase.ORDER:
		keys.append("now_" + mark)
	for mark: String in DownstreamCase.TOLD:
		keys.append_array(["ask_" + mark, "reply_" + mark])
	for dest: String in DownstreamCase.DESTS:
		keys.append_array(["ask_water_" + dest, "reply_water_" + dest])
	for choice: String in DownstreamCase.ENDINGS:
		keys.append_array(["ask_" + choice, "reply_" + choice])
	for key: String in keys:
		if DownstreamCase.line(key) == "":
			return "data/downstream.json has no '%s'." % key
	return ""


func test_the_whole_story_alone_with_the_water_to_the_farm() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		RiverPump.wake(farm)
		if farm.owned_standards.has(WD1):
			return "This farm should start without a WD-1."
		var why: String = _story(farm, "the_old_one")
		if why != "":
			return why
		if not farm.downstream_state.lent or not RiverPump.owns_wd1(farm) or farm.owned_standards.has(WD1):
			return "Rick's WD-1 should work at the pump without becoming the farm's own."
		var got: Dictionary = _land(farm, HOST)
		if got.get("species", "") != DownstreamCase.OLD_ONE or farm.downstream_stage != "old_one" or not DownstreamCase.still_held(farm):
			return "The landed fish should be the Old One in the bag: %s, %s" % [got, farm.downstream_state]
		_walk(HOST, _lake())
		if DownstreamCase.old_one_bites(farm):
			return "There is only one Old One."
		_to_rill(HOST)
		var fish: int = Fishing.fish_items(farm, HOST).size()
		var before: int = farm.credits
		why = farm.downstream_old_one("release", HOST)
		if DownstreamCase.release_pay() <= 0 or farm.credits != before + DownstreamCase.release_pay():
			return "Letting it go should pay %d CR at once, not %d." % [DownstreamCase.release_pay(), farm.credits - before]
		farm.update_quests()
		if why != "" or Fishing.fish_items(farm, HOST).size() != fish - 1 or DownstreamCase.still_held(farm):
			return "Letting it go should take that one fish: '%s'" % why
		if not QuestEngine.is_done(farm, "the_old_one") or farm.downstream_old_one("keep", HOST) != DownstreamCase.line("not_now"):
			return "The last quest should be over, once."
		var paid: int = farm.credits
		if farm.downstream_old_one("release", HOST) != DownstreamCase.line("not_now") or farm.credits != paid:
			return "It is let go, and paid for, only once."
		return ""
	)


func _lake() -> Vector2:
	var end: Vector3 = WestRiver.LINE[WestRiver.LINE.size() - 1]
	return Vector2(end.x, end.y)


## Casts and lands at once: the bite is made old enough to reel.
func _land(farm: GameStateScript, who: String) -> Dictionary:
	_walk(who, _lake())
	farm.fishing_poles[who] = {"kind": "spare"}
	var bite: Dictionary = farm.fish_bite(Fishing.WEST_RIVER, who)
	if not bite.get("ok", false):
		return bite
	farm._fish_bites[who]["t"] -= Fishing.MIN_REEL_MSEC
	return farm.fish_reel(900, who)


func test_a_farm_that_did_the_work_first_can_still_do_every_quest() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		RiverPump.wake(farm)
		_log_fish(farm, HOST)
		_pump_done(farm)
		_meter_done(farm)
		_plant_done(farm)
		farm.river_state.plant.total = 500.0
		farm.river_state.plant.sent = 200.0
		farm.update_quests([], false)
		# The gauges drifted since: made water still proves the work.
		farm.river_state.tests.before.ok = false
		_begin(farm)
		_to_rill(HOST)
		for mark: String in ["smell", "panel", "tap", "pump_told", "meter_told", "range_told"]:
			farm.update_quests()
			var why: String = farm.downstream_talk(mark, HOST)
			if why != "":
				return "%s was refused at %s: %s" % [mark, farm.downstream_stage, why]
		farm.update_quests()
		if farm.downstream_water("colony", HOST) != "" or DownstreamCase.has_mark(farm, "delivered"):
			return "Water sent long ago is not the first water chosen now."
		if farm.downstream_water("farm", HOST) != "" or farm.downstream_water_choice != "farm":
			return "The choice may change until the water has gone."
		farm.update_quests()
		if farm.downstream_stage != "first_water":
			return "Old deliveries must not count: %s" % farm.downstream_stage
		farm.river_state.plant.sent = 230.0
		farm.update_quests()
		if not _open(farm, "the_old_one") or farm.downstream_water("colony", HOST) != DownstreamCase.line("not_now"):
			return "The delivery should close the choice and bring the last quest."
		return ""
	)


func test_rill_waits_for_the_right_beat_place_and_player() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		RiverPump.wake(farm)
		_to_rill(HOST)
		_log_fish(farm, HOST)
		var today: float = GameClock.elapsed_days
		GameClock.elapsed_days = 2.0
		farm.update_quests([], false)
		if farm.downstream_talk("smell", HOST) != DownstreamCase.line("not_now") or DownstreamCase.now_line(farm) != "":
			return "Rick's story should wait for its quest."
		GameClock.elapsed_days = today
		_begin(farm)
		for mark: String in ["panel", "gauge", "fish", "nonsense"]:
			if farm.downstream_talk(mark, HOST) != DownstreamCase.line("not_now"):
				return "%s should not be tellable yet." % mark
		_walk(HOST, DownstreamCase.RILL_AT + Vector2(DownstreamCase.TALK_M + 0.5, 0.0))
		if farm.downstream_talk("smell", HOST) != DownstreamCase.line("too_far"):
			return "Too far from Rick should be refused."
		_to_rill(HOST)
		if farm.downstream_talk("smell", GameStateScript.MANAGER_ID) != DownstreamCase.line("players_only"):
			return "Robots don't talk to Rick."
		if farm.downstream_talk("smell", HOST) != "" or farm.downstream_talk("smell", HOST) != DownstreamCase.line("not_now"):
			return "The smell should be told once."
		return ""
	)


func test_a_guest_plays_it_through_the_host_and_lets_the_fish_go() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		RiverPump.wake(farm)
		var why: String = _story(farm, "two_gauges_one_pipe")
		if why != "":
			return why
		_walk(gid, DownstreamCase.RILL_AT + Vector2(9.0, 0.0))
		if _works(guest, &"downstream_talk", ["gauge"]) != DownstreamCase.line("too_far"):
			return "A guest far away should be refused."
		_to_rill(gid)
		if _works(guest, &"downstream_talk", ["gauge"]) != "":
			return "A guest should borrow the gauge for the farm."
		_same(guest)
		if copy.downstream_state != farm.downstream_state or not RiverPump.owns_wd1(copy):
			return "The loan should reach the guest."
		# On to the last quest, with the guest as the one who catches it.
		for mark: String in DownstreamCase.ORDER.slice(0, DownstreamCase.ORDER.find("old_one")):
			if not DownstreamCase.has_mark(farm, mark):
				farm.downstream_state.marks.append(mark)
		farm.downstream_state.first_water = "colony"
		farm.update_quests()
		if not _open(farm, "the_old_one"):
			return "The last quest should be open."
		var got: Dictionary = _land(farm, gid)
		Fishing.apply_reply(copy, gid, got.duplicate(true))
		if farm.downstream_state.old_one.player != gid:
			return "The guest caught it: %s" % [farm.downstream_state]
		_to_rill(HOST)
		if not DownstreamCase.old_one_choices(farm, HOST).is_empty() or farm.downstream_old_one("release", HOST) != DownstreamCase.line("not_now"):
			return "Only the one who caught it may let it go."
		_to_rill(gid)
		var before: int = farm.credits
		if _works(guest, &"downstream_old_one", ["release"]) != "" or not Fishing.fish_items(farm, gid).is_empty():
			return "The guest should let it go through the host."
		_same(guest)
		# The quest ends with it, so its own reward comes at the same time.
		var reward: int = int(DataManager.get_record(&"quests", "the_old_one", "quests")["rewards"]["credits"])
		if farm.credits != before + DownstreamCase.release_pay() + reward or copy.credits != farm.credits:
			return "The farm should be paid once and the guest should see it: %d, %d, %d" % [before, farm.credits, copy.credits]
		FarmCommands.guest = true
		DownstreamCase.guest_synced(copy)
		var refused: String = copy.downstream_talk("smell", gid)
		FarmCommands.guest = false
		if not Fishing.fish_items(copy, gid).is_empty():
			return "The fish should leave the guest's own bag too."
		if refused != DownstreamCase.line("not_host"):
			return "A guest's direct call should be refused."
		return ""
	)


func test_the_keeper_is_rick_and_the_pay_is_named() -> String:
	var quest: Dictionary = DataManager.get_record(&"quests", "the_old_one", "quests")
	if QuestEngine.giver_name(quest) != "RICK" or str(DataManager.get_value(&"character_rill", "name", "")) != "Rick Stewart" \
			or NpcFigure.NAMES["rill"] != "Rick Stewart":
		return "The keeper should be Rick Stewart everywhere."
	var pay: String = "%d CR" % DownstreamCase.release_pay()
	for ending: Dictionary in quest["endings"]:
		if (pay in str(ending["phone"])) != (ending["id"] == "release"):
			return "Only the ending that pays should name %s: %s" % [pay, ending]
	return "" if pay in DownstreamCase.line("now_ending") and pay in DownstreamCase.line("reply_release") else "The keeper should say what letting it go pays, before and after."


func test_commands_are_shared_and_on_foot() -> String:
	for action: StringName in [&"downstream_talk", &"downstream_water", &"downstream_old_one"]:
		if not FarmCommands.ACTIONS.has(action) or not WalkersOnFoot.ON_FOOT.has(action):
			return "%s must be an on-foot farm command." % action
	return ""


func test_an_old_one_sold_or_left_behind_never_blocks_the_end() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		RiverPump.wake(farm)
		var why: String = _story(farm, "the_old_one")
		if why != "":
			return why
		farm.downstream_state.marks.append("old_one")
		farm.downstream_state.old_one = {"player": HOST, "fish": "f99999"}
		if DownstreamCase.old_one_choices(farm, HOST) != (["keep"] as Array[String]):
			return "A sold fish can only be kept."
		farm.downstream_state.old_one.player = "somebody_away"
		if DownstreamCase.old_one_choices(farm, HOST) != (["keep"] as Array[String]):
			return "Anyone may keep it for a player who is away."
		farm.update_quests()
		var before: int = farm.credits
		if farm.downstream_old_one("keep", HOST) != "" or farm.credits != before:
			return "Keeping it should end the story and pay nothing extra."
		farm.update_quests()
		return "" if QuestEngine.is_done(farm, "the_old_one") else "The story should be over."
	)


func test_saves_old_and_new_and_bad() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		RiverPump.wake(farm)
		var why: String = _story(farm, "in_equals_out")
		if why != "":
			return why
		var data: Dictionary = str_to_var(var_to_str(farm.farm_to_dict()))
		var again: GameStateScript = GameStateScript.new()
		again.build_registry()
		var problem: String = again.farm_from_dict(data)
		var same: bool = again.downstream_state == farm.downstream_state
		var old: Dictionary = data.duplicate(true)
		old.erase("downstream_state")
		var old_problem: String = again.farm_from_dict(old)
		var blank: bool = again.downstream_state == DownstreamCase.clean()
		again.free()
		if problem != "" or not same:
			return "The story should come back from a save: %s" % problem
		if old_problem != "" or not blank:
			return "An older save should load with the story unstarted: %s" % old_problem
		var bad: Array = [[], {}, {"marks": ["nope"]}, {"marks": ["fish", "fish"]}, {"first_water": "moon"}, {"first_water": "farm"},
			{"marks": ["first_water"]}, {"ending": "keep"}, {"base_l": -1.0}, {"base_l": NAN}, {"old_one": {"player": "a", "fish": ""}},
			{"lent": true}, {"marks": ["old_one"], "old_one": {"player": "a", "fish": "fx"}}]
		for change: Variant in bad:
			var raw: Variant = change
			if change is Dictionary and not change.is_empty():
				raw = DownstreamCase.clean()
				raw.merge(change, true)
			if DownstreamCase.problem(raw) == "":
				return "A bad save was taken: %s" % [change]
		return DownstreamCase.problem(DownstreamCase.clean())
	)


func test_rill_reads_the_panel_only_as_the_panel_shows_it() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		RiverPump.wake(farm)
		var why: String = _story(farm, "two_gauges_one_pipe")
		if why != "":
			return why
		var before: String = DownstreamCase.panel_line(farm)
		farm.river_secret["plant"]["clog"] = 0.9
		farm.river_secret["plant"]["tank"] = 11.0
		farm.river_secret["plant"]["urv"] = 77.0
		farm.river_secret["plant"]["gain"] = 0.2
		farm.river_secret["meter"] = 1.3
		if DownstreamCase.panel_line(farm) != before or not before.ends_with(DownstreamCase.line("read_trust")):
			return "Rick's reading must come from the instruments alone: %s" % before
		var held: Array[String] = CoopSession.players.duplicate()
		CoopSession.players.assign([HOST])
		var alone: String = DownstreamCase.solo_line(farm)
		CoopSession.players.assign([HOST, "other"])
		var company: String = DownstreamCase.solo_line(farm)
		CoopSession.players.assign(held)
		if alone != before or company != "":
			return "Rick reads out only to a player alone: '%s' / '%s'" % [alone, company]
		return ""
	)


func test_rill_stands_clear_and_answers_e() -> String:
	if RiverPumpSite.use_at(DownstreamCase.RILL_AT + Vector2(0.0, 0.8)).get("spot", "") == "meter":
		return "Rick should be clear of the meter's spot."
	var site: RiverPumpSite = RiverPumpSite.build()
	var problem: String = ""
	if site.rill == null or site.rill.npc_id != "rill" or Vector2(site.rill.position.x, site.rill.position.z) != DownstreamCase.RILL_AT:
		problem = "Rick should stand by the pump house."
	var farm: Node = load("res://scripts/main_farm.gd").new()
	farm._river_pump_site = site
	var saved: Dictionary = CoopWalkers.out.duplicate(true)
	for spot: Array in [[DownstreamCase.RILL_AT + Vector2(0.0, 1.0), true], [RiverPump.PUMP_AT, false]]:
		var at: Vector2 = spot[0]
		CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0.0, at.y))
		var river: Dictionary = farm._river_target()
		if problem == "" and river.is_empty() != spot[1]:
			problem = "At %s the pump's E should %s." % [at, "give way to Rick" if spot[1] else "win"]
	CoopWalkers.out = saved
	farm._river_pump_site = null
	farm.free()
	site.free()
	return problem


func test_a_guest_cannot_speak_for_another_and_the_secret_stays_home() -> String:
	for action: StringName in [&"downstream_talk", &"downstream_water", &"downstream_old_one"]:
		if FarmCommands.problem(action, ["release", HOST]) == "":
			return "%s must refuse a player named by the asker." % action
	var shown: Array = FarmSync.SHOWN_BY[&"downstream_changed"]
	return "" if shown == ["downstream_state"] else "Only the story may be sent: %s" % [shown]


func test_the_loan_works_at_the_pump_and_the_plant_only() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		RiverPump.wake(farm)
		farm.river_state.on = true
		farm.owned_standards.erase(WD1)
		_walk(HOST, RiverPump.PUMP_AT)
		if farm.river_test("before", MinigameScore.SKIPPED, HOST).ok:
			return "Without a WD-1 the gauge test should be refused."
		farm.downstream_state.marks.append("gauge")
		farm.downstream_state.lent = true
		var tested: Dictionary = farm.river_test("before", MinigameScore.SKIPPED, HOST)
		if not tested.ok:
			return "Rick's WD-1 should test the pump's gauge: %s" % tested.line
		_walk(HOST, WaterPlant.FILTER_AT)
		var checked: Dictionary = farm.plant_filter_check(HOST)
		if not checked.ok:
			return "Rick's WD-1 should check the filter: %s" % checked.line
		return "The loan is for the river alone." if WellRig.owns_wd1(farm) else ""
	)


func test_two_lines_hook_the_old_one_but_only_the_first_reel_lands_it() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		RiverPump.wake(farm)
		var why: String = _story(farm, "the_old_one")
		if why != "":
			return why
		var gid: String = guest.commands.state.local_player_id
		for who: String in [HOST, gid]:
			_walk(who, _lake())
			farm.fishing_poles[who] = {"kind": "spare"}
			if not farm.fish_bite(Fishing.WEST_RIVER, who).ok or not farm._fish_bites[who].old_one:
				return "Both lines should hook the Old One before either reels."
			farm._fish_bites[who]["t"] -= Fishing.MIN_REEL_MSEC
		var first: Dictionary = farm.fish_reel(900, gid)
		var second: Dictionary = farm.fish_reel(900, HOST)
		if first.get("species") != DownstreamCase.OLD_ONE or second.get("species") != "canal_chub":
			return "Only the first reel should land the Old One: %s, %s" % [first, second]
		if farm.downstream_state.old_one.player != gid or not DownstreamCase.still_held(farm) or not Fishing.fish_items(farm, HOST, DownstreamCase.OLD_ONE).is_empty():
			return "The guest alone should hold the Old One."
		return ""
	)


func test_the_old_one_bites_until_landed_and_a_full_bag_keeps_it() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		RiverPump.wake(farm)
		var why: String = _story(farm, "the_old_one")
		if why != "":
			return why
		# Every fish in the bag beats any the lake can give, so the Old One is always the worst of them.
		for i: int in 40:
			Fishing.record_catch(farm, HOST, {"species": DownstreamCase.OLD_ONE, "length_cm": 900.0, "weight_kg": 90.0, "stars": Fishing.MAX_STARS})
		_walk(HOST, _lake())
		# One that is let slip leaves the next bite to the Old One.
		farm.fishing_poles[HOST] = {"kind": "spare"}
		farm.fish_bite(Fishing.WEST_RIVER, HOST)
		farm._fish_bites.erase(HOST)
		farm._fish_last_bite.erase(HOST)
		var got: Dictionary = _land(farm, HOST)
		if str(got.get("species", "")) != DownstreamCase.OLD_ONE or not DownstreamCase.has_mark(farm, "old_one"):
			return "The Old One should take the next line: %s" % [got]
		_to_rill(HOST)
		if DownstreamCase.old_one_choices(farm, HOST) != (["release", "keep"] as Array[String]):
			return "A full bag must not lose the Old One."
		return "" if (farm.fish_bags[HOST][DownstreamCase.OLD_ONE] as Array).size() == 41 else "The Old One should displace no fish."
	)


## The host sends its farm; true once the guest has the same story, without joining again.
func _story_sent(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.downstream_state == farm.downstream_state)


func _topic_ids(farm: GameStateScript, who: String) -> Array[String]:
	var out: Array[String] = []
	for topic: Dictionary in DownstreamCase.topics(farm, who):
		out.append(topic.id)
	return out


func test_a_guest_sees_the_water_choice_change_while_playing() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		RiverPump.wake(farm)
		var why: String = _story(farm, "in_equals_out")
		if why != "":
			return why
		_plant_done(farm)
		farm.update_quests()
		if not _story_sent(guest) or copy.downstream_water_choice != "" or not "farm" in _topic_ids(copy, gid):
			return "The guest should start with both choices open: %s" % [copy.downstream_state]
		# What an open talk or plant screen hears on the guest, and what it reads at that moment.
		var heard: Array[String] = []
		copy.downstream_changed.connect(func() -> void: heard.append(copy.downstream_water_choice))
		var joins: Array[int] = [0]
		_syncs[1].farm_ready.connect(func() -> void: joins[0] += 1)
		if farm.downstream_water("farm", HOST) != "" or not _story_sent(guest):
			return "The host's choice should reach the guest: %s" % [copy.downstream_state]
		var topics: Array[String] = _topic_ids(copy, gid)
		if heard != (["farm"] as Array[String]) or "farm" in topics or not "colony" in topics:
			return "The guest should be told of the farm at once: heard %s, may say %s" % [heard, topics]
		_to_rill(gid)
		if _works(guest, &"downstream_water", ["colony"]) != "" or farm.downstream_water_choice != "colony" or not _story_sent(guest):
			return "The guest should change it through the host: %s" % [farm.downstream_state]
		if not _story_sent(guest) or heard != (["farm", "colony"] as Array[String]):
			return "The guest should be told once of each change: %s" % [heard]
		return "" if joins[0] == 0 else "The guest joined again to see it."
	)


## The real farm's own wiring: nothing here calls the handler, only the signal.
func test_the_farm_itself_hears_that_the_fish_went_back() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var me: String = GameState.local_player_id
		var bags: Dictionary = {}
		for who: String in [me, "somebody_else"]:
			bags[who] = {DownstreamCase.OLD_ONE: [[150.0, 6.0, 8, 901], [160.0, 6.5, 8, 902]]}
		GameState.fish_bags = bags
		GameState.downstream_state = DownstreamCase.clean()
		GameState.downstream_state.old_one = {"player": me, "fish": "f901"}
		GameState.downstream_state.ending = "release"
		GameState.downstream_changed.emit()
		if Fishing.fish_items(GameState, me).size() != 2:
			return "On the host the signal alone must take no fish."
		FarmCommands.guest = true
		GameState.downstream_state.ending = "keep"
		GameState.downstream_changed.emit()
		if Fishing.fish_items(GameState, me).size() != 2:
			return "A kept fish stays in the guest's bag."
		GameState.downstream_state.ending = "release"
		GameState.downstream_changed.emit()
		var left: Array[Dictionary] = Fishing.fish_items(GameState, me)
		if left.size() != 1 or left[0].id != "f902":
			return "The guest's bag should lose that one fish when the signal comes: %s" % [left]
		return "" if Fishing.fish_items(GameState, "somebody_else").size() == 2 else "Nobody else's fish may go."
	)


## Saves the farm (or takes `data`) and opens it again, as the title screen does. "" or why not.
func _reopen(farm: GameStateScript, data: Dictionary = {}) -> String:
	var saved: Dictionary = str_to_var(var_to_str(farm.farm_to_dict() if data.is_empty() else data))
	var problem: String = farm.farm_from_dict(saved)
	if problem == "":
		farm.update_quests_on_load()
	return problem


func test_a_save_from_before_the_quests_counts_its_work_and_pays_once() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		RiverPump.wake(farm)
		_log_fish(farm, HOST)
		_pump_done(farm)
		_meter_done(farm)
		_plant_done(farm)
		farm.river_state.plant.total = 500.0
		farm.river_state.plant.sent = 200.0
		farm.update_quests([], false)
		var old: Dictionary = farm.farm_to_dict()
		old.erase("downstream_state")
		for id: String in DownstreamCase.QUESTS:
			old.quest_state.erase(id)
			old.quests_known.erase(id)
		var owed: int = farm.credits
		var why: String = _reopen(farm, old)
		if why != "":
			return "The old save should open: %s" % why
		if farm.downstream_state.marks != ["fish", "gauge", "pump", "meter", "range", "balance"] or farm.downstream_stage != "fish":
			return "The load should count the work the farm shows and nothing told to Rick: %s" % [farm.downstream_state]
		if not _open(farm, "somethings_biting") or farm.quest_state["somethings_biting"]["steps_done"] != ["fish"] or farm.quest_state.has("says_its_fine"):
			return "The load should offer the first quest alone, with its fish counted."
		# Each talk is told, then the farm is only ever saved and opened, twice.
		var told: Array[Array] = [
			["", "somethings_biting", ["fish"]],
			["smell", "says_its_fine", []],
			["panel", "says_its_fine", ["panel"]],
			["tap", "two_gauges_one_pipe", ["gauge", "pump"]],
			["pump_told", "bucket_and_stopwatch", ["meter"]],
			["meter_told", "what_the_panel_heard", ["range"]],
			["range_told", "in_equals_out", ["balance"]],
		]
		var now_open: String = "somethings_biting"
		for beat: Array in told:
			_to_rill(HOST)  # Opening a farm forgets where everyone stood.
			if beat[0] != "" and farm.downstream_talk(beat[0], HOST) != "":
				return "%s was refused at %s." % [beat[0], farm.downstream_stage]
			if beat[1] != now_open:
				owed += int(DataManager.get_record(&"quests", StringName(now_open), "quests")["rewards"]["credits"])
				now_open = beat[1]
			for opening: int in 2:
				why = _reopen(farm)
				if why != "" or not _open(farm, now_open) or farm.quest_state[now_open]["steps_done"] != beat[2]:
					return "After '%s', opening %d: '%s', %s should have %s done: %s" % [beat[0], opening + 1, why, now_open, beat[2], farm.quest_state.get(now_open)]
				if farm.credits != owed:
					return "After '%s', opening %d: the farm should hold %d CR, not %d." % [beat[0], opening + 1, owed, farm.credits]
		return "" if not DownstreamCase.has_mark(farm, "delivered") else "Water sent before the quests is not the first water."
	)


func test_the_old_one_keeps_to_the_lake_and_leaves_other_fishing_alone() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		RiverPump.wake(farm)
		var why: String = _story(farm, "the_old_one")
		if why != "":
			return why
		var fry: Dictionary = {}
		# From a beginner to one good enough to hook the species by themselves.
		for level: int in [1, 60]:
			farm.player_skill_xp[HOST] = {Fishing.SKILL: farm.xp_for_level(level)}
			for at: Vector3 in WestRiver.LINE:
				_walk(HOST, Vector2(at.x, at.y))
				var lake: bool = at.y >= WestRiver.LAKE_Z
				var usual: Array[String] = Fishing.eligible(Fishing.WEST_RIVER, level, {"night": false, "lake": false})
				usual.append_array(Fishing.eligible(Fishing.WEST_RIVER, level, {"night": false, "lake": false}, true))
				for cast: int in 5 if lake else 60:
					var id: String = str(Fishing.bite(farm, HOST, Fishing.WEST_RIVER).get("species", ""))
					if Fishing.species(id).get("page") == "fry":
						fry[Fishing.WEST_RIVER] = true
					if (id != DownstreamCase.OLD_ONE) if lake else (not id in usual):
						return "At level %d by %s, '%s' took the line." % [level, at, id]
			# Still by the lake: another spot's line is not the lake's.
			for spot: StringName in Fishing.spot_ids():
				var here: String = String(spot)
				if here == Fishing.WEST_RIVER:
					continue
				var usual: Array[String] = Fishing.eligible(here, level)
				usual.append_array(Fishing.eligible(here, level, Fishing.water(farm, HOST, here), true))
				for cast: int in 60 if here in ["farm_tank", "aquifer_pool", "frost_hole", Fishing.FORD_POOL] else 5:
					var bite: Dictionary = Fishing.bite(farm, HOST, here)
					if bite.ok and Fishing.species(bite.species).get("page") == "fry":
						fry[here] = true
					if bite.ok == usual.is_empty() or (bite.ok and not bite.species in usual):
						return "At level %d, %s gave %s." % [level, here, bite]
		var fry_waters: Array = fry.keys()
		fry_waters.sort()
		if fry_waters != ["aquifer_pool", "farm_tank", Fishing.FORD_POOL, "frost_hole", Fishing.WEST_RIVER]:
			return "Small fry should bite at the river, the ford, the tank, the aquifer and the frost hole: %s" % [fry_waters]
		# Where the one who casts stands is what counts, not where a friend does.
		farm.player_skill_xp.erase(HOST)
		_walk(HOST, WestRiver.bridge_at())
		_walk(gid, _lake())
		if Fishing.bite(farm, HOST, Fishing.WEST_RIVER).species == DownstreamCase.OLD_ONE or Fishing.bite(farm, gid, Fishing.WEST_RIVER).species != DownstreamCase.OLD_ONE:
			return "Only the player at the lake should meet the Old One."
		# An ordinary catch upstream is an ordinary catch.
		var before: Dictionary = farm.downstream_state.duplicate(true)
		farm.fishing_poles[HOST] = {"kind": "spare"}
		var hooked: Dictionary = farm.fish_bite(Fishing.WEST_RIVER, HOST)
		if not hooked.ok:
			return "The bridge should give a bite: %s" % [hooked]
		farm._fish_bites[HOST]["t"] -= Fishing.MIN_REEL_MSEC
		var got: Dictionary = farm.fish_reel(900, HOST)
		if not got.ok or got.species == DownstreamCase.OLD_ONE or farm.downstream_state != before:
			return "A fish from the bridge should leave the quest waiting: %s, %s" % [got, farm.downstream_state]
		farm._fish_last_bite.erase(HOST)
		if _land(farm, HOST).get("species", "") != DownstreamCase.OLD_ONE:
			return "The lake should still give the Old One."
		# Landed: the lake is a lake again.
		for cast: int in 20:
			if Fishing.bite(farm, gid, Fishing.WEST_RIVER).species == DownstreamCase.OLD_ONE:
				return "Once landed, the Old One should leave a beginner's line alone."
		return ""
	)
