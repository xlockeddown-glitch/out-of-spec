class_name CurioCase
extends RefCounted
## Returns Mountain and the Prove-It Bench on Hullabaloo (slice 429): the rules.
##
## The mountain holds FINDS a day: gadgets in boxes with a rarity color and a loud claim. The
## louder the box, the worse the gadget. A find is made from the farm's seed, the day and its
## number only (find()), so the host and every guest see the same pile, and nothing about a
## gadget is kept in the farm but its id: its readings, its answer and its verdict are worked
## out again when asked for. The answer and the verdict both come from the readings as shown
## (solve()), never from a hidden value.
##
## Pure rules. GameState keeps `hullabaloo_finds_taken`, `curios` and `boasts`, and decides
## take_hullabaloo_find and test_curio on the host. No CR anywhere: a gadget has no price and a
## Boast buys nothing. Every word and number is in data/curios.json [PLACEHOLDER].

const TABLE: StringName = &"curios"
const ZONE: String = "hullabaloo_returns"
## The saved rows of `curios`.
const UNTESTED: String = "untested"
const SHELF: String = "shelf"
## Far more than players could carry between them [ASSUMPTION]: a save holding more is damaged.
const MAX_UNTESTED: int = 96
## What a save may hold whatever data/curios.json says today: its limits are for playing and may
## change, and a farm saved under larger ones must still load.
const MAX_SHELF: int = 96
const MAX_FINDS: int = 32

const THERMOMETER: String = "thermometer"
const SCALE: String = "scale"
const CLOCK: String = "clock"
const NOISEMAKER: String = "noisemaker"
const KINDS: Array[String] = [THERMOMETER, SCALE, CLOCK, NOISEMAKER]

## What the bench holds as true [PLACEHOLDER].
const ICE_C: float = 0.0
const WARM_C: float = 40.0
const MASS_G: float = 100.0
const RUN_S: float = 600.0
const DAY_S: float = 86400.0
const CALIBRATOR_DB: float = 94.0

## The shapes five weighings scatter in, in steps of the scale; find() widens and turns them.
const SCATTERS: Array = [[0, 1, -1, 0, 2], [1, -1, 2, -2, 1], [0, -1, 1, 2, -1]]


# --- Data -----------------------------------------------------------------------

static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, "lines/" + key, ""))


static func _int(key: String) -> int:
	return int(DataManager.get_value(TABLE, key, 0))


static func finds_per_day() -> int:
	return _int("finds_per_day")


static func carry_limit() -> int:
	return _int("carry_limit")


static func shelf_size() -> int:
	return _int("shelf_size")


static func boasts_per_day() -> int:
	return _int("boasts_per_day")


static func wrong_minutes() -> float:
	return float(DataManager.get_value(TABLE, "wrong_minutes", 0.0))


## The rarities, plainest first: { id, name, chance_pct, lives_up_pct, color }.
static func rarities() -> Array:
	return DataManager.get_value(TABLE, "rarities", [])


static func rarity(rarity_id: String) -> Dictionary:
	for row: Dictionary in rarities():
		if row["id"] == rarity_id:
			return row
	return {}


## One kind of gadget: { name, test, unit, decimals, resolution, tolerance, claims }.
static func kind(kind_id: String) -> Dictionary:
	return DataManager.get_value(TABLE, "kinds/" + kind_id, {})


## The claim on a box of this kind and rarity: { value, words } and "never" when no gadget
## could live up to it.
static func claim(kind_id: String, rarity_id: String) -> Dictionary:
	return (kind(kind_id).get("claims", {}) as Dictionary).get(rarity_id, {})


static func test_ids() -> Array:
	return (DataManager.get_value(TABLE, "tests", {}) as Dictionary).keys()


static func test(test_id: String) -> Dictionary:
	return DataManager.get_value(TABLE, "tests/" + test_id, {})


## The kinds a box of this rarity may hold, given whether its gadget lives up to its claim.
static func kinds_allowed(rarity_id: String, lives_up: bool) -> Array[String]:
	var out: Array[String] = []
	for kind_id: String in KINDS:
		if not (lives_up and bool(claim(kind_id, rarity_id).get("never", false))):
			out.append(kind_id)
	return out


