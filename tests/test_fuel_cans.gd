extends RefCounted
## Fuel cans: buy, kindness, pour, stow and the spare that comes with a rover.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(7)
	return gs


func _hold() -> Dictionary:
	return {
		"guest": FarmCommands.guest,
		"days": GameClock.elapsed_days,
		"open": SaveGame.farm_open,
		"out": CoopWalkers.out.duplicate(true),
		"riding": CoopWalkers.riding.duplicate(true),
		"in_zone": CoopWalkers.in_zone.duplicate(true),
		"fuel": GameState.rover_fuel.duplicate(true),
		"transforms": GameState.rover_transforms.duplicate(true),
	}


func _restore(held: Dictionary, gs: GameStateScript = null) -> void:
	FarmCommands.guest = held["guest"]
	GameClock.elapsed_days = held["days"]
	SaveGame.farm_open = held["open"]
	CoopWalkers.out = held["out"]
	CoopWalkers.riding = held["riding"]
	CoopWalkers.in_zone = held["in_zone"]
	GameState.rover_fuel = held["fuel"]
	GameState.rover_transforms = held["transforms"]
	if gs != null:
		gs.free()


func _stand(player: String, at: Vector3) -> void:
	CoopWalkers.riding.erase(player)
	CoopWalkers.in_zone.erase(player)
	CoopWalkers.out[player] = [at.x, at.y, at.z, 0.0, 0.0]


