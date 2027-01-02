class_name RoverFuel
extends RefCounted
## Distance and phone rules for the tractor tank. GameState owns the liters.

## A full tank covers 5 km at base capacity [PLACEHOLDER].
const TANK_L: float = 20.0
const LITERS_PER_M: float = 0.004
## Phone resolution and low-fuel thresholds as fractions of a tank [PLACEHOLDER].
const DISPLAY_STEP_L: float = 0.5
const WARN_BELOW: float = 0.25
const FAIL_BELOW: float = 0.10
## The engine gives about 375 m of notice at base range [PLACEHOLDER].
const COUGH_L: float = 1.5
const RESIDUE: float = 1.0e-6
## A can's capacity and Bram's price [PLACEHOLDER].
const CAN_L: float = 10.0
const CAN_PRICE_CR: int = 30
## Bram's once-a-day kindness can [PLACEHOLDER].
const KIND_CAN_L: float = 4.0
## A full tank has too little useful room below this [PLACEHOLDER].
const POUR_MIN_SPACE_L: float = 0.5
## Kindness only when that player's tractor is under this [PLACEHOLDER].
const KIND_BELOW_L: float = 1.0
## On foot, this close to Bram's bay (horizontal) [PLACEHOLDER].
const BAY_REACH_M: float = 6.0
## A rover counts as in the bay inside this (the pad is 5 m across) [PLACEHOLDER].
const BAY_INSIDE_M: float = 3.6
const OFFER_ACTIONS: Array[StringName] = [&"fuel_can", &"dip_fuel_tank", &"calibrate_fuel_gauge", &"wheel_service"]
const VERB_POUR: String = "Pour fuel"
const VERB_STOW: String = "Stow can"
const VERB_TAKE: String = "Take can"
const OK: int = 0
const WARN: int = 1
const FAIL: int = 2


## Uncapped so a route longer than a tank can still be priced.
static func liters_for(metres: float, capacity: float = 1.0) -> float:
	if not is_finite(metres) or metres <= 0.0:
		return 0.0
	var scale: float = capacity if is_finite(capacity) and capacity > 0.0 else 1.0
	return metres * LITERS_PER_M / scale


static func drained(liters: float, metres: float, capacity: float = 1.0) -> float:
	if not is_finite(metres) or metres <= 0.0:
		return clampf(liters, 0.0, TANK_L)
	var left: float = clampf(liters - liters_for(metres, capacity), 0.0, TANK_L)
	return 0.0 if left < RESIDUE else left


static func is_empty(liters: float) -> bool:
	return liters <= 0.0


static func text(liters: float) -> String:
	return SP811.number(liters, 1) + " L"


static func shown_liters(liters: float) -> float:
	return snappedf(liters, DISPLAY_STEP_L)


static func band(liters: float) -> int:
	if liters < FAIL_BELOW * TANK_L:
		return FAIL
	return WARN if liters < WARN_BELOW * TANK_L else OK


## The two tank actions never share a key or replace the can verb.
static func gauge_verb(tank: Dictionary, action: StringName) -> Dictionary:
	if tank.is_empty():
		return {}
	var verb: String = "Dip the tank" if action == &"dip_fuel_tank" else "Calibrate fuel gauge"
	if action == &"calibrate_fuel_gauge" and Controls.shown_pad():
		verb = "Calibrate the fuel gauge"
	return {"at": tank["at"], "action": action, "verb": verb, "rover_id": tank.rover_id}


static func verb_buy(price: int = CAN_PRICE_CR) -> String:
	return "Buy fuel can (%d CR)" % price if price > 0 else "Take the free fuel can"


static func make_can() -> ModelSlot:
	var can := ModelSlot.new()
	can.name = "FuelCan"
	can.model_path = "res://assets/voxels/fuel_can.glb"
	can.model_scale = 0.05
	return can


static func holding(liters: float) -> bool:
	return is_finite(liters) and liters > RESIDUE


## Pours min(space, can). Dust left under RESIDUE goes into the tank when it fits,
## so tank + can is unchanged and nothing is created.
static func pour_into(tank: float, can: float) -> Dictionary:
	var safe_tank: float = tank if is_finite(tank) else 0.0
	var safe_can: float = can if is_finite(can) else 0.0
	var room: float = TANK_L - safe_tank
	if room < POUR_MIN_SPACE_L or safe_can <= RESIDUE:
		return {"ok": false, "tank": safe_tank, "can": safe_can}
	var poured: float = minf(room, safe_can)
	var left: float = safe_can - poured
	var filled: float = safe_tank + poured
	if left > 0.0 and left < RESIDUE and filled + left <= TANK_L:
		filled += left
		left = 0.0
	return {"ok": true, "tank": filled, "can": left}


## Phone fuel row. with_can appends a rack can without changing the liter text.
static func fuel_row(liters: float, with_can: bool = false) -> String:
	var row: String = "FUEL  " + text(shown_liters(liters))
	if is_empty(liters):
		row += "  EMPTY"
	if with_can:
		row += " +CAN"
	return row


## One instance per view. The host keeps the real dip. A guest can also see
## a change of day or fuel before asking the host to use a dip.
var dipped: String = ""
## The tank _liters and _day belong to, kept after the player walks off.
var _known: String = ""
var _player: String = ""
var _liters: float
var _day: int
var generation: int = 0


