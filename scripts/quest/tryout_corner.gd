class_name TryoutCorner
extends RefCounted
## Nettie Larkspur's Try-Out Corner, at the north-east edge of Station Square: her workbench with the
## book of inventions, a crate, and a rack of hooks. Everybody brings her what they have made, and she
## asks them to try it small first. Side quests 1130 and after are hers.

const NETTIE := "nettie"
const BENCH := Vector2(9.9, 27.35)
const NETTIE_AT := Vector2(11.1, 26.4)
const CRATE := Vector2(11.9, 25.7)
const RACK := Vector2(9.6, 26.3)
## Near enough to talk, and how much further off the host still believes a guest is.
const TALK_M: float = 2.2
const LAG_M: float = 0.8
## What is drawn beside her words, for each of her quests.
const PICTURES: Dictionary[String, String] = {
	DeimosEggQuest.ID: "res://scripts/ui/deimos_egg_section.gd",
	PhobosParcelsQuest.ID: "res://scripts/ui/phobos_parcels_section.gd",
	PolarBalloonQuest.ID: "res://scripts/ui/polar_balloon_section.gd",
	BeetleQuest.ID: "res://scripts/ui/beetle_section.gd",
	UmbrellaQuest.ID: "res://scripts/ui/umbrella_section.gd",
	WasherQuest.ID: "res://scripts/ui/washer_section.gd",
	ButtonQuest.ID: "res://scripts/ui/button_section.gd",
	RopeScaleQuest.ID: "res://scripts/ui/rope_section.gd",
	SlideQuest.ID: "res://scripts/ui/slide_section.gd",
	SnailTrailQuest.ID: "res://scripts/ui/trail_section.gd",
	CatchStickQuest.ID: "res://scripts/ui/stick_section.gd",
	PenhallowDoubleNine.ID: "res://scripts/ui/penhallow_double_nine_section.gd",
	PenhallowWindowJam.ID: "res://scripts/ui/penhallow_window_jam_section.gd",
	UpshawStoolMark.ID: "res://scripts/ui/upshaw_stool_mark_section.gd",
	SunshineQuest.ID: "res://scripts/ui/mirror_section.gd",
	TrolleyQuest.ID: "res://scripts/ui/balance_section.gd",
	TeacupsQuest.ID: "res://scripts/ui/teacups_section.gd",
	NightVisitorQuest.ID: "res://scripts/ui/flour_trail_section.gd",
}


## Where `who` stands out on the farm, or INF for anybody indoors, riding, camping or on the way.
static func standing(farm: Node, who: String) -> Vector2:
	var walkers: Node = farm._walkers()
	if who in farm._in_transit or farm.is_camping(who) or farm.place_of(who) != ZonePresence.FARM \
			or walkers.is_in_area(who) or walkers.is_riding(who):
		return Vector2.INF
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	return foot if foot.is_finite() else Vector2.INF


static func is_at(farm: Node, who: String) -> bool:
	return standing(farm, who).distance_to(NETTIE_AT) <= TALK_M + LAG_M


## The quest Nettie has a page for now, or "".
static func page_for(farm: Node) -> String:
	if BeetleQuest.offered(farm):
		return BeetleQuest.ID
	if UmbrellaQuest.offered(farm):
		return UmbrellaQuest.ID
	if WasherQuest.offered(farm) and WasherQuest.row_of(farm).stage == "":
		return WasherQuest.ID
	if ButtonQuest.offered(farm):
		return ButtonQuest.ID
	return ""


static func card(quest: String) -> Callable:
	match quest:
		UmbrellaQuest.ID:
			return UmbrellaQuest.card
		WasherQuest.ID:
			return WasherQuest.card
		ButtonQuest.ID:
			return ButtonQuest.card
	return BeetleQuest.card


## What she says when there is nothing to do with her.
static func small_talk(farm: Node) -> String:
	if WasherQuest.offered(farm):
		return WasherQuest.line("wait_talk")
	return NpcMoods.daily_line(farm.world_seed, GameClock.get_day_index(), NETTIE, "corner",
		DataManager.get_value(&"side_quests", "nettie_talk"))
