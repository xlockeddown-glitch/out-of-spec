extends "res://tests/coop_net.gd"
## The Lava Tubes' quests of docs/design/zones.md 10.3 after Beacon Run: Orin's Cool Hand
## (two vents driven through on their cool half) and his daily ask for three vent samples.
## Each from offer to payout, alone and as a guest on a real connection, with old saves.
## The clock, SaveGame.farm_open and the guest flag are put back.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const TunnelsScene: PackedScene = preload("res://scenes/basalt_tunnels.tscn")
const HOST: String = "player_1"
const FRIEND: String = "player_2"
const ZONE: String = "lava_tubes"
const COOL_HAND: String = "cool_hand"
const VENTS: String = "daily_orin_vents"
const SEED: int = 424242
const DAY: int = 4


func _quest(id: String) -> Dictionary:
	return DataManager.get_record(&"quests", id, "quests")


func _set_up(gs: GameStateScript, beacons_done: bool = true) -> void:
	gs.set_world_seed(SEED)
	gs.reset_credibility()
	gs.local_player_id = HOST
	gs.lab_xp = gs.xp_for_level(5)
	gs.zones_unlocked.append(ZONE)
	if beacons_done:
		_finish_beacons(gs)


func _finish_beacons(gs: GameStateScript) -> void:
	for spot: String in LavaHub.SPOTS:
		gs.beacons_placed.append(spot)
	gs.quest_state["beacon_run"] = { "accepted": 1, "steps_done": ["place"], "base": {}, "shown": {}, "players": [HOST], "done": 1 }


func _farm(beacons_done: bool = true) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	_set_up(gs, beacons_done)
	return gs


## Runs `body` with the clock at the start of DAY and only `ids` of the shipped quests
## (all of them if none), and puts everything back.
func _on_day(body: Callable, ids: Array[String] = []) -> String:
	var elapsed: float = GameClock.elapsed_days
	var paused: bool = GameClock.paused
	var open: bool = SaveGame.farm_open
	var table: Dictionary = DataManager._records[&"quests"]
	var shipped: Dictionary = table["quests"]
	if not ids.is_empty():
		var some: Dictionary = {}
		for id: String in ids:
			some[StringName(id)] = _quest(id)
		table["quests"] = some
	GameClock.paused = true
	GameClock.elapsed_days = float(DAY - 1)
	var out: Variant = body.call()
	table["quests"] = shipped
	FarmCommands.guest = false
	GameClock.elapsed_days = elapsed
	GameClock.paused = paused
	SaveGame.farm_open = open
	return out if out is String else "The test stopped early or did not return a String."


func _put(gs: GameStateScript, depth: int, who: String = HOST) -> void:
	gs.rover_zone = ZONE
	gs.rover_depth = depth
	gs.player_places[who] = [ZONE, depth]


func _place(depth: int, cell: Vector2i) -> Vector3:
	return TunnelRock.at_in(ZoneDepth.layout(SEED, ZONE, depth, DAY)["grid"], cell)


func _vent(depth: int = 1) -> Dictionary:
	return ZoneHazards.vents_for(SEED, ZONE, depth, DAY)[0]


## Two floor cells on either side of the vent.
func _sides(depth: int, vent: Dictionary) -> Array[Vector2i]:
	var grid: PackedStringArray = ZoneDepth.layout(SEED, ZONE, depth, DAY)["grid"]
	var cell: Vector2i = vent["cell"]
	for step: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(-1, 1)]:
		var a: Vector2i = cell + step
		var b: Vector2i = cell - step
		if grid[a.y][a.x] == "." and grid[b.y][b.x] == ".":
			return [a, b]
	return []


## The clock on DAY when `vent` is `minute` minutes into its cycle (from 40 on it is cool).
func _clock_at(vent: Dictionary, minute: int) -> float:
	var start: int = (DAY - 1) * 1440
	return float(start + posmod(minute - int(vent["phase"]) - start, ZoneHazards.PERIOD) + 200) / 1440.0


## `who` drives the zone's rover through the cells, as the host hears it each tick.
func _drive(gs: GameStateScript, depth: int, cells: Array, who: String = HOST) -> void:
	for cell: Vector2i in cells:
		var at: Vector3 = _place(depth, cell)
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
		gs.watch_vents(gs.TUNNEL_ROVER, at, who)


