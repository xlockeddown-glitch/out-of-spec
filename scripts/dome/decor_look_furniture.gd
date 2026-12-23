class_name DecorLookFurniture
extends DecorParts
## What the older furniture looks like: the shop's pieces, and all that holds a fish, a dish or a
## pet. DecorLook has the two doors in, build() and height(); a floor piece has its front toward
## +Z. Every look is a [PLACEHOLDER] made of plain shapes, and view only. What glows does it in
## the lamp color, in its material: no piece here has a light of its own.

## Height of each piece in metres, for the ghost.
const HEIGHTS: Dictionary = {
	"decor_shop_bunk": 1.35, "decor_shop_table": 0.86, "decor_shop_chair": 0.98, "decor_shop_shelf": 1.16,
	"decor_shop_lamp": 0.96, "decor_shop_rug": 0.03, "decor_shop_desk": 0.96, "decor_shop_stool": 0.5,
	"decor_shop_crate": 0.56, "decor_shop_plant": 0.88, "decor_shop_print": 0.72, "decor_shop_curtain": 1.57,
	"decor_shop_floor_lamp": 1.62, "decor_shop_bookshelf": 1.73, "decor_shop_armchair": 0.92,
	"decor_shop_wardrobe": 1.95, "decor_shop_fern": 1.5, "decor_shop_wall_lamp": 0.57, "decor_trophy_mount": 0.64,
	"decor_trophy_plaque": 0.64, "decor_dish_stand": 0.88, "decor_dish_cabinet": 1.7, "decor_pet_bed": 0.31,
	"decor_pet_bed_deluxe": 0.62,
}
## Where a companion lies in each pet bed: the top of the cushion under it, its turn, and the room it
## has there: across, up and along (PetsAtHome) [PLACEHOLDER].
const PET_SPOTS: Dictionary = {
	"decor_pet_bed": [[Vector3(-0.06, 0.19, 0.03), -PI * 0.5 - 0.25, Vector3(0.5, 0.42, 0.78)]],
	"decor_pet_bed_deluxe": [[Vector3(-0.23, 0.29, 0.04), PI - 0.2, Vector3(0.42, 0.42, 0.72)], [Vector3(0.23, 0.29, 0.04), PI + 0.2, Vector3(0.42, 0.42, 0.72)]],
}
## The fish on a mount is as long as it was, up to what the board holds [PLACEHOLDER].
const LEAST_FISH_M: float = 0.2


static func build(piece_id: String, root: Node3D, shapes: DecorLook.Shapes, extra: Dictionary) -> void:
	match piece_id:
		"decor_shop_bunk":
			_bunk(shapes)
		"decor_shop_table":
			_table(shapes)
		"decor_shop_chair":
			_chair(shapes)
		"decor_shop_shelf":
			_shelf(shapes)
		"decor_shop_lamp":
			_lamp(shapes)
		"decor_shop_rug":
			_rug(shapes)
		"decor_shop_desk":
			_desk(shapes)
		"decor_shop_stool":
			_stool(shapes)
		"decor_shop_crate":
			_crate(shapes, 0.0)
		"decor_shop_plant":
			_plant(shapes)
		"decor_shop_print":
			_print(shapes)
		"decor_shop_curtain":
			_curtain(shapes)
		"decor_shop_floor_lamp":
			_floor_lamp(shapes)
		"decor_shop_bookshelf":
			_bookshelf(shapes)
		"decor_shop_armchair":
			_armchair(shapes)
		"decor_shop_wardrobe":
			_wardrobe(shapes)
		"decor_shop_fern":
			_fern(shapes)
		"decor_shop_wall_lamp":
			_wall_lamp(shapes)
		"decor_trophy_mount":
			_trophy(root, shapes, extra, true)
		"decor_trophy_plaque":
			_trophy(root, shapes, extra, false)
		"decor_dish_stand":
			_dish_stand(shapes, extra)
		"decor_dish_cabinet":
			_dish_cabinet(shapes, extra)
		"decor_pet_bed":
			_pet_bed(shapes)
		"decor_pet_bed_deluxe":
			_pet_bed_deluxe(shapes)


