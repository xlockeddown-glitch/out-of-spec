class_name MarketFloor
extends MeshInstance3D
## Display only. One surface on the terrain and one for the street kit above it.
## StationPlazas supplies its survey, kept places and clock, also on a guest.

const PATH := "res://data/market_floor.json"
const MODEL := "res://assets/voxels_cute/cute_square_floor_market.glb"
const HALF := Vector2.ONE * 0.5
const QUARTER := Vector2.ONE * 0.25
const CORNERS: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]
const SALT: int = 1292
## In the order of quarter turns of the kit's +Z side.
const SIDES: Array[Vector2i] = [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT]

var tiles: Array[Dictionary] = []
var poles: Array[Dictionary] = []
var spans: Array[Dictionary] = []
var shown: Array[bool] = []
var hung: Array[bool] = []
var overhead := MeshInstance3D.new()
var _parts: Dictionary[StringName, StreetKit.Bag] = {}
## Every stone of today's plan in one list of vertices, and where the triangles of each one end.
var _all: StreetKit.Bag
var _ends := PackedInt32Array()
## Finished stones by place, kept while the ground under them is the same: {tile, bag}.
var _laid: Dictionary[Vector2, Dictionary] = {}
var _laid_on: Array = []
var _paint: ShaderMaterial
var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
var _east_start := StationLayout.point(_data.east_strip[0])
var _east_end := StationLayout.point(_data.east_strip[1])


func _init() -> void:
	name = "MarketFloor"
	overhead.name = "Lanterns"
	add_child(overhead)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	overhead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The kit's character cutout, with fully unlit glass in daylight.
	_paint = StreetKit.material().duplicate() as ShaderMaterial
	material_override = _paint
	overhead.material_override = _paint


func light(on: bool) -> void:
	_paint.set_shader_parameter("glow", StreetKit.number("glow_night", 2.2) if on else 0.0)


