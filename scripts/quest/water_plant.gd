class_name WaterPlant
extends RefCounted
## The clean water plant on the west bank pad (slice 390). Its screen says all is fine, but it
## only knows what its four instruments tell it: a filter gauge stuck at 0, a panel set to the
## wrong 4-20 mA range, a tank sensor that reads wrong and drifts, and the balance that cross-checks
## them. Rules only. The public part lives in river_state.plant; the true values live in
## river_secret.plant, on the host alone. Every number and line is [PLACEHOLDER] in data/water_plant.json.

const TABLE: StringName = &"water_plant"
const LASTS: Array[String] = ["", "filter_check", "filter_ok", "filter_bad", "filter_service", "feed", "panel_ok", "panel_bad",
	"range", "dip", "level_ok", "level_bad", "zero_level", "balance_ok", "balance_bad", "made", "sent", "sold"]
const MAS: Array[int] = [4, 8, 12, 16, 20]
const FILTER_AT: Vector2 = Vector2(-30.6, 8.4)
const PANEL_AT: Vector2 = Vector2(-27.0, 6.6)
const TANK_AT: Vector2 = Vector2(-23.4, 8.4)
const REACH_M: float = RiverPump.REACH_M
## The most clean water a cistern may hold above its own capacity. The save check uses this
## ceiling, so the data file's TOP_UP_MAX_L can lower it but never raise it.
const TOP_UP_MAX_L: float = 200.0
const SECRET_KEYS: Array[String] = ["clog", "stuck", "urv", "gain", "tank", "dir"]
const DEFAULTS: Dictionary = {
	"RANGE_HI_LPM": 60.0, "PANEL_STEP": 0.5, "PANEL_TOL_LPM": 1.5, "URV_MIN": 30.0, "URV_MAX": 100.0, "URV_STEP": 5.0,
	"DP_CLEAN_KPA": 4.0, "DP_SPAN_KPA": 36.0, "DP_LIMIT_KPA": 12.0, "DP_TOL_KPA": 3.0, "DP_STEP_KPA": 0.5,
	"CLOG_START_MIN": 0.5, "CLOG_START_MAX": 0.9, "CLOG_FRESH": 0.04, "CLOG_PER_DAY": 0.025, "CLOG_MAX": 0.95,
	"TANK_CAP_L": 300.0, "TANK_START_MIN": 70, "TANK_START_MAX": 110, "HEEL_L": 20.0, "MIN_DIP_L": 20.0,
	"LEVEL_TOL_L": 5.0, "LEVEL_STEP_L": 0.5, "GAIN_SPREAD": 0.05, "GAIN_MAX": 0.25, "GAIN_PER_DAY": 0.004,
	"URV_PER_DAY": 0.4, "BALANCE_HOURS": 2.0, "BALANCE_TOL": 0.05, "RECOVERY": 0.7, "BASE_L": 100.0, "MIN_EFF": 0.3,
	"FILTER_WEIGHT": 0.6, "TOP_UP_MAX_L": 200.0, "PRICE_CR_PER_L": 0.5,
}
const HOURS: Dictionary = {"filter_check": 0.5, "filter_service": 1.0, "feed": 0.25, "set_range": 0.25, "dip": 0.25,
	"zero_level": 0.25, "deliver": 0.0}
const JOBS: Array[String] = ["filter_check", "filter_service", "feed", "set_range", "dip", "zero_level", "balance", "deliver"]


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func whole(key: String) -> int:
	return roundi(num(key))


static func hours_for(job: String) -> float:
	if job == "balance":
		return num("BALANCE_HOURS")
	return DataManager.get_number(TABLE, "hours/" + job, float(HOURS.get(job, 0.0)))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


## How much clean water may stand in the cistern above its own capacity.
static func top_up_l() -> float:
	return clampf(num("TOP_UP_MAX_L"), 0.0, TOP_UP_MAX_L)


static func clean() -> Dictionary:
	return {"filter": {"gauge": 0.0, "ref": -1.0, "ok": false, "swaps": 0},
		"panel": {"points": {}, "ok": false},
		"level": {"shown": 0.0, "dip": -1.0, "ok": false},
		"balance": {}, "made": 0.0, "eff": 0, "days": 0, "total": 0.0, "sold": 0.0, "sent": 0.0, "last": ""}


