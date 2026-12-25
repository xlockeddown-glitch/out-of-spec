extends RefCounted
## Slice 425: The Ice Point's drive (CoffeeTruck, GameState.tick_coffee_truck).
## GameClock.elapsed_days is saved and restored; every GameState made here is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const DT: float = 0.5
const SPD: float = 720.0
const PLOT_HALF_M: float = 12.0
const LAMP_CLEAR_M: float = 0.4
## The hour a stop is held to, short of the edges where it is still arriving or leaving.
const EDGE_H: float = 0.06


class FakeWalkers:
	extends Node
	var out: Dictionary = {}
	var riding: Dictionary = {}
	var in_area: Dictionary = {}
	var in_zone: Dictionary = {}


func _none() -> Array[Vector2]:
	var none: Array[Vector2] = []
	return none


func _list(places: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for place: Vector2 in places:
		out.append(place)
	return out


## The clock (days) for a day-hour (6 to 30) on day `day` (0 is the first).
func _clock(dh: float, day: int = 0) -> float:
	return float(day) + (dh - 6.0) / 24.0


func _make_state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	return gs


## Runs `body(gs)` with a GameState of its own, then puts the clock and the guest flag back.
func _with(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var guest: bool = FarmCommands.guest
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


func _finite_pose(pose: Dictionary) -> bool:
	for key: String in ["at", "hatch"]:
		var v: Vector2 = pose[key]
		if not v.is_finite():
			return false
	for key: String in ["yaw", "s", "lift"]:
		if not is_finite(float(pose[key])):
			return false
	return true


## Steps the truck from `state` for `seconds` of running clock, from clock `from_clock`; returns { "state", "clock" }.
func _run(state: Variant, from_clock: float, seconds: float, people: Array[Vector2], vehicles: Array[Vector2], order: bool = false) -> Dictionary:
	var clock: float = from_clock
	var now: Variant = state
	var left: float = seconds
	while left > 1.0e-9:
		var dt: float = minf(DT, left)
		left -= dt
		clock += dt / SPD
		now = CoffeeTruck.step(now, clock, dt, people, vehicles, _none(), order, SPD)
	return { "state": now, "clock": clock }


func _dist(a: Dictionary, b: Dictionary) -> float:
	return Vector2(a["at"]).distance_to(b["at"])


# ---- the data and the route ----

func test_the_timetable_reads_six_stops_ending_at_home() -> String:
	var list: Array[Dictionary] = CoffeeTruck.stops()
	if list.size() != 6 or list.back()["id"] != CoffeeTruck.HOME:
		return "Five plazas and home are the day, got %s." % [list.map(func(s: Dictionary) -> String: return str(s["id"]))]
	for i: int in list.size():
		var stop: Dictionary = list[i]
		if i < 5 and not (stop["post"] as Vector2).is_finite():
			return "%s needs a timetable post." % stop["id"]
		if i < 5 and not (float(stop["arrive"]) < float(stop["until"])):
			return "%s: arrive %s must come before leaving at %s." % [stop["id"], stop["arrive"], stop["until"]]
	if CoffeeTruck.loop_length() < 200.0:
		return "The loop must run past every plaza, got %s m." % CoffeeTruck.loop_length()
	return ""


func test_the_route_keeps_to_the_roads_and_off_the_farm_plot() -> String:
	var points: PackedVector2Array = CoffeeTruck.loop_points()
	if points.size() < 20:
		return "No loop to check."
	var free_zones: Array = []
	for plaza: Dictionary in StationLayout.plazas():
		free_zones.append([StationLayout.point(plaza["at"]), StationLayout.plaza_radius(plaza) + 3.0])
	free_zones.append([PathNetwork.node_at("frost_gate"), CoffeeTruck.HOME_CLIP_M + 3.0])
	for i: int in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		var n: int = maxi(1, int(a.distance_to(b) / 0.5))
		for k: int in n:
			var p: Vector2 = a.lerp(b, float(k) / float(n))
			if absf(p.x) < PLOT_HALF_M and absf(p.y) < PLOT_HALF_M:
				return "The truck must never enter the farm plot, at %s." % p
			var free: bool = false
			for zone: Array in free_zones:
				if p.distance_to(zone[0]) <= zone[1]:
					free = true
			if not free and BiomeData.road_gap(p) > 2.2:
				return "Outside a plaza the truck keeps to a road, but %s is %s m off it." % [p, BiomeData.road_gap(p)]
	return ""


func _obstacles(near: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for seed: int in [0, 1, 2, 3, 7, 42, 424242, 99999]:
		for box: Vector4 in BiomeData.spots(seed):
			if Vector2(box.x, box.y).distance_to(near) < 40.0:
				out.append(Rect2(box.x - box.z, box.y - box.w, 2.0 * box.z, 2.0 * box.w))
		for rect: Rect2 in Structures.fixed_solids(seed):
			if rect.get_center().distance_to(near) < 40.0:
				out.append(rect)
	for box: Vector4 in BiomeData.SCENE_SPOTS:
		out.append(Rect2(box.x - box.z, box.y - box.w, 2.0 * box.z, 2.0 * box.w))
	# The plot itself is checked on the route's centre line; the road hugs its corner, so the 4.4 m body may overhang the edge there.
	for id: String in PathNetwork.nodes():
		var fp: Rect2 = PathNetwork.footprint(id)
		if fp.has_area() and id != PathNetwork.FARM:
			out.append(fp)
		if PathNetwork.is_pad(id):
			out.append(Rect2(PathNetwork.node_at(id) - Vector2.ONE * 2.0, Vector2.ONE * 4.0))
	return out


func _box_hits_rect(at: Vector2, yaw: float, rect: Rect2) -> bool:
	var poly: PackedVector2Array = CoffeeTruck.box_corners(at, yaw)
	var rp := PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0.0), rect.end, rect.position + Vector2(0.0, rect.size.y)])
	return Geometry2D.intersect_polygons(poly, rp).size() > 0


func _cell_is_plaza(p: Vector2) -> bool:
	return StationPlazas.is_plaza_cell(Vector2i(floori(p.x / Terrain.CELL_M), floori(p.y / Terrain.CELL_M)))


