class_name WonkyColony
extends Node3D
## The collapse on the farm map (CollapseCase): three things of the colony's that have gone wonky, and
## the walk-in at the airlock. Each can be looked at with E on foot or with a click.
##
## All of it is scenery: no bodies, so nobody can be stuck on it, and nothing of it is saved or sent.
## Host and guest work it out alike, from the shared state and the clock. The three props stand on
## plazas, where nobody builds or digs. Places, sizes and speeds are [PLACEHOLDER].

## The rover's circle, on the free half of Market Square. It turns left.
const ROVER_AT := Vector2(-14.0, 92.0)
const ROVER_RING_M: float = 1.3
const ROVER_HALF_M: float = 0.96
const TURNS_PER_DAY: float = 90.0
## Station Square and the Works Yard, off their roads, lamps and signs, and 3 m from anyone's stop.
const SCALE_AT := Vector2(3.5, 37.0)
const SCALE_SIZE := Vector3(0.8, 1.6, 0.6)
const DOOR_AT := Vector2(1.0, -40.5)
const DOOR_SIZE := Vector3(1.96, 2.24, 1.68)
const DOOR_VOXEL_M: float = 0.07
## The parts of the door's model that slide, how far, and who sets it off.
const LEAF: Array[String] = ["panel", "braces", "handle", "straps", "sun", "rollers", "thermometer"]
const LEAF_M: float = 1.1
const DOOR_NEAR_M: float = 3.5
const DOOR_MPS: float = 1.2
const LOOK_EVERY_S: float = 0.25
## Roz's rover without what makes it hers: the colony's plain one.
const NOT_OURS: Array[String] = ["arches", "casks", "emit_wax", "wax", "patch"]
const SUITS: Array[Color] = [Color("#7a6ea8"), Color("#9a5b4a"), Color("#4f8a8b"), Color("#a08a3c"), Color("#6b7f4f")]

var props: Dictionary[String, Look] = {}
var visitor: WalkIn
var after := OnBehalfProps.new()  # The same three, once the lab is asked to put them right.
var _leaf: Array[Node3D] = []
var _leaf_rest: Array[Vector3] = []
var _open_m: float = 0.0
var _somebody_near: bool = false
var _look_left_s: float = 0.0


## A thing to look at: an Inspectable with its words in data/certainty.json.
class Look extends Inspectable:
	var id: String = ""

	func _init(key: String = "", size: Vector3 = Vector3.ONE) -> void:
		id = key
		collision_layer = 8
		collision_mask = 0
		monitoring = false
		enabled = false
		visible = false
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position.y = size.y * 0.5
		add_child(shape)

	func _ready() -> void:
		hint = said("name")
		clicked.connect(func() -> void:
			if not OnBehalfUI.open_for_id(self, id):
				inspected.emit("%s: %s" % [said("name"), text()]))

	func said(key: String) -> String:
		var since: String = OnBehalfCase.prop_word(GameState, id, key)
		if since != "":
			return since
		return str(DataManager.get_value(CertaintyCase.TABLE, "wonky/%s/%s" % [id, key], ""))

	func text() -> String:
		var words: String = said("text")
		return words % SP811.integer(CollapseCase.began(GameState)) if words.contains("%s") else words

	## In the group of props to look at only while it is there.
	func show_it(on: bool) -> void:
		visible = on
		if on:
			add_to_group(GROUP)
		elif is_in_group(GROUP):
			remove_from_group(GROUP)
		if enabled != on:
			enabled = on


## Whoever stands at the airlock. E or a click opens their card, from up close.
class WalkIn extends Look:
	var body: StrangerFigure
	var who: String = ""

	func _init() -> void:
		super("", Vector3(1.4, 1.9, 1.2))
		body = StrangerFigure.new()
		add_child(body)
		var cart := Node3D.new()
		cart.name = "Cart"
		cart.position = Vector3(1.05, 0, -0.1)
		add_child(cart)
		ClaimPatch.model(cart, "fm3_field_meter_case", 0.1, Vector3(0.6, 0.5, 0.4))

	func _ready() -> void:
		clicked.connect(_talk)

	func _talk() -> void:
		var far: String = CollapseCase.reach_problem(GameState, GameState.local_player_id)
		if far != "":
			inspected.emit(far)
		else:
			WalkInUI.open_for(self)

	func meet(here: Dictionary) -> void:
		show_it(not here.is_empty())
		if here.is_empty():
			return
		who = here.name
		verb = CollapseCase.line("door_verb") % here.name
		hint = here.name
		var people: Array = CertaintyCase.lines("walk_ins").map(func(one: Dictionary) -> String: return one.name)
		body.set_suit(SUITS[maxi(people.find(here.name), 0) % SUITS.size()])
		body.set_name_tag(here.name)


