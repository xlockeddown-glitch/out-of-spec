extends RefCounted

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const KNEE: String = "terracotta_knee"
const ACTION: StringName = &"wrap_steering_filaments"
const HOST: String = "player_1"
const GUEST: String = "player_2"


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.local_player_id = HOST
	gs.build_registry()
	gs.set_world_seed(77)
	gs.reset_credibility()
	return gs


func _run(body: Callable) -> String:
	var saved_day: float = GameClock.elapsed_days
	var saved_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = 0.0
	FarmCommands.guest = false
	var gs: GameStateScript = _farm()
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	var result: String = await body.call(gs)
	preload("res://tests/helpers/no_first_week.gd").back(week)
	gs.free()
	FarmCommands.guest = saved_guest
	GameClock.elapsed_days = saved_day
	return result


func _offer(gs: GameStateScript) -> void:
	gs.credibility = 40
	gs.update_quests([HOST, GUEST])


func _molt(gs: GameStateScript) -> void:
	gs.owned_standards[gs.get_sensor(gs.THERMOMETER_ID).calibrated_by] = 0
	gs.get_sensor(gs.THERMOMETER_ID).error = 0.0
	gs.hygrometer.error = 0.0
	gs._tick_enclosures(gs.molt_days())


func _wear(gs: GameStateScript, rover_id: String) -> float:
	var before: float = gs.steering.error
	gs.add_rover_usage(10.0, HOST, rover_id)
	return absf(gs.steering.error - before)


func test_offer_is_trusted_host_only_and_gives_one_knee() -> String:
	return await _run(func(gs: GameStateScript) -> String:
		gs.credibility = 10
		gs.update_quests()
		if gs.quest_state.has(KNEE) or gs.is_caught(KNEE):
			return "The quest and tank must wait for Trusted."
		FarmCommands.guest = true
		_offer(gs)
		if gs.quest_state.has(KNEE) or gs.catch_species(KNEE, gs.ORIN_ORIGIN) or gs.is_caught(KNEE):
			return "A guest must never offer or catch the Knee."
		FarmCommands.guest = false
		_offer(gs)
		if not gs.is_caught(KNEE) or gs.enclosure_origins.get(KNEE) != gs.ORIN_ORIGIN:
			return "Orin must give the host a Knee with its plateau origin."
		if gs.quest_state[KNEE]["steps_done"] != ["take"] or not gs.enclosure_text(KNEE).contains(gs.ORIN_LINE):
			return "The first step and the tank text must show Orin's gift."
		var quest: Dictionary = DataManager.get_record(&"quests", KNEE, "quests")
		if not QuestEngine.current_step_text(quest, gs.quest_state[KNEE]).begins_with("Collect a spool"):
			return "The next step must resolve its dialogue path."
		gs.enclosures[KNEE]["molt_progress"] = 0.3
		_offer(gs)
		if gs.enclosures[KNEE]["molt_progress"] != 0.3:
			return "Rechecking the offer must preserve the original tank."
		return "")


func test_an_existing_knee_is_kept() -> String:
	return await _run(func(gs: GameStateScript) -> String:
		gs.catch_species(KNEE)
		gs.enclosures[KNEE]["molt_progress"] = 0.2
		_offer(gs)
		if gs.enclosures[KNEE]["molt_progress"] != 0.2 or gs.enclosure_origins.has(KNEE):
			return "The offer must preserve a Knee already in the dome."
		if gs.quest_state[KNEE]["steps_done"] != ["take"]:
			return "An existing Knee must satisfy the catch step."
		return "")


func test_molt_and_collect_count() -> String:
	return await _run(func(gs: GameStateScript) -> String:
		_offer(gs)
		gs.hygrometer.error = 6.1
		gs._tick_enclosures(gs.molt_days())
		if gs.is_enclosure_spool_ready(KNEE):
			return "Out-of-range humidity must pause the molt."
		_molt(gs)
		if gs.enclosure_pause_reason(KNEE) != "" or not gs.is_enclosure_spool_ready(KNEE):
			return "The Knee must molt when both sensors are in range."
		if not gs.collect_enclosure_spool(KNEE, GUEST) or gs.collect_enclosure_spool(KNEE, GUEST):
			return "One molt must yield exactly one spool."
		gs.update_quests([HOST, GUEST], false)
		if gs.action_count(gs.TERRACOTTA_COLLECT_COUNT, GUEST) != 1 or not gs.terracotta_wrap_open():
			return "A guest's pickup must count toward the shared quest."
		return "")


