class_name GroundSounds
extends RefCounted
## Only visible surfaces. In particular, never ask what is buried under a tyre.
const ROLLS: Dictionary[StringName, AudioStream] = {
	&"road": preload("res://assets/sounds/roll_road.wav"),
	&"dust": preload("res://assets/sounds/roll_dust.wav"),
	&"stone": preload("res://assets/sounds/roll_stone.wav"),
	&"soil": preload("res://assets/sounds/roll_soil.wav"),
	&"ice": preload("res://assets/sounds/roll_ice.wav"),
	&"wet": preload("res://assets/sounds/roll_wet.wav"),
	&"metal": preload("res://assets/sounds/roll_metal.wav"),
}

var _boots: Dictionary[StringName, Array] = {}
var _next: Dictionary[StringName, int] = {}
var _up: bool = false


func _init() -> void:
	for kind: StringName in ROLLS:
		var takes: Array[AudioStream] = []
		for i: int in 3:
			takes.append(load("res://assets/sounds/boot_%s%d.wav" % [kind, i]) as AudioStream)
		_boots[kind] = takes


func take(kind: StringName) -> AudioStream:
	var i: int = _next.get(kind, 0)
	_next[kind] = (i + 1) % 3
	return _boots[kind][i]


## One in two contacts, as in the crawlspaces. Dropping out of a walk isn't a step.
func landed(model: WalkerModel, grounded: bool) -> bool:
	var moving: bool = grounded and model != null and model.speed_mps >= WalkerMotion.MOVING_MPS
	var up: bool = moving and cos(model._motion._phase) > 0.0
	var down: bool = moving and _up and not up
	_up = up
	return down


static func surface(pos: Vector3, grid: FarmGrid, zone: String) -> StringName:
	var at := Vector2(pos.x, pos.z)
	match zone:
		ZoneDepth.ZONE: return &"wet" if TunnelRock.drawn_ground_m(at) < TunnelRock.WATER_M else &"stone"
		IceDepth.ZONE, PolarDepth.ZONE: return &"ice"
		AquiferDepth.ZONE: return &"wet" if AquiferDepth.wading_at(at) else &"stone"
		VallesDepth.ZONE: return &"dust"
	if zone != "":
		return &"stone"
	if Footbridge.carries(at):
		return &"stone"
	if Terrain.water_depth_m(at) > 0.0 or PitWater.is_wading(at):
		return &"wet"
	if grid != null:
		var crop: Vector3i = grid.world_to_cell(pos)
		if GameState.plantings.has(crop) or (GameState.tilled_cells.has(crop) and GameState.field_problem(crop) == ""):
			return &"soil"
	var cell: Vector2i = Terrain.cell_at(at)
	if BiomeData.is_plaza_cell(cell):
		return &"metal"
	if BiomeData.is_road_cell(cell) and BiomeData.on_road(at):
		return &"road"
	match BiomeData.biome_at(at):
		&"basalt_ridge": return &"stone"
		&"frost_flats": return &"ice"
	return &"dust"
