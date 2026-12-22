class_name OwnMoonModel
extends RefCounted
## What the farm's own moon is drawn with (OwnMoon), built from plain shapes until it has models of its
## own: the three rocks, the tug, the jar and its coins. The stand in the shop, the post by the landing
## field and the rock over the farm all use rock(). Only looks: every size and colour is a [PLACEHOLDER].
## No teal, amber or red: those three mean a reading (README, Palette).

const VOXELS_ACROSS: int = 26
const RINGS: int = 36
const SEGMENTS: int = 56
## Each rock: its two colours (the ground and the hollows), how long it is for its height, how rough,
## and its craters as [where, how wide (radians), how deep (of its radius)].
const LOOKS: Dictionary = {
	"snowball": { "ground": Color(0.93, 0.95, 0.97), "hollow": Color(0.66, 0.76, 0.86), "long": Vector3(1.0, 0.97, 1.0), "rough": 0.035,
		"craters": [[Vector3(0.5, 0.55, 0.7), 0.46, 0.17], [Vector3(-0.75, 0.2, 0.5), 0.32, 0.13], [Vector3(-0.1, 0.9, -0.4), 0.36, 0.14],
			[Vector3(0.1, -0.35, 0.95), 0.26, 0.11], [Vector3(0.9, 0.0, -0.5), 0.40, 0.15], [Vector3(-0.6, 0.3, -0.8), 0.44, 0.15],
			[Vector3(-0.2, 0.55, 0.85), 0.17, 0.09], [Vector3(0.95, 0.35, 0.2), 0.18, 0.09]] },
	"potato": { "ground": Color(0.66, 0.39, 0.24), "hollow": Color(0.44, 0.24, 0.16), "long": Vector3(1.0, 0.56, 0.62), "rough": 0.13,
		"craters": [[Vector3(0.45, 0.7, 0.5), 0.32, 0.12], [Vector3(-0.6, 0.45, 0.6), 0.26, 0.10], [Vector3(-0.2, 0.8, -0.5), 0.30, 0.10],
			[Vector3(0.7, -0.1, -0.7), 0.30, 0.10]] },
	"thimble": { "ground": Color(0.30, 0.31, 0.36), "hollow": Color(0.62, 0.59, 0.57), "long": Vector3(1.0, 0.92, 0.95), "rough": 0.06,
		"craters": [[Vector3(0.35, 0.45, 0.82), 0.80, 0.42]] },
}
const CREAM: Color = ScopeTheme.ENAMEL_TOP
const CLAY: Color = ScopeTheme.TERRA
const DARK: Color = ScopeTheme.GLASS_LINE
const BRASS: Color = ScopeTheme.GOLD
const GLASS := Color(0.80, 0.90, 0.96, 0.22)
const LAMP := Color(1.0, 0.93, 0.80)
const JAR_RADIUS: float = 0.34
const JAR_HEIGHT: float = 0.95
const COINS_A_LAYER: int = 5

static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _stone: StandardMaterial3D


