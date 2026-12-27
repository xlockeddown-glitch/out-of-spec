class_name OnBehalfProps
extends Node3D
## What On Behalf Of (OnBehalfCase) adds to the colony's three wonky things (WonkyColony): a card on
## each that is still out of order, how each behaves once it is right, and Dot Plimsoll at the airlock.
##
## Scenery like the rest: no bodies, nothing saved or sent, worked out alike by host and guest.
## Colours, sizes and speeds are [PLACEHOLDER].

const PAPER := Color("#fff1d3")
const INK := Color("#3a2c26")
const TIN := Color("#c4553b")
const FLAG := Color("#e0a526")
const SUIT := Color("#8a7f5c")
const CARD_SIZE := Vector3(1.05, 0.56, 0.03)
## Where each card hangs, before the thing it is on: how far towards the view, and how high.
const CARDS: Dictionary[String, Vector2] = { "rover": Vector2(1.15, 0.75), "scale": Vector2(0.5, 1.0), "door": Vector2(1.0, 1.15) }
## The rover's straight line, inside the ring it used to drive, and how often it goes up and back.
const LINE_DEG: float = 45.0
const LAPS_PER_DAY: float = 60.0
## The parts of the door's model that slide now: its leaf and what hangs on it, not the frame's straps.
const LEAF: Array[String] = ["panel", "handle", "sun", "thermometer", "rollers"]
## What a thing says once it is right: how big (metres per pixel), and where. The scale's two lines are
## smaller than its one wrong one, and the door's hang on the sign over the opening, under the prompt.
const MARKS: Dictionary[String, Array] = { "scale": [0.0045, Vector3(0, 2.05, 0)], "door": [0.005, Vector3(0, 2.32, -0.42)] }
const FLAG_HZ: float = 0.9
const FLAG_SWING: float = 0.5

var dot := WonkyColony.Look.new("dot", Vector3(1.4, 1.9, 1.2))
var body := WalkerModel.new()
var flag := Node3D.new()
var cards: Dictionary[String, Node3D] = {}
var _colony: WonkyColony
var _leaf: Dictionary[Node3D, Vector3] = {}  # What slides, and where it rests.
var _marks: Dictionary[String, Array] = {}  # As WonkyColony made them.
var _open_m: float = 0.0
var _near: bool = false
var _look_left_s: float = 0.0
var _flag_s: float = 0.0


func join(colony: WonkyColony) -> void:
	name = "OnBehalf"
	_colony = colony
	colony.add_child(self)
	dot.name = "Dot"
	add_child(dot)
	dot.add_child(body)
	body.set_suit(SUIT)
	_box(body._figure, Vector3(0.0, 1.02, -0.42), Vector3(0.34, 0.16, 0.24), TIN)
	_box(body._figure, Vector3(0.0, 1.115, -0.42), Vector3(0.37, 0.04, 0.27), PAPER)
	for id: String in CARDS:
		cards[id] = _card(id)
	for part: String in LEAF:
		for found: Node in colony.props["door"].find_children(part, "MeshInstance3D", true, false):
			_leaf[found as Node3D] = (found as Node3D).position
	for id: String in MARKS:
		var mark: Label3D = colony.props[id].get_node(^"Mark")
		_marks[id] = [mark.pixel_size, mark.position]
	flag.name = "Flag"
	flag.position = Vector3(0.42, 0.36, 0.36)
	colony.props["rover"].add_child(flag)
	_box(flag, Vector3(0, 0.55, 0), Vector3(0.04, 1.1, 0.04), INK)
	_box(flag, Vector3(0, 0.95, 0.24), Vector3(0.03, 0.28, 0.44), FLAG)


static func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.9
	mesh.material = paint
	part.mesh = mesh
	part.position = at
	parent.add_child(part)


