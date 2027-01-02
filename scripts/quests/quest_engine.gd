class_name QuestEngine
extends RefCounted
## The quests of data/quests.json (docs/design/quests_levels_story.md section 5).
##
## Checks read what the farm (a GameState) already keeps,
## and nothing here calibrates, sells or buys. The farm holds the state
## (quest_state, player_quest_state, quest_points) and calls update() on the
## host; a guest's copy is the host's and never runs this. With the data file
## empty the game under it is the same.
##
## A farm's entry in quest_state, by quest id:
##   accepted    the day it was accepted
##   steps_done  ids of the steps that are done
##   base        step id -> what a counting check read when its step opened: on
##               that day, or, in a quest done in order, when the step before
##               it was done
##   shown       step id -> the highest count a counting step has reached; the
##               phone is told when it grows, and it never goes back
##   players     who was on the farm when any step was done (they took part)
##   done        the day it was finished and paid, or -1
## and, only once a mini-game was played well for one of its steps:
##   scores      step id -> the score the host counted for the calibration that
##               did the step (60 to 100; a skip or a poor try keeps none)
##
## A quest of scope "player" is each player's own (section 5.4): its entry is in
## player_quest_state, by player id then quest id, and has one key more:
##   carried     step id -> what the player had counted on other farms when they
##               came (take_brought); added to what they count here
## It is offered to, counted for and paid to that player alone: a gate on a level
## or on points reads theirs, a `counter` step counts their actions, and the
## skill XP, quest points and certificate are theirs. Credits go to the shared
## wallet and lab XP to the lab, as a farm quest's do. A guest's entries travel
## in the guest's own file (CoopProfile).
##
## Quests are offered only on an offering look (each morning, and when a farm is
## started or opened), so an offer never lands on top of what a command said.
## Steps are ticked and a finished quest is paid on every look.
##
## A step may carry "minigame" (section 7.4): while it is the open step of an
## accepted quest, the bench opens that game for the step's instrument
## (has_minigame_step, read by MinigameScore on the host and on a guest's copy).
## The step is still done by its check alone, so a skip does it too. A score
## that earned a grade is kept with the step (`scores`) and, when the quest is
## paid, gives the bonus of section 7.2.
##
## A farm's quest may carry "job" (section 6, S3): a job as the board's are,
## handed out by the quest and never on the board. On an offering look, while the
## quest is accepted and not done, the farm is asked to put it in active_jobs
## unless one of this quest's is there or in job_log (GameState.issue_quest_job).
## So a job that ran out or was dropped is back the next morning, as often as it
## takes, and no day is kept for it. Nothing new is saved: the job and its
## job_log row carry the quest's id (`quest`), and the `quest_job` check and a
## `count` of job_log rows read that. Handing out that job is the one thing the
## engine asks the farm to do besides Orin's gift on the first Terracotta Knee offer.
##
## A quest of kind "daily" is a daily ask (section 6, D2): a player's own, and
## one a day. On an offering look each player present who holds none of today's
## is given one, picked from the asks whose gates and offer hold for them by the
## farm's seed, the day and the player (daily_roll), so the pick is the same
## however often it is asked. Its entry is a player's own quest's, in
## player_quest_state, and `accepted` is its day: an entry of another day is
## taken out on the next look, done or not, with nothing paid and nothing lost,
## so the same ask can come again, though not from the same giver two asks running
## while anyone else has one open. A daily ask stays on its farm: it is not in
## what travels in a guest's file (travelling, take_brought), and neither is
## its certificate, which can be given as often as the ask is done.
## A daily ask with a `zone` the shuttle flies to is of the people there: it is given on
## landing (landed), and in the morning only to a player who wakes there and stays the day.
##
## A player's own quest may pay "keepsake" (section 5.4): the id of one in the
## data's `keepsakes`. A keepsake is for show and gives no power. Nothing is
## saved for it: a player holds the keepsakes of their own quests that are done
## (keepsakes_of), so one comes with its quest in a guest's file and can't be
## held twice.
##
## A quest may pay "one_use": the id of one in the data's `one_use_rewards`
## (section 9, item 10). It is held (GameState.one_use_held, saved) until the
## action it is for uses it on its own: Bram's discount on the next standard he
## sells, a free refit of one lab area. A reward of "holder" player is given to
## each player the quest pays and is for a player's own quest; one of holder farm
## is the farm's and is for a farm quest. A daily ask pays none.
##
## A quest that opens by the calendar alone waits its turn, and one about an act another
## giver asks for first waits for that (QuestQueue: `queue`, `after`).
##
## Quests with accept true wait for an explicit conversation answer. Other
## quests are accepted at once. All pay when the last step holds.

const TABLE: StringName = &"quests"
const SECTION: String = "quests"
const ENTRY_KEYS: Array[String] = ["accepted", "steps_done", "base", "shown", "players", "done"]
## An entry of a player's own quest.
const PLAYER_ENTRY_KEYS: Array[String] = ["accepted", "steps_done", "base", "shown", "players", "done", "carried"]
const SCOPE_FARM: String = "farm"
const SCOPE_PLAYER: String = "player"
## Optional flag on a finished farm lab quest earned at lab level 99.
const GOLD_BORDER: String = "gold_border"
## A daily ask's `kind`. See _update_dailies().
const KIND_DAILY: String = "daily"
## A counter step's `whose` when every player's doing counts, in a player's own
## quest too. For what is done to things the farm shares (the plot, the
## fissures): another player using them up moves the ask on, never out of reach.
const WHOSE_FARM: String = "farm"
## What `stat_at_least` may read.
const STATS: Array[String] = ["credits", "credibility", "crystal_ore", "stone", "optical_silk_spools", "clean_audit_streak"]
## Farm fields `flag` may read directly. The other flags are computed in check_value().
const FLAGS: Array[String] = ["tier1_unlocked", "traceable_lab", "relay_slotted", "audit_grace_used"]
## What `state_is` may read.
const STATES: Array[String] = ["hullabaloo_stage", "loud_stage", "knob_stage", "contract_state", "line_stage", "survey_stage", "second_stage", "breakfast_stage", "star_stage", "ping_stage", "liar_stage", "nana_stage", "echo_stage", "somewhere_stage", "claim_stage", "barrel_stage", "door_stage", "short_stage", "transfer_stage", "credential_stage", "downstream_stage", "downstream_water_choice", "downstream_fish_choice", "groundfall_stage", "old_std_stage", "chet_stage", "sticks_stage", "ring_stage", "hygro_stage", "bridge_stage", "bridge_choice", "vote_stage", "vote_choice", "certainty_stage", "quiet_stage", "recal_stage", "collapse_stage", "on_behalf_stage", "errands_stage", "beds_stage", "beds_plan", "hut_stage", "pucker_stage", "elevator_stage", "elevator_ride", "elevator_book", "elevator_second", "elevator_five", "elevator_told", "elevator_swap", "elevator_vigil", "elevator_left", "elevator_why", "elevator_plate_top", "elevator_tea", "pucker_refuge", "burrow_end_stage", "umbra_stage", "umbra_flag", "umbra_side", "umbra_watch", "maybe_yard_stage"]
## The logs `count` may read, by the design's names.
const LOGS: Dictionary = { "cal_log": "cal_log", "job_log": "job_log", "audit_log": "audit_log", "certificates": "certificate_log", "oirm_trips": "oirm_trips", "certainty_log": "certainty_log" }
## Checks that count from the day the quest was accepted, unless `ever`.
const COUNTING: Array[String] = ["count", "counter"]
## Slice 380: a `counter` step on ROVER_COUNTER may carry "rover": "own". It then counts the
## repairs of the quest taker's own rover (GameState.rover_repairs), not the taker's repairs
## of any rover.
const ROVER_FIELD: String = "rover"
const ROVER_OWN: String = "own"
const ROVER_COUNTER: String = "repair_rover"
## The quest key that puts a quest on the farm notice board (NoticeBoard), and the
## step key that names an input action for the board to show the key of.
const BOARD_KEY: String = "board"
const PROMPT_KEY: String = "prompt"
## A `where` key with this in front matches rows whose value is NOT the one given.
const NOT_PREFIX: String = "not_"
## The checks check_value() knows: what a step's `check` may be, and with
## `always`, `day_at_least` and `day_at_most` (WHENS) what a `when` may be.
const CHECKS: Array[String] = ["side_stage", "field_calibrated", "probe_read", "stat_at_least", "flag", "band_at_least", "owns_standard", "lab_size", "count", "state_is", "level", "counter", "quest_job", "found_blocks", "plot_untilled", "fissures_open", "vent_samples_left", "wheels_due", "can_slot_spool", "beacons_placed", "relay_spool", "master_audit_passed", "silk_stock", "animal_trust_reached", "colony_in_tolerance", "larder_crate", "larder_arrival", "larder_calibrated", "larder_stage_at_least", "caught_species", "zone_visited", "depth_reached", "find_in_zone", "lift_repaired", "game_visit", "game_known"]
## A `when` that is not a step check (offer_holds).
const WHENS: Array[String] = ["always", "day_at_least", "day_at_most"]
## A reward of skill XP is "xp_<skill id>".
const XP_PREFIX: String = "xp_"
## A reward of an XP certificate: the XP it is worth in the one skill its holder
## picks (section 4.4). Sized to the quest, never to the player.
const XP_CERTIFICATE: String = "xp_certificate"
## A `counter` that is not a source of data/skills.json: what Lin has bought in
## spec, of the crop `where.crop_id` names or of every crop.
const SOLD_IN_SPEC: String = "crops_sold_in_spec"
## A `counter` that is not a source of data/skills.json: accepted wildlife survey
## weighings, of the group `where.group_id` names or of every group.
const SURVEY_WEIGHINGS: String = "survey_weighings"
## Only moss counts for Lin, while any substrate earns Husbandry XP.
const LAY_FRONTIER_MOSS: String = "lay_frontier_moss"
## A quest's key for the zone whose camp it opens for the farm (Camp, zones doc 6.2).
const CAMP: String = "camp"
## The mini-games a step may carry in `minigame`. A Set the Zero step is a
## `count` of `cal_log` rows whose `where` names one instrument: the one the game
## is for. A Wring the Blocks step is a `counter` of built stacks
## (GameState.BLOCK_STACK_COUNT): the game is the build itself. A Hold the
## Reading step has a Set the Zero step's shape; the bench plays the game the
## instrument has that day (MinigameScore.game_for), whichever of the two the
## step names, and that play grades the step. A Thread the Spool step is a
## `counter` of spools seated in the relay (the `slot_spool` source): the game
## is played as the spool goes in. A Torque to Spec step is a `counter` of
## Bram's wheel services (the `service_wheels` source): the game is played as
## the nuts are done.
const MINIGAMES: Array[String] = ["set_the_zero", "hold_the_reading", "wring_the_blocks", "thread_the_spool", "torque_to_spec"]
## A `counter` that is not a source of data/skills.json: the reference blocks the
## farm has dug up. As a counter it counts from when its step opened, so it is
## "find three more".
const BLOCKS_FOUND: String = "blocks_found"
## A `counter` that ends with this adds up every count whose name starts with
## what is before it: "check_with_block:*" is a check of any instrument.
const ANY_SUFFIX: String = "*"
## A reward that gives the farm the shuttle license (Shuttle). Farm quests only.
const SHUTTLE_LICENSE: String = "shuttle_license"
## A reward that opens the Colony Mine's gate for the farm (GameState.open_mine_gate). Farm quests only.
const MINE_GATE: String = "mine_gate"
## A reward that grants the farm the intrinsic silk standard (GameState.grant_intrinsic_standard). Farm quests only.
const INTRINSIC_STANDARD: String = "intrinsic_standard"
## A reward of a keepsake: its id in the data's KEEPSAKES. Cosmetic only.
const KEEPSAKE: String = "keepsake"
const RECIPE_REWARD_PREFIX: String = "recipe_"
const PET_REWARD_PREFIX: String = "pet_"
## Slice 331: a reward of one decor piece (data/decor.json id) into the house stock.
const DECOR_REWARD: String = "decor"
const KEEPSAKES: String = "keepsakes"
## A reward of a one-use reward: its id in the data's ONE_USE_REWARDS.
const ONE_USE: String = "one_use"
const ONE_USE_REWARDS: String = "one_use_rewards"
## The rewards that are the farm's and no discount: a free refit, a day of the lab sitter.
const FARM_ONLY_USES: Array[String] = ["free_lab_refit", "lab_sitter"]
## An entry's one key that is not always there: step id -> the score kept.
const SCORES: String = "scores"
## On a quest: its endings (section 8, S2), a list of { id, when and that check's
## fields, phone }, and a keepsake if that ending leaves one. See ending_line().
const ENDINGS: String = "endings"
## On a mini-game step: what the giver says when the quest is paid and the game
## was played to the best grade. A path in dialogue_dispatches.json or the line.
const MINIGAME_LINE: String = "minigame_line"
## On a quest: a list of gates dictionaries of which one must hold ("credibility
## 20, or lab level 6"), beside `gates`, which must all hold. See any_gate_holds().
const ANY_GATE: String = "any_gate"
## On a farm's quest: the job it hands out, a job template as data/economy.json
## has them (id, customer, item, discipline, min_tier, pay, due_in_days,
## bench_minutes) and, if it likes, flat_cut_pct. See GameState.issue_quest_job.
const JOB: String = "job"
## What the giver says when the quest's job is handed out again: a path in
## dialogue_dispatches.json or the line itself.
const JOB_AGAIN_LINE: String = "job_again_line"
## On a quest: what the giver says in place of the offer_line when an `ever` step was already
## done as it was offered. With every step done the giver says it, and
## the quest is paid. A path in dialogue_dispatches.json or the line itself.
const OFFER_LINE_AHEAD: String = "offer_line_ahead"
## On a quest: true when its offer_line_ahead says everything, so the reward's own phone line stays
## unsent if the quest was already done as it was offered. One message, not two.
const AHEAD_SAYS_ALL: String = "ahead_says_all"
## What a quest's job must say in text.
const JOB_TEXTS: Array[String] = ["id", "customer", "item", "discipline"]


## The quests is_sound() has found clean, by id, in the table they were read from.
static var _sound: Dictionary = {}
static var _sound_table: Dictionary = {}
static var _sound_size: int = 0


static func quests() -> Array[Dictionary]:
	return DataManager.get_records(TABLE, SECTION)


## Moves on and pays the farm's quests, and offers new ones if `offers`.
## `present` is who is on the farm now. True if anything changed. Host only: the
## caller sees to that. A quest whose data is wrong (data_problem) is left alone.
## `played` is a mini-game the command before this look was played with
## (played_game), or nothing.
## `only_offer`: when not empty, a new quest is offered only if its id is in it. Such a look
## follows a player's act or a load, so it knows no queue (QuestQueue).
static func update(farm: Node, present: Array[String], offers: bool = true, played: Dictionary = {}, only_offer: Array[String] = []) -> bool:
	var changed: bool = false
	var all: Array[Dictionary] = []
	for quest: Dictionary in quests():
		if is_sound(quest):
			all.append(quest)
	# One map for the whole call: quest id -> (phone line -> first owner who posted it),
	# so an owner finishing in a later round still does not repeat another owner's line.
	var posted_by_quest: Dictionary = {}
	# A quest finished here can open one listed before it, so go round again.
	var paced: bool = offers and only_offer.is_empty()
	for _round: int in all.size() * 2 + 1:
		var moved: bool = false
		for quest: Dictionary in all:
			var scope: String = str(quest.get("scope", SCOPE_FARM))
			if is_daily(quest):
				continue
			var may_offer: bool = not QuestQueue.is_queued(quest) if paced else offers and str(quest["id"]) in only_offer
			# The next starter job comes as soon as the one before it is done, not the next morning.
			may_offer = may_offer or _comes_early(farm, quest.get("offer", {}))
			if scope == SCOPE_FARM:
				if paced and may_offer and FirstWeek.holds(farm, quest, farm.quest_state, farm.HOST_PLAYER_ID):
					may_offer = false
				if _update_one(farm, quest, farm.quest_state, present, may_offer, "", played):
					moved = true
			elif scope == SCOPE_PLAYER:
				if not posted_by_quest.has(str(quest["id"])):
					posted_by_quest[str(quest["id"])] = {}
				var posted: Dictionary = posted_by_quest[str(quest["id"])]
				for player: String in present:
					# Kept only once it holds something.
					var own: Dictionary = farm.player_quest_state.get(player, {})
					var alone: Array[String] = [player]
					var may: bool = may_offer and not (paced and FirstWeek.holds(farm, quest, own, player))
					if _update_one(farm, quest, own, alone, may, player, played, posted):
						farm.player_quest_state[player] = own
						moved = true
		# Once nothing else moves: one from the queue, and round again. One that something else
		# still holds back must not hold up those behind it.
		if not moved and paced and not FirstWeek.has_the_queue(farm):
			moved = QuestQueue.ready(farm, all, present).any(func(quest: Dictionary) -> bool:
				return _update_one(farm, quest, farm.quest_state, present, true, "", played))
		if not moved and paced:
			moved = FirstWeek.next(farm, all, present).any(func(row: Array) -> bool:
				return _hand_out(farm, row[0], row[1], present, played, posted_by_quest))
		if not moved:
			break
		changed = true
	if paced:
		FirstWeek.note(farm, all, present)
	# After the rest, so an ask is picked by the lab level this look ends with.
	if _update_dailies(farm, all, present, offers and only_offer.is_empty(), played):
		changed = true
	return changed


