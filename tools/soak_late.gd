extends RefCounted
## What an old farm has to do, for the farmers of the long machine-played test: the kitchen, the trays,
## the workshop, the house, the pairing tank, gifts, pets, building, fuel cans, a fourth robot, the
## Larder on Phobos and the stories that open late. And dress(), which gives a farm an old hand's skills.
## Like the rest of the farmer it acts only through FarmCommands. A number a player reads off a dial is
## read from the farm; a true value a player never sees is not used.

## The day a farm is brought to when it is younger, and what `late` lifts by hand. The skill levels open
## everything the commands ask for; the lab level opens the fourth robot,
## robot paint and the deepest ice.
const LATE_DAY: int = 60
const LATE_SKILL: int = 96
const LATE_SKILLS: Array[String] = ["cooking", "mechanics", "trading", "hydroponics", "fabrication", "building", "decorating", "taming", "robotics"]
const LATE_LAB: int = 94
const LATE_TRUST: int = 80
## Stories this file knows how to play to their end, by the first word of their commands.
const STORIES: Array[String] = ["second_", "star_", "hut_", "maybe_", "recal_", "walk_in_", "on_behalf_", "credential_", "transfer_"]


# --- An old farm ------------------------------------------------------------------

## Makes the open farm an old one, through the game's own awards. Says what it had to lift, by name:
## [before, after]. Quests, records and money stay as they were played.
static func dress(who: String) -> Dictionary:
	var lifted: Dictionary = {}
	while GameClock.get_day_index() < LATE_DAY:
		GameClock.skip_to_next_morning()
	lifted = dress_player(who)
	var before: int = GameState.lab_level()
	if before < LATE_LAB:
		GameState.give_lab_xp(GameState.xp_for_level(LATE_LAB) - GameState.lab_xp)
		lifted["lab level"] = [before, GameState.lab_level()]
	before = GameState.credibility
	if before < LATE_TRUST:
		GameState.change_credibility(LATE_TRUST - before, "")
		lifted["trust"] = [before, GameState.credibility]
	GameState.update_quests()
	return lifted


static func dress_player(who: String) -> Dictionary:
	var lifted: Dictionary = {}
	for skill: String in LATE_SKILLS:
		var before: int = GameState.skill_level(skill, who)
		if before < LATE_SKILL:
			GameState.give_skill_xp(skill, GameState.xp_for_level(LATE_SKILL) - GameState.skill_xp(skill, who), who)
			lifted[skill] = [before, GameState.skill_level(skill, who)]
	return lifted


# --- The dome ---------------------------------------------------------------------

## Cooks up to three dishes from what is in the house, those never cooked first. Before the harvest is sold.
static func kitchen(farmer: RefCounted) -> void:
	var can: Array = Cooking.recipe_ids().filter(func(id: String) -> bool:
		return Cooking.status(GameState, farmer.who, id) == "known" and Cooking.shortage(GameState, farmer.who, Cooking.recipe(id)) == "")
	if can.is_empty() or not await farmer.to_dome():
		return
	can.sort_custom(func(a: String, b: String) -> bool:
		return [Cooking.cooked_count(GameState, farmer.who, a), a] < [Cooking.cooked_count(GameState, farmer.who, b), b])
	for id: String in can.slice(0, 3):
		if Cooking.mastered(GameState, farmer.who, id):
			await farmer.act(&"cook_dish", [id])
			continue
		var turn: Variant = await farmer.ask(&"cook_start", [id, MinigameSettings.Mode.OFF])
		if farmer.did(turn):
			await farmer.act(&"cook_finish", [turn.ticket, CookingBar.OFF_SCORE])


## A plate for whoever is in the dome too, one on the stand, one kept for a gift. The rest is eaten.
static func plates(farmer: RefCounted) -> void:
	var held: Dictionary = GameState.dishes_held.get(farmer.who, {})
	for i: int in 600 if CoopSession.players.size() > 1 and not held.is_empty() and not farmer.tally.has(&"give_dish") else 0:
		if not GameState.plate_friends(farmer.who).is_empty():  # once, it waits a while for the friend to come in
			break
		await farmer.commands.get_tree().process_frame
	for friend: String in GameState.plate_friends(farmer.who):
		if not held.is_empty():
			await farmer.act(&"give_dish", [str(held.keys()[0]), friend])
	for dish: Variant in held.keys():
		if held.size() > 1:
			await farmer.act(&"eat_dish", [str(dish)])


