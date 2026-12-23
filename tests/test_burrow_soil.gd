extends RefCounted
## Slice 511: Burrow End's probes and beds (BurrowSoil), their saves and the lamp quest after them.
## The co-op side is in test_burrow_coop.gd.

const CaseTest = preload("res://tests/test_burrow_case.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const CURLY: String = "curlyhair"
const VENT: String = "basalt_thermal_vent"
const HOUR: float = 1.0 / 24.0
## A right bed for each kind: depth, half liters, pipe.
const RIGHT: Dictionary = {
	"curlyhair": [30, 32, 24], "mexican_redknee": [30, 23, 25], "brazilian_black": [30, 28, 23],
	"terracotta_knee": [30, 13, 27], "cobalt_sentinel": [35, 32, 25], "basalt_thermal_vent": [40, 1, 34],
}


# --- Setup -------------------------------------------------------------------------

func _record(sure: bool = true) -> Dictionary:
	return { "low": 20.5, "high": 27.5, "hour": 15.2, "u": 0.1, "sure": sure }


func _bed(kind: String) -> Dictionary:
	return { "depth": RIGHT[kind][0], "water": RIGHT[kind][1], "pipe": RIGHT[kind][2] }


## A book at `stage` with what that stage needs: three sure records from "probes", six beds at "beds".
func _book(stage: String) -> Dictionary:
	var state: Dictionary = BurrowCase.clean()
	state.merge({ "stage": stage, "day": 0 if stage == "none" else 20, "hatched": [CURLY] }, true)
	if BurrowCase.ORDER.find(stage) >= BurrowCase.ORDER.find("probes"):
		state["records"] = { "5": _record(), "10": _record(), "20": _record() }
	if stage == "beds":
		for kind: String in BurrowSoil.KINDS:
			state["bays"][kind] = _bed(kind)
	return state


func _walkers_for(farm: GameStateScript) -> Node:
	var walkers: Node = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	return walkers


func _at(farm: GameStateScript, station: String) -> void:
	var at: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(BurrowEnd.CELLS[station])
	farm.walkers_node.in_area[HOST] = { "area": BurrowEnd.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0] }


## test_burrow_case's farm, its host standing in Burrow End at `station`, the book at `stage`.
func _house(stage: String, station: String, body: Callable) -> String:
	var waits: bool = GameClock.morning_waits
	GameClock.morning_waits = false
	var result: String = CaseTest.new()._with_farm(func(farm: GameStateScript) -> String:
		var walkers: Node = _walkers_for(farm)
		farm.burrow_end_state = _book(stage)
		_at(farm, station)
		var out: Variant = body.call(farm)
		walkers.free()
		return out if out is String else "The test stopped early.")
	GameClock.morning_waits = waits
	return result


func _said(answer: Dictionary, ok: bool, text: String) -> bool:
	return answer.get("ok") == ok and answer.get("line") == text


# --- The sums ------------------------------------------------------------------------

func test_the_wave_and_the_damp_card() -> String:
	# Depth in cm, swing in °C, hours late.
	for row: Array in [[5, 5.25, 1.6], [10, 3.45, 3.2], [20, 1.49, 6.4], [30, 0.64, 9.6], [40, 0.28, 12.85]]:
		var swing: float = BurrowCase.swing_at(row[0])
		var late: float = BurrowCase.hours_late(row[0])
		if absf(swing - row[1]) > 0.006 or absf(late - row[2]) > 0.051:
			return "At %d cm: a swing of %s, %s h late." % [row[0], swing, late]
	var card: Array = BurrowSoil.CARD_CM.map(func(depth: int) -> String: return "%.1f" % BurrowSoil.points_at(depth))
	if card != ["1.4", "2.0", "3.0", "4.5", "6.7"]:
		return "The damp card reads %s." % [card]
	if not is_equal_approx(BurrowSoil.humidity_at(60.0, 0.0), 20.0) or not is_equal_approx(BurrowSoil.humidity_at(55.0, 16.0), 100.0):
		return "Dry soil is 20 % and nothing is wetter than 100 %."
	return ""