## Offers one quest that waited its turn (FirstWeek): the farm's, or `owner`'s own.
static func _hand_out(farm: Node, quest: Dictionary, owner: String, present: Array[String], played: Dictionary, posted_by_quest: Dictionary) -> bool:
	if owner == "":
		return _update_one(farm, quest, farm.quest_state, present, true, "", played)
	var own: Dictionary = farm.player_quest_state.get(owner, {})
	var alone: Array[String] = [owner]
	if not _update_one(farm, quest, own, alone, true, owner, played, posted_by_quest.get_or_add(str(quest["id"]), {})):
		return false
	farm.player_quest_state[owner] = own
	return true


## Every quest id of this build.
static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for quest: Dictionary in quests():
		out.append(str(quest.get("id", "")))
	return out


## The ids of this build's quests that `known` does not hold.
static func unknown_ids(known: Array) -> Array[String]:
	var out: Array[String] = []
	for id: String in all_ids():
		if not known.has(id):
			out.append(str(id))
	return out


## True if a `day_at_most` offer can never come now: the farm is past its day, or
## the quest in `unless_taken` is under way (in `farm_state`). The board hides such
## a quest when it is not taken.
static func offer_lapsed(offer: Dictionary, farm_state: Dictionary) -> bool:
	if str(offer.get("when", "")) != "day_at_most":
		return false
	var taken: String = str(offer.get("unless_taken", ""))
	return GameClock.get_day_index() > int(offer.get("day", 0)) or (taken != "" and farm_state.has(taken))


## The farm notice board's own look: takes up the starter jobs (quests with
## `board` set) that are offered and not yet taken, and nothing else, so a command
## never offers other quests. True if one was taken up. Host only.
static func offer_board(farm: Node, present: Array[String]) -> bool:
	var taken: bool = false
	for quest: Dictionary in quests():
		if str(quest.get(BOARD_KEY, "")) == NoticeBoard.FARM and is_sound(quest) \
				and not farm.quest_state.has(str(quest["id"])):
			if _update_one(farm, quest, farm.quest_state, present, true, ""):
				taken = true
	return taken


# --- Daily asks (section 6, D2) -------------------------------------------------

static func is_daily(quest: Dictionary) -> bool:
	return str(quest.get("kind", "")) == KIND_DAILY


## Whether `quest_id` is one of this build's daily asks.
static func is_daily_id(quest_id: String) -> bool:
	return is_daily(DataManager.get_record(TABLE, quest_id, SECTION))


## The daily asks whose data is right.
static func daily_quests() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for quest: Dictionary in quests():
		if is_daily(quest) and is_sound(quest):
			out.append(quest)
	return out


## Host: the daily asks of the players in `present`. An ask of another day is not
## moved on, and with `offers` it is taken out, done or not: nothing is paid for it and nothing is lost. Today's
## is moved on and paid as any player's own quest is. With `offers`, a player who
## holds none of today's is given one (pick_daily). True if anything changed.
static func _update_dailies(farm: Node, all: Array[Dictionary], present: Array[String], offers: bool, played: Dictionary = {}) -> bool:
	var dailies: Array[Dictionary] = []
	for quest: Dictionary in all:
		if is_daily(quest):
			dailies.append(quest)
	if dailies.is_empty():
		return false
	var today: int = GameClock.get_day_index()
	var changed: bool = false
	for player: String in present:
		var own: Dictionary = farm.player_quest_state.get(player, {})
		var held: Dictionary = {}
		var last: String = ""  # who gave the ask that goes now
		var moved: bool = false
		for quest: Dictionary in dailies:
			var id: String = str(quest["id"])
			if not own.has(id):
				continue
			if int((own[id] as Dictionary).get("accepted", -1)) != today:
				# A look without offers leaves it for the one that gives the next: who asked
				# yesterday is known from this entry alone.
				if offers:
					own.erase(id)
					last = str(quest.get("giver", ""))
					moved = true
			elif held.is_empty():
				held = quest
		if held.is_empty() and offers:
			held = pick_daily(farm, dailies, player, today, last)
		var alone: Array[String] = [player]
		if not held.is_empty() and _update_one(farm, held, own, alone, offers, player, played):
			moved = true
		if moved:
			changed = true
			# Kept only while it holds something.
			if own.is_empty():
				farm.player_quest_state.erase(player)
			else:
				farm.player_quest_state[player] = own
	return changed


## Host: the look at one player's daily ask alone, with offers, for a guest who
## has just come in: they need not wait for the morning (GameState.let_in_guest).
static func update_daily_of(farm: Node, player_id: String) -> bool:
	var alone: Array[String] = [player_id]
	return _update_dailies(farm, daily_quests(), alone, true)


## The ask `player_id` is given on `day`: one of `dailies` whose gates and offer
## hold for them now, by daily_roll(). {} when none holds. The pick depends on
## which asks are open when it is made: a player who comes in later in the day
## (after a block is dug up, say) may roll among other asks than one who was
## there in the morning. An ask once given is held for its day and is not picked
## again, whatever opens or closes after. `last_giver` gave the ask before this one and is
## passed over while someone else has one: known from the entry that is taken out, so nothing
## more is saved. A player who is on an expedition all day, or who has just come down at
## `landing`, is asked by the people of that place alone, and nobody else gets those asks.
static func pick_daily(farm: Node, dailies: Array[Dictionary], player_id: String, day: int, last_giver: String = "", landing: String = "") -> Dictionary:
	DailyOffers.begin_pick()
	var picked: Dictionary = _pick_daily(farm, dailies, player_id, day, last_giver, landing)
	DailyOffers.end_pick()
	return picked


static func _pick_daily(farm: Node, dailies: Array[Dictionary], player_id: String, day: int, last_giver: String, landing: String) -> Dictionary:
	var there: String = landing
	if there == "" and DailyOffers.away_all_day(farm, player_id, day):
		there = farm.place_of(player_id)
	var alone: Array[String] = [player_id]
	var open: Array[Dictionary] = []
	for quest: Dictionary in dailies:
		if DailyOffers.landing_zone(quest) == there and is_offered(farm, quest, alone, player_id):
			open.append(quest)
	if open.is_empty():
		return {}
	var others: Array[Dictionary] = open.filter(func(quest: Dictionary) -> bool: return str(quest.get("giver", "")) != last_giver)
	if not others.is_empty():
		open = others
	return open[daily_roll(int(farm.world_seed), day, player_id) % open.size()]


## Host: `player_id` says they are at `place` (GameState.report_place). At a moon or outpost
## with an ask they can do there today, that ask becomes today's. One ask a day all the same:
## nothing is given once today's is done, and one not done makes room only if it is of
## somewhere else and nothing of it is done yet, so no work is lost. Saying it again, or
## landing twice, changes nothing.
static func landed(farm: Node, player_id: String, place: String) -> void:
	if FarmCommands.guest or player_id == farm.MANAGER_ID or not Shuttle.is_away_place(place):
		return
	var own: Dictionary = farm.player_quest_state.get(player_id, {})
	var held: Dictionary = daily_ask(farm, player_id)
	if not held.is_empty():
		var entry: Dictionary = own[str(held["id"])]
		if int(entry["done"]) >= 0 or DailyOffers.landing_zone(held) == place or not (entry["shown"] as Dictionary).is_empty() or not (entry["steps_done"] as Array).is_empty():
			return
	var next: Dictionary = pick_daily(farm, daily_quests(), player_id, GameClock.get_day_index(), "", place)
	if next.is_empty():
		return
	own.erase(str(held.get("id", "")))
	own.erase(str(next["id"]))  # another day's, if no morning has taken it out yet
	farm.player_quest_state[player_id] = own
	var alone: Array[String] = [player_id]
	_update_one(farm, next, own, alone, true, player_id)
	farm.quests_changed.emit()


## A whole number from the farm's seed, the day and the player, the same on any
## machine and after any reload. Not GameState's generator: asking draws nothing.
static func daily_roll(world_seed: int, day: int, player_id: String) -> int:
	return ("%d:%d:%s" % [world_seed, day, player_id]).sha256_text().left(7).hex_to_int()


## The daily ask `player_id` holds today, as data/quests.json has it, or {}. It
## reads player_quest_state alone, so a guest's copy answers as the host does.
static func daily_ask(farm: Node, player_id: String) -> Dictionary:
	var own: Dictionary = farm.player_quest_state.get(player_id, {})
	for quest: Dictionary in daily_quests():
		var entry: Variant = own.get(str(quest["id"]))
		if entry is Dictionary and int(entry.get("accepted", -1)) == GameClock.get_day_index():
			return quest
	return {}


## Whether `player_id` has done today's ask.
static func daily_done(farm: Node, player_id: String) -> bool:
	var ask: Dictionary = daily_ask(farm, player_id)
	var own: Dictionary = farm.player_quest_state.get(player_id, {})
	return not ask.is_empty() and int((own[str(ask["id"])] as Dictionary).get("done", -1)) >= 0


## One quest in `state`: the farm's quest_state, or one player's own entries
## (`owner` is then that player, and `present` that player alone).
## `posted` maps each phone line already posted in this update() call for a player-scope
## quest to the owner who posted it: another owner's identical line is skipped, the same
## owner's is not. A daily ask passes none, so each player gets their own ask and end lines.
static func _update_one(farm: Node, quest: Dictionary, state: Dictionary, present: Array[String], offers: bool, owner: String, played: Dictionary = {}, posted: Dictionary = {}) -> bool:
	var id: String = str(quest["id"])
	# A repeatable quest (a farm quest with "repeatable": true) is given again on a morning after it was
	# paid: the old entry goes and the offer starts afresh, its counters counting from the new day.
	if offers and owner == "" and state.has(id) and bool(quest.get("repeatable", false)) 			and int((state[id] as Dictionary).get("done", -1)) >= 0 			and int((state[id] as Dictionary)["done"]) < GameClock.get_day_index() 			and is_offered(farm, quest, present, owner):
		state.erase(id)
	var is_new: bool = not state.has(id)
	if is_new:
		if not offers or quest.get("accept", false) or quest.get("kind") == "first":
			return false
		if not is_offered(farm, quest, present, owner):
			# What it waits for can no longer come: closed, and nothing is paid.
			if _closed(farm, quest, present, owner):
				var closed: Dictionary = _accepted(farm, quest, present, owner)
				closed["done"] = closed["accepted"]
				state[id] = closed
				return true
			return false
		if owner == "" and giver_is_busy(farm, quest, state, present):
			return false
		state[id] = _accepted(farm, quest, present, owner)
		if owner == "" and id == "terracotta_knee":
			farm.catch_species(id, farm.ORIN_ORIGIN)
	var entry: Dictionary = state[id]
	if int(entry["done"]) >= 0:
		return false
	# A quest that carries a camp holds that zone's camp open for the farm while it is under
	# way: on taking it, and on a look at a loaded or merged one (open_camp is idempotent).
	if quest.has(CAMP) and farm.has_method("open_camp"):
		farm.open_camp(str(quest[CAMP]))
	var title: String = str(quest["title"])
	var steps: Array = quest["steps"]
	var done: Array = entry["steps_done"]
	var moved: bool = is_new
	# The quest's own job: handed out with the quest, and again on any offering
	# look that finds it gone with no row in job_log (it ran out, or was dropped).
	var issued: Dictionary = {}
	if offers and owner == "" and quest.has(JOB):
		issued = farm.issue_quest_job(id, quest[JOB])
		if not issued.is_empty():
			moved = true
			if not is_new:
				var again: String = phone_line(str(quest.get(JOB_AGAIN_LINE, "")))
				if again != "":
					farm.post_phone("%s: %s" % [giver_name(quest), again])
				farm.post_phone(farm.quest_job_text(issued))
	var finished: Array[String] = []
	var in_order: bool = not bool(quest.get("any_order", false))
	# The step before this one was done in this look.
	var opened: bool = false
	for step: Variant in steps:
		var step_id: String = str(step.get("id", ""))
		if step_id in done:
			continue
		var counts: bool = str(step.get("check", "")) in COUNTING
		# In order, a step counts from when it opened: what was done while an
		# earlier step was still open is not this step's.
		if opened and in_order and counts and not bool(step.get("ever", false)):
			entry["base"][step_id] = check_value(farm, step, present, owner)
		opened = false
		var have: int = step_count(farm, step, entry, present, owner)
		var need: int = step_need(step)
		var grew: bool = counts and have > int(entry["shown"].get(step_id, 0))
		if grew:
			entry["shown"][step_id] = have
			moved = true
		if have >= need:
			done.append(step_id)
			_keep_score(farm, entry, step, played, owner)
			finished.append(step_text(step))
			for player: String in present:
				if not player in entry["players"]:
					(entry["players"] as Array).append(player)
			moved = true
			opened = true
			continue
		# A count that grew is told once; a contract's run has its own line.
		if need > 1 and grew:
			_post_phone(farm, "QUEST %s: %d of %d. %s" % [title, have, need, step_text(step)], posted, owner)
		if in_order:
			break
	if done.size() >= steps.size():
		if is_new and _is_ahead(quest, done):
			_post_phone(farm, "%s: %s" % [giver_name(quest), phone_line(str(quest[OFFER_LINE_AHEAD]))], posted, owner)
		_finish(farm, quest, entry, present, owner, posted, is_new and _is_ahead(quest, done) and bool(quest.get(AHEAD_SAYS_ALL, false)))
		return true
	var next: String = current_step_text(quest, entry)
	if is_new:
		# `offer_line`: what the giver says with the offer, a path or the words.
		var said: String = phone_line(str(quest.get(OFFER_LINE_AHEAD if _is_ahead(quest, done) else "offer_line", "")))
		if quest.get("id") in ["thirsty_probe", "masa_as_found"]:
			var quote: String = farm.lin_base_quote("dust_turnip")
			said = said.trim_suffix(MASA_TAIL) + " " + quote + (MASA_TAIL if said.ends_with(MASA_TAIL) else "")
		if is_daily(quest):
			# An ask is the giver's own line, then what counts.
			var task: String = "%s, %s%s" % [CoopUI.player_name(owner, farm), next.left(1).to_lower(), next.substr(1)]
			_post_phone(farm, daily_ask_line(giver_name(quest), said, task), posted, owner)
		else:
			# The offer already says the step on a few early quests; say that objective once.
			# Masa's sign-off is its own line, not glued to the step.
			_post_phone(farm, new_quest_line(giver_name(quest), title, said, next), posted, owner)
		if not issued.is_empty():
			# A job belongs to one player's farm view, so it stays raw (not deduplicated).
			farm.post_phone(farm.quest_job_text(issued))
	elif not finished.is_empty():
		_post_phone(farm, "QUEST %s: step done. Next: %s" % [title, next], posted, owner)
	return moved


## On a load: a step's `base` is never more than leaves what the step has shown, out of the count
## now. An older save can hold a larger one, from when the step also counted rows it no longer does
## (a robot's, the Manager's), and the player would have to make up the difference before anything
## more showed. The farm's quests, and each player's own.
static func settle_bases(farm: Node, present: Array[String]) -> void:
	for quest: Dictionary in quests():
		var id: String = str(quest.get("id", ""))
		if not is_sound(quest):
			continue
		if str(quest.get("scope", SCOPE_FARM)) == SCOPE_FARM:
			_settle_entry(farm, quest, farm.quest_state.get(id, {}), present, "")
			continue
		for player: String in farm.player_quest_state:
			_settle_entry(farm, quest, farm.player_quest_state[player].get(id, {}), [player] as Array[String], player)


static func _settle_entry(farm: Node, quest: Dictionary, entry: Dictionary, present: Array[String], owner: String) -> void:
	if entry.is_empty() or int(entry["done"]) >= 0:
		return
	for step: Variant in quest["steps"]:
		var step_id: String = str(step.get("id", ""))
		if not entry.base.has(step_id) or step.get("ever", false) or step_id in entry.steps_done or not str(step.get("check", "")) in COUNTING:
			continue
		# A forgotten guest may have worked after acceptance too. Keep that shortfall
		# beside the nonnegative base, separate from work brought from other farms.
		var offset: String = "offset:" + step_id
		var shown_here: int = int(entry.shown.get(step_id, 0)) - int(entry.get("carried", {}).get(step_id, 0))
		var left: int = check_value(farm, step, present, owner) + int(entry.base.get(offset, 0)) - maxi(shown_here, 0)
		if left < 0:
			entry.base[offset] = int(entry.base.get(offset, 0)) - left
		entry.base[step_id] = clampi(left, 0, int(entry.base[step_id]))


## Whether a quest that has just been offered finds an `ever` step done and has words for it.
static func _is_ahead(quest: Dictionary, done: Array) -> bool:
	return quest.has(OFFER_LINE_AHEAD) and (quest["steps"] as Array).any(func(step: Dictionary) -> bool:
		return bool(step.get("ever", false)) and str(step.get("id", "")) in done)


## Bases hold whole numbers. Store the part of a distance award already earned in
## micrometers, alongside the whole awards. Older requests keep their whole-award base.
const MICROMETERS_PER_METER: int = 1000000


static func _distance_left(farm: Node, counter: String, owner: String) -> int:
	var left: Dictionary = farm._walk_m_left if counter == "walk_on_foot" else farm._drive_m_left
	return roundi(float(left.get(owner, 0.0)) * MICROMETERS_PER_METER)


## A request's next full stretch can end between two XP awards.
static func crossed_distance_base(own: Dictionary, source: String, before: float, total: float, per_m: float) -> bool:
	for id: String in own:
		var entry: Dictionary = own[id]
		if entry.get("done", -1) >= 0 or not entry.get("base", {}).has(source):
			continue
		var target: int = entry.base[source]
		if roundi(before * MICROMETERS_PER_METER) >= target:
			target += roundi(per_m * MICROMETERS_PER_METER)
		if roundi(total * MICROMETERS_PER_METER) >= target:
			return true
	return false


