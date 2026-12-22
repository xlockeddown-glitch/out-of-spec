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

var _people: Dictionary[String, NpcFigure] = {}
var _called: Node3D  # Shown from Odalys's call on.
var _before: Node3D  # Only until the camp is down: the cross, the fallen sheets, the shut hatch.
var _after: Node3D  # The camp's own things.
var _label: Label3D
var _hatch: MeshInstance3D
var _radio_label: Label3D
var _table: Node3D  # From the vote's quest on (slice 418).
var _huts: Array[Node3D] = []  # In the order they go up.
var _stay: Node3D  # What the yard has once the ring stays up, and once it is down.
var _down: Node3D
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
	ClaimPatch.model(pod, "drop_pod", 0.138, POD_SIZE)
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
	_prop(planter, "cute_fill_planter", PLANTER_SIZE, TunnelLook.TIMBER)
	root._solid(root._after, planter, PLANTER_SIZE)
	_gerald(planter)
	root._washing_line()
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
	var set_box: MeshInstance3D = _block(radio, Vector3(0.6, 0.4, 0.35), Vector3(0, 0.85, -0.3), STRIPES[0])
	set_box.name = "RadioSet"
	_block(set_box, Vector3(0.22, 0.22, 0.04), Vector3(-0.14, 0, -0.19), HATCH_DARK).name = "Speaker"
	root._radio_label = TunnelLook.label(RingCase.line("map_label"), ClaimPatch.ground(RingCase.RADIO_AT) + Vector3.UP * (RADIO_SIZE.y + 0.5), LavaHubProps.CYAN)
	root._after.add_child(root._radio_label)
	root._label = TunnelLook.label("", ClaimPatch.ground(POD_AT) + Vector3.UP * 4.2, LavaHubProps.CYAN)
	root._called.add_child(root._label)
	root._build_yard()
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
	var line: Node3D = _piece(_stay, "ClothesLine", YARD_LINE_AT, FACE_VIEW_DEG)
	for side: float in [-1.0, 1.0]:
		_block(line, Vector3(0.12, 1.9, 0.12), Vector3(side * 1.5, 0.95, 0), TunnelLook.TIMBER)
	_block(line, Vector3(3.0, 0.03, 0.03), Vector3(0, 1.8, 0), TunnelLook.HOSE)
	for i: int in 4:  # Shirts, at last. Nobody sleeps in these.
		_block(line, Vector3(0.44, 0.55, 0.05), Vector3(i * 0.68 - 1.02, 1.5, 0), STRIPES[i % 3])
		_block(line, Vector3(0.64, 0.16, 0.05), Vector3(i * 0.68 - 1.02, 1.68, 0), STRIPES[i % 3])
	var trellis: Node3D = _piece(_stay, "GeraldsTrellis", PLANTER_AT, FACE_VIEW_DEG)
	for side: float in [-1.0, 1.0]:
		_block(trellis, Vector3(0.07, 1.6, 0.07), Vector3(side * 0.6, 1.2, 0.3), TunnelLook.TIMBER_LIGHT)
	for i: int in 3:
		_block(trellis, Vector3(1.3, 0.05, 0.05), Vector3(0, 1.0 + i * 0.42, 0.3), TunnelLook.TIMBER_LIGHT)
	for i: int in 4:  # Gerald, going up in the world.
		_block(trellis, Vector3(0.2, 0.05, 0.14), Vector3(-0.12 if i % 2 == 0 else 0.12, 1.0 + i * 0.22, 0.24), PEA, Vector3(0, 0, -20 if i % 2 == 0 else 20))
	_down = _group("EveryoneDown")
	for i: int in LONG_TABLE_AT.size():
		_table_at(_down, "LongTable%d" % (i + 1), LONG_TABLE_AT[i])
	_flags(_piece(_down, "Flags", FLAGS_AT, FACE_VIEW_DEG))
	_lamp(_piece(_down, "RingLamp", LAMP_AT, FACE_VIEW_DEG))
	var beans: Node3D = _piece(_down, "QuadesBeans", BEANS_AT, FACE_VIEW_DEG)
	_prop(beans, "cute_fill_planter", PLANTER_SIZE, TunnelLook.TIMBER)
	for i: int in 4:  # Planted with care, roots up.
		var stem: MeshInstance3D = _block(beans, Vector3(0.05, 0.3, 0.05), Vector3(i * 0.4 - 0.6, PLANTER_SIZE.y + 0.1, 0), PEA, Vector3(0, 0, i * 14 - 20))
		for side: float in [-1.0, 1.0]:
			_block(stem, Vector3(0.03, 0.14, 0.03), Vector3(side * 0.05, 0.18, 0), SHEET, Vector3(0, 0, side * -35))
	var quade: NpcFigure = NpcFigure.make("quade")
	quade.name = "Quade"
	quade.position = ClaimPatch.ground(QUADE_AT)
	quade.rotation.y = ClaimPatch.yaw_for(FACE_VIEW_DEG)
	_down.add_child(quade)
	_people["quade"] = quade


