class_name FarmBorders
extends FarmEdges
## Where two biomes meet inside the land (slice 504): stones of both kinds lie across the
## border and thin out over some metres, with low drifts of earth along it. The step in the ground itself is
## drawn by the ground's shader. Drawn only, like OuterFill's pieces: nothing here has a body, so walking,
## driving, digging and building stay as they are, and a stone goes when its ground is dug or built on.
## It has its own random numbers and reads the other layouts without changing them.

## [PLACEHOLDER] Its own random numbers.
const BORDER_SALT: int = 504
## The border is looked for on points this far apart, and each find is this many places.
const LOOK_M: int = 4
## [PLACEHOLDER] How many in a hundred of those places have a group of stones, and a drift.
const PLACES: int = 2
const GROUPS: int = 34
const DRIFTS: int = 44
## [PLACEHOLDER] Half widths of a group's first stone, of its others and of the small loose ones.
const FIRST_M := Vector2(0.48, 0.85)
const OTHER_M := Vector2(0.18, 0.42)
const LOOSE_M := Vector2(0.09, 0.24)
const LOOSE: int = 3
## Stones up to this half width may lie where only big things are kept off, such as beside a road.
const SMALL_M: float = 0.32
## How far from the border the loose ones go, and how soon the other side's kind runs out.
const SPREAD_M: float = 6.5
const FOREIGN_M: float = 3.0
## Stones from this half width up are something a wheel track goes round (StoryTracks.SMALL_M).
const BIG_M: float = 0.5
## Nothing stands on the old glass house's ground.
const HOUSE_AT := Vector2(94.0, 64.0)
const HOUSE_CLEAR_M: float = 10.0
const NEAR_M: float = 4.0
const FINGER_LOBES: int = 24

static var _drift_mesh: ArrayMesh
static var _pebble_mesh: ArrayMesh
## The last farm's layout, and what it was worked out from (OuterFill.made_from).
static var _made: Array = []
static var _made_laid: Dictionary[String, Array] = {}

var stones: Array[Dictionary] = []
var drifts: Array[Dictionary] = []
var _stones_drawn: MultiMesh
var _pebbles_drawn: MultiMesh
## `stones` has the ones drawn as a boulder first, and this many of them.
var _large: int = 0
var _drifts_drawn: MultiMesh
## The frost and grit blown across the border by the ice pad (slice 552), drawn after the small stones.
static var _made_fingers: Array[Dictionary] = []
var _fingers: Array[Dictionary] = []


static func install(world: Node, ground: TerrainGround) -> void:
	var borders := FarmBorders.new()
	borders.name = "FarmBorders"
	borders._ground = ground
	world.add_child(borders)


## Drops the kept layout (SurfaceScatter.forget_props).
static func forget_layout() -> void:
	_made = []
	_ground_key = []
	_open_ground = null


## Places on the borders, LOOK_M apart: `at`, and `over`, the way across.
static func crossings() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var last: int = Terrain.HALF_M / LOOK_M - 1
	var above: Array[StringName] = []
	for z: int in range(-last, last + 1):
		var row: Array[StringName] = []
		for x: int in range(-last, last + 1):
			var at := Vector2(x, z) * LOOK_M
			var here: StringName = BiomeData.biome_at(at)
			if not row.is_empty() and row[-1] != here:
				out.append({"at": _between(at + Vector2.LEFT * LOOK_M, at), "over": Vector2.RIGHT})
			if not above.is_empty() and above[row.size()] != here:
				out.append({"at": _between(at + Vector2.UP * LOOK_M, at), "over": Vector2.DOWN})
			row.append(here)
		above = row
	return out


## Where the border crosses the way from `from` to `to`.
static func _between(from: Vector2, to: Vector2) -> Vector2:
	var here: StringName = BiomeData.biome_at(from)
	for i: int in 3:
		var middle: Vector2 = (from + to) * 0.5
		if BiomeData.biome_at(middle) == here:
			from = middle
		else:
			to = middle
	return (from + to) * 0.5