## The public plant, or an empty one before wake() (a 389 farm, or a guest's copy of one).
static func _plant(farm: Node) -> Dictionary:
	return (farm.river_state as Dictionary).get("plant", {})


static func _part(farm: Node, key: String) -> Dictionary:
	return _plant(farm).get(key, {})


# --- Host-only truths. Never shown, logged or sent; only their effects are. ---

static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:water_plant" % seed_value)
	var clog: float = snappedf(rng.randf_range(num("CLOG_START_MIN"), num("CLOG_START_MAX")), 0.01)
	var ranges: Array[float] = []
	var step: float = maxf(num("URV_STEP"), 1.0)
	var urv: float = num("URV_MIN")
	while urv <= num("URV_MAX") + 0.001:
		if not is_equal_approx(urv, num("RANGE_HI_LPM")):
			ranges.append(urv)
		urv += step
	var tank: float = float(rng.randi_range(whole("TANK_START_MIN"), whole("TANK_START_MAX")))
	# Big enough that the first dip can't miss it: the sensor starts LEVEL_TOL_L + 2 L out or more.
	var least: float = ceilf((num("LEVEL_TOL_L") + 2.0) / tank * 100.0) / 100.0
	var size: float = minf(snappedf(least + rng.randf_range(0.0, num("GAIN_SPREAD")), 0.001), num("GAIN_MAX"))
	var sign_of: float = -1.0 if rng.randf() < 0.5 else 1.0
	return {"clog": clog, "stuck": true, "urv": ranges[rng.randi_range(0, ranges.size() - 1)], "gain": sign_of * size,
		"tank": tank, "dir": -1 if rng.randf() < 0.5 else 1}


## Keys and types only, so a changed data file can't lock a farm out.
static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'river_secret.plant' is not a dictionary."
	var secret: Dictionary = raw
	if secret.size() != SECRET_KEYS.size():
		return "'river_secret.plant' has the wrong keys."
	for key: String in SECRET_KEYS:
		if not secret.has(key):
			return "'river_secret.plant' has the wrong keys."
	if not secret.stuck is bool or not secret.dir is int or int(secret.dir) not in [-1, 1]:
		return "'river_secret.plant' has the wrong types."
	for key: String in ["clog", "urv", "gain", "tank"]:
		if not RiverPump._num(secret[key]):
			return "'river_secret.plant' has the wrong types."
	return ""


## Whether today's numbers allow this secret (drift included). One that doesn't is drawn again.
static func secret_fits(raw: Variant) -> bool:
	if secret_problem(raw) != "":
		return false
	var secret: Dictionary = raw
	return float(secret.clog) >= 0.0 and float(secret.clog) <= num("CLOG_MAX") + 0.0001 \
		and float(secret.urv) >= num("URV_MIN") - 0.0001 and float(secret.urv) <= num("URV_MAX") + 0.0001 \
		and absf(float(secret.gain)) <= num("GAIN_MAX") + 0.0001 \
		and float(secret.tank) >= 0.0 and float(secret.tank) <= num("TANK_CAP_L") + 0.0001


static func _secret(farm: Node) -> Dictionary:
	return (farm.river_secret as Dictionary).get("plant", {})


static func dp_true(secret: Dictionary) -> float:
	return num("DP_CLEAN_KPA") + num("DP_SPAN_KPA") * float(secret.get("clog", 0.0))


static func _filter_f(secret: Dictionary) -> float:
	return 1.0 - num("FILTER_WEIGHT") * float(secret.get("clog", 0.0))


static func _panel_f(secret: Dictionary) -> float:
	var hi: float = num("RANGE_HI_LPM")
	return 1.0 - minf(0.5, absf(float(secret.get("urv", hi)) - hi) / hi)


static func _level_f(secret: Dictionary) -> float:
	return 1.0 - minf(0.5, 2.0 * absf(float(secret.get("gain", 0.0))))


