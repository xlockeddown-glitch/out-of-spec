extends MeshInstance3D

const Tall := preload("res://scripts/quest/footnote_quests.gd")
const SPEED: float = 6.0
const EASE_S: float = 0.24
const ARM_M: float = 2.45
const GRIP_M: float = 2.25
const RISE_M: float = 2.4
const STRIPES: int = 24
const REACH_RAD: float = 2.9

var hub: HullabalooHub
var riding: bool = false
## Where the handle's first corner was last drawn.
var drawn_at: Vector3
var _time: float = 0.0
var _start: Vector3
var _high: Vector3
var _end: Vector3
var _pick: String = "unset"
var _labels: Array[Label3D] = []
var _grip_at: int
var _grip := PackedVector3Array()
var _posed := PackedVector3Array()

static func wire(t: float) -> Vector3:
	return HullabalooTown.spot_in(Footnotes.LAUNCH.lerp(Footnotes.LANDING, t), GRIP_M + RISE_M * (1.0 - t))

func build(scene: HullabalooHub, town: HullabalooTown) -> void:
	hub = scene
	name = "ZipLine"
	process_priority = hub.process_priority + 10
	town.add_child(self)
	for i: int in 2:
		var top: Vector3 = wire(i) + Vector3.RIGHT * ARM_M
		var post := StaticBody3D.new()
		add_child(post)
		post.position = Vector3(top.x, 0, top.z)
		var cylinder := CylinderShape3D.new()
		cylinder.radius = 0.18
		cylinder.height = top.y + 0.2
		var hull := CollisionShape3D.new()
		hull.shape = cylinder
		hull.position.y = cylinder.height / 2
		post.add_child(hull)
	GameState.side_changed.connect(refresh.bind(GameState))
	refresh(GameState)

func refresh(farm: Node) -> void:
	var row: Dictionary = farm.side_state[Tall.ID]
	# Somebody took the fallen footnote along; it hangs or is painted once it is chosen.
	var pick: String = row.pick if row.stage == "chosen" else "found" if row.stage == "found" else ""
	if _pick == pick:
		return
	_pick = pick
	var click := hub.get_node("GripClick") as Clickable
	click.verb = Tall.line("Grip" if row.stage == "chosen" else "look")
	click.hint = click.verb
	var kit := MoonKit.new(HullabalooTown.GROUND)
	for i: int in 2:
		var top: Vector3 = wire(i) + Vector3.RIGHT * ARM_M
		var base: Vector3 = Vector3(top.x, 0, top.z)
		kit.can(base, 0.18, top.y + 0.2, HullabalooTown.TEAL, 0.04, 10)
		kit.rod(wire(i), top, 0.12, HullabalooTown.MUSTARD)
		kit.rod(top - Vector3.UP * 0.9, top - Vector3.RIGHT, 0.075, HullabalooTown.TEAL)
		for band: int in 3:
			kit.can(base + Vector3.UP * (0.18 + band * 0.34), 0.19, 0.16, HullabalooTown.CREAM, 0.02, 10)
		kit.ball(top, 0.25, HullabalooTown.MAGENTA)
	for i: int in STRIPES:
		kit.rod(wire(float(i) / STRIPES), wire((i + 1.0) / STRIPES), 0.1, [HullabalooTown.CREAM, HullabalooTown.MAGENTA, HullabalooTown.CREAM, HullabalooTown.TEAL][i % 4], 5)
	# Pennants hang across the wire, above the rider's head, painted on both faces.
	for i: int in range(1, STRIPES, 2):
		var at: Vector3 = wire(float(i) / STRIPES)
		var flag: Array = [at - Vector3.RIGHT * 0.36, at + Vector3.RIGHT * 0.36, at - Vector3.UP * 0.6]
		for facing: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
			kit._tri(kit._matte, flag, [facing, facing, facing], [HullabalooTown.MUSTARD, HullabalooTown.MAGENTA, HullabalooTown.TEAL][i / 2 % 3], true, 0.0)
	var pole_tip: Vector2 = Footnotes.POLE + (Tall.TIP - Footnotes.TOWER).normalized() * Tall.SHADE_M
	for tip: Vector2 in [Tall.TIP, pole_tip]:
		var p: Vector3 = HullabalooTown.spot_in(tip, 0.035)
		for slant: Vector3 in [Vector3(0.6, 0, 0.6), Vector3(0.6, 0, -0.6)]:
			kit.rod(p - slant, p + slant, 0.06, HullabalooTown.CREAM, 5)
	for label: Label3D in _labels:
		label.free()
	_labels = (get_node("../Footnotes") as Footnotes).inscription(self, kit, pick, Tall.TIP)
	_grip_at = kit._matte.vertices.size()
	var handle: Vector3 = wire(0) - Vector3.UP * (RISE_M + 0.45)
	for side: float in [-1, 1]:
		var end: Vector3 = handle + Vector3.RIGHT * side * 0.52
		kit.rod(end, wire(0), 0.035, HullabalooTown.INK)
		kit.ball(end, 0.12, HullabalooTown.MUSTARD)
	kit.rod(handle - Vector3.RIGHT * 0.52, handle + Vector3.RIGHT * 0.52, 0.09, HullabalooTown.MAGENTA)
	_grip = kit._matte.vertices.slice(_grip_at)
	mesh = kit.finish()
	drawn_at = _grip[0]

