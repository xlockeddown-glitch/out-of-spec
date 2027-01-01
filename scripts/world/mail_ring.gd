class_name MailRing
extends Node3D
## The stones in front of the Quiet House where Winifred's mail comes down (slice 1198). Flat, without
## a solid, and on ground that QuietHouseDoor already keeps free. Everything comes from GameState.
## Sizes are [PLACEHOLDER].

const CREAM := Color("#fff3dc")
const STONE := Color("#efe3d2")
const STONE_SHADE := Color("#dccbb6")
const RED := Color("#d9634f")
const YELLOW := Color("#f2c14e")
const BRASS := Color("#d8a24a")
const BLUE := Color("#6f9fc0")
const INK := Color("#47303a")
const SKY := Color("#f7d3b4")
const HILL := Color("#e3a383")
const DUST := Color("#e9bd97")
const SACK := Color("#b98a5e")
const MAIL := Color("#5f8fb3")
const MAIL_DARK := Color("#44708f")
const WOOD := Color("#935435")
const RADIUS := 1.15
const STONES := 14
const PETALS := 8
const FALL_FROM := 9.0
const FALL_S := 1.1
## The way she flies: along the front of the house, like the picture on the page.
const ALONG := Vector2(0.7071, -0.7071)

## Whether this player watches the ring, as the host last answered.
var watching := false
var _was_taken := false
var _stones: Node3D
var _bag: MeshInstance3D
var _sack: MeshInstance3D
var _off := 0
var _day := -1
var _look := "none"
var _stage := ""
var _fall: Tween


static func build() -> MailRing:
	var root := MailRing.new()
	root.name = "MailRing"
	return root


func _ready() -> void:
	_stones = Node3D.new()
	_stones.name = "Stones"
	add_child(_stones)
	var middle := ClaimPatch.ground(MailDropQuest.RING_AT)
	_bag = RoundKit.node(self, "Mailbag", "mail_bag", _mailbag, middle + Vector3(0.05, 0.1, 0.05), Vector3(0, 45 - 18, 0))
	_sack = RoundKit.node(self, "Sandbag", "mail_sandbag", _sandbag, middle, Vector3(0, 25, 0))
	_sign()
	FarmCommands.answered.connect(_answered)
	GameState.side_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	GameState.farm_loaded.connect(_loaded)
	GameClock.day_started.connect(_new_day.unbind(1))
	GameClock.guest_time_shown.connect(_new_day)  # A guest gets no day_started.
	_loaded()


func _answered(action: StringName, arguments: Array, answer: Variant) -> void:
	if action == &"side_step" and arguments[0] == MailDropQuest.ID and arguments[1] == "serve":
		watching = answer.ok


func _loaded() -> void:
	watching = false
	_stage = GameState.side_state[MailDropQuest.ID].stage
	_off = MailDropQuest.sandbag(GameState.side_state[MailDropQuest.ID])
	refresh()


func _new_day() -> void:
	if _day != GameClock.get_day_index():
		refresh()


func refresh() -> void:
	var row: Dictionary = GameState.side_state[MailDropQuest.ID]
	visible = row.stage != ""
	var taken: bool = row.found & (1 << MailDropQuest.PLAYER) != 0
	if _was_taken and not taken:
		watching = false
	_was_taken = taken
	var look: String = row.pick if row.stage == "kept" else "plain"
	if look != _look:
		_look = look
		_lay(look)
	_day = GameClock.get_day_index()
	_bag.visible = MailDropQuest.mail_in_ring(row, _day)
	if row.stage == "landed" and _stage == "set":
		_drop(_bag, ClaimPatch.ground(MailDropQuest.RING_AT) + Vector3(0.05, 0.1, 0.05))
	_stage = row.stage
	var off := MailDropQuest.sandbag(row)
	_sack.visible = off != 0
	if off != 0:
		var rest := ClaimPatch.ground(MailDropQuest.RING_AT + ALONG * near(off))
		if off != _off:
			_drop(_sack, rest)
		elif not is_dropping():
			_sack.position = rest
	_off = off


## The true distance is out of sight, so the sandbag lies close by, on the right side of the ring. One that
## went further past it lies further away. The sign has the first two meters on that side.
static func near(off: int) -> float:
	return 2.7 + minf(off, 80) * 0.01 if off > 0 else -1.9 + maxf(off, -50) * 0.012


func is_dropping() -> bool:
	return _fall != null and _fall.is_running()


