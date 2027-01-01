class_name WobbleStack
extends RefCounted

const ZONES := [ZoneDepth.ZONE, MineDepth.ZONE, VallesDepth.ZONE]
const REACH := 1.65
const HEIGHT := 6
const WAIT := 180
const READY_MS := 1100
const OVER := "That turn is over."
const GONE := "That ledge is gone."
const BUILT := "You built a stack here today."
const Mode := MinigameSettings.Mode

# Hubs keep their scatter overnight. Read the same plan even when the host is
# looking at a different map. Only the order of our own spares changes at dawn.
static var _sites: Dictionary[int, Array] = {}

static func place(world: int, day: int, slot: int) -> Vector3:
	if slot < 0 or slot >= ZONES.size():
		return Vector3.INF
	if not _sites.has(slot) or _sites[slot][0] != world or _sites[slot][1] != day:
		_sites[slot] = [world, day, _choose(world, day, slot)]
	return _sites[slot][2]

static func _choose(world: int, day: int, slot: int) -> Vector3:
	var zone: String = ZONES[slot]
	var grid := ZoneDepth.grid_for(0, world, day, zone)
	var paths := ZoneTrails.tree_of(zone, 0, {}, grid, world)
	var keep := ZoneScatter.zone_keep_clear(zone, 0, {}, world, day)
	var props := ZoneScatter.zone_props(zone, 0, world, day)
	var avoid := ZoneTrails.avoid_points(zone, 0, world, day)
	avoid.append(TunnelRock.at_in(grid, Camp.CELLS[zone]))
	if zone == MineDepth.ZONE:
		# Only the west lip of the rail bay clears both hatch prompts.
		var bay := Vector2i(8, 13)
		if bay in paths and bay not in keep and grid[bay.y][bay.x] == ".":
			for z: float in [1.16, -0.97]:
				var at := TunnelRock.at_in(grid, bay) + Vector3(-0.97, 0, z)
				if ColonyMine.nearest_hub_hatch(at) == "" and not MineDepth.near_sign(at) and MineDepth.crate_kind_near(at) == "" \
						and _clear(at, avoid, ZoneDepth.REACH_M) and _bay_free(at, props):
					return at
		return Vector3.INF
	if zone == ZoneDepth.ZONE:
		for cell: Vector2i in LavaHub.SPOTS.values() + [LavaCrawl.HUB_HATCH_CELL, LavaHub.RACK_CELL, LavaHub.BOARD_CELL] + ElevenHooksQuest.CELLS:
			avoid.append(TunnelRock.at_in(grid, cell))
	else:
		avoid.append(TunnelRock.at_in(grid, VallesCrawl.HUB_HATCH_CELL))
		avoid.append(TunnelRock.at_in(grid, ElevatorDoor.cell_for(VallesDepth.plan_for(world))))
	for prop: Dictionary in props:
		keep[prop.cell] = true
	var trail: Array[Vector3] = []
	for dash: Dictionary in ZoneTrails.markers(zone, 0, world, day):
		trail.append(dash.at)
	var cells := ZoneScatter.floor_cells(grid)
	var first := ZoneDepth.draw(ZoneDepth.stream(world, "ledge", slot, day), 0, cells.size())
	for i: int in cells.size():
		var cell := cells[(first + i) % cells.size()]
		if cell in keep or cell not in paths or ZoneScatter._touches(grid, cell, "~"):
			continue
		var at := TunnelRock.at_in(grid, cell)
		if zone == ZoneDepth.ZONE and TunnelRock.POOL.has_point(Vector2(at.x, at.z)):
			continue
		if _clear(at, avoid, ZoneDepth.REACH_M + REACH) and _clear(at, trail, 1.25):
			return at
	return Vector3.INF

static func _clear(at: Vector3, avoid: Array[Vector3], gap: float) -> bool:
	for other: Vector3 in avoid:
		if at.distance_to(other) <= gap:
			return false
	return true

# Check the actual turn of each prop in the little bay, including long beams.
static func _bay_free(at: Vector3, props: Array[Dictionary]) -> bool:
	for prop: Dictionary in props:
		var offset := (at - ZoneScatter.world_position(prop)).rotated(Vector3.UP, -prop.yaw)
		var ticks: Vector3i = ZoneScatter.RECIPES[prop.kind][1]
		var half := Vector2(ticks.x, ticks.z) * float(prop.scale) / (2 * ZoneScatter.PARTS)
		if (Vector2(offset.x, offset.z).abs() - half).max(Vector2.ZERO).length() < 0.33:
			return false
	return true

static func rarity(world: int, day: int, slot: int) -> String:
	var roll := ZoneDepth.draw(ZoneDepth.stream(world, "wobble", slot, day), 0, 100)
	for tier: String in MugCall.TIERS:
		roll -= int(Fishing.rarity_weight(tier))
		if roll < 0:
			return tier
	return "legendary"

static func stone(world: int, day: int, slot: int, index: int, level: int, mode: int) -> Dictionary:
	var base := ZoneDepth.stream(world, "swing", slot, day)
	var shape := (index + ZoneDepth.draw(base, 0, HEIGHT)) % HEIGHT
	var wide := (22 + mini(level, 40) / 2 - (6 if shape == 1 else 0)) * MinigameSettings.sweet_factor(mode)
	var crossing := roundi((3150 + ZoneDepth.draw(base, index + 1, 501)) / MinigameSettings.speed_factor(mode))
	return {"side": 1 - 2 * ZoneDepth.draw(base, index + 8, 2), "shape": shape, "wide": roundi(wide), "crossing": crossing}

# Signed percentage of the swing. The host replays the release time, never
# accepting a reported balance, height or prize.
static func swing(row: Dictionary, ms: int) -> int:
	return row.side * roundi(100 * cos(PI * 0.5 * ms / row.crossing))

static func land(row: Dictionary, ms: int) -> int:
	var offset := swing(row, ms)
	return 0 if absi(offset) <= row.wide else signi(offset) * (2 if absi(offset) > 95 else 1)

# Reuse the pick message. A spectator can steady only this particular lean.
static func pose_id(turn: Dictionary) -> String:
	var a: Dictionary = turn.answer
	return "%d:%d:%d:%d:%d:%d" % [turn.slot, turn.day, turn.ticket, a.step, a.height, a.lean]

static func decode(id: String) -> Dictionary:
	var p := id.split(":")
	if p.size() != 6:
		return {}
	for number: String in p:
		if str(number.to_int()) != number:
			return {}
	var a := {"wobble": p[0].to_int(), "day": p[1].to_int(), "ticket": p[2].to_int(),
		"step": p[3].to_int(), "height": p[4].to_int(), "lean": p[5].to_int()}
	if a.wobble < 0 or a.wobble >= ZONES.size() or a.day < 0 or a.day > SurveyNails.LIMIT or a.ticket <= 0 \
			or a.step < 0 or a.height < 0 or a.height > HEIGHT or a.lean not in [-1, 0, 1] or (a.height == HEIGHT and a.lean):
		return {}
	return a

static func playing(slot: int, day: int, who: String, phase: String = "stack") -> Dictionary:
	var play: Dictionary = CoopWalkers.gathering.get(who, {})
	var find: Dictionary = play.get("find", {})
	return find if find.get("wobble") == slot and find.day == day and play.phase == phase else {}

static func friend(slot: int, day: int, phase: String = "stack") -> String:
	for who: String in CoopWalkers.gathering:
		if who != GameState.local_player_id and not playing(slot, day, who, phase).is_empty():
			return who
	return ""