# --- Ids ------------------------------------------------------------------------

static func find_id(index: int) -> String:
	return "rm_f%d" % index


## The number of a find of today's pile, or -1. `most`: how many finds a pile may have.
static func find_index(text: String, most: int = finds_per_day()) -> int:
	for index: int in most:
		if text == find_id(index):
			return index
	return -1


## A gadget's id for good: the day it lay on the mountain and its number there.
static func curio_id(day: int, index: int) -> String:
	return "h%d_%d" % [day, index]


## [day, index] of a gadget's id, or [] when it is none.
static func curio_parts(text: String) -> Array:
	var parts: PackedStringArray = text.substr(1).split("_")
	if not text.begins_with("h") or parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return []
	var day: int = int(parts[0])
	var index: int = int(parts[1])
	if day < 0 or index < 0 or index >= MAX_FINDS or curio_id(day, index) != text:
		return []
	return [day, index]


# --- The pile -------------------------------------------------------------------

## Find `index` of the pile of `day`, whole: { id, curio, day, index, rarity, kind, lives_up
## (the roll), claim (its number), readings }. From the seed, the day and the number only:
## integer hashes (ZoneDepth), never Godot's RNG. The readings are multiples of the kind's
## resolution, and solve() of them always agrees with the roll.
static func find(world_seed: int, day: int, index: int) -> Dictionary:
	var base: int = ZoneDepth.stream(world_seed, ZONE, index + 1, day)
	var roll: int = ZoneDepth.draw(base, 1, 100)
	var rarity_row: Dictionary = {}
	for row: Dictionary in rarities():
		rarity_row = row
		roll -= int(row["chance_pct"])
		if roll < 0:
			break
	var rarity_id: String = rarity_row["id"]
	var lives_up: bool = ZoneDepth.draw(base, 2, 100) < int(rarity_row["lives_up_pct"])
	var allowed: Array[String] = kinds_allowed(rarity_id, lives_up)
	var kind_id: String = allowed[ZoneDepth.draw(base, 3, allowed.size())]
	var said: Dictionary = claim(kind_id, rarity_id)
	return {
		"id": find_id(index), "curio": curio_id(day, index), "day": day, "index": index,
		"rarity": rarity_id, "kind": kind_id, "lives_up": lives_up, "claim": float(said["value"]),
		"readings": _readings(base, kind_id, float(said["value"]), lives_up, bool(said.get("never", false))),
	}


static func _sign(base: int, tag: int) -> int:
	return 1 if ZoneDepth.draw(base, tag, 2) == 1 else -1


## How far apart, in steps, two readings lie: clearly inside a claim of `claim_steps` (which may be
## a fraction) or clearly outside it, with room for the correction to stretch them by 2 %.
static func _spread(base: int, tag: int, claim_steps: float, lives_up: bool) -> int:
	if lives_up:
		return ZoneDepth.draw(base, tag, int(floor(claim_steps * 0.97)) + 1)
	var least: int = int(floor(claim_steps * 1.05)) + 2
	return least + ZoneDepth.draw(base, tag, least + 3)


