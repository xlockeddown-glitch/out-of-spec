class_name HelperLine
extends Node3D
## Nettie's line with one button (slice 1133): a post with the button, and 16 more with a numbered joint
## box each. A green ribbon hangs on every joint known to be good, and the lamp stays where it was last
## clipped on, until Nettie charges it. What the button does in the end is there to see. Sizes and tints are [PLACEHOLDER].

const SIGN := "HELPER LINE"
const TALL_M: float = 1.3
const BOX_M: float = 1.02
const MINT := Color("#8fd6a4")
const SUN := Color("#ffe9a0")
const FLICKERS_PER_S: float = 5.0
## With the lanterns, one real light for so many posts keeps the ground between them lit at night.
const LIGHT_EVERY: int = 4

var posts: Array[Node3D] = []
var ribbons: Array[Node3D] = []
var lanterns: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []
var lamp: Node3D
var _shine: Node3D
var _mended: Node3D
var _bell: Node3D
var _red: Node3D
var _age: float = 0.0
var _steady: bool = true
var _pending: bool = false


func _ready() -> void:
	name = "HelperLine"
	var along: float = rad_to_deg(ButtonQuest.NEXT.angle())
	var start: Node3D = ClaimPatch._piece(self, "Button", ButtonQuest.spot(0), 0.0)
	RoundKit.node(start, "Post", "helper_line_button", _draw_button, Vector3.ZERO, Vector3(0, -135, 0))
	_bell = RoundKit.node(start, "Bell", "helper_line_bell", _draw_bell, Vector3(0, TALL_M, 0), Vector3(0, -135, 0))
	_red = RoundKit.node(start, "Stop", "helper_line_stop", _draw_stop, Vector3(0, TALL_M - 0.02, 0), Vector3(0, -135, 0))
	CuteLook.add_blob_shadow(start, Vector2(0.3, 0.3))
	for joint: int in range(1, ButtonQuest.joints() + 1):
		var post: Node3D = ClaimPatch._piece(self, "Joint%d" % joint, ButtonQuest.spot(joint), 0.0)
		RoundKit.node(post, "Post", "helper_line_post_%d" % (joint % 3), _draw_post.bind(joint % 3), Vector3.ZERO, Vector3(0, -135, 0))
		# The wire back to the post before it. The mesh runs along -X.
		RoundKit.node(post, "Wire", "helper_line_wire", _draw_wire.bind(ButtonQuest.NEXT.length()), Vector3.ZERO, Vector3(0, -along, 0))
		ribbons.append(RoundKit.node(post, "Ribbon", "helper_line_ribbon", _draw_ribbon, Vector3(0, 0.86, 0), Vector3(0, -135, 0)))
		lanterns.append(RoundKit.node(post, "Lantern", "helper_line_lantern", _draw_lantern, Vector3(0, TALL_M, 0)))
		CuteLook.add_blob_shadow(post, Vector2(0.2, 0.2))
		if joint % LIGHT_EVERY == 2:
			var light := OmniLight3D.new()
			light.light_color = SUN
			light.light_energy = 1.6
			light.omni_range = 5.0
			light.position = Vector3(ButtonQuest.NEXT.x * 0.5, TALL_M + 0.5, 0.3)
			light.visible = false
			post.add_child(light)
			_lights.append(light)
		var number := Label3D.new()
		number.text = str(joint)
		number.font_size = 48
		number.pixel_size = 0.0032
		number.modulate = TryoutCornerProps.INK
		number.outline_size = 0
		number.position = Vector3(0.088, BOX_M, 0.088)
		number.rotation_degrees.y = 45.0
		post.add_child(number)
		posts.append(post)
	lamp = RoundKit.node(self, "Lamp", "helper_line_lamp", _draw_lamp)
	_shine = RoundKit.node(lamp, "Shine", "helper_line_shine", _draw_shine)
	_mended = RoundKit.node(self, "Mended", "helper_line_mended", _draw_mended)
	var sign_label := ZoomLabel.new()
	sign_label.font_size = 44
	sign_label.pixel_size = 0.012
	ZoomLabel.dress(sign_label, TryoutCornerProps.CREAM)
	sign_label.add_to_group(ZoomLabel.GROUP)
	sign_label.text = SIGN
	sign_label.position = Vector3(0, TALL_M + 0.85, 0)
	start.add_child(sign_label)
	GameState.side_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	visible = ButtonQuest.is_up(GameState)
	set_process(visible)
	if not visible:
		return
	var row: Dictionary = ButtonQuest.row_of(GameState)
	var now: Array[int] = ButtonQuest.known(GameState)
	var searching: bool = row.stage in ["walk", "fix"]
	for nth: int in posts.size():
		ribbons[nth].visible = searching and nth + 1 < now[0]
		lanterns[nth].visible = row.pick == "lights"
	lamp.visible = ButtonQuest.lamp_at(GameState) > 0
	_steady = now[2] < now[0]
	if lamp.visible:
		lamp.position = ClaimPatch.ground(ButtonQuest.spot(now[2])) + Vector3(0, TALL_M, 0)
	_mended.visible = row.stage in ["count", "home", "chosen"]
	_mended.position = ClaimPatch.ground(ButtonQuest.spot(ButtonQuest.crossed(GameState))) + Vector3(0, BOX_M, 0)
	_bell.visible = row.pick == "bell"
	_red.visible = row.pick == "stop"
	_process(0.0)


