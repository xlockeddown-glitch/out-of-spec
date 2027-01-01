class_name FarmTools
extends RefCounted
## Why the driver of a cart could not get out to use a tool.
signal seat_refused(why: String)
## Slot numbers stay put even when the farm hasn't found any blocks yet.
enum Tool { HANDS = 1, PROBE, SEEDS, CHECK, STACK, SURVEY, BOARD = 7, SCOOTER = 8, ELECTRIC = 9, TRAIL = 10, ATV = 11, SHOVEL = 12, MOTORCYCLE = 13, MINE_CART = 14 }
const NAMES: Dictionary[Tool, String] = {
	Tool.HANDS: "Hands", Tool.PROBE: "Probe", Tool.SEEDS: "Seeds",
	Tool.CHECK: "Check", Tool.STACK: "Stack", Tool.SURVEY: "Survey",
	Tool.BOARD: "Board", Tool.SCOOTER: "Scooter", Tool.ELECTRIC: "Electric", Tool.TRAIL: "Trail board", Tool.ATV: "ATV",
	Tool.SHOVEL: "Shovel",
	# "Motorcycle" is too wide for a tile.
	Tool.MOTORCYCLE: "Sidecar",
	Tool.MINE_CART: "Mine cart",
}
const RIDES: Dictionary[Tool, String] = {
	Tool.BOARD: FirstWheels.BOARD, Tool.SCOOTER: FirstWheels.SCOOTER, Tool.ELECTRIC: FirstWheels.ELECTRIC, Tool.TRAIL: FirstWheels.TRAIL, Tool.ATV: FirstWheels.ATV,
	Tool.MOTORCYCLE: FirstWheels.MOTORCYCLE, Tool.MINE_CART: FirstWheels.MINE_CART,
}
const SHORTCUTS: Dictionary[StringName, Tool] = {
	&"cycle_seed": Tool.SEEDS, &"check_block": Tool.CHECK,
	&"block_stack": Tool.STACK, &"survey": Tool.SURVEY,
}

## Survive a trip through the dome. Each local player remembers both ways of getting around.
static var _players: Dictionary[String, FarmTools] = {}
var slots: Array[Tool] = []
var _driving: bool
var _picked: Dictionary[bool, Tool] = {}
var _seen: Array[Tool] = []
var _blocks: int = -1
var _walking: bool
## On foot in the Colony Mine, where the only tools are Hands and the mine cart.
var _mining: bool
var _rides: Array[Tool] = []
var _probe: bool
var crop: String


static func for_player(who: String) -> FarmTools:
	if not _players.has(who):
		if _players.is_empty():
			GameState.farm_loaded.connect(_forget, CONNECT_ONE_SHOT)
		_players[who] = FarmTools.new()
	return _players[who]


static func _forget() -> void:
	_players.clear()


## Only announce acquisitions, never the return of the tractor tools on getting in.
func refresh(driving: bool) -> Array[Tool]:
	var added: Array[Tool] = []
	var probe: bool = GameState.is_in_service(GameState.SOIL_PROBE_ID)
	var blocks: int = mini(GameState.found_blocks.size(), GaugeStack.MIN_BLOCKS)
	var seed: String = GameState.current_seed()
	var who: String = GameState.local_player_id
	var walking: bool = not driving and CoopWalkers.on_farm(who)
	var mining: bool = not driving and MineCart.here(CoopWalkers, who)
	var rides: Array[Tool] = []
	for tool: Tool in RIDES:
		if (mining if tool == Tool.MINE_CART else walking) and FirstWheels.owns(GameState.rides, who, RIDES[tool]):
			rides.append(tool)
	if _mining and not mining and picked() == Tool.MINE_CART:
		_picked.erase(false)  # of no use up on the farm
	if _walking == walking and _mining == mining and _blocks == blocks and _probe == probe and _driving == driving and crop == seed and _rides == rides:
		return added
	_walking = walking
	_mining = mining
	_rides = rides
	_blocks = blocks
	_probe = probe
	_driving = driving
	crop = seed
	var owned: Array[Tool] = [Tool.HANDS]
	if probe and not mining:
		owned.append(Tool.PROBE)
	slots = owned.duplicate()
	slots.append_array(rides)
	if walking:
		slots.append(Tool.SHOVEL)
	if crop != "":
		owned.append(Tool.SEEDS)
	if blocks > 0:
		owned.append(Tool.CHECK)
	if blocks >= GaugeStack.MIN_BLOCKS:
		owned.append(Tool.STACK)
	owned.append(Tool.SURVEY)
	if driving:
		slots = owned
	if _seen.is_empty():
		_seen = owned.duplicate()
		_seen.append(Tool.SHOVEL)
		# A ride from an earlier visit is no news, even if the farm opens in the cab.
		for tool: Tool in RIDES:
			if FirstWheels.owns(GameState.rides, who, RIDES[tool]):
				_seen.append(tool)
	for tool: Tool in slots:
		if not _seen.has(tool):
			added.append(tool)
			_seen.append(tool)
	return added