## What stands on the land already, asked once for a layout.
class Taken:
	var dressing: Dictionary[Vector2i, bool] = {}
	var kept: Dictionary[Vector2i, bool]
	var blocked: Dictionary[Vector2i, bool]
	var occupied: Dictionary[Vector2i, Array]
	var near: Dictionary[Vector2i, Array]
	var pieces: Array[Dictionary]
	var border_stones: Array[Dictionary] = []
	var boxes: Array[Rect2] = []
	## Those of `boxes` near each square of 8 m.
	var near_boxes: Dictionary[Vector2i, Array] = {}
	# Border stones use a single stream. Check trails after the last roll.
	var defer_walks: bool = false
	var far_from_paths: Dictionary[Vector2i, bool] = {}
	var open: Dictionary[Vector2i, bool] = {}
	var own: Dictionary[Vector2i, Array] = {}
	var stands: Dictionary[Vector2i, Array] = {}

	func _init(world_seed: int, clear: Dictionary[Vector2i, bool], fill: OuterFill, things: Array[Dictionary]) -> void:
		kept = clear.duplicate()
		kept.merge(SurfaceScatter.lab_quarter_blocked())
		kept.merge(EnvScatter.reserved_cells(world_seed))
		SurfaceScatter._mark_footprints(kept, BasaltDressing.landmark_footprints())
		for thing: Dictionary in things:
			var half: Vector2 = thing["half"]
			var low := Vector2i(((thing["at"] - half) / 8.0).floor())
			var high := Vector2i(((thing["at"] + half) / 8.0).floor())
			for z: int in range(low.y, high.y + 1):
				for x: int in range(low.x, high.x + 1):
					stands.get_or_add(Vector2i(x, z), []).append(thing)
		blocked = fill._blocked
		occupied = fill._occupied
		near = fill._near
		pieces = fill.pieces
		boxes.append_array(FrostDressing.rolled_footprints(world_seed).values())
		boxes.append_array(WonkyColony.footprints())
		for feet: Dictionary in [MaybeShed.landmark_footprints(), ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(),
				GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(), QuietHouseDoor.landmark_footprints(),
				QuillShip.landmark_footprints(), {"yard": GroundfallCamp.YARD}]:
			boxes.append_array(feet.values())
		var boulders: Dictionary[StringName, Vector2] = FarmBoulders.layout(world_seed)
		for id: StringName in boulders:
			boxes.append(Rect2(boulders[id], Vector2.ZERO).grow_individual(FarmBoulders.half_size(id).x, FarmBoulders.half_size(id).y,
				FarmBoulders.half_size(id).x, FarmBoulders.half_size(id).y))

	func cell_open(cell: Vector2i) -> bool:
		if not open.has(cell):
			open[cell] = FarmEdges._cell_open(cell, kept)
		return open[cell]

	## Whether a piece `reach` wide may lie at `at`.
	func is_free(at: Vector2, reach: float, cells: Dictionary[Vector2i, bool]) -> bool:
		for cell: Vector2i in cells:
			if (reach > SMALL_M * 1.2 and blocked.has(cell)) or not cell_open(cell):
				return false
		return clear_of_things(at, reach)

	## The same without the cells that are only kept clear of scenery: people can stand on those.
	func clear_of_things(at: Vector2, reach: float) -> bool:
		if maxf(absf(at.x), absf(at.y)) + reach > Terrain.HALF_M - 1.0 or at.distance_to(HOUSE_AT) < HOUSE_CLEAR_M + reach:
			return false
		var bucket := Vector2i((at / 8.0).floor())
		for other: Vector3 in occupied.get(bucket, []):
			if at.distance_to(Vector2(other.x, other.y)) < reach + other.z:
				return false
		for i: int in near.get(bucket, []):
			if at.distance_to(pieces[i]["at"]) < reach + float(pieces[i]["radius"]):
				return false
		for z: int in range(-1, 2):
			for x: int in range(-1, 2):
				for thing: Dictionary in stands.get(bucket + Vector2i(x, z), []):
					if ((at - thing["at"]).abs() - thing["half"] * 1.12).max(Vector2.ZERO).length() < reach:
						return false
		if not near_boxes.has(bucket):
			var square := Rect2(Vector2(bucket) * 8.0, Vector2.ONE * 8.0).grow(3.0)
			near_boxes[bucket] = boxes.filter(func(box: Rect2) -> bool: return square.intersects(box, true))
		for box: Rect2 in near_boxes[bucket]:
			if at.distance_to(at.clamp(box.position, box.end)) < reach + 0.5:
				return false
		if WestRiver.shore_m(at) < reach + 1.0 or PuckerLake.reserved(at, reach + 0.5) or PuckerLake.barren(at):
			return false
		if Terrain._out(at, Terrain.WASH_AT, Terrain.WASH_RADII + Vector2.ONE * (reach + 0.5)) < 1.0 or Terrain.is_deep(at, true):
			return false
		if not far_from_paths.has(bucket):
			far_from_paths[bucket] = not OuterFill.on_drawn_path((Vector2(bucket) + Vector2.ONE * 0.5) * 8.0, 8.0)
		return far_from_paths[bucket] or not OuterFill._on_path(at, reach + 0.6, not defer_walks)

	## Whether it also stands clear of the stones laid before it.
	func has_room(at: Vector2, reach: float) -> bool:
		for other: Vector3 in own.get(Vector2i((at / NEAR_M).floor()), []):
			if at.distance_to(Vector2(other.x, other.y)) < 0.9 * (reach + other.z):
				return false
		return true

	func take(at: Vector2, reach: float) -> void:
		var middle := Vector2i((at / NEAR_M).floor())
		for z: int in range(-1, 2):
			for x: int in range(-1, 2):
				own.get_or_add(middle + Vector2i(x, z), []).append(Vector3(at.x, at.y, reach))


