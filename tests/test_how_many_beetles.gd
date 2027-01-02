extends RefCounted
## "How Many Brush Beetles?" (slice 1130): the sum, every wrong answer, each ending, saves, a guest at the
## right place and away from it, the beetles and Nettie's corner on the farm, and both page sizes.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/beetle_quest.gd")
const ID: String = Q.ID
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Ground := preload("res://tests/test_groundfall_ui.gd")
const Fit := preload("res://tests/test_which_winter.gd")
const Gifts := preload("res://tests/test_station_gifts.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()


static func _offer(farm: Node) -> void:
	Offers._before_beetles(farm)
	farm.update_quests()
	farm.side_quests()


static func _stand(farm: Node, who: String, at: Vector2 = TryoutCorner.NETTIE_AT) -> void:
	farm._walkers().stand(who, ClaimPatch.ground(at))


## Catches beetle `id` where it is now.
static func _catch(farm: Node, who: String, id: int) -> Dictionary:
	_stand(farm, who, Q.at(id, GameClock.elapsed_days))
	var reply: Dictionary = farm.side_answer(ID, -1.0 - id)
	_stand(farm, who)
	return reply


## Walks the quest as far as `stage`.
static func _reach(farm: Node, who: String, stage: String) -> String:
	_offer(farm)
	_stand(farm, who)
	for step: Callable in [
			func() -> bool: return farm.side_step(ID, "talk").ok,
			func() -> bool: return range(21, 27).all(func(id: int) -> bool: return _catch(farm, who, id).ok),
			func() -> bool: return farm.side_answer(ID, 0.0).ok,
			func() -> bool:
				var ok: bool = farm.side_step(ID, "open").ok
				GameClock.elapsed_days += Q.tune().mix_h / GameClock.HOURS_PER_DAY
				return ok,
			func() -> bool: return range(10, 20).all(func(id: int) -> bool: return _catch(farm, who, id).ok),
			func() -> bool: return farm.side_answer(ID, Q.estimate()).ok,
			func() -> bool: return farm.side_step(ID, "play").ok]:
		if farm.side_state[ID].stage == stage:
			return ""
		if not step.call():
			return "Stuck at '%s' on the way to %s." % [farm.side_state[ID].stage, stage]
	return "" if farm.side_state[ID].stage == stage else "Ended at %s, not %s." % [farm.side_state[ID].stage, stage]


# --- The sum ----------------------------------------------------------------------

func test_the_dots_give_thirty_and_every_beetle_has_a_hook() -> String:
	var t: Dictionary = Q.tune()
	var dots: int = range(1, int(t.caught) + 1).filter(Q.has_dot).size()
	# marked / all = dots / caught.
	var all: float = float(t.marked) * t.caught / dots
	if dots != 2 or all != 30.0 or Q.estimate() != all:
		return "%d dots make %.1f, and the quest says %.1f." % [dots, all, Q.estimate()]
	if Q.COUNT == int(all) or absf(Q.COUNT - all) > 0.2 * all or Q.COUNT > t.hooks:
		return "There are %d beetles, for an estimate of %.0f and %d hooks." % [Q.COUNT, all, t.hooks]
	if not Q.line("unsure").contains("20") or not Q.line("unsure").contains("60"):
		return "One dot more or fewer: " + Q.line("unsure")
	var told: int = int(t.marked) + int(t.caught)
	return "" if Q.line("close").contains("sixteen") and told == 16 else "It took %d catches." % told


func test_beetles_stay_by_their_heaps_and_go_no_faster_than_a_walk() -> String:
	var at_plaza: Dictionary[int, int] = {}
	for id: int in Q.COUNT:
		var heap: int = Q.heap_of(id)
		at_plaza[heap] = at_plaza.get(heap, 0) + 1
		for i: int in 200:
			var days: float = 3.0 + i * 0.0021
			if Q.at(id, days).distance_to(Q.HEAPS[heap]) > 1.6:
				return "Beetle %d is %.2f m from its heap." % [id, Q.at(id, days).distance_to(Q.HEAPS[heap])]
			var second: float = 1.0 / GameClock.DEFAULT_SECONDS_PER_DAY
			if Q.at(id, days).distance_to(Q.at(id, days + second)) > 0.7:
				return "Beetle %d is too quick to catch." % id
			# A guest's clock may be five seconds behind, and the host still takes the catch.
			if Q.at(id, days).distance_to(Q.at(id, days + second * 5.0)) > Q.LAG_M + 0.3:
				return "Beetle %d gets away from a guest." % id
	return "" if at_plaza.size() == Q.HEAPS.size() and at_plaza.values().min() >= 3 else "Beetles at the heaps: %s." % at_plaza


# --- Alone ------------------------------------------------------------------------

func test_every_ending() -> String:
	for pick: String in Q.PICKS:
		var why: String = Solo.new()._with(func(farm: Node, who: String) -> String:
			Offers._before_beetles(farm)
			var before: Array = [farm.credits, farm.lab_xp, farm.quest_point_total(who)]
			var stuck: String = _reach(farm, who, "home")
			if stuck != "":
				return stuck
			if Q.running(farm).size() != 0:
				return "Every beetle should be on the rack."
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != pick or Q.card(row).lines != [reply.line] or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, "rest").ok:
				return "Lost the ending %s." % pick
			if before != [farm.credits, farm.lab_xp - 60, farm.quest_point_total(who) - 1]:
				return "Wrong pay for %s: %s." % [pick, [farm.credits, farm.lab_xp, farm.quest_point_total(who)]]
			var left: Array[int] = Q.running(farm)
			var square: int = left.filter(func(id: int) -> bool: return id < Q.AT_THE_SQUARE).size()
			var others: int = left.size() - square
			var want: Array = {"sweep": [6, 0], "plazas": [2, 8], "rest": [0, 0]}[pick]
			return "" if [square, others] == want else "%s leaves %d at the square and %d elsewhere." % [pick, square, others])
		if why != "":
			return why
	return ""


