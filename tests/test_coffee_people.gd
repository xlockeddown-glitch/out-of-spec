extends RefCounted
## Slice 503: Maple Brimble at The Ice Point's hatch, the people who wait beside it and Odalys in the
## dome wear modelled bodies, and those at the truck are never in anybody's way.

const PARTS: Array[String] = ["Torso", "Head", "Eyes", "EyesShut", "ArmL", "ArmR", "LegL", "LegR"]
const MOST_TRIANGLES: int = 30000
const MOST_SURFACES: int = 60
const FROM_HATCH_M: float = 1.5
const FROM_THINGS_M: float = 1.2
const DAYS: int = 60


func _stops() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for stop: Dictionary in CoffeeTruck.stops():
		if str(stop["id"]) != CoffeeTruck.HOME:
			out.append(stop)
	return out


func _customers() -> Array[String]:
	var out: Array[String] = []
	for person: String in CoffeeTruckQueue.PEOPLE:
		for clothes: String in CoffeeTruckQueue.CLOTHES:
			out.append("%s_%s" % [person, clothes])
	return out


## The view with the truck standing at `stop_id`, `hours` into its stay there on day 9.
func _at_stop(stop_id: String, hours: float, body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var state: Dictionary = GameState.coffee_truck
	var reduced: bool = GameSettings.reduced_effects()
	var stop: Dictionary = CoffeeTruck.stop(stop_id)
	GameState.coffee_truck = {"s": float(stop["s"]), "held": 0.0, "yaw": float(stop["yaw"]), "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0}
	_set_hour(float(stop["arrive"]) + hours)
	var view: CoffeeTruckView = CoffeeTruckView.make()
	var spots: Array[Vector3] = []
	view.local_spots = func() -> Array[Vector3]: return spots
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	for i: int in 12:
		view.sync(0.1)
	var out: Variant = body.call(view, spots)
	view.free()
	GameSettings.set_reduced_effects(reduced)
	GameState.coffee_truck = state
	GameClock.elapsed_days = elapsed
	return out if out is String else "The test stopped early."


func _set_hour(hour: float) -> void:
	GameClock.elapsed_days = 9.0 + fposmod(hour - 6.0, 24.0) / 24.0


## How many of the people are drawn, a little or wholly.
func _drawn(queue: CoffeeTruckQueue) -> int:
	var out: int = 0
	for person: Dictionary in queue._people:
		out += 1 if queue.visible and (person["node"] as Node3D).visible else 0
	return out


func test_every_place_is_clear_of_the_road_the_hatch_and_everything_that_stands_there() -> String:
	var plazas: Dictionary = {}
	for plaza: Dictionary in StationLayout.plazas():
		plazas[str(plaza["id"])] = plaza
	var standing: Array[Vector2] = [Vector2(-88.5, 77.5), Vector2(-35.0, 14.5), PathNetwork.node_at("the_maybe")]
	for id: String in NpcRounds.ids():
		for stop: Dictionary in NpcRounds.stops(id):
			if stop["zone"] == NpcRounds.FARM:
				standing.append(stop["at"])
	if _stops().size() != 5 or CoffeeTruckQueue.PLACES.size() != 5:
		return "Five stops serve, so five of them need places."
	for stop: Dictionary in _stops():
		var id: String = str(stop["id"])
		var at: Vector2 = stop["at"]
		var yaw: float = stop["yaw"]
		var things: Array[Vector2] = standing.duplicate()
		things.append(Fishing.DINER)
		things.append(Fishing.FALLBACK)
		things.append(stop["post"])
		things.append_array(StationPlazas.lamp_spots(plazas[id]))
		things.append(StationPlazas.sign_at(plazas[id]))
		things.append_array(DrawnPosts.plaza_lamps(plazas[id]))
		things.append(DrawnPosts.plaza_sign(plazas[id]))
		var taken: Array[Vector2] = []
		for index: int in (CoffeeTruckQueue.PLACES[id] as Array).size():
			var p: Vector2 = CoffeeTruckQueue.place(id, index, at, yaw)
			var name: String = "%s, place %d at %s" % [id, index, p]
			if not StationPlazas.is_plaza_cell(Vector2i(floori(p.x / Terrain.CELL_M), floori(p.y / Terrain.CELL_M))):
				return "%s is off the plaza." % name
			if BiomeData.on_road(p):
				return "%s is on the road." % name
			if CoffeeTruck.box_hits(at, yaw, p, 0.4):
				return "%s is in the truck." % name
			if p.distance_to(CoffeeTruck.hatch_of(at, yaw)) < FROM_HATCH_M:
				return "%s is in the way of whoever orders." % name
			for thing: Vector2 in things:
				if thing.distance_to(p) < FROM_THINGS_M:
					return "%s is too near what stands at %s." % [name, thing]
			for box: Vector4 in BiomeData.spots(7) + BiomeData.SCENE_SPOTS:
				if Rect2(box.x - box.z, box.y - box.w, 2.0 * box.z, 2.0 * box.w).grow(0.3).has_point(p):
					return "%s is inside the solid %s." % [name, box]
			for other: Vector2 in taken:
				if other.distance_to(p) < 1.0:
					return "%s is on top of the place at %s." % [name, other]
			taken.append(p)
			if index == CoffeeTruckQueue.ROOMY:
				var pram: Vector2 = p + CoffeeTruckQueue.facing(id, index, yaw) * CoffeeTruckQueue.PRAM_M
				if CoffeeTruck.box_hits(at, yaw, pram, 0.4) or pram.distance_to(CoffeeTruck.hatch_of(at, yaw)) < 1.0:
					return "%s: the pram would stand in the truck or on whoever orders." % name
	return ""


func test_who_comes_hangs_on_the_stop_and_the_day_alone() -> String:
	var named: Array[String] = []
	for customer: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string("res://data/coffee_truck.json"))["vendor"] as Dictionary)["customers"]:
		named.append(str(customer["id"]))
	if named.is_empty():
		return "The vendor's named customers should be found."
	var known: Array[String] = _customers()
	var sizes: Dictionary[int, bool] = {}
	var seen: Dictionary[String, bool] = {}
	for stop: Dictionary in CoffeeTruck.stops():
		var id: String = str(stop["id"])
		for day: int in DAYS:
			seed(day)  # the game's own dice change nothing
			var people: Array[Dictionary] = CoffeeTruckQueue.who(id, day)
			if people != CoffeeTruckQueue.who(id, day):
				return "%s on day %d drew two different queues." % [id, day]
			if id == CoffeeTruck.HOME:
				if not people.is_empty():
					return "Nobody waits while the truck is at home."
				continue
			sizes[people.size()] = true
			var places: Dictionary[int, bool] = {}
			var persons: Dictionary[String, bool] = {}
			var cups: int = 0
			for one: Dictionary in people:
				var who: String = one["id"]
				if who not in known or who in named or who.trim_prefix("cust_") in named:
					return "%s should not be drawn at the truck." % who
				if who.begins_with(CoffeeTruckQueue.WITH_PRAM) and one["place"] != CoffeeTruckQueue.ROOMY:
					return "%s on day %d: the pram has no room." % [id, day]
				seen[who] = true
				places[one["place"]] = true
				persons[who.left(-2)] = true
				cups += 1 if who in CoffeeTruckQueue.WITH_CUP else 0
			if places.size() != people.size() or persons.size() != people.size() or cups == 0:
				return "%s on day %d: a place or person came twice, or nobody has a cup: %s" % [id, day, people]
	if sizes.size() != 2 or not sizes.has(3) or not sizes.has(4):
		return "Three or four should wait, not %s." % [sizes.keys()]
	return "" if seen.size() == known.size() else "Only %s ever come." % [seen.keys()]


