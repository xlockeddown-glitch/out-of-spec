class_name VentSpider
extends Node3D
## The wild Basalt Thermal-Vent: some days she sits on the rim of one vent on the lowest level that
## has any, in the vent's cool half, while the rock is still warm. When its grate starts to glow
## again she goes down, and is back in the next cool half. This node shows her. The rules are pure:
## the farm's seed, the day and the clock, so host, guest and a loaded farm agree with nothing sent.
## Every number and word here is a [PLACEHOLDER].

const SPECIES: String = "basalt_thermal_vent"
## The lowest of ZoneHazards.VENT_DEPTHS.
const DEPTH: int = 3
## The lab gate she waits for: the story keeps her for Act IV.
const GATE: String = "accredited_jobs"
## She is out one day in each run of this many, so never more than twice this less one apart.
const RUN_DAYS: int = 3
const DAY_TAG: int = 340
const VENT_TAG: int = 341
## How near the rover comes before the phone says how she is caught, and how far the cup reaches.
const SEES_M: float = 8.0
const REACH_M: float = 4.0
## What the cup's thermometer can show, in °C (its transmitter's range).
const CUP_MIN_C: float = 0.0
const CUP_MAX_C: float = 50.0

const WORDS: Dictionary = {
	"rules": "VENT SPIDER: She sits on this vent's rim in its cool half, until the grate glows again. Stop beside the vent, not on it. The cup goes by temperature.",
	"reach": "VENT SPIDER: in reach for %d min. Press %s for the catch cup.",
	"gone": "VENT SPIDER: The vent is warming, and she went down. She is back in its next cool half.",
	"caught": "VENT SPIDER: caught. She goes to her tank in the dome.",
	"lost": "VENT SPIDER: The cup was too %s. She went down the vent, and stays there until another day.",
	"doubt": " The thermometer read %s °C. Was it right?",
	"tank": "In tolerance is not enough for her. Check both dials early",
	"no_thermometer": "The cup needs the dome thermometer. ",
	"resin": "RESIN: One spool of it wraps the rover's pack against vent heat. Park in the Lava Tubes, away from the signs and the finds, to do it.",
	"wrap": "RESIN: press %s to wrap the pack. It takes one spool, and a vent's heat no longer speeds up its drift.",
	"wrapped": "PACK: wrapped in resin. A vent's heat no longer speeds up its drift.",
	"held": "HEAT: the vent's blast reached the pack, and the resin held. Nothing drifts faster for it.",
}

## So she reads from the farm camera, on the rim toward it, turned to the grate.
const SIZE: float = 4.65
const RIM := Vector3(0.75, 0.12, 1.0)
const FACING: float = 0.5
## Clear the whole back and its fur, still taking half a second.
const SUNK_M: float = 0.96
const MOVE_MPS: float = SUNK_M / 0.5

## The last answer of vent_on(), which otherwise draws a whole floor.
static var _known_key: String = ""
static var _known: Dictionary = {}

## How far down the vent she is, in metres.
var _sunk_m: float = 0.0


# --- The rules -------------------------------------------------------------------

## Whether `day` is one of hers. No saved random number is drawn, so nothing else shifts.
static func day_is_hers(world_seed: int, day: int) -> bool:
	var run: int = floori(day / float(RUN_DAYS))
	return posmod(day, RUN_DAYS) == ZoneDepth.draw(ZoneDepth.stream(world_seed, ZoneHazards.ZONE, DEPTH, run), DAY_TAG, RUN_DAYS)


## The vent she keeps to on `day`: { "id", "cell", "phase" } as ZoneHazards has it, and "at", its
## middle. {} on a day that is not hers.
static func vent_on(world_seed: int, day: int) -> Dictionary:
	var key: String = "%d:%d" % [world_seed, day]
	if key != _known_key:
		_known_key = key
		_known = {}
		var vents: Array = ZoneHazards.vents_for(world_seed, ZoneHazards.ZONE, DEPTH, day) if day_is_hers(world_seed, day) else []
		if not vents.is_empty():
			_known = vents[ZoneDepth.draw(ZoneDepth.stream(world_seed, ZoneHazards.ZONE, DEPTH, day), VENT_TAG, vents.size())].duplicate()
			_known["at"] = TunnelRock.at_in(ZoneDepth.layout(world_seed, ZoneHazards.ZONE, DEPTH, day)["grid"], _known["cell"])
	return _known


## Game minutes until she goes down, or 0 while she is below.
static func minutes_up(vent: Dictionary, elapsed_days: float) -> int:
	if vent.is_empty() or ZoneHazards.is_hot(vent, elapsed_days):
		return 0
	return maxi(ZoneHazards.minutes_left(vent, elapsed_days) - ZoneHazards.WARN_MINUTES, 0)


## The rover beside her vent, not on it.
static func reaches(vent: Dictionary, at: Vector3) -> bool:
	return not vent.is_empty() and at.distance_to(vent["at"]) <= REACH_M and ZoneHazards.cell_of(at) != vent["cell"]


# --- What is seen ----------------------------------------------------------------

func _ready() -> void:
	var look := PlushSpider.make(SPECIES)
	look.scale *= SIZE
	look.rotation.y = FACING
	add_child(look)
	_move(INF)


func _process(delta: float) -> void:
	_move(INF if GameSettings.reduced_effects() else MOVE_MPS * delta)


## Up on the rim, or down out of sight, by no more than `most_m`.
func _move(most_m: float) -> void:
	_sunk_m = move_toward(_sunk_m, 0.0 if GameState.vent_spider_minutes() > 0 else SUNK_M, most_m)
	visible = _sunk_m < SUNK_M
	# Her vent's place, and not GameState's: it is the same when she has just been caught.
	var vent: Dictionary = vent_on(GameState.world_seed, GameClock.get_day_index())
	position = vent.get("at", Vector3.ZERO) + RIM + Vector3.DOWN * _sunk_m
