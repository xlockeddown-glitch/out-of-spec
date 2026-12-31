extends RefCounted
## Where a guest has to be before the host answers: the field pad, the rover mini-game and Lin's bay.

const Commands := preload("res://scripts/autoload/FarmCommands.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Session := preload("res://scripts/autoload/CoopSession.gd")
const Rovers := preload("res://scripts/autoload/CoopRovers.gd")
const GUEST: String = "player_2"
const FAR := Vector3(49.0, 0.0, 49.0)
const BENCH: String = "Use the calibration bench in the dome."
const BAY: String = "Drive your rover into Bram's bay first."
const ON_FOOT: String = "Stand on foot beside the rover."


## Friends are in and the host has heard these poses, newer than its saved ones.
class Heard extends "res://scripts/autoload/CoopRovers.gd":
	var poses: Dictionary = {}

	func together() -> bool:
		return true

	func told_pose(rover_id: String) -> Variant:
		return poses.get(rover_id)


class LinLog extends "res://scripts/ui/field_phone_hud.gd":
	var lines: Array[String] = []

	func push_log(line: String, _refused: bool = false) -> void:
		lines.append(line)


## Runs `body` with a fresh host farm that has one guest, whose rover is far from everything.
func _with_guest(body: Callable) -> String:
	var clock_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.5
	var commands := Commands.new()
	var farm := Farm.new()
	var walkers := Walkers.new()
	var session := Session.new()
	var rovers := Rovers.new()
	farm.local_player_id = "player_1"
	farm.set_world_seed(424242)
	farm.build_registry()
	farm.ensure_player_rover(GUEST)
	farm.guest_ids["reach-guest".sha256_text()] = GUEST
	farm.walkers_node = walkers
	farm.rovers_node = rovers
	session.players.assign(["player_1", GUEST])
	walkers.farm = farm
	walkers.session = session
	walkers.rovers = rovers
	rovers.session = session
	rovers.farm = farm
	commands.rovers = rovers
	commands.state = farm
	commands.walkers = walkers
	commands.session = session
	_park(farm, farm.rover_for(GUEST), FAR)
	_park(farm, Farm.ROVER, FAR)
	var said: String = body.call(commands, farm, walkers)
	for node: Node in [commands, walkers, rovers, session, farm]:
		node.free()
	GameClock.elapsed_days = clock_day
	return said


func _park(farm: Node, rover: String, at: Vector3) -> void:
	farm.rover_transforms[rover] = Transform3D(Basis.IDENTITY, at)


func _calibrate(commands: Node, id: String) -> Dictionary:
	return commands.execute(GUEST, &"calibrate_at_bench", [id])


func _pad() -> Vector3:
	return Vector3(StationLayout.FIELD_CAL_PAD.x, 0.0, StationLayout.FIELD_CAL_PAD.y)


func test_the_field_pad_takes_only_its_own_instruments() -> String:
	return _with_guest(func(commands: Node, farm: Node, _walkers: Node) -> String:
		if farm.phone_loom_problem() == "":
			return "The Loom should be locked on a new farm."
		_park(farm, farm.rover_for(GUEST), _pad())
		for id: String in [Farm.TIRE_ID, Farm.STEERING_ID]:
			farm.owned_standards.get_or_add(farm.get_sensor(id).calibrated_by, GameClock.get_day_index())
			var record: Dictionary = _calibrate(commands, id)
			if record.is_empty() or record.get("refused", false):
				return "%s was refused on the pad: %s" % [id, record]
		var other: Dictionary = _calibrate(commands, Farm.HYGROMETER_ID)
		return "" if other.get("reason", "") == BENCH else "The pad took a hygrometer: %s" % other)


func test_the_field_pad_needs_the_rover_on_it() -> String:
	return _with_guest(func(commands: Node, farm: Node, _walkers: Node) -> String:
		for at: Vector3 in [Vector3.ZERO, FAR]:
			_park(farm, farm.rover_for(GUEST), at)
			var record: Dictionary = _calibrate(commands, Farm.TIRE_ID)
			if record.get("reason", "") != BENCH:
				return "A rover at %s should be refused: %s" % [at, record]
		return "")


func test_the_phone_loom_calibrates_from_the_farm() -> String:
	return _with_guest(func(commands: Node, farm: Node, _walkers: Node) -> String:
		farm.lab_gates_kept.append(Farm.LOOM_GATE)
		farm.quest_state[Farm.GOSSAMER_QUEST_ID] = {"done": 0}
		if farm.phone_loom_problem() != "":
			return "The Loom should be open: " + farm.phone_loom_problem()
		var record: Dictionary = _calibrate(commands, Farm.HYGROMETER_ID)
		return "" if not record.is_empty() and not record.get("refused", false) else "The Loom was refused: %s" % record)


func test_the_rover_game_starts_from_the_seat_or_beside_any_rover() -> String:
	return _with_guest(func(commands: Node, farm: Node, walkers: Node) -> String:
		var ask := func() -> Dictionary: return commands.execute(GUEST, &"start_minigame", [CoopWatch.ROVER, ""])
		var seated: Dictionary = ask.call()
		if not seated.get("ok", false):
			return "Refused from the driver's seat: %s" % seated
		walkers.stand(GUEST, Vector3.ZERO, 0)
		var alone: Dictionary = ask.call()
		if alone.get("reason", "") != ON_FOOT:
			return "Standing far from every rover should be refused: %s" % alone
		_park(farm, Farm.ROVER, Vector3(1.0, 0.0, 0.0))
		var beside: Dictionary = ask.call()
		return "" if beside.get("ok", false) else "Refused beside the host's rover: %s" % beside)


func test_lin_buys_from_the_rover_the_guest_is_driving() -> String:
	return _with_guest(func(commands: Node, farm: Node, walkers: Node) -> String:
		farm.harvest_bin.append({"crop_id": "dust_turnip", "in_spec": true})
		var bay: Vector3 = BramBay.pose().origin
		walkers.borrowed[GUEST] = Farm.ROVER
		_park(farm, farm.rover_for(GUEST), bay)
		var why: String = commands._guest_reach_reason(GUEST, &"sell_harvest_to_lin", [])
		if why != BAY or commands.execute(GUEST, &"sell_harvest_to_lin", []) != 0 or farm.harvest_bin.size() != 1:
			return "Only their own parked rover is in the bay, so nothing should sell. It said: " + why
		_park(farm, farm.rover_for(GUEST), FAR)
		_park(farm, Farm.ROVER, bay)
		farm.player_places[GUEST] = [ZonePresence.DOME, 0]
		if commands._guest_reach_reason(GUEST, &"sell_harvest_to_lin", []) != BAY:
			return "A guest inside the dome cannot sell in the bay."
		farm.player_places[GUEST] = [ZonePresence.FARM, 0]
		var paid: int = commands.execute(GUEST, &"sell_harvest_to_lin", [])
		return "" if paid > 0 and farm.harvest_bin.is_empty() else "The borrowed rover is in the bay, but the sale paid %d." % paid)


func test_a_guest_reads_why_lin_did_not_buy() -> String:
	return _with_guest(func(commands: Node, farm: Node, _walkers: Node) -> String:
		# On the guest's own copy they are the local player, and the host's answer is only 0.
		farm.local_player_id = GUEST
		var why: String = commands.reach_reason(GUEST, &"sell_harvest_to_lin", [])
		if commands.nothing_sold_text(why, GUEST) != "No sale confirmed. " + BAY:
			return "The guest reads: " + commands.nothing_sold_text(why, GUEST)
		_park(farm, farm.rover_for(GUEST), BramBay.pose().origin)
		return "" if commands.reach_reason(GUEST, &"sell_harvest_to_lin", []) == "" else "A rover in the bay has no problem.")


func test_a_passenger_reaches_with_the_rover_they_ride() -> String:
	return _with_guest(func(commands: Node, farm: Node, walkers: Node) -> String:
		walkers.riding[GUEST] = Farm.ROVER
		var own: String = farm.rover_for(GUEST)
		var bay: Vector3 = BramBay.pose().origin
		for spot: Array in [[&"calibrate_at_bench", [Farm.TIRE_ID], _pad(), BENCH],
				[&"sell_harvest_to_lin", [], bay, BAY]]:
			_park(farm, own, spot[2])
			_park(farm, Farm.ROVER, FAR)
			if commands._guest_reach_reason(GUEST, spot[0], spot[1]) != spot[3]:
				return "%s took a passenger for where their own rover stands." % spot[0]
			_park(farm, own, FAR)
			_park(farm, Farm.ROVER, spot[2])
			if commands._guest_reach_reason(GUEST, spot[0], spot[1]) != "":
				return "%s: the ridden rover is at the spot." % spot[0]
		# The commands themselves still ask a passenger to get off.
		if _calibrate(commands, Farm.TIRE_ID).get("reason", "") != CoopWalkers.RIDING_REFUSAL:
			return "The pad let a passenger through."
		farm.harvest_bin.append({"crop_id": "dust_turnip", "in_spec": true})
		var paid: int = commands.execute(GUEST, &"sell_harvest_to_lin", [])
		return "" if paid == 0 and farm.harvest_bin.size() == 1 else "Lin bought from a passenger.")


func test_a_walker_beside_the_tunnel_rover_needs_the_same_depth() -> String:
	return _with_guest(func(commands: Node, farm: Node, walkers: Node) -> String:
		farm.rover_zone = ZoneDepth.ZONE
		farm.rover_depth = 0
		var at := Vector3(3.0, 0.0, 3.0)
		_park(farm, Farm.TUNNEL_ROVER, at)
		for depth: int in [0, 1]:
			farm.player_places[GUEST] = [ZoneDepth.ZONE, depth]
			walkers.in_zone[GUEST] = {"zone": ZoneDepth.ZONE, "depth": depth, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}
			var answer: Dictionary = commands.execute(GUEST, &"start_minigame", [CoopWatch.ROVER, ""])
			if depth == 0 and not answer.get("ok", false):
				return "Refused beside the tunnel rover: %s" % answer
			if depth == 1 and answer.get("reason", "") != ON_FOOT:
				return "A walker a depth below the tunnel rover should be refused: %s" % answer
		return "")


## The host judges by the last pose it heard, so a saved one that lags does not count.
func test_the_heard_rover_pose_beats_the_saved_one() -> String:
	return _with_guest(func(commands: Node, farm: Node, walkers: Node) -> String:
		var heard := Heard.new()
		heard.farm = farm
		heard.session = commands.session
		farm.rovers_node = heard
		var own: String = farm.rover_for(GUEST)
		farm.owned_standards.get_or_add(farm.get_sensor(Farm.TIRE_ID).calibrated_by, GameClock.get_day_index())
		farm.harvest_bin.append({"crop_id": "dust_turnip", "in_spec": true})
		var said: String = ""
		heard.poses[own] = Transform3D(Basis.IDENTITY, FAR)
		_park(farm, own, _pad())
		if _calibrate(commands, Farm.TIRE_ID).get("reason", "") != BENCH:
			said = "The pad went by the saved pose."
		heard.poses[own] = Transform3D(Basis.IDENTITY, _pad())
		_park(farm, own, FAR)
		if said == "" and _calibrate(commands, Farm.TIRE_ID).get("refused", false):
			said = "Refused though the rover was heard on the pad."
		heard.poses[own] = Transform3D(Basis.IDENTITY, BramBay.pose().origin)
		if said == "" and commands.execute(GUEST, &"sell_harvest_to_lin", []) <= 0:
			said = "Refused though the rover was heard in the bay."
		farm.rovers_node = walkers.rovers
		heard.free()
		return said)


## No walker pose has arrived and the screens use none of it: the rover's place and the guest's are
## enough. A rover with no position at all is refused with the usual line.
func test_missing_pose_data_answers_as_the_screen_expects() -> String:
	return _with_guest(func(commands: Node, farm: Node, walkers: Node) -> String:
		if walkers.is_out(GUEST) or walkers.in_dome.has(GUEST):
			return "The guest should start with no pose."
		var own: String = farm.rover_for(GUEST)
		farm.owned_standards.get_or_add(farm.get_sensor(Farm.TIRE_ID).calibrated_by, GameClock.get_day_index())
		farm.harvest_bin.append({"crop_id": "dust_turnip", "in_spec": true})
		farm.rover_transforms.erase(own)
		if _calibrate(commands, Farm.TIRE_ID).get("reason", "") != BENCH:
			return "A rover with no position passed the pad."
		if commands._guest_reach_reason(GUEST, &"sell_harvest_to_lin", []) != BAY:
			return "A rover with no position passed the bay."
		var game: Dictionary = commands.execute(GUEST, &"start_minigame", [CoopWatch.ROVER, ""])
		if not game.get("ok", false):
			return "The rover game was refused with no walker pose: %s" % game
		farm.player_places[GUEST] = [ZonePresence.DOME, 0]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 21.0)
		farm.credits = 100000
		farm.crystal_ore = 1000
		farm.tier1_unlocked = true
		farm.lab_gates_kept = farm.all_lab_gate_ids()
		farm.buy_standard("field_meter_dc")
		farm.oirm_calibrate("field_meter_dc", GameClock.get_day_index())
		farm.send_to_oirm("field_meter_dc")
		farm.at_oirm.clear()
		for standard: String in farm.kestrel_catalog():
			if farm.kestrel_purchase_problem(standard) == "":
				var bought: String = commands.execute(GUEST, &"buy_from_kestrel", [standard])
				return "" if bought == "" else "Kestrel refused a guest at the airlock: " + bought
		return "Kestrel had nothing to sell.")


