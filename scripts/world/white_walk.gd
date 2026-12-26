class_name WhiteWalk
extends RefCounted

const ID: String = "white_walk"
const DOOR: String = "snow_bank"
const RIDGE_X: float = 12.0
const TURN_Z: float = 13.0
## The snow ridges have faded out by here. A guest may cross only in that open band.
const RIDGE_END_Z: float = TURN_Z + 0.5
const EXIT := Vector2i(2, 1)
const ROUTE: Array[Vector2i] = [Vector2i(2, 2), Vector2i(2, 17), Vector2i(17, 17), Vector2i(17, 2)]
const CELLS: Dictionary[String, Vector2i] = {
	"post": ROUTE[0], "cairn1": ROUTE[1], "cairn2": ROUTE[2], "snowman": Vector2i(9, 3),
}
## Which click each drawn thing takes, on the walk and in the hut.
const DRAWN: Dictionary[String, String] = {
	"CardPost": "white_walk:post", "Cairn1": "white_walk:cairn1", "Cairn2": "white_walk:cairn2",
	"Snowman": "white_walk:snowman", "BankExit": "door:snow_bank", "HutDoor": "door:relay_door",
	"RelayDoor": "door:relay_door", "RoundTable": "relay_hut:table", "Dish": "relay_hut:dish", "Stove": "relay_hut:stove",
}

static var _lines: Dictionary = {}


static func line(key: String) -> String:
	if _lines.is_empty():
		_lines = JSON.parse_string(FileAccess.get_file_as_string("res://data/white_walk.json"))
	return _lines[key]


static func is_open(farm: Node) -> bool:
	return HutCase.stage_of(farm) == "done"


static func mark(index: int) -> Vector2:
	var at: Vector3 = WalkArea.get_area(ID).cell_to_world(ROUTE[index])
	return Vector2(at.x, at.z)


static func lantern(index: int) -> Vector2:
	return mark(index) + [Vector2.LEFT, Vector2.LEFT, Vector2.RIGHT * 0.9, Vector2.UP * 0.6][index]


static func air_is_clear(farm: Node) -> bool:
	return farm.side_state[SupperQuest.ID].stage not in ["planned", "first", "second", "arrived", "eaten"]


static func door_open(farm: Node) -> bool:
	return farm.side_state[SupperQuest.ID].stage in ["", "arrived", "eaten", "home"]


## Why the hut door stays shut from outside.
static func shut_line(farm: Node) -> String:
	return SupperQuest.line("card_first" if air_is_clear(farm) else "shut")


## In the white a leg starts at the last light found, on whichever side of the ridges that is, so anyone
## coming in joins there. The earlier lights count too: a guest's screen can be one find behind the host.
static func lands(farm: Node, usual: Vector2i) -> Array[Vector2i]:
	var stage: String = farm.side_state[SupperQuest.ID].stage
	if stage == "arrived":
		return ROUTE.slice(0, SupperQuest.LEGS) + ([ROUTE[3] + Vector2i.DOWN] as Array[Vector2i])
	if stage in SupperQuest.WALK:
		return ROUTE.slice(0, SupperQuest.WALK.find(stage) + 1)
	return [usual]


## Points the walk scene here, at the newest light found, for someone coming in from the farm.
static func come_in(farm: Node, rover_pose: Transform3D) -> void:
	WalkAreaScene.begin(ID, rover_pose)
	WalkAreaScene.arrive_cell = SideRooms.lands(SideRooms.other_end(SideRooms.door(DOOR), ""), farm).back()


static func _problem(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return "host"
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return "player"
	var walkers: Node = farm._walkers()
	if farm.place_of(who) != ZonePresence.FARM or farm.shuttle_trips.has(who) \
			or walkers.is_in_area(who) or walkers.is_riding(who) or not walkers.is_pose(walkers.out.get(who)):
		return "foot"
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return "foot"
	if at.distance_to(SnowBank.MOUTH) > WalkArea.REACH_M:
		return "far"
	if not is_open(farm):
		return "closed"
	return ""


static func enter(farm: Node, who: String) -> Dictionary:
	var why: String = _problem(farm, who)
	if why != "":
		return {"ok": false, "line": line(why)}
	farm._walkers().open_side_door(who, DOOR, Time.get_ticks_msec())
	return {"ok": true, "line": line("enter")}


static func spot(farm: Node) -> Vector3:
	var at: Vector2 = SnowBank.FRONT
	return Vector3(at.x, Terrain.height(at, farm.dug), at.y)


static func doors() -> Array[Dictionary]:
	return [
		{"id": DOOR, "open": is_open, "ends": [
			{"area": "", "spot": spot, "text": line("enter")},
			{"area": ID, "cell": EXIT, "land": ROUTE[0], "lands": lands.bind(ROUTE[0]), "text": line("out")}]},
		{"id": RelayHut.DOOR, "open": door_open, "ends": [
			{"area": ID, "cell": ROUTE[3], "land": ROUTE[3] + Vector2i.DOWN,
				"lands": lands.bind(ROUTE[3] + Vector2i.DOWN), "text": line("into")},
			{"area": RelayHut.ID, "cell": RelayHut.EXIT, "land": RelayHut.SPAWN, "text": line("back")}]},
	]


## Both ridges end just before the cairns. Allow a missed update at a turn,
## but never a walk across a ridge between the two doors.
static func crosses_ridge(a: Vector3, b: Vector3) -> bool:
	if minf(a.z, b.z) >= RIDGE_END_Z or is_equal_approx(a.x, b.x):
		return false
	for x: float in [-RIDGE_X, RIDGE_X]:
		var t: float = inverse_lerp(a.x, b.x, x)
		if t >= 0.0 and t <= 1.0 and lerpf(a.z, b.z, t) < RIDGE_END_Z:
			return true
	return false


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = line("title")
	area.no_hatch = true
	area.spawn_cell = ROUTE[0]
	area.hatch_cell = EXIT
	for row: int in 19:
		area.rows.append("#".repeat(19) if row in [0, 18] else "#" + ".".repeat(17) + "#")
	area.look = {"ambient": Color("#e2edff"), "bg": Color("#e1f0ff"), "ambient_energy": 0.94}
	return area