func test_wrong_plans_say_why_and_leave_the_list() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var stuck: String = _reach(farm, who, "mark")
		if stuck != "":
			return stuck
		var held: Array = range(Q.COUNT).filter(func(id: int) -> bool: return Q.is_caught(farm.side_state[ID], id))
		for pick: int in [1, 2]:
			var clock: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, float(pick))
			var page: Dictionary = Q.card(farm.side_state[ID])
			if reply.ok or reply.line != Q.line("mark_wrong_%d" % pick) or reply.line not in page.lines or page.choices.has(float(pick)):
				return "Plan %d: %s." % [pick, reply]
			if not is_equal_approx(GameClock.elapsed_days - clock, SideCase.WRONG_DAYS):
				return "A wrong plan should cost an hour."
			if farm.side_answer(ID, float(pick)).ok or not is_equal_approx(GameClock.elapsed_days - clock, SideCase.WRONG_DAYS):
				return "The same wrong plan should be free the second time."
			if range(Q.COUNT).filter(func(id: int) -> bool: return Q.is_caught(farm.side_state[ID], id)) != held:
				return "A wrong plan let beetles out of the crate."
		return "" if farm.side_answer(ID, 0.0).ok else "The right plan was refused.")


func test_wrong_numbers_say_why() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var stuck: String = _reach(farm, who, "count")
		if stuck != "":
			return stuck
		for case: Array in [[14.0, "wrong_met"], [16.0, "wrong_sum"], [60.0, "wrong_one_dot"], [20.0, "wrong_three_dots"],
				[12.0, "wrong_twice"], [5.0, "wrong_part"], [29.4, "wrong_low"], [30.6, "wrong_high"], [0.0, "wrong_low"]]:
			var clock: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, case[0])
			if reply.ok or reply.line != Q.line(case[1]) or reply.line not in Q.card(farm.side_state[ID]).lines:
				return "%s: %s." % [case, reply]
			if farm.side_answer(ID, case[0]).ok or not is_equal_approx(GameClock.elapsed_days - clock, SideCase.WRONG_DAYS):
				return "%s should cost one hour, once." % [case]
		# A friend's catch that arrives once the crate is full is no count: no hour, no reason, nothing kept.
		for late: float in [-1.0, -5.0, -27.0]:
			var before: Dictionary = farm.side_state[ID].duplicate()
			var then: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, late)
			if reply.ok or farm.side_state[ID] != before or GameClock.elapsed_days != then or reply.get("line", "") == Q.line("wrong_low"):
				return "A late catch of %s changed something: %s." % [late, reply]
		return "" if farm.side_answer(ID, 30.4).ok and farm.side_state[ID].stage == "hooks" else "30 should be right.")


