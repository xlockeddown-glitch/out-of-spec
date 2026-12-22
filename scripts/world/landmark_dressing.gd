class_name LandmarkDressing
extends Node3D
## Visual pieces sit at their original natural height. Dig and stone only affect visibility.

# [PLACEHOLDER] Range for ordinary pieces. The probe mast has no distance cutoff.
const RANGE_M: float = 105.0
const PAINT_LIFT_M: float = 0.035

static var _meshes: Dictionary[String, Mesh] = {}
static var _paint_materials: Dictionary[Color, StandardMaterial3D] = {}
static var _materials: Dictionary[Color, StandardMaterial3D] = {}

var _feet: Dictionary[Node3D, Rect2] = {}
var _dug: Dictionary[Vector2i, int] = {}
var _stone: Dictionary[Vector2i, int] = {}


static func footprint(at: Vector2, half: Vector2) -> Rect2:
	return Rect2(at - half, half * 2.0)


func place(label: String, foot: Rect2) -> Node3D:
	var at: Vector2 = foot.get_center()
	var piece := Node3D.new()
	piece.name = label
	piece.position = Vector3(at.x, Terrain.height(at, {}, true), at.y)
	add_child(piece)
	_feet[piece] = foot
	return piece


## Adds a hover label with a box in the piece's local coordinates.
## `box_transform` places the box (bounds are in that transform's space).
static func add_hint(piece: Node3D, hint: String, bounds: AABB,
		box_transform: Transform3D = Transform3D.IDENTITY) -> void:
	var click := Clickable.new()
	click.name = "HoverHint"
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = hint
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = bounds.size
	shape.shape = box
	shape.transform = box_transform * Transform3D(Basis.IDENTITY, bounds.get_center())
	click.add_child(shape)
	piece.add_child(click)


## Drops hover if it sits in `root`; call before freeing pieces, in or out of the tree.
static func release_hover(root: Node) -> void:
	if Clickable.hovered != null and root.is_ancestor_of(Clickable.hovered):
		Clickable.hovered.set_hover(false)


func settle(dug: Dictionary[Vector2i, int]) -> void:
	_dug = dug
	_refresh()


func cover(stone: Dictionary[Vector2i, int]) -> void:
	_stone = stone
	_refresh()


func _refresh() -> void:
	for piece: Node3D in _feet:
		var foot: Rect2 = _feet[piece]
		var first: Vector2i = Terrain.cell_at(foot.position)
		var last: Vector2i = Terrain.cell_at(foot.end)
		var shown: bool = true
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				var cell := Vector2i(x, z)
				if _dug.has(cell) or _stone.has(cell):
					shown = false
					break
			if not shown:
				break
		piece.visible = shown
		var click := piece.get_node_or_null("HoverHint") as Clickable
		if click != null and click.enabled != shown:
			# Disabling also clears hover through Clickable's setter.
			click.enabled = shown


static func _mesh(shape: String) -> Mesh:
	# A rock is a cube-built ball beside the voxel models, and round beside the soft ones.
	if shape == "rock":
		shape = "sphere" if CuteLook.enabled() else "voxel_ball"
	if not _meshes.has(shape):
		match shape:
			"cylinder":
				var cylinder := CylinderMesh.new()
				cylinder.top_radius = 0.5
				cylinder.bottom_radius = 0.5
				cylinder.height = 1.0
				cylinder.radial_segments = 24
				_meshes[shape] = cylinder
			"sphere":
				var sphere := SphereMesh.new()
				sphere.radial_segments = 20
				sphere.rings = 10
				_meshes[shape] = sphere
			"voxel_ball":
				_meshes[shape] = VoxelShapes.ball(1.0, 8)
			_:
				_meshes[shape] = BoxMesh.new()
	return _meshes[shape]


static func _material(tint: Color) -> StandardMaterial3D:
	if not _materials.has(tint):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = 0.85
		_materials[tint] = material
	return _materials[tint]


static func primitive(piece: Node3D, shape: String, size: Vector3, offset: Vector3,
		tint: Color, range_m: float = RANGE_M) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = _mesh(shape)
	mesh.material_override = _material(tint)
	mesh.position = offset
	mesh.scale = size
	mesh.visibility_range_end = range_m
	piece.add_child(mesh)
	return mesh


static func model(piece: Node3D, file: String, voxel_m: float) -> Node3D:
	var scene := load(CuteLook.model_path("res://assets/voxels/" + file + ".glb")) as PackedScene
	if scene == null:
		return null
	var instance := scene.instantiate() as Node3D
	if instance == null:
		return null
	instance.scale = Vector3.ONE * voxel_m
	for node: Node in instance.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).visibility_range_end = RANGE_M
	piece.add_child(instance)
	return instance


## A thin quad facing up. The corners sample the ground for each short approach dash.
static func paint(piece: Node3D, at: Vector2, half: Vector2, tint: Color, plane: float = INF) -> void:
	var quad := SurfaceTool.new()
	quad.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var local: Vector2 = at + corner * half
		var world := Vector2(piece.position.x, piece.position.z) + local
		var ground: float = Terrain.height(world, {}, true) if plane == INF else plane
		quad.add_vertex(Vector3(local.x, ground - piece.position.y + PAINT_LIFT_M, local.y))
	var mesh := MeshInstance3D.new()
	mesh.mesh = quad.commit()
	if not _paint_materials.has(tint):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint_materials[tint] = material
	mesh.material_override = _paint_materials[tint]
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = RANGE_M
	piece.add_child(mesh)


## Paint on the slab follows the slab's whole footprint for visibility.
func watch_footprint(piece: Node3D, foot: Rect2) -> void:
	_feet[piece] = foot

