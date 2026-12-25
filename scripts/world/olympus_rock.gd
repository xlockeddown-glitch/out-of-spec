class_name OlympusRock
extends TunnelRock
## The Olympus Mons caves' rock: TunnelRock, but it follows this zone's depth (TunnelRock's own
## _enter_tree is not edited, so this replaces it, with no super) and paints the rock blocks in
## dark basalt and the floor in ash, with the arches and lights to match.


var _breakdown: Array[Rect2i] = []


func _enter_tree() -> void:
	# Before any child's _ready: the map is the one the rover is at.
	ZoneDepth.follow(GameState.rover_depth, GameState.world_seed, GameClock.get_day_index(), OlympusDepth.ZONE)


func _ready() -> void:
	if ZoneDepth.local_depth >= OlympusDepth.BLOCK_FROM_DEPTH and not ZoneDepth.local_layout.is_empty():
		_breakdown = ZoneDepth.local_layout["blocks"]
	super._ready()
	_apply_olympus_look()
	_cave_light.call_deferred(Color("#FFCCAA"), Color("#FFE0AC"), Color8(68, 32, 42))


## The slabs replace the wall meshes on their cells. TunnelRock still builds the collision.
func _is_drawn(cell: Vector2i) -> bool:
	for block: Rect2i in _breakdown:
		if block.has_point(cell):
			return false
	return super._is_drawn(cell)


func _apply_olympus_look() -> void:
	_repaint_blocks(func(origin: Vector3, base_col: Color) -> Color:
		var h: int = OlympusLook.hash_int(roundi(origin.x * 2.0), roundi(origin.z * 2.0), roundi(origin.y * 4.0) + 83)
		var frac: float = float(h % 100) / 100.0
		if origin.y > 0.3:
			var tone: Color = OlympusLook.BLOCK_TONES[h % OlympusLook.BLOCK_TONES.size()]
			return base_col.lerp(tone, 0.55 + frac * 0.25)
		else:
			return base_col.lerp(OlympusLook.FLOOR_ASH, 0.4 + frac * 0.2))
	for middle: Vector3 in _lintels:
		var lintel: StandardMaterial3D = _lintels[middle]
		lintel.albedo_color = Color(OlympusLook.BASALT_GREY, lintel.albedo_color.a)
		lintel.roughness = OlympusLook.ROCK_ROUGHNESS
	for middle: Vector3 in _lintel_trims:
		var trim: StandardMaterial3D = _lintel_trims[middle]
		trim.albedo_color = Color(OlympusLook.EMBER_ORANGE, trim.albedo_color.a)
	for child: Node in get_children():
		if child is OmniLight3D:
			var light := child as OmniLight3D
			if light.light_color.is_equal_approx(TunnelRock.AMBER):
				light.light_color = OlympusLook.EMBER_ORANGE
