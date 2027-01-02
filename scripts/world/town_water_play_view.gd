class_name TownWaterPlayView
extends Node3D
## The table, gauge and shelter stay on the ground. Only this screen's skink
## walks toward the visitor. There are no bodies or reserved plots.

const Play := TownWaterPlay
const CREAM := Color("#fff0cf")
const WOOD := Color("#ad7049")
const CORAL := Color("#d76654")
const TEAL := Color("#377f7b")
const MINT := Color("#7bcda7")
const GOLD := Color("#edb857")
const INK := Color("#473748")
const STONE := Color("#a78d9f")

var notice: Callable
var panel_host: Node
var _sites: Dictionary[String, Vector2] = {}
var _props: Dictionary[String, MeshInstance3D] = {}
var _skink: MeshInstance3D
var _day := -1
var _dirty := true
var _night := false
var _poll := 0.0
var _watching := false
var _asking := false
var _watch_at := Vector2.INF
var _watch_foot := Vector2.INF
var _watch_day := -1
var _opened := 0
var _landed := 0


func _ready() -> void:
	_props[Play.PARCEL] = RoundKit.node(self, "ParcelTable", "pastime_parcel", _draw_parcel)
	_props[Play.RIVER] = RoundKit.node(self, "RiverGauge", "pastime_gauge", _draw_gauge)
	_props[Play.SKINK] = RoundKit.node(self, "SkinkShelter", "pastime_skink_shelter", _draw_shelter)
	_skink = RoundKit.node(_props[Play.SKINK], "Skink", "pastime_skink", _draw_skink)
	for mesh: MeshInstance3D in _props.values():
		mesh.hide()
	for changed: Signal in [GameState.world_seed_changed, GameState.terrain_changed,
			GameState.stone_changed, GameState.structures_changed, GameState.second_changed,
			GameState.crops_changed, GameState.pockets_changed, GameState.nails_changed,
			GameState.well_changed, GameState.boulders_changed, GameState.carts_changed]:
		changed.connect(_changed)
	GameState.soil_tilled.connect(_changed.unbind(1))
	GameState.farm_loaded.connect(_loaded)


func _loaded() -> void:
	_watching = false
	_landed = 0
	_changed()


func _changed() -> void:
	_dirty = true


func _process(delta: float) -> void:
	var day := GameClock.get_day_index()
	_poll -= delta
	if _poll <= 0.0 or day != _day:
		_poll = Play.setting("poll_s")
		if day != _day or _dirty or _night != GameState.forage_night():
			_update_sites(day)
	_watch(day)


func _update_sites(day: int) -> void:
	_dirty = false
	_day = day
	_night = GameState.forage_night()
	var dressing := MapFillNear.layout(GameState.world_seed)
	for id: String in Play.IDS:
		var at := PastimeSites.place(GameState, id, day)
		var prop := _props[id]
		prop.visible = at.is_finite() and _clear_in_view(at, dressing)
		_sites[id] = at if prop.visible else Vector2.INF
		if prop.visible:
			prop.position = Vector3(at.x, RoadSurface.ground_m(at, GameState.dug, {}), at.y)
			prop.basis = ClaimPatch.lean(at, Play.setting("footprint_m"))


## The roll is kept for gameplay. If tidying moved a plant onto the view of a
## site, hide the prop and its prompt without moving either site.
static func _clear_in_view(at: Vector2, dressing: Array[Dictionary]) -> bool:
	var radius := Play.setting("footprint_m")
	return not dressing.any(func(piece: Dictionary) -> bool:
		return not piece.patch and at.distance_to(piece.at) < radius + piece.radius)


func target() -> Dictionary:
	if _dirty or _day != GameClock.get_day_index() or RoverController.input_blocked:
		return {}
	var at := PastimeSites.foot(GameState, GameState.local_player_id)
	for id: String in _sites:
		if id == Play.SKINK and (_asking or _watching):
			continue
		if PastimeSites.near(at, _sites[id]):
			return {"at": _props[id].position + Vector3.UP * (0.5 if id == Play.SKINK else 1.0),
				"verb": Play.spec(id).prompt, "action": &"interact", "pastime": id}
	return {}


func use(id: String) -> void:
	if target().get("pastime") != id:
		return
	if id != Play.SKINK:
		TownWaterPlayUI.open_for(panel_host, id, _can_continue.bind(id, _sites[id]))
		return
	_asking = true
	_landed = 0
	_watch_at = _sites[id]
	_watch_foot = PastimeSites.foot(GameState, GameState.local_player_id)
	_watch_day = _day
	var day := _watch_day
	var reply: Variant = await FarmCommands.request(&"meet_animal", [Play.WATCH, day])
	if not is_inside_tree():
		return
	_asking = false
	if reply != "":
		notice.call(_reply_text(reply))
	elif day != GameClock.get_day_index():
		notice.call(Play.word("fresh"))
	else:
		_opened = Time.get_ticks_msec()
		_watching = true
		notice.call(Play.spec(Play.SKINK).help)


func _can_continue(id: String, at: Vector2) -> bool:
	return _sites.get(id) == at and PastimeSites.near(PastimeSites.foot(GameState, GameState.local_player_id), at)


