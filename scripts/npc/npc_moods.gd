class_name NpcMoods
extends RefCounted
## Farm-wide moods and each player's bond. All writes are on the host.

const IDS: Array[String] = ["bram", "lin", "kestrel", "tibby", "roz", "rill", "ondine", "nana", "bunting", "fizz", "otto", "pru", "odile", "merritt", "aurelia", "hester", "desmond", "ilse", "noor", "mungo", "winifred", "alf", "imogen", "marit", "ravi", "delphine", "lowell"]
const PLAYER_EVENTS: Array[String] = ["talk", "choice", "gift", "trade", "sale", "repair", "purchase", "calibration", "quest_done", "quest_declined", "quest_ignored", "case_wrong", "stake_off"]
const WORLD_EVENTS: Array[String] = ["storm", "flare", "season", "harvest", "rescue", "npc_mood"]
const TARGETED: Array[String] = ["talk", "choice", "gift", "quest_done", "quest_declined", "quest_ignored", "case_wrong", "stake_off"]
const MEMORY_KINDS: Array[String] = ["gift_liked", "gift_disliked", "quest_done", "quest_declined", "quest_ignored"]
const GIFTS: Array[String] = ["liked", "neutral", "disliked"]
## A bond's "fired" stamp for a thing this player has given this character: this and its id, with
## the day of the last time. It is how the gift list can say how it went.
const GAVE: String = "gave:"
const EVERYDAY: StringName = &"everyday_talk"
const MAX_GAIN: int = 10
const MAX_MEMORY: int = 6


static func definition(npc_id: String) -> Dictionary:
	if npc_id not in IDS:
		return {}
	var raw: Variant = DataManager.get_raw(StringName("character_" + npc_id))
	return raw if raw is Dictionary else {}


## Keep the same shuffle each round so even the last and first lines differ.
## Only the day advances. Neither looking again nor joining late needs a saved draw.
static func daily_line(world: int, day: int, npc_id: String, mood: String, lines: Array, friend_lines: Array = []) -> String:
	var pool: Array = friend_lines + lines
	if pool.is_empty():
		return ""
	_shuffle(pool, hash([world, npc_id, mood, not friend_lines.is_empty()]))
	return pool[posmod(day, pool.size())]


static func _shuffle(pool: Array, key: int) -> void:
	for i: int in range(pool.size() - 1, 0, -1):
		var j: int = posmod(hash([key, i]), i + 1)
		var swap: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = swap


static func _fields(raw: Variant, required: Array, optional: Array = []) -> String:
	if not raw is Dictionary:
		return "must be an object"
	for key: Variant in raw:
		if key not in required and key not in optional:
			return "unknown key '%s'" % str(key)
	for key: String in required:
		if not raw.has(key):
			return "missing '%s'" % key
	return ""


static func _text(raw: Variant) -> bool:
	return raw is String and not raw.strip_edges().is_empty()


static func _number(raw: Variant, low: float, high: float) -> bool:
	return (raw is int or raw is float) and is_finite(float(raw)) and raw >= low and raw <= high


static func _whole(raw: Variant, low: int, high: int) -> bool:
	return _number(raw, low, high) and floor(float(raw)) == float(raw)


static func _lines(raw: Variant) -> bool:
	return raw is Array and not raw.is_empty() and raw.all(func(line: Variant) -> bool: return _text(line))


