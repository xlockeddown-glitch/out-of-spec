class_name MineCart
extends RefCounted
## The mine cart: where it runs, how it drives, and what its model decides.

const ID := BuiltWheels.MINE_CART

const MODEL := "res://assets/voxels_cute/mine_cart.glb"
const ICON: Texture2D = preload("res://assets/ui/toolbar/mine cart.png")
const MODEL_SCALE: float = 0.1
const WHEEL_RADIUS_M: float = 0.125
const SEAT_HEIGHT_M: float = 0.4
const GRIP_LEFT := Vector3(-0.208, 0.72, -0.265)
const GRIP_RIGHT := Vector3(0.208, 0.72, -0.265)
## Where the right boot rests. The left one mirrors it.
const FOOT_REST := Vector3(0.171, 0.27, -0.184)

## Enclose the whole cart even while turning in place.
const RADIUS_M: float = 0.65
const PROP_LAYER: int = 1 << 24
## The rover's collision box from above, in its own frame (RoverShape in the zone scenes).
const ROVER_HULL := Rect2(-0.8, -1.2, 1.6, 2.4)
const SPEED_SLACK_MPS: float = 0.15
const TURN_RAD_S: float = 9.0
const SPEED_UP_S: float = 0.5
const COAST_S: float = 0.6
## Held to this share of its pace, the cart has met a wall nearly head on and slows to a nudge.
const BLOCKED_SHARE: float = 0.2
const NUDGE_MPS: float = 2.0

## The end of a rider's zone tag, before CoopWalkers.ZONE_BACK.
const TAG := ":cart"

## Where the mine's solid dressing stands, and how big it is. ColonyMine builds its colliders from
## these, and the host checks a guest's cart against floor_blocks() without building the scene.
const DECOR_TIMBER_AT := Vector3(-1.5, 0.0, 28.2)
const DECOR_STENCIL_AT := Vector3(-4.5, 0.0, 18.9)
const PLAN_SIGN_BACK_M: float = 1.0
const ARCH_SPAN_M: float = 3.0
const ARCH_LEG_Z_M: float = -1.25
const RUBBLE_SCALE: float = 2.2
const RUBBLE_M := Vector3(1.2, 0.7, 1.1)
const STOVE_OFFSET := Vector3(-1.25, 0.0, 0.9)
const STOVE_M := Vector3(0.5, 0.6, 0.5)
const LIFT_BEACON_M := Vector3(0.2, 2.4, 0.2)
const WAY_UP_M := Vector3(0.6, 3.0, 0.6)
const PROP_CRATE_M := Vector3(1.42, 1.0, 1.4)
const FAN_CRATE_M := Vector3(0.8, 0.6, 0.66)
const FAN_M := Vector3(1.0, 1.0, 0.6)
const BOARD_M := Vector3(1.94, 1.7, 0.28)
const STENCIL_M := Vector3(1.65, 1.8, 0.18)

## The host's sweep of a guest's move. A send can cut the corner of a prop the cart went round,
## so between the two places only this much of the body has to clear it.
const SWEEP_RADIUS_M: float = 0.25
const SWEEP_STEP_M: float = 0.1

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
		return "Finish what you're doing first."
	var at: Variant = farm.tunnel_actor(who)
	if at == null or not near_unload(at):
		return "Bring the cart to the landing first."
	return NOTHING if farm.ore_carried_in() <= 0 else ""


## The timber sets standing on a floor, as [at, span, height, turn].
static func timber_sets(depth: int, layout: Dictionary) -> Array:
	if depth <= 0:
		return [[DECOR_TIMBER_AT, 7.8, 3.0, 0.0]]
	var plan: Dictionary = MinePlans.plan_of(layout)
	var sets: Array = []
	if plan.is_empty():
		for z: float in [10.5, -1.5, -10.5]:
			sets.append([Vector3(0.0, 0.0, z), 5.4, 2.9, 0.0])
		return sets
	for area: Rect2i in plan["timber"]:
		sets.append([MinePlans.middle_of(area), 5.4, 2.9, 0.0 if area.size.x > area.size.y else 90.0])
	return sets


## The stencil signs on a floor, as [at, turn].
static func stencils(depth: int, layout: Dictionary) -> Array:
	if depth <= 0:
		return [[DECOR_STENCIL_AT, 0.0]]
	var spots: Array = [[Vector3(9.6, 0.0, 13.5), -90.0]]
	var plan: Dictionary = MinePlans.plan_of(layout)
	if not plan.is_empty():
		# Against the rock on its cell's north side, facing the camera.
		spots.append([TunnelRock.at_in(ZoneDepth._blank(), plan["sign"]) + Vector3(0.0, 0.0, -PLAN_SIGN_BACK_M), 0.0])
	return spots


static func _footprint(at: Vector3, size: Vector3, turned: bool = false) -> Rect2:
	var wide := Vector2(size.z, size.x) if turned else Vector2(size.x, size.z)
	return Rect2(Vector2(at.x, at.z) - wide * 0.5, wide)


