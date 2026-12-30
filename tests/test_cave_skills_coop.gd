extends "res://tests/coop_net.gd"
## A friend earns the skill XP for what they solve in a cave, as the host does: the host pays
## whoever sent the command (WalkAreaXp), once, and counts a guest's levels and cells from the
## poses it accepts. The host's own run pays what it always did.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const PeerSession = preload("res://tests/test_coop_any_peer.gd").FakeSession
const HOST_ID: String = "player_1"
const GUEST_ID: String = "player_2"
## Longer than any gap WalkAreaXp holds a visit open for, ms.
const LATER_MS: int = 600000
const DRILL_HUT_OPEN: Dictionary = { "solved": ["d_frost"], "breakers": ["generator"], "keypads": ["kp_locker"] }

var _made: Array[Node] = []


func _new_session() -> Node:
	return PeerSession.new()


func _guest(host: Node) -> Node:
	var session := _session()
	session.to = host
	session.id = 100 + _sessions.size()
	session.join("cave skills")
	_until(func() -> bool: return _got(session, "joined"))
	return session


func _walkers(session: Node) -> Node:
	var state: Node = session.commands.state
	var rovers: Node = RoversScript.new()
	rovers.start(session, state)
	var walkers: Node = WalkersScript.new()
	walkers.start(session, state, rovers)
	session.commands.walkers = walkers
	_made.append_array([walkers, rovers])
	return walkers


