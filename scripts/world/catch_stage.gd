class_name CatchStage
extends Node3D
## The trapeze in the circus tank (slice 1030): hooks, ropes, bars, the high platform, the net and
## the Tollivers on it. Everything is placed from CatchAct, so this only draws where they are.

const PLATFORM := Vector3(-8.0, 4.95, -2.0)
const WAITS: Dictionary[String, Vector3] = {"flip": Vector3(-7.85, 4.95, -2.5), "dell": Vector3(-7.95, 4.95, -1.45)}
const FLYER_M := Vector3(-7.45, 4.95, -2.0)
## Slice 1032. The test bag hangs here from the winch, in front of the flyers' bar.
const LIFT := Vector3(-4.0, 8.5, -0.8)
const WINCH := Vector3(-4.9, 0, 0.72)
## From the lowest point of the bag up to its middle and up to the ring it hangs by.
const BAG_MIDDLE_M: float = 0.30
const BAG_RING_M: float = 0.76
const ROPE_Z: float = 0.56
## Slice 1033. With the shorter ropes the flyers start this much farther out, on a walkway.
const WALK_M: float = 4.1
const CORD := Color("#f3e6c4")
const RED := Color("#c8402f")
const TEAL := Color("#1f8a8c")
const GOLD := Color("#e8b23c")
const WOOD := Color("#b9793f")
const STEEL := Color("#7f8ea3")
const CANVAS := Color("#f4ead2")
## A person who is only waiting swings this much with "reduce effects" on.
const CALM: float = 0.2
const MESH_M: float = 0.26
const NET_CODE := "shader_type spatial;
render_mode cull_disabled;
uniform vec3 hits[3];
uniform vec2 half_m;
varying vec3 tint;
void vertex() {
	float down = 0.0;
	for (int i = 0; i < 3; i++) {
		vec2 off = abs(VERTEX.xz - hits[i].xy);
		vec2 room = half_m + sign(hits[i].xy - VERTEX.xz) * hits[i].xy;
		vec2 near = clamp(1.0 - max(off - vec2(0.45, 0.16), 0.0) / max(room - vec2(0.45, 0.16), 0.05), 0.0, 1.0);
		down = max(down, hits[i].z * pow(near.x, 1.9) * pow(near.y, 1.15));
	}
	VERTEX.y -= down;
	tint = COLOR.rgb;
}
void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.9;
}"

## The ropes as they hang now, from CleanCatch.rig. The tries of the first day are always shown on the old ones.
var ropes: Dictionary = {}
var people: Dictionary[String, NpcFigure] = {}
var _poses: Dictionary[String, TrapezePoses] = {}
var _bars: Array[Node3D] = []
var _net: ShaderMaterial
var _bag: Node3D
var _bag_line: Node3D
var _pole: Node3D
var _slide: Node3D
var _rope: Node3D
var _hook: Node3D
var _hat: Node3D
var _hat_s: float = -1.0
## Slice 1035. Who hangs from the catcher's bar instead of Bruno, or null. Bruno is in the ring then.
var catcher: PlayerFigure
var _ringmaster: bool = false


func _init() -> void:
	name = "Trapeze"
	RoundKit.node(self, "Rig", "catch_rig", _rig)
	RoundKit.node(self, "Platform", "catch_platform", _platform)
	for side: int in 2:
		var bar := Node3D.new()
		bar.name = "Bar%d" % side
		bar.position = CatchAct.hook(-1.0 if side == 0 else 1.0)
		add_child(bar)
		RoundKit.node(bar, "Ropes", "catch_bar_%d" % side, _bar.bind(side))
		_bars.append(bar)
	hang_ropes(false)
	_make_net()
	_bag = RoundKit.node(self, "Sandbag", "catch_bag", _draw_bag)
	_bag_line = RoundKit.node(self, "BagLine", "catch_bag_line", _draw_bag_line)
	_pole = RoundKit.node(self, "Pole", "catch_pole", _draw_pole, Vector3(CatchAct.tune().bag_x_m, 0, CatchAct.tune().row_z_m))
	_slide = RoundKit.node(_pole, "Slide", "catch_slide", _draw_slide)
	RoundKit.node(self, "Winch", "catch_winch", _draw_winch)
	_rope = RoundKit.node(self, "LiftRope", "catch_lift_rope", _draw_rope, LIFT)
	_hook = RoundKit.node(_rope, "LiftHook", "catch_lift_hook", _draw_hook, Vector3.DOWN)
	hang_bag(0.0, 0.0)


