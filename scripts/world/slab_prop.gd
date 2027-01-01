class_name SlabProp
extends StaticBody3D

const SITE := PracticeSlab.SITE
const PAINT := [Color("#65ffe1"), Color("#ffae57"), Color("#ff709a"), Color("#ffef77"), Color("#b8abff")]
const ROCK := Color("#8585a9")
const MILK := Color("#fff4cd")
const TURN := Basis(Vector3.UP, PI / 4)
const FOOT := AABB(Vector3(-2.9, -0.2, -1.4), Vector3(10.5, 7.6, 4.6))
const GOLD := Color("#ffc933")
const SIGN_AT := Vector3(5.0, 1.95, 1.3)
const SIGN_TILT := -0.5
const SIGN_SIZE := Vector2(5.0, 2.5)
var art: MeshInstance3D
var names := Label3D.new()
var heading := Label3D.new()

static func clear_of_slab(prop: Dictionary) -> bool:
	var size := Vector3(ZoneScatter.RECIPES[prop.kind][1]) / ZoneScatter.PARTS
	var pose := ZoneScatter.transform_of(prop, ZoneScatter.MOON_GRID_SIZE)
	return not FOOT.intersects(Transform3D(TURN, SITE).inverse() * pose * AABB(-size * 0.5, size))

func _ready() -> void:
	name = "PracticeSlab"
	transform = Transform3D(TURN, SITE)
	for rock: MeshInstance3D in get_parent().get_node("RegolithScatter").find_children("*", "MeshInstance3D", true, false):
		if FOOT.intersects(global_transform.affine_inverse() * rock.global_transform * rock.get_aabb()):
			rock.hide()
	var wall := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.65, 5, 0.92)
	wall.shape = shape
	wall.position = Vector3(0, 2.42, -0.36)
	wall.rotation.x = -0.15
	add_child(wall)
	# The sign stands clear of the slab on its right and leans back toward the hub camera.
	var lean := Basis(Vector3.RIGHT, SIGN_TILT)
	for label: Label3D in [names, heading]:
		add_child(label)
		label.font_size = 48
		label.modulate = MILK
		label.rotation.x = SIGN_TILT
		label.double_sided = false
	heading.modulate = GOLD
	heading.text = "TOP CLIMBERS"
	heading.pixel_size = 0.0085
	heading.position = SIGN_AT + lean * Vector3(0, 0.88, 0.17)
	names.position = SIGN_AT + lean * Vector3(0, -0.1, 0.17)
	BoardWords.over([heading, names])
	GameState.slab_changed.connect(_paint)
	GameState.loadouts_changed.connect(_paint)
	_paint()

