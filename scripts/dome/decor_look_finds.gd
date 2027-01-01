class_name DecorLookFinds
extends DecorParts
## What the decor looks like that is made at the fab bench, found, or given for a quest. The same
## rules as in DecorLookFurniture hold.

## Height of each piece in metres, for the ghost.
const HEIGHTS: Dictionary = {
	"decor_basalt_bookend": 0.75, "decor_crystal_lantern": 0.86, "decor_silk_wall_hanging": 1.17,
	"decor_frosted_vase": 1.05, "decor_braided_floor_mat": 0.03, "decor_prism_sculpture": 1.38,
	"decor_ice_mosaic": 0.8, "decor_silk_room_divider": 1.6, "decor_crystal_chandelier": 2.55,
	"decor_bunk_lamp": 0.62, "decor_crew_photo": 0.56, "decor_seed_tray": 0.5, "decor_mission_plaque": 0.62,
	"decor_basalt_vase": 0.66, "decor_crate_lamp": 0.86, "decor_gauge_block_set": 0.86, "decor_old_plaque": 0.5,
	"decor_old_standard": 1.16, "decor_silk_spool": 0.8, "decor_silk_throw": 0.06, "decor_steam_gauge_art": 0.87,
	"decor_lifeguard_chair": 1.65, "decor_rope_swing": 1.72, "decor_fridge_door": 1.18,
	"decor_vent_lamp": 0.5, "decor_quest_banner": 1.23, "decor_quest_case": 1.0, "decor_quest_clock": 0.6,
	"decor_plant_cactus": 0.95, "decor_plant_vine": 1.06, "decor_stone_hearth": 1.09, "decor_crystal_arch": 2.03,
	"decor_silk_canopy": 1.95, "decor_master_mosaic": 1.2,
}


static func build(piece_id: String, root: Node3D, shapes: DecorLook.Shapes, _extra: Dictionary) -> void:
	match piece_id:
		"decor_basalt_bookend":
			_bookend(shapes)
		"decor_crystal_lantern":
			_lantern(shapes)
		"decor_silk_wall_hanging":
			_wall_hanging(shapes)
		"decor_frosted_vase":
			_frosted_vase(shapes)
		"decor_braided_floor_mat":
			_braided_mat(shapes)
		"decor_prism_sculpture":
			_prisms(shapes)
		"decor_ice_mosaic":
			_ice_mosaic(shapes)
		"decor_silk_room_divider":
			_divider(shapes)
		"decor_crystal_chandelier":
			_chandelier(shapes)
		"decor_bunk_lamp":
			_bunk_lamp(shapes)
		"decor_crew_photo":
			_crew_photo(shapes)
		"decor_seed_tray":
			_seed_tray(shapes)
		"decor_mission_plaque":
			_mission_plaque(shapes)
		"decor_basalt_vase":
			_basalt_vase(shapes)
		"decor_crate_lamp":
			_crate_lamp(shapes)
		"decor_gauge_block_set":
			_gauge_blocks(shapes)
		"decor_old_plaque":
			_pump_plaque(shapes)
		"decor_old_standard":
			_old_standard(shapes)
		"decor_silk_spool":
			_spool(shapes)
		"decor_silk_throw":
			_throw(shapes)
		"decor_steam_gauge_art":
			_steam_gauges(shapes)
		"decor_vent_lamp":
			_vent_lamp(shapes)
		"decor_lifeguard_chair":
			_lifeguard_chair(shapes)
		"decor_rope_swing":
			_rope_swing(shapes)
		"decor_quest_banner":
			_banner(shapes)
		"decor_quest_case":
			_keepsakes(shapes)
		"decor_fridge_door":
			_fridge(shapes)
		"decor_quest_clock":
			_wall_clock(root, shapes)
		"decor_plant_cactus":
			_cactus(shapes)
		"decor_plant_vine":
			_vine(shapes)
		"decor_stone_hearth":
			_hearth(shapes)
		"decor_crystal_arch":
			_arch(shapes)
		"decor_silk_canopy":
			_canopy(shapes)
		"decor_master_mosaic":
			_master_mosaic(shapes)


static func _fridge(shapes: DecorLook.Shapes) -> void:
	var mint := Color("#b1edc8")
	var cream := Color("#fff7d4")
	shapes.box(Vector3(0, 0, 0.09), Vector3(0.5, 1, 0.18), mint)
	for side: int in [-1, 1]:
		shapes.rod(Vector3(0.25 * side, 0, 0.09), 0.09, 1, mint)
		shapes.rod(Vector3(0, 0.5 * side, 0.09), 0.09, 0.5, mint, Basis(Vector3.BACK, PI / 2))
		for end: int in [-1, 1]:
			shapes.ball(Vector3(0.25 * side, 0.5 * end, 0.09), Vector3.ONE * 0.18, mint)
	shapes.ball(Vector3(-0.24, 0.06, 0.2), Vector3(0.1, 0.45, 0.13), cream)
	for i: int in 3:
		var at := Vector3(-0.07 + i * 0.12, [0.23, -0.18, 0.12][i], 0.19)
		shapes.box(at, Vector3(0.19, 0.29, 0.03), cream, Basis(Vector3.BACK, 0.25 - i * 0.28))
		shapes.ball(at + Vector3(0, 0.1, 0.04), Vector3(0.11, 0.11, 0.08), [Color("#c24576"), Color("#4183be"), Color("#ffdc62")][i])


static func _bookend(shapes: DecorLook.Shapes) -> void:
	_plinth(shapes, 0.44)
	for side: float in [-1.0, 1.0]:
		shapes.box(Vector3(side * 0.16, 0.46, 0), Vector3(0.16, 0.04, 0.26), BASALT)
		shapes.box(Vector3(side * 0.205, 0.59, 0), Vector3(0.09, 0.28, 0.26), BASALT)
		shapes.box(Vector3(side * 0.235, 0.56, 0.0), Vector3(0.06, 0.2, 0.2), BASALT_PALE, Basis(Vector3.RIGHT, PI * 0.25))
	_books(shapes, -0.155, 0.165, 0.48, 0.0, 4)