func _passes(gs: GameStateScript, who: String = HOST) -> int:
	return gs.action_count(gs.COOL_PASS_COUNT, who)


func _entry(gs: GameStateScript, id: String, who: String = HOST) -> Dictionary:
	return (gs.player_quest_state.get(who, {}) as Dictionary).get(id, {})


func _done(gs: GameStateScript, id: String, who: String = HOST) -> bool:
	return int(_entry(gs, id, who).get("done", -1)) >= 0


## Every sample of the day, as [depth, id, cell].
func _samples() -> Array:
	var out: Array = []
	for depth: int in ZoneHazards.VENT_DEPTHS:
		for sample: Dictionary in ZoneHazards.samples_for(SEED, ZONE, depth, DAY):
			out.append([depth, str(sample["id"]), sample["cell"]])
	return out


func _take(gs: GameStateScript, sample: Array, who: String = HOST) -> String:
	_put(gs, sample[0], who)
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, _place(sample[0], sample[2]))
	return gs.take_find(sample[1], DAY, who)


# --- The data --------------------------------------------------------------------

func test_the_two_quests_are_orin_s_and_their_data_is_right() -> String:
	var problems: PackedStringArray = []
	for id: String in [COOL_HAND, VENTS]:
		var quest: Dictionary = _quest(id)
		if quest.is_empty() or QuestEngine.data_problem(quest) != "":
			problems.append("%s: %s" % [id, "not shipped" if quest.is_empty() else QuestEngine.data_problem(quest)])
			continue
		if quest["giver"] != "orin" or quest["scope"] != "player" or quest["gates"].get("quest_done") != "beacon_run":
			problems.append("%s is a player's own, from Orin, after Beacon Run." % id)
		for path: String in [str(quest["offer_line"]), str(quest["rewards"]["phone"])]:
			if QuestEngine.phone_line(path) == path:
				problems.append("%s: no text at %s" % [id, path])
	if GameStateScript.COOL_PASS_COUNT != str(_quest(COOL_HAND)["steps"][0]["counter"]):
		problems.append("Cool Hand counts %s." % _quest(COOL_HAND)["steps"][0]["counter"])
	if GameStateScript.FIND_PREFIX + ZONE + ":" + ZoneHazards.SAMPLE != str(_quest(VENTS)["steps"][0]["counter"]):
		problems.append("The ask counts %s." % _quest(VENTS)["steps"][0]["counter"])
	if int(_quest(VENTS)["steps"][0]["at_least"]) != ZoneHazards.SAMPLE_ASK or int(_quest(VENTS)["offer"]["at_least"]) != ZoneHazards.SAMPLE_ASK:
		problems.append("The ask wants what its offer looks for.")
	return "\n".join(problems)


func test_the_zone_s_board_lists_cool_hand() -> String:
	var own: Dictionary = { COOL_HAND: { "steps_done": [], "done": -1 } }
	for line: String in LavaHub.board_lines(QuestEngine.quests(), {}, own, 0):
		if line.contains("Cool Hand"):
			return ""
	return "The Lava Tubes' board does not list Cool Hand."


# --- The vent samples ------------------------------------------------------------

func test_every_day_has_enough_samples_for_the_ask() -> String:
	for seed_value: int in [SEED, 7, 99991, 12345]:
		for day: int in range(1, 121):
			if ZoneHazards.samples_left(seed_value, day, []) < ZoneHazards.SAMPLE_ASK:
				return "Seed %d day %d has only %d vent samples." % [seed_value, day, ZoneHazards.samples_left(seed_value, day, [])]
	return ""


func test_only_a_vent_s_own_id_is_a_sample_s() -> String:
	for id: String in ["d1_v0", "d2_v1", "d3_v1"]:
		if ZoneDepth.taken_problem({ ZONE: { "day": 3, "ids": [id] } }) != "":
			return "%s is a sample's id." % id
	for id: String in ["d4_v0", "d1_v2", "d01_v0", "v0", "d1_v+0"]:
		if ZoneDepth.taken_problem({ ZONE: { "day": 3, "ids": [id] } }) == "":
			return "%s is no sample's id." % id
	if ZoneDepth.taken_problem({ "flooded_aquifer": { "day": 3, "ids": ["d1_v0"] } }) == "":
		return "The Aquifer has no vents."
	return ""


