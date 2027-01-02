class_name DeimosEggQuest
extends FarBenchQuest

const ID := "winifreds_three_minute_egg"
const ZONE := Shuttle.DEIMOS
const WIND := 1.0
const BIG := 2.0


func _init() -> void:
	id = ID
	zone = ZONE
	order = ["sand", "watch", "whole", "timer", "shelf"]


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "deimos_egg")


static func minutes() -> float:
	var d := tune()
	return d.home_minutes * sqrt(d.mars_mps2 / d.deimos_mps2)


static func height(after: float) -> int:
	return roundi(tune().height_mm * maxf(0, 1.0 - after / minutes()))


func facts() -> Dictionary:
	var d := tune()
	return {"start": SP811.integer(d.height_mm), "end": SP811.integer(height(d.watch_minutes)),
		"drop": SP811.integer(d.height_mm - height(d.watch_minutes)), "watch": SP811.integer(d.watch_minutes),
		"full": SP811.integer(roundi(minutes())), "big": SP811.integer(roundi(minutes() * d.larger)),
		"home": SP811.integer(d.home_minutes), "left": SP811.integer(height(d.home_minutes))}


func miss(stage: String, answer: float) -> String:
	if stage == "whole" and answer != roundf(minutes()):
		return line("part" if answer == tune().watch_minutes else "groups", facts())
	return line("slow", facts()) if stage == "timer" and answer == BIG else ""


func step(farm: Node, row: Dictionary, key: String) -> Dictionary:
	if row.stage != "shelf":
		return super.step(farm, row, key)
	row.value = tune().home_minutes if key == "play" else roundf(minutes())
	return {"row": row, "line": card(row).lines[0]}


func card(row: Dictionary) -> Dictionary:
	var f := facts()
	match row.stage:
		"sand":
			return task([line("level")], "open", line("flip"))
		"watch":
			return task([line("marked", f)], "play", line("watch"))
		"whole":
			var choices := {}
			for n: float in [tune().watch_minutes, roundf(minutes()), roundf(minutes() / tune().watch_minutes)]:
				choices[n] = line("minutes", {"n": SP811.integer(roundi(n))})
			return question(row, [line("marks", f), line("whole")], choices)
		"timer":
			return question(row, [line("pull", f), line("pick")], {BIG: line("big"), WIND: line("wind")})
		"shelf":
			if row.value == tune().home_minutes:
				return task([line("ring", f)], "open", line("empty"))
			return task([line("end") if row.value == WIND else line("later", f)], "play", line("compare"))
	return super.card(row)
