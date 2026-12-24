class_name ElevatorLasts
extends RefCounted
## What stays once the elevator has been to the top (slice 538b): tea in the morning, the true
## heights on the floors, Ansel's trunk of seeds, and music in the car at dusk. Nothing here pays,
## costs an hour or counts how often anybody came. Every reply is { ok, line }.

const TRUNK: String = "trunk"
## The crop whose plantings the trunk has paid for.
const CROP: String = "suncatch_squash"
## [PLACEHOLDER] From the first hour until just before the second.
const TEA_HOURS := Vector2i(6, 10)
const MUSIC_HOURS := Vector2i(18, 20)


static func line(key: String) -> String:
	return ElevatorRooms.word("lasts/" + key)


static func lasts(state: Dictionary) -> bool:
	return state.get("stage", "") == ElevatorCase.TOP


## In whole minutes: the clock's fractions of a day land a hair beside the hour.
static func _within(hour: float, hours: Vector2i) -> bool:
	var minute: int = floori(hour * 60.0 + 0.01)
	return minute >= hours.x * 60 and minute < hours.y * 60


static func tea_open(hour: float) -> bool:
	return _within(hour, TEA_HOURS)


static func music(state: Dictionary, hour: float) -> bool:
	return lasts(state) and _within(hour, MUSIC_HOURS)


static func tea_lines() -> Array:
	return DataManager.get_value(ElevatorCase.TABLE, "site/lasts/tea", [])


## The day picks the line, so that everybody hears the same one.
static func tea_line(day: int) -> String:
	var lines: Array = tea_lines()
	return "" if lines.is_empty() else str(lines[posmod(day, lines.size())])


## The floors with a small sign: neither the lobby nor the top, which has its own plate.
static func has_sign(place: String) -> bool:
	return place in ElevatorCase.PLACES and place not in [ElevatorCase.LOBBY, ElevatorCase.TOP]


static func sign_words(place: String) -> String:
	var height: String = SP811.integer(int(ElevatorCase.height_of(place)))
	# 0xB1 is the plus-minus sign.
	return "%s m %s %s m" % [height, char(0xB1), SP811.integer(int(ElevatorCase.GIVE_M))]


# --- Ansel's seeds ------------------------------------------------------------

static func seeds_left(state: Dictionary) -> int:
	return maxi(0, int(state.get("seeds", -1)))


## Whether the trunk has paid for the next planting of this crop.
static func paid_for(state: Dictionary, crop_id: String) -> bool:
	return crop_id == CROP and seeds_left(state) > 0


## What goes behind a shown price: ", from Ansel's trunk, 7 left", or "".
static func price_words(state: Dictionary, crop_id: String) -> String:
	return ", " + line("left").format({"left": SP811.integer(seeds_left(state))}) if paid_for(state, crop_id) else ""


## What Ansel says, and what is in it.
static func trunk_words() -> String:
	return line("trunk").format({"left": SP811.integer(ElevatorCase.TRUNK_SEEDS)})


# --- The host -----------------------------------------------------------------

static func _yes(words: String) -> Dictionary:
	return { "ok": true, "line": words }


static func _no(why: String) -> Dictionary:
	return { "ok": false, "line": why }


## Every sitting after the first. ElevatorTop.act has seen that `farm`'s player may sit.
static func sit(farm: Node) -> Dictionary:
	if not tea_open(GameClock.get_hour()):
		return _yes(line("cold"))
	var state: Dictionary = farm.elevator_state
	var day: int = GameClock.get_day_index()
	if int(state["tea_day"]) == day:
		return _yes(line("cup"))
	state["tea_day"] = day
	farm.elevator_changed.emit()
	return _yes(tea_line(day))


static func open_trunk(farm: Node, who: String, choice: String, seen: String) -> Dictionary:
	if choice != "" or seen != "":
		return _no(ElevatorQuests.line("wrong_room"))
	var why: String = ElevatorQuests._problem(farm, who, TRUNK)
	if why != "":
		return _no(why)
	var state: Dictionary = farm.elevator_state
	if not lasts(state):
		return _no(ElevatorQuests.line("wrong_room"))
	if int(state["seeds"]) >= 0:
		return _yes(line("empty"))
	state["seeds"] = ElevatorCase.TRUNK_SEEDS
	farm.elevator_changed.emit()
	return _yes(trunk_words())
