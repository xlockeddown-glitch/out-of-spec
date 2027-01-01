class_name Hairbreadth
extends RefCounted
## The brick town behind the pump house (slice 1015). Every brick in it is a hair too big.
## The layout, counts and days are [PLACEHOLDER].

const ID: String = "hairbreadth"
const GATE: String = "hairbreadth_gate"
const BRICK: String = "clay_brick"
## The arch in the aquifer crawlspace, in a short passage dug south of its first room. Every other wall there has a deposit, bowl, pile or valve.
const ARCH := Vector2i(2, 7)
const ARCH_LAND := Vector2i(3, 7)
## The gate at the town's end.
const INSIDE := Vector2i(1, 5)
const INSIDE_LAND := Vector2i(2, 5)
const CELLS: Dictionary[String, Vector2i] = {
	"hod": Vector2i(10, 5), "sun": Vector2i(9, 2), "kiln": Vector2i(12, 2), "channel": Vector2i(7, 5),
	"tower": Vector2i(11, 3), "lintel": Vector2i(9, 3), "dado": Vector2i(7, 3), "bench": Vector2i(5, 8), "pictures": Vector2i(12, 7)}
## The people of the town, who turn to visitors and talk (data/brick_town.json).
const PEOPLE: Array[String] = ["hod", "lintel", "dado"]
const SEE: Dictionary[String, String] = {
	"hod": "Talk to Hod", "sun": "Look at the brick sun", "kiln": "Look at the kiln",
	"channel": "Look at the water", "tower": "Look at the tower",
	"lintel": "Talk to Lintel", "dado": "Talk to Dado", "bench": "Look at the long bench", "pictures": "Look at the picture wall"}
const SAID: Dictionary[String, String] = {
	"sun": "The builders made this sun from glazed bricks and put lamps behind it. It stays on all day.",
	"kiln": "The kiln is still warm. A fresh row of bricks is drying next to it.",
	"channel": "Clean water from the pump house runs through here. The whole channel is made of brick."}


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = "Hairbreadth, the brick town"
	area.no_hatch = true
	area.spawn_cell = INSIDE_LAND
	area.hatch_cell = INSIDE
	area.rows = PackedStringArray([
		"################",
		"################",
		"########..##..##",
		"##............##",
		"##.............#",
		"#..............#",
		"#...##.##..#####",
		"##...........###",
		"##.......##...##",
		"###########..###",
		"################"])
	area.nodes = [
		_loose("coral", "Loose coral bricks", Vector2i(4, 3), 2, 1, Color("#e98672")),
		_loose("sage", "Loose sage bricks", Vector2i(3, 8), 2, 1, Color("#9dbb84")),
		_loose("blue", "Loose blue bricks", Vector2i(13, 4), 2, 1, Color("#7f9fc4")),
		_loose("fresh", "Fresh bricks", Vector2i(13, 2), 4, 2, Color("#d97f55"))]
	area.look = {"wall": Color("#8d6a78"), "floor": Color("#b98a72"), "ambient": Color("#ffe3cf"),
		"bg": Color("#2f2538"), "ambient_energy": 0.62}
	return area


## Uses the ruin planters' way of picking up: the host decides, and the bricks are back after `days`.
static func _loose(id: String, title: String, cell: Vector2i, count: int, days: int, tint: Color) -> Dictionary:
	return {"id": id, "display_name": title, "kind": "green", "verb": "Pick up", "cell": cell, "tint": tint,
		"reward": BRICK, "count": count, "tool": "", "respawn_days": days, "breaker": "",
		"skill": "scavenging", "min_level": 1, "source": "forage_brick"}


static func doors() -> Array[Dictionary]:
	return [{"id": GATE, "ends": [
		{"area": AquiferCrawl.ID, "cell": ARCH, "land": ARCH_LAND, "text": "To the brick town"},
		{"area": ID, "cell": INSIDE, "land": INSIDE_LAND, "text": "Back to the pump house"}]}]
