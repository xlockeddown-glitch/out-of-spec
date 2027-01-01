class_name PictureWall
extends Node3D
## Dado's picture wall and the second press in the brick town (slice 1018). Every brick from the press hops to the next
## empty opening. One that fits goes in and is painted, and the others end up in a crate for short or long bricks.
## What stands here follows from the quest's saved page, so everyone sees the same wall.

const Q := preload("res://scripts/quest/picture_wall_quest.gd")
const Art := preload("res://scripts/world/hairbreadth_art.gd")
const Props := preload("res://scripts/world/maybe_yard_props.gd")
const SPOT: String = "pictures"
## The bottom of the first opening in the middle of its width, where the front of a brick goes.
const FIRST := Vector3(6.6, 0.75, 1.66)
const APART: float = 0.96
const OPENING := Vector2(0.84, 0.68)
const BRICK := Vector3(0.8, 0.56, 0.4)
## How much longer a brick is drawn for a tenth of a millimeter, m.
const MORE: float = 0.01
const PRESS := Vector3(13.05, 0, 1.75)
const OUT := PRESS + Vector3(-0.35, 0.5, 0.62)
const CRATES: Dictionary[String, Vector3] = {"short": Vector3(7.1, 0, 2.44), "long": Vector3(10.9, 0, 2.44)}
const PICTURES: int = 6
const NEXT_S: float = 0.5
const HOP_S: float = 0.5
const PAINT_S: float = 0.3
static var _meshes: Dictionary[Vector2i, ArrayMesh] = {}
var _shown: Array[int] = []
var _bricks: Array[MeshInstance3D] = []
var _plate: Node3D
var _end: Node3D
var _moving: Tween
var _scene: WalkAreaScene


static func build(room: Node3D, scene: WalkAreaScene) -> PictureWall:
	var wall := PictureWall.new()
	wall.name = "PictureWall"
	wall._scene = scene
	room.add_child(wall)
	wall._plate = Node3D.new()
	wall._plate.name = "Plate"
	wall._plate.position = PRESS + Vector3.UP * 1.02
	wall.add_child(wall._plate)
	var art := Art.new()
	art.press_plate()
	wall._plate.add_child(BrickRow._part(art, "Screw"))
	wall._show(false)
	GameState.side_changed.connect(wall.refresh)
	return wall


## The paint on a brick here: cream fits, blue is short and coral is long.
static func tint(size: int) -> Color:
	return Art.CREAM if Q.fits(size) else (Art.CORAL if size > 0 else Art.BLUE)


## Where brick number `nth` of `of` ends up, and the number of its picture, or -1.
static func place(of: Array[int], nth: int) -> Array:
	var size: int = of[nth]
	if Q.fits(size):
		var hole: int = Q.fitting(of.slice(0, nth))
		if hole < Q.holes():
			return [FIRST + Vector3(hole * APART, 0, 0), hole]
	var long: bool = size > 0
	var before: int = of.slice(0, nth).filter(func(other: int) -> bool: return not Q.fits(other) and (other > 0) == long).size()
	var crate: Vector3 = CRATES["long" if long else "short"]
	# Five lie across the crate, and more go on top.
	return [crate + Vector3((before % 5 - 2) * 0.405, 0.1 + before / 5 * 0.58, 0), -1]


static func _mesh(size: int, flat: bool) -> ArrayMesh:
	var key := Vector2i(size, int(flat))
	if not _meshes.has(key):
		var art := Art.new()
		art.brick(Vector3.ZERO, tint(size), 0.0, BRICK + Vector3(size * MORE, 0, 0))
		_meshes[key] = art.mesh()
	return _meshes[key]


func refresh() -> void:
	_show(not GameSettings.reduced_effects())


## Puts every brick where it belongs now. New ones come out of the press one after the other.
func _show(moving: bool) -> void:
	var page: Dictionary = GameState.side_state[Q.ID]
	var want := Q.tried(page)
	if _end == null and page.stage == "kept":
		_dress(Q.kept_pick(page))
	if want == _shown:
		return
	if _moving != null:
		_moving.kill()
	_plate.position = PRESS + Vector3.UP * 1.02
	for n: int in _bricks.size():
		_settle(n)
	var kept: int = _shown.size() if want.slice(0, _shown.size()) == _shown else 0
	while _bricks.size() > kept:
		_bricks.pop_back().free()
	_shown = want
	for n: int in range(kept, want.size()):
		_add(n)
	if not moving or kept == want.size():
		return
	_moving = create_tween().set_parallel()
	for n: int in range(kept, want.size()):
		_bring(n, (n - kept) * NEXT_S)


func _add(nth: int) -> void:
	var to: Array = place(_shown, nth)
	var brick := MeshInstance3D.new()
	brick.mesh = _mesh(_shown[nth], false)
	brick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(brick)
	_bricks.append(brick)
	if to[1] >= 0:
		var art := Art.new()
		art.picture(to[1] % PICTURES)
		art.trim()
		var picture := BrickRow._part(art, "Picture")
		picture.position = Vector3(0, BRICK.y * 0.5, BRICK.z * 0.5 - 0.012)
		brick.add_child(picture)
	_settle(nth)


## Ends whatever the brick was doing.
func _settle(nth: int) -> void:
	var to: Array = place(_shown, nth)
	_bricks[nth].position = to[0]
	_bricks[nth].rotation_degrees.y = 0.0 if to[1] >= 0 else 90.0
	_bricks[nth].visible = true
	if to[1] >= 0:
		_bricks[nth].get_child(0).visible = true
		_bricks[nth].get_child(0).scale = Vector3.ONE


