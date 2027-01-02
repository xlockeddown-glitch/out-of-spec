class_name PhobosParcelsQuest
extends FarBenchQuest

const ID := "alfs_weightless_parcels"
const ZONE := Shuttle.PHOBOS
const COLORS: Array[String] = ["red", "blue", "gold"]


func _init() -> void:
	id = ID
	zone = ZONE
	order = ["loose", "rattle", "tight", "count", "light", "heavy", "blue_test", "gold_test", "red", "blue", "gold", "sorted"]


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "phobos_parcels")


static func seconds(kg: float) -> float:
	var d := tune()
	return d.cycles * TAU * sqrt((kg + d.tray_kg) / d.spring_n_m)


static func watch(kg: float) -> String:
	return SP811.integer(roundi(seconds(kg)))


func miss(stage: String, answer: float) -> String:
	var kg: float = tune().parcels_kg[COLORS.find(stage)]
	return "" if answer == kg else line("miss", {"guess": watch(answer), "time": watch(kg)})


## A tenth of a carat is 20 mg. Keep the reading, never a reference to a stone
## that can be cut or sold later. Take each stone in the sender's pouch in turn.
func step(farm: Node, row: Dictionary, key: String) -> Dictionary:
	if row.stage != "sorted":
		return super.step(farm, row, key)
	var stones := Gems.pouch(farm, sender)
	if stones.is_empty():
		return {"row": row, "line": line("none"), "by": row.by}
	var index: int = row.found % stones.size() if row.by == sender else 0
	row.found = index + 1
	row.value = seconds(Gems.tenths(stones[index]) * 0.00002)
	return {"row": row, "line": card(row).lines[0]}


func card(row: Dictionary) -> Dictionary:
	var d := tune()
	var f := {"n": SP811.integer(d.cycles), "light": SP811.integer(d.checks_kg[0]), "heavy": SP811.integer(d.checks_kg[1]),
		"short": watch(d.checks_kg[0]), "long": watch(d.checks_kg[1]), "red": watch(d.parcels_kg[0]), "blue": watch(d.parcels_kg[1])}
	match row.stage:
		"loose":
			return task([line("loose")], "open", line("pull"))
		"rattle":
			return task([line("rattle")], "serve", line("strap"))
		"tight":
			return task([line("tight")], "play", line("count", f))
		"count":
			return task([line("watch", f)], "open", line("stop"))
		"light", "heavy":
			f.kg = f[row.stage]
			return task([line("red_time" if row.stage == "light" else "first", f)],
				"play" if row.stage == "light" else "serve", line("check", f))
		"blue_test":
			return task([line("both", f), line("rule")], "play", line("blue_test"))
		"gold_test":
			return task([line("blue_time", f)], "open", line("gold_test"))
		"red", "blue", "gold":
			f.color = line(row.stage)
			f.time = watch(d.parcels_kg[COLORS.find(row.stage)])
			var choices := {}
			var labels: Array = d.parcels_kg.duplicate()
			labels.sort()
			for kg: float in labels:
				choices[kg] = line("tag", {"kg": SP811.integer(roundi(kg))})
			return question(row, [line("both", f), line("label", f)], choices)
		"sorted":
			if row.found == 0:
				return task([line("end")], "play", line("stone"))
			f.merge({"index": SP811.integer(row.found), "time": SP811.number(row.value, 3), "bare": SP811.number(seconds(0), 3)})
			return task([line("result", f)], "play", line("next"))
	return super.card(row)
