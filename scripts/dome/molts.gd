class_name Molts
extends RefCounted
## When a tarantula sheds her skin, as real ones do it. Silk has nothing to do with it: that comes from
## her spinnerets on any day (GameState's webbing loop).
##   - Before: she goes off her food, sits still, and her colors dull.
##   - The molt: she lays a mat of silk, turns on her back and pulls out of the old skin. On her back
##     she is molting, not dying.
##   - After: she is pale and soft, and is left alone and unfed until she has hardened.
## Sources, read 2026-12-22: The Tarantula Collective, "Signs Your Tarantula Is About to Molt" (off her
## food, slow, dull; a heavy web mat; on her back or side, half an hour to several hours; no food until
## the fangs are black again; grown ones molt about once a year); giantspiders.com, "Moulting" (the mat is
## one of the last signs; a dying one sits upright with her legs curled under); British Tarantula Society,
## "Keeping Tarantulas: The Basics" (never turn over or disturb one on her back).
## The game's days are those, sped up: each species' own `molt_days` from one molt to the next.
##
## GameState.last_molts holds one number for each spider, the time of her last molt in elapsed days. The
## stage is worked out from it and the clock, on a guest too, and is never saved. One that is paired,
## guards a sac or rests after it doesn't molt: her time stands still (Pairing.is_busy).
## Pure functions: `farm` is a GameState, and only the host's changes.

enum Stage { BRIGHT, PRE_MOLT, MOLTING, SOFT }

## From one molt to the next where the species table has none. [PLACEHOLDER]
const UNSET_DAYS: float = 10.0
## The share of that time in which she shows it coming. [PLACEHOLDER]
const PRE_MOLT_SHARE: float = 0.2
## How long she lies on her back: 2 game hours. [PLACEHOLDER]
const MOLTING_DAYS: float = 2.0 / 24.0
## How long she stays soft. [PLACEHOLDER]
const SOFT_DAYS: float = 1.0
## How far along a spider is that nobody has seen molt yet, new or from an old save. Spread out, so that
## they don't all lie down at once. Never so early that she would still have an old skin beside her. [PLACEHOLDER]
const FIRST_SHARE := Vector2(0.25, 0.7)
## Steps of this share spread any number of spiders evenly.
const GOLDEN: float = 0.618034
## Counted for the host in GameState.action_counts once Lin has said that it is only a molt.
const TOLD_COUNT: String = "lin_first_molt"
const EPS: float = 0.000001
## A last molt later than the clock is no molt at all (a clock that was set back), but for this much: a
## guest's clock can be a little behind the host's word.
const AHEAD_DAYS: float = 0.1

## What a tank's status line says while nobody may take silk. [PLACEHOLDER]
const STATUS: Dictionary[Stage, String] = {
	Stage.MOLTING: "MOLTING: leave her be",
	Stage.SOFT: "SOFT AFTER A MOLT: leave her be",
}
## What a look at her says. [PLACEHOLDER]
const LOOKS: Dictionary[Stage, String] = {
	Stage.PRE_MOLT: "She's dull and still, and off her food. She'll molt soon.",
	Stage.MOLTING: "She's on her back because she's molting. She's fine. Leave her be.",
	Stage.SOFT: "She's pale and soft in her new skin. Leave her be until it hardens.",
}


# --- Asked by others -----------------------------------------------------------

## Where a spider of the farm's is in her molt now.
static func stage(farm: Node, species_id: String) -> Stage:
	return stage_at(age(farm, species_id), length(species_id))


## True while no silk is taken from her tank: she is on her back, or still soft.
static func leave_her_be(farm: Node, species_id: String) -> bool:
	return stage(farm, species_id) in [Stage.MOLTING, Stage.SOFT]


## May she be fed? She refuses before a molt, and can't bite until she has hardened.
static func may_eat(farm: Node, species_id: String) -> bool:
	return stage(farm, species_id) == Stage.BRIGHT


## Her old skin lies in the tank until the first morning on which she is hard again.
static func skin_shows(farm: Node, species_id: String) -> bool:
	return _known(farm, species_id) and GameClock.elapsed_days < _skin_gone_at(_molted_at(farm, species_id))


## Why she can't be paired now, or "". A molt would shed what he leaves with her, so keepers wait until
## she has molted and hardened.
static func pairing_problem(farm: Node, species_id: String) -> String:
	var over: float = 0.0
	var why: String = ""
	if skin_shows(farm, species_id):
		over = _skin_gone_at(_molted_at(farm, species_id))
		why = "has just molted. Let her harden first"
	elif not may_eat(farm, species_id):
		over = _skin_gone_at(GameClock.elapsed_days - age(farm, species_id) + length(species_id))
		why = "is molting. Let her harden first" if stage(farm, species_id) == Stage.MOLTING \
			else "is about to molt, and would shed what he leaves with her. Let her molt and harden first"
	if why == "":
		return ""
	return "The %s %s: %s." % [Substrates.species_name(species_id), why,
		Shuttle.days_text(SP811.number(ceilf((over - GameClock.elapsed_days) * 10.0 - EPS) / 10.0, 1))]