func test_the_parking_spots_are_clear_of_everything() -> String:
	var plazas: Dictionary = {}
	for plaza: Dictionary in StationLayout.plazas():
		plazas[str(plaza["id"])] = plaza
	var standing: Array[Vector2] = [Vector2(-88.5, 77.5), Vector2(-35.0, 14.5), PathNetwork.node_at("the_maybe")]
	for id: String in NpcRounds.ids():
		for stop: Dictionary in NpcRounds.stops(id):
			if stop["zone"] == NpcRounds.FARM:
				standing.append(stop["at"])
	for stop: Dictionary in CoffeeTruck.stops():
		var at: Vector2 = stop["at"]
		var yaw: float = stop["yaw"]
		var id: String = str(stop["id"])
		var name: String = "%s's spot" % id
		for rect: Rect2 in _obstacles(at):
			if _box_hits_rect(at, yaw, rect):
				return "%s overlaps the solid %s." % [name, rect]
			if (stop["hatch"] as Vector2) != Vector2.INF and rect.grow(0.3).has_point(stop["hatch"]):
				return "%s: the customer's place %s is inside %s." % [name, stop["hatch"], rect]
		for who: Vector2 in standing:
			if CoffeeTruck.box_hits(at, yaw, who, 0.6, 0.5):
				return "%s is on top of somebody who stands at %s." % [name, who]
		if absf(at.x) < PLOT_HALF_M + 3.0 and absf(at.y) < PLOT_HALF_M + 3.0:
			return "%s is in the farm plot." % name
		if id == CoffeeTruck.HOME:
			continue
		var plaza: Dictionary = plazas[id]
		var f: Vector2 = CoffeeTruck.heading_of(yaw)
		var r: Vector2 = CoffeeTruck.right_of(yaw)
		for i: int in range(-4, 5):
			for j: int in range(-2, 3):
				var p: Vector2 = at + f * (float(i) * 0.55) + r * (float(j) * 0.55)
				if not _cell_is_plaza(p):
					return "%s has its box off the plaza at %s." % [name, p]
		if not _cell_is_plaza(stop["hatch"]):
			return "%s: the customer's place is off the plaza." % name
		var things: Array[Vector2] = []
		things.append_array(StationPlazas.lamp_spots(plaza))
		things.append(StationPlazas.sign_at(plaza))
		things.append_array(DrawnPosts.plaza_lamps(plaza))
		things.append(DrawnPosts.plaza_sign(plaza))
		for thing: Vector2 in things:
			if CoffeeTruck.box_hits(at, yaw, thing, LAMP_CLEAR_M):
				return "%s is within %s m of the lamp or sign at %s." % [name, LAMP_CLEAR_M, thing]
			if thing.distance_to(stop["hatch"]) < 0.8:
				return "%s: a lamp or sign stands at the customer's place." % name
			if thing.distance_to(stop["post"]) < 1.0:
				return "%s: the timetable post is by a lamp or sign at %s." % [name, thing]
		if BiomeData.road_gap(stop["post"]) < 0.3:
			return "%s: the timetable post stands on the road." % name
	return ""


func test_the_driven_line_misses_every_fixed_solid() -> String:
	var points: PackedVector2Array = CoffeeTruck.loop_points()
	var worst: Array = []
	for i: int in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		var d: Vector2 = b - a
		if d.length() < 0.01:
			continue
		var yaw: float = atan2(d.x, d.y)
		var n: int = maxi(1, int(d.length() / 0.5))
		for k: int in n:
			var p: Vector2 = a.lerp(b, float(k) / float(n))
			for rect: Rect2 in _obstacles(p):
				if _box_hits_rect(p, yaw, rect):
					worst.append([p, rect])
					if worst.size() > 2:
						return "The truck drives through solids: %s" % [worst]
	return "" if worst.is_empty() else "The truck drives through solids: %s" % [worst]


func test_the_drive_misses_every_lamp_sign_and_board() -> String:
	# They have no collision, so nothing but this keeps the truck from driving through one.
	# The layout's own spots, which the drawn ones start from, stay free as well.
	var things: Dictionary = {}
	for plaza: Dictionary in StationLayout.plazas():
		var id: String = str(plaza["id"])
		for lamp: Vector2 in StationPlazas.lamp_spots(plaza):
			things[lamp] = "the layout's lamp spot of %s" % id
		for lamp: Vector2 in DrawnPosts.plaza_lamps(plaza):
			things[lamp] = "a lamp of %s" % id
		things[StationPlazas.sign_at(plaza)] = "the layout's sign spot of %s" % id
		things[DrawnPosts.plaza_sign(plaza)] = "the sign of %s" % id
	for stop: Dictionary in CoffeeTruck.stops():
		if (stop["post"] as Vector2) != Vector2.INF:
			things[stop["post"]] = "the timetable board of %s" % stop["id"]
	if things.size() < 30:
		return "Only %d lamps, signs and boards to check." % things.size()
	var points: PackedVector2Array = CoffeeTruck.loop_points()
	for i: int in points.size():
		var a: Vector2 = points[i]
		var d: Vector2 = points[(i + 1) % points.size()] - a
		var n: int = maxi(1, int(d.length() / 0.2))
		for k: int in n:
			var p: Vector2 = a + d * (float(k) / float(n))
			for thing: Vector2 in things:
				if thing.distance_squared_to(p) < 16.0 and CoffeeTruck.box_hits(p, atan2(d.x, d.y), thing, LAMP_CLEAR_M):
					return "At %s the truck drives within %s m of %s, at %s." % [p, LAMP_CLEAR_M, things[thing], thing]
	return ""


# ---- the timetable ----

