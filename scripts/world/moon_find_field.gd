class_name MoonFindField
extends DriftField
## The day's small finds on the moons. OwnMoonHub.DustDents fits them to the farm's own rock and puts a shelf by the flag.
## On Phobos they are parcels in shiny foil, each on a ribbon that keeps it from floating away. On Deimos they are dust
## bunnies, balls of fluff that bounce off when one looks under them. A trip here is short, so all of them are close to
## the trail that one walks anyway. Everything else is DriftField's.

const Look: GDScript = preload("res://scripts/world/moon_find_models.gd")
const FIELD: float = 24.0
## They lie this far from the middle of the trail [PLACEHOLDER]: beside it, and never on it.
const TRAIL_NEAR_M: float = 1.3
const TRAIL_FAR_M: float = 5.0
## Where the racks stand, by moon [PLACEHOLDER].
const RACKS: Dictionary[String, Vector3] = {
	Shuttle.PHOBOS: Vector3(1.5, 0, 2.0),
	Shuttle.DEIMOS: Vector3(1.0, 0, 2.0),
}
## No find this close to the long jump's lane on Deimos (DeimosJump) [PLACEHOLDER].
const LANE_M: float = 4.3
## No find this close to where someone may stand for a talk (FarTalks): one who talks to them from a step and a half
## away has no find in reach, so the key is theirs [PLACEHOLDER].
const VISITOR_M: float = 3.9
## No find lies farther back than this, where the stations' walls are [PLACEHOLDER].
const BACK_M: float = -8.6
## Ground where no find lies, as (x, z, how wide), by moon [PLACEHOLDER]. Everything with a key of its own keeps it, and
## nothing tall hides a find from the camera: test_moon_finds.gd measures both.
const TAKEN: Dictionary[String, Array] = {
	Shuttle.PHOBOS: [
		Vector3(-14.0, 1.0, 6.9), # the shuttle and its wings
		Vector3(-6.0, 3.0, 3.2), # the console
		Vector3(-3.0, -8.6, 3.2), # the board
		Vector3(5.0, -4.5, 3.4), # the desk
		Vector3(9.7, -8.5, 3.2), # the hook
		Vector3(14.0, -2.0, 3.6), # the hatch
		Vector3(3.0, 19.0, 5.5), # the slab
		Vector3(2.0, -10.45, 3.2), # the instrument room's door (PhobosHub.LAB_DOOR)
		Vector3(-2.0, 7.0, 2.0), # where one arrives
		Vector3(0.3, 0.8, 2.8), # out of sight behind the rack
		Vector3(7.8, 7.8, 6.6), # the hamster
	],
	Shuttle.DEIMOS: [
		Vector3(-14.0, 1.0, 6.9), # the shuttle and its wings
		Vector3(-6.0, 3.0, 3.2), # the console
		Vector3(-3.0, -8.6, 3.2), # the board
		Vector3(10.0, -8.0, 3.8), # the cache
		Vector3(16.0, -2.3, 3.8), # the pod
		Vector3(15.0, 6.0, 3.6), # the deep hatch
		Vector3(6.0, 8.0, 5.0), # the camp
		Vector3(-8.0, 16.0, 5.8), # the shelf with the stray cases
		Vector3(-2.0, 7.0, 2.0), # where one arrives
		Vector3(-0.2, 0.8, 2.8), # out of sight behind the rack
		Vector3(-2.5, 13.0, 6.6), # the raccoon
	],
}
## The moon's own animal. It always rests on the same spot, and its key reaches this far.
const ANIMALS: Dictionary[String, Vector3] = {Shuttle.PHOBOS: WaterBear.AT, Shuttle.DEIMOS: CrateCrab.AT}
const ANIMAL_M: float = 3.8
## A dust bunny gives a little hop every so often, high and slow, because Deimos pulls so weakly.
const HOP_EVERY_S: float = 5.2
const HOP_S: float = 1.3
const HOP_M: float = 0.42
const NUDGE_S: float = 0.36
const AWAY_S: float = 2.1
## How big a find is under its bunny, against how it is over the walker.
const UNDER: float = 0.55
## How far the parcels lean on their ribbons.
const SWAY: float = 0.1


func _init(in_hub: PhobosHub, of_moon: String, rack_at: Vector3 = RACKS[of_moon]) -> void:
	super(in_hub, of_moon, rack_at)
	_rack.rotation.y = Art.FRONT_TURN


