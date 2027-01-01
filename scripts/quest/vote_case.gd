class_name VoteCase
extends RefCounted
## The Vote (slice 418), at the camp table. The ring can keep 170 people, and its own vote on
## what to do tied. The player hears Quade and Dov, picks, sleeps, and meets the first shuttle.
## "stay" keeps the ring lit with fewer people on it; "down" brings everyone to the ground.
## Both are safe and pay the same. Anybody at the table may pick, and change it until that
## game day ends; then it is final. Only the host moves the state, kept under KEY in
## GameState.groundfall_state. Nothing counts down. Numbers and lines: data/vote.json.

const TABLE: StringName = &"vote"
const QUEST: String = "the_vote"
## Where this sits in groundfall_state. Farms from before slice 418 have no such key.
const KEY: String = "vote"
const KEYS: Array[String] = ["step", "quade", "dov", "choice", "who", "day", "met"]
const STAY: String = "stay"  # The ring stays up.
const DOWN: String = "down"  # Everybody comes down.
const CHOICES: Array[String] = [STAY, DOWN]
const VOICES: Array[String] = ["quade", "dov"]
const TABLE_AT := Vector2(-84.0, -14.0)  # In the yard north of the pod.
const KEEPSAKES: Dictionary[String, String] = { STAY: "quades_monitor", DOWN: "ring_door_number" }
const HUTS: Dictionary[String, int] = { STAY: 3, DOWN: 5 }
const DEFAULTS: Dictionary = { "VOTES_EACH": 119, "ASLEEP": 2, "FIRST_SHUTTLE": 9, "REACH_M": 2.8, "PASS_H": 1.5 }
const MOST: int = RingCase.MOST
const NAME_MOST: int = 64  # Letters in a player id; a save with a longer one is broken.


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func say(value: float) -> String:
	return SP811.number(value, 0)


static func state_of(farm: Node) -> Dictionary:
	return farm.groundfall_state.get(KEY, {})


static func step_of(farm: Node) -> int:
	return int(state_of(farm).get("step", 0))


## "" until the quest is offered. Every later stage is kept in the state.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = state_of(farm)
	if state.is_empty():
		return "called" if farm.ring_stage == "told" and farm.quest_state.has(QUEST) else ""
	if int(state.met) >= 0:
		return "settled"
	if state.choice != "":
		return "chosen"
	return "heard" if state.quade and state.dov else "called"


## The pick stands: its game day is over. Overnight nothing in the state changes, so whoever
## shows this has to look again when the day does.
static func is_final(farm: Node) -> bool:
	var state: Dictionary = state_of(farm)
	return str(state.get("choice", "")) != "" and (int(state.met) >= 0 or GameClock.get_day_index() > int(state.day))


## The ending, once the shuttle has been met; "" before.
static func ending_of(farm: Node) -> String:
	return str(state_of(farm).choice) if stage_of(farm) == "settled" else ""


## The huts that stand: none, then three or five from the morning after the pick.
static func huts(farm: Node) -> int:
	return HUTS[str(state_of(farm).choice)] if is_final(farm) else 0


## The one keepsake, by its ending. It is read from the state, never handed out, so it can't come twice.
static func keepsake(farm: Node) -> String:
	return KEEPSAKES.get(ending_of(farm), "")


## People who stay on the ring, and those who don't, from the number the ring was told.
static func staying(farm: Node) -> int:
	return int(RingCase.state_of(farm).get("places", 0))


static func leaving(farm: Node) -> int:
	return roundi(RingCase.num("PEOPLE")) - staying(farm)


# --- What the camp says afterwards ---------------------------------------------

## What `who` of the four says on `day` from the landing on, or Quade once it is settled. Quade has small
## talk for each ending: on the ring, or in the garden.
static func daily_line(farm: Node, who: String, day: int) -> String:
	var ending: String = ending_of(farm)
	if who == "quade":
		return NpcMoods.everyday_line(farm, "quade_" + ending, day, DataManager.get_value(TABLE, "daily/%s/quade" % ending, [])) if ending != "" else ""
	var said: Array = DataManager.get_value(GroundfallCase.TABLE, "daily/" + who, []) if ending == "" \
			else DataManager.get_value(TABLE, "daily/%s/%s" % [ending, who], [])
	return NpcMoods.everyday_line(farm, who, day, said)


## The camp radio once the ring has its number: the ending's lines, or slice 417's until then.
static func radio_line(farm: Node, day: int) -> String:
	var said: Array = DataManager.get_value(TABLE, "radio/" + ending_of(farm), []) if ending_of(farm) != "" else []
	return RingCase.after_line(day) if said.is_empty() else str(said[posmod(day, said.size())])