func _end_with(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	CoopWalkers.forget()
	WalkPuzzles.forget()
	WalkAreaXp.forget()
	return _finish(problem)


func _xp(farm: Node, player_id: String) -> Dictionary:
	return (farm.player_skill_xp.get(player_id, {}) as Dictionary).duplicate()


## What `player_id` gained since `was`: skill -> XP, only the skills that moved.
func _gain(farm: Node, player_id: String, was: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var now: Dictionary = _xp(farm, player_id)
	for skill: String in now:
		if int(now[skill]) != int(was.get(skill, 0)):
			out[skill] = int(now[skill]) - int(was.get(skill, 0))
	return out


## The cell a walker can stand in now, nearest to `target`.
func _beside(state: WalkAreaState, target: Vector2i) -> Vector2i:
	var best: Vector2i = state.area.spawn_cell
	for cell: Vector2i in state.reachable(state.area.spawn_cell):
		if (cell - target).length_squared() < (best - target).length_squared():
			best = cell
	return best


## Where the thing a command works on is.
func _cell_of(area: WalkArea, action: StringName, object_id: String) -> Vector2i:
	return WalkPuzzles.target(area, action, object_id)["cell"]


func _stand(walkers: Node, player_id: String, area: WalkArea, cell: Vector2i) -> void:
	var at: Vector3 = area.cell_to_world(cell)
	walkers.enter_area(player_id, area.id, [at.x, at.y, at.z, 0.0, 0.0])


## Every solve the host pays for: [what, area id, the saved state it starts from, the commands in
## order, all the XP they give]. The XP includes what GameState gave already (a lever's own).
func _rows() -> Array[Array]:
	var olympus: Array = ["d_steam", "d_plate", "d_pair"]
	var maze: WalkArea = WalkArea.get_area(VentMaze.ID)
	var fresh := WalkAreaState.new(maze)
	var fan: String = ""
	var all_fans: Array[String] = []
	for lever: Dictionary in maze.levers:
		all_fans.append(str(lever["id"]))
		if fan == "" and fresh.reachable(maze.spawn_cell).has(lever["cell"]):
			fan = str(lever["id"])
	var but := func(door_id: String) -> Array: return olympus.filter(func(id: String) -> bool: return id != door_id)
	return [
		["valve door", OlympusCrawl.ID, { "levers": ["l0"], "solved": but.call("d_steam"), "valves": { "v1": 2, "v2": 1, "v3": 2 } },
			[[&"turn_walk_valve", "v3"]], { "electrics": 1 }],
		["plate door", OlympusCrawl.ID, { "levers": ["l0"], "solved": but.call("d_plate") },
			[[&"step_walk_plate", "pc"], [&"step_walk_plate", "pa"], [&"step_walk_plate", "pd"], [&"step_walk_plate", "pb"]], { "bypass": 1 }],
		["switch door", OlympusCrawl.ID, { "levers": ["l0"], "solved": but.call("d_pair") },
			[[&"pull_walk_switch", "s1"], [&"pull_walk_switch", "s2"]], { "bypass": 1 }],
		["fan", VentMaze.ID, {}, [[&"pull_walk_lever", fan]], { "spelunking": 1, "bypass": 1, "suit_ops": 2 }],
		["far cache", VentMaze.ID, { "levers": all_fans }, [[&"loot_walk_cache", "c4"]], { "scavenging": 6 }],
		["rare find", PolarCrawl.ID, DRILL_HUT_OPEN, [[&"loot_walk_cache", "c2"]], { "scavenging": 1, "archaeology": 1 }],
		["heater", IceCrawl.ID, {}, [[&"pull_walk_lever", "heater"]], { "suit_ops": 1 }],
		["frozen door", IceCrawl.ID, {}, [[&"pull_walk_lever", "heater"], [&"pull_walk_lever", "d_frost"]], { "suit_ops": 1, "bypass": 2 }],
		["mirror", IceCrawl.ID, { "solved": ["d_frost"], "counters": { "m1": 2, "m2": 0 } }, [[&"pull_walk_lever", "m2"]], { "electrics": 1, "navigation": 2 }],
		["winch", VallesCrawl.ID, { "counters": { "winch": 3 } }, [[&"pull_walk_lever", "winch"], [&"pull_walk_lever", "winch"]], { "spelunking": 2 }],
		["ladder", VallesCrawl.ID, { "solved": ["winch"] }, [[&"pull_walk_lever", "ladder"]], { "climbing": 2 }],
	]


## Puts the area at the row's start with `player_id` in it, and no XP moved yet.
func _set_row(walkers: Node, row: Array, player_id: String) -> void:
	var farm: Node = walkers.farm
	farm.walk_areas[row[1]] = (row[2] as Dictionary).duplicate(true)
	farm.walk_heaters.clear()
	WalkPuzzles.forget()
	WalkAreaXp.forget()
	for other: String in [HOST_ID, GUEST_ID]:
		walkers.leave_area(other)
	_stand(walkers, player_id, WalkArea.get_area(row[1]), WalkArea.get_area(row[1]).spawn_cell)


## Sends one command as `player_id`, standing beside what it works on.
func _do(host: Node, walkers: Node, player_id: String, area: WalkArea, step: Array) -> String:
	_stand(walkers, player_id, area, _beside(walkers.farm.walk_area_state(area.id), _cell_of(area, step[0], step[1])))
	return str(host.commands.execute(player_id, step[0], [area.id, step[1]]))


func test_a_friend_and_the_host_earn_the_same_for_every_solve_once() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_walkers(_guest(host))
	var farm: Node = mine.farm
	var problems: Array[String] = []
	for row: Array in _rows():
		var area: WalkArea = WalkArea.get_area(row[1])
		for player_id: String in [HOST_ID, GUEST_ID]:
			var other: String = GUEST_ID if player_id == HOST_ID else HOST_ID
			_set_row(mine, row, player_id)
			var was: Dictionary = _xp(farm, player_id)
			var others: Dictionary = _xp(farm, other)
			for step: Array in row[3]:
				var answer: String = _do(host, mine, player_id, area, step)
				if answer != "":
					problems.append("%s: %s could not do %s: %s" % [row[0], player_id, step, answer])
			var got: Dictionary = _gain(farm, player_id, was)
			if got != row[4]:
				problems.append("%s: %s earned %s, not %s." % [row[0], player_id, got, row[4]])
			# The same command once more: whatever it answers, it pays nothing.
			_do(host, mine, player_id, area, (row[3] as Array).back())
			if _gain(farm, player_id, was) != got:
				problems.append("%s: %s was paid again for it: %s" % [row[0], player_id, _gain(farm, player_id, was)])
			if not _gain(farm, other, others).is_empty():
				problems.append("%s: %s was paid for a friend's solve." % [row[0], other])
	return _end_with("\n".join(problems))


func test_a_heater_is_paid_once_each_however_often_it_is_picked_up() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_walkers(_guest(host))
	var farm: Node = mine.farm
	var area: WalkArea = WalkArea.get_area(IceCrawl.ID)
	var problems: Array[String] = []
	for player_id: String in [HOST_ID, GUEST_ID]:
		_set_row(mine, ["", area.id, {}], player_id)
		var was: Dictionary = _xp(farm, player_id)
		for step: Array in [[&"pull_walk_lever", "heater"], [&"pull_walk_lever", "d_frost"], [&"pull_walk_lever", "heater"],
				[&"pull_walk_lever", "heater"]]:
			var answer: String = _do(host, mine, player_id, area, step)
			if answer != "":
				problems.append("%s could not do %s: %s" % [player_id, step, answer])
		var got: Dictionary = _gain(farm, player_id, was)
		if got != { "suit_ops": 1, "bypass": 2 }:
			problems.append("%s earned %s for one heater picked up three times." % [player_id, got])
	return _end_with("\n".join(problems))


func test_a_load_forgets_the_visits_of_the_farm_before() -> String:
	var kept: Dictionary = SaveGame.snapshot()
	WalkAreaXp._visits["player_2"] = { IceCrawl.ID: { "began": 0, "levels": [], "cells": {} } }
	var back: String = SaveGame.restore(kept)
	var left: bool = WalkAreaXp._visits.is_empty()
	WalkAreaXp.forget()
	if back != "":
		return "The farm did not come back: " + back
	return "" if left else "A loaded farm kept the last one's guest visits."


## A heater is paid once for good: the record is saved with the area, so a reload (or a restore)
## does not pay it again, and a save from before the record loads.
func test_a_paid_heater_stays_paid_through_a_save_and_a_load() -> String:
	var held: Dictionary = { "walk_areas": GameState.walk_areas.duplicate(true), "player_skill_xp": GameState.player_skill_xp.duplicate(true) }
	GameState.walk_areas = {}
	GameState.player_skill_xp = {}
	var problems: Array[String] = []
	var was: Dictionary = { "solved": [], "carrying": false }
	var args: Array = [IceCrawl.ID, "heater"]
	WalkAreaXp.pay(GameState, GUEST_ID, &"pull_walk_lever", args, was, "")
	WalkAreaXp.pay(GameState, GUEST_ID, &"pull_walk_lever", args, was, "")
	var first: int = int(GameState.skill_xp("suit_ops", GUEST_ID))
	if first != int(WalkAreaXp.PAYS["heater"]["suit_ops"]):
		problems.append("Paid %d for the heater picked up twice." % first)
	var saved: Dictionary = GameState.walk_areas.duplicate(true)
	if WalkAreaState.saved_problem(saved) != "":
		problems.append("The record does not pass its own check: " + WalkAreaState.saved_problem(saved))
	GameState.walk_areas = saved  # as after a load
	WalkAreaXp.forget()  # nothing is kept in memory
	WalkAreaXp.pay(GameState, GUEST_ID, &"pull_walk_lever", args, was, "")
	if int(GameState.skill_xp("suit_ops", GUEST_ID)) != first:
		problems.append("A reload paid the heater again.")
	WalkAreaXp.pay(GameState, HOST_ID, &"pull_walk_lever", args, was, "")
	if int(GameState.skill_xp("suit_ops", HOST_ID)) != first:
		problems.append("Another player is paid for their own heater.")
	var bad: Dictionary = saved.duplicate(true)
	bad[IceCrawl.ID]["heaters_paid"] = { GUEST_ID: "heater" }
	if WalkAreaState.saved_problem(bad) == "":
		problems.append("A bad record must be refused.")
	var old: Dictionary = saved.duplicate(true)
	(old[IceCrawl.ID] as Dictionary).erase("heaters_paid")
	if WalkAreaState.saved_problem(old) != "":
		problems.append("A save from before the record must load.")
	for field: String in held:
		GameState.set(field, held[field])
	return "\n".join(problems)


## The area's saved state with every door open, so every cache can be walked to.
func _all_open(area: WalkArea) -> Dictionary:
	var pry: Dictionary = {}
	for bulkhead: Dictionary in area.bulkheads:
		pry[str(bulkhead["id"])] = int(bulkhead["presses"])
	var ids := func(entries: Array) -> Array: return entries.map(func(entry: Dictionary) -> String: return str(entry["id"]))
	return { "levers": ids.call(area.levers), "solved": ids.call(area.doors) + ids.call(area.pieces),
		"breakers": ids.call(area.breakers), "keypads": ids.call(area.keypads), "pry": pry }


## The Scavenging and Archaeology in a gain (walking in for the first time pays other skills).
func _finds(gain: Dictionary) -> Vector2i:
	return Vector2i(gain.get("scavenging", 0), gain.get("archaeology", 0))


## Every cache there is: 1 Scavenging, 1 Archaeology on top for a standard or decor in it whatever
## else it holds, and the vent maze's far cache as before. Once, to the one who opened it.
func test_every_cache_pays_for_its_rare_find_once() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_walkers(_guest(host))
	var farm: Node = mine.farm
	var problems: Array[String] = []
	var mixed: int = 0  # caches with a rare find and items: the ones that paid nothing
	for area_id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(area_id)
		for cache: Dictionary in area.caches:
			var id: String = str(cache["id"])
			var reward: Dictionary = cache["reward"]
			var rare: bool = not reward.get("standards", []).is_empty() or not reward.get("decor", []).is_empty()
			mixed += int(rare and reward.has("items"))
			var expected := Vector2i(6 if area_id == VentMaze.ID and id == "c4" else 1, int(rare))
			for player_id: String in [HOST_ID, GUEST_ID]:
				var other: String = GUEST_ID if player_id == HOST_ID else HOST_ID
				_set_row(mine, ["", area_id, _all_open(area)], player_id)
				var was: Dictionary = _xp(farm, player_id)
				var others: Dictionary = _xp(farm, other)
				var answer: String = _do(host, mine, player_id, area, [&"loot_walk_cache", id])
				if answer != "":
					problems.append("%s %s: %s could not open it: %s" % [area_id, id, player_id, answer])
				var got: Vector2i = _finds(_gain(farm, player_id, was))
				if got != expected:
					problems.append("%s %s: %s got %s Scavenging and Archaeology, not %s." % [area_id, id, player_id, got, expected])
				for again: String in [player_id, other]:
					if _do(host, mine, again, area, [&"loot_walk_cache", id]) == "":
						problems.append("%s %s: opened twice." % [area_id, id])
				if _finds(_gain(farm, player_id, was)) != got or _finds(_gain(farm, other, others)) != Vector2i.ZERO:
					problems.append("%s %s: paid again, or to a friend." % [area_id, id])
	if mixed != 14:
		problems.append("%d caches hold a rare find and items, not 14." % mixed)
	return _end_with("\n".join(problems))


func test_a_guest_far_off_or_outside_earns_nothing() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_walkers(_guest(host))
	var farm: Node = mine.farm
	var problems: Array[String] = []
	for row: Array in _rows():
		var area: WalkArea = WalkArea.get_area(row[1])
		_set_row(mine, row, GUEST_ID)
		var was: Dictionary = _xp(farm, GUEST_ID)
		var step: Array = (row[3] as Array).back()
		# In the area and on its floor, but as far from the thing as the way goes now.
		var target: Vector2i = _cell_of(area, step[0], step[1])
		var far: Vector2i = target
		for cell: Vector2i in farm.walk_area_state(area.id).reachable(area.spawn_cell):
			if (cell - target).length_squared() > (far - target).length_squared():
				far = cell
		_stand(mine, GUEST_ID, area, far)
		was = _xp(farm, GUEST_ID)
		var answer: String = str(host.commands.execute(GUEST_ID, step[0], [area.id, step[1]]))
		if answer != "Too far.":
			problems.append("%s: from %s, not \"Too far.\" but \"%s\"." % [row[0], far, answer])
		mine.leave_area(GUEST_ID)
		if str(host.commands.execute(GUEST_ID, step[0], [area.id, step[1]])) == "":
			problems.append("%s: done from outside." % row[0])
		if not _gain(farm, GUEST_ID, was).is_empty():
			problems.append("%s: paid from afar: %s" % [row[0], _gain(farm, GUEST_ID, was)])
	return _end_with("\n".join(problems))


func test_the_one_whose_pull_opens_a_two_switch_door_is_paid() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_walkers(_guest(host))
	var farm: Node = mine.farm
	var area: WalkArea = WalkArea.get_area(OlympusCrawl.ID)
	for order: Array in [[HOST_ID, GUEST_ID], [GUEST_ID, HOST_ID]]:
		_set_row(mine, ["", area.id, { "levers": ["l0"], "solved": ["d_steam", "d_plate"] }], GUEST_ID)
		var first: Dictionary = _xp(farm, order[0])
		var second: Dictionary = _xp(farm, order[1])
		if _do(host, mine, order[0], area, [&"pull_walk_switch", "s1"]) != "" or _do(host, mine, order[1], area, [&"pull_walk_switch", "s2"]) != "":
			return _end_with("Both switches must be pulled.")
		if not farm.walk_area_state(area.id).door_open("d_pair"):
			return _end_with("The pair must open the door.")
		if not _gain(farm, order[0], first).is_empty() or _gain(farm, order[1], second) != { "bypass": 1 }:
			return _end_with("%s opened it: got %s and %s." % [order[1], _gain(farm, order[0], first), _gain(farm, order[1], second)])
	return _end_with("")


## The whole way: the guest asks over the link, and sees the gain on their own copy of the farm.
func test_a_guest_sees_the_gain_on_their_own_screen() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	var guest: Node = _guest(host)
	_walkers(guest)
	var area: WalkArea = WalkArea.get_area(VallesCrawl.ID)
	_set_row(mine, ["", area.id, { "solved": ["winch"] }], GUEST_ID)
	_stand(mine, GUEST_ID, area, _beside(mine.farm.walk_area_state(area.id), _cell_of(area, &"pull_walk_lever", "ladder")))
	var theirs: Node = guest.commands.state
	if _take_farm(theirs, mine.farm) != "":
		return _end_with("The guest must have the farm.")
	var was: int = theirs.skill_xp("climbing", GUEST_ID)
	var heard: Array[String] = []
	theirs.skill_xp_changed.connect(func(who: String, skill: String) -> void: heard.append(who + " " + skill))
	var answer: Array = _request(guest, &"pull_walk_lever", [area.id, "ladder"])
	if not _until(func() -> bool: return not answer.is_empty()) or str(answer[0]) != "":
		return _end_with("The guest's pull must be answered: %s" % [answer])
	# CoopSync sends the farm after each command a guest asks for.
	if _take_farm(theirs, mine.farm) != "":
		return _end_with("The guest must take the farm's news.")
	var got: int = theirs.skill_xp("climbing", GUEST_ID) - was
	return _end_with("" if got == 2 and heard == ["player_2 climbing"] else "The guest's own screen must show 2 Climbing XP and say so, not %d: %s" % [got, heard])


## The guest's copy takes the host's farm, as CoopSync has it do.
func _take_farm(theirs: Node, hosts: Node) -> String:
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var bytes: PackedByteArray = FarmSync.capture(hosts)
	FarmCommands.guest = true
	theirs.local_player_id = GUEST_ID
	var problem: String = FarmSync.update(bytes, theirs)
	FarmCommands.guest = held_guest
	return problem


# --- Levels and cells, from the poses the host accepts. ---------------------------

## The guest at the Olympus or vent hatch, ready to go in.
func _at_hatch(mine: Node, area_id: String, now: int) -> void:
	var hatch: Vector3 = OlympusCrawl.hub_position() if area_id == OlympusCrawl.ID else VentMaze.hub_position()
	mine.farm.player_places[GUEST_ID] = [OlympusDepth.ZONE if area_id == OlympusCrawl.ID else MineDepth.ZONE, 0]
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x, hatch.y, hatch.z, 0.0, 0.0, true], now]