## What the layout sweep keeps out of every lane, as if the two that stand still were solid.
static func footprints() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for row: Array in [[SCALE_AT, SCALE_SIZE], [DOOR_AT, DOOR_SIZE]]:
		var turn := Basis(Vector3.UP, ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG))
		var wide: Vector3 = (turn.x * row[1].x).abs() + (turn.z * row[1].z).abs()
		out.append(Rect2(row[0] - Vector2(wide.x, wide.z) * 0.5, Vector2(wide.x, wide.z)))
	return out


## The rover's place on its ring at `days` on the clock: { at, yaw } (the model faces -Z).
static func rover_pose(days: float, still: bool = false) -> Dictionary:
	var angle: float = 0.0 if still else -TAU * fposmod(days * TURNS_PER_DAY, 1.0)
	var ahead := Vector2(sin(angle), -cos(angle))
	return { "at": ROVER_AT + Vector2(cos(angle), sin(angle)) * ROVER_RING_M, "yaw": atan2(-ahead.x, -ahead.y) }


## `read_out`: shows what a prop says.
static func build(read_out: Callable) -> WonkyColony:
	var colony := WonkyColony.new()
	for prop: Look in colony.props.values() + [colony.visitor, colony.after.dot]:
		prop.inspected.connect(read_out)
	return colony


func _init() -> void:
	name = "WonkyColony"
	var rover: Node3D = _prop("rover", Vector3(ROVER_HALF_M * 2.0, 1.0, ROVER_HALF_M * 2.0), ROVER_AT)
	var truck: Node3D = ClaimPatch.model(rover, "marmalade_rover", ROVER_HALF_M / 30.0, Vector3(1.5, 0.8, 1.9))
	for part: String in NOT_OURS:
		for found: Node in truck.find_children(part, "MeshInstance3D", true, false):
			(found as MeshInstance3D).visible = false
	var scale_prop: Node3D = _prop("scale", SCALE_SIZE, SCALE_AT)
	ClaimPatch.model(scale_prop, "field_hanging_scale", 0.1, SCALE_SIZE)
	_mark(scale_prop, Vector3(0, 1.95, 0))
	var door: Node3D = _prop("door", DOOR_SIZE, DOOR_AT)
	var frame: Node3D = ClaimPatch.model(door, "maybe_door", DOOR_VOXEL_M, DOOR_SIZE)
	for part: String in LEAF:
		for found: Node in frame.find_children(part, "MeshInstance3D", true, false):
			_leaf.append(found)
			_leaf_rest.append((found as Node3D).position)
	_mark(door, Vector3(0, 2.6, 0))
	visitor = WalkIn.new()
	visitor.name = "WalkIn"
	add_child(visitor)
	after.join(self)


func _prop(id: String, size: Vector3, at: Vector2) -> Look:
	var prop := Look.new(id, size)
	prop.name = id.capitalize()
	prop.position = ClaimPatch.ground(at)
	prop.rotation.y = ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG)
	add_child(prop)
	props[id] = prop
	return prop


func _mark(prop: Look, at: Vector3) -> void:
	var label: Label3D = ClaimPatch.label(prop.said("mark"), 48, 0.006)
	label.name = "Mark"
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prop.add_child(label)


func _ready() -> void:
	GameState.certainty_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	GameState.structures_changed.connect(refresh)
	GameState.terrain_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var wonky: bool = CollapseCase.stage_of(GameState) == "wonky"
	for id: String in props:
		props[id].show_it(wonky or OnBehalfCase.props_shown(GameState))
	visitor.meet(CollapseCase.at_door(GameState))
	var at: Vector2 = CollapseCase.spot(GameState)
	visitor.position = Vector3(at.x, Terrain.height(at, GameState.dug), at.y)
	set_process(wonky)
	if wonky:
		_move(0.0)
	after.refresh()


func _process(delta: float) -> void:
	if GameClock.paused:
		return
	_move(delta)


func _move(delta: float) -> void:
	var still: bool = GameSettings.reduced_effects()
	var pose: Dictionary = rover_pose(GameClock.elapsed_days, still)
	props["rover"].position = ClaimPatch.ground(pose.at)
	props["rover"].rotation.y = pose.yaw
	_look_left_s -= delta
	if _look_left_s <= 0.0:
		_look_left_s = LOOK_EVERY_S
		_somebody_near = _anyone_near(DOOR_AT, DOOR_NEAR_M)
	_open_m = 0.0 if still else move_toward(_open_m, LEAF_M if _somebody_near else 0.0, DOOR_MPS * delta)
	for i: int in _leaf.size():
		_leaf[i].position = _leaf_rest[i] + Vector3(_open_m, 0, 0) / DOOR_VOXEL_M
	if visitor.visible and not still:
		ClaimPatch.turn_to(visitor, ClaimPatch.nearest_player(Vector2(visitor.position.x, visitor.position.z)), delta)


static func _anyone_near(spot: Vector2, within_m: float) -> bool:
	for id: String in GameState.players_present():
		var at: Variant = GameState.standing_at(id)
		if at is Vector3 and Vector2(at.x, at.z).distance_to(spot) <= within_m:
			return true
	return false
