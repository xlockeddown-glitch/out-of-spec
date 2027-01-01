class_name MoonDepth
extends RefCounted
## The Outer Moons' depths 1 to 6 (docs/design/belt_and_outer_moons.md section 5.3, slices 58 and 59).
## Depth 1 is the surface (the highest dose, DoseRules.RATE_PER_DAY) and the dose falls with each step
## down, to nothing at depth 6: a sealed window onto ocean water, a view and no swim. The lift is at
## depth 3 (every third depth) and depths 5 and 6 are the hard gate (lab level and that lift). Pure rules, nothing stored here:
## the layout is a function of the seed and the day (the same integer stream as every other depth),
## `moon_finds_taken` is the one saved record (the same { "day", "ids" } as the belt's), and the cold
## is the shared `cold_since` stamp read through ZoneExposure. All tuning and text are [PLACEHOLDER].

const ZONE: String = Shuttle.OUTER_MOONS
const MAX_DEPTH: int = 6 # [PLACEHOLDER]
## Depths from this one on are the deep ice: the hard gate stands in front of them (section 5.9).
const FIRST_DEEP: int = 5 # [PLACEHOLDER]
const DEEP_LAB_LEVEL: int = 94 # [PLACEHOLDER]
## The lift is at depth 3 (ZoneDepth.LIFT_EVERY); its repair is `lifts_repaired["outer_moons"]`.
const LIFT_DEPTH: int = 3
## The bottom: the sealed window onto the ocean. A view, not a swim; the dose rate here is zero.
const WINDOW_DEPTH: int = 6
## A sealed ice core from this depth or lower is what "Core for the Lab" asks for.
const CORE_QUEST_DEPTH: int = 4
const FINDS_PER_DEPTH: int = 2 # [PLACEHOLDER]
## Which find (by index) sits at the head of the slope; the others are on the flat.
const SLICK_FIND: int = 1
## Find kinds by index, from section 5.7: salts on the flat, a deep find above the slope.
const KINDS: Array[String] = ["frost_salt", "ice_core"]
## Where the depth's hatches stand in the scene (up at the near end, down at the far end).
const HATCH_UP_AT := Vector3(-8.0, 0.0, 0.0)
const HATCH_DOWN_AT := Vector3(8.0, 0.0, 0.0)
## Where the depth 3 lift's console and the depth 6 window stand in the scene [PLACEHOLDER].
const LIFT_AT := Vector3(5.0, 0.0, 5.0)
const WINDOW_AT := Vector3(0.0, 0.0, -7.0)
## The slope's foot and head are this far apart along z (m).
const SLOPE_LENGTH_M: float = 6.0


## The depth `depth` on `day`: { "depth", "day", "foot", "head" (the slope, Vector3s), "finds": [ { "id",
## "kind", "at", "slick" } ] }. Empty for a depth outside 1 to MAX_DEPTH.
static func layout(world_seed: int, depth: int, day: int) -> Dictionary:
	if depth < 1 or depth > MAX_DEPTH:
		return {}
	var base: int = ZoneDepth.stream(world_seed, ZONE, depth, day)
	var side: float = float(ZoneDepth.draw(base, 0, 7)) - 3.0
	var foot := Vector3(side, 0.0, 3.0)
	var head := Vector3(side, 0.0, 3.0 - SLOPE_LENGTH_M)
	var finds: Array[Dictionary] = []
	for index: int in FINDS_PER_DEPTH:
		var at: Vector3 = head + Vector3(1.5, 0.0, 0.0)
		if index != SLICK_FIND:
			at = Vector3(float(ZoneDepth.draw(base, 1 + index, 9)) - 4.0, 0.0, 4.5 + float(ZoneDepth.draw(base, 10 + index, 3)))
			# The camera looks along the diagonal. Separate the boxes across the screen
			# (x - z) by more than their combined half widths and depths, 2.2 m.
			if depth == LIFT_DEPTH and absf((at.x - at.z) - (LIFT_AT.x - LIFT_AT.z)) < 2.2:
				at.x = LIFT_AT.x - 3.0
		finds.append({ "id": ZoneDepth.find_id(index, depth), "kind": KINDS[index % KINDS.size()], "at": at, "slick": index == SLICK_FIND })
	return { "depth": depth, "day": day, "foot": foot, "head": head, "finds": finds }


