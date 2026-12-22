class_name CuteSpiderLooks
extends RefCounted
## Slice 461, stage 1: three trial looks for a cuter tarantula, built in code from one
## skeleton so that they can be compared side by side. Nothing in the game uses this yet.
## The spider faces -Z, stands on y = 0 and is about 0.9 across its feet; whoever places it
## gives it its size. Every number below is a [PLACEHOLDER].

enum Style { BLOCKS, PLUSH, VOXELS }

const CURLYHAIR_ID: String = "curlyhair"
## Body roll, in degrees: the slightly tilted stance.
const TILT_DEG: float = 6.0
const VOXEL: float = 0.028
## How far a fine voxel's light follows the round shape, not its own flat face.
const SOFT_LIGHT: float = 0.65
const HIP_Z: PackedFloat32Array = [-0.2, -0.12, -0.03, 0.05]
const REACH_DEG: PackedFloat32Array = [58.0, 24.0, -16.0, -54.0]
## Shell fur on the plush look: how many shells, and how far the last stands out.
const FUR_SHELLS: int = 6
const FUR_LONG: float = 0.03

const FELT_SHADER: String = """
shader_type spatial;
uniform vec3 tint : source_color;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec2 grain_size = vec2(6.0, 3.0);
void fragment() {
	float g = texture(grain, UV * grain_size).r;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 c = tint * (0.84 + 0.32 * g);
	ALBEDO = mix(c, c * 1.5 + vec3(0.08), edge * 0.8);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
"""

