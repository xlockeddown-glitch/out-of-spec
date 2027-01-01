class_name PuckerCase
extends RefCounted
## Pucker Lake's state, its stage rules (slice 481) and its quests (slices 483 to 487).
## One saved dictionary on the farm, `pucker_state`: { mark, day } and, only while they are
## needed, `flows` and `sours` (streams measured so far), `weighed`, `drops`, `guess`, `probes`
## (drains measured so far), `fan_off`, `most` and `miss` (the last wrong answer). `refuge`, the fish's
## home, is kept for good once it is chosen.
## Host-run. data/pucker.json has the raw readings; every other number is worked out here.

const TABLE: StringName = &"pucker"
const NPC: String = "odile"
## The foot of the lifeguard's chair Odile sits in: where a visitor stands to talk to her.
const ODILE_AT := Vector2(92.5, -80.3)
const TALK_M: float = 3.0
const STREAM_M: float = 3.0
const PAN_M: float = 4.0
const DRUM_M: float = 4.0
## From a drain's pipe, and from the middle of the headwall's doorway.
const PIPE_M: float = 2.6
const DOOR_M: float = 2.0
const SOUND_M: float = 3.0
const SOUND_DEG: float = 20.0
const SOUND_OUT_M: float = 0.6
## The pan is solid once it stands: nobody may be this near its middle when it is set down.
const PAN_CLEAR_M: float = 2.0
const MAX_DAY: int = 1000000
const WRONG_HOURS: float = 1.0

## The mark order, never renamed.
const ORDER: Array[String] = [
	"none", "met", "fished", "set", "q1",
	"flows", "sours", "culprit", "q2",
	"basket", "why", "drum", "q3",
	"line", "drops", "volume", "q4",
	"titrated", "dosed", "refuge", "q5",
	"log", "drains", "door", "q6",
	"jars", "poured", "clear", "stocked", "q7",
]
const QUEST_MARKS: Array[String] = ["q1", "q2", "q3", "q4", "q5", "q6", "q7"]

const QUEST_UP: String = "pucker_up"
const QUEST_TEN: String = "ten_times_sourer"
const QUEST_STONE: String = "the_stone_that_quit"
const QUEST_LAKE: String = "how_much_lake"
const QUEST_DROP: String = "one_drop_at_a_time"
const QUEST_FAN: String = "fan_nine"
const QUEST_OPENING: String = "opening_day"
const QUESTS: Array[String] = [QUEST_UP, QUEST_TEN, QUEST_STONE, QUEST_LAKE, QUEST_DROP, QUEST_FAN, QUEST_OPENING]

const STREAMS: Array[String] = ["rust", "middling", "clean"]
const SQUARES: Array[String] = ["a", "b", "c", "d", "e"]
const WHY_CHOICES: Array[String] = ["stone", "scale", "soaked", "coat"]
const BOTTLES: Array[String] = ["3", "7", "10"]
## Where the weird fish can live for good: Pickle Cove or The Drip.
const REFUGES: Array[String] = ["cove", "drip"]
const GUESSES: Array[String] = ["half", "less", "more"]
## The three old drains in the headwall, by their numbers.
const DRAINS: Array[String] = ["4", "7", "9"]
const JARS: Array[String] = ["a", "b", "c", "d"]
## The bottles that set the meter right: the lake is between them and both are fresh.
const RIGHT_BOTTLES: String = "3+7"
## Each job from the chair or the shore: the marks it is done at and the quest it belongs to.
const JOBS: Dictionary[String, Array] = {
	"bottles": [["fished"], QUEST_UP],
	"lake_ph": [["set"], QUEST_UP],
	"flow": [["q1"], QUEST_TEN],
	"ph": [["flows"], QUEST_TEN],
	"culprit": [["sours"], QUEST_TEN],
	"pan": [["culprit"], QUEST_TEN],
	"weigh": [["q2", "drum"], QUEST_STONE],
	"why": [["basket"], QUEST_STONE],
	"drum": [["why"], QUEST_STONE],
	"wait": [["q2", "drum"], QUEST_STONE],
	"line": [["q3"], QUEST_LAKE],
	"drop": [["line"], QUEST_LAKE],
	"volume": [["drops"], QUEST_LAKE],
	"titrate": [["q4"], QUEST_DROP],
	"dose": [["titrated"], QUEST_DROP],
	"refuge": [["dosed", "refuge"], QUEST_DROP],
	"guess": [["refuge"], QUEST_DROP],
	"pour": [["refuge"], QUEST_DROP],
	"log": [["q5"], QUEST_FAN],
	"probe": [["log"], QUEST_FAN],
	"door": [["drains"], QUEST_FAN],
	"fan": [["door"], QUEST_FAN],
	"gate": [["door"], QUEST_FAN],
	"jar": [["q6"], QUEST_OPENING],
	"pour_most": [["jars"], QUEST_OPENING],
	"retitrate": [["jars"], QUEST_OPENING],
	"top_up": [["poured"], QUEST_OPENING],
	"stock": [["clear"], QUEST_OPENING],
	"open": [["stocked"], QUEST_OPENING],
}
const SHORE_JOBS: Array[String] = ["flow", "ph", "pan", "weigh", "drum", "line", "drop", "pour", "probe", "fan", "gate", "pour_most", "stock"]
## A wrong choice of bottles, by its miss.
const MISS_BOTTLES: Dictionary[String, String] = {
	"none": "", "only_3": "3", "only_7": "7", "only_10": "10", "7_10": "7+10", "3_10": "3+10",
}
## The four ways the lake can be read on the second page, in the order shown.
const LAKE_CHOICES: Array[String] = ["", "7", "7+10", RIGHT_BOTTLES]
## Which misses each mark can hold.
const MISSES: Dictionary[String, Array] = {
	"fished": ["none", "only_3", "only_7", "only_10", "7_10", "3_10"],
	"set": ["none", "only_7", "7_10"],
	"sours": ["clean", "middling", "rust_2", "rust_1_8", "rust_20"],
	"basket": ["stone", "scale", "soaked"],
	"drops": ["275", "704", "85"],
	"q4": [],
	"titrated": ["loose", "sack", "two", "added", "averaged"],
	"dosed": [],
	"refuge": [],
	"q5": ["first", "second"],
	"drains": ["four", "seven"],
	"q6": ["jar_a", "jar_c", "jar_d"],
	"jars": [],
	"poured": ["sum", "whole"],
}
## Which mark holds a list of items done so far, and which ids it may hold.
const LISTS: Dictionary[String, Array] = {
	"flows": ["q1", STREAMS],
	"sours": ["flows", STREAMS],
	"drops": ["line", SQUARES],
	"probes": ["log", DRAINS],
}
const BENCH_TALK: Dictionary[String, String] = {
	"fished": "talk_meter",
	"set": "talk_meter",
	"sours": "talk_streams",
	"basket": "talk_stone",
	"drops": "talk_lake",
	"q4": "talk_jar",
	"titrated": "talk_dose",
	"dosed": "talk_refuge",
	"refuge": "talk_guess",
	"q5": "talk_log",
	"drains": "talk_drains",
	"q6": "talk_jars",
	"jars": "talk_again",
	"poured": "talk_top_up",
}


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func clean() -> Dictionary:
	return {"mark": "none", "day": 0}


## How many of q1..q7 have been reached (0..7).
static func stage(state: Dictionary) -> int:
	var mark: String = str(state.get("mark", "none"))
	var idx: int = ORDER.find(mark)
	if idx < 0:
		return 0
	var count: int = 0
	for q: String in QUEST_MARKS:
		if idx >= ORDER.find(q):
			count += 1
	return count


static func stage_row(stage_idx: int) -> Dictionary:
	var stages: Variant = DataManager.get_value(TABLE, "stages", [])
	if stages is Array and stage_idx >= 0 and stage_idx < (stages as Array).size():
		var row: Variant = (stages as Array)[stage_idx]
		if row is Dictionary:
			return row
	return {}


## Odile's line for the current stage, shown first when talking to her.
static func now_line(farm: Node) -> String:
	var job: String = job_line(farm)
	if job != "":
		return job
	var row: Dictionary = stage_row(stage(farm.pucker_state))
	if refuge_of(farm.pucker_state) == "drip" and row.has("odile_line_drip"):
		return str(row["odile_line_drip"])
	return str(row.get("odile_line", ""))


## Only what she needs done next; "" while she just says how the lake is.
static func job_line(farm: Node) -> String:
	var mark: String = str(farm.pucker_state.get("mark", "none"))
	if mark == "door" and not fan_on(farm.pucker_state):
		return line("now_gate")
	if mark == "jars" and farm.pucker_state.has("most"):
		return line("now_again")
	if mark in ["log", "door", "jars", "clear", "stocked"]:
		return line("now_" + mark)
	return ""


