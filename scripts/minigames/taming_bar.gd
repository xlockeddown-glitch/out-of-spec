class_name TamingBar
extends RefCounted

const SECONDS: Dictionary = {"hen": 12.0, "rabbit": 12.0, "goat": 12.0, "cobalt_sentinel": 14.0,
	"play": 5.0, "rare": 7.0, "pat": 0.0}
const SURPRISES: Array[String] = [
	"Your boot gets a pat back.", "A pebble for you. Just looking, please.",
	"Someone found the squeak in your sleeve.", "You get to keep the fur.",
	"A sneeze! A pause. A much smaller sneeze.", "Your shadow gets a sniff too.",
	"One lap around your feet. You win by standing still.", "Your glove makes a good pillow.",
]


static func rare(world: int, day: int, who: String, species: String) -> bool:
	return hash([world, day, who, species]) % 20 == 0


static func duration_ms(style: String, mode: int) -> int:
	return 0 if mode == MinigameSettings.Mode.OFF else roundi(SECONDS[style] * 1000 / MinigameSettings.speed_factor(mode))


static func here(farm: Node, who: String, play: Dictionary) -> bool:
	if farm.place_of(who) != play.place or farm._walkers().is_riding(who) or not farm.pet_home_allowed(who):
		return false
	if play.activity == "tame":
		return farm.tame_problem(play.species, who, true) == ""
	var at: Variant = farm.standing_at(who)
	return farm.active_pet(who) == play.species and (play.place == ZonePresence.DOME or (
		at is Vector3 and Vector2(at.x, at.z).distance_to(play.at) <= WildAnimals.INTERACT_REACH_M))


static func expired(play: Dictionary) -> bool:
	return Time.get_ticks_msec() - play.started > (12000 if not play.begun else duration_ms(play.style, play.mode) + 3500)
