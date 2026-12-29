class_name TortoiseSun
extends RefCounted

const Mode := MinigameSettings.Mode
const WAIT := 180
const LATER := "That turn is over. Walk up to the lid again."
const MOVED := "The tortoise moved. Look for its lid again."
const NOTCHES := 13
const RUNS := 3
const HOLD := 2.0
const START := 6

static func deal(world: int, day: int, slot: int, level: int) -> Dictionary:
	var roll := ZoneDepth.stream(world, "tortoise", slot, day)
	var face := ZoneDepth.draw(roll, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		face -= int(Fishing.rarity_weight(tier))
		if face < 0:
			rarity = tier
			break
	# Even the two widest warm patches never overlap.
	var targets: Array[int] = []
	var last := START
	for i: int in RUNS:
		var choices: Array[int] = []
		for notch: int in NOTCHES:
			if absi(last - notch) >= (3 if i == 0 else 5):
				choices.append(notch)
		last = choices[ZoneDepth.draw(roll, 1 + i + level * RUNS, choices.size())]
		targets.append(last)
	return {"targets": targets, "rarity": rarity, "tiny": rarity in ["rare", "legendary"]}

static func warm(target: int, notch: int, mode: int) -> bool:
	return notch >= 0 and notch < NOTCHES and absi(target - notch) <= (2 if mode == Mode.RELAXED else 1)

# A leading one counts the picks even when the first notch is zero.
static func accepts(row: Dictionary, mode: int, picks: int) -> bool:
	if mode == Mode.OFF:
		return picks == 0
	for i: int in range(RUNS - 1, -1, -1):
		if not warm(row.targets[i], picks & 15, mode):
			return false
		picks >>= 4
	return picks == 1