## Where the fish's home is: "" before there is one. A save with no choice in it has the cove.
static func refuge_of(state: Dictionary) -> String:
	if ORDER.find(str(state.get("mark", "none"))) < ORDER.find("refuge"):
		return ""
	return str(state.get("refuge", "cove"))


# --- Where the jobs are done ----------------------------------------------------

## The middle of a stream's groove, back from the shore.
static func stream_at(id: String) -> Vector2:
	match id:
		"rust":
			return PuckerLake.GROOVES[0][2]
		"middling":
			return PuckerLake.GROOVES[2][2]
		"clean":
			return PuckerLake.GROOVES[1][2]
	return Vector2.INF


## The closest point of a stream to `at`, from its mouth at the lake up to its middle.
## The bucket and the meter can go in anywhere along there.
static func bank_at(id: String, at: Vector2) -> Vector2:
	var groove: Array = PuckerLake.GROOVES[["rust", "clean", "middling"].find(id)]
	var low: Vector2 = Geometry2D.get_closest_point_to_segment(at, groove[0], groove[1])
	var high: Vector2 = Geometry2D.get_closest_point_to_segment(at, groove[1], groove[2])
	return low if at.distance_to(low) < at.distance_to(high) else high


static func quest_open(farm: Node, id: String) -> bool:
	return farm.quest_state.has(id)


static func _quest_at(mark: String) -> String:
	for job: String in JOBS:
		if mark in JOBS[job][0]:
			return JOBS[job][1]
	return ""


## The sounding place on the shore: 20 degrees round the lake, 0.6 m outside the rim.
static func sound_at() -> Vector2:
	var way: Vector2 = Vector2.from_angle(deg_to_rad(SOUND_DEG))
	return PuckerLake.CENTER + PuckerLake.RADII * way + (way / PuckerLake.RADII).normalized() * SOUND_OUT_M


## Middle of a sounding square in the north-east quarter.
static func square_at(id: String) -> Vector2:
	var off: Array = (DataManager.get_value(TABLE, "squares", {}) as Dictionary)[id]
	return PuckerLake.CENTER + Vector2(float(off[0]), -float(off[1]))


## Features shown on the lake at `state`: the stage row's list, plus what comes between stages.
static func features(state: Dictionary) -> Array:
	var out: Array = (stage_row(stage(state)).get("features", []) as Array).duplicate()
	var idx: int = ORDER.find(str(state.get("mark", "none")))
	if idx >= ORDER.find("q2") and idx <= ORDER.find("why") and not "basket" in out:
		out.append("basket")
	if idx >= ORDER.find("drum") and not "drum" in out:
		out.append("drum")
	if idx >= ORDER.find("line") and not "raft" in out:
		out.append("raft")
	if idx >= ORDER.find("door") and not "fan" in out:
		out.append("fan")
	var home: String = refuge_of(state)
	if home == "drip":
		out.erase("refuge")
		out.append("refuge_drip")
	elif home == "cove" and not "refuge" in out:
		out.append("refuge")
	return out


## Whether Fan 9 is blowing: what is seen of it and heard of it both follow this.
static func fan_on(state: Dictionary) -> bool:
	var mark: String = str(state.get("mark", "none"))
	if ORDER.find(mark) < ORDER.find("door"):
		return true
	return mark == "door" and not state.get("fan_off", false)


## Whether `miss` costs an hour on the clock.
static func miss_costs_time(miss: String) -> bool:
	return miss != "scale"


## Whether Odile's "Go home" button is shown now.
static func wait_open(farm: Node) -> bool:
	if not quest_open(farm, QUEST_STONE):
		return false
	var state: Dictionary = farm.pucker_state
	var mark: String = str(state.get("mark", "none"))
	var today: int = GameClock.get_day_index()
	if mark == "q2":
		return state.has("weighed") and today <= int(state["weighed"])
	if mark == "drum":
		return today <= int(state.get("day", 0))
	return false


## What E does for a player on foot at `at`: { job, value, at, verb }, or {}.
static func use_at(farm: Node, at: Vector2) -> Dictionary:
	var state: Dictionary = farm.pucker_state
	var mark: String = str(state.get("mark", "none"))
	var quest: String = _quest_at(mark)
	if quest == "" or not quest_open(farm, quest):
		return {}
	if mark in JOBS["pan"][0]:
		return {"job": "pan", "value": "", "at": PuckerLook.PAN_AT, "verb": line("verb_pan")} if at.distance_to(PuckerLook.PAN_AT) <= PAN_M else {}
	if mark == "q2":
		if state.has("weighed") and GameClock.get_day_index() <= int(state["weighed"]):
			return {}
		return {"job": "weigh", "value": "", "at": PuckerLook.DRUM_AT, "verb": line("verb_weigh_basket")} if at.distance_to(PuckerLook.DRUM_AT) <= DRUM_M else {}
	if mark in JOBS["drum"][0]:
		return {"job": "drum", "value": "", "at": PuckerLook.DRUM_AT, "verb": line("verb_drum")} if at.distance_to(PuckerLook.DRUM_AT) <= DRUM_M else {}
	if mark == "drum":
		if GameClock.get_day_index() <= int(state.get("day", 0)):
			return {}
		return {"job": "weigh", "value": "", "at": PuckerLook.DRUM_AT, "verb": line("verb_weigh_drum")} if at.distance_to(PuckerLook.DRUM_AT) <= DRUM_M else {}
	if mark in JOBS["line"][0]:
		return {"job": "line", "value": "", "at": sound_at(), "verb": line("verb_line")} if at.distance_to(sound_at()) <= SOUND_M else {}
	if mark in JOBS["drop"][0]:
		if at.distance_to(sound_at()) > SOUND_M:
			return {}
		var done: Array = state.get("drops", [])
		for id: String in SQUARES:
			if not id in done:
				return {"job": "drop", "value": id, "at": sound_at(), "verb": line("verb_drop").format({"square": id.to_upper()})}
		return {}
	if mark == "refuge":
		return {"job": "pour", "value": "", "at": sound_at(), "verb": line("verb_pour")} if state.has("guess") and at.distance_to(sound_at()) <= SOUND_M else {}
	if mark == "clear" or (mark == "jars" and not state.has("most")):
		var trip: String = "stock" if mark == "clear" else "pour_most"
		return {"job": trip, "value": "", "at": sound_at(), "verb": line("verb_" + trip)} if at.distance_to(sound_at()) <= SOUND_M else {}
	if mark == "log":
		var pipe: String = ""
		var nearest: float = PIPE_M
		for id: String in DRAINS:
			var away: float = at.distance_to(PuckerLook.pipe_at(id))
			if not id in state.get("probes", []) and away <= nearest:
				pipe = id
				nearest = away
		if pipe == "":
			return {}
		return {"job": "probe", "value": pipe, "at": PuckerLook.pipe_at(pipe), "verb": line("verb_probe").format({"drain": line("drain_" + pipe)})}
	if mark == "door":
		if at.distance_to(PuckerLook.doorway_at()) > DOOR_M:
			return {}
		var next: String = "gate" if state.has("fan_off") else "fan"
		return {"job": next, "value": "", "at": PuckerLook.doorway_at(), "verb": line("verb_" + next)}
	for job: String in ["flow", "ph"]:
		if not mark in JOBS[job][0]:
			continue
		for id: String in STREAMS:
			if not id in _list(state, job) and at.distance_to(bank_at(id, at)) <= STREAM_M:
				return {"job": job, "value": id, "at": bank_at(id, at), "verb": line("verb_" + job)}
	return {}


# --- The meter and the streams --------------------------------------------------

static func _meter() -> Dictionary:
	return DataManager.get_value(TABLE, "meter", {})


static func _bottle(id: String) -> Dictionary:
	return _meter()["bottles"][id]


static func _stream(id: String) -> Dictionary:
	return (DataManager.get_value(TABLE, "streams", {}) as Dictionary)[id]


## The pH for a raw `reading` with the meter set by `bottles` ("" for none, "7", "3+7").
static func ph_of(reading: float, bottles: String) -> float:
	var used: PackedStringArray = bottles.split("+", false)
	if used.is_empty():
		return reading
	var a: Dictionary = _bottle(used[0])
	if used.size() == 1:
		return reading - (float(a["reads"]) - float(a["label"]))
	var b: Dictionary = _bottle(used[1])
	var slope: float = (float(b["reads"]) - float(a["reads"])) / (float(b["label"]) - float(a["label"]))
	return (reading - float(a["reads"])) / slope + float(a["label"])


## The lake's pH read that way, as the job's value and as shown.
static func lake_value(bottles: String) -> String:
	return "%.2f" % ph_of(float(_meter()["lake"]), bottles)


