extends "res://tests/coop_net.gd"
## The Marmalade Patch, Roz's claim (slice 381): the rules, the commands, saves and quests.

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 381


func _with_farm(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var was_open: bool = SaveGame.farm_open
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	FarmCommands.guest = false
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(SEED)
	farm.reset_credibility()
	farm.steering.error = 0.0
	var walkers: WalkersScript = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	var commands: CommandsScript = CommandsScript.new()
	commands.state = farm
	commands.walkers = walkers
	var result: Variant = body.call(farm, walkers)
	commands.free()
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	return result if result is String else "The test stopped early."


static func _at3(at: Vector2) -> Vector3:
	return Vector3(at.x, 0.0, at.y)


func _walk(walkers: Node, who: String, at: Vector2) -> void:
	walkers.stand(who, _at3(at))


func _park(farm: Node, walkers: Node, who: String, at: Vector2) -> void:
	walkers.out.erase(who)
	farm.rover_transforms[farm.rover_for(who)] = Transform3D(Basis.IDENTITY, _at3(at))


func _seam(farm: Node) -> Vector2:
	return Vector2(farm.claim_secret.seams[0][0], farm.claim_secret.seams[0][1])


## Two rover spots 20 m from the seam whose lines meet at 90 deg, inside the field and off the mark.
func _spots(seam: Vector2) -> Array[Vector2]:
	var toward: Vector2 = (ClaimCase.CENTER - seam).normalized()
	for turn: float in [45.0, 40.0, 50.0, 35.0, 55.0]:
		var a: Vector2 = seam + toward.rotated(deg_to_rad(turn)) * 20.0
		var b: Vector2 = seam + toward.rotated(deg_to_rad(turn - 90.0)) * 20.0
		var ok: bool = true
		for at: Vector2 in [a, b]:
			ok = ok and at.distance_to(ClaimCase.CENTER) <= ClaimCase.FIELD_M - 0.5 and at.distance_to(ClaimCase.MARK_AT) > ClaimCase.MARK_M + 0.5
		if ok:
			return [a, b]
	return []


## Talk, scoop, read both and weigh, as HOST.
func _to_weighed(farm: GameStateScript, walkers: Node) -> String:
	_walk(walkers, HOST, ClaimCase.ROZ_AT)
	var why: String = farm.talk_to_npc("roz", HOST)
	_walk(walkers, HOST, ClaimCase.PUDDLE_AT)
	if why == "":
		why = farm.claim_scoop(HOST)
	_walk(walkers, HOST, ClaimCase.BOARD_AT)
	for which: String in ["empty", "tin"]:
		if why == "":
			why = farm.claim_hook(which, HOST)
	if why == "":
		why = farm.claim_weigh(_right(farm), HOST)
	return why


func _right(farm: GameStateScript) -> int:
	var options: Array[Dictionary] = ClaimCase.weigh_options(farm.claim_state, farm.world_seed)
	for i: int in options.size():
		if options[i].kind == ClaimCase.RIGHT_WEIGH:
			return i
	return -1


func _shoot(farm: GameStateScript, walkers: Node, at: Vector2) -> Dictionary:
	_park(farm, walkers, HOST, at)
	return farm.claim_survey(HOST)


func _line(seam: Vector2, true_bearing: float, distance: float, error: float) -> Dictionary:
	var from: Vector2 = seam - OrePocket.way(true_bearing) * distance
	return { "from": [from.x, from.y], "bearing": fposmod(true_bearing + error, 360.0) }


# --- Pure rules ---------------------------------------------------------------

func test_places_and_post() -> String:
	var post: Vector2 = ClaimCase.MARK_AT + OrePocket.way(ClaimCase.POST_BEARING) * ClaimCase.POST_DIST
	if post.distance_to(ClaimCase.POST_AT) > 1e-4:
		return "The check post is not 18 m from the mark on 300 deg."
	var call_bearing: float = OrePocket.bearing_deg(Vector2.ZERO, ClaimCase.CENTER)
	if absf(call_bearing - 229.0) > 1.0 or absf(ClaimCase.CENTER.length() - 119.0) > 1.0:
		return "The claim should be about 229 deg and 119 m from the farm."
	if not ClaimCase.invitation().contains("229°") or not ClaimCase.invitation().contains("119 m"):
		return "The call should name 229° and 119 m: " + ClaimCase.invitation()
	return ""


func test_seams_are_stable_spread_and_clear() -> String:
	var first: Dictionary = ClaimCase.draw_secret(SEED)
	if first != ClaimCase.draw_secret(SEED):
		return "The same seed drew different seams."
	var seen: Dictionary = {}
	for seed_value: int in range(1, 201):
		var secret: Dictionary = ClaimCase.draw_secret(seed_value)
		var why: String = ClaimCase.secret_problem(secret)
		if why != "":
			return "Seed %d: %s" % [seed_value, why]
		for at: Array in secret.seams:
			var v := Vector2(at[0], at[1])
			var r: float = v.distance_to(ClaimCase.CENTER)
			if r < 10.0 or r > 24.0 or ClaimCase.in_footprint(v, 3.0) or absf(v.x) >= 116.0 or absf(v.y) >= 116.0:
				return "Seed %d put a seam out of range." % seed_value
		seen[str(secret.seams[0])] = true
		var hook: float = absf(secret.hook_offset_kg)
		if hook < 0.18 or hook > 0.42 or not is_equal_approx(snappedf(secret.hook_offset_kg, 0.01), secret.hook_offset_kg):
			return "Seed %d drew a bad hook offset." % seed_value
	if seen.size() < 190:
		return "Seeds should give different seams."
	var signs: Dictionary = {}
	for seed_value: int in range(1, 41):
		signs[signf(ClaimCase.draw_secret(seed_value).hook_offset_kg)] = true
	return "" if signs.size() == 2 else "The hook offset's sign should come from the seed."


## Slice 385: a new seam keeps off the ground too near the river, the lake or the wash.
func test_new_seams_are_dry() -> String:
	for seed_value: int in range(1, 401):
		for at: Array in ClaimCase.draw_secret(seed_value).seams:
			var v := Vector2(at[0], at[1])
			if Terrain.is_near_water(Terrain.cell_at(v)) or Terrain.water_depth_m(v) > 0.0:
				return "Seed %d put a seam at %s, too near the water." % [seed_value, v]
	return ""


## A farm saved before slice 385 may hold a seam by the water: it must still load.
func test_an_older_saves_wet_seam_still_loads() -> String:
	var wet: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 385
	for _try: int in 20000:
		var at: Vector2 = ClaimCase.CENTER + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(11.0, 23.0)
		if not Terrain.is_near_water(Terrain.cell_at(at)):
			continue
		var secret: Dictionary = ClaimCase.draw_secret(SEED)
		secret.seams[0] = [at.x, at.y]
		if ClaimCase.secret_problem(secret) == "":
			wet = secret
			break
	if wet.is_empty():
		return "secret_problem refused every seam near the water, so an older save could not load."
	return ""


func test_crossing_and_angle() -> String:
	var seam := Vector2(10.0, -5.0)
	var square: Array = [_line(seam, 90.0, 20.0, 0.0), _line(seam, 0.0, 20.0, 0.0)]
	if ClaimCase.crossing(square).distance_to(seam) > 1e-4 or not is_equal_approx(ClaimCase.crossing_angle_deg(square), 90.0):
		return "Square lines should cross on the seam at 90 deg."
	var narrow: Array = [_line(seam, 90.0, 20.0, 0.0), _line(seam, 100.0, 20.0, 0.0)]
	if ClaimCase.crosses(ClaimCase.crossing(narrow)):
		return "Lines 10 deg apart must not cross."
	var behind: Array = [{ "from": [seam.x - 20.0, seam.y], "bearing": 270.0 }, _line(seam, 0.0, 20.0, 0.0)]
	if ClaimCase.crosses(ClaimCase.crossing(behind)):
		return "Lines that meet behind a spot must not cross."
	if ClaimCase.crosses(ClaimCase.crossing([square[0]])):
		return "One line can't cross."
	return ""


func test_every_cause() -> String:
	var seam := Vector2(-80.0, 100.0)
	var cases: Array = [
		["", seam, [_line(seam, 90.0, 20.0, 0.0), _line(seam, 0.0, 20.0, 0.0)]],
		["planted", seam + Vector2(3.0, 0.0), [_line(seam, 90.0, 20.0, 0.0), _line(seam, 0.0, 20.0, 0.0)]],
		["mixed", Vector2.INF, [_line(seam, 90.0, 20.0, 0.0), _line(seam, 0.0, 20.0, 5.0)]],
		# From opposite sides, the lines nearly facing: a small error slides the crossing far along them.
		["shallow", Vector2.INF, [_line(seam, 90.0, 20.0, 1.0), _line(seam, 250.0, 20.0, 1.0)]],
		# From the same side a narrow angle hides nothing: wider lines would miss too.
		["encoder", Vector2.INF, [_line(seam, 90.0, 20.0, 5.0), _line(seam, 110.0, 20.0, 5.0)]],
		["encoder", Vector2.INF, [_line(seam, 90.0, 20.0, 5.0), _line(seam, 0.0, 20.0, 5.0)]],
	]
	for row: Array in cases:
		var lines: Array = row[2]
		var stake: Vector2 = row[1] if row[1].is_finite() else ClaimCase.crossing(lines)
		var got: Dictionary = ClaimCase.judge(stake, lines, seam)
		if got.cause != row[0] or got.good != (row[0] == "") or not is_equal_approx(got.miss, stake.distance_to(seam)):
			return "Expected cause '%s', got %s." % [row[0], got]
		if row[0] != "" and got.miss <= 1.0:
			return "The '%s' case should miss by more than 1 m." % row[0]
	return ""


# --- The quest through the commands -------------------------------------------

func test_bad_order_wrong_place_and_too_far_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_walk(walkers, HOST, ClaimCase.PUDDLE_AT)
		if farm.claim_scoop(HOST) == "":
			return "Scooped before meeting Roz."
		_walk(walkers, HOST, ClaimCase.CENTER + Vector2(30.0, 0.0))
		if farm.talk_to_npc("roz", HOST) == "" or farm.claim_state.met:
			return "Talked to Roz from 30 m."
		_walk(walkers, HOST, ClaimCase.ROZ_AT)
		if farm.talk_to_npc("roz", HOST) != "" or not farm.claim_state.met:
			return "Couldn't meet Roz beside her."
		_walk(walkers, HOST, ClaimCase.BOARD_AT)
		if farm.claim_hook("empty", HOST) == "":
			return "Read the hook before scooping."
		_walk(walkers, HOST, ClaimCase.PUDDLE_AT + Vector2(10.0, 0.0))
		if farm.claim_scoop(HOST) == "" or farm.claim_state.scooped:
			return "Scooped from 10 m."
		_park(farm, walkers, HOST, ClaimCase.PUDDLE_AT)
		if farm.claim_scoop(HOST) == "":
			return "Scooped from a rover."
		_walk(walkers, HOST, ClaimCase.PUDDLE_AT)
		if farm.claim_scoop(HOST) != "":
			return "Couldn't scoop."
		_walk(walkers, HOST, ClaimCase.BOARD_AT)
		if farm.claim_weigh(0, HOST) == "":
			return "Weighed before both readings."
		_park(farm, walkers, HOST, ClaimCase.CENTER)
		var early: Dictionary = farm.claim_survey(HOST)
		if not early.refused:
			return "Shot a line before weighing."
		_walk(walkers, HOST, ClaimCase.BOARD_AT)
		farm.claim_hook("empty", HOST)
		farm.claim_hook("tin", HOST)
		if farm.claim_weigh(_right(farm), HOST) != "":
			return "Couldn't weigh."
		_walk(walkers, HOST, ClaimCase.CENTER)
		if farm.claim_plant(HOST) == "" or farm.claim_pull(HOST) == "":
			return "Planted or pulled with no lines."
		_park(farm, walkers, HOST, Vector2.ZERO)
		if not farm.claim_survey(HOST).refused:
			return "Shot a line from the farm."
		var spots: Array[Vector2] = _spots(_seam(farm))
		if spots.is_empty():
			return "No spots for seed %d." % SEED
		for at: Vector2 in spots:
			if _shoot(farm, walkers, at).refused:
				return "Couldn't shoot from %s." % at
		var cross: Vector2 = ClaimCase.crossing(farm.claim_state.lines)
		_walk(walkers, HOST, cross + Vector2(3.0, 0.0))
		if farm.claim_plant(HOST) == "" or farm.claim_state.tries != 0:
			return "Planted 3 m from the crossing."
		farm.claim_secret.seams[0] = [cross.x + 10.0, cross.y]  # a stake off the seam
		_walk(walkers, HOST, cross)
		if farm.claim_plant(HOST) != "" or farm.claim_state.stake.good:
			return "Couldn't plant a bad stake."
		if farm.claim_plant(HOST) == "":
			return "Planted twice without pulling."
		_walk(walkers, HOST, cross + Vector2(3.0, 0.0))
		if farm.claim_pull(HOST) == "":
			return "Pulled from 3 m."
		if farm.claim_weigh(0, HOST) == "" or farm.claim_scoop(HOST) == "":
			return "Repeated a finished step."
		var guest_side: bool = FarmCommands.guest
		FarmCommands.guest = true
		var guest_why: String = farm.claim_pull(HOST)
		FarmCommands.guest = guest_side
		return "" if guest_why != "" else "A guest's copy changed the claim."
	)


