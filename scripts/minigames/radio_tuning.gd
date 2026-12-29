class_name RadioTuning
extends RefCounted

const Mode := MinigameSettings.Mode
const WAIT := 180
const LATER := "That call has ended."
const CROSS := 10

static func tier(world: int, day: int, slot: int) -> String:
	var roll := ZoneDepth.draw(ZoneDepth.stream(world, "airtime", slot, day), 0, 100)
	for rarity: String in MugCall.TIERS:
		roll -= int(Fishing.rarity_weight(rarity))
		if roll < 0:
			return rarity
	return "legendary"

static func _band(rarity: String) -> String:
	return "double" if rarity == "legendary" else ("guest" if rarity == "rare" else "solo")

# Reserve four fresh Chet calls per day. Shorter guest and echo decks
# move one place each morning. No two radios draw the same call today.
static func deal(world: int, day: int, slot: int, level: int, mode: int) -> Dictionary:
	var rarity := tier(world, day, slot)
	var band := _band(rarity)
	var deck := DataManager.get_records(&"chet_calls").filter(func(row: Dictionary) -> bool: return row.band == band)
	var index := ZoneDepth.stream(world, "chet_" + band, 0, 0) + day * (SayAgainChet.COUNT if band == "solo" else 1)
	for i: int in slot:
		if _band(tier(world, day, i)) == band:
			index += 1
	var steps := 12 if mode == Mode.RELAXED else (24 if mode == Mode.SHARP else 18)
	var roll := ZoneDepth.stream(world, "drift", slot, day)
	# Both sweeps start well away from clear, even across the end of the dial.
	var first := 3 + ZoneDepth.draw(roll, 0, steps - 5)
	var last := (first + 3 + ZoneDepth.draw(roll, 1, steps - 5)) % steps
	if mode == Mode.OFF:
		first = 0
		last = 0
	return {"row": deck[index % deck.size()], "rarity": rarity, "steps": steps, "first": first, "last": last,
		"cross": band == "double" or (level >= CROSS and mode in [Mode.STANDARD, Mode.SHARP])}

static func gap(dial: int, goal: int, steps: int) -> int:
	return posmod(goal - dial + steps / 2, steps) - steps / 2

static func broken(words: String, distance: int) -> String:
	if distance == 0:
		return words
	# Let a few letters through even at the far end of the dial.
	var bits := words.split(" ")
	for i: int in bits.size():
		if (i * 5) % 12 < distance:
			bits[i] = bits[i].left(1) + "..."
	return " ".join(bits)