static func _lantern(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, 0.03, 0), Vector3(0.42, 0.06, 0.42), BASALT)
	shapes.box(Vector3(0, 0.08, 0), Vector3(0.34, 0.05, 0.34), BRASS)
	_legs(shapes, Vector2(0.34, 0.34), 0.62, 0.03, BRASS, 0.1)
	_crystal(shapes.lit(), Vector3(0, 0.1, 0), 0.48, 0.13, LAMP)
	for around: int in 4:
		var out := Basis(Vector3.UP, around * PI * 0.5) * Vector3(0.09, 0, 0)
		_crystal(shapes.lit(), Vector3(0, 0.1, 0) + out, 0.26, 0.06, LAMP, out * 2.5)
	shapes.box(Vector3(0, 0.64, 0), Vector3(0.4, 0.04, 0.4), BRASS)
	shapes.box(Vector3(0, 0.69, 0), Vector3(0.24, 0.07, 0.24), BASALT)
	for side: float in [-1.0, 1.0]:
		shapes.box(Vector3(side * 0.05, 0.77, 0), Vector3(0.02, 0.12, 0.02), BRASS)
	shapes.box(Vector3(0, 0.84, 0), Vector3(0.14, 0.03, 0.03), BRASS)


static func _wall_hanging(shapes: DecorLook.Shapes) -> void:
	shapes.rod(Vector3(0, 0.55, 0.05), 0.025, 1.34, WOOD_DARK, ALONG)
	shapes.box(Vector3(0, 0.05, 0.04), Vector3(1.16, 1.0, 0.03), SILK)
	for band: Array in [[0.44, 0.08, ROSE], [0.33, 0.03, OCHRE], [-0.3, 0.03, OCHRE], [-0.4, 0.08, ROSE]]:
		shapes.box(Vector3(0, band[0], 0.05), Vector3(1.16, band[1], 0.025), band[2])
	for diamond: int in 5:
		var x: float = -0.44 + diamond * 0.22
		shapes.box(Vector3(x, 0.02, 0.05), Vector3(0.2, 0.2, 0.02), PLUM_PALE if diamond % 2 == 0 else BLUE_PALE, Basis(Vector3.BACK, PI * 0.25))
		shapes.box(Vector3(x, 0.02, 0.058), Vector3(0.09, 0.09, 0.02), SILK, Basis(Vector3.BACK, PI * 0.25))
	for thread: int in 15:
		shapes.box(Vector3(-0.56 + thread * 0.08, -0.52, 0.04), Vector3(0.025, 0.16, 0.02), SILK_SHADE)


static func _frosted_vase(shapes: DecorLook.Shapes) -> void:
	shapes.rod(Vector3(0, 0.02, 0), 0.12, 0.04, ICE_DEEP)
	shapes.ball(Vector3(0, 0.24, 0), Vector3(0.38, 0.44, 0.38), ICE)
	shapes.rod(Vector3(0, 0.46, 0), 0.075, 0.16, ICE)
	shapes.rod(Vector3(0, 0.54, 0), 0.115, 0.03, PAPER)
	shapes.rod(Vector3(0, 0.25, 0), 0.193, 0.03, ICE_DEEP)
	shapes.rod(Vector3(0, 0.55, 0), 0.085, 0.02, ICE_DEEP)
	for stem: int in 5:
		var around: float = stem * 2.4
		var tip := Vector3(cos(around) * 0.13, 0.98 - stem * 0.05, sin(around) * 0.13)
		_bar(shapes, Vector3(0, 0.5, 0), tip, 0.008, LEAF_PALE)
		shapes.ball(tip, Vector3(0.1, 0.12, 0.1), VIOLET if stem % 2 == 0 else PAPER)


static func _braided_mat(shapes: DecorLook.Shapes) -> void:
	var braid: Array[Color] = [OCHRE, CREAM, MARS_DARK, CREAM, LEAF, OCHRE, CREAM, MARS_DARK]
	for ring: int in braid.size():
		shapes.rod(Vector3(0, 0.006 + ring * 0.0015, 0), 0.66 - ring * 0.08, 0.012, braid[ring])
	# The strands of the outer braid, so its edge is not a clean circle.
	for strand: int in 30:
		var around: float = strand * TAU / 30.0
		shapes.box(Vector3(cos(around) * 0.62, 0.013, sin(around) * 0.62), Vector3(0.012, 0.004, 0.1), WOOD_DARK, Basis(Vector3.UP, -around + 0.6))


static func _prisms(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, 0.1, 0), Vector3(0.5, 0.2, 0.5), BASALT)
	shapes.box(Vector3(0, 0.22, 0), Vector3(0.42, 0.05, 0.42), BASALT_PALE)
	_crystal(shapes, Vector3(0, 0.22, 0), 1.16, 0.17, ICE)
	for prism: Array in [[0.4, 0.78, VIOLET], [2.3, 0.62, ICE_DEEP], [3.9, 0.7, VIOLET], [5.3, 0.46, ICE]]:
		var out := Vector3(cos(prism[0]), 0, sin(prism[0]))
		_crystal(shapes, Vector3(0, 0.22, 0) + out * 0.1, prism[1], 0.1, prism[2], out * 0.22)


## A snow star in square tiles.
static func _ice_mosaic(shapes: DecorLook.Shapes) -> void:
	_frame(shapes, Vector2(1.34, 0.8), BASALT, STONE_DARK, 0.06)
	_tiles(shapes, [
		"dddbdddwdddbddd",
		"ddbdwddwddwdbdd",
		"dbdddwiwiwdddbd",
		"bdwwwwwiwwwwwdb",
		"dbdddwiwiwdddbd",
		"ddbdwddwddwdbdd",
		"dddbdddwdddbddd",
	], Vector2(0.0805, 0.0965), { "d": ICE_DEEP, "b": BLUE, "w": PAPER, "i": ICE })