func test_a_sample_is_taken_once_by_the_rover_beside_its_vent() -> String:
	return _on_day(func() -> String:
		var gs: GameStateScript = _farm()
		var problems: PackedStringArray = []
		var sample: Array = _samples()[0]
		var ore: int = gs.crystal_ore
		var credits: int = gs.credits
		var left: int = gs.vent_samples_left()
		_put(gs, 1)
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, _place(1, ZoneDepth.START_CELL))
		if gs.take_find(sample[1], DAY, HOST) == "":
			problems.append("Taken from too far away")
		if gs.take_find("d2_v0", DAY, HOST) == "":
			problems.append("Another depth's sample was taken")
		var why: String = _take(gs, sample)
		if why != "":
			problems.append("Refused beside the vent: %s" % why)
		if _take(gs, sample) == "" or _take(gs, sample, FRIEND) == "":
			problems.append("The same vent gave two samples in a day")
		if gs.credits != credits + int(ZoneDepth.REWARDS["vent_sample"]["credits"]) or gs.crystal_ore != ore:
			problems.append("It paid %d CR and %d ore" % [gs.credits - credits, gs.crystal_ore - ore])
		if gs.vent_samples_left() != left - 1:
			problems.append("%d samples left of %d" % [gs.vent_samples_left(), left])
		gs.free()
		return "\n".join(problems))


func test_the_ask_from_offer_to_payout_and_paid_once() -> String:
	return _on_day(func() -> String:
		var gs: GameStateScript = _farm()
		gs.update_quests()
		if _entry(gs, VENTS).is_empty():
			gs.free()
			return "The morning did not bring the ask."
		var problems: PackedStringArray = []
		var credits: int = gs.credits
		var found: int = 0
		for sample: Array in _samples():
			if _done(gs, VENTS) != (found >= 3):
				problems.append("Done %s after %d samples" % [_done(gs, VENTS), found])
			if _take(gs, sample) != "":
				problems.append("Sample %s was refused" % sample[1])
			found += 1
			gs.update_quests([], false)
		gs.update_quests()
		var paid: int = gs.credits - credits - found * int(ZoneDepth.REWARDS["vent_sample"]["credits"])
		if not _done(gs, VENTS) or paid != 50 or gs.held_xp_certificates(HOST).size() != 1:
			problems.append("Done %s, %d CR, certificates %s" % [_done(gs, VENTS), paid, gs.held_xp_certificates(HOST)])
		gs.free()
		return "\n".join(problems), [VENTS])


func test_the_ask_waits_for_beacon_run_and_for_three_samples_left() -> String:
	return _on_day(func() -> String:
		var gs: GameStateScript = _farm(false)
		var problems: PackedStringArray = []
		var dailies: Array[Dictionary] = QuestEngine.daily_quests()
		if not QuestEngine.pick_daily(gs, dailies, HOST, DAY).is_empty():
			problems.append("Asked before Beacon Run was done")
		_finish_beacons(gs)
		var samples: Array = _samples()
		while gs.vent_samples_left() > 3:
			_take(gs, samples.pop_front(), FRIEND)
		if QuestEngine.pick_daily(gs, dailies, HOST, DAY).is_empty():
			problems.append("Not asked with three samples left")
		_take(gs, samples.pop_front(), FRIEND)
		if not QuestEngine.pick_daily(gs, dailies, HOST, DAY).is_empty():
			problems.append("Asked with two samples left, which can't be done today")
		gs.free()
		return "\n".join(problems), [VENTS])


func test_a_friend_s_samples_move_the_ask_on() -> String:
	return _on_day(func() -> String:
		var gs: GameStateScript = _farm()
		var both: Array[String] = [HOST, FRIEND]
		gs.update_quests(both)
		var samples: Array = _samples()
		_take(gs, samples[0], FRIEND)
		_take(gs, samples[1], HOST)
		_take(gs, samples[2], FRIEND)
		gs.update_quests(both, false)
		var out: String = "" if _done(gs, VENTS) and _done(gs, VENTS, FRIEND) else "Three samples between two players did not do both asks: %s" % [gs.player_quest_state]
		gs.free()
		return out, [VENTS])