## Every tray the level opens is picked, planted with what it may grow, and tended while it grows.
static func trays(farmer: RefCounted) -> void:
	var level: int = GameState.skill_level("hydroponics", farmer.who)
	var may: Callable = func(row: Dictionary) -> bool: return int(row["min_level"]) <= level
	var crops: Array = DataManager.get_records(&"hydro_crops", "crops").filter(may)
	var treatments: Array = DataManager.get_records(&"hydro_crops", "treatments").filter(may)
	for slot: int in HydroRules.slot_count(level):
		var tray: Dictionary = HydroRules.tray(GameState, slot)
		if HydroRules.is_ready(tray, GameClock.get_day_index()):
			await farmer.act(&"hydro_harvest", [slot])
			tray = {}
		for i: int in crops.size() if tray.is_empty() else 0:
			var crop: Dictionary = crops[posmod(GameClock.get_day_index() + slot + i, crops.size())]
			var needs := HydroRules.needs(GameState, crop)
			if HydroRules.shortage(GameState, needs) == "" and await farmer.act(&"hydro_plant", [slot, str(crop["id"]), int(needs.get(HydroRules.SEED, 0))]):
				break
		tray = HydroRules.tray(GameState, slot)
		if tray.is_empty() or HydroRules.is_ready(tray, GameClock.get_day_index()):
			continue
		for treatment: Dictionary in treatments:
			if not str(treatment["id"]) in HydroRules.tended(tray):
				await farmer.act(&"hydro_tend", [slot, str(treatment["id"])])


## The trader's lines the level opens, in amounts that come to something.
static func trader(farmer: RefCounted) -> void:
	var level: int = GameState.skill_level("trading", farmer.who)
	for line: Dictionary in DataManager.get_records(&"trade_rates", "lines"):
		if int(line["min_level"]) > level:
			continue
		var stock: int = TradeRules.stock(GameState, str(line["good"]))
		if line["kind"] == "buy":
			if farmer.money() > farmer.KEEP_CR * 2 and stock < 10:
				await farmer.act(&"trade_buy", [str(line["id"]), 3])
		elif stock > 1:
			await farmer.act(StringName("trade_%s" % line["kind"]), [str(line["id"]), ceili(mini(stock, 20) / 2.0)])


## The bench keeps three kinds of gear going. An upgrade is asked for only when its parts are made.
static func workshop(farmer: RefCounted) -> void:
	var rover: String = GameState.rover_for(farmer.who)
	for target: String in ["rover", "suit", "robot"]:
		if MechRules.condition(GameState, target, rover if target == "rover" else "") < MechRules.GOOD_AT:
			await farmer.act(&"mech_repair", [target, rover if target == "rover" else ""])
	for upgrade: Dictionary in DataManager.get_records(&"upgrades", "upgrades"):
		if MechRules.problem(GameState, upgrade, farmer.who, false) == "":
			await farmer.act(&"mech_upgrade", [str(upgrade["target"]), str(upgrade["id"])])


## Grows the house, and furnishes it: one piece in, now and then one moved and one taken away.
static func house(farmer: RefCounted) -> void:
	var today: int = GameClock.get_day_index()
	var tier: int = int(GameState.house_state.get("tier", 0))
	if tier + 1 < House.TIER_PRICES.size() and farmer.money() > House.TIER_PRICES[tier + 1] + farmer.KEEP_CR:
		await farmer.act(&"upgrade_house", [tier + 1])
	if farmer.money() > farmer.KEEP_CR * 2:
		var wanted: Array = House.pieces().filter(func(row: Dictionary) -> bool: return row["source"] == "shop" and not str(row["id"]) in _ever_had())
		if not wanted.is_empty():
			await farmer.act(&"buy_decor", [str(wanted[0]["id"])])
	var loose: Array = GameState.decor_found.keys()
	loose.sort_custom(func(a: String, b: String) -> bool:  # stands before all else: the slots run out
		return int(str(House.piece(a).get("kind", "")) in ["dish", "trophy"]) > int(str(House.piece(b).get("kind", "")) in ["dish", "trophy"]))
	for piece: Variant in loose:
		var spot: Variant = _room_for(str(piece), farmer.who)
		if not spot is Vector3i:
			continue
		var kind: String = str(House.piece(str(piece)).get("kind", ""))
		if kind == "trophy":
			var fish: Array[Dictionary] = Fishing.fish_items(GameState, farmer.who)
			if not fish.is_empty():
				await farmer.act(&"mount_trophy", [str(fish[0]["id"]), str(piece), spot, 0])
		elif kind == "dish":
			var held: Array = (GameState.dishes_held.get(farmer.who, {}) as Dictionary).keys()
			if not held.is_empty():
				await farmer.act(&"display_dish_at", [str(held[0]), str(piece), spot, 0])
		else:
			await farmer.act(&"place_decor", [str(piece), spot, 0])
	var placed: Array = GameState.house_state.get("pieces", [])
	if placed.is_empty() or today % 4 != 0:
		return
	var entry: Dictionary = placed[today / 4 % placed.size()]
	var from := Vector3i(entry["cell"].x, entry["cell"].y, int(entry.get("floor", 0)))
	var to: Variant = _room_for(str(entry["piece"]), farmer.who, placed.find(entry))
	if to is Vector3i:
		await farmer.act(&"move_decor", [from, to, 0])
		from = to
	if today % 8 == 0:
		await farmer.act(&"remove_decor", [from])


