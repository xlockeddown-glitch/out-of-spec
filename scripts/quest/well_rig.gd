class_name WellRig
extends RefCounted
## The Marmalade Patch drill rig (slice 384): set it up on the staked seam, bolt it down,
## hold the line pressure in the painted band and drill three sections, piping each one.
## The rules only: GameState keeps well_state (shared) and well_secret (the host's: the
## well gauge's hidden offset) and calls these. Every number and line is [PLACEHOLDER]
## and lives in data/well_rig.json; DEFAULTS only stand in when the table is missing.
##
## The honest-clue rule: the dial shows GaugeRules.shown(true, offset + trim), but every
## clue (listening, a burp or a crack while the dial showed green) follows the TRUE
## pressure, so a lying gauge can be found out without the WD-1.

const TABLE: StringName = &"well_rig"
const STAGES: Array[String] = ["set", "bolted", "drilling", "done"]
const LASTS: Array[String] = ["", "ok", "burp", "burp_green", "crack", "ruined", "listen_low", "listen_in", "listen_high"]
## The keys of a rig's state, in order.
const KEYS: Array[String] = ["stage", "site", "cell0", "valve", "pipes", "depth", "mud", "tries", "burps", "cracks",
	"trim", "dial", "ref", "last", "hours"]
## The pad is PAD_CELLS x PAD_CELLS terrain cells, looked for up to PAD_SEARCH cells off the seam.
const PAD_CELLS: int = 3
const PAD_SEARCH: int = 8
## A saved pad's lowest cell is within this many cells of the origin on each axis.
const CELL_LIMIT: int = 512
const PAD_HALF: int = 1  # PAD_CELLS / 2, rounded down
## How near the rig (or the seam, to set it up) a player stands to work it [PLACEHOLDER].
const REACH_M: float = 3.5
## Two-player drilling. Two stations at a standing rig, each a player's: the drill hand feels
## the TRUE line (free, told to them alone) but sees no dial, the valve hand has the dial, the
## valve and the WD-1. `well_crew` is {} or CREW_KEYS, just for this visit: sent to guests, never
## saved, so a section under way is simply not started after a load. While `run` is true the line
## has kicked by the host's `well_kick` notches, and `dial` is what the gauge shows with it.
const DRILL: String = "drill"
const VALVE: String = "valve"
const CREW_KEYS: Array[String] = ["drill", "valve", "run", "dial"]
## The jobs a held station keeps for its holder. The rest (set up, bolt) are anyone's.
const STATION_OF: Dictionary = { "listen": DRILL, "lean": DRILL, "push": DRILL, "pipe": DRILL, "reset": DRILL,
	"valve": VALVE, "check": VALVE, "trim": VALVE }
## A step aside doesn't lose a station, as it doesn't shut the screen [PLACEHOLDER].
const CREW_SLACK_M: float = 1.0
## The WD-1, whose own small error is what a check carries.
const WD1_ID: String = "reference_gauge"
const PAD_REFUSAL: String = "Leave the ground under the drill rig clear."  # [PLACEHOLDER]
const DEFAULTS: Dictionary = { "BASE_KPA": 60.0, "STEP_KPA": 5.0, "VALVE_MAX": 20, "PIPE_KPA": 6.0, "BAND_LO": 110.0,
	"BAND_HI": 130.0, "SECTIONS": 3, "MUD_MAX": 6, "CRACK_MUD": 3, "OFFSET_MIN": 21.0, "OFFSET_MAX": 30.0,
	"AGREE_KPA": 3.0, "DIAL_STEP": 1.0, "KICK_MIN": 3, "KICK_MAX": 4 }
const HOURS: Dictionary = { "bolt": 1.0, "check": 0.25, "trim": 0.25, "push": 1.0, "pipe": 0.5, "reset": 1.0, "listen": 0.5,
	"crew_push": 0.5, "crew_pipe": 0.25 }


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func whole(key: String) -> int:
	return roundi(num(key))


static func hours_for(job: String) -> float:
	return DataManager.get_number(TABLE, "hours/" + job, float(HOURS.get(job, 0.0)))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


## No rig: the empty state.
static func clean() -> Dictionary:
	return {}


static func has_rig(state: Dictionary) -> bool:
	return not state.is_empty()


static func band_lo() -> float:
	return num("BAND_LO")


static func band_hi() -> float:
	return num("BAND_HI")


## The line's true pressure: the valve's notches and the back-pressure of each piped section.
static func true_kpa(state: Dictionary) -> float:
	return num("BASE_KPA") + int(state.get("valve", 0)) * num("STEP_KPA") + int(state.get("pipes", 0)) * num("PIPE_KPA")