static func _bunk(shapes: DecorLook.Shapes) -> void:
	_legs(shapes, Vector2(1.34, 0.64), 1.35, 0.06, WOOD_DARK)
	for level: int in 2:
		var y: float = 0.28 + level * 0.66
		shapes.box(Vector3(0, y, 0), Vector3(1.3, 0.08, 0.6), WOOD)
		shapes.box(Vector3(0, y + 0.09, 0), Vector3(1.22, 0.1, 0.54), CREAM)
		shapes.box(Vector3(0.17, y + 0.12, 0), Vector3(0.88, 0.09, 0.57), [BLUE, PLUM][level])
		shapes.box(Vector3(-0.24, y + 0.13, 0), Vector3(0.1, 0.09, 0.57), PAPER)
		shapes.box(Vector3(-0.46, y + 0.17, 0), Vector3(0.24, 0.08, 0.38), PAPER)
	for x: float in [-0.64, 0.64]:
		shapes.box(Vector3(x, 1.24, 0), Vector3(0.04, 0.08, 0.56), WOOD)
	for x: float in [0.28, 0.52]:
		shapes.box(Vector3(x, 0.55, 0.32), Vector3(0.03, 1.1, 0.03), WOOD_PALE)
	for rung: int in 4:
		shapes.box(Vector3(0.4, 0.2 + rung * 0.24, 0.32), Vector3(0.24, 0.03, 0.03), WOOD_PALE)


static func _table(shapes: DecorLook.Shapes) -> void:
	_legs(shapes, Vector2(1.22, 0.54), 0.7, 0.07, WOOD_DARK)
	shapes.box(Vector3(0, 0.73, 0), Vector3(1.34, 0.06, 0.64), WOOD)
	for plank: int in 3:
		shapes.box(Vector3(0, 0.762, -0.105 + plank * 0.21 - 0.105), Vector3(1.34, 0.004, 0.008), WOOD_DARK)
	shapes.box(Vector3(0, 0.765, 0), Vector3(0.36, 0.01, 0.645), CREAM)
	shapes.rod(Vector3(0, 0.79, 0), 0.13, 0.05, BLUE)
	shapes.rod(Vector3(0, 0.812, 0), 0.115, 0.012, BLUE_PALE)
	for fruit: Vector3 in [Vector3(-0.045, 0.83, 0.02), Vector3(0.05, 0.83, 0.03), Vector3(0.0, 0.83, -0.05)]:
		shapes.ball(fruit, Vector3.ONE * 0.075, OCHRE)
	shapes.rod(Vector3(0.46, 0.8, 0.12), 0.04, 0.08, PLUM)


static func _chair(shapes: DecorLook.Shapes) -> void:
	_legs(shapes, Vector2(0.44, 0.44), 0.42, 0.05, WOOD_DARK)
	shapes.box(Vector3(0, 0.44, 0), Vector3(0.48, 0.05, 0.48), WOOD)
	shapes.box(Vector3(0, 0.48, 0.02), Vector3(0.4, 0.05, 0.38), BLUE)
	for x: float in [-0.2, 0.2]:
		shapes.box(Vector3(x, 0.7, -0.21), Vector3(0.05, 0.56, 0.05), WOOD_DARK)
	for slat: int in 3:
		shapes.box(Vector3(0, 0.62 + slat * 0.14, -0.21), Vector3(0.38, 0.08, 0.03), WOOD)


static func _shelf(shapes: DecorLook.Shapes) -> void:
	for x: float in [-0.64, 0.0, 0.64]:
		shapes.box(Vector3(x, 0.45, 0), Vector3(0.05, 0.9, 0.4), WOOD_DARK)
	for y: float in [0.06, 0.48, 0.9]:
		shapes.box(Vector3(0, y, 0), Vector3(1.34, 0.05, 0.42), WOOD_PALE)
	# Baskets below, a few things above, and room for more.
	for x: float in [-0.32, 0.32]:
		shapes.box(Vector3(x, 0.22, 0.03), Vector3(0.46, 0.26, 0.32), OCHRE)
		shapes.box(Vector3(x, 0.33, 0.03), Vector3(0.5, 0.05, 0.35), WOOD)
	shapes.rod(Vector3(-0.46, 0.6, 0.04), 0.07, 0.2, PLUM)
	shapes.rod(Vector3(-0.26, 0.57, 0.04), 0.07, 0.14, CREAM)
	_books(shapes, 0.14, 0.4, 0.505, 0.03, 2)
	shapes.box(Vector3(-0.38, 0.99, 0.0), Vector3(0.3, 0.13, 0.24), BLUE_PALE)
	shapes.rod(Vector3(0.38, 0.97, 0.0), 0.08, 0.1, CLAY)
	shapes.ball(Vector3(0.38, 1.08, 0.0), Vector3(0.22, 0.16, 0.22), LEAF)