func test_a_catch_needs_a_beetle_within_reach() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var stuck: String = _reach(farm, who, "first")
		if stuck != "":
			return stuck
		var before: Dictionary = farm.side_state[ID].duplicate()
		_stand(farm, who, Q.at(4, GameClock.elapsed_days) + Vector2(5, 5))
		for value: float in [-5.0, -5.5, -28.0, 0.0, 30.0]:
			if farm.side_answer(ID, value).ok or farm.side_state[ID] != before:
				return "Took %s from too far away." % value
		if not _catch(farm, who, 4).ok or _catch(farm, who, 4).ok:
			return "Each beetle can be caught once."
		for id: int in [0, 18, 19, 26]:  # Both sides of where the bits are kept.
			if not _catch(farm, who, id).ok or not Q.is_caught(farm.side_state[ID], id):
				return "Lost beetle %d." % id
		if Q.caught(farm.side_state[ID]) != 5 or Q.running(farm).size() != Q.COUNT - 5:
			return "Five should be in the crate."
		_catch(farm, who, 7)
		return "" if farm.side_state[ID].stage == "mark" else "Six make the first catch.")


func test_painted_beetles_mix_for_an_hour() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var stuck: String = _reach(farm, who, "loose")
		if stuck != "":
			return stuck
		if not farm.side_step(ID, "open").ok or not Q.is_mixing(farm.side_state[ID]) or Q.running(farm).size() != Q.COUNT:
			return "All should run about now."
		var early: Dictionary = _catch(farm, who, 3)
		if early.ok or not early.line.contains(Q._time(farm.side_state[ID])):
			return "Too early: %s." % early
		GameClock.elapsed_days += 1.0 / GameClock.HOURS_PER_DAY
		var dots: Array[int] = []
		for nth: int in range(1, 11):
			var reply: Dictionary = _catch(farm, who, nth * 2)
			if not reply.ok:
				return "Catch %d: %s." % [nth, reply]
			if reply.line.contains("has a blue dot"):
				dots.append(nth)
		return "" if dots == ([3, 7] as Array[int]) and farm.side_state[ID].stage == "count" else "Dots at %s." % [dots])


# --- Saves ------------------------------------------------------------------------

func test_a_half_full_crate_and_a_hint_are_saved() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var stuck: String = _reach(farm, who, "first")
		for id: int in [2, 17, 25]:
			_catch(farm, who, id)
		for with_hint: bool in [false, true]:
			if with_hint:
				stuck = _finish_to_count(farm, who)
				farm.side_answer(ID, 16.0)
			var before: Dictionary = farm.side_state[ID].duplicate()
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var why: String = farm.farm_from_dict(saved)
			if stuck + why != "" or farm.side_state[ID] != before:
				return "Lost by a reload: %s %s %s." % [stuck, why, farm.side_state[ID]]
			_stand(farm, who)
		return "" if farm.side_answer(ID, 30.0).ok else "Stuck after the reload.")


static func _finish_to_count(farm: Node, who: String) -> String:
	for id: int in [1, 9, 20]:
		_catch(farm, who, id)
	farm.side_answer(ID, 0.0)
	farm.side_step(ID, "open")
	GameClock.elapsed_days += 1.0 / GameClock.HOURS_PER_DAY
	for id: int in 10:
		_catch(farm, who, id)
	return "" if farm.side_state[ID].stage == "count" else "Stuck at %s." % farm.side_state[ID].stage


