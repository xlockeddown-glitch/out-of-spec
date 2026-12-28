class_name MinigameHelper
extends RefCounted
## Co-op mini-game helping (docs/design/quests_levels_story.md section 7.6):
## another player at the same place holds the standard steady, widening the
## sweet spot / band / tolerance by HELP_WIDENING (15 %) and earning
## HELPER_SHARE (25 %, rounded down) of the player's personal skill XP for the
## round. Decided once per real round (never on practice, never per frame, and
## never when playing alone).

## How close another player on the farm must be to the playing player [PLACEHOLDER].
const HELP_RADIUS: float = 4.0
## Extra slack the host allows on the farm for movement/sync lag [PLACEHOLDER].
const HOST_SLACK: float = 2.0
## Sweet-spot / band / tolerance widening when helped [PLACEHOLDER].
const HELP_WIDENING: float = 0.15
## Share of the player's personal skill XP for the round paid to the helper [PLACEHOLDER].
const HELPER_SHARE: float = 0.25


## The scene a CoopWatch place belongs to ("dome" or "farm"), or "".
static func scene_for_place(place: String) -> String:
	if place == CoopWatch.BENCH:
		return ZonePresence.DOME
	if place in CoopWatch.PLACES:
		return ZonePresence.FARM
	return ""


## The CoopWatch place for a FarmCommands mini-game action, or "".
static func place_for_action(action: StringName) -> String:
	match action:
		&"calibrate_at_bench":
			return CoopWatch.BENCH
		&"slot_spool_into_relay":
			return CoopWatch.RELAY
		&"service_wheels", &"setup_robot", &"calibrate_ride", &"calibrate_digger":
			return CoopWatch.BRAM_BAY
		&"build_block_stack", &"setup_tractor":
			return CoopWatch.ROVER
	return ""


## Personal skill ids whose XP gains from a round of `action` may be shared with
## the helper. Unrelated skills that may move in the same tick (e.g. Robotics XP
## from a scheduled robot card firing during bench time) are excluded.
static func skills_for_action(action: StringName) -> Array[String]:
	match action:
		&"calibrate_at_bench":
			return ["calibration", "uncertainty"]
		&"slot_spool_into_relay":
			return ["husbandry"]
		&"service_wheels":
			return ["robotics"]
		&"build_block_stack":
			return ["earthworks"]
	return []


## Shared widening path for all seven mini-games: difficulty's sweet factor times
## (1 + HELP_WIDENING) when a helper is present on a real round. Practice rounds
## never widen for a helper.
static func sweet_factor(mode: int, helper_name: String = "", is_practice: bool = false) -> float:
	var factor: float = MinigameSettings.sweet_factor(mode)
	if not is_practice and helper_name != "":
		factor *= 1.0 + HELP_WIDENING
	return factor


## "SAM holds the standard steady." during a helped real round, else "".
static func helper_hint(helper_name: String, is_practice: bool = false) -> String:
	if is_practice or helper_name == "":
		return ""
	return "%s holds the standard steady." % helper_name


## Prepends the helper line to the game's skip/practice hint line when helped.
static func with_hint(skip_hint: String, helper_name: String, is_practice: bool = false) -> String:
	var line: String = helper_hint(helper_name, is_practice)
	return skip_hint if line == "" else "%s  %s" % [line, skip_hint]


## Pure helper rule: picks at most one helper id for `player_id` at `place`, or
## "" if nobody qualifies.
## - `players`: player ids currently in the session (< 2 or missing `player_id` -> "").
## - `positions`: player_id -> Vector3 last known farm position (missing = unknown;
##   ignored in the dome). Distance on the farm is measured from `player_id`'s
##   own position to the candidate's position.
## - `scenes`: player_id -> scene id ("dome", "farm", zone id).
## - `playing`: Array or Dictionary of player ids currently playing a mini-game.
## - `radius`: max farm distance in metres (HELP_RADIUS client, + HOST_SLACK host).
## Tie-breaking: nearest to `player_id` on the farm, with exact distance ties
## (and all dome candidates, which have no positions) broken by smallest player id.
static func pick_helper(
		player_id: String,
		place: String,
		players: Array,
		positions: Dictionary,
		scenes: Dictionary,
		playing: Variant,
		radius: float = HELP_RADIUS) -> String:
	if player_id == "" or players.size() < 2 or not player_id in players:
		return ""
	var need_scene: String = scene_for_place(place)
	if need_scene == "" or str(scenes.get(player_id, "")) != need_scene:
		return ""
	var player_pos: Variant = positions.get(player_id)
	if need_scene != ZonePresence.DOME and not _is_valid_pos(player_pos):
		return ""
	var best_id: String = ""
	var best_dist: float = INF
	for candidate_var: Variant in players:
		var candidate: String = str(candidate_var)
		var dist: float = _candidate_distance(player_id, candidate, need_scene, player_pos, positions, scenes, playing, radius)
		if dist < 0.0:
			continue
		if best_id == "" or dist < best_dist or (dist == best_dist and candidate < best_id):
			best_id = candidate
			best_dist = dist
	return best_id