## A writer-facing error, or an empty string for a valid character file.
static func problem(character: Variant) -> String:
	var issue: String = _fields(character, ["id", "name", "role", "normal_mood", "drift", "moods", "daily", "triggers", "choices", "gifts", "friend_at", "memory_lines", "quests"], ["_note", "leaving_line", "errand_lines", "stages", "after"])
	if issue != "":
		return issue
	if character.has("leaving_line") and not _text(character["leaving_line"]):
		return "leaving_line must be non-empty text"
	if character.has("errand_lines"):
		issue = _fields(character["errand_lines"], ["fetch", "fit"])
		if issue != "":
			return "errand_lines: " + issue
		if not _text(character["errand_lines"]["fetch"]) or not _text(character["errand_lines"]["fit"]):
			return "errand_lines: fetch and fit must be non-empty text"
	if character.has("after"):
		issue = _after_problem(character["after"])
		if issue != "":
			return "after: " + issue
	if character.has("stages"):
		if not character["stages"] is Dictionary:
			return "stages must be an object"
		for stage_key: Variant in character["stages"]:
			if not _text(stage_key) or not _text(character["stages"][stage_key]):
				return "stages must map stage names to non-empty text"
	if character["id"] not in IDS:
		return "id must be a known character id"
	for field: String in ["name", "role", "normal_mood"]:
		if not _text(character[field]):
			return "%s must be non-empty text" % field
	if character.has("_note") and not _text(character["_note"]):
		return "_note must be text"
	if not _whole(character["drift"], 1, 100):
		return "drift must be a whole number from 1 to 100"
	if not _whole(character["friend_at"], 0, 100):
		return "friend_at must be a whole number from 0 to 100"
	var moods: Variant = character["moods"]
	if not moods is Dictionary or moods.size() < 2 or moods.size() > 6 or not moods.has(character["normal_mood"]):
		return "moods must have 2 to 6 entries including normal_mood"
	for id: Variant in moods:
		var mood: Variant = moods[id]
		issue = _fields(mood, ["label", "icon", "reason", "price_scale", "lines", "friend_lines"])
		if issue != "":
			return "mood '%s': %s" % [id, issue]
		if not _text(id):
			return "mood ids must be non-empty text"
		for field: String in ["label", "icon", "reason"]:
			if not _text(mood[field]):
				return "mood '%s': %s must be non-empty text" % [id, field]
		if not _number(mood["price_scale"], 0.95, 1.05):
			return "mood '%s': price_scale must be from 0.95 to 1.05" % id
		for field: String in ["lines", "friend_lines"]:
			if not _lines(mood[field]):
				return "mood '%s': %s needs at least one line of text" % [id, field]
	for field: String in ["daily", "choices", "triggers", "quests"]:
		if not character[field] is Array:
			return "%s must be a list" % field
	var chances: int = 0
	for row: Variant in character["daily"]:
		issue = _fields(row, ["mood", "chance", "strength", "reason"])
		if issue != "":
			return "daily: " + issue
		issue = _mood_change_problem(row, moods)
		if issue != "":
			return "daily: " + issue
		if not _whole(row["chance"], 0, 100):
			return "daily chance must be a whole number from 0 to 100"
		chances += int(row["chance"])
	if chances > 100:
		return "daily chances add up to more than 100"
	var choice_ids: Array[String] = []
	for row: Variant in character["choices"]:
		issue = _fields(row, ["id", "text", "replies", "moods", "min_friendship"])
		if issue != "":
			return "choice: " + issue
		if not _text(row["id"]) or row["id"] in choice_ids or not _text(row["text"]):
			return "choice needs a unique id and non-empty text"
		choice_ids.append(row["id"])
		if not row["replies"] is Dictionary or not row["replies"].has(character["normal_mood"]):
			return "choice '%s': replies needs the normal mood fallback" % row["id"]
		for id: Variant in row["replies"]:
			if not moods.has(id) or not _text(row["replies"][id]):
				return "choice '%s': unknown mood or empty reply '%s'" % [row["id"], id]
		if not row["moods"] is Array or not row["moods"].all(func(id: Variant) -> bool: return moods.has(id)):
			return "choice '%s': moods must be a list of known mood ids" % row["id"]
		if not _whole(row["min_friendship"], 0, 100):
			return "choice '%s': min_friendship must be a whole number from 0 to 100" % row["id"]
	for row: Variant in character["triggers"]:
		issue = _fields(row, ["on", "mood", "strength", "friendship", "reason"], ["is", "npc"])
		if issue != "":
			return "trigger: " + issue
		issue = _mood_change_problem(row, moods)
		if issue == "":
			issue = _trigger_problem(row, character["id"], choice_ids)
		if issue != "":
			return "trigger '%s': %s" % [row["on"], issue]
	issue = _fields(character["gifts"], ["liked", "disliked", "replies"], ["dishes"])
	if issue != "":
		return "gifts: " + issue
	var gifts: Dictionary = character["gifts"]
	var seen: Array = []
	for kind: String in ["liked", "disliked"]:
		if not gifts[kind] is Array:
			return "gifts/%s must be a list of crop ids" % kind
		for crop: Variant in gifts[kind]:
			if not _text(crop) or not DataManager.has_record(&"crops", StringName(crop)) or crop in seen:
				return "gifts/%s: unknown or repeated crop id '%s'" % [kind, crop]
			seen.append(crop)
	issue = _text_map_problem(gifts["replies"], GIFTS)
	if issue != "":
		return "gifts/replies: " + issue
	issue = _dishes_problem(gifts.get("dishes", { "liked": {}, "disliked": {}, "neutral": "None" }))
	if issue != "":
		return "gifts/dishes: " + issue
	issue = _text_map_problem(character["memory_lines"], MEMORY_KINDS)
	if issue != "":
		return "memory_lines: " + issue
	var quest_ids: Array = []
	for quest: Variant in character["quests"]:
		if not quest is Dictionary:
			return "quests must contain quest objects"
		var id: Variant = quest.get("id")
		if not _text(id) or id in quest_ids or id in DataManager.base_quest_ids:
			return "quests: missing or duplicate id '%s'" % str(id)
		quest_ids.append(id)
		for other: String in IDS:
			if other == character["id"]:
				continue
			var other_quests: Variant = definition(other).get("quests", [])
			if other_quests is Array:
				for row: Variant in other_quests:
					if row is Dictionary and row.get("id") == id:
						return "quests: duplicate id '%s' in %s" % [id, other]
		if quest.get("giver") != character["id"]:
			return "quest '%s': giver must be %s" % [id, character["id"]]
		if quest.get("accept") != true or not _text(quest.get("title")) or quest.get("kind") not in ["story", "lab", "personal"]:
			return "quest '%s': needs accept true, a title and a valid kind" % id
		issue = QuestEngine.data_problem(quest, character)
		if issue != "":
			return "quest '%s': %s" % [id, issue]
		var gate_sets: Array = [quest.get("gates", {})]
		gate_sets.append_array(quest.get("any_gate", []))
		for gates: Dictionary in gate_sets:
			for key: String in gates:
				if key not in ["mood", "friendship", "lab_level", "lab_gate", "band", "credibility", "skill", "total_level", "quest_points", "quest_done", "found_blocks"]:
					return "quest '%s': unknown gate %s" % [id, key]
				if key in ["lab_level", "credibility", "total_level", "quest_points", "found_blocks"] and not _whole(gates[key], 0, 2147483647):
					return "quest '%s': invalid numeric gate %s" % [id, key]
				if key == "skill":
					var skill: Variant = gates[key]
					if _fields(skill, ["id", "level"]) != "" or not DataManager.has_record(&"skills", str(skill["id"]), "skills") or not _whole(skill["level"], 1, 99):
						return "quest '%s': invalid skill gate" % id
		for step: Dictionary in quest["steps"]:
			if step.get("check") not in QuestEngine.CHECKS or not _text(step.get("text")):
				return "quest '%s': step needs a known check and text" % id
			if step.has("at_least") and not _whole(step["at_least"], 1, 2147483647):
				return "quest '%s': invalid step at_least" % id
			if step.get("check") == "counter":
				var counter: Variant = step.get("counter")
				if not _text(counter):
					return "quest '%s': counter step needs a counter" % id
				if counter not in [QuestEngine.SOLD_IN_SPEC, QuestEngine.SURVEY_WEIGHINGS, QuestEngine.LAY_FRONTIER_MOSS, QuestEngine.BLOCKS_FOUND] and not counter.ends_with("*") and not DataManager.has_record(&"skills", counter, "xp_sources"):
					return "quest '%s': unknown counter %s" % [id, counter]
			if step.get("check") == "count" and step.get("log") not in QuestEngine.LOGS:
				return "quest '%s': unknown count log" % id
			if step.get("check") == "stat_at_least" and step.get("stat") not in QuestEngine.STATS:
				return "quest '%s': unknown stat" % id
			if step.get("check") == "flag" and step.get("flag") not in QuestEngine.FLAGS + ["oirm_account"]:
				return "quest '%s': unknown flag" % id
			if step.get("check") == "state_is" and step.get("state") not in QuestEngine.STATES:
				return "quest '%s': unknown state" % id
		for key: String in quest.get("rewards", {}):
			var reward: Variant = quest["rewards"][key]
			if key in ["credits", "lab_xp", "quest_points", "xp_certificate"] or key.begins_with("xp_"):
				if key.begins_with("xp_") and key != "xp_certificate" and QuestEngine._reward_skill(key) == "":
					return "quest '%s': unknown skill reward %s" % [id, key]
				if not _whole(reward, 0, 2147483647):
					return "quest '%s': invalid reward %s" % [id, key]
			elif key == "phone":
				if not _text(reward):
					return "quest '%s': invalid reward phone" % id
			elif key not in ["decor", "keepsake", "one_use", "shuttle_license", "mine_gate", "intrinsic_standard"] and not key.begins_with("pet_") and not key.begins_with("recipe_"):
				return "quest '%s': unknown reward %s" % [id, key]
	return ""


