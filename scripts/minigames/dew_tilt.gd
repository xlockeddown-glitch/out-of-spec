class_name DewTilt
extends RefCounted

const Mode := MinigameSettings.Mode
const WAIT := 180
const MIN_MS := 3000
const LATER := "That tray is out of reach."
const START := Vector2i(0, 2)
const SPOUT := Vector2i(8, 2)
const BOARD := Rect2i(0, 0, 9, 5)
const DIRS := [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]
const MOVES := "LUDRludr"

static func rarity(world: int, day: int, slot: int) -> String:
	var roll := ZoneDepth.draw(ZoneDepth.stream(world, "dew_tray", slot, day), 0, 100)
	for tier: String in MugCall.TIERS:
		roll -= int(Fishing.rarity_weight(tier))
		if roll < 0:
			return tier
	return "legendary"

# The even rows are clear across each half. The divider always has a gap
# on one of them, and every drop has a clear column back to an even row.
static func deal(world: int, day: int, slot: int, level: int, mode: int) -> Dictionary:
	var roll := ZoneDepth.stream(world, "bead", slot, day)
	var tier := rarity(world, day, slot)
	var pins: Array[Vector2i] = []
	var drops: Array[Vector2i] = []
	var gap := ZoneDepth.draw(roll, 0, 3) * 2
	if level >= 10:
		for y: int in 5:
			if y != gap:
				pins.append(Vector2i(4, y))
	for x: int in [1, 3, 5, 7]:
		var y := 1 + 2 * ZoneDepth.draw(roll, x, 2)
		if mode != Mode.RELAXED or x in [1, 7]:
			pins.append(Vector2i(x, y))
		if mode == Mode.SHARP and x in [3, 5]:
			pins.append(Vector2i(x, 4 - y))
	for x: int in [0, 2, 6, 8]:
		var y := ZoneDepth.draw(roll, 10 + x, 4)
		drops.append(Vector2i(x, y if y < 2 else y + 1))
	if mode == Mode.SHARP:
		drops.append(Vector2i(6, 2))
	return {"at": START, "pins": pins, "drops": drops, "tier": tier, "count": drops.size(),
		"mineral": drops[2] if tier in ["rare", "legendary"] else Vector2i(-1, -1)}

static func poured(row: Dictionary) -> bool:
	return row.drops.is_empty() and row.at == SPOUT

# Uppercase tilts roll to the next stop. Lowercase nudges move one square.
# Nothing depends on the frame that drew the bead.
static func step(row: Dictionary, move: String) -> Dictionary:
	var code := MOVES.find(move)
	if code < 0 or move.length() != 1 or poured(row):
		return {}
	var next := row.duplicate()
	var dir: Vector2i = DIRS[code % 4]
	while true:
		var at: Vector2i = next.at + dir
		if not BOARD.has_point(at) or at in row.pins:
			break
		if at in row.drops:
			if code < 4 and at == row.mineral:
				break
			next.drops = row.drops.duplicate()
			next.drops.erase(at)
			next.at = at
			break
		next.at = at
		if code >= 4 or at == SPOUT:
			break
	return next if next.at != row.at else {}

static func accepts(row: Dictionary, mode: int, moves: String) -> bool:
	if mode == Mode.OFF:
		return moves.is_empty()
	if moves.length() > CoopSession.MAX_TEXT:
		return false
	for move: String in moves:
		row = step(row, move)
		if row.is_empty():
			return false
	return poured(row)
