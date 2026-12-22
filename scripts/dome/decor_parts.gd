class_name DecorParts
extends RefCounted
## Colors and shared parts of the older decor pieces: DecorLookFurniture and DecorLookFinds build
## with them. No teal, amber or red: here those mean a reading (README, Palette).

const WOOD := DecorLook.WOOD
const WOOD_DARK := DecorLook.WOOD_DARK
const WOOD_PALE := DecorLook.WOOD_PALE
const BRASS := DecorLook.BRASS
const CREAM := DecorLook.CREAM
const PAPER := DecorLook.PAPER
const INK := DecorLook.INK
const STONE := DecorLook.STONE
const STONE_DARK := DecorLook.STONE_DARK
const MARS := DecorLook.MARS
const MARS_DARK := DecorLook.MARS_DARK
const LEAF := DecorLook.LEAF
const LAMP := DecorLook.LAMP
const LEAF_PALE := Color("#7FA35B")
const CLAY := Color("#A8623F")
const PLUM := Color("#6E4358")
const PLUM_PALE := Color("#94677C")
const BLUE := Color("#566A8C")
const BLUE_PALE := Color("#8496B4")
const OCHRE := Color("#A98545")
const SILK := Color("#EDE6DA")
const SILK_SHADE := Color("#CFC4B4")
const ROSE := Color("#C9A0A8")
const ICE := Color("#CBD8EA")
const ICE_DEEP := Color("#93A5CA")
const VIOLET := Color("#A79CCB")
const BASALT := Color("#45423F")
const BASALT_PALE := Color("#6A6662")
const STEEL := Color("#B4B9C1")
const STEEL_DARK := Color("#6F7780")
## Backs of books, in the order they stand.
const BOOKS: Array[Color] = [PLUM, OCHRE, BLUE, CREAM, MARS_DARK, LEAF, BLUE_PALE, WOOD_PALE, PLUM_PALE, STONE]
## What a mounted fish is painted in, by its place in the fish list.
const FISH: Array[Color] = [Color("#7E8E9C"), Color("#A9875C"), Color("#B9A9C4"), Color("#8F9A6B"), Color("#C9B79B"), Color("#6C7FA3"), Color("#B0785B")]
## A rod with this turn has its end toward you, and one with ALONG lies from left to right.
const FACING := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
const ALONG := Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))


## Four square legs under a top of `size`, from the floor up to `high`.
static func _legs(shapes: DecorLook.Shapes, size: Vector2, high: float, thick: float, color: Color, from: float = 0.0) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			shapes.box(Vector3(x * (size.x - thick) * 0.5, (from + high) * 0.5, z * (size.y - thick) * 0.5), Vector3(thick, high - from, thick), color)


## Books side by side from `x` to `end`, their backs toward you.
static func _books(shapes: DecorLook.Shapes, x: float, end: float, y: float, z: float, first: int) -> void:
	var i: int = first
	while x < end - 0.03:
		var wide: float = 0.035 + 0.012 * float(i * 5 % 3)
		var tall: float = 0.2 + 0.025 * float(i * 7 % 4)
		shapes.box(Vector3(x + wide * 0.5, y + tall * 0.5, z), Vector3(wide - 0.006, tall, 0.2), BOOKS[i % BOOKS.size()])
		x += wide
		i += 1


## A frame on the wall with a sheet in it.
static func _frame(shapes: DecorLook.Shapes, size: Vector2, color: Color, sheet: Color, rim: float = 0.05) -> void:
	shapes.box(Vector3(0, 0, 0.025), Vector3(size.x, size.y, 0.05), color)
	shapes.box(Vector3(0, 0, 0.045), Vector3(size.x - rim * 2.0, size.y - rim * 2.0, 0.02), sheet)


## A pot with its rim and earth, `high` tall.
static func _pot(shapes: DecorLook.Shapes, radius: float, high: float, color: Color, rim: Color) -> void:
	shapes.rod(Vector3(0, high * 0.45, 0), radius * 0.86, high * 0.9, color)
	shapes.rod(Vector3(0, high * 0.88, 0), radius, high * 0.24, rim)
	shapes.rod(Vector3(0, high * 0.97, 0), radius * 0.84, high * 0.1, INK)


## A small table for what is too small to stand on the floor.
static func _plinth(shapes: DecorLook.Shapes, high: float) -> void:
	_legs(shapes, Vector2(0.5, 0.44), high - 0.05, 0.05, WOOD_DARK)
	shapes.box(Vector3(0, high - 0.03, 0), Vector3(0.58, 0.06, 0.5), WOOD)


