class_name PlaytestUnlock
extends RefCounted
## The playtest switch: opens everything that gates travel and zone access so a
## designer can visit every zone without grinding. It removes access gates only:
## no quest, story beat, audit or certificate is completed.
##
## Two ways in: the user argument `--playtest` (`OutOfSpec.exe -- --playtest`),
## which also moves the save to PLAYTEST_PATH so farm.save is never touched, and
## F10 in a debug build, which applies it to the farm that is open (and so
## changes that farm's save). Host only: the host's state reaches a guest through
## the farm's usual sync, so a guest does nothing.
##
## Gates it covers (see apply):
##   lab level (every row of lab_gates, the deep depths, shuttle permits, the
##   Belt and moon deep levels)  -> lab_xp raised to the top level's XP
##   shuttle license             -> shuttle_licensed
##   zone consoles and first drives -> zones_unlocked
##   lifts of the Lava Tubes, Aquifer, Mine and Ice Caves, the Belt station and
##   the moons' lift             -> lifts_repaired, from the zones' own depth data
##   Aquifer pump                -> pump_owned
##   Colony Mine gate            -> mine_gate_open
##   money                       -> credits topped up to CREDITS
## Not covered: the audits some biome roads ask for (a hint that blocks nothing),
## the shuttle's time windows and the 02:00 recall, and quest-given steps such as
## an expedition's survey job.

const ARG: String = "--playtest"
const KEY: Key = KEY_F10
const PLAYTEST_PATH: String = "user://playtest.save"
## The wallet the unlock tops up to.
const CREDITS: int = 1000000
const PHONE_LINE: String = "PLAYTEST: everything unlocked"


## True if `args` (OS.get_cmdline_user_args() by default) ask for the playtest.
static func requested(args: PackedStringArray = OS.get_cmdline_user_args()) -> bool:
	return ARG in args


## The save file for a launch with `args`: the playtest's own, or `real`.
static func save_path(real: String, args: PackedStringArray = OS.get_cmdline_user_args()) -> String:
	return PLAYTEST_PATH if requested(args) else real


## True if `event` is the debug key that applies the unlock.
static func is_key(event: InputEvent, debug_build: bool = OS.is_debug_build()) -> bool:
	var key := event as InputEventKey
	return debug_build and key != null and key.pressed and not key.echo and key.physical_keycode == KEY


## Handles `event` for the farm `state`: on F10 in a debug build, applies the
## unlock to the open farm. Returns true if the unlock ran (the key is handled).
## With no farm open (title screen, lobby) or as a guest, nothing happens and the
## key is left alone.
static func on_key(event: InputEvent, state: Node, debug_build: bool = OS.is_debug_build()) -> bool:
	if PlaytestNotes.is_typing() or not is_key(event, debug_build) or not SaveGame.farm_open or FarmCommands.guest:
		return false
	return apply(state) == ""


## Opens every gate on the host's `state` (a GameState). Returns "" or why not
## (a guest does nothing). Applying again changes nothing; the phone line is
## posted only when something changed.
static func apply(state: Node) -> String:
	if FarmCommands.guest:
		return "Only the host unlocks the farm."
	var before: Array = _marker(state)
	_raise_lab_level(state)
	if not state.shuttle_licensed:
		state.shuttle_licensed = true
		state.shuttle_license_changed.emit()
	if not state.pump_owned:
		state.pump_owned = true
		state.pump_changed.emit()
	if not state.mine_gate_open:
		state.mine_gate_open = true
		state.mine_changed.emit()
	_repair_lifts(state)
	_open_zones(state)
	if state.credits < CREDITS:
		state.add_credits(CREDITS - state.credits)
	if _marker(state) != before:
		state.post_phone(PHONE_LINE)
	return ""


## The lab level at the top of the curve: every lab_gates row asks for no more.
static func _raise_lab_level(state: Node) -> void:
	var needed: int = mini(state.xp_for_level(state.max_skill_level()), state.MOST_SKILL_XP)
	if state.lab_xp < needed:
		state.lab_xp = needed
		state.lab_xp_changed.emit()


## Every lift the zones have, from ZoneDepth: the four rover zones at every lift
## depth, the Belt's station and the moons' lift at their one depth each.
static func _repair_lifts(state: Node) -> void:
	var wanted: Dictionary = {
		BeltDepth.ZONE: [BeltHazards.STATION_DEPTH],
		MoonDepth.ZONE: [MoonDepth.LIFT_DEPTH],
	}
	for zone: String in [state.TUNNELS_ZONE, AquiferDepth.ZONE, MineDepth.ZONE, IceDepth.ZONE]:
		var depths: Array = []
		for depth: int in range(ZoneDepth.DEPTH, ZoneDepth.max_depth_of(zone) + 1):
			if ZoneDepth.is_lift_depth(depth, zone):
				depths.append(depth)
		wanted[zone] = depths
	var changed: bool = false
	for zone: String in wanted:
		var have: Array = (state.lifts_repaired.get(zone, []) as Array).duplicate()
		for depth: int in wanted[zone]:
			if not depth in have:
				have.append(depth)
		have.sort()
		if have != state.lifts_repaired.get(zone, []):
			state.lifts_repaired[zone] = have
			changed = true
	if changed:
		state.lifts_changed.emit()


## Every zone with a hub the console can send the rover to (the moons and long
## hauls go by shuttle alone), so no first drive is owed.
static func _open_zones(state: Node) -> void:
	var added: bool = false
	for id: StringName in ZoneData.ids():
		var zone: String = String(id)
		if ZoneData.is_playable(id) and not Shuttle.is_away_place(zone) and not zone in state.zones_unlocked:
			state.zones_unlocked.append(zone)
			added = true
	if added:
		# No rover moved, so nobody on foot is put back in one (as FarmSync says it to guests).
		state.rover_place_scope = "unlock"
		state.rover_place_changed.emit()
		state.rover_place_scope = ""


## What apply() changes, to tell whether it did anything.
static func _marker(state: Node) -> Array:
	return [state.lab_xp, state.credits, state.shuttle_licensed, state.pump_owned, state.mine_gate_open,
		state.lifts_repaired.hash(), state.zones_unlocked.size()]
