class_name NpcFigure
extends Node3D
## Feet at zero, facing -Z. To swap the boxes for a rounded model, assign
## body_builder a Callable taking the id and returning a fresh Node3D.
## The figure keeps both billboards and calls optional step(front) (-1..1,
## zero at rest) and set_mood(mood) on the replacement. Null uses boxes.

const IDS: Array[String] = ["bram", "lin", "kestrel", "tibby", "roz", "rill", "ondine", "nana", "bunting", "fizz", "otto", "pru", "odile", "merritt", "aurelia", "leopold"]
const NAMES := {"bram": "Bram", "lin": "Dr. Lin", "kestrel": "Kestrel", "tibby": "Dr. Tibby Overton", "roz": "Roz Tandy", "rill": "Rick Stewart", "ondine": "Captain Ondine Quill", "nana": "Nana Bea", "bunting": "Bunting Okafor-Lund",
	"fizz": "Fennimore “Fizz” Aldous", "otto": "Ottoline “Otto” Marsh-Yeboah", "pru": "Pru Glossop",
	"tamsin": "Tamsin Oduya", "ferro": "Ferro Aldana", "posy": "Posy Achterberg", "dov": "Dov Hamlin", "quade": "Hesper Quade",
	"aggie": "Aggie Tolliver", "wendell": "Wendell Pryce", "juniper": "Juniper Sato",
	"philippa": "Philippa Threlkeld", "bertram": "Bertram Ngo", "chet": "Chet",
	"odile": "Odile Brack",
	"merritt": "Merritt Upshaw", "aurelia": "Aurelia Penhallow", "leopold": "Leopold Penhallow", "taddy": "Taddy Marrow",
	"hester": "Hester Loveday", "desmond": "Desmond Oakes", "umbra_member": "Umbra Society",
	"edda": "Edda Fairweather", "tallulah": "Tallulah Pym",
	"zaza": "Nonna Zaza", "bruno": "Bruno Tolliver", "flip": "Flip Tolliver", "dell": "Dell Tolliver", "gus": "Gus Tolliver",
	"ilse": "Ilse Varga", "noor": "Noor Haddad", "mungo": "Mungo Reyes",
	"nettie": "Nettie Larkspur",
	"winifred": "Winifred Threlkeld", "alf": "Alf Tranter", "imogen": "Imogen Vale",
	"marit": "Marit Solberg", "ravi": "Ravi Menon", "delphine": "Delphine Okoro", "lowell": "Lowell Dunn",
	"mabs": "Mabs Dollop", "tobin": "Tobin Pockett", "bettina": "Bettina Thrum", "osric": "Osric Fenn"}
## Slice 1054: the people met in the underground places and at the Belt, with the height of
## their name tags in meters. They are models only, and keep their pose like the camp people.
const CAVE_PEOPLE: Dictionary[String, float] = {"ilse": 1.95, "noor": 2.05, "mungo": 1.95,
	"winifred": 1.95, "alf": 2.05, "imogen": 1.95,
	"marit": 1.95, "ravi": 2.05, "delphine": 2.05, "lowell": 2.05,
	"mabs": 2.0, "tobin": 2.05, "bettina": 1.95, "osric": 2.1}
const V := WalkerModel.VOXEL_M
const DARK := Color("#24232e")
const BRASS := Color("#ffca70")
const NAVY := Color("#2b3c65")
const COAT := Color("#c2e5d9")
const CLOAK := Color("#514565")
# Tibby's palette and proportions [PLACEHOLDER] (slice 376).
const CREAM := Color("#ffebc5")
const SUIT := Color("#508456")
const BOOTS := Color("#733f2c")
const PEACH := Color("#ffbb8c")
const RILL_SKIN := Color("#c8754b")
const RAINCOAT := Color("#f6ab1e")
const RUBBER := Color("#338880")
const MUSTARD := Color("#cf932c")
const SHIRT := Color("#eeddb9")
const QUILL_COAT := Color("#2f3d6b")
const QUILL_SKIN := Color("#b9773f")
const SIDES: Array[float] = [-1.0, 1.0]
const STRIDERS: Array[String] = ["tibby", "roz", "rill", "nana", "bunting", "fizz", "otto", "odile", "pru"]
const STRIDE_M := 0.05
const STRIDE_TURN := 0.42
## Slice 466: a story person's own model already stands in its pose (crossed arms, hands round a
## jar), so an arm only gives this much of what the walk and the moods ask of it: x for swing and
## reach, y for opening out. One pair an arm, left then right; a held thing stays within 0.12 m.
const CAMP_STRIDE_M := 0.06
const CAMP_GIVE: Dictionary[String, Array] = {
	"tamsin": [Vector2.ZERO, Vector2.ZERO],
	"ferro": [Vector2(0.2, 0.25), Vector2.ZERO],
	"posy": [Vector2.ZERO, Vector2.ZERO],
	"dov": [Vector2.ZERO, Vector2.ZERO],
	"quade": [Vector2(0.7, 0.7), Vector2(0.7, 0.7)],
	"aggie": [Vector2.ZERO, Vector2.ZERO],
	"wendell": [Vector2.ZERO, Vector2.ZERO],
	"juniper": [Vector2.ZERO, Vector2(0.7, 0.7)],
	"philippa": [Vector2.ZERO, Vector2.ZERO],
	"bertram": [Vector2.ZERO, Vector2.ZERO],
	"chet": [Vector2.ZERO, Vector2(0.35, 0.35)],
	"merritt": [Vector2.ZERO, Vector2.ZERO],
	"aurelia": [Vector2.ZERO, Vector2.ZERO],
	"taddy": [Vector2.ZERO, Vector2.ZERO],
	"leopold": [Vector2.ZERO, Vector2.ZERO],
	"hester": [Vector2.ZERO, Vector2.ZERO],
	"desmond": [Vector2.ZERO, Vector2.ZERO],
	"umbra_member": [Vector2.ZERO, Vector2.ZERO],
	"edda": [Vector2.ZERO, Vector2.ZERO],
	"tallulah": [Vector2.ZERO, Vector2.ZERO],
	"zaza": [Vector2(0.55, 0.55), Vector2(0.55, 0.55)],
	"bruno": [Vector2(0.55, 0.55), Vector2(0.55, 0.55)],
	"flip": [Vector2(0.55, 0.55), Vector2(0.55, 0.55)],
	"dell": [Vector2(0.55, 0.55), Vector2(0.55, 0.55)],
	"gus": [Vector2(0.55, 0.55), Vector2(0.15, 0.15)],
	"ilse": [Vector2.ZERO, Vector2(0.35, 0.35)],
	"noor": [Vector2.ZERO, Vector2(0.35, 0.35)],
	"mungo": [Vector2.ZERO, Vector2(0.35, 0.35)],
	"nettie": [Vector2(0.55, 0.55), Vector2(0.15, 0.15)],
	"winifred": [Vector2(0.35, 0.35), Vector2.ZERO],
	"alf": [Vector2(0.35, 0.35), Vector2.ZERO],
	"imogen": [Vector2.ZERO, Vector2.ZERO],
	"marit": [Vector2.ZERO, Vector2.ZERO],
	"ravi": [Vector2.ZERO, Vector2.ZERO],
	"delphine": [Vector2.ZERO, Vector2.ZERO],
	"lowell": [Vector2.ZERO, Vector2.ZERO],
	"mabs": [Vector2.ZERO, Vector2(0.35, 0.35)],
	"tobin": [Vector2.ZERO, Vector2.ZERO],
	"bettina": [Vector2(0.35, 0.35), Vector2(0.35, 0.35)],
	"osric": [Vector2(0.35, 0.35), Vector2.ZERO],
}
## Slice 474: B Shift wears trousers cut in one piece with the hips, so those stay where they are
## and the leg leans until its foot is this far out.
const CAMP_LEANERS: Array[String] = ["aggie", "bertram", "juniper", "wendell", "philippa", "chet", "merritt", "aurelia", "leopold", "taddy", "hester"]
const LEAN_M := 0.11
## The people of the story quests in their own colours; StoryPeople (slice 419) gives them their
## shapes. Not in IDS: they have no moods and no talk page. [PLACEHOLDER]
const CAMPERS := {
	"tamsin": {"scale": 0.72, "cloth": Color("#f0b02c"), "pants": Color("#6b7040"), "boots": Color("#7d6248"), "skin": Color("#8a5433"), "hair": Color("#33241f"), "trim": Color("#f0e2c4")},
	"ferro": {"scale": 0.76, "cloth": Color("#8a3426"), "pants": Color("#ad4430"), "boots": Color("#7d6248"), "skin": Color("#d08850"), "hair": Color("#5a3a26"), "trim": Color("#f0e2c4")},
	"posy": {"scale": 0.64, "cloth": Color("#6a8240"), "pants": Color("#96794e"), "boots": Color("#7d6248"), "skin": Color("#f0b688"), "hair": Color("#6e4428"), "trim": Color("#8fd13f")},
	"dov": {"scale": 0.8, "cloth": Color("#3f4d70"), "pants": Color("#3f4d70"), "boots": Color("#7d6248"), "skin": Color("#efb48a"), "hair": Color("#94602f"), "trim": Color("#b39a72")},
	"quade": {"scale": 0.78, "cloth": Color("#4a5d7c"), "pants": Color("#39465c"), "boots": Color("#2f2b33"), "skin": Color("#b97f5a"), "hair": Color("#a9a7ab"), "trim": Color("#e6b34a")},
	# B Shift (slice 420): cream shirts, one mustard overall between them, and a "B" on the pocket.
	"aggie": {"scale": 0.76, "cloth": SHIRT, "pants": MUSTARD, "boots": Color("#4a3029"), "skin": Color("#e3a077"), "hair": Color("#8d8b93"), "trim": MUSTARD},
	"wendell": {"scale": 0.8, "cloth": SHIRT, "pants": MUSTARD, "boots": Color("#4a3029"), "skin": Color("#e9b08a"), "hair": Color("#f1ede6"), "trim": MUSTARD},
	"juniper": {"scale": 0.72, "cloth": SHIRT, "pants": MUSTARD, "boots": Color("#4a3029"), "skin": Color("#f2bd94"), "hair": Color("#2c2430"), "trim": MUSTARD},
	# The Quiet House (slice 422).
	"philippa": {"scale": 0.72, "cloth": Color("#8f6fa8"), "pants": Color("#5b4a6b"), "boots": Color("#8a3f3a"), "skin": Color("#f0c8a8"), "hair": Color("#d9d6dc"), "trim": Color("#cf6f78")},
	"bertram": {"scale": 0.78, "cloth": Color("#4f6f78"), "pants": Color("#3a3d4c"), "boots": Color("#2f2b33"), "skin": Color("#c98f63"), "hair": Color("#2a2028"), "trim": Color("#fff6e6")},
	# Three Shifts as Chet (slice 437) [PLACEHOLDER].
	"chet": {"scale": 0.76, "cloth": Color("#c8ec3c"), "pants": Color("#4a5670"), "boots": Color("#5b3a2a"), "skin": Color("#eab48e"), "hair": Color("#9a5a2c"), "trim": Color("#ff8a2a")},
	# The Slowest Elevator (slice 540) [PLACEHOLDER].
	"merritt": {"scale": 0.78, "cloth": Color("#74396a"), "pants": Color("#4a2a45"), "boots": Color("#3c2430"), "skin": Color("#edbb9b"), "hair": Color("#b4b1bb"), "trim": Color("#f2dfb8")},
	"aurelia": {"scale": 0.72, "cloth": Color("#c08a2c"), "pants": Color("#9c6a5a"), "boots": Color("#7a4a2c"), "skin": Color("#f0c0a0"), "hair": Color("#d2cfd8"), "trim": Color("#f4e8d0")},
	"taddy": {"scale": 0.69, "cloth": Color("#875e72"), "pants": Color("#8f7a78"), "boots": Color("#b99b7c"), "skin": Color("#dda883"), "hair": Color("#a79fa3"), "trim": Color("#afc7c0")},
	"leopold": {"scale": 0.68, "cloth": Color("#cdb88f"), "pants": Color("#66673c"), "boots": Color("#7a4068"), "skin": Color("#edb592"), "hair": Color("#efebe6"), "trim": Color("#eadfc9")},
	# The Umbra Society (slice 572) [PLACEHOLDER].
	"hester": {"scale": 0.72, "cloth": Color("#e8a21c"), "pants": Color("#5c4b43"), "boots": Color("#4a3029"), "skin": Color("#dda883"), "hair": Color("#3b2824"), "trim": Color("#f0e2c4")},
	"desmond": {"scale": 0.76, "cloth": Color("#1f2a4e"), "pants": Color("#2b3040"), "boots": Color("#24232e"), "skin": Color("#d6a17b"), "hair": Color("#2b2426"), "trim": Color("#f0e2c4")},
	"umbra_member": {"scale": 0.72, "cloth": Color("#2f8f8b"), "pants": Color("#554d46"), "boots": Color("#3b3029"), "skin": Color("#d6a17b"), "hair": Color("#362a27"), "trim": Color("#f0e2c4")},
	# The side quests (slice 621) [PLACEHOLDER].
	"edda": {"scale": 0.8, "cloth": Color("#21544a"), "pants": Color("#532e21"), "boots": Color("#343039"), "skin": Color("#cd8c65"), "hair": Color("#c8d2d5"), "trim": Color("#e07136")},
	"tallulah": {"scale": 0.7, "cloth": Color("#355385"), "pants": Color("#355385"), "boots": Color("#00b5a5"), "skin": Color("#b86641"), "hair": Color("#361b28"), "trim": Color("#ffe3ab")},
	# The Tollivers (slice 1030) [PLACEHOLDER].
	"zaza": {"scale": 0.66, "cloth": Color("#6e2a63"), "pants": Color("#f4ead2"), "boots": Color("#6e2a63"), "skin": Color("#d8925f"), "hair": Color("#e8e9ee"), "trim": Color("#e8b23c")},
	"bruno": {"scale": 0.75, "cloth": Color("#f4ead2"), "pants": Color("#c8402f"), "boots": Color("#5b3428"), "skin": Color("#b06c45"), "hair": Color("#33231f"), "trim": Color("#c8402f")},
	"flip": {"scale": 0.72, "cloth": Color("#1f8a8c"), "pants": Color("#f4ead2"), "boots": Color("#1f8a8c"), "skin": Color("#efae82"), "hair": Color("#b9522a"), "trim": Color("#e8b23c")},
	"dell": {"scale": 0.72, "cloth": Color("#e2543f"), "pants": Color("#f4ead2"), "boots": Color("#e2543f"), "skin": Color("#efae82"), "hair": Color("#b9522a"), "trim": Color("#e8b23c")},
	"gus": {"scale": 0.73, "cloth": Color("#a8323a"), "pants": Color("#36405c"), "boots": Color("#2b2a33"), "skin": Color("#d08c62"), "hair": Color("#4a3a36"), "trim": Color("#e8b23c")},
	# Nettie Larkspur of the Try-Out Corner (slice 1130) [PLACEHOLDER].
	"nettie": {"scale": 0.68, "cloth": Color("#2f9e97"), "pants": Color("#5d6a8c"), "boots": Color("#e0705c"), "skin": Color("#8a5638"), "hair": Color("#d9dae2"), "trim": Color("#e3b04b")},
}
# Ellipsis, heart, zigzag, question mark, star.
const SYMBOLS := {
	"neutral": [".........",".........",".........","##.##.##.","##.##.##.",".........",".........",".........","........."],
	"happy": [".........",".###.###.","#########","#########","#########",".#######.","..#####..","...###...","....#...."],
	"grumpy": [".........","..##...##",".###..###","####.###.","##.####..","...###...","...##....",".........","........."],
	"worried": ["..#####..",".#######.",".##...##.",".....###.","...####..","...##....",".........","...##....","...##...."],
	"excited": ["....#....","...###...","...###...","#########",".#######.","..#####..","..#####..",".###.###.",".##...##."],
}

