class_name Structures

const Lots := preload("res://scripts/world/empty_lots.gd")
## Farm structures the Building skill places: fences, paths, sheds and the
## later families. Rules and data only. GameState keeps the stock and the
## records (origin cell of Terrain -> {kind, rot, day_built, wear, upgraded,
## repaired_day}). StructuresView draws them. Stone walls, pads and channels
## stay in StonePieces.
##
## A structure sits on whole 2 m cells. `rot` 0 is wide by deep; `rot` 1 swaps
## the two. The origin is the low-x, low-z corner. Numbers are [PLACEHOLDER].

## No structure (find_origin) and "do not ignore a record" (problem's skip).
const NO_ORIGIN := Vector2i(1000000, 1000000)
## Wear tops out here. A day adds WEAR_DAY, a storm or dust day WEAR_STORM,
## and only to kinds that weather [PLACEHOLDER].
const MAX_WEAR: int = 100
const WEAR_DAY: int = 2
const WEAR_STORM: int = 8
## Ground that rises or falls more than this across a cell is too steep [PLACEHOLDER].
const STEEP_M: float = 1.5
## How many cells (Chebyshev) a windbreak still counts as "near" [PLACEHOLDER].
const WIND_CELLS: int = 2
## A save may not hold more than this [PLACEHOLDER].
const MAX_STRUCTURES: int = 400
const TAKEN_DOWN: String = "A structure is built here. Take it down first."

## id, name, wide, deep (cells, 1..3), cost (stone and credits only), Building
## level, family, xp source, build xp, repair credits, and flags.
const KINDS: Array[Dictionary] = [
	{"id": "fence", "name": "Fence", "wide": 1, "deep": 1, "cost": {"stone": 2}, "level": 1, "family": "fence", "source": "build_fence", "xp": 8, "repair": 4, "weathers": true, "blocks": true, "height": 0.9, "upgrade": "long_fence"},
	{"id": "path", "name": "Path", "wide": 1, "deep": 1, "cost": {"stone": 1}, "level": 8, "family": "path", "source": "build_path", "xp": 8, "repair": 2, "weathers": false, "blocks": false, "height": 0.08},
	{"id": "windbreak", "name": "Windbreak", "wide": 1, "deep": 2, "cost": {"stone": 3}, "level": 15, "family": "windbreak", "source": "build_windbreak", "xp": 8, "repair": 4, "weathers": true, "blocks": true, "height": 1.4, "wind": true},
	{"id": "shed", "name": "Shed", "wide": 2, "deep": 2, "cost": {"stone": 6, "credits": 10}, "level": 18, "family": "shed", "source": "build_shed", "xp": 14, "repair": 8, "weathers": true, "blocks": true, "height": 2.2, "upgrade": "tool_barn"},
	{"id": "light_post", "name": "Light post", "wide": 1, "deep": 1, "cost": {"stone": 2, "credits": 5}, "level": 22, "family": "light", "source": "build_light", "xp": 8, "repair": 4, "weathers": true, "blocks": true, "height": 2.4, "light": true},
	{"id": "small_greenhouse", "name": "Small greenhouse", "wide": 2, "deep": 2, "cost": {"stone": 8, "credits": 20}, "level": 30, "family": "greenhouse", "source": "build_greenhouse", "xp": 16, "repair": 10, "weathers": true, "blocks": true, "height": 1.8, "upgrade": "big_greenhouse"},
	{"id": "storage_crate", "name": "Storage crate", "wide": 1, "deep": 1, "cost": {"stone": 3, "credits": 8}, "level": 38, "family": "storage", "source": "build_structure", "xp": 10, "repair": 4, "weathers": true, "blocks": true, "height": 0.7, "storage": true},
	{"id": "stone_planter", "name": "Stone planter", "wide": 1, "deep": 1, "cost": {"stone": 4}, "level": 42, "family": "planter", "source": "build_planter", "xp": 10, "repair": 3, "weathers": false, "blocks": true, "height": 0.5},
	{"id": "wide_path", "name": "Wide path", "wide": 2, "deep": 1, "cost": {"stone": 3}, "level": 46, "family": "path", "source": "build_path", "xp": 8, "repair": 2, "weathers": false, "blocks": false, "height": 0.1},
	{"id": "tool_barn", "name": "Tool barn", "wide": 3, "deep": 2, "cost": {"stone": 12, "credits": 30}, "level": 50, "family": "large", "source": "build_large", "xp": 18, "repair": 12, "weathers": true, "blocks": true, "height": 2.8},
	{"id": "long_fence", "name": "Long fence", "wide": 3, "deep": 1, "cost": {"stone": 6}, "level": 54, "family": "fence", "source": "build_fence", "xp": 8, "repair": 6, "weathers": true, "blocks": true, "height": 0.9},
	{"id": "big_greenhouse", "name": "Big greenhouse", "wide": 3, "deep": 3, "cost": {"stone": 14, "credits": 40}, "level": 62, "family": "greenhouse", "source": "build_greenhouse", "xp": 16, "repair": 16, "weathers": true, "blocks": true, "height": 2.4},
	{"id": "workshop_shed", "name": "Workshop shed", "wide": 3, "deep": 2, "cost": {"stone": 16, "credits": 50}, "level": 70, "family": "large", "source": "build_large", "xp": 18, "repair": 14, "weathers": true, "blocks": true, "height": 2.6},
	{"id": "water_butt", "name": "Water butt", "wide": 1, "deep": 1, "cost": {"stone": 4, "credits": 10}, "level": 74, "family": "storage", "source": "build_structure", "xp": 10, "repair": 4, "weathers": false, "blocks": true, "height": 1.1},
	{"id": "lookout_tower", "name": "Lookout tower", "wide": 2, "deep": 2, "cost": {"stone": 20, "credits": 60}, "level": 82, "family": "large", "source": "build_large", "xp": 18, "repair": 16, "weathers": true, "blocks": true, "height": 3.2},
	{"id": "wind_wall_long", "name": "Long wind wall", "wide": 3, "deep": 1, "cost": {"stone": 8, "credits": 15}, "level": 86, "family": "windbreak", "source": "build_windbreak", "xp": 8, "repair": 8, "weathers": true, "blocks": true, "height": 1.6, "wind": true},
]