func _paint() -> void:
	if art != null:
		art.free()
	var st := UmbraCamp._begin()
	# Three courses of stone leave a chipped bevel around the climbing face.
	var rim: Array[Vector3] = []
	for i: int in 24:
		var v := Vector2.from_angle(TAU * i / 24.0)
		var x := signf(v.x) * pow(absf(v.x), 0.48) * (2.5 + sin(i * 5.0) * 0.13)
		var y := 2.43 + signf(v.y) * pow(absf(v.y), 0.48) * 2.58
		rim.append(Vector3(x, y, -0.15 * y))
	var center := Vector3(0, 2.43, -0.365)
	for i: int in rim.size():
		var a := rim[i - 1]
		var b := rim[i]
		var p := center.lerp(a, 0.91) + Vector3.BACK * 0.5
		var q := center.lerp(b, 0.91) + Vector3.BACK * 0.5
		UmbraCamp._sheet(st, [[p, q], [a, b], [a + Vector3.FORWARD * 0.46, b + Vector3.FORWARD * 0.46]], ROCK.lightened(0.09 * (i % 4)))
		UmbraCamp._tri(st, center + Vector3.BACK * 0.5, q, p, ROCK)
		UmbraCamp._tri(st, center + Vector3.FORWARD * 0.46, a + Vector3.FORWARD * 0.46, b + Vector3.FORWARD * 0.46, ROCK)
	for i: int in 18:
		var y := 0.75 + (i / 3) * 0.68
		var at := Vector3((i % 3 - 1) * 1.3 + sin(i * 3.4) * 0.34, y, 0.55 - y * 0.15)
		var k: int = (i + i / 3) % 3
		UmbraLedge._oval(st, at, Vector3(0.32, [0.22, 0.12, 0.27][k], 0.19), PAINT[k], 0.16)
		UmbraLedge._oval(st, at + Vector3.BACK * 0.19, Vector3.ONE * 0.052, Color("#353151"))
	var mat := Vector3(0, 0.09, 1.68)
	var flat := Basis(Vector3.RIGHT, -PI / 2)
	UmbraCamp._panel(st, mat, Vector2(4, 2.6), 0.32, PAINT[2], flat)
	UmbraCamp._panel(st, mat + Vector3.UP * 0.12, Vector2(4.04, 2.64), 0.06, MILK, flat)
	for x: int in [-1, 1]:
		UmbraLedge._oval(st, mat + Vector3(x * 0.93, 0.15, 0), Vector3(1, 0.18, 1.29), PAINT[1], 0.04)
	var pot := Vector3(-2.38, -0.06, 1.45)
	UmbraCamp._tube(st, pot, pot + Vector3.UP * 0.66, Vector2.ONE * 0.33, PAINT[0])
	UmbraCamp._tube(st, pot + Vector3.UP * 0.58, pot + Vector3.UP * 0.7, Vector2.ONE * 0.39, PAINT[4])
	UmbraLedge._oval(st, pot + Vector3.UP * 0.7, Vector3(0.32, 0.11, 0.32), Color.WHITE, 0.18)
	var count := PracticeSlab.flags(GameState.slab_total)
	for i: int in count:
		# Each pole is planted in the rim where the slab's top edge is.
		var x := (i - 2) * 1.1
		var rim_y := 2.43 + 2.58 * pow(sqrt(1 - pow(absf(x) / 2.5, 2 / 0.48)), 0.48)
		var tip := Vector3(x, rim_y + 2.4, -0.68)
		UmbraCamp._tube(st, tip - Vector3.UP * 2.7, tip, Vector2.ONE * 0.075, MILK)
		var cloth: Array[Array] = []
		for j: int in 7:
			var end := tip + Vector3(j * 0.15, -sin(j * 0.7) * 0.15, sin(j * 1.3) * 0.15)
			cloth.append([end, end - Vector3.UP * (1.3 - j * 0.06)])
		UmbraCamp._sheet(st, cloth, PAINT[i])
	# The bell hangs at the top middle on a bracket, just above the rim and below the middle pennant.
	var bell := Vector3(0, 5.55, 0.4)
	UmbraCamp._tube(st, Vector3(0, 4.9, -0.1), Vector3(0, 4.9, 0.4), Vector2.ONE * 0.11, GOLD.darkened(0.3))
	UmbraCamp._tube(st, Vector3(0, 4.9, 0.4), bell + Vector3.UP * 0.35, Vector2.ONE * 0.09, GOLD.darkened(0.3))
	UmbraLedge._oval(st, bell, Vector3(0.52, 0.5, 0.52), GOLD, 0.03)
	UmbraCamp._tube(st, bell + Vector3.DOWN * 0.36, bell + Vector3.DOWN * 0.56, Vector2.ONE * 0.66, GOLD.lightened(0.12))
	UmbraLedge._oval(st, bell + Vector3.DOWN * 0.62, Vector3.ONE * 0.15, GOLD.darkened(0.35))
	names.visible = count == 5
	heading.visible = names.visible
	if names.visible:
		var rows: Dictionary = GameState.slab_climbs
		var ids: Array = rows.keys()
		ids.sort()
		ids.sort_custom(func(a: String, b: String) -> bool: return rows[a].total > rows[b].total)
		names.text = "\n".join(ids.slice(0, 3).map(func(id: String) -> String: return CoopUI.player_name(id)))
		var widest: float = 1.0
		for line: String in names.text.split("\n"):
			widest = maxf(widest, ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, names.font_size).x)
		# The longest allowed name fills the board; short names stay at a size that reads from the hub camera.
		names.pixel_size = minf(0.0085, (SIGN_SIZE.x - 0.5) / widest)
		var lean := Basis(Vector3.RIGHT, SIGN_TILT)
		for x: int in [-1, 1]:
			UmbraCamp._tube(st, SIGN_AT + Vector3(x * 2.0, -1.95, -0.2), SIGN_AT + Vector3(x * 2.0, -0.5, -0.2), Vector2.ONE * 0.1, MILK)
		UmbraCamp._panel(st, SIGN_AT, SIGN_SIZE, 0.22, ROCK.darkened(0.55), lean)
	art = UmbraCamp._finish(self, st, "StoneAndCloth")
