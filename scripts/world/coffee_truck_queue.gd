class_name CoffeeTruckQueue
extends Node3D
## Slice 503: the few people who wait and chat beside The Ice Point while it serves. They are a
## picture only: no solid, nothing to click, and CoffeeTruck.step never hears of them. Who comes is
## worked out from the stop and the day, so every player sees the same people and nothing is sent.
## They have no names, and none of the vendor's named customers is ever drawn here.
##
## CoffeeTruckView says where the truck is and whether it stands and serves. Whoever a walker or a
## rover comes up to fades out, so nobody ever has to walk round them.

## Five people, each modelled in two sets of clothes (cast_<id>_a.glb and _b.glb).
const PEOPLE: Array[String] = ["cust_elder", "cust_parent", "cust_hauler", "cust_teen", "cust_clerk"]
const CLOTHES: Array[String] = ["a", "b"]
## Who has a cup already: there is always one of them.
const WITH_CUP: Array[String] = ["cust_hauler_a", "cust_hauler_b", "cust_teen_b"]
## Whom no resident of the lots looks like (Structures.Lots.ROWS), to stand in for one who does.
const SPARE: Array[String] = ["cust_teen_b", "cust_hauler_b"]
## Who pushes a pram, and so stands where there is room in front.
const WITH_PRAM: String = "cust_parent"
const PRAM_M: float = 0.8
## Where they stand, in the truck's frame (+X the hatch's side, -Z its front) [PLACEHOLDER]: next in
## line, second in line with room for a pram, and two who chat. Every stop has its own, because the roads,
## lamps, signs and timetable posts lie differently round each (tests/test_coffee_people.gd checks them).
const PLACES: Dictionary = {
	"station_square": [Vector2(3.9, 1.3), Vector2(4.2, -1.8), Vector2(5.2, 0.9), Vector2(5.1, 2.0)],
	"science_plaza": [Vector2(5.1, -0.9), Vector2(2.6, -3.0), Vector2(4.6, 0.9), Vector2(3.9, 1.7)],
	"works_yard": [Vector2(3.7, 1.7), Vector2(2.5, 4.2), Vector2(1.0, 4.1), Vector2(1.0, 3.0)],
	"market_square": [Vector2(4.0, -0.9), Vector2(3.7, 1.2), Vector2(3.6, -2.3), Vector2(2.7, -1.6)],
	"east_post": [Vector2(3.8, 1.1), Vector2(2.6, -1.6), Vector2(1.9, 2.5), Vector2(2.3, 1.5)],
}
const FIRST: int = 0
const ROOMY: int = 1
const CHAT: Array[int] = [2, 3]
## What those who wait look at: the middle of the hatch.
const HATCH: Vector2 = Vector2(1.0, 0.5)
## Models are about 1.5 m tall. This makes them as tall beside the truck as the walking people [PLACEHOLDER].
const SCALE: float = 1.18
const SIZES: Dictionary[String, float] = {"cust_elder": 0.97, "cust_teen": 0.93, "cust_hauler": 1.04}
## They are gone within this of a walker's or a rover's edge, and back a little further off.
const NEAR_M: float = 1.0
const BACK_M: float = 1.3
const FADES_PER_S: float = 3.0
## They leave this long before the truck does (a day has 24 of these hours).
const LEAVE_EARLY_H: float = 0.06
const BREATH_M: float = 0.010
## For somebody whose model cannot be read: shirt, trousers and skin, one row a set of clothes.
const COLORS: Dictionary[String, Array] = {
	"cust_elder_a": [Color("#a8433f"), Color("#5f5670"), Color("#6b4530")], "cust_elder_b": [Color("#7a62b0"), Color("#7d6656"), Color("#efc4a2")],
	"cust_parent_a": [Color("#eee7d8"), Color("#3f66a8"), Color("#efc4a2")], "cust_parent_b": [Color("#e0aa35"), Color("#4f7a4c"), Color("#5b3a2a")],
	"cust_hauler_a": [Color("#e0832f"), Color("#5b4a3c"), Color("#e3a27a")], "cust_hauler_b": [Color("#bccb3a"), Color("#3f4f63"), Color("#b87448")],
	"cust_teen_a": [Color("#8a5cc0"), Color("#3f4a6c"), Color("#4a2e24")], "cust_teen_b": [Color("#e6b62c"), Color("#6f4a72"), Color("#f2cfb4")],
	"cust_clerk_a": [Color("#c98a45"), Color("#4a443e"), Color("#b87a50")], "cust_clerk_b": [Color("#a04468"), Color("#3f5678"), Color("#f2d2b8")]}
