extends Node3D
## Ground is reserved even on day zero. Never settle an old save by clearing it.

const ROWS := {
	"west_lot": {"center": Vector2(-44, -10), "mail": Vector2(2, 3.6),
		"place": "west_parcel", "errand": Vector2(14, -2), "check": 18, "offset": 0, "error": 3,
		"people": {
			"juna": {"name": "Juna Tack", "house": "teal_tall", "porch": "clocks",
				"letter": "Juna Tack here. I mend clocks. I'm early even by my own.",
				"ask": "Bram saved me a tiny spring. Pick it up by his bay.", "take": "Take the spring"},
			"oswin": {"name": "Oswin Fell", "house": "magenta_dome", "porch": "oven",
				"letter": "Oswin Fell here. I bake bread in a sensor kiln. It knows when it's done.",
				"ask": "Fetch my loaf pan by Bram's bay. He straightened the corners.", "take": "Take the loaf pan"},
		}},
	"south_lot": {"center": Vector2(-10, 36), "mail": Vector2(3.6, 1),
		"place": "south_parcel", "errand": Vector2(-6, 13), "check": 24, "offset": 1, "error": -2,
		"people": {
			"ida": {"name": "Ida Moss", "house": "plum_twin", "porch": "signs",
				"letter": "Ida Moss here. I paint signs. Your mailbox could use a comma.",
				"ask": "My brush is by the soil probe. I was fixing the word soil.", "take": "Take the brush"},
			"barnaby": {"name": "Barnaby Rook", "house": "mustard_tall", "porch": "wind",
				"letter": "Barnaby Rook here. I collect wind. Yours has good manners.",
				"ask": "Fetch the ribbon by the soil probe. It caught a promising gust.", "take": "Take the ribbon"},
		}},
}
const KEEP := "Leave room for a neighbor's house."
const WOOD := Color("#a86038")
const HONEY := Color("#ffbf54")
const CREAM := Color("#fff0ca")
const TEAL := Color("#248b94")
const RED := Color("#df5043")
static var _cells: Dictionary[Vector2i, bool] = {}

static func ground(id: String) -> Rect2:
	return Rect2(ROWS[id].center, Vector2.ZERO).grow(4)

static func mailbox(id: String) -> Vector2:
	return ROWS[id].center + ROWS[id].mail

static func footprints() -> Dictionary[String, Rect2]:
	var boxes: Dictionary[String, Rect2] = {}
	for id: String in ROWS:
		boxes[id] = ground(id)
	return boxes

static func cells() -> Dictionary[Vector2i, bool]:
	if _cells.is_empty():
		for box: Rect2 in footprints().values():
			for x: int in range(int(box.position.x), int(box.end.x), Terrain.CELL_M):
				for z: int in range(int(box.position.y), int(box.end.y), Terrain.CELL_M):
					_cells[Terrain.cell_at(Vector2(x, z))] = true
	return _cells

static func covers(at: Vector2, extra: float) -> bool:
	for id: String in ROWS:
		if ground(id).grow(extra).has_point(at):
			return true
	return false

static func obstruction(farm: Node, id: String) -> String:
	var box := ground(id)
	for cell: Vector2i in cells():
		if not box.has_point(Vector2(cell) * Terrain.CELL_M): continue
		if farm.stone_pieces.has(cell) or Structures.covers_cell(cell, farm.structures):
			return "Something is built here. Pick it up and the house can go in."
		if farm.dug.get(cell, 0) > 0:
			return "Fill the holes inside the string so the house can go in."
	return ""

static func parked(farm: Node, id: String) -> String:
	var box := ground(id)
	for key: String in farm.rover_transforms:
		var pose: Vector3 = farm._rover_pose_now(key)
		if key != farm.TUNNEL_ROVER and not farm.rover_is_away(key) and box.grow(1.5).has_point(Vector2(pose.x, pose.z)):
			return "Drive the rover clear of the string."
	return ""

func _ready() -> void:
	name = "EmptyLots"
	for id: String in ROWS:
		var site := Node3D.new()
		site.name = id
		add_child(site)
		var kit := RoundKit.new()
		var corners: Array[Vector3] = []
		for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var foot := ClaimPatch.ground(ROWS[id].center + side * 3.8)
			kit.square_box(Vector3(0.2, 0.8, 0.2), WOOD, foot + Vector3.UP * 0.4)
			kit.square_box(Vector3(0.2, 0.1, 0.2), HONEY, foot + Vector3.UP * 0.85)
			corners.append(foot + Vector3.UP * 0.6)
		for i: int in corners.size():
			kit.rod(corners[i - 1], corners[i], 0.026, CREAM)
		var at := ClaimPatch.ground(mailbox(id))
		kit.square_box(Vector3(0.2, 1, 0.2), WOOD, at + Vector3.UP * 0.5)
		kit.square_box(Vector3(0.8, 0.5, 0.6), WOOD, at + Vector3.UP * 1.15)
		kit.square_box(Vector3(0.9, 0.1, 0.7), TEAL, at + Vector3.UP * 1.45)
		for s: int in [-1, 1]:
			var letter := at + Vector3(0.12 * s, 1.5 + s * 0.08, 0.22 + s * 0.1)
			kit.box(Vector3(0.5, 0.4, 0.08), CREAM, letter, Vector3(0, 0, s * -15))
			kit.square_box(Vector3.ONE * 0.1, RED, letter + Vector3.BACK * 0.05)
		var art := MeshInstance3D.new()
		art.mesh = kit.mesh()
		site.add_child(art)

	GameState.side_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	GameState.structures_changed.connect(refresh)
	GameState.terrain_changed.connect(refresh)
	GameState.stone_changed.connect(refresh)
	GameClock.day_started.connect(refresh.unbind(1))
	refresh()