## Beside the bed: a round table with a shade on it.
static func _lamp(shapes: DecorLook.Shapes) -> void:
	shapes.rod(Vector3(0, 0.02, 0), 0.15, 0.04, WOOD_DARK)
	shapes.rod(Vector3(0, 0.24, 0), 0.03, 0.44, WOOD_DARK)
	shapes.rod(Vector3(0, 0.48, 0), 0.27, 0.04, WOOD)
	shapes.ball(Vector3(0, 0.59, 0), Vector3(0.18, 0.2, 0.18), BLUE)
	shapes.rod(Vector3(0, 0.71, 0), 0.015, 0.08, BRASS)
	shapes.lit().rod(Vector3(0, 0.84, 0), 0.18, 0.22, LAMP)
	for y: float in [0.73, 0.95]:
		shapes.rod(Vector3(0, y, 0), 0.186, 0.02, BRASS)


static func _rug(shapes: DecorLook.Shapes) -> void:
	for ring: Array in [[1.3, PLUM], [1.16, CREAM], [1.08, PLUM], [0.8, OCHRE], [0.72, BLUE]]:
		shapes.box(Vector3(0, 0.004 + (1.3 - float(ring[0])) * 0.012, 0), Vector3(ring[0], 0.016, ring[0]), ring[1])
	for turn: int in 4:
		var side := Basis(Vector3.UP, turn * PI * 0.5)
		shapes.box(side * Vector3(0, 0.013, 0.47), Vector3(0.13, 0.016, 0.13), CREAM, side * Basis(Vector3.UP, PI * 0.25))
	shapes.box(Vector3(0, 0.014, 0), Vector3(0.36, 0.016, 0.36), CREAM, Basis(Vector3.UP, PI * 0.25))
	shapes.box(Vector3(0, 0.017, 0), Vector3(0.22, 0.016, 0.22), PLUM, Basis(Vector3.UP, PI * 0.25))
	for thread: int in 14:
		for x: float in [-0.665, 0.665]:
			shapes.box(Vector3(x, 0.004, -0.6 + thread * 0.0923), Vector3(0.05, 0.008, 0.03), CREAM)


static func _desk(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, 0.73, 0), Vector3(1.34, 0.05, 0.62), WOOD_PALE)
	shapes.box(Vector3(0.43, 0.37, 0), Vector3(0.42, 0.68, 0.54), WOOD)
	for drawer: int in 3:
		shapes.box(Vector3(0.43, 0.15 + drawer * 0.22, 0.275), Vector3(0.36, 0.19, 0.02), WOOD_PALE)
		shapes.box(Vector3(0.43, 0.15 + drawer * 0.22, 0.292), Vector3(0.12, 0.02, 0.02), BRASS)
	for z: float in [-0.25, 0.25]:
		shapes.box(Vector3(-0.61, 0.355, z), Vector3(0.06, 0.71, 0.06), WOOD_DARK)
	shapes.box(Vector3(-0.2, 0.55, -0.27), Vector3(0.86, 0.3, 0.03), WOOD)
	# A blotter with a letter, a lamp that is off, a mug of pens.
	shapes.box(Vector3(-0.18, 0.758, 0.08), Vector3(0.56, 0.008, 0.36), BLUE)
	shapes.box(Vector3(-0.2, 0.764, 0.08), Vector3(0.21, 0.006, 0.28), PAPER, Basis(Vector3.UP, 0.15))
	for line: int in 4:
		shapes.box(Vector3(-0.2, 0.768, 0.0 + line * 0.045), Vector3(0.14, 0.003, 0.01), INK, Basis(Vector3.UP, 0.15))
	shapes.rod(Vector3(0.3, 0.81, -0.17), 0.045, 0.11, PLUM)
	for pen: int in 3:
		shapes.rod(Vector3(0.28 + pen * 0.02, 0.88, -0.17), 0.007, 0.14, [BRASS, INK, BLUE_PALE][pen])
	shapes.box(Vector3(0.52, 0.78, -0.08), Vector3(0.2, 0.05, 0.28), MARS_DARK)
	shapes.box(Vector3(0.51, 0.825, -0.08), Vector3(0.18, 0.04, 0.25), CREAM, Basis(Vector3.UP, 0.2))


static func _stool(shapes: DecorLook.Shapes) -> void:
	for leg: int in 3:
		var around: float = leg * TAU / 3.0 + PI / 6.0
		_bar(shapes, Vector3(cos(around) * 0.21, 0.0, sin(around) * 0.21), Vector3(cos(around) * 0.12, 0.45, sin(around) * 0.12), 0.025, WOOD_DARK)
	shapes.rod(Vector3(0, 0.2, 0), 0.165, 0.02, BRASS)
	shapes.rod(Vector3(0, 0.2, 0), 0.15, 0.024, WOOD_DARK)
	shapes.rod(Vector3(0, 0.47, 0), 0.2, 0.06, WOOD_PALE)
	shapes.rod(Vector3(0, 0.485, 0), 0.13, 0.035, WOOD)