# --- What a cool pass is ---------------------------------------------------------

func test_what_counts_as_a_cool_pass() -> String:
	return _on_day(func() -> String:
		var problems: PackedStringArray = []
		for depth: int in ZoneHazards.VENT_DEPTHS:
			var vent: Dictionary = _vent(depth)
			var in_it: Vector2i = vent["cell"]
			var sides: Array[Vector2i] = _sides(depth, vent)
			if sides.is_empty():
				problems.append("Depth %d: no floor on both sides of the vent" % depth)
				continue
			var a: Vector2i = sides[0]
			var b: Vector2i = sides[1]
			# name, cycle minute, heat trip already, cells, passes wanted
			var cases: Array = [
				["through and back", 45, false, [a, in_it, in_it, b, in_it, a], 2],
				["hot", 5, false, [a, in_it, b], 0],
				["back out the way it came", 45, false, [a, in_it, a, in_it, a], 0],
				["after a blast this trip", 45, true, [a, in_it, b], 0],
				["round it", 45, false, [a, b], 0],
				["first seen in the vent", 45, false, [in_it, b], 0],
				["moved into the vent from afar", 45, false, [ZoneDepth.START_CELL, in_it, b], 0],
				["moved out of the vent to afar", 45, false, [a, in_it, ZoneDepth.START_CELL], 0],
			]
			for one: Array in cases:
				var gs: GameStateScript = _farm()
				_put(gs, depth)
				gs.zone_heat_trip = one[2]
				GameClock.elapsed_days = _clock_at(vent, one[1])
				_drive(gs, depth, one[3])
				if _passes(gs) != one[4]:
					problems.append("Depth %d, %s: %d passes, not %d" % [depth, one[0], _passes(gs), one[4]])
				gs.free()
		return "\n".join(problems))


func test_a_vent_that_heats_a_new_driver_or_a_new_floor_in_the_middle_is_no_pass() -> String:
	return _on_day(func() -> String:
		var problems: PackedStringArray = []
		var vent: Dictionary = _vent()
		var in_it: Vector2i = vent["cell"]
		var sides: Array[Vector2i] = _sides(1, vent)
		var gs: GameStateScript = _farm()
		_put(gs, 1)
		GameClock.elapsed_days = _clock_at(vent, 99)
		_drive(gs, 1, [sides[0], in_it])
		GameClock.elapsed_days += 5.0 / 1440.0  # hot now
		_drive(gs, 1, [in_it, sides[1]])
		if _passes(gs) != 0:
			problems.append("It heated on the way and still counted")
		GameClock.elapsed_days = _clock_at(vent, 45)
		_drive(gs, 1, [sides[0], in_it])
		_drive(gs, 1, [sides[1]], FRIEND)
		if _passes(gs) != 0 or _passes(gs, FRIEND) != 0:
			problems.append("Half a pass each counted for somebody")
		_drive(gs, 1, [sides[0], in_it])
		gs.rover_depth = 0  # up to the hub and down again
		gs.watch_vents(gs.TUNNEL_ROVER, _place(1, sides[1]), HOST)
		gs.rover_depth = 1
		_drive(gs, 1, [sides[1]])
		if _passes(gs) != 0:
			problems.append("A trip through the hub counted")
		_drive(gs, 1, [sides[0], in_it])
		gs.zone_heat_trip = true  # the blast's command lands between two positions
		_drive(gs, 1, [sides[1]])
		if _passes(gs) != 0:
			problems.append("A blast on the way out still counted")
		gs.zone_heat_trip = false
		# The farm's own rover on the farm has the same coordinates and no vents.
		for cell: Vector2i in [sides[0], in_it, sides[1]]:
			gs.watch_vents(gs.ROVER, _place(1, cell), HOST)
		if _passes(gs) != 0:
			problems.append("The rover on the farm passed a vent")
		gs.free()
		return "\n".join(problems))


