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
		"res://scenes/basalt_tunnels.tscn": { "rack": "Take a beacon", "board": "Read the board", "spot": "Set the beacon", "find": "Take the find", "lift": "Repair the lift" },
		"res://scenes/colony_mine.tscn": { "crate": "Buy a prop", "sign": "Read the sign", "rockfall": "Shore it up", "find": "Take the find" },
		"res://scenes/flooded_aquifer.tscn": { "crate": "", "sign": "Read the sign", "pool": "Pump it dry", "seal": "Shut the valve" },
		"res://scenes/ice_caves.tscn": { "crate": "Buy a heater", "sign": "Read the sign", "pod": "", "find": "Take the find" },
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
			if want == "":
				# Pump crate and test pod depend on the farm's state: just never "Use" or empty.
				want = got
				if got == "" or got == "Use":
					problem = "%s: %s needs a verb" % [path, kind]
			elif got != want:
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
	GameState.camp_supplies = 0
	var buy: String = _verb(scene)
	GameState.camp_supplies = 2
	var sleep: String = _verb(scene)
	GameState.camp_supplies = supplies
	scene.free()
	return "" if buy == "Buy supplies" and sleep == "Sleep" else "Camp: buy \"%s\", sleep \"%s\"" % [buy, sleep]