static func _plant(shapes: DecorLook.Shapes) -> void:
	_pot(shapes, 0.2, 0.32, CLAY, MARS_DARK)
	for leaf: int in 9:
		var around: float = leaf * 2.4
		var out := Vector3(cos(around), 0.0, sin(around)) * (0.09 + 0.012 * leaf)
		var up: float = 0.8 - leaf * 0.045
		_bar(shapes, Vector3(0, 0.3, 0), out + Vector3(0, up - 0.04, 0), 0.01, LEAF)
		shapes.ball(out + Vector3(0, up, 0), Vector3(0.21, 0.15, 0.21), LEAF if leaf % 2 == 0 else LEAF_PALE)


## Hills under two moons.
static func _print(shapes: DecorLook.Shapes) -> void:
	_frame(shapes, Vector2(0.58, 0.72), WOOD_DARK, PAPER)
	shapes.box(Vector3(0, 0, 0.052), Vector3(0.4, 0.54, 0.012), Color("#E3C7A2"))
	shapes.box(Vector3(0, -0.19, 0.056), Vector3(0.4, 0.16, 0.012), MARS_DARK)
	shapes.box(Vector3(-0.07, -0.1, 0.055), Vector3(0.17, 0.17, 0.01), MARS, Basis(Vector3.BACK, PI * 0.25))
	shapes.box(Vector3(0.09, -0.12, 0.054), Vector3(0.14, 0.14, 0.01), CLAY.lightened(0.15), Basis(Vector3.BACK, PI * 0.25))
	shapes.rod(Vector3(0.09, 0.15, 0.058), 0.05, 0.012, PAPER, FACING)
	shapes.rod(Vector3(-0.08, 0.2, 0.058), 0.025, 0.012, PAPER, FACING)


static func _curtain(shapes: DecorLook.Shapes) -> void:
	shapes.rod(Vector3(0, 0.74, 0.08), 0.022, 1.36, BRASS, ALONG)
	for x: float in [-0.67, 0.67]:
		shapes.ball(Vector3(x, 0.74, 0.08), Vector3(0.06, 0.09, 0.09), BRASS)
	for fold: int in 16:
		var x: float = -0.6 + fold * 0.08
		shapes.rod(Vector3(x, -0.04, 0.07 + 0.02 * float(fold % 2)), 0.05, 1.48, BLUE if fold % 2 == 0 else BLUE_PALE)
		if fold % 2 == 0:
			shapes.rod(Vector3(x, 0.74, 0.08), 0.036, 0.02, BRASS, ALONG)
	shapes.box(Vector3(0, -0.72, 0.09), Vector3(1.3, 0.05, 0.1), CREAM)


static func _floor_lamp(shapes: DecorLook.Shapes) -> void:
	shapes.rod(Vector3(0, 0.025, 0), 0.19, 0.05, WOOD_DARK)
	shapes.rod(Vector3(0, 0.66, 0), 0.02, 1.26, BRASS)
	shapes.ball(Vector3(0, 0.62, 0), Vector3.ONE * 0.07, BRASS)
	for ring: int in 5:
		shapes.lit().rod(Vector3(0, 1.3 + ring * 0.06, 0), 0.3 - ring * 0.035, 0.062, LAMP)
	shapes.rod(Vector3(0, 1.268, 0), 0.31, 0.02, BRASS)
	shapes.rod(Vector3(0, 1.585, 0), 0.05, 0.05, BRASS)


static func _bookshelf(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, 0.85, -0.17), Vector3(1.3, 1.7, 0.03), WOOD_DARK)
	for x: float in [-0.64, 0.64]:
		shapes.box(Vector3(x, 0.85, 0), Vector3(0.05, 1.7, 0.38), WOOD)
	for shelf: int in 5:
		shapes.box(Vector3(0, 0.05 + shelf * 0.4, 0), Vector3(1.3, 0.04, 0.38), WOOD)
	shapes.box(Vector3(0, 1.7, 0), Vector3(1.36, 0.05, 0.42), WOOD)
	for shelf: int in 4:
		var y: float = 0.07 + shelf * 0.4
		_books(shapes, -0.6, 0.6 if shelf % 2 == 0 else 0.26, y, 0.05, shelf * 3)
		if shelf % 2 == 1:
			for lying: int in 3:
				shapes.box(Vector3(0.44, y + 0.025 + lying * 0.045, 0.05), Vector3(0.26 - lying * 0.02, 0.04, 0.2), BOOKS[(shelf + lying * 3) % BOOKS.size()])