static func _ever_had() -> Array:
	return GameState.decor_found.keys() + (GameState.house_state.get("pieces", []) as Array).map(func(entry: Dictionary) -> String: return str(entry["piece"]))


## The first free place for a piece as (x, y, floor), or null.
static func _room_for(piece: String, who: String, ignore: int = -1) -> Variant:
	var rooms: Dictionary = House.rooms(int(GameState.house_state.get("tier", 0)))
	for floor_index: int in rooms:
		for y: int in int(rooms[floor_index]["h"]):
			for x: int in int(rooms[floor_index]["w"]):
				if House.problem(piece, Vector2i(x, y), 0, GameState._house_check(who, ignore), floor_index) == "":
					return Vector3i(x, y, floor_index)
	return null


## A mother who is ready, held at the middle of the window the screen shows.
static func pair_up(farmer: RefCounted) -> void:
	if GameState.pairing_state["stage"] != "":
		return
	for mother: String in Pairing.mothers(GameState):
		if Pairing.mother_problem(GameState, mother) != "":
			continue
		var at: Dictionary = { Pairing.TEMPERATURE: 26.0, Pairing.HUMIDITY: 65.0 }
		var open: bool = true
		for quantity: String in Pairing.judged(GameState):
			var window: Array[float] = Pairing.window(Pairing.band_for(mother, quantity), Pairing.uncertainty(GameState, quantity))
			open = open and not window.is_empty()
			if open:
				at[quantity] = snappedf((window[0] + window[1]) / 2.0, Pairing.STEP)
		if open and await farmer.act(&"start_pairing", [mother, at[Pairing.TEMPERATURE], at[Pairing.HUMIDITY]]):
			return


## Up to four robots, and what can be set on them.
static func robots(farmer: RefCounted) -> void:
	if GameState.robots.size() < 4 and farmer.money() > farmer.KEEP_CR * 4 and GameState.robot_build_problem("trellis", farmer.who) == "":
		await farmer.act(&"build_robot", ["trellis"])
	var today: int = GameClock.get_day_index()
	for robot: String in GameState.robots.keys():
		if str(GameState.robots[robot]["state"]) != "released":
			for sensor: String in GameState.robot_sensor_ids(robot):
				await farmer.act(&"calibrate_at_bench", [sensor])
			if await farmer.act(&"release_robot", [robot]):
				await farmer.act(&"add_robot_card", [robot, "clock", 6, 1])
			continue
		var cards: Array = GameState.robot_cards(robot)
		if today % 4 == 0 and not cards.any(func(card: Dictionary) -> bool: return card["job"] == GameState.JOB_CALIBRATE):
			for unit: String in GameState.bench_unit_ids():
				if GameState.get_sensor(unit) != null and await farmer.act(&"add_robot_calibrate_card", [robot, unit, "clock", 6, 1]):
					break
		for i: int in cards.size():
			if cards[i]["job"] == GameState.JOB_CALIBRATE:
				await farmer.act(&"set_robot_card_signing", [robot, i, ReviewPlan.HOWS[today / 5 % ReviewPlan.HOWS.size()]])
		if today % 9 == 0 and cards.size() > 1:
			await farmer.act(&"remove_robot_card", [robot, cards.size() - 1])
		if GameState.is_robot_holding(robot) and farmer.kind == farmer.FORGETFUL:
			await farmer.act(&"set_interlock_override", [robot, true])
		elif GameState.is_interlock_overridden(robot):
			await farmer.act(&"set_interlock_override", [robot, false])
	if today % 10 == 0 and not GameState.robots.is_empty():
		var first: String = str(GameState.robots.keys()[0])
		await farmer.act(&"set_robot_cosmetic", [first, Cosmetics.next_robot_paint(str(GameState.robots[first].get("paint", ""))), "Late %d" % today])


