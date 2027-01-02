extends "res://tests/coop_net.gd"
## Slice 372: Bram, Dr. Lin and Kestrel walk their rounds (NpcRounds, GameState.tick_npc_rounds).
## GameClock.elapsed_days is saved and restored; every GameState made here is freed.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const DT: float = 0.1
const GAME_HOUR_S: float = 30.0
## How wide a figure is taken to be when its path is checked against the scenery.
const BODY_M: float = 0.3
const TALL_M: float = 1.8
const CLEAR_M: float = 3.0
const FARM_PADS: Dictionary = {
	"NoticeBoardPad": Rect2(-2.0, 14.0, 7.0, 7.0),
	"FieldCalPad": Rect2(11.5, 13.0, 4.0, 4.0),
	"BramBay": Rect2(13.5, -4.5, 5.0, 5.0),
	"TunnelPad": Rect2(18.5, -17.5, 4.0, 4.0),
}


class FakeWalkers:
	extends Node
	var out: Dictionary = {}
	var riding: Dictionary = {}
	var in_area: Dictionary = {}
	var in_zone: Dictionary = {}


var _syncs: Array[Node] = []
var _events: Array = []


func _nobody() -> Array[Vector2]:
	var none: Array[Vector2] = []
	return none


func _list(places: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for place: Vector2 in places:
		out.append(place)
	return out


func _make_state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	return gs


## "" or what is wrong with a state step() gave.
func _bad(state: Dictionary, id: String, furthest: float = NpcRounds.SIDE_MAX_M) -> String:
	if state.size() != NpcRounds.KEYS.size():
		return "%s's state must have %s, got %s." % [id, NpcRounds.KEYS, state]
	for key: String in NpcRounds.KEYS:
		var part: Variant = state.get(key)
		if not (part is float or part is int) or not is_finite(float(part)):
			return "%s's '%s' must be a finite number, got %s." % [id, key, part]
	if state["s"] < 0.0 or state["s"] >= NpcRounds.route_length(id):
		return "%s's s must stay on the loop, got %s." % [id, state["s"]]
	if absf(state["side"]) > furthest + 1.0e-6 or state["held"] < 0.0 or state["held"] > NpcRounds.HELD_MAX_S:
		return "%s's side or held is out of range: %s." % [id, state]
	if absf(state["yaw"]) > PI + 1.0e-6 or not state["day"] is int:
		return "%s's yaw or day is wrong: %s." % [id, state]
	return ""


func _stop_s(id: String, hour: float) -> float:
	return NpcRounds.target_distance(id, hour)


func _nearest(places: Array[Vector2], at: Vector2) -> float:
	var best: float = INF
	for place: Vector2 in places:
		best = minf(best, place.distance_to(at))
	return best


## Walks `id` toward the hour's stop in DT steps until it is there or `limit` seconds pass.
## { "state", "took" (-1: never got there), "problem", "vehicle_m" and "person_m" (nearest it
## came), "side" (most), "stall" (longest it stood still short of the stop) }.
func _walk(id: String, hour: float, from: Dictionary, vehicles: Array[Vector2], people: Array[Vector2], limit: float) -> Dictionary:
	var state: Dictionary = from
	var out: Dictionary = { "took": -1.0, "problem": "", "vehicle_m": INF, "person_m": INF, "side": 0.0, "stall": 0.0 }
	var target: float = _stop_s(id, hour)
	var length: float = NpcRounds.route_length(id)
	var stall: float = 0.0
	var t: float = 0.0
	while t < limit:
		var before: float = state.get("s", 0.0)
		state = NpcRounds.step(state, id, hour, 1, DT, vehicles, people)
		t += DT
		out["problem"] = _bad(state, id)
		if out["problem"] != "":
			break
		var moved: float = fposmod(float(state["s"]) - before, length)
		if moved > NpcRounds.walk_speed() * DT + 1.0e-4:
			out["problem"] = "%s moved %.3f m in one step at %.1f s." % [id, moved, t]
			break
		var at: Vector2 = NpcRounds.pose(state, id, hour)["at"]
		out["vehicle_m"] = minf(out["vehicle_m"], _nearest(vehicles, at))
		out["person_m"] = minf(out["person_m"], _nearest(people, at))
		out["side"] = maxf(out["side"], absf(state["side"]))
		if state["s"] == target:
			out["took"] = t
			break
		stall = stall + DT if moved <= 0.0 else 0.0
		out["stall"] = maxf(out["stall"], stall)
	out["state"] = state
	return out


## Bram standing at the bay with the day begun.
func _bram_at_bay() -> Dictionary:
	return NpcRounds.step({}, "bram", 6.0, 1, 0.0, _nobody(), _nobody())


## A spot on Bram's way from the bay to the field cal pad, mid-leg.
func _on_bram_path(s: float = 14.5) -> Vector2:
	return NpcRounds.point_at("bram", s)["at"]


func test_the_table_reads_and_names_the_three() -> String:
	if NpcRounds.ids() != (["bram", "lin", "kestrel"] as Array[String]):
		return "Expected bram, lin and kestrel, got %s." % [NpcRounds.ids()]
	if NpcRounds.display_name("bram") != "Bram" or NpcRounds.display_name("lin") != "Dr. Lin" or NpcRounds.display_name("kestrel") != "Kestrel":
		return "The names are wrong."
	if NpcRounds.display_name("nobody") != "" or NpcRounds.route_length("nobody") != 0.0 or not NpcRounds.point_at("nobody", 1.0).is_empty() \
			or NpcRounds.target_distance("nobody", 6.0) != -1.0 or not NpcRounds.step({}, "nobody", 6.0, 1, 1.0, _nobody(), _nobody()).is_empty():
		return "A character that is not in the table must give nothing."
	if absf(NpcRounds.walk_speed() - 1.4) > 0.3:
		return "They walk at about 1.4 m/s, got %s." % NpcRounds.walk_speed()
	for id: String in NpcRounds.ids():
		var zones: Dictionary = {}
		var total: float = 0.0
		var points: Array[Dictionary] = NpcRounds.route_points(id)
		for i: int in points.size():
			zones[points[i]["zone"]] = true
			var next: Dictionary = points[(i + 1) % points.size()]
			if next["zone"] == points[i]["zone"]:
				total += (points[i]["at"] as Vector2).distance_to(next["at"])
		if absf(total - NpcRounds.route_length(id)) > 0.001 or total < 5.0:
			return "%s's loop is %.2f m, not the %.2f m its legs add up to." % [id, NpcRounds.route_length(id), total]
		var wanted: Array = { "bram": ["farm"], "lin": ["dome", "farm"], "kestrel": ["dome"] }[id]
		var got: Array = zones.keys()
		got.sort()
		if got != wanted:
			return "%s must walk %s, got %s." % [id, wanted, got]
		if NpcRounds.flare_only(id) != (id == "kestrel"):
			return "Only Kestrel comes on flare nights."
		for stop: Dictionary in NpcRounds.stops(id):
			var spot: Dictionary = NpcRounds.point_at(id, stop["s"])
			if spot["zone"] != stop["zone"] or not (spot["at"] as Vector2).is_equal_approx(stop["at"]):
				return "%s's stop at %s is not where its point is." % [id, stop["hour"]]
		# Mid-leg: the point between two points, facing along the leg.
		var first: Dictionary = points[0]
		var second: Dictionary = points[1]
		var mid: Dictionary = NpcRounds.point_at(id, float(second["s"]) / 2.0)
		var way: Vector2 = ((second["at"] as Vector2) - (first["at"] as Vector2)).normalized()
		if not (mid["at"] as Vector2).is_equal_approx(((first["at"] as Vector2) + (second["at"] as Vector2)) / 2.0) or not (mid["dir"] as Vector2).is_equal_approx(way):
			return "%s's point half way along the first leg is wrong: %s." % [id, mid]
	return ""


func test_the_stop_for_an_hour_is_the_last_one_due() -> String:
	var bram: Array[Dictionary] = NpcRounds.stops("bram")
	for i: int in bram.size():
		var hour: float = bram[i]["hour"]
		if NpcRounds.target_distance("bram", hour) != bram[i]["s"] or NpcRounds.target_distance("bram", hour + 0.2) != bram[i]["s"]:
			return "At %s Bram's stop must be the one due from then." % hour
	# Before the first stop of the clock day it is still the last one (over midnight).
	if NpcRounds.target_distance("bram", 0.5) != bram[bram.size() - 1]["s"] or NpcRounds.target_distance("bram", 5.9) != bram[bram.size() - 1]["s"]:
		return "After midnight Bram keeps the evening's last stop."
	var kestrel: Array[Dictionary] = NpcRounds.stops("kestrel")
	if NpcRounds.target_distance("kestrel", 0.25) != kestrel[kestrel.size() - 1]["s"] or NpcRounds.target_distance("kestrel", 1.0) != kestrel[0]["s"]:
		return "Kestrel's stops must wrap over midnight."
	return ""


## A whole day from 06:00 (or a flare night): every stop is reached before the next is due,
## and each move between different stops is walked, not jumped.
func _round(id: String, from_hour: float, hours: float) -> String:
	var state: Dictionary = {}
	var length: float = NpcRounds.route_length(id)
	var reached: Dictionary = {}
	var walked: float = 0.0
	var zones: Dictionary = {}
	var steps: int = int(hours * GAME_HOUR_S / DT)
	for i: int in steps:
		var hour: float = fposmod(from_hour + float(i) * DT / GAME_HOUR_S, 24.0)
		var before: Variant = state.get("s")
		state = NpcRounds.step(state, id, hour, 1, DT, _nobody(), _nobody())
		var problem: String = _bad(state, id)
		if problem != "":
			return problem
		if before != null:
			var moved: float = fposmod(float(state["s"]) - float(before), length)
			if moved > NpcRounds.walk_speed() * DT + 1.0e-4:
				return "%s jumped %.2f m at %.2f h." % [id, moved, hour]
			walked += moved
		var shown: Dictionary = NpcRounds.pose(state, id, hour)
		zones[shown["zone"]] = true
		if shown["walking"] != (state["s"] != _stop_s(id, hour)):
			return "%s must be walking exactly while short of the stop (%.2f h)." % [id, hour]
		if state["s"] == _stop_s(id, hour):
			reached[_stop_s(id, hour)] = true
		# The last step before the next stop is due: it must have got to this one.
		var next_hour: float = fposmod(from_hour + float(i + 1) * DT / GAME_HOUR_S, 24.0)
		if i + 1 < steps and _stop_s(id, next_hour) != _stop_s(id, hour) and state["s"] != _stop_s(id, hour):
			return "%s had not reached the %.2f h stop when the next came due." % [id, hour]
	for stop: Dictionary in NpcRounds.stops(id):
		if not reached.has(stop["s"]):
			return "%s never stood at the stop due from %s." % [id, stop["hour"]]
	if walked < length * 0.9:
		return "%s walked only %.1f m of a %.1f m round." % [id, walked, length]
	if id == "lin" and zones.size() != 2:
		return "Dr. Lin must be seen in the dome and on the farm in a day, got %s." % [zones.keys()]
	return ""


func test_a_day_s_round_reaches_every_stop() -> String:
	for id: String in ["bram", "lin"]:
		var problem: String = _round(id, 6.0, 24.0)
		if problem != "":
			return problem
	return _round("kestrel", 20.0, 6.0)


func test_stops_change_often_enough_to_see_walking() -> String:
	for id: String in ["bram", "lin"]:
		var list: Array[Dictionary] = NpcRounds.stops(id)
		for i: int in list.size():
			var next: Dictionary = list[(i + 1) % list.size()]
			var gap: float = fposmod(float(next["hour"]) - float(list[i]["hour"]), 24.0)
			if gap > 9.5 or (float(list[i]["hour"]) >= 6.0 and float(list[i]["hour"]) < 18.0 and gap > 4.6):
				return "%s stands %.1f h at the %s stop: too long to see a walk." % [id, gap, list[i]["hour"]]
			# Only the night is spent on one spot (the last stop of the day is the first of the next).
			if next["s"] == list[i]["s"] and i + 1 < list.size():
				return "%s's stop at %s is the same spot as the one before." % [id, next["hour"]]
	# Bram is by his bay most of the working day.
	var at_bay: float = 0.0
	var state: Dictionary = {}
	for i: int in int(12.0 * GAME_HOUR_S / DT):
		var hour: float = 6.0 + float(i) * DT / GAME_HOUR_S
		state = NpcRounds.step(state, "bram", hour, 1, DT, _nobody(), _nobody())
		if (NpcRounds.pose(state, "bram", hour)["at"] as Vector2).distance_to(Vector2(16.0, -2.0)) < 8.0:
			at_bay += DT
	return "" if at_bay > 6.0 * GAME_HOUR_S else "Bram was by his bay only %.1f of 12 working hours." % (at_bay / GAME_HOUR_S)


func test_the_airlock_is_a_hop_between_farm_and_dome() -> String:
	var state: Dictionary = NpcRounds.step({}, "lin", 6.0, 1, 0.0, _nobody(), _nobody())
	if NpcRounds.pose(state, "lin", 6.0)["zone"] != "dome":
		return "Dr. Lin starts the day in the dome."
	var hops: int = 0
	var was: Dictionary = NpcRounds.pose(state, "lin", 10.5)
	for i: int in 1200:
		state = NpcRounds.step(state, "lin", 10.5, 1, DT, _nobody(), _nobody())
		var now: Dictionary = NpcRounds.pose(state, "lin", 10.5)
		if now["zone"] != was["zone"]:
			hops += 1
			if was["zone"] != "dome" or now["zone"] != "farm":
				return "The morning hop must be dome to farm."
			# Out of the dome's airlock, in at the farm's.
			if (was["at"] as Vector2).distance_to(Vector2(0.0, -3.0)) > 0.6 or (now["at"] as Vector2).distance_to(LandMeasure.AIRLOCK) > 3.5:
				return "The hop must be from the dome airlock to the farm airlock, got %s to %s." % [was["at"], now["at"]]
			if fposmod(float(now["s"]) - float(was["s"]), NpcRounds.route_length("lin")) > NpcRounds.walk_speed() * DT + 1.0e-4:
				return "The hop must cost no distance."
		was = now
		if state["s"] == _stop_s("lin", 10.5):
			break
	if hops != 1 or was["zone"] != "farm" or state["s"] != _stop_s("lin", 10.5):
		return "Dr. Lin must cross once and reach the bay, got %d hops, %s." % [hops, was]
	# And back: farm to dome for the afternoon.
	var back: Dictionary = _walk("lin", 13.5, state, _nobody(), _nobody(), 120.0)
	if back["problem"] != "" or back["took"] < 0.0 or NpcRounds.pose(back["state"], "lin", 13.5)["zone"] != "dome":
		return "Dr. Lin must walk back into the dome for the afternoon. %s" % back["problem"]
	return ""


func test_a_rover_in_the_way_is_stepped_round() -> String:
	var rover: Vector2 = _on_bram_path()
	var clear: Dictionary = _walk("bram", 8.5, _bram_at_bay(), _nobody(), _nobody(), 120.0)
	var run: Dictionary = _walk("bram", 8.5, _bram_at_bay(), _list([rover]), _nobody(), 120.0)
	if clear["problem"] != "" or run["problem"] != "" or clear["took"] < 0.0:
		return "Bram must reach the pad. %s %s" % [clear["problem"], run["problem"]]
	if clear["side"] != 0.0:
		return "With nothing in the way Bram keeps to the path."
	if run["took"] < 0.0 or run["took"] > clear["took"] + 3.0:
		return "A rover with room beside it must not hold Bram up: %.1f s against %.1f s." % [run["took"], clear["took"]]
	if run["vehicle_m"] < NpcRounds.VEHICLE_M - 0.05:
		return "Bram came within %.2f m of the rover." % run["vehicle_m"]
	if run["side"] < 2.0:
		return "Bram must step aside, got %.2f m." % run["side"]
	if (run["state"] as Dictionary)["side"] != 0.0:
		return "Past the rover Bram must be back on the path, got %s." % (run["state"] as Dictionary)["side"]
	return ""


func test_a_rover_that_leaves_lets_the_figure_back_on_the_path() -> String:
	var rover: Vector2 = _on_bram_path()
	var state: Dictionary = _bram_at_bay()
	var stepped: bool = false
	for i: int in 400:
		state = NpcRounds.step(state, "bram", 8.5, 1, DT, _list([rover]), _nobody())
		if absf(state["side"]) > 2.5:
			stepped = true
			break
	if not stepped:
		return "Bram must step aside for the rover."
	for i: int in 12:
		state = NpcRounds.step(state, "bram", 8.5, 1, DT, _nobody(), _nobody())
	return "" if state["side"] == 0.0 else "With the rover gone Bram must be back on the path in about a second, got %s." % state["side"]


func test_a_wall_of_rovers_never_holds_a_figure_for_good() -> String:
	var mid: Dictionary = NpcRounds.point_at("bram", 14.5)
	var across: Vector2 = Vector2(-(mid["dir"] as Vector2).y, (mid["dir"] as Vector2).x)
	var wall: Array[Vector2] = _list([mid["at"], (mid["at"] as Vector2) + across * 2.9, (mid["at"] as Vector2) - across * 2.9,
		(mid["at"] as Vector2) + across * 5.8, (mid["at"] as Vector2) - across * 5.8])
	var clear: Dictionary = _walk("bram", 8.5, _bram_at_bay(), _nobody(), _nobody(), 120.0)
	var run: Dictionary = _walk("bram", 8.5, _bram_at_bay(), wall, _nobody(), 120.0)
	if run["problem"] != "":
		return run["problem"]
	if run["took"] < 0.0 or run["took"] > clear["took"] + NpcRounds.WAIT_S + 3.0:
		return "With no room to pass Bram must wait %s s and walk on, took %.1f s against %.1f s." % [NpcRounds.WAIT_S, run["took"], clear["took"]]
	if run["stall"] < NpcRounds.WAIT_S - 1.0 or run["stall"] > NpcRounds.WAIT_S + 0.5:
		return "Bram must not walk into a rover until he has waited, stood %.1f s." % run["stall"]
	return ""


## Two rovers side by side leave no room near the path: on open ground Bram walks around both without waiting.
## Where the path turns sharply or a wall is near, he waits WAIT_S as before.
func test_rovers_parked_side_by_side_are_walked_around() -> String:
	return _at(3, 8.5, func(gs: GameStateScript) -> String:
		var around: int = 0
		for s: float in range(2, 60, 2):
			var spot: Dictionary = NpcRounds.point_at("bram", s)
			var on: Dictionary = NpcRounds.point_at("bram", s + 4.0)
			if spot["zone"] != NpcRounds.FARM or on["zone"] != NpcRounds.FARM:
				continue
			var at: Vector2 = on["at"]
			var across := Vector2(-(on["dir"] as Vector2).y, (on["dir"] as Vector2).x)
			gs.npc_rounds["bram"] = {"s": s, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 3}
			gs.rover_transforms.clear()
			for i: int in 2:
				var rover: Vector2 = at + across * (1.5 - 3.0 * i)
				gs.rover_owners["rover_%d" % (i + 1)] = "player_1"
				gs.rover_transforms["rover_%d" % (i + 1)] = Transform3D(Basis.IDENTITY, Vector3(rover.x, 0.05, rover.y))
			var side: float = 0.0
			var near: float = INF
			var took: float = 0.0
			while took < 30.0 and float(gs.npc_rounds["bram"]["s"]) < s + 8.0:
				gs.tick_npc_rounds(0.1)
				took += 0.1
				var bram: Dictionary = gs.npc_pose("bram")
				side = maxf(side, absf(bram["side"]))
				near = minf(near, minf((bram["at"] as Vector2).distance_to(at + across * 1.5), (bram["at"] as Vector2).distance_to(at - across * 1.5)))
				var wrong: String = _bad(gs.npc_rounds["bram"], "bram", NpcRounds.AROUND_MAX_M)
				if wrong != "":
					return wrong
				if absf(bram["side"]) > NpcRounds.SIDE_MAX_M and not gs._npc_ground_is_open(bram["at"], bram["at"]):
					return "Bram walked through something at %s on his way around." % bram["at"]
			if side > NpcRounds.SIDE_MAX_M and near > NpcRounds.VEHICLE_M - 0.3 and took < NpcRounds.WAIT_S:
				around += 1
		return "" if around >= 8 else "Bram must walk around two rovers on open ground, did at %d places." % around)


func test_a_rover_by_a_standing_figure_moves_it_aside() -> String:
	var state: Dictionary = _bram_at_bay()
	var home: Vector2 = NpcRounds.pose(state, "bram", 6.5)["at"]
	var rover: Array[Vector2] = _list([home + Vector2(0.6, 0.8)])
	for i: int in 30:
		state = NpcRounds.step(state, "bram", 6.5, 1, DT, rover, _nobody())
	var shown: Dictionary = NpcRounds.pose(state, "bram", 6.5)
	if state["s"] != _stop_s("bram", 6.5) or shown["walking"]:
		return "A rover must not move a standing figure along its round."
	if (shown["at"] as Vector2).distance_to(rover[0]) < NpcRounds.VEHICLE_M - 0.05:
		return "A standing figure must step clear of a rover, it is %.2f m away." % (shown["at"] as Vector2).distance_to(rover[0])
	for i: int in 15:
		state = NpcRounds.step(state, "bram", 6.5, 1, DT, _nobody(), _nobody())
	return "" if NpcRounds.pose(state, "bram", 6.5)["at"] == home else "With the rover gone the figure goes back to its stop."


func test_a_person_stops_the_figure_which_then_walks_round() -> String:
	var person: Vector2 = _on_bram_path()
	var people: Array[Vector2] = _list([person])
	var state: Dictionary = _bram_at_bay()
	var met: bool = false
	for i: int in 400:
		state = NpcRounds.step(state, "bram", 8.5, 1, DT, _nobody(), people)
		if state["held"] > 0.0:
			met = true
			break
	var shown: Dictionary = NpcRounds.pose(state, "bram", 8.5)
	var gap: float = (shown["at"] as Vector2).distance_to(person)
	if not met or gap > NpcRounds.NEAR_PERSON_M or gap < NpcRounds.NEAR_PERSON_M - 0.3:
		return "Bram must stop about %s m from a person, got %.2f m." % [NpcRounds.NEAR_PERSON_M, gap]
	var toward: Vector2 = person - (shown["at"] as Vector2)
	if shown["walking"] or absf(angle_difference(shown["yaw"], atan2(toward.x, toward.y))) > 0.01:
		return "Bram must stand and face the person, got %s." % shown
	var stood_at: float = state["s"]
	for i: int in 95:
		state = NpcRounds.step(state, "bram", 8.5, 1, DT, _nobody(), people)
	if state["s"] != stood_at or state["held"] < 9.0:
		return "Bram must wait %s s for the person, got %s." % [NpcRounds.WAIT_S, state]
	var rest: Dictionary = _walk("bram", 8.5, state, _nobody(), people, 60.0)
	if rest["problem"] != "" or rest["took"] < 0.0:
		return "After the wait Bram must walk on to the pad. %s" % rest["problem"]
	if rest["person_m"] < NpcRounds.PASS_M - 0.1 or rest["side"] < NpcRounds.PASS_M - 0.1:
		return "Bram must step round the person, came within %.2f m." % rest["person_m"]
	if (rest["state"] as Dictionary)["held"] != 0.0 or (rest["state"] as Dictionary)["side"] != 0.0:
		return "Past the person Bram is back on the path and waits for nobody: %s." % rest["state"]
	return ""


func test_a_person_who_walks_off_frees_the_figure_at_once() -> String:
	var people: Array[Vector2] = _list([_on_bram_path()])
	var state: Dictionary = _bram_at_bay()
	for i: int in 400:
		state = NpcRounds.step(state, "bram", 8.5, 1, DT, _nobody(), people)
		if state["held"] > 1.0:
			break
	var stood_at: float = state["s"]
	state = NpcRounds.step(state, "bram", 8.5, 1, DT, _nobody(), _nobody())
	return "" if state["held"] == 0.0 and state["s"] > stood_at else "With the person gone Bram walks on, got %s." % state


func test_obstacles_on_the_stop_itself() -> String:
	var stop: Vector2 = NpcRounds.point_at("bram", _stop_s("bram", 8.5))["at"]
	var clear: Dictionary = _walk("bram", 8.5, _bram_at_bay(), _nobody(), _nobody(), 120.0)
	var parked: Dictionary = _walk("bram", 8.5, _bram_at_bay(), _list([stop]), _nobody(), 120.0)
	if parked["problem"] != "" or parked["took"] < 0.0 or parked["took"] > clear["took"] + NpcRounds.WAIT_S + 3.0:
		return "A rover parked on the stop must not keep Bram from it: %s %s" % [parked["took"], parked["problem"]]
	var stands: Vector2 = NpcRounds.pose(parked["state"], "bram", 8.5)["at"]
	if parked["vehicle_m"] < NpcRounds.VEHICLE_M - 0.05 or stands.distance_to(stop) > NpcRounds.SIDE_MAX_M + 0.01:
		return "Bram must stand beside a rover parked on his stop, got %.2f m from it." % parked["vehicle_m"]
	var state: Dictionary = parked["state"]
	for i: int in 50:
		state = NpcRounds.step(state, "bram", 8.5, 1, DT, _list([stop]), _nobody())
	if state["s"] != _stop_s("bram", 8.5) or (NpcRounds.pose(state, "bram", 8.5)["at"] as Vector2).distance_to(stop) < NpcRounds.VEHICLE_M - 0.05:
		return "Bram must keep standing clear of the parked rover."
	var person: Dictionary = _walk("bram", 8.5, _bram_at_bay(), _nobody(), _list([stop]), 120.0)
	if person["problem"] != "" or person["took"] < 0.0 or person["took"] > clear["took"] + NpcRounds.WAIT_S + 3.0:
		return "A person standing on the stop must not keep Bram from it: %s %s" % [person["took"], person["problem"]]
	var both: Dictionary = _walk("bram", 8.5, _bram_at_bay(), _list([stop, stop + Vector2(2.0, 0.0)]), _list([stop, stop + Vector2(0.0, 1.0)]), 120.0)
	if both["problem"] != "" or both["took"] < 0.0 or both["took"] > clear["took"] + 3.0 * NpcRounds.WAIT_S + 5.0:
		return "A crowd on the stop must not keep Bram from it: %s %s" % [both["took"], both["problem"]]
	return ""


func test_a_long_frame_never_overshoots_the_stop() -> String:
	var target: float = _stop_s("bram", 8.5)
	var rover: Array[Vector2] = _list([_on_bram_path()])
	for seconds: float in [0.5, 3.0, 17.0, 18.0, 60.0, 500.0, 3600.0, 1.0e9, INF]:
		for vehicles: Array[Vector2] in [_nobody(), rover]:
			var state: Dictionary = NpcRounds.step(_bram_at_bay(), "bram", 8.5, 1, seconds, vehicles, _nobody())
			var problem: String = _bad(state, "bram")
			if problem != "":
				return problem
			if state["s"] > target + 1.0e-6:
				return "A %s s step took Bram past the stop: %s." % [seconds, state["s"]]
			var most: float = minf(target, NpcRounds.walk_speed() * seconds)
			if vehicles.is_empty() and absf(state["s"] - most) > 0.01:
				return "A %s s step must walk %.2f m, got %.2f." % [seconds, most, state["s"]]
			if seconds >= 60.0 and state["s"] != target:
				return "A %s s step must end at the stop, rover or not." % seconds
	for seconds: float in [0.0, -5.0, NAN, -INF]:
		var still: Dictionary = NpcRounds.step(_bram_at_bay(), "bram", 8.5, 1, seconds, _nobody(), _nobody())
		if _bad(still, "bram") != "" or still["s"] != 0.0:
			return "A step of %s s must change nothing." % seconds
	var odd: Dictionary = NpcRounds.step(_bram_at_bay(), "bram", NAN, 1, 1.0, _list([Vector2(NAN, 0.0), Vector2(INF, INF)]), _list([Vector2(NAN, NAN)]))
	return _bad(odd, "bram")


func test_no_state_or_a_new_day_snaps_to_the_stop() -> String:
	var fresh: Dictionary = NpcRounds.step({}, "lin", 11.0, 4, 5.0, _nobody(), _nobody())
	if _bad(fresh, "lin") != "" or fresh["s"] != _stop_s("lin", 11.0) or fresh["day"] != 4:
		return "With no state Dr. Lin is put at the hour's stop: %s." % fresh
	var walking: Dictionary = NpcRounds.step(fresh, "lin", 13.5, 4, 2.0, _nobody(), _nobody())
	if walking["s"] == fresh["s"] or walking["s"] == _stop_s("lin", 13.5):
		return "The same day Dr. Lin walks to the next stop."
	var slept: Dictionary = NpcRounds.step(walking, "lin", 6.0, 5, 0.016, _nobody(), _nobody())
	if slept["s"] != _stop_s("lin", 6.0) or slept["day"] != 5 or slept["side"] != 0.0 or slept["held"] != 0.0:
		return "A new day puts Dr. Lin at the morning's stop: %s." % slept
	for bad: Variant in [{ "s": 1.0 }, { "s": "x", "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 4 }, { "s": NAN, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 4 }]:
		var mended: Dictionary = NpcRounds.step(bad, "lin", 11.0, 4, 1.0, _nobody(), _nobody())
		if _bad(mended, "lin") != "" or mended["s"] != _stop_s("lin", 11.0):
			return "A bad state is replaced by the hour's stop: %s gave %s." % [bad, mended]
	# Kestrel walks in from the airlock when the flare has just begun, and is by the crate later.
	var arriving: Dictionary = NpcRounds.step({}, "kestrel", 20.1, 1, 0.1, _nobody(), _nobody())
	var later: Dictionary = NpcRounds.step({}, "kestrel", 20.6, 10, 0.1, _nobody(), _nobody())
	if arriving["s"] != 0.0 or later["s"] != _stop_s("kestrel", 20.6):
		return "Kestrel comes in from the airlock only when just arrived: %s, %s." % [arriving, later]
	var door: Vector2 = NpcRounds.point_at("kestrel", 0.0)["at"]
	var crate: Vector2 = NpcRounds.point_at("kestrel", _stop_s("kestrel", 20.1))["at"]
	if door.distance_to(Vector2(0.0, -3.84)) > 1.2 or crate.distance_to(Vector2(-1.15, -2.6)) > 1.2:
		return "Kestrel starts at the dome airlock and stops beside the crate, got %s and %s." % [door, crate]
	var walk: Dictionary = _walk("kestrel", 20.1, arriving, _nobody(), _nobody(), 20.0)
	return "" if walk["took"] > 0.5 else "Kestrel must walk from the airlock to the crate, took %s s." % walk["took"]


func test_obstacles_of_every_kind_never_break_or_stop_a_figure() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 372
	for run: int in 30:
		var id: String = ["bram", "lin"][run % 2]
		var hour: float = [8.5, 13.0, 18.0, 10.5][run % 4]
		var state: Dictionary = NpcRounds.step({}, id, 6.0, 1, 0.0, _nobody(), _nobody())
		var target: float = _stop_s(id, hour)
		var length: float = NpcRounds.route_length(id)
		var to_go: float = fposmod(target - float(state["s"]), length)
		var vehicles: Array[Vector2] = []
		var people: Array[Vector2] = []
		for i: int in rng.randi_range(0, 4):
			vehicles.append((NpcRounds.point_at(id, float(state["s"]) + rng.randf() * to_go)["at"] as Vector2) + Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-4.0, 4.0)))
		for i: int in rng.randi_range(0, 3):
			people.append((NpcRounds.point_at(id, float(state["s"]) + rng.randf() * to_go)["at"] as Vector2) + Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0)))
		var moving: bool = run % 3 == 0
		# A walk out and back meets the same rover twice.
		var limit: float = to_go / NpcRounds.walk_speed() + (NpcRounds.WAIT_S + 2.0) * 2.0 * float(vehicles.size() + people.size()) + 5.0
		var t: float = 0.0
		var done: bool = false
		while t < limit * (3.0 if moving else 1.0):
			var dt: float = [0.016, 0.1, 0.1, 0.35][rng.randi_range(0, 3)]
			if moving:
				for i: int in vehicles.size():
					vehicles[i] += Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * 8.0 * dt
			var before: float = state["s"]
			state = NpcRounds.step(state, id, hour, 1, dt, vehicles, people)
			t += dt
			var problem: String = _bad(state, id)
			if problem != "":
				return "Run %d: %s" % [run, problem]
			if fposmod(float(state["s"]) - before, length) > NpcRounds.walk_speed() * dt + 1.0e-4:
				return "Run %d: %s went backwards or jumped at %.1f s." % [run, id, t]
			if state["s"] == target:
				done = true
				break
		if not done:
			return "Run %d: %s was still short of the stop after %.0f s (%d rovers, %d people)." % [run, id, t, vehicles.size(), people.size()]
	return ""