static func _accepted(farm: Node, quest: Dictionary, present: Array[String], owner: String = "") -> Dictionary:
	var base: Dictionary = {}
	for step: Variant in quest["steps"]:
		if str(step.get("check", "")) in COUNTING:
			base[str(step.get("id", ""))] = check_value(farm, step, present, owner)
			if owner != "" and step.get("counter", "") in ["walk_on_foot", "drive_distance"]:
				base[step.counter] = _distance_left(farm, step.counter, owner)
	var entry: Dictionary = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": base, "shown": {}, "players": [], "done": -1 }
	if owner != "":
		entry["carried"] = {}
	return entry


## Host: completes farm quest `quest_id` now, whatever its gates and steps say, through the normal
## payout (_finish), once. For a caller whose own action is the proof (larder_export). Returns true if
## it paid here; false if the quest is unknown or already done.
static func complete_now(farm: Node, quest_id: String, present: Array[String]) -> bool:
	if is_done(farm, quest_id):
		return false
	for quest: Dictionary in quests():
		if str(quest.get("id", "")) != quest_id or not is_sound(quest):
			continue
		var entry: Dictionary = farm.quest_state.get(quest_id, {})
		if entry.is_empty():
			entry = _accepted(farm, quest, present)
		var done: Array = entry["steps_done"]
		for step: Variant in quest["steps"]:
			if not str(step.get("id", "")) in done:
				done.append(str(step.get("id", "")))
		farm.quest_state[quest_id] = entry
		_finish(farm, quest, entry, present)
		return true
	return false


## Restores recipes added to quests after a farm already completed them.
static func backfill_recipe_rewards(farm: Node, from: Array[Dictionary] = []) -> void:
	var known: Array[String] = farm._known_players()
	for quest: Dictionary in (from if not from.is_empty() else quests()):
		var id: String = str(quest["id"])
		var rewards: Dictionary = quest.get("rewards", {})
		if str(quest.get("scope", SCOPE_FARM)) == SCOPE_FARM:
			var entry: Dictionary = farm.quest_state.get(id, {})
			_backfill_entry_recipes(farm, quest, rewards, entry, known, "")
		else:
			for owner: Variant in farm.player_quest_state:
				# player id -> quest id -> entry: look the quest up in each player's map.
				var own: Variant = farm.player_quest_state[owner]
				if own is Dictionary and (own as Dictionary).get(id) is Dictionary:
					_backfill_entry_recipes(farm, quest, rewards, (own as Dictionary)[id] as Dictionary, known, str(owner))


static func _backfill_entry_recipes(farm: Node, quest: Dictionary, rewards: Dictionary, entry: Dictionary, known: Array[String], owner: String) -> void:
	if int(entry.get("done", -1)) < 0:
		return
	# A closed offer also records a done day, but has no completed steps.
	var steps: Variant = entry.get("steps_done", [])
	if (quest.has("closed_when") or quest.get("kind") == "first") and steps is Array and (steps as Array).is_empty():
		return
	_teach_reward_recipes(farm, rewards, known, _reward_participants(entry, known, []), owner)


## Those who took part and are still known here or present for the payout.
static func _reward_participants(entry: Dictionary, known: Array[String], present: Array[String]) -> Array[String]:
	var players: Array[String] = []
	for player: Variant in entry["players"]:
		var who := str(player)
		if who != "" and (who in known or who in present):
			players.append(who)
	return players


static func _teach_reward_recipes(farm: Node, rewards: Dictionary, known: Array[String], participants: Array[String], owner: String) -> void:
	# A farm quest teaches everyone the farm still knows. A player's own quest
	# teaches that player, plus anyone who took part and is still known or here.
	var players: Array[String] = []
	if owner == "":
		players.assign(known)
	else:
		players.append(owner)
	for player: String in participants:
		if not players.has(player):
			players.append(player)
	for key: String in rewards:
		if key.begins_with(RECIPE_REWARD_PREFIX) and rewards[key] == true:
			var recipe_id := key.trim_prefix(RECIPE_REWARD_PREFIX)
			for player: String in players:
				farm.learn_recipe(player, recipe_id)


## Marks it done and pays it, once: update() never comes back to a done quest.
## A player's own quest (`owner`) pays that player.
static func _finish(farm: Node, quest: Dictionary, entry: Dictionary, present: Array[String], owner: String = "", posted: Dictionary = {}, said_ahead: bool = false) -> void:
	entry["done"] = GameClock.get_day_index()
	if owner == "" and str(quest.get("kind", "")) == "lab" and str(quest.get("scope", SCOPE_FARM)) == SCOPE_FARM \
			and str(quest.get("giver", "")) != "oirm" \
			and farm.lab_gate_open(Cosmetics.GATE_GOLD_BORDER):
		entry[GOLD_BORDER] = true
	# Before anything is paid: a reward must not change which ending it is.
	var line: String = phone_line(ending_line(farm, quest, present, owner))
	var reward: String = reward_text(quest)
	if quest.get("kind") == "first":
		first_notice(farm, owner, quest, true)
	else:
		_post_phone(farm, "QUEST DONE: %s%s" % [title_sentence(str(quest["title"])), "" if reward == "" else " Reward: %s." % reward], posted, owner)
	var rewards: Dictionary = quest.get("rewards", {})
	var known: Array[String] = farm._known_players()
	var participants: Array[String] = _reward_participants(entry, known, present)
	var players: Array[String] = participants
	if owner != "":
		players = [owner]
	if int(rewards.get("credits", 0)) > 0:
		farm.add_credits(int(rewards["credits"]))
	# The amount written on the quest, in any lab (section 3.2.1).
	farm.give_lab_xp(int(rewards.get("lab_xp", 0)))
	# The provisional way through a gate: most of the lab XP still missing to
	# the level of the row that names this quest, worked out after the lump.
	var lift: int = farm.provisional_lab_xp(str(quest.get("id", "")))
	if lift > 0:
		_post_phone(farm, "OIRM counts \"%s\" toward the lab level: %s lab XP." % [str(quest.get("title", "")), SP811.integer(lift)], posted, owner)
		farm.give_lab_xp(lift)
	for key: Variant in rewards:
		var skill: String = _reward_skill(str(key))
		if skill == "":
			continue
		# A skill the whole farm shares is paid once, not once for each player.
		if farm.is_farm_skill(skill):
			farm.give_skill_xp(skill, int(rewards[key]), farm.local_player_id)
			continue
		for player: String in players:
			farm.give_skill_xp(skill, int(rewards[key]), player)
	if quest.get("kind") == "first":
		return  # No pet, mood, bonus or giver effects.
	for player: String in players:
		if player in present and farm.has_method("pet_quest_complete"):
			farm.pet_quest_complete(player)
		for key: String in rewards:
			if key.begins_with(PET_REWARD_PREFIX) and rewards[key] == true:
				farm.grant_pet(key.trim_prefix(PET_REWARD_PREFIX), "quest", player)
	_teach_reward_recipes(farm, rewards, known, participants, owner)
	# Slice 331: one decor piece for the house stock, once for the farm.
	var decor_reward: String = str(rewards.get(DECOR_REWARD, ""))
	if decor_reward != "" and not House.piece(decor_reward).is_empty():
		farm.decor_found[decor_reward] = int(farm.decor_found.get(decor_reward, 0)) + 1
		farm.house_changed.emit()
	# By quest id, so no player can hold one quest's points twice: not here, and
	# not with the points they brought from another farm (GameState.let_in_guest).
	if int(rewards.get("quest_points", 0)) > 0:
		for player: String in players:
			var points: Dictionary = farm.quest_points.get_or_add(player, {})
			points[str(quest["id"])] = maxi(int(rewards["quest_points"]), int(points.get(str(quest["id"]), 0)))
	if rewards.get(SHUTTLE_LICENSE, false) is bool and rewards.get(SHUTTLE_LICENSE, false):
		farm.grant_shuttle_license()
	if rewards.get(MINE_GATE, false) is bool and rewards.get(MINE_GATE, false) and farm.has_method("open_mine_gate"):
		farm.open_mine_gate()
	if rewards.get(INTRINSIC_STANDARD, false) is bool and rewards.get(INTRINSIC_STANDARD, false) and farm.has_method("grant_intrinsic_standard"):
		farm.grant_intrinsic_standard()
	# One each, held until its player spends it (GameState.spend_xp_certificate).
	# A player who holds or has spent this quest's certificate, here or on another
	# farm, is not given it again.
	var certificate: int = int(rewards.get(XP_CERTIFICATE, 0))
	var given: int = 0
	if certificate > 0:
		for player: String in players:
			# A daily ask's is given each time the ask is done.
			if (is_daily(quest) or not farm.has_had_xp_certificate(str(quest["id"]), player)) and farm.give_xp_certificate(player, str(quest["id"]), certificate) != "":
				given += 1
	if given > 0:
		_post_phone(farm, "XP CERTIFICATE: %s XP in a skill of your choice, for each player who took part. Open SKILLS to spend it." % SP811.integer(certificate), posted, owner)
	# One each for a reward of a player, one for the farm for the farm's: held
	# until the action it is for uses it (GameState.give_one_use).
	var one_use: String = str(rewards.get(ONE_USE, ""))
	if one_use != "":
		var holders: Array[String] = []
		if one_use_of_farm(one_use):
			holders.append(farm.FARM_HOLDER)
		else:
			holders.assign(players)
		var held: int = 0
		for holder: String in holders:
			if farm.give_one_use(one_use, holder):
				held += 1
		if held > 0 and one_use_held_line(one_use) != "":
			_post_phone(farm, one_use_held_line(one_use), posted, owner)
	# Section 7.2: a mini-game step played to Fine or better adds to the quest's
	# credits. A skip or a poor try kept no score, and is paid as written.
	# The same share more of its skill XP [ASSUMPTION], so a quest that pays no
	# credits has a bonus too.
	var score: int = quest_score(quest, entry)
	var more: Array[String] = []
	var bonus: int = roundi(int(rewards.get("credits", 0)) * MinigameScore.quest_bonus(score))
	if bonus > 0:
		farm.add_credits(bonus)
		more.append("%s CR" % SP811.integer(bonus))
	for key: Variant in rewards:
		var skill: String = _reward_skill(str(key))
		var extra: int = roundi(int(rewards[key]) * MinigameScore.quest_bonus(score)) if skill != "" else 0
		if extra <= 0:
			continue
		var paid: Array[String] = players
		if farm.is_farm_skill(skill):
			paid = [str(farm.local_player_id)]
		for player: String in paid:
			farm.give_skill_xp(skill, extra, player)
		more.append("%s %s XP" % [SP811.integer(extra), str(DataManager.get_record(&"skills", skill, "skills").get("display_name", skill))])
	if not more.is_empty():
		_post_phone(farm, "QUEST BONUS: %s, played to %s. %s more." % [str(quest["title"]), MinigameScore.grade_name(score).to_upper(), ", ".join(more)], posted, owner)
	if line != "" and not said_ahead:
		_post_phone(farm, "%s: %s" % [giver_name(quest), line], posted, owner)
	# The best grade also has a line from the giver, one for each such step.
	if MinigameScore.earns_line(score):
		for step: Variant in quest["steps"]:
			var said: String = phone_line(str(step.get(MINIGAME_LINE, "")))
			if step.has("minigame") and said != "":
				_post_phone(farm, "%s: %s" % [giver_name(quest), said], posted, owner)

	# Farm quest participants are recorded by presence, so only a personal quest
	# identifies a definite player to credit.
	NpcMoods.event(farm, "quest_done", "", owner, str(quest.get("giver", "")))

## Posts `line` to the phone log, unless a different owner already posted it in this
## scope (`posted`: line -> first owner). One owner's repeated lines all post.
static func _post_phone(farm: Node, line: String, posted: Dictionary, owner: String) -> void:
	if owner != "":
		if posted.has(line) and str(posted[line]) != owner:
			Letters.keep(farm, TransferCase.signed_off(farm, PlayerText.clean(line)), owner)  # theirs to read again too
			return
		if not posted.has(line):
			posted[line] = owner
	farm.post_phone(line, owner)


## "250 lab XP, 1 quest point": what the quest pays, for the phone.
static func reward_text(quest: Dictionary) -> String:
	var rewards: Dictionary = quest.get("rewards", {})
	var parts: Array[String] = []
	if int(rewards.get("credits", 0)) > 0:
		parts.append("%s CR" % SP811.integer(int(rewards["credits"])))
	if int(rewards.get("lab_xp", 0)) > 0:
		parts.append("%s lab XP" % SP811.integer(int(rewards["lab_xp"])))
	for key: Variant in rewards:
		var skill: String = _reward_skill(str(key))
		if skill != "" and int(rewards[key]) > 0:
			var name: String = str(DataManager.get_record(&"skills", skill, "skills").get("display_name", skill))
			parts.append("%s %s XP" % [SP811.integer(int(rewards[key])), name])
	var points: int = int(rewards.get("quest_points", 0))
	if points > 0:
		parts.append("%s quest %s" % [SP811.integer(points), "point" if points == 1 else "points"])
	if int(rewards.get(XP_CERTIFICATE, 0)) > 0:
		parts.append("an XP certificate (%s XP)" % SP811.integer(int(rewards[XP_CERTIFICATE])))
	if rewards.get(SHUTTLE_LICENSE, false) is bool and rewards.get(SHUTTLE_LICENSE, false):
		parts.append("the shuttle license")
	if rewards.get(MINE_GATE, false) is bool and rewards.get(MINE_GATE, false):
		parts.append("the key to the Mine's gate")
	if rewards.get(INTRINSIC_STANDARD, false) is bool and rewards.get(INTRINSIC_STANDARD, false):
		parts.append("the intrinsic silk standard")
	for key: String in rewards:
		if key.begins_with(PET_REWARD_PREFIX) and rewards[key] == true:
			var species := Pets.species(key.trim_prefix(PET_REWARD_PREFIX))
			if not species.is_empty():
				parts.append(str(species["name"]))
		elif key.begins_with(RECIPE_REWARD_PREFIX) and rewards[key] == true:
			var recipe := Cooking.recipe(key.trim_prefix(RECIPE_REWARD_PREFIX))
			if not recipe.is_empty():
				parts.append("the %s recipe" % recipe["name"])
	if keepsake_name(str(rewards.get(KEEPSAKE, ""))) != "":
		parts.append("a keepsake (%s)" % keepsake_name(str(rewards[KEEPSAKE])))
	if str(rewards.get(DECOR_REWARD, "")) != "" and not House.piece(str(rewards[DECOR_REWARD])).is_empty():
		parts.append(str(House.piece(str(rewards[DECOR_REWARD])).get("name", rewards[DECOR_REWARD])))
	if one_use_name(str(rewards.get(ONE_USE, ""))) != "":
		parts.append(one_use_name(str(rewards[ONE_USE])))
	return ", ".join(parts)


## A keepsake's name, or "" for none the data has.
static func keepsake_name(keepsake_id: String) -> String:
	if keepsake_id == "" or not DataManager.has_record(TABLE, keepsake_id, KEEPSAKES):
		return ""
	return str(DataManager.get_record(TABLE, keepsake_id, KEEPSAKES).get("display_name", keepsake_id))


## A keepsake's text, "" for one the data has none of.
static func keepsake_text(keepsake_id: String) -> String:
	if keepsake_name(keepsake_id) == "":
		return ""
	return str(DataManager.get_record(TABLE, keepsake_id, KEEPSAKES).get("text", ""))


## A one-use reward the data has (an id of `one_use_rewards`).
static func has_one_use(reward_id: String) -> bool:
	return reward_id != "" and DataManager.has_record(TABLE, reward_id, ONE_USE_REWARDS)


## Whether the reward is the farm's (held by the farm) and not a player's.
static func one_use_of_farm(reward_id: String) -> bool:
	return has_one_use(reward_id) and str(DataManager.get_record(TABLE, reward_id, ONE_USE_REWARDS).get("holder", "player")) == "farm"


## The percent a discount reward takes off, 0 for any other.
static func one_use_pct(reward_id: String) -> int:
	if not has_one_use(reward_id):
		return 0
	return int(DataManager.get_record(TABLE, reward_id, ONE_USE_REWARDS).get("pct", 0))


## "" or what is wrong with a one-use reward's own row: its holder is a player
## or the farm, a percent is 0 to 100, and the ones that are not a discount
## (the free refit, the lab sitter's day) carry none and are the farm's.
static func one_use_problem(reward_id: String) -> String:
	if not has_one_use(reward_id):
		return "no such reward."
	var row: Dictionary = DataManager.get_record(TABLE, reward_id, ONE_USE_REWARDS)
	if not str(row.get("holder", "player")) in ["player", "farm"]:
		return "its holder is not player or farm."
	var pct: int = int(row.get("pct", 0))
	if pct < 0 or pct > 100:
		return "its percent is not 0 to 100."
	if reward_id in FARM_ONLY_USES and (not one_use_of_farm(reward_id) or pct != 0):
		return "it is the farm's and takes no percent."
	return ""


## A one-use reward's name, or "" for none the data has.
static func one_use_name(reward_id: String) -> String:
	if not has_one_use(reward_id):
		return ""
	return str(DataManager.get_record(TABLE, reward_id, ONE_USE_REWARDS).get("display_name", reward_id))


## What the phone says when the reward is given, and when it is used.
static func one_use_held_line(reward_id: String) -> String:
	return _one_use_text(reward_id, "held_line")


static func one_use_used_line(reward_id: String) -> String:
	return _one_use_text(reward_id, "used_line")


