class_name TagOut
extends RefCounted
## Tag Out (story acts, slice 410): a red DO NOT USE tag on one of the farm's instruments.
##
## A tagged instrument counts as zero in Drift Exposure, and everything that reads it waits
## until the tag is off. GameState.tagged_instruments holds the ids (saved and synced); this
## has the words, and what waits for each instrument.
##
## Nothing here reads a sensor's error or band. A refusal for a tag comes before any check
## that does, so a tag can never tell a player that something has drifted.
##
## A traceable calibration lifts the tag, and so does a standard's return from OIRM. Zeroing
## the steering from afar does not: it is untraceable.

const TAG: String = "DO NOT USE"
## Shown where a tagged instrument's number would be.
const NO_READING: String = "--"
## What a player reads before and after tagging it: what waits, and that it comes back.
## Robot sensors are listed by their model [PLACEHOLDER wording].
const STOPS: Dictionary = {
	"hygrometer": "Spiders stop making webs, in the dome and in every tank. No Sentinel can be caught. You can't start a pairing, and one that has started carries on without readings. The spiders are safe, and they carry on when the tag is off.",
	"terrarium_thermometer": "Spiders stop making webs, in the dome and in every tank. No Thermal-Vent spider can be caught. You can't start a pairing, and one that has started carries on without readings. The spiders are safe, and they carry on when the tag is off. The Larder cannot use it as a reference.",
	"dome_pressure": "You can't run a pressure hold on the dome door. The Larder cannot use it as a reference.",
	"rover_steering_encoder": "You can't survey for ore or lay out claim lines. The heading readout goes blank. The rover still drives, and still pulls to one side if it did before.",
	"rover_tire_pressure": "You can't read the tire pressure, and the audit skips its tire check. The rover still drives.",
	"relay_dish_azimuth": "The autopilot waits out flare days, even with a relay spool. Other days are as usual.",
	"relay_timebase": "You can't weigh belt samples, because there is nothing to time the swing with.",
	"soil_probe": "You get no soil readings. The farm stops watering, so CROPS STOP GROWING until the tag is off. No crop is lost or marked down for it. A sitter does not trim setpoints.",
	"field_hanging_scale": "You can't weigh animals or belt samples on it. The Larder cannot use it as a reference.",
	"inertial_balance": "You can't weigh belt samples on it. The Larder cannot use it as a reference.",
	"dose_badge": "You can't log a dose. Your badge still counts, and you can log it when the tag is off.",
	"refractometer": "You can't measure or name gems. You can still sell your stones.",
	"carat_balance": "You can't weigh stones. You can still sell your stones.",
	"facet_gauge": "You can't cut stones. You can still clean them, and you can still sell your stones.",
	"forge_thermometer": "You can't forge or rework tools, or set or take out a gem. You can still give away or scrap tools with no gem in them.",
	"hardness_tester": "You can't test a tool's hardness while this tag is on.",
	"rover_fuel_gauge": "The fuel readout goes blank, WITH NO LOW FUEL WARNING. The autopilot will not start a route. The rover still drives, and you can still dip the tank.",
	"pump_meter": "The farm pump is locked. Fuel cans still pour. The meter can still be proved and adjusted.",
	"robot_joint_encoder": "This robot does no watering, collecting or calibrating. Its other work carries on.",
	"robot_grip_torque": "This robot does not collect. Its other work carries on.",
	"robot_tank_pressure": "This robot does not water. Its other work carries on.",
	"robot_soil_probe": "This robot does not water. Its other work carries on.",
}
## Any standard: the instruments calibrated against it are named after this [PLACEHOLDER].
const STANDARD_STOPS: String = "Nothing can be calibrated against it, and no job can use it."
## What one standard does besides [PLACEHOLDER].
const ALSO: Dictionary = {
	"field_meter_dc": "You can't check the rover's battery.",
	"reference_gauge": "You can't check the pressure on the well, the river pump, the plant filter or the marmalade line.",
	"fuel_dipstick": "The rover's tank cannot be dipped.",
	"fuel_prover": "The pump meter cannot be proved.",
}
const LIFTS: String = "The tag comes off when you take it off, or when it is calibrated against its standard." # [PLACEHOLDER]
const STANDARD_LIFTS: String = "The tag comes off when you take it off, when it is calibrated, or when it is back from OIRM." # [PLACEHOLDER]
const AUDIT_TEXT: String = "While any tag is on, a passed audit does not count toward your clean streak." # [PLACEHOLDER]