func test_a_guest_s_shown_figure_follows_the_host_s() -> String:
	var length: float = NpcRounds.route_length("bram")
	var speed: float = NpcRounds.walk_speed()
	if NpcRounds.follow("bram", 10.0, 12.0, 0.5) != 10.0 + 2.0 * speed * 0.5:
		return "A shown figure walks toward the host's at twice the walking speed."
	if NpcRounds.follow("bram", 10.0, 10.5, 1.0) != 10.5 or NpcRounds.follow("bram", 10.5, 10.5, 1.0) != 10.5:
		return "A shown figure stops at the host's."
	if NpcRounds.follow("bram", 10.0, 18.5, 0.016) != 18.5 or NpcRounds.follow("bram", 12.0, 10.0, 0.016) != 10.0:
		return "A shown figure more than %s m behind (or ahead) is put there." % NpcRounds.FOLLOW_SNAP_M
	var wrapped: float = NpcRounds.follow("bram", length - 1.0, 2.0, 0.5)
	if absf(wrapped - (2.0 * speed * 0.5 - 1.0)) > 1.0e-6:
		return "A shown figure follows on over the end of the loop, got %s." % wrapped
	for odd: Array in [[NAN, 3.0, 1.0], [3.0, NAN, 1.0], [3.0, 5.0, NAN], [3.0, 5.0, -4.0], [1.0e12, 5.0, 1.0], [3.0, 1.0e12, INF]]:
		var got: float = NpcRounds.follow("bram", odd[0], odd[1], odd[2])
		if not is_finite(got) or got < 0.0 or got >= length:
			return "follow%s must stay on the loop, got %s." % [odd, got]
	# A second of host walking, heard once: the shown one catches up and never passes.
	var shown: float = 0.0
	for i: int in 60:
		var next: float = NpcRounds.follow("bram", shown, 1.4, 1.0 / 60.0)
		if next < shown or next > 1.4:
			return "A shown figure must not go back or pass the host's."
		shown = next
	return "" if shown == 1.4 else "A shown figure must catch the host's up within a second, got %s." % shown


