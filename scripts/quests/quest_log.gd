class_name QuestLog
extends RefCounted
## What the QUESTS view lists (docs/design/quests_levels_story.md section 5.5,
## build step 7): a player's open quests, then the ones done.
##
## It reads the quests' data and what the farm keeps for them (quest_state, one
## player's entries of player_quest_state, the contract's run) and nothing else.
## A guest's copy of the farm has all of that from the host (FarmSync,
## quests_changed and credibility_changed), so a guest's list is the host's
## word: nothing here looks at a check, and the engine's update() is never run.

## The order of the list: by kind, then as the data file has them.
const KIND_ORDER: Array[String] = ["story", "lab", "personal", "first", "daily"]
## [PLACEHOLDER] The headings of the lists (section 5.5), by kind.
const SECTION_TITLES: Dictionary = { "story": "STORY", "lab": "LAB", "personal": "PERSONAL", "first": "NEW THINGS", "daily": "TODAY" }
## The last section: open rows whose kind is missing or not in KIND_ORDER.
const OTHER: String = "other"
const OTHER_TITLE: String = "OTHER"  # [PLACEHOLDER]
const OPEN: String = "open"
const DONE: String = "done"
## A step's `count_from` the view can show, and the key of `kept` it is read from.
const CONTRACT_RUN: String = "contract_run"
## How many done quests the view shows [PLACEHOLDER].
const DONE_SHOWN: int = 6


## { "open": rows, "done": rows } for one player. A row: id, kind, giver (as the
## phone names them), title, step (the first step not done, "" in a done row),
## have and need (need is 0 when the step has no count to show), day (the
## day it was done, -1 in an open row) and reward (short words of what the quest
## paid in a done row, "" in an open row).
##
## `farm_state` is quest_state, `own_state` the player's own entries and `kept`
## what the farm counts for a step with `count_from`: its name -> [have, need].
##
## No clock is read. The host takes a daily ask of another day out of the
## player's entries each morning, so the ask listed is the one accepted latest
## there: a guest whose clock runs a little behind or ahead of the host's
## around the morning still sees the ask the host says is today's.
##
## A quest is done by its entry's `done`, whatever steps the data has now: one
## finished before a step was added stays with the done. A quest the engine
## closed with nothing paid (is_closed) was never told to the player and is in
## neither list, the farm's or a player's own [ASSUMPTION].
##
## The phone asks for the open rows alone several times a second: without `with_done` the done
## rows are not written, which is most of the work on an old farm. `kept`'s "soil_left" may be a
## Callable, asked only when a step counts tilled soil.
static func build(quests: Array, farm_state: Dictionary, own_state: Dictionary, kept: Dictionary = {}, with_done: bool = true) -> Dictionary:
	var open: Array[Dictionary] = []
	var done: Array[Dictionary] = []
	var ask_day: int = latest_ask_day(quests, own_state)
	# One pass over all quests, not one for each kind.
	var by_kind: Dictionary[String, Array] = {}
	for quest: Variant in quests:
		if quest is Dictionary and quest.get("steps") is Array:
			by_kind.get_or_add(str(quest.get("kind", "")), []).append(quest)
	for kind: String in KIND_ORDER:
		for quest: Dictionary in by_kind.get(kind, []):
			if kind == "first" and not quest.get("first") is Dictionary:
				continue
			var own: bool = str(quest.get("scope", "")) == QuestEngine.SCOPE_PLAYER
			var entry: Variant = (own_state if own else farm_state).get(str(quest.get("id", "")))
			if not entry is Dictionary or not entry.get("steps_done") is Array:
				continue
			if kind == QuestEngine.KIND_DAILY and int(entry.get("accepted", -1)) != ask_day:
				continue
			if not with_done and int(entry.get("done", -1)) >= 0:
				continue
			var row: Dictionary = {
				"id": str(quest.get("id", "")), "kind": kind, "giver": QuestEngine.giver_name(quest),
				"title": str(quest.get("title", "")), "step": "", "have": 0, "need": 0, "day": int(entry.get("done", -1)), "reward": "",
			}
			var rewards: Dictionary = quest.rewards if quest.get("rewards") is Dictionary else {}
			if row["day"] >= 0:
				if not is_closed(quest, entry):
					row["reward"] = reward_text(_paid_rewards(quest, entry, rewards))
					done.append(row)
				continue
			var pay: int = int(rewards.get("credits", 0))
			row["pay"] = "%s CR" % SP811.integer(pay) if pay > 0 else reward_text(rewards)
			if row["pay"] == "":
				row["pay"] = "no pay"
			if quest.get("job") is Dictionary and quest.job.has("pay"):
				row["pay"] += " (bench job: %s CR)" % SP811.integer(int(quest.job.pay))
			var step: Dictionary = open_step(quest, entry)
			if step.is_empty():
				continue
			row["step"] = QuestEngine.step_text(step)
			if kind == "first":
				row.step = "%s %s" % [quest.get("offer_line", ""), row.step]
			if step.get("counter") == "till" and _soil_left(kept) == 0:
				row["step"] += " No new soil left: planting counts."
			if step.get(QuestEngine.PROMPT_KEY) is String:
				row["prompt"] = str(step[QuestEngine.PROMPT_KEY])
			var count: Array[int] = step_count(step, entry, kept)
			row["have"] = count[0]
			row["need"] = count[1]
			open.append(row)
	return { OPEN: open, DONE: done }


