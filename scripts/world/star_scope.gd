class_name StarScope
extends Node3D
## Captain Quill's star scope (slice 453): a stand by her ship and one on the colony's datum,
## the scope on whichever was used last, and when it is all over the sign Pim paints for the
## datum, with Orin's hat on its post. Nothing here is solid and no ground is kept for it: a
## farm that has something built on the datum keeps it, and the stand and the sign are drawn
## over it. Sizes and tints are [PLACEHOLDER].

const FACE_VIEW_DEG: float = QuillShip.FACE_VIEW_DEG
const VOXEL_M: float = 0.062
const SIGN_VOXEL_M: float = 0.07
## How high the scope's base sits on its stand, in the model's voxels (tools/voxgen/cute453).
const STAND_TOP_VOXELS: float = 23.0
const WOOD := Color("#b08d62")
const FELT := Color("#6b5b4a")
const BAND := Color("#3f4e63")
const LAMP := Color("#dfe6ff")

var _stands: Dictionary = {}  # spot -> Node3D
var _scope: Node3D
var _sign: Node3D
var _datum_label: Label3D


static func build() -> StarScope:
	var root := StarScope.new()
	root.name = "StarScope"
	for spot: String in StarCase.SPOTS:
		var piece: Node3D = QuillShip._piece(root, spot.capitalize() + "Stand", StarCase.stand(spot), FACE_VIEW_DEG)
		if QuillShip._model(piece, "star_scope_stand", VOXEL_M) == null:
			_plain_stand(piece)
		_shadow(piece, 0.9)
		root._stands[spot] = piece
	root._scope = Node3D.new()
	root._scope.name = "Scope"
	root.add_child(root._scope)
	if QuillShip._model(root._scope, "star_scope", VOXEL_M) == null:
		_plain_scope(root._scope)
	# A shaded chart lamp, so the scope can be found on the nights it is wanted.
	var lamp := OmniLight3D.new()
	lamp.name = "ChartLamp"
	lamp.position = Vector3(0.0, 1.1, 0.5)
	lamp.light_color = LAMP
	lamp.omni_range = 3.2
	lamp.light_energy = 0.7
	root._scope.add_child(lamp)
	root._datum_label = TunnelLook.label(StarCase.line("map_datum"), ClaimPatch.ground(StarCase.DATUM_STAND) + Vector3.UP * 2.6, QuillShip.HULL)
	root.add_child(root._datum_label)
	root._sign = QuillShip._piece(root, "PimSign", StarCase.SIGN_AT, FACE_VIEW_DEG)
	if QuillShip._model(root._sign, "pim_sign", SIGN_VOXEL_M) == null:
		_plain_sign(root._sign)
	_shadow(root._sign, 1.3)
	var words: Label3D = TunnelLook.label(StarCase.line("after_sign"), Vector3.UP * 3.5, QuillShip.PAPER)
	words.name = "Words"
	root._sign.add_child(words)
	return root


static func _shadow(piece: Node3D, across: float) -> void:
	if CuteLook.enabled():
		CuteLook.add_blob_shadow(piece, Vector2(across, across))


static func _plain_stand(piece: Node3D) -> void:
	var top: float = STAND_TOP_VOXELS * VOXEL_M
	for i: int in 3:
		var turn: float = 90.0 + i * 120.0
		var out := Vector3(cos(deg_to_rad(turn)), 0.0, sin(deg_to_rad(turn)))
		var leg: MeshInstance3D = QuillShip._block(piece, Vector3(0.09, top + 0.06, 0.09), out * 0.28 + Vector3.UP * (top * 0.5 - 0.06), WOOD)
		# Each leg leans in to the head: turned about the level line across its way out.
		leg.basis = Basis(Vector3(out.z, 0.0, -out.x), -0.36)
		QuillShip._block(piece, Vector3(0.18, 0.08, 0.18), out * 0.52 + Vector3.UP * 0.04, QuillShip.SAGE)
	QuillShip._round(piece, 0.2, 0.14, Vector3.UP * (top - 0.07), QuillShip.BRASS)


