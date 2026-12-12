class_name OccluderFade
extends RefCounted
## Slice 295: see-through rocks. Whatever stands between the isometric camera and the thing the local player
## controls is dithered away around it (a shader cut-out, so rocks that share a mesh fade only where they hide
## the target, with no transparency sorting). Display only: collision, placement, saves and the network never
## see it, and each player's fade follows their own camera target.
##
## Surfaces opt in by swapping their StandardMaterial3D for a shared ShaderMaterial (`convert_mesh`,
## `convert_tree`, `overlay_material`); the camera feeds the target through `update` every frame.

## How far from the camera's line through the target the cut reaches (soft from 55 %) [PLACEHOLDER].
const RADIUS_M: float = 2.6
## Things closer to the camera than the target by less than this stay solid (the target's own body, the ground
## it stands on) [PLACEHOLDER].
const MARGIN_M: float = 1.3
## The cut is centred this far above the target's origin (rover cab, walker chest) [PLACEHOLDER].
const LIFT_M: float = 0.9
## Seconds for the cut to come in or go out when a target appears or is lost [PLACEHOLDER].
const FADE_S: float = 0.35

const SHADER: String = "res://assets/shaders/occluder_fade.gdshader"
const OVERLAY_SHADER: String = "res://assets/shaders/occluder_fade_overlay.gdshader"

static var _globals_ready: bool = false
static var _shader: Shader
static var _overlay_shader: Shader
static var _cache: Dictionary[String, ShaderMaterial] = {}
## What was last fed to the shaders, for tests and debugging.
static var last_target: Vector3 = Vector3.ZERO
static var last_axis: Vector3 = Vector3.BACK
static var last_strength: float = 0.0


## The globals the shaders read; must exist before a shader using them compiles.
static func ensure_globals() -> void:
	if _globals_ready:
		return
	_globals_ready = true
	_add_global(&"oos_fade_target", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3.ZERO)
	_add_global(&"oos_fade_axis", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3.BACK)
	_add_global(&"oos_fade_params", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0.0, RADIUS_M, MARGIN_M))


static func _add_global(parameter: StringName, kind: int, value: Variant) -> void:
	# No get-then-add: global_shader_parameter_get logs editor-only errors at runtime; _globals_ready guards repeats.
	RenderingServer.global_shader_parameter_add(parameter, kind, value)


## Feeds this frame's target (the camera's follow target) and the camera's backward axis to every converted material.
static func update(target_position: Vector3, camera_back: Vector3, strength: float) -> void:
	ensure_globals()
	last_target = target_position + Vector3.UP * LIFT_M
	last_axis = camera_back.normalized()
	last_strength = clampf(strength, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set(&"oos_fade_target", last_target)
	RenderingServer.global_shader_parameter_set(&"oos_fade_axis", last_axis)
	RenderingServer.global_shader_parameter_set(&"oos_fade_params", Vector3(last_strength, RADIUS_M, MARGIN_M))


## The strength after `delta` seconds heading for on (a target exists) or off.
static func step_strength(current: float, wanted: bool, delta: float) -> float:
	return move_toward(current, 1.0 if wanted else 0.0, delta / FADE_S)


## How much of a world point is cut away (0 solid, up to 0.92 cut): the shader's rule, so tests can pin it.
## `target` is the lifted centre, `axis` the unit vector from the scene towards the camera.
static func amount(point: Vector3, target: Vector3, axis: Vector3, strength: float = 1.0) -> float:
	var rel: Vector3 = point - target
	var along: float = rel.dot(axis)
	var lateral: float = (rel - axis * along).length()
	var inside: float = 1.0 - smoothstep(RADIUS_M * 0.55, RADIUS_M, lateral)
	var front: float = smoothstep(MARGIN_M, MARGIN_M + 1.5, along)
	return inside * front * clampf(strength, 0.0, 1.0) * 0.92


static func is_hiding(point: Vector3, target: Vector3, axis: Vector3) -> bool:
	return amount(point, target, axis) > 0.0


## A shared see-through copy of a plain opaque StandardMaterial3D; anything else (glow, alpha, textures
## other than albedo, back faces) comes back unchanged. Equal looks share one material.
static func convert_material(source: Material) -> Material:
	var plain := source as StandardMaterial3D
	if plain == null or not _is_plain(plain):
		return source
	var key: String = "%s|%s|%s|%s|%.3f|%.3f" % [
		plain.albedo_color.to_html(true), plain.albedo_texture.get_rid().get_id() if plain.albedo_texture else 0,
		plain.vertex_color_use_as_albedo, plain.vertex_color_is_srgb, plain.roughness, plain.metallic]
	if _cache.has(key):
		return _cache[key]
	ensure_globals()
	if _shader == null:
		_shader = load(SHADER) as Shader
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter(&"albedo", plain.albedo_color)
	if plain.albedo_texture:
		material.set_shader_parameter(&"albedo_tex", plain.albedo_texture)
	material.set_shader_parameter(&"vertex_colors", plain.vertex_color_use_as_albedo)
	material.set_shader_parameter(&"vertex_srgb", plain.vertex_color_is_srgb)
	material.set_shader_parameter(&"roughness", plain.roughness)
	material.set_shader_parameter(&"metallic", plain.metallic)
	_cache[key] = material
	return material


static func _is_plain(material: StandardMaterial3D) -> bool:
	return (material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		and not material.emission_enabled and material.normal_texture == null
		and material.cull_mode == BaseMaterial3D.CULL_BACK and not material.billboard_mode
		and material.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL
		and material.uv1_scale == Vector3.ONE and material.uv1_offset == Vector3.ZERO)


## Swaps every surface of the mesh in place; the mesh is shared by its instances, so they all fade together.
static func convert_mesh(mesh: Mesh) -> void:
	if mesh == null:
		return
	for surface: int in mesh.get_surface_count():
		var source: Material = mesh.surface_get_material(surface)
		if source != null:
			mesh.surface_set_material(surface, convert_material(source))


## The nodes under `root` that draw meshes get see-through surfaces (as per-instance overrides, so the
## model file's own resources are untouched). Parts named emit_* keep their glow.
static func convert_tree(root: Node) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var drawn := node as MeshInstance3D
		if drawn.mesh == null or String(drawn.name).to_lower().begins_with(ModelSlot.EMIT_PREFIX):
			continue
		for surface: int in drawn.mesh.get_surface_count():
			var source: Material = drawn.get_active_material(surface)
			var converted: Material = convert_material(source) if source != null else null
			if converted != null and converted != source:
				drawn.set_surface_override_material(surface, converted)


## A season wash that is cut away with the rock under it; one per tint.
static func overlay_material(tint: Color) -> ShaderMaterial:
	var key: String = "overlay|" + tint.to_html(true)
	if _cache.has(key):
		return _cache[key]
	ensure_globals()
	if _overlay_shader == null:
		_overlay_shader = load(OVERLAY_SHADER) as Shader
	var material := ShaderMaterial.new()
	material.shader = _overlay_shader
	material.set_shader_parameter(&"tint", tint)
	_cache[key] = material
	return material
