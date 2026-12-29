extends RefCounted
## Slice 394. Borrow First Barrel's isolated farm and restore the shared clock
## and autoloads after every job that takes game time.

const First: GDScript = preload("res://tests/test_barrel_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
var _first: First = First.new()


func _sold(farm: Node, walkers: Node) -> Vector3:
	_first._up(farm, walkers, 4)
	_first._trim(farm)
	farm.barrel_pump(true)
	BarrelCase.fill(farm, 1.0)
	farm.barrel_sell()
	var site: Array = farm.well_state.site
	return Vector3(site[0], 0, site[1])


func _full(farm: Node) -> void:
	_first._trim(farm)
	farm.barrel_pump(true)
	BarrelCase.fill(farm, 1.0)


func test_a_guest_tractor_does_not_copy_the_hosts_loaded_drum() -> String:
	var host := RoverController.new()
	var visual := Node3D.new()
	visual.name = "VisualRoot"
	host.add_child(visual)
	visual.add_child(BarrelSite.make_drum())
	var peer := RoverController.spawn_peer_from(host, "rover_2")
	var correct := visual.has_node("MarmaladeDrum") and not peer.has_node("VisualRoot/MarmaladeDrum")
	peer.free()
	host.free()
	return "" if correct else "Only the tractor carrying the drum should show it."


func test_worse_grade_at_both_inclusive_boundaries_and_pay_by_true_kg() -> String:
	for row: Array in [[400, 404, 0.05, "A", 200], [400, 384, 0, "B", 140], [400, 400, 0.3, "B", 140],
			[400, 400, 0.301, "C", 80], [384, 400, 0, "C", 77], [384, 400, 0.4, "C", 77]]:
		var sheet: Dictionary = MarmaladeRun.sheet_for(row[0], row[1], row[2])
		if sheet.grade != row[3] or sheet.paid != row[4]:
			return "Wrong grade or price for %s: %s" % [row, sheet]
	return ""


func test_old_save_mid_first_barrel_and_host_only_salt() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var old: Dictionary = farm.farm_to_dict()
		old.erase("marmalade_state")
		old.erase("marmalade_secret")
		if farm.farm_from_dict(old) != "" or farm.marmalade_next().ok:
			return "A farm without a well must load and refuse another barrel."
		_first._up(farm, walkers, 4)
		_first._trim(farm)
		farm.barrel_pump(true)
		farm.barrel_wait()
		old = farm.farm_to_dict()
		old.erase("marmalade_state")
		old.erase("marmalade_secret")
		BarrelCase.fill(farm, 1.0)
		if farm.farm_from_dict(old) != "" or not farm.barrel_state.pumping or farm.barrel_secret != old.barrel_secret or farm.marmalade_next().ok:
			return "An older save must continue its first fill."
		BarrelCase.fill(farm, 1.0)
		if not farm.barrel_sell().ok:
			return "Roz should still buy the first tank."
		var sold: Dictionary = farm.farm_to_dict()
		var draws: Array = []
		for salt: int in [12, 12, 13, 14, 15]:
			var dice := RandomNumberGenerator.new()
			dice.seed = salt
			if farm.farm_from_dict(sold) != "" or not MarmaladeRun.next(farm, HOST, dice).ok:
				return "Could not start a repeat barrel."
			draws.append([farm.marmalade_secret, farm.barrel_secret])
			if farm.barrel_stage != "sold" or farm.barrel_state.span != -4 or absi(farm.barrel_secret.error - 4) < 2 \
					or farm.marmalade_state.valve != 10 or farm.marmalade_state.ref != -1.0 or farm.barrel_state.reads != 0.0:
				return "Lost quest progress, settings or spring shift."
		if draws[0] != draws[1] or draws.count(draws[0]) == draws.size():
			return "The host's die should affect the draw at the same world seed."
		return ""
	)


