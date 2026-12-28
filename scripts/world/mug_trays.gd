class_name MugTrays
extends RefCounted

# The whole stand fits inside one soil cell. The two eastern spares by the
# tin are only available on farms where RockC rolled somewhere else.
const POINTS := [
	[Vector2(23, 15.3), Vector2(25, 7), Vector2(29, 13)],
	[Vector2(23.3, 1), Vector2(25, 1), Vector2(25, 3)],
	[Vector2(-37, 15), Vector2(-35, 15), Vector2(-39, 15)],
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
	var sites := _sites(farm.world_seed, day) + SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	for at: Vector2 in POINTS[tray]:
		var cell := Terrain.cell_at(at)
		if cell in paths and OldShapes.open(farm, at) and not WellRig.on_pad(farm.well_state, cell) \
				and not sites.any(func(p: Vector2) -> bool: return p.distance_to(at) <= GAP_M):
			return at
	return Vector2.INF