static func _readings(base: int, kind_id: String, claimed: float, lives_up: bool, never: bool) -> Dictionary:
	match kind_id:
		THERMOMETER:
			var ice: int = _sign(base, 10) * (5 + ZoneDepth.draw(base, 11, 76))
			var span: int = 4000 + _sign(base, 12) * (20 + ZoneDepth.draw(base, 13, 61))
			var truth: int = 1200 + ZoneDepth.draw(base, 14, 2301)
			var third: int = ice + roundi(truth * span / 4000.0)
			var again: int = third + _sign(base, 15) * _spread(base, 16, claimed * 100.0, lives_up)
			return { "ice": ice / 100.0, "warm": (ice + span) / 100.0, "third": third / 100.0, "again": again / 100.0 }
		SCALE:
			var shape: Array = SCATTERS[ZoneDepth.draw(base, 20, SCATTERS.size())]
			var one: float = _deviation(shape)
			var steps: float = claimed * 1000.0
			var widen: int = 1 + ZoneDepth.draw(base, 21, maxi(int(floor(steps * 0.95 / one)), 1))
			if not lives_up:
				var least: int = int(floor(steps * 1.1 / one)) + 1
				widen = least + ZoneDepth.draw(base, 21, least + 1)
			var bias: int = _sign(base, 22) * (50 + ZoneDepth.draw(base, 23, 851))
			var turn: int = ZoneDepth.draw(base, 24, shape.size())
			var flip: int = _sign(base, 25)
			var weighings: Array[float] = []
			for i: int in shape.size():
				weighings.append((100000 + bias + flip * widen * int(shape[(i + turn) % shape.size()])) / 1000.0)
			return { "weighings": weighings }
		CLOCK:
			var gain: int = _sign(base, 30) * (50 + ZoneDepth.draw(base, 31, 351))
			# One step of a run (0.01 s) is 1.44 s a day.
			var apart: int = 1 + ZoneDepth.draw(base, 32, 5) if never \
					else _spread(base, 32, claimed / (0.01 / RUN_S * DAY_S), lives_up)
			return { "runs": [gain / 100.0, (gain + _sign(base, 33) * apart) / 100.0] }
	var error: int = _sign(base, 40) * (3 + ZoneDepth.draw(base, 41, 28))
	var real: int = roundi(claimed * 10.0)
	if never:
		real -= 200 + ZoneDepth.draw(base, 42, 301)
	elif lives_up:
		real += ZoneDepth.draw(base, 42, 61)
	else:
		real -= 5 + ZoneDepth.draw(base, 42, 146)
	return { "calibrator": (940 + error) / 10.0, "gadget": (real + error) / 10.0 }


static func _mean(values: Array) -> float:
	var sum: float = 0.0
	for value: Variant in values:
		sum += float(value)
	return sum / values.size()


## The sample standard deviation (n - 1).
static func _deviation(values: Array) -> float:
	var mean: float = _mean(values)
	var squares: float = 0.0
	for value: Variant in values:
		squares += (float(value) - mean) ** 2
	return sqrt(squares / (values.size() - 1))


## What the bench works out from a gadget's readings AS SHOWN, for a claim of `claimed`:
## { answer (the number the player must enter), measured (what the claim is judged on),
##   lives_up, miss (how many times over it misses its claim, 0 when it lives up),
##   mistakes (name -> the number a common mistake gives) }.
static func solve(kind_id: String, readings: Dictionary, claimed: float) -> Dictionary:
	var answer: float = 0.0
	var measured: float = 0.0
	var mistakes: Dictionary = {}
	match kind_id:
		THERMOMETER:
			var per_degree: float = (float(readings["warm"]) - float(readings["ice"])) / (WARM_C - ICE_C)
			answer = (float(readings["third"]) - float(readings["ice"])) / per_degree
			measured = absf(float(readings["again"]) - float(readings["third"])) / per_degree
			mistakes["offset_only"] = float(readings["third"]) - float(readings["ice"])
		SCALE:
			var weighings: Array = readings["weighings"]
			answer = _mean(weighings) - MASS_G
			measured = _deviation(weighings)
			mistakes["largest"] = float(weighings.max()) - MASS_G
		CLOCK:
			var runs: Array = readings["runs"]
			answer = _mean(runs) / RUN_S * DAY_S
			measured = absf(float(runs[0]) - float(runs[1])) / RUN_S * DAY_S
			mistakes["per_run"] = _mean(runs)
		NOISEMAKER:
			var error: float = float(readings["calibrator"]) - CALIBRATOR_DB
			answer = float(readings["gadget"]) - error
			measured = answer
			mistakes["added"] = float(readings["gadget"]) + error
	var loud: bool = kind_id == NOISEMAKER
	# The readings are whole steps, so a level that equals its claim is only float dust away from it.
	var lives_up: bool = measured >= claimed - 1e-6 if loud else measured <= claimed
	var miss: float = 0.0
	if not lives_up:
		miss = pow(10.0, (claimed - measured) / 10.0) if loud else measured / claimed
	return { "answer": answer, "measured": measured, "lives_up": lives_up, "miss": miss, "mistakes": mistakes }