func test_weighing_right_and_wrong() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_walk(walkers, HOST, ClaimCase.ROZ_AT)
		farm.talk_to_npc("roz", HOST)
		_walk(walkers, HOST, ClaimCase.PUDDLE_AT)
		farm.claim_scoop(HOST)
		_walk(walkers, HOST, ClaimCase.BOARD_AT)
		farm.claim_hook("tin", HOST)
		farm.claim_hook("empty", HOST)
		var secret: Dictionary = farm.claim_secret
		var readings: Dictionary = farm.claim_state.readings
		if not is_equal_approx(readings.empty, secret.hook_offset_kg) or not is_equal_approx(readings.tin, snappedf(secret.wax_kg + secret.hook_offset_kg, 0.01)):
			return "The hook readings are wrong: %s" % readings
		if farm.claim_state.hook != ["tin", "empty"]:
			return "The hook should keep the order read."
		var options: Array[Dictionary] = ClaimCase.weigh_options(farm.claim_state, farm.world_seed)
		var kinds: Array = options.map(func(o: Dictionary) -> String: return o.kind)
		kinds.sort()
		if kinds != ["minus", "plus", "shown"] or options != ClaimCase.weigh_options(farm.claim_state, farm.world_seed):
			return "Expected the three answers in a fixed order."
		for i: int in options.size():
			if options[i].kind == "minus":
				continue
			var hint: String = farm.claim_weigh(i, HOST)
			if hint == "" or farm.claim_state.weighed or hint != ClaimCase.line("weigh_hint_" + options[i].kind):
				return "A wrong answer should give its hint and change nothing."
		var right: int = _right(farm)
		if not is_equal_approx(options[right].kg, snappedf(secret.wax_kg, 0.01)):
			return "The right answer is not the wax."
		if farm.claim_weigh(right, HOST) != "" or not farm.claim_state.weighed:
			return "The right answer didn't weigh."
		var orders: Dictionary = {}
		for seed_value: int in range(1, 30):
			var order: Array = ClaimCase.weigh_options(farm.claim_state, seed_value).map(func(o: Dictionary) -> String: return o.kind)
			orders[str(order)] = true
		return "" if orders.size() > 1 else "The answer order should change with the seed."
	)