## The lamp flickers past the crossed joint. With reduced effects it only stays dark there.
func _process(delta: float) -> void:
	_age += delta
	if lamp.visible:
		_shine.visible = _steady or (not GameSettings.reduced_effects() and sin(_age * TAU * FLICKERS_PER_S * 0.5) + sin(_age * 9.7) > 0.3)
	var dark: bool = lanterns[0].visible and RoadLamps.glow_now()
	for light: OmniLight3D in _lights:
		light.visible = dark
	if _bell.visible:
		_bell.rotation.z = 0.05 * sin(_age * 1.6)


# --- What E does here -------------------------------------------------------------

func target() -> Dictionary:
	var stage: String = ButtonQuest.row_of(GameState).stage
	if not visible or stage not in ["walk", "fix"] or not CoopWalkers.on_foot() or not ButtonQuest.offered(GameState):
		return {}
	var foot: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	var joint: int = ButtonQuest.nearest(foot, ButtonQuest.REACH_M)
	if joint == 0 or stage == "fix" and joint != ButtonQuest.known(GameState)[0]:
		return {}
	return {"at": posts[joint - 1].position + Vector3.UP * BOX_M, "verb": ButtonQuest.line("verb_lamp" if stage == "walk" else "verb_fix", {"joint": SP811.integer(joint)}),
		"action": &"interact", "tryout": -1, "joint": joint if stage == "walk" else -joint}


func use(aimed: Dictionary) -> String:
	if _pending:
		return ""
	_pending = true
	var reply: Variant = await FarmCommands.request(&"side_answer", [ButtonQuest.ID, float(aimed.joint)])
	_pending = false
	return WellUI.said_by(reply)


# --- How it looks -------------------------------------------------------------------

static func _stem(kit: RoundKit, tint: Color) -> void:
	kit.lathe([Vector2(0.15, 0), Vector2(0.155, 0.03), Vector2(0.09, 0.075), Vector2(0.052, 0.12), Vector2(0.046, TALL_M * 0.6), Vector2(0.05, TALL_M - 0.06), Vector2(0.07, TALL_M - 0.035), Vector2(0.062, TALL_M), Vector2(0.0, TALL_M + 0.02)] as Array[Vector2],
		[TryoutCornerProps.WOOD_DARK, TryoutCornerProps.WOOD_DARK, TryoutCornerProps.WOOD, TryoutCornerProps.WOOD, TryoutCornerProps.WOOD_LIT, tint, tint, tint, tint] as Array[Color], Vector3.ZERO, Vector3.ZERO, 14)


## A post with the joint's round box on its front, which is -Z.
static func _draw_post(kit: RoundKit, kind: int) -> void:
	var tint: Color = [TryoutCornerProps.TEAL, TryoutCornerProps.CORAL, TryoutCornerProps.GOLD][kind]
	_stem(kit, tint)
	kit.box(Vector3(0.25, 0.22, 0.14), TryoutCornerProps.CREAM, Vector3(0, BOX_M, -0.05), Vector3.ZERO, 0.07, 0.03)
	kit.ring(0.105, 0.014, tint, Vector3(0, BOX_M, -0.117), Vector3(90, 0, 0), 24)
	for side: float in [-1.0, 1.0]:
		kit.can(0.03, 0.024, 0.045, TryoutCornerProps.INK, Vector3(side * 0.12, BOX_M, -0.03), Vector3(0, 0, -90 * side), 12)
		kit.ball(Vector3.ONE * 0.02, TryoutCornerProps.GOLD, Vector3(side * 0.095, BOX_M + 0.082, -0.115), Vector3.ZERO, 8)


