class_name NpcView
extends Node3D
## Slice 372: draws Bram, Dr. Lin and Kestrel (NpcFigure) where the host has them
## (GameState.npc_pose), for one zone: the farm or the dome. A guest hears the host's
## state about once a second, so its distance shown runs on toward it (NpcRounds.follow,
## a little ahead of the last state heard while walking) and the side step eases.
##
## The figures have no bodies: nothing here is on the rover, walker or ground layers.
## In the dome each one carries a Clickable (the clickable layer only), switched off
## while the figure stands between the camera and a console or station.

## Pressed on a figure in the dome (mouse or the pad's pick).
signal talk_requested(npc_id: String)

## The Clickable layer (world/clickable.gd: layer 4).
const CLICK_LAYER: int = 8
## Every figure's Clickable is in this group, so checks of the scene's own things to click can leave them out.
const CLICK_GROUP: StringName = &"npc_figure_click"
## The click area: a standing person, as tests/test_npc_rounds.gd measures a figure against the consoles.
const CLICK_RADIUS_M: float = 0.3
const CLICK_TALL_M: float = 1.8
## How much of a thing to click a figure may hide from the camera: none, but for the
## wide airlock door Kestrel's crate stands beside (as tests/test_npc_rounds.gd allows a stop).
const MAY_HIDE: Dictionary = {&"AirlockClick": 0.25}
const COVER_CHECK_S: float = 0.2
## How fast a shown side step catches up with the host's.
const SIDE_EASE_MPS: float = 4.5
## How fast a figure turns to its new facing (1 / s).
const TURN_RATE: float = 10.0
## A guest runs a walking figure on from the last state heard for at most this long.
const PREDICT_MAX_S: float = 1.5
const FLOOR_Y: float = 0.0
## A shown distance this far past the goal counts as there.
const EPS_M: float = 0.001

var zone: String = NpcRounds.FARM
## A Clickable that does what a figure's click does (Kestrel's crate): that figure may hide it.
var stands_for: Dictionary[String, Clickable] = {}
var _figures: Dictionary[String, NpcFigure] = {}
var _clicks: Dictionary[String, Clickable] = {}
## Per figure: { "s": shown distance, "side": shown side step, "host_s": last host s heard, "age": seconds since }.
var _shown: Dictionary[String, Dictionary] = {}
var _cover_in: float = 0.0


static func make(for_zone: String) -> NpcView:
	var view := NpcView.new()
	view.name = "NpcView"
	view.zone = for_zone
	return view


func _process(delta: float) -> void:
	sync(delta)


## The figure drawn for `id`, or null before it has been seen here.
func figure(id: String) -> NpcFigure:
	return _figures.get(id)


func click_of(id: String) -> Clickable:
	return _clicks.get(id)


## The distance along its round the figure is drawn at, or -1.0 before it is seen.
func shown_distance(id: String) -> float:
	return float((_shown[id] as Dictionary)["s"]) if _shown.has(id) else -1.0


## The ids of the figures showing now.
func shown_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in _figures:
		if _figures[id].visible:
			out.append(id)
	return out


## The showing figure nearest `at` (x, z) within `reach_m`, or "".
func nearest(at: Vector2, reach_m: float) -> String:
	var best: String = ""
	var best_m: float = reach_m
	for id: String in shown_ids():
		var spot: Vector3 = _figures[id].global_position
		var gap: float = Vector2(spot.x, spot.z).distance_to(at)
		if gap <= best_m:
			best = id
			best_m = gap
	return best