## The open rows as the view lists them: { "pinned": the pinned row or {},
## "sections": [{ "key", "title", "rows" }] } with the sections in KIND_ORDER
## (STORY, LAB, PERSONAL, NEW THINGS, TODAY), the rows in the order given, and a section with
## no row left out. The pinned row (when it is among `open_rows`) is taken out of
## its section and returned apart: the view puts it first, above the headings
## [ASSUMPTION]. Pure: the same rows give the same sections for a guest.
static func sections(open_rows: Array, pinned_id: String = "") -> Dictionary:
	var pinned: Dictionary = {}
	var by_kind: Dictionary = {}
	for row: Variant in open_rows:
		if not row is Dictionary:
			continue
		if pinned_id != "" and str(row.get("id", "")) == pinned_id and pinned.is_empty():
			pinned = row
			continue
		var kind: String = str(row.get("kind", ""))
		if not by_kind.has(kind):
			by_kind[kind] = []
		(by_kind[kind] as Array).append(row)
	var out: Array[Dictionary] = []
	for kind: String in KIND_ORDER:
		if by_kind.has(kind):
			out.append({ "key": kind, "title": SECTION_TITLES[kind], "rows": by_kind[kind] })
	# A row of a kind not in KIND_ORDER (or none) is never dropped: it goes last.
	var other: Array = []
	for kind: Variant in by_kind:
		if not str(kind) in KIND_ORDER:
			other.append_array(by_kind[kind])
	if not other.is_empty():
		out.append({ "key": OTHER, "title": OTHER_TITLE, "rows": other })
	return { "pinned": pinned, "sections": out }


## The latest day a daily ask in `own_state` was accepted, or -1 with none.
static func latest_ask_day(quests: Array, own_state: Dictionary) -> int:
	var latest: int = -1
	for quest: Variant in quests:
		if not quest is Dictionary or str(quest.get("kind", "")) != QuestEngine.KIND_DAILY:
			continue
		var entry: Variant = own_state.get(str(quest.get("id", "")))
		if entry is Dictionary:
			latest = maxi(latest, int(entry.get("accepted", -1)))
	return latest


## True for a done entry the engine closed with nothing paid: only a quest with
## `closed_when` or a first find can be, and the engine writes such an entry in one go, done on
## the day it was made with no step ticked. A finished quest has a step ticked.
## [ASSUMPTION: a player's quest with `closed_when` that comes done from another
## farm on the day its entry is made here reads the same, and is hidden. No
## shipped player quest has `closed_when`.]
static func is_closed(quest: Dictionary, entry: Dictionary) -> bool:
	var closed_when: Variant = quest.get("closed_when")
	if quest.get("kind") != "first" and (not closed_when is Dictionary or closed_when.is_empty()):
		return false
	var done: int = int(entry.get("done", -1))
	return done >= 0 and done == int(entry.get("accepted", -1)) and (entry["steps_done"] as Array).is_empty()


