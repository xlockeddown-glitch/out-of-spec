extends RefCounted
## Slice 1265: the four quests in the village of Nearly.

const N := preload("res://scripts/world/nearly.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(844, 390)]
const HOST: String = GameState.HOST_PLAYER_ID
const SHOTS: String = "res://.look/themed/"
## Everything a player does: the command, what goes with it, where, and the stage it leads to. The last is the choice.
const ROUTES: Dictionary[String, Array] = {
	"sunshine_for_lunch": [[&"side_step", "talk", "mabs", "ten"], [&"side_answer", 20.0, "mirror", "turn"],
		[&"side_answer", 25.0, "mirror", "why"], [&"side_answer", 900001.0, "mirror", "where"], [&"side_choose", "bench", "mabs", "lit"]],
	"tea_trolley_falls_over": [[&"side_step", "talk", "tobin", "plate"], [&"side_read", 1, "trolley", "plate"], [&"side_read", 0, "trolley", "plate"],
		[&"side_answer", 40026.0, "trolley", "load"], [&"side_answer", 70.0, "trolley", "sign"], [&"side_choose", "bell", "tobin", "rolling"]],
	"dancing_teacups": [[&"side_step", "talk", "bettina", "sweep"], [&"side_answer", 140.0, "fan", "night"],
		[&"side_answer", 200.0, "fan", "why"], [&"side_answer", 900002.0, "fan", "hang"], [&"side_choose", "chimes", "bettina", "quiet"]],
	"who_was_here_last_night": [[&"side_step", "talk", "osric", "tape"], [&"side_answer", 94.0, "track", "width"], [&"side_answer", 30.0, "track", "find"],
		[&"side_read", 1, "barrow", "find"], [&"side_read", 0, "trolley", "find"], [&"side_read", 2, "hut", "door"],
		[&"side_step", "open", "hut", "job"], [&"side_choose", "lamp", "hut", "met"]],
}
const WHO: Dictionary[String, String] = {"sunshine_for_lunch": "mabs", "tea_trolley_falls_over": "tobin",
	"dancing_teacups": "bettina", "who_was_here_last_night": "osric"}
const XP: Dictionary[String, int] = {"sunshine_for_lunch": 70, "tea_trolley_falls_over": 70, "dancing_teacups": 80, "who_was_here_last_night": 90}
## Each question: the step it comes before, wrong answers with the line they get, and whether they take an hour.
const WRONG: Dictionary[String, Array] = {
	"sunshine_for_lunch": [[1, {10.0: "ten_wrong", 40.0: "ten_wrong"}, false], [2, {20.0: "short", 27.0: "past", 50.0: "cabbage"}, false],
		[3, {900000.0: "no_round", 900002.0: "no_sun"}, true]],
	"tea_trolley_falls_over": [[3, {50040.0: "tips", 40030.0: "tips"}, false], [4, {62.0: "back", 20.0: "back", 78.0: "front"}, false]],
	"dancing_teacups": [[1, {60.0: "not_worst", 200.0: "not_worst"}, false], [2, {100.0: "stuffy", 170.0: "shaky", 230.0: "windy"}, false],
		[3, {900000.0: "no_wind", 900001.0: "no_napkin"}, true]],
	"who_was_here_last_night": [[1, {90.0: "tape_rough", 100.0: "tape_rough", 470.0: "tape_all", 78.3: "tape_spots", 200.0: "tape_wrong"}, true],
		[2, {94.0: "width_edge", 47.0: "width_half", 15.0: "width_radius", 295.0: "width_times", 60.0: "width_wrong"}, true]],
}

var keys := preload("res://tests/test_frostline_clock.gd").new()


static func _before(farm: Node, id: String) -> void:
	match id:
		"sunshine_for_lunch":
			Offers._before_sunshine(farm)
		"tea_trolley_falls_over":
			Offers._before_trolley(farm)
		"dancing_teacups":
			Offers._before_teacups(farm)
		_:
			Offers._before_night_visitor(farm)
	farm.side_quests()


func _stand(farm: Node, who: String, spot: String, area: String = N.ID) -> void:
	var at: Vector3 = WalkArea.get_area(N.ID).cell_to_world(N.CELLS[spot])
	farm.player_places.erase(who)
	farm._walkers().on_moon.erase(who)
	farm._walkers().in_area[who] = {"area": area, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _on_farm(id: String, body: Callable) -> String:
	return keys._solo(func(farm: Node) -> String:
		_before(farm, id)
		return body.call(farm))


func _line(id: String, key: String) -> String:
	return NearlyQuest.words_of(id, key)


func _script_of(id: String) -> GDScript:
	return SideCase.RULES[id]


## Does the steps from number `from` up to `count`.
func _go(farm: Node, id: String, count: int, from: int = 0) -> String:
	for nth: int in range(from, count):
		var step: Array = ROUTES[id][nth]
		_stand(farm, HOST, step[2])
		var reply: Dictionary = farm.call(step[0], id, step[1])
		if not reply.ok or farm.side_state[id].stage != step[3] or str(reply.get("line", "")) == "" or "{" in reply.line or "<null>" in reply.line:
			return "Step %d, %s, gave %s at '%s'." % [nth, step, reply, farm.side_state[id].stage]
	return ""


func _each(body: Callable) -> String:
	for id: String in ROUTES:
		var why: String = body.call(id)
		if why != "":
			return "%s: %s" % [id, why]
	return ""


# --- The numbers ----------------------------------------------------------------------

## Everything the route and the words say, worked out here once more from the tuning numbers.
func test_the_numbers_are_right() -> String:
	var tune: Callable = NearlyQuest.tune
	if SunshineQuest.light(10) != 20.0 or SunshineQuest.light(25) != tune.call("mirror/far"):
		return "The mirror."
	# The middle of the plate, worked out from its corners, is where the plumb lines from both holes cross.
	var corners := TrolleyQuest.corners()
	var area: float = 0.0
	var middle := Vector2.ZERO
	for nth: int in corners.size():
		var a: Vector2 = corners[nth]
		var b: Vector2 = corners[(nth + 1) % corners.size()]
		area += a.cross(b) / 2
		middle += (a + b) * a.cross(b) / 6
	middle /= area
	if middle.distance_to(TrolleyQuest.balance()) > 1.0:
		return "The plate balances at %s and the game says %s." % [middle, TrolleyQuest.balance()]
	var all: float = (tune.call("trolley/trolley") * tune.call("trolley/own") + tune.call("trolley/kettles") * 70.0) / (tune.call("trolley/trolley") + tune.call("trolley/kettles"))
	if absf(all - tune.call("trolley/wheels")) > 0.01:
		return "With the kettles at 70 the trolley balances at %s." % all
	var most: float = 0.0
	var good: Array[float] = []
	var speed: float = tune.call("fan/low")
	while speed <= tune.call("fan/high"):
		most = speed if most == 0.0 or TeacupsQuest.shake(speed) > TeacupsQuest.shake(most) else most
		if TeacupsQuest.trouble_at(speed) == "":
			good.append(speed)
		speed += tune.call("fan/step")
	if absf(most - 140.0) > tune.call("fan/near") or good.is_empty() or 200.0 not in good or TeacupsQuest.shake(60) > TeacupsQuest.shake(120):
		return "The worst speed is %s and the good ones are %s." % [most, good]
	# One gap on the coarse tape isn't good enough, and five gaps are.
	var spots: int = NightVisitorQuest.gaps()
	var one: float = NightVisitorQuest.tape(1)
	var many: float = NightVisitorQuest.tape(spots) / spots
	if absf(one - NightVisitorQuest.turn()) <= tune.call("trail/off") or absf(many - NightVisitorQuest.turn()) > tune.call("trail/off"):
		return "The tape says %s for one gap and %s for all." % [one, many]
	var fits: Array = range(3).filter(func(nth: int) -> bool: return absf(NightVisitorQuest.wheel(nth) * PI - NightVisitorQuest.turn()) < 5.0)
	return "" if fits == [2] else "These wheels fit: %s." % [fits]


# --- On the host ----------------------------------------------------------------------

func test_each_ending_and_its_pay() -> String:
	return _each(func(id: String) -> String:
		for pick: String in _script_of(id).PICKS:
			var why: String = _on_farm(id, func(farm: Node) -> String:
				var before: Array = [farm.lab_xp, farm.credits, farm.quest_point_total(HOST), GameClock.elapsed_days]
				var last: int = ROUTES[id].size() - 1
				var stuck := _go(farm, id, last)
				if stuck != "":
					return stuck
				_stand(farm, HOST, ROUTES[id][last][2])
				if farm.side_choose(id, "nothing").ok:
					return "Took a choice that isn't there."
				var reply: Dictionary = farm.side_choose(id, pick)
				var row: Dictionary = farm.side_state[id]
				if not reply.ok or row.stage != ROUTES[id][last][3] or row.pick != pick or reply.line != _line(id, "end_" + pick) \
						or not QuestEngine.is_done(farm, id) or _script_of(id).says(farm) != _line(id, "after") or farm.side_choose(id, pick).ok:
					return "Wrong ending for %s: %s." % [pick, reply]
				var now: Array = [farm.lab_xp - XP[id], farm.credits, farm.quest_point_total(HOST) - 1, GameClock.elapsed_days]
				return "" if now == before else "Pay for %s: %s, was %s." % [pick, now, before])
			if why != "":
				return why
		return "")


func test_wrong_answers_explain_and_only_the_named_ones_cost() -> String:
	return _each(func(id: String) -> String:
		return _on_farm(id, func(farm: Node) -> String:
			var done: int = 0
			for question: Array in WRONG[id]:
				var stuck := _go(farm, id, question[0], done)
				if stuck != "":
					return stuck
				done = question[0]
				if bool(_script_of(id).card(farm.side_state[id]).get("cost", false)) != question[2]:
					return "The page at %s has the wrong warning about the hour." % farm.side_state[id].stage
				for value: float in question[1]:
					_stand(farm, HOST, ROUTES[id][done][2])
					var stage: String = farm.side_state[id].stage
					var time: float = GameClock.elapsed_days
					var reply: Dictionary = farm.side_answer(id, value)
					var again: Dictionary = farm.side_answer(id, value)
					var hours: float = (GameClock.elapsed_days - time) / SideCase.WRONG_DAYS
					# The line with its numbers still open has to fit what was said.
					var want: PackedStringArray = _line(id, question[1][value]).split("{")
					if reply.ok == question[2] or again.ok == question[2] or not reply.line.begins_with(want[0]) or again.line != reply.line \
							or absf(hours - float(question[2])) > 0.001 or farm.side_state[id].stage != stage:
						return "%s got %s, then %s, and took %.2f hours." % [value, reply, again, hours]
					var card: Dictionary = _script_of(id).card(farm.side_state[id])
					if reply.line not in [card.get("notice"), card.get("explanation")] and stage != "ten":
						return "The page doesn't keep the help for %s: %s." % [value, card]
			return _go(farm, id, ROUTES[id].size(), done)))


## A try stays in the village until the next one: the mirror, the trolley and the fan show it.
func test_a_try_can_be_seen() -> String:
	return _on_farm("dancing_teacups", func(farm: Node) -> String:
		_go(farm, "dancing_teacups", 1)
		_stand(farm, HOST, "fan")
		farm.side_answer("dancing_teacups", 100.0)
		var seen: Array = [TeacupsQuest.speed_of(farm.side_state.dancing_teacups)]
		var row: Dictionary = SideCase.EMPTY.duplicate()
		row.merge({"stage": "turn", "value": 30.0, "found": NearlyQuest.HINT}, true)
		seen.append(SunshineQuest.turned(row))
		row.merge({"stage": "load", "value": 80.0}, true)
		seen.append(TrolleyQuest.kettles_at(row))
		return "" if seen == [100.0, 30.0, 80.0] else str(seen))


## The fan keeps the speed the player chose, also after wrong answers and a load.
func test_the_fan_keeps_its_speed() -> String:
	var id: String = TeacupsQuest.ID
	for speed: float in [180.0, 200.0, 210.0]:
		var why: String = _on_farm(id, func(farm: Node) -> String:
			_go(farm, id, 2)
			_stand(farm, HOST, "fan")
			farm.side_answer(id, speed)
			var seen: Array = [TeacupsQuest.speed_of(farm.side_state[id])]
			for reason: float in [900000.0, 900001.0]:
				farm.side_answer(id, reason)
				seen.append(TeacupsQuest.speed_of(farm.side_state[id]))
			var loaded: String = farm.farm_from_dict(Offers.new()._saved(farm))
			_stand(farm, HOST, "fan")
			farm.side_answer(id, 900002.0)
			seen.append(TeacupsQuest.speed_of(farm.side_state[id]))
			_stand(farm, HOST, "bettina")
			farm.side_choose(id, "fish")
			seen.append(TeacupsQuest.speed_of(farm.side_state[id]))
			if loaded != "" or farm.side_state[id].stage != "quiet" or seen != [speed, speed, speed, speed, speed]:
				return "The fan left at %s ran at %s. %s" % [speed, seen, loaded]
			return "")
		if why != "":
			return why
	return ""


## What people and things say about the next step fits the step.
func test_the_reminders_fit_the_step() -> String:
	var wants: Dictionary = {"sunshine_for_lunch": {2: "way_far", 3: "way_why"},
		"who_was_here_last_night": {3: "way_find", 6: "way_door", 7: "way_job"}}
	for id: String in wants:
		var why: String = _on_farm(id, func(farm: Node) -> String:
			var done: int = 0
			for count: int in wants[id]:
				_go(farm, id, count, done)
				done = count
				var said: String = _script_of(id).says(farm)
				if said == "" or not said.begins_with(_line(id, wants[id][count]).get_slice("{", 0)):
					return "At '%s' they say '%s'." % [farm.side_state[id].stage, said]
				var trail: Variant = {"door": "door", "job": "rolled"}.get(farm.side_state[id].stage)
				if trail != null and preload("res://scripts/world/nearly_room.gd").work_at(farm, "track").get("line") != _line(id, trail):
					return "The trail has the wrong line at '%s'." % farm.side_state[id].stage
			return "")
		if why != "":
			return why
	return ""


## A damaged save can have the right wheel marked as measured while the quest still looks for it.
func test_a_marked_wheel_can_be_measured_again() -> String:
	var id: String = NightVisitorQuest.ID
	return _on_farm(id, func(farm: Node) -> String:
		_go(farm, id, 4)
		var save: Dictionary = Offers.new()._saved(farm)
		save.side_state[id].found = 7
		var loaded: String = farm.farm_from_dict(save)
		if loaded != "" or farm.side_state[id].found != 3:
			return "The marks after the load: %s %s" % [farm.side_state[id], loaded]
		return _go(farm, id, ROUTES[id].size(), 5))


func test_each_quest_waits_for_the_one_before() -> String:
	return keys._solo(func(farm: Node) -> String:
		farm.lab_xp = 0
		farm.side_quests()
		for id: String in ROUTES:
			_stand(farm, HOST, WHO[id])
			if farm.quest_state.has(id) or farm.side_step(id, "talk").ok:
				return "%s is offered too early." % id
			_before(farm, id)
			if not NearlyQuest.offers(farm, id) or not farm.side_step(id, "talk").ok:
				return "%s isn't offered." % id
			farm.side_state[id] = SideCase.EMPTY.duplicate()
		return "")


func test_saves_in_the_middle_and_old_saves() -> String:
	return _each(func(id: String) -> String:
		for stop: int in range(1, ROUTES[id].size()):
			var why: String = _on_farm(id, func(farm: Node) -> String:
				var stuck := _go(farm, id, stop)
				if stuck != "":
					return stuck
				var save: Dictionary = Offers.new()._saved(farm)
				var row: Dictionary = farm.side_state[id].duplicate()
				var loaded: String = farm.farm_from_dict(save.duplicate(true))
				if loaded != "" or farm.side_state[id] != row:
					return "Lost the row on load: %s %s" % [farm.side_state[id], loaded]
				stuck = _go(farm, id, ROUTES[id].size(), stop)
				if stuck != "":
					return stuck
				for each: String in ROUTES:
					save.side_state.erase(each)
					save.quest_state.erase(each)
					save.quests_known.erase(each)
				loaded = farm.farm_from_dict(save)
				return "" if loaded == "" and farm.side_state[id] == SideCase.EMPTY else "An old save failed. " + loaded)
			if why != "":
				return "Stopped at %d: %s" % [stop, why]
		return "")


## The numbers are tuning. A farm saved with other ones, or a damaged row, loads, shows something and can go on.
func test_odd_rows_load_and_say_something() -> String:
	return _each(func(id: String) -> String:
		return _on_farm(id, func(farm: Node) -> String:
			var script := _script_of(id)
			var stuck := _go(farm, id, ROUTES[id].size())
			if stuck != "":
				return stuck
			var save: Dictionary = Offers.new()._saved(farm)
			save.side_state[id].pick = ""
			var loaded: String = farm.farm_from_dict(save)
			if loaded != "" or script.card(farm.side_state[id]).lines != [_line(id, "end")] or script.pick_of(farm) != 0:
				return "An ending without a choice: '%s' %s." % [loaded, farm.side_state[id]]
			for stage: String in script.new().plan:
				for value: float in [0.0, 1.0, 999999.0, 900000.0, 33.3]:
					var row: Dictionary = SideCase.EMPTY.duplicate()
					row.merge({"stage": stage, "value": value, "found": NearlyQuest.HINT}, true)
					var card: Dictionary = script.card(row)
					if card.lines.is_empty() or str(card).contains("<null>") or "{" in "".join(card.lines):
						return "Stage '%s' with %s: %s." % [stage, value, card]
			return ""))


# --- For a guest ----------------------------------------------------------------------

func test_a_guest_does_it_all_and_the_host_checks() -> String:
	for id: String in ROUTES:
		var net := preload("res://tests/test_burrow_coop.gd").new()
		var why: String = net._play(_guest.bind(net, id))
		if why != "":
			return "%s: %s" % [id, why]
	return ""


func _guest(farm: Node, guest: Node, net: RefCounted, id: String) -> String:
	_before(farm, id)
	var who: String = net._id(guest)
	var route: Array = ROUTES[id]
	_stand(farm, who, route[1][2])
	for early: Array in route.slice(1):
		var reply: Variant = net._ask(guest, early[0], [id, early[1]])
		if (reply is Dictionary and reply.ok) or farm.side_state[id].stage != "":
			return "Skipped ahead with %s." % [early]
	for step: Array in route:
		var before: Dictionary = farm.side_state[id].duplicate()
		var tried: Array = []
		farm._walkers().in_area.erase(who)
		tried.append(net._ask(guest, step[0], [id, step[1]]))
		_stand(farm, who, step[2], "aquifer_crawl")
		tried.append(farm.call(step[0], id, step[1], who))
		_stand(farm, who, step[2])
		farm._walkers().in_area[who].pose[0] += 6
		tried.append(farm.call(step[0], id, step[1], who))
		_stand(farm, who, step[2])
		farm._in_transit[who] = 1
		tried.append(farm.call(step[0], id, step[1], who))
		farm._in_transit.erase(who)
		farm._campers[who] = true
		farm._beds().in_bed.append(who)
		tried.append(farm.call(step[0], id, step[1], who))
		farm._beds().in_bed.erase(who)
		farm._campers.erase(who)
		for nth: int in tried.size():
			if tried[nth] is Dictionary and tried[nth].ok:
				return "%s worked from the wrong place, number %d." % [step, nth]
		if farm.side_state[id] != before:
			return "%s from the wrong place changed the row." % [step]
		var reply: Variant = net._ask(guest, step[0], [id, step[1]])
		if not reply is Dictionary or not reply.ok or farm.side_state[id].stage != step[3] or farm.side_state[id].by != who:
			return "The guest's %s gave %s." % [step, reply]
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state[id] == farm.side_state[id]):
			return "The guest missed the change after %s." % [step]
	var late: Node = net._join()
	if late == null or late.commands.state.side_state[id] != farm.side_state[id]:
		return "Somebody who joins later doesn't get the ending."
	return "" if QuestEngine.is_done(guest.commands.state, id) else "The guest missed the ending."


## The host and a guest each measure a wheel, and both count.
func test_two_players_share_the_wheels() -> String:
	var net := preload("res://tests/test_burrow_coop.gd").new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var id: String = NightVisitorQuest.ID
		_before(farm, id)
		var stuck := _go(farm, id, 3)
		_stand(farm, HOST, "barrow")
		_stand(farm, net._id(guest), "hut")
		var mine: Dictionary = farm.side_read(id, 1)
		net._host_sync.send_farm()
		net._both(func() -> bool: return guest.commands.state.side_state[id] == farm.side_state[id])
		var theirs: Variant = net._ask(guest, &"side_read", [id, 2])
		return "" if stuck == "" and mine.ok and theirs is Dictionary and theirs.ok and farm.side_state[id].stage == "door" else "%s %s %s" % [stuck, mine, theirs])