## Runs `body(gs)` at this day and hour with a GameState of its own, then puts the clock back.
func _at(day: int, hour: float, body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var guest: bool = FarmCommands.guest
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)
	FarmCommands.guest = false
	var gs: GameStateScript = _make_state()
	var walkers := FakeWalkers.new()
	gs.walkers_node = walkers
	var out: Variant = body.call(gs)
	gs.free()
	walkers.free()
	GameClock.elapsed_days = elapsed
	FarmCommands.guest = guest
	return out if out is String else "The test stopped early."


func _set_hour(day: int, hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)


func test_the_host_ticks_and_poses() -> String:
	return _at(3, 9.0, func(gs: GameStateScript) -> String:
		if not gs.npc_rounds.is_empty():
			return "A new farm has walked nobody yet."
		var before: Dictionary = gs.npc_pose("bram")
		var stop: Vector2 = NpcRounds.point_at("bram", _stop_s("bram", 9.0))["at"]
		if before.get("zone") != "farm" or before.get("at") != stop or before.get("walking") != false or before.get("side") != 0.0:
			return "With no state the pose is the hour's stop, got %s." % before
		for key: String in ["zone", "at", "s", "side", "walking", "yaw"]:
			if not before.has(key):
				return "The pose lacks '%s'." % key
		if not gs.npc_pose("kestrel").is_empty() or not gs.npc_pose("nobody").is_empty():
			return "Kestrel off a flare night, or a stranger, has no pose."
		gs.tick_npc_rounds(0.016)
		var ids: Array = gs.npc_rounds.keys()
		ids.sort()
		if ids != ["bram", "lin"] or gs.npc_rounds["bram"]["s"] != _stop_s("bram", 9.0) or gs.npc_rounds["bram"]["day"] != 3:
			return "The first tick puts Bram and Dr. Lin at their stops, got %s." % gs.npc_rounds
		_set_hour(3, 10.2)
		for i: int in 20:
			gs.tick_npc_rounds(0.1)
		var shown: Dictionary = gs.npc_pose("bram")
		var walked: float = fposmod(float(shown["s"]) - _stop_s("bram", 9.0), NpcRounds.route_length("bram"))
		if not shown["walking"] or absf(walked - 2.0 * NpcRounds.walk_speed()) > 0.01:
			return "Two seconds on Bram has walked %.2f m toward the bay: %s." % [walked, shown]
		for bad: float in [0.0, -1.0, NAN, INF]:
			var held: Dictionary = gs.npc_rounds.duplicate(true)
			gs.tick_npc_rounds(bad)
			if gs.npc_rounds != held:
				return "A tick of %s s must change nothing." % bad
		if not GameClock.clock_ran.is_connected(GameState._on_clock_ran_npc_rounds):
			return "The live farm must tick its figures from GameClock.clock_ran."
		return "")