## The floor footprint of everything solid on a mine floor, besides the rock.
static func floor_blocks(depth: int, layout: Dictionary, camp_open: bool, lift_repaired: bool) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var post := Vector3(MineLook.TIMBER_FOOT_W, 1.0, MineLook.TIMBER_FOOT_W)
	for timber: Array in timber_sets(depth, layout):
		var half: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(timber[3])) * timber[1] * 0.5
		out.append(_footprint(timber[0] - half, post))
		out.append(_footprint(timber[0] + half, post))
	for spot: Array in stencils(depth, layout):
		out.append(_footprint(spot[0], STENCIL_M, spot[1] != 0.0))
	if depth == 0 or ZoneDepth.has_way_down(depth):
		var hatch: Vector3 = MineDepth.hatch_position() if depth == 0 else ZoneDepth.descent_position(depth, MineDepth.ZONE)
		for side: float in [-0.5, 0.5]:
			out.append(_footprint(hatch + Vector3(side * ZoneDepthProps.HATCH_ARCH_SPAN_M, 0.0, ARCH_LEG_Z_M), post))
	if depth == 0 or ZoneDepth.is_lift_depth(depth, MineDepth.ZONE):
		var lift: Vector3 = ZoneDepth.lift_position(depth)
		out.append(_footprint(lift + LiftBeacon.LIFT_OFFSET, LIFT_BEACON_M))
		out.append(_footprint(lift + ZoneDepthProps.POST_LEFT, Vector3.ONE * ZoneDepthProps.POST_W))
		if lift_repaired:
			out.append(_footprint(lift + ZoneDepthProps.POST_RIGHT, Vector3.ONE * ZoneDepthProps.POST_W))
		else:
			out.append(_footprint(lift + ZoneDepthProps.POST_DOWN, Vector3(ZoneDepthProps.POST_DOWN_W, 1.0, ZoneDepthProps.POST_W)))
	if depth == 0:
		var shaft: Vector3 = MineDepth.hatch_position()
		for z: float in [-MineLook.HEAD_FRAME_HALF_M, MineLook.HEAD_FRAME_HALF_M]:
			for x: float in [-0.5, 0.5]:
				out.append(_footprint(shaft + Vector3(x * MineLook.HEAD_FRAME_SPAN_M, 0.0, z), post))
		out.append(_footprint(TunnelRock.at_in(MineDepth.hub_grid(), MineDepth.WINCH_CELL), CaveHuts.winch_house().get_aabb().size))
		out.append(_footprint(MineDepth.crate_position(), PROP_CRATE_M))
		out.append(_footprint(MineDepth.fan_crate_position(), FAN_CRATE_M))
		out.append(_footprint(MineDepth.sign_position(), BOARD_M))
		if camp_open:
			out.append(_footprint(Camp.position(MineDepth.ZONE), Camp.TENT_M))
			out.append(_footprint(Camp.position(MineDepth.ZONE) + STOVE_OFFSET, STOVE_M))
		return out
	out.append(_footprint(GameState.TUNNEL_EXIT + WayUpBeacon.PAD_OFFSET, WAY_UP_M))
	for fall: Dictionary in layout.get("rockfalls", []):
		var at: Vector3 = MineDepth.rockfall_position(fall)
		if not bool(fall["shored"]):
			out.append(_footprint(at, RUBBLE_M * RUBBLE_SCALE))
			continue
		var across_z: bool = layout.has("plan") and MineDepth.across_of(layout, int(fall["room"])).y != 0
		var leg: Vector3 = (Vector3.BACK if across_z else Vector3.RIGHT) * ARCH_SPAN_M * 0.5
		out.append(_footprint(at - leg, post))
		out.append(_footprint(at + leg, post))
	var pocket: Dictionary = layout.get("bad_air", {})
	if bool(pocket.get("cleared", false)):
		out.append(_footprint(MineDepth.pocket_position(pocket), FAN_M))
	return out


## True if a guest's cart could have driven `from` to `to` past `blocks`. A step away from
## something it already overlaps is let through; `riding` is false on the step that mounts.
static func clear_of(blocks: Array[Rect2], from: Vector3, to: Vector3, end_radius_m: float, riding: bool) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var steps: int = maxi(1, ceili(a.distance_to(b) / SWEEP_STEP_M))
	for block: Rect2 in blocks:
		var before: float = _gap(block, a)
		var after: float = _gap(block, b)
		if after < end_radius_m and not (riding and after >= before - 0.001):
			return false
		if not riding:
			continue
		var least: float = minf(SWEEP_RADIUS_M, minf(before, after))
		for step: int in range(1, steps):
			var at: Vector2 = a.lerp(b, float(step) / steps)
			# Inside the block itself the gap is zero, and nothing may drive through that.
			var gap: float = _gap(block, at)
			if gap < least - 0.001 or (gap <= 0.0 and before > 0.0):
				return false
	return true


static func _gap(block: Rect2, at: Vector2) -> float:
	return at.distance_to(at.clamp(block.position, block.end))