## Judges `answer` for a gadget: { right, mistake ("" or which common one), hint }.
static func judge(piece: Dictionary, answer: float) -> Dictionary:
	var kind_id: String = piece["kind"]
	var solved: Dictionary = solve(kind_id, piece["readings"], piece["claim"])
	var target: float = solved["answer"]
	if piece.has("answer_decimals"):
		target = snappedf(target, pow(10.0, -float(piece["answer_decimals"])))
	var near: float = float(kind(kind_id)["tolerance"])
	var tolerance: float = float(piece.get("tolerance", near))
	if piece.has("tolerance_pct"):
		tolerance = absf(target) * float(piece["tolerance_pct"]) / 100.0
	if absf(answer - target) <= tolerance + (1e-9 if piece.has("tolerance") or piece.has("tolerance_pct") else 0.0):
		return { "right": true, "mistake": "", "hint": "" }
	var bench: Dictionary = test(str(kind(kind_id)["test"]))
	# A gadget's own tolerance is for its right answer only: a wide one would name the wrong mistake.
	for mistake: String in solved["mistakes"]:
		if absf(answer - float(solved["mistakes"][mistake])) <= near:
			return { "right": false, "mistake": mistake, "hint": str(bench["mistakes"][mistake]) }
	return { "right": false, "mistake": "", "hint": _general_hint(kind_id, piece["readings"]) }


static func _n(kind_id: String, value: float) -> String:
	return SP811.number(value, int(kind(kind_id)["decimals"]))


## A hint using the readings from the actual gadget.
static func reading_hint(piece: Dictionary) -> String:
	return _general_hint(piece["kind"], piece["readings"])


static func _general_hint(kind_id: String, readings: Dictionary) -> String:
	var words: String = str(test(str(kind(kind_id)["test"]))["general"])
	match kind_id:
		THERMOMETER:
			return words % [_n(kind_id, readings["ice"]), _n(kind_id, readings["warm"]), _n(kind_id, WARM_C - ICE_C)]
		SCALE:
			var weighings: Array = readings["weighings"]
			return words % [_n(kind_id, weighings.min()), _n(kind_id, weighings.max()), _n(kind_id, MASS_G)]
		CLOCK:
			return words % [SP811.number(readings["runs"][0], 2), SP811.number(readings["runs"][1], 2), SP811.integer(int(RUN_S)), SP811.integer(int(DAY_S))]
	return words % [_n(kind_id, readings["calibrator"]), _n(kind_id, CALIBRATOR_DB)]


# --- For the screens (part 2) ---------------------------------------------------

## What a box shows of gadget `curio`: { id (the curio's), find (its id on the pile), day, index,
## rarity, rarity_name, kind, kind_name, claim (the box's words), color (Color) }. Nothing of how
## good it is. {} when `curio` is no gadget's id.
static func box(world_seed: int, curio: String) -> Dictionary:
	var parts: Array = curio_parts(curio)
	if parts.is_empty():
		return {}
	var piece: Dictionary = find(world_seed, parts[0], parts[1])
	var rarity_row: Dictionary = rarity(piece["rarity"])
	return {
		"id": curio, "find": piece["id"], "day": piece["day"], "index": piece["index"],
		"rarity": piece["rarity"], "rarity_name": str(rarity_row["name"]),
		"kind": piece["kind"], "kind_name": str(kind(piece["kind"])["name"]),
		"claim": claim_words(piece["kind"], piece["rarity"]),
		"color": Color.html(str(rarity_row["color"])),
	}


## The words on a box of this kind and rarity, its number written out.
static func claim_words(kind_id: String, rarity_id: String) -> String:
	var said: Dictionary = claim(kind_id, rarity_id)
	var words: String = str(said.get("words", ""))
	return words % _n(kind_id, float(said["value"])) if words.contains("%s") else words


## Draw from the whole pile. Picking up a box must not change the sign.
static func featured(world_seed: int, day: int) -> String:
	var count: int = finds_per_day()
	if count <= 0:
		return ""
	var index: int = ZoneDepth.draw(ZoneDepth.stream(world_seed, "featured", 0, day), 0, count)
	return find(world_seed, day, index).kind


static func featured_open(boasts: Dictionary, day: int, featured_kind: String) -> bool:
	return featured_kind != "" and boasts.get("featured_day", -1) != day


