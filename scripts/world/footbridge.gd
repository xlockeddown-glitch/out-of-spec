class_name Footbridge
extends Node3D
## The footbridge over the river, a station project (StationProjects): its old landings, then its piers, its
## frame, and the finished bridge. Walkers cross the finished deck; rovers and carts never do, for the river's
## own blocks still stop them.
##
## It lies along its own X axis, from the far bank to the farm's, and the river runs along +Z under it.

const PROJECT: String = StationProjects.FOOTBRIDGE
## Middle of the deck, and the way it lies [PLACEHOLDER].
const MIDDLE := Vector2(-63.757, 36.763)
const YAW: float = -0.745
const HALF_M: float = 5.65
const HALF_WIDE_M: float = 0.95
## The deck meets the banks at this height and rises to the middle.
const END_Y: float = 1.12
const RISE_M: float = 0.5
const STEPS: int = 6
const DECK_M: float = 0.5
const RAIL_TOP_M: float = 2.75
const LOOK_EVERY_S: float = 0.2
## Where the part to lift lies, along and across.
const PART_AT := Vector2(HALF_M + 1.1, 1.9)
## Around that part, the spot to lift it from and the two ends, so that people can walk there.
const CLEAR_M: float = 2.0
const DIG_REFUSAL: String = "The footbridge stands here. Keep its ends clear so everyone can get across."

## The river's own blocks under the deck, which reach above it: the walker on the deck passes through them.
static var blocks: Array[StaticBody3D] = []

signal said(text: String)

var local_spots: Callable = Callable()
var _shown: int = -1
var _hold_drawn: Array = []
var _look: Node3D
var _body: StaticBody3D
var _look_in_s: float = 0.0
var _raced: Array = []
var _mine: bool = false
var _day: int = -1
var _twigs: Array[Dictionary] = []


# --- Where it is ------------------------------------------------------------------

## How far along the deck (x, from its middle) and across it (y) `at` is.
static func on_it(at: Vector2) -> Vector2:
	return (at - MIDDLE).rotated(YAW)


static func world_of(along: float, across: float = 0.0) -> Vector2:
	return MIDDLE + Vector2(along, across).rotated(-YAW)


static func is_over(at: Vector2, more_m: float = 0.0) -> bool:
	var here: Vector2 = on_it(at)
	return absf(here.x) <= HALF_M + more_m and absf(here.y) <= HALF_WIDE_M + more_m


static func surface_y(along: float) -> float:
	var part: float = clampf(along / HALF_M, -1.0, 1.0)
	return END_Y + RISE_M * (1.0 - part * part)


## Whether somebody on foot at `at` stands on the finished deck and not in the river.
static func carries(at: Vector2) -> bool:
	return at.distance_squared_to(MIDDLE) < 40.0 and is_over(at) and StationProjects.is_done(GameState, PROJECT)


## The height to stand on: the deck, or the ground.
static func ground(at: Vector2, dug: Dictionary[Vector2i, int]) -> float:
	var out: float = Terrain.height(at, dug)
	return maxf(out, surface_y(on_it(at).x)) if carries(at) else out


## Whether somebody on foot at `at` is in deep water.
static func is_deep(at: Vector2) -> bool:
	return Terrain.is_deep(at) and not carries(at)


## Whether somebody on foot at `at` has wet feet.
static func wades(at: Vector2) -> bool:
	return not carries(at) and FirstWheels.wading(at)


## Lets `walker` through the river's blocks while it is on the deck, and only then.
static func let_through(walker: PhysicsBody3D) -> void:
	if blocks.is_empty():
		return
	var over: bool = carries(Vector2(walker.global_position.x, walker.global_position.z))
	for block: StaticBody3D in blocks:
		if is_instance_valid(block):
			if over:
				walker.add_collision_exception_with(block)
			else:
				walker.remove_collision_exception_with(block)


## The ground it keeps free, with its landings and the spot where players lift the parts.
static func on_footprint(cell: Vector2i) -> bool:
	var at: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	var clear: Array[Vector2] = [world_of(HALF_M + 1.0), world_of(-HALF_M - 1.0), world_of(PART_AT.x, PART_AT.y), StationProjects.site_at(PROJECT)]
	return is_over(at, 1.3) or clear.any(func(spot: Vector2) -> bool: return at.distance_to(spot) < CLEAR_M)


static func footprint() -> Rect2:
	var half := Vector2(HALF_M, HALF_WIDE_M + 0.3)
	var wide := Vector2(absf(cos(YAW)) * half.x + absf(sin(YAW)) * half.y, absf(sin(YAW)) * half.x + absf(cos(YAW)) * half.y)
	return Rect2(MIDDLE - wide, wide * 2.0)


## What is solid of the finished bridge.
static func solids() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Deck"
	body.position = Vector3(MIDDLE.x, 0.0, MIDDLE.y)
	body.rotation.y = YAW
	body.collision_mask = 0
	var long: float = HALF_M * 2.0 / STEPS
	for i: int in STEPS:
		var from := Vector2(-HALF_M + i * long, 0.0)
		var to := Vector2(from.x + long, 0.0)
		from.y = surface_y(from.x)
		to.y = surface_y(to.x)
		var box := BoxShape3D.new()
		box.size = Vector3(from.distance_to(to) + 0.03, DECK_M, HALF_WIDE_M * 2.0)
		var hull := CollisionShape3D.new()
		hull.shape = box
		var tilt: float = (to - from).angle()
		hull.rotation.z = tilt
		var middle: Vector2 = (from + to) * 0.5 - Vector2(0.0, DECK_M * 0.5).rotated(tilt)
		hull.position = Vector3(middle.x, middle.y, 0.0)
		body.add_child(hull)
	for side: float in [-1.0, 1.0]:
		var rail := BoxShape3D.new()
		rail.size = Vector3(HALF_M * 2.0, RAIL_TOP_M - 0.4, 0.12)
		var hull := CollisionShape3D.new()
		hull.shape = rail
		hull.position = Vector3(0.0, (RAIL_TOP_M + 0.4) * 0.5, side * (HALF_WIDE_M + 0.02))
		body.add_child(hull)
	return body


