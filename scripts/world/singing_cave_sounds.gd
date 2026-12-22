class_name SingingCaveSounds
extends Node
## What the singing cave sounds like (slice 462): a low G that never stops, and one crystal
## chime, played higher or lower. The WAVs come from tools/soundgen/build_cave_sounds.py.
## Every loudness and pitch here is [PLACEHOLDER].

const HUM: AudioStream = preload("res://assets/sounds/cave_hum.wav")
const CHIME: AudioStream = preload("res://assets/sounds/cave_chime.wav")
const HUM_DB: float = -27.0
const CHIME_DB: float = -15.0
## What a passing walker is, next to a ping at a stone.
const SOFT: float = 0.35
const VOICES: int = 6
## The chime's pitches: five notes that go together in any order.
const NOTES: Array[float] = [0.667, 0.75, 0.891, 1.0, 1.125, 1.335]

var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0


func _ready() -> void:
	name = "CaveSounds"
	var hum := AudioStreamPlayer.new()
	hum.name = "Hum"
	hum.stream = HUM
	hum.volume_db = HUM_DB
	add_child(hum)
	hum.play()
	for index: int in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.name = "Voice%d" % index
		voice.stream = CHIME
		add_child(voice)
		_voices.append(voice)


## One chime: `note` picks its pitch, and `loud` is 0 to 1.
func chime(note: int, loud: float) -> void:
	var voice: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % VOICES
	voice.pitch_scale = NOTES[posmod(note, NOTES.size())]
	voice.volume_linear = clampf(loud, 0.0, 1.0) * db_to_linear(CHIME_DB)
	voice.play()
