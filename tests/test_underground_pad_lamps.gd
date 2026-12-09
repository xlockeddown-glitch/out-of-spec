extends RefCounted
## The underground exit pad (GameState.TUNNEL_EXIT) and the moon caves' hatches, lift and window
## keep every lamp off their use reach, as the surface pads do in test_entrance_pads.gd.

## How close a beacon may stand to a console that is not its own, in a moon cave (m) [PLACEHOLDER].
## The cave's own use reach is 9 m, far wider than the hatch (a 1.4 m box), so this is the
## footprint plus a step, not that reach.
const MOON_CLEAR_M: float = 2.0


## Every lamp that hangs in a depth hub, as Vector2 (x, z) with a label.
func _hub_lamps() -> Dictionary[String, Vector2]:
	var out: Dictionary[String, Vector2] = {}
	var house: Vector3 = TunnelRock.at_in(AquiferDepth.hub_grid(), AquiferDepth.PUMP_HOUSE_CELL)
	var spots: Dictionary[String, Vector3] = {
		"aquifer landing lamp": FloodedAquifer.LANDING_LAMP_AT,
		"aquifer pump house lamp": house + FloodedAquifer.PUMP_HOUSE_LAMP_OFFSET,
		"aquifer trunk lamp": FloodedAquifer.TRUNK_LAMP_AT,
		"aquifer north chamber lamp": FloodedAquifer.NORTH_CHAMBER_LAMP_AT,
		"olympus skylight lamp": OlympusDepth.hub_skylight_position(),
		"hub lift beacon": ZoneDepth.lift_position(0) + LiftBeacon.LIFT_OFFSET,
	}
	for label: String in spots:
		out[label] = Vector2(spots[label].x, spots[label].z)
	return out


func test_no_lamp_stands_within_reach_of_the_underground_exit_pad() -> String:
	var pad := Vector2(GameState.TUNNEL_EXIT.x, GameState.TUNNEL_EXIT.z)
	var lamps: Dictionary[String, Vector2] = _hub_lamps()
	if lamps.size() < 5:
		return "Hub lamps were lost"
	for label: String in lamps:
		var lamp: Vector2 = lamps[label]
		var off: Vector2 = (lamp - pad).abs()
		if maxf(off.x, off.y) <= BiomeData.PAD_HALF_M:
			return "The %s at %s stands on the exit pad at %s" % [label, lamp, pad]
		if lamp.distance_to(pad) <= GameState.TUNNEL_PAD_REACH_M:
			return "The %s at %s is within reach of the exit pad at %s" % [label, lamp, pad]
	return ""


func test_no_moon_beacon_stands_within_reach_of_another_console() -> String:
	var checked: int = 0
	var consoles_seen: int = 0
	for depth: int in range(1, MoonDepth.MAX_DEPTH + 1):
		var consoles: Dictionary[String, Vector3] = {"hatch up": MoonDepth.HATCH_UP_AT}
		if depth < MoonDepth.MAX_DEPTH:
			consoles["hatch down"] = MoonDepth.HATCH_DOWN_AT
		if depth == MoonDepth.LIFT_DEPTH:
			consoles["lift"] = MoonDepth.LIFT_AT
		if depth == MoonDepth.WINDOW_DEPTH:
			consoles["window"] = MoonDepth.WINDOW_AT
		if depth == MoonDepth.MAX_DEPTH:
			consoles["prestige spider"] = MoonCave.PRESTIGE_SPIDER_AT
			consoles["prestige cell"] = MoonCave.PRESTIGE_CELL_AT
		# Each beacon belongs to its own console and may stand beside it.
		var beacons: Dictionary[String, Array] = {"way up beacon": ["hatch up", MoonDepth.HATCH_UP_AT + MoonCave.WAY_UP_OFFSET]}
		if depth == MoonDepth.LIFT_DEPTH:
			beacons["lift beacon"] = ["lift", MoonDepth.LIFT_AT + LiftBeacon.LIFT_OFFSET]
		for label: String in beacons:
			var own: String = beacons[label][0]
			var beacon: Vector3 = beacons[label][1]
			checked += 1
			for console: String in consoles:
				consoles_seen += 1
				if console == own:
					continue
				var there: Vector3 = consoles[console]
				if Vector2(beacon.x - there.x, beacon.z - there.z).length() <= MOON_CLEAR_M:
					return "Depth %d: the %s at %s is within %s m of the %s" % [depth, label, beacon, MOON_CLEAR_M, console]
	if checked == 0 or consoles_seen == 0:
		return "No moon beacons or consoles to check"
	return ""
