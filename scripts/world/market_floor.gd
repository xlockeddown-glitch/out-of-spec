class_name MarketFloor
extends MeshInstance3D
## Display only. One surface on the terrain and one for the street kit above it.
## StationPlazas supplies its survey, kept places and clock, also on a guest.

const PATH := "res://data/market_floor.json"
const MODEL := "res://assets/voxels_cute/cute_square_floor_market.glb"
const HALF := Vector2.ONE * 0.5
const SALT: int = 1292

var tiles: Array[Dictionary] = []
var poles: Array[Dictionary] = []
var spans: Array[Dictionary] = []
var shown: Array[bool] = []
var hung: Array[bool] = []
var overhead := MeshInstance3D.new()
var _parts: Dictionary[StringName, StreetKit.Bag] = {}
var _paint: ShaderMaterial
var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))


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
## back into the list used to place anything else.
func plan(world_seed: int, taken: Array[Rect2], ground: FarmBorders.Taken, finds: Array[Vector2], ore: Dictionary) -> void:
	tiles.clear()
	poles.clear()
	spans.clear()
	shown.clear()
	hung.clear()
	var middle := StationLayout.node_at("market_hub")
	var reach: float = _data.square_m[1]
	var area := Rect2(middle, Vector2.ZERO).grow(reach).expand(Vector2(_data.lane_end_x[0], middle.y))
	var gap: float = StationLayout._table().market.clear_m
	var nearby: Array[Rect2] = taken.filter(func(box: Rect2) -> bool: return area.intersects(box))
	nearby.append_array(TownFronts.boxes())
	var kept: Array[Vector2] = finds.filter(func(p: Vector2) -> bool: return area.grow(gap).has_point(p))
	# The survey already includes the visible furniture. A game attached to
	# a scene can also need the spot where it was originally dealt.
	for piece: Dictionary in MapFillNear.dealt_layout(world_seed):
		if piece.place != &"" and area.grow(piece.radius).has_point(piece.at):
			nearby.append(Rect2(piece.at, Vector2.ZERO).grow(piece.radius))
	var board := StarBoard.site(world_seed)
	if board.is_finite():
		nearby.append(Rect2(board, Vector2.ZERO).grow(StarBoard.DISK))
	var stop := CoffeeTruck.stop("market_square")
	kept.append_array([stop.post, stop.at, stop.hatch])
	for i: int in CoffeeTruckQueue.PLACES.market_square.size():
		kept.append(CoffeeTruckQueue.place("market_square", i, stop.at, stop.yaw))
	_plan_lines(nearby, ground, kept, gap, ore, finds)
	for z: int in range(floori(area.position.y), ceili(area.end.y)):
		for x: int in range(floori(area.position.x), ceili(area.end.x)):
			var at := Vector2(x, z) + HALF
			var lane: float = -DrawnPaths.FootPaths.trail_inset(at)
			var density := 1.0 - smoothstep(_data.square_m[0], _data.square_m[1], at.distance_to(middle))
			var west := smoothstep(_data.lane_end_x[0], _data.lane_end_x[1], at.x)
			density = maxf(density, west * (1.0 - smoothstep(_data.lane_m[0], _data.lane_m[1], lane)))
			var roll := SurfaceScatter.cell_hash(world_seed, x, z, SALT)
			if density <= float(roll & 65535) / 65536.0:
				continue
			var path := minf(lane, -DrawnPaths.inset_at(at))
			var cell := Terrain.cell_at(at)
			if path < HALF.length() + _data.joint_m or BiomeData.road_gap(at) < RoadEdges.LANE_HALF_M + HALF.length() \
					or CoffeeTruck.on_lane(cell) or ore.has(cell):
				continue
			var foot := Rect2(at - HALF, Vector2.ONE)
			if RoadEdges._hits(nearby, foot) or StationPlazas._could_hold_stand(foot, ground, gap) \
					or kept.any(func(p: Vector2) -> bool: return foot.grow(gap).has_point(p)):
				continue
			tiles.append({"at": at, "cell": cell, "foot": foot, "roll": roll, "drain": false, "path": path})
	# One lit drain near each bend or stall. Choose before player edits so
	# digging or parking never shifts the lights to another stone.
	for point: Array in _data.drains:
		var socket := StationLayout.point(point)
		var best: float = _data.drain_reach_m
		var drain: Dictionary = {}
		for tile: Dictionary in tiles:
			var distance := socket.distance_to(tile.at)
			if distance < best:
				drain = tile
				best = distance
		if not drain.is_empty():
			drain.drain = true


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
			var color := Color(paint.albedo_color, 1.0 if part.name.begins_with("emit_") else 0.0)
			bag.add(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], color)
		_parts[part.name] = bag
	source.free()