## Keep just the layout data, so daily placement needs no scene or live farm.
static var _ground_key: Array = []
static var _open_ground: Taken


## Whether open_ground() can answer at once. Laying a farm's ground takes a second or two, so a page asks this first.
static func ground_known(world_seed: int) -> bool:
	return OuterFill.same_farm(OuterFill.made_from(world_seed), _ground_key)


static func open_ground(world_seed: int) -> Taken:
	var key: Array = OuterFill.made_from(world_seed)
	if OuterFill.same_farm(key, _ground_key):
		return _open_ground
	var fill := OuterFill.new()
	fill.layout(world_seed)
	var clear := keep_clear(world_seed)
	var things := anchors(world_seed, fill.pieces)
	var borders := _made_laid if OuterFill.same_farm(key, _made) else layout(world_seed, clear, fill, things)
	clear.merge(SurfaceScatter.keep_clear(world_seed))
	var dressing: Dictionary[Vector2i, bool] = {}
	for stone: Dictionary in borders.stones:
		SurfaceScatter._mark_circle(dressing, stone.at, maxf(stone.size.x, stone.size.z) * 1.2)
		SurfaceScatter._mark_circle(clear, stone.at, maxf(stone.size.x, stone.size.z))
	for piece: Dictionary in MapFillNear.rolled_layout(world_seed):
		SurfaceScatter._mark_circle(dressing, piece.at, piece.radius)
		SurfaceScatter._mark_circle(clear, piece.at, piece.radius + (5.0 if piece.place != &"" else 0.0))
	for piece: Dictionary in fill.pieces:
		if piece.site != "":
			SurfaceScatter._mark_circle(clear, piece.at, 5.0 + piece.radius)
	for home: String in WildAnimals.HOME_SPOTS:
		var spot: Vector3 = WildAnimals.HOME_SPOTS[home]
		for at: Vector3 in [spot, spot + WildAnimals.FIND_OFFSETS[home]]:
			SurfaceScatter._mark_circle(clear, Vector2(at.x, at.z), 7.0)
	for door: Vector3 in BigScatter.surface_ways_in():
		SurfaceScatter._mark_circle(clear, Vector2(door.x, door.z), 7.0)
	for at: Vector2 in [LarderWing.PAD_CRATE_AT, Shuttle.TERMINAL_AT, RoadLandmarks.CANYON_AT]:
		SurfaceScatter._mark_circle(clear, at, 7.0)
	for at: Vector2 in PathNetwork.entrances():
		SurfaceScatter._mark_circle(clear, at, 7.0)
	for id: StringName in BiomeData.ids():
		SurfaceScatter._mark_circle(clear, BiomeData.marker(id), 5.0)
	_open_ground = Taken.new(world_seed, clear, fill, things)
	_open_ground.dressing = dressing
	_open_ground.border_stones = borders.stones
	# Include later sites even before their story opens. Opening a door cannot move a find.
	for feet: Dictionary in [ColonyRuin.landmark_footprints(), FarmYard.landmark_footprints(), SurveyPins.landmark_footprints(),
			BurrowEndDoor.landmark_footprints(), LandingDressing.landmark_footprints(), LabQuarterDressing.landmark_footprints(),
			FrostDressing.landmark_footprints(), RelayArchLandmarks.landmark_footprints(), BasaltDressing.landmark_footprints(),
			Structures.Lots.footprints(), UmbraCamp.landmark_footprints(), CupboardCrack.landmark_footprints(), SnowBank.landmark_footprints(), {"SnowPlay": SnowPlay.PATCH.grow(2)}]:
		_open_ground.boxes.append_array(feet.values())
	_open_ground.boxes.append_array([SticksBridge.footprint(), HonestyTin.FOOTPRINT, RobotStand.FOOTPRINT, LinBasketProp.footprint(), ProjectBoard.footprint(), Footbridge.footprint()])
	for id: String in StationGifts.ids():
		for part: Dictionary in StationGifts.parts(id):
			_open_ground.boxes.append(StationGifts.footprint(part))
	for foot: Rect2 in _open_ground.boxes:
		SurfaceScatter._mark_box(_open_ground.kept, foot.get_center(), foot.size * 0.5 + Vector2.ONE * 5.0)
	fill.free()
	_ground_key = key
	return _open_ground


