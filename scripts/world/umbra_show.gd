extends Node3D
## A party's sky belongs to its trip. Only the seats and speech follow a reader.

const PanelScript := preload("res://scripts/ui/umbra_dark_ui.gd")
const WARM := Color("#ffb452")
const THROUGH := Color("#c94f32")
var people: Array[NpcFigure] = []
var lamp: OmniLight3D
var bulb: MeshInstance3D
var ledge: UmbraLedge
var panel: PanelScript
var _dyes: Dictionary[StandardMaterial3D, Color] = {}
var _watching := false
var _moved := false
var _bit := false
var _tilt := 0.0
var _start: Vector3
var _clap := 0.0
var sounds := UmbraSounds.new()
# -1 until first seen, so that joining mid-scene replays nothing.
var _was_dark := -1
var _was_lit := -1


func open(place: UmbraLedge) -> void:
	ledge = place
	_start = place.scene.walker.position
	add_child(sounds)
	panel = PanelScript.new()
	place.scene.get_node("UI").add_child(panel)
	panel.open(place, _sit)
	# Until the meter is read they stay seated, even for a reader who has heard it all.
	if GameState.umbra_stage == "sided":
		_sit()


func _at() -> int:
	return GameState.umbra_state.audience.get(GameState.local_player_id, 0)


# Steps taken while waiting don't count against the view of the dark.
func _face_mars() -> void:
	_moved = false
	_start = ledge.scene.walker.position


func _sit() -> void:
	if _watching:
		return
	_watching = true
	_face_mars()
	for title: String in ["BenchWest", "BenchEast"]:
		var center := Vector3(-3.35 if title == "BenchWest" else 3.35, 1.06, 2.05)
		(ledge.get_node(title) as MeshInstance3D).mesh = RoundKit.made("umbra_low_" + title, UmbraLedgeArt.bench.bind(center, true))
	# A folding leaf at the aisle gives the west bench room for six.
	RoundKit.node(self, "Leaf", "umbra_leaf", func(k: RoundKit) -> void:
		k.box(Vector3(0.8, 0.14, 0.55), UmbraLedgeArt.MOSS, Vector3(-1.38, 1.07, 1.94))
		k.rod(Vector3(-1.16, 1, 2), Vector3(-1.92, 0.83, 2), 0.056, UmbraLedgeArt.IRON))
	for i: int in UmbraCase.VIEWERS:
		var person := NpcFigure.make(UmbraPeople.IDS[i]) if i < 2 else UmbraPeople.make_member(i - 2)
		add_child(person)
		people.append(person)
		person.get_node("NameTag").hide()
		person.get_node("MoodIcon").hide()
		for prop: String in ["Ledger", "BadgeTin", "Mug"]:
			var held := person.find_child(prop, true, false) as MeshInstance3D
			if held != null:
				held.hide()
		var seat := 1 - i if i < 2 else i
		var x := 4.68 - seat * 0.665 if i < 5 else -4.68 + (i - 5) * 0.67
		person.scale = Vector3(0.51, 0.74, 0.7)
		person.position = Vector3(x, 1.14 - FigurePoses.SEAT_M * person.scale.y, 1.87)
		person.act(FigurePoses.SIT, true)
		person.set_process(false)
		_dye(person, i)
		ledge._solid(Vector3(x, 1.61, 1.8), Vector3(0.66, 1.12, 0.78))
	lamp = OmniLight3D.new()
	add_child(lamp)
	lamp.omni_range = 1.9
	bulb = MeshInstance3D.new()
	var globe := SphereMesh.new()
	globe.radius = 0.115
	globe.height = 0.29
	bulb.mesh = globe
	lamp.add_child(bulb)


# Keep the camp's shared materials untouched. The two officers' dyes are baked into their cloth.
func _dye(person: NpcFigure, index: int) -> void:
	for part: MeshInstance3D in person._upper.find_children("*", "MeshInstance3D", true, false):
		if person._head.is_ancestor_of(part):
			continue
		for face: int in part.mesh.get_surface_count():
			var original := part.get_active_material(face) as StandardMaterial3D
			if original == null or original.resource_name != ("cloth" if index < 2 else "poncho"):
				continue
			var local := original.duplicate() as StandardMaterial3D
			local.vertex_color_use_as_albedo = false
			_dyes[local] = NpcFigure.CAMPERS[person.npc_id].cloth if index < 2 else UmbraPeople.MEMBERS[index - 2].poncho
			part.set_surface_override_material(face, local)


func tick(delta: float) -> void:
	var at := _at()
	var light := ledge.ring.light
	panel.tick(delta, at, _watching)
	if not _watching:
		return
	var walker := ledge.scene.walker
	if not _bit and light.active and light.before_s > 0.0 and light.before_s <= 10.0:
		_bit = true
		_face_mars()
	if Vector2(walker.position.x - _start.x, walker.position.z - _start.z).length() > 0.025 or walker.model.speed_mps > 0.1:
		_moved = true
	var tilt := 0.0 if _moved else move_toward(_tilt, 1.0 if at < UmbraDark.END else 0.0, delta)
	if tilt != _tilt:
		_tilt = tilt
		var camera := ledge.scene.camera
		camera.rotation_degrees.x = lerpf(-30, -18, tilt)
		camera.position = Vector3.UP * lerpf(5.8, 4.6, tilt) + camera.basis.z * 40.0
		camera.show_height(lerpf(22.6, 18.6, tilt))
		ledge.ring.position.y = -1.65 * tilt
	for dye: StandardMaterial3D in _dyes:
		dye.albedo_color = Color("#a37052").lerp(_dyes[dye], ledge.ring.sun.light_energy / 1.1)
	var desmond := people[UmbraQuests.DESMOND]
	lamp.visible = light.dark and at >= UmbraDark.GLOW and at < UmbraDark.REPLY
	var covered := at >= UmbraDark.COVER and at < UmbraDark.OFFER
	lamp.position = desmond.position + Vector3(0.38, 0.58 if at == UmbraDark.OFFER else 0.24, 0.02)
	lamp.light_color = THROUGH if covered else WARM
	lamp.light_energy = 0.38 if covered else 1.6
	bulb.material_override = TunnelLook.glow_mat(lamp.light_color, lamp.light_energy)
	if _was_dark == 0 and light.dark:
		sounds.ask(&"breath")
	_was_dark = int(light.dark)
	sounds.want[&"hold"] = 1.0 if light.dark else 0.0
	if _was_lit >= 0 and _was_lit != int(lamp.visible):
		sounds.ask(&"lamp")
	_was_lit = int(lamp.visible)
	for person: NpcFigure in people:
		person.advance(delta)
		person._head.rotation.x = 0.34
	if lamp.visible:
		desmond._head.rotation = Vector3(-0.42 if at in [UmbraDark.GLOW, UmbraDark.COVER] else 0.26, -0.48, 0)
		desmond._arms[1].rotation = Vector3(0.0, 0, 1.4 if at == UmbraDark.OFFER else (0.53 if covered else 0.1))
	if at == UmbraDark.BEAD and light.phase >= 1.0:
		if _clap <= 0.9 and _clap + delta > 0.9:
			sounds.ask(&"clap")
		_clap += delta
		if _clap > 0.9:
			for side: int in 2:
				var beat := 0.4 if GameSettings.reduced_effects() else 0.35 + 0.28 * sin(12 * _clap)
				desmond._arms[side].rotation = Vector3(1.25, 0, -NpcFigure.SIDES[side] * beat)
