class_name MoonCave
extends PhobosHub
## One of the Outer Moons' depths 1 to 4 (slice 58): a cold ice cave under Frostline Base. A hatch
## up at the near end, a hatch down at the far end (not at the last depth), flat finds and one find at
## the head of a slick slope. The host decides everything (report_place, take_moon_find); this
## screen only draws MoonDepth.layout. Prop geometry and colours are [PLACEHOLDER].

const SCENE_PATH: String = "res://scenes/moon_cave.tscn"
const FIND_COLOUR := Color(0.95, 0.66, 0.23)
const HATCH_COLOUR := Color(0.35, 0.52, 0.75)
const SLOPE_COLOUR := Color(0.78, 0.9, 0.97)
const WALL_COLOUR := Color(0.28, 0.4, 0.5)
## [PLACEHOLDER] On the cave floor, just off the up hatch and short of the slope.
const WAY_UP_OFFSET := Vector3(1.1, 0.0, 1.1)
const HALF_X: float = 12.0
const VERB_UP: String = "Go up"
const VERB_TAKE: String = "Take it"
const VERB_REPAIR: String = "Repair the lift"
## The prestige finds at the lowest depth (slice 60) [PLACEHOLDER shapes and spots].
const PRESTIGE_SPIDER_AT := Vector3(8.0, 0.0, -4.0)
const PRESTIGE_CELL_AT := Vector3(8.0, 0.0, 4.0)
const PRESTIGE_SPIDER_COLOUR := Color(0.85, 0.92, 0.97)
const PRESTIGE_CELL_COLOUR := Color(0.6, 0.85, 1.0)
const HALF_Z: float = 8.0

static var local_depth: int = 1

var _day: int = 0
var _hatch_timed_out: bool = false
var _finds: Dictionary[String, Clickable] = {}
var _cave: Node3D
var _prestige_spider: Clickable
var _prestige_cell: Clickable


func _moon() -> String:
	return MoonDepth.ZONE


func _room() -> String:
	return CoopWalkers.moon_room(MoonDepth.ZONE, local_depth)


func _title() -> String:
	var dose: float = GameState.dose_of(GameState.local_player_id)
	var cold: float = GameState.cold_of(GameState.local_player_id)
	return Shuttle.text("moon_depth_title") % [SP811.integer(local_depth), SP811.integer(roundi(dose)), SP811.integer(roundi(cold))]


func _process(delta: float) -> void:
	super(delta)
	if _leaving:
		return
	if _hatch_timed_out and not _busy and FarmCommands.guest and GameState.place_of(GameState.local_player_id) == _moon():
		var depth: int = GameState.depth_of(GameState.local_player_id)
		if depth != local_depth:
			_arrive_at_depth(depth)
			return
	if not _busy and _day != GameClock.get_day_index():
		_build_depth()
	if GameState.dose_of(GameState.local_player_id) > 0.0:
		_tell_tip(&"dose")
	if GameState.cold_of(GameState.local_player_id) > 0.0:
		_tell_tip(&"moon_cold")


func _spots() -> Dictionary[String, Vector3]:
	return {}


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.05, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.7)
	var world_env := WorldEnvironment.new()
	world_env.name = "Sky"
	world_env.environment = env
	add_child(world_env)
	var floor_body := StaticBody3D.new()
	floor_body.name = "CaveFloor"
	floor_body.collision_layer = 1
	var floor_shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(HALF_X * 2.0, 1.0, HALF_Z * 2.0)
	floor_shape.shape = slab
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	add_child(_unseen(_part("CaveRock", Vector3(0.0, -0.1, 0.0), Vector3(HALF_X * 2.0, 0.2, HALF_Z * 2.0), MoonHub.ICE_PLATE)))
	add_child(_unseen(_part("WallNorth", Vector3(0.0, 1.0, -HALF_Z), Vector3(HALF_X * 2.0, 2.0, 1.0), WALL_COLOUR, true)))
	add_child(_unseen(_part("WallSouth", Vector3(0.0, 1.0, HALF_Z), Vector3(HALF_X * 2.0, 2.0, 1.0), WALL_COLOUR, true)))
	add_child(_unseen(_part("WallWest", Vector3(-HALF_X, 1.0, 0.0), Vector3(1.0, 2.0, HALF_Z * 2.0), WALL_COLOUR, true)))
	add_child(_unseen(_part("WallEast", Vector3(HALF_X, 1.0, 0.0), Vector3(1.0, 2.0, HALF_Z * 2.0), WALL_COLOUR, true)))
	MoonGround.add_cave(self, [MoonDepth.HATCH_UP_AT + WAY_UP_OFFSET] as Array[Vector3])
	_build_depth()