static func _divider(shapes: DecorLook.Shapes) -> void:
	for panel: int in 3:
		var turn := Basis(Vector3.UP, [0.42, -0.42, 0.42][panel])
		var at := Vector3((panel - 1) * 0.62, 0, 0)
		for x: float in [-0.325, 0.325]:
			shapes.box(at + turn * Vector3(x, 0.8, 0), Vector3(0.04, 1.6, 0.04), WOOD_DARK, turn)
		for y: float in [0.12, 0.82, 1.56]:
			shapes.box(at + turn * Vector3(0, y, 0), Vector3(0.62, 0.04, 0.035), WOOD_DARK, turn)
		shapes.box(at + turn * Vector3(0, 0.84, 0), Vector3(0.6, 1.4, 0.015), SILK if panel != 1 else ROSE.lightened(0.3), turn)
		for leaf: int in 4:
			shapes.box(at + turn * Vector3(-0.1 + leaf * 0.07, 1.0 + leaf * 0.11, 0.012), Vector3(0.05, 0.13, 0.006), LEAF_PALE, turn * Basis(Vector3.BACK, -0.6 if leaf % 2 == 0 else 0.5))


## It hangs from the ceiling, and a round of light on the floor shows where nothing else can stand.
static func _chandelier(shapes: DecorLook.Shapes) -> void:
	for ring: int in 3:
		shapes.rod(Vector3(0, 0.003 + ring * 0.002, 0), 0.64 - ring * 0.13, 0.006, [Color("#9A7A55"), Color("#B08E65"), Color("#C6A47B")][ring])
	shapes.rod(Vector3(0, 2.3, 0), 0.015, 0.5, BRASS)
	shapes.rod(Vector3(0, 2.53, 0), 0.09, 0.04, BRASS)
	shapes.ball(Vector3(0, 2.02, 0), Vector3(0.16, 0.2, 0.16), BRASS)
	shapes.rod(Vector3(0, 1.86, 0), 0.3, 0.03, BRASS)
	shapes.rod(Vector3(0, 1.94, 0), 0.03, 0.2, BRASS)
	for arm: int in 8:
		var out := Vector3(cos(arm * TAU / 8.0), 0, sin(arm * TAU / 8.0))
		_bar(shapes, Vector3(0, 1.98, 0), out * 0.52 + Vector3(0, 1.9, 0), 0.014, BRASS)
		shapes.rod(out * 0.52 + Vector3(0, 1.9, 0), 0.055, 0.03, BRASS)
		_crystal(shapes.lit(), out * 0.52 + Vector3(0, 1.9, 0), 0.24, 0.07, LAMP)
		shapes.box(out * 0.52 + Vector3(0, 1.8, 0), Vector3(0.05, 0.13, 0.05), ICE, Basis(Vector3.UP, PI * 0.25))
		shapes.box(out * 0.29 + Vector3(0, 1.72, 0), Vector3(0.05, 0.22, 0.05), VIOLET if arm % 2 == 0 else ICE, Basis(Vector3.UP, PI * 0.25))
	_crystal(shapes.lit(), Vector3(0, 1.5, 0), 0.36, 0.12, LAMP)


## A grey hood on a bent arm, off somebody's bed.
static func _bunk_lamp(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, 0.03, 0), Vector3(0.34, 0.06, 0.26), STEEL_DARK)
	shapes.box(Vector3(0.09, 0.075, 0.07), Vector3(0.05, 0.03, 0.05), OCHRE)
	_bar(shapes, Vector3(-0.1, 0.05, -0.05), Vector3(-0.17, 0.42, -0.07), 0.018, STEEL)
	_bar(shapes, Vector3(-0.17, 0.42, -0.07), Vector3(0.04, 0.54, 0.0), 0.018, STEEL)
	var tilt := Basis(Vector3.BACK, 0.45)
	shapes.rod(Vector3(0.08, 0.5, 0.0), 0.13, 0.12, STEEL_DARK, tilt)
	shapes.rod(Vector3(0.055, 0.565, 0.0), 0.07, 0.05, STEEL, tilt)
	shapes.lit().rod(Vector3(0.108, 0.435, 0.0), 0.11, 0.03, LAMP, tilt)
	shapes.lit().rod(Vector3(0.12, 0.064, 0.0), 0.12, 0.008, Color("#C9B48C"))


## Six people in a row, too faded for faces.
static func _crew_photo(shapes: DecorLook.Shapes) -> void:
	_frame(shapes, Vector2(0.66, 0.56), STEEL_DARK, PAPER, 0.045)
	shapes.box(Vector3(0, 0.0, 0.052), Vector3(0.48, 0.36, 0.01), Color("#C8B08C"))
	shapes.box(Vector3(0, -0.13, 0.055), Vector3(0.48, 0.1, 0.01), Color("#8D7458"))
	for person: int in 6:
		var x: float = -0.19 + person * 0.076
		var tall: float = 0.02 * float(person * 2 % 3)
		var suit: Color = Color("#5B4C3D") if person % 2 == 0 else Color("#75614C")
		shapes.box(Vector3(x, -0.07 + tall * 0.5, 0.06), Vector3(0.06, 0.15 + tall, 0.012), suit)
		shapes.rod(Vector3(x, 0.035 + tall, 0.062), 0.025, 0.014, Color("#EBD9BB"), FACING)
	shapes.box(Vector3(0.24, -0.2, 0.06), Vector3(0.06, 0.06, 0.01), OCHRE, Basis(Vector3.BACK, 0.3))


static func _seed_tray(shapes: DecorLook.Shapes) -> void:
	_legs(shapes, Vector2(0.56, 0.42), 0.36, 0.035, STEEL_DARK)
	shapes.box(Vector3(0, 0.38, 0), Vector3(0.64, 0.05, 0.5), STEEL)
	for side: float in [-1.0, 1.0]:
		shapes.box(Vector3(0, 0.43, side * 0.24), Vector3(0.64, 0.07, 0.02), STEEL)
		shapes.box(Vector3(side * 0.31, 0.43, 0), Vector3(0.02, 0.07, 0.5), STEEL)
	for x: int in 5:
		for z: int in 4:
			shapes.box(Vector3((x - 2) * 0.118, 0.412, (z - 1.5) * 0.112), Vector3(0.095, 0.02, 0.09), INK if (x * 3 + z) % 5 != 0 else MARS_DARK)
	shapes.box(Vector3(0.236, 0.46, 0.168), Vector3(0.03, 0.08, 0.008), PAPER)


