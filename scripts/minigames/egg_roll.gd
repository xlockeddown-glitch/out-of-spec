class_name EggRoll
extends RefCounted

const UNAIDED := 10
const UNNUMBERED := 25
const WAIT := 180
const LATER := "She'll wait."
const HINT := {"short": "Nearly there. A little looser.", "far": "Too far. A little firmer.", "cup": "That's it. Now the real one."}
const START := 0.09
const END := {"short": 0.46, "cup": 0.74, "far": 1.0}

static func land(lane: Dictionary, brake: int) -> String:
	return "short" if brake > lane.high else ("far" if brake < lane.low else "cup")

static func travel(lane: Dictionary, brake: int, fraction: float) -> float:
	return lerpf(START, END[land(lane, brake)], smoothstep(0, 1, fraction))

static func marked(level: int, mode: int, missed: bool) -> bool:
	return mode == MinigameSettings.Mode.RELAXED or (missed and level < UNAIDED and mode == MinigameSettings.Mode.STANDARD)

static func deal(world: int, day: int, nest: int) -> Dictionary:
	var seed_value := ZoneDepth.stream(world, "egg", nest, day)
	var roll := ZoneDepth.draw(seed_value, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		roll -= int(Fishing.rarity_weight(tier))
		if roll < 0:
			rarity = tier
			break
	var lanes: Array[Dictionary] = []
	var width := 2 if rarity in ["common", "uncommon"] else 1
	# Cut one shared deck per lane. Even the smallest deck has four different targets.
	var deck := ZoneDepth.stream(world, "brake", 0, day)
	for i: int in (2 if rarity in ["uncommon", "rare"] else 1):
		var low := 1 + (ZoneDepth.draw(deck, i, 6 - width) + nest) % (6 - width)
		var brake := 1 + ZoneDepth.draw(seed_value, i + 1, 5 - width)
		lanes.append({"low": low, "high": low + width - 1, "start": brake + width if brake >= low else brake})
	return {"rarity": rarity, "lanes": lanes}

static func accepts(row: Dictionary, mode: int, picks: int) -> bool:
	if mode == MinigameSettings.Mode.OFF:
		return picks == 0
	for i: int in range(row.lanes.size() - 1, -1, -1):
		if land(row.lanes[i], picks % 10) != "cup":
			return false
		picks /= 10
	return picks == 0

# Thumb wheel, wood on felt, cushion, runout and two little throat sounds.
static var _sounds: Dictionary[int, AudioStreamWAV] = {}

static func sound(id: int) -> AudioStreamWAV:
	if id not in _sounds:
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = 16000
		var data := PackedByteArray()
		data.resize(41600 if id == 1 else 16000)
		for i: int in data.size() / 2:
			var t := float(i) / wave.mix_rate
			var f: float = [850, 127, 224, 143, 470, 625][id]
			var decay: float = [65, 2, 25, 14, 23, 15][id]
			var phase := TAU * f * t
			var envelope := minf(1, 500 * t) * exp(-decay * t)
			if id >= 4:
				phase *= 1.32 - 2.25 * t + 0.015 * sin(95 * t)
				envelope *= minf(1, 55 * t)
			elif id in [1, 3]:
				envelope *= (0.54 + 0.35 * cos(56 * t + t * t * 26)) * minf(1, 18 * t)
				phase += sin(t * 2216) * 0.68
			data.encode_s16(i * 2, int(5400 * envelope * (sin(phase) + 0.45 * sin(phase * 2.04))))
		wave.data = data
		_sounds[id] = wave
	return _sounds[id]
