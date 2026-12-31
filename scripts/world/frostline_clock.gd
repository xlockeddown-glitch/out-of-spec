class_name FrostlineClock
extends RefCounted
## The base clock west of the board. Nothing already there moves. The mesh is the
## B Shift clock, and a card or a second clock is only what the ending keeps.

const Art := preload("res://scripts/world/airing_cupboard_art.gd")
const AT := Vector3(-8.5, 0.0, -8.6)
const PAIR := Vector3(-1.7, 0.0, 0.0)
const FACE_Y: float = 1.55

static func dress(hub: Node3D, in_reach: Callable) -> Clickable:
	var root := Node3D.new()
	root.name = "FrostlineClock"
	root.position = AT
	hub.add_child(root)
	var click := Clickable.new()
	click.name = "ClockClick"
	hub._clickable(click, AT + Vector3(0.0, 1.15, 0.0), Vector3(1.2, 2.1, 0.7), FrostlineClockQuest.hint(), "Read", in_reach)
	click.clicked.connect(func() -> void: _use(hub))
	var refresh := func() -> void:
		if is_instance_valid(root):
			show(root, _pick())
	GameState.side_changed.connect(refresh)
	root.tree_exiting.connect(func() -> void:
		if GameState.side_changed.is_connected(refresh):
			GameState.side_changed.disconnect(refresh))
	show(root, _pick())
	return click

static func show(root: Node3D, pick: String) -> void:
	for child: Node in root.get_children():
		root.remove_child(child)
		child.free()
	var shown: int = FrostlineClockQuest.received_min()
	var right: int = FrostlineClockQuest.true_min()
	_clock(root, Vector3(0.0, FACE_Y, 0.0), right if pick == "ahead" else shown, "Clock")
	if pick == "pair":
		_clock(root, PAIR + Vector3(0.0, FACE_Y, 0.0), right, "ClockB")
		_note(root, PAIR + Vector3(0.0, 0.92, -0.05), FrostlineClockQuest.kept_label("pair"))
	elif pick == "ahead" or pick == "heard":
		_note(root, Vector3(0.0, 0.92, -0.05), FrostlineClockQuest.kept_label(pick))

static func _pick() -> String:
	if not GameState.quest_state.has(FrostlineClockQuest.ID) or not QuestEngine.is_done(GameState, FrostlineClockQuest.ID):
		return ""
	return str(GameState.side_state[FrostlineClockQuest.ID].get("pick", ""))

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

static func _clock(root: Node3D, at: Vector3, minutes: int, node_name: String) -> void:
	var mount := TunnelLook.part(TunnelLook.box(Vector3(0.14, 1.92, 0.14)),
		at + Vector3(0.0, 0.96 - FACE_Y, -0.15), TunnelLook.flat_mat(MoonLook.STEEL))
	root.add_child(mount)
	RoundKit.node(root, node_name, "birthday_face", Art.clock, at)
	var hour: float = float(posmod(minutes, 24 * 60)) / 60.0
	for index: int in 2:
		var hand: MeshInstance3D = RoundKit.node(root, "Hand", "hour" + str(index), Art.hand.bind(index), at + Vector3(0.0, 0.0, 0.15))
		hand.rotation.z = -TAU * hour / (12.0 if index == 0 else 1.0)

static func _note(root: Node3D, at: Vector3, text: String) -> void:
	RoundKit.node(root, "Note", "shift_tea", Art.tea_board, at, Vector3(0.0, -90.0, 0.0))
	var label := MaybeYardProps.words(root, text, at + Vector3(0.0, 0.0, 0.036), Art.INK, 0.0018)
	label.width = 590.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
