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
const MUST_BE_PLACED: Array[StringName] = [&"flooded_aquifer", &"colony_mine"]


func test_placed_entrances_match_their_pads() -> String:
	var placed: Array[StringName] = []
	for id: StringName in BiomeData.ids():
		for zone: StringName in BiomeData.zones(id):
			var at: Variant = BiomeData.entrance_at(id, zone)
			if not at is Vector2 or not PADS.has(zone):
				continue
			var pad: Vector3 = PADS[zone]
			if at != Vector2(pad.x, pad.z):
				return "%s's entrance in %s is %s, its pad is (%s, %s)" % [zone, id, at, pad.x, pad.z]
			placed.append(zone)
	for zone: StringName in MUST_BE_PLACED:
		if not placed.has(zone):
			return "%s has no placed entrance" % zone
	return ""