# --- The rule --------------------------------------------------------------------

## Days from one molt of hers to the next.
static func length(species_id: String) -> float:
	var days: Variant = DataManager.get_record(GameState.SPECIES_TABLE, StringName(species_id)).get("molt_days")
	return maxf(float(days), 2.0 * SOFT_DAYS) if days is float or days is int else UNSET_DAYS


static func stage_at(days: float, whole: float) -> Stage:
	if days < SOFT_DAYS - EPS:
		return Stage.SOFT
	if days >= whole - MOLTING_DAYS - EPS:
		return Stage.MOLTING
	return Stage.PRE_MOLT if days >= whole * (1.0 - PRE_MOLT_SHARE) - EPS else Stage.BRIGHT


## Days since her last molt. A guest's clock can pass the next one a little before the host says so.
static func age(farm: Node, species_id: String) -> float:
	if not _known(farm, species_id):
		return first_age(farm, species_id)
	return maxf(0.0, GameClock.elapsed_days - _molted_at(farm, species_id))


static func _known(farm: Node, species_id: String) -> bool:
	return farm.last_molts.has(species_id) and farm.last_molts[species_id] <= GameClock.elapsed_days + AHEAD_DAYS


## How long ago a spider nobody has seen molt did so.
static func first_age(farm: Node, species_id: String) -> float:
	var place: int = TankRoom.HABITS.keys().find(species_id)
	var spread: float = fposmod(posmod(farm.world_seed, 1000) / 1000.0 + place * GOLDEN, 1.0)
	return length(species_id) * lerpf(FIRST_SHARE.x, FIRST_SHARE.y, spread)


## When she last molted, counting one that the host hasn't written down yet.
static func _molted_at(farm: Node, species_id: String) -> float:
	var at: float = farm.last_molts[species_id]
	var whole: float = length(species_id)
	return at + whole * maxf(0.0, floorf((GameClock.elapsed_days - at) / whole + EPS))


static func _skin_gone_at(molted_at: float) -> float:
	return floorf(molted_at + SOFT_DAYS + EPS) + 1.0


# --- The host's clock ----------------------------------------------------------

## Host: gives every spider without one a last molt, and mends one that lies in the future.
static func settle(farm: Node, ids: Array[String] = Pairing.mothers(farm)) -> void:
	for id: String in ids:
		if not _known(farm, id):
			farm.last_molts[id] = GameClock.elapsed_days - first_age(farm, id)
			farm.molts_changed.emit()


## Host: the last `days` went by. Call it before Pairing.tick, which forgets who was resting.
static func tick(farm: Node, days: float) -> void:
	var now: float = GameClock.elapsed_days
	var ids: Array[String] = Pairing.mothers(farm)
	for id: String in ids:
		if farm.last_molts.has(id):
			var held: float = days if Pairing.in_tank(farm, id) \
				else clampf(float(farm.pairing_state["rest"].get(id, 0.0)) - (now - days), 0.0, days)
			# She is only paired once her old skin is gone. Held any younger than this, she would have it back
			# for a part of every day.
			if held > 0.0:
				farm.last_molts[id] = minf(farm.last_molts[id] + held, now - SOFT_DAYS - 1.0)
			var at: float = _molted_at(farm, id)
			if at != farm.last_molts[id]:
				farm.last_molts[id] = at
				farm.molts_changed.emit()
	settle(farm, ids)
	_say_first(farm, ids)


## The first time anyone is in the dome with one on her back, Lin says what it is.
static func _say_first(farm: Node, ids: Array[String]) -> void:
	if farm.action_count(TOLD_COUNT, farm.local_player_id) > 0 \
			or not farm.player_places.keys().any(func(who: Variant) -> bool: return farm.place_of(str(who)) == ZonePresence.DOME):
		return
	for id: String in ids:
		if stage(farm, id) == Stage.MOLTING:
			farm._count_quest_action(farm.local_player_id, TOLD_COUNT)
			farm.post_phone("LIN: " + Pairing.line("lin/first_molt"))
			return


# --- Saves ------------------------------------------------------------------------

## Why a save's last_molts can't load, or "". One for a species the farm doesn't keep does no harm.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'last_molts' is not a table."
	for id: Variant in raw:
		if not id is String or DataManager.get_record(GameState.SPECIES_TABLE, StringName(id)).is_empty() or not raw[id] is float or not is_finite(raw[id]):
			return "'last_molts' has a bad entry."
	return ""