static func _one_use_text(reward_id: String, key: String) -> String:
	if not has_one_use(reward_id):
		return ""
	return str(DataManager.get_record(TABLE, reward_id, ONE_USE_REWARDS).get(key, ""))


## The keepsakes a player holds: those of their own quests that are done, here
## or brought done from another farm. A done quest also gives the keepsake of the
## first of its endings that holds. Ids, in the data's order, then the camp's own
## (slice 418). For show only.
static func keepsakes_of(farm: Node, player_id: String) -> Array[String]:
	var out: Array[String] = []
	for quest: Dictionary in quests():
		var keepsake: String = str((quest.get("rewards", {}) as Dictionary).get(KEEPSAKE, ""))
		if keepsake != "" and is_sound(quest) and not keepsake in out and is_done(farm, str(quest["id"]), player_id):
			out.append(keepsake)
		var ending_keepsake: String = _ending_keepsake(farm, quest, player_id)
		if ending_keepsake != "" and not ending_keepsake in out:
			out.append(ending_keepsake)
	# Slice 418: the vote's keepsake goes by its ending, and everyone on the farm holds it.
	var settled: String = VoteCase.keepsake(farm)
	if settled != "" and settled not in out:
		out.append(settled)
	# Slice 437: Chet's notebook, for everyone on the farm too.
	var page: String = HutCase.keepsake(farm)
	if page != "" and page not in out:
		out.append(page)
	var souvenir := KnobCase.keepsake(farm)
	if souvenir != "":
		out.append(souvenir)
	return out


## The keepsake of the ending a done quest had, or "".
static func _ending_keepsake(farm: Node, quest: Dictionary, player_id: String) -> String:
	var endings: Variant = quest.get(ENDINGS, [])
	if not endings is Array or not endings.any(func(ending: Variant) -> bool: return ending is Dictionary and ending.has(KEEPSAKE)):
		return ""
	if not is_sound(quest) or not is_done(farm, str(quest["id"]), player_id):
		return ""
	for ending: Dictionary in endings:
		if offer_holds(farm, ending, [], player_id):
			return str(ending.get(KEEPSAKE, ""))
	return ""


## The skill a reward key names, or "" (the certificate names none).
static func _reward_skill(key: String) -> String:
	if not key.begins_with(XP_PREFIX):
		return ""
	var skill: String = key.trim_prefix(XP_PREFIX)
	return skill if DataManager.has_record(&"skills", skill, "skills") else ""


## A reward's line: the text at a path in dialogue_dispatches.json, or the
## reward's own words when it is no path there.
static func phone_line(reward: String) -> String:
	if reward == "":
		return ""
	if reward.begins_with("umbra/dark/"):
		return UmbraDark.line(reward.trim_prefix("umbra/dark/"))
	var found: Variant = DataManager.get_value(&"dialogue_dispatches", reward)
	return found if found is String else reward


## How a quest's thanks began in older versions: a farm saved then has those words in its
## phone log, and they are no more to be shown again than today's.
const OLD_NOTICES: Array[String] = [
	"MASA: Audit Eve filed. The Manager's note",
	"ODALYS: Your first audit is on file. The form",
	"MASA: Orientation filed. The lease still",
	"CHET: The customer says it reads right, and",
	"CHET: Well, it is back. Not when I said it",
	"BRAM: Two rooms wedged tight and the depth 3 lift running again. That",
	"ORIN: Nobody moves a colony for the length of a greenhouse. The maps get a correction in the morning.",
	"ONDINE QUILL: A log I can plan by, and a robot that says its errors out loud. Wide rings,",
	"ONDINE QUILL: That's five chairs at our table, counting yours, and nobody is missing. I've checked",
	"VANCE: Core certified and logged. The layers are in order, and so is the list of everyone who touched it. Here is the",
	"ODALYS: Gossamer link is up on my board. Your",
	"ODALYS: Project Sunsetting is canceled. The memo",
	"ODALYS: I listened in. I am sorry, and I would do it again. She said the safe number out loud",
	"ODALYS: I have moved seventy people from one",
	"VANCE: The wind log is complete: every gust of the night",
	"BRAM: So you lay on your back under a hole",
	"ODALYS: I looked up B Shift. BNH has them down",
	"ODALYS: Form 12 has come in, signed. B Shift",
	"ODALYS: Two hundred and twelve letters. I run a post",
	"ODALYS: I heard the bell from here. That can",
	"ODALYS: A small card has reached me by post.",
	"ODALYS: I rang the Quiet House this morning.",
	"LIN: Lin: Your curlyhair is ready to come home.",
	"LIN: I read it standing up. Then I read it sitting down,",
	"BUNTING: The zip line is open. Mind the small print!",
	"LIN: Your probe is lying to you. Was. Better.",
	"LIN: Soil in, seed in, water on its way. The",
	"LIN: Nothing planted yet? Look again after you",
	"LIN: That is what it says. Whether it is right",
	"LIN: One calibration on file. I will send The",
	"LIN: I checked your zero against my own scale.",
	"LIN: Three. In spec. I weighed them anyway.",
	"LIN: Fed. They have stopped staring at me. I",
	"BRAM: Two ore or stone seams on the books. So",
	"BRAM: Five nuts, and the wheel is still on. I",
	"BRAM: Every one of them right on the click. I",
	"BRAM: Two fissures, clean. Here is the key. The",
	"BRAM: Bigger walls, same bad coffee. Go on, put",
	"BRAM: Five fissures, and you only complained",
	"BRAM: All five tight. You and the wheels may go",
	"BRAM: Three less things lying about.",
	"BRAM: The south house passed its inspection.",
	"ODALYS: Two pebbles. They do not match. I am",
	"ODALYS: It is in the log. Now it happened.",
	"ODALYS: Your line is on my board and it is",
	"ODALYS: That went in dead center. I heard the",
	"ORIN: A straight row. The beacon has something",
	"ORIN: That is a length, and it holds. The case",
	"ORIN: You wrung that like someone who has done",
	"ORIN: Three little lights where there were",
	"VANCE: Traceable and on time. The license is the farm's; mind",
	"VANCE: One audit with nothing to write down.",
	"BRAM: Two rooms wedged tight and the depth",
	"BRAM: Three cases pried open, and good steel",
	"BRAM: Three kinds of vein, three clean samples.",
	"BRAM: Less loss, and by more than your doubt.",
	"BRAM: A night in the yard and a find from the drifts. It has",
	"BRAM: So you lay under a hole in a volcano and counted until",
	"ODALYS: BNH has B Shift down as “due back shortly”. That was twenty-six years ago. I asked who signs Form 12.",
	"ODALYS: I have a bridge on file, and nobody to blame for it. The form has a box for blame.",
	"ODALYS: I heard the bell from here. That can’t be true, but I am leaving it in. A",
	"ODALYS: The storm has gone by, and everybody is having breakfast. I have",
	"ODALYS: I have thirty-five days on file, give or take. I did",
	"ODALYS: I have moved seventy people to another column and left the light on. There is a small box for you. I waved,",
	"ODALYS: I have closed Evenkeel’s file and opened two hundred and forty. There is a small box for you. The",
	"ODALYS: Gossamer link is up. Your rover uplink lag drops an extra 20 % while that Silk-Spinner spool stays whole in the dish.",
	"ORIN: Put it in the log. My name, spelled properly.",
	"ORIN: So it isn't her clock. Two maps and now",
	"ORIN: Nobody moves a colony for the length",
	"ORIN: One night, two sunsets, and you are still",
	"ORIN: Twice through, and the drift is no worse than the driving. I used to count the breaths",
	"ORIN: Three jars of bad air. Thank you. I will",
	"ORIN: Same as yesterday, I hope. That is the",
	"ORIN: You woke warm, which is more than I managed.",
	"ORIN: One night on the cap. So it is quiet",
	"LIN: A burrow. I have put it down as occupied.",
	"LIN: Good. They were there. I have written",
	"LIN: You went in, and you came out again. Good. I had",
	"VANCE: One core from under the cap, still cold",
	"VANCE: Another core logged. OIRM has asked how long",
	"VANCE: A gauge calibrated in the field, and in time for the window. The",
	"VANCE: Done early, and on the record. I had a red pen ready.",
	"KESTREL: Two. And you sold them nothing. I could",
	"RICK: I checked both ponds. No fish.",
	"ROZ: So it is real. That is one thing off",
	"TIBBY: That was the one! I am nearly sure that",
	"LIN: I read it twice. Once",
	"OTTO: The gray box never raised",
	"PRU: I left a little space",
	"CHET: The wind's gone. The hut",
	"PIM: Again! Again tomorrow!",
	"NANA BEA: The cave went to sleep",
	"PHILIPPA: We have agreed to disagree",
	"TIBBY: White and sleepy, every time",
	"PRU: Asterisk is home. The fine print is finer",
	"FERRO: We measured a whole cave we can't see, by",
	"BRAM: The west house has a key.",
	"BRAM: The south house passed inspection.",
	"BRAM: The far south lot is",
	"POSY: I told Gerald. He leaned a bit. I think that's",
	"ROZ: Roz here. Found the old",
	"ROZ: Edda gets her wax back,",
	"ROZ: That's real wax, and now it's",
	"ROZ: First barrel weighed and paid",
	"RICK: Rick here. I sniffed the",
	"RICK: Every light is green and",
	"RICK: I timed the kettle with your stopwatch. It's",
	"RICK: I put a note on the panel.",
	"RICK: In equals out. I did",
	"CHET: You’ve got the notebook now.",
	"BRAM: Keep the case another week, Doc. I don't",
	"KESTREL: Every card behind this one",
	"CHET: Thanks for not hanging up. They count",
	"KESTREL: Eight, and you kept the",
	"ODALYS: I've put it on your wall: returned to spec, on behalf of the colony. It's for",
	"ODILE: The floats are out, on",
	"ODILE: The water's gone a shade",
	"ODILE: Reeds are up by the",
	"ODILE: Half's in, and the lake's",
	"ODILE: Fan's off and the water's",
	"ODILE: There's a lifeguard chair for",
	"LIN: Entry received. In spec.",
	"LIN: Traceable. Every link.",
	"KESTREL: Reading is in. It holds.",
	"KESTREL: Soil probe row is traceable.",
	"KESTREL: Two digs. I asked for",
	"KESTREL: Rover repaired. Good.",
	"BRAM: 400 meters. Two boots.",
	"BRAM: Suit patched. A seam that",
	"AUD-1T: *chime* Calibration received. This unit's",
	"AUD-1T: *chime* The envelope is under your airlock again. The gauge is",
	"POSY: I told Gerald. He leaned a bit. I think that means",
	"RICK: What a fish.",
	"RICK: I wrote him down. One Old",
	"RICK: He went by the pump house this morning. Slowly",
	"BRAM: Scales disagree. Not mine",
	"CHET: Fuel. Guess: 40 L.",
	"ODILE: We have five buoys and a raft now. They're for",
	"HESTER: I don't mind being wrong. I mind",
	"HESTER: I’ve timed the disappointment. A",
	"HESTER: It sat in the middle.",
	"HESTER: We have seats for the next one. All",
	"ORIN: Merritt filed the sheet and ordered",
	"BRAM: Ten percent off the next standard",
	"CHET: Well, it is back. Late, or",
	"OIRM: Two clean mornings on file. The master audit certificate is issued. Mars has a",
	"MASA: A field zero is a courtesy",
	"MASA: Uplink is clean.",
	"ODALYS: Returned to spec. I have filed it",
	"BRAM: You've got a bigger lab and the same bad coffee.",
	"ORIN: That should keep the dust off the encoder. Your tractor",
]


static func is_old_notice(line: String) -> bool:
	return OLD_NOTICES.any(func(start: String) -> bool: return line.begins_with(start))


## Quest dialogue has no QUEST prefix in the saved phone log. Recover those
## notices from the quest data when a HUD is rebuilt.
static func dialogue_notices() -> Dictionary:
	var notices: Dictionary = {}
	for quest: Dictionary in quests():
		var rewards: Dictionary = quest.get("rewards", {})
		var lines: Array[String] = [str(rewards.get("phone", "")), str(quest.get(JOB_AGAIN_LINE, ""))]
		for ending: Dictionary in quest.get(ENDINGS, []):
			lines.append(str(ending.get("phone", "")))
		for step: Dictionary in quest.get("steps", []):
			lines.append(str(step.get(MINIGAME_LINE, "")))
		for path: String in lines:
			if path != "":
				var notice: String = PlayerText.clean("%s: %s" % [giver_name(quest), phone_line(path)])
				notices[notice] = true
				if quest.get("giver") == "odalys":
					notices[TransferCase.hers(notice)] = true  # Form T-4 changes how she signs.
		var held: String = one_use_held_line(str(rewards.get(ONE_USE, "")))
		if held != "":
			notices[PlayerText.clean(held)] = true
	return notices


## What the giver says when the quest is paid, as a path or the words: the
## `phone` of the first of the quest's `endings` whose check holds, or the
## reward's own `phone` when it has no endings or none holds. _finish() asks
## before it pays, so the quest's own reward (its credits, its lab XP) is not
## in what an ending's check reads.
## An ending changes the words, and may name its own keepsake (keepsakes_of); every
## ending pays the same. Which one it was is not kept, so a check that names a
## keepsake has to stay true for good.
static func ending_line(farm: Node, quest: Dictionary, present: Array[String], owner: String = "") -> String:
	var endings: Variant = quest.get(ENDINGS, [])
	if endings is Array:
		for ending: Variant in endings:
			if ending is Dictionary and offer_holds(farm, ending, present, owner):
				return str(ending.get("phone", ""))
	var rewards: Dictionary = quest.get("rewards", {})
	return str(rewards.get("phone", ""))


## The giver as the phone's other lines name them: "VANCE", "OIRM".
static func giver_name(quest: Dictionary) -> String:
	var giver: String = str(quest.get("giver", "quest"))
	return GIVER_NAMES.get(giver, giver.to_upper())


## Givers whose phone name is not their id in capitals.
const GIVER_NAMES: Dictionary = { "aud1t": "AUD-1T", "rill": "RICK", "ondine": "ONDINE QUILL", "nana": "NANA BEA",
	# The people where the shuttle lands [PLACEHOLDER].
	"phobos_desk": "PHOBOS DESK", "phobos_stores": "PHOBOS STORES", "deimos_stores": "DEIMOS STORES",
	"deimos_watch": "DEIMOS WATCH", "belt_kitchen": "BELT KITCHEN", "belt_dock": "BELT DOCK" }
const MASA_TAIL: String = " - Desk 4, MASA"


## The giver's own line, then what counts today. Masa's sign-off is its own last line.
static func daily_ask_line(giver: String, said: String, step: String) -> String:
	var body: String = said.strip_edges()
	var signed: bool = body.ends_with(MASA_TAIL)
	if signed:
		body = body.trim_suffix(MASA_TAIL).strip_edges()
	var line: String = "%s: %sToday's ask: %s" % [giver, "" if body == "" else body + " ", step]
	if signed:
		line += "\n" + MASA_TAIL.strip_edges()
	return line


## A title at the end of a sentence: with a full stop, unless it ends in a mark of its own
## ("Mass: Approx.", "Whose Meter?").
static func title_sentence(title: String) -> String:
	return title if title.right(1) in [".", "?", "!", "…"] else title + "."


## Append the objective unless it is already in the offer, then sign off.
static func new_quest_line(giver: String, title: String, said: String, step: String) -> String:
	var body: String = said.strip_edges()
	var signed: bool = body.ends_with(MASA_TAIL)
	if signed:
		body = body.trim_suffix(MASA_TAIL)
	var line: String = "%s: New quest, %s" % [giver, title_sentence(title)]
	if body != "":
		line += " " + body
	if step != "" and not body.contains(step):
		line += " " + step
	if signed:
		line += "\n" + MASA_TAIL.strip_edges()
	return line


## Whether data_problem() finds nothing wrong with `quest`. The data file does not change while the game
## runs and every look at the quests asks this of all of them, so a clean quest is remembered until the
## table or the quest itself is another one. A quest with a problem is checked again each time.
static func is_sound(quest: Dictionary) -> bool:
	var table: Dictionary = DataManager._section_index(TABLE, SECTION)
	if not is_same(table, _sound_table) or table.size() != _sound_size:
		_sound_table = table
		_sound_size = table.size()
		_sound.clear()
	var id: Variant = quest.get("id")
	if _sound.has(id) and is_same(_sound[id], quest):
		return true
	if data_problem(quest) != "":
		return false
	_sound[id] = quest
	return true


