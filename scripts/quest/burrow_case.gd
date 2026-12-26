class_name BurrowCase
extends RefCounted
## Burrow End's rules (slice 507): Taddy Marrow, a keeper some of the farm's slings go to.
## One saved dictionary on the farm (`burrow_end_state`: { stage, day, hatched, sold, probes, records,
## bays, homes, rounds, order, signed, rogue_mornings, sign, last }): which kinds have hatched here, how many slings were sold, and how far the farm has come with
## her: her letter, her lamp lit, the first visit (slice 510), then her probes and beds (slice 511,
## BurrowSoil) and the walk to their own burrows (slice 512, BurrowHomes), then dusk rounds and orders (BurrowBook),
## the day the Dealer Agreement was signed (BurrowPaper), and the dome's Compliance Zone (ZoneSign).
## Only the host writes it.
## Below that, how a day's warmth sinks into soil, as pure sums.

const TABLE: StringName = &"burrow_end"
## The stage order, never renamed. New ones go at the end. From "met" on, each one also goes into the "is"
## of burrow_end_lamp's step in data/quests.json, or a farm past it could never finish that quest.
const ORDER: Array[String] = ["none", "letter", "open", "met", "probes", "beds", "settled", "walkout", "counted"]
const KEYS: Array[String] = ["stage", "day", "hatched", "sold", "probes", "records", "bays", "homes", "rounds", "order", "signed", "rogue_mornings", "sign", "last"]
const SIGN_KEYS: Array[String] = ["stage", "day", "hatched", "sold", "probes", "records", "bays", "homes", "rounds", "order", "signed", "rogue_mornings", "sign"]
const PAPER_KEYS: Array[String] = ["stage", "day", "hatched", "sold", "probes", "records", "bays", "homes", "rounds", "order", "signed"]
## Slice 513's exact book, before the Dealer Agreement.
const BOOK_KEYS: Array[String] = ["stage", "day", "hatched", "sold", "probes", "records", "bays", "homes", "rounds", "order"]
const HOME_KEYS: Array[String] = ["stage", "day", "hatched", "sold", "probes", "records", "bays", "homes"]
## Slice 511's exact book, before homes were kept.
const BED_KEYS: Array[String] = ["stage", "day", "hatched", "sold", "probes", "records", "bays"]
## A save from before the probes holds only these, and a stage no later than "met".
const OLD_KEYS: Array[String] = ["stage", "day", "hatched", "sold"]
## What a save may hold. Here and not in the data, so that a data change never refuses a save.
const MAX_DAY: int = 1000000
const MAX_SOLD: int = 1000000
const MAX_KINDS: int = 64
const QUEST: String = "burrow_end_lamp"
## The site (slice 510), in farm metres: x east, z south. The house lies east to west, its door in the
## west end, and all ground within CLEAR_M of the middle is kept free. The ground gets steeper to the
## north and the rim starts in the east; old land with its ore lies west of x 78, and
## the survey's fifth pin stands at (96, 84). [PLACEHOLDER] spots.
const CENTER := Vector2(90, 72)
const HOUSE_HALF := Vector2(8, 5)
const CLEAR_M: float = 10.0
## Where a player uses the door, and where they stand after coming out. The second is on the path, a
## rover's half width from the wall.
const HATCH_AT := CENTER + Vector2(-8.9, 0)
const DOOR_AT := CENTER + Vector2(-10.2, 0)
const REACH_M: float = 3.5


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func clean() -> Dictionary:
	return { "stage": "none", "day": 0, "hatched": [], "sold": 0, "probes": [{}, {}, {}], "records": {}, "bays": {}, "homes": {}, "rounds": {}, "order": {}, "signed": 0, "rogue_mornings": 0, "sign": 0, "last": 0 }


## A loaded book with what an older save lacks filled in. problem() has passed it.
static func filled(saved: Dictionary) -> Dictionary:
	var state: Dictionary = clean()
	state.merge(saved.duplicate(true), true)
	return state


# --- The book ------------------------------------------------------------------------