## Liters a minute from the bucket and the stopwatch.
static func flow_of(id: String) -> float:
	return float(DataManager.get_value(TABLE, "bucket_l", 0.0)) / float(_stream(id)["bucket_min"])


## Acid carried by a stream, for comparing only: flow x 10^-pH.
static func acid_of(id: String) -> float:
	return flow_of(id) * pow(10.0, -float(_stream(id)["ph"]))


## The streams, most acid first.
static func by_acid() -> Array[String]:
	var out: Array[String] = STREAMS.duplicate()
	out.sort_custom(func(a: String, b: String) -> bool: return acid_of(a) > acid_of(b))
	return out


## How many times as much acid the worst stream carries as the next.
static func acid_ratio() -> float:
	var worst: Array[String] = by_acid()
	return acid_of(worst[0]) / acid_of(worst[1])


static func times_choices() -> Array[String]:
	var out: Array[String] = []
	out.assign(DataManager.get_value(TABLE, "times", []))
	return out


## A number with no more decimals than it needs: 5, 2.5.
static func _short(value: float) -> String:
	return SP811.number(value, 0 if is_equal_approx(value, roundf(value)) else 1)


static func _label(id: String) -> String:
	return SP811.number(float(_bottle(id)["label"]), 2)


static func _stream_words(id: String) -> Dictionary:
	var row: Dictionary = _stream(id)
	return {
		"name": row["name"], "l": _short(float(DataManager.get_value(TABLE, "bucket_l", 0.0))),
		"min": _short(float(row["bucket_min"])), "flow": SP811.number(flow_of(id), 1), "ph": SP811.number(float(row["ph"]), 1),
	}


## What the phone says once a stream or shore job is measured.
static func reading_line(job: String, id: String) -> String:
	match job:
		"flow", "ph":
			return line("say_" + job).format(_stream_words(id))
		"weigh_in", "weigh_out", "weigh_drum":
			return line("say_" + job).format(_done_words())
		"line":
			return line("say_line").format(_stick_words())
		"drop":
			return line("say_drop").format({"square": id.to_upper(), "depth": SP811.number(raw_drop(id), 1)})
		"probe":
			return line("say_probe").format(_drain_row(id))
	return ""


static func _stick_words() -> Dictionary:
	var stick: Array = DataManager.get_value(TABLE, "stick_m", [1.0, 2.0])
	var short_m: float = line_short_m()
	return {
		"s1": SP811.number(float(stick[0]), 2), "r1": SP811.number(float(stick[0]) - short_m, 2),
		"s2": SP811.number(float(stick[1]), 2), "r2": SP811.number(float(stick[1]) - short_m, 2),
	}


static func expected_kg() -> float:
	var acid_mmol_l: float = float(DataManager.get_value(TABLE, "acid_mmol_l", 0.0))
	var molar_g: float = float(DataManager.get_value(TABLE, "limestone_g_mol", 0.0))
	var mol_acid: float = acid_mmol_l * flow_of("rust") * 1440.0 / 1000.0
	return (mol_acid * 0.5) * molar_g / 1000.0


static func drum_pct() -> int:
	var used: float = float(DataManager.get_value(TABLE, "drum_in_kg", 0.0)) - float(DataManager.get_value(TABLE, "drum_out_kg", 0.0))
	return roundi(used / expected_kg() * 100.0)


static func raw_drop(id: String) -> float:
	return float((DataManager.get_value(TABLE, "drop_raw", {}) as Dictionary)[id])


static func line_short_m() -> float:
	return float(DataManager.get_value(TABLE, "line_short_m", 0.0))


static func square_area() -> float:
	var side: float = float(DataManager.get_value(TABLE, "square_m", 0.0))
	return side * side


static func quarter_sum_m() -> float:
	var total: float = 0.0
	var short_m: float = line_short_m()
	for id: String in SQUARES:
		total += raw_drop(id) + short_m
	return total


static func raw_sum_m() -> float:
	var total: float = 0.0
	for id: String in SQUARES:
		total += raw_drop(id)
	return total


static func max_depth_m() -> float:
	var best: float = 0.0
	var short_m: float = line_short_m()
	for id: String in SQUARES:
		best = maxf(best, raw_drop(id) + short_m)
	return best


static func lake_volume_m3() -> float:
	return quarter_sum_m() * 4.0 * square_area()


static func volume_choices() -> Array[String]:
	var area: float = square_area()
	return [
		str(roundi(quarter_sum_m() * area)),
		str(roundi(raw_sum_m() * 4.0 * area)),
		str(roundi(lake_volume_m3())),
		str(roundi(20.0 * area * max_depth_m())),
	]


static func volume_label() -> String:
	return "%s m³" % SP811.integer(roundi(lake_volume_m3()))


# --- The jar and the dose -------------------------------------------------------

static func _raw(key: String) -> float:
	return float(DataManager.get_value(TABLE, key, 0.0))


## [mL of base, pH] points of the jar, as measured.
static func _curve() -> Array:
	return DataManager.get_value(TABLE, "jar_curve", [])


## The jar's pH after `ml` of base: a straight line between the measured points.
static func jar_ph(ml: float, curve: Array = []) -> float:
	if curve.is_empty():
		curve = _curve()
	for i: int in range(1, curve.size()):
		var low: Array = curve[i - 1]
		var high: Array = curve[i]
		if ml <= float(high[0]):
			return lerpf(float(low[1]), float(high[1]), clampf(inverse_lerp(float(low[0]), float(high[0]), ml), 0.0, 1.0))
	return float(curve[-1][1])


## The base it takes to bring the jar to neutral.
static func dose_ml(curve: Array = []) -> float:
	return _ml_at_ph(_raw("end_ph"), curve)


static func _ml_at_ph(end: float, curve: Array = []) -> float:
	if curve.is_empty():
		curve = _curve()
	for i: int in range(1, curve.size()):
		var low: Array = curve[i - 1]
		var high: Array = curve[i]
		if end <= float(high[1]):
			return lerpf(float(low[0]), float(high[0]), inverse_lerp(float(low[1]), float(high[1]), end))
	return float(curve[-1][0])


## All the acid in the lake's water, hidden and loose, from the jar.
static func jar_acid_mmol_l(curve: Array = []) -> float:
	return dose_ml(curve) * _raw("base_mol_l") / _raw("jar_ml") * 1000.0


static func _stone_kg(acid_mmol_l: float, acid_per_stone: float) -> float:
	return acid_mmol_l * lake_volume_m3() / acid_per_stone * _raw("limestone_g_mol") / 1000.0


## Sack powder for the whole lake.
static func dose_kg() -> float:
	return _stone_kg(jar_acid_mmol_l(), _raw("acid_per_stone")) / _raw("sack_pure")


## The five answers, small to large: only the loose acid, the sack taken as pure, the right one,
## the tube's start forgotten, and one acid for each limestone.
static func dose_choices() -> Array[String]:
	var two: float = _raw("acid_per_stone")
	var loose: float = pow(10.0, -jar_ph(0.0)) * 1000.0
	var kgs: Array[float] = [
		_stone_kg(loose, two) / _raw("sack_pure"),
		_stone_kg(jar_acid_mmol_l(), two),
		dose_kg(),
		dose_kg() * (dose_ml() + _raw("tube_start_ml")) / dose_ml(),
		_stone_kg(jar_acid_mmol_l(), 1.0) / _raw("sack_pure"),
	]
	var out: Array[String] = []
	for kg: float in kgs:
		out.append("%.1f" % kg)
	return out


## The three doubts in percent: the lake's volume, the acid per liter and the sack's purity.
static func _doubts() -> Array[float]:
	return [_raw("doubt_volume_pct"), _raw("doubt_acid_pct"), _raw("doubt_purity_pct")]


## How sure, all together: squared, added, rooted.
static func doubt_pct() -> float:
	var total: float = 0.0
	for pct: float in _doubts():
		total += pct * pct
	return sqrt(total)


## Added up, the right way, and averaged, as the job's values.
static func doubt_choices() -> Array[String]:
	var sum: float = 0.0
	for pct: float in _doubts():
		sum += pct
	var out: Array[String] = []
	for pct: float in [sum, doubt_pct(), sum / _doubts().size()]:
		var one: float = snappedf(pct, 0.1)
		out.append("%d" % roundi(one) if is_equal_approx(one, roundf(one)) else "%.1f" % one)
	return out


# --- Fan 9 -----------------------------------------------------------------------

static func _nine() -> Dictionary:
	return DataManager.get_value(TABLE, "fan_nine", {})


## How many days a full hopper lasts at `kg` of stone a day.
static func hopper_days(kg: float) -> float:
	return float(_nine()["hopper_kg"]) / kg