## Only read the survey after the stalls have had their pick. Nothing here goes
## back into the list used to place anything else. `scenery` is the part of `taken`
## that is only for looks and stands on the paving: stalls, benches and street lamps.
func plan(world_seed: int, taken: Array[Rect2], ground: FarmBorders.Taken, finds: Array[Vector2], ore: Dictionary,
		scenery: Array[Rect2] = []) -> void:
	tiles.clear()
	poles.clear()
	spans.clear()
	shown.clear()
	hung.clear()
	_all = null
	var middle := StationLayout.node_at("market_hub")
	# Survey whole meters, including the last half cobble at either edge.
	var area := Rect2(middle, Vector2.ZERO).grow(ceilf(_data.square_m[1]))
	area = area.expand(Vector2(_data.lane_end_x[0], middle.y)).expand(Vector2(_data.east_end_x[1], middle.y))
	var gap: float = StationLayout._table().market.clear_m
	var nearby: Array[Rect2] = taken.filter(func(box: Rect2) -> bool: return area.intersects(box))
	# The survey already includes the visible furniture. A game attached to
	# a scene can also need the spot where it was originally dealt.
	for piece: Dictionary in MapFillNear.dealt_layout(world_seed):
		if piece.place != &"" and area.grow(piece.radius).has_point(piece.at):
			nearby.append(Rect2(piece.at, Vector2.ZERO).grow(piece.radius))
	var board := StarBoard.site(world_seed)
	if board.is_finite():
		nearby.append(Rect2(board, Vector2.ZERO).grow(StarBoard.DISK))
	nearby.append_array(TownFronts.boxes())
	var fixed: Array[Rect2] = nearby.filter(func(box: Rect2) -> bool: return not scenery.has(box))
	var kept: Array[Vector2] = finds.filter(func(p: Vector2) -> bool: return area.grow(gap).has_point(p))
	var stop := CoffeeTruck.stop("market_square")
	kept.append_array([stop.post, stop.at, stop.hatch])
	for i: int in CoffeeTruckQueue.PLACES.market_square.size():
		kept.append(CoffeeTruckQueue.place("market_square", i, stop.at, stop.yaw))
	# Sorted by square meter, so a stone only asks about its own surroundings.
	var near: Dictionary[Vector2i, Array] = {}
	for box: Rect2 in fixed:
		_mark(near, area, box, box)
	for at: Vector2 in kept:
		_mark(near, area, Rect2(at, Vector2.ZERO).grow(gap), Rect2(at, Vector2.ZERO).grow(gap))
	_plan_lines(nearby, ground, kept, gap, ore, finds)
	# One continuous threshold across the joints. Four cobbles filling a gap
	# sample the same patch as the full stone they replace.
	var patches := FastNoiseLite.new()
	patches.seed = world_seed & 0x7fffffff
	patches.noise_type = FastNoiseLite.TYPE_VALUE
	patches.fractal_type = FastNoiseLite.FRACTAL_NONE
	patches.frequency = 1.0 / float(_data.patch_m)
	for z: int in range(floori(area.position.y), ceili(area.end.y)):
		for x: int in range(floori(area.position.x), ceili(area.end.x)):
			var at := Vector2(x, z) + HALF
			var density := _density(at, middle)
			if density <= 0.0 or CoffeeTruck.on_lane(Terrain.cell_at(at)) or ore.has(Terrain.cell_at(at)):
				continue
			var boxes: Array = near.get(Vector2i(x, z), [])
			var roll := SurfaceScatter.cell_hash(world_seed, x, z, SALT)
			if density > patches.get_noise_2dv(at) * 0.5 + 0.5 and _share(roll >> 8) > float(_data.cobbles) \
					and _lay(at, HALF, roll, boxes, ground, gap):
				continue
			# Four small cobbles fill in beside paths and things, and let the edge of the paving fray.
			for k: int in 4:
				var small := at + QUARTER * Vector2(1 if k & 1 else -1, 1 if k & 2 else -1)
				if _density(small, middle) > patches.get_noise_2dv(small) * 0.5 + 0.5:
					var chance := SurfaceScatter.cell_hash(world_seed, x * 2 + (k & 1), z * 2 + (k >> 1), SALT + 1)
					_lay(small, QUARTER, chance, boxes, ground, gap)
	_keep_clumps()
	# One lit drain near each bend or stall. Choose before player edits so
	# digging or parking never shifts the lights to another stone.
	var lit: Array[Vector2] = []
	for point: Array in _data.drains:
		var socket := StationLayout.point(point)
		var best: float = _data.drain_reach_m
		var drain: Dictionary = {}
		for tile: Dictionary in tiles:
			var distance := socket.distance_to(tile.at)
			if tile.foot.size.x == 1.0 and distance < best:
				drain = tile
				best = distance
		if not drain.is_empty():
			drain.drain = true
			lit.append(drain.at)
	for span: Dictionary in spans:
		if not span.flags:
			for k: int in 5:
				lit.append(span.a.at.lerp(span.b.at, (k + 0.5) / 5.0))
	# At night the clay near a light picks up some of its warmth.
	for tile: Dictionary in tiles:
		tile.edge = 1.0 - _density(tile.at, middle)
		tile.east = tile.at.x >= _east_start.x
		var gain := 0.0
		for at: Vector2 in lit:
			gain = maxf(gain, 1.0 - smoothstep(0.3, _data.warm_m, at.distance_to(tile.at)))
		tile.warm = lerpf(_data.warm[0], _data.warm[1], gain)


static func _share(roll: int) -> float:
	return float(roll & 65535) / 65536.0


static func _mark(near: Dictionary[Vector2i, Array], area: Rect2, over: Rect2, box: Rect2) -> void:
	var part := over.intersection(area)
	for x: int in range(floori(part.position.x), ceili(part.end.x)):
		for z: int in range(floori(part.position.y), ceili(part.end.y)):
			near.get_or_add(Vector2i(x, z), []).append(box)


func _density(at: Vector2, middle: Vector2) -> float:
	var density := 1.0 - smoothstep(_data.square_m[0], _data.square_m[1], at.distance_to(middle))
	if density >= 1.0:
		return density
	if at.x > middle.x:
		var east := 1.0 - smoothstep(_data.east_end_x[0], _data.east_end_x[1], at.x)
		var across := BiomeData.segment_gap(at, _east_start, _east_end)
		return maxf(density, east * (1.0 - smoothstep(_data.east_m[0], _data.east_m[1], across)))
	var west := smoothstep(_data.lane_end_x[0], _data.lane_end_x[1], at.x)
	return maxf(density, west * (1.0 - smoothstep(_data.lane_m[0], _data.lane_m[1], -DrawnPaths.FootPaths.trail_inset(at))))