var own_walker: Callable
var animals: WildAnimals
var pending: Array[String] = []
var retry: float = 0.0

func refresh() -> void:
	pending.clear()
	for id: String in ROWS:
		var row: Dictionary = GameState.side_state[id]
		var site: Node3D = get_node(id)
		var home: Node3D = site.get_node_or_null("Home")
		if home and (row.stage != "home" or home.get_meta("owner_id") != row.pick):
			home.free()
			site.get_child(0).show()
		var parcel: Node3D = site.get_node_or_null("Parcel")
		if parcel: parcel.visible = row.stage == "level"
		if row.stage == "level" and not parcel:
			RoundKit.node(site, "Parcel", "neighbor_parcel", _parcel, ClaimPatch.ground(ROWS[id].errand))
		if (row.stage == "home" and not site.has_node("Home")) or due(row):
			if obstruction(GameState, id) == "":
				pending.append(id)
	set_physics_process(not pending.is_empty())

static func _parcel(kit: RoundKit) -> void:
	kit.square_box(Vector3(0.6, 0.5, 0.6), HONEY, Vector3.UP * 0.25)
	kit.square_box(Vector3(0.1, 0.6, 0.7), RED, Vector3.UP * 0.3)
	kit.square_box(Vector3(0.7, 0.6, 0.1), RED, Vector3.UP * 0.3)

static func due(row: Dictionary) -> bool:
	return row.stage == "waiting" and GameClock.get_day_index() > row.wait_until and not FarmCommands.guest

func _clear(id: String) -> bool:
	var box := ground(id).grow(Walker.FREE_M)
	for pose: Array in CoopWalkers.out.values():
		if box.has_point(Vector2(pose[0], pose[2])): return false
	var walker: Node3D = own_walker.call() if own_walker.is_valid() else null
	if is_instance_valid(walker) and box.has_point(Vector2(walker.global_position.x, walker.global_position.z)): return false
	if animals:
		for group: Dictionary in animals._groups.values():
			for pet: Dictionary in group.animals:
				var at: Vector3 = pet.node.global_position
				if box.has_point(Vector2(at.x, at.z)): return false
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(8, 4, 8)
	query.shape = shape
	query.transform.origin = ClaimPatch.ground(ROWS[id].center) + Vector3.UP
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query):
		if not hit.collider is StaticBody3D: return false
	return parked(GameState, id) == ""

func _physics_process(delta: float) -> void:
	retry -= delta
	if retry > 0: return
	retry = 0.25
	for id: String in pending.duplicate():
		var row: Dictionary = GameState.side_state[id]
		if not _clear(id): continue
		if due(row):
			row.stage = "home"
			row.wait_until = float(GameClock.get_day_index())
			GameState.side_changed.emit()
			GameState.side_quests()
		if row.stage == "home" and not get_node(id).has_node("Home"):
			_build(id, row.pick)
			pending.erase(id)
	set_physics_process(not pending.is_empty())

func _build(id: String, pick: String) -> void:
	var site: Node3D = get_node(id)
	var home := Node3D.new()
	home.name = "Home"
	home.set_meta("owner_id", pick)
	home.position = ClaimPatch.ground(ROWS[id].center)
	site.get_child(0).hide()
	site.add_child(home)
	var person: Dictionary = ROWS[id].people[pick]
	var model := TadahArt.hang(HullabalooTown.model("homes"), person.house, home)
	var bounds := model.get_aabb()
	ClaimPatch.solid(home, bounds.size, Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z))

func target() -> Dictionary:
	var who: String = GameState.local_player_id
	for id: String in ROWS:
		if not GameState.quest_state.has(id): continue
		var row: Dictionary = GameState.side_state[id]
		var rule := SideCase.rules(id) as SideCase.LotQuest
		var at := mailbox(id)
		var away: bool = row.stage == "level" and rule.near(GameState, who, ROWS[id].errand, HillQuests.OFFER_M)
		var verb := "Read the letters" if row.stage == "" else "Check the mailbox"
		if away:
			at = ROWS[id].errand
			verb = ROWS[id].people[row.pick].take
		if rule.near(GameState, who, at, HillQuests.OFFER_M):
			return {"at": ClaimPatch.ground(at) + Vector3.UP, "verb": verb, "action": &"interact", "lot": id, "away": away}
	return {}

func open(spot: Dictionary) -> void:
	SideCardUI.open_for(self, spot.lot, _describe.bind(spot.lot, spot.away))

func _describe(row: Dictionary, id: String, away: bool) -> Dictionary:
	var rule := SideCase.rules(id) as SideCase.LotQuest
	return rule.card(row, away)
