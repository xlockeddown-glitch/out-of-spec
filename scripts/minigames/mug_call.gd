class_name MugCall
extends RefCounted

const ASK := ["The shape?", "The handle?", "What's on it?", "Underneath?"]
const FEATURES := [["tall", "squat", "tapered"], ["loop", "square", "double"], ["stripe", "leaf", "rocket"], ["star", "line", "circle"]]
const TIERS := ["common", "uncommon", "rare", "legendary"]
const UNAIDED := 10
const SHARED := 25
const WAIT := 180
const LATER := "They'll ring again."

static func free_clue(level: int, mode: int) -> bool:
	return mode == MinigameSettings.Mode.RELAXED or (mode == MinigameSettings.Mode.STANDARD and level < UNAIDED)

static func picks(row: Dictionary, mode: int) -> int:
	var result := 0
	if mode != MinigameSettings.Mode.OFF:
		for person: Dictionary in row.calls:
			result = result * 10 + int(person.right)
	return result

static func valid(row: Dictionary) -> bool:
	if row.rarity not in TIERS or row.mugs.size() != (3 if row.rarity == "common" else 4) or row.calls.size() != (2 if row.rarity == "rare" else 1):
		return false
	for mug: Array in row.mugs:
		if mug.size() != ASK.size() or row.mugs.count(mug) != 1:
			return false
		for i: int in ASK.size():
			if mug[i] not in FEATURES[i]:
				return false
	for person: Dictionary in row.calls:
		if not (person.right is float or person.right is int) or int(person.right) != person.right or person.right < 1 or person.right > row.mugs.size() or person.answers.size() != ASK.size():
			return false
	return row.calls.size() == 1 or (row.calls[0].right != row.calls[1].right and row.calls[0].caller != row.calls[1].caller)

# Take opposite ends of the same deck on consecutive days. With eight
# cases, even four draws leave four fresh ones. Shuffle each half separately.
static func deal(world: int, day: int, tray: int) -> Dictionary:
	var tier := ""
	var drawn := {}
	for slot: int in tray + 1:
		var roll := ZoneDepth.draw(ZoneDepth.stream(world, "mugs", slot, day), 0, 100)
		for name: String in TIERS:
			roll -= int(Fishing.rarity_weight(name))
			if roll < 0:
				tier = name
				break
		drawn[tier] = drawn.get(tier, 0) + 1
	var deck := DataManager.get_records(&"mug_cases").filter(func(row: Dictionary) -> bool: return row.rarity == tier)
	if deck.is_empty():
		return {}
	var start := ZoneDepth.stream(world, tier, 0, 0)
	var index: int = drawn[tier] - 1
	if deck.size() >= 8:
		index = (index + ZoneDepth.draw(start, day, 4)) % 4
	if day % 2:
		index = deck.size() - 1 - index
	return deck[(start + index) % deck.size()]