# Move just the handle and straps within the shared mesh.
func _slide() -> void:
	var hands: Array[Node3D] = hub.walker.model._hands
	var grip: Vector3 = to_local((hands[0].global_position + hands[1].global_position) * 0.5)
	var span: Vector3 = wire(1) - wire(0)
	var t: float = clampf((grip.z - wire(0).z) / span.z, 0, 1)
	var top: Vector3 = wire(t)
	# Keep the straps on the wire when the gloves lean away from it.
	var straps := Basis(Vector3.RIGHT, (top - grip) / (RISE_M + 0.45), Vector3.BACK)
	var posed: PackedVector3Array = Transform3D(straps, top - straps * wire(0)) * _grip
	_draw_handle(posed)

func _draw_handle(posed: PackedVector3Array) -> void:
	drawn_at = posed[0]
	_posed = posed
	(mesh as ArrayMesh).surface_update_vertex_region(0, _grip_at * 12, posed.to_byte_array())

# Both hands on the bar, after the walk cycle has had its say.
func _process(_delta: float) -> void:
	if riding:
		for side: int in 2:
			hub.walker.model.pose_arm(side, REACH_RAD, 0.12, 0.0, 0.0)

func start() -> void:
	if riding or hub._busy or hub._leaving or not hub._near("Grip"):
		return
	if GameState.side_state[Tall.ID].stage != "chosen":
		hub._toast(Tall.line("shut"))
		return
	if hub.distance_to("Grip") > 1.0 or hub.walker.position.y > 0.3:
		hub._toast(Tall.line("closer"))
		return
	_start = hub.walker.position
	_high = to_global(wire(0.15)) - Vector3.UP * GRIP_M
	_end = HullabalooTown.spot(Footnotes.LANDING)
	_time = 0
	riding = true
	hub._busy = true
	hub.walker.set_physics_process(false)
	hub.walker.velocity = Vector3.ZERO
	hub.walker.model.both_hands_held = true
	hub.walker.model.speed_mps = 0
	hub.walker.model.position.y = 0
	_process(0.0)
	hub.walker.look_at(Vector3(_end.x, _start.y, _end.z))
	(hub.get_node("PlaceSounds") as PlaceSounds).ask(&"horn")

func _physics_process(delta: float) -> void:
	if not riding:
		return
	if hub._leaving or SceneSwitcher.swap_pending() or QuestsUI.other_panel_open(get_tree()) or RoverController.input_blocked:
		land()
		return
	# Measure both legs in 3D. The straps shorten as the rider climbs.
	var climb: float = _start.distance_to(_high)
	var length: float = climb + _high.distance_to(_end)
	var duration: float = length / SPEED + EASE_S
	_time += minf(delta, 0.5 / SPEED)
	var edge: float = minf(_time, duration - _time)
	var distance: float = SPEED * (_time - EASE_S / 2)
	if edge < EASE_S:
		var ramp: float = SPEED * edge * edge / (2 * EASE_S)
		distance = ramp if _time < EASE_S else length - ramp
	if _time >= duration:
		hub.walker.position = _end
		land()
	elif distance < climb:
		hub.walker.position = _start.move_toward(_high, distance)
	else:
		hub.walker.position = _high.move_toward(_end, distance - climb)
	if riding:
		_slide()

func land() -> void:
	if not riding:
		return
	var at: Vector3 = hub.walker.position
	var flat: Vector2 = HullabalooTown.hold(Vector2(at.x, at.z))
	hub.walker.position = Vector3(flat.x, 0, flat.y)
	_draw_handle(_grip)
	hub.walker.set_physics_process(true)
	hub.walker.model.both_hands_held = false
	hub._busy = false
	riding = false

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_EXIT_TREE]:
		if what in [NOTIFICATION_PAUSED, NOTIFICATION_EXIT_TREE] or not Pads.outlasts_focus():
			land()
