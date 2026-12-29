class_name PetsAtHome
extends Node3D
## Who lies in the house's pet bed: the companions that are out with nobody (PetFollower.is_out), the
## host's first, as many as the bed holds. HouseWing puts it in the bed, so it moves and turns with it.
## Only a look, worked out on each screen from what everybody already has: nothing saved, sent or
## paid, and nothing to click. Every number is a [PLACEHOLDER].

## How often it looks who is home, how long a breath takes, and how much a back rises with it.
const LOOK_S: float = 0.5
const BREATH_S: float = 4.0
const BREATH: float = 0.035
## How deep it lies, as a part of its height: its feet are in the cushion.
const SUNK: float = 0.22

var bed_id: String = ""
var _shown: Array[String] = []
var _wait_s: float = 0.0
var _clock_s: float = 0.0


static func make(piece_id: String) -> PetsAtHome:
	var made := PetsAtHome.new()
	made.name = "PetsAtHome"
	made.bed_id = piece_id
	return made


## The companions at home, by species: the host's, then those of who is here, then the others'.
static func at_home() -> Array[String]:
	var players: Array[String] = [GameState.HOST_PLAYER_ID]
	for player: String in GameState.players_present() + Array(GameState.player_pets.keys(), TYPE_STRING, "", null):
		if not player in players:
			players.append(player)
	var out: Array[String] = []
	for player: String in players:
		var id: String = GameState.active_pet(player)
		var moment: PetMoment = CoopWalkers.pet_poses.get(player)
		if moment and moment.species == id and GameState.place_of(player) == ZonePresence.DOME:
			continue
		if id != "" and not Pets.species(id).is_empty() and not PetFollower.is_out(player):
			out.append(id)
	return out


func _ready() -> void:
	look()


func _process(delta: float) -> void:
	_wait_s -= delta
	if _wait_s <= 0.0:
		look()
	if GameClock.paused or GameClock.seconds_per_day <= 0 or GameSettings.reduced_effects() or not is_visible_in_tree():
		return
	_clock_s = fmod(_clock_s + delta, BREATH_S * 100.0)
	for i: int in get_child_count():
		# Two of them don't breathe as one.
		(get_child(i) as Node3D).scale.y = 1.0 + BREATH * sin((_clock_s / BREATH_S + i * 0.4) * TAU)


## Lays down who is home now, if that has changed.
func look() -> void:
	_wait_s = LOOK_S
	var spots: Array = DecorLookFurniture.PET_SPOTS[bed_id]
	var home: Array[String] = at_home().slice(0, spots.size())
	if home == _shown:
		return
	_shown = home
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for i: int in home.size():
		_lay(home[i], spots[i])


## One of them on its spot, [where, turn, the room it has]: no larger than on the farm.
func _lay(id: String, spot: Array) -> void:
	var lying := Node3D.new()
	lying.name = "Lying%d" % get_child_count()
	lying.position = spot[0]
	lying.rotation.y = spot[1]
	add_child(lying)
	var pet: Node3D = PetFollower.model(id)
	if pet is PetFollower.Paws:
		pet.body.position.y = -0.65
		pet.head.rotation.x = -0.25
		for eye: MeshInstance3D in pet.eyes:
			eye.scale.y = 0.09
	PlushSpider.walk(pet, 0.0, false)
	lying.add_child(pet)
	var box: AABB = _box_of(lying, pet)
	var room: Vector3 = spot[2]
	var fit: float = minf(1.0, minf(room.x / box.size.x, minf(room.y / box.size.y, room.z / box.size.z)))
	pet.scale *= fit
	var middle: Vector3 = box.get_center() * fit
	pet.position -= Vector3(middle.x, box.position.y * fit + box.size.y * fit * SUNK, middle.z)


## What the pet fills, as `lying` sees it.
static func _box_of(lying: Node3D, pet: Node3D) -> AABB:
	var out := AABB()
	for node: Node in [pet] + pet.find_children("*", "VisualInstance3D", true, false):
		var part := node as VisualInstance3D
		if part == null:
			continue
		var box: AABB = lying.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		out = box if out.size == Vector3.ZERO else out.merge(box)
	return out
