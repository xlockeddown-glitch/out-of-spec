class_name OuterFill
extends Node3D
## Surface miniatures. Distances and recipe radii are metres.
const ROOT := "res://assets/voxels_cute/"
const CHUNK := 32.0
const GAP := 4.0
const FILLER_GOES := 6
const B := &"basalt_ridge"
const F := &"frost_flats"
const L := &"lab_quarter"
const P := &"landing_field"
# Preferred locations. Search outwards for an undisturbed site on each seed.
const SITES := {
	B: {"chimneys": Vector2(39, -41), "impact": Vector2(54, -21),
		"organ": Vector2(35, -31), "arch": Vector2(52, -18)},
	F: {"pond": Vector2(11, -86), "ridge": Vector2(-15, -103)},
	L: {"survey": Vector2(-54, -42), "wreck": Vector2(-31, -49)},
	P: {"cargo": Vector2(12, 101), "corner": Vector2(-14, 106),
		"downlink": Vector2(6, 118), "depot": Vector2(-12.2, 118.2),
		"salvage": Vector2(-22, 112), "touchdown": Vector2(-25, 99)},
}
# Fit these into remaining gaps after clumping, preserving the other biomes' layouts.
const RIDGE_INFILL := ["organ", "arch"]
# Groups on the open ground round the slab (south and west), placed just before the field clumps.
const GANTRY_GROUPS := ["downlink", "depot", "touchdown", "salvage"]
## The downlink stands past the far side of the shuttle's slab.
const DOWNLINK_FROM_Z_M: float = LandingDressing.SLAB_AT.y + LandingDressing.SLAB_HALF_M + 1.0
# Model, radius, local x and z. The first piece is the centre.
const RECIPES := {
	"chimneys": [["basalt_column_cluster", 1.45, 0, 0], ["steam_vent", 0.82, 2.4, 0],
		["basalt_column_cluster", 1.05, -2.3, -1.2], ["steam_vent", 0.65, -1, 2.1]],
	"impact": [["cracked_crater", 1.85, 0, 0], ["env_basalt_rubble_variant", 0.85, -2.7, 0.6],
		["env_ventifact_rock_b", 0.7, 2.3, -1.3], ["env_basalt_rubble_variant", 0.55, -1, -2.3]],
	"organ": [["basalt_organ", 0.98, 0, 0], ["basalt_fault", 0.35, -0.11, -2.56],
		["basalt_organ", 0.82, -0.91, 4.38], ["basalt_fault", 0.93, -2.84, 4.89],
		["basalt_organ", 0.61, -2.33, 6.83]],
	"arch": [["basalt_arch", 1.97, 0, 0], ["basalt_fault", 0.96, -2.77, 1.52],
		["zone_basalt_pillar_stub", 0.74, -4.74, 1.88], ["basalt_fault", 0.88, 2.41, -3.49],
		["env_basalt_rubble_variant", 0.68, 4.74, -1.88]],
	"pond": [["frozen_pond", 2.85, 0, 0], ["polar_ice_spire", 1.15, -3.7, -1.7],
		["env_frost_rock", 1.15, 0, -4.1], ["polar_ice_spire", 0.76, 3.7, 0.7],
		["env_frost_rock", 0.83, -3.3, 1.9], ["env_frost_rock", 0.94, 2.8, -2.7],
		["snow_pebbles", 0.7, 1.1, 3.5]],
	"ridge": [["env_ice_cliff_chunk", 1.75, 0, 0], ["env_ice_cliff_chunk", 1.37, -3.2, 0.2],
		["env_ice_cliff_chunk", 1.16, 3.0, 0.6], ["polar_ice_spire", 0.92, -1.9, -2.1]],
	"survey": [["plateau_weather_mast", 0.85, 0, 0], ["env_wind_sock_mast", 1.23, -2.3, -0.5],
		["field_survey_tripod", 0.79, 1.4, 1.2], ["env_survey_stake_flag", 0.38, -1.6, 1.8],
		["env_survey_stake_flag", 0.35, 2.2, -1.4]],
	"wreck": [["cracked_crater", 2.0, 0, 0], ["env_old_lander_debris", 1.04, 0, 0],
		["env_crater_rim_small", 0.88, -2.8, -0.9], ["env_old_lander_debris", 0.58, 2.6, 0.4]],
	"cargo": [["drop_pod", 1.42, 0, 0], ["shipping_pallet", 1.08, 2.6, 0.2],
		["harvest_crate", 0.69, 2.6, 0.2], ["shipping_pallet", 0.86, -0.5, 2.4],
		["harvest_crate", 0.58, -0.5, 2.4]],
	"downlink": [["relay_mast", 1.38, 0, 0], ["solar_array_skid", 1.0, -2.55, 0],
		["solar_array_skid", 1.0, 2.55, 0]],
	"corner": [["env_wind_sock_mast", 1.35, 0, 0], ["env_storm_marker_beacon", 0.5, -2.1, 0],
		["env_storm_marker_beacon", 0.45, 0, 2.2], ["env_survey_stake_flag", 0.43, 2, 0]],
	"depot": [["water_cistern", 1.7, 0, 0], ["twin_column_air_dryer", 1.3, 3.1, 0.5],
		["ore_sorting_skip", 1.25, -3.1, 0.8], ["shipping_pallet", 1.15, 0.3, 3.1],
		["harvest_crate", 0.8, 0.3, 3.1]],
	"salvage": [["ore_sorting_skip", 1.1, 0, 0], ["env_old_lander_debris", 1.25, 2.45, -0.5],
		["env_old_lander_debris", 0.8, -2.0, 1.0], ["env_dust_drift", 0.8, 0.3, 2.1]],
	"touchdown": [["cracked_crater", 1.7, 0, 0], ["field_survey_tripod", 1.0, 2.8, 0.2],
		["env_survey_stake_flag", 0.6, -2.4, 0.9], ["env_survey_stake_flag", 0.6, -0.4, -2.4]],
}
# Main model, base radius and a related model for the fringe.
const FILL := {
	B: [["env_layered_outcrop", 1.2, "env_basalt_rubble_variant"],
		["env_ventifact_rock", 0.94, "scatter_pebbles_cluster"],
		["env_basalt_rubble_variant", 0.85, "env_lichen_crust_rock"]],
	F: [["polar_frost_drift", 1.14, "env_frost_patch"],
		["env_frost_rock", 0.83, "polar_frost_drift"],
		["zone_polar_co2_slab", 0.92, "env_frost_rock"]],
	L: [["env_greenhouse_moss_patch", 0.87, "plateau_poppy"],
		["env_lichen_crust_rock", 0.7, "env_greenhouse_moss_patch"],
		["env_hematite_blueberries", 0.83, "env_lichen_crust_rock"]],
	P: [["scatter_pebbles_cluster", 0.77, "env_old_lander_debris"],
		["env_dust_drift", 1.1, "scatter_pebbles_cluster"],
		["env_greenhouse_moss_patch", 0.7, "env_dust_drift"]],
}

