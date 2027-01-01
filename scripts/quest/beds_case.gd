class_name BedsCase
extends RefCounted
## Forty-Eight Beds (slice 423), the last quest of the Quiet House line. The shelter's sign counts
## beds, and the honest number is how many people its scrubber can keep. The players choose between
## one shelter and two, sit out the night of the storm, and hand out the letters.
## It is played inside the house, through QuietCase's two commands and its step. Its own state is
## one card in quiet_state, under KEY, which isn't there until the beds have been counted. Both
## plans keep everybody safe, nothing here has a timer, and the storm hurts nobody.
## Numbers and lines: data/beds.json. The people and the sign's 48 are QuietCase's.

const TABLE: StringName = &"beds"
const QUEST: String = "forty_eight_beds"
const KEY: String = "beds"
const PLANS: Array[String] = ["one", "two"]
const HEARD: Array[String] = ["philippa", "bertram", "hush"]
const KEYS: Array[String] = ["places", "philippa", "bertram", "hush", "plan", "b_shift", "night", "given"]
## In the order they come. "called" is the quest with nothing done yet.
const STAGES: Array[String] = ["", "called", "counted", "placed", "heard", "chosen", "night", "morning", "settled"]
## The stage each job is done at.
const JOBS: Dictionary[String, String] = { "beds": "called", "hear_philippa": "placed", "hear_bertram": "placed", "hear_hush": "placed",
	"plan_one": "heard", "plan_two": "heard", "ready": "chosen", "next": "night", "hand_out": "morning" }
const QUESTION: String = "places"
## The night's scenes. `night` counts them from 1, and one more is the morning.
const SCENES: int = 5
const DEFAULTS: Dictionary = { "FLOW": 500, "FLOW_COMFORT": 660, "TAKEN": 1750, "DENSITY": 1.8, "DOUBT_PCT": 10, "PERSON": 1, "AWAY": 11, "COLD": 14.0 }


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func card_of(state: Dictionary) -> Dictionary:
	return state.get(KEY, {})


static func stage_of(farm: Node) -> String:
	var card: Dictionary = card_of(farm.quiet_state)
	if card.is_empty():
		return "called" if farm.quest_state.has(QUEST) and QuietCase.stage_of(farm) == "alarm_set" else ""
	if bool(card.given):
		return "settled"
	if int(card.night) > SCENES:
		return "morning"
	if int(card.night) > 0:
		return "night"
	if card.plan != "":
		return "chosen"
	if int(card.places) == 0:
		return "counted"
	return "heard" if HEARD.all(func(who: String) -> bool: return bool(card[who])) else "placed"


## The plan the farm chose: "", "one" or "two".
static func plan_of(state: Dictionary) -> String:
	return str(card_of(state).get("plan", ""))


## The plan once the house lives by it, from the moment the storm comes. "" before that.
static func lived(state: Dictionary) -> String:
	return plan_of(state) if int(card_of(state).get("night", 0)) > 0 else ""


static func is_night(state: Dictionary) -> bool:
	var night: int = int(card_of(state).get("night", 0))
	return night > 0 and night <= SCENES


## One shelter from its second scene on: no music, no warm floors, no voice.
static func is_plain(state: Dictionary) -> bool:
	return lived(state) == "one" and int(card_of(state).night) >= 2


static func is_given(state: Dictionary) -> bool:
	return bool(card_of(state).get("given", false))


# --- The sums -----------------------------------------------------------------

## CO₂ the scrubber takes out at `flow` m³/h, in kg per day.
static func _removal(flow: float) -> float:
	return flow * num("TAKEN") * 1.0e-6 * num("DENSITY") * GameClock.HOURS_PER_DAY


## The same in whole kilograms, as it is said.
static func removal(flow: float) -> int:
	return roundi(_removal(flow))


static func doubt(flow: float) -> int:
	return roundi(_removal(flow) * num("DOUBT_PCT") / 100.0)


## People the air can keep for good at `flow`: the low end.
static func promise(flow: float) -> int:
	return floori((removal(flow) - doubt(flow)) / num("PERSON"))