## Host only: the share of full output the plant makes today.
static func efficiency(farm: Node) -> float:
	var secret: Dictionary = _secret(farm)
	return clampf(_filter_f(secret) * _panel_f(secret) * _level_f(secret), num("MIN_EFF"), 1.0)


static func _panel_shows(secret: Dictionary, ma: int) -> float:
	return snappedf(float(ma - 4) / 16.0 * float(secret.urv), num("PANEL_STEP"))


static func _expected(ma: int) -> float:
	return float(ma - 4) / 16.0 * num("RANGE_HI_LPM")


static func _sensor_shows(secret: Dictionary) -> float:
	return snappedf(float(secret.tank) * (1.0 + float(secret.gain)), num("LEVEL_STEP_L"))


## Puts the plant's own gauge and tank sensor in line with the hidden truth.
static func _settle(farm: Node) -> void:
	var plant: Dictionary = _plant(farm)
	var secret: Dictionary = _secret(farm)
	if plant.is_empty() or secret.is_empty():
		return
	plant.filter.gauge = 0.0 if bool(secret.stuck) else snappedf(dp_true(secret), num("DP_STEP_KPA"))
	plant.level.shown = _sensor_shows(secret)


## Called by RiverPump.wake() on the host: gives a 389 farm its plant and a farm without the
## plant's secret its draw. With a newly drawn secret the old checks mean nothing, so they start
## again; what the plant made, sent and sold stays.
static func wake_state(farm: Node) -> void:
	var state: Dictionary = farm.river_state
	var new_secret: bool = not secret_fits((farm.river_secret as Dictionary).get("plant", null))
	if new_secret:
		# String keys, not .plant: a StringName key would fail the save check.
		# The world seed goes to guests, so mix in host-only randomness: the draw is saved once, never redone.
		# A generator of its own: the shared one may have been seeded, and stays untouched.
		var host_dice := RandomNumberGenerator.new()
		host_dice.randomize()
		(farm.river_secret as Dictionary)["plant"] = draw_secret(hash([farm.world_seed, host_dice.randi()]))
	if not state.has("plant"):
		state["plant"] = clean()
	elif new_secret:
		var fresh: Dictionary = clean()
		fresh.filter.swaps = int(state.plant.filter.swaps)
		for key: String in ["filter", "panel", "level", "balance"]:
			state.plant[key] = fresh[key]
	_settle(farm)


# --- Public readers: fine on a guest, from the public state only. ---

static func running(farm: Node) -> bool:
	return RiverPump.ready(farm) and bool(_part(farm, "filter").get("ok", false)) and bool(_part(farm, "panel").get("ok", false)) \
		and bool(_part(farm, "level").get("ok", false)) and bool(_part(farm, "balance").get("ok", false))


## How much more the cistern can take on top of today's water.
static func farm_room_l(farm: Node) -> float:
	return maxf(farm.CISTERN_CAPACITY_L + top_up_l() - float(farm.cistern_liters), 0.0)


static func legal(farm: Node) -> Dictionary:
	var filter: Dictionary = _part(farm, "filter")
	var level: Dictionary = _part(farm, "level")
	var on: bool = running(farm)
	return {"plant_filter_check": RiverPump.owns_wd1(farm) and RiverPump.true_flow_lpm_state(farm.river_state) > 0.0,
		"plant_filter_service": float(filter.get("ref", -1.0)) >= 0.0 and not bool(filter.get("ok", false)),
		"plant_feed": true, "plant_set_range": true, "plant_dip": true,
		"plant_zero_level": float(level.get("dip", -1.0)) >= 0.0 and not bool(level.get("ok", false)),
		"plant_balance": RiverPump.ready(farm),
		"plant_deliver_farm": on and farm_room_l(farm) >= 1.0, "plant_deliver_colony": on}


