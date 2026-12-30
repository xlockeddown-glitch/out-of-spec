class_name UmbraFlagPlace
extends UmbraStonePlace
## The Society's flag (slice 567): a standing stone's ground with the flag where the stone would be, and
## all eleven round it, each behind a white card with the Sun's own picture on it. When the pass of the
## flag's number comes, the ring sits whole on every card, and the host hears of it.
## The looks and the seconds are [PLACEHOLDER].

const VIEW_UP_M: float = 1.6  # The camera looks higher, so that all eleven are on the screen.
const POLE_M: float = 3.0
const ARC_M: float = 4.3
const ARC_RAD: float = 3.5  # How much of a circle the eleven take, open toward the camera.
const CARD_AT := Vector3(0, 0.74, -0.86)  # Before each person, who looks along -Z.
const CARD_SIZE := Vector2(0.72, 0.54)
const CLOTH := Color("#d0663f")
const POLE := Color("#7a5138")
## Seconds after the ring has gone: nobody claps, everybody does, Hester speaks, and it is over.
const HUSH_S: float = 2.5
const CLAP_S: float = 3.5
const SPEAK_S: float = 5.0
const RETRY_S: float = 1.0
const SOON_S: float = 60.0

const PICTURE_CODE: String = "shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec2 moon = vec2(9.0);
uniform float moon_size = 0.58;
uniform float lit = 1.0;
uniform vec4 paper : source_color;
uniform vec4 sun : source_color;
uniform float aspect = 1.33;
void fragment() {
	vec2 at = (UV - 0.5) * vec2(aspect, 1.0) / 0.4;
	float soft = max(fwidth(at.x), 0.015);
	float disk = 1.0 - smoothstep(1.0 - soft, 1.0 + soft, length(at));
	float bite = 1.0 - smoothstep(moon_size - soft, moon_size + soft, length(at - moon));
	ALBEDO = mix(paper.rgb, sun.rgb, disk * (1.0 - bite) * lit);
}"

var people: Array[NpcFigure] = []
var _picture: ShaderMaterial
var _sign: Label3D
var _bubble: Label3D
var _cloth: Node3D
var _shown: String = "?"
var _saw: int = -1  # The window whose ring stood on these cards with the player here.
var _step: int = 0
var _other: int = -1
var _ask_in: float = 0.0
var _asking: bool = false


static func words(key: String) -> String:
	return UmbraEdge.line("flag/" + key)


## The flag in place of the stone, and the eleven.
func _build_stone() -> void:
	_scene.camera.v_offset = VIEW_UP_M
	process_priority = 1  # The clapping goes over the figures' own frame.
	var flag: Node3D = _part("Flag", Vector3.ZERO)
	RoundKit.node(flag, "Pole", "umbra_flag_pole", _draw_pole)
	_cloth = Node3D.new()
	_cloth.position = Vector3(0.0, POLE_M - 0.08, 0.0)
	_cloth.rotation.y = PI / 4.0  # Flat to the camera.
	flag.add_child(_cloth)
	RoundKit.node(_cloth, "Cloth", "umbra_flag_cloth", _draw_cloth)
	ClaimPatch.solid(flag, Vector3(0.7, 2.0, 0.7))
	_sign = _label(Vector3.UP * (POLE_M + 0.7))
	_bubble = _label(Vector3.ZERO)
	_picture = ShaderMaterial.new()
	_picture.shader = Shader.new()
	_picture.shader.code = PICTURE_CODE
	_picture.set_shader_parameter(&"paper", Color("#fffaf0"))
	_picture.set_shader_parameter(&"sun", ScopeTheme.AMBER)
	_picture.set_shader_parameter(&"moon_size", UmbraSky.num("sky/moon_km") / UmbraSky.num("sky/blur_km"))
	_picture.set_shader_parameter(&"aspect", CARD_SIZE.x / CARD_SIZE.y)
	for i: int in UmbraQuests.PLACES.size():
		_stand(i)


