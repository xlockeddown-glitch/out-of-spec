extends RefCounted
## Kestrel's page PETS (SpecialPets): who sells what, the money, companions that no wild animal, level
## or XP stands behind, the save, a guest, and show tarantulas that are no enclosures.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const Walkers: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const ME: String = "player_1"
const GUEST: String = "player_2"
const COMPANIONS: Array[String] = ["two_rats", "tortoise", "robot_vacuum"]
const SPIDERS: Array[String] = ["goliath_birdeater", "gooty_sapphire", "greenbottle_blue"]


func _make() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.local_player_id = ME
	gs.credits = 100000
	gs.walkers_node = Walkers.new()
	gs.player_places[ME] = [ZonePresence.FARM, 0]
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	return gs


func _free(gs: Node) -> void:
	gs.walkers_node.free()
	gs.free()


func _with(body: Callable) -> String:
	var gs: Node = _make()
	var said: Variant = body.call(gs)
	_free(gs)
	return said if said is String else "The test stopped early or did not return a String."


func test_the_page_is_three_companions_and_three_tarantulas() -> String:
	var problems: PackedStringArray = []
	if SpecialPets.ids() != COMPANIONS + SPIDERS:
		problems.append("The page has %s." % [SpecialPets.ids()])
	for id: String in SpecialPets.ids():
		if SpecialPets.price(id) < 1000 or SpecialPets.title(id) == id or SpecialPets.blurb(id).length() < 30:
			problems.append("%s needs a name, a dear price and a few words." % id)
	for id: String in SPIDERS:
		var row: Dictionary = SpecialPets.row(id)
		if str(row["source"]).count("\"") < 2 or not str(row["habit"]) in ["ground", "tree", "both"]:
			problems.append("%s: where do her facts come from, and how does she live?" % id)
		if not DataManager.get_record(GameState.SPECIES_TABLE, StringName(id)).is_empty():
			problems.append("%s must not be a species of the farm's own: that is what spins and breeds." % id)
	return "\n".join(problems)


func test_money_buys_each_of_them_once() -> String:
	return _with(func(gs: Node) -> String:
		for id: String in SpecialPets.ids():
			var price: int = SpecialPets.price(id)
			gs.credits = price - 1
			if gs.buy_pet(id, ME) == "" or gs.credits != price - 1 or SpecialPets.is_owned(gs, id, ME):
				return "%s: one credit short buys nothing and takes nothing." % id
			gs.credits = price
			if gs.buy_pet(id, ME) != "" or gs.credits != 0 or not SpecialPets.is_owned(gs, id, ME):
				return "%s: the exact price buys it, %d CR left." % [id, gs.credits]
			gs.credits = 100000
			if gs.buy_pet(id, ME) == "" or gs.credits != 100000:
				return "%s: the second one must be refused for free." % id
		if gs.buy_pet("hen", ME) == "" or gs.buy_pet("curlyhair", ME) == "" or gs.buy_pet("a_moon", ME) == "" or gs.credits != 100000:
			return "Only what is on the page is for sale."
		return "")


func test_a_companion_is_yours_and_a_tarantula_is_the_farms() -> String:
	return _with(func(gs: Node) -> String:
		gs.buy_pet("tortoise", GUEST)
		if not gs.owned_pets(GUEST).has("tortoise") or gs.owned_pets(ME).has("tortoise"):
			return "The one who asks gets the companion, and nobody else."
		if gs.buy_pet("tortoise", ME) != "" or not gs.owned_pets(ME).has("tortoise"):
			return "Everyone may have a tortoise of their own."
		gs.buy_pet("gooty_sapphire", GUEST)
		if str(gs.show_tarantulas["gooty_sapphire"]["by"]) != GUEST or gs.buy_pet("gooty_sapphire", ME) != SpecialPets.line("owned_tarantula"):
			return "She is the farm's, whoever paid."
		return "" if SpecialPets.bought_text(gs, "gooty_sapphire").contains("Bought by") else "It says who bought her.")


## Everything that walks over the pets must cope with one that has no animal, no level and no XP source.
func test_a_companion_comes_out_and_pays_no_taming_xp() -> String:
	return _with(func(gs: Node) -> String:
		for id: String in COMPANIONS:
			if gs.tame(id, ME) != SpecialPets.line("not_tamed") or gs.owned_pets(ME).has(id):
				return "%s is bought, not tamed: %s" % [id, gs.tame(id, ME)]
			for activity: String in ["tame", "pet", "help", "outing", "feed", "quest", "rare"]:
				if Pets.source_exists(activity, id):
					return "%s must pay no XP for %s." % [id, activity]
			gs.buy_pet(id, ME)
		if Pets.for_animal("dome_hen") != "hen" or Pets.for_animal("") != "" or gs.grant_pet("two_rats", "quest", GUEST) or gs.grant_pet("two_rats", "rare", GUEST):
			return "The animals still find their pets, and nobody is given one of these for a quest."
		for level: int in [1, 99]:
			gs.give_skill_xp("taming", maxi(gs.xp_for_level(level), 1), ME)
			var before: Dictionary = gs.player_skill_xp.duplicate(true)
			for id: String in COMPANIONS:
				if gs.set_active_pet(id, ME) != "" or gs.active_pet(ME) != id:
					return "%s must come out." % id
				if gs.pet_companion(ME) != "" or gs.pet_companion(ME) != "":
					return "%s can be petted, as often as you like." % id
				gs.set_pet_help(true, ME)
				if gs.ask_pet_help(ME) == "":
					return "%s has no hints to give." % id
				gs.visit_walk_area(IceCrawl.ID, ME)
				gs.pet_quest_complete(ME)
			var own: Dictionary = gs.player_skill_xp[ME]
			if int(own["taming"]) != int(before[ME]["taming"]):
				return "At level %d they paid %d Taming XP." % [level, int(own["taming"]) - int(before[ME]["taming"])]
		return "" if gs.set_active_pet("", ME) == "" and gs.active_pet(ME) == "" else "It must go home again.")


