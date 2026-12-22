extends "res://tests/coop_farm.gd"
## The river pump over a real connection (slice 389).

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const WD1: String = "reference_gauge"


func test_protocol_and_sync_lists_include_river_pump() -> String:
	if CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		return "The protocol should be %d after slice 394, got %d." % [ProtocolPin.EXPECTED, CoopSession.PROTOCOL]
	if FarmSync.SHOWN_BY.get(&"river_changed") != ["river_state"]:
		return "river_changed should show river_state alone."
	for action: StringName in [&"river_power", &"river_speed", &"river_listen", &"river_test", &"river_trim", &"river_prove", &"river_set_meter"]:
		if not FarmCommands.ACTIONS.has(action) or not WalkersScript.ON_FOOT.has(action):
			return "%s must be an on-foot farm command." % action
	return ""


func test_guest_works_pump_through_host_and_secret_stays_hidden() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		farm.owned_standards[WD1] = 0
		farm.river_secret = {"gauge": "after", "offset": 25.0, "meter": 1.12}
		RiverPump.wake(farm)
		var host_state: Dictionary = farm.river_state.duplicate(true)
		_walk(gid, RiverPump.PUMP_AT + Vector2(RiverPump.REACH_M + 4.0, 0.0))
		var answer: Variant = _ask(guest, &"river_power", [true])
		if not answer is Dictionary or answer.ok or answer.line != RiverPump.line("too_far") or farm.river_state != host_state:
			return "A guest too far away should be refused by the host."
		_walk(gid, RiverPump.PUMP_AT)
		if _works(guest, &"river_power", [true]) != "" or not _same(guest):
			return "The guest could not turn the pump on through the host."
		if copy.river_state.dial_before != farm.river_state.dial_before or copy.river_state.dial_after != farm.river_state.dial_after:
			return "Derived dials should reach the guest."
		if not copy.river_secret.is_empty():
			return "The guest holds the river secret."
		var snapshot: String = var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))
		if snapshot.contains("river_secret") or not snapshot.contains("river_state"):
			return "The river secret is present in sync, or the public state is missing."
		if RiverPump.view(copy).boost_shown != RiverPump.view(farm).boost_shown or RiverPump.view(copy).ready:
			return "The guest should see the same boost as the host."
		return ""
	)


func test_guest_direct_call_is_refused_and_late_join_has_state_only() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		farm.river_secret = {"gauge": "before", "offset": -22.0, "meter": 1.09}
		RiverPump.wake(farm)
		var before: Dictionary = copy.river_state.duplicate(true)
		FarmCommands.guest = true
		var me: String = copy.local_player_id
		var refused: Array[Dictionary] = [copy.river_power(true, me), copy.river_speed(15, me), copy.river_listen(me),
			copy.river_test("before", 90, me), copy.river_trim("before", me), copy.river_prove(120.0, me), copy.river_set_meter(me)]
		FarmCommands.guest = false
		for i: int in refused.size():
			if refused[i].ok or refused[i].line != RiverPump.line("not_host"):
				return "A guest's direct call %d should be refused: %s" % [i, refused[i].line]
		if copy.river_state != before:
			return "A guest's direct calls should change nothing."
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		var seen: GameStateScript = late.commands.state
		if seen.river_state != farm.river_state or not seen.river_secret.is_empty():
			return "A late guest should see state and never the secret."
		# The host's own draw (slice 393), not one written by the test: nothing sent may hold it.
		farm.river_secret = {}
		RiverPump.wake(farm)
		var held: Dictionary = farm.river_secret.duplicate(true)
		held.erase("plant")
		if held.size() != 3:
			return "The host should have drawn a pump secret."
		if _holds(SaveGame.from_bytes(FarmSync.capture(farm), "sync"), held):
			return "The host's drawn values are in what is sent to a guest."
		return ""
	)


## Whether any dictionary inside `value` carries all of the secret's entries. (The salt itself is
## never stored, so there is nothing else to look for.)
func _holds(value: Variant, secret: Dictionary) -> bool:
	if value is Dictionary:
		if secret.keys().all(func(key: String) -> bool: return value.has(key) and typeof(value[key]) == typeof(secret[key]) and value[key] == secret[key]):
			return true
		return (value as Dictionary).values().any(func(each: Variant) -> bool: return _holds(each, secret))
	if value is Array:
		return (value as Array).any(func(each: Variant) -> bool: return _holds(each, secret))
	return false