func _table_at(group: Node3D, node_name: String, at: Vector2) -> void:
	var piece: Node3D = _piece(group, node_name, at, FACE_VIEW_DEG)
	_prop(piece, "cute_fill_picnic_table", TABLE_SIZE, TunnelLook.TIMBER)
	_solid(group, piece, TABLE_SIZE)


## A small hut with its door to the view: HUT_SIZE is its walls, and only the roof and step reach out.
static func _hut(hut: Node3D, stripe: Color) -> void:
	var front: float = -HUT_SIZE.z * 0.5
	_block(hut, HUT_SIZE, Vector3(0, HUT_SIZE.y * 0.5, 0), SHEET)
	for side: float in [-1.0, 1.0]:
		_block(hut, Vector3(1.4, 0.12, HUT_SIZE.z + 0.3), Vector3(side * 0.6, HUT_SIZE.y + 0.28, 0), stripe, Vector3(0, 0, side * -26))
	_block(hut, Vector3(1.1, 0.4, HUT_SIZE.z - 0.1), Vector3(0, HUT_SIZE.y + 0.15, 0), SHEET)
	_block(hut, Vector3(0.75, 1.45, 0.06), Vector3(-0.4, 0.75, front - 0.02), stripe).name = "Door"
	_block(hut, Vector3(0.95, 0.1, 0.4), Vector3(-0.4, 0.05, front - 0.2), TunnelLook.TIMBER)
	var window: MeshInstance3D = TunnelLook.part(TunnelLook.box(Vector3(0.5, 0.45, 0.05)), Vector3(0.55, 1.15, front - 0.02), TunnelLook.glow_mat(LAMP_GLOW, 0.8))
	window.name = "Window"
	hut.add_child(window)