func test_lines_encoder_pull_and_redo() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_weighed(farm, walkers)
		if why != "":
			return why
		var stages: Array[String] = [farm.claim_stage]
		var seam: Vector2 = _seam(farm)
		var spots: Array[Vector2] = _spots(seam)
		farm.steering.error = 5.0
		var first: Dictionary = _shoot(farm, walkers, spots[0])
		var true_first: float = OrePocket.bearing_deg(spots[0], seam)
		if first.refused or first.kind != "seam" or first.replaced != -1 or absf(ClaimCase._wrap(first.bearing - true_first - 5.0)) > maxf(farm.steering.resolution, 0.001):
			return "The first line should read true + 5 deg: %s" % first
		stages.append(farm.claim_stage)
		var second: Dictionary = _shoot(farm, walkers, spots[1])
		if second.refused or second.replaced != -1 or second.problem != "":
			return "The second line was refused or didn't cross: %s" % second
		var cross: Vector2 = ClaimCase.crossing(farm.claim_state.lines)
		if cross.distance_to(seam) <= 1.0:
			return "A 5 deg error should move the crossing more than 1 m."
		_walk(walkers, HOST, cross)
		if farm.claim_plant(HOST) != "":
			return "Couldn't plant at the crossing."
		var stake: Dictionary = farm.claim_state.stake
		if stake.good or stake.cause != "encoder" or farm.claim_state.tries != 1 or stake.has("seam"):
			return "Expected an encoder miss with no seam shown: %s" % stake
		if not ClaimCase.stake_line(stake).contains(ClaimCase.line("try_post")):
			return "Roz should mention the check post."
		if farm.npc_mood("roz").get("mood", "") != "rueful":
			return "A stake off the seam should make Roz rueful."
		stages.append(farm.claim_stage)
		# A bad stake stays while a line is shot again.
		farm.steering.error = 0.0
		var again: Dictionary = _shoot(farm, walkers, spots[0] + Vector2(2.0, 0.0))
		if again.replaced != 0 or farm.claim_state.lines.size() != 2 or farm.claim_state.stake.is_empty():
			return "A line within 6 m should replace that line and keep the stake: %s" % again
		var last: Dictionary = farm.claim_state.lines[1]
		if Vector2(last.from[0], last.from[1]).distance_to(spots[0] + Vector2(2.0, 0.0)) > 1e-3:
			return "The new line should be the newest."
		_shoot(farm, walkers, spots[1])
		cross = ClaimCase.crossing(farm.claim_state.lines)
		if cross.distance_to(seam) > 0.2:
			return "A zeroed encoder should cross on the seam."
		_walk(walkers, HOST, cross)
		if farm.claim_plant(HOST) == "":
			return "Planted over a bad stake."
		_walk(walkers, HOST, Vector2(stake.at[0], stake.at[1]) + Vector2(1.5, 0.0))
		if farm.claim_pull(HOST) != "" or not farm.claim_state.stake.is_empty():
			return "Couldn't pull the bad stake."
		stages.append(farm.claim_stage)
		_walk(walkers, HOST, cross)
		if farm.claim_plant(HOST) != "" or not farm.claim_state.stake.good or farm.claim_state.tries != 2:
			return "The redo should be good: %s" % farm.claim_state.stake
		stake = farm.claim_state.stake
		var view: Dictionary = ClaimCase.board_view(farm)
		if view.seam != stake.seam or (view.true_bearings as Array).size() != 2 or (view.encoder as Array).size() != 2:
			return "A good stake should show the seam and true bearings."
		stages.append(farm.claim_stage)
		var refused: Dictionary = _shoot(farm, walkers, spots[1])
		if not refused.refused or not farm.claim_state.stake.good:
			return "A good stake should stop the shooting and stay."
		if farm.claim_pull(HOST) == "":
			return "Pulled a good stake."
		for i: int in range(1, stages.size()):
			if ClaimCase.STAGES.find(stages[i]) < ClaimCase.STAGES.find(stages[i - 1]):
				return "The stage went back: %s" % [stages]
		return "" if stages.back() == "staked" else "Expected staked, got %s." % [stages]
	)