## The slice's own sums, written out here to check the script's. Pipe exactly right.
func _own_right(row: Dictionary, depth: int, water: int) -> bool:
	var fade: float = 100.0 * sqrt(5.0e-7 * 88775.0 / PI)
	var swing: float = 8.0 * exp(-depth / fade)
	var wet: float = minf(100.0, 20.0 + 10.0 * water * 0.5 * exp(-(60 - depth) / 25.0))
	return swing + 0.1 <= float(row["temp_tolerance_c"]) \
		and absf(wet - float(row["ideal_humidity_pct"])) + 1.0 <= float(row["humidity_tolerance_pct"])


func test_the_right_beds_are_as_many_as_the_sums_say() -> String:
	var counts: Dictionary = {
		"curlyhair": 62, "mexican_redknee": 85, "brazilian_black": 51,
		"terracotta_knee": 57, "cobalt_sentinel": 23, "basalt_thermal_vent": 1,
	}
	for kind: String in BurrowSoil.KINDS:
		var row: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, StringName(kind))
		var found: int = 0
		for depth: int in range(5, 56, 5):
			for water: int in 33:
				var mine: bool = _own_right(row, depth, water)
				if mine != (BurrowSoil.miss(kind, depth, water, int(row["ideal_temp_c"])) == ""):
					return "%s at %d cm with %d half liters: the sums say %s." % [kind, depth, water, mine]
				found += int(mine)
		if found != counts[kind]:
			return "%s has %d right beds, not %d." % [kind, found, counts[kind]]
	return ""


func test_every_kind_has_a_right_bed_and_wrong_ones() -> String:
	for kind: String in BurrowSoil.KINDS:
		var depth: int = RIGHT[kind][0]
		var water: int = RIGHT[kind][1]
		var pipe: int = RIGHT[kind][2]
		var got: Array = [BurrowSoil.miss(kind, depth, water, pipe), BurrowSoil.miss(kind, 5, water, pipe),
			BurrowSoil.miss(kind, depth, water, 18), BurrowSoil.miss(kind, 55, water, pipe)]
		if got != ["", "shallow", "pipe", "damp"]:
			return "%s: right, shallow, wrong pipe and too deep gave %s." % [kind, got]
	# Vent: one bed only. Then each hint, and two beds that only the doubt of the probe refuses or passes.
	var right: Array = []
	for depth: int in range(5, 56, 5):
		for water: int in 33:
			for pipe: int in range(18, 39):
				if BurrowSoil.miss(VENT, depth, water, pipe) == "":
					right.append([depth, water, pipe])
	if right != [[40, 1, 34]]:
		return "The Vent's only bed is 40 cm, 0.5 L, 34 °C, got %s." % [right]
	for row: Array in [[VENT, 35, 1, 34, "shallow"], [VENT, 45, 1, 34, "damp"], ["terracotta_knee", 10, 23, 27, "shallow"],
			["mexican_redknee", 55, 23, 28, "pipe"], ["mexican_redknee", 5, 23, 27, "shallow"],
			[CURLY, 30, 0, 24, "dry"], ["brazilian_black", 25, 32, 25, "shallow"]]:
		var why: String = BurrowSoil.miss(row[0], row[1], row[2], row[3])
		if why != row[4]:
			return "%s: expected '%s', got '%s'." % [row.slice(0, 4), row[4], why]
	return "" if BurrowSoil.miss("brazilian_black", 25, 32, 25, 0.0) == "" else "That bed is wrong only by the probe's doubt."


func test_the_farm_thermometer_could_never_show_a_vent_bed() -> String:
	for depth: int in range(5, 56, 5):
		for water: int in 33:
			for pipe: int in range(18, 39):
				if BurrowSoil.miss(VENT, depth, water, pipe, 0.5) == "":
					return "With 0.5 °C of doubt no Vent bed fits, but %d cm, %d, %d does." % [depth, water, pipe]
	return ""


# --- The probes ----------------------------------------------------------------------