## Off the dome the name is bigger, so it stands this much higher, and the mood this far over it.
const FAR_TAG_M: float = 0.14
const FAR_ICON_M: float = 0.42

static var body_builder: Callable

var npc_id: String
var speed_mps: float = 0.0
var look_yaw: float = 0.0  # Slice 516b: the head alone turns this far to the left, over any pose.
var _body: Node3D
## Slice 1081: how somebody who is busy moves the arm they work with, and how much of that shows now (0 to 1).
var work: Dictionary = {}
var busy: float = 0.0
var _upper: Node3D
var _head: Node3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _cup: Node3D
var _knitting: bool = false
var _modelled: bool = false
var _hip_m: float = 3.0 * V
var _arm_rest: Vector2 = Vector2.ZERO
var _blink_ahead_s: float = 0.0
var _icon: Sprite3D
var _mood: String = ""
var _time: float = 0.0
var _phase: float = 0.0
var _poses: FigurePoses  # only once somebody asks for one
var _materials: Dictionary[Color, StandardMaterial3D] = {}


## `close` is for the dome's view, where the farm's names are far too big.
func _init() -> void:
	add_to_group(HeroNotice.ALIVE)


static func make(npc_id: String, close: bool = false, member: int = 0) -> NpcFigure:
	var figure := NpcFigure.new()
	figure.npc_id = npc_id
	var shown: String = NAMES.get(npc_id, npc_id)
	if npc_id == "umbra_member":
		member = clampi(member, 0, UmbraPeople.MEMBERS.size() - 1)
		shown = UmbraPeople.MEMBERS[member]["name"]
	if body_builder.is_valid():
		figure._body = body_builder.call(npc_id) as Node3D
	if figure._body == null:
		figure._build(member)
	else:
		figure.add_child(figure._body)
	figure._billboards(close, shown)
	figure.set_mood("neutral")
	return figure


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_time += delta
	var walking: bool = speed_mps > 0.1
	if walking:
		_phase = fmod(_phase + delta * speed_mps * PI / WalkerModel.STEP_M, TAU)
	else:
		_phase = 0.0
	var front: float = sin(_phase)
	if _upper == null:
		if _body.has_method("step"):
			_body.call("step", front)
		return
	if _poses != null:
		_poses.clear()
	var lift: float = 0.04 * absf(front) if walking else 0.012 * sin(_time * 2.4)
	var spread: float = 0.04
	var reach: float = 0.0
	_head.rotation = Vector3(0.10, 0, 0)
	_upper.rotation.x = 0.0
	match _mood:
		"happy":
			_head.rotation.z = 0.23
			spread = 0.52
		"grumpy":
			_head.rotation.x = -0.16
			_upper.rotation.x = -0.13
			reach = -0.35
		"worried":
			_head.rotation.z = -0.26
			_upper.rotation.x = 0.10
			reach = 0.95
		"excited":
			_head.rotation.x = 0.25
			spread = 2.05
			lift += 0.11 * absf(sin(_time * 6.0))
	_upper.position.y = _hip_m + lift
	if _modelled:
		CastArt.blink(_head, _time + _blink_ahead_s)
	for i: int in 2:
		var side: float = SIDES[i]
		_legs[i].position.z = side * front * WalkerModel.SWING_M
		if npc_id in STRIDERS and (_modelled or npc_id == "odile"):  # Slice 465: round thighs swing from the hip instead.
			_legs[i].position.z = side * front * STRIDE_M
			_legs[i].rotation.x = -side * front * STRIDE_TURN
		_arms[i].rotation = Vector3(reach + side * front * WalkerModel.ARM_SWING, 0, side * spread)
	if (CAMPERS.has(npc_id) or CAVE_PEOPLE.has(npc_id)) and _modelled:
		_camp_pose(front, reach, spread)
	elif CAMPERS.has(npc_id):
		StoryPeople.pose(npc_id, _arms, _legs, front, reach, spread, _time)
	if npc_id == "rill":
		# The bent arm keeps the clipboard against the chest.
		_arms[0].rotation = Vector3(-0.05 * front, 0, 0)
		if _modelled:  # The other hand stays on the hose, unless there is something to cheer about.
			_arms[1].rotation = Vector3(0.75, 0, 0.3) if spread > 1.0 else Vector3(clampf(reach, -0.1, 0.12) + front * 0.08, 0, 0)
	if _knitting:  # Slice 462: both hands stay on the needles, whatever she thinks of you.
		for i: int in 2:
			var click: float = 0.07 * sin(_time * 5.0 + i * PI)
			# Slice 465: the modelled hands are already folded in front of her, round the needles.
			_arms[i].rotation = Vector3(click * 0.4, 0, 0) if _modelled else Vector3(0.85 + click, 0, -SIDES[i] * 0.42)
	elif npc_id == "nana" and _modelled:
		# Folded hands open to either side; a cheer goes up in front of her.
		for i: int in 2:
			var swing: float = SIDES[i] * front * 0.12
			_arms[i].rotation = Vector3(0.95, 0, SIDES[i] * 0.45) if spread > 1.0 else Vector3(clampf(reach, 0.0, 0.3) + swing, 0, SIDES[i] * (spread - 0.04) * 0.5)
	if npc_id == "tibby" and _modelled:
		# The modelled arm is already up with the cup: a toast, never a cup in her own face.
		_arms[0].rotation = Vector3(minf(reach, 0.4) + _arms[0].rotation.x - reach, 0, -minf(spread, 0.7))
	if npc_id == "bunting" and _modelled:
		# The open arm greets already; the horn only lifts, and never swings into her chin.
		_arms[0].rotation = Vector3(clampf(reach, -0.1, 0.3) + front * 0.1, 0, -minf(spread - 0.04, 0.4))
		_arms[1].rotation = Vector3(0.4 if spread > 1.0 else clampf(reach, -0.3, 0.2) - front * 0.06, 0, 0.12 if spread > 1.0 else 0.0)
	if npc_id == "otto" and _modelled:
		# The thermometer stays clear of her face, and the other hand by her hip.
		_arms[0].rotation = Vector3(clampf(reach, -0.05, 0.25) + front * 0.1, 0, -clampf(spread - 0.04, 0.0, 0.3))
		_arms[1].rotation = Vector3(clampf(reach, -0.1, 0.12) - front * 0.05, 0, -clampf(spread - 0.04, 0.0, 0.1))
	if npc_id == "fizz" and _modelled:
		# The box stays up on his palm; the open hand sweeps out to the side to show it off.
		_arms[0].rotation = Vector3(clampf(reach, -0.12, 0.3) + front * 0.08, clampf(spread - 0.04, 0.0, 0.9), 0)
		_arms[1].rotation = Vector3(clampf(reach, -0.1, 0.12) - front * 0.05, 0, clampf(spread - 0.04, 0.0, 0.28))
	if npc_id == "pru":
		# Slice 496: her arms are full of posters. They only squeeze or loosen a little,
		# and her head stays between the paper in front and the ruler behind.
		_head.rotation.x = clampf(_head.rotation.x, -0.05, 0.12)
		var hug: float = clampf(reach, -0.04, 0.04) + front * 0.02
		for i: int in 2:
			_arms[i].rotation = Vector3(hug, 0, SIDES[i] * clampf(spread - 0.04, 0.0, 0.04))
	if npc_id == "odile":
		PuckerPeople.walk(_legs, _phase)
	if busy > 0.0:
		_arms[int(work.arm)].rotation.x += busy * (float(work.lift) + float(work.swing) * sin(_time * float(work.rate)))
		_head.rotation.x += busy * float(work.nod)
	if _poses != null:
		_poses.apply(delta, _time)
	_head.rotation.y += look_yaw
	if _cup != null:
		# Keep the tea level through a cheer (slice 376) and any pose.
		_cup.basis = (_body.basis.orthonormalized() * _upper.basis * _arms[0].basis).transposed()


