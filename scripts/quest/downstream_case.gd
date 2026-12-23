class_name DownstreamCase
extends RefCounted
## "Downstream" (slice 391): seven farm quests given by Rick Stewart, who keeps the river pump and the
## water plant. The machines' own work stays in RiverPump and WaterPlant; this only remembers which
## beats have happened. A beat, once marked, stays marked, so a gauge that drifts again never takes a
## quest back, and a farm that did the work before Rick turned up has those beats marked at once.
## Rules only, run on the host. Every line is [PLACEHOLDER] in data/downstream.json.

const TABLE: StringName = &"downstream"
## The keeper is Rick Stewart. The id is from before they had that name, and stays: saves use it.
const NPC: String = "rill"
## Where Rick stands: south of the pump house, clear of the pump's and the meter's own spots.
const RILL_AT: Vector2 = Vector2(-35.0, 14.5)
const TALK_M: float = 3.0
const QUESTS: Array[String] = ["somethings_biting", "says_its_fine", "two_gauges_one_pipe", "bucket_and_stopwatch",
	"what_the_panel_heard", "in_equals_out", "the_old_one"]
## The beats, in story order. The names are saved: never rename one.
const ORDER: Array[String] = ["fish", "smell", "panel", "tap", "gauge", "pump", "pump_told", "meter", "meter_told",
	"range", "range_told", "balance", "first_water", "delivered", "old_one", "ending"]
## Beats that happen in a talk with Rick, and the quest each belongs to.
const TOLD: Dictionary = {"smell": "somethings_biting", "panel": "says_its_fine", "tap": "says_its_fine",
	"gauge": "two_gauges_one_pipe", "pump_told": "two_gauges_one_pipe", "meter_told": "bucket_and_stopwatch",
	"range_told": "what_the_panel_heard"}
const DESTS: Array[String] = ["farm", "colony"]
const ENDINGS: Array[String] = ["keep", "release"]
const OLD_ONE: String = "canal_king"
## The ingredient the clean river gives (data/ingredients.json), and the fish that carry it.
const ROE: String = "lantern_roe"
const ROE_FISH: Array[String] = ["lantern_perch", "silt_sturgeon"]


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func clean() -> Dictionary:
	return {"marks": [], "lent": false, "first_water": "", "base_l": 0.0, "old_one": {"player": "", "fish": ""}, "ending": ""}


static func has_mark(farm: Node, mark: String) -> bool:
	return mark in (farm.downstream_state.marks as Array)


## The last beat reached with every beat before it reached too, or "start".
static func stage(state: Dictionary) -> String:
	var reached: String = "start"
	for mark: String in ORDER:
		if not mark in (state.marks as Array):
			break
		reached = mark
	return reached


## Whether the quest `id` is under way on this farm.
static func is_open(farm: Node, id: String) -> bool:
	return farm.quest_state.has(id) and not QuestEngine.is_done(farm, id)


## Slice 463: the river runs clean once the whole story is told: the plant balances, clean water has
## gone out, and the Old One has come up in it and been kept or let go. A gauge that drifts later changes nothing.
static func river_clean(farm: Node) -> bool:
	return has_mark(farm, "ending")


## How much Lantern Roe the landed fish `species_id` brings: one from these two on a clean river, else none.
static func roe_from(farm: Node, species_id: String) -> int:
	return 1 if species_id in ROE_FISH and river_clean(farm) else 0


## Host: puts a landed fish's roe with the farm's other found ingredients. How much went in.
static func give_roe(farm: Node, species_id: String) -> int:
	var count: int = roe_from(farm, species_id)
	if count == 0 or TradeRules.room_problem(farm, FabRules.COLLECTIBLE_INPUT + ROE, count) != "":
		return 0
	farm.walk_collectibles[ROE] = int(farm.walk_collectibles.get(ROE, 0)) + count
	farm.cooking_changed.emit()
	return count


## The next beat, or "" once the story is over.
static func next_mark(farm: Node) -> String:
	for mark: String in ORDER:
		if not has_mark(farm, mark):
			return mark
	return ""


static func borrowed_wd1(farm: Node) -> bool:
	return bool(farm.downstream_state.lent)


# --- What the farm itself shows -----------------------------------------------

## Host: marks every beat the farm's own machines and fish logs show. True if something changed.
static func notice(farm: Node) -> bool:
	var changed: bool = false
	for mark: String in ["fish", "gauge", "pump", "meter", "range", "balance", "delivered"]:
		if not has_mark(farm, mark) and _shown(farm, mark):
			farm.downstream_state.marks.append(mark)
			changed = true
	return changed