## A bag comes in at a slant, lands, and squashes a little.
func _drop(bag: Node3D, rest: Vector3) -> void:
	if _fall:
		_fall.kill()
	bag.scale = Vector3.ONE
	bag.position = rest
	if GameSettings.reduced_effects():
		return
	bag.position += Vector3(-ALONG.x * 0.7, 1, -ALONG.y * 0.7) * FALL_FROM
	_fall = create_tween()
	_fall.tween_property(bag, "position:x", rest.x, FALL_S)
	_fall.parallel().tween_property(bag, "position:z", rest.z, FALL_S)
	_fall.parallel().tween_property(bag, "position:y", rest.y, FALL_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall.tween_property(bag, "scale", Vector3(1.25, 0.6, 1.25), 0.08)
	_fall.tween_property(bag, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _lay(look: String) -> void:
	for child: Node in _stones.get_children():
		_stones.remove_child(child)
		child.queue_free()
	if look == "daisy":
		for i: int in PETALS:
			_stone("petal", i, TAU * i / PETALS, RADIUS * 0.68, CREAM, Vector3(0.84, 0.2, 0.44))
		_stone("heart", 0, 0.0, 0.0, YELLOW, Vector3(0.98, 0.22, 0.98))
		return
	for i: int in STONES:
		var tint := (RED if i % 2 == 0 else CREAM) if look == "ring" else (STONE if i % 3 != 1 else STONE_SHADE)
		var wide := 0.4 + 0.07 * sin(i * 2.4)
		_stone(look, i, TAU * i / STONES, RADIUS, tint, Vector3(wide, 0.22 + 0.04 * cos(i * 1.7), wide * 1.15))


## Every stone lies on its own bit of ground. Its long side points at the middle.
func _stone(kind: String, i: int, turn: float, out: float, tint: Color, size: Vector3) -> void:
	var at := MailDropQuest.RING_AT + Vector2.from_angle(turn) * out
	var mesh := func(k: RoundKit) -> void: k.ball(size, tint, Vector3.ZERO, Vector3.ZERO, 14)
	RoundKit.node(_stones, "Stone%d" % i, "mail_stone_%s_%d" % [kind, i], mesh, ClaimPatch.ground(at) + Vector3.UP * size.y * 0.22, Vector3(0, -rad_to_deg(turn), 0))


func _mailbag(k: RoundKit) -> void:
	k.lathe([Vector2(0, 0), Vector2(0.3, 0), Vector2(0.4, 0.1), Vector2(0.41, 0.26), Vector2(0.3, 0.45), Vector2(0.13, 0.54),
		Vector2(0.11, 0.58), Vector2(0.2, 0.69), Vector2(0.0, 0.66)], [MAIL_DARK, MAIL_DARK, MAIL, MAIL, MAIL, MAIL, MAIL, MAIL_DARK, MAIL_DARK], Vector3.ZERO, Vector3.ZERO, 18)
	k.ring(0.13, 0.035, BRASS, Vector3(0, 0.56, 0))
	# An envelope sewn on both sides, with a red seal.
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.32, 0.2, 0.05), CREAM, Vector3(0, 0.25, side * 0.395), Vector3(side * -0.08, 0, 0))
		k.ball(Vector3(0.09, 0.09, 0.04), RED, Vector3(0, 0.25, side * 0.425))


## A plump sack that fell over a little, tied with a cream cord, with a patch and some sand around it.
func _sandbag(k: RoundKit) -> void:
	k.ball(Vector3(1.0, 0.05, 0.86), DUST, Vector3(0, 0.01, 0), Vector3.ZERO, 18)
	k.lathe([Vector2(0, 0), Vector2(0.27, 0), Vector2(0.37, 0.09), Vector2(0.38, 0.22), Vector2(0.28, 0.38), Vector2(0.11, 0.46),
		Vector2(0.1, 0.5), Vector2(0.19, 0.61), Vector2(0.0, 0.58)], [WOOD, SACK, SACK, SACK, SACK, SACK, SACK, SACK, WOOD], Vector3.ZERO, Vector3(0, 0, -0.16), 18)
	k.ring(0.115, 0.035, CREAM, Vector3(0.077, 0.474, 0), Vector3(0, 0, -0.16))
	k.ball(Vector3(0.2, 0.2, 0.06), CREAM, Vector3(0.04, 0.22, 0.37))


func _sign() -> void:
	var at := MailDropQuest.RING_AT + Vector2(0.95, -1.45)
	var post := RoundKit.node(self, "Sign", "mail_sign", func(k: RoundKit) -> void:
		k.rod(Vector3.ZERO, Vector3(0, 1.0, 0), 0.05, WOOD, 10)
		k.ball(Vector3.ONE * 0.13, BRASS, Vector3(0, 1.04, 0))
		# The tape measure at the foot of the post.
		k.ball(Vector3(0.3, 0.3, 0.17), YELLOW, Vector3(-0.3, 0.14, -0.16))
		k.ball(Vector3(0.14, 0.14, 0.06), RED, Vector3(-0.3, 0.14, -0.24))
		k.box(Vector3(0.3, 0.025, 0.07), CREAM, Vector3(-0.05, 0.03, -0.16))
		k.box(Vector3(0.82, 0.36, 0.08), CREAM, Vector3(0, 0.78, -0.06))
		k.box(Vector3(0.9, 0.06, 0.1), WOOD, Vector3(0, 0.98, -0.06))
		k.box(Vector3(0.9, 0.06, 0.1), WOOD, Vector3(0, 0.58, -0.06)), ClaimPatch.ground(at), Vector3(0, -ClaimPatch.FACE_VIEW_DEG, 0))
	var words: Label3D = ClaimPatch.label(MailDropQuest.line("sign"), 60, 0.0045)
	words.position = Vector3(0, 0.78, -0.115)
	words.rotation.y = PI
	post.add_child(words)
