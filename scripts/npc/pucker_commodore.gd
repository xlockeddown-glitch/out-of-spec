class_name PuckerCommodore
extends Node3D
## Odile's friend the Commodore, a pearly fish as round as a melon and very serious (slice 489).
## He looks along -Z and his belly rests on the origin. PuckerCommodore.make() gives one that bobs,
## fans his fins and now and then blows one bubble; nothing here is part of the game's rules.

const PARTS: Array[String] = ["body", "dorsal", "tail", "fin_l", "fin_r", "body__Bubble"]
const BOB_M: float = 0.018
const BUBBLE_EVERY_S: float = 5.0
const BUBBLE_S: float = 2.2
const BUBBLE_RISE_M: float = 0.42

const PEARL := Color("#eee2ea")
const BELLY := Color("#d3c3e0")
const CORAL := Color("#ec6f6e")
const CHEEK := Color("#f4767c")
const INK := Color("#15121c")

## Not a const, so a test can take the model away.
static var model_path: String = "res://assets/voxels_cute/pucker_commodore.glb"

var _fish: Node3D
var _bubble: Node3D
var _bubble_at: Vector3
var _parts: Dictionary[String, Node3D] = {}
var _time: float = 0.0


static func make() -> PuckerCommodore:
	var fish := PuckerCommodore.new()
	fish.name = "Commodore"
	fish._fish = Node3D.new()
	fish._fish.name = "Fish"
	fish.add_child(fish._fish)
	if not (CuteLook.enabled() and fish._modelled()):
		fish._plain()
	fish._bubble = fish._parts["body__Bubble"]
	fish._bubble_at = fish._bubble.position
	fish.advance(0.0)
	return fish


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if GameSettings.reduced_effects():  # He holds still, with dignity.
		_time = 0.0
	else:
		_time += delta
	_fish.position.y = BOB_M * (0.5 - 0.5 * cos(_time * 1.9))
	_fish.rotation = Vector3(0.03 * sin(_time * 1.9), 0.0, 0.035 * sin(_time * 1.2))
	_parts["tail"].rotation.y = 0.34 * sin(_time * 3.1)
	_parts["dorsal"].rotation.z = 0.07 * sin(_time * 1.6)
	_parts["fin_l"].rotation = Vector3(0, 0.30 * sin(_time * 4.2), -0.12 * sin(_time * 4.2))
	_parts["fin_r"].rotation = Vector3(0, -0.30 * sin(_time * 4.2), 0.12 * sin(_time * 4.2))
	# One bubble: it swells at his lips, climbs and is gone.
	var age: float = fmod(_time, BUBBLE_EVERY_S) - (BUBBLE_EVERY_S - BUBBLE_S)
	_bubble.visible = age > 0.0
	if _bubble.visible:
		var way: float = age / BUBBLE_S
		var climb: float = maxf(way - 0.25, 0.0) / 0.75
		_bubble.scale = Vector3.ONE * (0.2 + 0.8 * smoothstep(0.0, 0.3, way))
		_bubble.position = _bubble_at + Vector3(0.02 * sin(climb * 9.0), BUBBLE_RISE_M * climb, -0.05 * climb)


func _modelled() -> bool:
	var scene := load(model_path) as PackedScene if ResourceLoader.exists(model_path) else null
	if scene == null:
		return false
	var model: Node = scene.instantiate()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		for surface: int in piece.mesh.get_surface_count():
			var finish := piece.mesh.surface_get_material(surface) as StandardMaterial3D
			if finish != null:
				if (piece.mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR:
					finish.vertex_color_use_as_albedo = true
					finish.vertex_color_is_srgb = true
				if finish.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
					OperatorArt.edged(finish)
		var part := MeshInstance3D.new()
		part.name = String(piece.name).get_slice("__", 1) if "__" in piece.name else String(piece.name).to_pascal_case()
		part.mesh = piece.mesh
		part.position = piece.position
		_fish.add_child(part)
		_parts[String(piece.name)] = part
	model.free()
	if _parts.has_all(PARTS):
		return true
	for part: Node3D in _parts.values():
		part.free()
	_parts.clear()
	return false


## The plain look: the same fish in simple round pieces, in 0.1 m.
func _plain() -> void:
	var body := StoryClay.new()
	body.ball(Vector3(0, 0, 0), Vector3(3.1, 2.95, 3.2), PEARL)
	body.ball(Vector3(0, -0.35, 0.05), Vector3(2.8, 2.25, 2.9), BELLY)
	for side: float in NpcFigure.SIDES:
		body.ball(Vector3(side * 0.90, 0.36, -1.13), Vector3(0.78, 0.84, 0.6), INK, Vector3(0, -side * 0.67, 0))
		body.ball(Vector3(side * 0.90 - 0.12, 0.54, -1.42), Vector3(0.2, 0.24, 0.12), Color.WHITE)
		body.ball(Vector3(side * 1.02, -0.42, -1.06), Vector3(0.56, 0.5, 0.24), CHEEK, Vector3(0, -side * 0.78, 0))
	body.hoop(Vector3(0, -0.12, -1.62), Vector2(0.24, 0.26), 0.15, CORAL, Vector3(PI / 2, 0, 0))
	_piece("body", "Body", body, Vector3(0, 0.15, 0))
	var dorsal := StoryClay.new()
	for i: int in 4:
		dorsal.ball(Vector3(0, 0.55 - 0.09 * i * i, -0.35 + 0.42 * i), Vector3(0.26, 1.25, 0.62), CORAL, Vector3(0.25 + 0.3 * i, 0, 0))
	_piece("dorsal", "Dorsal", dorsal, Vector3(0, 0.285, 0.03))
	var tail := StoryClay.new()
	for side: float in NpcFigure.SIDES:
		tail.ball(Vector3(0, side * 0.50, 0.75), Vector3(0.28, 0.85, 1.7), CORAL, Vector3(-side * 0.62, 0, 0))
	_piece("tail", "Tail", tail, Vector3(0, 0.15, 0.15))
	for side: float in NpcFigure.SIDES:
		var fin := StoryClay.new()
		fin.ball(Vector3(side * 0.42, -0.12, 0.34), Vector3(1.1, 0.8, 0.26), CORAL, Vector3(0, -side * 0.65, -side * 0.35))
		_piece("fin_l" if side < 0 else "fin_r", "FinL" if side < 0 else "FinR", fin, Vector3(side * 0.14, 0.105, -0.01))
	var bubble := StoryClay.new()
	bubble.ball(Vector3.ZERO, Vector3.ONE * 0.6, Color("#cfeaf2"))
	_piece("body__Bubble", "Bubble", bubble, Vector3(0, 0.135, -0.215))


func _piece(id: String, part_name: String, clay: StoryClay, at: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = clay.mesh()
	part.position = at
	_fish.add_child(part)
	_parts[id] = part
