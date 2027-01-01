extends RefCounted
## Slice 1161. The same walk as test_late_press_chapters.gd, for the longer story lines and the work at the pumps.

const Late := preload("res://tests/late_walk.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SKIP: int = MinigameScore.SKIPPED


static func _case(named: String) -> RefCounted:
	return load("res://tests/test_%s.gd" % named).new()


static func _rows(action: StringName, each: Array) -> Array:
	return each.map(func(one: Variant) -> Array: return [action, one if one is Array else [one]])


# --- Pucker Lake ----------------------------------------------------------------------

static func _to_the_job(farm: Node, case: RefCounted, named: String, job: String, value: String) -> void:
	match named:
		"pucker_q12":
			case._stand(farm, case._spot(job, value))
		"pucker_q34":
			case._stand(farm, case._spot(job))
		"pucker_q5":
			case._stand(farm, PuckerCase.sound_at() if job == "pour" else PuckerCase.ODILE_AT)
		"pucker_q6":
			case._stand(farm, case._place(job, value))
		_:
			case._farms._stand(farm, case.place(job))


## Each row: job, value, and what else the other player may have chosen on that page.
func _pucker(named: String, mark: String, rows: Array, before: Callable = Callable()) -> String:
	var case: RefCounted = _case(named)
	return (case if case.has_method("_with") else case._farms)._with(func() -> String:
		var farm: Node = case._at(mark)
		if before.is_valid():
			before.call(farm, case)
		var steps: Array = []
		for row: Variant in rows:
			if row is Callable:
				steps.append(row.bind(farm, case))
				continue
			var job: String = row[0]
			var value: String = row[1]
			steps.append(_to_the_job.bind(farm, case, named, job, value))
			var presses: Array = [["pucker_do", [job, value]]]
			for other: String in row.slice(2):
				presses.append(["pucker_do", [job, other]])
			steps.append(["pucker_do", [job, value], presses])
		return Late.play(farm, steps))


func test_pucker_up_and_ten_times_sourer() -> String:
	var fish := func(farm: Node, case: RefCounted) -> void:
		case._log_fish(farm, case._odd_fish())
		PuckerCase.landed(farm)
	return _pucker("pucker_q12", "none", [["meet", ""], fish, ["bottles", "3+7", "7+10"], ["lake_ph", _case("pucker_q12")._lake("3", "7"), "5.0"],
		["flow", "clean"], ["flow", "rust"], ["flow", "middling"], ["ph", "middling"], ["ph", "clean"], ["ph", "rust"], ["culprit", "rust:100", "clean:100", "rust:10"], ["pan", ""]])


func test_the_stone_that_quit_and_how_much_lake() -> String:
	var rows: Array = [["weigh", ""], func(_farm: Node, _case: RefCounted) -> void: GameClock.elapsed_days += 1.0,
		["weigh", ""], ["why", "coat", "scale"], ["drum", ""], ["wait", ""], ["weigh", ""], ["line", ""]]
	for square: String in PuckerCase.SQUARES:
		rows.append(["drop", square])
	return _pucker("pucker_q34", "q2", rows + [["volume", "339", "500"]])


func test_one_drop_at_a_time() -> String:
	var case: RefCounted = _case("pucker_q5")
	var kg: Array = case._kg_choices()
	var right: String = "%s:%.1f" % [kg[2], case._doubt_pct()]
	return _pucker("pucker_q5", "q4", [["titrate", case._stop(0), case._stop(3)], ["dose", right, kg[0] + ":7", kg[1] + ":7"], ["refuge", "drip"], ["guess", "half", "less"], ["pour", ""]])


func test_fan_nine() -> String:
	return _pucker("pucker_q6", "log", [["probe", "4"], ["probe", "9"], ["probe", "7"], ["door", "9"], ["fan", ""], ["gate", ""]])


func test_opening_day() -> String:
	return _pucker("pucker_q7", "q6", [["jar", "b", "a", "c"], ["pour_most", ""], ["retitrate", "1.1", "2.9"], ["top_up", "2.9", "2.6", "13.2"], ["stock", ""], ["open", ""]])


# --- Downstream, the river and the plant ----------------------------------------------

func test_downstream() -> String:
	var case: RefCounted = _case("downstream")
	return case._play(func(farm: Node, _guest: Node) -> String:
		case._begin(farm)
		RiverPump.wake(farm)
		case._to_rill(HOST)
		var then := func(what: Callable) -> Callable: return func() -> void:
			what.call(farm)
			farm.update_quests()
		var talk := func(beat: String) -> Array: return ["downstream_talk", [beat]]
		return Late.play(farm, [then.call(func(_f: Node) -> void: case._log_fish(farm, HOST)), talk.call("smell"), talk.call("panel"), talk.call("tap"), then.call(func(_f: Node) -> void: pass), talk.call("gauge"),
			then.call(case._pump_done), talk.call("pump_told"), then.call(case._meter_done), talk.call("meter_told"),
			then.call(func(_f: Node) -> void: farm.river_state.plant.panel.ok = true), talk.call("range_told"), then.call(case._plant_done), ["downstream_water", ["farm"]]]))


func test_the_river_pump() -> String:
	var case: RefCounted = _case("river_pump")
	return case._with_farm(func(farm: Node, walkers: Node) -> String:
		case._prime(farm)
		farm.owned_standards[WellRig.WD1_ID] = 1
		return Late.play(farm, [["river_power", [true]], ["river_speed", [15]], ["river_listen", []], ["river_test", ["before", SKIP]], ["river_test", ["after", SKIP]],
			["river_trim", ["after"]], ["river_test", ["after", SKIP]], func() -> void: case._meter(walkers), ["river_prove", [180.0]], ["river_set_meter", []], ["river_prove", [180.0]]]))


func test_the_water_plant() -> String:
	var case: RefCounted = _case("water_plant")
	return case._with_farm(func(farm: Node, walkers: Node) -> String:
		case._ready_pump(farm)
		case._prime(farm)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 7.0)
		var at := func(where: Vector2) -> Callable: return func() -> void: case._at(walkers, where)
		return Late.play(farm, [at.call(WaterPlant.FILTER_AT), ["plant_filter_check", []], ["plant_filter_service", []], ["plant_filter_check", []],
			at.call(WaterPlant.PANEL_AT), ["plant_set_range", [60]], ["plant_feed", [4]], ["plant_feed", [12]], ["plant_feed", [20]],
			at.call(WaterPlant.TANK_AT), ["plant_dip", []], ["plant_zero_level", []], ["plant_dip", []], at.call(WaterPlant.PANEL_AT), ["plant_balance", []]]))