func test_the_notebook_shows_a_bought_one_only_once_it_is_yours() -> String:
	return _with(func(gs: Node) -> String:
		var before: Array[Dictionary] = Notebook._pets(gs, ME)
		gs.buy_pet("two_rats", ME)
		var after: Array[Dictionary] = Notebook._pets(gs, ME)
		if after.size() != before.size() + 1 or Notebook._pets(gs, GUEST).size() != before.size():
			return "The page may not ask for what only money buys: %d, then %d rows." % [before.size(), after.size()]
		return "" if after.back()["id"] == "two_rats" and after.back()["found"] else "The rats' row: %s" % after.back())


func test_a_farm_goes_through_a_file_with_them() -> String:
	var gs: Node = _make()
	var next: Node = _make()
	for id: String in SpecialPets.ids():
		gs.buy_pet(id, ME)
	gs.set_active_pet("robot_vacuum", ME)
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var problem: String = next.farm_dict_problem(data)
	if problem == "":
		next.farm_from_dict(data)
		if next.show_tarantulas != gs.show_tarantulas or next.owned_pets(ME) != gs.owned_pets(ME) or next.active_pet(ME) != "robot_vacuum":
			problem = "Got %s and %s." % [next.show_tarantulas, next.player_pets]
	data.erase("show_tarantulas")
	if problem == "":
		problem = next.farm_dict_problem(data)
	if problem == "":
		next.farm_from_dict(data)
		problem = "" if next.show_tarantulas.is_empty() else "An older save has none."
	_free(gs)
	_free(next)
	return problem


func test_a_damaged_save_is_refused_and_an_unknown_one_dropped() -> String:
	for bad: Variant in [[], "x", { 3: {} }, { "gooty_sapphire": 1 }, { "gooty_sapphire": { "by": 2, "day": 1 } }, { "gooty_sapphire": { "by": "a", "day": "b" } }]:
		if SpecialPets.saved_problem(bad) == "":
			return "A damaged save must be refused: %s" % [bad]
	var good: Dictionary = { "gooty_sapphire": { "by": ME, "day": 62, "more": 1 }, "gone": { "by": "", "day": 0 }, "two_rats": { "by": ME, "day": 1 } }
	if SpecialPets.saved_problem(good) != "" or SpecialPets.clean(good) != { "gooty_sapphire": { "by": ME, "day": 62 } }:
		return "Only the tarantulas this game knows stay: %s" % SpecialPets.clean(good)
	return _with(func(gs: Node) -> String:
		var data: Dictionary = gs.farm_to_dict()
		data["show_tarantulas"] = { "gooty_sapphire": 1 }
		return "" if gs.farm_dict_problem(data).contains("show_tarantulas") else "The farm must refuse the file: '%s'" % gs.farm_dict_problem(data))


func test_a_guest_buys_through_the_host_and_sees_the_same() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	var guest: Node = _make()
	var was_guest: bool = FarmCommands.guest
	var open: bool = SaveGame.farm_open
	var before: int = gs.credits
	var problem: String = ""
	if commands.execute(GUEST, &"buy_pet", [7]) == "" or commands.execute(GUEST, &"buy_pet", []) == "":
		problem = "A wrong request must be refused."
	elif commands.execute(GUEST, &"buy_pet", ["two_rats"]) != "" or commands.execute(GUEST, &"buy_pet", ["greenbottle_blue"]) != "":
		problem = "A guest buys from the shared wallet."
	elif gs.credits != before - SpecialPets.price("two_rats") - SpecialPets.price("greenbottle_blue"):
		problem = "Each is paid for once."
	elif not gs.owned_pets(GUEST).has("two_rats") or gs.owned_pets(ME).has("two_rats") or str(gs.show_tarantulas["greenbottle_blue"]["by"]) != GUEST:
		problem = "The rats are the guest's, and so is the plate."
	FarmCommands.guest = true
	if problem == "":
		problem = FarmSync.join(FarmSync.capture(gs), guest)
	if problem == "" and (guest.show_tarantulas != gs.show_tarantulas or not guest.owned_pets(GUEST).has("two_rats")):
		problem = "Joining brings what the host has: %s." % guest.show_tarantulas
	var told: Array[int] = [0]
	guest.show_tarantulas_changed.connect(func() -> void: told[0] += 1)
	FarmCommands.guest = false
	gs.buy_pet("goliath_birdeater", ME)
	FarmCommands.guest = true
	if problem == "":
		problem = FarmSync.update(FarmSync.capture(gs), guest)
	if problem == "" and (told[0] != 1 or not guest.show_tarantulas.has("goliath_birdeater")):
		problem = "A sale reaches the guest and shows, told %d times." % told[0]
	if problem == "" and (guest.buy_pet("gooty_sapphire", GUEST) != "" or guest.show_tarantulas.has("gooty_sapphire")):
		problem = "A guest's own farm sells nothing by itself."
	FarmCommands.guest = was_guest
	SaveGame.farm_open = open
	_free(guest)
	_free(gs)
	commands.free()
	return problem


