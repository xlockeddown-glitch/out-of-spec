extends RefCounted
## Closed rings of ice and snow. All profile sizes and colour blends are [PLACEHOLDER].

const BLUE := Color(0.23, 0.56, 0.81)


## Join each rim to the previous one, closing both ends with fans.
static func _ring(pile: CaveRocks.Pile, rim: PackedVector3Array, centre: Vector3, tint: Color,
		first: bool, last: bool) -> void:
	if first:
		pile.vertices.append(centre)
		pile.normals.append(Vector3.DOWN)
		pile.colors.append(tint)
	var start: int = pile.vertices.size()
	var n: int = rim.size()
	for i: int in n:
		var p: Vector3 = rim[i]
		pile.vertices.append(p)
		var out := Vector3(p.x - centre.x, 0.0, p.z - centre.z).normalized()
		pile.normals.append((out + Vector3.UP * (1.5 if last else 0.0)).normalized())
		pile.colors.append(tint)
		var a: int = start + i
		var b: int = start + (i + 1) % n
		if not first:
			pile.indices.append_array([a - n, b - n, a, a, b - n, b])
		if first or last:
			pile.indices.append_array([start - 1, b, a] if first else [start + n, a, b])
	if last:
		pile.vertices.append(centre)
		pile.normals.append(Vector3.UP)
		pile.colors.append(tint)


static func _crystal(pile: CaveRocks.Pile, rng: RandomNumberGenerator, base: Vector3, lean: Vector3,
		height: float, radius: float) -> Vector3:
	var turn: float = rng.randf_range(0.0, TAU)
	var shoulder: float = rng.randf_range(0.69, 0.80)
	var tip: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, turn) * radius * 0.26
	var widths: Array[float] = [0.83, 1.0, 0.90, 0.79, 0.18]
	var levels: Array[float] = [0.0, 0.16, shoulder, shoulder + 0.05, 0.98]
	var tones: Array[Color] = [BLUE.darkened(0.22), BLUE, PolarLook.ICE_PALE_BLUE, PolarLook.ICE_PALE_BLUE, PolarLook.ICE_WHITE]
	for row: int in levels.size():
		var t: float = levels[row]
		var centre: Vector3 = base + (lean + Vector3.UP * height) * t + tip * smoothstep(shoulder, 1.0, t)
		var rim := PackedVector3Array()
		# Paired corners cut narrow bevels between the broad faces.
		for i: int in 12:
			var angle: float = turn + TAU * floorf(i * 0.5) / 6.0 + (0.09 if i % 2 else -0.09)
			var offset := Vector3(cos(angle), 0.0, sin(angle)) * radius * widths[row]
			if row in [2, 3]:
				offset.y = sin(angle) * height * 0.037
			rim.append(centre + offset)
		_ring(pile, rim, centre + Vector3.UP * (height * 0.02 if row == 4 else 0.0), tones[row], row == 0, row == 4)
	return base + (lean + Vector3.UP * height) * (shoulder + 0.06) + Vector3.BACK * radius * 0.65


static func _mound(pile: CaveRocks.Pile, rng: RandomNumberGenerator, at: Vector3, size: Vector3) -> void:
	var edge := PackedVector3Array()
	for i: int in 16:
		var angle: float = TAU * i / 16.0
		edge.append(Vector3(cos(angle), 0.0, sin(angle)) * size * rng.randf_range(0.82, 1.0))
	for row: int in 3:
		var rim := PackedVector3Array()
		var centre: Vector3 = at + Vector3.UP * size.y * [0.0, 0.48, 0.89][row]
		for p: Vector3 in edge:
			rim.append(centre + p * [1.0, 0.87, 0.54][row])
		_ring(pile, rim, centre, PolarLook.ICE_PALE_BLUE if row == 0 else PolarLook.SNOW_WHITE, row == 0, row == 2)


static func spire(parent: Node3D, height: float, key: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	var ice := CaveRocks.Pile.new(PolarLook.SNOW_WHITE)
	var snow := CaveRocks.Pile.new(PolarLook.SNOW_WHITE)
	var side: float = rng.randf_range(0.24, 0.38) * (-1.0 if key % 2 else 1.0)
	var shoulder: Vector3 = _crystal(ice, rng, Vector3(-side * 0.5, 0.0, -0.08), Vector3(side, 0.0, 0.12),
			height, rng.randf_range(0.33, 0.40))
	var count: int = rng.randi_range(2, 4)
	for i: int in count:
		var turn: float = 0.42 + TAU * i / count + rng.randf_range(-0.24, 0.24)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		_crystal(ice, rng, out * 0.33, out * rng.randf_range(0.15, 0.27),
				height * (0.66 - 0.12 * i + rng.randf_range(-0.05, 0.05)), rng.randf_range(0.17, 0.23))
	_mound(snow, rng, Vector3.ZERO, Vector3(0.74, 0.24, 0.70))
	_mound(snow, rng, shoulder, Vector3(0.24, 0.11, 0.15))
	var spike := TunnelLook.part(ice.broken(), Vector3.ZERO, _ice_material())
	spike.name = "Spike"
	parent.add_child(spike)
	parent.add_child(TunnelLook.part(snow.mesh(), Vector3.ZERO, VoxelRock.material()))


static func _ice_material() -> StandardMaterial3D:
	var mat := PolarLook.ice_mat(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	return mat