## Obstacles can split a patch. Keep groups of three or more touching stones.
## A pair survives only if at least one of them touches a third.
func _keep_clumps() -> void:
	var owner: Dictionary[Vector2i, int] = {}
	var neighbors: Array[Dictionary] = []
	for i: int in tiles.size():
		neighbors.append({})
		var foot: Rect2 = tiles[i].foot
		var corner := Vector2i(foot.position * 2)
		for x: int in int(foot.size.x * 2):
			for z: int in int(foot.size.y * 2):
				var cell := corner + Vector2i(x, z)
				owner[cell] = i
				for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var other: int = owner.get(cell + step, i)
					if other != i:
						neighbors[i][other] = true
						neighbors[other][i] = true
	var kept: Array[Dictionary] = []
	for i: int in tiles.size():
		if neighbors[i].size() > 1 or (neighbors[i].size() == 1 and neighbors[neighbors[i].keys()[0]].size() > 1):
			kept.append(tiles[i])
		else:
			for cell: Vector2i in owner.keys():
				if owner[cell] == i:
					owner.erase(cell)
	tiles = kept
	# One bit for each side with bare ground along all of it.
	for tile: Dictionary in tiles:
		var corner := Vector2i(tile.foot.position * 2)
		var wide := int(tile.foot.size.x * 2)
		tile.open = 0
		for turn: int in SIDES.size():
			var bare := true
			for k: int in wide:
				var along := Vector2i(k, 0) if SIDES[turn].x == 0 else Vector2i(0, k)
				var out := SIDES[turn] * (wide if SIDES[turn].x + SIDES[turn].y > 0 else 1)
				if owner.has(corner + along + out):
					bare = false
			if bare:
				tile.open |= 1 << turn


## Lays one stone if nothing needs that ground. Says whether it did.
func _lay(at: Vector2, half: Vector2, roll: int, boxes: Array, ground: FarmBorders.Taken, gap: float) -> bool:
	var foot := Rect2(at - half, half * 2.0)
	if boxes.any(func(box: Rect2) -> bool: return box.intersects(foot)):
		return false
	var path := minf(-DrawnPaths.FootPaths.trail_inset(at), -DrawnPaths.inset_at(at))
	if path < half.length() + _data.joint_m or BiomeData.road_gap(at) < RoadEdges.LANE_HALF_M + half.length() \
			or StationPlazas._could_hold_stand(foot, ground, gap):
		return false
	tiles.append({"at": at, "cell": Terrain.cell_at(at), "foot": foot, "roll": roll, "drain": false, "path": path, "warm": 0.0})
	return true


func _plan_lines(nearby: Array[Rect2], ground: FarmBorders.Taken, kept: Array[Vector2], gap: float,
		ore: Dictionary, finds: Array[Vector2]) -> void:
	for options: Array in _data.poles:
		var pole: Dictionary = {}
		for point: Array in options:
			var at := StationLayout.point(point)
			var row := StationPlazas._piece("square", StreetKit.POLE, at, 0.0, {})
			var reach: float = row.foot.size.length() * 0.5
			if BiomeData.road_gap(at) < RoadEdges.LANE_HALF_M + reach or DrawnPaths.on_drawn_path(at, reach + gap) \
					or DrawnPaths.FootPaths.trail_inset(at) >= -reach - gap or row.cells.any(CoffeeTruck.on_lane):
				continue
			if StationPlazas._fits(row, nearby, ground, kept, gap, ore):
				pole = row
				nearby.append(row.foot)
				break
		poles.append(pole)
	for link: Dictionary in _data.spans:
		var a: Dictionary = poles[int(link.ends[0])]
		var b: Dictionary = poles[int(link.ends[1])]
		if a.is_empty() or b.is_empty():
			continue
		# The isometric camera looks down (1, 1, 1). Sweep from the ground
		# under the glass to the furthest point it could hide on screen.
		var cells: Dictionary[Vector2i, bool] = {}
		var reach := HALF.length() * Terrain.CELL_M + HALF.x
		for height: int in ceili(StreetKit.CAPS[1].y) + 1:
			var offset := Vector2.ONE * height
			SurfaceScatter._mark_lane(cells, a.at - offset, b.at - offset, reach)
		if finds.any(func(at: Vector2) -> bool: return at.is_finite() and cells.has(Terrain.cell_at(at))):
			continue
		spans.append({"a": a, "b": b, "cells": cells, "flags": link.flags})


