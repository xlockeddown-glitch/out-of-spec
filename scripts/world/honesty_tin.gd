class_name HonestyTin
extends Inspectable
## Bram's honesty tin and its sign, on open ground just north-west of his bay while he is away from it (slice 463). It is not beside the stand: the farm camera looks from the south-east, so there the stand, RockC or the lab dome is in front of the tin, or the drive, a road or a trail is under it. Until slice 1239 it stood south of the stand, which the bigger dome now hides (FirstDome.TIN_AT).
## His trade works without him: this only says so. No CR goes through it.
##
## Scenery: no body, nothing saved or sent. Host and guest both read it off the figure's own place
## (GameState.npc_pose). Only the tin can be clicked, not the sign. Places and sizes are [PLACEHOLDER].

const TABLE: StringName = &"honesty_tin"
const BRAM: String = "bram"
## The tin, in the lane outside the field's fence, by the bay's far corner where the farm camera sees it clear,
## off the bay's drive, every road and trail, the autopilot's lanes round the stand and Bram's rounds.
## The sign stands 0.95 m from it (this offset is turned by the tin's yaw).
const AT := Vector2(10.75, -8.0)
const SIGN_AT := Vector3(0.672, 0.0, 0.672)
## The ground both stand on.
const FOOTPRINT := Rect2(9.25, -9.10, 1.95, 1.6)
## This near his stop he is at his bay: a rover in the way moves him up to SIDE_MAX_M aside.
const AT_BAY_M: float = NpcRounds.SIDE_MAX_M + 1.0
const REFRESH_S: float = 1.0
const CLICK_SIZE := Vector3(0.5, 0.75, 0.5)
## The board between its two round ends, and their radius.
const BOARD_M: float = 0.76
const BOARD_R: float = 0.27
const BOARD_Y: float = 0.98
const WOOD := Color("#b98a5a")
const WOOD_DARK := Color("#7d5636")
const PAPER := Color("#fff1d3")
const INK := Color("#3a2414")
const TIN := Color("#d9694a")
const LID := Color("#e9b44c")

var sign_label: Label3D
var _crowded: bool = false


## `read_out`: shows what the tin says.
static func build(read_out: Callable) -> HonestyTin:
	var tin := HonestyTin.new()
	tin.inspected.connect(read_out)
	return tin


static func said(key: String) -> String:
	return PlayerText.clean(str(DataManager.get_value(TABLE, key, "")))


## The line for a day: they take turns.
static func line_for(day: int) -> String:
	var lines: Variant = DataManager.get_value(TABLE, "lines", [])
	if not lines is Array or (lines as Array).is_empty():
		return ""
	return PlayerText.clean(str(lines[posmod(day, (lines as Array).size())]))


## Whether a figure with this pose (GameState.npc_pose) is away from Bram's bay. `detour`
## (GameState.npc_detour) is the one the pose was worked out with.
static func away(pose: Dictionary, detour: Dictionary = {}) -> bool:
	if pose.is_empty() or str(pose["zone"]) != NpcRounds.FARM:
		return true
	return (pose["at"] as Vector2).distance_to(bay_at(detour)) > AT_BAY_M


## Where his round starts: his stop at the bay, or where a building has moved it to.
static func bay_at(detour: Dictionary = {}) -> Vector2:
	return NpcRounds.point_at(BRAM, NpcRounds.route_points(BRAM)[0]["s"], detour)["at"]


func _init() -> void:
	name = "HonestyTin"
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	enabled = false
	visible = false
	position = ClaimPatch.ground(AT)
	rotation.y = ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = CLICK_SIZE
	shape.shape = box
	shape.position.y = CLICK_SIZE.y * 0.5
	add_child(shape)
	_build_tin()
	_build_sign()


