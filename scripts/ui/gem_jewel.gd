class_name GemJewel
extends ColorRect
## A cut gem that turns and catches the light. It only knows the gem's given name. Its shape and
## colors are in data/gems.json under "looks", and assets/shaders/gem.gdshader draws it.

const SHADER: Shader = preload("res://assets/shaders/gem.gdshader")
const MOST: int = 80
const EXTENT: float = 1.2
const INSIDE: Array[String] = ["plain", "bands", "change", "melon", "flame", "fern", "wave", "rings", "star", "band", "fire", "rose"]
const GLOW: Dictionary[String, float] = {"rim": 0.8, "slab": 0.9, "step": 0.6, "rose": 0.55}
const GIRDLE: float = 0.05
## How far a facet that is not ground yet sits outside the stone.
const UNCUT: float = 0.5

var gem: String = ""
## How much of the cutting is done, from 0 to 1. Facets appear one after another.
var cut: float = 1.0:
	set(value):
		if not is_equal_approx(cut, value):
			cut = value
			_send_planes()
## How shiny it is, from 0 to 1.
var shine: float = 1.0:
	set(value):
		shine = value
		_look.set_shader_parameter(&"polish", value)
var turning: bool = true
var _look := ShaderMaterial.new()
## Planes that are always there, then the facets in the order they are ground.
var _fixed: Array[Vector4] = []
var _facets: Array[Vector4] = []
var _clock: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look.shader = SHADER
	_look.set_shader_parameter(&"extent", EXTENT)
	material = _look
	_turn()


static func look(id: String) -> Dictionary:
	return Gems.data().looks[id]


static func color_of(id: String, which: int = 0) -> Color:
	return Color(str(look(id).colors[which]))


func show_gem(id: String) -> void:
	if id == gem:
		return
	gem = id
	var book: Dictionary = look(id)
	_look.set_shader_parameter(&"tint_a", color_of(id, 0))
	_look.set_shader_parameter(&"tint_b", color_of(id, 1))
	_look.set_shader_parameter(&"tint_c", color_of(id, 2))
	_look.set_shader_parameter(&"inside", INSIDE.find(str(book.inside)))
	_look.set_shader_parameter(&"dome", str(book.cut) == "dome")
	_look.set_shader_parameter(&"own_glow", GLOW.get(str(book.cut), 0.42))
	_fixed.clear()
	_facets.clear()
	if str(book.cut) == "dome":
		_look.set_shader_parameter(&"radii", Vector3(float(book.wide), 1.0, 0.62))
	else:
		_grind(str(book.cut), _outline(book))
	_send_planes()


func _process(delta: float) -> void:
	if turning and is_visible_in_tree() and not GameSettings.reduced_effects():
		_clock += delta
		_turn()


func _turn() -> void:
	var tilt := Basis(Vector3.UP, 0.42 * sin(_clock * 0.62 + 0.45)) * Basis(Vector3.RIGHT, 0.24 * cos(_clock * 0.47)) \
			* Basis(Vector3.BACK, 0.1 * sin(_clock * 0.31))
	_look.set_shader_parameter(&"turn", tilt)
	_look.set_shader_parameter(&"change", sin(_clock * 0.62 + 0.45) * 0.9)


# --- The shape ---------------------------------------------------------------------