func test_oldest_line_goes_and_no_crossing_is_said() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_weighed(farm, walkers)
		if why != "":
			return why
		var seam: Vector2 = _seam(farm)
		var spots: Array[Vector2] = _spots(seam)
		_shoot(farm, walkers, spots[0])
		_shoot(farm, walkers, spots[1])
		# A third spot nearer the seam than the second, the same way: the first goes, and these can't cross.
		# The seam is a random draw, so this keeps off the check post (as _spots does), which reads something else.
		var near: Vector2 = seam
		for part: float in [0.6, 0.4, 0.2]:
			near = seam + (spots[1] - seam) * part
			if near.distance_to(ClaimCase.MARK_AT) > ClaimCase.MARK_M + 0.5:
				break
		var third: Dictionary = _shoot(farm, walkers, near)
		if third.replaced != 0 or third.problem == "" or farm.claim_state.lines.size() != 2:
			return "The oldest line should go, and the lines shouldn't cross: %s" % third
		if ClaimCase.board_view(farm).get("problem", "") != ClaimCase.line("no_cross"):
			return "The board should say the lines don't cross."
		_walk(walkers, HOST, seam)
		return "" if farm.claim_plant(HOST) == ClaimCase.line("no_cross") else "Planted with lines that don't cross."
	)


