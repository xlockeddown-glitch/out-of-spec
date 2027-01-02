extends RefCounted

const Q := preload("res://scripts/quest/flag_rope_quest.gd")
const ID := Q.ID
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const ZONE := PolarDepth.ZONE
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_tape_math() -> String:
	var t: Dictionary = DataManager.get_value(&"side_quests", "steel_tape")
	var degrees: float = t.true_c - t.cold_c
	var mm: float = t.reading_m / t.reference_m * t.mm_per_degree * degrees
	var distance: float = t.reading_m - mm / 1000
	if degrees != 100 or t.true_c != 20 or not is_equal_approx(mm, 115) or not is_equal_approx(distance, 99.885):
		return "The cold measurement changed."
	if Q.span() != distance or not is_equal_approx(Q.shortage(), mm) or not Q.line("example").contains("11.5 mm"):
		return "The calculation or worked line disagrees with the label."
	for reading: String in ["115 mm", "11.5 cm", "99.885 m", "100 m"]:
		if not Q.line("result").contains(reading):
			return "Missing " + reading
	return ""

func test_both_gates() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_rope(farm)
		farm.zones_unlocked.erase(ZONE)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the Polar Caps opened."
		farm.zones_unlocked.append(ZONE)
		farm.quest_state.erase(TuneQuest.ID)
		farm.side_state[TuneQuest.ID] = SideCase.EMPTY.duplicate()
		farm.side_quests()
		return "Offered before the tune." if farm.quest_state.has(ID) else "")

func _arrive(farm: Node, who: String, at: Vector3 = Q.post()) -> void:
	farm.player_places[who] = [ZONE, 0]
	farm.rover_zone = ZONE
	farm.rover_transforms[farm.TUNNEL_ROVER] = farm.TUNNEL_START
	farm._walkers().out.erase(who)
	farm._walkers().in_zone[who] = {"zone": ZONE, "depth": 0, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}

func _start(farm: Node, who: String) -> bool:
	Offers._before_rope(farm)
	farm.side_quests()
	farm._walkers().stand(who, Vector3(EchoCase.NANA_AT.x, 0, EchoCase.NANA_AT.y))
	if not farm.side_step(ID, "talk", who).ok:
		return false
	_arrive(farm, who)
	return farm.side_step(ID, "open", who).ok and not farm.side_read(ID, 0, who).ok \
		and farm.side_read(ID, Q.PULL, who).ok and farm.side_read(ID, 0, who).ok

## From the far end of the red stretch back to the striped post, with the hood pulled low.
func _walk(farm: Node, who: String) -> bool:
	_arrive(farm, who, Q.Rope.red_end())
	var ok: bool = farm.side_answer(ID, Q.WALK, who).ok
	_arrive(farm, who)
	return ok

## The quest from wherever it is to the end, played by `who`.
func _finish(farm: Node, who: String) -> String:
	_arrive(farm, who)
	var row: Dictionary = farm.side_state[ID]
	if row.stage == "hung":
		for i: int in [Q.PULL, 0, 1]:
			if not farm.side_state[ID].found & (1 << i) and not farm.side_read(ID, i, who).ok:
				return "No reading %d." % i
		if not farm.side_answer(ID, Q.SHORT, who).ok:
			return "No reason."
	if farm.side_state[ID].stage == "why" and not farm.side_answer(ID, 115.0, who).ok:
		return "No length."
	if farm.side_choose(ID, "knot", who).ok:
		return "Tied off before the walk."
	if not Q.hooded(farm, who) and not _walk(farm, who):
		return "No walk."
	return "" if farm.side_choose(ID, "knot", who).ok and QuestEngine.is_done(farm, ID) else "No end."

func test_a_second_hood_stays_down_on_the_first_walker() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _start(farm, who):
			return "Could not start."
		farm.side_state[ID].merge({"stage": "worked", "found": Q.BOTH, "value": 115.0}, true)
		CoopSession.players.append("pal")
		var both := _walk(farm, who) and _walk(farm, "pal") and Q.hooded(farm, "pal") and Q.hooded(farm, who)
		# The second one wanders off. The first is back at the post and can still finish.
		_arrive(farm, "pal", Q.Rope.red_end())
		var done: bool = farm.side_choose(ID, "knot", who).ok
		CoopSession.players.erase("pal")
		if not both:
			return "Both walkers should still have their hoods down."
		return "" if done else "The first walker could not finish.")

