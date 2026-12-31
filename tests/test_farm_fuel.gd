extends RefCounted
## Farm storage tank, bulk delivery, pump, prover, temperature and book/tube clue (slice 375).

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(17)
	return gs


## Autoload state the pump actions read; held and put back around each test.
func _hold() -> Dictionary:
	return {
		"guest": FarmCommands.guest,
		"days": GameClock.elapsed_days,
		"open": SaveGame.farm_open,
		"out": CoopWalkers.out.duplicate(true),
		"riding": CoopWalkers.riding.duplicate(true),
		"in_zone": CoopWalkers.in_zone.duplicate(true),
		"fuel": GameState.rover_fuel.duplicate(true),
		"transforms": GameState.rover_transforms.duplicate(true),
	}


func _restore(held: Dictionary, gs: GameStateScript = null) -> void:
	FarmCommands.guest = held["guest"]
	GameClock.elapsed_days = held["days"]
	SaveGame.farm_open = held["open"]
	CoopWalkers.out = held["out"]
	CoopWalkers.riding = held["riding"]
	CoopWalkers.in_zone = held["in_zone"]
	GameState.rover_fuel = held["fuel"]
	GameState.rover_transforms = held["transforms"]
	if gs != null:
		gs.free()


func _stand(player: String, at: Vector3) -> void:
	CoopWalkers.riding.erase(player)
	CoopWalkers.in_zone.erase(player)
	CoopWalkers.out[player] = [at.x, at.y, at.z, 0.0, 0.0]


## Parks `rid` at the pump and stands `player_id` on foot beside it.
func _setup_at_pump(gs: GameStateScript, player_id: String, rid: String) -> void:
	gs.park_rover(rid, Transform3D(Basis.IDENTITY, FarmFuel.PUMP_SPOT + Vector3(2.0, 0.0, 0.0)))
	_stand(player_id, FarmFuel.PUMP_SPOT + Vector3(1.0, 0.0, 0.0))


func test_temperature_curve_and_conservation() -> String:
	var t05: float = FarmFuel.ambient_temp_c(5.0)
	var t15: float = FarmFuel.ambient_temp_c(15.0)
	if not is_equal_approx(t05, 7.0) or not is_equal_approx(t15, 27.0):
		return "Expected 7 C at 05:00 and 27 C at 15:00, got %f and %f." % [t05, t15]
	if not is_equal_approx(FarmFuel.expansion_factor(15.0), 1.0):
		return "Expansion at 15 C must be 1.0."
	var v27: float = FarmFuel.volume_at_temp(100.0, 27.0)
	var back: float = FarmFuel.liters_at_15_from_temp(v27, 27.0)
	if not is_equal_approx(back, 100.0):
		return "Temperature round-trip must conserve liters at 15 C, got %f." % back
	return ""


func test_save_load_and_old_save_defaults() -> String:
	var gs: GameStateScript = _state()
	if gs.farm_fuel_tank != 0.0 or gs.farm_fuel_pending != 0.0 or gs.farm_fuel_book != 0.0:
		gs.free()
		return "Farm tank must start empty."
	if not gs.owned_standards.has(gs.PROVER_ID) or gs.get_sensor(gs.PUMP_METER_ID) == null:
		gs.free()
		return "Prover standard and pump meter must exist on a new farm."
	gs.farm_fuel_tank = 123.45
	gs.farm_fuel_pending = 50.0
	gs.farm_fuel_book = 120.0
	gs.farm_fuel_proving = { "day": 2, "meter_reading": 10.0, "prover_reading": 9.85, "temp_c": 21.0 }
	var data: Dictionary = gs.farm_to_dict()
	var loaded: GameStateScript = _state()
	var problem: String = loaded.farm_from_dict(data)
	if problem == "" and (not is_equal_approx(loaded.farm_fuel_tank, 123.45)
			or not is_equal_approx(loaded.farm_fuel_pending, 50.0)
			or not is_equal_approx(loaded.farm_fuel_book, 120.0)
			or loaded.farm_fuel_proving.get("day", -1) != 2):
		problem = "Save/load must preserve farm fuel fields."
	# Old save without new keys and sensors.
	for k: String in ["farm_fuel_tank", "farm_fuel_pending", "farm_fuel_book", "farm_fuel_proving"]:
		data.erase(k)
	(data["sensors"] as Dictionary).erase(gs.PUMP_METER_ID)
	(data["sensors"] as Dictionary).erase(gs.PROVER_ID)
	if problem == "" and (loaded.farm_from_dict(data) != ""
			or loaded.farm_fuel_tank != 0.0
			or not loaded.owned_standards.has(gs.PROVER_ID)
			or not loaded.certificates.has(gs.PROVER_ID)):
		problem = "Old saves must load tank empty and receive pump meter + certified prover."
	for bad_val: Variant in [-1.0, 250.0, NAN, INF, "bad"]:
		var bad: Dictionary = gs.farm_to_dict()
		bad["farm_fuel_tank"] = bad_val
		if problem == "" and loaded.farm_dict_problem(bad) == "":
			problem = "Invalid farm_fuel_tank must be rejected: %s" % [bad_val]
	gs.free()
	loaded.free()
	return problem