static func _flags(piece: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		_block(piece, Vector3(0.1, 2.2, 0.1), Vector3(side * 1.5, 1.1, 0), TunnelLook.TIMBER)
	_block(piece, Vector3(3.0, 0.03, 0.03), Vector3(0, 2.1, 0), TunnelLook.HOSE)
	for i: int in 7:
		_block(piece, Vector3(0.24, 0.24, 0.03), Vector3(i * 0.4 - 1.2, 1.98, 0), STRIPES[i % 3], Vector3(0, 0, 45))


## The lamp from over the ring's front door, still lit.
static func _lamp(piece: Node3D) -> void:
	_block(piece, Vector3(0.14, 2.3, 0.14), Vector3(0, 1.15, 0), TunnelLook.TIMBER)
	_block(piece, Vector3(0.5, 0.1, 0.5), Vector3(0, 2.32, 0), HATCH_DARK)
	var light: MeshInstance3D = TunnelLook.part(TunnelLook.box(Vector3(0.34, 0.42, 0.34)), Vector3(0, 2.58, 0), TunnelLook.glow_mat(LAMP_GLOW, 2.0))
	light.name = "Light"
	piece.add_child(light)
	_block(piece, Vector3(0.46, 0.08, 0.46), Vector3(0, 2.83, 0), HATCH_DARK)
	_block(piece, Vector3(0.9, 0.26, 0.05), Vector3(0, 1.5, -0.1), HATCH_DARK)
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


## A cute-look prop in metres, or a plain box in the classic look and when it is missing.
static func _prop(parent: Node3D, file: String, size: Vector3, tint: Color) -> void:
	var path: String = "res://assets/voxels_cute/" + file + ".glb"
	if CuteLook.enabled() and ResourceLoader.exists(path):
		parent.add_child((load(path) as PackedScene).instantiate())
		return
	_block(parent, size, Vector3(0, size.y * 0.5, 0), tint)


static func _block(parent: Node3D, size: Vector3, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(tint), turn_deg)
	parent.add_child(part)
	return part


## One striped bedsheet, `width` wide and `drop` long, hung or laid flat.
static func _sheet(parent: Node3D, width: float, drop: float, stripe: Color, at: Vector3, turn_deg: Vector3) -> void:
	var sheet := Node3D.new()
	sheet.name = "Bedsheet"
	sheet.position = at
	sheet.rotation_degrees = turn_deg
	parent.add_child(sheet)
	const BANDS: int = 7
	for i: int in BANDS:
		_block(sheet, Vector3(width / BANDS, drop, 0.04), Vector3((i + 0.5) * width / BANDS - width * 0.5, 0, 0), stripe if i % 2 == 0 else SHEET)


## A dark doorway with the hatch swung to one side, so the pod is a home and not a parcel.
func _dress_pod(pod: Node3D) -> void:
	_block(pod, Vector3(1.0, 1.7, 0.06), Vector3(0, 0.95, -1.27), HATCH_DARK).name = "Hatchway"
	_hatch = _block(pod, Vector3(1.0, 1.7, 0.08), Vector3.ZERO, SHEET)
	_hatch.name = "Hatch"
	_block(pod, Vector3(1.2, 0.1, 0.6), Vector3(0, 0.05, -1.55), TunnelLook.TIMBER).name = "Step"
	for i: int in 4:  # Ends of sheet still tied to the roof.
		var way: float = TAU * (i + 0.5) / 4.0
		_block(pod, Vector3(0.75, 0.05, 0.34), Vector3(cos(way) * 0.86, 2.4, sin(way) * 0.86), STRIPES[i % 3] if i % 2 == 0 else SHEET, Vector3(0, rad_to_deg(-way), -52))


func _fallen_sheets() -> void:
	var heap: Node3D = _piece(_before, "FallenSheets", LINE_AT, FACE_VIEW_DEG)
	for i: int in 3:
		_sheet(heap, 2.0, 1.7, STRIPES[i], Vector3(i * 1.25 - 1.25, 0.08 + i * 0.05, (i % 2) * 0.5), Vector3(-88 + i * 2, i * 24 - 20, 0))


func _washing_line() -> void:
	var line: Node3D = _piece(_after, "WashingLine", LINE_AT, FACE_VIEW_DEG)
	for side: float in [-1.0, 1.0]:
		_block(line, Vector3(0.12, 2.1, 0.12), Vector3(side * 2.6, 1.05, 0), TunnelLook.TIMBER)
	_block(line, Vector3(5.2, 0.03, 0.03), Vector3(0, 2.0, 0), TunnelLook.HOSE)
	for i: int in 3:
		_sheet(line, 1.4, 1.2, STRIPES[i], Vector3(i * 1.65 - 1.65, 1.38, 0), Vector3(4 - i * 4, 0, 0))


## One pea, one leaf up, and a stick with ambitions.
static func _gerald(planter: Node3D) -> void:
	var pea := Node3D.new()
	pea.name = "Gerald"
	pea.position = Vector3(0, PLANTER_SIZE.y - 0.05, 0)
	planter.add_child(pea)
	_block(pea, Vector3(0.05, 0.75, 0.05), Vector3(0.1, 0.37, 0), TunnelLook.TIMBER_LIGHT)
	_block(pea, Vector3(0.05, 0.4, 0.05), Vector3(0, 0.2, 0), PEA)
	_block(pea, Vector3(0.24, 0.05, 0.15), Vector3(-0.13, 0.3, 0), PEA, Vector3(0, 0, -20))
	_block(pea, Vector3(0.2, 0.05, 0.13), Vector3(0.12, 0.41, 0), PEA, Vector3(0, 0, 24))
	var tag: Label3D = ClaimPatch.label("GERALD", 28, 0.0045)
	tag.name = "GeraldTag"
	tag.position = Vector3(0, PLANTER_SIZE.y * 0.55, -PLANTER_SIZE.z * 0.5 - 0.03)
	tag.rotation.y = PI  # The planter's front looks along -Z; a Label3D reads from +Z.
	planter.add_child(tag)


func _ready() -> void:
	GameState.groundfall_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	# The huts go up overnight, when nothing in the state changes. A guest's groundfall_changed says so too.
	GameClock.day_started.connect(refresh.unbind(1))
	add_child(RingLight.new())
	refresh()


func refresh() -> void:
	var stage: String = GameState.groundfall_stage
	_called.visible = stage != ""
	_before.visible = stage != "" and stage != "landed"
	_after.visible = stage == "landed"
	_label.text = GroundfallCase.line("map_label_camp" if stage == "landed" else "map_label")
	# Half shut with Tamsin on the step, until the card is signed.
	var turn: float = deg_to_rad(HATCH_OPEN_DEG if stage == "landed" else HATCH_AJAR_DEG)
	_hatch.position = Vector3(0.5 - cos(turn) * 0.5, 0.95, -1.27 - sin(turn) * 0.5)
	_hatch.rotation.y = -turn
	_people["tamsin"].position = ClaimPatch.ground(stand_at("tamsin") if stage == "landed" else PEEK_AT)
	_radio_label.visible = GameState.ring_stage != ""
	_table.visible = GameState.vote_stage != ""
	var standing: int = VoteCase.huts(GameState)
	for i: int in _huts.size():
		_huts[i].visible = i < standing
	_stay.visible = GameState.vote_choice == VoteCase.STAY
	_down.visible = GameState.vote_choice == VoteCase.DOWN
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
		_radio_label.text = VoteCase.line("radio_pass") if RingLight.share_now() >= 0.0 else RingCase.line("map_label")
	for id: String in _people:
		if look:
			_look_at[id] = ClaimPatch.nearest_player(stand_at(id))
		ClaimPatch.turn_to(_people[id], _look_at.get(id), delta)
