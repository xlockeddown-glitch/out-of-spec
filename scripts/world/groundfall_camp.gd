class_name GroundfallCamp
extends Node3D
## The laundry pod and the camp it becomes (slice 416). Its ground is kept free on every
## farm. The pod shows once Odalys has called, with a cross painted where it was told to
## land; when the Air Card is signed, all four step out and Gerald's planter goes on the
## cross. Everything comes from GameState.groundfall_state, so guests, late joiners and
## loads see the same camp. Spots and looks are [PLACEHOLDER] until slice 419's art.
## Slice 418 adds the yard north of the pod: the camp table while the ring's vote is open,
## three or five huts the morning after the pick, and then what the ending leaves behind.

const DIG_REFUSAL: String = "This ground is kept clear for a landing."
const FACE_VIEW_DEG: float = ClaimPatch.FACE_VIEW_DEG
const POD_AT := Vector2(-86.3, -6.1)
const SHELTER_AT := Vector2(-81.4, -6.6)
const CASE_AT := Vector2(-83.2, -5.4)
const TOOLBOX_AT := Vector2(-88.6, -2.2)
const PLANTER_AT := Vector2(-81.6, -0.8)
const LINE_AT := Vector2(-86.6, 0.4)
const POD_SIZE := Vector3(2.5, 2.9, 2.5)
const SHELTER_SIZE := Vector3(2.8, 2.1, 1.6)
const PLANTER_SIZE := Vector3(1.8, 0.6, 0.9)
const CASE_SIZE := Vector3(0.6, 0.3, 0.4)
const RADIO_SIZE := Vector3(0.45, 2.6, 0.45)
const RADIO_VOXEL_M: float = 0.076
const TOOLBOX_SIZE := Vector3(0.6, 0.4, 0.4)
## Where each stands once the camp is down. Before that only Tamsin shows, at the hatch.
const STAND_AT: Dictionary = { "tamsin": Vector2(-85.0, -4.8), "ferro": Vector2(-87.4, -2.4),
	"posy": Vector2(-82.6, -2.0), "dov": Vector2(-82.2, -4.6) }
## The yard (slice 418), a second kept site that joins the first on its north side.
const YARD := Rect2(-90.0, -22.0, 12.0, 12.0)
const TABLE_SIZE := Vector3(1.9, 0.8, 1.62)
const HUT_SIZE := Vector3(2.2, 2.0, 2.3)
## Three stand in both endings, and the last two only when everyone comes down.
const HUTS_AT: Array[Vector2] = [Vector2(-88.0, -20.0), Vector2(-83.6, -20.1), Vector2(-79.9, -17.2),
	Vector2(-88.1, -15.6), Vector2(-79.9, -12.4)]
const LONG_TABLE_AT: Array[Vector2] = [Vector2(-85.4, -12.6), Vector2(-82.6, -15.4)]  # Either end of the first.
const YARD_LINE_AT := Vector2(-87.6, -15.6)
const FLAGS_AT := Vector2(-85.2, -17.6)
const LAMP_AT := Vector2(-87.0, -11.4)
const LAMP_GLOW := Color("#ffd98a")
const QUADE_AT := Vector2(-82.2, -11.9)  # Only once the ring is down; until then she is a voice.
const BEANS_AT := Vector2(-83.6, -11.3)
const PEEK_AT := Vector2(-85.05, -5.15)  # Tamsin beside the half-shut hatch.
const HATCH_AJAR_DEG: float = 62.0  # 0 is shut.
const HATCH_OPEN_DEG: float = 125.0
const SHEET := Color("#f4ecd8")
const STRIPES: Array[Color] = [Color("#5b8fc7"), Color("#d9705f"), Color("#e6b34a")]
const CROSS := Color("#e8f1ea")
const HATCH_DARK := Color("#241f26")
const PEA := Color("#5fae4b")
const LOOK_EVERY_S: float = 0.25