func test_check_post() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_park(farm, walkers, HOST, ClaimCase.MARK_AT)
		if not farm.claim_survey(HOST).refused:
			return "The check post read before meeting Roz."
		_walk(walkers, HOST, ClaimCase.ROZ_AT)
		farm.talk_to_npc("roz", HOST)
		farm.steering.error = 2.1
		_park(farm, walkers, HOST, ClaimCase.MARK_AT + Vector2(1.0, 1.0))
		var got: Dictionary = farm.claim_survey(HOST)
		if got.refused or got.kind != "post" or not is_equal_approx(got.bearing, snappedf(302.1, farm.steering.resolution)):
			return "The check post should read 302.1: %s" % got
		if not farm.claim_state.lines.is_empty():
			return "The check post is not a line."
		var said: String = ClaimCase.post_line(got.bearing)
		return "" if said == "CHECK POST: reads 302.1°, painted 300.0°" else "Bad log: " + said
	)


# --- The invite, saves and quests ---------------------------------------------

func test_day_four_invite_comes_once() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm._on_day_started(3)
		if farm.claim_state.called:
			return "Roz called before day 4."
		for day: int in [4, 5, 6]:
			GameClock.elapsed_days = float(day - 1)
			farm._on_day_started(day)
		var calls: int = farm.phone_log.count(ClaimCase.invitation())
		if calls != 1 or not farm.claim_state.called or farm.claim_stage != "called":
			return "Expected one call, got %d." % calls
		# Its quest waits its turn (QuestQueue).
		for day: int in range(7, 20):
			GameClock.elapsed_days = float(day - 1)
			farm._on_day_started(day)
		if not farm.quest_state.has("something_orange"):
			return "The call should bring Something Orange: %s" % [farm.quest_state.keys()]
		if not farm.is_quest_or_job_notice(ClaimCase.invitation()):
			return "The call should be a quest notice."
		var met: GameStateScript = GameStateScript.new()
		met.claim_state.met = true
		ClaimCase.invite(met)
		var quiet: bool = not met.claim_state.called
		met.free()
		return "" if quiet else "Someone who found Roz early shouldn't get the call."
	)


func test_old_save_and_bad_saves() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_weighed(farm, walkers)
		if why != "":
			return why
		var old: Dictionary = farm.farm_to_dict()
		old.erase("claim_state")
		old.erase("claim_secret")
		if farm.farm_from_dict(old) != "" or farm.claim_state != ClaimCase.clean() or not farm.claim_secret.is_empty():
			return "An old save should start the claim clean."
		why = _to_weighed(farm, walkers)
		var spots: Array[Vector2] = _spots(_seam(farm))
		_shoot(farm, walkers, spots[0])
		_shoot(farm, walkers, spots[1])
		_walk(walkers, HOST, ClaimCase.crossing(farm.claim_state.lines))
		farm.claim_plant(HOST)
		var saved: Dictionary = farm.farm_to_dict()
		var good: Dictionary = saved.claim_state
		var cases: Array = [null, [], {}, good.merged({ "junk": 1 }, true)]
		for change: Dictionary in [{ "met": 1 }, { "met": false }, { "scooped": false }, { "weighed": false },
				{ "hook": ["empty"] }, { "hook": ["tin", "tin"] }, { "hook": ["empty", "lid"] }, { "readings": {} },
				{ "readings": { "empty": 0.2, "tin": "1" } }, { "tries": -1 }, { "tries": 0 }, { "tries": 1.0 },
				{ "lines": [good.lines[0]] }, { "lines": good.lines + good.lines },
				{ "lines": [good.lines[0], { "from": [0, 0], "bearing": 360.0 }] },
				{ "lines": [good.lines[0], { "from": [0], "bearing": 10.0 }] },
				{ "stake": { "at": [0, 0] } }, { "stake": good.stake.merged({ "miss": 5.0 }, true) },
				{ "stake": good.stake.merged({ "cause": "luck" }, true) },
				{ "stake": good.stake.merged({ "miss": NAN }, true) }]:
			cases.append(good.merged(change, true))
		for bad: Variant in cases:
			saved.claim_state = bad
			if ClaimCase.problem(bad) == "" or farm.farm_dict_problem(saved) == "":
				return "Accepted a bad claim_state %s." % [bad]
		saved.claim_state = good
		var secret: Dictionary = saved.claim_secret
		for bad_secret: Variant in [[], secret.merged({ "junk": 1 }, true), secret.merged({ "seams": [] }, true),
				secret.merged({ "seams": [[0, 0], [1, 1], [2, 2]] }, true), secret.merged({ "hook_offset_kg": 0.9 }, true),
				secret.merged({ "wax_kg": -1.0 }, true)]:
			saved.claim_secret = bad_secret
			if farm.farm_dict_problem(saved) == "":
				return "Accepted a bad claim_secret %s." % [bad_secret]
		return ""
	)