## The sides of the stone seen from above: a direction, and how far out that side is.
static func _outline(book: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if book.has("corners"):
		var corners: Array = book.corners
		for i: int in corners.size():
			var a := Vector2(corners[i][0], corners[i][1])
			var b := Vector2(corners[(i + 1) % corners.size()][0], corners[(i + 1) % corners.size()][1])
			var way := (b - a).orthogonal().normalized()
			if way.dot(a) < 0.0:
				way = -way
			out.append(Vector2(way.angle(), way.dot(a)))
		return out
	var sides: int = int(book.get("sides", 16))
	for i: int in sides:
		var angle: float = TAU * i / sides + PI / 2.0
		var way := Vector2.from_angle(angle)
		var reach: float = 0.0
		if book.has("wide"):
			reach = Vector2(way.x * float(book.wide), way.y).length()
		else:
			for ball: Array in book.balls:
				reach = maxf(reach, way.dot(Vector2(ball[0], ball[1])) + float(ball[2]))
		out.append(Vector2(angle, reach))
	return out


## One facet that leans in from the side `edge`. It passes `scale` of the way out, at height `at`.
## `lean` is in degrees from flat. A facet under the stone faces away from the viewer.
static func _facet(edge: Vector2, lean: float, scale: float, at: float, under: bool = false) -> Vector4:
	var tip: float = deg_to_rad(lean)
	var way := Vector2.from_angle(edge.x) * sin(tip)
	var up: float = -cos(tip) if under else cos(tip)
	return Vector4(way.x, way.y, up, edge.y * scale * sin(tip) + at * up)


func _grind(style: String, edges: Array[Vector2]) -> void:
	for edge: Vector2 in edges:
		_fixed.append(Vector4(cos(edge.x), sin(edge.x), 0.0, edge.y))
	var table: float = 0.36
	match style:
		"step":
			for edge: Vector2 in edges:
				for tier: Vector3 in [Vector3(56, 1.0, GIRDLE), Vector3(42, 0.86, 0.2), Vector3(26, 0.72, 0.31)]:
					_facets.append(_facet(edge, tier.x, tier.y, tier.z))
				for tier: Vector3 in [Vector3(58, 1.0, -GIRDLE), Vector3(43, 0.8, -0.36), Vector3(28, 0.5, -0.62)]:
					_fixed.append(_facet(edge, tier.x, tier.y, tier.z, true))
			_fixed.append(Vector4(0, 0, -1, 0.8))
		"rose":
			for i: int in edges.size():
				var twist := Vector2(edges[i].x, edges[i].y)
				if i % 2 == 0:
					_facets.append(_facet(twist, 46, 1.0, GIRDLE))
					_facets.append(_facet(twist + Vector2(0.52, 0), 34, 0.87, 0.18))
					_facets.append(_facet(twist + Vector2(0.24, 0), 21, 0.62, 0.32))
				_fixed.append(_facet(twist + Vector2(0.2 if i % 2 == 0 else 0.0, 0), 45.0 if i % 2 == 0 else 38.0, 1.0, -GIRDLE - 0.01 * (i % 2), true))
			table = 0.42
		"rim":
			for i: int in edges.size():
				_facets.append(_facet(edges[i], 44.0 if i % 2 == 0 else 52.0, 1.0, GIRDLE))
				_fixed.append(_facet(edges[i], 34.0 if i % 2 == 0 else 40.0, 1.0, -GIRDLE, true))
			table = 0.22
		"slab":
			for edge: Vector2 in edges:
				_facets.append(_facet(edge, 45, 1.0, 0.1))
				_fixed.append(_facet(edge, 24, 1.0, -0.1, true))
			table = 0.17
		_:
			for i: int in edges.size():
				var main: bool = i % 2 == 0
				_facets.append(_facet(edges[i], 47.0, 1.0, GIRDLE))
				_facets.append(_facet(edges[i], 37.0 if main else 24.0, 0.93 if main else 0.71, 0.13 if main else 0.315))
				_fixed.append(_facet(edges[i], 41.5 if main else 46.0, 1.0, -GIRDLE, true))
	_fixed.append(Vector4(0, 0, 1, table))


func _send_planes() -> void:
	_look.set_shader_parameter(&"rough", 1.0 - cut)
	var all := PackedVector4Array()
	all.append_array(PackedVector4Array(_fixed))
	for i: int in _facets.size():
		var done: float = clampf(cut * (_facets.size() + 1) - i, 0.0, 1.0)
		all.append(_facets[i] + Vector4(0, 0, 0, UNCUT * (1.0 - done)))
	assert(all.size() <= MOST)
	_look.set_shader_parameter(&"count", all.size())
	all.resize(MOST)
	_look.set_shader_parameter(&"planes", all)
