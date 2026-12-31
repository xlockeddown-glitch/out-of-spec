class_name JigCardUI
extends PanelContainer
## One calibration proposal on the robots panel (JigProposal): what the robot read, against
## what, and its verdict. It prints the figures and leaves the checking to the reader: no
## acceptance limit, and no word on whether the verdict is right.
## The buttons are RobotsUI's rows, so its focus handling finds them.

const TEXT: Color = Color(0.85, 0.95, 0.88)
const DIM: Color = Color(0.6, 0.68, 0.63)
const TEAL: Color = Color("38E1C6")


## Settling trace: the robot's looks from the hookup to the reading, joined up, with the zero
## line. A reading keeps its sign all the way, so the zero line is the bottom edge or the top.
class Trace:
	extends Control
	var points: Array = []

	func _init(of_points: Array) -> void:
		points = of_points
		custom_minimum_size = Vector2(0, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var last: float = float(points[-1]) if not points.is_empty() else 0.0
		var zero_y: float = 4.0 if last < 0.0 else size.y - 4.0
		draw_line(Vector2(0, zero_y), Vector2(size.x, zero_y), DIM, 1.0)
		if last == 0.0:
			return
		var line := PackedVector2Array()
		for i: int in points.size():
			line.append(Vector2(4.0 + (size.x - 8.0) * i / (points.size() - 1), zero_y - (size.y - 8.0) * float(points[i]) / absf(last)))
		draw_polyline(line, TEAL, 2.0, true)
		for at: Vector2 in line:
			draw_circle(at, 3.0, TEAL)


static func make(farm: Node, proposal: Dictionary) -> JigCardUI:
	var card := JigCardUI.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.11, 0.1, 1)
	style.border_color = TEAL
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	card.add_theme_stylebox_override(&"panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 0)
	card.add_child(column)
	var rows: Array[String] = lines(farm, proposal)
	column.add_child(PlanBoardUI._label(rows[0], TEAL, 20))
	for i: int in range(1, rows.size() - 1):
		column.add_child(PlanBoardUI._label(rows[i], TEXT, 18))
	column.add_child(Trace.new(proposal["trace"]))
	column.add_child(PlanBoardUI._label(rows[-1], TEAL, 20))
	return card


## The card's text, top to bottom. The verdict is last.
static func lines(farm: Node, proposal: Dictionary) -> Array[String]:
	var unit: DriftingSensor = farm.get_sensor(proposal["target"])
	var decimals: int = proposal["decimals"]
	var looks: PackedStringArray = []
	for point: float in proposal["trace"]:
		looks.append(SP811.number(point, decimals))
	var rows: Array[String] = [
		"PROPOSAL %s: %s, %s" % [SP811.integer(proposal["number"]), farm.instrument_name(proposal["target"], true), unit.quantity_name()],
		"As-found: %s      MPE: ±%s" % [unit.format_value(proposal["as_found"], decimals),
			unit.format_value(proposal["mpe"], decimals).trim_prefix("+")],
		"Expanded uncertainty U: %s (k = %s)" % [unit.format_value(proposal["expanded_uncertainty"], decimals).trim_prefix("+"),
			SP811.number(proposal["k"], 0)],
		"Standard: " + JigProposal.standard_text(farm, proposal),
		"Readings on day %s, first to last after the hookup: %s" % [SP811.integer(floori(proposal["read_at"]) + 1), ",  ".join(looks)],
		"%s says: %s" % [JigProposal.grade_name(3 if proposal.has("look") else 2), str(proposal["verdict"]).to_upper()],
	]
	# Why the review plan brings this one, not what to think of it.
	if proposal.has("look"):
		rows.insert(1, JigProposal.line("plan_card/" + str(proposal["look"])))
	return rows