func test_waiting_through_the_hot_half_in_a_vent_is_no_pass() -> String:
	return _on_day(func() -> String:
		var problems: PackedStringArray = []
		var vent: Dictionary = _vent()
		var in_it: Vector2i = vent["cell"]
		var sides: Array[Vector2i] = _sides(1, vent)
		var gs: GameStateScript = _farm()
		_put(gs, 1)
		GameClock.elapsed_days = _clock_at(vent, 95)  # cool, 5 minutes to go
		_drive(gs, 1, [sides[0], in_it])
		var told: int = gs.phone_log.size()
		GameClock.elapsed_days += 50.0 / 1440.0  # the same rover, no word since: cool again, hot between
		_drive(gs, 1, [in_it, sides[1]])
		if _passes(gs) != 0:
			problems.append("Parking through the hot half still counted")
		if gs.phone_log.size() != told + 1:
			problems.append("The spoiled pass said nothing")
		# The control: the same wait kept cool, a word a minute later, counts.
		GameClock.elapsed_days = _clock_at(vent, 45)
		_drive(gs, 1, [sides[0], in_it])
		GameClock.elapsed_days += 10.0 / 1440.0
		_drive(gs, 1, [sides[1]])
		if _passes(gs) != 1:
			problems.append("A cool wait no longer counts: %d" % _passes(gs))
		gs.free()
		return "\n".join(problems))


func test_the_day_changing_in_the_middle_of_a_pass_is_no_pass() -> String:
	return _on_day(func() -> String:
		var problems: PackedStringArray = []
		var vent: Dictionary = _vent()
		var in_it: Vector2i = vent["cell"]
		var sides: Array[Vector2i] = _sides(1, vent)
		var gs: GameStateScript = _farm()
		_put(gs, 1)
		GameClock.elapsed_days = _clock_at(vent, 45)
		_drive(gs, 1, [sides[0], in_it])
		GameClock.elapsed_days = float(DAY * 1440 + 30) / 1440.0  # past midnight into the next day
		_drive(gs, 1, [sides[1]])
		if _passes(gs) != 0:
			problems.append("A pass begun on one day counted on the next")
		gs.free()
		return "\n".join(problems))


# --- Cool Hand -------------------------------------------------------------------

func test_cool_hand_from_offer_to_payout_and_paid_once() -> String:
	return _on_day(func() -> String:
		var gs: GameStateScript = _farm(false)
		var commands: Node = CommandsScript.new()
		commands.state = gs
		var problems: PackedStringArray = []
		var vent: Dictionary = _vent()
		var sides: Array[Vector2i] = _sides(1, vent)
		var there: Array = [sides[0], vent["cell"], sides[1]]
		var back: Array = [vent["cell"], sides[0]]
		_put(gs, 1)
		GameClock.elapsed_days = _clock_at(vent, 45)
		gs.update_quests()
		if not _entry(gs, COOL_HAND).is_empty():
			problems.append("Offered before Beacon Run was done")
		_drive(gs, 1, there)  # before the offer: not one of the two
		_finish_beacons(gs)
		gs.update_quests()
		if _entry(gs, COOL_HAND).is_empty():
			problems.append("Not offered after Beacon Run")
		var xp: int = gs.skill_xp("field_ops", HOST)
		# The host's own rover, by the call its controller makes every tick.
		for cell: Vector2i in back:
			commands.rover_at(gs.TUNNEL_ROVER, _place(1, cell), 2.0)
		if _done(gs, COOL_HAND) or _passes(gs) != 2:
			problems.append("After one pass since the offer: done %s, %d passes" % [_done(gs, COOL_HAND), _passes(gs)])
		for cell: Vector2i in there:
			commands.rover_at(gs.TUNNEL_ROVER, _place(1, cell), 2.0)
		if not _done(gs, COOL_HAND):
			problems.append("Two passes did not finish it: %s" % [_entry(gs, COOL_HAND)])
		if gs.skill_xp("field_ops", HOST) != xp + 100:
			problems.append("It paid %d Field Ops XP" % (gs.skill_xp("field_ops", HOST) - xp))
		_drive(gs, 1, back + there.slice(1) + back)
		gs.update_quests()
		if gs.skill_xp("field_ops", HOST) != xp + 100:
			problems.append("It paid again")
		commands.free()
		gs.free()
		return "\n".join(problems), ["beacon_run", COOL_HAND])


# --- Old saves -------------------------------------------------------------------

