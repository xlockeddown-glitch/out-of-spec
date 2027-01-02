class_name FieldDay
extends SideRules
## What the four Field Day quests at the Groundfall camp share (slice 1264): who can play them and where, and
## how the best of the day is kept in a quest's one number.
##
## Work with the hands comes in below zero and costs no time.

## Who each quest belongs to. The camp's page has a button for each of them.
const GIVERS: Dictionary[String, String] = {
	"who_pulls_harder": "dov", "nobody_slides": "tamsin", "how_far_the_snail_went": "dov", "catch_the_stick": "tamsin",
}
## `value` in a daily game: the day, counted from 1 and starting over after DAYS, times this, and the best of that day.
const BASE := 1000
const DAYS := 900


## Every one of these quests ends with a choice, and the page and the camp show it from then on.
func mended(row: Dictionary) -> void:
	if row.stage == "chosen" and row.pick == "":
		row.pick = picks("chosen")[0]


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "field_day")


static func words_of(quest: String, key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + quest + "/" + key)
	return words.format(with) if words.contains("{") else words


static func is_offered(farm: Node, quest: String) -> bool:
	return farm.groundfall_stage == "landed" and farm.quest_state.has(quest) and not QuestEngine.is_done(farm, quest)


## The game goes on every day once its quest is over.
static func is_open_daily(farm: Node, quest: String) -> bool:
	return farm.groundfall_stage == "landed" and farm.side_state[quest].stage == "chosen"


## Whether `who` stands beside the quest's giver and has something to do there.
static func can_act(farm: Node, who: String, quest: String) -> bool:
	return (is_offered(farm, quest) or is_open_daily(farm, quest)) and who not in farm._in_transit and not farm.is_camping(who) \
		and HillQuests.is_at(farm, who, GIVERS[quest])


## Steward Quade by radio, or in person once the ring is down.
static func by_quade(farm: Node, key: String) -> String:
	return key + ("_down" if VoteCase.ending_of(farm) == VoteCase.DOWN else "_stay")


static func today() -> int:
	return GameClock.get_day_index() % DAYS + 1


## The best of today, or `none` when nobody has played yet.
static func best_of(row: Dictionary, none: int) -> int:
	return int(row.value) % BASE if int(row.value) / BASE == today() else none


static func kept(best: int) -> float:
	return float(today() * BASE + best)


static func n(value: float, decimals: int = 0) -> String:
	return SP811.integer(roundi(value)) if decimals == 0 else SP811.number(value, decimals)