func test_bram_steps_around_a_parked_cart() -> String:
	return _at(3, 6.5, func(gs: GameStateScript) -> String:
		var bay: Vector2 = NpcRounds.point_at("bram", _stop_s("bram", 6.5)).at
		var at := Vector3(bay.x + 0.5, 0.05, bay.y + 0.5)
		gs.carts[GameState.HOST_PLAYER_ID] = {"at": Transform3D(Basis.IDENTITY, at), "used": 0.0}
		for i: int in 30:
			gs.tick_npc_rounds(0.1)
		var shown: Vector2 = gs.npc_pose("bram").at
		if shown.distance_to(GolfCart.flat(at)) < NpcRounds.VEHICLE_M - 0.05:
			return "Bram stood inside a parked cart."
		return "")


func test_the_tick_steps_round_rovers_and_stops_for_walkers() -> String:
	return _at(3, 6.5, func(gs: GameStateScript) -> String:
		var bay: Vector2 = NpcRounds.point_at("bram", _stop_s("bram", 6.5))["at"]
		gs.rover_owners["rover_1"] = "player_1"
		gs.rover_transforms["rover_1"] = Transform3D(Basis.IDENTITY, Vector3(bay.x + 0.5, 0.05, bay.y + 0.5))
		for i: int in 30:
			gs.tick_npc_rounds(0.1)
		var shown: Dictionary = gs.npc_pose("bram")
		if (shown["at"] as Vector2).distance_to(bay + Vector2(0.5, 0.5)) < NpcRounds.VEHICLE_M - 0.05 or shown["side"] == 0.0:
			return "Bram must step clear of a farm rover parked by him, got %s." % shown
		# The tunnel rover is never on the farm, and a rover lent to a zone is away.
		gs.rover_transforms.erase("rover_1")
		gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Vector3(bay.x, 0.05, bay.y))
		for i: int in 30:
			gs.tick_npc_rounds(0.1)
		if gs.npc_pose("bram")["side"] != 0.0:
			return "The tunnel rover is not in Bram's way."
		var walkers: Node = gs.walkers_node
		walkers.out["player_2"] = [bay.x + 1.0, 0.0, bay.y, 0.0, 0.0]
		for i: int in 5:
			gs.tick_npc_rounds(0.1)
		if gs.npc_rounds["bram"]["held"] <= 0.0 or absf(angle_difference(gs.npc_pose("bram")["yaw"], atan2(1.0, 0.0))) > 0.01:
			return "Bram must turn to a player on foot beside him, got %s." % gs.npc_rounds["bram"]
		walkers.out.clear()
		walkers.riding["player_2"] = "rover_1"
		walkers.in_zone["player_2"] = { "zone": "lava_tubes", "depth": 0, "pose": [bay.x, 0.0, bay.y, 0.0, 0.0] }
		walkers.in_area["player_3"] = { "area": "x", "pose": [bay.x, 0.0, bay.y, 0.0, 0.0] }
		for i: int in 5:
			gs.tick_npc_rounds(0.1)
		if gs.npc_rounds["bram"]["held"] != 0.0:
			return "Riders and players walking a zone or an area are not in Bram's way."
		walkers.out["player_2"] = "junk"
		walkers.out["player_3"] = [NAN, 0.0, NAN, 0.0, 0.0]
		gs.tick_npc_rounds(0.2)
		return _bad(gs.npc_rounds["bram"], "bram"))