func test_a_save_from_before_the_walk_can_be_finished() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _start(farm, who):
			return "Could not start."
		var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		for row: Array in [["hung", 0, 0.0], ["hung", 1, 0.0], ["hung", 2, 0.0], ["hung", 3, 0.0], ["hung", 3 | Q.HINT, Q.LONG],
				["why", 3, Q.SHORT], ["why", 3 | Q.HINT, 20.0], ["worked", 3, 115.0]]:
			var saved := old.duplicate(true)
			saved.side_state[ID].merge({"stage": row[0], "found": row[1], "value": float(row[2])}, true)
			var copy := Solo.State.new()
			copy._set_up_farm(431)
			copy.walkers_node = farm.walkers_node
			var why: String = copy.farm_from_dict(saved)
			if why == "" and copy.side_state[ID] != saved.side_state[ID]:
				why = "The row changed."
			if why == "":
				why = _finish(copy, who)
			copy.free()
			if why != "":
				return "%s: %s" % [row, why]
		return "")

func test_only_the_walker_picks_and_a_friend_can_take_over() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _start(farm, who):
			return "Could not start."
		farm.side_state[ID].merge({"stage": "worked", "found": Q.BOTH, "value": 115.0}, true)
		CoopSession.players.append("pal")
		var why := _walk_together(farm, who)
		CoopSession.players.erase("pal")
		farm.side_state[ID].by = "pal"
		if why == "" and not farm.side_choose(ID, "knot", who).ok:
			why = "Nobody could finish after the walker left the game."
		return why)

func _walk_together(farm: Node, who: String) -> String:
	_arrive(farm, "pal")
	_arrive(farm, who)
	if farm.side_answer(ID, Q.WALK, who).ok or farm.side_state[ID].found & Q.WALKING:
		return "The walk began at the near end."
	if not _walk(farm, who) or not Q.hooded(farm, who) or Q.hooded(farm, "pal") or GameClock.elapsed_days != 5:
		return "The wrong hood is down, or the walk cost time."
	_arrive(farm, who, Q.Rope.red_end())
	var early: bool = farm.side_choose(ID, "knot", who).ok
	if early or farm.side_choose(ID, "knot", "pal").ok or farm.side_state[ID].stage != "worked":
		return "Tied off before the walker came back."
	_arrive(farm, who)
	if not _walk(farm, "pal") or not Q.hooded(farm, "pal"):
		return "The friend could not take a turn."
	return ""

func test_the_friend_measures_while_the_other_holds() -> String:
	var held: Dictionary = GameState.side_state[ID]
	var me: String = GameState.local_player_id
	var why := ""
	GameState.side_state[ID] = SideCase.EMPTY.merged({"stage": "hung", "found": Q.PULLED, "by": me}, true)
	var row: Dictionary = GameState.side_state[ID]
	if Q.card(row).lines != [Q.line("hitched")] or Q.card(row).choices != {0: Q.line("ruler")}:
		why = "Someone alone should use the peg."
	CoopSession.players.append("pal")
	if Q.card(row).lines != [Q.line("holding")] or Q.card(row).choices != {0: Q.line("ruler_self")}:
		why = "The one with the rope has full hands."
	row.by = "pal"
	if Q.card(row).lines != [Q.line("held")] or Q.card(row).choices != {0: Q.line("ruler")}:
		why = "The friend should measure."
	CoopSession.players.erase("pal")
	GameState.side_state[ID] = held
	for key: String in ["warm", "wool", "label", "slack", "cold", "tight", "holding"]:
		for word: String in ["short", "shrink", "kitchen"]:
			if Q.line(key).contains(word):
				why = "'%s' gives the reason away." % key
	return why

func test_all_endings_and_tolerance() -> String:
	for i: int in 3:
		var why: String = Solo.new()._with(func(farm: Node, who: String) -> String:
			if not _start(farm, who) or not farm.side_read(ID, 1).ok or not farm.side_answer(ID, Q.SHORT).ok:
				return "Could not take the readings."
			var before: Array = [farm.credits, farm.lab_xp + 80, QuestEngine.points_of(farm, who) + 1]
			var pick: String = Q.PICKS[i]
			var value: float = [113.0, 115.0, 117.0][i]
			if not farm.side_answer(ID, value).ok or farm.side_state[ID].stage != "worked":
				return "Rejected %s mm." % value
			if not _walk(farm, who):
				return "Could not follow the rope."
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != pick or row.stage != "tied" or reply.line != Q.line("tied_" + pick):
				return "Wrong ending for " + pick
			if not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, pick).ok or GameClock.elapsed_days != 5:
				return "Did not finish exactly once for free."
			return "" if before == [farm.credits, farm.lab_xp, QuestEngine.points_of(farm, who)] else "Wrong payout.")
		if why != "":
			return why
	return ""