## The console, the bench and the wardrobe: things with no quest that ask for a day of their own.
static func odds_and_ends(farmer: RefCounted) -> void:
	var today: int = GameClock.get_day_index()
	if today % 6 == 1 and farmer.money() > farmer.KEEP_CR * 2:
		await farmer.act(&"book_lab_sitter", [today + 1, 2])
	elif today % 6 == 2 and LabSitter.is_booked(GameState.lab_sitter):
		await farmer.act(&"cancel_lab_sitter", [today])
	var stack: Dictionary = GameState.block_stack_target(farmer.who)
	if not stack.is_empty() and today % 3 == 0:
		await farmer.act(&"start_minigame", [CoopWatch.PLACES[0], ""])
		await farmer.act(&"build_block_stack", [int(stack["target"]), 80])
	if today % 5 == 0 and await farmer.act(&"set_rover_route", [GameState.rover_for(farmer.who), RoverAutopilot.stop_ids().slice(0, 2)]):
		farmer.wait(20.0)
		await farmer.act(&"set_rover_route", [GameState.rover_for(farmer.who), []])
	if today % 7 == 0:
		await farmer.act(&"set_loadout", ["Late Hand", Loadout.encode({})])
	if today % 15 == 0 and farmer.money() > farmer.KEEP_CR * 4 and not GameState.lab_areas.is_empty():
		await farmer.act(&"clear_lab_area", [str(GameState.lab_areas.keys()[-1])])
	for species: String in Fishing.fish_items(GameState, farmer.who).map(func(fish: Dictionary) -> String: return str(fish["species"])):
		var deal: Dictionary = Fishing.quote(GameState, farmer.who, species, "")
		if bool(deal["ok"]):
			await farmer.act(&"sell_fish", [species, "", (deal["sold"] as Array).size()])


# --- The farm ---------------------------------------------------------------------

## A dish or a crop for whoever is being talked to, once a day each.
static func gift(farmer: RefCounted, npc: String) -> void:
	if NpcMoods.gifted_today(GameState, npc, farmer.who):
		return
	var held: Array = (GameState.dishes_held.get(farmer.who, {}) as Dictionary).keys()
	if held.is_empty():
		held = GameState.harvest_bin.filter(func(entry: Dictionary) -> bool: return entry.has("crop_id") and int(entry.get("advance", 0)) <= 0).map(func(entry: Dictionary) -> String: return str(entry["crop_id"]))
	if not held.is_empty():
		await farmer.act(&"npc_gift", [npc, str(held[0])])


## Tames what trusts the farm, at its own feeding spot, and has a pet out at home.
static func pets(farmer: RefCounted) -> void:
	var owned: Dictionary = GameState.owned_pets(farmer.who)
	for row: Dictionary in DataManager.get_records(&"pets", "species"):
		var animal: String = str((row["source_animals"] as Array)[0])
		if owned.has(row["id"]) or bool(row.get("reward_only", false)):
			continue
		if GameState.animal_group_exists(animal):
			var home: Vector3 = WildAnimals.HOME_SPOTS[GameState.animal_group(animal)["home_kind"]]
			await farmer.on_foot(Vector2(home.x + 1.0, home.z))
			await _tame(farmer, str(row["id"]), "tame")
		elif GameState.enclosures.has(animal) and await farmer.to_dome():
			await _tame(farmer, str(row["id"]), "tame")
	owned = GameState.owned_pets(farmer.who)
	if owned.is_empty() or not await farmer.to_dome():
		return
	var companion: String = owned.keys()[GameClock.get_day_index() % owned.size()]
	await farmer.act(&"set_active_pet", [companion])
	await farmer.act(&"set_pet_help", [true])
	await _tame(farmer, companion, "pat")
	await farmer.act(&"ask_pet_help")


## A turn with the mini games off.
static func _tame(farmer: RefCounted, species: String, activity: String) -> void:
	var start: Variant = await farmer.ask(&"tame_start", [species, activity, MinigameSettings.Mode.OFF])
	if start is Dictionary and start.get("ok", false):
		await farmer.act(&"tame_step")
		await farmer.act(&"tame_finish", [MiningBar.OFF_SCORE])


## Moves, enlarges and takes down what was built, lays a stone, fills a hole, turns a bed's water.
static func building(farmer: RefCounted) -> void:
	var today: int = GameClock.get_day_index()
	var origins: Array = GameState.structures.keys()
	if not origins.is_empty():
		var origin: Vector2i = origins[today % origins.size()]
		var here := Vector3i(origin.x, 0, origin.y)
		await farmer.drive(Vector2(origin.x + 3.0, origin.y + 3.0) * Terrain.CELL_M)
		if Structures.upgrade_to(str(GameState.structures[origin]["kind"])) != "":
			await farmer.act(&"upgrade_structure", [here])
		var record: Dictionary = GameState.structures[origin]
		for step: int in range(1, 9):
			var to := Vector3i(origin.x + step, 0, origin.y + 1)
			if GameState.preview_structure(to, str(record["kind"]), int(record["rot"]), farmer.who, origin) == "":
				if await farmer.act(&"move_structure", [here, to, int(record["rot"]), record.kind, record.get("day_built", 0)]):
					here = to
				break
		if origins.size() > 12:
			await farmer.act(&"remove_structure", [here, here, str(record["kind"])])
	var cell := Vector3i(farmer.rng.randi_range(-30, 30), 0, farmer.rng.randi_range(-30, 30))
	if await farmer.act(&"place_stone", [cell, StonePieces.PAD]) and today % 3 == 0:
		await farmer.act(&"place_stone", [cell, StonePieces.TAKE_UP])
	for dug: Vector2i in GameState.dug.keys().slice(0, 1):
		await farmer.act(&"fill", [Vector3i(dug.x, 0, dug.y)])
	for bed: Vector3i in GameState.plantings.keys().slice(0, 1):
		await farmer.act(&"adjust_setpoint", [bed, 1 if today % 2 == 0 else -1])


