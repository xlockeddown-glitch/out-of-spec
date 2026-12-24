extends RefCounted
## Where no fill piece may stand: on a quest site's footprint, or in the water of the river or the wash.


## Not the Umbra camp: the fill is laid there as ever and not drawn, which test_umbra_site checks.
## "" if a piece of this reach at `at` clears every quest site and the water, else what it hits.
static func problem(at: Vector2, radius: float) -> String:
	for feet: Dictionary in [MaybeShed.landmark_footprints(), ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(), GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(),
			QuietHouseDoor.landmark_footprints(), QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints()]:
		for site: String in feet:
			var foot: Rect2 = feet[site]
			if at.distance_to(at.clamp(foot.position, foot.end)) <= radius:
				return "quest site %s %s" % [site, foot]
	# shore_m is below 0 in the water and counts metres from the shore line outside it.
	if WestRiver.shore_m(at) < radius:
		return "the river's water (%.2f m from the shore, reach %.2f m)" % [WestRiver.shore_m(at), radius]
	if PuckerLake.reserved(at, radius) or PuckerLake.barren(at):
		return "the pucker shore, groove or pad"
	# The wash's ellipse, grown by the piece's reach.
	if Terrain._out(at, Terrain.WASH_AT, Terrain.WASH_RADII + Vector2.ONE * radius) < 1.0:
		return "the wash's water"
	return ""