## Hangs the old ropes or the shorter ones. The shorter ones are made when they are first needed, with a
## walkway out to where the flyers have to stand now.
func hang_ropes(short: bool) -> void:
	if not ropes.is_empty() and ropes.short == short:
		return
	ropes = CleanCatch.rig(short)
	if short and not has_node(^"ShortRig"):
		RoundKit.node(self, "ShortRig", "catch_short_rig", _short_rig.bind(ropes))
		for side: int in 2:
			RoundKit.node(_bars[side], "ShortRopes", "catch_short_bar_%d" % side, _bar.bind(side, ropes))
	for side: int in 2:
		_bars[side].position = CleanCatch.down_rope(ropes, -1.0 if side == 0 else 1.0, 0.0, 0.0)
	_show_ropes()
	if has_node(^"ShortRig"):
		(get_node(^"ShortRig") as Node3D).visible = short


## The ropes that are in use now. The player's bar hangs higher than Bruno's, as they worked out.
func _show_ropes() -> void:
	var own: String = "OwnShortRopes" if ropes.short else "OwnRopes"
	if catcher != null and not _bars[1].has_node(own):
		var lengths: Dictionary = ropes.duplicate()
		lengths.bruno_bar_m = _own_bar_m()
		RoundKit.node(_bars[1], own, "catch_own_bar_%d" % int(ropes.short), _bar.bind(1, lengths))
	for side: int in 2:
		for node: Node in _bars[side].get_children():
			if String(node.name).ends_with("Ropes"):
				(node as Node3D).visible = node.name == (own if side == 1 and catcher != null else "ShortRopes" if ropes.short else "Ropes")


func _own_bar_m() -> float:
	return ropes.swing_m - OpeningNightQuest.tune().body_cm / 100.0


## Hangs `who` in Bruno's place, or with null gives it back to him.
func take_catcher(who: PlayerFigure) -> void:
	if who == catcher:
		return
	if catcher != null:
		catcher.visible = false
	catcher = who
	if catcher != null:
		catcher.visible = true
	_show_ropes()


## Where the flyers' bar is, or Bruno's, when its ropes are at `angle`.
func _bar_at(side: int, angle: float) -> Vector3:
	return CleanCatch.down_rope(ropes, -1.0, angle, ropes.bar_m) if side == 0 else CleanCatch.down_rope(ropes, 1.0, angle, ropes.bruno_bar_m)


## Where a flyer stands to take the bar.
func _edge() -> Vector3:
	return FLYER_M + Vector3(WALK_M if ropes.short else 0.0, 0, 0)


## Puts everybody in. `zaza` is only on the stage while she flies: on the floor she is a person to talk to.
func cast() -> void:
	for who: String in ["bruno", "flip", "dell", "zaza"]:
		var figure: NpcFigure = NpcFigure.make(who, true)
		figure.name = who.capitalize()
		add_child(figure)
		people[who] = figure
		_poses[who] = TrapezePoses.new(figure)
	_tags(false)


func _tags(shown: bool) -> void:
	for figure: NpcFigure in people.values():
		for tag: Node in figure.find_children("*", "Label3D", false, false) + figure.find_children("*", "Sprite3D", false, false):
			(tag as Node3D).visible = shown


## Nobody jumps: Bruno swings, the twins wait on the platform. `dropped` leaves the bag in the net.
## While somebody is being timed, `angles` says how far they swing and everybody else keeps still.
## "stand" is Flip on his feet, and "bag" is the test bag. `rope_m` is how far below the winch's wheel the
## middle of the bag hangs, or 0 while it isn't there.
func rest(time_s: float, dropped: bool, angles: Dictionary[String, float] = {}, rope_m: float = 0.0) -> void:
	_drop_hat()
	var angle: float = CleanCatch.swing_angle(ropes, time_s) * (CALM if GameSettings.reduced_effects() else 1.0)
	_bruno(angle if angles.is_empty() else angles.get("bruno", 0.0))
	_bars[0].rotation.z = 0.0
	for who: String in WAITS:
		if who == "flip" and angles.has("stand"):
			_poses[who].figure.set_process(false)
			_bars[0].rotation.z = angles["stand"]
			_poses[who].stand_on(_bar_at(0, angles["stand"]), angles["stand"], ROPE_Z)
		elif angles.has(who):
			_swing(who, angles[who])
		else:
			_wait(who)
	people["zaza"].visible = false
	bag(CatchAct.bag_s() if dropped else -1.0)
	hang_bag(rope_m, angles.get("bag", 0.0))


