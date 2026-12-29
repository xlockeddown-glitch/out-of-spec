class_name StructuresView
extends Node3D
## One child per origin. A ghost shows the cell under the build cursor.
## Showpieces have their own models and say something when pressed.

signal said(text: String)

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
var _paths: Dictionary[Vector2i, bool] = {}
var _fence_ground: Dictionary[Vector2i, float] = {}
var _previews: Dictionary[bool, StandardMaterial3D] = {}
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
	_paths.clear()
	_fence_ground.clear()
	for origin: Vector2i in GameState.structures:
		var rec: Dictionary = GameState.structures[origin]
		var kind := str(rec.get("kind", ""))
		var family := Structures.family_of(kind)
		var rot := int(rec.get("rot", 0))
		if family == "fence":
			# Every cell of a long fence stands at the height of its middle post.
			var ground := Terrain.height(_center(origin, Structures.footprint_size(kind, rot)), GameState.dug)
			for cell: Vector2i in Structures.footprint(origin, kind, rot):
				_fence_ground[cell] = ground
		elif family == "path":
			for cell: Vector2i in Structures.footprint(origin, kind, rot):
				_paths[cell] = true
	if _ghost != null:
		_ghost_key = "refresh"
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
		var joins := _joins(origin, kind, rot, _fence_ground.get(origin, 0.0))
		var sig := "%s|%d|%d|%d" % [kind, rot, StructureArt.age(kind, wear), joins]
		if _shown.get(origin, "") == sig and _nodes.has(origin):
			if not terrain_changed:
				continue
			var node: Node3D = _nodes[origin]
			var half := Structures.height_of(kind) * 0.5
			var fall := _low_and_high(origin, Structures.footprint_size(kind, rot))
			if not Showpieces.has_kind(kind):
				var ground := Terrain.height(Vector2(node.position.x, node.position.z), GameState.dug)
				node.position.y = ground + half
				var foot: MeshInstance3D = node.get_node("Foot")
				var bed := StructureArt.footing(kind, ground - fall.x)
				if foot.mesh != bed:
					foot.mesh = bed
				continue
			# Only a change to the footing needs a new model and collision box.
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


## In local order: the two ends, then the two sides of each cell along the run.
func _joins(origin: Vector2i, kind: String, rot: int, ground: float) -> int:
	var family := Structures.family_of(kind)
	if family not in ["fence", "path"]:
		return 0
	var count := Structures.footprint_size(kind, 0).x
	var along := Vector2i.UP if rot == 1 else Vector2i.RIGHT
	var across := Vector2i.RIGHT if rot == 1 else Vector2i.DOWN
	var first := origin + Vector2i.DOWN * (count - 1) if rot == 1 else origin
	var neighbors: Array[Vector2i] = [first - along, first + along * count]
	for i: int in count:
		var here := first + along * i
		neighbors.append(here - across)
		neighbors.append(here + across)
	var mask := 0
	for i: int in neighbors.size():
		var cell := neighbors[i]
		if family == "fence" and _fence_ground.has(cell):
			mask |= StructureArt.join_edge(i, ground - _fence_ground[cell])
		elif family == "path" and _paths.has(cell):
			mask |= 1 << i
	return mask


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
	var fall := _low_and_high(origin, size)
	if Showpieces.has_kind(kind):  # wide and flat: it stands on its highest ground
		ground = fall.y
		sink = fall.y - fall.x
	var node := Node3D.new()
	node.position = Vector3(center.x, ground + height * 0.5, center.y)
	var solid := Vector3(wide * 0.92, height, deep * 0.92)
	if Showpieces.has_kind(kind) and not ghost:
		_add_showpiece(node, kind, rot, solid, sink)
	elif Showpieces.has_kind(kind):  # Keep the showpiece placement guide.
		var guide := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = solid
		guide.mesh = box
		guide.material_override = _preview(ok)
		node.add_child(guide)
	else:
		StructureArt.add(node, kind, rot, wear, _joins(origin, kind, rot, ground), ground - fall.x, _preview(ok) if ghost else null)
	if Structures.is_light(kind) and not ghost:
		var lamp := OmniLight3D.new()
		lamp.name = "Lamp"
		lamp.light_color = Color(1.0, 0.85, 0.55)
		lamp.light_energy = LAMP_ENERGY
		lamp.omni_range = LAMP_RANGE
		lamp.shadow_enabled = false
		lamp.position = StructureArt.LIGHT - Vector3.UP * height * 0.5
		node.add_child(lamp)
	if Structures.blocks(kind) and not ghost:
		var body := StaticBody3D.new()
		body.name = "Body"
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = solid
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


func _preview(ok: bool) -> StandardMaterial3D:
	if not _previews.has(ok):
		var material := StandardMaterial3D.new()
		material.albedo_color = GHOST_OK if ok else GHOST_BAD
		material.roughness = 0.9
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_previews[ok] = material
	return _previews[ok]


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