## A save from before these quests: the farm knows every other quest, has done Beacon Run and
## taken a find today. It gets Cool Hand as it opens, the ask the next morning, once each.
func test_an_old_save_is_offered_both_and_paid_once() -> String:
	return _on_day(func() -> String:
		var problems: PackedStringArray = []
		var old: GameStateScript = _farm()
		old.finds_taken = { ZONE: { "day": DAY, "ids": ["d1_f0"] } }
		var data: Dictionary = old.farm_to_dict()
		old.free()
		var known: Array[String] = QuestEngine.all_ids()
		known.erase(COOL_HAND)
		known.erase(VENTS)
		data["quests_known"] = known
		var gs: GameStateScript = GameStateScript.new()
		gs.build_registry()
		var why: String = gs.farm_from_dict(data)
		gs.local_player_id = HOST
		if why != "":
			gs.free()
			return "The old save was refused: %s" % why
		gs.update_quests_on_load()
		if _entry(gs, COOL_HAND).is_empty() or _done(gs, COOL_HAND):
			problems.append("Cool Hand on opening: %s" % [_entry(gs, COOL_HAND)])
		if not _entry(gs, VENTS).is_empty():
			problems.append("A new ask came in the middle of the day")
		var vent: Dictionary = _vent()
		var sides: Array[Vector2i] = _sides(1, vent)
		_put(gs, 1)
		GameClock.elapsed_days = _clock_at(vent, 45)
		_drive(gs, 1, [sides[0], vent["cell"], sides[1], vent["cell"], sides[0]])
		if not _done(gs, COOL_HAND):
			problems.append("It can't be finished on an old save")
		if _take(gs, _samples()[0]) != "":
			problems.append("An old save gives no vent sample")
		# Saved and opened again: still done, still paid once, the sample still taken.
		var xp: int = gs.skill_xp("field_ops", HOST)
		var again: GameStateScript = GameStateScript.new()
		again.build_registry()
		why = again.farm_from_dict(gs.farm_to_dict())
		again.local_player_id = HOST
		again.update_quests_on_load()
		again.update_quests()
		if why != "" or not _done(again, COOL_HAND) or again.skill_xp("field_ops", HOST) != xp or _passes(again) != 2:
			problems.append("After a reload: '%s', done %s, XP %d of %d" % [why, _done(again, COOL_HAND), again.skill_xp("field_ops", HOST), xp])
		if _take(again, _samples()[0]) == "":
			problems.append("A reload gave the sample back")
		again.free()
		gs.free()
		return "\n".join(problems))


# --- A guest ---------------------------------------------------------------------

func test_a_guest_drives_cool_hand_and_takes_the_samples() -> String:
	return _on_day(func() -> String:
		var host: Node = _host()
		var gs: GameStateScript = host.commands.state
		_set_up(gs)
		var rovers: Node = RoversScript.new()
		rovers.start(host, gs)
		var guest: Node = _guest(host)
		var gid: String = ""
		for who: Variant in host.players:
			if str(who) != HOST:
				gid = str(who)
		var both: Array[String] = [HOST, gid]
		var problems: Array[String] = []
		gs.player_places[HOST] = [ZonePresence.FARM, 0]
		gs.update_quests(both)
		if _entry(gs, COOL_HAND, gid).is_empty() or _entry(gs, VENTS, gid).is_empty():
			problems.append("The guest was not given both: %s" % [gs.player_quest_state.get(gid)])
		# Its poses, as the host takes them: the host's own copy decides what is a pass.
		var vent: Dictionary = _vent()
		var sides: Array[Vector2i] = _sides(1, vent)
		_put(gs, 1, gid)
		gs.rover_lent = true
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, _place(1, sides[0]))
		GameClock.elapsed_days = _clock_at(vent, 45)
		var xp: int = gs.skill_xp("field_ops", gid)
		var now: int = Time.get_ticks_msec()
		for cell: Vector2i in [sides[0], vent["cell"], sides[1], vent["cell"], sides[0]]:
			var at: Vector3 = _place(1, cell)
			now += 1000
			rovers._on_driven(gid, gs.TUNNEL_ROVER, [at.x, at.y, at.z, 0.0, 2.0, true, gs.rover_epoch], now)
		gs.update_quests(both, false)  # this test's session is not the one players_present() reads
		if not _done(gs, COOL_HAND, gid) or gs.skill_xp("field_ops", gid) != xp + 100:
			problems.append("The guest's two passes: %d, done %s, %d XP" % [_passes(gs, gid), _done(gs, COOL_HAND, gid), gs.skill_xp("field_ops", gid) - xp])
		if _passes(gs) != 0 or _done(gs, COOL_HAND):
			problems.append("The host was given the guest's passes")
		# The samples, asked for over the connection.
		for sample: Array in _samples().slice(0, 3):
			_put(gs, sample[0], gid)
			gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, _place(sample[0], sample[2]))
			rovers._poses.erase(gs.TUNNEL_ROVER)
			var answer: Array = _request(guest, &"take_find", [sample[1], DAY])
			_until(func() -> bool: return not answer.is_empty())
			if answer != [""]:
				problems.append("The guest's sample %s: %s" % [sample[1], answer])
		gs.update_quests(both, false)
		if not _done(gs, VENTS, gid) or gs.held_xp_certificates(gid).size() != 1:
			problems.append("The guest's ask: %s" % [_entry(gs, VENTS, gid)])
		rovers.free()
		return _finish("\n".join(problems)), [COOL_HAND, VENTS])


