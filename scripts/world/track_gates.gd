extends Node3D
## Draw the last stretch of each road after the farm has dealt everything of use.
## Nothing here is added to OuterFill.pieces, the scatter masks or any save.

const GnatView := preload("res://scripts/world/gnat_view.gd")
const FarmSpots := preload("res://scripts/world/farm_spots.gd")
const TABLE := "res://data/track_gates.json"

var street: StreetKit
var gnats: GnatView
var _lights: Array[Vector2] = []
var pieces: Array[Dictionary] = []
var shown: Array[bool] = []
var _settings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
var _radii: Dictionary[StringName, float] = {}
var _day: int
var _parked: Array[Vector3] = []
var _dirty := false
var _clear_spans: Array[bool] = []


func _ready() -> void:
	name = "TrackGates"
	for change: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed,
			GameState.crops_changed, GameState.well_changed, GameState.second_changed, GameState.gem_pouch_changed]:
		change.connect(_queue_refresh)
	GameState.world_seed_changed.connect(_rebuild, CONNECT_DEFERRED)
	GameState.farm_loaded.connect(_rebuild, CONNECT_DEFERRED)
	GameClock.day_started.connect(_rebuild.unbind(1), CONNECT_DEFERRED)
	GameClock.guest_time_shown.connect(_guest_clock)
	_lights = gnats.spots.duplicate()
	_rebuild()


func _guest_clock() -> void:
	# The guest clock can cross dawn without a local day_started.
	if _day != GameClock.get_day_index():
		_rebuild()


func _process(_delta: float) -> void:
	if _lights != gnats.spots:
		_lights = gnats.spots.duplicate()
		_queue_refresh()
	if street != null and not is_same(_parked, street._parked):
		_parked = street._parked
		_queue_refresh()


func _rebuild() -> void:
	layout(GameState.world_seed, GameClock.get_day_index())
	_refresh()


func _queue_refresh() -> void:
	if not _dirty:
		_dirty = true
		_refresh.call_deferred()


## Use the actual vertices, including off-center tubes, lamps and snow toes.
func _radius(kind: StringName) -> float:
	if not _radii.has(kind):
		var radius := 0.0
		for v: Vector3 in StreetKit.model(kind).verts:
			radius = maxf(radius, Vector2(v.x, v.z).length())
		_radii[kind] = radius
	return _radii[kind]


func layout(world_seed: int, day: int) -> void:
	_day = day
	pieces.clear()
	shown.clear()
	var ground := FarmBorders.open_ground(world_seed)
	# Includes both mornings' dew, animal homes, the stones and all spare stand sites.
	var sites := FarmSpots.fixed(world_seed, day).duplicate()
	sites.append_array(FarmSpots.before(&"tortoise", world_seed, day))
	sites.append_array(TortoiseSpots.spots(world_seed, day))
	var blocked := BigScatter.lane_cells()
	blocked.merge(BigScatter.branch_cells())
	blocked.merge(SurfaceScatter._seed_delta(world_seed))
	for row: Dictionary in MapFillNear.layout(world_seed):
		if not row.patch:
			SurfaceScatter._mark_circle(blocked, row.at, row.radius)
	for row: Dictionary in StreetKit.rows():
		for cell: Vector2i in StreetKit.cells(StreetKit.footprint(row)):
			blocked[cell] = true
	for id: String in NpcRounds.ids():
		var route := NpcRounds.route_points(id)
		for i: int in route.size():
			if route[i].zone == "farm" and route[i - 1].zone == "farm":
				SurfaceScatter._mark_lane(blocked, route[i - 1].at, route[i].at, _settings.walk_gap_m + Terrain.CELL_M)
	for row: Dictionary in _settings.tracks:
		var zone := StringName(row.zone)
		var pad := BiomeData.zone_pad(zone)
		var line := PathNetwork.route(PathNetwork.FARM, PathNetwork.ZONE_SITES[zone])
		line.reverse()
		line.push_front(pad)
		var out := pad.direction_to(line[1])
		# A pair of boiler posts across the end of the road. Try a wider stance
		# when a lamp, rock or buried find owns one shoulder.
		for side: float in [-1.0, 1.0]:
			for offset: Array in _settings.post_offsets_m:
				var at: Vector2 = pad + out.orthogonal() * side * float(offset[0]) - out * float(offset[1])
				if _place(row, at, row.post, 1.0, PI / 4, ground, blocked, sites):
					break
		# Rows give meters from the pad along the road, preferred side, model and scale.
		for item: Array in row.verge:
			var left := float(item[0])
			for i: int in line.size() - 1:
				var length := line[i].distance_to(line[i + 1])
				if left <= length:
					var way := line[i].direction_to(line[i + 1])
					_verge(row, item, line[i] + way * left, way, ground, blocked, sites)
					break
				left -= length


func _verge(row: Dictionary, item: Array, middle: Vector2, way: Vector2, ground: FarmBorders.Taken,
		blocked: Dictionary[Vector2i, bool], sites: Array) -> void:
	for slide: float in _settings.slides_m:
		for width: float in _settings.shoulders_m:
			for side: float in [1.0, -1.0]:
				var at := middle + way * slide + way.orthogonal() * width * side * float(item[1])
				if _place(row, at, item[2], item[3], -way.angle(), ground, blocked, sites):
					return