static var _by_id: Dictionary = {}


static func _ensure() -> void:
	if not _by_id.is_empty():
		return
	for spec: Dictionary in KINDS:
		_by_id[str(spec["id"])] = spec
	for id: String in Showpieces.ids():  # bought, not built: next_kind() and kinds() leave them out
		_by_id[id] = Showpieces.spec(id)


static func kinds() -> Array[String]:
	_ensure()
	var out: Array[String] = []
	for spec: Dictionary in KINDS:
		out.append(str(spec["id"]))
	return out


static func has_kind(kind: String) -> bool:
	_ensure()
	return _by_id.has(kind)


static func spec_of(kind: String) -> Dictionary:
	_ensure()
	return _by_id.get(kind, {})


static func next_kind(kind: String) -> String:
	var order: Array[String] = kinds()
	var at: int = order.find(kind)
	return order[(at + 1) % order.size()] if at >= 0 else order[0]


static func level_of(kind: String) -> int:
	return int(spec_of(kind).get("level", 1))


static func source_of(kind: String) -> String:
	return str(spec_of(kind).get("source", "build_structure"))


static func family_of(kind: String) -> String:
	return str(spec_of(kind).get("family", ""))


static func height_of(kind: String) -> float:
	return float(spec_of(kind).get("height", 1.0))


static func repair_cost(kind: String) -> int:
	return int(spec_of(kind).get("repair", 0))


static func weathers(kind: String) -> bool:
	return bool(spec_of(kind).get("weathers", false))


static func blocks(kind: String) -> bool:
	return bool(spec_of(kind).get("blocks", false))


static func is_light(kind: String) -> bool:
	return bool(spec_of(kind).get("light", false))


