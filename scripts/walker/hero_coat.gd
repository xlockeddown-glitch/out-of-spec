class_name HeroCoat
extends Skeleton3D
## The bones under the lab coats cut for a main character (`tools/voxgen/cast1242_coat.py`). Over the hips the cloth
## stays with the body. Under them its front lies over a thigh that comes up, and its back goes along with a leg that
## swings behind. Its sides go with the thigh both ways. On a seat the whole skirt turns forward with the thighs.

const BONES: Array[String] = ["Body", "FrontLeft", "FrontRight", "BackLeft", "BackRight", "SideLeft", "SideRight"]
const FRONT: int = 1
const BACK: int = 3
const SIDE: int = 5

var _hero: HeroBody
var _skin := Skin.new()


func _init(hero: HeroBody) -> void:
	name = "CoatBones"
	_hero = hero
	var joint: Vector3 = hero.at("torso")
	for i: int in BONES.size():
		add_bone(BONES[i])
		var at := Vector3.ZERO
		if i >= FRONT:
			# The cloth turns where it lies on the thigh, so it stays as near to a level thigh as to a hanging one.
			at = hero.hips[(i - 1) % 2] - joint
			if i < SIDE:
				at.z += hero.number("coat_front") if i < BACK else hero.number("coat_back")
		var rest := Transform3D(Basis.IDENTITY, at)
		set_bone_rest(i, rest)
		set_bone_pose_position(i, at)
		_skin.add_bind(i, rest.affine_inverse())


## Whether this part of the clothes is cut to move with these bones.
static func moves(mesh: Mesh) -> bool:
	return mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_BONES != 0


func hold(cloth: MeshInstance3D) -> void:
	cloth.skin = _skin
	cloth.skeleton = cloth.get_path_to(self)


## Puts the cloth of side `side` where the thigh has it. `upper` is the body's pose, and `sits` is on a seat or a saddle.
func follow(side: int, thigh: Basis, upper: Basis, sits: bool) -> void:
	var rest: Vector3 = (_hero.at("shin" + HeroBody.SIDES[side]) - _hero.hips[side]).normalized()
	var way: Vector3 = thigh * rest
	var inside: Basis = upper.orthonormalized().inverse()
	var ahead := Vector3(way.x, way.y, minf(way.z, 0.0))
	var behind := Vector3(way.x, way.y, maxf(way.z, 0.0))
	set_bone_pose_rotation(FRONT + side, _turn(rest, inside * ahead))
	set_bone_pose_rotation(SIDE + side, _turn(rest, inside * way))
	set_bone_pose_rotation(BACK + side, _turn(rest, inside * (way if sits else behind)))


static func _turn(from: Vector3, to: Vector3) -> Quaternion:
	return Quaternion(from, to.normalized()) if to.length() > 0.05 else Quaternion.IDENTITY
