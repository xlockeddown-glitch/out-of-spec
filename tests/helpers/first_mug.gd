extends RefCounted
## Where the mug stand by the dome's door was dealt before the lab dome grew (slice 1239). That stand had to move with
## the door. A check of an older layout asks for it here, so it still fails if anything else on the farm moves.


static func place(world: int, day: int) -> Vector2:
	var farm: Node = FirstDome.bare(world)
	var sites: Array = MugTrays._sites(world, day) + SurveyNails.spots(farm, day)
	var paths: Dictionary = SurveyNails.paths(farm)
	var out := Vector2.INF
	for at: Vector2 in FirstDome.mugs()[0]:
		if Terrain.cell_at(at) in paths and OldShapes.bare_ground(farm, at) and not sites.any(func(p: Vector2) -> bool: return p.distance_to(at) <= MugTrays.GAP_M):
			out = at
			break
	farm.free()
	return out