# --- In the village ---------------------------------------------------------------------

## The village with quest `id` offered and its person not met yet.
func _in_village(id: String, dim: Vector2i, body: Callable) -> String:
	var held := SaveGame.snapshot()
	var yard := Yard.new()
	var root: Window = yard._tree().root
	var kept: Array = [root.size, root.content_scale_size, root.content_scale_aspect, Controls.last_device, GameState.player_places.duplicate(true), GameClock.elapsed_days]
	var why: String = await yard._held(func() -> String:
		root.size = dim
		GameSettings.fill(root)
		GameClock.elapsed_days = 5.25
		GameState.side_state = SideCase.clean()
		for each: String in ROUTES:
			GameState.quest_state.erase(each)
		_before(GameState, id)
		_end_earlier(id)
		var config: ConfigFile = GameSettings._config()
		var met: Array = config.get_value("met", GameState.local_player_id, [])
		config.set_value("met", GameState.local_player_id, met.filter(func(person: String) -> bool: return not person.begins_with("nearly:")))
		var village: WalkAreaScene = yard._scene(N.ID, N.CELLS[WHO[id]])
		_stand(GameState, HOST, WHO[id])
		await keys._physics()
		var wrong: String = await body.call(village)
		village.free()
		CoopWalkers.forget()
		config.set_value("met", GameState.local_player_id, met)
		return wrong)
	root.size = kept[0]
	root.content_scale_size = kept[1]
	root.content_scale_aspect = kept[2]
	Controls.last_device = kept[3]
	GameState.player_places = kept[4]
	GameClock.elapsed_days = kept[5]
	return why + SaveGame.restore(held)