static var _pads: Array[Rect2] = []
static var _circles: Array[Vector3] = []
var pieces: Array[Dictionary] = []
var _blocked: Dictionary[Vector2i, bool] = {}
var _occupied: Dictionary[Vector2i, Array] = {}
var _near: Dictionary[Vector2i, Array] = {}
var _refresh_queued := false
var _seed: int
var _roll: int
var _groups: Dictionary = {}
var _steam: Dictionary = {}
var _hidden: Dictionary[int, bool] = {}  # Pieces not drawn now.
static var _clay := StandardMaterial3D.new()
## _model_info for each model, kept: the GLBs never change, and the farm opens many times a game.
static var _infos: Dictionary[String, Dictionary] = {}
## The last farm's layout and what it was worked out from (made_from): the farm opens again
## after every trip away, and nothing in here changes in between.
static var _made: Array = []
static var _made_pieces: Array[Dictionary] = []
static var _made_near: Dictionary[Vector2i, Array] = {}
static var _made_blocked: Dictionary[Vector2i, bool] = {}
static var _made_occupied: Dictionary[Vector2i, Array] = {}


## The shared drawn-path check (DrawnPaths, slice 364), plus every pad and target floor.
static func on_drawn_path(at: Vector2, margin: float) -> bool:
	return DrawnPaths.on_drawn_path(at, margin) or _on_path(at, margin, true)