## The lab level the deep ice asks for.
static func deep_lab_level() -> int:
	return maxi(int(Shuttle.number("moon_deep_lab_level", float(DEEP_LAB_LEVEL))), 0)


## Why a player at `lab_level` may not go down to `depth`, or "": the host's hard gate. Depths below
## FIRST_DEEP are never gated, and nothing here stops a way up.
static func deep_gate_problem(depth: int, lab_level: int, lift_repaired: bool) -> String:
	if depth < FIRST_DEEP:
		return ""
	if lab_level < deep_lab_level():
		return Shuttle.text("moon_deep_level") % SP811.integer(deep_lab_level())
	if not lift_repaired:
		return Shuttle.text("moon_deep_lift")
	return ""


## What repairing the depth 3 lift costs: x credits, y crystal ore.
static func lift_cost() -> Vector2i:
	return Vector2i(maxi(int(Shuttle.number("moon_lift_credits", 200.0)), 0), maxi(int(Shuttle.number("moon_lift_ore", 4.0)), 0))


## Whether the find `find` (a layout entry) is a sealed core at CORE_QUEST_DEPTH or lower.
static func is_deep_core(find: Dictionary, depth: int) -> bool:
	return depth >= CORE_QUEST_DEPTH and str(find.get("kind", "")) == "ice_core"


static func reward_credits(depth: int) -> int:
	return int(Shuttle.number("moon_find_credits", 12.0)) * depth


# --- Slick ice ----------------------------------------------------------------------

## Whether a climb to the head of the slope slides back to the foot: slick ice without cleats.
static func slides(slick: bool, cleats: bool) -> bool:
	return slick and not cleats


## Game minutes a slide back costs (the climb again).
static func slide_cost_min() -> int:
	return maxi(int(Shuttle.number("moon_slide_min", 45.0)), 0)


# --- Cold (the shared `cold_since` stamp, read through ZoneExposure) -------------------

## The cold, 0 to 100 %, of a player who came down at stamp `since`, at `now`.
## Slower than the Ice Caves': IceDepth.COLD_PER_HOUR is 10 an hour here it is 100 / moon_cold_hours.
static func cold_used(since: float, now: float) -> float:
	var hours: float = maxf(Shuttle.number("moon_cold_hours", 16.0), 0.01) # [PLACEHOLDER]
	return clampf((now - since) * 24.0 / hours * 100.0, 0.0, 100.0)


static func cold_is_out(used: float) -> bool:
	return is_equal_approx(used, 100.0)


static func within_grace(left: float, now: float) -> bool:
	var grace: float = Shuttle.number("moon_cold_grace_hours", 1.0) # [PLACEHOLDER]
	return now >= left and (now - left) * 24.0 <= grace


static func cold_out_reply() -> String:
	return Shuttle.text("moon_cold_out") % Shuttle.span_text(Shuttle.number("moon_cold_grace_hours", 1.0))


static func dose_out_reply() -> String:
	return Shuttle.text("moon_dose_out")


## Why a heater cartridge can't be bought, or "". It is the Ice Caves' cartridge (IceDepth.HEATER_COST_CREDITS)
## sold at the base's shop: the next descent starts warm.
static func heater_problem(depth: int, credits: int) -> String:
	if depth != 0:
		return Shuttle.text("belt_gear_wrong")
	if credits < IceDepth.HEATER_COST_CREDITS:
		return Shuttle.text("belt_gear_short")
	return ""


# --- Finds taken ----------------------------------------------------------------------

## Every find id the depths can hold, in order.
static func find_ids() -> Array[String]:
	var ids: Array[String] = []
	for depth: int in range(1, MAX_DEPTH + 1):
		for index: int in FINDS_PER_DEPTH:
			ids.append(ZoneDepth.find_id(index, depth))
	return ids


static func taken_problem(taken: Variant) -> String:
	if not taken is Dictionary:
		return "'moon_finds_taken' must be a dictionary."
	if taken.is_empty():
		return ""
	var day: Variant = taken.get("day")
	var ids: Variant = taken.get("ids")
	if taken.size() != 2 or not day is int or day < 0 or not ids is Array:
		return "'moon_finds_taken' is not a day and its taken finds."
	var valid: Array[String] = find_ids()
	for id: Variant in ids:
		if not id is String or not valid.has(id):
			return "'moon_finds_taken' holds a find id that is not valid or is repeated."
		valid.erase(id)
	return ""
