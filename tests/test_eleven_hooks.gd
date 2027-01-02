extends RefCounted
## Slice 1210: the rail of coat hooks in the Lava Tubes, leveled by eye and then with a clear hose of brine.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/eleven_hooks_quest.gd")
const ID := Q.ID
const ZONE := ZoneDepth.ZONE
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Pim := preload("res://tests/test_pims_big_tunnel.gd")
## The hose end that puts the brine at the first hook, while Ilse holds hers by the last one and by the middle one.
const NEAR := 190
const NEAR_MIDDLE := 185
var net := preload("res://tests/test_burrow_coop.gd").new()


static func _row(at_stage: String, near: int, hook: int, found: int = 0) -> Dictionary:
	return SideCase.EMPTY.merged({"stage": at_stage, "value": Q.both(near, hook), "found": found}, true)


static func _check(near: int, hook: int) -> float:
	return Q.check_arg(_row("hose", near, hook))


func _arrive(farm: Node, who: String) -> void:
	farm.rover_zone = ZONE
	farm.rover_depth = 0
	farm.rover_transforms[farm.TUNNEL_ROVER] = farm.TUNNEL_START
	farm.player_places[who] = [ZONE, 0]
	farm._walkers().out.erase(who)
	var at := Q.stop()
	farm._walkers().in_zone[who] = {"zone": ZONE, "depth": 0, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}


func _offer(farm: Node, who: String) -> void:
	Offers._before_hooks(farm)
	farm.side_quests()
	_arrive(farm, who)


## Plays up to `to`. "" when every press was taken.
func _reach(farm: Node, who: String, to: String, eye: int = 120) -> String:
	_offer(farm, who)
	for press: Array in [["asked", &"side_step", "talk"], ["slid", &"side_answer", Q.COAT - eye], ["hose", &"side_step", "open"],
			["middle", &"side_answer", _check(NEAR, 150)], ["level", &"side_answer", _check(NEAR_MIDDLE, 150)]]:
		if farm.side_state[ID].stage == to:
			return ""
		if press[0] == "level":
			for i: int in Q.TAPS:
				farm.side_answer(ID, Q.TAP)
		var reply: Dictionary = farm.callv(press[1], [ID, press[2]])
		if not reply.ok or farm.side_state[ID].stage != press[0]:
			return "Stopped before %s: %s, %s" % [press[0], reply, farm.side_state[ID]]
	return "" if farm.side_state[ID].stage == to else "No such stage."


# --- Numbers ---------------------------------------------------------------------

## Works the brine out again from how much of it there is, without the quest's own sums.
func test_still_brine_stands_equally_high() -> String:
	var t := Q.tune()
	for stage: String in Q.HOSE_STAGES:
		var far: int = t.far_cm[stage]
		for near: int in range(t.hose_cm[0], t.hose_cm[1] + 1):
			for taps: int in 4:
				var row := _row(stage, near, 150, taps)
				var here := Q.near_level(near, stage)
				var there := Q.far_level(near, row)
				var air: float = t.bubble_cm if stage == "middle" and taps < 3 else 0.0
				# Above the lowest spot both sides hold the same height of brine. The air comes on top of it.
				if not is_equal_approx(there - here, air):
					return "%s at %d: %s and %s are not level." % [stage, near, here, there]
				# What stays empty above the two surfaces never changes, apart from the air under one of them.
				if not is_equal_approx((near - here) + (far - there) + air, t.empty_cm):
					return "%s at %d: brine came or went." % [stage, near]
				if here > near or there > far:
					return "%s at %d: brine runs out of the top." % [stage, near]
	return ""