func _walk(mine: Node, area: WalkArea, cell: Vector2i, now: int) -> bool:
	var at: Vector3 = area.cell_to_world(cell)
	mine.area_walked(GUEST_ID, [at.x, at.y, at.z, 0.0, 0.0, area.id], now)
	return mine.is_in_area(GUEST_ID, area.id) and mine.spot(mine.in_area[GUEST_ID].pose) == at


## A walkable cell on level `level` of the area as it is now, or (-1, -1).
func _on_level(state: WalkAreaState, level: int) -> Vector2i:
	for cell: Vector2i in state.reachable(state.area.spawn_cell):
		if state.area.level_of(cell) == level:
			return cell
	return Vector2i(-1, -1)


func test_a_guest_s_new_level_counts_once_a_day() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_walkers(_guest(host))
	var farm: Node = mine.farm
	var area: WalkArea = WalkArea.get_area(OlympusCrawl.ID)
	farm.walk_areas[area.id] = { "levers": ["l0"], "solved": ["d_steam", "d_plate", "d_pair"] }
	var state: WalkAreaState = farm.walk_area_state(area.id)
	var now: int = 1000000
	_at_hatch(mine, area.id, now)
	var was: Dictionary = _xp(farm, GUEST_ID)
	if not _walk(mine, area, area.spawn_cell, now):
		return _end_with("The guest must get in.")
	if _gain(farm, GUEST_ID, was) != { "spelunking": 1 }:
		return _end_with("The first level gives the host 1 Spelunking, so the guest too: %s" % [_gain(farm, GUEST_ID, was)])
	for level: int in [1, 2, 1, 0, 2]:
		now += 60000
		if not _walk(mine, area, _on_level(state, level), now):
			return _end_with("The walk to level %d must be taken." % level)
	if _gain(farm, GUEST_ID, was) != { "spelunking": 3, "navigation": 2 }:
		return _end_with("Three levels, once each: %s" % [_gain(farm, GUEST_ID, was)])
	# In and out at once is the same visit, however often.
	for turn: int in 20:
		mine.leave_area(GUEST_ID)
		_walk(mine, area, area.spawn_cell, now + turn * 50)
	var quick: Dictionary = _gain(farm, GUEST_ID, was)
	mine.leave_area(GUEST_ID)
	if not _walk(mine, area, area.spawn_cell, now + LATER_MS):
		return _end_with("The guest could not return.")
	if quick != {"spelunking": 3, "navigation": 2} or _gain(farm, GUEST_ID, was) != quick:
		return _end_with("A second visit paid for the same level.")
	var held := GameClock.elapsed_days
	GameClock.elapsed_days += 1.0
	var accepted := _walk(mine, area, area.spawn_cell, now + 2 * LATER_MS)
	GameClock.elapsed_days = held
	if not accepted or _gain(farm, GUEST_ID, was) != {"spelunking": 4, "navigation": 2}:
		return _end_with("The next day's first level should pay only Spelunking.")
	return _end_with("")