## Slice 489: takes one of FigurePoses.ALL ("sit", "whistle", "wave", "swim") and keeps it; "" ends
## it. `at_once` skips the easing, for somebody who is already sitting when you arrive.
func act(pose: String, at_once: bool = false) -> void:
	if _upper == null or _arms.size() != 2 or _legs.size() != 2:
		return  # a body from body_builder moves itself
	if _poses == null:
		if pose == "":
			return
		_poses = FigurePoses.new(npc_id, _body, _upper, _head, _arms, _legs, _hip_m)
	_poses.begin(pose, at_once)
	advance(0.0)


## Slice 466: the story people's models keep the pose they were made in; see CAMP_GIVE.
func _camp_pose(front: float, reach: float, spread: float) -> void:
	for i: int in 2:
		var side: float = SIDES[i]
		var give: Vector2 = CAMP_GIVE[npc_id][i]
		_legs[i].position.z = side * front * CAMP_STRIDE_M
		_legs[i].rotation.x = -side * front * STRIDE_TURN
		if npc_id in ["tallulah", "nettie"]:  # Short legs and big shoes: she picks her foot up as it swings.
			_legs[i].position.y = _hip_m + 0.05 * maxf(side * front, 0.0)
		if npc_id in CAMP_LEANERS:
			var step: float = side * front * LEAN_M
			_legs[i].position = Vector3(_legs[i].position.x, maxf(_upper.position.y - _hip_m, 0.0), step)  # A hop takes the feet along.
			_legs[i].basis = Basis(Vector3.RIGHT, Vector3(0, 1, -step / _hip_m), Vector3.BACK)
		_arms[i].rotation = Vector3((reach + side * front * WalkerModel.ARM_SWING) * give.x, 0, side * ((spread - 0.04) * give.y + _arm_rest[i]))
	if npc_id == "juniper":  # Up to make her point, and down to rest or to walk.
		var down: float = StoryPeople.lowered(_time, front)
		_arms[0].rotation = Vector3(-front * WalkerModel.ARM_SWING * down, 0, StoryPeople.REST_RAD * down)


func set_mood(value: String) -> void:
	var next: String = value if SYMBOLS.has(value) else "neutral"
	if next == _mood:
		return
	_mood = next
	_icon.texture = _draw_icon(next)
	if _upper != null:
		advance(0.0)
	elif _body.has_method("set_mood"):
		_body.call("set_mood", next)


func mood() -> String:
	return _mood


func icon_mood() -> String:
	return _icon.texture.resource_name


func _billboards(close: bool, shown: String) -> void:
	var tag := NameTag.make(shown, close)
	tag.yields = true
	tag.position.y = 2.04 if npc_id == "tibby" else 2.46
	if npc_id == "roz":
		tag.position.y = 2.02
	elif npc_id == "rill":
		tag.position.y = 2.06
	elif npc_id == "ondine":
		tag.position.y = 2.3
	elif npc_id == "nana":
		tag.position.y = 2.06
	elif npc_id == "bunting":
		tag.position.y = 2.36
	elif HullabalooPeople.TAG_M.has(npc_id):
		tag.position.y = HullabalooPeople.TAG_M[npc_id]
	elif PuckerPeople.TAG_M.has(npc_id):
		tag.position.y = PuckerPeople.TAG_M[npc_id]
	elif CAVE_PEOPLE.has(npc_id):
		tag.position.y = CAVE_PEOPLE[npc_id]
	elif CAMPERS.has(npc_id):
		tag.position.y = 0.3 + 2.6 * float(CAMPERS[npc_id]["scale"])
	if not close:
		tag.position.y += FAR_TAG_M
	add_child(tag)
	_icon = Sprite3D.new()
	_icon.name = "MoodIcon"
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_icon.pixel_size = 0.024
	_icon.position.y = tag.position.y + (0.31 if close else FAR_ICON_M)
	add_child(_icon)
	if npc_id == "fizz" and _head != null:
		HullabalooPeople.fit_bowler(_head, tag, _icon, _modelled)


func _draw_icon(value: String) -> ImageTexture:
	var pixels := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	var rows: Array = SYMBOLS[value]
	for y: int in 9:
		for x: int in 9:
			if rows[y][x] == "#":
				pixels.fill_rect(Rect2i(x, y, 3, 3), DARK)
	for y: int in 9:
		for x: int in 9:
			if rows[y][x] == "#":
				pixels.set_pixel(x + 1, y + 1, Color("#fff19c"))
	var texture := ImageTexture.create_from_image(pixels)
	texture.resource_name = value
	return texture


