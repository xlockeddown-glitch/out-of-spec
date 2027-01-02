extends Node3D
## Ground is reserved even on day zero. Never settle an old save by clearing it.

const ROWS := {
	"west_lot": {"center": Vector2(-44, -10), "mail": Vector2(2, 3.6),
		"place": "west_parcel", "errand": Vector2(11.4, -8.3), "check": 18, "offset": 0, "error": 3,
		"people": {
			"juna": {"cast": "cust_clerk_b", "name": "Juna Tack", "house": "teal_tall", "porch": "clocks",
				"lines": ["Thank you. I've been home for five minutes. I got here three minutes ago.",
					"I fixed the slow clock. Now it waits for the others.",
					"Oswin sent a loaf from his new place. It arrived right on the crumb."],
				"letter": "Juna Tack here. I mend clocks. I'm early even by my own clocks.",
				"ask": "Bram saved me a tiny spring. Pick it up by his bay.", "take": "Take the spring"},
			"oswin": {"cast": "cust_hauler_a", "name": "Oswin Fell", "house": "magenta_dome", "porch": "oven",
				"lines": ["Thanks for the kitchen. The first slice is yours, and you can have both ends if you like.",
					"The kiln asked what kind of sensor this was. I put down rye.",
					"Juna's postcard beat the mail. She's settled in already."],
				"letter": "Oswin Fell here. I bake bread in a sensor kiln. It knows when it's done.",
				"ask": "Fetch my loaf pan by Bram's bay. He straightened the corners.", "take": "Take the loaf pan"},
		}},
	"south_lot": {"center": Vector2(-10, 36), "mail": Vector2(3.6, 1),
		"place": "south_parcel", "errand": Vector2(-6, 13), "check": 24, "offset": 1, "error": -2,
		"people": {
			"ida": {"cast": "cust_clerk_a", "name": "Ida Moss", "house": "plum_twin", "porch": "signs",
				"lines": ["Thank you. I painted HOME on the inside of the door, where I can read it.",
					"I gave the WET PAINT sign a fresh coat, so now it's true again.",
					"Barnaby found a place on a hill. He sent a blank card and called it fog."],
				"letter": "Ida Moss here. I paint signs. Your mailbox could use a comma.",
				"ask": "My brush is by the soil probe. I was fixing the word soil.", "take": "Take the brush"},
			"barnaby": {"cast": "cust_elder_a", "name": "Barnaby Rook", "house": "mustard_tall", "porch": "wind",
				"lines": ["Thanks for the porch. It gets a very fine breeze.",
					"I gave that last gust a B, because it brought my hat back.",
					"Ida sent a sign from her new house. It says THIS SIDE UP on both sides."],
				"letter": "Barnaby Rook here. I grade the wind. Yours gets an A for manners.",
				"ask": "Fetch the ribbon by the soil probe. It caught a promising gust.", "take": "Take the ribbon"},
		}},
	"east_lot": {"center": Vector2(21, 33), "half": 3, "mail": Vector2(1.6, 2.5),
		"place": "west_parcel", "errand": Vector2(11.4, -8.3), "job": "Hang the door straight",
		"people": {
			"wren": {"cast": "cust_teen_a", "name": "Wren Adeyo", "house": "teal_dome", "porch": "doors",
				"lines": ["My new friend is two peas long, or three if I count the tail. She wants me to count it.",
					"Tobias sent a postcard. I put it over the little door for shade.",
					"{friend} came to meet my smallest friend. It took us a while to find her."],
				"letter": "I'm Wren Adeyo. I keep tiny animals company. My biggest friend is four peas long.",
				"ask": "Fetch the little hinges by Bram's bay. They're in a very small bag.", "take": "Take the hinges"},
			"tobias": {"cast": "cust_elder_b", "name": "Tobias Quill", "house": "teal_dome", "porch": "umbrellas",
				"lines": ["It's still dry out, so I've got another day to get the yellow one just right.",
					"Wren sent a postcard. There's a paw print where the stamp goes.",
					"{friend} asked if I could fix a sunshade. My first customer!"],
				"letter": "Tobias Quill. I fix umbrellas. I hear it never rains here, but I'd like to be ready.",
				"ask": "Pick up my umbrella handle by Bram's bay. It went in for a bend.", "take": "Take the handle"},
		}},
	"far_south_lot": {"center": Vector2(-23, 79), "half": 3, "mail": Vector2(1.6, 2.5),
		"place": "south_parcel", "errand": Vector2(-6, 13), "job": "Match the lamp",
		"people": {
			"nook": {"name": "Reading nook", "verb": "Sit and read",
				"lines": ["A Field Guide to Bread Rocks. Tap the crust. If your spoon bends, it's a rock.",
					"Dear torque wrench, I knew it the moment we clicked.",
					"Rules for Solo Tag. You're it, and there are no tag backs. Good luck.",
					"Lost: one bookmark. It was last seen on this very page.",
					"How to Draw a Pea. Draw a circle. Now put it back in the pod.",
					"My Walk to the Moon, page one. I looked down, so I came home. The end."],
				"letter": "Pim here. Can we have a reading nook? I drew a map of the bench. Both ends are good.",
				"ask": "Get Pim's book by the soil probe. It's open to the map.", "take": "Take the book"},
			"tea": {"name": "Tea stand", "verb": "Pour a cup",
				"lines": ["This one's called Tuesday. It tastes later than it is.", "This is Pocket Mint. It comes with a little lint.",
					"This is Echo Tea. The second sip tastes like the first sip asking a question.",
					"This is Loose Leaf. One of the leaves got away.", "This one's called Socks. It warms you from the toes up.",
					"This is Shy Peach. Turn your back and the flavor comes out."],
				"letter": "Doc, it's Bram. How about a tea stand? I've got a spare kettle. I've got three, actually.",
				"ask": "Fetch Bram's kettle by the soil probe. He tested the whistle twice.", "take": "Take the kettle"},
		}},
}
const KEEP := "Leave room for a neighbor's house."
const WOOD := Color("#a86038")
const HONEY := Color("#ffbf54")
const CREAM := Color("#fff0ca")
const TEAL := Color("#248b94")
const RED := Color("#df5043")
const SOIL := Color("#b0603c")
const DITCH_X := 1.9
static var _cells: Dictionary[Vector2i, bool] = {}
## Each lot's garden with its sign, for an open lot, and without it once a neighbor is picked.
static var _garden_meshes: Dictionary[String, Array] = {}