func test_true_pressure_old_valve_partial_cutout_and_proportional_drain() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_sold(farm, walkers)
		farm.marmalade_next()
		_first._trim(farm)
		var state: Dictionary = farm.marmalade_state
		farm.marmalade_secret.settle = 0
		farm.marmalade_secret.knock = 12
		farm.marmalade_valve(6)
		if state.dial != 120.0 or farm.marmalade_listen().line != WellRig.line("listen_low"):
			return "A green dial must not give a low line a steady hum."
		if farm.marmalade_valve(8, 1, 5).ok or farm.marmalade_trim().ok:
			return "Stale valve or unchecked trim accepted."
		farm.barrel_pump(true)
		farm.barrel_wait()
		farm.marmalade_valve(8, 1, 6)
		farm.barrel_wait()
		farm.barrel_pump(false)
		farm.barrel_drain()
		if not is_equal_approx(farm.marmalade_secret.cloudy, 30.0) or not is_equal_approx(farm.barrel_secret.kg, 60.0):
			return "The old valve's 40 cloudy kg should drain in proportion."
		farm.barrel_pump(true)
		BarrelCase.fill(farm, 8.0 / GameClock.HOURS_PER_DAY)
		farm.marmalade_valve(0)
		BarrelCase.fill(farm, 1.0)
		if not is_equal_approx(farm.marmalade_secret.cloudy, 50.0) or farm.barrel_sell().ok or farm.marmalade_seal(1, 398.0).ok:
			return "Only 20 more cloudy kg fit. Roz and stale seals must be refused."
		if not farm.marmalade_seal().ok or not is_equal_approx(farm.marmalade_secret.drum_cloudy, 0.125):
			return "The sealed fraction should be 50/400."
		for job: Dictionary in [farm.barrel_pump(true), farm.barrel_weight(true), farm.barrel_drain(), farm.barrel_span(0),
				farm.marmalade_next(), farm.marmalade_listen(), farm.marmalade_seal(), farm.marmalade_valve(8)]:
			if job.ok:
				return "The drum must lock the tank and well."
		return ""
	)


func test_round_trip_bad_saves_and_carrier_removed() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var pad: Vector3 = _sold(farm, walkers)
		farm.marmalade_next()
		_first._trim(farm)
		farm.barrel_pump(true)
		BarrelCase.fill(farm, 0.012345)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		BarrelCase.fill(farm, 1.0)
		if farm.farm_from_dict(saved) != "" or farm.marmalade_secret != saved.marmalade_secret or farm.barrel_secret != saved.barrel_secret:
			return "A save must keep the exact fill and draw."
		BarrelCase.fill(farm, 1.0)
		farm.marmalade_seal()
		var rid: String = farm.ensure_player_rover(HOST)
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad + Vector3.RIGHT * 10.0))
		if farm.marmalade_load().ok:
			return "A distant tractor took the drum."
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
		if not farm.marmalade_load().ok or farm.marmalade_sell().ok:
			return "Only load at the pad."
		saved = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var missing: Dictionary = saved.duplicate(true)
		missing.erase("marmalade_secret")
		if farm.farm_from_dict(missing) == "" or farm.marmalade_state.drum_at != rid:
			return "A host save with missing contents must fail without changing the drum."
		for change: Dictionary in [{"phase": "fill"}, {"valve": 1001}, {"valve": -1}, {"stamp": -1.0}, {"round": 0}, {"drum_at": ""}, {"sheet": {"paid": 42}}]:
			if farm.farm_dict_problem(saved.merged({"marmalade_state": saved.marmalade_state.merged(change, true)}, true)) == "":
				return "Accepted bad state %s." % [change]
		for change: Dictionary in [{"junk": 1}, {"settle": 1001}, {"knock": 1001}, {"drum_kg": 0.0}, {"drum_kg": 32.0}, {"drum_kg": 350.0}, {"drum_cloudy": 1.01}, {"cloudy": 3.0}]:
			if farm.farm_dict_problem(saved.merged({"marmalade_secret": saved.marmalade_secret.merged(change, true)}, true)) == "":
				return "Accepted bad secret %s." % [change]
		farm._drop_farm_rover(rid)
		if farm.marmalade_state.drum_at != "pad" or farm.marmalade_secret != saved.marmalade_secret:
			return "The removed tractor lost its load."
		if farm.farm_from_dict(saved) != "" or farm.marmalade_state.drum_at != rid:
			return "The loaded tractor should still have the drum."
		farm.rover_zone = farm.TUNNELS_ZONE
		farm.rover_lent = true
		if farm.marmalade_state.drum_at != "pad":
			return "A tractor took the drum underground."
		saved.marmalade_state.drum_at = "rover_gone"
		if farm.farm_from_dict(saved) != "" or farm.marmalade_state.drum_at != "pad":
			return "A missing tractor should return its load."
		return ""
	)


