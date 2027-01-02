class_name SpiderDish
extends Node3D
## What SpiderCare shows in one tank: her water dish with its level, a roach walking about, and the
## spider when she feels it, turns, pounces, eats and goes back; or when she waits by a dry dish. Hung
## in the tank beside what is there. Drawn from GameState.spider_care and the clock alone, so every
## player sees the same. It moves only the model inside the tarantula's node: where she stands and
## how she sulks stay Terrarium's.
##
## Places are in the tank model's own voxels from the middle of its floor. Everything here is a
## [PLACEHOLDER].

## The dish's middle, how near its edge she comes, and the roach's way about, clear of the hide, the plants
## and her usual spot. It is caught where that begins. DEEP is the home with the dug burrow.
const PLACE: Dictionary = { "dish": Vector2(-3.5, 2.0), "edge": -2.0,
	"way": [Vector2(4.3, 1.6), Vector2(4.5, -2.2), Vector2(0.0, -2.4)] }
const PLACE_DEEP: Dictionary = { "dish": Vector2(-4.4, 1.9),
	"way": [Vector2(4.4, 2.4), Vector2(4.4, -2.2), Vector2(1.2, -2.4)] }
## The home with the slab of bark: the roach stays in front of it, between the dish and a hide (HomeDecor).
const PLACE_TREE: Dictionary = { "dish": Vector2(-3.5, 2.0), "edge": -2.0,
	"way": [Vector2(1.1, 2.1), Vector2(0.0, 2.3), Vector2(-1.2, 1.7)] }
const DISH_R: float = 1.4
const DISH_H: float = 0.75
const STONE := Color(0.62, 0.6, 0.56)
const WATER := Color(0.42, 0.66, 0.86)
const SHELL := Color(0.2, 0.1, 0.05)
const WING := Color(0.45, 0.24, 0.1)
## A roach against her leg span: a real one is about a quarter.
const ROACH: float = 0.3
## Days it takes over its way, one way.
const WALK_DAYS: float = 0.028
## How much of its way it keeps to with a climber above it, a burrow there, or a spider sulking in the corner.
const SHORT_WAY: float = 0.3
## She begins to turn this long before she pounces.
const TURN_DAYS: float = 0.0035
## A meal taken longer ago than this was missed: nothing is played. It is a little under an hour.
const MISSED_DAYS: float = 0.04
## Seconds: the pounce (or the walk over, with reduced effects), the meal, and the way back.
const POUNCE_S: float = 0.32
const WALK_S: float = 1.2
const EAT_S: float = 3.2
const BACK_S: float = 1.6
## How high she jumps, how far short of the roach she lands and how near the glass her middle
## comes, in her leg spans.
const JUMP: float = 0.3
const SHORT_OF: float = 0.28
const FROM_GLASS: float = 0.53
## Seconds to go and sit by the dish, and back.
const DISH_S: float = 1.8
const LOOK_S: float = 0.25

## "main" or a species id (SpiderCare).
var tank: String = SpiderCare.MAIN

var _glass: ModelSlot
var _terrarium: Terrarium
var _body: Node3D
var _climbs: bool = false
## Her burrow's mouth is at the end of the roach's way.
var _digs: bool = false
var _span: float = 0.0
var _spot: Dictionary
var _bowl := Node3D.new()
var _water := MeshInstance3D.new()
var _roach: Node3D
var _until_look: float = 0.0
## When the roach in with her is taken, or -1.0.
var _eats: float = -1.0
## Seconds since she pounced, or -1.0.
var _strike: float = -1.0
var _by_dish: bool = false
var _dish_way: float = 0.0
var _first: bool = true
## Her model's own place in its node, kept while it is moved.
var _rest: Transform3D
var _moved: bool = false


## Hangs one in `home`, a Terrarium or a DisplayTank that is already in the scene.
static func hang(home: Node3D, tank_key: String) -> SpiderDish:
	var out := SpiderDish.new()
	out.name = "SpiderDish"
	out.tank = tank_key
	home.add_child(out)
	return out


## One little beetle. The feeder box and all the tanks share this drawing.
static func roach() -> Node3D:
	var out := Node3D.new()
	out.name = "Roach"
	RoundKit.node(out, "Beetle", "feeder_beetle", _beetle)
	return out