func test_guests_never_simulate() -> String:
	return _at(3, 9.0, func(gs: GameStateScript) -> String:
		FarmCommands.guest = true
		gs.tick_npc_rounds(1.0)
		if not gs.npc_rounds.is_empty():
			return "A guest must not walk the figures."
		FarmCommands.guest = false
		gs.tick_npc_rounds(1.0)
		_set_hour(3, 10.2)
		var held: Dictionary = gs.npc_rounds.duplicate(true)
		FarmCommands.guest = true
		gs.tick_npc_rounds(1.0)
		if gs.npc_rounds != held:
			return "A guest must not walk the figures on."
		# What it shows comes from the state it was sent.
		return "" if gs.npc_pose("bram")["s"] == held["bram"]["s"] and gs.npc_pose("bram")["walking"] else "A guest's pose comes from the host's state.")


func test_kestrel_is_there_only_on_flare_nights() -> String:
	return _at(10, 19.9, func(gs: GameStateScript) -> String:
		gs.tick_npc_rounds(0.1)
		if gs.npc_rounds.has("kestrel") or not gs.npc_pose("kestrel").is_empty() or gs.npc_present("kestrel"):
			return "Before 20:00 on day 10 Kestrel is not at the dome."
		_set_hour(10, 20.05)
		var first: Dictionary = gs.npc_pose("kestrel")
		if first.get("zone") != "dome":
			return "From 20:00 on day 10 Kestrel has a pose in the dome, got %s." % first
		gs.tick_npc_rounds(0.1)
		if not gs.npc_rounds.has("kestrel") or gs.npc_rounds["kestrel"]["s"] != 0.0:
			return "Kestrel arrives at the dome airlock, got %s." % gs.npc_rounds
		for i: int in 150:
			gs.tick_npc_rounds(0.1)
		var by_crate: Dictionary = gs.npc_pose("kestrel")
		if by_crate["walking"] or (by_crate["at"] as Vector2).distance_to(Vector2(-1.15, -2.6)) > 1.2:
			return "Kestrel walks in to stand beside the crate, got %s." % by_crate
		_set_hour(10, 23.7)
		for i: int in 600:
			gs.tick_npc_rounds(0.1)
		if gs.npc_rounds["kestrel"]["s"] != _stop_s("kestrel", 23.7) or gs.npc_rounds["kestrel"]["s"] == _stop_s("kestrel", 20.05):
			return "Kestrel does a round while at the dome."
		_set_hour(10, 1.9)
		gs.tick_npc_rounds(0.1)
		if not gs.npc_rounds.has("kestrel"):
			return "Kestrel stays the six hours of the flare."
		_set_hour(10, 2.05)
		if not gs.npc_pose("kestrel").is_empty():
			return "After the flare Kestrel has no pose."
		gs.tick_npc_rounds(0.1)
		if gs.npc_rounds.has("kestrel") or not gs.npc_rounds.has("bram"):
			return "After the flare Kestrel's state is removed (and only Kestrel's), got %s." % [gs.npc_rounds.keys()]
		for day: int in [9, 11, 16, 18]:
			_set_hour(day, 21.0)
			gs.tick_npc_rounds(0.1)
			if gs.npc_rounds.has("kestrel") or not gs.npc_pose("kestrel").is_empty():
				return "Day %d is no flare day: no Kestrel." % day
		for day: int in [17, 24]:
			_set_hour(day, 21.0)
			gs.tick_npc_rounds(0.1)
			# Seen first an hour in: beside the crate, not at the door.
			if not gs.npc_rounds.has("kestrel") or gs.npc_rounds["kestrel"]["s"] != _stop_s("kestrel", 21.0):
				return "Day %d is a flare day: Kestrel is by the crate at 21:00." % day
			_set_hour(day, 3.0)
			gs.tick_npc_rounds(0.1)
		return "")


