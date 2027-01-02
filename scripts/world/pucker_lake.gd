class_name PuckerLake
extends Node3D
## Slice 480: the still, clear, blood-orange bowl in the far northeast ground. The
## static rules shape the land and say where water, grooves and pads lie, the same on
## every farm; the node draws the water and walls off what is too deep.
## Every number here is a [PLACEHOLDER].

const Look: GDScript = preload("res://scripts/world/pucker_look.gd")
const Opening: GDScript = preload("res://scripts/world/pucker_opening.gd")
const GROUP: StringName = &"pucker_lake"
const CENTER := Vector2(92.0, -92.0)
## Half sizes of the water, meters.
const RADII := Vector2(11.0, 8.0)
const DEPTH_M: float = 2.4
## Keeps the bed within the existing elevation range of the farm.
const WATER_LEVEL_M: float = 1.0
const SHELF_M: float = 1.5
const SHELF_RISE_M: float = 0.25
## The land this far from the shore or a groove, or farther, is left alone.
const LAND_M: float = 6.0
## Nothing grows this near the shore.
const CLEAR_M: float = 6.0
const DEEP_M: float = 0.5
## Leave a little room below the rover's 1 in 1 climbing limit.
const DIG_RISE: float = 0.98
const LIP_M: float = 0.2
const LIP_AT_M: float = 2.2
const LIP_HALF_M: float = 1.2
const GROOVE_M: float = 0.24
const GROOVE_CORE_M: float = 0.41
const GROOVE_EDGE_M: float = 0.83
const SHOULDER_M: float = 1.6
## West, north and east, each from its mouth on the shore up to its head.
const GROOVES: Array[Array] = [
	[Vector2(81.0, -92.0), Vector2(78.0, -93.0), Vector2(75.0, -93.0), Vector2(73.0, -94.0)],
	[Vector2(92.0, -100.0), Vector2(93.0, -104.0), Vector2(92.0, -107.0), Vector2(93.0, -110.0)],
	[Vector2(103.0, -92.0), Vector2(106.0, -93.0), Vector2(110.0, -93.0), Vector2(113.0, -94.0)],
]
## The ground beside each groove climbs to at least this at its head, so water runs down.
const HEAD_M: float = 1.6
const PAD_SOUTH := Rect2(90.0, -84.0, 5.0, 5.0)
const PAD_SOUTH_M: float = WATER_LEVEL_M
const PAD_WEST := Rect2(68.0, -96.0, 4.0, 3.0)
const PAD_WEST_M: float = 1.5
const PAD_EASE_M: float = 1.5
## Everything above, with the ring of changed land, lies inside this.
const BOUNDS := Rect2(62.0, -116.0, 58.0, 44.0)
## [PLACEHOLDER]
const DIG_REFUSAL: String = "Leave the pucker's shore clear."

static var _caps: Dictionary[Vector2i, int] = {}
static var _blocks: Array[Rect2] = []


## Below 0 in the water, INF far from the bowl.
static func shore_m(at: Vector2) -> float:
	if not Terrain.pucker_cut or not BOUNDS.has_point(at):
		return INF
	# The nearest point of the ellipse, closed in on in three steps.
	var p: Vector2 = (at - CENTER).abs()
	var way := Vector2.ONE.normalized()
	var skew: float = RADII.x * RADII.x - RADII.y * RADII.y
	for step: int in 3:
		var bend := Vector2(skew * way.x * way.x * way.x / RADII.x, -skew * way.y * way.y * way.y / RADII.y)
		var out: Vector2 = p - bend
		var reach: float = (RADII * way - bend).length()
		way = ((out * (reach / maxf(out.length(), 0.000001)) + bend) / RADII).clamp(Vector2.ZERO, Vector2.ONE).normalized()
	var gap: float = p.distance_to(RADII * way)
	return -gap if (p / RADII).length_squared() < 1.0 else gap


## Which water a line reaches from this bank. The dock stays outside the floats.
static func side_at(at: Vector2, stage: int, refuge: String = "cove") -> String:
	var home: Vector2 = Look.DRIP_AT if refuge == "drip" else Look.REFUGE_AT
	return "refuge" if stage >= 5 and at.distance_to(home) <= 3.5 else "open"


static func at_mouth(at: Vector2) -> bool:
	return at.distance_to(Look.NORTH_MOUTH) <= 6.0


static func depth_m(at: Vector2) -> float:
	if not Terrain.pucker_cut or not BOUNDS.has_point(at):
		return 0.0
	return DEPTH_M * maxf(0.0, 1.0 - ((at - CENTER) / RADII).length_squared())