static func _beetle(k: RoundKit) -> void:
	k.ball(Vector3(0.44, 0.19, 0.8), SHELL, Vector3(0, 0.156, 0.08))
	k.ball(Vector3(0.343, 0.208, 0.31), WING, Vector3(0, 0.168, -0.318))
	for side: float in [-1.0, 1.0]:
		# Two wing covers with a dark seam down the back.
		k.ball(Vector3(0.228, 0.186, 0.69), WING, Vector3(side * 0.093, 0.219, 0.102),
				Vector3(-2, 0, -side * 13), 12)
		k.ball(Vector3.ONE * 0.081, SHELL, Vector3(side * 0.092, 0.239, -0.389), Vector3.ZERO, 6)
		# Round tips and six slipper feet, tucked into the shell.
		k.ball(Vector3(0.038, 0.038, 0.405), SHELL, Vector3(side * 0.14, 0.183, -0.591),
				Vector3(8, -side * 23, 0), 6)
		k.ball(Vector3.ONE * 0.073, WING, Vector3(side * 0.216, 0.21, -0.76), Vector3.ZERO, 6)
		for i: int in 3:
			k.lathe([Vector2(0, -0.185), Vector2(0.043, -0.15), Vector2(0.05, 0),
					Vector2(0.043, 0.15), Vector2(0, 0.185)], [SHELL],
					Vector3(side * 0.237, 0.127, -0.12 + 0.2 * i), Vector3(0, side * (1 - i) * 24, side * 101), 8)


static func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.material_override = _paint(color)
	part.position = at
	parent.add_child(part)
	return part


static func _paint(color: Color) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = color
	out.roughness = 0.85
	return out


func _ready() -> void:
	_glass = get_parent().get_node("TankModel") as ModelSlot
	_terrarium = get_parent() as Terrarium
	_body = _terrarium._model if _terrarium != null else get_parent().get_node("SpiderModel") as Node3D
	_spot = place_in(_glass)
	_climbs = TankRoom.habit_of(SpiderCare.species_of(GameState, tank)) == TankRoom.Habit.TREE
	_digs = TankRoom.habit_of(SpiderCare.species_of(GameState, tank)) == TankRoom.Habit.BURROW
	_span = TankRoom.leg_span(_body)
	_build_dish()
	_roach = roach()
	_roach.scale = Vector3.ONE * _span * ROACH
	_roach.visible = false
	add_child(_roach)
	_look()


func _build_dish() -> void:
	var size: float = _glass.model_scale * minf(_glass.scale.x, _glass.scale.z)
	_bowl.name = "WaterDish"
	_bowl.position = _at(_spot["dish"])
	var wall := RoundKit.node(_bowl, "Stone", "spider_stoneware", TankCareArt.bowl.bind(STONE))
	wall.scale = Vector3.ONE * size
	_water.name = "Water"
	_water.mesh = RoundKit.made("spider_water", TankCareArt.pool.bind(WATER))
	_bowl.add_child(_water)
	add_child(_bowl)


## The water follows the sloping inside wall. A dry dish shows the bare stone.
func _show_level(level: float) -> void:
	_water.visible = level > 0.0
	var size: float = _glass.model_scale * minf(_glass.scale.x, _glass.scale.z)
	_water.position.y = size * lerpf(0.19, 0.62, level)
	var radius: float = size * lerpf(0.92, 1.16, level)
	_water.scale = Vector3(radius, size, radius)


## A place on the tank's floor, in this tank's metres.
static func place_in(glass: ModelSlot) -> Dictionary:
	if TankRoom.is_deep(glass):
		return PLACE_DEEP
	return PLACE_TREE if TankRoom.is_tree(glass) else PLACE


func _at(spot: Vector2, up: float = 0.0) -> Vector3:
	var scaled: Vector3 = _glass.scale.abs() * _glass.model_scale
	return _glass.position + Vector3(spot.x * scaled.x, TankRoom.floor_y(_glass) + up, spot.y * scaled.z)


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = LOOK_S
		_look()
	_follow_meal()
	_move_roach()
	_move_her(delta)


## What changes slowly: the level, and whether she waits by the dish.
func _look() -> void:
	_bowl.visible = SpiderCare.lives_here(GameState, tank)
	_show_level(SpiderCare.water_level(GameState))
	_by_dish = _bowl.visible and SpiderCare.is_waiting_by_dish(GameState, tank)