## "" or what is wrong with a quest as the data file has it. update() leaves
## such a quest alone, and tests/test_quests.gd holds the shipped file to this.
static func data_problem(quest: Dictionary, character: Dictionary = {}) -> String:
	if quest.get("kind") == "first" or quest.has("first"):
		var rule: Variant = quest.get("first")
		if quest.get("kind") != "first" or quest.get("scope") != SCOPE_PLAYER or quest.has("accept") or not rule is Dictionary or quest.get("repeatable", false):
			return "First finds need a player and a first block."
		for key: String in ["from", "uses"]:
			if not _all_text(rule.get(key)) or rule[key].is_empty() or "*" in rule[key]:
				return "First finds need pickup and use counters."
		if not quest.get("offer_line") is String or quest.offer_line.strip_edges() == "":
			return "First finds need a pickup line."
		if not FabRules.positive_count(rule.get("order")):
			return "First finds need an order."
		if not quest.get("steps") is Array or quest.steps.size() != 1 or not quest.steps[0] is Dictionary:
			return "First finds teach one step."
		var use: Dictionary = quest.steps[0]
		if use.get("check") != "counter" or use.get("whose") == WHOSE_FARM or use.get("at_least", 1) != 1 or use.get("ever", false):
			return "First finds need a single personal use."
		if use.get("counter") != rule.uses[0] or rule.uses.slice(1) != use.get("also", []):
			return "The step must count the uses of the find."
	if quest.has("accept") and not quest["accept"] is bool:
		return "accept must be true or false."
	if quest.get("accept", false):
		if quest.get("scope") != SCOPE_PLAYER or is_daily(quest) or quest.get("repeatable", false):
			return "accept quests must be non-repeatable player quests."
		if quest.get("giver") not in NpcMoods.IDS:
			return "accept quests need a known character giver."
	var gate_sets: Array = [quest.get("gates", {})]
	if quest.get(ANY_GATE) is Array:
		gate_sets.append_array(quest[ANY_GATE])
	for gates: Variant in gate_sets:
		if not gates is Dictionary:
			return "gates must be an object."
		for key: String in ["mood", "friendship"]:
			if not gates.has(key):
				continue
			var issue: String = npc_gate_problem(key, gates[key], character)
			if issue != "":
				return issue
			if key == "friendship" and quest.get("scope") != SCOPE_PLAYER:
				return "friendship gates require scope player."
	var steps: Variant = quest.get("steps")
	if not steps is Array or (steps as Array).is_empty():
		return "it has no steps."
	var ids: Array[String] = []
	for step: Variant in steps:
		if not step is Dictionary:
			return "a step is not a dictionary."
		var id: Variant = step.get("id", "")
		if not id is String or id == "" or id in ids:
			return "a step has no id, or two steps have the same id."
		ids.append(id)
		if str(step.get("check", "")) == "quest_job" and (not step.get("quest") is String or step["quest"] == ""):
			return "step '%s' looks for a quest's job and names no quest." % id
		if step.get("check") == "side_stage" and not SideCase.valid_check(step):
			return "Invalid side quest or stage in step '%s'." % id
		if str(step.get("check", "")) == "relay_spool":
			if not step.get("species") is String or step["species"] == "":
				return "step '%s' checks the relay spool and names no species." % id
			if DataManager.get_record(&"tarantula_species", StringName(step["species"])).is_empty():
				return "step '%s' checks the relay spool for unknown species '%s'." % [id, step["species"]]
		if str(step.get("check", "")) == "colony_in_tolerance":
			if not step.get("species") is String or DataManager.get_record(&"tarantula_species", StringName(step["species"])).is_empty():
				return "step '%s' checks a colony's climate and names no known species." % id
		if str(step.get("check", "")) == "larder_crate":
			var crate_is: Variant = step.get("is")
			if not crate_is is Array or (crate_is as Array).is_empty():
				return "step '%s' checks the Larder crate and names no crate states." % id
			for crate_state: Variant in crate_is:
				if not crate_state is String or not str(crate_state) in GameState.LARDER_CRATES:
					return "step '%s' checks the Larder crate for unknown state '%s'." % [id, crate_state]
		if str(step.get("check", "")) == "larder_stage_at_least":
			var target_stage: Variant = step.get("at_least")
			if not (target_stage is int or target_stage is float) or int(target_stage) < 1 or int(target_stage) > GameState.LARDER_STAGE_MAX:
				return "step '%s' checks Larder stage with an invalid 'at_least'." % id
		if str(step.get("check", "")) == "silk_stock":
			if not step.get("species") is String or step["species"] == "":
				return "step '%s' checks silk stock and names no species." % id
			if DataManager.get_record(&"tarantula_species", StringName(step["species"])).is_empty():
				return "step '%s' checks silk stock for unknown species '%s'." % [id, step["species"]]
		if str(step.get("check", "")) == "zone_visited":
			if not step.get("zone") is String or step["zone"] == "" or not ZoneData.has_zone(StringName(step["zone"])):
				return "step '%s' checks zone_visited with unknown zone '%s'." % [id, step.get("zone", "")]
		if str(step.get("check", "")) == "depth_reached":
			if not step.get("zone") is String or step["zone"] == "" or not ZoneData.has_zone(StringName(step["zone"])):
				return "step '%s' checks depth_reached with unknown zone '%s'." % [id, step.get("zone", "")]
			var target_depth: Variant = step.get("depth")
			if not (target_depth is int or (target_depth is float and float(target_depth) == floorf(float(target_depth)))) or int(target_depth) < 1 or ZonePresence.place_problem(str(step["zone"]), int(target_depth)) != "":
				return "step '%s' checks depth_reached with an invalid 'depth'." % id
		if str(step.get("check", "")) == "find_in_zone":
			if not step.get("zone") is String or step["zone"] == "" or not ZoneData.has_zone(StringName(step["zone"])):
				return "step '%s' checks find_in_zone with unknown zone '%s'." % [id, step.get("zone", "")]
			var find_val: Variant = step.get("find", "")
			var species_val: Variant = step.get("species", "")
			var has_find: bool = find_val is String and find_val != ""
			var has_species: bool = species_val is String and species_val != ""
			if not has_find and not has_species:
				return "step '%s' checks find_in_zone and names no find or species." % id
			if has_find and has_species:
				return "step '%s' checks find_in_zone and names both a find and a species." % id
			if has_species and DataManager.get_record(&"tarantula_species", StringName(species_val)).is_empty():
				return "step '%s' checks find_in_zone for unknown species '%s'." % [id, species_val]
		if str(step.get("check", "")) == "lift_repaired":
			if not _names_repairable_lift(step):
				return "step '%s' checks lift_repaired for a lift nobody can repair." % id
		if str(step.get("check", "")) == "probe_read" and not _names_probe_read(step):
			return "step '%s' checks probe_read for a read nobody can make." % id
		if str(step.get("check", "")) == "field_calibrated" and not _names_field_calibration(step):
			return "step '%s' checks field_calibrated for a calibration nobody can make." % id
		if step.has("also") and (step.get("check") != "counter" or not _all_text(step.also)
				or step.also.is_empty() or step.get("counter") in step.also or quest.get("kind") != "first"):
			return "Extra counters must be distinct first find uses."
		if step.has(ROVER_FIELD):
			if str(step.get("check", "")) != "counter" or str(step.get("counter", "")) != ROVER_COUNTER:
				return "step '%s' names a rover and is not a %s counter." % [id, ROVER_COUNTER]
			if not step[ROVER_FIELD] is String or step[ROVER_FIELD] != ROVER_OWN:
				return "step '%s' names a rover that is not '%s'." % [id, ROVER_OWN]
		if step.has(MINIGAME_LINE) and not step.has("minigame"):
			return "step '%s' has a mini-game line and no mini-game." % id
		if step.has("minigame"):
			if not step["minigame"] is String or not step["minigame"] in MINIGAMES:
				return "step '%s' has a mini-game this build does not have." % id
			if step["minigame"] == MinigameScore.WRING_THE_BLOCKS:
				if not is_stack_step(step):
					return "step '%s' has Wring the Blocks and is not a counter of built stacks." % id
			elif step["minigame"] == MinigameScore.THREAD_THE_SPOOL:
				if not is_seat_step(step):
					return "step '%s' has Thread the Spool and is not a counter of seated spools." % id
			elif step["minigame"] == MinigameScore.TORQUE_TO_SPEC:
				if not is_service_step(step):
					return "step '%s' has Torque to Spec and is not a counter of wheel services." % id
			elif step_instrument(step) == "":
				return "step '%s' has a mini-game and is not a count of one instrument's cal_log rows." % id
			else:
				# The instrument picks the bench game (MinigameScore.game_for): a step
				# must name one its instrument plays, or it would never be offered.
				var plays: Array[String] = MinigameScore.games_in_data(step_instrument(step))
				if not plays.is_empty() and not step["minigame"] in plays:
					return "step '%s' names %s and its instrument plays %s." % [id, step["minigame"], " or ".join(plays)]
			if step.has(MINIGAME_LINE) and (not step[MINIGAME_LINE] is String or step[MINIGAME_LINE] == ""):
				return "step '%s' has a mini-game line that is not text." % id
	for step: Variant in steps:
		if str(step.get("check", "")) == "beacons_placed" and step_need(step) > LavaHub.SPOTS.size():
			return "step '%s' wants more beacons than there are spots." % str(step.get("id", ""))
	if quest.has(BOARD_KEY) and quest[BOARD_KEY] != NoticeBoard.FARM:
		return "its board is not one there is (farm)."
	if quest.has(BOARD_KEY) and (str(quest.get("scope", SCOPE_FARM)) != SCOPE_FARM or is_daily(quest)):
		return "a board quest must be a farm quest and not a daily ask."
	for step: Variant in steps:
		if step.has(PROMPT_KEY) and (not step[PROMPT_KEY] is String or not InputMap.has_action(StringName(step[PROMPT_KEY]))):
			return "step '%s' has a prompt that is not an input action." % str(step.get("id", ""))
	if quest.has(CAMP) and (not quest[CAMP] is String or not Camp.has_camp(quest[CAMP])):
		return "its camp is not a zone that has one."
	var lab_gate: Variant = (quest.get("gates", {}) as Dictionary).get("lab_gate") if quest.get("gates") is Dictionary else null
	if lab_gate != null:
		var known: bool = false
		for row: Dictionary in DataManager.get_records(&"skills", "lab_gates"):
			known = known or str(row.get("id", "")) == str(lab_gate)
		if not lab_gate is String or not known:
			return "its lab_gate is not a row of the lab's gates."
	if quest.has("zone") and (not quest["zone"] is String or not ZoneData.has_zone(StringName(quest["zone"]))):
		return "its zone is not one data/zones.json has."
	for key: String in ["gates", "offer", "closed_when", "rewards"]:
		if quest.has(key) and not quest[key] is Dictionary:
			return "'%s' is not a dictionary." % key
	if QuestQueue.problem(quest) != "":
		return QuestQueue.problem(quest)
	if quest.has(OFFER_LINE_AHEAD) and (not quest[OFFER_LINE_AHEAD] is String or quest[OFFER_LINE_AHEAD] == ""):
		return "'offer_line_ahead' is not text."
	var offer: Dictionary = quest.get("offer", {})
	if str(offer.get("when", "")).trim_prefix(NOT_PREFIX) == "lift_repaired" and not _names_repairable_lift(offer):
		return "its offer checks lift_repaired for a lift nobody can repair."
	if str(offer.get("when", "")).trim_prefix(NOT_PREFIX) == "probe_read" and not _names_probe_read(offer):
		return "its offer checks probe_read for a read nobody can make."
	if str(offer.get("when", "")).trim_prefix(NOT_PREFIX) == "field_calibrated" and not _names_field_calibration(offer):
		return "its offer checks field_calibrated for a calibration nobody can make."
	var closed: Dictionary = quest.get("closed_when", {})
	if str(closed.get("when", "")).trim_prefix(NOT_PREFIX) == "lift_repaired" and not _names_repairable_lift(closed):
		return "its closed_when checks lift_repaired for a lift nobody can repair."
	for condition: Dictionary in [offer, closed]:
		if str(condition.get("when", "")).trim_prefix(NOT_PREFIX) == "side_stage" and not SideCase.valid_check(condition):
			return "Invalid side quest or stage in offer."
	if str(closed.get("when", "")).trim_prefix(NOT_PREFIX) == "probe_read" and not _names_probe_read(closed):
		return "its closed_when checks probe_read for a read nobody can make."
	if str(closed.get("when", "")).trim_prefix(NOT_PREFIX) == "field_calibrated" and not _names_field_calibration(closed):
		return "its closed_when checks field_calibrated for a calibration nobody can make."
	if (quest.get("rewards", {}) as Dictionary).has(SHUTTLE_LICENSE):
		var license: Variant = (quest["rewards"] as Dictionary)[SHUTTLE_LICENSE]
		if typeof(license) != TYPE_BOOL or not license:
			return "its shuttle_license reward is not true."
		if str(quest.get("scope", SCOPE_FARM)) != SCOPE_FARM or is_daily(quest):
			return "the shuttle license is the farm's: a farm quest that is not a daily ask."
	if (quest.get("rewards", {}) as Dictionary).has(MINE_GATE):
		var gate_key: Variant = (quest["rewards"] as Dictionary)[MINE_GATE]
		if typeof(gate_key) != TYPE_BOOL or not gate_key:
			return "its mine_gate reward is not true."
		if str(quest.get("scope", SCOPE_FARM)) != SCOPE_FARM or is_daily(quest):
			return "the Mine's gate is the farm's: a farm quest that is not a daily ask."
	if (quest.get("rewards", {}) as Dictionary).has(INTRINSIC_STANDARD):
		var intrinsic_flag: Variant = (quest["rewards"] as Dictionary)[INTRINSIC_STANDARD]
		if typeof(intrinsic_flag) != TYPE_BOOL or not intrinsic_flag:
			return "its intrinsic_standard reward is not true."
		if str(quest.get("scope", SCOPE_FARM)) != SCOPE_FARM or is_daily(quest):
			return "the intrinsic silk standard is the farm's: a farm quest that is not a daily ask."
	var decor_rw: Variant = (quest.get("rewards", {}) as Dictionary).get(DECOR_REWARD)
	if decor_rw != null and (not decor_rw is String or House.piece(str(decor_rw)).is_empty()):
		return "its decor reward is not a decor piece."
	var pet_rewards: Dictionary = quest.get("rewards", {})
	for key: String in pet_rewards:
		if key.begins_with(PET_REWARD_PREFIX):
			if Pets.species(key.trim_prefix(PET_REWARD_PREFIX)).is_empty() or pet_rewards[key] != true:
				return "its pet reward must name a known species and be true."
			if not Pets.source_exists("quest", key.trim_prefix(PET_REWARD_PREFIX)):
				return "its pet reward has no pet_quest_<species> xp source."
			if str(quest.get("scope", SCOPE_FARM)) != SCOPE_PLAYER or is_daily(quest) or quest.has("closed_when"):
				return "a pet reward is for a player's own quest that is not a daily ask and has no closed_when."
	for key: String in pet_rewards:
		if key.begins_with(RECIPE_REWARD_PREFIX) and (typeof(pet_rewards[key]) != TYPE_BOOL or not pet_rewards[key] or Cooking.recipe(key.trim_prefix(RECIPE_REWARD_PREFIX)).is_empty()):
			return "its recipe reward must name a real recipe and be true."
	var keepsake: Variant = (quest.get("rewards", {}) as Dictionary).get(KEEPSAKE)
	if keepsake != null:
		if not keepsake is String or not DataManager.has_record(TABLE, keepsake, KEEPSAKES):
			return "its keepsake is not one the data has."
		# Held by having done the quest: so only a player's own, done once, and
		# never one that can be closed with nothing paid.
		if str(quest.get("scope", SCOPE_FARM)) != SCOPE_PLAYER or is_daily(quest) or quest.has("closed_when"):
			return "a keepsake is for a player's own quest that is not a daily ask and has no closed_when."
	var one_use: Variant = (quest.get("rewards", {}) as Dictionary).get(ONE_USE)
	if one_use != null:
		if not one_use is String or not has_one_use(one_use):
			return "its one-use reward is not one the data has."
		if one_use_problem(one_use) != "":
			return "its one-use reward is wrong: %s" % one_use_problem(one_use)
		if is_daily(quest):
			return "a daily ask pays no one-use reward."
		if one_use_of_farm(one_use) != (str(quest.get("scope", SCOPE_FARM)) == SCOPE_FARM):
			return "a one-use reward of a player is for a player's own quest, and one of the farm's for a farm quest."
	if DailyOffers.problem(offer) != "":
		return DailyOffers.problem(offer)
	if str(offer.get("when", "")) in DailyOffers.CHECKS and not is_daily(quest):
		return "its offer is a daily ask's, and it is not one."
	if is_daily(quest):
		if str(quest.get("scope", SCOPE_FARM)) != SCOPE_PLAYER:
			return "a daily ask is not a player's own (scope player)."
		if int((quest.get("rewards", {}) as Dictionary).get("quest_points", 0)) != 0:
			return "a daily ask pays quest points."
	if quest.has(ANY_GATE):
		if not quest[ANY_GATE] is Array or (quest[ANY_GATE] as Array).is_empty():
			return "'any_gate' is not a list, or is empty."
		for gates: Variant in quest[ANY_GATE]:
			if not gates is Dictionary or (gates as Dictionary).is_empty():
				return "'any_gate' has an entry that is not a dictionary of gates."
	if quest.has(JOB):
		var job: Variant = quest[JOB]
		if not job is Dictionary or str(quest.get("scope", SCOPE_FARM)) != SCOPE_FARM:
			return "'job' is not a dictionary, or the quest is not the farm's."
		for key: String in JOB_TEXTS:
			if not job.get(key) is String or job[key] == "":
				return "'job' has no %s." % key
		for key: String in ["pay", "min_tier", "due_in_days", "bench_minutes", "flat_cut_pct"]:
			if job.has(key) and not (job[key] is int or job[key] is float):
				return "'job' has a %s that is not a number." % key
		for key: String in ["job_id", "due_day", "accepted_day", "at_bench", "quest", "min_band", "area"]:
			if job.has(key):
				return "'job' has '%s', which is not a quest job's to say." % key
	if quest.has(JOB_AGAIN_LINE) and (not quest.has(JOB) or not quest[JOB_AGAIN_LINE] is String or quest[JOB_AGAIN_LINE] == ""):
		return "'job_again_line' is not text, or the quest has no job."
	if quest.has(ENDINGS):
		if not quest[ENDINGS] is Array or (quest[ENDINGS] as Array).is_empty():
			return "'endings' is not a list, or is empty."
		var ending_ids: Array[String] = []
		for ending: Variant in quest[ENDINGS]:
			if not ending is Dictionary:
				return "an ending is not a dictionary."
			var ending_id: Variant = ending.get("id", "")
			if not ending_id is String or ending_id == "" or ending_id in ending_ids:
				return "an ending has no id, or two endings have the same id."
			ending_ids.append(ending_id)
			if not ending.get("when") is String or not ending.get("phone") is String or ending["phone"] == "":
				return "ending '%s' has no check (when) or no line (phone)." % ending_id
			if not when_known(ending["when"]):
				return "ending '%s' has a check (when) this build does not have." % ending_id
			if ending.has(KEEPSAKE) and (not ending[KEEPSAKE] is String or not DataManager.has_record(TABLE, ending[KEEPSAKE], KEEPSAKES)):
				return "ending '%s' names a keepsake the data does not have." % ending_id
			if str(ending["when"]).trim_prefix(NOT_PREFIX) == "lift_repaired" and not _names_repairable_lift(ending):
				return "ending '%s' checks lift_repaired for a lift nobody can repair." % ending_id
			if str(ending["when"]).trim_prefix(NOT_PREFIX) == "probe_read" and not _names_probe_read(ending):
				return "ending '%s' checks probe_read for a read nobody can make." % ending_id
			if str(ending["when"]).trim_prefix(NOT_PREFIX) == "field_calibrated" and not _names_field_calibration(ending):
				return "ending '%s' checks field_calibrated for a calibration nobody can make." % ending_id
	return ""