## A straight rod between two points.
static func _bar(shapes: DecorLook.Shapes, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var along: Vector3 = to - from
	shapes.rod((from + to) * 0.5, radius, along.length(), color, Basis(Quaternion(Vector3.UP, along.normalized())))


## A flat leaf from one point to another.
static func _blade(shapes: DecorLook.Shapes, from: Vector3, to: Vector3, wide: float, color: Color) -> void:
	var along: Vector3 = to - from
	var up: Vector3 = along.normalized()
	var side: Vector3 = up.cross(Vector3(along.x, 0, along.z).normalized() + Vector3.UP * 0.01).normalized()
	shapes.box((from + to) * 0.5, Vector3(wide, along.length(), 0.012), color, Basis(side, up, side.cross(up)))


## A long crystal, square and turned on its edge, leaning toward `lean`.
static func _crystal(shapes: DecorLook.Shapes, foot: Vector3, tall: float, thick: float, color: Color, lean: Vector3 = Vector3.ZERO) -> void:
	var up: Vector3 = (Vector3.UP + lean).normalized()
	var turn := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, PI * 0.25)
	shapes.box(foot + up * tall * 0.45, Vector3(thick, tall * 0.9, thick), color, turn)
	shapes.box(foot + up * tall * 0.9, Vector3(thick * 0.62, tall * 0.2, thick * 0.62), color.lightened(0.3), turn)


## Square tiles in a frame, a letter for each.
static func _tiles(shapes: DecorLook.Shapes, picture: Array[String], tile: Vector2, tints: Dictionary) -> void:
	for row: int in picture.size():
		for column: int in picture[row].length():
			var color: Color = tints[picture[row][column]]
			if (row * 7 + column * 3) % 4 == 0:
				color = color.darkened(0.12)
			var at: Vector2 = (Vector2(column, row) - Vector2(picture[row].length() - 1, picture.size() - 1) * 0.5) * tile
			shapes.box(Vector3(at.x, -at.y, 0.06), Vector3(tile.x - 0.009, tile.y - 0.009, 0.02), color)


## A dial on the wall with its needle at `turn`, 0 straight up.
static func _dial(shapes: DecorLook.Shapes, at: Vector3, radius: float, turn: float) -> void:
	shapes.rod(at, radius, 0.06, BRASS, FACING)
	shapes.rod(at + Vector3(0, 0, 0.022), radius * 0.84, 0.03, PAPER, FACING)
	for tick: int in 7:
		var around: float = (tick - 3) * 0.7
		shapes.box(at + Vector3(sin(around), cos(around), 0) * radius * 0.68 + Vector3(0, 0, 0.038), Vector3(0.012, radius * 0.2, 0.004), INK, Basis(Vector3.BACK, -around))
	shapes.box(at + Vector3(sin(turn), cos(turn), 0) * radius * 0.26 + Vector3(0, 0, 0.043), Vector3(0.016, radius * 0.7, 0.006), PLUM, Basis(Vector3.BACK, -turn))
	shapes.rod(at + Vector3(0, 0, 0.045), radius * 0.13, 0.014, INK, FACING)


## With `lit` over 0 the lamp in it shows between its boards.
static func _crate(shapes: DecorLook.Shapes, lit: float) -> void:
	if lit > 0.0:
		shapes.lit().box(Vector3(0, 0.26, 0), Vector3(0.44, 0.44, 0.44), LAMP)
	else:
		shapes.box(Vector3(0, 0.27, 0), Vector3(0.5, 0.48, 0.5), WOOD_DARK)
	_legs(shapes, Vector2(0.6, 0.6), 0.54, 0.07, WOOD)
	for board: int in 3:
		var y: float = 0.1 + board * 0.17
		for side: float in [-1.0, 1.0]:
			shapes.box(Vector3(0, y, side * 0.275), Vector3(0.5, 0.12, 0.03), WOOD_PALE)
			shapes.box(Vector3(side * 0.275, y, 0), Vector3(0.03, 0.12, 0.5), WOOD_PALE)
	for board: int in 4:
		shapes.box(Vector3(-0.225 + board * 0.15, 0.54, 0), Vector3(0.13, 0.03, 0.6), WOOD_PALE if board % 2 == 0 else WOOD)
	if lit <= 0.0:
		shapes.box(Vector3(0, 0.27, 0.295), Vector3(0.62, 0.06, 0.015), WOOD, Basis(Vector3.BACK, 0.62))