## Hangs the test bag from the winch with its middle `meters` below the wheel. With 0 only the hook is there.
func hang_bag(meters: float, angle: float) -> void:
	_bag.rotation.z = 0.0
	var long: float = maxf(meters - (BAG_RING_M - BAG_MIDDLE_M), 0.35)
	_rope.rotation.z = angle
	_rope.scale = Vector3(1, long, 1)
	_hook.scale = Vector3(1, 1.0 / long, 1)
	if meters <= 0.0:
		return
	_bag.visible = true
	_bag_line.visible = false
	_bag.rotation.z = angle
	_bag.position = LIFT + Basis(Vector3.BACK, angle) * Vector3.DOWN * (meters + BAG_MIDDLE_M)
	_sag([])


func _swing(who: String, angle: float) -> void:
	var pose: TrapezePoses = _poses[who]
	pose.figure.set_process(false)
	pose.shape(TrapezePoses.HANG)
	_bars[0].rotation.z = angle
	pose.hang(_bar_at(0, angle), angle)


## Puts Bruno on his feet in the ring, turned by `yaw`. He stays there until bruno_climbs.
func bruno_walks(at: Vector3, yaw: float, tilt: float = 0.0, speed_mps: float = 0.0) -> void:
	if not _ringmaster:
		_ringmaster = true
		_poses["bruno"].stand()
	people["bruno"].transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt), at)
	people["bruno"].speed_mps = speed_mps


func bruno_climbs() -> void:
	_ringmaster = false
	people["bruno"].speed_mps = 0.0


func _bruno(angle: float) -> void:
	_bars[1].rotation.z = angle
	if catcher != null:
		catcher.hang(CleanCatch.down_rope(ropes, 1.0, angle, _own_bar_m()), angle)
	if _ringmaster:
		return
	_poses["bruno"].hang_by_knees(_bar_at(1, angle), angle)


## The test bag `s` seconds after it is let go. Before 0 it still hangs from its line.
func bag(s: float) -> void:
	var at: float = CatchAct.BAG_FROM_M if s < 0.0 else CatchAct.bag(s)
	var net: float = CatchAct.tune().net_cm / 100.0
	_bag.visible = true
	_bag_line.visible = s < 0.0
	_pole.visible = true
	_bag.position = Vector3(CatchAct.tune().bag_x_m, at, CatchAct.tune().row_z_m)
	_sag([Vector3(CatchAct.tune().bag_x_m, CatchAct.tune().row_z_m, maxf(net - at, 0.0))])
	# The pole slides together under the bag and stays as short as it was pushed.
	var low: float = clampf(at, CatchAct.tune().stop_cm / 100.0, net) if s < CatchAct.lowest_s() else CatchAct.tune().stop_cm / 100.0
	low = net if s < 0.0 else low
	_slide.position.y = low - 0.02


## A try at `t` seconds: everybody where CatchAct says.
func show_try(attempt: int, t: float) -> void:
	var plan: Dictionary = CatchAct.tune().tries[attempt]
	var now: Dictionary = CatchAct.at(attempt, t)
	hang_ropes(false)
	_clear()
	_bruno(now.bruno)
	_bars[0].rotation.z = now.bar
	var pair: bool = plan.who.size() > 1
	var to: Dictionary = TrapezePoses.shape_for(now.part, now.along, int(plan.turns), pair)
	var hits: Array[Vector3] = []
	people["zaza"].visible = "zaza" in plan.who
	for who: String in WAITS:
		if who not in plan.who:
			_wait(who)
	for i: int in plan.who.size():
		var who: String = plan.who[i]
		var pose: TrapezePoses = _poses[who]
		var side: float = 0.0 if not pair else (-1.0 if i == 0 else 1.0)
		var aside := Vector3(0, 0, side * CatchAct.PAIR_M)
		pose.figure.set_process(false)
		pose.shape(to)
		match now.part:
			"stand", "swing":
				_on_bar(pose, now, aside)
			_:
				var turned: float = smoothstep(0.0, 0.45, now.along) if now.part == "fly" else 1.0
				# Lying on their sides, the twins are a shoulder's width higher in the net.
				var lift := Vector3(0, 0.05 * absf(side) * turned, 0)
				pose.set_down(now.at + aside + lift, now.tilt, side * PI * 0.36 * turned)
				if now.part == "net":
					hits.append(Vector3(now.net.x, now.net.y + aside.z, now.net.z))
	_sag(hits)
	if int(plan.turns) > 0:
		_steal_hat(attempt, t)
	else:
		_drop_hat()


## The bag and its pole are out of the way while somebody flies.
func _clear() -> void:
	hang_bag(0.0, 0.0)
	_bag.visible = false
	_bag_line.visible = false
	_pole.visible = false