## Moves every figure on by `delta` seconds toward where the host has it.
func sync(delta: float) -> void:
	delta = maxf(delta, 0.0) if is_finite(delta) else 0.0
	for id: String in NpcRounds.ids():
		var pose: Dictionary = GameState.npc_pose(id)
		if pose.is_empty():
			_shown.erase(id)
			_hide(id)
			continue
		var length: float = NpcRounds.route_length(id)
		var detour: Dictionary = GameState.npc_detour(id)
		var revision: int = GameState.npc_detour_revision()
		var host_s: float = pose["s"]
		var fresh: bool = not _shown.has(id)
		var state: Dictionary = _shown.get_or_add(id, { "s": host_s, "side": pose["side"], "host_s": host_s, "age": 0.0, "rev": revision })
		var before: float = state["s"]
		if not fresh and int(state.get("rev", revision)) != revision:
			# A new detour: take the pose as it is, do not ease from the old path.
			state["s"] = host_s
			state["side"] = pose["side"]
			state["host_s"] = host_s
			state["age"] = 0.0
			state["rev"] = revision
			before = host_s
		if not fresh:
			# A round only goes forward, so a host distance behind the last one heard was
			# put there (a new day, a load): the figure goes straight back to it.
			var put_back: bool = fposmod(host_s - float(state["host_s"]), length) > length / 2.0
			if host_s != float(state["host_s"]):
				state["host_s"] = host_s
				state["age"] = 0.0
			else:
				state["age"] = float(state["age"]) + delta
			var goal: float = _goal(id, pose, float(state["age"]), detour)
			var ahead: float = fposmod(before - goal, length)
			# Run on a little past the host while walking: wait there while it catches up.
			# The host's own screen has the true distance already.
			if not FarmCommands.guest or put_back:
				state["s"] = goal
			elif not pose.walking and ahead > EPS_M and ahead < NpcRounds.FOLLOW_SNAP_M:
				# Prediction can put us past a listener, even through the airlock.
				state["s"] = fposmod(goal + move_toward(ahead, 0.0, 2.0 * NpcRounds.walk_speed() * delta), length)
			elif ahead <= EPS_M or ahead >= NpcRounds.FOLLOW_SNAP_M:
				state["s"] = NpcRounds.follow(id, before, goal, delta, detour)
			state["side"] = move_toward(float(state["side"]), float(pose["side"]), SIDE_EASE_MPS * delta)
		state["side"] = NpcRounds.fitting_side(id, state["s"], state["side"], detour)
		var moved: float = fposmod(float(state["s"]) - before, length)
		if moved > NpcRounds.FOLLOW_SNAP_M:
			moved = 0.0  # put straight there: no steps for it
		var spot: Dictionary = NpcRounds.point_at(id, state["s"], detour)
		if spot.is_empty() or spot["zone"] != zone:
			_hide(id)
			continue
		var dir: Vector2 = spot["dir"]
		var side: float = float(state["side"]) if zone == NpcRounds.FARM else 0.0
		var at: Vector2 = (spot["at"] as Vector2) + Vector2(-dir.y, dir.x) * side
		var shown: NpcFigure = _figure(id)
		var was_hidden: bool = not shown.visible
		shown.visible = true
		shown.position = Vector3(at.x, _ground(at), at.y)
		var speed: float = moved / delta if delta > 0.0 else 0.0
		var walking: bool = speed > 0.05 or (fresh and bool(pose["walking"]))
		shown.speed_mps = minf(speed, 2.0 * NpcRounds.walk_speed()) if speed > 0.05 else (NpcRounds.walk_speed() if walking else 0.0)
		# NpcFigure faces -Z; a yaw points +Z.
		var yaw: float = atan2(dir.x, dir.y) if walking else float(pose["yaw"])
		var waving: bool = CoopPing.answering(id) and CoopPing.replies[id].zone == zone
		if waving:
			yaw = CoopPing.replies[id].yaw
		if fresh or waving != bool(state.get("waving", false)):
			state.waving = waving
			shown.act(FigurePoses.WAVE if waving else "", GameSettings.reduced_effects())
			shown.get_node("MoodIcon").visible = not waving
			var tag: NameTag = shown.get_node("NameTag")
			tag.words = NpcRounds.display_name(id) + (": " + CoopPing.replies[id].line if waving else "")
		var turn: float = wrapf(yaw + PI, -PI, PI)
		shown.rotation.y = turn if fresh or was_hidden or (waving and GameSettings.reduced_effects()) else lerp_angle(shown.rotation.y, turn, 1.0 - exp(-TURN_RATE * delta))
		shown.set_mood(NpcTalk.mood_of(id))
		if _clicks.has(id) and not _clicks[id].enabled and was_hidden:
			_cover_in = 0.0
	_cover_in -= delta
	if _cover_in <= 0.0:
		_cover_in = COVER_CHECK_S
		refresh_clicks()


## Where to head: the host's distance, or on a guest a walking figure's distance run on
## for the time since it was heard (no further than the stop it walks to).
func _goal(id: String, pose: Dictionary, age: float, detour: Dictionary = {}) -> float:
	var host_s: float = pose["s"]
	if not FarmCommands.guest or not bool(pose["walking"]) or CoopPing.answering(id):
		return host_s
	var length: float = NpcRounds.route_length(id)
	var left: float = fposmod(NpcRounds.target_distance(id, GameClock.get_hour()) - host_s, length)
	var run: float = minf(NpcRounds.advance(id, host_s, NpcRounds.walk_speed() * minf(age, PREDICT_MAX_S), detour), left)
	return fposmod(host_s + run, length)