func test_a_level_behind_a_closed_door_gives_a_guest_nothing() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_walkers(_guest(host))
	var farm: Node = mine.farm
	var area: WalkArea = WalkArea.get_area(OlympusCrawl.ID)
	farm.walk_areas[area.id] = { "levers": ["l0"], "solved": ["d_steam", "d_plate", "d_pair"] }
	var deep: Vector2i = _on_level(farm.walk_area_state(area.id), 2)
	farm.walk_areas[area.id] = {}
	var now: int = 1000000
	_at_hatch(mine, area.id, now)
	_walk(mine, area, area.spawn_cell, now)
	var was: Dictionary = _xp(farm, GUEST_ID)
	_walk(mine, area, deep, now + 60000)
	return _end_with("" if _gain(farm, GUEST_ID, was).is_empty() else "The way there is shut, so nobody walked it: %s" % [_gain(farm, GUEST_ID, was)])


func test_a_guest_s_explored_cells_pay_as_the_host_s_map_does() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_walkers(_guest(host))
	var farm: Node = mine.farm
	var area: WalkArea = WalkArea.get_area(VentMaze.ID)
	var map := VentMap.new(area)
	var expected: int = 0
	var now: int = 1000000
	_at_hatch(mine, area.id, now)
	_walk(mine, area, area.spawn_cell, now)
	var was: Dictionary = _xp(farm, GUEST_ID)
	var cells: Array = farm.walk_area_state(area.id).reachable(area.spawn_cell).keys()
	for cell: Vector2i in cells + cells: # the second round is old ground
		now += 60000
		if not _walk(mine, area, cell, now):
			map.free()
			return _end_with("A step to %s must be taken." % [cell])
		if map.visit(cell) and map.visited.size() % 20 == 0:
			expected += 1
	map.free()
	if expected < 1:
		return _end_with("The maze must be big enough to test: %d cells." % cells.size())
	var got: Dictionary = _gain(farm, GUEST_ID, was)
	return _end_with("" if got == { "navigation": expected, "spelunking": expected } else "%d cells pay %d each, not %s." % [cells.size(), expected, got])