## Character quests are indexed one file at a time. A later file can still be the giver.
static func _known_quest(id: String) -> bool:
	if id in DataManager.base_quest_ids:
		return true
	for npc: String in IDS:
		var quests: Variant = definition(npc).get("quests", [])
		if quests is Array:
			for quest: Variant in quests:
				if quest is Dictionary and quest.get("id") == id:
					return true
	return false


static func _after_problem(entries: Variant) -> String:
	if not entries is Array:
		return "must be a list"
	for entry: Variant in entries:
		var issue: String = _fields(entry, ["quest", "lines"], ["stage"])
		if issue != "":
			return issue
		if not _text(entry.quest) or not _known_quest(entry.quest):
			return "unknown quest '%s'" % str(entry.quest)
		if entry.has("stage"):
			var rule: SideRules = SideCase.rules(entry.quest)
			if rule == null or not _text(entry.stage) or entry.stage not in rule.stages():
				return "quest '%s' has no side stage '%s'" % [entry.quest, str(entry.stage)]
		if not _lines(entry.lines):
			return "quest '%s' needs at least one line and only non-empty text" % entry.quest
	return ""


static func _reached(farm: Node, entry: Dictionary, who: String) -> bool:
	if QuestEngine.is_done(farm, entry.quest, who):
		return true
	if not entry.has("stage"):
		return false
	var rules := SideCase.rules(entry.quest)
	if rules == null:
		return false
	var order: Array[String] = rules.stages()
	var wanted: int = order.find(entry.stage)
	return wanted >= 0 and order.find(farm.side_state.get(entry.quest, {}).get("stage", "")) >= wanted