func test_the_rail_can_be_leveled_and_the_page_says_the_true_numbers() -> String:
	var t := Q.tune()
	if t.hooks != 11 or not Q.line("title").begins_with("Eleven") or not Q.line("end_names").contains("eleven"):
		return "It has to be eleven hooks."
	if absf(Q.near_level(NEAR, "hose") - t.first_cm) > 0.01 or absf(Q.near_level(NEAR_MIDDLE, "middle") - t.first_cm) > 2.6:
		return "The hose doesn't reach the first hook."
	var good: Array[int] = []
	for near: int in range(t.hose_cm[0], t.hose_cm[1] + 1):
		if Q.at_first(_row("hose", near, 150)):
			good.append(near)
	if good != [188, 189, 190, 191, 192]:
		return "The brine counts as level with the first hook at %s." % [good]
	for start: Array in [["hose", t.hose_start_cm], ["middle", t.hose_middle_cm]]:
		if Q.at_first(_row(start[0], start[1], 150)):
			return "The hose starts in the right place at " + start[0]
	# The rail that the children hung follows the ledge more than it is level, so the eye has something to get wrong.
	if Q.slide(t.rail_cm) != 1 or t.first_cm - t.rail_cm != t.ledge_cm[0] - t.ledge_cm[1]:
		return "The first rail should run along the ledge."
	var air: String = SP811.integer(t.bubble_cm) + " cm"
	for key: String in ["wrong_bubble", "right_middle"]:
		if not Q.line(key, Q._words()).contains(air):
			return key + " needs the length of the bubble."
	return ""


func test_offered_only_after_a_visit_to_the_lava_tubes() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_hooks(farm)
		farm.lab_xp = farm.xp_for_level(23) - 1
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before lab level 23."
		farm.lab_xp += 1
		farm.zones_unlocked.erase(ZONE)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before anybody saw the tubes."
		farm.zones_unlocked.append(ZONE)
		farm.side_quests()
		return "" if farm.quest_state.has(ID) else "Never offered.")


# --- Playing it ------------------------------------------------------------------

func test_every_ending_and_every_guess_by_eye() -> String:
	var eyes := {100: "slid_last", 190: "slid_first", 152: "slid_none"}
	for i: int in 3:
		var eye: int = eyes.keys()[i]
		var pick: String = Q.PICKS[i]
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			var before := [farm.lab_xp, farm.credits, farm.quest_point_total(who), GameClock.elapsed_days]
			_offer(farm, who)
			before[0] = farm.lab_xp
			if not farm.side_step(ID, "talk").ok or not farm.side_answer(ID, Q.HOOK - 101).ok or Q.hook_of(farm.side_state[ID]) != 101:
				return "The rail doesn't move."
			var slid: Dictionary = farm.side_answer(ID, Q.COAT - eye)
			if not slid.ok or slid.line != Q.line(eyes[eye]) or Q.rail_end(farm.side_state[ID]) != eye:
				return "A rail ending at %d answered %s." % [eye, slid]
			farm.side_step(ID, "open")
			if Q.rail_end(farm.side_state[ID]) != eye:
				return "The rail jumped when the hose came out."
			if not farm.side_answer(ID, Q.HOSE - NEAR).ok or not farm.side_answer(ID, Q.HOOK - 150).ok or not Q.at_hook(farm.side_state[ID]):
				return "The hose or the hook doesn't move."
			if farm.side_answer(ID, _check(NEAR, 150)).line != Q.line("right_last"):
				return "The level last hook was refused."
			for tap: int in 3:
				if farm.side_answer(ID, Q.TAP).line != Q.line("tap_out" if tap == 2 else "tap_up"):
					return "Tap %d was not heard." % tap
			if farm.side_answer(ID, _check(NEAR_MIDDLE, 150)).line != Q.line("right_middle", Q._words()):
				return "The level middle hook was refused."
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or reply.line != Q.line("end_" + pick) or row.pick != pick or row.stage != "hung" or not QuestEngine.is_done(farm, ID):
				return "Wrong ending for %s: %s" % [pick, reply]
			if farm.side_choose(ID, pick).ok or farm.side_answer(ID, Q.HOOK - 100).ok:
				return "The finished rail still moves."
			if before != [farm.lab_xp - 80, farm.credits, farm.quest_point_total(who) - 1, GameClock.elapsed_days]:
				return "Check the time or the pay for " + pick
			return "")
		if why != "":
			return why
	return ""


