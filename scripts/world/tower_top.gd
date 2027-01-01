class_name TowerTop
extends RefCounted
## The room at the top of the brick town's tower (slice 1019). It opens when the tower is finished.
## Visitors see the town from it, paint their boots and build brick pieces for the house.
## The layout, colors and costs are [PLACEHOLDER].

const ID: String = "tower_top"
const STAIRS: String = "tower_stairs"
## At the foot of the tower, in the town.
const FOOT_LAND := Vector2i(11, 4)
## The way down, in the top room.
const DOOR := Vector2i(4, 1)
const LAND := Vector2i(4, 2)
const CELLS: Dictionary[String, Vector2i] = {
	"view": Vector2i(1, 3), "plaque": Vector2i(2, 1),
	"blue": Vector2i(3, 2), "mustard": Vector2i(2, 3), "coral": Vector2i(4, 3), "sage": Vector2i(3, 4),
	"bench": Vector2i(2, 5), "planter": Vector2i(4, 5), "tower": Vector2i(5, 4), "lamp": Vector2i(5, 2)}
const PAINTS: Array[String] = ["blue", "mustard", "coral", "sage"]
const PIECES: Array[String] = ["bench", "planter", "tower", "lamp"]


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = "The top of the brick tower"
	area.no_hatch = true
	area.spawn_cell = LAND
	area.hatch_cell = DOOR
	area.rows = PackedStringArray([
		"#######",
		"##...##",
		"#.....#",
		"#..#..#",
		"#.....#",
		"##...##",
		"#######"])
	area.look = {"wall": Color("#8d6a78"), "floor": Color("#b98a72"), "ambient": Color("#ffe3cf"),
		"bg": Color("#2f2538"), "ambient_energy": 0.62}
	return area


static func doors() -> Array[Dictionary]:
	return [{"id": STAIRS, "open": is_open, "ends": [
		{"area": Hairbreadth.ID, "cell": Hairbreadth.CELLS[BrickTower.SPOT], "land": FOOT_LAND, "text": "Go up the tower"},
		{"area": ID, "cell": DOOR, "land": LAND, "text": "Go back down to the town"}]}]


static func is_open(farm: Node) -> bool:
	return BrickTower.is_done(BrickTower.of(farm))


## Where `action` can be used on `spot`, for the host's check.
static func target(area: WalkArea, action: StringName, spot: String) -> Dictionary:
	var spots: Array[String] = PAINTS if action == &"paint_boots" else PIECES
	return {"cell": CELLS[spot]} if area.id == ID and spot in spots else {}


# --- Boots ---------------------------------------------------------------------------

static func is_paint(id: Variant) -> bool:
	return id is String and id in PAINTS


static func paint(id: String) -> Color:
	return Color(str(DataManager.get_value(BrickTower.TABLE, "top/paints/" + id)))


## Host: paints the boots of `who`, or washes them when they have this color already.
static func paint_boots(farm: Node, area_id: String, pot: String, who: String) -> String:
	if FarmCommands.guest:
		return "Only the host can change your boots."
	if area_id != ID or not is_paint(pot):
		return "There's no paint here."
	if not is_open(farm):
		return "The tower isn't finished yet."
	return farm._set_cloth(who, "boots", "" if farm.boots(who) == pot else pot)


static func paint_hint(farm: Node, pot: String) -> String:
	return ("Wash the %s paint off your boots" if farm.boots() == pot else "Paint your boots %s") % pot


static func painted_line(farm: Node, pot: String) -> String:
	return ("Your boots are %s now, and everyone on the farm can see it." if farm.boots() == pot else "You washed the %s paint off your boots.") % pot


# --- Pieces for the house ------------------------------------------------------------

static func piece(spot: String) -> String:
	return "decor_brick_" + spot


static func cost(spot: String) -> int:
	return int(DataManager.get_value(BrickTower.TABLE, "top/pieces/" + spot))


static func piece_name(spot: String) -> String:
	return str(House.piece(piece(spot)).name).to_lower()


static func piece_problem(farm: Node, spot: String) -> String:
	if not is_open(farm):
		return "The tower isn't finished yet."
	var held: int = farm.colony_item_count(Hairbreadth.BRICK)
	if held < cost(spot):
		return "A %s takes %s clay bricks and you have %s. Pick up loose ones around the town." % [piece_name(spot), SP811.integer(cost(spot)), SP811.integer(held)]
	return ""


## Host: turns bricks from the shared stock into one piece for the house.
static func build_piece(farm: Node, area_id: String, spot: String, _who: String) -> String:
	if FarmCommands.guest:
		return "Only the host can build this."
	if area_id != ID or not spot in PIECES:
		return "There's nothing to build here."
	var why: String = piece_problem(farm, spot)
	if why != "":
		return why
	BrickTower.take_bricks(farm, cost(spot))
	farm.decor_found[piece(spot)] = farm.decor_stock(piece(spot)) + 1
	farm.brick_tower_changed.emit()
	farm.house_changed.emit()
	return ""


static func piece_hint(farm: Node, spot: String) -> String:
	return "Build a %s (%s bricks, you have %s)" % [piece_name(spot), SP811.integer(cost(spot)), SP811.integer(farm.colony_item_count(Hairbreadth.BRICK))]


static func built_line(spot: String) -> String:
	return "You built a %s. You can place it in your house now." % piece_name(spot)


# --- Reading -------------------------------------------------------------------------

static func plaque() -> String:
	var all: int = BrickTower.number("rows") * BrickTower.in_a_row()
	return "This tower has %s bricks, and visitors laid %s of them. Thank you for your help! From Hod, Lintel and Dado." % [SP811.integer(all), SP811.integer(BrickTower.wanted())]


## What the visitor sees: the day picks the first line, and each look moves on by one.
static func view(day: int, nth: int) -> String:
	var lines: Array = DataManager.get_value(BrickTower.TABLE, "top/view")
	return lines[posmod(day + nth, lines.size())]