func test_a_guest_s_own_copy_counts_nothing() -> String:
	return _on_day(func() -> String:
		var gs: GameStateScript = _farm()
		var vent: Dictionary = _vent()
		var sides: Array[Vector2i] = _sides(1, vent)
		_put(gs, 1)
		GameClock.elapsed_days = _clock_at(vent, 45)
		FarmCommands.guest = true
		_drive(gs, 1, [sides[0], vent["cell"], sides[1]])
		FarmCommands.guest = false
		var passes: int = _passes(gs)
		gs.free()
		return "" if passes == 0 else "A guest's PC counted a pass itself.")


# --- The scene -------------------------------------------------------------------

func test_the_tunnels_offer_the_sample_and_take_it_with_the_interact_key() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved: Dictionary = SaveGame.snapshot()
	var local: Array = [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	var arriving: bool = ZoneDepth.arrive_pending
	var outside: String = SceneSwitcher.outside
	var paused: bool = GameClock.paused
	GameClock.paused = true
	GameClock.elapsed_days = float(DAY - 1)
	GameState.new_farm()
	GameState.set_world_seed(SEED)
	_put(GameState, 1, GameState.local_player_id)
	var vent: Dictionary = _vent()
	GameClock.elapsed_days = _clock_at(vent, 45)
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, _place(1, ZoneDepth.START_CELL))
	ZoneDepth.arrive_pending = false
	ZoneDepth.follow(1, SEED, DAY, ZONE, GameState.basalt_cleared)
	var scene: Node = TunnelsScene.instantiate()
	tree.root.add_child(scene)
	await tree.physics_frame
	var problems: PackedStringArray = []
	var rover: RoverController = scene.get("_rover") as RoverController
	var at: Vector3 = TunnelRock.at(vent["cell"])
	rover.global_position = at
	GameState.park_rover(GameState.TUNNEL_ROVER, rover.global_transform)
	scene.call("_process", 0.0)
	var id: String = "d1_%s" % vent["id"]
	var near: Dictionary = scene.get("_hub_near")
	if near.get("kind", "") == "vent_sample":
		if near["id"] != id or scene.call("verb_target").get("verb", "") != "Take a vent sample":
			problems.append("The prompt was %s, %s" % [near, scene.call("verb_target")])
		scene.call("_use_hub", near)
		scene.call("_process", 0.0)
		if not id in ZoneDepth.taken_today(GameState.finds_taken, ZONE, DAY):
			problems.append("The key did not take the sample")
		if (scene.get("_hub_near") as Dictionary).get("kind", "") == "vent_sample":
			problems.append("The prompt stayed after the sample was taken")
	else:
		problems.append("At the vent the key would use %s" % near)
	scene.free()
	SaveGame.restore(saved)
	ZoneDepth.set_local(local[0], local[1], local[2])
	ZoneDepth.arrive_pending = arriving
	SceneSwitcher.outside = outside
	GameClock.paused = paused
	return "\n".join(problems)