## A quiet day doesn't spend a line, even when the pool has a multiple of three.
static func after_line(farm: Node, npc_id: String, who: String, day: int) -> String:
	var slot: int = day + posmod(hash([farm.world_seed, npc_id]), 3)
	if posmod(slot, 3) == 2:
		return ""
	var pool: Array = []
	for entry: Dictionary in definition(npc_id).get("after", []):
		if _reached(farm, entry, who):
			pool.append_array(entry.lines)
	@warning_ignore("integer_division")
	var turn: int = slot - slot / 3
	return daily_line(farm.world_seed, turn, npc_id, "after", pool)


# --- Small talk on the story pages (slice 1080) ----------------------------------------

## What `id` of data/everyday_talk.json says on `day`: the lines their own page already has (`said`)
## and the ones in that file, in one shuffle. Every line keeps its place in the round whether or not it
## can be heard yet, and a line that can't has the same stand-in every time. So a finished quest or a new
## season moves nothing else, and nobody says again what they said a few days ago. Nothing is saved.
static func everyday_line(farm: Node, id: String, day: int, said: Array) -> String:
	var talk: Array = []
	for line: Variant in said:
		talk.append({"line": str(line), "always": true, "now": true})
	for entry: Dictionary in DataManager.get_value(EVERYDAY, id, []):
		var always: bool = not entry.has("quest") and not entry.has("season")
		var now: bool = str(entry.get("season", Weather.season_for_day(day))) == str(Weather.season_for_day(day)) \
				and (not entry.has("quest") or _reached(farm, entry, farm.local_player_id))
		for line: String in entry["lines"]:
			talk.append({"line": line, "always": always, "now": now})
	if talk.is_empty():
		return ""
	# A round of two seasons comes back to the same days of the year each time, so a line of one season could be
	# left out for good. One more seat, where a stand-in speaks, moves it on.
	if talk.size() % (EnvScatter.SEASON_DAYS * 2) == 0:
		talk.append({"line": "", "always": false, "now": false})
	_shuffle(talk, hash([farm.world_seed, id, "everyday"]))
	var turn: int = posmod(day, talk.size())
	if not talk[turn].now:
		turn = _stand_in(talk, turn)
	return "" if turn < 0 else str(talk[turn].line)


## The place of the line heard at `turn` while its own can't be: one that is always in the round, as far
## as can be from every other turn it is heard on. -1 when no line is always there.
static func _stand_in(talk: Array, turn: int) -> int:
	var heard: Dictionary[int, Array] = {}
	for i: int in talk.size():
		if talk[i].always:
			heard[i] = [i]
	if heard.is_empty():
		return -1
	for i: int in talk.size():
		if talk[i].always:
			continue
		var best: int = -1
		var most: int = -1
		for line: int in heard:
			var gap: int = talk.size()
			for at: int in heard[line]:
				gap = mini(gap, mini(posmod(i - at, talk.size()), posmod(at - i, talk.size())))
			if gap > most:
				most = gap
				best = line
		heard[best].append(i)
		if i == turn:
			return best
	return -1


static func _text_map_problem(raw: Variant, keys: Array) -> String:
	var issue: String = _fields(raw, keys)
	if issue != "":
		return issue
	for key: String in keys:
		if not _text(raw[key]):
			return "%s must be non-empty text" % key
	return ""


## Cooked dishes: { "liked": { recipe id: reply }, "disliked": the same, "neutral": reply to any other }.
static func _dishes_problem(raw: Variant) -> String:
	var issue: String = _fields(raw, ["liked", "disliked", "neutral"])
	if issue != "":
		return issue
	if not _text(raw["neutral"]):
		return "neutral must be non-empty text"
	for kind: String in ["liked", "disliked"]:
		if not raw[kind] is Dictionary:
			return "%s must map recipe ids to replies" % kind
		for id: Variant in raw[kind]:
			if not _text(id) or Cooking.recipe(id).is_empty() or (kind == "disliked" and raw["liked"].has(id)):
				return "%s: unknown or repeated recipe id '%s'" % [kind, id]
			if not _text(raw[kind][id]):
				return "%s: '%s' needs a reply" % [kind, id]
	return ""


static func _mood_change_problem(row: Dictionary, moods: Dictionary) -> String:
	if not moods.has(row["mood"]):
		return "unknown mood '%s'" % str(row["mood"])
	if not _whole(row["strength"], 0, 100):
		return "strength must be a whole number from 0 to 100"
	if not _text(row["reason"]):
		return "reason must be non-empty text"
	return ""