## Two wires wound about each other, hanging a little between two posts.
static func _draw_wire(kit: RoundKit, long: float) -> void:
	for which: int in 2:
		var path: Array[Vector3] = []
		for i: int in 25:
			var t: float = i / 24.0
			var round_it: float = t * TAU * 3.0 + which * PI
			var ends: float = sin(t * PI)
			path.append(Vector3(-t * long, BOX_M - 0.16 * ends + 0.016 * sin(round_it), 0.016 * cos(round_it)))
		kit.tube(path, 0.011, TryoutCornerProps.CORAL if which else TryoutCornerProps.TEAL_DARK, 6)


static func _draw_ribbon(kit: RoundKit) -> void:
	kit.ring(0.058, 0.022, MINT, Vector3.ZERO, Vector3.ZERO, 16)
	kit.ball(Vector3(0.06, 0.05, 0.05), MINT.darkened(0.1), Vector3(0, 0, -0.07), Vector3.ZERO, 12)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.12, 0.075, 0.04), MINT, Vector3(side * 0.075, 0.018, -0.07), Vector3(0, 0, side * 18), 14)
		kit.leaf(0.19, 0.065, MINT.lightened(0.12), Vector3(side * 0.02, -0.01, -0.075), Vector3(0, 0, 180 + side * 20))


static func _draw_lamp(kit: RoundKit) -> void:
	kit.can(0.05, 0.065, 0.05, TryoutCornerProps.INK, Vector3(0, 0.01, 0), Vector3.ZERO, 16)
	kit.ring(0.062, 0.012, TryoutCornerProps.GOLD, Vector3(0, 0.065, 0), Vector3.ZERO, 20)
	kit.ball(Vector3(0.17, 0.2, 0.17), Color("#cfe3e6"), Vector3(0, 0.16, 0), Vector3.ZERO, 18, RoundKit.GLASS)
	kit.tube([Vector3(-0.02, 0.08, 0), Vector3(-0.03, 0.16, 0), Vector3(0, 0.19, 0), Vector3(0.03, 0.16, 0), Vector3(0.02, 0.08, 0)] as Array[Vector3], 0.006, TryoutCornerProps.GOLD, 6)
	for side: float in [-1.0, 1.0]:
		kit.tube(RoundKit.curve([Vector3(side * 0.05, 0.03, -0.01), Vector3(side * 0.12, -0.04, -0.05), Vector3(side * 0.09, -0.19, -0.1)] as Array[Vector3], 4), 0.01, TryoutCornerProps.CORAL if side > 0 else TryoutCornerProps.TEAL_DARK, 6)


static func _draw_shine(kit: RoundKit) -> void:
	kit.ball(Vector3(0.19, 0.22, 0.19), SUN, Vector3(0, 0.16, 0), Vector3.ZERO, 18, RoundKit.GLOW)
	for i: int in 8:
		var way := Vector3.UP.rotated(Vector3.BACK, i * TAU / 8)
		kit.rod(Vector3(0, 0.16, 0) + way * 0.16, Vector3(0, 0.16, 0) + way * 0.215, 0.009, SUN, 6, RoundKit.GLOW)


static func _draw_lantern(kit: RoundKit) -> void:
	kit.can(0.065, 0.065, 0.03, TryoutCornerProps.INK, Vector3(0, 0.005, 0), Vector3.ZERO, 16)
	kit.ball(Vector3(0.19, 0.23, 0.19), SUN, Vector3(0, 0.13, 0), Vector3.ZERO, 18, RoundKit.GLOW)
	for i: int in 3:
		kit.ring(0.094 - absf(i - 1) * 0.014, 0.008, TryoutCornerProps.CORAL, Vector3(0, 0.07 + i * 0.06, 0), Vector3.ZERO, 20)
	kit.lathe([Vector2(0.075, 0.0), Vector2(0.07, 0.025), Vector2(0.03, 0.045), Vector2(0.0, 0.05)] as Array[Vector2], [TryoutCornerProps.TEAL] as Array[Color], Vector3(0, 0.225, 0), Vector3.ZERO, 16)


