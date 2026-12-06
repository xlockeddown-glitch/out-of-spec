extends RefCounted
## Every way in that data/biomes.json places must be where GameState builds its pad.

## Zones whose entrance is the pad itself. The Lava Tubes are apart: their entrance
## is the mouth and TUNNEL_PAD is the parking spot in front of it. The Ice Caves are
## listed unplaced (null); once placed, they must match too.
const PADS: Dictionary = {
	&"flooded_aquifer": GameState.AQUIFER_PAD,
	&"colony_mine": GameState.MINE_PAD,
	&"ice_caves": GameState.ICE_PAD,
	&"valles_marineris": GameState.VALLES_PAD,
	&"olympus_caves": GameState.OLYMPUS_PAD,
	&"polar_caps": GameState.POLAR_PAD,
}
## Placed ways in with no pad of their own to match (see above).
const NO_PAD: Array[StringName] = [&"lava_tubes"]
const MUST_BE_PLACED: Array[StringName] = [&"flooded_aquifer", &"colony_mine"]


func test_placed_entrances_match_their_pads() -> String:
	var placed: Array[StringName] = []
	for id: StringName in BiomeData.ids():
		for zone: StringName in BiomeData.zones(id):
			var at: Variant = BiomeData.entrance_at(id, zone)
			if not at is Vector2 or NO_PAD.has(zone):
				continue
			if not PADS.has(zone):
				return "%s has a placed entrance in %s but is in neither PADS nor NO_PAD" % [zone, id]
			var pad: Vector3 = PADS[zone]
			if at != Vector2(pad.x, pad.z):
				return "%s's entrance in %s is %s, its pad is (%s, %s)" % [zone, id, at, pad.x, pad.z]
			placed.append(zone)
	for zone: StringName in MUST_BE_PLACED:
		if not placed.has(zone):
			return "%s has no placed entrance" % zone
	return ""


func test_listed_zones_are_real() -> String:
	var listed: Array = PADS.keys()
	listed.append_array(NO_PAD)
	for zone: StringName in listed:
		if not ZoneData.ids().has(zone):
			return "%s is not a zones.json id" % zone
	return ""


## Small scatter and big clutter keep SurfaceScatter.ENTRANCE_CLEAR_M from the Aquifer and
## Mine pads; road lamps keep the pads' own reach, GameState.TUNNEL_PAD_REACH_M.
func test_scatter_clutter_and_lamps_stay_clear_of_the_pads() -> String:
	var pads: Array[Vector2] = [
		Vector2(GameState.AQUIFER_PAD.x, GameState.AQUIFER_PAD.z),
		Vector2(GameState.MINE_PAD.x, GameState.MINE_PAD.z),
	]
	var lamps: Array[Vector2] = []
	for id: StringName in RoadLamps.lamp_ids():
		lamps.append_array(RoadLamps.spots(id))
	if lamps.is_empty():
		return "No road lamps to check"
	for pad: Vector2 in pads:
		for lamp: Vector2 in lamps:
			if lamp.distance_to(pad) < GameState.TUNNEL_PAD_REACH_M:
				return "A road lamp at %s is within reach of the pad at %s" % [lamp, pad]
	var reach: float = SurfaceScatter.ENTRANCE_CLEAR_M
	for seed_value: int in [0, 7, 99, 424242]:
		var small: Array[Dictionary] = SurfaceScatter.props(seed_value)
		var big: Array[Dictionary] = BigScatter.props(seed_value)
		if small.is_empty() or big.is_empty():
			return "Seed %d has nothing to check" % seed_value
		for pad: Vector2 in pads:
			for prop: Dictionary in small:
				if Vector2(prop["at"]).distance_to(pad) < reach:
					return "Seed %d: small prop at %s is on the pad at %s" % [seed_value, prop["at"], pad]
			for prop: Dictionary in big:
				for cell: Vector2i in prop["cells"]:
					var corner := Vector2(cell * Terrain.CELL_M)
					if pad.distance_to(pad.clamp(corner, corner + Vector2.ONE * Terrain.CELL_M)) < reach:
						return "Seed %d: big prop cell %s is on the pad at %s" % [seed_value, cell, pad]
	return ""