func test_they_are_there_while_it_serves_and_gone_before_it_leaves() -> String:
	return _at_stop("market_square", 0.8, func(view: CoffeeTruckView, _spots: Array[Vector3]) -> String:
		var queue: CoffeeTruckQueue = view._queue
		var expected: int = CoffeeTruckQueue.who("market_square", 9).size()
		if _drawn(queue) != expected:
			return "%d should stand there, not %d." % [expected, _drawn(queue)]
		if view._lean.is_ancestor_of(queue):
			return "They should not lean with the truck."
		var stop: Dictionary = CoffeeTruck.stop("market_square")
		_set_hour(float(stop["until"]) - 0.02)
		if not bool(GameState.coffee_truck_pose()["serving"]):
			return "The truck should still serve just before it leaves."
		for i: int in 6:
			view.sync(0.1)
		if _drawn(queue) != 0:
			return "They should be gone before the truck leaves."
		_set_hour(float(stop["arrive"]) + 1.0)
		for i: int in 12:
			view.sync(0.1)
		if _drawn(queue) != expected:
			return "They should be back in the middle of the stay."
		GameState.coffee_truck["s"] = float(stop["s"]) + 6.0
		_set_hour(float(stop["until"]) + 0.1)
		for i: int in 40:
			view.sync(0.1)
		return "" if _drawn(queue) == 0 else "Nobody should wait beside a truck that has gone.")