static func _armchair(shapes: DecorLook.Shapes) -> void:
	_legs(shapes, Vector2(0.56, 0.56), 0.12, 0.06, WOOD_DARK)
	shapes.box(Vector3(0, 0.24, 0), Vector3(0.6, 0.24, 0.6), PLUM)
	shapes.box(Vector3(0, 0.4, 0.06), Vector3(0.38, 0.12, 0.48), PLUM_PALE)
	for x: float in [-0.25, 0.25]:
		shapes.box(Vector3(x, 0.4, 0.02), Vector3(0.13, 0.32, 0.56), PLUM)
		shapes.rod(Vector3(x, 0.56, 0.02), 0.075, 0.56, PLUM, FACING)
	shapes.box(Vector3(0, 0.58, -0.24), Vector3(0.6, 0.62, 0.14), PLUM, Basis(Vector3.RIGHT, -0.1))
	shapes.rod(Vector3(0, 0.86, -0.27), 0.075, 0.6, PLUM, ALONG)
	shapes.box(Vector3(0.02, 0.56, -0.09), Vector3(0.28, 0.26, 0.09), CREAM, Basis(Vector3.RIGHT, -0.3))


static func _wardrobe(shapes: DecorLook.Shapes) -> void:
	_legs(shapes, Vector2(1.26, 0.52), 0.1, 0.09, WOOD_DARK)
	shapes.box(Vector3(0, 0.97, 0), Vector3(1.28, 1.74, 0.54), WOOD)
	for side: float in [-1.0, 1.0]:
		shapes.box(Vector3(side * 0.31, 1.07, 0.275), Vector3(0.58, 1.44, 0.03), WOOD_PALE)
		for panel: float in [0.72, 1.42]:
			shapes.box(Vector3(side * 0.31, panel, 0.292), Vector3(0.42, 0.56, 0.015), WOOD)
		shapes.ball(Vector3(side * 0.06, 1.05, 0.31), Vector3.ONE * 0.05, BRASS)
	shapes.box(Vector3(0, 0.22, 0.28), Vector3(1.2, 0.2, 0.03), WOOD_PALE)
	for x: float in [-0.3, 0.3]:
		shapes.ball(Vector3(x, 0.22, 0.305), Vector3.ONE * 0.045, BRASS)
	shapes.box(Vector3(0, 1.88, 0), Vector3(1.38, 0.09, 0.62), WOOD_DARK)
	shapes.box(Vector3(0, 1.935, 0), Vector3(1.24, 0.03, 0.5), WOOD)


## Long fronds that rise, bend and hang.
static func _fern(shapes: DecorLook.Shapes) -> void:
	_legs(shapes, Vector2(0.38, 0.38), 0.4, 0.04, WOOD_DARK)
	shapes.rod(Vector3(0, 0.52, 0), 0.16, 0.28, BLUE)
	shapes.rod(Vector3(0, 0.64, 0), 0.18, 0.06, BLUE_PALE)
	for frond: int in 20:
		var around: float = frond * 2.4
		var out := Vector3(cos(around), 0, sin(around))
		var reach: float = 0.09 + 0.009 * frond
		var top: float = 1.5 - frond * 0.035
		var color: Color = LEAF if frond % 3 != 0 else LEAF_PALE
		var points: Array[Vector3] = [Vector3(0, 0.64, 0), out * reach * 0.5 + Vector3(0, top - 0.12, 0), out * reach + Vector3(0, top, 0),
			out * (reach + 0.05) + Vector3(0, top - 0.09, 0), out * (reach + 0.07) + Vector3(0, top - 0.24, 0)]
		for part: int in 4:
			_blade(shapes, points[part], points[part + 1], [0.025, 0.06, 0.09, 0.05][part], color)


static func _wall_lamp(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, -0.05, 0.015), Vector3(0.17, 0.4, 0.03), BRASS)
	shapes.rod(Vector3(0, -0.18, 0.1), 0.02, 0.18, BRASS, FACING)
	shapes.rod(Vector3(0, -0.15, 0.19), 0.09, 0.05, BRASS)
	_crystal(shapes.lit(), Vector3(0, -0.14, 0.19), 0.42, 0.11, LAMP)
	for side: float in [-1.0, 1.0]:
		_crystal(shapes.lit(), Vector3(side * 0.07, -0.14, 0.2), 0.24, 0.06, LAMP, Vector3(side * 0.35, 0, 0))
	shapes.ball(Vector3(0, -0.24, 0.19), Vector3(0.07, 0.1, 0.07), BRASS)