func _card(id: String) -> Node3D:
	var card := Node3D.new()
	card.name = "Card" + id.capitalize()
	var to_view := Vector2.from_angle(deg_to_rad(45.0))
	var at: Vector2 = OnBehalfCase.spot(GameState, id) + to_view * CARDS[id].x
	if id == "rover":
		at += WonkyColony.rover_pose(0.0, true).at - WonkyColony.ROVER_AT
	card.position = ClaimPatch.ground(at) + Vector3.UP * CARDS[id].y
	card.rotation.y = atan2(to_view.x, to_view.y)
	add_child(card)
	_box(card, Vector3.ZERO, CARD_SIZE, PAPER)
	var words: Label3D = ClaimPatch.label(OnBehalfCase.line(GameState, "card"), 40, 0.0025)
	words.name = "Words"
	words.position.z = CARD_SIZE.z * 0.5 + 0.01
	words.modulate = INK
	words.outline_size = 0
	card.add_child(words)
	return card


## After WonkyColony.refresh(), which shows or hides the three.
func refresh() -> void:
	var shown: bool = OnBehalfCase.props_shown(GameState)
	for id: String in cards:
		var done: bool = OnBehalfCase.stop_done(GameState, id)
		var prop: WonkyColony.Look = _colony.props[id]
		cards[id].visible = shown and not done
		prop.verb = OnBehalfCase.line(GameState, "verb_work") if shown and not done else ""
		var mark: Label3D = prop.get_node_or_null(^"Mark")
		if mark != null:
			mark.text = prop.said("mark")
			mark.visible = not shown or done
			var how: Array = (MARKS if shown else _marks)[id]
			mark.pixel_size = how[0]
			mark.position = how[1]
	flag.visible = shown and OnBehalfCase.stop_done(GameState, "rover")
	dot.show_it(OnBehalfCase.is_here(GameState, GameClock.get_day_index()))
	if dot.visible:
		dot.hint = OnBehalfCase.line(GameState, "who")
		dot.verb = OnBehalfCase.line(GameState, "verb_talk")
		body.set_name_tag(dot.hint)
		var at: Vector2 = CollapseCase.spot(GameState)
		dot.position = Vector3(at.x, Terrain.height(at, GameState.dug), at.y)
	set_process(shown)
	if not _colony.is_processing():  # Shut, however the wonky days left it.
		for part: Node3D in _leaf:
			part.position = _leaf[part]
		for i: int in _colony._leaf.size():
			_colony._leaf[i].position = _colony._leaf_rest[i]
	if shown:
		_move(0.0)


## How far along its line the rover is, from -1 to 1. It drives up and straight back.
static func rover_along(days: float) -> float:
	return sin(TAU * fposmod(days * LAPS_PER_DAY, 1.0))


func _process(delta: float) -> void:
	_move(delta)


func _move(delta: float) -> void:
	var still: bool = GameSettings.reduced_effects()
	var pose: Dictionary = WonkyColony.rover_pose(0.0, true)
	if flag.visible:
		var ahead := Vector2.from_angle(deg_to_rad(LINE_DEG))
		pose = { "at": WonkyColony.ROVER_AT + ahead * WonkyColony.ROVER_RING_M * (0.0 if still else rover_along(GameClock.elapsed_days)), "yaw": atan2(-ahead.x, -ahead.y) }
		_flag_s += delta
		flag.rotation.y = 0.0 if still else sin(TAU * FLAG_HZ * _flag_s) * FLAG_SWING
	var rover: Node3D = _colony.props["rover"]
	rover.position = ClaimPatch.ground(pose.at)
	rover.rotation.y = pose.yaw
	_look_left_s -= delta
	if _look_left_s <= 0.0:
		_look_left_s = WonkyColony.LOOK_EVERY_S
		_near = OnBehalfCase.stop_done(GameState, "door") and WonkyColony._anyone_near(WonkyColony.DOOR_AT, WonkyColony.DOOR_NEAR_M)
	# The other way from before: the corridor's side.
	_open_m = 0.0 if still else move_toward(_open_m, WonkyColony.LEAF_M if _near else 0.0, WonkyColony.DOOR_MPS * delta)
	for part: Node3D in _leaf:
		part.position = _leaf[part] - Vector3(_open_m, 0, 0) / WonkyColony.DOOR_VOXEL_M
	if dot.visible and not still:
		ClaimPatch.turn_to(dot, ClaimPatch.nearest_player(Vector2(dot.position.x, dot.position.z)), delta)