static func ground(id: String) -> Rect2:
	return Rect2(ROWS[id].center, Vector2.ZERO).grow(ROWS[id].get("half", 4))

static func mailbox(id: String) -> Vector2:
	return ROWS[id].center + ROWS[id].mail

static func footprints() -> Dictionary[String, Rect2]:
	var boxes: Dictionary[String, Rect2] = {}
	for id: String in ROWS:
		boxes[id] = ground(id)
	boxes[CircusTank.ID] = CircusFront.footprint()  # Kept the same way, but a circus stands on it.
	return boxes

## Why nothing may be built or dug at this kept cell.
static func keep_text(cell: Vector2i) -> String:
	return CircusTank.line("keep") if CircusFront.on_footprint(cell) else KEEP

static func cells() -> Dictionary[Vector2i, bool]:
	if _cells.is_empty():
		for box: Rect2 in footprints().values():
			for x: int in range(int(box.position.x), int(box.end.x), Terrain.CELL_M):
				for z: int in range(int(box.position.y), int(box.end.y), Terrain.CELL_M):
					_cells[Terrain.cell_at(Vector2(x, z))] = true
	return _cells

## Where a farm's own round of `count` daily lines starts, the same for host and guest.
## The first two lots start at their first line, as they always have.
static func first_line(id: String, count: int) -> int:
	if not ROWS[id].has("job"):
		return 0
	return SideCase.seeded(GameState, id, 1).randi_range(0, count - 1)

## What a resident who moved in on `since` says today.
static func talk_line(id: String, lines: Array, since: int) -> String:
	return lines[posmod(GameClock.get_day_index() - since + first_line(id, lines.size()), lines.size())]

static func covers(at: Vector2, extra: float) -> bool:
	for id: String in ROWS:
		if ground(id).grow(extra).has_point(at):
			return true
	return CircusFront.covers(at, extra)

static func obstruction(farm: Node, id: String) -> String:
	# Only nearby origins can reach the lot, even with a shed turned sideways.
	var reach := 1
	for kind: String in Structures.kinds() + Showpieces.ids():
		var size := Structures.footprint_size(kind, 0)
		reach = maxi(reach, maxi(size.x, size.y))
	var box := ground(id)
	var first := Terrain.cell_at(box.position) - Vector2i.ONE * (reach - 1)
	var end := Terrain.cell_at(box.end)
	var lot := Rect2i(Terrain.cell_at(box.position), end - Terrain.cell_at(box.position))
	for x: int in range(first.x, end.x):
		for z: int in range(first.y, end.y):
			var cell := Vector2i(x, z)
			var built: Dictionary = farm.structures.get(cell, {})
			if not built.is_empty() and lot.intersects(Rect2i(cell, Structures.footprint_size(built.kind, built.get("rot", 0)))):
				return "Pick up what's built on the lot." if id == "far_south_lot" else "Something is built here. Pick it up and the house can go in."
			if not lot.has_point(cell): continue
			if farm.stone_pieces.has(cell): return "Take up the stone on the lot."
			if farm.dug.get(cell, 0) > 0:
				return "Fill the holes on the lot." if id == "far_south_lot" else "Fill the holes on the lot so the house can go in."
	return ""

## Half the rover's body, kept clear around the house shapes.
const ROVER_M: float = 1.2

# The east dome stands on the low corner of a slope, with a deeper wooden base.
const DOME := Vector2(-1.2, -1.2)
const PORCH := Vector2(-1.2, 1.6)
const NEIGHBOR := Vector2(1, 1.2)
const DOME_M := 3.2

## Where a standing house, its porch and its owner take up room.
static func house_shapes(id: String, pick: String = "") -> Array[Rect2]:
	var c: Vector2 = ROWS[id].center
	if id == "far_south_lot":
		var shapes: Array[Rect2] = []
		for box: AABB in SharedPlace.boxes(pick):
			shapes.append(Rect2(c + Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z)))
		return shapes
	if id == "east_lot":
		return [Rect2(c + DOME, Vector2.ZERO).grow(DOME_M / 2),
			Rect2(c + PORCH, Vector2.ZERO).grow(0.95), Rect2(c + NEIGHBOR, Vector2.ZERO).grow(0.4)]
	return [Rect2(c + Vector2(-2.2, -2.3), Vector2(4.4, 3.2)),
		Rect2(c + Vector2(-2.05, 1.05), Vector2(1.9, 1.9)),
		Rect2(c + Vector2(1.6, 1.5), Vector2(0.8, 0.8))]

static func parked(farm: Node, id: String, area: Rect2 = Rect2()) -> String:
	var box := area if area.has_area() else ground(id).grow(1.5)
	for key: String in farm.rover_transforms:
		if key == farm.TUNNEL_ROVER or farm.rover_is_away(key): continue
		var pose: Variant = farm._rover_pose_now(key)
		if pose is Vector3 and box.has_point(Vector2(pose.x, pose.z)):
			return "Drive the rover off the lot."
	return ""