func test_a_lead_is_read_after_a_whole_day() -> String:
	return _house("met", "bench", func(farm: GameStateScript) -> String:
		var start: float = GameClock.elapsed_days
		if not _said(farm.burrow_probe("bury", 0, 10, 0), true, BurrowCase.line("probe/in") % 10) \
				or farm.burrow_end_state["probes"][0] != { "depth": 10, "from": start }:
			return "The lead should be in at 10 cm: %s." % farm.burrow_end_state
		GameClock.elapsed_days = start + 0.99
		var before: Dictionary = farm.burrow_end_state.duplicate(true)
		var early: Dictionary = farm.burrow_probe("read", 0, 0, 0)
		if not _said(early, false, BurrowCase.line("probe/wait") % 1) or farm.burrow_end_state != before \
				or GameClock.elapsed_days != start + 0.99:
			return "Too early is free and says the time left: %s." % early
		GameClock.elapsed_days = start + 1.0
		var read: Dictionary = farm.burrow_probe("read", 0, 0, 0)
		var row: Dictionary = farm.burrow_end_state["records"].get("10", {})
		if not read["ok"] or row.is_empty() or not farm.burrow_end_state["probes"][0].is_empty() or GameClock.elapsed_days != start + 1.0:
			return "A day gives the record, frees the lead and moves no clock: %s, %s." % [read, farm.burrow_end_state]
		if row["u"] != 0.1 or not row["sure"] or absf((row["low"] + row["high"]) / 2.0 - 24.0) > 0.101 \
				or absf(row["high"] - row["low"] - 6.9) > 0.11 or absf(row["hour"] - 15.2) > 0.001:
			return "The record at 10 cm is wrong: %s." % row
		if read["line"] != BurrowCase.line("probe/record") % [10, "%.1f" % row["low"], "%.1f" % row["high"], "15:12"]:
			return "The record is said wrong: %s." % read["line"]
		return "")


func test_moving_a_lead_starts_its_day_again() -> String:
	return _house("met", "bench", func(farm: GameStateScript) -> String:
		farm.burrow_probe("bury", 0, 20, 0)
		GameClock.elapsed_days += 0.6
		if not _said(farm.burrow_probe("bury", 0, 30, 20), true, BurrowCase.line("probe/moved") % 30) \
				or farm.burrow_end_state["probes"][0]["from"] != GameClock.elapsed_days:
			return "A moved lead starts now: %s." % farm.burrow_end_state["probes"]
		GameClock.elapsed_days += 0.6
		if farm.burrow_probe("read", 0, 0, 0)["ok"]:
			return "0.6 days after the move is too early."
		var before: Dictionary = farm.burrow_end_state.duplicate(true)
		for row: Array in [["bury", 0, 30, "probe/same", 30], ["bury", 1, 30, "probe/taken", 0], ["read", 1, 0, "probe/empty", 0],
				["bury", 1, 7, "probe/bad", 0], ["bury", 1, 0, "probe/bad", 0], ["bury", 1, 60, "probe/bad", 0],
				["bury", 3, 10, "probe/bad", 0], ["bury", -1, 10, "probe/bad", 0], ["peek", 1, 10, "bad_job", 0],
				# Not where the player saw it: said before "same" and "taken".
				["bury", 0, 40, "probe/changed", 0], ["bury", 0, 40, "probe/changed", 20], ["bury", 0, 30, "probe/changed", 0],
				["bury", 1, 40, "probe/changed", 30], ["bury", 1, 30, "probe/changed", 20],
				["bury", 0, 40, "probe/bad", -30], ["bury", 0, 40, "probe/bad", 31], ["bury", 0, 40, "probe/bad", 1 << 62]]:
			var answer: Dictionary = farm.burrow_probe(row[0], row[1], row[2], row[4])
			if not _said(answer, false, BurrowCase.line(row[3])) or farm.burrow_end_state != before:
				return "%s should be refused free: %s." % [row, answer]
		GameClock.elapsed_days += 0.5
		return "" if farm.burrow_probe("read", 0, 0, 0)["ok"] else "A day after the move it can be read.")


func test_each_lead_is_off_by_its_own_fixed_amount() -> String:
	return _house("met", "bench", func(farm: GameStateScript) -> String:
		for lead: int in 3:
			var most: float = 0.1 if lead < 2 else Pairing.uncertainty(farm, Pairing.TEMPERATURE)
			var offs: Array[float] = []
			for depth: int in [5, 20, 40]:
				var row: Dictionary = BurrowSoil.record_of(farm, lead, depth)
				offs.append(snappedf((row["low"] + row["high"]) / 2.0 - 24.0, 0.01))
			if offs[0] != offs[1] or offs[0] != offs[2] or absf(offs[0]) > most + 0.051:
				return "Lead %d is off by %s, within %s." % [lead, offs, most]
		farm.burrow_probe("bury", 2, 5, 0)
		var keys: Array = farm.burrow_end_state["probes"][2].keys()
		return "" if keys == ["depth", "from"] else "The book holds no offset: %s." % [keys])


