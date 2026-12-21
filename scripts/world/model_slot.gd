class_name ModelSlot
extends Node3D
## Greybox-to-voxel swap point. If `model_path` points at an imported model
## (MagicaVoxel export in assets/voxels/), the greybox is hidden and the model
## is instanced here. Dropping the file in is enough; no scene or code edits.
##
## Greybox: the nodes in `greybox`, or, when that list is empty, this node's own
## geometry children. Lights, markers and state LEDs the game drives stay visible.
##
## Emissive voxels: any mesh in the model whose name starts with "emit_" glows in
## its own palette colors (MagicaVoxel exports drop emission). See
## docs/art/voxel_models.md for the naming rules.

const EMIT_PREFIX := "emit_"
const EMIT_ENERGY := 1.2

@export_file("*.glb", "*.gltf", "*.tscn") var model_path: String = ""
## Uniform scale for the imported model, so one voxel lands at the size given in
## docs/art/voxel_models.md for this slot.
@export var model_scale: float = 1.0
## Greybox nodes to hide when a model loads. Empty = this node's geometry children.
@export var greybox: Array[Node3D] = []
## Glow strength per emit_* part, for parts that should not use EMIT_ENERGY. Warm
## amber clips toward yellow under the Filmic tonemap well before teal does, so
## amber lamps need a lower value to keep their hue.
@export var emit_energy_overrides: Dictionary[String, float] = {}
## Tall models that can stand between the camera and the player: dither away where they hide the player (OccluderFade).
@export var fade_when_hiding: bool = false

var _model: Node3D = null
## Per-surface private copies of the glow material, so recolouring one slot never
## tints another instance of the same model. Keyed by "<mesh instance id>:<surface>".
var _tinted: Dictionary[String, BaseMaterial3D] = {}


func _ready() -> void:
	swap_model(model_path)


## Loads `path` in place of the greybox (or the current model). Returns false and
## leaves things as they are if the file is missing or is not a scene.
func swap_model(path: String) -> bool:
	var requested_path: String = path
	path = CuteLook.model_path(path)
	if path.is_empty() or not ResourceLoader.exists(path):
		return false
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("ModelSlot %s: %s is not a scene." % [name, path])
		return false
	var root: Node = scene.instantiate()
	var instance := root as Node3D
	if instance == null:
		push_warning("ModelSlot %s: %s has no 3D root." % [name, path])
		root.free()
		return false
	if _model:
		_model.queue_free()
	_tinted.clear()
	_hide_greybox()
	instance.scale = Vector3.ONE * model_scale
	apply_emission(instance, emit_energy_overrides)
	if fade_when_hiding:
		OccluderFade.convert_tree(instance)
	add_child(instance)
	_model = instance
	model_path = requested_path
	return true


func has_model() -> bool:
	return _model != null


## Moves only the loaded model up; hints and colliders under this node stay put.
func raise_model(by_m: float) -> void:
	if _model != null:
		_model.position.y += by_m


## Shows or hides a named part of the loaded model (e.g. "emit_fiber"). Returns
## false if no model is loaded or the part isn't in it.
func set_part_visible(part_name: String, shown: bool) -> bool:
	if _model == null:
		return false
	var part := _model.find_child(part_name, true, false) as Node3D
	if part == null:
		return false
	part.visible = shown
	return true


## Recolours a named emit_* part's glow (e.g. a status bar teal or amber). Returns
## false if no model is loaded, the part isn't in it, or it has no emissive mesh.
func set_part_color(part_name: String, color: Color) -> bool:
	if _model == null:
		return false
	var part := _model.find_child(part_name, true, false) as Node3D
	if part == null:
		return false
	var meshes: Array[Node] = part.find_children("*", "MeshInstance3D", true, false)
	if part is MeshInstance3D:
		meshes.append(part)
	var tinted: bool = false
	for node: Node in meshes:
		var mesh_instance := node as MeshInstance3D
		for i: int in mesh_instance.get_surface_override_material_count():
			var key: String = "%d:%d" % [mesh_instance.get_instance_id(), i]
			var glow: BaseMaterial3D = _tinted.get(key)
			if glow == null:
				var shared := mesh_instance.get_surface_override_material(i) as BaseMaterial3D
				if shared == null:
					continue
				glow = shared.duplicate() as BaseMaterial3D
				_tinted[key] = glow
				mesh_instance.set_surface_override_material(i, glow)
			# Plain colour glow: drop the palette texture the model glowed with.
			glow.emission_texture = null
			glow.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
			glow.emission = color
			tinted = true
	return tinted


func _hide_greybox() -> void:
	var targets: Array[Node3D] = greybox.duplicate()
	if targets.is_empty():
		for child: Node in get_children():
			if child is GeometryInstance3D:
				targets.append(child as Node3D)
	for node: Node3D in targets:
		if node:
			node.visible = false


## Makes meshes named emit_* glow in their own colors, at EMIT_ENERGY unless
## `overrides` names the part. Also used by OreFissure.
static func apply_emission(root: Node, overrides: Dictionary[String, float] = {}) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		if not String(node.name).to_lower().begins_with(EMIT_PREFIX):
			continue
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for i: int in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.get_active_material(i) as BaseMaterial3D
			if source == null:
				continue
			var glow := source.duplicate() as BaseMaterial3D
			glow.emission_enabled = true
			glow.emission_energy_multiplier = float(overrides.get(String(node.name), EMIT_ENERGY))
			if glow.albedo_texture:
				# Palette texture: glow = texture color (MULTIPLY, not the default ADD,
				# which would wash it to white).
				glow.emission = Color.WHITE
				glow.emission_texture = glow.albedo_texture
				glow.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			else:
				glow.emission = glow.albedo_color
			# Emission only: scene lights falling on the part would add to its glow and
			# shift the hue (amber lamps under a warm light read yellow).
			glow.albedo_color = Color.BLACK
			# Black albedo still keeps the default specular highlight, which takes the
			# light's color; zero it so only the emission shows.
			glow.metallic_specular = 0.0
			mesh_instance.set_surface_override_material(i, glow)
