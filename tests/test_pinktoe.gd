extends RefCounted
## Slice 1248: the pinktoe, a real tree dweller Kestrel sells on flare nights. She has all that the
## other kinds have, from the same tables, and an old save comes back with all of its own unchanged.

const PINK: String = "pinktoe"
const ONLY_PINK: Array[String] = [PINK]
const HOST: String = GameState.HOST_PLAYER_ID
const GUEST: String = "player_2"
const BUY: StringName = &"buy_kestrel_spider"
const Silk: GDScript = preload("res://tests/test_silk_quests.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")

var G := preload("res://tests/test_guest_tanks.gd").new()


func test_kestrel_sells_one_to_host_and_guest_and_she_gives_silk() -> String:
	for player: String in [HOST, GUEST]:
		var problem: String = Silk.new()._with_farm(24, func(farm: GameStateScript, commands: Node) -> String:
			farm.credits = 5000
			farm.crystal_ore = 9
			var said: String = commands.execute(player, BUY, [PINK])
			if said != "" or not farm.is_caught(PINK):
				return "%s could not buy her: %s" % [player, said]
			if farm.credits != 4650 or farm.crystal_ore != 8 or farm.enclosure_origins.get(PINK) != GameState.KESTREL_ORIGIN:
				return "The price or her origin is wrong: %d CR, %d ore." % [farm.credits, farm.crystal_ore]
			if commands.execute(player, BUY, [PINK]) == "":
				return "She was sold twice."
			var spun: String = Silk.new()._spin(farm, commands, PINK, 1)
			return spun if spun != "" or farm.whole_spools_of(StringName(PINK)) == 1 else "Her tank gave no spool of her silk.")
		if problem != "":
			return problem
	return ""


func test_she_has_what_every_kind_has() -> String:
	if GameState.CATCHABLE.back() != StringName(PINK):
		return "A new kind goes last, so the order of the others stays."
	if TankRoom.habit_of(PINK) != TankRoom.Habit.TREE:
		return "She lives in a tall tree home."
	for form: int in [PlushLooks.Form.ADULT, PlushLooks.Form.MALE, PlushLooks.Form.YOUNG]:
		if PlushLooks.build(PINK, form, PlushSpider.material()).mesh == null:
			return "No plush look for form %d." % form
	return await G._dome(func(dome: Node) -> String:
		var tank: Terrarium = G._tanks(dome)[PINK]
		if not tank.visible or not inspect_on(tank):
			return "Her tank must be there and answer a click."
		GameState.enclosures.erase(PINK)
		GameState.enclosures_changed.emit()
		return "" if not tank.visible and not inspect_on(tank) else "Her tank must wait for her.", ONLY_PINK)


func inspect_on(tank: Terrarium) -> bool:
	return GuestTanks.inspect_of(tank).enabled


## A save from before her: the same farm with and without the kind known gives the same animals, silk,
## homes and choices, and nothing of hers.
func test_an_old_save_keeps_every_animal_and_gains_none() -> String:
	return G._with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		for species: StringName in GameState.CATCHABLE:
			if species != StringName(PINK):
				farm.catch_species(String(species))
				farm.enclosures[String(species)]["molt_progress"] = 0.4
		farm.pairing_state["slings"] = { "curlyhair": 7 }
		var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if var_to_str(old).contains(PINK):
			return "A farm without her must not write her down."
		var back: GameStateScript = GameStateScript.new()
		back.build_registry()
		var said: String = back.farm_from_dict(old.duplicate(true))
		var again: Dictionary = bytes_to_var(var_to_bytes(back.farm_to_dict()))
		var problem: String = said
		for key: Variant in old:
			if str(key).contains("enclosure") or str(key).contains("pairing") or str(key).contains("spool") or str(key).contains("decor") or str(key).contains("substrate"):
				if var_to_str(old[key]) != var_to_str(again.get(key)):
					problem = "%s changed in the load." % key
		if problem == "" and back.is_caught(PINK):
			problem = "She came from nowhere."
		if problem == "" and back.enclosures.size() != GameState.CATCHABLE.size() - 1:
			problem = "%d animals after the load." % back.enclosures.size()
		if problem == "" and not back.catch_species(PINK, GameState.KESTREL_ORIGIN):
			problem = "An old farm must be able to keep her."
		var with_her: Dictionary = bytes_to_var(var_to_bytes(back.farm_to_dict()))
		var third: GameStateScript = GameStateScript.new()
		third.build_registry()
		third.farm_from_dict(with_her)
		if problem == "" and not third.is_caught(PINK):
			problem = "She was lost in the save."
		third.free()
		back.free()
		return problem)