static func npc_gate_problem(key: String, gate: Variant, character: Dictionary = {}) -> String:
	var field: String = "in" if key == "mood" else "at_least"
	var issue: String = NpcMoods._fields(gate, ["npc", field])
	if issue != "":
		return key + ": " + issue
	if gate["npc"] not in NpcMoods.IDS:
		return key + ": unknown npc '%s'." % str(gate["npc"])
	if key == "friendship":
		if not NpcMoods._whole(gate[field], 0, 100):
			return "friendship at_least must be a whole number from 0 to 100."
	else:
		var definition: Dictionary = character if character.get("id") == gate["npc"] else NpcMoods.definition(gate["npc"])
		var moods: Variant = definition.get("moods", {})
		if not gate[field] is Array or gate[field].is_empty():
			return "mood in must be a non-empty list."
		for mood: Variant in gate[field]:
			if not moods is Dictionary or not moods.has(mood):
				return "mood: unknown mood '%s' for %s." % [str(mood), gate["npc"]]
	return ""


## Givers who hand out one story quest at a time.
const ONE_AT_A_TIME: Array[String] = ["bram"]


## True when this farm story quest must wait: its giver gives one at a time, and has another story
## quest under way, or one listed before it (the older) that is offered and not yet taken. The
## older one is taken first, and this one on the next offering look after it is done. A story the
## player has already begun never waits: its quest is what tells them how it goes on.
static func giver_is_busy(farm: Node, quest: Dictionary, state: Dictionary, present: Array[String]) -> bool:
	var giver: String = str(quest.get("giver", ""))
	if not giver in ONE_AT_A_TIME or str(quest.get("kind", "")) != "story" or is_begun(farm, quest):
		return false
	var older: bool = true
	for other: Dictionary in quests():
		if str(other["id"]) == str(quest["id"]):
			older = false
			continue
		if str(other.get("giver", "")) != giver or str(other.get("kind", "")) != "story" \
				or str(other.get("scope", SCOPE_FARM)) != SCOPE_FARM or other.get("accept", false) or not is_sound(other):
			continue
		if state.has(str(other["id"])):
			if int((state[str(other["id"])] as Dictionary)["done"]) < 0:
				return true
		elif older and is_offered(farm, other, present, ""):
			return true
	return false


## True when a quest offered on a story's stage is past the first stage of its `is` list. At the
## first one the giver only has something to say; every later one is something a player did.
static func is_begun(farm: Node, quest: Dictionary) -> bool:
	var offer: Dictionary = quest.get("offer", {})
	if str(offer.get("when", "")) != "state_is" or not offer.get("is") is Array or not str(offer.get("state", "")) in STATES:
		return false
	return (offer["is"] as Array).find(str(farm.get(str(offer["state"])))) > 0


## Host: start a validated explicit offer with the usual counting baselines.
static func accept_offer(farm: Node, quest: Dictionary, owner: String) -> void:
	var present: Array[String] = [owner]
	var own: Dictionary = farm.player_quest_state.get_or_add(owner, {})
	own[quest["id"]] = _accepted(farm, quest, present, owner)
	if quest.get("kind") == "first":
		first_notice(farm, owner, quest, false)
	_update_one(farm, quest, own, present, false, owner)
	farm.quests_changed.emit()


## Pickups and prior uses are permanent. Only the normal quest entry needs saving.
static func _knows(farm: Node, who: String, counters: Array) -> bool:
	for counter: String in counters:
		if _action_count(farm, counter, who) > 0:
			return true
	return false


static func _ready_first(farm: Node, quest: Dictionary, who: String) -> bool:
	if not gates_hold(farm, quest.get("gates", {}), [who], who) or not any_gate_holds(farm, quest, [who], who) \
			or not offer_holds(farm, quest.get("offer", {}), [who], who):
		return false
	match quest.id:
		"first_stone":
			return farm.stone >= StonePieces.COSTS.min()
		"first_fish":
			# Rick's own first catch comes first, and a fish must be there to sell now: a released
			# one or one on the wall is not.
			if farm.quest_state.get("somethings_biting", {}).get("done", -1) < 0:
				return false
			for fish: Dictionary in Fishing.fish_items(farm, who):
				if Fishing.quote(farm, who, fish["species"], fish["id"])["ok"]:
					return true
			return false
		"first_ore":
			return FabRules.problem(farm, DataManager.get_record(&"fab_recipes", "stone_pickaxe", "recipes"), who) == ""
		"first_dew":
			var line: Dictionary = DataManager.get_record(&"trade_rates", "sell_greens", "lines")
			return TradeRules.problem(farm, line, "sell", 1, who, GameClock.get_day_index()) == ""
		"first_tin":
			# Packs feed spice crops only. A planted crop already has its starter.
			if farm.walk_collectibles.get("nutrient_pack", 0) < 1:
				return false
			var day: int = GameClock.get_day_index()
			for tray: Dictionary in farm.hydro_trays.values():
				if not HydroRules.is_ready(tray, day) and "feed_nutrient_pack" not in HydroRules.tended(tray) and HydroRules._bonus_ok(tray):
					return true
			var room := false
			for slot: int in HydroRules.slot_count(farm.skill_level("hydroponics", who)):
				if HydroRules.tray(farm, slot).is_empty():
					room = true
					break
			if not room:
				return false
			for crop: Dictionary in DataManager.get_records(&"hydro_crops", "crops"):
				if not HydroRules.is_spice(crop) or farm.skill_level("hydroponics", who) < crop.min_level:
					continue
				if farm.credits >= crop.solution_cost and HydroRules.was_found(farm, crop.item) \
						and HydroRules.shortage(farm, HydroRules.needs(farm, crop)) == "":
					return true
			return false
	return true


## A find waits for the opening errands, but the audit comes on its own.
static func _opening_busy(farm: Node, who: String) -> bool:
	if who == GameState.HOST_PLAYER_ID and farm.tractor_job < GameState.TRACTOR_JOB_DONE:
		return true
	var open: Array[String] = []
	for row: Dictionary in QuestLog.open_of(farm, who):
		open.append(str(row.id))
	for id: Variant in DataManager.get_value(&"quest_places", "opening", []):
		if str(id) != "warmly_dispatch" and str(id) in open:
			return true
	return false


## One card open at a time, and from day three on one a day (a skip counts too).
static func _first_blocked(own: Dictionary) -> bool:
	var day: int = GameClock.get_day_index()
	for quest: Dictionary in quests():
		if quest.get("kind") != "first" or not is_sound(quest) or not own.has(quest.id):
			continue
		var entry: Dictionary = own[quest.id]
		if entry.done < 0 or (day > 2 and entry.accepted == day):
			return true
	return false


## Pick the first ready card only on the host, after a pickup or a gate change.
static func next_first(farm: Node, who: String) -> void:
	if who == GameState.MANAGER_ID or farm.robots.has(who) or not farm.action_counts.has(who):
		return
	if _opening_busy(farm, who):
		return
	var own: Dictionary = farm.player_quest_state.get(who, {})
	if _first_blocked(own):
		return
	var next: Dictionary = {}
	for quest: Dictionary in quests():
		if quest.get("kind") != "first" or not is_sound(quest) or own.has(quest.id):
			continue
		var rule: Dictionary = quest.first
		if not _knows(farm, who, rule["from"]) or _knows(farm, who, rule.uses):
			continue
		if (next.is_empty() or rule.order < next.first.order) and _ready_first(farm, quest, who):
			next = quest
	if not next.is_empty():
		accept_offer(farm, next, who)


## Settle duplicate cards and newly shipped lessons before the load's first update.
## Day zero keeps an unseen closure out of today's allowance.
static func settle_first(farm: Node) -> void:
	var players: Array = farm.action_counts.keys()
	for id: String in farm.player_quest_state:
		if id not in players:
			players.append(id)
	for who: String in players:
		var own: Dictionary = farm.player_quest_state.get(who, {})
		var opened: bool = false
		for quest: Dictionary in quests():
			if quest.get("kind") != "first" or not is_sound(quest):
				continue
			if own.has(quest.id):
				if own[quest.id].done < 0:
					if opened:
						own[quest.id].steps_done.clear()
						own[quest.id].done = own[quest.id].accepted
					opened = true
				continue
			if quest.id in farm.quests_known or not farm.action_counts.has(who):
				continue
			if _knows(farm, who, quest.first["from"]) or _knows(farm, who, quest.first.uses):
				var closed: Dictionary = _accepted(farm, quest, [who], who)
				closed.accepted = 0
				closed.done = 0
				own[quest.id] = closed
				farm.player_quest_state[who] = own


## Host: one line in the phone log, as every quest line is. A guest gets it with the log.
static func first_notice(farm: Node, owner: String, quest: Dictionary, finished: bool) -> void:
	if FarmCommands.guest:
		return
	var prefix := "NEW THINGS: "
	if owner != farm.local_player_id or CoopSession.players.size() > 1:
		prefix += "%s: " % CoopUI.player_name(owner, farm)
	if finished:
		farm.post_phone(prefix + "%s done. %s." % [quest.title, reward_text(quest)], owner)
	else:
		farm.post_phone(prefix + "%s %s" % [quest.offer_line, quest.steps[0].text], owner)


# --- Offering -----------------------------------------------------------------

## Whether the quest's own gates and its offer hold, and no other quest goes first.
static func is_offered(farm: Node, quest: Dictionary, present: Array[String], owner: String = "") -> bool:
	return quest.get("kind") != "first" and not QuestQueue.waits(farm, quest) and gates_hold(farm, quest.get("gates", {}), present, owner) and any_gate_holds(farm, quest, present, owner) \
			and offer_holds(farm, quest.get("offer", {}), present, owner)


## `any_gate`: a list of gates dictionaries, and one of them must hold (each as
## gates_hold reads it, so all of that one's keys). A quest with none is open.
static func any_gate_holds(farm: Node, quest: Dictionary, present: Array[String], owner: String = "") -> bool:
	if not quest.has(ANY_GATE):
		return true
	var list: Variant = quest[ANY_GATE]
	if list is Array:
		for gates: Variant in list:
			if gates is Dictionary and gates_hold(farm, gates, present, owner):
				return true
	return false


## All of a quest's gates (section 5.2). For a gate on a player's own level or
## points, the highest among the players on the farm counts (section 5.6). A gate
## this build can't read is shut. For a player's own quest (`owner`), `present`
## is that player alone and `quest_done` also reads their own quests.
static func gates_hold(farm: Node, gates: Dictionary, present: Array[String], owner: String = "") -> bool:
	for key: Variant in gates:
		var gate: Variant = gates[key]
		match str(key):
			"mood":
				if npc_gate_problem("mood", gate) != "" or NpcMoods.view(farm, gate["npc"]).get("mood") not in gate["in"]:
					return false
			"friendship":
				if owner == "" or npc_gate_problem("friendship", gate) != "" or int(NpcMoods.bond(farm, gate["npc"], owner)["friendship"]) < int(gate["at_least"]):
					return false
			"lab_level":
				if farm.lab_level() < int(gate):
					return false
			"lab_gate":
				# A lab gate row (data/skills.json lab_gates), as the lab level or a kept row opens it.
				if not farm.lab_gate_open(str(gate)):
					return false
			"band":
				if farm.credibility_band_index() < farm._band_index_named(str(gate)):
					return false
			"credibility":
				if int(farm.credibility) < int(gate):
					return false
			"skill":
				if not gate is Dictionary or _best_level(farm, str(gate.get("id", "")), present) < int(gate.get("level", 1)):
					return false
			"total_level":
				# Scale earned levels from the original seven skills, just like milestone titles.
				if _best_level(farm, "total", present) < Cosmetics.title_level(int(gate), farm.skill_ids().size()):
					return false
			"quest_points":
				if best_quest_points(farm, present) < int(gate):
					return false
			"quest_done":
				for id: Variant in (gate if gate is Array else [gate]):
					if not is_done(farm, str(id), owner) and not _met_lapsed_starter(farm, str(id), present):
						return false
			"found_blocks":
				# The farm's: blocks are shared, whoever dug them up.
				if (farm.found_blocks as Dictionary).size() < int(gate):
					return false
			_:
				return false
	return true


## A farm older than Lin's starter jobs can still do the work. Use the original
## step for the story gate without creating or paying a starter on that farm.
static func _met_lapsed_starter(farm: Node, id: String, present: Array[String]) -> bool:
	if id not in ["first_calibration", "read_the_probe"] or farm.quest_state.has(id):
		return false
	var starter: Dictionary = DataManager.get_record(TABLE, id, SECTION)
	if not is_sound(starter) or not offer_lapsed(starter.get("offer", {}), farm.quest_state):
		return false
	var step: Dictionary = starter.steps[0]
	return check_value(farm, step, present) >= step_need(step)


## `closed_when` (a step check): true when it holds for a quest that was never
## offered. The quest is then marked done with nothing paid, so nothing gated on
## it is stuck behind an offer that can't come.
static func _closed(farm: Node, quest: Dictionary, present: Array[String], owner: String = "") -> bool:
	var closed: Dictionary = quest.get("closed_when", {})
	if closed.is_empty():
		return false
	var as_step: Dictionary = closed.duplicate()
	as_step["check"] = str(closed.get("when", ""))
	return check_value(farm, as_step, present, owner) >= step_need(as_step)


## Whether a `when` is one offer_holds() can read: always, a day, or a step check.
static func when_known(when: String) -> bool:
	return when in WHENS or when in CHECKS or when in DailyOffers.CHECKS


## Whether an offer names a quest in `or_after` that is done: it then comes at once.
static func _comes_early(farm: Node, offer: Dictionary) -> bool:
	return offer.has("or_after") and is_done(farm, str(offer["or_after"]))


## `offer`: always (or nothing), a day, or any step check that holds now.
static func offer_holds(farm: Node, offer: Dictionary, present: Array[String], owner: String = "") -> bool:
	var when: String = str(offer.get("when", "always"))
	if when == "always":
		return true
	if when == "day_at_least":
		return GameClock.get_day_index() >= int(offer.get("day", 0))
	# A young farm only, and not once the quest named in `unless_taken` is under way.
	# `from` is its first day, if that is not day 1, or sooner once the quest in `or_after` is done.
	if when == "day_at_most":
		return (GameClock.get_day_index() >= int(offer.get("from", 1)) or _comes_early(farm, offer)) and not offer_lapsed(offer, farm.quest_state)
	var as_step: Dictionary = offer.duplicate()
	as_step["check"] = when
	if when in DailyOffers.CHECKS:
		return owner != "" and DailyOffers.value(farm, as_step, owner) >= step_need(as_step)
	return check_value(farm, as_step, present, owner) >= step_need(as_step)


## Whether the farm's quest is done or, with `owner`, that player's own.
static func is_done(farm: Node, quest_id: String, owner: String = "") -> bool:
	if int((farm.quest_state.get(quest_id, {}) as Dictionary).get("done", -1)) >= 0:
		return true
	if owner == "":
		return false
	var own: Dictionary = farm.player_quest_state.get(owner, {})
	return int((own.get(quest_id, {}) as Dictionary).get("done", -1)) >= 0


## A player's quest points on this farm.
static func points_of(farm: Node, player_id: String) -> int:
	var total: int = 0
	for points: Variant in (farm.quest_points.get(player_id, {}) as Dictionary).values():
		total += int(points)
	return total


static func best_quest_points(farm: Node, present: Array[String]) -> int:
	var best: int = 0
	for player: String in present:
		best = maxi(best, points_of(farm, player))
	return best


## A player's earned levels above 1 (section 4.3).
static func total_level(farm: Node, player_id: String) -> int:
	return Cosmetics.total_level(farm, player_id)


## The lab's level, or the best of those present in a skill or in total.
static func _best_level(farm: Node, skill: String, present: Array[String]) -> int:
	if skill == "lab":
		return farm.lab_level()
	var best: int = 0
	for player: String in present:
		best = maxi(best, total_level(farm, player) if skill == "total" else farm.skill_level(skill, player))
	return best


# --- Steps --------------------------------------------------------------------

## What a step needs: `at_least`, or 1.
static func step_need(step: Dictionary) -> int:
	return maxi(int(step.get("at_least", 1)), 1)


