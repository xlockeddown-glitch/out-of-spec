extends Node3D

const INK := Color("#433354")
const SUN := Color("#ffbd4a")
const MILK := Color("#fff3ce")
const POP := Color("#f05360")
const PRINTS: Dictionary[String, String] = {
	"hen": "  rr   /  rww  /  wwkss/w wwwr /wwwww  / www   /  s s  ",
	"sock": "   www /   rrr /   www /   rrr /  wwww / srrrw / ssrr  ",
	"kettle": "  kkk  / k   k /  sss  /srrrrsk/ sswrsk/  sssk /  kkk  ",
	"wheel": "  kkk  / ksssk /kswkwsk/ksksksk/kswkwsk/ ksssk /  kkk  ",
	"moth": " k   k /w k k w/wrwswrw/ ww sww/ rwswr / ww ww / w   w ",
	"turnip": " ww  w /  www  /  www  / rrrrr / rwrrr /  rrr  /   r   "
}
var walkers: FarmWalkers
var flight: Kites
var rack := StaticBody3D.new()
var ribbon := Label3D.new()
var flying: Dictionary[String, MeshInstance3D] = {}
var sock: MeshInstance3D
var angle: float = 0.0
var clock: float = 0.0

func _ready() -> void:
	add_child(rack)
	var solid := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 1.0, 0.4)
	solid.shape = shape
	solid.position.y = 0.5
	rack.add_child(solid)
	RoundKit.node(rack, "Rack", "kite_rack", _rack)
	add_child(ribbon)
	ribbon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ribbon.font_size = 40
	ribbon.pixel_size = 0.009
	ribbon.outline_size = 12
	ribbon.modulate = MILK
	ribbon.outline_modulate = INK
	GameState.world_seed_changed.connect(_place)
	GameState.terrain_changed.connect(_place)
	GameState.kites_changed.connect(_record)
	GameState.farm_loaded.connect(_record)
	_place()
	_record()

func _place() -> void:
	var at: Vector2 = Kites.rack(GameState.world_seed)
	rack.position = Vector3(at.x, Terrain.height(at, GameState.dug), at.y)
	var mast: Vector2 = EnvScatter.fixed_props(GameState.world_seed)[0].at
	ribbon.position = Vector3(mast.x + 0.2, Terrain.height(mast, GameState.dug) + 4.4, mast.y + 0.6)

func _record() -> void:
	var best: Dictionary = GameState.kite_best
	ribbon.visible = not best.is_empty()
	if ribbon.visible:
		ribbon.text = "%s\n%d meters" % [best.name, best.height]
		if not ribbon.has_node("Prize"):
			RoundKit.node(ribbon, "Prize", "kite_prize", func(kit: RoundKit) -> void:
				for i: int in [-1, 1]:
					kit.rod(Vector3.ZERO, Vector3(i * 0.18, -0.7, 0), 0.09, POP, 4)
				kit.can(0.24, 0.24, 0.12, SUN, Vector3.ZERO, Vector3(90, 45, 0), 10))

func target() -> Dictionary:
	if not Kites.near_rack(GameState, GameState.local_player_id):
		return {}
	return {"kite": true, "at": rack.position + Vector3.UP, "action": &"interact", "verb": Kites.DUST if Kites.storm(GameState) else "Fly a kite"}

static func _rack(kit: RoundKit) -> void:
	for sign_x: int in [-1, 1]:
		kit.square_box(Vector3(0.1, 1, 0.4), INK, Vector3(0.3 * sign_x, 0.5, 0))
	kit.box(Vector3(0.68, 0.36, 0.38), SUN, Vector3(0, 0.44, 0))
	for i: int in [-1, 0, 1]:
		kit.frame = RoundKit.pose(Vector3(i * 0.18, 0.96, 0.1 * i), Vector3(0, 16, 45 - i * 12))
		kit.square_box(Vector3(0.46, 0.46, 0.045), [POP, MILK, Color.TURQUOISE][i + 1])
		kit.square_box(Vector3(0.18, 0.18, 0.055), SUN)

static func _skin(kit: RoundKit, id: String) -> void:
	var rows: Array[PackedVector3Array] = []
	for y: int in 12:
		var row := PackedVector3Array()
		var v: float = (y - 5.5) / 5.5
		for x: int in 12:
			var u: float = (x - 5.5) / 5.5
			row.append(Vector3(u * (1.03 - absf(v) * 0.88), -v * 1.14, 0.24 * (1 - u * u)))
		rows.append(row)
	var pixels: PackedStringArray = PRINTS[id].split("/")
	kit.cloth(rows, func(y: int, x: int) -> Color:
		if x in [0, 10] or y in [0, 10]:
			return SUN if (x + y) % 2 else MILK
		var mark: String = pixels[y - 2][x - 2] if x >= 2 and x <= 8 and y >= 2 and y <= 8 else " "
		return {"r": POP, "k": INK, "w": MILK, "s": SUN}.get(mark, Color("#25b9c1")))
	kit.rod(Vector3(0, -1.16, 0.2), Vector3(0, 1.16, 0.2), 0.035, INK)
	kit.tube(RoundKit.curve([Vector3.LEFT, Vector3(0, 0, 0.2), Vector3.RIGHT]), 0.035, INK)

