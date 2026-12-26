class_name DipstickProps
extends RefCounted

const D := preload("res://scripts/quest/dipstick_quest.gd")
const Art := preload("res://scripts/world/maybe_yard_props.gd")
const HONEY := Color("#ff962c")

static func rule(kit: RoundKit, count: int) -> void:
	kit.can(0.032, 0.032, 2.05, Art.CREAM)
	kit.can(0.046, 0.046, 0.09, Art.TEAL, Vector3.UP * 1.97)
	for i: int in range(1, count + 1):
		kit.can(0.054, 0.054, 0.034, Art.INK, Vector3.UP * (D.height(i) / 100 - 0.017), Vector3.ZERO, 10)

static func figure(parent: Node3D, where: String) -> NpcFigure:
	var edda := NpcFigure.make("edda")
	edda.name = "Edda"
	parent.add_child(edda)
	var stick := edda.find_child("Dipstick", true, false) as MeshInstance3D
	if where == "seat":
		Art.drum(parent, Vector3.UP * 0.08, 0.26, 0.16, Art.WOOD)
		Art.drum(parent, Vector3.UP * 0.16, 0.29, 0.08, Art.TEAL)
		edda.act("sit", true)
	if where == "patch": return edda
	# Keep the posed hand still so the rule stands upright beside the seat.
	edda.set_process(false)
	if stick == null: return edda
	var arm: Node3D = stick.get_parent()
	arm.rotation = Vector3.ZERO
	if where == "seat":
		stick.mesh = RoundKit.made("new_rule", rule.bind(D.MARKS))
		var grip: Vector3 = edda._body.transform * edda._upper.transform * arm.transform * stick.position
		stick.position.y += 0.04 - grip.y
	else:
		stick.hide()
	return edda

static func visitor(parent: Node3D, where: String) -> void:
	var edda := figure(parent, where)
	edda.position = Vector3(-1.28, 0, -0.34)
	edda.rotation.y = -PI / 2
	if where != "jar":
		edda.rotation.y = ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG)
		return
	var hand := edda.find_child("Dipstick", true, false) as Node3D
	if hand == null: return
	var arm: Node3D = hand.get_parent()
	arm.rotation.x = 1.3
	var grip: Vector3 = edda.transform * edda._body.transform * edda._upper.transform * arm.transform * hand.position
	var jar := Art._group(parent, "Jar", grip + Vector3.UP * 0.11)
	jar.rotation.z = deg_to_rad(-115)
	Art.drum(jar, Vector3.ZERO, 0.13, 0.31, HONEY)
	Art.drum(jar, Vector3.UP * 0.15, 0.11, 0.06, Art.CREAM)
	Art.drum(jar, Vector3.DOWN * 0.1, 0.135, 0.047, Art.TEAL)
	var stream := RoundKit.new()
	stream.rod(jar.transform * Vector3.UP * 0.17, HOLE, 0.035, HONEY)
	var wax := MeshInstance3D.new()
	wax.mesh = stream.mesh()
	parent.add_child(wax)

const HOLE := Vector3(-0.83, 1.41, 0)