static func groove_gap_m(at: Vector2) -> float:
	if not Terrain.pucker_cut or not BOUNDS.has_point(at):
		return INF
	var gap: float = INF
	for line: Array in GROOVES:
		for i: int in line.size() - 1:
			gap = minf(gap, BiomeData.segment_gap(at, line[i], line[i + 1]))
	return gap


## Whether `at` is within `margin` of the water, its shelf, a groove or a pad: where
## nothing is dug, built, placed or scattered.
static func reserved(at: Vector2, margin: float = 0.0) -> bool:
	if not Terrain.pucker_cut or not BOUNDS.grow(margin).has_point(at):
		return false
	return (shore_m(at) <= SHELF_M + margin or groove_gap_m(at) <= GROOVE_EDGE_M + margin
		or _outside_m(at, PAD_SOUTH) <= margin or _outside_m(at, PAD_WEST) <= margin)


## Whether plants stay away from `at`. Bare stones may lie here where not `reserved`.
static func barren(at: Vector2) -> bool:
	if not Terrain.pucker_cut or not BOUNDS.has_point(at):
		return false
	return shore_m(at) <= CLEAR_M or groove_gap_m(at) <= CLEAR_M


## The shared clutter masks include whole cells that touch the bare ring.
static func clear_cell(cell: Vector2i) -> bool:
	var middle := Vector2(cell * Terrain.CELL_M) + Vector2.ONE * (Terrain.CELL_M * 0.5)
	if not Terrain.pucker_cut or not BOUNDS.has_point(middle):
		return false
	var reach: float = CLEAR_M + Terrain.CELL_M * sqrt(0.5)
	return shore_m(middle) <= reach or groove_gap_m(middle) <= reach


static func is_near(cell: Vector2i) -> bool:
	return cap(cell) == 0


## The most steps `cell` may be dug: 0 where it is reserved, then one more per cell.
static func cap(cell: Vector2i) -> int:
	if not Terrain.pucker_cut:
		return Terrain.MAX_DIG_STEPS
	if _caps.is_empty():
		_build_caps()
	return _caps.get(cell, Terrain.MAX_DIG_STEPS)


## The ground's height at the whole-meter point (x, z), from the height without the bowl.
static func cut(x: int, z: int, land: float) -> float:
	var at := Vector2(x, z)
	if not Terrain.pucker_cut or not BOUNDS.has_point(at):
		return land
	var shore: float = shore_m(at)
	if shore <= 0.0:
		return _rounded(WATER_LEVEL_M - depth_m(at))
	# The three grooves are farther than two rings apart.
	var along := Vector2(INF, 0.0)
	for line: Array in GROOVES:
		var here: Vector2 = _along(at, line)
		if here.x < along.x:
			along = here
	var gap: float = along.x
	# The west pad's edge eases out a little past the lake's own reach.
	if shore >= LAND_M and gap >= LAND_M and _pad_share(at, PAD_WEST) <= 0.0:
		return land
	var onto: float = Terrain._ease(shore / SHELF_M)
	var shelf: float = WATER_LEVEL_M + SHELF_RISE_M * onto
	var high: float = lerpf(shelf, land, Terrain._ease((shore - SHELF_M) / (LAND_M - SHELF_M)))
	var shoulder: float = lerpf(WATER_LEVEL_M + SHELF_RISE_M, HEAD_M, along.y)
	var fade: float = 1.0 - Terrain._ease((gap - SHOULDER_M) / (LAND_M - SHOULDER_M))
	high += maxf(0.0, shoulder - high) * fade * onto
	# The low stony lip on the north side, open where the groove comes through.
	var north: float = clampf((CENTER.y - at.y) / RADII.y * 2.5 - 1.0, 0.0, 1.0)
	high += LIP_M * north * maxf(0.0, 1.0 - absf(shore - LIP_AT_M) / LIP_HALF_M) * clampf(gap - 1.0, 0.0, 1.0)
	high = lerpf(high, PAD_SOUTH_M, _pad_share(at, PAD_SOUTH))
	high = lerpf(high, PAD_WEST_M, _pad_share(at, PAD_WEST))
	var groove: float = 1.0 - Terrain._ease((gap - GROOVE_CORE_M) / (GROOVE_EDGE_M - GROOVE_CORE_M))
	return _rounded(high - GROOVE_M * groove * onto)


