class_name UmbraStone
extends RefCounted
## The Umbra Society's three standing stones (slice 565): one plan for three places, the rover's way
## there and back, and who may ride. Words are in data/umbra.json, "stones".

const ID: Dictionary[int, String] = {
	UmbraSky.EAST: "umbra_stone_e", UmbraSky.NORTH: "umbra_stone_n", UmbraSky.SOUTH: "umbra_stone_s"}
const STONE := Vector2i(5, 4)
const SHELF := Vector2i(6, 3)
const CARD := Vector2i(4, 6)
const ROVER := Vector2i(8, 6)
const LAND := Vector2i(7, 6)
const REACH: float = 3.0


static func line(key: String) -> String:
	return str(DataManager.get_value(UmbraCase.TABLE, "stones/" + key, ""))


static func id_of(post: int) -> String:
	return ID.get(post, "")


static func post_of(area_id: String) -> int:
	var post: Variant = ID.find_key(area_id)
	return -1 if post == null else int(post)


static func way(post: int) -> String:
	return id_of(post) + "_way"


## The post's own words: its place, and its meter's letter.
static func word(post: int, key: String) -> String:
	return str(DataManager.get_value(UmbraCase.TABLE, "meters/posts", [])[post][key])


static func km(post: int) -> int:
	var posts: Array = DataManager.get_value(UmbraCase.TABLE, "meters/posts", [])
	return roundi(Vector2(posts[post]["east_km"], posts[post]["north_km"]).length())


## Beside the rover, on the side of the camp's middle.
static func stand_spot() -> Vector2:
	return UmbraCamp.CENTER + UmbraCamp.RIDE_AT


static func is_open(farm: Node) -> bool:
	return UmbraMeters.stage_index(farm.umbra_state) >= UmbraCase.ORDER.find("blinked")


## Why `who` can't ride, or "". The host decides.
static func _problem(farm: Node, who: String, post: int) -> String:
	var why: String = UmbraMeters._guard(farm, who)
	if why != "":
		return why
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite() or farm.place_of(who) != ZonePresence.FARM or farm._walkers().is_in_area(who) or farm._walkers().is_riding(who):
		return UmbraMeters.line("on_foot")
	if at.distance_to(stand_spot()) > REACH:
		return UmbraMeters.line("too_far")
	if not ID.has(post):
		return line("bad_stone")
	return "" if is_open(farm) else line("shut")


static func enter(farm: Node, who: String, post: int) -> Dictionary:
	var why: String = _problem(farm, who, post)
	if why != "":
		return {"ok": false, "line": why}
	farm._walkers().open_side_door(who, way(post), Time.get_ticks_msec())
	return {"ok": true, "line": line("off")}


static func doors() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for post: int in ID:
		rows.append({"id": way(post), "open": is_open, "ends": [
			{"area": "", "spot": AiringCupboard.spot.bind(stand_spot()), "text": word(post, "place")},
			{"area": ID[post], "cell": ROVER, "land": LAND, "text": line("back")}]})
	return rows


static func build(post: int) -> WalkArea:
	var area := WalkArea.new()
	area.id = ID[post]
	area.title = word(post, "place").to_upper()
	area.no_hatch = true
	area.spawn_cell = LAND
	area.hatch_cell = ROVER
	area.rows = PackedStringArray(["###########", "#v........#", "#vv.......#", "#v........#", "#v...#....#",
		"#v........#", "#vv.......#", "#v........#", "###########"])
	area.look = {"wall": Color("#a8674a"), "floor": Color("#b87350"), "ambient": Color("#cdb3a0"),
		"bg": Color("#d99a72"), "ambient_energy": 0.8}
	return area