## Host: a clutch of `mother` hatched.
static func hatched(farm: Node, mother: String) -> void:
	if FarmCommands.guest:
		return
	if _add_kind(farm, mother):
		farm.burrow_end_changed.emit()


## Host: `count` slings were sold.
static func sold(farm: Node, count: int, tell: bool = true) -> void:
	if FarmCommands.guest or count < 1:
		return
	var before: int = farm.burrow_end_state["sold"]
	# The room is worked out first, so that no count can overflow the sum.
	var now: int = before + mini(count, MAX_SOLD - before)
	if now == before:
		return
	farm.burrow_end_state["sold"] = now
	if tell:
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
	# A clock can move behind saved work. Start unfinished waits at the current time.
	for probe: Dictionary in farm.burrow_end_state["probes"]:
		if not probe.is_empty() and probe["from"] > GameClock.elapsed_days:
			probe["from"] = GameClock.elapsed_days
			added = true
	for home: Dictionary in farm.burrow_end_state["homes"].values():
		if home["day"] > GameClock.get_day_index():
			home["day"] = GameClock.get_day_index()
			added = true
		if home["walk"] > GameClock.elapsed_days:
			home["walk"] = GameClock.elapsed_days
			# The clock starts at zero, but farm days start at one. Keep day <= walk.
			home["day"] = mini(home["day"], floori(GameClock.elapsed_days))
			added = true
	if ORDER.find(farm.burrow_end_stage) >= ORDER.find("settled") and farm.burrow_end_state["day"] > GameClock.get_day_index():
		farm.burrow_end_state["day"] = GameClock.get_day_index()
		added = true
	if BurrowBook.mend(farm.burrow_end_state, GameClock.get_day_index()):
		added = true
	if BurrowPaper.mend(farm.burrow_end_state, GameClock.get_day_index()):
		added = true
	for key: String in ["sign", "last"]:
		if farm.burrow_end_state[key] > GameClock.get_day_index():
			farm.burrow_end_state[key] = GameClock.get_day_index()
			added = true
	if added:
		farm.burrow_end_changed.emit()


## True if it was not in the book. Nothing goes in that problem() would refuse.
static func _add_kind(farm: Node, species_id: String) -> bool:
	var kinds: Array = farm.burrow_end_state["hatched"]
	if species_id in kinds or kinds.size() >= MAX_KINDS or not TankRoom.HABITS.has(species_id):
		return false
	kinds.append(species_id)
	return true


## Host, each morning: the letter once, and on a later morning the lamp. At most one step a day.
static func dawn(farm: Node, day: int) -> void:
	if FarmCommands.guest:
		return
	match str(farm.burrow_end_state["stage"]):
		"none":
			if (farm.burrow_end_state["hatched"] as Array).is_empty() or farm.lab_level() < int(DataManager.get_number(TABLE, "letter_lab_level", 20.0)):
				return
			move_on(farm, "letter", day)
			farm.post_phone(line("letter"))
		"letter":
			if day <= int(farm.burrow_end_state["day"]):
				return
			move_on(farm, "open", day)
			farm.post_phone(line("lamp"))
		_:
			BurrowBook.dawn(farm, day)
			return
	farm.burrow_end_changed.emit()


## Host: on to `stage`. The caller tells.
static func move_on(farm: Node, stage: String, day: int) -> void:
	farm.burrow_end_state["stage"] = stage
	farm.burrow_end_state["day"] = day


# --- The door ------------------------------------------------------------------------

## True once the lamp is lit.
static func is_open(farm: Node) -> bool:
	return ORDER.find(farm.burrow_end_stage) >= ORDER.find("open")


## "" when `who` stands on foot at the door, lit or dark. Guests ask this for their own screen.
static func reach_problem(farm: Node, who: String) -> String:
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if not foot.is_finite():
		return line("on_foot")
	return "" if foot.distance_to(HATCH_AT) <= REACH_M else line("too_far")


static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	var why: String = reach_problem(farm, who)
	return line("not_yet") if why == "" and not is_open(farm) else why