func test_every_wrong_try_says_what_is_wrong() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var why := _reach(farm, who, "hose")
		if why != "":
			return why
		# Each row: the two heights, what the page says and what is saved about it.
		var tries := {"hose": [[187, 150, "wrong_first", Q.SLIP_FIRST], [193, 150, "wrong_first", Q.SLIP_FIRST], [NEAR, 148, "wrong_high", Q.SLIP_HOOK],
				[NEAR, 152, "wrong_low", Q.SLIP_HOOK], [188, 151, "wrong_low", Q.SLIP_HOOK]],
			"middle": [[170, 150, "wrong_first", Q.SLIP_FIRST], [NEAR_MIDDLE, 150, "wrong_high", Q.SLIP_HOOK], [NEAR_MIDDLE, 158, "wrong_bubble", Q.SLIP_BUBBLE]]}
		for stage: String in tries:
			for t: Array in tries[stage]:
				var clock: float = GameClock.elapsed_days
				var reply: Dictionary = farm.side_answer(ID, _check(t[0], t[1]))
				var row: Dictionary = farm.side_state[ID]
				var words: String = Q.line(t[2], Q._words())
				if reply.ok or reply.line != words or row.found & Q.SLIPS != t[3] or row.stage != stage or row.value != Q.both(t[0], t[1]) or Q.card(row).lines != [words]:
					return "%s in %s: %s, %s" % [t, stage, reply, row]
				if not is_equal_approx(GameClock.elapsed_days - clock, SideCase.WRONG_DAYS):
					return "A wrong try has to cost an hour."
				clock = GameClock.elapsed_days
				reply = farm.side_answer(ID, _check(t[0], t[1]))
				if reply.ok or reply.line != words or clock != GameClock.elapsed_days:
					return "The same try again cost something: %s" % reply
				# Moving anything clears the words, and moving is free.
				if not farm.side_answer(ID, Q.HOOK - 120).ok or farm.side_state[ID].found & Q.SLIPS or clock != GameClock.elapsed_days:
					return "Moving the hook after %s: %s" % [t, farm.side_state[ID]]
			if stage == "hose" and not farm.side_answer(ID, _check(188, 149)).ok:
				return "149 cm is within the limits."
		# The middle hook that was wrong because of the air is right once the air is out, without touching the hose.
		for i: int in 3:
			farm.side_answer(ID, Q.TAP)
		var late: Dictionary = farm.side_answer(ID, Q.TAP)
		if late.ok or late.line != Q.line("tap_none"):
			return "There is no air left to tap out: %s" % late
		return "" if farm.side_answer(ID, _check(NEAR_MIDDLE, 150)).ok else "Could not put it right.")


func test_odd_numbers_are_refused() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var why := _reach(farm, who, "hose")
		if why != "":
			return why
		var row: Dictionary = farm.side_state[ID].duplicate()
		var clock: float = GameClock.elapsed_days
		for odd: float in [0.0, 1.0, 190.0, Q.HOSE, Q.HOSE - 149, Q.HOSE - 201, Q.HOSE - 170.5, Q.HOOK - 79, Q.HOOK - 191, Q.TAP, Q.COAT - 150, Q.CHECK + 1,
				Q.CHECK - 0.5, Q.CHECK - 111, Q.CHECK - 51 * 200, -1.0e12, INF, -INF, NAN]:
			if farm.side_answer(ID, odd).ok or farm.side_state[ID] != row or GameClock.elapsed_days != clock:
				return "%s was taken: %s" % [odd, farm.side_state[ID]]
		return "")


func test_save_in_the_middle_and_an_old_book() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var why := _reach(farm, who, "middle")
		farm.side_answer(ID, Q.TAP)
		if why != "" or farm.side_answer(ID, _check(NEAR_MIDDLE, 158)).ok:
			return "Could not leave a bent rail. " + why
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var before: Dictionary = farm.side_state[ID].duplicate()
		why = farm.farm_from_dict(saved.duplicate(true))
		_arrive(farm, who)
		if why != "" or farm.side_state[ID] != before or before.found != Q.SLIP_BUBBLE + 1:
			return "Lost the hose: %s, %s. %s" % [before, farm.side_state[ID], why]
		if not farm.side_answer(ID, Q.TAP).ok or not farm.side_answer(ID, Q.TAP).ok or not farm.side_answer(ID, _check(NEAR_MIDDLE, 150)).ok:
			return "Could not go on after loading."
		saved.quest_state.erase(ID)
		saved.side_state.erase(ID)
		saved.quests_known.erase(ID)
		why = farm.farm_from_dict(saved)
		return why if farm.side_state.get(ID) == SideCase.EMPTY else "An older book needs an empty row.")