func test_wrong_answers_and_readings() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _start(farm, who) or farm.side_answer(ID, Q.SHORT).ok or not farm.side_read(ID, 1).ok:
			return "Both readings must come first."
		for miss: float in [Q.LONG, Q.COUNT, 112.99, 117.01]:
			if miss == 112.99 and not farm.side_answer(ID, Q.SHORT).ok:
				return "Could not retry."
			var before: float = GameClock.elapsed_days
			var stage: String = farm.side_state[ID].stage
			var key: String = {Q.LONG: "long_hint", Q.COUNT: "count_hint", 112.99: "low", 117.01: "high"}[miss]
			for attempt: int in 2:
				var reply: Dictionary = farm.side_answer(ID, miss)
				var row: Dictionary = farm.side_state[ID]
				if reply.ok or row.stage != stage or reply.line != Q.line(key) or not Q.card(row).lines.has(reply.line):
					return "Missing explanation for %s." % miss
				if not is_equal_approx(GameClock.elapsed_days - before, SideCase.WRONG_DAYS):
					return "Wrong time charge."
		return "" if farm.side_answer(ID, 115).ok else "Could not correct the length.")

func test_wrong_place() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _start(farm, who):
			return "Could not hang the rope."
		var walkers: Node = farm._walkers()
		farm.player_places[who] = [ZONE, 1]
		if farm.side_read(ID, 1).ok:
			return "Read below the hub."
		farm.player_places[who] = [ZONE, 0]
		walkers.in_area[who] = {"area": PolarCrawl.ID}
		if farm.side_read(ID, 1).ok:
			return "Read from the drill hut."
		walkers.in_area.clear()
		walkers.in_zone[who].pose[0] += 20
		if farm.side_read(ID, 1).ok or farm.side_state[ID].found != 1 | Q.PULLED:
			return "Used the parked rover instead of the walker."
		walkers.in_zone.clear()
		if farm.side_read(ID, 1).ok:
			return "Read from the rover where it arrives."
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Q.post() + Vector3(-2, 0, 0))
		return "" if farm.side_read(ID, 1).ok else "The rover was in reach.")

## Every part of the task at the post is refused, and nothing changes.
func test_no_work_while_asleep_or_away() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _start(farm, who):
			return "Could not hang the rope."
		var tasks := [["asked", "side_step", "open"], ["hung", "side_read", 1], ["hung", "side_answer", Q.SHORT],
			["why", "side_answer", 115.0], ["worked", "side_choose", "knot"]]
		var away := {
			"camping": [func() -> void: farm._campers[who] = true; farm._beds().in_bed.append(who),
				func() -> void: farm._campers.erase(who); farm._beds().in_bed.erase(who)],
			"on the way between zones": [func() -> void: farm._in_transit[who] = 1, func() -> void: farm._in_transit.erase(who)],
			"in the ice caves": [func() -> void: farm.player_places[who] = [IceDepth.ZONE, 0], func() -> void: farm.player_places[who] = [ZONE, 0]],
			"with the rover elsewhere": [func() -> void: farm.rover_zone = IceDepth.ZONE, func() -> void: farm.rover_zone = ZONE],
		}
		var on_foot: Dictionary = farm._walkers().in_zone[who]
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Q.post() + Vector3(-2, 0, 0))
		var open: Dictionary = farm.quest_state.duplicate(true)
		for driving: bool in [false, true]:
			farm.quest_state = open.duplicate(true)
			farm._walkers().in_zone.erase(who)
			if not driving:
				farm._walkers().in_zone[who] = on_foot
			for task: Array in tasks:
				var row: Dictionary = farm.side_state[ID]
				row.merge({"stage": task[0], "pick": "", "by": who,
					"found": 1 if task[1] == "side_read" else Q.BOTH | Q.WALKING if task[0] == "worked" else 3}, true)
				for where: String in away:
					away[where][0].call()
					var before: Array = [farm.side_state.duplicate(true), GameClock.elapsed_days]
					var reply: Dictionary = farm.call(task[1], ID, task[2], who)
					away[where][1].call()
					if reply.ok or reply.line != Q.line("go") or before != [farm.side_state, GameClock.elapsed_days]:
						return "Accepted %s while %s, driving: %s." % [task[1], where, driving]
				var here: Dictionary = farm.call(task[1], ID, task[2], who)
				if not here.ok:
					return "Refused %s at the post, driving: %s. %s" % [task[1], driving, here.line]
		return "")

