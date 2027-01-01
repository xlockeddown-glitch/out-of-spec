class_name StandardsDue
extends RefCounted
## The reference standards that should go to OIRM now (slice 1140): their certificates have run out, or
## run out before the next drop pod comes. The phone note on a pod morning and the WHAT NOW? row both
## read it. It is worked out from what every player can see, so nothing is saved and a guest gets the same.
## Every word is a [PLACEHOLDER].


## The soonest first. One that is away, tagged out, locked to the relay or not allowed to go yet is left
## out, and so is every one during the Long Recal, which has steps of its own for them.
static func to_send(farm: Node, day: int) -> Array[String]:
	var ids: Array[String] = []
	if RecoveryChain.is_running(farm):
		return ids
	var next_pod: int = farm.next_audit_day(day)
	for id: String in farm.standard_ids():
		var sensor: DriftingSensor = farm.get_sensor(id)
		if sensor.cal_due_day < next_pod and not sensor.relay_disciplined and not farm.at_oirm.has(id) \
				and not farm.is_tagged(id) and farm.oirm_account_problem(id) == "":
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var due_a: int = farm.get_sensor(a).cal_due_day
		var due_b: int = farm.get_sensor(b).cal_due_day
		return due_a < due_b if due_a != due_b else a < b)
	return ids


## The phone's line on a morning with a drop pod on the pad, or "". It is the last pod that gets there in time.
static func pod_note(farm: Node, day: int) -> String:
	var ids: Array[String] = to_send(farm, day)
	if ids.is_empty() or not farm.drop_pod_present:
		return ""
	var fee: String = SP811.integer(farm.oirm_trip_fee())
	var back: String = SP811.integer(farm.oirm_trip_back())
	var leaves: String = farm.drop_pod_leaves_text()
	if ids.size() == 1:
		return "OIRM: The certificate for your %s %s. Send it from the calibration bench before the pod leaves at %s. It costs %s CR and is back on day %s." % [
			_name(farm, ids[0]), _runs_out(farm, ids[0], day), leaves, fee, back]
	var names: Array = ids.map(func(id: String) -> String:
		return "%s (day %s)" % [_name(farm, id), SP811.integer(farm.get_sensor(id).cal_due_day)])
	var late: int = ids.filter(func(id: String) -> bool: return farm.get_sensor(id).cal_due_day < day).size()
	var what: String = "have run out" if late == ids.size() else "run out before the next pod" if late == 0 else "have run out or will before the next pod"
	return "OIRM: These certificates %s: %s. Send them from the calibration bench before the pod leaves at %s. Each costs %s CR and is back on day %s." % [
		what, ", ".join(names), leaves, fee, back]


## The WHAT NOW? row for one of them: what to do and why.
static func row_words(farm: Node, id: String) -> String:
	return "Send the %s to OIRM" % _name(farm, id)


static func row_why(farm: Node, id: String, day: int) -> String:
	var start: String = "Its certificate " + _runs_out(farm, id, day)
	if farm.drop_pod_present:
		return "%s. The pod leaves at %s." % [start, farm.drop_pod_leaves_text()]
	var courier: String = "%s. A courier costs %s CR" % [start, SP811.integer(farm.oirm_trip_fee())]
	# No pod comes while the exclusion sign is up.
	return courier + ("." if ZoneSign.is_up(farm) else ", or wait for the pod on day %s." % SP811.integer(farm.next_audit_day(day)))


static func _runs_out(farm: Node, id: String, day: int) -> String:
	var due: int = farm.get_sensor(id).cal_due_day
	if due == day:
		return "runs out today"
	return "%s on day %s" % ["ran out" if due < day else "runs out", SP811.integer(due)]


## "PX-1 rotary table" as it is, and "Mass set" as "mass set".
static func _name(farm: Node, id: String) -> String:
	var said: String = farm.instrument_name(id)
	return said if said.substr(1, 1) == said.substr(1, 1).to_upper() else said.left(1).to_lower() + said.substr(1)