## The done rows the view shows: the `limit` done latest (the latest first, a
## tie in the list's order), and how many it leaves out.
static func latest_done(rows: Array, limit: int = DONE_SHOWN) -> Dictionary:
	var order: Array = range(rows.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var day_a: int = int(rows[a].get("day", -1))
		var day_b: int = int(rows[b].get("day", -1))
		return day_a > day_b if day_a != day_b else a < b)
	var shown: Array[Dictionary] = []
	for index: int in order.slice(0, maxi(limit, 0)):
		shown.append(rows[index])
	return { "rows": shown, "more": rows.size() - shown.size() }


## The first step of `quest` that `entry` has not done, or {}.
static func open_step(quest: Dictionary, entry: Dictionary) -> Dictionary:
	for step: Variant in quest["steps"]:
		if step is Dictionary and not str(step.get("id", "")) in entry["steps_done"]:
			return step
	return {}


## [have, need] of an open step, or [0, 0] when it has no count to show: only a
## counting step that needs more than one has, and a step with `count_from`.
## The count is the one the host last wrote in the entry (`shown`), which is
## what the phone was told.
static func step_count(step: Dictionary, entry: Dictionary, kept: Dictionary = {}) -> Array[int]:
	var from: Variant = kept.get(str(step.get("count_from", "")))
	if from is Array and from.size() == 2 and int(from[1]) > 0:
		return [clampi(int(from[0]), 0, int(from[1])), int(from[1])]
	var need: int = QuestEngine.step_need(step)
	if need < 2 or not str(step.get("check", "")) in QuestEngine.COUNTING:
		return [0, 0]
	var shown: Variant = entry.get("shown", {})
	var have: int = int(shown.get(str(step.get("id", "")), 0)) if shown is Dictionary else 0
	return [clampi(have, 0, need), need]


## The list of `player_id` on `farm` (a GameState, the host's or a guest's copy).
static func of(farm: Node, player_id: String, with_done: bool = true) -> Dictionary:
	var own: Variant = farm.player_quest_state.get(player_id, {})
	var logbook := build(QuestEngine.quests(), farm.quest_state, own if own is Dictionary else {},
		{ CONTRACT_RUN: [farm.contract_run, farm.contract_run_needed()], "soil_left": farm.untilled_cells }, with_done)
	for row: Dictionary in logbook.open:
		if row.id not in [DeimosEggQuest.ID, PhobosParcelsQuest.ID]:
			continue
		var moon := Shuttle.DEIMOS if row.id == DeimosEggQuest.ID else Shuttle.PHOBOS
		if farm.place_of(player_id) == moon:
			continue
		var flight := Shuttle.next_bookable(moon, GameClock.elapsed_days)
		if flight > GameClock.elapsed_days:
			row.step = "Take the next shuttle to %s on day %s at %s. Use the notice board." % [
				Shuttle.moon_name(moon), SP811.integer(floori(flight) + 1), Shuttle.clock_text(flight)]
	return logbook


## Only the open rows of `of`, for everything that doesn't list what is done.
static func open_of(farm: Node, player_id: String) -> Array:
	return of(farm, player_id, false)[OPEN]


static func _soil_left(kept: Dictionary) -> Variant:
	var left: Variant = kept.get("soil_left")
	return left.call() if left is Callable else left


## Open rows quote the base reward before any minigame bonus. A daily ask says "today".
static func title_text(row: Dictionary) -> String:
	var kind: String = str(row.get("kind", ""))
	if kind == "first":
		return "%s  -  %s" % [row.title, row.pay] if row.has("pay") else str(row.title)
	var title := "%s: %s  (%s)" % [row.get("giver", ""), row.get("title", ""), "today" if kind == QuestEngine.KIND_DAILY else kind]
	return title + ("  -  " + str(row["pay"]) if row.has("pay") else "")


## An open row's second line: its step, the key it names (as on the farm's board) and "2 of 3"
## when it counts. For showing only: the key is this player's own.
static func step_text(row: Dictionary) -> String:
	var step: String = str(row.get("step", ""))
	var key: String = Controls.prompt(StringName(str(row["prompt"]))) if row.has("prompt") else ""
	if key != "":
		step += " [%s]" % key
	if int(row.get("need", 0)) <= 0:
		return step
	return "%s  %s of %s" % [step, SP811.integer(int(row["have"])), SP811.integer(int(row["need"]))]


