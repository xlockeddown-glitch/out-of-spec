class_name CoreRoll
extends RefCounted

const Mode := MinigameSettings.Mode
const WAIT := 180
const MIN_MS := 1800
const LATER := "That core is out of reach now."
const THREE := 10
const FINE := 25

# A row is one turn of the wheel. Each mark occurs exactly once around
# the cylinder, so even without color there's only one way to join a cut.
# `zone` keeps another place's cores from dealing the same cores as the farm's.
static func deal(world: int, day: int, slot: int, level: int, mode: int, zone: String = "core") -> Dictionary:
	var base := ZoneDepth.stream(world, zone, slot, day)
	var face := ZoneDepth.draw(base, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		face -= int(Fishing.rarity_weight(tier))
		if face < 0:
			rarity = tier
			break
	var hard := mode == Mode.SHARP or (mode == Mode.STANDARD and level >= FINE)
	var three := hard or (mode == Mode.STANDARD and (level >= THREE or rarity in ["uncommon", "rare"]))
	var steps := 5 if mode == Mode.RELAXED else (9 if hard else 7)
	var bands: Array[int] = []
	bands.resize(steps)
	bands.fill(-1)
	var offset := ZoneDepth.draw(base, 1, steps)
	var direction := 1 if ZoneDepth.draw(base, 2, 2) else -1
	for mark: int in (4 if hard else 3):
		bands[posmod(offset + direction * mark * 2, steps)] = mark
	var starts: Array[int] = []
	for i: int in (2 if three else 1):
		var shift := ZoneDepth.draw(base, 3 + i, steps - 3)
		if i and shift + 2 == starts[0]:
			shift = (shift + 1) % (steps - 3)
		starts.append(2 + shift)
	return {"rarity": rarity, "bands": bands, "starts": starts}

static func aligned(row: Dictionary, cut: int, turn: int) -> bool:
	return (row.starts[cut] + turn) % row.bands.size() == 0

# One nonzero digit per slide, in order. Off still has to claim this ticket.
static func accepts(row: Dictionary, mode: int, picks: int) -> bool:
	if mode == Mode.OFF:
		return picks == 0
	for cut: int in range(row.starts.size() - 1, -1, -1):
		var digit := picks % 10
		if digit < 1 or digit >= row.bands.size() or not aligned(row, cut, digit):
			return false
		picks /= 10
	return picks == 0