const HAIR := Color("#4b3a34")
const SHOES := Color("#2e2a30")

## Returns the places of everybody who moves, as Vector3(x, z, radius).
var spots: Callable = Callable()
## Still to be built, one a frame, out of who().
var _coming: Array[Dictionary] = []
## [{ "id", "node": Node3D, "at": Vector2, "ahead": Vector2, "upper", "head", "hip", "shown": 0..1, "geometry" }]
var _people: Array[Dictionary] = []
var _key: String = ""
var _time: float = 0.0
var _seen: VisibleOnScreenNotifier3D


static func make() -> CoffeeTruckQueue:
	var queue := CoffeeTruckQueue.new()
	queue.name = "Queue"
	queue.visible = false
	return queue


## The day number the queue goes by. It turns at six, while the truck is at home.
static func day_of(elapsed_days: float) -> int:
	return int(floorf(elapsed_days)) if is_finite(elapsed_days) else 0


## Who stands where at `stop_id` on day `day`: [{ "id": model id, "place": index into the stop's PLACES }].
static func who(stop_id: String, day: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not PLACES.has(stop_id):
		return out
	var dice := RandomNumberGenerator.new()
	dice.seed = ("%s/%d" % [stop_id, day]).hash()
	var ids: Array[String] = [WITH_CUP[dice.randi() % WITH_CUP.size()]]
	var rest: Array[String] = PEOPLE.duplicate()
	rest.erase(ids[0].left(-2))
	var count: int = 3 + dice.randi() % 2
	while ids.size() < count:
		var person: String = rest[dice.randi() % rest.size()]
		rest.erase(person)
		ids.append("%s_%s" % [person, CLOTHES[dice.randi() % CLOTHES.size()]])
	# The pram first, then whoever else waits, then the two who chat.
	var places: Array[int] = CHAT.duplicate()
	for id: String in ids.duplicate():
		if id.begins_with(WITH_PRAM):
			out.append({"id": id, "place": ROOMY})
			ids.erase(id)
	if out.is_empty() or ids.size() > 2:
		places.append(FIRST)
	if ids.size() > places.size():
		places.append(ROOMY)
	for i: int in ids.size():
		out.append({"id": ids[i], "place": places[i]})
	return out


## `people` (who()) with nobody in `cast`'s clothes: that customer is somebody no lot resident looks
## like and whose double isn't in the queue, or stays away.
static func without(people: Array[Dictionary], cast: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for customer: Dictionary in people:
		if customer.id != cast:
			out.append(customer)
	for customer: Dictionary in people:
		if customer.id == cast:
			for other: String in SPARE:
				if not out.any(func(one: Dictionary) -> bool: return one.id.left(-2) == other.left(-2)):
					out.append({"id": other, "place": customer.place})
					break
	return out


## Place `index` beside a truck at `at` facing `yaw` (CoffeeTruck.pose), on the farm's ground.
static func place(stop_id: String, index: int, at: Vector2, yaw: float) -> Vector2:
	return _out(PLACES[stop_id][index], at, yaw)


## The way that place faces: the two who chat face each other, the others the hatch.
static func facing(stop_id: String, index: int, yaw: float) -> Vector2:
	var toward: Vector2 = HATCH
	if index in CHAT:
		toward = PLACES[stop_id][CHAT[0] + CHAT[1] - index]
	return _out((toward - PLACES[stop_id][index]).normalized(), Vector2.ZERO, yaw)


static func _out(spot: Vector2, at: Vector2, yaw: float) -> Vector2:
	return at + CoffeeTruck.right_of(yaw) * spot.x - CoffeeTruck.heading_of(yaw) * spot.y


func _ready() -> void:
	_seen = VisibleOnScreenNotifier3D.new()
	_seen.aabb = AABB(Vector3(-6.0, -1.0, -6.0), Vector3(12.0, 5.0, 12.0))
	_seen.top_level = true
	add_child(_seen)


## Every frame, from CoffeeTruckView: the drawn pose, and whether the truck stands there and serves.
func sync(pose: Dictionary, open: bool, delta: float) -> void:
	if not open or _about_to_leave(str(pose.get("stop", ""))):
		_fade_all(delta)
		return
	var stop_id: String = str(pose["stop"])
	var key: String = "%s/%d" % [stop_id, day_of(GameClock.elapsed_days)]
	var east: Dictionary = GameState.side_state.get("east_lot", {})
	var resident: String = east.pick if east.get("stage") == "home" else ""
	key += resident
	if key != _key:
		_gather(stop_id, key, pose)
		# A neighbor on the porch cannot also be waiting for coffee.
		if resident != "":
			_coming = without(_coming, Structures.Lots.ROWS.east_lot.people[resident].cast)
	if not _coming.is_empty():
		# One body a frame, so a full stop does not cost one long frame.
		var one: Dictionary = _coming.pop_front()
		_people.append(_person(one["id"], place(stop_id, one["place"], pose["at"], pose["yaw"]), facing(stop_id, one["place"], pose["yaw"])))
	visible = true
	var moving: Array[Vector3] = _moving()
	for person: Dictionary in _people:
		var limit: float = NEAR_M if float(person["shown"]) >= 1.0 else BACK_M
		_show(person, move_toward(person["shown"], 0.0 if _crowded(person, moving, limit) else 1.0, delta * FADES_PER_S))
	if _seen != null and _seen.is_on_screen():
		live(delta)


## The people breathe, nod and blink. Under reduced effects they stand still.
func live(delta: float) -> void:
	if GameSettings.reduced_effects():
		return
	_time += delta
	for i: int in _people.size():
		var person: Dictionary = _people[i]
		if person["upper"] == null or float(person["shown"]) <= 0.0:
			continue
		var at: float = _time + i * 1.7
		(person["upper"] as Node3D).position.y = float(person["hip"]) + BREATH_M * sin(at * 2.2)
		var head: Node3D = person["head"]
		head.rotation = Vector3(0.05 * sin(at * 1.3) * maxf(0.0, sin(at * 0.37)), 0.14 * sin(at * 0.31), 0.0)
		CastArt.blink(head, at)


func _about_to_leave(stop_id: String) -> bool:
	for stop: Dictionary in CoffeeTruck.stops():
		if str(stop["id"]) == stop_id:
			return leaving(float(stop["arrive"]), float(stop["until"]), GameClock.get_hour(), GameClock.seconds_per_day)
	return true


## True from LEAVE_EARLY_H before `until` to just after the longest an open order can hold the truck
## there, but never into the next stay, which starts at `arrive`. Clock hours, also across midnight.
static func leaving(arrive: float, until: float, hour: float, seconds_per_day: float) -> bool:
	var day_s: float = seconds_per_day if is_finite(seconds_per_day) and seconds_per_day > 1.0 else GameClock.DEFAULT_SECONDS_PER_DAY
	var after: float = minf(CoffeeTruck.order_hold_s() * 24.0 / day_s + LEAVE_EARLY_H, fposmod(arrive - until, 24.0))
	return fposmod(hour - until + LEAVE_EARLY_H, 24.0) < LEAVE_EARLY_H + after


func _fade_all(delta: float) -> void:
	if not visible:
		return
	var left: bool = false
	for person: Dictionary in _people:
		_show(person, move_toward(person["shown"], 0.0, delta * FADES_PER_S))
		left = left or float(person["shown"]) > 0.0
	visible = left


func _gather(stop_id: String, key: String, pose: Dictionary) -> void:
	_key = key
	for person: Dictionary in _people:
		(person["node"] as Node3D).free()
	_people.clear()
	var at: Vector2 = pose["at"]
	_coming = who(stop_id, day_of(GameClock.elapsed_days))
	if _seen != null:
		_seen.position = Vector3(at.x, Terrain.height(at, GameState.dug), at.y)


func _person(id: String, at: Vector2, way: Vector2) -> Dictionary:
	var node := Node3D.new()
	node.name = id.to_pascal_case()
	node.position = Vector3(at.x, Terrain.height(at, GameState.dug), at.y)
	node.rotation.y = atan2(-way.x, -way.y)
	node.scale = Vector3.ONE * SCALE * SIZES.get(id.left(-2), 1.0)
	add_child(node)
	var person: Dictionary = {"id": id, "node": node, "at": at, "ahead": at + way * PRAM_M if id.begins_with(WITH_PRAM) else at, "upper": null, "head": null, "hip": 0.0, "shown": 1.0}
	if CastArt.has(id):
		person.merge(dress(node, id), true)
		CuteLook.add_blob_shadow(node, Vector2(0.42, 0.36))
	else:
		_stand_in(node, id)
	var geometry: Array[GeometryInstance3D] = []
	for part: Node in node.find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).visibility_range_end = LandmarkDressing.RANGE_M
		geometry.append(part)
	person["geometry"] = geometry
	_show(person, 0.0)
	return person


## Hangs cast model `id` under `node`, on the joints CastArt asks for: { "upper", "head", "hip" }.
static func dress(node: Node3D, id: String) -> Dictionary:
	var joints: Array[Node3D] = []
	var parent: Node3D = node
	for joint_name: String in ["Body", "Upper", "Head"]:
		var joint := Node3D.new()
		joint.name = joint_name
		parent.add_child(joint)
		joints.append(joint)
		parent = joint
	var arms: Array[Node3D] = []
	var legs: Array[Node3D] = []
	return {"hip": CastArt.build(id, joints[0], joints[1], joints[2], arms, legs), "upper": joints[1], "head": joints[2]}


## A simple rounded body for somebody whose model cannot be read. It stands still.
func _stand_in(node: Node3D, id: String) -> void:
	var colors: Array = COLORS[id]
	var skin: Color = colors[2]
	var legs := StoryClay.new()
	var body := StoryClay.new()
	var head := StoryClay.new()
	body.tube([Vector3(0, 5.4, 0), Vector3(0, 8.0, 0), Vector3(0, 10.4, 0)], [2.1, 2.2, 1.6], colors[0], 16, Vector2(1.0, 0.8))
	body.tube([Vector3(0, 10.2, 0), Vector3(0, 11.8, 0)], [0.7, 0.7], skin)
	head.ball(Vector3(0, 12.8, 0), Vector3(3.4, 3.4, 3.2), skin)
	head.ball(Vector3(0, 13.4, 0.35), Vector3(3.6, 2.8, 3.2), HAIR)
	for side: float in NpcFigure.SIDES:
		legs.tube([Vector3(side * 1.0, 0.5, 0), Vector3(side * 1.0, 5.6, 0)], [0.7, 0.95], colors[1])
		legs.ball(Vector3(side * 1.0, 0.5, -0.4), Vector3(1.6, 1.0, 2.6), SHOES)
		body.tube([Vector3(side * 1.8, 10.0, 0), Vector3(side * 2.5, 8.2, -0.4), Vector3(side * 2.0, 8.0, -2.2)], [0.65, 0.6, 0.5], colors[0])
		body.ball(Vector3(side * 2.0, 8.0, -2.5), Vector3(0.9, 0.9, 0.9), skin)
		head.ball(Vector3(side * 0.6, 12.7, -1.5), Vector3(0.4, 0.55, 0.3), SHOES)
	var pieces: Dictionary[String, StoryClay] = {"Legs": legs, "Torso": body, "Head": head}
	var thing := StoryClay.new()
	if id in WITH_CUP:
		thing.tube([Vector3(2.0, 7.8, -3.1), Vector3(2.0, 9.4, -3.1)], [0.4, 0.5], Color(0.95, 0.95, 0.9))
		pieces["Cup"] = thing
	elif id.begins_with(WITH_PRAM):
		thing.ball(Vector3(0, 5.0, -PRAM_M * 10.0), Vector3(3.8, 3.6, 6.2), Color(colors[0]).darkened(0.25))
		pieces["Pram"] = thing
	elif id.begins_with("cust_elder"):
		thing.tube([Vector3(2.0, 0.2, -2.6), Vector3(2.0, 8.0, -2.6)], [0.25, 0.25], Color(0.4, 0.27, 0.17))
		pieces["Stick"] = thing
	for piece: String in pieces:
		var mesh := MeshInstance3D.new()
		mesh.name = piece
		mesh.mesh = pieces[piece].mesh()
		node.add_child(mesh)


func _moving() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var said: Variant = spots.call() if spots.is_valid() else null
	if said is Array:
		for spot: Variant in said as Array:
			if spot is Vector3 and (spot as Vector3).is_finite():
				out.append(spot)
	return out


func _crowded(person: Dictionary, moving: Array[Vector3], limit: float) -> bool:
	for spot: Vector3 in moving:
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(spot.x, spot.y), person["at"], person["ahead"])
		if near.distance_to(Vector2(spot.x, spot.y)) - spot.z < limit:
			return true
	return false


func _show(person: Dictionary, shown: float) -> void:
	if shown == float(person["shown"]):
		return
	person["shown"] = shown
	(person["node"] as Node3D).visible = shown > 0.0
	for part: GeometryInstance3D in person["geometry"]:
		part.transparency = 1.0 - shown