## The fish as long as it was, and its length on the brass below. Without one, a bare board.
static func _trophy(root: Node3D, shapes: DecorLook.Shapes, extra: Dictionary, wide: bool) -> void:
	var board := Vector2(1.3, 0.62) if wide else Vector2(0.6, 0.62)
	if wide:
		shapes.box(Vector3(0, 0.02, 0.02), Vector3(board.x - 0.2, board.y, 0.04), WOOD_DARK)
		for x: float in [-1.0, 1.0]:
			shapes.ball(Vector3(x * (board.x * 0.5 - 0.13), 0.02, 0.02), Vector3(0.26, board.y, 0.04), WOOD_DARK)
	else:
		shapes.box(Vector3(0, 0.02, 0.02), Vector3(board.x, board.y, 0.04), WOOD_DARK)
	shapes.box(Vector3(0, 0.05, 0.035), Vector3(board.x - (0.24 if wide else 0.08), board.y - 0.16, 0.03), WOOD)
	shapes.box(Vector3(0, -0.25, 0.05), Vector3(0.36, 0.12, 0.03), BRASS)
	if not extra.has("species"):
		return
	var long: float = clampf(float(extra.get("length_cm", 0.0)) * 0.01, LEAST_FISH_M, board.x - 0.1)
	_fish(shapes, Vector3(0, 0.07, 0.1), long, str(extra["species"]))
	for star: int in int(extra.get("stars", 0)):
		shapes.box(Vector3((star - (int(extra["stars"]) - 1) * 0.5) * 0.09, 0.285, 0.05), Vector3(0.04, 0.04, 0.02), BRASS, Basis(Vector3.BACK, PI * 0.25))
	var tag := Label3D.new()
	tag.name = "Length"
	tag.text = "%s cm" % SP811.number(float(extra.get("length_cm", 0.0)), 1)
	tag.font_size = 48
	tag.pixel_size = 0.0016
	tag.modulate = INK
	tag.outline_size = 0
	tag.position = Vector3(0, -0.25, 0.068)
	root.add_child(tag)


## A fish `long` metres from nose to tail: a plain one, a long thin one, or one with a shell.
static func _fish(shapes: DecorLook.Shapes, at: Vector3, long: float, species: String) -> void:
	var color: Color = FISH[maxi(0, Fishing.all_species_ids().find(StringName(species))) % FISH.size()]
	var belly: Color = color.lightened(0.35)
	if ["shrimp", "crayfish", "crab", "copepod", "amphipod"].any(func(word: String) -> bool: return word in species):
		var tall: float = minf(long * 0.4, 0.26)
		for part: int in 5:
			shapes.ball(at + Vector3(long * (0.1 - part * 0.12), 0, 0), Vector3(long * 0.2, tall * (1.0 - part * 0.14), 0.09), color if part % 2 == 0 else belly)
		for side: float in [-1.0, 1.0]:
			_bar(shapes, at + Vector3(long * 0.14, side * tall * 0.3, 0), at + Vector3(long * 0.34, side * tall * 0.75, 0), 0.012, color)
			shapes.ball(at + Vector3(long * 0.4, side * tall * 0.7, 0), Vector3(long * 0.2, tall * 0.4, 0.05), color)
		shapes.box(at + Vector3(-long * 0.46, 0, 0), Vector3(long * 0.08, tall * 0.7, 0.03), belly)
		return
	if ["eel", "lamprey", "loach", "gar", "pike", "leviathan", "burbot"].any(func(word: String) -> bool: return word in species):
		for part: int in 9:
			shapes.ball(at + Vector3(long * (0.42 - part * 0.103), sin(part * 1.1) * 0.035, 0), Vector3(long * 0.17, 0.13 - part * 0.009, 0.1 - part * 0.006), color if part % 2 == 0 else color.darkened(0.12))
		shapes.ball(at + Vector3(long * 0.45, 0.025, 0.045), Vector3.ONE * 0.026, INK)
		shapes.box(at + Vector3(0, 0.07, -0.01), Vector3(long * 0.6, 0.05, 0.012), belly)
		return
	var tall: float = minf(long * 0.36, 0.34)
	shapes.ball(at + Vector3(long * 0.08, 0, 0), Vector3(long * 0.8, tall, 0.12), color)
	shapes.ball(at + Vector3(long * 0.08, -tall * 0.14, 0.008), Vector3(long * 0.7, tall * 0.62, 0.12), belly)
	for side: float in [-1.0, 1.0]:
		shapes.box(at + Vector3(-long * 0.39, side * tall * 0.2, 0), Vector3(long * 0.24, tall * 0.26, 0.025), color, Basis(Vector3.BACK, -side * 0.6))
	shapes.box(at + Vector3(long * 0.02, tall * 0.48, 0), Vector3(long * 0.34, tall * 0.26, 0.02), color.darkened(0.15), Basis(Vector3.BACK, 0.12))
	shapes.box(at + Vector3(long * 0.12, -tall * 0.08, 0.062), Vector3(long * 0.16, tall * 0.14, 0.02), color.darkened(0.15), Basis(Vector3.BACK, 0.4))
	shapes.ball(at + Vector3(long * 0.36, tall * 0.1, 0.045), Vector3.ONE * maxf(0.022, long * 0.05), INK)