static func is_windbreak(kind: String) -> bool:
	return bool(spec_of(kind).get("wind", false))


## Storage crates carry the flag only. This slice keeps nothing in them.
static func stores(kind: String) -> bool:
	return bool(spec_of(kind).get("storage", false))


static func upgrade_to(kind: String) -> String:
	var target: String = str(spec_of(kind).get("upgrade", ""))
	return target if has_kind(target) else ""


static func cost_of(kind: String) -> Dictionary:
	var cost: Variant = spec_of(kind).get("cost", {})
	return (cost as Dictionary).duplicate() if cost is Dictionary else {}


## What an upgrade spends: the target's cost less this kind's, per stock, never below 0.
static func upgrade_cost(kind: String) -> Dictionary:
	var target: String = upgrade_to(kind)
	if target == "":
		return {}
	var have: Dictionary = cost_of(kind)
	var need: Dictionary = cost_of(target)
	var out: Dictionary = {}
	for stock: Variant in need:
		var diff: int = int(need[stock]) - int(have.get(stock, 0))
		if diff > 0:
			out[str(stock)] = diff
	return out


## Half the cost back, whole units, per stock [PLACEHOLDER].
static func refund_of(kind: String) -> Dictionary:
	var out: Dictionary = {}
	for stock: Variant in cost_of(kind):
		@warning_ignore("integer_division")
		var half: int = int(cost_of(kind)[stock]) / 2
		if half > 0:
			out[str(stock)] = half
	return out


static func afford_problem(cost: Dictionary, stone: int, credits: int) -> String:
	var need_stone: int = int(cost.get("stone", 0))
	var need_credits: int = int(cost.get("credits", 0))
	var short_stone: bool = stone < need_stone
	var short_credits: bool = need_credits > 0 and credits < need_credits
	if short_stone and short_credits:
		return "Needs %d stone and %s CR; carrying %d stone and %s CR." % [need_stone, SP811.integer(need_credits), stone, SP811.integer(credits)]
	if short_stone:
		return "Needs %d stone; carrying %d." % [need_stone, stone]
	if short_credits:
		return "Needs %s CR; carrying %s." % [SP811.integer(need_credits), SP811.integer(credits)]
	return ""


static func can_afford(kind: String, stone: int, credits: int) -> bool:
	return afford_problem(cost_of(kind), stone, credits) == ""


static func cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	if int(cost.get("stone", 0)) > 0:
		parts.append("%d stone" % int(cost["stone"]))
	if int(cost.get("credits", 0)) > 0:
		parts.append("%s CR" % SP811.integer(int(cost["credits"])))
	return ", ".join(parts) if not parts.is_empty() else "nothing"


static func footprint_size(kind: String, rot: int) -> Vector2i:
	var spec: Dictionary = spec_of(kind)
	var wide: int = int(spec.get("wide", 1))
	var deep: int = int(spec.get("deep", 1))
	return Vector2i(deep, wide) if rot == 1 else Vector2i(wide, deep)


## The target is the near edge of the footprint along the facing axis.
static func placement_origin(target: Vector2i, kind: String, rot: int, forward: Vector2) -> Vector2i:
	var size := footprint_size(kind, rot)
	if absf(forward.x) > absf(forward.y):
		if forward.x < 0.0:
			target.x -= size.x - 1
	elif forward.y < 0.0:
		target.y -= size.y - 1
	return target


static func footprint(origin: Vector2i, kind: String, rot: int) -> Array[Vector2i]:
	var size: Vector2i = footprint_size(kind, rot)
	var cells: Array[Vector2i] = []
	for x: int in size.x:
		for z: int in size.y:
			cells.append(origin + Vector2i(x, z))
	return cells


## The origin of the structure covering `cell`, or NO_ORIGIN.
static func find_origin(cell: Vector2i, structures: Dictionary) -> Vector2i:
	for origin: Variant in structures:
		if not origin is Vector2i:
			continue
		var rec: Variant = structures[origin]
		if not rec is Dictionary:
			continue
		var kind: String = str((rec as Dictionary).get("kind", ""))
		if not has_kind(kind):
			continue
		var rot: int = int((rec as Dictionary).get("rot", 0))
		if footprint(origin, kind, rot).has(cell):
			return origin
	return NO_ORIGIN