# The same pickets and flowers that stand in the other gardens on the farm.
static func _farm_piece(kind: StringName) -> StreetKit.Bag:
	var scene := load(MapFillNear.model_path(StringName("cute_fill_" + kind))) as PackedScene
	var source := scene.instantiate()
	var parts: Array[Dictionary] = []
	BigScatter._gather_stone(source, Transform3D.IDENTITY, parts)
	source.free()
	var bag := StreetKit.Bag.new()
	for part: Dictionary in parts:
		bag.add(part.verts, part.norms, part.indices, Color(part.color, 0.0))
	return bag

static func _seat(at: Vector2, turn: float, half: float) -> Transform3D:
	return Transform3D(ClaimPatch.lean(at, half) * Basis(Vector3.UP, turn), ClaimPatch.ground(at))

static func _open_sign() -> StreetKit.Bag:
	var board := StreetKit.sign_board("", "")
	var face := StreetKit.FACE_M * StreetKit.SIGN_SCALE
	var height := StreetKit.number("words_m", 0.5)
	var gap := StreetKit.number("board_words_m", 0.4)
	var lines: Array[String] = ["This lot", "is open."]
	for i: int in lines.size():
		var at := face + Vector3.UP * gap * (0.5 - i)
		board.put(StreetKit.words(lines[i], height, 1.4 * StreetKit.SIGN_SCALE), Transform3D(Basis.IDENTITY, at))
	return board

# What grows along the fence, measured from the back left corner: kind, across, forward, quarter turns.
# The south lot stays bare on the right, where its ditch is dug.
const BEDS := {
	"west_lot": [[&"planter", 1.1, 0.85, 0], [&"flower_mound", 2.35, 0.8, 0], [&"coldframe", 3.95, 0.95, 0], [&"pots", 5.95, 0.8, 0],
		[&"pots", 0.8, 2.0, 1], [&"flower_mound", 0.75, 3.2, 1]],
	"south_lot": [[&"planter", 1.1, 0.85, 0], [&"coldframe", 2.95, 0.95, 0], [&"pots", 0.8, 2.0, 1], [&"flower_mound", 0.75, 3.2, 1]],
	"east_lot": [[&"planter", 1.1, 0.8, 0], [&"flower_mound", 2.35, 0.8, 0], [&"pots", 3.6, 0.8, 0], [&"flower_mound", 0.75, 1.8, 1]],
	"far_south_lot": [[&"planter", 1.1, 0.8, 0], [&"pots", 2.4, 0.8, 0], [&"flower_mound", 3.65, 0.8, 0], [&"flower_mound", 0.75, 1.8, 1]],
}

# One surface for the whole garden, with its sign while the lot is open.
# The short fence on the right leaves both ways to the mailbox free.
static func _garden(id: String, fence: StreetKit.Bag, mound: StreetKit.Bag, board: StreetKit.Bag = null) -> ArrayMesh:
	var bed := StreetKit.Bag.new()
	var center: Vector2 = ROWS[id].center
	var edge := ground(id).size.x * 0.5 - 0.5
	var width: float = MapFillNear.SIZE[&"low_fence"].x
	var count := roundi(2.0 * edge / width)
	var span := 2.0 * edge / count
	var fit := Transform3D(Basis.from_scale(Vector3.ONE * (span / width)), Vector3.ZERO)
	for i: int in count:
		var along := (i + 0.5) * span - edge
		bed.put(fence, _seat(center + Vector2(along, -edge), 0, span * 0.5) * fit)
		if i < count - 1:
			bed.put(fence, _seat(center + Vector2(-edge, along), PI / 2, span * 0.5) * fit)
		# The south lot has its mailbox on this side, closer to the back fence.
		if i < count - 2 and along + span * 0.5 <= ROWS[id].mail.y - HillQuests.OFFER_M:
			bed.put(fence, _seat(center + Vector2(edge, along), -PI / 2, span * 0.5) * fit)
	var corner := center - Vector2.ONE * edge
	for row: Array in BEDS[id]:
		var piece: StreetKit.Bag = mound if row[0] == &"flower_mound" else StreetKit.model(row[0])
		bed.put(piece, _seat(corner + Vector2(row[1], row[2]), row[3] * PI / 2, 0.6))
	if board:
		# Front left as seen by the farm camera, clear of the letters and their prompt.
		bed.put(board, _seat(center + Vector2(1.0 - edge, edge - 1.0), PI / 4, 0.8))
	return bed.mesh()

static func _mailbox(kit: RoundKit) -> void:
	kit.can(0.15, 0.11, 1.0, WOOD)
	kit.can(0.18, 0.18, 0.1, HONEY, Vector3.UP * 0.8)
	kit.box(Vector3(0.8, 0.55, 0.6), WOOD, Vector3.UP * 1.15, Vector3.ZERO, 0.14, 0.1)
	kit.box(Vector3(0.9, 0.2, 0.7), TEAL, Vector3.UP * 1.4, Vector3.ZERO, 0.16, 0.09)
	for s: int in [-1, 1]:
		var letter := Vector3(0.12 * s, 1.56 + s * 0.08, 0.16 + s * 0.1)
		kit.box(Vector3(0.5, 0.4, 0.08), CREAM, letter, Vector3(0, 0, s * -15))
		kit.ball(Vector3(0.13, 0.13, 0.06), RED, letter + Vector3.BACK * 0.05)

