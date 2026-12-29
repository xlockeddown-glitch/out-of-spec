class_name PuffRun
extends RefCounted

const Mode := MinigameSettings.Mode
const STEP_MS := 200
const WAIT := 180
const LATER := "That boat went home."
const RIDERS := ["The snail", "The button", "The bean in a hat"]
const MARKS := [190, 390, 590, 790]
const LIMIT := 256

static func deal(world: int, day: int, slot: int, level: int, mode: int) -> Dictionary:
	var roll := ZoneDepth.stream(world, "puff", slot, day)
	var face := ZoneDepth.draw(roll, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		face -= int(Fishing.rarity_weight(tier))
		if face < 0:
			rarity = tier
			break
	var lanes: Array[int] = []
	for i: int in MARKS.size():
		lanes.append((ZoneDepth.draw(roll, i + 1, 5) - 2) * 30)
	var goal := 48 if ZoneDepth.draw(roll, 5, 2) else -48
	var width := roundi(21 * MinigameSettings.SWEET_FACTOR[mode]) + mini(level, 30) / 3
	return {"source": "puff_" + rarity, "rider": ZoneDepth.draw(roll, 6, 3), "lanes": lanes,
		"goal": goal, "width": width, "mode": mode, "phase": ZoneDepth.draw(roll, 7, 40)}

static func launch() -> Dictionary:
	return {"x": 0, "y": 0, "speed": 0, "tick": 0, "spin": 0, "help": 0, "docked": false}

static func lane(row: Dictionary, i: int, tick: int) -> int:
	if i == 2:
		return 8 * (absi((tick + int(row.phase)) % 40 - 20) - 10)
	return row.lanes[i]

# One sample per fifth of a second. 0..2 steer in the drift, 3..5
# squeeze too. A side puff (6..8) spends one gust sent by the host.
static func step(row: Dictionary, boat: Dictionary, move: int) -> void:
	boat.tick += 1
	boat.spin = maxi(0, boat.spin - 1)
	boat.x = clampi(boat.x + (move % 3 - 1) * 9, -100, 100)
	if move >= 6:
		boat.help += 1
		boat.speed = 17
	elif move >= 3:
		boat.speed = clampi(boat.speed + 2, 5, 10) if boat.speed < 10 else maxi(10, boat.speed - 1)
	else:
		boat.speed = maxi(5 if boat.y else 0, boat.speed - 1)
	var last: int = boat.y
	boat.y = mini(1000, boat.y + boat.speed)
	for i: int in MARKS.size():
		if last >= MARKS[i] or boat.y < MARKS[i]:
			continue
		var gap: int = boat.x - lane(row, i, boat.tick)
		if absi(gap) < roundi(35 * MinigameSettings.SPEED_FACTOR[row.mode]):
			boat.x = clampi(boat.x + (34 if gap >= 0 else -34), -100, 100)
			boat.speed = 2
			boat.spin = 4
	boat.docked = boat.y == 1000 and absi(boat.x - row.goal) <= row.width

# Four short strings fit the existing guest command envelope.
static func chunks(path: String) -> Array:
	var parts := []
	for i: int in range(0, path.length(), 64):
		parts.append(path.substr(i, 64))
	return parts

static func replay(row: Dictionary, parts: Array, gusts: int) -> Dictionary:
	var boat := launch()
	if row.mode == Mode.OFF:
		if not parts.is_empty():
			return {}
		boat.merge({"x": row.goal, "y": 1000, "docked": true}, true)
		return boat
	if parts.is_empty() or parts.size() > 4:
		return {}
	for part: Variant in parts:
		if not part is String or part.length() > 64 or part.is_empty():
			return {}
		for i: int in part.length():
			var move: int = part.unicode_at(i) - 48
			if move < 0 or move > 8 or boat.docked:
				return {}
			step(row, boat, move)
	return boat if boat.help <= gusts else {}