func test_wrap_spends_one_whole_spool_and_persists_farm_wear() -> String:
	return await _run(func(gs: GameStateScript) -> String:
		_offer(gs)
		_molt(gs)
		gs.collect_enclosure_spool(KNEE, HOST)
		gs.update_quests([HOST], false)
		gs._take_spool_at(gs._find_whole_spool(StringName(KNEE)))
		if gs.wrap_steering_filaments() == "":
			return "Wrapping must refuse when the stock is empty."
		gs._add_spool(StringName(KNEE), true)
		gs._add_spool(&"curlyhair")
		if gs.wrap_steering_filaments() == "" or gs.optical_silk_spools != 2:
			return "Wrapping must refuse damaged Knee silk and other species."
		gs._add_spool(StringName(KNEE))
		gs._add_spool(StringName(KNEE))
		var baseline: float = _wear(gs, gs.ROVER)
		var rate: float = gs.steering.usage_drift_rate
		var xp: int = gs.lab_xp
		if gs.wrap_steering_filaments() != "" or not QuestEngine.is_done(gs, KNEE):
			return "The wrap must finish the quest."
		if gs.optical_silk_spools != 3 or gs.whole_spools_of(StringName(KNEE)) != 1 or gs.damaged_spools() != 1:
			return "Wrapping must spend exactly one whole Knee spool."
		if gs.wrap_steering_filaments() == "" or gs.optical_silk_spools != 3:
			return "Wrapping must refuse a second installation."
		if gs.lab_xp != xp + 50 or gs.quest_points.get(HOST, {}).get(KNEE) != 1:
			return "The wrap must pay the quest rewards once."
		var multiplier: float = DataManager.get_number(gs.DRIFT_TABLE, "terracotta_filaments/usage_drift_multiplier", 1.0)
		if multiplier >= 1.0 or not is_equal_approx(_wear(gs, gs.ROVER), baseline * multiplier) or gs.steering.usage_drift_rate != rate:
			return "Farm driving must reduce drift without changing the base rate."
		var before_push := gs.steering.error
		gs.add_rover_usage(10.0, HOST, gs.ROVER, false)
		if not is_equal_approx(absf(gs.steering.error - before_push), baseline):
			return "The wrap should only help while driving."
		gs.rover_zone = gs.TUNNELS_ZONE
		if not is_equal_approx(_wear(gs, gs.TUNNEL_ROVER), baseline) or not is_equal_approx(_wear(gs, gs.ROVER), baseline * multiplier):
			return "Only the tractor on the farm should get the reduction."
		gs.rover_lent = true
		var lent_wear: float = _wear(gs, gs.ROVER)
		if not is_equal_approx(lent_wear, baseline):
			return "A tractor lent to the tunnels must use the base rate."
		gs.rover_zone = ""
		var save: Dictionary = gs.farm_to_dict()
		var problem: String = gs.farm_from_dict(save)
		if problem != "":
			return "The wrapped farm must load: " + problem
		if gs.enclosure_origins.get(KNEE) != gs.ORIN_ORIGIN or not is_equal_approx(gs.terracotta_usage_multiplier(), multiplier):
			return "The origin and wrap must round-trip through the farm save."
		if not is_equal_approx(_wear(gs, gs.ROVER), baseline * multiplier):
			return "The encoder must still wear at the reduced rate after loading."
		return "")


func test_guest_wrap_uses_the_host_command() -> String:
	return await _run(func(gs: GameStateScript) -> String:
		_offer(gs)
		_molt(gs)
		var host: Node = CommandsScript.new()
		host.state = gs
		if not host.execute(GUEST, &"collect_enclosure_spool", [KNEE]):
			host.free()
			return "The guest's pickup must run on the host."
		var guest: Node = CommandsScript.new()
		guest.guest = true
		guest.remote = func(action: StringName, arguments: Array) -> Variant:
			return host.execute(GUEST, action, arguments)
		var answer: Variant = await guest.request(ACTION)
		host.free()
		guest.free()
		if answer != "" or gs.action_count(gs.TERRACOTTA_WRAP_COUNT, GUEST) != 1:
			return "The host must execute and attribute the guest's wrap: %s" % [answer]
		if gs.optical_silk_spools != 0 or not QuestEngine.is_done(gs, KNEE):
			return "The guest command must spend the shared spool and finish the quest."
		var copy: GameStateScript = _farm()
		FarmCommands.guest = true
		var problem: String = FarmSync.update(FarmSync.capture(gs), copy)
		var synced: bool = QuestEngine.is_done(copy, KNEE) and copy.is_caught(KNEE) and copy.optical_silk_spools == 0
		var multiplier: float = DataManager.get_number(copy.DRIFT_TABLE, "terracotta_filaments/usage_drift_multiplier", 1.0)
		var copy_multiplier: float = copy.terracotta_usage_multiplier()
		copy.free()
		if problem != "" or not synced:
			return "The guest must receive the caught Knee, spent spool and finished wrap: " + problem
		if not is_equal_approx(copy_multiplier, multiplier):
			return "The synced guest copy must carry the configured multiplier."
		return "")