func _ready() -> void:
	name = "EmptyLots"
	# Natural heights and lot positions are fixed across farms. Only visibility changes.
	if _garden_meshes.is_empty():
		var fence := _farm_piece(&"low_fence")
		var mound := _farm_piece(&"flower_mound")
		var board := _open_sign()
		for id: String in ROWS:
			_garden_meshes[id] = [_garden(id, fence, mound, board), _garden(id, fence, mound)]
	for id: String in ROWS:
		var site := Node3D.new()
		site.name = id
		add_child(site)
		RoundKit.node(site, "Mailbox", "lot_mailbox", _mailbox, ClaimPatch.ground(mailbox(id)), Vector3(0, 45, 0))
		var garden := MeshInstance3D.new()
		garden.name = "Garden"
		garden.mesh = _garden_meshes[id][0]
		site.add_child(garden)

	GameState.side_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	GameState.structures_changed.connect(refresh)
	GameState.terrain_changed.connect(refresh)
	GameState.stone_changed.connect(refresh)
	GameState.soil_tilled.connect(refresh.unbind(1))
	GameState.crops_changed.connect(refresh)
	GameState.second_changed.connect(refresh)
	GameClock.day_started.connect(refresh.unbind(1))
	refresh()

var own_walker: Callable
var animals: WildAnimals
var pending: Array[String] = []
var retry: float = 0.0

# Only gardens with no player work on them need to watch passing rovers.
var _gardens: Dictionary[String, MeshInstance3D] = {}
var _poll_s := 0.0

func _process(delta: float) -> void:
	_poll_s -= delta
	if _poll_s > 0: return
	_poll_s = RoadLamps.POLL_S
	for id: String in _gardens:
		_gardens[id].visible = parked(GameState, id) == ""

static func _garden_clear(id: String, kept: Array[Vector2i]) -> bool:
	if obstruction(GameState, id) != "": return false
	for cell: Vector2i in StreetKit.cells(ground(id).grow(-0.01)):
		var soil := Vector3i(cell.x, 0, cell.y)
		if cell in kept or GameState.tilled_cells.has(soil) or GameState.plantings.has(soil): return false
	return true

func refresh() -> void:
	pending.clear()
	_gardens.clear()
	var kept := PingCase.pod_cells(PingCase.of(GameState.second_state))
	kept.append_array(NanaCase.kept_cells(NanaCase.of(GameState.second_state)))
	for id: String in ROWS:
		var row: Dictionary = GameState.side_state[id]
		var site: Node3D = get_node(id)
		var home: Node3D = site.get_node_or_null("Home")
		if home and (row.stage != "home" or home.get_meta("owner_id") != row.pick):
			home.free()
		site.get_node("Mailbox").visible = not site.has_node("Home")
		var garden := site.get_node("Garden") as MeshInstance3D
		# The garden stays until the builders come, so the lot can still be seen.
		garden.mesh = _garden_meshes[id][0 if row.stage == "" else 1]
		if row.stage != "home" and not site.has_node("Home") and _garden_clear(id, kept):
			_gardens[id] = garden
		garden.visible = _gardens.has(id) and parked(GameState, id) == ""
		var parcel: Node3D = site.get_node_or_null("Parcel")
		if parcel: parcel.visible = row.stage == "level"
		if id == "south_lot": _cross(site, row)
		if row.stage == "level" and not parcel:
			RoundKit.node(site, "Parcel", "neighbor_parcel", _parcel, ClaimPatch.ground(ROWS[id].errand))
		# A finished house always comes back. Only the first move-in waits for a clear lot.
		if (row.stage == "home" and not site.has_node("Home")) or (due(GameState, id, row) and obstruction(GameState, id) == ""):
			pending.append(id)
	set_process(not _gardens.is_empty())
	set_physics_process(not pending.is_empty())

## The ditch Bram's cart has to get over, with the planks that lie across it so far.
func _cross(site: Node3D, row: Dictionary) -> void:
	var ditch: Node3D = site.get_node_or_null("Ditch")
	var open_ditch: bool = row.stage in ["pegs", "level", "carrying", "waiting"]
	if open_ditch and not ditch:
		var at := ClaimPatch.ground(ROWS.south_lot.center + Vector2(DITCH_X, 0))
		ditch = RoundKit.node(site, "Ditch", "south_ditch", _ditch, at)
		ditch.basis = ClaimPatch.lean(Vector2(at.x, at.z), 3.0)
		for i: int in 2:
			RoundKit.node(ditch, "Plank%d" % i, "south_plank%d" % i, _plank.bind(2.4 - i * 0.2), Vector3(0, 0.12, -1.6 + i * 0.8))
	if ditch:
		ditch.visible = open_ditch
		for i: int in 2:
			# A save from before the ditch has no planks to count, but its cart is over.
			(ditch.get_child(i) as Node3D).visible = row.stage != "pegs" or bool(int(row.found) & 1 << (SideCase.LotQuest.LONG + i))

static func _ditch(kit: RoundKit) -> void:
	kit.square_box(Vector3(1.55, 0.08, 6.6), SOIL.darkened(0.45), Vector3.UP * 0.02)
	for side: int in [-1, 1]:
		for i: int in 9:
			kit.ball(Vector3(0.36, 0.2 + 0.05 * (i % 3), 0.9), SOIL if i % 2 else SOIL.lightened(0.08), Vector3(side * 0.86, 0, -3.1 + i * 0.77))

static func _plank(kit: RoundKit, long: float) -> void:
	kit.square_box(Vector3(long, 0.1, 0.45), HONEY)
	for i: int in 2:
		kit.square_box(Vector3(0.08, 0.02, 0.45), WOOD, Vector3(long * (i - 0.5) * 0.85, 0.06, 0))

static func _parcel(kit: RoundKit) -> void:
	kit.square_box(Vector3(0.6, 0.5, 0.6), HONEY, Vector3.UP * 0.25)
	kit.square_box(Vector3(0.1, 0.6, 0.7), RED, Vector3.UP * 0.3)
	kit.square_box(Vector3(0.7, 0.6, 0.1), RED, Vector3.UP * 0.3)

