class_name BurrowCase
extends RefCounted
## Burrow End's rules (slice 507): Taddy Marrow, a keeper some of the farm's slings go to.
## One saved dictionary on the farm (`burrow_end_state`: { stage, day, hatched, sold }): which kinds
## have hatched here, how many slings were sold, and whether her letter has come. Only the host writes it.
## Below that, how a day's warmth sinks into soil, as pure sums.

const TABLE: StringName = &"burrow_end"
## The stage order, never renamed. New ones go at the end.
const ORDER: Array[String] = ["none", "letter"]
const KEYS: Array[String] = ["stage", "day", "hatched", "sold"]
## What a save may hold. Here and not in the data, so that a data change never refuses a save.
const MAX_DAY: int = 1000000
const MAX_SOLD: int = 1000000
const MAX_KINDS: int = 64


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func clean() -> Dictionary:
	return { "stage": "none", "day": 0, "hatched": [], "sold": 0 }


# --- The book ------------------------------------------------------------------------

## Host: a clutch of `mother` hatched.
static func hatched(farm: Node, mother: String) -> void:
	if FarmCommands.guest:
		return
	if _add_kind(farm, mother):
		farm.burrow_end_changed.emit()


## Host: `count` slings were sold.
static func sold(farm: Node, count: int) -> void:
	if FarmCommands.guest or count < 1:
		return
	var before: int = farm.burrow_end_state["sold"]
	# The room is worked out first, so that no count can overflow the sum.
	var now: int = before + mini(count, MAX_SOLD - before)
	if now == before:
		return
	farm.burrow_end_state["sold"] = now
	farm.burrow_end_changed.emit()


## Host, on load: fills the book from what a farm from before it still shows. A resting mother is no
## proof, since she rests after a lost clutch too. Slings sold before the book are not known.
static func mend(farm: Node) -> void:
	if FarmCommands.guest:
		return
	var added: bool = _add_kind(farm, str(farm.line_state.get("species", "")))
	for key: Variant in farm.pairing_state["slings"]:
		# A key with a "+" is a cross from a very old save, not a kind: no record has that name.
		if not str(key).contains("+") and _add_kind(farm, str(key)):
			added = true
	if added:
		farm.burrow_end_changed.emit()


## True if it was not in the book. Nothing goes in that problem() would refuse.
static func _add_kind(farm: Node, species_id: String) -> bool:
	var kinds: Array = farm.burrow_end_state["hatched"]
	if species_id in kinds or kinds.size() >= MAX_KINDS or not DataManager.has_record(GameState.SPECIES_TABLE, StringName(species_id)):
		return false
	kinds.append(species_id)
	return true


## Host, each morning: the letter, once.
static func dawn(farm: Node, day: int) -> void:
	if FarmCommands.guest or farm.burrow_end_state["stage"] != "none" or (farm.burrow_end_state["hatched"] as Array).is_empty():
		return
	if farm.lab_level() < int(DataManager.get_number(TABLE, "letter_lab_level", 20.0)):
		return
	farm.burrow_end_state["stage"] = "letter"
	farm.burrow_end_state["day"] = day
	farm.post_phone(line("letter"))
	farm.burrow_end_changed.emit()


# --- Warmth in soil (pure) --------------------------------------------------------------
# The air swings warm and cool once a day. Down in the soil that swing is a fading wave: smaller and
# later the deeper you go.

static func _soil(key: String, fallback: float) -> float:
	return DataManager.get_number(TABLE, "soil/" + key, fallback)


## The depth over which the swing falls to 1/e of what it was, in cm.
static func fade_cm() -> float:
	return 100.0 * sqrt(_soil("diffusivity_m2_s", 5.0e-7) * _soil("day_s", 88775.0) / PI)


static func _depth(depth_cm: float) -> float:
	return depth_cm if is_finite(depth_cm) and depth_cm > 0.0 else 0.0


## How far each way from the middle temperature it goes at this depth, in °C.
static func swing_at(depth_cm: float) -> float:
	return _soil("swing_c", 8.0) * exp(-_depth(depth_cm) / fade_cm())


## How long after the air the soil is at its warmest, in hours of the farm's clock.
static func hours_late(depth_cm: float) -> float:
	return _depth(depth_cm) / fade_cm() * GameClock.HOURS_PER_DAY / TAU


static func temp_at(depth_cm: float, hour: float, middle_c: float, warmest_hour: float) -> float:
	return middle_c + swing_at(depth_cm) * cos(TAU * (hour - warmest_hour - hours_late(depth_cm)) / GameClock.HOURS_PER_DAY)


## The least depth where the swing is no more than `tolerance_c`: INF if no depth is enough.
static func least_depth_cm(tolerance_c: float) -> float:
	var swing: float = _soil("swing_c", 8.0)
	if is_nan(tolerance_c) or tolerance_c >= swing:
		return 0.0
	if tolerance_c <= 0.0:
		return INF
	return fade_cm() * log(swing / tolerance_c)


# --- Saves -------------------------------------------------------------------------------

## Why a save's burrow_end_state can't load, or "". typeof, so that true or 1.0 is no whole number.
static func problem(raw: Variant) -> String:
	const BAD: String = "'burrow_end_state' has a bad %s."
	if not raw is Dictionary:
		return "'burrow_end_state' must be a dictionary."
	var state: Dictionary = raw
	if state.size() != KEYS.size() or not state.has_all(KEYS):
		return "'burrow_end_state' has the wrong keys."
	if not state["stage"] is String or not state["stage"] in ORDER:
		return BAD % "stage"
	var begun: bool = state["stage"] != "none"
	if typeof(state["day"]) != TYPE_INT or state["day"] < 0 or state["day"] > MAX_DAY or (state["day"] != 0) != begun:
		return BAD % "day"
	if not state["hatched"] is Array or (state["hatched"] as Array).size() > MAX_KINDS:
		return BAD % "list of kinds"
	var seen: Dictionary = {}
	for id: Variant in state["hatched"]:
		if not id is String or seen.has(id) or not DataManager.has_record(GameState.SPECIES_TABLE, StringName(id)):
			return BAD % "kind"
		seen[id] = true
	if begun and seen.is_empty():
		return BAD % "list of kinds"
	if typeof(state["sold"]) != TYPE_INT or state["sold"] < 0 or state["sold"] > MAX_SOLD:
		return BAD % "count"
	return ""