const PHOTO := Vector3(-0.52, 0.801, 0.19)
var _tray: Node3D
var _photo: MeshInstance3D
var _people: Dictionary[String, NpcFigure] = {}
var _called: Node3D  # Shown from Odalys's call on.
var _before: Node3D  # Only until the camp is down: the cross, the fallen sheets, the shut hatch.
var _after: Node3D  # The camp's own things.
var _label: Label3D
var _hatch: MeshInstance3D
var _radio_label: Label3D
var _geralds: Dictionary[String, MeshInstance3D] = {}
var _table: Node3D  # From the vote's quest on (slice 418).
var _huts: Array[Node3D] = []  # In the order they go up.
var _stay: Node3D  # What the yard has once the ring stays up, and once it is down.
var _down: Node3D
var _barometer: Node3D  # Once the vote is settled.
## Physics frames before the first look for a rover: a farm that has just opened can't feel one yet.
const SETTLE_FRAMES: int = 5
var _settling: int = SETTLE_FRAMES
## Solids waiting for a rover or player to leave before they turn on.
var _waiting: Array[StaticBody3D] = []
var _solids: Dictionary[StaticBody3D, Node3D] = {}
var _look_left_s: float = 0.0
var _look_at: Dictionary[String, Variant] = {}


static func footprint() -> Rect2:
	return LandmarkDressing.footprint(GroundfallCase.CENTER, GroundfallCase.FOOTPRINT)


static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"GroundfallCamp": footprint(), "GroundfallYard": YARD}


static func covers(at: Vector2, grow: float = 0.0) -> bool:
	return footprint().grow(grow).has_point(at) or YARD.grow(grow).has_point(at)


static func on_footprint(cell: Vector2i) -> bool:
	var square := Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M)
	return square.intersects(footprint()) or square.intersects(YARD)


## Where `id` stands once the pod is down. Tamsin waits by the radio to say the number (slice 417).
static func stand_at(id: String) -> Vector2:
	if id == "quade":
		return QUADE_AT
	return RingCase.TAMSIN_AT if id == "tamsin" and GameState.ring_stage == "places_known" else STAND_AT[id]


## Who a player at `at` would talk to: the nearest of the four.
static func person_near(at: Vector2) -> String:
	var best: String = ""
	var best_m: float = INF
	for id: String in GroundfallCase.PEOPLE:
		var gap: float = at.distance_to(stand_at(id))
		if gap < best_m:
			best_m = gap
			best = id
	return best


