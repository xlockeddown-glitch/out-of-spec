class_name PolarRock
extends TunnelRock
## The Polar Caps' rock: TunnelRock, but it follows this zone's depth (TunnelRock's own
## _enter_tree is not edited, so this replaces it, with no super) and paints the blocks in layered
## white and pale-blue ice and the floor in packed snow, with the arches and lights to match.


func _enter_tree() -> void:
	# Before any child's _ready: the map is the one the rover is at.
	ZoneDepth.follow(GameState.rover_depth, GameState.world_seed, GameClock.get_day_index(), PolarDepth.ZONE)


func _ready() -> void:
	super._ready()
	_apply_polar_look()


## TunnelRock builds a fresh mesh and ShaderMaterial per zone. The ledge inherits it too.
func _cute_rock(node: MultiMeshInstance3D, stone: StandardMaterial3D) -> void:
	super._cute_rock(node, stone)
	var skin := (node.multimesh.mesh as BoxMesh).material as ShaderMaterial
	skin.set_shader_parameter("polar_ice", true)
	skin.set_shader_parameter("cap_blue", PolarLook.Forms.BLUE)
	skin.set_shader_parameter("cap_frost", PolarLook.ICE_PALE_BLUE)
	skin.set_shader_parameter("cap_snow", PolarLook.SNOW_WHITE)
	skin.set_shader_parameter("packed_snow", PolarLook.FLOOR_SNOW)


func _apply_polar_look() -> void:
	if has_node("Blocks"):
		_repaint_blocks(func(origin: Vector3, base_col: Color) -> Color:
			var h: int = PolarLook.hash_int(roundi(origin.x * 2.0), roundi(origin.z * 2.0), roundi(origin.y * 4.0) + 97)
			var frac: float = float(h % 100) / 100.0
			if origin.y > 0.3:
				# Layers of ice and dust up the walls: a band per step of height.
				var band: int = absi(int(floor(origin.y * 1.6)) + (h % 2)) % PolarLook.LAYER_TONES.size()
				return base_col.lerp(PolarLook.LAYER_TONES[band], 0.5 + frac * 0.25)
			else:
				return base_col.lerp(PolarLook.FLOOR_SNOW, 0.45 + frac * 0.2))
	for middle: Vector3 in _lintels:
		var lintel: StandardMaterial3D = _lintels[middle]
		lintel.albedo_color = Color(PolarLook.ICE_PALE_BLUE, lintel.albedo_color.a)
		lintel.roughness = PolarLook.ROCK_ROUGHNESS
	for middle: Vector3 in _lintel_trims:
		var trim: StandardMaterial3D = _lintel_trims[middle]
		trim.albedo_color = Color(PolarLook.SNOW_WHITE, trim.albedo_color.a)
	for child: Node in get_children():
		if child is OmniLight3D:
			var light := child as OmniLight3D
			if light.light_color.is_equal_approx(TunnelRock.AMBER):
				light.light_color = PolarLook.ICE_WHITE