## The same for whatever is dealt over the farm. See DrawnPaths.dealt_inset.
static func on_dealt_path(at: Vector2, margin: float) -> bool:
	return _on_path(at, margin, true)


static func _on_path(at: Vector2, margin: float, walks: bool) -> bool:
	if DrawnPaths.dealt_inset(at, walks) > -margin:
		return true
	if _pads.is_empty():
		_pads = RoadSurface.pad_rects()
		_circles.clear()
		for id: String in PathNetwork.nodes():
			if PathNetwork.is_junction(id):
				continue
			var box := PathNetwork.footprint(id)
			if box.has_area():
				_pads.append(box)
			else:
				var pos := PathNetwork.node_at(id)
				_circles.append(Vector3(pos.x, pos.y, 2))
	var extra := margin + RoadSurface.FILLET_M
	for pad: Rect2 in _pads:
		if pad.grow(extra).has_point(at):
			return true
	for circle: Vector3 in _circles:
		if at.distance_to(Vector2(circle.x, circle.y)) <= extra + circle.z:
			return true
	return false


func _reserve() -> void:
	# The shared masks follow the seed they are asked for (test_scatter_seed_history),
	# so what the farm's rocks and roads already worked out serves here too.
	# Use the drive-limit versions of both masks. The default planting slope
	# vetoes whole cells on the ridge, including tiny level shelves.
	_blocked = SurfaceScatter.keep_clear(_seed, true)
	_blocked.merge(BigScatter.keep_clear(_seed, true, true))
	for prop: Dictionary in BigScatter.props(_seed):
		for cell: Vector2i in prop.cells:
			_blocked[cell] = true
	_occupied = {}
	_obstacle(LarderWing.PAD_CRATE_AT, Shuttle.REACH_M)
	_obstacle(Shuttle.TERMINAL_AT, Shuttle.REACH_M)
	_obstacle(GameState.tractor_errand_at(), GameState.TRACTOR_REACH_M)
	_obstacle(Vector2(GameState.SENTINEL_AT.x, GameState.SENTINEL_AT.z), GameState.SENTINEL_REACH_M)
	# Where the cute look draws its lamps and signs.
	for id: StringName in RoadLamps.lamp_ids():
		for at: Vector2 in DrawnPosts.lamps(id):
			_obstacle(at, 0.5)
	for entry: Dictionary in ExitSignposts.signs():
		_obstacle(DrawnPosts.exit_sign(entry), 1.0)
	for edge: Dictionary in RoadEdges.pieces(_seed):
		_obstacle(edge.at, RoadEdges.piece_reach_m())
	for prop: Dictionary in SurfaceScatter.props(_seed):
		var size: Vector3i = SurfaceScatter.SMALL[prop.kind][1]
		_obstacle(prop.at, Vector2(size.x, size.z).length() * prop.scale / 32.0)
	for plaza: Dictionary in StationLayout.plazas():
		_obstacle(StationLayout.point(plaza.at), StationLayout.plaza_radius(plaza) + 5.0)
	for prop: Dictionary in EnvScatter.permanent_props(_seed):
		_obstacle(prop.at, 13.0 * EnvDressing.draw_scale(prop))
	# Winter includes frost and moss, summer adds track scars. Reserve lee
	# drifts too, so a change of season never moves these miniatures.
	for season: StringName in [&"winter", &"summer"]:
		for prop: Dictionary in EnvScatter._seasonal_for(_seed, season, season == &"winter"):
			_obstacle(prop.at, 14.0 * EnvDressing.draw_scale(prop))