func _ground(at: Vector2) -> float:
	return Terrain.height(at, GameState.dug) if zone == NpcRounds.FARM else FLOOR_Y


func _hide(id: String) -> void:
	if _figures.has(id):
		_figures[id].visible = false
		_figures[id].speed_mps = 0.0
	if _clicks.has(id) and _clicks[id].enabled:
		_clicks[id].enabled = false


func _figure(id: String) -> NpcFigure:
	if _figures.has(id):
		return _figures[id]
	var made: NpcFigure = NpcFigure.make(id, zone == NpcRounds.DOME)
	made.name = "Npc_" + id
	add_child(made)
	_figures[id] = made
	if zone == NpcRounds.DOME:
		var click := Clickable.new()
		click.name = "NpcClick"
		click.collision_layer = CLICK_LAYER
		click.collision_mask = 0
		click.monitoring = false
		click.hint = "%s: talk" % NpcRounds.display_name(id)
		click.verb = NpcTalk.verb(id)
		click.enabled = false
		click.add_to_group(CLICK_GROUP)
		var shape := CollisionShape3D.new()
		var body := CylinderShape3D.new()
		body.radius = CLICK_RADIUS_M
		body.height = CLICK_TALL_M
		shape.shape = body
		shape.position.y = CLICK_TALL_M / 2.0
		click.add_child(shape)
		click.clicked.connect(func() -> void: talk_requested.emit(id))
		made.add_child(click)
		_clicks[id] = click
	return made


## Dome: each showing figure's Clickable is on unless the figure hides a console or
## station (any other Clickable) from the camera.
func refresh_clicks() -> void:
	if _clicks.is_empty():
		return
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var others: Array[CollisionShape3D] = _other_click_shapes()
	for id: String in _clicks:
		var click: Clickable = _clicks[id]
		var on: bool = _figures[id].visible and (camera == null or not _hides_any(camera.global_position, _figures[id].global_position, others, stands_for.get(id)))
		if click.enabled != on:
			click.enabled = on


## The shapes of the scene's own things to click (not the figures'), that can be clicked now.
func _other_click_shapes() -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	var scope: Node = get_parent()
	if scope == null:
		return out
	for node: Node in scope.find_children("*", "Clickable", true, false):
		var item: Clickable = node as Clickable
		if item.is_in_group(CLICK_GROUP) or not item.enabled or not item.is_visible_in_tree():
			continue
		for child: Node in item.get_children():
			if child is CollisionShape3D and (child as CollisionShape3D).shape != null and not (child as CollisionShape3D).disabled:
				out.append(child as CollisionShape3D)
	return out


func _hides_any(eye: Vector3, feet: Vector3, shapes: Array[CollisionShape3D], own: Clickable) -> bool:
	for shape: CollisionShape3D in shapes:
		if own != null and shape.get_parent() == own:
			continue
		var box: AABB = shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
		if hidden_share(eye, box, feet) > float(MAY_HIDE.get(shape.get_parent().name, 0.0)):
			return true
	return false


## The share of a box's points (a 3 x 3 x 3 grid) whose line to the eye passes through a
## figure's click area standing at `feet` (an upright cylinder, CLICK_RADIUS_M by CLICK_TALL_M).
static func hidden_share(eye: Vector3, box: AABB, feet: Vector3) -> float:
	var hidden: int = 0
	var middle := Vector2(feet.x, feet.z)
	for ix: int in 3:
		for iy: int in 3:
			for iz: int in 3:
				var point: Vector3 = box.position + box.size * Vector3(float(ix) / 2.0, float(iy) / 2.0, float(iz) / 2.0)
				if _line_meets(eye, point, middle, feet.y):
					hidden += 1
	return float(hidden) / 27.0


## True when the line from `a` to `b` passes through the upright cylinder at `middle`
## whose foot is at height `foot_y`.
static func _line_meets(a: Vector3, b: Vector3, middle: Vector2, foot_y: float) -> bool:
	# The part of the line between the cylinder's foot and top.
	var t0: float = 0.0
	var t1: float = 1.0
	var rise: float = b.y - a.y
	var top: float = foot_y + CLICK_TALL_M
	if absf(rise) < 1.0e-6:
		if a.y < foot_y or a.y > top:
			return false
	else:
		var ta: float = (foot_y - a.y) / rise
		var tb: float = (top - a.y) / rise
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
		if t0 > t1:
			return false
	var p: Vector2 = Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), t0)
	var q: Vector2 = Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), t1)
	return Geometry2D.get_closest_point_to_segment(middle, p, q).distance_to(middle) <= CLICK_RADIUS_M