## The ground a piece lies on, and what it hides from the camera, which looks from +x and +z.
static func _cells(at: Vector2, reach: float, tall: float) -> Dictionary[Vector2i, bool]:
	var cells: Dictionary[Vector2i, bool] = {}
	SurfaceScatter._mark_circle(cells, at, reach + 0.05)
	# A pebble hides next to nothing.
	if tall > 0.3:
		SurfaceScatter._mark_circle(cells, at - Vector2.ONE * 0.6 * tall, reach)
	return cells


## `stones`: `at`, `size` (half widths and height), `kind` (whose rock), `turn`, `tone` and `cells`.
## `drifts`: `at`, `turn`, `scale` and `cells`.
static func layout(world_seed: int, clear: Dictionary[Vector2i, bool], outer: OuterFill, things: Array[Dictionary]) -> Dictionary[String, Array]:
	var laid: Array[Dictionary] = []
	var earth: Array[Dictionary] = []
	var taken := Taken.new(world_seed, clear, outer, things)
	taken.defer_walks = true
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([BORDER_SALT, world_seed])
	var found: Array[Dictionary] = crossings()
	for i: int in found.size() * PLACES:
		var place: Dictionary = found[i / PLACES]
		var along: Vector2 = (place["over"] as Vector2).orthogonal()
		var at: Vector2 = place["at"] + along * (i % PLACES + dice.randf() - PLACES * 0.5) * LOOK_M / PLACES
		if dice.randf() * 100.0 < GROUPS:
			var seat: Vector2 = at + (place["over"] as Vector2) * lerpf(-2.2, 2.2, dice.randf())
			var first: float = lerpf(FIRST_M.x, FIRST_M.y, pow(dice.randf(), 1.3))
			var stood: bool = _stone(laid, taken, dice, seat, first)
			if not stood:
				first = SMALL_M
				stood = _stone(laid, taken, dice, seat, first)
			if stood:
				var turn: float = TAU * dice.randf()
				for n: int in range(1, 3 + roundi(2.0 * dice.randf())):
					var size: float = lerpf(OTHER_M.x, minf(OTHER_M.y, 0.8 * first), dice.randf())
					_stone(laid, taken, dice, seat + Vector2.from_angle(turn + 1.7 * n) * (first + size * lerpf(1.0, 2.2, dice.randf())), size)
		for n: int in range(10, 10 + LOOSE):
			var away: float = SPREAD_M * pow(dice.randf(), 1.5)
			_stone(laid, taken, dice, at + Vector2.from_angle(TAU * dice.randf()) * away,
				lerpf(LOOSE_M.x, LOOSE_M.y, dice.randf()))
		if dice.randf() * 100.0 < DRIFTS:
			var scale: float = lerpf(0.75, 1.3, dice.randf())
			var cells: Dictionary[Vector2i, bool] = _cells(at, 1.3 * scale, 0.35 * scale)
			if taken.is_free(at, 1.3 * scale, cells):
				var over: Vector2 = _over(at)
				earth.append({"at": at, "turn": atan2(over.x, over.y) + 0.6 * (dice.randf() - 0.5), "scale": scale, "cells": cells.keys()})
	laid = laid.filter(func(s: Dictionary) -> bool: return not DrawnPaths.on_drawn_path(s.at, 1.2 * s.size.x))
	earth = earth.filter(func(d: Dictionary) -> bool: return not DrawnPaths.on_drawn_path(d.at, 1.3 * d.scale))
	return {"stones": laid, "drifts": earth}