## The whole camp, with every solid on (LayoutSweep reads it so). In the tree it then shows
## only what the farm's state has.
static func build() -> GroundfallCamp:
	var root := GroundfallCamp.new()
	root.name = "GroundfallCamp"
	root._called = root._group("Called")
	root._before = root._group("BeforeLanding")
	root._after = root._group("Camp")
	var pod: Node3D = root._piece(root._called, "LaundryPod", POD_AT, FACE_VIEW_DEG)
	root._solid(root._called, pod, POD_SIZE)
	root._dress_pod(pod)
	var shelter: Node3D = root._piece(root._called, "Shelter", SHELTER_AT, FACE_VIEW_DEG)
	_prop(shelter, "cute_fill_shelter", SHELTER_SIZE, SHEET)
	root._solid(root._called, shelter, SHELTER_SIZE)
	_prop(root._piece(root._called, "InstrumentCase", CASE_AT, FACE_VIEW_DEG), "cute_scatter_instrument_case", CASE_SIZE, STRIPES[2])
	# Before: a painted cross, sheets where they fell, and a hatch that is nearly shut.
	var cross: Node3D = root._piece(root._before, "Cross", PLANTER_AT, 0.0)
	LandmarkDressing.paint(cross, Vector2.ZERO, Vector2(1.5, 0.22), CROSS)
	LandmarkDressing.paint(cross, Vector2.ZERO, Vector2(0.22, 1.5), CROSS)
	root._fallen_sheets()
	# After: the sheets on a line, a toolbox, and Gerald on the cross.
	_prop(root._piece(root._after, "Toolbox", TOOLBOX_AT, FACE_VIEW_DEG), "cute_fill_toolbox", TOOLBOX_SIZE, STRIPES[1])
	var planter: Node3D = root._piece(root._after, "GeraldsPlanter", PLANTER_AT, FACE_VIEW_DEG)
	root._solid(root._after, planter, PLANTER_SIZE)
	root._gerald(planter)
	root._washing_line()
	root._after.add_child(preload("res://scripts/world/camp_tank.gd").new())
	root._after.add_child(preload("res://scripts/world/drop_pole.gd").new())
	root._after.add_child(preload("res://scripts/world/beanbag_court.gd").new())
	root._after.add_child(preload("res://scripts/world/distance_stick.gd").new())
	root._after.add_child(preload("res://scripts/world/supper_blanket.gd").new())
	root._after.add_child(preload("res://scripts/world/field_day_lawn.gd").new())
	for id: String in GroundfallCase.PEOPLE:
		var figure: NpcFigure = NpcFigure.make(id)
		figure.name = id.capitalize()
		figure.position = ClaimPatch.ground(STAND_AT[id])
		figure.rotation.y = ClaimPatch.yaw_for(FACE_VIEW_DEG)
		(root._called if id == "tamsin" else root._after).add_child(figure)
		root._people[id] = figure
	# Slice 417: the ring calls on this. No solid, so nobody is ever shut in by it.
	var radio: Node3D = root._piece(root._after, "CampRadio", RingCase.RADIO_AT, FACE_VIEW_DEG)
	ClaimPatch.model(radio, "relay_mast", RADIO_VOXEL_M, RADIO_SIZE)
	CampYard.radio_set(radio, Vector3(0, 0.85, -0.3), STRIPES[0])
	root._radio_label = TunnelLook.label(RingCase.line("map_label"), ClaimPatch.ground(RingCase.RADIO_AT) + Vector3.UP * (RADIO_SIZE.y + 0.5), LavaHubProps.CYAN)
	root._after.add_child(root._radio_label)
	root._label = TunnelLook.label("", ClaimPatch.ground(POD_AT) + Vector3.UP * 4.2, LavaHubProps.CYAN)
	root._called.add_child(root._label)
	root._build_yard()
	DailyDialProp.put(root._called, "camp_glass")
	root._tray = _piece(root._after, "PeaTray", PeasQuest.CLOTH, FACE_VIEW_DEG)
	RoundKit.node(root._tray, "DampCloth", "pea_cloth", _cloth)
	RoundKit.node(root._tray, "Ten", "ten_peas", _ten)
	RoundKit.node(root._tray, "Tails", "pea_tails", _tails)
	root._photo = RoundKit.node(root._table.get_node("CampTable"), "Supper", "pea_supper", _supper, PHOTO)
	return root


