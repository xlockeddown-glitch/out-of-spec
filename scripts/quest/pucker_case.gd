class_name PuckerCase
extends RefCounted
## Pucker Lake's state, its stage rules (slice 481) and its first two quests (slice 483).
## One saved dictionary on the farm, `pucker_state`: { mark, day } and, only while they are
## needed, `flows` and `sours` (streams measured so far) and `miss` (the last wrong answer).
## Host-run. data/pucker.json has the raw readings; every other number is worked out here.

const TABLE: StringName = &"pucker"
const NPC: String = "odile"
## The foot of the lifeguard's chair Odile sits in: where a visitor stands to talk to her.
const ODILE_AT := Vector2(92.5, -80.3)
const TALK_M: float = 3.0
const STREAM_M: float = 3.0
const PAN_M: float = 4.0
const DRUM_M: float = 4.0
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
const QUESTS: Array[String] = [QUEST_UP, QUEST_TEN, QUEST_STONE, QUEST_LAKE]

const STREAMS: Array[String] = ["rust", "middling", "clean"]
const SQUARES: Array[String] = ["a", "b", "c", "d", "e"]
const WHY_CHOICES: Array[String] = ["stone", "scale", "soaked", "coat"]
const BOTTLES: Array[String] = ["3", "7", "10"]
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
}
const SHORE_JOBS: Array[String] = ["flow", "ph", "pan", "weigh", "drum", "line", "drop"]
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
}
## Which mark holds a list of items done so far, and which ids it may hold.
const LISTS: Dictionary[String, Array] = {
	"flows": ["q1", STREAMS],
	"sours": ["flows", STREAMS],
	"drops": ["line", SQUARES],
}
const BENCH_TALK: Dictionary[String, String] = {
	"fished": "talk_meter",
	"set": "talk_meter",
	"sours": "talk_streams",
	"basket": "talk_stone",
	"drops": "talk_lake",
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
	return str(stage_row(stage(farm.pucker_state)).get("odile_line", ""))


# --- Where the jobs are done ----------------------------------------------------

## The lake end of a stream's groove, on the shore.
static func stream_at(id: String) -> Vector2:
	match id:
		"rust":
			return PuckerLake.GROOVES[0][2]
		"middling":
			return PuckerLake.GROOVES[2][2]
		"clean":
			return PuckerLake.GROOVES[1][2]
	return Vector2.INF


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
	return out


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
	for job: String in ["flow", "ph"]:
		if not mark in JOBS[job][0]:
			continue
		for id: String in STREAMS:
			if not id in _list(state, job) and at.distance_to(stream_at(id)) <= STREAM_M:
				return {"job": job, "value": id, "at": stream_at(id), "verb": line("verb_" + job)}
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


static func _done_words() -> Dictionary:
	return {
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
	return mark in MISSES and quest_open(farm, _quest_at(mark))


## What opens it, in Odile's talk.
static func bench_words(state: Dictionary) -> String:
	return line(BENCH_TALK.get(str(state.get("mark", "")), "talk_meter"))


## The whole screen as plain data; `page` is "" when there is nothing to show.
## rows: { name, note, value }. after: { title, rows } or {}. jars: { label, thin 0..1, mark }.
## picks: { id, question, choices: [{ id, text, note }], least, most, join }: what is chosen in one is
## joined by `join`, and the picks by send.join, into the value of send.job.
static func view(state: Dictionary) -> Dictionary:
	var mark: String = str(state.get("mark", "none"))
	var miss: String = str(state.get("miss", ""))
	var out: Dictionary = {
		"page": "", "title": "", "lead": "", "rows": [], "after": {}, "jars_title": "", "jars": [],
		"picks": [], "send": {}, "hint": hint(miss),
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
	return _measure(farm, job, value)


## "" when `who` may do this shore job from where they stand: on foot, beside its spot.
static func _shore_problem(farm: Node, job: String, value: String, who: String) -> String:
	if who == farm.MANAGER_ID or farm.robots.has(who):
		return line("players_only")
	var bad_val: bool = false
	match job:
		"pan", "weigh", "drum", "line":
			bad_val = value != ""
		"drop":
			bad_val = not value in SQUARES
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
		"line", "drop":
			return line("sound_far") if at.distance_to(sound_at()) > SOUND_M else ""
	return line("stream_far") if at.distance_to(stream_at(value)) > STREAM_M else ""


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


## A mark is reached: what only the one before it needed is dropped, and Odile says so to all.
static func _reach(farm: Node, mark: String) -> void:
	farm.pucker_state = {"mark": mark, "day": clampi(GameClock.get_day_index(), 0, MAX_DAY)}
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
		elif key is String and key == "weighed":
			if mark != "q2" or typeof(dict["weighed"]) != TYPE_INT or int(dict["weighed"]) < int(dict["day"]) or int(dict["weighed"]) > MAX_DAY:
				return "'pucker_state' has an invalid 'weighed'."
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