## What the shelter can promise now.
static func room_for(state: Dictionary) -> int:
	return promise(num("FLOW_COMFORT") if lived(state) == "one" else num("FLOW"))


# --- What everyone says -------------------------------------------------------

## A line, or a list of lines as one page, with its {numbers} filled in. "" when there is none.
static func line(key: String) -> String:
	var said: Variant = DataManager.get_value(TABLE, key, "")
	return _fill("\n".join(PackedStringArray(said)) if said is Array else str(said))


## Every number the words may use, from one place.
static func _fill(text: String) -> String:
	if not text.contains("{"):
		return text
	var people: int = roundi(QuietCase.num("PLATES"))
	var facts: Dictionary = { "people": people, "beds": QuietCase.num("PLACES"), "away": num("AWAY"), "stay": people - num("AWAY"), "short": people - promise(num("FLOW")), "letters": QuietCase.letters(),
		"read": QuietCase.num("IN"), "send": QuietCase.num("OUT"), "flow": num("FLOW"), "flow_more": num("FLOW_COMFORT"), "taken": num("TAKEN"), "pct": num("DOUBT_PCT"),
		"kg": removal(num("FLOW")), "kg_doubt": doubt(num("FLOW")), "kg_more": removal(num("FLOW_COMFORT")), "kg_more_doubt": doubt(num("FLOW_COMFORT")),
		"places": promise(num("FLOW")), "places_more": promise(num("FLOW_COMFORT")), "cold": num("COLD") }
	for key: String in facts:
		facts[key] = QuietCase.say(facts[key])
	facts["density"] = QuietCase.say(num("DENSITY"), 1)
	facts["person"] = QuietCase.say(num("PERSON"), 1)
	return text.format(facts)


## `key` for the farm's plan where the words differ, or `key` itself.
static func _by_plan(key: String, state: Dictionary) -> String:
	var own: String = line("%s_%s" % [key, plan_of(state)])
	return own if own != "" else line(key)


## The scene of the night the farm is at.
static func scene_text(state: Dictionary) -> String:
	var scenes: Array = DataManager.get_value(TABLE, "night_" + plan_of(state), [])
	var said: String = _fill(str(scenes[clampi(int(card_of(state).night), 1, scenes.size()) - 1]))
	return said.replace("[AWAY]", line("away_b_shift" if card_of(state).b_shift else "away_rock"))


## This quest's page at `station`, as QuietCase.page() gives it, or {} to leave it to that.
static func page(farm: Node, station: String, day: int) -> Dictionary:
	var state: Dictionary = farm.quiet_state
	var stage: String = stage_of(farm)
	var jobs: Array[String] = []
	if stage == "night":
		jobs.append("next")  # One scene for everybody. No press jumps the whole night for the others.
		return { "said": scene_text(state), "jobs": jobs }
	var said: String = _by_plan("pages/%s/%s" % [stage, station], state)
	if stage == "settled" and said == "":
		var talk: Array = DataManager.get_value(TABLE, "daily/%s_%s" % [station, plan_of(state)], [])
		# Hush speaks in one ending and prints cards in the other.
		said = _fill(NpcMoods.everyday_line(farm, "hush_" + plan_of(state) if station == "hush" else station, day, talk))
	if said == "":
		return {}
	match stage:
		"called":
			jobs.append("beds")
		"placed":
			if station in HEARD and not card_of(state)[station]:
				jobs.append("hear_" + station)
		"heard":
			if station == "sign":
				jobs.assign(["plan_one", "plan_two"])
		"chosen":
			jobs.append("ready")
		"morning":
			if station == "post":
				jobs.append("hand_out")
	if station == "hush":
		jobs.append("ask")
	return { "said": said, "jobs": jobs }


## What choosing `plan` means and what it costs, before anybody chooses.
static func plan_text(farm: Node, plan: String) -> String:
	return line("plan_text/" + plan).replace("[AWAY]", line("where_b_shift" if _tunnel_open(farm) else "where_rock"))


## B Shift lends its tunnel once its own quest line is over.
static func _tunnel_open(farm: Node) -> bool:
	return farm.bridge_stage == "relieved"