func _watch(day: int) -> void:
	if _watching:
		var foot := PastimeSites.foot(GameState, GameState.local_player_id)
		if _sites.get(Play.SKINK) != _watch_at or not foot.is_finite() \
				or foot.distance_to(_watch_foot) > Play.setting("still_m") or day != _watch_day:
			_watching = false
			_opened = 0
			notice.call(Play.spec(Play.SKINK).miss)
		else:
			var share := (Time.get_ticks_msec() - _opened) / (float(Play.spec(Play.SKINK).seconds) * 1000.0)
			_approach(share)
			if share >= 1.0:
				_finish_watch(day)
	elif _landed > 0:
		var rest := (Time.get_ticks_msec() - _landed) / 1000.0
		_approach(1.0 - clampf((rest - 2.0) * 0.5, 0.0, 1.0))
	else:
		_approach(0.0)


func _approach(share: float) -> void:
	var steps := smoothstep(0.0, 1.0, share)
	_skink.position = Vector3(lerpf(-0.2, 0.46, steps), 0.045 + sin(steps * PI * 10.0) * 0.018, 0.23)


func _finish_watch(day: int) -> void:
	_watching = false
	_asking = true
	_landed = Time.get_ticks_msec()
	var reply: Variant = await FarmCommands.request(&"meet_animal", [Play.SKINK, day])
	if not is_inside_tree():
		return
	_asking = false
	notice.call(_reply_text(reply))


func _reply_text(reply: Variant) -> String:
	if FarmCommands._no_answer.get(&"meet_animal", false) or not reply is String:
		return Play.word("no_reply")
	return reply


static func _draw_parcel(kit: RoundKit) -> void:
	for x: float in [-0.45, 0.45]:
		for z: float in [-0.32, 0.32]:
			kit.box(Vector3(0.15, 0.66, 0.15), TEAL, Vector3(x, 0.33, z), Vector3.ZERO, 0.07, 0.04)
	kit.box(Vector3(1.28, 0.13, 0.86), WOOD, Vector3(0, 0.68, 0), Vector3.ZERO, 0.14, 0.05)
	kit.box(Vector3(0.82, 0.13, 0.60), CORAL, Vector3(-0.09, 0.81, 0.02), Vector3.ZERO, 0.11, 0.04)
	kit.box(Vector3(0.70, 0.08, 0.49), CREAM, Vector3(-0.09, 0.88, 0.02), Vector3.ZERO, 0.09, 0.02)
	for x: float in [-0.28, -0.08, 0.12]:
		kit.box(Vector3(0.16, 0.08, 0.35), GOLD if x < 0.0 else MINT, Vector3(x, 0.93, 0.02), Vector3.ZERO, 0.05, 0.03)
	kit.can(0.12, 0.12, 0.12, TEAL, Vector3(0.44, 0.75, -0.15))
	kit.ring(0.075, 0.025, CREAM, Vector3(0.44, 0.88, -0.15))


static func _draw_gauge(kit: RoundKit) -> void:
	kit.can(0.42, 0.34, 0.12, STONE)
	kit.box(Vector3(0.14, 1.12, 0.15), WOOD, Vector3(0, 0.67, 0), Vector3.ZERO, 0.05, 0.04)
	kit.box(Vector3(0.71, 0.82, 0.22), TEAL, Vector3(0, 1.03, 0.13), Vector3.ZERO, 0.13, 0.04)
	kit.box(Vector3(0.52, 0.64, 0.08), CREAM, Vector3(0, 1.04, 0.26), Vector3.ZERO, 0.07, 0.03)
	kit.box(Vector3(0.16, 0.49, 0.065), MINT, Vector3(-0.1, 1.04, 0.31), Vector3.ZERO, 0.06, 0.02)
	for i: int in int(Play.spec(Play.RIVER).marks):
		var y := 0.84 + i * 0.10
		kit.rod(Vector3(0.02, y, 0.34), Vector3(0.17, y, 0.34), 0.014, INK)
	kit.ball(Vector3(0.18, 0.18, 0.18), CORAL, Vector3(0, 1.48, 0.15))


static func _draw_shelter(kit: RoundKit) -> void:
	kit.ball(Vector3(1.1, 0.25, 0.71), STONE, Vector3(-0.22, 0.26, -0.04), Vector3(0, 14, -6))
	for x: float in [-0.53, 0.05]:
		kit.ball(Vector3(0.41, 0.34, 0.5), STONE.darkened(0.12), Vector3(x, 0.12, -0.11))
	for i: int in 3:
		kit.ball(Vector3(0.15, 0.08, 0.17), WOOD, Vector3(-0.51 + i * 0.25, 0.045, 0.4))


static func _draw_skink(kit: RoundKit) -> void:
	kit.ball(Vector3(0.38, 0.14, 0.19), TEAL, Vector3(0.03, 0.07, 0))
	kit.ball(Vector3(0.18, 0.13, 0.17), MINT, Vector3(0.22, 0.09, 0))
	for side: int in [-1, 1]:
		kit.ball(Vector3.ONE * 0.045, INK, Vector3(0.24, 0.13, side * 0.069))
		for x: float in [-0.06, 0.14]:
			kit.rod(Vector3(x, 0.06, side * 0.04), Vector3(x - 0.045, 0.022, side * 0.14), 0.026, TEAL)
	kit.tube(RoundKit.curve([Vector3(-0.1, 0.061, 0), Vector3(-0.28, 0.045, 0.035),
		Vector3(-0.44, 0.04, -0.025)] as Array[Vector3]), 0.043, MINT, 8, 0.22)
