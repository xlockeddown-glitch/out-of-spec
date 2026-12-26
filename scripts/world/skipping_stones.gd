extends RefCounted
## Each slot is absent, pocketed [player], or spent [player, hops, launch, landing].
## Sending the path with the slot lets even two throws in one update play separately.

const COUNT: int = 6
const CAIRN := Vector2(88.35, -83.95)
const HALF_BAND: float = 0.15
const MIDDLE: float = 0.6
const SECONDS: float = 4.0
const SOURCE: String = "skip_stone"
## The throw lies north of this line (y grows southward).
const NORTH_LINE_Y: float = -87.95
## A bite lasts three of the bar's rounds. A line older than that, with a little
## slack, was walked away from: the host keeps it until that angler casts again.
## Real time is right: the game only pauses when one player is alone (a joining
## guest lifts it), so no other angler's line can wait through a pause.
const LINE_MSEC: int = int(FishingBar.ROUNDS * FishingBar.ROUND_TIME * 1000.0) + 2000


static func open(farm: Node) -> bool:
	# Dace bite even in acid. Use the bream's open-water window away from the trickle.
	return Terrain.pucker_cut and Fishing._bites(Fishing.species("bathing_cap_bream").bites,
		{"stage": PuckerCase.stage(farm.pucker_state), "side": "open", "mouth": false})


static func for_day(world_seed: int, day: int) -> Array[Vector2]:
	var sites: Array[Vector2] = []
	if not Terrain.pucker_cut:
		return sites
	var rocks := PuckerLook.stone_places()
	for slot: int in COUNT:
		var base := ZoneDepth.stream(world_seed, "flat_%d" % slot, 0, day)
		var start := ZoneDepth.draw(base, 0, 180)
		# Stay on the protected shelf. A coprime stride tries every gap in the bank.
		for attempt: int in 180:
			var at := PuckerLook._on_shore(deg_to_rad(2 * ((start + 73 * attempt) % 180)), 1.1)
			if not fits(at, rocks):
				continue
			if at.distance_to(PuckerLook.RING_AT) < 2.0 or sites.any(func(p: Vector2) -> bool: return at.distance_to(p) < 2.0):
				continue
			sites.append(at)
			break
	return sites


## A stone may lie here: on the protected shelf, and clear of the fixed rocks.
static func fits(at: Vector2, rocks: PackedVector4Array) -> bool:
	return at.y <= -85.5 and PuckerLake.groove_gap_m(at) >= 1.9 and PuckerLook.stone_fits(at, 0.58, rocks)


static func today(farm: Node) -> Dictionary:
	return farm.skip_day if farm.skip_day.get("day") == GameClock.get_day_index() else {}


static func slots(farm: Node) -> Dictionary:
	return today(farm).get("slots", {})


static func at_edge(farm: Node, who: String) -> bool:
	var at := ClaimCase.foot_of(farm, who)
	return at.is_finite() and Fishing.at_spot(farm, who, Fishing.PUCKER_LAKE) and PuckerLake.gap_m(at) > 0.0 and absf(PuckerLake.shore_m(at)) <= 1.0


static func hops(marker: float) -> int:
	var miss := absf(clampf(marker, 0.0, 1.0) - MIDDLE)
	return clampi(roundi(9.0 - 5.0 * miss / HALF_BAND), 1, 9)


static func _allowed(farm: Node, who: String, day: int) -> bool:
	return not FarmCommands.guest and day == GameClock.get_day_index() and open(farm) \
		and (who == farm.HOST_PLAYER_ID or who in farm.guest_ids.values()) and farm.place_of(who) == ZonePresence.FARM \
		and ClaimCase.foot_of(farm, who).is_finite() and not farm._walkers().is_in_area(who)


static func take(farm: Node, who: String, slot: int, day: int) -> String:
	if not _allowed(farm, who, day) or slots(farm).has(slot):
		return "That stone is gone."
	var sites := for_day(farm.world_seed, day)
	if slot < 0 or slot >= sites.size() or ClaimCase.foot_of(farm, who).distance_to(sites[slot]) > Forage.REACH_M:
		return "Walk closer to the stone."
	var taken := slots(farm)
	taken[slot] = [who]
	farm.skip_day = {"day": day, "slots": taken}
	farm.skipping_changed.emit()
	return ""


static func toss(farm: Node, who: String, slot: int, day: int, marker: float) -> String:
	if not is_finite(marker) or not _allowed(farm, who, day) or not at_edge(farm, who):
		return "Stand at the water's edge."
	var taken := slots(farm)
	if taken.get(slot) != [who]:
		return "No stone in your pocket."
	var count := hops(marker)
	var path := flight(farm, who, count)
	if path.is_empty():
		return "Try a clearer stretch of shore."
	taken[slot] = [who, count, path[0], path[1]]
	var records: Dictionary = farm.skip_records
	if count > records.get("hops", 0):
		records.name = CoopUI.player_name(who, farm)
		records.hops = count
	var best: Dictionary = records.get_or_add("best", {})
	best[who] = maxi(count, best.get(who, 0))
	farm._award_xp(SOURCE, who, 1 + (count - 1) / 3)
	farm.skipping_changed.emit()
	return ""


