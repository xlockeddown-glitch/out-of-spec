class_name CuteLook
extends RefCounted
## Opt-in miniature look. All scene changes happen during construction.

static var _command_line: bool = OS.get_cmdline_user_args().has("cute_look=1") or OS.get_cmdline_user_args().has("cute_look")
static var _boxes: Dictionary = {}


static func enabled() -> bool:
	return _command_line or GameSettings.cute_look()


static func model_path(path: String) -> String:
	if not enabled() or path.is_empty():
		return path
	var alternate: String = "res://assets/voxels_cute/" + path.get_file()
	return alternate if ResourceLoader.exists(alternate) else path


## A flat-faced chamfered box with smooth shading over its bevels.
static func box_mesh(size: Vector3, bevel_fraction: float = 0.14) -> Mesh:
	var key := Vector4(size.x, size.y, size.z, bevel_fraction)
	if _boxes.has(key):
		return _boxes[key]
	var half: Vector3 = size * 0.5
	var bevel: float = clampf(bevel_fraction * minf(size.x, minf(size.y, size.z)), 0.0, minf(half.x, minf(half.y, half.z)) * 0.98)
	var inner: Vector3 = half - Vector3.ONE * bevel
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	# Each corner has three points, one on each adjacent face.
	for axis: int in range(3):
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for sign_axis: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = sign_axis
			var face: Array[Vector3] = []
			for signs: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var point := Vector3.ZERO
				point[axis] = sign_axis * half[axis]
				point[u] = signs.x * inner[u]
				point[v] = signs.y * inner[v]
				face.append(point)
			_add_polygon(face, [normal, normal, normal, normal], vertices, normals, indices)
		# Four strips parallel to this axis.
		for su: float in [-1.0, 1.0]:
			for sv: float in [-1.0, 1.0]:
				var nu := Vector3.ZERO
				var nv := Vector3.ZERO
				nu[u] = su
				nv[v] = sv
				var corner: Vector3 = nu * inner[u] + nv * inner[v]
				var along := Vector3.ZERO
				along[axis] = inner[axis]
				_add_polygon([corner - along + nu * bevel, corner + along + nu * bevel,
					corner + along + nv * bevel, corner - along + nv * bevel],
					[nu, nu, nv, nv], vertices, normals, indices)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var corner := Vector3(x * inner.x, y * inner.y, z * inner.z)
				var nx := Vector3(x, 0, 0)
				var ny := Vector3(0, y, 0)
				var nz := Vector3(0, 0, z)
				_add_polygon([corner + nx * bevel, corner + ny * bevel, corner + nz * bevel],
					[nx, ny, nz], vertices, normals, indices)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_boxes[key] = mesh
	return mesh


## Godot's front faces wind clockwise from outside.
static func _add_polygon(points: Array[Vector3], face_normals: Array[Vector3],
		vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> void:
	var start: int = vertices.size()
	var outward := Vector3.ZERO
	for normal: Vector3 in face_normals:
		outward += normal
	var reverse: bool = (points[1] - points[0]).cross(points[2] - points[0]).dot(outward) > 0.0
	vertices.append_array(PackedVector3Array(points))
	normals.append_array(PackedVector3Array(face_normals))
	for i: int in range(1, points.size() - 1):
		indices.append_array([start, start + i + 1, start + i] if reverse else [start, start + i, start + i + 1])


## Install once per camera, after its projection has been chosen.
static func install(camera: Camera3D) -> void:
	if not enabled() or camera.has_meta(&"cute_look_installed"):
		return
	camera.set_meta(&"cute_look_installed", true)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/cute_post.gdshader") as Shader
	material.render_priority = -127
	var post := MeshInstance3D.new()
	post.name = "CutePost"
	post.mesh = quad
	post.material_override = material
	post.extra_cull_margin = 16384.0
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(post)
	var scope: Node = camera.get_parent()
	var environment: WorldEnvironment = _nearby(scope, "WorldEnvironment") as WorldEnvironment
	var light: DirectionalLight3D = _nearby(scope, "DirectionalLight3D") as DirectionalLight3D
	if camera.is_inside_tree():
		var scene: Node = camera.get_tree().current_scene
		if environment == null:
			environment = _nearby(scene, "WorldEnvironment") as WorldEnvironment
		if light == null:
			light = _nearby(scene, "DirectionalLight3D") as DirectionalLight3D
	if environment != null and environment.environment != null:
		environment.environment = environment.environment.duplicate() as Environment
		var env: Environment = environment.environment
		env.ambient_light_color = env.ambient_light_color.lerp(Color("#C9B8E8"), 0.15)
		env.ssao_enabled = true
		env.ssao_radius = 0.6
		env.ssao_intensity = 1.0
		env.ssao_power = 1.2
	if light != null:
		light.shadow_blur = 2.5
		light.light_color = Color("#FFF0D8")


## Prefer the camera's own world, including scenes still entering the tree.
static func _nearby(scope: Node, type: String) -> Node:
	while scope != null:
		if scope.is_class(type):
			return scope
		var found: Array[Node] = scope.find_children("*", type, true, false)
		if not found.is_empty():
			return found[0]
		if scope is Viewport:
			break
		scope = scope.get_parent()
	return null
