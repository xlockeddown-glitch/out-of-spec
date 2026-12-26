class_name StrayShelf
extends Node3D

const INK := Color("#222340")
const GOLD := Color("#ffbc46")
const CORAL := Color("#ef5249")
const MINT := Color("#46ddd1")
const CREAM := Color("#fff1c3")
const BENCH := Vector3(-3.95, 0, 0)
const TILT := -0.6155  # Square to the farm camera, so the lettering reads at play distance.
const LETTER := 0.0085
const NAMES := Vector2(5, 1.95)
var names := ClaimPatch.label("", 64, LETTER)
var stage := -1
var world: int
var things: MeshInstance3D

func _ready() -> void:
	name = "LostProperty"
	position = StrayCases.AT
	rotation.y = PI / 4
	var st := UmbraCamp._begin()
	var ground := MoonProps.Relief.new(get_parent())
	for side: int in [-1, 1]:
		for end: int in [-1, 1]:
			var wheel := Vector3(side * 0.89, 0.25, end * 0.47)
			wheel.y += ground.height(transform * wheel)
			UmbraCamp._tube(st, wheel - Vector3.BACK * 0.1, wheel + Vector3.BACK * 0.1, Vector2.ONE * 0.26, INK, 16)
			UmbraCamp._tube(st, wheel, wheel + Vector3.BACK * 0.12, Vector2.ONE * 0.13, GOLD)
		var post := Vector3(side * 1.03, 0.45, -0.46)
		UmbraCamp._tube(st, post, post + Vector3.UP * 2.45, Vector2.ONE * 0.065, GOLD)
		UmbraCamp._panel(st, BENCH + Vector3(side * 2.23, 0.4, 0), Vector2(0.28, 0.94), 0.94, INK)
	UmbraCamp._panel(st, Vector3(0, 0.53, 0), Vector2(2.6, 0.22), 1.34, GOLD)
	UmbraCamp._panel(st, BENCH + Vector3.UP * 0.94, Vector2(5, 0.26), 1.18, GOLD)
	var sign := ClaimPatch.label("LOST\nPROPERTY", 64, LETTER)
	add_child(sign)
	_board(st, sign, Vector3(0, 3.35, -0.3), Vector2(2.85, 1.35))
	_case(st, Vector3(0, 1.05, 0), 2.25, CORAL)
	_case(st, Vector3(-0.08, 1.86, 0), 1.86, MINT)
	UmbraCamp._finish(self, st, "Trolley")
	ClaimPatch.solid(self, Vector3(2.55, 2.23, 1.32))
	ClaimPatch.solid(self, Vector3(5, 1.07, 1.18), BENCH)
	add_child(names)
	GameState.stray_cases_changed.connect(refresh)
	GameState.loadouts_changed.connect(refresh)
	refresh()

func _board(st: SurfaceTool, label: Label3D, at: Vector3, size: Vector2) -> void:
	var lean := Basis(Vector3.RIGHT, TILT)
	UmbraCamp._panel(st, at, size, 0.13, INK, lean)
	label.basis = lean
	label.position = at + lean.z * 0.085
	_fit(label, size.x)

# Long names shrink to the board; short ones keep the full size.
static func _fit(label: Label3D, width: float) -> void:
	label.pixel_size = LETTER
	var font: Font = label.font if label.font else ThemeDB.fallback_font
	for line: String in label.text.split("\n"):
		label.pixel_size = minf(label.pixel_size, (width - 0.2) / maxf(1, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x))

func _case(st: SurfaceTool, at: Vector3, width: float, tint: Color) -> void:
	AiringCupboardProps.lump(st, at, Vector3(width, 0.85, 1.16), tint, 0.28)
	for side: int in [-1, 1]:
		AiringCupboardProps.lump(st, at + Vector3.RIGHT * width * side * 0.31, Vector3(0.13, 0.91, 1.26), INK, 0.24)
		var join := at + Vector3(0.21 * side, 0.11, 0.54)
		UmbraCamp._tube(st, join, join + Vector3.BACK * 0.22, Vector2.ONE * 0.054, GOLD)
	UmbraCamp._tube(st, at + Vector3(-0.24, 0.11, 0.76), at + Vector3(0.24, 0.11, 0.76), Vector2.ONE * 0.065, INK)
	UmbraCamp._panel(st, at + Vector3(-0.28, -0.14, 0.62), Vector2(0.34, 0.21), 0.04, CREAM, Basis(Vector3.BACK, 0.3))
	UmbraCamp._tube(st, at + Vector3(0.32, -0.14, 0.52), at + Vector3(0.32, -0.14, 0.65), Vector2.ONE * 0.12, GOLD)