func test_an_open_order_that_holds_the_truck_does_not_bring_them_back() -> String:
	return _at_stop("market_square", 0.8, func(view: CoffeeTruckView, _spots: Array[Vector3]) -> String:
		var stop: Dictionary = CoffeeTruck.stop("market_square")
		var day_s: float = GameClock.seconds_per_day
		var hold_h: float = CoffeeTruck.order_hold_s() * 24.0 / day_s
		_set_hour(float(stop["until"]) - 0.1)
		GameState.coffee_truck["clock"] = GameClock.elapsed_days
		var past: float = -0.1
		var held_past: int = 0
		while past < hold_h - 0.1:
			past += 0.05
			_set_hour(float(stop["until"]) + past)
			GameState.coffee_truck = CoffeeTruck.step(GameState.coffee_truck, GameClock.elapsed_days, 0.05 * day_s / 24.0, [], [], [], true, day_s)
			if not bool(GameState.coffee_truck_pose()["serving"]):
				return "The order should hold the truck %.2f h past its hour." % past
			for i: int in 6:
				view.sync(0.1)
			if past > 0.0:
				held_past += 1
				if _drawn(view._queue) != 0:
					return "%d stand there again %.2f h past the leave hour, while an order holds the truck." % [_drawn(view._queue), past]
		if held_past < 3:
			return "The truck was hardly held, so this proves nothing."
		_move_to(view, "east_post", 9)
		return _wrong_people(view._queue, "east_post", 9))


func test_the_hours_they_are_gone_hold_across_midnight() -> String:
	var day_s: float = GameClock.DEFAULT_SECONDS_PER_DAY
	var hold_h: float = CoffeeTruck.order_hold_s() * 24.0 / day_s
	for until: float in [18.0, 0.02, 23.99, 0.0, 1.0]:
		var arrive: float = fposmod(until - 3.0, 24.0)
		for row: Array in [[-2.9, false], [-1.5, false], [-0.1, false], [-0.03, true], [0.0, true], [0.02, true], [hold_h * 0.5, true], [hold_h, true]]:
			if CoffeeTruckQueue.leaving(arrive, until, fposmod(until + float(row[0]), 24.0), day_s) != bool(row[1]):
				return "Until %.2f, %.2f h on: leaving should be %s." % [until, row[0], row[1]]
		# A day so short that the hold would last into the next stay still lets them come.
		if CoffeeTruckQueue.leaving(arrive, until, fposmod(arrive + 0.5, 24.0), 40.0):
			return "Until %.2f: a long hold should not empty the next stay." % until
	return ""