# All construction coordinates are in walker voxels, relative to the joint.
func _joint(parent: Node3D, part: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = part
	node.position = at * V
	parent.add_child(node)
	return node


func _box(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	if not _materials.has(tint):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = 0.9
		_materials[tint] = material
	var box := BoxMesh.new()
	box.size = size * V
	box.material = _materials[tint]
	var part := MeshInstance3D.new()
	part.mesh = box
	part.position = at * V
	parent.add_child(part)
	return part


func _build(member: int) -> void:
	_body = _joint(self, "Body", Vector3.ZERO)
	_upper = _joint(_body, "Upper", Vector3(0, 3, 0))
	_head = _joint(_upper, "Head", Vector3(0, 2.2, 0))
	var face: String = UmbraPeople.MEMBERS[member]["head"] if npc_id == "umbra_member" else "a"
	if CastArt.has(npc_id, face):
		_hip_m = CastArt.build(npc_id, _body, _upper, _head, _arms, _legs, face)
		if npc_id == "umbra_member":
			UmbraPeople.tint(_body, member)
			_body.scale = Vector3.ONE * UmbraPeople.size_of(member)
			_arm_rest = UmbraPeople.arm_rest(member)
			_blink_ahead_s = CastArt.BLINK_EVERY_S * member / UmbraPeople.MEMBERS.size()
		_modelled = true
		_cup = _arms[0].get_node_or_null("Teacup")
		if _upper.has_node("Knitting"):
			_upper.get_node("Knitting").hide()  # until knit()
		if _head.has_node("WhistleUp"):
			_head.get_node("WhistleUp").hide()  # until act("whistle")
		return
	if npc_id == "nana":  # slice 462: round all over, so she is built apart.
		_nana()
		return
	if npc_id == "bunting":  # slice 427: as round, and twice as loud.
		_bunting()
		return
	if npc_id == "odile":
		_hip_m = PuckerPeople.build(_body, _upper, _head, _arms, _legs)
		_head.get_node("WhistleUp").hide()
		return
	if npc_id in ["fizz", "otto", "pru"]:
		HullabalooPeople.build(npc_id, _body, _upper, _head, _arms, _legs)
		return
	if npc_id in ElevatorPeople.IDS:  # Slice 540: they have more shapes than StoryPeople.
		_hip_m = StoryPeople.hip_m(npc_id)
		StoryPeople.build(npc_id, CAMPERS[npc_id], _body, _upper, _head, _arms, _legs, ElevatorPeople.new())
		return
	if npc_id in BurrowPeople.IDS:  # Slice 515a: so has Taddy.
		_hip_m = StoryPeople.hip_m(npc_id)
		StoryPeople.build(npc_id, CAMPERS[npc_id], _body, _upper, _head, _arms, _legs, BurrowPeople.new())
		return
	if CAMPERS.has(npc_id):
		_hip_m = StoryPeople.hip_m(npc_id)
		StoryPeople.build(npc_id, CAMPERS[npc_id], _body, _upper, _head, _arms, _legs)
		return
	var width: float = 2.9 if npc_id == "bram" else 2.0 if npc_id == "lin" else 2.5
	var cloth: Color = NAVY if npc_id == "bram" else COAT if npc_id == "lin" else CLOAK
	var hand: Color = Color("#d99b78") if npc_id == "bram" else DARK
	var pants: Color = NAVY if npc_id == "bram" else Color("#465464")
	var boots: Color = DARK
	if npc_id == "tibby":
		_body.scale = Vector3.ONE * 0.66
		width = 3.5
		cloth = CREAM
		hand = PEACH
		pants = SUIT
		boots = BOOTS
	elif npc_id == "rill":
		_body.scale = Vector3.ONE * 0.66
		width = 2.8
		cloth = RAINCOAT
		hand = RILL_SKIN
		pants = Color("#777458")
		boots = RUBBER
	elif npc_id == "ondine":  # slice 408: a long navy coat over olive trousers
		_body.scale = Vector3.ONE * 0.84
		width = 2.5
		cloth = QUILL_COAT
		hand = QUILL_SKIN
		pants = Color("#6f7a45")
		boots = BOOTS
	_box(_upper, Vector3(0, 1, 0), Vector3(width, 2.4, 1.6), cloth)
	for side: float in SIDES:
		var leg := _joint(_body, "LegL" if side < 0 else "LegR", Vector3(side * width * 0.27, 0, 0))
		_legs.append(leg)
		_box(leg, Vector3(0, 1.95, 0), Vector3(width * 0.36, 2.3, 1), pants)
		var arm := _joint(_upper, "ArmL" if side < 0 else "ArmR", Vector3(side * (width / 2 + 0.36), 1.85, 0))
		_arms.append(arm)
		if npc_id == "rill":
			_box(leg, Vector3(0, 0.73, 0), Vector3(1.3, 1.2, 1.32), boots)
			_box(arm, Vector3(0, -0.49, 0), Vector3(1.02, 1.47, 1.37), cloth)
			if side < 0:
				continue # _rill builds this hand around the clipboard.
		else:
			_box(leg, Vector3(0, 0.48, -0.14), Vector3(width * 0.4, 0.96, 1.42), boots)
			_box(arm, Vector3(0, -0.6, 0), Vector3(0.8, 1.85, 1.22), cloth)
		_box(arm, Vector3(0, -1.72, -0.08), Vector3(0.74, 0.64, 1), hand)
	match npc_id:
		"bram":
			_bram()
		"lin":
			_lin()
		"kestrel":
			_kestrel()
		"tibby":
			_tibby()
		"roz":
			_roz()
		"rill":
			_rill()
		"ondine":
			_ondine()


func _bram() -> void:
	var hair := Color("#6b3f1f")
	_box(_upper, Vector3.ZERO, Vector3(3, 0.56, 1.72), Color("#70482b"))
	_box(_upper, Vector3(0, 0, -0.91), Vector3(0.64, 0.42, 0.18), BRASS)
	_box(_head, Vector3(0, 1.2, 0), Vector3(2.9, 2.4, 2.5), Color("#d99b78"))
	_box(_head, Vector3(0, 2.46, 0), Vector3(3.1, 0.66, 2.7), hair)
	_box(_head, Vector3(0, 1.99, 0), Vector3(3.06, 0.4, 2.64), DARK)
	for side: float in SIDES:
		_box(_head, Vector3(side * 0.74, 2.9, side * 0.49), Vector3(1.1, 0.42, 1.2), hair)
		_box(_head, Vector3(side * 0.66, 0.92, -1.26), Vector3(0.3, 0.48, 0.1), DARK)
		_box(_head, Vector3(side * 0.7, 2.04, -1.4), Vector3(1.16, 0.91, 0.4), Color("#2a3a40"))
		_box(_head, Vector3(side * 0.7, 2.04, -1.62), Vector3(0.79, 0.55, 0.1), Color("#7ebccc"))
	var wrench := _joint(_arms[0], "PipeWrench", Vector3(-0.18, -1.72, -0.64))
	wrench.rotation.z = 0.46
	var steel := Color("#a3afbb")
	_box(wrench, Vector3(0, 0.48, 0), Vector3(0.4, 3.2, 0.42), Color("#b0392b"))
	_box(wrench, Vector3(0.12, 1.9, 0), Vector3(1.0, 0.4, 0.58), steel)
	_box(wrench, Vector3(-0.31, 2.32, 0), Vector3(0.32, 0.94, 0.52), steel)
	_box(wrench, Vector3(0.08, 2.78, 0), Vector3(1.1, 0.34, 0.58), steel)


func _lin() -> void:
	var hair := Color("#382c39")
	var leaf := Color("#80c856")
	_box(_head, Vector3(0, 1.16, 0), Vector3(2.5, 2.32, 2.32), Color("#ecb48c"))
	_box(_head, Vector3(0, 2.33, 0), Vector3(2.76, 0.8, 2.55), hair)
	_box(_head, Vector3(0, 1.44, 0.94), Vector3(2.68, 1.96, 0.8), hair)
	_box(_head, Vector3(0, 2.79, 0.82), Vector3(1.05, 0.32, 1.0), leaf)
	_box(_head, Vector3(0, 3.28, 0.82), Vector3(1.42, 0.94, 1.36), hair)
	_box(_head, Vector3(0, 1.14, -1.2), Vector3(2.72, 0.19, 0.18), DARK)
	for side: float in SIDES:
		var x: float = side * 0.67
		_box(_head, Vector3(x, 1.08, -1.26), Vector3(1.06, 0.88, 0.2), DARK)
		_box(_head, Vector3(x, 1.08, -1.38), Vector3(0.8, 0.61, 0.09), Color("#e8f7ed"))
		_box(_head, Vector3(x, 1.08, -1.44), Vector3(0.23, 0.38, 0.08), DARK)
		_box(_upper, Vector3(side * 0.69, -0.61, 0), Vector3(0.87, 1.27, 1.65), COAT)
	_box(_upper, Vector3(0, 1, -0.81), Vector3(0.52, 2.4, 0.12), Color("#377568"))
	_box(_upper, Vector3(0, 1, -0.93), Vector3(0.26, 2.88, 0.16), Color("#785039")).rotation.z = -0.68
	var bag := _joint(_upper, "SpecimenSatchel", Vector3(-1, -0.27, -1.22))
	_box(bag, Vector3.ZERO, Vector3(1.48, 1.22, 0.82), Color("#975531"))
	_box(bag, Vector3(0, 0.32, -0.42), Vector3(1.52, 0.52, 0.2), Color("#d59a55"))
	_box(bag, Vector3(0, 0, -0.54), Vector3(0.29, 0.39, 0.12), BRASS)
	_box(bag, Vector3(0, 0.95, 0), Vector3(0.18, 0.9, 0.2), leaf)
	for side: float in SIDES:
		_box(bag, Vector3(side * 0.37, 1.28 + side * 0.18, 0), Vector3(0.81, 0.42, 0.42), leaf).rotation.z = side * 0.55


func _kestrel() -> void:
	var trim := Color("#887598")
	_box(_upper, Vector3(0, -0.54, 0), Vector3(2.96, 1.65, 2), CLOAK)
	_box(_upper, Vector3(0, -1.58, 0), Vector3(3.42, 0.84, 2.36), CLOAK)
	_box(_upper, Vector3(0, -1.91, 0), Vector3(3.46, 0.2, 2.4), trim)
	_box(_upper, Vector3(0, 1.93, 0), Vector3(3.58, 0.7, 2.24), trim)
	_box(_upper, Vector3(0, 1.64, -1.17), Vector3(0.49, 0.49, 0.21), BRASS).rotation.z = PI / 4
	_box(_head, Vector3(0, 1.38, 0), Vector3(3.12, 2.68, 2.84), CLOAK)
	_box(_head, Vector3(0, 2.81, 0), Vector3(2.45, 0.54, 2.4), CLOAK)
	_box(_head, Vector3(0, 1.26, -1.44), Vector3(2.34, 1.95, 0.2), Color("#191a2b"))
	_box(_head, Vector3(0, 2.36, -1.48), Vector3(2.64, 0.37, 0.48), trim)
	for side: float in SIDES:
		_box(_head, Vector3(side * 1.29, 1.21, -1.48), Vector3(0.39, 2.06, 0.48), trim)
		_box(_head, Vector3(side * 0.49, 1.22, -1.57), Vector3(0.27, 0.42, 0.12), Color("#62ffe0"))
	var pack := _joint(_upper, "TraderPack", Vector3(0, 2.81, 2.22))
	_box(pack, Vector3.ZERO, Vector3(2.76, 5.55, 1.42), DARK)
	for level: int in 3:
		var y: float = (level - 1) * 1.85
		_box(pack, Vector3(0, y, 0), Vector3(3.36, 1.74, 1.56), Color("#a56242"))
		_box(pack, Vector3(0, y + 0.63, 0), Vector3(3.52, 0.36, 1.64), Color("#d69c63"))
	for side: float in SIDES:
		_box(pack, Vector3(side * 1.03, 0, 0), Vector3(0.34, 5.64, 1.72), Color("#493349"))
		_box(pack, Vector3(side * 1.03, 0.12, 0.88), Vector3(0.47, 0.52, 0.16), BRASS)


func _tibby() -> void:
	var copper := Color("#c4491c")
	var curl := Color("#f47729")
	_box(_head, Vector3(0, 1.32, -0.18), Vector3(3.94, 2.84, 2.96), PEACH)
	_box(_head, Vector3(0, 1.85, 0.75), Vector3(4.4, 3.18, 2.25), copper)
	_box(_head, Vector3(0, 2.86, -0.62), Vector3(4.22, 1.0, 2.34), copper)
	_box(_head, Vector3(0, 3.97, 0.92), Vector3(2.76, 1.94, 2.4), curl).rotation = Vector3(-0.23, 0.09, 0.14)
	_box(_head, Vector3(0, 2.97, -1.9), Vector3(1.1, 0.25, 0.28), BOOTS)
	_box(_head, Vector3(0, 0.55, -1.68), Vector3(0.46, 0.14, 0.1), BOOTS)
	for side: float in SIDES:
		_box(_head, Vector3(side * 2.15, 1.85, -0.63), Vector3(1.0, 1.66, 1.95), curl).rotation.z = side * 0.29
		_box(_head, Vector3(side * 2.02, 1.26, 1.04), Vector3(1.35, 1.5, 1.58), copper).rotation.x = -0.42
		_box(_head, Vector3(side * 1.54, 3.28, 0.25), Vector3(1.68, 1.49, 2.15), copper).rotation.z = side * 0.54
		_box(_head, Vector3(side * 0.94, 2.97, -1.87), Vector3(1.56, 1.32, 0.56), BRASS)
		_box(_head, Vector3(side * 0.94, 2.97, -2.17), Vector3(1.1, 0.9, 0.13), Color("#21cfc6"))
		_box(_head, Vector3(side * 0.94 + 0.28, 3.16, -2.25), Vector3(0.29, 0.23, 0.06), Color("#acffed"))
		_box(_head, Vector3(side * 0.86, 1.35, -1.68), Vector3(0.44, 0.66, 0.12), DARK)
		_box(_head, Vector3(side * 0.86 + 0.09, 1.52, -1.76), Vector3(0.15, 0.16, 0.06), CREAM)
		_box(_head, Vector3(side * 1.28, 0.85, -1.68), Vector3(0.64, 0.3, 0.1), Color("#ff7477"))
		_box(_head, Vector3(side * 0.29, 0.66, -1.68), Vector3(0.14, 0.2, 0.1), BOOTS)

	_box(_upper, Vector3(0, -0.68, 0), Vector3(3.94, 1.45, 2.1), CREAM)
	_box(_upper, Vector3(0, 0.38, -0.86), Vector3(1.32, 3.51, 0.46), SUIT)
	_box(_upper, Vector3(0, 0.51, -0.98), Vector3(3.58, 0.47, 0.38), BOOTS)
	_box(_upper, Vector3(-0.78, 0.42, -1.28), Vector3(0.85, 0.8, 0.37), Color("#ffc21a"))
	_box(_upper, Vector3(-1, -0.37, -1.26), Vector3(0.28, 1.06, 0.13), Color("#ffdf4a")).rotation.z = -0.12
	_box(_upper, Vector3(1.28, -0.62, -1.08), Vector3(0.89, 0.72, 0.1), SUIT)
	for side: float in SIDES:
		_box(_upper, Vector3(1.28 + side * 0.28, -0.29, -1.15), Vector3(0.12, 0.3, 0.08), BRASS)
	_box(_arms[0], Vector3(0, -1.28, 0), Vector3(0.93, 0.55, 1.32), DARK)
	_cup = _joint(_arms[0], "Teacup", Vector3(0, -1.72, -0.35))
	_box(_cup, Vector3(-1.11, 0.14, 0), Vector3(1.12, 0.95, 1.08), CREAM)
	_box(_cup, Vector3(-1.11, 0.62, 0), Vector3(0.86, 0.05, 0.83), Color("#a44921"))
	_box(_cup, Vector3(-0.46, 0, 0), Vector3(0.61, 0.47, 0.32), BRASS)


func _roz() -> void:
	_body.scale = Vector3.ONE * 0.68
	var sage := Color("#829b65")
	var moss := Color("#526e4c")
	var hair := Color("#51291f")
	var tan := Color("#e8aa64")
	var hide := Color("#bd6632")
	var red := Color("#d83d29")
	# Stepped belly, bib pocket and scarf.
	_box(_upper, Vector3(0, 1.28, 0), Vector3(3.7, 1.96, 2.36), CREAM)
	_box(_upper, Vector3(0, -0.08, 0), Vector3(4.34, 1.73, 2.55), sage)
	_box(_upper, Vector3(0, -0.26, 0.08), Vector3(3.75, 2.38, 3.36), sage)
	_box(_upper, Vector3(0, -0.4, 1.64), Vector3(2.84, 1.43, 0.73), sage)
	_box(_upper, Vector3(0, 0.18, -1.5), Vector3(3.16, 2.12, 0.76), sage)
	_box(_upper, Vector3(-0.58, -0.12, -2.08), Vector3(1.36, 1.08, 0.36), moss)
	_box(_upper, Vector3(-0.58, 0.32, -2.26), Vector3(1.46, 0.22, 0.12), sage)
	_box(_upper, Vector3(0, 2.12, -0.16), Vector3(3.12, 0.51, 2.74), red)
	_box(_upper, Vector3(0, 1.8, -1.63), Vector3(0.94, 0.94, 0.31), red).rotation.z = PI / 4
	for i: int in 2:
		var s: float = SIDES[i]
		_box(_upper, Vector3(s * 1.17, 1.64, 0), Vector3(0.51, 1.23, 2.82), moss)
		_box(_upper, Vector3(s * 1.17, 1.34, -1.51), Vector3(0.51, 0.74, 0.54), sage)
		_box(_upper, Vector3(s * 1.17, 1.16, -1.95), Vector3(0.36, 0.36, 0.17), BRASS)
		var leg := _legs[i]
		leg.position.x = s * V
		_box(leg, Vector3(0, 2.24, 0), Vector3(1.61, 1.87, 1.14), moss)
		_box(leg, Vector3(0, 1.39, 0), Vector3(1.78, 0.42, 1.94), tan)
		_box(leg, Vector3(0, 0.74, 0), Vector3(1.71, 1.12, 1.83), BOOTS)
		_box(leg, Vector3(0, 0.58, -0.88), Vector3(1.82, 0.72, 1.41), BOOTS)
		_box(leg, Vector3(0, 0.97, -0.94), Vector3(1.48, 0.24, 0.71), BOOTS)
		_box(leg, Vector3(s * 0.66, 1.38, -0.99), Vector3(0.22, 0.22, 0.12), BRASS)
		_box(leg, Vector3(0, 0.16, -0.34), Vector3(1.9, 0.32, 2.62), hair)
		var arm := _arms[i]
		arm.position = Vector3(s * 2.42, 1.62, -0.21) * V
		_box(arm, Vector3(0, -0.24, 0), Vector3(1.16, 1.52, 1.53), CREAM)
		_box(arm, Vector3(0, -0.96, 0), Vector3(1.32, 0.48, 1.68), Color("#ffdaa1"))
		_box(arm, Vector3(0, -1.58, -0.2), Vector3(1.02, 1.09, 1.74), PEACH)
	_box(_upper, Vector3(0.86, -0.11, -1.93), Vector3(1.04, 0.92, 0.14), hide)

	_box(_head, Vector3(0, 1.41, -0.31), Vector3(3.5, 2.72, 2.75), PEACH)
	_box(_head, Vector3(0, 1.43, -0.23), Vector3(3.94, 2.16, 2.42), PEACH)
	_box(_head, Vector3(0, 1.05, -1.74), Vector3(0.29, 0.22, 0.22), Color("#ff986c"))
	_box(_head, Vector3(0, 1.32, 0.83), Vector3(4.1, 2.69, 1.98), hair)
	_box(_head, Vector3(0, 0.54, -1.7), Vector3(0.48, 0.13, 0.11), BOOTS)
	for s: float in SIDES:
		_box(_head, Vector3(s * 0.3, 0.64, -1.7), Vector3(0.14, 0.24, 0.12), BOOTS)
		_box(_head, Vector3(s * 0.85, 1.31, -1.71), Vector3(0.4, 0.64, 0.13), DARK)
		_box(_head, Vector3(s * 0.85 + 0.08, 1.46, -1.79), Vector3(0.14, 0.16, 0.06), CREAM)
		_box(_head, Vector3(s * 1.22, 0.84, -1.7), Vector3(0.74, 0.33, 0.1), Color("#ff7870"))
		_box(_head, Vector3(s * 1.95, 0.98, -0.55), Vector3(0.53, 0.73, 0.67), PEACH)
		_box(_head, Vector3(s * 2.02, 1.55, -0.93), Vector3(0.45, 0.75, 0.66), BOOTS).rotation.x = 0.48
		_box(_head, Vector3(s * 1.88, 1.98, -0.55), Vector3(0.91, 1.35, 1.54), hair).rotation.z = s * 0.31
		_box(_head, Vector3(s * 1.85, 0.95, 0.73), Vector3(1, 1.5, 1.8), BOOTS).rotation.x = -0.43
		_box(_head, Vector3(s * 1.46, 2.27, -1.5), Vector3(0.96, 0.9, 0.84), BOOTS).rotation.z = s * 0.54
	_box(_head, Vector3(0.36, 2.43, -1.64), Vector3(1.34, 0.97, 0.79), hair).rotation.z = 0.35

	# Curl the front up and let the back droop behind her shoulders.
	var hat := _joint(_head, "SunHat", Vector3(0, 2.84, 0))
	hat.rotation.z = -0.08
	_box(hat, Vector3.ZERO, Vector3(6.65, 0.38, 4.7), tan)
	_box(hat, Vector3(0, 0.05, -2.58), Vector3(5.26, 0.33, 0.86), tan).rotation.x = 0.21
	_box(hat, Vector3(0, -0.32, 2.75), Vector3(5.82, 0.38, 1.31), tan).rotation.x = 0.54
	for s: float in SIDES:
		_box(hat, Vector3(s * 3.61, -0.07 - s * 0.22, 0), Vector3(1.14, 0.35, 3.66), tan).rotation.z = -0.42
		_box(hat, Vector3(s * 4.23, 0.03 - s * 0.46, 0), Vector3(0.68, 0.34, 2.17), tan).rotation.z = -0.48
		_box(hat, Vector3(s * 1.05, 2.02 + s * 0.09, 0), Vector3(1.22, 0.72, 2.73), tan).rotation.z = s * 0.28
		for z: float in [-1.15, 0.0, 1.15]:
			_box(hat, Vector3(s * 2.11, 0.56, z), Vector3(0.14, 0.25, 0.25), BRASS)
	_box(hat, Vector3(0, 1.14, 0), Vector3(3.9, 1.65, 3.34), tan)
	_box(hat, Vector3(0.1, 2.01, 1.17), Vector3(2.68, 0.42, 0.68), tan).rotation.z = 0.08
	_box(hat, Vector3(0, 0.56, 0), Vector3(4.16, 0.79, 3.68), BOOTS)
	for x: float in [-1.72, -0.85, 0.0, 1.78]:
		_box(hat, Vector3(x, 0.62, -1.89), Vector3(0.25, 0.25, 0.15), BRASS)
	_box(hat, Vector3(-1, 1.5, -1.71), Vector3(1.23, 0.9, 0.13), sage)
	for s: float in SIDES:
		for x: float in SIDES:
			_box(hat, Vector3(-1 + x * 0.31, 1.5 + s * 0.43, -1.8), Vector3(0.11, 0.24, 0.07), BRASS)
			_box(_upper, Vector3(0.86 + x * 0.46, -0.11 + s * 0.24, -2.03), Vector3(0.24, 0.1, 0.08), BRASS)

	var held := _joint(_arms[0], "HandPhone", Vector3(-0.12, -1.47, -1.13))
	_box(held, Vector3(0.4, -0.29, -0.03), Vector3(0.28, 0.42, 0.39), PEACH)
	var pocket := _joint(_upper, "PocketPhone", Vector3(-0.58, 0.48, -2.0))
	var tucked := _joint(hat, "HatPhone", Vector3(0.97, 1.31, -1.72))
	tucked.rotation.z = -0.18
	for phone: Node3D in [held, pocket, tucked]:
		_box(phone, Vector3.ZERO, Vector3(0.81, 1.37, 0.19), DARK)
		_box(phone, Vector3(0, 0.01, -0.1), Vector3(0.61, 0.93, 0.06), Color("#29cdbd"))
		_box(phone, Vector3(0, 0.58, -0.1), Vector3(0.26, 0.07, 0.05), CREAM)
		_box(phone, Vector3(0.12, 0.28, -0.14), Vector3(0.23, 0.17, 0.04), Color("#acffed"))


func _rill() -> void:
	var honey := Color("#d67a12")
	var lemon := Color("#ffcf49")
	var hair := Color("#402123")
	var curl := Color("#643322")
	var ink := Color("#271a20")
	# Leave a little neck above the folded hood.
	_head.position.y = 2.42 * V
	_box(_upper, Vector3(0, 2.25, 0), Vector3(1.32, 0.68, 1.27), RILL_SKIN)
	_box(_upper, Vector3(0, 1.43, 1.02), Vector3(2.9, 1.44, 1.02), honey)
	_box(_upper, Vector3(0, 0.93, 1.22), Vector3(2.28, 0.94, 0.91), RAINCOAT)
	_box(_upper, Vector3(0, 1.99, 1.38), Vector3(3.18, 0.62, 0.85), lemon)
	_box(_upper, Vector3(0, 1.94, -0.82), Vector3(1.25, 0.83, 0.32), CREAM)
	_box(_upper, Vector3(0, -0.21, 0), Vector3(3.09, 1.25, 1.92), RAINCOAT)
	_box(_upper, Vector3(0, -0.82, 0), Vector3(3.33, 0.26, 2.08), honey)
	_box(_upper, Vector3(0, -0.31, -1), Vector3(0.16, 0.94, 0.21), honey)
	for y: float in [-0.62, -0.16]:
		_box(_upper, Vector3(0, y, -1.15), Vector3(0.53, 0.16, 0.16), BOOTS)
	for i: int in 2:
		var s: float = SIDES[i]
		_box(_upper, Vector3(s * 0.87, 1.31, 1.52), Vector3(1.16, 0.56, 0.47), RAINCOAT).rotation.z = s * 0.59
		_box(_upper, Vector3(s * 0.79, 1.97, -0.965), Vector3(0.49, 1.01, 0.51), lemon).rotation.z = -s * 0.62
		_box(_upper, Vector3(s * 1.04, -0.38, -1.03), Vector3(0.8, 0.8, 0.27), RAINCOAT)
		_box(_upper, Vector3(s * 1.04, -0.09, -1.18), Vector3(0.9, 0.31, 0.19), lemon)
		_box(_upper, Vector3(s * 1.04, -0.11, -1.28), Vector3(0.16, 0.16, 0.13), BOOTS)
		var leg := _legs[i]
		leg.position.x = s * 0.84 * V
		_box(leg, Vector3(0, 1.32, 0), Vector3(1.45, 0.33, 1.56), Color("#52af9e"))
		_box(leg, Vector3(0, 0.52, -0.82), Vector3(1.41, 0.64, 1.29), RUBBER)
		_box(leg, Vector3(0, 0.87, -0.8), Vector3(1.18, 0.26, 0.92), RUBBER)
		_box(leg, Vector3(0, 0.14, -0.41), Vector3(1.51, 0.28, 2.28), Color("#205353"))
		var arm := _arms[i]
		_box(arm, Vector3(0, -1.25, 0), Vector3(1.14, 0.66, 1.51), lemon)
		_box(arm, Vector3(s * 0.57, -1.21, -0.21), Vector3(0.15, 0.26, 0.26), honey)

	# The far hand hooks over the edge of the page.
	var board := _joint(_upper, "Clipboard", Vector3(-0.19, 1.02, -1.12))
	board.rotation.z = -0.13
	_box(board, Vector3.ZERO, Vector3(1.73, 1.66, 0.32), BOOTS)
	_box(board, Vector3(0, -0.02, -0.17), Vector3(1.44, 1.35, 0.13), CREAM)
	_box(board, Vector3(0, 0.73, -0.28), Vector3(0.74, 0.31, 0.18), BRASS)
	_box(board, Vector3(0, 0.91, -0.12), Vector3(0.36, 0.25, 0.23), BRASS)
	for y: float in [0.32, 0.06, -0.2]:
		_box(board, Vector3(0.08, y, -0.24), Vector3(0.89, 0.09, 0.11), Color("#ac8b65"))
	var elbow := _joint(_arms[0], "Elbow", Vector3(0.04, -1.39, -0.67))
	_box(elbow, Vector3(0.09, 0, -0.39), Vector3(0.68, 0.62, 1.28), RILL_SKIN).rotation.y = -0.27
	_box(elbow, Vector3(0.64, 0.19, -0.96), Vector3(1.21, 0.56, 0.56), RILL_SKIN).rotation = Vector3(0, 0.16, 0.36)
	_box(elbow, Vector3(1.18, 0.49, -1.08), Vector3(0.61, 0.72, 0.69), RILL_SKIN).rotation.z = -0.21
	_box(elbow, Vector3(1.42, 0.65, -1.08), Vector3(0.36, 0.29, 0.49), RILL_SKIN).rotation.z = 0.47

	# Wide cheeks, upturned inner brows and an uneven smile.
	_box(_head, Vector3(0, 1.37, -0.21), Vector3(3.52, 2.78, 2.98), RILL_SKIN)
	_box(_head, Vector3(0, 1.35, -0.15), Vector3(3.94, 2.16, 2.72), RILL_SKIN)
	_box(_head, Vector3(0, 0.52, -1.73), Vector3(0.54, 0.13, 0.14), ink).rotation.z = -0.1
	_box(_head, Vector3(-0.31, 0.63, -1.78), Vector3(0.15, 0.25, 0.15), ink).rotation.z = 0.33
	_box(_head, Vector3(0.31, 0.52, -1.78), Vector3(0.14, 0.17, 0.15), ink)
	_box(_head, Vector3(0, 0.92, -1.76), Vector3(0.26, 0.19, 0.23), Color("#e58a5a"))
	for s: float in SIDES:
		_box(_head, Vector3(s * 0.85, 1.34, -1.73), Vector3(0.51, 0.71, 0.16), ink)
		_box(_head, Vector3(s * 0.85 + 0.1, 1.51, -1.83), Vector3(0.18, 0.19, 0.09), CREAM)
		_box(_head, Vector3(s * 0.8, 1.99, -1.73), Vector3(0.66, 0.16, 0.13), hair).rotation.z = -s * 0.36
		_box(_head, Vector3(s * 1.24, 0.78, -1.72), Vector3(0.71, 0.32, 0.14), Color("#f68168"))
		for dot: int in 3:
			_box(_head, Vector3(s * (1.01 + dot * 0.21), 0.74 + (dot % 2) * 0.1, -1.8), Vector3.ONE * 0.1, BOOTS)
		_box(_head, Vector3(s * 2.02, 0.95, -0.57), Vector3(0.55, 0.75, 0.81), RILL_SKIN)

	# Swept fringe, loose ringlets and a high puff gathered in a yellow band.
	_box(_head, Vector3(0, 1.72, 0.86), Vector3(4.12, 2.76, 2.04), hair)
	_box(_head, Vector3(0, 2.79, -0.36), Vector3(3.82, 0.89, 2.97), hair)
	for s: float in SIDES:
		_box(_head, Vector3(s * 1.79, 1.39, 1.19), Vector3(1.29, 1.66, 1.55), curl).rotation = Vector3(-0.48, -s * 0.36, 0.18)
		_box(_head, Vector3(s * 2.14, 1.71, 0.27), Vector3(0.78, 0.95, 1.11), curl).rotation = Vector3(-0.6, s * 0.37, s * 0.27)
		_box(_head, Vector3(s * 1.89, 2.32, 0.12), Vector3(1.2, 1.57, 2.37), hair).rotation = Vector3(0.23, 0.12, s * 0.42)
		_box(_head, Vector3(s * 1.87, 1.92, -1.34), Vector3(0.81, 1.43, 1.13), curl).rotation.z = s * 0.49
		_box(_head, Vector3(s * 1.93, 1.26, -1.49), Vector3(0.4, 0.81, 0.65), hair).rotation.z = -s * 0.37
		_box(_head, Vector3(s * 2.01, 0.83, -1.32), Vector3(0.41, 0.47, 0.57), curl).rotation.z = s * 0.48
		_box(_head, Vector3(s * 2.15, 0.57, -1.24), Vector3(0.25, 0.49, 0.34), hair).rotation = Vector3(-0.17, 0.16, -s * 0.51)
		_box(_head, Vector3(s * 1.41, 2.65, -1.39), Vector3(1.21, 1.06, 1.34), hair).rotation.z = s * 0.53
		_box(_head, Vector3(s * 0.66, 2.84 + s * 0.09, -1.53 + s * 0.04), Vector3(1.48, 0.87, 1.22), curl).rotation.z = s * 0.24
		_box(_head, Vector3(s * 1.13, 1.74, 1.62), Vector3(1.57, 1.75, 1.04), hair).rotation = Vector3(-0.46, s * 0.36, -s * 0.38)
		_box(_head, Vector3(s * 0.73, 0.94, 1.59), Vector3(1.46, 1.13, 0.94), curl).rotation = Vector3(-0.29, s * 0.16, s * 0.35)
	var bun := _joint(_head, "Bun", Vector3(0.19, 3.25, 0.88))
	bun.rotation.z = -0.12
	_box(bun, Vector3.ZERO, Vector3(2.86, 0.67, 2.61), lemon)
	_box(bun, Vector3(0, 1.08, 0), Vector3(2.31, 1.61, 1.99), hair).rotation = Vector3(0.18, -0.24, 0.13)
	for i: int in 8:
		var a: float = i * TAU / 8
		var at := Vector3(cos(a) * 1.16, 1.03 + 0.15 * sin(3 * a), sin(a) * 0.97)
		_box(bun, at, Vector3(1.17, 1.28, 1.21), curl if i % 3 == 0 else hair).rotation = Vector3(a * 0.3, a, 0.42 + a)
	_box(bun, Vector3(0.49, 1.49, -0.41), Vector3(1.24, 1.03, 1.18), curl).rotation = Vector3(-0.3, 0.37, -0.31)
	for s: float in SIDES:
		_box(bun, Vector3(s * 1.52, 1.21, -0.32), Vector3(0.78, 0.84, 0.9), curl).rotation = Vector3(0.49, 0.23, s * 0.51)
		_box(bun, Vector3(s * 0.91, 1.25 + s * 0.19, -1.26), Vector3(0.93, 0.89, 0.62), hair).rotation = Vector3(-0.26, s * 0.57, -s * 0.37)

	# Two overlapping turns pass over the shoulder and hang behind the sleeve.
	var coil := _joint(_upper, "HoseCoil", Vector3(2.62, 0.59, 0.61))
	coil.rotation = Vector3(0, -0.78, 0.52)
	var aqua := Color("#a5f6ff9f")
	# Stagger the flat sides of adjacent segments so they never share a face.
	for turn: int in 2:
		var radius := Vector2(1.43 - turn * 0.44, 1.94 - turn * 0.42)
		for i: int in 16:
			var a: float = i * TAU / 16
			var p := radius * Vector2(sin(a), cos(a))
			var tangent := radius * Vector2(cos(a), -sin(a))
			var size := Vector3(tangent.length() * 0.46, 0.27, 0.27)
			_box(coil, Vector3(p.x, p.y + turn * 0.26, turn * 0.12 + (i % 2) * 0.05), size, aqua).rotation.z = tangent.angle()
	_materials[aqua].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var end := _joint(coil, "Nozzle", Vector3(0.16, -1.78, -0.1))
	end.rotation.z = -0.83
	_box(end, Vector3(0, -0.31, 0), Vector3(0.33, 1.06, 0.33), aqua)
	_box(end, Vector3(0, -0.84, 0), Vector3(0.52, 0.43, 0.52), BRASS)
	_box(end, Vector3(0, -1.24, 0), Vector3(0.61, 0.44, 0.61), RUBBER)
	_box(end, Vector3(0, -1.46, 0), Vector3(0.36, 0.11, 0.36), DARK)


## Captain Ondine Quill (slice 408): tall, a big bun, a pencil behind each ear and a chart in hand.
func _ondine() -> void:
	var hair := Color("#4a2e22")
	var curl := Color("#6a4230")
	var pencil := Color("#f2d24b")
	_box(_head, Vector3(0, 1.16, 0), Vector3(2.5, 2.32, 2.32), QUILL_SKIN)
	_box(_head, Vector3(0, 2.36, 0.04), Vector3(2.76, 0.72, 2.5), hair)
	_box(_head, Vector3(0, 1.62, 0.98), Vector3(2.68, 1.5, 0.72), hair)
	_box(_head, Vector3(0, 3.1, 0.5), Vector3(1.9, 1.3, 1.8), hair)
	_box(_head, Vector3(0.3, 3.5, 0.3), Vector3(1.1, 0.9, 1.1), curl)
	for side: float in SIDES:
		_box(_head, Vector3(side * 0.62, 1.0, -1.2), Vector3(0.32, 0.5, 0.1), DARK)
		_box(_head, Vector3(side * 0.62, 1.5, -1.22), Vector3(0.8, 0.16, 0.12), hair).rotation.z = -side * 0.12
		_box(_head, Vector3(side * 1.3, 0.9, 0.2), Vector3(0.36, 0.6, 0.5), QUILL_SKIN)
		# The coat's skirt, its cream cuffs and its brass buttons.
		_box(_upper, Vector3(side * 0.72, -0.9, 0.1), Vector3(1.24, 1.9, 1.8), QUILL_COAT)
		_box(_arms[0 if side < 0 else 1], Vector3(0, -1.3, 0), Vector3(0.94, 0.4, 1.34), CREAM)
		for up: float in [0.4, 1.2]:
			_box(_upper, Vector3(side * 0.5, up, -0.84), Vector3(0.28, 0.28, 0.1), BRASS)
	_box(_upper, Vector3(0, 2.05, 0), Vector3(1.8, 0.5, 1.74), CREAM)
	_box(_upper, Vector3(0, -0.2, -0.82), Vector3(2.56, 0.3, 0.1), BOOTS)
	var pencils := _joint(_head, "Pencils", Vector3(0, 1.75, -0.1))
	for side: float in SIDES:
		_box(pencils, Vector3(side * 1.42, 0, 0), Vector3(0.2, 0.2, 2.0), pencil).rotation.x = 0.2
		_box(pencils, Vector3(side * 1.42, 0.22, -1.08), Vector3(0.16, 0.16, 0.3), DARK).rotation.x = 0.2
	var chart := _joint(_arms[1], "Chart", Vector3(-0.3, -1.8, -0.75))
	_box(chart, Vector3.ZERO, Vector3(1.9, 1.4, 0.1), CREAM).rotation.x = -0.3


## A soft shape, `size` across.
func _soft(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var part: MeshInstance3D = _box(parent, at, size, tint)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 24
	ball.rings = 12
	ball.material = _materials[tint]
	part.mesh = ball
	part.scale = size * V
	return part


## Gives Nana Bea her needles, and whatever is on them today, to hold in front of her.
func knit() -> void:
	if _upper == null or _knitting:
		return
	_knitting = true
	if _modelled:
		_upper.get_node("Knitting").show()
		advance(0.0)
		return
	var work := _joint(_upper, "Knitting", Vector3(0, 0.35, -2.5))
	for side: float in SIDES:
		_box(work, Vector3(side * 0.6, 0.35, 0), Vector3(0.12, 1.9, 0.12), BRASS).rotation.z = side * 0.95
	for row: int in 5:
		_box(work, Vector3(0, -0.15 - row * 0.42, 0), Vector3(1.3, 0.42, 0.24), Color("#5f9a6a") if row % 2 == 0 else CREAM)
	advance(0.0)


## Nana Bea (slice 462): small and round, a silver bun, a big knitted cardigan with cream
## bands, and driving goggles pushed up where she can find them.
func _nana() -> void:
	var skin := Color("#e3ab87")
	var wool := Color("#c2577a")
	var cream := Color("#f6e9cf")
	var silver := Color("#d9dce3")
	var strap := Color("#6b4632")
	_body.scale = Vector3.ONE * 0.69
	for side: float in SIDES:
		var leg := _joint(_body, "LegL" if side < 0 else "LegR", Vector3(side * 0.85, 0, 0))
		_legs.append(leg)
		_soft(leg, Vector3(0, 1.6, 0), Vector3(1.4, 2.6, 1.4), Color("#4d5a7c"))
		_soft(leg, Vector3(0, 0.5, -0.15), Vector3(1.4, 1.0, 1.8), strap)
		var arm := _joint(_upper, "ArmL" if side < 0 else "ArmR", Vector3(side * 1.95, 1.75, 0))
		_arms.append(arm)
		_soft(arm, Vector3(0, -0.65, 0), Vector3(1.3, 2.4, 1.5), wool)
		_soft(arm, Vector3(0, -1.55, 0), Vector3(1.24, 0.6, 1.44), cream)
		_soft(arm, Vector3(0, -2.0, -0.06), Vector3(0.84, 0.8, 0.94), skin)
	# The cardigan: her size and a half, with two cream bands and three brass buttons.
	_soft(_upper, Vector3(0, 0.75, 0), Vector3(4.1, 3.7, 3.2), wool)
	for band: Array in [[0.0, 3.86, 3.0], [1.0, 4.16, 3.26]]:
		_soft(_upper, Vector3(0, band[0], 0), Vector3(band[1], 0.42, band[2]), cream)
	for up: float in [0.5, 1.45]:
		_soft(_upper, Vector3(0, up, -1.6), Vector3(0.34, 0.34, 0.2), BRASS)
	_soft(_upper, Vector3(0, 2.25, 0), Vector3(2.7, 0.7, 2.4), cream)
	# Her head, and hair that has been up since five this morning.
	_soft(_head, Vector3(0, 1.2, 0), Vector3(2.7, 2.5, 2.5), skin)
	_soft(_head, Vector3(0, 1.8, 0.35), Vector3(2.94, 2.0, 2.56), silver)
	_soft(_head, Vector3(0, 3.05, 0.5), Vector3(1.6, 1.35, 1.6), silver)
	for side: float in SIDES:
		_soft(_head, Vector3(side * 1.2, 1.5, -0.4), Vector3(0.7, 1.1, 1.1), silver)
		_soft(_head, Vector3(side * 0.56, 1.08, -1.2), Vector3(0.32, 0.46, 0.2), DARK)
		_soft(_head, Vector3(side * 0.56, 1.52, -1.16), Vector3(0.62, 0.15, 0.2), silver).rotation.z = side * 0.14
		_soft(_head, Vector3(side * 0.92, 0.7, -1.02), Vector3(0.52, 0.34, 0.24), Color("#dd8877"))
	_soft(_head, Vector3(0, 0.84, -1.28), Vector3(0.36, 0.3, 0.3), Color("#d3946f"))
	_soft(_head, Vector3(0, 0.42, -1.14), Vector3(0.7, 0.13, 0.16), Color("#9a4a42"))
	var goggles := _joint(_head, "Goggles", Vector3(0, 2.2, 0))
	_soft(goggles, Vector3(0, 0, 0.2), Vector3(3.0, 0.4, 2.76), strap)
	for side: float in SIDES:
		_soft(goggles, Vector3(side * 0.62, 0.06, -1.12), Vector3(1.16, 0.96, 0.5), BRASS)
		_soft(goggles, Vector3(side * 0.62, 0.06, -1.3), Vector3(0.84, 0.66, 0.34), Color("#a9d8e6"))


## Bunting Okafor-Lund, Hullabaloo's barker: big, round and delighted. A brass megaphone in place of one
## forearm, and the other arm flung wide. Every colour is a [PLACEHOLDER].
func _bunting() -> void:
	var skin := Color("#8a5638")
	var silver := Color("#e9e6ee")
	var plum := Color("#6b2f6e")
	var magenta := Color("#c62f78")
	var teal := Color("#22a79c")
	var mustard := Color("#f5b921")
	_body.scale = Vector3.ONE * 0.94
	for side: float in SIDES:
		var leg := _joint(_body, "LegL" if side < 0 else "LegR", Vector3(side * 0.95, 0, 0))
		_legs.append(leg)
		_soft(leg, Vector3(0, 2.0, 0), Vector3(1.9, 2.4, 1.9), magenta.darkened(0.25))
		_soft(leg, Vector3(0, 0.75, 0), Vector3(1.3, 1.5, 1.4), teal)
		_soft(leg, Vector3(0, 0.36, -0.3), Vector3(1.4, 0.8, 2.0), teal)
		for up: float in [0.7, 1.1]:
			_soft(leg, Vector3(side * 0.55, up, -0.45), Vector3(0.26, 0.26, 0.26), BRASS)
	# The shirt and the vest: striped, and buttoned at the second try.
	_soft(_upper, Vector3(0, 0.9, 0), Vector3(5.1, 4.3, 4.2), teal)
	for stripe: float in [-1.35, -0.72, 0.72, 1.35]:
		_soft(_upper, Vector3(stripe, 0.85, -1.66 if absf(stripe) < 1.0 else -1.36), Vector3(0.34, 2.8, 0.7), mustard)
	_soft(_upper, Vector3(0, 0.9, -1.8), Vector3(0.7, 3.1, 0.62), CREAM)
	for up: float in [0.1, 0.9, 1.7]:
		_soft(_upper, Vector3(0, up, -2.16), Vector3(0.44, 0.44, 0.26), BRASS)
	_soft(_upper, Vector3(0, 2.4, -0.2), Vector3(2.9, 0.7, 2.6), CREAM)
	_soft(_upper, Vector3(0, 2.1, -1.6), Vector3(1.1, 0.9, 0.5), CREAM)
	# The one arm is open to everybody.
	var wide := _joint(_upper, "ArmL", Vector3(-2.15, 1.8, 0))
	_arms.append(wide)
	var out := _joint(wide, "Wide", Vector3.ZERO)
	out.rotation.z = -1.15
	_soft(out, Vector3(0, -0.6, 0), Vector3(1.7, 1.9, 1.8), CREAM)
	_soft(out, Vector3(0, -1.6, 0), Vector3(1.0, 1.7, 1.1), CREAM)
	_soft(out, Vector3(0, -2.35, 0), Vector3(1.3, 0.4, 1.4), CREAM)
	_soft(out, Vector3(0, -2.85, 0), Vector3(0.95, 1.0, 0.9), skin)
	# The other ends in the megaphone, held forward.
	var loud := _joint(_upper, "ArmR", Vector3(2.15, 1.8, 0))
	_arms.append(loud)
	_soft(loud, Vector3(0, -0.6, 0), Vector3(1.7, 1.9, 1.8), CREAM)
	_soft(loud, Vector3(0.05, -1.4, -0.2), Vector3(1.2, 0.5, 1.3), BRASS.darkened(0.3))
	var horn := _joint(loud, "Megaphone", Vector3(0.1, -1.5, -0.3))
	horn.rotation.x = -1.15
	for ring: Array in [[0.0, 0.62], [-0.5, 0.74], [-1.0, 0.94], [-1.5, 1.24], [-1.95, 1.66]]:
		_ring(horn, ring[0], ring[1], BRASS)
	_ring(horn, -2.2, 1.95, magenta)
	_ring(horn, -2.36, 1.5, DARK)
	# A face that has just thought of something.
	_soft(_head, Vector3(0, 1.35, 0), Vector3(3.0, 2.8, 2.7), skin)
	_soft(_head, Vector3(0, 1.75, 0.45), Vector3(3.3, 2.1, 2.6), silver)
	for side: float in SIDES:
		for curl: Vector3 in [Vector3(1.42, 1.9, -0.45), Vector3(1.62, 1.2, 0.05), Vector3(1.4, 0.55, 0.3)]:
			_soft(_head, Vector3(side * curl.x, curl.y, curl.z), Vector3(1.0, 0.95, 1.0), silver)
		_soft(_head, Vector3(side * 0.6, 1.4, -1.28), Vector3(0.36, 0.52, 0.2), DARK)
		_soft(_head, Vector3(side * 0.52, 1.5, -1.38), Vector3(0.12, 0.14, 0.08), Color.WHITE)
		_soft(_head, Vector3(side * 0.62, 1.92, -1.2), Vector3(0.74, 0.18, 0.22), silver).rotation.z = side * -0.16
		_soft(_head, Vector3(side * 1.0, 0.92, -1.08), Vector3(0.6, 0.42, 0.26), Color("#c8604f"))
		_soft(_head, Vector3(side * 1.5, 0.1, -0.2), Vector3(0.3, 0.42, 0.2), BRASS)
	_soft(_head, Vector3(0, 1.08, -1.4), Vector3(0.5, 0.42, 0.4), Color("#a56a48"))
	_soft(_head, Vector3(0, 0.56, -1.22), Vector3(1.15, 0.62, 0.3), Color("#5d1f2c"))
	_soft(_head, Vector3(0, 0.74, -1.32), Vector3(0.9, 0.2, 0.2), CREAM)
	# The hat was a stovepipe. The star was a promise.
	var hat := _joint(_head, "TopHat", Vector3(0.1, 2.55, 0.1))
	hat.rotation.z = -0.12
	_ring(hat, 0.05, 3.9, plum, 0.24)
	_ring(hat, 1.0, 2.5, plum, 1.9)
	_ring(hat, 0.42, 2.62, magenta, 0.5)
	_box(hat, Vector3(-0.55, 1.35, -1.24), Vector3(0.62, 0.62, 0.12), mustard).rotation.z = PI * 0.25
	_box(hat, Vector3(-0.55, 1.35, -1.25), Vector3(0.62, 0.62, 0.12), mustard)
	_box(hat, Vector3(0.62, 1.4, -1.16), Vector3(0.7, 0.6, 0.12), Color("#7c5236"))


## A flat drum round `parent`'s own up line.
func _ring(parent: Node3D, up: float, wide: float, tint: Color, tall: float = 0.52) -> MeshInstance3D:
	var part: MeshInstance3D = _box(parent, Vector3(0, up, 0), Vector3(wide, tall, wide), tint)
	var can := CylinderMesh.new()
	can.top_radius = wide * 0.5 * V
	can.bottom_radius = can.top_radius
	can.height = tall * V
	can.radial_segments = 20
	can.rings = 1
	can.material = _materials[tint]
	part.mesh = can
	return part