static func announcement(world_seed: int, day: int, bunting: bool = false) -> String:
	var id: String = featured(world_seed, day)
	return "" if id == "" else line("bunting" if bunting else "featured") % kind(id).name


static func near_bench(walkers: Node, who: String) -> bool:
	var pose: Array = walkers.moon_poses(Shuttle.HULLABALOO).get(who, [])
	if pose.is_empty():
		return false
	var bench: Vector3 = HullabalooTown.spot(HullabalooHub.READ_AT.Bench)
	return Vector2(pose[0] - bench.x, pose[2] - bench.z).length() <= HullabalooHub.NEAR_M


## Today's pile for the screens: the box() of each of the day's finds, in order, each with "taken"
## (whether somebody dug it out already; `taken` is GameState.hullabaloo_finds_taken).
static func pile(world_seed: int, day: int, taken: Dictionary = {}) -> Array[Dictionary]:
	var gone: Array[String] = PhobosDepth.taken_today(taken, day)
	var out: Array[Dictionary] = []
	for index: int in finds_per_day():
		var row: Dictionary = box(world_seed, curio_id(day, index))
		row["taken"] = find_id(index) in gone
		out.append(row)
	return out


## The ids of the untested gadgets `player_id` carries (`curios` is GameState.curios).
static func carried_ids(curios: Dictionary, player_id: String) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in curios.get(UNTESTED, []):
		if row["holder"] == player_id:
			out.append(row["id"])
	return out


## The untested gadgets one player carries: the box() of each, with "holder".
static func carried(curios: Dictionary, world_seed: int, player_id: String) -> Array[Dictionary]:
	return untested(curios, world_seed).filter(func(row: Dictionary) -> bool: return row["holder"] == player_id)


