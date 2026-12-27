class_name KnockBar
extends RefCounted

const RINGS := ["wide", "twin", "skip", "drip"]
const MORE := 10
const DRIP := 25
const WAIT := 180

# The first digit of each row is the pebble. Only misses may repeat.
static func seams(world: int, day: int, slot: int, level: int, mode: int) -> Array[String]:
	var rows: Array[String] = []
	if mode == MinigameSettings.Mode.OFF:
		return rows
	var sizes: Array = [3, 4, 4] if level >= DRIP else ([4, 4] if level >= MORE else [3, 3])
	var kinds := 4 if level >= DRIP else 3
	var base := ZoneDepth.stream(world, "seams", slot, day)
	for i: int in sizes.size():
		var count: int = sizes[i]
		if mode != MinigameSettings.Mode.STANDARD:
			count = 3 if mode == MinigameSettings.Mode.RELAXED else 4
		var note := ZoneDepth.draw(base, 10 * i, kinds)
		var hit := ZoneDepth.draw(base, 10 * i + 1, count)
		var row := str(note)
		var first := ZoneDepth.draw(base, 10 * i + 2, kinds - 1)
		for bump: int in count:
			row += str(note if hit == bump else (note + 1 + first % (kinds - 1)) % kinds)
			first += int(hit != bump)
		rows.append(row)
	return rows

static func picks(rows: Array[String]) -> int:
	var answer := 0
	for row: String in rows:
		answer = answer * 10 + row.find(row[0], 1)
	return answer