func test_save_and_load_mid_quest() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_weighed(farm, walkers)
		if why != "":
			return why
		_shoot(farm, walkers, _spots(_seam(farm))[0])
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var state: Dictionary = farm.claim_state.duplicate(true)
		var secret: Dictionary = farm.claim_secret.duplicate(true)
		farm.claim_state = ClaimCase.clean()
		farm.claim_secret = {}
		why = farm.farm_from_dict(saved)
		if why != "" or farm.claim_state != state or farm.claim_secret != secret or farm.claim_stage != "lined":
			return "Lost the claim on reload. %s" % why
		return ""
	)


func test_quests_progress_and_pay_once() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var credits: int = farm.credits
		var why: String = _to_weighed(farm, walkers)
		if why != "":
			return why
		var first: Dictionary = farm.quest_state.get("something_orange", {})
		if int(first.get("done", -1)) < 0 or not farm.quest_state.has("two_lines_and_a_stake"):
			return "Something Orange should be done and the next offered: %s" % [farm.quest_state.keys()]
		if farm.credits != credits + 60:
			return "Something Orange should pay 60, paid %d." % (farm.credits - credits)
		var spots: Array[Vector2] = _spots(_seam(farm))
		_shoot(farm, walkers, spots[0])
		_shoot(farm, walkers, spots[1])
		_walk(walkers, HOST, ClaimCase.crossing(farm.claim_state.lines))
		if farm.claim_plant(HOST) != "" or not farm.claim_state.stake.good:
			return "The stake should be good."
		if int(farm.quest_state.two_lines_and_a_stake.get("done", -1)) < 0 or farm.credits != credits + 180:
			return "Two Lines and a Stake should be done and pay 120."
		var lab: int = farm.lab_xp
		farm.claim_quests()
		farm.update_quests()
		farm._on_day_started(GameClock.get_day_index() + 1)
		return "" if farm.credits == credits + 180 and farm.lab_xp == lab else "A quest paid twice."
	)


# --- Review fixes -------------------------------------------------------------

func test_small_encoder_errors_are_the_encoder() -> String:
	var seam := Vector2(-80.0, 100.0)
	var judged: int = 0
	for error: float in [2.0, 3.0, 3.5, -2.0, -3.0, -3.5]:
		for other: float in [0.0, 110.0]:  # square, then narrow from the same side
			var lines: Array = [_line(seam, 90.0, 20.0, error), _line(seam, other, 20.0, error)]
			var got: Dictionary = ClaimCase.judge(ClaimCase.crossing(lines), lines, seam)
			if got.miss <= ClaimCase.GOOD_M:
				continue
			judged += 1
			if got.cause != "encoder" or got.good:
				return "%s deg on lines at 90 and %s should be the encoder: %s" % [error, other, got]
	return "" if judged >= 10 else "Only %d of the 12 cases missed." % judged


func test_a_stake_beside_a_good_crossing_is_planted() -> String:
	var seam := Vector2(-80.0, 100.0)
	var error: float = rad_to_deg(asin(0.5 / (20.0 * sqrt(2.0))))
	var lines: Array = [_line(seam, 90.0, 20.0, error), _line(seam, 0.0, 20.0, error)]
	var cross: Vector2 = ClaimCase.crossing(lines)
	if absf(cross.distance_to(seam) - 0.5) > 0.01:
		return "The crossing should be 0.5 m off, is %s." % cross.distance_to(seam)
	var got: Dictionary = ClaimCase.judge(cross + (cross - seam).normalized() * 0.4, lines, seam)
	return "" if got.miss > ClaimCase.GOOD_M and got.cause == "planted" else "Expected planted: %s" % got


