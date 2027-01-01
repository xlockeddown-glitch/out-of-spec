class_name FirstDays
extends RefCounted
## Slice 1071: who is still in their first days. Help that is about a person (what to do next, the
## first-days sheet) asks here. What is about the farm (storms, audits, prices, quests) keeps to the
## farm's own day.
## The host writes down the day a new guest first comes. It is kept in GameState.action_counts, which
## is saved and sent to guests: "count" is the day index there, not a count, as in BED_XP_TODAY.

const JOINED: String = "joined_farm"


## Host: `player_id` is new here today. Written once, and it goes when the farm forgets the guest.
static func note_joined(farm: Node, player_id: String) -> void:
	var counts: Dictionary = farm.action_counts.get_or_add(player_id, {})
	if not counts.has(JOINED):
		counts[JOINED] = {"count": GameClock.get_day_index(), "xp": 0}


## How many days count as the first ones.
static func length() -> int:
	return int(DataManager.get_number(QuestGuide.TABLE, "early_days", 0.0))


## Whether `player_id` came to this farm as a guest in the last few days. The host never did, and
## nor did a guest that the farm knew before it wrote the day down.
static func is_newcomer(farm: Node, player_id: String) -> bool:
	var joined: int = farm.action_count(JOINED, player_id)
	var day: int = GameClock.get_day_index()
	return joined > 0 and day >= joined and day - joined < length()


## Whether `player_id` is in their first days: the farm is new, or they are new to it.
static func is_new(farm: Node, player_id: String) -> bool:
	return GameClock.get_day_index() <= length() or is_newcomer(farm, player_id)
