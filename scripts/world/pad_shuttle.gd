class_name PadShuttle
extends Node3D
## The shuttle parked on the farm's Landing Field slab (slice 413): the same ship as at the
## hubs, drawn smaller to fit and with no collision, so nothing on the farm can be blocked by
## it. It sits beside `LandingDressing`, not in it (that frees what it holds when it builds).
##
## Only a show, worked out on each player's own screen: it hovers up while somebody is on the
## slab, leaves when another player's trip starts and comes back a little later, is gone while
## the export rocket uses the slab, and lands when this player comes home. This player's own
## take-off is SceneSwitcher's (`fly_out`).
## Every number is a [PLACEHOLDER].

## SceneSwitcher finds the farm's shuttle by this group.
const GROUP: StringName = &"pad_shuttle"
const SCALE: float = 0.7
## How high it hovers out of the way, and how long the slab must be clear before it settles.
const HOVER_M: float = 5.0
const CLEAR_S: float = 1.2
## How far past the slab's edge somebody counts as on it. A rover is bigger and faster; one at
## the terminal, and the spot a traveller comes home to, must both be outside.
const WALKER_NEAR_M: float = 1.0
const ROVER_NEAR_M: float = 2.0
## How long it is gone with somebody else.
const AWAY_S: float = 12.0
## The export rocket comes straight down on the slab, faster than the ship can climb: leaving
## for it, the ship also slides off nose first, this far by the end of the take-off.
const ASIDE_M: float = 28.0
## From this high up it slides at full speed at once; from the ground it eases into it.
const IN_THE_AIR_M: float = 4.0
const LOOK_S: float = 0.1

var landing: LandingDressing
var walkers: FarmWalkers
## () -> Array of every RoverController on this farm.
var rovers: Callable
## The export rocket that lands on this same slab, or null.
var launch: ExportLaunch

var ship: ShuttleModel
var _look_s: float = 0.0
var _clear_s: float = CLEAR_S
var _away_s: float = 0.0
## How far through sliding off for the rocket, 0 to 1.
var _aside: float = 0.0
var _aside_curve: float = 2.0
## Whose trips were running at the last look at them.
var _flyers: Array = []


func _ready() -> void:
	name = "PadShuttle"
	add_to_group(GROUP)
	scale = Vector3.ONE * SCALE
	ship = ShuttleModel.add(self, Vector3.ZERO, MoonLook.PHOBOS_HULL, MoonLook.PHOBOS_WING, false)
	ship.door_rest_m = ShuttleModel.DOOR_REST_FARM_M
	ship.suit(MoonLook.FARM_PAD)
	_flyers = GameState.shuttle_trips.keys()
	GameState.shuttle_trips_changed.connect(_on_trips_changed)
	_look(0.0)
	if SceneSwitcher.take_flight_inbound():
		ship.land()


## This player's own walker, or null when they are not on foot here.
func rider() -> Node3D:
	return walkers.get_node_or_null(^"Walker") as Node3D if is_instance_valid(walkers) else null


func _process(delta: float) -> void:
	_clear_for_launch(delta)
	_look_s += delta
	if _look_s >= LOOK_S:
		_look(_look_s)
		_look_s = 0.0


## Seats the ship on its pad as it is now (digging near it moves the slab, laid stone hides
## it), and says where it should be: gone, out of the way, or parked.
func _look(passed_s: float) -> void:
	position = landing.deck_now()
	visible = landing.shown()["slab"]
	ship.lit = landing.is_lit()
	ship.follow = rider()
	_away_s -= passed_s
	if ship.is_away():
		if _away_s <= 0.0 and not ship.is_flying() and not is_launching() and not SceneSwitcher.swap_pending():
			ship.land()
		return
	_clear_s = 0.0 if is_slab_busy() else _clear_s + passed_s
	if _clear_s == 0.0:
		ship.hover(HOVER_M / SCALE)
	elif _clear_s >= CLEAR_S and not ship.is_flying():
		ship.hover(0.0)


## True while the export rocket has the slab, from its coming down until it is out of sight.
func is_launching() -> bool:
	return is_instance_valid(launch) and launch.playing()


## Off the slab at once for the export rocket, whatever the ship was doing, and gone until that
## is over (`_look` then lands it). Every frame: the rocket is down in a second and a half.
func _clear_for_launch(delta: float) -> void:
	if is_launching():
		if _aside == 0.0:
			_aside_curve = lerpf(2.0, 1.0, clampf(ship.flyer.position.y / IN_THE_AIR_M, 0.0, 1.0))
		ship.take_off()  # nothing when it is gone already
		_aside = minf(_aside + delta / ShuttleModel.TAKE_OFF_S, 1.0)
	elif _aside == 0.0 or ship.is_flying():
		return
	else:
		_aside = 0.0
	ship.position = ship.nose() * pow(_aside, _aside_curve) * ASIDE_M / SCALE


## True while a walker or a rover is on the slab, or about to be.
func is_slab_busy() -> bool:
	for pose: Array in CoopWalkers.out.values():
		if _is_near(CoopWalkers.spot(pose), WALKER_NEAR_M):
			return true
	if not rovers.is_valid():
		return false
	for rover: RoverController in rovers.call():
		if rover.is_visible_in_tree() and _is_near(rover.global_position, ROVER_NEAR_M):
			return true
	return false


static func _is_near(at: Vector3, margin_m: float) -> bool:
	var off: Vector2 = (Vector2(at.x, at.z) - LandingDressing.SLAB_AT).abs()
	return maxf(off.x, off.y) <= LandingDressing.SLAB_HALF_M + margin_m


## Somebody's trip began or ended. Another player's start takes the ship away for a while;
## this player's own (alone or in the party) is the take-off SceneSwitcher plays.
func _on_trips_changed() -> void:
	var now: Array = GameState.shuttle_trips.keys()
	var left: Array = now.filter(func(id: Variant) -> bool: return not _flyers.has(id))
	_flyers = now
	if left.is_empty() or left.has(GameState.local_player_id):
		return
	_away_s = AWAY_S
	if not ship.is_away():
		ship.take_off()