func _label(at: Vector3) -> Label3D:
	var label: Label3D = ClaimPatch.label("", 32, NameTag.PIXEL)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = _on_ground(Vector3.ZERO) + at
	label.no_depth_test = true
	add_child(label)
	return label


## Hester and Desmond stand in the middle, the nine to both sides.
static func place_of(i: int) -> Vector2:
	var seat: int = [5, 6, 4, 7, 3, 8, 2, 9, 1, 10, 0][i]
	return AWAY.rotated((seat / 10.0 - 0.5) * ARC_RAD) * ARC_M


func _stand(i: int) -> void:
	var person: NpcFigure = NpcFigure.make(UmbraPeople.IDS[i]) if i < UmbraQuests.FIRST_MEMBER else UmbraPeople.make_member(i - UmbraQuests.FIRST_MEMBER)
	add_child(person)
	var at: Vector2 = place_of(i)
	person.position = _on_ground(Vector3(at.x, 0, at.y))
	# Half to the flag, half to the camera, so that faces and cards are seen.
	var ahead: Vector2 = (-at.normalized() - AWAY * 1.4).normalized()
	person.rotation.y = atan2(-ahead.x, -ahead.y)
	person.set_mood("neutral")
	(person.get_node("MoodIcon") as Node3D).hide()
	(person.get_node("NameTag") as Node3D).visible = i < UmbraQuests.FIRST_MEMBER
	people.append(person)
	ClaimPatch.solid(person, Vector3(0.9, 1.9, 0.9))
	var stand := Node3D.new()
	stand.name = "Card"
	person.add_child(stand)
	stand.position = CARD_AT
	stand.rotation_degrees = Vector3(28, 180, 0)  # Leaned back, its face away from its owner.
	RoundKit.node(stand, "Shape", "umbra_flag_card", _draw_card)
	var picture := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = CARD_SIZE - Vector2.ONE * 0.05
	picture.mesh = quad
	picture.material_override = _picture
	picture.position.z = 0.024
	picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stand.add_child(picture)


static func _draw_card(k: RoundKit) -> void:
	k.box(Vector3(CARD_SIZE.x + 0.06, CARD_SIZE.y + 0.06, 0.035), Color("#f3e6cf"), Vector3.ZERO, Vector3.ZERO, 0.05)
	k.rod(Vector3(0, -0.24, -0.03), Vector3(0, -0.92, 0.34), 0.026, POLE, 8)


static func _draw_pole(k: RoundKit) -> void:
	k.rod(Vector3(0, -0.2, 0), Vector3(0, POLE_M, 0), 0.05, POLE, 12)
	k.ball(Vector3.ONE * 0.17, UmbraCamp.LAMP, Vector3(0, POLE_M + 0.05, 0))
	for i: int in 7:
		var way: Vector2 = Vector2.from_angle(TAU * i / 7.0)
		var wide: float = 0.34 + 0.07 * (i % 3)
		k.ball(Vector3(wide, 0.26, wide * 0.85), Color("#9b8172").lerp(Color("#c08a68"), (i % 4) / 4.0), Vector3(way.x * 0.3, 0.07, way.y * 0.3), Vector3(0, i * 41.0, 0))


## A pennant with the ring of Sun on it.
static func _draw_cloth(k: RoundKit) -> void:
	k.box(Vector3(1.3, 0.8, 0.035), CLOTH, Vector3(0.7, -0.45, 0), Vector3.ZERO, 0.09)
	for z: float in [-0.022, 0.022]:
		k.ring(0.21, 0.05, Color("#ffd98a"), Vector3(0.72, -0.45, z), Vector3(90, 0, 0), 24)


# No meter stands here, and the cards need no walking up to.
func _build_shelf() -> void:
	pass


func _build_card() -> void:
	card = UmbraSunCard.new(null, Callable())
	card.post = post
	card.near = func() -> bool: return true
	add_child(card)


func _refresh() -> void:
	_pad_prompt = Controls.shown_pad()
	_shown = "?"