## The planet, its two moons, and the names under it.
static func _mission_plaque(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, 0, 0.015), Vector3(0.62, 0.62, 0.03), WOOD_DARK)
	shapes.box(Vector3(0, 0, 0.035), Vector3(0.54, 0.54, 0.02), BRASS)
	shapes.rod(Vector3(0, 0.07, 0.048), 0.17, 0.012, INK, FACING)
	shapes.ball(Vector3(0, 0.07, 0.05), Vector3(0.2, 0.2, 0.04), MARS)
	shapes.box(Vector3(0, 0.07, 0.072), Vector3(0.34, 0.012, 0.006), PAPER, Basis(Vector3.BACK, 0.5))
	shapes.ball(Vector3(0.13, 0.15, 0.07), Vector3(0.045, 0.045, 0.03), PAPER)
	shapes.ball(Vector3(-0.12, -0.01, 0.07), Vector3(0.03, 0.03, 0.03), PAPER)
	for line: int in 3:
		shapes.box(Vector3(0, -0.14 - line * 0.045, 0.048), Vector3(0.38 - line * 0.08, 0.016, 0.006), INK)
	for x: float in [-0.23, 0.23]:
		for y: float in [-0.23, 0.23]:
			shapes.rod(Vector3(x, y, 0.048), 0.018, 0.012, WOOD_DARK, FACING)


## Low, dark and wide open, with one dry branch.
static func _basalt_vase(shapes: DecorLook.Shapes) -> void:
	for ring: Array in [[0.03, 0.13], [0.09, 0.19], [0.15, 0.24], [0.21, 0.25], [0.27, 0.22], [0.33, 0.16]]:
		shapes.rod(Vector3(0, ring[0], 0), ring[1], 0.065, BASALT if int(float(ring[0]) * 100.0) % 4 != 1 else BASALT_PALE)
	shapes.rod(Vector3(0, 0.38, 0), 0.2, 0.04, BASALT_PALE)
	shapes.rod(Vector3(0, 0.395, 0), 0.15, 0.02, INK)
	_bar(shapes, Vector3(0, 0.36, 0), Vector3(0.1, 0.62, 0.03), 0.014, WOOD_PALE)
	_bar(shapes, Vector3(0.05, 0.5, 0.015), Vector3(-0.06, 0.65, -0.02), 0.01, WOOD_PALE)


static func _crate_lamp(shapes: DecorLook.Shapes) -> void:
	_crate(shapes, 1.0)
	shapes.rod(Vector3(0, 0.58, 0), 0.06, 0.06, STEEL_DARK)
	shapes.lit().ball(Vector3(0, 0.72, 0), Vector3(0.2, 0.24, 0.2), LAMP)
	for around: int in 4:
		var out := Basis(Vector3.UP, around * PI * 0.5) * Vector3(0.12, 0, 0)
		shapes.rod(out + Vector3(0, 0.7, 0), 0.008, 0.26, STEEL_DARK)
	shapes.rod(Vector3(0, 0.845, 0), 0.13, 0.02, STEEL_DARK)


## An open case. One block is not in its place.
static func _gauge_blocks(shapes: DecorLook.Shapes) -> void:
	_plinth(shapes, 0.44)
	shapes.box(Vector3(0, 0.48, 0.02), Vector3(0.54, 0.09, 0.4), WOOD_DARK)
	shapes.box(Vector3(0, 0.526, 0.02), Vector3(0.49, 0.01, 0.35), PLUM)
	var lid := Basis(Vector3.RIGHT, -0.28)
	shapes.box(Vector3(0, 0.68, -0.21), Vector3(0.54, 0.35, 0.04), WOOD_DARK, lid)
	shapes.box(Vector3(0, 0.68, -0.187), Vector3(0.48, 0.29, 0.02), PLUM, lid)
	for row: int in 3:
		var x: float = -0.215
		for block: int in 8:
			var wide: float = 0.018 + 0.0055 * float(block)
			var at := Vector3(x + wide * 0.5, 0.55, -0.09 + row * 0.11)
			if row == 1 and block == 5:
				shapes.box(at + Vector3(0, -0.017, 0), Vector3(wide, 0.006, 0.08), INK)
			else:
				shapes.box(at, Vector3(wide, 0.06, 0.08), STEEL if (row + block) % 2 == 0 else STEEL.lightened(0.25))
			x += wide + 0.018


static func _pump_plaque(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, 0, 0.02), Vector3(0.64, 0.5, 0.04), BASALT_PALE)
	shapes.box(Vector3(0, 0, 0.035), Vector3(0.56, 0.42, 0.03), BASALT)
	# A hand wheel with its spokes, and two worn lines.
	shapes.rod(Vector3(-0.12, 0.03, 0.055), 0.13, 0.02, OCHRE, FACING)
	shapes.rod(Vector3(-0.12, 0.03, 0.058), 0.095, 0.022, BASALT, FACING)
	for spoke: int in 3:
		shapes.box(Vector3(-0.12, 0.03, 0.066), Vector3(0.22, 0.022, 0.012), OCHRE, Basis(Vector3.BACK, spoke * PI / 3.0))
	shapes.rod(Vector3(-0.12, 0.03, 0.072), 0.03, 0.02, OCHRE, FACING)
	for line: Array in [[0.12, 0.17], [0.05, 0.13], [-0.02, 0.16]]:
		shapes.box(Vector3(0.14, line[0], 0.053), Vector3(line[1], 0.025, 0.008), STONE)
	shapes.box(Vector3(0, -0.15, 0.053), Vector3(0.42, 0.03, 0.008), STONE)
	for x: float in [-0.285, 0.285]:
		for y: float in [-0.215, 0.215]:
			shapes.ball(Vector3(x, y, 0.045), Vector3(0.04, 0.04, 0.03), STEEL_DARK)