func test_bulk_order_money_refusals_and_partial_delivery_across_save() -> String:
	var gs: GameStateScript = _state()
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	gs.credits = 200
	var short_msg: String = gs.order_bulk_fuel(gs.HOST_PLAYER_ID)
	if short_msg == "" or gs.farm_fuel_pending != 0.0 or gs.credits != 200:
		FarmCommands.guest = held_guest
		gs.free()
		return "Short credits must refuse bulk order."
	gs.credits = 600
	gs.farm_fuel_tank = 120.0
	var room_msg: String = gs.order_bulk_fuel(gs.HOST_PLAYER_ID)
	if room_msg == "" or gs.farm_fuel_pending != 0.0 or gs.credits != 600:
		FarmCommands.guest = held_guest
		gs.free()
		return "Tank lacking 100 L of room must refuse bulk order."
	gs.farm_fuel_tank = 0.0
	if gs.order_bulk_fuel(gs.HOST_PLAYER_ID) != "" or gs.credits != 330 or gs.farm_fuel_pending != 100.0:
		FarmCommands.guest = held_guest
		gs.free()
		return "Valid bulk order must deduct 270 CR and set 100 L pending."
	if gs.order_bulk_fuel(gs.HOST_PLAYER_ID) == "":
		FarmCommands.guest = held_guest
		gs.free()
		return "Second pending bulk order must be refused."
	# Partial room before delivery across save/load.
	gs.farm_fuel_tank = 160.0
	var saved: Dictionary = gs.farm_to_dict()
	var loaded: GameStateScript = _state()
	loaded.farm_from_dict(saved)
	loaded._on_day_started(2)
	var problem: String = ""
	if not is_equal_approx(loaded.farm_fuel_tank, 200.0) or not is_equal_approx(loaded.farm_fuel_pending, 60.0):
		problem = "Partial room must deliver 40 L and keep 60 L pending, got tank=%f pending=%f." % [loaded.farm_fuel_tank, loaded.farm_fuel_pending]
	# Make room and advance another day.
	loaded.farm_fuel_tank = 100.0
	loaded._on_day_started(3)
	if problem == "" and (not is_equal_approx(loaded.farm_fuel_tank, 160.0) or loaded.farm_fuel_pending != 0.0):
		problem = "Remaining 60 L must deliver next morning."
	FarmCommands.guest = held_guest
	gs.free()
	loaded.free()
	return problem