const FUR_SHADER: String = """
shader_type spatial;
uniform vec3 tint : source_color;
uniform sampler2D strands : repeat_enable, filter_linear;
uniform float layer = 0.5;
void fragment() {
	float s = texture(strands, UV * vec2(14.0, 7.0)).r;
	if (s < mix(0.3, 0.8, layer)) {
		discard;
	}
	ALBEDO = tint * (0.85 + 0.55 * layer);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

static var _fur: Shader
static var _strands: NoiseTexture2D
static var _grain: NoiseTexture2D
static var _felt: Shader


static func palette(species_id: String) -> Dictionary:
	if species_id == RareSpiderLook.BANDED_ID:
		return {
			"abdomen": ScopeTheme.SHADOW.lightened(0.06), "prosoma": ScopeTheme.GLASS_LINE.lightened(0.3),
			"leg": ScopeTheme.GLASS_LINE.lightened(0.08), "sock": ScopeTheme.ENAMEL_TOP,
			"muzzle": ScopeTheme.GLASS_LINE.lightened(0.45), "curl": Color.TRANSPARENT,
			"band": ScopeTheme.AMBER, "trim": ScopeTheme.ENAMEL_TOP, "leg_len": 1.12,
		}
	return {
		"abdomen": Color(0.33, 0.2, 0.14), "prosoma": Color(0.5, 0.32, 0.19),
		"leg": Color(0.29, 0.18, 0.13), "sock": Color(0.96, 0.82, 0.6),
		"muzzle": Color(0.66, 0.46, 0.28), "curl": Color(0.9, 0.66, 0.32),
		"band": Color.TRANSPARENT, "trim": Color.TRANSPARENT, "leg_len": 1.0,
	}


## The skeleton: balls ("c" centre, "r" radii) and limbs ("a" to "b", "w" thick), each with
## a colour and a "kind": fur, sock, curl, eye, shine or mark.
static func parts(species_id: String, tilt_deg: float = TILT_DEG) -> Array[Dictionary]:
	var p: Dictionary = palette(species_id)
	var out: Array[Dictionary] = []
	var tilt := Basis(Vector3.BACK, deg_to_rad(tilt_deg))
	var pivot := Vector3(0.0, 0.12, 0.0)
	var body: Array[Dictionary] = []
	var abdomen_c := Vector3(0.0, 0.27, 0.27)
	var abdomen_r := Vector3(0.26, 0.23, 0.28)
	body.append(_ball("Abdomen", abdomen_c, abdomen_r, p["abdomen"], "fur", true))
	body.append(_ball("Prosoma", Vector3(0.0, 0.2, -0.11), Vector3(0.2, 0.15, 0.2), p["prosoma"], "fur", true))
	if (p["band"] as Color).a > 0.0:
		body.append(_ball("Band", abdomen_c, Vector3(abdomen_r.x * 1.04, abdomen_r.y * 1.04, 0.075), p["band"], "mark"))
		body.append(_ball("BandTrim", abdomen_c + Vector3(0, 0, -0.105), Vector3(abdomen_r.x * 0.98, abdomen_r.y * 0.98, 0.028), p["trim"], "mark"))
	if (p["curl"] as Color).a > 0.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = 461
		for i: int in 16:
			var around: float = TAU * (float(i) + rng.randf() * 0.6) / 16.0 * 2.618
			var up: float = lerpf(0.1, 0.95, float(i) / 15.0)
			var dir := Vector3(cos(around) * sqrt(1.0 - up * up), up, sin(around) * sqrt(1.0 - up * up))
			var curl: Dictionary = _ball("Curl%d" % i, abdomen_c + dir * abdomen_r * 0.99, Vector3.ONE * 0.03, p["curl"], "curl")
			curl["dir"] = dir
			curl["spin"] = rng.randf() * TAU
			body.append(curl)
	for side: float in [-1.0, 1.0]:
		var s: String = "L" if side < 0.0 else "R"
		body.append(_ball("Chelicera" + s, Vector3(0.06 * side, 0.11, -0.29), Vector3(0.06, 0.072, 0.058), p["muzzle"], "fur"))
		# Eight eyes: two large in front, six small around them.
		var eye_c := Vector3(0.085 * side, 0.25, -0.265)
		body.append(_ball("Eye" + s, eye_c, Vector3.ONE * 0.058, Color(0.03, 0.03, 0.05), "eye"))
		body.append(_ball("Shine" + s, eye_c + Vector3(0.02, 0.03, -0.042), Vector3.ONE * 0.02, Color(0.8, 0.84, 0.88), "shine"))
		body.append(_ball("EyeIn" + s, Vector3(0.033 * side, 0.318, -0.225), Vector3.ONE * 0.021, Color(0.03, 0.03, 0.05), "eye"))
		body.append(_ball("EyeOut" + s, Vector3(0.152 * side, 0.265, -0.2), Vector3.ONE * 0.023, Color(0.03, 0.03, 0.05), "eye"))
		body.append(_ball("EyeBack" + s, Vector3(0.065 * side, 0.34, -0.16), Vector3.ONE * 0.018, Color(0.03, 0.03, 0.05), "eye"))
		# Pedipalps, held up like hands.
		var palm := Vector3(0.205 * side, 0.25, -0.375)
		body.append(_limb("PalpArm" + s, Vector3(0.15 * side, 0.14, -0.22), Vector3(0.215 * side, 0.15, -0.33), 0.042, p["leg"], "fur"))
		body.append(_limb("PalpHand" + s, Vector3(0.215 * side, 0.15, -0.33), palm, 0.042, p["leg"], "fur"))
		body.append(_ball("PalpMitt" + s, palm, Vector3.ONE * 0.055, p["sock"], "sock"))
		body.append(_limb("Spinneret" + s, Vector3(0.035 * side, 0.2, 0.52), Vector3(0.05 * side, 0.22, 0.59), 0.026, p["muzzle"], "fur"))
	for part: Dictionary in body:
		for key: String in ["c", "a", "b"]:
			if part.has(key):
				part[key] = pivot + tilt * ((part[key] as Vector3) - pivot)
		part["basis"] = tilt
		out.append(part)
	# Eight short legs with socks.
	var reach: float = p["leg_len"]
	for side: float in [-1.0, 1.0]:
		for i: int in HIP_Z.size():
			var leg: String = "Leg_%s_%d" % ["L" if side < 0.0 else "R", i]
			var yaw: float = deg_to_rad(REACH_DEG[i])
			var way := Vector3(side * cos(yaw), 0.0, -sin(yaw))
			var hip: Vector3 = pivot + tilt * (Vector3(0.14 * side, 0.18, HIP_Z[i]) - pivot)
			var knee: Vector3 = Vector3(0.14 * side, 0.27, HIP_Z[i]) + way * 0.13 * reach
			var foot: Vector3 = Vector3(0.14 * side, 0.065, HIP_Z[i]) + way * 0.27 * reach
			out.append(_limb(leg + "_Thigh", hip, knee, 0.058, p["leg"], "fur"))
			out.append(_ball(leg + "_Knee", knee, Vector3.ONE * 0.064, p["leg"], "fur"))
			out.append(_limb(leg + "_Shin", knee, foot + Vector3.UP * 0.04, 0.054, p["leg"], "fur"))
			out.append(_ball(leg + "_Sock", foot, Vector3(0.07, 0.062, 0.07), p["sock"], "sock"))
	return out


static func build(species_id: String, style: Style) -> Node3D:
	var root := Node3D.new()
	root.name = &"CuteSpider"
	# Fine voxels stay square to their grid: a tilt only makes them noisy.
	var list: Array[Dictionary] = parts(species_id, 0.0 if style == Style.VOXELS else TILT_DEG)
	match style:
		Style.BLOCKS:
			_build_blocks(root, list)
		Style.PLUSH:
			_build_plush(root, list)
		Style.VOXELS:
			_build_voxels(root, list)
	return root


## Triangles and mesh nodes in a built spider.
static func cost(spider: Node3D) -> Vector2i:
	var triangles: int = 0
	var meshes: int = 0
	for node: Node in spider.find_children("*", "MeshInstance3D", true, false):
		meshes += 1
		triangles += (node as MeshInstance3D).mesh.get_faces().size() / 3
	return Vector2i(triangles, meshes)


static func _ball(called: String, c: Vector3, r: Vector3, color: Color, kind: String, big: bool = false) -> Dictionary:
	return { "n": called, "c": c, "r": r, "col": color, "kind": kind, "big": big, "basis": Basis.IDENTITY }


static func _limb(called: String, a: Vector3, b: Vector3, w: float, color: Color, kind: String) -> Dictionary:
	return { "n": called, "a": a, "b": b, "w": w, "col": color, "kind": kind, "basis": Basis.IDENTITY }


## A basis whose Y runs from `a` to `b`.
static func _along(a: Vector3, b: Vector3) -> Basis:
	var y: Vector3 = (b - a).normalized()
	var x: Vector3 = y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))


static func _plain(color: Color, kind: String) -> Material:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	if kind == "eye":
		mat.roughness = 0.08
		mat.metallic_specular = 1.0
		mat.clearcoat_enabled = true
		mat.clearcoat_roughness = 0.05
	elif kind == "shine":
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


static func _add(root: Node3D, part: Dictionary, mesh: Mesh, at: Transform3D, mat: Material, tail: String = "") -> void:
	var node := MeshInstance3D.new()
	node.name = String(part["n"]) + tail
	node.mesh = mesh
	node.transform = at
	node.material_override = mat
	root.add_child(node)


# --- A: soft blocks -------------------------------------------------------------------

static func _build_blocks(root: Node3D, list: Array[Dictionary]) -> void:
	var mats: Dictionary = {}
	for part: Dictionary in list:
		var kind: String = part["kind"]
		var key: String = kind + str(part["col"])
		if not mats.has(key):
			mats[key] = _plain(part["col"], kind)
		var mat: Material = mats[key]
		if part.has("a"):
			var a: Vector3 = part["a"]
			var b: Vector3 = part["b"]
			var w: float = float(part["w"]) * 1.9
			var size := Vector3(w, a.distance_to(b) + w * 0.6, w)
			_add(root, part, CuteLook.box_mesh(size.snappedf(0.001), 0.3), Transform3D(_along(a, b), (a + b) * 0.5), mat)
			continue
		var r: Vector3 = part["r"]
		var at := Transform3D(part["basis"], part["c"])
		if kind == "curl":
			# A little block of fluff, standing proud and turned every which way.
			at.basis = Basis(part["dir"], part["spin"]) * _along(Vector3.ZERO, part["dir"])
			_add(root, part, CuteLook.box_mesh(Vector3(0.07, 0.035, 0.07), 0.3), at, mat)
		elif kind == "mark":
			_add(root, part, CuteLook.box_mesh((r * Vector3(1.66, 1.66, 2.0)).snappedf(0.001), 0.3), at, mat)
			_add(root, part, CuteLook.box_mesh((r * Vector3(1.2, 1.98, 2.0)).snappedf(0.001), 0.3), at, mat, "Y")
			_add(root, part, CuteLook.box_mesh((r * Vector3(1.98, 1.2, 2.0)).snappedf(0.001), 0.3), at, mat, "X")
		elif part["big"]:
			# A ball the way blocks make one: a core and a slab through it each way.
			_add(root, part, CuteLook.box_mesh((r * 1.6).snappedf(0.001), 0.3), at, mat)
			_add(root, part, CuteLook.box_mesh((r * Vector3(1.15, 1.92, 1.15)).snappedf(0.001), 0.3), at, mat, "Y")
			_add(root, part, CuteLook.box_mesh((r * Vector3(1.92, 1.15, 1.15)).snappedf(0.001), 0.3), at, mat, "X")
			_add(root, part, CuteLook.box_mesh((r * Vector3(1.15, 1.15, 1.92)).snappedf(0.001), 0.3), at, mat, "Z")
		else:
			var scale: float = 1.5 if kind == "shine" else 1.75
			_add(root, part, CuteLook.box_mesh((r * scale).snappedf(0.001), 0.3), at, mat)


# --- B: plush -------------------------------------------------------------------------

static func _felt_mat(color: Color) -> ShaderMaterial:
	if _felt == null:
		_felt = Shader.new()
		_felt.code = FELT_SHADER
		var noise := FastNoiseLite.new()
		noise.frequency = 0.09
		noise.fractal_octaves = 3
		_grain = NoiseTexture2D.new()
		_grain.width = 256
		_grain.height = 256
		_grain.seamless = true
		_grain.generate_mipmaps = true
		_grain.noise = noise
	var mat := ShaderMaterial.new()
	mat.shader = _felt
	mat.set_shader_parameter(&"tint", color)
	mat.set_shader_parameter(&"grain", _grain)
	return mat


static func _fur_mat(color: Color, layer: float) -> ShaderMaterial:
	if _fur == null:
		_fur = Shader.new()
		_fur.code = FUR_SHADER
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.frequency = 0.16
		_strands = NoiseTexture2D.new()
		_strands.width = 256
		_strands.height = 256
		_strands.seamless = true
		_strands.noise = noise
	var mat := ShaderMaterial.new()
	mat.shader = _fur
	mat.set_shader_parameter(&"tint", color)
	mat.set_shader_parameter(&"strands", _strands)
	mat.set_shader_parameter(&"layer", layer)
	return mat


static func _build_plush(root: Node3D, list: Array[Dictionary]) -> void:
	var mats: Dictionary = {}
	var big_ball := SphereMesh.new()
	big_ball.radius = 1.0
	big_ball.height = 2.0
	big_ball.radial_segments = 28
	big_ball.rings = 14
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 14
	ball.rings = 7
	var curl := TorusMesh.new()
	curl.inner_radius = 0.45
	curl.outer_radius = 1.0
	curl.rings = 10
	curl.ring_segments = 5
	for part: Dictionary in list:
		var kind: String = part["kind"]
		var key: String = kind + str(part["col"])
		if not mats.has(key):
			mats[key] = _plain(part["col"], kind) if kind in ["eye", "shine"] else _felt_mat(part["col"])
		var mat: Material = mats[key]
		if part.has("a"):
			var a: Vector3 = part["a"]
			var b: Vector3 = part["b"]
			var tube := CapsuleMesh.new()
			tube.radius = part["w"]
			tube.height = a.distance_to(b) + 2.0 * float(part["w"])
			tube.radial_segments = 12
			tube.rings = 3
			_add(root, part, tube, Transform3D(_along(a, b), (a + b) * 0.5), mat)
			continue
		var r: Vector3 = part["r"]
		var basis: Basis = part["basis"]
		if kind == "curl":
			# A loop of yarn standing on its edge, half sunk in the fur.
			var stand: Basis = Basis(part["dir"], part["spin"]) * _along(Vector3.ZERO, part["dir"]) * Basis(Vector3.RIGHT, PI / 2.0)
			_add(root, part, curl, Transform3D(stand.scaled_local(Vector3.ONE * 0.036), part["c"]), mat)
			continue
		if kind == "mark":
			# Proud of the fur around it.
			r += Vector3(FUR_LONG, FUR_LONG, 0.0)
		_add(root, part, big_ball if part["big"] or kind == "mark" else ball, Transform3D(basis.scaled_local(r), part["c"]), mat)
		if part["big"]:
			for i: int in FUR_SHELLS:
				var layer: float = float(i + 1) / float(FUR_SHELLS)
				var out: Vector3 = r + Vector3.ONE * FUR_LONG * layer
				_add(root, part, big_ball, Transform3D(basis.scaled_local(out), part["c"]), _fur_mat(part["col"], layer), "Fur%d" % i)


# --- C: fine voxels -------------------------------------------------------------------

static func _noise(cell: Vector3i) -> float:
	return float(hash(cell) & 0xffff) / 65535.0


static func _build_voxels(root: Node3D, list: Array[Dictionary]) -> void:
	# cell -> [colour, surface]: 0 fur, 1 eye, 2 shine.
	var cells: Dictionary[Vector3i, Array] = {}
	for part: Dictionary in list:
		var kind: String = part["kind"]
		var surface: int = 1 if kind == "eye" else (2 if kind == "shine" else 0)
		# Fur stands out a voxel here and there; socks and marks stay neat.
		var fluff: float = 0.05 if kind == "fur" else 0.0
		var lo: Vector3
		var hi: Vector3
		if part.has("a"):
			var w: Vector3 = Vector3.ONE * float(part["w"]) * 1.3
			lo = (part["a"] as Vector3).min(part["b"]) - w
			hi = (part["a"] as Vector3).max(part["b"]) + w
		else:
			var reach: float = maxf(part["r"].x, maxf(part["r"].y, part["r"].z)) * 1.6
			lo = (part["c"] as Vector3) - Vector3.ONE * reach
			hi = (part["c"] as Vector3) + Vector3.ONE * reach
			if kind in ["eye", "shine", "curl"]:
				cells[Vector3i(((part["c"] as Vector3) / VOXEL).floor())] = [part["col"], surface]
			if kind in ["shine", "curl"]:
				continue  # one voxel each
		var from := Vector3i((lo / VOXEL).floor())
		var to := Vector3i((hi / VOXEL).ceil())
		var inverse: Basis = (part["basis"] as Basis).inverse()
		for x: int in range(from.x, to.x + 1):
			for y: int in range(maxi(from.y, 0), to.y + 1):
				for z: int in range(from.z, to.z + 1):
					var cell := Vector3i(x, y, z)
					var at: Vector3 = (Vector3(cell) + Vector3.ONE * 0.5) * VOXEL
					var grow: float = 1.0 + fluff * (_noise(cell) - 0.45)
					var inside: bool
					if part.has("a"):
						var near: Vector3 = Geometry3D.get_closest_point_to_segment(at, part["a"], part["b"])
						inside = at.distance_to(near) < float(part["w"]) * grow
					else:
						inside = ((inverse * (at - (part["c"] as Vector3))) / (part["r"] as Vector3)).length() < grow
					if inside:
						cells[cell] = [part["col"], surface]
	var faces: Array[Array] = [
		[Vector3i.RIGHT, Vector3.UP, Vector3.BACK], [Vector3i.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3i.UP, Vector3.BACK, Vector3.RIGHT], [Vector3i.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3i.BACK, Vector3.RIGHT, Vector3.UP], [Vector3i.FORWARD, Vector3.UP, Vector3.RIGHT],
	]
	var verts: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var norms: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var cols: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray(), PackedColorArray()]
	for cell: Vector3i in cells:
		var surface: int = cells[cell][1]
		var color: Color = cells[cell][0]
		if surface == 0:
			# Lighter up top, and a little grain.
			var shade: float = 0.86 + 0.5 * float(cell.y) * VOXEL + 0.08 * _noise(cell + Vector3i(7, 3, 5))
			color = Color(color.r * shade, color.g * shade, color.b * shade)
		var mid: Vector3 = (Vector3(cell) + Vector3.ONE * 0.5) * VOXEL
		# Lit as the round thing it stands for, so the steps don't stripe.
		var round := Vector3.ZERO
		for x: int in range(-2, 3):
			for y: int in range(-2, 3):
				for z: int in range(-2, 3):
					if not cells.has(cell + Vector3i(x, y, z)):
						round += Vector3(x, y, z)
		round = round.normalized()
		for face: Array in faces:
			if cells.has(cell + (face[0] as Vector3i)):
				continue
			var n := Vector3(face[0] as Vector3i)
			var u: Vector3 = face[1]
			var v: Vector3 = face[2]
			var p0: Vector3 = mid + (n - u - v) * VOXEL * 0.5
			var p1: Vector3 = mid + (n + u - v) * VOXEL * 0.5
			var p2: Vector3 = mid + (n + u + v) * VOXEL * 0.5
			var p3: Vector3 = mid + (n - u + v) * VOXEL * 0.5
			for point: Vector3 in [p0, p2, p1, p0, p3, p2]:
				verts[surface].append(point)
				norms[surface].append(n.lerp(round, SOFT_LIGHT).normalized())
				cols[surface].append(color)
	var mesh := ArrayMesh.new()
	var kinds: Array[String] = ["fur", "eye", "shine"]
	for surface: int in 3:
		if verts[surface].is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts[surface]
		arrays[Mesh.ARRAY_NORMAL] = norms[surface]
		arrays[Mesh.ARRAY_COLOR] = cols[surface]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := _plain(Color.WHITE, kinds[surface]) as StandardMaterial3D
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	var node := MeshInstance3D.new()
	node.name = &"Voxels"
	node.mesh = mesh
	root.add_child(node)