func test_sale_once_then_two_days_from_sealing() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var pad: Vector3 = _sold(farm, walkers)
		farm.marmalade_next()
		farm.marmalade_secret.settle = 0
		farm.marmalade_valve(8)
		_full(farm)
		var rid: String = farm.ensure_player_rover(HOST)
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
		farm.marmalade_seal()
		farm.marmalade_load()
		var day: int = GameClock.get_day_index()
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		walkers.stand(HOST, bay)
		if farm.marmalade_sell().ok:
			return "The tractor is still at the well."
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, bay))
		walkers.out.erase(HOST)
		var credits: int = farm.credits
		if farm.marmalade_sell(2, rid).ok:
			return "A stale sale went through."
		var sale: Dictionary = farm.marmalade_sell(1, rid)
		if not sale.ok or not sale.line.contains("Grade A") or not sale.line.contains(MarmaladeRun.limits()) \
				or farm.credits != credits + 200 or farm.marmalade_sell().ok or farm.marmalade_secret.has("drum_kg"):
			return "Bram should pay once and explain both thresholds: %s" % [sale]
		if farm.farm_from_dict(farm.farm_to_dict()) != "" or farm.marmalade_state.sheet != sale.view.sheet:
			return "Lost the last sheet."
		walkers.stand(HOST, pad)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day + 1, 8.0)
		if farm.marmalade_next().ok:
			return "The well should still be resting."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day + 2, 8.0)
		if not farm.marmalade_next().ok or farm.marmalade_state.round != 2 or farm.marmalade_state.valve != 8 \
				or farm.marmalade_state.sheet != sale.view.sheet:
			return "The next barrel should keep the valve and last sheet."
		return ""
	)


func test_guest_jobs_and_sync_share_only_readings_until_sale() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var pad: Vector3 = _sold(farm, walkers)
		var who: String = "player_2"
		CoopSession.players.assign([HOST, who])
		walkers.stand(who, pad)
		var rid: String = farm.ensure_player_rover(who)
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
		farm.owned_standards[WellRig.WD1_ID] = 1
		for job: Array in [[&"marmalade_next"], [&"marmalade_valve", 8, 1, 10], [&"marmalade_check", 1, 8], [&"marmalade_trim", 1, 8],
				[&"marmalade_listen", 1, 8], [&"marmalade_seal"], [&"marmalade_load", 1], [&"marmalade_sell", 1, rid]]:
			var action: StringName = job[0]
			var args: Array = job.slice(1)
			if action == &"marmalade_seal":
				_full(farm)
				args = [1, 400.0, farm.barrel_state.span, false, false]
			if action == &"marmalade_sell":
				var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
				farm.park_rover(rid, Transform3D(Basis.IDENTITY, bay))
				walkers.stand(who, bay)
			if not CoopSession.plain_arguments(args) or _first._commands.problem(action, args) != "" or action not in CoopWalkers.ON_FOOT:
				return "The guest cannot request %s." % action
			var answer: Dictionary = _first._commands.execute(who, action, args)
			if not answer.ok or not CoopSession.is_plain([answer]) or answer.view.keys() != MarmaladeRun.KEYS:
				return "Bad guest reply %s: %s" % [action, answer]
			FarmCommands.guest = true
			var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
			FarmCommands.guest = false
			if got.has("problem"):
				return got.problem
			var sent: Dictionary = got.data.farm
			if sent.has("barrel_secret") or sent.has("marmalade_secret") or sent.marmalade_state != answer.view \
					or (action != &"marmalade_sell" and not answer.view.sheet.is_empty()):
				return "Guest saw private values."
			if action == &"marmalade_load":
				var saved: Dictionary = farm.farm_to_dict()
				FarmCommands.guest = true
				var why: String = farm.farm_from_dict(sent)
				var private: bool = farm.marmalade_secret.is_empty() and farm.barrel_secret.is_empty() and not farm.marmalade_sell().ok
				FarmCommands.guest = false
				if why != "" or not private or farm.farm_from_dict(saved) != "":
					return "A guest must load only shared readings: " + why
		return "" if NpcMoods.bond(farm, "bram", who).friendship > 0 else "Bram should thank the seller."
	)