func test_conservation_and_meter_error_across_temperatures() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	_setup_at_pump(gs, gs.HOST_PLAYER_ID, gs.ROVER)
	gs.farm_fuel_tank = 100.0
	gs.farm_fuel_book = 100.0
	gs.rover_fuel[gs.ROVER] = 0.0
	var meter: DriftingSensor = gs.get_sensor(gs.PUMP_METER_ID)
	meter.error = 1.0  # +1.0 L per 10 L (+10 % over-read)
	# Pump preset 10 L at 15:00 (27 degC).
	GameClock.elapsed_days = 0.0 + (15.0 - 6.0) / 24.0
	var tractor_before: float = gs.rover_fuel_liters(gs.ROVER)
	var res: Dictionary = gs.pump_into_tractor(gs.ROVER, false, gs.HOST_PLAYER_ID)
	var problem: String = ""
	if not bool(res.get("ok", false)):
		problem = "Pump into tractor failed: %s" % res
	var delivered: float = gs.rover_fuel_liters(gs.ROVER) - tractor_before
	var shown: float = float(res.get("shown_l", 0.0))
	if problem == "" and (not is_equal_approx(shown, 10.0) or delivered >= 10.0):
		problem = "Over-reading meter must show 10 L while delivering < 10 L, got shown=%f delivered=%f." % [shown, delivered]
	if problem == "" and not is_equal_approx(gs.farm_fuel_tank + gs.rover_fuel_liters(gs.ROVER), 100.0):
		problem = "Farm tank + tractor tank must conserve fuel."
	# Pump into can (preset 10 L) and pour it back into the farm tank at 05:00 (7 degC).
	GameClock.elapsed_days = 0.0 + (29.0 - 6.0) / 24.0
	var can_res: Dictionary = gs.pump_into_can(false, gs.HOST_PLAYER_ID)
	if problem == "" and not bool(can_res.get("ok", false)):
		problem = "Pump into can failed: %s" % can_res
	var total_before_pour: float = gs.farm_fuel_tank + gs.rover_fuel_liters(gs.ROVER) + gs.fuel_can_in_hand(gs.HOST_PLAYER_ID)
	if problem == "" and not is_equal_approx(total_before_pour, 100.0):
		problem = "Total fuel before pour must still be 100 L, got %f." % total_before_pour
	var pour_err: String = gs.pour_into_farm_tank(gs.HOST_PLAYER_ID)
	if problem == "" and pour_err != "":
		problem = "Pour into farm tank failed: %s" % pour_err
	var total_after_pour: float = gs.farm_fuel_tank + gs.rover_fuel_liters(gs.ROVER) + gs.fuel_can_in_hand(gs.HOST_PLAYER_ID)
	if problem == "" and not is_equal_approx(total_after_pour, 100.0):
		problem = "Total fuel after pour must be 100 L, got %f." % total_after_pour
	# Fill up auto-shutoff stops at tractor capacity.
	var fill_res: Dictionary = gs.pump_into_tractor(gs.ROVER, true, gs.HOST_PLAYER_ID)
	if problem == "" and (not bool(fill_res.get("ok", false)) or not is_equal_approx(gs.rover_fuel_liters(gs.ROVER), RoverFuel.TANK_L)):
		problem = "Fill up must fill tractor to 20 L."
	_restore(held, gs)
	return problem


func test_prove_then_adjust_leaves_cal_record_and_handles_overdue_prover() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	_setup_at_pump(gs, gs.HOST_PLAYER_ID, gs.ROVER)
	gs.farm_fuel_tank = 50.0
	gs.farm_fuel_book = 45.0
	var meter: DriftingSensor = gs.get_sensor(gs.PUMP_METER_ID)
	meter.error = 0.5
	# Adjust without proving must refuse.
	var problem: String = ""
	if gs.adjust_pump_meter(gs.HOST_PLAYER_ID) == "":
		problem = "Adjust without proving must refuse."
	# Prove (net zero on farm tank).
	var proved: Dictionary = gs.prove_pump_meter(gs.HOST_PLAYER_ID)
	if problem == "" and (not bool(proved.get("ok", false)) or not is_equal_approx(gs.farm_fuel_tank, 50.0)):
		problem = "Proving must succeed and be net zero on the tank."
	if problem == "" and gs.cal_log.size() != 0:
		problem = "Proving alone must not log a calibration."
	# Adjust consumes proving run and leaves a traceable cal_log record.
	var adj: String = gs.adjust_pump_meter(gs.HOST_PLAYER_ID)
	if problem == "" and (adj != "" or gs.cal_log.size() != 1 or not bool(gs.cal_log[0]["traceable"])):
		problem = "Adjust after prove must leave a traceable cal record, got '%s'." % adj
	# Second adjust without a new prove must refuse.
	if problem == "" and gs.adjust_pump_meter(gs.HOST_PLAYER_ID) == "":
		problem = "Second adjust without re-proving must refuse."
	# Overdue prover: calibration succeeds as untraceable (overdue).
	var prover: DriftingSensor = gs.get_sensor(gs.PROVER_ID)
	prover.cal_due_day = 1
	GameClock.elapsed_days = 5.0
	gs.prove_pump_meter(gs.HOST_PLAYER_ID)
	var overdue_adj: String = gs.adjust_pump_meter(gs.HOST_PLAYER_ID)
	if problem == "" and (overdue_adj != "" or gs.cal_log.size() != 2 or bool(gs.cal_log[1]["traceable"]) or gs.cal_log[1]["standard_problem"] != "overdue"):
		problem = "Overdue prover must leave an untraceable calibration record."
	# Prover can be sent to OIRM and re-certified.
	gs.credits = 500
	var sent: Dictionary = gs.send_to_oirm(gs.PROVER_ID)
	if problem == "" and not bool(sent.get("ok", false)):
		problem = "Prover must be sendable to OIRM: %s" % sent
	_restore(held, gs)
	return problem