func test_another_stop_or_another_day_brings_other_people() -> String:
	return _at_stop("market_square", 0.8, func(view: CoffeeTruckView, _spots: Array[Vector3]) -> String:
		var queue: CoffeeTruckQueue = view._queue
		var wrong: String = _wrong_people(queue, "market_square", 9)
		if wrong != "":
			return wrong
		var day: int = 10
		while CoffeeTruckQueue.who("east_post", day) == CoffeeTruckQueue.who("east_post", 9):
			day += 1
		for step: Array in [["east_post", 9], ["east_post", day]]:
			var old: Array[Node] = _bodies(queue)
			_move_to(view, step[0], step[1])
			for body: Variant in old:
				if is_instance_valid(body):
					return "%s, day %d: somebody from before is still there." % step
			wrong = _wrong_people(queue, step[0], step[1])
			if wrong != "":
				return wrong
		return "")


## Puts the truck at `stop_id`, half an hour into its stay on day `day`, with the view still running.
func _move_to(view: CoffeeTruckView, stop_id: String, day: int) -> void:
	var stop: Dictionary = CoffeeTruck.stop(stop_id)
	GameState.coffee_truck = {"s": float(stop["s"]), "held": 0.0, "yaw": float(stop["yaw"]), "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0}
	view._shown_s = -1.0
	_set_hour(float(stop["arrive"]) + 0.5)
	GameClock.elapsed_days += day - 9
	for i: int in 12:
		view.sync(0.1)


func _bodies(queue: CoffeeTruckQueue) -> Array[Node]:
	var bodies: Array[Node] = []
	for child: Node in queue.get_children():
		if child != queue._seen:
			bodies.append(child)
	return bodies


## What is wrong with those who stand at `stop_id` on day `day`; "" when they are the right ones.
func _wrong_people(queue: CoffeeTruckQueue, stop_id: String, day: int) -> String:
	var due: Array[Dictionary] = CoffeeTruckQueue.who(stop_id, day)
	var stop: Dictionary = CoffeeTruck.stop(stop_id)
	if _bodies(queue).size() != due.size() or queue._people.size() != due.size() or _drawn(queue) != due.size():
		return "%s, day %d: %d are due, %d are in the tree and %d drawn." % [stop_id, day, due.size(), _bodies(queue).size(), _drawn(queue)]
	for i: int in due.size():
		var at: Vector2 = CoffeeTruckQueue.place(stop_id, due[i]["place"], stop["at"], stop["yaw"])
		if queue._people[i]["id"] != due[i]["id"] or (queue._people[i]["at"] as Vector2).distance_to(at) > 0.1:
			return "%s, day %d: %s should stand at %s." % [stop_id, day, due[i]["id"], at]
	return ""


func test_nobody_waits_at_home() -> String:
	return _at_stop(CoffeeTruck.HOME, 0.5, func(view: CoffeeTruckView, _spots: Array[Vector3]) -> String:
		return "" if _drawn(view._queue) == 0 else "Nobody waits while the truck is at home.")


func test_whoever_is_walked_or_driven_up_to_fades_and_comes_back() -> String:
	return _at_stop("east_post", 0.8, func(view: CoffeeTruckView, spots: Array[Vector3]) -> String:
		var queue: CoffeeTruckQueue = view._queue
		var person: Dictionary = queue._people[0]
		var all: int = queue._people.size()
		for radius: float in [Walker.RADIUS_M, StonePieces.ROVER_HALF.x]:
			var away: Vector2 = ((person["at"] as Vector2) - Vector2(view.position.x, view.position.z)).normalized()
			for step: Array in [[1.4, true], [0.9, false], [1.1, false], [1.4, true]]:
				var at: Vector2 = person["at"] + away * (radius + float(step[0]))
				spots.assign([Vector3(at.x, at.y, radius)])
				for i: int in 6:
					view.sync(0.1)
				if (person["node"] as Node3D).visible != bool(step[1]):
					return "Somebody %s m away: %s should be drawn: %s." % [step[0], person["id"], step[1]]
		spots.clear()
		var friend: Vector2 = person["at"]
		var before: Dictionary = CoopWalkers.out.duplicate()
		CoopWalkers.out["queue_test"] = [friend.x, 0.0, friend.y, 0.0, 0.0]
		var known: bool = CoopWalkers.spot(CoopWalkers.out["queue_test"]).distance_to(Vector3(friend.x, 0.0, friend.y)) < 0.5
		for i: int in 6:
			view.sync(0.1)
		var shown: bool = (person["node"] as Node3D).visible
		CoopWalkers.out.clear()
		CoopWalkers.out.merge(before)
		if not known:
			return "The test's friend should stand on the person's place."
		if shown:
			return "They should make room for a friend's walker too."
		for i: int in 6:
			view.sync(0.1)
		return "" if _drawn(queue) == all else "Everybody should be back once nobody is near.")


func test_they_are_a_picture_only() -> String:
	return _at_stop("science_plaza", 0.8, func(view: CoffeeTruckView, _spots: Array[Vector3]) -> String:
		if view._queue._people.is_empty():
			return "Somebody should wait there."
		for node: Node in view._queue.find_children("*", "", true, false):
			if node is CollisionObject3D or node is CollisionShape3D or node is Clickable or node is Label3D or node is Light3D:
				return "%s is a %s: the people should be a picture only." % [node.name, node.get_class()]
		return "")


func test_reduced_effects_keep_them_still() -> String:
	return _at_stop("works_yard", 0.8, func(view: CoffeeTruckView, _spots: Array[Vector3]) -> String:
		for reduced: bool in [true, false]:
			GameSettings.set_reduced_effects(reduced)
			var person: Dictionary = view._queue._people[0]
			var heights: Dictionary[float, bool] = {}
			var shut: int = 0
			for i: int in 100:
				view._queue.live(0.05)
				heights[snappedf((person["upper"] as Node3D).position.y, 0.001)] = true
				shut += 0 if (person["head"].get_node("Eyes") as Node3D).visible else 1
			if (heights.size() == 1) != reduced or (shut == 0) != reduced or shut > 20:
				return "With reduced effects %s they took %d heights and had their eyes shut in %d of 100 steps." % [reduced, heights.size(), shut]
		return "")


func test_the_bodies_have_every_part_and_are_not_too_heavy() -> String:
	var ids: Array[String] = _customers()
	ids.append_array([CoffeeTruckView.VENDOR_CAST, TransferSpot.OdalysFigure.CAST])
	for id: String in ids:
		if not CastArt.has(id):
			return "%s should be modelled." % id
		var node := Node3D.new()
		CoffeeTruckQueue.dress(node, id)
		var fault: String = _fault(node, id)
		node.free()
		if fault != "":
			return fault
	return ""


func _fault(figure: Node3D, who: String) -> String:
	var triangles: int = 0
	var surfaces: int = 0
	var names: Array[String] = []
	for node: Node in figure.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		names.append(String(node.name))
		surfaces += mesh.get_surface_count()
		triangles += mesh.get_faces().size() / 3
	for part: String in PARTS:
		if part not in names:
			return "%s has no part called %s." % [who, part]
	if triangles > MOST_TRIANGLES or surfaces > MOST_SURFACES:
		return "%s: %d triangles and %d surfaces are too many." % [who, triangles, surfaces]
	return ""


## Slice 558: two people were called Posy. The one with the pea kept the name.
func test_the_seller_shares_her_first_name_with_nobody() -> String:
	var full: String = str(CoffeeTruck.row("vendor").get("name", ""))
	var first: String = full.get_slice(" ", 0).to_lower()
	if first == "" or not str(CoffeeTruck.row("vendor").get("verb_talk", "")).to_lower().ends_with(" " + first):
		return "The hatch should name its seller: %s" % full
	if first in NpcMoods.IDS or StoryPeople.MARK.has(first):
		return "Somebody else is called %s already." % first
	return ""


func test_maple_stands_at_her_counter_and_waves() -> String:
	return _at_stop("market_square", 0.8, func(view: CoffeeTruckView, _spots: Array[Vector3]) -> String:
		if view._cast.is_empty():
			return "Maple should wear her modelled body."
		if view._vendor.position != CoffeeTruckView.VENDOR_AT or not view._lean.is_ancestor_of(view._vendor):
			return "Maple should stand where the stand-in stood, and lean with the truck."
		var highest: float = 0.0
		var lowest: float = INF
		for i: int in 130:
			view.sync(0.05)
			var turn: float = (view._cast["fore"] as Node3D).rotation.x
			highest = maxf(highest, turn)
			lowest = minf(lowest, turn)
		return "" if highest > 1.5 and lowest < 0.1 else "She should lift her hand to wave and lay it down again, not %.2f to %.2f." % [lowest, highest])


func test_a_model_that_cannot_be_read_gives_the_stand_in() -> String:
	var broken: Array[String] = _customers()
	broken.append_array([CoffeeTruckView.VENDOR_CAST, TransferSpot.OdalysFigure.CAST])
	for id: String in broken:
		if not CastArt.has(id):
			return "%s's model should be readable." % id
	var whole: Dictionary = {}
	for id: String in broken:
		whole[id] = CastArt._parts[id]
		CastArt._parts[id] = {}
	var fault: String = _at_stop("market_square", 0.8, func(view: CoffeeTruckView, _spots: Array[Vector3]) -> String:
		if not view._cast.is_empty() or not view._vendor is ModelSlot or not (view._vendor as ModelSlot).has_model():
			return "Maple should be the stand-in seller."
		if view._vendor.position != CoffeeTruckView.VENDOR_AT or not view._lean.is_ancestor_of(view._vendor):
			return "The stand-in seller should stand at her window, and lean with the truck."
		for person: Dictionary in view._queue._people:
			var pieces: Array[Node] = (person["node"] as Node3D).find_children("*", "MeshInstance3D", true, false)
			if pieces.size() < 3:
				return "%s should wear the simple body." % person["id"]
			for piece: MeshInstance3D in pieces:
				if piece.mesh is BoxMesh or piece.mesh.resource_path != "":
					return "%s's %s should be rounded clay." % [person["id"], piece.name]
		view._queue.live(0.1)
		return "" if _drawn(view._queue) >= 3 else "The people should still come, in simple bodies.")
	if fault == "":
		fault = _stand_ins_carry_their_things()
	var spot := TransferSpot.new()
	spot._bring_her()
	if fault == "" and not spot.odalys is StrangerFigure:
		fault = "Odalys should be the figure in a field suit she was."
	elif fault == "" and (spot.odalys_click == null or spot.odalys._name_tag == null or spot.odalys._name_tag.text != "Odalys"):
		fault = "Odalys should keep her name and something to click."
	spot.free()
	for id: String in broken:
		CastArt._parts[id] = whole[id]
	return fault


## Every customer's simple body, whoever is in the queue today: the cup, the pram or the stick is there.
func _stand_ins_carry_their_things() -> String:
	var carried: Dictionary[String, String] = {"cust_hauler_a": "Cup", "cust_hauler_b": "Cup", "cust_teen_b": "Cup",
		"cust_parent_a": "Pram", "cust_parent_b": "Pram", "cust_elder_a": "Stick", "cust_elder_b": "Stick"}
	var queue: CoffeeTruckQueue = CoffeeTruckQueue.make()
	var fault: String = ""
	for id: String in _customers():
		var body: Node3D = queue._person(id, Vector2.ZERO, Vector2(0, 1))["node"]
		for thing: String in ["Cup", "Pram", "Stick"]:
			var piece := body.get_node_or_null(thing) as MeshInstance3D
			if (piece != null) != (carried.get(id, "") == thing):
				fault = "%s's simple body has the wrong things: look at the %s." % [id, thing.to_lower()]
			elif piece != null and piece.mesh.get_surface_count() == 0:
				fault = "%s's %s is empty." % [id, thing.to_lower()]
	queue.free()
	return fault


func test_odalys_is_herself_with_her_name_and_her_click() -> String:
	var spot := TransferSpot.new()
	spot._bring_her()
	var fault: String = ""
	if not spot.odalys is TransferSpot.OdalysFigure:
		fault = "Odalys should wear her modelled body."
	elif spot.odalys_click == null or spot.odalys._name_tag == null or spot.odalys._name_tag.text != "Odalys":
		fault = "Odalys should have her name and something to click."
	else:
		fault = _fault(spot.odalys, "odalys")
	spot.free()
	return fault
