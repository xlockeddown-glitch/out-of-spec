class_name GameVisitor
extends Node3D
## Slice 1238: the person who shows the farm a small game (ShownFirst) stands next to its spot all day.
## Press them and they say how it goes, and after a round they say what they thought of it. They aren't
## solid, so nobody gets stuck behind them.

signal inspected(text: String)

const StandClearance := preload("res://scripts/world/stand_clearance.gd")
## Toward the camera on the ground.
const FRONT := Vector2(0.7071, 0.7071)
## Which way from the spot they stand, the first one with room. To the left or right on the screen is best,
## a little in front, where neither hides the other. Right in front of the spot comes last.
const SIDES: Array[Vector2] = [Vector2(0.94, -0.34), Vector2(-0.34, 0.94), Vector2(0.71, -0.71), Vector2(-0.71, 0.71),
	Vector2(0, -1), Vector2(-1, 0), Vector2(-0.71, -0.71), Vector2(1, 0), Vector2(0, 1), Vector2(0.71, 0.71)]
## The width of a person, and how far in front of them something tall would hide them.
const BODY_M: float = 0.45
const HIDDEN_M: Array[float] = [1.2, 2.4]
## Where to look for room, in times the usual distance from the spot.
const FURTHER: Array[float] = [1.0, 1.5, 2.0]
## How much of the way from the camera toward the spot they turn.
const TURN: float = 0.3

var now: Dictionary = {}
var guest: SetsParty.Guest


func _ready() -> void:
	name = "GameVisitor"
	GameState.gem_pouch_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	GameState.terrain_changed.connect(_check_ground)
	GameClock.day_started.connect(func(_day: int) -> void: refresh())
	GuestMorning.watch(self, refresh)
	refresh()


func refresh() -> void:
	var next: Dictionary = ShownFirst.today(GameState)
	if next == now:
		return
	var moved: bool = next.get("id") != now.get("id") or next.get("game") != now.get("game") or next.get("slot") != now.get("slot")
	now = next
	if moved:
		_arrive()
	elif guest != null:
		guest.line = _line()


func _check_ground() -> void:
	if not now.is_empty():
		_arrive()


func _line() -> String:
	return "%s: %s" % [NpcFigure.NAMES[now.who], ShownFirst.line(now)]


func _arrive() -> void:
	guest = null
	for node: Node in get_children():
		remove_child(node)
		node.queue_free()
	if now.is_empty():
		return
	var at: Vector2 = ShownFirst.spot(GameState, now.game, now.slot, GameClock.get_day_index())
	if not at.is_finite():
		return
	var stand: Vector2 = spot_by(GameState, at)
	if not stand.is_finite():
		return
	position = ForageView._ground(stand)
	var figure := NpcFigure.make(now.who)
	figure.rotation.y = lerp_angle(ChancePerson.REST, atan2(stand.x - at.x, stand.y - at.y), TURN)
	add_child(figure)
	# The prompt says who it is.
	for extra: NodePath in [^"MoodIcon", ^"NameTag"]:
		var node := figure.get_node_or_null(extra) as Node3D
		if node != null:
			node.visible = false
	CuteLook.add_blob_shadow(figure, Vector2(0.75, 0.75))
	guest = SetsParty.Guest.new()
	guest.name = "Guest_" + String(now.who)
	guest.line = _line()
	guest.verb = "Talk to %s" % NpcFigure.NAMES[now.who]
	guest.hint = NpcFigure.NAMES[now.who]
	guest.position = Vector3.UP
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 2.0, 0.9)
	shape.shape = box
	guest.add_child(shape)
	guest.inspected.connect(func(text: String) -> void: inspected.emit(text))
	add_child(guest)


## Where the visitor of the spot at `at` stands: best with nothing in front of them, else with room to stand,
## and a little further off when there is none close by. Ground that is kept clear of scenery comes second,
## because something of the farm may stand there. INF when there is no room at all.
static func spot_by(farm: Node, at: Vector2, day: int = GameClock.get_day_index()) -> Vector2:
	var ground := FarmBorders.open_ground(farm.world_seed)
	var dry := func(here: Vector2) -> bool:
		return OldShapes.open(farm, here) and Terrain.water_depth_m(here, true) <= 0.0
	var best: Vector2 = _room_by(at, func(here: Vector2) -> bool:
		return dry.call(here) and ground.is_free(here, BODY_M, {Terrain.cell_at(here): true}))
	if best.is_finite():
		return best
	return _room_by(at, func(here: Vector2) -> bool:
		return dry.call(here) and StandClearance.person_fits(farm.world_seed, day, here, BODY_M))


static func _room_by(at: Vector2, free: Callable) -> Vector2:
	for further: float in FURTHER:
		var room: Array = SIDES.map(func(side: Vector2) -> Vector2: return at + side.normalized() * float(ShownFirst.data.stand_m) * further).filter(free)
		for here: Vector2 in room:
			if HIDDEN_M.all(func(far: float) -> bool: return free.call(here + FRONT * far)):
				return here
		if not room.is_empty():
			return room[0]
	return Vector2.INF