## Retune the shipped model, run the body, and always put the numbers back.
func _retuned(body: Callable) -> String:
	var model: Dictionary = DataManager.get_value(MarmaladeRun.TABLE, "model")
	var held: Dictionary = model.duplicate()
	model["PRICE_A"] = 0.9
	model["CLOUDY_A"] = 1
	model["KNOCK_MAX"] = 30
	model["SETTLE_STEP"] = 7
	var result: String = body.call()
	model.assign(held)
	return result


func test_saved_batches_survive_retuned_numbers() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var pad: Vector3 = _sold(farm, walkers)
		farm.marmalade_next()
		farm.marmalade_secret.settle = 0
		farm.marmalade_valve(8)
		_full(farm)
		var saved: Array[Dictionary] = [bytes_to_var(var_to_bytes(farm.farm_to_dict()))]
		var rid: String = farm.ensure_player_rover(HOST)
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
		farm.marmalade_seal()
		saved.append(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		farm.marmalade_load()
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, bay))
		walkers.stand(HOST, bay)
		walkers.out.erase(HOST)
		var sale: Dictionary = farm.marmalade_sell(1, rid)
		if not sale.ok:
			return "Could not sell the first drum: %s" % [sale]
		saved.append(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		var said: String = MarmaladeRun.sheet_line(sale.view.sheet)
		return _retuned(func() -> String:
			for i: int in saved.size():
				var why: String = farm.farm_dict_problem(saved[i])
				if why != "":
					return "Retuned numbers broke saved batch %d: %s" % [i, why]
			if MarmaladeRun.sheet_line(saved[2].marmalade_state.sheet) != said \
					or saved[2].marmalade_state.sheet.price != 0.5:
				return "The stored sheet must keep its grades and price."
			return ""
		)
	)


func test_non_dictionary_state_or_secret_is_refused_and_host_needs_secrets() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_sold(farm, walkers)
		farm.marmalade_next()
		_full(farm)
		farm.marmalade_seal()
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		for bad: Variant in [5, "x", [], null, 1.5]:
			for key: String in ["marmalade_state", "marmalade_secret"]:
				var data: Dictionary = saved.duplicate(true)
				data[key] = bad
				if MarmaladeRun.save_problem(data) == "" or farm.farm_dict_problem(data) == "":
					return "Accepted %s = %s." % [key, bad]
		var snapshot: Dictionary = saved.duplicate(true)
		snapshot.erase("marmalade_secret")
		snapshot.erase("barrel_secret")
		snapshot["maybe_holder"] = ""
		if MarmaladeRun.save_problem(snapshot) == "":
			return "A host load with a drum and no secrets must be refused."
		FarmCommands.guest = true
		var why: String = MarmaladeRun.save_problem(snapshot)
		FarmCommands.guest = false
		return "" if why == "" else "A guest snapshot should load: " + why
	)


func test_stale_check_listen_and_load_change_nothing() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var pad: Vector3 = _sold(farm, walkers)
		farm.marmalade_next()
		_first._trim(farm)
		farm.owned_standards[WellRig.WD1_ID] = 1
		var state: Dictionary = farm.marmalade_state
		var late: int = state.round + 1
		var before: Array = [GameClock.elapsed_days, state.duplicate(true), farm.barrel_state.duplicate(true)]
		for answer: Dictionary in [farm.marmalade_check(late, state.valve), farm.marmalade_check(state.round, state.valve + 1),
				farm.marmalade_trim(late, state.valve), farm.marmalade_listen(late, state.valve),
				farm.marmalade_listen(state.round, state.valve + 1)]:
			if answer.ok or answer.line != WellRig.line("moved_on"):
				return "A stale job was not refused: %s" % [answer]
		if before != [GameClock.elapsed_days, farm.marmalade_state, farm.barrel_state]:
			return "A stale job spent time or changed the batch."
		if not farm.marmalade_check(state.round, state.valve).ok:
			return "A current check should work."
		_full(farm)
		var rid: String = farm.ensure_player_rover(HOST)
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
		farm.marmalade_seal()
		var drum: Dictionary = farm.marmalade_state.duplicate(true)
		var stale: Dictionary = farm.marmalade_load(farm.marmalade_state.round + 1)
		if stale.ok or stale.line != WellRig.line("moved_on") or farm.marmalade_state != drum:
			return "A stale load moved the drum."
		return "" if farm.marmalade_load(farm.marmalade_state.round).ok else "A current load should work."
	)