## The catch that works, at `t` seconds: everybody where CleanCatch says.
func show_catch(who: String, t: float) -> void:
	take_catcher(null)
	_fly(who, CleanCatch.at(ropes, t), t - CleanCatch.catch_s(ropes), true)


## A turn of the player as the catcher, with Zaza.
func show_turn(turn: CatcherTurn, who: PlayerFigure) -> void:
	take_catcher(who)
	_fly("zaza", turn.now(), turn.act_s() - CleanCatch.catch_s(ropes), turn.meet())


## `held_s` is how long the two have held each other. Unless they `meet`, they don't reach for each other.
func _fly(who: String, now: Dictionary, held_s: float, meet: bool) -> void:
	_clear()
	_drop_hat()
	_bruno(now.bruno)
	_bars[0].rotation.z = now.bar
	people["zaza"].visible = who == "zaza"
	for other: String in WAITS:
		if other != who:
			_wait(other)
	var pose: TrapezePoses = _poses[who]
	pose.figure.set_process(false)
	pose.shape(TrapezePoses.catch_shape(now.part, now.along))
	if now.has("missed"):
		pose.shape(TrapezePoses.blend(TrapezePoses.REACH, TrapezePoses.LIE, smoothstep(0.0, 0.8, now.along)))
	# The player's palms are not exactly where Bruno's would be, so the flyer comes to them.
	var aside := Vector3.ZERO
	if catcher != null and meet:
		aside = _hands() - CleanCatch.bruno_palms(ropes, now.bruno)
	match now.part:
		"stand", "swing":
			_on_bar(pose, now, Vector3.ZERO)
		"fly":
			pose.set_down(now.at + aside * smoothstep(0.5, 1.0, now.along), now.tilt)
			if meet:
				_reach(pose, smoothstep(0.35, 1.0, now.along))
		"caught":
			# From where they met into a long hang from his hands.
			pose.hang(_hands(), now.bruno)
			var firm: float = smoothstep(0.0, CleanCatch.GRIP_S, held_s)
			if firm < 1.0:
				var held: Transform3D = pose.figure.transform
				var came: Dictionary = CleanCatch.at(ropes, CleanCatch.catch_s(ropes) - 0.0001)
				pose.set_down(came.at + aside, came.tilt)
				pose.figure.transform = pose.figure.transform.interpolate_with(held, firm)
			_reach(pose, 1.0)
		"drop":
			pose.set_down(now.at + aside * (1.0 - smoothstep(0.0, 0.4, now.along)), now.tilt)
		_:
			pose.set_down(now.at, now.tilt)
	var hits: Array[Vector3] = []
	if now.part == "net":
		hits.append(now.net)
	_sag(hits)


## Halfway between the catcher's palms.
func _hands() -> Vector3:
	return (_hand(0) + _hand(1)) * 0.5


func _hand(i: int) -> Vector3:
	if catcher != null:
		return catcher.palm(i)
	return people["bruno"].transform * _poses["bruno"].palm(i)


## Puts both palms into the catcher's, or `k` of the way there. The two face each other, so left takes right.
func _reach(pose: TrapezePoses, k: float) -> void:
	for i: int in 2:
		var mine: Vector3 = pose.figure.transform * pose.palm(i)
		var his: Vector3 = _hand(0) if (_hand(0).z - _hands().z) * (mine.z - pose.figure.position.z) > 0.0 else _hand(1)
		pose.hand_to(i, mine.lerp(his, k))


## On the platform with the bar in hand, and then hanging from it. `aside` is for two on one bar.
func _on_bar(pose: TrapezePoses, now: Dictionary, aside: Vector3) -> void:
	var bar: Vector3 = _bar_at(0, now.bar)
	var on: float = smoothstep(0.0, 0.16, now.along) if now.part == "swing" else 0.0
	pose.hang(bar + aside, now.bar)
	if on < 1.0:
		var held: Transform3D = pose.figure.transform
		var stood := Transform3D(Basis(Vector3.UP, -PI * 0.5), _edge() + aside)
		pose.figure.transform = Transform3D(Basis(stood.basis.get_rotation_quaternion().slerp(held.basis.get_rotation_quaternion(), on)), stood.origin.lerp(held.origin, on))
		for hand: int in 2:
			pose.hand_to(hand, bar + aside + Vector3(0, 0, NpcFigure.SIDES[1 - hand] * -0.16))


func _wait(who: String) -> void:
	if not people[who].is_processing():
		_poses[who].stand()
	people[who].position = WAITS[who]
	people[who].rotation = Vector3(0, -PI * 0.5 + (0.35 if who == "flip" else -0.45), 0)


