extends RefCounted
## The "[E] verb" prompt in the rover-zone scenes: every target E answers names a verb
## (none reads "Use"), in the order E answers it, and a target E would only refuse is silent.

const SCENES: Array[String] = [
	"res://scenes/basalt_tunnels.tscn", "res://scenes/colony_mine.tscn", "res://scenes/flooded_aquifer.tscn",
	"res://scenes/ice_caves.tscn", "res://scenes/olympus_caves.tscn", "res://scenes/valles_marineris.tscn"]


## A zone scene, not in the tree, with the nodes _ready would wire.
func _zone(path: String) -> Node:
	var scene: Node = (load(path) as PackedScene).instantiate()
	scene.set(&"_rover", scene.find_child("Rover", true, false))
	scene.set(&"_exit_pad", scene.find_child("ExitPad", true, false))
	# The rover is here: it is in a zone, not on the farm.
	GameState.rover_zone = GameState.TUNNELS_ZONE
	scene.set(&"_hub_near", {})
	scene.set(&"_in_reach", false)
	return scene


func _verb(scene: Node) -> String:
	var target: Dictionary = scene.call(&"verb_target")
	return str(target.get("verb", ""))


func test_nothing_in_reach_says_nothing() -> String:
	var zone_was: String = GameState.rover_zone
	var result: String = _run_nothing_in_reach_says_nothing(zone_was)
	GameState.rover_zone = zone_was
	return result


func _run_nothing_in_reach_says_nothing(_zone_was: String) -> String:
	var problem: String = ""
	for path: String in SCENES:
		var scene: Node = _zone(path)
		if _verb(scene) != "":
			problem = "%s: open ground must show no verb, got \"%s\"" % [path, _verb(scene)]
		scene.free()
	return problem


func test_the_exit_and_the_catch_name_their_verbs() -> String:
	var zone_was: String = GameState.rover_zone
	var result: String = _run_the_exit_and_the_catch_name_their_verbs(zone_was)
	GameState.rover_zone = zone_was
	return result


func _run_the_exit_and_the_catch_name_their_verbs(_zone_was: String) -> String:
	var problem: String = ""
	var lent: bool = GameState.rover_lent
	GameState.rover_lent = true
	for path: String in SCENES:
		var scene: Node = _zone(path)
		GameState.rover_lent = true
		var pad: ParkingPad = scene.get(&"_exit_pad")
		pad.rover_inside = true
		var out: String = _verb(scene)
		scene.set(&"_below", true)
		var up: String = _verb(scene)
		pad.rover_inside = false
		scene.set(&"_below", false)
		scene.set(&"_in_reach", true)
		var catch_verb: String = _verb(scene)
		if out != "Drive out" or up != "Go up" or catch_verb != "Open catch cup":
			problem = "%s: exit \"%s\", up \"%s\", catch \"%s\"" % [path, out, up, catch_verb]
		scene.free()
	GameState.rover_lent = lent
	return problem


func test_every_hub_kind_names_a_verb() -> String:
	var zone_was: String = GameState.rover_zone
	var result: String = _run_every_hub_kind_names_a_verb(zone_was)
	GameState.rover_zone = zone_was
	return result


func _run_every_hub_kind_names_a_verb(_zone_was: String) -> String:
	var expected: Dictionary = {
		"res://scenes/basalt_tunnels.tscn": { "rack": "Take a beacon", "board": "Read the board", "spot": "Set the beacon", "find": "Take the find", "lift": "" },
		"res://scenes/colony_mine.tscn": { "crate": "Buy a prop", "sign": "Read the sign", "rockfall": "Shore it up", "find": "Take the find" },
		"res://scenes/flooded_aquifer.tscn": { "crate": "crate", "sign": "Read the sign", "pool": "Pump it dry", "seal": "Shut the valve" },
		"res://scenes/ice_caves.tscn": { "crate": "Buy a heater", "sign": "Read the sign", "pod": "pod", "find": "Take the find" },
		"res://scenes/olympus_caves.tscn": { "sign": "Read the sign", "find": "Take the find" },
		"res://scenes/valles_marineris.tscn": { "sign": "Read the sign", "find": "Take the find" },
	}
	var problem: String = ""
	for path: String in expected:
		var scene: Node = _zone(path)
		for kind: String in expected[path]:
			scene.set(&"_hub_near", { "kind": kind, "id": "" })
			var got: String = _verb(scene)
			var want: String = str(expected[path][kind])
			if want == "crate":
				want = "Check the pump" if GameState.pump_owned else "Buy the pump"
			elif want == "pod":
				want = "" if GameState.test_pod_opened_today() else "Open the pod"
			if got != want or got == "Use":
				problem = "%s: %s should read \"%s\", got \"%s\"" % [path, kind, want, got]
		scene.free()
	return problem


func test_the_camp_names_what_e_does() -> String:
	var zone_was: String = GameState.rover_zone
	var result: String = _run_the_camp_names_what_e_does(zone_was)
	GameState.rover_zone = zone_was
	return result


func _run_the_camp_names_what_e_does(_zone_was: String) -> String:
	var scene: Node = _zone(SCENES[0])
	var supplies: int = GameState.camp_supplies
	scene.set(&"_hub_near", { "kind": "camp", "id": "0" })
	var bed: bool = CoopBeds.in_bed.has(GameState.local_player_id)
	CoopBeds.in_bed.erase(GameState.local_player_id)
	GameState.camp_supplies = 0
	var buy: String = _verb(scene)
	GameState.camp_supplies = 2
	var sleep: String = _verb(scene)
	GameState.camp_supplies = supplies
	if bed:
		CoopBeds.in_bed.append(GameState.local_player_id)
	scene.free()
	return "" if buy == "Buy supplies" and sleep == "Sleep" else "Camp: buy \"%s\", sleep \"%s\"" % [buy, sleep]