## The farm scene's own sale, on a guest whose host answers 0.
func test_the_farm_scene_says_why_a_sale_paid_nothing() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var id: String = GameState.local_player_id
	var rid: String = GameState.rover_for(id)
	var was_guest: bool = FarmCommands.guest
	var was_remote: Callable = FarmCommands.remote
	var transforms: Dictionary = GameState.rover_transforms.duplicate()
	var places: Dictionary = GameState.player_places.duplicate(true)
	var out: Dictionary = CoopWalkers.out.duplicate(true)
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> int: return 0
	GameState.rover_transforms[rid] = Transform3D(Basis.IDENTITY, FAR)
	GameState.player_places[id] = [ZonePresence.FARM, 0]
	CoopWalkers.out.erase(id)
	# Attached after ready, so no farm is built.
	var main := Node.new()
	main.process_mode = Node.PROCESS_MODE_DISABLED
	tree.root.add_child(main)
	main.set_script(load("res://scripts/main_farm.gd"))
	var log := LinLog.new()
	main._hud = log
	await main._sell_to_lin()
	FarmCommands.remote = Callable()
	var local: String = FarmCommands.local_refusal(&"sell_harvest_to_lin")
	await main._sell_to_lin()
	var lines: Array[String] = log.lines.duplicate()
	main.set_script(null)
	main.free()
	log.free()
	FarmCommands.guest = was_guest
	FarmCommands.remote = was_remote
	GameState.rover_transforms = transforms
	GameState.player_places = places
	CoopWalkers.out = out
	if local == "" or local == BAY:
		return "A guest with no host should have a refusal of their own: '%s'" % local
	var wanted: Array[String] = ["LIN: No sale confirmed. " + BAY, "LIN: No sale confirmed. " + local]
	return "" if lines == wanted else "The screen showed %s, not %s." % [lines, wanted]