static func covers_cell(cell: Vector2i, structures: Dictionary) -> bool:
	return find_origin(cell, structures) != NO_ORIGIN


## True when a windbreak's footprint is within WIND_CELLS of `cell`. Crop code
## may read this later. It does not change a yield.
static func windbreak_near(cell: Vector2i, structures: Dictionary) -> bool:
	for origin: Variant in structures:
		if not origin is Vector2i:
			continue
		var rec: Variant = structures[origin]
		if not rec is Dictionary:
			continue
		var kind: String = str((rec as Dictionary).get("kind", ""))
		if not is_windbreak(kind):
			continue
		for foot: Vector2i in footprint(origin, kind, int((rec as Dictionary).get("rot", 0))):
			if maxi(absi(foot.x - cell.x), absi(foot.y - cell.y)) <= WIND_CELLS:
				return true
	return false


## Why `kind` cannot be built at `origin`, or "". `skip` is an origin to ignore
## (the structure being upgraded). Not about the stock. `builder_level` is the
## acting player's Building level.
static func problem(origin: Vector2i, kind: String, rot: int, structures: Dictionary, pieces: Dictionary, rovers: Array, dug: Dictionary, world_seed: int, walkers: Array, builder_level: int, skip: Vector2i = NO_ORIGIN) -> String:
	if not has_kind(kind):
		return "There is no such structure."
	if rot != 0 and rot != 1:
		return "That way around does not fit."
	if builder_level < level_of(kind):
		return "Needs Building %d." % level_of(kind)
	var cells: Array[Vector2i] = footprint(origin, kind, rot)
	for cell: Vector2i in cells:
		var cell_problem: String = _cell_problem(cell, structures, pieces, dug, world_seed, skip)
		if cell_problem != "":
			return cell_problem
	for cell: Vector2i in cells:
		for pose: Variant in rovers:
			if pose is Transform3D and StonePieces.covers(cell, pose):
				return "The rover is in the way. Back it up."
		for at: Variant in walkers:
			if at is Vector2 and Terrain.cell_at(at) == cell:
				return "Someone is standing there."
	if blocks(kind) and traps_rover(cells, structures, pieces, rovers, skip):
		return "That would trap the rover."
	return ""


## A plain Dictionary as the typed cell map the scatter rules take.
static func _typed(source: Dictionary) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	for key: Variant in source:
		if key is Vector2i:
			out[key] = int(source[key])
	return out


## Why nothing could stand on `cell` whatever the players have done, or "": boulders, rocks,
## buildings, roads, water, steep ground, the plot and the landmarks (slice 384's well pad).
static func bare_ground_problem(cell: Vector2i, world_seed: int) -> String:
	return _cell_problem(cell, {}, {}, {}, world_seed, NO_ORIGIN)


