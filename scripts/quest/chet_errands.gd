class_name ChetErrands
extends RefCounted
## Chet Delivers (slice 449): after Certainty Plus folds, Chet carries out-of-scope instruments to
## OIRM and back, one crate at a time, and guesses what each crate weighs. The trip itself is
## GameState's own, so the certificate is the same whoever carried it. Host-run; it lives in
## certainty_state and nothing in it is a secret. Every number and word is a [PLACEHOLDER] in
## data/chet_errands.json.

const TABLE: StringName = &"chet_errands"
const KEY: String = "errands"
const QUEST: String = "chet_delivers"
## day: when he called. sent: crates he has taken so far. out: the instrument he has with him, or "".
## log: the newest crates that came home. done: the day the tenth did, or 0.
const KEYS: Array[String] = ["day", "sent", "out", "log", "done"]
const ROW_KEYS: Array[String] = ["no", "id", "day", "guess", "u", "scale", "scale_u"]
const LOG_KEPT: int = 10
const LAST_CRATE: int = 10
const KG_MAX: float = 1000.0
const DEFAULTS: Dictionary = { "MORNINGS": 2.0, "TIME_SHARE": 0.75, "FEE": 40.0, "SCALE_U_KG": 0.02, "PACKING_KG": 0.15 }


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, DEFAULTS[key])


static func line(key: String, more: Dictionary = {}) -> String:
	return str(DataManager.get_value(TABLE, key, "")).format(more)


static func state_of(farm: Node) -> Dictionary:
	return farm.certainty_state.get(KEY, {})


## "" before he calls; then open, running once he has taken a crate, and done from the tenth on.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = state_of(farm)
	if state.is_empty():
		return ""
	return "done" if int(state.done) > 0 else "running" if int(state.sent) > 0 else "open"


## The day he is back with the crate he has out, or 0.
static func back_day(farm: Node) -> int:
	var state: Dictionary = state_of(farm)
	return 0 if state.is_empty() or state.out == "" else int(farm.at_oirm.get(state.out, 0))


# --- Mornings and trips (host) ----------------------------------------------------------------

## His call is the quest's own offer line.
static func dawn(farm: Node, day: int) -> void:
	if not state_of(farm).is_empty() or CollapseCase.stage_of(farm) != "folded" or farm._everyone_away() \
			or day < int(farm.certainty_state[CollapseCase.KEY].folded) + maxi(int(num("MORNINGS")), 1):
		return
	farm.certainty_state[KEY] = { "day": day, "sent": 0, "out": "", "log": [], "done": 0 }
	farm.certainty_changed.emit()


## What OIRM charges today, and Chet's own on top.
static func fee(farm: Node) -> int:
	return farm.oirm_trip_fee() + maxi(int(num("FEE")), 0)


## The day a crate sent today is home: a share of the usual days, never more of them.
static func return_day(farm: Node) -> int:
	var today: int = GameClock.get_day_index()
	var usual: int = farm.oirm_trip_back() - today
	return today + clampi(roundi(usual * num("TIME_SHARE")), 1, maxi(usual, 1))


static func send(farm: Node, who: String, standard_id: String) -> Dictionary:
	if FarmCommands.guest:
		return _no(FarmCommands.fallback(&"not_host"))
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return _no(FarmCommands.fallback(&"players_only"))
	var state: Dictionary = state_of(farm)
	if state.is_empty():
		return _no(line("no_yet"))
	if state.out != "":
		return _no(line("no_out", { "day": SP811.integer(back_day(farm)) }))
	var sent: Dictionary = farm._send_to_oirm(standard_id, true)
	if sent.ok:
		state.sent = int(state.sent) + 1
		state.out = standard_id
		_changed(farm)
	return sent


static func _no(said: String) -> Dictionary:
	return { "ok": false, "reason": said }


static func _changed(farm: Node) -> void:
	farm.certainty_changed.emit()
	farm.certainty_quests()


## After the morning's returns: his crate is home once OIRM no longer has what was in it.
static func landed(farm: Node, day: int) -> void:
	var state: Dictionary = state_of(farm)
	if state.is_empty() or state.out == "" or farm.at_oirm.has(state.out):
		return
	var row: Dictionary = crate(farm.world_seed, int(state.sent), str(state.out))
	row["day"] = day
	state.out = ""
	state.log.append(row)
	while state.log.size() > LOG_KEPT:
		state.log.pop_front()
	var tenth: bool = row.no == LAST_CRATE
	if tenth:
		state.done = day
	farm.post_phone(line("phone_tenth" if tenth else "phone_back", { "no": SP811.integer(row.no), "said": statement(row), "scale": scale_text(row) }))
	_changed(farm)


# --- The guess ----------------------------------------------------------------------------------

static func _plan(no: int) -> Dictionary:
	var rows: Array = DataManager.get_value(TABLE, "crates", [])
	return rows[no - 1] if no <= rows.size() else DataManager.get_value(TABLE, "after", {})