static func _shown(farm: Node, mark: String) -> bool:
	var plant: Dictionary = WaterPlant._plant(farm)
	# Water made means the pump, the meter and the panel were all right once.
	var made: bool = float(plant.get("total", 0.0)) > 0.0
	match mark:
		"fish":
			return river_fish_caught(farm)
		"gauge":
			return made or RiverPump.owns_wd1(farm) or RiverPump.gauges_ok(farm)
		"pump":
			return made or (bool(farm.river_state.get("on", false)) and str(farm.river_state.get("flowing", "")) == "steady"
				and RiverPump.gauges_ok(farm))
		"meter":
			return made or RiverPump.meter_ok(farm)
		"range":
			return made or bool((plant.get("panel", {}) as Dictionary).get("ok", false))
		"balance":
			return made or WaterPlant.running(farm)
		"delivered":
			var dest: String = farm.downstream_state.first_water
			return dest != "" and _delivered_l(farm, dest) > float(farm.downstream_state.base_l)
	return false


static func river_fish_caught(farm: Node) -> bool:
	for log_of: Dictionary in farm.fish_log.values():
		for id: String in log_of:
			if Fishing.WEST_RIVER in (Fishing.species(id).get("spots", []) as Array) and int((log_of[id] as Dictionary).get("count", 0)) > 0:
				return true
	return false


static func _delivered_l(farm: Node, dest: String) -> float:
	return float(WaterPlant._plant(farm).get("sent" if dest == "farm" else "sold", 0.0))


## The quest that follows the last one done and was never offered, or none. The first
## quest is offered by the morning look, or at once to a farm with a fish to tell Rick about.
static func next_quest(farm: Node) -> Array[String]:
	if not farm.quest_state.has(QUESTS[0]) and has_mark(farm, "fish"):
		return [QUESTS[0]]
	for i: int in range(1, QUESTS.size()):
		if not farm.quest_state.has(QUESTS[i]):
			if QuestEngine.is_done(farm, QUESTS[i - 1]):
				return [QUESTS[i]]
			break
	return []


# --- Talking to Rick ----------------------------------------------------------

static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	return farm.rill_reach_problem(who)


## Whether the talk beat `mark` may happen now: its quest is under way and it is the next beat.
static func can_tell(farm: Node, mark: String) -> bool:
	return TOLD.has(mark) and is_open(farm, TOLD[mark]) and next_mark(farm) == mark


## Host: a talk beat. "gauge" is Rick lending the WD-1.
static func tell(farm: Node, mark: String, who: String) -> String:
	var why: String = _guard(farm, who)
	if why != "":
		return why
	if not can_tell(farm, mark):
		return line("not_now")
	if mark == "gauge":
		farm.downstream_state.lent = true
	farm.downstream_state.marks.append(mark)
	farm.downstream_changed.emit()
	return ""


## Host: where the first clean water goes. It may be changed until that water has gone, so a
## full cistern never blocks the quest.
static func choose_water(farm: Node, dest: String, who: String) -> String:
	var why: String = _guard(farm, who)
	if why != "":
		return why
	if not dest in DESTS or not can_choose_water(farm) or farm.downstream_state.first_water == dest:
		return line("not_now")
	farm.downstream_state.first_water = dest
	farm.downstream_state.base_l = _delivered_l(farm, dest)
	if not has_mark(farm, "first_water"):
		farm.downstream_state.marks.append("first_water")
	farm.downstream_changed.emit()
	return ""


static func can_choose_water(farm: Node) -> bool:
	return is_open(farm, "in_equals_out") and has_mark(farm, "balance") and not has_mark(farm, "delivered")


# --- The Old One --------------------------------------------------------------

## Whether the Old One takes the next line cast in the lake.
static func old_one_bites(farm: Node) -> bool:
	return is_open(farm, "the_old_one") and not has_mark(farm, "old_one")


## Host: `player` landed `got` (Fishing.reel's answer); the fish is the newest one in the bags.
static func landed(farm: Node, player: String, got: Dictionary) -> void:
	if FarmCommands.guest or not bool(got.get("ok", false)) or str(got.get("species", "")) != OLD_ONE or not old_one_bites(farm):
		return
	farm.downstream_state.old_one = {"player": player, "fish": "f%d" % farm.fish_next_id}
	farm.downstream_state.marks.append("old_one")
	farm.downstream_changed.emit()


## Whether the one who caught it still has it in the bag.
static func still_held(farm: Node) -> bool:
	var fish: Dictionary = farm.downstream_state.old_one
	for row: Dictionary in Fishing.fish_items(farm, str(fish.player)):
		if row.id == fish.fish:
			return true
	return false


## What `who` may decide about the Old One now. Only its catcher can let it go. Anyone may keep it
## for them once they are away, so the story never waits for a player who has left.
static func old_one_choices(farm: Node, who: String) -> Array[String]:
	if not is_open(farm, "the_old_one") or not has_mark(farm, "old_one") or has_mark(farm, "ending"):
		return []
	var catcher: String = farm.downstream_state.old_one.player
	if who == catcher:
		return ["release", "keep"] if still_held(farm) else ["keep"]
	return [] if catcher in farm.players_present() else ["keep"]


## What the colony pays for letting the Old One go, on top of the quest's own reward (CR). The lines that name it repeat the amount.
static func release_pay() -> int:
	return int(DataManager.get_value(TABLE, "release_cr", 0))


