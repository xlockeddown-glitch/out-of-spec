class_name MineCart
extends RefCounted
## The mine cart: where it runs, how it drives, and what its model decides. The model and the
## icon are the ATV's until the cart has its own.

const ID := BuiltWheels.MINE_CART

const MODEL := "res://assets/voxels_cute/atv.glb"
const ICON: Texture2D = preload("res://assets/ui/toolbar/atv.png")
const MODEL_SCALE: float = 0.07
const WHEEL_RADIUS_M: float = 0.15
const SEAT_HEIGHT_M: float = 0.385
const GRIP_LEFT := Vector3(-0.196, 0.63, -0.28)
const GRIP_RIGHT := Vector3(0.196, 0.63, -0.28)
## Where the right boot rests. The left one mirrors it.
const FOOT_REST := Vector3(0.245, 0.175, -0.07)

## Enclose the corners of the stand-in even while turning in place.
const RADIUS_M: float = 0.65
const PROP_LAYER: int = 1 << 24
const SPEED_SLACK_MPS: float = 0.15
const TURN_RAD_S: float = 9.0
const SPEED_UP_S: float = 0.5
const COAST_S: float = 0.6
## Held to this share of its pace, the cart has met a wall nearly head on and slows to a nudge.
const BLOCKED_SHARE: float = 0.2
const NUDGE_MPS: float = 2.0

## The end of a rider's zone tag, before CoopWalkers.ZONE_BACK.
const TAG := ":cart"

## Ore is unloaded this near the middle of the landing, on every level.
const UNLOAD_REACH_M: float = 4.0
const NO_CART := "Build a mine cart at Bram's first."
const NOTHING := "No new ore to unload."

## What the rider gets off for, besides what CoopWalkers.ZONE_ACTIONS lists for the mine.
const HANDS: Array[StringName] = [&"mine_start", &"wobble_start", &"take_fuel_can", &"dip_fuel_tank", &"calibrate_fuel_gauge", &"get_into_rover", &"go_to_bed", &"marble_start"]
const FROM_THE_SEAT: Array[StringName] = [&"set_rover_lights", &"unload_mine_cart"]


## On foot in the mine's own tunnels, not in a crawlspace.
static func here(walkers: Node, who: String) -> bool:
	return walkers.is_in_zone(who, MineDepth.ZONE) and not walkers.is_in_area(who) and walkers.beside_rover(who)


static func riding(walkers: Node, who: String) -> bool:
	return walkers.rolling.get(who, "") == ID


## Why the cart can't be ridden from here, or "". Busy hands are the caller's to check.
static func place_problem(walkers: Node, who: String) -> String:
	if here(walkers, who):
		return ""
	if walkers.is_in_area(who):
		return "Too tight for the mine cart in here."
	return "The mine cart only runs in the Abandoned Colony Mine."


static func needs_hands(action: StringName) -> bool:
	return action not in FROM_THE_SEAT and (action in HANDS or action in CoopWalkers.ZONE_ACTIONS[MineDepth.ZONE] \
			or CaveJobs.is_action(action, "start"))


## Top speed. Calibration adds a little.
static func top_mps(farm: Node, who: String) -> float:
	var pair: Array = farm.built_rides.get(who, {}).get(ID, [0, 0.0])
	return BuiltWheels.RIDES[ID].tops[pair[0]]


## The pace after `delta` seconds of pushing (0 to 1) toward `top`.
static func coast(pace: float, top: float, push: float, delta: float) -> float:
	var goal: float = top * push
	return move_toward(pace, goal, top / (SPEED_UP_S if pace < goal else COAST_S) * delta)


static func tagged(tag: String, on: bool) -> String:
	return tag + TAG if on else tag


## True for a rider's zone tag, with or without the host's correction mark.
static func is_tag(tag: String) -> bool:
	return tag.begins_with("%s:%s:" % [CoopWalkers.ZONE_TAG, MineDepth.ZONE]) \
			and tag.trim_suffix(CoopWalkers.ZONE_BACK).ends_with(TAG)


## The same tag as a walker's.
static func plain(tag: String) -> String:
	var back: String = CoopWalkers.ZONE_BACK if tag.ends_with(CoopWalkers.ZONE_BACK) else ""
	return tag.trim_suffix(back).trim_suffix(TAG) + back


static func unload_position() -> Vector3:
	return TunnelRock.at_in(MineDepth.hub_grid(), ZoneDepth.START_CELL)


## Mine dressing only blocks the cart. Ordinary walkers and rovers keep their masks.
static func obstacle(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = TunnelWalker.prop_box(parent, at + Vector3.UP * size.y * 0.5, size)
	body.collision_layer = PROP_LAYER
	return body


static func near_unload(at: Vector3) -> bool:
	var there: Vector3 = unload_position()
	return Vector2(there.x - at.x, there.z - at.z).length() <= UNLOAD_REACH_M


## Why `who` can't unload the trip's ore here, or "".
static func unload_problem(farm: Node, walkers: Node, who: String) -> String:
	if not FirstWheels.owns(farm.rides, who, ID):
		return NO_CART
	walkers.prune_zone()
	if not here(walkers, who):
		return "Unload on foot at the mine's landing."
	if walkers.hands_busy(who) or walkers.finders.has(who):
		return "Free your hands first."
	var at: Variant = farm.tunnel_actor(who)
	if at == null or not near_unload(at):
		return "Bring the cart to the landing first."
	return NOTHING if farm.ore_carried_in() <= 0 else ""
