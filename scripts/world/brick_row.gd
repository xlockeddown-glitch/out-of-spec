class_name BrickRow
extends Node3D
## Lintel's long bench in the brick town (slice 1017): the row of bricks lying on it, and a dial that shows how much
## longer the row is than the drawing. What lies here follows from the quest's saved page, so everyone sees the same row.

const Q := preload("res://scripts/quest/brick_row_quest.gd")
const Art := preload("res://scripts/world/hairbreadth_art.gd")
const Props := preload("res://scripts/world/maybe_yard_props.gd")
const SPOT: String = "bench"
## The left end of the row, where the bricks touch the stop, m.
const START := Vector3(-9.35, 0.52, 7.85)
const SIZE := Vector3(0.25, 0.25, 0.36)
const DIAL := Vector3(-3.15, 1.35, 7.95)
const FACING := Vector3(-22, 45, 0)
const FACE: float = 0.66
## How far the needle turns for a millimeter, degrees.
const TURN: float = 13.5
const DROP_S: float = 0.26
const APART_S: float = 0.05
var _shown: Array[int] = []
var _bricks: Array[MeshInstance3D] = []
var _dots: Array[float] = []
var _needle: Node3D
var _marks: MeshInstance3D
var _end: Node3D
var _moving: Tween
var _scene: WalkAreaScene


static func build(room: Node3D, scene: WalkAreaScene) -> BrickRow:
	var row := BrickRow.new()
	row.name = "BrickRow"
	row._scene = scene
	room.add_child(row)
	row._needle = Node3D.new()
	row._needle.name = "Needle"
	row._needle.transform = RoundKit.pose(DIAL, FACING)
	row.add_child(row._needle)
	row._needle.add_child(_part("Hand", Art.kept("needle", func(art: Art) -> void:
		art.box(Vector3(0.055, 0.66, 0.03), Art.PLUM, Vector3(0, 0.2, 0.17), Vector3.ZERO, 0.02)
		art.ball(Vector3(0.17, 0.17, 0.1), Art.MUSTARD, Vector3(0, 0, 0.18), Vector3.ZERO, 10), false)))
	row._marks = MeshInstance3D.new()
	row._marks.name = "Dots"
	row._marks.mesh = ArrayMesh.new()
	row.add_child(row._marks)
	row._show(false)
	GameState.side_changed.connect(row.refresh)
	return row