## A weight on a cushion, on a stone column, between four brass posts.
static func _old_standard(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, 0.05, 0), Vector3(0.52, 0.1, 0.52), STONE_DARK)
	shapes.box(Vector3(0, 0.35, 0), Vector3(0.38, 0.52, 0.38), STONE)
	shapes.box(Vector3(0, 0.64, 0), Vector3(0.52, 0.08, 0.52), STONE_DARK)
	shapes.box(Vector3(0, 0.4, 0.195), Vector3(0.2, 0.1, 0.012), BRASS)
	shapes.box(Vector3(0, 0.71, 0), Vector3(0.34, 0.06, 0.34), PLUM)
	shapes.rod(Vector3(0, 0.83, 0), 0.11, 0.19, STEEL)
	shapes.rod(Vector3(0, 0.935, 0), 0.085, 0.03, STEEL.lightened(0.3))
	shapes.rod(Vector3(0, 0.965, 0), 0.03, 0.05, STEEL)
	shapes.ball(Vector3(0, 1.01, 0), Vector3(0.1, 0.06, 0.1), STEEL.lightened(0.2))
	_legs(shapes, Vector2(0.48, 0.48), 1.14, 0.022, BRASS, 0.66)
	for side: float in [-1.0, 1.0]:
		shapes.box(Vector3(0, 1.145, side * 0.229), Vector3(0.48, 0.022, 0.022), BRASS)
		shapes.box(Vector3(side * 0.229, 1.145, 0), Vector3(0.022, 0.022, 0.48), BRASS)


static func _spool(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, 0.03, 0), Vector3(0.5, 0.06, 0.5), WOOD_DARK)
	for y: float in [0.1, 0.62]:
		shapes.rod(Vector3(0, y, 0), 0.25, 0.06, WOOD)
	for turn: int in 6:
		shapes.rod(Vector3(0, 0.165 + turn * 0.077, 0), 0.2 if turn % 2 == 0 else 0.19, 0.078, SILK if turn % 2 == 0 else SILK_SHADE)
	shapes.rod(Vector3(0, 0.7, 0), 0.04, 0.14, WOOD_DARK)
	shapes.ball(Vector3(0, 0.77, 0), Vector3(0.1, 0.06, 0.1), BRASS)
	_bar(shapes, Vector3(0.19, 0.4, 0.05), Vector3(0.23, 0.06, 0.22), 0.007, PAPER)


## A length of silk let fall on the floor, in soft waves.
static func _throw(shapes: DecorLook.Shapes) -> void:
	for wave: int in 9:
		var x: float = -0.52 + wave * 0.13
		var turn := Basis(Vector3.UP, 0.05 * float(wave % 3 - 1))
		shapes.box(Vector3(x, 0.012, 0.0), Vector3(0.135, 0.024, 0.54 + 0.03 * float(wave % 2)), [ROSE, SILK, ROSE.lightened(0.25)][wave % 3], turn)
		shapes.rod(Vector3(x, 0.02, 0.0), 0.03, 0.52, ROSE.lightened(0.4) if wave % 2 == 0 else ROSE, turn * FACING)
	for thread: int in 9:
		for x: float in [-0.625, 0.625]:
			shapes.box(Vector3(x, 0.006, -0.24 + thread * 0.06), Vector3(0.09, 0.012, 0.018), SILK)


static func _steam_gauges(shapes: DecorLook.Shapes) -> void:
	for pipe: Array in [[Vector3(-0.64, -0.3, 0.05), Vector3(0.64, -0.3, 0.05)], [Vector3(-0.45, -0.3, 0.05), Vector3(-0.45, 0.42, 0.05)],
			[Vector3(0.02, -0.44, 0.05), Vector3(0.02, 0.1, 0.05)], [Vector3(0.46, -0.3, 0.05), Vector3(0.46, 0.2, 0.05)], [Vector3(-0.45, 0.38, 0.05), Vector3(0.24, 0.38, 0.05)]]:
		_bar(shapes, pipe[0], pipe[1], 0.03, Color("#A8714B"))
	for joint: Vector3 in [Vector3(-0.45, -0.3, 0.05), Vector3(0.02, -0.3, 0.05), Vector3(0.46, -0.3, 0.05), Vector3(-0.45, 0.38, 0.05), Vector3(0.24, 0.38, 0.05)]:
		shapes.ball(joint, Vector3.ONE * 0.1, BRASS)
	_dial(shapes, Vector3(-0.4, 0.1, 0.09), 0.23, -0.9)
	_dial(shapes, Vector3(0.06, 0.12, 0.09), 0.19, 0.5)
	_dial(shapes, Vector3(0.46, 0.2, 0.09), 0.16, 1.4)
	shapes.rod(Vector3(0.24, -0.3, 0.11), 0.1, 0.02, PLUM, FACING)
	shapes.rod(Vector3(0.24, -0.3, 0.116), 0.065, 0.02, INK, FACING)
	for spoke: int in 2:
		shapes.box(Vector3(0.24, -0.3, 0.124), Vector3(0.17, 0.02, 0.01), PLUM, Basis(Vector3.BACK, spoke * PI * 0.5 + 0.4))


static func _vent_lamp(shapes: DecorLook.Shapes) -> void:
	shapes.box(Vector3(0, 0, 0.03), Vector3(0.6, 0.5, 0.06), STEEL_DARK)
	shapes.lit().box(Vector3(0, 0, 0.055), Vector3(0.48, 0.38, 0.03), LAMP)
	for slat: int in 5:
		shapes.box(Vector3(0, -0.16 + slat * 0.08, 0.08), Vector3(0.5, 0.032, 0.03), STEEL)
	for x: float in [-0.265, 0.265]:
		for y: float in [-0.215, 0.215]:
			shapes.rod(Vector3(x, y, 0.063), 0.018, 0.014, STEEL, FACING)


