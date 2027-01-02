extends RefCounted
## Where the two mug stands by the dome were dealt first. Stand 0 moved with the door when the lab dome grew (slice 1239),
## and stand 1 moved out from behind a boulder (slice 1262). A check of an older layout asks for them here, so it still fails if anything else on the farm moves.


static func place(world: int, day: int, tray: int) -> Vector2:
	var farm: Node = FirstDome.bare(world)
	var sites: Array = MugTrays._sites(world, day) + SurveyNails.spots(farm, day)
	var paths: Dictionary = SurveyNails.paths(farm)
	var out := Vector2.INF
	for at: Vector2 in FirstDome.mugs()[tray]:
		if Terrain.cell_at(at) in paths and OldShapes.bare_ground(farm, at) and not sites.any(func(p: Vector2) -> bool: return p.distance_to(at) <= MugTrays.GAP_M):
			out = at
			break
	farm.free()
	return out
