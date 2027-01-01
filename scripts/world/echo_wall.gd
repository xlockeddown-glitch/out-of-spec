class_name EchoWall
extends MeshInstance3D

const TURN := Vector3(55, 26, 0)
const TIN := Color("#a0d9ed")
const LIP := Color("#ffdf88")
const BASALT := Color("#604458")
const DARK := Color("#120e20")
var names := Label3D.new()

func _ready() -> void:
	name = "EchoWall"
	position = EchoHoles.site() + Vector3.FORWARD
	var board := Label3D.new()
	for label: Label3D in [board, names]:
		add_child(label)
		label.rotation_degrees = Vector3(-35, 45, 0)
		label.font_size = 54
		label.outline_size = 12
		label.modulate = LIP
		BoardWords.over([label])
	board.position = Vector3(-0.42, 2.13, 0)
	board.text = "SHOUT HERE"
	board.pixel_size = 0.0068
	names.position = Vector3(2.62, 3.32, -0.42)
	GameState.echo_changed.connect(refresh)
	# Names change with the loadouts, and a twin's "(3)" tag with who is here. These outlive the wall.
	GameState.loadouts_changed.connect(refresh)
	CoopSession.player_joined.connect(_on_roster)
	CoopSession.player_left.connect(_on_roster)
	refresh()

func _on_roster(_player_id: String) -> void:
	refresh()

func _exit_tree() -> void:
	for roster: Signal in [CoopSession.player_joined, CoopSession.player_left]:
		if roster.is_connected(_on_roster):
			roster.disconnect(_on_roster)

func refresh() -> void:
	var count: int = EchoHoles.CHALK.filter(func(n: int) -> bool: return GameState.echo_total >= n).size()
	mesh = RoundKit.made("echo_%d" % count, _draw_wall.bind(count))
	names.visible = count == 5
	if names.visible:
		var rows: Dictionary = GameState.echo_charts
		var ids: Array = rows.keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return rows[a].total > rows[b].total or (rows[a].total == rows[b].total and a.naturalcasecmp_to(b) < 0))
		names.text = "MOST CHARTED"
		names.pixel_size = 0.0052
		for who: String in ids.slice(0, 3):
			var line := CoopUI.player_name(who)
			names.text += "\n" + line
			var width := ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, names.font_size).x
			names.pixel_size = minf(names.pixel_size, 1.95 / maxf(1, width))

static func _draw_wall(art: RoundKit, count: int) -> void:
	# The rim rolls back into a tapering, dark throat.
	art.lathe([Vector2(0.68, -0.48), Vector2(0.72, -0.22), Vector2(0.64, 0.02), Vector2(0.54, 0.11),
		Vector2(0.46, 0.07), Vector2(0.42, -0.04), Vector2(0.28, -0.35), Vector2(0, -0.45)],
		[BASALT, BASALT, Color("#bd7c66"), Color("#eaab7f"), BASALT, DARK, DARK, DARK],
		Vector3(-0.29, 1.02, -0.1), TURN, 24)
	var peg := Vector3(0.49, 1.48, -0.13)
	art.ball(Vector3.ONE * 0.16, LIP, peg, Vector3.ZERO, 8)
	art.tube([peg, Vector3(0.65, 1.29, 0.04), Vector3(0.62, 0.82, 0.09),
		Vector3(0.34, 0.82, 0.02), Vector3(0.34, 1.29, 0.02), peg], 0.032, LIP)
	art.lathe([Vector2(0.07, -0.32), Vector2(0.09, -0.09), Vector2(0.31, 0.14), Vector2(0.32, 0.19),
		Vector2(0.27, 0.2), Vector2(0.06, -0.08), Vector2(0, -0.19)],
		[TIN, TIN, LIP, LIP, LIP, Color("#497898"), DARK], Vector3(0.49, 0.8, 0.04), TURN, 18)
	# Little cave mice following one another along the rock.
	for i: int in count:
		var p := Vector3(0.99 + 0.45 * i, 0.81 + 0.09 * (i % 2), 0.06)
		var chalk: Color = SlabProp.PAINT[i]
		art.ball(Vector3(0.74, 1.29, 0.72), BASALT, p - Vector3(0, 0.2, 0.38), Vector3.ZERO, 9)
		art.ring(0.187, 0.031, chalk, p, TURN, 14, RoundKit.GLOW)
		for side: int in [-1, 1]:
			art.ball(Vector3(0.12, 0.14, 0.1), chalk, p + Vector3(0.12 * side, 0.17, -0.05), Vector3.ZERO, 6, RoundKit.GLOW)
			art.ball(Vector3.ONE * 0.065, chalk, p + Vector3(0.074 * side, 0, 0.07), Vector3.ZERO, 6, RoundKit.GLOW)
		art.tube([p + Vector3(0.17, -0.06, 0), p + Vector3(0.28, -0.13, 0.04),
			p + Vector3(0.32, -0.07, 0.07)], 0.024, chalk, 5, 0.75, RoundKit.GLOW)