## The part of bare_ground_problem that no loose rock or lot has a say in. OrePocket asks this
## while it draws, and the loose rocks are laid round its pockets, so it must not ask about them.
static func site_problem(cell: Vector2i, world_seed: int) -> String:
	if cell == Terrain.cell_at(GameState.Gnats.FIRST_TREE):
		return LabDome.KEEP_TREE
	if PuckerLake.is_near(cell):
		return PuckerLake.DIG_REFUSAL
	if ColonyRuin.on_footprint(cell):
		return ColonyRuin.DIG_REFUSAL
	if MaybeShed.on_footprint(cell):
		return MaybeShed.DIG_REFUSAL
	if ClaimPatch.on_footprint(cell):
		return ClaimPatch.DIG_REFUSAL
	if SurveyNails.SITE.has_point(cell):
		return SurveyNails.KEEP
	if RiverPumpSite.on_footprint(cell):  # slice 389
		return RiverPumpSite.DIG_REFUSAL
	if cell in Fishing.counter_cells(Fishing.DINER) or cell in Fishing.counter_cells(Fishing.FALLBACK):
		return Fishing.COUNTER_CLEAR
	if Fishing.on_bench(cell):
		return Fishing.BENCH_REFUSAL
	if GroundfallCamp.on_footprint(cell):  # slice 416
		return GroundfallCamp.DIG_REFUSAL
	if BShiftHatch.on_footprint(cell):  # slice 420
		return BShiftHatch.DIG_REFUSAL
	if QuietHouseDoor.on_footprint(cell):  # slice 422
		return QuietHouseDoor.DIG_REFUSAL
	if BurrowEndDoor.on_footprint(cell):  # slice 510
		return BurrowEndDoor.DIG_REFUSAL
	if UmbraCamp.on_footprint(cell):  # slice 561
		return UmbraCamp.DIG_REFUSAL
	if CupboardCrack.on_footprint(cell):
		return AiringCupboard.line("dig")
	if SnowPlay.reserved(cell):
		return SnowPlay.KEEP
	if SnowBank.on_footprint(cell):
		return WhiteWalk.line("dig")
	if QuillShip.on_footprint(cell):  # slice 408
		return QuillShip.dig_refusal(cell)
	if _off_land(cell):
		return "Nothing can be built on this ground."
	if GameState.PLOT.has_point(cell):
		return "The plot stays clear."
	if BiomeData.is_road_cell(cell) or _on_relay_road(cell):
		return BiomeData.ROAD_TEXT
	if BiomeData.is_plaza_cell(cell):
		return BiomeData.PLAZA_TEXT
	if CoffeeTruck.on_lane(cell):  # slice 425
		return CoffeeTruck.LANE_TEXT
	if BiomeMarkers.is_blocked_cell(cell) or BiomeMarkers.is_pad_cell(cell):
		return BiomeMarkers.BLOCKED_TEXT
	if Terrain.is_near_water(cell):
		return "Too near the water to build."
	if _boulder_hit(cell, world_seed) or HillDressing.is_at_rock(cell, world_seed):
		return "A boulder is in the way."
	if _building_hit(cell, world_seed):
		return "A building is in the way."
	if cell in RobotStand.ground_cells():  # slice 494
		return RobotStand.KEPT_TEXT
	return ""


static func _cell_problem(cell: Vector2i, structures: Dictionary, pieces: Dictionary, dug: Dictionary, world_seed: int, skip: Vector2i) -> String:
	if LabDome.on_footprint(cell):  # slice 1239
		return LabDome.KEEP
	if cell == Terrain.cell_at(GameState.Gnats.TREE):
		return LabDome.KEEP_TREE
	var site: String = site_problem(cell, world_seed)
	if site != "":
		return site
	# Here and not in site_problem: ore pockets are drawn with that one, and a farm's pockets may not move.
	if Footbridge.on_footprint(cell):  # slice 1185
		return Footbridge.DIG_REFUSAL
	if ProjectBoard.on_footprint(cell):
		return ProjectBoard.DIG_REFUSAL
	var scatter: String = SurfaceScatter.ground_edit_problem(cell, _typed(dug), _typed(pieces), world_seed)
	if scatter != "":
		return scatter
	if StonePieces.cell_range_m(cell, _typed(dug)) > STEEP_M:
		return "Too steep to build."
	if Lots.cells().has(cell):
		return Lots.keep_text(cell)
	if int(dug.get(cell, 0)) > 0:
		return "Fill it in first."
	if pieces.has(cell):
		return "Stone is built here. Take it up first."
	var other: Vector2i = find_origin(cell, structures)
	if other != NO_ORIGIN and other != skip:
		return "Something is built here."
	# An upgrade can keep an old footprint, but cannot grow onto the mast.
	if other == NO_ORIGIN and (cell == Terrain.cell_at(EnvScatter.fixed_props(world_seed)[0].at)
			or cell == Terrain.cell_at(Kites.rack(world_seed))):
		return "Keep the kite mast clear."
	return ""