## What a step has: its check's reading, less what it read when the step opened
## (`base`) for a counting check that is not `ever`. A count never goes
## back: the highest it has reached is kept (a forgotten guest's actions leave
## the farm's counters). A player's own quest adds what they brought (`carried`).
static func step_count(farm: Node, step: Dictionary, entry: Dictionary, present: Array[String], owner: String = "") -> int:
	if not str(step.get("check", "")) in COUNTING:
		return maxi(check_value(farm, step, present, owner), 0)
	var id: String = str(step.get("id", ""))
	var base: int = 0 if step.get("ever", false) else int(entry.get("base", {}).get(id, 0))
	var value: int
	if step.get("account_standard", false):
		value = _returned_standard(farm, step, base)
	elif step.has("distinct"):
		# The base counts matching rows. Deduplicate only those after it.
		value = _count_rows(farm, step.log, step.where, base, step.distinct)
	else:
		value = check_value(farm, step, present, owner) - base
	if not bool(step.get("ever", false)):
		var counter: String = step.get("counter", "")
		if counter in ["walk_on_foot", "drive_distance"] and _distance_left(farm, counter, owner) < int(entry.get("base", {}).get(counter, 0)):
			value -= 1
		value += int((entry.get("carried", {}) as Dictionary).get(id, 0))
		value += int(entry.get("base", {}).get("offset:" + id, 0))
	return maxi(value, int((entry.get("shown", {}) as Dictionary).get(id, 0)))


## The first step not done, as the phone says it: its text, with "3 of 5" when it
## counts. "" when every step is done.
static func current_step_text(quest: Dictionary, entry: Dictionary) -> String:
	for step: Variant in quest["steps"]:
		if not str(step.get("id", "")) in entry["steps_done"]:
			return step_text(step)
	return ""


static func step_text(step: Dictionary) -> String:
	return phone_line(str(step.get("text", "")))


## [have, need] for the quest log (build step 7). A step with `count_from` shows
## a count the farm keeps for it: the contract's run, of the run it needs.
static func step_progress(farm: Node, step: Dictionary, entry: Dictionary, present: Array[String], owner: String = "") -> Array[int]:
	if str(step.get("count_from", "")) == "contract_run":
		var needed: int = farm.contract_run_needed()
		return [needed if step_count(farm, step, entry, present, owner) >= step_need(step) else mini(farm.contract_run, needed), needed]
	return [mini(step_count(farm, step, entry, present, owner), step_need(step)), step_need(step)]


## One check's reading (section 5.3): a count or a level for the checks that have
## one, else 1 when it holds and 0 when not. A check this build does not know
## (a mini-game) reads 0, so its step waits. With `owner` (a player's own quest)
## a `counter` reads that player's actions alone; what the farm keeps as a whole
## (its logs, stats and what Lin bought) reads the same for every player.
static func check_value(farm: Node, step: Dictionary, present: Array[String], owner: String = "") -> int:
	match str(step.get("check", "")):
		# A small game on the farm (ShownFirst): who is showing one, and which the farm has learned.
		"game_visit":
			return int(ShownFirst.is_open(farm, step.get("visit", "")))
		"game_known":
			return int(ShownFirst.known(farm, step.get("game", "")))
		"stat_at_least":
			var stat: String = str(step.get("stat", ""))
			return int(farm.get(stat)) if stat in STATS else 0
		"flag":
			var flag: String = str(step.get("flag", ""))
			if flag == "oirm_account":
				return int(farm.has_oirm_account())
			if flag == "met_bertram":
				return int(farm.quiet_stage != "" and farm.quiet_state.get("fed", false))
			if flag == "started_brick_tower":
				return int(BrickTower.laid(BrickTower.of(farm)) > 0)
			if flag == "has_plantings":
				return int(not farm.plantings.is_empty())
			return int(bool(farm.get(flag))) if flag in FLAGS else 0
		"band_at_least":
			return int(farm.credibility_band_index() >= farm._band_index_named(str(step.get("band", ""))))
		"owns_standard":
			return int((farm.owned_standards as Dictionary).has(str(step.get("standard_id", ""))))
		"lab_size":
			# `with_grow`: a grow under way counts as one size up (L4's first step).
			var growing: bool = bool(step.get("with_grow", false)) and str((farm.lab_build as Dictionary).get("kind", "")) == "grow"
			return int(farm.lab_size) + (1 if growing else 0)
		"count":
			return _count_rows(farm, str(step.get("log", "")), step.get("where", {}))
		"side_stage":
			return int(SideCase.valid_check(step) and farm.side_state[step.quest].stage in step["is"])
		"state_is":
			var state: String = str(step.get("state", ""))
			var wanted: Variant = step.get("is", "")
			if not state in STATES:
				return 0
			return int(str(farm.get(state)) in (wanted if wanted is Array else [wanted]))
		"level":
			return _best_level(farm, str(step.get("skill", "")), present)
		"counter":
			if str(step.get("counter", "")) == SOLD_IN_SPEC:
				return _sold_in_spec(farm, step.get("where", {}))
			if str(step.get("counter", "")) == SURVEY_WEIGHINGS:
				return _survey_weighings(farm, step.get("where", {}))
			# The farm's, whoever dug them up: the blocks are shared.
			if str(step.get("counter", "")) == BLOCKS_FOUND:
				return (farm.found_blocks as Dictionary).size()
			# `rover` own (slice 380): the repairs of the taker's own rover, whoever did
			# them. A farm quest has no taker, so it reads the host's rover.
			if str(step.get(ROVER_FIELD, "")) == ROVER_OWN:
				return int((farm.rover_repairs as Dictionary).get(farm.rover_for(owner if owner != "" else GameState.HOST_PLAYER_ID), 0))
			# `whose` farm: every player's doing counts, in a player's own quest too.
			if owner != "" and str(step.get("whose", "")) != WHOSE_FARM:
				var mine: int = _action_count(farm, str(step.get("counter", "")), owner)
				for other: String in step.get("also", []):
					mine += _action_count(farm, other, owner)
				return mine
			var total: int = 0
			for player: String in farm._known_players():
				total += _action_count(farm, str(step.get("counter", "")), player)
			return total
		"caught_species":
			return int(farm.is_caught(str(step.get("species", ""))))
		"quest_job":
			return int(farm.has_quest_job(str(step.get("quest", ""))))
		"found_blocks":
			return (farm.found_blocks as Dictionary).size()
		"plot_untilled":
			return farm.untilled_cells()
		"fissures_open":
			return farm.open_fissures()
		"vent_samples_left":
			return farm.vent_samples_left()
		"wheels_due":
			return int(farm.wheels_due())
		"can_slot_spool":
			return int(farm.can_slot_spool())
		"beacons_placed":
			# The farm's, whoever set them down. Not a counting check: with only
			# three spots, one set down before the quest was offered must count.
			return (farm.beacons_placed as Array).size()
		"relay_spool":
			return int(farm.has_relay_spool(StringName(str(step.get("species", "")))))
		"master_audit_passed":
			return int(bool(farm.master_audit_passed))
		"silk_stock":
			return farm.whole_spools_of(StringName(str(step.get("species", ""))))
		"animal_trust_reached":
			return farm.max_animal_trust()
		"colony_in_tolerance":
			return int(farm.larder_colony_in_tolerance(StringName(str(step.get("species", "")))))
		"larder_arrival":
			if farm.larder_state.get("crate") in ["at_dock", "consumed"]:
				return 1
			for player: String in farm.player_places:
				if farm.place_of(player) == Shuttle.PHOBOS:
					return 1
			return 0
		"larder_calibrated":
			return int(farm.larder_all_calibrated())
		"larder_crate":
			# `is`: the crate states that count (GameState.LARDER_CRATES).
			var wanted_crate: Variant = step.get("is", [])
			return int(str(farm.larder_state.get("crate", "none")) in (wanted_crate if wanted_crate is Array else [wanted_crate]))
		"larder_stage_at_least":
			return int(farm.larder_state.get("stage", 0))
		"zone_visited":
			var zone: String = str(step.get("zone", ""))
			if zone == "" or not ZoneData.has_zone(StringName(zone)):
				return 0
			if owner != "":
				return int(farm.action_count(farm.REACHED_PREFIX + zone, owner) > 0)
			if zone in farm.zones_unlocked:
				return 1
			for player: String in farm._known_players():
				if farm.action_count(farm.REACHED_PREFIX + zone, player) > 0:
					return 1
			return 0
		"depth_reached":
			var zone: String = str(step.get("zone", ""))
			var target: int = int(step.get("depth", 1))
			if zone == "" or not ZoneData.has_zone(StringName(zone)) or target < 1:
				return 0
			return int(_depth_reached_value(farm, zone, owner) >= target)
		"find_in_zone":
			var zone: String = str(step.get("zone", ""))
			var species_id: String = str(step.get("species", ""))
			var find_id: String = str(step.get("find", ""))
			var target: String = species_id if species_id != "" else find_id
			if zone == "" or not ZoneData.has_zone(StringName(zone)) or target == "":
				return 0
			var key: String = farm.FIND_PREFIX + zone + ":" + target
			if owner != "":
				return int(farm.action_count(key, owner) > 0)
			for player: String in farm._known_players():
				if farm.action_count(key, player) > 0:
					return 1
			return 0
		"lift_repaired":
			# The farm's saved record, whoever repaired it and whenever: a lift is
			# repaired once, so one fixed before the step opened must count.
			return int(farm.is_lift_repaired(str(step.get("zone", "")), int(step.get("depth", 0))))
		"field_calibrated":
			# The player's saved latest calibration in a zone (any player's for a farm
			# quest): one made before the step opened counts, one from before the moon's
			# last window began does not.
			var moon: String = str(step.get("before_window", ""))
			for player: String in ([owner] if owner != "" else farm._known_players()):
				if FieldCalibration.is_current(farm.field_calibrations, player, str(step.get("zone", "")), moon, GameClock.elapsed_days):
					return 1
			return 0
		"probe_read":
			# The player's saved counts (any player's for a farm quest), so a read
			# made before the step opened counts.
			var prefix: String = farm.PROBE_LIFT_PREFIX if bool(step.get("at_lift", false)) else farm.PROBE_DEPTH_PREFIX
			var key: String = "%s%s:%d" % [prefix, str(step.get("zone", "")), int(step.get("depth", 0))]
			for player: String in ([owner] if owner != "" else farm._known_players()):
				if farm.action_count(key, player) > 0:
					return 1
			return 0
	return 0


## Whether a step or offer's `zone` (none for any) is one a calibration can be made in
## (FieldCalibration.can_record), and its `before_window` a moon with windows. The check
## answers 0 or 1, so `at_least` may not ask for more.
static func _names_field_calibration(entry: Dictionary) -> bool:
	var zone: Variant = entry.get("zone", "")
	var need: Variant = entry.get("at_least", 1)
	if not (need is int or need is float) or float(need) > 1.0:
		return false
	return zone is String and (zone == "" or FieldCalibration.can_record(zone)) \
			and entry.get("before_window") is String and Shuttle.is_moon(entry["before_window"])


## Whether a step or offer's `zone`, `depth` and `at_lift` are a read GameState.read_cave_probe()
## can record: only below ground in the Ice Caves, and `at_lift` only at a lift.
## The check answers 0 or 1, so `at_least` may not ask for more.
static func _names_probe_read(entry: Dictionary) -> bool:
	var depth: Variant = entry.get("depth")
	if not (depth is int or (depth is float and float(depth) == floorf(float(depth)))):
		return false
	var need: Variant = entry.get("at_least", 1)
	if not (need is int or need is float) or float(need) > 1.0:
		return false
	var at_lift: Variant = entry.get("at_lift", false)
	if str(entry.get("zone", "")) != IceDepth.ZONE or not at_lift is bool \
			or int(depth) < 1 or int(depth) > IceDepth.MAX_DEPTH:
		return false
	return not at_lift or has_repairable_lift(IceDepth.ZONE, int(depth))


## Whether a step or offer's `zone` and `depth` are a lift somebody can repair.
static func _names_repairable_lift(entry: Dictionary) -> bool:
	var depth: Variant = entry.get("depth")
	if not (depth is int or (depth is float and float(depth) == floorf(float(depth)))):
		return false
	return has_repairable_lift(str(entry.get("zone", "")), int(depth))


## Whether GameState.repair_lift() can repair a lift at `depth` of `zone` (the
## belt's is its tether station). Matches ZoneDepth.is_lift_depth() (slice 253).
static func has_repairable_lift(zone: String, depth: int) -> bool:
	return zone in [ZoneDepth.ZONE, AquiferDepth.ZONE, MineDepth.ZONE, IceDepth.ZONE, MoonDepth.ZONE, BeltDepth.ZONE] and ZoneDepth.is_lift_depth(depth, zone)


## Deepest depth `owner` (or the farm when `owner == ""`) has reached in `zone`.
static func _depth_reached_value(farm: Node, zone: String, owner: String = "") -> int:
	if owner != "":
		return farm.action_count(farm.DEPTH_PREFIX + zone, owner)
	var best: int = int(farm.deepest_depth.get(zone, 0))
	for player: String in farm._known_players():
		best = maxi(best, farm.action_count(farm.DEPTH_PREFIX + zone, player))
	return best


static func _zone_name(zone: String) -> String:
	return str(ZoneData.zone(StringName(zone)).get("name", zone))


static func _find_in_zone_label(step: Dictionary) -> String:
	var species_id: String = str(step.get("species", ""))
	if species_id != "":
		var row: Dictionary = DataManager.get_record(&"tarantula_species", StringName(species_id))
		return str(row.get("common_name", species_id.replace("_", " ")))
	return str(step.get("find", "")).replace("_", " ")


## Short, SP811-clean, game-voice progress text for zone step checks.
static func progress_text(farm: Node, step: Dictionary, owner: String = "") -> String:
	var zone: String = str(step.get("zone", ""))
	var zone_label: String = _zone_name(zone)
	match str(step.get("check", "")):
		"zone_visited":
			var visited: bool = check_value(farm, step, [], owner) >= 1
			return "Visited %s" % zone_label if visited else "Visit %s" % zone_label
		"depth_reached":
			var target: int = maxi(int(step.get("depth", 1)), 1)
			var reached: int = mini(_depth_reached_value(farm, zone, owner), target)
			return "%s: depth %s of %s" % [zone_label, SP811.integer(reached), SP811.integer(target)]
		"find_in_zone":
			var found: bool = check_value(farm, step, [], owner) >= 1
			var what: String = _find_in_zone_label(step)
			return "Found %s in %s" % [what, zone_label] if found else "Find %s in %s" % [what, zone_label]
		"field_calibrated":
			var moon_name: String = Shuttle.moon_name(str(step.get("before_window", "")))
			var where_made: String = "out in a zone" if zone == "" else "in %s" % zone_label
			if check_value(farm, step, [], owner) >= 1:
				return "Field calibration made %s before the next %s window" % [where_made.trim_prefix("out "), moon_name]
			return "Calibrate a gauge %s before the next %s window. %s" % [where_made, moon_name, Shuttle.timetable_line(str(step.get("before_window", "")), GameClock.elapsed_days)]
		"probe_read":
			var read: bool = check_value(farm, step, [], owner) >= 1
			var spot: String = "depth %s of %s" % [SP811.integer(int(step.get("depth", 0))), zone_label]
			if bool(step.get("at_lift", false)):
				spot = "the lift at " + spot
			return ("Read the soil probe at %s" if not read else "Soil probe read at %s") % spot
		"lift_repaired":
			var repaired: bool = check_value(farm, step, [], owner) >= 1
			var lift: String = "tether station" if zone == BeltDepth.ZONE else "lift"
			var where: String = "depth %s of %s" % [SP811.integer(int(step.get("depth", 0))), zone_label]
			return ("Repaired the %s at %s" if repaired else "Repair the %s at %s") % [lift, where]
	return step_text(step)


## A player's count of `counter`, or with ANY_SUFFIX of every count that starts
## with what is before it.
static func _action_count(farm: Node, counter: String, player_id: String) -> int:
	if not counter.ends_with(ANY_SUFFIX):
		return farm.action_count(counter, player_id)
	var start: String = counter.trim_suffix(ANY_SUFFIX)
	var total: int = 0
	for source: Variant in (farm.action_counts as Dictionary).get(player_id, {}):
		if start != "" and str(source).begins_with(start):
			total += farm.action_count(str(source), player_id)
	return total


static func _sold_in_spec(farm: Node, where: Variant) -> int:
	var sold: Dictionary = farm.crops_sold_in_spec
	if where is Dictionary and where.has("crop_id"):
		return int(sold.get(str(where["crop_id"]), 0))
	var total: int = 0
	for count: Variant in sold.values():
		total += int(count)
	return total


static func _survey_weighings(farm: Node, where: Variant) -> int:
	var weighings: Dictionary = farm.survey_weighings
	if where is Dictionary and where.has("group_id"):
		return int(weighings.get(str(where["group_id"]), 0))
	var total: int = 0
	for count: Variant in weighings.values():
		total += int(count)
	return total


## Count new certificates, including one for a bought standard already away
## when Paperwork From Orbit opened. The certificate base excludes past returns.
static func _returned_standard(farm: Node, step: Dictionary, certificates: int) -> int:
	var returned: Dictionary = {}
	for i: int in farm.oirm_trips.size():
		var trip: Dictionary = farm.oirm_trips[i]
		if trip.standard_id != "" and farm.is_account_trip(trip) and not farm._trip_is_open(i):
			returned[trip.standard_id] = trip.return_day
	for row: Dictionary in farm.certificate_log:
		if not _matches_row(row, step.where):
			continue
		if certificates > 0:
			certificates -= 1
		elif returned.has(row.standard_id) and returned[row.standard_id] == row.get("day"):
			return 1
	return 0