static func due(farm: Node, id: String, row: Dictionary) -> bool:
	return row.stage == "waiting" and GameClock.get_day_index() > row.wait_until and not FarmCommands.guest \
		and (SideCase.rules(id) as SideCase.LotQuest).open_now(farm)

## Whether a player stands inside this box, here or on a friend's screen.
func _walker_in(box: Rect2) -> bool:
	for pose: Array in CoopWalkers.out.values():
		if box.has_point(Vector2(pose[0], pose[2])): return true
	var walker: Node3D = own_walker.call() if own_walker.is_valid() else null
	return is_instance_valid(walker) and box.has_point(Vector2(walker.global_position.x, walker.global_position.z))

## What keeps a finished house from standing now. Only this screen's walker and a rover count.
func crowded(id: String) -> String:
	var walker: Node3D = own_walker.call() if own_walker.is_valid() else null
	for shape: Rect2 in house_shapes(id, GameState.side_state[id].pick):
		if is_instance_valid(walker) and shape.grow(Walker.FREE_M).has_point(Vector2(walker.global_position.x, walker.global_position.z)):
			return "Step clear of the builders." if id == "far_south_lot" else "Step clear of the new house."
		var rover := parked(GameState, id, shape.grow(ROVER_M))
		if rover != "": return rover
	return ""

func _clear(id: String) -> bool:
	var box := ground(id).grow(Walker.FREE_M)
	if _walker_in(box): return false
	if animals:
		for group: Dictionary in animals._groups.values():
			for pet: Dictionary in group.animals:
				var at: Vector3 = pet.node.global_position
				if box.has_point(Vector2(at.x, at.z)): return false
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(ground(id).size.x, 4, ground(id).size.y)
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
		var moving: bool = row.stage == "waiting"
		if moving and (not due(GameState, id, row) or not _clear(id)): continue
		if moving:
			row.stage = "home"
			row.wait_until = float(GameClock.get_day_index())
			GameState.side_changed.emit()
			GameState.side_quests()
		if row.stage != "home" or get_node(id).has_node("Home"):
			pending.erase(id)
		elif moving or crowded(id) == "":
			_build(id, row.pick)
			pending.erase(id)
			if not moving: GameState.side_changed.emit()  # An open card drops its note.
	set_physics_process(not pending.is_empty())

func _build(id: String, pick: String) -> void:
	var site: Node3D = get_node(id)
	var home: Node3D = SharedPlace.new() if id == "far_south_lot" else LotHouse.new()
	home.name = "Home"
	home.set_meta("owner_id", pick)
	var center: Vector2 = ROWS[id].center
	home.position = ClaimPatch.ground(center + Vector2(0, -0.7))
	if id == "east_lot":
		home.position = ClaimPatch.ground(center + DOME)
		home.position.y = ClaimPatch.ground(house_shapes(id)[0].end).y
	_gardens.erase(id)
	site.get_node("Garden").hide()
	site.get_node("Mailbox").hide()
	site.add_child(home)
	if home is SharedPlace:
		home.position = ClaimPatch.ground(center)
		home.furnish(pick)
	else:
		(home as LotHouse).furnish(ROWS[id].people[pick], pick)

func target() -> Dictionary:
	var who: String = GameState.local_player_id
	var foot := ClaimCase.foot_of(GameState, who)
	for id: String in ROWS:
		if not GameState.quest_state.has(id): continue
		var row: Dictionary = GameState.side_state[id]
		if not ground(id).grow(HillQuests.TALK_M).has_point(foot) and foot.distance_to(ROWS[id].errand) > HillQuests.OFFER_M:
			continue
		var rule := SideCase.rules(id) as SideCase.LotQuest
		var at := mailbox(id)
		var away: bool = row.stage == "level" and rule.near(GameState, who, ROWS[id].errand, HillQuests.OFFER_M)
		var verb := "Read the letters" if row.stage == "" else "Check the mailbox"
		var home := get_node_or_null(id + "/Home")
		if home is SharedPlace:
			at = ROWS[id].center + Vector2(0, 1.8)
			if rule.near(GameState, who, at, HillQuests.OFFER_M):
				return {"at": ClaimPatch.ground(at) + Vector3.UP, "verb": ROWS[id].people[row.pick].verb,
					"action": &"interact", "lot": id, "away": false}
			continue
		if home is LotHouse:
			var spot: Vector3 = home.owner_figure.global_position
			if rule.near(GameState, who, Vector2(spot.x, spot.z), HillQuests.TALK_M):
				var person: Dictionary = ROWS[id].people[row.pick]
				var said := talk_line(id, person.lines, int(row.wait_until))
				if "{friend}" in said:
					var west: Dictionary = ROWS.west_lot.people.get(GameState.side_state.west_lot.pick, {})
					said = said.replace("{friend}", west.get("name", "A neighbor"))
				return {"at": spot + Vector3.UP, "verb": "Talk to " + person.name, "action": &"interact",
					"lot": id, "who": person.name, "said": said}
			continue
		if away:
			at = ROWS[id].errand
			verb = ROWS[id].people[row.pick].take
		if rule.near(GameState, who, at, HillQuests.OFFER_M):
			return {"at": ClaimPatch.ground(at) + Vector3.UP, "verb": verb, "action": &"interact", "lot": id, "away": away}
	return {}

func open(spot: Dictionary) -> void:
	var home := get_node_or_null(spot.lot + "/Home") as SharedPlace
	if not home:
		SideCardUI.open_for(self, spot.lot, _describe.bind(spot.lot, spot.away))
		return
	if QuestsUI.other_panel_open(get_tree()): return
	var card := SideCardUI.new()
	card.quest = spot.lot
	card.describe = _describe.bind(spot.lot, false)
	add_child(card)
	home.visit(card, own_walker.call() as Walker if own_walker.is_valid() else null)