## The way out of the biome at `at` into the next one, from the ground round it.
static func _over(at: Vector2) -> Vector2:
	var here: StringName = BiomeData.biome_at(at)
	var sum := Vector2.ZERO
	for i: int in 12:
		var way := Vector2.from_angle(TAU * i / 12.0)
		if BiomeData.biome_at(at + way * 2.5) != here:
			sum += way
	return sum.normalized() if sum.length() > 0.1 else Vector2.RIGHT


static func _stone(out: Array[Dictionary], taken: Taken, dice: RandomNumberGenerator, at: Vector2, half: float) -> bool:
	if not taken.has_room(at, half) or not taken.cell_open(Terrain.cell_at(at)):
		return false
	var kind: StringName = BiomeData.biome_at(at)
	# On the border one in two is the other side's kind, and fewer further in.
	var other: StringName = BiomeData.biome_at(at + Vector2.from_angle(TAU * dice.randf()) * FOREIGN_M * 1.6)
	if other != kind and dice.randf() < 0.8:
		kind = other
	var size := Vector3(half, half * TALL[kind] * lerpf(0.7, 1.15, dice.randf()), half * lerpf(0.72, 1.0, dice.randf()))
	var reach: float = half * 1.2
	var cells: Dictionary[Vector2i, bool] = _cells(at, reach, size.y)
	if not taken.is_free(at, reach, cells):
		return false
	taken.take(at, half)
	out.append({"at": at, "size": size, "kind": kind, "turn": TAU * dice.randf(), "tone": lerpf(0.88, 1.12, dice.randf()),
		"cells": cells.keys()})
	return true


## The stones a wheel track goes round: place and half width.
func big_ones() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for stone: Dictionary in stones:
		if stone["size"].x >= BIG_M:
			out.append(Vector3(stone["at"].x, stone["at"].y, stone["size"].x))
	return out