func test_a_negative_length_gets_a_plain_answer() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _start(farm, who):
			return "Could not hang the rope."
		farm.side_state[ID].merge({"stage": "why", "found": 3}, true)
		for value: float in [-115.0, -20.0, Q.SHORT, Q.LONG, Q.COUNT]:
			var before: Dictionary = farm.side_state[ID].duplicate(true)
			var reply: Dictionary = farm.side_answer(ID, value)
			if reply.ok or reply.line != Q.line("negative") or not reply.line.contains("above zero"):
				return "%s got: %s" % [value, reply.line]
			if before != farm.side_state[ID] or GameClock.elapsed_days != 5:
				return "A negative number changed the task or cost time."
		return "" if farm.side_answer(ID, 115.0).ok else "Could not enter the length afterward.")

## The label's two numbers are needed again after a wrong guess.
func test_hints_leave_the_card_readable() -> String:
	for case: Array in [["hung", Q.LONG], ["hung", Q.COUNT], ["why", 20.0], ["why", 300.0]]:
		var row := SideCase.EMPTY.duplicate()
		row.merge({"stage": case[0], "found": 3}, true)
		var plain: Array = Q.card(row).lines
		row.merge({"found": 3 | Q.HINT, "value": case[1]}, true)
		var lines: Array = Q.card(row).lines
		if lines != [Q.hint(case[1])] + plain:
			return "The hint for %s replaced part of the card." % case[1]
		if case[0] == "hung" and not (lines.has(Q.line("label")) and Q.line("label").contains("20 °C") and Q.line("label").contains("1.15 mm")):
			return "The tape's label is gone."
	return ""

const LANE := Rect2(-4.9, 8.0, 6.8, 22.0)
const CLEAR_M := 3.3
const LOOKS := ["asked", "", "knot", "pompom", "pocket"]

## Half the size of a stitch along the world's axes.
static func _reach(pose: Transform3D) -> Vector3:
	var b := pose.basis
	return Vector3(Vector3(b.x.x, b.y.x, b.z.x).length(), Vector3(b.x.y, b.y.y, b.z.y).length(), Vector3(b.x.z, b.y.z, b.z.z).length()) * 0.5

func test_the_rover_always_has_a_clear_way_in() -> String:
	var saved: int = GameState.world_seed
	var why := ""
	var seen: Dictionary = {}
	for world: int in range(1, 100):
		var plan := ZoneDepth.hub_variant(ZONE, world)
		if seen.has(plan):
			continue
		seen[plan] = true
		GameState.world_seed = world
		for look: String in LOOKS:
			var rope := PolarHub.Rope.new()
			rope._shown = look
			rope._build(look if look in Q.PICKS else "")
			for pose: Transform3D in rope._poses:
				var half := _reach(pose)
				if pose.origin.y - half.y > CLEAR_M:
					continue
				var box := Rect2(pose.origin.x - half.x, pose.origin.z - half.z, half.x * 2, half.z * 2)
				var from := Vector2(GameState.TUNNEL_START.origin.x, GameState.TUNNEL_START.origin.z)
				if LANE.intersects(box) or from.distance_to(Vector2(pose.origin.x, pose.origin.z)) < 3:
					why = "Layout %d, look '%s': something stands in the way in at %s." % [plan, look, pose.origin]
			rope.free()
	GameState.world_seed = saved
	return why if seen.size() == PolarDepth.HUB_PLANS.size() else "Missed a hub layout."

func test_saves() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _start(farm, who):
			return "Could not start."
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var copy := Solo.State.new()
		copy._set_up_farm(431)
		copy.walkers_node = farm.walkers_node
		var why: String = copy.farm_from_dict(saved.duplicate(true))
		if why == "":
			_arrive(copy, who)
			if copy.side_state[ID] != farm.side_state[ID] or not copy.side_read(ID, 1).ok or not copy.side_answer(ID, Q.SHORT).ok:
				why = "Could not resume with one reading."
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		if why == "":
			why = copy.farm_from_dict(saved)
			if why == "" and copy.side_state.get(ID) != SideCase.EMPTY:
				why = "An older save needs a fresh row."
		copy.free()
		return why)

