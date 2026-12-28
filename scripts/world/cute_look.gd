class_name CuteLook
extends RefCounted
## The rounded miniature look the whole game is drawn in. All scene changes happen during construction.

## sRGB swatches. Ground mesh colours are converted to linear before packing.
const SAND := Color("#F0CD8C")
const RIM := Color("#C58F55")
const CLAY := Color("#D98F62")
const CREAM := Color("#FFE0A6")
const BIOMES: Dictionary[StringName, Color] = {
	&"farm": Color("#75B660"),
	&"badlands": Color("#C47058"),
	&"basalt_ridge": Color("#806883"),
	&"frost_flats": Color("#B9B9E4"),
	&"landing_field": CLAY,
	&"lab_quarter": Color("#D6A787"),
}
const SKY := Color("#82BCEC")
const HORIZON := Color("#FFC9A3")
const HAZE := Color("#E3BCA9")
const FRAME := Color("#794536")
const SUN := Color("#FFE6BF")
const AMBIENT := Color("#B9AFE3")

## How much bigger than the classic rover the mascot is drawn (look only). 1.0 is the same size.
## Not a const, so a test can draw it at another size.
static var rover_scale: float = 1.0
## Rover-local steering readout on the cute cab roof, back middle, before rover_scale.
const ROVER_READOUT_AT := Vector3(0.0, 1.48, 0.84)
## Contact shadows sit this far over the rover's ground, above the cute soil tiles' tops.
const BLOB_LIFT_M: float = 0.05
## Cute soil tiles are lowered by this so their tops sit just over the ground, where
## the tyres and boots stand (the voxel tiles' tops are 0.15 m up).
const SOIL_DROP_M: float = 0.12

## The sun's shadow blur [PLACEHOLDER]. The default shadow filter takes few samples, so a wider blur
## breaks up into dots (it was 2.5). A scene may ask for less: the farm does, its shadow map is finer.
const SHADOW_BLUR: float = 0.6

static var _pad_textures: Dictionary[float, ImageTexture] = {}
static var _boxes: Dictionary = {}
static var _blob: GradientTexture2D = null


## The file that is drawn for `path`: its namesake in voxels_cute, or `path` itself where there is none.
static func model_path(path: String) -> String:
	if path.is_empty():
		return path
	var alternate: String = "res://assets/voxels_cute/" + path.get_file()
	return alternate if ResourceLoader.exists(alternate) else path


## Metre tiles with rounded corners and a continuous sandy lip on the landing pads.
static func cream_pad(half_m: float) -> StandardMaterial3D:
	if not _pad_textures.has(half_m):
		const DENSITY := 32
		var side := roundi(2.0 * half_m * DENSITY)
		var image := Image.create(side, side, false, Image.FORMAT_RGB8)
		for y: int in side:
			for x: int in side:
				var at := (Vector2(x, y) + Vector2.ONE * 0.5) / DENSITY
				var corner := ((at - at.floor() - Vector2.ONE * 0.5).abs() - Vector2.ONE * 0.36).maxf(0.0)
				var tile := CREAM.lerp(RIM, smoothstep(0.08, 0.15, corner.length()) * 0.65)
				var offset := (at - Vector2.ONE * half_m).abs()
				var inset := half_m - maxf(offset.x, offset.y)
				image.set_pixel(x, y, CLAY.lerp(tile, smoothstep(0.04, 0.21, inset)))
		image.generate_mipmaps()
		_pad_textures[half_m] = ImageTexture.create_from_image(image)
	var material := StandardMaterial3D.new()
	# Match the muted path tiles under the field's noon lighting.
	material.albedo_color = Color(0.82, 0.82, 0.86)
	material.albedo_texture = _pad_textures[half_m]
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.roughness = 0.95
	VoxelLook.pad_mapping(material, half_m)
	return material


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


## Soft round contact shadow on the ground under `parent`: an unshaded quad with a
## radial falloff, `half_size` metres across in x and z, darkest (`alpha`) at the
## centre. It sits in a plain Node3D holder so ModelSlot's greybox hiding (which
## hides direct GeometryInstance3D children) never touches it. Returns the holder;
## a second call on the same parent returns the existing one.
static func add_blob_shadow(parent: Node3D, half_size: Vector2, alpha: float = 0.45, lift: float = BLOB_LIFT_M) -> Node3D:
	var existing := parent.get_node_or_null(^"CuteBlobShadow") as Node3D
	if existing != null:
		return existing
	var quad := PlaneMesh.new()
	quad.size = half_size * 2.0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.0, 0.0, 0.0, alpha)
	material.albedo_texture = _blob_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var shadow := MeshInstance3D.new()
	shadow.name = "Blob"
	shadow.mesh = quad
	shadow.material_override = material
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder := Node3D.new()
	holder.name = "CuteBlobShadow"
	holder.position.y = lift
	holder.add_child(shadow)
	parent.add_child(holder)
	return holder


