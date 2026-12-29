class_name StructuresView
extends Node3D
## Draws GameState.structures as plain boxes on the ground. One child per
## structure, named by its origin cell, so a change can replace that child
## alone. A ghost shows the cell under the build cursor. Numbers and colours
## are [PLACEHOLDER]. No new art. A showpiece (Showpieces) is drawn by its own ShowpieceModel,
## and pressing it says something (`said`).

signal said(text: String)

## Family colours [PLACEHOLDER].
const PALETTE: Dictionary = {
	"fence": Color(0.55, 0.42, 0.28),
	"path": Color(0.62, 0.60, 0.56),
	"windbreak": Color(0.45, 0.52, 0.40),
	"shed": Color(0.62, 0.48, 0.32),
	"light": Color(0.72, 0.66, 0.42),
	"greenhouse": Color(0.55, 0.75, 0.72),
	"storage": Color(0.58, 0.40, 0.28),
	"planter": Color(0.50, 0.50, 0.48),
	"large": Color(0.42, 0.36, 0.30),
}
const GHOST_OK := Color(0.30, 0.85, 0.35, 0.45)
const GHOST_BAD := Color(0.90, 0.25, 0.20, 0.45)
## Nearest lit posts at night. The rest stay dark so the frame stays cheap [PLACEHOLDER].
const LIT_LIGHTS: int = 8
const LAMP_ENERGY: float = 0.35
const LAMP_RANGE: float = 8.0
const NIGHT_FROM: float = 18.0
const NIGHT_UNTIL: float = 6.0

var _nodes: Dictionary[Vector2i, Node3D] = {}
var _shown: Dictionary[Vector2i, String] = {}
var _materials: Dictionary = {}
var _ghost: Node3D
var _ghost_key: String = ""


func _ready() -> void:
	GameState.structures_changed.connect(refresh)
	GameState.terrain_changed.connect(refresh.bind(true))
	refresh()


## The lamps are sorted by distance when the set changes (refresh) and on this timer
## for a moving camera or the night falling, not every frame.
const CAP_EVERY_S: float = 0.5
var _cap_left: float = 0.0


func _process(delta: float) -> void:
	_cap_left -= delta
	if _cap_left <= 0.0:
		_cap_lights()


## A showpiece's own click target: a placed prop with no entry in data/props.json.
class Press extends Inspectable:
	func _ready() -> void:
		add_to_group(GROUP)


## Draws what changed. Gone structures are freed at once.
func refresh(terrain_changed: bool = false) -> void:
	var gone: Array[Vector2i] = []
	for origin: Vector2i in _nodes:
		if not GameState.structures.has(origin):
			gone.append(origin)
	for origin: Vector2i in gone:
		_drop(origin)
	for origin: Vector2i in GameState.structures:
		var rec: Dictionary = GameState.structures[origin]
		var kind := str(rec.get("kind", ""))
		var rot := int(rec.get("rot", 0))
		var wear := int(rec.get("wear", 0))
		var sig := "%s|%d|%d" % [kind, rot, wear]
		if _shown.get(origin, "") == sig and _nodes.has(origin):
			if not terrain_changed:
				continue
			var node: Node3D = _nodes[origin]
			var half := Structures.height_of(kind) * 0.5
			if not Showpieces.has_kind(kind):
				node.position.y = Terrain.height(Vector2(node.position.x, node.position.z), GameState.dug) + half
				continue
			# Only a change to the footing needs a new model and collision box.
			var fall := _low_and_high(origin, Structures.footprint_size(kind, rot))
			var model: ShowpieceModel = node.get_node("Showpiece")
			if is_equal_approx(node.position.y, fall.y + half) and is_equal_approx(model.sink_m, fall.y - fall.x):
				continue
		_drop(origin)
		var built: Node3D = _build(origin, kind, rot, wear, false, true)
		if built == null:
			continue
		built.name = "%d_%d" % [origin.x, origin.y]
		add_child(built)
		_nodes[origin] = built
		_shown[origin] = sig
	# Cap now so new lamps never flash on, then again on the next frame: at _ready the
	# camera may not be current yet. The 0.5 s timer is only for idle re-caps.
	_cap_lights()
	_cap_left = 0.0


## The green or red preview. `on` false removes it. Freed at once.
func set_ghost(origin: Vector2i, kind: String, rot: int, ok: bool, on: bool) -> void:
	var key: String = "" if not on else "%d,%d|%s|%d|%s" % [origin.x, origin.y, kind, rot, ok]
	if key == _ghost_key:
		return
	_ghost_key = key
	if _ghost != null:
		_ghost.free()
		_ghost = null
	if not on or not Structures.has_kind(kind):
		return
	_ghost = _build(origin, kind, rot, 0, true, ok)
	if _ghost == null:
		return
	_ghost.name = "Ghost"
	add_child(_ghost)


func _drop(origin: Vector2i) -> void:
	if _nodes.has(origin):
		_nodes[origin].free()
		_nodes.erase(origin)
	_shown.erase(origin)


func _center(origin: Vector2i, size: Vector2i) -> Vector2:
	return (Vector2(origin) + Vector2(size) * 0.5) * Terrain.CELL_M