## Every untested gadget, oldest first: the box() of each, with "holder" (who carries it; that
## player may have left, and anybody on Hullabaloo may still test it).
static func untested(curios: Dictionary, world_seed: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in curios.get(UNTESTED, []):
		var shown: Dictionary = box(world_seed, row["id"])
		shown["holder"] = row["holder"]
		out.append(shown)
	return out


## Who carries untested gadget `curio`, or "" when it is not an untested one.
static func holder_of(curios: Dictionary, curio: String) -> String:
	for row: Dictionary in curios.get(UNTESTED, []):
		if row["id"] == curio:
			return row["holder"]
	return ""


## What the bench shows for gadget `curio`: { kind, test (the test that suits it), test_name,
## readings (the shown numbers: thermometer { ice, warm, third, again }, scale { weighings: 5 },
## clock { runs: 2 }, noisemaker { calibrator, gadget }), unit, decimals, text (the question, its
## numbers written out) }. {} when `curio` is no gadget's id.
static func shown(world_seed: int, curio: String) -> Dictionary:
	var parts: Array = curio_parts(curio)
	if parts.is_empty():
		return {}
	return shown_piece(find(world_seed, parts[0], parts[1]))


## The same bench view for a fixed gadget with its own readings.
static func shown_piece(piece: Dictionary) -> Dictionary:
	var kind_id: String = piece["kind"]
	var row: Dictionary = kind(kind_id)
	var readings: Dictionary = piece["readings"]
	var asks: String = str(test(str(row["test"]))["asks"])
	match kind_id:
		THERMOMETER:
			asks = asks % [_n(kind_id, ICE_C), _n(kind_id, readings["ice"]), _n(kind_id, WARM_C), _n(kind_id, readings["warm"]), _n(kind_id, readings["third"]), _n(kind_id, readings["again"])]
		SCALE:
			asks = asks % [_n(kind_id, MASS_G), " g, ".join((readings["weighings"] as Array).map(func(value: float) -> String: return _n(kind_id, value)))]
		CLOCK:
			asks = asks % [SP811.integer(int(RUN_S)), SP811.signed(readings["runs"][0], 2), SP811.signed(readings["runs"][1], 2)]
		NOISEMAKER:
			asks = asks % [_n(kind_id, readings["calibrator"]), _n(kind_id, CALIBRATOR_DB), _n(kind_id, readings["gadget"])]
	return {
		"kind": kind_id, "test": str(row["test"]), "test_name": str(test(str(row["test"]))["name"]),
		"readings": readings, "unit": str(row["unit"]), "decimals": int(row["decimals"]), "text": asks,
	}


## The verdict on gadget `curio`: { lives_up, stamp ("TRUTH STAMP" or "OUT OF SPEC"), measured,
## miss (times over its claim, 0 when it lives up), text (the sentence) }. The same for the host
## and a guest: it is worked out from the readings. {} when `curio` is no gadget's id.
static func verdict(world_seed: int, curio: String) -> Dictionary:
	var parts: Array = curio_parts(curio)
	if parts.is_empty():
		return {}
	var piece: Dictionary = find(world_seed, parts[0], parts[1])
	var kind_id: String = piece["kind"]
	var solved: Dictionary = solve(kind_id, piece["readings"], piece["claim"])
	var lives_up: bool = solved["lives_up"]
	var stamp: String = line("truth" if lives_up else "out")
	var measured: float = solved["measured"]
	# The judged number is finer than a reading: one more digit than the readings have.
	var parts_of: Array = [stamp, claim_words(kind_id, piece["rarity"]),
			SP811.number(measured, int(kind(kind_id)["decimals"]) + (0 if kind_id == NOISEMAKER else 1)), str(kind(kind_id)["unit"])]
	var text: String = line("verdict_lives") % parts_of
	if not lives_up:
		var miss: float = solved["miss"]
		text = line("verdict_misses") % (parts_of + [SP811.number(miss, 2 if miss < 10.0 else 0)])
	return { "lives_up": lives_up, "stamp": stamp, "measured": measured, "miss": solved["miss"], "text": text }


## The sentence for the verdict on gadget `curio` ("" when it is no gadget's id).
static func verdict_text(world_seed: int, curio: String) -> String:
	return str(verdict(world_seed, curio).get("text", ""))


## The Brag Shelf in order, oldest first: the box() of each tested gadget, with its verdict()'s
## "lives_up", "stamp", "miss" and "text".
static func shelf(curios: Dictionary, world_seed: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for curio: String in curios.get(SHELF, []):
		var row: Dictionary = box(world_seed, curio)
		var said: Dictionary = verdict(world_seed, curio)
		for key: String in ["lives_up", "stamp", "miss", "text"]:
			row[key] = said[key]
		out.append(row)
	return out


## Every Boast the farm has earned (`boasts` is GameState.boasts). Boasts buy nothing.
static func boasts_total(boasts: Dictionary) -> int:
	return int(boasts.get("total", 0))


## How many Boasts the farm may still earn on `day`.
static func boasts_left(boasts: Dictionary, day: int) -> int:
	var today: int = int(boasts.get("today", 0)) if int(boasts.get("day", -1)) == day else 0
	return maxi(boasts_per_day() - today, 0)


## Asks the host to dig find `find` out of the pile of `layout_day` for this player: "" or why not.
## Await it.
static func ask_take(find: String, layout_day: int) -> Variant:
	return await FarmCommands.request(&"take_hullabaloo_find", [find, layout_day])


## Asks the host to judge `answer` for gadget `curio` with test `test_id`. Await it: the Dictionary
## GameState.test_curio describes.
static func ask_test(curio: String, test_id: String, answer: float, day: int) -> Variant:
	return await FarmCommands.request(&"test_curio", [curio, "%s@%d" % [test_id, day], answer])


# --- The farm's rows ------------------------------------------------------------

## `curios` with gadget `curio` in `player_id`'s hands, untested.
static func with_carried(curios: Dictionary, curio: String, player_id: String) -> Dictionary:
	var out: Dictionary = _rows(curios)
	out[UNTESTED].append({ "id": curio, "holder": player_id })
	return out


## Untested gadget `curio` goes on the shelf: [the new `curios`, the id of the gadget that went
## back on the mountain to make room, or ""]. That is the oldest that does not live up to its
## claim, or the oldest of all when every one does.
static func with_shelved(curios: Dictionary, world_seed: int, curio: String) -> Array:
	var out: Dictionary = _rows(curios)
	out[UNTESTED] = (out[UNTESTED] as Array).filter(func(row: Dictionary) -> bool: return row["id"] != curio)
	var on_shelf: Array = out[SHELF]
	var back: String = ""
	while on_shelf.size() >= maxi(shelf_size(), 1):  # more than one only when the shelf got smaller since
		back = on_shelf[0]
		for old: String in on_shelf:
			if not bool(verdict(world_seed, old)["lives_up"]):
				back = old
				break
		on_shelf.erase(back)
	on_shelf.append(curio)
	return [out, back]


static func _rows(curios: Dictionary) -> Dictionary:
	return {
		UNTESTED: (curios.get(UNTESTED, []) as Array).duplicate(true),
		SHELF: (curios.get(SHELF, []) as Array).duplicate(),
	}


## `boasts` after one more is earned on `day`, or unchanged when the day's are all earned.
static func with_boast(boasts: Dictionary, day: int) -> Dictionary:
	var left: int = boasts_left(boasts, day)
	if left <= 0:
		return boasts.duplicate()
	var next: Dictionary = boasts.duplicate()
	next.merge({ "total": boasts_total(boasts) + 1, "day": day, "today": boasts_per_day() - left + 1 }, true)
	return next


# --- Saves ----------------------------------------------------------------------

## Why a saved `hullabaloo_finds_taken` cannot load, or "". Past days drop on load.
static func taken_problem(taken: Variant) -> String:
	if not taken is Dictionary:
		return "must be a dictionary."
	var dict: Dictionary = taken
	if dict.is_empty():
		return ""
	var day: Variant = dict.get("day")
	var ids: Variant = dict.get("ids")
	if dict.size() != 2 or not day is int or day < 0 or not ids is Array:
		return "is not a day and its taken finds."
	var seen: Array = []
	for id: Variant in ids:
		if not id is String or find_index(id, MAX_FINDS) < 0 or id in seen:
			return "holds a find id that is not valid or is repeated."
		seen.append(id)
	return ""


## Why a saved `curios` cannot load, or "".
static func curios_problem(curios: Variant) -> String:
	if not curios is Dictionary:
		return "must be a dictionary."
	var dict: Dictionary = curios
	if dict.is_empty():
		return ""
	var waiting: Variant = dict.get(UNTESTED)
	var on_shelf: Variant = dict.get(SHELF)
	if dict.size() != 2 or not waiting is Array or not on_shelf is Array:
		return "is not the untested gadgets and the shelf."
	if (waiting as Array).size() > MAX_UNTESTED or (on_shelf as Array).size() > MAX_SHELF:
		return "holds too many gadgets."
	var seen: Array = []
	for row: Variant in waiting:
		if not row is Dictionary or (row as Dictionary).size() != 2:
			return "holds an untested gadget that is not an id and its holder."
		var id: Variant = row.get("id")
		var holder: Variant = row.get("holder")
		if not id is String or curio_parts(id).is_empty() or id in seen:
			return "holds a gadget id that is not valid or is repeated."
		if not holder is String or holder == "" or (holder as String).length() > CoopSession.MAX_TEXT:
			return "holds a gadget nobody carries."
		seen.append(id)
	for id: Variant in on_shelf:
		if not id is String or curio_parts(id).is_empty() or id in seen:
			return "holds a gadget id that is not valid or is repeated."
		seen.append(id)
	return ""


## A clock can move behind the saved featured day. Treat it as today's, as the book does its doors.
static func mend(farm: Node) -> void:
	if FarmCommands.guest:
		return
	if farm.boasts.get("featured_day", -1) > GameClock.get_day_index():
		farm.boasts.featured_day = GameClock.get_day_index()
		farm.curios_changed.emit()


## Why a saved `boasts` cannot load, or "".
static func boasts_problem(boasts: Variant) -> String:
	if not boasts is Dictionary:
		return "must be a dictionary."
	var dict: Dictionary = boasts
	if dict.is_empty():
		return ""
	var total: Variant = dict.get("total")
	var day: Variant = dict.get("day")
	var today: Variant = dict.get("today")
	var featured_day: bool = dict.has("featured_day")
	if featured_day and (not dict.featured_day is int or dict.featured_day < 0):
		return "has a bad featured day."
	if dict.size() != 3 + int(featured_day) or not total is int or not day is int or not today is int:
		return "is not a total, a day and that day's count."
	if total < 0 or day < 0 or today < 0 or today > total:
		return "holds a count that cannot be."
	return ""
