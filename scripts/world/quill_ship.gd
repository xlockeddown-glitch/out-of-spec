class_name QuillShip
extends Node3D
## The Quills' ship, where the colony's published position says the colony is: 40 m due east of
## the datum (SecondCase.LANDING). The ground under it is kept clear in every save; the ship and
## its crew show once "Wrong Address" is asked for. One landing leg is bent and stays bent.
## Sizes and tints are [PLACEHOLDER].

## Half the ground kept clear, east-west and north-south.
const FOOTPRINT := Vector2(6.0, 5.0)
const FACE_VIEW_DEG: float = 135.0  # south-east, where the farm camera looks from
const SHIP_SIZE := Vector3(4.4, 3.6, 4.0)
const SHIP_VOXEL_M: float = 0.1
## The bent leg lets that side down: the hull leans this much [PLACEHOLDER].
const LEAN_DEG: float = 6.0
const CREW_SIZES := {
	"ondine": Vector3(0.8, 2.2, 0.7),
	"pim": Vector3(0.7, 1.35, 0.7),
	"ballast": Vector3(1.1, 1.2, 1.1),
}
## The breakfast table between Ondine and Ballast. [PLACEHOLDER]
const TABLE_AT := Vector2(-1.3, 4.1)
const TABLE_SIZE := Vector3(2.2, 0.62, 0.9)
const TAG_OVER_M: float = 0.35  ## Pim's and Ballast's names, over their heads. [PLACEHOLDER]
const HULL := Color("#f1e3c4")
const HULL_SHADE := Color("#cdb891")
const SAGE := Color("#8fa77a")
const GLASS := Color("#35506e")
const STEEL := Color("#8d8f99")
const COAT := Color("#2f3d6b")
const SKIN := Color("#b9773f")
const HAIR := Color("#4a2e22")
const SHIRT := Color("#5f8fb5")
const BIB := Color("#e6c44f")
const BRASS := Color("#c9a13c")
const EYE := Color("#bfe6ff")
const DARK := Color("#20242e")
const ROSE := Color("#c98478")
const PAPER := Color("#fbf4df")
const DOME := Color("#bfe3f2")
const SETTLE_FRAMES: int = 5

var ondine: NpcFigure
var _ondine_piece: Node3D
var _look_left_s: float = 0.0
var _look_at: Variant = null
var _crew: Array[Dictionary] = []  # The modelled bodies of Pim and Ballast: { upper, head, hip }.
var _time: float = 0.0
var _away: Node3D
var _pim: Node3D
var _table: Node3D  # Breakfast, out in the morning sun once the clock is right (slice 1235).
var _sign: Label3D
var _site: Node3D  # Shown once the quest is asked for.
var _settling: int = SETTLE_FRAMES
var _waiting: Array[StaticBody3D] = []
var _solids: Array[StaticBody3D] = []


## Why nothing is dug or built here: the ship's ground, or round the Zero Stone (slice 473).
static func dig_refusal(cell: Vector2i = Vector2i.MAX) -> String:
	if cell != Vector2i.MAX and on_stone(cell):
		return SomewhereCase.line("stone_dig_refusal")
	return SecondCase.line("dig_refusal")


static func footprint() -> Rect2:
	return LandmarkDressing.footprint(SecondCase.LANDING, FOOTPRINT)


## The ship's ground and the Zero Stone's, both the Quills'.
static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"QuillShip": footprint(), "ZeroStone": SomewhereCase.stone_footprint()}


static func covers(at: Vector2, grow: float = 0.0) -> bool:
	return footprint().grow(grow).has_point(at) or SomewhereCase.stone_footprint().grow(grow).has_point(at)


static func on_ship(cell: Vector2i) -> bool:
	return _cell_in(cell, footprint())


static func on_stone(cell: Vector2i) -> bool:
	return _cell_in(cell, SomewhereCase.stone_footprint())


static func on_footprint(cell: Vector2i) -> bool:
	return on_ship(cell) or on_stone(cell)


static func _cell_in(cell: Vector2i, ground: Rect2) -> bool:
	return Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M).intersects(ground)