func test_only_at_the_hooks() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		var row: Dictionary = farm.side_state[ID].duplicate()
		for away: Callable in [func() -> void: farm._walkers().in_zone[who].pose[0] += 6.0,
				func() -> void:
					farm._walkers().in_zone.erase(who)
					farm._walkers().in_area[who] = {"area": LavaCrawl.ID},
				func() -> void: farm.player_places[who] = [ZonePresence.FARM, 0],
				func() -> void: farm.rover_depth = 1]:
			away.call()
			if farm.side_step(ID, "talk").ok or farm.side_state[ID] != row:
				return "Ilse was heard from somewhere else."
			farm._walkers().in_area.clear()
			_arrive(farm, who)
		# From the seat it works too, if the rover is parked here.
		farm._walkers().in_zone.erase(who)
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Q.stop())
		return "" if farm.side_step(ID, "talk").ok else "Could not ask from the rover.")


func test_a_guest_plays_all_of_it() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		_offer(farm, who)
		for task: Array in [[&"side_step", "talk", "asked"], [&"side_answer", Q.HOOK - 120, "asked"], [&"side_answer", Q.COAT - 120, "slid"], [&"side_step", "open", "hose"],
				[&"side_answer", Q.HOSE - NEAR, "hose"], [&"side_answer", Q.HOOK - 150, "hose"], [&"side_answer", _check(NEAR, 150), "middle"],
				[&"side_answer", Q.TAP, "middle"], [&"side_answer", Q.TAP, "middle"], [&"side_answer", Q.TAP, "middle"],
				[&"side_answer", _check(NEAR_MIDDLE, 150), "level"], [&"side_choose", "rocks", "hung"]]:
			var args := [ID, task[1]]
			_arrive(farm, who)
			var before: Dictionary = farm.side_state[ID].duplicate()
			for away: String in ["home", "transit", "camp"]:
				if away == "home":
					farm.player_places[who] = [ZonePresence.FARM, 0]
				elif away == "transit":
					farm._in_transit[who] = 1
				else:
					farm._campers[who] = true
					farm._beds().in_bed.append(who)
				net._see([guest])
				var bad: Variant = farm.callv(task[0], args + [who]) if away == "camp" else net._ask(guest, task[0], args)
				farm.player_places[who] = [ZONE, 0]
				farm._in_transit.erase(who)
				farm._campers.erase(who)
				farm._beds().in_bed.erase(who)
				if not bad is Dictionary or bad.ok or before != farm.side_state[ID]:
					return "A guest at %s got %s for %s." % [away, bad, args]
			if not net._see([guest]):
				return "The guest doesn't see the page before %s." % [task]
			var reply: Variant = net._ask(guest, task[0], args)
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row.by != who or row.stage != task[2]:
				return "The host missed %s: %s, %s" % [task, reply, row]
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "The guest missed " + str(task)
		return "" if QuestEngine.is_done(farm, ID) and farm.side_state[ID].pick == "rocks" else "The guest's choice was lost.")


## Two players hold one end each. Neither move may undo the other one.
func test_host_and_guest_hold_one_end_each() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var host: String = farm.local_player_id
		var who: String = net._id(guest)
		var why := _reach(farm, host, "hose")
		_arrive(farm, who)
		if why != "" or not net._see([guest]):
			return "No hose to share. " + why
		if not farm.side_answer(ID, Q.HOSE - NEAR).ok or not net._ask(guest, &"side_answer", [ID, Q.HOOK - 150]).ok:
			return "One of them can't move their end."
		if farm.side_state[ID].value != Q.both(NEAR, 150):
			return "One move undid the other: %s" % farm.side_state[ID]
		return "" if farm.side_answer(ID, _check(NEAR, 150)).ok else "The two ends are level.")


# --- The place -------------------------------------------------------------------

func _in_hub(body: Callable, seeds: Array = [0]) -> String:
	var held := [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout.duplicate(true), CoopWalkers.out.duplicate(true)]
	var result: String = await Pim.StateHelper.new()._with_state(func() -> String:
		GameState.rover_zone = ZONE
		GameState.rover_depth = 0
		CoopWalkers.out.clear()
		ZoneDepth.set_local(0, {})
		for world: int in seeds:
			GameState.world_seed = world
			GameState.side_state = SideCase.clean()
			GameState.quest_state.erase(ID)
			var hub: Node = load("res://scenes/basalt_tunnels.tscn").instantiate()
			(Engine.get_main_loop() as SceneTree).root.add_child(hub)
			await hub.get_tree().process_frame
			var why: Variant = await body.call(hub)
			hub.free()
			if why != "":
				return "World %d: %s" % [world, why]
		return "")
	ZoneDepth.local_zone = held[0]
	ZoneDepth.local_depth = held[1]
	ZoneDepth.local_layout = held[2]
	CoopWalkers.out = held[3]
	return result