## Host: "enter" is the one job. Everyone goes in as often as they like, so a repeated or late request
## gets a new pass like the first. Only the first visit of all changes the farm.
static func do_step(farm: Node, who: String, job: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and job != "enter":
		why = line("bad_job")
	if why != "":
		return { "ok": false, "line": why }
	farm._walkers().open_burrow_door(who)
	if farm.burrow_end_stage == "open":
		move_on(farm, "met", GameClock.get_day_index())
		farm.burrow_end_changed.emit()
		farm.claim_quests()
	return { "ok": true, "line": "" }


# --- The room ------------------------------------------------------------------------

## What a station says, in the room and on its page. The card names the kinds that hatched here; one
## has before the door can open, so "cards_none" is only for a book somebody edited.
static func station_line(farm: Node, station: String) -> String:
	if station == "taddy":
		return BurrowVisits.taddy(farm)
	if station == "bays" and not farm.burrow_end_state["homes"].is_empty():
		return line("says/bays_home")
	if station != "cards":
		return line("says/" + station)
	var kinds: Array = farm.burrow_end_state["hatched"]
	if kinds.is_empty():
		return line("says/cards_none")
	var names := PackedStringArray()
	for id: Variant in kinds:
		names.append(Substrates.species_name(str(id)))
	return line("says/cards_kinds") % ", ".join(names)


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
	var old: bool = state.size() == OLD_KEYS.size() and state.has_all(OLD_KEYS)
	var beds_book: bool = state.size() == BED_KEYS.size() and state.has_all(BED_KEYS)
	var homes_book: bool = state.size() == HOME_KEYS.size() and state.has_all(HOME_KEYS)
	var orders_book: bool = state.size() == BOOK_KEYS.size() and state.has_all(BOOK_KEYS)
	var paper_book: bool = state.size() == PAPER_KEYS.size() and state.has_all(PAPER_KEYS)
	var sign_book: bool = state.size() == SIGN_KEYS.size() and state.has_all(SIGN_KEYS)
	if not sign_book and not paper_book and not old and not beds_book and not homes_book and not orders_book and (state.size() != KEYS.size() + int(state.has("doors_day")) or not state.has_all(KEYS)):
		return "'burrow_end_state' has the wrong keys."
	if not state["stage"] is String or state["stage"] not in ORDER:
		return BAD % "stage"
	var at: int = ORDER.find(state["stage"])
	if (old and at > ORDER.find("met")) or (beds_book and at > ORDER.find("beds")) or (homes_book and at > ORDER.find("walkout")):
		return BAD % "stage"
	var begun: bool = state["stage"] != "none"
	if typeof(state["day"]) != TYPE_INT or state["day"] < 0 or state["day"] > MAX_DAY or (state["day"] != 0) != begun:
		return BAD % "day"
	if not state["hatched"] is Array or (state["hatched"] as Array).size() > MAX_KINDS:
		return BAD % "list of kinds"
	var seen: Dictionary = {}
	for id: Variant in state["hatched"]:
		if not id is String or seen.has(id) or not TankRoom.HABITS.has(id):
			return BAD % "kind"
		seen[id] = true
	if begun and seen.is_empty():
		return BAD % "list of kinds"
	if typeof(state["sold"]) != TYPE_INT or state["sold"] < 0 or state["sold"] > MAX_SOLD:
		return BAD % "count"
	if old:
		return ""
	var why: String = BurrowSoil.problem(state)
	if why != "" or beds_book:
		return why
	why = BurrowHomes.problem(state)
	if why != "" or homes_book:
		return why
	why = BurrowBook.problem(state)
	if why != "" or orders_book:
		return why
	why = BurrowPaper.problem(state)
	if why != "" or paper_book:
		return why
	if not BurrowSoil._whole(state["rogue_mornings"], 0, ZoneSign.MORNINGS):
		return BAD % "rogue mornings"
	if not BurrowSoil._whole(state["sign"], 0, MAX_DAY) or (state["sign"] != 0 and state["rogue_mornings"] != 0):
		return BAD % "sign"
	if not sign_book:
		if not BurrowSoil._whole(state["last"], 0, MAX_DAY):
			return BAD % "last"
		if state["last"] != 0 and (state["signed"] == 0 or state["last"] < state["signed"]):
			return BAD % "last"
	return ""