static func view(farm: Node) -> Dictionary:
	var plant: Dictionary = _plant(farm).duplicate(true)
	if plant.is_empty():
		plant = clean()
	var hours: Dictionary = {}
	for job: String in JOBS:
		hours[job] = hours_for(job)
	return {"plant": plant, "running": running(farm), "ready": RiverPump.ready(farm), "owns_wd1": RiverPump.owns_wd1(farm),
		"legal": legal(farm), "hours": hours, "tank_cap_l": num("TANK_CAP_L"), "heel_l": num("HEEL_L"),
		"range_hi_lpm": num("RANGE_HI_LPM"), "mas": MAS.duplicate(), "urv_min": num("URV_MIN"), "urv_max": num("URV_MAX"),
		"urv_step": num("URV_STEP"), "dp_limit_kpa": num("DP_LIMIT_KPA"), "price_cr_per_l": num("PRICE_CR_PER_L"),
		"top_up_max_l": top_up_l(), "farm_room_l": farm_room_l(farm), "level_shown": float((plant.level as Dictionary).get("shown", 0.0))}


static func reply(farm: Node, ok: bool, said: String) -> Dictionary:
	return {"ok": ok, "line": said, "view": view(farm)}


static func _no(farm: Node, why: String) -> Dictionary:
	return reply(farm, false, why)


# --- Guards, time and change, as RiverPump does them. ---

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
	return line("too_far") if at.distance_to(spot) > REACH_M else ""


static func _problem(farm: Node, who: String, spot: Vector2) -> String:
	var why: String = _guard(farm, who)
	if why == "":
		why = _near(farm, who, spot)
	return why


static func _time_problem(job: String) -> String:
	var hours: float = hours_for(job)
	if hours <= 0.0:
		return ""
	return GameState.NO_TIME_TONIGHT if GameClock.waits_within(hours / GameClock.HOURS_PER_DAY) else ""


static func _spend(farm: Node, job: String) -> void:
	var hours: float = hours_for(job)
	if hours <= 0.0:
		return
	(farm.river_state as Dictionary).hours = float((farm.river_state as Dictionary).get("hours", 0.0)) + hours
	GameClock.advance(hours / GameClock.HOURS_PER_DAY)


## Wakes the pump (and so the plant) and runs the shared guards. "" when the job may go ahead.
static func _start(farm: Node, who: String, spot: Vector2) -> String:
	RiverPump.wake(farm)
	return _problem(farm, who, spot)


static func _n(value: float, digits: int = 1) -> String:
	return SP811.number(value, digits)


# --- Commands. Each returns reply(); none puts a hidden value into a line. ---

static func filter_check(farm: Node, who: String) -> Dictionary:
	var why: String = _start(farm, who, FILTER_AT)
	if why == "" and not RiverPump.owns_wd1(farm):
		why = line("no_wd1")
	if why == "":
		why = TagOut.refusal(farm, RiverPump.WD1_ID)
	if why == "" and RiverPump.true_flow_lpm_state(farm.river_state) <= 0.0:
		why = line("no_flow")
	if why == "":
		why = _time_problem("filter_check")
	if why != "":
		return _no(farm, why)
	var before: Dictionary = (farm.river_state as Dictionary).duplicate(true)
	var plant: Dictionary = _plant(farm)
	var ref: float = RiverPump._wd1_at(farm, dp_true(_secret(farm)))
	var gauge: float = float(plant.filter.gauge)
	var ok: bool = absf(ref - gauge) <= num("DP_TOL_KPA") and ref <= num("DP_LIMIT_KPA")
	plant.filter.ref = ref
	plant.filter.ok = ok
	plant.last = "filter_ok" if ok else "filter_bad"
	_spend(farm, "filter_check")
	RiverPump._changed(farm, before)
	if ok:
		return reply(farm, true, line("filter_ok") % [_n(ref), _n(gauge)])
	return reply(farm, true, line("filter_bad") % [_n(ref), _n(gauge), _n(num("DP_LIMIT_KPA"), 0)])