func _obstacle(at: Vector2, radius: float) -> void:
	# Index expanded circles by 8 m squares. Three metres covers the largest
	# candidate radius, so each trial needs just its own bucket.
	var extent := Vector2.ONE * (radius + 3.0)
	var lo := Vector2i(((at - extent) / 8.0).floor())
	var hi := Vector2i(((at + extent) / 8.0).floor())
	for z: int in range(lo.y, hi.y + 1):
		for x: int in range(lo.x, hi.x + 1):
			_occupied.get_or_add(Vector2i(x, z), []).append(Vector3(at.x, at.y, radius))


func _buckets(at: Vector2, radius: float) -> Array[Vector2i]:
	# As _obstacle, plus the widest gap two pieces can need.
	var extent := Vector2.ONE * (radius + 3.0 + GAP)
	var lo := Vector2i(((at - extent) / 8.0).floor())
	var hi := Vector2i(((at + extent) / 8.0).floor())
	var keys: Array[Vector2i] = []
	for z: int in range(lo.y, hi.y + 1):
		for x: int in range(lo.x, hi.x + 1):
			keys.append(Vector2i(x, z))
	return keys


func _add(piece: Dictionary) -> void:
	for key: Vector2i in _buckets(piece.at, piece.radius):
		_near.get_or_add(key, []).append(pieces.size())
	pieces.append(piece)


# Undo the latest pieces, newest first, so each index is last in its buckets.
func _truncate(size: int) -> void:
	while pieces.size() > size:
		var piece: Dictionary = pieces.pop_back()
		for key: Vector2i in _buckets(piece.at, piece.radius):
			_near[key].pop_back()


func _random() -> float:
	_roll += 1
	return SurfaceScatter.cell_hash(_seed, _roll, 370, 13) / 4294967296.0


func _try_piece(biome: StringName, at: Vector2, model: String, r: float, yaw: float,
		site: String, start: int) -> bool:
	if site == "downlink" and at.y - r <= DOWNLINK_FROM_Z_M:
		return false
	if maxf(absf(at.x), absf(at.y)) + r >= Terrain.HALF_M:
		return false
	if at.distance_to(BiomeData.centre(biome)) + r > BiomeData.reach(biome):
		return false
	# Most tries fall here: the middle's own cell is one of those below.
	if _blocked.has(Terrain.cell_at(at)):
		return false
	var cells: Dictionary[Vector2i, bool] = {}
	SurfaceScatter._mark_circle(cells, at, r)
	for cell: Vector2i in cells:
		if _blocked.has(cell):
			return false
	for other: Vector3 in _occupied.get(Vector2i((at / 8.0).floor()), []):
		if at.distance_to(Vector2(other.x, other.y)) < r + other.z:
			return false
	for i: int in _near.get(Vector2i((at / 8.0).floor()), []):
		var other := pieces[i]
		var gap := GAP if i < start else 0.04
		if at.distance_to(other.at) < r + float(other.radius) + gap:
			return false
	if on_dealt_path(at, r + (2.5 if site != "" else 0.82)):
		return false
	# A spoke wins within its reach on its side of the nearest-centre
	# bisector. Check the full disc, including between the slope samples.
	var centre := BiomeData.centre(biome)
	if at.length() <= BiomeData.reach(BiomeData.FARM) + r or BiomeData.biome_at(at) != biome:
		return false
	for id: StringName in SITES:
		if id == biome:
			continue
		var rival := BiomeData.centre(id)
		if at.distance_to(rival) > BiomeData.reach(id) + r:
			continue
		if (at - centre.lerp(rival, 0.5)).dot(rival.direction_to(centre)) <= r:
			return false
	var height := Terrain.height(at, {}, true)
	# Fit a plane through opposite samples. Keep verticals upright and
	# conform the base to the grade, rejecting steep or uneven footprints.
	var slope := Vector2.ZERO
	if not model in ["frozen_pond", "shipping_pallet", "drop_pod"]:
		for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			var rise := Terrain.height(at + axis * r, {}, true) - Terrain.height(at - axis * r, {}, true)
			slope += axis * rise / (2.0 * r)
	if slope.length() > 0.32:
		return false
	var low := height
	var high := height
	for i: int in (18 if r > 1.0 else 12):
		var point := at + Vector2.from_angle(TAU * i / (12 if i < 12 else 6)) * r * (1.0 if i < 12 else 0.55)
		if Terrain.is_deep(point, true):
			return false
		var h := Terrain.height(point, {}, true) - slope.dot(point - at)
		low = minf(low, h)
		high = maxf(high, h)
	if high - low > minf(0.13, r * 0.23):
		return false
	_add({"at": at, "radius": r, "model": model, "yaw": yaw, "y": low - 0.012, "slope": slope,
		"biome": biome, "site": site, "cluster": start, "cells": cells.keys()})
	return true