## Two steps up to a slatted seat. The back posts run all the way down to the floor.
static func _lifeguard_chair(shapes: DecorLook.Shapes) -> void:
	var white := Color("#FAF7EF")
	for x: float in [-0.26, 0.26]:
		shapes.box(Vector3(x, 0.825, -0.26), Vector3(0.055, 1.65, 0.055), white)
		shapes.box(Vector3(x, 0.645, 0.17), Vector3(0.055, 1.29, 0.055), white)
		shapes.box(Vector3(x, 1.31, -0.03), Vector3(0.09, 0.06, 0.55), white)
		shapes.box(Vector3(x, 0.44, -0.045), Vector3(0.043, 0.06, 0.44), SILK_SHADE)
		shapes.box(Vector3(x, 1.02, -0.045), Vector3(0.046, 0.08, 0.45), SILK_SHADE)
	for y: float in [0.35, 0.7]:
		shapes.box(Vector3(0, y, 0.24), Vector3(0.61, 0.055, 0.15), white)
	for slat: int in 4:
		shapes.box(Vector3(0, 1.08, -0.18 + slat * 0.09), Vector3(0.59, 0.05, 0.08), white)
	shapes.box(Vector3(0, 1.42, -0.25), Vector3(0.54, 0.085, 0.045), white)
	shapes.box(Vector3(0, 1.565, -0.24), Vector3(0.6, 0.13, 0.065), Color("#B63539"))


## The swing Flip ties from lantern rope (slice 1035): a wooden frame, a red seat and one small lantern.
static func _rope_swing(shapes: DecorLook.Shapes) -> void:
	var wood := Color("#B9824F")
	var rope := Color("#E9D6A6")
	var red := Color("#B8433C")
	var teal := Color("#3FA7A0")
	for side: float in [-1.0, 1.0]:
		for lean: float in [-1.0, 1.0]:
			shapes.rod(Vector3(side * 0.42, 0.79, lean * 0.15), 0.036, 1.62, wood, Basis(Vector3.RIGHT, -lean * 0.19))
			shapes.ball(Vector3(side * 0.42, 0.035, lean * 0.3), Vector3(0.11, 0.07, 0.11), teal)
		shapes.rod(Vector3(side * 0.42, 0.42, 0), 0.022, 0.46, wood, FACING)
		shapes.ball(Vector3(side * 0.49, 1.6, 0), Vector3(0.12, 0.12, 0.12), red)
		shapes.rod(Vector3(side * 0.24, 1.03, 0), 0.014, 1.12, rope)
		shapes.rod(Vector3(side * 0.24, 1.6, 0), 0.052, 0.05, rope, ALONG)
		shapes.ball(Vector3(side * 0.24, 0.42, 0), Vector3(0.06, 0.06, 0.06), rope)
	shapes.rod(Vector3(0, 1.6, 0), 0.042, 0.98, wood, ALONG)
	shapes.box(Vector3(0, 0.47, 0), Vector3(0.62, 0.05, 0.25), red)
	for end: float in [-1.0, 1.0]:
		shapes.rod(Vector3(end * 0.31, 0.47, 0), 0.026, 0.25, red, FACING)
	shapes.rod(Vector3(0, 1.5, 0), 0.01, 0.14, rope)
	shapes.ball(Vector3(0, 1.38, 0), Vector3(0.15, 0.17, 0.15), Color("#F7C94B"))
	for cap: float in [1.3, 1.46]:
		shapes.rod(Vector3(0, cap, 0), 0.04, 0.025, teal)


## A dome under two moons, on cloth with two tails.
static func _banner(shapes: DecorLook.Shapes) -> void:
	shapes.rod(Vector3(0, 0.6, 0.06), 0.025, 1.36, BRASS, ALONG)
	shapes.box(Vector3(0, 0.12, 0.045), Vector3(1.2, 0.94, 0.03), BLUE)
	for side: float in [-1.0, 1.0]:
		shapes.box(Vector3(side * 0.4, -0.45, 0.045), Vector3(0.4, 0.26, 0.03), BLUE)
		shapes.box(Vector3(side * 0.57, 0.0, 0.05), Vector3(0.05, 1.16, 0.03), CREAM)
		shapes.box(Vector3(side * 0.4, -0.59, 0.05), Vector3(0.4, 0.03, 0.03), CREAM)
	shapes.box(Vector3(0, -0.33, 0.05), Vector3(0.4, 0.03, 0.03), CREAM)
	shapes.ball(Vector3(0, -0.08, 0.055), Vector3(0.6, 0.6, 0.03), CREAM)
	shapes.box(Vector3(0, -0.21, 0.06), Vector3(0.66, 0.26, 0.03), MARS)
	for rib: float in [-0.4, 0.0, 0.4]:
		shapes.box(Vector3(rib * 0.28, 0.06, 0.066), Vector3(0.014, 0.28, 0.016), BLUE, Basis(Vector3.BACK, -rib * 1.1))
	shapes.rod(Vector3(-0.3, 0.38, 0.062), 0.07, 0.014, CREAM, FACING)
	shapes.rod(Vector3(0.26, 0.43, 0.062), 0.04, 0.014, CREAM, FACING)


## Small things on plum cloth, under a brass rail.
static func _keepsakes(shapes: DecorLook.Shapes) -> void:
	_legs(shapes, Vector2(1.26, 0.54), 0.62, 0.06, WOOD_DARK)
	shapes.box(Vector3(0, 0.68, 0), Vector3(1.32, 0.14, 0.6), WOOD)
	shapes.box(Vector3(0, 0.755, 0), Vector3(1.22, 0.012, 0.5), PLUM)
	_legs(shapes, Vector2(1.3, 0.58), 0.98, 0.024, BRASS, 0.75)
	for z: float in [-0.278, 0.278]:
		shapes.box(Vector3(0, 0.985, z), Vector3(1.3, 0.024, 0.024), BRASS)
	for x: float in [-0.638, 0.638]:
		shapes.box(Vector3(x, 0.985, 0), Vector3(0.024, 0.024, 0.58), BRASS)
	shapes.rod(Vector3(-0.46, 0.77, 0.04), 0.09, 0.02, BRASS)
	shapes.box(Vector3(-0.46, 0.768, -0.12), Vector3(0.07, 0.012, 0.14), BLUE_PALE)
	shapes.box(Vector3(-0.14, 0.84, -0.06), Vector3(0.22, 0.17, 0.02), WOOD_PALE, Basis(Vector3.RIGHT, -0.4))
	shapes.box(Vector3(-0.14, 0.843, -0.048), Vector3(0.17, 0.12, 0.012), PAPER, Basis(Vector3.RIGHT, -0.4))
	shapes.ball(Vector3(0.17, 0.82, 0.02), Vector3(0.18, 0.13, 0.15), MARS)
	shapes.rod(Vector3(0.42, 0.77, 0.1), 0.045, 0.014, BRASS)
	shapes.box(Vector3(0.52, 0.77, 0.1), Vector3(0.14, 0.014, 0.02), BRASS)
	shapes.box(Vector3(0.44, 0.785, -0.12), Vector3(0.2, 0.05, 0.14), LEAF, Basis(Vector3.UP, 0.3))