## A gold cuff around the joint that was crossed, so the place stays easy to find.
static func _draw_mended(kit: RoundKit) -> void:
	kit.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, -135, 0))
	kit.ring(0.155, 0.02, TryoutCornerProps.GOLD, Vector3(0, 0, -0.05), Vector3(90, 0, 0), 30)
	kit.ball(Vector3(0.07, 0.07, 0.03), TryoutCornerProps.GOLD, Vector3(0, 0.155, -0.06), Vector3.ZERO, 12)
	kit.frame = Transform3D.IDENTITY


static func _draw_button(kit: RoundKit) -> void:
	_stem(kit, TryoutCornerProps.TEAL)
	kit.box(Vector3(0.36, 0.34, 0.17), TryoutCornerProps.TEAL, Vector3(0, BOX_M, -0.06), Vector3.ZERO, 0.09, 0.04)
	kit.box(Vector3(0.29, 0.27, 0.02), TryoutCornerProps.CREAM, Vector3(0, BOX_M, -0.145), Vector3.ZERO, 0.07, 0.008)
	kit.ring(0.082, 0.018, TryoutCornerProps.GOLD, Vector3(0, BOX_M, -0.155), Vector3(90, 0, 0), 28)
	kit.ball(Vector3(0.14, 0.14, 0.085), TryoutCornerProps.CORAL, Vector3(0, BOX_M, -0.16), Vector3.ZERO, 22)
	kit.ball(Vector3(0.04, 0.022, 0.014), Color("#ffe3dc"), Vector3(0.024, BOX_M + 0.03, -0.198), Vector3(0, 0, -30), 10)
	# A little roof against the dust.
	kit.box(Vector3(0.44, 0.045, 0.3), TryoutCornerProps.WOOD_LIT, Vector3(0, BOX_M + 0.215, -0.08), Vector3(-10, 0, 0), 0.06, 0.02)


static func _draw_bell(kit: RoundKit) -> void:
	kit.tube(RoundKit.curve([Vector3(0, 0, 0), Vector3(0, 0.34, 0), Vector3(-0.1, 0.42, 0), Vector3(-0.2, 0.36, 0)] as Array[Vector3], 5), 0.018, TryoutCornerProps.INK, 8)
	kit.lathe([Vector2(0.105, 0), Vector2(0.112, 0.012), Vector2(0.088, 0.04), Vector2(0.07, 0.1), Vector2(0.05, 0.145), Vector2(0.0, 0.165)] as Array[Vector2], [TryoutCornerProps.GOLD] as Array[Color], Vector3(-0.2, 0.17, 0), Vector3.ZERO, 22)
	kit.ball(Vector3.ONE * 0.045, TryoutCornerProps.WOOD_DARK, Vector3(-0.2, 0.16, 0), Vector3.ZERO, 12)
	kit.rod(Vector3(-0.2, 0.15, 0), Vector3(-0.2, 0.02, 0), 0.006, TryoutCornerProps.CORAL, 6)


## A big red hand that says stop.
static func _draw_stop(kit: RoundKit) -> void:
	kit.rod(Vector3.ZERO, Vector3(0, 0.18, 0), 0.02, TryoutCornerProps.INK, 10)
	kit.can(0.17, 0.17, 0.035, TryoutCornerProps.CREAM, Vector3(0, 0.34, 0.01), Vector3(-90, 0, 0), 30)
	kit.can(0.148, 0.148, 0.035, TryoutCornerProps.CORAL, Vector3(0, 0.34, -0.005), Vector3(-90, 0, 0), 30)
	kit.ball(Vector3(0.11, 0.11, 0.03), TryoutCornerProps.PAPER, Vector3(0, 0.305, -0.045), Vector3.ZERO, 14)
	for i: int in 4:
		kit.rod(Vector3(-0.039 + i * 0.026, 0.32, -0.048), Vector3(-0.045 + i * 0.03, 0.415 - absf(i - 1.5) * 0.012, -0.048), 0.0125, TryoutCornerProps.PAPER, 8)
	kit.rod(Vector3(0.04, 0.3, -0.048), Vector3(0.085, 0.345, -0.048), 0.0125, TryoutCornerProps.PAPER, 8)