## The whole site, with its solids on (LayoutSweep reads it so). In the tree it shows only once
## the farm's quest is asked for.
static func build() -> QuillShip:
	var root := QuillShip.new()
	root.name = "QuillShip"
	root._site = Node3D.new()
	root._site.name = "Landed"
	root.add_child(root._site)
	var ship: Node3D = _piece(root._site, "Ship", SecondCase.LANDING, FACE_VIEW_DEG)
	if _model(ship, "quill_ship", SHIP_VOXEL_M) == null:
		_plain_ship(ship)
	root._solid(ship, SHIP_SIZE)
	for who: String in SecondCase.CREW:
		var figure: Node3D = _piece(root._site, who.capitalize(), SecondCase.spot(who), FACE_VIEW_DEG)
		if who == SecondCase.NPC:
			# The captain is a full character: her name, her mood and her turn to whoever comes by.
			root.ondine = NpcFigure.make(who)
			root.ondine.name = "Figure"
			figure.add_child(root.ondine)
			root._ondine_piece = figure
		else:
			if CastArt.has(who):
				root._dress(figure, who)
			else:
				_plain_crew(figure, who)
			var tag: NameTag = NameTag.make(who.capitalize())
			tag.yields = true
			tag.position.y = CREW_SIZES[who].y + TAG_OVER_M
			figure.add_child(tag)
		var size: Vector3 = CREW_SIZES[who]
		CuteLook.add_blob_shadow(figure, Vector2(size.x, size.z) * 0.75)
		root._solid(figure, CREW_SIZES[who] * Vector3(0.7, 1.0, 0.7))
	root._pim = root._site.get_node("Pim")
	root._away = _piece(root._site, "GoneHiding", SecondCase.spot(BreakfastCase.KEEPER), FACE_VIEW_DEG)
	root._away.hide()
	MaybeYardProps.drum(root._away, Vector3.UP * 0.55, 0.065, 1.1, BRASS)
	MaybeYardProps.box(root._away, Vector3.UP * 1.1, Vector3(1.6, 0.53, 0.1), PAPER)
	MaybeYardProps.words(root._away, GalleryQuests.line("board"), Vector3(0, 1.1, -0.06), COAT, 0.0023, Vector3(0, 180, 0))
	root._table = _piece(root._site, "Breakfast", SecondCase.LANDING + TABLE_AT, 180.0)
	_lay_table(root._table)
	root._solid(root._table, TABLE_SIZE)
	root._sign = TunnelLook.label(SecondCase.line("map_label"), ClaimPatch.ground(SecondCase.LANDING) + Vector3.UP * 5.6, HULL)
	root._site.add_child(root._sign)
	return root


## A laid table: three plates of egg, a stack of toast and a pot of tea.
static func _lay_table(table: Node3D) -> void:
	var top := TABLE_SIZE.y
	MaybeYardProps.box(table, Vector3(0, top - 0.05, 0), Vector3(TABLE_SIZE.x, 0.1, TABLE_SIZE.z), BRASS)
	MaybeYardProps.box(table, Vector3(0, top + 0.01, 0), Vector3(TABLE_SIZE.x - 0.4, 0.03, TABLE_SIZE.z + 0.04), PAPER)
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.3, 0.3]:
			MaybeYardProps.drum(table, Vector3(x, top / 2 - 0.05, z), 0.06, top - 0.1, HAIR)
	for i: int in 3:
		var at := Vector3(-0.7 + i * 0.66, top + 0.05, -0.18)
		MaybeYardProps.drum(table, at, 0.22, 0.04, [SAGE, ROSE, DOME][i])
		MaybeYardProps.ball(table, at + Vector3(0.03, 0.03, 0), Vector3(0.28, 0.06, 0.25), PAPER)
		MaybeYardProps.ball(table, at + Vector3(0.03, 0.06, 0), Vector3(0.13, 0.08, 0.13), BIB)
		MaybeYardProps.drum(table, at + Vector3(0.33, 0.07, 0.04), 0.07, 0.15, COAT)
	MaybeYardProps.box(table, Vector3(-0.45, top + 0.07, 0.22), Vector3(0.28, 0.1, 0.26), SKIN)
	MaybeYardProps.box(table, Vector3(-0.45, top + 0.16, 0.22), Vector3(0.26, 0.06, 0.24), HULL, Vector3(0, 18, 0))
	MaybeYardProps.ball(table, Vector3(0.35, top + 0.17, 0.22), Vector3(0.36, 0.32, 0.32), SHIRT)
	MaybeYardProps.ball(table, Vector3(0.35, top + 0.35, 0.22), Vector3(0.1, 0.09, 0.1), BRASS)


