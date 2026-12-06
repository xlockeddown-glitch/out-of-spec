class_name BiomeCrossing
extends RefCounted
## Tracks one rover's surface biome from horizontal positions.

## [PLACEHOLDER] How far to drive from the first sample inside the new biome.
const HOLD_M: float = 3.0
## [PLACEHOLDER] A larger step is a relocation. Rover top speed is 7.5 m/s
## (rover_controller max_speed_mps, more with upgrades) and a guest's poses arrive
## over the network, so a step of a second or more of top-speed driving, or a dropped
## packet or two, must still read as driving. Real relocations reset explicitly
## (rover_controller._unpark, CoopRovers._forget).
const JUMP_M: float = 25.0
## [PLACEHOLDER] Speed (m/s) at or below which the rover counts as parked.
const MOVING_MPS: float = 0.1

var _previous: Vector2
var _seeded: bool = false
var _current: StringName
var _candidate: StringName
var _entry: Vector2
var _biome_at: Callable


func _init(biome_at: Callable = Callable()) -> void:
	_biome_at = biome_at if biome_at.is_valid() else BiomeData.biome_at


## Forget everything when the rover is placed afresh; the next sample reseeds silently.
func reset() -> void:
	_seeded = false
	_current = &""
	_candidate = &""
	_entry = Vector2.ZERO


## Returns a phone line when a driven crossing has held long enough. A sample
## without `moving` only remembers the position, unless it is a jump.
func sample(at: Vector2, moving: bool = true) -> String:
	var step: float = at.distance_to(_previous)
	_previous = at
	if _seeded and step <= JUMP_M and (step == 0.0 or not moving):
		return ""
	var biome: StringName = _biome_at.call(at)
	if not _seeded or step > JUMP_M:
		_seeded = true
		_current = biome
		_candidate = biome
		return ""
	if biome != _candidate:
		_candidate = biome
		_entry = at
	if biome == _current or at.distance_to(_entry) < HOLD_M:
		return ""
	_current = biome
	var title: String = BiomeData.display_name(biome)
	if title.is_empty():
		return ""
	return "Entering %s." % title