func in_sight() -> bool:
	return _body != null and _body.is_visible_in_tree()


## True from her jump until she lands on the roach. The closer look holds its aim for it.
func pouncing() -> bool:
	return _strike >= 0.0 and _strike < _over_s()


## The roach in with her while it is to be seen, or null.
func roach_seen() -> Node3D:
	return _roach if _roach != null and _roach.is_visible_in_tree() else null


func _sulks() -> bool:
	return _terrarium != null and _terrarium._sulk > 0.0


## Keeps the hour she eats, and starts the pounce when it comes. The farm drops the meal in the same
## moment, so it is remembered here. Hidden after her molt, she takes it with nobody looking.
func _follow_meal() -> void:
	var now: float = GameClock.elapsed_days
	var planned: float = float(GameState.spider_care.get("eats", {}).get(tank, -1.0))
	if planned > now:
		_eats = planned
	elif _eats >= 0.0:
		if now >= _eats and now - _eats < MISSED_DAYS and in_sight():
			_strike = 0.0
		_eats = -1.0


# --- The roach -------------------------------------------------------------------

## A point `part` (0.0 to 1.0) along its way.
func _on_way(part: float) -> Vector2:
	var way: Array = _spot["way"]
	var whole: float = 0.0
	for i: int in way.size() - 1:
		whole += (way[i] as Vector2).distance_to(way[i + 1])
	var left: float = whole * part
	for i: int in way.size() - 1:
		var leg: float = (way[i] as Vector2).distance_to(way[i + 1])
		if left <= leg:
			return (way[i] as Vector2).lerp(way[i + 1], left / leg)
		left -= leg
	return way[-1]


## Back and forth along its way, with a rest at each end; at 0.0 days it is where the way begins.
func _roach_part(days: float) -> float:
	var there: float = pingpong(days / WALK_DAYS, 1.0)
	return smoothstep(0.0, 1.0, there) * (SHORT_WAY if _climbs or _digs or _sulks() else 1.0)


func _move_roach() -> void:
	var now: float = GameClock.elapsed_days
	var days: float = -1.0
	if _eats > now:
		days = _eats - now
	elif SpiderCare.has_loose(GameState, tank):
		days = fmod(now, 1.0)
	# In the pounce it is there until she lands on it.
	_roach.visible = days >= 0.0 or (_strike >= 0.0 and _strike < _over_s())
	if not _roach.visible:
		return
	var here: Vector2 = _on_way(_roach_part(maxf(days, 0.0)))
	_roach.position = _at(here)
	if days < 0.0:
		return
	# It faces where it is a moment from now: toward the start for a meal, onward for a loose one.
	var next: Vector2 = _on_way(_roach_part(maxf(days + (-0.0004 if _eats > now else 0.0004), 0.0)))
	var way: Vector3 = _at(next) - _at(here)
	if way.length() > 0.0001:
		_roach.rotation.y = atan2(-way.x, -way.z)


# --- Her -------------------------------------------------------------------------

func _over_s() -> float:
	return WALK_S if GameSettings.reduced_effects() else POUNCE_S


## Keeps a spot far enough from the glass for her legs.
func _inside(spot: Vector3) -> Vector3:
	var half: Vector3 = TankRoom.inside(_glass) / 2.0 - Vector3.ONE * _span * FROM_GLASS
	var off: Vector3 = spot - _glass.position
	return _glass.position + Vector3(clampf(off.x, -half.x, half.x), off.y, clampf(off.z, -half.z, half.z))


## Flat on the floor at `spot`, facing `to`, at the size `like` has.
static func _stand(spot: Vector3, to: Vector3, like: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(spot.x - to.x, spot.z - to.z)).scaled_local(like), spot)


static func _between(a: Transform3D, b: Transform3D, w: float) -> Transform3D:
	return a if w <= 0.0 else b if w >= 1.0 else a.interpolate_with(b, w)