func test_a_whole_day_follows_the_timetable() -> String:
	var list: Array[Dictionary] = CoffeeTruck.stops()
	var state: Variant = null
	var clock: float = 0.0
	var dh: float = 6.0
	var seen: Dictionary = {}
	var steps: int = int(SPD / DT)
	for i: int in steps:
		clock += DT / SPD
		state = CoffeeTruck.step(state, clock, DT, _none(), _none(), _none(), false, SPD)
		dh = CoffeeTruck.day_hour(clock)
		var pose: Dictionary = CoffeeTruck.pose(state, fposmod(dh, 24.0))
		if pose.is_empty() or not _finite_pose(pose):
			return "The pose must be finite, at %s." % dh
		for stop: Dictionary in list:
			if str(stop["id"]) == CoffeeTruck.HOME:
				continue
			var from_h: float = float(stop["arrive"]) + EDGE_H
			var to_h: float = float(stop["until"]) - EDGE_H
			var h: float = fposmod(dh, 24.0)
			if h >= from_h and h <= to_h:
				seen[stop["id"]] = int(seen.get(stop["id"], 0)) + 1
				if Vector2(pose["at"]).distance_to(stop["at"]) > 0.6 or not bool(pose["serving"]):
					return "At %s the truck should be parked and serving at %s, but it is %s (%s)." % [CoffeeTruck.clock_text(h), stop["id"], pose["at"], pose["serving"]]
	for stop: Dictionary in list:
		if str(stop["id"]) != CoffeeTruck.HOME and int(seen.get(stop["id"], 0)) < 20:
			return "%s was never held for its hours." % stop["id"]
	# The next small hours, home.
	var home: Dictionary = list.back()
	var late: Variant = CoffeeTruck.step(state, _clock(23.5), 0.0, _none(), _none(), _none(), false, SPD)
	state = _run(late, _clock(23.5), 60.0, _none(), _none())["state"]
	var night: Dictionary = CoffeeTruck.pose(state, 1.5)
	if Vector2(night["at"]).distance_to(home["at"]) > 0.6 or bool(night["serving"]):
		return "At night the truck is home, not serving, got %s." % [night]
	return ""


func test_the_clock_jumping_puts_the_truck_where_the_timetable_has_it() -> String:
	var list: Array[Dictionary] = CoffeeTruck.stops()
	var east: Dictionary = list[2]
	var mid: float = (float(east["arrive"]) + float(east["until"])) * 0.5
	var state: Dictionary = CoffeeTruck.placed(_clock(7.0))
	var jumped: Dictionary = CoffeeTruck.step(state, _clock(mid), 1.0, _none(), _none(), _none(), false, SPD)
	var pose: Dictionary = CoffeeTruck.pose(jumped, mid)
	if Vector2(pose["at"]).distance_to(east["at"]) > 0.6 or not bool(pose["serving"]):
		return "After a sleep to mid-stop the truck is at the East Post, got %s." % [pose]
	# Back in time, and on to a far later day.
	for target: float in [_clock(8.0), _clock(19.0, 5), _clock(14.0, 400)]:
		var again: Dictionary = CoffeeTruck.step(jumped, target, 1.0, _none(), _none(), _none(), false, SPD)
		if again.is_empty() or not _finite_pose(CoffeeTruck.pose(again, 12.0)):
			return "A jump to clock %s must give a state." % target
		if not is_equal_approx(float(again["s"]), CoffeeTruck.scheduled_s(CoffeeTruck.day_hour(target))):
			return "A jump to %s puts the truck on the timetable." % target
	# The new day: at 05:59 it is home; running over 06:00 it is still home, then sets off.
	var home_s: float = float(list.back()["s"])
	var before: Dictionary = CoffeeTruck.placed(_clock(29.9))
	if absf(float(before["s"]) - home_s) > 0.6:
		return "Before the day it is home."
	var after: Variant = _run(before, _clock(29.9), 400.0, _none(), _none())["state"]
	if absf(float(CoffeeTruck.pose(after, 6.0)["s"]) - home_s) < 5.0:
		return "A new day sends the truck out again."
	return ""


func test_a_save_taken_mid_drive_and_mid_stop_loads_the_same_truck() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var list: Array[Dictionary] = CoffeeTruck.stops()
		var stop: Dictionary = list[1]
		var cases: Array = [[(float(stop["arrive"]) + float(stop["until"])) * 0.5, "mid-stop"], [float(stop["until"]) + 0.15, "mid-drive"], [8.0, "mid-drive 2"]]
		for item: Array in cases:
			var dh: float = item[0]
			GameClock.elapsed_days = _clock(dh)
			gs.coffee_truck = CoffeeTruck.placed(_clock(dh))
			gs.tick_coffee_truck(3.0)
			var saved: Dictionary = gs.coffee_truck.duplicate(true)
			if saved.is_empty():
				return "The host must have a truck state after a tick."
			if not "coffee_truck" in gs.SAVED_LATER or "coffee_truck" in gs.SAVED_FIELDS:
				return "coffee_truck is a later field: an old save has none."
			var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
			var target: GameStateScript = _make_state()
			var problem: String = target.farm_from_dict(data)
			if problem == "" and var_to_bytes(target.coffee_truck) != var_to_bytes(saved):
				problem = "%s: the truck must load as saved: %s against %s." % [item[1], target.coffee_truck, saved]
			if problem == "" and target.coffee_truck_pose() != gs.coffee_truck_pose():
				problem = "%s: the loaded farm must show the truck where the saved one did." % item[1]
			if problem == "":
				data["coffee_truck"] = JSON.parse_string(JSON.stringify(saved))
				problem = target.farm_from_dict(data)
				if problem == "" and absf(float(target.coffee_truck.get("s", -1.0)) - float(saved["s"])) > 1.0e-6:
					problem = "A truck read from text must load: %s." % target.coffee_truck
			# An old save has no field: the timetable says where it is, and the first tick drives from there.
			if problem == "":
				data.erase("coffee_truck")
				problem = target.farm_from_dict(data)
				if problem == "" and not target.coffee_truck.is_empty():
					problem = "A save from before the truck loads with none."
				if problem == "" and absf(float(target.coffee_truck_pose()["s"]) - CoffeeTruck.scheduled_s(fposmod(dh, 24.0))) > 0.001:
					problem = "With no saved drive the truck is where the timetable has it."
			if problem == "":
				target.coffee_truck = saved.duplicate(true)
				target.new_farm()
				if not target.coffee_truck.is_empty():
					problem = "A new farm starts with no drive."
			target.free()
			if problem != "":
				return problem
		return "")