func reset() -> void:
	generation += 1
	dipped = ""
	_known = ""


func remember(rid: String, day: int = GameClock.get_day_index()) -> void:
	_player = GameState.local_player_id
	dipped = rid
	_known = rid
	_liters = GameState.rover_fuel_liters(rid)
	_day = day
	# The guest sees its own confirmed dip. The host still checks the tank on every request.
	if FarmCommands.guest and GameState._fuel_dips.get(GameState._tank_id(rid), -1) != day:
		GameState._fuel_dips[GameState._tank_id(rid)] = day
		GameState.fuel_changed.emit()


func forget(rid: String) -> void:
	dipped = ""
	_known = ""
	if FarmCommands.guest:
		GameState._fuel_dips.erase(GameState._tank_id(rid))
		GameState.fuel_changed.emit()


## During a Long Recal any dip made today still counts after a walk or a scene change.
func _recall_dip(rid: String) -> void:
	if GameState._fuel_dips.get(GameState._tank_id(rid), -1) != GameClock.get_day_index():
		dipped = ""
	elif _known != rid or _day != GameClock.get_day_index() or _player != GameState.local_player_id:
		remember(rid)
	else:
		dipped = rid


## What follows the first offer's words when there are more of them: how many, and where they are.
static func more_text(offers: int) -> String:
	if offers < 2:
		return ""
	return "  +%d more [%s]" % [offers - 1, ActionsMenuUI.CHORD_TEXT if Controls.shown_pad() else Controls.prompt(&"open_actions")]


## Both the prompt and HERE use this order. Keep refusals readable after the live choices.
func here_actions(tank: Dictionary, can: Dictionary, wheels: Dictionary = {}) -> Array[Dictionary]:
	var rid: String = tank.get("rover_id", "")
	if rid != "" and RecoveryChain.is_running(GameState):
		_recall_dip(rid)
	elif rid != dipped or _player != GameState.local_player_id:
		dipped = ""
	if rid == "" and can.is_empty() and wheels.is_empty():
		return []
	var low: bool = rid != "" and band(GameState.rover_fuel_liters(rid)) != OK
	var due: bool = not wheels.is_empty() and GameState.wheels_due()
	var rows: Array[Dictionary] = []
	if dipped != "":
		rows.append(gauge_verb(tank, &"calibrate_fuel_gauge"))
	if low and not can.is_empty():
		rows.append(can)
	if due:
		rows.append(wheels)
	if rid != "":
		rows.append(gauge_verb(tank, &"dip_fuel_tank"))
	if not low and not can.is_empty():
		rows.append(can)
	if not due and not wheels.is_empty():
		rows.append(wheels)
	var blocked: Array[Dictionary] = []
	for row: Dictionary in rows:
		row.player = GameState.local_player_id
		# A fresh plan already checked reach, hands, rack and room in the tank.
		var why: String = problem(row, true)
		if why != "":
			row.reason = why
			blocked.append(row)
	for row: Dictionary in blocked:
		rows.erase(row)
	rows.append_array(blocked)
	return rows


## Recheck the named rover, even if a different one is now nearer.
func problem(row: Dictionary, fresh: bool = false) -> String:
	var who: String = GameState.local_player_id
	var rid: String = row.get("rover_id", "")
	if row.player != who:
		return "That was another player's choice."
	match row.action:
		&"dip_fuel_tank":
			return GameState.dip_problem(rid, who)
		&"calibrate_fuel_gauge":
			var why: String = GameState.gauge_problem(rid, who)
			if why != "":
				return why
			if FarmCommands.guest and (_day != GameClock.get_day_index() or _liters != GameState.rover_fuel_liters(rid)):
				return GameState.DIP_FIRST
			return GameState._calibration_refusal(GameState.FUEL_GAUGE_ID, GameState.local_player_id, false, true).get("reason", "")
		&"wheel_service":
			if fresh:
				return ""
			var why: String = GameState.tractor_problem(rid, who)
			if why != "":
				return why
			if GameState.tractor_offer(rid) != row.verb:
				return "The wheel setup changed."
		&"fuel_can":
			if row.plan.action == &"buy_fuel_can":
				return GameState.buy_can_problem(who)
			if fresh:
				return ""
			var pour: bool = row.plan.action == &"pour_fuel"
			if pour:
				var why: String = GameState.pour_problem(rid, who)
				if why != "":
					return why
			elif not GameState.fuel_actor_near(GameState.local_player_id, rid):
				return "Stand on foot beside the rover to stow its can." if row.plan.action == &"stow_fuel_can" else "Stand on foot beside the rover to take its can."
			if GameState.fuel_can_at(who, rid, not pour).get("action") != row.plan.action:
				return "No fuel can in reach."
	return ""


static func can_verb(plan: Dictionary) -> Dictionary:
	if plan.is_empty():
		return {}
	# A buy carries the price shown, not a rover.
	var rid: String = "" if plan.action == &"buy_fuel_can" or plan.args.is_empty() else plan.args[0]
	return {"at": plan.at, "verb": plan.verb, "action": &"fuel_can", "plan": plan, "rover_id": rid}