static func _say(stage: String, near: int = 0, hook: int = 0, pick: String = "") -> void:
	GameState.side_state[ID] = _row(stage, near, hook).merged({"pick": pick}, true)
	GameState.side_changed.emit()
	GameState.quests_changed.emit()


func _hooks(hub: Node) -> CoatHooks:
	return hub.find_children("CoatHooks", "", true, false)[0] as CoatHooks


func test_the_rail_shows_what_was_done() -> String:
	return await _in_hub(func(hub: Node) -> String:
		var hooks := _hooks(hub)
		if hooks._fixed.visible or hooks.ilse != null:
			return "Hooks before Ilse asked."
		Offers._before_hooks(GameState)
		GameState.side_quests()
		_say("")
		var t := Q.tune()
		if not hooks._fixed.visible or hooks.ilse == null or hooks.coats.visible or hooks._hose.visible:
			return "On the first day there should be a rail, Ilse, and no coats or hose."
		for state: Array in [["", 0, 0, t.rail_cm], ["asked", 0, 130, 130], ["hose", NEAR, 170, 170], ["middle", NEAR_MIDDLE, 141, t.first_cm], ["level", NEAR_MIDDLE, 150, t.first_cm]]:
			_say(state[0], state[1], state[2])
			# The eleventh hook is at the far end of the rail.
			var end: Vector3 = hooks.rail.to_global(Vector3(CoatHooks._long(), 0, 0)) - hooks.rail.global_position
			if absf(end.y * 100.0 - (state[3] - t.first_cm)) > 1.5:
				return "In '%s' the last hook is %.1f cm off the first one." % [state[0], end.y * 100.0]
		var marks := []
		Offers._done(GameState, ID)
		for pick: String in Q.PICKS:
			_say("hung", NEAR_MIDDLE, 150, pick)
			if not hooks._marks.visible or hooks._marks.mesh in marks:
				return "No marks of their own for " + pick
			marks.append(hooks._marks.mesh)
		return "Ilse should be back with her class." if hooks.ilse != null else "")


func test_only_the_tortoise_is_painted_twice() -> String:
	if CoatHooks.ANIMALS.size() != Q.tune().hooks:
		return "Every hook needs an animal."
	for kind: int in CoatHooks.ANIMALS:
		if CoatHooks.ANIMALS.count(kind) != (2 if kind == 2 else 1):
			return "Animal %d is painted %d times." % [kind, CoatHooks.ANIMALS.count(kind)]
	# No two of them may be the same picture.
	var sizes: Array = []
	for kind: int in 10:
		var kit := RoundKit.new()
		CoatHooks._animal(kit, kind, Color.WHITE, Vector3.ZERO)
		sizes.append(kit.mesh().get_aabb())
	for kind: int in 10:
		if sizes.count(sizes[kind]) != 1:
			return "Animal %d looks like another one." % kind
	return ""


func test_coats_hang_here_on_the_days_the_class_is_below() -> String:
	return await _in_hub(func(hub: Node) -> String:
		var hooks := _hooks(hub)
		Offers._before_hooks(GameState)
		GameState.side_quests()
		var seen := {true: 0, false: 0}
		var clock: float = GameClock.elapsed_days
		for done: bool in [false, true]:
			if done:
				Offers._done(GameState, ID)
			for day: int in 60:
				GameClock.elapsed_days = day + 0.4
				_say("hung" if done else "asked", NEAR_MIDDLE, 150, "names" if done else "")
				var below: bool = ChanceTalk.at_place(GameState.world_seed, GameClock.get_day_index(), LavaCrawl.ID).get("who", "") == "ilse"
				if not done and ChanceTalk.place_of(GameState, "ilse") != "":
					GameClock.elapsed_days = clock
					return "On day %d Ilse is in a cave and at the hooks." % day
				if hooks.coats.visible != (done and below):
					GameClock.elapsed_days = clock
					return "Day %d, done %s, class below %s: coats %s." % [day, done, below, hooks.coats.visible]
				seen[hooks.coats.visible] += 1
		GameClock.elapsed_days = clock
		return "" if seen[true] >= 2 else "The class came only on %d days." % seen[true])


