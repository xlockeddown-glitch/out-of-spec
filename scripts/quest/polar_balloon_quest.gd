class_name PolarBalloonQuest
extends FarBenchQuest

const ID := "lowells_birthday_balloon"
const ZONE := PolarDepth.ZONE


func _init() -> void:
	id = ID
	zone = ZONE
	order = ["pump", "tape", "carry", "wait", "cold", "size", "photo"]


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "polar_balloon")


## At equal pressure the volume follows absolute temperature. The tape
## measures a length, so use the cube root of the volume ratio.
static func cooled(cm: float) -> int:
	var d := tune()
	return roundi(cm * pow(d.porch_k / d.room_k, 1.0 / 3.0))


func miss(_stage: String, answer: float) -> String:
	if answer > tune().door_cm:
		return line("pop")
	return "" if cooled(answer) == tune().hoop_cm else line("small", {"cold": SP811.integer(cooled(answer))})


func card(row: Dictionary) -> Dictionary:
	var d := tune()
	var f := {"warm": SP811.integer(d.trial_cm), "cold": SP811.integer(cooled(d.trial_cm)),
		"hoop": SP811.integer(d.hoop_cm), "door": SP811.integer(d.door_cm)}
	match row.stage:
		"pump":
			return task([line("room")], "open", line("pump"))
		"tape":
			return task([line("tape")], "play", line("measure"))
		"carry":
			return task([line("warm", f)], "serve", line("carry"))
		"wait":
			return task([line("wait")], "play", line("cool"))
		"cold":
			return task([line("cold", f), line("leak")], "open", line("back"))
		"size":
			var choices := {}
			for cm: float in d.fills_cm:
				choices[cm] = line("fill", {"n": SP811.integer(roundi(cm))})
			return question(row, [line("same", f), line("cold", f), line("size", f)], choices)
		"photo":
			return {"title": line("title"), "lines": [line("end")]}
	return super.card(row)