## Zaza misses Bruno's hands and gets his hat.
func _steal_hat(attempt: int, t: float) -> void:
	var worn: Node3D = people["bruno"]._head.get_node_or_null("RoundHat")
	if worn == null:
		return
	if _hat_s < 0.0:
		_hat_s = hat_s(attempt)
	var hat: Vector3 = _hat_place(now_bruno(attempt, t))
	var near: float = 1.0 - smoothstep(0.0, 0.28, absf(t - _hat_s))
	if near > 0.0 and t <= _hat_s:
		var pose: TrapezePoses = _poses["zaza"]
		pose.hand_to(1, people["zaza"].transform * pose.palm(1) * (1.0 - near) + hat * near)
	if t < _hat_s:
		_drop_hat()
		return
	worn.visible = false
	if _hat == null:
		_hat = worn.duplicate() as Node3D
		_hat.visible = true
		var fore: Node3D = _poses["zaza"]._rig._fores[1]
		fore.add_child(_hat)
		_hat.transform = Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0.3)), _poses["zaza"]._rig._palm * 1.05)
		var middle: Vector3 = _middle_of(_hat)
		_hat.position -= _hat.basis * middle


func _drop_hat() -> void:
	if _hat != null:
		_hat.free()
		_hat = null
	var worn: Node3D = people["bruno"]._head.get_node_or_null("RoundHat")
	if worn != null:
		worn.visible = true


static func _middle_of(node: Node3D) -> Vector3:
	for part: Node in [node] + node.find_children("*", "MeshInstance3D", true, false):
		if part is MeshInstance3D:
			return (part as MeshInstance3D).get_aabb().get_center()
	return Vector3.ZERO


static func now_bruno(attempt: int, t: float) -> float:
	return CatchAct.bruno_angle(CatchAct.bruno_s(attempt, t))


## Roughly where Bruno's hat is: his head hangs this far under his bar.
static func _hat_place(angle: float) -> Vector3:
	return CatchAct.down_rope(1.0, angle, CatchAct.tune().bruno_bar_m + 1.28)


## When Zaza is nearest his hat.
static func hat_s(attempt: int) -> float:
	var from: float = CatchAct.tune().wait_s + CatchAct.swing_s(attempt)
	var best: float = from
	var least: float = INF
	for i: int in 120:
		var t: float = from + i * 0.01
		var gap: float = CatchAct.fall(attempt, i * 0.01).distance_to(_hat_place(now_bruno(attempt, t)))
		if gap < least:
			least = gap
			best = t
	return best


func _sag(hits: Array[Vector3]) -> void:
	var out := PackedVector3Array()
	for i: int in 3:
		var hit: Vector3 = hits[i] if i < hits.size() else Vector3.ZERO
		out.append(Vector3(hit.x, hit.y - CatchAct.tune().row_z_m if i < hits.size() else 0.0, hit.z))
	_net.set_shader_parameter("hits", out)


func _make_net() -> void:
	var t: Dictionary = CatchAct.tune()
	var cords: MeshInstance3D = RoundKit.node(self, "Net", "catch_net", _draw_net.bind(Vector2(t.net_x_m, t.net_z_m)),
		Vector3(0, t.net_cm / 100.0, t.row_z_m))
	var shader := Shader.new()
	shader.code = NET_CODE
	_net = ShaderMaterial.new()
	_net.shader = shader
	_net.set_shader_parameter("half_m", Vector2(t.net_x_m, t.net_z_m))
	cords.material_override = _net
	cords.extra_cull_margin = 2.0
	RoundKit.node(self, "NetPosts", "catch_posts", _draw_posts.bind(Vector2(t.net_x_m, t.net_z_m), t.net_cm / 100.0), Vector3(0, 0, t.row_z_m))


static func _draw_net(kit: RoundKit, half: Vector2) -> void:
	var tint: Color = CORD
	var wide: int = roundi(half.y * 2.0 / MESH_M)
	var long: int = roundi(half.x * 2.0 / MESH_M)
	for i: int in wide + 1:
		var z: float = lerpf(-half.y, half.y, float(i) / wide)
		var edge: bool = i == 0 or i == wide
		var line: Array[Vector3] = []
		for j: int in long + 1:
			line.append(Vector3(lerpf(-half.x, half.x, float(j) / long), 0, z))
		kit.tube(line, 0.032 if edge else 0.011, RED if edge else tint, 5 if edge else 3)
	for j: int in long + 1:
		var x: float = lerpf(-half.x, half.x, float(j) / long)
		var edge: bool = j == 0 or j == long
		var line: Array[Vector3] = []
		for i: int in wide + 1:
			line.append(Vector3(x, 0, lerpf(-half.y, half.y, float(i) / wide)))
		kit.tube(line, 0.032 if edge else 0.011, RED if edge else tint, 5 if edge else 3)