func test_save_and_load_keep_the_round() -> String:
	return _at(3, 9.0, func(gs: GameStateScript) -> String:
		gs.tick_npc_rounds(0.1)
		_set_hour(3, 10.2)
		gs.rover_owners["rover_1"] = "player_1"
		gs.rover_transforms["rover_1"] = Transform3D(Basis.IDENTITY, Vector3(13.0, 0.05, 21.5))
		for i: int in 40:
			gs.tick_npc_rounds(0.1)
		var saved: Dictionary = gs.npc_rounds.duplicate(true)
		if saved.size() != 2 or saved["bram"]["s"] == _stop_s("bram", 9.0):
			return "The test needs Bram part way along, got %s." % saved
		if not "npc_rounds" in gs.SAVED_LATER or "npc_rounds" in gs.SAVED_FIELDS:
			return "npc_rounds is a later field: an old save has none."
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var target: GameStateScript = _make_state()
		var problem: String = target.farm_from_dict(data)
		if problem == "" and var_to_bytes(target.npc_rounds) != var_to_bytes(saved):
			problem = "The round must load as saved: %s against %s." % [target.npc_rounds, saved]
		if problem == "" and target.npc_pose("bram") != gs.npc_pose("bram"):
			problem = "The loaded farm must show Bram where the saved one did."
		# A file's numbers come back as floats (whole ones for the day).
		if problem == "":
			data["npc_rounds"] = JSON.parse_string(JSON.stringify(saved))
			problem = target.farm_from_dict(data)
			if problem == "" and (not target.npc_rounds["bram"]["day"] is int or absf(float(target.npc_rounds["bram"]["s"]) - float(saved["bram"]["s"])) > 1.0e-6):
				problem = "A round read from text must load: %s." % target.npc_rounds
		# An old save: no field, nobody walked yet, and the first tick puts them at their stops.
		if problem == "":
			data.erase("npc_rounds")
			problem = target.farm_from_dict(data)
			if problem == "" and not target.npc_rounds.is_empty():
				problem = "A save from before the rounds loads with none."
			if problem == "" and target.npc_pose("bram").get("s") != _stop_s("bram", 10.2):
				problem = "With no saved round Bram is shown at the hour's stop."
		# A new farm starts with none.
		if problem == "":
			target.npc_rounds = saved.duplicate(true)
			target.new_farm()
			if not target.npc_rounds.is_empty():
				problem = "A new farm must start with nobody walked."
		target.free()
		return problem)


func test_bad_saved_rounds_are_dropped() -> String:
	return _at(3, 9.0, func(gs: GameStateScript) -> String:
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var good: Dictionary = { "s": 5.0, "side": 0.5, "held": 2.0, "yaw": 0.25, "day": 3 }
		var target: GameStateScript = _make_state()
		var problem: String = ""
		for bad: Variant in ["x", 5, null, [], {}, { "s": 1.0 }, { "s": "a", "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 3 },
				{ "s": true, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 3 }, { "s": 1.0, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": -2 },
				{ "s": 1.0e300, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 3 }, { "s": 1.0, "side": [], "held": 0.0, "yaw": 0.0, "day": 3 },
				{ "s": 1.0, "side": 0.0, "held": {}, "yaw": 0.0, "day": 3 }, { "s": 1.0, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 1.0e30 }]:
			data["npc_rounds"] = { "bram": bad, "lin": good.duplicate(), "nobody": good.duplicate(), 7: good.duplicate() }
			problem = target.farm_from_dict(data)
			if problem != "":
				problem = "A bad round must be dropped, not refuse the save: %s (%s)." % [problem, bad]
				break
			if target.npc_rounds.keys() != ["lin"] or var_to_bytes(target.npc_rounds["lin"]) != var_to_bytes(good):
				problem = "Only the good round is kept, got %s for %s." % [target.npc_rounds, bad]
				break
			target.tick_npc_rounds(0.1)
			if _bad(target.npc_rounds["bram"], "bram") != "" or target.npc_rounds["bram"]["s"] != _stop_s("bram", 9.0):
				problem = "After a dropped round Bram starts at the hour's stop."
				break
		if problem == "":
			# Out of range but numbers: brought into range.
			data["npc_rounds"] = { "bram": { "s": -3.0, "side": 40.0, "held": -5.0, "yaw": 50.0, "day": 3.0, "extra": "x" }, "kestrel": good.duplicate() }
			problem = target.farm_from_dict(data)
			var got: Variant = target.npc_rounds.get("bram")
			if problem == "" and (not got is Dictionary or _bad(got, "bram", NpcRounds.AROUND_MAX_M) != "" or got["side"] != NpcRounds.AROUND_MAX_M or got["held"] != 0.0
					or absf(float(got["s"]) - (NpcRounds.route_length("bram") - 3.0)) > 1.0e-6):
				problem = "A round out of range is brought into range, got %s." % [got]
			if problem == "":
				# Kestrel saved, but it is no flare night: gone at the first tick.
				target.tick_npc_rounds(0.1)
				if target.npc_rounds.has("kestrel"):
					problem = "A saved Kestrel is removed when Kestrel is not at the dome."
		if problem == "":
			for whole: Variant in ["x", [], 4]:
				data["npc_rounds"] = whole
				if target.farm_from_dict(data) == "":
					problem = "A save whose rounds are %s must be refused." % [whole]
			data["npc_rounds"] = { "bram": { "s": NAN, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 3 } }
			target.farm_from_dict(data)
			if target.npc_rounds.has("bram") and _bad(target.npc_rounds["bram"], "bram", NpcRounds.AROUND_MAX_M) != "":
				problem = "A round that is not a number must never load."
		target.free()
		return problem)


func _sync(session: Node) -> Node:
	var sync: Node = SyncScript.new()
	sync.start(session, session.commands.state)
	sync.farm_ready.connect(func() -> void: _events.append("ready"))
	sync.stopped.connect(func(text: String) -> void: _events.append(text))
	_syncs.append(sync)
	return sync


func _host_ticks(host: Node, times: int) -> void:
	var was: bool = FarmCommands.guest
	FarmCommands.guest = false
	for i: int in times:
		host.commands.state.tick_npc_rounds(0.1)
	FarmCommands.guest = was


func _same_round(host: Node, guest: Node) -> bool:
	return var_to_bytes(host.commands.state.npc_rounds) == var_to_bytes(guest.commands.state.npc_rounds)


## Host and guest share this process, so FarmCommands says guest once one has joined.
func test_a_guest_joining_late_sees_the_host_s_round_and_follows_it() -> String:
	var elapsed: float = GameClock.elapsed_days
	var speed: float = GameClock.seconds_per_day
	var paused: bool = GameClock.paused
	var open: bool = SaveGame.farm_open
	_events.clear()
	# A flare night, so Kestrel's state travels too.
	GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 20.2)
	var host: Node = _host()
	var host_sync: Node = _sync(host)
	host.commands.state.set_world_seed(99)
	_host_ticks(host, 1)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 21.2)
	_host_ticks(host, 30)
	var problem: String = ""
	var before: Dictionary = host.commands.state.npc_rounds.duplicate(true)
	if before.size() != 3 or before["bram"]["s"] == _stop_s("bram", 20.2):
		problem = "The test needs all three part way along, got %s." % before
	FarmCommands.guest = true
	var guest: Node = _session()
	_sync(guest)
	guest.join(LOCAL, host.port())
	if problem == "" and not _until(func() -> bool: return _events.has("ready")):
		problem = "The farm must come after joining, got %s" % [_events]
	if problem == "" and (not _same_round(host, guest) or guest.commands.state.npc_rounds.size() != 3):
		problem = "A guest who joins late must have the host's round: %s against %s." % [guest.commands.state.npc_rounds, before]
	if problem == "":
		for id: String in NpcRounds.ids():
			if guest.commands.state.npc_pose(id) != host.commands.state.npc_pose(id) or guest.commands.state.npc_pose(id).is_empty():
				problem = "Host and guest must show %s in the same place." % id
	if problem == "":
		# The guest's own clock ticks, but it walks nobody.
		guest.commands.state.tick_npc_rounds(1.0)
		if not _same_round(host, guest):
			problem = "A guest must not walk the figures itself."
	if problem == "":
		_host_ticks(host, 25)
		if _same_round(host, guest):
			problem = "The host walks the figures on."
		host_sync.send_farm()
		if problem == "" and not _until(func() -> bool: return _same_round(host, guest)):
			problem = "The next farm snapshot must bring the guest the host's round."
		if problem == "" and guest.commands.state.npc_rounds["bram"]["s"] == before["bram"]["s"]:
			problem = "The guest's Bram must have moved with the host's."
	problem = _finish(problem)
	for sync: Node in _syncs:
		sync.free()
	_syncs.clear()
	FarmCommands.guest = false
	GameClock.elapsed_days = elapsed
	GameClock.seconds_per_day = speed
	GameClock.paused = paused
	SaveGame.farm_open = open
	return problem