func _build_tin() -> void:
	# A stump to stand on, then the tin: body, paper band, lid, rim, slot.
	_round(self, 0.23, 0.26, 0.13, WOOD)
	_round(self, 0.24, 0.04, 0.25, WOOD_DARK)
	_round(self, 0.16, 0.28, 0.41, TIN)
	_round(self, 0.165, 0.12, 0.40, PAPER)
	_round(self, 0.175, 0.05, 0.56, LID)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.145
	rim.outer_radius = 0.185
	add_child(TunnelLook.part(rim, Vector3(0, 0.585, 0), TunnelLook.flat_mat(LID)))
	var slot: MeshInstance3D = TunnelLook.part(TunnelLook.box(Vector3(0.16, 0.012, 0.04)), Vector3(0, 0.588, 0), TunnelLook.flat_mat(INK))
	slot.name = "Slot"
	add_child(slot)
	CuteLook.add_blob_shadow(self, Vector2(0.36, 0.36))


func _build_sign() -> void:
	var post := Node3D.new()
	post.name = "Sign"
	post.position = SIGN_AT
	post.rotation_degrees.z = 2.0  # Put up by hand.
	add_child(post)
	_round(post, 0.045, 0.95, 0.475, WOOD_DARK, 0.05)
	_board(post, BOARD_R, 0.05, 0.0, TunnelLook.flat_mat(WOOD))
	var paper: StandardMaterial3D = TunnelLook.flat_mat_unique(PAPER)
	paper.emission_enabled = true  # So the words read in the stand's shade and after dark.
	paper.emission = PAPER
	paper.emission_energy_multiplier = 0.3
	_board(post, BOARD_R - 0.03, 0.02, -0.03, paper)
	sign_label = ClaimPatch.label(said("sign"), 64, 0.0019)
	sign_label.name = "Words"
	sign_label.modulate = INK
	sign_label.outline_size = 0
	sign_label.position = Vector3(0, BOARD_Y, -0.045)
	sign_label.rotation.y = PI  # The sign faces -Z.
	post.add_child(sign_label)
	CuteLook.add_blob_shadow(post, Vector2(0.4, 0.2))


static func _round(parent: Node3D, radius: float, height: float, y: float, color: Color, z: float = 0.0) -> void:
	parent.add_child(TunnelLook.part(TunnelLook.cylinder(radius, height), Vector3(0, y, z), TunnelLook.flat_mat(color)))


## A plank with round ends.
static func _board(parent: Node3D, radius: float, thick: float, z: float, material: Material) -> void:
	parent.add_child(TunnelLook.part(TunnelLook.box(Vector3(BOARD_M, radius * 2.0, thick)), Vector3(0, BOARD_Y, z), material))
	for side: float in [-0.5, 0.5]:
		parent.add_child(TunnelLook.part(TunnelLook.cylinder(radius, thick), Vector3(BOARD_M * side, BOARD_Y, z), material, Vector3(90, 0, 0)))


func _ready() -> void:
	hint = said("name")
	clicked.connect(func() -> void: inspected.emit(line_for(GameClock.get_day_index())))
	var timer := Timer.new()
	timer.wait_time = REFRESH_S
	timer.autostart = true
	timer.timeout.connect(refresh)
	add_child(timer)
	GameState.farm_loaded.connect(_look_at_ground)
	GameState.structures_changed.connect(_look_at_ground)
	GameState.stone_changed.connect(_look_at_ground)
	_look_at_ground()


func refresh() -> void:
	show_it(away(GameState.npc_pose(BRAM), GameState.npc_detour(BRAM)) and not _crowded and not _overgrown())


## An old farm can still have a crop from before the fence here. It stays until it is picked, so the tin waits.
static func _overgrown() -> bool:
	var size := Vector2.ONE * Terrain.CELL_M
	return GameState.plantings.keys().any(func(cell: Vector3i) -> bool:
		return cell.y == 0 and FOOTPRINT.intersects(Rect2(Vector2(cell.x, cell.z) * Terrain.CELL_M, size)))


## Where a player has built on this ground there is no room for the tin.
func _look_at_ground() -> void:
	_crowded = NpcDetours.built_rects(GameState.structures, GameState.stone_pieces).any(func(rect: Rect2) -> bool: return rect.intersects(FOOTPRINT))
	refresh()


## In the group of props to look at only while it is there.
func show_it(on: bool) -> void:
	visible = on
	if on:
		add_to_group(GROUP)
	elif is_in_group(GROUP):
		remove_from_group(GROUP)
	if enabled != on:
		enabled = on
