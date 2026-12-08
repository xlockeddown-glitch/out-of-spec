extends RefCounted
## Every way in that data/biomes.json places must be where GameState builds its pad.

## Zones whose entrance is the pad itself. The Lava Tubes are apart: their entrance
## is the mouth and TUNNEL_PAD is the parking spot in front of it.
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
	for zone: StringName in PADS:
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


## Small scatter and big clutter keep SurfaceScatter.ENTRANCE_CLEAR_M from every
## zone pad. Every road lamp stands off each pad's 4 by 4 m footprint and keeps the
## pad's own reach, GameState.TUNNEL_PAD_REACH_M, except that Valles' short branch
## lights its own pad's corners (slice 205).
func test_scatter_clutter_and_lamps_stay_clear_of_the_pads() -> String:
	var pads: Array[Vector2] = []
	for pad_at: Vector3 in PADS.values():
		pads.append(Vector2(pad_at.x, pad_at.z))
	var valles := Vector2(GameState.VALLES_PAD.x, GameState.VALLES_PAD.z)
	var checked: int = 0
	for id: StringName in RoadLamps.lamp_ids():
		for lamp: Vector2 in RoadLamps.spots(id):
			checked += 1
			for pad: Vector2 in pads:
				var off: Vector2 = (lamp - pad).abs()
				if maxf(off.x, off.y) <= BiomeData.PAD_HALF_M:
					return "A %s lamp at %s stands on the pad at %s" % [id, lamp, pad]
				if pad == valles and id == &"valles_marineris":
					continue
				if lamp.distance_to(pad) < GameState.TUNNEL_PAD_REACH_M:
					return "A %s lamp at %s is within reach of the pad at %s" % [id, lamp, pad]
	if checked == 0:
		return "No road lamps to check"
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


## The fixed dressing of the biomes that have any near a way in keeps
## SurfaceScatter.ENTRANCE_CLEAR_M from the four pads placed in slice 225
## (small scatter is checked above).
func test_dressing_stays_clear_of_the_new_pads() -> String:
	var feet: Dictionary[String, Rect2] = {}
	for rock: Vector4 in FrostDressing.spots():
		feet["frost rock %s" % rock] = LandmarkDressing.footprint(Vector2(rock.x, rock.y), Vector2.ONE * rock.z)
	for at: Vector2 in BasaltDressing.spots():
		feet["basalt vent %s" % at] = LandmarkDressing.footprint(at, Vector2.ONE * BasaltDressing.VENT_HALF_M)
	var parts: Dictionary[String, Vector4] = LandingDressing.parts()
	for part_name: String in parts:
		var part: Vector4 = parts[part_name]
		feet["landing " + part_name] = LandmarkDressing.footprint(Vector2(part.x, part.y), Vector2(part.z, part.w))
	# Keys are prefixed by biome: merged bare, same-named landmarks would overwrite each other.
	var expected: int = feet.size()
	var by_biome: Dictionary[String, Dictionary] = {
		"frost": FrostDressing.landmark_footprints(),
		"basalt": BasaltDressing.landmark_footprints(),
		"landing": LandingDressing.landmark_footprints(),
	}
	for biome: String in by_biome:
		var set_of: Dictionary = by_biome[biome]
		expected += set_of.size()
		for label: String in set_of:
			feet["%s landmark %s" % [biome, label]] = set_of[label]
	if feet.size() != expected:
		return "Footprints were lost in the merge: %d of %d kept" % [feet.size(), expected]
	if FrostDressing.spots().size() != FrostDressing.ROCKS.size():
		return "A listed frost rock was refused"
	for pad_at: Vector3 in [GameState.ICE_PAD, GameState.VALLES_PAD, GameState.OLYMPUS_PAD, GameState.POLAR_PAD]:
		var pad := Vector2(pad_at.x, pad_at.z)
		for label: String in feet:
			var foot: Rect2 = feet[label]
			if pad.distance_to(pad.clamp(foot.position, foot.end)) < SurfaceScatter.ENTRANCE_CLEAR_M:
				return "The %s is on the pad at %s" % [label, pad]
	return ""