func _stamp(bag: StreetKit.Bag, tile: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = tile.roll
	var palette: Array = _data.clay
	var wear := 1.0 - smoothstep(HALF.length(), _data.wear_m, tile.path)
	var pose := Transform3D(Basis(Vector3.UP, dice.randi_range(0, 3) * PI * 0.5), Vector3(tile.at.x, 0, tile.at.y))
	var flower: bool = not tile.drain and dice.randf() < _data.flowers
	var pair: bool = not flower and not tile.drain and dice.randf() < _data.pairs
	for i: int in (2 if pair else 1):
		var clay := Color(palette[dice.randi_range(0, palette.size() - 1)]).lerp(Color(_data.sand), wear)
		var part: StreetKit.Bag = _parts[&"brick" if pair else &"stone"]
		var seat := pose.translated_local(Vector3(0, 0, (i - 0.5) * 0.5)) if pair else pose
		bag.add(seat * part.verts, Transform3D(pose.basis, Vector3.ZERO) * part.norms, part.index, Color(clay, 0.0))
	if tile.drain:
		bag.put(_parts[&"drain"], pose)
		bag.put(_parts[&"emit_lens"], pose)
	elif flower:
		bag.put(_parts[&"flower"], pose)
	if dice.randf() < _data.moss * (1.0 - wear):
		bag.put(_parts[&"moss"], pose)


## Stones never straddle a soil cell. A levelled pad can also move a corner
## of its neighbor's terrain, so omit those square meters beside the pad.
static func _beside_pad(tile: Dictionary) -> bool:
	if Terrain.level_points.is_empty():
		return false
	var low := Vector2i(tile.foot.position)
	for step: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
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
	for spot: Vector3 in parked:
		for cell: Vector2i in StreetKit.cells(Rect2(Vector2(spot.x, spot.y), Vector2.ZERO).grow(spot.z)):
			busy[cell] = true
	var now: Array[bool] = []
	for tile: Dictionary in tiles:
		now.append(not busy.has(tile.cell) and not WellRig.on_pad(farm.well_state, tile.cell) and not _beside_pad(tile))
	if now != shown or now.is_empty():
		shown = now
		_pave(farm.dug)
	var lines: Array[bool] = []
	for span: Dictionary in spans:
		lines.append(not span.cells.keys().any(func(cell: Vector2i) -> bool:
			return busy.has(cell) or WellRig.on_pad(farm.well_state, cell)))
	if lines != hung or lines.is_empty():
		hung = lines
		_hang(farm.dug)


func _pave(dug: Dictionary[Vector2i, int]) -> void:
	if _parts.is_empty():
		_read_parts()
	var bag := StreetKit.Bag.new()
	for i: int in tiles.size():
		if shown[i]:
			_stamp(bag, tiles[i])
	# The drawn ground splits each meter diagonally. Follow both faces
	# under each lip, including the corners on the far side of the split.
	var heights: Dictionary[Vector2i, float] = {}
	var vertices := bag.verts
	for i: int in vertices.size():
		var v: Vector3 = vertices[i]
		v.y += RoadSurface.ground_m(Vector2(v.x, v.z), dug, heights)
		vertices[i] = v
	mesh = null if bag.verts.is_empty() else bag.mesh()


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