func test_the_stop_is_clear_in_every_hub() -> String:
	var seeds: Array = []
	var kinds := {}
	for world: int in 40:
		var kind := ZoneDepth.hub_variant(ZONE, world)
		if not kinds.has(kind):
			kinds[kind] = true
			seeds.append(world)
	return await _in_hub(func(hub: Node) -> String:
		Offers._before_hooks(GameState)
		GameState.side_quests()
		_say("")
		var at := Q.stop()
		for i: int in 25:
			var p := at if i == 0 else at + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0) * 1.5
			if p.z < at.z - 0.5:
				continue  # That is the ledge.
			hub._rover.global_position = p
			hub._process(0.0)
			if hub._hub_near.get("kind") != ID:
				return "At %s the prompt is %s." % [p, hub._hub_near]
		hub._rover.global_position = at
		GameState.rover_fuel[GameState._tank_id(hub._rover.rover_id)] = 0.0
		hub._process(0.0)
		var verb: String = str(hub.verb_target().get("verb", ""))
		return "" if verb.begins_with(hub.VERB_TOW) else "A flat rover here is offered '%s'." % verb, seeds)


# --- The page --------------------------------------------------------------------

var _root: Window
var _page: HoseUI
var _sent: Array = []


## Opens the page for a guest at `stage`. What it asks goes into `_sent` and is taken by the quest itself.
func _on_page(stage: String, body: Callable, size: Vector2i = Vector2i(1280, 720)) -> String:
	_root = (Engine.get_main_loop() as SceneTree).root
	var held: Array = [_root.size, _root.content_scale_size, _root.content_scale_aspect, _root.content_scale_factor, FarmCommands.guest, FarmCommands.remote,
		GameState.side_state, Controls.last_device, RoverController.input_blocked]
	_root.size = size
	GameSettings.fill(_root)
	_sent.clear()
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Dictionary:
		_sent.append([action, args[1]])
		await _root.get_tree().process_frame
		var row: Dictionary = GameState.side_state[ID].duplicate()
		var rule := SideCase.rules(ID)
		var reply := {"ok": true, "line": ""}
		if action == &"side_answer":
			var judged: Dictionary = rule.judge(GameState, row, args[1])
			row.value = judged.value
			row.found = judged.found | judged.get("hint_bit", 0)
			if judged.right:
				row.stage = judged.stage
			reply = {"ok": judged.right, "line": judged.get("hint", "") if not judged.right else judged.line}
		elif action == &"side_step":
			row = rule.step(GameState, row, args[1]).row
		else:
			row.pick = args[1]
			row.stage = "hung"
		GameState.side_state[ID] = row
		GameState.side_changed.emit()
		return reply
	GameState.side_state = SideCase.clean()
	GameState.side_state[ID] = _row(stage, {"hose": 164, "middle": 170}.get(stage, 0), {"": 0, "middle": 141, "level": 150}.get(stage, 90))
	_page = HoseUI.new()
	_root.add_child(_page)
	await _frames(3)
	var result: Variant = await body.call()
	await _frames(4)  # An answer still on its way would land in the next test's page.
	if is_instance_valid(_page):
		_page.free()
	_root.size = held[0]
	_root.content_scale_size = held[1]
	_root.content_scale_aspect = held[2]
	_root.content_scale_factor = held[3]
	FarmCommands.guest = held[4]
	FarmCommands.remote = held[5]
	GameState.side_state = held[6]
	Controls.last_device = held[7]
	RoverController.input_blocked = held[8]
	return result if result is String else "The page test stopped early."