func _explore(farm: Node, who: String, area: WalkArea, cells: Array, count: int) -> void:
	for i: int in count:
		WalkAreaXp.walked(farm, who, area, area.cell_to_world(cells[i]), i == 0, i * 1000)


func test_maze_xp_survives_rejoining_and_loading_without_blocking_new_steps() -> String:
	var farm: GameStateScript = _session().commands.state
	farm.set_world_seed(424242)
	var key := "returning maze walker"
	var present: Array[String] = [HOST_ID]
	var who := farm.let_in_guest(key, {}, present, ProfileScript.no_record())
	var area := WalkArea.get_area(VentMaze.ID)
	farm.walk_areas[area.id] = _all_open(area)
	var cells := farm.walk_area_state(area.id).reachable(area.spawn_cell).keys()
	cells.erase(area.spawn_cell)
	cells.push_front(area.spawn_cell)
	var step := WalkAreaXp.EXPLORE_CELLS
	if who == "" or cells.size() < 2 * step:
		return _end_with("Need a guest and two reachable maze steps.")
	var day := GameClock.get_day_index()
	var was := _xp(farm, who)
	_explore(farm, who, area, cells, step)
	WalkAreaXp.aid_used(farm, who, area, WalkAreaXp.VENT_MAP, 30000)
	var first := _gain(farm, who, was)
	if first != {"navigation": 4, "spelunking": 1} or not WalkAreaXp.host_explored(area.id, step, day, farm):
		return _end_with("A guest and host should each earn their own first step.")
	var saved := farm.farm_to_dict()
	var problem := farm.farm_from_dict(saved)
	if problem != "" or farm.let_in_guest(key, {}, present, ProfileScript.no_record()) != who:
		return _end_with("The walker could not rejoin the saved farm. " + problem)
	_explore(farm, who, area, cells, step)
	WalkAreaXp.aid_used(farm, who, area, WalkAreaXp.VENT_MAP, 30000)
	if _gain(farm, who, was) != first or WalkAreaXp.host_explored(area.id, step, day, farm):
		return _end_with("A reload paid for the same maze step or map twice.")
	_explore(farm, who, area, cells, 2 * step)
	if _gain(farm, who, was) != {"navigation": 5, "spelunking": 2}:
		return _end_with("A new step should still pay after a reconnect.")
	var held := GameClock.elapsed_days
	GameClock.elapsed_days += 1.0
	_explore(farm, who, area, cells, step)
	GameClock.elapsed_days = held
	if _gain(farm, who, was) != {"navigation": 6, "spelunking": 3}:
		return _end_with("The first maze step should pay again tomorrow.")
	for bad: Variant in [true, -1, 1.5, "today", INF]:
		if WalkAreaState.saved_problem({area.id: {"counters": {"xp:player_2:explored": bad}}}) == "":
			return _end_with("Accepted a bad maze counter.")
	return _end_with("")


# --- Air and the vent map: used on the presser's own screen, so the guest says so and the host checks. ---

## Every air station, air tank and map there is: [area id, object id, cell, the XP it pays].
func _aids() -> Array[Array]:
	var out: Array[Array] = []
	for area_id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(area_id)
		for refill: Dictionary in area.refills:
			out.append([area_id, str(refill["id"]), refill["cell"], { "suit_ops": 1 }])
		for cell: Vector2i in area.air_refills:
			out.append([area_id, WalkAreaXp.tank_id(cell), cell, { "suit_ops": 1 }])
		for piece: Dictionary in area.pieces:
			if piece["kind"] == "map":
				out.append([area_id, str(piece["id"]), piece["cell"], { "navigation": 3 }])
	return out


func _use(host: Node, player_id: String, area_id: String, object_id: String) -> String:
	return str(host.commands.execute(player_id, &"use_walk_aid", [area_id, object_id]))