## Shows the farm's time, like the grandfather clock.
static func _wall_clock(root: Node3D, shapes: DecorLook.Shapes) -> void:
	shapes.rod(Vector3(0, 0, 0.03), 0.3, 0.06, BRASS, FACING)
	shapes.rod(Vector3(0, 0, 0.05), 0.255, 0.04, WOOD_DARK, FACING)
	shapes.rod(Vector3(0, 0, 0.06), 0.24, 0.03, PAPER, FACING)
	for hour: int in 12:
		var turn: float = hour * TAU / 12.0
		shapes.box(Vector3(sin(turn) * 0.205, cos(turn) * 0.205, 0.077), Vector3(0.016, 0.05 if hour % 3 == 0 else 0.026, 0.006), INK, Basis(Vector3.BACK, -turn))
	var hands := DecorLook.Hands.new()
	hands.name = "Hands"
	hands.position = Vector3(0, 0, 0.088)
	hands.scale = Vector3(1.3, 1.3, 1.0)
	root.add_child(hands)


static func _cactus(shapes: DecorLook.Shapes) -> void:
	_pot(shapes, 0.19, 0.26, BLUE, BLUE_PALE)
	shapes.rod(Vector3(0, 0.5, 0), 0.085, 0.54, LEAF)
	shapes.ball(Vector3(0, 0.77, 0), Vector3(0.17, 0.2, 0.17), LEAF)
	for arm: Array in [[-1.0, 0.44, 0.2], [1.0, 0.54, 0.16]]:
		var x: float = arm[0]
		shapes.rod(Vector3(x * 0.13, arm[1], 0), 0.055, 0.16, LEAF, ALONG)
		shapes.ball(Vector3(x * 0.21, arm[1], 0), Vector3.ONE * 0.115, LEAF)
		shapes.rod(Vector3(x * 0.21, float(arm[1]) + float(arm[2]) * 0.5, 0), 0.055, arm[2], LEAF)
		shapes.ball(Vector3(x * 0.21, float(arm[1]) + float(arm[2]), 0), Vector3.ONE * 0.115, LEAF)
	for rib: int in 8:
		var around: float = rib * TAU / 8.0
		shapes.box(Vector3(cos(around) * 0.084, 0.52, sin(around) * 0.084), Vector3(0.012, 0.5, 0.012), LEAF_PALE)
	shapes.ball(Vector3(0, 0.89, 0), Vector3(0.12, 0.08, 0.12), ROSE)
	shapes.ball(Vector3(0, 0.925, 0), Vector3(0.05, 0.04, 0.05), CREAM)


## Leaves on a wooden trellis.
static func _vine(shapes: DecorLook.Shapes) -> void:
	for x: int in 5:
		shapes.box(Vector3(-0.56 + x * 0.28, 0, 0.02), Vector3(0.03, 1.06, 0.03), WOOD_PALE)
	for y: int in 4:
		shapes.box(Vector3(0, -0.42 + y * 0.28, 0.03), Vector3(1.3, 0.03, 0.03), WOOD_PALE)
	for leaf: int in 34:
		var along: float = leaf / 33.0
		var x: float = -0.56 + along * 1.12
		var y: float = sin(along * 9.0) * 0.27 + (0.14 if leaf % 3 == 0 else -0.09 * float(leaf % 3))
		shapes.ball(Vector3(x, y, 0.07 + 0.015 * float(leaf % 2)), Vector3(0.15, 0.17, 0.05), LEAF if leaf % 3 != 1 else LEAF_PALE)
		if leaf % 6 == 2:
			shapes.ball(Vector3(x, y + 0.05, 0.11), Vector3(0.07, 0.07, 0.05), PAPER)
			shapes.ball(Vector3(x, y + 0.05, 0.13), Vector3(0.03, 0.03, 0.03), OCHRE)


## A round of stones with a fire in it, and a kettle over the fire.
static func _hearth(shapes: DecorLook.Shapes) -> void:
	shapes.rod(Vector3(0, 0.02, 0), 0.68, 0.04, STONE_DARK)
	shapes.rod(Vector3(0, 0.05, 0), 0.44, 0.04, INK)
	for course: int in 2:
		for stone: int in 12:
			var around: float = (stone + course * 0.5) * TAU / 12.0
			var tone: float = 0.86 + 0.07 * float((stone * 5 + course * 3) % 4)
			shapes.box(Vector3(cos(around) * 0.52, 0.12 + course * 0.17, sin(around) * 0.52), Vector3(0.2, 0.16, 0.26), Color(STONE.r * tone, STONE.g * tone, STONE.b * tone), Basis(Vector3.UP, -around))
	for log: int in 4:
		var around: float = log * PI * 0.25 + 0.3
		shapes.rod(Vector3(0, 0.11 + log * 0.035, 0), 0.045, 0.66, WOOD_DARK, Basis(Vector3.UP, around) * FACING)
	for flame: Array in [[0.0, 0.0, 0.44, 0.15], [0.14, 0.05, 0.3, 0.12], [-0.13, 0.08, 0.32, 0.12], [0.03, -0.15, 0.27, 0.11], [-0.04, 0.17, 0.22, 0.1]]:
		_crystal(shapes.lit(), Vector3(flame[0], 0.13, flame[1]), flame[2], flame[3], Color("#FFC777"))
	shapes.lit().rod(Vector3(0, 0.1, 0), 0.32, 0.03, Color("#E0935B"))
	var top := Vector3(0, 1.08, 0)
	for leg: int in 3:
		var around: float = leg * TAU / 3.0 - PI * 0.5
		_bar(shapes, Vector3(cos(around) * 0.58, 0.3, sin(around) * 0.58), top, 0.018, INK)
	_bar(shapes, top, Vector3(0, 0.86, 0), 0.008, INK)
	shapes.ball(Vector3(0, 0.74, 0), Vector3(0.24, 0.2, 0.24), BASALT)
	shapes.rod(Vector3(0, 0.84, 0), 0.07, 0.025, BASALT_PALE)