## Slice 418: every group on, like the rest; refresh() picks.
func _build_yard() -> void:
	_table = _group("VoteTable")
	_table_at(_table, "CampTable", VoteCase.TABLE_AT)
	_table.add_child(TunnelLook.label(VoteCase.line("map_label"), ClaimPatch.ground(VoteCase.TABLE_AT) + Vector3.UP * 2.2, LavaHubProps.CYAN))
	for i: int in HUTS_AT.size():
		var group: Node3D = _group("Hut%d" % (i + 1))
		_hut(_piece(group, "Hut", HUTS_AT[i], FACE_VIEW_DEG), STRIPES[i % STRIPES.size()])
		_solid(group, group.get_node("Hut") as Node3D, HUT_SIZE)
		_huts.append(group)
	_stay = _group("RingStaysUp")
	CampYard.clothes_line(_piece(_stay, "ClothesLine", YARD_LINE_AT, FACE_VIEW_DEG), STRIPES)
	_down = _group("EveryoneDown")
	for i: int in LONG_TABLE_AT.size():
		_table_at(_down, "LongTable%d" % (i + 1), LONG_TABLE_AT[i])
	CampYard.flags(_piece(_down, "Flags", FLAGS_AT, FACE_VIEW_DEG), STRIPES)
	_lamp(_piece(_down, "RingLamp", LAMP_AT, FACE_VIEW_DEG))
	var beans: Node3D = _piece(_down, "QuadesBeans", BEANS_AT, FACE_VIEW_DEG)
	_prop(beans, "cute_fill_planter", PLANTER_SIZE, TunnelLook.TIMBER)
	CampYard.beans(beans, PLANTER_SIZE.y)
	var quade: NpcFigure = NpcFigure.make("quade")
	quade.name = "Quade"
	quade.position = ClaimPatch.ground(QUADE_AT)
	quade.rotation.y = ClaimPatch.yaw_for(FACE_VIEW_DEG)
	_down.add_child(quade)
	_people["quade"] = quade
	_barometer = _group("Barometer")  # Slice 607.
	var post: Node3D = _piece(_barometer, "CampBarometer", CampBarometer.AT, FACE_VIEW_DEG)
	CampBarometer.dress(post)
	_solid(_barometer, post, CampBarometer.SIZE)


func _table_at(group: Node3D, node_name: String, at: Vector2) -> void:
	var piece: Node3D = _piece(group, node_name, at, FACE_VIEW_DEG)
	_prop(piece, "cute_fill_picnic_table", TABLE_SIZE, TunnelLook.TIMBER)
	_solid(group, piece, TABLE_SIZE)


## A small hut with its door to the view: HUT_SIZE is its walls, and only the roof and step reach out.
static func _hut(hut: Node3D, stripe: Color) -> void:
	CampYard.hut(hut, stripe, HUT_SIZE)


## The lamp from over the ring's front door, still lit.
static func _lamp(piece: Node3D) -> void:
	GroundfallProps.ring_lamp(piece)
	var plate: Label3D = ClaimPatch.label(VoteCase.line("lamp_text"), 28, 0.0045)
	plate.position = Vector3(0, 1.5, -0.14)
	plate.rotation.y = PI
	piece.add_child(plate)