## The kit is a single model with the interchangeable pieces named separately.
func _read_parts() -> void:
	var source := (load(MODEL) as PackedScene).instantiate()
	for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var bag := StreetKit.Bag.new()
		for surface: int in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(surface)
			var paint := part.mesh.surface_get_material(surface) as BaseMaterial3D
			var color := Color(paint.albedo_color, _data.lens if part.name.begins_with("emit_") else 0.0)
			bag.add(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], color)
		_parts[part.name] = bag
	source.free()


func _stamp(tile: Dictionary) -> StreetKit.Bag:
	var bag := StreetKit.Bag.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = tile.roll
	var palette: Array = _data.clay
	var small: bool = tile.foot.size.x < 1.0
	var wear := 1.0 - smoothstep(HALF.length(), _data.wear_m, tile.path)
	var turn := dice.randi_range(0, 3)
	var flower: bool = not small and not tile.drain and dice.randf() < (_data.east_flowers if tile.east else _data.flowers)
	var pair: bool = not small and not flower and not tile.drain and dice.randf() < (_data.east_pairs if tile.east else _data.pairs)
	if tile.east and pair:
		turn = (floori(tile.at.x) + floori(tile.at.y)) & 1
	var pose := Transform3D(Basis(Vector3.UP, turn * PI * 0.5), Vector3(tile.at.x, 0, tile.at.y))
	var sand := Color(_data.sand)
	var fade := maxf(wear * _data.worn, tile.edge * _data.edge_sand)
	var joint: StreetKit.Bag = _parts[&"bed_small" if small else &"bed"]
	bag.add(pose * joint.verts, joint.norms, joint.index, Color(Color(_data.joint).lerp(sand, tile.edge), tile.warm))
	for i: int in (2 if pair else 1):
		var clay := Color(palette[dice.randi_range(0, palette.size() - 1)]).lerp(sand, fade)
		var part: StreetKit.Bag = _parts[&"cobble" if small else &"brick" if pair else &"stone"]
		var seat := pose.translated_local(Vector3(0, 0, (i - 0.5) * 0.5)) if pair else pose
		bag.add(seat * part.verts, Transform3D(pose.basis, Vector3.ZERO) * part.norms, part.index, Color(clay, tile.warm))
	if tile.drain:
		bag.put(_parts[&"drain"], pose)
		bag.put(_parts[&"emit_lens"], pose)
	elif flower:
		bag.put(_parts[&"flower"], pose)
	if dice.randf() < lerpf(_data.moss * (1.0 - wear), _data.edge_moss, tile.edge):
		bag.put(_parts[&"moss_small" if small else &"moss"], pose)
	# Moss and blown sand over the last stones soften the ends of the lanes.
	for side: int in SIDES.size():
		if tile.open & 1 << side and dice.randf() < tile.edge * _data.edge_trim * (1.0 - wear):
			var kind := "tuft" if tile.drain or dice.randf() < _data.edge_tufts else "drift"
			bag.put(_parts[StringName(kind + ("_small" if small else ""))],
					Transform3D(Basis(Vector3.UP, side * PI * 0.5), pose.origin))
	# The lights warm what lies on the clay as much as the clay itself.
	for i: int in bag.colors.size():
		if bag.colors[i].a == 0.0:
			bag.colors[i].a = tile.warm
	return bag


## Stones never straddle a soil cell. A levelled pad can also move a corner
## of its neighbor's terrain, so omit those square meters beside the pad.
static func _beside_pad(tile: Dictionary) -> bool:
	if Terrain.level_points.is_empty():
		return false
	var low := Vector2i(tile.foot.position.floor())
	for step: Vector2i in CORNERS:
		if Terrain.level_points.has(low + step):
			return true
	return false


func refresh(farm: Node, work: Array, places: Array[Vector2], parked: Array[Vector3]) -> void:
	var busy: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in farm.new_pockets:
		busy[cell] = true
	for edits: Dictionary in work:
		for cell: Vector2i in edits:
			busy[cell] = true
	for plots: Dictionary in [farm.tilled_cells, farm.plantings]:
		for plot: Variant in plots:
			if plot is Vector3i and plot.y == 0:
				busy[Vector2i(plot.x, plot.z)] = true
	var gap: float = StationLayout._table().market.clear_m
	for at: Vector2 in places:
		if at.is_finite():
			for cell: Vector2i in StreetKit.cells(Rect2(at, Vector2.ZERO).grow(gap)):
				busy[cell] = true
	var now: Array[bool] = []
	for tile: Dictionary in tiles:
		now.append(not busy.has(tile.cell) and not WellRig.on_pad(farm.well_state, tile.cell) and not _beside_pad(tile))
	if now != shown or now.is_empty():
		shown = now
		_pave()
	# A rover parks on the paving. Only the poles and their lines make way for it.
	for spot: Vector3 in parked:
		for cell: Vector2i in StreetKit.cells(Rect2(Vector2(spot.x, spot.y), Vector2.ZERO).grow(spot.z)):
			busy[cell] = true
	var lines: Array[bool] = []
	for span: Dictionary in spans:
		lines.append(not span.cells.keys().any(func(cell: Vector2i) -> bool:
			return busy.has(cell) or WellRig.on_pad(farm.well_state, cell)))
	if lines != hung or lines.is_empty():
		hung = lines
		_hang(farm.dug)