func build(world_seed: int) -> void:
	for child: Node in get_children():
		child.free()
	_seed = world_seed
	_by_cell.clear()
	var now: Array = OuterFill.made_from(world_seed)
	if not OuterFill.same_farm(now, _made):
		_made_fingers = []
		_made_laid = _work_out(world_seed, _made_fingers)
		_made = now
	# Copies: what is written into them below stays out of the kept layout.
	var copied: Callable = func(piece: Dictionary) -> Dictionary: return piece.duplicate()
	var laid: Array = (_made_laid["stones"] as Array).map(copied)
	stones.assign(laid.filter(func(stone: Dictionary) -> bool: return stone["size"].x > SMALL_M))
	_large = stones.size()
	stones.append_array(laid.filter(func(stone: Dictionary) -> bool: return stone["size"].x <= SMALL_M))
	drifts.assign((_made_laid["drifts"] as Array).map(copied))
	for i: int in stones.size():
		var stone: Dictionary = stones[i]
		var at: Vector2 = stone["at"]
		var turn: float = stone["turn"]
		var lean := Basis(Vector3(cos(turn * 3.0), 0.0, sin(turn * 3.0)), LEAN)
		stone["pose"] = Transform3D(lean * Basis(Vector3.UP, turn).scaled_local(stone["size"]), Vector3(at.x, Terrain.height(at, {}, true), at.y))
		stone["colour"] = _colour(at, 1.0)
		stone["rock"] = rock_colour(stone["kind"], stone["tone"])
		_note(stone["cells"], i)
	for i: int in drifts.size():
		var drift: Dictionary = drifts[i]
		var at: Vector2 = drift["at"]
		drift["pose"] = Transform3D(_lie(at) * Basis(Vector3.UP, drift["turn"]).scaled(Vector3.ONE * float(drift["scale"])), Vector3(at.x, Terrain.height(at, {}, true), at.y))
		drift["colour"] = _colour(at, 1.03)
		_note(drift["cells"], stones.size() + i)
	_fingers.assign(_made_fingers.map(copied))
	for i: int in _fingers.size():
		var pose: Transform3D = _fingers[i]["pose"]
		_fingers[i]["colour"] = _colour(Vector2(pose.origin.x, pose.origin.z), 1.0)
		_note(_fingers[i]["cells"], stones.size() + drifts.size() + i)
	_stones_drawn = _draw("Stones", boulder_mesh(), _large, true)
	_pebbles_drawn = _draw("Pebbles", pebble_mesh(), stones.size() - _large + _fingers.size(), true)
	_drifts_drawn = _draw("Drifts", drift_mesh(), drifts.size())
	_refresh()


func _work_out(world_seed: int, extra: Array[Dictionary] = []) -> Dictionary[String, Array]:
	var outer: OuterFill = get_node_or_null("../OuterFill") as OuterFill
	var own_fill: bool = outer == null or outer._seed != world_seed
	if own_fill:
		outer = OuterFill.new()
		outer.layout(world_seed)
	var edges := get_node_or_null("../FarmEdges") as FarmEdges
	var near_edge: bool = edges != null and edges._seed == world_seed
	var clear := edges.kept if near_edge else keep_clear(world_seed)
	var things := edges.stands if near_edge else anchors(world_seed, outer.pieces)
	var laid := layout(world_seed, clear, outer, things)
	var taken := Taken.new(world_seed, clear, outer, things)
	for stone: Dictionary in laid["stones"]:
		taken.take(stone["at"], (stone["size"] as Vector3).x)
	_blow_across(extra, taken)
	if own_fill:
		outer.free()
	return laid


## Frost blown out over the warm ground, and grit left lying in the frost, where the ice pad's road crosses the
## border. Each finger is a few low lobes, smaller toward its tip. They lie among the small stones, whose
## material keeps a piece's own color: the ground's gives everything near a border the color of that place.
static func _blow_across(extra: Array[Dictionary], taken: Taken) -> void:
	const COLD := &"frost_flats"
	var edges: Array[Vector2] = []
	for crossing: Dictionary in crossings():
		var over: Vector2 = crossing["over"]
		for step: int in 3:
			var at: Vector2 = crossing["at"] + over.orthogonal() * (step - 1) * LOOK_M / 3.0
			if BiomeData.biome_at(at - over * 2.0) != BiomeData.biome_at(at + over * 2.0):
				edges.append(_between(at - over * 2.0, at + over * 2.0))
	var last: Array[Vector2] = []
	for edge: Vector2 in edges:
		if not Rect2(-22, -68, 32, 16).has_point(edge) or last.any(func(at: Vector2) -> bool: return at.distance_to(edge) < 2.4):
			continue
		var out: Vector2 = _over(edge)
		if BiomeData.biome_at(edge + out * 0.8) == COLD:
			out = -out
		if BiomeData.biome_at(edge - out * 0.8) != COLD or BiomeData.biome_at(edge + out * 0.8) not in [&"badlands", &"lab_quarter"]:
			continue
		var gust := WaterEdges.wind(edge * 0.7)
		# A shorter one where there is no place for a long one, and between stones only a trickle.
		if _finger(extra, taken, edge - out * 0.4, out.rotated(gust - 0.5), lerpf(0.68, 0.98, gust), 3) \
				or _finger(extra, taken, edge - out * 0.2, out.rotated(0.5 - gust), 0.58, 3) \
				or _finger(extra, taken, edge - out * 0.2, out.rotated(gust - 0.5), SMALL_M * 1.2, 3):
			last.append(edge)
			# Grit blows the other way, wherever the stones leave it a place, shorter if need be.
			for side: Vector2 in [Vector2(-1.5, 0.46), Vector2(1.5, 0.46), Vector2(-0.6, 0.46), Vector2(0.6, 0.46),
					Vector2(-2.3, 0.46), Vector2(2.3, 0.46), Vector2(-1.1, 0.32), Vector2(1.1, 0.32), Vector2(0.0, 0.32)]:
				if _finger(extra, taken, edge - out * 1.5 + out.orthogonal() * side.x, -out.rotated(0.7), side.y, 2):
					break


