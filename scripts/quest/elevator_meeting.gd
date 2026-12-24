class_name ElevatorMeeting
extends RefCounted
## The Tenants' Meeting (slice 536b): three floors are told where they really are, and Mrs. Bell
## molts. Host rules, and the pure sums of her molt. Every reply is { ok, line }, and nothing here
## costs time.
## The facts are those of Molts: a tarantula that lies on its back is molting, touching it then can
## kill it, and it can't eat until its new fangs are hard. So no choice here can reach her, and only
## the day she turns over is saved: whoever sleeps through her night can still go on.

const BELL: String = "bell"
const CASE: String = "case"
const REST: String = "rest"
## What a page shows, and its floor's room and station.
const AT: Dictionary[String, Array] = {
	"f1": ["elevator_f1", "tube"], "f3": ["elevator_f3", "case"], "f4": ["elevator_f4", "tube"],
	"bell": ["elevator_f3", "case"],
}
const WAYS: Array[String] = ["0", "1", "2"]
## "rest" first: the one that is right is the one nearest to hand.
const CHOICES: Array[String] = ["rest", "turn", "cricket", "tap"]
const DUSK_H: float = 18.0
const DAWN_H: float = 6.0
## Whole days after her morning until her fangs are hard and black. [PLACEHOLDER]
const SOFT_DAYS: int = 10


static func line(key: String) -> String:
	return ElevatorRooms.word("meeting/" + key)


static func _no(why: String) -> Dictionary:
	return { "ok": false, "line": why }


static func _yes(words: String) -> Dictionary:
	return { "ok": true, "line": words }


# --- The molt, pure -----------------------------------------------------------

static func is_night(hour: float) -> bool:
	return hour >= DUSK_H or hour < DAWN_H


## "", "waiting", "on_back" or "over". The day index turns at 06:00, so one night is one day index.
static func phase(molt_day: int, day: int, hour: float) -> String:
	if molt_day == 0:
		return ""
	if day != molt_day:
		return "waiting" if day < molt_day else "over"
	return "on_back" if is_night(hour) else "waiting"


## The day she turns over when all is said and done now: never the evening it is already, so that she
## doesn't turn over under somebody's hand.
static func molt_day_from(day: int, hour: float) -> int:
	return day + 1 if is_night(hour) else day


static func may_eat(molt_day: int, day: int) -> bool:
	return molt_day != 0 and day > molt_day + SOFT_DAYS


## What the case says under "two" once it is over: why she gets nothing yet, that tonight is the
## evening, or that she ate. The first cricket comes at dusk, never before.
static func after_line(molt_day: int, day: int, hour: float) -> String:
	if not may_eat(molt_day, day):
		return "look/soft"
	return "look/eats" if is_night(hour) or may_eat(molt_day, day - 1) else "look/hard"


## MrsBell's pose.
static func pose_for(state: Dictionary, day: int, hour: float) -> String:
	match phase_of(state, day, hour):
		"on_back":
			return "molting"
		"over":
			if not may_eat(int(state["molt_day"]), day):
				return "bright"
			return "out" if is_night(hour) else "bark"
	return "bark"


## Whether her lamp is dim and the wreath leans on the desk: from "rest" until she eats again.
static func resting(state: Dictionary, day: int) -> bool:
	return bool(state["rested"]) and not may_eat(int(state["molt_day"]), day)


# --- The saved book -----------------------------------------------------------

static func all_told(state: Dictionary) -> bool:
	return (state["told"] as Dictionary).size() == ElevatorCase.TOLD.size()


static func agreed(state: Dictionary) -> bool:
	return ElevatorCase.ORDER.find(state["stage"]) >= ElevatorCase.ORDER.find("agreed")


## Once the house has agreed it is over for good, also when a book's clock was turned back.
static func phase_of(state: Dictionary, day: int, hour: float) -> String:
	return "over" if agreed(state) else phase(int(state["molt_day"]), day, hour)


static func phase_now(state: Dictionary) -> String:
	return phase_of(state, GameClock.get_day_index(), GameClock.get_hour())


## The answer that floor gave, or "" while nobody told it.
static func told_line(state: Dictionary, what: String) -> String:
	var told: Dictionary = state["told"]
	return line("%s/answer/%d" % [what, told[what]]) if told.has(what) else ""


