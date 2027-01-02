extends RefCounted

const Farm := preload("res://scripts/autoload/GameState.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Tamer: GDScript = preload("res://tests/helpers/tamer.gd")
const GUEST := "player_2"


func _farm() -> Farm:
	var farm := Farm.new()
	farm.build_registry()
	farm.set_world_seed(327)
	farm.credits = 500
	farm.walkers_node = Walkers.new()
	farm.walkers_node.farm = farm
	farm.walkers_node.session = CoopSession
	return farm


func _free(farm: Farm) -> void:
	farm.walkers_node.free()
	farm.free()


func _park(farm: Farm, at: Vector3) -> void:
	farm.rover_transforms[farm.ROVER] = Transform3D(Basis.IDENTITY, at)


func _xp(source: String) -> int:
	return int(DataManager.get_record(&"skills", source, "xp_sources")["xp"])


func test_taming_success_failure_and_xp() -> String:
	var farm := _farm()
	var clock := GameClock.elapsed_days
	_park(farm, WildAnimals.HOME_SPOTS.scrub)
	var cost := int(Pets.species("hen")["cost"])
	var initial := farm.credits
	var shy: String = Tamer.win(farm, "hen")
	var passed: bool = shy.contains("shy") and farm.owned_pets().is_empty() and farm.credits == initial
	passed = passed and farm.skill_xp("taming") == 0 and farm._pet_record(farm.local_player_id).days.is_empty()
	farm._ensure_animal_state("dome_hen")["trust"] = int(Pets.species("hen")["trust"])
	passed = passed and farm.tame_start("hen", "tame", 0).ok and farm.tame_step() == ""
	farm.tame_cancel()
	passed = passed and Tamer.win(farm, "hen").contains("tomorrow") and farm.credits == initial - cost
	GameClock.elapsed_days += 1.0
	var tamed: String = Tamer.win(farm, "hen")
	passed = passed and tamed == "" and farm.owned_pets().get("hen") == "taming"
	passed = passed and farm.skill_xp("taming") == 2 * _xp("pet_tame_hen") and farm.credits == initial - 2 * cost
	GameClock.elapsed_days = clock
	_free(farm)
	return "" if passed else "Expected free shy refusal, paid first step, daily limit and successful taming next day."


func test_species_unlock_by_taming_level() -> String:
	var farm := _farm()
	_park(farm, WildAnimals.HOME_SPOTS.gulch)
	farm._ensure_animal_state("dome_rabbit")["trust"] = int(Pets.species("rabbit")["trust"])
	var level := int(Pets.species("rabbit")["min_level"])
	var restricted: bool = Tamer.win(farm, "rabbit").contains("Taming level")
	farm.give_skill_xp("taming", farm.xp_for_level(level), farm.local_player_id)
	var passed: bool = restricted and Tamer.win(farm, "rabbit") == "" and farm.owned_pets().has("rabbit")
	_free(farm)
	return "" if passed else "Reaching the required level should unlock rabbit taming."


func test_own_several_and_swap_one_at_home() -> String:
	var farm := _farm()
	farm.grant_pet("hen", "taming")
	farm.grant_pet("rabbit", "taming")
	farm.grant_pet("hen", "taming")
	farm.grant_pet("goat", "taming", GUEST)
	var passed: bool = farm.set_active_pet("hen") == "" and farm.set_active_pet("rabbit") == ""
	passed = passed and farm.owned_pets().size() == 2 and farm.active_pet() == "rabbit"
	passed = passed and farm.active_pet(GUEST) == "" and farm.set_active_pet("goat") != ""
	farm.player_places[farm.local_player_id] = [MineDepth.ZONE, 0]
	passed = passed and farm.set_active_pet("") != "" and farm.active_pet() == "rabbit"
	farm.player_places[farm.local_player_id] = [ZonePresence.DOME, 0]
	passed = passed and farm.set_active_pet("") == "" and farm.active_pet() == ""
	_free(farm)
	return "" if passed else "An owner can select one owned pet or put it away, only at home."


func test_area_gate_and_outing_xp() -> String:
	var farm := _farm()
	farm.grant_pet("hen", "taming")
	farm.set_active_pet("hen")
	var required := farm.xp_for_level(Pets.training_level("pet_outing_hen"))
	farm.give_skill_xp("taming", required, farm.local_player_id)
	var allowed := WalkArea.get_area(MineCrawl.ID)
	var passed: bool = farm.pet_out_allowed(allowed)
	for area_id: String in [IceCrawl.ID, OlympusCrawl.ID, VallesCrawl.ID, VentMaze.ID]:
		var blocked := WalkArea.get_area(area_id)
		passed = passed and not blocked.allows_pets() and not farm.pet_out_allowed(blocked)
		farm.visit_walk_area(area_id, farm.local_player_id)
	passed = passed and farm.skill_xp("taming") == required
	farm.visit_walk_area(allowed.id, farm.local_player_id)
	farm.visit_walk_area(allowed.id, farm.local_player_id)
	passed = passed and farm.skill_xp("taming") == required + _xp("pet_outing_hen")
	_free(farm)
	return "" if passed else "Only pet-friendly areas allow companions and pay outing XP once per day."


func test_curlyhair_petting_and_outing_at_level_two_are_cosmetic() -> String:
	var farm := _farm()
	var player := farm.local_player_id
	var initial := farm.xp_for_level(2)
	farm.give_skill_xp("taming", initial, player)
	farm._pet_record(player)["owned"]["curlyhair"] = "quest"
	var selected := farm.set_active_pet("curlyhair")
	var petted := farm.pet_companion()
	var after_petting := farm.skill_xp("taming")
	var area := WalkArea.get_area(MineCrawl.ID)
	var allowed := farm.pet_out_allowed(area)
	farm.visit_walk_area(area.id, player)
	var after_outing := farm.skill_xp("taming")
	var days_open: bool = farm._pet_record(player)["days"].is_empty()
	var required := farm.xp_for_level(Pets.training_level("pet_outing_curlyhair"))
	farm.give_skill_xp("taming", required - initial, player)
	farm.pet_companion()
	farm.visit_walk_area(area.id, player)
	var after_training := farm.skill_xp("taming")
	_free(farm)
	if selected != "" or petted != "" or not allowed:
		return "At level 2 the Curlyhair should be selectable, pettable and allowed on a mine outing."
	if after_petting != initial or after_outing != initial:
		return "Taming XP after petting and outing: %d, %d (expected %d for both)." % [after_petting, after_outing, initial]
	if not days_open or after_training != required + _xp("pet_pet_curlyhair") + _xp("pet_outing_curlyhair"):
		return "Cosmetic activities must leave the same day's training available."
	return ""


func test_feeding_a_rabbit_only_awards_xp_at_its_training_level() -> String:
	var farm := _farm()
	var source := "pet_feed_rabbit"
	var required := farm.xp_for_level(Pets.training_level(source))
	farm.give_skill_xp("taming", required - 1, farm.local_player_id)
	farm.feed_bin["corn"] = 2
	var first := farm.feed_animals("dome_rabbit")
	var fed: bool = farm.animal_fed_today("dome_rabbit") and farm.feed_bin.get("corn") == 1
	var early_xp := farm.skill_xp("taming")
	farm._step_animals_dawn(GameClock.get_day_index() + 1)
	farm.give_skill_xp("taming", 1, farm.local_player_id)
	var second := farm.feed_animals("dome_rabbit")
	var paid := farm.skill_xp("taming") == required + _xp(source)
	_free(farm)
	if first != "" or not fed or early_xp != required - 1:
		return "A player below the training tier can feed the rabbit without gaining Taming XP."
	return "" if second == "" and paid else "Feeding the rabbit should award XP upon reaching its training tier."


func test_shuttle_puts_pet_away_and_restores_it_on_return() -> String:
	var farm := _farm()
	var clock := GameClock.elapsed_days
	GameClock.elapsed_days = 3.0 / 24.0
	farm.shuttle_licensed = true
	_park(farm, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
	farm.grant_pet("hen", "taming")
	farm.set_active_pet("hen")
	var booked := farm.book_shuttle(Shuttle.DEIMOS, [farm.local_player_id])
	var passed: bool = booked == "" and not farm.pet_out_allowed() and farm.set_active_pet("") != ""
	var returned := farm.shuttle_home()
	passed = passed and returned == "" and farm.pet_out_allowed() and farm.active_pet() == "hen"
	GameClock.elapsed_days = clock
	_free(farm)
	# Coming home puts the player on foot in the real CoopWalkers too; the next file starts clean.
	CoopWalkers.forget()
	return "" if passed else "Shuttle gate failed (booking '%s', return '%s')." % [booked, returned]


func test_pet_fields_ship_and_apply_in_coop() -> String:
	var host := _farm()
	var guest := _farm()
	guest.local_player_id = GUEST
	host.grant_pet("hen", "taming")
	host.grant_pet("rabbit", "taming", GUEST)
	host.set_active_pet("hen")
	host.set_active_pet("rabbit", GUEST)
	var signals := [0]
	guest.pets_changed.connect(func() -> void: signals[0] += 1)
	var bytes := FarmSync.capture(host)
	var was_guest := FarmCommands.guest
	FarmCommands.guest = true
	var problem := FarmSync.update(bytes, guest)
	FarmCommands.guest = was_guest
	var passed: bool = problem == "" and guest.active_pet(host.local_player_id) == "hen"
	passed = passed and guest.active_pet(GUEST) == "rabbit" and signals[0] == 1
	host.set_active_pet("", GUEST)
	FarmCommands.guest = true
	passed = passed and FarmSync.update(FarmSync.capture(host), guest) == ""
	FarmCommands.guest = was_guest
	passed = passed and guest.active_pet(GUEST) == "" and signals[0] == 2
	_free(host)
	_free(guest)
	return "" if passed else "The snapshot must show each player's selection and emit on updates. %s" % problem


func test_pet_save_roundtrip_and_old_save_default() -> String:
	var host := _farm()
	var loaded := _farm()
	host.grant_pet("hen", "taming", GUEST)
	host.set_active_pet("hen", GUEST)
	host.set_pet_help(true, GUEST)
	host.pet_companion(GUEST)
	var snapshot := host.farm_to_dict()
	var problem := loaded.farm_from_dict(snapshot)
	var passed: bool = problem == "" and loaded.player_pets == host.player_pets
	snapshot["player_pets"][GUEST]["active"] = "rabbit"
	passed = passed and loaded.farm_dict_problem(snapshot) != ""
	snapshot.erase("player_pets")
	passed = passed and loaded.farm_from_dict(snapshot) == "" and loaded.player_pets.is_empty()
	_free(host)
	_free(loaded)
	return "" if passed else "Pet saves must roundtrip, validate, and default to empty for older farms. %s" % problem


func test_taming_training_table_has_varied_valid_sources() -> String:
	if not GameState.training_gaps("taming").is_empty():
		return "Taming has a training gap."
	var row := DataManager.get_record(&"skills", "taming", "skills")
	var seen: Dictionary = {}
	var prior := 1
	for tier: Dictionary in row["training"]:
		var id: String = tier["source"]
		var source := DataManager.get_record(&"skills", id, "xp_sources")
		if source.get("skill") != "taming" or tier["xp"] != source["xp"] or seen.has(id):
			return "Invalid training tier for %s." % id
		var level := int(tier["min_level"])
		# Level 1 may open with two activities (feed and tame the hen); then every 2-5 levels.
		var steps: Array = range(2, 6) if level > 1 else [0]
		if (seen.is_empty() and level != 1) or (not seen.is_empty() and level - prior not in steps):
			return "Unexpected gap before Taming level %d." % level
		seen[id] = true
		prior = level
	return "" if prior == GameState.max_skill_level() else "Training tiers must reach the final level."


func test_rare_find_grants_the_looting_player_a_tarantula_once() -> String:
	var farm := _farm()
	farm._grant_walk_reward({ "find": "pet_rare" }, GUEST)
	farm._rare_find_hook("pet_rare", GUEST)
	var passed: bool = farm.owned_pets().is_empty() and farm.owned_pets(GUEST) == {"crystal_weaver": "rare"}
	passed = passed and farm.skill_xp("taming", GUEST) == _xp("pet_rare_crystal_weaver")
	_free(farm)
	return "" if passed else "The rare find should grant the looter one Crystal Weaver and XP."


func test_lin_quest_rewards_a_curlyhair_and_companion_reacts() -> String:
	var farm := _farm()
	farm.grant_pet("hen", "taming")
	farm.set_active_pet("hen")
	var quest := DataManager.get_record(&"quests", "a_small_companion", "quests")
	var level := int(quest["gates"]["skill"]["level"])
	var initial := farm.xp_for_level(level)
	farm.give_skill_xp("taming", initial, farm.local_player_id)
	var present: Array[String] = [farm.local_player_id]
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	farm.update_quests(present)
	preload("res://tests/helpers/no_first_week.gd").back(week)
	farm.feed_bin["corn"] = 1
	var feed := farm.feed_animals("dome_hen")
	farm.update_quests(present, false)
	var passed: bool = feed == "" and farm.owned_pets().get("curlyhair") == "quest"
	passed = passed and "Bok!" in "\n".join(farm.phone_log)
	passed = passed and farm.phone_log.count("LIN: Your curlyhair is ready to come home.") == 1
	passed = passed and farm.skill_xp("taming") == initial + _xp("pet_feed_hen") + _xp("pet_quest_curlyhair")
	var details := "feed=%s, pets=%s, quest=%s, phone=%s" % [feed, farm.owned_pets(),
		farm.player_quest_state.get(farm.local_player_id, {}).get("a_small_companion", {}), farm.phone_log]
	_free(farm)
	return "" if passed else "Lin's quest should award the Curlyhair and the hen should react. " + details


func test_guest_curlyhair_has_one_sender_and_one_private_letter() -> String:
	var farm := _farm()
	farm.give_skill_xp("taming", farm.xp_for_level(2), GUEST)
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	farm.update_quests([GUEST])
	preload("res://tests/helpers/no_first_week.gd").back(week)
	farm.feed_bin["corn"] = 1
	farm.feed_animals("dome_hen", GUEST)
	for i: int in 2:
		farm.update_quests([GUEST], false)
	var body: String = "Your curlyhair is ready to come home."
	var letter: Callable = func(row: Dictionary) -> bool: return row.who == "Lin" and row.text == body
	var passed: bool = farm.phone_log.count("LIN: " + body) == 1 and farm.owned_pets(GUEST) == {"curlyhair": "quest"} \
		and Letters.of(farm, GUEST).filter(letter).size() == 1 and not Letters.of(farm, farm.local_player_id).any(letter)
	var late := _farm()
	var guest: bool = FarmCommands.guest
	var opened: bool = SaveGame.farm_open
	var packet: PackedByteArray = FarmSync.capture(farm)
	FarmCommands.guest = true
	var issue: String = FarmSync.join(packet, late)
	FarmCommands.guest = guest
	SaveGame.farm_open = opened
	passed = passed and issue == "" and not late.phone_replay_lines(99).has("LIN: " + body)
	_free(late)
	_free(farm)
	return "" if passed else "Lin should sign once, with a letter for the guest and no replay. " + issue


func test_optional_help_unlocks_and_awards_xp_once() -> String:
	var farm := _farm()
	farm.grant_pet("hen", "taming")
	farm.set_active_pet("hen")
	var passed: bool = farm.ask_pet_help() != "" and farm.skill_xp("taming") == 0
	farm.set_pet_help(true)
	passed = passed and farm.ask_pet_help().contains("Taming level")
	var required := farm.xp_for_level(Pets.training_level("pet_help_hen"))
	farm.give_skill_xp("taming", required, farm.local_player_id)
	passed = passed and farm.ask_pet_help() == "" and farm.ask_pet_help() != ""
	passed = passed and farm.skill_xp("taming") == required + _xp("pet_help_hen")
	_free(farm)
	return "" if passed else "Optional hints must be enabled, unlocked and award XP once a day."


func test_local_and_remote_followers_are_cosmetic_and_obey_area_gate() -> String:
	var previous := GameState.player_pets
	GameState.player_pets = {}
	var own := GameState.local_player_id
	var remote := "pet_test_remote"
	GameState.grant_pet("hen", "taming", own)
	GameState.grant_pet("crystal_weaver", "taming", remote)
	GameState.player_pets[own]["active"] = "hen"
	GameState.player_pets[remote]["active"] = "crystal_weaver"
	var stage := Node3D.new()
	GameState.get_tree().root.add_child(stage)
	var local_avatar := Node3D.new()
	var remote_avatar := Node3D.new()
	stage.add_child(local_avatar)
	stage.add_child(remote_avatar)
	remote_avatar.position.x = 10.0
	var targets := { own: local_avatar, remote: remote_avatar }
	var followers: Dictionary = {}
	PetFollower.sync(stage, followers, targets, WalkArea.get_area(MineCrawl.ID), 0.1)
	var passed: bool = followers.size() == 2 and followers[own].species_id == "hen" \
		and followers[remote].species_id == "crystal_weaver"
	passed = passed and followers[remote].position.distance_to(remote_avatar.position) < 2.0
	PetFollower.sync(stage, followers, targets, WalkArea.get_area(IceCrawl.ID), 0.1)
	passed = passed and followers.is_empty()
	stage.free()
	GameState.player_pets = previous
	return "" if passed else "A friendly area should show one follower beside each avatar, and ice should hide both."


func test_species_levels_agree_with_the_training_table() -> String:
	var problems: Array[String] = []
	for row: Dictionary in DataManager.get_records(&"pets", "species"):
		var id: String = row["id"]
		if Pets.is_bought(id):  # no level and no XP: tests/test_special_pets.gd
			continue
		var found := false
		for activity: String in ["tame", "quest", "rare"]:
			var source := Pets.source(activity, id)
			if Pets.source_exists(activity, id):
				found = true
				if Pets.training_level(source) != int(row["min_level"]):
					problems.append("%s: pets.json level %d, table %s is %d." % [id, row["min_level"], source, Pets.training_level(source)])
		if not found:
			problems.append("%s has no tame/quest/rare training row." % id)
	return "\n".join(problems)


func test_every_species_has_the_xp_sources_it_can_use() -> String:
	var problems: Array[String] = []
	for row: Dictionary in DataManager.get_records(&"pets", "species"):
		var id: String = row["id"]
		if Pets.is_bought(id):
			continue
		for field: String in ["min_level", "trust", "cost", "source_animals"]:
			if not row.has(field):
				problems.append("%s lacks its %s." % [id, field])
		var needs: Array[String] = ["pet", "outing"]
		if not row.get("reward_only", false):
			needs.append("tame")
		if row.has("help_id"):
			needs.append("help")
		if Pets.for_animal(row["source_animals"][0]) == id and not DataManager.get_record(&"animals", row["source_animals"][0], "groups").is_empty():
			needs.append("feed")
		if row.get("reward_only", false) and not (Pets.source_exists("quest", id) or Pets.source_exists("rare", id)):
			problems.append("%s is reward-only but has no quest or rare source." % id)
		for activity: String in needs:
			if not Pets.source_exists(activity, id):
				problems.append("%s lacks xp source %s." % [id, Pets.source(activity, id)])
		var model: String = row.get("model_path", "")
		if model != "" and not ResourceLoader.exists(model):
			problems.append("%s model %s is missing." % [id, model])
	return "\n".join(problems)


func test_grant_pet_refuses_a_quest_grant_without_an_xp_source() -> String:
	var farm := _farm()
	var refused := not farm.grant_pet("hen", "quest") and farm.owned_pets().is_empty()
	var allowed := farm.grant_pet("curlyhair", "quest")
	_free(farm)
	return "" if refused and allowed else "A quest grant needs its pet_quest_<species> source."


func test_a_departing_guest_loses_their_pets_with_the_farm_record() -> String:
	var farm := _farm()
	farm.grant_pet("hen", "taming", GUEST)
	farm.guest_ids["hash"] = GUEST
	var kept := farm.player_pets.has(GUEST)
	farm._forget_a_guest([farm.local_player_id] as Array[String])
	var gone := not farm.player_pets.has(GUEST)
	_free(farm)
	return "" if kept and gone else "A forgotten guest's pets are erased, not carried over."


func test_tame_prompt_never_overrides_and_goes_away_once_owned() -> String:
	var saved_groups: Dictionary = GameState.animal_groups.duplicate(true)
	var saved_pets: Dictionary = GameState.player_pets.duplicate(true)
	GameState.player_pets = {}
	var wa := WildAnimals.new()
	wa._build_groups()
	var spot: Vector3 = wa._groups["dome_hen"]["spot_pos"]
	var find_at: Vector3 = wa._groups["dome_hen"]["find_pos"]
	var problem := ""
	GameState.animal_groups["dome_hen"] = { "trust": 0, "fed_today": true, "unfed_streak": 0, "gifts": 0, "find_pending": false }
	if wa.interact_target(spot).get("kind", "") != "tame":
		problem = "A fed, untamed hen group should offer Tame."
	GameState.animal_groups["dome_hen"]["gifts"] = 2
	if problem == "" and wa.interact_target(spot).get("kind", "") != "collect":
		problem = "Collecting a gift must beat Tame."
	GameState.animal_groups["dome_hen"]["gifts"] = 0
	GameState.animal_groups["dome_hen"]["find_pending"] = true
	if problem == "" and wa.interact_target(find_at).get("kind", "") != "find":
		problem = "A pending find must beat Tame."
	GameState.animal_groups["dome_hen"]["find_pending"] = false
	GameState.grant_pet("hen", "taming")
	if problem == "" and not wa.interact_target(spot).is_empty():
		problem = "No prompt once the hen is owned: %s" % [wa.interact_target(spot)]
	wa.free()
	GameState.animal_groups = saved_groups
	GameState.player_pets = saved_pets
	return problem


func test_farm_commands_know_the_pet_actions_and_their_arguments() -> String:
	var problems: Array[String] = []
	var shapes := {
		&"tame_start": [["hen", "tame", 0], [1, "tame", 0]],
		&"tame_step": [[], [1]],
		&"tame_finish": [[800], ["800"]],
		&"tame_cancel": [[], [1]],
		&"set_active_pet": [["hen"], []],
		&"set_pet_help": [[true], ["yes"]],
		&"ask_pet_help": [[], ["extra"]],
	}
	for action: StringName in shapes:
		if not action in FarmCommands.ACTIONS:
			problems.append("%s missing from ACTIONS." % action)
			continue
		if FarmCommands.problem(action, shapes[action][0]) != "":
			problems.append("%s rejects good arguments: %s" % [action, FarmCommands.problem(action, shapes[action][0])])
		if FarmCommands.problem(action, shapes[action][1]) == "":
			problems.append("%s accepts bad arguments." % action)
	var was_guest := FarmCommands.guest
	var was_remote := FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = Callable()
	var bad: Variant = await FarmCommands.request(&"tame_start", [7, "tame", 0])
	var offline: Variant = await FarmCommands.request(&"tame_start", ["hen", "tame", 0])
	FarmCommands.guest = was_guest
	FarmCommands.remote = was_remote
	if not bad is Dictionary or bad.ok or bad.reason == "" or not offline is Dictionary or offline.ok or offline.reason == "":
		problems.append("A guest request must be refused with a reason, got %s / %s." % [bad, offline])
	return "\n".join(problems)


func test_tame_refusals() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	_park(farm, Vector3(900.0, 0.5, 900.0))
	if not Tamer.win(farm, "hen").contains("Approach"):
		problems.append("Far from the feeding spot should be refused.")
	_park(farm, WildAnimals.HOME_SPOTS.scrub)
	farm.credits = 0
	if not Tamer.win(farm, "hen").contains("CR") or farm.owned_pets().has("hen"):
		problems.append("Too little credit should be refused before any attempt.")
	if farm.skill_xp("taming") != 0:
		problems.append("A refused attempt must not pay XP.")
	if not Tamer.win(farm, "curlyhair").contains("reward"):
		problems.append("A reward-only species cannot be tamed.")
	farm.credits = 500
	farm.give_skill_xp("taming", farm.xp_for_level(int(Pets.species("cobalt_sentinel")["min_level"])), farm.local_player_id)
	if not Tamer.win(farm, "cobalt_sentinel").contains("enclosure"):
		problems.append("An enclosure species must be tamed in the lab enclosure.")
	if farm.credits != 500:
		problems.append("Refusals must not charge credits.")
	_free(farm)
	return "\n".join(problems)


func test_pet_save_roundtrips_through_json_and_rejects_malformed_records() -> String:
	var host := _farm()
	var loaded := _farm()
	host.grant_pet("hen", "taming", GUEST)
	host.grant_pet("curlyhair", "quest", GUEST)
	host.set_active_pet("hen", GUEST)
	host.set_pet_help(true, GUEST)
	host.pet_companion(GUEST)
	var parsed: Variant = JSON.parse_string(JSON.stringify(host.player_pets))
	var snapshot := host.farm_to_dict()
	snapshot["player_pets"] = parsed
	var problems: Array[String] = []
	var problem := loaded.farm_from_dict(snapshot)
	if problem != "" or loaded.active_pet(GUEST) != "hen" or not loaded.pet_help_enabled(GUEST):
		problems.append("A JSON-parsed pet record should load: '%s'." % problem)
	var cases := {
		"bad days key": func(r: Dictionary) -> void: r["days"]["tame_hen"] = 1,
		"invalid retired pet source": func(r: Dictionary) -> void: r["owned"]["retired_pet"] = 1,
		"invalid retired pet activity day": func(r: Dictionary) -> void: r["days"]["pet/retired_pet"] = -1,
		"non-bool help": func(r: Dictionary) -> void: r["help"] = "yes",
		"fractional day": func(r: Dictionary) -> void: r["days"]["pet/hen"] = 1.5,
	}
	for label: String in cases:
		var copy: Variant = JSON.parse_string(JSON.stringify(host.player_pets))
		cases[label].call(copy[GUEST])
		snapshot["player_pets"] = copy
		if loaded.farm_from_dict(snapshot) == "":
			problems.append("Accepted %s." % label)
	_free(host)
	_free(loaded)
	return "\n".join(problems)


func test_loading_removes_retired_pets_and_preserves_known_pet_data() -> String:
	var loaded := _farm()
	var snapshot := loaded.farm_to_dict()
	snapshot["player_pets"] = {
		GUEST: {
			"owned": { "hen": "taming", "rabbit": "taming", "retired_pet": "quest" },
			"active": "retired_pet",
			"help": true,
			"days": { "pet/hen": 2, "pet/retired_pet": 2, "outing/other_retired_pet": 3 },
		},
	}
	var problem := loaded.farm_from_dict(snapshot)
	var record: Dictionary = loaded.player_pets.get(GUEST, {})
	var expected := { "owned": { "hen": "taming", "rabbit": "taming" }, "active": "", "help": true, "days": { "pet/hen": 2 } }
	_free(loaded)
	if problem != "" or record != expected:
		return "Expected the known pet, help setting and activity to survive loading: %s %s." % [problem, record]
	return ""


func test_pets_shortcut_only_handles_input_when_toggling_the_panel() -> String:
	var player := GameState.local_player_id
	var previous_trips := GameState.shuttle_trips
	var previous_places := GameState.player_places
	var previous_areas: Dictionary = GameState._walkers().in_area
	var previous_blocked := RoverController.input_blocked
	GameState.shuttle_trips = {}
	GameState.player_places = { player: [MineDepth.ZONE, 0] }
	GameState._walkers().in_area = {}
	RoverController.input_blocked = false
	var viewport := SubViewport.new()
	GameState.get_tree().root.add_child(viewport)
	var panel := PetsUI.new()
	viewport.add_child(panel)
	var shortcut := InputEventKey.new()
	shortcut.keycode = KEY_F6
	shortcut.physical_keycode = KEY_F6
	shortcut.pressed = true
	viewport.push_input(shortcut)
	var ignored_away := not panel.visible and not viewport.is_input_handled()
	GameState.player_places[player] = [ZonePresence.DOME, 0]
	var other := Control.new()
	other.add_to_group(QuestsUI.MODAL_GROUP)
	viewport.add_child(other)
	viewport.push_input(shortcut)
	var ignored_modal := not panel.visible and not viewport.is_input_handled()
	other.free()
	viewport.push_input(shortcut)
	var opened := panel.visible and viewport.is_input_handled() and RoverController.input_blocked
	viewport.push_input(shortcut)
	var closed := not panel.visible and viewport.is_input_handled() and not RoverController.input_blocked
	viewport.free()
	GameState.shuttle_trips = previous_trips
	GameState.player_places = previous_places
	GameState._walkers().in_area = previous_areas
	RoverController.input_blocked = previous_blocked
	if not (ignored_away and ignored_modal and opened and closed):
		return "F6 should only consume input when opening or closing Pets (away %s, modal %s, opened %s, closed %s)." % [ignored_away, ignored_modal, opened, closed]
	return ""


func test_pet_home_allowed_with_a_pet_bed_area() -> String:
	var farm := _farm()
	var area := WalkArea.get_area(MineCrawl.ID)
	var was := area.pet_bed
	var id := farm.local_player_id
	farm.walkers_node.in_area[id] = { "area": MineCrawl.ID }
	var without := farm.pet_home_allowed()
	area.pet_bed = true
	var with_bed := farm.pet_home_allowed()
	farm.shuttle_trips[id] = {}
	var on_trip := farm.pet_home_allowed()
	area.pet_bed = was
	_free(farm)
	return "" if (not without and with_bed and not on_trip) else "A pet bed in a pet-friendly area allows swapping (without %s, bed %s, trip %s)." % [without, with_bed, on_trip]


func test_follower_is_hidden_for_a_player_on_a_shuttle_trip() -> String:
	var previous := GameState.player_pets
	var previous_trips := GameState.shuttle_trips
	GameState.player_pets = {}
	GameState.shuttle_trips = {}
	var own := GameState.local_player_id
	GameState.grant_pet("hen", "taming", own)
	GameState.player_pets[own]["active"] = "hen"
	var stage := Node3D.new()
	GameState.get_tree().root.add_child(stage)
	var avatar := Node3D.new()
	stage.add_child(avatar)
	var followers: Dictionary = {}
	var area := WalkArea.get_area(MineCrawl.ID)
	PetFollower.sync(stage, followers, { own: avatar }, area, 0.1)
	var shown := followers.size() == 1
	GameState.shuttle_trips[own] = {}
	PetFollower.sync(stage, followers, { own: avatar }, area, 0.1)
	var hidden := followers.is_empty()
	stage.free()
	GameState.player_pets = previous
	GameState.shuttle_trips = previous_trips
	return "" if shown and hidden else "A shuttle trip should hide the companion (shown %s, hidden %s)." % [shown, hidden]


## A bought companion on the farm, m: its lowest corner and size, and the middle of its eyes. It faces -Z.
const DRAWN: Dictionary[String, Array] = {
	"two_rats": [AABB(Vector3(-0.421, 0.000, -0.579), Vector3(0.859, 0.377, 1.465)), Vector3(0.013, 0.264, -0.307), 4],
	"tortoise": [AABB(Vector3(-0.361, 0.000, -0.708), Vector3(0.723, 0.581, 1.261)), Vector3(0.000, 0.385, -0.637), 2],
	"robot_vacuum": [AABB(Vector3(-0.438, 0.000, -0.446), Vector3(0.885, 0.455, 0.876)), Vector3(0.002, 0.266, -0.304), 2],
}


func test_bought_companions_have_their_size_and_face_forward() -> String:
	var problems: PackedStringArray = []
	for id: String in ["two_rats", "tortoise", "robot_vacuum"]:
		var pet := PetFollower.model(id) as PetModel
		var box := AABB()
		var eyes: Array[Vector3] = []
		var triangles: int = 0
		for part: Node in pet.find_children("*", "MeshInstance3D", true, false):
			var mesh := part as MeshInstance3D
			var at := Transform3D.IDENTITY
			var up: Node3D = mesh
			while up != null:
				at = up.transform * at
				up = up.get_parent() as Node3D
			triangles += mesh.mesh.get_faces().size() / 3
			var own: AABB = at * mesh.get_aabb()
			box = own if box.size == Vector3.ZERO else box.merge(own)
			if (mesh.material_override as StandardMaterial3D).albedo_color == PetModel.EYE:
				eyes.append(at.origin)
		if triangles > 5000:
			problems.append("%s has %d triangles, over the limit of 5000." % [id, triangles])
		var middle := Vector3.ZERO
		for eye: Vector3 in eyes:
			middle += eye / eyes.size()
		var want: Array = DRAWN.get(id, [AABB(), Vector3.ZERO, 0])
		if box.position.distance_to(want[0].position) > 0.01 or box.end.distance_to(want[0].end) > 0.01 or middle.distance_to(want[1]) > 0.01 or eyes.size() != want[2]:
			problems.append("%s is drawn at %s with %d eyes at %s, wanted %s." % [id, box, eyes.size(), middle, want])
		pet.free()
	return "\n".join(problems)


func test_both_vacuum_shines_break_the_pupil_surface() -> String:
	var pet := PetModel.make("robot_vacuum")
	var body := pet.get_node("Body") as MeshInstance3D
	var arrays: Array = body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var seen: int = 0
	for child: Node in pet.get_children():
		var eye := child as MeshInstance3D
		if eye == null or (eye.material_override as StandardMaterial3D).albedo_color != PetModel.EYE:
			continue
		var radius: float = eye.scale.x * 0.5
		for i: int in points.size():
			var offset: Vector3 = points[i] - eye.position
			var raised: float = offset.length() - radius
			if absf(colors[i].r - PetModel.SHINE.r) < 0.005 and offset.y > 0 and offset.z < 0 and raised > 0.002 and raised < 0.004:
				seen += 1
				break
	pet.free()
	return "" if seen == 2 else "Only %d vacuum pupils have a raised shine." % seen


func test_the_sell_key_does_nothing_while_pets_is_open() -> String:
	return await preload("res://tests/test_photo_mode.gd").new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		farm._bram_bay.rover_inside = true
		GameState.harvest_bin = [{ "crop_id": "dust_turnip", "in_spec": true }] as Array[Dictionary]
		var panel: PetsUI = farm.find_children("*", "PetsUI", true, false)[0]
		var sell := InputEventAction.new()
		sell.action = &"sell_lin"
		sell.pressed = true
		panel.visible = true
		farm._unhandled_input(sell)
		if GameState.harvest_bin.size() != 1:
			return "The bin was sold behind the Pets panel."
		panel.visible = false
		farm._unhandled_input(sell)
		return "" if GameState.harvest_bin.is_empty() else "With Pets shut the key must still sell.")