func test_an_older_save_gets_a_clean_row_and_no_beetles_before_the_offer() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		var why: String = farm.farm_from_dict(saved)
		if why != "" or farm.side_state.get(ID) != SideCase.EMPTY:
			return "An older save needs a clean row. " + why
		if not Q.running(farm).is_empty():
			return "Beetles ran about before anybody asked."
		_offer(farm)
		return "" if Q.running(farm).size() == Q.COUNT else "The offer brings all the beetles.")


# --- A guest ----------------------------------------------------------------------

func test_a_guest_can_do_it_all_and_only_from_the_right_place() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		var who: String = net._id(guest)
		var jobs: Array = [[&"side_step", "talk"]]
		for id: int in [0, 5, 16, 19, 22, 26]:
			jobs.append([&"side_answer", -1.0 - id])
		jobs.append_array([[&"side_answer", 2.0], [&"side_answer", 0.0], [&"side_step", "open"]])
		for id: int in range(11, 21):
			jobs.append([&"side_answer", -1.0 - id])
		jobs.append_array([[&"side_answer", 30.0], [&"side_step", "play"], [&"side_choose", "plazas"]])
		for job: Array in jobs:
			var stage: String = farm.side_state[ID].stage
			var spot: Vector2 = Q.at(-1 - int(job[1]), GameClock.elapsed_days) if stage in Q.CATCHING and job[0] == &"side_answer" else TryoutCorner.NETTIE_AT
			var fault: String = _not_from_elsewhere(farm, guest, who, job, spot)
			if fault != "":
				return fault
			net._walk(who, spot)
			var reply: Variant = net._ask(guest, job[0], [ID, job[1]])
			var row: Dictionary = farm.side_state[ID]
			var wrong: bool = stage == "mark" and job[1] is float and job[1] == 2.0
			if not reply is Dictionary or reply.ok == wrong or row.by != who:
				return "Host missed %s at %s: %s" % [job, stage, reply]
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "The guest's copy missed %s." % [job]
			if row.stage == "second" and Q.is_mixing(row):
				GameClock.elapsed_days = row.wait_until
		return "" if farm.side_state[ID].pick == "plazas" and QuestEngine.is_done(farm, ID) else "Lost the guest's choice.")


func _not_from_elsewhere(farm: Node, guest: Node, who: String, job: Array, spot: Vector2) -> String:
	var args: Array = [ID, job[1]]
	var before: Dictionary = farm.side_state[ID].duplicate()
	for away: String in ["home", "transit", "camp"]:
		net._walk(who, Vector2.ZERO if away == "home" else spot)
		if away == "transit":
			farm._in_transit[who] = 1
		if away == "camp":
			farm._campers[who] = true
			farm._beds().in_bed.append(who)
		var bad: Variant = farm.callv(job[0], args + [who]) if away == "camp" else net._ask(guest, job[0], args)
		farm._in_transit.erase(who)
		farm._campers.erase(who)
		farm._beds().in_bed.erase(who)
		if not bad is Dictionary or bad.ok or farm.side_state[ID] != before:
			return "Accepted %s from %s." % [job, away]
	return ""


# --- On the farm ------------------------------------------------------------------

func _start() -> void:
	GameState.side_state = SideCase.clean()
	_offer(GameState)


func test_the_real_way_through_it_with_e() -> String:
	return await Ground.new()._on_the_farm(_by_hand, _start)