func test_it_is_asked_for_on_foot_and_as_a_passenger() -> String:
	return "" if &"buy_pet" in Walkers.ON_FOOT and &"buy_pet" in Walkers.WHILE_RIDING else "The list opens there, so its button must work there."


## Two farms that differ only in the three show tarantulas, ten days on: everything else a save holds
## is the same, so they add nothing to silk, molts, breeding, climate, chores or the audit.
func test_show_tarantulas_change_nothing_on_the_farm() -> String:
	var held: float = GameClock.elapsed_days
	var farms: Array[Node] = [_make(), _make()]
	for id: String in SPIDERS:
		farms[1].buy_pet(id, ME)
	farms[1].credits = farms[0].credits
	# Three sales are three lines on the phone.
	farms[1].phone_count = farms[0].phone_count
	farms[1].phone_log.assign(farms[0].phone_log)
	var saved: Array[Dictionary] = []
	for gs: Node in farms:
		GameClock.elapsed_days = held
		gs.catch_species("cobalt_sentinel")
		for day: int in 10:
			GameClock.elapsed_days += 1.0
			gs._tick_enclosures(1.0)
		gs._run_audit(GameClock.get_day_index())
		saved.append(gs.farm_to_dict())
	GameClock.elapsed_days = held
	var problem: String = "" if saved[1]["show_tarantulas"].size() == 3 and not saved[0]["audit_log"].is_empty() else "Test setup: three bought, and an audit."
	for field: String in saved[0]:
		if field != "show_tarantulas" and str(saved[0][field]) != str(saved[1][field]):
			problem = "They changed %s." % _first_difference(str(saved[0][field]), str(saved[1][field]), field)
	for id: String in SPIDERS:
		if farms[1].is_caught(id) or farms[1].catch_species(id) or not is_nan(farms[1].enclosure_humidity(id)):
			problem = "%s is no enclosure, and can't become one." % id
		elif id in Pairing.mothers(farms[1]) or farms[1].start_pairing(id, 25.0, 60.0) == "":
			problem = "%s can't be bred." % id
	for gs: Node in farms:
		_free(gs)
	return problem


func test_each_companion_walks_with_its_own_model() -> String:
	var stage := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	var kept: Dictionary = GameState.player_pets
	var problem: String = ""
	for id: String in COMPANIONS:
		GameState.player_pets = { ME: { "owned": { id: SpecialPets.BOUGHT }, "active": id, "help": false, "days": {} } }
		var target := Node3D.new()
		stage.add_child(target)
		var followers: Dictionary = {}
		for i: int in 6:
			target.position.x += 0.4
			PetFollower.sync(stage, followers, { ME: target }, null, 0.1)
		var follower: PetFollower = followers.get(ME)
		if follower == null or not follower._visual is PetModel or (follower._visual as PetModel).id != id:
			problem = "%s must walk as itself." % id
			break
		var pet: PetModel = follower._visual
		if pet.pace != 1.0 or follower._visual.position.y > 0.09 * pet.hop + 0.001:
			problem = "%s: pace %f, %f m off the ground." % [id, pet.pace, follower._visual.position.y]
		var box := AABB()
		for part: Node in pet.find_children("*", "MeshInstance3D", true, false):
			var mesh := part as MeshInstance3D
			box = box.merge(pet.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb())
		if box.position.y < -0.02 or box.position.y > 0.02 or absf(box.end.y - pet.tall_m) > 0.05 or maxf(box.size.x, box.size.z) > pet.wide_m + 0.08:
			problem = "%s stands on the ground and is as large as it says: %s, %f by %f." % [id, box, pet.wide_m, pet.tall_m]
	stage.free()
	GameState.player_pets = kept
	return problem


func _first_difference(without: String, with: String, field: String) -> String:
	var at: int = 0
	while at < mini(without.length(), with.length()) and without[at] == with[at]:
		at += 1
	return "%s: ...%s, with them ...%s" % [field, without.substr(maxi(at - 60, 0), 120), with.substr(maxi(at - 60, 0), 120)]
