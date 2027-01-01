class_name BeltDepth
extends RefCounted
## Daily claim layouts and suit air. Layout draws use the same integer stream as the
## rover depths. All tuning and player-facing text are [PLACEHOLDER].

const ZONE: String = "asteroid_belt"
const MAX_DEPTH: int = 6 # [PLACEHOLDER]
## Claims from this depth on are the deep belt: the hard gate (section 4.8) stands in front of them,
## their runs are longer and their grips fewer.
const FIRST_DEEP: int = 4 # [PLACEHOLDER]
const DEEP_LAB_LEVEL: int = 78 # [PLACEHOLDER]
const FINDS_PER_CLAIM: int = 2 # [PLACEHOLDER]
const KIND: String = "metal_sample"
const DEPTH_TAG: String = "@belt-depth:"


## Grips in a claim: the deep claims keep only what the finds need (one to stand at and one
## beside each find, the hatches sharing the ends).
static func hold_count(depth: int) -> int:
	return 1 + FINDS_PER_CLAIM if depth >= FIRST_DEEP else 2 + FINDS_PER_CLAIM


## The lab level the deep belt asks for.
static func deep_lab_level() -> int:
	return maxi(int(Shuttle.number("belt_deep_lab_level", float(DEEP_LAB_LEVEL))), 0)


## Why a player at `lab_level` may not go down to `depth`, or "": the host's hard gate. Depths
## below FIRST_DEEP are never gated, and nothing here stops a way up.
static func deep_gate_problem(depth: int, lab_level: int, station_repaired: bool) -> String:
	if depth < FIRST_DEEP:
		return ""
	if lab_level < deep_lab_level():
		return Shuttle.text("belt_deep_level") % SP811.integer(deep_lab_level())
	if not station_repaired:
		return Shuttle.text("belt_deep_station")
	return ""


static func layout(world_seed: int, depth: int, day: int) -> Dictionary:
	if depth < 1 or depth > MAX_DEPTH:
		return {}
	var base: int = ZoneDepth.stream(world_seed, ZONE, depth, day)
	# [PLACEHOLDER] Each claim has a chain of grips, with wider gaps deeper in.
	# Every adjacent gap fits inside the tether, so a miss always has a way back.
	# The deep claims have fewer grips, so each gap is longer (still inside the tether).
	var gap: float = float(7 + depth) if depth >= FIRST_DEEP else 4.0 + float(depth)
	var holds: Array[Vector3] = []
	var middle: float = float(hold_count(depth) - 1) * 0.5  # centres both the 4-grip and the 3-grip claims
	for index: int in hold_count(depth):
		var offset: float = float(ZoneDepth.draw(base, index, 5) - 2)
		holds.append(Vector3(offset, 0.0, (middle - float(index)) * gap))
	var finds: Array[Dictionary] = []
	for index: int in FINDS_PER_CLAIM:
		finds.append({ "id": ZoneDepth.find_id(index, depth), "kind": KIND, "hold": index + 1 })
	return { "depth": depth, "day": day, "holds": holds, "finds": finds }


## The refusal of a report that names the wrong claim, carrying the host's depth so the
## refused screen need not wait for the places table to sync. The depth is a machine-readable
## prefix, apart from the display text: `refusal_text` strips it, `depth_in` reads it.
static func step_refusal(host_depth: int) -> String:
	return "%s%d %s" % [DEPTH_TAG, host_depth, Shuttle.text("belt_claim_step")]


## The host depth a refusal carries, or -1.
static func depth_in(refusal: String) -> int:
	if not refusal.begins_with(DEPTH_TAG):
		return -1
	var digits: String = refusal.substr(DEPTH_TAG.length()).get_slice(" ", 0)
	return int(digits) if digits.is_valid_int() else -1


## The refusal as the player reads it, without the depth prefix.
static func refusal_text(refusal: String) -> String:
	if depth_in(refusal) < 0:
		return refusal
	return refusal.substr(refusal.find(" ") + 1)


static func reward_credits(depth: int) -> int:
	return int(Shuttle.number("belt_sample_credits", 0.0)) * depth


static func taken_problem(taken: Variant) -> String:
	if not taken is Dictionary:
		return "'belt_finds_taken' must be a dictionary."
	if taken.is_empty():
		return ""
	var day: Variant = taken.get("day")
	var ids: Variant = taken.get("ids")
	if taken.size() != 2 or not day is int or day < 0 or not ids is Array:
		return "'belt_finds_taken' is not a day and its taken finds."
	var valid: Array[String] = DriftFinds.all_ids()
	for depth: int in range(1, MAX_DEPTH + 1):
		for index: int in FINDS_PER_CLAIM:
			valid.append(ZoneDepth.find_id(index, depth))
	for id: Variant in ids:
		if not id is String or not valid.has(id):
			return "'belt_finds_taken' holds a find id that is not valid or is repeated."
		valid.erase(id)
	return ""


static func air_used(since: float, now: float) -> float:
	var air_hours: float = Shuttle.number("belt_air_hours", 6.0) # [PLACEHOLDER]
	return clampf((now - since) * 24.0 / air_hours * 100.0, 0.0, 100.0)


static func air_is_out(used: float) -> bool:
	return is_equal_approx(used, 100.0)


static func within_grace(left: float, now: float) -> bool:
	var grace: float = Shuttle.number("belt_air_grace_hours", 0.75) # [PLACEHOLDER]
	return now >= left and (now - left) * 24.0 <= grace


static func air_out_reply() -> String:
	return Shuttle.text("belt_air_out") % Shuttle.span_text(Shuttle.number("belt_air_grace_hours", 0.75))