## The rounded model, or null if its file is missing: the caller then builds plain shapes.
static func _model(piece: Node3D, file: String, voxel_m: float) -> Node3D:
	var path: String = "res://assets/voxels_cute/" + file + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	var instance: Node3D = scene.instantiate() as Node3D if scene != null else null
	if instance == null:
		return null
	instance.name = "Model"
	instance.scale = Vector3.ONE * voxel_m
	for node: Node in instance.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).visibility_range_end = LandmarkDressing.RANGE_M
	piece.add_child(instance)
	return instance


static func _piece(parent: Node3D, node_name: String, at: Vector2, bearing: float) -> Node3D:
	var piece := Node3D.new()
	piece.name = node_name
	piece.position = ClaimPatch.ground(at)
	piece.rotation.y = ClaimPatch.yaw_for(bearing)
	parent.add_child(piece)
	return piece


func _solid(piece: Node3D, size: Vector3) -> void:
	var body: StaticBody3D = ClaimPatch.solid(piece, size)
	body.collision_layer = 0  # refresh() asks for it and _physics_process() turns it on.
	_solids.append(body)


static func _block(parent: Node3D, size: Vector3, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(tint), turn_deg)
	parent.add_child(part)
	return part


static func _round(parent: Node3D, radius: float, height: float, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(TunnelLook.cylinder(radius, height), at, TunnelLook.flat_mat(tint), turn_deg)
	parent.add_child(part)
	return part


## Plain shapes: a pod on three legs, the front-left one bent, so the pod leans that way.
static func _plain_ship(ship: Node3D) -> void:
	var fallback := Node3D.new()
	fallback.name = "Fallback"
	ship.add_child(fallback)
	var pod := Node3D.new()
	pod.name = "Pod"
	pod.position = Vector3(0, 1.5, 0)
	pod.rotation_degrees = Vector3(-LEAN_DEG * 0.6, 0, LEAN_DEG)
	fallback.add_child(pod)
	_block(pod, Vector3(4.0, 1.5, 3.4), Vector3(0, 0.75, 0), HULL)
	_block(pod, Vector3(3.2, 0.5, 2.8), Vector3(0, -0.2, 0), HULL_SHADE)
	_block(pod, Vector3(2.6, 0.9, 2.2), Vector3(0, 1.9, 0), HULL)
	_block(pod, Vector3(2.0, 1.0, 0.5), Vector3(0, 1.35, -1.6), GLASS)
	_block(pod, Vector3(0.3, 1.5, 1.4), Vector3(0, 2.6, 1.2), SAGE)
	_block(pod, Vector3(0.9, 0.9, 0.5), Vector3(-2.0, 0.6, 0.6), SAGE)
	_block(pod, Vector3(0.9, 0.9, 0.5), Vector3(2.0, 0.6, 0.6), SAGE)
	_round(pod, 0.08, 0.9, Vector3(0.6, 2.8, -0.4), STEEL)
	_block(pod, Vector3(0.3, 0.3, 0.3), Vector3(0.6, 3.3, -0.4), EYE)
	# A stepped glass dome, a sage belt, a brass window in the door and two flat patches.
	_block(pod, Vector3(1.5, 0.5, 1.5), Vector3(0, 2.6, -0.2), DOME)
	_block(pod, Vector3(1.0, 0.3, 1.0), Vector3(0, 3.0, -0.2), DOME)
	_block(pod, Vector3(4.1, 0.22, 3.5), Vector3(0, 0.3, 0), SAGE)
	_block(pod, Vector3(0.7, 0.5, 0.08), Vector3(0, 1.5, -1.86), BRASS)
	_block(pod, Vector3(0.7, 0.7, 0.06), Vector3(-1.3, 1.0, -1.72), ROSE)
	_block(pod, Vector3(0.06, 0.6, 0.6), Vector3(2.02, 1.05, -0.8), COAT)
	# Two straight legs and the bent one: its knee has folded outwards.
	for at: Vector3 in [Vector3(1.5, 0, -1.0), Vector3(0, 0, 1.4)]:
		_round(fallback, 0.14, 1.5, at + Vector3(0, 0.8, 0), STEEL)
		_round(fallback, 0.5, 0.14, at + Vector3(0, 0.07, 0), STEEL)
	var bent := Node3D.new()
	bent.name = "BentLeg"
	bent.position = Vector3(-1.5, 0, -1.0)
	fallback.add_child(bent)
	_round(bent, 0.14, 0.9, Vector3(-0.3, 0.95, 0), STEEL, Vector3(0, 0, -38))
	_round(bent, 0.14, 0.8, Vector3(-0.35, 0.4, 0), STEEL, Vector3(0, 0, 36))
	_round(bent, 0.5, 0.14, Vector3(-0.1, 0.07, 0), STEEL, Vector3(0, 0, 8))
	# The knee is wrapped: a rose block with a pale band, so the bend reads from the path.
	_block(bent, Vector3(0.42, 0.42, 0.42), Vector3(-0.58, 0.7, 0), ROSE)
	_block(bent, Vector3(0.46, 0.12, 0.46), Vector3(-0.58, 0.7, 0), PAPER)


## Pim's or Ballast's modelled body, on the joints CastArt asks for.
func _dress(figure: Node3D, who: String) -> void:
	var body: Node3D = _joint(figure, "Body")
	var upper: Node3D = _joint(body, "Upper")
	var head: Node3D = _joint(upper, "Head")
	var arms: Array[Node3D] = []
	var legs: Array[Node3D] = []
	var hip: float = CastArt.build(who, body, upper, head, arms, legs)
	for node: Node in body.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).visibility_range_end = LandmarkDressing.RANGE_M
	_crew.append({"upper": upper, "head": head, "hip": hip})