func _foil() -> bool:
	return place == Shuttle.PHOBOS


func _columns() -> int:
	return 3


func _build_rack() -> void:
	Art.piece(_rack, "Frame", Look.parcel_rack if _foil() else Look.bunny_rack)


func _cover(parent: Node3D, index: int) -> Node3D:
	return Look.parcel(parent, index) if _foil() else Look.bunny(parent, index)


func _find(parent: Node3D, kind: String) -> Node3D:
	return Look.find(parent, kind)


func _height() -> float:
	return Look.RIBBON_M if _foil() else 0.45


func _field_m() -> float:
	return FIELD


func _add_lump(index: int) -> void:
	super(index)
	if _foil():
		var lump: Lump = lumps[-1]
		Art.piece(lump.root, "Ribbon", Look.tether)
		Art.piece(lump.root, "Peg", Look.peg)


func is_free() -> bool:
	return super() and not hub._entering_deep and not CoopWalkers.is_riding(GameState.local_player_id)


## Near the trail, and clear of the craters, the rocks and everything one can use. All of it comes from the farm's seed,
## so the host and a guest get the same ground.
func free_ground() -> Callable:
	var full := _standing()
	var from := MoonPlay.lane_point(-MoonPlay.number("jump", "run_up_m"))
	var to := MoonPlay.lane_point(MoonPlay.number("jump", "pit_to_m"))
	return func(at: Vector2) -> bool:
		if place == Shuttle.DEIMOS and at.distance_to(Geometry2D.get_closest_point_to_segment(at, Vector2(from.x, from.z), Vector2(to.x, to.z))) < LANE_M:
			return false
		var away := ZoneTrailsOpen.away_from_trail(hub, at)
		return at.y >= BACK_M and away >= TRAIL_NEAR_M and away <= TRAIL_FAR_M \
				and not full.any(func(ring: Vector3) -> bool: return at.distance_to(Vector2(ring.x, ring.y)) < ring.z)


func _standing() -> Array[Vector3]:
	var full: Array[Vector3] = [Vector3(_rack.position.x, _rack.position.z, RACK_REACH_M + 0.6)]
	for ring: Vector3 in TAKEN[place]:
		full.append(ring)
	full.append(Vector3(ANIMALS[place].x, ANIMALS[place].z, ANIMAL_M))
	for spot: Vector2 in FarTalks.cells(place):
		full.append(Vector3(spot.x, spot.y, VISITOR_M))
	for pit: Vector3 in MoonPlans.craters(place, GameState.world_seed):
		full.append(Vector3(pit.x, pit.y, pit.z + MoonPlans.RIM_REACH_M + 0.5))
	for prop: Dictionary in ZoneScatter.zone_props(place, 0, GameState.world_seed, 0):
		var size := Vector3(ZoneScatter.RECIPES[prop.kind][1]) / ZoneScatter.PARTS
		_keep_off(full, ZoneScatter.transform_of(prop, ZoneScatter.MOON_GRID_SIZE) * AABB(-size * 0.5, size))
	for rock: MeshInstance3D in hub.get_node("RegolithScatter").find_children("*", "MeshInstance3D", true, false):
		_keep_off(full, hub.global_transform.affine_inverse() * rock.global_transform * rock.get_aabb())
	return full


func _keep_off(full: Array[Vector3], box: AABB) -> void:
	if box.end.y > 0.25:
		full.append(Vector3(box.get_center().x, box.get_center().z, Vector2(box.size.x, box.size.z).length() * 0.5 + 0.7))


func _float() -> void:
	var still := GameSettings.reduced_effects()
	for i: int in lumps.size():
		var lump := lumps[i]
		if lump.gone or lump.show_s >= 0.0:
			continue
		lump.root.position = lump.home
		lump.dust.transform = Transform3D.IDENTITY
		lump.find.transform = Transform3D.IDENTITY
		if _foil():
			_sway(lump, i, 0.0 if still else _life)
		else:
			_hop(lump, i, INF if still else fmod(_life + i * 1.7, HOP_EVERY_S))


## A parcel leans this way and that on its ribbon, and turns a little.
func _sway(lump: Lump, i: int, t: float) -> void:
	lump.root.rotation = Vector3(sin(t * 0.7 + i * 1.3), 0, cos(t * 0.53 + i * 2.1)) * SWAY
	lump.body.position = Vector3.UP * Look.RIBBON_M
	lump.body.rotation = Vector3(0, Art.FRONT_TURN + 0.35 * sin(t * 0.4 + i), 0)
	(lump.root.get_node("Ribbon") as Node3D).visible = true
	(lump.root.get_node("Peg") as Node3D).scale = Vector3.ONE