func _landmark(biome: StringName, site: String, target: Vector2) -> void:
	var start := pieces.size()
	var recipe: Array = RECIPES[site]
	var phase := _random() * TAU
	for attempt: int in 1800:
		var angle := phase + attempt * 2.399963
		var radius := sqrt(float(attempt % 600)) * 1.35
		var factor := 1.0 if attempt < 600 else (0.8 if attempt < 1200 else 0.63)
		if site != "downlink" and site in GANTRY_GROUPS and attempt < 600:
			# Stay by the chosen spot first, so each group reads where it was put.
			radius = sqrt(float(attempt)) * 0.6
		if site in RIDGE_INFILL or site == "downlink":
			# Search narrow shelves densely. Try smaller footprints nearby
			# before moving out to the rim, favouring full height.
			radius = attempt * (33.0 / 1800.0)
			var step := attempt % 9
			factor = 1.0 if step < 5 else (0.8 if step < 8 else 0.63)
		if _try_landmark(biome, site, recipe, target + Vector2.from_angle(angle) * radius, angle, factor, start):
			return
	# Nothing within about 33 m took it. Sweep the whole biome instead, nearest the chosen
	# spot first, each footprint size in turn. No random draws, and only seeds that got
	# here (they would have had no landmark) ever run it.
	var reach := BiomeData.reach(biome)
	var home := BiomeData.centre(biome)
	var spots: Array[Vector2] = []
	for z: int in range(-int(reach), int(reach) + 1, 2):
		for x: int in range(-int(reach), int(reach) + 1, 2):
			var spot := home + Vector2(x, z)
			if spot.distance_to(home) <= reach:
				spots.append(spot)
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(target) < b.distance_squared_to(target))
	for factor: float in [1.0, 0.8, 0.63, 0.5]:
		for spot: Vector2 in spots:
			for turn: int in 6:
				var angle := TAU * turn / 6.0
				if _try_landmark(biome, site, recipe, spot, angle, factor, start):
					return
	push_warning("No clear site for " + site)


## One try at the whole recipe, centred on `centre`. True if it all fits; else nothing is kept.
func _try_landmark(biome: StringName, site: String, recipe: Array, centre: Vector2, angle: float,
		factor: float, start: int) -> bool:
	for item: Array in recipe:
		var offset := Vector2(item[2], item[3]).rotated(angle) * factor
		var at := centre + offset
		var r: float = item[1] * factor
		if item[0] == "harvest_crate" or (item[0] == "env_old_lander_debris" and offset == Vector2.ZERO):
			# Nested in the crater or sitting on the preceding pallet.
			var base: Dictionary = pieces.back()
			var top := base.duplicate()
			top.model = item[0]
			top.radius = r
			top.support = pieces.size() - 1
			_add(top)
		elif not _try_piece(biome, at, item[0], r, -angle, site, start):
			if offset == Vector2.ZERO:
				break
			# Fan companions around the centre to adapt to existing rocks.
			var found := false
			for turn: int in range(1, 12):
				at = centre + offset.rotated(turn * 2.399963)
				if _try_piece(biome, at, item[0], r, -angle, site, start):
					found = true
					break
			if not found:
				break
	if pieces.size() - start == recipe.size():
		return true
	_truncate(start)
	return false