func test_guest_answers_at_the_post() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		if not _start(farm, who) or not net._see([guest]) or not net._ask(guest, &"side_read", [ID, 1]).ok:
			return "The guest could not read the tape."
		for task: Array in [[Q.SHORT, "why"], [115.0, "worked"]]:
			net._see([guest])
			var reply: Variant = net._ask(guest, &"side_answer", [ID, task[0]])
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row.stage != task[1] or row.by != who or row.value != task[0]:
				return "Host missed the guest's answer at %s." % [task[1]]
		_arrive(farm, who, Q.Rope.red_end())
		net._see([guest])
		var hood: Variant = net._ask(guest, &"side_answer", [ID, Q.WALK])
		var copy: Node = guest.commands.state
		if not (hood is Dictionary and hood.ok) or not Q.hooded(farm, who) or not net._both(func() -> bool: return Q.hooded(copy, who)):
			return "The guest could not pull the hood down."
		_arrive(farm, who)
		net._see([guest])
		var tied: Variant = net._ask(guest, &"side_choose", [ID, "pompom"])
		if not (tied is Dictionary and tied.ok):
			return "The guest could not finish."
		return "" if net._both(func() -> bool: return copy.side_state[ID] == farm.side_state[ID]) else "Guest missed the new stage.")

func test_each_action_needs_its_own_place() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		Offers._before_rope(farm)
		farm.side_quests()
		var tasks := [["", "side_step", "talk"], ["asked", "side_step", "open"], ["hung", "side_read", 1],
			["hung", "side_answer", Q.SHORT], ["why", "side_answer", 115.0], ["worked", "side_answer", Q.WALK], ["worked", "side_choose", "knot"]]
		for task: Array in tasks:
			var row: Dictionary = farm.side_state[ID]
			row.stage = task[0]
			row.found = 1 if task[1] == "side_read" else Q.BOTH | Q.WALKING if task[1] == "side_choose" else 3
			row.by = who
			var before := row.duplicate()
			var reply: Dictionary = farm.call(task[1], ID, task[2], who)
			if reply.ok or before != farm.side_state[ID] or GameClock.elapsed_days != 5:
				return "Accepted %s from the farm at '%s'." % [task[1], row.stage]
		return "")

## How far along the posts from the hatch a stitch of the rope lies.
static func _along(corners: Array[Vector3], p: Vector3) -> float:
	var best := INF
	var at := 0.0
	var before := 0.0
	for i: int in corners.size() - 1:
		var near := Geometry3D.get_closest_point_to_segment(p, corners[i], corners[i + 1])
		if near.distance_to(p) < best:
			best = near.distance_to(p)
			at = before + corners[i].distance_to(near)
		before += corners[i].distance_to(corners[i + 1])
	return at

func test_the_red_stretch_is_as_long_as_the_posts_nana_measured() -> String:
	var saved: int = GameState.world_seed
	var seen: Dictionary = {}
	var why := ""
	for world: int in range(1, 100):
		var plan := ZoneDepth.hub_variant(ZONE, world)
		if seen.has(plan):
			continue
		seen[plan] = true
		GameState.world_seed = world
		var rope := PolarHub.Rope.new()
		rope._build("knot")
		var corners: Array[Vector3] = rope._corners()
		var red := 0.0
		var gold := INF
		for i: int in rope._poses.size():
			var size := rope._poses[i].basis.get_scale()
			if absf(size.x - 0.15) > 0.001 or absf(size.z - 0.14) > 0.001:
				continue
			if rope._colors[i] == PolarHub.Rope.RED:
				red = maxf(red, _along(corners, rope._poses[i].origin))
			elif rope._colors[i] == PolarHub.Rope.GOLD:
				gold = minf(gold, _along(corners, rope._poses[i].origin))
		rope.free()
		if absf(red - Q.span()) > 0.2 or absf(gold - Q.span()) > 0.2:
			why = "In layout %d the red ends at %.2f m and the gold starts at %.2f m, not %.2f." % [plan, red, gold, Q.span()]
	GameState.world_seed = saved
	return why if seen.size() == PolarDepth.HUB_PLANS.size() else "Missed a hub layout."

func test_flags_follow_open_snow_to_every_rack() -> String:
	var saved: int = GameState.world_seed
	var seen: Dictionary = {}
	var why := ""
	for world: int in range(1, 100):
		var plan := ZoneDepth.hub_variant(ZONE, world)
		if seen.has(plan):
			continue
		seen[plan] = true
		GameState.world_seed = world
		var rope := PolarHub.Rope.new()
		rope._build("knot")
		var grid := PolarDepth.hub_grid()
		var near_rack := false
		for pose: Transform3D in rope._poses:
			if not TunnelRock.holds_in(grid, pose.origin):
				why = "The rope crosses a wall in layout %d." % plan
			if pose.origin.distance_to(PolarDepth.centre_position()) < 2:
				near_rack = true
		rope.free()
		if not near_rack:
			why = "No flag rope by the rack in layout %d." % plan
	GameState.world_seed = saved
	return why if seen.size() == PolarDepth.HUB_PLANS.size() else "Missed a hub layout."