func _ready_to_wrap(gs: GameStateScript) -> void:
	_offer(gs)
	_molt(gs)
	gs.collect_enclosure_spool(KNEE, HOST)
	gs.update_quests([HOST], false)


func test_wrap_command_validates_arguments_and_refuses_guests() -> String:
	return await _run(func(gs: GameStateScript) -> String:
		if FarmCommands.problem(ACTION, []) != "":
			return "The wrap command must take no arguments."
		if FarmCommands.problem(ACTION, [HOST]) == "":
			return "A client must not be able to name the wrapping player."
		_ready_to_wrap(gs)
		FarmCommands.guest = true
		var answer: String = gs.wrap_steering_filaments()
		FarmCommands.guest = false
		if answer == "" or QuestEngine.is_done(gs, KNEE) or gs.whole_spools_of(StringName(KNEE)) != 1:
			return "A guest calling the wrap directly must be refused without spending the spool."
		return "")


func test_wrap_keeps_the_spool_until_the_driver_and_tractor_are_on_the_farm() -> String:
	return await _run(func(gs: GameStateScript) -> String:
		_ready_to_wrap(gs)
		gs.rover_zone = gs.TUNNELS_ZONE
		gs.player_places[HOST] = [gs.TUNNELS_ZONE, 0]
		if gs.wrap_steering_filaments() == "" or gs.optical_silk_spools != 1:
			return "A walker in the tubes spent a spool."
		gs.player_places.erase(HOST)
		gs.rover_lent = true
		if gs.wrap_steering_filaments() == "" or gs.optical_silk_spools != 1 or not gs.terracotta_wrap_open():
			return "A tractor away from the farm spent a spool or closed the quest."
		return "")


func test_wrap_does_not_change_ice_cave_wear() -> String:
	return await _run(func(gs: GameStateScript) -> String:
		_ready_to_wrap(gs)
		gs.rover_zone = IceDepth.ZONE
		var baseline: float = _wear(gs, gs.TUNNEL_ROVER)
		if gs.wrap_steering_filaments() != "":
			return "The wrap must succeed."
		if not is_equal_approx(_wear(gs, gs.TUNNEL_ROVER), baseline):
			return "The multiplier must not apply in the Ice Caves."
		return "")


func test_wrap_waits_for_the_wrap_step() -> String:
	return await _run(func(gs: GameStateScript) -> String:
		gs.catch_species(KNEE)
		gs._add_spool(StringName(KNEE))
		if gs.wrap_steering_filaments() == "" or gs.optical_silk_spools != 1:
			return "Wrapping must refuse before the quest is offered."
		_offer(gs)
		if gs.wrap_steering_filaments() == "" or gs.optical_silk_spools != 1:
			return "Wrapping must refuse while the quest is on the collect step."
		if QuestEngine.is_done(gs, KNEE) or gs.terracotta_usage_multiplier() != 1.0:
			return "A refused wrap must not finish the quest."
		return "")


func test_wrap_cannot_spend_the_relay_spool() -> String:
	return await _run(func(gs: GameStateScript) -> String:
		_ready_to_wrap(gs)
		if not gs.slot_spool_into_relay() or gs.optical_silk_spools != 0:
			return "The Knee spool must seat in the relay."
		if gs.wrap_steering_filaments() == "" or QuestEngine.is_done(gs, KNEE):
			return "The wrap must not spend a spool seated in the relay."
		if not gs.relay_slotted or gs.slotted_spool_species != StringName(KNEE):
			return "The relay must keep its spool."
		return "")


func test_reoffer_after_load_keeps_the_knee() -> String:
	return await _run(func(gs: GameStateScript) -> String:
		_offer(gs)
		gs.enclosures[KNEE]["molt_progress"] = 0.3
		var problem: String = gs.farm_from_dict(gs.farm_to_dict())
		if problem != "":
			return "The farm must load: " + problem
		_offer(gs)
		if gs.enclosures[KNEE]["molt_progress"] != 0.3 or gs.enclosure_origins.get(KNEE) != gs.ORIN_ORIGIN:
			return "Re-offering after a load must not re-place or reset the Knee."
		if gs.quest_state[KNEE]["steps_done"] != ["take"]:
			return "Re-offering after a load must keep the quest steps."
		return "")