static func _plain_scope(piece: Node3D) -> void:
	QuillShip._round(piece, 0.24, 0.12, Vector3.UP * 0.06, QuillShip.BRASS)
	for x: float in [-0.2, 0.2]:
		QuillShip._block(piece, Vector3(0.09, 0.44, 0.2), Vector3(x, 0.32, 0), QuillShip.SAGE)
	QuillShip._round(piece, 0.13, 0.84, Vector3(0, 0.47, 0), QuillShip.HULL, Vector3(-55, 0, 0))
	QuillShip._round(piece, 0.16, 0.14, Vector3(0, 0.47, 0) + Vector3(0, 0.574, -0.819) * 0.42, QuillShip.GLASS, Vector3(-55, 0, 0))
	QuillShip._block(piece, Vector3(0.28, 0.06, 0.1), Vector3(0, 0.68, 0.02), QuillShip.BRASS, Vector3(-30, 17, 7))


static func _plain_sign(piece: Node3D) -> void:
	QuillShip._block(piece, Vector3(0.14, 2.2, 0.14), Vector3(0, 1.1, 0), WOOD)
	QuillShip._block(piece, Vector3(1.56, 1.0, 0.08), Vector3(0, 1.58, -0.1), QuillShip.PAPER, Vector3(0, 0, 3.5))
	# A small house, the arrow that points at it, and a line of paint where the words go.
	QuillShip._block(piece, Vector3(0.38, 0.3, 0.04), Vector3(-0.4, 1.44, -0.15), QuillShip.COAT)
	QuillShip._block(piece, Vector3(0.34, 0.34, 0.04), Vector3(-0.4, 1.6, -0.152), QuillShip.ROSE, Vector3(0, 0, 45))
	QuillShip._block(piece, Vector3(0.1, 0.12, 0.05), Vector3(-0.4, 1.45, -0.16), QuillShip.PAPER)
	QuillShip._block(piece, Vector3(0.5, 0.07, 0.04), Vector3(0.34, 1.46, -0.15), QuillShip.ROSE)
	for turn: float in [45.0, -45.0]:
		QuillShip._block(piece, Vector3(0.24, 0.07, 0.04), Vector3(0.16, 1.46 + (0.07 if turn > 0.0 else -0.07), -0.15), QuillShip.ROSE, Vector3(0, 0, turn))
	QuillShip._block(piece, Vector3(0.8, 0.06, 0.04), Vector3(0.2, 1.86, -0.15), QuillShip.COAT)
	QuillShip._block(piece, Vector3(0.5, 0.06, 0.04), Vector3(0.3, 1.2, -0.15), QuillShip.COAT)
	# Orin's hat on the top of the post.
	QuillShip._round(piece, 0.42, 0.06, Vector3(0.06, 2.24, 0), FELT, Vector3(0, 0, -15))
	QuillShip._round(piece, 0.22, 0.26, Vector3(0.1, 2.38, 0), FELT, Vector3(0, 0, -15))
	QuillShip._round(piece, 0.235, 0.07, Vector3(0.075, 2.3, 0), BAND, Vector3(0, 0, -15))


func _ready() -> void:
	GameState.second_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var open: bool = StarCase.open(GameState)
	var state: Dictionary = StarCase.of(GameState.second_state)
	var finished: bool = bool(state.done)
	(_stands["ship"] as Node3D).visible = open
	(_stands["datum"] as Node3D).visible = open and bool(state.lent) and not finished
	_datum_label.visible = (_stands["datum"] as Node3D).visible
	# The scope goes back to the ship's stand when it is over: it is the captain's.
	var on: Node3D = _stands["ship" if finished else StarCase.scope_spot(GameState.second_state)]
	_scope.visible = open
	_scope.position = on.position + Vector3.UP * STAND_TOP_VOXELS * VOXEL_M
	_scope.rotation.y = on.rotation.y
	_sign.visible = finished