static func filter_service(farm: Node, who: String) -> Dictionary:
	var why: String = _start(farm, who, FILTER_AT)
	var filter: Dictionary = _part(farm, "filter")
	if why == "" and float(filter.get("ref", -1.0)) < 0.0:
		why = line("check_first")
	if why == "" and bool(filter.get("ok", false)):
		return _no(farm, line("filter_fine"))
	if why == "":
		why = _time_problem("filter_service")
	if why != "":
		return _no(farm, why)
	var before: Dictionary = (farm.river_state as Dictionary).duplicate(true)
	var secret: Dictionary = _secret(farm)
	secret.clog = num("CLOG_FRESH")
	secret.stuck = false
	filter.ref = -1.0
	filter.ok = false
	filter.swaps = int(filter.swaps) + 1
	_plant(farm).last = "filter_service"
	_settle(farm)
	_spend(farm, "filter_service")
	RiverPump._changed(farm, before)
	return reply(farm, true, line("filter_service"))


static func feed(farm: Node, ma: int, who: String) -> Dictionary:
	var why: String = _start(farm, who, PANEL_AT)
	if why == "" and ma not in MAS:
		why = line("bad_ma")
	if why == "":
		why = _time_problem("feed")
	if why != "":
		return _no(farm, why)
	var before: Dictionary = (farm.river_state as Dictionary).duplicate(true)
	var plant: Dictionary = _plant(farm)
	var points: Dictionary = plant.panel.points
	var shown: float = _panel_shows(_secret(farm), ma)
	points.erase(str(ma))  # a re-test moves to the end, so the window shows the latest
	points[str(ma)] = shown
	var key: String = "feed"
	if points.size() == MAS.size():
		var ok: bool = true
		for each: int in MAS:
			if absf(float(points[str(each)]) - _expected(each)) > num("PANEL_TOL_LPM"):
				ok = false
		plant.panel.ok = ok
		key = "panel_ok" if ok else "panel_bad"
	plant.last = key
	_spend(farm, "feed")
	RiverPump._changed(farm, before)
	if key == "feed":
		return reply(farm, true, line("fed") % [str(ma), _n(shown), _n(_expected(ma))])
	return reply(farm, true, line(key) % [str(ma), _n(shown)])


static func set_range(farm: Node, urv: int, who: String) -> Dictionary:
	var why: String = _start(farm, who, PANEL_AT)
	var step: int = maxi(whole("URV_STEP"), 1)
	if why == "" and (urv < whole("URV_MIN") or urv > whole("URV_MAX") or urv % step != 0):
		why = line("bad_urv") % [str(whole("URV_MIN")), str(whole("URV_MAX")), str(step)]
	if why == "":
		why = _time_problem("set_range")
	if why != "":
		return _no(farm, why)
	var before: Dictionary = (farm.river_state as Dictionary).duplicate(true)
	var plant: Dictionary = _plant(farm)
	_secret(farm).urv = float(urv)
	plant.panel = {"points": {}, "ok": false}
	_unbalance(plant)
	plant.last = "range"
	_spend(farm, "set_range")
	RiverPump._changed(farm, before)
	return reply(farm, true, line("range_set") % str(urv))


static func _unbalance(plant: Dictionary) -> void:
	if not (plant.balance as Dictionary).is_empty():
		plant.balance.ok = false


static func dip(farm: Node, who: String) -> Dictionary:
	var why: String = _start(farm, who, TANK_AT)
	if why == "" and float(_secret(farm).tank) < num("MIN_DIP_L"):
		why = line("tank_low")
	if why == "":
		why = _time_problem("dip")
	if why != "":
		return _no(farm, why)
	var before: Dictionary = (farm.river_state as Dictionary).duplicate(true)
	var plant: Dictionary = _plant(farm)
	var stick: float = snappedf(float(_secret(farm).tank), 1.0)
	var shown: float = float(plant.level.shown)
	var ok: bool = absf(shown - stick) <= num("LEVEL_TOL_L")
	plant.level.dip = stick
	plant.level.ok = ok
	plant.last = "level_ok" if ok else "level_bad"
	_spend(farm, "dip")
	RiverPump._changed(farm, before)
	return reply(farm, true, line("level_ok" if ok else "level_bad") % [_n(stick, 0), _n(shown)])


