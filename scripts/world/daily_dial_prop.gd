class_name DailyDialProp
extends Node3D

# One surface per dial. There are only fifteen possible needle positions.
var id: String
var pointer: MeshInstance3D
var _day: int = -1
var _world: int

static func put(parent: Node3D, key: String) -> void:
	var post := DailyDialProp.new()
	post.name = "DailyDial"
	post.id = key
	post.position = DailyDials.SPOTS[key]
	if key == "camp_glass":
		post.position.y += ClaimPatch.ground(Vector2(post.position.x, post.position.z)).y
	parent.add_child(post)
	post.pointer = MeshInstance3D.new()
	post.add_child(post.pointer)
	post.refresh()
	GameClock.day_started.connect(post.refresh.unbind(1))
	GameClock.guest_time_shown.connect(post.refresh)
	GameState.farm_loaded.connect(post.refresh)

func refresh() -> void:
	if _day == GameClock.get_day_index() and _world == GameState.world_seed:
		return
	_day = GameClock.get_day_index()
	_world = GameState.world_seed
	var dial: Dictionary = DailyDials.row(id)
	var mark: int = DailyDials.reading(_world, dial, _day)
	pointer.mesh = RoundKit.made("%s_%d" % [id, mark], _build.bind(mark, DailyDials.last(dial)))

func _build(kit: RoundKit, mark: int, last: int) -> void:
	var rim: Color = {"camp_glass": CampBarometer.BRASS, "quiet_warm": QuietHouseRoom.ROSE,
		"hut_cold": Color("#82beda"), "garden_damp": Color("#79b494")}[id]
	if id == "hut_cold":
		# A little frosted porthole in the left wall above the bunk.
		kit.can(0.62, 0.62, 0.19, RelayHutRoom.STEEL, Vector3(-0.43, 0, 0), Vector3(0, 0, -90), 16)
		kit.can(0.53, 0.53, 0.05, RelayHutRoom.SNOW, Vector3(-0.26, 0, 0), Vector3(0, 0, -90), 16, 0)
		kit.rod(Vector3.LEFT * 0.25, Vector3.ZERO, 0.08, rim)
	else:
		var low: float = {"camp_glass": -1.49, "quiet_warm": -0.82, "garden_damp": -1.08}[id]
		var foot := Vector3(0.08 if id == "camp_glass" else 0.0, low, 0)
		kit.rod(foot, Vector3.ZERO, 0.079, QuietHouseRoom.WOOD)
		if id == "camp_glass":
			kit.can(0.22, 0.18, 0.28, rim, foot, Vector3.ZERO, 10)
	kit.frame = RoundKit.pose(Vector3.ZERO, Vector3(-32, 45, 0))
	var turn := Vector3(90, 0, 0)
	kit.can(0.43, 0.43, 0.19, rim, Vector3.FORWARD * 0.10, turn, 24)
	kit.can(0.354, 0.354, 0.036, DailyDialUI.PAPER, Vector3.BACK * 0.075, turn, 24, 0)
	for i: int in range(0, last + 1, DailyDials.DIVISION):
		var tick := Vector3.RIGHT.rotated(Vector3.FORWARD, PressureDial.angle_for(i, last))
		kit.rod(tick * 0.25 + Vector3.BACK * 0.11, tick * 0.322 + Vector3.BACK * 0.11, 0.022, DailyDialUI.INK, 5)
	var way := Vector3.RIGHT.rotated(Vector3.FORWARD, PressureDial.angle_for(mark, last))
	var hub := Vector3.BACK * 0.15
	kit.rod(hub, hub + way * 0.27, 0.038, DailyDialUI.RED)
	kit.ball(Vector3.ONE * 0.14, DailyDialUI.INK, hub, Vector3.ZERO, 8)