func test_a_friend_is_paid_for_air_and_the_map_once_a_visit() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_walkers(_guest(host))
	var farm: Node = mine.farm
	var problems: Array[String] = []
	var kinds: Dictionary = {}
	for aid: Array in _aids():
		var area: WalkArea = WalkArea.get_area(aid[0])
		WalkAreaXp.forget()
		_set_row(mine, ["", aid[0], _all_open(area)], GUEST_ID)
		_stand(mine, GUEST_ID, area, _beside(farm.walk_area_state(area.id), aid[2]))
		var was: Dictionary = _xp(farm, GUEST_ID)
		var others: Dictionary = _xp(farm, HOST_ID)
		var answer: String = _use(host, GUEST_ID, aid[0], aid[1])
		if answer != "" or _gain(farm, GUEST_ID, was) != aid[3]:
			problems.append("%s %s: \"%s\", earned %s, not %s." % [aid[0], aid[1], answer, _gain(farm, GUEST_ID, was), aid[3]])
		for turn: int in 5:
			_use(host, GUEST_ID, aid[0], aid[1])
		if _gain(farm, GUEST_ID, was) != aid[3]:
			problems.append("%s %s: paid again in one visit: %s" % [aid[0], aid[1], _gain(farm, GUEST_ID, was)])
		if not _gain(farm, HOST_ID, others).is_empty():
			problems.append("%s %s: the host was paid for it." % [aid[0], aid[1]])
		kinds[aid[0] + str(aid[3])] = true
	if kinds.size() != 3:
		problems.append("Olympus has air, the vent maze air and a map: found %s." % [kinds.keys()])
	return _end_with("\n".join(problems))


func test_air_and_map_from_afar_outside_or_made_up_pay_nothing() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_walkers(_guest(host))
	var farm: Node = mine.farm
	var problems: Array[String] = []
	for aid: Array in _aids():
		var area: WalkArea = WalkArea.get_area(aid[0])
		_set_row(mine, ["", aid[0], _all_open(area)], GUEST_ID)
		var state: WalkAreaState = farm.walk_area_state(area.id)
		var far: Vector2i = aid[2]
		for cell: Vector2i in state.reachable(area.spawn_cell):
			if (cell - aid[2]).length_squared() > (far - aid[2]).length_squared():
				far = cell
		_stand(mine, GUEST_ID, area, far)
		var was: Dictionary = _xp(farm, GUEST_ID)
		if _use(host, GUEST_ID, aid[0], aid[1]) != "Too far.":
			problems.append("%s %s: used from %s." % [aid[0], aid[1], far])
		_stand(mine, GUEST_ID, area, _beside(state, aid[2]))
		for wrong: String in ["", "nothing", "air:(0, 0)", "c0", "l0"]:
			if _use(host, GUEST_ID, aid[0], wrong) == "":
				problems.append("%s: \"%s\" is no air or map." % [aid[0], wrong])
		if _use(host, GUEST_ID, "no_such_area", aid[1]) == "" or _use(host, GUEST_ID, IceCrawl.ID, aid[1]) == "":
			problems.append("%s: used in another area." % aid[1])
		mine.leave_area(GUEST_ID)
		if _use(host, GUEST_ID, aid[0], aid[1]) == "":
			problems.append("%s %s: used from outside." % [aid[0], aid[1]])
		if not _gain(farm, GUEST_ID, was).is_empty():
			problems.append("%s %s: paid %s." % [aid[0], aid[1], _gain(farm, GUEST_ID, was)])
	return _end_with("\n".join(problems))


## Outside the maze, air stations still pay once a visit.
func test_air_pays_again_on_a_new_visit_only() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_walkers(_guest(host))
	var farm: Node = mine.farm
	var area: WalkArea = WalkArea.get_area(OlympusCrawl.ID)
	farm.walk_areas[area.id] = _all_open(area)
	var refill: Dictionary = area.refills[0]
	var beside: Vector2i = _beside(farm.walk_area_state(area.id), refill["cell"])
	var paid: Array[int] = []
	for began: int in [1000000, 1000000 + WalkAreaXp.SAME_VISIT_MS - 1, 1000000 + LATER_MS]:
		mine.leave_area(GUEST_ID)
		_at_hatch(mine, area.id, began)
		_walk(mine, area, area.spawn_cell, began)
		_stand(mine, GUEST_ID, area, beside)
		_use(host, GUEST_ID, area.id, str(refill["id"]))
		paid.append(int(_xp(farm, GUEST_ID).get("suit_ops", 0)))
	return _end_with("" if paid == [1, 1, 2] else "Once a visit: 1, 1, 2, not %s." % [paid])


## A guest's screen asks the host, whatever the host says keeps the air and the map, and earns nothing here.
func test_a_guest_s_screen_asks_and_keeps_its_air_and_map() -> String:
	var held: Dictionary = { "walk_areas": GameState.walk_areas.duplicate(true), "player_skill_xp": GameState.player_skill_xp.duplicate(true) }
	var held_link: Array = [FarmCommands.guest, FarmCommands.remote, CoopSession._accepted]
	var asked: Array = []
	var problems: Array[String] = []
	GameState.walk_areas = {}
	GameState.player_skill_xp = {}
	for area_id: String in [OlympusCrawl.ID, VentMaze.ID]:
		var scene: WalkAreaScene = _scene(area_id)
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
			asked.append([action, arguments])
			return "Too far."
		CoopSession._accepted = true
		if area_id == OlympusCrawl.ID:
			var refill: Dictionary = scene.area.refills[0]
			scene.walker.global_position = scene.area.cell_to_world(refill["cell"])
			scene.state.air_used_s = 50.0
			scene._on_refill(str(refill["id"]))
			if asked != [[&"use_walk_aid", [area_id, str(refill["id"])]]] or scene.state.air_used_s != 0.0 or not "Air refilled" in scene._hint.text:
				problems.append("Air station: asked %s, %.0f s used, said \"%s\"." % [asked, scene.state.air_used_s, scene._hint.text])
		else:
			var tank: Vector2i = scene.area.air_refills[0]
			scene.walker.global_position = scene.area.cell_to_world(tank)
			var press: Array = scene._interactions["air:%s" % tank]
			(press[0] as Callable).call()
			if not asked.is_empty():
				problems.append("A full suit takes no air, so nothing is asked: %s" % [asked])
			scene.state.air_used_s = 20.0
			(press[0] as Callable).call()
			var pieces: Array = scene.area.pieces.filter(func(piece: Dictionary) -> bool: return piece["kind"] == "map")
			for turn: int in 2:
				scene._reveal_map()
			if asked != [[&"use_walk_aid", [area_id, WalkAreaXp.tank_id(tank)]], [&"use_walk_aid", [area_id, str(pieces[0]["id"])]]] \
					or scene.state.air_used_s != 0.0 or not scene.mapped:
				problems.append("Tank and map: asked %s, %.0f s used, mapped %s." % [asked, scene.state.air_used_s, scene.mapped])
		asked.clear()
		CoopSession._accepted = held_link[2]
		FarmCommands.guest = held_link[0]
		FarmCommands.remote = held_link[1]
		scene.free()
	if not GameState.player_skill_xp.is_empty():
		problems.append("A guest's screen gives no XP itself: %s" % [GameState.player_skill_xp])
	for field: String in held:
		GameState.set(field, held[field])
	CoopWalkers.forget()
	return "\n".join(problems)