# ---- the scenes ----

func _rect_gap(rect: Rect2, at: Vector2) -> float:
	var dx: float = maxf(maxf(rect.position.x - at.x, at.x - rect.end.x), 0.0)
	var dz: float = maxf(maxf(rect.position.y - at.y, at.y - rect.end.y), 0.0)
	return Vector2(dx, dz).length()


func _box_of(shape: CollisionShape3D) -> AABB:
	return shape.global_transform * shape.shape.get_debug_mesh().get_aabb()


## True when the (x, z) spot, `margin` wide and a person tall, is inside this solid shape.
func _inside(shape: CollisionShape3D, at: Vector2, margin: float) -> bool:
	var box: AABB = _box_of(shape)
	if box.position.y > TALL_M or box.end.y < 0.15:
		return false  # overhead, or flat on the floor
	if at.x < box.position.x - margin or at.x > box.end.x + margin or at.y < box.position.z - margin or at.y > box.end.z + margin:
		return false
	var inverse: Transform3D = shape.global_transform.affine_inverse()
	for y: float in [0.3, 0.9, 1.5]:
		var local: Vector3 = inverse * Vector3(at.x, y, at.y)
		var kind: Shape3D = shape.shape
		if kind is BoxShape3D:
			var half: Vector3 = (kind as BoxShape3D).size / 2.0
			if absf(local.x) <= half.x + margin and absf(local.z) <= half.z + margin and absf(local.y) <= half.y:
				return true
		elif kind is CylinderShape3D:
			if Vector2(local.x, local.z).length() <= (kind as CylinderShape3D).radius + margin and absf(local.y) <= (kind as CylinderShape3D).height / 2.0:
				return true
		elif kind is SphereShape3D:
			if local.length() <= (kind as SphereShape3D).radius + margin:
				return true
		else:
			return true  # any other shape: its box is the answer
	return false


## Every solid (StaticBody3D) shape under `scene` that is not the ground.
func _solids(scene: Node) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for node: Node in scene.find_children("*", "CollisionShape3D", true, false):
		var shape: CollisionShape3D = node as CollisionShape3D
		if shape.shape == null or shape.disabled or not shape.get_parent() is StaticBody3D or not shape.is_visible_in_tree():
			continue
		if shape.shape is WorldBoundaryShape3D or shape.shape is HeightMapShape3D:
			continue
		var box: AABB = _box_of(shape)
		if box.size.x > 100.0 or box.size.z > 100.0:
			continue
		out.append(shape)
	return out


## The dome's furniture has no colliders: its CSG boxes and cylinders that stand on the
## floor (walls, benches, consoles, the crate), as (x, z) rectangles named by node.
func _csg_solids(scene: Node) -> Dictionary:
	var out: Dictionary = {}
	for node: Node in scene.find_children("*", "CSGShape3D", true, false):
		var csg: CSGShape3D = node as CSGShape3D
		if not csg.is_visible_in_tree() or csg.name == "Floor" or not (csg is CSGBox3D or csg is CSGCylinder3D):
			continue
		var box: AABB = csg.global_transform * csg.get_aabb()
		if box.position.y > TALL_M or box.end.y < 0.15 or box.size.x > 100.0 or box.size.z > 100.0:
			continue
		out["%s/%s" % [csg.get_parent().name, csg.name]] = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	return out


## "" or the first leg of a dome route that passes within BODY_M of a furniture rectangle.
func _dome_legs_problem(rects: Dictionary) -> String:
	for id: String in NpcRounds.ids():
		var points: Array[Dictionary] = NpcRounds.route_points(id)
		for i: int in points.size():
			var next: Dictionary = points[(i + 1) % points.size()]
			if points[i]["zone"] != "dome" or next["zone"] != "dome":
				continue
			var a: Vector2 = points[i]["at"]
			var b: Vector2 = next["at"]
			var steps: int = ceili(a.distance_to(b) / 0.2)
			for step: int in steps + 1:
				var at: Vector2 = a.lerp(b, float(step) / float(steps))
				for name: String in rects:
					if _rect_gap(rects[name], at) < BODY_M:
						return "%s's dome leg %d to %d passes %s at %s." % [id, i, (i + 1) % points.size(), name, at]
	return ""


## "" or the first leg of a route in `zone` that goes through a solid.
func _legs_problem(zone: String, solids: Array[CollisionShape3D]) -> String:
	for id: String in NpcRounds.ids():
		var points: Array[Dictionary] = NpcRounds.route_points(id)
		for i: int in points.size():
			var next: Dictionary = points[(i + 1) % points.size()]
			if points[i]["zone"] != zone or next["zone"] != zone:
				continue
			var a: Vector2 = points[i]["at"]
			var b: Vector2 = next["at"]
			var steps: int = ceili(a.distance_to(b) / 0.2)
			for step: int in steps + 1:
				var at: Vector2 = a.lerp(b, float(step) / float(steps))
				for shape: CollisionShape3D in solids:
					if _inside(shape, at, BODY_M):
						return "%s's leg %d to %d goes through %s (%s) at %s." % [id, i, (i + 1) % points.size(), shape.get_parent().name, shape.get_parent().get_parent().name, at]
	return ""


func _load(path: String) -> Node:
	var scene: Node = (load(path) as PackedScene).instantiate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(scene)
	return scene