func test_book_and_tube_clue_appears_and_clears() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	GameClock.elapsed_days = 0.375  # 15:00
	_setup_at_pump(gs, gs.HOST_PLAYER_ID, gs.ROVER)
	gs.farm_fuel_tank = 100.0
	gs.farm_fuel_book = 100.0
	var clean_status: Dictionary = gs.farm_fuel_status()
	var problem: String = ""
	if bool(clean_status["disagree"]) or clean_status["clue"] != "":
		problem = "Agreeing book and tube must not raise clue."
	# Simulate drifted meter causing >= 4 L book/tube disagreement.
	gs.farm_fuel_book = 94.0
	var bad_status: Dictionary = gs.farm_fuel_status()
	if problem == "" and (not bool(bad_status["disagree"]) or bad_status["clue"] != FarmFuel.DISAGREE_CLUE):
		problem = "Disagreement >= 4 L must raise clue, got %s." % bad_status
	gs.prove_pump_meter(gs.HOST_PLAYER_ID)
	gs.adjust_pump_meter(gs.HOST_PLAYER_ID)
	var after_status: Dictionary = gs.farm_fuel_status()
	if problem == "" and (bool(after_status["disagree"]) or after_status["clue"] != ""):
		problem = "Calibrating must re-base book and clear clue."
	_restore(held, gs)
	return problem


func test_guest_permissions_and_two_players_pumping_in_turn() -> String:
	var commands: Node = CommandsScript.new()
	var gs: GameStateScript = _state()
	commands.state = gs
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	gs.credits = 500
	var guest_id: String = "player_2"
	var guest_rover: String = gs.ensure_player_rover(guest_id)
	gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, FarmFuel.PUMP_SPOT + Vector3(1.5, 0.0, 0.0)))
	gs.park_rover(guest_rover, Transform3D(Basis.IDENTITY, FarmFuel.PUMP_SPOT + Vector3(2.0, 0.0, 0.0)))
	_stand(gs.HOST_PLAYER_ID, FarmFuel.PUMP_SPOT + Vector3(1.0, 0.0, 0.0))
	_stand(guest_id, FarmFuel.PUMP_SPOT + Vector3(1.0, 0.0, 0.0))
	gs.rover_fuel[gs.ROVER] = 0.0
	gs.rover_fuel[guest_rover] = 0.0
	# Guest can order bulk fuel via FarmCommands using shared credits.
	var ord: Variant = commands.execute(guest_id, &"order_bulk_fuel", [])
	var problem: String = ""
	if ord != "" or gs.credits != 230 or gs.farm_fuel_pending != 100.0:
		problem = "Guest bulk order failed: %s" % [ord]
	gs._on_day_started(2)
	# Host pumps 10 L, then guest pumps 10 L in turn.
	var r1: Variant = commands.execute(gs.HOST_PLAYER_ID, &"pump_into_tractor", [gs.ROVER, false])
	var r2: Variant = commands.execute(guest_id, &"pump_into_tractor", [guest_rover, false])
	if problem == "" and (not bool(r1.get("ok", false)) or not bool(r2.get("ok", false))):
		problem = "Two players pumping in turn failed: %s / %s" % [r1, r2]
	if problem == "" and not is_equal_approx(gs.farm_fuel_tank + gs.rover_fuel_liters(gs.ROVER) + gs.rover_fuel_liters(guest_rover), 100.0):
		problem = "Fuel must be conserved across two players pumping."
	# Far guest is refused by host reach check.
	_stand(guest_id, FarmFuel.PUMP_SPOT + Vector3(25.0, 0.0, 0.0))
	var far_res: Variant = commands.execute(guest_id, &"pump_into_can", [false])
	if problem == "" and bool(far_res.get("ok", false)):
		problem = "Guest far from pump must be refused."
	_restore(held, gs)
	commands.free()
	return problem