func _describe(row: Dictionary, id: String, away: bool) -> Dictionary:
	var rule := SideCase.rules(id) as SideCase.LotQuest
	var page := rule.card(row, away)
	if row.stage == "waiting" and GameClock.get_day_index() > row.wait_until:
		page.lines.assign(["Step off the lot so the builders can start."])
	elif row.stage == "home" and pending.has(id):
		page.notice = crowded(id)
	elif row.stage == "home" and id == "far_south_lot":
		var lines: Array = ROWS[id].people[row.pick].lines
		page.lines = [lines[posmod(GameClock.get_day_index() - 1 + first_line(id, lines.size()), lines.size())]]
	return page

# Each house owns its window material. The town keeps its original colors.
class LotHouse extends Node3D:
	var owner_figure: NpcFigure
	var window := StandardMaterial3D.new()
	var hands: Array[Node3D] = []
	var shades: Array[Node3D] = []
	var wheels: Array[Node3D] = []
	var puffs: Array[Node3D] = []
	var elapsed := 0.0
	var last_minute := -1
	var dusk: float = DataManager.get_number(&"day_night", "dusk_hour", 19.5)
	var dawn: float = DataManager.get_number(&"day_night", "dawn_hour", 4.5)

	func furnish(person: Dictionary, pick: String) -> void:
		var model := TadahArt.hang(HullabalooTown.model("homes"), person.house, self)
		var bounds := model.get_aabb()
		for index: int in model.mesh.get_surface_count():
			if model.mesh.surface_get_material(index).resource_name == "glow":
				model.set_surface_override_material(index, window)
		var width := bounds.size.x
		var dome: bool = person.house == "teal_dome"
		var depth := 0.3
		if dome:
			width = DOME_M
			depth = 0.7
			model.scale = Vector3(width / bounds.size.x, 1, DOME_M / bounds.size.z)
			model.position = -bounds.get_center() * model.scale * Vector3(1, 0, 1)
			ClaimPatch.solid(self, Vector3(width, bounds.size.y + depth, DOME_M), Vector3.DOWN * depth)
		else:
			ClaimPatch.solid(self, Vector3(width, bounds.size.y, 3.2))
		var kit := RoundKit.new()
		kit.box(Vector3(width, depth, DOME_M), WOOD, Vector3.DOWN * (depth / 2 - 0.02), Vector3.ZERO, 1.1, 0.06)
		var porch := Node3D.new()
		porch.name = person.porch
		add_child(porch)
		porch.position = _foot(PORCH - DOME if dome else Vector2(-1.1, 2.7))
		porch.rotation.y = PI / 4
		var base := MeshInstance3D.new()
		base.mesh = kit.mesh()
		add_child(base)
		kit = RoundKit.new()
		match person.porch:
			"clocks": _clocks(kit, porch)
			"oven": _oven(kit, porch)
			"signs": _signs(kit)
			"wind": _wind(kit, porch)
			"doors", "umbrellas":
				kit.box(Vector3(1.6, 0.4, 1.1), WOOD, Vector3.ZERO)
				if pick == "wren":
					_doors(kit)
				else:
					for i: int in 2:
						var shade := TadahArt.hang(HullabalooTown.model("yard"), "parasol_magenta" if i else "parasol_mustard", porch)
						shade.scale = Vector3.ONE * 0.3
						shade.position = Vector3(i * 0.8 - 0.4, 0.2 + i * 0.3, 0)
						shades.append(shade)
					kit.can(0.2, 0.2, 0.3, TEAL, Vector3(0.4, 0.35, 0))
		var details := MeshInstance3D.new()
		details.mesh = kit.mesh()
		porch.add_child(details)
		ClaimPatch.solid(porch, Vector3(1.6, 0.7 if pick == "wren" else 1.3, 1.1))
		owner_figure = NpcFigure.make(person.cast)
		owner_figure.name = pick
		owner_figure.npc_id = pick
		owner_figure.get_node("NameTag").words = person.name
		owner_figure.position = _foot(NEIGHBOR - DOME if dome else Vector2(2, 2.6))
		owner_figure.rotation.y = -3 * PI / 4
		add_child(owner_figure)
		GameSettings.bus().reduced_effects_changed.connect(_reduce)
		_reduce(GameSettings.reduced_effects())

	func _foot(offset: Vector2) -> Vector3:
		return ClaimPatch.ground(Vector2(position.x, position.z) + offset) - position

	func _reduce(on: bool) -> void:
		owner_figure.set_process(not on)
		last_minute = -1
		_process(0)

	func _doors(kit: RoundKit) -> void:
		kit.box(Vector3(1.6, 0.5, 0.6), CREAM, Vector3(0, 0.45, -0.1))
		for i: int in 3:
			var hinge := Vector3(i * 0.5 - 0.65, 0.4, 0.24)
			kit.square_box(Vector3(0.3, 0.4, 0.1), WOOD.darkened(0.6), hinge + Vector3(0.15, 0, -0.08))
			kit.frame = RoundKit.pose(hinge, Vector3(0, -42 if i == 1 else 0, 0))
			kit.box(Vector3(0.3, 0.4, 0.1), [RED, HONEY, TEAL][i], Vector3.RIGHT * 0.15)
			kit.ball(Vector3.ONE * 0.1, CREAM, Vector3(0.23, 0, 0.06))
			kit.frame = Transform3D.IDENTITY

	func _clocks(kit: RoundKit, porch: Node3D) -> void:
		kit.square_box(Vector3(1.9, 0.2, 0.7), WOOD, Vector3.UP * 0.8)
		for side: int in [-1, 1]:
			kit.square_box(Vector3(0.2, 0.8, 0.5), WOOD, Vector3(side * 0.7, 0.4, 0))
		for i: int in range(-1, 2):
			var hub := Vector3(i * 0.6, 1.2, 0)
			kit.box(Vector3(0.6, 0.7, 0.4), HONEY if i == 0 else RED, hub)
			kit.can(0.25, 0.25, 0.06, CREAM, hub + Vector3.BACK * 0.2, Vector3(90, 0, 0))
			for n: int in 2:
				var hand := RoundKit.new()
				hand.square_box(Vector3(0.045, 0.14 + n * 0.08, 0.04), TEAL, Vector3.UP * (0.07 + n * 0.04))
				var bar := MeshInstance3D.new()
				bar.mesh = hand.mesh()
				bar.position = hub + Vector3.BACK * (0.25 + n * 0.04)
				bar.rotation.z = i * (1.2 + n)
				porch.add_child(bar)
				if i == 0: hands.append(bar)

	func _oven(kit: RoundKit, porch: Node3D) -> void:
		kit.box(Vector3(1.6, 1.4, 1.2), RED, Vector3.UP * 0.7)
		kit.box(Vector3(1.1, 0.7, 0.2), Color("#482f3a"), Vector3(0, 0.7, 0.6))
		kit.box(Vector3(0.8, 0.3, 0.3), HONEY, Vector3(0, 0.5, 0.7))
		kit.square_box(Vector3(0.4, 1, 0.4), WOOD, Vector3(0.4, 1.8, 0))
		kit.square_box(Vector3(0.6, 0.2, 0.6), CREAM, Vector3(0.4, 2.3, 0))
		for i: int in 3:
			puffs.append(RoundKit.node(porch, "Puff%d" % i, "kiln_puff", func(puff: RoundKit) -> void:
				puff.box(Vector3.ONE * 0.3, CREAM)))

	func _signs(kit: RoundKit) -> void:
		for side: int in [-1, 1]:
			kit.box(Vector3(0.1, 2, 0.2), WOOD, Vector3(0.4 + side * 0.3, 1, 0), Vector3(0, 0, 14 * side))
		kit.square_box(Vector3(1, 1, 0.1), CREAM, Vector3(0.4, 1.2, 0.2))
		for i: int in 3:
			var paint: Color = [TEAL, RED, HONEY][i]
			kit.square_box(Vector3(0.7 - i * 0.1, 0.1, 0.1), paint, Vector3(0.4, 1.5 - 0.3 * i, 0.3))
			kit.box(Vector3(0.4, 1.5 - i * 0.2, 0.1), paint, Vector3(-0.55, 0.7 - i * 0.1, 0.2 * i), Vector3(0, 0, 18 - i * 12))

	func _wind(kit: RoundKit, porch: Node3D) -> void:
		for i: int in 3:
			var hub := Vector3((i - 1) * 0.7, 1.4 + 0.5 * i, 0)
			kit.rod(Vector3(hub.x, 0, 0), hub, 0.07, WOOD)
			for band: int in 3:
				kit.square_box(Vector3(0.3, 0.3, 0.3), RED if band != 1 else CREAM, hub - Vector3(0, band * 0.1, 0.2 + 0.3 * band))
			wheels.append(RoundKit.node(porch, "Fan%d" % i, "wind_fan", func(fan: RoundKit) -> void:
				for k: int in 4:
					fan.frame = Transform3D(Basis(Vector3.BACK, k * PI / 2), Vector3.ZERO)
					fan.square_box(Vector3(0.15, 0.3, 0.1), TEAL if k % 2 else HONEY, Vector3(0.05, 0.16, 0)), hub + Vector3.BACK * 0.15))

	func _process(delta: float) -> void:
		var hour := GameClock.get_hour()
		var still := GameSettings.reduced_effects()
		if int(hour * 60) != last_minute:
			var night := hour < dawn or hour >= dusk
			window.albedo_color = Color("#ffd082") if night else Color("#a8e0dd")
			window.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if night else BaseMaterial3D.SHADING_MODE_PER_PIXEL
			if not hands.is_empty() and (last_minute < 0 or not still):
				hands[0].rotation.z = -TAU * hour / 12
				hands[1].rotation.z = -TAU * fmod(hour, 1)
			for puff: Node3D in puffs:
				puff.visible = not still and hour >= 6 and hour < 12
			last_minute = int(hour * 60)
		if still or GameClock.paused: return
		elapsed += delta
		for shade: Node3D in shades: shade.rotate_y(delta * 0.35)
		for wheel: Node3D in wheels: wheel.rotate_z(delta * 2)
		for i: int in puffs.size():
			var age := fmod(elapsed * 0.5 + i / 3.0, 1)
			puffs[i].position = Vector3(0.4 + age * 0.5, 2.55 + age, 0)
			puffs[i].scale = Vector3.ONE * (1.0 - age)