# --- The host's own run, through the scene, pays what it always did. --------------

func _scene(area_id: String) -> WalkAreaScene:
	WalkAreaScene.begin(area_id, Transform3D.IDENTITY)
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	return scene


## The host walks to `cell` in the scene; where the host's checks look follows.
func _go(scene: WalkAreaScene, cell: Vector2i) -> void:
	scene.walker.global_position = scene.area.cell_to_world(cell)
	_stand(CoopWalkers, GameState.local_player_id, scene.area, cell)
	scene.track_cell()


func test_host_tank_payment_survives_a_same_day_reload() -> String:
	var farm: GameStateScript = _session().commands.state
	farm.set_world_seed(424242)
	var area := WalkArea.get_area(VentMaze.ID)
	var tank: Vector2i = area.air_refills[0]
	var day := GameClock.get_day_index()
	var old := farm.farm_to_dict()
	if not WalkAreaXp.host_tank(area.id, tank, day, farm):
		return _end_with("The first refill should pay.")
	WalkAreaXp.award_for("refill", farm.local_player_id, farm)
	var xp: int = farm.skill_xp("suit_ops", farm.local_player_id)
	var saved := farm.farm_to_dict()
	if farm.farm_from_dict(saved) != "" or farm.skill_xp("suit_ops", farm.local_player_id) != xp:
		return _end_with("Reload lost the refill XP.")
	if WalkAreaXp.host_tank(area.id, tank, day, farm) or not WalkAreaXp.host_tank(area.id, tank, day + 1, farm):
		return _end_with("A saved tank should pay again only the next day.")
	if farm.farm_from_dict(old) != "" or not WalkAreaXp.host_tank(area.id, tank, day, farm):
		return _end_with("An old farm without a tank record should start empty.")
	return _end_with("")