# --- The show ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	var now: float = GameClock.elapsed_days
	var k: int = UmbraPass._window(now)
	var pass_number: int = UmbraSky.pass_of(k)
	var flagged: int = int(GameState.umbra_state.flag_pass)
	var t: float = UmbraPass._seconds_from(k, now)
	_picture_frame(now)
	_sign_frame(now, k, t, pass_number, flagged)
	_cloth.scale.y = 1.0 if GameSettings.reduced_effects() else 1.0 + 0.03 * sin(now * GameClock.DEFAULT_SECONDS_PER_DAY * 2.0)
	var ring: float = UmbraEdge.num("ring_s")
	if pass_number > 0 and pass_number == flagged:
		if absf(t) <= ring:
			_saw = k
		if _saw == k and t > ring:
			_after(t - ring, delta)
			return
	elif pass_number > 0 and _other != k and t > ring and t < SOON_S:
		_other = k
		_scene._toast(words("other").format({"seen": SP811.integer(pass_number), "pass": SP811.integer(flagged)}))
	_step = 0
	_bubble.hide()


## The Sun's picture on all the cards at once.
func _picture_frame(now: float) -> void:
	var seen: Dictionary = UmbraPass.at_card(now, post)
	var moon := Vector2(9, 9)
	if not seen.is_empty():
		moon = seen["at"] / (UmbraSky.num("sky/blur_km") / 2.0)
	_picture.set_shader_parameter(&"moon", moon)
	var hour: float = GameClock.get_hour()
	_picture.set_shader_parameter(&"lit", 1.0 if hour > sun._dawn_hour and hour < sun._dusk_hour else 0.0)


func _sign_frame(now: float, k: int, t: float, pass_number: int, flagged: int) -> void:
	var said: String = words("soon")
	if pass_number == flagged and (absf(t) <= UmbraEdge.num("ring_s") or _step in [1, 2, 3]):
		said = ""  # The cards say it.
	elif pass_number != flagged or t > UmbraEdge.num("ring_s") or t < -SOON_S:
		var next: int = UmbraEdge.next_window(flagged, now)
		if next < 0:
			return
		var when: Dictionary = UmbraEdge.when(next)
		when.pass = SP811.integer(flagged)
		said = words("wait").format(when)
	if _shown != said:
		_shown = said
		_sign.text = said


## `after` seconds since the ring has gone.
func _after(after: float, delta: float) -> void:
	var step: int = 1 if after < HUSH_S else (2 if after < HUSH_S + CLAP_S else (3 if after < HUSH_S + CLAP_S + SPEAK_S else 4))
	if step != _step:
		_step = step
		if step < 3:
			_scene._toast(words("silence" if step == 1 else "clap"))
		for person: NpcFigure in people:
			person.set_mood("happy" if step >= 2 else "neutral")
		_bubble.visible = step == 3
		if step == 3:
			_bubble.position = people[UmbraQuests.HESTER].position + Vector3.UP * 3.0
			_bubble.text = words("hester") + ": " + UmbraEdge.line("lovely")
	if step == 2:
		_clap(after)
	_ask_in -= delta
	if GameState.umbra_stage == "timed" and not _asking and _ask_in <= 0.0 and after < UmbraEdge.num("retry_for_s"):
		_ask_in = RETRY_S
		_asking = true
		# A host sees a guest a little late, and its clock is its own: ask again until it has noted the ring.
		await FarmCommands.request(&"umbra_do", [UmbraQuests.FLAG])
		_asking = false


## Both hands together before the chest, everybody in their own beat.
func _clap(after: float) -> void:
	for i: int in people.size():
		var arms: Array[Node3D] = people[i]._arms
		if arms.size() != 2:
			continue
		var beat: float = 0.5 if GameSettings.reduced_effects() else 0.5 + 0.5 * sin(after * 13.0 + i * 1.7)
		for side: int in 2:
			arms[side].rotation = Vector3(1.25, 0, -NpcFigure.SIDES[side] * lerpf(0.05, 0.6, beat))