func _hop(lump: Lump, i: int, t: float) -> void:
	var share := clampf(t / HOP_S, 0.0, 1.0)
	var high := 4.0 * share * (1.0 - share)
	# It sits down a little before it goes up and after it comes down.
	var flat := 0.1 * (maxf(0.0, 1.0 - absf(t - HOP_S - 0.12) / 0.12) + maxf(0.0, 1.0 - absf(t - HOP_EVERY_S + 0.15) / 0.15))
	lump.body.position = Vector3.UP * HOP_M * high
	lump.body.rotation = Vector3(0, Art.FRONT_TURN + 0.5 * sin(i * 2.4), 0)
	lump.dust.scale = Vector3(1.0 + flat, 1.0 - flat, 1.0 + flat) * 0.9
	lump.find.position = Vector3.UP * 0.35
	lump.find.scale = Vector3.ONE * UNDER
	lump.shadow.scale = Vector3.ONE * (1.0 - 0.25 * high)


func _show(lump: Lump, delta: float) -> void:
	if not _foil():
		_look_under(lump, delta)
		return
	var root := lump.root
	if lump.show_s == 0.0:
		lump.from = lump.home + Vector3.UP * Look.RIBBON_M
	root.rotation = Vector3.ZERO
	(root.get_node("Ribbon") as Node3D).visible = false
	super(lump, delta)
	(root.get_node("Peg") as Node3D).scale = Vector3.ONE * maxf(1.0 - MoonAnimal.beat(lump.show_s, KEEP_S, DONE_S), 0.01)


func _burst(at: Vector3) -> void:
	if not _foil():
		Art.puff(self, at)
		return
	# In the color of the parcel it came off: the one that is nearest.
	var which := 0
	for i: int in lumps.size():
		if lumps[i].body.global_position.distance_to(at) < 0.1:
			which = i
	Look.scraps(self, at, which)


## One nudge, and the bunny bounces off while the thing under it comes up over the walker.
func _look_under(lump: Lump, delta: float) -> void:
	var was := lump.show_s
	lump.show_s += delta
	var now := lump.show_s
	var calm := GameSettings.reduced_effects()
	if now < NUDGE_S:
		if not calm:
			lump.dust.rotation.z = sin(now * 40.0) * 0.1
		return
	if was < NUDGE_S:
		lump.find.visible = true
		lump.find.position = Vector3.ZERO
		_burst(lump.root.global_position + Vector3.UP * 0.3)
		hub._toast(lump.line)
	_bounce_off(lump, now)
	var up := 1.0 if calm else MoonAnimal.beat(now, NUDGE_S, SHAKE_S + 0.2)
	var over := hub.walker.global_position + Vector3.UP * OVER_M
	lump.body.global_position = lump.from.lerp(over, up) + Vector3.UP * 0.5 * sin(up * PI)
	lump.find.scale = Vector3.ONE * lerpf(UNDER, 1.0, up)
	if up < 1.0:
		lump.body.global_rotation = Vector3(0, Art.FRONT_TURN + TAU * up, 0)
		return
	_hold(lump, now)


## Three long, high leaps away from the walker, each lower than the last, and at the end it is only dust again.
func _bounce_off(lump: Lump, now: float) -> void:
	if not lump.dust.visible:
		return
	if now >= AWAY_S or GameSettings.reduced_effects():
		lump.dust.visible = false
		if now >= AWAY_S:
			Art.puff(self, lump.dust.global_position + Vector3.UP * 0.3)
		return
	var t := (now - NUDGE_S) / (AWAY_S - NUDGE_S)
	var away := lump.home - hub.walker.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else Vector3.FORWARD
	var leap := t * 3.0
	var share := fmod(leap, 1.0)
	var high := [1.5, 1.0, 0.6][mini(int(leap), 2)] as float
	lump.dust.global_basis = Basis(Vector3.UP, atan2(away.x, away.z)) * Basis(Vector3.RIGHT, 0.5 * (share - 0.5)) * Basis.from_scale(Vector3.ONE * 0.9)
	lump.dust.global_position = lump.home + away * 4.2 * t + Vector3.UP * high * 4.0 * share * (1.0 - share)