func _end_earlier(id: String) -> void:
	for each: String in ROUTES:
		if each == id:
			return
		GameState.side_state[each].merge({"stage": ROUTES[each][-1][3], "pick": ROUTES[each][-1][1], "value": 190.0}, true)


func _use(village: WalkAreaScene, spot: String) -> void:
	village.walker.global_position = village.area.cell_to_world(N.CELLS[spot])
	_stand(GameState, HOST, spot)
	await keys._physics()
	village._interactions["nearly:" + spot][0].call()
	await keys._frames()


## Opens the page at `spot` and presses the buttons. A dictionary in `captions` is something to drag first:
## {"to": where on the paper}. Every new page has to fit, and is kept as a picture when there is a window.
func _press(village: WalkAreaScene, spot: String, captions: Array, mode: String, called: String) -> String:
	await _use(village, spot)
	var stage: String = "-"
	for nth: int in captions.size() + 1:
		var page: SideCardUI = keys._page(village)
		if page == null:
			return "" if nth == captions.size() else "No page for '%s'." % [captions[nth]]
		if GameState.side_state[page.quest].stage != stage:
			stage = GameState.side_state[page.quest].stage
			var cut: String = await keys._fits(page)
			if cut != "":
				return "At '%s': %s" % [stage, cut]
			page._scroll.scroll_vertical = 0
			await _keep("%s_%d_%s_at_%s" % [called, page.get_tree().root.size.x, stage if stage != "" else "ask", spot])
		if nth == captions.size():
			return ""
		if captions[nth] is Dictionary:
			_drag(page, captions[nth].to)
			await keys._frames()
			continue
		var why: String = await keys._use_button(page, captions[nth], mode)
		if why != "":
			return why
		page = keys._page(village)
		for line: String in page._said if page != null else []:
			if line in page._shell.note.text:
				return "The page says '%s' twice." % line
	return ""