func _by_hand(world: RefCounted, farm: Node) -> String:
	var root: Window = world._tree().root
	var corner := farm.find_child("TryoutCorner", true, false) as TryoutCornerProps
	if corner == null or not corner.nettie.is_visible_in_tree():
		return "Nettie isn't at her corner."
	var pages := preload("res://tests/test_side_card_ui.gd").new()
	pages.root = root
	await world._stand(TryoutCorner.NETTIE_AT + Vector2(-0.6, 1.2))
	if world._verb(farm) != "Talk to Nettie":
		return "At Nettie the prompt is '%s'." % world._verb(farm)
	root.push_input(world._press(KEY_E))
	await world._frames(4)
	var page := farm.get_child(-1) as SideCardUI
	if page == null or page.quest != ID:
		return "E should open Nettie's page."
	pages._press(KEY_DOWN)
	pages._press(KEY_ENTER)
	await world._frames(3)
	if GameState.side_state[ID].stage != "first":
		return "Her page did not start the quest."
	page._close.pressed.emit()
	await world._frames(2)
	for id: int in [0, 1, 2, 3, 15, 24]:
		for i: int in 200:  # It may have to walk back to its heap first.
			if corner.beetles.modes[id] == "run" and corner.beetles.beetles[id].position.distance_to(corner.beetles._spot(id)) < 0.5:
				break
			await world._frames(1)
		await world._stand(Q.at(id, GameClock.elapsed_days))
		var aimed: Dictionary = farm.verb_target()
		if aimed.get("verb") != "Catch the beetle" or aimed.get("tryout", -1) < 0:
			return "Beside beetle %d the prompt is %s." % [id, aimed]
		root.push_input(world._press(KEY_E))
		await world._frames(3)
		if not Q.is_caught(GameState.side_state[ID], aimed.tryout):
			return "E did not catch beetle %d." % aimed.tryout
	if GameState.side_state[ID].stage != "mark" or corner.beetles.crated.size() != 6:
		return "Six beetles should be in the crate: %s." % [corner.beetles.crated]
	if not str(world._log(farm)).contains(Q.line("full_first")):
		return "The log should send the player to Nettie."
	return ""


func test_beetles_come_home_and_the_dust_goes() -> String:
	return await Ground.new()._on_the_farm(_home, _start)


func _home(world: RefCounted, farm: Node) -> String:
	var corner := farm.find_child("TryoutCorner", true, false) as TryoutCornerProps
	var beetles: BrushBeetles = corner.beetles
	if beetles.modes.count("run") != Q.COUNT or not beetles._heaps.all(func(heap: Node3D) -> bool: return heap.visible):
		return "While she asks, every beetle runs about its heap."
	GameState.side_state[ID].merge({"stage": "hooks"}, true)
	GameState.side_changed.emit()
	if not corner._many.visible or corner._few.visible:
		return "Nettie has put up forty hooks."
	GameState.side_state[ID].merge({"stage": "home"}, true)
	GameState.side_changed.emit()
	if beetles.modes.count("rack") != Q.COUNT or beetles._heaps.any(func(heap: Node3D) -> bool: return heap.visible):
		return "All the beetles should run home and the dust be gone."
	for i: int in 400:
		beetles._process(0.05)
	var places: Dictionary[Vector3, int] = {}
	for id: int in Q.COUNT:
		var at: Vector3 = beetles.beetles[id].position
		if at.distance_to(corner.rack_slot(beetles._hooks[id]).origin) > 0.01 or places.has(at):
			return "Beetle %d has no hook of its own after 20 s: %s." % [id, at]
		places[at] = id
	for pick: String in Q.PICKS:
		GameState.side_state[ID].merge({"stage": "chosen", "pick": pick}, true)
		GameState.side_changed.emit()
		if beetles.modes.count("run") != Q.running(GameState).size() or beetles._heaps.any(func(heap: Node3D) -> bool: return heap.visible):
			return "%s: %d run about." % [pick, beetles.modes.count("run")]
	await world._stand(TryoutCorner.NETTIE_AT + Vector2(-0.6, 1.2))
	return ""


## The corner and the heaps stand clear of lamps, signs, rounds, the truck, roads and the other gifts.
func test_nothing_is_in_anybodys_way() -> String:
	return in_the_way([["Nettie", TryoutCorner.NETTIE_AT, 0.35], ["the bench", TryoutCorner.BENCH, 0.75], ["the crate", TryoutCorner.CRATE, 0.7], ["the rack", TryoutCorner.RACK, 0.95]],
		range(Q.HEAPS.size()).map(func(heap: int) -> Array: return ["the beetles round %s" % Q.HEAPS[heap], Q.HEAPS[heap], _circle_of(heap)]))


## How far from the middle of `heap` its beetles really come in a whole day, with half a beetle more.
static func _circle_of(heap: int) -> float:
	var out: float = 0.0
	for id: int in range(Q.COUNT).filter(func(one: int) -> bool: return Q.heap_of(one) == heap):
		for i: int in 2000:
			out = maxf(out, Q.at(id, i / 2000.0).distance_to(Q.HEAPS[heap]))
	return out + 0.15 * BrushBeetles.RUN_SCALE