static func log_kg() -> Array:
	return _nine()["log_kg"]


## The log job's values, one for each line of the stone log, oldest first.
static func log_choices() -> Array[String]:
	var out: Array[String] = []
	for kg: float in log_kg():
		out.append(str(roundi(hopper_days(kg))))
	return out


## Stone a day once the pyrite is drowned.
static func drowned_kg() -> float:
	return float(log_kg()[-1]) / float(_nine()["slower"])


static func _drain(id: String) -> Dictionary:
	return (_nine()["drains"] as Dictionary)[id]


static func _drain_row(id: String) -> Dictionary:
	var raw: Dictionary = _drain(id)
	var name: String = line("drains_row").format({"drain": line("drain_" + id)})
	var temp: String = line("drains_temp").format({"c": SP811.integer(int(raw["c"]))})
	return _row(name, "%s mV" % SP811.integer(int(raw["mv"])), temp)


## A drain's pH, with the meter's slope at that drain's own temperature.
static func drain_ph(id: String) -> float:
	var slope: float = float(_nine()["slope_mv_k"]) * (float(_drain(id)["c"]) + float(_nine()["kelvin"]))
	return float(_nine()["neutral_ph"]) - float(_drain(id)["mv"]) / slope


static func sourest_drain() -> String:
	var out: String = DRAINS[0]
	for id: String in DRAINS:
		if drain_ph(id) < drain_ph(out):
			out = id
	return out


# --- Opening Day -----------------------------------------------------------------

static func _opening() -> Dictionary:
	return DataManager.get_value(TABLE, "opening_day", {})


static func _safe_jar(id: String) -> bool:
	return float(_opening().jars[id].aluminum_mg_l) < float(_opening().limit_mg_l)


static func _lime_kg(acid_mmol_l: float) -> float:
	var raw: Dictionary = _opening()
	return acid_mmol_l * lake_volume_m3() / float(raw.acid_per_lime) * float(raw.lime_g_mol) / 1000.0 / float(raw.sack_pure)


static func full_kg() -> float:
	return _lime_kg(float(_opening().jars.b.lime_mmol_l))


static func most_kg() -> float:
	return full_kg() * float(_opening().first_share)


static func top_up_kg() -> float:
	return _lime_kg(jar_acid_mmol_l(_opening().jar_curve))


## Subtract the two weights as read on the scale for the first card.
static func top_up_choices() -> Array[String]:
	var left: float = snappedf(full_kg(), 0.1) - snappedf(most_kg(), 0.1)
	return ["%.1f" % left, "%.1f" % top_up_kg(), "%.1f" % full_kg()]


static func _done_words() -> Dictionary:
	var years: int = roundi(SticksCase.num("YEARS"))
	var days: Array[String] = log_choices()
	return {
		"acid": SP811.number(float(_opening().jars.b.lime_mmol_l), 2),
		"volume": SP811.number(lake_volume_m3(), 1),
		"mol": SP811.integer(roundi(float(_opening().jars.b.lime_mmol_l) * lake_volume_m3())),
		"full": SP811.number(full_kg(), 1),
		"most": SP811.number(most_kg(), 1),
		"settled": SP811.number(float(_opening().settled_ph), 1),
		"days_first": SP811.integer(int(days[0])),
		"days_now": SP811.integer(int(days[-1])),
		"nine_ph": SP811.number(drain_ph("9"), 1),
		"seven_ph": SP811.number(drain_ph("7"), 1),
		"years": SP811.integer(years),
		"initials": SP811.integer(years * int(_nine()["days_a_year"])),
		"oxygen": SP811.integer(int(_nine()["oxygen_times"])),
		"low_kg": SP811.number(drowned_kg(), 2),
		"days_low": SP811.integer(roundi(hopper_days(drowned_kg()))),
		"kg": SP811.number(dose_kg(), 1),
		"half_kg": SP811.number(dose_kg() * 0.5, 1),
		"spread": SP811.number(dose_kg() * doubt_pct() * _raw("safety") / 100.0, 1),
		"start": SP811.number(_raw("tube_start_ml"), 2),
		"half_ph": SP811.number(jar_ph(dose_ml() * 0.5), 1),
		"end": SP811.integer(roundi(_raw("end_ph"))),
		"pure": SP811.integer(roundi(_raw("sack_pure") * 100.0)),
		"in_kg": SP811.number(float(DataManager.get_value(TABLE, "basket_in_kg", 0.0)), 2),
		"out_kg": SP811.number(float(DataManager.get_value(TABLE, "basket_out_kg", 0.0)), 2),
		"drum_in": SP811.number(float(DataManager.get_value(TABLE, "drum_in_kg", 0.0)), 2),
		"drum_out": SP811.number(float(DataManager.get_value(TABLE, "drum_out_kg", 0.0)), 2),
		"expected": SP811.number(expected_kg(), 2),
		"pct": SP811.integer(drum_pct()),
		"short": SP811.number(line_short_m(), 2),
		"vol": SP811.integer(roundi(lake_volume_m3())),
	}


static func bucket_minutes(id: String) -> float:
	return float(_stream(id)["bucket_min"])


static func stream_ph(id: String) -> float:
	return float(_stream(id)["ph"])


## The hint for a wrong answer; its numbers come from the rule.
static func hint(miss: String) -> String:
	if miss == "":
		return ""
	var with: String = MISS_BOTTLES.get(miss, "")
	var words: Dictionary = {}
	for id: String in BOTTLES:
		words["l" + id] = _label(id)
		words["r" + id] = SP811.number(ph_of(float(_bottle(id)["reads"]), with), 2)
	for id: String in STREAMS:
		words["p_" + id] = SP811.number(stream_ph(id), 1)
	words["s_in"] = SP811.number(float(DataManager.get_value(TABLE, "second_in_kg", 0.0)), 2)
	words["s_out"] = SP811.number(float(DataManager.get_value(TABLE, "second_out_kg", 0.0)), 2)
	words["check"] = SP811.number(float(DataManager.get_value(TABLE, "check_kg", 0.0)), 2)
	words["pure"] = SP811.integer(roundi(_raw("sack_pure") * 100.0))
	words["warmer"] = SP811.integer(roundi(float(_drain("7")["c"]) - float(_drain("9")["c"])))
	return line("hint_" + miss).format(words)


# --- The bench: what the screen shows --------------------------------------------

## "3.00 and the 7.00"
static func _with(bottles: String) -> String:
	var names: PackedStringArray = []
	for id: String in bottles.split("+", false):
		names.append(_label(id))
	return (" %s " % line("and")).join(names)