func test_farm_stops_keep_clear_and_legs_miss_the_scenery() -> String:
	var problems: Array[String] = []
	var places: Dictionary = {
		"the farm airlock": LandMeasure.AIRLOCK,
		"the rover's start": Vector2(GameState.ROVER_START_ORIGIN.x, GameState.ROVER_START_ORIGIN.z),
		"the tunnel exit": Vector2(GameState.TUNNEL_EXIT.x, GameState.TUNNEL_EXIT.z),
		"the tunnel pad": Vector2(GameState.TUNNEL_PAD.x, GameState.TUNNEL_PAD.z),
		"the tractor": GameState.tractor_errand_at(),
		"the notice board": Vector2(NoticeBoard.FARM_POSITION.x, NoticeBoard.FARM_POSITION.z),
	}
	var drive_stops: Variant = DataManager.get_raw(&"farm_stops")
	if not drive_stops is Array or (drive_stops as Array).size() < 4:
		return "The test needs data/farm_stops.json."
	for stop: Dictionary in drive_stops:
		places["drive stop %s" % stop["id"]] = Vector2(stop["position"][0], stop["position"][2])
	var farm_stops: Array = []
	for id: String in NpcRounds.ids():
		for stop: Dictionary in NpcRounds.stops(id):
			if stop["zone"] == "farm":
				farm_stops.append(["%s's %s h stop" % [id, stop["hour"]], stop["at"]])
	if farm_stops.size() < 5:
		return "The test needs farm stops."
	for entry: Array in farm_stops:
		for pad: String in FARM_PADS:
			if _rect_gap(FARM_PADS[pad], entry[1]) < CLEAR_M:
				problems.append("%s is %.1f m from %s." % [entry[0], _rect_gap(FARM_PADS[pad], entry[1]), pad])
		for place: String in places:
			if (places[place] as Vector2).distance_to(entry[1]) < CLEAR_M:
				problems.append("%s is %.1f m from %s." % [entry[0], (places[place] as Vector2).distance_to(entry[1]), place])
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var farm: Node = _load("res://scenes/main_farm.tscn")
	await tree.process_frame
	await tree.process_frame
	# The scene's own pads, doors and things to use: every Area3D that is there to be driven or walked onto.
	var areas: int = 0
	for node: Node in farm.find_children("*", "CollisionShape3D", true, false):
		var shape: CollisionShape3D = node as CollisionShape3D
		if shape.shape == null or not shape.get_parent() is Area3D:
			continue
		var box: AABB = _box_of(shape)
		if box.size.x > 30.0 or box.size.z > 30.0:
			continue  # a whole-farm zone, not a spot
		areas += 1
		var rect: Rect2 = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		for entry: Array in farm_stops:
			if _rect_gap(rect, entry[1]) < CLEAR_M:
				problems.append("%s is %.1f m from the scene's %s/%s." % [entry[0], _rect_gap(rect, entry[1]), shape.get_parent().get_parent().name, shape.get_parent().name])
	var solids: Array[CollisionShape3D] = _solids(farm)
	if areas < 4 or solids.size() < 5:
		problems.append("The farm scene must have pads and solids to check against, got %d and %d." % [areas, solids.size()])
	var legs: String = _legs_problem("farm", solids)
	if legs != "":
		problems.append(legs)
	farm.queue_free()
	await tree.process_frame
	return "\n".join(problems.slice(0, 12))


## True when the line from `from` toward the iso camera stays clear of a box
## (x, z rect, foot height and top height).
func _line_hits_box(from: Vector3, way: Vector3, rect: Rect2, foot: float, top: float) -> bool:
	for step: int in 161:
		var at: Vector3 = from + way * (float(step) / 160.0) * 40.0
		if at.y >= foot and at.y <= top and rect.grow(0.05).has_point(Vector2(at.x, at.z)):
			return true
	return false


func test_farm_stops_near_the_bay_are_visible_from_the_iso_camera() -> String:
	# The camera direction from the real IsoCamera, not a copied number.
	var camera := IsoCamera.new()
	var way: Vector3 = Basis.from_euler(Vector3(deg_to_rad(camera.pitch_deg), deg_to_rad(camera.yaw_deg), 0.0)).z.normalized()
	camera.free()
	# Seed 0 scenery as boxes with believable heights: boulders, built things, signs.
	var boxes: Array = []
	for id: StringName in FarmBoulders.layout(0):
		var half: Vector2 = FarmBoulders.half_size(id)
		boxes.append([Rect2(FarmBoulders.layout(0)[id] - half, half * 2.0), 0.0, 4.5, str(id)])
	for spot: Vector4 in BiomeData.spots(0):
		boxes.append([Rect2(Vector2(spot.x, spot.y) - Vector2(spot.z, spot.w), Vector2(spot.z, spot.w) * 2.0), 0.0, 3.0, "a built thing"])
	for sign_data: Dictionary in ExitSignposts.signs():
		boxes.append([Rect2((sign_data["at"] as Vector2) - Vector2.ONE * ExitSignposts.FOOTPRINT_HALF_M, Vector2.ONE * ExitSignposts.FOOTPRINT_HALF_M * 2.0), 0.0, ExitSignposts.POST_HEIGHT_M + 0.6, "a signpost"])
	var bay: Vector2 = Vector2(16.0, -2.0)
	var checked: int = 0
	# Dr. Lin's farm stops near Bram's bay (her midday stop is the one that moved).
	var id: String = "lin"
	for stop: Dictionary in NpcRounds.stops(id):
		if stop["zone"] != "farm" or (stop["at"] as Vector2).distance_to(bay) > 16.0:
			continue
		checked += 1
		for height: float in [0.3, 0.9, 1.6]:
			var from := Vector3((stop["at"] as Vector2).x, height, (stop["at"] as Vector2).y)
			for box: Array in boxes:
				if (box[0] as Rect2).grow(0.05).has_point(stop["at"]):
					continue  # the thing the stop itself stands at cannot hide it
				if _line_hits_box(from, way, box[0], box[1], box[2]):
					return "%s's %s h stop %s at %.1f m is hidden from the camera by %s." % [id, stop["hour"], stop["at"], height, box[3]]
	return "" if checked >= 1 else "No farm stop near Bram's bay was checked."


func test_dome_legs_miss_the_furniture_and_stops_hide_no_console() -> String:
	var problems: Array[String] = []
	for id: String in NpcRounds.ids():
		for point: Dictionary in NpcRounds.route_points(id):
			var at: Vector2 = point["at"]
			if point["zone"] == "dome" and (absf(at.x) > 6.5 or at.y < -3.5 or at.y > 5.5):
				problems.append("%s's dome point %s is off the floor." % [id, at])
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var dome: Node = _load("res://scenes/dome_interior.tscn")
	await tree.process_frame
	await tree.process_frame
	var solids: Array[CollisionShape3D] = _solids(dome)
	var furniture: Dictionary = _csg_solids(dome)
	if furniture.size() < 6:
		problems.append("The dome scene must have furniture to check against, got %d." % furniture.size())
	var legs: String = _legs_problem("dome", solids)
	if legs == "":
		legs = _dome_legs_problem(furniture)
	if legs != "":
		problems.append(legs)
	var cameras: Array[Node] = dome.find_children("*", "Camera3D", true, false)
	var clicked: Array[CollisionShape3D] = []
	for node: Node in dome.find_children("*", "CollisionShape3D", true, false):
		var shape: CollisionShape3D = node as CollisionShape3D
		var owner_area: Area3D = shape.get_parent() as Area3D
		# The figures' own clicks (slice 372) stand where the figures do: not consoles to hide.
		if shape.shape != null and owner_area != null and owner_area.collision_layer & 8 != 0 and owner_area.input_ray_pickable \
				and not owner_area.is_in_group(NpcView.CLICK_GROUP):
			clicked.append(shape)
	if cameras.is_empty() or clicked.size() < 6:
		problems.append("The dome scene must have a camera and things to click, got %d and %d." % [cameras.size(), clicked.size()])
	else:
		var eye: Vector3 = (cameras[0] as Camera3D).global_position
		for id: String in NpcRounds.ids():
			for stop: Dictionary in NpcRounds.stops(id):
				if stop["zone"] != "dome":
					continue
				for shape: CollisionShape3D in clicked:
					var hidden: float = _hidden_share(eye, _box_of(shape), stop["at"])
					if hidden > _may_hide(shape):
						problems.append("%s at the %s h stop %s hides %d %% of %s." % [id, stop["hour"], stop["at"], roundi(hidden * 100.0), shape.get_parent().name])
	dome.queue_free()
	await tree.process_frame
	return "\n".join(problems.slice(0, 12))


## How much of a thing to click a standing figure may cover, seen from the dome camera:
## none of it, but for the wide airlock door the crate stands beside.
func _may_hide(shape: CollisionShape3D) -> float:
	return 0.25 if shape.get_parent().name == "AirlockClick" else 0.0


## The share of a box's points (a 3 x 3 x 3 grid) whose line to the camera passes through
## a figure standing at `at`.
func _hidden_share(eye: Vector3, box: AABB, at: Vector2) -> float:
	var hidden: int = 0
	for ix: int in 3:
		for iy: int in 3:
			for iz: int in 3:
				var point: Vector3 = box.position + box.size * Vector3(float(ix) / 2.0, float(iy) / 2.0, float(iz) / 2.0)
				for step: int in 60:
					var on: Vector3 = eye.lerp(point, (float(step) + 0.5) / 60.0)
					if on.y >= 0.0 and on.y <= TALL_M and Vector2(on.x, on.z).distance_to(at) <= BODY_M:
						hidden += 1
						break
	return float(hidden) / 27.0