## A can bought, racked, taken, poured into the farm's tank and filled again at the pump. Then the
## battery.
static func cans(farmer: RefCounted) -> void:
	var rover: String = GameState.rover_for(farmer.who)
	var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
	await farmer.drive(Vector2(bay.x, bay.z))
	var beside: Vector2 = Vector2(bay.x + 2.4, bay.z)
	await farmer.on_foot(beside)
	if not RoverFuel.holding(GameState.fuel_can_in_hand(farmer.who)):
		await farmer.act(&"take_fuel_can", [rover])
	if not RoverFuel.holding(GameState.fuel_can_in_hand(farmer.who)):
		await farmer.act(&"buy_fuel_can", [GameState.fuel_can_price()])
	await farmer.act(&"stow_fuel_can", [rover])
	await farmer.act(&"take_fuel_can", [rover])
	var pump := Vector2(GameState.PUMP_SPOT.x + 1.0, GameState.PUMP_SPOT.z)
	await farmer.on_foot(pump)
	await farmer.act(&"pour_into_farm_tank")
	await farmer.act(&"pump_into_can", [GameClock.get_day_index() % 2 == 0])
	await farmer.on_foot(beside)
	await farmer.act(&"stow_fuel_can", [rover])
	await farmer.act(&"check_rover_battery")


## In a friend's rover for a moment, where there is a friend.
static func ride(farmer: RefCounted) -> void:
	for player: String in CoopSession.players:
		if player == farmer.who or GameState.rover_is_away(GameState.rover_for(player)) or not CoopWalkers.is_out(farmer.who) and not await farmer.on_foot(Vector2(0, 0)):
			continue
		var rover: String = GameState.rover_for(player)
		var at: Vector3 = GameState.parked_rover_transform(rover).origin
		farmer.stand_at.call(farmer.who, Vector2(at.x + 2.4, at.z))
		if await farmer.act(&"ride_rover", [rover]):
			farmer.wait(5.0)
			at = GameState.parked_rover_transform(rover).origin
			await farmer.act(&"hop_off_rover", [at.x + 2.4, at.z])


## The Larder's farm end: the crate, the first harvest where it lands, its seal and the rocket.
static func larder(farmer: RefCounted) -> void:
	var state: Dictionary = GameState.larder_state
	if not GameState.larder_crate_open() or int(state["stage"]) >= GameState.LARDER_STAGE_MAX:
		return
	if state["crate"] == "none":
		await farmer.act(&"larder_crate")
	if GameState.larder_harvest_waiting():
		await farmer.drive(LarderWing.PAD_CRATE_AT + Vector2(0, 2))
		await farmer.act(&"larder_harvest")
	if int(state["stage"]) == OrangeSeal.READY_STAGE:
		await farmer.drive(Shuttle.TERMINAL_AT + Vector2(0, 2))
		if OrangeSeal.sealed_with(state) == "":
			for label: String in OrangeSeal.LABELS:
				for wax: String in OrangeSeal.waxes(GameState):
					await farmer.act(&"larder_seal", [wax, label])
		await farmer.act(&"larder_export")


## Where an old farm has something waiting: the moon to fly to and the zone to go down into, "" for no matter.
static func errand_moon() -> String:
	return "phobos" if GameState.larder_state["crate"] in ["sealed", "at_dock"] else ""


static func errand_zone() -> String:
	return ZoneDepth.ZONE if not GameState.vent_spider_vent().is_empty() else ""


# --- Away -------------------------------------------------------------------------

## The wing off station deck 1. The farmer stands on the deck already.
static func larder_wing(farmer: RefCounted) -> void:
	if not GameState.larder_state["crate"] in ["sealed", "at_dock"] or not await farmer.act(&"larder_wing_presence", [true]):
		return
	await farmer.act(&"larder_dock")
	for instrument: String in GameState.LARDER_INSTRUMENTS:
		await farmer.act(&"larder_calibrate", [instrument])
	await farmer.act(&"larder_release")
	await farmer.act(&"larder_wing_presence", [false])