## Meters to the nearest water too deep to walk in, when it is close.
static func gap_m(at: Vector2) -> float:
	var gap: float = INF
	if not Terrain.pucker_cut or not Rect2(CENTER - RADII, RADII * 2.0).grow(3.0).has_point(at):
		return gap
	for box: Rect2 in blocks():
		gap = minf(gap, at.distance_to(at.clamp(box.position, box.end)))
	return gap


## The deep water as strips Ford.BLOCK_M wide, west to east.
static func blocks() -> Array[Rect2]:
	if not Terrain.pucker_cut:
		return []
	if _blocks.is_empty():
		var size: float = Ford.BLOCK_M
		var deep: float = 1.0 - DEEP_M / DEPTH_M
		for row: int in range(floori((CENTER.y - RADII.y) / size), ceili((CENTER.y + RADII.y) / size)):
			var nearest: float = clampf(CENTER.y, row * size, (row + 1) * size)
			var down: float = (nearest - CENTER.y) / RADII.y
			if deep <= down * down:
				continue
			var half: float = RADII.x * sqrt(deep - down * down)
			_blocks.append(Rect2(CENTER.x - half, row * size, 2.0 * half, size))
	return _blocks


static func _rounded(height: float) -> float:
	return roundf(height * Terrain.HEIGHT_PARTS) / Terrain.HEIGHT_PARTS


## The distance from `at` to the line, and the share of the way from its first point.
static func _along(at: Vector2, line: Array) -> Vector2:
	var gap: float = INF
	var reached: float = 0.0
	var walked: float = 0.0
	for i: int in line.size() - 1:
		var point: Vector2 = Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])
		var here: float = at.distance_to(point)
		if here < gap:
			gap = here
			reached = walked + line[i].distance_to(point)
		walked += line[i].distance_to(line[i + 1])
	return Vector2(gap, reached / walked)


static func _outside_m(at: Vector2, rect: Rect2) -> float:
	return at.distance_to(at.clamp(rect.position, rect.end))


static func _pad_share(at: Vector2, pad: Rect2) -> float:
	return 1.0 - Terrain._ease(_outside_m(at, pad) / PAD_EASE_M)


## In each quarter of a digging cell the middle sinks at least as far as the
## sides, and the corner least of all. Test both diagonals at a full step.
static func _steep_if_dug(cell: Vector2i) -> bool:
	var middle: Vector2i = cell * Terrain.CELL_M + Vector2i.ONE
	var low: float = Terrain.natural(middle)
	for dx: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
		var x: float = Terrain.natural(middle + dx)
		for dz: Vector2i in [Vector2i.UP, Vector2i.DOWN]:
			var z: float = Terrain.natural(middle + dz)
			var corner: float = Terrain.natural(middle + dx + dz)
			var rise := Vector2(maxf(x - low, corner - z), maxf(z - low, corner - x))
			if (rise + Vector2.ONE * Terrain.DIG_STEP_M).length() >= DIG_RISE:
				return true
	return false


static func _build_caps() -> void:
	var edge: Array[Vector2i] = []
	var first: Vector2i = Terrain.cell_at(BOUNDS.position)
	var last: Vector2i = Terrain.cell_at(BOUNDS.end - Vector2.ONE)
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var cell := Vector2i(x, z)
			var square := Rect2(Vector2(cell * Terrain.CELL_M), Vector2.ONE * Terrain.CELL_M)
			# An axis-aligned ellipse is closest to the point clamped from its
			# center. Give the winding lines room for the corners of the cell.
			var nearest: Vector2 = CENTER.clamp(square.position, square.end)
			if shore_m(nearest) <= SHELF_M or groove_gap_m(square.get_center()) <= GROOVE_EDGE_M + square.size.length() * 0.5 \
					or square.intersects(PAD_WEST, true) or square.intersects(PAD_SOUTH, true) or _steep_if_dug(cell):
				_caps[cell] = 0
				edge.append(cell)
	for steps: int in range(1, Terrain.MAX_DIG_STEPS):
		var next: Array[Vector2i] = []
		for cell: Vector2i in edge:
			for neighbor: Vector2i in Terrain.neighbors(cell):
				if not _caps.has(neighbor):
					_caps[neighbor] = steps
					next.append(neighbor)
		edge = next


var view: PuckerLook.View = null
var odile: NpcFigure = null
var _prev_mark: String = "none"
var _prev_drops: Array = []
var _prev_most: bool = false