## The lowest (x) and highest (y) ground under a footprint, m, at the cells' corners.
func _low_and_high(origin: Vector2i, size: Vector2i) -> Vector2:
	var out := Vector2(INF, -INF)
	for x: int in size.x + 1:
		for z: int in size.y + 1:
			var here: float = Terrain.height(Vector2(origin + Vector2i(x, z)) * Terrain.CELL_M, GameState.dug)
			out = Vector2(minf(out.x, here), maxf(out.y, here))
	return out


func _build(origin: Vector2i, kind: String, rot: int, wear: int, ghost: bool, ok: bool) -> Node3D:
	if not Structures.has_kind(kind):
		return null
	var size: Vector2i = Structures.footprint_size(kind, rot)
	var wide: float = float(size.x) * Terrain.CELL_M
	var deep: float = float(size.y) * Terrain.CELL_M
	var height: float = Structures.height_of(kind)
	var center := _center(origin, size)
	var ground: float = Terrain.height(center, GameState.dug)
	var sink: float = 0.0
	if Showpieces.has_kind(kind):  # wide and flat: it stands on its highest ground
		var fall: Vector2 = _low_and_high(origin, size)
		ground = fall.y
		sink = fall.y - fall.x
	var node := Node3D.new()
	node.position = Vector3(center.x, ground + height * 0.5, center.y)
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(wide * 0.92, height, deep * 0.92)
	mesh_instance.mesh = box
	mesh_instance.material_override = _material(kind, wear, ghost, ok)
	if Showpieces.has_kind(kind) and not ghost:
		mesh_instance.free()
		_add_showpiece(node, kind, rot, box.size, sink)
	else:
		node.add_child(mesh_instance)
	if Structures.is_light(kind) and not ghost:
		var lamp := OmniLight3D.new()
		lamp.name = "Lamp"
		lamp.light_color = Color(1.0, 0.85, 0.55)
		lamp.light_energy = LAMP_ENERGY
		lamp.omni_range = LAMP_RANGE
		lamp.shadow_enabled = false
		lamp.position = Vector3(0.0, height * 0.5, 0.0)
		node.add_child(lamp)
	if Structures.blocks(kind) and not ghost:
		var body := StaticBody3D.new()
		body.name = "Body"
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = box.size
		box_shape.size.y += sink  # the stone footing is solid down to the lowest ground
		shape.position.y = -sink * 0.5
		shape.shape = box_shape
		body.add_child(shape)
		node.add_child(body)
	return node


## The model, and what a click or E on foot beside it does. `node` is at the middle of its box.
func _add_showpiece(node: Node3D, kind: String, rot: int, size: Vector3, sink: float) -> void:
	var model := ShowpieceModel.make(kind)
	model.sink_m = sink
	model.position.y = -size.y * 0.5
	model.rotation.y = PI * 0.5 if rot == 1 else 0.0
	node.add_child(model)
	var press := Press.new()
	press.name = "Press"
	press.hint = Showpieces.title(kind)
	press.half_m = Vector2(size.x, size.z) * 0.5
	press.collision_layer = 8
	press.collision_mask = 0
	press.verb = str(Showpieces.row(kind)["verb"])
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	press.add_child(shape)
	node.add_child(press)
	press.clicked.connect(func() -> void:
		model.press()
		said.emit(Showpieces.press_text(GameState, kind)))


func _material(kind: String, wear: int, ghost: bool, ok: bool) -> StandardMaterial3D:
	if ghost:
		var tint: Color = GHOST_OK if ok else GHOST_BAD
		return _shared("ghost:%s" % ok, tint, true)
	var base: Color = PALETTE.get(Structures.family_of(kind), Color(0.6, 0.6, 0.6))
	var worn: float = clampf(float(wear) / float(Structures.MAX_WEAR), 0.0, 1.0)
	var color: Color = base.lerp(Color(0.35, 0.30, 0.25), worn * 0.45)
	var glass: bool = Structures.family_of(kind) == "greenhouse"
	if glass:
		color.a = 0.72
	return _shared("%s:%d:%s" % [kind, int(float(wear) / 25.0), glass], color, glass)


func _shared(key: String, color: Color, clear: bool) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	if clear:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials[key] = material
	return material


func _night() -> bool:
	var hour: float = GameClock.get_hour()
	return hour >= NIGHT_FROM or hour < NIGHT_UNTIL


func _cap_lights() -> void:
	_cap_left = CAP_EVERY_S
	var lamps: Array[OmniLight3D] = []
	for origin: Vector2i in _nodes:
		var lamp: OmniLight3D = _nodes[origin].get_node_or_null(^"Lamp") as OmniLight3D
		if lamp != null:
			lamps.append(lamp)
	var night: bool = _night()
	if not night:
		for lamp: OmniLight3D in lamps:
			lamp.visible = false
		return
	var focus := Vector3.ZERO
	if is_inside_tree():
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			focus = camera.global_position
		else:
			_cap_left = 0.0  # no camera yet: try again next frame, not in 0.5 s
	else:
		_cap_left = 0.0
	lamps.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_squared_to(focus) < b.global_position.distance_squared_to(focus))
	for i: int in lamps.size():
		lamps[i].visible = i < LIT_LIGHTS