## The hub's own shop: what this moon sells and the farmer hasn't.
static func hub_shop(farmer: RefCounted) -> void:
	for gear: String in Loadout.GEAR_IDS + [BeltHazards.ICE_CLEATS]:
		if not GameState.has_gear(gear, farmer.who) and farmer.money() > farmer.KEEP_CR + BeltHazards.price(gear):
			await farmer.act(&"buy_zone_gear", [gear])


## A miss, and a chunk of ore let go and caught again.
static func belt_drift(farmer: RefCounted) -> void:
	await farmer.act(&"miss_belt_catch")
	await farmer.act(&"drop_item", ["crystal_ore"])
	for floater: Dictionary in BeltHazards.today(GameState.floaters_today, GameClock.get_day_index()):
		await farmer.act(&"fetch_floater", [str(floater["id"])])


## Beside the vent she keeps to, until she is up, with the cup at her own temperature as the display shows it.
static func vent_spider(farmer: RefCounted) -> void:
	var vent: Dictionary = GameState.vent_spider_vent()
	if vent.is_empty():
		return
	farmer._move_rover_to(GameState.TUNNEL_ROVER, (vent["at"] as Vector3) + Vector3(3.2, 0, 0), 20.0)
	for i: int in 60:
		if GameState.vent_spider_minutes() > 0:
			break
		farmer.wait(5.0)
	await farmer.act(&"catch_vent_spider", [GameState._species_number(VentSpider.SPECIES, "ideal_temp_c")])


# --- Stories ----------------------------------------------------------------------

## Plays the story as far as it goes today.
static func story(prefix: String, farmer: RefCounted) -> void:
	match prefix:
		"second_": await _wrong_address(farmer)
		"star_": await _who_is_lost(farmer)
		"hut_": await _hut(farmer)
		"maybe_": await _maybe(farmer)
		"recal_": await _long_recal(farmer)
		"walk_in_": await _walk_in(farmer)
		"on_behalf_": await _on_behalf(farmer)
		"credential_": await _credential(farmer)
		"transfer_": await _night_bench(farmer)


## Hello to all three, the ticks and the ping, one wrong answer and the right one.
static func _wrong_address(farmer: RefCounted) -> void:
	if not SecondCase.open(GameState) or bool(GameState.second_state.done):
		return
	for crew: String in SecondCase.CREW:
		await farmer.on_foot(SecondCase.spot(crew))
		await farmer.act(&"second_meet", [crew])
	await farmer.on_foot(SecondCase.spot(SecondCase.CLOCK_KEEPER))
	for what: String in ["summary", "tick", "tick", "tick", "tick", "tick", "ping"]:
		await farmer.act(&"second_ask", [what])
	for pick: String in ["whole", SecondCase.RIGHT_PICK]:
		await farmer.act(&"second_answer", [pick])


## The scope by the ship and on the datum, after dark: two stars each way from each, one wrong working, the right one.
static func _who_is_lost(farmer: RefCounted) -> void:
	if not StarCase.open(GameState) or StarCase.done(GameState):
		return
	await farmer.on_foot(StarCase.stand("ship"))
	await farmer.act(&"star_borrow")
	while GameClock.get_hour() > 12.0 and not StarCase.dark(GameClock.get_hour()):
		farmer.wait(20.0)
	for spot: String in StarCase.SPOTS:
		await farmer.on_foot(StarCase.stand(spot))
		for side: String in StarCase.SIDES:
			for i: int in 2:
				await farmer.act(&"star_sight", [side])
	for pick: String in ["east", StarCase.RIGHT_PICK]:
		await farmer.act(&"star_answer", [pick])