static func _trigger_problem(row: Dictionary, npc_id: String, choices: Array[String]) -> String:
	var on: Variant = row["on"]
	if on not in PLAYER_EVENTS and on not in WORLD_EVENTS:
		return "unknown event '%s'" % str(on)
	if not _whole(row["friendship"], -100, 100):
		return "friendship must be a whole number from −100 to 100"
	if on in WORLD_EVENTS and row["friendship"] != 0:
		return "world events must have friendship 0"
	var values: Array = [""]
	match on:
		"calibration": values = ["good", "poor"]
		"gift": values = GIFTS
		"choice": values = choices
		"season": values = EnvScatter.SEASONS
		"npc_mood":
			var other: Variant = row.get("npc")
			if other not in IDS or other == npc_id:
				return "npc must name a different character"
			var other_moods: Variant = definition(other).get("moods", {})
			values = other_moods.keys() if other_moods is Dictionary else []
	if row.has("npc") and on != "npc_mood":
		return "npc is only used by npc_mood"
	if row.get("is", "") not in values:
		return "is must be one of %s" % str(values)
	return ""


static func _normal(character: Dictionary) -> Dictionary:
	var mood: String = character["normal_mood"]
	return {"mood": mood, "strength": 0, "reason": character["moods"][mood]["reason"], "fired": {}}


## Read-only view, including the implicit normal mood of an old or new farm.
static func view(farm: Node, npc_id: String) -> Dictionary:
	var character: Dictionary = definition(npc_id)
	if character.is_empty():
		return {}
	var state: Dictionary = farm.npc_moods.get(npc_id, _normal(character))
	var mood: Dictionary = character["moods"][state["mood"]]
	return {"mood": state["mood"], "label": mood["label"], "icon": mood["icon"], "reason": state["reason"], "strength": state["strength"]}


## The player's saved bond, or its default. Use create only from host actions.
static func bond(farm: Node, npc_id: String, player_id: String, create: bool = false) -> Dictionary:
	var initial: Dictionary = {"friendship": 0, "day": -1, "gained": 0, "fired": {}, "memory": [], "offer": {}, "declined": {}}
	if create and not FarmCommands.guest:
		return farm.npc_bonds.get_or_add(player_id, {}).get_or_add(npc_id, initial)
	return farm.npc_bonds.get(player_id, {}).get(npc_id, initial)


## Choices that can currently be offered to this player.
static func available_choices(farm: Node, npc_id: String, player_id: String) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	var character: Dictionary = definition(npc_id)
	if character.is_empty():
		return choices
	var mood: String = view(farm, npc_id)["mood"]
	var friendship: int = int(bond(farm, npc_id, player_id)["friendship"])
	for choice: Dictionary in character["choices"]:
		if (choice["moods"].is_empty() or mood in choice["moods"]) and friendship >= int(choice["min_friendship"]):
			choices.append(choice)
	return choices


## Slice 443: what this character says instead of small talk while this player's own tractor will
## not start: where the part is, then what to do with it. "" once it runs, or with no such lines.
static func errand_line(farm: Node, npc_id: String, who: String) -> String:
	var lines: Dictionary = definition(npc_id).get("errand_lines", {})
	if lines.is_empty() or farm.tractor_lock_for(who) == "":
		return ""
	return str(lines["fetch" if farm.tractor_job <= GameState.TRACTOR_JOB_PICK_UP else "fit"])


## Read the first currently available explicit quest for this character. None while their errand
## line is up: one thing at a time, and the first quests need the dome, which needs the tractor.
static func offer(farm: Node, npc_id: String, who: String) -> Dictionary:
	if npc_id not in IDS or who == "" or who == GameState.MANAGER_ID or farm.robots.has(who) or errand_line(farm, npc_id, who) != "":
		return {}
	for quest: Dictionary in QuestEngine.quests():
		if quest.get("giver") == npc_id and quest.get("accept", false) and _offer_holds(farm, quest, who, GameClock.get_day_index()):
			return quest
	return {}


static func _offer_holds(farm: Node, quest: Dictionary, who: String, day: int) -> bool:
	var id: String = quest["id"]
	var own: Dictionary = bond(farm, quest["giver"], who)
	var present: Array[String] = [who]
	return QuestEngine.is_sound(quest) and not farm.player_quest_state.get(who, {}).has(id) and int(own["declined"].get(id, -1)) != day and QuestEngine.is_offered(farm, quest, present, who)


static func offer_seen(farm: Node, npc_id: String, who: String) -> void:
	if FarmCommands.guest:
		return
	var quest: Dictionary = offer(farm, npc_id, who)
	if quest.is_empty():
		return
	var own: Dictionary = bond(farm, npc_id, who, true)
	own["offer"] = {"id": quest["id"], "day": GameClock.get_day_index()}
	farm.npc_moods_changed.emit()


static func answer_offer(farm: Node, quest_id: String, who: String, accept: bool) -> String:
	if FarmCommands.guest:
		return "Only the host can record quest answers."
	var quest: Dictionary = DataManager.get_record(QuestEngine.TABLE, quest_id, QuestEngine.SECTION)
	var npc_id: String = str(quest.get("giver", ""))
	if offer(farm, npc_id, who).get("id", "") != quest_id or quest_id == "":
		return "That quest is not available."
	var own: Dictionary = bond(farm, npc_id, who, true)
	if own["offer"].get("id") == quest_id:
		own["offer"] = {}
	if accept:
		QuestEngine.accept_offer(farm, quest, who)
	else:
		own["declined"][quest_id] = GameClock.get_day_index()
		event(farm, "quest_declined", "", who, npc_id)
	farm.npc_moods_changed.emit()
	return ""