func picked() -> Tool:
	var tool: Tool = _picked.get(_driving, Tool.HANDS)
	if slots.has(tool):
		return tool
	# A tool that is gone is forgotten, so it does not jump back when it returns.
	_picked.erase(_driving)
	return Tool.HANDS


func pick(number: int) -> bool:
	if not slots.has(number):
		return false
	if not _driving and CoopWalkers.driving.has(GameState.local_player_id):
		_leave_seat()
		return false
	if not _driving and number != picked():
		CoopWalkers.step_off(GameState.local_player_id)
	_picked[_driving] = number as Tool
	return true


func _leave_seat() -> void:
	if CoopWalkers.asking:
		return
	CoopWalkers.asking = true
	var why: String = await FarmCommands.request(&"drive_cart", ["cart_" + GameState.local_player_id, false])
	CoopWalkers.asking = false
	if why == "":
		CoopWalkers.got_out_of_cart()
	else:
		seat_refused.emit(why)


func step(direction: int) -> void:
	if not slots.is_empty():
		pick(slots[posmod(slots.find(picked()) + direction, slots.size())])


## The farm owns every existing interact prompt. Hands leaves its fallbacks alone too.
func for_press(target: Dictionary) -> Tool:
	if target.get("action") == &"interact":
		return Tool.HANDS
	return picked()


static func seed_count(seed: String) -> int:
	var trunk: Dictionary = GameState.elevator_state
	return ElevatorLasts.seeds_left(trunk) if ElevatorLasts.paid_for(trunk, seed) else 0


## When the credits for `seed` go: as each one is planted, unless the elevator has paid for them.
static func seed_price_line(seed: String) -> String:
	var left: int = seed_count(seed)
	if left > 0:
		return "Seeds already paid for: %s." % SP811.integer(left)
	return "You pay %s CR for each seed when you plant it." % SP811.integer(GameState.seed_cost(seed))


static func problem(tool: Tool, cell: Vector3i, stopped: bool, instrument: String) -> String:
	if tool in RIDES:
		var who: String = GameState.local_player_id
		var outside: bool = CoopWalkers.is_out_on_farm(who) or MineCart.here(CoopWalkers, who)
		return CoopWalkers.ride_problem(who, RIDES[tool]) if outside and not CoopWalkers.rolling.has(who) else ""
	match tool:
		Tool.SHOVEL:
			# Picking the shovel steps off a board first.
			if not CoopWalkers.rolling.has(GameState.local_player_id):
				return CoopWalkers.shovel_problem(GameState.local_player_id)
		Tool.PROBE:
			if GameState.is_tagged(GameState.SOIL_PROBE_ID):
				return "Probe tagged out"
		Tool.SEEDS:
			var why: String = GameState.field_problem(cell)
			if why != "":
				return why
			if not GameState.tilled_cells.has(cell):
				return "Needs tilled soil"
			if GameState.plantings.has(cell):
				return "Already planted"
		Tool.CHECK, Tool.STACK, Tool.SURVEY:
			if not stopped:
				return RoverController.STOP_FIRST
			if tool == Tool.CHECK and GameState.is_tagged(instrument):
				return "Instrument tagged out"
			if tool == Tool.SURVEY and GameState.is_tagged(GameState.STEERING_ID):
				return "Steering tagged out"
	return ""