func _ready() -> void:
	if not Terrain.pucker_cut:
		return
	_prev_mark = str(GameState.pucker_state.get("mark", "none"))
	_prev_most = GameState.pucker_state.has("most")
	_prev_drops = (GameState.pucker_state.get("drops", []) as Array).duplicate()
	Look.add_to(self, PuckerCase.stage(GameState.pucker_state), PuckerCase.features(GameState.pucker_state), PuckerCase.fan_on(GameState.pucker_state))
	view = get_node_or_null("PuckerView") as PuckerLook.View
	if view != null:
		odile = view.odile
		add_to_group(GROUP)
	for box: Rect2 in blocks():
		var shape := BoxShape3D.new()
		shape.size = Vector3(box.size.x, Ford.BLOCK_BELOW_M + Ford.BLOCK_ABOVE_M, box.size.y)
		var hull := CollisionShape3D.new()
		hull.shape = shape
		var body := StaticBody3D.new()
		body.name = "PuckerDeep"
		body.collision_layer = Ford.LAYER_WORLD
		body.collision_mask = 0
		body.add_child(hull)
		var middle: Vector2 = box.get_center()
		body.position = Vector3(middle.x, WATER_LEVEL_M + (Ford.BLOCK_ABOVE_M - Ford.BLOCK_BELOW_M) * 0.5, middle.y)
		add_child(body, true)
	LakeJobProps.shore(self)
	GameState.pucker_changed.connect(_on_pucker_changed)
	GameState.farm_loaded.connect(_on_farm_loaded)
	GameState.npc_moods_changed.connect(_refresh_mood)
	_refresh_mood()


func opening() -> Opening:
	return view.get_node_or_null("OpeningDay") as Opening if view != null else null


func play_opening() -> void:
	if view == null or view.current_stage != 7 or opening() != null:
		return
	view.end_wave()
	var picture: Opening = Opening.new()
	picture.name = "OpeningDay"
	view.add_child(picture)


func _refresh_mood() -> void:
	if odile != null:
		odile.set_mood(NpcTalk.mood_of(PuckerCase.NPC))


func _on_farm_loaded() -> void:
	if opening() != null:
		opening().finish()
	_prev_mark = str(GameState.pucker_state.get("mark", "none"))
	_prev_most = GameState.pucker_state.has("most")
	_prev_drops = (GameState.pucker_state.get("drops", []) as Array).duplicate()
	if view != null:
		# A reload in the middle of a trip also puts the raft straight back at its mooring.
		view.end_wave()
		view.moor_raft()
		view.set_stage(PuckerCase.stage(GameState.pucker_state), false, PuckerCase.features(GameState.pucker_state), PuckerCase.fan_on(GameState.pucker_state))


func _on_pucker_changed() -> void:
	var mark: String = str(GameState.pucker_state.get("mark", "none"))
	var drops: Array = GameState.pucker_state.get("drops", [])
	# The raft goes out for one new square. A guest can be told of several at once: then it stays.
	var fresh: Array = []
	if mark == "line":
		fresh = drops.filter(func(sq: String) -> bool: return not sq in _prev_drops)
	elif mark == "drops" and _prev_mark == "line":
		fresh = PuckerCase.SQUARES.filter(func(sq: String) -> bool: return not sq in _prev_drops)
	var dropped: String = str(fresh[0]) if fresh.size() == 1 else ""
	var most: bool = GameState.pucker_state.has("most")
	var trip: bool = (_prev_mark == "refuge" and mark == "q5") or (_prev_mark == "clear" and mark == "stocked")
	trip = trip or (mark == "jars" and most and not _prev_most)
	_prev_most = most
	_prev_mark = mark
	_prev_drops = drops.duplicate()
	if view != null:
		var near: bool = _local_player_near()
		var before: int = view.current_stage
		var stage := PuckerCase.stage(GameState.pucker_state)
		if stage != before and opening() != null:
			opening().finish()
		view.set_stage(stage, near, PuckerCase.features(GameState.pucker_state), PuckerCase.fan_on(GameState.pucker_state))
		if before < 7 and stage == 7 and near:
			play_opening()
		if dropped != "" and near:
			view.sound_square(PuckerCase.square_at(dropped))
		elif trip and near:
			view.sound_square(CENTER)


func _local_player_near() -> bool:
	var standing: Variant = GameState.standing_at(GameState.local_player_id)
	if not standing is Vector3:
		return false
	var at := Vector2((standing as Vector3).x, (standing as Vector3).z)
	return is_near(Terrain.cell_at(at)) or at.distance_to(CENTER) <= Look.NEAR_M