static func _draw_posts(kit: RoundKit, half: Vector2, high: float) -> void:
	for x: float in [-1.0, -0.34, 0.34, 1.0]:
		for z: float in [-1.0, 1.0]:
			var top := Vector3(x * half.x, high, z * (half.y + 0.05))
			var foot := Vector3(top.x, 0, z * (half.y + 0.32))
			kit.rod(foot, top + Vector3.UP * 0.10, 0.045, TEAL)
			kit.ball(Vector3.ONE * 0.15, GOLD, top + Vector3.UP * 0.14)
			kit.can(0.15, 0.11, 0.08, STEEL, foot)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.tube([Vector3(x * half.x, high, z * half.y), Vector3(x * (half.x + 0.55), high * 0.5, z * (half.y + 0.1)), Vector3(x * (half.x + 1.1), 0.05, z * (half.y + 0.2))] as Array[Vector3], 0.018, CORD, 5)
			kit.can(0.07, 0.04, 0.14, WOOD, Vector3(x * (half.x + 1.1), 0, z * (half.y + 0.2)))


static func _bar(kit: RoundKit, side: int, lengths: Dictionary = CatchAct.tune()) -> void:
	var long: float = lengths.bar_m if side == 0 else lengths.bruno_bar_m
	for z: float in [-ROPE_Z, ROPE_Z]:
		kit.rod(Vector3(0, 0, z), Vector3(0, -long, z), 0.017, CORD, 6)
		kit.ring(0.045, 0.016, STEEL, Vector3(0, -0.02, z), Vector3(90, 0, 0), 12)
		kit.can(0.026, 0.026, 0.26, RED if side == 0 else TEAL, Vector3(0, -long + 0.01, z))
		kit.ball(Vector3.ONE * 0.085, GOLD, Vector3(0, -long, z))
	kit.rod(Vector3(0, -long, -0.56), Vector3(0, -long, 0.56), 0.023, WOOD, 10)
	kit.rod(Vector3(0, -long, -0.42), Vector3(0, -long, 0.42), 0.027, CANVAS, 10)


## Two striped beams across, each on its own cables, with the hooks under them.
static func _rig(kit: RoundKit) -> void:
	var t: Dictionary = CatchAct.tune()
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = CatchAct.hook(side) + Vector3.UP * 0.13
		for i: int in 8:
			kit.rod(at + Vector3(0, 0, -1.6 + i * 0.4), at + Vector3(0, 0, -1.2 + i * 0.4), 0.085, RED if i % 2 == 0 else CANVAS, 12)
		for z: float in [-1.6, 1.6]:
			kit.ball(Vector3.ONE * 0.24, GOLD, at + Vector3(0, 0, z))
			kit.rod(at + Vector3(0, 0.05, z), Vector3(at.x * 0.72, t.hook_m + 2.6, t.row_z_m + z * 0.6), 0.018, STEEL, 6)
	kit.rod(CatchAct.hook(-1.0) + Vector3(0, 0.2, 0), CatchAct.hook(1.0) + Vector3(0, 0.2, 0), 0.05, STEEL, 10)


## What the shorter ropes need: a beam for each bar, hung from the long rod between the old hooks, and the
## walkway from the platform out to the flyers' bar.
static func _short_rig(kit: RoundKit, on: Dictionary) -> void:
	var t: Dictionary = CatchAct.tune()
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = CleanCatch.down_rope(on, side, 0.0, 0.0) + Vector3.UP * 0.11
		for i: int in 6:
			kit.rod(at + Vector3(0, 0, -0.9 + i * 0.3), at + Vector3(0, 0, -0.6 + i * 0.3), 0.07, RED if i % 2 == 0 else CANVAS, 12)
		kit.ring(0.09, 0.022, GOLD, Vector3(at.x, t.hook_m + 0.2, at.z), Vector3(0, 0, 90), 14)
		for z: float in [-0.9, 0.9]:
			kit.ball(Vector3.ONE * 0.19, GOLD, at + Vector3(0, 0, z))
			kit.rod(at + Vector3(0, 0.04, z * 0.95), Vector3(at.x, t.hook_m + 0.15, at.z), 0.018, STEEL, 6)
	var from: float = PLATFORM.x + 0.66
	var to: float = FLYER_M.x + WALK_M + 0.32
	var floor_at := Vector3((from + to) * 0.5, PLATFORM.y, PLATFORM.z)
	kit.box(Vector3(to - from, 0.08, 0.95), WOOD, floor_at + Vector3(0, -0.04, 0), Vector3.ZERO, 0.10, 0.03)
	kit.box(Vector3(to - from + 0.03, 0.10, 0.99), RED, floor_at + Vector3(0, -0.12, 0), Vector3.ZERO, 0.10, 0.04)
	var planks: int = 13
	for i: int in planks:
		kit.square_box(Vector3(0.012, 0.004, 0.86), WOOD.darkened(0.28), Vector3(lerpf(from, to, (i + 0.5) / planks), PLATFORM.y + 0.001, PLATFORM.z))
	for x: float in [from + 1.1, to - 0.14]:
		for z: float in [-0.47, 0.47]:
			kit.rod(Vector3(x, PLATFORM.y - 0.12, PLATFORM.z + z), Vector3(x, t.hook_m + 0.13, PLATFORM.z + z * 1.9), 0.016, CORD, 6)
			kit.ball(Vector3.ONE * 0.11, GOLD, Vector3(x, PLATFORM.y - 0.10, PLATFORM.z + z))