## Every [name, spot, half width] in `things` against what already stands there. The ones in `low` may be walked over.
static func in_the_way(things: Array, low: Array = []) -> String:
	var gifts := Gifts.new()
	var problems: PackedStringArray = []
	var posts: Array[Array] = []
	for plaza: Dictionary in StationLayout.plazas():
		for at: Vector2 in StationPlazas.lamp_spots(plaza) + DrawnPosts.plaza_lamps(plaza):
			posts.append(["a lamp", at, 0.35])
		posts.append(["a sign", StationPlazas.sign_at(plaza), 0.5])
		posts.append(["a sign", DrawnPosts.plaza_sign(plaza), 0.5])
	for lamp_id: StringName in RoadLamps.lamp_ids():
		for at: Vector2 in RoadLamps.spots(lamp_id) + DrawnPosts.lamps(lamp_id):
			posts.append(["a road lamp", at, 0.35])
	for entry: Dictionary in ExitSignposts.signs():
		posts.append(["a signpost", entry["at"], 0.8])
		posts.append(["a signpost", DrawnPosts.exit_sign(entry), 0.8])
	for stop: Dictionary in CoffeeTruck.stops():
		posts.append(["a timetable", stop["post"], 0.5])
		posts.append(["the truck's hatch", stop["hatch"], 1.0])
	for at: Vector2 in CoffeeTruck.loop_points():
		posts.append(["the coffee truck", at, CoffeeTruck.width_m() * 0.5 + 0.2])
	var rounds: Array[Array] = []
	for id: String in NpcRounds.ids():
		for i: int in floori(NpcRounds.route_length(id) / 0.5):
			var spot: Dictionary = NpcRounds.point_at(id, i * 0.5)
			if spot["zone"] == NpcRounds.FARM:
				rounds.append([id, spot["at"], 0.5])
	for thing: Array in things + low:
		for post: Array in posts if thing in low else posts + rounds:
			if thing[1].distance_to(post[1]) < thing[2] + post[2]:
				problems.append("%s is %.2f m from %s at %s." % [thing[0], thing[1].distance_to(post[1]), post[0], post[1]])
	for row: Array in gifts._grounds():
		for thing: Array in things + low:
			if Gifts._gap(row[1], thing[1]) < thing[2]:
				problems.append("%s stands in %s." % [thing[0], row[0]])
	return "\n".join(problems.slice(0, 12))


func test_every_road_through_the_square_stays_open() -> String:
	return await Ground.new()._on_the_farm(func(world: RefCounted, farm: Node) -> String:
		for i: int in 3:
			await world._tree().physics_frame
		var corner := farm.find_child("TryoutCorner", true, false) as TryoutCornerProps
		var space: PhysicsDirectSpaceState3D = corner.get_world_3d().direct_space_state
		for solid: StaticBody3D in corner._solids:
			if solid.collision_layer != 1:
				return "%s isn't solid." % solid.get_parent().name
		var why: String = roads_open(space)
		if why != "":
			return why
		# Nettie, the crate and the bench can all be walked up to from the middle of the square.
		var on := Vector2(6.5, 31.0)
		while on.distance_to(TryoutCorner.NETTIE_AT) > 1.9:
			on = on.move_toward(TryoutCorner.NETTIE_AT + Vector2(-0.3, 1.9), 0.2)
			if not ErrandPath.is_free(space, on):
				return "The way to Nettie is blocked at %s." % on
			if on.distance_to(TryoutCorner.NETTIE_AT + Vector2(-0.3, 1.9)) < 0.05:
				break
		return "", _start)


## Every half metre of road within 9 m of the middle of Station Square can be walked.
static func roads_open(space: PhysicsDirectSpaceState3D, middle := Vector2(6, 32)) -> String:
	var walked: int = 0
	for line: Array in PathNetwork.lines():
		for i: int in line.size() - 1:
			for step: int in ceili((line[i] as Vector2).distance_to(line[i + 1]) / 0.5):
				var at: Vector2 = (line[i] as Vector2).move_toward(line[i + 1], step * 0.5)
				if at.distance_to(middle) > 9.0:
					continue
				walked += 1
				if not ErrandPath.is_free(space, at):
					return "The road is blocked at %s." % at
	return "" if walked > 10 else "Only %d steps of road." % walked