## A real press, move and release on the paper.
func _drag(page: SideCardUI, to: Vector2) -> void:
	var paper: Control = page._drawn._paper
	page._scroll.ensure_control_visible(paper)
	var root: Window = page.get_tree().root
	for part: Array in [[Vector2(40, 60), 1], [to, 0], [to, -1]]:
		var at: Vector2 = root.get_final_transform() * (paper.get_global_transform_with_canvas() * part[0])
		var event: InputEventMouse = InputEventMouseMotion.new() if part[1] == 0 else InputEventMouseButton.new()
		if event is InputEventMouseButton:
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = part[1] == 1
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if part[1] >= 0 else 0
		event.position = at
		event.global_position = at
		root.push_input(event)


func _keep(called: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	(Engine.get_main_loop() as SceneTree).root.get_texture().get_image().save_png(ProjectSettings.globalize_path(SHOTS + "page_" + called + ".png"))


func _close(village: WalkAreaScene) -> void:
	var page: SideCardUI = keys._page(village)
	if page != null:
		page.free()


func _says(village: WalkAreaScene, line: String) -> bool:
	return village._hint.text in [line, PlayerText.glue(line)]


## The page where the next step isn't done: where to go, and nothing that the host would refuse from there.
func _only_says(village: WalkAreaScene, line: String) -> String:
	var page: SideCardUI = keys._page(village)
	var left: Array = page._actions.find_children("*", "Button", true, false).filter(func(key: Button) -> bool: return not key.is_queued_for_deletion()) if page else []
	if page == null or page._said != [PlayerText.glue(line)] or not left.is_empty() or not page._drawn.stops().is_empty() or page._number != null:
		return "The page away from the work has %d buttons and says %s." % [left.size(), page._said if page else "nothing"]
	_close(village)
	return ""


## What is done by hand. Each part: the spot, the buttons, and the line on the page afterward when the work goes on elsewhere.
func _parts(id: String, pick: String) -> Array:
	var start := [WHO[id], [_line(id, "start")], "way"]
	var end := [WHO[id] if id != NightVisitorQuest.ID else "hut", [_line(id, pick)], ""]
	match id:
		SunshineQuest.ID:
			return [start, ["mirror", ["+", "+", SunshineQuest.line("degrees", {"n": "40"}), SunshineQuest.line("degrees", {"n": "20"})] \
				+ _times("+", 25) + [_line(id, "open"), _line(id, "why_sun"), _line(id, "why_both")], "way_where"], end]
		TrolleyQuest.ID:
			return [start, ["trolley", [_line(id, "hang_1"), _line(id, "hang_0"), _line(id, "mark"), {"to": Vector2(70 + 40 * 1.9, 136 - 26 * 1.9)}, _line(id, "mark"),
				_line(id, "go"), {"to": Vector2(70 + 70 * 1.9, 60)}, _line(id, "go")], "way_sign"], end]
		TeacupsQuest.ID:
			return [start, ["fan", [_line(id, "worst")] + _times("+", 8) + [_line(id, "worst"), _line(id, "try")] + _times("+", 6)
				+ [_line(id, "try"), _line(id, "why_wind"), _line(id, "why_rhythm")], "way_hang"], end]
	var answer := SideCase.words("answer")
	return [start, ["track", ["+", "+", "+", "+", "9", "0", answer, SideCase.words("clear"), "9", "4", answer, "3", "0", answer], "find"],
		["hut", [], ""], ["hut", [_line(id, "knock")], ""], end]


func _times(caption: String, count: int) -> Array:
	var out: Array = []
	for nth: int in count:
		out.append(caption)
	return out


func test_every_quest_by_hand() -> String:
	var nth: int = 0
	for id: String in ROUTES:
		for run: int in 2:
			var mode: String = ["mouse", "keys", "pad"][nth % 3]
			var why: String = await _in_village(id, SIZES[run], _by_hand.bind(id, _script_of(id).PICKS[nth % 3], mode))
			if why != "":
				return "%s with %s at %s: %s" % [id, mode, SIZES[run], why]
			nth += 1
	return ""


func _by_hand(village: WalkAreaScene, id: String, pick: String, mode: String) -> String:
	var spot: String = ROUTES[id][1][2]
	await _use(village, spot)
	if keys._page(village) != null or not _says(village, _line(id, "ask_first")):
		return "Before anybody asked, the %s said '%s'." % [spot, village._hint.text]
	for part: Array in _parts(id, pick):
		var why: String = await _press(village, part[0], part[1], mode, WHO[id])
		if why != "":
			return why
		if part[2] in ["way", "way_where", "way_sign", "way_hang"]:
			why = _only_says(village, _line(id, part[2]))
			if why != "":
				return why
		_close(village)
		if RoverController.input_blocked:
			return "The player can't walk after closing the page at %s." % part[0]
	if not QuestEngine.is_done(GameState, id) or GameState.side_state[id].pick != pick:
		return "It didn't end: %s." % GameState.side_state[id]
	await _keep("%s_%d_after" % [WHO[id], village.get_tree().root.size.x])
	await _use(village, WHO[id])
	if keys._page(village) != null or not _says(village, _line(id, "after")):
		return "Afterward they said '%s'." % village._hint.text
	return ""


## Everybody has something to say, and the things can be looked at, before and after all four quests.
func test_talks_and_looks() -> String:
	return await _in_village(SunshineQuest.ID, SIZES[0], func(village: WalkAreaScene) -> String:
		for done: bool in [false, true]:
			if done:
				_end_earlier("")
				for id: String in ROUTES:
					GameState.quest_state[id] = {"done": 1}
				GameState.side_changed.emit()
			var heard: Dictionary = {}
			for spot: String in N.CELLS:
				if spot == "mabs" and not done:
					continue  # She asks for help right away.
				for time: int in 3:
					village._hint.text = ""
					await _use(village, spot)
					var said: String = village._hint.text
					if keys._page(village) != null or said == "" or "<null>" in said or "{" in said:
						return "%s said '%s'." % [spot, said]
					heard[said] = true
			if heard.size() < 12:
				return "Only %d things to hear." % heard.size()
		return "")
