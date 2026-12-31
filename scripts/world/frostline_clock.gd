class_name FrostlineClock
extends RefCounted
## The radio clock west of the board, facing the walk up from the dock.
const Paint := preload("res://scripts/world/frostline_props.gd")
const HANDWRITING := preload("res://assets/fonts/patrickhand/PatrickHand-Regular.ttf")
const AT := Vector3(-13.8, 0.0, -9.6)
const PAIR := Vector3(-2.45, 0.0, -0.45)
const FACE_Y: float = 2.7
const FRONT := Vector3(90, 0, 0)
const INK := Color8(31, 40, 65)
const PAPER := Color8(255, 239, 195)
const SIGN: String = "BASE CLOCK"


static func dress(hub: Node3D, in_reach: Callable) -> Clickable:
	var root := Node3D.new()
	root.name = "FrostlineClock"
	root.position = AT
	root.rotation_degrees.y = 45.0
	hub.add_child(root)
	hub.add_child(hub._label(SIGN, AT + Vector3.UP * 4.3))
	var click := Clickable.new()
	click.name = "ClockClick"
	hub._clickable(click, AT + Vector3.UP * 2.0, Vector3(2.3, 3.9, 1.1), FrostlineClockQuest.hint(), "Read", in_reach)
	click.rotation = root.rotation
	click.clicked.connect(func() -> void: _use(hub))
	# Both dials lead to the same page and share one prompt.
	var sister := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.85, 3.0, 1.1)
	sister.shape = box
	sister.position = PAIR + Vector3.DOWN * 0.45
	click.add_child(sister)
	var refresh := func() -> void:
		if is_instance_valid(root):
			var pick := _pick()
			sister.disabled = pick != "pair"
			show(root, pick)
	GameState.side_changed.connect(refresh)
	root.tree_exiting.connect(func() -> void:
		if GameState.side_changed.is_connected(refresh):
			GameState.side_changed.disconnect(refresh))
	refresh.call()
	return click


static func show(root: Node3D, pick: String) -> void:
	for child: Node in root.get_children():
		root.remove_child(child)
		child.free()
	var shown: int = FrostlineClockQuest.received_min()
	var right: int = FrostlineClockQuest.true_min()
	_clock(root, "Clock", Vector3.ZERO, right if pick == "ahead" else shown, 1.0)
	if pick == "pair":
		_clock(root, "ClockB", PAIR, right, 0.78)
	if pick in FrostlineClockQuest.PICKS:
		_note(root, pick)


static func _pick(farm: Node = GameState) -> String:
	# The choice is already saved when side_changed fires, before the reward is paid.
	return str(farm.side_state.get(FrostlineClockQuest.ID, {}).get("pick", ""))


static func _use(hub: Node3D) -> void:
	if not is_instance_valid(hub):
		return
	var walker: Variant = hub.get("walker")
	if not walker is Node3D:
		return
	var at: Vector3 = (walker as Node3D).global_position
	if Vector2(at.x - AT.x, at.z - AT.z).length() > PhobosHub.REACH_M:
		hub._toast(Shuttle.text("hub_too_far"))
		return
	FrostlineClockQuest.open_clock(hub)


static func _clock(root: Node3D, node_name: String, at: Vector3, minutes: int, factor: float) -> void:
	var post := RoundKit.node(root, node_name, "frostline_post", _post, at)
	post.scale = Vector3.ONE * factor
	var dial := RoundKit.node(post, "Dial", "frostline_dial", _dial, Vector3.UP * FACE_Y, Vector3(-24, 0, 0))
	# The short hand advances between hour marks. Both turn clockwise around the same pin.
	var hour := RoundKit.node(dial, "Hour", "frostline_hour", _hand.bind(true), Vector3.BACK * 0.335)
	var minute := RoundKit.node(dial, "Minute", "frostline_minute", _hand.bind(false), Vector3.BACK * 0.405)
	hour.rotation.z = -TAU * posmod(minutes, 720) / 720.0
	minute.rotation.z = -TAU * posmod(minutes, 60) / 60.0