## Crystals grown over a stone arch.
static func _arch(shapes: DecorLook.Shapes) -> void:
	for side: float in [-1.0, 1.0]:
		shapes.box(Vector3(side * 0.82, 0.08, 0), Vector3(0.4, 0.16, 0.5), BASALT)
		shapes.box(Vector3(side * 0.82, 0.66, 0), Vector3(0.24, 1.04, 0.26), BASALT_PALE)
		for prism: Array in [[0.14, 0.62, 0.12, ICE], [0.3, 0.44, -0.1, VIOLET], [0.62, 0.5, 0.11, ICE_DEEP], [0.95, 0.42, 0.11, VIOLET]]:
			_crystal(shapes, Vector3(side * 0.82, prism[0], prism[2]), prism[1], 0.12, prism[3], Vector3(side * 0.14, 0, signf(prism[2]) * 0.2))
	for block: int in 17:
		var around: float = block * PI / 16.0
		var out := Vector3(cos(around) * 0.82, sin(around) * 0.66, 0)
		var along := Vector3(-sin(around) * 0.82, cos(around) * 0.66, 0)
		shapes.box(Vector3(0, 1.16, 0) + out, Vector3(0.23, 0.19, 0.26), BASALT_PALE, Basis(Vector3.BACK, atan2(along.y, along.x) - PI * 0.5))
	for prism: int in 11:
		var around: float = (prism + 0.5) * PI / 11.0
		var out := Vector3(cos(around), sin(around), 0)
		var at: Vector3 = Vector3(0, 1.16, 0) + out * Vector3(0.82, 0.66, 0)
		_crystal(shapes, at + Vector3(0, -0.04, 0.09), 0.3 if prism % 2 == 0 else 0.22, 0.1, [ICE, VIOLET, ICE_DEEP][prism % 3], Vector3(out.x * 0.9, 0, 0.5))


## Silk over four posts, tied up at the front, with cushions under it.
static func _canopy(shapes: DecorLook.Shapes) -> void:
	_legs(shapes, Vector2(1.34, 1.34), 1.8, 0.055, WOOD_DARK)
	for x: float in [-0.64, 0.64]:
		for z: float in [-0.64, 0.64]:
			shapes.ball(Vector3(x, 1.86, z), Vector3(0.09, 0.14, 0.09), BRASS)
		shapes.box(Vector3(x, 1.78, 0), Vector3(0.04, 0.05, 1.28), WOOD)
		shapes.box(Vector3(x, 1.72, 0), Vector3(0.03, 0.16, 1.22), ROSE)
	# The roof is lengths of silk with gaps, so you see who sits under it.
	for length: int in 5:
		var x: float = -0.52 + length * 0.26
		shapes.box(Vector3(x, 1.77 + 0.03 * float(length % 2), 0), Vector3(0.17, 0.02, 1.3), SILK if length % 2 == 0 else ROSE.lightened(0.25))
	for z: float in [-0.64, 0.64]:
		shapes.box(Vector3(0, 1.78, z), Vector3(1.28, 0.05, 0.04), WOOD)
	for fold: int in 9:
		shapes.rod(Vector3(-0.54 + fold * 0.135, 0.95, -0.62), 0.045, 1.6, SILK if fold % 2 == 0 else SILK_SHADE)
	for side: float in [-1.0, 1.0]:
		_bar(shapes, Vector3(side * 0.3, 1.74, 0.63), Vector3(side * 0.6, 1.1, 0.63), 0.05, SILK)
		shapes.rod(Vector3(side * 0.6, 0.6, 0.63), 0.045, 1.0, SILK_SHADE)
		shapes.rod(Vector3(side * 0.6, 1.1, 0.63), 0.06, 0.05, BRASS)
	shapes.box(Vector3(0, 0.07, -0.05), Vector3(1.12, 0.14, 1.0), PLUM)
	shapes.box(Vector3(0, 0.15, -0.05), Vector3(1.0, 0.04, 0.9), PLUM_PALE)
	for cushion: Array in [[-0.28, SILK], [0.05, OCHRE], [0.34, BLUE_PALE]]:
		shapes.box(Vector3(cushion[0], 0.28, -0.36), Vector3(0.28, 0.26, 0.12), cushion[1], Basis(Vector3.RIGHT, -0.35))


## The farm in tiles: the dome, the rows, the hills and the two moons.
static func _master_mosaic(shapes: DecorLook.Shapes) -> void:
	_frame(shapes, Vector2(2.04, 1.2), BRASS, INK, 0.05)
	shapes.box(Vector3(0, 0, 0.05), Vector3(1.96, 1.12, 0.01), INK)
	var picture: Array[String] = [
		"sssssssssssssssssss",
		"ssooosssssssssssoss",
		"ssooossssssssssssss",
		"ssooosssccccsssssss",
		"ssssssscvccvcsssshh",
		"hhsssscvccccvchhhhh",
		"hhhhhhcccccccchhhhh",
		"mmmmmmccccccccmmmmm",
		"glglglmmmmmmmglglgl",
		"lglglglmmmmmglglglg",
		"mmmmmmmmmmmmmmmmmmm",
	]
	_tiles(shapes, picture, Vector2(0.101, 0.1), { "s": ICE_DEEP, "o": PAPER, "c": ICE, "v": VIOLET, "h": CLAY, "m": MARS_DARK, "g": LEAF, "l": LEAF_PALE })