# --- The node ---------------------------------------------------------------------

func _init() -> void:
	name = "Footbridge"


func _ready() -> void:
	_day = GameClock.get_day_index()
	_raced = StationProjects.today(GameState, PROJECT).duplicate()
	GameState.gem_pouch_changed.connect(refresh)
	GameState.project_hold_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


func _exit_tree() -> void:
	blocks.clear()


func _process(delta: float) -> void:
	_drift(delta)
	_look_in_s -= delta
	if _look_in_s <= 0.0:
		_look_in_s = LOOK_EVERY_S
		_guard()


func refresh() -> void:
	var built: int = StationProjects.built(GameState, PROJECT)
	var part: Array = ProjectPart.state(GameState, PROJECT)
	if built != _shown or part != _hold_drawn:
		_hold_drawn = part
		_draw(built)
	_race()
	var mine: bool = StationProjects.holds(GameState, GameState.local_player_id, PROJECT)
	if _mine and not mine and StationProjects.dropped_text(GameState, PROJECT) != "":
		said.emit(StationProjects.dropped_text(GameState, PROJECT))
	_mine = mine


func _draw(built: int) -> void:
	if _look != null:
		remove_child(_look)
		_look.queue_free()
	_look = FootbridgeLook.build(built)
	_look.position = Vector3(MIDDLE.x, 0.0, MIDDLE.y)
	_look.rotation.y = YAW
	add_child(_look)
	if not _hold_drawn.is_empty():
		var at: Vector2 = world_of(PART_AT.x, PART_AT.y)
		var part: Node3D = ProjectPart.build(PROJECT, _hold_drawn[0], _hold_drawn[1])
		part.position = Vector3(at.x, Terrain.height(at, GameState.dug), at.y)
		part.rotation.y = YAW + 0.5 * PI
		_look.add_sibling(part)
		_look.tree_exiting.connect(part.queue_free)
	if built == _shown:
		return
	_shown = built
	blocks.clear()
	if _body != null:
		_body.queue_free()
		_body = null
	if built < StationProjects.stages(PROJECT).size():
		return
	_body = solids()
	_body.collision_layer = 0  # _guard() makes it solid once no rover stands there
	add_child(_body)
	for block: Node in get_tree().root.find_children("Deep*", "StaticBody3D", true, false):
		if Vector2(block.global_position.x, block.global_position.z).distance_to(MIDDLE) < HALF_M + 3.0:
			blocks.append(block)
	_guard()


## Solid as soon as no rover is in the way. Walkers are lifted onto the deck (Walker.walk).
func _guard() -> void:
	if _body == null or _body.collision_layer != 0:
		return
	var spots: Array = local_spots.call() if local_spots.is_valid() else []
	if not spots.any(func(spot: Vector3) -> bool: return is_over(Vector2(spot.x, spot.y), spot.z)):
		_body.collision_layer = Ford.LAYER_WORLD


# --- The twigs --------------------------------------------------------------------

## A twig for everyone who has dropped one since the last look.
func _race() -> void:
	var day: int = GameClock.get_day_index()
	var now: Array = StationProjects.today(GameState, PROJECT)
	if day != _day:
		_day = day
		_raced = []
	for who: String in now:
		if who in _raced:
			continue
		var twig: Node3D = FootbridgeLook.twig(self, _twigs.size() % 2 == 1)
		_twigs.append({"node": twig, "who": who, "age": 0.0, "under_s": StationProjects.twig_s(GameState.world_seed, day, who), "told": false})
	_raced = now.duplicate()


## It falls, slips under the deck, turns about in there for its time, and comes out on the other side.
static func twig_at(age: float, under_s: float) -> Vector3:
	var edge: float = HALF_WIDE_M + 0.25
	if age < 0.6:
		return Vector3(0.0, lerpf(surface_y(0.0) + 0.9, _water_y(), (age / 0.6) ** 2), -edge - 0.25)
	var in_water: float = age - 0.6
	if in_water < under_s:
		return Vector3(sin(in_water * 1.3) * 0.25, _water_y(), lerpf(-edge - 0.25, edge, in_water / under_s))
	return Vector3(sin(in_water * 1.3) * 0.25, _water_y(), edge + (in_water - under_s) * 0.7)


static func _water_y() -> float:
	return WestRiver.level_m(MIDDLE) + 0.04


func _drift(delta: float) -> void:
	for twig: Dictionary in _twigs.duplicate():
		twig.age += delta
		var at: Vector3 = twig_at(twig.age, twig.under_s)
		var flat: Vector2 = world_of(at.x + (0.35 if twig.node.get_meta("other") else 0.0), at.z)
		twig.node.global_position = Vector3(flat.x, at.y, flat.y)
		twig.node.rotation.y += delta * 0.8
		if not twig.told and twig.age >= twig.under_s + 0.6:
			twig.told = true
			if twig.who == GameState.local_player_id:
				said.emit(StationProjects.visit_text(GameState, twig.who, PROJECT, false))
		if twig.age > twig.under_s + 6.0:
			_twigs.erase(twig)
			twig.node.queue_free()