## Pure host verification: true iff `helper_id` qualifies to help `player_id` at
## `place` within `radius` (default HELP_RADIUS + HOST_SLACK), measured from
## `player_id`'s position on the farm.
static func can_help(
		player_id: String,
		helper_id: String,
		place: String,
		players: Array,
		positions: Dictionary,
		scenes: Dictionary,
		playing: Variant,
		radius: float = HELP_RADIUS + HOST_SLACK) -> bool:
	if player_id == "" or helper_id == "" or players.size() < 2 or not player_id in players or not helper_id in players:
		return false
	var need_scene: String = scene_for_place(place)
	if need_scene == "" or str(scenes.get(player_id, "")) != need_scene:
		return false
	var player_pos: Variant = positions.get(player_id)
	return _candidate_distance(player_id, helper_id, need_scene, player_pos, positions, scenes, playing, radius) >= 0.0


## True when `session` is an active co-op session with at least two players.
static func in_session(session: Node) -> bool:
	if session == null:
		return false
	var players: Variant = session.get("players")
	if not (players is Array or players is PackedStringArray) or (players as Array).size() < 2:
		return false
	var hosting: bool = session.has_method("is_hosting") and bool(session.call("is_hosting"))
	var guest: bool = false
	if session.has_method("is_guest"):
		guest = bool(session.call("is_guest"))
	elif session.has_method("_farm_commands"):
		var fc: Variant = session.call("_farm_commands")
		guest = fc != null and bool(fc.get("guest"))
	return hosting or guest


## Set of player ids actively playing a mini-game (an entry with a game id and
## no grade yet: a lingering grade means the round is over).
static func playing_set(watch: Node) -> Dictionary:
	var playing: Dictionary = {}
	if watch == null:
		return playing
	var entries: Variant = watch.get("entries")
	if not entries is Dictionary:
		return playing
	for pid: Variant in entries:
		var entry: Variant = entries[pid]
		if entry is Array and (entry as Array).size() >= 4 and str(entry[0]) != "" and str(entry[3]) == "":
			playing[str(pid)] = true
	return playing


## Player -> scene id map built from GameState.place_of().
static func scenes_from(players: Array, farm: Node) -> Dictionary:
	var scenes: Dictionary = {}
	if farm == null:
		return scenes
	for pid_var: Variant in players:
		var pid: String = str(pid_var)
		scenes[pid] = farm.place_of(pid)
	return scenes


## Player -> Vector3 last known farm position (on foot: CoopWalkers; in rover:
## that player's farm rover via CoopRovers when on the farm and known). Unknown
## positions are omitted.
static func farm_positions(players: Array, farm: Node, walkers: Node, rovers: Node) -> Dictionary:
	var positions: Dictionary = {}
	if farm == null:
		return positions
	for pid_var: Variant in players:
		var pid: String = str(pid_var)
		if walkers != null and walkers.is_out(pid):
			var pose: Variant = walkers.out.get(pid)
			if pose is Array and (pose as Array).size() >= 3:
				positions[pid] = walkers.spot(pose)
		elif rovers != null and farm.place_of(pid) == ZonePresence.FARM:
			var rid: String = walkers.riding_rover(pid) if walkers != null and walkers.is_riding(pid) else farm.rover_for(pid)
			if not farm.rover_is_away(rid) and rovers.has_place(rid):
				positions[pid] = rovers.place(rid).origin
	return positions