static func band(state: Dictionary) -> StringName:
	return GaugeRules.band_state(true_kpa(state), band_lo(), band_hi())


## What the well gauge shows with this offset (the host's secret) and the state's trim.
static func dial_for(state: Dictionary, offset: float) -> float:
	return GaugeRules.shown(true_kpa(state), offset + float(state.get("trim", 0.0)), num("DIAL_STEP"))


static func dial_in_band(state: Dictionary) -> bool:
	return _green(float(state.get("dial", 0.0)))


static func _green(shown: float) -> bool:
	return shown >= band_lo() and shown <= band_hi()


# --- The secret ---------------------------------------------------------------

## The well gauge's offset for a seed: OFFSET_MIN to OFFSET_MAX kPa either way. Every offset is
## wider than the whole green band, so ANY needle position inside the green misses.
static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:well" % seed_value)
	var sign_value: float = 1.0 if rng.randf() < 0.5 else -1.0
	return { "offset": snappedf(sign_value * rng.randf_range(num("OFFSET_MIN"), num("OFFSET_MAX")), 0.1) }


## The host draws it the first time it is needed. A guest never has one.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	if (farm.well_secret as Dictionary).is_empty():
		# A rig standing with no secret is from a damaged save: give back the draw by seed
		# alone, which older farms had, not a new answer.
		farm.well_secret = draw_secret(farm.world_seed if has_rig(farm.well_state) \
				else ClaimCase.host_salted(farm.world_seed))
	return farm.well_secret


static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'well_secret' is not a dictionary."
	var secret: Dictionary = raw
	if secret.is_empty():
		return ""
	if secret.size() != 1 or not _num(secret.get("offset")):
		return "'well_secret' has the wrong keys or types."
	var size: float = absf(float(secret.offset))
	if size < num("OFFSET_MIN") - 0.051 or size > num("OFFSET_MAX") + 0.051:
		return "'well_secret' has a bad offset."
	return ""


# --- The crew -----------------------------------------------------------------

## Who holds `station`, or "".
static func holder(farm: Node, station: String) -> String:
	return str((farm.well_crew as Dictionary).get(station, ""))


## The station `who` holds, or "".
static func station_held(farm: Node, who: String) -> String:
	for station: String in [DRILL, VALVE]:
		if who != "" and holder(farm, station) == who:
			return station
	return ""


## True with a player on the drill and another on the valve.
static func crewed(farm: Node) -> bool:
	return holder(farm, DRILL) != "" and holder(farm, VALVE) != ""


## True while a crewed section is being drilled.
static func running(farm: Node) -> bool:
	return bool((farm.well_crew as Dictionary).get("run", false))


## The line's true pressure now, with the kick of a section under way. Host only.
static func line_kpa(farm: Node) -> float:
	return true_kpa(farm.well_state) + (int(farm.well_kick) * num("STEP_KPA") if running(farm) else 0.0)


## What the gauge shows now.
static func shown_dial(farm: Node) -> float:
	return float(farm.well_crew.dial) if running(farm) else float(farm.well_state.get("dial", 0.0))


## The kick for the next section: KICK_MIN to KICK_MAX notches either way, one the valve can
## answer. Drawn from the host's secret, the tries and the pipes, so letting go and starting
## again gives the same kick, not a new throw.
static func draw_kick(farm: Node) -> int:
	var state: Dictionary = farm.well_state
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s:%d:%d:kick" % [farm.world_seed, ensure_secret(farm).get("offset", 0.0), state.tries, state.pipes])
	var kick: int = rng.randi_range(whole("KICK_MIN"), whole("KICK_MAX"))
	if rng.randf() < 0.5:
		kick = -kick
	for way: int in [kick, -kick]:
		var probe: Dictionary = state.duplicate()
		for notch: int in whole("VALVE_MAX") + 1:
			probe.valve = notch
			if GaugeRules.band_state(true_kpa(probe) + way * num("STEP_KPA"), band_lo(), band_hi()) == GaugeRules.IN:
				return way
	return 0


## Why `who` can't do `job` because of who stands where, or "".
static func _crew_problem_for(farm: Node, who: String, job: String) -> String:
	tidy(farm)
	var at: String = holder(farm, STATION_OF.get(job, ""))
	if at != "" and at != who:
		return line("station_taken_" + str(STATION_OF[job])) % CoopUI.player_name(at)
	if running(farm) and job not in ["valve", "listen", "push"]:
		return line("run_first")
	if job == "push" and crewed(farm) and not running(farm):
		return line("lean_first")
	return ""