static func _off_land(cell: Vector2i) -> bool:
	@warning_ignore("integer_division")
	var edge: int = Terrain.HALF_M / Terrain.CELL_M - 1
	return cell.x < -edge or cell.y < -edge or cell.x >= edge or cell.y >= edge


## The levelled strip from the farm to the relay, wider than the painted road.
static func _on_relay_road(cell: Vector2i) -> bool:
	var middle := (Vector2(cell) + Vector2(0.5, 0.5)) * Terrain.CELL_M
	var reach: float = Terrain.ROAD_LEVEL_M + Terrain.CELL_M * 0.5
	return BiomeData.segment_gap(middle, Vector2.ZERO, Terrain.RELAY) < reach


static func _cell_hits_box(cell: Vector2i, center: Vector2, half: Vector2) -> bool:
	var low := Vector2(cell) * Terrain.CELL_M
	var high := low + Vector2(Terrain.CELL_M, Terrain.CELL_M)
	var box_min := center - half
	var box_max := center + half
	return low.x < box_max.x and high.x > box_min.x and low.y < box_max.y and high.y > box_min.y


## A natural rock, a farm boulder or a big loose rock on this cell.
static func rock_at(cell: Vector2i, dug: Dictionary, pieces: Dictionary, world_seed: int) -> bool:
	return _boulder_hit(cell, world_seed) or HillDressing.is_at_rock(cell, world_seed) or SurfaceScatter.ground_edit_problem(cell, _typed(dug), _typed(pieces), world_seed) != ""


static func _boulder_hit(cell: Vector2i, world_seed: int) -> bool:
	var laid: Dictionary = FarmBoulders.layout(world_seed)
	for id: Variant in laid:
		if not id is StringName:
			continue
		if _cell_hits_box(cell, laid[id], FarmBoulders.half_size(id)):
			return true
	return false


static func _building_hit(cell: Vector2i, world_seed: int) -> bool:
	var rect := Rect2(Vector2(cell) * Terrain.CELL_M, Vector2(Terrain.CELL_M, Terrain.CELL_M))
	if rect.intersects(BuyingMeter.FOOTPRINT):  # slice 407
		return true
	# Both of the diner's spots stay free of new buildings.
	for solid: Rect2 in _yard_solids(world_seed, false, Fishing.DINER, BiomeData.first_spots(world_seed)) + [Fishing.counter_box(Fishing.FALLBACK)]:
		if rect.intersects(solid):
			return true
	return false


## The built things, landmarks, signs and lamps, as ground rects.
## `spots` are the scene's own things and the hills.
## `counter` is where the diner's counter stands on the farm (Fishing.counter).
static func _yard_solids(world_seed: int, include_lots: bool = true, counter: Vector2 = Fishing.DINER, spots: Array[Vector4] = BiomeData.spots(world_seed)) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for box: Vector4 in spots:
		if not _authored_rock(box):
			out.append(_box_rect(Vector2(box.x, box.y), Vector2(box.z, box.w)))
	out.append(Fishing.counter_box(counter))
	out.append_array(FarmYard.landmark_footprints().values())
	if include_lots:
		out.append_array(Lots.footprints().values())
	out.append(_box_rect(SurveyNails.POST, Vector2(0.31, 0.31)))
	out.append(_box_rect(SurveyNails.BOARD, Vector2(1.8, 0.34)))
	out.append(RiverPumpSite.STATION)  # slice 389
	out.append_array(BuyingMeter.solid_rects())  # slice 407
	for sign_data: Dictionary in ExitSignposts.signs():
		out.append(_box_rect(sign_data["at"], Vector2.ONE * ExitSignposts.FOOTPRINT_HALF_M))
	for id: StringName in RoadLamps.lamp_ids():
		for spot: Vector2 in RoadLamps.spots(id):
			out.append(_box_rect(spot, Vector2(0.4, 0.4)))
	return out


static func _box_rect(center: Vector2, half: Vector2) -> Rect2:
	return Rect2(center - half, half * 2.0)


