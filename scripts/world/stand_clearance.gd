extends RefCounted

# Dressing this close to the middle of a stand hides it.
const COVER_M := 0.4
static var _world: int
static var _day: int
static var _ground: FarmBorders.Taken
static var _circles: Dictionary[Vector2i, Array] = {}
static var _rocks: Dictionary[Vector2i, Array] = {}
static var _orders: Dictionary[int, Array] = {}
# OuterFill reserves both seasons' scatter; only what today draws counts here.
static var _reserved: Dictionary[Vector3, bool] = {}
static var _today: Dictionary[Vector2i, Array] = {}
static var _today_day: int

# Open spots first, covered ones last, each in the dealt order. Player work can still
# rule out any of these cells, but never changes which ones are covered.
static func order(world: int, day: int, slot: int, sites: Array[Vector2], count: int) -> Array[Vector2]:
	if _ground == null or _world != world:
		_index(world)
	if day != _day:
		_day = day
		_orders.clear()
	if not _orders.has(slot):
		var clear: Array[Vector2] = []
		var covered: Array[Vector2] = []
		for i: int in range(slot, sites.size(), count):
			var at := sites[i]
			(clear if _room(at, COVER_M, day) else covered).append(at)
		clear.append_array(covered)
		clear.make_read_only()
		_orders[slot] = clear
	return _orders[slot]

# Whether a person `reach` wide can stand here: nothing drawn that day is in the way.
static func person_fits(world: int, day: int, at: Vector2, reach: float) -> bool:
	if _ground == null or _world != world:
		_index(world)
	return _ground.clear_of_things(at, reach) and _room(at, reach, day)

# Add the dressing missing from the ground's scatter buckets once per farm.
static func _index(world: int) -> void:
	_ground = FarmBorders.open_ground(world)
	_world = world
	_orders.clear()
	_circles.clear()
	_rocks.clear()
	_today_day = 0
	_reserved.clear()
	for season: StringName in [&"winter", &"summer"]:
		for prop: Dictionary in EnvScatter._seasonal_for(world, season, season == &"winter"):
			_reserved[Vector3(prop.at.x, prop.at.y, _season_radius(prop))] = true
	for piece: Dictionary in MapFillNear.dealt_layout(world):
		if not piece.patch:
			_circle(piece.at, piece.radius)
	for piece: Dictionary in _ground.border_stones:
		_circle(piece.at, piece.size.x * 1.2)
	var plants := HillDressing.plants(world) if Terrain.level_points.is_empty() else HillDressing._plants_for(world, true)
	for plant: HillDressing.Placed in plants:
		_circle(Vector2(plant.at.x, plant.at.z), _plant_radius(plant), plant.plant == HillDressing.Plant.POPPY)
	for prop: Dictionary in BigScatter.props(world):
		_rocks.get_or_add(Vector2i((prop.at / 8.0).floor()), []).append(prop)

# Outermost vertex of each model in metres, before the plant's width roll.
static func _plant_radius(plant: HillDressing.Placed) -> float:
	var radius := 0.483 if plant.plant == HillDressing.Plant.POPPY else (0.568 if plant.is_loose() else 0.562)
	return radius * plant.size * plant.stretch().x

static func _circle(at: Vector2, radius: float, poppy := false) -> void:
	_circles.get_or_add(Vector2i((at / 8.0).floor()), []).append(Vector4(at.x, at.y, radius, 1.0 if poppy else 0.0))

# The radius OuterFill reserves for a seasonal piece.
static func _season_radius(prop: Dictionary) -> float:
	return 14.0 * EnvDressing.draw_scale(prop)

# Seed and day alone decide it, so host and guest agree.
static func _drawn_today(day: int) -> void:
	_today_day = day
	_today.clear()
	for prop: Dictionary in EnvScatter.seasonal_props(_world, day):
		if DrawnPaths.on_dealt_path(prop.at, EnvScatter.path_gap(prop.model, float(prop.scale))):
			continue
		var bucket := Vector2i((prop.at / 8.0).floor())
		_today.get_or_add(bucket, []).append(Vector3(prop.at.x, prop.at.y, _season_radius(prop)))

static func _room(at: Vector2, reach: float, day: int) -> bool:
	if day != _today_day:
		_drawn_today(day)
	var bucket := Vector2i((at / 8.0).floor())
	# OuterFill indexes the scaled SurfaceScatter and EnvScatter rolls here.
	for other: Vector3 in _ground.occupied.get(bucket, []):
		if not _reserved.has(other) and at.distance_to(Vector2(other.x, other.y)) < reach + other.z:
			return false
	for index: int in _ground.near.get(bucket, []):
		var piece := _ground.pieces[index]
		if at.distance_to(piece.at) < reach + piece.radius:
			return false
	for z: int in range(-1, 2):
		for x: int in range(-1, 2):
			var cell := bucket + Vector2i(x, z)
			for p: Vector3 in _today.get(cell, []):
				if at.distance_to(Vector2(p.x, p.y)) < reach + p.z:
					return false
			for p: Vector4 in _circles.get(cell, []):
				if p.w > 0 and EnvScatter.season_for_day(day) == &"winter":
					continue
				if at.distance_to(Vector2(p.x, p.y)) < reach + p.z:
					return false
			for rock: Dictionary in _rocks.get(cell, []):
				if _rock_gap(at, rock.at, rock.size) < reach:
					return false
	return true

# A column also hides the ground behind it. Each metre up moves its
# silhouette one metre along both axes, away from the fixed camera.
static func _rock_gap(at: Vector2, center: Vector2, size: Vector3) -> float:
	var half := Vector2(size.x, size.z) * 0.5
	var delta := center - at
	var low := delta - half
	var high := delta + half
	var closest := (maxf(low.x, low.y) + minf(high.x, high.y)) * 0.5
	var top := maxf(0.0, size.y + Terrain.height(center, {}, true) - Terrain.height(at, {}, true))
	return ((delta - Vector2.ONE * clampf(closest, 0, top)).abs() - half).max(Vector2.ZERO).length()