func test_bearings_wrap_at_north() -> String:
	if ClaimCase.turn(-1e-17) != 0.0 or ClaimCase.turn(360.0) != 0.0 or not is_equal_approx(ClaimCase.turn(359.9), 359.9):
		return "turn should give 0 up to 360: %s, %s, %s" % [ClaimCase.turn(-1e-17), ClaimCase.turn(360.0), ClaimCase.turn(359.9)]
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var seam := Vector2(-80.0, 100.0)
		# [true bearing, error]: one reads 359.5 for 0, the other 0.3 for 359.8.
		for row: Array in [[0.0, -0.5, "anticlockwise"], [359.8, 0.5, "clockwise"]]:
			var lines: Array = [_line(seam, row[0], 20.0, row[1]), _line(seam, 90.0, 20.0, row[1])]
			lines[0].bearing = ClaimCase.turn(lines[0].bearing)
			if absf(ClaimCase.line_error(lines[0], seam) - row[1]) > 0.01:
				return "The error across north should be %s, got %s." % [row[1], ClaimCase.line_error(lines[0], seam)]
			var cross: Vector2 = ClaimCase.crossing(lines)
			if not ClaimCase.crosses(cross) or cross.distance_to(seam) > 0.3:
				return "Lines read across north should cross by the seam, got %s." % cross
			var got: Dictionary = ClaimCase.judge(cross, lines, seam)
			if not got.good:
				return "A good stake across north was judged %s." % got
			if ClaimCase.judge(seam + Vector2(3.0, 0.0), lines, seam).cause != "planted":
				return "A stake 3 m off a good crossing should be planted, not the encoder's fault."
			var state: Dictionary = ClaimCase.clean()
			state.lines = lines
			state.stake = { "at": [cross.x, cross.y], "miss": got.miss, "cause": "", "good": true, "seam": [seam.x, seam.y],
				"true_bearings": lines.map(func(line: Dictionary) -> float:
					return OrePocket.bearing_deg(Vector2(line.from[0], line.from[1]), seam)) }
			farm.claim_state = state
			var said: Array = ClaimCase.board_view(farm).encoder
			var want: String = ClaimCase.line("encoder_read") % [SP811.number(0.5, 1), ClaimCase.line(row[2])]
			if said != [want, want]:
				return "The board should say '%s' for both lines, says %s." % [want, said]
		return ""
	)


func test_steering_zeroed_between_lines_is_mixed() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_weighed(farm, walkers)
		if why != "":
			return why
		var spots: Array[Vector2] = _spots(_seam(farm))
		farm.steering.error = 5.0
		_shoot(farm, walkers, spots[0])
		farm.steering.error = 0.0
		_shoot(farm, walkers, spots[1])
		_walk(walkers, HOST, ClaimCase.crossing(farm.claim_state.lines))
		why = farm.claim_plant(HOST)
		return "" if why == "" and farm.claim_state.stake.cause == "mixed" else "Expected mixed: %s %s" % [why, farm.claim_state.stake]
	)


func test_the_newer_line_can_be_replaced() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_weighed(farm, walkers)
		if why != "":
			return why
		var spots: Array[Vector2] = _spots(_seam(farm))
		_shoot(farm, walkers, spots[0])
		_shoot(farm, walkers, spots[1])
		var first: Dictionary = farm.claim_state.lines[0].duplicate(true)
		var near: Vector2 = spots[1].move_toward(ClaimCase.CENTER, 2.0)
		var again: Dictionary = _shoot(farm, walkers, near)
		if again.refused or again.kind != "seam" or again.replaced != 1 or again.lines != 2:
			return "A line by the newer one should replace it: %s" % again
		var lines: Array = farm.claim_state.lines
		if lines.size() != 2 or lines[0] != first or Vector2(lines[1].from[0], lines[1].from[1]).distance_to(near) > 1e-3:
			return "The older line should stay and the new one follow it: %s" % [lines]
		return ""
	)


func test_check_post_reads_after_a_good_stake() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_weighed(farm, walkers)
		var spots: Array[Vector2] = _spots(_seam(farm))
		_shoot(farm, walkers, spots[0])
		_shoot(farm, walkers, spots[1])
		_walk(walkers, HOST, ClaimCase.crossing(farm.claim_state.lines))
		if why != "" or farm.claim_plant(HOST) != "" or not farm.claim_state.stake.good:
			return "Couldn't plant a good stake. " + why
		var before: Dictionary = farm.claim_state.duplicate(true)
		var got: Dictionary = _shoot(farm, walkers, ClaimCase.MARK_AT)
		if got.refused or got.kind != "post" or absf(got.bearing - ClaimCase.POST_BEARING) > maxf(farm.steering.resolution, 0.001):
			return "The check post should still read after a good stake: %s" % got
		return "" if farm.claim_state == before else "Sighting the post changed the claim."
	)