# --- The paper line -------------------------------------------------------------------

## The other player's late signature is their own.
func test_the_transfer() -> String:
	var case: RefCounted = _case("form_t4")
	return case._with_farm(func(farm: Node) -> String:
		var to := func(stage: String) -> Callable: return func() -> String: return case.reach(farm, stage) if farm.transfer_stage == "" else _slept(farm, case, stage)
		return Late.play(farm, [to.call("draft"), ["transfer_sign", []], func() -> void: farm.transfer_sign(Late.GUEST), to.call("case"), ["transfer_read", ["ice"]], ["transfer_read", ["gallium"]],
			["transfer_call", ["in"], [["transfer_call", ["in"]], ["transfer_call", ["out"]]]], to.call("arrived"), ["transfer_kettle", []]], ["transfer_sign"]))


static func _slept(farm: Node, case: RefCounted, stage: String) -> String:
	for i: int in 6:
		if farm.transfer_stage != stage:
			case.sleep(farm)
	return "" if farm.transfer_stage == stage else "Never got to %s." % stage


func test_the_credential() -> String:
	var case: RefCounted = _case("form_c1")
	return case._run(func(farm: Node) -> String:
		var exam: String = case._exam(farm)
		return exam if exam != "" else Late.play(farm, [["credential_measure", [80]],
			["credential_submit", ["whole"], [["credential_submit", ["whole"]], ["credential_submit", ["small"]]]]]))