func test_sync_of_farm_fuel_keys() -> String:
	var host: GameStateScript = _state()
	var guest: GameStateScript = _state()
	var held_guest: bool = FarmCommands.guest
	var held_elapsed: float = GameClock.elapsed_days
	var held_open: bool = SaveGame.farm_open
	FarmCommands.guest = false
	host.farm_fuel_tank = 77.5
	host.farm_fuel_pending = 100.0
	host.farm_fuel_book = 75.0
	host.farm_fuel_proving = { "day": 1, "meter_reading": 10.0, "prover_reading": 9.9, "temp_c": 15.0 }
	var bytes: PackedByteArray = FarmSync.capture(host)
	FarmCommands.guest = true
	var heard: Array[int] = [0]
	guest.farm_fuel_changed.connect(func() -> void: heard[0] += 1)
	var problem: String = FarmSync.update(bytes, guest)
	if problem == "" and (not is_equal_approx(guest.farm_fuel_tank, 77.5)
			or not is_equal_approx(guest.farm_fuel_pending, 100.0)
			or not is_equal_approx(guest.farm_fuel_book, 75.0)
			or guest.farm_fuel_proving.get("day", -1) != 1
			or heard[0] != 1):
		problem = "FarmSync must sync all farm fuel fields and emit farm_fuel_changed."
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held_elapsed
	SaveGame.farm_open = held_open
	host.free()
	guest.free()
	return problem


func test_bram_free_can_stays_independent_of_farm_tank() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	gs.credits = 0
	gs.farm_fuel_tank = 150.0
	gs.rover_fuel[gs.ROVER] = 0.0
	gs.rover_cans[gs.ROVER] = 0.0
	var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
	_stand(gs.HOST_PLAYER_ID, bay)
	var err: String = gs.buy_fuel_can(-1, gs.HOST_PLAYER_ID)
	var got_can: float = gs.fuel_can_in_hand(gs.HOST_PLAYER_ID)
	_restore(held, gs)
	if err != "" or not is_equal_approx(got_can, RoverFuel.KIND_CAN_L):
		return "Bram's once-a-day free can must still work when farm tank is full, got '%s', can=%f." % [err, got_can]
	return ""


## A tank holding only a few drops moves every drop to the tractor; nothing is destroyed.
func test_residue_sized_tank_conserves_fuel() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _state()
	FarmCommands.guest = false
	_setup_at_pump(gs, gs.HOST_PLAYER_ID, gs.ROVER)
	gs.farm_fuel_tank = 0.03
	gs.farm_fuel_book = 0.0
	gs.rover_fuel[gs.ROVER] = 5.0
	var before: float = gs.farm_fuel_tank + gs.rover_fuel_liters(gs.ROVER)
	var res: Dictionary = gs.pump_into_tractor(gs.ROVER, true, gs.HOST_PLAYER_ID)
	var problem: String = ""
	if bool(res.get("ok", false)):
		var after: float = gs.farm_fuel_tank + gs.rover_fuel_liters(gs.ROVER)
		if absf(after - before) > 0.0001:
			problem = "Fuel must be conserved at residue size, before=%f after=%f." % [before, after]
	elif absf(gs.farm_fuel_tank - 0.03) > 0.0001:
		problem = "A refused pump must leave the tank untouched, got %f." % gs.farm_fuel_tank
	# A preset that leaves less than RESIDUE behind must keep that dust, not wipe it.
	gs.get_sensor(gs.PUMP_METER_ID).error = 0.0
	GameClock.elapsed_days = (15.0 - 6.0) / 24.0
	var temp_c: float = FarmFuel.ambient_temp_c(GameClock.get_hour())
	var want_15: float = FarmFuel.liters_at_15_for_meter_reading(FarmFuel.PRESET_L, temp_c, 0.0)
	var dust: float = FarmFuel.RESIDUE * 0.5
	gs.farm_fuel_tank = want_15 + dust
	gs.rover_fuel[gs.ROVER] = 0.0
	before = gs.farm_fuel_tank + gs.rover_fuel_liters(gs.ROVER)
	var res2: Dictionary = gs.pump_into_tractor(gs.ROVER, false, gs.HOST_PLAYER_ID)
	var after2: float = gs.farm_fuel_tank + gs.rover_fuel_liters(gs.ROVER)
	if problem == "" and not bool(res2.get("ok", false)):
		problem = "The preset pump must succeed with a nearly empty tank: %s" % [res2]
	elif problem == "" and (absf(after2 - before) > 1e-9 or absf(gs.farm_fuel_tank - dust) > 1e-9):
		problem = "Dust below the residue must stay in the tank, tank=%.9f dust=%.9f before=%.9f after=%.9f." % [gs.farm_fuel_tank, dust, before, after2]
	_restore(held, gs)
	return problem