func test_an_overdue_thermometer_only_spoils_its_own_lead() -> String:
	return _house("met", "bench", func(farm: GameStateScript) -> String:
		farm.get_sensor(GameState.THERMOMETER_ID).cal_due_day = 1
		for row: Array in [[0, 10], [1, 20], [2, 5]]:
			farm.burrow_probe("bury", row[0], row[1], 0)
		GameClock.elapsed_days += 1.0
		farm.burrow_probe("read", 0, 0, 0)
		farm.burrow_probe("read", 1, 0, 0)
		var unfit: Dictionary = farm.burrow_probe("read", 2, 0, 0)
		var records: Dictionary = farm.burrow_end_state["records"]
		if not _said(unfit, true, BurrowCase.line("probe/unfit") % 5) or records["5"]["sure"] or not records["10"]["sure"] \
				or not records["20"]["sure"] or farm.burrow_end_stage != "met":
			return "Only lead 3 can't tell: %s, %s." % [unfit, records]
		farm.burrow_probe("bury", 0, 5, 0)
		GameClock.elapsed_days += 1.0
		var third: Dictionary = farm.burrow_probe("read", 0, 0, 0)
		if farm.burrow_end_stage != "probes" or not records["5"]["sure"] or not str(third["line"]).ends_with(BurrowCase.line("probe/ready")) \
				or farm.burrow_end_state["day"] != GameClock.get_day_index():
			return "Taddy's leads alone open the beds: %s, %s." % [third, farm.burrow_end_state]
		farm.burrow_probe("bury", 2, 10, 0)
		GameClock.elapsed_days += 1.0
		var kept: Dictionary = farm.burrow_probe("read", 2, 0, 0)
		if not _said(kept, true, BurrowCase.line("probe/kept") % 10) or not records["10"]["sure"]:
			return "A sure record is not replaced by an unsure one: %s, %s." % [kept, records["10"]]
		farm.last_cal_records.erase(GameState.THERMOMETER_ID)
		var blind: Dictionary = BurrowSoil.record_of(farm, 2, 5)
		return "" if blind["u"] == 5.0 and not blind["sure"] else "With no record of it, the lead can't tell: %s." % blind)


# --- Who may -------------------------------------------------------------------------

func test_refusals_are_free() -> String:
	return _house("open", "bench", func(farm: GameStateScript) -> String:
		var start: float = GameClock.elapsed_days
		if not _said(farm.burrow_probe("bury", 0, 10, 0), false, BurrowCase.line("not_yet")):
			return "No probes before the first visit."
		farm.burrow_end_state = _book("met")
		_at(farm, "bays")
		if not _said(farm.burrow_bed(CURLY, 30, 32, 24), false, BurrowCase.line("bed/before")):
			return "No beds before three records."
		if not _said(farm.burrow_probe("bury", 0, 10, 0), false, BurrowCase.line("too_far_bench")):
			return "The probes are at the bench."
		farm.burrow_end_state = _book("probes")
		_at(farm, "bench")
		if not _said(farm.burrow_bed(CURLY, 30, 32, 24), false, BurrowCase.line("too_far_bays")):
			return "The beds are at the bays."
		_at(farm, "bays")
		for bed: Array in [["rime_carapace_spinner", 30, 32, 24], [CURLY, 12, 32, 24], [CURLY, 0, 32, 24], [CURLY, 60, 32, 24],
				[CURLY, 30, -1, 24], [CURLY, 30, 33, 24], [CURLY, 30, 32, 17], [CURLY, 30, 32, 39]]:
			if not _said(farm.burrow_bed(bed[0], bed[1], bed[2], bed[3]), false, BurrowCase.line("bed/bad")):
				return "%s is no bed." % [bed]
		FarmCommands.guest = true
		var guests: Dictionary = farm.burrow_bed(CURLY, 30, 32, 24)
		FarmCommands.guest = false
		if not _said(guests, false, BurrowCase.line("not_host")):
			return "A guest's own farm digs nothing: %s." % guests
		farm.walkers_node.in_area.erase(HOST)
		if not _said(farm.burrow_bed(CURLY, 30, 32, 24), false, BurrowCase.line("not_inside")):
			return "Nobody digs from outside."
		return "" if farm.burrow_end_state == _book("probes") and GameClock.elapsed_days == start else "A refusal changed something.")


