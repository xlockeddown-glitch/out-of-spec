class_name GoatSteps
extends RefCounted

const Mode := MinigameSettings.Mode
const MOVES := ["Stamp", "Turn", "Dip"]
const WAIT := 180
const LATER := "The goat wandered off."
const PAUSE := 1.15

static func rarity(world: int, day: int, slot: int) -> String:
	var roll := ZoneDepth.draw(ZoneDepth.stream(world, "goat", slot, day), 0, 100)
	for tier: String in MugCall.TIERS:
		roll -= int(Fishing.rarity_weight(tier))
		if roll < 0:
			return tier
	return "legendary"

# Each row starts with all three moves. Change the lead foot on the second.
static func deal(world: int, day: int, slot: int, level: int, mode: int) -> Array[String]:
	var rows: Array[String] = []
	if mode == Mode.OFF:
		return rows
	var length := 3 + int(level >= 10) + int(level >= 25)
	if mode == Mode.RELAXED:
		length = 3
	elif mode == Mode.SHARP:
		length += 1
	var base := ZoneDepth.stream(world, "steps", slot, day)
	var first := ZoneDepth.draw(base, 0, 3)
	for i: int in 2:
		var step := (first + i * (1 + ZoneDepth.draw(base, 1, 2))) % 3
		var stride := 1 + ZoneDepth.draw(base, 2 + i, 2)
		var row := str(step + 1)
		for j: int in range(1, length):
			step = (step + (stride if j < 3 else 1 + ZoneDepth.draw(base, 10 * (1 + i) + j, 2))) % 3
			row += str(step + 1)
		rows.append(row)
	return rows

static func beat(mode: int) -> float:
	return 1.9 if mode == Mode.RELAXED else (1.15 if mode == Mode.SHARP else 1.6)

# On the last row of a legendary turn the player leads. Still require one
# real move per beat and no extra digits, even when the goat is copying.
static func accepts(rows: Array[String], tier: String, picks: int) -> bool:
	if rows.is_empty():
		return picks == 0
	var steps := str(picks)
	if steps.length() != 2 * rows[0].length() or not steps.begins_with(rows[0]):
		return false
	var last := steps.substr(rows[0].length())
	if tier != "legendary":
		return last == rows[1]
	for digit: String in last:
		if digit not in ["1", "2", "3"]:
			return false
	return true

static func minimum_ms(rows: Array[String], tier: String, mode: int) -> int:
	if rows.is_empty():
		return 0
	var watch := rows[0].length() * beat(mode) + (PAUSE if tier == "rare" else 0.0)
	return int(1000 * (watch * (1 if tier == "legendary" else 2) + rows[0].length()))