func test_the_first_target_in_the_order_wins() -> String:
	var zone_was: String = GameState.rover_zone
	var lent: bool = GameState.rover_lent
	var scene: Node = _zone(SCENES[0])
	GameState.rover_lent = false
	var pad: ParkingPad = scene.get(&"_exit_pad")
	pad.rover_inside = true
	scene.set(&"_in_reach", true)
	scene.set(&"_hub_near", { "kind": "find", "id": "f0" })
	var exit_first: String = _verb(scene)
	pad.rover_inside = false
	var catch_first: String = _verb(scene)
	scene.set(&"_in_reach", false)
	var hub_last: String = _verb(scene)
	GameState.rover_zone = ""
	var away_first: String = _verb(scene)
	GameState.rover_zone = zone_was
	GameState.rover_lent = lent
	scene.free()
	if exit_first != "Go home" or catch_first != "Open catch cup" or hub_last != "Take the find" or away_first != "Go to the farm":
		return "Order: \"%s\", \"%s\", \"%s\", \"%s\"" % [exit_first, catch_first, hub_last, away_first]
	return ""


func test_the_way_down_and_the_lift_name_what_e_does() -> String:
	var zone_was: String = GameState.rover_zone
	var scene: Node = _zone(SCENES[0])
	scene.set(&"_hub_near", { "kind": "hatch", "id": "" })
	var open_hatch: String = _verb(scene)
	scene.set(&"_hub_near", { "kind": "lift", "id": "repaired" })
	var ride: String = _verb(scene)
	scene.set(&"_hub_near", { "kind": "lift", "id": "broken" })
	var broken_hub: String = _verb(scene)
	scene.set(&"_built_depth", ZoneDepth.LIFT_EVERY)
	var repair: String = _verb(scene)
	# A hatch the farm may not go through yet (deep_problem) is silent: E would only refuse.
	scene.set(&"_built_depth", 3)
	scene.set(&"_hub_near", { "kind": "hatch", "id": "" })
	var deep: String = _verb(scene)
	var shut: bool = ZoneDepth.is_deep(4) and GameState.deep_problem(GameState.TUNNELS_ZONE) != ""
	GameState.rover_zone = zone_was
	scene.free()
	if broken_hub != "":
		return "A broken lift can only be repaired below. The hub offered '%s'." % broken_hub
	if open_hatch != "Go down" or ride != "Ride the lift" or repair != "Repair the lift":
		return "Hatch \"%s\", lift \"%s\" and \"%s\"" % [open_hatch, ride, repair]
	return "" if (deep == "") == shut else "Deep hatch \"%s\" but shut is %s" % [deep, shut]


func test_the_camp_gets_up_a_sleeper() -> String:
	var zone_was: String = GameState.rover_zone
	var scene: Node = _zone(SCENES[0])
	scene.set(&"_hub_near", { "kind": "camp", "id": "0" })
	var was_in_bed: bool = CoopBeds.in_bed.has(GameState.local_player_id)
	if not was_in_bed:
		CoopBeds.in_bed.append(GameState.local_player_id)
	var verb: String = _verb(scene)
	if not was_in_bed:
		CoopBeds.in_bed.erase(GameState.local_player_id)
	GameState.rover_zone = zone_was
	scene.free()
	return "" if verb == "Get up" else "Camp asleep: \"%s\"" % verb


func test_guest_tow_cost_follows_console_arrival() -> String:
	var zone: String = GameState.rover_zone
	var saved := [FarmCommands.guest, GameState._ore_at_entry, GameState.crystal_ore, GameState._console_arrivals]
	var scene := _zone(SCENES[0])
	GameState._ore_at_entry = 5
	GameState.crystal_ore = 35
	GameState._console_arrivals = {GameState.local_player_id: true}
	var sent := FarmSync.clock()
	GameState._console_arrivals = {}
	FarmCommands.guest = true
	var problem := FarmSync.follow_clock(sent)
	if "ore" in str(scene.call("_tow_verb")):
		problem = "The guest's console tow included ore."
	sent.erase("console_arrivals")
	if FarmSync.follow_clock(sent) != "" or "ore" not in str(scene.call("_tow_verb")):
		problem = "An older clock left the console discount in place."
	sent.console_arrivals = [7]
	if FarmSync.follow_clock(sent) == "":
		problem = "A bad list of arrivals was accepted."
	scene.free()
	GameState.rover_zone = zone
	FarmCommands.guest = saved[0]
	GameState._ore_at_entry = saved[1]
	GameState.crystal_ore = saved[2]
	GameState._console_arrivals = saved[3]
	return problem


func test_spent_suit_and_pack_explain_the_wait_on_both_screens() -> String:
	for words: String in [VallesDepth.air_text(100), VallesDepth.air_out_reply(),
			OlympusDepth.heat_text(100), OlympusDepth.heat_out_reply(),
			PolarDepth.cold_text(100), PolarDepth.cold_out_reply()]:
		if not words.contains("Wait") or not words.contains("hour") or not words.contains("farm"):
			return "Missing the wait at the farm: " + words
	return ""