# --- The beds ------------------------------------------------------------------------

func test_a_wrong_bed_costs_one_hour_once() -> String:
	return _house("probes", "bays", func(farm: GameStateScript) -> String:
		var told: Array[int] = []
		farm.burrow_end_changed.connect(func() -> void: told.append(1))
		var start: float = GameClock.elapsed_days
		var wrong: Dictionary = farm.burrow_bed(CURLY, 5, 0, 24)
		var later: float = GameClock.elapsed_days
		if not _said(wrong, false, BurrowCase.line("bed/shallow")) or wrong.get("sound") != "bad" or absf(later - start - HOUR) > 1e-9 \
				or farm.burrow_end_state["bays"] != { CURLY: { "depth": 5, "water": 0, "pipe": 24 } } or told.size() != 1:
			return "A wrong bed stays, costs an hour and says why: %s, %s h." % [wrong, (later - start) * 24.0]
		if not _said(farm.burrow_bed(CURLY, 5, 0, 24), false, BurrowCase.line("bed/same")) or GameClock.elapsed_days != later or told.size() != 1:
			return "The same bed again is free."
		var right: Dictionary = farm.burrow_bed(CURLY, 30, 32, 24)
		if not _said(right, true, BurrowCase.line("bed/right")) or right.get("sound") != "good" or GameClock.elapsed_days != later:
			return "A right bed is free: %s." % right
		if not _said(farm.burrow_bed(CURLY, 30, 30, 24), false, BurrowCase.line("bed/done")) or farm.burrow_end_state["bays"][CURLY] != _bed(CURLY):
			return "A right bed is left alone."
		return "")


func test_a_full_evening_refuses_right_and_wrong_alike() -> String:
	return _house("probes", "bays", func(farm: GameStateScript) -> String:
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(21, 5.5)
		var at: float = GameClock.elapsed_days
		for bed: Array in [[5, 0, 25], [30, 23, 25]]:
			var answer: Dictionary = farm.burrow_bed("mexican_redknee", bed[0], bed[1], bed[2])
			if not _said(answer, false, GameState.NO_TIME_TONIGHT):
				return "At 05:30 %s should be refused: %s." % [bed, answer]
			if farm.burrow_end_state != _book("probes") or GameClock.elapsed_days != at:
				return "The refusal of %s changed the bays, the stage or the clock: %s." % [bed, farm.burrow_end_state]
		return "")


func test_six_right_beds_finish_the_job() -> String:
	return _house("probes", "bays", func(farm: GameStateScript) -> String:
		if not _said(farm.burrow_bed(VENT, 35, 1, 34), false, BurrowCase.line("bed/shallow")) \
				or not _said(farm.burrow_bed(VENT, 45, 1, 34), false, BurrowCase.line("bed/damp")):
			return "The Vent bed at 35 cm is too shallow and at 45 cm too damp."
		var start: float = GameClock.elapsed_days
		for kind: String in BurrowSoil.KINDS:
			var last: bool = kind == BurrowSoil.KINDS.back()
			var answer: Dictionary = farm.burrow_bed(kind, RIGHT[kind][0], RIGHT[kind][1], RIGHT[kind][2])
			if not _said(answer, true, BurrowCase.line("bed/all" if last else "bed/right")):
				return "%s: %s." % [kind, answer]
			if farm.burrow_end_stage != ("beds" if last else "probes"):
				return "After %s the stage is %s." % [kind, farm.burrow_end_stage]
		if farm.burrow_end_state["day"] != GameClock.get_day_index() or GameClock.elapsed_days != start:
			return "Right beds cost nothing: %s." % farm.burrow_end_state
		return "")