static func _joint(parent: Node3D, joint_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = joint_name
	parent.add_child(node)
	return node


## Breathing and blinking, as NpcFigure does it; each a little out of step with the other.
func _live(delta: float) -> void:
	_time += delta
	for i: int in _crew.size():
		var at: float = _time + i * 1.7
		var lift: float = 0.0 if GameSettings.reduced_effects() else 0.012 * sin(at * 2.4)
		_crew[i].upper.position.y = _crew[i].hip + lift
		CastArt.blink(_crew[i].head, at)


## Plain shapes for a missing model: a small boy in a yellow bib, a round robot.
static func _plain_crew(figure: Node3D, who: String) -> void:
	var fallback := Node3D.new()
	fallback.name = "Fallback"
	figure.add_child(fallback)
	if who == "ballast":
		_block(fallback, Vector3(1.0, 0.95, 1.0), Vector3(0, 0.65, 0), HULL)
		_block(fallback, Vector3(0.8, 0.2, 0.8), Vector3(0, 1.2, 0), SAGE)
		_block(fallback, Vector3(0.7, 0.36, 0.1), Vector3(0, 0.82, -0.5), DARK)
		for x: float in [-0.17, 0.17]:
			_block(fallback, Vector3(0.12, 0.14, 0.06), Vector3(x, 0.83, -0.55), EYE)
			_block(fallback, Vector3(0.22, 0.26, 0.22), Vector3(x * 1.5, 0.42, -0.56), BRASS)
			_block(fallback, Vector3(0.3, 0.18, 0.4), Vector3(x * 1.8, 0.09, -0.05), DARK)
			_block(fallback, Vector3(0.16, 0.4, 0.22), Vector3(x * 3.5, 0.62, 0), HULL_SHADE)
		_block(fallback, Vector3(0.22, 0.26, 0.22), Vector3(0, 0.42, -0.56), BRASS)
		_block(fallback, Vector3(1.04, 0.1, 1.04), Vector3(0, 0.6, 0), HAIR)
		_block(fallback, Vector3(0.2, 0.14, 0.2), Vector3(0, 1.37, 0), BRASS)
		_block(fallback, Vector3(0.12, 0.12, 0.12), Vector3(0, 1.5, 0), EYE)
		return
	const TALL: float = 0.68
	_block(fallback, Vector3(0.5, 0.75 * TALL, 0.34), Vector3(0, 0.4 * TALL, 0), BIB)
	_block(fallback, Vector3(0.66, 0.75 * TALL, 0.42), Vector3(0, 1.05 * TALL, 0), SHIRT)
	_block(fallback, Vector3(0.44, 0.34, 0.06), Vector3(0, 0.82, -0.22), BIB)
	# His map, held out in front: a pale sheet with one bold line and a cross.
	_block(fallback, Vector3(0.5, 0.04, 0.38), Vector3(-0.1, 0.78, -0.45), PAPER, Vector3(-30, 0, 0))
	_block(fallback, Vector3(0.3, 0.05, 0.06), Vector3(-0.14, 0.8, -0.45), DARK, Vector3(-30, 25, 0))
	_block(fallback, Vector3(0.09, 0.05, 0.09), Vector3(0.06, 0.84, -0.54), ROSE, Vector3(-30, 0, 0))
	for x: float in [-0.4, 0.4]:
		_block(fallback, Vector3(0.14, 0.4, 0.16), Vector3(x, 0.74, -0.08), SHIRT, Vector3(-35, 0, 0))
	const HEAD_Y: float = 1.42 * TALL + 0.26
	_block(fallback, Vector3(0.56, 0.52, 0.52), Vector3(0, HEAD_Y, 0), SKIN)
	_block(fallback, Vector3(0.62, 0.24, 0.58), Vector3(0, HEAD_Y + 0.3, 0.02), HAIR)
	for x: float in [-0.13, 0.13]:
		_block(fallback, Vector3(0.07, 0.09, 0.04), Vector3(x, HEAD_Y + 0.02, -0.27), DARK)
	# Curls: a taller mop in two steps.
	_block(fallback, Vector3(0.7, 0.2, 0.64), Vector3(0, HEAD_Y + 0.42, 0.04), HAIR)
	_block(fallback, Vector3(0.46, 0.14, 0.42), Vector3(0.04, HEAD_Y + 0.58, 0.06), HAIR)


func _ready() -> void:
	GameState.npc_moods_changed.connect(_mood)
	_mood()
	GameState.second_changed.connect(refresh)
	GameState.breakfast_changed.connect(refresh)
	GameState.side_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	refresh()


func _mood() -> void:
	ondine.set_mood(NpcTalk.mood_of(SecondCase.NPC))


func _process(delta: float) -> void:
	if not _site.visible:
		return
	if _away.visible != GalleryQuests.pim_in_gallery(GameState) or _table.visible != BreakfastCase.served(GameState):
		refresh()
	_live(delta)
	_look_left_s -= delta
	if _look_left_s <= 0.0:
		if GameState.breakfast_stage == "told":
			_show_time()
		_look_left_s = ClaimPatch.LOOK_EVERY_S
		_look_at = ClaimPatch.nearest_player(SecondCase.spot(SecondCase.NPC))
	ClaimPatch.turn_to(_ondine_piece, _look_at, delta)


func _show_time() -> void:
	var ship := SecondCase.line("map_label")
	_sign.text = BreakfastCase.line("sign") % [ship, GameClock.format_now().right(5)] if GameState.breakfast_stage == "told" else ship


func refresh() -> void:
	_show_time()
	_site.visible = SecondCase.open(GameState)
	_away.visible = GalleryQuests.pim_in_gallery(GameState)
	_pim.visible = not _away.visible
	_table.visible = BreakfastCase.served(GameState)
	_waiting.clear()
	for body: StaticBody3D in _solids:
		if not _site.visible or not body.get_parent().visible:
			body.collision_layer = 0
		elif body.collision_layer == 0:
			_waiting.append(body)
	set_physics_process(_settling > 0 or not _waiting.is_empty())


## A solid turns on once no rover or player is inside it, so the ship can't land on anyone.
func _physics_process(_delta: float) -> void:
	if _settling > 0:
		_settling -= 1
		return
	for body: StaticBody3D in _waiting.duplicate():
		if is_clear(body):
			body.collision_layer = 1
			_waiting.erase(body)
	set_physics_process(not _waiting.is_empty())


static func is_clear(body: StaticBody3D) -> bool:
	var shape: CollisionShape3D = body.get_child(0)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape.shape
	ask.transform = shape.global_transform
	ask.exclude = [body.get_rid()]
	for hit: Dictionary in body.get_world_3d().direct_space_state.intersect_shape(ask):
		if not hit["collider"] is StaticBody3D:
			return false
	return true