func _move_her(delta: float) -> void:
	if _strike >= 0.0:
		_strike += delta
		if _strike >= _over_s() + EAT_S + BACK_S or not in_sight():
			_strike = -1.0
	var to_dish: float = 1.0 if _by_dish and not _sulks() and in_sight() and not _in_bed() else 0.0
	if GameSettings.reduced_effects() or _first:
		_dish_way = to_dish
	_first = false
	_dish_way = move_toward(_dish_way, to_dish, delta / DISH_S)
	var turn: float = clampf(1.0 - (_eats - GameClock.elapsed_days) / TURN_DAYS, 0.0, 1.0) if _eats >= 0.0 and in_sight() and not _climbs else 0.0
	if _dish_way == 0.0 and _strike < 0.0 and turn == 0.0:
		if _moved:
			_moved = false
			_body.transform = _rest
			_walks(0.0, true)
		return
	if not _moved:
		_moved = true
		_rest = _body.transform
	var node: Transform3D = _terrarium.tarantula.transform if _terrarium != null else Transform3D.IDENTITY
	var at: Transform3D = node * _rest
	var size: Vector3 = at.basis.get_scale()
	var walks: float = 0.0
	if _dish_way > 0.0:
		at = _between(at, _dish_side(at.origin, size), smoothstep(0.0, 1.0, _dish_way))
		walks = 0.0 if _dish_way == 1.0 or _dish_way == to_dish else 1.0
	var prey: Vector3 = _at((_spot["way"] as Array)[0])
	var floor_spot := Vector3(at.origin.x, _at(Vector2.ZERO).y, at.origin.z)
	if _strike >= 0.0:
		var over: float = _over_s()
		var land: Vector3 = _inside(prey - floor_spot.direction_to(prey) * _span * SHORT_OF)
		var there: Transform3D = _stand(land, prey, size)
		if _strike < over:
			var way: float = _strike / over
			at = _between(_stand(floor_spot, prey, size) if not _climbs else at, there, way)
			if not GameSettings.reduced_effects():
				at.origin.y += sin(PI * way) * _span * JUMP
			walks = 1.0
		elif _strike < over + EAT_S:
			at = there
			# Small, slow nods over her dinner.
			at.origin.y += absf(sin((_strike - over) * 5.0)) * _span * 0.02
		else:
			at = _between(there, at, smoothstep(0.0, 1.0, (_strike - over - EAT_S) / BACK_S))
			walks = 1.0
	elif turn > 0.0:
		at = _between(at, _stand(at.origin, prey, size), smoothstep(0.0, 1.0, turn))
		walks = 0.4 if turn < 1.0 else 0.0
	_body.transform = node.affine_inverse() * at
	_walks(walks, false)
	PlushSpider.walk(_body, walks, false, _dish_way == 1.0 and _strike < 0.0, _strike >= _over_s() and _strike < _over_s() + EAT_S)


## Down in her burrow's bedroom by day: a dry dish waits until she comes up. Once up she stays by it.
func _in_bed() -> bool:
	if not TankRoom.is_deep(_glass):
		return false
	var node: Transform3D = _terrarium.tarantula.transform if _terrarium != null else Transform3D.IDENTITY
	return (node * (_rest if _moved else _body.transform)).origin.y < _at(Vector2.ZERO).y - _span * 0.5


## On the floor beside her dish, looking at it. The mouth of a dug burrow is right beside the dish: from there
## she only turns to it, or she would stand on air. She turns half to the front glass as well, so a closer
## look sees her face and not her back.
func _dish_side(from: Vector3, size: Vector3) -> Transform3D:
	var dish: Vector3 = _at(_spot["dish"])
	if TankRoom.is_deep(_glass):
		var front: Vector3 = (_at(Vector2(0.0, 1.0)) - _at(Vector2.ZERO)).normalized()
		return _stand(from, dish + front * (dish - from).length(), size)
	var spot: Vector3 = _at(Vector2(_spot["edge"], (_spot["dish"] as Vector2).y))
	spot = _inside(spot + Vector3(_span * 0.5, 0.0, 0.0))
	return _stand(spot, dish, size)


## A rig's own legs go with her. It looks about by itself only while nothing else moves it.
func _walks(speed: float, idles: bool) -> void:
	var rig := _body as TarantulaRig
	if rig != null:
		rig.pace = speed
		rig.idles = idles and not _sulks()
	# A plush one is told plainly: her sulk stops her looking about by itself, and ends by itself.
	PlushSpider.walk(_body, speed, idles)
