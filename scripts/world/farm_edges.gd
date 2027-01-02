class_name FarmEdges
extends Node3D
## Where things meet the ground, and where the map ends (slice 470).
## Low drifts of earth with rounded pebbles lie round the feet of rocks and landmarks, and past the
## driving limit a bank of rounded boulders closes the land. Drawn only: nothing here has a body,
## and no other layout reads it. The drifts wear the ground's own material, so they take each biome's
## colour, light and season from the ground they lie on. The boulders are rock (slice 504): each
## biome has its own kind, with a pale top, a dark foot and the ground's dust on the lee side.

## [PLACEHOLDER] Its own random numbers, so no other layout moves.
const SALT: int = 470
## Only what the camera sees is drawn: what lies in the view and this far round it, m, packed again
## when the view has moved by a step.
const VIEW_MARGIN_M: float = 3.0
const VIEW_STEP_M: float = 6.0
## [PLACEHOLDER] One drift for each such length of a foot, and how many in a hundred are left out.
const FOOT_STEP_M: float = 1.25
const FOOT_GAPS: int = 34
const FOOT_REACH_M: float = 0.75
## [PLACEHOLDER] Boulder groups along the edge: one for each such length.
const GROUP_STEP_M: float = 4.0
## [PLACEHOLDER] Half width where loose soil and chips gather at the foot of a boulder.
const SKIRT_FROM_M: float = 1.4
## [PLACEHOLDER] Loose pebbles on the last stretch before the edge: one place for each such length, and how deep it is.
const STRAY_STEP_M: float = 3.2
const STRAY_DEEP_M: float = 13.0
## [PLACEHOLDER] Loose pebbles on the open ground of two bare biomes: how many are tried, and how far from its middle.
const STONY: Dictionary[StringName, int] = {&"basalt_ridge": 130, &"frost_flats": 70}
const STONY_REACH_M: float = 48.0
## Colours kept in a mesh end at 1, so meshes are drawn this much darker and their copies as much brighter.
const PALEST: float = 2.2
## [PLACEHOLDER] How far a boulder leans, in radians.
const LEAN: float = 0.16
## The least open ground between the land's edge and a boulder.
const EDGE_CLEAR_M: float = 0.25
## [PLACEHOLDER] Each biome's rock, unlike the ground it lies on, and how tall it stands for its width.
const ROCKS: Dictionary[StringName, Color] = {&"farm": Color("#a08d7c"), &"badlands": Color("#ba7463"), &"frost_flats": Color("#6f86b8"),
	&"basalt_ridge": Color("#4c4660"), &"landing_field": Color("#7f6a7c"), &"lab_quarter": Color("#8a6a6c")}
const TALL: Dictionary[StringName, float] = {&"farm": 0.85, &"badlands": 1.0, &"frost_flats": 0.8, &"basalt_ridge": 1.25, &"landing_field": 0.8, &"lab_quarter": 0.9}
## A boulder this near another biome may be of that one's kind.
const KIND_MIX_M: float = 7.0
const ROCK_SHADER: Shader = preload("res://assets/shaders/edge_rock.gdshader")

static var _foot_mesh: ArrayMesh
static var _boulder_mesh: ArrayMesh
static var _slab_mesh: ArrayMesh
static var _plate_mesh: ArrayMesh
static var _rock: ShaderMaterial

var feet: Array[Dictionary] = []
var boulders: Array[Dictionary] = []
var skirts: Array[Dictionary] = []
var ribs: Array[Dictionary] = []
var _drifts: Array[Dictionary] = []
## The camera pans and zooms without turning.
var _projected: Dictionary[MultiMesh, PackedVector2Array] = {}
var _turn: Basis
var _ground: TerrainGround
## The cells no drift may touch, kept for the border stones (FarmBorders).
var kept: Dictionary[Vector2i, bool] = {}
## What the drifts lie round, kept for them too.
var stands: Array[Dictionary] = []
var _seed: int
var _by_cell: Dictionary[Vector2i, PackedInt32Array] = {}
var _feet_drawn: MultiMesh
var _bank_drawn: MultiMesh
var _slabs_drawn: MultiMesh
var _plates_drawn: MultiMesh
## Keep layout order within each drawing.
var _by_shape: Array[Array] = []
## The feet an edit has taken away for now, by index.
var _hidden: Dictionary[int, bool] = {}
## What the last packing saw: the camera's place in steps and the size of its view.
var _seen: Array = []
var _refresh_queued: bool = false
var _kept_story: Array = []
var _night: float = -1.0


static func install(world: Node, ground: TerrainGround) -> void:
	var edges := FarmEdges.new()
	edges.name = "FarmEdges"
	edges._ground = ground
	world.add_child(edges)