func _filler(biome: StringName, centre: Vector2, count: int, start: int) -> void:
	var menu: Array = FILL[biome]
	var pair: Array = menu[int(_random() * menu.size())]
	var base: float = pair[1]
	var landmark := pieces.size() > start
	var large := 0 if landmark else 1 + int(_random() * 2)
	var core := 2 if landmark else 4 + int(_random() * 2)
	# Attach the fringe directly to the core so small pieces cannot form
	# long chains when one side of the clump is blocked.
	var core_end := start
	for i: int in count:
		var scale: float
		if i < large:
			scale = 1.55 + _random() * 0.25
		elif i < core:
			scale = 0.88 + _random() * 0.29
		else:
			scale = 0.48 + _random() * 0.24
		var r := base * scale
		var model: String = pair[0] if i < core else pair[2]
		if pieces.size() == start:
			if not _try_piece(biome, centre, model, r, _random() * TAU, "", start):
				return
			continue
		if i <= core:
			core_end = pieces.size()
		for attempt: int in 18:
			var parent := pieces[start + int(_random() * (core_end - start))]
			var offset := Vector2.from_angle(_random() * TAU) * (float(parent.radius) + r + 0.06)
			var at: Vector2 = parent.at + offset
			if at.distance_to(centre) > (5.8 if landmark else 4.5):
				continue
			if _try_piece(biome, at, model, r, _random() * TAU, "", start):
				break
	if not landmark and pieces.size() - start < 7:
		_truncate(start)


func _place_site(biome: StringName, site: String) -> void:
	var start := pieces.size()
	_landmark(biome, site, SITES[biome][site])
	var landmark := pieces.size()
	# About one farm in fifty had no room for any filler on the first go; the others stay as they were.
	for go: int in FILLER_GOES:
		if landmark > start and pieces.size() == landmark:
			_filler(biome, pieces[start].at, 5, start)


## What a layout of drawn pieces on this farm rests on, besides the masks: SurfaceScatter.forget_props
## asks for forget() when those go. Pads are left out: the layouts lie on the natural ground.
static func made_from(world_seed: int) -> Array:
	return [world_seed, Terrain.pucker_cut, PathNetwork.lines()]


## Drops the kept layout.
static func forget() -> void:
	_made = []
	_pads.clear()
	_circles.clear()