static func _dish_stand(shapes: DecorLook.Shapes, extra: Dictionary) -> void:
	shapes.rod(Vector3(0, 0.03, 0), 0.22, 0.06, WOOD_DARK)
	shapes.rod(Vector3(0, 0.38, 0), 0.05, 0.68, WOOD)
	shapes.ball(Vector3(0, 0.36, 0), Vector3(0.15, 0.12, 0.15), WOOD)
	shapes.rod(Vector3(0, 0.73, 0), 0.31, 0.05, WOOD_PALE)
	shapes.rod(Vector3(0, 0.758, 0), 0.27, 0.01, CREAM)
	_dish(shapes, Vector3(0, 0.765, 0), str(extra.get("dish", "")))


static func _dish_cabinet(shapes: DecorLook.Shapes, extra: Dictionary) -> void:
	shapes.box(Vector3(0, 0.35, 0), Vector3(1.3, 0.7, 0.56), WOOD)
	for side: float in [-1.0, 1.0]:
		shapes.box(Vector3(side * 0.31, 0.37, 0.285), Vector3(0.56, 0.54, 0.02), WOOD_PALE)
		shapes.ball(Vector3(side * 0.08, 0.42, 0.305), Vector3.ONE * 0.04, BRASS)
	shapes.box(Vector3(0, 0.72, 0), Vector3(1.36, 0.05, 0.62), WOOD_DARK)
	# The plates stand behind, so the dish has the counter to itself.
	shapes.box(Vector3(0, 1.2, -0.27), Vector3(1.3, 0.94, 0.03), WOOD_PALE)
	for x: float in [-0.64, 0.64]:
		shapes.box(Vector3(x, 1.2, -0.2), Vector3(0.04, 0.94, 0.18), WOOD_DARK)
	shapes.box(Vector3(0, 1.24, -0.2), Vector3(1.26, 0.03, 0.18), WOOD_DARK)
	shapes.box(Vector3(0, 1.67, -0.18), Vector3(1.36, 0.06, 0.24), WOOD_DARK)
	for plate: int in 4:
		var at := Vector3(-0.45 + plate * 0.3, 1.41, -0.2)
		shapes.rod(at, 0.13, 0.02, BLUE_PALE if plate % 2 == 0 else CREAM, FACING)
		shapes.rod(at + Vector3(0, 0, 0.008), 0.08, 0.02, PAPER, FACING)
	for cup: int in 5:
		shapes.rod(Vector3(-0.44 + cup * 0.22, 1.12, -0.17), 0.045, 0.09, [PLUM, CREAM, BLUE][cup % 3])
		shapes.rod(Vector3(-0.44 + cup * 0.22, 1.21, -0.17), 0.006, 0.09, BRASS)
	_dish(shapes, Vector3(0, 0.748, 0.1), str(extra.get("dish", "")))