## How far along its way over the farm the ring is at `hour`, 0 to 1, or -1 when it isn't up.
static func pass_share(hour: float) -> float:
	for from: Variant in DataManager.get_value(TABLE, "PASS_HOURS", []):
		var gone: float = fposmod(hour - float(from), GameClock.HOURS_PER_DAY)
		if gone < num("PASS_H"):
			return gone / num("PASS_H")
	return -1.0


# --- Doing it -----------------------------------------------------------------

## "" when `who` stands at the camp table, on foot. Guests ask this for their own screen.
static func reach_problem(farm: Node, who: String, slack: float = 0.0) -> String:
	if stage_of(farm) == "":
		return line("not_yet")
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if not foot.is_finite():
		return line("on_foot")
	return "" if foot.distance_to(TABLE_AT) <= num("REACH_M") + slack else line("too_far")


static func _guard(farm: Node, who: String, step: int) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	var why: String = reach_problem(farm, who)
	if why == "" and step != step_of(farm) and (step != -1 or who != farm.HOST_PLAYER_ID):
		why = line("moved_on")
	if why == "" and stage_of(farm) == "settled":
		why = line("settled_already")
	return why


static func _reply(farm: Node, ok: bool, said: String, sound: String = "") -> Dictionary:
	var reply: Dictionary = { "ok": ok, "line": said, "step": step_of(farm) }
	if sound != "":
		reply["sound"] = sound  # A guest can hear back before the new state arrives.
	return reply


static func _done(farm: Node, said: String, sound: String) -> Dictionary:
	farm.groundfall_state[KEY].step += 1
	farm.groundfall_changed.emit()
	farm.claim_quests()
	return _reply(farm, true, said, sound)


## One job at the table: hear one of VOICES, or "meet" the shuttle the morning after the pick.
static func do_step(farm: Node, who: String, job: String, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, step)
	if why == "" and job not in VOICES and job != "meet":
		why = line("bad_job")
	if why == "" and job == "meet" and not is_final(farm):
		why = line("meet_early" if stage_of(farm) == "chosen" else "meet_no_pick")
	if why != "":
		return _reply(farm, false, why)
	var state: Dictionary = state_of(farm)
	if job == "meet":
		state.met = GameClock.get_day_index()
		return _done(farm, line("met_" + str(state.choice)) % say(num("FIRST_SHUTTLE")), "good")
	var said: String = line("hear_" + job)
	if job == "quade":
		said = said % [say(num("VOTES_EACH")), say(num("ASLEEP"))]
	if not state.is_empty() and bool(state[job]):  # Hearing it again changes nothing.
		return _reply(farm, true, said, "page")
	if state.is_empty():
		farm.groundfall_state[KEY] = { "step": 0, "quade": false, "dov": false, "choice": "", "who": "", "day": -1, "met": -1 }
	farm.groundfall_state[KEY][job] = true
	return _done(farm, said, "page")


## Picks one of CHOICES for the whole farm, or changes the pick while its day lasts.
static func choose(farm: Node, who: String, choice: String, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, step)
	var state: Dictionary = state_of(farm)
	if why == "":
		if choice not in CHOICES:
			why = line("bad_job")
		elif stage_of(farm) == "called":
			why = line("hear_first")
		elif is_final(farm):
			why = line("final")
		elif state.choice == choice and int(state.day) == GameClock.get_day_index():
			why = line("same_pick")
	if why != "":
		return _reply(farm, false, why)
	state.choice = choice
	state.who = who
	state.day = GameClock.get_day_index()
	return _done(farm, line("picked_" + choice), "good")


## Why a saved card can't be used, or "". GroundfallCase.problem() asks.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "the vote's card is not a dictionary."
	var state: Dictionary = raw
	if state.size() != KEYS.size() or not state.has_all(KEYS):
		return "the vote's card has the wrong keys."
	for key: String in ["step", "day", "met"]:
		if not state[key] is int or state[key] < -1 or state[key] > MOST:
			return "the vote's card has a bad '%s'." % key
	if not state.quade is bool or not state.dov is bool or not state.choice is String or not state.who is String:
		return "the vote's card has a bad value."
	if state.step < 1 or not (state.quade or state.dov) or state.who.length() > NAME_MOST:
		return "the vote's card has a bad value."
	if state.choice == "":
		return "" if state.who == "" and state.day == -1 and state.met == -1 else "the vote's card has a pick missing."
	if state.choice not in CHOICES or state.who == "" or state.day < 1:
		return "the vote's card has a bad pick."
	if not state.quade or not state.dov or (state.met != -1 and state.met <= state.day):
		return "the vote's card has its steps out of order."
	return ""
