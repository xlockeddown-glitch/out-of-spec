class_name MugTrays
extends RefCounted

const FarmSpots := preload("res://scripts/world/farm_spots.gd")

# The whole stand fits inside one soil cell. The two eastern spares by the
# tin are only available on farms where RockC rolled somewhere else.
const POINTS := [
	[Vector2(33, 17), Vector2(29, 21), Vector2(29, 23)],
	[Vector2(33, 5), Vector2(25, 1), Vector2(25, 3)],
	[Vector2(-39, 15), Vector2(-37, 15), Vector2(-39, 17)],
	[Vector2(7, -3), Vector2(9, -3), Vector2(7, -1)]]
const COUNT := 4
const GAP_M := 1.2
static var _day: Array = []
static var _nearby: Array[Vector2] = []

# Read both dew layouts without changing which morning is warm for the farm.
static func _sites(world: int, day: int) -> Array[Vector2]:
	if _day != [world, day]:
		var kept := [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]
		Forage._sites = Forage._sites.duplicate()
		var layout := Forage.layout(world, day)
		_nearby = KnockStones.spots(world, day) + OldShapes.sites(world, day)
		for row: Dictionary in layout.finds + layout.homes + Forage.layout(world, day, true).finds:
			_nearby.append(row.at)
		Forage._ground = kept[0]
		Forage._morning = kept[1]
		Forage._sites = kept[2]
		Forage._pearls = kept[3]
		_day = [world, day]
	return _nearby

static func place(farm: Node, tray: int, day: int) -> Vector2:
	return KeptSpots.today(farm, "mug_trays", tray, day, _pick)

static func _pick(farm: Node, tray: int, day: int) -> Vector2:
	var sites := _sites(farm.world_seed, day) + SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	var free: Array = POINTS[tray].filter(func(at: Vector2) -> bool:
		var cell := Terrain.cell_at(at)
		return cell in paths and OldShapes.bare_ground(farm, at) and not WellRig.on_pad(farm.well_state, cell) \
				and not sites.any(func(p: Vector2) -> bool: return p.distance_to(at) <= GAP_M))
	if tray < 2:
		# These two stands moved, the first when the lab dome grew and the second out from behind a boulder.
		# The other small games are dealt as if they had not, so a stand gives way to one that is already
		# there, and only stands close to it if all its places are taken.
		var games := PollenPuffs.dealt(farm.world_seed, day)
		for at: Vector2 in free:
			if not FarmSpots.near(games, at, FarmSpots.APART_M):
				return at
	return Vector2.INF if free.is_empty() else free[0]

# Send the case and exact stand. The pose can arrive before the farm.
static func pose_id(turn: Dictionary) -> String:
	return "%d:%d:%s" % [turn.slot, POINTS[turn.slot].find(turn.at), turn.answer.id]

static func valid_pose(id: String) -> bool:
	var parts := id.split(":")
	return parts.size() == 3 and parts[0] in ["0", "1", "2", "3"] and parts[1] in ["0", "1", "2"] \
		and DataManager.has_record(&"mug_cases", parts[2])

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	var parts := id.split(":")
	var find := {"at": POINTS[parts[0].to_int()][parts[1].to_int()], "mug": parts[2]}
	KnockStones.queue_pose(walkers, who, phase, mode, find)

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._mug_turns:
		var turn: Dictionary = walkers.farm._mug_turns[who]
		if turn.picks:
			walkers.session.tell_pick(who, "mug", pose_id(turn), "pick", turn.answer.mode, player)
