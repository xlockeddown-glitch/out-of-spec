extends RefCounted

const GAP_M := 0.3
static var _world: int
static var _day: int
static var _ground: FarmBorders.Taken
static var _circles: Dictionary[Vector2i, Array] = {}
static var _rocks: Dictionary[Vector2i, Array] = {}
static var _orders: Dictionary[Vector2, Array] = {}

# Keep the original order within each group. Player work can still rule out
# any of these cells, but never changes which ones have room around them.
static func order(world: int, day: int, slot: int, sites: Array[Vector2], count: int, radius: float) -> Array[Vector2]:
	if _ground == null or _world != world:
		_index(world)
	if day != _day:
		_day = day
		_orders.clear()
	var key := Vector2(slot, radius)
	if not _orders.has(key):
		var clear: Array[Vector2] = []
		var crowded: Array[Vector2] = []
		var hidden: Array[Vector2] = []
		var reach := radius + GAP_M
		for i: int in range(slot, sites.size(), count):
			var at := sites[i]
			if _room(at, reach, day):
				clear.append(at)
			else:
				# With no room to spare, a crowded spot beats one under a rock.
				(hidden if _under_rock(at, reach) else crowded).append(at)
		clear.append_array(crowded)
		clear.append_array(hidden)
		clear.make_read_only()
		_orders[key] = clear
	return _orders[key]

# Add the dressing missing from the ground's scatter buckets once per farm.
static func _index(world: int) -> void:
	_ground = FarmBorders.open_ground(world)
	_world = world
	_orders.clear()
	_circles.clear()
	_rocks.clear()
	for piece: Dictionary in MapFillNear.layout(world):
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

static func _room(at: Vector2, reach: float, day: int) -> bool:
	var bucket := Vector2i((at / 8.0).floor())
	# OuterFill indexes the scaled SurfaceScatter and EnvScatter rolls here.
	for other: Vector3 in _ground.occupied.get(bucket, []):
		if at.distance_to(Vector2(other.x, other.y)) < reach + other.z:
			return false
	for index: int in _ground.near.get(bucket, []):
		var piece := _ground.pieces[index]
		if at.distance_to(piece.at) < reach + piece.radius:
			return false
	for z: int in range(-1, 2):
		for x: int in range(-1, 2):
			var cell := bucket + Vector2i(x, z)
			for p: Vector4 in _circles.get(cell, []):
				if p.w > 0 and EnvScatter.season_for_day(day) == &"winter":
					continue
				if at.distance_to(Vector2(p.x, p.y)) < reach + p.z:
					return false
	return not _under_rock(at, reach)

static func _under_rock(at: Vector2, reach: float) -> bool:
	var bucket := Vector2i((at / 8.0).floor())
	for z: int in range(-1, 2):
		for x: int in range(-1, 2):
			for rock: Dictionary in _rocks.get(bucket + Vector2i(x, z), []):
				if _rock_gap(at, rock.at, rock.size) < reach:
					return true
	return false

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