## Chet's three shifts. The lever and leaving are tried once, on the way.
static func _hut(farmer: RefCounted) -> void:
	if HutCase.stage_of(GameState) in ["", "done"] or not await farmer.to_dome() or not await farmer.act(&"hut_start"):
		return
	var state: Dictionary = GameState.hut_state
	if HutCase.stage_of(GameState) == "soup":
		for job: String in HutCase.SCALE_JOBS:
			await farmer.act(&"hut_scale", [job])
		for i: int in (state.tins as Array).size():
			if not HutCase.is_soup(state, i):
				await farmer.act(&"hut_odd", [i])
		await farmer.act(&"hut_sum", ["six"])
		await farmer.act(&"hut_lever")
		await farmer.act(&"hut_start")
	if HutCase.stage_of(GameState) == "air":
		for count: int in [1, 5]:
			await farmer.act(&"hut_bag", [count])
		await farmer.act(&"hut_fan", ["duct"])
		await farmer.act(&"hut_bag", [5])
		await farmer.act(&"hut_leave")
		await farmer.act(&"hut_start")
	if HutCase.stage_of(GameState) == "dish":
		await farmer.act(&"hut_mark", ["clear"])
		for i: int in 40:
			await farmer.act(&"hut_turn", [-5])
			if state.dish == 0:
				break
		for i: int in 200:  # up one side, over the top, and down to the same reading
			if state.marks.size() == 2:
				break
			await farmer.act(&"hut_turn", [1])
			if state.signal >= int(HutCase.num("SIGNAL_LOW")) and state.signal < 100 and (state.marks.is_empty() or state.signal == state.marks[0][1]):
				await farmer.act(&"hut_mark", ["mark"])
		await farmer.act(&"hut_mark", ["half"])
	if HutCase.stage_of(GameState) == "door":
		await farmer.act(&"hut_door")
	await farmer.act(&"hut_leave")


## Dr. Overton's cases, one a visit: both witnesses, every test in two parts of the day, cause, fix, retest.
static func _maybe(farmer: RefCounted) -> void:
	if not await farmer.in_area(MaybeCase.AREA):
		return
	if MaybeCase.ending_open(GameState):
		await farmer.act(&"maybe_sign_out", [str(MaybeCase.ending()["choices"][GameState.world_seed % 2]["id"])])
		return
	if GameState.maybe_state.open == "" and not await farmer.act(&"maybe_open", [MaybeCase.unlocked(GameState.maybe_state)]):
		return
	var case_file: Dictionary = MaybeCase.episode(GameState.maybe_state.open)
	var right: Callable = func(deck: String) -> String:
		return str((case_file[deck] as Array).filter(func(card: Dictionary) -> bool: return bool(card.get("right", false)))[0]["id"])
	for witness: Dictionary in case_file["witnesses"]:
		await farmer.act(&"maybe_hear", [str(witness["id"])])
	await farmer.act(&"maybe_hold_bench", [true])
	await farmer.act(&"maybe_hold_bench", [false])
	for part: int in 2:
		if GameState.maybe_state.case.is_empty() or GameState.maybe_state.case.stage != "look":
			break
		for test: Dictionary in case_file["tests"]:
			await farmer.act(&"maybe_read", [str(test["id"])])
			await farmer.act(&"maybe_compare", [(GameState.maybe_state.case.readings as Array).size() - 1])
		if await farmer.act(&"maybe_name_cause", [right.call("causes")]):
			break
		await farmer.act(&"maybe_tea")
	await farmer.act(&"maybe_fix", [right.call("fixes")])
	if GameState.maybe_state.open != "" and GameState.maybe_state.case.stage == "retest":
		await farmer.act(&"maybe_read", [str(case_file["retest"]["test"])])


## Takes the way back when it is offered, puts every chain in order from the top, and asks for the audit.
static func _long_recal(farmer: RefCounted) -> void:
	if RecoveryChain.stage_of(GameState) in ["", "stamped"] or not await farmer.to_dome():
		return
	if RecoveryChain.stage_of(GameState) == "offered":
		await farmer.act(&"recal_start", [[]])
	if not RecoveryChain.to_send(GameState).is_empty():
		await farmer.act(&"recal_send")
	for id: String in RecoveryChain.members(GameState):
		var trouble: Dictionary = RecoveryChain.trouble(GameState, id)
		if trouble.is_empty() or trouble["id"] != id or GameState.at_oirm.has(id):
			continue
		await farmer.calibrate_one(id)
		if GameState.is_tagged(id):
			await farmer.act(&"set_tag_out", [id, false])
	var why: String = RecoveryChain.ask_problem(GameState)
	farmer.notes.append("day %d, the Long Recal: %s" % [GameClock.get_day_index(), why if why != "" else "ready to ask"])
	if why == "" and await farmer.to_dome():
		await farmer.act(&"recal_ask")


static func _walk_in(farmer: RefCounted) -> void:
	var here: Dictionary = CollapseCase.at_door(GameState)
	if here.is_empty():
		return
	await farmer.on_foot(CollapseCase.spot(GameState))
	if not await farmer.act(&"walk_in_step", ["take", int(here["day"])]):
		await farmer.act(&"walk_in_step", ["decline", int(here["day"])])