static func _platform(kit: RoundKit) -> void:
	var at: Vector3 = PLATFORM
	kit.box(Vector3(1.36, 0.10, 2.7), WOOD, at + Vector3(0, -0.05, 0), Vector3.ZERO, 0.22, 0.03)
	for i: int in 5:
		kit.square_box(Vector3(0.012, 0.004, 2.5), WOOD.darkened(0.28), at + Vector3(-0.5 + i * 0.25, 0.001, 0))
	kit.box(Vector3(1.40, 0.15, 2.74), RED, at + Vector3(0, -0.16, 0), Vector3.ZERO, 0.24, 0.05)
	for i: int in 7:  # A scalloped edge, like a tent's.
		kit.ball(Vector3(0.07, 0.24, 0.34), GOLD if i % 2 == 0 else CANVAS, at + Vector3(0.69, -0.24, -1.14 + i * 0.38))
	for z: float in [-1.15, 1.15]:
		kit.rod(Vector3(at.x - 0.35, 0, at.z + z), Vector3(at.x - 0.35, at.y + 1.05, at.z + z), 0.06, TEAL, 12)
		kit.ball(Vector3.ONE * 0.19, GOLD, Vector3(at.x - 0.35, at.y + 1.12, at.z + z))
		kit.rod(Vector3(at.x - 0.35, at.y - 1.3, at.z + z), Vector3(at.x + 0.5, at.y - 0.2, at.z + z), 0.035, TEAL, 8)
	kit.rod(Vector3(at.x - 0.35, at.y + 0.85, at.z - 1.15), Vector3(at.x - 0.35, at.y + 0.85, at.z + 1.15), 0.03, GOLD, 8)
	for z: float in [-0.24, 0.24]:
		kit.rod(Vector3(at.x + 0.42, 0, at.z + 1.0 + z), Vector3(at.x + 0.42, at.y - 0.1, at.z + 1.0 + z), 0.026, CORD, 6)
	for i: int in 13:
		kit.rod(Vector3(at.x + 0.42, 0.3 + i * 0.36, at.z + 0.76), Vector3(at.x + 0.42, 0.3 + i * 0.36, at.z + 1.24), 0.022, WOOD, 6)


## A plump canvas bag; its lowest point is at the origin.
static func _draw_bag(kit: RoundKit) -> void:
	var sack := Color("#d9b27a")
	kit.lathe([Vector2(0, 0), Vector2(0.17, 0.02), Vector2(0.27, 0.10), Vector2(0.30, 0.24), Vector2(0.27, 0.40), Vector2(0.17, 0.52), Vector2(0.07, 0.57), Vector2(0.10, 0.64), Vector2(0.15, 0.70), Vector2(0.10, 0.70), Vector2(0, 0.66)] as Array[Vector2],
		[sack.darkened(0.10), sack.darkened(0.05), sack, sack, sack, sack, sack, sack.lightened(0.08), sack.lightened(0.08), sack.darkened(0.2)] as Array[Color], Vector3.ZERO, Vector3.ZERO, 18)
	kit.ring(0.075, 0.022, RED, Vector3(0, 0.57, 0), Vector3.ZERO, 16)
	kit.on_ball(0.302, Vector3(0, 0, 1), Vector2(0.24, 0.20), CANVAS, Vector3(0, 0.25, 0))
	kit.ring(0.05, 0.014, CORD, Vector3(0, 0.76, 0), Vector3(90, 0, 0), 12)