func test_more_bad_saves_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_weighed(farm, walkers)
		var spots: Array[Vector2] = _spots(_seam(farm))
		_shoot(farm, walkers, spots[0])
		_shoot(farm, walkers, spots[1])
		_walk(walkers, HOST, ClaimCase.crossing(farm.claim_state.lines))
		if why != "" or farm.claim_plant(HOST) != "" or not farm.claim_state.stake.good:
			return "Couldn't plant a good stake. " + why
		var saved: Dictionary = farm.farm_to_dict()
		var good: Dictionary = saved.claim_state
		var off: Dictionary = { "at": good.stake.at, "miss": 1.0, "cause": "encoder", "good": false }
		saved.claim_state = good.merged({ "stake": off }, true)
		if farm.farm_dict_problem(saved) != "":
			return "Refused a fair bad stake: " + farm.farm_dict_problem(saved)
		var bad: Dictionary = {
			"lines before weighing": { "weighed": false, "stake": {}, "tries": 0 },
			"a good stake with a cause": { "stake": good.stake.merged({ "cause": "encoder" }, true) },
			"a good stake that missed": { "stake": good.stake.merged({ "miss": ClaimCase.GOOD_M + 0.01 }, true) },
			"a bad stake that hit": { "stake": off.merged({ "miss": ClaimCase.GOOD_M }, true) },
		}
		for bearing: float in [-0.1, -90.0, NAN, INF]:
			bad["a bearing of %s" % bearing] = { "lines": [good.lines[0], { "from": good.lines[1].from, "bearing": bearing }] }
		for label: String in bad:
			saved.claim_state = good.merged(bad[label], true)
			if ClaimCase.problem(saved.claim_state) == "" or farm.farm_dict_problem(saved) == "":
				return "Accepted %s." % label
		saved.claim_state = good
		var secret: Dictionary = saved.claim_secret
		var bad_secrets: Array[Dictionary] = [secret.merged({ "wax_kg": 0.0 }, true)]
		for offset: float in [0.17, -0.17, 0.0]:
			bad_secrets.append(secret.merged({ "hook_offset_kg": offset }, true))
		# A second seam that is fine but for standing within SEAM_APART of the first.
		var seams: Array = secret.seams
		var third := Vector2(seams[2][0], seams[2][1])
		for step: int in 72:
			var near: Vector2 = _seam(farm) + Vector2.from_angle(step * TAU / 72.0) * (ClaimCase.SEAM_APART - 0.5)
			if ClaimCase._seam_ok(near, []) and near.distance_to(third) >= ClaimCase.SEAM_APART:
				bad_secrets.append(secret.merged({ "seams": [seams[0], [near.x, near.y], seams[2]] }, true))
				break
		if bad_secrets.size() != 5:
			return "Found no close seam to try."
		for bad_secret: Dictionary in bad_secrets:
			saved.claim_secret = bad_secret
			if ClaimCase.secret_problem(bad_secret) == "" or farm.farm_dict_problem(saved) == "":
				return "Accepted a bad claim_secret %s." % [bad_secret]
		saved.claim_secret = secret
		return farm.farm_dict_problem(saved)
	)


# --- The salt (slice 398) ------------------------------------------------------

func test_the_host_salts_the_claim_draw() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var seen: Dictionary = {}
		for i: int in 8:
			farm.claim_secret = {}
			var drawn: Dictionary = ClaimCase.ensure_secret(farm)
			if ClaimCase.secret_problem(drawn) != "" or drawn == ClaimCase.draw_secret(SEED):
				return "A new claim should not be drawn from the seed alone."
			if ClaimCase.ensure_secret(farm) != drawn:
				return "A saved draw should not be redrawn."
			seen[var_to_str(drawn)] = true
		if seen.size() != 8:
			return "Farms with one seed should hide different claims."
		return ""
	)


func test_saved_and_older_claims_keep_their_draw() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		# A fresh salted draw, then the seed-only draw an older farm saved.
		for old: bool in [false, true]:
			farm.claim_secret = ClaimCase.draw_secret(SEED) if old else {}
			var kept: Dictionary = ClaimCase.ensure_secret(farm).duplicate(true)
			farm.claim_state.merge({ "met": true, "scooped": true, "hook": ["empty"],
				"readings": { "empty": kept.hook_offset_kg } }, true)
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var why: String = farm.farm_from_dict(saved)
			if why != "" or farm.claim_secret != kept or ClaimCase.ensure_secret(farm) != kept:
				return "A claim mid-quest should load with the same draw: " + why
		return ""
	)


func test_a_begun_claim_with_no_secret_gets_the_seed_draw_back() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		for begun: Dictionary in [{ "hook": ["empty"] }, { "lines": [{}] }, { "stake": { "good": false } }, { "tries": 1 }]:
			farm.claim_state = ClaimCase.clean()
			farm.claim_state.merge(begun, true)
			farm.claim_secret = {}
			if ClaimCase.ensure_secret(farm) != ClaimCase.draw_secret(SEED):
				return "A lost secret should not become a new answer: %s" % [begun]
		return ""
	)


func test_a_guest_is_sent_nothing_of_the_claim_draw() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		ClaimCase.ensure_secret(farm)
		var first: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		farm.claim_secret = ClaimCase.draw_secret(SEED + 1)
		var second: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		if first.has("claim_secret") or var_to_bytes(first) != var_to_bytes(second):
			return "What a guest gets should not depend on the claim draw."
		return ""
	)


func test_scooped_wax_alone_still_gets_a_salted_draw() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		# Scooping draws nothing, so this is an ordinary claim, not a lost secret.
		farm.claim_state.merge({ "called": true, "met": true, "scooped": true }, true)
		if ClaimCase.ensure_secret(farm) == ClaimCase.draw_secret(SEED):
			return "A claim not yet measured should be salted."
		return ""
	)