static func _post(k: RoundKit) -> void:
	k.can(0.68, 0.65, 0.23, Paint.SLATE_DEEP, Vector3.ZERO, Vector3.ZERO, 24)
	k.can(0.56, 0.39, 0.31, Paint.SLATE, Vector3.UP * 0.19)
	k.can(0.35, 0.31, 1.73, Paint.TEAL, Vector3.UP * 0.39)
	for y: float in [0.42, 1.48]:
		k.can(0.41, 0.41, 0.15, Paint.AMBER, Vector3.UP * y)
	k.ball(Vector3(0.91, 0.3, 0.64), FrostKit.SNOW, Vector3(-0.38, 0.12, 0.28))
	k.ball(Vector3(0.61, 0.23, 0.51), FrostKit.SNOW, Vector3(0.47, 0.08, 0.22))
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3.ONE * 0.075, Paint.STEEL, Vector3(side * 0.22, 0.49, 0.34))
	# Radio speaker set into the post.
	k.box(Vector3(0.46, 0.57, 0.12), Paint.SLATE_DEEP, Vector3(0, 1.02, 0.32), Vector3.ZERO, 0.05)
	for i: int in 3:
		k.box(Vector3(0.31, 0.045, 0.035), INK, Vector3(0, 0.87 + i * 0.09, 0.39))
	k.ball(Vector3(0.095, 0.095, 0.06), Paint.LAMP, Vector3(0, 1.18, 0.39), Vector3.ZERO, 10, RoundKit.GLOW)
	# A hooded work light on a curved bracket.
	k.tube(RoundKit.curve([Vector3(0.25, 1.4, 0), Vector3(0.97, 1.57, 0),
		Vector3(1.34, 1.55, 0), Vector3(1.42, 1.35, 0)]), 0.065, Paint.SLATE_DEEP)
	var lamp := Vector3(1.42, 1.12, 0)
	k.ball(Vector3(0.4, 0.55, 0.4), Paint.LAMP, lamp, Vector3.ZERO, 16, RoundKit.GLOW)
	k.can(0.32, 0.13, 0.2, Paint.AMBER, lamp + Vector3.UP * 0.14)
	k.can(0.15, 0.2, 0.09, Paint.SLATE_DEEP, lamp - Vector3.UP * 0.23)


static func _dial(k: RoundKit) -> void:
	k.can(1.16, 1.16, 0.55, Paint.SLATE_DEEP, Vector3.FORWARD * 0.36, FRONT, 40, 0.13)
	k.ring(1.045, 0.118, Paint.TEAL, Vector3.BACK * 0.15, FRONT, 40)
	k.ring(0.951, 0.057, Paint.AMBER, Vector3.BACK * 0.23, FRONT, 40)
	k.can(0.93, 0.93, 0.09, PAPER, Vector3.BACK * 0.155, FRONT, 40)
	for i: int in 12:
		k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 0, i * 30))
		var quarter := i % 3 == 0
		var size := Vector3(0.105, 0.2, 0.04) if quarter else Vector3(0.072, 0.12, 0.04)
		k.box(size, INK, Vector3(0, 0.78 if quarter else 0.81, 0.26))
		if quarter:
			k.ball(Vector3.ONE * 0.076, Paint.CREAM, Vector3(0, 1.06, 0.243))
	k.frame = Transform3D.IDENTITY
	k.can(0.14, 0.14, 0.17, INK, Vector3.BACK * 0.31, FRONT)
	k.ball(Vector3(0.2, 0.2, 0.1), Paint.AMBER, Vector3.BACK * 0.48)
	# A telescoping aerial and a drift caught on the upper rim.
	var tip := Vector3(1.14, 1.51, -0.1)
	k.rod(Vector3(0.63, 0.74, -0.1), tip, 0.042, Paint.SLATE_DEEP)
	k.rod(Vector3(0.63, 0.74, -0.1), Vector3(0.85, 1.07, -0.1), 0.085, Paint.AMBER)
	k.ball(Vector3.ONE * 0.23, Paint.RED, tip)
	k.ball(Vector3(1.35, 0.43, 0.69), FrostKit.SNOW, Vector3(-0.16, 1.06, -0.04), Vector3(0, 0, 8), 20)
	k.ball(Vector3(0.56, 0.31, 0.6), FrostKit.SNOW, Vector3(-0.69, 0.88, -0.01), Vector3(0, 0, 37))


static func _hand(k: RoundKit, short: bool) -> void:
	var length := 0.49 if short else 0.69
	var width := 0.155 if short else 0.102
	var tint := INK if short else Paint.RED
	k.box(Vector3(width, length, 0.06), tint, Vector3.UP * length * 0.5)
	k.ball(Vector3(width, width, 0.06), tint, Vector3.UP * length)


static func _note(root: Node3D, pick: String) -> void:
	var at := PAIR + Vector3.DOWN * 0.18 if pick == "pair" else Vector3.ZERO
	var note := RoundKit.node(root, "Note", "frostline_note", _paper, at + Vector3(0, 0.94, 0.73), Vector3(-29, 0, -4))
	if pick == "pair":
		note.scale = Vector3.ONE * 0.87
	var text := FrostlineClockQuest.kept_label(pick)
	var label := MaybeYardProps.words(note, text, Vector3(0, -0.035, 0.06), INK, 0.0048)
	label.name = "Writing"
	label.font = HANDWRITING
	label.width = 384
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func _paper(k: RoundKit) -> void:
	k.box(Vector3(2.18, 0.14, 1.02), Paint.WOOD, Vector3.FORWARD * 0.06, FRONT, 0.08)
	k.box(Vector3(2.07, 0.04, 0.94), PAPER, Vector3.BACK * 0.025, FRONT, 0.04)
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3.ONE * 0.15, Paint.RED, Vector3(side * 0.91, 0.35, 0.08))
