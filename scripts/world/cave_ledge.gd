class_name CaveLedge
extends RefCounted
## The broken edge of a cave's floor, where it ends toward the camera. TunnelRock's outermost
## blocks sag by different amounts, and rounded rocks of mixed size hang below them, darker the
## deeper, until they are lost in the backdrop. Looks only: no collider, and nothing here rises
## above the low rock that was there before. All sizes are in meters and [PLACEHOLDER].

const NODE := "Ledge"
## The lowest top of a low rock in the plain layout. No hanging rock's top comes above this.
const LOW_ROCK_M: float = 0.34
const TOP_MAX_M: float = 0.22
const SAG_M := Vector2(0.03, 0.42)
const CORNER_SAG_M: float = 0.3
const LOST_M: float = 3.1  # a rock this far down would have the backdrop's color
const DEEPEST_M: float = 2.75  # none hangs lower, so none ends as an empty outline
const PART_M: float = 1.5  # half a cell


## A front block's custom data for cute_rock.gdshader: how far it sags, how far it turns, unused,
## and 1 for "part of the edge". Tall rock keeps its height and only takes the shading.
static func sag(out_x: bool, out_z: bool, low: bool, pick: float, pick2: float) -> Color:
	if not low:
		return Color(0, 0, 0, 1)
	if not out_x and not out_z:
		# The row behind only settles a little.
		return Color(SAG_M.y * 0.45 * pick2, (pick - 0.5) * 0.3, 0, 1)
	var down: float = lerpf(SAG_M.x, SAG_M.y, pick) + (CORNER_SAG_M * (0.5 + pick2) if out_x and out_z else 0.0)
	return Color(down, (pick2 - 0.5) * 0.5, 0, 1)


## The rocks that hang from one side of a cell. `middle` is the cell's place, `out` points off the map.
static func hang(middle: Vector3, out: Vector3, corner: bool, hash: Callable, rocks: Array[Transform3D]) -> void:
	var along := Vector3(absf(out.z), 0, absf(out.x))
	var seed_x: int = roundi(middle.x * 2.0) + (7 if out.x > 0.0 else 0)
	var seed_y: int = roundi(middle.z * 2.0) + 191
	var many: int = 2 if hash.call(seed_x, seed_y) < 0.5 else 3
	var from: float = -PART_M
	for i: int in many:
		var pick: float = hash.call(seed_x + i * 11, seed_y + 3)
		var pick2: float = hash.call(seed_x + i * 5, seed_y + 17)
		var pick3: float = hash.call(seed_x + i * 3, seed_y + 29)
		var wide: float = (PART_M - from) if i == many - 1 else 3.0 / many * (0.7 + 0.6 * pick)
		var center: float = from + wide * 0.5
		from += wide
		# At an outer corner the last rock stands back, so that the corner is round.
		var back: float = 0.45 if corner and i == many - 1 else 0.0
		var reach: float = 0.12 + 0.62 * pick2 - back
		var top: float = lerpf(-0.42, TOP_MAX_M, pick3) - back * 0.6
		var high: float = 1.0 + 1.35 * hash.call(seed_x + i * 13, seed_y + 41)
		_rock(middle + along * center + out * PART_M, along, out, Vector3(wide * 1.24, high, 1.5), reach, top, rocks)
		# A smaller one under every second or third.
		if pick < 0.55:
			var size := Vector3(1.0 + 0.7 * pick3, 0.8 + 0.6 * pick2, 1.0)
			_rock(middle + along * (center + (pick2 - 0.5) * 0.8) + out * PART_M, along, out, size, reach - 0.1 - 0.35 * pick3, maxf(top - high * 0.62, size.y - DEEPEST_M), rocks)


## `size` is along the edge, up, and out. The outer face is `reach` past the edge.
static func _rock(edge: Vector3, along: Vector3, out: Vector3, size: Vector3, reach: float, top: float, rocks: Array[Transform3D]) -> void:
	var box: Vector3 = along * size.x + Vector3.UP * size.y + out.abs() * size.z
	rocks.append(Transform3D(Basis.from_scale(box), edge + out * (reach - size.z * 0.5) + Vector3.UP * (top - size.y * 0.5)))


## Hangs the rocks under `blocks`, so that a rebuild clears them. They share its material.
static func add_to(blocks: MultiMeshInstance3D, rocks: Array[Transform3D], parents: PackedInt32Array, hash: Callable) -> void:
	var mesh := BoxMesh.new()
	mesh.subdivide_width = 2
	mesh.subdivide_depth = 1
	mesh.subdivide_height = 2
	mesh.material = (blocks.multimesh.mesh as PrimitiveMesh).material
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = rocks.size()
	for i: int in rocks.size():
		multi.set_instance_transform(i, rocks[i])
		multi.set_instance_color(i, blocks.multimesh.get_instance_color(parents[i]))
		multi.set_instance_custom_data(i, Color(0, (hash.call(i, 71) - 0.5) * 0.7, 0, 2))
	var node := MultiMeshInstance3D.new()
	node.name = NODE
	node.multimesh = multi
	node.extra_cull_margin = 1.5
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta(&"rocks", rocks)  # A headless MultiMesh can't be asked where its instances are.
	blocks.add_child(node)
	_paint.call_deferred(node, parents, hash)


## Once the zone has painted its blocks, each hanging rock takes the color of the one it hangs from.
# Untyped: a freed node can't be passed to a typed parameter, and the zone may be gone by now.
static func _paint(waiting: Variant, parents: PackedInt32Array, hash: Callable) -> void:
	if not is_instance_valid(waiting) or not waiting.is_inside_tree():
		return
	var node := waiting as MultiMeshInstance3D
	var blocks := node.get_parent() as MultiMeshInstance3D
	for i: int in node.multimesh.instance_count:
		var color: Color = blocks.multimesh.get_instance_color(parents[i])
		if ZoneDepth.local_zone == VallesDepth.ZONE:
			# The canyon's bands go on down the edge.
			color = color.lerp(VallesLook.band_color(i % VallesLook.BANDS.size()), 0.4)
		node.multimesh.set_instance_color(i, color.darkened(0.12 * hash.call(i, 83)))
	match_backdrop(blocks)


## Tells the rock what color the dark below it has.
static func match_backdrop(blocks: MultiMeshInstance3D) -> void:
	var sky := blocks.get_node_or_null("../../WorldEnvironment") as WorldEnvironment
	var skin := (blocks.multimesh.mesh as PrimitiveMesh).material as ShaderMaterial
	if sky == null or sky.environment == null or skin == null:
		return
	skin.set_shader_parameter("backdrop", sky.environment.background_color)
	skin.set_shader_parameter("lost_m", LOST_M)