## Stones hide wherever digging or a pad changes the ground. Finish them once
## so a player's work only changes which triangles are drawn.
func _lay_all() -> void:
	if _parts.is_empty():
		_read_parts()
	var ground: Array = [GameState.world_seed, Terrain.river_cut, Terrain.pucker_cut]
	if ground != _laid_on:
		_laid.clear()
		_laid_on = ground
	var no_dig: Dictionary[Vector2i, int] = {}
	var heights: Dictionary[Vector2i, float] = {}
	var laid: Dictionary[Vector2, Dictionary] = {}
	_all = StreetKit.Bag.new()
	_ends.clear()
	for tile: Dictionary in tiles:
		var old: Dictionary = _laid.get(tile.at, {})
		if old.is_empty() or old.tile != tile:
			var bag := _stamp(tile)
			# Hidden stones return when a saved pad is lifted. Cache them on
			# the natural corners, never at the height of the temporary pad.
			if not Terrain.level_points.is_empty():
				var low := Vector2i(tile.foot.position.floor())
				for step: Vector2i in CORNERS:
					if not heights.has(low + step):
						heights[low + step] = Terrain.natural(low + step)
			# The drawn ground splits each meter diagonally. Follow both faces
			# under each lip, including the corners on the far side of the split.
			var vertices := bag.verts
			for i: int in vertices.size():
				var v: Vector3 = vertices[i]
				v.y += RoadSurface.ground_m(Vector2(v.x, v.z), no_dig, heights)
				vertices[i] = v
			bag.verts = vertices
			old = {"tile": tile, "bag": bag}
		laid[tile.at] = old
		_all.put(old.bag, Transform3D.IDENTITY)
		_ends.append(_all.index.size())
	_laid = laid


func _pave() -> void:
	if _all == null:
		_lay_all()
	var drawn := StreetKit.Bag.new()
	drawn.verts = _all.verts
	drawn.norms = _all.norms
	drawn.colors = _all.colors
	# Whole runs of neighbors at a time.
	var from := 0
	for i: int in tiles.size():
		if not shown[i]:
			drawn.index.append_array(_all.index.slice(from, _ends[i - 1] if i > 0 else 0))
			from = _ends[i]
	drawn.index.append_array(_all.index.slice(from))
	mesh = null if drawn.index.is_empty() else drawn.mesh()


func _hang(dug: Dictionary[Vector2i, int]) -> void:
	var bag := StreetKit.Bag.new()
	var posts: Dictionary[Vector2, Vector3] = {}
	var heights: Dictionary[Vector2i, float] = {}
	for i: int in spans.size():
		if not hung[i]:
			continue
		var span: Dictionary = spans[i]
		var a: Vector2 = span.a.at
		var b: Vector2 = span.b.at
		for at: Vector2 in [a, b]:
			if not posts.has(at):
				var base := Vector3(at.x, RoadSurface.ground_m(at, dug, heights), at.y)
				bag.put(StreetKit.model(StreetKit.POLE), Transform3D(Basis.IDENTITY, base))
				posts[at] = base + StreetKit.CAPS[1]
		var sag := minf(a.distance_to(b) * StreetKit.number("sag", 0.07), StreetKit.number("sag_most_m", 0.5))
		bag.put(StreetKit.cable(posts[a], posts[b], sag, StreetKit.number("cable_radius_m", 0.022)), Transform3D.IDENTITY)
		var trim := StreetKit.pennants(posts[a], posts[b], sag) if span.flags else StreetKit.lanterns(posts[a], posts[b], sag)
		bag.put(trim, Transform3D.IDENTITY)
	overhead.mesh = null if bag.verts.is_empty() else bag.mesh()
