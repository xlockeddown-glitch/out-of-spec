class_name FieldHouse
extends Node3D
## The window and the town's two editions. The shared clock also positions
## each scrap of paper, so a visit can begin anywhere in the shower.

signal banners_changed(edition: String)

const SCRAPS: Array[Color] = [HullabalooTown.CREAM, HullabalooTown.TEAL, HullabalooTown.MAGENTA, HullabalooTown.MUSTARD]

var market: Node3D
var paper: Node3D
var _edition := ""
var _original_click: int
var _click := 0
var _banners: Array[MeshInstance3D] = []
var _inks: Array[Color] = []
var _pointer := Node3D.new()
var _labels := Node3D.new()


func build(town: HullabalooTown, house: Node3D) -> void:
	_original_click = KnobCase.old_position()
	name = "Window"
	house.add_child(self)
	position = Vector3(0, 1.4, 3.0)
	town._ball(Vector3.ZERO, Vector3(3.4, 1.86, 0.74), town.TEAL, self)
	town._ball(Vector3(0, 0, 0.15), Vector3(3.14, 1.62, 0.62), town.PLUM, self)
	town._ball(Vector3(-0.68, 0.08, 0.33), Vector3(1.15, 1.14, 0.35), town.GLOW, self)
	town._ball(Vector3(0, -0.85, 0.15), Vector3(3.55, 0.24, 1.25), town.MUSTARD, self)
	var dial := town._can(Vector3(0.62, 0, 0.45), 0.71, 0.71, 0.16, town.CREAM, self)
	dial.rotation.x = PI / 2
	dial.add_child(_labels)
	dial.add_child(_pointer)
	town._ball(Vector3.UP * 0.1, Vector3(0.62, 0.3, 0.62), town.RUST, dial)
	town._ball(Vector3(0, 0.24, 0.17), Vector3(0.09, 0.08, 0.36), town.CREAM, _pointer)
	for pos: int in range(1, int(KnobCase.num("positions")) + 1):
		var ray := Vector3.BACK.rotated(Vector3.UP, _angle(pos))
		town._ball(ray * 0.4 + Vector3.UP * 0.09, Vector3.ONE * 0.075, town.TEAL, dial)
		var label := town._words(SP811.number(KnobCase.label_at(pos), 0), ray * 0.56 + Vector3.UP * 0.1, 22, town.INK, _labels)
		label.rotation.x = -PI / 2
		label.pixel_size = 0.007


func _angle(pos: int) -> float:
	# The face is tipped toward the camera. Match the arc on the meter screen.
	return PI - lerpf(-PI * 0.75, PI * 0.75, (pos - 1) / (KnobCase.num("positions") - 1))


func banner(flag: MeshInstance3D, ink: Color) -> void:
	_banners.append(flag)
	_inks.append(ink)


func furnish(town: HullabalooTown) -> void:
	market = town._group("ParcelMarket", HullabalooHub.PLACES["Junk"] + Vector2(3.5, 1.85))
	for i: int in 3:
		var x := (i - 1) * 0.84
		town._can(Vector3(x, 0.27, 0), 0.37, 0.39, 0.54, town.SAGE, market)
		for j: int in range(1 + i):
			var at := Vector3(x, 0.68 + j * 0.28, 0)
			town._box(at, Vector3(0.66, 0.27, 0.53), town.CREAM, market)
			town._box(at, Vector3(0.045, 0.28, 0.54), town.WOOD, market)
			town._box(at, Vector3(0.67, 0.28, 0.045), town.WOOD, market)
	paper = town._group("Confetti", HullabalooHub.PLACES["Gantry"])
	for i: int in 48:
		var scrap := town._box(Vector3.ZERO, Vector3(0.22, 0.025, 0.36), SCRAPS[i % SCRAPS.size()], paper)
		# Drawn with the see-through things, after the comic ink: a line around a scrap this small is
		# all you would see of it.
		var bright: StandardMaterial3D = HullabalooTown.paint(SCRAPS[i % SCRAPS.size()]).duplicate()
		bright.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		scrap.material_override = bright
		scrap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func refresh(state: Dictionary, days: float, plain: bool) -> void:
	var part: Dictionary = state.get(KnobCase.KEY, {})
	var taken: Array = part.get("read", [])
	_labels.visible = part.get("written", false) or KnobCase.stage(state) in ["dial_labelled", "honest_hour", "chosen"]
	var pick := KnobCase.edition(state)
	var pos: int = 1 if plain else _original_click
	if not part.has("until") and not taken.is_empty():
		pos = taken.back()
	if _click != pos:
		_click = pos
		_pointer.rotation.y = _angle(pos)
	if pick != _edition:
		_edition = pick
		for i: int in _banners.size():
			var ink := _inks[i]
			if pick == "plain":
				ink = ink.lerp(HullabalooTown.CREAM, 0.68)
			elif pick == "festival":
				ink = ink.lightened(0.22)
			_banners[i].material_override = HullabalooTown.paint(ink)
		banners_changed.emit(pick)
	market.visible = pick == "plain"
	paper.visible = KnobCase.confetti(state, days)
	if paper.visible:
		var seconds := days * GameClock.seconds_per_day
		for i: int in paper.get_child_count():
			var scrap := paper.get_child(i) as Node3D
			var t := seconds + i * 2.37
			var radius := 2.35 + sin(t * 1.2) * 0.42 + i % 3 * 0.45
			scrap.position = Vector3(cos(i * 2.4) * radius, 7.5 - fposmod(t * 0.82, 7.5), sin(i * 2.4) * radius)
			scrap.rotation = Vector3(t, i, t * 0.6)