func test_certainty() -> String:
	var case: RefCounted = _case("certainty")
	return case._with_farm(func(farm: Node) -> String:
		case.reach(farm, "called")
		return Late.play(farm, _rows("certainty_step", ["hear", "subscribe"])))


func test_the_long_recalibration() -> String:
	var case: RefCounted = _case("long_recal")
	return case._with_farm(func(farm: Node) -> String:
		case.let_slide(farm)
		return Late.play(farm, [["recal_start", [[]]], ["recal_send", []]]))


func test_the_curio_bench() -> String:
	var case: RefCounted = _case("curio_case")
	return case._on_moon(func(farm: Node) -> String:
		var day: int = GameClock.get_day_index()
		var curio: String = CurioCase.curio_id(day, 0)
		var test: String = case._test_of(farm, curio)
		return Late.play(farm, [["take_hullabaloo_find", [CurioCase.find_id(0), day]], func() -> Array: return ["test_curio", [curio, "%s@%d" % [test, day], case._answer(farm, curio)]]]))


func test_the_line() -> String:
	var case: RefCounted = _case("spider_line")
	return case._with_farm(func(farm: Node) -> String:
		var why: String = case._clutch(farm)
		if why != "":
			return why
		case._grow(farm)
		why = case._measure_all(farm)
		if why != "":
			return why
		return Late.play(farm, [["line_measure", [SpiderLine.grown(farm.line_state, GameClock.elapsed_days)[0], 1]], func() -> Array: return ["line_plan", [] + case._best_pair(farm)]]))


func test_marmalade() -> String:
	var case: RefCounted = _case("marmalade_run")
	return case._first._with_farm(func(farm: Node, walkers: Node) -> String:
		var pad: Vector3 = case._sold(farm, walkers)
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		var rid: String = farm.ensure_player_rover(HOST)
		farm.owned_standards[WellRig.WD1_ID] = 1
		var at := func(action: StringName, more: Array = []) -> Callable: return func() -> Array: return [action, more + [farm.marmalade_state.round, farm.marmalade_state.valve]]
		return Late.play(farm, [["marmalade_next", []], func() -> void: farm.marmalade_secret.settle = 0, at.call("marmalade_valve", [8]), at.call("marmalade_listen"), at.call("marmalade_check"), at.call("marmalade_trim"),
			func() -> void: case._full(farm),
			func() -> Array:
				farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
				var barrel: Dictionary = farm.barrel_state
				return ["marmalade_seal", [1, barrel.reads, barrel.span, barrel.weight, barrel.pumping]],
			["marmalade_load", [1]],
			func() -> Array:
				walkers.stand(HOST, bay)
				farm.park_rover(rid, Transform3D(Basis.IDENTITY, bay))
				return ["marmalade_sell", [1, rid]]]))


# --- Played by request ----------------------------------------------------------------

func test_the_umbra_society() -> String:
	var case: RefCounted = _case("umbra_quests")
	var faults: Array[String] = []
	var why: String = case._net._play(func(farm: Node, guest: Node) -> String:
		for end: Node in [guest, case._net._host_end]:
			Late.shadow(end.commands, case._net._host_end.commands, faults)
		return case._story(farm, guest, true, true))
	return why if why != "" else "\n".join(faults)


func test_the_elevator() -> String:
	var faults: Array[String] = []
	Late.shadow(FarmCommands, FarmCommands, faults)
	var heard: Callable = FarmCommands.answered.get_connections()[-1].callable
	var why: String = _case("elevator_quests").test_both_quests_by_commands_on_a_new_farm()
	FarmCommands.answered.disconnect(heard)
	return why if why != "" else "\n".join(faults)
