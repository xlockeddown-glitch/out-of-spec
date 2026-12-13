extends RefCounted

const Farm := preload("res://scripts/autoload/GameState.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const GUEST := "player_2"


func _farm() -> Farm:
	var farm := Farm.new()
	farm.build_registry()
	farm.set_world_seed(327)
	farm.credits = 500
	farm.walkers_node = Walkers.new()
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
	var shy := farm.tame("hen")
	var passed: bool = shy.contains("shy") and farm.owned_pets().is_empty() and farm.credits == initial - cost
	passed = passed and farm.skill_xp("taming") == _xp("pet_tame_hen")
	passed = passed and farm.tame("hen").contains("tomorrow") and farm.credits == initial - cost
	farm._ensure_animal_state("dome_hen")["trust"] = int(Pets.species("hen")["trust"])
	GameClock.elapsed_days += 1.0
	var tamed := farm.tame("hen")
	passed = passed and tamed == "" and farm.owned_pets().get("hen") == "taming"
	passed = passed and farm.skill_xp("taming") == 2 * _xp("pet_tame_hen") and farm.credits == initial - 2 * cost
	GameClock.elapsed_days = clock
	_free(farm)
	return "" if passed else "Expected a paid shy attempt, daily limit, then successful taming, with XP for both."


func test_species_unlock_by_taming_level() -> String:
	var farm := _farm()
	_park(farm, WildAnimals.HOME_SPOTS.gulch)
	farm._ensure_animal_state("dome_rabbit")["trust"] = int(Pets.species("rabbit")["trust"])
	var level := int(Pets.species("rabbit")["min_level"])
	var restricted := farm.tame("rabbit").contains("Taming level")
	farm.give_skill_xp("taming", farm.xp_for_level(level), farm.local_player_id)
	var passed: bool = restricted and farm.tame("rabbit") == "" and farm.owned_pets().has("rabbit")
	_free(farm)
	return "" if passed else "Reaching the required level should unlock rabbit taming."


func test_own_several_and_swap_one_at_home() -> String:
	var farm := _farm()
	farm.grant_pet("hen", "quest")
	farm.grant_pet("rabbit", "quest")
	farm.grant_pet("hen", "quest")
	farm.grant_pet("goat", "quest", GUEST)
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
	var allowed := WalkArea.get_area(MineCrawl.ID)
	var passed: bool = farm.pet_out_allowed(allowed)
	for area_id: String in [IceCrawl.ID, OlympusCrawl.ID, VallesCrawl.ID, VentMaze.ID]:
		var blocked := WalkArea.get_area(area_id)
		passed = passed and not blocked.allows_pets() and not farm.pet_out_allowed(blocked)
		farm.visit_walk_area(area_id, farm.local_player_id)
	passed = passed and farm.skill_xp("taming") == 0
	farm.visit_walk_area(allowed.id, farm.local_player_id)
	farm.visit_walk_area(allowed.id, farm.local_player_id)
	passed = passed and farm.skill_xp("taming") == _xp("pet_outing_hen")
	_free(farm)
	return "" if passed else "Only pet-friendly areas allow companions and pay outing XP once per day."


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
	host.grant_pet("hen", "quest", GUEST)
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
		if (seen.is_empty() and level != 1) or (not seen.is_empty() and level - prior not in range(2, 6)):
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
	farm.update_quests(present)
	farm.feed_bin["corn"] = 1
	var feed := farm.feed_animals("dome_hen")
	farm.update_quests(present, false)
	var passed: bool = feed == "" and farm.owned_pets().get("curlyhair") == "quest"
	passed = passed and "Bok!" in "\n".join(farm.phone_log)
	passed = passed and farm.skill_xp("taming") == initial + _xp("pet_feed_hen") + _xp("pet_quest_curlyhair")
	var details := "feed=%s, pets=%s, quest=%s, phone=%s" % [feed, farm.owned_pets(),
		farm.player_quest_state.get(farm.local_player_id, {}).get("a_small_companion", {}), farm.phone_log]
	_free(farm)
	return "" if passed else "Lin's quest should award the Curlyhair and the hen should react. " + details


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