## A tractor turned for the step can already overlap a solid at the start.
## Let it leave if the solid is beside or behind it, even on a long step.
static func may_leave_solid(start: Vector2, ahead: Vector2, solid_center: Vector2, extent: Vector2 = Vector2.ZERO) -> bool:
	if (solid_center - start).dot(ahead) <= 0.0:
		return true
	# On a shallow turn away, the near face can be behind us even if the center is ahead.
	var nearest := start.clamp(solid_center - extent, solid_center + extent)
	return nearest != start and (nearest - start).dot(ahead) <= 0.0


## Everything solid on the farm that no player built, as ground rects: _yard_solids, the
## boulders not in `broken` and the hill rocks. A walking figure's way round a building
## (NpcDetours) has to miss these as well.
static func fixed_solids(world_seed: int, broken: Array[StringName] = [], counter: Vector2 = Fishing.DINER) -> Array[Rect2]:
	var out: Array[Rect2] = _yard_solids(world_seed, true, counter)
	var laid: Dictionary[StringName, Vector2] = FarmBoulders.layout(world_seed)
	for id: StringName in laid:
		if not id in broken:
			out.append(_box_rect(laid[id], FarmBoulders.half_size(id)))
	for rock: Vector2i in HillDressing.rocks(world_seed):
		out.append(_box_rect(Vector2(rock), HillDressing.rock_half_m(rock, world_seed)))
	return out


## Seed-0 rocks are also in BiomeData.SCENE_SPOTS. Layout owns them, so a moved
## boulder is not still a "building" at the authored box.
static func _authored_rock(box: Vector4) -> bool:
	for authored: Vector4 in FarmBoulders.ROCKS.values():
		if is_equal_approx(authored.x, box.x) and is_equal_approx(authored.y, box.y) and is_equal_approx(authored.z, box.z) and is_equal_approx(authored.w, box.w):
			return true
	return false


## Turning in place can put the hull into a nearby solid. Allow that overlap
## only if the whole sweep goes no deeper, even on a step ending past the solid.
static func may_sweep_off(here: Vector2, side: Vector2, middle: Vector2, half: Vector2, center: Vector2, extent: Vector2) -> bool:
	var swept := GolfCart.depth(middle, side, half, center, Vector2.RIGHT, extent)
	if swept <= GolfCart.TOUCH_M:
		return true
	var start := GolfCart.depth(here, side, StonePieces.ROVER_HALF, center, Vector2.RIGHT, extent)
	# A small sideways overlap can hide the nose moving deeper into a corner.
	return start > GolfCart.TOUCH_M and swept <= start + 0.00001 and may_leave_solid(here, middle - here, center, extent)


## The Loom turns to face the next waypoint, so its whole step is one long box.
## Check between the two poses too: a single tick can cross a fence.
static func blocks_route(here: Vector2, next: Vector2, structures: Dictionary, pieces: Dictionary) -> bool:
	if here == next or (structures.is_empty() and pieces.is_empty()):
		return false
	var middle := (here + next) * 0.5
	var side := here.direction_to(next).orthogonal()
	var half := StonePieces.ROVER_HALF + Vector2.DOWN * here.distance_to(next) * 0.5
	for origin: Vector2i in structures:
		var rec: Dictionary = structures[origin]
		if not blocks(rec.kind):
			continue
		# The solid in StructuresView leaves a little room at the edges.
		var extent := Vector2(footprint_size(rec.kind, int(rec.get("rot", 0)))) * Terrain.CELL_M * 0.5
		var center := Vector2(origin) * Terrain.CELL_M + extent
		if not may_sweep_off(here, side, middle, half, center, extent * 0.92):
			return true
	if pieces.is_empty():
		return false
	var margin := Vector2.ONE * StonePieces.ROVER_HALF.length()
	var low := Terrain.cell_at(here.min(next) - margin)
	var high := Terrain.cell_at(here.max(next) + margin)
	var wall := Vector2.ONE * Terrain.CELL_M * 0.5
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			if pieces.get(Vector2i(x, z), -1) != StonePieces.WALL:
				continue
			if not may_sweep_off(here, side, middle, half, Vector2(x, z) * Terrain.CELL_M + wall, wall * 0.95):
				return true
	return false