func _build_depth() -> void:
	if is_instance_valid(_cave):
		_forget(_cave)
		remove_child(_cave)
		_cave.queue_free()
	_cave = Node3D.new()
	_cave.name = "Depth"
	add_child(_cave)
	_finds.clear()
	_day = GameClock.get_day_index()
	var layout: Dictionary = MoonDepth.layout(GameState.world_seed, local_depth, _day)
	if layout.is_empty():
		return
	var foot: Vector3 = layout["foot"]
	var head: Vector3 = layout["head"]
	var middle: Vector3 = (foot + head) * 0.5
	var slope := _part("Slope", middle + Vector3(0.0, 0.03, 0.0), Vector3(2.4, 0.06, absf(foot.z - head.z)), SLOPE_COLOUR) as MeshInstance3D
	slope.mesh = MoonGround.slope(absf(foot.z - head.z), 2.4)
	slope.material_override = MoonGround.material(true)
	_cave.add_child(slope)
	_add_target("HatchUp", MoonDepth.HATCH_UP_AT + Vector3(0.0, 0.3, 0.0), Vector3(1.4, 0.6, 1.4), HATCH_COLOUR,
		Shuttle.text("moon_depth_hub" if local_depth == 1 else "moon_depth_up"), _move.bind(local_depth - 1),
		VERB_UP, _may_use.bind(MoonDepth.HATCH_UP_AT))
	WayUpBeacon.add_at(_cave, MoonDepth.HATCH_UP_AT + WAY_UP_OFFSET)
	if local_depth < MoonDepth.MAX_DEPTH:
		_add_target("HatchDown", MoonDepth.HATCH_DOWN_AT + Vector3(0.0, 0.3, 0.0), Vector3(1.4, 0.6, 1.4), HATCH_COLOUR,
			Shuttle.text("moon_depth_down"), _move.bind(local_depth + 1),
			VERB_DOWN, _may_use.bind(MoonDepth.HATCH_DOWN_AT))
	if local_depth == MoonDepth.LIFT_DEPTH:
		_add_target("Lift", MoonDepth.LIFT_AT + Vector3(0.0, 0.5, 0.0), Vector3(1.6, 1.0, 1.6), HATCH_COLOUR,
			Shuttle.text("moon_lift_hint") % [SP811.integer(MoonDepth.lift_cost().x), SP811.integer(MoonDepth.lift_cost().y)], _repair_lift, VERB_REPAIR,
			func() -> bool: return _may_use(MoonDepth.LIFT_AT) and not GameState.is_lift_repaired(MoonDepth.ZONE, MoonDepth.LIFT_DEPTH))
		LiftBeacon.add_at(_cave, MoonDepth.LIFT_AT + LiftBeacon.LIFT_OFFSET, GameState.is_lift_repaired(MoonDepth.ZONE, MoonDepth.LIFT_DEPTH))
	if local_depth == MoonDepth.WINDOW_DEPTH:
		# The sealed window onto the ocean: a view and nothing to take [PLACEHOLDER boxes].
		_add_target("Window", MoonDepth.WINDOW_AT + Vector3(0.0, 1.0, 0.0), Vector3(4.0, 2.0, 0.3), Color(0.05, 0.2, 0.35),
			Shuttle.text("moon_window_text"), _look_through_window, VERB_LOOK, _may_use.bind(MoonDepth.WINDOW_AT))
	for find: Dictionary in layout["finds"]:
		var id: String = find["id"]
		var at: Vector3 = find["at"]
		var hint: String = Shuttle.text("moon_find_take")
		if bool(find["slick"]):
			hint = "%s. %s" % [hint, Shuttle.text("moon_depth_floor")]
		_finds[id] = _add_target("Find", at + Vector3(0.0, 0.3, 0.0), Vector3(0.6, 0.5, 0.6), FIND_COLOUR, hint, _take.bind(id, at, foot),
			VERB_TAKE, _may_use.bind(at))
	if local_depth == MoonDepth.MAX_DEPTH:
		_prestige_spider = _add_target("PrestigeSpider", PRESTIGE_SPIDER_AT + Vector3(0.0, 0.3, 0.0), Vector3(0.6, 0.4, 0.6), PRESTIGE_SPIDER_COLOUR,
			Shuttle.text("prestige_hint_spider"), _take_prestige_spider, VERB_TAKE, _may_use.bind(PRESTIGE_SPIDER_AT))
		_prestige_cell = _add_target("PrestigeCell", PRESTIGE_CELL_AT + Vector3(0.0, 0.3, 0.0), Vector3(0.4, 0.5, 0.4), PRESTIGE_CELL_COLOUR,
			Shuttle.text("prestige_hint_cell"), _take_prestige_cell, VERB_TAKE, _may_use.bind(PRESTIGE_CELL_AT))
	else:
		_prestige_spider = null
		_prestige_cell = null
	_show_finds()