func _ready() -> void:
	build(GameState.world_seed)
	GameState.terrain_changed.connect(_queue_refresh)
	GameState.stone_changed.connect(_queue_refresh)
	GameState.structures_changed.connect(_queue_refresh)
	GameState.second_changed.connect(_on_second_changed)
	GameState.world_seed_changed.connect(_reseed, CONNECT_DEFERRED)


func _on_second_changed() -> void:
	if _story_cells() != _kept_story:
		_queue_refresh()


## Where a visitor's pod or a kept story piece stands now.
static func _story_cells() -> Array:
	return PingCase.pod_cells(PingCase.of(GameState.second_state)) + NanaCase.kept_cells(NanaCase.of(GameState.second_state))


func _reseed() -> void:
	if _seed != GameState.world_seed:
		build(GameState.world_seed)


func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


static func _roll(world_seed: int, i: int, j: int, salt: int) -> float:
	return SurfaceScatter.cell_hash(world_seed, i, j, SALT + salt) / 4294967296.0


## Everything with a wide foot on open ground: `at`, `half` (its half size) and the `cells` it stands on.
static func anchors(world_seed: int, filler: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for prop: Dictionary in BigScatter.props(world_seed):
		var size: Vector3 = prop["size"]
		out.append({"at": prop["at"], "half": Vector2(size.x, size.z) * 0.45, "cells": prop["cells"]})
	for rock: Vector2i in HillDressing.rocks(world_seed):
		out.append({"at": Vector2(rock), "half": HillDressing.rock_half_m(rock, world_seed) * 0.94, "cells": []})
	for piece: Dictionary in filler:
		if float(piece["radius"]) >= 0.8 and not piece.has("support"):
			out.append({"at": piece["at"], "half": Vector2.ONE * float(piece["radius"]) * 0.86, "cells": piece["cells"]})
	for places: Dictionary in [FrostDressing.landmark_footprints(), RelayArchLandmarks.landmark_footprints(), BasaltDressing.landmark_footprints()]:
		for label: String in places:
			var foot: Rect2 = places[label]
			if foot.size.x > 1.5 and label != "CooledFlow":
				out.append({"at": foot.get_center(), "half": foot.size * 0.44, "cells": []})
	return out


## `ways` false leaves the roads out, for what lies along them (GroundPieces).
## The cells no drift may touch: ways, water, story places, signs, ore and whatever else has a use.
static func keep_clear(world_seed: int, ways: bool = true) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	if ways:
		out.merge(BigScatter.lane_cells())
		out.merge(BigScatter.branch_cells())
	for cell: Vector2i in OrePocket.cells(world_seed):
		out[cell] = true
	SurfaceScatter._mark_box(out, Vector2.ZERO, Vector2.ONE * (BiomeData.PLOT_HALF_M + 1.0))
	for id: StringName in BiomeData.ids():
		SurfaceScatter._mark_box(out, BiomeData.marker(id), Vector2.ONE * (BiomeData.PAD_HALF_M + 1.0))
	for box: Vector4 in BiomeData.first_spots(world_seed):
		SurfaceScatter._mark_box(out, Vector2(box.x, box.y), Vector2(box.z, box.w))
	for places: Dictionary in [FarmYard.landmark_footprints(), MaybeShed.landmark_footprints(), ClaimPatch.landmark_footprints(),
			RiverPumpSite.landmark_footprints(), SurveyPins.landmark_footprints(), GroundfallCamp.landmark_footprints(),
			BShiftHatch.landmark_footprints(), QuietHouseDoor.landmark_footprints(), QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints(),
			LandingDressing.landmark_footprints()]:
		SurfaceScatter._mark_footprints(out, places)
	for entry: Dictionary in ExitSignposts.signs():
		SurfaceScatter._mark_circle(out, entry["at"], 1.5)
		SurfaceScatter._mark_circle(out, DrawnPosts.exit_sign(entry), 1.5)
	for at: Vector2 in PathNetwork.entrances():
		SurfaceScatter._mark_circle(out, at, 3.0)
	for door: Vector3 in BigScatter.surface_ways_in():
		SurfaceScatter._mark_circle(out, Vector2(door.x, door.z), 3.0)
	for feature: Dictionary in FrostDressing._rolled(world_seed).features:
		if feature["kind"] == FrostDressing.Kind.POOL:
			var shape: Vector4 = feature["shape"]
			SurfaceScatter._mark_circle(out, Vector2(shape.x, shape.y), shape.z)
	return out


## Whether a drift may lie on `cell`.
static func _cell_open(cell: Vector2i, kept: Dictionary[Vector2i, bool]) -> bool:
	return not (kept.has(cell) or BiomeData.is_road_cell(cell) or BiomeData.is_plaza_cell(cell) or BiomeMarkers.is_blocked_cell(cell)
			or WestRiver.is_near(cell) or PuckerLake.clear_cell(cell))


## The drifts round every foot: `at`, `turn`, `scale`, `tone`, and in `cells` both the ground each lies on and
## the ground its rock stands on, as it goes when either is dug or built on.
## `clear` and `round_these` are keep_clear and anchors, when the caller has them already.
static func layout_feet(world_seed: int, filler: Array[Dictionary], clear: Dictionary[Vector2i, bool] = {}, round_these: Array[Dictionary] = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kept: Dictionary[Vector2i, bool] = keep_clear(world_seed) if clear.is_empty() else clear
	var open: Dictionary[Vector2i, bool] = {}
	var index: int = 0
	for anchor: Dictionary in (anchors(world_seed, filler) if round_these.is_empty() else round_these):
		index += 1
		var half: Vector2 = anchor["half"]
		var middle: Vector2 = anchor["at"]
		var count: int = maxi(4, roundi(TAU * sqrt((half.x * half.x + half.y * half.y) * 0.5) / FOOT_STEP_M))
		var from: float = _roll(world_seed, index, 0, 1) * TAU
		for i: int in count:
			if _roll(world_seed, index, i, 2) * 100.0 < FOOT_GAPS:
				continue
			var way := Vector2.from_angle(from + TAU * (i + 0.5 * _roll(world_seed, index, i, 3)) / count)
			# Between an oval and a box, as the rocks' feet are.
			var reach: float = pow(pow(absf(way.x) / half.x, 3.0) + pow(absf(way.y) / half.y, 3.0), -1.0 / 3.0)
			var size: float = lerpf(0.7, 1.25, _roll(world_seed, index, i, 4)) * clampf(half.length() / 2.2, 0.65, 1.15)
			var at: Vector2 = middle + way * (reach + 0.10 * size)
			if maxf(absf(at.x), absf(at.y)) > Terrain.HALF_M - 1.0:
				continue
			var cells: Dictionary[Vector2i, bool] = {}
			SurfaceScatter._mark_circle(cells, at, FOOT_REACH_M * size)
			if not _fits(at, cells, open, kept):
				continue
			for cell: Vector2i in anchor["cells"]:
				cells[cell] = true
			var out_way := Vector2(way.x / half.x, way.y / half.y).normalized()
			out.append({"at": at, "turn": atan2(out_way.x, out_way.y) + 0.5 * (_roll(world_seed, index, i, 5) - 0.5), "scale": size,
				"tone": lerpf(0.93, 1.06, _roll(world_seed, index, i, 6)), "cells": cells.keys()})
	# Then a few loose ones, thicker towards the edge, so the bank does not start from bare ground.
	var half: float = Terrain.HALF_M
	for i: int in roundi(8.0 * half / STRAY_STEP_M):
		var along: float = (i + _roll(world_seed, i, 0, 31)) * STRAY_STEP_M
		var deep: float = 1.5 + STRAY_DEEP_M * pow(_roll(world_seed, i, 0, 32), 1.6)
		var at := Vector2(clampf(fposmod(along, 2.0 * half) - half, 1.5 - half, half - 1.5), deep - half).rotated(floori(along / (2.0 * half)) * PI * 0.5)
		var size: float = lerpf(0.7, 1.5, _roll(world_seed, i, 0, 33))
		var cells: Dictionary[Vector2i, bool] = {}
		SurfaceScatter._mark_circle(cells, at, FOOT_REACH_M * size)
		if _fits(at, cells, open, kept):
			out.append({"at": at, "turn": _roll(world_seed, i, 0, 34) * TAU, "scale": size,
				"tone": lerpf(0.93, 1.06, _roll(world_seed, i, 0, 35)), "cells": cells.keys()})
	# The ridge and the flats have few plants, so stones break up their open ground.
	for id: StringName in STONY:
		var middle: Vector2 = BiomeData.centre(id)
		for i: int in STONY[id]:
			var at: Vector2 = middle + Vector2.from_angle(TAU * _roll(world_seed, i, STONY[id], 41)) * STONY_REACH_M * sqrt(_roll(world_seed, i, STONY[id], 42))
			var size: float = lerpf(0.8, 1.7, _roll(world_seed, i, STONY[id], 43))
			var cells: Dictionary[Vector2i, bool] = {}
			SurfaceScatter._mark_circle(cells, at, FOOT_REACH_M * size)
			if maxf(absf(at.x), absf(at.y)) < half - 1.5 and BiomeData.biome_at(at) == id and _fits(at, cells, open, kept):
				out.append({"at": at, "turn": _roll(world_seed, i, STONY[id], 44) * TAU, "scale": size,
					"tone": lerpf(0.96, 1.12, _roll(world_seed, i, STONY[id], 45)), "cells": cells.keys()})
	return out


static func _fits(at: Vector2, cells: Dictionary[Vector2i, bool], open: Dictionary[Vector2i, bool], kept: Dictionary[Vector2i, bool]) -> bool:
	for cell: Vector2i in cells:
		if not open.has(cell):
			open[cell] = _cell_open(cell, kept)
		if not open[cell]:
			return false
	return not (Terrain.is_deep(at, true) or PuckerLake.reserved(at, 1.0) or OuterFill.on_dealt_path(at, 0.7))


## The boulders past the edge, all of them outside the land: `at`, `size` (half widths and height), `turn`, `tone`, `kind`, `shape`.
static func layout_boulders(world_seed: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var half: float = Terrain.HALF_M
	var slots: int = roundi(8.0 * half / GROUP_STEP_M)
	for i: int in slots:
		# Groups thicken and thin along the edge, and the corners are always closed.
		var along: float = (i + _roll(world_seed, i, 0, 11) * 1.7) / slots * 8.0 * half
		var side: int = floori(along / (2.0 * half)) % 4
		var run: float = fposmod(along, 2.0 * half) - half
		var thick: float = 0.5 + 0.5 * sin(along * 0.21 + _roll(world_seed, 0, 0, 12) * TAU)
		thick = maxf(thick, smoothstep(half - 16.0, half - 4.0, absf(run)))
		var far: bool = i % 3 == 0
		for row: int in (2 if far else 1):
			var big: float = lerpf(0.6, 2.8, pow(_roll(world_seed, i, row, 13), 1.4) * (0.35 + 0.65 * thick))
			var out_m: float = lerpf(3.0, 11.0, _roll(world_seed, i, row, 14)) if row == 0 else lerpf(13.0, 27.0, _roll(world_seed, i, row, 14))
			# A corner's groups follow it round.
			var seat := Vector2(run * (1.0 + out_m / half), -half - out_m).rotated(side * PI * 0.5)
			_boulder(out, world_seed, seat, big, i, row * 10)
			var small: int = 1 + roundi(3.0 * thick * _roll(world_seed, i, row, 15) + 0.8)
			var turn: float = _roll(world_seed, i, row, 16) * TAU
			for n: int in small:
				var size: float = big * lerpf(0.24, 0.62, _roll(world_seed, i, row * 10 + n, 17))
				var step: float = big * 0.92 + size * lerpf(0.55, 1.6, _roll(world_seed, i, row * 10 + n, 18))
				_boulder(out, world_seed, seat + Vector2.from_angle(turn + n * 1.9) * step, size, i, row * 10 + n + 1)
	return out


static func _boulder(out: Array[Dictionary], world_seed: int, at: Vector2, size: float, i: int, n: int) -> void:
	var wide := Vector2(size, size * lerpf(0.74, 1.0, _roll(world_seed, i, n, 21)))
	var out_m: float = maxf(absf(at.x), absf(at.y)) - Terrain.HALF_M
	if out_m < size * boulder_reach() + EDGE_CLEAR_M:
		return
	# Where two biomes meet, both kinds of rock lie on both sides.
	var from: Vector2 = at + Vector2.from_angle(TAU * _roll(world_seed, i, n, 25)) * KIND_MIX_M * _roll(world_seed, i, n, 26)
	var kind: StringName = BiomeData.biome_at(from.clampf(-Terrain.HALF_M, Terrain.HALF_M))
	# Never so tall that it hides the land from the camera, which looks down at 35 degrees.
	var tall: float = minf(size * TALL[kind] * lerpf(0.62, 1.35, _roll(world_seed, i, n, 22)), 0.45 * out_m + 0.2)
	tall = minf(tall, maxf(0.35 * size, out_m - GroundRelief.drawn_rise(at, Terrain.HALF_M)))
	out.append({"at": at, "size": Vector3(wide.x, tall, wide.y), "kind": kind, "turn": _roll(world_seed, i, n, 23) * TAU,
		"tone": lerpf(0.86, 1.10, _roll(world_seed, i, n, 24)), "shape": _shape(kind, size, _roll(world_seed, i, n, 27))})


## [PLACEHOLDER] More standing slabs in rough country, more flakes in the frost and among the small stones.
static func _shape(kind: StringName, size: float, roll: float) -> int:
	var slab: float = 0.39 if kind == &"basalt_ridge" or kind == &"badlands" else 0.18
	var plate: float = 0.32 if kind == &"frost_flats" else 0.10
	if size < 0.8:
		plate += 0.28
	if roll < plate:
		return 2
	return 1 if roll >= 1.0 - slab else 0


## How far a boulder of size 1 reaches from its middle.
static func boulder_reach() -> float:
	return 1.32


func build(world_seed: int) -> void:
	for child: Node in get_children():
		child.free()
	_seed = world_seed
	_by_cell.clear()
	_projected.clear()
	skirts.clear()
	var filler: Array[Dictionary] = []
	var outer := get_node_or_null("../OuterFill") as OuterFill if get_parent() else null
	if outer != null:
		filler = outer.pieces
	kept = keep_clear(world_seed)
	stands = anchors(world_seed, filler)
	feet = layout_feet(world_seed, filler, kept, stands)
	boulders = layout_boulders(world_seed)
	for i: int in feet.size():
		var foot: Dictionary = feet[i]
		var at: Vector2 = foot["at"]
		foot["pose"] = Transform3D(_lie(at) * Basis(Vector3.UP, foot["turn"]).scaled(Vector3.ONE * float(foot["scale"])),
				Vector3(at.x, Terrain.height(at, {}, true), at.y))
		foot["colour"] = _colour(at, foot["tone"])
		for cell: Vector2i in foot["cells"]:
			_by_cell.get_or_add(cell, PackedInt32Array()).append(i)
	_by_shape = [[] as Array[Dictionary], [] as Array[Dictionary], [] as Array[Dictionary]]
	for rock: Dictionary in boulders:
		_by_shape[rock["shape"]].append(rock)
		var at: Vector2 = rock["at"]
		var turn: float = rock["turn"]
		var lean := Basis(Vector3(cos(turn * 3.0), 0.0, sin(turn * 3.0)), LEAN)
		rock["pose"] = Transform3D(lean * Basis(Vector3.UP, turn).scaled_local(rock["size"]), Vector3(at.x, bank_y(at), at.y))
		rock["colour"] = _colour(at, 1.0)
		rock["rock"] = rock_colour(rock["kind"], rock["tone"])
		if rock["size"].x >= SKIRT_FROM_M:
			_skirt(rock, skirts.size())
	ribs = _ribs(world_seed)
	_by_shape[2].append_array(ribs)
	_drifts = feet + skirts
	_feet_drawn = _draw("Feet", foot_mesh(), _drifts.size())
	_bank_drawn = _draw("Bank", boulder_mesh(), _by_shape[0].size(), true)
	_slabs_drawn = _draw("Slabs", slab_mesh(), _by_shape[1].size(), true)
	_plates_drawn = _draw("Plates", plate_mesh(), _by_shape[2].size(), true)
	_refresh()


## [PLACEHOLDER] A handful of long, low pillows per side, nearly parallel with the bank.
func _ribs(world_seed: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var half: float = Terrain.HALF_M
	for side: int in 4:
		var angle: float = side * PI * 0.5
		for i: int in 6:
			var run: float = (i + lerpf(0.16, 0.84, _roll(world_seed, side, i, 61))) * half / 3.0 - half
			var deep: float = lerpf(9.0, 24.0, _roll(world_seed, side, i, 62))
			var at := Vector2(run, -half - deep).rotated(angle)
			var turn: float = -angle + lerpf(-0.36, 0.36, _roll(world_seed, side, i, 63))
			var size := Vector3(lerpf(2.3, 2.9, _roll(world_seed, side, i, 64)),
					lerpf(0.65, 0.98, _roll(world_seed, side, i, 65)), lerpf(0.60, 0.75, _roll(world_seed, side, i, 66)))
			var kind: StringName = BiomeData.biome_at(at.clampf(-half, half))
			var tone: float = lerpf(0.85, 1.02, _roll(world_seed, side, i, 67))
			out.append({"at": at, "size": size, "shape": 2, "turn": turn, "kind": kind, "tone": tone,
				"pose": _on_bank(at, Basis(Vector3.UP, turn).scaled_local(size)),
				"colour": _colour(at, 1.0), "rock": rock_colour(kind, tone)})
	return out


## [PLACEHOLDER] Three broken arcs of soil, their pebbles facing away from the stone.
func _skirt(rock: Dictionary, index: int) -> void:
	var size: Vector3 = rock["size"]
	var wide := Vector2(size.x, size.z * (0.48 if rock["shape"] == 1 else 0.87))
	var start: float = TAU * _roll(_seed, index, 0, 51)
	for i: int in 3:
		var way := Vector2.from_angle(start + TAU * i / 3.0 + 0.45 * _roll(_seed, index, i, 52))
		var at: Vector2 = rock["at"] + (wide * way).rotated(-rock["turn"])
		var scale_m: float = lerpf(1.0, 1.5, _roll(_seed, index, i, 53))
		if maxf(absf(at.x), absf(at.y)) - Terrain.HALF_M < scale_m + EDGE_CLEAR_M:
			continue
		var normal: Vector2 = (way / wide).rotated(-rock["turn"])
		var face := Basis(Vector3.UP, atan2(normal.x, normal.y))
		var pose: Transform3D = _on_bank(at, face.scaled(Vector3.ONE * scale_m), FOOT_REACH_M)
		skirts.append({"at": at, "pose": pose, "colour": _colour(at, 1.0)})


## Take the slope across the footprint so that long pieces follow the bank.
static func _on_bank(at: Vector2, basis: Basis, reach: float = 1.0) -> Transform3D:
	var y: float = bank_y(at)
	var x := Vector2(basis.x.x, basis.x.z) * reach
	var z := Vector2(basis.z.x, basis.z.z) * 0.5
	# Seat one end even on a sharp crest.
	basis.x.y = (bank_y(at + x) - y) / reach
	basis.z.y = bank_y(at + z) - bank_y(at - z)
	return Transform3D(basis, Vector3(at.x, y, at.y))


## A piece upright but with its foot along the slope of the land at `at`.
static func _lie(at: Vector2) -> Basis:
	var rise := Vector2(Terrain.height(at + Vector2.RIGHT * 0.5, {}, true) - Terrain.height(at + Vector2.LEFT * 0.5, {}, true),
			Terrain.height(at + Vector2.DOWN * 0.5, {}, true) - Terrain.height(at + Vector2.UP * 0.5, {}, true))
	return Basis(Vector3(1.0, rise.x, 0.0), Vector3.UP, Vector3(0.0, rise.y, 1.0))


## The height of the drawn ground at `at`, past the edge.
static func bank_y(at: Vector2) -> float:
	return Terrain.height(at.clampf(-Terrain.HALF_M, Terrain.HALF_M), {}, true) + GroundRelief.drawn_rise(at, Terrain.HALF_M)


func _colour(at: Vector2, tone: float) -> Color:
	var tint: Color = _ground._apron_colour(at) if _ground != null else Color.WHITE
	return Color(tint.r * tone, tint.g * tone, tint.b * tone) * PALEST


static func rock_colour(kind: StringName, tone: float) -> Color:
	var own: Color = ROCKS[kind].srgb_to_linear()
	return Color(own.r * tone, own.g * tone, own.b * tone)


## One material for every boulder and border stone.
static func rock_material() -> ShaderMaterial:
	if _rock == null:
		_rock = ShaderMaterial.new()
		_rock.shader = ROCK_SHADER
	return _rock


func _draw(label: String, mesh: Mesh, count: int, rock: bool = false) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = rock
	multi.mesh = mesh
	multi.instance_count = count
	var drawing := MultiMeshInstance3D.new()
	drawing.name = label
	drawing.multimesh = multi
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if rock:
		drawing.material_override = rock_material()
	elif _ground != null:
		drawing.material_override = _ground.material
	add_child(drawing)
	return multi


## Repack the drifts after an edit: none on a dug, paved or built cell, nor where a kept story piece stands.
func _refresh() -> void:
	_refresh_queued = false
	_hidden.clear()
	_kept_story = _story_cells()
	var taken: Array = [GameState.dug.keys(), GameState.stone_pieces.keys(), _kept_story, Structures.Lots.cells().keys(), GameState.Castles.clearing().keys(), GameState.Shoes.clearing().keys(), UmbraCamp.cells().keys(), CupboardCrack.cells().keys(), SnowBank.cells().keys(), SnowPlay.cells().keys(), TownFronts.shown_cells().keys()]
	for origin: Vector2i in GameState.structures:
		var rec: Dictionary = GameState.structures[origin]
		taken.append(Structures.footprint(origin, str(rec.get("kind", "")), int(rec.get("rot", 0))))
	for cells: Array in taken:
		for cell: Vector2i in cells:
			for i: int in _by_cell.get(cell, PackedInt32Array()):
				_hidden[i] = true
	_seen = _view()
	_pack()


func _process(_delta: float) -> void:
	if _ground != null and _ground.night != _night:
		_night = _ground.night
		rock_material().set_shader_parameter("night", _night)
	if _view() != _seen:
		_seen = _view()
		_pack()


## Where the camera looks, in whole steps, and how wide and high its view is; empty when there is no such camera.
func _view() -> Array:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return []
	var turn: Basis = camera.global_basis.orthonormalized()
	var at: Vector3 = camera.global_position * turn
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var wide: float = screen.x / maxf(screen.y, 1.0)
	var size := Vector2(camera.size * wide, camera.size) if camera.keep_aspect == Camera3D.KEEP_HEIGHT else Vector2(camera.size, camera.size / wide)
	return [Vector2(at.x + camera.h_offset, at.y + camera.v_offset).snappedf(VIEW_STEP_M), size.snappedf(VIEW_STEP_M), turn]


## Draw only the pieces in view.
func _pack() -> void:
	if not _seen.is_empty() and (_projected.is_empty() or _turn != _seen[2]):
		_turn = _seen[2]
		_project(_feet_drawn, _drifts)
		_project(_bank_drawn, _by_shape[0])
		_project(_slabs_drawn, _by_shape[1])
		_project(_plates_drawn, _by_shape[2])
	_pack_into(_feet_drawn, _drifts, _hidden)
	_pack_into(_bank_drawn, _by_shape[0], {})
	_pack_into(_slabs_drawn, _by_shape[1], {})
	_pack_into(_plates_drawn, _by_shape[2], {})


func _project(multi: MultiMesh, pieces: Array[Dictionary]) -> void:
	var points := PackedVector2Array()
	for piece: Dictionary in pieces:
		var at: Vector3 = piece["pose"].origin
		points.append(Vector2(_turn.x.dot(at), _turn.y.dot(at)))
	_projected[multi] = points


## `first` is the number the list's first piece has in `hidden`.
func _pack_into(multi: MultiMesh, all: Array[Dictionary], hidden: Dictionary, first: int = 0) -> void:
	var middle := Vector2.ZERO
	var reach := Vector2.INF
	var right := Vector3.RIGHT
	var up := Vector3.UP
	if not _seen.is_empty():
		middle = _seen[0]
		# Half a step each for the rounded place and size.
		reach = (_seen[1] as Vector2) * 0.5 + Vector2.ONE * (VIEW_MARGIN_M + VIEW_STEP_M * 0.75)
		right = (_seen[2] as Basis).x
		up = (_seen[2] as Basis).y
	var points: PackedVector2Array = _projected.get(multi, PackedVector2Array())
	var shown: int = 0
	for i: int in all.size():
		if not points.is_empty():
			var delta: Vector2 = points[i] - middle
			if absf(delta.x) > reach.x or absf(delta.y) > reach.y:
				continue
		elif not _seen.is_empty():
			var at: Vector3 = all[i]["pose"].origin
			if absf(right.dot(at) - middle.x) > reach.x or absf(up.dot(at) - middle.y) > reach.y:
				continue
		if hidden.has(first + i):
			continue
		var pose: Transform3D = all[i]["pose"]
		_write_copy(multi, shown, pose, all[i]["colour"], all[i]["rock"] if multi.use_custom_data else Color.WHITE)
		shown += 1
	multi.visible_instance_count = shown


func _write_copy(multi: MultiMesh, slot: int, pose: Transform3D, tint: Color, stone: Color) -> void:
	multi.set_instance_transform(slot, pose)
	multi.set_instance_color(slot, tint)
	if multi.use_custom_data:
		multi.set_instance_custom_data(slot, stone)


## How many drifts may be drawn on `cell`.
func shown_on(cell: Vector2i) -> int:
	var count: int = 0
	for i: int in _by_cell.get(cell, PackedInt32Array()):
		count += int(not _hidden.has(i))
	return count


## A closed dome from rings of (reach, height, brightness), widest at the bottom, with a point on top.
static func _dome(surface: SurfaceTool, first: int, middle: Vector3, wide: Vector2, tall: float, sides: int, rings: Array[Vector3],
		top: Vector2, bulge: float) -> int:
	for ring: Vector3 in rings:
		for i: int in sides:
			var angle: float = TAU * i / sides
			var reach: float = ring.x * (1.0 + bulge * (0.6 * sin(2.0 * angle + 0.7 + ring.y) + 0.4 * sin(3.0 * angle + 2.0 * ring.y)))
			surface.set_color(Color.WHITE * (ring.z / PALEST))
			surface.add_vertex(middle + Vector3(cos(angle) * wide.x * reach, ring.y * tall, sin(angle) * wide.y * reach))
	surface.set_color(Color.WHITE * (top.y / PALEST))
	surface.add_vertex(middle + Vector3(0.0, top.x * tall, 0.0))
	for k: int in rings.size():
		var low: int = first + k * sides
		for i: int in sides:
			var j: int = (i + 1) % sides
			if k == rings.size() - 1:
				for corner: int in [low + i, low + j, low + sides]:
					surface.add_index(corner)
			else:
				for corner: int in [low + i, low + j, low + sides + i, low + j, low + sides + j, low + sides + i]:
					surface.add_index(corner)
	return first + rings.size() * sides + 1


## A low drift of earth about a metre long, its back to the rock (-z), with three pebbles sunk in it.
static func foot_mesh() -> ArrayMesh:
	if _foot_mesh == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var earth: Array[Vector3] = [Vector3(1.0, -0.35, 0.90), Vector3(0.72, 0.62, 0.98)]
		var stone: Array[Vector3] = [Vector3(1.0, -0.2, 1.0), Vector3(0.88, 0.55, 1.6)]
		var next: int = _dome(surface, 0, Vector3.ZERO, Vector2(0.74, 0.40), 0.15, 9, earth, Vector2(1.0, 1.0), 0.16)
		next = _dome(surface, next, Vector3(-0.30, 0.06, 0.24), Vector2(0.17, 0.14), 0.17, 6, stone, Vector2(1.0, 1.8), 0.08)
		next = _dome(surface, next, Vector3(0.05, 0.03, 0.40), Vector2(0.10, 0.12), 0.11, 6, stone, Vector2(1.0, 1.7), 0.08)
		_dome(surface, next, Vector3(0.42, 0.05, 0.17), Vector2(0.13, 0.11), 0.14, 6, stone, Vector2(1.0, 1.95), 0.08)
		surface.generate_normals()
		_foot_mesh = surface.commit()
	return _foot_mesh


## Worn cushions of rock like the layered ones along the farm, in the original three drawings, sizes and
## seeded groups. Each is closed underneath, so a tilted one still looks whole on a steep bank.
static func boulder_mesh() -> ArrayMesh:
	if _boulder_mesh == null:
		_boulder_mesh = _cushions(Vector2(1.0, 0.92), 12, [Vector2(0.92, -0.32), Vector2(1.0, 0.18), Vector2(0.94, 0.46),
				Vector2(0.80, 0.77), Vector2(0.44, 0.96)], 2.5, 0.07, Vector2(-0.10, 0.06), 0.0)
	return _boulder_mesh


## Two knuckles leaning on each other, the left one taller.
static func slab_mesh() -> ArrayMesh:
	if _slab_mesh == null:
		_slab_mesh = _cushions(Vector2(0.96, 0.56), 14, [Vector2(0.92, -0.32), Vector2(1.0, 0.10), Vector2(0.97, 0.40),
				Vector2(0.89, 0.70), Vector2(0.68, 0.90), Vector2(0.36, 0.98)], 2.3, 0.05, Vector2(-0.06, 0.05), 0.36)
	return _slab_mesh


## A low, blunt pillow.
static func plate_mesh() -> ArrayMesh:
	if _plate_mesh == null:
		_plate_mesh = _cushions(Vector2(1.06, 0.76), 14, [Vector2(0.94, -0.32), Vector2(1.0, 0.08), Vector2(0.96, 0.26),
				Vector2(0.78, 0.41), Vector2(0.42, 0.48)], 3.0, 0.06, Vector2(0.06, 0.0), 0.0)
	return _plate_mesh


## `rings` are (reach, height) from the buried foot up. `square` above 2 makes the outline blunter than an oval,
## `bulge` uneven. The top drifts by `lean`, and `saddle` lowers a band across x to part two humps.
static func _cushions(wide: Vector2, sides: int, rings: Array[Vector2], square: float, bulge: float, lean: Vector2, saddle: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: float = rings.back().y
	# The crown's own point, then the one under the foot.
	var points: Array[Vector2] = rings + ([Vector2(0.0, top + 0.02), Vector2(0.0, -0.32)] as Array[Vector2])
	for k: int in points.size():
		var ring: Vector2 = points[k]
		var drift: Vector2 = lean * maxf(ring.y, 0.0)
		for i: int in (sides if k < rings.size() else 1):
			var way := Vector2.from_angle(TAU * i / sides)
			var blunt: float = pow(pow(absf(way.x), square) + pow(absf(way.y), square), -1.0 / square)
			var angle: float = way.angle()
			var reach: float = ring.x * blunt * (1.0 + bulge * (0.6 * sin(2.0 * angle + 0.7 + ring.y) + 0.4 * sin(3.0 * angle + 2.0 * ring.y)))
			var at: Vector2 = way * reach * wide + drift
			var y: float = ring.y
			if y > 0.0:
				# The right hump is lower, and the dip between them is soft.
				y *= 1.0 - saddle * (exp(-pow((at.x - 0.14) / 0.20, 2.0)) + 0.45 * smoothstep(0.14, 0.5, at.x))
			surface.set_color(Color.WHITE * ((0.72 if ring.y < 0.0 else 1.0) / PALEST))
			surface.add_vertex(Vector3(at.x, y, at.y))
	var crown: int = rings.size() * sides
	for i: int in sides:
		var j: int = (i + 1) % sides
		for low: int in range(0, crown - sides, sides):
			for corner: int in [low + i, low + j, low + sides + i, low + j, low + sides + j, low + sides + i]:
				surface.add_index(corner)
		for corner: int in [crown - sides + i, crown - sides + j, crown, j, i, crown + 1]:
			surface.add_index(corner)
	surface.generate_normals()
	return surface.commit()