## Host, in the call that makes both complete: telling can be last, or the hotel's number.
static func set_molt_day(farm: Node) -> void:
	var state: Dictionary = farm.elevator_state
	if int(state["molt_day"]) == 0 and all_told(state) and int(state["swap"]) != 0:
		state["molt_day"] = molt_day_from(GameClock.get_day_index(), GameClock.get_hour())


## What E opens on `place`'s floor: that floor's page, "bell", or "" for no page.
static func page_for(farm: Node, place: String) -> String:
	if not ElevatorSwap.open(farm) or place not in ElevatorCase.TOLD:
		return ""
	if place == "f3" and phase_now(farm.elevator_state) == "on_back":
		return BELL
	return "" if (farm.elevator_state["told"] as Dictionary).has(place) else place


# --- The host -----------------------------------------------------------------

## elevator_do. `seen` is what the page showed: the way a floor was told or "", or her phase.
static func act(farm: Node, who: String, what: String, choice: String, seen: String) -> Dictionary:
	if what in [ElevatorTop.PLATE, ElevatorTop.TEA]:
		if seen != "":
			return _no(ElevatorQuests.line("wrong_room"))
		return ElevatorTop.act(farm, who, what, choice)
	if what == ElevatorLasts.TRUNK:
		return ElevatorLasts.open_trunk(farm, who, choice, seen)
	ElevatorBottom.check_hold(farm)
	if not AT.has(what):
		return _no(ElevatorQuests.line("wrong_room"))
	var why: String = ElevatorQuests._problem(farm, who, AT[what][1])
	if why != "":
		return _no(why)
	if farm._walkers()._area_of(who) != AT[what][0]:
		return _no(ElevatorQuests.line("wrong_room"))
	if choice not in (CHOICES if what == BELL else WAYS):
		return _no(line("no_choice"))
	return _bell(farm, choice, seen) if what == BELL else _tell(farm, what, choice, seen)


static func _tell(farm: Node, what: String, choice: String, seen: String) -> Dictionary:
	var state: Dictionary = farm.elevator_state
	var told: Dictionary = state["told"]
	var now: String = str(told[what]) if told.has(what) else ""
	if seen != "" and seen != now:
		return _no(ElevatorSheet.line("changed"))
	# Told once: whoever comes second hears what was answered the first time.
	if now != "":
		return _yes(told_line(state, what))
	if not ElevatorSwap.open(farm):
		return _no(ElevatorSheet.line("not_yet"))
	told[what] = choice.to_int()
	set_molt_day(farm)
	farm.elevator_changed.emit()
	return _yes(told_line(state, what))


static func _bell(farm: Node, choice: String, seen: String) -> Dictionary:
	var state: Dictionary = farm.elevator_state
	var now: String = phase_now(state)
	if seen != now:
		return _no(ElevatorSheet.line("changed"))
	if now != "on_back":
		return _no(line("not_now"))
	# Merritt's glove is on the lid: nothing is written, whatever is tried.
	if choice != REST:
		return _no("%s\n%s" % [line("bell/answer/" + choice), line("bell/tell")])
	if not state["rested"]:
		state["rested"] = true
		farm.elevator_changed.emit()
	return _yes(line("bell/answer/rest"))


## elevator_look "case". ElevatorQuests.look has seen that `farm`'s player stands there.
static func look(farm: Node) -> Dictionary:
	var state: Dictionary = farm.elevator_state
	if state["stage"] == "measured" and all_told(state) and int(state["swap"]) != 0 and phase_now(state) == "over":
		state["stage"] = "agreed"
		farm.elevator_changed.emit()
	return _yes(look_line(state, farm.quest_state.has(ElevatorSwap.QUEST_ID)))


## The same words for whoever looks first and for all who come after.
static func look_line(state: Dictionary, asked: bool) -> String:
	if not asked:
		return ElevatorRoom.say(CASE)
	match phase_now(state):
		"on_back":
			return line("look/on_back")
		"over":
			return "%s\n%s" % [line("look/two"), line(after_line(int(state["molt_day"]), GameClock.get_day_index(), GameClock.get_hour()))]
	return line("look/before")