func _build_walker() -> void:
	super()
	walker.position = _arrival()
	GameState.moon_finds_changed.connect(_show_finds)
	GameState.lifts_changed.connect(_dress_lift_beacon)
	GameState.enclosures_changed.connect(_show_finds)
	GameClock.day_started.connect(_show_finds.unbind(1))
	GameState.prestige_changed.connect(_show_finds)


func _arrival() -> Vector3:
	return MoonDepth.HATCH_UP_AT + Vector3(2.0, 0.0, 0.0)


func _add_target(part_name: String, at: Vector3, size: Vector3, colour: Color, hint: String, action: Callable,
		verb: String, can_use: Callable) -> Clickable:
	var click := Clickable.new()
	click.name = part_name
	_cave.add_child(click)  # first, or _clickable parents it to the scene and a rebuild keeps it
	_clickable(click, at, size, hint, verb, can_use)
	var shape := _part(part_name, Vector3.ZERO, size, colour) as MeshInstance3D
	_dress(shape, size)
	click.add_child(shape)
	click.clicked.connect(action)
	return click


## The shape drawn for a target, in the same place: a way through the ice for a hatch, a rough lump for a find.
func _dress(shape: MeshInstance3D, size: Vector3) -> void:
	if shape.name.begins_with("Hatch"):
		shape.mesh = MoonGround.ice_hole()
		shape.material_override = MoonGround.material(true)
		shape.position.y = -size.y * 0.5
	elif shape.name.begins_with("Find") or shape.name.begins_with("Prestige"):
		var tint: Color = (shape.material_override as StandardMaterial3D).albedo_color
		shape.mesh = MoonGround.cave_lump(tint)
		shape.material_override = MoonGround.material()
		shape.scale = size


func _reaches(at: Vector3) -> bool:
	return Vector2(walker.global_position.x - at.x, walker.global_position.z - at.z).length() <= REACH_M


func _may_use(at: Vector3) -> bool:
	return not _busy and _reaches(at)


func _near_at(at: Vector3) -> bool:
	if _reaches(at):
		return true
	_toast(Shuttle.text("hub_too_far"))
	return false