static func same_farm(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i: int in a.size():
		if not is_same(a[i], b[i]):
			return false
	return true


func layout(world_seed: int) -> void:
	var now: Array = made_from(world_seed)
	if not same_farm(now, _made):
		_work_out(world_seed)
		_made = now
		_made_pieces.assign(pieces.map(func(piece: Dictionary) -> Dictionary: return piece.duplicate()))
		_made_near = _near
		_made_blocked = _blocked
		_made_occupied = _occupied
		return
	_seed = world_seed
	pieces.assign(_made_pieces.map(func(piece: Dictionary) -> Dictionary: return piece.duplicate()))
	_near = _made_near
	_blocked = _made_blocked
	_occupied = _made_occupied


func _work_out(world_seed: int) -> void:
	_seed = world_seed
	_roll = 0
	pieces = []
	# New ones: the last layout's are kept for the next opening.
	_near = {}
	_pads.clear()
	_reserve()
	var centres: Array[Vector2] = []
	var ridge_roll := 0
	for biome: StringName in SITES:
		for site: String in SITES[biome]:
			if site in RIDGE_INFILL or site in GANTRY_GROUPS:
				continue
			var start := pieces.size()
			_place_site(biome, site)
			if pieces.size() > start:
				centres.append(pieces[start].at)
		if biome == B:
			ridge_roll = _roll
	for biome: StringName in SITES:
		# Reserve the ground behind the slab before scattering field
		# clumps, without changing the earlier biomes' random sequence.
		if biome == P:
			for site: String in GANTRY_GROUPS:
				var start := pieces.size()
				_place_site(P, site)
				if pieces.size() > start:
					centres.append(pieces[start].at)
		var c := BiomeData.centre(biome)
		var reach := BiomeData.reach(biome)
		for i: int in 350:
			var at: Vector2 = c + Vector2.from_angle(_random() * TAU) * sqrt(_random()) * reach
			var spacing := 12.0 + _random() * 6.0
			var clear := true
			for other: Vector2 in centres:
				if at.distance_to(other) < spacing:
					clear = false
					break
			if clear:
				var start := pieces.size()
				_filler(biome, at, 10 + int(_random() * 7), start)
				if pieces.size() > start:
					centres.append(at)

	# Continue the ridge sequence independently of rolls spent on the other biomes.
	_roll = ridge_roll
	for site: String in RIDGE_INFILL:
		_place_site(B, site)


static func install(world: Node) -> void:
	world.add_child(OuterFill.new())


func _ready() -> void:
	name = "OuterFill"
	build(GameState.world_seed)
	GameState.terrain_changed.connect(_queue_refresh)
	GameState.stone_changed.connect(_queue_refresh)
	GameState.structures_changed.connect(_queue_refresh)
	GameState.world_seed_changed.connect(_reseed, CONNECT_DEFERRED)


func _reseed() -> void:
	if _seed != GameState.world_seed:
		build(GameState.world_seed)


# One redraw at the end of the frame, however many edits it held.
func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


# The GLBs use voxel units, sometimes with an asymmetric origin (windsock).
# Fit the furthest actual vertex to the reserved circle, including emit parts.
func _model_info(model: String) -> Dictionary:
	if not _infos.has(model):
		_infos[model] = _read_model(model)
	return _infos[model].duplicate()


func _read_model(model: String) -> Dictionary:
	var path := ROOT + model + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("OuterFill: missing model " + path)
		return {}
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("OuterFill: unreadable model " + path)
		return {}
	var root := scene.instantiate()
	# Collapse the GLB colour surfaces into one draw per model per chunk.
	var parts: Array[Dictionary] = []
	BigScatter._gather_stone(root, Transform3D.IDENTITY, parts)
	root.free()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var radius := 0.0
	var bottom := INF
	var top := -INF
	for part: Dictionary in parts:
		# At this scale the library cream reads as sand against lavender.
		# Cool only the snow on these instances, leaving the GLBs untouched.
		var color: Color = part.color
		if model in ["env_frost_rock", "env_frost_patch"] and color.is_equal_approx(Color("#FFE4AC")):
			color = Color("#DEEEFF")
		var offset := vertices.size()
		for v: Vector3 in part.verts:
			radius = maxf(radius, Vector2(v.x, v.z).length())
			bottom = minf(bottom, v.y)
			top = maxf(top, v.y)
			colors.append(color)
		vertices.append_array(part.verts)
		normals.append_array(part.norms)
		if part.indices.is_empty():
			for i: int in range(offset, vertices.size()):
				indices.append(i)
		else:
			for index: int in part.indices:
				indices.append(offset + index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _clay)
	return {"mesh": mesh, "radius": radius, "bottom": bottom, "height": top - bottom}


func build(world_seed: int) -> void:
	for child: Node in get_children():
		child.free()
	_groups.clear()
	_steam.clear()
	layout(world_seed)
	_clay.vertex_color_use_as_albedo = true
	_clay.vertex_color_is_srgb = true
	_clay.roughness = 0.74
	var models := {}
	for i: int in pieces.size():
		var p := pieces[i]
		if not models.has(p.model):
			models[p.model] = _model_info(p.model)
			models[p.model].index = models.size() - 1
		var info: Dictionary = models[p.model]
		if not info.has("mesh"):
			p.height = 0.0
			continue
		var s: float = p.radius / info.radius
		var y: float = p.y
		if p.has("support"):
			var support: Dictionary = pieces[p.support]
			y += support.height if p.model == "harvest_crate" else support.height * 0.25
		p.height = s * info.height
		var at: Vector2 = p.at
		var chunk := Vector2i((at / CHUNK).floor())
		var origin := Vector3(chunk.x * CHUNK, 0, chunk.y * CHUNK)
		var pos := Vector3(at.x, y, at.y)
		var plane := Basis.IDENTITY
		plane.x.y = p.slope.x
		plane.z.y = p.slope.y
		p.pose = Transform3D(plane * Basis(Vector3.UP, p.yaw).scaled(Vector3.ONE * s), pos - origin - Vector3.UP * s * info.bottom)
		if p.model == "steam_vent":
			_steam[i] = steam_at(self, pos + Vector3.UP * p.height * 0.55)
		var key := Vector3i(chunk.x, info.index, chunk.y)
		if not _groups.has(key):
			_groups[key] = {"ids": [], "origin": origin, "mesh": info.mesh}
		_groups[key].ids.append(i)
	for group: Dictionary in _groups.values():
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = group.mesh
		multi.instance_count = group.ids.size()
		group.multi = multi
		var drawing := MultiMeshInstance3D.new()
		drawing.position = group.origin
		drawing.multimesh = multi
		drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(drawing)
	_refresh()


static func steam_at(parent: Node, pos: Vector3) -> CPUParticles3D:
	var puff := SphereMesh.new()
	puff.radial_segments = 8
	puff.rings = 4
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	puff.material = mat
	var mist := CPUParticles3D.new()
	mist.mesh = puff
	mist.amount = 6
	mist.lifetime = 2.6
	mist.preprocess = 2.6
	mist.direction = Vector3(0.18, 1, 0)
	mist.spread = 12
	mist.gravity = Vector3.ZERO
	mist.initial_velocity_min = 0.62
	mist.initial_velocity_max = 0.85
	mist.scale_amount_min = 0.36
	mist.scale_amount_max = 0.65
	mist.color_ramp = Gradient.new()
	mist.color_ramp.colors = PackedColorArray([Color(1, 0.95, 0.87, 0.55), Color(0.84, 0.92, 1, 0)])
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.position = pos
	parent.add_child(mist)
	return mist


## A piece that would lie on a country trail is never drawn. It stays in `pieces`, because finds are dealt around it.
func on_trail(piece: Dictionary) -> bool:
	# A crate goes with the pallet under it.
	var base: Dictionary = pieces[piece.support] if piece.has("support") else piece
	return -DrawnPaths.FootPaths.trail_inset(base.at) < base.radius


func _refresh() -> void:
	_refresh_queued = false
	# Expand each structure once per edit, including its rotated footprint.
	var built: Dictionary[Vector2i, bool] = UmbraCamp.cells().duplicate()
	built.merge(CupboardCrack.cells())
	built.merge(SnowBank.cells())
	built.merge(SnowPlay.cells())
	built.merge(GameState.Castles.clearing())
	built.merge(GameState.Shoes.clearing())
	built.merge(Structures.Lots.cells())
	for origin: Vector2i in GameState.structures:
		var rec: Dictionary = GameState.structures[origin]
		for cell: Vector2i in Structures.footprint(origin, rec.kind, int(rec.get("rot", 0))):
			built[cell] = true
	_hidden.clear()
	for group: Dictionary in _groups.values():
		var multi: MultiMesh = group.multi
		var shown := 0
		for i: int in group.ids:
			var p := pieces[i]
			var clear := not on_trail(p)
			for cell: Vector2i in p.cells:
				if GameState.dug.has(cell) or GameState.stone_pieces.has(cell) or built.has(cell):
					clear = false
					break
			if not clear:
				_hidden[i] = true
			if _steam.has(i):
				_steam[i].visible = clear
			if clear:
				multi.set_instance_transform(shown, p.pose)
				shown += 1
		multi.visible_instance_count = shown