## As in QuestEngine._finish, the grade adds to credits and skill XP only.
static func _paid_rewards(quest: Dictionary, entry: Dictionary, rewards: Dictionary) -> Dictionary:
	if not entry.has(QuestEngine.SCORES):
		return rewards
	var bonus: float = MinigameScore.quest_bonus(QuestEngine.quest_score(quest, entry))
	var paid: Dictionary = rewards.duplicate()
	for key: String in rewards:
		if key == "credits" or QuestEngine._reward_skill(key) != "":
			paid[key] = int(rewards[key]) + roundi(int(rewards[key]) * bonus)
	return paid


## Short words for what a quest pays, joined with ", ".
## Reads only the quest's rewards dictionary; ignores "phone" and unknown keys.
static func reward_text(rewards: Dictionary) -> String:
	var parts: Array[String] = []
	var credits_raw: Variant = rewards.get("credits", 0)
	if (credits_raw is int or credits_raw is float) and int(credits_raw) > 0:
		parts.append("%s CR" % SP811.integer(int(credits_raw)))
	var lab_raw: Variant = rewards.get("lab_xp", 0)
	if (lab_raw is int or lab_raw is float) and int(lab_raw) > 0:
		parts.append("%s lab XP" % SP811.integer(int(lab_raw)))
	for key: Variant in rewards:
		var key_str: String = str(key)
		if not key_str.begins_with(QuestEngine.XP_PREFIX) or key_str == QuestEngine.XP_CERTIFICATE:
			continue
		var skill: String = key_str.trim_prefix(QuestEngine.XP_PREFIX)
		if skill == "" or not DataManager.has_record(&"skills", skill, "skills"):
			continue
		var amount_raw: Variant = rewards[key]
		if (amount_raw is int or amount_raw is float) and int(amount_raw) > 0:
			var display_name: String = str(DataManager.get_record(&"skills", skill, "skills").get("display_name", skill.capitalize()))
			parts.append("%s %s XP" % [SP811.integer(int(amount_raw)), display_name])
	var points_raw: Variant = rewards.get("quest_points", 0)
	if (points_raw is int or points_raw is float) and int(points_raw) > 0:
		var points: int = int(points_raw)
		parts.append("%s quest %s" % [SP811.integer(points), "point" if points == 1 else "points"])
	var keepsake_raw: Variant = rewards.get(QuestEngine.KEEPSAKE, "")
	if keepsake_raw is String and keepsake_raw != "":
		var kname: String = QuestEngine.keepsake_name(keepsake_raw)
		if kname != "":
			parts.append(kname)
	var one_use_raw: Variant = rewards.get(QuestEngine.ONE_USE, "")
	if one_use_raw is String and one_use_raw != "":
		parts.append("a one-use token")
	var cert_raw: Variant = rewards.get(QuestEngine.XP_CERTIFICATE, 0)
	if (cert_raw is int or cert_raw is float) and int(cert_raw) > 0:
		parts.append("a certificate")
	return ", ".join(parts)


## [PLACEHOLDER] The earn-the-tractor card on the quests view.
const JOB_TITLE: String = "Earn the rover  -  no pay"
const JOB_GUEST_LINE: String = "This is the host's job."
const JOB_GUEST_STEPS: Dictionary = {
	GameState.TRACTOR_JOB_WALK: "The host is walking.",
	GameState.TRACTOR_JOB_RUN: "The host is on the way to %s." % GameState.TRACTOR_ERRAND_NAME,
	GameState.TRACTOR_JOB_PICK_UP: "The host is picking up the %s." % GameState.TRACTOR_PART_NAME,
	GameState.TRACTOR_JOB_INVENTORY: "The host is checking the inventory.",
	GameState.TRACTOR_JOB_FIT: "The host is fitting the part.",
	GameState.TRACTOR_JOB_BOARD: "The host is getting in.",
}


## The card for the earn-the-tractor job, { "title", "step" } (the step may be two
## lines), or {} once it is done. It is not a quest, so it is not in build()'s lists.
## A guest is told the host's step in plain words: it has no keys for it.
static func tractor_job_card(farm: Node, player_id: String) -> Dictionary:
	var job: int = int(farm.get("tractor_job"))
	if job >= GameState.TRACTOR_JOB_DONE:
		return {}
	if player_id == GameState.HOST_PLAYER_ID:
		return { "title": JOB_TITLE, "step": farm.tractor_hint(player_id) }
	return { "title": JOB_TITLE, "step": JOB_GUEST_LINE + "\n" + str(JOB_GUEST_STEPS.get(job, "")) }