## Decide all lapses before their reactions can change another offer's gates.
static func _expire_offers(farm: Node, day: int) -> void:
	var ignored: Array[Array] = []
	for who: String in farm.npc_bonds:
		for npc_id: String in farm.npc_bonds[who]:
			var own: Dictionary = bond(farm, npc_id, who)
			var seen: Dictionary = own["offer"]
			if seen.is_empty() or int(seen["day"]) >= day:
				continue
			var id: String = seen["id"]
			var quest: Dictionary = DataManager.get_record(QuestEngine.TABLE, id, QuestEngine.SECTION)
			if quest.is_empty() or farm.player_quest_state.get(who, {}).has(id) or int(own["declined"].get(id, -1)) >= int(seen["day"]):
				own["offer"] = {}
			elif not _offer_holds(farm, quest, who, day):
				own["offer"] = {}
				ignored.append([who, npc_id])
	for pair: Array in ignored:
		_event(farm, "quest_ignored", "", pair[0], pair[1], day)


static func gifted_today(farm: Node, npc_id: String, player_id: String) -> bool:
	return int(bond(farm, npc_id, player_id)["fired"].get("gift", -1)) == GameClock.get_day_index()


## What this character makes of a crop, a dish or a cut gem: "liked", "neutral" or "disliked".
## A gem is never disliked.
static func gift_kind(npc_id: String, item_id: String) -> String:
	var gem: String = GemGifts.gem_of(item_id)
	if gem != "":
		return GemGifts.kind(npc_id, gem)
	var gifts: Dictionary = definition(npc_id)["gifts"]
	var dishes: Dictionary = gifts.get("dishes", {})
	for kind_name: String in ["liked", "disliked"]:
		if item_id in gifts[kind_name] or item_id in dishes.get(kind_name, {}):
			return kind_name
	return "neutral"


## What they say to it. A dish has a line of its own, and so does each gem a person likes.
static func gift_reply(npc_id: String, item_id: String) -> String:
	var gem: String = GemGifts.gem_of(item_id)
	if gem != "":
		return GemGifts.line(npc_id, gem)
	var gifts: Dictionary = definition(npc_id)["gifts"]
	var kind_name: String = gift_kind(npc_id, item_id)
	if gifts.has("dishes") and not Cooking.recipe(item_id).is_empty():
		return gifts["dishes"]["neutral"] if kind_name == "neutral" else gifts["dishes"][kind_name][item_id]
	return gifts["replies"][kind_name]


## How it went when this player gave them this before, or "" if they never have.
## A gem is remembered by its id, so a later stone of the same gem still knows.
static func gift_known(farm: Node, npc_id: String, item_id: String, player_id: String) -> String:
	return gift_kind(npc_id, item_id) if bond(farm, npc_id, player_id)["fired"].has(GAVE + GemGifts.remembered(item_id)) else ""


static func record_gift(farm: Node, npc_id: String, item_id: String, player_id: String) -> void:
	if FarmCommands.guest:
		return
	var fired: Dictionary = bond(farm, npc_id, player_id, true)["fired"]
	fired["gift"] = GameClock.get_day_index()
	fired[GAVE + GemGifts.remembered(item_id)] = GameClock.get_day_index()
	if not event(farm, "gift", gift_kind(npc_id, item_id), player_id, npc_id):
		# Even a gift without a matching trigger must sync the daily stamp.
		farm.npc_moods_changed.emit()


static func price_scale(farm: Node, npc_id: String) -> float:
	var character: Dictionary = definition(npc_id)
	if character.is_empty():
		return 1.0
	var mood: String = view(farm, npc_id)["mood"]
	return clampf(float(character["moods"][mood]["price_scale"]), 0.95, 1.05)


static func _move(state: Dictionary, character: Dictionary, row: Dictionary) -> void:
	var old: int = int(state["strength"])
	var old_mood: String = state["mood"]
	var amount: int = int(row["strength"])
	var normal: String = character["normal_mood"]
	var target: String = row["mood"]
	var strength: int = old
	var mood: String = old_mood
	if target == normal:
		strength = maxi(0, old - amount)
	elif target == old_mood:
		strength = mini(100, old + amount)
	else:
		strength = old - amount
		if strength < 0:
			mood = target
			strength = -strength
	if strength == 0:
		mood = normal
	if mood != old_mood or strength != old:
		state["mood"] = mood
		state["strength"] = strength
		state["reason"] = row["reason"]