static func _bottle_rows(bottles: String, note: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in BOTTLES:
		out.append({
			"name": line("row_bottle").format({"label": _label(id)}), "note": note.call(id),
			"value": SP811.number(ph_of(float(_bottle(id)["reads"]), bottles), 2),
		})
	return out


## Whether the screen has anything to show: the quest whose page this is must be open.
static func bench_open(farm: Node) -> bool:
	var mark: String = str(farm.pucker_state.get("mark", "none"))
	if mark == "refuge" and farm.pucker_state.has("guess"):
		return false
	if mark == "jars" and not farm.pucker_state.has("most"):
		return false
	return mark in MISSES and quest_open(farm, _quest_at(mark))


## What opens it, in Odile's talk.
static func bench_words(state: Dictionary) -> String:
	return line(BENCH_TALK.get(str(state.get("mark", "")), "talk_meter"))


## The whole screen as plain data; `page` is "" when there is nothing to show.
## rows: { name, note, value }. after: { title, rows } or {}. jars: { label, thin 0..1, mark }.
## picks: { id, question, choices: [{ id, text, note }], least, most, join }: what is chosen in one is
## joined by `join`, and the picks by send.join, into the value of send.job.
## jar: { start, step, most, job, curve, send } on a page that drips base into the jar, else {}.
static func view(state: Dictionary) -> Dictionary:
	var mark: String = str(state.get("mark", "none"))
	var miss: String = str(state.get("miss", ""))
	var out: Dictionary = {
		"page": "", "title": "", "lead": "", "rows": [], "after": {}, "jars_title": "", "jars": [],
		"picks": [], "send": {}, "jar": {}, "hint": hint(miss),
	}
	match mark:
		"fished":
			_fished_page(out, miss)
		"set":
			_set_page(out)
		"sours":
			_sours_page(out)
		"basket":
			_basket_page(out)
		"drops":
			_drops_page(out)
		"q4":
			_jar_page(out)
		"titrated":
			_dose_page(out)
		"dosed":
			_home_page(out)
		"refuge":
			if state.has("guess"):
				return out
			_guess_page(out)
		"q5":
			_log_page(out)
		"drains":
			_drains_page(out)
		"q6":
			_four_jars_page(out)
		"jars":
			if not state.has("most"):
				return out
			_jar_page(out, true)
		"poured":
			_top_up_page(out)
		_:
			return out
	out["page"] = mark
	out["title"] = line(mark + "_title")
	return out


static func _fished_page(out: Dictionary, miss: String) -> void:
	var note: Callable = func(id: String) -> String: return str(_bottle(id)["note"])
	out["lead"] = line("fished_lead")
	out["rows"] = _bottle_rows("", note)
	out["rows"].append({"name": line("row_lake"), "note": line("row_lake_note"), "value": SP811.number(float(_meter()["lake"]), 2)})
	if miss != "":
		var with: String = MISS_BOTTLES[miss]
		out["after"] = {
			"title": line("fished_after").format({"with": line("row_bottle").to_lower().format({"label": _with(with)})}) if with != "" else line("fished_after_none"),
			"rows": _bottle_rows(with, func(_id: String) -> String: return ""),
		}
	var choices: Array[Dictionary] = []
	for id: String in BOTTLES:
		choices.append({"id": id, "text": _label(id), "note": str(_bottle(id)["note"])})
	out["picks"] = [{"id": "bottles", "question": line("fished_ask"), "choices": choices, "least": 0, "most": 2, "join": "+"}]
	out["send"] = {"job": "bottles", "text": line("fished_send"), "join": ""}


static func _set_page(out: Dictionary) -> void:
	var used: PackedStringArray = RIGHT_BOTTLES.split("+")
	out["lead"] = line("set_lead").format({"with": _with(RIGHT_BOTTLES)})
	out["rows"] = _bottle_rows(RIGHT_BOTTLES, func(id: String) -> String: return line("set_true" if id in used else "set_years"))
	var choices: Array[Dictionary] = []
	for with: String in LAKE_CHOICES:
		var how: String = ["read_none", "read_one", "read_two"][with.split("+", false).size()]
		choices.append({"id": lake_value(with), "text": SP811.number(ph_of(float(_meter()["lake"]), with), 2), "note": line(how).format({"with": _with(with)})})
	out["picks"] = [{"id": "lake_ph", "question": line("set_ask"), "choices": choices, "least": 1, "most": 1, "join": ""}]
	out["send"] = {"job": "lake_ph", "text": line("set_send"), "join": ""}


static func _sours_page(out: Dictionary) -> void:
	out["lead"] = line("sours_lead")
	var who: Array[Dictionary] = []
	for id: String in STREAMS:
		var words: Dictionary = _stream_words(id)
		out["rows"].append({"name": words["name"], "note": line("sours_row").format(words), "value": line("sours_value").format(words)})
		who.append({"id": id, "text": str(_stream(id)["short"]), "note": str(_stream(id)["from"])})
	var jars: Dictionary = DataManager.get_value(TABLE, "jars", {})
	out["jars_title"] = line("sours_jars")
	for i: int in int(jars["count"]):
		var ph: float = float(jars["first_ph"]) + i
		var mark: String = ""
		for id: String in STREAMS:
			if is_equal_approx(stream_ph(id), ph):
				mark = str(_stream(id)["short"])
		out["jars"].append({"label": SP811.number(ph, 1), "thin": float(i) / maxf(1.0, float(jars["count"]) - 1.0), "mark": mark})
	var times: Array[Dictionary] = []
	for n: String in times_choices():
		times.append({"id": n, "text": line("sours_times_choice").format({"n": _short(float(n))}), "note": ""})
	out["picks"] = [
		{"id": "stream", "question": line("sours_who"), "choices": who, "least": 1, "most": 1, "join": ""},
		{"id": "times", "question": line("sours_times"), "choices": times, "least": 1, "most": 1, "join": ""},
	]
	out["send"] = {"job": "culprit", "text": line("sours_send"), "join": ":"}


static func _basket_page(out: Dictionary) -> void:
	var words: Dictionary = _done_words()
	out["lead"] = line("basket_lead")
	out["rows"] = [
		{"name": line("basket_row_in"), "note": "", "value": "%s kg" % words["in_kg"]},
		{"name": line("basket_row_out"), "note": "", "value": "%s kg" % words["out_kg"]},
		{"name": line("basket_row_acid"), "note": "", "value": "%s kg" % words["expected"]},
	]
	var choices: Array[Dictionary] = []
	for id: String in WHY_CHOICES:
		choices.append({"id": id, "text": line("basket_choice_" + id), "note": ""})
	out["picks"] = [{"id": "why", "question": line("basket_ask"), "choices": choices, "least": 1, "most": 1, "join": ""}]
	out["send"] = {"job": "why", "text": line("basket_send"), "join": ""}


static func _drops_page(out: Dictionary) -> void:
	var side: float = float(DataManager.get_value(TABLE, "square_m", 0.0))
	var readings: PackedStringArray = []
	for id: String in SQUARES:
		readings.append("%s m" % SP811.number(raw_drop(id), 1))
	out["lead"] = line("drops_lead")
	out["rows"] = [
		{"name": line("drops_row_stick"), "note": "", "value": line("drops_row_stick_val").format(_stick_words())},
		{"name": line("drops_row_drops"), "note": "", "value": ", ".join(readings)},
		{"name": line("drops_row_square"), "note": "", "value": line("drops_row_square_val").format({"side": _short(side), "area": _short(square_area())})},
		{"name": line("drops_row_quarters"), "note": "", "value": line("drops_row_quarters_val")},
	]
	var choices: Array[Dictionary] = []
	for id: String in volume_choices():
		choices.append({"id": id, "text": "%s m³" % SP811.integer(int(id)), "note": ""})
	out["picks"] = [{"id": "volume", "question": line("drops_ask"), "choices": choices, "least": 1, "most": 1, "join": ""}]
	out["send"] = {"job": "volume", "text": line("drops_send"), "join": ""}


static func _row(name: String, value: String, note: String = "") -> Dictionary:
	return {"name": name, "note": note, "value": value}


static func _jar_rows() -> Array[Dictionary]:
	return [
		_row(line("row_jar"), line("row_jar_val").format({"ml": SP811.number(_raw("jar_ml"), 1)})),
		_row(line("row_base"), line("row_base_val").format({"mol": SP811.number(_raw("base_mol_l"), 4)})),
	]


static func _tube(again: bool) -> Dictionary:
	var curve: Array = _opening().jar_curve if again else _curve()
	return {
		"start": float(_opening().tube_start_ml) if again else _raw("tube_start_ml"),
		"step": _raw("tap_ml"), "most": float(curve[-1][0]), "curve": curve,
		"job": "retitrate" if again else "titrate", "send": line("jars_send" if again else "jar_end"),
	}


static func _jar_page(out: Dictionary, again: bool = false) -> void:
	var lead: String = line("jars_lead") + "\n" + line("jars_ask") if again else line("q4_lead")
	out["lead"] = lead.format(_done_words())
	out["rows"] = _jar_rows()
	out["jar"] = _tube(again)


static func _dose_page(out: Dictionary) -> void:
	out["lead"] = line("titrated_lead")
	var start: float = _raw("tube_start_ml")
	var rows: Array[Dictionary] = []
	for i: int in 3:  # The three jars: one tap short of neutral, on it, and one past.
		var to: float = start + dose_ml() + (i - 1) * _raw("tap_ml")
		rows.append(_row(line("row_tube").format({"n": SP811.integer(i + 1)}), line("row_tube_val").format({"from": SP811.number(start, 2), "to": SP811.number(to, 2)})))
	rows.append_array(_jar_rows())
	rows.append(_row(line("row_volume"), volume_label(), line("row_sure").format({"pct": _short(_raw("doubt_volume_pct"))})))
	rows.append(_row(line("row_acid_sure"), line("row_sure").format({"pct": _short(_raw("doubt_acid_pct"))})))
	rows.append(_row(line("row_sack"), line("row_sack_val").format({"pure": _short(_raw("sack_pure") * 100.0)}), line("row_sure").format({"pct": _short(_raw("doubt_purity_pct"))})))
	rows.append(_row(line("row_stone"), line("row_stone_val").format({"g": SP811.number(_raw("limestone_g_mol"), 2)})))
	out["rows"] = rows
	var kgs: Array[Dictionary] = []
	for kg: String in dose_choices():
		kgs.append({"id": kg, "text": "%s kg" % SP811.number(float(kg), 1), "note": ""})
	var sure: Array[Dictionary] = []
	for pct: String in doubt_choices():
		sure.append({"id": pct, "text": "%s %%" % _short(float(pct)), "note": ""})
	out["picks"] = [
		{"id": "kg", "question": line("titrated_ask_kg"), "choices": kgs, "least": 1, "most": 1, "join": ""},
		{"id": "sure", "question": line("titrated_ask_sure"), "choices": sure, "least": 1, "most": 1, "join": ""},
	]
	out["send"] = {"job": "dose", "text": line("titrated_send"), "join": ":"}


static func _home_page(out: Dictionary) -> void:
	# Only after the answer, show why even a good dose goes in by halves.
	var low: float = _raw("good_low_ph")
	var high: float = _raw("good_high_ph")
	var words: Dictionary = {
		"used": SP811.number(dose_ml(), 2), "acid": SP811.number(jar_acid_mmol_l(), 2), "kg": SP811.number(dose_kg(), 1),
		"doubt": SP811.number(doubt_pct(), 1), "safe": SP811.number(doubt_pct() * _raw("safety"), 1),
		"low": SP811.number(low, 1), "high": SP811.number(high, 1),
		"under": SP811.integer(roundi(100.0 * (1.0 - _ml_at_ph(low) / dose_ml()))),
		"over": SP811.integer(roundi(100.0 * (_ml_at_ph(high) / dose_ml() - 1.0))),
	}
	out["lead"] = line("dosed_math").format(words) + "\n" + line("dosed_margin").format(words) + "\n\n" + line("dosed_lead")
	var choices: Array[Dictionary] = []
	for id: String in REFUGES:
		choices.append({"id": id, "text": line("home_" + id), "note": line("home_" + id + "_note")})
	out["picks"] = [{"id": "home", "question": line("dosed_ask"), "choices": choices, "least": 1, "most": 1, "join": ""}]
	out["send"] = {"job": "refuge", "text": line("dosed_send"), "join": ""}


static func _guess_page(out: Dictionary) -> void:
	out["lead"] = line("refuge_lead")
	out["rows"] = [
		_row(line("row_now"), line("row_ph").format({"ph": SP811.number(jar_ph(0.0), 1)})),
		_row(line("row_full"), line("row_ph").format({"ph": SP811.number(_raw("end_ph"), 1)})),
		_row(line("row_today"), "%s kg" % _done_words()["half_kg"]),
	]
	var choices: Array[Dictionary] = []
	for id: String in GUESSES:
		choices.append({"id": id, "text": line("guess_" + id), "note": ""})
	out["picks"] = [{"id": "guess", "question": line("refuge_ask"), "choices": choices, "least": 1, "most": 1, "join": ""}]
	out["send"] = {"job": "guess", "text": line("refuge_send"), "join": ""}


static func _log_page(out: Dictionary) -> void:
	out["lead"] = line("q5_lead")
	var kgs: Array = log_kg()
	for i: int in kgs.size():
		var which: String = ["first", "second", "last"][i]
		out["rows"].append(_row(line("q5_row_" + which), line("q5_row_day").format({"kg": SP811.number(float(kgs[i]), 2)})))
	out["rows"].append(_row(line("q5_row_hopper"), "%s kg" % SP811.integer(int(_nine()["hopper_kg"]))))
	var choices: Array[Dictionary] = []
	for days: String in log_choices():
		choices.append({"id": days, "text": line("q5_choice").format({"n": SP811.integer(int(days))}), "note": ""})
	out["picks"] = [{"id": "days", "question": line("q5_ask"), "choices": choices, "least": 1, "most": 1, "join": ""}]
	out["send"] = {"job": "log", "text": line("q5_send"), "join": ""}


## Readings and temperatures only: no slope, pH or order is worked out for the player.
static func _drains_page(out: Dictionary) -> void:
	out["lead"] = line("drains_lead").format({
		"slope": SP811.number(float(_nine()["slope_mv_k"]), 4), "kelvin": SP811.number(float(_nine()["kelvin"]), 2),
		"neutral": SP811.integer(int(_nine()["neutral_ph"])),
	})
	var choices: Array[Dictionary] = []
	for id: String in DRAINS:
		out["rows"].append(_drain_row(id))
		choices.append({"id": id, "text": line("drain_" + id), "note": ""})
	out["picks"] = [{"id": "drain", "question": line("drains_ask"), "choices": choices, "least": 1, "most": 1, "join": ""}]
	out["send"] = {"job": "door", "text": line("drains_send"), "join": ""}


static func _four_jars_page(out: Dictionary) -> void:
	out["lead"] = line("q6_lead").format({"limit": SP811.number(float(_opening().limit_mg_l), 1)})
	var choices: Array[Dictionary] = []
	for id: String in JARS:
		var jar: Dictionary = _opening().jars[id]
		var name: String = line("q6_row").format({"jar": id.to_upper(), "ph": SP811.number(float(jar.ph), 1)})
		var lime: String = line("q6_lime").format({"lime": SP811.number(float(jar.lime_mmol_l), 1)})
		var metal: String = line("q6_aluminum").format({"metal": SP811.number(float(jar.aluminum_mg_l), 2)})
		out["rows"].append(_row(name, metal, lime))
		choices.append({"id": id, "text": id.to_upper(), "note": ""})
	out["picks"] = [{"id": "jar", "question": line("q6_ask"), "choices": choices, "least": 1, "most": 1, "join": ""}]
	out["send"] = {"job": "jar", "text": line("q6_send"), "join": ""}


static func _top_up_page(out: Dictionary) -> void:
	var raw: Dictionary = _opening()
	out["lead"] = line("poured_lead").format({"used": SP811.number(dose_ml(raw.jar_curve), 2)})
	out["lead"] += "\n" + line("poured_rule").format({
		"pure": SP811.integer(roundi(float(raw.sack_pure) * 100.0)),
		"grams": SP811.number(float(raw.lime_g_mol), 2), "two": SP811.integer(int(raw.acid_per_lime)),
	})
	out["rows"] = [
		_row(line("poured_acid"), "%s mmol/L" % SP811.number(jar_acid_mmol_l(raw.jar_curve), 2)),
		_row(line("row_volume"), "%s m³" % SP811.number(lake_volume_m3(), 1)),
	]
	var choices: Array[Dictionary] = []
	for kg: String in top_up_choices():
		choices.append({"id": kg, "text": "%s kg" % SP811.number(float(kg), 1), "note": ""})
	out["picks"] = [{"id": "kg", "question": line("poured_ask"), "choices": choices, "least": 1, "most": 1, "join": ""}]
	out["send"] = {"job": "top_up", "text": line("poured_send"), "join": ""}


# --- The host's commands ---------------------------------------------------------

static func _list(state: Dictionary, job: String) -> Array:
	return state.get("flows" if job == "flow" else "sours", [])


## Host: runs a Pucker Lake job. Returns "" when it was taken (a wrong answer too: it costs an
## hour and leaves its hint), else a refusal that changed nothing.
static func do_job(farm: Node, job: String, value: String, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	var why: String = _shore_problem(farm, job, value, who) if job in SHORE_JOBS else farm.pucker_reach_problem(who)
	if why != "":
		return why
	var mark: String = str(farm.pucker_state.get("mark", "none"))
	if job == "meet":
		if value != "" or mark != "none":
			return line("not_now")
		_reach(farm, "met")
		notice(farm)
		_changed(farm)
		return ""
	if not JOBS.has(job):
		return line("bad_job")
	if not quest_open(farm, JOBS[job][1]):
		return line("not_asked")
	var marks: Array = JOBS[job][0]
	if not mark in marks:
		return line("not_yet") if ORDER.find(mark) < ORDER.find(marks[-1]) else line("done_already")
	match job:
		"bottles":
			return _bottles(farm, value)
		"lake_ph":
			return _lake_ph(farm, value)
		"culprit":
			return _culprit(farm, value)
		"pan":
			if not pan_clear(farm):
				return line("step_back")
			_reach(farm, "q2")
			_changed(farm)
			return ""
		"weigh":
			return _weigh(farm)
		"why":
			return _why(farm, value)
		"drum":
			if not pan_clear(farm, PuckerLook.DRUM_AT):
				return line("step_back")
			_reach(farm, "drum")
			_changed(farm)
			return ""
		"wait":
			return _wait(farm, value)
		"line":
			farm.post_phone(reading_line("line", ""))
			_reach(farm, "line")
			_changed(farm)
			return ""
		"drop":
			return _drop(farm, value)
		"volume":
			return _volume(farm, value)
		"titrate":
			return _titrate(farm, value)
		"dose":
			return _dose(farm, value)
		"refuge":
			return _refuge(farm, value)
		"guess":
			return _guess(farm, value)
		"pour":
			return _pour(farm)
		"log":
			return _log(farm, value)
		"probe":
			return _probe(farm, value)
		"door":
			return _door(farm, value)
		"fan":
			return _switch_off(farm)
		"gate":
			return _shut_gate(farm)
		"jar":
			if value not in JARS:
				return line("bad_value")
			return _opening_card(farm, who, _safe_jar(value), "jars", "jar_" + value)
		"pour_most":
			if farm.pucker_state.has("most"):
				return line("done_already")
			farm.pucker_state["most"] = true
			farm.post_phone("ODILE: " + line("say_most").format(_done_words()))
			_changed(farm)
			return ""
		"retitrate":
			return _titrate(farm, value, true)
		"top_up":
			var choices: Array[String] = top_up_choices()
			if value not in choices:
				return line("bad_value")
			return _opening_card(farm, who, value == choices[1], "clear", "sum" if value == choices[0] else "whole")
		"stock":
			if QuestEngine.is_done(farm, "somethings_biting"):
				farm.post_phone("RICK: " + line("say_stock_rick"))
			else:
				farm.post_phone(line("say_stock_note"))
			_reach(farm, "stocked")
			_changed(farm)
			return ""
		"open":
			if value != "":
				return line("bad_value")
			_reach(farm, "q7")
			_changed(farm)
			return ""
	return _measure(farm, job, value)


## "" when `who` may do this shore job from where they stand: on foot, beside its spot.
static func _shore_problem(farm: Node, job: String, value: String, who: String) -> String:
	if who == farm.MANAGER_ID or farm.robots.has(who):
		return line("players_only")
	var bad_val: bool = false
	match job:
		"pan", "weigh", "drum", "line", "pour", "pour_most", "stock":
			bad_val = value != ""
		"drop":
			bad_val = not value in SQUARES
		"probe":
			bad_val = not value in DRAINS
		"fan", "gate":
			bad_val = value != ""
		_:
			bad_val = not value in STREAMS
	if bad_val:
		return line("bad_value")
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	match job:
		"pan":
			return line("pan_far") if at.distance_to(PuckerLook.PAN_AT) > PAN_M else ""
		"weigh", "drum":
			return line("drum_far") if at.distance_to(PuckerLook.DRUM_AT) > DRUM_M else ""
		"line", "drop", "pour", "pour_most", "stock":
			return line("sound_far") if at.distance_to(sound_at()) > SOUND_M else ""
		"probe":
			return line("pipe_far") if at.distance_to(PuckerLook.pipe_at(value)) > PIPE_M else ""
		"fan", "gate":
			return line("door_far") if at.distance_to(PuckerLook.doorway_at()) > DOOR_M else ""
	return line("stream_far") if at.distance_to(bank_at(value, at)) > STREAM_M else ""


## Nobody, on foot or in a rover, is where the pan or drum will stand.
static func pan_clear(farm: Node, at: Vector2 = PuckerLook.PAN_AT) -> bool:
	var spots: Array[Vector3] = []
	var walkers: Node = farm._walkers()
	for id: String in walkers.out:
		spots.append(walkers.spot(walkers.out[id]))
	for id: String in farm.players_present():
		var pos: Variant = farm.standing_at(id)
		if pos is Vector3:
			spots.append(pos)
	return spots.all(func(pos: Vector3) -> bool: return Vector2(pos.x, pos.z).distance_to(at) >= PAN_CLEAR_M)


static func _bottles(farm: Node, value: String) -> String:
	if value == RIGHT_BOTTLES:
		_reach(farm, "set")
		_changed(farm)
		return ""
	var miss: Variant = MISS_BOTTLES.find_key(value)
	if miss == null:
		var many: PackedStringArray = value.split("+")
		var known: bool = many.size() > 2 and Array(many).all(func(id: String) -> bool: return id in BOTTLES)
		return line("two_most" if known else "bad_value")
	return _wrong(farm, miss)


static func _lake_ph(farm: Node, value: String) -> String:
	for with: String in LAKE_CHOICES:
		if value != lake_value(with):
			continue
		if with != RIGHT_BOTTLES:
			return _wrong(farm, MISS_BOTTLES.find_key(with))
		_reach(farm, "q1")
		_changed(farm)
		return ""
	return line("bad_value")


static func _culprit(farm: Node, value: String) -> String:
	var parts: PackedStringArray = value.split(":")
	if parts.size() != 2 or not parts[0] in STREAMS or not parts[1] in times_choices():
		return line("bad_value")
	if parts[0] != by_acid()[0]:
		return _wrong(farm, parts[0])
	if not is_equal_approx(float(parts[1]), roundf(acid_ratio())):
		return _wrong(farm, "%s_%s" % [parts[0], parts[1].replace(".", "_")])
	_reach(farm, "culprit")
	_changed(farm)
	return ""


static func _measure(farm: Node, job: String, id: String) -> String:
	var done: Array = _list(farm.pucker_state, job).duplicate()
	if id in done:
		return line("stream_twice")
	done.append(id)
	if done.size() == STREAMS.size():
		_reach(farm, "flows" if job == "flow" else "sours")
	else:
		farm.pucker_state["flows" if job == "flow" else "sours"] = done
	_changed(farm)
	return ""


static func _weigh(farm: Node) -> String:
	var state: Dictionary = farm.pucker_state
	var mark: String = str(state.get("mark", "none"))
	var today: int = clampi(GameClock.get_day_index(), 0, MAX_DAY)
	if mark == "q2":
		if not state.has("weighed"):
			state["weighed"] = today
			farm.post_phone(reading_line("weigh_in", ""))
			_changed(farm)
			return ""
		if today <= int(state["weighed"]):
			return line("wait_day")
		farm.post_phone(reading_line("weigh_out", ""))
		_reach(farm, "basket")
		_changed(farm)
		return ""
	if today <= int(state.get("day", 0)):
		return line("wait_day")
	farm.post_phone(reading_line("weigh_drum", ""))
	_reach(farm, "q3")
	_changed(farm)
	return ""


static func _why(farm: Node, value: String) -> String:
	if not value in WHY_CHOICES:
		return line("bad_value")
	if value == "coat":
		_reach(farm, "why")
		_changed(farm)
		return ""
	return _wrong(farm, value)


static func _wait(farm: Node, value: String) -> String:
	if value != "":
		return line("bad_value")
	var state: Dictionary = farm.pucker_state
	var mark: String = str(state.get("mark", "none"))
	if mark == "q2" and not state.has("weighed"):
		return line("not_yet")
	var wait_day: int = int(state["weighed"]) if mark == "q2" else int(state.get("day", 0))
	if GameClock.get_day_index() > wait_day:
		return line("day_passed")
	if CoopBeds.together():
		return line("wait_coop")
	if CoopBeds.joining():
		return line("wait_joining")
	GameClock.skip_to_next_morning()
	return ""


static func _drop(farm: Node, id: String) -> String:
	var done: Array = farm.pucker_state.get("drops", []).duplicate()
	if id in done:
		return line("drop_twice")
	done.append(id)
	farm.post_phone(reading_line("drop", id))
	if done.size() == SQUARES.size():
		_reach(farm, "drops")
	else:
		farm.pucker_state["drops"] = done
	_changed(farm)
	return ""


static func _volume(farm: Node, value: String) -> String:
	if not value in volume_choices():
		return line("bad_value")
	if value == str(roundi(lake_volume_m3())):
		_reach(farm, "volume")
		notice(farm)
		_changed(farm)
		return ""
	return _wrong(farm, value)


## The value is the tube's end reading. Short of neutral or past it is free.
static func _titrate(farm: Node, value: String, again: bool = false) -> String:
	var tube: Dictionary = _tube(again)
	var start: float = tube.start
	var reading: float = value.to_float()
	if not is_finite(reading) or reading < start - 0.001 or reading > start + tube.most + 0.001 or value != "%.1f" % reading:
		return line("bad_value")
	if again and not farm.pucker_state.has("most"):
		return line("not_yet")
	var off: float = reading - start - dose_ml(tube.curve)
	if absf(off) > tube.step + 0.001:
		return line("titrate_short" if off < 0.0 else "titrate_over")
	_reach(farm, "poured" if again else "titrated")
	_changed(farm)
	return ""


## "<kg>:<together>". The kilograms are judged first; a tube start forgotten is near enough.
static func _dose(farm: Node, value: String) -> String:
	var parts: PackedStringArray = value.split(":")
	var kgs: Array[String] = dose_choices()
	var sure: Array[String] = doubt_choices()
	if parts.size() != 2 or not parts[0] in kgs or not parts[1] in sure:
		return line("bad_value")
	var kg: int = kgs.find(parts[0])
	if kg == 0:
		return _wrong(farm, "loose")
	if kg == 1:
		return _wrong(farm, "sack")
	if kg == 4:
		return _wrong(farm, "two")
	var how: int = sure.find(parts[1])
	if how != 1:
		return _wrong(farm, "added" if how == 0 else "averaged")
	if kg == 3:
		farm.post_phone("ODILE: " + line("say_forgot").format(_done_words()))
	_reach(farm, "dosed")
	_changed(farm)
	return ""


## Chooses the fish's home, or moves it while nothing has been poured.
static func _refuge(farm: Node, value: String) -> String:
	if not value in REFUGES:
		return line("bad_value")
	if value == refuge_of(farm.pucker_state):
		return line("refuge_same")
	if str(farm.pucker_state["mark"]) == "dosed":
		_reach(farm, "refuge", value)
	else:
		farm.pucker_state["refuge"] = value
		farm.post_phone("ODILE: " + line("say_moved_" + value))
	_changed(farm)
	return ""


static func _guess(farm: Node, value: String) -> String:
	if not value in GUESSES:
		return line("bad_value")
	if farm.pucker_state.has("guess"):
		return line("done_already")
	farm.pucker_state["guess"] = value
	_changed(farm)
	return ""


static func _pour(farm: Node) -> String:
	if not farm.pucker_state.has("guess"):
		return line("pour_unguessed")
	_reach(farm, "q5")
	_changed(farm)
	return ""


static func _log(farm: Node, value: String) -> String:
	var days: Array[String] = log_choices()
	if not value in days:
		return line("bad_value")
	var miss: String = ["first", "second", ""][days.find(value)]
	return _judged(farm, value == days[-1], "log", miss)


static func _door(farm: Node, value: String) -> String:
	if not value in DRAINS:
		return line("bad_value")
	var miss: String = {"4": "four", "7": "seven"}.get(value, "")
	return _judged(farm, value == sourest_drain(), "door", miss)


static func _probe(farm: Node, id: String) -> String:
	var done: Array = farm.pucker_state.get("probes", []).duplicate()
	if id in done:
		return line("pipe_twice")
	done.append(id)
	farm.post_phone(reading_line("probe", id))
	if done.size() == DRAINS.size():
		_reach(farm, "drains")
	else:
		farm.pucker_state["probes"] = done
	_changed(farm)
	return ""


## B Shift answer for themselves once they have been met; before that nobody is named.
static func _switch_off(farm: Node) -> String:
	if farm.pucker_state.has("fan_off"):
		return line("done_already")
	farm.pucker_state["fan_off"] = true
	if SticksCase.stage_of(farm) in ["met", "greeted"]:
		farm.post_phone("AGGIE: " + line("say_fan_aggie"))
		farm.post_phone("ODILE: " + line("say_fan_odile"))
		farm.post_phone("WENDELL: " + line("say_fan_wendell").format(_done_words()))
	else:
		farm.post_phone(line("say_fan_unmet"))
	_changed(farm)
	return ""


static func _shut_gate(farm: Node) -> String:
	if not farm.pucker_state.has("fan_off"):
		return line("fan_first")
	_reach(farm, "q6")
	_changed(farm)
	return ""


## A right card changes the mark, so a second player is already too late. A miss leaves the
## page up. Remember who answered it this host frame only, outside the save and the shared state.
static func _opening_card(farm: Node, who: String, right: bool, mark: String, miss: String) -> String:
	var frame: int = Engine.get_process_frames()
	var last: Dictionary = farm.get_meta(&"pucker_miss", {})
	if last.get("frame") == frame and last.who != who and is_same(last.state, farm.pucker_state):
		return line("answered_first")
	var why: String = _judged(farm, right, mark, miss)
	if why == "" and not right:
		farm.set_meta(&"pucker_miss", {"frame": frame, "who": who, "state": farm.pucker_state})
	return why


## Costly choices: the evening is checked for right and wrong alike, so a refusal never
## tells which, and the clock moves only after the hint is there to be seen.
static func _judged(farm: Node, right: bool, mark: String, miss: String) -> String:
	var days: float = WRONG_HOURS / GameClock.HOURS_PER_DAY
	if GameClock.waits_within(days):
		return farm.NO_TIME_TONIGHT
	if right:
		_reach(farm, mark)
	else:
		farm.pucker_state["miss"] = miss
	_changed(farm)
	if not right:
		GameClock.advance(days)
	return ""


## A mark is reached: what only the one before it needed is dropped, the fish's home is kept,
## and Odile says so to all.
static func _reach(farm: Node, mark: String, home: String = "") -> void:
	if home == "":
		home = refuge_of(farm.pucker_state)
	var next: Dictionary = {"mark": mark, "day": clampi(GameClock.get_day_index(), 0, MAX_DAY)}
	if home != "":
		next["refuge"] = home
	farm.pucker_state = next
	var said: String = line("done_" + mark).format(_done_words())
	if said != "":
		farm.post_phone("ODILE: " + said)


## A wrong answer: it leaves its hint and costs its hour. Refused free when 06:00 is nearer than
## that and the day waits for everyone to be in bed.
static func _wrong(farm: Node, miss: String) -> String:
	var days: float = WRONG_HOURS / GameClock.HOURS_PER_DAY if miss_costs_time(miss) else 0.0
	if days > 0.0 and GameClock.waits_within(days):
		return farm.NO_TIME_TONIGHT
	farm.pucker_state["miss"] = miss
	GameClock.advance(days)
	_changed(farm)
	return ""


static func _changed(farm: Node) -> void:
	farm.pucker_changed.emit()
	if not FarmCommands.guest and QuestEngine.update(farm, farm.players_present(), true, {}, QUESTS):
		farm.quests_changed.emit()


## Host: a lake fish in anybody's log, whenever it was caught, is the one Odile asks for;
## and a standing `volume` turns into q4 at once. True when the mark moved; the caller tells of it.
static func notice(farm: Node) -> bool:
	if FarmCommands.guest:
		return false
	var mark: String = str(farm.pucker_state.get("mark", "none"))
	if mark == "volume":
		_reach(farm, "q4")
		return true
	if mark != "met":
		return false
	for player: String in farm.fish_log:
		if Fishing.pucker_catches(farm, player) > 0:
			_reach(farm, "fished")
			return true
	return false


## Host: right after a fish is landed.
static func landed(farm: Node) -> void:
	if notice(farm):
		_changed(farm)


# --- Saves -----------------------------------------------------------------------

## Strict validation for saved pucker_state.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'pucker_state' must be a dictionary."
	var dict: Dictionary = raw
	if not dict.has("mark") or not dict.has("day"):
		return "'pucker_state' has the wrong keys."
	if not dict["mark"] is String or not str(dict["mark"]) in ORDER:
		return "'pucker_state' has an unknown mark."
	if typeof(dict["day"]) != TYPE_INT or int(dict["day"]) < 0 or int(dict["day"]) > MAX_DAY:
		return "'pucker_state' has an invalid day."
	var mark: String = dict["mark"]
	for key: Variant in dict:
		if key is String and key in ["mark", "day"]:
			continue
		if key is String and key == "miss":
			if not dict["miss"] is String or not dict["miss"] in MISSES.get(mark, []):
				return "'pucker_state' has a miss that '%s' can't give." % mark
		elif key is String and key == "refuge":
			if not dict["refuge"] is String or not dict["refuge"] in REFUGES or ORDER.find(mark) < ORDER.find("refuge"):
				return "'pucker_state' has a wrong refuge at '%s'." % mark
		elif key is String and key == "guess":
			if mark != "refuge" or not dict["guess"] is String or not dict["guess"] in GUESSES:
				return "'pucker_state' has a wrong guess at '%s'." % mark
		elif key is String and key == "weighed":
			if mark != "q2" or typeof(dict["weighed"]) != TYPE_INT or int(dict["weighed"]) < int(dict["day"]) or int(dict["weighed"]) > MAX_DAY:
				return "'pucker_state' has an invalid 'weighed'."
		elif key is String and key == "most":
			if mark != "jars" or typeof(dict["most"]) != TYPE_BOOL or not dict["most"]:
				return "'pucker_state' has a wrong most at '%s'." % mark
		elif key is String and key == "fan_off":
			if mark != "door" or typeof(dict["fan_off"]) != TYPE_BOOL or not dict["fan_off"]:
				return "'pucker_state' has a wrong fan_off at '%s'." % mark
		elif key is String and LISTS.has(key):
			if mark != LISTS[key][0] or not _list_ok(dict[key], LISTS[key][1]):
				return "'pucker_state' has wrong %s at '%s'." % [key, mark]
		else:
			return "'pucker_state' has the wrong keys."
	return ""


## One or more different items: none is left out, and all of them is the next mark.
static func _list_ok(raw: Variant, allowed: Array) -> bool:
	if not raw is Array or (raw as Array).is_empty() or (raw as Array).size() >= allowed.size():
		return false
	var seen: Array = []
	for id: Variant in raw:
		if not id is String or not id in allowed or id in seen:
			return false
		seen.append(id)
	return true