## A hatch: the host moves the depth first (one step at a time), then this scene follows.
func _move(depth: int) -> void:
	if _busy or _leaving:
		return
	var hatch: Vector3 = MoonDepth.HATCH_UP_AT if depth < local_depth else MoonDepth.HATCH_DOWN_AT
	if not _near_at(hatch):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"report_place", [MoonDepth.ZONE, depth])
	_busy = false
	if not is_inside_tree() or _leaving:
		return
	if problem != "":
		if problem == ZonePresence.NO_ANSWER:
			_hatch_timed_out = true
		_toast(problem)
		return
	_arrive_at_depth(depth)


func _arrive_at_depth(depth: int) -> void:
	_hatch_timed_out = false
	if depth == 0:
		_leaving = true
		MoonHub.arrive_at_cave_hatch = true
		if change_scene.is_valid():
			change_scene.call(SceneSwitcher.MOON_HUB_SCENE)
		else:
			SceneSwitcher.go_to(SceneSwitcher.MOON_HUB_SCENE)
		return
	local_depth = depth
	walker.position = _arrival()
	_build_depth()


func _dress_lift_beacon() -> void:
	if not is_instance_valid(_cave):
		return
	LiftBeacon.set_repaired(_cave.get_node_or_null("LiftBeacon") as Node3D, GameState.is_lift_repaired(MoonDepth.ZONE, MoonDepth.LIFT_DEPTH))


func _repair_lift() -> void:
	if _busy or _leaving or not _near_at(MoonDepth.LIFT_AT):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"repair_lift", [])
	_busy = false
	if is_inside_tree() and not _leaving:
		_toast(problem if problem != "" else Shuttle.text("moon_lift_done"))


func _look_through_window() -> void:
	if not _near_at(MoonDepth.WINDOW_AT):
		return
	_toast(Shuttle.text("moon_window_text"))


func _take(id: String, at: Vector3, foot: Vector3) -> void:
	if _busy or _leaving or not _near_at(at):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"take_moon_find", [id, _day])
	_busy = false
	if not is_inside_tree() or _leaving:
		return
	if problem == Shuttle.text("moon_find_slid") % SP811.integer(MoonDepth.slide_cost_min()):
		walker.position = foot  # slick ice without cleats: back to the foot of the slope
	_toast(problem if problem != "" else Shuttle.text("moon_find_reward") % SP811.integer(MoonDepth.reward_credits(local_depth)))


## One of the prestige finds: the host decides (refused if held, or away from the lowest depth).
func _take_prestige_spider() -> void:
	if _busy or _leaving or not _near_at(PRESTIGE_SPIDER_AT):
		return
	_busy = true
	_after_prestige(await FarmCommands.request(&"take_prestige_spider", []), "prestige_spider_caught")


func _take_prestige_cell() -> void:
	if _busy or _leaving or not _near_at(PRESTIGE_CELL_AT):
		return
	_busy = true
	_after_prestige(await FarmCommands.request(&"take_prestige_cell", []), "prestige_cell_taken")


func _after_prestige(problem: String, done_key: String) -> void:
	_busy = false
	if not is_inside_tree() or _leaving:
		return
	_toast(problem if problem != "" else Shuttle.text(done_key))


func _show_finds() -> void:
	if is_instance_valid(_prestige_spider):
		_prestige_spider.visible = not GameState.is_caught(String(GameState.PRESTIGE_MORPH))
		_prestige_spider.enabled = _prestige_spider.visible
	if is_instance_valid(_prestige_cell):
		_prestige_cell.visible = not GameState.prestige_cell_owned
		_prestige_cell.enabled = _prestige_cell.visible
	var taken: Array[String] = GameState.moon_finds_taken_today()
	for id: String in _finds:
		var click: Clickable = _finds[id]
		click.visible = not id in taken
		click.enabled = click.visible