static func _apply_trigger(farm: Node, character: Dictionary, row: Dictionary, key: String, day: int, player_id: String) -> bool:
	var npc_id: String = character["id"]
	var state: Dictionary = farm.npc_moods.get_or_add(npc_id, _normal(character))
	var changed: bool = false
	# Both episodes can happen today. Only the mood follows each turn (slice 376; Roz's stakes, slice 381).
	var turns: Array = {"tibby": ["case_wrong", "quest_done"], "roz": ["stake_off", "quest_done"], "rill": ["quest_done"], "ondine": ["quest_done"], "nana": ["quest_done"], "bunting": ["quest_done"], "fizz": ["quest_done"], "otto": ["quest_done"], "pru": ["quest_done"]}.get(npc_id, [])
	var case_change: bool = row["on"] in turns and state["mood"] != row["mood"]
	if case_change or int(state["fired"].get(key, -1)) != day:
		state["fired"][key] = day
		if case_change:
			state["strength"] = 0
		_move(state, character, row)
		changed = true
	if player_id == "" or int(row["friendship"]) == 0:
		return changed
	var own: Dictionary = bond(farm, npc_id, player_id, true)
	if int(own["fired"].get(key, -1)) == day:
		return changed
	own["fired"][key] = day
	var points: int = int(row["friendship"])
	if points > 0 and row["on"] in ["talk", "gift"]:
		points = farm.social_gain(points, day, player_id)
	add_friendship(own, points, day)
	return true


static func add_friendship(own: Dictionary, delta: int, day: int) -> void:
	if int(own["day"]) != day:
		own["day"] = day
		own["gained"] = 0
	if delta > 0:
		delta = mini(delta, MAX_GAIN - int(own["gained"]))
	var before: int = int(own["friendship"])
	own["friendship"] = clampi(before + delta, 0, 100)
	own["gained"] = int(own["gained"]) + maxi(0, int(own["friendship"]) - before)


## Record each memory kind at most once per day. Newest entries are last.
static func _remember(farm: Node, npc_id: String, who: String, kind: String, day: int) -> bool:
	if kind not in MEMORY_KINDS or who == "":
		return false
	var own: Dictionary = bond(farm, npc_id, who, true)
	var memory: Array = own["memory"]
	for row: Dictionary in memory:
		if row["kind"] == kind and int(row["day"]) == day:
			return false
	memory.append({"day": day, "kind": kind})
	if memory.size() > MAX_MEMORY:
		memory.pop_front()
	return true


## Host event entry point. Empty is_value for unqualified events. Only dawn
## evaluates npc_mood, because it needs the source character as well as its mood.
static func event(farm: Node, event_name: String, is_value: String, player_id: String, only_npc: String = "") -> bool:
	if FarmCommands.guest or event_name == "npc_mood" or (event_name not in PLAYER_EVENTS and event_name not in WORLD_EVENTS):
		return false
	if event_name in TARGETED and only_npc not in IDS:
		return false
	if only_npc != "" and only_npc not in IDS:
		return false
	var who: String = player_id
	if event_name in WORLD_EVENTS or who == GameState.MANAGER_ID or farm.robots.has(who):
		who = ""
	if _event(farm, event_name, is_value, who, only_npc, GameClock.get_day_index()):
		farm.npc_moods_changed.emit()
		return true
	return false


static func _event(farm: Node, event_name: String, is_value: String, who: String, only_npc: String, day: int) -> bool:
	var changed: bool = false
	for npc_id: String in IDS:
		if only_npc != "" and npc_id != only_npc:
			continue
		var character: Dictionary = definition(npc_id)
		if character.is_empty():
			continue
		var triggers: Array = character["triggers"]
		for index: int in triggers.size():
			var row: Dictionary = triggers[index]
			if row["on"] == event_name and row.get("is", "") == is_value:
				changed = _apply_trigger(farm, character, row, str(index), day, who) or changed
		var kind: String = "gift_" + is_value if event_name == "gift" else event_name
		changed = _remember(farm, npc_id, who, kind, day) or changed
	return changed


## Drift, daily roll, dawn weather and season events, then reactions to the
## snapshot of everyone else's mood. No draws from the farm's RNG.
static func dawn(farm: Node, day: int) -> void:
	if FarmCommands.guest:
		return
	for npc_id: String in IDS:
		var character: Dictionary = definition(npc_id)
		if character.is_empty():
			continue
		var state: Dictionary = farm.npc_moods.get_or_add(npc_id, _normal(character))
		state["strength"] = maxi(0, int(state["strength"]) - int(character["drift"]))
		if state["strength"] == 0:
			var normal: Dictionary = _normal(character)
			state.merge({"mood": normal["mood"], "reason": normal["reason"]}, true)
			var roll: int = QuestEngine.daily_roll(int(farm.world_seed), day, npc_id) % 100
			for row: Dictionary in character["daily"]:
				roll -= int(row["chance"])
				if roll < 0:
					_move(state, character, row)
					break
	if Weather.storm_on(int(farm.world_seed), day):
		_event(farm, "storm", "", "", "", day)
	if day > 1 and Weather.season_for_day(day) != Weather.season_for_day(day - 1):
		_event(farm, "season", String(Weather.season_for_day(day)), "", "", day)
	var snapshot: Dictionary = {}
	for npc_id: String in IDS:
		snapshot[npc_id] = view(farm, npc_id).get("mood", "")
	for npc_id: String in IDS:
		var character: Dictionary = definition(npc_id)
		if character.is_empty():
			continue
		var triggers: Array = character["triggers"]
		for index: int in triggers.size():
			var row: Dictionary = triggers[index]
			if row["on"] == "npc_mood" and snapshot.get(row["npc"]) == row["is"]:
				_apply_trigger(farm, character, row, str(index), day, "")
	_expire_offers(farm, day)
	farm.npc_moods_changed.emit()