# --- The page ---------------------------------------------------------------------

func test_pages_fit_at_both_sizes() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var held: Array = [root.size, root.content_scale_size, Input.emulate_mouse_from_touch]
	Input.emulate_mouse_from_touch = true
	var why: String = await Ground.new()._on_the_farm(_pages, _start)
	root.size = held[0]
	root.content_scale_size = held[1]
	Input.emulate_mouse_from_touch = held[2]
	return why


func _pages(world: RefCounted, farm: Node) -> String:
	var root: Window = world._tree().root
	await world._stand(TryoutCorner.NETTIE_AT + Vector2(-0.6, 1.2))
	var mouse := preload("res://tests/test_side_card_ui.gd").new()
	mouse.root = root
	var touch := preload("res://tests/test_press_once.gd").new()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = size
		root.content_scale_size = GameSettings.units_for(size)
		SideCardUI.open_for(farm, ID, Q.card)
		var page := farm.get_child(-1) as SideCardUI
		for sample: Array in [["", 0.0, 0], ["first", 7.0, 0], ["mark", 63.0, Q.SLIPS[0]], ["loose", 63.0, 0], ["second", 1023.0, 0],
				["count", 14.0, 1], ["count", 29.0, 1], ["hooks", 0.0, 0], ["home", 0.0, 0], ["chosen", 0.0, 0], ["hooks", 0.0, 0]]:
			# A finished quest takes no more answers, and the bell is rung below.
			if sample[0] == "hooks":
				GameState.quest_state[ID].done = -1
				GameState.quest_state[ID].steps_done.clear()
			GameState.side_state[ID].merge({"stage": sample[0], "value": sample[1], "found": sample[2], "pick": "plazas" if sample[0] == "chosen" else ""}, true)
			GameState.side_changed.emit()
			var late: String = await PhonePages._until_the_phone_looks([page])
			if late != "":
				return "%s %s: %s" % [size, sample, late]
			var why: String = reason_in_view(page) if sample[2] != 0 else ""
			if why == "":
				why = await Fit.new()._fits(page, false)
			if why != "":
				return "%s %s: %s" % [size, sample, why]
		while Time.get_ticks_msec() < page._hold_until:  # A page that has just changed takes no press yet.
			await world._frames(1)
		for stop: Control in page._stops:
			if stop is Button and stop.text == PlayerText.glue(Q.line("ring")):
				if size.x == 844:
					touch._tap(stop)
				else:
					mouse._click(stop)
				break
		await world._frames(4)
		if GameState.side_state[ID].stage != "home":
			return "Could not ring the bell at %s." % size
		page.free()
	return ""


## The reason for a wrong answer is on the page whole as soon as it is there.
static func reason_in_view(page: SideCardUI) -> String:
	var view: Rect2 = page._scroll.get_global_rect()
	for label: Node in page._lines.get_children():
		if label is Label and label.text == PlayerText.glue(page.describe.call(GameState.side_state[page.quest].duplicate()).explanation):
			if label.size.x < 200.0:
				return "The words have only %d px of width." % label.size.x
			return "" if view.grow(1.0).encloses(label.get_global_rect()) else "The reason is at %s, and the page shows %s from %d." % [label.get_global_rect(), view, page._scroll.scroll_vertical]
	return "No reason on the page."


func test_nettie_talks_when_there_is_nothing_to_do() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if TryoutCorner.page_for(farm) != "" or TryoutCorner.small_talk(farm) == "":
			return "Before her first quest she makes small talk."
		var stuck: String = _reach(farm, who, "home")
		if stuck != "" or TryoutCorner.page_for(farm) != ID:
			return stuck + " Her page belongs to the beetles."
		farm.side_choose(ID, "rest")
		return "" if TryoutCorner.page_for(farm) != ID else "The beetles are finished.")
