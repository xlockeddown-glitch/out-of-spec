extends "res://tests/coop_farm.gd"
## The clean water plant over a real connection (slice 390).

const WD1: String = "reference_gauge"
const PLANT_ACTIONS: Array[StringName] = [&"plant_filter_check", &"plant_filter_service", &"plant_feed", &"plant_set_range",
	&"plant_dip", &"plant_zero_level", &"plant_balance", &"plant_deliver"]


func test_plant_commands_are_on_foot_farm_commands() -> String:
	for action: StringName in PLANT_ACTIONS:
		if not FarmCommands.ACTIONS.has(action) or not WalkersScript.ON_FOOT.has(action):
			return "%s must be an on-foot farm command." % action
	return ""


func test_guest_works_the_plant_through_host_and_secret_stays_hidden() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		farm.owned_standards[WD1] = 0
		RiverPump.wake(farm)
		farm.river_secret["plant"] = {"clog": 0.6, "stuck": true, "urv": 80.0, "gain": 0.1, "tank": 90.0, "dir": 1}
		WaterPlant._settle(farm)
		var host_state: Dictionary = farm.river_state.duplicate(true)
		_walk(gid, WaterPlant.PANEL_AT + Vector2(WaterPlant.REACH_M + 4.0, 0.0))
		var answer: Variant = _ask(guest, &"plant_feed", [20])
		if not answer is Dictionary or answer.ok or answer.line != WaterPlant.line("too_far") or farm.river_state != host_state:
			return "A guest too far away should be refused by the host."
		_walk(gid, WaterPlant.PANEL_AT)
		for ma: int in WaterPlant.MAS:
			if _works(guest, &"plant_feed", [ma]) != "":
				return "The guest could not feed %d mA through the host." % ma
		if not _same(guest) or copy.river_state.plant != farm.river_state.plant:
			return "The fed points should reach the guest."
		if bool(copy.river_state.plant.panel.ok) or float(copy.river_state.plant.panel.points["20"]) != 80.0:
			return "The guest should see the panel's wrong reading."
		if _works(guest, &"plant_set_range", [60]) != "" or float(farm.river_secret.plant.urv) != 60.0:
			return "The guest should set the panel range through the host."
		_walk(gid, WaterPlant.TANK_AT)
		if _works(guest, &"plant_dip", []) != "" or _works(guest, &"plant_zero_level", []) != "":
			return "The guest should dip and zero the tank through the host."
		answer = _ask(guest, &"plant_deliver", ["farm", 10])
		if not answer is Dictionary or answer.ok or answer.line != WaterPlant.line("not_running"):
			return "A plant that isn't running should refuse the guest's delivery."
		if not copy.river_secret.is_empty():
			return "The guest holds the river secret."
		var snapshot: String = var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))
		if snapshot.contains("river_secret") or snapshot.contains("\"clog\"") or snapshot.contains("\"urv\""):
			return "The plant secret is present in sync."
		_same(guest)
		if WaterPlant.view(copy).plant != WaterPlant.view(farm).plant or WaterPlant.view(copy).running:
			return "The guest should see the same plant as the host."
		return ""
	)


func test_guest_direct_calls_are_refused() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		RiverPump.wake(farm)
		_same(guest)
		var before: Dictionary = copy.river_state.duplicate(true)
		FarmCommands.guest = true
		var me: String = copy.local_player_id
		var refused: Array[Dictionary] = [copy.plant_filter_check(me), copy.plant_filter_service(me), copy.plant_feed(4, me),
			copy.plant_set_range(60, me), copy.plant_dip(me), copy.plant_zero_level(me), copy.plant_balance(me), copy.plant_deliver("farm", 10, me)]
		WaterPlant.day_started(copy)
		FarmCommands.guest = false
		for i: int in refused.size():
			if refused[i].ok or refused[i].line != WaterPlant.line("not_host"):
				return "A guest's direct call %d should be refused: %s" % [i, refused[i].line]
		if copy.river_state != before:
			return "A guest's direct calls should change nothing."
		return ""
	)


func test_guest_sends_and_sells_plant_water_through_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		RiverPump.wake(farm)
		# A proved pump (as a finished 389 job leaves it) and a plant whose four checks passed.
		var test: Dictionary = {"ref": [62.5, 125.0, 187.5], "dial": [62.5, 125.0, 187.5], "ok": true}
		var state: Dictionary = farm.river_state
		state.on = true
		state.speed = 15
		state.tests = {"before": test.duplicate(true), "after": test.duplicate(true)}
		state.proof = {"seconds": 180.0, "tare_kg": 20.0, "gross_kg": 110.0, "meter_l": 90.0, "spilled": false, "ok": true, "error_pct": 0.0}
		RiverPump._settle(farm)
		farm.river_secret["plant"] = {"clog": 0.04, "stuck": false, "urv": 60.0, "gain": 0.0, "tank": 250.0, "dir": 1}
		var plant: Dictionary = state.plant
		plant.filter.ok = true
		plant.panel.ok = true
		plant.level.ok = true
		plant.balance = {"in": 100.0, "clean": 70.0, "waste": 30.0, "gap": 0.0, "ok": true}
		WaterPlant._settle(farm)
		if not WaterPlant.running(farm):
			return "The host's plant should run for this test."
		farm.cistern_liters = 0.0
		_walk(gid, WaterPlant.TANK_AT)
		if _works(guest, &"plant_deliver", ["farm", 40]) != "":
			return "The guest could not send plant water to the farm through the host."
		if farm.cistern_liters != 40.0 or float(farm.river_state.plant.sent) != 40.0:
			return "The host's cistern should hold the 40 L sent: %s L, sent %s." % [farm.cistern_liters, farm.river_state.plant.sent]
		var credits: int = farm.credits
		if _works(guest, &"plant_deliver", ["colony", 30]) != "":
			return "The guest could not sell plant water to the colony through the host."
		if farm.credits != credits + 15 or float(farm.river_state.plant.sold) != 30.0:
			return "Selling 30 L should pay the farm 15 credits: %s -> %s." % [credits, farm.credits]
		if not _same(guest) or copy.river_state.plant.sent != 40.0 or copy.river_state.plant.sold != 30.0:
			return "The guest should see what was sent and sold."
		if not copy.river_secret.is_empty():
			return "The guest holds the river secret."
		return ""
	)