func _frames(count: int) -> void:
	for i: int in count:
		await _root.get_tree().process_frame


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _pad(button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _stick(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(press: Callable) -> void:
	press.call(true)
	await _frames(2)
	press.call(false)
	await _frames(4)


func _mouse(at: Vector2, down: Variant) -> void:
	var event: InputEventMouse
	if down == null:
		event = InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
	event.position = at
	event.global_position = at
	_root.push_input(event, true)


## From the first hook to the last answer with one kind of button: `up`, `down`, `left` or `right`, `go`.
func _by_buttons(up: Callable, down: Callable, next: Callable, go: Callable) -> String:
	for i: int in 2:
		await _tap(up)
	if _page._at.near != 166 or _sent != [[&"side_answer", Q.HOSE - 165], [&"side_answer", Q.HOSE - 166]]:
		return "Two presses moved the hose to %s and sent %s." % [_page._at, _sent]
	await _tap(down)
	if _page._at.near != 165:
		return "Down doesn't lower the hose."
	# Held down it keeps going, and one message says where it ended.
	_sent.clear()
	up.call(true)
	var late: int = Time.get_ticks_msec() + 6000
	while _page._at.near < NEAR and Time.get_ticks_msec() < late:
		await _frames(1)
	up.call(false)
	await _frames(4)
	if absi(_page._at.near - NEAR) > 2 or _sent.size() != 1:
		return "Held down, the hose went to %s with %d messages." % [_page._at, _sent.size()]
	await _tap(next)
	if _page._held_handle() != "hook":
		return "The next stop should be the far hook."
	up.call(true)
	late = Time.get_ticks_msec() + 8000
	while _page._at.hook < 150 and Time.get_ticks_msec() < late:
		await _frames(1)
	up.call(false)
	await _frames(4)
	if Q.near_of(GameState.side_state[ID]) != _page._at.near or Q.hook_of(GameState.side_state[ID]) != _page._at.hook:
		return "The host has %s and the page %s." % [GameState.side_state[ID], _page._at]
	late = Time.get_ticks_msec() + 6000
	while not _page.view.still() and Time.get_ticks_msec() < late:
		await _frames(1)
	await _tap(next)
	await _tap(next)
	var focus := _root.gui_get_focus_owner() as Button
	if focus == null or focus.text != PlayerText.glue(Q.line("screw")):
		return "The screw button is not two stops on: %s" % focus
	await _tap(go)
	return "" if GameState.side_state[ID].stage == "middle" else "Screwed on at %s, got %s." % [_page._at, GameState.side_state[ID]]


func test_page_with_the_keyboard() -> String:
	return await _on_page("hose", func() -> String:
		return await _by_buttons(func(on: bool) -> void: _key(KEY_UP, on),
			func(on: bool) -> void: _key(KEY_DOWN, on), func(on: bool) -> void: _key(KEY_TAB, on), func(on: bool) -> void: _key(KEY_ENTER, on)))


func test_page_with_the_controller() -> String:
	return await _on_page("hose", func() -> String:
		return await _by_buttons(func(on: bool) -> void: _pad(JOY_BUTTON_DPAD_UP, on), func(on: bool) -> void: _pad(JOY_BUTTON_DPAD_DOWN, on),
			func(on: bool) -> void: _pad(JOY_BUTTON_DPAD_RIGHT, on), func(on: bool) -> void: _pad(JOY_BUTTON_A, on)))


func test_page_with_the_stick() -> String:
	return await _on_page("hose", func() -> String:
		return await _by_buttons(func(on: bool) -> void: _stick(-1.0 if on else 0.0), func(on: bool) -> void: _stick(1.0 if on else 0.0),
			func(on: bool) -> void: _pad(JOY_BUTTON_DPAD_RIGHT, on), func(on: bool) -> void: _pad(JOY_BUTTON_A, on)))


func test_page_with_a_finger() -> String:
	return await _on_page("hose", func() -> String:
		var view := _page.view
		for side: Array in [["near", 120.0, NEAR], ["hook", 380.0, 150]]:
			_sent.clear()
			var start: Vector2 = view.get_global_transform_with_canvas() * Vector2(side[1], 180)
			var px: float = view.px_per_cm(side[0]) * (view.get_global_transform_with_canvas().get_scale().y)
			var way: int = side[2] - _page._at[side[0]]
			_mouse(start, true)
			for i: int in 8:
				_mouse(start - Vector2(0, way * px * (i + 1) / 8.0), null)
				await _frames(1)
			if not _sent.is_empty():
				return "The host heard about it before the finger let go."
			_mouse(start - Vector2(0, way * px), false)
			await _frames(4)
			if _page._at[side[0]] != side[2] or _sent.size() != 1:
				return "Dragged %s to %s and sent %s." % [side[0], _page._at, _sent]
		var late: int = Time.get_ticks_msec() + 6000
		while not view.still() and Time.get_ticks_msec() < late:
			await _frames(1)
		var screw := _page._actions.get_child(1) as Control
		for down: bool in [true, false]:
			_mouse(screw.get_global_rect().get_center() if screw.get_canvas_layer_node() == null else screw.get_global_transform_with_canvas() * (screw.size * 0.5), down)
		await _frames(4)
		return "" if GameState.side_state[ID].stage == "middle" else "The finger couldn't screw it on: %s" % GameState.side_state[ID], Vector2i(844, 390))


func test_the_brine_is_drawn_equally_high_at_the_end() -> String:
	return await _on_page("middle", func() -> String:
		if _page.view.far_range() == HoseView.NEAR_CM:
			return "The brine can be read straight across while the hook is being set."
		GameState.side_state[ID] = _row("hung", NEAR_MIDDLE, 150)
		GameState.side_state[ID].pick = "animals"
		GameState.side_changed.emit()
		await _frames(2)
		return "" if _page.view.far_range() == HoseView.NEAR_CM else "The two ends are drawn at different heights.")


func test_no_answer_while_the_brine_still_moves() -> String:
	return await _on_page("hose", func() -> String:
		_page._move("near", NEAR)
		_page._move("hook", 150)
		_page._press(&"side_answer", Q.CHECK)
		await _frames(1)
		if _sent.any(func(one: Array) -> bool: return one[1] <= Q.CHECK) or _page._shell.note.text != Q.line("wait"):
			return "It was checked while the brine was swinging: %s" % [_sent]
		return "")


## A friend moves one end while this player holds the other. Neither hand lets go.
func test_a_friends_move_and_other_news_leave_the_page_alone() -> String:
	return await _on_page("hose", func() -> String:
		_page._drag = "near"
		_page._move("near", 180)
		GameState.side_state[ID].value = Q.both(164, 140)
		GameState.side_changed.emit()
		if _page._at != {"near": 180, "hook": 140}:
			return "After a friend moved the hook the page shows %s." % _page._at
		_page._say(Q.line("wait"))
		GameState.side_state[SorryBoltQuest.ID].stage = "asked"
		GameState.side_changed.emit()
		return "" if _page._shell.note.text == Q.line("wait") and _page._drag == "near" else "News about another quest cleared the message.")


func test_every_page_fits() -> String:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		var why := await _on_page("", func() -> String:
			var window := _root.get_visible_rect().grow(0.5)
			for state: Array in _every_page():
				GameState.side_state[ID] = state[0]
				GameState.side_changed.emit()
				_page._say(state[1])
				_page.view.swing = 0.0
				var late: String = await PhonePages._until_the_phone_looks([_page])
				if late != "":
					return "%s %s: %s" % [size, state, late]
				var px := _page._host.get_global_transform_with_canvas().get_scale() * (Vector2(_root.size) / _root.get_visible_rect().size)
				for part: Control in _page._stops + [_page._shell.panel, _page._lines]:
					var area := part.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, part.size)
					if not window.encloses(area):
						return "%s %s is cut off in %s: %s" % [size, part, state, area]
					if part is Button and (part.size.y * px.y < 48 or part.size.x * px.x < 48):
						return "%s: a button of %s in %s." % [size, part.size * px, state]
				var all := _page._shell.body.get_global_rect()
				for part: Control in [_page._lines, _page._actions]:
					if part.visible and not all.grow(1).encloses(part.get_global_rect()):
						return "%s: %s runs out of the page in %s: %s, %s." % [size, part, state, part.get_global_rect(), all]
			return "", size)
		if why != "":
			return why
	return ""


## Every stage with every hint it can show, and the longest message of the host under it.
func _every_page() -> Array:
	var out := [[_row("", 0, 0), SideCase.words("refused")], [_row("asked", 0, 90), ""]]
	for eye: int in [100, 190, 150]:
		out.append([_row("slid", 0, eye), SideCase.words("moved_on")])
	for stage: String in Q.HOSE_STAGES:
		for near: int in [NEAR_MIDDLE, NEAR, 164]:
			for slip: int in [0, Q.SLIP_FIRST, Q.SLIP_HOOK, Q.SLIP_BUBBLE]:
				for hook: int in [141, 170]:
					out.append([_row(stage, near, hook, slip), Q.line("tap_out")])
	out.append([_row("level", NEAR_MIDDLE, 150), Q.line("right_middle", Q._words())])
	for pick: String in Q.PICKS:
		out.append([_row("hung", NEAR_MIDDLE, 150).merged({"pick": pick}, true), SideCase.words("moved_on")])
	return out