## Crate `no` with `id` in it: the same on every machine and after every load.
static func crate(world_seed: int, no: int, id: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:chet_crate:%d" % [world_seed, no])
	var plan: Dictionary = _plan(no)
	var weights: Dictionary = DataManager.get_value(TABLE, "weights_kg", {})
	var scale_u: float = num("SCALE_U_KG")
	var kg: float = float(weights.get(id, weights.get("other", 4.5))) + rng.randf_range(-1.0, 1.0) * num("PACKING_KG")
	var u: float = float(plan.get("u_kg", 0.0))
	var step: float = float(plan.get("step_kg", 1.0))
	var off: float = rng.randf_range(float(plan.low_kg), float(plan.high_kg)) if plan.has("low_kg") else rng.randfn(0.0, u / 2.0)
	return { "no": no, "id": id, "guess": maxf(snappedf(float(plan.get("guess_kg", kg + off)), step), step), "u": u,
		"scale": snappedf(kg + rng.randfn(0.0, scale_u / 2.0), 0.01), "scale_u": scale_u }


static func en(row: Dictionary) -> float:
	return EnScore.score(row.guess, row.u, row.scale, row.scale_u)


## Whether what he said is true, by the game's one rule for two results.
static func holds(row: Dictionary) -> bool:
	return EnScore.passes(en(row))


static func inside(farm: Node) -> int:
	return (state_of(farm).get("log", []) as Array).filter(holds).size()


# --- Words --------------------------------------------------------------------------------------

## His guess and his give-or-take with the same decimals.
static func _numbers(row: Dictionary) -> Dictionary:
	var places: int = 0 if is_equal_approx(row.u, roundf(row.u)) and is_equal_approx(row.guess, roundf(row.guess)) else 1
	return { "guess": SP811.number(row.guess, places), "u": SP811.number(row.u, places) }


static func statement(row: Dictionary) -> String:
	return line("say_about" if row.u > 0.0 else "say_exact", _numbers(row))


static func scale_text(row: Dictionary) -> String:
	return "(%s ± %s)" % [SP811.number(row.scale, 2), SP811.number(row.scale_u, 2)]


static func verdict(row: Dictionary) -> String:
	var score: float = en(row)
	return line("refused" if score == EnScore.REFUSED else "holds" if holds(row) else "fails", { "en": EnScore.text(score) })


static func log_line(row: Dictionary) -> String:
	return line("ui_row", { "no": SP811.integer(row.no), "short": line("short_about" if row.u > 0.0 else "short_exact", _numbers(row)),
		"scale": scale_text(row), "verdict": line("row_yes" if holds(row) else "row_no") })


static func note(row: Dictionary) -> String:
	return str(_plan(row.no).get("note", ""))


## The tenth crate's stamp for the certificate wall, or {}. It stays when the log has moved on.
static func wall(farm: Node) -> Dictionary:
	if stage_of(farm) != "done":
		return {}
	var plan: Dictionary = _plan(LAST_CRATE)
	var day: int = int(state_of(farm).done)
	var words: Dictionary = _numbers({ "guess": float(plan.get("guess_kg", 0.0)), "u": float(plan.get("u_kg", 0.0)) })
	return { "title": line("wall", words.merged({ "no": SP811.integer(LAST_CRATE), "day": SP811.integer(day) })), "day": day }


# --- Saves --------------------------------------------------------------------------------------

## True if a saved `errands` can be, in a certainty_state that is right without it.
static func is_ok(raw: Variant, certainty: Dictionary) -> bool:
	if not raw is Dictionary or raw.size() != KEYS.size() or not raw.has_all(KEYS) or not certainty.has(CollapseCase.KEY):
		return false
	var folded: int = certainty[CollapseCase.KEY].folded
	if folded <= 0 or not CollapseCase._day_ok(raw.day, folded + 1) or not raw.sent is int or raw.sent < 0 or raw.sent > CertaintyCase.DAY_MAX \
			or not raw.out is String or raw.out.length() > CoopSession.MAX_TEXT or not raw.log is Array or not raw.done is int:
		return false
	var home: int = raw.sent - (0 if raw.out == "" else 1)
	if home < 0 or raw.log.size() != mini(home, LOG_KEPT) or (raw.done > 0) != (home >= LAST_CRATE) or raw.done < 0:
		return false
	var before: int = raw.day
	for i: int in raw.log.size():
		var row: Variant = raw.log[i]
		if not _row_ok(row, home - raw.log.size() + i + 1, before + 1):
			return false
		before = row.day
		if row.no == LAST_CRATE and row.day != raw.done:
			return false
	if raw.done == 0:
		return true
	return raw.done > raw.day and raw.done <= before and (raw.log[0].no <= LAST_CRATE or raw.done < raw.log[0].day)


static func _row_ok(row: Variant, no: int, least: int) -> bool:
	if not row is Dictionary or row.size() != ROW_KEYS.size() or not row.has_all(ROW_KEYS) or not row.no is int or row.no != no:
		return false
	if not row.id is String or row.id == "" or row.id.length() > CoopSession.MAX_TEXT or not CollapseCase._day_ok(row.day, least):
		return false
	for key: String in ["guess", "u", "scale", "scale_u"]:
		if not row[key] is float or not is_finite(row[key]) or row[key] < 0.0 or row[key] > KG_MAX:
			return false
	return row.guess > 0.0 and row.scale > 0.0 and row.scale_u > 0.0


## "" or why the crate he has out can't be: OIRM must have what is in it.
static func trip_problem(data: Dictionary) -> String:
	var certainty: Variant = data.get("certainty_state", {})
	if not certainty is Dictionary or not certainty.has(KEY) or certainty[KEY].out == "":
		return ""
	var away: Variant = data.get("at_oirm", {})
	return "" if away is Dictionary and away.has(certainty[KEY].out) else "'certainty_state' has a crate out that is not at OIRM."
