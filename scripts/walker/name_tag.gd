class_name NameTag
extends Label3D
## A name over somebody's head: a player's on foot or in a rover, a visitor's, or one of the
## people of the farm (`yields`). One size everywhere but the dome, and none covers another.
##
## Players: where two would cover each other on the screen, the later one in the scene stands a
## row higher. The people of the farm never do. Where one of their names would cover a player's,
## or the name of somebody nearer to who the camera follows, it fades out. So in a busy place you
## read who you stand by. Every number here is a [PLACEHOLDER].

## As big as the words of a signal (PingMarkers).
const PIXEL: float = WatchBoard.FARM_PIXEL
## In the dome, seen from a few metres off.
const CLOSE_PIXEL: float = WatchBoard.DOME_PIXEL
const FONT: int = 28
const OUTLINE: int = 10
const GROUP: StringName = &"name_tags"
## A row's height, how far clear a name must be to come down again, and how fast it moves.
const ROW_M: float = 0.42
const CLEAR_M: float = 0.3
const LIFT_PER_S: float = 10.0
## Somebody must be this much nearer to take over a name that shows, and names fade this fast.
const KEEP_M: float = 1.0
const FADE_PER_S: float = 5.0

## After the name of a friend whose game the host's hasn't heard for as long as a friend waits for the
## host's word (HostWaitSign) [PLACEHOLDER]. Only the host's screen can say it.
const POOR_LINE: String = "%s · poor line"

## Whose it is, for a player on foot: their signal says the name too.
var player_id: String = ""
## The same for a passenger, whose signal does not stand over their head.
var rider_id: String = ""
## Who it names. `text` is this, or this with POOR_LINE.
var words: String = "":
	set(value):
		words = value
		_write()
var _poor: bool = false
var yields: bool = false
## How far it is up to clear the others. Whoever places the tag adds it.
var lift_m: float = 0.0
var _row_m: float = 0.0
var _shows: bool = true
var _phone_sized: bool = false


static func make(named: String, close: bool = false) -> NameTag:
	var tag := NameTag.new()
	tag.name = "NameTag"
	tag.words = named
	tag.pixel_size = CLOSE_PIXEL if close else PIXEL
	tag.font_size = FONT
	tag.outline_size = OUTLINE
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = ScopeTheme.INK
	tag.outline_modulate = Color.BLACK
	tag.add_to_group(GROUP)
	return tag


func _write() -> void:
	text = POOR_LINE % words if _poor and words != "" else words


## The mark is there while the line is quiet and goes with the first answer.
func _look_at_the_line() -> void:
	var poor: bool = CoopSession.is_quiet(rider_id if player_id == "" else player_id, HostWaitSign.AFTER_MS)
	if poor != _poor:
		_poor = poor
		_write()


func _process(delta: float) -> void:
	_look_at_the_line()
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or not is_visible_in_tree():
		return
	_fit_phone(camera)
	if not yields:
		_clear_the_rest(camera, delta)
	elif camera.is_position_in_frustum(global_position):
		_shows = _has_room(camera)
	modulate.a = move_toward(modulate.a, 1.0 if _shows else 0.0, FADE_PER_S * delta)
	outline_modulate.a = modulate.a


## Larger on a small screen, and up from its foot, so it does not come down over the face.
func _fit_phone(camera: Camera3D) -> void:
	if not PhoneZoom.is_small():
		if _phone_sized:
			_phone_sized = false
			scale = Vector3.ONE
			offset.y = 0.0
		return
	_phone_sized = true
	scale = Vector3.ONE
	var by: float = LabelZoom.for_phone(self, camera)
	scale *= by
	offset.y = ROW_M / pixel_size * 0.5 * (1.0 - 1.0 / by)


## For one of the farm's people: true where no name that goes before theirs is in the way.
func _has_room(camera: Camera3D) -> bool:
	var own: Rect2 = _on_screen(camera, 0.0)
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other := node as NameTag
		if other != self and other._shows and other._is_up(get_viewport()) and own.intersects(other._on_screen(camera, other._row_m)) and other._goes_before(self, camera):
			return false
	return true


## Lifts the tag over the players' before it that it would cover. Someone whose signal is up over
## their head gives way instead: a row up is where the signal is, and it says their name.
func _clear_the_rest(camera: Camera3D, delta: float) -> void:
	var own: Rect2 = _on_screen(camera, 0.0)
	if _row_m > 0.0:
		# Kept to both sides and upward (y is up here): one who stands lower on the screen jumps
		# over the other's name, and must not drop back at the first step away.
		own = own.grow_individual(CLEAR_M, 0.0, CLEAR_M, CLEAR_M)
	var signals: bool = _signals()
	var taken: Array[Rect2] = []
	var before: bool = true
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other := node as NameTag
		if other == self:
			before = false
		elif (before or signals) and not other.yields and other._is_up(get_viewport()) and not other._signals():
			taken.append(other._on_screen(camera, other._row_m))
	_shows = not (signals and taken.any(own.intersects))
	if not _shows:
		return
	# Each one it still covers puts it a row up, at most once for each.
	var from: float = own.position.y
	for i: int in taken.size():
		for other: Rect2 in taken:
			if own.intersects(other):
				own.position.y = other.end.y
	_row_m = (own.position.y - from) / maxf(camera.global_basis.y.y, 0.3)
	var next: float = lerpf(lift_m, _row_m, 1.0 - exp(-LIFT_PER_S * delta))
	position.y += next - lift_m
	lift_m = next


## True if this name, which shows, keeps `other`, one of the farm's people, out where they meet.
func _goes_before(other: NameTag, camera: Camera3D) -> bool:
	return not yields or _away_m(camera) - KEEP_M < other._away_m(camera) - (KEEP_M if other._shows else 0.0)


## Metres over the ground from who the camera follows, or from the camera where it follows nobody.
func _away_m(camera: Camera3D) -> float:
	var iso := camera as IsoCamera
	var from: Node3D = iso.target if iso != null and is_instance_valid(iso.target) and iso.target.is_inside_tree() else camera
	var way: Vector3 = global_position - from.global_position
	return Vector2(way.x, way.z).length()


func _is_up(view: Viewport) -> bool:
	return text != "" and is_visible_in_tree() and get_viewport() == view


## True while a signal stands over this player's head (Here is on the ground).
func _signals() -> bool:
	return CoopPing.marks.has(player_id) and CoopPing.marks[player_id]["kind"] != CoopPing.HERE


## Where the tag is on the camera's own plane, in metres, y up, with the tag `up_m` up.
func _on_screen(camera: Camera3D, up_m: float) -> Rect2:
	var at: Vector3 = global_position + Vector3.UP * (up_m - lift_m)
	var wide: float = get_aabb().size.x * scale.x
	return Rect2(at.dot(camera.global_basis.x) - wide / 2.0, at.dot(camera.global_basis.y) - ROW_M / 2.0, wide, ROW_M * scale.y)