static func _finger(extra: Array[Dictionary], taken: Taken, at: Vector2, way: Vector2, reach: float, lobes: int) -> bool:
	var ice: bool = lobes > 2
	var pieces: Array[Dictionary] = []
	for i: int in lobes:
		var bend := way.rotated(0.55 * sin(at.x * 2.1 + i * 1.9))
		var cells := _cells(at, reach, 0.2)
		if extra.size() + lobes > FINGER_LOBES or not taken.has_room(at, reach * 0.95) or not taken.is_free(at, reach, cells):
			return false
		# _lie shears vertically only, so even the widest bulge stays within the reach.
		var half := Vector3(reach / 1.2, lerpf(0.07, 0.14, reach), reach * (0.78 - 0.05 * i))
		var tone := 0.94 + 0.12 * WaterEdges.wind(at * 3.0)
		pieces.append({"pose": Transform3D(_lie(at) * Basis(Vector3.UP, -bend.angle()).scaled_local(half), Vector3(at.x, CuteNearLook._ground_m(at), at.y)),
			"rock": (Color("#c9d8f2") if ice else Color("#c98a55")).srgb_to_linear() * tone, "cells": cells.keys()})
		var next := reach * (0.86 if i % 2 else 0.74)
		at += bend * (reach + next) * 0.52
		reach = next
	extra.append_array(pieces)
	return true


func _note(cells: Array, i: int) -> void:
	for cell: Vector2i in cells:
		_by_cell.get_or_add(cell, PackedInt32Array()).append(i)


func _pack() -> void:
	_pack_into(_stones_drawn, stones.slice(0, _large), _hidden)
	# The fingers come after the drifts in _hidden, so that every older piece keeps its number.
	var hidden: Dictionary = {}
	var first_finger: int = stones.size() + drifts.size()
	for i: int in _hidden:
		if i >= first_finger:
			hidden[i - _large - drifts.size()] = true
		elif i >= _large and i < stones.size():
			hidden[i - _large] = true
	_pack_into(_pebbles_drawn, stones.slice(_large) + _fingers, hidden)
	_pack_into(_drifts_drawn, drifts, _hidden, stones.size())


## A boulder with fewer faces, for the small stones.
static func pebble_mesh() -> ArrayMesh:
	if _pebble_mesh == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Vector3] = [Vector3(1.02, -0.3, 0.72), Vector3(0.98, 0.36, 1.2), Vector3(0.62, 0.86, 1.8)]
		_dome(surface, 0, Vector3.ZERO, Vector2.ONE, 1.0, 8, rings, Vector2(1.0, 2.0), 0.12)
		surface.generate_normals()
		_pebble_mesh = surface.commit()
	return _pebble_mesh


## A low, long drift along the border (x), steeper on the side it has blown against (+z).
static func drift_mesh() -> ArrayMesh:
	if _drift_mesh == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Vector3] = [Vector3(1.0, -0.4, 0.86), Vector3(0.86, 0.34, 0.98), Vector3(0.5, 0.9, 1.08)]
		_dome(surface, 0, Vector3.ZERO, Vector2(1.3, 0.62), 0.36, 12, rings, Vector2(1.0, 1.1), 0.14)
		surface.generate_normals()
		_drift_mesh = surface.commit()
	return _drift_mesh