## The pending order is charged once, however many day starts and reloads pass.
func test_pending_order_charged_once_across_day_starts_and_loads() -> String:
	var held: Dictionary = _hold()
	var gs: GameStateScript = _state()
	FarmCommands.guest = false
	gs.credits = 1000
	if gs.order_bulk_fuel(gs.HOST_PLAYER_ID) != "":
		_restore(held, gs)
		return "Order should be accepted."
	var cur: GameStateScript = gs
	var problem: String = ""
	for day: int in [2, 3, 4]:
		var next: GameStateScript = _state()
		next.farm_from_dict(cur.farm_to_dict())
		next._on_day_started(day)
		if cur != gs:
			cur.free()
		cur = next
	if cur.credits != 730 or not is_equal_approx(cur.farm_fuel_tank, 100.0) or cur.farm_fuel_pending != 0.0:
		problem = "Order must charge 270 CR once and deliver 100 L once, got credits=%d tank=%f pending=%f." % [cur.credits, cur.farm_fuel_tank, cur.farm_fuel_pending]
	if cur != gs:
		cur.free()
	_restore(held, gs)
	return problem


func test_saved_problem_rejects_bad_farm_fuel_fields() -> String:
	var gs: GameStateScript = _state()
	var loaded: GameStateScript = _state()
	var base: Dictionary = gs.farm_to_dict()
	var cases: Array = [
		["farm_fuel_pending", -1.0], ["farm_fuel_pending", 150.0], ["farm_fuel_pending", NAN],
		["farm_fuel_book", -5.0], ["farm_fuel_book", 500.0], ["farm_fuel_book", "x"],
		["farm_fuel_proving", "bad"],
		["farm_fuel_proving", { "day": 1 }],
		["farm_fuel_proving", { "day": -1, "meter_reading": 10.0, "prover_reading": 10.0, "temp_c": 15.0 }],
		["farm_fuel_proving", { "day": 1, "meter_reading": -1.0, "prover_reading": 10.0, "temp_c": 15.0 }],
		["farm_fuel_proving", { "day": 1, "meter_reading": 10.0, "prover_reading": 10.0, "temp_c": INF }],
		["farm_fuel_proving", { "day": 1, "meter_reading": 10.0, "prover_reading": "x", "temp_c": 15.0 }],
	]
	var problem: String = ""
	for c: Array in cases:
		var bad: Dictionary = base.duplicate(true)
		bad[c[0]] = c[1]
		if problem == "" and loaded.farm_dict_problem(bad) == "":
			problem = "Bad %s must be rejected: %s" % [c[0], c[1]]
	gs.free()
	loaded.free()
	return problem


func test_a_cold_proving_run_needs_a_little_more_than_one_can() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 5.0)
	var who: String = gs.HOST_PLAYER_ID
	_setup_at_pump(gs, who, gs.ROVER)
	gs.get_sensor(gs.PUMP_METER_ID).error = 0.0
	gs.farm_fuel_tank = 10.0
	var reason: String = FarmPumpUI.button_states(gs, who)[&"prove"]["reason"]
	var reply: Dictionary = gs.prove_pump_meter(who)
	var problem: String = ""
	if not is_equal_approx(FarmFuel.ambient_temp_c(GameClock.get_hour()), 7.0) or not reason.contains("a little too low") \
			or reply["ok"] or reply["reason"] != reason or not gs.farm_fuel_proving.is_empty():
		problem = "At 7 °C the panel and host must explain the shortfall: %s / %s" % [reason, reply]
	gs.farm_fuel_tank = 11.0
	if problem == "" and (FarmPumpUI.button_states(gs, who)[&"prove"]["reason"] != "" or not gs.prove_pump_meter(who)["ok"]):
		problem = "With 11 L the same cold run must work."
	_restore(held, gs)
	return problem