## One brick's way: out of the press, over to the next empty opening, and in or off to a crate.
func _bring(nth: int, from: float) -> void:
	var brick: MeshInstance3D = _bricks[nth]
	var to: Array = place(_shown, nth)
	var hole: int = mini(Q.fitting(_shown.slice(0, nth)), Q.holes() - 1)
	var front := FIRST + Vector3(hole * APART, 0.03, 0.66)
	brick.position = OUT
	brick.rotation_degrees.y = 0.0
	brick.visible = false
	_moving.tween_property(_plate, "position:y", PRESS.y + 0.84, 0.12).set_delay(from)
	_moving.tween_property(_plate, "position:y", PRESS.y + 1.02, 0.2).set_delay(from + 0.14)
	_moving.tween_callback(brick.show).set_delay(from + 0.2)
	_moving.tween_method(_hop.bind(brick, OUT, front), 0.0, 1.0, HOP_S).set_delay(from + 0.2)
	var there: float = from + 0.2 + HOP_S
	if to[1] >= 0:
		var picture: Node3D = brick.get_child(0)
		picture.visible = false
		_moving.tween_property(brick, "position", to[0], 0.22).set_delay(there).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_moving.tween_callback(func() -> void:
			picture.scale = Vector3.ONE * 0.1
			picture.show()
			_thump()).set_delay(there + 0.22)
		_moving.tween_property(picture, "scale", Vector3.ONE, PAINT_S).from(Vector3.ONE * 0.1).set_delay(there + 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	# It bumps against the opening once before it goes away.
	_moving.tween_property(brick, "position:z", front.z - 0.16, 0.1).set_delay(there)
	_moving.tween_property(brick, "position:z", front.z, 0.1).set_delay(there + 0.1)
	_moving.tween_method(_hop.bind(brick, front, to[0]), 0.0, 1.0, HOP_S).set_delay(there + 0.22)
	_moving.tween_property(brick, "rotation_degrees:y", 90.0, HOP_S).set_delay(there + 0.22)
	_moving.tween_callback(_thump).set_delay(there + 0.22 + HOP_S)


static func _hop(way: float, brick: Node3D, from: Vector3, to: Vector3) -> void:
	brick.position = from.lerp(to, way) + Vector3.UP * (sin(way * PI) * 0.75)


func _thump() -> void:
	(_scene.get_node(^"PlaceSounds") as PlaceSounds).ask(&"thump")


## After the quest there are flags over the wall and a sign that says where Dado's bricks come from.
func _dress(pick: String) -> void:
	_end = Node3D.new()
	_end.name = "Kept"
	add_child(_end)
	var art := Art.new()
	var from := Vector3(6.15, 2.02, 1.5)
	var to := Vector3(11.85, 2.02, 1.5)
	for post: Vector3 in [from, to]:
		art.rod(Vector3(post.x, 1.7, post.z), post, 0.04, Art.MUSTARD)
		art.ball(Vector3.ONE * 0.13, Art.CORAL, post, Vector3.ZERO, 8)
	art.flags(from, to, 0.06)
	art.box(Vector3(2.5, 0.24, 0.05), Art.CREAM, Vector3(9.0, 1.61, 1.935), Vector3.ZERO, 0.05)
	art.trim()
	_end.add_child(BrickRow._part(art, "Flags"))
	Props.words(_end, Q.line("sign_" + pick), Vector3(9.0, 1.61, 1.965), Props.INK, 0.0032)


# --- What always stands here -----------------------------------------------------------

## The low wall with its openings, the crates and the second press.
static func scenery(art: Art) -> void:
	var holes: int = Q.holes()
	var left: float = FIRST.x - APART * 0.5
	var wide: float = holes * APART
	var back: float = FIRST.z - 0.02
	art.box(Vector3(wide, OPENING.y + 0.1, 0.08), Art.PLUM, Vector3(left + wide * 0.5, FIRST.y + OPENING.y * 0.5, back - 0.24), Vector3.ZERO, 0.02)
	for n: int in holes:
		var x: float = FIRST.x + n * APART
		art.brick(Vector3(x, 0.37, back), Art.shade(Art.BLUE, n, 1), 0.0, Vector3(APART, 0.37, 0.56), false)
		if n > 0:
			art.brick(Vector3(x - APART * 0.5, 0, back), Art.shade(Art.BLUE, n, 4), 0.0, Vector3(APART, 0.37, 0.56), false)
		art.brick(Vector3(x, FIRST.y + OPENING.y, back), Art.shade(Art.BLUE, n, 2), 0.0, Vector3(APART, 0.28, 0.56), true)
	for side: float in [0.25, holes - 0.25]:
		art.brick(Vector3(left + side * APART, 0, back), Art.shade(Art.BLUE, int(side), 5), 0.0, Vector3(APART * 0.5, 0.37, 0.56), false)
	for n: int in holes + 1:
		art.brick(Vector3(left + n * APART, FIRST.y - 0.01, back), Art.shade(Art.MUSTARD, n, 3), 90.0, Vector3(0.52, OPENING.y + 0.02, 0.12 if n % holes else 0.2), false)
	for crate: Vector3 in CRATES.values():
		art.crate(crate)
	art.press(PRESS)


static func labels(root: Node3D) -> void:
	for side: String in CRATES:
		Props.words(root, Q.line("crate_" + side), CRATES[side] + Vector3(0, 0.33, 0.56), Props.INK, 0.003)
	Props.words(root, Q.line("second_press"), PRESS + Vector3(0, 1.69, 0.255), Props.INK, 0.003)