## White with a radial alpha falloff: solid core, soft edge reaching zero at the rim.
static func _blob_texture() -> GradientTexture2D:
	if _blob != null:
		return _blob
	var gradient := Gradient.new()
	gradient.set_offset(0, 0.0)
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_offset(1, 1.0)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gradient.add_point(0.45, Color(1.0, 1.0, 1.0, 0.95))
	gradient.add_point(0.75, Color(1.0, 1.0, 1.0, 0.45))
	_blob = GradientTexture2D.new()
	_blob.gradient = gradient
	_blob.fill = GradientTexture2D.FILL_RADIAL
	_blob.fill_from = Vector2(0.5, 0.5)
	_blob.fill_to = Vector2(1.0, 0.5)
	_blob.width = 128
	_blob.height = 128
	return _blob


## Install once per camera, after its projection has been chosen.
static func install(camera: Camera3D) -> void:
	if camera.has_meta(&"cute_look_installed"):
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
	var environment := _around(camera, "WorldEnvironment") as WorldEnvironment
	var light := _around(camera, "DirectionalLight3D") as DirectionalLight3D
	if environment != null and environment.environment != null:
		environment.environment = environment.environment.duplicate() as Environment
		var env: Environment = environment.environment
		# Bring the baked model colours along with the ground. Keep shadow detail at night.
		if not env.adjustment_enabled:
			# A brightness or colour table that was switched off stays off.
			env.adjustment_brightness = 1.0
			env.adjustment_color_correction = null
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.1
		env.adjustment_contrast = 1.0
		env.ambient_light_color = env.ambient_light_color.lerp(AMBIENT, 0.15)
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			env.sky = env.sky.duplicate() as Sky
			var sky := env.sky.sky_material.duplicate() as ProceduralSkyMaterial
			env.sky.sky_material = sky
			sky.sky_top_color = SKY
			sky.sky_horizon_color = HORIZON
			sky.ground_horizon_color = FRAME
			sky.ground_bottom_color = FRAME
			env.fog_enabled = true
			env.fog_light_color = HAZE
			env.fog_mode = Environment.FOG_MODE_DEPTH
			env.fog_depth_begin = 60.0
			env.fog_depth_end = 120.0
			env.fog_density = 0.04
			env.fog_sky_affect = 0.0
			env.glow_bloom = 0.0
			env.ambient_light_sky_contribution = 0.32
		env.ssao_enabled = true
		env.ssao_radius = 0.6
		env.ssao_intensity = 1.0
		env.ssao_power = 1.2
	if light != null:
		light.shadow_blur = minf(light.shadow_blur, SHADOW_BLUR)
		light.light_color = SUN


## The first node of `type` in the camera's own world, or else in the running scene.
static func _around(camera: Camera3D, type: String) -> Node:
	var found: Node = _nearby(camera.get_parent(), type)
	if found == null and camera.is_inside_tree():
		found = _nearby(camera.get_tree().current_scene, type)
	return found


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


## One enamel plate for wheels and joints. The studs count up from Good.
static func add_grade_badge(parent: Node3D, grade: String, at: Vector3, turn: Vector3, size: float) -> void:
	if grade in [MinigameScore.UNGRADED, MinigameScore.STANDARD_GRADE]:
		return
	var plate := MeshInstance3D.new()
	plate.name = "GradeBadge"
	plate.set_meta(&"grade", grade)
	var face := CylinderMesh.new()
	face.radial_segments = 12
	face.rings = 0
	face.top_radius = 0.19
	face.bottom_radius = 0.21
	face.height = 0.07
	plate.mesh = face
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = MinigameScore.grade_color(grade)
	plate.material_override = enamel
	plate.position = at
	plate.rotation = turn
	plate.scale = Vector3.ONE * size
	parent.add_child(plate)
	var order: Array[String] = MinigameScore.grade_names()
	var count: int = order.size() - order.find(grade)
	var stud := CylinderMesh.new()
	stud.radial_segments = 6
	stud.rings = 0
	stud.top_radius = 0.035
	stud.bottom_radius = 0.045
	stud.height = 0.035
	var ink := StandardMaterial3D.new()
	ink.albedo_color = ScopeTheme.SHADOW
	stud.material = ink
	for i: int in count:
		var pin := MeshInstance3D.new()
		pin.name = "Stud%d" % i
		pin.mesh = stud
		var offset: Vector3 = Vector3.ZERO if count == 1 else Vector3.RIGHT.rotated(Vector3.UP, TAU * i / count) * 0.105
		pin.position = offset + Vector3.UP * 0.045
		plate.add_child(pin)
