class_name BiomeCrossing
extends RefCounted
## Tracks one rover's surface biome from horizontal positions.

## [PLACEHOLDER] How far to drive from the first sample inside the new biome.
const HOLD_M: float = 3.0
## [PLACEHOLDER] A larger step is a relocation.
const JUMP_M: float = 4.0

var _previous: Vector2
var _seeded: bool = false
var _current: StringName
var _candidate: StringName
var _entry: Vector2
var _last_posted: StringName
var _biome_at: Callable


func _init(biome_at: Callable = Callable()) -> void:
	_biome_at = biome_at if biome_at.is_valid() else BiomeData.biome_at


## Forget the current position when the rover is placed afresh.
func reset() -> void:
	_seeded = false


## Returns a phone line when a driven crossing has held long enough.
func sample(at: Vector2, moving: bool = true) -> String:
	var step: float = at.distance_to(_previous)
	_previous = at
	if _seeded and step == 0.0:
		return ""
	var biome: StringName = _biome_at.call(at)
	if not _seeded or step > JUMP_M or not moving:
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
	if title.is_empty() or biome == _last_posted:
		return ""
	_last_posted = biome
	return "Entering %s." % title