static func zero_level(farm: Node, who: String) -> Dictionary:
	var why: String = _start(farm, who, TANK_AT)
	var level: Dictionary = _part(farm, "level")
	if why == "" and float(level.get("dip", -1.0)) < 0.0:
		why = line("dip_first")
	if why == "" and bool(level.get("ok", false)):
		return _no(farm, line("level_fine"))
	if why == "":
		why = _time_problem("zero_level")
	if why != "":
		return _no(farm, why)
	var before: Dictionary = (farm.river_state as Dictionary).duplicate(true)
	var plant: Dictionary = _plant(farm)
	_secret(farm).gain = 0.0
	level.dip = -1.0
	level.ok = false
	_unbalance(plant)
	plant.last = "zero_level"
	_settle(farm)
	_spend(farm, "zero_level")
	RiverPump._changed(farm, before)
	return reply(farm, true, line("zeroed"))


static func balance(farm: Node, who: String) -> Dictionary:
	var why: String = _start(farm, who, PANEL_AT)
	if why == "" and not RiverPump.ready(farm):
		why = line("not_ready")
	if why == "":
		why = _time_problem("balance")
	if why != "":
		return _no(farm, why)
	var before: Dictionary = (farm.river_state as Dictionary).duplicate(true)
	var plant: Dictionary = _plant(farm)
	var secret: Dictionary = _secret(farm)
	var in_true: float = RiverPump.true_flow_lpm_state(farm.river_state) * 60.0 * num("BALANCE_HOURS")
	# A proving run: its clean water goes back to the river, so the tank (and what can be sold) is untouched.
	var clean_true: float = in_true * num("RECOVERY") * _filter_f(secret)
	var waste: float = in_true - clean_true
	var in_shown: float = in_true * float(secret.urv) / num("RANGE_HI_LPM")
	var clean_shown: float = clean_true * (1.0 + float(secret.gain))
	var gap: float = in_shown - (clean_shown + waste)
	var ok: bool = absf(gap) <= num("BALANCE_TOL") * in_shown
	plant.balance = {"in": snappedf(in_shown, 0.1), "clean": snappedf(clean_shown, 0.1), "waste": snappedf(waste, 0.1),
		"gap": snappedf(gap, 0.1), "ok": ok}
	plant.last = "balance_ok" if ok else "balance_bad"
	_settle(farm)
	_spend(farm, "balance")
	RiverPump._changed(farm, before)
	var key: String = "balance_ok" if ok else ("balance_high" if gap > 0.0 else "balance_low")
	var shown: Dictionary = plant.balance
	return reply(farm, true, line(key) % [Shuttle.span_text(num("BALANCE_HOURS")), _n(float(shown["in"])), _n(float(shown.clean)),
		_n(float(shown.waste)), _n(float(shown.gap))])


static func deliver(farm: Node, dest: String, liters: int, who: String) -> Dictionary:
	var why: String = _start(farm, who, TANK_AT)
	if why == "" and dest not in ["farm", "colony"]:
		why = line("bad_dest")
	if why == "" and liters < 1:
		why = line("bad_liters")
	if why == "" and not running(farm):
		why = line("not_running")
	if why != "":
		return _no(farm, why)
	var secret: Dictionary = _secret(farm)
	var take: float = floorf(minf(float(liters), float(secret.tank) - num("HEEL_L")))
	if take < 1.0:
		return _no(farm, line("tank_heel"))
	if dest == "farm":
		take = minf(take, floorf(farm_room_l(farm)))
		if take < 1.0:
			return _no(farm, line("cistern_full"))
	var credits: int = floori(take * num("PRICE_CR_PER_L"))
	if dest == "colony" and credits < 1:
		return _no(farm, line("too_little"))
	var before: Dictionary = (farm.river_state as Dictionary).duplicate(true)
	var plant: Dictionary = _plant(farm)
	secret.tank = float(secret.tank) - take
	if dest == "farm":
		farm.cistern_liters = minf(float(farm.cistern_liters) + take, farm.CISTERN_CAPACITY_L + top_up_l())
		plant.sent = float(plant.sent) + take
		plant.last = "sent"
	else:
		farm.add_credits(credits)
		plant.sold = float(plant.sold) + take
		plant.last = "sold"
	_settle(farm)
	RiverPump._changed(farm, before)
	if dest == "farm":
		return reply(farm, true, line("sent") % _n(take, 0))
	return reply(farm, true, line("sold") % [_n(take, 0), SP811.integer(credits)])