func refresh() -> void:
	var total: int = GameState.stray_cases.get("total", 0)
	var rows: Dictionary = GameState.stray_cases.get("players", {})
	var ids: Array = rows.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return rows[a].opened > rows[b].opened if rows[a].opened != rows[b].opened else a < b)
	names.text = "\n".join(ids.slice(0, 3).map(func(id: String) -> String: return CoopUI.player_name(id)))
	names.visible = total >= 40
	_fit(names, NAMES.x)
	var now: int = StrayCases.STEPS.bsearch(total, false)
	if now == stage and world == GameState.world_seed:
		return
	stage = now
	world = GameState.world_seed
	if is_instance_valid(things):
		things.free()
	if stage == 0:
		return
	var st := UmbraCamp._begin()
	for i: int in stage:
		_keepsake(st, BENCH + Vector3(i - 2, 1.07, 0), StrayCases.packed(world, i))
	if names.visible:
		for side: int in [-1, 1]:
			var post := BENCH + Vector3(side * 2.3, 1, -0.42)
			UmbraCamp._tube(st, post, post + Vector3.UP * 2.6, Vector2.ONE * 0.065, GOLD)
		_board(st, names, BENCH + Vector3(0, 3.65, -0.3), NAMES)
	things = UmbraCamp._finish(self, st, "Keepsakes")

func _keepsake(st: SurfaceTool, p: Vector3, i: int) -> void:
	match i:
		0: # Snow globe
			UmbraCamp._tube(st, p, p + Vector3.UP * 0.25, Vector2.ONE * 0.39, INK)
			AiringCupboardProps.lump(st, p + Vector3.UP * 0.61, Vector3.ONE * 0.92, MINT, 1.0)
			UmbraCamp._tube(st, p + Vector3(-0.15, 0.78, 0.3), p + Vector3(-0.15, 0.78, 0.44), Vector2.ONE * 0.12, CREAM)
		1:
			AiringCupboardProps.lump(st, p + Vector3(-0.14, 0.68, 0), Vector3(0.46, 1.4, 0.43), CORAL, 0.45)
			AiringCupboardProps.lump(st, p + Vector3(0.06, 0.21, 0), Vector3(0.82, 0.44, 0.5), CORAL)
			UmbraCamp._tube(st, p + Vector3(-0.14, 1.19, 0), p + Vector3(-0.14, 1.42, 0), Vector2.ONE * 0.3, CREAM)
		2:
			UmbraCamp._tube(st, p, p + Vector3.UP * 0.24, Vector2.ONE * 0.33, INK)
			UmbraCamp._tube(st, p, p + Vector3.UP * 0.82, Vector2.ONE * 0.105, GOLD)
			AiringCupboardProps.lump(st, p + Vector3.UP * 0.94, Vector3(0.87, 0.73, 0.76), GOLD)
			UmbraCamp._tube(st, p + Vector3.UP * 1.19, p + Vector3.UP * 1.34, Vector2.ONE * 0.48, GOLD)
		3:
			AiringCupboardProps.lump(st, p + Vector3.UP * 0.38, Vector3(0.74, 0.82, 0.77), Color("#c290ff"), 0.95)
			UmbraCamp._tube(st, p + Vector3(0, 0.3, 0), p + Vector3(0.47, 0.72, 0), Vector2.ONE * 0.12, CREAM)
			UmbraCamp._tube(st, p + Vector3.UP * 0.7, p + Vector3.UP * 0.86, Vector2.ONE * 0.27, INK)
		4:
			AiringCupboardProps.lump(st, p + Vector3.UP * 0.84, Vector3(0.63, 1.68, 0.61), CREAM, 1.0)
			UmbraCamp._tube(st, p + Vector3.UP * 0.92, p + Vector3(0, 0.92, 0.32), Vector2.ONE * 0.19, INK)
			for side: int in [-1, 1]:
				UmbraCamp._panel(st, p + Vector3(side * 0.29, 0.35, 0), Vector2(0.25, 0.73), 0.22, CORAL, Basis(Vector3.BACK, side * 0.37))

# Check the whole scattered prop after the seeded draws, in trolley coordinates.
static func clear(box: AABB) -> bool:
	var place := Transform3D(Basis(Vector3.UP, PI / 4), StrayCases.AT)
	return not AABB(Vector3(-6.65, -1, -0.9), Vector3(8.15, 6, 1.9)).intersects(place.inverse() * box)

static func away(prop: Dictionary) -> bool:
	var size := Vector3(ZoneScatter.RECIPES[prop.kind][1]) / ZoneScatter.PARTS
	return clear(ZoneScatter.transform_of(prop, ZoneScatter.MOON_GRID_SIZE) * AABB(-size * 0.5, size))