func _group(node_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	add_child(node)
	return node


static func _piece(parent: Node3D, node_name: String, at: Vector2, bearing: float) -> Node3D:
	var piece := Node3D.new()
	piece.name = node_name
	piece.position = ClaimPatch.ground(at)
	piece.rotation.y = ClaimPatch.yaw_for(bearing)
	parent.add_child(piece)
	return piece


func _solid(group: Node3D, piece: Node3D, size: Vector3) -> void:
	var body: StaticBody3D = ClaimPatch.solid(piece, size)
	body.collision_layer = 0  # refresh() asks for it and _physics_process() turns it on.
	_solids[body] = group


## A prop in metres, or a box of its `size` when its model is missing.
static func _prop(parent: Node3D, file: String, size: Vector3, tint: Color) -> void:
	var path: String = "res://assets/voxels_cute/" + file + ".glb"
	if ResourceLoader.exists(path):
		parent.add_child((load(path) as PackedScene).instantiate())
		return
	_block(parent, size, Vector3(0, size.y * 0.5, 0), tint)


static func _block(parent: Node3D, size: Vector3, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(CuteLook.box_mesh(size, 0.3), at, TunnelLook.flat_mat(tint), turn_deg)
	parent.add_child(part)
	return part


## A home and not a parcel: a round door that swings, with a light on inside.
func _dress_pod(pod: Node3D) -> void:
	GroundfallProps.pod(pod)
	_hatch = GroundfallProps.hatch(pod)


func _fallen_sheets() -> void:
	GroundfallProps.fallen_sheets(_piece(_before, "FallenSheets", LINE_AT, FACE_VIEW_DEG))


func _washing_line() -> void:
	GroundfallProps.washing_line(_piece(_after, "WashingLine", LINE_AT, FACE_VIEW_DEG), 2.6, 2.0)


## One pea, on a bench of his own. All three sizes are here, and refresh() shows the one he is.
func _gerald(planter: Node3D) -> void:
	GroundfallProps.gerald_bench(planter, PLANTER_SIZE)
	var pea := Node3D.new()
	pea.name = "Gerald"
	pea.position = Vector3(0.1, GroundfallProps.BENCH_TOP, 0)
	planter.add_child(pea)
	for size: String in GroundfallProps.SIZES:
		_geralds[size] = GroundfallProps.gerald(pea, size)
	var tag: Label3D = ClaimPatch.label("GERALD", 28, 0.0045)
	tag.name = "GeraldTag"
	tag.position = Vector3(0, GroundfallProps.BENCH_TOP - 0.2, -PLANTER_SIZE.z * 0.43 - 0.03)
	tag.rotation.y = PI  # The bench's front looks along -Z; a Label3D reads from +Z.
	planter.add_child(tag)


static func _cloth(kit: RoundKit) -> void:
	kit.can(0.42, 0.54, 0.096, STRIPES[1], Vector3.DOWN * 0.036)
	kit.ring(0.51, 0.035, STRIPES[2], Vector3.UP * 0.069)
	kit.box(Vector3(0.83, 0.054, 0.51), Color("#68aab9"), Vector3.UP * 0.085)
	kit.box(Vector3(0.76, 0.043, 0.47), Color("#b9ebe3"), Vector3.UP * 0.116, Vector3(0, -4, 0))

static func _seed(i: int) -> Vector3:
	return Vector3((i % 5 - 2) * 0.143, 0.18, -0.126 if i < 5 else 0.073)

static func _ten(kit: RoundKit) -> void:
	for i: int in PeasQuest.TESTED:
		kit.ball(Vector3.ONE * 0.108, PEA.lightened(0.11 * (i % 3)), _seed(i), Vector3.ZERO, 8)

static func _tails(kit: RoundKit) -> void:
	for i: int in PeasQuest.SPROUTED:
		var p: Vector3 = _seed(i)
		var tip: Vector3 = p + Vector3(0.057, 0.041, 0.069)
		kit.tube([p, p + Vector3(0.018, 0.018, 0.061), tip], 0.017, Color.WHITE)
		kit.leaf(0.056, 0.045, PEA, tip, Vector3(0, 0, 12))

static func _supper(kit: RoundKit) -> void:
	kit.box(Vector3(0.41, 0.046, 0.18), TunnelLook.TIMBER, Vector3.UP * 0.023)
	kit.box(Vector3(0.62, 0.44, 0.06), STRIPES[2], Vector3.UP * 0.25)
	kit.box(Vector3(0.55, 0.36, 0.018), SHEET, Vector3(0, 0.25, -0.032))
	for i: int in 4:
		var head := Vector3((i - 1.5) * 0.121, 0.324 + 0.028 * (i % 2), -0.052)
		kit.ball(Vector3(0.117, 0.125, 0.02), STRIPES[i % 3], head + Vector3.DOWN * 0.083, Vector3.ZERO, 10)
		kit.ball(Vector3(0.104, 0.104, 0.026), Color("#efac78").darkened(0.13 * i), head, Vector3.ZERO, 10)
		for side: int in [-1, 1]:
			kit.ball(Vector3.ONE * 0.016, HATCH_DARK, head + Vector3(side * 0.019, -0.019, -0.013), Vector3.ZERO, 6)
	kit.box(Vector3(0.106, 0.074, 0.036), STRIPES[0], Vector3(-0.186, 0.147, -0.061))
	kit.rod(Vector3(-0.23, 0.18, -0.07), Vector3(-0.25, 0.26, -0.07), 0.006, HATCH_DARK)
	for i: int in PeasQuest.COOKED:
		kit.ball(Vector3.ONE * 0.039, PEA, Vector3(0.046 * i - 0.11, 0.135, -0.064), Vector3.ZERO, 6)

func _peas() -> void:
	var row: Dictionary = GameState.side_state[PeasQuest.ID]
	_tray.visible = row.stage != ""
	_tray.get_node("Ten").visible = row.stage in ["soaking", "sprouted", "counted"]
	_tray.get_node("Tails").visible = row.stage in ["sprouted", "counted"] or (row.stage == "soaking" and GameClock.get_day_index() >= row.wait_until)
	_photo.visible = row.pick == "some"

func _ready() -> void:
	GameState.side_changed.connect(_peas)
	GameState.groundfall_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	# The huts go up overnight, when nothing in the state changes. A guest's groundfall_changed says so too.
	GameClock.day_started.connect(refresh.unbind(1))
	add_child(RingLight.new())
	refresh()


func refresh() -> void:
	_peas()
	var stage: String = GameState.groundfall_stage
	_called.visible = stage != ""
	_before.visible = stage != "" and stage != "landed"
	_after.visible = stage == "landed"
	_label.text = GroundfallCase.line("map_label_camp" if stage == "landed" else "map_label")
	# Half shut with Tamsin on the step, until the card is signed.
	var turn: float = deg_to_rad(HATCH_OPEN_DEG if stage == "landed" else HATCH_AJAR_DEG)
	_hatch.position = GroundfallProps.hatch_at(turn)
	_hatch.rotation.y = -turn
	for size: String in _geralds:
		_geralds[size].visible = size == GroundfallProps.gerald_size()
	_people["tamsin"].position = ClaimPatch.ground(stand_at("tamsin") if stage == "landed" else PEEK_AT)
	_radio_label.visible = GameState.ring_stage != ""
	_table.visible = GameState.vote_stage != ""
	var standing: int = VoteCase.huts(GameState)
	for i: int in _huts.size():
		_huts[i].visible = i < standing
	_stay.visible = GameState.vote_choice == VoteCase.STAY
	_down.visible = GameState.vote_choice == VoteCase.DOWN
	_barometer.visible = VoteCase.stage_of(GameState) == "settled"
	set_process(_called.visible)
	_waiting.clear()
	for body: StaticBody3D in _solids:
		var on: bool = _solids[body].visible
		if not on:
			body.collision_layer = 0
		elif body.collision_layer == 0:
			_waiting.append(body)
	set_physics_process(_settling > 0 or not _waiting.is_empty())


## A solid turns on once no rover or player is inside it, so the pod can't trap anyone.
func _physics_process(_delta: float) -> void:
	if _settling > 0:
		_settling -= 1
		return
	for body: StaticBody3D in _waiting.duplicate():
		if _is_clear(body):
			body.collision_layer = 1
			_waiting.erase(body)
	set_physics_process(not _waiting.is_empty())


func _is_clear(body: StaticBody3D) -> bool:
	var shape: CollisionShape3D = body.get_child(0)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape.shape
	ask.transform = shape.global_transform
	ask.exclude = [body.get_rid()]
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(ask):
		if not hit["collider"] is StaticBody3D:
			return false
	return true


func _process(delta: float) -> void:
	_look_left_s -= delta
	var look: bool = _look_left_s <= 0.0
	if look:
		_look_left_s = LOOK_EVERY_S
		if GameState.side_state[PeasQuest.ID].stage == "soaking":
			_peas()  # The guest clock can cross the day without a new reading.
		_radio_label.text = VoteCase.line("radio_pass") if RingLight.share_now() >= 0.0 else RingCase.line("map_label")
	for id: String in _people:
		if look:
			_look_at[id] = ClaimPatch.nearest_player(stand_at(id))
		ClaimPatch.turn_to(_people[id], _look_at.get(id), delta)
