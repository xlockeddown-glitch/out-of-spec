extends Node3D
## Draw the last stretch of each road after the farm has dealt everything of use.
## Nothing here is added to OuterFill.pieces, the scatter masks or any save.

const GnatView := preload("res://scripts/world/gnat_view.gd")
const GlowGnats := preload("res://scripts/world/glow_gnats.gd")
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
var _ground: FarmBorders.Taken
var _blocked: Dictionary[Vector2i, bool] = {}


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


## Every piece has a home that only the seed decides. A piece with one of the day's finds or stands
## on its home stands a little farther along for that day, and the others stay where they are.
func layout(world_seed: int, day: int) -> void:
	_day = day
	pieces.clear()
	shown.clear()
	_ground = FarmBorders.open_ground(world_seed)
	_keep_off(world_seed)
	var wanted := _wanted()
	# Places the small games use again and again are never anybody's home.
	var usual: Array = []
	for row: Array in FirstDome.mugs() + EggRuns.POINTS + WashLine.POINTS:
		usual.append_array(row)
	var homes: Array[Dictionary] = []
	for want: Dictionary in wanted:
		homes.append(_first_free(want, usual, homes))
	# Includes both mornings' dew, animal homes, the stones and all spare stand sites.
	var sites := FarmSpots.fixed(world_seed, day).duplicate()
	sites.append_array(FarmSpots.before(&"tortoise", world_seed, day))
	sites.append_array(TortoiseSpots.spots(world_seed, day))
	# Tonight's gnats too, so nothing goes away at dusk beside a player.
	var bare := FirstDome.bare(world_seed)
	sites.append_array(GlowGnats.spots(bare, day))
	bare.free()
	var moving: Array[int] = []
	for i: int in homes.size():
		if homes[i].is_empty() or FarmSpots.near(sites, homes[i].at, homes[i].radius + _settings.find_gap_m):
			homes[i] = {}
			moving.append(i)
	# A gate needs both its posts, so they choose first and the low pieces make room.
	for i: int in moving.duplicate():
		if not wanted[i].post:
			continue
		var posts := homes.filter(func(piece: Dictionary) -> bool: return piece.get("post", false))
		homes[i] = _first_free(wanted[i], sites, posts)
		for j: int in homes.size():
			if j != i and not homes[i].is_empty() and not homes[j].is_empty() \
					and homes[j].at.distance_to(homes[i].at) < homes[j].radius + homes[i].radius:
				homes[j] = {}
				moving.append(j)
	for i: int in moving:
		if not wanted[i].post:
			homes[i] = _first_free(wanted[i], sites, homes)
	for piece: Dictionary in homes:
		if not piece.is_empty():
			pieces.append(piece)


## Cells that hold something on every day.
func _keep_off(world_seed: int) -> void:
	_blocked = BigScatter.lane_cells()
	_blocked.merge(BigScatter.branch_cells())
	_blocked.merge(SurfaceScatter._seed_delta(world_seed))
	for row: Dictionary in MapFillNear.layout(world_seed):
		if not row.patch:
			SurfaceScatter._mark_circle(_blocked, row.at, row.radius)
	for row: Dictionary in StreetKit.rows():
		for cell: Vector2i in StreetKit.cells(StreetKit.footprint(row)):
			_blocked[cell] = true
	for id: String in NpcRounds.ids():
		var route := NpcRounds.route_points(id)
		# The walks are loops, so the last stop leads back to the first.
		for i: int in route.size():
			if route[i].zone == "farm" and route[i - 1].zone == "farm":
				SurfaceScatter._mark_lane(_blocked, route[i - 1].at, route[i].at, _settings.walk_gap_m + Terrain.CELL_M)


## What the table asks for, each with its places, best first.
func _wanted() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in _settings.tracks:
		var zone := StringName(row.zone)
		var pad := BiomeData.zone_pad(zone)
		var line := PathNetwork.route(PathNetwork.FARM, PathNetwork.ZONE_SITES[zone])
		line.reverse()
		line.push_front(pad)
		var ahead := pad.direction_to(line[1])
		# A pair of boiler posts across the end of the road. Try a wider stance
		# when a lamp, rock or buried find owns one shoulder. The sinkhole has its own, for it has less room.
		for side: float in [-1.0, 1.0]:
			var stances: Array[Vector2] = []
			for offset: Array in row.get("post_offsets_m", _settings.post_offsets_m):
				stances.append(pad + ahead.orthogonal() * side * float(offset[0]) - ahead * float(offset[1]))
			out.append({"zone": row.zone, "post": true, "kind": row.post, "size": 1.0, "turn": PI / 4, "places": stances})
		# Rows give meters from the pad along the road, preferred side, model and scale.
		for item: Array in row.verge:
			var left := float(item[0])
			for i: int in line.size() - 1:
				var length := line[i].distance_to(line[i + 1])
				if left <= length:
					var way := line[i].direction_to(line[i + 1])
					out.append({"zone": row.zone, "post": false, "kind": item[2], "size": item[3],
						"turn": -way.angle(), "places": _verge(line[i] + way * left, way, float(item[1]))})
					break
				left -= length
	return out


func _verge(middle: Vector2, way: Vector2, side: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for slide: float in _settings.slides_m:
		for width: float in _settings.shoulders_m:
			for flip: float in [1.0, -1.0]:
				out.append(middle + way * slide + way.orthogonal() * width * side * flip)
	return out


func _first_free(want: Dictionary, sites: Array, others: Array[Dictionary]) -> Dictionary:
	var r: float = _radius(want.kind) * want.size
	for at: Vector2 in want.places:
		if others.any(func(other: Dictionary) -> bool:
				return not other.is_empty() and at.distance_to(other.at) < r + other.radius):
			continue
		if not FarmSpots.near(sites, at, r + _settings.find_gap_m) and _open(want.zone, at, r):
			return _piece(want, at, r)
	return {}


func _open(zone: StringName, at: Vector2, r: float) -> bool:
	for cell: Vector2i in MapFillNear._cells(at, r):
		if cell in _blocked or BiomeData.is_road_cell(cell):
			return false
	if at.distance_to(BiomeData.zone_pad(zone)) < BigScatter.TURN_RADIUS_M + r or BiomeData.road_gap(at) < RoadEdges.LANE_HALF_M + r:
		return false
	var margin := r + float(_settings.walk_gap_m)
	if DrawnPaths.FootPaths.trail_inset(at) > -margin or OuterFill.on_drawn_path(at, margin):
		return false
	return _ground.clear_of_things(at, r)


func _piece(want: Dictionary, at: Vector2, r: float) -> Dictionary:
	var foot := Vector3(at.x, RoadSurface.ground_m(at, {}, {}), at.y)
	# Match the grade under low pieces without leaning the boiler posts or lamp.
	var plane := Basis.IDENTITY
	if not want.post and want.kind != "lamp":
		for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			var rise := RoadSurface.ground_m(at + axis * r, {}, {}) - RoadSurface.ground_m(at - axis * r, {}, {})
			if axis == Vector2.RIGHT:
				plane.x.y = rise / (2.0 * r)
			else:
				plane.z.y = rise / (2.0 * r)
	var pose := Transform3D(plane * Basis(Vector3.UP, want.turn).scaled(Vector3.ONE * want.size), foot)
	return {"zone": want.zone, "post": want.post, "kind": StringName(want.kind),
		"at": at, "radius": r, "cells": MapFillNear._cells(at, r), "pose": pose}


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
		# Power lines already cross the sinkhole, and a cable at the canyon would run through its name.
		spans.append(row.get("cable", true) and ends.size() == 2 and _passes(ends[0], ends[1], built))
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