## A plate, and on it something of the kind the recipe makes. Without a dish, the plate alone.
static func _dish(shapes: DecorLook.Shapes, at: Vector3, dish_id: String) -> void:
	shapes.rod(at + Vector3(0, 0.008, 0), 0.2, 0.016, PAPER)
	shapes.rod(at + Vector3(0, 0.014, 0), 0.15, 0.012, BLUE_PALE)
	if dish_id == "":
		return
	var tier: String = str(Cooking.recipe(dish_id).get("tier", "basic"))
	match tier:
		"bake", "sweet", "delicacy", "grand", "crew":
			var layers: int = 2 if tier in ["grand", "crew"] else 1
			for layer: int in layers:
				var y: float = 0.05 + layer * 0.07
				shapes.rod(at + Vector3(0, y, 0), 0.14 - layer * 0.04, 0.07, WOOD_PALE)
				shapes.rod(at + Vector3(0, y + 0.038, 0), 0.125 - layer * 0.04, 0.014, CREAM if tier != "bake" else PLUM)
			for berry: int in 6:
				var around: float = berry * TAU / 6.0
				shapes.ball(at + Vector3(cos(around) * 0.07, 0.1 + (layers - 1) * 0.07, sin(around) * 0.07), Vector3.ONE * 0.035, PLUM if tier != "bake" else CREAM)
		"fish":
			for part: Array in [[0.02, 0.2], [-0.02, 0.17]]:
				shapes.ball(at + Vector3(part[0], 0.04, 0.0), Vector3(part[1], 0.045, 0.1), OCHRE)
			shapes.box(at + Vector3(-0.12, 0.04, 0), Vector3(0.06, 0.02, 0.09), OCHRE)
			shapes.ball(at + Vector3(0.05, 0.03, 0.09), Vector3(0.07, 0.04, 0.05), LEAF_PALE)
		"aqua", "pickle", "expedition", "ration":
			for leaf: int in 9:
				var around: float = leaf * 2.4
				shapes.ball(at + Vector3(cos(around), 0, sin(around)) * 0.028 * sqrt(leaf + 0.5) * 1.4 + Vector3(0, 0.045, 0), Vector3(0.075, 0.05, 0.075), [LEAF, LEAF_PALE, CREAM][leaf % 3])
		"roast", "rare", "feast", "mastery":
			var many: int = 12 if tier in ["feast", "mastery"] else 7
			for bit: int in many:
				var around: float = bit * 2.4
				var out: float = 0.03 * sqrt(bit + 0.3)
				shapes.ball(at + Vector3(cos(around) * out, 0.095 - out * 0.5, sin(around) * out), Vector3.ONE * 0.075, [WOOD_PALE, MARS_DARK, LEAF_PALE][bit % 3])
		_:
			var broth: Color = { "soup": OCHRE, "stew": MARS_DARK, "curry": Color("#B9893B") }.get(tier, CREAM)
			shapes.rod(at + Vector3(0, 0.05, 0), 0.13, 0.08, BLUE)
			shapes.rod(at + Vector3(0, 0.088, 0), 0.118, 0.012, broth)
			for bit: int in 5:
				var around: float = bit * 2.4
				shapes.ball(at + Vector3(cos(around) * 0.06, 0.093, sin(around) * 0.06), Vector3(0.035, 0.02, 0.035), broth.lightened(0.35) if bit % 2 == 0 else LEAF_PALE)


## A basket with a cushion, open toward you.
static func _pet_bed(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, 0.05, 0), Vector3(1.16, 0.1, 0.56), WOOD_DARK)
	shapes.box(Vector3(0, 0.12, 0.02), Vector3(1.0, 0.1, 0.46), BLUE_PALE)
	shapes.ball(Vector3(0, 0.17, 0.02), Vector3(0.8, 0.06, 0.34), ICE)
	for roll: int in 3:
		shapes.rod(Vector3(0, 0.11 + roll * 0.08, -0.27), 0.045, 1.16, OCHRE if roll % 2 == 0 else WOOD_PALE, ALONG)
		for x: float in [-0.56, 0.56]:
			shapes.rod(Vector3(x, 0.11 + roll * 0.08, 0), 0.045, 0.56, OCHRE if roll % 2 == 0 else WOOD_PALE, FACING)
	for x: float in [-0.42, 0.42]:
		shapes.rod(Vector3(x, 0.11, 0.27), 0.045, 0.28, OCHRE, ALONG)
	shapes.box(Vector3(0.3, 0.2, -0.06), Vector3(0.26, 0.07, 0.2), PLUM_PALE, Basis(Vector3.UP, 0.4))


## A round nest of silk on brass feet, with a high back.
static func _pet_bed_deluxe(shapes: DecorLook.Shapes) -> void:
	for foot: int in 6:
		var around: float = foot * TAU / 6.0
		shapes.ball(Vector3(cos(around) * 0.5, 0.05, sin(around) * 0.5), Vector3.ONE * 0.1, BRASS)
	shapes.rod(Vector3(0, 0.13, 0), 0.62, 0.1, WOOD_DARK)
	shapes.rod(Vector3(0, 0.2, 0), 0.5, 0.08, ROSE)
	shapes.ball(Vector3(0, 0.24, 0), Vector3(0.9, 0.14, 0.9), SILK)
	for tuft: int in 18:
		var around: float = tuft * TAU / 18.0
		var back: float = maxf(0.0, -sin(around))
		shapes.ball(Vector3(cos(around) * 0.55, 0.26 + back * 0.17, sin(around) * 0.55), Vector3(0.22, 0.2 + back * 0.18, 0.22), PLUM_PALE if tuft % 2 == 0 else ROSE)
	shapes.box(Vector3(0, 0.317, 0), Vector3(0.13, 0.02, 0.13), ROSE, Basis(Vector3.UP, PI * 0.25))