## Host: keep the Old One or let it go. A choice is made once, so letting it go is paid once.
static func choose_ending(farm: Node, choice: String, who: String) -> String:
	var why: String = _guard(farm, who)
	if why != "":
		return why
	if not choice in old_one_choices(farm, who):
		return line("not_now")
	# Marked before anything is paid, so nothing that hears the pay can choose again.
	farm.downstream_state.ending = choice
	farm.downstream_state.marks.append("ending")
	if choice == "release":
		Fishing.take_fish(farm, who, str(farm.downstream_state.old_one.fish))
		farm.add_credits(release_pay())
	farm.downstream_changed.emit()
	return ""


## A guest keeps its own copy of its bag: once the host says the fish went back, it leaves that too.
static func guest_synced(farm: Node) -> void:
	if FarmCommands.guest and farm.downstream_state.ending == "release" and farm.downstream_state.old_one.player == farm.local_player_id:
		Fishing.take_fish(farm, farm.local_player_id, str(farm.downstream_state.old_one.fish))


# --- What the talk shows ------------------------------------------------------

## Rick's line for where the story is: "" before the first quest is offered.
static func now_line(farm: Node) -> String:
	if not farm.quest_state.has(QUESTS[0]):
		return ""
	var next: String = next_mark(farm)
	return line("now_done") if next == "" else line("now_" + next)


## What `who` can say to Rick now, as rows {id, text, reply, action, args}. A row with no action
## asks nothing of the farm: Rick only reads the panel out.
static func topics(farm: Node, who: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mark: String in TOLD:
		if can_tell(farm, mark):
			var key: String = "tap_running" if mark == "tap" and WaterPlant.running(farm) else mark
			out.append(_row(mark, line("ask_" + mark), line("reply_" + key), &"downstream_talk", [mark]))
	if can_choose_water(farm):
		for dest: String in DESTS:
			if farm.downstream_state.first_water != dest:
				out.append(_row(dest, line("ask_water_" + dest), line("reply_water_" + dest), &"downstream_water", [dest]))
	for choice: String in old_one_choices(farm, who):
		out.append(_row(choice, line("ask_" + choice), line("reply_" + choice), &"downstream_old_one", [choice]))
	if river_clean(farm):
		out.append(_row("clean", line("ask_clean"), line("reply_clean"), &"", []))
	if has_mark(farm, "panel"):
		out.append(_row("read", line("ask_read"), panel_line(farm), &"", []))
	return out


static func _row(id: String, text: String, said: String, action: StringName, args: Array) -> Dictionary:
	return {"id": id, "text": text, "reply": said, "action": action, "args": args}


## Rick reads the panel out: only what anyone at the panel can see.
static func panel_line(farm: Node) -> String:
	var plant: Dictionary = WaterPlant.view(farm).plant
	var said: String = line("read_line") % [SP811.number(maxf(RiverPump.meter_lpm(farm), 0.0), 1),
		SP811.number(float((plant.filter as Dictionary).get("gauge", 0.0)), 1),
		SP811.number(float((plant.level as Dictionary).get("shown", 0.0)), 1)]
	return said + " " + line("read_check" if has_mark(farm, "range_told") else "read_trust")


## The line for the pump's and plant's screens: with nobody else on the farm to stand at the
## panel, Rick does. "" with company, or before Rick's quests.
static func solo_line(farm: Node) -> String:
	if farm.players_present().size() > 1 or not farm.quest_state.has(QUESTS[1]):
		return ""
	return panel_line(farm)


# --- Saves --------------------------------------------------------------------

static func problem(raw: Variant) -> String:
	var blank: Dictionary = clean()
	if not MaybeCase._matches(raw, blank) or not MaybeCase._matches(raw.old_one, blank.old_one):
		return "'downstream_state' has the wrong keys or types."
	var seen: Array[String] = []
	for mark: Variant in raw.marks:
		if not mark is String or not mark in ORDER or mark in seen:
			return "'downstream_state' has a bad list of marks."
		seen.append(mark)
	if not is_finite(raw.base_l) or raw.base_l < 0.0:
		return "'downstream_state' has a bad amount of water."
	if raw.lent and not "gauge" in seen:
		return "'downstream_state' has a loan nobody made."
	if (raw.first_water != "") != ("first_water" in seen) or (raw.first_water != "" and not raw.first_water in DESTS) \
			or ("delivered" in seen and raw.first_water == ""):
		return "'downstream_state' has a bad choice for the first water."
	if (raw.old_one.player != "") != ("old_one" in seen) or (raw.old_one.fish != "") != ("old_one" in seen):
		return "'downstream_state' has a bad Old One."
	if raw.old_one.fish != "" and not (raw.old_one.fish.begins_with("f") and raw.old_one.fish.substr(1).is_valid_int()):
		return "'downstream_state' has a bad Old One."
	if (raw.ending != "") != ("ending" in seen) or (raw.ending != "" and not raw.ending in ENDINGS) \
			or ("ending" in seen and not "old_one" in seen):
		return "'downstream_state' has a bad ending."
	return ""