# Both the reload check and the physics bodies use these same boxes.
class SharedPlace extends Node3D:
	const SEATS := [Vector3(-1.6, 0, 0), Vector3(0, 0, 1.6), Vector3(1.6, 0, 0)]
	var steam: Array[Node3D] = []
	var kettle: Node3D
	var cup: Node3D
	var pour: Tween
	var elapsed := 0.0

	static func boxes(pick: String) -> Array[AABB]:
		var out: Array[AABB] = []
		if pick == "tea":
			out.append(AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2)))
			for seat: Vector3 in SEATS:
				out.append(AABB(seat - Vector3(0.3, 0, 0.3), Vector3(0.6, 0.6, 0.6)))
		else:
			out.append(AABB(Vector3(-1.8, 0, -1.2), Vector3(3.6, 2.5, 0.6)))
			out.append(AABB(Vector3(-1, 0, 0), Vector3(2, 0.5, 0.6)))
		return out

	func furnish(pick: String) -> void:
		for box: AABB in boxes(pick):
			ClaimPatch.solid(self, box.size, box.get_center() * Vector3(1, 0, 1))
		if pick == "nook":
			RoundKit.node(self, "ReadingNook", "lot_nook", _nook)
			set_process(false)
			return
		RoundKit.node(self, "TeaStand", "lot_tea", _stand)
		kettle = RoundKit.node(self, "Kettle", "lot_kettle", _pot, Vector3(-0.4, 1, 0.5))
		cup = RoundKit.node(self, "Cup", "lot_cup", func(kit: RoundKit) -> void:
			kit.can(0.1, 0.14, 0.2, CREAM)
			kit.can(0.12, 0.12, 0.01, WOOD, Vector3.UP * 0.2)
			kit.ring(0.07, 0.02, HONEY, Vector3(0.14, 0.1, 0), Vector3(90, 0, 0)), Vector3(0.2, 1, 0.5))
		cup.hide()
		for i: int in 3:
			steam.append(RoundKit.node(kettle, "Steam", "lot_steam", func(kit: RoundKit) -> void:
				kit.box(Vector3.ONE * 0.14, CREAM)))
		GameSettings.bus().reduced_effects_changed.connect(_reduce)
		_reduce(GameSettings.reduced_effects())

	func _nook(kit: RoundKit) -> void:
		kit.box(Vector3(3.6, 2.6, 0.2), TEAL, Vector3(0, 1.2, -1.1))
		for side: int in [-1, 1]:
			kit.square_box(Vector3(0.2, 2.6, 0.6), WOOD, Vector3(side * 1.7, 1.2, -0.9))
			kit.square_box(Vector3(0.3, 0.4, 0.5), WOOD, Vector3(side * 0.8, 0.2, 0.3))
		kit.box(Vector3(2, 0.2, 0.6), HONEY, Vector3(0, 0.4, 0.3))
		for i: int in 11:
			kit.box(Vector3(0.4, 0.3, 3), RED if i % 2 else WOOD, Vector3(i * 0.4 - 2, 2.6, 0), Vector3(6, 0, 0))
		for shelf: int in 3:
			var y := shelf * 0.6 + 0.4
			kit.square_box(Vector3(3.2, 0.1, 0.4), WOOD, Vector3(0, y, -0.8))
			for i: int in 12:
				var h := 0.3 + 0.1 * ((i + shelf) % 3)
				kit.box(Vector3(0.18, h, 0.3), [RED, CREAM, HONEY, TEAL][(i + shelf) % 4], Vector3(i * 0.2 - 1.5, y + 0.05 + h / 2, -0.8))
		kit.can(0.1, 0.1, 0.4, WOOD, Vector3(1.2, 1.05, -0.8))
		kit.can(0.3, 0.2, 0.3, HONEY, Vector3(1.2, 1.3, -0.8))

	func _stand(kit: RoundKit) -> void:
		kit.can(0.9, 0.9, 0.9, TEAL)
		kit.can(1, 1, 0.1, WOOD, Vector3.UP * 0.9)
		kit.can(0.1, 0.1, 2, WOOD, Vector3.UP)
		for seat: Vector3 in SEATS:
			kit.can(0.2, 0.2, 0.5, WOOD, seat)
			kit.can(0.3, 0.3, 0.1, RED, seat + Vector3.UP * 0.5)
		for i: int in 6:
			kit.can(2.1 - i * 0.3, 1.8 - i * 0.3, 0.16, CREAM if i % 2 else RED, Vector3.UP * (2.4 + i * 0.16))
		kit.ball(Vector3.ONE * 0.4, HONEY, Vector3.UP * 3.4)

	func _pot(kit: RoundKit) -> void:
		kit.ball(Vector3(0.6, 0.5, 0.6), HONEY, Vector3.UP * 0.25)
		kit.can(0.2, 0.2, 0.1, RED, Vector3.UP * 0.45)
		kit.ring(0.25, 0.05, WOOD, Vector3.UP * 0.44, Vector3(90, 0, 0))
		kit.rod(Vector3(0.2, 0.2, 0), Vector3(0.45, 0.45, 0), 0.09, HONEY)

	func _reduce(still: bool) -> void:
		if still and pour:
			pour.kill()
			kettle.rotation.z = 0
		set_process(not still)
		for puff: Node3D in steam: puff.visible = not still
		_process(0)

	func _process(delta: float) -> void:
		if GameClock.paused and delta > 0: return
		elapsed += delta
		for i: int in steam.size():
			var age := fmod(elapsed * 0.6 + i / 3.0, 1)
			steam[i].position = Vector3(0.45 + age * 0.2, 0.5 + age * 0.8, 0)
			steam[i].scale = Vector3.ONE * (1 - age)

	func visit(card: SideCardUI, walker: Walker) -> void:
		if kettle:
			cup.show()
			card.tree_exiting.connect(cup.hide)
			if not GameSettings.reduced_effects():
				if pour: pour.kill()
				pour = create_tween()
				pour.tween_property(kettle, "rotation:z", -0.58, 0.35)
				pour.tween_property(kettle, "rotation:z", 0.0, 0.35)
		elif walker:
			# Only pose the model. The player's feet stay where they can stand up.
			var model := walker.model
			var before := model.transform
			model.set_seated(true)
			model.global_transform = Transform3D(Basis(Vector3.UP, PI), to_global(Vector3(0, 0.5, 0.3)))
			card.tree_exiting.connect(func() -> void:
				if is_instance_valid(model):
					model.transform = before
					model.set_seated(false))
