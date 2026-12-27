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

# Soft stone strikes. A long tail, a pair, a skitter, a falling drop, wood, wedge and split.
static var _sounds: Dictionary[int, AudioStreamWAV] = {}

static func sound(id: int) -> AudioStreamWAV:
	if id in _sounds:
		return _sounds[id]
	var beats: Array = [[0], [0, 110], [0, 65, 225], [0, 290], [0], [0, 38], [0, 54, 123, 194]][id]
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 16000
	var data := PackedByteArray()
	data.resize(24000)
	for i: int in data.size() / 2:
		var value := 0.0
		for j: int in beats.size():
			var t := float(i - beats[j] * 16) / wave.mix_rate
			if t < 0:
				continue
			var pitch: float = [460, 650, 535, 780, 145, 305, 395][id]
			var phase := TAU * t * (pitch + (-285 if id == 3 else 49) * j)
			var decay: float = [6, 19, 23, 14, 48, 32, 11][id]
			value += minf(t * 650, 1) * exp(-t * decay) * (sin(phase) + 0.31 * sin(phase * 2.71))
		data.encode_s16(2 * i, int(value * 6600))
	wave.data = data
	_sounds[id] = wave
	return wave
