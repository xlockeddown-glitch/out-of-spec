class_name StationGiftsView
extends Node3D
## Draws the farm's gifts to the station (StationGifts) on their plazas: a scaffold on the day one
## is given, the finished thing from the next morning. Everybody works out the same from
## GameState.station_gifts and the day. Pressing one says something (`said`).
##
## Each part is solid for rovers and walkers, but not while somebody on this PC is inside it: a
## scaffold can go up around whoever is parked there, and they just drive out.

signal said(text: String)

const WORLD_LAYER: int = 1
const LOOK_EVERY_S: float = 0.2
## Somebody this deep inside a part is let out, and it is solid again once they are this far clear, m.
const INSIDE_M: float = 0.12
const CLEAR_M: float = 0.05

## Returns the places to keep free as Vector3(x, z, radius): this PC's walker and the rovers.
var local_spots: Callable = Callable()
var _shown: Dictionary = {}
var _day: int = -1
var _bodies: Dictionary[StaticBody3D, Rect2] = {}
var _look_in_s: float = 0.0


func _init() -> void:
	name = "StationGifts"


func _ready() -> void:
	GameState.station_gifts_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	GameState.terrain_changed.connect(refresh)  # an old farm can have a hole there, and fill it
	refresh()


func _process(delta: float) -> void:
	_look_in_s -= delta
	if _look_in_s > 0.0:
		return
	_look_in_s = LOOK_EVERY_S
	if GameClock.get_day_index() != _day:
		refresh()
	_guard()


## Draws everything again when a gift, its plate, the day or the ground under one has changed.
func refresh() -> void:
	_day = GameClock.get_day_index()
	var now: Dictionary = {}
	for id: String in StationGifts.ids():
		if GameState.station_gifts.has(id):
			now[id] = [StationGifts.is_up(GameState.station_gifts, id, _day), StationGifts.farm_name(GameState.station_gifts, id),
				StationGifts.parts(id).map(func(part: Dictionary) -> Vector2: return low_and_high(StationGifts.footprint(part)))]
	if now == _shown:
		return
	_shown = now
	_bodies.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for id: String in now:
		var parts: Array[Dictionary] = StationGifts.parts(id)
		for i: int in parts.size():
			_add(id, parts[i], now[id][0], now[id][1], now[id][2][i])
	_guard()


## The lowest (x) and highest (y) ground under a part, m.
static func low_and_high(ground: Rect2) -> Vector2:
	var out := Vector2(INF, -INF)
	for x: int in 3:
		for z: int in 3:
			var here: float = Terrain.height(ground.position + ground.size * Vector2(x, z) * 0.5, GameState.dug)
			out = Vector2(minf(out.x, here), maxf(out.y, here))
	return out


## One part, on the highest ground under it, with a footing down to the lowest (`fall`).
func _add(id: String, part: Dictionary, up: bool, farm: String, fall: Vector2) -> void:
	var ground: Rect2 = StationGifts.footprint(part)
	var at: Vector2 = part["at"]
	var size: Vector2 = part["size"]
	var sink: float = fall.y - fall.x
	var holder := Node3D.new()
	holder.name = "%s_%d" % [id, get_child_count()]
	holder.position = Vector3(at.x, fall.y, at.y)
	holder.rotation.y = part["yaw"]
	var model := StationGiftModel.of(part, not up, farm)
	model.sink_m = sink
	holder.add_child(model)
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, float(part["height"]) + sink, size.y)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 0  # _guard() makes it solid once nobody is in it
	body.collision_mask = 0
	body.position.y = (float(part["height"]) - sink) * 0.5
	body.add_child(_shape(box))
	holder.add_child(body)
	_bodies[body] = ground
	if part["kind"] != "lamp" or not up:
		var press := StructuresView.Press.new()
		press.name = "Press"
		press.hint = StationGifts.title(id)
		press.verb = str(StationGifts.row(id)["verb"]) if up else ""
		press.half_m = ground.size * 0.5
		press.collision_layer = 8
		press.collision_mask = 0
		press.position = body.position
		press.add_child(_shape(box))
		press.clicked.connect(func() -> void:
			model.press()
			said.emit(StationGifts.press_text(GameState.station_gifts, id, GameClock.get_day_index())))
		holder.add_child(press)
	add_child(holder)


static func _shape(box: BoxShape3D) -> CollisionShape3D:
	var out := CollisionShape3D.new()
	out.shape = box
	return out


func _guard() -> void:
	if _bodies.is_empty():
		return
	var spots: Array = local_spots.call() if local_spots.is_valid() else []
	for body: StaticBody3D in _bodies:
		var solid: bool = body.collision_layer != 0
		var margin: float = -INSIDE_M if solid else CLEAR_M
		var ground: Rect2 = _bodies[body]
		var taken: bool = spots.any(func(spot: Vector3) -> bool:
			var here := Vector2(spot.x, spot.y)
			return here.distance_to(here.clamp(ground.position, ground.end)) < maxf(spot.z + margin, 0.0))
		body.collision_layer = 0 if taken else WORLD_LAYER