## Seal a full drum on a round with no pressure shift, ready to haul.
## `off` leaves the scale that many notches out, so the stamp depends on its steps.
func _sealed(farm: Node, off: int = 0) -> void:
	farm.marmalade_next()
	farm.marmalade_secret.settle = 0
	farm.marmalade_valve(8)
	_first._trim(farm)
	farm.barrel_state.span += off
	farm.barrel_pump(true)
	BarrelCase.fill(farm, 1.0)
	farm.marmalade_seal()


## Retune First Barrel's scale, run the body, and put the numbers back.
func _rescaled(body: Callable) -> String:
	var model: Dictionary = DataManager.get_value(BarrelCase.TABLE, "model")
	var held: Dictionary = model.duplicate()
	model["DIAL_STEP"] = 3
	model["SPAN_STEP"] = 0.03
	var result: String = body.call()
	model.assign(held)
	return result


func _copy(farm: Node) -> Dictionary:
	return bytes_to_var(var_to_bytes(farm.farm_to_dict()))


## A drum in transit must load after the scale's steps are retuned, both with
## the steps recorded at the seal and in a slice 394 save without them.
func test_sealed_drum_survives_a_retuned_scale() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var pad: Vector3 = _sold(farm, walkers)
		_sealed(farm, 1)
		var rid: String = farm.ensure_player_rover(HOST)
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
		farm.marmalade_load()
		var saved: Dictionary = _copy(farm)
		var old: Dictionary = saved.duplicate(true)
		old.marmalade_secret.erase("drum_dial_step")
		old.marmalade_secret.erase("drum_span_step")
		var problem: String = _rescaled(func() -> String:
			for data: Dictionary in [saved, old]:
				var why: String = farm.farm_from_dict(data)
				if why != "" or farm.marmalade_state.drum_at != rid or farm.marmalade_secret != data.marmalade_secret:
					return "A retuned scale broke the drum in transit: " + why
				for change: Dictionary in [{"drum_kg": 350.0}, {"drum_kg": 0.0}]:
					if farm.farm_dict_problem(data.merged({"marmalade_secret": data.marmalade_secret.merged(change, true)}, true)) == "":
						return "Accepted an impossible drum: %s" % [change]
				for change: Dictionary in [{"stamp": data.marmalade_state.stamp + 1.0}, {"stamp": 0.0}, {"stamp": INF}]:
					if farm.farm_dict_problem(data.merged({"marmalade_state": data.marmalade_state.merged(change, true)}, true)) == "":
						return "Accepted an impossible stamp: %s" % [change]
			for change: Dictionary in [{"drum_dial_step": 0.0}, {"drum_dial_step": 101.0}, {"drum_dial_step": 2},
					{"drum_span_step": -0.02}, {"drum_span_step": 1.5}, {"drum_span_step": 0.04}]:
				if farm.farm_dict_problem(saved.merged({"marmalade_secret": saved.marmalade_secret.merged(change, true)}, true)) == "":
					return "Accepted bad recorded steps: %s" % [change]
			var half: Dictionary = saved.duplicate(true)
			half.marmalade_secret.erase("drum_span_step")
			return "Accepted half a record of the scale." if farm.farm_dict_problem(half) == "" else "")
		if problem != "":
			return problem
		# And one sealed under the retuned steps loads after they change back.
		farm.marmalade_state = {}
		farm.marmalade_secret = {}
		problem = _rescaled(func() -> String:
			_sealed(farm, 1)
			saved = _copy(farm)
			return "")
		var why: String = farm.farm_from_dict(saved)
		if why != "":
			return "A drum sealed under other steps was refused: " + why
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		farm.marmalade_load()
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, bay))
		walkers.stand(HOST, bay)
		if not farm.marmalade_sell().ok or farm.marmalade_secret.keys() != ["settle", "knock", "cloudy"]:
			return "The sale should clear every drum secret."
		return problem
	)