## How Hush gives its numbers now, with a gap for them, or "" before the storm.
static func ask_line(state: Dictionary) -> String:
	return line("ask_" + lived(state)) if lived(state) != "" else ""


# --- Doing it. QuietCase has checked who asks, where they stand and the step ---

static func do_step(farm: Node, job: String) -> Dictionary:
	var state: Dictionary = farm.quiet_state
	var why: String = _out_of_turn(farm, JOBS[job])
	if why == "" and job.begins_with("hear_") and card_of(state)[job.trim_prefix("hear_")]:
		why = QuietCase.line("moved_on")
	if why != "":
		return QuietCase._reply(farm, false, why)
	if job == "beds":
		state[KEY] = { "places": 0, "philippa": false, "bertram": false, "hush": false, "plan": "", "b_shift": false, "night": 0, "given": false }
		return QuietCase._done(farm, line("did_beds"), "page")
	var card: Dictionary = state[KEY]
	match job:
		"plan_one", "plan_two":
			card.plan = job.trim_prefix("plan_")
			card.b_shift = _tunnel_open(farm)  # Fixed now: the story of the night can't change later.
			return QuietCase._done(farm, line("did_" + job), "good")
		"ready":
			card.night = 1
			return QuietCase._done(farm, line("did_ready"), "ring")
		"next":
			card.night = int(card.night) + 1
			return QuietCase._done(farm, line("did_morning" if int(card.night) > SCENES else "did_next"), "good" if int(card.night) > SCENES else "page")
		"hand_out":
			card.given = true
			return QuietCase._done(farm, line("did_hand_out"), "good")
	card[job.trim_prefix("hear_")] = true
	return QuietCase._done(farm, line("did_" + job), "page")


## "" at `stage`, or a friendly line when it is too early or already done.
static func _out_of_turn(farm: Node, stage: String) -> String:
	var now: String = stage_of(farm)
	if now == stage:
		return ""
	return QuietCase.line("early" if STAGES.find(now) < STAGES.find(stage) else "moved_on")


static func ask_problem(farm: Node) -> String:
	return _out_of_turn(farm, "counted")


## "" when `value` people is what the air can be promised to keep. One fewer is fair too: that is
## what somebody gets who rounds down at the end only.
static func hint(value: int) -> String:
	var low: int = promise(num("FLOW"))
	var middle: int = floori(removal(num("FLOW")) / num("PERSON"))
	var best: int = floori((removal(num("FLOW")) + doubt(num("FLOW"))) / num("PERSON"))
	if value == low or value == low - 1:
		return ""
	if value == roundi(QuietCase.num("PLACES")):
		return line("places_beds")
	if value == middle:
		return line("places_middle")
	if value < low:
		return line("places_few")
	return line("places_good_day" if value <= best else "places_most")


static func accept(farm: Node) -> Dictionary:
	farm.quiet_state[KEY].places = promise(num("FLOW"))
	return QuietCase._done(farm, line("places_right"), "good")


## Why a saved card can't be used, or "".
static func problem(raw: Variant) -> String:
	if not raw is Dictionary or raw.size() != KEYS.size() or not raw.has_all(KEYS):
		return "'quiet_state' has a bad 'beds'."
	var card: Dictionary = raw
	for key: String in KEYS:
		if typeof(card[key]) != (TYPE_INT if key in ["places", "night"] else TYPE_STRING if key == "plan" else TYPE_BOOL):
			return "'quiet_state' has a bad 'beds/%s'." % key
	if card.places < 0 or card.places > QuietCase.MOST or card.night < 0 or card.night > SCENES + 1 or (card.plan != "" and card.plan not in PLANS):
		return "'quiet_state' has a bad value in 'beds'."
	var heard: Array = HEARD.filter(func(who: String) -> bool: return card[who])
	if (not heard.is_empty() and card.places == 0) or (card.plan != "" and heard.size() < HEARD.size()) or ((card.night > 0 or card.b_shift) and card.plan == "") or (card.given and card.night <= SCENES):
		return "'quiet_state' has the steps of 'beds' out of order."
	return ""