# --- Saves ---------------------------------------------------------------------------

## The four keys slices 507 and 510 saved.
func test_a_book_from_before_the_probes_loads_and_plays_on() -> String:
	return _house("met", "bench", func(farm: GameStateScript) -> String:
		var save: Dictionary = farm.farm_to_dict()
		for stage: String in ["letter", "open", "met"]:
			var old: Dictionary = { "stage": stage, "day": 20, "hatched": [CURLY], "sold": 2 }
			save["burrow_end_state"] = old
			var other: GameStateScript = CaseTest.new()._farm()
			var walkers: Node = _walkers_for(other)
			var problem: String = other.farm_from_dict(save)
			var wanted: Dictionary = BurrowCase.clean()
			wanted.merge(old, true)
			if problem == "" and other.burrow_end_state != wanted:
				problem = "An old book at '%s' is filled: %s." % [stage, other.burrow_end_state]
			if problem == "":
				other.update_quests_on_load()
				_at(other, "bench")
				var buried: bool = other.burrow_probe("bury", 0, 10, 0)["ok"]
				if buried != (stage == "met"):
					problem = "From '%s', burying gave %s." % [stage, buried]
			walkers.free()
			other.free()
			if problem != "":
				return problem
		return "")


func test_the_probes_and_beds_round_trip() -> String:
	return _house("beds", "bench", func(farm: GameStateScript) -> String:
		farm.burrow_end_state["probes"] = [{ "depth": 15, "from": GameClock.elapsed_days - 0.25 }, {},
			{ "depth": 55, "from": GameClock.elapsed_days }]
		var state: Dictionary = farm.burrow_end_state.duplicate(true)
		var save: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = CaseTest.new()._farm()
		var problem: String = other.farm_from_dict(save)
		if problem == "":
			other.update_quests_on_load()
			if other.burrow_end_state != state:
				problem = "The book did not come back whole: %s." % other.burrow_end_state
		# A lead left by a changed clock starts its day now.
		save["burrow_end_state"]["probes"][0]["from"] = GameClock.elapsed_days + 5.0
		if problem == "":
			problem = other.farm_from_dict(save)
		if problem == "":
			other.update_quests_on_load()
			if other.burrow_end_state["probes"][0]["from"] != GameClock.elapsed_days:
				problem = "A lead from the future was not set to now: %s." % other.burrow_end_state["probes"]
		other.free()
		return problem)


## `book` with one field replaced.
func _with(book: Dictionary, field: String, value: Variant) -> Dictionary:
	var out: Dictionary = book.duplicate(true)
	out[field] = value
	return out


func _bad_books() -> Array:
	var bads: Array = []
	# The order of things: one book for each rule.
	bads.append(_with(_book("open"), "probes", [{ "depth": 10, "from": 1.0 }, {}, {}]))
	bads.append(_with(_book("open"), "records", { "10": _record() }))
	bads.append(_with(_book("met"), "bays", { CURLY: _bed(CURLY) }))
	bads.append(_with(_book("probes"), "records", { "5": _record(), "10": _record() }))
	bads.append(_with(_book("probes"), "records", { "5": _record(), "10": _record(), "20": _record(false) }))
	var five: Dictionary = _book("beds")
	five["bays"].erase(VENT)
	bads.append(five)
	var lead: Dictionary = { "depth": 10, "from": 1.0 }
	for probes: Variant in ["leads", [{}, {}], [{}, {}, {}, {}], [[], {}, {}], [{ "depth": 10 }, {}, {}],
			[_with(lead, "depth", 12), {}, {}], [_with(lead, "depth", 10.0), {}, {}], [_with(lead, "from", INF), {}, {}],
			[_with(lead, "from", 1), {}, {}], [_with(lead, "off", 0.1), {}, {}], [lead, lead.duplicate(), {}]]:
		bads.append(_with(_book("met"), "probes", probes))
	var short: Dictionary = _record()
	short.erase("u")
	for records: Variant in [[], { "7": _record() }, { "010": _record() }, { 10: _record() }, { "10": short },
			{ "10": _with(_record(), "off", 0.1) }, { "10": _with(_record(), "low", 30.0) }, { "10": _with(_record(), "low", NAN) },
			{ "10": _with(_record(), "low", 20) },
			{ "10": _with(_record(), "low", -1e300) }, { "10": _with(_record(), "high", 1e300) },
			{ "10": _with(_record(), "low", -100.1) }, { "10": _with(_record(), "high", 100.1) }, { "10": _with(_record(), "hour", 25.0) }, { "10": _with(_record(), "u", 6.0) },
			{ "10": _with(_record(), "u", -0.1) }, { "10": _with(_record(), "sure", 1) }]:
		bads.append(_with(_book("met"), "records", records))
	var bed: Dictionary = _bed(CURLY)
	for bays: Variant in [[], { "house_cat": bed }, { CURLY: {} }, { CURLY: _with(bed, "depth", 60) },
			{ CURLY: _with(bed, "water", 33) }, { CURLY: _with(bed, "water", -1) }, { CURLY: _with(bed, "pipe", 17) },
			{ CURLY: _with(bed, "pipe", 39) }, { CURLY: _with(bed, "pipe", 24.0) }, { CURLY: _with(bed, "off", 1) }]:
		bads.append(_with(_book("probes"), "bays", bays))
	bads.append({ "stage": "met", "day": 20, "hatched": [CURLY], "sold": 0, "probes": [{}, {}, {}] })
	bads.append({ "stage": "probes", "day": 20, "hatched": [CURLY], "sold": 0 })
	bads.append(_with(_book("met"), "offsets", []))
	return bads