func test_guest_joins_and_follows_each_update() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var pad: Vector3 = _sold(farm, walkers)
		var who: String = "player_2"
		CoopSession.players.assign([HOST, who])
		walkers.stand(who, pad)
		var rid: String = farm.ensure_player_rover(who)
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
		var guest: Node = GameStateScript.new()
		guest.build_registry()
		guest.set_world_seed(farm.world_seed)
		var told: Array = []
		guest.marmalade_changed.connect(func() -> void: told.append(guest.marmalade_state.get("last", "")))
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(farm), guest)
		FarmCommands.guest = false
		told.clear()
		for job: Array in [[&"marmalade_next", "started"], [&"marmalade_valve", "valve", 8, 1, 10], [&"marmalade_seal", "sealed"],
				[&"marmalade_load", "loaded", 1], [&"marmalade_sell", "sold", 1, rid]]:
			if problem != "":
				break
			var args: Array = job.slice(2)
			if job[0] == &"marmalade_seal":
				_full(farm)
				args = [1, 400.0, farm.barrel_state.span, false, false]
			if job[0] == &"marmalade_sell":
				var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
				farm.park_rover(rid, Transform3D(Basis.IDENTITY, bay))
				walkers.stand(who, bay)
			if not _first._commands.execute(who, job[0], args).ok:
				problem = "The host refused %s." % job[0]
				break
			FarmCommands.guest = true
			problem = FarmSync.update(FarmSync.capture(farm), guest)
			FarmCommands.guest = false
			if problem == "" and (told != [job[1]] or guest.marmalade_state != farm.marmalade_state \
					or not guest.marmalade_secret.is_empty() or not guest.barrel_secret.is_empty()):
				problem = "After %s the guest heard %s and had %s." % [job[0], told, guest.marmalade_state]
			if problem == "" and job[0] == &"marmalade_load":
				# A guest never moves the drum itself, whoever it thinks is here.
				CoopSession.players.assign([HOST])
				FarmCommands.guest = true
				problem = FarmSync.update(FarmSync.capture(farm), guest)
				FarmCommands.guest = false
				CoopSession.players.assign([HOST, who])
				if problem == "" and guest.marmalade_state.drum_at != rid:
					problem = "A guest sync moved the drum off its tractor."
			told.clear()
		if problem == "" and guest.credits != farm.credits:
			problem = "The guest missed Bram's pay."
		guest.free()
		return problem
	)


## A guest's tractor with the drum on it must give the drum back to the pad,
## whether they drop or the farm is next opened without them.
func test_absent_owner_returns_the_drum_to_the_pad() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var pad: Vector3 = _sold(farm, walkers)
		var who: String = "player_2"
		CoopSession.players.assign([HOST, who])
		_sealed(farm)
		walkers.stand(who, pad)
		var rid: String = farm.ensure_player_rover(who)
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
		if not _first._commands.execute(who, &"marmalade_load", [farm.marmalade_state.round]).ok:
			return "The guest could not load."
		var kg: float = farm.marmalade_secret.drum_kg
		var saved: Dictionary = _copy(farm)
		if farm.farm_from_dict(saved) != "" or farm.marmalade_state.drum_at != rid:
			return "A reload with the owner here must keep the load."
		CoopSession.players.assign([HOST])
		farm.forget_place(who)
		if farm.marmalade_state.drum_at != "pad" or farm.marmalade_secret.drum_kg != kg or not farm.rover_transforms.has(rid):
			return "A dropped guest must leave the drum on the pad and keep their tractor."
		if farm.farm_from_dict(saved) != "" or farm.marmalade_state.drum_at != "pad" or farm.marmalade_secret.drum_kg != kg:
			return "Opened without its owner, the drum stayed on their tractor."
		var mine: String = farm.ensure_player_rover(HOST)
		farm.park_rover(mine, Transform3D(Basis.IDENTITY, pad))
		walkers.stand(HOST, pad)
		return "" if farm.marmalade_load().ok else "The host could not take the drum over."
	)


func test_two_sales_at_once_pay_once() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var pad: Vector3 = _sold(farm, walkers)
		var who: String = "player_2"
		CoopSession.players.assign([HOST, who])
		_sealed(farm)
		var rid: String = farm.ensure_player_rover(HOST)
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
		farm.marmalade_load()
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, bay))
		walkers.stand(HOST, bay)
		walkers.stand(who, bay)
		# Both pressed E on the same drum before either answer came back.
		var args: Array = [farm.marmalade_state.round, rid]
		var credits: int = farm.credits
		var first: Dictionary = _first._commands.execute(who, &"marmalade_sell", args)
		var second: Dictionary = _first._commands.execute(HOST, &"marmalade_sell", args)
		if not first.ok or second.ok or farm.credits != credits + farm.marmalade_state.sheet.paid:
			return "One drum must be paid once: %s %s" % [first, second]
		return ""
	)