func test_junk_states_are_cleaned() -> String:
	var length: float = CoffeeTruck.loop_length()
	var good: Dictionary = CoffeeTruck.placed(_clock(10.0))
	var bad: Array = [
		null, 5, "x", [], {}, { "s": "a" }, { "s": NAN, "held": 0.0, "yaw": 0.0, "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 },
		{ "s": 1.0e30, "held": 0.0, "yaw": 0.0, "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 },
		{ "s": 5.0, "held": -3.0, "yaw": 99.0, "clock": -1.0, "hop_from": 3.0, "hop_to": -1.0 },
		{ "s": -7.0, "held": 1.0e9, "yaw": INF, "clock": 1.0e18, "hop_from": 1.0e9, "hop_to": 2.0 },
		{ "s": length * 3.5, "held": 99999.0, "yaw": -50.0, "clock": 2.0, "hop_from": 0.0, "hop_to": length + 5.0 },
	]
	var odd: Dictionary = good.duplicate()
	odd["extra"] = "x"
	bad.append(odd)
	for value: Variant in bad:
		var got: Dictionary = CoffeeTruck.clean(value)
		if got.is_empty():
			continue
		for key: String in ["s", "held", "yaw", "clock", "hop_from", "hop_to"]:
			if not got.has(key) or not is_finite(float(got[key])):
				return "A cleaned state needs a finite %s: %s from %s." % [key, got, value]
		if float(got["s"]) < 0.0 or float(got["s"]) >= length or float(got["held"]) < 0.0 or float(got["held"]) > 3600.0 or absf(float(got["yaw"])) > PI + 0.001:
			return "A cleaned state must be in range: %s from %s." % [got, value]
		if (float(got["hop_from"]) < 0.0) != (float(got["hop_to"]) < 0.0):
			return "A hop has both ends or neither: %s." % [got]
		if got.size() != 6:
			return "A cleaned state has only its six fields: %s." % [got]
		if not _finite_pose(CoffeeTruck.pose(got, 12.0)):
			return "A cleaned state must pose: %s." % [got]
	if CoffeeTruck.clean(good).is_empty() or var_to_bytes(CoffeeTruck.clean(good)) != var_to_bytes(good):
		return "A good state is kept as it is."
	# Whatever is saved, the pose is finite everywhere.
	for k: int in 400:
		var s: float = float(k) * length / 400.0
		var state: Dictionary = { "s": s, "held": float(k % 7), "yaw": float(k) * 0.01, "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 }
		for hour: float in [0.0, 6.0, 12.5, 23.99, 30.0, NAN]:
			var pose: Dictionary = CoffeeTruck.pose(state, hour)
			if pose.is_empty() or not _finite_pose(pose):
				return "The pose at s %s hour %s must be finite, got %s." % [s, hour, pose]
	if not _finite_pose(CoffeeTruck.pose(null, 12.0)) or not _finite_pose(CoffeeTruck.pose("junk", NAN)):
		return "With no usable state the pose is the timetable's."
	return ""


# ---- people in the way ----

func _drive_to_open_road() -> Dictionary:
	# The truck on the road a little past Frost Gate on its first leg, mid-morning.
	return CoffeeTruck.placed(_clock(6.6))


func test_a_person_in_the_way_stops_the_truck_then_it_hops_and_lands_clear() -> String:
	var start: Dictionary = _drive_to_open_road()
	var ahead: Dictionary = CoffeeTruck.pose(start, 6.6)
	var length: float = CoffeeTruck.loop_length()
	# A person standing on the road 14 m ahead of the truck.
	var person: Vector2 = Vector2(CoffeeTruck.pose({ "s": fposmod(float(start["s"]) + 14.0, length), "held": 0.0, "yaw": 0.0, "clock": float(start["clock"]), "hop_from": -1.0, "hop_to": -1.0 }, 6.6)["at"])
	var people: Array[Vector2] = _list([person])
	var state: Variant = start
	var clock: float = float(start["clock"])
	var held_seen: bool = false
	var hopped: bool = false
	var landed: bool = false
	for i: int in int(40.0 / DT):
		var run: Dictionary = _run(state, clock, DT, people, _none())
		state = run["state"]
		clock = run["clock"]
		var pose: Dictionary = CoffeeTruck.pose(state, 7.0)
		if bool(pose["held"]) and not bool(pose["hopping"]):
			held_seen = true
			if CoffeeTruck.box_hits(pose["at"], pose["yaw"], person, 0.05):
				return "Held, but already on the person."
		if bool(pose["hopping"]):
			hopped = true
		elif hopped:
			landed = true
		if float(pose["lift"]) < 0.01 and CoffeeTruck.box_hits(pose["at"], pose["yaw"], person, CoffeeTruck.PERSON_M, 0.0):
			return "The truck overlapped the person at step %s: %s." % [i, pose["at"]]
	if not held_seen:
		return "A person in the way must hold the truck first."
	if not hopped or not landed:
		return "After waiting, the truck must hop and land."
	# It lands past the person and carries on.
	var end: Dictionary = CoffeeTruck.pose(state, 7.0)
	if fposmod(float(end["s"]) - float(start["s"]), length) < 14.0:
		return "The truck should be on past the person, at s %s." % end["s"]
	return ""


func test_a_person_who_walks_off_frees_the_truck_at_once() -> String:
	var start: Dictionary = _drive_to_open_road()
	var length: float = CoffeeTruck.loop_length()
	var spot: Vector2 = Vector2(CoffeeTruck.pose({ "s": fposmod(float(start["s"]) + 9.0, length), "held": 0.0, "yaw": 0.0, "clock": float(start["clock"]), "hop_from": -1.0, "hop_to": -1.0 }, 6.6)["at"])
	var run: Dictionary = _run(start, float(start["clock"]), 8.0, _list([spot]), _none())
	var pose: Dictionary = CoffeeTruck.pose(run["state"], 7.0)
	if not bool(pose["held"]):
		return "The truck waits for the person."
	var go: Dictionary = _run(run["state"], run["clock"], 5.0, _none(), _none())
	var moving: Dictionary = CoffeeTruck.pose(go["state"], 7.0)
	if bool(moving["held"]) or _dist(pose, moving) < 5.0:
		return "With the road clear it drives on."
	return ""


func test_a_rover_in_the_way_is_never_driven_into() -> String:
	var start: Dictionary = _drive_to_open_road()
	var length: float = CoffeeTruck.loop_length()
	var spot: Vector2 = Vector2(CoffeeTruck.pose({ "s": fposmod(float(start["s"]) + 12.0, length), "held": 0.0, "yaw": 0.0, "clock": float(start["clock"]), "hop_from": -1.0, "hop_to": -1.0 }, 6.6)["at"])
	var rovers: Array[Vector2] = _list([spot])
	var state: Variant = start
	var clock: float = float(start["clock"])
	for i: int in int(50.0 / DT):
		var run: Dictionary = _run(state, clock, DT, _none(), rovers)
		state = run["state"]
		clock = run["clock"]
		var pose: Dictionary = CoffeeTruck.pose(state, 7.0)
		if float(pose["lift"]) < 0.01 and CoffeeTruck.box_hits(pose["at"], pose["yaw"], spot, CoffeeTruck.ROVER_M * 0.8, 0.0):
			return "The truck ran into the rover at step %s." % i
	return ""


func test_a_rover_parked_on_the_parking_spot_is_never_driven_into() -> String:
	var list: Array[Dictionary] = CoffeeTruck.stops()
	var stop: Dictionary = list[1]
	var rovers: Array[Vector2] = _list([stop["at"]])
	var state: Variant = CoffeeTruck.placed(_clock(float(stop["arrive"]) - 0.5))
	var clock: float = _clock(float(stop["arrive"]) - 0.5)
	var ever_near: bool = false
	for i: int in int(180.0 / DT):
		var run: Dictionary = _run(state, clock, DT, _none(), rovers)
		state = run["state"]
		clock = run["clock"]
		var pose: Dictionary = CoffeeTruck.pose(state, fposmod(CoffeeTruck.day_hour(clock), 24.0))
		if not _finite_pose(pose):
			return "The pose must stay finite."
		if float(pose["lift"]) < 0.01 and CoffeeTruck.box_hits(pose["at"], pose["yaw"], stop["at"], CoffeeTruck.ROVER_M * 0.8, 0.0):
			return "The truck overlapped a rover parked on its spot at step %s." % i
		if Vector2(pose["at"]).distance_to(stop["at"]) < 12.0:
			ever_near = true
	return "" if ever_near else "The truck should come up to the spot before it waits."


func test_the_pose_never_jumps_when_walking_stops_it() -> String:
	var start: Dictionary = _drive_to_open_road()
	var state: Variant = start
	var clock: float = float(start["clock"])
	var last: Dictionary = CoffeeTruck.pose(state, 7.0)
	var length: float = CoffeeTruck.loop_length()
	var spot: Vector2 = Vector2(CoffeeTruck.pose({ "s": fposmod(float(start["s"]) + 20.0, length), "held": 0.0, "yaw": 0.0, "clock": clock, "hop_from": -1.0, "hop_to": -1.0 }, 6.6)["at"])
	for i: int in int(60.0 / DT):
		var run: Dictionary = _run(state, clock, DT, _list([spot]), _none())
		state = run["state"]
		clock = run["clock"]
		var pose: Dictionary = CoffeeTruck.pose(state, 7.0)
		var step_m: float = _dist(pose, last)
		var limit: float = CoffeeTruck.speed_mps() * DT * 1.5 + 0.1
		if bool(pose["hopping"]) or bool(last["hopping"]):
			limit = (CoffeeTruck.hop_reach_m() + 2.0) / CoffeeTruck.HOP_S * DT * 1.5 + 0.5
		elif bool(last["hopping"]) != bool(pose["hopping"]):
			limit = 2.0
		if step_m > limit:
			return "The truck moved %s m in one step at %s." % [step_m, i]
		last = pose
	return ""


func test_a_hop_waits_in_the_air_while_its_landing_is_taken() -> String:
	var start: Dictionary = _drive_to_open_road()
	var length: float = CoffeeTruck.loop_length()
	var at_s := func(more: float) -> Vector2:
		return Vector2(CoffeeTruck.pose({ "s": fposmod(float(start["s"]) + more, length), "held": 0.0, "yaw": 0.0, "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 }, 6.6)["at"])
	var people: Array[Vector2] = _list([at_s.call(9.0)])
	var state: Variant = start
	var clock: float = float(start["clock"])
	var last: Dictionary = {}
	var airborne: int = 0
	var crowd: bool = false
	for i: int in 1200:
		clock += 0.05 / SPD
		state = CoffeeTruck.step(state, clock, 0.05, people, _none(), _none(), false, SPD)
		var pose: Dictionary = CoffeeTruck.pose(state, 7.0)
		if not last.is_empty() and _dist(pose, last) > 2.0 * CoffeeTruck.hop_reach_m() / CoffeeTruck.HOP_S * 0.05 + 0.1:
			return "The truck jumped %s m in a twentieth of a second at step %s." % [_dist(pose, last), i]
		if not last.is_empty() and absf(float(pose["lift"]) - float(last["lift"])) > CoffeeTruck.hop_height_m() * 0.1:
			return "The truck's height jumped from %s to %s at step %s." % [last["lift"], pose["lift"], i]
		last = pose
		if bool(pose["hopping"]):
			airborne += 1
			if airborne == 40:
				# Late in the hop a crowd fills the road everywhere it could come down.
				crowd = true
				for k: int in 60:
					people.append(at_s.call(float(k)))
		if airborne > 300 and crowd:
			if not bool(pose["hopping"]) or float(pose["lift"]) < CoffeeTruck.hop_height_m() * 0.5:
				return "With nowhere to land it should wait up in the air, got %s." % [pose]
			break
	if airborne <= 300:
		return "The truck should have hopped and stayed up, got %s steps in the air." % airborne
	var down: Dictionary = _run(state, clock, 6.0, _none(), _none())
	var end: Dictionary = CoffeeTruck.pose(down["state"], 7.0)
	return "" if not bool(end["hopping"]) and float(end["lift"]) < 0.01 else "With the road clear it should land, got %s." % [end]


func test_a_clock_jump_puts_it_short_of_a_stop_somebody_stands_on() -> String:
	var length: float = CoffeeTruck.loop_length()
	for index: int in CoffeeTruck.stops().size():
		var stop: Dictionary = CoffeeTruck.stops()[index]
		var clock: float = _clock(float(stop["arrive"]) + 0.3, 1)
		var before: Dictionary = CoffeeTruck.placed(_clock(7.0))
		var people: Array[Vector2] = _list([stop["at"]])
		var state: Dictionary = CoffeeTruck.step(before, clock, 0.05, people, _none(), _none(), false, SPD)
		var pose: Dictionary = CoffeeTruck.pose(state, fposmod(CoffeeTruck.day_hour(clock), 24.0))
		var short: float = fposmod(float(stop["s"]) - float(state["s"]), length)
		if bool(pose["hopping"]) or CoffeeTruck.box_hits(pose["at"], pose["yaw"], stop["at"], CoffeeTruck.PERSON_M):
			return "At %s it must not be put down on somebody." % stop["id"]
		if short <= 0.0 or short > CoffeeTruck.hop_reach_m():
			return "At %s it should wait just before its stop, not %s m short of it." % [stop["id"], short]
		# Once they walk off it drives up and stands at its stop, not once more round the station.
		var run: Dictionary = _run(state, clock, 8.0, _none(), _none())
		if absf(float(run["state"]["s"]) - float(stop["s"])) > CoffeeTruck.AT_M:
			return "At %s it should be parked again, but is at s %s, not %s." % [stop["id"], run["state"]["s"], stop["s"]]
	return ""


func test_held_up_just_out_of_a_plaza_it_still_names_that_plaza() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var list: Array[Dictionary] = CoffeeTruck.stops()
		var length: float = CoffeeTruck.loop_length()
		for index: int in list.size() - 1:
			var stop: Dictionary = list[index]
			if stop["id"] == CoffeeTruck.HOME:
				continue
			var next: Dictionary = list[(index + 1) % list.size()]
			GameClock.elapsed_days = _clock(float(stop["until"]) + 0.05)
			gs.coffee_truck = { "s": fposmod(float(stop["s"]) + 2.0, length), "held": 3.0, "yaw": float(stop["yaw"]), "clock": GameClock.elapsed_days, "hop_from": -1.0, "hop_to": -1.0 }
			var pose: Dictionary = gs.coffee_truck_pose()
			if not bool(pose["serving"]) or pose["stop"] != stop["id"]:
				return "2 m out of %s it serves there, got %s." % [stop["id"], pose]
			var status: Dictionary = gs.coffee_truck_status()
			if not str(stop["name"]) in str(status["now"]) or not str(next["name"]) in str(status["next"]):
				return "2 m out of %s the board should say so and name %s next, got %s." % [stop["id"], next["name"], status]
			# Held up half way it is still driving there.
			var half: float = fposmod(float(next["s"]) - float(stop["s"]), length) * 0.5
			gs.coffee_truck["s"] = fposmod(float(stop["s"]) + half, length)
			for hop: float in [-1.0, float(gs.coffee_truck["s"])]:
				gs.coffee_truck["hop_from"] = hop
				gs.coffee_truck["hop_to"] = hop
				status = gs.coffee_truck_status()
				if not str(next["name"]) in str(status["next"]) or "Home for the night" in str(status["now"]):
					return "Stopped on the way to %s the board says %s." % [next["name"], status]
		return "")


# ---- orders ----

func test_an_open_order_holds_the_truck_but_only_so_long() -> String:
	var list: Array[Dictionary] = CoffeeTruck.stops()
	var here: Dictionary = list[1]
	var leave_at: float = float(list[2]["leave"])
	# Just before it would leave.
	var state: Variant = CoffeeTruck.placed(_clock(leave_at - 0.05))
	var clock: float = _clock(leave_at - 0.05)
	var run: Dictionary = _run(state, clock, 20.0, _none(), _none(), true)
	if _dist(CoffeeTruck.pose(run["state"], leave_at), here) > 0.6:
		return "With an order open it waits at the stop."
	var hold: float = CoffeeTruck.order_hold_s()
	run = _run(run["state"], run["clock"], hold + 30.0, _none(), _none(), true)
	if _dist(CoffeeTruck.pose(run["state"], leave_at + 1.5), here) < 3.0:
		return "A waiting order cannot hold the truck for ever (limit %s s)." % hold
	# With no order it sets off on time.
	var plain: Dictionary = _run(CoffeeTruck.placed(_clock(leave_at - 0.05)), _clock(leave_at - 0.05), 20.0, _none(), _none())
	if _dist(CoffeeTruck.pose(plain["state"], leave_at + 0.5), here) < 3.0:
		return "With no order it leaves at its time."
	return ""


# ---- the host, guests and the view's helpers ----

func test_the_host_ticks_and_poses() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var list: Array[Dictionary] = CoffeeTruck.stops()
		GameClock.elapsed_days = _clock(float(list[1]["arrive"]) + 0.3)
		gs.coffee_truck = CoffeeTruck.placed(GameClock.elapsed_days)
		var pose: Dictionary = gs.coffee_truck_pose()
		if not bool(pose["serving"]) or str(pose["stop"]) != "works_yard":
			return "Parked at the Works Yard it serves, got %s." % [pose]
		var status: Dictionary = gs.coffee_truck_status()
		if not "Works Yard" in str(status["now"]) or not str(status["now"]).begins_with("Parked"):
			return "The status names where it is parked, got %s." % [status]
		if not str(status["next"]).begins_with("Next:") or not ":" in str(status["next"]):
			return "The status names the next stop and a time, got %s." % [status]
		# Running the clock ticks it.
		var before: Dictionary = gs.coffee_truck.duplicate()
		GameClock.elapsed_days += 1.0 / SPD
		gs.tick_coffee_truck(1.0)
		if gs.coffee_truck.is_empty() or float(gs.coffee_truck["clock"]) <= float(before["clock"]):
			return "The host's tick must step the state on."
		if is_finite(float(gs.coffee_truck["s"])) == false:
			return "The state must stay finite."
		return "")


func test_guests_never_tick_and_see_the_host_s_place() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var list: Array[Dictionary] = CoffeeTruck.stops()
		GameClock.elapsed_days = _clock(float(list[3]["arrive"]) + 0.3)
		var host_state: Dictionary = CoffeeTruck.placed(GameClock.elapsed_days)
		gs.coffee_truck = host_state.duplicate(true)
		FarmCommands.guest = true
		GameClock.elapsed_days += 5.0 / SPD
		gs.tick_coffee_truck(5.0)
		if var_to_bytes(gs.coffee_truck) != var_to_bytes(host_state):
			return "A guest must not drive the truck."
		var pose: Dictionary = gs.coffee_truck_pose()
		if Vector2(pose["at"]).distance_to(list[3]["at"]) > 0.6:
			return "A guest sees the truck where the host's state puts it, got %s." % [pose["at"]]
		# A guest who joins late loads the farm and sees it too.
		FarmCommands.guest = false
		var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var late: GameStateScript = _make_state()
		FarmCommands.guest = true
		var problem: String = late.farm_from_dict(data)
		if problem == "" and late.coffee_truck_pose() != pose:
			problem = "A late joiner sees the truck where it is: %s against %s." % [late.coffee_truck_pose(), pose]
		FarmCommands.guest = false
		late.free()
		return problem)


func test_the_hatch_is_on_the_right_hand_side_of_the_truck() -> String:
	for yaw: float in [0.0, 0.7, 1.57, 3.0, -2.0]:
		var at := Vector2(10.0, -4.0)
		var hatch: Vector2 = CoffeeTruck.hatch_of(at, yaw)
		var local: Vector3 = Transform3D(Basis(Vector3.UP, yaw + PI), Vector3(at.x, 0.0, at.y)).affine_inverse() * Vector3(hatch.x, 0.0, hatch.y)
		# The model's hatch is on its +X side, so in its own frame the customer stands at +X, mid-length.
		if local.x < CoffeeTruck.width_m() * 0.5 or absf(local.z) > 0.01:
			return "At yaw %s the hatch point is %s in the truck's own frame; it belongs at +X." % [yaw, local]
	return ""


func test_the_view_stands_in_for_missing_models_and_guards_its_solid() -> String:
	var view: CoffeeTruckView = CoffeeTruckView.make()
	var host := Node3D.new()
	host.add_child(view)
	(Engine.get_main_loop() as SceneTree).root.add_child(host)
	var elapsed: float = GameClock.elapsed_days
	var list: Array[Dictionary] = CoffeeTruck.stops()
	GameClock.elapsed_days = _clock(float(list[1]["arrive"]) + 0.3)
	GameState.coffee_truck = CoffeeTruck.placed(GameClock.elapsed_days)
	var problem: String = ""
	var body: StaticBody3D = view.find_child("TruckSolid", true, false) as StaticBody3D
	var spots: Array[Vector3] = []
	view.local_spots = func() -> Array[Vector3]: return spots
	if body != null and body.collision_layer != 0:
		problem = "Before the truck is in its place its solid sits at the origin, so it must be off."
	view.sync(0.1)
	if problem == "" and (body == null or body.collision_layer != 1 or body.collision_mask != 0):
		problem = "The truck's solid is on layer 1 and looks at nothing."
	var stop: Dictionary = list[1]
	if problem == "":
		spots.append(Vector3(stop["at"].x, stop["at"].y, CoffeeTruck.PERSON_M))
		view.sync(0.1)
		if body.collision_layer != 0:
			problem = "A person inside the truck must switch its solid off."
	if problem == "":
		spots[0] = Vector3(stop["at"].x + 7.0, stop["at"].y, CoffeeTruck.PERSON_M)
		view.sync(0.1)
		if body.collision_layer != 1:
			problem = "Once the person is clear the solid comes back."
	if problem == "" and view.nearest_post_stop(stop["post"], 1.0) != "works_yard":
		problem = "The nearest post to its own spot names its stop."
	if problem == "" and view.find_children("Post_*", "Node3D", false, false).size() != 5:
		problem = "Five timetable posts, one per plaza."
	GameClock.elapsed_days = elapsed
	GameState.coffee_truck = {}
	host.free()
	return problem


func test_the_hatch_and_the_boards_face_the_camera_at_every_plaza() -> String:
	# The farm camera looks from +x +z, so that is where a customer and a reader stand.
	var camera := Vector2(1.0, 1.0).normalized()
	for stop: Dictionary in CoffeeTruck.stops():
		if str(stop["id"]) == CoffeeTruck.HOME:
			continue
		var facing: float = CoffeeTruck.right_of(float(stop["yaw"])).dot(camera)
		if facing < 0.7:
			return "At %s the hatch faces %s of the way to the camera; it needs 0.7." % [stop["id"], facing]
	var board: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, CoffeeTruckView.BOARD_YAW)
	if Vector2(board.x, board.z).dot(camera) < 0.99:
		return "The timetable boards face %s, away from the camera." % board
	return ""


func test_the_truck_and_its_boards_stand_on_the_ground_as_it_is_dug() -> String:
	var view: CoffeeTruckView = CoffeeTruckView.make()
	var elapsed: float = GameClock.elapsed_days
	var stop: Dictionary = CoffeeTruck.stops()[1]
	GameClock.elapsed_days = _clock(float(stop["arrive"]) + 0.3)
	GameState.coffee_truck = CoffeeTruck.placed(GameClock.elapsed_days)
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.sync(0.1)
	var problem: String = ""
	var truck: Node3D = view.get_node(^"Truck") as Node3D
	var ground: float = Terrain.height(stop["at"], GameState.dug)
	if absf(truck.position.y - ground) > 0.01:
		problem = "The parked truck is at height %s on ground at %s." % [truck.position.y, ground]
	var post: Node3D = view.get_node(^"Post_works_yard") as Node3D
	ground = Terrain.height(stop["post"], GameState.dug)
	if problem == "" and absf(post.position.y - ground) > 0.01:
		problem = "The board is at height %s on ground at %s." % [post.position.y, ground]
	GameClock.elapsed_days = elapsed
	GameState.coffee_truck = {}
	view.free()
	return problem


func test_a_new_farm_keeps_its_rover_on_the_ground_and_the_truck_watches_it() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var held: Dictionary = SaveGame.snapshot()
	var opened: bool = SaveGame.farm_open
	SaveGame.farm_open = false
	var scene: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	tree.root.add_child(scene)
	var rover: RoverController = scene.get("_rover") as RoverController
	var start: Vector3 = rover.global_position
	for i: int in 30:
		await tree.physics_frame
	var problem: String = ""
	if absf(rover.global_position.y - start.y) > 0.3:
		problem = "The rover started at %s and is at %s half a second later." % [start, rover.global_position]
	# On foot or not, the parked rover is one of the things the solid must not press on.
	var seen: bool = false
	for spot: Vector3 in scene.call("_coffee_truck_guard_spots") as Array[Vector3]:
		seen = seen or Vector2(spot.x, spot.y).distance_to(Vector2(rover.global_position.x, rover.global_position.z)) < 0.01
	if problem == "" and not seen:
		problem = "The truck's guard leaves out the rover standing on the farm."
	# Its circles are as long and as wide as the rover's real body, so the solid is there on touch.
	var nose: Vector3 = rover.global_transform.basis.z.normalized()
	var reach := Vector2.ZERO
	for spot: Vector3 in scene.call("_coffee_truck_guard_spots") as Array[Vector3]:
		var rel := Vector2(spot.x - rover.global_position.x, spot.y - rover.global_position.z)
		if rel.length() < 1.5:
			var along: float = absf(rel.dot(Vector2(nose.x, nose.z).normalized()))
			reach = reach.max(Vector2(sqrt(maxf(rel.length_squared() - along * along, 0.0)) + spot.z, along + spot.z))
	if problem == "" and reach.distance_to(StonePieces.ROVER_HALF) > 0.03:
		problem = "The rover's guard reaches %s; its body reaches %s." % [reach, StonePieces.ROVER_HALF]
	# And its corners are in one, or the solid could come on with a corner inside.
	var ahead := Vector2(nose.x, nose.z).normalized()
	for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var tip: Vector2 = Vector2(rover.global_position.x, rover.global_position.z) + ahead * corner.y * StonePieces.ROVER_HALF.y \
				+ Vector2(ahead.y, -ahead.x) * corner.x * StonePieces.ROVER_HALF.x
		var gap: float = INF
		for spot: Vector3 in scene.call("_coffee_truck_guard_spots") as Array[Vector3]:
			gap = minf(gap, Vector2(spot.x, spot.y).distance_to(tip) - spot.z)
		if problem == "" and gap > 0.07:
			problem = "The guard misses the rover's corner %s by %.2f m." % [corner, gap]
	scene.free()
	var restored: String = SaveGame.restore(held)
	SaveGame.farm_open = opened
	CoopWalkers.forget()
	return problem if problem != "" else restored


## A truck view at `state`, handed to `body(view, solid, spots)`; `spots` is what the farm would tell it.
func _with_view(state: Dictionary, body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	GameState.coffee_truck = state
	var view: CoffeeTruckView = CoffeeTruckView.make()
	var spots: Array[Vector3] = []
	view.local_spots = func() -> Array[Vector3]: return spots
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.sync(0.1)
	var out: Variant = body.call(view, view.find_child("TruckSolid", true, false) as StaticBody3D, spots)
	view.free()
	GameState.coffee_truck = {}
	GameClock.elapsed_days = elapsed
	return out if out is String else "The test stopped early."


func test_the_parked_truck_is_solid_on_touch_and_lets_out_anyone_inside() -> String:
	var stop: Dictionary = CoffeeTruck.stop("works_yard")
	var yaw: float = float(stop["yaw"])
	var state: Dictionary = { "s": float(stop["s"]), "held": 0.0, "yaw": yaw, "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 }
	return _with_view(state, func(view: CoffeeTruckView, solid: StaticBody3D, spots: Array[Vector3]) -> String:
		for radius: float in [Walker.RADIUS_M, StonePieces.ROVER_HALF.x]:
			# How far from touching its side, and whether the side is solid then; in this order.
			for step: Array in [[1.0, 1], [0.02, 1], [-0.05, 1], [-0.3, 0], [-0.05, 0], [0.01, 0], [0.05, 1]]:
				var out: Vector2 = CoffeeTruck.right_of(yaw) * (CoffeeTruck.width_m() * 0.5 + radius + float(step[0]))
				var at: Vector2 = Vector2(stop["at"]) + out
				spots.assign([Vector3(at.x, at.y, radius)])
				view.sync(0.1)
				if solid.collision_layer != int(step[1]):
					return "A body of radius %s, %s m off the parked truck: its solid is on layer %d, it should be %d." % [radius, step[0], solid.collision_layer, step[1]]
		return "")


func test_the_driving_truck_never_reaches_anyone_with_its_solid_on() -> String:
	var length: float = CoffeeTruck.loop_length()
	var state: Dictionary = { "s": fposmod(float(CoffeeTruck.stop("works_yard")["s"]) + 40.0, length), "held": 0.0, "yaw": 0.0, "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 }
	return _with_view(state, func(view: CoffeeTruckView, solid: StaticBody3D, spots: Array[Vector3]) -> String:
		var pose: Dictionary = GameState.coffee_truck_pose()
		if not bool(pose["driving"]):
			return "Between stops it drives, got %s." % [pose]
		var radius: float = Walker.RADIUS_M
		for step: Array in [[2.0, 1], [0.3, 1], [0.05, 0], [0.3, 0], [0.6, 1]]:
			var at: Vector2 = Vector2(pose["at"]) + CoffeeTruck.heading_of(float(pose["yaw"])) * (CoffeeTruck.length_m() * 0.5 + radius + float(step[0]))
			spots.assign([Vector3(at.x, at.y, radius)])
			view.sync(0.1)
			if solid.collision_layer != int(step[1]):
				return "Somebody %s m ahead of the driving truck: its solid is on layer %d, it should be %d." % [step[0], solid.collision_layer, step[1]]
		return "")


func test_it_honks_at_anyone_in_its_way_near_a_plaza_too_but_not_while_parked() -> String:
	var stop: Dictionary = CoffeeTruck.stop("works_yard")
	for row: Array in [[0.0, 0.0, false], [3.0, 2.0, true], [3.0, 0.0, false], [40.0, 2.0, true]]:
		var state: Dictionary = { "s": float(stop["s"]) + float(row[0]), "held": float(row[1]), "yaw": float(stop["yaw"]), "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 }
		var problem: String = _with_view(state, func(view: CoffeeTruckView, _solid: StaticBody3D, _spots: Array[Vector3]) -> String:
			var honks: bool = view._honking(GameState.coffee_truck_pose())
			return "" if honks == bool(row[2]) else "%s m past its stop, held %s s: honking is %s." % [row[0], row[1], honks])
		if problem != "":
			return problem
	return ""