## Saved tables allow whole JSON floats. Clean them to ints after validation.
static func _stamps(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	for key: Variant in raw:
		if not _text(key) or not _whole(raw[key], 0, 2147483647):
			return false
	return true


static func moods_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "npc_moods must be an object"
	for npc_id: Variant in raw:
		if npc_id not in IDS:
			return "npc_moods has unknown character '%s'" % str(npc_id)
		var state: Variant = raw[npc_id]
		var issue: String = _fields(state, ["mood", "strength", "reason", "fired"])
		if issue != "":
			return "npc_moods/%s: %s" % [npc_id, issue]
		var character: Dictionary = definition(npc_id)
		if not character.get("moods", {}).has(state["mood"]):
			return "npc_moods/%s has an unknown mood" % npc_id
		if not _whole(state["strength"], 0, 100) or not _text(state["reason"]) or not _stamps(state["fired"]):
			return "npc_moods/%s has invalid strength, reason or fired history" % npc_id
	return ""


static func bonds_problem(raw: Variant, today: int = 2147483647, players: Array = []) -> String:
	if not raw is Dictionary:
		return "npc_bonds must be an object"
	for who: Variant in raw:
		if not _text(who) or who == GameState.MANAGER_ID or not raw[who] is Dictionary:
			return "npc_bonds has an invalid player"
		for npc_id: Variant in raw[who]:
			if npc_id not in IDS:
				return "npc_bonds has unknown character '%s'" % str(npc_id)
			var own: Variant = raw[who][npc_id]
			var issue: String = _fields(own, ["friendship", "day", "gained", "fired", "memory", "offer", "declined"], ["shown", "waved", "joked", "heard", "groan"])
			if issue != "":
				return "npc_bonds/%s/%s: %s" % [who, npc_id, issue]
			if not Jokes.valid(npc_id, own, today):
				return "Invalid joke history."
			if (own.has("waved") or own.has("joked")) and (raw.size() > GameState.MAX_KNOWN_GUESTS + 1
					or (not players.is_empty() and who not in players)):
				return "Unknown player in greeting history."
			if own.has("waved") and (not NpcRounds.has(npc_id) or not _whole(own.waved, 0, today)):
				return "Invalid wave history."
			var shown: Variant = own.get("shown", {})
			if not shown is Dictionary or shown.size() > ShowAndTell.MAX_SHOWN or not _stamps(shown):
				return "npc_bonds/%s/%s has invalid shown history" % [who, npc_id]
			var days: Dictionary = {}
			for key: String in shown:
				var day: int = int(shown[key])
				# Shape only: a key the data no longer has must not cost anyone their save.
				if not ShowAndTell.key_shaped(key) or days.has(day):
					return "npc_bonds/%s/%s has a malformed shown entry or repeated day" % [who, npc_id]
				days[day] = true
			if not _whole(own["friendship"], 0, 100) or not _whole(own["day"], -1, 2147483647) or not _whole(own["gained"], 0, MAX_GAIN):
				return "npc_bonds/%s/%s has invalid friendship, day or gained" % [who, npc_id]
			if not _stamps(own["fired"]) or not _stamps(own["declined"]):
				return "npc_bonds/%s/%s has invalid fired or declined history" % [who, npc_id]
			if not own["memory"] is Array or own["memory"].size() > MAX_MEMORY:
				return "npc_bonds/%s/%s has invalid memory list" % [who, npc_id]
			for row: Variant in own["memory"]:
				if _fields(row, ["day", "kind"]) != "" or not _whole(row["day"], 0, 2147483647) or row["kind"] not in MEMORY_KINDS:
					return "npc_bonds/%s/%s has an invalid memory" % [who, npc_id]
			var offer: Variant = own["offer"]
			if not offer is Dictionary or (not offer.is_empty() and (_fields(offer, ["id", "day"]) != "" or not _text(offer["id"]) or not _whole(offer["day"], 0, 2147483647))):
				return "npc_bonds/%s/%s has an invalid offer" % [who, npc_id]
	return ""


## Every number in these two save tables is a whole number by definition.
static func clean(raw: Variant) -> Variant:
	if raw is Dictionary:
		var out: Dictionary = {}
		for key: Variant in raw:
			out[key] = clean(raw[key])
		return out
	if raw is Array:
		var out: Array = []
		for value: Variant in raw:
			out.append(clean(value))
		return out
	return int(raw) if raw is float else raw
