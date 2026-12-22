class_name SpiderMood
extends RefCounted
## The Spiders Notice First: a tank's light and lamp show what the climate instruments read, and
## its spider shows how the climate really is. When a bad standard has hidden an instrument's error,
## the display says all is well and the spider sulks (docs/design/story-acts/concept-fable.md).
## A sulk says only "something is wrong": never which instrument, by how much or which way.
## View only: nothing here is saved or sent. Guests have both sensors' errors already.

## How far inside the limit the true errors must be, all of them, before a sulk ends: small
## swings around the limit don't make it twitch. A calibration starts afresh. [PLACEHOLDER]
const LEAVE_AT: float = 0.9
## Seconds to turn away or back. [PLACEHOLDER]
const TURN_S: float = 1.4
## The one small hop of a spider that perks up. [PLACEHOLDER]
const HOP_S: float = 0.5
const HOP_M: float = 0.05

## Each species' sulk. All [PLACEHOLDER].
##   at: where it goes from its usual spot, in metres (+x right, -z to the back wall)
##   turn: degrees off facing the back wall (+ is to its left)
##   size: how small it makes itself
##   says: what a look at it says; no word of damp, dry, warm or cold
const SULKS: Dictionary[String, Dictionary] = {
	"curlyhair": { "at": Vector3(0.08, 0.0, -0.1), "turn": -25.0, "size": Vector3(0.75, 0.55, 0.75),
		"says": "She's facing the wall." },
	"cobalt_sentinel": { "at": Vector3(0.12, 0.0, -0.14), "turn": -40.0, "size": Vector3(0.85, 0.6, 0.85),
		"says": "She's in the back corner and won't look round." },
	"terracotta_knee": { "at": Vector3(0.05, 0.0, -0.1), "turn": -30.0, "size": Vector3(0.72, 0.55, 0.72),
		"says": "She has turned her back and tucked in all eight knees." },
	"rime_carapace_spinner": { "at": Vector3(0.1, 0.0, -0.14), "turn": -35.0, "size": Vector3(0.8, 0.6, 0.8),
		"says": "She's pressed into the corner, very still." },
	"orbital_silk_spinner": { "at": Vector3(0.05, 0.0, -0.1), "turn": 0.0, "size": Vector3(0.7, 0.55, 0.7),
		"says": "She has put down her silk and is studying the back wall." },
	"crystal_weaver": { "at": Vector3(0.05, 0.0, -0.1), "turn": -30.0, "size": Vector3(0.7, 0.5, 0.7),
		"says": "She's folded up small with her back to you." },
}
const ANY_SULK: Dictionary = { "at": Vector3(0.05, 0.0, -0.1), "turn": 0.0, "size": Vector3(0.75, 0.6, 0.75),
	"says": "She's facing the wall." }
## What the display makes of it, after `says`. [PLACEHOLDER]
const DISPLAY_FINE: String = "The display says she's fine."
const DISPLAY_EDGE: String = "The display says she's fine, but only just."
const DISPLAY_OUT: String = "The display agrees with her."
const DISPLAY_TAGGED: String = "The display is tagged out, so it isn't saying."

## The tank: a caught species, or "" for the main terrarium (as Terrarium.species_id).
var tank: String = ""
var sulking: bool = false
var _afresh: bool = true


func _init(p_tank: String = "") -> void:
	tank = p_tank


## Works out the mood again. True if it changed.
func update() -> bool:
	var margin: float = LEAVE_AT if sulking and not _afresh else 1.0
	_afresh = false
	var now: bool = climate_out(tank, margin)
	var changed: bool = now != sulking
	sulking = now
	return changed


## A climate instrument was calibrated: the next update() goes by the plain limit, so nothing
## depends on what this player saw before and a guest agrees with the host.
func start_afresh() -> void:
	_afresh = true


## The dome's climate instruments and how far each may be off for this tank, as [sensor, limit]:
## the MPE for the main terrarium, the species' own tolerance for a caught one, as
## GameState.is_molt_paused() and enclosure_pause_reason() have it. NAN where the data sets none.
static func limits(p_tank: String) -> Array[Array]:
	var out: Array[Array] = []
	for row: Array in [[GameState.THERMOMETER_ID, "ideal_temp_c", "temp_tolerance_c"],
			[GameState.HYGROMETER_ID, "ideal_humidity_pct", "humidity_tolerance_pct"]]:
		if not GameState.is_in_service(row[0]):
			continue
		var sensor: DriftingSensor = GameState.get_sensor(row[0])
		var limit: float = sensor.mpe
		if p_tank != "":
			var species: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, StringName(p_tank))
			var known: bool = species.get(row[1]) != null and species.get(row[2]) != null
			limit = float(species[row[2]]) if known else NAN
		out.append([sensor, limit])
	return out


## Is the true climate outside what this spider stands, at `margin` of the limit? A red tag stops
## the reading, not the weather, so it changes nothing here. A limit nobody has set is no reason to sulk.
static func climate_out(p_tank: String, margin: float = 1.0) -> bool:
	return limits(p_tank).any(func(row: Array) -> bool:
		return not is_nan(row[1]) and absf((row[0] as DriftingSensor).error) > float(row[1]) * margin)


## The band the tank's light shows: the worst that any climate instrument reads, right or wrong.
static func display_band(p_tank: String) -> DriftingSensor.Band:
	var worst: DriftingSensor.Band = DriftingSensor.Band.IN_BAND
	for row: Array in limits(p_tank):
		var sensor: DriftingSensor = row[0]
		var band: DriftingSensor.Band = sensor.get_observed_band()
		if p_tank != "":
			band = (DriftingSensor.Band.IN_BAND if absf(sensor.observed_error) <= float(row[1])
				else DriftingSensor.Band.OUT_OF_TOLERANCE)
		worst = maxi(worst, band) as DriftingSensor.Band
	return worst


static func sulk_of(p_tank: String) -> Dictionary:
	return SULKS.get(String(GameState.dome_species_id) if p_tank == "" else p_tank, ANY_SULK)


## What a look at a sulking spider says, or "" for a content one.
func look_text() -> String:
	if not sulking:
		return ""
	var display: String = {
		DriftingSensor.Band.IN_BAND: DISPLAY_FINE,
		DriftingSensor.Band.GUARDBAND: DISPLAY_EDGE,
		DriftingSensor.Band.OUT_OF_TOLERANCE: DISPLAY_OUT,
	}[display_band(tank)]
	if GameState.climate_tag_reason() != "":
		display = DISPLAY_TAGGED
	return "%s %s" % [sulk_of(tank)["says"], display]