static func _matches_row(row: Dictionary, where: Dictionary) -> bool:
	for key: Variant in where:
		# A key that starts with not_ wants the row's value to differ.
		var negated: bool = str(key).begins_with(NOT_PREFIX)
		var field: String = str(key).trim_prefix(NOT_PREFIX) if negated else str(key)
		# A row from before robots calibrated names no programmer: nobody's robot did it.
		if _same(row.get(field, "" if field == "programmed_by" else null), where[key]) == negated:
			return false
	return true


static func _count_rows(farm: Node, log_name: String, where: Variant, skip: int = 0, distinct: String = "") -> int:
	if not LOGS.has(log_name) or not where is Dictionary:
		return 0
	var count: int = 0
	var seen: Dictionary = {}
	for row: Variant in farm.get(LOGS[log_name]):
		if row is Dictionary and _matches_row(row, where):
			count += 1
			if distinct != "" and count > skip and row.get(distinct, "") != "":
				seen[row[distinct]] = true
	return count if distinct == "" else seen.size()


## JSON's numbers are floats and the logs hold whole numbers and names.
static func _same(a: Variant, b: Variant) -> bool:
	# A list in where matches any listed value. With not_ it rules them all out.
	if b is Array:
		return a in b
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	if (a is String or a is StringName) and (b is String or b is StringName):
		return str(a) == str(b)
	return typeof(a) == typeof(b) and a == b


# --- Mini-game steps (section 7.4) ----------------------------------------------

## The instrument a step's mini-game is for: the one its `count` of cal_log rows
## names in `where`. "" for any other step.
static func step_instrument(step: Dictionary) -> String:
	var where: Variant = step.get("where")
	if str(step.get("check", "")) != "count" or str(step.get("log", "")) != "cal_log" or not where is Dictionary:
		return ""
	var instrument: Variant = where.get("instrument_id", "")
	return instrument if instrument is String else ""


## True for a step that counts built stacks of gauge blocks: the one kind of
## step Wring the Blocks may be carried by.
static func is_stack_step(step: Dictionary) -> bool:
	return str(step.get("check", "")) == "counter" and str(step.get("counter", "")) == "build_block_stack"


## True for a step that counts spools seated in the relay: the one kind of step
## Thread the Spool may be carried by.
static func is_seat_step(step: Dictionary) -> bool:
	return str(step.get("check", "")) == "counter" and str(step.get("counter", "")) == "slot_spool"


## True for a step that counts Bram's wheel services: the one kind of step
## Torque to Spec may be carried by.
static func is_service_step(step: Dictionary) -> bool:
	return str(step.get("check", "")) == "counter" and str(step.get("counter", "")) == "service_wheels"


## True where `step` is the kind a game with no instrument is carried by: a
## counter of built stacks for Wring the Blocks, of seated spools for Thread
## the Spool, of wheel services for Torque to Spec. False for a bench game.
static func is_bare_step(step: Dictionary, minigame: String) -> bool:
	match minigame:
		MinigameScore.WRING_THE_BLOCKS:
			return is_stack_step(step)
		MinigameScore.THREAD_THE_SPOOL:
			return is_seat_step(step)
		MinigameScore.TORQUE_TO_SPEC:
			return is_service_step(step)
	return false


## True while an accepted quest that is not done has an open step carrying
## `minigame` for this instrument: a key moment, however often the lab has
## calibrated that kind before (a standard's own calibration is left to
## MinigameScore). The farm's quests count for every player, and a
## player's own quests for that player. It only reads quest_state and
## player_quest_state, which a guest has as the host's copy, so it answers the
## same on a guest. In a quest done in order only the first step not done is open.
## Wring the Blocks, Thread the Spool and Torque to Spec have no instrument:
## their step is one that counts built stacks, seated spools or wheel services,
## and `instrument_id` is "" for them.
static func has_minigame_step(farm: Node, minigame: String, instrument_id: String, player_id: String) -> bool:
	var bare: bool = minigame in [MinigameScore.WRING_THE_BLOCKS, MinigameScore.THREAD_THE_SPOOL, MinigameScore.TORQUE_TO_SPEC]
	if instrument_id == "" and not bare:
		return false
	for quest: Dictionary in quests():
		if not is_sound(quest):
			continue
		var state: Dictionary = farm.quest_state
		if str(quest.get("scope", SCOPE_FARM)) == SCOPE_PLAYER:
			state = farm.player_quest_state.get(player_id, {})
		var entry: Variant = state.get(str(quest["id"]))
		if not entry is Dictionary or int(entry.get("done", -1)) >= 0:
			continue
		var in_order: bool = not bool(quest.get("any_order", false))
		for step: Variant in quest["steps"]:
			if str(step.get("id", "")) in entry.get("steps_done", []):
				continue
			if str(step.get("minigame", "")) == minigame and (is_bare_step(step, minigame) if bare else step_instrument(step) == instrument_id):
				return true
			if in_order:
				break
	return false


## What FarmCommands tells the look after a command a mini-game was played with:
## the game, the instrument, who played, and the score the host counted.
static func played_game(minigame: String, instrument_id: String, player_id: String, score: int) -> Dictionary:
	return { "minigame": minigame, "instrument_id": instrument_id, "player_id": player_id, "score": score }


## A step was done in the look after `played`: its score is kept if the game was
## this step's and it earned a grade. A skip, a poor try and a calibration with
## no game keep nothing, so their entry is the same as it always was. A
## player's own quest (`owner`) keeps only that player's score. The newest
## cal_log row must be the scored calibration itself: the player's own by hand,
## traceable, and a row the step counts, so a robot's or the manager's row that
## did the step is never given a player's grade. One calibration grades one
## quest: the first whose step it does (`played` is emptied once it is kept).
static func _keep_score(farm: Node, entry: Dictionary, step: Dictionary, played: Dictionary, owner: String) -> void:
	if played.is_empty() or not MinigameScore.grades_step(str(step.get("minigame", "")), str(played.get("minigame", ""))):
		return
	var player: String = str(played.get("player_id", ""))
	if owner != "" and owner != player:
		return
	var score: int = mini(int(played.get("score", MinigameScore.SKIPPED)), MinigameScore.MAX_SCORE)
	if not MinigameScore.is_graded(score):
		return
	if is_stack_step(step) or is_seat_step(step) or is_service_step(step):
		# Wring the Blocks: the build that did the step is the game itself, and
		# only a player's build is counted (GameState.build_block_stack). Thread
		# the Spool: the seat that did the step is the one the game was played for.
		# Torque to Spec: the same, for the wheel service.
		if not is_bare_step(step, str(played.get("minigame", ""))):
			return
		(entry.get_or_add(SCORES, {}) as Dictionary)[str(step.get("id", ""))] = score
		played.clear()
		return
	if step_instrument(step) == "" or step_instrument(step) != str(played.get("instrument_id", "")):
		return
	var log: Array = farm.cal_log
	var row: Variant = log[-1] if not log.is_empty() else null
	if not row is Dictionary or not bool(row.get("traceable", false)) or str(row.get("performed_by", "")) != player or str(row.get("programmed_by", "")) != "":
		return
	var where: Dictionary = step["where"]
	for key: Variant in where:
		var negated: bool = str(key).begins_with(NOT_PREFIX)
		var field: String = str(key).trim_prefix(NOT_PREFIX) if negated else str(key)
		if _same(row.get(field), where[key]) == negated:
			return
	var scores: Dictionary = entry.get_or_add(SCORES, {})
	scores[str(step.get("id", ""))] = score
	played.clear()


## The quest's score for its grade (section 7.2): the lowest kept among its
## mini-game steps, or MinigameScore.SKIPPED if any has none or it has no such step.
static func quest_score(quest: Dictionary, entry: Dictionary) -> int:
	var scores: Dictionary = entry.get(SCORES, {})
	var lowest: int = MinigameScore.SKIPPED
	for step: Variant in quest["steps"]:
		if not step.has("minigame"):
			continue
		var id: String = str(step.get("id", ""))
		if not scores.has(id):
			return MinigameScore.SKIPPED
		lowest = int(scores[id]) if lowest == MinigameScore.SKIPPED else mini(lowest, int(scores[id]))
	return lowest


# --- Saved state --------------------------------------------------------------

## "" or why a saved quest_state can't be loaded. A quest this build's data does
## not have is kept as it is and left alone, so its "done" is still there if the
## quest comes back.
static func state_problem(state: Dictionary, keys: Array[String] = ENTRY_KEYS, name: String = "quest_state") -> String:
	for id: Variant in state:
		var entry: Variant = state[id]
		# `scores` is there only once a mini-game step was played to a grade;
		# `gold_border` only on a farm lab quest finished at lab level 99.
		var extra_keys: int = int(entry is Dictionary and entry.has(SCORES)) + int(entry is Dictionary and entry.has(GOLD_BORDER))
		if not id is String or id == "" or typeof(entry) != TYPE_DICTIONARY or entry.size() != keys.size() + extra_keys or not entry.has_all(keys):
			return "'%s' has an entry that is not a quest's." % name
		if not entry["accepted"] is int or not entry["done"] is int or entry["accepted"] < 0 or entry["done"] < -1:
			return "'%s' has a day that is not a day." % name
		if not _all_text(entry["steps_done"]) or not _all_text(entry["players"]):
			return "'%s' has a list that is not of names." % name
		if not _text_to_counts(entry["base"]) or not _text_to_counts(entry["shown"]) or not _text_to_counts(entry.get("carried", {})):
			return "'%s' has a count that is not a whole number." % name
		if entry.has(GOLD_BORDER) and not entry[GOLD_BORDER] is bool:
			return "'%s' has a gold_border that is not a bool." % name
		if entry.has(SCORES):
			if not _text_to_counts(entry[SCORES]):
				return "'%s' has a score that is not a mini-game's." % name
			for score: Variant in (entry[SCORES] as Dictionary).values():
				if not MinigameScore.is_graded(score) or score > MinigameScore.MAX_SCORE:
					return "'%s' has a score that is not a mini-game's." % name
	return ""


## "" or why a saved player_quest_state can't be loaded: player id -> quest id ->
## an entry with PLAYER_ENTRY_KEYS.
static func player_state_problem(states: Dictionary) -> String:
	for player: Variant in states:
		if not player is String or player == "" or typeof(states[player]) != TYPE_DICTIONARY:
			return "'player_quest_state' has an entry that is not a player's quests."
		var problem: String = state_problem(states[player], PLAYER_ENTRY_KEYS, "player_quest_state")
		if problem != "":
			return problem
	return ""


# --- A guest's own record (build step 8) ----------------------------------------

## The quests of scope "player" whose data is right, by id. Not the daily asks:
## they do not travel.
static func player_quests() -> Dictionary:
	var out: Dictionary = {}
	for quest: Dictionary in quests():
		if str(quest.get("scope", SCOPE_FARM)) == SCOPE_PLAYER and not is_daily(quest) and is_sound(quest):
			out[str(quest["id"])] = quest
	return out


static func _has_open_first(own: Dictionary) -> bool:
	for quest: Dictionary in quests():
		if quest.get("kind") == "first" and own.get(quest.id, {}).get("done") == -1:
			return true
	return false


## What `player_id` has of their own quests here, as it travels in their file:
## quest id -> { done, steps (ids of the steps done), counts (step id -> the
## highest count reached) }.
static func travelling(farm: Node, player_id: String) -> Dictionary:
	var out: Dictionary = {}
	var own: Dictionary = farm.player_quest_state.get(player_id, {})
	for id: Variant in own:
		# A daily ask stays on its farm.
		if is_daily_id(str(id)):
			continue
		var entry: Dictionary = own[id]
		out[id] = { "done": int(entry["done"]) >= 0, "steps": (entry["steps_done"] as Array).duplicate(), "counts": (entry["shown"] as Dictionary).duplicate() }
	# A use before the first pickup teaches the player too. Action counts stay
	# on this farm, so carry that knowledge as an unpaid closure.
	for quest: Dictionary in quests():
		if quest.get("kind") == "first" and not own.has(quest.id) and is_sound(quest) and _knows(farm, player_id, quest.first.uses):
			out[quest.id] = {"done": true, "steps": [], "counts": {}}
	return out


## Host: `player_id` comes with `brought`, their own quests as travelling() gives
## them from other farms. A quest done anywhere is done here, and is not paid
## again. One under way is taken up where it stands: a step done anywhere is
## done, and a count is the higher of here and there, never the two added.
## Only this build's player quests are taken, and only their steps. True if
## anything changed. A quest that comes with every step done was finished
## somewhere, whatever its `done` says: it is done here and not paid, so a
## record can't claim a quest's pay from a farm that saw none of it. A count
## comes as no more than its step needs.
static func take_brought(farm: Node, player_id: String, brought: Dictionary) -> bool:
	var changed: bool = false
	var alone: Array[String] = [player_id]
	var known: Dictionary = player_quests()
	for id: Variant in brought:
		var theirs: Variant = brought[id]
		if not known.has(id) or not theirs is Dictionary:
			continue
		var quest: Dictionary = known[id]
		var own: Dictionary = farm.player_quest_state.get(player_id, {})
		var is_new: bool = not own.has(id)
		var entry: Dictionary = _accepted(farm, quest, alone, player_id) if is_new else own[id]
		if int(entry["done"]) >= 0:
			continue
		var moved: bool = false
		if theirs.get("done") == true or _all_brought(quest, theirs):
			entry["done"] = GameClock.get_day_index()
			if quest.get("kind") == "first":
				if is_new:
					entry.accepted = 0
				if theirs.get("steps") is Array and quest.steps[0].id in theirs.steps:
					entry.steps_done = [quest.steps[0].id]
				else:
					entry.done = entry.accepted
			moved = true
		elif quest.get("kind") == "first" and is_new:
			# An imported open card must not displace a farm's open card.
			# The same gates as a card that starts here; if it is refused it can still come later.
			moved = not _has_open_first(own) and not _knows(farm, player_id, quest.first.uses) and not _opening_busy(farm, player_id) \
					and not _first_blocked(own) and _ready_first(farm, quest, player_id)
		else:
			moved = _take_steps(farm, quest, entry, theirs, player_id, is_new)
			# Acceptance alone can be proof, even before the first step (A Quiet Crate).
			if is_new and theirs.get("done") == false and theirs.get("steps") == [] and theirs.get("counts") == {}:
				moved = true
		if moved:
			own[id] = entry
			farm.player_quest_state[player_id] = own
			changed = true
	return changed


## True if `theirs` has every step of `quest` done: by its id, or by a count
## that is full.
static func _all_brought(quest: Dictionary, theirs: Dictionary) -> bool:
	var their_steps: Variant = theirs.get("steps", [])
	var their_counts: Variant = theirs.get("counts", {})
	for step: Variant in quest["steps"]:
		var step_id: String = str(step.get("id", ""))
		if their_steps is Array and step_id in their_steps:
			continue
		var counted: bool = str(step.get("check", "")) in COUNTING and their_counts is Dictionary and their_counts.get(step_id, 0) is int
		if not counted or their_counts.get(step_id, 0) < step_need(step):
			return false
	return not (quest["steps"] as Array).is_empty()


## True if the entry took anything from `theirs`.
static func _take_steps(farm: Node, quest: Dictionary, entry: Dictionary, theirs: Dictionary, player_id: String, is_new: bool) -> bool:
	var moved: bool = false
	var alone: Array[String] = [player_id]
	var done: Array = entry["steps_done"]
	var in_order: bool = not bool(quest.get("any_order", false))
	var was_open: String = _open_step(quest, entry)
	var their_steps: Variant = theirs.get("steps", [])
	var their_counts: Variant = theirs.get("counts", {})
	for step: Variant in quest["steps"]:
		var step_id: String = str(step.get("id", ""))
		if their_steps is Array and step_id in their_steps and not step_id in done:
			done.append(step_id)
			moved = true
	for step: Variant in quest["steps"]:
		var step_id: String = str(step.get("id", ""))
		if step_id in done or not str(step.get("check", "")) in COUNTING or bool(step.get("ever", false)):
			continue
		# A step that opens with what they brought counts here from now.
		if in_order and not is_new and step_id == _open_step(quest, entry) and step_id != was_open:
			entry["base"][step_id] = check_value(farm, step, alone, player_id)
		var there: int = 0
		if their_counts is Dictionary and their_counts.get(step_id, 0) is int:
			# Never more than the step needs, whatever the record says.
			there = mini(their_counts.get(step_id, 0), step_need(step))
		var here: int = step_count(farm, step, entry, alone, player_id)
		if there > here:
			entry["carried"][step_id] = int(entry["carried"].get(step_id, 0)) + there - here
			entry["shown"][step_id] = there
			moved = true
	if moved and not player_id in entry["players"]:
		(entry["players"] as Array).append(player_id)
	return moved


## The id of the first step not done, or "".
static func _open_step(quest: Dictionary, entry: Dictionary) -> String:
	for step: Variant in quest["steps"]:
		if not str(step.get("id", "")) in entry["steps_done"]:
			return str(step.get("id", ""))
	return ""


## "" or why saved quest_points can't be loaded: player id -> quest id -> points.
static func points_problem(points: Dictionary) -> String:
	for player: Variant in points:
		if not player is String or player == "" or not _text_to_counts(points[player]):
			return "'quest_points' has an entry that is not a player's points."
	return ""


static func _all_text(list: Variant) -> bool:
	if not list is Array:
		return false
	for item: Variant in list:
		if not item is String or item == "" or (list as Array).count(item) > 1:
			return false
	return true


static func _text_to_counts(counts: Variant) -> bool:
	if not counts is Dictionary:
		return false
	for key: Variant in counts:
		if not key is String or key == "" or not counts[key] is int or counts[key] < 0:
			return false
	return true
