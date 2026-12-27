extends RefCounted
## Follow the advice on a farm whose papers all lapsed, including both field visits.

const Recal: GDScript = preload("res://tests/test_long_recal.gd")
const Days: GDScript = preload("res://tests/test_form_t4.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const GAUGE: String = GameState.FUEL_GAUGE_ID
const METER: String = GameState.PUMP_METER_ID


func _check(farm: Node, place: String, brief: String, words: String, id: String = "") -> String:
	var step: Dictionary = RecoveryChain.next_step(farm)
	if step.place != place or step.short != brief or not words in step.text or step.instrument != id:
		return "Expected %s at '%s' for %s, got %s." % [brief, place, id, step]
	if step.step < 1 or step.step > step.of or step.short == step.text:
		return "Bad count or no short form: %s." % step
	return ""


func test_from_offer_to_stamp() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		Recal.let_slide(farm)
		var why: String = _check(farm, "cal_lab", "Start at the lab", "Take on")
		if why != "" or not farm.recal_start([]).ok:
			return why if why != "" else "Could not start."
		var first: String = RecoveryChain.to_send(farm)[0]
		why = _check(farm, "cal_lab", "Send standards up", "lab bench", first)
		if why != "" or not farm.recal_send().ok:
			return why if why != "" else "Could not send."
		why = _check(farm, "", "Back on day 42", "other things", first)
		if why != "" or RecoveryChain.work(farm)[Recal.HYGRO] != "wait":
			return why if why != "" else "The hygrometer needs its standard."
		Days.sleep(farm)
		farm.player_places.erase(HOST)
		farm.park_rover(farm.ROVER, Transform3D(Basis.IDENTITY, FarmFuel.PUMP_SPOT))
		farm.walkers_node.stand(HOST, FarmFuel.PUMP_SPOT)
		farm.farm_fuel_tank = FarmFuel.TANK_CAPACITY_L
		for id: String in RecoveryChain.members(farm):
			if farm.get_sensor(id).role == "standard":
				continue
			var before: Dictionary = RecoveryChain.next_step(farm)
			match id:
				GAUGE:
					why = _check(farm, "tractor", "Dip the tank", "by the tractor", id)
					if why == "" and not farm.dip_fuel_tank(farm.ROVER, HOST) is Dictionary:
						return "Could not dip."
					if why == "":
						why = _check(farm, "tractor", "Calibrate fuel gauge", "today", id)
					if why == "":
						why = farm.calibrate_fuel_gauge(farm.ROVER, HOST)
				METER:
					why = _check(farm, "fuel_pump", "Prove pump meter", "farm fuel pump", id)
					if why == "" and not farm.prove_pump_meter(HOST).ok:
						return "Could not prove."
					if why == "":
						why = _check(farm, "fuel_pump", "Adjust pump meter", "today", id)
					if why == "":
						why = farm.adjust_pump_meter(HOST)
				_:
					why = _check(farm, "cal_lab", "Calibrate " + farm.instrument_name(id), "lab bench", id)
					if why == "" and not farm.calibrate(id, HOST).get("traceable", false):
						return "Could not calibrate " + id
			if why != "":
				return why
			if RecoveryChain.next_step(farm).step <= before.step:
				return "No progress after " + id
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		why = _check(farm, "cal_lab", "Ask for audit at lab", "strict audit")
		if why != "" or not farm.recal_ask().ok:
			return why if why != "" else "Could not book."
		why = _check(farm, "", "Audit day 43, 06:00", "other things")
		if why != "":
			return why
		Days.sleep(farm)
		return _check(farm, "", "Audit passed!", "passed"))


func test_papers_only_and_work_before_waits() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		var why: String = Recal.to_clean(farm)
		if why != "":
			return why
		var clean: Dictionary = RecoveryChain.next_step(farm)
		farm.get_sensor(Recal.HYGRO).error = 100.0
		if RecoveryChain.next_step(farm) != clean:
			return "A hidden fault changed the advice."
		farm.set_tag_out(Recal.HYGRO, true)
		farm.at_oirm[Recal.KIT] = Recal.today() + 1
		why = _check(farm, "cal_lab", "Untag Hygrometer", "tag off", Recal.HYGRO)
		if why != "":
			return why
		farm.at_oirm.clear()
		farm.set_tag_out(Recal.HYGRO, false)
		farm.get_sensor(Recal.HYGRO).cal_due_day = Recal.today()
		return _check(farm, "cal_lab", "Calibrate Hygrometer", "lab bench", Recal.HYGRO))


func test_both_first_parts_expire_at_dawn() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		var why: String = Recal.to_clean(farm)
		if why != "":
			return why
		farm.player_places.erase(HOST)
		farm.park_rover(farm.ROVER, Transform3D(Basis.IDENTITY, FarmFuel.PUMP_SPOT))
		farm.walkers_node.stand(HOST, FarmFuel.PUMP_SPOT)
		farm.farm_fuel_tank = FarmFuel.TANK_CAPACITY_L
		for id: String in [GAUGE, METER]:
			farm.suspect_units[id] = Recal.today()
		if not farm.dip_fuel_tank(farm.ROVER, HOST) is Dictionary or not farm.prove_pump_meter(HOST).ok:
			return "Both first parts should work."
		var rows: Dictionary = RecoveryChain.work(farm)
		if rows[GAUGE] != "gauge" or rows[METER] != "adjust":
			return "Finish both today: %s." % rows
		Days.sleep(farm)
		rows = RecoveryChain.work(farm)
		return "" if rows[GAUGE] == "dip" and rows[METER] == "prove" else "Start both over: %s." % rows)