func _process(delta: float) -> void:
	clock += delta
	if flight != null or angle != 0.0:
		_swing(delta)
	for who: String in flying.keys():
		if not GameState.kite_air.has(who) or not CoopWalkers.is_out_on_farm(who) or Kites.storm(GameState):
			flying[who].queue_free()
			flying.erase(who)
	if GameState.kite_air.is_empty() or Kites.storm(GameState):
		return
	for who: String in GameState.kite_air:
		if not CoopWalkers.is_out_on_farm(who):
			continue
		var person: Node3D = walkers.pet_target(who)
		var model: WalkerModel = person.model if person is Walker else person as WalkerModel
		if model == null:
			continue
		var air: Dictionary = GameState.kite_air[who]
		if not flying.has(who):
			if flying.size() >= 4:
				continue
			var sail := MeshInstance3D.new()
			add_child(sail)
			var thread := MeshInstance3D.new()
			thread.mesh = ImmediateMesh.new()
			sail.add_child(thread)
			flying[who] = sail
		var local: bool = who == GameState.local_player_id and flight != null
		var side: float = flight.side if local else air.side * 0.01
		var height: float = flight.height if local else air.height
		var sail: MeshInstance3D = flying[who]
		if sail.name != air.id + who:
			sail.name = air.id + who
			sail.mesh = RoundKit.made("kite_" + air.id, _skin.bind(air.id))
		var wobble: float = 0.0 if GameSettings.reduced_effects() else sin(clock * 9.0) * absf(side) * 0.16
		sail.rotation = Vector3(-0.5, PI / 4, -side * 0.35 + wobble)
		var hand: Vector3 = model._hands[1].global_position
		var at: Vector3 = hand + Vector3.UP * (2.1 + height * 0.19) + StormLook.WIND_DIRECTION * (2 + 2.5 * (1.0 - clampf(height / 10.0, 0.0, 1.0))) + Vector3(2, 0, -2) * side
		# Fold the last bit of line into the glove during launch and landing.
		if local:
			var span: float = clampf(minf(flight.age * 2, (Kites.SECONDS - flight.age) / (Kites.SECONDS - Kites.CLIMB)), 0.05, 1.0)
			at = hand.lerp(at, span)
			sail.scale = Vector3.ONE * span
		sail.position = at if local or sail.position == Vector3.ZERO else sail.position.lerp(at, minf(delta * 5, 1))
		_line(sail, hand, wobble)

func _line(sail: MeshInstance3D, hand: Vector3, wobble: float) -> void:
	var thread: ImmediateMesh = sail.get_child(0).mesh
	thread.clear_surfaces()
	thread.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i: int in 13:
		var t: float = i / 12.0
		thread.surface_add_vertex(sail.to_local(hand.lerp(sail.position, t) + Vector3.DOWN * t * (1 - t)))
	thread.surface_end()
	thread.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, RoundKit._material(RoundKit.MATTE))
	for i: int in 10:
		var sway: float = 0.0 if GameSettings.reduced_effects() else sin(clock * 4 - i * 0.6) * 0.12 + wobble
		thread.surface_set_normal(Vector3.BACK)
		thread.surface_set_color(POP if i % 3 else SUN)
		for edge: int in [-1, 1]:
			thread.surface_add_vertex(Vector3(edge * 0.055 + i * (0.06 + sway * 0.18), -1.1 - i * 0.14, 0.2))
	thread.surface_end()

# The sleeve is the part above the reel and left of the hoop in the cute mesh.
func _swing(delta: float) -> void:
	if not is_instance_valid(sock):
		var mast: Node = get_node_or_null("../EnvDressing/Permanent/WindSock")
		if mast == null:
			return
		sock = mast.find_children("*", "MeshInstance3D", true, false).front()
		var shader := Shader.new()
		shader.code = """shader_type spatial;
			uniform vec4 tint : source_color;
			instance uniform float swing;
			void vertex() {
				// The hoop spans x -0.2 to 0.2: only the sleeve beyond it moves, bending more toward the tip.
				if (VERTEX.y > 10.0 && VERTEX.x < -0.2) {
					float bend = swing * clamp((-VERTEX.x - 0.2) / 6.8, 0.0, 1.0);
					float c = cos(bend), s = sin(bend);
					mat2 turn = mat2(vec2(c,s),vec2(-s,c));
					VERTEX.xz = turn * VERTEX.xz;
					NORMAL.xz = turn * NORMAL.xz;
				}
			}
			void fragment() { ALBEDO = tint.rgb; }"""
		for i: int in sock.mesh.get_surface_count():
			var mat := ShaderMaterial.new()
			mat.shader = shader
			mat.set_shader_parameter("tint", sock.get_active_material(i).albedo_color)
			sock.set_surface_override_material(i, mat)
	var direction: int = flight.gust(Kites.LEAD) if flight != null else 0
	angle = move_toward(angle, direction * 1.4, delta * 8.0)
	sock.set_instance_shader_parameter("swing", angle)