## Ends a section under way: the kick is gone, and nothing was drilled or spent by it.
static func _end_run(farm: Node) -> void:
	farm.well_kick = 0
	if not (farm.well_crew as Dictionary).is_empty():
		farm.well_crew.run = false
		farm.well_crew.dial = 0.0


## Host: lets go for anyone who left the game, walked off or climbed in, and ends a section
## that lost a hand. Called before each job and as the clock runs.
static func tidy(farm: Node) -> void:
	var crew: Dictionary = farm.well_crew
	if FarmCommands.guest or crew.is_empty():
		return
	var state: Dictionary = farm.well_state
	var before: Dictionary = crew.duplicate()
	var here: Array[String] = farm.players_present()
	var open: bool = has_rig(state) and str(state.stage) != "done" and here.size() > 1
	for station: String in [DRILL, VALVE]:
		var who: String = str(crew[station])
		if who != "" and not (open and who in here \
				and ClaimCase.foot_of(farm, who).distance_to(_v(state.site)) <= REACH_M + CREW_SLACK_M):
			crew[station] = ""
	if not crewed(farm):
		_end_run(farm)
	if crew[DRILL] == "" and crew[VALVE] == "":
		farm.well_crew = {}
	if farm.well_crew != before:
		_changed(farm)


## Host: `who` takes `station` (DRILL or VALVE), or lets go of theirs ("").
static func take_station(farm: Node, station: String, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and station not in [DRILL, VALVE, ""]:
		why = line("no_station")
	tidy(farm)
	var mine: String = station_held(farm, who)
	if why == "" and station != "":
		why = _rig_problem(farm, who)
		if why == "" and farm.players_present().size() < 2:
			why = line("crew_alone")
		if why == "" and holder(farm, station) not in ["", who]:
			why = line("station_taken_" + station) % CoopUI.player_name(holder(farm, station))
	if why != "":
		return _no(farm, why)
	if mine == station:
		return reply(farm, true, line("took_" + station) if station != "" else "")
	var cut: bool = running(farm)
	if farm.well_crew.is_empty():
		farm.well_crew = { DRILL: "", VALVE: "", "run": false, "dial": 0.0 }
	if mine != "":
		farm.well_crew[mine] = ""
		_end_run(farm)
	if station != "":
		farm.well_crew[station] = who
	elif holder(farm, DRILL) == "" and holder(farm, VALVE) == "":
		farm.well_crew = {}
	_changed(farm)
	if station == "":
		return reply(farm, true, line("let_go_run") if cut else line("let_go"))
	return reply(farm, true, line("took_" + station))


## Host: the drill hand starts a crewed section. The bit bites, the line kicks, and nothing is
## spent or judged until push().
static func lean(farm: Node, who: String, seen: Array = []) -> Dictionary:
	var why: String = _rig_problem(farm, who)
	if why == "":
		why = _crew_problem_for(farm, who, "lean")
	var state: Dictionary = farm.well_state
	if why == "":
		why = _stale(farm, seen)
	if why == "" and not crewed(farm):
		why = line("need_crew")
	if why == "" and str(state.stage) == "set":
		why = line("need_bolted")
	if why == "" and int(state.depth) > int(state.pipes):
		why = line("pipe_first")
	if why == "":
		why = _time_problem("crew_push")
	if why != "":
		return _no(farm, why)
	farm.well_kick = draw_kick(farm)
	farm.well_crew.run = true
	state.ref = -1.0  # The line moved: the last WD-1 reading is stale.
	_redial(farm)
	_changed(farm)
	return reply(farm, true, line("leaned"))


## "" or why the crew the host sent can't be.
static func crew_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'well_crew' is not a dictionary."
	var crew: Dictionary = raw
	if crew.is_empty():
		return ""
	if crew.size() != CREW_KEYS.size() or not crew.has_all(CREW_KEYS):
		return "'well_crew' has the wrong keys."
	for station: String in [DRILL, VALVE]:
		if not crew[station] is String or str(crew[station]).length() > CoopSession.MAX_TEXT:
			return "'well_crew' has a bad player."
	if not crew.run is bool or not _num(crew.dial) or float(crew.dial) < 0.0 or float(crew.dial) > GaugeRules.FULL_SCALE_KPA:
		return "'well_crew' has a bad section or dial."
	if crew[DRILL] == crew[VALVE] or (crew.run and (crew[DRILL] == "" or crew[VALVE] == "")):
		return "'well_crew' has the wrong hands."
	return ""


# --- The pad ------------------------------------------------------------------

static func _v(pair: Variant) -> Vector2:
	return Vector2(float(pair[0]), float(pair[1]))


static func _cell(pair: Variant) -> Vector2i:
	return Vector2i(int(pair[0]), int(pair[1]))


static func seam_of(farm: Node) -> Vector2:
	var stake: Dictionary = farm.claim_state.stake
	return _v(stake.seam) if stake.has("seam") else Vector2.INF


## The cells of the pad whose lowest cell is `cell0`.
static func pad_cells(cell0: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dz: int in PAD_CELLS:
		for dx: int in PAD_CELLS:
			out.append(cell0 + Vector2i(dx, dz))
	return out


## True when the rig's pad covers `cell`. Before set-up there is no pad (that would give the seam away).
static func on_pad(state: Dictionary, cell: Vector2i) -> bool:
	if not state.has("cell0"):
		return false
	var low: Vector2i = _cell(state.cell0)
	return cell.x >= low.x and cell.y >= low.y and cell.x < low.x + PAD_CELLS and cell.y < low.y + PAD_CELLS


## The middle of the pad, in metres.
static func site_of(cell0: Vector2i) -> Vector2:
	return (Vector2(cell0) + Vector2.ONE * PAD_CELLS * 0.5) * Terrain.CELL_M


## Why the rig can't stand on `cell`, or "": the ground itself, or what players left there.
## `who` (the one setting up) may stand on it.
static func cell_problem(farm: Node, cell: Vector2i, rovers: Array, walkers: Array) -> String:
	var ground: String = Structures.bare_ground_problem(cell, farm.world_seed)
	if ground != "":
		return ground
	if Structures.covers_cell(cell, farm.structures):
		return "Something is built here."
	if int(farm.dug.get(cell, 0)) > 0:
		return "Fill it in first."
	if farm.stone_pieces.has(cell):
		return "Stone is built here."
	for pose: Variant in rovers:
		if pose is Transform3D and StonePieces.covers(cell, pose):
			return "A rover is in the way."
	for at: Variant in walkers:
		if at is Vector2 and Terrain.cell_at(at) == cell:
			return "Someone is standing there."
	return ""


## The pad nearest the seam: { cell0: Vector2i, site: Vector2, ring: int }, or {} when no
## PAD_CELLS square within PAD_SEARCH cells is clear. Rings outward from the seam's cell; inside
## a ring the clear pad whose middle is nearest the seam wins, north rows first on a tie. The
## river puts the seam of about one farm in seven in its "too near the water" band, so the
## search reaches far enough (8 cells, 16 m) to find dry ground on every seed tried.
static func pad_for(farm: Node, who: String = "") -> Dictionary:
	var seam: Vector2 = seam_of(farm)
	if not seam.is_finite():
		return {}
	SaveGame.saving.emit()  # rovers say where they are
	var rovers: Array = []
	for id: String in farm.rover_transforms:
		if id != farm.TUNNEL_ROVER and not farm.rover_is_away(id):
			rovers.append(farm.rover_transforms[id])
	return pad_near(farm, seam, rovers, on_foot(farm, who))


## Where everybody but `who` stands on the farm.
static func on_foot(farm: Node, who: String = "") -> Array:
	var walkers: Array = []
	var w: Node = farm._walkers()
	if w != null:
		for id: Variant in w.out:
			if str(id) != who and w.is_out_on_farm(str(id)):
				var at: Vector3 = w.spot(w.out[id])
				walkers.append(Vector2(at.x, at.z))
	return walkers


static func pad_near(farm: Node, seam: Vector2, rovers: Array, walkers: Array, search: int = PAD_SEARCH) -> Dictionary:
	var middle: Vector2i = Terrain.cell_at(seam)
	var judged: Dictionary = {}
	for ring: int in search + 1:
		var best: Dictionary = {}
		var best_away: float = INF
		for dz: int in range(-ring, ring + 1):
			for dx: int in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var cell0: Vector2i = middle + Vector2i(dx, dz) - Vector2i.ONE * PAD_HALF
				var clear: bool = true
				for cell: Vector2i in pad_cells(cell0):
					if not judged.has(cell):
						judged[cell] = cell_problem(farm, cell, rovers, walkers) == ""
					if not judged[cell]:
						clear = false
						break
				if clear and site_of(cell0).distance_to(seam) < best_away:
					best_away = site_of(cell0).distance_to(seam)
					best = { "cell0": cell0, "site": site_of(cell0), "ring": ring }
		if not best.is_empty():
			return best
	return {}


# --- What the screen shows ----------------------------------------------------

static func owns_wd1(farm: Node) -> bool:
	return (farm.owned_standards as Dictionary).has(WD1_ID)


## The jobs legal now for `who` with the crew as it is, and the stations they may take or leave.
## "" is no one in particular: only the rig's own rules.
static func legal(farm: Node, who: String = "") -> Array[String]:
	var jobs: Array[String] = []
	jobs.assign(_legal_alone(farm))
	if who == "" or not has_rig(farm.well_state) or str(farm.well_state.stage) == "done":
		return jobs
	var out: Array[String] = []
	for job: String in jobs:
		if holder(farm, STATION_OF.get(job, "")) in ["", who] and (not running(farm) or job in ["valve", "listen", "push"]):
			out.append("lean" if job == "push" and crewed(farm) and not running(farm) else job)
	if station_held(farm, who) != "":
		out.append("let_go")
	elif farm.players_present().size() > 1:
		for station: String in [DRILL, VALVE]:
			if holder(farm, station) == "":
				out.append("take_" + station)
	return out


## The jobs the rig itself allows, wherever anyone stands (reach is checked when asked).
static func _legal_alone(farm: Node) -> Array[String]:
	var state: Dictionary = farm.well_state
	if not has_rig(state):
		return ["setup"] if ClaimCase.is_good(farm.claim_state) else []
	var stage: String = str(state.stage)
	if stage == "done":
		return []
	var out: Array[String] = []
	if stage == "set":
		out.append("bolt")
	out.append_array(["valve", "listen"])
	if owns_wd1(farm):
		out.append("check")
		if float(state.ref) >= 0.0:
			out.append("trim")
	if stage in ["bolted", "drilling"]:
		out.append("push" if int(state.depth) == int(state.pipes) else "pipe")
		out.append("reset")
	return out


## Everything the screen may show `who`, from the shared state alone (never the offset or the kick).
static func view(farm: Node, who: String = "") -> Dictionary:
	var state: Dictionary = farm.well_state
	var out: Dictionary = { "rig": has_rig(state), "stage": str(state.get("stage", "")), "band_lo": band_lo(),
		"band_hi": band_hi(), "full_scale": GaugeRules.FULL_SCALE_KPA, "dial": shown_dial(farm),
		"ref": float(state.get("ref", -1.0)), "valve": int(state.get("valve", 0)), "valve_max": whole("VALVE_MAX"),
		"pipes": int(state.get("pipes", 0)), "depth": int(state.get("depth", 0)), "sections": whole("SECTIONS"),
		"mud": int(state.get("mud", whole("MUD_MAX"))), "mud_max": whole("MUD_MAX"), "tries": int(state.get("tries", 0)),
		"burps": int(state.get("burps", 0)), "cracks": int(state.get("cracks", 0)), "last": str(state.get("last", "")),
		"hours": float(state.get("hours", 0.0)), "wd1": owns_wd1(farm), "legal": legal(farm, who), "site": [],
		"drill": holder(farm, DRILL), "valve_hand": holder(farm, VALVE), "station": station_held(farm, who),
		"crewed": crewed(farm), "run": running(farm), "friends": farm.players_present().size() > 1 }
	if has_rig(state):
		out.site = (state.site as Array).duplicate()
	return out


# --- The host's commands ------------------------------------------------------

static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who):
		return line("players_only")
	return ""


static func _near(farm: Node, who: String, spot: Vector2) -> String:
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	if at.distance_to(spot) > REACH_M:
		return line("too_far")
	return ""


## The common checks for a job on a standing rig: who, a rig not done, near it, and with
## `job` that nobody else holds its station.
static func _rig_problem(farm: Node, who: String, job: String = "") -> String:
	var why: String = _guard(farm, who)
	var state: Dictionary = farm.well_state
	if why == "" and not has_rig(state):
		why = line("no_rig")
	if why == "" and str(state.stage) == "done":
		why = line("done_already")
	if why == "":
		why = _near(farm, who, _v(state.site))
	if why == "" and job != "":
		why = _crew_problem_for(farm, who, job)
	return why


## "" when `seen` (what the screen showed, [valve, pipes, depth]) still matches the well, or was not
## given (a direct call), else the moved_on line. A malformed `seen` never matches.
static func _stale(farm: Node, seen: Array) -> String:
	if seen.is_empty():
		return ""
	var state: Dictionary = farm.well_state
	if seen.size() != 3 or not (seen[0] is int and seen[1] is int and seen[2] is int):
		return line("moved_on")
	if int(seen[0]) != int(state.valve) or int(seen[1]) != int(state.pipes) or int(seen[2]) != int(state.depth):
		return line("moved_on")
	return ""


static func _changed(farm: Node) -> void:
	farm.well_changed.emit()


static func reply(farm: Node, ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said, "view": view(farm) }


static func _no(farm: Node, why: String) -> Dictionary:
	return reply(farm, false, why)


## "" when the day can take `job`'s hours, else why not. Nothing is spent yet.
static func _time_problem(job: String) -> String:
	if GameClock.waits_within(hours_for(job) / GameClock.HOURS_PER_DAY):
		return GameState.NO_TIME_TONIGHT
	return ""


static func _spend(farm: Node, job: String) -> void:
	var hours: float = hours_for(job)
	var state: Dictionary = farm.well_state
	state.hours = float(state.hours) + hours
	GameClock.advance(hours / GameClock.HOURS_PER_DAY)


static func _redial(farm: Node) -> void:
	var state: Dictionary = farm.well_state
	var offset: float = float(ensure_secret(farm).get("offset", 0.0))
	state.dial = dial_for(state, offset)
	if running(farm):  # The kick is never in the saved state.
		farm.well_crew.dial = GaugeRules.shown(line_kpa(farm), offset + float(state.trim), num("DIAL_STEP"))


static func setup(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and not ClaimCase.is_good(farm.claim_state):
		why = line("need_stake")
	if why == "" and has_rig(farm.well_state):
		why = line("rig_up")
	if why == "":
		why = _near(farm, who, seam_of(farm))
	if why != "":
		return _no(farm, why)
	var pad: Dictionary = pad_for(farm, who)
	if pad.is_empty():
		return _no(farm, line("no_pad"))
	var site: Vector2 = pad.site
	var cell0: Vector2i = pad.cell0
	ensure_secret(farm)  # Before the rig stands: a new farm's draw is salted.
	farm._keep_spots()
	farm.well_state = { "stage": "set", "site": [site.x, site.y], "cell0": [cell0.x, cell0.y], "valve": 0, "pipes": 0,
		"depth": 0, "mud": whole("MUD_MAX"), "tries": 0, "burps": 0, "cracks": 0, "trim": 0.0, "dial": 0.0, "ref": -1.0,
		"last": "", "hours": 0.0 }
	_redial(farm)
	var said: String = line("set_up")
	if int(pad.ring) > 0:
		said = line("set_up_off") % SP811.number(site.distance_to(seam_of(farm)), 1) + " " + said
	_changed(farm)
	return reply(farm, true, said)


static func bolt(farm: Node, who: String) -> Dictionary:
	var why: String = _rig_problem(farm, who)
	if why == "" and str(farm.well_state.stage) != "set":
		why = line("need_set")
	if why == "":
		why = _time_problem("bolt")
	if why != "":
		return _no(farm, why)
	farm.well_state.stage = "bolted"
	_spend(farm, "bolt")
	_changed(farm)
	return reply(farm, true, line("bolted"))


## A WD-1 reading of the line now: the true pressure plus the WD-1's own small error.
static func wd1_reading(farm: Node) -> float:
	return reference_at(farm, true_kpa(farm.well_state))


static func reference_at(farm: Node, kpa: float) -> float:
	var sensor: DriftingSensor = farm.get_sensor(WD1_ID)
	var error: float = sensor.error if sensor != null else 0.0
	var step: float = sensor.resolution if sensor != null and sensor.resolution > 0.0 else 0.01
	return GaugeRules.shown(kpa, error, step)


static func check_gauge(farm: Node, who: String) -> Dictionary:
	var why: String = _rig_problem(farm, who, "check")
	if why == "" and not owns_wd1(farm):
		why = line("no_wd1")
	if why == "":
		why = TagOut.refusal(farm, WD1_ID)
	if why == "":
		why = _time_problem("check")
	if why != "":
		return _no(farm, why)
	var state: Dictionary = farm.well_state
	_redial(farm)
	state.ref = wd1_reading(farm)
	_spend(farm, "check")
	_changed(farm)
	return reply(farm, true, check_line(state.dial, state.ref))


static func check_line(shown: float, ref: float) -> String:
	var said: String = line("check_agree") % [SP811.number(ref, 1), SP811.number(shown, 0)]
	if not GaugeRules.agree(shown, ref, num("AGREE_KPA")):
		said = line("check_off") % [SP811.number(ref, 1), SP811.number(shown, 0), SP811.number(absf(shown - ref), 0),
			line("word_high") if shown > ref else line("word_low")]
	return said


static func trim_gauge(farm: Node, who: String) -> Dictionary:
	var why: String = _rig_problem(farm, who, "trim")
	var state: Dictionary = farm.well_state
	if why == "" and (not owns_wd1(farm) or float(state.ref) < 0.0):
		why = line("check_first")
	if why == "":
		why = _time_problem("trim")
	if why != "":
		return _no(farm, why)
	var offset: float = float(ensure_secret(farm).get("offset", 0.0))
	state.trim = GaugeRules.trim_for(GaugeRules.shown(true_kpa(state), offset, 0.0), float(state.ref))
	_redial(farm)
	_spend(farm, "trim")
	_changed(farm)
	return reply(farm, true, line("trimmed") % SP811.number(float(state.dial), 0))


static func set_valve(farm: Node, notch: int, who: String) -> Dictionary:
	var why: String = _rig_problem(farm, who, "valve")
	if why != "":
		return _no(farm, why)
	var state: Dictionary = farm.well_state
	var to: int = clampi(notch, 0, whole("VALVE_MAX"))
	if to != int(state.valve):
		state.valve = to
		state.ref = -1.0  # The line changed: the last WD-1 reading is stale.
	_redial(farm)
	_changed(farm)
	return reply(farm, true, line("valve") % [str(to), SP811.number(shown_dial(farm), 0)])


## A clue by the TRUE pressure, whatever the dial shows. `crew` is whether the screen showed both hands
## on the rig: with one gone, the press for the free feel must not pay for a listen alone.
static func listen(farm: Node, who: String, crew: bool = false) -> Dictionary:
	var why: String = _rig_problem(farm, who, "listen")
	if why == "" and crew and not crewed(farm):
		why = line("moved_on")
	if why == "" and crewed(farm):
		# The drill hand feels it through the rod: free, and told to them alone (not kept in `last`).
		return reply(farm, true, line("feel_" + str(GaugeRules.band_state(line_kpa(farm), band_lo(), band_hi()))))
	if why == "":
		why = _time_problem("listen")
	if why != "":
		return _no(farm, why)
	var key: String = "listen_" + str(band(farm.well_state))
	farm.well_state.last = key
	_spend(farm, "listen")
	_changed(farm)
	return reply(farm, true, line(key))


## `run` is whether the screen showed a crewed section under way: with a hand gone, the press that
## was going to finish it must not drill one alone.
static func push(farm: Node, who: String, seen: Array = [], run: bool = false) -> Dictionary:
	var why: String = _rig_problem(farm, who, "push")
	var state: Dictionary = farm.well_state
	if why == "":
		why = _stale(farm, seen)
	if why == "" and not seen.is_empty() and run != running(farm):
		why = line("moved_on")
	if why == "" and str(state.stage) == "set":
		why = line("need_bolted")
	if why == "" and int(state.depth) > int(state.pipes):
		why = line("pipe_first")
	var hours: String = "crew_push" if running(farm) else "push"
	if why == "":
		why = _time_problem(hours)
	if why != "":
		return _no(farm, why)
	_redial(farm)
	var green: bool = _green(shown_dial(farm))
	var said: String
	var truly: StringName = GaugeRules.band_state(line_kpa(farm), band_lo(), band_hi())
	_end_run(farm)  # Judged: the line settles.
	match truly:
		GaugeRules.LOW:
			state.tries = int(state.tries) + 1
			state.burps = int(state.burps) + 1
			state.last = "burp_green" if green else "burp"
			said = line(str(state.last))
		GaugeRules.HIGH:
			state.tries = int(state.tries) + 1
			state.cracks = int(state.cracks) + 1
			state.mud = int(state.mud) - whole("CRACK_MUD")
			state.last = "crack"
			said = line("crack")
			if green:
				said += " " + line("crack_green")
			if int(state.mud) <= 0:
				state.last = "ruined"
				state.stage = "bolted"
				state.depth = 0
				state.pipes = 0
				state.mud = whole("MUD_MAX")
				state.ref = -1.0
				said += " " + line("ruined")
		_:
			state.depth = int(state.depth) + 1
			state.stage = "drilling"
			state.last = "ok"
			said = line("drilled")
	_redial(farm)
	_spend(farm, hours)
	_changed(farm)
	return reply(farm, true, said)


static func add_pipe(farm: Node, who: String) -> Dictionary:
	var why: String = _rig_problem(farm, who, "pipe")
	var state: Dictionary = farm.well_state
	if why == "" and int(state.depth) <= int(state.pipes):
		why = line("need_drilled")
	var hours: String = "crew_pipe" if crewed(farm) else "pipe"
	if why == "":
		why = _time_problem(hours)
	if why != "":
		return _no(farm, why)
	state.pipes = int(state.pipes) + 1
	state.ref = -1.0
	var said: String = line("piped")
	if int(state.pipes) >= whole("SECTIONS"):
		state.stage = "done"
		farm.well_crew = {}
		said = line("done")
	_redial(farm)
	_spend(farm, hours)
	_changed(farm)
	if state.stage == "done":
		farm.claim_quests()
	return reply(farm, true, said)


## Pull the rig down and try again: fresh mud, valve shut, no sections. The gauge keeps its trim.
static func reset(farm: Node, who: String, seen: Array = []) -> Dictionary:
	var why: String = _rig_problem(farm, who, "reset")
	var state: Dictionary = farm.well_state
	if why == "":
		why = _stale(farm, seen)
	if why == "" and str(state.stage) not in ["bolted", "drilling"]:
		why = line("no_reset")
	if why == "":
		why = _time_problem("reset")
	if why != "":
		return _no(farm, why)
	state.stage = "bolted"
	state.depth = 0
	state.pipes = 0
	state.valve = 0
	state.mud = whole("MUD_MAX")
	state.ref = -1.0
	state.last = ""
	_redial(farm)
	_spend(farm, "reset")
	_changed(farm)
	return reply(farm, true, line("reset"))


# --- Saves --------------------------------------------------------------------

static func _num(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


static func _is_pair(value: Variant) -> bool:
	return value is Array and (value as Array).size() == 2 and _num(value[0]) and _num(value[1])


static func _int_in(value: Variant, low: int, high: int) -> bool:
	return value is int and int(value) >= low and int(value) <= high


## "" or why a saved well_state can't be.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'well_state' is not a dictionary."
	var state: Dictionary = raw
	if state.is_empty():
		return ""
	if state.size() != KEYS.size():
		return "'well_state' has the wrong keys."
	for key: Variant in state:
		if not key is String or not KEYS.has(key):
			return "'well_state' has the wrong keys."
	if not state.stage is String or str(state.stage) not in STAGES:
		return "'well_state' has a bad stage."
	if not _is_pair(state.site) or not _is_pair(state.cell0) or not state.cell0[0] is int or not state.cell0[1] is int:
		return "'well_state' has a bad site."
	if absi(int(state.cell0[0])) > CELL_LIMIT or absi(int(state.cell0[1])) > CELL_LIMIT:
		return "'well_state' has a site off the map."
	if site_of(_cell(state.cell0)).distance_to(_v(state.site)) > 0.01:
		return "'well_state' has a site off its pad."
	var sections: int = whole("SECTIONS")
	var mud_max: int = whole("MUD_MAX")
	if not _int_in(state.valve, 0, whole("VALVE_MAX")) or not _int_in(state.pipes, 0, sections) \
			or not _int_in(state.depth, 0, sections) or not _int_in(state.mud, 1, mud_max):
		return "'well_state' has a bad valve, pipe, depth or mud."
	for key: String in ["tries", "burps", "cracks"]:
		if not _int_in(state[key], 0, 1 << 30):
			return "'well_state' has bad tries."
	if int(state.burps) + int(state.cracks) > int(state.tries):
		return "'well_state' has more burps and cracks than tries."
	if not _num(state.trim) or absf(float(state.trim)) > 2.0 * num("OFFSET_MAX") + 5.0:
		return "'well_state' has a bad gauge."
	if not _num(state.dial) or float(state.dial) < 0.0 or float(state.dial) > GaugeRules.FULL_SCALE_KPA:
		return "'well_state' has a bad gauge."
	if not _num(state.ref) or float(state.ref) != -1.0 and (float(state.ref) < 0.0 or float(state.ref) > GaugeRules.FULL_SCALE_KPA):
		return "'well_state' has a bad WD-1 reading."
	if not (state.last is String or state.last is StringName) or str(state.last) not in LASTS:
		return "'well_state' has a bad last word."
	if not _num(state.hours) or float(state.hours) < 0.0:
		return "'well_state' has bad hours."
	var depth: int = int(state.depth)
	var pipes: int = int(state.pipes)
	if depth != pipes and depth != pipes + 1:
		return "'well_state' has pipes and depth that don't match."
	match str(state.stage):
		"set", "bolted":
			if depth != 0:
				return "'well_state' has sections drilled before drilling."
		"drilling":
			if depth == 0 or pipes >= sections:
				return "'well_state' is drilling with nothing drilled, or done."
		"done":
			if pipes != sections:
				return "'well_state' is done without every pipe."
	return ""