## What the bag hangs from before it is dropped: a line from the long bar between the two hooks.
static func _draw_bag_line(kit: RoundKit) -> void:
	var t: Dictionary = CatchAct.tune()
	kit.rod(Vector3(t.bag_x_m, CatchAct.BAG_FROM_M + BAG_RING_M, t.row_z_m), Vector3(t.bag_x_m, t.hook_m + 0.2, t.row_z_m), 0.02, CORD, 8)
	kit.ring(0.07, 0.02, STEEL, Vector3(t.bag_x_m, t.hook_m + 0.2, t.row_z_m), Vector3(0, 0, 90), 14)


## One meter of rope, hanging down. It is stretched to the length it should have.
static func _draw_rope(kit: RoundKit) -> void:
	kit.rod(Vector3.ZERO, Vector3.DOWN, 0.02, CORD, 8)


static func _draw_hook(kit: RoundKit) -> void:
	kit.ball(Vector3(0.10, 0.12, 0.10), RED, Vector3(0, 0.05, 0))
	kit.ring(0.045, 0.014, STEEL, Vector3(0, -0.02, 0), Vector3(90, 0, 90), 12)


## The winch on the floor, its rope up to the wheel, and the wheel on its bracket under the beam.
static func _draw_winch(kit: RoundKit) -> void:
	var beam: float = CatchAct.tune().hook_m + 0.13
	var top: Vector3 = LIFT + Vector3(0, 0.13, 0)
	for side: float in [-0.11, 0.11]:
		kit.rod(LIFT + Vector3(0, 0, side), Vector3(LIFT.x, beam, LIFT.z + side), 0.024, STEEL, 8)
		kit.can(0.15, 0.15, 0.022, TEAL, LIFT + Vector3(0, 0, side - 0.011), Vector3(90, 0, 0))
	kit.rod(Vector3(LIFT.x, beam, LIFT.z - 0.17), Vector3(LIFT.x, beam, LIFT.z + 0.17), 0.105, STEEL, 12)
	kit.rod(LIFT + Vector3(0, 0, -0.15), LIFT + Vector3(0, 0, 0.15), 0.03, GOLD, 10)
	kit.ring(0.10, 0.035, WOOD, LIFT, Vector3(90, 0, 0), 20)
	var drum: Vector3 = WINCH + Vector3(0, 0.58, 0)
	kit.rod(top, drum + Vector3(0, 0.12, 0), 0.018, CORD, 6)
	kit.box(Vector3(0.78, 0.09, 0.62), WOOD, WINCH + Vector3(0, 0.045, 0), Vector3.ZERO, 0.12, 0.03)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * 0.27, 0.07, 0)
		kit.rod(WINCH + foot + Vector3(0, 0, -0.22), drum + Vector3(side * 0.27, 0, 0), 0.042, RED, 10)
		kit.rod(WINCH + foot + Vector3(0, 0, 0.22), drum + Vector3(side * 0.27, 0, 0), 0.042, RED, 10)
		kit.ball(Vector3.ONE * 0.15, GOLD, drum + Vector3(side * 0.27, 0, 0))
		kit.can(0.19, 0.19, 0.03, TEAL, drum + Vector3(side * 0.20 - 0.015, 0, 0), Vector3(0, 0, -90))
	kit.rod(drum + Vector3(-0.2, 0, 0), drum + Vector3(0.2, 0, 0), 0.085, WOOD, 16)
	for i: int in 9:
		kit.ring(0.105, 0.02, CORD, drum + Vector3(-0.16 + i * 0.04, 0, 0), Vector3(0, 0, 90), 16)
	# The handle is on the side where the player stands.
	kit.rod(drum + Vector3(0.27, 0, 0), drum + Vector3(0.42, 0, 0), 0.026, STEEL, 8)
	kit.rod(drum + Vector3(0.42, 0, 0), drum + Vector3(0.42, 0.20, 0.12), 0.026, STEEL, 8)
	kit.rod(drum + Vector3(0.40, 0.20, 0.12), drum + Vector3(0.58, 0.20, 0.12), 0.036, GOLD, 10)


## The outer half of the measuring pole, on its foot.
static func _draw_pole(kit: RoundKit) -> void:
	kit.can(0.24, 0.19, 0.07, RED)
	kit.can(0.055, 0.055, 0.78, TEAL, Vector3(0, 0.05, 0))
	kit.ring(0.055, 0.018, GOLD, Vector3(0, 0.82, 0))


## The half that slides: its flat top is at the origin. A band for every 10 cm.
static func _draw_slide(kit: RoundKit) -> void:
	for i: int in 12:
		kit.can(0.034, 0.034, 0.10, CANVAS if i % 2 == 0 else RED, Vector3(0, -0.13 - i * 0.10, 0))
	kit.can(0.11, 0.13, 0.04, GOLD, Vector3(0, -0.035, 0))