## A guest who is forgotten puts back the stones they never threw.
static func drop_pocketed(farm: Node, who: String) -> void:
	var taken: Dictionary = farm.skip_day.get("slots", {})
	var dropped: bool = false
	for slot: int in taken.keys():
		if taken[slot] == [who]:
			taken.erase(slot)
			dropped = true
	if dropped:
		farm.skipping_changed.emit()


# Where other anglers' lines lie now. Your own line never blocks your throw, and a
# line is not counted for someone who has left the lake, is not on foot, or let it go stale.
static func _lines(farm: Node, who: String) -> Array[Vector2]:
	var banks: Array[Vector2] = []
	for player: String in farm._fish_bites:
		var bite: Dictionary = farm._fish_bites[player]
		if player == who or bite.get("spot") != Fishing.PUCKER_LAKE or Time.get_ticks_msec() - int(bite.get("t", 0)) > LINE_MSEC:
			continue
		var bank: Vector2 = bite.get("bank", ClaimCase.foot_of(farm, player))
		if bank.is_finite() and ClaimCase.foot_of(farm, player).is_finite() and Fishing.at_spot(farm, player, Fishing.PUCKER_LAKE):
			banks.append(bank)
	return banks


# Keep the whole chord north of the floats and away from the dock, both refuges
# and the raft. Fishing has no world bobber, so reserve each angler's inward lane.
static func flight(farm: Node, who: String, count: int) -> Array[Vector2]:
	var foot := ClaimCase.foot_of(farm, who)
	var inward := foot.direction_to(PuckerLake.CENTER)
	var yaw: float = farm._walkers().out[who][3]
	var face := Vector2(-sin(yaw), -cos(yaw))
	var start := foot + inward * maxf(0.0, PuckerLake.shore_m(foot) + 0.36)
	var pads: Array[Vector3] = []
	var hazards: Array[Vector2] = [PuckerLook.RAFT_AT, PuckerLook.REFUGE_AT, PuckerLook.DRIP_AT]
	for step: int in 8:
		hazards.append(PuckerLook.DOCK_AT + Vector2.RIGHT * (step - 3.5))
	for bank: Vector2 in _lines(farm, who):
		for step: int in 7:
			hazards.append(bank.move_toward(PuckerLake.CENTER, step))
	pads.append_array(PuckerLook.lily_pads())
	# Other machines can still be watching Odile swim from the dock to the raft.
	var swim_end := PuckerLook.RAFT_AT + Vector2(-2.2, 0.7)
	var swim_start := PuckerLook.DOCK_AT + Vector2(2.8, -2.0)
	var best: Array[Vector2] = []
	var score: float = -INF
	for turn: int in range(-7, 8):
		var way := inward.rotated(turn * 0.15)
		var end := start + way * (2.0 + 0.67 * count)
		if maxf(foot.y, end.y) > NORTH_LINE_Y or PuckerLake.shore_m(end) > -0.65:
			continue
		var swim := Geometry2D.get_closest_points_between_segments(start, end, swim_start, swim_end)
		var gap: float = minf(4.0, swim[0].distance_to(swim[1]) + 0.8)
		for point: Vector2 in hazards:
			gap = minf(gap, BiomeData.segment_gap(point, start, end))
		for pad: Vector3 in pads:
			gap = minf(gap, BiomeData.segment_gap(Vector2(pad.x, pad.y), start, end) - pad.z)
		for buoy: Vector2 in PuckerLook.BUOYS_AT:
			gap = minf(gap, BiomeData.segment_gap(buoy, start, end) + 1.25)
		var value := gap + 2.0 * face.dot(way)
		if gap >= 2.0 and value > score:
			score = value
			best = [start, end]
	return best


static func _player(id: Variant) -> bool:
	return id is String and id.length() <= 26 and id.begins_with("player_") and id.substr(7).to_int() > 0 and id == "player_%d" % id.substr(7).to_int()


static func _score(value: Variant) -> bool:
	return value is int and value >= 1 and value <= 9


static func valid_day(raw: Variant) -> bool:
	if not raw is Dictionary or raw.is_typed():
		return false
	if raw.is_empty():
		return true
	if raw.size() != 2 or not raw.get("day") is int or raw.day < 0 or raw.day > PuckerCase.MAX_DAY or not raw.get("slots") is Dictionary or raw.slots.is_typed() or raw.slots.size() > COUNT:
		return false
	for key: Variant in raw.slots:
		var row: Variant = raw.slots[key]
		if not key is int or key < 0 or key >= COUNT or not row is Array or row.size() not in [1, 4] or not _player(row[0]):
			return false
		if row.size() == 4:
			if not _score(row[1]):
				return false
			for point: Variant in [row[2], row[3]]:
				if not point is Vector2 or not point.is_finite() or ((point - PuckerLake.CENTER) / PuckerLake.RADII).length_squared() >= 1.0:
					return false
	return true


static func valid_records(raw: Variant) -> bool:
	if not raw is Dictionary or raw.is_typed():
		return false
	if raw.is_empty():
		return true
	if raw.size() != 3 or not _score(raw.get("hops")) or not raw.get("best") is Dictionary or raw.best.is_typed() or raw.best.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	if not raw.get("name") is String or raw.name.length() > 64 or raw.name.strip_edges().is_empty() or raw.name != raw.name.strip_escapes() or "[" in raw.name:
		return false
	for id: Variant in raw.best:
		if not _player(id) or not _score(raw.best[id]) or raw.best[id] > raw.hops:
			return false
	return true