static func _on_behalf(farmer: RefCounted) -> void:
	if OnBehalfCase.stage_of(GameState) in ["", "tidied", "done"]:
		return
	await farmer.on_foot(OnBehalfCase.spot(GameState, ""))
	await farmer.act(&"on_behalf_step", ["hear", 0, ""])
	if OnBehalfCase.ref_open(GameState) and not await farmer.act(&"on_behalf_step", ["ref", 0, "lab"]):
		await farmer.act(&"on_behalf_step", ["ref", 0, "send"])
	for stop: String in OnBehalfCase.STOPS:
		await farmer.on_foot(OnBehalfCase.spot(GameState, stop))
		for i: int in OnBehalfCase.STOPS[stop]:
			var step: Dictionary = OnBehalfCase.step_now(GameState, stop)
			if step.is_empty() or not await farmer.act(&"on_behalf_step", [stop, int(OnBehalfCase.state_of(GameState)[stop]), str(step["right"])]):
				break
	if OnBehalfCase.stage_of(GameState) == "worked":
		await farmer.on_foot(OnBehalfCase.spot(GameState, ""))
		await farmer.act(&"on_behalf_step", ["label", 0, OnBehalfCase.LABELS[GameState.world_seed % 3]])


## Sora-7's form: the lock first, the next day the sponsor, then the capsule with an honest uncertainty.
static func _credential(farmer: RefCounted) -> void:
	var stage: String = FormC1.stage_of(GameState)
	if stage == "" or not await farmer.to_dome():
		return
	match stage:
		FormC1.POSTED:
			await farmer.act(&"credential_lock")
		FormC1.LOCKED:
			if GameClock.get_day_index() % 5 == 0:
				await farmer.act(&"credential_sponsor")
		FormC1.EXAM:
			if FormC1.has_capsule(GameState):
				await farmer.act(&"credential_measure", [80])
				await farmer.act(&"credential_submit", ["whole"])
		FormC1.SPONSORED:
			if not (GameState.credential_state["concern"] as Dictionary).is_empty():
				await farmer.act(&"credential_keep")
		FormC1.SUSPENDED:
			await farmer.act(&"credential_retake")


## Form T-4 to the kettle, and then something overdue left out for the night.
static func _night_bench(farmer: RefCounted) -> void:
	if TransferCase.stage_of(GameState) == "" or not await farmer.to_dome():
		return
	await farmer.act(&"transfer_sign")
	for point: String in TransferCase.POINTS:
		await farmer.act(&"transfer_read", [point])
	var found: Dictionary = TransferCase.verdict(GameState.transfer_state)
	for call: String in TransferCase.CALLS:
		if not found.is_empty() and TransferCase.CALLS[call] == found["result"]:
			await farmer.act(&"transfer_call", [call])
	await farmer.act(&"transfer_kettle")
	for id: String in TransferCase.overdue(GameState):
		if await farmer.act(&"transfer_leave_out", [id]):
			break


# --- What the shop still has ------------------------------------------------------

## Everything with a price that is bought once and isn't yet: name -> credits. Seeds, fuel, cans and
## other things that are used up are left out, and so are fines and fees.
static func left_to_buy(who: String) -> Dictionary:
	var out: Dictionary = {}
	for id: String in GameState.bram_catalog() + GameState.kestrel_catalog():
		if not GameState.owned_standards.has(id):
			out[id] = GameState.standard_price_credits(id, who)
	for id: String in GameState.kestrel_spiders():
		if not GameState.is_caught(id):
			out[id] = GameState.kestrel_spider_credits(id)
	for tier: int in range(int(GameState.house_state.get("tier", 0)) + 1, House.TIER_PRICES.size()):
		out["house " + House.TIER_NAMES[tier]] = House.TIER_PRICES[tier]
	for size: int in range(GameState.lab_size + 1, GameState.lab_sizes().size()):
		out[str(GameState.lab_sizes()[size]["name"])] = int(GameState.lab_sizes()[size].get("credits", 0))
	for upgrade: Dictionary in DataManager.get_records(&"upgrades", "upgrades"):
		if not GameState.upgrades_done.has(upgrade["id"]):
			out[str(upgrade["id"])] = int(upgrade["credits"])
	for row: Dictionary in House.pieces():
		if row["source"] == "shop" and not str(row["id"]) in _ever_had():
			out[str(row["id"])] = int(row["price"])
	for number: int in range(GameState.robots.size() + 1, 5):
		out["robot %d" % number] = int(GameState.robot_frame("trellis").get("cost_credits", 0))
	if not GameState.has_ice_studs:
		out["ice studs"] = IceSlick.STUD_COST_CREDITS
	if not GameState.pump_owned:
		out["aquifer pump"] = AquiferDepth.PUMP_COST_CREDITS
	for gear: String in Loadout.GEAR_IDS + [BeltHazards.ICE_CLEATS]:
		if not GameState.has_gear(gear, who):
			out[gear] = BeltHazards.price(gear)
	return out