## Host only, at day start, after RiverPump.wake(). A running plant makes the day's water and then
## drifts; the checks it passed still stand until the player checks again. An idle plant does not age.
static func day_started(farm: Node) -> void:
	if FarmCommands.guest or not running(farm):
		return
	var secret: Dictionary = _secret(farm)
	if secret.is_empty():
		return
	var before: Dictionary = (farm.river_state as Dictionary).duplicate(true)
	var plant: Dictionary = _plant(farm)
	var eff: float = efficiency(farm)
	# Only what the tank has room for counts as made; the rest overflows to the drain.
	var made: float = minf(num("BASE_L") * eff, maxf(num("TANK_CAP_L") - float(secret.tank), 0.0))
	secret.tank = minf(float(secret.tank) + made, num("TANK_CAP_L"))
	plant.made = made
	plant.eff = roundi(100.0 * eff)
	plant.days = int(plant.days) + 1
	plant.total = float(plant.total) + made
	plant.last = "made"
	var dir: float = float(secret.dir)
	secret.clog = minf(float(secret.clog) + num("CLOG_PER_DAY"), num("CLOG_MAX"))
	secret.gain = clampf(float(secret.gain) + dir * num("GAIN_PER_DAY"), -num("GAIN_MAX"), num("GAIN_MAX"))
	secret.urv = clampf(float(secret.urv) - dir * num("URV_PER_DAY"), num("URV_MIN"), num("URV_MAX"))
	_settle(farm)
	RiverPump._changed(farm, before)


# --- Save checks: keys, types and words only. ---

static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'river_state.plant' is not a dictionary."
	var plant: Dictionary = raw
	if not _keys_are(plant, ["filter", "panel", "level", "balance", "made", "eff", "days", "total", "sold", "sent", "last"]):
		return "'river_state.plant' has the wrong keys."
	var filter: Variant = plant.filter
	if not filter is Dictionary or not _keys_are(filter, ["gauge", "ref", "ok", "swaps"]) or not RiverPump._num(filter.gauge) \
			or not RiverPump._num(filter.ref) or not filter.ok is bool or not filter.swaps is int or int(filter.swaps) < 0:
		return "'river_state.plant' has a bad filter."
	var panel: Variant = plant.panel
	if not panel is Dictionary or not _keys_are(panel, ["points", "ok"]) or not panel.ok is bool or not panel.points is Dictionary:
		return "'river_state.plant' has a bad panel."
	for ma: Variant in panel.points:
		if not ma is String or str(ma) not in ["4", "8", "12", "16", "20"] or not RiverPump._num(panel.points[ma]):
			return "'river_state.plant' has a bad panel."
	var level: Variant = plant.level
	if not level is Dictionary or not _keys_are(level, ["shown", "dip", "ok"]) or not RiverPump._num(level.shown) \
			or not RiverPump._num(level.dip) or not level.ok is bool:
		return "'river_state.plant' has a bad level."
	var run: Variant = plant.balance
	if not run is Dictionary or not ((run as Dictionary).is_empty() or _balance_fits(run)):
		return "'river_state.plant' has a bad balance."
	for key: String in ["made", "total", "sold", "sent"]:
		if not RiverPump._num(plant[key]) or float(plant[key]) < 0.0:
			return "'river_state.plant' has a bad total."
	if not plant.eff is int or not plant.days is int or int(plant.eff) < 0 or int(plant.days) < 0:
		return "'river_state.plant' has a bad total."
	if not plant.last is String or str(plant.last) not in LASTS:
		return "'river_state.plant' has a bad last word."
	return ""


static func _balance_fits(run: Dictionary) -> bool:
	if not _keys_are(run, ["in", "clean", "waste", "gap", "ok"]) or not run.ok is bool:
		return false
	for key: String in ["in", "clean", "waste", "gap"]:
		if not RiverPump._num(run[key]):
			return false
	return true


static func _keys_are(dict: Dictionary, keys: Array[String]) -> bool:
	if dict.size() != keys.size():
		return false
	for key: String in keys:
		if not dict.has(key):
			return false
	return true