## The rock `id`, `across_m` wide, centred. Unknown ones are the first.
static func rock(id: String, across_m: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "Rock"
	node.mesh = rock_mesh(id if LOOKS.has(id) else "snowball")
	if _stone == null:
		_stone = StandardMaterial3D.new()
		_stone.vertex_color_use_as_albedo = true
		_stone.vertex_color_is_srgb = true
		_stone.roughness = 0.95
	node.material_override = _stone
	node.scale = Vector3.ONE * across_m * 0.5
	return node


## The rock's mesh, 2 across: soft in the cute look, cubes in the classic one.
static func rock_mesh(id: String) -> ArrayMesh:
	var key: String = "%s:%s" % [id, CuteLook.enabled()]
	if not _meshes.has(key):
		_meshes[key] = _soft(id) if CuteLook.enabled() else _cubes(id)
	return _meshes[key]


static func _noise(id: String) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = LOOKS.keys().find(id) * 71 + 5
	noise.frequency = 1.1
	return noise


## How far out the ground is in the direction `way`, and how much of a hollow it is there (0 to 1).
static func _ground(look: Dictionary, noise: FastNoiseLite, way: Vector3) -> Vector2:
	var long: Vector3 = look["long"]
	# An ellipsoid's radius, then bumps, then the craters with a low rim.
	var out: float = 1.0 / (way / long).length()
	out *= 1.0 + look["rough"] * noise.get_noise_3dv(way * 1.6) * 2.0
	var hollow: float = 0.0
	for crater: Array in look["craters"]:
		var wide: float = crater[1]
		var off: float = way.angle_to((crater[0] as Vector3).normalized()) / wide
		if off < 1.0:
			out *= 1.0 - crater[2] * (1.0 - off * off)
			hollow = maxf(hollow, 1.0 - off * off * off)
		out *= 1.0 + 0.22 * crater[2] * exp(-pow((off - 1.05) / 0.16, 2.0))
	return Vector2(minf(out, 1.0), hollow)


static func _tint(look: Dictionary, noise: FastNoiseLite, at: Vector3, hollow: float) -> Color:
	var made: Color = (look["ground"] as Color).lerp(look["hollow"], smoothstep(0.1, 0.8, hollow))
	return made.darkened(clampf(0.10 * noise.get_noise_3dv(at * 5.0) + 0.04, 0.0, 0.2))


static func _soft(id: String) -> ArrayMesh:
	var look: Dictionary = LOOKS[id]
	var noise: FastNoiseLite = _noise(id)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in RINGS + 1:
		for segment: int in SEGMENTS:
			var up: float = PI * ring / RINGS
			var round: float = TAU * segment / SEGMENTS
			var way := Vector3(sin(up) * cos(round), cos(up), sin(up) * sin(round))
			var ground: Vector2 = _ground(look, noise, way)
			surface.set_color(_tint(look, noise, way, ground.y))
			surface.add_vertex(way * ground.x)
	for ring: int in RINGS:
		for segment: int in SEGMENTS:
			var next: int = (segment + 1) % SEGMENTS
			var a: int = ring * SEGMENTS + segment
			var b: int = ring * SEGMENTS + next
			var c: int = a + SEGMENTS
			var d: int = b + SEGMENTS
			for corner: int in [a, b, c, b, d, c]:
				surface.add_index(corner)
	surface.generate_normals()
	return surface.commit()


static func _cubes(id: String) -> ArrayMesh:
	var look: Dictionary = LOOKS[id]
	var noise: FastNoiseLite = _noise(id)
	var cube: float = 2.0 / VOXELS_ACROSS
	var filled: Dictionary[Vector3i, float] = {}
	for x: int in VOXELS_ACROSS:
		for y: int in VOXELS_ACROSS:
			for z: int in VOXELS_ACROSS:
				var at: Vector3 = (Vector3(x, y, z) + Vector3.ONE * 0.5) * cube - Vector3.ONE
				if at.length() > 1.0:
					continue
				var ground: Vector2 = _ground(look, noise, at.normalized())
				if at.length() <= ground.x:
					filled[Vector3i(x, y, z)] = ground.y
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell: Vector3i in filled:
		for face: Dictionary in VoxelRock._FACES:
			if filled.has(cell + (face["n"] as Vector3i)):
				continue
			surface.set_normal(Vector3(face["n"]))
			surface.set_color(_tint(look, noise, Vector3(cell) * 0.7, filled[cell]))
			for corner: int in [0, 1, 2, 0, 2, 3]:
				surface.add_vertex((Vector3(cell) + face["q"][corner]) * cube - Vector3.ONE)
	return surface.commit()


# --- The tug ---------------------------------------------------------------------

## A tug some 3 m long, its nose to -Z (so look_at() turns it), its hook at HOOK.
const HOOK := Vector3(0.0, 0.1, 1.5)


static func tug() -> Node3D:
	var made := Node3D.new()
	made.name = "Tug"
	_box(made, Vector3(0.0, 0.0, 0.0), Vector3(1.5, 0.9, 2.4), CREAM)
	_box(made, Vector3(0.0, -0.28, 0.0), Vector3(1.6, 0.26, 2.5), CLAY)
	_box(made, Vector3(0.0, 0.75, -0.35), Vector3(1.1, 0.75, 1.0), CREAM)
	_box(made, Vector3(0.0, 0.82, -0.88), Vector3(0.9, 0.42, 0.08), DARK)
	_box(made, Vector3(0.0, 1.17, -0.35), Vector3(1.25, 0.12, 1.15), CLAY)
	for side: float in [-1.0, 1.0]:
		var can := _drum(made, Vector3(side * 1.0, 0.05, 0.55), 0.34, 1.3, DARK)
		can.rotation_degrees.x = 90.0
		var ring := _drum(made, Vector3(side * 1.0, 0.05, 1.22), 0.40, 0.14, BRASS)
		ring.rotation_degrees.x = 90.0
	for side: float in [-1.0, 1.0]:  # it looks where it is going, as the rovers do
		_ball(made, Vector3(side * 0.3, 1.38, -0.72), 0.24, Color.WHITE)
		_ball(made, Vector3(side * 0.3, 1.42, -0.89), 0.12, ScopeTheme.SHADOW)
	_box(made, HOOK + Vector3(0.0, 0.0, -0.18), Vector3(0.3, 0.3, 0.36), BRASS)
	made.add_child(lamp(Vector3(0.0, 1.35, 0.1), 0.16, 5.0))
	return made


## The tug's white lamp. Its light stays near it.
static func lamp(at: Vector3, radius: float, reach_m: float) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Lamp"
	holder.position = at
	var bulb := MeshInstance3D.new()
	bulb.mesh = TunnelLook.sphere(radius)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = LAMP
	bulb.material_override = skin
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(bulb)
	var light := OmniLight3D.new()
	light.light_color = LAMP
	light.light_energy = 1.1
	light.omni_range = reach_m
	light.shadow_enabled = false
	light.position = at.normalized() * radius * 3.0
	holder.add_child(light)
	return holder


# --- The jar ---------------------------------------------------------------------

## A glass jar standing on y 0 with its coins in it: `share` of COINS (0 to 1), at least one for any credit.
static func jar(share: float, coins_most: int) -> Node3D:
	var made := Node3D.new()
	made.name = "Jar"
	var wall := MeshInstance3D.new()
	wall.name = "Glass"
	var mesh := TunnelLook.cylinder(JAR_RADIUS, JAR_HEIGHT)
	mesh.cap_top = false
	wall.mesh = mesh
	wall.position.y = JAR_HEIGHT * 0.5
	var skin := StandardMaterial3D.new()
	skin.albedo_color = GLASS
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.roughness = 0.1
	wall.material_override = skin
	made.add_child(wall)
	_drum(made, Vector3(0.0, 0.02, 0.0), JAR_RADIUS + 0.02, 0.04, CREAM)
	for at: float in [JAR_HEIGHT - 0.03, JAR_HEIGHT - 0.12]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = JAR_RADIUS - 0.01
		torus.outer_radius = JAR_RADIUS + 0.03
		ring.mesh = torus
		ring.position.y = at
		ring.material_override = TunnelLook.flat_mat(CREAM)
		made.add_child(ring)
	var many: int = clampi(ceili(share * coins_most - 0.0001), 0, coins_most)
	for i: int in many:
		made.add_child(_coin(i, coins_most))
	return made


## Coin `i` where it came to rest: five round a layer, each layer turned a little.
static func _coin(i: int, coins_most: int) -> MeshInstance3D:
	@warning_ignore("integer_division")
	var layer: int = i / COINS_A_LAYER
	var layers: int = maxi(ceili(float(coins_most) / COINS_A_LAYER), 1)
	var thick: float = (JAR_HEIGHT * 0.84) / layers
	var way: float = TAU * (i % COINS_A_LAYER) / COINS_A_LAYER + layer * 0.55
	var coin := MeshInstance3D.new()
	coin.name = "Coin%d" % i
	var mesh := TunnelLook.cylinder(0.135, thick * 0.62)
	mesh.radial_segments = 16
	coin.mesh = mesh
	coin.position = Vector3(cos(way) * 0.17, 0.05 + thick * (layer + 0.4), sin(way) * 0.17)
	coin.rotation_degrees = Vector3(7.0 * sin(i * 2.4), 0.0, 7.0 * cos(i * 1.7))
	coin.material_override = ShowpieceModel._metal(BRASS, 0.5)
	return coin


# --- Shapes ----------------------------------------------------------------------

static func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var made: MeshInstance3D = TunnelLook.part(CuteLook.box_mesh(size, 0.2) if CuteLook.enabled() else TunnelLook.box(size), at, TunnelLook.flat_mat(color))
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(made)
	return made


static func _ball(parent: Node3D, at: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var made: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(radius) if CuteLook.enabled() else VoxelShapes.ball(radius * 2.0, 5), at, TunnelLook.flat_mat(color))
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(made)
	return made


static func _drum(parent: Node3D, at: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := TunnelLook.cylinder(radius, height)
	mesh.radial_segments = 20 if CuteLook.enabled() else 8
	mesh.rings = 1
	var made: MeshInstance3D = TunnelLook.part(mesh, at, TunnelLook.flat_mat(color))
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(made)
	return made