static func _part(named: String, mesh: ArrayMesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = named
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return part


static func _mesh(size: int) -> ArrayMesh:
	return Art.kept("row_brick_%d" % size, func(art: Art) -> void: art.brick(Vector3.ZERO, Art.size_tint(size), 0.0, SIZE), true)


func refresh() -> void:
	_show(not GameSettings.reduced_effects())


## Lays the row that belongs here now. New bricks come down one after the other, and the needle follows.
func _show(moving: bool) -> void:
	var page: Dictionary = GameState.side_state[Q.ID]
	var want := Q.lying(page)
	var dots := Q.dots(page)
	if _end == null and page.stage == "kept":
		_dress(Q.kept_pick(page))
	if want == _shown and dots == _dots and _needle.has_meta("set"):
		return
	_needle.set_meta("set", true)
	if _moving != null:
		_moving.kill()
	for n: int in _bricks.size():
		_bricks[n].position = place(n)
		_bricks[n].visible = true  # It may still have been waiting its turn.
	var kept: int = _shown.size() if want.size() >= _shown.size() and want.slice(0, _shown.size()) == _shown else 0
	while _bricks.size() > kept:
		_bricks.pop_back().free()
	for n: int in range(kept, want.size()):
		var brick := MeshInstance3D.new()
		brick.mesh = _mesh(want[n])
		brick.position = place(n)
		brick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		add_child(brick)
		_bricks.append(brick)
	_shown = want
	_dots = dots
	var hand: Node3D = _needle.get_node(^"Hand")
	var turn: float = -deg_to_rad(way(Q.over_mm(want)))
	if not moving:
		hand.rotation.z = turn
		_mark()
		return
	_moving = create_tween().set_parallel()
	var last: float = 0.0
	for n: int in range(kept, want.size()):
		_bricks[n].position.y += 1.0
		_bricks[n].visible = false
		last = (n - kept) * APART_S
		_moving.tween_callback(_bricks[n].show).set_delay(last)
		_moving.tween_property(_bricks[n], "position:y", START.y, DROP_S).set_delay(last).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_moving.tween_property(hand, "rotation:z", turn, last + DROP_S + 0.2).set_trans(Tween.TRANS_SINE)
	_moving.chain().tween_callback(func() -> void:
		_mark()
		if kept < want.size():
			(_scene.get_node(^"PlaceSounds") as PlaceSounds).ask(&"thump"))


static func place(nth: int) -> Vector3:
	return START + Vector3((nth + 0.5) * SIZE.x, 0, 0)


## Where a length points on the dial, degrees to the right of straight up. A row of average bricks points straight up.
static func way(over: float) -> float:
	return clampf(over - (Q.typical_row() - Q.drawn_row()), -8.5, 8.5) * TURN


## A painted dot outside the dial for every row that was measured. Dots that would touch go further out.
func _mark() -> void:
	_marks.mesh = Art.kept("dots_" + str(_dots), _paint_dots, false) if not _dots.is_empty() else ArrayMesh.new()


func _paint_dots(art: Art) -> void:
	art.frame = RoundKit.pose(DIAL, FACING)
	var before: Array[float] = []
	for over: float in _dots:
		var near: int = before.filter(func(other: float) -> bool: return absf(other - over) < 0.75).size()
		before.append(over)
		var at: float = deg_to_rad(way(over))
		art.ball(Vector3(0.16, 0.16, 0.1), Art.size_tint(over / Q.count() * 10.0), Vector3(sin(at), cos(at), 0) * (1.0 + near * 0.17) + Vector3.BACK * 0.1, Vector3.ZERO, 8)


## After the quest the row stays, with flags over it and a sign with the length that Lintel builds with.
func _dress(pick: String) -> void:
	_end = Node3D.new()
	_end.name = "Kept"
	add_child(_end)
	_end.add_child(_part("Flags", Art.kept("row_flags", _flags, true)))
	Props.words(_end, Q.sign_text(pick), Vector3(-6.85, 0.28, 8.385), Props.INK, 0.0032)


static func _flags(art: Art) -> void:
	var from := START + Vector3(-0.35, 1.0, -0.42)
	var to := START + Vector3(Q.count() * SIZE.x + 0.1, 1.0, -0.42)
	for post: Vector3 in [from, to]:
		art.rod(Vector3(post.x, 0, post.z), post, 0.04, Art.MUSTARD)
		art.ball(Vector3.ONE * 0.13, Art.CORAL, post, Vector3.ZERO, 8)
	art.flags(from, to, 0.16)
	art.brick(Vector3(-6.85, 0.1, 8.32), Art.CREAM, 0.0, Vector3(2.5, 0.36, 0.1), false)


# --- What always stands here -----------------------------------------------------------

## The bench, the stop at its left end and the dial.
static func scenery(art: Art) -> void:
	var long: float = Q.count() * SIZE.x
	for n: int in 6:
		for step: int in 2:
			art.brick(Vector3(START.x + 0.1 + n * (long - 0.2) / 5.0, step * 0.19, START.z), Art.shade(Art.CORAL if (n + step) % 2 else Art.CLAY, n, step), 90.0, Vector3(0.62, 0.19, 0.34), false)
	for n: int in 5:
		art.brick(Vector3(START.x + (n + 0.5) * long / 5.0, 0.38, START.z), Art.shade(Art.CREAM.darkened(0.1), n, 3, 0.04), 0.0, Vector3(long / 5.0, 0.14, 0.74), false)
	art.brick(START + Vector3(-0.13, -0.14, 0), Art.PLUM, 90.0, Vector3(0.74, 0.56, 0.24), true)
	for step: int in 3:
		art.brick(Vector3(DIAL.x, step * 0.24, DIAL.z - 0.1), Art.shade(Art.SAGE, step, 5), 45.0, Vector3(0.8 - step * 0.12, 0.24, 0.44), false)
	art.frame = RoundKit.pose(DIAL, FACING)
	art.can(0.78, 0.78, 0.1, Art.PLUM, Vector3.BACK * -0.06, Vector3(90, 0, 0), 24, 0.0)
	art.can(FACE + 0.05, FACE + 0.05, 0.1, Art.CREAM, Vector3.ZERO, Vector3(90, 0, 0), 24, 0.0)
	for n: int in 16:
		var turn: float = n * 22.5
		var out := Vector3(sin(deg_to_rad(turn)), cos(deg_to_rad(turn)), 0)
		art.frame = RoundKit.pose(DIAL, FACING) * RoundKit.pose(out * 0.7, Vector3(0, 0, -turn))
		art.brick(Vector3.ZERO, Art.shade(Art.CORAL if n % 2 else Art.CLAY, n, 2, 0.06), 0.0, Vector3(0.29, 0.17, 0.26), true)
	art.frame = RoundKit.pose(DIAL, FACING)
	for mm: int in range(-4, 13):
		var at: float = deg_to_rad(way(mm))
		var big: bool = mm % 4 == 0
		art.box(Vector3(0.03 if big else 0.018, 0.13 if big else 0.07, 0.02), Art.PLUM, Vector3(sin(at), cos(at), 0) * (0.6 if big else 0.63) + Vector3.BACK * 0.105, Vector3(0, 0, -way(mm)), 0.005, 0.0)
	art.frame = Transform3D.IDENTITY


static func labels(root: Node3D) -> void:
	var face: Transform3D = RoundKit.pose(DIAL, FACING)
	for mm: int in range(-4, 13, 4):
		var at: float = deg_to_rad(way(mm))
		Props.words(root, SP811.integer(mm), face * (Vector3(sin(at), cos(at), 0) * 0.44 + Vector3.BACK * 0.115), Props.INK, 0.0026, FACING)
	Props.words(root, "mm", face * Vector3(0, -0.38, 0.115), Props.INK, 0.0026, FACING)