func _place(row: Dictionary, at: Vector2, kind: StringName, size: float, turn: float,
		ground: FarmBorders.Taken, blocked: Dictionary[Vector2i, bool], sites: Array) -> bool:
	var r := _radius(kind) * size
	var cells := MapFillNear._cells(at, r)
	for cell: Vector2i in cells:
		if cell in blocked or BiomeData.is_road_cell(cell):
			return false
	var pad := BiomeData.zone_pad(row.zone)
	if at.distance_to(pad) < BigScatter.TURN_RADIUS_M + r or BiomeData.road_gap(at) < RoadEdges.LANE_HALF_M + r:
		return false
	var margin := r + float(_settings.walk_gap_m)
	if DrawnPaths.FootPaths.trail_inset(at) > -margin or OuterFill.on_drawn_path(at, margin):
		return false
	if not ground.clear_of_things(at, r):
		return false
	if FarmSpots.near(sites, at, r + _settings.find_gap_m):
		return false
	for other: Dictionary in pieces:
		if at.distance_to(other.at) < r + other.radius:
			return false
	var foot := Vector3(at.x, RoadSurface.ground_m(at, {}, {}), at.y)
	# Match the grade under low pieces without leaning the boiler posts or lamp.
	var plane := Basis.IDENTITY
	if kind != StringName(row.post) and kind != &"lamp":
		for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			var rise := RoadSurface.ground_m(at + axis * r, {}, {}) - RoadSurface.ground_m(at - axis * r, {}, {})
			if axis == Vector2.RIGHT:
				plane.x.y = rise / (2.0 * r)
			else:
				plane.z.y = rise / (2.0 * r)
	var pose := Transform3D(plane * Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), foot)
	pieces.append({"zone": row.zone, "post": kind == StringName(row.post), "kind": kind,
		"at": at, "radius": r, "cells": cells, "pose": pose})
	return true


## Edits only hide pieces. Clearing the ground brings back the very same drawing.
func _refresh() -> void:
	_dirty = false
	var built := Structures.Lots.cells().duplicate()
	for origin: Vector2i in GameState.structures:
		var rec: Dictionary = GameState.structures[origin]
		for cell: Vector2i in Structures.footprint(origin, rec.kind, int(rec.get("rot", 0))):
			built[cell] = true
	var work := built.duplicate()
	for edits: Dictionary in [GameState.dug, GameState.stone_pieces, GameState.Castles.clearing(), GameState.Shoes.clearing()]:
		for cell: Vector2i in edits:
			work[cell] = true
	for cell: Vector2i in PingCase.pod_cells(PingCase.of(GameState.second_state)) + NanaCase.kept_cells(NanaCase.of(GameState.second_state)):
		work[cell] = true
	var kept := KeptSpots._book(GameState)
	var sites: Array = kept.get("last", {}).values()
	if kept.get("day") == _day:
		for slots: Dictionary in kept.today.values():
			sites.append_array(slots.values())
	sites.append_array(_lights)
	sites.append_array(SurveyNails.spots(GameState, _day))
	var now: Array[bool] = []
	var spans: Array[bool] = []
	var posts: Dictionary = {}
	for piece: Dictionary in pieces:
		var clear := not FarmSpots.near(sites, piece.at, piece.radius + _settings.find_gap_m)
		for cell: Vector2i in piece.cells:
			if cell in work or Vector3i(cell.x, 0, cell.y) in GameState.plantings or WellRig.on_pad(GameState.well_state, cell):
				clear = false
		for rover: Vector3 in _parked:
			if Vector2(rover.x, rover.y).distance_to(piece.at) < rover.z + piece.radius:
				clear = false
		now.append(clear)
		if piece.post:
			posts.get_or_add(piece.zone, []).append(piece.at)
	for row: Dictionary in _settings.tracks:
		var ends: Array = posts.get(row.zone, [])
		spans.append(ends.size() == 2 and _passes(ends[0], ends[1], built))
	if now != shown or spans != _clear_spans:
		shown = now
		_clear_spans = spans
		_draw()


## Leave the posts but take down the flags over a building between them.
func _passes(a: Vector2, b: Vector2, built: Dictionary[Vector2i, bool]) -> bool:
	var steps := ceili(a.distance_to(b) / RoadSurface.STEP_M)
	for k: int in steps + 1:
		if Terrain.cell_at(a.lerp(b, float(k) / steps)) in built:
			return false
	return true


## One shared street kit surface per entrance plus the small steam plumes.
func _draw() -> void:
	for child: Node in get_children():
		child.free()
	for track: int in _settings.tracks.size():
		var row: Dictionary = _settings.tracks[track]
		var bag := StreetKit.Bag.new()
		var ends: Array[Vector3] = []
		for i: int in pieces.size():
			var p := pieces[i]
			if not shown[i] or p.zone != row.zone:
				continue
			var pose: Transform3D = p.pose
			bag.put(StreetKit.model(p.kind), pose)
			if p.post:
				ends.append(pose.origin + Vector3.UP * float(_settings.spool_m))
			if p.kind == &"steam_pot":
				OuterFill.steam_at(self, pose * (Vector3.UP * float(_settings.steam_height_m)))
		if ends.size() == 2 and _clear_spans[track]:
			bag.put(StreetKit.cable(ends[0], ends[1], _settings.sag_m, _settings.cable_radius_m), Transform3D.IDENTITY)
			bag.put(StreetKit.pennants(ends[0], ends[1], _settings.sag_m), Transform3D.IDENTITY)
		if not bag.verts.is_empty():
			var drawing := MeshInstance3D.new()
			drawing.name = row.zone
			drawing.mesh = bag.mesh()
			add_child(drawing)