## Live lookup called once when a real round starts on this screen.
static func find_helper(
		player_id: String,
		place: String,
		session: Node = null,
		farm: Node = null,
		walkers: Node = null,
		rovers: Node = null,
		watch: Node = null,
		player_pos_override: Variant = null) -> String:
	var s: Node = session if session != null else CoopSession
	if not in_session(s):
		return ""
	var f: Node = farm if farm != null else GameState
	var w: Node = walkers if walkers != null else CoopWalkers
	var r: Node = rovers if rovers != null else CoopRovers
	var cw: Node = watch if watch != null else CoopWatch
	var players: Array = s.players
	var scenes: Dictionary = scenes_from(players, f)
	var positions: Dictionary = {} if scene_for_place(place) == ZonePresence.DOME else farm_positions(players, f, w, r)
	if scene_for_place(place) != ZonePresence.DOME and _is_valid_pos(player_pos_override):
		positions[player_id] = player_pos_override
	return pick_helper(player_id, place, players, positions, scenes, playing_set(cw), HELP_RADIUS)


## Host re-check of a claimed `helper_id` using the host's own view and slack.
static func host_allows(
		player_id: String,
		helper_id: String,
		place: String,
		session: Node = null,
		farm: Node = null,
		walkers: Node = null,
		rovers: Node = null,
		watch: Node = null) -> bool:
	var s: Node = session if session != null else CoopSession
	if helper_id == "" or not in_session(s):
		return false
	var f: Node = farm if farm != null else GameState
	var w: Node = walkers if walkers != null else CoopWalkers
	var r: Node = rovers if rovers != null else CoopRovers
	var cw: Node = watch if watch != null else CoopWatch
	var players: Array = s.players
	var scenes: Dictionary = scenes_from(players, f)
	var positions: Dictionary = {} if scene_for_place(place) == ZonePresence.DOME else farm_positions(players, f, w, r)
	return can_help(player_id, helper_id, place, players, positions, scenes, playing_set(cw), HELP_RADIUS + HOST_SLACK)


## Gives `helper_id` floor(HELPER_SHARE) of each personal skill XP gain in
## `allowed_skills` that `player_id` earned during the round (`before_xp` -> now),
## via GameState.give_skill_xp. Lab XP and unrelated skills are untouched.
static func award_helper_xp(
		farm: Node,
		player_id: String,
		helper_id: String,
		before_xp: Dictionary,
		allowed_skills: Array[String]) -> void:
	if farm == null or helper_id == "" or helper_id == player_id or allowed_skills.is_empty():
		return
	var after_xp: Dictionary = farm.player_skill_xp.get(player_id, {}) as Dictionary
	for skill_id: String in allowed_skills:
		if farm.is_farm_skill(skill_id):
			continue
		var gained: int = int(after_xp.get(skill_id, 0)) - int(before_xp.get(skill_id, 0))
		if gained <= 0:
			continue
		var share: int = floori(float(gained) * HELPER_SHARE)
		if share > 0:
			farm.give_skill_xp(skill_id, share, helper_id)


static func _candidate_distance(
		player_id: String,
		candidate: String,
		need_scene: String,
		player_pos: Variant,
		positions: Dictionary,
		scenes: Dictionary,
		playing: Variant,
		radius: float) -> float:
	if candidate == "" or candidate == player_id:
		return -1.0
	if str(scenes.get(candidate, "")) != need_scene:
		return -1.0
	if _is_playing(candidate, playing):
		return -1.0
	if need_scene == ZonePresence.DOME:
		return 0.0
	if not _is_valid_pos(player_pos):
		return -1.0
	var pos: Variant = positions.get(candidate)
	if not _is_valid_pos(pos):
		return -1.0
	var dist: float = (pos as Vector3).distance_to(player_pos as Vector3)
	return dist if dist <= radius else -1.0


static func _is_playing(player_id: String, playing: Variant) -> bool:
	if playing is Dictionary:
		return bool((playing as Dictionary).get(player_id, false))
	if playing is Array or playing is PackedStringArray:
		return player_id in playing
	return false


static func _is_valid_pos(value: Variant) -> bool:
	return value is Vector3 and (value as Vector3).is_finite()