func _zone(player: String, at: Vector3, zone: String) -> void:
	CoopWalkers.riding.erase(player)
	CoopWalkers.out.erase(player)
	CoopWalkers.in_zone[player] = {"zone": zone, "depth": 0, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _park(gs: GameStateScript, rid: String, at: Vector3) -> void:
	gs.park_rover(rid, Transform3D(Basis.IDENTITY, at))


func _bay() -> Vector3:
	return RoverAutopilot.stop_position("bram_bay")


func _hand(gs: GameStateScript, player: String) -> float:
	return float(gs.fuel_in_hand.get(player, 0.0))


func _rack(gs: GameStateScript, rid: String) -> float:
	return float(gs.rover_cans.get(rid, 0.0))


func test_commands_menus_and_the_fuel_row() -> String:
	for action: StringName in [&"buy_fuel_can", &"pour_fuel", &"stow_fuel_can", &"take_fuel_can"]:
		if not action in FarmCommands.ACTIONS or not action in CoopWalkers.ON_FOOT:
			return "%s must be a farm command a walker can ask for." % action
	if not &"buy_fuel_can" in CoopWalkers.WHILE_RIDING:
		return "Buying a can must work from the rover in the bay."
	for action: StringName in [&"pour_fuel", &"stow_fuel_can", &"take_fuel_can"]:
		if action in CoopWalkers.WHILE_RIDING:
			return "%s must not run while riding." % action
	if &"fuel_can" in ActionsMenuUI.tunnel_actions():
		return "The tunnels add the fuel can only where walking works."
	var labels: PackedStringArray = []
	for entry: Dictionary in ActionsMenuUI.ENTRIES:
		if entry["action"] in [&"fuel_can", &"fuel_can_rack"]:
			labels.append("%s=%s" % [entry["action"], entry["label"]])
	if labels != PackedStringArray(["fuel_can=FUEL CAN", "fuel_can_rack=TAKE OR STOW FUEL CAN"]):
		return "The pad menu must list both fuel-can rows, got %s." % [labels]
	if ActionsMenuUI.ENTRIES[7]["action"] != &"survey":
		return "Survey must stay the eighth menu row."
	var events: Array[InputEvent] = InputMap.action_get_events(&"fuel_can")
	if events.size() != 1 or not events[0] is InputEventKey or (events[0] as InputEventKey).keycode != KEY_BACKSLASH:
		return "fuel_can needs the backslash key and nothing else."
	if not RoverController.flat_line().contains(Controls.prompt(&"fuel_can")) or not RoverController.flat_line().contains(Controls.prompt(&"get_out_in")):
		return "Out of fuel must name the hop-off key and the can key."
	if RoverFuel.fuel_row(12.6) != "FUEL  12.5 L" or RoverFuel.fuel_row(12.5, true) != "FUEL  12.5 L +CAN":
		return "The fuel row must keep its liters and add +CAN for a rack can."
	var shown: Array = FarmSync.SHOWN_BY.get(&"fuel_changed", [])
	for field: String in ["rover_fuel", "fuel_in_hand", "rover_cans", "_fuel_kind_day"]:
		if not field in shown:
			return "fuel_changed must sync %s." % field
	return ""


func test_a_parked_rover_does_not_shop_for_an_absent_player() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	var who: String = gs.HOST_PLAYER_ID
	var bay: Vector3 = _bay()
	var far := Vector3(80.0, 0.0, 80.0)
	var places: Dictionary = gs.player_places.duplicate(true)
	var areas: Dictionary = CoopWalkers.in_area.duplicate(true)
	CoopWalkers.in_area.clear()
	CoopWalkers.out.erase(who)
	gs.credits = 100
	_park(gs, gs.ROVER, bay)
	var problem: String = "" if gs.fuel_at_bram_bay(who) else "Aboard a rover in the bay should count as at the bay."
	for place: String in [ZonePresence.DOME, "basalt_tunnels"]:
		gs.player_places[who] = [place, 0]
		if problem == "" and (gs.buy_fuel_can(-1, who) == "" or gs.credits != 100 or _hand(gs, who) != 0.0):
			problem = "A player in %s must not buy through a rover parked in the bay." % place
	gs.player_places[who] = [ZonePresence.FARM, 0]
	CoopWalkers.in_area[who] = {"area": "anywhere", "pose": [0.0, 0.0, 0.0, 0.0, 0.0]}
	if problem == "" and gs.buy_fuel_can(-1, who) == "":
		problem = "A player in a walk area must not buy through a parked rover."
	CoopWalkers.in_area.clear()
	# A passenger is wherever the friend's rover is.
	var other: String = gs.TUNNEL_ROVER
	for rid: String in gs.rover_transforms:
		if rid != gs.ROVER:
			other = rid
	_park(gs, other, far)
	CoopWalkers.riding[who] = other
	if problem == "" and gs.fuel_at_bram_bay(who):
		problem = "A passenger far away must not buy through their own rover in the bay."
	gs.player_places = places
	CoopWalkers.in_area = areas
	_restore(held, gs)
	return problem


func test_buy_on_foot_and_in_the_bay() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	var who: String = gs.HOST_PLAYER_ID
	var bay: Vector3 = _bay()
	gs.credits = 100
	_stand(who, bay)
	var heard: Array[String] = []
	gs.phone_message.connect(func(line: String) -> void: heard.append(line))
	var problem: String = gs.buy_fuel_can(-1, who)
	if problem != "" or _hand(gs, who) != RoverFuel.CAN_L or gs.credits != 70:
		problem = "A walker at the bay should leave with a full can, got %s, %f L, %d CR." % [problem, _hand(gs, who), gs.credits]
	if problem == "" and (heard.is_empty() or not heard[0].begins_with("BRAM:")):
		problem = "Bram should answer a sale on the phone."
	gs.fuel_in_hand.clear()
	gs.credits = 100
	CoopWalkers.out.erase(who)
	_park(gs, gs.ROVER, bay)
	if problem == "" and gs.buy_fuel_can(-1, who) != "":
		problem = "Parking the rover in the bay should be enough to buy."
	if problem == "" and (_hand(gs, who) != RoverFuel.CAN_L or gs.credits != 70):
		problem = "A bay purchase must take 30 CR and fill the hands."
	gs.fuel_in_hand.clear()
	gs.credits = 40
	CoopWalkers.riding[who] = gs.ROVER
	if problem == "" and gs.buy_fuel_can(-1, who) != "":
		problem = "Riding a rover that is in the bay should still buy a can."
	var far := Vector3(80.0, 0.0, 80.0)
	gs.fuel_in_hand.clear()
	var credits: int = gs.credits
	_stand(who, far)
	_park(gs, gs.ROVER, far)
	var refused: String = gs.buy_fuel_can(-1, who)
	if problem == "" and (refused == "" or _hand(gs, who) != 0.0 or gs.credits != credits):
		problem = "Too far from the bay must refuse without taking credits, got %s." % refused
	CoopWalkers.out.erase(who)
	CoopWalkers.riding.erase(who)
	_park(gs, gs.ROVER, far)
	if problem == "" and gs.buy_fuel_can(-1, who) == "":
		problem = "A rover parked away from the bay must not buy a can."
	_stand(who, bay)
	gs.fuel_in_hand[who] = RoverFuel.CAN_L
	credits = gs.credits
	refused = gs.buy_fuel_can(-1, who)
	if problem == "" and (not refused.contains("hands") or gs.credits != credits or _hand(gs, who) != RoverFuel.CAN_L):
		problem = "Full hands must refuse the sale, got %s." % refused
	_restore(held, gs)
	return problem


func test_can_verb_handles_a_missing_rover() -> String:
	var plan: Dictionary = {"action": &"pour_fuel", "args": [], "at": Vector3.ZERO, "verb": RoverFuel.VERB_POUR}
	var row: Dictionary = RoverFuel.can_verb(plan)
	return "" if row.get("rover_id") == "" else "A plan without arguments has no rover."


class CountingFarm extends "res://scripts/autoload/GameState.gd":
	var quotes: int = 0

	func fuel_can_price(player_id: String = "") -> int:
		quotes += 1
		return super.fuel_can_price(player_id)


func test_guest_can_offer_refuses_both_price_changes_then_retries() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs := CountingFarm.new()
	gs.build_registry()
	gs.set_world_seed(7)
	var host: CommandsScript = CommandsScript.new()
	host.state = gs
	var who: String = "player_2"
	var rid: String = gs.ensure_player_rover(who)
	gs.rover_fuel[rid] = 0.0
	gs.rover_cans[rid] = 0.0
	_stand(who, _bay())
	var problem: String = ""
	for shown: int in [0, 30]:
		gs.fuel_in_hand.clear()
		gs.credits = shown
		gs.quotes = 0
		var row: Dictionary = RoverFuel.can_verb(gs.fuel_can_plan(who))
		if gs.quotes != 1 or row.get("verb") != RoverFuel.verb_buy(shown) or row.get("rover_id") != "" or row.plan.args != [shown]:
			problem = "One guest price must supply both the verb and command, got %s." % row
			break
		# A sale or a friend's purchase changes the balance while the menu is open.
		var balance: int = 100 if shown == 0 else 0
		var price: int = 30 if shown == 0 else 0
		gs.credits = balance
		var refused: String = host.execute(who, row.plan.action, row.plan.args)
		if not refused.contains("Ask again") or gs.credits != balance or _hand(gs, who) != 0.0 or gs._fuel_kind_day.has(who):
			problem = "The stale %d CR offer must leave the guest empty-handed and the balance at %d CR, got '%s'." % [shown, balance, refused]
			break
		var retry: Dictionary = gs.fuel_can_plan(who)
		if retry.get("args") != [price] or host.execute(who, retry.action, retry.args) != "":
			problem = "The new %d CR offer must buy the can, got %s." % [price, retry]
			break
		var liters: float = RoverFuel.CAN_L if price > 0 else RoverFuel.KIND_CAN_L
		var stamp: int = -1 if price > 0 else GameClock.get_day_index()
		if gs.credits != balance - price or _hand(gs, who) != liters or gs._fuel_kind_day.get(who, -1) != stamp:
			problem = "Wrong balance, can or kindness day after the %d CR retry." % price
			break
	host.free()
	_restore(held, gs)
	return problem


func test_kindness_is_once_a_day_and_says_what_to_do() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	var who: String = gs.HOST_PLAYER_ID
	var rid: String = gs.ROVER
	_stand(who, _bay())
	_park(gs, rid, _bay())
	gs.credits = 0
	gs.rover_fuel[rid] = RoverFuel.TANK_L
	gs.rover_cans[rid] = 0.0
	var problem: String = ""
	var poor: String = gs.buy_fuel_can(-1, who)
	if poor == "" or _hand(gs, who) != 0.0 or gs._fuel_kind_day.has(who) or not poor.contains("Sell a crop"):
		problem = "A full tank and an empty wallet must refuse kindness, got %s." % poor
	gs.rover_fuel[rid] = 0.0
	if problem == "" and gs.buy_fuel_can(-1, who) != "":
		problem = "An empty tank with no can and no credits should get the small can."
	if problem == "" and (_hand(gs, who) != RoverFuel.KIND_CAN_L or int(gs._fuel_kind_day.get(who, -1)) != GameClock.get_day_index() or gs.credits != 0):
		problem = "Kindness is 4 L, free, stamped for today."
	gs.fuel_in_hand.clear()
	var again: String = gs.buy_fuel_can(-1, who)
	if problem == "" and (not again.contains("tomorrow") or not again.contains("Sell a crop") or _hand(gs, who) != 0.0):
		problem = "The small can is once a day, got %s." % again
	GameClock.elapsed_days += 1.0
	if problem == "" and gs.buy_fuel_can(-1, who) != "":
		problem = "The next day should give the small can again."
	if problem == "" and _hand(gs, who) != RoverFuel.KIND_CAN_L:
		problem = "The next day's can should be 4 L."
	gs.fuel_in_hand.clear()
	gs._fuel_kind_day.clear()
	gs.rover_fuel[rid] = 5.0
	var rich_tank: String = gs.buy_fuel_can(-1, who)
	if problem == "" and (not rich_tank.contains(RoverFuel.text(5.0)) or not rich_tank.contains("Sell a crop") or _hand(gs, who) != 0.0):
		problem = "Kindness must name the fuel still in the tank, got %s." % rich_tank
	gs._fuel_kind_day.clear()
	gs.rover_fuel[rid] = 0.0
	gs.rover_cans[rid] = RoverFuel.CAN_L
	var rack: String = gs.buy_fuel_can(-1, who)
	if problem == "" and (not rack.contains("Pour") or _hand(gs, who) != 0.0 or _rack(gs, rid) != RoverFuel.CAN_L):
		problem = "A can already on the rover must be poured, not replaced, got %s." % rack
	_restore(held, gs)
	return problem


func test_pour_conserves_and_refuses_a_full_tank() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	var who: String = gs.HOST_PLAYER_ID
	var rid: String = gs.ROVER
	var at := Vector3(30.0, 0.0, 12.0)
	_park(gs, rid, at)
	_stand(who, at)
	gs.rover_fuel[rid] = 15.0
	gs.fuel_in_hand[who] = 10.0
	gs.rover_cans[rid] = 0.0
	var before: float = 25.0
	var problem: String = gs.pour_fuel(rid, who)
	var after: float = gs.rover_fuel_liters(rid) + _hand(gs, who)
	if problem != "" or not is_equal_approx(gs.rover_fuel_liters(rid), 20.0) or not is_equal_approx(_hand(gs, who), 5.0) or not is_equal_approx(after, before):
		problem = "A partial pour must keep tank + can, got %f + %f." % [gs.rover_fuel_liters(rid), _hand(gs, who)]
	var retry: String = gs.pour_fuel(rid, who)
	if problem == "" and (retry == "" or not is_equal_approx(gs.rover_fuel_liters(rid), 20.0) or not is_equal_approx(_hand(gs, who), 5.0)):
		problem = "A retried pour into a full tank must change nothing, got %s." % retry
	gs.rover_fuel[rid] = 19.6
	gs.fuel_in_hand[who] = 10.0
	var full: String = gs.pour_fuel(rid, who)
	if problem == "" and (not full.contains("full") or gs.rover_fuel_liters(rid) != 19.6 or _hand(gs, who) != 10.0):
		problem = "Less than 0.5 L of room must refuse, got %s." % full
	var dust: Dictionary = RoverFuel.pour_into(10.0, 10.0 + 5.0e-7)
	if problem == "" and (not bool(dust["ok"]) or not is_equal_approx(float(dust["tank"]) + float(dust["can"]), 20.0 + 5.0e-7)):
		problem = "A pour must not create or lose a fraction of a liter."
	CoopWalkers.out.erase(who)
	CoopWalkers.riding[who] = rid
	gs.rover_fuel[rid] = 0.0
	var riding: String = gs.pour_fuel(rid, who)
	if problem == "" and (riding == "" or gs.rover_fuel_liters(rid) != 0.0):
		problem = "Pouring while riding must refuse."
	CoopWalkers.riding.erase(who)
	_stand(who, Vector3(80.0, 0.0, 80.0))
	if problem == "" and gs.pour_fuel(rid, who) == "":
		problem = "Pouring from across the farm must refuse."
	gs.fuel_in_hand.clear()
	gs.rover_cans[rid] = 4.0
	gs.rover_fuel[rid] = 0.0
	_stand(who, at)
	if problem == "" and gs.pour_fuel(rid, who) != "":
		problem = "The can on the rack should pour when the hands are empty."
	if problem == "" and (not is_equal_approx(gs.rover_fuel_liters(rid), 4.0) or _rack(gs, rid) != 0.0 or not gs.rover_cans.has(rid)):
		problem = "An emptied rack can stays as an explicit none."
	_restore(held, gs)
	return problem


func test_pour_into_a_friends_rover_two_guests_and_a_zone() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	var host: String = gs.HOST_PLAYER_ID
	var players: Array[String] = [host]
	var friend: String = gs.let_in_guest("can_friend", {}, players)
	players.append(friend)
	var other: String = gs.let_in_guest("can_other", {}, players)
	var at := Vector3(24.0, 0.0, 8.0)
	_park(gs, gs.ROVER, at)
	_stand(friend, at)
	_stand(other, at)
	gs.rover_fuel[gs.ROVER] = 5.0
	gs.rover_cans[gs.ROVER] = 0.0
	gs.fuel_in_hand[friend] = 10.0
	gs.rover_cans[gs.rover_for(friend)] = 0.0
	var problem: String = gs.pour_fuel(gs.ROVER, friend)
	if problem != "" or not is_equal_approx(gs.rover_fuel_liters(gs.ROVER), 15.0) or _hand(gs, friend) != 0.0:
		problem = "A friend on foot should pour into the host rover."
	gs.rover_fuel[gs.ROVER] = 0.0
	gs.fuel_in_hand[friend] = 10.0
	gs.fuel_in_hand[other] = 10.0
	gs.rover_cans[gs.rover_for(other)] = 0.0
	if problem == "" and gs.pour_fuel(gs.ROVER, friend) != "":
		problem = "The first guest pour should fill 10 L."
	if problem == "" and gs.pour_fuel(gs.ROVER, other) != "":
		problem = "The second guest pour should fill the rest."
	var left: float = gs.rover_fuel_liters(gs.ROVER) + _hand(gs, friend) + _hand(gs, other)
	if problem == "" and (not is_equal_approx(left, 20.0) or not is_equal_approx(gs.rover_fuel_liters(gs.ROVER), 20.0)):
		problem = "Two pours must conserve the cans, got %f." % left
	gs.rover_fuel[gs.ROVER] = 0.0
	gs.fuel_in_hand.erase(friend)
	gs.fuel_in_hand.erase(other)
	gs.rover_cans[gs.ROVER] = 10.0
	if problem == "" and gs.pour_fuel(gs.ROVER, friend) != "":
		problem = "The first pour should take the shared rack can."
	var second: String = gs.pour_fuel(gs.ROVER, other)
	if problem == "" and (second == "" or not is_equal_approx(gs.rover_fuel_liters(gs.ROVER), 10.0) or _rack(gs, gs.ROVER) != 0.0):
		problem = "A second pour of the same can must not create fuel, got %s." % second
	var spot := Vector3(4.0, 0.0, 4.0)
	_park(gs, gs.TUNNEL_ROVER, spot)
	gs.rover_zone = gs.TUNNELS_ZONE
	gs.rover_lent = false
	_zone(host, spot, gs.TUNNELS_ZONE)
	gs.rover_fuel[gs.TUNNEL_ROVER] = 1.0
	gs.fuel_in_hand[host] = 2.0
	if problem == "" and gs.pour_fuel(gs.TUNNEL_ROVER, host) != "":
		problem = "On foot in a zone, a can should pour into that rover."
	if problem == "" and not is_equal_approx(gs.rover_fuel_liters(gs.TUNNEL_ROVER), 3.0):
		problem = "The zone pour should add the can to that tank."
	_restore(held, gs)
	return problem


func test_stow_take_and_lend_keep_the_can() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	var who: String = gs.HOST_PLAYER_ID
	var at := Vector3(18.0, 0.0, 6.0)
	_park(gs, gs.ROVER, at)
	_stand(who, at)
	gs.fuel_in_hand[who] = 7.5
	gs.rover_cans[gs.ROVER] = 0.0
	var problem: String = gs.stow_fuel_can(gs.ROVER, who)
	if problem != "" or _hand(gs, who) != 0.0 or not is_equal_approx(_rack(gs, gs.ROVER), 7.5):
		problem = "Stow should move the can onto the rack."
	if problem == "" and gs.take_fuel_can(gs.ROVER, who) != "":
		problem = "Take should move the rack can back to the hands."
	if problem == "" and (not is_equal_approx(_hand(gs, who), 7.5) or _rack(gs, gs.ROVER) != 0.0 or not gs.rover_cans.has(gs.ROVER)):
		problem = "Taking the can must leave an explicit empty rack."
	gs.credits = 500
	gs.rover_cans[gs.ROVER] = 6.0
	gs.fuel_in_hand.clear()
	gs.rover_zone = gs.TUNNELS_ZONE
	gs.rover_depth = 0
	gs.rover_lent = true
	gs.rover_lent_from = gs.ROVER
	var spot := Vector3(5.0, 0.0, 5.0)
	_park(gs, gs.TUNNEL_ROVER, spot)
	_zone(who, spot, gs.TUNNELS_ZONE)
	gs._set_place(who, gs.TUNNELS_ZONE, 0)
	if problem == "" and not is_equal_approx(gs.fuel_can_on_rover(gs.TUNNEL_ROVER), 6.0):
		problem = "While lent, the field rover carries the farm rover's can."
	if problem == "" and gs.take_fuel_can(gs.TUNNEL_ROVER, who) != "":
		problem = "Taking the lent can should come off the farm rover."
	if problem == "" and (not is_equal_approx(_hand(gs, who), 6.0) or _rack(gs, gs.ROVER) != 0.0 or gs.rover_cans.has(gs.TUNNEL_ROVER)):
		problem = "The lent can must stay on the farm rover's key."
	if problem == "" and gs.stow_fuel_can(gs.TUNNEL_ROVER, who) != "":
		problem = "Stowing while lent should put the can back on the farm rover."
	gs.rover_fuel[gs.ROVER] = 0.0
	var tow: String = gs.leave_zone(who)
	if problem == "" and (tow != "" or gs.place_of(who) == gs.TUNNELS_ZONE):
		problem = "An empty lent rover must still tow home: %s" % tow
	if problem == "" and not is_equal_approx(_rack(gs, gs.ROVER), 6.0):
		problem = "The tow home must keep the can on the farm rover."
	gs.rover_lent = false
	gs.rover_lent_from = ""
	gs.fuel_in_hand[who] = 2.0
	var refused: String = gs.stow_fuel_can(gs.TUNNEL_ROVER, who)
	if problem == "" and (not refused.contains("no rack") or _hand(gs, who) != 2.0 or gs.rover_cans.has(gs.TUNNEL_ROVER)):
		problem = "The unlent field rover must refuse a stow and keep the can in hand, got %s." % refused
	_restore(held, gs)
	return problem


func test_saves_round_trip_old_saves_and_bad_entries() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _state()
	gs._set_up_farm(7)
	var problem: String = ""
	if float(gs.rover_cans.get(gs.ROVER, 0.0)) != RoverFuel.CAN_L or not gs.rover_fuel.is_empty():
		problem = "A new farm starts with one full spare can, and a full tank that is not stored."
	var players: Array[String] = [gs.HOST_PLAYER_ID]
	var guest: String = gs.let_in_guest("can_save", {}, players)
	var guest_rover: String = gs.rover_for(guest)
	if problem == "" and float(gs.rover_cans.get(guest_rover, 0.0)) != RoverFuel.CAN_L:
		problem = "A newly created guest rover gets one full spare can."
	gs.fuel_in_hand[gs.HOST_PLAYER_ID] = 4.0
	gs.rover_cans[gs.ROVER] = 0.0
	gs.rover_cans[guest_rover] = 0.0
	gs._fuel_kind_day[gs.HOST_PLAYER_ID] = 3
	var data: Dictionary = gs.farm_to_dict()
	var loaded: GameStateScript = _state()
	if problem == "" and loaded.farm_from_dict(data) != "":
		problem = "A can save should load."
	if problem == "" and (_hand(loaded, gs.HOST_PLAYER_ID) != 4.0 or _rack(loaded, gs.ROVER) != 0.0 or int(loaded._fuel_kind_day.get(gs.HOST_PLAYER_ID, -1)) != 3):
		problem = "Save must keep the hand can, the used rack and the kindness day."
	if problem == "" and _rack(loaded, guest_rover) != 0.0:
		problem = "A used guest spare must stay used."
	data.erase("rover_cans")
	data.erase("fuel_in_hand")
	data.erase("_fuel_kind_day")
	if problem == "" and (loaded.farm_from_dict(data) != "" or float(loaded.rover_cans.get(gs.ROVER, -1.0)) != RoverFuel.CAN_L):
		problem = "An old save with no can field gets one starter can on the host tractor."
	if problem == "" and loaded.rover_cans.has(guest_rover):
		problem = "An old save must not invent a can for a rover that already existed."
	data["rover_cans"] = { gs.ROVER: 0.0 }
	data["fuel_in_hand"] = {}
	data["_fuel_kind_day"] = {}
	if problem == "" and (loaded.farm_from_dict(data) != "" or _rack(loaded, gs.ROVER) != 0.0):
		problem = "An explicit empty rack must stay empty."
	var long_id: String = "r".repeat(CoopSession.MAX_TEXT + 1)
	var crowd: Dictionary = {}
	for i: int in gs.MAX_KNOWN_GUESTS + 3:
		crowd["p%d" % i] = 1.0
	for bad: Variant in [[], 5, { "": 1 }, { 3: 1 }, { long_id: 1 }, { "r": true }, { "r": "3" }, { "r": INF }, { "r": NAN }, { "r": -1 }, { "r": 10.1 }, { gs.TUNNEL_ROVER: 1.0 }, crowd]:
		data["rover_cans"] = bad
		if problem == "" and loaded.farm_dict_problem(data) == "":
			problem = "Invalid rover can accepted: %s" % [bad]
	data["rover_cans"] = { gs.ROVER: 0.0 }
	for bad_hand: Variant in [{ "": 1 }, { "p": -0.1 }, { "p": 11 }, { "p": NAN }]:
		data["fuel_in_hand"] = bad_hand
		if problem == "" and loaded.farm_dict_problem(data) == "":
			problem = "Invalid hand can accepted: %s" % [bad_hand]
	data["fuel_in_hand"] = {}
	data["_fuel_kind_day"] = { "": -1 }
	if problem == "" and loaded.farm_dict_problem(data) == "":
		problem = "A bad kindness stamp must be refused."
	gs.free()
	loaded.free()
	_restore(held)
	return problem


func test_removal_reconnect_and_guest_authority() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	var players: Array[String] = [gs.HOST_PLAYER_ID]
	var who: String = gs.let_in_guest("can_guest", {}, players)
	var rid: String = gs.rover_for(who)
	gs.rover_cans[rid] = 0.0
	gs.fuel_in_hand[who] = 3.0
	gs._fuel_kind_day[who] = 2
	gs.forget_place(who)
	var back: String = gs.let_in_guest("can_guest", {}, players)
	var problem: String = ""
	if who != back or _rack(gs, rid) != 0.0 or _hand(gs, who) != 3.0:
		problem = "Reconnect must not refill a used spare can or drop the one in hand."
	var host: GameStateScript = _state()
	host.fuel_in_hand[host.HOST_PLAYER_ID] = 4.0
	host.rover_cans[host.ROVER] = 0.0
	host._fuel_kind_day[host.HOST_PLAYER_ID] = 2
	host.credits = 80
	var guest: GameStateScript = _state()
	var bytes: PackedByteArray = FarmSync.capture(host)
	FarmCommands.guest = true
	var synced: String = FarmSync.update(bytes, guest)
	var before_hand: float = _hand(guest, guest.HOST_PLAYER_ID)
	var before_rack: float = _rack(guest, guest.ROVER)
	var before_credits: int = guest.credits
	var before_log: int = guest.phone_log.size()
	if synced != "" and problem == "":
		problem = "Fuel cans should sync with the farm: %s" % synced
	if problem == "" and (guest.buy_fuel_can(-1, guest.HOST_PLAYER_ID) == "" or guest.pour_fuel(guest.ROVER, guest.HOST_PLAYER_ID) == "" or guest.stow_fuel_can(guest.ROVER, guest.HOST_PLAYER_ID) == "" or guest.take_fuel_can(guest.ROVER, guest.HOST_PLAYER_ID) == ""):
		problem = "A guest must not apply fuel-can commands locally."
	if problem == "" and (_hand(guest, guest.HOST_PLAYER_ID) != before_hand or _rack(guest, guest.ROVER) != before_rack or guest.credits != before_credits or guest.phone_log.size() != before_log):
		problem = "A guest copy must keep the host's cans, credits and phone log."
	FarmCommands.guest = false
	gs._forget_a_guest(players)
	if problem == "" and (gs.rover_cans.has(rid) or gs.fuel_in_hand.has(who) or gs._fuel_kind_day.has(who)):
		problem = "Forgetting a player must drop their can, their rover's can and their kindness stamp."
	_restore(held, gs)
	host.free()
	guest.free()
	return problem


func test_hands_survive_and_a_dry_tractor_drives_again() -> String:
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var gs: GameStateScript = _state()
	var who: String = gs.HOST_PLAYER_ID
	var rid: String = gs.ROVER
	var bay: Vector3 = _bay()
	var parked := Vector3(36.0, 0.0, 14.0)
	_park(gs, rid, parked)
	gs.credits = 0
	gs.rover_fuel[rid] = 0.0
	gs.rover_cans[rid] = 0.0
	_stand(who, bay)
	var problem: String = ""
	if gs.buy_fuel_can(-1, who) != "" or _hand(gs, who) != RoverFuel.KIND_CAN_L:
		problem = "Broke, with a dry tractor, the walk to Bram should still yield a can."
	_stand(who, Vector3(200.0, 0.0, 200.0))
	gs.fuel_in_hand[who] = RoverFuel.KIND_CAN_L
	gs.get_into_rover(who)
	gs.go_to_bed(who)
	gs.leave_zone(who)
	if problem == "" and _hand(gs, who) != RoverFuel.KIND_CAN_L:
		problem = "Boarding, sleeping and towing must not drop a can held in the hands."
	_stand(who, parked)
	if problem == "" and gs.pour_fuel(rid, who) != "":
		problem = "The walk back should pour the can in."
	if problem == "" and (RoverFuel.is_empty(gs.rover_fuel_liters(rid)) or not is_equal_approx(gs.rover_fuel_liters(rid), RoverFuel.KIND_CAN_L)):
		problem = "The dry tractor should be holding the poured can."
	var rover := RoverController.new()
	rover.rover_id = "rover_can_drive"
	(Engine.get_main_loop() as SceneTree).root.add_child(rover)
	GameState.rover_fuel[rover.rover_id] = 0.0
	rover._applied_throttle = 1.0
	rover._drive(0.1)
	var dry: float = rover.speed_mps()
	GameState.rover_fuel[rover.rover_id] = gs.rover_fuel_liters(rid)
	rover._drive(0.1)
	var moving: float = rover.speed_mps()
	(Engine.get_main_loop() as SceneTree).root.remove_child(rover)
	rover.free()
	if problem == "" and (dry != 0.0 or moving <= 0.0):
		problem = "After the pour the tractor drives again, got dry %f and moving %f." % [dry, moving]
	gs.fuel_in_hand[who] = 1.0
	gs.rover_cans[rid] = 0.0
	gs.rover_fuel[rid] = RoverFuel.TANK_L
	var plan: Dictionary = gs.fuel_can_plan(who)
	if problem == "" and (plan.get("verb", "") != RoverFuel.VERB_STOW or plan.get("action", &"") != &"stow_fuel_can"):
		problem = "Beside a full rover with a can in hand, the key stows."
	gs.fuel_in_hand.clear()
	gs.rover_cans[rid] = 2.0
	plan = gs.fuel_can_plan(who)
	if problem == "" and plan.get("verb", "") != RoverFuel.VERB_TAKE:
		problem = "Beside a full rover with a rack can, the key takes it."
	gs.rover_fuel[rid] = 0.0
	gs.fuel_in_hand[who] = 1.0
	plan = gs.fuel_can_plan(who)
	if problem == "" and plan.get("verb", "") != RoverFuel.VERB_POUR:
		problem = "When the tank has room, the key pours."
	gs.rover_cans[rid] = 0.0
	plan = gs.fuel_can_plan(who, true)
	if problem == "" and plan.get("action", &"") != &"stow_fuel_can":
		problem = "The TAKE OR STOW row stows a can in hand even when the tank has room, got %s." % [plan]
	gs.fuel_in_hand.clear()
	CoopWalkers.out.erase(who)
	CoopWalkers.riding[who] = rid
	_park(gs, rid, bay)
	plan = gs.fuel_can_plan(who)
	if problem == "" and (plan.get("action", &"") != &"buy_fuel_can" or plan.get("verb", "") != RoverFuel.verb_buy()):
		problem = "In the bay the key offers the buy, got %s." % [plan]
	gs.fuel_in_hand[who] = RoverFuel.CAN_L
	if problem == "" and not gs.fuel_can_plan(who).is_empty():
		problem = "Full hands at the bay must not promise a buy."
	gs.fuel_in_hand.clear()
	_park(gs, rid, parked)
	if problem == "" and not gs.fuel_can_plan(who).is_empty():
		problem = "Riding away from the bay must not promise a fuel verb."
	_restore(held, gs)
	return problem