func _host_runs(problems: Array[String]) -> void:
	var me: String = GameState.local_player_id
	# Olympus, top to bottom: the lever, valves, plates, switches, all three levels and one air station.
	GameState.walk_areas = {}
	WalkPuzzles.forget()
	var was: Dictionary = _xp(GameState, me)
	var scene: WalkAreaScene = _scene(OlympusCrawl.ID)
	var area: WalkArea = scene.area
	_go(scene, area.spawn_cell)
	_go(scene, area.lever_in("l0")["cell"])
	scene._on_lever("l0")
	for valve_id: String in (area.valve_doors[0]["want"] as Dictionary):
		for turn: int in int(area.valve_doors[0]["want"][valve_id]):
			_go(scene, area.valve_in(valve_id)["cell"])
			scene._on_valve(valve_id)
	_go(scene, area.refills[0]["cell"])
	scene._on_refill(str(area.refills[0]["id"]))
	for plate_id: String in area.plate_doors[0]["sequence"]:
		_go(scene, area.plate_in(plate_id)["cell"])
	for switch_id: String in ["s1", "s2"]:
		_go(scene, area.switch_in(switch_id)["cell"])
		scene._on_switch(switch_id)
	for door_id: String in ["d_lever", "d_steam", "d_plate", "d_pair"]:
		if not scene.state.door_open(door_id):
			problems.append("Olympus: %s is still shut." % door_id)
	_go(scene, _on_level(scene.state, 2))
	scene.free()
	CoopWalkers.leave_area(me)
	# Lever 1 + 1, valve door 1, refill 1, plate door 1, switch door 1, three levels 3 + 2.
	var got: Dictionary = _gain(GameState, me, was)
	if got != { "spelunking": 4, "bypass": 3, "electrics": 1, "suit_ops": 1, "navigation": 2 }:
		problems.append("Olympus gave the host %s." % [got])
	# The ice crawl: heater, frozen door, both mirrors.
	GameState.walk_heaters = {}
	scene = _scene(IceCrawl.ID)
	CoopWalkers.enter_area(me, IceCrawl.ID)
	was = _xp(GameState, me)
	_go(scene, scene.area.piece_in("heater")["cell"])
	scene.pieces.use("heater")
	_go(scene, _beside(scene.state, scene.area.door_in("d_frost")["cell"]))
	scene.pieces.tick(WalkAreaState.THAW_S + 0.1)
	for mirror_id: String in ["m1", "m1", "m2", "m2"]:
		_go(scene, scene.area.piece_in(mirror_id)["cell"])
		scene.pieces.use(mirror_id)
	if not scene.state.door_open("d_beam"):
		problems.append("Ice: the beam door is still shut.")
	scene.free()
	CoopWalkers.leave_area(me)
	got = _gain(GameState, me, was)
	if got != { "suit_ops": 1, "bypass": 2, "electrics": 1, "navigation": 2 }:
		problems.append("The ice crawl gave the host %s." % [got])
	# Valles: the winch (five cranks) and the ladder.
	scene = _scene(VallesCrawl.ID)
	CoopWalkers.enter_area(me, VallesCrawl.ID)
	was = _xp(GameState, me)
	for turn: int in 5:
		_go(scene, _beside(scene.state, scene.area.piece_in("winch")["cell"]))
		scene.pieces.use("winch")
	_go(scene, _beside(scene.state, scene.area.piece_in("ladder")["cell"]))
	scene.pieces.use("ladder")
	scene.free()
	CoopWalkers.leave_area(me)
	got = _gain(GameState, me, was)
	if got != { "spelunking": 5, "climbing": 2 }:
		problems.append("Valles gave the host %s." % [got])
	# The vent maze: every fan the way opens to, the map, and the far cache.
	scene = _scene(VentMaze.ID)
	area = scene.area
	CoopWalkers.enter_area(me, VentMaze.ID)
	was = _xp(GameState, me)
	var fans: int = 0
	for round_left: int in area.levers.size():
		for lever: Dictionary in area.levers:
			if not str(lever["id"]) in scene.state.levers and scene.state.reachable(area.spawn_cell).has(lever["cell"]):
				_go(scene, lever["cell"])
				scene._on_lever(str(lever["id"]))
				fans += 1
	scene._reveal_map()
	_go(scene, area.cache_in("c4")["cell"])
	scene._on_cache("c4")
	var tank: Vector2i = area.air_refills[0]
	_go(scene, tank)
	var before_air := GameState.skill_xp("suit_ops", me)
	for use: int in 2:
		scene.state.air_used_s = 1.0
		scene._refill(tank)
		if scene.state.air_used_s != 0.0 or GameState.skill_xp("suit_ops", me) != before_air + 1:
			problems.append("Tank use %d should top up air and leave just one XP earned." % (use + 1))
	if not WalkAreaXp.host_tank(area.id, tank, GameClock.get_day_index() + 1):
		problems.append("A new day must let the tank pay again.")
	scene.free()
	CoopWalkers.leave_area(me)
	got = _gain(GameState, me, was)
	var from_map: int = 0 if fans == 0 else 3
	if fans != area.levers.size() or got != { "spelunking": fans, "bypass": fans, "suit_ops": fans * 2 + 1, "navigation": from_map, "scavenging": 6 }:
		problems.append("The vent maze (%d fans of %d) gave the host %s." % [fans, area.levers.size(), got])
	# The drill hut's old standard: a rare find.
	GameState.walk_areas[PolarCrawl.ID] = DRILL_HUT_OPEN.duplicate(true)
	scene = _scene(PolarCrawl.ID)
	CoopWalkers.enter_area(me, PolarCrawl.ID)
	was = _xp(GameState, me)
	_go(scene, scene.area.cache_in("c2")["cell"])
	scene._on_cache("c2")
	scene.free()
	CoopWalkers.leave_area(me)
	got = _gain(GameState, me, was)
	if got != { "scavenging": 1, "archaeology": 1 }:
		problems.append("The drill hut's rare find gave the host %s." % [got])


func test_the_host_s_own_runs_pay_what_they_always_did() -> String:
	# Everything a save holds goes back as it was.
	var held: Dictionary = {}
	for field: String in GameState.SAVED_FIELDS + GameState.SAVED_LATER + (["walk_heaters"] as Array[String]):
		var value: Variant = GameState.get(field)
		held[field] = value.duplicate(true) if value is Array or value is Dictionary else value
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	GameState.player_skill_xp = {}
	var problems: Array[String] = []
	WalkAreaXp.forget()
	_host_runs(problems)
	WalkAreaXp.forget()
	for field: String in held:
		GameState.set(field, held[field])
	FarmCommands.guest = held_guest
	CoopWalkers.forget()
	WalkPuzzles.forget()
	return "\n".join(problems)


## A second air station or the map used before the host answers the first still reaches the host.
func test_a_second_aid_before_the_first_answer_is_still_asked() -> String:
	var held_link: Array = [FarmCommands.guest, FarmCommands.remote, FarmCommands._waiting_side.duplicate()]
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant: return ""
	var first: Array = [VentMaze.ID, "air:(1, 1)"]
	var second: Array = [VentMaze.ID, "vent_map"]
	FarmCommands._waiting_side[FarmCommands._side_key(&"use_walk_aid", first)] = true  # the first has not been answered
	var problems: Array[String] = []
	if FarmCommands.local_refusal(&"use_walk_aid", second) == "Still waiting for the host.":
		problems.append("The second aid was held back by the first.")
	if FarmCommands.local_refusal(&"use_walk_aid", first) != "Still waiting for the host.":
		problems.append("The same aid pressed twice must still wait.")
	FarmCommands._waiting_side = held_link[2]
	FarmCommands.guest = held_link[0]
	FarmCommands.remote = held_link[1]
	return "\n".join(problems)


## The level-up line shows in a walk-in area as on the farm.
func test_a_level_gained_in_a_cave_shows_the_level_up_line() -> String:
	var held: Dictionary = { "walk_areas": GameState.walk_areas.duplicate(true), "player_skill_xp": GameState.player_skill_xp.duplicate(true) }
	GameState.walk_areas = {}
	GameState.player_skill_xp = {}
	var scene: WalkAreaScene = _scene(IceCrawl.ID)
	WalkAreaXp.award("suit_ops", GameState.xp_for_level(2), GameState.local_player_id, GameState)
	await (Engine.get_main_loop() as SceneTree).process_frame
	var said: String = scene._hint.text
	scene.free()
	for field: String in held:
		GameState.set(field, held[field])
	return "" if "SKILL UP" in said else "The hint said \"%s\"." % said