## True when this footprint would finish boxing a rover in. Paths do not block.
## A rover that is already boxed, and that this footprint does not touch, is left.
static func traps_rover(fresh: Array[Vector2i], structures: Dictionary, pieces: Dictionary, rovers: Array, skip: Vector2i = NO_ORIGIN) -> bool:
	if rovers.is_empty():
		return false
	var blocked: Dictionary[Vector2i, bool] = {}
	for other: Variant in structures:
		if not other is Vector2i or other == skip:
			continue
		var rec: Dictionary = structures[other]
		var other_kind: String = str(rec.get("kind", ""))
		if not has_kind(other_kind) or not blocks(other_kind):
			continue
		for cell: Vector2i in footprint(other, other_kind, int(rec.get("rot", 0))):
			blocked[cell] = true
	for cell: Variant in pieces:
		if cell is Vector2i and int(pieces[cell]) == StonePieces.WALL:
			blocked[cell] = true
	for pose: Variant in rovers:
		if not pose is Transform3D:
			continue
		var body := StonePieces.rover_cells(pose)
		var touches: bool = false
		var sealed: bool = true
		for cell: Vector2i in body:
			if blocked.has(cell):
				continue  # Already over a wall: that cell is not a way out.
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var around := cell + side
				if body.has(around) or blocked.has(around):
					continue
				if fresh.has(around):
					touches = true
				else:
					sealed = false
		if touches and sealed:
			return true
	return false


## Why `raw` cannot be a save's structures, or "". Out-of-range wear and days
## are clamped later (clamp_records), not refused.
static func saved_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "is not a dictionary."
	var records: Dictionary = raw
	if records.size() > MAX_STRUCTURES:
		return "has too many."
	var occupied: Dictionary[Vector2i, bool] = {}
	for origin: Variant in records:
		if not origin is Vector2i:
			return "has an entry that is not a structure."
		var rec: Variant = records[origin]
		if not rec is Dictionary:
			return "has an entry that is not a structure."
		var row: Dictionary = rec
		var kind: Variant = row.get("kind", "")
		var rot: Variant = row.get("rot", -1)
		if not kind is String or not has_kind(kind) or not rot is int or (rot != 0 and rot != 1):
			return "has an entry that is not a structure."
		if row.has("wear") and not row["wear"] is int:
			return "has an entry that is not a structure."
		if row.has("day_built") and not row["day_built"] is int:
			return "has an entry that is not a structure."
		if row.has("repaired_day") and not row["repaired_day"] is int:
			return "has an entry that is not a structure."
		if row.has("upgraded") and not row["upgraded"] is bool:
			return "has an entry that is not a structure."
		for cell: Vector2i in footprint(origin, kind, rot):
			if _off_land(cell):
				return "has a structure where nothing can be built."
			if occupied.has(cell):
				return "has structures on top of each other."
			occupied[cell] = true
	return ""


## Pull wear, days, rot and the upgraded flag into range. A copy of each record,
## so the save's own dictionary is left as it was.
static func clamp_records(structures: Dictionary) -> void:
	for origin: Variant in structures.keys():
		if not origin is Vector2i:
			continue
		var rec: Variant = structures[origin]
		if not rec is Dictionary:
			continue
		var row: Dictionary = (rec as Dictionary).duplicate()
		var rot: int = int(row.get("rot", 0))
		row["rot"] = 0 if rot <= 0 else 1
		row["wear"] = clampi(int(row.get("wear", 0)), 0, MAX_WEAR)
		row["day_built"] = clampi(int(row.get("day_built", 0)), 0, 1000000)
		var repaired: int = int(row.get("repaired_day", -1))
		row["repaired_day"] = -1 if repaired < 0 else clampi(repaired, 0, 1000000)
		row["upgraded"] = bool(row.get("upgraded", false))
		row["kind"] = str(row.get("kind", ""))
		structures[origin] = row