## "" if `instrument_id` may be used, else what a player reads instead of its answer.
static func refusal(farm: Node, instrument_id: String) -> String:
	if not farm.is_tagged(instrument_id):
		return ""
	return "%s is tagged %s. Take the tag off or calibrate it first." % [farm.instrument_name(instrument_id, true), TAG] # [PLACEHOLDER]


## What waits while `instrument_id` is tagged.
static func stops(farm: Node, instrument_id: String) -> String:
	var sensor: DriftingSensor = farm.get_sensor(instrument_id)
	if sensor == null:
		return ""
	if sensor.role != "standard":
		return str(STOPS.get(instrument_id.get_slice("@", 0), "Nothing on the farm is using it now."))
	var text: String = STANDARD_STOPS
	if ALSO.has(instrument_id):
		text += " " + str(ALSO[instrument_id])
	var served: Array[String] = []
	for id: String in farm.bench_unit_ids() + farm.standard_ids():
		if (farm.get_sensor(id) as DriftingSensor).calibrated_by == instrument_id:
			served.append(farm.instrument_name(id))
	if not served.is_empty():
		text += " Waiting on it: %s." % ", ".join(served)
	return text


## Everything the prompt says before a tag goes on.
static func warning(farm: Node, instrument_id: String) -> String:
	var sensor: DriftingSensor = farm.get_sensor(instrument_id)
	if sensor == null:
		return ""
	return "%s\n%s\n%s" % [stops(farm, instrument_id), STANDARD_LIFTS if sensor.role == "standard" else LIFTS, AUDIT_TEXT]


## The sticker, from the due day (and distance) alone: "Overdue 2 d", "Due day 14", "Due day 14 or
## after 5 700 m", "Recalled". With a Certainty
## Plus sticker over it, what that one says, as something a sticker says.
static func sticker(farm: Node, instrument_id: String, day: int) -> String:
	var sensor: DriftingSensor = farm.get_sensor(instrument_id)
	if sensor == null:
		return ""
	if farm.at_oirm.has(instrument_id):
		return "At OIRM until day %d" % int(farm.at_oirm[instrument_id])
	if CertaintyCase.is_stickered(farm, instrument_id):
		return CertaintyCase.line("sticker")
	return real_sticker(farm, instrument_id, day)


## The same, as it is, with no Certainty Plus sticker over it.
static func real_sticker(farm: Node, instrument_id: String, day: int) -> String:
	var sensor: DriftingSensor = farm.get_sensor(instrument_id)
	if sensor == null:
		return ""
	if farm.at_oirm.has(instrument_id):
		return "At OIRM until day %d" % int(farm.at_oirm[instrument_id])
	if farm.suspect_units.has(instrument_id):
		return "Recalled"
	if day > sensor.cal_due_day:
		return "Overdue %s" % Shuttle.days_text(str(day - sensor.cal_due_day))
	if sensor.is_past_distance():
		return "Overdue %s m" % SP811.integer(sensor.metres_over())
	var due: String = sensor.due_words()
	# In words, so that today's is told from a later one by more than its color.
	return "Due " + (due.replace("day %d" % day, "today") if day == sensor.cal_due_day else due)


## What the tag itself says.
static func tag_text(farm: Node, instrument_id: String, day: int) -> String:
	var text: String = "%s. %s." % [TAG, sticker(farm, instrument_id, day)]
	var sensor: DriftingSensor = farm.get_sensor(instrument_id)
	if sensor != null and sensor.is_overdue(day):
		text += " This tag is the most accurate thing on the farm." # [PLACEHOLDER]
	return text