func test_a_bad_book_of_probes_or_beds_is_refused() -> String:
	return _house("probes", "bench", func(farm: GameStateScript) -> String:
		var save: Dictionary = farm.farm_to_dict()
		for stage: String in ["met", "probes", "beds"]:
			if BurrowCase.problem(_book(stage)) != "":
				return "A good book at '%s' must load: %s" % [stage, BurrowCase.problem(_book(stage))]
		for bad: Dictionary in _bad_books():
			save["burrow_end_state"] = bad
			if BurrowCase.problem(bad) == "" or farm.farm_from_dict(save) == "":
				return "This book was let in: %s." % bad
		return "" if farm.burrow_end_state == _book("probes") else "A refused book changed the farm.")


func test_damaged_data_changes_no_verdict() -> String:
	var books: Array = _bad_books()
	for stage: String in BurrowCase.ORDER:
		books.append(_book(stage))
	var verdicts: Array = books.map(func(book: Dictionary) -> String: return BurrowCase.problem(book))
	var species: Dictionary = DataManager._records[GameState.SPECIES_TABLE]
	var words: Variant = DataManager._raw[BurrowCase.TABLE]
	var broken: Dictionary = species.duplicate(true)
	for section: Variant in broken:
		for id: Variant in broken[section]:
			for key: String in ["ideal_temp_c", "temp_tolerance_c", "ideal_humidity_pct", "humidity_tolerance_pct"]:
				(broken[section][id] as Dictionary).erase(key)
	DataManager._records[GameState.SPECIES_TABLE] = broken
	DataManager._raw[BurrowCase.TABLE] = {}
	var after: Array = books.map(func(book: Dictionary) -> String: return BurrowCase.problem(book))
	DataManager._records[GameState.SPECIES_TABLE] = species
	DataManager._raw[BurrowCase.TABLE] = words
	return "" if after == verdicts else "Damaged data changed a verdict."


# --- The quest -----------------------------------------------------------------------

func test_the_lamp_quest_is_paid_once_long_after_met() -> String:
	return _house("beds", "bays", func(farm: GameStateScript) -> String:
		var xp: int = farm.lab_xp
		farm.update_quests()
		farm.claim_quests()
		farm.update_quests()
		farm.claim_quests()
		var points: int = int((farm.quest_points.get(HOST, {}) as Dictionary).get(BurrowCase.QUEST, 0))
		if not farm.quest_state.has(BurrowCase.QUEST) or farm.quest_state[BurrowCase.QUEST]["done"] < 0 \
				or farm.lab_xp != xp + 40 or points != 1:
			return "At 'beds' the lamp pays 40 lab XP and 1 QP once: %d XP, %d QP." % [farm.lab_xp - xp, points]
		return "")
