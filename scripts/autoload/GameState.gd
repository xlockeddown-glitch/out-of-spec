extends Node
## Live simulation state that must survive scene swaps. Autoloaded as `GameState`.
##
## Scenes read from and write to this; they never own sensor/molt/inventory
## state themselves. Ticks on GameClock, so the dome keeps simulating while
## you're on the farm and vice versa.

signal molt_changed(progress: float, stage: int)
signal silk_changed(spools: int)
## A tarantula was caught, or one in a tank of its own molted or gave its spool.
signal enclosures_changed
## The pairing tank started, moved on, ended or sold its slings, or a parent is rested (Pairing).
signal pairing_changed
## A tarantula has molted, or got her first `last_molts` entry.
signal molts_changed
signal spider_care_changed
signal substrates_changed
## The Cobalt Sentinel came out in the tunnels, or is gone.
signal sentinel_changed
signal vent_spider_changed  # the vent spider hides for today, or her resin wraps the pack
signal strays_changed  # a Phobos service-tunnel stray was caught today
signal belt_finds_changed
signal moon_finds_changed
signal star_pictures_changed
signal echo_changed
signal slab_changed
signal stray_cases_changed
signal false_weights_changed
signal suits_changed
signal forage_changed
signal bottles_changed
signal skipping_changed
signal crockery_changed
signal nails_changed
signal meetings_changed
signal belt_spider_changed
signal maybe_changed  # The Maybe, including the bench end (slice 376)
signal hygro_changed  # What the Hygrometer Said: Greenhouse Four
signal survey_changed  # Orin's five survey pins (slice 406)
signal breakfast_changed  # the Quills' galley clock (slice 472)
signal second_changed  # the Quills' ship and its clock (slice 408)
signal claim_changed  # The Marmalade Patch, Roz's claim (slice 381)
signal well_changed  # The Marmalade Patch drill rig (slice 384)
signal river_changed  # The river pump on the west bank (slice 389)
signal downstream_changed  # Rick's river quests (slice 391)
signal pucker_changed  # Pucker Lake (slice 481)
signal burrow_invited  # Live only, never a consequence of reading a book.
signal burrow_end_changed  # Burrow End: the keeper's book and Taddy's letter (slice 507)
signal elevator_changed  # The Slowest Elevator (slice 530)
signal umbra_changed  # Slice 560: The Umbra Society
signal side_changed
signal short_changed  # Short Measure (slice 407)
signal old_std_changed  # R-1 Reads Light: the colony's old standards
signal line_changed  # A line of your own: the cards, the plan and the Standard-Bearer
signal chet_changed  # Give or Take, part 1: Chet on the radio
signal hut_changed  # Give or Take, part 2: the shifts in his hut
signal recal_changed  # The Long Recal: offered, taken on, sent up, booked, judged or called off
signal marmalade_changed  # Repeat barrels (slice 394)
signal door_changed  # The dome door test (slice 405)
signal transfer_changed  # Form T-4: Odalys's transfer request and the night bench
signal credential_changed  # Form C-1: Sora-7's credential
signal coffee_book_changed  # The Ice Point's orders book (slice 425)
signal groundfall_changed  # The laundry pod (slice 416)
signal dials_changed
signal socks_changed
signal sticks_changed  # B Shift (slice 420)
signal certainty_changed  # Certainty Plus, the stickers (story acts, slice 11)
signal quiet_changed  # The Quiet House (slice 422)
signal barrel_changed  # First Barrel (slice 385)
signal larder_changed  # the Larder state (crate, calibrations) changed (slice 62)
signal prestige_changed  # the prestige water cell was taken
signal belt_weigh_changed  # the outpost's inertial-balance weighing was logged today
signal floaters_changed
signal debris_judged_changed
signal phobos_finds_changed  # a Phobos station find was taken today, on deck 1 or 2
signal cooking_changed  # recipes_known or dishes_held changed (slice 330)
signal hydro_changed  # hydro_trays changed (slice 328B)
signal fish_market_changed  # fish_market changed: a catch was sold
signal fish_paid_changed  # fish_paid changed: the Deep water notebook tab can appear (slice 712)
signal trade_changed  # trade_day or trade_log changed (slice 328B)
signal prospecting_changed  # prospect_log changed (slice 328B)
## Slice 331 hook: a dish chosen to show off at home (display_dish). Nothing places it yet.
signal dish_displayed(dish_id: String)
signal deimos_cache_changed  # the Deimos smuggler cache was opened today
signal test_pod_changed  # the Ice Caves test pod was opened today (feat/test-pod)
signal deimos_crates_changed  # a Deimos depth-1 crate was opened today
signal rover_lights_changed
## A beacon was set down in the Lava Tubes.
signal beacons_changed
## A find was taken below the Lava Tubes.
signal finds_changed
signal lava_changed  # the Lava Tubes' loose basalt was cleared or knocked steering
signal pump_changed  # the farm's pump was bought, or a pool was pumped dry
signal olympus_changed  # the Olympus Mons markers changed (someone left a marker)
signal dose_changed  # the Outer Moons' dose states changed (a fold, a shelter reset)
signal ice_changed  # the Ice Caves' cold stamps changed (someone came in, left, or bought a heater)
signal mine_changed  # the Colony Mine's gate opened, shoring props were bought, or a room was shored
signal camps_changed  # a camp was opened for the farm, or its supplies were bought or used
## A lift was repaired, or the deepest depth reached in a zone grew.
signal lifts_changed
signal lab_sitter_changed
signal pets_changed
signal show_tarantulas_changed
## The farm was given the shuttle license.
signal shuttle_license_changed
signal shuttle_trips_changed
signal relay_changed(slotted: bool)
signal calibration_recorded(record: Dictionary)
signal phone_message(text: String)
signal credits_changed(credits: int)
signal audit_completed(report: Dictionary)
signal drop_pod_changed(present: bool)
signal ore_changed(ore: int)
## A load replaced the farm. Rovers move to where it parked them.
signal gnats_changed
signal kites_changed
signal farm_loaded
signal fissures_changed
signal upgrades_changed
## The rover's wheel nuts came due, or Bram re-torqued them. A guest also hears
## it as the meters driven change.
signal wheels_changed
## A standard left on, or came back from, the OIRM drop pod (milestone 2).
signal oirm_changed
signal credibility_changed(points: int)
## Drift Exposure was worked out again (each morning and after a calibration, slice 399).
signal drift_exposure_changed
## A crop was planted, grew, or was harvested (income milestone).
signal crops_changed
## Wild animal trust, feed bin, dawn gifts, or a pending find changed.
signal animals_changed
## A soil cell was tilled.
signal soil_tilled(cell: Vector3i)
## Ground was dug or filled.
signal terrain_changed
signal world_seed_changed
## Ground water rose in a pit (or a pit stopped holding it).
signal pit_seep_changed
## A reference block was dug up.
signal blocks_changed
## The ore pockets dug up changed.
signal pockets_changed
## The stone stock or a piece built from it changed.
signal stone_changed
## A farm structure was placed, moved, repaired, upgraded or taken down.
signal structures_changed
## The farm gave something to the station (StationGifts), or its name on the plates changed.
signal station_gifts_changed
## Slice 331: the house tier, placed decor or shared decor stock changed.
signal house_changed
signal walk_areas_changed(area_id: String)  # an on-foot area's saved state changed (host: written; guest: shown)
## A boulder was hit or broken.
signal boulders_changed
## The rover went into the tunnels or came out.
signal rover_place_changed
## A player's farm rover was added or replaced (rover_owners).
signal rovers_changed
## A farm rover's autopilot route changed or cleared (rover_routes).
signal routes_changed
## A rover's battery reading changed by a display step, or all were recharged (rover_battery).
signal battery_changed
## A tank changed display step, band or empty state.
signal fuel_changed
## The farm storage tank, bulk order, book stock or proving run changed (slice 375).
signal farm_fuel_changed
## The job board or the accepted jobs changed (paid calibration jobs).
signal jobs_changed
## The lab grew, a build started or finished, or an area changed.
signal lab_changed
## A robot was ordered, assembled or released.
signal robots_changed
## A skill gained XP. `player_id` is "" for a farm skill.
signal skill_xp_changed(player_id: String, skill_id: String)
## A skill reached a new level. `player_id` is "" for a farm skill.
signal skill_leveled(player_id: String, skill_id: String, level: int)
## The lab's XP changed (lab_xp).
signal lab_xp_changed
## A character mood or a player's bond changed, or a new day began.
signal npc_moods_changed
## A quest was offered, moved on or finished (quest_state, quest_points).
signal quests_changed
## A player was given an XP certificate or spent one (xp_certificates).
signal xp_certificates_changed
## A one-use reward was given or spent (one_use_held).
signal one_use_changed
## A player's character name or loadout changed (player_loadouts).
signal loadouts_changed
## The earn-the-tractor job moved on (tractor_job).
signal tractor_job_changed

## How far a tank's silk is: webbing, nearly there, ready. The saved names (molt_progress and so on) are
## from when silk came out of a molt. A spider's true molt is in Molts.
enum MoltStage { ACTIVE, PRE_MOLT, MOLTED }

const STEERING_ID: String = "rover_steering_encoder"
## What a check against a block is counted under in action_counts, before the
## instrument's id ("check_with_block:rover_steering_encoder"). Kept in saves.
const BLOCK_CHECK_COUNT: String = "check_with_block:"
## What a read of the soil probe is counted under in action_counts (read_probe).
## Kept in saves.
const READ_PROBE_COUNT: String = "read_probe"
## What an FM-3 rover battery check is counted under in action_counts (battery_check).
## Kept in saves.
const BATTERY_CHECK_COUNT: String = "battery_check"
## Slice 374: the shared tractor fuel gauge and its dipstick standard.
const FUEL_GAUGE_ID: String = "rover_fuel_gauge"
const DISH_ID: String = "relay_dish_azimuth"
const DIPSTICK_ID: String = "fuel_dipstick"
## A dip of the tank is counted under this in action_counts. Kept in saves.
const FUEL_DIP_COUNT: String = "fuel_dip"
## A dip takes this long on the game clock [PLACEHOLDER].
const FUEL_DIP_MINUTES: float = 5.0
## The bench, the field pad and robots never calibrate the fuel gauge: only a dip does.
const FUEL_GAUGE_BENCH_REFUSAL: String = "The fuel gauge is calibrated beside the tractor, after a dip."
## Slice 375: farm storage tank, pump meter and prover can.
const PUMP_METER_ID: String = FarmFuel.METER_ID
const PROVER_ID: String = FarmFuel.PROVER_ID
const PUMP_METER_BENCH_REFUSAL: String = "The pump meter is calibrated at the pump, after a proving run."
const TANK_SPOT: Vector3 = FarmFuel.TANK_SPOT
const PUMP_SPOT: Vector3 = FarmFuel.PUMP_SPOT
const FM3_ID: String = "field_meter_dc"
## A soil probe read below ground is counted under these (+ "<zone>:<depth>") in
## action_counts: any read at that depth, and one at its repaired lift.
const PROBE_DEPTH_PREFIX: String = "probe_depth:"
const PROBE_LIFT_PREFIX: String = "probe_lift:"
## The phone line of a new farm's first morning, pointing at the farm notice board.
const FARM_BOARD_LINE: String = "Notices are up on the farm board."
## Slice 336: earn the tractor. Steps of the first job, in order.
const TRACTOR_JOB_WALK: int = 0
const TRACTOR_JOB_RUN: int = 1
const TRACTOR_JOB_PICK_UP: int = 2
const TRACTOR_JOB_INVENTORY: int = 3
const TRACTOR_JOB_FIT: int = 4
const TRACTOR_JOB_BOARD: int = 5
const TRACTOR_JOB_DONE: int = 6
## The spare part, in walk_collectibles like other on-foot finds.
const TRACTOR_PART_ID: String = "drive_coupling"
const TRACTOR_PART_NAME: String = "drive coupling"
## The errand place, about 20 m from the tractor (ErrandPath finds the way on foot).
const TRACTOR_ERRAND_SITE: String = "field_cal_pad"
const TRACTOR_ERRAND_NAME: String = "the field cal pad"
const TRACTOR_LOCK_TEXT: String = "The tractor won't start - it needs a part"
const TRACTOR_GUEST_TEXT: String = "The host is still earning the tractor"
const TRACTOR_JOB_LINE: String = "The tractor needs a drive coupling. One is at the field cal pad."
const TRACTOR_FITTED_LINE: String = "Drive coupling fitted. The tractor starts."
## The controls line's first words (tractor_controls_line() adds this player's keys) [PLACEHOLDER],
## and the whole line as farms before slice 443 have it in their phone log.
const TRACTOR_CONTROLS_START: String = "The tractor is yours. Drive with "
const TRACTOR_OLD_CONTROLS_LINE: String = "Tractor controls: W drive, S reverse, A and D steer, F get out. I is the tool roll."
## How far the first walk must go before the hint names the run key (m).
const TRACTOR_WALK_M: float = 5.0
## This near the errand place, the part, or the tractor counts as there (m).
const TRACTOR_REACH_M: float = 6.0
## What a built stack of gauge blocks is counted under in action_counts
## (build_block_stack). Kept in saves.
const BLOCK_STACK_COUNT: String = "build_block_stack"
const HYGROMETER_ID: String = "hygrometer"
const TIRE_ID: String = "rover_tire_pressure"
const THERMOMETER_ID: String = "terrarium_thermometer"
const SPECIES_TABLE: StringName = &"tarantula_species"
const ITEMS_TABLE: StringName = &"items"
const RECIPE_CARD_PREFIX: String = "recipe_card_"
const ECONOMY_TABLE: StringName = &"economy"
const DRIFT_TABLE: StringName = &"sensor_drift_config"
const DISPATCH_TABLE: StringName = &"dialogue_dispatches"
const CROPS_TABLE: StringName = &"crops"
const SKILLS_TABLE: StringName = &"skills"
## What a save's skills are counted on (docs/design/quests_levels_story.md).
## 2 is the 99-level geometric curve (section 2). 3 is that curve with the lab
## level (section 3): Instrumentation is gone and the lab has its XP. 4 is that
## with every skill a player's own (section 9, step 4): Robotics and Husbandry
## are no longer the farm's, and crop XP is Agronomy's.
const SKILL_CURVE: int = 4
## The curves a save may say. An earlier one is brought up to SKILL_CURVE as it
## loads, one stage after another.
const KNOWN_CURVES: Array[int] = [2, 3, 4]
## The skill crop work feeds, and the one it fed before there was Agronomy.
const CROP_SKILL: String = "agronomy"
const OLD_CROP_SKILL: String = "field_ops"
## The farm skill that became the lab level.
const OLD_LAB_SKILL: String = "instrumentation"
## The most XP a converted skill holds: CoopProfile.MOST_XP.
const MOST_SKILL_XP: int = 1000000000
const SOIL_PROBE_ID: String = "soil_probe"
const HANGING_SCALE_ID: String = "field_hanging_scale"
## The standards of the three instruments that wait for a quest (see standard_awaits_service).
const MASS_SET_ID: String = "reference_mass_set"
const DOSE_SOURCE_ID: String = "dose_reference_source"
const WILDLIFE_SURVEY_QUEST: String = "colony_wildlife_survey"
## Slice 53 (belt calibration twist): the inertial balance weighs without weight, timed against
## the relay timebase; the belt quest that offers it.
const INERTIAL_BALANCE_ID: String = "inertial_balance"
const TIMEBASE_ID: String = "relay_timebase"
const BELT_WEIGH_QUEST: String = "belt_balance_job"
## Slice 59 (moon deep and the dose job): the dose badge (a pack instrument with its own drift), the
## two repeatable moon quests, and the XP sources their counters read.
const DOSE_BADGE_ID: String = "dose_badge"
const DOSE_QUEST: String = "count_the_dose"
const CORE_QUEST: String = "core_for_the_lab"
## What a field scale is built for (m/s^2: its reading is true_kg * g_here / this), and the
## belt's pull [PLACEHOLDER: a few millimetres per second squared].
const SCALE_REF_G_MPS2: float = 9.8
const BELT_G_MPS2: float = 0.002
## Who did a calibration when it wasn't a player: the manager's grace cal.
## Player ids must never be this or LEGACY_LOCAL_PERFORMER.
const MANAGER_ID: String = "Manager"
## Issuer on a certificate from the colony's own bench.
const IN_HOUSE: String = "in-house"
## What calibration records said before players had ids.
const LEGACY_LOCAL_PERFORMER: String = "You"
## Set-point step for [ and ], as a volumetric fraction (1 %).
const SETPOINT_STEP: float = 0.01
## Moisture exactly on a band edge counts as in band despite float rounding.
const BAND_EPSILON: float = 1e-9
## A morning counts as growth day k once k - 0.5 days have passed since planting.
const GROWTH_DAY_MIN: float = 0.5
const PHONE_LOG_MAX: int = 40

# --- Playtest tuning (Week 2 board: keep the loop under two minutes) ---------
## Game days for one spool of webbing while the terrarium sensors stay within MPE:
## 40 game minutes, which is 20 s at the default 720 s per day.
const PLAYTEST_MOLT_DAYS: float = 40.0 / 1440.0
## The spool is nearly ready from this progress.
const PRE_MOLT_AT: float = 0.8
## Tarantulas that can be caught. Each has a tank waiting in the dome.
const CATCHABLE: Array[StringName] = [&"cobalt_sentinel", &"banded_regolith_runner", &"brass_glint_reticle", &"low_g_titan_carapace", &"rime_carapace_spinner", &"tin_can_drifter", &"frostline_ember_knee", &"terracotta_knee", &"orbital_silk_spinner", &"crystal_weaver", &"basalt_thermal_vent"]
const TERRACOTTA_KNEE: String = "terracotta_knee"
const ORIN_ORIGIN: String = "orin_plateau"
const ORIN_LINE: String = "Found by Old Orin on the plateau"
const TERRACOTTA_COLLECT_COUNT: String = "collect_terracotta_filaments"
const TERRACOTTA_WRAP_COUNT: String = "wrap_steering_filaments"
## The Banded Regolith Runner: station stock that got loose in Phobos's warm service
## tunnels, caught there (catch_stray). Its tank record stays the three-field molt
## record every tank has (_is_tank), so the marker that it is station stock is kept
## beside it, in enclosure_origins.
const RUNNER: StringName = &"banded_regolith_runner"
const STATION_ORIGIN: String = "phobos_station"
## Deimos smuggler-cache stock: warm-crate species from data/tarantula_species.json
## (found_in == "deimos"), opened with Kestrel's proof (open_cache), picked in listed order.
const DEIMOS_CACHE_SPECIES: Array[StringName] = [&"low_g_titan_carapace", &"brass_glint_reticle"]
const CACHE_ORIGIN: String = "deimos_cache"
const CACHE_LINE: String = "Smuggled stock, found in a warm crate on Deimos"
const CACHE_QUEST: String = "a_quiet_crate"
const CACHE_COUNT: String = "open_cache"
const DEIMOS_CACHE_LOCKED_LINE: String = "Locked. Kestrel would know who has the proof."
const DEIMOS_CACHE_FALLBACK_CREDITS: int = 30
const DEIMOS_CACHE_EMPTY_LINE: String = "Empty but for straw and a forged manifest."
const DEIMOS_CACHE_WRONG_LABEL_MOD: int = 3
const DEIMOS_CACHE_LABEL_TAG: int = 701
## The terraform test pod under the polar ice (Ice Caves hub): the last moon-tarantula hook.
## Opens once a day for the farm and gives the Rime Carapace Spinner through catch_species when
## the farm does not hold it; else a one-time credit fallback, then an empty line. All [PLACEHOLDER].
## The belt's sealed can (slice 54): one Tin-Can Drifter, a belt morph of curlyhair, a day for the farm.
const BELT_MORPH: StringName = &"tin_can_drifter"
const BELT_ORIGIN: String = "belt_can"
## The prestige finds (slice 60), at the Outer Moons' lowest depth (MoonDepth.MAX_DEPTH): a Frostline
## Ember-Knee, a cosmetic morph of mexican_redknee (no stat edge), and a water triple-point cell for the
## lab shelf. `enclosures` is keyed by species id, so the farm cannot hold the morph twice.
const PRESTIGE_MORPH: StringName = &"frostline_ember_knee"
const PRESTIGE_ORIGIN: String = "prestige_find"
const PRESTIGE_LINE: String = "Found at the bottom of the moon's ice"
const BELT_LINE: String = "Bred in a sealed can at the belt outpost"
const TEST_POD_SPECIES: StringName = &"rime_carapace_spinner"
## Kestrel's slings (docs/canon.md): the species in data/economy.json kestrel_spiders.
const KESTREL_ORIGIN: String = "kestrel"
const KESTREL_LINE: String = "Bought from Kestrel, no papers" # [PLACEHOLDER]
const TEST_POD_ORIGIN: String = "test_pod"
const TEST_POD_LINE: String = "A heated terraform test pod under the polar ice"
const TEST_POD_FALLBACK_CREDITS: int = 30
const TEST_POD_EMPTY_LINE: String = "Empty but for a warm film of condensation."
## Quest counters that finish The Test Pod (the quest counts test_pod:*): the pod opened, or the
## non-zone way, a purchase from Kestrel.
const TEST_POD_COUNT: String = "test_pod:open"
## Flare nights that began (host's count, no XP) and a player's purchases from Kestrel on one
## (no XP): Kestrel's first_flare_night quest offers on the first and is done by the second.
const FLARE_NIGHT_COUNT: String = "flare_night"
const FLARE_BUY_COUNT: String = "flare_night:buy"
## Phone line on the first flare night only [PLACEHOLDER].
const FIRST_FLARE_LINE: String = "The link drops and the sky goes green."
## The quest that calibrates AUD-1T's own tire gauge (data/quests.json aud1t_gauge).
const AUD1T_GAUGE_QUEST_ID: String = "aud1t_gauge"
const TEST_POD_KESTREL_COUNT: String = "test_pod:kestrel"
## Species caught with a tank record but no dome tank yet: they sit out the molt and the
## lab sitter's round until the tank exists (nothing could show or collect them). None now:
## the last three moved into GuestTanks.
const NO_DOME_TANK: Array[StringName] = []
const STATION_LINE: String = "Station stock, caught in a Phobos service tunnel"
## What a catch is counted under in action_counts (the Strays quest reads it), and the
## prefix of a count of arriving on a moon ("reached_phobos"): both with no XP.
const STRAY_COUNT: String = "catch_stray"
## What a read of the old log on the Phobos hub research desk is counted under (slice 261).
const STATION_LOG_COUNT: String = "read_station_log"
const REACHED_PREFIX: String = "reached_"
const DEPTH_PREFIX: String = "depth_"
const FIND_PREFIX: String = "find:"
## The expedition's counters (action_counts) and quest id (zones step 18): a booking, and
## a trip that ran to its planned end (never one cut short at the console).
const EXPEDITION_BOOKED: String = "expedition_booked"
const EXPEDITION_DONE: String = "expedition_done"
const EXPEDITION_QUEST: String = "deimos_survey"
## What shoring a rockfall and opening a colonist's case in the Colony Mine count under
## in action_counts (Old Props and The Colonist's Set read them, with no XP).
const SHORE_COUNT: String = MineDepth.SHORE_COUNT
const CASE_COUNT: String = MineDepth.CASE_COUNT
const BASALT_CLEAR_COUNT: String = ZoneDepth.BASALT_CLEAR_COUNT
const SENTINEL: StringName = &"cobalt_sentinel"
## Where the wild one sits, off the sump's edge. How near it notices the rover, how
## fast is calm, how close is on top of it, and how far the cup reaches. [PLACEHOLDER]
const SENTINEL_AT := Vector3(-19.0, 0.0, -24.0)
const SENTINEL_SEES_M: float = 8.0
const SENTINEL_CALM_MPS: float = 3.5
const SENTINEL_CROWDED_M: float = 1.8
const SENTINEL_REACH_M: float = 4.0
## Told once when it is first in sight; the numbers are the ones above.
const SENTINEL_HINT: String = "SENTINEL: Lights low, creep, stop short."
## The chance on its first morning, and again for each morning it isn't met. [PLACEHOLDER]
const SENTINEL_CHANCE: float = 0.10
## How far the cup's relative humidity may really be from its ideal. [PLACEHOLDER]
const CUP_TOLERANCE_PCT: float = 5.0
## The dome hygrometer starts out of tolerance ("gold sticker expired at 03:00")
## so the first dome visit has something to calibrate. |error| = MPE * this.
const HYGROMETER_START_ERROR_RATIO: float = 1.12
## Clamp on |error| as a multiple of MPE.
const MAX_ERROR_MPE_MULTIPLE: float = 3.0

## Id of the player on this machine, used wherever something belongs to a
## person. Co-op will assign one per player.
var local_player_id: String = "player_1"

## Every instrument in sensor_drift_config/instruments, units and standards,
## in data order: instrument_id -> DriftingSensor. Built by build_registry().
var sensors: Dictionary = {}
## Shortcuts into `sensors` for the scenes that read these two directly.
var steering: DriftingSensor
var hygrometer: DriftingSensor

var dome_species_id: StringName = &"curlyhair"
var molt_progress: float = 0.0
var molt_stage: MoltStage = MoltStage.ACTIVE
## Not used since silk stopped coming out of a molt (0). Kept, as a saved tank is exactly three fields.
var exuvia_until_day: int = 0
## Species id (String) -> when she last molted, in elapsed days (Molts).
var last_molts: Dictionary = {}
## The caught tarantulas, each in a tank of its own beside the main terrarium.
## Species id (String) -> { molt_progress, molt_stage, exuvia_until_day }.
var enclosures: Dictionary = {}
## Shared loose stock by substrate id, and the bed in each tank ("main" or caught species id).
var substrate_stock: Dictionary = {}
var tank_substrates: Dictionary = {}
## A player's Husbandry XP from beds today, in action_counts: "count" is the day index, not a
## count, and "xp" is what that day has paid. Kept there so a save and reload can't reset it.
const BED_XP_TODAY: String = "today:lay_substrate"
## Where a caught tarantula came from, when it is not the wild: species id -> an origin
## (STATION_ORIGIN). Kept beside `enclosures` because a tank is exactly three fields.
## Saved, shown to guests; a save without it has none.
var enclosure_origins: Dictionary = {}
## The pairing tank, who rests after it and the slings in stock (Pairing.clean). It holds the set
## points and nothing of the true climate.
var pairing_state: Dictionary = Pairing.clean()
## Food and water for the dome's tarantulas (SpiderCare): {} until the host's first look at them.
var spider_care: Dictionary = {}
## The Phobos service-tunnel strays caught today: { "day": int, "ids": Array of the
## stray spot indices (PhobosServiceTunnel) }. Only today's count; another day's
## record is dropped. Host-run, saved, shown to guests.
var strays_caught: Dictionary = {}
## Phobos finds taken today on both station decks: { "day": int, "ids": Array of find ids } (PhobosDepth, PhobosDepth2).
## Pruned to today on save and load; host-run, synced via phobos_finds_changed.
var phobos_finds_taken: Dictionary = {}
## On-foot areas (slice 320): area id -> { "levers": [ids pulled], "looted": [cache ids taken] }. Host-run, saved
## (SAVED_LATER: an old save loads {}). Lever and loot are for good [PLACEHOLDER].
## Slice 324 adds optional keys per area (WalkAreaState): "breakers", "keypads", "pry", "logs", "logs_rewarded".
var walk_areas: Dictionary = {}
## Player id -> owned species and acquisition sources, active species, help toggle and daily activity stamps.
var player_pets: Dictionary = {}
## Kestrel's show tarantulas (SpecialPets): id -> { "by": the buyer's player id, "day" }. Host-run, saved
## (SAVED_LATER: an old save loads {}). Never in `enclosures`: they spin nothing and nobody looks after them.
var show_tarantulas: Dictionary = {}
## Items found in on-foot caches (slice 321): item id -> count. Host-run, saved (SAVED_LATER: an old save loads {}).
var walk_collectibles: Dictionary[String, int] = {}
## Slice 336: the earn-the-tractor step. Host-run, saved (SAVED_LATER: an old save
## loads the declared default DONE, so it keeps its tractor and skips the job).
## Only begin_tractor_job (SaveGame.start_new, the real new game) sets it to TRACTOR_JOB_WALK.
var tractor_job: int = TRACTOR_JOB_DONE
## Session-only job progress (never saved): metres walked in the walk step,
## and where the current on-foot spell started.
var _tractor_walked_m: float = 0.0
var _tractor_start: Vector3 = Vector3.INF
## Host only, never saved (slice 322): player id -> the walk area whose heater they carry.
var walk_heaters: Dictionary = {}

## Kestrel's Long List (Showpieces): showpiece id -> { "by": the buyer's player id, "day", and for the
## farm sign "text" }. Where one stands is in `structures`. Host-run, saved (SAVED_LATER: an old save
## loads {}), sent with structures_changed.
var showpieces: Dictionary = {}

## Gifts to the station (StationGifts): gift id -> { "by": the giver's player id, "day", "farm": the
## name on the plate }. Host-run, saved (SAVED_LATER: an old save loads {}).
var station_gifts: Dictionary = {}

## The farm's own moon (OwnMoon): {} or the jar it is saved up in, then who signed for which rock, its name
## and the day it comes, and who stood on it first. Host-run, saved (SAVED_LATER: an old save loads {}), sent with own_moon_changed.
signal own_moon_changed
var own_moon: Dictionary = {}
## The shared Hullabaloo Run, including a clock tested before the scale.
signal hullabaloo_changed
var hullabaloo_state: Dictionary = HullabalooCase.clean()
var hullabaloo_stage: String:
	get:
		return HullabalooCase.stage(hullabaloo_state)
## Loudest in the System (LoudCase), kept in hullabaloo_state["loud"].
var loud_stage: String:
	get:
		return LoudCase.stage(hullabaloo_state)
var knob_stage: String:
	get:
		return KnobCase.stage(hullabaloo_state)

## The leaflet's voucher for Hullabaloo (Hullabaloo.VOUCHERS): the farm gets one, once, and the
## first party that books flies on it.
signal hullabaloo_voucher_changed
var hullabaloo_voucher: String = Hullabaloo.NONE
## Menders keep their own day, bit mask and lifetime counts. The town keeps the total,
## which outlives the row of a guest this farm forgets.
const Lamps := preload("res://scripts/world/lamp_strings.gd")
signal lamps_changed
var lamp_strings: Dictionary = {}
const Chimes := preload("res://scripts/world/play_it_back.gd")
signal chimes_changed
var chimes: Dictionary = {}

## Returns Mountain and the Prove-It Bench (CurioCase, slice 429). Today's finds dug out of the
## pile ({ "day", "ids" }), the gadgets ({ "untested": [{ id, holder }], "shelf": [ids] }) and the
## Boasts ({ "total", "day", "today" }). No answer and no verdict is kept: both are worked out
## from the seed when asked for. Nothing here is worth a CR.
signal curios_changed
var hullabaloo_finds_taken: Dictionary = {}
var curios: Dictionary = {}
var boasts: Dictionary = {}

## Decor found in on-foot caches (slice 323): decor id -> how many. Host-run, saved (SAVED_LATER: an old save loads {}).
var decor_found: Dictionary = {}

signal workshop_changed
var parts: Dictionary = {}
var tools: Dictionary = {}
var gear_condition: Dictionary = MechRules.DEFAULT_CONDITION.duplicate()
var upgrades_done: Dictionary = {}
## Slice 380: each rover's own condition, rover id -> 0..100 (TUNNEL_ROVER too). A rover with
## no entry reads the old shared gear_condition["rover"] (MechRules.condition), so an old save
## keeps its wear. Host-run, saved (SAVED_LATER: an old save loads {}), sent with workshop_changed.
var rover_condition: Dictionary = {}
## Slice 380: lifetime repairs of each rover, rover id -> count, whoever did them. A quest step
## with "rover": "own" reads it. Host-run, saved (SAVED_LATER: an old save loads {}).
var rover_repairs: Dictionary = {}
## Only settled farm tractors have an entry. Older farms still get their first try.
var rover_grades: Dictionary = {}
## Cooking (slice 330), per player: { player: { recipe id: times cooked } } for each recipe learned (a card,
## an experiment, a quest; 0 = learned, never cooked), and { player: { dish id: count } } for dishes in hand.
## Host-run, saved (SAVED_LATER: an old save loads {}).
var recipes_known: Dictionary = {}
var dishes_held: Dictionary = {}
## Slice 328B. Dome hydroponic trays: { "0".."5": { crop, planted_day, ready_day, player, tends } } (HydroRules).
## The dome trader's day and, per player, how many times each line was traded that day (TradeRules).
## Prospecting's xp ledger, per player: { key: day, or 0 for a once-ever key } (ProspectRules).
## Host-run, saved (SAVED_LATER: an old save loads empty).
var hydro_trays: Dictionary = {}
var trade_day: int = 0
var trade_log: Dictionary = {}
var prospect_log: Dictionary = {}
## Where Bram, Dr. Lin and Kestrel are on their rounds (slice 372): character id ->
## { "s", "side", "held", "yaw", "day" } (NpcRounds.step). Only the host changes it
## (tick_npc_rounds); guests get it in the farm snapshot. Kestrel is in it only at the dome.
var npc_rounds: Dictionary = {}
# [PLACEHOLDER] Refresh every 5 s. A missing close costs at most 20 s.
const TALK_REFRESH_MS: int = 5000
const TALK_TIMEOUT_MS: int = 20000
const TALK_LIMIT_MS: int = 180000
# [PLACEHOLDER] The limits hold across screens: a player's time with a person, and everybody's
# together, only start over after this long with no hold.
const TALK_LIMIT_ALL_MS: int = 2 * TALK_LIMIT_MS
const TALK_REST_MS: int = 60000
var _talks: Dictionary[String, Dictionary] = {}
var _last_talk: Dictionary[String, int] = {}
## Host: [person, player] or [person, ""] for everybody -> { "until", "rest" }, in ms.
var _talk_times: Dictionary[Array, Dictionary] = {}
var _prompts: Dictionary[String, String] = {}
## The iced coffee truck's drive: { "s", "held", "yaw", "clock", "hop_from", "hop_to" }
## (CoffeeTruck.step). Only the host changes it (tick_coffee_truck); guests get it in the farm snapshot.
var coffee_truck: Dictionary = {}
var _truck_people: Array[Vector2] = []
var _truck_vehicles: Array[Vector2] = []
## The rovers and walkers the figures step round, looked up every NPC_SCAN_S and not each frame.
var _npc_vehicles: Array[Vector2] = []
var _npc_people: Array[Vector2] = []
var _npc_scan_in: float = 0.0
## Detours round what players built (NpcDetours), per character. Not saved.
var _npc_detours: Dictionary = {}
var _npc_detour_dirty: bool = true
var _npc_detour_key: Array = []
var _npc_detour_revision: int = 0
const NPC_SCAN_S: float = 0.1
## Daily belt finds, shared by every traveller.
var belt_finds_taken: Dictionary = {}
## Moon depth finds taken today (MoonDepth): { "day", "ids" }. Pruned to today on save and load;
## host-run, synced via moon_finds_changed.
var moon_finds_taken: Dictionary = {}
## Personal discoveries and nightly credit survive a reconnect. Chalk belongs to the farm.
var star_finds: Dictionary = {}
var star_night: Dictionary = {}
var star_board: Array[String] = []
## The belt table's sets put right (FalseWeight.valid): the farm's total and a row for each player.
var false_weights: Dictionary = {}
## Shared by the whole farm. Older books start with a full day.
const Gnats: GDScript = preload("res://scripts/world/glow_gnats.gd")
var gnat_books: Dictionary = {}
var gnat_total: int = 0
var gnat_jars: Dictionary = {}
var kite_books: Dictionary = {}
var kite_best: Dictionary = {}
var kite_air: Dictionary = {}
var suits_mended: int = 0
var suit_rows: Dictionary = {}
var forage_taken: Dictionary = {}
const Skipping: GDScript = preload("res://scripts/world/skipping_stones.gd")
const Bottles: GDScript = preload("res://scripts/world/river_bottles.gd")
var bottle_post: Dictionary = {}
var skip_day: Dictionary = {}
var skip_records: Dictionary = {}
var crockery: Dictionary = {}
var tray_site: Vector2 = Vector2.ZERO
var echo_charts: Dictionary = {}
var echo_total: int = 0
var slab_climbs: Dictionary = {}
var slab_total: int = 0
var stray_cases: Dictionary = {}
var survey_rows: Dictionary = {}
var survey_total: int = 0
var shopping_lists: Array[String] = []
var animals_met: Dictionary = {}
## The day the belt's sealed can last gave a spider (0 for never): one a day for the farm.
## Host-run (catch_belt_spider), saved, synced via belt_spider_changed.
var belt_spider_day: int = 0
## Whether the farm owns the prestige water triple-point cell (a display and plaque in the lab, no stat).
## Host-run (take_prestige_cell), saved, synced via prestige_changed. Never goes back to false.
var prestige_cell_owned: bool = false
## The Larder beat (docs/design/larder.md section 7, slice 62): stage (0 to LARDER_STAGE_MAX), crate (one of
## LARDER_CRATES), crate_count (the colony the sealed crate holds: its own count, kept apart from the
## farm's colony, so sealing removes nothing from the farm), calibrated (Larder instrument ids done),
## released_day (-1 until the colony is released), harvests_taken and harvest_announced (Odalys's arrival
## call for the harvest crate has been posted; absent in a slice 62-63 save, read as false). Host-run, saved (SAVED_LATER, so an
## old save loads these defaults), shown to guests by larder_changed. Never a pack item.
var larder_state: Dictionary = { "stage": 0, "crate": "none", "crate_count": 0, "calibrated": [], "released_day": -1, "harvests_taken": 0, "harvest_announced": false }
var maybe_state: Dictionary = MaybeCase.clean()
var maybe_invited: bool = false
var maybe_ending: String = ""  # "" until the form is signed, then a choice id (slice 379).
var maybe_holder: String = ""  # Just for this visit (slice 376).
## What the Hygrometer Said: what the players read, asked and settled, shown to everyone. The true
## errors and the true night are the host's alone: FarmSync never sends hygro_secret.
var hygro_state: Dictionary = HygrometerCase.clean()
var hygro_secret: Dictionary = {}
var hygro_stage: String:
	get:
		return HygrometerCase.stage_of(self)
## Roz's claim (slice 381): shown to everyone. The secret is the host's alone:
## FarmSync never sends it to a guest.
var survey_state: Dictionary = SurveyCase.clean()
var survey_secret: Dictionary = {}
var survey_stage: String:
	get:
		return SurveyCase.stage(survey_state)
## Breakfast at Sunset (slice 472). Empty until somebody asks Ondine.
var breakfast_stage: String = ""
## Wrong Address (slice 408): the clock check at the Quills' ship. The secret is the host's.
var second_state: Dictionary = SecondCase.clean()
var second_secret: Dictionary = {}
var second_stage: String:
	get:
		return SecondCase.stage(second_state)
## Who Is Lost? (slice 453): the star sights, kept in second_state.
var star_stage: String:
	get:
		return StarCase.stage(second_state)
## Three Rings (slice 455): the ping set's posts and Nana Bea's pod, kept in second_state.
var ping_stage: String:
	get:
		return PingCase.stage(second_state)
var liar_stage: String:
	get:
		return LiarCase.stage(second_state)
var nana_stage: String:
	get:
		return NanaCase.stage(second_state)
## Where The Singing Cave is (slice 462), for quest steps. Read-only.
var echo_stage: String:
	get:
		return EchoCase.stage(second_state)
## Somewhere to Be (slice 473): the true address and the family's lasting choice.
var somewhere_stage: String:
	get:
		return SomewhereCase.stage(second_state)
var claim_state: Dictionary = ClaimCase.clean()
var claim_secret: Dictionary = {}
var claim_stage: String:
	get:
		return ClaimCase.stage(claim_state)
## The drill rig on the staked seam (slice 384): shown to everyone; {} = no rig. The secret
## (the well gauge's hidden offset) is the host's alone: FarmSync never sends it to a guest.
var well_state: Dictionary = WellRig.clean()
var well_secret: Dictionary = {}
## Two-player drilling, just for this visit: who is on the drill and the valve (WellRig.CREW_KEYS),
## shown to everyone, and the notches the line kicked by, which are the host's alone.
var well_crew: Dictionary = {}
var well_kick: int = 0
## Slice 389: the river pump readings are shown to everyone. Its gauge and flow meter
## errors are held by the host alone; FarmSync never sends river_secret.
var river_state: Dictionary = RiverPump.clean()
var river_secret: Dictionary = RiverPump.secret_clean()
## Downstream (slice 391): which beats of Rick's quests have happened, and the two choices. Shown to everyone.
var downstream_state: Dictionary = DownstreamCase.clean()
var downstream_stage: String:
	get:
		return DownstreamCase.stage(downstream_state)
var downstream_water_choice: String:
	get:
		return downstream_state.first_water
var downstream_fish_choice: String:
	get:
		return downstream_state.ending
## Pucker Lake (slice 481): saved mark and day.
var pucker_state: Dictionary = PuckerCase.clean()
var pucker_stage: String:
	get:
		return str(pucker_state.get("mark", "none"))
## The weird fish's home: "" before there is one, else "cove" or "drip".
var pucker_refuge: String:
	get:
		return PuckerCase.refuge_of(pucker_state)
## Burrow End (slice 507): the kinds that hatched here, the slings sold, and Taddy's letter. Host-run,
## saved (SAVED_LATER: an old save loads clean(), and BurrowCase.mend fills it).
var burrow_end_state: Dictionary = BurrowCase.clean()
var burrow_end_stage: String:
	get:
		return str(burrow_end_state.get("stage", "none"))

## "open" once the Test Yard behind the Maybe is, else "" (slice 605).
var maybe_yard_stage: String:
	get:
		return "open" if MaybeYard.is_open(self) else ""

## The Slowest Elevator (slice 530): see ElevatorCase.
var elevator_state: Dictionary = ElevatorCase.clean()
var elevator_stage: String:
	get:
		return elevator_state["stage"]
## "all" with every floor's plate read, "told" once Merritt knows what they say.
var elevator_ride: String:
	get:
		var stops: Array = elevator_state["stops"]
		if ElevatorCase.LOBBY in stops:
			return "told"
		return "all" if stops.size() == ElevatorCase.FLOORS.size() else ""
## "read" once every floor has a close enough pair, or the tags already hang in order.
var elevator_book: String:
	get:
		if ElevatorCase.ORDER.find(elevator_stage) >= ElevatorCase.ORDER.find("ordered"):
			return "read"
		for place: String in ElevatorCase.FLOORS:
			if ElevatorCase.pair(elevator_state["readings"], place, ElevatorCase.ORDER_MIN).is_empty():
				return ""
		return "read"
## "" in the drum house, "fetched" once out, "met" once matched.
var elevator_second: String:
	get:
		if elevator_state["matched"]:
			return "met"
		return "fetched" if elevator_state["second_at"] != "" else ""
## "read" when every floor has a pair within SHEET_MIN, or from "measured" on.
var elevator_five: String:
	get:
		if ElevatorCase.ORDER.find(elevator_stage) >= ElevatorCase.ORDER.find("measured"):
			return "read"
		for place: String in ElevatorCase.FLOORS:
			if ElevatorCase.pair(elevator_state["readings"], place, ElevatorCase.SHEET_MIN).is_empty():
				return ""
		return "read"
## The Tenants' Meeting (slice 536b): the three floors, the hotel's number, and Mrs. Bell's night,
## which counts as kept once she was left in peace or it is over.
var elevator_told: String:
	get:
		return "done" if ElevatorMeeting.all_told(elevator_state) else ""
var elevator_swap: String:
	get:
		return "done" if int(elevator_state["swap"]) != 0 else ""
var elevator_vigil: String:
	get:
		return "done" if elevator_state["rested"] or ElevatorMeeting.phase_now(elevator_state) == "over" else ""
var side_state: Dictionary = SideCase.clean()

## Slice 560: The Umbra Society: see UmbraCase.
var umbra_state: Dictionary = UmbraCase.clean()
var umbra_stage: String:
	get:
		return umbra_state["stage"]
## The Missing Floor (slice 537). An older book may be past these two without having written them down.
var elevator_left: String:
	get:
		return "done" if int(elevator_state["left"]) != 0 or ElevatorCase.ORDER.find(elevator_stage) > ElevatorCase.ORDER.find("agreed") else ""
var elevator_why: String:
	get:
		return "done" if elevator_state["why"] or ElevatorCase.ORDER.find(elevator_stage) > ElevatorCase.ORDER.find("agreed") else ""
## Top (slice 538a): the number written under the sixth notch, and the first sit by the window.
var elevator_plate_top: String:
	get:
		return "done" if ElevatorTop.written(elevator_state) else ""
var elevator_tea: String:
	get:
		return "done" if int(elevator_state["tea_day"]) != 0 else ""
## First Barrel (slice 385). Only the host keeps the span error and the true kg.
var barrel_state: Dictionary = BarrelCase.clean()
var barrel_secret: Dictionary = {}
var marmalade_state: Dictionary = {}
var marmalade_secret: Dictionary = {}
## R-1 Reads Light: what the players read and called on the old standards, shown to everyone.
## Their true errors are the host's alone: FarmSync never sends old_std_secret.
var old_std_state: Dictionary = OldStandards.clean()
var old_std_secret: Dictionary = {}
var old_std_stage: String:
	get:
		return OldStandards.stage_of(self)
## A line of your own: a card for each spider of the line, the planned pair and the Standard-Bearer,
## shown to everyone. Each spider's true thread is the host's alone: FarmSync never sends line_secret.
var line_state: Dictionary = SpiderLine.clean()
var line_secret: Dictionary = {}
var line_stage: String:
	get:
		return SpiderLine.stage_of(self)
## Give or Take, part 1: what Chet guessed and what was answered and measured, shown to everyone.
## How far off his eye is, and what is in the drum, are the host's alone: FarmSync never sends chet_secret.
var chet_state: Dictionary = ChetCase.clean()
var chet_secret: Dictionary = {}
var chet_stage: String:
	get:
		return ChetCase.stage_of(self)
## Give or Take, part 2: the three shifts as Chet, and what is still to be measured in his hut. That
## is the host's alone: FarmSync never sends hut_secret. hut_holder is who is on shift, this visit.
var hut_state: Dictionary = HutCase.clean()
var hut_secret: Dictionary = {}
var hut_holder: String = ""
var hut_stage: String:
	get:
		return HutCase.stage_of(self)
## The Long Recal (RecoveryChain): its day, its set of instruments and its stamps. No secret in it.
var recal_state: Dictionary = RecoveryChain.clean()
var recal_stage: String:
	get:
		return RecoveryChain.stage_of(self)
## The dome door test (slice 405). The secret is the true leak, for the host only.
var door_state: Dictionary = {}
var door_secret: Dictionary = {}
## Form T-4 (TransferCase): empty until the form comes. Nothing in it is a secret.
var transfer_state: Dictionary = {}
var transfer_stage: String:
	get:
		return TransferCase.stage_of(self)
## Form C-1 (FormC1): empty until there is a fourth robot. The secret (what the capsule really is) never syncs.
var credential_state: Dictionary = {}
var credential_secret: Dictionary = {}
var credential_stage: String:
	get:
		return FormC1.stage_of(self)
## The Ice Point's book of the day (slice 425): { day, next, served: { player: n } }. Host-run, saved.
var coffee_book: Dictionary = {}
## Host only, not saved: open tickets { number: { player, day, taken_ms, until_ms } }.
var _coffee_tickets: Dictionary = {}
var _coffee_shifts: Dictionary[String, Dictionary] = {}
var _last_shift: Dictionary[String, int] = {}
var door_stage: String:
	get:
		return DoorGrease.stage_of(self)
## Short Measure (slice 407): what was asked, weighed, read and settled. It has no secret.
var short_state: Dictionary = ShortCase.clean()
var short_stage: String:
	get:
		return ShortCase.stage_of(self)
## The laundry pod and its Air Card (slice 416). Nothing in it is secret.
var groundfall_state: Dictionary = {}
var groundfall_stage: String:
	get:
		return GroundfallCase.stage_of(self)
var dial_days: Dictionary = {}
var odd_socks: Dictionary = {"found": [], "day": -1}
## The way down to B Shift (slice 420, SticksCase). Nothing in it is secret.
var sticks_state: Dictionary = {}
var sticks_stage: String:
	get:
		return SticksCase.stage_of(self)
## The Quiet House (slice 422, QuietCase): what has been done there. What nobody has worked out
## yet about its meter is not in it.
var quiet_state: Dictionary = {}
var quiet_stage: String:
	get:
		return QuietCase.stage_of(self)
## Forty-Eight Beds (slice 423, BedsCase): how far it is, and the plan chosen. Its card is in
## quiet_state.
var beds_stage: String:
	get:
		return BedsCase.stage_of(self)
var beds_plan: String:
	get:
		return BedsCase.plan_of(quiet_state)
## How far the ring's two quests are (slice 417). Its card is in groundfall_state.
var ring_stage: String:
	get:
		return RingCase.stage_of(self)
## How far the cold gap's bridge is, and whose meter it keeps (slice 421). Both live in sticks_state.
var bridge_stage: String:
	get:
		return BridgeCase.stage_of(self)
var bridge_choice: String:
	get:
		return BridgeCase.choice_of(self)
## The vote on the ring (slice 418), in the same state: its stage, and the ending once it is settled.
var vote_stage: String:
	get:
		return VoteCase.stage_of(self)
var vote_choice: String:
	get:
		return VoteCase.ending_of(self)
## Certainty Plus (CertaintyCase): empty until the company calls. Nothing in it is a secret.
var certainty_state: Dictionary = {}
var certainty_stage: String:
	get:
		return CertaintyCase.stage_of(self)
## Its collapse (CollapseCase): "", then wonky, then folded.
var collapse_stage: String:
	get:
		return CollapseCase.stage_of(self)
## What the lab does for the colony after it (OnBehalfCase), in the same state.
var on_behalf_stage: String:
	get:
		return OnBehalfCase.stage_of(self)
## Chet's crates to OIRM and back (ChetErrands), in the same state.
var errands_stage: String:
	get:
		return ChetErrands.stage_of(self)
## The rows of cal_log and job_log taken under one of its stickers, for the quests' `count`.
var certainty_log: Array[Dictionary]:
	get:
		return CertaintyCase.records(self)
var barrel_stage: String:
	get:
		return "sold" if not marmalade_state.is_empty() else BarrelCase.stage_of(self)
## Day index of the last accepted belt weighing (-1 = none): one a day for the farm [PLACEHOLDER].
## Host-run (weigh_belt_sample), saved, synced via belt_weigh_changed. The running count is the
## action count of the "weigh_belt_sample" XP source (saved with action_counts).
var belt_weigh_day: int = -1
## Kit drifting loose in the belt's claims today (BeltHazards): { "day", "next", "items" }. Saved and
## synced; pruned to today on save and load and gone at 06:00. Host-run (drop_item, fetch_floater).
var floaters_today: Dictionary = {}
## The dose each player carried up from the depths to the shelter, read off the badge at the shelter
## (player id to the true accumulated dose, set when they climb out of a depth, used up by
## log_dose_badge). Host-run and saved (so a save and load between the climb and the log keeps it); a load or a new
## farm replaces it, and the end of a moon trip clears the traveller's entry.
var badge_dose: Dictionary = {}
## Host-only per-trip dust wipe flags: player_id -> true while wiped on the current trip down.
var _phobos_wiped: Dictionary = {}
## Host-only Phobos trip presence: player_id -> 1 on the deck or 2 in its Larder wing.
var _on_phobos_deck: Dictionary = {}
## Today's Deimos smuggler cache state: { "day": int, "opened": true }, or {} when not
## opened today. Pruned to today on save and load. Host-run, saved, shown to guests.
var deimos_cache: Dictionary = {}
## Today's Ice Caves test pod state: { "day", "opened", "fallback_paid" } as deimos_cache has it.
## Pruned to today on save and load (fallback_paid stays); host-run, saved, shown to guests.
var test_pod: Dictionary = {}
## Deimos depth-1 crates opened today: { "day": int, "ids": Array of crate ids } (DeimosDepth).
## Pruned to today on save and load; host-run, synced via deimos_crates_changed.
var deimos_crates_opened: Dictionary = {}
## Host-only per-trip Deimos dust wipe flags: player_id -> true while wiped on the current trip down.
var _deimos_wiped: Dictionary = {}
## Host-only per-player Deimos deck flags: player_id -> true while down in Deimos Deep stores.
var _on_deimos_deck: Dictionary = {}
## The wild Cobalt Sentinel: out by the sump today, and the mornings since it was
## last scared off.
var sentinel_out: bool = false
var sentinel_days_unseen: int = 0
## The rules were told for this sighting (host only, not saved).
var sentinel_sighted: bool = false
## Past this the chance is certain anyway.
const SENTINEL_DAYS_MAX: int = 10
## The Spider in the Vent (VentSpider): the last day a wrong cup sent her down, 0 for never, and
## whether the farm's rover pack is wrapped in her resin.
var vent_spider_lost_day: int = 0
var pack_wrapped: bool = false
## The day her rules were told (host only, not saved).
var _vent_spider_told_day: int = 0
## The farm day the square turnips' corners were last told (not saved): the farm scene loads again
## the same day and must not say it twice.
var corners_told_day: int = -1
var rover_lights: bool = true
## The Lava Tubes beacon spots (LavaHub.SPOTS) that have one, in the order they
## were placed. Shared by the farm.
var beacons_placed: Array[String] = []
## The finds taken below the Lava Tubes: zone id -> { "day", "ids" } (ZoneDepth).
## Only today's count; a record of a past day is dropped. Shared by the farm.
var finds_taken: Dictionary = {}
## The Lava Tubes' loose-basalt falls cleared today: zone id -> { "day": int, "ids": [fall ids] },
## keyed by depth via ZoneDepth.basalt_storage_id. Pruned to today on save, load and clear.
var basalt_cleared: Dictionary = {}
## Players who have taken the loose-basalt steering knock today per depth: zone id -> { "day": int, "ids": ["d<depth>_<player_id>"] }.
## Pruned to today on save, load and knock.
var basalt_knocked: Dictionary = {}
## The farm owns the Flooded Aquifer's pump (bought at the hub crate, shared wallet), saved.
var pump_owned: bool = false
## The zones whose camp the farm has opened (Camp, zones doc 6.2), saved. A quest opens one.
var camps_open: Array[String] = []
## Nights of camp supplies the farm holds, bought at a camp hub and used up by a night there, saved.
var camp_supplies: int = 0
## Host only: the players put to bed at a camp tonight (the day clears it). Not saved: a night is not.
var _campers: Dictionary = {}
## Host only: the players dozing in the elevator car (ElevatorTop), till they get up or the day turns. Not
## in _campers: a mark left there is a camp night already paid for.
var _car_sleepers: Dictionary = {}
## Only for simultaneous seat presses. Subsequent visits hear the shorter line.
var _tea_company: Dictionary = {}
## The Aquifer's pools drained today: zone id -> { "day": int, "ids": [pool ids] }, like finds_taken.
var pools_drained: Dictionary = {}
## The Aquifer's open seals shut today: zone id -> { "day": int, "ids": [seal ids] }, like pools_drained.
var valves_shut: Dictionary = {}
## Host-side record of whose pack got wet wading today: player id -> day, saved so a reload does not spoil twice.
var packs_wet: Dictionary = {}
## The Colony Mine's gate on the plateau road is open (Bram's key quest opens it), saved.
var mine_gate_open: bool = false
## Shoring props the farm holds, bought at the Mine hub's crate (shared stock), saved.
var mine_props: int = 0
## The Mine's rooms shored today: zone id -> { "day": int, "ids": [rockfall ids] }, like pools_drained.
var rooms_shored: Dictionary = {}
## Fans the farm holds for clearing bad air in the Colony Mine (shared stock), saved.
var mine_fans: int = 0
## The Mine's bad-air pockets cleared today: zone id -> { "day": int, "ids": [pocket ids] }, like rooms_shored.
var air_cleared: Dictionary = {}
## The Mine's old charges made safe today: zone id -> { "day": int, "ids": [charge ids] }, like air_cleared.
var charges_safe: Dictionary = {}
## Host-run bad-air lockout per player: player_id -> GameClock.elapsed_days stamp until which
## take_find in the Mine is refused. Synced via FarmSync, NOT saved; cleared on 02:00 recall,
## leaving the Mine, and 06:00.
var bad_air_until: Dictionary = {}
## The Ice Caves' cold, per player: player id -> the GameClock.elapsed_days stamp the cold counts from
## (when they came in, or last bought a heater; shifted on a return within the grace so the cold
## resumes where it paused). Host-run, saved, synced; IceDepth.cold reads it.
var cold_since: Dictionary = {}
## The Outer Moons' radiation, per player: player id -> [accumulated dose, update stamp] (DoseRules).
## Not a single stamp like cold_since: the rate changes with depth. Host-run, saved, synced.
var dose_state: Dictionary = {}
## The Olympus Mons caves' markers, today's only: "<player id>:<depth>" -> [day, cell x, cell y]
## (OlympusDepth). Host-run, saved, synced; one per player per depth per day.
var olympus_markers: Dictionary = {}
## Host only, not saved or synced: the cold of players who left the caves, kept for the grace
## (IceDepth.COLD_GRACE_HOURS): player id -> [their cold_since stamp, the elapsed_days they left].
var _cold_kept: Dictionary = {}
## Host only: first step into the elevator, in days. Scene changes are still the same stay.
var _air_stay: Dictionary = {}
## Host only: travellers put at the Outer Moons' hub by a load or a rejoin, not by climbing out. Their
## next place is that hub's own arrival, which leaves their dose as it is (_set_place).
var _dose_carried: Dictionary = {}
## Host only, not saved: the cold zone a farm was opened in, until the host's first place is heard ("" = none).
var _cold_opened_in: String = ""
## Host: player id -> Time.get_ticks_msec() of their last accepted belt miss (not saved).
var _belt_miss_at: Dictionary = {}
## Host-run, saved and synced: player id -> { claim depth: last debris pass judged today }.
## A pass is judged once for each player however many ticks it lasts.
var _debris_judged: Dictionary = {}
## The least real time between two accepted belt misses, in ms [PLACEHOLDER]: a miss costs
## shared clock time, so a looping guest must not fast-forward everyone's day.
const BELT_MISS_GAP_MS: int = 1500
## Host only, not saved or synced: Olympus finds taken by each player on their current trip down
## (rewards are paid immediately on take_find() like every other zone, so this ledger lets the host
## take them back if heat hits 100 % before the player leaves).
## player id -> Array of { "id": String, "day": int, "crystal_ore": int, "credits": int }.
var _olympus_trip_finds: Dictionary = {}
## Host only, not saved or synced: players whose suit cooling has already overloaded on the
## current Olympus trip (cleared when a fresh trip starts, so overload never fires twice).
var _olympus_overloaded: Dictionary = {}
## The lift stations repaired, for good: zone id -> Array of the depths (ZoneDepth).
## Never reset, never expires. Shared by the farm.
var lifts_repaired: Dictionary = {}
## Each player's latest calibration made out in a zone, for the field_calibrated quest check
## (FieldCalibration): player id -> zone id -> { "depth", "at" }. Saved. A save from before
## slice 218 has none, and the times are not known, so none is made up.
var field_calibrations: Dictionary = {}
## The lab sitter's booking (LabSitter): {} for none, else { "day", "watered",
## "spools" }: the day she works and what she has done so far. Shared by the farm.
var lab_sitter: Dictionary = {}
## Whether the farm holds the shuttle license (Shuttle): Vance's exam grants it,
## and it is never lost. Shared by the farm.
var shuttle_licensed: bool = false
## The day trips under way (Shuttle, zones doc section 8.2): player id -> { "moon",
## "ends_at" } with the end in GameClock elapsed days. One trip a player. The host ends
## each when its time is up or from the hub's console (shuttle_home). Shared by the farm.
var shuttle_trips: Dictionary = {}
## The deepest depth the farm's rover has reached in each zone: zone id -> depth.
## Only ever grows. Shown on the phone. Shared by the farm.
var deepest_depth: Dictionary = {}
var optical_silk_spools: int = 0
var relay_slotted: bool = false
## Species that spun the spool now in the relay (its lag_reduction_pct stacks).
var slotted_spool_species: StringName = &""
## Species of each spool in inventory, oldest first (parallel to optical_silk_spools).
var _spool_species: Array[StringName] = []
## Whether each of those spools is damaged (a shorter list means the rest aren't).
var _spool_damaged: Array[bool] = []
## Whether the spool now in the relay is damaged.
var slotted_spool_damaged: bool = false
## How much of its effect the silk in the relay has lost, in % of fresh (Silk Fades When She
## Sulks). Read it through relay_silk_fade_pct(). Shared by the farm.
var slotted_spool_fade_pct: float = 0.0
## Every calibration event, oldest first. Week 3 audits read this, so a
## FAIL can't be erased by calibrating again.
var cal_log: Array[Dictionary] = []
## Instrument id -> most recent record (convenience view of cal_log).
var last_cal_records: Dictionary = {}
## Instrument id -> true when an untraceable zero was logged since its last
## traceable calibration. The next bench pass then can't lengthen the interval,
## so a remote zero can't hide a FAIL from the interval logic.
var _untraceable_since_cal: Dictionary = {}
## Robot sensors whose lost as-found left work suspect just now, with the instruments to redo, until
## one line has said so (_post_lost_robot_work). While the robots' cards run it waits for them all.
var _lost_robot_work: Dictionary[String, Array] = {}
var _cards_running: bool = false

# --- OIRM and traceability (milestone 2) ---
## standard_id -> its current OIRM certificate (see _issue_certificate).
var certificates: Dictionary = {}
## Every certificate issued, oldest first, founding stock included.
var certificate_log: Array[Dictionary] = []
## True once the farm has passed the OIRM master audit (lab 52, Trusted, 3 clean audits in a row).
var master_audit_passed: bool = false
## Active or recent master audit state: {} when idle, else { status, start_day, days_done, cooldown_until, passed_day }.
var master_audit: Dictionary = {}
## Day of the most recent robot safety interlock override (-1 if never overridden).
var last_interlock_override_day: int = -1
## The day of an audit held back because every player was away on its morning (0 = none held). The held
## audit runs the morning after someone is first home; one audit is held once (belt_and_outer_moons.md section 8). Negative:
## armed on that morning (minus its day), and it runs the next one whoever is home.
var audit_held_day: int = 0
## True once the farm has completed the intrinsic silk standard contract (lab 56).
var intrinsic_standard: bool = false
## standard_id -> the day it comes back (next audit pod, or courier).
var at_oirm: Dictionary = {}
## Every trip to OIRM: { standard_id, sent_day, return_day, courier }. Used to
## excuse units that fell due while their standard was away.
var oirm_trips: Array[Dictionary] = []
## Layered ice cores in the cold box waiting for an OIRM trip (saved, synced).
var ice_cores_held: int = 0
## Deep ice cores (Ice Caves depth 2) in the cold box, held apart: they pay more on return
## (saved, synced).
var deep_ice_cores_held: int = 0
## Unit id -> day a recall made its calibration suspect. A traceable
## recalibration clears it; Vance fines what is left at the audit.
var suspect_units: Dictionary = {}
## Audits in a row with no violations (a grace warning breaks the streak).
var clean_audit_streak: int = 0
## Tier 1 equipment gate: the first audit with zero violations (Q19).
var tier1_unlocked: bool = false
## Tier 3 equipment gate: Vance's "traceable lab" sign-off, for good.
var traceable_lab: bool = false
## Rover id -> whether it last had line of sight to the relay.
var rover_uplinks: Dictionary = {}
var _next_certificate_number: int = 1
## Standards on the colony: id -> day acquired. Tier 0 from day 0; Tier 1+
## once bought from Bram (milestone 3a).
var owned_standards: Dictionary = {}

## Credits (MegaCorp scrip). Fines come out of this; can go negative.
var credits: int = 0
## Phone messages that should survive scene swaps (dispatches, audits).
var phone_log: Array[String] = []
## Lines ever posted, so a guest knows which of the kept ones are new.
var phone_count: int = 0
## The contiguous serial (phone_count) drained by a phone HUD. Later lines can
## remain unheard after a toast or a replay that filled the HUD. Per machine, not saved.
var _phone_shown: int = 0
## Live delivery can overtake a backlog of unheard notices.
var _phone_shown_ahead: Dictionary = {}
var _phone_delivery_serial: int = 0
## Last day the evening storm forecast / the storm-morning line was posted to the phone (-1 = never).
## Saved, so neither repeats after a scene change or a load.
var _storm_forecast_day: int = -1
var _storm_dawn_day: int = -1
## One report per audit (see AuditEngine.evaluate).
var audit_log: Array[Dictionary] = []
## instrument_id -> number of audits that fined it (repeat surcharge).
var offence_counts: Dictionary = {}
## True from an audit morning until the pod's scheduled departure.
var drop_pod_present: bool = false
var _drop_pod_departure_at: float = 0.0
## Crystal ore carried by the rover, and fissure id -> day it was mined.
var crystal_ore: int = 0
var mined_fissures: Dictionary = {}
var has_wide_treads: bool = false
## Ice studs on the rover (Bram, credits): slick ice no longer skids it. Saved; an old save has none.
var has_ice_studs: bool = false

## One-time grace: the first audit that would fine you becomes a warning,
## because your manager recalibrated the offenders before Vance got in.
var audit_grace_used: bool = false

var _cal_index_at_last_audit: int = 0
var _dispatch_deck: Array[Dictionary] = []

## The farm's one seed (co-op: the host's, sent to joining players). All
## simulation randomness comes from it: `rng` here, and each sensor's own
## generator, reseeded from it per instrument.
var world_seed: int = 0
var rng := RandomNumberGenerator.new()

## Farm persistence across swaps.
## rover id -> Transform3D where it was parked. Change it with park_rover().
var rover_transforms: Dictionary = {}
## Farm rover id -> owner player id (Ryan, 2026-11-28: a rover per player).
## The host/solo player owns ROVER ("rover_1"); guests get "rover_<player_id>" on
## first join. TUNNEL_ROVER is the shared zone trip rover and is never in here.
var rover_owners: Dictionary = {}
## Farm rover id -> { "stops": Array[String], "index": int } for autopilot routes (slice 69b).
var rover_routes: Dictionary = {}
## Rover id -> battery charge 0..1 (slice 219); a rover not in it is full. Host only
## changes it (drain_rover_battery), and the day rollover recharges it.
var rover_battery: Dictionary = {}
## Physical rover id -> liters. Only the host drains a tank. Missing means full.
var rover_fuel: Dictionary = {}
## Clues already heard for this physical tank since the last pour, even across saves.
const FUEL_COUGH: int = 1
const FUEL_ZERO: int = 2
var _fuel_clues: Dictionary = {}
## Player -> liters in a can held in hand; rover -> liters on its rack.
## Presence with 0 means explicitly empty; absence means legacy/uninitialised.
var fuel_in_hand: Dictionary = {}
var rover_cans: Dictionary = {}
## Once-per-day kindness can stamp, stored alongside _talked_on.
var _fuel_kind_day: Dictionary = {}
## Farm storage tank liters at 15 degC, pending bulk order, book stock, and today's proving run (slice 375).
var farm_fuel_tank: float = 0.0
var farm_fuel_pending: float = 0.0
var farm_fuel_book: float = 0.0
var farm_fuel_proving: Dictionary = {}
const FIELD_RESERVE_L: float = 10.0  # [PLACEHOLDER]
const AUTOPILOT_FLARE_SPECIES: StringName = &"orbital_silk_spinner"
## Where the one rover is: "" on the farm, else a zone id (data/zones.json;
## only "lava_tubes", the tunnels, has a scene yet). It has an id in each place,
## so neither scene's place is taken for the other's. Change it with move_rover().
var rover_zone: String = "":
	set(value):
		var old: String = rover_zone
		rover_zone = value
		# Depth is only below the Lava Tubes: it goes when the rover really leaves them
		# (setting the same zone again, as a load does, keeps it).
		if value != old and value != TUNNELS_ZONE and value != AquiferDepth.ZONE and value != MineDepth.ZONE and value != IceDepth.ZONE and value != VallesDepth.ZONE and value != OlympusDepth.ZONE and value != PolarDepth.ZONE:
			rover_depth = 0
		if value != old:
			zone_heat_trip = false  # a heat trip is one rover trip: every way the rover leaves or arrives ends it
		if value == "":
			rover_lent = false  # a rover that is not in a zone is not lent to one
## Host only, not saved: a vent's heat has struck the rover this trip (enter_vent), so
## the instruments that ride it drift ZoneHazards.DRIFT_MULTIPLIER times as fast until
## the trip ends. Cleared whenever rover_zone changes (leave_zone, move_rover(false),
## bring_rover_home, a released field rover, a rescue, a new trip) and by farm_from_dict.
## Only ever multiplies the wear add_rover_usage already adds: it never changes a
## reading after the fact (docs/design/zones.md section 5).
var zone_heat_trip: bool = false
## Host only, not saved: how far the rover is through a vent (ZoneHazards.passed_cool),
## and the vents of the floor it is on.
var _vent_pass: Dictionary = {}
var _vent_pass_vents: Array = []
## True while the farm's own rover is lent to a zone: driven in through the real
## entrance (move_rover), so the farm is without it. False when a zone's field rover
## (the TUNNEL_ROVER slot) is there for people who fast-travelled (fast_travel),
## and the farm rover stays home. Saved with rover_zone; a save from before it
## says lent for any rover in a zone, as it was then. Never true on the farm.
## The zones the farm has been to by the real entrance: the fast-travel console
## lists only these (zones doc section 8.1). Farm-wide, saved, sent with the
## rover's place. A save whose rover is lent grandfathers its zone.
var zones_unlocked: Array[String] = []

## Only the host sets it, for the one emit of rover_place_changed that is one
## rover's alone (so the others' leases stay): that rover's id, else "".
var rover_place_scope: String = ""

var rover_lent: bool = false:
	set(value):
		var was_lent: bool = rover_lent
		rover_lent = value and rover_zone != ""
		if not rover_lent:
			rover_lent_from = ""
			if was_lent and not _putting_farm:
				_settle_orphaned_rover()  # every way a trip ends: a forgotten owner's rover goes
		elif rover_lent_from == "":
			rover_lent_from = ROVER
		if rover_lent and rover_lent_from != "" and not _putting_farm:
			clear_rover_route(rover_lent_from)
			MarmaladeRun.return_drum(self, rover_lent_from)
## Farm rover id currently lent into a zone ("" when rover_lent is false).
var rover_lent_from: String = "":
	set(value):
		rover_lent_from = value
		if rover_lent and value != "" and not _putting_farm:
			clear_rover_route(value)
			MarmaladeRun.return_drum(self, value)
## How far below the hub the one rover is: 0 is the hub, 1 the first depth
## (ZoneDepth). The rover has one depth, so every screen in the tunnels shows it:
## nobody is at another depth than the rover. Saved, and sent to guests with
## rover_zone. Change it with change_depth().
var rover_depth: int = 0
## Counts every change of where the rover is put by the host (change_depth, a
## re-park). Sent with rover_depth; a guest stamps its poses with it and the host
## drops a pose from an older one, so a pose that was in flight when the rover was
## moved cannot undo the move.
var rover_epoch: int = 0
## Host: a re-park was due while someone drove the rover; CoopRovers asks again.
var settle_due: bool = false
## The same word as a yes or no: in the tunnels. Computed from rover_zone, not
## saved; setting it true means "lava_tubes" and false means the farm.
var rover_in_tunnels: bool:
	get:
		return rover_zone != ""
	set(value):
		rover_zone = TUNNELS_ZONE if value else ""
		rover_lent = value
const TUNNELS_ZONE: String = "lava_tubes"
## Where the farm's rover goes into the Flooded Aquifer: a sinkhole south of the plateau
## [PLACEHOLDER]. Within TUNNEL_PAD_REACH_M of it the rover is on the pad.
const AQUIFER_PAD: Vector3 = Vector3(-30.0, 0.0, -46.0)
## Where the pad stood before Slice 334 moved it into the Science Quarter (old saves are remapped from it).
const AQUIFER_PAD_OLD: Vector3 = Vector3(-24.0, 0.0, -22.0)
## Where the farm's rover goes into the Colony Mine: a sealed gate on the plateau road
## [PLACEHOLDER]. Within TUNNEL_PAD_REACH_M of it the rover is on the pad.
const MINE_PAD: Vector3 = Vector3(12.0, 0.0, -34.0)
## The gate's trigger box sits in front of the gate, wholly within TUNNEL_PAD_REACH_M of MINE_PAD, so
## a rover that is told to go in is never refused for distance [PLACEHOLDER].
const MINE_TRIGGER_OFFSET: Vector3 = Vector3(0.0, 0.0, 1.5)
const MINE_TRIGGER_SIZE: Vector3 = Vector3(5.0, 3.0, 3.0)
## Where the farm's rover goes into the Ice Caves: a ramp at the map's north edge [PLACEHOLDER]. Within
## TUNNEL_PAD_REACH_M of it the rover is on the pad; the trigger box sits in front of the ramp, as the Mine's.
const ICE_PAD: Vector3 = Vector3(-12.0, 0.0, -76.0)
const ICE_TRIGGER_OFFSET: Vector3 = Vector3(0.0, 0.0, 1.5)
const ICE_TRIGGER_SIZE: Vector3 = Vector3(5.0, 3.0, 3.0)
## Where the farm's rover goes into Valles Marineris: the canyon road at the map's east edge [PLACEHOLDER].
const VALLES_PAD: Vector3 = Vector3(76.0, 0.0, 16.0)
## Where the farm's rover goes up into the Olympus Mons caves: a track at the map's south edge [PLACEHOLDER].
const OLYMPUS_PAD: Vector3 = Vector3(52.0, 0.0, 76.0)
## Where the farm's rover goes onto the Polar Caps: a track at the map's west edge [PLACEHOLDER].
const POLAR_PAD: Vector3 = Vector3(-76.0, 0.0, 28.0)
## Host: where each player is, as player id -> [place, depth] (ZonePresence). A
## player not in it is on the farm. Not saved: a loaded farm has everyone on the
## farm. A guest holds the host's copy, from the clock (FarmSync).
var player_places: Dictionary = {}
## Host: players who have been acknowledged to cross the airlock and are fading
## to their destination, as player id -> [place, depth]. Counted for zone-empty
## checks, 02:00 recall, and rover release; cleared on arrival report,
## player_left, farm_loaded, and day change. Not saved.
var _in_transit: Dictionary = {}
const AIRLOCK_NO_ROVER: String = "The rover is not in that zone."  # [PLACEHOLDER]
const HOST_PLAYER_ID: String = "player_1"
const ROVER: String = "rover_1"
const TUNNEL_ROVER: String = "rover_1_tunnels"
## Where new farm rovers park on their first spawn: near the farm's start spot,
## spaced apart along X (and additional rows in Z if needed) so no two rovers overlap.
## [PLACEHOLDER]
const ROVER_START_ORIGIN := Vector3(0.0, 0.05, 2.0)
const ROVER_SPAWN_OFFSETS: Array[float] = [0.0, 3.5, -3.5, 7.0]
const ROVER_ROW_STEP_M: float = 4.5
const ROVER_MIN_GAP_M: float = 3.0
## The middles of the pads that lead in and out, and how near the rover must be
## on the host, who hears of a friend's late [PLACEHOLDER].
const TUNNEL_PAD := Vector3(20.5, 0.0, -15.5)
const TUNNEL_EXIT := Vector3(-1.5, 0.0, 27.4)
const TUNNEL_PAD_REACH_M: float = 6.0
## Rover controllers that can say where their rover is now (live_transform).
const LIVE_ROVER_GROUP: StringName = &"live_rovers"
## Just inside the tunnels' mouth [PLACEHOLDER].
const TUNNEL_START := Transform3D(Basis.IDENTITY, Vector3(-1.5, 0.05, 22.5))
## Vector3i -> true for every tilled soil cell.
var tilled_cells: Dictionary = {}
## How deep each dug cell of Terrain is, in steps.
var dug: Dictionary[Vector2i, int] = {}
## The deepest each cell has been dug that a player has had Earthworks XP for
## (dig). A cell filled and dug again gives none.
var dug_paid: Dictionary[Vector2i, int] = {}
## How often each boulder was hit; BOULDER_HITS is broken. None is 0.
var boulder_hits: Dictionary[StringName, int] = {}
## The cells whose reference block was dug up, for good: filling and digging
## again gives nothing. Which cells hold one is ReferenceBlock.at(). The count
## is the farm's blocks, and they are kept, not used up [ASSUMPTION].
var found_blocks: Dictionary[Vector2i, bool] = {}
## The cells whose ore pocket was dug up.
var found_pockets: Dictionary[Vector2i, bool] = {}
## Pockets that grew after the first ones, drawn by the host (OrePocket.replacement).
var new_pockets: Array[Vector2i] = []
## Dug pocket -> the day its replacement is due.
var pocket_pending: Dictionary[Vector2i, int] = {}
## Stone from broken boulders, spent on pieces (StonePieces), shared by the farm.
var stone: int = 0
## The pieces built, cell of Terrain -> StonePieces kind.
var stone_pieces: Dictionary[Vector2i, int] = {}
## Farm structures, origin cell of Terrain -> {kind, rot, day_built, wear, upgraded, repaired_day}.
var structures: Dictionary[Vector2i, Dictionary] = {}
## Slice 331 house on the cal lab (House): { "tier", "pieces": [{piece, cell, rot, floor, by, extra}], "xp" }.
## Host-run, saved (SAVED_LATER: an old save loads House.default_state()).
var house_state: Dictionary = House.default_state()
## Which station layout the farm's poses are on (slice 334; StationLayout.VERSION). Host-run, saved
## (SAVED_LATER: an old save has none, is read as 0, and is remapped on load by StationLayout.migrate_poses).
var layout_version: int = StationLayout.VERSION

## Lab credibility (Ryan, 2026-11-22): audits, jobs and using overdue standards move it;
## the phone shows its band. See data/economy.json "credibility".
var credibility: int = 0
## Highest band index reached so far, so a band is announced once.
var _best_band: int = 0
## Drift Exposure's tier (DriftExposure.tiers()) and the mornings in a row the score has been
## under it. Saved and synced; the score itself is worked out each time and never saved.
var exposure_tier: int = 0
var exposure_calm_mornings: int = 0
## Instruments with a red DO NOT USE tag on (TagOut). What reads one waits. Saved and synced.
var tagged_instruments: Array[String] = []
## First OIRM contract: "" (not offered), "active" (counting the run),
## "complete" (its standard is for sale), "fulfilled" (bought) or "waived" (the standard was
## already owned when the contract would have been offered: no run, no L3 reward, but the
## second contract can still open).
var contract_state: String = ""
var contract_run: int = 0

## Paid calibration jobs (Ryan, 2026-11-22). Offers on today's board, and
## accepted jobs (an offer plus job_id, accepted_day, due_day).
var job_board: Array[Dictionary] = []
var active_jobs: Array[Dictionary] = []
## One result per finished job (see complete_job).
var job_log: Array[Dictionary] = []
var _next_job_number: int = 1
## The day today's board was built, the band it was built for, and the
## templates accepted off it that day (not offered again until tomorrow).
var _board_day: int = -1
var _board_band: int = -1
var _board_taken: Array[String] = []

## Upgradeable lab (Ryan, 2026-11-22): an index into economy lab/sizes, the
## spaces given to each discipline (its area), and the build under way:
## {} or { kind "grow" (size) or "refit" (discipline), done_day }.
var lab_size: int = 0
var lab_areas: Dictionary = {}
var lab_build: Dictionary = {}
## Where each space sits along the dome wall: a discipline, "" (free) or
## LAB_REFIT_SLOT. Only the dome floor reads it; lab_areas holds the counts.
var lab_layout: Array[String] = []
const LAB_REFIT_SLOT: String = "#refit"
## True while the morning runs, so credibility changes then don't rebuild the
## board before the audit is in.
var _morning: bool = false
## Phone lines from the morning's job cancellations, posted after the audit.
var _morning_notes: Array[String] = []

## Income milestone (Ryan, 2026-11-22): crops on tilled cells, auto-irrigated
## to a set point as the soil probe reads it, sold to Lin.
## Vector3i -> { crop_id, planted_day, days_grown, setpoint, out_of_band_days }
var plantings: Dictionary = {}
## Harvested crops waiting for Lin: { crop_id, in_spec, out_of_band_days, advance }, and
## square: true on one harvested with corners (Glitches).
var harvest_bin: Array[Dictionary] = []
## Shared farm feed bin: leftover id (crop substrate_byproduct) -> count.
var feed_bin: Dictionary = {}
## Wild farm animal groups: group_id -> { trust, fed_today, unfed_streak, gifts, find_pending }.
var animal_groups: Dictionary = {}
## Accepted wildlife survey weighings per group_id (group_id -> int).
var survey_weighings: Dictionary = {}
## Day index of the last accepted farm animal weighing (-1 = none). [PLACEHOLDER: 1 per farm per day]
var animal_weighed_day: int = -1
## The crop the next planting uses ("" = the first in data/crops.json).
var seed_crop_id: String = ""
## Irrigation offset (in SETPOINT_STEP steps) that new plantings start with,
## so a player who knows the probe's error can correct for it before planting.
var planting_offset_steps: int = 0
## Player id -> { skill id: XP }, for the skills each player has of their own.
var player_skill_xp: Dictionary = {}
## Slice 326 fishing (scripts/systems/fishing.gd owns the shapes): each player's own catch log
## { player: { species: { count, best_cm, best_kg, best_stars } } } and fish bag
## { player: { species: [[length_cm, weight_kg, stars, fish id number], ...] } }. Nothing here is shared.
var fish_log: Dictionary = {}
var fish_bags: Dictionary = {}
## The last fish id number given out (each fish keeps its own, see Fishing.fish_items), and
## fishing discoveries and once-only XP sources { player: { source: true } }. Saved.
var fish_next_id: int = 0
var fish_paid: Dictionary = {}
## The fish sold today, for the falling price: { day, sold: { player: { species: count } } }, or {}
## before the first sale. Another day's is out of date (Fishing.sold_today). Saved, shared.
var fish_market: Dictionary = {}
## Host only, not saved: the bite each player is playing now { player: { spot, species, level, t } }
## (t = when, in msec), and when each player last had one.
var _fish_bites: Dictionary = {}
var _fish_last_bite: Dictionary = {}


## Host: a fish takes the line at `spot_id`. Returns { ok, difficulty, level } (the species
## stays with the host until the reel) or { ok: false, reason }. The rod waits on this
## answer, then plays the minigame and calls fish_reel with how well it went.
func fish_bite(spot_id: String, player_id: String = "") -> Dictionary:
	var player: String = _player(player_id)
	var now: int = Time.get_ticks_msec()
	if _fish_bites.has(player):
		# A bite is already waiting: the old one gets away, and nothing is rolled.
		_fish_bites.erase(player)
		return { "ok": false, "escaped": true, "reason": "The last fish got away." }
	if not Fishing.at_spot(self, player, spot_id):
		return { "ok": false, "reason": "You are not at that water." }
	if now - int(_fish_last_bite.get(player, now - Fishing.BITE_COOLDOWN_MSEC)) < Fishing.BITE_COOLDOWN_MSEC:
		return { "ok": false, "retry": true, "reason": "The line is still settling." }
	var bite: Dictionary = Fishing.bite(self, player, spot_id)
	if bool(bite.get("ok", false)):
		bite["t"] = now
		if spot_id == Fishing.PUCKER_LAKE:
			var at: Vector3 = standing_at(player)
			bite.bank = Vector2(at.x, at.z)
		_fish_bites[player] = bite
		_fish_last_bite[player] = now
	return Fishing.public_bite(bite)


## Host: ends the bite from fish_bite. `quality_pm` (0 to 1000) is the minigame
## result in thousandths, 0 when the fish got away. Returns the catch (with the player's
## log entry and the bag of that species, for a guest to keep) or { ok: false }.
func fish_reel(quality_pm: int, player_id: String = "") -> Dictionary:
	var player: String = _player(player_id)
	var bite: Dictionary = _fish_bites.get(player, {})
	_fish_bites.erase(player)
	if not bite.is_empty() and Time.get_ticks_msec() - int(bite.get("t", 0)) < Fishing.MIN_REEL_MSEC:
		return { "ok": false, "reason": "It got away." }
	if bite.get("spot", "") in Fishing.LOCAL_POOLS and not Fishing.at_spot(self, player, bite.spot):
		return { "ok": false, "reason": "It got away." }
	var got: Dictionary = Fishing.reel(self, player, bite, quality_pm)
	DownstreamCase.landed(self, player, got)
	PuckerCase.landed(self)
	return got


# --- The Ice Point (slice 425): the host decides every order and every sale ---------------

## Why `who` cannot use the hatch now, or "". With `needs_truck` (a new order, a coffee) the
## truck must be serving and `who` on foot at its hatch; handing in an order taken before
## needs neither, so walking off or the truck leaving never costs anybody their pay.
func _coffee_hatch_problem(who: String, needs_truck: bool) -> String:
	if FarmCommands.guest:
		return "Only the host decides what Maple pours."
	if who == MANAGER_ID or robots.has(who) or who not in players_present():
		return CoffeeOrders.say("closed")
	var pose: Dictionary = coffee_truck_pose()
	if needs_truck and not bool(pose.get("serving", false)):
		return CoffeeOrders.say("closed")
	if needs_truck:
		var walkers: Node = _walkers()
		if walkers != null:
			if not walkers.is_out_on_farm(who):
				return CoffeeOrders.say("far")
			var spot: Vector3 = walkers.spot(walkers.out[who])
			if Vector2(spot.x, spot.z).distance_to(pose.get("hatch", Vector2.ZERO)) > CoffeeOrders.reach_m():
				return CoffeeOrders.say("far")
	return ""


## Starts a new day's book and drops tickets from other days or past their time.
func _coffee_sweep() -> void:
	var today: int = GameClock.get_day_index()
	if int(coffee_book.get("day", -1)) != today:
		coffee_book = { "day": today, "next": int(coffee_book.get("next", 1)), "served": {} }
		coffee_book_changed.emit()
	var now: int = Time.get_ticks_msec()
	for number: Variant in _coffee_tickets.keys():
		var ticket: Dictionary = _coffee_tickets[number]
		if int(ticket["day"]) != today or now >= int(ticket["until_ms"]):
			_coffee_tickets.erase(number)
			_coffee_shifts.erase(ticket.player)
	for who: String in _coffee_shifts.keys():
		var shift: Dictionary = _coffee_shifts[who]
		if shift.day != today or now >= shift.until or not _at_shift(who):
			_coffee_forget(who)


func _at_shift(who: String) -> bool:
	if place_of(who) != ZonePresence.FARM or _in_transit.has(who) or not _walkers().is_out_on_farm(who) or _walkers().is_in_area(who):
		return false
	var pose: Dictionary = coffee_truck_pose()
	var spot: Vector3 = _walkers().spot(_walkers().out[who])
	var slack: float = CoopWalkers.AREA_SLACK_M if who != local_player_id else 0.0
	return pose.get("serving", false) and Vector2(spot.x, spot.z).distance_to(pose.hatch) <= CoffeeOrders.talk_m() + slack


func _coffee_forget(player_id: String) -> void:
	_coffee_shifts.erase(player_id)
	for number: Variant in _coffee_tickets.keys():
		if str(_coffee_tickets[number]["player"]) == player_id:
			_coffee_tickets.erase(number)


func _coffee_served_by(who: String) -> int:
	return int((coffee_book.get("served", {}) as Dictionary).get(who, 0))


func _coffee_served_all() -> int:
	var total: int = 0
	for count: Variant in (coffee_book.get("served", {}) as Dictionary).values():
		total += int(count)
	return total


## Whether any ticket is open now (the truck waits for it, a little: CoffeeTruck's order_hold_s).
func coffee_order_open() -> bool:
	if FarmCommands.guest:
		return false
	_coffee_sweep()
	return not _coffee_tickets.is_empty()


# The first ticket starts the shift. Its screen alone can stop it, and a
# repeated request cannot move the deadline. Later tickets use coffee_take_order.
func coffee_shift(token: int, start: bool, player_id: String) -> Dictionary:
	var closed: Dictionary = {"ok": false, "reason": CoffeeOrders.say("busy")}
	if FarmCommands.guest or token <= 0 or player_id not in players_present():
		return closed
	if not start:
		if _coffee_shifts.get(player_id, {}).get("token") != token:
			return closed
		_coffee_forget(player_id)
		return {"ok": true}
	if token <= _last_shift.get(player_id, 0) or _coffee_shifts.has(player_id):
		return closed
	if not _at_shift(player_id):
		return {"ok": false, "reason": CoffeeOrders.say("far")}
	if not CoffeeTruck.shifts_open(coffee_truck_pose().stop, GameClock.elapsed_days):
		return {"ok": false, "reason": CoffeeOrders.say("next_stop")}
	var ticket: Dictionary = coffee_take_order(player_id)
	if ticket.ok:
		if coffee_truck.is_empty():
			coffee_truck = CoffeeTruck.placed(GameClock.elapsed_days)
		var limit: int = int(CoffeeOrders.shift_max() * CoffeeOrders.ticket_s() * 1000.0)
		_last_shift[player_id] = token
		_coffee_shifts[player_id] = {"token": token, "served": 0, "day": ticket.day, "until": Time.get_ticks_msec() + limit}
	return ticket


## Host: `player_id` asks Maple for the next customer. { ok, number, day, left } (left = paid
## orders still open to them today after this one) or { ok: false, reason }. One open ticket per
## player: asking again hands back the same one. A number goes to one player and is never used again.
func coffee_take_order(player_id: String = "") -> Dictionary:
	var who: String = _player(player_id)
	var why: String = _coffee_hatch_problem(who, true)
	if why != "":
		return { "ok": false, "reason": why }
	_coffee_sweep()
	var today: int = int(coffee_book["day"])
	for number: Variant in _coffee_tickets.keys():
		if str(_coffee_tickets[number]["player"]) == who:
			return { "ok": true, "number": int(number), "day": today, "left": _coffee_room(who) }
	if _coffee_room(who) <= 0:
		return { "ok": false, "reason": CoffeeOrders.say("limit") }
	var number: int = int(coffee_book["next"])
	coffee_book["next"] = number + 1
	var now: int = Time.get_ticks_msec()
	_coffee_tickets[number] = { "player": who, "day": today, "taken_ms": now, "until_ms": now + int(CoffeeOrders.ticket_s() * 1000.0) }
	coffee_book_changed.emit()
	return { "ok": true, "number": number, "day": today, "left": _coffee_room(who) }


## How many more orders `who` may take today: the player's and the farm's limits, each open
## ticket counted as if paid (so a payment is never refused by a limit).
func _coffee_room(who: String) -> int:
	var mine: int = _coffee_served_by(who)
	for ticket: Dictionary in _coffee_tickets.values():
		if str(ticket["player"]) == who:
			mine += 1
	return mini(CoffeeOrders.per_player_day() - mine, CoffeeOrders.per_farm_day() - _coffee_served_all() - _coffee_tickets.size())


## Host: `player_id` hands in the pour for ticket `number`. `poured` is the level after each step,
## in mL, as text ("100,300": CoffeeOrders.pour_text; a command carries no lists of numbers). { ok, pay, tip, in_spec } or { ok: false, reason }. The ticket is gone before anything is
## paid, so one order pays once; a second hand-in, another player's number or a bad pour pays nothing.
func coffee_serve(number: int, day: int, poured: String, player_id: String = "") -> Dictionary:
	var who: String = _player(player_id)
	var why: String = _coffee_hatch_problem(who, false)
	if why != "":
		return { "ok": false, "reason": why }
	_coffee_sweep()
	var ticket: Dictionary = _coffee_tickets.get(number, {})
	if ticket.is_empty() or str(ticket["player"]) != who or int(ticket["day"]) != day or day != int(coffee_book["day"]):
		return { "ok": false, "reason": "That order is not yours to serve." }
	_coffee_tickets.erase(number)
	# A burnt ticket ends a shift too. Restore it only after a successful pour.
	var shift: Dictionary = _coffee_shifts.get(who, {})
	_coffee_shifts.erase(who)
	var ordered: Dictionary = CoffeeOrders.order(world_seed, day, number)
	var levels: Array = CoffeeOrders.parse_pour(poured)
	if not CoffeeOrders.poured_ok(ordered, levels):
		return { "ok": false, "reason": "That pour did not make sense." }
	if float(Time.get_ticks_msec() - int(ticket["taken_ms"])) < CoffeeOrders.min_serve_s() * 1000.0:
		return { "ok": false, "reason": "Maple is still pouring." }
	if _coffee_served_by(who) >= CoffeeOrders.per_player_day() or _coffee_served_all() >= CoffeeOrders.per_farm_day():
		return { "ok": false, "reason": CoffeeOrders.say("limit") }
	var paid: Dictionary = CoffeeOrders.pay(ordered, levels)
	(coffee_book["served"] as Dictionary)[who] = _coffee_served_by(who) + 1
	if not shift.is_empty() and shift.served + 1 < CoffeeOrders.shift_max() and _coffee_room(who) > 0:
		shift.served += 1
		_coffee_shifts[who] = shift
	add_credits(int(paid["pay"]))
	coffee_book_changed.emit()
	return { "ok": true, "pay": int(paid["pay"]), "tip": int(paid["tip"]), "in_spec": bool(paid["in_spec"]) }


## Host: `player_id` buys an iced coffee. "" if it is sold (the price is taken; the buyer's own
## machine adds the speed buff), else why not.
func coffee_buy(player_id: String = "") -> String:
	var who: String = _player(player_id)
	var why: String = _coffee_hatch_problem(who, true)
	if why != "":
		return why
	var price: int = CoffeeOrders.iced_price()
	if credits < price:
		return CoffeeOrders.say("poor")
	add_credits(-price)
	var walkers: Node = _walkers()
	if walkers != null and walkers.has_method(&"coffee_paid"):
		walkers.coffee_paid(who)
	return ""


## Host: sells one fish from the player's own bag, or with no `fish_id` every one of that kind but
## the best. `expected` is how many fish the player was shown: any other number is refused.
## Returns { ok, reason, credits, sold }; a guest takes the `sold` ids out of its own copy
## (Fishing.apply_sale). By kind, since a guest may not send a long list (CoopSession.plain_arguments).
func sell_fish(species_id: String, fish_id: String, expected: int, player_id: String = "") -> Dictionary:
	if FarmCommands.guest:
		return { "ok": false, "reason": "Only the host sells fish.", "credits": 0, "sold": [] }
	return Fishing.sell(self, _player(player_id), species_id, fish_id, expected)


## The next guest is this player. Kept with the farm, so a newcomer never takes
## the skills or records of someone who played before.
var next_player_number: int = 2
## A guest's key, hashed (each guest gets the whole farm) -> player id, so a
## friend who comes back is the same player.
var guest_ids: Dictionary = {}
## Skill id -> XP, for the skills the whole farm shares. No skill is the farm's
## now (data/skills.json), so only a save from before holds any, until it loads.
var farm_skill_xp: Dictionary = {}
## Owner ("" for the farm, else a player id) -> { skill id: share, 0 to 1 }: how
## much of its effects' full cut a skill had in a save from the 10-level curve.
## An effect uses the larger of this and its level's share. Only converting an
## older save writes it, so a new farm has none and it never rises in play. A
## save whose crop XP moved out of Field Ops keeps here the share Field Ops had.
var skill_effect_floor: Dictionary = {}
## Player id -> { XP source id (data/skills.json): { "count": times, "xp": XP } }:
## what each player has done that earned XP, and how much it gave, farm skills
## included. _award_xp is the only writer. It is how the XP crops gave Field
## Ops moved to Agronomy when that skill arrived (crop_xp), and what a quest
## will count (docs/design/quests_levels_story.md section 5.3).
var action_counts: Dictionary = {}
## The curve the XP above is counted on. A save without it is from the 10-level
## curve, and is converted as it loads (_convert_old_skills). One that says 2 is
## from before the lab level, and is given it as it loads (_credit_lab_from_logs).
## One that says 3 or less is from before every skill was a player's own
## (_make_skills_personal).
var skill_curve: int = SKILL_CURVE
## The lab's XP, on the skills' curve: the whole farm's, earned by work done in
## the lab (lab_xp_sources in data/skills.json). It never goes down.
## _award_lab_xp is the only writer in play.
var lab_xp: int = 0
## Ids of the lab-level gates (lab_gates in data/skills.json) this farm keeps
## open whatever its lab level: what a save from before the gates had open
## (docs/design/quests_levels_story.md section 10, 5). Nothing in play adds one.
var lab_gates_kept: Array[String] = []
## True once Odalys has sent her mug at lab level 99 (once per farm; pays nothing).
var odalys_mug_sent: bool = false
## Discipline -> the most spaces its lab area has had that the lab has its XP
## for (lab_area). A space cleared and fitted again gives none.
var lab_areas_paid: Dictionary = {}
## The farm's quests (data/quests.json): quest id -> what QuestEngine keeps for
## it (the day accepted, the steps done, counts, who took part, the day done).
## Only update_quests() writes it, on the host.
var quest_state: Dictionary = {}
## The ids of every quest this build had when the farm was last saved. A load offers
## only quests not in it (a farm from before a quest existed still gets it); the rest
## wait for dawn. Empty = a save from before this field: it gets today's full look once.
var quests_known: Array[String] = []
## Player id -> quest id -> a player's own quests (scope "player"), as
## quest_state keeps the farm's, with what they brought from other farms
## ("carried"). Only QuestEngine writes it, on the host.
var player_quest_state: Dictionary = {}
## Player id -> quest id -> the quest points that quest paid them. Kept here for
## every player, guests too; a guest's own file has theirs as well (CoopProfile),
## and the two meet in let_in_guest().
var quest_points: Dictionary = {}
## Player id -> { certificate id: XP }: the XP certificates each player holds and
## has not spent (docs/design/quests_levels_story.md section 4.4). A quest gives
## one to each player who took part; its id is the quest's and a number
## ("thirsty_probe#3"). Kept here for every player, guests too.
## give_xp_certificate() and spend_xp_certificate() write it.
var xp_certificates: Dictionary = {}
## How many certificates this farm has ever given. The next one's number is one
## more, so an id is never used again, not after a spend either.
var xp_certificates_given: int = 0
## Player id -> the sources (quest ids) of the certificates they have spent, here
## or on another farm. A quest never gives a player its certificate twice.
var xp_certificates_spent: Dictionary = {}
## One-use rewards held and not yet used (section 9, item 10): holder -> reward
## id (data/quests.json one_use_rewards) -> how many. The holder is a player id
## for a reward of a player (Bram's discount) or FARM_HOLDER for the farm's (the
## free refit). give_one_use() writes it; the action it is for spends it, on the
## host only (buy_standard, clear_lab_area). It stays on the farm that gave it.
var one_use_held: Dictionary = {}
## Player id -> { "name": the character's name, "parts": slot -> part id } (Loadout).
## A player with no entry has the defaults and no name. set_loadout() is the only
## writer, for the player who asks; the host keeps it and syncs it to every guest.
var player_loadouts: Dictionary = {}
## Crop id -> how many of that crop Lin has bought in spec, from the whole farm.
## sell_harvest_to_lin() is the only writer; a quest counts it.
var crops_sold_in_spec: Dictionary = {}
## Meters the rover has driven since its wheel nuts were last torqued in Bram's
## bay. add_rover_usage() and service_wheels() are the only writers. Nothing
## reads it but the service itself: a rover drives the same with nuts overdue.
var wheel_meters: float = 0.0
## Robot id ("TR-1") -> { frame, name, state (ROBOT_STATES), done_day,
## ordered_by }. Assembled robots' sensors are in `sensors` as "sensor@robot".
var robots: Dictionary = {}
## Robot id -> the calibration it proposes and waits on (JigProposal, story acts slice 9).
## Host-run, saved (SAVED_LATER: an old save loads {}), sent with robots_changed.
var robot_proposals: Dictionary = {}
## Unit id -> its last_cal_day when a correct rejection of its proposal was paid (JigProposal):
## one payment per unit until it is next calibrated. Saved (SAVED_LATER: an old save loads {}).
var rejection_paid: Dictionary = {}
## The farm's water cistern. It runs down as growing plots are irrigated and is
## refilled at each morning. One that is empty at the morning means the crops
## went dry, so that morning's growth is skipped (see _grow_crops); they carry
## on the next morning, after the refill. With the current numbers it cannot run
## dry in normal play (Ryan knew when he decided). Both numbers are
## [PLACEHOLDER]: 36 growing plots use about 140 L a day, all 144 about 550 L
## (worst day 553 L of 600 L).
const CISTERN_CAPACITY_L: float = 600.0
const CISTERN_DRAW_L_PER_PLOT_HOUR: float = 0.16
var cistern_liters: float = CISTERN_CAPACITY_L
## How high the ground water has risen in each dug pit, by cell (PitWater.seep). Only
## the host moves it; a guest is told. A pit never holds more than it would in the end.
var pit_seep: Dictionary[Vector2i, float] = {}
## In-game days of seep not yet worked out: the pits are looked at every 0.005 day
## (about 3.6 s of play) [PLACEHOLDER], not every frame.
const SEEP_STEP_DAYS: float = 0.005
var _seep_days: float = 0.0
## Every pit is at the level it will end at, so there is nothing to work out until
## the digging changes.
var _seep_full: bool = false
const CISTERN_DRY_HINT: String = "Crops lose today's growth. It refills in the morning."
## Passed as plant_crop's offset to mean "use planting_offset_steps now".
const OFFSET_CURRENT: int = -2147483648


func _init() -> void:
	farm_loaded.connect(_clear_visits)
	for changed: Signal in [terrain_changed, stone_changed, structures_changed, crops_changed, farm_loaded, world_seed_changed]:
		changed.connect(func() -> void: tray_site = Vector2.ZERO)
	for changed: Signal in [structures_changed, stone_changed, boulders_changed]:
		changed.connect(_mark_npc_detours_dirty)
	for changed: Signal in [farm_loaded, world_seed_changed]:
		changed.connect(_start_npc_detours_over)


func _ready() -> void:
	# Watches the input, for the on-screen key names (Controls). The root is still
	# busy setting up autoloads, so the node is added a moment later.
	Controls.install_observer.call_deferred(get_tree())
	_set_up_farm(_new_seed())
	for changed: Signal in [terrain_changed, stone_changed, pockets_changed, farm_loaded]:
		changed.connect(_forget_pad_problems)
	downstream_changed.connect(func() -> void: DownstreamCase.guest_synced(self))
	GameClock.time_advanced.connect(_on_time_advanced)
	GameClock.clock_ran.connect(_tick_molt)
	GameClock.clock_ran.connect(_on_clock_ran_npc_rounds)
	GameClock.clock_ran.connect(_on_clock_ran_coffee_truck)
	GameClock.day_started.connect(_on_day_started)
	GameClock.night_passing.connect(_post_bedtime_forecast)
	GameClock.night_passing.connect(_robots_before_morning)
	GameClock.day_started.connect(_on_day_started_regrow.unbind(1))


## Replaces this farm with a new one. Set GameClock to 0 days first.
func new_farm() -> void:
	var fresh: Node = (get_script() as GDScript).new()
	fresh._set_up_farm(_new_seed())
	var problem: String = farm_from_dict(fresh.farm_to_dict())
	fresh.free()
	if problem != "":
		push_error("GameState: the new farm did not load: " + problem)
	else:
		_phone_shown = 0
		_phone_shown_ahead.clear()


## A new farm gets a new seed once; everything random follows from it.
static func _new_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()


## A farm's first morning, on a GameState that holds nothing yet.
func _set_up_farm(p_seed: int) -> void:
	set_world_seed(p_seed)
	build_registry()
	# The hygrometer's sticker already expired (due day 0), so it is overdue
	# and out of tolerance until calibrated; everything else starts in date.
	hygrometer.error = hygrometer.mpe * HYGROMETER_START_ERROR_RATIO
	hygrometer.cal_due_day = 0
	credits = int(DataManager.get_number(ECONOMY_TABLE, "starting_credits", 0.0))
	reset_credibility()
	_post_morning_dispatch(1)  # day 1 is already under way at boot
	# Only a new farm is told, once: it is in the phone log from then on, and a
	# farm loaded from a save never comes through here.
	post_phone(FARM_BOARD_LINE)
	ensure_player_rover(HOST_PLAYER_ID)
	if not rover_cans.has(ROVER):
		rover_cans[ROVER] = RoverFuel.CAN_L


func _unhandled_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	# Debug builds only: F9 skips to the next 06:00 (sensors drift for the skipped time).
	var key := event as InputEventKey
	if OS.is_debug_build() and key and key.pressed and not key.echo and key.physical_keycode == KEY_F9:
		GameClock.skip_to_next_morning()
	# Debug builds only: F10 opens every travel and zone gate on the open farm (PlaytestUnlock).
	# It changes that farm's save. A guest, or no open farm, does nothing.
	if PlaytestUnlock.on_key(event, self):
		get_viewport().set_input_as_handled()


# --- Instruments --------------------------------------------------------------

## (Re)builds `sensors` from sensor_drift_config/instruments. Each sensor
## starts in date with its own initial interval (standards) or the global one.
## Called from _ready(); tests call it on a GameState that is not in the tree.
func build_registry() -> void:
	sensors.clear()
	var table: Variant = DataManager.get_value(DRIFT_TABLE, "instruments", {})
	if typeof(table) != TYPE_DICTIONARY:
		push_error("GameState: %s/instruments is not an object." % DRIFT_TABLE)
		return
	var initial_interval: int = int(_interval_cfg("initial_days", 5.0))
	owned_standards.clear()
	for key: Variant in table:
		var id: String = str(key)
		if id.begins_with("_"):
			continue
		var sensor: DriftingSensor = DriftingSensor.from_config(id)
		sensor.max_error = sensor.mpe * MAX_ERROR_MPE_MULTIPLE
		sensor.cal_interval_days = sensor.initial_interval_days if sensor.initial_interval_days > 0 else initial_interval
		sensor.cal_due_day = sensor.cal_interval_days
		sensors[id] = sensor
		if sensor.role == "standard" and sensor.tier <= 0:
			owned_standards[id] = 0
	_sync_robot_sensors(robots)
	_seed_sensors()
	steering = sensors.get(STEERING_ID)
	hygrometer = sensors.get(HYGROMETER_ID)
	_issue_founding_certificates()
	reset_lab()
	if steering == null or hygrometer == null:
		push_error("GameState: %s needs %s and %s." % [DRIFT_TABLE, STEERING_ID, HYGROMETER_ID])


## Sets the farm's seed: the shared generator and every sensor restart from it.
func set_world_seed(p_seed: int) -> void:
	var changed: bool = world_seed != p_seed
	world_seed = p_seed
	rng.seed = p_seed
	_seed_sensors()
	if changed:
		# Today's trays come from the seed, so what was mended today goes with the old one.
		if not crockery.is_empty():
			crockery.done = {}
			crockery_changed.emit()
		world_seed_changed.emit()


## Each sensor gets its own stable seed from the world seed and its id, so
## adding an instrument doesn't change the others' rolls.
func _seed_sensors() -> void:
	for id: Variant in sensors:
		(sensors[id] as DriftingSensor).reseed(hash("%d:%s" % [world_seed, str(id)]))


## Shuffles `list` in place with the farm's generator (Fisher–Yates).
func _shuffle(list: Array) -> void:
	for i: int in range(list.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var held: Variant = list[i]
		list[i] = list[j]
		list[j] = held


## A random entry of `list` from the farm's generator (null if empty).
func _pick(list: Array) -> Variant:
	if list.is_empty():
		return null
	return list[rng.randi_range(0, list.size() - 1)]


## Every sensor's live state, keyed by id (see DriftingSensor.to_dict()).
func sensors_to_dict() -> Dictionary:
	var out: Dictionary = {}
	for id: Variant in sensors:
		out[str(id)] = (sensors[id] as DriftingSensor).to_dict()
	return out


## Restores sensors_to_dict() onto the registry. Ids no longer in the data are
## skipped with a warning; sensors missing from `data` keep their state. Call
## set_world_seed() before this, never after: it reseeds every sensor.
func sensors_from_dict(data: Dictionary) -> void:
	for key: Variant in data:
		var sensor: DriftingSensor = sensors.get(str(key))
		if sensor == null:
			push_warning("GameState: saved sensor '%s' is not in %s; skipped." % [key, DRIFT_TABLE])
			continue
		if typeof(data[key]) != TYPE_DICTIONARY:
			push_warning("GameState: saved sensor '%s' is not a dictionary; skipped." % key)
			continue
		sensor.apply_dict(data[key])


# --- Save state ---------------------------------------------------------------

## Every farm variable a save holds, besides the seed, the generator's state and
## the sensors. A new shared variable goes here or in SAVED_LATER, or it is lost
## on load (tests/test_save_state.gd fails until it is listed).
const SAVED_FIELDS: Array[String] = [
	"dome_species_id", "molt_progress", "molt_stage", "exuvia_until_day",
	"optical_silk_spools", "relay_slotted", "slotted_spool_species", "_spool_species",
	"cal_log", "_untraceable_since_cal", "certificate_log", "at_oirm", "oirm_trips",
	"suspect_units", "clean_audit_streak", "tier1_unlocked", "_next_certificate_number",
	"owned_standards", "credits", "phone_log", "_storm_forecast_day", "_storm_dawn_day", "audit_log", "offence_counts",
	"drop_pod_present", "_drop_pod_departure_at", "crystal_ore", "mined_fissures",
	"has_wide_treads", "audit_grace_used", "_cal_index_at_last_audit", "_dispatch_deck",
	"rover_transforms", "tilled_cells", "credibility", "_best_band", "contract_state",
	"contract_run", "job_board", "active_jobs", "job_log", "_next_job_number",
	"_board_day", "_board_band", "_board_taken", "lab_size", "lab_areas", "lab_build",
	"lab_layout", "plantings", "harvest_bin", "seed_crop_id", "planting_offset_steps",
]
## Guests a farm remembers [PLACEHOLDER].
const MAX_KNOWN_GUESTS: int = 64
## The most gates a save may keep open: far more than the table has rows.
const MAX_KEPT_GATES: int = 64
## In lab_gates_kept of a save that had earned the contract's standard before
## the gates: Bram still sells it with no tier gate, as he did then.
const KEPT_CONTRACT_SALE: String = "contract_stock"
## Variables added after save version 1. A save without one loads its declared
## default instead of being refused.
const SAVED_LATER: Array[String] = ["gnat_books", "gnat_total", "star_finds", "star_night", "star_board", "kite_books", "kite_best",
	"echo_charts", "echo_total", "slab_climbs", "slab_total", "false_weights", "traceable_lab", "rover_uplinks", "player_skill_xp", "farm_skill_xp", "robots",
	"short_state",
	"chet_state", "chet_secret",
	"hut_state", "hut_secret",
	"recal_state",
	"transfer_state",
	"credential_state", "credential_secret",
	"certainty_state",
	"downstream_state", "pucker_state", "elevator_state", "burrow_end_state", "maybe_state", "maybe_invited", "maybe_ending", "claim_state", "claim_secret", "survey_state", "survey_secret", "second_state", "second_secret", "breakfast_stage", "well_state", "well_secret", "barrel_state", "barrel_secret", "marmalade_state", "marmalade_secret", "door_state", "door_secret", "river_state", "river_secret", "groundfall_state", "old_std_state", "old_std_secret", "sticks_state",
	"quiet_state",
	"side_state",
	"umbra_state",  # Slice 560
	"slotted_spool_fade_pct",
	"_spool_damaged", "slotted_spool_damaged", "phone_count", "next_player_number", "guest_ids", "dial_days", "odd_socks", "dug",
	"hygro_state", "hygro_secret",
	"boulder_hits", "found_blocks", "found_pockets", "rover_zone", "enclosures", "substrate_stock", "tank_substrates", "stone", "stone_pieces", "structures",
	"sentinel_out", "sentinel_days_unseen", "rover_lights", "cistern_liters", "pit_seep", "new_pockets", "pocket_pending",
	"robot_proposals", "rejection_paid",
	"fish_market", "skip_day", "skip_records", "bottle_post",
	"skill_effect_floor", "skill_curve", "action_counts", "_talked_on", "npc_moods", "npc_bonds", "_built_paid", "_drive_m_left", "_walk_m_left", "lab_xp", "lab_areas_paid", "dug_paid",
	"quest_state", "quest_points", "xp_certificates", "xp_certificates_given", "crops_sold_in_spec",
	"player_quest_state", "xp_certificates_spent", "wheel_meters", "lab_gates_kept", "one_use_held", "beacons_placed", "finds_taken", "rover_depth", "rover_epoch", "rover_lent", "zones_unlocked",
	"exposure_tier", "exposure_calm_mornings", "tagged_instruments", "coffee_book", "coffee_truck",
	"pairing_state", "last_molts", "line_state", "line_secret", "spider_care",
	"own_moon",
	"lamp_strings", "chimes", "hullabaloo_voucher", "hullabaloo_finds_taken", "curios", "boasts", "hullabaloo_state",
	"lifts_repaired", "deepest_depth", "lab_sitter", "shuttle_licensed", "shuttle_trips", "player_loadouts", "pump_owned", "pools_drained", "valves_shut", "packs_wet", "camps_open", "camp_supplies", "mine_gate_open", "mine_props", "rooms_shored", "mine_fans", "air_cleared", "charges_safe", "basalt_cleared", "basalt_knocked", "cold_since", "olympus_markers", "enclosure_origins", "strays_caught", "has_ice_studs", "deimos_cache", "test_pod", "ice_cores_held", "deep_ice_cores_held", "phobos_finds_taken", "belt_finds_taken", "moon_finds_taken", "suit_rows", "suits_mended", "forage_taken", "survey_rows", "survey_total", "shopping_lists", "animals_met", "deimos_crates_opened", "odalys_mug_sent", "master_audit_passed", "master_audit", "last_interlock_override_day", "audit_held_day", "intrinsic_standard", "feed_bin", "animal_groups", "survey_weighings", "animal_weighed_day", "rover_owners", "rover_routes", "rover_battery", "rover_fuel", "_fuel_clues", "fuel_in_hand", "rover_cans", "_fuel_kind_day", "rover_lent_from", "dose_state", "floaters_today", "_debris_judged", "belt_spider_day", "belt_weigh_day", "badge_dose", "prestige_cell_owned", "larder_state", "field_calibrations", "quests_known", "walk_areas", "walk_collectibles", "decor_found", "showpieces", "parts", "tools", "gear_condition", "rover_condition", "rover_repairs", "rover_grades", "upgrades_done", "recipes_known", "dishes_held", "fish_log", "fish_bags", "fish_paid", "fish_next_id", "player_pets", "hydro_trays", "trade_day", "trade_log", "prospect_log", "house_state", "layout_version", "tractor_job", "npc_rounds", "farm_fuel_tank", "farm_fuel_pending", "farm_fuel_book", "farm_fuel_proving",
	"show_tarantulas", "stray_cases",
	"vent_spider_lost_day", "pack_wrapped",
	"letters",
	"crockery", "station_gifts"]
## Variables not in SAVED_FIELDS: saved on their own (seed, generator, sensors),
## rebuilt from the logs, per machine, or only used within one call.
const NOT_SAVED: Array[String] = [
	"gnat_jars", "kite_air", "well_crew", "well_kick",  # Two-player drilling, just for this visit.
	"ring_stage", "bridge_stage", "bridge_choice", "vote_stage", "vote_choice",
	"short_stage",
	"chet_stage", "hut_stage", "hut_holder",
	"recal_stage",
	"transfer_stage",
	"credential_stage",
	"certainty_stage", "certainty_log",
	"quiet_stage", "collapse_stage", "on_behalf_stage", "errands_stage", "beds_stage", "beds_plan",
	"hullabaloo_stage", "loud_stage", "knob_stage", "maybe_holder", "claim_stage", "survey_stage", "second_stage", "star_stage", "ping_stage", "liar_stage", "nana_stage", "echo_stage", "barrel_stage", "door_stage", "downstream_stage", "downstream_water_choice", "downstream_fish_choice", "pucker_stage", "pucker_refuge", "elevator_stage", "elevator_ride", "elevator_book", "elevator_second", "elevator_five", "elevator_told", "elevator_swap", "elevator_vigil", "elevator_left", "elevator_why", "elevator_plate_top", "elevator_tea", "umbra_stage", "burrow_end_stage", "maybe_yard_stage", "groundfall_stage", "old_std_stage", "sticks_stage",
	"walk_heaters", "_fish_bites", "_fish_last_bite", "_coffee_tickets", "_coffee_shifts", "_last_shift", "_phone_shown", "_phone_shown_ahead", "_phone_delivery_serial",
	"tray_site", "_pad_problems", "_fuel_dips", "_lost_robot_work", "_cards_running",
	"hygro_stage", "line_stage", "somewhere_stage",
	"_seep_days", "_seep_full", "world_seed", "rng", "sensors", "steering", "hygrometer", "last_cal_records",
	"certificates", "local_player_id", "_morning", "_morning_notes", "sentinel_sighted",
	"rover_place_scope", "_skid_last", "rovers_node", "walkers_node", "_recall_warned_day", "_recall_rescued_day", "_expedition_warned_day", "_expedition_rescued_day", "_guest_warned_day", "_guest_rescued_day", "recall_told", "_rescue_notes", "recall_in_tunnels", "recall_beds", "_ore_at_entry", "_orphaned_rover", "_putting_farm", "_console_arrivals", "_trip_players", "_left_below", "_campers", "_car_sleepers", "_tea_company", "_cold_kept", "_air_stay", "_dose_carried", "_cold_opened_in", "_belt_miss_at", "belt_clock",
	"rover_in_tunnels", "player_places", "_in_transit", "settle_due", "zone_heat_trip", "_vent_pass", "_vent_pass_vents", "_phobos_wiped", "_on_phobos_deck", "_deimos_wiped", "_on_deimos_deck", "_olympus_trip_finds", "_olympus_overloaded", "bad_air_until",
	"_tractor_walked_m", "_tractor_start",
	"_truck_people", "_truck_vehicles", "_npc_vehicles", "_npc_people", "_talks", "_last_talk", "_talk_times", "_prompts", "_npc_scan_in", "_npc_detours", "_npc_detour_dirty", "_npc_detour_key", "_npc_detour_revision",
	"_vent_spider_told_day", "corners_told_day",
]


## The whole farm as plain data (numbers, strings, arrays, dictionaries,
## Vector3i, Transform3D). It is a copy: later play doesn't change it.
func farm_to_dict() -> Dictionary:
	var out: Dictionary = saved_to_dict(SAVED_FIELDS + SAVED_LATER)
	_save_elevator_air(out["cold_since"])
	# FarmSync reads saved_to_dict directly and still sees the actual truck.
	if not _coffee_shifts.is_empty():
		out["coffee_truck"] = CoffeeTruck.placed(GameClock.elapsed_days)
	return out


## farm_to_dict() of these saved variables, for FarmSync. A few others may be in it too.
func saved_to_dict(fields: Array) -> Dictionary:
	var out: Dictionary = {
		"world_seed": world_seed,
		"rng_state": rng.state,
		"sensors": sensors_to_dict(),
	}
	for field: String in fields:
		var value: Variant = get(field)
		out[field] = value.duplicate(true) if value is Array or value is Dictionary else value
	out["quests_known"] = QuestEngine.all_ids()
	# A find taken on a past day is gone: it is not kept.
	out["finds_taken"] = ZoneDepth.prune(finds_taken, GameClock.get_day_index())
	out["pools_drained"] = ZoneDepth.prune(pools_drained, GameClock.get_day_index())
	out["valves_shut"] = ZoneDepth.prune(valves_shut, GameClock.get_day_index())
	out["packs_wet"] = AquiferDepth.prune_packs_wet(packs_wet, GameClock.get_day_index())
	out["rooms_shored"] = ZoneDepth.prune(rooms_shored, GameClock.get_day_index())
	out["air_cleared"] = ZoneDepth.prune(air_cleared, GameClock.get_day_index())
	out["charges_safe"] = ZoneDepth.prune(charges_safe, GameClock.get_day_index())
	out["basalt_cleared"] = ZoneDepth.prune(basalt_cleared, GameClock.get_day_index())
	out["basalt_knocked"] = ZoneDepth.prune(basalt_knocked, GameClock.get_day_index())
	out["strays_caught"] = _strays_today()
	out["belt_finds_taken"] = PhobosDepth.prune(belt_finds_taken, GameClock.get_day_index())
	out["skip_day"] = Skipping.today(self).duplicate(true)
	if "star_night" in out and star_night.get("day") != GameClock.get_day_index():
		out.star_night = {}
	out["forage_taken"] = Forage.prune(forage_taken, GameClock.get_day_index())
	if out.has("crockery") and not crockery.is_empty() and crockery.day < GameClock.get_day_index():
		out.crockery.done = {}
	out["animals_met"] = meetings_today().duplicate(true)
	out["moon_finds_taken"] = PhobosDepth.prune(moon_finds_taken, GameClock.get_day_index())
	out["floaters_today"] = BeltHazards.prune(floaters_today, GameClock.get_day_index())
	out["_debris_judged"] = BeltHazards.prune_judged(_debris_judged, GameClock.get_day_index())
	out["phobos_finds_taken"] = _phobos_finds_today()
	out["hullabaloo_finds_taken"] = PhobosDepth.prune(hullabaloo_finds_taken, GameClock.get_day_index())
	out["deimos_cache"] = _deimos_cache_today()
	out["test_pod"] = _test_pod_today()
	out["deimos_crates_opened"] = _deimos_crates_today()
	out["olympus_markers"] = OlympusDepth.prune_markers(olympus_markers, GameClock.get_day_index())
	out["cold_since"] = _cold_in_caves()  # the stamps of whoever is in the caves: the rest are stale
	return out


## Why `data` can't load, or "" if it can. Changes nothing. `came` (a part, see
## FarmSync): `data` is a farm in play but for these variables, each with how many of its rows were there
## before. What looks at one variable alone then reads only what is new. `now` is `data`'s own clock in
## farm days, for a caller that looks before GameClock is set to it; null when there is none.
func farm_dict_problem(data: Dictionary, came: Dictionary = {}, now: Variant = null) -> String:
	if now != null and not ((now is int or now is float) and is_finite(now) and now >= 0):
		return UmbraMeters.line("bad_clock")
	for key: String in ["world_seed", "rng_state"]:
		if typeof(data.get(key)) != TYPE_INT:
			return "'%s' is missing or not an integer." % key
	if typeof(data.get("sensors")) != TYPE_DICTIONARY:
		return "'sensors' is missing or not a dictionary."
	for field: String in SAVED_FIELDS + SAVED_LATER if came.is_empty() else came.keys():
		if field in ["world_seed", "rng_state", "sensors"]:  # not saved by name: read on their own
			continue
		if not data.has(field):
			if field in SAVED_LATER:
				continue
			return "'%s' is missing." % field
		# put_farm cleans these fields individually.
		if field in ["dial_days", "substrate_stock", "tank_substrates", "barrel_state", "barrel_secret", "old_std_secret", "line_secret"]:
			continue
		var mine: Variant = get(field)
		var value: Variant = data[field]
		if typeof(value) != typeof(mine):
			return "'%s' has the wrong type." % field
		if came.get(field, 0) > 0:
			value = _rows_to_read(data, field, came)
		if typeof(value) == TYPE_FLOAT and not is_finite(value):
			return "'%s' is not a finite number." % field
		if _has_nan(value):
			return "'%s' holds a value that is not a number." % field
		if mine is Array:
			for entry: Variant in value:
				if typeof(entry) != (mine as Array).get_typed_builtin():
					return "'%s' has an entry of the wrong type." % field
	if data.has("beacons_placed") and LavaHub.placed_problem(data["beacons_placed"]) != "":
		return LavaHub.placed_problem(data["beacons_placed"])
	if data.has("finds_taken") and ZoneDepth.taken_problem(data["finds_taken"]) != "":
		return ZoneDepth.taken_problem(data["finds_taken"])
	if data.has("pools_drained") and AquiferDepth.drained_problem(data["pools_drained"]) != "":
		return AquiferDepth.drained_problem(data["pools_drained"])
	if data.has("valves_shut") and AquiferDepth.shut_problem(data["valves_shut"]) != "":
		return AquiferDepth.shut_problem(data["valves_shut"])
	if data.has("packs_wet") and AquiferDepth.packs_wet_problem(data["packs_wet"]) != "":
		return AquiferDepth.packs_wet_problem(data["packs_wet"])
	if data.has("rooms_shored") and MineDepth.shored_problem(data["rooms_shored"]) != "":
		return MineDepth.shored_problem(data["rooms_shored"])
	if data.has("air_cleared") and MineDepth.air_cleared_problem(data["air_cleared"]) != "":
		return MineDepth.air_cleared_problem(data["air_cleared"])
	if data.has("charges_safe") and MineDepth.charges_safe_problem(data["charges_safe"]) != "":
		return MineDepth.charges_safe_problem(data["charges_safe"])
	if data.has("basalt_cleared") and ZoneDepth.basalt_cleared_problem(data["basalt_cleared"]) != "":
		return ZoneDepth.basalt_cleared_problem(data["basalt_cleared"])
	if data.has("basalt_knocked") and ZoneDepth.basalt_knocked_problem(data["basalt_knocked"]) != "":
		return ZoneDepth.basalt_knocked_problem(data["basalt_knocked"])
	if data.has("olympus_markers") and OlympusDepth.markers_problem(data["olympus_markers"]) != "":
		return OlympusDepth.markers_problem(data["olympus_markers"])
	if data.has("mine_props") and MineDepth.props_problem(data["mine_props"]) != "":
		return MineDepth.props_problem(data["mine_props"])
	if data.has("mine_fans") and MineDepth.fans_problem(data["mine_fans"]) != "":
		return MineDepth.fans_problem(data["mine_fans"])
	if data.has("cold_since") and IceDepth.cold_problem(data["cold_since"]) != "":
		return IceDepth.cold_problem(data["cold_since"])
	if data.has("dose_state") and DoseRules.dose_problem(data["dose_state"]) != "":
		return DoseRules.dose_problem(data["dose_state"])
	if data.has("badge_dose") and DoseRules.badge_dose_problem(data["badge_dose"]) != "":
		return DoseRules.badge_dose_problem(data["badge_dose"])
	if data.has("tractor_job") and (not data["tractor_job"] is int or int(data["tractor_job"]) < 0 or int(data["tractor_job"]) > TRACTOR_JOB_DONE):
		return "'tractor_job' is out of range."
	if data.has("ice_cores_held") and (int(data["ice_cores_held"]) < 0 or int(data["ice_cores_held"]) > ICE_CORES_CAP):
		return "'ice_cores_held' is out of range."
	if data.has("deep_ice_cores_held") and (int(data["deep_ice_cores_held"]) < 0 or int(data["deep_ice_cores_held"]) > ICE_CORES_CAP):
		return "'deep_ice_cores_held' is out of range."
	if data.has("last_interlock_override_day") and int(data["last_interlock_override_day"]) < -1:
		return "'last_interlock_override_day' is out of range."
	if data.has("audit_held_day") and (typeof(data["audit_held_day"]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(data["audit_held_day"]))):
		return "'audit_held_day' is out of range."
	# No upper limit: the tiers are data, and DriftExposure.step() brings a tier past the last one back.
	if data.has("exposure_tier") and int(data["exposure_tier"]) < 0:
		return "'exposure_tier' is out of range."
	if data.has("exposure_calm_mornings") and int(data["exposure_calm_mornings"]) < 0:
		return "'exposure_calm_mornings' is out of range."
	if data.has("tagged_instruments"):
		if not data["tagged_instruments"] is Array:
			return "'tagged_instruments' is out of range."
		var seen_tags: Array[String] = []
		for tagged: Variant in data["tagged_instruments"]:
			if not tagged is String:
				return "'tagged_instruments' holds an instrument that does not exist."
			if seen_tags.has(tagged):
				return "'tagged_instruments' holds an instrument twice."
			seen_tags.append(tagged)
	if data.has("master_audit") or bool(data.get("master_audit_passed", false)):
		var ma_problem: String = master_audit_dict_problem(data.get("master_audit", {}), data.get("master_audit_passed", false))
		if ma_problem != "":
			return ma_problem
	if data.has("mine_gate_open") and not data["mine_gate_open"] is bool:
		return "'mine_gate_open' is not a yes or no."
	if data.has("pump_owned") and not data["pump_owned"] is bool:
		return "'pump_owned' is not a yes or no."
	if data.has("has_ice_studs") and not data["has_ice_studs"] is bool:
		return "'has_ice_studs' is not a yes or no."
	if data.has("camps_open") and Camp.open_problem(data["camps_open"]) != "":
		return Camp.open_problem(data["camps_open"])
	if data.has("camp_supplies") and Camp.supplies_problem(data["camp_supplies"]) != "":
		return Camp.supplies_problem(data["camp_supplies"])
	if data.has("lifts_repaired") and ZoneDepth.lifts_problem(data["lifts_repaired"]) != "":
		return ZoneDepth.lifts_problem(data["lifts_repaired"])
	if data.has("field_calibrations") and FieldCalibration.problem(data["field_calibrations"]) != "":
		return FieldCalibration.problem(data["field_calibrations"])
	if data.has("lab_sitter") and LabSitter.booking_problem(data["lab_sitter"]) != "":
		return LabSitter.booking_problem(data["lab_sitter"])
	if data.has("deepest_depth") and ZoneDepth.deepest_problem(data["deepest_depth"]) != "":
		return ZoneDepth.deepest_problem(data["deepest_depth"])
	var beacon_steps: String = LavaHub.steps_problem(QuestEngine.quests(), data.get("quest_state", {}), (data.get("beacons_placed", []) as Array).size())
	if beacon_steps != "":
		return beacon_steps
	if data.has("_spool_damaged") and data["_spool_damaged"].size() > data["_spool_species"].size():
		return "'_spool_damaged' has more entries than there are spools."
	for needs: Array in [["at_oirm", TYPE_INT], ["suspect_units", TYPE_INT], ["mined_fissures", TYPE_INT], ["lab_areas", TYPE_INT], ["lab_areas_paid", TYPE_INT], ["rejection_paid", TYPE_INT],
			["offence_counts", TYPE_INT], ["rover_uplinks", TYPE_BOOL], ["rover_transforms", TYPE_TRANSFORM3D]]:
		var values: Dictionary = data.get(needs[0], {})
		for key: Variant in values:
			if not (key is String or key is StringName) or not _fits(values[key], needs[1]):
				return "'%s' has an entry of the wrong type." % needs[0]
	var owners: Dictionary = data.get("rover_owners", {})
	if owners.size() > MAX_KNOWN_GUESTS + 1:
		return "'rover_owners' has too many rovers."
	var route_problem: String = RoverAutopilot.routes_problem(data.get("rover_routes", {}))
	if route_problem != "":
		return route_problem
	for field: String in ["rover_battery", "rover_fuel"]:
		var levels: Variant = data.get(field, {})
		if not levels is Dictionary or (levels as Dictionary).size() > MAX_KNOWN_GUESTS + 2:
			return "'%s' is not a short list of rovers." % field
		for rid: Variant in levels:
			var level: Variant = levels[rid]
			if not rid is String or rid == "" or (rid as String).length() > CoopSession.MAX_TEXT or not (level is float or level is int) or not is_finite(float(level)):
				return "'%s' has a bad entry." % field
	var clues: Variant = data.get("_fuel_clues", {})
	if not clues is Dictionary:
		return "'_fuel_clues' is not a list of tanks."
	for rid: Variant in clues:
		if not data.get("rover_fuel", {}).has(rid) or not clues[rid] is int or int(clues[rid]) < 1 or int(clues[rid]) > (FUEL_COUGH | FUEL_ZERO):
			return "'_fuel_clues' has a bad entry."
	for field: String in ["fuel_in_hand", "rover_cans"]:
		var cans: Variant = data.get(field, {})
		if not cans is Dictionary or (cans as Dictionary).size() > MAX_KNOWN_GUESTS + 2:
			return "'%s' is not a short list of cans." % field
		for id: Variant in cans:
			var liters: Variant = cans[id]
			if not id is String or id == "" or (id as String).length() > CoopSession.MAX_TEXT or (field == "rover_cans" and id == TUNNEL_ROVER) or not (liters is float or liters is int) or not is_finite(float(liters)) or float(liters) < 0.0 or float(liters) > RoverFuel.CAN_L:
				return "'%s' has a bad entry." % field
			if field == "fuel_in_hand" and liters == 0.0:
				return "'fuel_in_hand' has an empty can entry."
	if data.has("_fuel_kind_day"):
		var kindness: Variant = data["_fuel_kind_day"]
		if not kindness is Dictionary or (kindness as Dictionary).size() > MAX_KNOWN_GUESTS + 1:
			return "'_fuel_kind_day' is not a short list of players."
		for id: Variant in kindness:
			if not id is String or id == "" or (id as String).length() > CoopSession.MAX_TEXT or not kindness[id] is int or int(kindness[id]) < 0:
				return "'_fuel_kind_day' has a bad entry."
	var farm_fuel_problem: String = FarmFuel.saved_problem(data)
	if farm_fuel_problem != "":
		return farm_fuel_problem
	var seen_owners: Array[String] = []
	for rid: Variant in owners:
		var owner_id: Variant = owners[rid]
		if not rid is String or rid == "" or (rid as String).length() > CoopSession.MAX_TEXT or rid == TUNNEL_ROVER:
			return "'rover_owners' has a bad rover id."
		if not owner_id is String or owner_id == "" or (owner_id as String).length() > CoopSession.MAX_TEXT or owner_id == MANAGER_ID or owner_id in seen_owners:
			return "'rover_owners' has a bad owner."
		seen_owners.append(owner_id)
	for field: String in ["owned_standards", "_untraceable_since_cal"]:
		for key: Variant in data[field]:
			if not (key is String or key is StringName):
				return "'%s' has a key that is not text." % field
	for cell: Variant in data["tilled_cells"]:
		if not cell is Vector3i:
			return "'tilled_cells' has an entry that is not a cell."
	var dug_problem: String = Terrain.dug_problem(data.get("dug", {}))
	if dug_problem != "":
		return "'dug' %s" % dug_problem
	if not data.get("dug_paid", {}) is Dictionary:
		return "'dug_paid' is not a dictionary."
	for cell: Variant in data.get("dug_paid", {}):
		var paid: Variant = data["dug_paid"][cell]
		if not cell is Vector2i or not paid is int or not Terrain.can_dig(cell) or paid < 1 or paid > Terrain.MAX_DIG_STEPS:
			return "'dug_paid' has a cell that can't be dug like that."
	for cell: Variant in data.get("found_blocks", {}):
		if not cell is Vector2i or not data["found_blocks"][cell] is bool or not data["found_blocks"][cell] \
				or ReferenceBlock.at(data["world_seed"], cell).is_empty():
			return "'found_blocks' has a cell that holds no block."
	for cell: Variant in data.get("found_pockets", {}):
		if not cell is Vector2i or not data["found_pockets"][cell] is bool or not data["found_pockets"][cell] \
				or not Terrain.can_dig(cell):
			return "'found_pockets' has a cell that can't be dug."
	var regrow: String = OrePocket.regrow_problem(data.get("new_pockets", []), data.get("pocket_pending", {}), data.get("found_pockets", {}))
	if regrow != "":
		return regrow
	if data.get("stone", 0) < 0 or data.get("stone", 0) > StonePieces.MAX_STONE:
		return "'stone' is not a stock that can be held."
	var pieces_problem: String = StonePieces.pieces_problem(data.get("stone_pieces", {}))
	if pieces_problem != "":
		return "'stone_pieces' %s" % pieces_problem
	if data.has("structures"):
		var struct_problem: String = Structures.saved_problem(data["structures"])
		if struct_problem != "":
			return "'structures' %s" % struct_problem
	if Showpieces.saved_problem(data.get("showpieces", {})) != "":
		return "'showpieces' %s" % Showpieces.saved_problem(data["showpieces"])
	if StationGifts.saved_problem(data.get("station_gifts", {})) != "":
		return "'station_gifts' %s" % StationGifts.saved_problem(data["station_gifts"])
	if OwnMoon.saved_problem(data.get("own_moon", {})) != "":
		return "'own_moon' %s" % OwnMoon.saved_problem(data["own_moon"])
	if data.has("hullabaloo_state") and HullabalooCase.problem(data["hullabaloo_state"]) != "":
		return "'hullabaloo_state' %s" % HullabalooCase.problem(data["hullabaloo_state"])
	if Hullabaloo.saved_problem(data.get("hullabaloo_voucher", "")) != "":
		return "'hullabaloo_voucher' %s" % Hullabaloo.saved_problem(data["hullabaloo_voucher"])
	if not Lamps.valid(data.get("lamp_strings", {})):
		return "'lamp_strings' needs valid counts for each mender."
	if CurioCase.taken_problem(data.get("hullabaloo_finds_taken", {})) != "":
		return "'hullabaloo_finds_taken' %s" % CurioCase.taken_problem(data["hullabaloo_finds_taken"])
	if CurioCase.curios_problem(data.get("curios", {})) != "":
		return "'curios' %s" % CurioCase.curios_problem(data["curios"])
	if CurioCase.boasts_problem(data.get("boasts", {})) != "":
		return "'boasts' %s" % CurioCase.boasts_problem(data["boasts"])
	if data.has("house_state") and House.saved_problem(data["house_state"]) != "":
		return House.saved_problem(data["house_state"])
	var hits: Dictionary = data.get("boulder_hits", {})
	for boulder: Variant in hits:
		if not (boulder is String or boulder is StringName) or not StringName(boulder) in BOULDERS \
				or not hits[boulder] is int or hits[boulder] < 1 or hits[boulder] > BOULDER_HITS:
			return "'boulder_hits' has a boulder that can't be hit like that."
	for cell: Variant in data.get("pit_seep", {}):
		var level: Variant = data["pit_seep"][cell]
		if not cell is Vector2i or not Terrain.can_dig(cell) or not level is float or not is_finite(level):
			return "'pit_seep' has a cell that can't hold water."
	var liters: Variant = data.get("cistern_liters", CISTERN_CAPACITY_L)
	# Clean water from the plant (slice 390) may stand on top of the free refill.
	if not liters is float or liters < 0.0 or liters > CISTERN_CAPACITY_L + WaterPlant.TOP_UP_MAX_L:
		return "'cistern_liters' is out of range."
	var zone: Variant = data.get("rover_zone", "")
	if zone is String and zone != "" and (not ZoneData.is_playable(StringName(zone)) or Shuttle.is_away_place(zone)):
		return "'rover_zone' is not a zone with a scene."
	if data.has("rover_epoch") and data["rover_epoch"] is int and data["rover_epoch"] < 0:
		return "'rover_epoch' is out of range."
	var depth: Variant = data.get("rover_depth", 0)
	if depth is int and (depth < 0 or depth > ZoneDepth.max_depth_of(str(data.get("rover_zone", TUNNELS_ZONE)))):
		return "'rover_depth' is out of range."
	if depth is int and depth > 0 and not data.get("rover_zone", "") in [TUNNELS_ZONE, AquiferDepth.ZONE, MineDepth.ZONE, IceDepth.ZONE, VallesDepth.ZONE, OlympusDepth.ZONE, PolarDepth.ZONE]:
		return "'rover_depth' is set for a rover that is not in a zone with depths."
	if data.has("rover_lent") and not data["rover_lent"] is bool:
		return "'rover_lent' is not a yes or no."
	if data.get("rover_lent", false) and data.get("rover_zone", "") == "":
		return "'rover_lent' is set for a rover that is on the farm."
	if data.has("rover_lent_from"):
		if not data["rover_lent_from"] is String:
			return "'rover_lent_from' is not a rover id."
		var lent_from: String = data["rover_lent_from"]
		var raw_owners: Variant = data.get("rover_owners", {})
		var raw_poses: Variant = data.get("rover_transforms", {})
		if not raw_owners is Dictionary or not raw_poses is Dictionary:
			return "'rover_owners' or 'rover_transforms' is not a list of rovers."
		var known_owners: Dictionary = raw_owners
		var known_poses: Dictionary = raw_poses
		var known: bool = lent_from == ROVER or known_owners.has(lent_from) or known_poses.has(lent_from)
		if lent_from != "" and (lent_from == TUNNEL_ROVER or not known):
			return "'rover_lent_from' is not a known farm rover."
		# Without rover_lent the load works it out from the zone, and the id with it (put_farm).
		if data.has("rover_lent") and data["rover_lent"] != (lent_from != ""):
			return "'rover_lent_from' does not match 'rover_lent'."
	var trips: Variant = data.get("shuttle_trips", {})
	if trips is Dictionary:
		for who: Variant in trips:
			if not who is String or who == "" or Shuttle.trip_shape_problem(trips[who]) != "":
				return "'shuttle_trips' has a trip that is not one."
	var seen_zones: Array[String] = []
	for zone_id: Variant in data.get("zones_unlocked", []):
		if not zone_id is String or not ZoneData.is_playable(StringName(zone_id)) or Shuttle.is_away_place(zone_id):
			return "'zones_unlocked' holds a zone that does not exist."
		if seen_zones.has(zone_id):
			return "'zones_unlocked' holds a zone twice."
		seen_zones.append(zone_id)
	# Saves before zones say it as a yes or no.
	if not data.get("rover_in_tunnels", false) is bool:
		return "'rover_in_tunnels' is not a yes or no."
	if data.get("sentinel_days_unseen", 0) < 0 or data.get("sentinel_days_unseen", 0) > SENTINEL_DAYS_MAX:
		return "'sentinel_days_unseen' is out of range."
	if data.get("sentinel_out", false) and data.get("enclosures", {}).has(String(SENTINEL)):
		return "'sentinel_out' is set for a caught Sentinel."
	var lost_day: Variant = data.get("vent_spider_lost_day", 0)
	if not lost_day is int or lost_day < 0 or lost_day > BELT_SPIDER_DAY_MAX:  # a day, as belt_spider_day is
		return "'vent_spider_lost_day' is out of range."
	var tanks: Dictionary = data.get("enclosures", {})
	for id: Variant in tanks:
		if not id is String or not StringName(id) in CATCHABLE or not _is_tank(tanks[id]):
			return "'enclosures' has an entry that is not a caught tarantula."
	var stray_problem: String = _stray_problem(data.get("strays_caught", {}), data.get("enclosure_origins", {}), tanks)
	if stray_problem != "":
		return stray_problem
	if data.has("pairing_state"):
		var kept: Array[String] = [str(data["dome_species_id"])]
		kept.append_array(tanks.keys())
		var pairing_problem: String = Pairing.problem(data["pairing_state"], kept)
		if pairing_problem != "":
			return pairing_problem
	if data.has("last_molts"):
		var molts_problem: String = Molts.problem(data["last_molts"])
		if molts_problem != "":
			return molts_problem
	if data.has("line_state") and SpiderLine.problem(data["line_state"]) != "":
		return SpiderLine.problem(data["line_state"])
	if data.has("spider_care") and SpiderCare.problem(data["spider_care"]) != "":
		return SpiderCare.problem(data["spider_care"])
	if data.has("prestige_cell_owned") and not data["prestige_cell_owned"] is bool:
		return "'prestige_cell_owned' is not a yes or no."
	if data.has("larder_state") and larder_dict_problem(data["larder_state"]) != "":
		return larder_dict_problem(data["larder_state"])
	if data.has("maybe_state"):
		var maybe_problem := MaybeCase.problem(data["maybe_state"])
		if maybe_problem != "":
			return maybe_problem
	if data.has("maybe_ending"):
		var ending_problem := MaybeCase.ending_save_problem(data["maybe_ending"], data.get("maybe_state", MaybeCase.clean()))
		if ending_problem != "":
			return ending_problem
	if data.has("hygro_state") and HygrometerCase.problem(data["hygro_state"]) != "":
		return HygrometerCase.problem(data["hygro_state"])
	if data.has("hygro_secret") and HygrometerCase.secret_problem(data["hygro_secret"]) != "":
		return HygrometerCase.secret_problem(data["hygro_secret"])
	if data.has("survey_state") and SurveyCase.problem(data["survey_state"]) != "":
		return SurveyCase.problem(data["survey_state"])
	if data.has("survey_secret") and SurveyCase.secret_problem(data["survey_secret"]) != "":
		return SurveyCase.secret_problem(data["survey_secret"])
	if data.has("second_state") and SecondCase.problem(data["second_state"]) != "":
		return SecondCase.problem(data["second_state"])
	if data.has("second_secret") and SecondCase.secret_problem(data["second_secret"]) != "":
		return SecondCase.secret_problem(data["second_secret"])
	if data.has("claim_state") and ClaimCase.problem(data["claim_state"]) != "":
		return ClaimCase.problem(data["claim_state"])
	if data.has("claim_secret") and ClaimCase.secret_problem(data["claim_secret"]) != "":
		return ClaimCase.secret_problem(data["claim_secret"])
	if data.has("well_state") and WellRig.problem(data["well_state"]) != "":
		return WellRig.problem(data["well_state"])
	if data.has("well_secret") and WellRig.secret_problem(data["well_secret"]) != "":
		return WellRig.secret_problem(data["well_secret"])
	var run_problem: String = MarmaladeRun.save_problem(data)
	if run_problem != "":
		return run_problem
	if data.has("door_state") and DoorGrease.problem(data["door_state"]) != "":
		return DoorGrease.problem(data["door_state"])
	if data.has("transfer_state") and TransferCase.problem(data["transfer_state"]) != "":
		return TransferCase.problem(data["transfer_state"])
	if data.has("credential_state") and FormC1.problem(data["credential_state"], data.get("robots", {})) != "":
		return FormC1.problem(data["credential_state"], data.get("robots", {}))
	if data.has("credential_secret") and FormC1.secret_problem(data["credential_secret"]) != "":
		return FormC1.secret_problem(data["credential_secret"])
	if data.has("coffee_book") and CoffeeOrders.book_problem(data["coffee_book"]) != "":
		return CoffeeOrders.book_problem(data["coffee_book"])
	if data.has("certainty_state") and CertaintyCase.problem(data["certainty_state"]) != "":
		return CertaintyCase.problem(data["certainty_state"])
	if ChetErrands.trip_problem(data) != "":
		return ChetErrands.trip_problem(data)
	if data.has("door_secret") and DoorGrease.secret_problem(data["door_secret"]) != "":
		return DoorGrease.secret_problem(data["door_secret"])
	if data.has("groundfall_state") and GroundfallCase.problem(data["groundfall_state"]) != "":
		return GroundfallCase.problem(data["groundfall_state"])
	if data.has("sticks_state") and SticksCase.problem(data["sticks_state"]) != "":
		return SticksCase.problem(data["sticks_state"])
	if data.has("quiet_state") and QuietCase.problem(data["quiet_state"]) != "":
		return QuietCase.problem(data["quiet_state"])
	if data.has("river_state") and RiverPump.problem(data["river_state"]) != "":
		return RiverPump.problem(data["river_state"])
	if data.has("river_secret") and RiverPump.secret_problem(data["river_secret"]) != "":
		return RiverPump.secret_problem(data["river_secret"])
	if data.has("downstream_state") and DownstreamCase.problem(data["downstream_state"]) != "":
		return DownstreamCase.problem(data["downstream_state"])
	if data.has("pucker_state") and PuckerCase.problem(data["pucker_state"]) != "":
		return PuckerCase.problem(data["pucker_state"])
	if data.has("burrow_end_state") and BurrowCase.problem(data["burrow_end_state"]) != "":
		return BurrowCase.problem(data["burrow_end_state"])
	if data.has("elevator_state") and ElevatorCase.problem(data["elevator_state"]) != "":
		return ElevatorCase.problem(data["elevator_state"])
	# Slice 560
	var umbra_now: float = maxf(GameClock.elapsed_days, 0.0) if now == null else float(now)
	var umbra_problem: String = UmbraCase.problem(data["umbra_state"], umbra_now) if data.has("umbra_state") else ""
	if umbra_problem != "":
		return umbra_problem
	if data.has("side_state"):
		var side_problem: String = SideCase.problem(data["side_state"], null if now is float and is_nan(now) else now)
		if side_problem != "":
			return side_problem
	if data.has("short_state") and ShortCase.problem(data["short_state"]) != "":
		return ShortCase.problem(data["short_state"])
	if data.has("old_std_state") and OldStandards.problem(data["old_std_state"]) != "":
		return OldStandards.problem(data["old_std_state"])
	if data.has("chet_state") and ChetCase.problem(data["chet_state"]) != "":
		return ChetCase.problem(data["chet_state"])
	if data.has("chet_secret") and ChetCase.secret_problem(data["chet_secret"]) != "":
		return ChetCase.secret_problem(data["chet_secret"])
	if data.has("hut_state") and HutCase.problem(data["hut_state"]) != "":
		return HutCase.problem(data["hut_state"])
	if data.has("hut_secret") and HutCase.secret_problem(data["hut_secret"]) != "":
		return HutCase.secret_problem(data["hut_secret"])
	if data.has("recal_state") and RecoveryChain.problem(data["recal_state"]) != "":
		return RecoveryChain.problem(data["recal_state"])
	var spider_day: Variant = data.get("belt_spider_day", 0)
	if not spider_day is int or spider_day < 0 or spider_day > BELT_SPIDER_DAY_MAX:
		return "'belt_spider_day' is not a day."
	var belt_weigh: Variant = data.get("belt_weigh_day", -1)
	if not belt_weigh is int or belt_weigh < -1 or belt_weigh > BELT_SPIDER_DAY_MAX:
		return "'belt_weigh_day' is not a day."
	var belt_finds_problem: String = BeltDepth.taken_problem(data.get("belt_finds_taken", {}))
	if belt_finds_problem != "":
		return belt_finds_problem
	if not Bottles.valid(data.get("bottle_post", {}), data.get("guest_ids", {}).values()):
		return "Invalid bottle_post."
	if not Skipping.valid_day(data.get("skip_day", {})) or not Skipping.valid_records(data.get("skip_records", {})):
		return "Invalid skip_day or skip_records."
	if not Gnats.valid(data.get("gnat_books", {}), data.get("gnat_total", 0), data.get("guest_ids", {})):
		return "The glow gnat record is damaged."
	if not Kites.valid(data.get("kite_books", {}), data.get("kite_best", {})):
		return "Bad kite book."
	if StarPictures.problem(data) != "":
		return StarPictures.BAD
	if not Crockery.valid(data.get("crockery", {}), data.world_seed, [HOST_PLAYER_ID] + data.get("guest_ids", {}).values()):
		return "Bad crockery record."
	if not Chimes.valid(data.get("chimes", {}), data.get("guest_ids", {})):
		return "Invalid chimes record."
	if not StrayCases.valid(data.get("stray_cases", {}), data.get("guest_ids", {})):
		return "Invalid stray_cases record."
	if not FalseWeight.valid(data.get("false_weights", {})):
		return "Invalid false_weights record."
	var survey_problem := SurveyNails.problem(data.get("survey_rows", {}), data.get("survey_total", 0),
		[HOST_PLAYER_ID] + (data.get("guest_ids", {}) as Dictionary).values())
	if survey_problem != "":
		return survey_problem
	var forage_problem: String = Forage.taken_problem(data.get("forage_taken", {}))
	if forage_problem != "":
		return forage_problem
	var lists_problem: String = Forage.lists_problem(data.get("shopping_lists", []))
	if lists_problem != "":
		return lists_problem
	var meeting_problem := Meetings.record_problem(data.get("animals_met", {}))
	if meeting_problem != "":
		return meeting_problem
	var moon_finds_problem: String = MoonDepth.taken_problem(data.get("moon_finds_taken", {}))
	if moon_finds_problem != "":
		return moon_finds_problem
	var floaters_problem: String = BeltHazards.floaters_problem(data.get("floaters_today", {}))
	if floaters_problem != "":
		return floaters_problem
	var judged_problem: String = BeltHazards.judged_problem(data.get("_debris_judged", {}), MAX_KNOWN_GUESTS + 1)
	if judged_problem != "":
		return judged_problem
	var collectibles: Variant = data.get("walk_collectibles", {})
	if not collectibles is Dictionary or (collectibles as Dictionary).size() > WalkAreaState.COLLECTIBLES_MAX:
		return "'walk_collectibles' is not a small dictionary."
	for item: Variant in collectibles:
		if not item is String or not WalkAreaState.is_count(collectibles[item]):
			return "Invalid walk collectible."
	if data.has("player_pets"):
		var pet_problem := Pets.saved_problem(data["player_pets"])
		if pet_problem != "":
			return pet_problem
	if SpecialPets.saved_problem(data.get("show_tarantulas", {})) != "":
		return "'show_tarantulas' %s" % SpecialPets.saved_problem(data["show_tarantulas"])
	if data.has("odd_socks") and not AiringCupboard.valid(data.odd_socks, data.world_seed, floori(umbra_now)):
		return AiringCupboard.line("bad_book")
	if data.has("walk_areas") and WalkAreaState.saved_problem(data["walk_areas"]) != "":
		return WalkAreaState.saved_problem(data["walk_areas"])
	var greens: Dictionary = data.get("walk_areas", {}).get(ColonyRuin.UPPER_ID, {}).get("node_taken_days", {})
	for plant: String in greens:
		if greens[plant] > floori(umbra_now):
			return "Invalid greenhouse harvest record."
	for problem: String in [FabRules.saved_problem(data), MechRules.saved_problem(data), HydroRules.saved_problem(data), TradeRules.saved_problem(data), ProspectRules.saved_problem(data)]:
		if problem != "":
			return problem
	if data.has("walk_collectibles") and WalkAreaState.items_problem(data["walk_collectibles"]) != "":
		return WalkAreaState.items_problem(data["walk_collectibles"])
	if data.has("decor_found") and WalkPuzzles.decor_problem(data["decor_found"]) != "":
		return WalkPuzzles.decor_problem(data["decor_found"])
	if data.has("recipes_known") and Cooking.known_problem(data["recipes_known"]) != "":
		return Cooking.known_problem(data["recipes_known"])
	if data.has("dishes_held") and Cooking.dishes_problem(data["dishes_held"]) != "":
		return Cooking.dishes_problem(data["dishes_held"])
	var phobos_finds_problem: String = PhobosDepth.taken_problem(data.get("phobos_finds_taken", {}))
	if phobos_finds_problem != "":
		return phobos_finds_problem
	var pod_problem: String = _test_pod_problem(data.get("test_pod", {}))
	if pod_problem != "":
		return pod_problem
	var cache_problem: String = _deimos_cache_problem(data.get("deimos_cache", {}))
	if cache_problem != "":
		return cache_problem
	var deimos_crates_problem: String = DeimosDepth.opened_problem(data.get("deimos_crates_opened", {}))
	if deimos_crates_problem != "":
		return deimos_crates_problem
	if not _optional_fields(data["lab_build"], ["kind", "discipline"], ["size", "done_day"]):
		return "'lab_build' has a field of the wrong type."
	for list: String in ["job_board", "active_jobs"]:
		for job: Dictionary in data[list]:
			if not _optional_fields(job, ["id", "customer", "item", "discipline", "area", "min_band", QUEST_JOB],
					["pay", "min_tier", "bench_minutes", "due_in_days", "accepted_day", "flat_cut_pct"]):
				return "'%s' has a field of the wrong type." % list
	# Only a job a quest handed out has these two, and such a job is never on
	# the board. A quest has one job out at a time.
	for offer: Dictionary in data["job_board"]:
		if offer.has(QUEST_JOB) or offer.has("flat_cut_pct"):
			return "'job_board' has a quest's job."
	var quests_with_a_job: Array[String] = []
	for job: Dictionary in data["active_jobs"]:
		var from_quest: String = str(job.get(QUEST_JOB, ""))
		if from_quest == "":
			continue
		if from_quest in quests_with_a_job:
			return "'active_jobs' has two jobs from one quest."
		quests_with_a_job.append(from_quest)
	for entry: Dictionary in data["harvest_bin"]:
		if entry.has("gift_id"):
			if not _has_fields(entry, ["gift_id"], ["gift_price"]) or not _optional_fields(entry, ["group_id"], []):
				return "'harvest_bin' has a gift entry with a field missing or of the wrong type."
		else:
			if not _has_fields(entry, ["crop_id"], []):
				return "'harvest_bin' has an entry with a field missing."
			if not _optional_fields(entry, [], ["advance"]):
				return "'harvest_bin' has a field of the wrong type."
			if not entry.get("square", false) is bool:
				return "'harvest_bin' has a bad square flag."
			if not entry.get("zone", false) is bool:
				return "'harvest_bin' has a bad zone flag."
	for cell: Variant in data["plantings"]:
		if not cell is Vector3i or not _has_fields(data["plantings"][cell], ["crop_id"], ["days_grown", "out_of_band_days", "setpoint"]) or not _optional_fields(data["plantings"][cell], [], ["advance", "planted_day", "planted_at"]):
			return "'plantings' has an entry that is not a planted cell."
	for needs: Array in [["active_jobs", ["job_id"], ["due_day"]], ["oirm_trips", ["standard_id"], ["sent_day", "return_day"]],
			["cal_log", ["instrument_id", "standard_id", "result"], ["day", "as_found", "as_left", "mpe", "acceptance_limit", "due_day"]],
			["certificate_log", ["id", "standard_id"], ["day", "due_day", "expanded_uncertainty", "k"]]]:
		for entry: Dictionary in _rows_to_read(data, needs[0], came):
			if not _has_fields(entry, needs[1], needs[2]):
				return "'%s' has an entry with a field missing." % needs[0]
	for trip: Dictionary in data["oirm_trips"]:
		if trip.has("sample_kind") and not trip["sample_kind"] is String:
			return "'oirm_trips' has a bad sample_kind."
		if trip.has("returned") and not trip["returned"] is bool:
			return "'oirm_trips' has a bad returned flag."
		if trip.has("recal") and not trip["recal"] is bool:
			return "'oirm_trips' has a bad recal flag."
	for record: Dictionary in _rows_to_read(data, "cal_log", came):
		if not record.get("as_found_in_tolerance") is bool or not record.get("traceable", true) is bool or not record.get("performed_by", "") is String or not record.get("standard_problem", "") is String:
			return "'cal_log' has an entry with a field missing."
		if record.has("performed_name") and not (record["performed_name"] is String and (record["performed_name"] as String).length() <= 64):
			return "'cal_log' has a bad performed_name."
		if record.has("cal_initials") and not record["cal_initials"] is String:
			return "'cal_log' has a bad cal_initials."
		if record.has("signed_by") and not record["signed_by"] is String:
			return "'cal_log' has a bad signed_by."
		if record.has("grade") and not (record["grade"] is String and record["grade"] in MinigameScore.grade_names()):
			return "'cal_log' has a bad grade."
		if record.has("half_run") and not record["half_run"] is bool:
			return "'cal_log' has a bad half_run."
	for cert: Dictionary in data["certificate_log"]:
		if not _optional_fields(cert, ["issuer", "cal_initials", "cert_title"], []):
			return "'certificate_log' has a field of the wrong type."
		if cert.has("grade") and not (cert["grade"] is String and cert["grade"] in MinigameScore.grade_names()):
			return "'certificate_log' has a bad grade."
		if cert.has("gold_border") and not cert["gold_border"] is bool:
			return "'certificate_log' has a bad gold_border."
		if cert.has("returned_to_spec") and not cert["returned_to_spec"] is int:
			return "'certificate_log' has a bad returned_to_spec."
		# A maker's certificate has no as-found; an in-house one names its reference.
		if not cert.has("as_found") or not (cert["as_found"] == null or cert["as_found"] is float or cert["as_found"] is int) or not cert.get("as_found_in_tolerance") is bool or (cert.has("reference_id") and not _has_fields(cert, ["reference_id", "reference_certificate"], [])):
			return "'certificate_log' has an entry with a field missing."
	for report: Dictionary in _rows_to_read(data, "audit_log", came):
		var report_problem: String = _audit_problem(report)
		if report_problem != "":
			return "'audit_log' has an entry with a bad %s." % report_problem
	for player: Variant in data.get("player_skill_xp", {}):
		var own: Variant = data["player_skill_xp"][player]
		if not player is String or typeof(own) != TYPE_DICTIONARY or not _holds_only_ints(own):
			return "'player_skill_xp' has a player whose XP is not whole numbers."
	if data.get("next_player_number", 2) < 2:
		return "'next_player_number' is below 2."
	var guests: Dictionary = data.get("guest_ids", {})
	if not EchoHoles.valid(data.get("echo_charts", {}), data.get("echo_total", 0), guests.values()):
		return "The echo charts are damaged."
	if not PracticeSlab.valid(data.get("slab_climbs", {}), data.get("slab_total", 0), guests.values()):
		return "The practice slab record is damaged."
	for key: Variant in guests:
		if not key is String or not guests[key] is String or guests.values().count(guests[key]) > 1:
			return "'guest_ids' has an entry that is not a player."
		var number: int = (guests[key] as String).trim_prefix("player_").to_int()
		if guests[key] != "player_%d" % number or number < 2 or number >= data.get("next_player_number", 2):
			return "'guest_ids' has an entry that is not a player."
	if not SuitPatches.valid(data.get("suit_rows", {}), data.get("suits_mended", 0), [HOST_PLAYER_ID] + guests.values()):
		return "Invalid suit_rows or suits_mended."
	if not _holds_only_ints(data.get("farm_skill_xp", {})):
		return "'farm_skill_xp' has XP that is not a whole number."
	if not data.get("skill_curve", SKILL_CURVE) in KNOWN_CURVES:
		return "'skill_curve' is not a curve this game knows."
	if data.get("lab_xp", 0) < 0 or data.get("lab_xp", 0) > MOST_SKILL_XP:
		return "'lab_xp' is not XP a lab can have."
	var floors: Dictionary = data.get("skill_effect_floor", {})
	for owner_id: Variant in floors:
		if not owner_id is String or typeof(floors[owner_id]) != TYPE_DICTIONARY:
			return "'skill_effect_floor' has an entry that is not a player's or the farm's."
		for skill: Variant in floors[owner_id]:
			var share: Variant = floors[owner_id][skill]
			if not skill is String or not share is float or share < 0.0 or share > 1.0:
				return "'skill_effect_floor' has a share that is not from 0 to 1."
	var fishing_problem: String = Fishing.saved_problem(data)
	if fishing_problem != "":
		return fishing_problem
	var npc_problem: String = NpcMoods.moods_problem(data.get("npc_moods", {}))
	if npc_problem == "":
		npc_problem = NpcMoods.bonds_problem(data.get("npc_bonds", {}))
	if npc_problem != "":
		return npc_problem
	var talks: Dictionary = data.get("_talked_on", {})
	for player: Variant in talks:
		if not player is String or not QuestEngine._text_to_counts(talks[player]):
			return "Invalid NPC talk history."
	var built: Dictionary = data.get("_built_paid", {})
	for player: Variant in built:
		if not player is String or not QuestEngine._text_to_counts(built[player]):
			return "Invalid Building XP history."
	for field: String in ["_drive_m_left", "_walk_m_left"]:
		var distances: Dictionary = data.get(field, {})
		for player: Variant in distances:
			if not player is String or not distances[player] is float or not is_finite(distances[player]) or distances[player] < 0.0:
				return "Invalid distance in %s." % field
	var counts: Dictionary = data.get("action_counts", {})
	for player: Variant in counts:
		if not player is String or typeof(counts[player]) != TYPE_DICTIONARY:
			return "'action_counts' has an entry that is not a player's."
		for source: Variant in counts[player]:
			var done: Variant = counts[player][source]
			if not source is String or typeof(done) != TYPE_DICTIONARY or done.size() != 2 \
					or not done.get("count") is int or not done.get("xp") is int or done["count"] < 0 or done["xp"] < 0:
				return "'action_counts' has a count that is not whole numbers."
	var quest_problem: String = QuestEngine.state_problem(data.get("quest_state", {}))
	if quest_problem == "":
		quest_problem = LoudCase.steps_problem(data.get("hullabaloo_state", {}), data.get("quest_state", {}))
	if quest_problem == "":
		quest_problem = KnobCase.steps_problem(data.get("hullabaloo_state", {}), data.get("quest_state", {}))
	if quest_problem == "":
		quest_problem = BreakfastCase.problem(data.get("breakfast_stage", ""), data.get("quest_state", {}))
	if quest_problem == "":
		quest_problem = QuestEngine.points_problem(data.get("quest_points", {}))
	if quest_problem == "":
		quest_problem = xp_certificates_problem(data.get("xp_certificates", {}), data.get("xp_certificates_given", 0))
	if quest_problem == "" and not QuestEngine._text_to_counts(data.get("crops_sold_in_spec", {})):
		quest_problem = "'crops_sold_in_spec' has a count that is not a whole number."
	if quest_problem == "" and not QuestEngine._text_to_counts(data.get("survey_weighings", {})):
		quest_problem = "'survey_weighings' has a count that is not a whole number."
	var weighed_day: Variant = data.get("animal_weighed_day", -1)
	if quest_problem == "" and (not weighed_day is int or int(weighed_day) < -1):
		quest_problem = "'animal_weighed_day' is not a valid day index."
	if quest_problem == "":
		quest_problem = QuestEngine.player_state_problem(data.get("player_quest_state", {}))
	if quest_problem == "":
		quest_problem = xp_certificates_spent_problem(data.get("xp_certificates_spent", {}))
	if quest_problem == "":
		quest_problem = one_use_problem(data.get("one_use_held", {}))
	if quest_problem != "":
		return quest_problem
	var loadouts: Variant = data.get("player_loadouts", {})
	if (loadouts as Dictionary).size() > MAX_KNOWN_GUESTS + 1:
		return "'player_loadouts' has too many players."
	for who: Variant in loadouts:
		var loadout_problem: String = Loadout.entry_problem(loadouts[who]) if who is String else "a player that is not text"
		if loadout_problem != "":
			return "'player_loadouts' has %s." % loadout_problem
	if data.get("wheel_meters", 0.0) < 0.0:
		return "'wheel_meters' is not a distance driven."
	var kept: Array = data.get("lab_gates_kept", [])
	if kept.size() > MAX_KEPT_GATES:
		return "'lab_gates_kept' has too many entries."
	for gate: String in kept:
		if gate == "" or kept.count(gate) != 1:
			return "'lab_gates_kept' has an entry that is not one gate."
	var robot_problem: String = _robots_dict_problem(data.get("robots", {}), (data["cal_log"] as Array).size() if data.get("cal_log") is Array else 0)
	if robot_problem == "":
		robot_problem = JigProposal.table_problem(data.get("robot_proposals", {}), data.get("robots", {}), data["sensors"])
	if robot_problem != "":
		return robot_problem
	var robot_sensors: Array[String] = _robot_sensor_ids(data.get("robots", {}))
	var probe: DriftingSensor = DriftingSensor.new()  # one for all: making each from the data takes most of the time
	for id: Variant in data["sensors"]:
		if not (id is String or id is StringName):
			return "'sensors' has a key that is not text."
		var state: Variant = data["sensors"][id]
		if typeof(state) != TYPE_DICTIONARY:
			return "Sensor '%s' is not a dictionary." % id
		for key: Variant in state:
			if typeof(state[key]) == TYPE_FLOAT and not is_finite(state[key]):
				return "Sensor '%s' has a '%s' that is not a finite number." % [id, key]
		# Instruments no longer in the data are skipped on load, not refused.
		probe.instrument_id = str(id)
		probe.first_grade = sensors[id].first_grade if sensors.has(id) else ""
		if (sensors.has(str(id)) or str(id) in robot_sensors) and not probe.apply_dict(state):
			return "Sensor '%s' can't load." % id
	for id: String in data.get("tagged_instruments", []):
		# As above: an instrument no longer in the data still has its sensor in the save.
		if not (sensors.has(id) or id in robot_sensors or data["sensors"].has(id)):
			return "'tagged_instruments' holds an instrument that does not exist."
	return ""


## The rows of a log that are new in `data`: all of them, or for a part (farm_dict_problem()) those that came.
static func _rows_to_read(data: Dictionary, log: String, came: Dictionary) -> Array:
	if came.is_empty():
		return data[log]
	return (data[log] as Array).slice(came[log]) if came.has(log) else []


## Whether a saved record has these texts and numbers.
static func _has_fields(record: Variant, texts: Array, numbers: Array) -> bool:
	return record is Dictionary and texts.all(func(key: String) -> bool: return record.get(key) is String) and numbers.all(
		func(key: String) -> bool: return record.get(key) is int or record.get(key) is float)


## What a screen would read from this audit and couldn't, or "".
static func _audit_problem(report: Dictionary) -> String:
	for key: String in ["day", "total_fine", "phone_count"]:
		if not (report.get(key, 0) is int or report.get(key, 0) is float):
			return key
	if report.has("gold_border") and not report["gold_border"] is bool:
		return "gold_border"
	for pair: Array in [["lines", "instrument_id"], ["interlocks", "robot_id"]]:
		var entries: Variant = report.get(pair[0], [])
		if not entries is Array:
			return pair[0]
		for entry: Variant in entries:
			if not entry is Dictionary or typeof(entry.get(pair[1])) != TYPE_STRING:
				return pair[0]
	if report.has("tire_check"):
		var tire: Variant = report["tire_check"]
		if not _has_fields(tire, [], ["offset_kpa", "limit_kpa", "fine"]) or not tire.get("violation") is bool:
			return "tire_check"
	return ""


static func _holds_only_ints(values: Dictionary) -> bool:
	return values.keys().all(func(key: Variant) -> bool: return key is String or key is StringName) and values.values().all(
		func(value: Variant) -> bool: return value is int)


## Whether a value has this type. A number may be whole or not.
static func _fits(value: Variant, type: int) -> bool:
	return typeof(value) == type or (type == TYPE_INT and value is float)


## Whether those of these texts and numbers a record has are such. Missing ones are read as their defaults.
static func _optional_fields(record: Dictionary, texts: Array, numbers: Array) -> bool:
	return texts.all(func(key: String) -> bool: return _fits(record.get(key, ""), TYPE_STRING)) and numbers.all(
		func(key: String) -> bool: return _fits(record.get(key, 0), TYPE_INT))


static func _has_nan(value: Variant) -> bool:
	if value is float:
		return is_nan(value)
	if value is Dictionary:
		return (value as Dictionary).values().any(_has_nan)
	if value is Array:
		return (value as Array).any(_has_nan)
	return false


## Why a save's strays_caught and enclosure_origins can't load, or "".
static func _stray_problem(strays: Variant, origins: Variant, tanks: Dictionary) -> String:
	if not strays is Dictionary or not origins is Dictionary:
		return "'strays_caught' and 'enclosure_origins' must be dictionaries."
	if not (strays as Dictionary).is_empty():
		var day: Variant = (strays as Dictionary).get("day")
		var ids: Variant = (strays as Dictionary).get("ids")
		if (strays as Dictionary).size() != 2 or not day is int or day < 0 or not ids is Array:
			return "'strays_caught' is not a day and its caught strays."
		for stray: Variant in ids:
			if not stray is int or stray < 0 or stray >= PhobosServiceTunnel.STRAY_SPOTS.size() or (ids as Array).count(stray) != 1:
				return "'strays_caught' holds a stray that is not one."
	for id: Variant in origins:
		var ok_station: bool = id is String and id == String(RUNNER) and origins[id] is String and origins[id] == STATION_ORIGIN
		var ok_cache: bool = id is String and StringName(id) in DEIMOS_CACHE_SPECIES and origins[id] is String and origins[id] == CACHE_ORIGIN
		var ok_pod: bool = id is String and StringName(id) == TEST_POD_SPECIES and origins[id] is String and origins[id] == TEST_POD_ORIGIN
		var ok_belt: bool = id is String and StringName(id) == BELT_MORPH and origins[id] is String and origins[id] == BELT_ORIGIN
		var ok_prestige: bool = id is String and StringName(id) == PRESTIGE_MORPH and origins[id] is String and origins[id] == PRESTIGE_ORIGIN
		var ok_orin: bool = id is String and id == TERRACOTTA_KNEE and origins[id] is String and origins[id] == ORIN_ORIGIN
		var ok_kestrel: bool = id is String and DataManager.has_record(ECONOMY_TABLE, StringName(id), "kestrel_spiders") and origins[id] is String and origins[id] == KESTREL_ORIGIN
		if not (ok_station or ok_cache or ok_pod or ok_belt or ok_prestige or ok_orin or ok_kestrel) or not tanks.has(id):
			return "'enclosure_origins' has an entry that is not a caught tarantula's origin."
	return ""


## Why a save's deimos_cache can't load, or "".
static func _deimos_cache_problem(cache: Variant, field: String = "deimos_cache") -> String:
	if not cache is Dictionary:
		return "'%s' must be a dictionary." % field
	var dict: Dictionary = cache as Dictionary
	for key: Variant in dict:
		if not key in ["day", "opened", "fallback_paid"]:
			return "'%s' has an unknown field." % field
	var has_day: bool = dict.has("day")
	var has_opened: bool = dict.has("opened")
	if has_day != has_opened:
		return "'%s' is not a day and its opened state." % field
	if has_day:
		var day: Variant = dict.get("day")
		var opened: Variant = dict.get("opened")
		if not day is int or day < 0 or not opened is bool:
			return "'%s' is not a day and its opened state." % field
	if dict.has("fallback_paid") and not dict.get("fallback_paid") is bool:
		return "'%s' fallback_paid must be a bool." % field
	return ""


## An entry of `enclosures`: a tank's webbing, at the stage its progress gives.
static func _is_tank(tank: Variant) -> bool:
	if not tank is Dictionary or tank.size() != 3 or not tank.has_all(["molt_progress", "molt_stage", "exuvia_until_day"]):
		return false
	var progress: Variant = tank["molt_progress"]
	return progress is float and progress >= 0.0 and progress <= 1.0 \
		and tank["molt_stage"] is int and tank["molt_stage"] == _molt_stage_at(progress) \
		and tank["exuvia_until_day"] is int and tank["exuvia_until_day"] >= 0


## Replaces the farm with one farm_to_dict() made. Checks all of it first: bad
## data is refused whole and the reason returned ("" on success). An instrument
## the save doesn't know starts new. Set GameClock first, and reload the scenes
## afterward (SaveGame.restore() does the first).
func farm_from_dict(data: Dictionary) -> String:
	var problem: String = farm_dict_problem(data)
	if problem != "":
		return problem
	var judged_before: Dictionary = _debris_judged
	ZoneDepth.arrive_from = ""  # a load or a join forgets a ruin visit's parked pose (slice 324)
	MealBuffs.clear()
	put_farm(data)
	elevator_state = ElevatorCase.filled(elevator_state)
	pairing_state = Pairing.from_save(pairing_state)
	# Treat a loaded or joined farm's history as read. The quests view still
	# shows the open steps. A guest's later updates go through
	# put_farm alone, so lines a toast-only scene received stay unheard for the phone.
	_phone_shown = phone_count
	_phone_shown_ahead.clear()
	_hold_deep_rover()
	RiverSave.settle(self)
	_nudge_surface_rovers()
	_skid_last = []
	finds_taken = ZoneDepth.prune(finds_taken, GameClock.get_day_index())
	pools_drained = ZoneDepth.prune(pools_drained, GameClock.get_day_index())
	valves_shut = ZoneDepth.prune(valves_shut, GameClock.get_day_index())
	packs_wet = AquiferDepth.prune_packs_wet(packs_wet, GameClock.get_day_index())
	rooms_shored = ZoneDepth.prune(rooms_shored, GameClock.get_day_index())
	air_cleared = ZoneDepth.prune(air_cleared, GameClock.get_day_index())
	charges_safe = ZoneDepth.prune(charges_safe, GameClock.get_day_index())
	basalt_cleared = ZoneDepth.prune(basalt_cleared, GameClock.get_day_index())
	basalt_knocked = ZoneDepth.prune(basalt_knocked, GameClock.get_day_index())
	bad_air_until.clear()
	olympus_markers = OlympusDepth.prune_markers(olympus_markers, GameClock.get_day_index())
	settle_rover_depth(false)
	sentinel_sighted = false
	_vent_spider_told_day = 0
	corners_told_day = -1
	player_places.clear()
	_fish_bites.clear()
	_coffee_tickets.clear()
	_fish_last_bite.clear()
	_in_transit.clear()
	var cold_left: Array = _cold_left_with()
	_prune_cold()
	_cold_kept.clear()
	_air_stay.clear()
	_dose_carried.clear()
	_keep_cold_on_opening(cold_left)
	_belt_miss_at.clear()
	_tractor_walked_m = 0.0
	_tractor_start = Vector3.INF
	_debris_judged = BeltHazards.prune_judged(_debris_judged, GameClock.get_day_index())
	strays_caught = _strays_today()
	phobos_finds_taken = _phobos_finds_today()
	hullabaloo_finds_taken = PhobosDepth.prune(hullabaloo_finds_taken, GameClock.get_day_index())
	belt_finds_taken = PhobosDepth.prune(belt_finds_taken, GameClock.get_day_index())
	skip_day = Skipping.today(self)
	if not crockery.is_empty() and crockery.day < GameClock.get_day_index():
		crockery.done = {}
	forage_taken = Forage.prune(forage_taken, GameClock.get_day_index())
	animals_met = meetings_today()
	moon_finds_taken = PhobosDepth.prune(moon_finds_taken, GameClock.get_day_index())
	floaters_today = BeltHazards.prune(floaters_today, GameClock.get_day_index())
	_phobos_wiped.clear()
	_on_phobos_deck.clear()
	deimos_cache = _deimos_cache_today()
	test_pod = _test_pod_today()
	deimos_crates_opened = _deimos_crates_today()
	_deimos_wiped.clear()
	_on_deimos_deck.clear()
	_settle_trips_on_load()
	SideCase.forget_races(self)
	if self == GameState:
		preload("res://scripts/world/tuning_tubes.gd").evening.clear()
	WalkPuzzles.forget()  # half-done plates and switches are one visit's, never a save's
	WalkAreaXp.forget()  # nor the guests' visits and paid heaters of the farm before
	_recall_warned_day = 0
	_recall_rescued_day = 0
	_guest_warned_day.clear()
	_guest_rescued_day.clear()
	_expedition_warned_day.clear()
	_expedition_rescued_day.clear()
	_console_arrivals.clear()
	_trip_players.clear()
	_left_below.clear()
	_campers.clear()
	_car_sleepers.clear()
	_tea_company.clear()
	_rescue_notes.clear()
	_ore_at_entry = -1
	zone_heat_trip = false
	if not FarmCommands.guest:
		QuestEngine.backfill_recipe_rewards(self)
		_teach_found_recipes(local_player_id)
	farm_loaded.emit()
	npc_moods_changed.emit()
	lab_xp_changed.emit()
	quests_changed.emit()
	xp_certificates_changed.emit()
	one_use_changed.emit()
	loadouts_changed.emit()
	molt_changed.emit(molt_progress, molt_stage)
	enclosures_changed.emit()
	pairing_changed.emit()
	molts_changed.emit()
	spider_care_changed.emit()
	substrates_changed.emit()
	deimos_cache_changed.emit()
	test_pod_changed.emit()
	# GameClock is restored before farm_from_dict (SaveGame.restore, FarmSync), so the day is current.
	_announce_larder_harvest(GameClock.get_day_index())
	OrangeSeal.announce(self)
	larder_changed.emit()
	maybe_changed.emit()
	hygro_changed.emit()
	survey_changed.emit()
	second_changed.emit()
	breakfast_changed.emit()
	claim_changed.emit()
	well_changed.emit()
	river_changed.emit()
	downstream_changed.emit()
	pucker_changed.emit()
	burrow_end_changed.emit()
	elevator_changed.emit()
	umbra_changed.emit()  # Slice 560
	side_changed.emit()
	barrel_changed.emit()
	marmalade_changed.emit()
	old_std_changed.emit()
	line_changed.emit()
	chet_changed.emit()
	hut_changed.emit()
	RecoveryChain.offer(self, GameClock.get_day_index())  # A save from before it, already WONKY. Its quest: update_quests_on_load().
	recal_changed.emit()
	door_changed.emit()
	transfer_changed.emit()
	credential_changed.emit()
	short_changed.emit()
	groundfall_changed.emit()
	sticks_changed.emit()
	certainty_changed.emit()
	quiet_changed.emit()
	# No *_quests() here: each offers its quest at once, ahead of the queue (QuestEngine.update
	# with only_offer), so a close and reopen offered them hours early. A load's own look,
	# update_quests_on_load, moves the known ones on and offers only what the save never knew.
	deimos_crates_changed.emit()
	belt_finds_changed.emit()
	moon_finds_changed.emit()
	star_pictures_changed.emit()
	echo_changed.emit()
	slab_changed.emit()
	chimes_changed.emit()
	stray_cases_changed.emit()
	false_weights_changed.emit()
	suits_changed.emit()
	forage_changed.emit()
	crockery_changed.emit()
	meetings_changed.emit()
	dose_changed.emit()
	floaters_changed.emit()
	if _debris_judged != judged_before:
		debris_judged_changed.emit()
	phobos_finds_changed.emit()
	silk_changed.emit(optical_silk_spools)
	relay_changed.emit(relay_slotted)
	credits_changed.emit(credits)
	drop_pod_changed.emit(drop_pod_present)
	ore_changed.emit(crystal_ore)
	fissures_changed.emit()
	upgrades_changed.emit()
	oirm_changed.emit()
	credibility_changed.emit(credibility)
	crops_changed.emit()
	animals_changed.emit()
	jobs_changed.emit()
	lab_changed.emit()
	robots_changed.emit()
	terrain_changed.emit()
	pit_seep_changed.emit()
	boulders_changed.emit()
	blocks_changed.emit()
	pockets_changed.emit()
	stone_changed.emit()
	structures_changed.emit()
	house_changed.emit()
	rover_place_changed.emit()
	rovers_changed.emit()
	routes_changed.emit()
	battery_changed.emit()
	fuel_changed.emit()
	farm_fuel_changed.emit()
	sentinel_changed.emit()
	vent_spider_changed.emit()
	rover_lights_changed.emit()
	lifts_changed.emit()
	lava_changed.emit()
	lab_sitter_changed.emit()
	pets_changed.emit()
	shuttle_license_changed.emit()
	shuttle_trips_changed.emit()
	tractor_job_changed.emit()
	return ""


## Players resume in their saved rovers. Walkers are transient, and the field
## rover has its own pose even when a farm rover is lent to a zone.
func _nudge_surface_rovers() -> void:
	if FarmCommands.guest:
		return
	for id: Variant in rover_transforms:
		if id != TUNNEL_ROVER:
			rover_transforms[id] = SurfaceScatter.nudge_saved_pose(rover_transforms[id], world_seed, dug, stone_pieces)


## farm_from_dict() without its check. The sensors and world seed signal when set:
## `data` must have passed farm_dict_problem(). FarmSync says what changed. `came` (a guest's part,
## as in farm_dict_problem()): only these are put, and `data` holds this farm's own for the rest.
func put_farm(data: Dictionary, came: Dictionary = {}) -> void:
	var part: bool = not came.is_empty()
	maybe_holder = data.get("maybe_holder", "") if FarmCommands.guest else ""
	hut_holder = data.get("hut_holder", "") if FarmCommands.guest else ""
	gnat_jars = data.get("gnat_jars", {}).duplicate(true) if FarmCommands.guest else {}
	kite_air = data.get("kite_air", {}).duplicate(true) if FarmCommands.guest else {}
	well_crew = (data.get("well_crew", {}) as Dictionary).duplicate() if FarmCommands.guest else {}
	well_kick = 0
	var from_layout: int = int(data.get("layout_version", 0))  # a save from before slice 334 has none
	_putting_farm = true  # a load sets rover_lent from the save: that is no trip ending
	_orphaned_rover = ""  # this session's mark means nothing to the farm being loaded
	# A part needs no defaults: nothing is missing from it.
	var fresh: Node = self if part else (get_script() as GDScript).new()
	if not part:
		fresh.build_registry()
		fresh._sync_robot_sensors(data.get("robots", {}))
		fresh.set_world_seed(data["world_seed"])
	_sync_robot_sensors(data.get("robots", {}))
	if not part or world_seed != data["world_seed"]:
		set_world_seed(data["world_seed"])
	rng.state = data["rng_state"]
	# Listeners hold these sensors, so they are restored in place.
	var states: Dictionary = fresh.sensors_to_dict()
	if not part:
		# Buying a standard also sets last_cal_day. Only the log distinguishes a
		# completed calibration (even on day zero) from commissioning or a remote zero.
		var legacy: Dictionary = {}
		for id: String in states:
			if states[id].has("first_grade") and not data["sensors"].get(id, {}).has("first_grade"):
				legacy[id] = true
		if not legacy.is_empty():
			for record: Dictionary in data["cal_log"]:
				var id: String = record["instrument_id"]
				if legacy.has(id) and record["standard_id"] != "" and record.get("traceable", true):
					states[id]["first_grade"] = MinigameScore.STANDARD_GRADE
	for id: Variant in data["sensors"]:
		if states.has(id):
			var rate: float = states[id]["usage_drift_rate"]
			(states[id] as Dictionary).merge(data["sensors"][id], true)
			# Nothing changes a robot's wear rate, and early saves hold 0. The tire gauge's was halved
			# on 2026-12-22, and a save from before holds the old one.
			if str(id).contains("@"):
				states[id]["usage_drift_rate"] = rate
			elif id == TIRE_ID:
				# Metres driven at the old rate count for the wear they did, so the sticker still ends in time.
				# Left alone at the same rate: a load must give back the very number that was saved.
				var share: float = float(states[id]["usage_drift_rate"]) / rate if rate > 0.0 else 1.0
				if share > 0.0 and absf(share - 1.0) > 0.001:
					states[id]["usage_since_cal"] = float(states[id]["usage_since_cal"]) * share
				states[id]["usage_drift_rate"] = rate
		else:
			push_warning("GameState: saved sensor '%s' is not in %s; skipped." % [id, DRIFT_TABLE])
	# The steering wear rate comes from the data file, not the save (slice 292):
	# an old save holds the old rate, and Bram's treads scale the data rate.
	if states.has(STEERING_ID):
		var steer_rate: float = DriftingSensor.from_config(STEERING_ID).usage_drift_rate
		if data.get("has_wide_treads", false):
			steer_rate *= DataManager.get_number(ITEMS_TABLE, "wide_treads/usage_drift_multiplier", 0.5)
		states[STEERING_ID]["usage_drift_rate"] = steer_rate
	sensors_from_dict(states)
	for field: String in SAVED_FIELDS + SAVED_LATER:
		if part and not field in came:
			continue
		var value: Variant = data.get(field, fresh.get(field))
		if field == "dial_days":
			dial_days = DailyDials.clean(value, [HOST_PLAYER_ID] + guest_ids.values())
		elif field == "barrel_state":
			barrel_state = value.duplicate() if well_state.get("stage") == "done" and BarrelCase.problem(value) == "" else {}
		elif field == "barrel_secret":
			barrel_secret = {}
			if not FarmCommands.guest and BarrelCase.has_barrel(barrel_state):
				if BarrelCase.secret_problem(value) == "":
					barrel_secret = value.duplicate()
				BarrelCase.ensure_secret(self)
		elif field == "old_std_secret":
			# A damaged one is dropped, not refused: the next pass draws it again.
			old_std_secret = value.duplicate(true) if not FarmCommands.guest and OldStandards.secret_problem(value) == "" else {}
		elif field == "line_secret":
			# A damaged one is dropped, not refused: each truth is drawn again when it is next needed.
			line_secret = value.duplicate(true) if not FarmCommands.guest and SpiderLine.secret_problem(value) == "" else {}
		elif field == "marmalade_secret" and FarmCommands.guest:
			marmalade_secret = {}
		elif field == "survey_secret" and FarmCommands.guest:
			survey_secret = {}
		elif field == "second_secret" and FarmCommands.guest:
			second_secret = {}
		elif field == "chet_secret" and FarmCommands.guest:
			chet_secret = {}
		elif field == "hut_secret" and FarmCommands.guest:
			hut_secret = {}
		elif field == "hygro_secret" and FarmCommands.guest:
			hygro_secret = {}
		elif field == "door_secret" and FarmCommands.guest:
			door_secret = {}
		elif field == "letters":
			letters = Letters.clean(value)
		elif field == "substrate_stock":
			substrate_stock = Substrates.clean_stock(value)
		elif field == "tank_substrates":
			tank_substrates = Substrates.clean_tanks(value, enclosures)
		elif value is Array and came.get(field, 0) > 0:
			(get(field) as Array).append_array(_rows_to_read(data, field, came))
		elif value is Array:
			(get(field) as Array).assign((value as Array).duplicate(true))
		elif field == "walk_collectibles" and value is Dictionary:
			walk_collectibles.clear()
			for item: Variant in value:
				walk_collectibles[String(item)] = int(value[item])  # JSON gives whole floats
		elif field in ["recipes_known", "dishes_held"] and value is Dictionary:
			set(field, Cooking.clean_counts(value))  # JSON gives whole floats
		elif field in ["npc_moods", "npc_bonds"]:
			set(field, NpcMoods.clean(value))
		elif field == "player_pets" and value is Dictionary:
			player_pets = Pets.clean(value)
		elif field == "show_tarantulas":
			show_tarantulas = SpecialPets.clean(value)
		elif field == "hydro_trays":
			hydro_trays = HydroRules.clean(value)
		elif field == "decor_found":
			decor_found = {}
			for id: String in value:
				if House.piece(id).is_empty():
					push_warning("House: unknown stock '%s' skipped." % id)
					continue
				decor_found[id] = int(value[id])
		elif field == "house_state":
			house_state = House.clean(value)
		elif field == "trade_log":
			trade_log = TradeRules.clean_log(value)
		elif field == "npc_rounds":
			npc_rounds = NpcRounds.clean(value)
		elif field == "coffee_truck":
			coffee_truck = CoffeeTruck.clean(value)
		elif field == "prospect_log":
			prospect_log = TradeRules.clean_log(value)
		elif field == "trade_day":
			trade_day = int(value) if (value is int or value is float) else 0
		elif field == "burrow_end_state":
			burrow_end_state = BurrowCase.filled(value)
		elif field == "umbra_state":  # Slice 560
			umbra_state = UmbraCase.filled(value)
		elif field == "side_state":
			side_state = SideCase.filled(value)
		elif value is Dictionary and (get(field) as Dictionary).is_typed():
			(get(field) as Dictionary).assign(value)
		elif value is Dictionary:
			set(field, (value as Dictionary).duplicate(true))
		else:
			set(field, value)
	if not part:
		star_board.assign(StarPictures.current(star_board))
		if star_night.get("day") != GameClock.get_day_index():
			star_night = {}
		for records: Dictionary in [star_finds, star_night.get("done", {})]:
			for player: String in records:
				records[player] = StarPictures.current(records[player])
	for piece_id: String in House.homeless(data.get("house_state")):
		decor_found[piece_id] = decor_stock(piece_id) + 1
	# Older ruins and crawlspaces awarded these pieces as walk collectibles.
	for piece_id: String in ColonyRuin.DECOR_ITEMS + ["decor_crate_lamp", "decor_old_plaque", "decor_silk_throw"]:
		var count: int = int(walk_collectibles.get(piece_id, 0))
		if count > 0:
			decor_found[piece_id] = decor_stock(piece_id) + count
		walk_collectibles.erase(piece_id)
	if not part:
		fresh.free()
	tagged_instruments.assign(tagged_instruments.filter(func(id: String) -> bool: return get_sensor(id) != null))
	# Slice 334 moved the flooded aquifer's pad: a rover parked at the old one goes to the new one.
	# Host only: a guest is sent the host's farm, which is already on the current layout.
	if not FarmCommands.guest:
		StationLayout.migrate_poses(rover_transforms, rover_routes, from_layout, dug)
	layout_version = StationLayout.VERSION
	Structures.clamp_records(structures)
	showpieces = Showpieces.clean(showpieces, structures)
	station_gifts = StationGifts.clean(station_gifts)
	credits += OwnMoon.over(own_moon)  # the price came down since: the rest was never spent
	own_moon = OwnMoon.clean(own_moon)
	for rid: Variant in rover_battery.keys():
		rover_battery[rid] = clampf(float(rover_battery[rid]), 0.0, 1.0)
	for rid: Variant in rover_fuel:
		rover_fuel[rid] = clampf(float(rover_fuel[rid]), 0.0, RoverFuel.TANK_L)
	_fuel_dips.clear()
	# A farm predating the gauge receives fresh instruments even late in a game.
	var today: int = GameClock.get_day_index()
	if not data["sensors"].has(FUEL_GAUGE_ID):
		var gauge: DriftingSensor = get_sensor(FUEL_GAUGE_ID)
		if gauge != null:  # A GameState outside the tree has no instruments yet.
			gauge.cal_due_day = today + gauge.cal_interval_days
	var dipstick: DriftingSensor = get_sensor(DIPSTICK_ID)
	if dipstick != null and not data["sensors"].has(DIPSTICK_ID):
		owned_standards[DIPSTICK_ID] = today
		dipstick.last_cal_day = today
		dipstick.cal_due_day = today + dipstick.cal_interval_days
		_issue_certificate(DIPSTICK_ID, today, null, null, true)
	# Slice 375: grant pump meter and prover can to old saves, like the dipstick.
	farm_fuel_tank = clampf(float(farm_fuel_tank), 0.0, FarmFuel.TANK_CAPACITY_L)
	farm_fuel_pending = clampf(float(farm_fuel_pending), 0.0, FarmFuel.BULK_ORDER_L)
	farm_fuel_book = clampf(float(farm_fuel_book), 0.0, FarmFuel.TANK_CAPACITY_L)
	if not data["sensors"].has(PUMP_METER_ID):
		var meter: DriftingSensor = get_sensor(PUMP_METER_ID)
		if meter != null:
			meter.cal_due_day = today + meter.cal_interval_days
	var prover: DriftingSensor = get_sensor(PROVER_ID)
	if prover != null and not data["sensors"].has(PROVER_ID):
		owned_standards[PROVER_ID] = today
		prover.last_cal_day = today
		prover.cal_due_day = today + prover.cal_interval_days
		_issue_certificate(PROVER_ID, today, null, null, true)
	# The two scales and the dose badge left the gravimetric kit for standards of their own. An older
	# save gets both, like the dipstick, and its three instruments move over; their records stay.
	for id: String in [MASS_SET_ID, DOSE_SOURCE_ID]:
		var standard: DriftingSensor = get_sensor(id)
		if standard != null and not data["sensors"].has(id):
			owned_standards[id] = today
			standard.last_cal_day = today
			standard.cal_due_day = today + standard.cal_interval_days
			_issue_certificate(id, today, null, null, true)
	for id: String in [HANGING_SCALE_ID, INERTIAL_BALANCE_ID, DOSE_BADGE_ID]:
		var unit: DriftingSensor = get_sensor(id)
		if unit != null and DataManager.get_value(DRIFT_TABLE, "instruments/%s/former_standards/%s" % [id, unit.calibrated_by]) != null:
			unit.calibrated_by = str(DataManager.get_value(DRIFT_TABLE, "instruments/%s/calibrated_by" % id))
	if not data.has("letters") and not part:
		letters = Letters.from_log(phone_log)
	# Migrate old saves once: one full spare can starts on the host's tractor.
	# An old save had no racks. Only the host tractor gets the spare. A guest rover
	# that already existed stays without one; a rover created later gets its own.
	if not data.has("rover_cans"):
		rover_cans = { ROVER: RoverFuel.CAN_L }
	if not data.has("fuel_in_hand"):
		fuel_in_hand = {}
	if not data.has("_fuel_kind_day"):
		_fuel_kind_day = {}
	if not data.has("rover_owners"):
		# An old save had one farm rover: it goes to the host, and guests get
		# their own on their first join (Ryan, 2026-11-28).
		rover_owners[ROVER] = HOST_PLAYER_ID
	if not data.has("rover_condition") and not FarmCommands.guest:
		# Slice 380: a save from before per-rover wear had one shared rover condition. Every
		# rover then on the farm keeps it, and the shared value goes back to full, so a rover
		# registered later starts at 100.
		var shared_wear: float = MechRules.condition(self, MechRules.ROVER_TARGET)
		var old_rovers: Array[String] = farm_rover_ids()
		old_rovers.append(TUNNEL_ROVER)
		for rid: String in old_rovers:
			rover_condition[rid] = shared_wear
		gear_condition[MechRules.ROVER_TARGET] = MechRules.FULL
	if not data.has("rover_zone") and data.get("rover_in_tunnels", false):
		# A save from before zones: the bool said the tunnels.
		rover_zone = TUNNELS_ZONE
	if not data.has("rover_lent"):
		# A save from before fast travel: a rover in a zone was the farm's, lent.
		rover_lent = rover_zone != ""
	if not data.has("rover_lent_from"):
		# A save from before slice 37: nothing lent, or the host's rover. (Never what an earlier
		# farm in this session had lent.)
		rover_lent_from = ROVER if rover_lent else ""
	if not rover_lent:
		rover_lent_from = ""
	elif rover_lent_from == "":
		rover_lent_from = ROVER
	if not FarmCommands.guest and rover_lent and rover_lent_from != ROVER and not _rover_owner_present(rover_lent_from):
		_orphaned_rover = rover_lent_from  # its owner left before this save: drop it when the trip ends
	if not data.has("zones_unlocked") and _has_been_to_tunnels(data) and not zones_unlocked.has(TUNNELS_ZONE):
		zones_unlocked.append(TUNNELS_ZONE)  # it has been in there
	# A save from before slice 268: the Strays quest reads the zone find now, so a stray caught
	# then (the old catch_stray count) is that find too.
	for who: Variant in action_counts:
		var kept: Variant = action_counts[who]
		if not kept is Dictionary:
			continue
		var stray_key: String = FIND_PREFIX + Shuttle.PHOBOS + ":" + String(RUNNER)
		var caught: Variant = (kept as Dictionary).get(STRAY_COUNT, {})
		if caught is Dictionary and int((caught as Dictionary).get("count", 0)) > 0 and not (kept as Dictionary).has(stray_key):
			(kept as Dictionary)[stray_key] = { "count": 1, "xp": 0 }  # presence is all find_in_zone reads
	if not data.has("deepest_depth") and rover_zone != "" and rover_depth > 0:
		# A save from before the record: where the rover is counts, but never past a shut gate.
		var held: bool = ZoneDepth.is_deep(rover_depth) and deep_problem(rover_zone) != ""
		deepest_depth[rover_zone] = ZoneDepth.FIRST_DEEP - 1 if held else rover_depth
	if not part or "dug" in came or "stone_pieces" in came:
		_level_pads()
	if not data.has("stone"):
		# From before stone, so its broken boulders gave none.
		for boulder: StringName in BOULDERS:
			if is_boulder_broken(boulder):
				stone += StonePieces.PER_BOULDER
	if not data.has("pit_seep"):
		# From before the seep: its pits were full.
		pit_seep.assign(PitWater.work_out(dug, stone_pieces)["levels"])
	if not data.has("pocket_pending"):
		# From before new pockets: every dug pocket grows its replacement.
		pocket_pending.clear()
		for cell: Vector2i in found_pockets:
			pocket_pending[cell] = GameClock.get_day_index() + OrePocket.REGROW_DAYS
	# A guest's copy is the host's farm as it is: only the host converts skills.
	if not data.has("skill_curve") and not FarmCommands.guest:
		# From the 10-level curve.
		_convert_old_skills()
	if not data.has("lab_areas_paid"):
		# From before areas were marked: the spaces it has are not paid for again.
		lab_areas_paid = lab_areas.duplicate()
	if not data.has("dug_paid"):
		# From before digging gave XP: the holes it has are not paid for.
		dug_paid.assign(dug)
	# 1 is the 10-level curve, which no save says.
	var from_curve: int = int(data["skill_curve"]) if data.has("skill_curve") else 1
	if from_curve < 3 and not FarmCommands.guest:
		# From before the lab level.
		_credit_lab_from_logs()
	if from_curve < 4 and not FarmCommands.guest:
		# From when Robotics and Husbandry were the farm's and crops fed Field Ops.
		_make_skills_personal()
	skill_curve = SKILL_CURVE
	_seep_days = 0.0
	_seep_full = false
	_morning = false
	_morning_notes.clear()
	# These hold the logs' own entries (a recall marks a record suspect in both).
	if not part or came.get("cal_log", -1) == 0:
		last_cal_records.clear()
	for record: Dictionary in _rows_to_read({ "cal_log": cal_log }, "cal_log", came):
		# The bench and the CALIBRATE cards read these two as well.
		if _is_judgeable_cal_record(record) and _has_fields(record, [], ["as_left"]) \
				and record.get("as_found_in_tolerance") is bool:
			last_cal_records[record["instrument_id"]] = record
	if not part or came.get("certificate_log", -1) == 0:
		certificates.clear()
	for cert: Dictionary in _rows_to_read({ "certificate_log": certificate_log }, "certificate_log", came):
		certificates[cert["standard_id"]] = cert
	# Last: the tiers' conditions read the rebuilt certificates and logs.
	if not data.has("lab_gates_kept") and not FarmCommands.guest:
		# From before the lab-level gates: what it had open stays open.
		_keep_open_gates()
	var carrier: String = marmalade_state.get("drum_at", "")
	if not FarmCommands.guest and carrier not in ["", "pad"] and (not rover_transforms.has(carrier) or rover_is_away(carrier) \
			or owner_of_rover(carrier) not in players_present()):
		marmalade_state.drum_at = "pad"
		marmalade_state.last = "sealed"
	_putting_farm = false


func get_sensor(instrument_id: String) -> DriftingSensor:
	return sensors.get(instrument_id)


## Ids of the instruments Vance audits and the bench calibrates, in data order:
## the units in service, whose standard is on the colony. An unreleased robot's
## sensors are not among them (see bench_unit_ids), and the hanging field scale
## stays out of audits until the colony wildlife survey quest is offered and the
## scale has had its first calibration (it drifts from day 0, so auditing it at
## the offer would fine the farm for an instrument it was never told about).
func unit_ids() -> Array[String]:
	return bench_unit_ids().filter(func(id: String) -> bool:
		return not is_commissioning(id) and (id != HANGING_SCALE_ID or hanging_scale_in_service()) \
			and (id != INERTIAL_BALANCE_ID or inertial_balance_in_service()) \
			and (id != DOSE_BADGE_ID or dose_badge_in_service()))


## The hanging field scale is audited once the survey quest is offered and the
## scale has been calibrated at least once.
func hanging_scale_in_service() -> bool:
	if not quest_state.has(WILDLIFE_SURVEY_QUEST):
		return false
	var scale: DriftingSensor = sensors.get(HANGING_SCALE_ID) as DriftingSensor
	return scale != null and scale.last_cal_day >= 0


## The inertial balance is audited once the belt quest is offered and the balance has been
## calibrated at least once (it drifts from day 0, as the hanging scale does).
func inertial_balance_in_service() -> bool:
	if not quest_state.has(BELT_WEIGH_QUEST):
		return false
	var balance: DriftingSensor = sensors.get(INERTIAL_BALANCE_ID) as DriftingSensor
	return balance != null and balance.last_cal_day >= 0


## The dose badge is audited once the dose quest is offered and the badge has been calibrated once.
func dose_badge_in_service() -> bool:
	if not quest_state.has(DOSE_QUEST):
		return false
	var badge: DriftingSensor = sensors.get(DOSE_BADGE_ID) as DriftingSensor
	return badge != null and badge.last_cal_day >= 0


## unit_ids() and the sensors of robots not released yet, in data order.
func bench_unit_ids() -> Array[String]:
	return all_unit_ids().filter(is_in_service)


## Ids of the reference standards in service on the colony, in data order.
func standard_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in all_standard_ids():
		if owned_standards.has(id) and not standard_awaits_service(id):
			ids.append(id)
	return ids


## True for a standard whose only instruments are not in service yet: each waits for its quest and its
## first calibration (unit_ids). The bench can calibrate against it, but it is not audited, not on the
## bench's list and not in Drift Exposure, just as those instruments are not audited.
func standard_awaits_service(standard_id: String) -> bool:
	match standard_id:
		MASS_SET_ID:
			return not (hanging_scale_in_service() or inertial_balance_in_service())
		DOSE_SOURCE_ID:
			return not dose_badge_in_service()
	return false


## Until then it does not wear, and its interval starts the day it goes into service: without this, a
## farm that gets the quest after day 30 would find the certificate lapsed. A calibration of its
## instrument before the quest does not start the interval [ASSUMPTION].
func _hold_waiting_standards() -> void:
	for id: String in [MASS_SET_ID, DOSE_SOURCE_ID]:
		var standard: DriftingSensor = get_sensor(id)
		if standard != null and owned_standards.has(id) and not at_oirm.has(id) and standard_awaits_service(id):
			standard.error = 0.0
			standard.cal_due_day = GameClock.get_day_index() + standard.cal_interval_days
			if certificates.has(id):  # the log's own entry, so a save and a guest have the same day
				certificates[id]["due_day"] = standard.cal_due_day


## How much of `standard_id`'s error went into `instrument` when it was calibrated against it: its
## standard_sensitivity, or the one an older version used with a standard it has since left.
func _sensitivity_to(instrument: DriftingSensor, standard_id: String) -> float:
	if instrument == null:
		return 1.0
	if instrument.calibrated_by != standard_id:
		return DataManager.get_number(DRIFT_TABLE, "%s/former_standards/%s" % [
			DriftingSensor.config_path(instrument.instrument_id), standard_id], instrument.standard_sensitivity)
	return instrument.standard_sensitivity


## Every unit in the data, in service or not.
func all_unit_ids() -> Array[String]:
	return _ids_with_role("unit")


## Every standard in the data, owned or not (Bram's catalog included).
func all_standard_ids() -> Array[String]:
	return _ids_with_role("standard")


## A unit is in service once the standard it is calibrated against is on the
## colony; a standard once it is owned. Out-of-service instruments don't drift.
func is_in_service(instrument_id: String) -> bool:
	var sensor: DriftingSensor = get_sensor(instrument_id)
	if sensor == null:
		return false
	if sensor.role == "standard":
		return owned_standards.has(instrument_id)
	return sensor.calibrated_by != "" and owned_standards.has(sensor.calibrated_by)


## Instruments the farm's field calibration pad calibrates, in order: the tire
## gauge against the WD-1, then the steering encoder on the encoder jig against
## the PX-1 rotary table (Ryan, 2026-11-22: "both").
const FIELD_CAL_IDS: Array[String] = [TIRE_ID, STEERING_ID]


## FIELD_CAL_IDS whose standard is on the colony.
func field_cal_ready() -> Array[String]:
	var offered: Array[String] = []
	for id: String in FIELD_CAL_IDS:
		if is_in_service(id):
			offered.append(id)
	return offered


func _ids_with_role(role: String) -> Array[String]:
	var ids: Array[String] = []
	for id: Variant in sensors:
		if (sensors[id] as DriftingSensor).role == role:
			ids.append(str(id))
	return ids


## Short name for phone lines ("Steering"), or the full bench name.
func instrument_name(instrument_id: String, full: bool = false) -> String:
	var sensor: DriftingSensor = get_sensor(instrument_id)
	if sensor == null:
		return instrument_id
	return sensor.display_name if full else sensor.short_name


## Name to show for a calibration record's `performed_by`: "You" for the local
## player (and for records made before ids), another player's own name (CoopUI.player_name),
## or the id itself for the manager and the robots.
func performer_name(performed_by: String) -> String:
	if performed_by == "" or performed_by == local_player_id or performed_by == LEGACY_LOCAL_PERFORMER:
		return LEGACY_LOCAL_PERFORMER
	return CoopUI.player_name(performed_by, self) if performed_by.begins_with("player_") else performed_by


## performer_name() for a calibration record: a friend goes by the name they had when they made it, which
## the record keeps even after the farm forgets them. One from before they chose a name, or from before
## records kept names, says what they are called now.
func record_performer_name(record: Dictionary) -> String:
	var by: String = str(record.get("performed_by", ""))
	var written: String = str(record.get("performed_name", ""))
	if by == local_player_id or written in ["", by.replace("_", " ").to_upper()]:
		return performer_name(by)
	return written


## Uncertainty budget for calibrating `instrument_id` against its standard
## right now (see CalUncertainty.budget). Empty if it has no standard.
## `player_id` is the operator; "" means the local player. With `by_robot` a
## robot does the work to that player's program, which adds u_robot.
func calibration_budget(instrument_id: String, player_id: String = "", by_robot: bool = false) -> Dictionary:
	var sensor: DriftingSensor = get_sensor(instrument_id)
	if sensor == null or sensor.calibrated_by == "":
		return {}
	var standard: DriftingSensor = get_sensor(sensor.calibrated_by)
	if standard == null:
		push_warning("GameState: %s names unknown standard '%s'." % [instrument_id, sensor.calibrated_by])
		return {}
	var u_op: float = (sensor.mpe * DataManager.get_number(DRIFT_TABLE, "calibration_uncertainty/operator_fraction_of_mpe", 0.0)
		* skill_factor("operator_uncertainty", player_id))
	# In tolerance, a robot is off by up to this share of the unit's MPE, with no
	# stated confidence.
	var u_robot: float = CalUncertainty.spec_to_standard(sensor.mpe * robot_fraction_of_mpe(), 0.0) if by_robot else 0.0
	return CalUncertainty.budget(sensor, standard, u_op, u_robot)


## True for a standard whose own reference is on the colony, so the bench can
## calibrate it as well as OIRM.
func has_bench_reference(standard_id: String) -> bool:
	var sensor: DriftingSensor = get_sensor(standard_id)
	return (sensor != null and sensor.role == "standard" and owned_standards.has(standard_id)
		and owned_standards.has(sensor.calibrated_by))


## Why the bench can't calibrate this instrument at all, or "".
func _bench_problem(instrument_id: String) -> String:
	var sensor: DriftingSensor = get_sensor(instrument_id)
	var title: String = instrument_name(instrument_id, true)
	if sensor.role == "standard":
		if not instrument_id in standard_ids():
			return "The %s is not on the colony yet." % title
		if sensor.calibrated_by == "":
			return "The %s is calibrated only at OIRM." % title
		if at_oirm.has(instrument_id):
			return "%s is at OIRM until day %d." % [title, at_oirm[instrument_id]]
		if not sensor.calibrated_by in standard_ids():
			return "The %s is not on the colony yet." % instrument_name(sensor.calibrated_by, true)
	elif not is_in_service(instrument_id):
		return ("%s has no standard on the colony yet." % title if sensor.calibrated_by == ""
			else "The %s is not on the colony yet." % instrument_name(sensor.calibrated_by, true))
	return ""


## The refusal record `calibrate()` gives when `instrument_id` cannot be calibrated
## against its standard right now (no standard on the colony, TUR under the floor,
## the standard at OIRM), or {}. The one source of these checks: `bench_problem()`
## and the Loom's bench rows read the same reason.
func _calibration_refusal(instrument_id: String, performed_by: String, by_robot: bool, at_tank: bool = false) -> Dictionary:
	var sensor: DriftingSensor = get_sensor(instrument_id)
	if sensor == null:
		return {}
	var missing: String = _bench_problem(instrument_id)
	if instrument_id == FUEL_GAUGE_ID and not at_tank and performed_by != MANAGER_ID:
		missing = FUEL_GAUGE_BENCH_REFUSAL
	if instrument_id == PUMP_METER_ID and not at_tank and performed_by != MANAGER_ID:
		missing = PUMP_METER_BENCH_REFUSAL
	# The Long Recal goes from the top of the chain down. The manager's one-time grace is as it was.
	if missing == "" and performed_by != MANAGER_ID:
		missing = RecoveryChain.refusal(self, instrument_id)
	if missing != "":
		return {
			"instrument_id": instrument_id,
			"refused": true,
			"standard_id": sensor.calibrated_by,
			"tur": 0.0,
			"reason": missing,
		}
	var budget: Dictionary = calibration_budget(instrument_id, performed_by, by_robot)
	if budget.get("refused", false):
		return {
			"instrument_id": instrument_id,
			"refused": true,
			"standard_id": budget["standard_id"],
			"tur": budget["tur"],
			"reason": "TUR %s:1 is under the %s:1 floor. The standard is not good enough for this instrument." % [
				SP811.number(budget["tur"], 1), SP811.number(CalUncertainty.tur_floor(), 0)],
		}
	if not budget.is_empty() and at_oirm.has(budget["standard_id"]):
		return {
			"instrument_id": instrument_id,
			"refused": true,
			"standard_id": budget["standard_id"],
			"tur": budget["tur"],
			"reason": "%s is at OIRM until day %d." % [
				instrument_name(budget["standard_id"], true), at_oirm[budget["standard_id"]]],
		}
	if not budget.is_empty() and is_tagged(budget["standard_id"]):
		return {
			"instrument_id": instrument_id,
			"refused": true,
			"standard_id": budget["standard_id"],
			"tur": budget["tur"],
			"reason": TagOut.refusal(self, budget["standard_id"]),
		}
	return {}


## Why a bench calibration of `instrument_id` by `performed_by` would be refused right
## now, or "": the same checks in the same order as `FarmCommands` (on a moon),
## `calibrate_at_bench()` (past 06:00 with friends in) and `calibrate()`
## (`_calibration_refusal`), so the Loom shows the host's own reason.
func bench_problem(instrument_id: String, performed_by: String = "") -> String:
	var sensor: DriftingSensor = get_sensor(instrument_id)
	if sensor == null:
		return "Unknown instrument '%s'." % instrument_id
	var who: String = _player(performed_by)
	var place: String = place_of(who)
	if Shuttle.is_away_place(place):
		return FarmCommands.MOON_REFUSAL
	var minutes: float = sensor.bench_minutes * skill_factor("bench_time", who)
	if GameClock.waits_within(minutes / 1440.0):
		return NO_TIME_TONIGHT
	return str(_calibration_refusal(instrument_id, who, false).get("reason", ""))


## Why a calibration made with this standard is not traceable right now, or "".
func standard_problem(standard_id: String) -> String:
	if not certificates.has(standard_id):
		return "without a certificate"
	if suspect_units.has(standard_id):
		return "suspect"
	if _untraceable_since_cal.has(standard_id):
		return "adjusted untraceably"
	if get_sensor(standard_id).is_overdue(GameClock.get_day_index()):
		return "overdue"
	return ""


## Zeroes the rover's steering from afar. No standard, so it is untraceable and
## judged against the MPE only. A player may ask for this, but not for calibrate().
func zero_steering(player_id: String = "") -> Dictionary:
	return calibrate(STEERING_ID, player_id, false)


## Zeroes an instrument and stores the record. Same path for the bench, the
## manager's grace calibration and the phone's remote ZERO STEERING, so every
## calibration lands in the log.
##
## With `use_standard` the unit is compared against its standard: the record
## gets the standard, U, TUR, acceptance limit and a pass / indeterminate /
## fail result, and the standard's hidden error is carried into the unit. A
## TUR under the floor refuses the calibration: nothing changes and the
## returned dictionary has "refused": true and a "reason". Without a standard
## (the remote zero) the result is plain pass / fail against the MPE, and the
## zero is untraceable: it adjusts the unit but is not a calibration, so the
## interval, due day and last calibration day stay as they were.
## `bench_minutes` is copied onto the record (0 off the bench).
## `performed_by` is a player id or MANAGER_ID; "" means the local player. With
## `robot_id` that robot does it to the player's program: u_robot is added, the
## robot's own error goes into the unit, and the record is the robot's.
## Only calibrate_fuel_gauge sets at_tank, after checking the dip and walker.
func calibrate(instrument_id: String, performed_by: String = "", use_standard: bool = true,
		bench_minutes: float = 0.0, robot_id: String = "", at_tank: bool = false) -> Dictionary:
	if performed_by == "":
		performed_by = local_player_id
	var sensor: DriftingSensor = get_sensor(instrument_id)
	if sensor == null:
		push_warning("GameState.calibrate: unknown instrument '%s'." % instrument_id)
		return {}
	# Hold the Reading's score, for this calibration only (a refusal uses it up
	# too). Never for a standard's own calibration (its U goes on its
	# certificate) and never for a robot's (no one held anything): the factor is
	# taken back and not used, whoever set it.
	var operator_scale: float = clampf(sensor.next_operator_scale, 0.0, 1.0)
	sensor.next_operator_scale = 1.0
	if sensor.role == "standard" or robot_id != "":
		operator_scale = 1.0
	# The grade's score, for this calibration only, as above. Never a robot's or
	# the manager's: a skip and a poor try stay exactly as they were. A robot's
	# own score is set below, once the standard is known. A residual factor a
	# player armed is taken back whenever the score does not count (a robot, a
	# robot id of any kind, or the manager): a robot's is a local.
	var played: int = sensor.next_score
	var tried: int = played
	sensor.next_score = MinigameScore.SKIPPED
	if not MinigameScore.counts_for(performed_by, robot_id):
		sensor.next_residual_scale = 1.0
	if not MinigameScore.counts_for(performed_by, robot_id) or not MinigameScore.is_graded(played):
		played = MinigameScore.SKIPPED
	if use_standard:
		var refusal: Dictionary = _calibration_refusal(instrument_id, performed_by, robot_id != "", at_tank)
		if not refusal.is_empty():
			sensor.next_residual_scale = 1.0
			return refusal
	var budget: Dictionary = calibration_budget(instrument_id, performed_by, robot_id != "") if use_standard else {}
	var standard: DriftingSensor = get_sensor(budget["standard_id"]) if not budget.is_empty() else null
	# What the record states as U and TUR: the budget with the operator's term
	# times a played Hold the Reading's factor (quests_levels_story.md section
	# 7.2). The standard's own terms, the resolution and a robot's term are as
	# they were. The refusal above, the acceptance limit, the verdict and the
	# clean-TUR XP ("plain_tur" in the record) are the plain budget's, so a score
	# never changes them [ASSUMPTION].
	var stated: Dictionary = budget
	if standard != null and operator_scale < 1.0:
		stated = CalUncertainty.budget(sensor, standard, float(budget["u_op"]) * operator_scale, float(budget["u_robot"]))
	# A robot's bench calibration against a standard of a unit (not a standard's
	# own, whose U goes on its certificate) takes MinigameScore.robot_score() of
	# its other sensors: Good, or a skip. The instrument itself is not counted.
	var robot_residual: float = 1.0
	if robot_id != "" and standard != null and sensor.role != "standard" and robots.has(robot_id):
		var oot: Array[String] = robot_out_of_tolerance(robot_id)
		oot.erase(instrument_id)
		played = MinigameScore.robot_score(oot.size())
		robot_residual = MinigameScore.residual_factor(played)
	var today: int = GameClock.get_day_index()
	var on_time: bool = not sensor.is_overdue(today)
	# Without a standard the unit is zeroed against its own idea of zero, which
	# still carries the offset from its last bench calibration: the as-found is
	# the observed error and a bad standard stays hidden (Ryan, 2026-11-22).
	# A standard of another quantity carries its error through the chain's
	# sensitivity (FM-3 volts into thermometer degrees Celsius, section 1.5).
	# The Calibration skill needs a standard to work against.
	var zeroed: Dictionary = (sensor.zero(standard.error * sensor.standard_sensitivity + _robot_cal_error(robot_id, sensor.mpe),
			skill_factor("as_left_residual", performed_by) * robot_residual)
		if standard else sensor.zero(sensor.reference_offset))
	var as_found: float = zeroed["as_found"]
	var as_left: float = zeroed["as_left"]
	var as_found_ok: bool = absf(as_found) <= sensor.mpe
	var limit: float = budget.get("acceptance_limit", sensor.mpe)
	var result: String = CalUncertainty.classify(as_found, sensor.mpe, limit)
	# Interval adjustment: a failed as-found brings the next calibration
	# sooner; an on-time pass earns a longer interval, up to what the unit's
	# drift allows (interval_limit_days); a late pass keeps it.
	# An indeterminate result counts as an on-time pass that does not lengthen.
	# A pass only counts as interval evidence if the instrument has run at
	# least half its interval since the last calibration, so re-calibrating
	# the same day can't farm longer intervals or erase a shortened one.
	# A link in the chain needs a standard that was in date that day (section 1.7);
	# with an overdue standard (or one recalled, or without a certificate) the zero
	# adjusts the unit but is not a calibration.
	var standard_fault: String = standard_problem(standard.instrument_id) if standard else ""
	var standard_overdue: bool = standard.is_overdue(today) if standard else false
	var traceable: bool = standard != null and standard_fault == ""
	var previous_interval: int = sensor.cal_interval_days
	var days_in_service: int = today - sensor.last_cal_day if sensor.last_cal_day >= 0 else previous_interval
	# A unit that is also due by distance has run half of it in days or in metres.
	var half_run: bool = sensor.has_run_half(days_in_service)
	var enough_service: bool = half_run
	var driven_per_day: float = sensor.usage_per_day(today)
	var was_adjusted: bool = _untraceable_since_cal.has(instrument_id)
	if not traceable:
		_untraceable_since_cal[instrument_id] = true
	elif was_adjusted:
		enough_service = false
		_untraceable_since_cal.erase(instrument_id)
	var prior_drift: float = sensor.daily_drift()
	var wore_sticker: bool = CollapseCase.still_suspect(self).has(instrument_id)
	if traceable:
		if sensor.grade_due() and MinigameScore.counts_for(performed_by, robot_id):
			sensor.settle_grade(tried, performed_by, CoopUI.player_name(performed_by, self))
		suspect_units.erase(instrument_id)  # redone after a recall
		# A standard's interval stays as it is, as at OIRM [ASSUMPTION].
		if sensor.role == "standard":
			pass
		elif result == CalUncertainty.FAIL:
			sensor.cal_interval_days = maxi(int(_interval_cfg("min_days", 2.0)),
				previous_interval - int(_interval_cfg("shorten_days", 2.0)))
		elif result == CalUncertainty.PASS and on_time and enough_service:
			sensor.cal_interval_days = previous_interval + int(_interval_cfg("lengthen_days", 2.0))
		# No interval outlasts the unit's own drift. One an older save let grow past that comes down
		# here, at its next calibration: the due day already on the sticker is not moved.
		if sensor.role != "standard":
			sensor.cal_interval_days = mini(sensor.cal_interval_days, interval_limit_days(instrument_id, driven_per_day))
		sensor.cal_due_day = today + sensor.cal_interval_days
		sensor.last_cal_day = today
		sensor.usage_since_cal = 0.0
	var record: Dictionary = {
		"instrument_id": instrument_id,
		"unit": sensor.error_unit,
		"mpe": sensor.mpe,
		"as_found": as_found,
		"as_found_band": sensor.band_for(as_found),
		"as_found_in_tolerance": as_found_ok,
		"as_left": as_left,
		"as_left_band": sensor.band_for(as_left),
		"day": today,
		"performed_by": performed_by if robot_id == "" else robot_id,
		# The player whose job card a robot worked to; "" if no robot did this.
		"programmed_by": "" if robot_id == "" else performed_by,
		"on_time": on_time,
		"days_in_service": days_in_service,
		"interval_evidence": enough_service,
		# Half the interval has run, in days or in metres, as judged before an
		# earlier adjustment turned `enough_service` off. XP and the OIRM run read this.
		"half_run": half_run,
		"previous_interval_days": previous_interval,
		"interval_days": sensor.cal_interval_days,
		"due_day": sensor.cal_due_day,
		# "" and null when no standard was used (the remote zero).
		"standard_id": budget.get("standard_id", ""),
		"standard_uncertainty": stated.get("expanded_uncertainty"),
		"tur": stated.get("tur"),
		# The TUR with no mini-game score: what the clean-TUR XP and the bench's
		# "marginal" note are judged on. Over it, "tur" is the steady-hold figure.
		"plain_tur": budget.get("tur"),
		"acceptance_limit": limit,
		"result": result,
		"traceable": traceable,
		"bench_minutes": bench_minutes,
		"standard_overdue": standard_overdue,
		# "" unless the standard is why this is not traceable.
		"standard_problem": standard_fault,
		"standard_certificate": certificates.get(standard.instrument_id, {}).get("id", "") if standard else "",
		# Set by recall() if the standard is later found out of tolerance and
		# correcting for its error changes this result.
		"suspect": false,
	}
	# Only on a unit that is also due by distance: the metres on its sticker from now on.
	if is_finite(sensor.distance_limit()):
		record["due_distance_m"] = sensor.distance_limit()
	# Only a graded row has the key (Good or better), so any other row is as it was.
	if MinigameScore.is_graded(played):
		record["grade"] = MinigameScore.grade_name(played)
	# The name they go by now, for when the farm has forgotten them.
	if robot_id == "" and performed_by.begins_with("player_"):
		record["performed_name"] = CoopUI.player_name(performed_by, self)
	if robot_id == "" and performed_by != MANAGER_ID and Cosmetics.has_cal_initials_unlock(self, performed_by):
		record["cal_initials"] = Cosmetics.player_initials(self, performed_by)
	FormC1.calibrated(self, record, robot_id, tried)
	cal_log.append(record)
	last_cal_records[instrument_id] = record
	if use_standard and robot_id == "" and performed_by != MANAGER_ID:
		_note_field_calibration(performed_by)
	if sensor.role == "standard" and traceable:
		_certify_on_bench(record, was_adjusted)
	if traceable:
		_lift_tag(instrument_id, "Calibrated")
		CertaintyCase.peel(self, record)
		if wore_sticker:
			CollapseCase.redone(self, record)
	_recall_after_robot_failure(record)
	if was_adjusted:
		_recall_lost_robot_work(record)
	_note_exposure(false, today)
	calibration_recorded.emit(record)
	Pairing.after_calibration(self, record, prior_drift)
	NpcMoods.event(self, "calibration", "good" if traceable and result == CalUncertainty.PASS else "poor", performed_by if robot_id == "" else "")
	_note_soil_excursions()
	_credibility_after_calibration(record)
	_xp_after_calibration(record, MinigameScore.xp_factor(played))
	return record


## A calibration `who` finished while in a zone is kept for the field_calibrated check. The
## farm and the dome are not the field. The host's table of places says where they are.
func _note_field_calibration(who: String, depth: int = depth_of(who)) -> void:
	FieldCalibration.note(field_calibrations, who, place_of(who), depth, GameClock.elapsed_days)


## A traceable bench calibration of a standard: it gets an in-house certificate,
## and an out-of-tolerance as-found starts a recall, as at OIRM. `was_adjusted`: it had been
## adjusted without a traceable standard since its last certificate.
func _certify_on_bench(record: Dictionary, was_adjusted: bool) -> void:
	var id: String = record["instrument_id"]
	var previous: Dictionary = certificates.get(id, {})
	var cert: Dictionary = _issue_certificate(id, record["day"], record["as_found"], record["as_left"], false, IN_HOUSE, "IH")
	cert["expanded_uncertainty"] = record["standard_uncertainty"]
	cert["k"] = CalUncertainty.coverage_factor()
	cert["reference_id"] = record["standard_id"]
	cert["reference_certificate"] = record["standard_certificate"]
	if str(record.get("cal_initials", "")) != "":
		cert["cal_initials"] = record["cal_initials"]
	if record.has("grade"):
		cert["grade"] = record["grade"]
	var by_player: String = str(record.get("performed_by", ""))
	if str(record.get("programmed_by", "")) == "" and by_player != "" and by_player != MANAGER_ID:
		var title: String = Cosmetics.skill_99_title(self, by_player)
		if title != "":
			cert["cert_title"] = title
	record["certificate"] = cert["id"]
	if was_adjusted:
		_recall_unproven(id, previous)
	elif not cert["as_found_in_tolerance"]:
		_recall_and_post(id, record["as_found"], int(previous.get("day", 0)))
	oirm_changed.emit()


## With friends in, bench work can't run past 06:00, where the day waits.
const NO_TIME_TONIGHT: String = "This would run past 06:00, and the day waits until everyone is in bed."


## With friends in: "" or why not. See CoopBeds.
func go_to_bed(player_id: String = "") -> String:
	var id: String = _player(player_id)
	# On a moon: only an expedition's camp is a bed (zones step 18).
	var on_moon: String = _moon_place_of(id)
	if on_moon != "":
		if on_moon == BeltDepth.ZONE and depth_of(id) > 0:
			return Shuttle.text("belt_claim_hub")
		if on_moon == MoonDepth.ZONE and depth_of(id) > 0:
			return Shuttle.text("moon_bed_hub")
		return _go_to_moon_camp_bed(id, on_moon)
	# Somewhere in a zone: only an open camp's hub is a bed (zones doc 6.2 and 12.4).
	var camp_zone: String = _zone_place_of(id)
	if camp_zone != "":
		return _go_to_camp_bed(id, camp_zone)
	# The host's screen is in a zone's hub but their place says otherwise: not a plain bed.
	if id == local_player_id and _scene_zone_here() != "":
		return "Your place and this scene disagree. Try again in a moment."
	# Where the local player stands is theirs to check; a guest's is checked on their screen.
	if id == local_player_id:
		var why: String = CoopBeds.here_refusal()
		if why != "":
			return why
	return CoopBeds.go_to_bed(id)


func get_up(player_id: String = "") -> String:
	var id: String = _player(player_id)
	_beds().get_up(id)
	_car_sleepers.erase(id)
	return ""


## Wake only a car sleeper. A rescue may already have put somebody else to bed.
func forget_car_bed(player_id: String) -> void:
	if _car_sleepers.has(player_id):
		get_up(player_id)


## The moon the player is on, or "".
func _moon_place_of(player_id: String) -> String:
	if not player_places.has(player_id):
		return ""
	var place: String = place_of(player_id)
	return place if Shuttle.is_away_place(place) else ""


## The zone the player is in (not the farm, the dome or a moon), or "".
func _zone_place_of(player_id: String) -> String:
	if not player_places.has(player_id):
		return ""
	var place: String = place_of(player_id)
	return "" if place in [ZonePresence.FARM, ZonePresence.DOME] or Shuttle.is_away_place(place) else place


## The zone whose hub scene is on screen, or "" (the farm, the dome, a menu, a moon).
func _scene_zone_here() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var scene: Node = tree.current_scene if tree != null else null
	if scene == null:
		return ""
	var at: Array = ZonePresence.for_scene(scene.scene_file_path)
	if at.is_empty() or str(at[0]) in [ZonePresence.FARM, ZonePresence.DOME] or Shuttle.is_away_place(str(at[0])):
		return ""
	return str(at[0])


## The beds the day waits on: CoopBeds, or the test's stand-in.
func _beds() -> Object:
	return recall_beds if recall_beds != null else CoopBeds


## Host: why `player_id` can't sleep at the camp in `zone` tonight, or "" (Camp.sleep_problem).
func camp_problem(player_id: String, zone: String, paid: bool = false) -> String:
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var near: bool = at != null and Camp.near(zone, at, Camp.HOST_REACH_SLACK_M)
	var why: String = Camp.sleep_problem(zone, camps_open.has(zone), depth_of(player_id), rover_zone == zone and rover_depth == 0, near, maxi(camp_supplies, 1 if paid else 0))
	if why != "" or paid:
		return why  # a night paid for tonight is not asked for the heater again
	return Camp.cold_problem(zone, cold_of(player_id))


## Host: the player goes to bed at the open camp of `zone`. Uses one night's supplies and
## counts the night for the quests. Alone the day ends where they stand (no rescue, no fee,
## not moved); with friends in they count as in bed, and the recall leaves them be.
func _go_to_camp_bed(player_id: String, zone: String) -> String:
	if FarmCommands.guest:
		return "Only the host's farm can end the day."
	if GameClock.paused:
		return "The clock is paused."
	# Paid for tonight already (kept until the day starts): waking and lying down again
	# at the camp costs no second supply and counts no second night.
	var paid: bool = _campers.has(player_id)
	if paid and player_id in _beds().in_bed:
		return ""
	var why: String = camp_problem(player_id, zone, paid)
	if why != "":
		return why
	return _camp_night(player_id, Camp.night_key(zone), paid)


## Host: one night at a camp for `player_id`: uses a night's supplies (not again if they
## paid for tonight already), counts it under `count_key` for the quests, and puts them to
## bed. A refusal from the beds takes the night back. `forced` is the 02:00 recall's
## auto-bed: the caller puts them to bed, so no bed is asked for here.
func _camp_night(player_id: String, count_key: String, paid: bool, forced: bool = false) -> String:
	if player_id in _beds().in_bed:
		return "You are in bed already."
	var counted: bool = player_id != MANAGER_ID and not paid
	if not paid:
		camp_supplies -= 1
		_campers[player_id] = true
	if counted:
		var done: Dictionary = (action_counts.get_or_add(player_id, {}) as Dictionary).get_or_add(count_key, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
	camps_changed.emit()
	if forced:
		return ""
	var refused: String = _beds().go_to_bed(player_id)
	if refused != "":
		if not paid:
			camp_supplies += 1  # the night did not happen
			_campers.erase(player_id)
		if counted:
			var undone: Dictionary = (action_counts[player_id] as Dictionary)[count_key]
			undone["count"] = int(undone["count"]) - 1
		camps_changed.emit()
	return refused


## Host: the traveller on `moon` goes to bed at its camp: the same night as the Lava
## Tubes camp (one shared supply, counted for the quests as EXPEDITION_NIGHT_COUNT, no
## fee), but only on an expedition and at an open camp. The host cannot know where a
## moon walker stands, so the reach to the camp is checked by the hub on the walker's own
## screen, as the console's is (DeimosHub).
func _go_to_moon_camp_bed(player_id: String, moon: String) -> String:
	if FarmCommands.guest:
		return "Only the host's farm can end the day."
	if GameClock.paused:
		return "The clock is paused."
	var paid: bool = _campers.has(player_id)
	if paid and player_id in _beds().in_bed:
		return ""
	var why: String = Camp.moon_sleep_problem(moon, camps_open.has(moon), Shuttle.is_expedition(shuttle_trips.get(player_id, {})), maxi(camp_supplies, 1 if paid else 0))
	if why != "":
		return why
	if player_id in _beds().in_bed:
		return "You are in bed already."
	if not paid and player_id != MANAGER_ID:
		# The job's next step is open before the night is counted (a count is kept from
		# the step opening).
		update_quests([], false)
	var problem: String = _camp_night(player_id, Camp.EXPEDITION_NIGHT_COUNT, paid)
	if problem == "" and moon == Shuttle.OUTER_MOONS:
		_reset_moon_dose(player_id)
	return problem


## `scene_path` is the hub, at its first depth, of a zone whose camp the farm has opened:
## the one scene where a bed is not on the farm (CoopBeds.scene_refusal).
func camp_scene_open(scene_path: String) -> bool:
	var at: Array = ZonePresence.for_scene(scene_path)
	return not at.is_empty() and int(at[1]) == 0 and camps_open.has(str(at[0]))


## The player is asleep at a camp or in the elevator car tonight: the recall does not warn or carry them out.
func is_camping(player_id: String) -> bool:
	return (_campers.has(player_id) or _car_sleepers.has(player_id)) and player_id in _beds().in_bed


## Host: the farm opens the camp of `zone` (a quest does, Camp). Returns "" or why not.
func open_camp(zone: String) -> String:
	if FarmCommands.guest:
		return "Only the host's farm opens a camp."
	if not Camp.has_camp(zone):
		return "That zone has no camp."
	if not camps_open.has(zone):
		camps_open.append(zone)
		camps_open.sort()
		camps_changed.emit()
	return ""


## Host: the farm buys a night's supplies at the camp, for the player there (`player_id`
## is filled in by FarmCommands). Returns "" or why not (Camp.buy_problem). Paid once from
## the shared wallet.
func buy_camp_supplies(player_id: String = "") -> String:
	var zone: String = _zone_place_of(player_id)
	if zone == "":
		return Camp.buy_problem("", false, "", 0, camp_supplies, credits, false)
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var near: bool = rover_zone == zone and rover_depth == 0 and at != null and Camp.near(zone, at, Camp.HOST_REACH_SLACK_M)
	var reason: String = Camp.buy_problem(zone, camps_open.has(zone), zone, depth_of(player_id), camp_supplies, credits, near)
	if reason != "":
		return reason
	add_credits(-Camp.SUPPLY_COST_CREDITS)
	camp_supplies += 1
	camps_changed.emit()
	return ""


## "" or why not. See CoopWalkers.
func get_out_of_rover(x: float, z: float, player_id: String = "") -> String:
	SaveGame.saving.emit()  # the rover says where it is
	return _walkers().get_out(_player(player_id), x, z)


func get_into_rover(player_id: String = "") -> String:
	SaveGame.saving.emit()
	var who: String = _player(player_id)
	# Slice 367: someone on foot in the tunnels boards the trip rover, not the farm's
	# tractor: its lock and its job are not theirs.
	var in_zone: bool = _walkers().is_in_zone(who)
	if not in_zone:
		var locked: String = tractor_lock_for(who)
		if locked != "":
			return locked
	var problem: String = _walkers().get_in(who)
	if problem == "" and not in_zone:
		tractor_boarded(who)
	return problem


func ride_rover(rover_id: String, player_id: String = "") -> String:
	SaveGame.saving.emit()
	var locked: String = tractor_board_refusal(player_id, rover_id)
	if locked != "":
		return locked
	return _walkers().ride(_player(player_id), rover_id)


func hop_off_rover(x: float, z: float, player_id: String = "") -> String:
	SaveGame.saving.emit()
	return _walkers().hop_off(_player(player_id), x, z)


# --- Slice 336: earn the tractor ---------------------------------------------

## The real new game's start: the first job step, and the host on foot beside
## the parked rover. Not part of new_farm, so test fixtures keep a working tractor.
func begin_tractor_job() -> void:
	tractor_job = TRACTOR_JOB_WALK
	_tractor_walked_m = 0.0
	_tractor_start = Vector3.INF
	post_phone(TRACTOR_JOB_LINE)
	tractor_job_changed.emit()
	_walkers().stand_host_for_tractor()

## True while the host's rover (rover_1) is locked: before the fit is done.
func tractor_locked(rover_id: String = ROVER) -> bool:
	return rover_id == ROVER and tractor_job < TRACTOR_JOB_BOARD


## "" if `player_id` may board `rover_id`, else why not. The lock is only on the
## host's rover; a guest asking to ride it hears that the host is still earning it.
func tractor_board_refusal(player_id: String, rover_id: String) -> String:
	if not tractor_locked(rover_id):
		return ""
	if _player(player_id) == HOST_PLAYER_ID and rover_for(player_id) == rover_id:
		return TRACTOR_LOCK_TEXT
	return TRACTOR_GUEST_TEXT


## The host rover is locked for this player (their own rover is the host's).
func tractor_lock_for(player_id: String = "") -> String:
	return tractor_board_refusal(player_id, rover_for(player_id))


## The current step's line for the HUD hint line, or "" when there is no job: the one thing to
## do next, from where the host stands. A key is named only where it works. [PLACEHOLDER] words.
## A guest hears what they can do meanwhile, until the part is fitted.
func tractor_hint(player_id: String = "") -> String:
	if tractor_job >= TRACTOR_JOB_DONE:
		return ""
	if _player(player_id) != HOST_PLAYER_ID:
		return "" if not tractor_locked() else "Your own rover drives now: %s, and %s tills. The host is fetching a part for theirs." % [
			Controls.move_prompt(), Controls.prompt(&"rover_till")]
	match tractor_job:
		TRACTOR_JOB_WALK:
			return "Use %s to walk to %s" % [Controls.move_prompt(), TRACTOR_ERRAND_NAME]
		TRACTOR_JOB_RUN:
			return "Hold %s to run to %s" % [Controls.prompt(&"walk_run"), TRACTOR_ERRAND_NAME]
		TRACTOR_JOB_PICK_UP:
			if not _tractor_near(tractor_errand_at(), TRACTOR_REACH_M):
				return "Go back to %s for the %s" % [TRACTOR_ERRAND_NAME, TRACTOR_PART_NAME]
			return "Press %s to pick up the %s" % [Controls.prompt(&"interact"), TRACTOR_PART_NAME]
		TRACTOR_JOB_INVENTORY:
			return "Press %s to check your inventory" % Controls.prompt(&"inventory")
		TRACTOR_JOB_FIT:
			if not tractor_in_reach():
				return "Take the %s back to the tractor" % TRACTOR_PART_NAME
			return "Press %s to fit the %s" % [Controls.prompt(&"interact"), TRACTOR_PART_NAME]
		TRACTOR_JOB_BOARD:
			if not tractor_in_reach():
				return "Go back to the tractor. It starts now"
			return "Press %s to get in" % Controls.prompt(&"get_out_in")
	return ""


## Whether the host stands close enough to the tractor to fit the part or get in.
func tractor_in_reach() -> bool:
	var rover_at: Vector3 = parked_rover_transform(ROVER).origin
	return _tractor_near(Vector2(rover_at.x, rover_at.z), CoopWalkers.REACH_M)


## Whether the host stands within `reach_m` of `at` (x, z). Where they are not known, true.
func _tractor_near(at: Vector2, reach_m: float) -> bool:
	var standing: Variant = standing_at(HOST_PLAYER_ID)
	return not standing is Vector3 or Vector2((standing as Vector3).x, (standing as Vector3).z).distance_to(at) <= reach_m


## The controls, said once at the first boarding, with this player's own keys. [PLACEHOLDER]
func tractor_controls_line() -> String:
	return TRACTOR_CONTROLS_START + "%s. Till the soil: %s. Get out: %s. Tool roll: %s." % [Controls.move_prompt(),
		Controls.prompt(&"rover_till"), Controls.prompt(&"get_out_in"), Controls.prompt(&"inventory")]


## The bottom hint from the first drive to the first planted cell: which key tills, then that the
## same key plants. "" once anything was ever planted, and on a farm that had a tilled cell before
## the controls line was ever said. `under` is the FarmGrid.Tile under this player's rover. A guest
## has no count of plantings, so it hears of tilling only. [PLACEHOLDER] words.
func first_plant_hint(player_id: String, under: int) -> String:
	var who: String = _player(player_id)
	if tractor_lock_for(who) != "" or tractor_job < TRACTOR_JOB_DONE or not plantings.is_empty():
		return ""
	for planter: String in action_counts:
		if action_count("plant_crop", planter) > 0:
			return ""
	if tilled_cells.is_empty():
		return ("Press %s to till the soil under you" if under == FarmGrid.Tile.SOIL_UNTILLED else "Drive onto the field and press %s to till the soil") % Controls.prompt(&"rover_till")
	if FarmCommands.guest or not phone_log.any(func(line: String) -> bool: return line.begins_with(TRACTOR_CONTROLS_START)):
		return ""
	return ("Press %s again to plant %s" if under == FarmGrid.Tile.SOIL_TILLED else "Drive back onto the tilled cell and press %s to plant %s") % [Controls.prompt(&"rover_till"), crop_name(current_seed())]


## What the host on foot must do before the tractor will take them, or "" when it is not
## locked for this player. Not yet picked up: fetch the part. Picked up: fit it.
func tractor_errand_line(player_id: String = "") -> String:
	if not tractor_locked() or _player(player_id) != HOST_PLAYER_ID:
		return ""
	if tractor_job >= TRACTOR_JOB_INVENTORY or tractor_has_part(player_id):
		return "The %s is in your pack. Fit it at the tractor first." % TRACTOR_PART_NAME
	return "The tractor needs a %s. Fetch it from %s first." % [TRACTOR_PART_NAME, TRACTOR_ERRAND_NAME]


## Where the errand place is (x, z), or INF.
func tractor_errand_at() -> Vector2:
	return StationLayout.site_at(TRACTOR_ERRAND_SITE)


## Whether the host carries the part.
func tractor_has_part(player_id: String = "") -> bool:
	return _player(player_id) == HOST_PLAYER_ID and int(walk_collectibles.get(TRACTOR_PART_ID, 0)) > 0


func _tractor_set(step: int) -> void:
	if tractor_job == step:
		return
	tractor_job = step
	tractor_job_changed.emit()


func _tractor_only_host(player_id: String) -> String:
	return "" if _player(player_id) == HOST_PLAYER_ID else TRACTOR_GUEST_TEXT


## Notes one on-foot move of the host.
## Guests never advance the job: anyone else is refused at once.
func tractor_note_move(player_id: String, from: Vector3, to: Vector3) -> void:
	if _player(player_id) != HOST_PLAYER_ID or FarmCommands.guest:
		return
	if not from.is_finite() or not to.is_finite():
		return
	if _tractor_start == Vector3.INF:
		_tractor_start = from
	var step_m: float = Vector2(to.x - from.x, to.z - from.z).length()
	if step_m <= 0.0:
		return
	if tractor_job == TRACTOR_JOB_WALK:
		_tractor_walked_m += step_m
		if _tractor_walked_m >= TRACTOR_WALK_M or (_tractor_start != Vector3.INF and Vector2(to.x - _tractor_start.x, to.z - _tractor_start.z).length() >= TRACTOR_WALK_M):
			_tractor_set(TRACTOR_JOB_RUN)
	tractor_note_position(player_id, to)


## Notes where the host stands: reaching the place ends the way there, walked or run.
func tractor_note_position(player_id: String, at: Vector3) -> void:
	if _player(player_id) != HOST_PLAYER_ID or tractor_job > TRACTOR_JOB_RUN:
		return
	var site: Vector2 = tractor_errand_at()
	if site == Vector2.INF:
		return
	if Vector2(at.x, at.z).distance_to(site) <= TRACTOR_REACH_M:
		_tractor_set(TRACTOR_JOB_PICK_UP)


## Host: picks the part up at the errand place (x, z). "" or why not.
func tractor_pick_up(x: float, z: float, player_id: String = "") -> String:
	var host_problem: String = _tractor_only_host(player_id)
	if host_problem != "":
		return host_problem
	if tractor_job != TRACTOR_JOB_PICK_UP:
		return "There is nothing to pick up yet."
	var site: Vector2 = tractor_errand_at()
	if site == Vector2.INF or Vector2(x, z).distance_to(site) > TRACTOR_REACH_M:
		return "The %s is at %s." % [TRACTOR_PART_NAME, TRACTOR_ERRAND_NAME]
	walk_collectibles[TRACTOR_PART_ID] = int(walk_collectibles.get(TRACTOR_PART_ID, 0)) + 1
	_tractor_set(TRACTOR_JOB_INVENTORY)
	return ""


## Host: the tool roll was opened. "" or why not.
func tractor_inventory_opened(player_id: String = "") -> String:
	var host_problem: String = _tractor_only_host(player_id)
	if host_problem != "":
		return host_problem
	if tractor_job == TRACTOR_JOB_INVENTORY and tractor_has_part(player_id):
		_tractor_set(TRACTOR_JOB_FIT)
	return ""


## Host: fits the part at the tractor (x, z). Consumes it and unlocks it.
func tractor_fit(x: float, z: float, player_id: String = "") -> String:
	var host_problem: String = _tractor_only_host(player_id)
	if host_problem != "":
		return host_problem
	# The tool roll step teaches a key. Someone who walks straight back with the part may fit it.
	if tractor_job != TRACTOR_JOB_FIT and tractor_job != TRACTOR_JOB_INVENTORY:
		return "There is nothing to fit yet."
	if not tractor_has_part(player_id):
		return "You need the %s." % TRACTOR_PART_NAME
	var rover_at: Vector3 = parked_rover_transform(ROVER).origin
	if Vector2(rover_at.x, rover_at.z).distance_to(Vector2(x, z)) > TRACTOR_REACH_M:
		return "Fit the part at the tractor."
	var left: int = int(walk_collectibles.get(TRACTOR_PART_ID, 0)) - 1
	if left > 0:
		walk_collectibles[TRACTOR_PART_ID] = left
	else:
		walk_collectibles.erase(TRACTOR_PART_ID)
	post_phone(TRACTOR_FITTED_LINE)
	_tractor_set(TRACTOR_JOB_BOARD)
	return ""


## Host: the first boarding after the fit finishes the job and says the controls.
## Returns true only on that first boarding.
func tractor_boarded(player_id: String = "") -> bool:
	if _player(player_id) != HOST_PLAYER_ID or tractor_job != TRACTOR_JOB_BOARD:
		return false
	post_phone(tractor_controls_line())
	_tractor_set(TRACTOR_JOB_DONE)
	return true


func _player(player_id: String) -> String:
	return player_id if player_id != "" else local_player_id


func rover_grade(rover_id: String) -> String:
	return rover_grades.get(_tank_id(rover_id), {}).get("first_grade", MinigameScore.UNGRADED)


## The farm checks the same parked tractor when offering and finishing the job.
func tractor_problem(rover_id: String, who: String) -> String:
	if tractor_job != TRACTOR_JOB_DONE:
		return "Finish the tractor errand first."
	if who == MANAGER_ID or rover_id == TUNNEL_ROVER or (rover_id != ROVER and not rover_owners.has(rover_id)) or owner_of_rover(rover_id) != who:
		return "Choose your own tractor."
	if place_of(who) != ZonePresence.FARM or not fuel_actor_near(who, rover_id):
		return "Stand beside your tractor."
	var rovers: Node = rovers_node if rovers_node != null else CoopRovers
	if rovers.driver(rover_id) != "" or is_autopilot_moving(rover_id):
		return "Park your tractor first."
	return ""


func tractor_offer(rover_id: String) -> String:
	if not rover_grades.has(rover_id):
		return "Set up the wheels"
	var record: Dictionary = rover_grades[rover_id]
	if record.overhaul == "pending":
		return "Set up the wheels again"
	if record.overhaul == "" and record.first_grade != MinigameScore.RARE:
		return "Overhaul the tractor"
	return ""


func setup_tractor(rover_id: String, player_id: String, score: int = MinigameScore.SKIPPED) -> Dictionary:
	var problem: String = tractor_problem(rover_id, player_id)
	if FarmCommands.guest or problem != "":
		return {"ok": false, "reason": problem}
	var record: Dictionary = rover_grades.get(rover_id, {})
	var answer: Dictionary = _settle_setup(record, "tractor", player_id, score)
	if answer.ok:
		rover_grades[rover_id] = record
		workshop_changed.emit()
	return answer


func overhaul_tractor(rover_id: String, player_id: String) -> String:
	if FarmCommands.guest:
		return "Ask the host."
	var problem: String = tractor_problem(rover_id, player_id)
	if problem == "":
		problem = _buy_overhaul(rover_grades.get(rover_id, {}), "tractor")
	if problem == "":
		workshop_changed.emit()
	return problem


## Only the sender's reply reveals the grade. Sync may arrive first.
func _settle_setup(record: Dictionary, kind: String, player_id: String, score: int) -> Dictionary:
	var retry: bool = record.get("overhaul") == "pending"
	if record.has("first_grade") and not retry:
		return {"ok": false, "reason": "This %s already has a grade." % kind}
	var grade: String = MinigameScore.unit_grade(score)
	var kept: bool = retry and not MinigameScore.improves_unit(grade, record.first_grade)
	if not kept:
		record.first_grade = grade
		record.graded_by = player_id
		record.graded_name = CoopUI.player_name(player_id, self)
	record.overhaul = "used" if retry else ""
	return {"ok": true, "unit_grade": record.first_grade, "graded_name": record.graded_name, "grade_kept": kept}


func _buy_overhaul(record: Dictionary, kind: String) -> String:
	if not record.has("first_grade"):
		return "Set up the joints first." if kind == "robot" else "Set up the wheels first."
	if record.overhaul != "":
		return "This %s has already had its overhaul." % kind
	if record.first_grade == MinigameScore.RARE:
		return "This %s already has the top grade." % kind
	var price: int = DriftingSensor.overhaul_cost()
	if credits < price:
		return _short_for_overhaul(price)
	# Mark the paid try before either signal can start another purchase.
	record.overhaul = "pending"
	add_credits(-price)
	return ""


func _short_for_overhaul(price: int) -> String:
	return "An overhaul costs %s CR. You have %s CR." % [SP811.integer(price), SP811.integer(credits)]


## The host sells one fresh try. Mark it before the payment signals to listeners.
func overhaul_unit(instrument_id: String, player_id: String = "") -> String:
	var unit: DriftingSensor = get_sensor(instrument_id)
	if unit == null or unit.first_grade == "":
		return "That instrument cannot be overhauled."
	if unit.overhaul != "":
		return "This unit has already had its overhaul."
	if unit.grade_due():
		return "Calibrate this unit first."
	if not unit.can_overhaul():
		return "This unit already has the top grade."
	var price: int = DriftingSensor.overhaul_cost()
	if credits < price:
		return _short_for_overhaul(price)
	var problem: String = bench_problem(instrument_id, player_id)
	if problem != "":
		return problem
	unit.overhaul = "pending"
	add_credits(-price)
	return ""


## The player's bench calibration: calibrate() against the standard, then the
## bench time passes on the game clock (instruments keep drifting meanwhile).
## The record gains "bench_minutes". `performed_by` is as in calibrate(). A
## refused calibration takes no time.
func calibrate_at_bench(instrument_id: String, performed_by: String = "") -> Dictionary:
	var sensor: DriftingSensor = get_sensor(instrument_id)
	if sensor == null:
		return {}
	var minutes: float = sensor.bench_minutes * skill_factor("bench_time", performed_by)
	if GameClock.waits_within(minutes / 1440.0):
		return { "ok": false, "refused": true, "reason": NO_TIME_TONIGHT }
	var settling: bool = sensor.grade_due()
	var previous_grade: String = sensor.first_grade
	var record: Dictionary = calibrate(instrument_id, performed_by, true, minutes)
	if record.is_empty() or record.get("refused", false):
		return record
	# Only the player whose calibration settled the grade gets the reveal, in this reply. By design
	# every other player, even one with this instrument open at the bench, just sees the settled grade
	# after the sync: the reveal is never put in the synced log. A sync may reach the bench first.
	if settling and not sensor.grade_due():
		record = record.duplicate()
		record["unit_grade"] = sensor.first_grade
		record["graded_name"] = sensor.graded_name
		record["grade_kept"] = previous_grade == sensor.first_grade
	if minutes > 0.0:
		GameClock.advance(minutes / 1440.0)
	return record


## Lets the ground water rise in the pits as time passes: the host's clock only, in
## steps of SEEP_STEP_DAYS, so a long sleep fills them at once.
func _seep_pits(delta_days: float) -> void:
	if FarmCommands.guest or dug.is_empty() or _seep_full:
		return
	_seep_days += delta_days
	if _seep_days >= SEEP_STEP_DAYS:
		_set_seep(PitWater.seep(pit_seep, dug, _seep_days))
		_seep_days = 0.0


## Takes this as the ground water. A step of time says so only when the water shows
## a change (each centimeter, or a pit reaching its end level); with `any_change`, as
## after digging, any change in the numbers is said, and no change is not.
func _set_seep(next: Dictionary[Vector2i, float], any_change: bool = false) -> void:
	var shows: bool = next != pit_seep if any_change else PitWater.shown(next, dug) != PitWater.shown(pit_seep, dug)
	_seep_full = next == pit_seep
	pit_seep = next
	if shows:
		pit_seep_changed.emit()


func _on_time_advanced(delta_days: float) -> void:
	if FarmCommands.guest:
		return
	_hold_relay_lock()
	_hold_waiting_standards()
	_post_storm_forecast()
	Molts.tick(self, delta_days)
	var errors_before: Dictionary = Pairing.errors(self)
	for id: Variant in sensors:
		if is_in_service(str(id)) and not is_relay_locked(str(id)) and not standard_awaits_service(str(id)):
			(sensors[id] as DriftingSensor).advance_days(delta_days)
	Pairing.tick(self, delta_days, errors_before)
	SpiderLine.tick(self)
	SpiderCare.tick(self)
	_draw_cistern(delta_days)
	BarrelCase.fill(self, delta_days)
	TransferCase.tick(self)
	FormC1.tick(self)
	WellRig.tidy(self)
	_seep_pits(delta_days)
	_note_soil_excursions()
	# At 06:00 the cards wait for _on_day_started, so what they change counts
	# toward the new day.
	if fmod(GameClock.elapsed_days, 1.0) != 0.0:
		_run_robot_cards()
		ElevatorTop.forget_the_awake(self)
	_note_flare_start(delta_days)
	_judge_debris(delta_days)
	if drop_pod_present and GameClock.elapsed_days >= _drop_pod_departure_at:
		drop_pod_present = false
		drop_pod_changed.emit(false)
		post_phone("AUD-1T: Departing. Please remain compliant in our absence.")
	_end_due_trips()
	_tick_expeditions()
	_tick_recall()
	check_olympus_heat()


# --- Kestrel (section 1.7) ----------------------------------------------------

func _flare_number(key: String, fallback: float) -> float:
	return DataManager.get_number(DRIFT_TABLE, "flares/" + key, fallback)


## True if a solar flare comes on this day's night. The schedule follows the
## clock alone, so it needs no saving.
func is_flare_day(day: int) -> bool:
	var since: int = day - int(_flare_number("first_day", 10.0))
	return since >= 0 and since % maxi(int(_flare_number("period_days", 7.0)), 1) == 0


## When this day's flare starts, in elapsed days.
func _flare_start(day: int) -> float:
	return GameClock.elapsed_at_hour(day, _flare_number("start_hour", 20.0))


## Kestrel is at the dome only while a flare lasts.
func kestrel_present() -> bool:
	var day: int = GameClock.get_day_index()
	if not is_flare_day(day):
		return false
	var since: float = GameClock.elapsed_days - _flare_start(day)
	return since >= 0.0 and since < _flare_number("duration_hours", 6.0) / GameClock.HOURS_PER_DAY


func _note_flare_start(delta_days: float) -> void:
	if kestrel_present() and GameClock.elapsed_days - delta_days < _flare_start(GameClock.get_day_index()):
		# One line: the first flare night the farm experiences leads with the green sky (nobody has
		# a flare_night count yet), whichever day that is: a sleep or a save past day 10 still gets it.
		# Her paper on Taddy's board, each flare night until somebody signs it. In the same line: a place
		# shows one phone line at a time, and a second one would take the warning's place.
		var paper: String = ""
		if BurrowCase.ORDER.find(burrow_end_stage) >= BurrowCase.ORDER.find("walkout") and burrow_end_state["signed"] == 0:
			paper = " " + BurrowPaper.line("kestrel_sign" if ZoneSign.is_up(self) else "kestrel")
		post_phone("%sSolar flare tonight. Kestrel is at the dome airlock.%s" % [
			FIRST_FLARE_LINE + " " if _flare_nights_counted() == 0 else "", paper])
		# The page of letters files a line under the name it starts with, so hers goes there by itself.
		if paper != "":
			Letters.keep(self, paper.strip_edges())
		# Host only (guests follow the clock): one count of a flare night for the host, which
		# Kestrel's quest first_flare_night offers on. A guest's count would only be a second one.
		if not FarmCommands.guest:
			_count_quest_action(local_player_id, FLARE_NIGHT_COUNT)
			NpcMoods.event(self, "flare", "", "")


## Flare nights counted for any player on this farm.
func _flare_nights_counted() -> int:
	var total: int = 0
	for who: Variant in action_counts:
		total += int((action_counts[who] as Dictionary).get(FLARE_NIGHT_COUNT, {}).get("count", 0))
	return total


## Standards Kestrel sells, in data order (owned ones included). A standard
## earned by the OIRM contract is Bram's to sell.
func kestrel_catalog() -> Array[String]:
	var ids: Array[String] = []
	for id: String in all_standard_ids():
		if (sensors[id] as DriftingSensor).seller == "kestrel" and not _is_contract_stock(id):
			ids.append(id)
	return ids


## Why Kestrel can't sell this standard right now, or "" if it's for sale.
func kestrel_purchase_problem(standard_id: String) -> String:
	if not kestrel_present():
		return "Kestrel only comes on solar flare nights."
	if not standard_id in kestrel_catalog():
		return "Kestrel doesn't have that."
	return _purchase_problem(standard_id)


## Buys a standard from Kestrel. Returns "" on success, or the reason it can't
## happen. It comes with no certificate, so it is due at OIRM at once, and work
## done with it is not traceable until OIRM has certified it.
func buy_from_kestrel(standard_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can buy equipment."
	var problem: String = kestrel_purchase_problem(standard_id)
	if problem != "":
		return problem
	var sensor: DriftingSensor = get_sensor(standard_id)
	_take_standard(standard_id)
	sensor.cal_due_day = GameClock.get_day_index()
	post_phone("KESTREL: One %s. No certificate. Just a number you can poke.%s" % [
		sensor.short_name, _put_units_in_service(standard_id)[1]])
	if standard_id == contract_standard_id() and contract_state == "active":
		contract_state = "fulfilled"
		credibility_changed.emit(credibility)
		post_phone("OIRM CONTRACT closed: the %s is already on the colony." % instrument_name(standard_id))
	_award_lab_xp("buy_standard", player_id, calibration_xp_scale(standard_id))
	_count_quest_action(_player(player_id), TEST_POD_KESTREL_COUNT)
	_count_quest_action(_player(player_id), FLARE_BUY_COUNT)
	NpcMoods.event(self, "purchase", "", _player(player_id))
	upgrades_changed.emit()
	oirm_changed.emit()
	return ""


## The live slings in Kestrel's case, in data order (ones the farm holds included). They are the
## only source of the silk that The Gossamer Link, The Larder and The Intrinsic Silk Standard ask for.
func kestrel_spiders() -> Array[String]:
	var ids: Array[String] = []
	for id: StringName in DataManager.get_ids(ECONOMY_TABLE, "kestrel_spiders"):
		ids.append(String(id))
	return ids


## A sling's price in credits, moved by Kestrel's mood as the standards' prices are.
func kestrel_spider_credits(species_id: String) -> int:
	return roundi(float(_kestrel_spider(species_id).get("price_credits", 0)) * npc_price_scale("kestrel"))


func kestrel_spider_price_text(species_id: String) -> String:
	return "%s CR + %s crystal ore" % [SP811.integer(kestrel_spider_credits(species_id)),
		SP811.integer(int(_kestrel_spider(species_id).get("price_ore", 0)))]


## "needs lab level 48" while the sling's lab gate is shut, or "".
func kestrel_spider_note(species_id: String) -> String:
	return lab_gate_note(str(_kestrel_spider(species_id).get("lab_gate", "")))


## Why Kestrel can't sell this sling right now, or "" if it's for sale. Its lines are [PLACEHOLDER].
func kestrel_spider_problem(species_id: String) -> String:
	if not kestrel_present():
		return "Kestrel only comes on solar flare nights."
	var row: Dictionary = _kestrel_spider(species_id)
	if row.is_empty():
		return "Kestrel doesn't have that."
	var label: String = Substrates.species_name(species_id)
	if is_caught(species_id):
		return "The %s already has its tank in the dome." % label
	var gate: String = lab_gate_problem(str(row["lab_gate"]), "The " + label)
	if gate != "":
		return gate
	if credits < kestrel_spider_credits(species_id) or crystal_ore < int(row["price_ore"]):
		return "Costs %s; you have %s CR and %s crystal ore." % [
			kestrel_spider_price_text(species_id), SP811.integer(credits), SP811.integer(crystal_ore)]
	return ""


## Host: buys a live sling from Kestrel. It goes to its own dome tank through catch_species, like any
## caught tarantula, so each species is sold once. Returns "" or why not. Not a standard, so it counts
## for none of the quests that ask for one.
func buy_kestrel_spider(species_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can buy a tarantula."
	var problem: String = kestrel_spider_problem(species_id)
	if problem != "":
		return problem
	var price: int = kestrel_spider_credits(species_id)
	if not catch_species(species_id, KESTREL_ORIGIN):
		return "Kestrel doesn't have that."
	add_credits(-price)
	crystal_ore -= int(_kestrel_spider(species_id)["price_ore"])
	ore_changed.emit(crystal_ore)
	post_phone("KESTREL: One %s. No papers. It bites, so that part is genuine." % Substrates.species_name(species_id)) # [PLACEHOLDER]
	NpcMoods.event(self, "purchase", "", _player(player_id))
	return ""


func _kestrel_spider(species_id: String) -> Dictionary:
	return DataManager.get_record(ECONOMY_TABLE, StringName(species_id), "kestrel_spiders")


# --- Skills (section 2) -------------------------------------------------------

func skill_ids() -> Array[String]:
	var out: Array[String] = []
	for skill: Dictionary in DataManager.get_records(SKILLS_TABLE, "skills"):
		out.append(str(skill["id"]))
	return out


## True for a skill the whole farm shares; false for one each player has.
func is_farm_skill(skill_id: String) -> bool:
	return DataManager.get_record(SKILLS_TABLE, skill_id, "skills").get("scope", "") == "farm"


## `player_id` "" means the local player; it makes no difference to a farm skill.
func skill_xp(skill_id: String, player_id: String = "") -> int:
	if is_farm_skill(skill_id):
		return int(farm_skill_xp.get(skill_id, 0))
	var own: Dictionary = player_skill_xp.get(local_player_id if player_id == "" else player_id, {})
	return int(own.get(skill_id, 0))


func skill_level(skill_id: String, player_id: String = "") -> int:
	return _level_for_xp(skill_xp(skill_id, player_id))


## What is left of a base amount at the player's level: 1.0 at level 1, less
## the level's share of the effect's `full` cut, never under `floor`
## (data/skills.json). A converted save's floor share counts if it is larger.
## An effect with a `legacy_skill` (the skill that had it before) uses the
## larger share of the two skills, each with its floor.
func skill_factor(effect_id: String, player_id: String = "") -> float:
	var effect: Dictionary = DataManager.get_record(SKILLS_TABLE, effect_id, "effects")
	if effect.is_empty():
		return 1.0
	var share: float = 0.0
	for skill: String in _effect_skills(effect):
		share = maxf(share, maxf(effect_share(skill_level(skill, player_id)), effect_floor(skill, player_id)))
	return maxf(float(effect.get("floor", 0.0)), 1.0 - float(effect["full"]) * share)


## The skill that owns an effect, then its legacy_skill if it has one.
func _effect_skills(effect: Dictionary) -> Array[String]:
	var out: Array[String] = [str(effect["skill"])]
	var legacy: String = str(effect.get("legacy_skill", ""))
	if legacy != "" and not legacy in out:
		out.append(legacy)
	return out


## The smallest skill_factor() of any player the farm knows, for what belongs to
## the whole farm and no one player does.
func best_skill_factor(effect_id: String) -> float:
	var best: float = skill_factor(effect_id)
	for player: String in _known_players():
		best = minf(best, skill_factor(effect_id, player))
	return best


## Every player this farm holds anything for: the local one, and whoever has XP,
## a floor, a count or a guest's place here.
func _known_players() -> Array[String]:
	var out: Array[String] = [local_player_id]
	for id: Variant in player_skill_xp.keys() + guest_ids.values() + action_counts.keys() + skill_effect_floor.keys() + field_calibrations.keys() + player_pets.keys():
		if id is String and id != "" and not id in out:
			out.append(id)
	return out


## The share (0 to 1) of an effect's full cut that `level` has: straight lines
## between the rows of level_curve/effect_share, which start at level 1.
func effect_share(level: int) -> float:
	var rows: Variant = DataManager.get_value(SKILLS_TABLE, "level_curve/effect_share", [])
	if not rows is Array:
		return 0.0
	var last_level: float = 1.0
	var last_share: float = 0.0
	for row: Dictionary in rows:
		var at: float = float(row["level"])
		var share: float = float(row["share"])
		if level <= at:
			return share if at <= last_level else lerpf(last_share, share, (level - last_level) / (at - last_level))
		last_level = at
		last_share = share
	return last_share


## The share a save from the 10-level curve keeps for this skill, or 0.
func effect_floor(skill_id: String, player_id: String = "") -> float:
	var owner_id: String = "" if is_farm_skill(skill_id) else (local_player_id if player_id == "" else player_id)
	var own: Dictionary = skill_effect_floor.get(owner_id, {})
	return clampf(float(own.get(skill_id, 0.0)), 0.0, 1.0)


func has_skill_unlock(unlock_id: String, player_id: String = "") -> bool:
	var unlock: Dictionary = DataManager.get_record(SKILLS_TABLE, unlock_id, "unlocks")
	if unlock.is_empty():
		return false
	# An unlock may name several skills (requires: { "building": 50, "decorating": 30 }): all must hold.
	if unlock.has("requires"):
		return unlock["requires"] is Dictionary and skills_meet(unlock["requires"], player_id)
	if not unlock.has("skill"):
		return false
	return skill_level(str(unlock["skill"]), player_id) >= int(unlock["level"])


## True when the player has every skill of `requires` ({ skill id: level }) at
## its level. An unknown skill never holds. Empty holds.
func skills_meet(requires: Dictionary, player_id: String = "") -> bool:
	for skill: Variant in requires:
		if not str(skill) in skill_ids() or skill_level(str(skill), player_id) < int(requires[skill]):
			return false
	return true


## The ten-level bands (1-10, 11-20, ... 91-99) of a skill's training table
## (data/skills.json) that fewer than two different sources cover: Ryan's rule
## is a new activity every 2 to 5 levels and never ten levels of the same thing.
## A band counts the sources whose tier has begun (min_level) by its last level.
func training_gaps(skill_id: String) -> Array[String]:
	return training_gaps_in(DataManager.get_record(SKILLS_TABLE, skill_id, "skills").get("training", []))


## training_gaps() for any table of { min_level, xp, source } rows.
func training_gaps_in(table: Array) -> Array[String]:
	var gaps: Array[String] = []
	for first: int in range(1, max_skill_level(), 10):
		var last: int = mini(first + 9, max_skill_level())
		var seen: Dictionary = {}
		for tier: Dictionary in table:
			if int(tier.get("min_level", 1)) <= last:
				seen[str(tier.get("source", ""))] = true
		if seen.size() < 2:
			gaps.append("%d-%d" % [first, last])
	return gaps


## Line for the skills view: "Calibration  level 2  (60 XP, 150 for level 3)".
func skill_text(skill_id: String, player_id: String = "") -> String:
	var level: int = skill_level(skill_id, player_id)
	var xp: int = skill_xp(skill_id, player_id)
	var progress: String = ("%s XP, top level" % SP811.integer(xp) if level >= max_skill_level()
		else "%s XP, %s for level %s" % [SP811.integer(xp), SP811.integer(xp_for_level(level + 1)), SP811.integer(level + 1)])
	return "%s  level %s  (%s)%s" % [
		DataManager.get_record(SKILLS_TABLE, skill_id, "skills").get("display_name", skill_id),
		SP811.integer(level), progress, "  farm" if is_farm_skill(skill_id) else ""]


## What the skill does at this level, and what it unlocks, for the skills view.
func skill_effects_text(skill_id: String, player_id: String = "") -> String:
	var parts: PackedStringArray = []
	for effect: Dictionary in DataManager.get_records(SKILLS_TABLE, "effects"):
		if skill_id in _effect_skills(effect):
			parts.append("%s %s %% of base" % [effect["display_name"],
				SP811.number(skill_factor(str(effect["id"]), player_id) * 100.0, 1)])
	for unlock: Dictionary in DataManager.get_records(SKILLS_TABLE, "unlocks"):
		# An unlock with requires shows under each skill it names, at that skill's level.
		var needs: Dictionary = unlock.get("requires", {}) if unlock.get("requires") is Dictionary else {}
		if needs.is_empty() and unlock.has("skill"):
			needs = { str(unlock["skill"]): int(unlock.get("level", 1)) }
		if not needs.has(skill_id):
			continue
		parts.append(str(unlock.get("display_name", unlock.get("id", ""))) if has_skill_unlock(str(unlock.get("id", "")), player_id)
			else "Level %s: %s" % [SP811.integer(int(needs[skill_id])), unlock.get("display_name", unlock.get("id", ""))])
	return "; ".join(parts) if not parts.is_empty() else "No effect yet"


func max_skill_level() -> int:
	return int(DataManager.get_number(SKILLS_TABLE, "level_curve/max_level", 99.0))


## The skills view's groups, in order (data/skills.json skill_groups).
func skill_groups() -> Array[String]:
	var out: Array[String] = []
	var rows: Variant = DataManager.get_value(SKILLS_TABLE, "skill_groups", [])
	if rows is Array:
		for group: Variant in rows:
			out.append(str(group))
	return out


## The skill's group ("Lab", "Farm", ...), or "" if it has none.
func skill_group(skill_id: String) -> String:
	return str(DataManager.get_record(SKILLS_TABLE, skill_id, "skills").get("group", ""))


## The skill's one-line description for the skills view.
func skill_description(skill_id: String) -> String:
	return str(DataManager.get_record(SKILLS_TABLE, skill_id, "skills").get("description", ""))


## "Ways to train: ..." from every xp source that names the skill, or
## "Ways to train: coming soon" when none does yet.
func skill_ways_text(skill_id: String) -> String:
	var ways: PackedStringArray = []
	for source: Dictionary in DataManager.get_records(SKILLS_TABLE, "xp_sources"):
		var how: String = str(source.get("how", ""))
		if source.get("skill", "") == skill_id and how != "" and not how in ways:
			ways.append(how)
	return "Ways to train: %s" % ("coming soon" if ways.is_empty() else ", ".join(ways))


## The next milestone over the player's level, "Level 10: ...", or the last
## one with "(reached)" once every milestone is behind them.
func skill_milestone_text(skill_id: String, player_id: String = "") -> String:
	var rows: Variant = DataManager.get_record(SKILLS_TABLE, skill_id, "skills").get("milestones", [])
	if not rows is Array or (rows as Array).is_empty():
		return ""
	var level: int = skill_level(skill_id, player_id)
	for row: Variant in rows:
		if row is Dictionary and int(row.get("level", 0)) > level:
			return "Level %s: %s" % [SP811.integer(int(row["level"])), row.get("text", "")]
	var last: Dictionary = (rows as Array)[-1]
	return "Level %s: %s (reached)" % [SP811.integer(int(last.get("level", 0))), last.get("text", "")]


## Host: gives `amount` XP in any skill to `player_id` ("" is the local player)
## and, when `source` is a non-empty id, counts it in action_counts like an
## xp source. Does nothing for the manager, an unknown skill or amount <= 0.
## For hooks with no fixed xp_sources amount, e.g. slice 320's
## add_skill_xp(player, "stamina", n, "walk_on_foot").
func add_skill_xp(player_id: String, skill_id: String, amount: int, source: String = "") -> void:
	if FarmCommands.guest:
		return  # the host gives XP; a guest's copy of the farm follows it
	var player: String = _player(player_id)
	if player == MANAGER_ID or amount <= 0 or DataManager.get_record(SKILLS_TABLE, skill_id, "skills").is_empty():
		return
	if source != "":
		var done: Dictionary = (action_counts.get_or_add(player, {}) as Dictionary).get_or_add(source, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
		done["xp"] = int(done["xp"]) + amount
	give_skill_xp(skill_id, amount, player)


## The saved day each player last talked to each NPC: {player: {npc: day}}.
var _talked_on: Dictionary = {}

## Farm-wide character moods and each player's separate bonds. Host-run, saved.
var npc_moods: Dictionary = {}
var npc_bonds: Dictionary = {}


## Slice 372 walking figures read this shared host/guest mood view.
func npc_mood(npc_id: String) -> Dictionary:
	return NpcMoods.view(self, npc_id)


## True once the player has talked to `npc_id` today (from the synced _talked_on,
## so a guest's screen can skip sending a talk that would give nothing).
func talked_today(npc_id: String, player_id: String = "") -> bool:
	return int((_talked_on.get(_player(player_id), {}) as Dictionary).get(npc_id, -1)) == GameClock.get_day_index()


## Shared reachability checks for conversation actions.
func npc_reach_problem(npc_id: String, player_id: String = "") -> String:
	var at: String = place_of(_player(player_id))
	if npc_id in Hullabaloo.PEOPLE:
		if robots.has(_player(player_id)):
			return "Only players can talk to characters."
		return "" if at == Shuttle.HULLABALOO else Hullabaloo.line(npc_id + "_far")
	if Shuttle.is_away_place(at):
		return FarmCommands.MOON_REFUSAL
	if npc_id == "tibby":
		return maybe_reach_problem(player_id)
	if npc_id == "roz":
		return claim_reach_problem(player_id)
	if npc_id == "rill":
		return rill_reach_problem(player_id)
	if npc_id == PuckerCase.NPC:
		return pucker_reach_problem(player_id)
	if npc_id == SecondCase.NPC:
		return SecondCase.talk_problem(self, _player(player_id))
	if npc_id == EchoCase.NANA:
		return EchoCase.talk_problem(self, _player(player_id))
	if npc_id in ElevatorTalk.PLACES:
		return ElevatorTalk.talk_problem(self, _player(player_id), npc_id)
	if npc_id not in NpcMoods.IDS or (npc_id == "kestrel" and not kestrel_present()):
		return "Nobody to talk to."
	var who: String = _player(player_id)
	if robots.has(who):
		return "Only players can talk to characters."
	if who != MANAGER_ID and npc_id != "kestrel" and rover_is_away(rover_for(who)) and not beside_in_dome(npc_id, who):
		return "The rover is %s. Lin and Bram are up on the farm." % rover_place_phrase()
	return ""


## True when this player is in the dome with this character there. Slice 372: Dr. Lin walks
## into the dome, and a player in there with her talks face to face, rover or no rover. The
## phone is not in the dome, so its rule is as it was.
func beside_in_dome(npc_id: String, player_id: String = "") -> bool:
	return place_of(_player(player_id)) == ZonePresence.DOME and str(npc_pose(npc_id).get("zone", "")) == NpcRounds.DOME


## Host: Relationships XP and mood effects, once per NPC per day per player.
func talk_to_npc(npc_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can record conversations."
	var problem: String = npc_reach_problem(npc_id, player_id)
	if problem != "":
		return problem
	var who: String = _player(player_id)
	if who == MANAGER_ID:
		return ""
	if npc_id == Hullabaloo.BUNTING:
		HullabalooCase.talk(self, npc_id, who)
	if npc_id == "roz" and not bool(claim_state.met):
		claim_state.met = true  # Finding her before the call counts too (slice 381).
		claim_changed.emit()
		claim_quests()
	if talked_today(npc_id, who):
		return ""
	var day: int = GameClock.get_day_index()
	var own: Dictionary = _talked_on.get_or_add(who, {})
	own[npc_id] = day
	_award_xp("talk_npc", who)
	NpcMoods.event(self, "talk", "", who, npc_id)
	return ""


func npc_choose(npc_id: String, choice_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can record conversations."
	var problem: String = npc_reach_problem(npc_id, player_id)
	if problem != "":
		return problem
	var who: String = _player(player_id)
	if who == MANAGER_ID:
		return "Only players can talk to characters."
	for choice: Dictionary in NpcMoods.available_choices(self, npc_id, who):
		if choice["id"] == choice_id:
			NpcMoods.event(self, "choice", choice_id, who, npc_id)
			return ""
	return "That choice is not available."


func npc_mood_quest(npc_id: String, player_id: String = "") -> Dictionary:
	return NpcMoods.offer(self, npc_id, _player(player_id))


func npc_offer_seen(npc_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can record offers."
	var issue: String = npc_reach_problem(npc_id, player_id)
	if issue != "":
		return issue
	NpcMoods.offer_seen(self, npc_id, _player(player_id))
	return ""


func accept_mood_quest(quest_id: String, player_id: String = "") -> String:
	return _answer_mood_quest(quest_id, player_id, true)


func decline_mood_quest(quest_id: String, player_id: String = "") -> String:
	return _answer_mood_quest(quest_id, player_id, false)


func _answer_mood_quest(quest_id: String, player_id: String, accept: bool) -> String:
	if FarmCommands.guest:
		return "Only the host can record quest answers."
	var quest: Dictionary = DataManager.get_record(QuestEngine.TABLE, quest_id, QuestEngine.SECTION)
	var issue: String = npc_reach_problem(str(quest.get("giver", "")), player_id)
	if issue != "":
		return issue
	return NpcMoods.answer_offer(self, quest_id, _player(player_id), accept)


## Each entry keeps just its last day, even when shown again.
func npc_show(npc_id: String, key: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can record notebook visits."
	var who: String = _player(player_id)
	if who == "" or who == MANAGER_ID or robots.has(who):
		return "Only players can show their notebooks."
	var problem: String = npc_reach_problem(npc_id, who)
	if problem != "":
		return problem
	if ShowAndTell.shown_today(NpcMoods.bond(self, npc_id, who)):
		return "You've already shown them something today."
	if not ShowAndTell.entries(self, who).has(key):
		return "That isn't in your notebook."
	var own: Dictionary = NpcMoods.bond(self, npc_id, who, true)
	var shown: Dictionary = own.get_or_add("shown", {})
	var first: bool = not shown.has(key)
	shown[key] = GameClock.get_day_index()
	if first:
		NpcMoods.add_friendship(own, 1, GameClock.get_day_index())
		_award_xp("show_npc", who)
	npc_moods_changed.emit()
	return ""


## Host: one gift a day to a character: a crop from the farm's bin, or a dish from the giver's
## own hands. No id is both, so looking `item_id` up tells which. "" or why not.
func npc_gift(npc_id: String, item_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can give gifts."
	var problem: String = npc_reach_problem(npc_id, player_id)
	if problem != "":
		return problem
	var who: String = _player(player_id)
	if who == MANAGER_ID:
		return "Only players can give gifts."
	if NpcMoods.gifted_today(self, npc_id, who):
		return "You have already given a gift today."
	if not Cooking.recipe(item_id).is_empty():
		if not _take_dish(item_id, who):
			return "You have no %s." % Cooking.dish_name(item_id)
		NpcMoods.record_gift(self, npc_id, item_id, who)
		_award_xp("gift_npc", who)
		cooking_changed.emit()
		return ""
	if crop(item_id).is_empty():
		return "Unknown crop."
	for index: int in harvest_bin.size():
		var entry: Dictionary = harvest_bin[index]
		if entry.has("gift_id") or entry.get("crop_id", "") != item_id or int(entry.get("advance", 0)) > 0:
			continue
		harvest_bin.remove_at(index)
		NpcMoods.record_gift(self, npc_id, item_id, who)
		_award_xp("gift_npc", who)
		crops_changed.emit()
		return ""
	return "No crop available to give."


func npc_price_scale(npc_id: String) -> float:
	return NpcMoods.price_scale(self, npc_id)


## What each player has been paid Building XP for, saved: {player: {key: 1}},
## e.g. "stone:12,40" or "marker:3:5,7". A cell pays once, so taking a piece up
## and building it again gives nothing.
var _built_paid: Dictionary = {}


## Host: Building XP for `key`, once per key per player. `source_id` defaults to
## place_structure so stone, beacons and markers keep paying that source.
func _pay_building(key: String, player_id: String = "", source_id: String = "place_structure") -> void:
	var who: String = _player(player_id)
	if who == MANAGER_ID:
		return
	var paid: Dictionary = _built_paid.get_or_add(who, {})
	if paid.has(key):
		return
	paid[key] = 1
	_award_xp(source_id, who)


## Host: the player this guest is, new or back again, or "" if already in. Each
## own skill is the better of what the farm has and what the guest brings, up to
## the top level [ASSUMPTION]. `record` is the rest of the guest's own file
## (CoopProfile.record()): see _take_guest_record().
func let_in_guest(key: String, brought: Dictionary, players: Array[String], record: Dictionary = {}) -> String:
	var hashed: String = key.sha256_text()
	var player_id: String = guest_ids.get(hashed, "")
	if player_id in players:
		return ""
	if player_id == "":
		while player_id == "" or player_id in players:
			player_id = "player_%d" % next_player_number
			next_player_number += 1
		if guest_ids.size() >= MAX_KNOWN_GUESTS:
			# A loan still needs its owner slot and tank until the trip ends.
			var keep: Array[String] = players.duplicate()
			if rover_lent:
				keep.append(owner_of_rover(lent_rover()))
			_forget_a_guest(keep)
		guest_ids[hashed] = player_id
	_restore_trip_on_return(player_id)
	if not player_skill_xp.has(player_id):
		player_skill_xp[player_id] = {}
	for skill: String in skill_ids():
		var xp: int = mini(brought.get(skill, 0), xp_for_level(max_skill_level()))
		if not is_farm_skill(skill) and xp > skill_xp(skill, player_id):
			player_skill_xp[player_id][skill] = xp
			skill_xp_changed.emit(player_id, skill)
	_take_guest_record(player_id, record)
	# The recipes of quests this farm finished before they came.
	QuestEngine.backfill_recipe_rewards(self)
	# Each player gets their own farm rover on first join (Ryan, 2026-11-28).
	ensure_player_rover(player_id)
	var caught_up: int = _teach_found_recipes(player_id)
	if caught_up > 0:
		post_phone(Cooking.caught_up_line(caught_up))
	# Today's ask, if they hold none: a friend who drops in need not wait for the
	# morning (docs/design/quests_levels_story.md section 6, D2).
	if QuestEngine.update_daily_of(self, player_id):
		quests_changed.emit()
	return player_id


## Host: a guest's own record meets this farm's copy of it. This farm is the
## authority for what happens here; the file is the guest's record of everywhere
## else. Nothing is added, so coming again, or by way of another farm, never
## pays twice:
## - Quest points: by quest, the higher of the two, and no more than the quest
##   pays here.
## - XP certificates: one for each quest, on every farm together. One spent
##   anywhere is spent here; one held anywhere is held here, worth no more than
##   the quest gives here.
## - Their own quests: QuestEngine.take_brought().
## Only what this build's quests pay is taken, so a file can't fill the farm,
## and the file is read as CoopProfile.is_record() checked it.
func _take_guest_record(player_id: String, record: Dictionary) -> void:
	var rewards: Dictionary = {}
	for quest: Dictionary in QuestEngine.quests():
		# A daily ask and its certificate stay on their farm: a record names none.
		if QuestEngine.data_problem(quest) == "" and not QuestEngine.is_daily(quest):
			rewards[str(quest["id"])] = quest.get("rewards", {})
	var quests_moved: bool = false
	var certificates_moved: bool = false
	var spent: Variant = record.get("xp_certificates_spent", [])
	for source: Variant in (spent if spent is Array else []):
		if not source is String or int((rewards.get(source, {}) as Dictionary).get(QuestEngine.XP_CERTIFICATE, 0)) <= 0:
			continue
		var gone: Array = xp_certificates_spent.get_or_add(player_id, [])
		if not source in gone:
			gone.append(source)
			certificates_moved = true
		var mine: Dictionary = xp_certificates.get(player_id, {})
		for id: String in mine.keys():
			if xp_certificate_source(id) == source:
				mine.erase(id)
				certificates_moved = true
		if mine.is_empty():
			xp_certificates.erase(player_id)
	var held: Variant = record.get("xp_certificates", {})
	for source: Variant in (held if held is Dictionary else {}):
		var worth: int = int((rewards.get(source, {}) as Dictionary).get(QuestEngine.XP_CERTIFICATE, 0)) if source is String else 0
		if worth <= 0 or not held[source] is int or has_had_xp_certificate(source, player_id):
			continue
		give_xp_certificate(player_id, source, mini(held[source], worth))
	var points: Variant = record.get("quest_points", {})
	for quest_id: Variant in (points if points is Dictionary else {}):
		var pays: int = int((rewards.get(quest_id, {}) as Dictionary).get("quest_points", 0)) if quest_id is String else 0
		if pays <= 0 or not points[quest_id] is int:
			continue
		var here: Dictionary = quest_points.get(player_id, {})
		if mini(points[quest_id], pays) > int(here.get(quest_id, 0)):
			here[quest_id] = mini(points[quest_id], pays)
			quest_points[player_id] = here
			quests_moved = true
	var own: Variant = record.get("quests", {})
	if own is Dictionary and QuestEngine.take_brought(self, player_id, own):
		quests_moved = true
	if quests_moved:
		quests_changed.emit()
	if certificates_moved:
		xp_certificates_changed.emit()


## A lent farm rover whose owner was forgotten mid-trip: kept registered until the trip ends
## (so the trip can park it and a save made meanwhile stays valid), then dropped. Not saved.
var _orphaned_rover: String = ""
## True while put_farm runs, so loading a not-lent save never counts as a trip ending.
var _putting_farm: bool = false


## Drops the forgotten owner's rover once it is no longer lent.
func _settle_orphaned_rover() -> void:
	if FarmCommands.guest or _orphaned_rover == "" or (rover_lent and lent_rover() == _orphaned_rover):
		return  # the host drops it; guests get that by sync
	if _rover_owner_present(_orphaned_rover):
		_orphaned_rover = ""  # its owner came back: it is theirs again
		return
	_drop_farm_rover(_orphaned_rover)
	_orphaned_rover = ""
	rovers_changed.emit()


## Permanent removal only. A disconnected guest keeps their rover and its levels.
func _drop_farm_rover(rid: String) -> void:
	MarmaladeRun.return_drum(self, rid)
	rover_owners.erase(rid)
	rover_transforms.erase(rid)
	rover_uplinks.erase(rid)
	clear_rover_route(rid)
	if rover_battery.erase(rid):
		battery_changed.emit()
	_fuel_dips.erase(rid)
	_fuel_clues.erase(rid)
	var fuel_moved: bool = rover_fuel.erase(rid)
	if rover_cans.erase(rid):
		fuel_moved = true
	if fuel_moved:
		fuel_changed.emit()
	var bench_moved: bool = rover_condition.erase(rid)
	if rover_repairs.erase(rid):
		bench_moved = true
	if rover_grades.erase(rid):
		bench_moved = true
	if bench_moved:
		workshop_changed.emit()


## Whether `rover_id`'s owner is the host or a guest the farm still knows.
func _rover_owner_present(rover_id: String) -> bool:
	var owner_id: String = rover_owners.get(rover_id, "")
	return owner_id == HOST_PLAYER_ID or owner_id in guest_ids.values()


## So strangers can't fill the farm: the first guest who isn't in, and the skills
## they had here.
func _forget_a_guest(players: Array[String]) -> void:
	for hashed: String in guest_ids:
		var player_id: String = guest_ids[hashed]
		if not player_id in players:
			guest_ids.erase(hashed)
			if stray_cases.get("players", {}).erase(player_id):
				stray_cases_changed.emit()
			if suit_rows.erase(player_id):
				suits_changed.emit()
			player_skill_xp.erase(player_id)
			star_finds.erase(player_id)
			star_night.get("done", {}).erase(player_id)
			if echo_charts.erase(player_id):
				echo_changed.emit()
			if slab_climbs.erase(player_id):
				slab_changed.emit()
			if false_weights.get("rows", {}).erase(player_id):
				false_weights_changed.emit()
			dial_days.erase(player_id)
			if bottle_post.get("readers", {}).erase(player_id):
				bottles_changed.emit()
			skip_records.get("best", {}).erase(player_id)
			Skipping.drop_pocketed(self, player_id)
			if not crockery.is_empty():
				crockery.done.erase(player_id)
				crockery.counts.erase(player_id)
				crockery_changed.emit()
			if survey_rows.erase(player_id):
				nails_changed.emit()
			fish_log.erase(player_id)
			fish_bags.erase(player_id)
			if chimes.get("players", {}).erase(player_id):
				chimes_changed.emit()
			if player_id in lamp_strings.get("players", {}):
				lamp_strings = Lamps.without(lamp_strings, player_id)
				lamps_changed.emit()
			(fish_market.get("sold", {}) as Dictionary).erase(player_id)
			fuel_in_hand.erase(player_id)
			_fuel_kind_day.erase(player_id)
			fish_paid.erase(player_id)
			_fish_bites.erase(player_id)
			_fish_last_bite.erase(player_id)
			skill_effect_floor.erase(player_id)
			action_counts.erase(player_id)
			_talked_on.erase(player_id)
			if npc_bonds.erase(player_id):
				npc_moods_changed.emit()
			_built_paid.erase(player_id)
			_drive_m_left.erase(player_id)
			_walk_m_left.erase(player_id)
			quest_points.erase(player_id)
			player_quest_state.erase(player_id)
			xp_certificates.erase(player_id)
			xp_certificates_spent.erase(player_id)
			one_use_held.erase(player_id)
			player_loadouts.erase(player_id)
			# Pets belong to this farm. Drop the leaving guest's pet record.
			player_pets.erase(player_id)
			recipes_known.erase(player_id)
			dishes_held.erase(player_id)
			packs_wet.erase(player_id)
			_cold_kept.erase(player_id)
			_air_stay.erase(player_id)
			var held_gnats: bool = gnat_books.erase(player_id)
			if gnat_jars.erase(player_id) or held_gnats:
				gnats_changed.emit()
			kite_books.erase(player_id)
			kite_air.erase(player_id)
			for rid: String in rover_owners.keys():
				if rover_owners[rid] == player_id and rid != ROVER:
					if rover_lent and lent_rover() == rid:
						_orphaned_rover = rid  # in a zone: it is dropped when the trip ends
						continue
					_drop_farm_rover(rid)
			for entry: Variant in quest_state.values():
				if entry is Dictionary and entry.get("players") is Array:
					(entry["players"] as Array).erase(player_id)
			return


## Total XP that reaches `level`. Going from level n to n + 1 costs
## base × growth^(n − 1), so the total is base × (growth^(level − 1) − 1) / (growth − 1).
func xp_for_level(level: int) -> int:
	if level <= 1:
		return 0
	var base: float = DataManager.get_number(SKILLS_TABLE, "level_curve/base_xp", 50.0)
	var growth: float = DataManager.get_number(SKILLS_TABLE, "level_curve/growth", 1.1)
	if growth <= 1.0:
		return roundi(base * (level - 1))
	return roundi(base * (pow(growth, level - 1) - 1.0) / (growth - 1.0))


func _level_for_xp(xp: int) -> int:
	var top: int = max_skill_level()
	var base: float = DataManager.get_number(SKILLS_TABLE, "level_curve/base_xp", 50.0)
	var growth: float = DataManager.get_number(SKILLS_TABLE, "level_curve/growth", 1.1)
	var level: int = 1
	if xp > 0 and base > 0.0 and growth > 1.0:
		# The curve turned round; the two loops settle the rounding.
		level = clampi(int(log(xp * (growth - 1.0) / base + 1.0) / log(growth)) + 1, 1, top)
	while level < top and xp >= xp_for_level(level + 1):
		level += 1
	while level > 1 and xp < xp_for_level(level):
		level -= 1
	return level


## A save from the 10-level curve (docs/design/quests_levels_story.md section
## 2.5): XP is multiplied by old_curve/xp_factor, which never lowers a level, and
## each skill keeps the share of its effects it had, so nobody can do less.
func _convert_old_skills() -> void:
	skill_effect_floor.clear()
	_convert_old_xp(farm_skill_xp, "")
	for player: Variant in player_skill_xp:
		_convert_old_xp(player_skill_xp[player], str(player))


func _convert_old_xp(xp_by_skill: Dictionary, owner_id: String) -> void:
	var factor: float = DataManager.get_number(SKILLS_TABLE, "old_curve/xp_factor", 5.0)
	for skill: Variant in xp_by_skill.keys():
		var old_xp: int = clampi(int(xp_by_skill[skill]), 0, MOST_SKILL_XP)
		xp_by_skill[skill] = mini(roundi(old_xp * factor), MOST_SKILL_XP)
		var share: float = _old_effect_share(str(skill), _old_level(old_xp))
		if share > 0.0:
			var own: Dictionary = skill_effect_floor.get_or_add(owner_id, {})
			own[str(skill)] = share


## The level `xp` was on the 10-level curve: base × (level − 1) × level / 2.
func _old_level(xp: int) -> int:
	var top: int = int(DataManager.get_number(SKILLS_TABLE, "old_curve/max_level", 10.0))
	var base: float = DataManager.get_number(SKILLS_TABLE, "old_curve/base_xp", 50.0)
	var level: int = 1
	while level < top and xp >= roundi(base * level * (level + 1) / 2.0):
		level += 1
	return level


## The largest share of its full cut that any effect of `skill_id` had at
## `old_level`, when each old level cut `old_per_level` down to the floor.
func _old_effect_share(skill_id: String, old_level: int) -> float:
	var best: float = 0.0
	for effect: Dictionary in DataManager.get_records(SKILLS_TABLE, "effects"):
		if not skill_id in _effect_skills(effect):
			continue
		var room: float = 1.0 - float(effect.get("floor", 0.0))
		var full: float = minf(room, float(effect["full"]))
		if full > 0.0:
			best = maxf(best, minf(room, float(effect.get("old_per_level", 0.0)) * (old_level - 1)) / full)
	return minf(best, 1.0)


# --- The lab level (docs/design/quests_levels_story.md section 3) ---------------

## 1 to the top level, on the skills' curve. It gates the rows of lab_gates.
func lab_level() -> int:
	return _level_for_xp(lab_xp)


# --- Lab-level gates (section 3.4) ----------------------------------------------
# A row of lab_gates in data/skills.json opens when the lab level is reached AND
# the condition the game already had holds (section 10, 4). The condition stays
# where it was; these only add the level. The host decides: a guest's copy has
# the same lab_xp and lab_gates_kept, so its screens say the same.

## The lab level a gate asks for. 0 if the table has no such row, or the row is
## not built: such a gate is open.
func lab_gate_level(gate_id: String) -> int:
	var row: Dictionary = DataManager.get_record(SKILLS_TABLE, StringName(gate_id), "lab_gates")
	return int(row.get("level", 0)) if row.get("built", true) else 0


## Every row id of lab_gates, built or not.
func all_lab_gate_ids() -> Array[String]:
	var ids: Array[String] = []
	for row: Dictionary in DataManager.get_records(SKILLS_TABLE, "lab_gates"):
		ids.append(str(row["id"]))
	return ids


## True if the lab level lets this row open: it is reached, or the farm kept the
## row from before the gates.
func lab_gate_open(gate_id: String) -> bool:
	return lab_level() >= lab_gate_level(gate_id) or gate_id in lab_gates_kept


## "" if the gate is open, or the reason in plain words:
## "Tier 2 equipment needs lab level 18 (the lab is level 9)."
func lab_gate_problem(gate_id: String, what: String = "") -> String:
	if lab_gate_open(gate_id):
		return ""
	return "%s lab level %s (the lab is level %s)." % ["Needs" if what == "" else what + " needs",
		SP811.integer(lab_gate_level(gate_id)), SP811.integer(lab_level())]


## Short form for a button or a list: "needs lab level 18", or "".
func lab_gate_note(gate_id: String) -> String:
	return "" if lab_gate_open(gate_id) else "needs lab level %s" % SP811.integer(lab_gate_level(gate_id))


## The built rows that open from level `after` + 1 to `upto`, as one phone line:
## "Tier 2 standards (also needs: an OIRM account); Medium lab". "" if none.
func lab_gates_opened_text(after: int, upto: int) -> String:
	var parts: PackedStringArray = []
	for row: Dictionary in DataManager.get_records(SKILLS_TABLE, "lab_gates"):
		var level: int = int(row.get("level", 0))
		if not row.get("built", true) or level <= after or level > upto or str(row["id"]) in lab_gates_kept:
			continue
		var needs: String = str(row.get("needs", ""))
		parts.append(str(row.get("opens", row["id"])) + ("" if needs == "" else " (also needs: %s)" % needs))
	return "; ".join(parts)


# --- Late-level cosmetics (slice 35; Cosmetics) ---------------------------------

## Host: sets a robot's paint color and sanitized nameplate once lab gate
## `robot_paint` (level 85) is open. Robots are farm-shared, so any player may
## paint or name any robot (keep `player_id` name for FarmCommands).
func set_robot_cosmetic(robot_id: String, paint_id: String, nameplate: String, player_id: String = "") -> String:
	var gate: String = lab_gate_problem(Cosmetics.GATE_ROBOT_PAINT, "Robot paint and nameplates")
	if gate != "":
		return gate
	if not robots.has(robot_id):
		return "There is no such robot."
	if not Cosmetics.is_robot_paint(paint_id):
		return "Unknown robot paint."
	var clean: String = Cosmetics.clean_nameplate(nameplate)
	var robot: Dictionary = robots[robot_id]
	if str(robot.get("paint", "")) == paint_id and str(robot.get("nameplate", "")) == clean:
		return ""
	robot["paint"] = paint_id
	robot["nameplate"] = clean
	robots_changed.emit()
	return ""


## A robot's nameplate when set, else its default name.
func robot_display_name(robot_id: String) -> String:
	var robot: Dictionary = robots.get(robot_id, {})
	var plate: String = str(robot.get("nameplate", ""))
	return plate if plate != "" else str(robot.get("name", robot_id))


## A robot's paint id ("" for stock enamel).
func robot_paint(robot_id: String) -> String:
	return str(robots.get(robot_id, {}).get("paint", ""))


## Host: sets `player_id`'s lab coat color once any personal skill reaches 50.
func set_lab_coat_color(color_id: String, player_id: String = "") -> String:
	player_id = _player(player_id)
	if not Cosmetics.has_lab_coat_unlock(self, player_id):
		return "Reach level %s in any skill to pick a lab coat color." % SP811.integer(Cosmetics.LAB_COAT_LEVEL)
	if not Cosmetics.is_coat_color(color_id):
		return "Unknown lab coat color."
	if not player_loadouts.has(player_id) and player_loadouts.size() > MAX_KNOWN_GUESTS:
		return "The farm knows too many players."
	var current: Dictionary = loadout_of(player_id)
	if str(current.get("coat_color", "")) == color_id:
		return ""
	var entry: Dictionary = { "name": current["name"], "parts": current["parts"] }
	if color_id != "":
		entry["coat_color"] = color_id
	var gear: Array[String] = gear_of(player_id)
	if not gear.is_empty():
		entry["gear"] = gear
	_keep_finishes(entry, player_id)
	player_loadouts[player_id] = entry
	loadouts_changed.emit()
	return ""


## The lab coat color id of `player_id` ("" when unset).
func lab_coat_color(player_id: String = "") -> String:
	return str(loadout_of(player_id).get("coat_color", ""))


## Sends Odalys's mug once when the lab reaches level 99. Pays nothing.
func _deliver_odalys_mug_if_due() -> void:
	if FarmCommands.guest or odalys_mug_sent or not lab_gate_open(Cosmetics.GATE_GOLD_BORDER):
		return
	odalys_mug_sent = true
	post_phone(TransferCase.line("mug_phone") if transfer_stage == "resident" else Cosmetics.ODALYS_MUG_PHONE)
	lab_xp_changed.emit()


## The gate of the next robot: robot_1 for the first, up to the last row there is.
func robot_gate_id() -> String:
	var number: int = robots.size() + 1
	while number > 1 and not DataManager.has_record(SKILLS_TABLE, StringName("robot_%d" % number), "lab_gates"):
		number -= 1
	return "robot_%d" % number


## The lab XP a quest pays on top of its own when it is the provisional way
## through a gate (section 3.2.1): a share of what the lab is short of the level
## of the row that names the quest. 0 if the level is reached, the farm kept the
## row, or no row names it.
func provisional_lab_xp(quest_id: String) -> int:
	var share: float = clampf(DataManager.get_number(SKILLS_TABLE, "lab_level/provisional_gap_share", 0.0), 0.0, 1.0)
	var most: int = 0
	for row: Dictionary in DataManager.get_records(SKILLS_TABLE, "lab_gates"):
		if str(row.get("quest", "")) == quest_id and row.get("built", true) and not str(row["id"]) in lab_gates_kept:
			most = maxi(most, roundi((xp_for_level(int(row.get("level", 0))) - lab_xp) * share))
	return most


## A save from before the gates (section 10, 5): every row it had open, by the
## conditions of that time, is kept open. What it owns stays whatever this says:
## a gate is only asked when something is bought, built, sent or offered.
func _keep_open_gates() -> void:
	lab_gates_kept.clear()
	var had: Dictionary = {
		"tier1": tier1_unlocked,
		"oirm_account": has_oirm_account(),
		"first_contract": contract_state != "",
		"job_board": _best_band >= _band_index_named(jobs_open_band()),
		"accredited_jobs": _best_band >= _gated_jobs_band_index(),
		"collect_spool_card": _had_robot_job(JOB_COLLECT),
		"calibrate_card": _had_robot_job(JOB_CALIBRATE),
	}
	# Shuttle visits are recorded per player, but access to the decks is farm-wide.
	if has_reached(Shuttle.PHOBOS):
		had[PhobosDepth.DEEP_GATE] = true
	for player: String in action_counts:
		if action_count(REACHED_PREFIX + Shuttle.DEIMOS, player) > 0:
			had[DeimosDepth.DEEP_GATE] = true
	for id: String in all_standard_ids():
		var tier: int = (sensors[id] as DriftingSensor).tier
		if tier >= 2 and (owned_standards.has(id) or (not _is_contract_stock(id) and _tier_condition_problem(id) == "")):
			had["tier%d" % tier] = true
	var building: int = int(lab_build.get("size", 0)) if lab_build.get("kind", "") == "grow" else 0
	# The next size too: it asked for credits and ore and nothing else.
	var top: int = mini(maxi(lab_size, building) + 1, lab_sizes().size() - 1)
	for size: int in range(1, top + 1):
		had["%s_lab" % lab_size_record(size).get("id", "")] = true
	# The first trip to OIRM was open to any bought standard of tier 1 or more.
	for id: String in owned_standards:
		if (sensors[id] as DriftingSensor).tier >= 1:
			had["oirm_account"] = true
	for number: int in range(1, robots.size() + 1):
		had["robot_%d" % number] = true
	# The next one too, if a player could have ordered it.
	for frame: Dictionary in DataManager.get_records(ROBOTS_TABLE, "frames"):
		for player: String in _known_players():
			if owned_standards.has(str(frame.get("required_standard", ""))) and _robot_skill_problem(frame, player) == "":
				had[robot_gate_id()] = true
	for gate: String in had:
		if had[gate] and DataManager.has_record(SKILLS_TABLE, StringName(gate), "lab_gates"):
			lab_gates_kept.append(gate)
	# Not a row of the table: Bram sold the contract's standard with no tier
	# gate once it was earned, and a farm that had earned it keeps that sale.
	if contract_state in ["active", "complete", "fulfilled"]:
		lab_gates_kept.append(KEPT_CONTRACT_SALE)


## True if a robot holds a card of this job, or a player with a robot could
## have added one.
func _had_robot_job(job: String) -> bool:
	for id: Variant in robots:
		for card: Variant in robots[id].get("cards", []):
			if card is Dictionary and card.get("job", "") == job:
				return true
	if robots.is_empty():
		return false
	for player: String in _known_players():
		if _robot_job_skill_gate(job, player) == "":
			return true
	return false



## What every lab XP source is multiplied by: the entry of lab_level/size_xp for
## the lab's size (section 3.2.1). 1 if there is none.
func lab_xp_scale() -> float:
	var scales: Variant = DataManager.get_value(SKILLS_TABLE, "lab_level/size_xp", {})
	if not scales is Dictionary:
		return 1.0
	var scale: Variant = (scales as Dictionary).get(str(lab_size_record().get("id", "")), 1.0)
	return float(scale) if (scale is float or scale is int) and scale > 0.0 else 1.0


## What one lab XP source gives (lab_xp_sources in data/skills.json), times
## `scale`, before the lab's size.
func _lab_source_xp(source_id: String, scale: float = 1.0) -> float:
	return maxf(float(DataManager.get_record(SKILLS_TABLE, source_id, "lab_xp_sources").get("xp", 0)) * scale, 0.0)


## Gives the lab the XP of one of its sources, times `scale` and the lab's size,
## rounded to a whole XP. Anyone's work counts, the manager's and a robot's too.
## It is counted for `player_id` (action_counts) when `counted`: who did it, or
## for a robot's work who programmed or ordered it. Never for the manager, and
## not for what no one player did: an audit, a certificate that comes back, the
## lab grown.
func _award_lab_xp(source_id: String, player_id: String = "", scale: float = 1.0, counted: bool = true) -> void:
	var gained: int = roundi(_lab_source_xp(source_id, scale) * lab_xp_scale())
	if gained <= 0:
		return
	if player_id == "":
		player_id = local_player_id
	if counted and player_id != MANAGER_ID:
		var done: Dictionary = (action_counts.get_or_add(player_id, {}) as Dictionary).get_or_add(source_id, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
		done["xp"] = int(done["xp"]) + gained
	give_lab_xp(gained)


## Lab XP as it is written, with no multiplier: a quest's lump (section 3.2.1),
## and the end of _award_lab_xp.
func give_lab_xp(amount: int) -> void:
	if amount <= 0:
		return
	var before: int = lab_level()
	lab_xp = mini(lab_xp + amount, MOST_SKILL_XP)
	lab_xp_changed.emit()
	if lab_level() > before:
		var opened: String = lab_gates_opened_text(before, lab_level())
		post_phone("LAB LEVEL UP: %s.%s" % [lab_phone_text(), "" if opened == "" else " Open at this level: %s." % opened])
		# The jobs on offer change now, not next morning, as with a new band.
		for gate: String in ["job_board", "accredited_jobs"]:
			var level: int = lab_gate_level(gate)
			if level > before and level <= lab_level() and not gate in lab_gates_kept and not _morning and _board_day >= 0:
				refresh_job_board(GameClock.get_day_index())
				break
		_deliver_odalys_mug_if_due()


## Line for the skills view: "Lab level 2  (60 XP, 105 for level 3)  farm".
func lab_text() -> String:
	var level: int = lab_level()
	var progress: String = ("%s XP, top level" % SP811.integer(lab_xp) if level >= max_skill_level()
		else "%s XP, %s for level %s" % [SP811.integer(lab_xp), SP811.integer(xp_for_level(level + 1)), SP811.integer(level + 1)])
	return "Lab level %s  (%s)  farm" % [SP811.integer(level), progress]


## Under it on the skills view: what feeds the level, and the lab's size.
func lab_effects_text() -> String:
	return "Earned by work done in the lab, by anyone. %s: lab XP × %s" % [lab_size_name(), SP811.number(lab_xp_scale(), 1)]


## For the phone's row: "level 2".
func lab_phone_text() -> String:
	return "level %s" % SP811.integer(lab_level())


## A save from before the lab level (section 9, step 3). The lab is credited for
## what its logs show: each traceable calibration that was not too soon, each
## paid job and each clean audit, at today's source values, the standard's tier
## counted and the lab's size not (the logs do not say how big the lab was). The
## farm's Instrumentation XP is added one for one, and that skill is dropped.
func _credit_lab_from_logs() -> void:
	var credited: float = float(clampi(int(farm_skill_xp.get(OLD_LAB_SKILL, 0)), 0, MOST_SKILL_XP))
	for record: Dictionary in cal_log:
		if not record.get("traceable", str(record.get("standard_id", "")) != "") \
				or not record_ran_half(record):
			continue
		var by_robot: bool = str(record.get("programmed_by", "")) != ""
		credited += roundi(_lab_source_xp("lab_robot_calibration" if by_robot else "lab_calibration",
			calibration_xp_scale(str(record.get("standard_id", "")))))
	for result: Dictionary in job_log:
		var paid: Variant = result.get("pay", 0)
		if (paid is int or paid is float) and is_finite(paid):
			credited += roundi(_lab_source_xp("lab_job", maxf(float(paid), 0.0)))
	for report: Dictionary in audit_log:
		# An audit from before reports were marked clean was clean if it passed.
		var clean: Variant = report.get("clean", report.get("passed", false))
		if clean is bool and clean:
			credited += roundi(_lab_source_xp("lab_clean_audit"))
	lab_xp = int(clampf(lab_xp + credited, 0.0, MOST_SKILL_XP))
	farm_skill_xp.erase(OLD_LAB_SKILL)
	if skill_effect_floor.has(""):
		(skill_effect_floor[""] as Dictionary).erase(OLD_LAB_SKILL)
		if (skill_effect_floor[""] as Dictionary).is_empty():
			skill_effect_floor.erase("")


## A save from before every skill was a player's own (section 9, step 4), once.
## Each player the save knows gets the farm's Robotics and Husbandry XP, and the
## share of their effects the farm kept, so nobody loses a level or an effect.
## Then each player's crop XP so far leaves Field Ops for Agronomy, by the
## counter (crop_xp). Field Ops keeps the share of its effects it had, and stays
## at any level that opened something. A player who comes later starts at 1.
func _make_skills_personal() -> void:
	var players: Array[String] = _known_players()
	var farm_floor: Dictionary = skill_effect_floor.get("", {})
	for skill: String in skill_ids():
		if is_farm_skill(skill) or not farm_skill_xp.has(skill):
			continue
		var xp: int = clampi(int(farm_skill_xp[skill]), 0, MOST_SKILL_XP)
		var share: float = clampf(float(farm_floor.get(skill, 0.0)), 0.0, 1.0)
		for player: String in players:
			var own: Dictionary = player_skill_xp.get_or_add(player, {})
			own[skill] = maxi(int(own.get(skill, 0)), xp)
			if share > effect_floor(skill, player):
				(skill_effect_floor.get_or_add(player, {}) as Dictionary)[skill] = share
		farm_skill_xp.erase(skill)
		farm_floor.erase(skill)
	if farm_floor.is_empty():
		skill_effect_floor.erase("")
	if is_farm_skill(CROP_SKILL) or is_farm_skill(OLD_CROP_SKILL) or not CROP_SKILL in skill_ids():
		return
	for player: String in players:
		var own: Dictionary = player_skill_xp.get(player, {})
		var had: int = int(own.get(OLD_CROP_SKILL, 0))
		var moved: int = mini(crop_xp(player), had)
		if moved <= 0:
			continue
		var level: int = _level_for_xp(had)
		var share: float = maxf(effect_share(level), effect_floor(OLD_CROP_SKILL, player))
		var left: int = had - mini(moved, had - xp_for_level(_gate_reached(OLD_CROP_SKILL, level)))
		own[OLD_CROP_SKILL] = left
		own[CROP_SKILL] = mini(int(own.get(CROP_SKILL, 0)) + moved, MOST_SKILL_XP)
		if _has_effect(OLD_CROP_SKILL) and share > effect_share(_level_for_xp(left)) and share > effect_floor(OLD_CROP_SKILL, player):
			(skill_effect_floor.get_or_add(player, {}) as Dictionary)[OLD_CROP_SKILL] = share


## The highest level, up to `level`, at which `skill_id` opens something: an
## unlock of data/skills.json or a robot job's card (data/robots.json). 1 if none.
func _gate_reached(skill_id: String, level: int) -> int:
	var reached: int = 1
	for unlock: Dictionary in DataManager.get_records(SKILLS_TABLE, "unlocks"):
		if unlock["skill"] == skill_id and int(unlock["level"]) <= level:
			reached = maxi(reached, int(unlock["level"]))
	for job: Dictionary in DataManager.get_records(ROBOTS_TABLE, "jobs"):
		var gate: Dictionary = job.get("skill_gate", {})
		if gate.has(skill_id) and int(gate[skill_id]) <= level:
			reached = maxi(reached, int(gate[skill_id]))
	return reached


func _has_effect(skill_id: String) -> bool:
	for effect: Dictionary in DataManager.get_records(SKILLS_TABLE, "effects"):
		if skill_id in _effect_skills(effect):
			return true
	return false


## Gives the XP of one source in data/skills.json, times `scale`, to the acting
## player, or to the farm for a farm skill, and counts it for that player
## (action_counts). The manager earns none.
func _award_xp(source_id: String, player_id: String = "", scale: float = 1.0) -> void:
	var source: Dictionary = DataManager.get_record(SKILLS_TABLE, source_id, "xp_sources")
	add_skill_xp(player_id, str(source.get("skill", "")), roundi(float(source.get("xp", 0)) * scale), source_id)


## XP in one skill for one player, counted for no source: a quest's lump, and
## the end of _award_xp.
func give_skill_xp(skill: String, gained: int, player_id: String) -> void:
	if gained <= 0 or player_id == MANAGER_ID or DataManager.get_record(SKILLS_TABLE, skill, "skills").is_empty():
		return
	var farm: bool = is_farm_skill(skill)
	var before: int = skill_xp(skill, player_id)
	if farm:
		farm_skill_xp[skill] = before + gained
	else:
		if not player_skill_xp.has(player_id):
			player_skill_xp[player_id] = {}
		player_skill_xp[player_id][skill] = before + gained
	var owner_id: String = "" if farm else player_id
	skill_xp_changed.emit(owner_id, skill)
	var level: int = _level_for_xp(before + gained)
	if level > _level_for_xp(before):
		skill_leveled.emit(owner_id, skill, level)


# --- Quests (docs/design/quests_levels_story.md section 5) ----------------------

## Looks at the farm's quests: ticks the steps that now hold and pays a finished
## quest, once. With `offers` it also offers those whose gates hold: each morning
## and when a farm is started or opened (SaveGame), not after a command
## (FarmCommands.execute), so an offer never lands on what the command said. On
## the host only: a guest's copy is the host's. `present` is who is on the farm;
## left empty, the session says.
## `played` is the mini-game the command before this look was played with
## (QuestEngine.played_game), or nothing.
func update_quests(present: Array[String] = [], offers: bool = true, played: Dictionary = {}) -> void:
	if FarmCommands.guest:
		return
	HullabalooCase.notice(self)
	_pucker_notice()
	_downstream_notice()
	if QuestEngine.update(self, players_present() if present.is_empty() else present, offers, played):
		quests_changed.emit()
	_downstream_next()


## The look when a saved farm opens: quests move on as ever, but a new offer comes only
## for a quest the save never knew (QuestEngine.unknown_ids). Others wait for dawn, so
## a save and reload never offers one early. A save with no record gets the full look.
func update_quests_on_load() -> void:
	if FarmCommands.guest:
		return
	# First of all, so that the oldest saves (from before quests_known) are settled too.
	QuestEngine.settle_bases(self, players_present())
	PingCase.mend(self)
	LiarCase.mend(self)
	NanaCase.mend(self)
	EchoCase.mend(self)
	BurrowCase.mend(self)
	SticksCase.mend(self)
	dial_days = DailyDials.clean(dial_days, [HOST_PLAYER_ID] + guest_ids.values())
	CurioCase.mend(self)
	ElevatorCase.mend(self)
	SomewhereCase.dawn(self, GameClock.get_day_index())  # a morning that came while nobody was looking
	BirthdayQuest.dawn(self, GameClock.get_day_index())
	HullabalooCase.notice(self)
	_pucker_notice()
	if quests_known.is_empty():
		update_quests()
		return
	var fresh: Array[String] = QuestEngine.unknown_ids(quests_known)
	_downstream_notice()
	# An empty `fresh` must not mean "offer all": no offers then.
	if QuestEngine.update(self, players_present(), not fresh.is_empty(), {}, fresh):
		quests_changed.emit()
	# The farm now knows them all, so a second load changes nothing.
	quests_known.assign(QuestEngine.all_ids())
	_downstream_next()


## Pucker Lake (slice 483): a lake fish somebody already has in the log counts for Odile.
func _pucker_notice() -> void:
	if PuckerCase.notice(self):
		pucker_changed.emit()


## Downstream (slice 391): marks the beats the farm shows by now, before the quests are looked at.
func _downstream_notice() -> void:
	if DownstreamCase.notice(self):
		downstream_changed.emit()


## Rick gives the next quest as soon as the one before it is done, not at dawn.
func _downstream_next() -> void:
	for i: int in DownstreamCase.QUESTS.size():
		var next: Array[String] = DownstreamCase.next_quest(self)
		if next.is_empty() or not QuestEngine.update(self, players_present(), true, {}, next):
			return
		quests_changed.emit()


## Who is on the farm now: the session's players, or the local one alone.
func players_present() -> Array[String]:
	var out: Array[String] = CoopSession.players.duplicate()
	if not local_player_id in out:
		out.append(local_player_id)
	return out


# --- XP certificates (docs/design/quests_levels_story.md section 4.4) ------------

## Gives `player_id` an unspent certificate worth `xp` in any one skill they
## pick. `source` names it (the quest's id). Its id is the source and the farm's
## next certificate number, "source#3", which no other certificate of this farm
## has or will have. Returns the id, or "" if nothing was given. On the host
## only: the quest engine calls it.
func give_xp_certificate(player_id: String, source: String, xp: int) -> String:
	if player_id == "" or player_id == MANAGER_ID or source == "" or xp <= 0:
		return ""
	var held: Dictionary = xp_certificates.get_or_add(player_id, {})
	xp_certificates_given += 1
	var id: String = "%s#%d" % [source, xp_certificates_given]
	held[id] = mini(xp, MOST_SKILL_XP)
	xp_certificates_changed.emit()
	return id


## The certificates `player_id` ("" = the local player) holds: id -> XP. A copy.
func held_xp_certificates(player_id: String = "") -> Dictionary:
	return (xp_certificates.get(_player(player_id), {}) as Dictionary).duplicate()


## The level `skill_id` would reach if `player_id` ("" = the local player) spent
## `xp` on it. The same XP lifts a low level a lot and a high level a little:
## each level costs 10 % more than the one before (data/skills.json).
func level_with_xp(skill_id: String, xp: int, player_id: String = "") -> int:
	return _level_for_xp(skill_xp(skill_id, player_id) + maxi(xp, 0))


## Why `player_id` can't spend this certificate on this skill, or "".
func xp_certificate_problem(certificate_id: String, skill_id: String, player_id: String = "") -> String:
	if not (xp_certificates.get(_player(player_id), {}) as Dictionary).has(certificate_id):
		return "You hold no such XP certificate."
	if not skill_id in skill_ids() or is_farm_skill(skill_id):
		return "That is not a skill of your own."
	if skill_level(skill_id, player_id) >= max_skill_level():
		return "%s is at the top level." % DataManager.get_record(SKILLS_TABLE, skill_id, "skills").get("display_name", skill_id)
	return ""


## Spends one of `player_id`'s certificates on one of their own skills: all its
## XP goes there and the certificate is gone. Returns "" or why not. Counted for
## no source, as a quest's lump is.
func spend_xp_certificate(certificate_id: String, skill_id: String, player_id: String = "") -> String:
	player_id = _player(player_id)
	var problem: String = xp_certificate_problem(certificate_id, skill_id, player_id)
	if problem != "":
		return problem
	var held: Dictionary = xp_certificates[player_id]
	var xp: int = int(held[certificate_id])
	# Gone before it pays, so nothing the XP sets off can spend it again.
	held.erase(certificate_id)
	if held.is_empty():
		xp_certificates.erase(player_id)
	# A daily ask gives its certificate each time it is done, so that one is
	# never written down as spent for good.
	var source: String = xp_certificate_source(certificate_id)
	if not QuestEngine.is_daily_id(source):
		var gone: Array = xp_certificates_spent.get_or_add(player_id, [])
		if not source in gone:
			gone.append(source)
	give_skill_xp(skill_id, xp, player_id)
	xp_certificates_changed.emit()
	return ""


## "" or why saved xp_certificates can't be loaded: player id -> id -> XP, with
## `given`, the farm's count of certificates ever given. Each id ends in its
## number, from 1 to `given`, and no two have the same.
static func xp_certificates_problem(held: Dictionary, given: Variant = 0) -> String:
	if not given is int or given < 0:
		return "'xp_certificates_given' is not a count."
	var numbers: Array[int] = []
	for player: Variant in held:
		var own: Variant = held[player]
		if not player is String or player == "" or typeof(own) != TYPE_DICTIONARY:
			return "'xp_certificates' has an entry that is not a player's certificates."
		for id: Variant in own:
			if not id is String or not own[id] is int or own[id] < 1 or own[id] > MOST_SKILL_XP:
				return "'xp_certificates' has a certificate that is not worth whole XP."
			var number: int = xp_certificate_number(id)
			if number < 1 or number > given or number in numbers:
				return "'xp_certificates' has a certificate with no number of its own."
			numbers.append(number)
	return ""


## Whether `player_id` ("" = the local player) holds a certificate from `source`
## (a quest's id) or has spent one, on this farm or on one they came from.
func has_had_xp_certificate(source: String, player_id: String = "") -> bool:
	player_id = _player(player_id)
	if source in (xp_certificates_spent.get(player_id, []) as Array):
		return true
	for id: String in (xp_certificates.get(player_id, {}) as Dictionary):
		if xp_certificate_source(id) == source:
			return true
	return false


## "" or why saved xp_certificates_spent can't be loaded: player id -> the
## sources spent, each once.
static func xp_certificates_spent_problem(spent: Dictionary) -> String:
	for player: Variant in spent:
		if not player is String or player == "" or not QuestEngine._all_text(spent[player]):
			return "'xp_certificates_spent' has an entry that is not a player's sources."
	return ""


# --- One-use rewards (docs/design/quests_levels_story.md section 9, item 10) -----

## The holder of a reward of the farm's: not a player id.
const FARM_HOLDER: String = "_farm"
## The most of one reward a holder may keep [ASSUMPTION].
const MOST_ONE_USE: int = 9
## Bram's discount on the next standard he sells (P1's reward).
const ONE_USE_DISCOUNT: String = "bram_discount_10"
## The next lab space cleared costs nothing (L4's reward).
const ONE_USE_REFIT: String = "free_lab_refit"
## One day of the lab sitter, free.
const ONE_USE_SITTER: String = "lab_sitter"


## Who holds reward `reward_id` for `player_id` ("" = the local player): the
## farm for a reward of the farm's, else the player.
func _one_use_holder(reward_id: String, player_id: String = "") -> String:
	return FARM_HOLDER if QuestEngine.one_use_of_farm(reward_id) else _player(player_id)


## Gives `holder` (a player id, or FARM_HOLDER) one of reward `reward_id`.
## Returns false when the data has no such reward, the holder is not right for
## it, or they already hold the most. On the host only: the quest engine calls it.
func give_one_use(reward_id: String, holder: String) -> bool:
	if not QuestEngine.has_one_use(reward_id) or holder == "" or holder == MANAGER_ID:
		return false
	if (holder == FARM_HOLDER) != QuestEngine.one_use_of_farm(reward_id):
		return false
	var held: Dictionary = one_use_held.get_or_add(holder, {})
	if int(held.get(reward_id, 0)) >= MOST_ONE_USE:
		return false
	held[reward_id] = int(held.get(reward_id, 0)) + 1
	one_use_changed.emit()
	return true


## How many of `reward_id` `player_id` ("" = the local player) can use: the
## farm's if it is a reward of the farm's.
func one_use_count(reward_id: String, player_id: String = "") -> int:
	return int((one_use_held.get(_one_use_holder(reward_id, player_id), {}) as Dictionary).get(reward_id, 0))


## Uses one. True if there was one to use. The action it is for calls this
## after it has gone through, never before.
func _spend_one_use(reward_id: String, player_id: String = "") -> bool:
	var holder: String = _one_use_holder(reward_id, player_id)
	var held: Dictionary = one_use_held.get(holder, {})
	if int(held.get(reward_id, 0)) < 1:
		return false
	held[reward_id] = int(held[reward_id]) - 1
	if int(held[reward_id]) <= 0:
		held.erase(reward_id)
	if held.is_empty():
		one_use_held.erase(holder)
	one_use_changed.emit()
	return true


## The character's name and parts of `player_id` (the local player's when empty), as
## Loadout makes them: every slot filled, an unknown part the default.
func loadout_of(player_id: String = "") -> Dictionary:
	var kept: Variant = player_loadouts.get(_player(player_id), {})
	var name_text: Variant = (kept as Dictionary).get("name", "") if kept is Dictionary else ""
	var raw_coat: Variant = (kept as Dictionary).get("coat_color", "") if kept is Dictionary else ""
	var coat: String = str(raw_coat) if Cosmetics.is_coat_color(raw_coat) else ""
	return { "name": Loadout.clean_name(name_text), "parts": Loadout.clean((kept as Dictionary).get("parts", {}) if kept is Dictionary else {}), "coat_color": coat }


## Sets the character's name and parts for `player_id` only (a request carries no
## other player). `choice` is Loadout.encode()'s text: one part index per slot. Returns
## "" or why not; nothing changes when it refuses. A name over Loadout.MAX_NAME is
## refused, not cut. Allowed anywhere: it is paperwork, not farm work.
func set_loadout(character_name: String, choice: String, player_id: String = "") -> String:
	player_id = _player(player_id)
	if character_name.strip_edges().length() > Loadout.MAX_NAME:
		return "A name is %d characters at most." % Loadout.MAX_NAME
	var parts: Dictionary = Loadout.decode(choice)
	if parts.is_empty():
		return "That is not a loadout."
	if not player_loadouts.has(player_id) and player_loadouts.size() > MAX_KNOWN_GUESTS:
		return "The farm knows too many players."
	var entry: Dictionary = { "name": Loadout.clean_name(character_name), "parts": parts }
	var prev: Variant = player_loadouts.get(player_id, {})
	if prev is Dictionary and str((prev as Dictionary).get("coat_color", "")) != "":
		entry["coat_color"] = str((prev as Dictionary)["coat_color"])
	var gear: Array[String] = gear_of(player_id)
	if not gear.is_empty():
		entry["gear"] = gear  # the shop's gear is not the picker's to take back
	_keep_finishes(entry, player_id)
	if player_loadouts.get(player_id, {}) == entry:
		return ""
	player_loadouts[player_id] = entry
	loadouts_changed.emit()
	return ""


## "" or why saved one_use_held can't be loaded: holder -> reward id -> a count
## from 1 to MOST_ONE_USE, of a reward the data has.
static func one_use_problem(held: Dictionary) -> String:
	for holder: Variant in held:
		var own: Variant = held[holder]
		if not holder is String or holder == "" or typeof(own) != TYPE_DICTIONARY:
			return "'one_use_held' has an entry that is not a holder's rewards."
		for id: Variant in own:
			if not id is String or not own[id] is int or own[id] < 1 or own[id] > MOST_ONE_USE:
				return "'one_use_held' has a reward that is not a count of 1 to %d." % MOST_ONE_USE
			if not QuestEngine.has_one_use(id):
				return "'one_use_held' has a reward the data does not have."
			if (holder == FARM_HOLDER) != QuestEngine.one_use_of_farm(id):
				return "'one_use_held' has a reward held by the wrong kind of holder."
	return ""


## The number at the end of a certificate's id ("thirsty_probe#3" is 3), or 0.
static func xp_certificate_number(certificate_id: String) -> int:
	var at: int = certificate_id.rfind("#")
	var number: String = certificate_id.substr(at + 1)
	return maxi(int(number), 0) if at > 0 and number.is_valid_int() and str(int(number)) == number else 0


## The source a certificate's id names ("thirsty_probe#3" is "thirsty_probe").
static func xp_certificate_source(certificate_id: String) -> String:
	var at: int = certificate_id.rfind("#")
	return certificate_id.substr(0, at) if at > 0 else certificate_id


## A player's quest points on this farm ("" = the local player).
func quest_point_total(player_id: String = "") -> int:
	return QuestEngine.points_of(self, _player(player_id))


## How many times `player_id` ("" = the local player) earned XP from a source.
func action_count(source_id: String, player_id: String = "") -> int:
	return int(_action(source_id, player_id).get("count", 0))


## The XP those times gave, to the player or to the farm.
func action_xp(source_id: String, player_id: String = "") -> int:
	return int(_action(source_id, player_id).get("xp", 0))


func _action(source_id: String, player_id: String) -> Dictionary:
	var own: Dictionary = action_counts.get(local_player_id if player_id == "" else player_id, {})
	return own.get(source_id, {})


## The XP a player has had from the crop sources (those marked "crop" in
## data/skills.json). It is Agronomy's. What a save from before Agronomy had
## given Field Ops moved as the save loaded (_make_skills_personal).
func crop_xp(player_id: String = "") -> int:
	var total: int = 0
	for source: Dictionary in DataManager.get_records(SKILLS_TABLE, "xp_sources"):
		if source.get("crop", false):
			total += action_xp(str(source["id"]), player_id)
	return total


## XP for a finished job (docs/design/quests_levels_story.md section 2.3), by
## the credits it paid after any cut: job_done for each, and job_clean too
## when it was on time and traceable.
func _xp_after_job(result: Dictionary, player_id: String) -> void:
	var paid: float = float(result["pay"])
	_award_lab_xp("lab_job", player_id, paid)
	_award_xp("job_done", player_id, paid)
	if result["on_time"] and result["traceable"]:
		_award_xp("job_clean", player_id, paid)


## Whether the unit had run half its interval when this record was made: the
## record's own `half_run` (days or metres), or for an older record without it,
## half the previous interval in days. A value that is not a bool counts as missing.
static func record_ran_half(record: Dictionary) -> bool:
	var stored: Variant = record.get("half_run")
	if stored is bool:
		return stored
	return int(record.get("days_in_service", 0)) >= ceili(int(record.get("previous_interval_days", 0)) / 2.0)


## XP for a calibration (section 2.2), times the standard's tier scale. An untraceable one, or one made before
## the instrument has run half its interval, gives none, so it can't be repeated
## for XP.
## `grade_scale` is MinigameScore.xp_factor of the score played for it (1.0 for
## none): it multiplies the player's XP and the lab's XP for this calibration.
func _xp_after_calibration(record: Dictionary, grade_scale: float = 1.0) -> void:
	if not record["traceable"] or not record_ran_half(record):
		return
	var player: String = record["performed_by"]
	var scale: float = calibration_xp_scale(str(record.get("standard_id", ""))) * grade_scale
	var by_robot: bool = record.get("programmed_by", "") != ""
	_award_lab_xp("lab_robot_calibration" if by_robot else "lab_calibration", record["programmed_by"] if by_robot else player, scale)
	if not by_robot and get_sensor(record["instrument_id"]).role == "standard":
		_award_lab_xp("calibrate_standard", player, scale)
	if by_robot:
		# A robot's work trains no one's hands: only Robotics XP [ASSUMPTION].
		if robot_of(record["instrument_id"]) != "":
			_award_xp("calibrate_robot", record["programmed_by"], scale)
		return
	if robot_of(record["instrument_id"]) != "":
		_award_xp("calibrate_robot", player, scale)
		_award_xp("calibrate_robot_player", player, scale)
	else:
		_award_xp("calibrate_player", player, scale)
	if not record["as_found_in_tolerance"]:
		_award_xp("calibrate_found_oot", player, scale)
	if record["on_time"]:
		_award_xp("calibrate_on_time", player, scale)
	# Judged on the plain TUR: a Hold the Reading score earns no XP a skip would not.
	if float(record.get("plain_tur", record["tur"])) >= CalUncertainty.tur_clean():
		_award_xp("calibrate_clean_tur", player, scale)


## What a calibration's XP is multiplied by: the entry of calibration_tier_xp
## for the tier of the standard used. 1 if there is no such standard or entry.
func calibration_xp_scale(standard_id: String) -> float:
	var standard: DriftingSensor = get_sensor(standard_id)
	var scales: Variant = DataManager.get_value(SKILLS_TABLE, "calibration_tier_xp", [])
	if standard == null or not scales is Array or (scales as Array).is_empty():
		return 1.0
	var scale: Variant = scales[clampi(standard.tier, 0, (scales as Array).size() - 1)]
	return float(scale) if scale is float or scale is int else 1.0


## A clean audit is everyone's: each player on the farm gets its XP [ASSUMPTION].
func _award_clean_audit_xp() -> void:
	var players: Array = player_skill_xp.keys()
	if not local_player_id in players:
		players.append(local_player_id)
	for player: Variant in players:
		_award_xp("clean_audit", str(player))
	_award_lab_xp("lab_clean_audit", "", 1.0, false)


# --- Robots (docs/design/equipment_skills_robots.md section 3) ------------------

const ROBOTS_TABLE: StringName = &"robots"
const ROBOT_STATES: Array[String] = ["assembling", "commissioning", "released"]
## A new sensor's error is up to this share of its MPE [PLACEHOLDER].
const ROBOT_START_ERROR_RATIO: float = 0.5


func robot_frame(frame_id: String) -> Dictionary:
	return DataManager.get_record(ROBOTS_TABLE, frame_id, "frames")


## The robot a sensor is on ("TR-1"), or "" for any other instrument.
static func robot_of(instrument_id: String) -> String:
	return instrument_id.get_slice("@", 1) if "@" in instrument_id else ""


## True for a sensor of a robot that isn't released: the bench calibrates it,
## but it is not audited and can't cost credibility for falling overdue.
func is_commissioning(instrument_id: String) -> bool:
	var robot: String = robot_of(instrument_id)
	return robot != "" and robots.get(robot, {}).get("state", "") != "released"


## A robot's sensor ids, in data order. None until it is assembled.
func robot_sensor_ids(robot_id: String) -> Array[String]:
	return _robot_sensor_ids({ robot_id: robots[robot_id] }) if robots.has(robot_id) else [] as Array[String]


func _robot_sensor_ids(of_robots: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for robot_id: Variant in of_robots:
		var robot: Dictionary = of_robots[robot_id]
		if robot["state"] == "assembling":
			continue
		for model: Variant in robot_frame(robot["frame"]).get("sensors", []):
			ids.append("%s@%s" % [model, robot_id])
	return ids


## Gives `sensors` exactly the sensors of `of_robots`, keeping those it has.
func _sync_robot_sensors(of_robots: Dictionary) -> void:
	var wanted: Array[String] = _robot_sensor_ids(of_robots)
	for id: Variant in sensors.keys():
		if robot_of(str(id)) != "" and not str(id) in wanted:
			sensors.erase(id)
	for id: String in wanted:
		if sensors.has(id):
			continue
		var sensor: DriftingSensor = DriftingSensor.from_config(id)
		var robot_id: String = robot_of(id)
		sensor.display_name = "%s %s" % [robot_id, sensor.display_name]
		sensor.short_name = "%s %s" % [robot_id, sensor.short_name]
		sensor.max_error = sensor.mpe * MAX_ERROR_MPE_MULTIPLE
		sensor.cal_interval_days = int(_interval_cfg("initial_days", 5.0))
		sensor.reseed(hash("%d:%s" % [world_seed, id]))
		sensor.start_uncalibrated(ROBOT_START_ERROR_RATIO)
		sensors[id] = sensor


# A signature can outlive a guest's place on the farm.
static func _robot_grader(who: String) -> bool:
	var number: int = who.trim_prefix("player_").to_int()
	return number > 0 and who == "player_%d" % number


## Why a save's robots can't load, or "".
func _robots_dict_problem(saved: Dictionary, logged: int = -1) -> String:
	for id: Variant in saved:
		var robot: Variant = saved[id]
		if typeof(id) != TYPE_STRING or id == "" or "@" in id:
			return "'robots' has a bad robot id."
		if typeof(robot) != TYPE_DICTIONARY:
			return "Robot '%s' is not a dictionary." % id
		for key: String in ["frame", "name", "state", "ordered_by"]:
			if typeof(robot.get(key)) != TYPE_STRING:
				return "Robot '%s' has no %s." % [id, key]
		if robot_frame(robot["frame"]).is_empty():
			return "Robot '%s' has an unknown frame." % id
		if not robot["state"] in ROBOT_STATES or typeof(robot.get("done_day")) != TYPE_INT:
			return "Robot '%s' has a bad state or done_day." % id
		if not DriftingSensor.valid_grade_record(robot) or (robot.has("first_grade") and (
				robot.state == "assembling" or not robot.has("overhaul") or not _robot_grader(robot.get("graded_by", "")))):
			return "Robot '%s' has a bad joint setup grade." % id
		var cards: Variant = robot.get("cards", [])
		if typeof(cards) != TYPE_ARRAY or not (cards as Array).all(_is_card):
			return "Robot '%s' has a bad job card." % id
		for key: String in ["holding", "override", "override_logged"]:
			if typeof(robot.get(key, false)) != TYPE_BOOL:
				return "Robot '%s' has a bad %s." % [id, key]
		if typeof(robot.get("override_by", "")) != TYPE_STRING:
			return "Robot '%s' has a bad override_by." % id
		if typeof(robot.get("proposals_made", 0)) != TYPE_INT or int(robot.get("proposals_made", 0)) < 0:
			return "Robot '%s' has a bad proposals_made." % id
		if robot.has("review") and not ReviewPlan.is_plan(robot["review"], logged):
			return "Robot '%s' has a bad review plan." % id
		if robot.has("paint") and not Cosmetics.is_robot_paint(robot["paint"]):
			return "Robot '%s' has a bad paint." % id
		if robot.has("nameplate") and (typeof(robot["nameplate"]) != TYPE_STRING or Cosmetics.clean_nameplate(robot["nameplate"]) != robot["nameplate"]):
			return "Robot '%s' has a bad nameplate." % id
	return ""


func robot_cost_text(frame_id: String) -> String:
	var frame: Dictionary = robot_frame(frame_id)
	var spools: int = int(frame.get("cost_spools", 0))
	return "%s + %s silk spool%s" % [
		lab_cost_text(int(frame.get("cost_credits", 0)), int(frame.get("cost_ore", 0))),
		SP811.integer(spools), "" if spools == 1 else "s"]


## Why `player_id` can't order this robot now, or "". One build at a time
## [ASSUMPTION].
func robot_build_problem(frame_id: String, player_id: String = "") -> String:
	var frame: Dictionary = robot_frame(frame_id)
	if frame.is_empty():
		return "There is no such robot."
	for id: Variant in robots:
		if robots[id]["state"] == "assembling":
			return "%s is still being assembled." % robots[id]["name"]
	var ordinals: Array[String] = ["The first", "A second", "A third", "A fourth"]
	var gate: String = lab_gate_problem(robot_gate_id(), "%s robot" % (ordinals[robots.size()] if robots.size() < ordinals.size() else "Another"))
	if gate != "":
		return gate
	var skill_problem: String = _robot_skill_problem(frame, player_id)
	if skill_problem != "":
		return skill_problem
	var standard: String = str(frame.get("required_standard", ""))
	if standard != "":
		var title: String = instrument_name(standard, true)
		if not owned_standards.has(standard):
			return "Needs the %s: its sensors are calibrated against it." % title
		if at_oirm.has(standard):
			return "The %s is at OIRM until day %s." % [title, SP811.integer(int(at_oirm[standard]))]
		var fault: String = standard_problem(standard)
		if fault != "":
			return "The %s is %s." % [title, fault]
		if is_tagged(standard):
			return TagOut.refusal(self, standard)
	# Without all of them the robot could never be released.
	for model: Variant in frame.get("sensors", []):
		var by: String = str(DataManager.get_value(DRIFT_TABLE, "robot_sensors/%s/calibrated_by" % model, ""))
		if not owned_standards.has(by):
			return "Needs the %s: its %s is calibrated against it." % [instrument_name(by, true),
				str(DataManager.get_value(DRIFT_TABLE, "robot_sensors/%s/short_name" % model, model))]
	if credits < int(frame.get("cost_credits", 0)) or crystal_ore < int(frame.get("cost_ore", 0)) \
			or optical_silk_spools < int(frame.get("cost_spools", 0)):
		return "Costs %s; you have %s CR, %s crystal ore and %s silk." % [robot_cost_text(frame_id),
			SP811.integer(credits), SP811.integer(crystal_ore), spool_count_text()]
	return ""


## Orders a robot: pays, and assembly finishes some mornings later. Returns ""
## or why not.
func build_robot(frame_id: String, player_id: String = "") -> String:
	if player_id == "":
		player_id = local_player_id
	var problem: String = robot_build_problem(frame_id, player_id)
	if problem != "":
		return problem
	var frame: Dictionary = robot_frame(frame_id)
	_lab_pay(int(frame.get("cost_credits", 0)), int(frame.get("cost_ore", 0)))
	for i: int in int(frame.get("cost_spools", 0)):
		_take_spool(true)
	silk_changed.emit(optical_silk_spools)
	var number: int = robots.size() + 1
	while robots.has("%s-%d" % [frame.get("id_prefix", "R"), number]):
		number += 1
	var id: String = "%s-%d" % [frame.get("id_prefix", "R"), number]
	robots[id] = {
		"frame": frame_id,
		"name": "%s %s" % [frame.get("display_name", frame_id), id],
		"state": "assembling",
		"done_day": GameClock.get_day_index() + maxi(int(frame.get("assembly_days", 1)), 1),
		"ordered_by": player_id,
	}
	post_phone("ROBOT: %s is being assembled, ready the morning of day %s." % [
		robots[id]["name"], SP811.integer(robots[id]["done_day"])])
	robots_changed.emit()
	return ""


## Each morning: assembled robots come to the bench, uncalibrated.
func _finish_robot_builds(day: int) -> void:
	for id: Variant in robots:
		var robot: Dictionary = robots[id]
		if robot["state"] != "assembling" or day < int(robot["done_day"]):
			continue
		robot["state"] = "commissioning"
		_sync_robot_sensors(robots)
		_award_xp("build_robot", robot["ordered_by"])
		_award_lab_xp("lab_robot", robot["ordered_by"])
		post_phone("ROBOT: %s is assembled. Calibrate its %s sensors at the bench, then release it at Bram's bay." % [
			robot["name"], SP811.integer(robot_sensor_ids(str(id)).size())])
		robots_changed.emit()


## What a robot's sensor still needs before release, or "".
func robot_sensor_problem(instrument_id: String) -> String:
	var record: Dictionary = last_cal_records.get(instrument_id, {})
	var sensor: DriftingSensor = get_sensor(instrument_id)
	if record.is_empty() or sensor == null:
		return "not calibrated"
	if not record.get("traceable", false):
		return "last calibration not traceable"
	if record.get("suspect", false) or suspect_units.has(instrument_id):
		return "suspect, recalled"
	if record.get("result", "") != CalUncertainty.PASS:
		return "last result %s: calibrate it again" % record.get("result", "?")
	return "overdue" if sensor.is_overdue(GameClock.get_day_index()) else ""


## Why a robot can't be released to work, or "".
func robot_release_problem(robot_id: String) -> String:
	if not robots.has(robot_id):
		return "There is no such robot."
	var robot: Dictionary = robots[robot_id]
	if robot["state"] == "assembling":
		return "%s is still being assembled." % robot["name"]
	if robot["state"] == "released":
		return "%s is already released." % robot["name"]
	var ids: Array[String] = robot_sensor_ids(robot_id)
	if ids.is_empty():
		return "%s has no sensors to calibrate." % robot["name"]
	var left: PackedStringArray = []
	for id: String in ids:
		var problem: String = robot_sensor_problem(id)
		if problem != "":
			left.append("%s (%s)" % [instrument_name(id), problem])
	return "" if left.is_empty() else "Not ready: %s." % ", ".join(left)


func robot_grade(robot_id: String) -> String:
	return robots.get(robot_id, {}).get("first_grade", MinigameScore.UNGRADED)


func _robot_setup_problem(robot_id: String, who: String) -> String:
	if FarmCommands.guest or not _robot_grader(who):
		return "Only a player can set the joints."
	if not robots.has(robot_id):
		return "There is no such robot."
	if robots[robot_id].state not in ["commissioning", "released"]:
		return "That robot is still being assembled."
	if not fuel_at_bram_bay(who) or is_autopilot_moving(rover_for(who)):
		return "Park in Bram's bay first."
	return ""


func setup_robot(robot_id: String, player_id: String, score: int = MinigameScore.SKIPPED) -> Dictionary:
	var problem: String = _robot_setup_problem(robot_id, player_id)
	if problem != "":
		return {"ok": false, "reason": problem}
	var answer: Dictionary = _settle_setup(robots[robot_id], "robot", player_id, score)
	if answer.ok:
		robots_changed.emit()
	return answer


func overhaul_robot(robot_id: String, player_id: String) -> String:
	var problem: String = _robot_setup_problem(robot_id, player_id)
	if problem == "":
		problem = _buy_overhaul(robots[robot_id], "robot")
	if problem == "":
		robots_changed.emit()
	return problem


## Commissions a robot: every sensor's last calibration must be a traceable,
## in-date pass. From now on its sensors are audited. Returns "" or why not.
func release_robot(robot_id: String, player_id: String = "") -> String:
	var problem: String = robot_release_problem(robot_id)
	if problem != "":
		return problem
	robots[robot_id]["state"] = "released"
	_award_xp("commission_robot", player_id)
	_award_lab_xp("lab_robot", player_id)
	post_phone("ROBOT: %s is commissioned and released. Its sensors are on the audit list." % robots[robot_id]["name"])
	robots_changed.emit()
	return ""


# --- Robot job cards (docs/design/equipment_skills_robots.md section 3.3) ------

const JOB_WATER: String = "water"
const JOB_CALIBRATE: String = "calibrate"
const JOB_COLLECT: String = "collect_spool"
## What can start each job's card: a clock time, soil that reads off target, an
## instrument coming due or nearing the guard band, or a silk spool that is ready.
const CARD_TRIGGERS: Dictionary[String, Array] = {
	JOB_WATER: ["clock", "soil"],
	JOB_CALIBRATE: ["clock", "due", "amber"],
	JOB_COLLECT: ["spool"],
}
## The robot sensors each job wears. The joint setup scales one use.
const JOB_WEARS: Dictionary[String, Array] = {
	JOB_WATER: ["robot_joint_encoder", "robot_tank_pressure", "robot_soil_probe"],
	JOB_CALIBRATE: ["robot_joint_encoder"],
	JOB_COLLECT: ["robot_joint_encoder", "robot_grip_torque"],
}
## A robot's silk is counted under this and the species in action_counts, for the player who
## added the card, until the next 06:00 (_post_robot_silk): saved with them, no XP, no quest.
const ROBOT_SILK_COUNT: String = "robot_silk_today:"
## The most spools the farm's robots take from one tank from one 06:00 to the next [PLACEHOLDER].
const ROBOT_SPOOLS_A_TANK: int = 1
## With this many whole spools of one spider in stock, robots leave her next one in the tank
## [PLACEHOLDER]. The most the farm can want of one kind at once: every workshop recipe with silk
## (19), four robots and the relay. The Larder's colony (LARDER_COLONY_SIZE) is 6.
const SILK_SHELF: int = 24
## How many tanks the morning's silk line names [PLACEHOLDER].
const ROBOT_SILK_NAMES: int = 4
## A "due" card starts this many days before its instrument is due [PLACEHOLDER].
const DUE_CARD_LEAD_DAYS: int = 1
## A soil card starts once the robot's probe reads this share of a crop's
## tolerance band away from its target [PLACEHOLDER].
const SOIL_CARD_BAND_RATIO: float = 0.25
## How far off a trim is with the tank gauge at its MPE [PLACEHOLDER].
const TANK_DOSE_ERROR_AT_MPE: float = 0.1


## Job cards a robot can hold: one per Robotics level up to the table's end.
func robot_card_slots(player_id: String = "") -> int:
	var slots: Variant = DataManager.get_value(ROBOTS_TABLE, "job_slots_by_level", [1])
	if typeof(slots) != TYPE_ARRAY or (slots as Array).is_empty():
		return 0
	return int(slots[clampi(skill_level("robotics", player_id), 1, (slots as Array).size()) - 1])


func robot_cards(robot_id: String) -> Array:
	return robots.get(robot_id, {}).get("cards", [])


func _robot_program_problem(robot_id: String) -> String:
	if not robots.has(robot_id):
		return "There is no such robot."
	if robots[robot_id]["state"] != "released":
		return "%s is not released." % robots[robot_id]["name"]
	if not relay_has_los():
		return "No line of sight to the relay. %s keeps its last program." % robots[robot_id]["name"]
	return ""


## Adds a WATER card: the robot trims the irrigation set points of growing
## crops by its own soil probe. "clock" runs at `hour` every `every_days` days,
## first at the next such time; "soil" runs when the soil reads off target.
## The job gate is checked only when adding a card: old saves with an existing
## WATER card on a robot keep it and keep running it without a reference gauge.
## Returns "" or why not.
func add_robot_card(robot_id: String, trigger: String, hour: int = 6, every_days: int = 1, player_id: String = "") -> String:
	if player_id == "":
		player_id = local_player_id
	var problem: String = _robot_program_problem(robot_id)
	if problem == "":
		problem = robot_job_gate(JOB_WATER, player_id)
	if problem != "":
		return problem
	var card: Dictionary = { "trigger": trigger, "job": JOB_WATER, "hour": hour, "every_days": every_days,
		"last_day": _latest_day_at(hour) + 1 - every_days, "added_by": player_id }
	if not _is_card(card):
		return "There is no such job card."
	if robot_cards(robot_id).size() >= robot_card_slots(player_id):
		return "%s has no free job slot." % robots[robot_id]["name"]
	robots[robot_id]["cards"] = robot_cards(robot_id) + [card]
	robots_changed.emit()
	return ""


## Adds a CALIBRATE card for `target`, a unit the bench calibrates, against the
## standard it always uses. "due" runs as the target comes due, "amber" as its
## record nears the guard band, and "clock" as in add_robot_card. Returns "" or why not.
func add_robot_calibrate_card(robot_id: String, target: String, trigger: String = "due", hour: int = 6,
		every_days: int = 1, player_id: String = "") -> String:
	if player_id == "":
		player_id = local_player_id
	var problem: String = _robot_program_problem(robot_id)
	if problem == "":
		problem = robot_job_gate(JOB_CALIBRATE, player_id)
	if problem == "":
		problem = _robot_target_problem(robot_id, target, player_id)
	if problem != "":
		return problem
	# Due and amber cards may run at once [ASSUMPTION]; clock cards wait.
	var last_day: int = _latest_day_at(hour) + (-1 if trigger in ["due", "amber"] else 1 - every_days)
	var card: Dictionary = { "trigger": trigger, "job": JOB_CALIBRATE, "hour": hour, "every_days": every_days,
		"last_day": last_day, "added_by": player_id, "target": target }
	if not _is_card(card):
		return "There is no such job card."
	if robot_cards(robot_id).size() >= robot_card_slots(player_id):
		return "%s has no free job slot." % robots[robot_id]["name"]
	robots[robot_id]["cards"] = robot_cards(robot_id) + [card]
	robots_changed.emit()
	return ""


## Adds a COLLECT SPOOL card: each morning the robot goes round the dome's tanks, for
## ROBOT_SPOOLS_A_TANK from each. Returns "" or why not.
func add_robot_collect_card(robot_id: String, player_id: String = "") -> String:
	if player_id == "":
		player_id = local_player_id
	var problem: String = _robot_program_problem(robot_id)
	if problem == "":
		problem = robot_job_gate(JOB_COLLECT, player_id)
	if problem == "":
		problem = robot_collect_problem(robot_id)
	if problem != "":
		return problem
	if robot_cards(robot_id).size() >= robot_card_slots(player_id):
		return "%s has no free job slot." % robots[robot_id]["name"]
	robots[robot_id]["cards"] = robot_cards(robot_id) + [{ "trigger": "spool", "job": JOB_COLLECT, "hour": 6, "every_days": 1,
		"last_day": _latest_day_at(6), "added_by": player_id }]
	robots_changed.emit()
	return ""


## What this robot's grip still needs before it is given a COLLECT SPOOL card, or
## "". Only the calibration record counts: the true error is hidden.
func robot_collect_problem(robot_id: String) -> String:
	var grip: String = "robot_grip_torque@" + robot_id
	var problem: String = robot_sensor_problem(grip)
	return "" if problem == "" else "COLLECT SPOOL cards need a calibrated grip. %s: %s." % [instrument_name(grip, true), problem]


## The Robotics level the farm's next robot of this frame takes: "extra_robot_levels"
## more for each robot already here, unless "robotics_level_by_robot" names a level for
## that robot's number (the fourth comes sooner, now that a full silk shelf stops robots).
func robot_level_needed(frame: Dictionary) -> int:
	var by_rule: int = int(frame.get("robotics_level", 1)) + robots.size() * int(frame.get("extra_robot_levels", 0))
	return int((frame.get("robotics_level_by_robot", {}) as Dictionary).get(str(robots.size() + 1), by_rule))


## The Robotics a player needs to order the next robot of this frame, or "".
func _robot_skill_problem(frame: Dictionary, player_id: String = "") -> String:
	var needs: int = robot_level_needed(frame)
	return "" if skill_level("robotics", player_id) >= needs else "Needs Robotics level %s." % SP811.integer(needs)


## What a job's card still needs, or "": the lab level of its row (lab_gate in
## data/robots.json, section 3.4), then the player's skill levels, then any
## required_standard the farm must own (ownership only [PLACEHOLDER]).
func robot_job_gate(job: String, player_id: String = "") -> String:
	var rec: Dictionary = DataManager.get_record(ROBOTS_TABLE, job, "jobs")
	var row: String = str(rec.get("lab_gate", ""))
	var gate: String = "" if row == "" else lab_gate_problem(row, "%s cards" % job.replace("_", " ").to_upper())
	if gate != "":
		return gate
	gate = _robot_job_skill_gate(job, player_id)
	if gate != "":
		return gate
	var standard: String = str(rec.get("required_standard", ""))
	if standard != "" and not owned_standards.has(standard):
		# [PLACEHOLDER] Job card standard-ownership gate wording.
		var title: String = instrument_name(standard, true)
		if job == JOB_WATER:
			return "The WATER card needs a %s to check the tank." % title
		return "%s cards need a %s." % [job.replace("_", " ").to_upper(), title]
	return ""


## The skill levels a job's card still needs, or "".
func _robot_job_skill_gate(job: String, player_id: String = "") -> String:
	var gate: Dictionary = DataManager.get_record(ROBOTS_TABLE, job, "jobs").get("skill_gate", {})
	var missing: PackedStringArray = []
	for skill: Variant in gate:
		if skill_level(str(skill), player_id) < int(gate[skill]):
			missing.append("%s level %s" % [DataManager.get_record(SKILLS_TABLE, str(skill), "skills").get("display_name", skill),
				SP811.integer(int(gate[skill]))])
	return "" if missing.is_empty() else "%s cards need %s." % [
		job.replace("_", " ").to_upper(), " and ".join(missing)]


## The units a robot can be given a CALIBRATE card for.
func robot_calibrate_targets(robot_id: String, player_id: String = "") -> Array[String]:
	return bench_unit_ids().filter(func(id: String) -> bool:
		return _robot_target_problem(robot_id, id, player_id) == "")


## The units in service it can't have a CALIBRATE card for: each reason -> their ids.
func robot_calibrate_gaps(robot_id: String, player_id: String = "") -> Dictionary:
	var gaps: Dictionary = {}
	for id: String in bench_unit_ids():
		var problem: String = _robot_target_problem(robot_id, id, player_id)
		if problem != "":
			gaps.get_or_add(problem, []).append(id)
	return gaps


## Why a robot's CALIBRATE card can't be for this instrument, or "". A robot
## never calibrates itself, and it leaves the standards to people [ASSUMPTION].
func _robot_target_problem(robot_id: String, target: String, player_id: String) -> String:
	if not target in bench_unit_ids():
		return "The bench calibrates no such unit."
	if target == FUEL_GAUGE_ID:
		return FUEL_GAUGE_BENCH_REFUSAL
	if robot_of(target) == robot_id:
		return "A robot never calibrates itself."
	var budget: Dictionary = calibration_budget(target, player_id, true)
	if not budget["clean"]:
		return "With %s doing it, TUR %s:1 is under %s:1." % [robots[robot_id]["name"], SP811.number(budget["tur"], 1),
			SP811.number(CalUncertainty.tur_clean(), 0)]
	return ""


func remove_robot_card(robot_id: String, index: int) -> String:
	var problem: String = _robot_program_problem(robot_id)
	if problem != "":
		return problem
	var cards: Array = robot_cards(robot_id).duplicate()
	if index < 0 or index >= cards.size():
		return "There is no such job card."
	cards.remove_at(index)
	robots[robot_id]["cards"] = cards
	robots_changed.emit()
	return ""


## Sets how a CALIBRATE card signs (ReviewPlan.HOWS): it asks first and a player signs, it works to
## the review plan, or it signs alone, as every card did before and as a new one still does.
## Returns "" or why not.
func set_robot_card_signing(robot_id: String, index: int, how: String) -> String:
	var problem: String = _robot_program_problem(robot_id)
	if problem != "":
		return problem
	var cards: Array = robot_cards(robot_id).duplicate(true)
	if index < 0 or index >= cards.size() or cards[index]["job"] != JOB_CALIBRATE or not how in ReviewPlan.HOWS:
		return "There is no such job card."
	cards[index]["ask"] = how == ReviewPlan.HOW_ASK
	cards[index].erase("plan")
	if how == ReviewPlan.HOW_PLAN:
		cards[index]["plan"] = true
	robots[robot_id]["cards"] = cards
	robots_changed.emit()
	return ""


## Accepts or rejects proposal `number` of a robot (JigProposal.answer). Returns "" or why not.
func answer_jig_proposal(robot_id: String, number: int, accept: bool, player_id: String = "") -> String:
	return JigProposal.answer(self, robot_id, number, accept, _player(player_id))


func robot_card_text(card: Dictionary) -> String:
	var job: String = "WATER all plots"
	if card["job"] == JOB_CALIBRATE:
		job = ("PROPOSE A CALIBRATION OF %s" if card.get("ask", false) else "CALIBRATE %s") % instrument_name(card["target"], true)
	elif card["job"] == JOB_COLLECT:
		job = "COLLECT SPOOL"
	match card["trigger"]:
		"spool":
			return job + " from each tank once a day, from 06:00"  # [PLACEHOLDER]
		"soil":
			return job + " when the soil reads off target"
		"due":
			return job + " as it comes due"
		"amber":
			return job + " when its record nears the guard band"
	return job + " at %02d:00 %s" % [card["hour"],
		"every day" if card["every_days"] == 1 else "every %s days" % SP811.integer(card["every_days"])]


static func _is_card(card: Variant) -> bool:
	if typeof(card) != TYPE_DICTIONARY:
		return false
	for key: String in ["hour", "every_days", "last_day"]:
		if typeof(card.get(key)) != TYPE_INT:
			return false
	for key: String in ["trigger", "job", "added_by"]:
		if typeof(card.get(key)) != TYPE_STRING:
			return false
	if typeof(card.get("target", "")) != TYPE_STRING or (card["job"] == JOB_CALIBRATE and not card.has("target")):
		return false
	if typeof(card.get("ask", false)) != TYPE_BOOL or typeof(card.get("plan", false)) != TYPE_BOOL:
		return false
	if card.get("plan", false) and (card["job"] != JOB_CALIBRATE or card.get("ask", false)):
		return false
	return card["trigger"] in CARD_TRIGGERS.get(card["job"], []) \
			and card["hour"] >= 0 and card["hour"] < 24 and card["every_days"] >= 1


## The last game day whose `hour` has come (0 before the first).
func _latest_day_at(hour: int) -> int:
	var day: int = GameClock.get_day_index()
	return day if GameClock.elapsed_at_hour(day, float(hour)) <= GameClock.elapsed_days + BAND_EPSILON else day - 1


## Each released robot runs the first card whose trigger holds. It needs no
## line of sight for that.
func _run_robot_cards() -> void:
	_cards_running = true
	for id: Variant in robots:
		if robots[id]["state"] != "released":
			continue
		_update_interlock(str(id))
		JigProposal.tick(self, str(id))
		if is_robot_holding(str(id)):
			continue
		for card: Dictionary in robot_cards(str(id)):
			if _robot_job_tagged(str(id), card["job"]) or not _card_is_due(str(id), card):
				continue
			# Sora-7 may be suspended as it starts (FormC1). A card that has to wait then keeps its turn.
			if card["job"] == JOB_CALIBRATE and str(id) == FormC1.robot_of(self) \
					and not FormC1.signs_own(self, str(id)) and not _card_is_due(str(id), card):
				continue
			card["last_day"] = _latest_day_at(card["hour"])
			match card["job"]:
				JOB_CALIBRATE:
					_robot_calibrate(str(id), card)
				JOB_COLLECT:
					_robot_collect(str(id), card["added_by"])
				_:
					_robot_water(str(id), card["added_by"])
			_update_interlock(str(id))
			break
	_cards_running = false
	_post_lost_robot_work()


## Just before 06:00: what a review plan left waiting and can wait no longer (JigProposal).
func _robots_before_morning(_day_index: int) -> void:
	for id: Variant in robots:
		if robots[id]["state"] == "released":
			_update_interlock(str(id))
			JigProposal.before_morning(self, str(id))


## Whether one of the sensors `job` uses is tagged: its cards wait, and are not used up.
func _robot_job_tagged(robot_id: String, job: String) -> bool:
	return (JOB_WEARS.get(job, []) as Array).any(func(model: String) -> bool: return is_tagged("%s@%s" % [model, robot_id]))


func _card_is_due(robot_id: String, card: Dictionary) -> bool:
	return _card_triggered(robot_id, card) and not JigProposal.must_wait(self, robot_id, card)


func _card_triggered(robot_id: String, card: Dictionary) -> bool:
	if card["trigger"] == "clock":
		return _latest_day_at(card["hour"]) - int(card["last_day"]) >= int(card["every_days"])
	if card["trigger"] == "spool":
		return _robot_spool_tank() != ""
	if card["trigger"] in ["due", "amber"]:
		# One try per card day [ASSUMPTION], including refused calibrations.
		if _latest_day_at(card["hour"]) <= int(card["last_day"]):
			return false
		var target: DriftingSensor = get_sensor(card["target"])
		if target == null:
			return false
		var today: int = GameClock.get_day_index()
		if card["trigger"] == "due":
			return target.cal_due_day - today <= DUE_CARD_LEAD_DAYS or target.runs_out_today(today)
		# These spec fields come from sensor_drift_config, including the guard-band ratio.
		return record_reaches_guard_band(last_cal_records.get(card["target"], {}), today,
			target.daily_drift(), target.mpe, target.acceptance_ratio)
	# Off by a plot it can't bring the soil it reads on target, so it tries once
	# a day [PLACEHOLDER] instead of every tick.
	if _robot_plot_offset(robot_id) != 0 and _latest_day_at(card["hour"]) <= int(card["last_day"]):
		return false
	for cell: Vector3i in plantings:
		var limit: float = float(crop(plantings[cell]["crop_id"]).get("tolerance_band", 0.0)) * SOIL_CARD_BAND_RATIO
		if absf(_robot_soil_gap(robot_id, cell)) > limit and _robot_trim_steps(robot_id, cell) != 0:
			return true
	return false


## Projects the recorded as-left error using only published daily drift and whole
## days since the record [ASSUMPTION]. An unknown record calls for a check
## [ASSUMPTION]. The configured guard-band edge is inclusive for this trigger.
static func record_reaches_guard_band(record: Dictionary, today: int, daily_drift: float,
		mpe: float, guard_band_ratio: float) -> bool:
	if record.is_empty():
		return true
	var as_left: float = float(record["as_left"])
	var days: int = maxi(0, today - int(record["day"]))
	# Drift follows the record's sign [ASSUMPTION]; zero uses the drift magnitude.
	var drift: float = absf(daily_drift) * days
	return absf(as_left + (-drift if as_left < 0.0 else drift)) >= guard_band_ratio * mpe


## The crop's target less what the robot's own probe reads (fractions). 0.0 for
## a crop that is ready, whose soil no longer counts.
func _robot_soil_gap(robot_id: String, cell: Vector3i) -> float:
	var probe: DriftingSensor = get_sensor("robot_soil_probe@" + robot_id)
	if probe == null or is_crop_ready(cell):
		return 0.0
	var reading: float = soil_moisture(cell) * 100.0 + probe.error
	if probe.resolution > 0.0:
		reading = snappedf(reading, probe.resolution)
	return float(crop(plantings[cell]["crop_id"]).get("soil_moisture_target", 0.0)) - reading / 100.0


## Set point steps that bring the robot's reading to the target, as far as the
## set point can still move.
func _robot_trim_steps(robot_id: String, cell: Vector3i) -> int:
	var setpoint: float = plantings[cell]["setpoint"]
	var steps: int = roundi(_robot_soil_gap(robot_id, cell) / SETPOINT_STEP)
	return clampi(steps, -roundi(setpoint / SETPOINT_STEP), roundi((1.0 - setpoint) / SETPOINT_STEP))


## WATER: trims every growing crop's set point, as well as its joints and tank
## let it. A job that changes nothing earns no XP and isn't reported.
func _robot_water(robot_id: String, player_id: String) -> void:
	# Every plot is read before any is trimmed: a trim can land on the next one.
	var steps_for: Dictionary = {}
	for cell: Vector3i in plantings:
		var steps: int = roundi(_robot_trim_steps(robot_id, cell) * _robot_dose(robot_id))
		if steps != 0:
			steps_for[cell] = steps
	if steps_for.is_empty():
		return
	var trimmed: int = 0
	for cell: Vector3i in steps_for:
		var lands: Vector3i = cell + Vector3i(_robot_plot_offset(robot_id), 0, 0)
		if not plantings.has(lands):
			continue
		var before: float = plantings[lands]["setpoint"]
		if adjust_setpoint(lands, steps_for[cell]) != before:
			trimmed += 1
	_wear_robot(robot_id, JOB_WATER)
	if trimmed > 0:
		_award_xp("robot_job", player_id)
		post_phone("ROBOT: %s trimmed the irrigation set point of %s plot%s by its own soil probe." % [
			robots[robot_id]["name"], SP811.integer(trimmed), "" if trimmed == 1 else "s"])


## CALIBRATE: the robot calibrates the card's unit against its standard, taking
## no bench time [ASSUMPTION]. It won't use a standard that isn't traceable. A card
## that asks first leaves a proposal instead, and so does one on the review plan when
## the reading has to be looked at (ReviewPlan.look_for), unless the interlock is overridden.
func _robot_calibrate(robot_id: String, card: Dictionary) -> void:
	var player: String = card["added_by"]
	var target: String = card["target"]
	if FormC1.signs_own(self, robot_id):
		_robot_calibrate_alone(robot_id, target, player)
		return
	var asks: bool = card.get("ask", false)
	var on_plan: bool = ReviewPlan.on_plan(card)
	if (asks or on_plan) and not is_interlock_overridden(robot_id):
		var problem: String = _robot_cal_problem(robot_id, target, player)
		if problem == "":
			problem = str(_calibration_refusal(target, player, true).get("reason", ""))
		if problem != "":
			_post_robot_refusal(robot_id, target, problem)
			return
		var look: String = ReviewPlan.look_for(self, robot_id, JigProposal.reading_of(self, robot_id, target, player)) if on_plan else ""
		# Every place for a proposal is taken: it signs this one, and the look stays due.
		# And a unit already overdue does not wait for a sample's sake.
		if look == ReviewPlan.LOOK_SAMPLE and (not JigProposal.has_place(self, robot_id) or get_sensor(target).is_overdue(GameClock.get_day_index())):
			look = ""
		if asks or look != "":
			problem = JigProposal.read(self, robot_id, target, player, false, look)
			if problem != "":
				_post_robot_refusal(robot_id, target, problem)
			elif look == ReviewPlan.LOOK_SAMPLE:
				ReviewPlan.look_taken(self, robot_id)
				robots_changed.emit()
			return
		if _robot_calibrate_alone(robot_id, target, player):
			ReviewPlan.signed_alone(self, robot_id)
			robots_changed.emit()
		return
	_robot_calibrate_alone(robot_id, target, player)


## The robot calibrates and signs by itself. False if it would not, and then it said why.
## `wears` is false for one it had read already: that reading was the wear.
func _robot_calibrate_alone(robot_id: String, target: String, player_id: String, wears: bool = true) -> bool:
	var record: Dictionary = {}
	var problem: String = _robot_cal_problem(robot_id, target, player_id)
	if problem == "":
		record = calibrate(target, player_id, true, 0.0, robot_id)
		problem = record.get("reason", "")
	if problem != "":
		_post_robot_refusal(robot_id, target, problem)
		return false
	if wears:
		_wear_robot(robot_id, JOB_CALIBRATE)
	_report_robot_calibration(robot_id, record, player_id)
	return true


## Why a robot would not start on this unit by itself, or "".
func _robot_cal_problem(robot_id: String, target: String, player_id: String) -> String:
	var problem: String = _robot_target_problem(robot_id, target, player_id)
	if problem != "":
		return problem
	var standard_id: String = get_sensor(target).calibrated_by
	var fault: String = standard_problem(standard_id)
	return "" if fault == "" else "The %s is %s." % [instrument_name(standard_id, true), fault]


func _post_robot_refusal(robot_id: String, target: String, problem: String) -> void:
	post_phone("ROBOT: %s did not calibrate the %s. %s" % [robots[robot_id]["name"], instrument_name(target, true), problem])


func _report_robot_calibration(robot_id: String, record: Dictionary, player_id: String) -> void:
	# As for a player's calibration: no XP before half the interval has run.
	# Nor for a record that is not traceable (read against a bad standard).
	if record["traceable"] and record_ran_half(record):
		_award_xp("robot_job", player_id)
	post_phone("ROBOT: %s calibrated the %s: %s, TUR %s:1.%s" % [robots[robot_id]["name"], instrument_name(record["instrument_id"], true),
		record["result"], SP811.number(record["tur"], 1), FormC1.signed_text(self, record, "phone_signed")])


## The tank a robot empties next: "main" for the dome's first tarantula, else the first
## caught one whose spool is ready, in the order they moved in. "" when there is none.
## All robots share the day's round: a tank that has given its ROBOT_SPOOLS_A_TANK waits for
## the next 06:00, and one with nothing ready at 06:00 is visited once it has.
## Orin's Terracotta Knee asks for a spool the player collects, so while that step is open
## robots leave her tank alone.
func _robot_spool_tank() -> String:
	if is_spool_ready() and _robot_silk_today(String(dome_species_id)) < ROBOT_SPOOLS_A_TANK and not silk_shelf_full(String(dome_species_id)):
		return "main"
	for id: Variant in enclosures:
		if is_enclosure_spool_ready(str(id)) and _robot_silk_today(str(id)) < ROBOT_SPOOLS_A_TANK and not (str(id) == TERRACOTTA_KNEE and _quest_open(TERRACOTTA_KNEE)
				and not "collect" in quest_state[TERRACOTTA_KNEE]["steps_done"]) and not silk_shelf_full(str(id)):
			return str(id)
	return ""


## Are SILK_SHELF whole spools of this spider in stock? Damaged ones don't count: no quest takes them.
func silk_shelf_full(species: String) -> bool:
	var whole: int = 0
	for i: int in _spool_species.size():
		if _spool_species[i] == StringName(species) and not _is_spool_damaged(i):
			whole += 1
			if whole >= SILK_SHELF:
				return true
	return false


## Why a ready spool stays in this tank ("main" or a species), as one more status line, or "".
## Only for a farm with a robot that would fetch it.
func silk_shelf_line(tank: String) -> String:
	var main: bool = tank == "main"
	if not (is_spool_ready() if main else is_enclosure_spool_ready(tank)) or not silk_shelf_full(String(dome_species_id) if main else tank):
		return ""
	for id: String in robots:
		if robots[id]["state"] == "released" and robot_cards(id).any(func(card: Dictionary) -> bool: return card["job"] == JOB_COLLECT):
			return "\nThe silk shelf is full, so robots leave this spool"  # [PLACEHOLDER]
	return ""


## The spools all robots took from this spider's tank since 06:00.
func _robot_silk_today(species: String) -> int:
	var count: int = 0
	for who: Variant in action_counts:
		count += int((action_counts[who] as Dictionary).get(ROBOT_SILK_COUNT + species, {}).get("count", 0))
	return count


## COLLECT SPOOL: the robot picks up one ready spool for the farm. Not reported one by
## one: there is one for every tank (_post_robot_silk says it once). A grip that is out of
## tolerance, which works only with the interlock overridden, may damage it (section 3.4).
func _robot_collect(robot_id: String, player_id: String) -> void:
	var tank: String = _robot_spool_tank()
	if tank == "":
		return
	var species: String = String(dome_species_id) if tank == "main" else tank
	var grip: DriftingSensor = get_sensor("robot_grip_torque@" + robot_id)
	var damaged: bool = grip != null and grip.get_band() == DriftingSensor.Band.OUT_OF_TOLERANCE \
			and rng.randf() < DataManager.get_number(ITEMS_TABLE, "optical_silk_spool/bad_grip_damage_chance", 0.0)
	if tank == "main":
		collect_spool(player_id, true, damaged)
	else:
		collect_enclosure_spool(tank, player_id, true, damaged)
	_count_quest_action(player_id, ROBOT_SILK_COUNT + species)
	_wear_robot(robot_id, JOB_COLLECT)


## 06:00: one line on the silk the robots brought in during the day that ended, and from
## whom, with the shelves that filled up, or nothing. The day's counts are then taken out,
## which starts the next round.
func _post_robot_silk() -> void:
	var by_species: Dictionary[String, int] = {}
	for who: Variant in action_counts:
		var counts: Dictionary = action_counts[who]
		for key: Variant in counts.keys():
			if str(key).begins_with(ROBOT_SILK_COUNT):
				var species: String = str(key).trim_prefix(ROBOT_SILK_COUNT)
				by_species[species] = by_species.get(species, 0) + int(counts[key]["count"])
				counts.erase(key)
	if not by_species.is_empty():
		var full: Array[String] = []
		full.assign(by_species.keys().filter(silk_shelf_full))
		post_phone(robot_silk_text(by_species) + silk_full_text(full))


## "ROBOT: 12 silk spools brought in yesterday: Curlyhair 7, Cobalt Sentinel 5." The first
## ROBOT_SILK_NAMES tanks by name, the rest as one number [PLACEHOLDER].
static func robot_silk_text(by_species: Dictionary[String, int]) -> String:
	var total: int = 0
	var named: int = 0
	var parts: PackedStringArray = []
	for species: String in by_species:
		total += by_species[species]
		if parts.size() < ROBOT_SILK_NAMES:
			parts.append("%s %s" % [Substrates.species_name(species), SP811.integer(by_species[species])])
			named += by_species[species]
	if total > named:
		parts.append("other tanks %s" % SP811.integer(total - named))
	return "ROBOT: %s silk spool%s brought in yesterday: %s." % [SP811.integer(total), "" if total == 1 else "s", ", ".join(parts)]


## " The silk shelf is full: Curlyhair, Cobalt Sentinel." after the morning's line, or "" [PLACEHOLDER].
static func silk_full_text(full: Array[String]) -> String:
	if full.is_empty():
		return ""
	var names: PackedStringArray = []
	for species: String in full.slice(0, ROBOT_SILK_NAMES):
		names.append(Substrates.species_name(species))
	if full.size() > ROBOT_SILK_NAMES:
		names.append("%s more" % SP811.integer(full.size() - ROBOT_SILK_NAMES))
	return " The silk shelf is full: %s." % ", ".join(names)


func _wear_robot(robot_id: String, job: String) -> void:
	var usage: float = DataManager.get_number(DRIFT_TABLE, "unit_grades/robot_wear/" + robot_grade(robot_id), 1.0)
	for model: String in JOB_WEARS[job]:
		var sensor: DriftingSensor = get_sensor("%s@%s" % [model, robot_id])
		if sensor != null:
			sensor.add_usage(usage)
	MechRules.wear(self, "robot", MechRules.ROBOT_WEAR_PER_JOB)


## How far off a robot's work is, as a share of the unit's MPE, when its worst
## sensor is at its own MPE.
func robot_fraction_of_mpe() -> float:
	return DataManager.get_number(DRIFT_TABLE, "calibration_uncertainty/robot_fraction_of_mpe", 0.0)


## The hidden error a robot puts into a calibration of a unit with this MPE: that
## of its worst sensor, scaled [ASSUMPTION]. 0.0 for no robot.
func _robot_cal_error(robot_id: String, mpe: float) -> float:
	var worst: float = 0.0
	for id: String in robot_sensor_ids(robot_id):
		var sensor: DriftingSensor = get_sensor(id)
		if absf(sensor.error / sensor.mpe) > absf(worst):
			worst = sensor.error / sensor.mpe
	return worst * robot_fraction_of_mpe() * mpe


## How many plots along x its water lands from where it was sent: 0, or one
## plot toward the joint encoder's error once that is out of tolerance.
func _robot_plot_offset(robot_id: String) -> int:
	var encoder: DriftingSensor = get_sensor("robot_joint_encoder@" + robot_id)
	if encoder == null or encoder.get_band() != DriftingSensor.Band.OUT_OF_TOLERANCE:
		return 0
	return 1 if encoder.error > 0.0 else -1


## The share of a trim it delivers. A tank gauge that reads high doses low.
func _robot_dose(robot_id: String) -> float:
	var gauge: DriftingSensor = get_sensor("robot_tank_pressure@" + robot_id)
	return 1.0 if gauge == null else 1.0 - TANK_DOSE_ERROR_AT_MPE * gauge.error / gauge.mpe


# --- Robot interlock (section 3.3) ---------------------------------------------

## The robot's sensors that are out of tolerance, in data order.
func robot_out_of_tolerance(robot_id: String) -> Array[String]:
	return robot_sensor_ids(robot_id).filter(func(id: String) -> bool:
		return not is_tagged(id) and get_sensor(id).get_band() == DriftingSensor.Band.OUT_OF_TOLERANCE)


## True while the interlock keeps a released robot from working.
func is_robot_holding(robot_id: String) -> bool:
	return robots.has(robot_id) and robots[robot_id]["state"] == "released" \
			and not is_interlock_overridden(robot_id) and not robot_out_of_tolerance(robot_id).is_empty()


func is_interlock_overridden(robot_id: String) -> bool:
	return robots.get(robot_id, {}).get("override", false)


## The names of the sensors out of tolerance, without the robot's: "grip torque".
func robot_bad_sensor_names(robot_id: String) -> String:
	var names: PackedStringArray = []
	for id: String in robot_out_of_tolerance(robot_id):
		names.append(get_sensor(id).short_name.trim_prefix(robot_id + " "))
	return " and ".join(names)


## Says when a robot starts to hold. With every sensor back in tolerance the
## interlock arms itself again.
func _update_interlock(robot_id: String) -> void:
	var robot: Dictionary = robots[robot_id]
	var was_stopped: bool = robot.get("holding", false) or robot.get("override", false)
	if robot_out_of_tolerance(robot_id).is_empty():
		if was_stopped:
			robot["holding"] = false
			robot["override"] = false
			post_phone("ROBOT: %s: all sensors in %stolerance. Interlock armed." % [robot["name"],
				"use in " if robot_sensor_ids(robot_id).any(is_tagged) else ""])
			robots_changed.emit()
	elif not was_stopped:
		robot["holding"] = true
		post_phone("ROBOT: %s: %s out of tolerance. Holding." % [robot["name"], robot_bad_sensor_names(robot_id)])
		robots_changed.emit()


## Lets a holding robot work with bad sensors, or arms its interlock again. Its
## log keeps the override, and who did it last, until an audit clears it.
## Returns "" or why not.
func set_interlock_override(robot_id: String, on: bool, player_id: String = "") -> String:
	var problem: String = _robot_program_problem(robot_id)
	if problem != "":
		return problem
	var robot: Dictionary = robots[robot_id]
	if on and not is_robot_holding(robot_id):
		return "%s is not holding." % robot["name"]
	if not on and not is_interlock_overridden(robot_id):
		return "%s's interlock is armed." % robot["name"]
	robot["override"] = on
	robot["holding"] = not on and not robot_out_of_tolerance(robot_id).is_empty()
	var override_day_changed: bool = false
	if on:
		robot["override_logged"] = true
		robot["override_by"] = local_player_id if player_id == "" else player_id
		var today: int = GameClock.get_day_index()
		if last_interlock_override_day != today:
			last_interlock_override_day = today
			override_day_changed = true
	post_phone("ROBOT: %s: interlock %s." % [robot["name"], "OVERRIDDEN" if on else "armed"])
	robots_changed.emit()
	if override_day_changed:
		oirm_changed.emit()
	return ""


## Vance's finding for each robot whose interlock was overridden since the last
## audit. Reading the log clears it, unless the override is still on.
func _interlock_findings() -> Array[Dictionary]:
	var findings: Array[Dictionary] = []
	for id: Variant in robots:
		var robot: Dictionary = robots[id]
		if robot.get("override_logged", false):
			findings.append({ "robot_id": str(id), "fine": AuditEngine.interlock_fine() })
			robot["override_logged"] = is_interlock_overridden(str(id))
			if not robot["override_logged"]:
				robot.erase("override_by")
	return findings


# --- Relay lock (section 1.4 #4, section 1.7) ---------------------------------

## A rover reports its line of sight to the relay here.
func set_rover_uplink(rover_id: String, has_los: bool) -> void:
	if FarmCommands.guest:
		return  # the host's rover says
	if rover_id == TUNNEL_ROVER:
		return  # it sees a beacon, not the relay
	if rover_uplinks.has(rover_id) and (rover_uplinks[rover_id] == true) == has_los:
		return
	rover_uplinks[rover_id] = has_los
	_hold_relay_lock()


## True while the orbital relay passes OIRM time: some rover sees it, or no
## rover has reported yet [ASSUMPTION].
func relay_has_los() -> bool:
	return rover_uplinks.is_empty() or true in rover_uplinks.values()


func is_relay_disciplined(standard_id: String) -> bool:
	var sensor: DriftingSensor = get_sensor(standard_id)
	return sensor != null and sensor.relay_disciplined


## True for an owned relay-disciplined standard that is locked right now. It
## does not drift; without the lock it is in holdover and drifts by aging.
func is_relay_locked(standard_id: String) -> bool:
	return is_relay_disciplined(standard_id) and owned_standards.has(standard_id) and relay_has_los()


## A locked standard is held to OIRM time and its certificate stays in date. In
## holdover nothing renews the certificate, so it lapses after the interval.
func _hold_relay_lock() -> void:
	if not relay_has_los():
		return
	var today: int = GameClock.get_day_index()
	for id: String in standard_ids():
		var sensor: DriftingSensor = sensors[id]
		if not sensor.relay_disciplined or not certificates.has(id):
			continue
		var lapsed: bool = sensor.is_overdue(today)
		sensor.error = 0.0
		sensor.cal_due_day = today + sensor.cal_interval_days
		if certificates[id]["due_day"] != sensor.cal_due_day:
			# A copy: the certificate log keeps the one that was issued.
			certificates[id] = certificates[id].duplicate()
			certificates[id]["due_day"] = sensor.cal_due_day
		if lapsed:
			post_phone("OIRM: %s locked to the relay again. Its certificate is valid." % instrument_name(id, true))
			_lift_tag(id, "Locked to OIRM time")  # [PLACEHOLDER] Its certificate is good again, as after OIRM.
			oirm_changed.emit()


func _note_holdover_lapses(day: int) -> void:
	for id: String in standard_ids():
		var sensor: DriftingSensor = sensors[id]
		if sensor.relay_disciplined and day == sensor.cal_due_day + 1:
			post_phone("OIRM: %s out of lock too long. Its certificate has lapsed until it locks to the relay again." % instrument_name(id, true))
			oirm_changed.emit()


# --- Phone, dispatches, audits ------------------------------------------------

## What people said (Letters), a list beside the log. Host-run, saved (SAVED_LATER: an old save is given
## what its phone_log still holds).
var letters: Array[Dictionary] = []
signal letters_changed


## `owner_id` is the player whose personal quest the line is about, "" for everybody's.
func post_phone(text_in: String, owner_id: String = "") -> void:
	var text: String = TransferCase.signed_off(self, PlayerText.clean(text_in))
	Letters.keep(self, text, owner_id)
	phone_log.append(text)
	phone_count += 1
	while phone_log.size() > PHONE_LOG_MAX:
		phone_log.remove_at(0)
	phone_deliver(text, phone_count)


## Emit a retained line with its serial, including when FarmSync delivers a batch.
func phone_deliver(text: String, serial: int) -> void:
	var previous: int = _phone_delivery_serial
	_phone_delivery_serial = serial
	phone_message.emit(text)
	_phone_delivery_serial = previous


## Quest offers, quest progress and job-board lines. A scene reload must not
## paint them again: they are already in the log, and a second copy pushes the rest out.
static func is_quest_or_job_notice(line: String) -> bool:
	if line.contains("New quest,") or line.contains("Today's ask:"):
		return true
	return line.begins_with("Trust ") or line.begins_with("Sold ") or line.begins_with("LIN: Bought ") \
		or line.begins_with("QUEST ") or line.begins_with("JOB BOARD:") or line.begins_with("WITHDRAWN:") or line.begins_with("JOB-") \
		or line.begins_with("OIRM counts \"") or line.begins_with("XP CERTIFICATE:") \
		or MaybeCase.is_invitation(line) or ClaimCase.is_invitation(line) or line.begins_with(TRACTOR_CONTROLS_START) \
		or line in [TRACTOR_JOB_LINE, TRACTOR_FITTED_LINE, TRACTOR_OLD_CONTROLS_LINE]


## A HUD acknowledges the particular retained line delivered to it.
func phone_mark_shown(serial: int = 0) -> void:
	if serial == 0:
		serial = _phone_delivery_serial
	if serial <= _phone_shown:
		return
	_phone_shown_ahead[serial] = true
	# Lines evicted from the retained log cannot be replayed.
	_phone_shown = maxi(_phone_shown, phone_count - phone_log.size())
	while _phone_shown_ahead.has(_phone_shown + 1):
		_phone_shown += 1
		_phone_shown_ahead.erase(_phone_shown)
	for old: int in _phone_shown_ahead.keys():
		if old <= _phone_shown:
			_phone_shown_ahead.erase(old)


## Replay every unheard line in serial order during this HUD session.
## Fill spare room up to count with recent ordinary lines, within a bounded lookback.
func phone_replay_lines(count: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if count <= 0:
		return out
	var dialogue: Dictionary = QuestEngine.dialogue_notices()
	var first_serial: int = phone_count - phone_log.size() + 1
	var first_unheard: int = phone_log.size()
	for index: int in phone_log.size():
		var serial: int = first_serial + index
		if serial <= _phone_shown or _phone_shown_ahead.has(serial):
			continue
		first_unheard = mini(first_unheard, index)
		out.append(phone_log[index])
		phone_mark_shown(serial)
	if out.size() >= count:
		return out
	var oldest_heard: int = maxi(phone_log.size() - count * 2, 0)
	for index: int in range(first_unheard - 1, oldest_heard - 1, -1):
		var line: String = phone_log[index]
		if not is_quest_or_job_notice(line) and not dialogue.has(line):
			out.insert(0, line)
			if out.size() >= count:
				break
	return out


func add_credits(amount: int) -> void:
	credits += amount
	credits_changed.emit(credits)


## Grows the pocket that replaces each dug one whose day has come: the host's
## clock only, and a guest is told. Oldest first; a draw that finds no room waits.
func _grow_pockets(day: int) -> void:
	if FarmCommands.guest or pocket_pending.is_empty() or new_pockets.size() >= OrePocket.MAX_NEW:
		return
	var due: Array[Vector2i] = []
	for cell: Vector2i in pocket_pending:
		if pocket_pending[cell] <= day:
			due.append(cell)
	due.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return [pocket_pending[a], a.x, a.y] < [pocket_pending[b], b.x, b.y])
	var changed: bool = false
	for cell: Vector2i in due:
		if new_pockets.size() >= OrePocket.MAX_NEW:
			break  # the farm's cap: the rest stay pending
		var grown: Vector2i = OrePocket.replacement(world_seed, cell, dug, found_pockets, new_pockets, stone_pieces)
		if grown != OrePocket.NONE:
			new_pockets.append(grown)
			pocket_pending.erase(cell)
			changed = true
	if changed:
		pockets_changed.emit()


## Books the lab sitter for `days` days in a row (1 to LabSitter.max_days()),
## starting `for_day`, which must be the next day as the screen showed it (so a
## booking that crosses the 06:00 rollover is refused, not moved a day). Returns
## "" when booked, else why not. She is booked from the console in the dome and
## costs LabSitter.fee() CR a day from the shared wallet, all taken now, or one
## lab_sitter reward for one free day. Already booked, even for one day: cancel first.
func book_lab_sitter(for_day: int, days: int = 1, player_id: String = "") -> String:
	if place_of(_player(player_id)) != ZonePresence.DOME:
		return LabSitter.text("console_in_dome")
	var day: int = LabSitter.booked_day(GameClock.get_day_index())
	if for_day != day:
		return LabSitter.text("new_day")
	if days < 1 or days > LabSitter.max_days():
		return LabSitter.text("bad_days") % SP811.integer(LabSitter.max_days())
	if LabSitter.is_booked(lab_sitter):
		return LabSitter.text("already")
	var fee: int = LabSitter.fee()
	# The reward is one free day: it never stretches over a longer booking.
	var free: bool = fee > 0 and days == 1 and one_use_count(ONE_USE_SITTER) > 0
	var total: int = LabSitter.total_fee(days)
	if not free and credits < total:
		return LabSitter.text("short") % [SP811.integer(total), SP811.integer(credits)]
	# Booked before the money moves, so a screen that hears the charge sees her.
	lab_sitter = LabSitter.new_booking(day, days, 0 if free else fee)
	if free:
		_spend_one_use(ONE_USE_SITTER)
		post_phone(QuestEngine.one_use_used_line(ONE_USE_SITTER))
	else:
		add_credits(-total)
	lab_sitter_changed.emit()
	post_phone(LabSitter.text("booked_text") % [LabSitter.sitter_name(), LabSitter.days_text(lab_sitter),
		LabSitter.text("free_text") if free else LabSitter.text("total_text") % SP811.integer(total),
		LabSitter.days_text(lab_sitter)])
	return ""


## Cancels the sitter's days that have not started (a day starts at its 06:00),
## from the console in the dome. `for_day` is today as the screen showed it, so a
## cancel that crosses 06:00 is refused. Each cancelled day's fee goes back to the shared
## wallet in full [PLACEHOLDER]; a day already worked is never refunded and a free
## reward day is never refunded as credits. Returns "" when done, else why not.
func cancel_lab_sitter(for_day: int, player_id: String = "") -> String:
	if place_of(_player(player_id)) != ZonePresence.DOME:
		return LabSitter.text("console_in_dome")
	if not LabSitter.is_booked(lab_sitter):
		return LabSitter.text("cancel_nothing")
	var today: int = GameClock.get_day_index()
	if for_day != today:
		return LabSitter.text("new_day")
	var cancelled: int = LabSitter.future_days(lab_sitter, today)
	if cancelled <= 0:
		return LabSitter.text("cancel_started")
	var refund: int = LabSitter.paid_each(lab_sitter) * cancelled
	var gone: Dictionary = LabSitter.new_booking(LabSitter.last_day(lab_sitter) - cancelled + 1, cancelled)
	lab_sitter = LabSitter.after_cancel(lab_sitter, today)
	if refund > 0:
		add_credits(refund)
	lab_sitter_changed.emit()
	post_phone(LabSitter.text("cancel_text") % [LabSitter.days_text(gone),
		LabSitter.text("refund_text") % SP811.integer(refund) if refund > 0 else LabSitter.text("no_refund_text")])
	return ""


## The farm passes Vance's shuttle exam: the license is the farm's, kept for good.
## Said once; a second grant changes nothing.
func grant_shuttle_license() -> void:
	if shuttle_licensed:
		return
	shuttle_licensed = true
	shuttle_license_changed.emit()
	post_phone(Shuttle.text("granted_text") % SP811.integer(Shuttle.fare()))
	post_phone(OwnMoon.line("heard"))


## Who would fly if `player_id` booked now: the booker, then every other player here
## who is on the farm, not on a trip, and at the terminal: on foot within reach of it
## (with the host's slack), or the farm rover's driver with the rover there. A player with
## no pose yet, or a rider who is not driving, is left out. The host books with it; the
## terminal's panel shows it (a guest's copy has the synced places, trips, poses and
## driver). Booker first, the rest in session order.
func shuttle_party(player_id: String = "") -> Array[String]:
	var id: String = _player(player_id)
	var party: Array[String] = [id]
	for other: String in players_present():
		if other == id or shuttle_trips.has(other) or place_of(other) != ZonePresence.FARM:
			continue
		if _at_terminal_for_party(other):
			party.append(other)
	return party


func _at_terminal_for_party(player_id: String) -> bool:
	var w: Node = _walkers()
	if w.is_in_zone(player_id):
		return false
	if w.is_out_on_farm(player_id):
		return Shuttle.terminal_near(w.spot(w.out[player_id]), Shuttle.HOST_SLACK_M)
	if w.is_riding(player_id):
		var ride_id: String = w.riding_rover(player_id)
		if not rover_is_away(ride_id):
			return Shuttle.terminal_near(_rover_pose_now(ride_id), Shuttle.HOST_SLACK_M)
		return false
	var rovers: Node = rovers_node if rovers_node != null else CoopRovers
	var rover_id: String = rover_for(player_id)
	if rovers.driver(rover_id) == player_id and not rover_is_away(rover_id):
		return Shuttle.terminal_near(_rover_pose_now(rover_id), Shuttle.HOST_SLACK_M)
	return false


## Books a day trip to `moon` for `people` from the pad's terminal. Runs on the
## host's clock. Before anything else it checks the sender stands at the terminal
## (on foot there, or in the rover there) and that `people` are all here to go
## (players_present()); then that `party_ids` (player ids, the sender first: what the
## terminal showed) is exactly the party the host works out (shuttle_party: the sender
## and everyone else on the farm at the terminal and not on a trip), so nobody is flown
## who did not expect to be, and a swap is caught as well as a count; then Shuttle.trip_problem's
## reasons, with the wallet checked against the whole party's fare. A refusal takes no
## fare. Phobos and Deimos have a hub (a moon with none is refused). Booked means the
## fare for each person paid from the shared wallet, and for every passenger: a trip
## recorded (shuttle_trips, one end time), a count of reaching the moon (the Manager
## has none), their place the moon's, and no longer on foot on the farm or driving its
## rover. The farm rover stays where it is: a passenger who was in it is out of it (the
## lease is let go), and walks home to the pad on the way back. Each screen goes to the
## hub (the sender's when the answer comes, ShuttleUI; the others' on the synced trip,
## SceneSwitcher.reconcile_trip). One phone line names the party and the fare. Each
## passenger comes home alone (shuttle_home) or when the trip ends. A player in bed who
## books is woken by the act (FarmCommands). With friends in, the day cannot end until
## the travellers are home: the trip ends by its clock or the 02:00 recall at the
## latest, so the wait is bounded. Returns "" when booked, else why not.
func book_shuttle(moon: String, party_ids: Array, player_id: String = "") -> String:
	var id: String = _player(player_id)
	var problem: String = _booking_problem(id, party_ids)
	if problem != "":
		return problem
	var party: Array[String] = shuttle_party(id)
	var hub_ready: bool = Shuttle.is_moon(moon) and ZoneData.is_playable(StringName(moon))
	if moon == Shuttle.HULLABALOO and not has_reached(Shuttle.PHOBOS):
		return Hullabaloo.line("phobos_first")
	var total: int = Shuttle.fare() * party.size()
	# The leaflet's voucher pays for everyone. Two who press at once stand in one party, so the
	# second press finds them gone from the farm: nobody pays for a trip they thought was free.
	var free: bool = moon == Shuttle.HULLABALOO and hullabaloo_voucher == Hullabaloo.HELD
	var purse: int = maxi(credits, total) if free else credits
	var reason: String = Shuttle.trip_problem(moon, lab_level(), shuttle_licensed, purse, party.size(), GameClock.elapsed_days, hub_ready)
	if reason != "":
		return reason
	if free:
		total = 0
		hullabaloo_voucher = Hullabaloo.USED
		hullabaloo_voucher_changed.emit()
	add_credits(-total)
	var ends_at: float = Shuttle.trip_end(GameClock.elapsed_days)
	_fly_party(party, moon, ends_at, false)
	for flyer: String in party:
		_award_xp("shuttle_trip", flyer)
	post_phone(Shuttle.text("booked_text") % [Shuttle.moon_name(moon), Shuttle.clock_text(GameClock.elapsed_days),
		SP811.integer(party.size()), SP811.integer(total), Shuttle.clock_text(ends_at)])
	return ""


## True once anybody on this farm has been to `zone`.
func has_reached(zone: String) -> bool:
	return action_counts.keys().any(func(player: String) -> bool: return action_count(REACHED_PREFIX + zone, player) > 0)


## Host, each morning: the leaflet from Hullabaloo, with its voucher. A farm that qualified long
## before there was a leaflet gets it the next morning like anybody else.
func _deliver_leaflet() -> void:
	if FarmCommands.guest:
		return  # no morning runs on a guest (GameClock.advance); the host's word brings the voucher
	if not Hullabaloo.leaflet_due(hullabaloo_voucher, shuttle_licensed, has_reached(Shuttle.PHOBOS)):
		return
	hullabaloo_voucher = Hullabaloo.HELD
	hullabaloo_voucher_changed.emit()
	post_phone(Hullabaloo.line("leaflet"))
	HullabalooCase.notice(self)


## Host: "" or why the sender `id` and the `party_ids` they named can't book at the terminal
## (the checks the day trip and the expedition share, in their order): the sender at the
## terminal, a list of ids, a party of the right size, everyone here, and the list is the
## party shuttle_party works out.
func _booking_problem(id: String, party_ids: Array) -> String:
	var at: Variant = standing_at(id)
	if place_of(id) != ZonePresence.FARM or not Shuttle.terminal_near(at, Shuttle.HOST_SLACK_M):
		return Shuttle.text("far_text")
	for named: Variant in party_ids:
		if typeof(named) != TYPE_STRING:
			return Shuttle.text("party_changed_text")
	if party_ids.size() < 1 or party_ids.size() > Shuttle.party_most():
		return Shuttle.text("bad_party_text") % SP811.integer(Shuttle.party_most())
	if party_ids.size() > players_present().size():
		return Shuttle.text("crowd_text") % SP811.integer(players_present().size())
	var party: Array[String] = shuttle_party(id)
	if party_ids.size() != party.size() or party_ids[0] != id:
		return Shuttle.text("party_changed_text")
	for flyer: String in party:
		if not flyer in party_ids:
			return Shuttle.text("party_changed_text")
	return ""


## Host: writes a trip for each of `party` (one end time, `expedition` set for an
## expedition), counts the reach (the Manager has none), makes the moon their place and
## takes them off the farm's ground: out of the rover (it stays parked where it is), not
## among the walkers, out of bed.
func _fly_party(party: Array[String], moon: String, ends_at: float, expedition: bool) -> void:
	var rovers: Node = rovers_node if rovers_node != null else CoopRovers
	var w: Node = _walkers()
	for flyer: String in party:
		var trip: Dictionary = { "moon": moon, "ends_at": ends_at }
		if expedition:
			trip["expedition"] = true
		# This trip also puts the companion away until the passenger comes home.
		shuttle_trips[flyer] = trip
		if flyer != MANAGER_ID:
			var counts: Dictionary = action_counts.get_or_add(flyer, {}) as Dictionary
			var reached: Dictionary = counts.get_or_add(REACHED_PREFIX + moon, { "count": 0, "xp": 0 })
			reached["count"] = int(reached["count"]) + 1
			if expedition:
				var booked: Dictionary = counts.get_or_add(EXPEDITION_BOOKED, { "count": 0, "xp": 0 })
				booked["count"] = int(booked["count"]) + 1
		_in_transit.erase(flyer)
		_set_place(flyer, moon, 0)
		_trip_players.erase(flyer)
		w.out.erase(flyer)
		w.leave_riding(flyer)
		rovers.release(flyer)
		get_up(flyer)
		_campers.erase(flyer)
	# Any passenger who stayed behind on a flyer's rover is put on foot beside it.
	for flyer: String in party:
		w.drop_passengers(rover_for(flyer))
	shuttle_trips_changed.emit()
	if moon == Shuttle.HULLABALOO:
		HullabalooCase.notice(self)


## Whether `player_id` has taken the expedition quest (it is in their own list, done or not:
## a repeat trip stays open once the job is done) [PLACEHOLDER].
func expedition_quest_taken(player_id: String) -> bool:
	var own: Variant = player_quest_state.get(player_id, {})
	return own is Dictionary and (own as Dictionary).has(EXPEDITION_QUEST)


## What an expedition would cost the party at the terminal now ({ fare, needed, buy,
## supplies, total }, Shuttle.expedition_cost): the host books with it, and the terminal's
## panel shows it (a guest's copy has the synced camp supplies).
func expedition_cost(people: int) -> Dictionary:
	return Shuttle.expedition_cost(people, camp_supplies)


## Books an expedition to `moon` (Deimos) for the party at the pad's terminal. Runs on
## the host's clock. It has the day trip's party rules (_booking_problem), then
## Shuttle.expedition_problem's reasons in their order (no permit, quest not taken, the
## window shutting before the return, the wallet short). `shown_total` is the total the
## terminal showed: if the host works out another (the party, the supplies held or
## the price moved) nothing is booked, so the price is never a surprise. Booked means
## the fare for each person plus the supplies short of a night each (bought now, and
## added to the shared camp supplies) paid once from the shared wallet, and a trip for
## each passenger that ends at 06:00 after the last night (Shuttle.expedition_end), not
## at the day's end. A refusal charges nothing. Returns "" when booked, else why not.
func book_expedition(moon: String, party_ids: Array, shown_total: int, player_id: String = "") -> String:
	var id: String = _player(player_id)
	var problem: String = _booking_problem(id, party_ids)
	if problem != "":
		return problem
	var party: Array[String] = shuttle_party(id)
	var hub_ready: bool = Shuttle.is_moon(moon) and ZoneData.is_playable(StringName(moon))
	var permit: String = "expedition_permit"
	# The camp is open whenever the quest is held, a brought, finished one too (the update
	# that opens it has not necessarily run since it was taken): never a booking to a shut camp.
	if expedition_quest_taken(id):
		open_camp(moon)
	var reason: String = Shuttle.expedition_problem(moon, lab_level(), shuttle_licensed, credits, party.size(), GameClock.elapsed_days,
		hub_ready, lab_gate_level(permit), lab_gate_open(permit), expedition_quest_taken(id), camp_supplies)
	if reason != "":
		return reason
	var cost: Dictionary = expedition_cost(party.size())
	if shown_total != int(cost["total"]):
		return Shuttle.text("expedition_changed_text") % SP811.integer(int(cost["total"]))
	add_credits(-int(cost["total"]))
	camp_supplies += int(cost["buy"])
	var ends_at: float = Shuttle.expedition_end(GameClock.elapsed_days)
	_fly_party(party, moon, ends_at, true)
	camps_changed.emit()
	post_phone(Shuttle.text("expedition_booked_text") % [Shuttle.moon_name(moon), Shuttle.clock_text(GameClock.elapsed_days),
		SP811.integer(party.size()), SP811.integer(Shuttle.expedition_nights()), SP811.integer(int(cost["total"])),
		SP811.integer(floori(ends_at) + 1), Shuttle.clock_text(ends_at)])
	# The quest's next step opens now, so a night's count is never behind it.
	update_quests([], false)
	return ""


## Whether the hub for a long haul to `place` can be landed at: the zone has a hub scene.
func _haul_hub_ready(place: String) -> bool:
	return Shuttle.is_long_haul(place) and ZoneData.is_playable(StringName(place))


## Host: books a long haul to `place` (the belt or the outer moons) for the party at the pad's
## terminal. The day trip's party rules (_booking_problem), then Shuttle.haul_problem's reasons
## in their order (the window, the permit, the wallet, and no hub: refused while the zone has
## none). There is no quest: the booking opens the place's camp (open_camp). `shown_total` is the total the terminal showed;
## if the host works out another nothing is booked. Booked means the fare for each person plus
## the supplies short of a night each (bought now, added to the shared camp supplies) paid once,
## and an expedition row for each passenger that ends at 06:00 after the last night
## (Shuttle.haul_end). A refusal charges nothing. Returns "" when booked, else why not.
func book_long_haul(place: String, party_ids: Array, shown_total: int, player_id: String = "") -> String:
	var id: String = _player(player_id)
	if shuttle_trips.has(id):
		return Shuttle.text("haul_already_text")
	var problem: String = _booking_problem(id, party_ids)
	if problem != "":
		return problem
	var party: Array[String] = shuttle_party(id)
	for flyer: String in party:
		if shuttle_trips.has(flyer):
			return Shuttle.text("haul_already_text")
	var permit: String = "expedition_permit"
	var reason: String = Shuttle.haul_problem(place, lab_level(), shuttle_licensed, credits, party.size(), GameClock.elapsed_days,
		_haul_hub_ready(place), lab_gate_level(permit), lab_gate_open(permit), camp_supplies)
	if reason != "":
		return reason
	var cost: Dictionary = Shuttle.haul_cost(place, party.size(), camp_supplies)
	if shown_total != int(cost["total"]):
		return Shuttle.text("expedition_changed_text") % SP811.integer(int(cost["total"]))
	add_credits(-int(cost["total"]))
	camp_supplies += int(cost["buy"])
	var ends_at: float = Shuttle.haul_end(place, GameClock.elapsed_days)
	# The booking is the key (no quest opens a haul's camp), and the camp is open before the flight.
	var was_open: bool = camps_open.has(place)
	open_camp(place)
	_fly_party(party, place, ends_at, true)
	if was_open:
		camps_changed.emit()  # open_camp stayed quiet, but camp_supplies changed
	post_phone(Shuttle.text("haul_booked_text") % [Shuttle.haul_name(place), Shuttle.clock_text(GameClock.elapsed_days),
		SP811.integer(party.size()), SP811.integer(Shuttle.haul_nights(place)), SP811.integer(int(cost["total"])),
		SP811.integer(floori(ends_at) + 1), Shuttle.clock_text(ends_at)])
	return ""


## Host: the player at a long haul's camp calls the recovery flight home early. It costs
## Shuttle.recovery_cost (twice the fare), a short wallet waived to what it holds (never
## below 0), and lands them at 06:00 next morning (Shuttle.recovery_landing): the row's end
## moves up to it, and _end_due_trips brings them home then, so they stay at the camp until
## it comes. Needs an open long-haul row; a flight already due (a second call, or the return
## morning is the next one) is refused. Returns "" or why not.
func call_recovery_flight(player_id: String = "") -> String:
	var id: String = _player(player_id)
	var row: Variant = shuttle_trips.get(id)
	if not row is Dictionary or not Shuttle.is_long_haul(str((row as Dictionary).get("moon", ""))):
		return Shuttle.text("recovery_none_text")
	var place: String = str(row["moon"])
	var landing: float = Shuttle.recovery_landing(GameClock.elapsed_days, float(row["ends_at"]))
	if float(row["ends_at"]) <= landing + Shuttle.EPSILON_H / 24.0:
		return Shuttle.text("recovery_again_text") % [Shuttle.clock_text(float(row["ends_at"])), SP811.integer(floori(float(row["ends_at"])) + 1)]
	var cost: Dictionary = Shuttle.recovery_cost(place, 1, credits)
	if int(cost["charged"]) > 0:
		add_credits(-int(cost["charged"]))
	row["ends_at"] = landing
	shuttle_trips_changed.emit()
	var line: String = Shuttle.text("recovery_booked_text") % [Shuttle.haul_name(place), SP811.integer(int(cost["charged"])), SP811.integer(floori(landing) + 1), Shuttle.clock_text(landing)]
	if int(cost["waived"]) > 0:
		line += " " + Shuttle.text("recovery_waived_text") % [SP811.integer(int(cost["charged"])), SP811.integer(int(cost["waived"]))]
	post_phone(line)
	return ""


## Whether a long haul's row of `player_id` is kept while they are away from the session: it is a
## long haul and its end has not come.
func _haul_row_stays(player_id: String) -> bool:
	var row: Variant = shuttle_trips.get(player_id)
	return row is Dictionary and Shuttle.is_long_haul(str((row as Dictionary).get("moon", ""))) \
			and GameClock.elapsed_days < float((row as Dictionary).get("ends_at", 0.0)) - Shuttle.EPSILON_H / 24.0


## Host: a guest joins who has a long haul still open: they are back in the hub camp, never at
## home (no free way home by dropping and coming back). One whose haul has ended is simply home.
func _restore_trip_on_return(player_id: String) -> void:
	if FarmCommands.guest or not shuttle_trips.has(player_id):
		return
	if not _haul_row_stays(player_id):
		shuttle_trips.erase(player_id)
		badge_dose.erase(player_id)
		shuttle_trips_changed.emit()
		return
	_put_at_hub(player_id)


## True when every player here has a trip (the farm is empty of anyone to be audited).
func _everyone_away() -> bool:
	var here: Array[String] = players_present()
	for id: String in here:
		if not shuttle_trips.has(id):
			return false
	return not here.is_empty()


## The morning's audit, with the hold (belt_and_outer_moons.md section 8). A due audit waits when
## every player is away: audit_held_day is that morning (positive). The held audit then runs
## the morning AFTER the first morning someone is home (the traveller lands at 06:00, so the
## landing morning only arms it: audit_held_day becomes minus that day). An armed audit is
## committed: it runs the next morning whoever is home, so trips cannot be chained to defer it.
## While one is held or armed it stands for any audit that falls due, so each audit is held once
## and the lab is never audited with nobody in it [PLACEHOLDER].
func _audit_morning(day: int, cadence: int) -> void:
	if ZoneSign.is_up(self):
		return
	if audit_held_day < 0:
		if day > -audit_held_day:
			audit_held_day = 0
			oirm_changed.emit()
			_run_audit(day)
		return
	if audit_held_day > 0:
		if day > audit_held_day and not _everyone_away():
			audit_held_day = -day
			oirm_changed.emit()
		return
	if cadence > 0 and day % cadence == 0:
		if _everyone_away():
			audit_held_day = day
			oirm_changed.emit()
			post_phone(Shuttle.text("audit_held_text") % SP811.integer(day))
		else:
			_run_audit(day)


## Host: the player takes the return shuttle from the moon's hub console, at any time
## (the way home ignores the windows, and costs nothing) [PLACEHOLDER]. `player_id` is
## filled in from the connection. Returns "" or why not. See _return_traveller.
func shuttle_home(player_id: String = "") -> String:
	var id: String = _player(player_id)
	if not shuttle_trips.has(id) or not (Shuttle.is_moon(place_of(id)) or place_of(id) == Shuttle.OWN):
		return Shuttle.text("not_away_text")
	var left_early: bool = Shuttle.is_expedition(shuttle_trips[id])
	_return_traveller(id, Shuttle.text("expedition_abandoned_text" if left_early else "home_text"))
	return ""


## Host: ends every trip whose time is up, or that is still under way at the recall
## hour (a straggler: trip_problem keeps a booking from running past it, so only a
## clock jump or a forced trip gets here). The farm's night never charges or rescues
## a moon's traveller: the way home is the shuttle's, free (_return_traveller).
func _end_due_trips() -> void:
	if FarmCommands.guest or shuttle_trips.is_empty():
		return
	var closed: bool = TunnelRecall.closed(GameClock.elapsed_days)
	for id: String in shuttle_trips.keys():
		if Shuttle.is_expedition(shuttle_trips[id]):
			# An expedition is not sent home at the day's end or the recall hour: it
			# runs to its planned morning, and ends there free (zones step 18).
			if GameClock.elapsed_days >= float(shuttle_trips[id]["ends_at"]) - Shuttle.EPSILON_H / 24.0:
				_return_traveller(id, Shuttle.text("expedition_over_text"), not Shuttle.is_long_haul(str(shuttle_trips[id]["moon"])))
		elif closed or GameClock.elapsed_days >= float(shuttle_trips[id]["ends_at"]):
			_return_traveller(id, _trip_over_line(str(shuttle_trips[id]["moon"])))


## Host: a traveller comes home. Their trip is over (nothing is charged), their place is
## the farm and they stand on foot beside the pad's terminal, a phone line says so, and
## their screen goes back to the farm (the hub sees its trip end: PhobosHub, which DeimosHub extends). A
## guest is told by the farm they have.
func _return_traveller(player_id: String, line: String, completed: bool = false) -> void:
	var moon: String = str(shuttle_trips.get(player_id, {}).get("moon", ""))
	# An expedition run to its planned end counts for the quest (the Manager has none);
	# coming home early, or by the 02:00 flight, does not.
	if completed and player_id != MANAGER_ID and Shuttle.is_expedition(shuttle_trips.get(player_id, {})):
		var done: Dictionary = (action_counts.get_or_add(player_id, {}) as Dictionary).get_or_add(EXPEDITION_DONE, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
	shuttle_trips.erase(player_id)
	badge_dose.erase(player_id)  # an unlogged reading does not outlast the trip
	if Shuttle.is_long_haul(moon) and not player_id in players_present():
		# A guest whose long haul ran out while they were away: the row is over, and nobody is
		# stood or told (they are put on the farm when they next join).
		_reset_moon_dose(player_id)  # a dropped guest's folded dose does not wait at the farm for them
		shuttle_trips_changed.emit()
		return
	get_up(player_id)  # up from the camp's bed, if they slept there
	_campers.erase(player_id)
	_phobos_wiped.erase(player_id)
	_on_phobos_deck.erase(player_id)
	_deimos_wiped.erase(player_id)
	_on_deimos_deck.erase(player_id)
	_in_transit.erase(player_id)
	_set_place(player_id, ZonePresence.FARM, 0)
	_reset_moon_dose(player_id)  # home: the trip's dose is behind them (the fold above counted the last stretch)
	_stand_at_pad(player_id)
	if audit_held_day > 0:
		# Someone is home: the held audit is committed to the next morning roll, however soon
		# everyone leaves again (a 06:00 landing arms it that same morning, so it runs the one after).
		audit_held_day = -GameClock.get_day_index()
		oirm_changed.emit()
	shuttle_trips_changed.emit()
	var named: String = _place_word(moon)
	post_phone(line % named if "%s" in line else line)


## What a line calls the place a trip went to: the farm's own moon goes by the name it was given.
func _place_word(moon: String) -> String:
	if moon == Shuttle.OWN:
		return str(own_moon.get("name", ZoneData.zone(&"own_moon").get("name", "")))
	return Shuttle.haul_name(moon) if Shuttle.is_long_haul(moon) else (Shuttle.moon_name(moon) if moon != "" else "the moon")


func _trip_over_line(moon: String) -> String:
	return OwnMoon.line("trip_over") if moon == Shuttle.OWN else Shuttle.text("trip_over_text")


## Host: puts a returned traveller on foot at the landing pad. With the farm rover away
## (a field trip has it) there is nothing to be on foot beside, so they are put among
## the players there with no walker: a walker with no rover could never get in, and the
## rover coming home would only fold them into it. The spot is the pad's return spot, or
## the nearest dry one if that was dug under or flooded; a player's own building is not
## checked (there is no cheap query for it) [ASSUMPTION]. The silence clock does not
## start here but at their first farm report or pose (CoopWalkers.heard), as their
## screen has the host's next send, a fade and a load to get through first.
func _stand_at_pad(player_id: String) -> void:
	if rover_is_away(rover_for(player_id)):
		CoopWalkers.out.erase(player_id)
		return
	CoopWalkers.stand(player_id, _pad_spot(), Time.get_ticks_msec() + CoopWalkers.ARRIVAL_MS)


func _pad_spot() -> Vector3:
	var base := Vector2(Shuttle.RETURN_AT.x, Shuttle.RETURN_AT.y)
	for ring: int in 7:
		for step: int in (1 if ring == 0 else 8):
			var angle: float = TAU * float(step) / 8.0
			var at: Vector2 = base + Vector2(cos(angle), sin(angle)) * 1.5 * float(ring)
			if maxf(absf(at.x), absf(at.y)) <= Terrain.HALF_M and not Terrain.is_deep(at):
				return Vector3(at.x, Terrain.height(at, dug), at.y)
	return Vector3(base.x, Terrain.height(base, dug), base.y)


## A farm opens (a load, or a guest joining): the host's own trip goes on if it is still
## on (and the farm opens at the hub, SaveGame.restore), one past its end brings them
## home, and nobody else's is kept: a guest who is not here is not on a trip. A
## guest's copy is the host's word (FarmSync), never settled here.
func _settle_trips_on_load() -> void:
	if FarmCommands.guest:
		return
	for id: String in shuttle_trips.keys():
		if id != local_player_id:
			if not _haul_row_stays(id):
				shuttle_trips.erase(id)
				badge_dose.erase(id)  # a day trip's guest is not here; a long haul's waits for them
		elif (not Shuttle.is_expedition(shuttle_trips[id]) and TunnelRecall.closed(GameClock.elapsed_days)) 				or GameClock.elapsed_days >= float(shuttle_trips[id]["ends_at"]) - Shuttle.EPSILON_H / 24.0:
			var moon: String = str(shuttle_trips[id]["moon"])
			var planned: bool = Shuttle.is_expedition(shuttle_trips[id]) and not Shuttle.is_long_haul(moon)
			shuttle_trips.erase(id)
			badge_dose.erase(id)
			# No walker is stood: farm_loaded (below, in farm_from_dict) has CoopWalkers
			# forget everyone, so the host opens at the farm in the rover, as on any load.
			post_phone((Shuttle.text("expedition_over_text") if planned else _trip_over_line(moon)) % _place_word(moon))
		else:
			_put_at_hub(id)


## Host: puts a traveller who is back in the game at their trip's hub, with the dose they had: only
## climbing out or the shelter clears it, so leaving the game is no way out of it.
func _put_at_hub(player_id: String) -> void:
	_dose_carried[player_id] = true
	_set_place(player_id, str(shuttle_trips[player_id]["moon"]), 0)
	_dose_carried[player_id] = true


## Host, after a load has put the host's player at a long haul's hub: down to the claim or cave depth they
## were saved at, with their cold and dose going on. False (they stay at the hub) for anywhere else, or a
## depth that is not one the farm lets them be at.
func go_down_as_saved(depth: int) -> bool:
	var haul: String = place_of(local_player_id)
	var refused: bool = true
	if depth >= 1 and haul == BeltDepth.ZONE:
		refused = depth > BeltDepth.MAX_DEPTH or BeltDepth.deep_gate_problem(depth, lab_level(), is_lift_repaired(haul, BeltHazards.STATION_DEPTH)) != ""
	elif depth >= 1 and haul == MoonDepth.ZONE:
		refused = depth > MoonDepth.MAX_DEPTH or MoonDepth.deep_gate_problem(depth, lab_level(), is_lift_repaired(haul, MoonDepth.LIFT_DEPTH)) != ""
	if refused or FarmCommands.guest or not shuttle_trips.has(local_player_id):
		return false
	player_places[local_player_id] = [haul, depth]  # already there, so the dose since the last hatch counts at this depth
	_set_place(local_player_id, haul, depth)
	return true


## Where a player stands on the farm: their walking pose if they are out, the
## rover they ride if they are a passenger, else their own farm rover's if it
## is here (they are in it), else null.
func standing_at(player_id: String) -> Variant:
	var w: Node = _walkers()
	if w.is_in_zone(player_id):
		return null
	if w.is_out_on_farm(player_id):
		return w.spot(w.out[player_id])
	if w.is_riding(player_id):
		var ride_id: String = w.riding_rover(player_id)
		if rover_is_away(ride_id):
			return null
		return _rover_pose_now(ride_id)
	var rover_id: String = rover_for(player_id)
	if rover_is_away(rover_id):
		return null
	return _rover_pose_now(rover_id)


## 06:00 of her day: she does the morning's work, after the robots' cards.
## Host only: a guest's clock never rolls the day (GameClock.advance), and the
## guard keeps a stray call from feeding on a guest's copy.
func _open_lab_sitter(day: int) -> void:
	if not FarmCommands.guest and LabSitter.works_on(lab_sitter, day):
		_sitter_tend()
		_sitter_feed()
		SpiderCare.sitter_round(self)


## 06:00 after her day: the last of the work (anything that came up during the
## day), then the Dispatch line, and she is done. Run after the robots' cards.
func _close_lab_sitter(day: int) -> void:
	if not LabSitter.is_booked(lab_sitter) or day <= LabSitter.last_day(lab_sitter):
		return
	_sitter_tend()
	post_phone(LabSitter.report_text(lab_sitter))
	lab_sitter = {}
	lab_sitter_changed.emit()


## One round of her work, by the code the players and robots use: she trims
## each growing plot's set point by the lab's soil probe and collects the spools
## that are ready, as the Manager (no skill XP). She never calibrates and
## never touches a sensor's drift or a reading. The lab's shared XP for a spool
## is still given. Feeding is `_sitter_feed`, once, in the morning.
func _sitter_tend() -> void:
	var watered: int = 0
	var spools: int = 0
	for cell: Vector3i in plantings.keys():
		if is_crop_ready(cell):
			continue
		var setpoint: float = plantings[cell]["setpoint"]
		var target: float = float(crop(plantings[cell]["crop_id"]).get("soil_moisture_target", 0.0))
		var steps: int = 0 if is_tagged(SOIL_PROBE_ID) \
				else LabSitter.trim_steps(target, soil_probe_reading(cell), setpoint, SETPOINT_STEP)
		if steps != 0 and adjust_setpoint(cell, steps) != setpoint:
			watered += 1
	if collect_spool(MANAGER_ID):
		spools += 1
	for species_id: Variant in enclosures.keys():
		if collect_enclosure_spool(str(species_id), MANAGER_ID):
			spools += 1
	lab_sitter["watered"] = int(lab_sitter["watered"]) + watered
	lab_sitter["spools"] = int(lab_sitter["spools"]) + spools
	lab_sitter_changed.emit()


## Her morning feed: each animal group not fed today gets one feed from the
## shared bin, by feed_animals (the players' rule and cost). A group already
## fed is left alone. The first empty bin ends the round: the groups after it
## are not tried, and one phone line says who she could not feed [PLACEHOLDER].
## Only in the morning: a second round at the close would feed a day she is not booked.
func _sitter_feed() -> void:
	var fed: PackedStringArray = PackedStringArray()
	var unfed: PackedStringArray = PackedStringArray()
	var ids: Array[String] = animal_group_ids()
	for i: int in ids.size():
		var group_id: String = ids[i]
		if animal_fed_today(group_id):
			continue
		if feed_bin_total() <= 0:
			for rest: String in ids.slice(i):
				if not animal_fed_today(rest):
					unfed.append(str(animal_group(rest).get("name", rest)))
			break
		if feed_animals(group_id, MANAGER_ID) == "":
			fed.append(str(animal_group(group_id).get("name", group_id)))
	if not fed.is_empty():
		post_phone(LabSitter.text("fed_text") % [LabSitter.sitter_name(), ", ".join(fed)])
	if not unfed.is_empty():
		post_phone(LabSitter.text("unfed_text") % [LabSitter.sitter_name(), ", ".join(unfed)])


## Host: wooden structures weather. An empty farm, and a guest, emit nothing.
func _age_structures() -> void:
	if FarmCommands.guest or structures.is_empty():
		return
	var storm: bool = StormLook.storm_today()
	var changed: bool = false
	for origin: Vector2i in structures:
		var rec: Dictionary = structures[origin]
		var kind: String = str(rec.get("kind", ""))
		if not Structures.weathers(kind):
			continue
		var add: int = Structures.WEAR_STORM if storm else Structures.WEAR_DAY
		var wear: int = mini(int(rec.get("wear", 0)) + add, Structures.MAX_WEAR)
		if wear == int(rec.get("wear", 0)):
			continue
		rec["wear"] = wear
		changed = true
	if changed:
		structures_changed.emit()


func _on_day_started(day: int) -> void:
	skip_day = Skipping.today(self)
	skipping_changed.emit()
	_fade_relay_silk()  # first: as the night left the climate, before anyone calibrates today
	_post_storm_dawn(day)
	NpcMoods.dawn(self, day)
	_age_structures()
	_in_transit.clear()
	if not FarmCommands.guest:
		_walkers().drop_passengers()
		HutCase.free_seat(self)  # A shift ends with the day; its steps are kept.
		LiarCase.dawn(self, day)  # slice 456: the morning Ballast owns up
		SomewhereCase.dawn(self, day)  # slice 473: the choice settles, and every third morning a line
		BirthdayQuest.dawn(self, day)
	_deliver_odalys_mug_if_due()
	_warm_cold_campers()
	ElevatorTop.dawn(self)  # before anybody's mark goes: a sleeper in the car has ridden up
	_campers.clear()  # the night at a camp is over: they wake there, and the recall is theirs again
	_cold_kept.clear()  # yesterday's cold never comes back, whatever the grace
	_air_stay.clear()
	var markers_before: int = olympus_markers.size()
	olympus_markers = OlympusDepth.prune_markers(olympus_markers, day)
	if olympus_markers.size() != markers_before:
		olympus_changed.emit()
	if not FarmCommands.guest and not rover_battery.is_empty():
		rover_battery = {}  # the pack charges overnight
		battery_changed.emit()
	if not floaters_today.is_empty() and BeltHazards.prune(floaters_today, day).is_empty():
		floaters_today = {}  # 06:00: what drifted off yesterday is gone
		floaters_changed.emit()
	var judged_today: Dictionary = BeltHazards.prune_judged(_debris_judged, day)
	if judged_today != _debris_judged:
		_debris_judged = judged_today
		debris_judged_changed.emit()
	_phobos_wiped.clear()
	_on_phobos_deck.clear()
	_deimos_wiped.clear()
	_on_deimos_deck.clear()
	# A rover below stands on the new day's floor.
	settle_rover_depth()
	zone_heat_trip = false  # a heat trip is one day's trip
	if not bad_air_until.is_empty():
		bad_air_until.clear()
		mine_changed.emit()
	# Judged before the refill: the level only falls during the day, so empty
	# now means it ran dry and the crops had no water.
	var watered: bool = cistern_liters > 0.0
	cistern_liters = CISTERN_CAPACITY_L
	if not FarmCommands.guest:
		# The clean water plant (slice 390) makes its day's water into its own tank; the free
		# refill above stays as it is.
		RiverPump.wake(self)
		WaterPlant.day_started(self)
	_deliver_farm_fuel()
	_post_morning_dispatch(day)
	if OwnMoon.morning_line(own_moon, day) != "":
		post_phone(OwnMoon.morning_line(own_moon, day))
	_deliver_leaflet()
	if day >= 2:  # [PLACEHOLDER] slice 376
		MaybeCase.invite(self)
	if day >= ClaimCase.INVITE_DAY:  # [PLACEHOLDER] slice 381
		ClaimCase.invite(self)
	# Courier returns land in the morning, before an audit that day.
	_receive_oirm_returns(day)
	_grow_pockets(day)
	_finish_lab_build(day)
	_finish_robot_builds(day)
	_hold_relay_lock()
	_note_holdover_lapses(day)
	_morning = true
	# Odalys's night bench is done before Vance lands; what it says comes after his lines.
	_rescue_notes.append_array(TransferCase.dawn(self, day))
	_rescue_notes.append_array(FormC1.dawn(self, day))
	# Time alone costs no trust, even when equipment or jobs are overdue.
	_expire_jobs(day)
	# The day that ended is tallied and grown first. Then the robots, then the
	# sitter (on her booked day and the one after), so her trims count for the
	# new day and crops that finish at dawn are ready. Dawn's soil check is last.
	_grow_crops(watered, false)
	_step_animals_dawn(day)
	_post_robot_silk()
	_run_robot_cards()
	_close_lab_sitter(day)
	_open_lab_sitter(day)
	_note_dawn_soil()
	if not FarmCommands.guest:
		SpiderCare.dawn(self, day)
		BurrowCase.dawn(self, day)  # slice 507: Taddy's letter
	CertaintyCase.dawn(self, day)
	OnBehalfCase.dawn(self, day)
	ChetErrands.dawn(self, day)
	var cadence: int = int(_schedule("cadence_days", 5.0))
	_audit_morning(day, cadence)
	_run_master_audit(day)
	RecoveryChain.dawn(self, day)  # The strict audit someone asked for, after the regular ones.
	_morning = false
	_note_exposure(true, day)
	ZoneSign.dawn(self)
	# After the audit, so the board matches the band the lab ends the morning in.
	refresh_job_board(day)
	update_quests()
	_announce_larder_harvest(day)
	OrangeSeal.announce(self)
	for note: String in StationGifts.morning_lines(station_gifts, day):
		post_phone(note)
	for note: String in _rescue_notes:
		post_phone(note)
	_rescue_notes.clear()
	# The morning's cancellations go last, as one line, so neither the audit's
	# lines nor the board's are newer and one cancellation can't hide another.
	if not _morning_notes.is_empty():
		post_phone(" ".join(_morning_notes))
		_morning_notes.clear()
	_roll_sentinel()


## One morning dispatch per day, no repeats until the whole deck is used.
func _post_morning_dispatch(day: int) -> void:
	var entry: Dictionary = MorningDispatch.draw(self)
	if entry.is_empty():
		return
	post_phone("DAY %d  [%s] %s" % [day, entry.get("sender", "?"), entry.get("text", "")])


func _run_audit(day: int) -> void:
	var since: Array[Dictionary] = []
	since.assign(cal_log.slice(_cal_index_at_last_audit))
	_cal_index_at_last_audit = cal_log.size()
	# Standards on this pod come back (and are certified) before Vance inspects.
	# _on_day_started already did this in play; keep it for direct calls (tests).
	_receive_oirm_returns(day)
	# Units and standards; a standard away at OIRM is not here to inspect.
	var audited: Dictionary = {}
	var tagged: Array[String] = []  # not in use, so not judged
	for id: String in unit_ids() + standard_ids():
		if is_tagged(id):
			tagged.append(id)
		elif not at_oirm.has(id):
			audited[id] = sensors[id]
	# A recall found on this pod gives the player until the next audit to redo it.
	var fineable_suspects: Dictionary = {}
	for id: Variant in suspect_units:
		if int(suspect_units[id]) < day and not is_commissioning(str(id)) and not is_tagged(str(id)):
			fineable_suspects[id] = suspect_units[id]
	var stickered: Array[String] = CertaintyCase.accept(self, audited, fineable_suspects)
	var excused: Dictionary = _excused_units(day)
	# The collapse took the sticker off these while their standard was at OIRM. Like a sticker or a tag
	# it leaves them unjudged, until there was a day to redo them.
	var waits: Dictionary = CollapseCase.waits(self, day)
	for id: String in waits.keys():
		fineable_suspects.erase(id)
		if not audited.erase(id):
			waits.erase(id)  # Tagged, which says enough.
	var report: Dictionary = AuditEngine.evaluate(day, audited, offence_counts, since, fineable_suspects, excused)
	report["tagged"] = tagged
	if not stickered.is_empty() or not waits.is_empty():
		report["stickered"] = stickered + Array(waits.keys(), TYPE_STRING, &"", null)
	# AUD-1T measures the rover tires once the WD-1 has the tire gauge in service.
	if is_in_service(TIRE_ID) and not is_tagged(TIRE_ID):
		var tire: Dictionary = AuditEngine.tire_check(get_sensor(TIRE_ID).error, aud1t_gauge_bias_kpa())
		report["tire_check"] = tire
		if tire["violation"]:
			report["passed"] = false
			report["total_fine"] = int(report["total_fine"]) + int(tire["fine"])

	# Vance reads the robots' interlock logs (section 6 item 10).
	report["interlocks"] = _interlock_findings()
	for finding: Dictionary in report["interlocks"]:
		report["passed"] = false
		report["total_fine"] = int(report["total_fine"]) + int(finding["fine"])

	if not report["passed"] and not audit_grace_used:
		_apply_audit_grace(report)
		# Vance reads the manager's records at this audit, not the next.
		for record: Dictionary in cal_log.slice(_cal_index_at_last_audit):
			report["cal_records"] += 1
			if not record.get("as_found_in_tolerance", true):
				report["cal_fails_found"] += 1
		_cal_index_at_last_audit = cal_log.size()

	var departure_hour: float = _schedule("drop_pod_departs_hour", 18.0)
	_drop_pod_departure_at = GameClock.elapsed_at_hour(day, departure_hour)
	# A 06:00 departure means the end of the audit day, not the moment it starts.
	if _drop_pod_departure_at - float(day - 1) < 1.0e-6:
		_drop_pod_departure_at += 1.0
	post_phone("AUDIT DAY %d: Inspector Vance and AUD-1T have landed." % day)
	# A time skip can run the audit after its departure deadline has passed.
	if GameClock.elapsed_days < _drop_pod_departure_at:
		drop_pod_present = true
		drop_pod_changed.emit(true)
	else:
		post_phone("AUD-1T: Departing. Please remain compliant in our absence.")
	# Every reading, certificate and chain is on the report's own page (AuditReportUI). The phone
	# keeps few lines, so it says only what failed, and what was let be.
	for line: Dictionary in report["lines"]:
		if line["violation"] and not line.get("waived", false):
			offence_counts[line["instrument_id"]] = int(offence_counts.get(line["instrument_id"], 0)) + 1
	var written_up: String = AuditReport.phone_failed(self, report)
	if written_up != "":
		post_phone(written_up)
	if not stickered.is_empty():
		post_phone(CertaintyCase.line("audit_unit") % AuditReport.names(stickered.map(instrument_name)))
	for line: String in AuditReport.phone_waits(self, waits) + AuditReport.phone_excused(self, report, excused):
		post_phone(line)
	# Last before the verdict, so the HUD's short log still shows it.
	if report.has("tire_check"):
		post_phone(_tire_check_line(report["tire_check"]))
	if report.get("warning", false):
		post_phone("MANAGER: Caught it before Vance got in: %s. One-time favor. Don't make it a habit." % report["waived_names"])
		post_phone("VANCE: Warning issued. Next time it's a fine.")
	elif report["passed"] and not stickered.is_empty():
		post_phone(CertaintyCase.line("audit_verdict"))
	elif report["passed"] and not waits.is_empty():
		post_phone(CollapseCase.line("audit_waits_verdict"))
	elif report["passed"] and not tagged.is_empty():
		post_phone("VANCE: Nothing to fine, but %s tagged out. It passes. It does not count as a clean audit." % ( # [PLACEHOLDER]
			"one instrument is" if tagged.size() == 1 else "%s instruments are" % SP811.integer(tagged.size())))
	elif report["passed"]:
		# A fully clean audit wipes the repeat-offence history.
		offence_counts.clear()
		post_phone("VANCE: Compliant. Repeat-offence record cleared. Disappointing, frankly.")
	else:
		add_credits(-int(report["total_fine"]))
		var fines: Array[Dictionary] = DataManager.get_records(DISPATCH_TABLE, "audit_fines")
		var footer: String = (_pick(fines) as Dictionary).get("snarky_footer", "") if not fines.is_empty() else ""
		post_phone("TOTAL FINE %s CR. Balance %s CR. %s" % [SP811.integer(report["total_fine"]), SP811.integer(credits), footer])
	_update_clean_audit_gate(report)
	_credibility_after_audit(report)
	# Where it came among the phone's lines, so a guest sees the same order.
	report["phone_count"] = phone_count
	if lab_gate_open(Cosmetics.GATE_GOLD_BORDER):
		report["gold_border"] = true
	audit_log.append(report)
	shorten_old_audits()
	audit_completed.emit(report)


## How many of the newest audits keep every line [PLACEHOLDER].
const WHOLE_AUDITS: int = 2
## What only the day of an audit reads: the dome's toast and the phone. Most of a report's size.
const AUDIT_DAY_ONLY: Array[String] = ["lines", "interlocks", "tire_check"]


## Drops the line-by-line part of every audit but the newest WHOLE_AUDITS. The report stays,
## with its day, verdict and total: they are counted, and hang on the certificate wall.
func shorten_old_audits() -> void:
	for i: int in audit_log.size() - WHOLE_AUDITS:
		for key: String in AUDIT_DAY_ONLY:
			audit_log[i].erase(key)


## True once AUD-1T's own tire gauge has been calibrated: the quest aud1t_gauge is done
## (derived from quest_state, no saved flag).
func aud1t_gauge_calibrated() -> bool:
	return QuestEngine.is_done(self, AUD1T_GAUGE_QUEST_ID)


## The fixed bias AUD-1T's tire gauge reads with, in kPa: the config's until the gauge is
## calibrated, then 0, and its fines are correct.
func aud1t_gauge_bias_kpa() -> float:
	if aud1t_gauge_calibrated():
		return 0.0
	return maxf(DataManager.get_number(DRIFT_TABLE, "compliance_fine/aud1t_gauge_bias_kpa", 0.0), 0.0)


## "AUD-1T: Rover tires 7.2 kPa below set point (limit 6.9 kPa). PETTY FINE 20 CR"
func _tire_check_line(tire: Dictionary) -> String:
	var offset: float = tire["offset_kpa"]
	var where: String = ("at set point" if is_zero_approx(offset)
		else "%s kPa %s set point" % [SP811.number(absf(offset), 1), "below" if offset < 0.0 else "above"])
	var text: String = "AUD-1T: Rover tires %s (limit %s kPa)" % [where, SP811.number(tire["limit_kpa"], 1)]
	if tire.get("waived", false):
		return text + ". WAIVED (one-time warning)"
	if tire["violation"]:
		return text + ". PETTY FINE %s CR" % SP811.integer(tire["fine"])
	return text + ". Compliant."


## Tier 1 needs one audit with zero violations; a grace warning is not clean
## (Q19). The streak is kept for the Tier 3 gate (milestone 3).
func _update_clean_audit_gate(report: Dictionary) -> void:
	if not report["passed"]:
		clean_audit_streak = 0
		return
	# With a tag or a Certainty Plus sticker on there was less to judge: the streak neither grows nor breaks.
	if CertaintyCase.left_unjudged(report):
		return
	clean_audit_streak += 1
	report["clean"] = true
	_award_clean_audit_xp()
	if not tier1_unlocked:
		tier1_unlocked = true
		post_phone("VANCE: First clean audit on file. Tier 1 equipment is cleared for purchase.")
	if not traceable_lab and clean_audit_streak >= 2:
		traceable_lab = true
		post_phone("VANCE: Two clean audits in a row. Signed off as a traceable lab.")


## Turns this audit's fines into a one-time warning. The manager calibrates
## each violating instrument (logged as theirs) before Vance inspects. Not a
## clean audit, so repeat-offence counts are neither raised nor cleared.
func _apply_audit_grace(report: Dictionary) -> void:
	audit_grace_used = true
	var names: PackedStringArray = []
	var excused: PackedStringArray = []
	for line: Dictionary in report["lines"]:
		if line["violation"]:
			# The manager uses the bench standard; if the TUR refuses, they zero it
			# without one (untraceable) rather than claim a calibration that didn't happen.
			# Standards are waived as they are.
			if get_sensor(line["instrument_id"]).role != "standard" \
					and calibrate(line["instrument_id"], MANAGER_ID).get("refused", false):
				calibrate(line["instrument_id"], MANAGER_ID, false)
			line["fine"] = 0
			line["waived"] = true
			if get_sensor(line["instrument_id"]).role == "standard":
				excused.append(_mid_sentence(instrument_name(line["instrument_id"])))
			else:
				names.append(_mid_sentence(instrument_name(line["instrument_id"])))
	var tire: Dictionary = report.get("tire_check", {})
	var tires_topped: bool = tire.get("violation", false)
	if tires_topped:
		tire["fine"] = 0
		tire["waived"] = true
	report["total_fine"] = 0
	report["warning"] = true
	# "recalibrated the steering encoder and talked Vance out of the lapsed certificate on the PX-1 rotary table"
	var done: PackedStringArray = []
	if not names.is_empty():
		done.append("recalibrated the " + " and the ".join(names))
	if not excused.is_empty():
		done.append("talked Vance out of the lapsed certificate on the " + " and the ".join(excused))
	if tires_topped:
		done.append("reset the rover tires")
	for finding: Dictionary in report.get("interlocks", []):
		finding["fine"] = 0
		finding["waived"] = true
		# The manager has calibrated whatever the robot was holding for.
		var robot: Dictionary = robots[finding["robot_id"]]
		for key: String in ["holding", "override", "override_logged"]:
			robot[key] = false
		robot.erase("override_by")
		done.append("armed %s's interlock" % robot["name"])
	report["waived_names"] = " and ".join(done)


## A short name for use mid-sentence: "Steering" -> "steering", but a model
## designator such as "PX-1 rotary table" keeps its capitals.
static func _mid_sentence(name: String) -> String:
	var first: String = name.get_slice(" ", 0)
	if first.length() > 1 and first.substr(1) == first.substr(1).to_lower() 			and first.substr(1).to_upper() != first.substr(1).to_lower():
		return first.to_lower() + name.substr(first.length())
	return name

# --- OIRM master audit and intrinsic silk standard (slice 34) -------------------

const MASTER_AUDIT_GATE: String = "master_audit"
const MASTER_AUDIT_MORNINGS: int = 2  # [PLACEHOLDER]
## Asking takes this band and this many clean audits in a row; passing awards MASTER_AUDIT_AWARD_BAND
## (Ryan, 2026-12-05: the audit awards Accredited instead of requiring it).
const MASTER_AUDIT_BAND: String = "Trusted"
const MASTER_AUDIT_AWARD_BAND: String = "Accredited"
const MASTER_AUDIT_CLEAN_STREAK: int = 3  # [PLACEHOLDER]
const MASTER_AUDIT_COOLDOWN_DAYS: int = 7  # [PLACEHOLDER]
const MASTER_AUDIT_INTERLOCK_DAYS: int = 7  # [PLACEHOLDER]
const MASTER_AUDIT_LAB_XP: int = 1500  # [PLACEHOLDER]
const MASTER_AUDIT_CREDITS: int = 600  # [PLACEHOLDER]
const MASTER_AUDIT_AUDITORS: Array[String] = ["CLADEUS", "GEMINID", "CHATTERLY-PT", "SPACEFLUX-SI"]
const MASTER_AUDIT_STATUSES: Array[String] = ["booked", "running", "cooldown", "passed"]
const INTRINSIC_CHAIN_ROOT: String = "Intrinsic silk standard (your conservatory)"


## Validates a saved `master_audit` dictionary, returning "" when valid.
## When `passed_flag` is a bool, also checks consistency with `master_audit_passed`.
static func master_audit_dict_problem(raw: Variant, passed_flag: Variant = null) -> String:
	if not (raw is Dictionary):
		return "'master_audit' is not a dictionary."
	var d: Dictionary = raw as Dictionary
	if d.is_empty():
		if passed_flag is bool and passed_flag:
			return "'master_audit_passed' is true while 'master_audit' is empty."
		return ""
	for key: Variant in d:
		if not (key is String) or not (str(key) in ["status", "start_day", "days_done", "cooldown_until", "passed_day"]):
			return "'master_audit' has an unknown key '%s'." % str(key)
	var status: Variant = d.get("status", "")
	if not (status is String) or not (str(status) in MASTER_AUDIT_STATUSES):
		return "'master_audit' has a bad status."
	var st: String = str(status)
	for int_key: String in ["start_day", "days_done", "cooldown_until", "passed_day"]:
		if d.has(int_key) and typeof(d[int_key]) != TYPE_INT:
			return "'master_audit' has a bad '%s'." % int_key
	if int(d.get("start_day", 0)) < 0 or int(d.get("cooldown_until", 0)) < 0 or int(d.get("passed_day", -1)) < -1:
		return "'master_audit' has a day out of range."
	var days_done: int = int(d.get("days_done", 0))
	if days_done < 0 or days_done > MASTER_AUDIT_MORNINGS:
		return "'master_audit' has 'days_done' out of range."
	if (st == "booked" or st == "running") and (not d.has("start_day") or typeof(d["start_day"]) != TYPE_INT or int(d["start_day"]) <= 0):
		return "'master_audit' status '%s' requires a positive 'start_day'." % st
	if passed_flag is bool:
		if st == "passed" and not passed_flag:
			return "'master_audit' status is 'passed' while 'master_audit_passed' is false."
		if passed_flag and st != "passed":
			return "'master_audit_passed' is true while 'master_audit' status is '%s'." % st
	return ""


## Why the farm cannot request the OIRM master audit right now, or "".
func master_audit_problem() -> String:
	if master_audit_passed:
		return "The OIRM master audit is already passed."
	if ZoneSign.is_up(self):
		return ZoneSign.line("master_blocked")
	var gate: String = lab_gate_problem(MASTER_AUDIT_GATE, "The master audit")
	if gate != "":
		return gate
	if credibility_band_index() < _band_index_named(MASTER_AUDIT_BAND):
		return "The master audit needs %s credibility (currently %s)." % [MASTER_AUDIT_BAND, credibility_band()]
	if clean_audit_streak < MASTER_AUDIT_CLEAN_STREAK:
		return "The master audit needs %s clean audits in a row (%s so far)." % [  # [PLACEHOLDER] wording
			SP811.integer(MASTER_AUDIT_CLEAN_STREAK), SP811.integer(clean_audit_streak)]
	var status: String = str(master_audit.get("status", ""))
	if status == "booked" or status == "running":
		return "A master audit is already %s." % status
	var today: int = GameClock.get_day_index()
	var until: int = int(master_audit.get("cooldown_until", 0))
	if until > today:
		return "Master audit on cooldown until day %s (%s d remaining)." % [
			SP811.integer(until), SP811.integer(until - today)]
	for rid: Variant in robots:
		if is_interlock_overridden(str(rid)):
			return "A robot safety interlock is overridden; arm it before requesting the master audit."
	if last_interlock_override_day >= 0:
		var clear_day: int = last_interlock_override_day + MASTER_AUDIT_INTERLOCK_DAYS
		if clear_day > today:
			return "An interlock override was logged on day %s; OIRM will see it until day %s." % [
				SP811.integer(last_interlock_override_day), SP811.integer(clear_day)]
	for rid: Variant in robots:
		var r: Dictionary = robots[rid]
		if bool(r.get("override_logged", false)):
			return "An interlock override is still on %s's log until the next audit clears it." % r["name"]
	return ""


## Short button label for the calibration bench's master audit button.
func master_audit_button_text() -> String:
	var note: String = lab_gate_note(MASTER_AUDIT_GATE)
	if note != "":
		return "MASTER AUDIT (%s)" % note
	var status: String = str(master_audit.get("status", ""))
	if status == "booked":
		return "MASTER AUDIT (day %s)" % SP811.integer(int(master_audit.get("start_day", 0)))
	if status == "running":
		return "MASTER AUDIT (in progress)"
	if credibility_band_index() < _band_index_named(MASTER_AUDIT_BAND):
		return "MASTER AUDIT (needs %s)" % MASTER_AUDIT_BAND
	if clean_audit_streak < MASTER_AUDIT_CLEAN_STREAK:
		return "MASTER AUDIT (%s of %s clean audits)" % [  # [PLACEHOLDER] wording
			SP811.integer(clean_audit_streak), SP811.integer(MASTER_AUDIT_CLEAN_STREAK)]
	var today: int = GameClock.get_day_index()
	var until: int = int(master_audit.get("cooldown_until", 0))
	if until > today:
		return "MASTER AUDIT (day %s)" % SP811.integer(until)
	return "ASK MASTER AUDIT"


## Co-op auditor assignment text: one auditor per player in player order;
## fewer players means auditors double up across them.
func master_audit_auditors_text(players: Array[String] = []) -> String:
	var crew: Array[String] = []
	if not players.is_empty():
		crew = players
	elif not CoopSession.players.is_empty():
		crew = CoopSession.players
	else:
		crew = [local_player_id]
	var pairs: PackedStringArray = []
	for i: int in MASTER_AUDIT_AUDITORS.size():
		pairs.append("%s (%s)" % [MASTER_AUDIT_AUDITORS[i], CoopUI.player_name(crew[i % crew.size()])])
	return ", ".join(pairs)


## Host-run farm command: books the two-morning OIRM master audit for the next
## morning at 06:00. `player_id` is supplied by FarmCommands from the connection.
@warning_ignore("unused_parameter")
func ask_master_audit(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can request the master audit."
	var problem: String = master_audit_problem()
	if problem != "":
		return problem
	# GameClock days run 06:00 to 06:00 (00:00–05:59 still carries the current day index),
	# so day_index + 1 is always the coming 06:00 morning.
	var start_day: int = GameClock.get_day_index() + 1
	master_audit = {
		"status": "booked",
		"start_day": start_day,
		"days_done": 0,
		"cooldown_until": 0,
		"passed_day": -1,
	}
	post_phone("OIRM: Master audit booked for day %s at 06:00 (%s mornings). Auditors will review your chain, conservatory climate, interlocks and robots." % [
		SP811.integer(start_day), SP811.integer(MASTER_AUDIT_MORNINGS)])
	oirm_changed.emit()
	return ""


## Runs one morning of an active OIRM master audit at 06:00 (host only).
func _run_master_audit(day: int) -> void:
	if FarmCommands.guest:
		return
	var status: String = str(master_audit.get("status", ""))
	if status != "booked" and status != "running":
		return
	if day < int(master_audit.get("start_day", 0)):
		return
	var morning: int = int(master_audit.get("days_done", 0)) + 1
	master_audit["status"] = "running"
	var findings: Array[String] = []
	var notes: Array[String] = []
	var excused: Dictionary = _excused_units(day)
	# 1. Every in-service instrument traceable and in date (and units in tolerance),
	#    skipping standards at OIRM and excusing units overdue only because their
	#    standard was at OIRM. A released robot sensor out of tolerance triggers the
	#    Jig-3 self-quarantine beat.
	# A tagged instrument is not in use: it is a note, not a finding, but the morning does not count.
	var tagged: Array[String] = (unit_ids() + standard_ids()).filter(is_tagged)
	for id: String in tagged:
		notes.append("%s: TAGGED OUT. Not in use, not judged." % instrument_name(id)) # [PLACEHOLDER]
	for id: String in unit_ids():
		if is_tagged(id):
			continue
		var sensor: DriftingSensor = get_sensor(id)
		var robot_id: String = robot_of(id)
		if robot_id != "":
			if sensor.is_overdue(day) and not excused.has(id):
				findings.append("Finding: Robot %s (%s) calibration overdue (%s)." % [
					robots[robot_id]["name"], sensor.short_name.trim_prefix(robot_id + " "),
					sensor.overdue_words(day)])
				continue
			var r_chain: Dictionary = _master_audit_unit_traceable(id, excused)
			if not r_chain["traceable"]:
				findings.append("Finding: %s." % r_chain["text"])
				continue
			if sensor.get_band() == DriftingSensor.Band.OUT_OF_TOLERANCE:
				if str(robots[robot_id].get("state", "")) == "released":
					var suspect_list: PackedStringArray = _robot_suspect_cals_since_good(robot_id, id)
					var s_name: String = sensor.short_name.trim_prefix(robot_id + " ")
					if suspect_list.is_empty():
						notes.append("JIG-3 SELF-QUARANTINE (credited, not a finding): %s %s out of tolerance; robot quarantined itself (no calibrations performed since last good check)." % [
							robots[robot_id]["name"], s_name])
					else:
						notes.append("JIG-3 SELF-QUARANTINE (credited, not a finding): %s %s out of tolerance; robot quarantined %s as suspect: %s." % [
							robots[robot_id]["name"], s_name, _counted(suspect_list.size(), "calibration"), ", ".join(suspect_list)])
				else:
					findings.append("Finding: %s out of tolerance (%s × MPE)." % [
						instrument_name(id), SP811.number(sensor.get_error_ratio(), 3)])
			continue
		var chain: Dictionary = _master_audit_unit_traceable(id, excused)
		if not chain["traceable"]:
			findings.append("Finding: %s." % chain["text"])
		elif sensor.get_band() == DriftingSensor.Band.OUT_OF_TOLERANCE:
			findings.append("Finding: %s out of tolerance (%s × MPE)." % [
				instrument_name(id), SP811.number(sensor.get_error_ratio(), 3)])
	for id: String in standard_ids():
		if at_oirm.has(id) or is_tagged(id):
			continue
		var s_chain: Dictionary = traceability_chain(id)
		if not s_chain["traceable"]:
			findings.append("Finding: %s." % s_chain["text"])
	# 2. No robot safety interlock override in the last MASTER_AUDIT_INTERLOCK_DAYS days.
	var interlock_violated: bool = last_interlock_override_day >= 0 \
			and (day - last_interlock_override_day) < MASTER_AUDIT_INTERLOCK_DAYS
	if not interlock_violated:
		for rid: Variant in robots:
			var r: Dictionary = robots[rid]
			if is_interlock_overridden(str(rid)) or bool(r.get("override_logged", false)):
				interlock_violated = true
				break
	if interlock_violated:
		findings.append("Finding: Robot safety interlock overridden within the last %s d." % SP811.integer(MASTER_AUDIT_INTERLOCK_DAYS))
	# 3. Conservatory climate in band at the morning check.
	var climate_causes: PackedStringArray = molt_pause_causes()
	if not climate_causes.is_empty():
		findings.append("Finding: Conservatory climate out of band (%s)." % " and ".join(climate_causes))
	var plans: String = ReviewPlan.audit_note(self)
	if plans != "":
		notes.append(plans)
	# Post morning report (header, credited notes, one line per finding, verdict).
	post_phone("OIRM MASTER AUDIT (day %s, morning %s of %s) — Auditors: %s." % [
		SP811.integer(day), SP811.integer(morning), SP811.integer(MASTER_AUDIT_MORNINGS),
		master_audit_auditors_text()])
	for note: String in notes:
		post_phone(note)
	for finding: String in findings:
		post_phone(finding)
	if not findings.is_empty():
		var until: int = day + MASTER_AUDIT_COOLDOWN_DAYS
		master_audit = {
			"status": "cooldown",
			"start_day": 0,
			"days_done": 0,
			"cooldown_until": until,
			"passed_day": -1,
		}
		post_phone("OIRM MASTER AUDIT FAILED (%s). You may ask again on day %s." % [
			_counted(findings.size(), "finding"), SP811.integer(until)])
		oirm_changed.emit()
		return
	if not tagged.is_empty():
		post_phone("OIRM MASTER AUDIT: A tag is on, so this morning does not count. Returning tomorrow at 06:00.") # [PLACEHOLDER]
		oirm_changed.emit()
		return
	master_audit["days_done"] = morning
	if morning < MASTER_AUDIT_MORNINGS:
		post_phone("OIRM MASTER AUDIT: Morning %s of %s clean. Returning tomorrow at 06:00." % [
			SP811.integer(morning), SP811.integer(MASTER_AUDIT_MORNINGS)])
		oirm_changed.emit()
		return
	var peeled: String = CollapseCase.vance(self)
	if peeled != "":
		post_phone(peeled)
	var first_pass: bool = not master_audit_passed
	master_audit_passed = true
	master_audit = {
		"status": "passed",
		"start_day": int(master_audit.get("start_day", day)),
		"days_done": MASTER_AUDIT_MORNINGS,
		"cooldown_until": 0,
		"passed_day": day,
	}
	if first_pass:
		add_credits(MASTER_AUDIT_CREDITS)
		give_lab_xp(MASTER_AUDIT_LAB_XP)
	post_phone("OIRM MASTER AUDIT PASSED: Both mornings clean. Credited %s CR and %s lab XP." % [
		SP811.integer(MASTER_AUDIT_CREDITS), SP811.integer(MASTER_AUDIT_LAB_XP)])
	if first_pass:
		_award_master_audit_band()
	oirm_changed.emit()


## Passing lifts credibility to the award band's own minimum (data/economy.json) and never lowers it.
func _award_master_audit_band() -> void:
	var index: int = _band_index_named(MASTER_AUDIT_AWARD_BAND)
	var bands: Array[Dictionary] = _cred_bands()
	if index >= bands.size():
		return  # no such band in the data
	var short_by: int = int(bands[index].get("min_points", 0)) - credibility
	if short_by > 0:
		change_credibility(short_by, "master audit passed")  # [PLACEHOLDER] wording


## Traceability check for a unit during the master audit: excuses overdue when
## its standard was at OIRM (matching Vance's `_excused_units`), while still
## failing missing, suspect, or untraceably adjusted calibrations.
func _master_audit_unit_traceable(id: String, excused: Dictionary) -> Dictionary:
	var chain: Dictionary = traceability_chain(id)
	if chain["traceable"]:
		return chain
	if excused.has(id) and not _last_traceable_record(id).is_empty() \
			and not suspect_units.has(id) and not _untraceable_since_cal.has(id):
		return { "traceable": true, "text": chain["text"] }
	return chain


## Calibrations `robot_id` performed since `sensor_id`'s last good check, newest first.
func _robot_suspect_cals_since_good(robot_id: String, sensor_id: String) -> PackedStringArray:
	var names: PackedStringArray = []
	for i: int in range(cal_log.size() - 1, -1, -1):
		var done: Dictionary = cal_log[i]
		if not _is_judgeable_cal_record(done) or done.get("suspect", false) or not done.get("traceable", false):
			continue
		if str(done.get("instrument_id", "")) == sensor_id and str(done.get("result", "")) != CalUncertainty.FAIL:
			break
		if str(done.get("programmed_by", "")) == "" or str(done.get("performed_by", "")) != robot_id:
			continue
		names.append("%s (day %s)" % [instrument_name(str(done["instrument_id"])), SP811.integer(int(done["day"]))])
	return names


## Sets the farm's intrinsic silk standard flag once the lab 56 quest finishes.
func grant_intrinsic_standard() -> void:
	if intrinsic_standard:
		return
	intrinsic_standard = true
	oirm_changed.emit()


# --- OIRM, certificates, recall (milestone 2) -------------------------------------

## Tier 0 standards start with a certificate from the colony's founding stock
## (section 1.7 [ASSUMPTION]): issued day 0, due at the end of the first interval.
func _issue_founding_certificates() -> void:
	certificates.clear()
	certificate_log.clear()
	at_oirm.clear()
	oirm_trips.clear()
	suspect_units.clear()
	_next_certificate_number = 1
	for id: String in all_standard_ids():
		if owned_standards.has(id):
			sensors[id].last_cal_day = 0
			_issue_certificate(id, 0, null, null, true)


## Records a new certificate for `standard_id` from its current due day: OIRM's,
## or with `issuer` / `prefix` a maker's certificate traceable to OIRM.
## as_found / as_left are null when no measurement is on file (founding stock,
## or the as-found of a new instrument).
func _issue_certificate(standard_id: String, day: int, as_found: Variant, as_left: Variant, founding: bool,
		issuer: String = "OIRM", prefix: String = "OIRM") -> Dictionary:
	var sensor: DriftingSensor = sensors[standard_id]
	var cert: Dictionary = {
		"id": "%s-%04d" % [prefix, _next_certificate_number],
		"standard_id": standard_id,
		"issuer": issuer,
		"day": day,
		"due_day": sensor.cal_due_day,
		"as_found": as_found,
		"as_left": as_left,
		"as_found_in_tolerance": as_found == null or absf(float(as_found)) <= sensor.mpe,
		"expanded_uncertainty": sensor.certificate_uncertainty,
		"k": sensor.certificate_k,
		"founding": founding,
	}
	if not founding and issuer == IN_HOUSE and lab_gate_open(Cosmetics.GATE_GOLD_BORDER):
		cert["gold_border"] = true
	# The Long Recal's stamp is the lab's own, so it goes on what the lab itself certifies.
	if issuer == IN_HOUSE and RecoveryChain.certificate_day(self) >= 0:
		cert["returned_to_spec"] = RecoveryChain.certificate_day(self)
	_next_certificate_number += 1
	certificates[standard_id] = cert
	certificate_log.append(cert)
	return cert


## The next audit day after `day` (when the drop pod is back).
func next_audit_day(day: int) -> int:
	var cadence: int = maxi(int(_schedule("cadence_days", 5.0)), 1)
	return (day / cadence + 1) * cadence


func oirm_fee() -> int:
	return int(DataManager.get_number(DRIFT_TABLE, "oirm/fee_credits", 150.0))


func oirm_courier_surcharge() -> int:
	return int(DataManager.get_number(DRIFT_TABLE, "oirm/courier_surcharge_credits", 150.0))


func oirm_courier_days() -> int:
	return maxi(int(DataManager.get_number(DRIFT_TABLE, "oirm/courier_return_days", 7.0)), 1)


## Units overdue at this audit only because the standard they need was at OIRM
## when they fell due (Ryan, 2026-11-22). Excused at the first audit where they
## are overdue, and at any audit while the standard is still away or only came
## back that morning (a courier trip is longer than the audit cadence). After
## that they need a traceable calibration by the next audit.
## Returns instrument_id -> the audit day by which it must be calibrated.
func _excused_units(day: int) -> Dictionary:
	var excused: Dictionary = {}
	var cadence: int = maxi(int(_schedule("cadence_days", 5.0)), 1)
	for id: String in unit_ids():
		var sensor: DriftingSensor = sensors[id]
		var due: int = sensor.cal_due_day
		if not sensor.is_overdue(day):
			continue
		# Past its distance before its day: no one wrote down when, so it counts as yesterday [ASSUMPTION].
		if sensor.is_past_distance():
			due = mini(due, day - 1)
		for i: int in oirm_trips.size():
			var trip: Dictionary = oirm_trips[i]
			if is_sample_oirm_trip(trip):
				continue
			var back: int = _trip_back(i, day)
			# Due after it left (the player could calibrate on the send day) and before it came back.
			if trip["standard_id"] == sensor.calibrated_by and int(trip["sent_day"]) < due and due < back \
					and (due >= day - cadence or back >= day):
				excused[id] = next_audit_day(maxi(day, back))
				break
	return excused


## The day trip `index` brought its standard back; for the trip still open
## (the standard's latest, while it is away) at least `day`, as it is late.
func _trip_back(index: int, day: int) -> int:
	var trip: Dictionary = oirm_trips[index]
	var back: int = int(trip["return_day"])
	if _trip_is_open(index):
		back = maxi(back, day)
	return back


func _trip_is_open(index: int) -> bool:
	if is_sample_oirm_trip(oirm_trips[index]):
		return false
	var standard_id: String = oirm_trips[index]["standard_id"]
	if not at_oirm.has(standard_id):
		return false
	for later: int in range(index + 1, oirm_trips.size()):
		if not is_sample_oirm_trip(oirm_trips[later]) and oirm_trips[later]["standard_id"] == standard_id:
			return false
	return true


## What OIRM charges to take a standard today, and the day it would be back.
func oirm_trip_fee() -> int:
	return oirm_fee() + (0 if drop_pod_present else oirm_courier_surcharge())


func oirm_trip_back() -> int:
	var today: int = GameClock.get_day_index()
	return next_audit_day(today) if drop_pod_present else today + oirm_courier_days()


## Sends a standard to OIRM. With the drop pod on the pad it rides the pod
## for the fee and comes back on the next audit pod. On any other day it goes
## by courier for the fee plus a surcharge and comes back a fixed number of
## days later. Returns { "ok", "reason", "return_day", "courier", "fee" }.
func send_to_oirm(standard_id: String) -> Dictionary:
	return _send_to_oirm(standard_id, false)


## The same with Chet (ChetErrands): sooner, for a little more, one crate at a time.
func send_with_chet(standard_id: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ChetErrands.send(self, player_id, standard_id)


func _send_to_oirm(standard_id: String, chet: bool) -> Dictionary:
	var sensor: DriftingSensor = get_sensor(standard_id)
	if sensor == null or sensor.role != "standard":
		return { "ok": false, "reason": "Only reference standards go to OIRM." }
	if sensor.relay_disciplined:
		return { "ok": false, "reason": "The %s gets OIRM time over the relay; it never goes to OIRM." % instrument_name(standard_id, true) }
	if not owned_standards.has(standard_id):
		return { "ok": false, "reason": "The %s is not on the colony." % instrument_name(standard_id, true) }
	if at_oirm.has(standard_id):
		return { "ok": false, "reason": "Already at OIRM until day %d." % at_oirm[standard_id] }
	# The trip that would open the account (has_oirm_account) waits for its row.
	if sensor.tier >= 1 and not has_oirm_account() and not lab_gate_open("oirm_account"):
		return { "ok": false, "reason": lab_gate_problem("oirm_account", "An OIRM account") }
	# No pod on the pad: it goes by courier for a surcharge (Ryan, 2026-11-22).
	var courier: bool = not drop_pod_present
	var fee: int = ChetErrands.fee(self) if chet else oirm_trip_fee()
	if credits < fee and chet:
		return { "ok": false, "reason": ChetErrands.line("no_fee", { "fee": SP811.integer(fee), "balance": SP811.integer(credits) }) }
	if credits < fee:
		return { "ok": false, "reason": "OIRM charges %s CR; balance %s CR." % [SP811.integer(fee), SP811.integer(credits)] }
	add_credits(-fee)
	var today: int = GameClock.get_day_index()
	var return_day: int = ChetErrands.return_day(self) if chet else oirm_trip_back()
	at_oirm[standard_id] = return_day
	oirm_trips.append({ "standard_id": standard_id, "sent_day": today, "return_day": return_day, "courier": courier })
	if chet:
		pass  # He says it at the bench, and has one line when he is back.
	elif courier:
		post_phone("OIRM: %s collected by courier. Fee %s CR (%s CR + %s CR courier). Back on day %d; nothing can be calibrated against it until then." % [
			instrument_name(standard_id, true), SP811.integer(fee), SP811.integer(oirm_fee()),
			SP811.integer(oirm_courier_surcharge()), return_day])
	else:
		post_phone("OIRM: %s loaded on the drop pod. Fee %s CR. Back on the day %d pod; nothing can be calibrated against it until then." % [
			instrument_name(standard_id, true), SP811.integer(fee), return_day])
	oirm_changed.emit()
	return { "ok": true, "reason": "", "return_day": return_day, "courier": courier, "fee": fee }


func _receive_oirm_returns(day: int) -> void:
	for id: Variant in at_oirm.keys():
		if int(at_oirm[id]) <= day:
			oirm_calibrate(str(id), day)
	ChetErrands.landed(self, day)
	_receive_ice_core_returns(day)


## OIRM's calibration of a returned standard: measured against a perfect
## reference, adjusted, and certified. Its interval is unchanged
## [ASSUMPTION]. An out-of-tolerance as-found starts a recall.
func oirm_calibrate(standard_id: String, day: int) -> Dictionary:
	var sensor: DriftingSensor = sensors[standard_id]
	at_oirm.erase(standard_id)
	var previous: Dictionary = certificates.get(standard_id, {})
	var zeroed: Dictionary = sensor.zero(0.0)
	sensor.cal_due_day = day + sensor.cal_interval_days
	sensor.last_cal_day = day
	# Close the trip on the day it actually came back, in case it was late.
	for i: int in range(oirm_trips.size() - 1, -1, -1):
		if not is_sample_oirm_trip(oirm_trips[i]) and oirm_trips[i]["standard_id"] == standard_id:
			oirm_trips[i]["return_day"] = day
			break
	var cert: Dictionary = _issue_certificate(standard_id, day, zeroed["as_found"], zeroed["as_left"], false)
	_award_lab_xp("lab_certificate", "", 1.0, false)
	post_phone("OIRM: %s returned with certificate %s. As-found %s (%s). Due day %d." % [
		instrument_name(standard_id, true), cert["id"], sensor.format_value(zeroed["as_found"], 3),
		"in tolerance" if cert["as_found_in_tolerance"] else "OUT OF TOLERANCE", cert["due_day"]])
	# OIRM's own certificate clears whatever was wrong with the last one.
	suspect_units.erase(standard_id)
	var was_adjusted: bool = _untraceable_since_cal.erase(standard_id)
	_lift_tag(standard_id, "Certified at OIRM")
	if was_adjusted:
		_recall_unproven(standard_id, previous)
	elif not cert["as_found_in_tolerance"]:
		_recall_and_post(standard_id, zeroed["as_found"], int(previous.get("day", 0)))
	oirm_changed.emit()
	return cert


# --- Ice core samples (OIRM) ---------------------------------------------------
## Cold-box stock cap before an ice core pays its fallback credits instead [PLACEHOLDER].
const ICE_CORES_CAP: int = 5
## Sample fee for sending an ice core on the OIRM drop pod (courier adds surcharge) [PLACEHOLDER].
const ICE_CORE_OIRM_FEE: int = 50
## Credits and lab XP paid when an ice core returns certified from OIRM [PLACEHOLDER].
const ICE_CORE_RETURN_CREDITS: int = 140
const ICE_CORE_RETURN_LAB_XP: int = 80
## The same for a deep ice core from Ice Caves depth 2 [PLACEHOLDER].
const DEEP_ICE_CORE_RETURN_CREDITS: int = 320
const DEEP_ICE_CORE_RETURN_LAB_XP: int = 200
## Sample kind recorded on oirm_trips entries for ice cores (distinguishes samples from standards).
const ICE_CORE_SAMPLE_KIND: String = "ice_core"
const DEEP_ICE_CORE_SAMPLE_KIND: String = "deep_ice_core"
## Action counters for Vance's quest A Core to Certify (no XP on their own).
const ICE_CORE_TAKEN_COUNT: String = "take_ice_core"
## A player's finds taken in the Flooded Aquifer, for Vance's The Sump Sample (no XP).
const AQUIFER_FIND_COUNT: String = "take_aquifer_find"
## A Lava Tubes vent driven through on its cool half (watch_vents); no XP.
const COOL_PASS_COUNT: String = "cool_vent_pass"
## A player's finds taken in the Colony Mine, for Bram's Night Shift in the Mine (no XP).
const MINE_FIND_COUNT: String = "take_mine_find"
## A player's layered cores taken in Valles Marineris, for Vance's daily core bounty (no XP).
const VALLES_CORE_COUNT: String = "take_valles_core"
const ICE_CORE_CERTIFIED_COUNT: String = "ice_core_certified"
const ICE_CORE_TAKEN_REPLY: String = "Took an ice core. It goes in the cold box for OIRM."
const DEEP_ICE_CORE_TAKEN_REPLY: String = "Took a deep ice core. It goes in the cold box for OIRM."


## True when an oirm_trips entry is a sample (such as an ice core) rather than a reference standard.
static func is_sample_oirm_trip(trip: Dictionary) -> bool:
	return str(trip.get("sample_kind", "")) != "" or str(trip.get("standard_id", "")) == ""


## Today's fee to send one ice core to OIRM: sample fee on the drop pod, or sample
## fee plus the courier surcharge when no pod is on the pad [PLACEHOLDER].
func ice_core_oirm_fee() -> int:
	return ICE_CORE_OIRM_FEE + (0 if drop_pod_present else oirm_courier_surcharge())


## Host helper for take_find on an Ice Caves "core": stores it in the cold box up to
## ICE_CORES_CAP, or pays its fallback credits when the cold box is full.
func _take_ice_core(pay: Dictionary, who: String) -> String:
	if who != MANAGER_ID:
		var took: Dictionary = (action_counts.get_or_add(who, {}) as Dictionary).get_or_add(ICE_CORE_TAKEN_COUNT, { "count": 0, "xp": 0 })
		took["count"] = int(took["count"]) + 1
	if ice_cores_held < ICE_CORES_CAP:
		ice_cores_held += 1
		oirm_changed.emit()
		return ICE_CORE_TAKEN_REPLY
	var fallback: int = int(pay.get("credits", 0))
	if fallback > 0:
		add_credits(fallback)
	return "Cold box is full (%d/%d): sold the ice core for %s CR." % [ice_cores_held, ICE_CORES_CAP, SP811.integer(fallback)]


## Host helper for take_find on an Ice Caves depth 2 "deep_core": the cold box holds it (up to
## ICE_CORES_CAP deep cores, counted apart) or, when full, pays its fallback credits.
func _take_deep_ice_core(pay: Dictionary, who: String) -> String:
	if who != MANAGER_ID:
		var took: Dictionary = (action_counts.get_or_add(who, {}) as Dictionary).get_or_add(ICE_CORE_TAKEN_COUNT, { "count": 0, "xp": 0 })
		took["count"] = int(took["count"]) + 1
	if deep_ice_cores_held < ICE_CORES_CAP:
		deep_ice_cores_held += 1
		oirm_changed.emit()
		return DEEP_ICE_CORE_TAKEN_REPLY
	var fallback: int = int(pay.get("credits", 0))
	if fallback > 0:
		add_credits(fallback)
	return "Cold box is full (%d/%d): sold the deep ice core for %s CR." % [deep_ice_cores_held, ICE_CORES_CAP, SP811.integer(fallback)]


## "" if the farm may go down to Ice Caves depth 2, or what is missing in plain words: the lab
## level of the gate row IceDepth.DEEP_GATE. Nothing is charged by asking.
func ice_deep_problem() -> String:
	var level: String = lab_gate_problem(IceDepth.DEEP_GATE, "Depth 2")
	if level == "":
		return ""
	return "The way below depth %d is shut. %s" % [IceDepth.DEEP_DEPTH - 1, level]


## The lab gate covers the caverns, and the last floor also needs the lift [PLACEHOLDER].
func ice_depth_problem(depth: int) -> String:
	if depth < IceDepth.DEEP_DEPTH:
		return ""
	var reason: String = ice_deep_problem()
	if reason == "" and ZoneDepth.is_deep(depth) and not is_lift_repaired(IceDepth.ZONE, ZoneDepth.LIFT_EVERY):
		return "The lift at depth %d must be repaired to open the way down." % ZoneDepth.LIFT_EVERY
	return reason


## The Polar Caps lab gate covers depths 2 and 3 [ASSUMPTION].
func polar_deep_problem() -> String:
	var level: String = lab_gate_problem(PolarDepth.DEEP_GATE, "Depth 2")
	if level == "":
		return ""
	return "The way below depth %d is shut. %s" % [PolarDepth.DEEP_DEPTH - 1, level]


func polar_depth_problem(depth: int) -> String:
	return polar_deep_problem() if depth >= PolarDepth.DEEP_DEPTH else ""


## The Valles Marineris lab gate covers depths 3 and 4 [ASSUMPTION].
func valles_deep_problem() -> String:
	var level: String = lab_gate_problem(VallesDepth.DEEP_GATE, "Depth %d" % VallesDepth.DEEP_DEPTH)
	if level == "":
		return ""
	return "The way below depth %d is shut. %s" % [VallesDepth.DEEP_DEPTH - 1, level]


func valles_depth_problem(depth: int) -> String:
	return valles_deep_problem() if depth >= VallesDepth.DEEP_DEPTH else ""


## Host: sends one held ice core on the OIRM drop pod (or by courier when no pod is
## on the pad). `player_id` comes from the connection (FarmCommands), never the
## payload. Follows send_to_oirm's account gate, pod/courier timing and refusal lines.
## Returns { "ok", "reason", "return_day", "courier", "fee" }.
func send_ice_core(player_id: String = "") -> Dictionary:
	if FarmCommands.guest:
		return { "ok": false, "reason": "Only the host sends an ice core to OIRM." }
	if _player(player_id) == MANAGER_ID:
		return { "ok": false, "reason": "The manager does not send ice cores." }
	if ice_cores_held + deep_ice_cores_held <= 0:
		return { "ok": false, "reason": "No ice cores in the cold box." }
	if not has_oirm_account() and not lab_gate_open("oirm_account"):
		return { "ok": false, "reason": lab_gate_problem("oirm_account", "An OIRM account") }
	var courier: bool = not drop_pod_present
	var fee: int = ice_core_oirm_fee()
	if credits < fee:
		return { "ok": false, "reason": "OIRM charges %s CR; balance %s CR." % [SP811.integer(fee), SP811.integer(credits)] }
	# A deep core goes first: it is the one worth the most on return.
	var deep: bool = deep_ice_cores_held > 0
	if deep:
		deep_ice_cores_held -= 1
	else:
		ice_cores_held -= 1
	add_credits(-fee)
	var today: int = GameClock.get_day_index()
	var return_day: int = today + oirm_courier_days() if courier else next_audit_day(today)
	oirm_trips.append({
		"standard_id": "",
		"sample_kind": DEEP_ICE_CORE_SAMPLE_KIND if deep else ICE_CORE_SAMPLE_KIND,
		"sent_day": today,
		"return_day": return_day,
		"courier": courier,
		"returned": false,
	})
	if courier:
		post_phone("OIRM: %s collected by courier. Fee %s CR (%s CR + %s CR courier). Certified return on day %d." % [
			"Deep ice core" if deep else "Ice core", SP811.integer(fee), SP811.integer(ICE_CORE_OIRM_FEE),
			SP811.integer(oirm_courier_surcharge()), return_day])
	else:
		post_phone("OIRM: %s loaded on the drop pod. Fee %s CR. Certified return on the day %d pod." % [
			"Deep ice core" if deep else "Ice core", SP811.integer(fee), return_day])
	oirm_changed.emit()
	return { "ok": true, "reason": "", "return_day": return_day, "courier": courier, "fee": fee }


## Morning pass: certifies every ice core trip whose return_day has arrived.
## Marks `returned = true` before paying, so a reload or second pass never pays twice.
func _receive_ice_core_returns(day: int) -> void:
	var certified: int = 0
	for trip: Dictionary in oirm_trips:
		var sample: String = str(trip.get("sample_kind", ""))
		if not is_sample_oirm_trip(trip) or not sample in [ICE_CORE_SAMPLE_KIND, DEEP_ICE_CORE_SAMPLE_KIND]:
			continue
		var deep: bool = sample == DEEP_ICE_CORE_SAMPLE_KIND
		var pay_credits: int = DEEP_ICE_CORE_RETURN_CREDITS if deep else ICE_CORE_RETURN_CREDITS
		var pay_xp: int = DEEP_ICE_CORE_RETURN_LAB_XP if deep else ICE_CORE_RETURN_LAB_XP
		if bool(trip.get("returned", false)) or int(trip.get("return_day", 0)) > day:
			continue
		trip["returned"] = true
		trip["return_day"] = day
		add_credits(pay_credits)
		give_lab_xp(pay_xp)
		# Counted on the host whoever sent it: right for the farm quest a_core_to_certify,
		# wrong for any future player-scope quest reading ice_core_certified.
		var done: Dictionary = (action_counts.get_or_add(local_player_id, {}) as Dictionary).get_or_add(ICE_CORE_CERTIFIED_COUNT, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
		post_phone("OIRM: %s certified. Credited %s CR and %s lab XP." % [
			"Deep ice core" if deep else "Ice core", SP811.integer(pay_credits), SP811.integer(pay_xp)])
		certified += 1
	if certified > 0:
		oirm_changed.emit()


func _recall_and_post(standard_id: String, standard_error: float, since_day: int) -> void:
	var flagged: Array[Dictionary] = recall(standard_id, standard_error, since_day)
	var names: PackedStringArray = []
	for record: Dictionary in flagged:
		names.append("%s (day %d)" % [instrument_name(record["instrument_id"]), record["day"]])
	if names.is_empty():
		post_phone("RECALL: no further calibration made with the %s is suspect." % instrument_name(standard_id, true))  # [PLACEHOLDER]
		return
	post_phone("RECALL: %s made with the %s %s" % [_counted(names.size(), "calibration"), instrument_name(standard_id, true), _redo(names)])


## "1 calibration", "3 calibrations".
static func _counted(count: int, thing: String) -> String:
	return "%s %s%s" % [SP811.integer(count), thing, "" if count == 1 else "s"]


## The end of a recall line: which calibrations are suspect, and what to do.
static func _redo(names: PackedStringArray) -> String:
	return "%s suspect: %s. Redo %s before the next audit." % ["is" if names.size() == 1 else "are", ", ".join(names), "it" if names.size() == 1 else "them"]


## A standard that was adjusted without a traceable one has a good certificate again. Its as-found
## is of that adjustment, so it can neither clear nor recall what was calibrated with it on the
## `previous` certificate: all of that is suspect (RecoveryChain.unproven), whatever the as-found.
## What is suspect already keeps its day and is not told again.
func _recall_unproven(standard_id: String, previous: Dictionary) -> void:
	var records: Array[Dictionary] = RecoveryChain.unproven(self, standard_id, previous)
	for record: Dictionary in records:
		if not record.get("suspect", false):
			record["suspect"] = true
			record["recalled_by"] = standard_id
	var names: PackedStringArray = []
	for id: String in RecoveryChain.resting_on(self, records):
		if not suspect_units.has(id):
			suspect_units[id] = GameClock.get_day_index()
			names.append(instrument_name(id))
	if not names.is_empty():
		post_phone(RecoveryChain.line("lost_evidence") % [instrument_name(standard_id), SP811.integer(int(previous["day"])), ", ".join(names)])


## A robot sensor found out of tolerance, by a traceable calibration, makes every
## traceable calibration its robot did since that sensor's last good one suspect
## (section 3.4), whether or not its result would change.
func _recall_after_robot_failure(record: Dictionary) -> void:
	var sensor_id: String = record["instrument_id"]
	var robot_id: String = robot_of(sensor_id)
	if robot_id == "" or not record["traceable"] or record["result"] != CalUncertainty.FAIL:
		return
	var names: PackedStringArray = []
	# Newest first, from before this record back to the sensor's last good one.
	for i: int in range(cal_log.size() - 2, -1, -1):
		var done: Dictionary = cal_log[i]
		if not _is_judgeable_cal_record(done) or done.get("suspect", false) or not done.get("traceable", false):
			continue
		if done["instrument_id"] == sensor_id:
			break
		if done.get("programmed_by", "") == "" or done.get("performed_by", "") != robot_id:
			continue
		done["suspect"] = true
		done["recalled_by"] = sensor_id
		if is_same(_last_traceable_record(done["instrument_id"]), done):
			suspect_units[done["instrument_id"]] = record["day"]
		names.append("%s (day %s)" % [instrument_name(done["instrument_id"]), SP811.integer(done["day"])])
	if names.is_empty():
		return
	post_phone("RECALL: %s %s did since the last good one of its %s %s" % [
		_counted(names.size(), "calibration"), robots[robot_id]["name"], get_sensor(sensor_id).short_name.trim_prefix(robot_id + " "), _redo(names)])
	robots_changed.emit()


## A robot sensor that was adjusted without a traceable standard is good again. Its as-found covers
## the time since that adjustment and nothing before it, so what the robot calibrated between the
## sensor's last good calibration and the adjustment is suspect. A failed one has recalled
## all of it already (_recall_after_robot_failure).
func _recall_lost_robot_work(record: Dictionary) -> void:
	var sensor_id: String = record["instrument_id"]
	var robot_id: String = robot_of(sensor_id)
	if robot_id == "" or not record["traceable"] or record["result"] == CalUncertainty.FAIL:
		return
	var redo: Array[String] = []
	var before: bool = false
	# Newest first, from before this record back to the sensor's last good one.
	for i: int in range(cal_log.size() - 2, -1, -1):
		var done: Dictionary = cal_log[i]
		if not _is_judgeable_cal_record(done):
			continue
		if done["instrument_id"] == sensor_id:
			if done.get("traceable", false):
				break
			before = true
			continue
		if not before or done.get("suspect", false) or not done.get("traceable", false) \
				or done.get("programmed_by", "") == "" or done.get("performed_by", "") != robot_id:
			continue
		done["suspect"] = true
		done["recalled_by"] = sensor_id
		if is_same(_last_traceable_record(done["instrument_id"]), done) and not suspect_units.has(done["instrument_id"]):
			suspect_units[done["instrument_id"]] = record["day"]
			redo.append(done["instrument_id"])
	if redo.is_empty():
		return
	_lost_robot_work[sensor_id] = redo
	if not _cards_running:
		_post_lost_robot_work()
	robots_changed.emit()


## One line for all of them: the robots may calibrate each other's sensors in one go.
func _post_lost_robot_work() -> void:
	if _lost_robot_work.is_empty():
		return
	var sensor_ids: Array[String] = _lost_robot_work.keys()
	var redo: Array[String] = []
	for id: String in sensor_ids:
		redo.append_array(_lost_robot_work[id])
	_lost_robot_work.clear()
	post_phone(RecoveryChain.line("lost_robot" if sensor_ids.size() == 1 else "lost_robots") % [_first_names(sensor_ids), _first_names(redo)])


## "Tire gauge, Dome pressure, Steering, Soil probe and 7 more" [PLACEHOLDER].
func _first_names(ids: Array[String], most: int = 4) -> String:
	var text: String = ", ".join(ids.slice(0, most).map(func(id: String) -> String: return instrument_name(id)))
	return text if ids.size() <= most else "%s and %s more" % [text, SP811.integer(ids.size() - most)]


## Reverse traceability (section 1.6). `standard_error` is the standard's as-found
## error. Every traceable calibration made with it from `since_day` on is
## re-judged with its as-found corrected by that error; it becomes suspect
## only if the result changes (impact threshold). A suspect calibration of
## another standard cascades to that standard's own calibrations. Returns
## the records flagged, cascade included.
## `certificate` limits it to work done while the standard was on that
## certificate ("" = any); the cascade uses it.
func recall(standard_id: String, standard_error: float, since_day: int, certificate: String = "") -> Array[Dictionary]:
	var flagged: Array[Dictionary] = []
	var today: int = GameClock.get_day_index()
	for record: Dictionary in cal_log:
		if not _is_judgeable_cal_record(record):
			continue
		if record.get("standard_id", "") != standard_id or record.get("suspect", false):
			continue
		if int(record["day"]) < since_day or not record.get("traceable", false):
			continue
		if certificate != "" and record.get("standard_certificate", "") != certificate:
			continue
		# The standard's error in the unit's own quantity (section 1.5).
		var instrument: DriftingSensor = get_sensor(record["instrument_id"])
		var carried: float = standard_error * _sensitivity_to(instrument, standard_id)
		var corrected: float = float(record["as_found"]) + carried
		var rejudged: String = CalUncertainty.classify(corrected, record["mpe"], record["acceptance_limit"])
		if rejudged == record["result"]:
			# A standard still passing can carry an error that a unit with a
			# large sensitivity downstream cannot absorb: keep cascading.
			if instrument and instrument.role == "standard":
				flagged.append_array(recall(record["instrument_id"], carried, int(record["day"]), record.get("certificate", "")))
			continue
		record["suspect"] = true
		record["suspect_result"] = rejudged
		record["recalled_by"] = standard_id
		flagged.append(record)
		if instrument and instrument.role == "standard":
			flagged.append_array(recall(record["instrument_id"], carried, int(record["day"]), record.get("certificate", "")))
			# Suspect itself only while that certificate is its latest.
			if record.get("certificate", "") != "" and record["certificate"] == certificates.get(record["instrument_id"], {}).get("id", ""):
				suspect_units[record["instrument_id"]] = today
		elif is_same(_last_traceable_record(record["instrument_id"]), record):
			# A later good calibration already superseded an older suspect one.
			suspect_units[record["instrument_id"]] = today
	return flagged


## Traceability of an instrument's readings right now (section 1.7), for the
## bench and the audit. { "traceable": bool, "text": String }; text reads like
## "Steering <- PX-1 rotary table (OIRM-0001, day 3) <- OIRM" or says where it breaks.
func traceability_chain(instrument_id: String) -> Dictionary:
	var sensor: DriftingSensor = get_sensor(instrument_id)
	if sensor == null:
		return { "traceable": false, "text": "%s: unknown instrument" % instrument_id }
	var today: int = GameClock.get_day_index()
	var name: String = instrument_name(instrument_id)
	if sensor.role == "standard":
		if at_oirm.has(instrument_id):
			return { "traceable": false, "text": "%s: at OIRM until day %d" % [name, at_oirm[instrument_id]] }
		var cert: Dictionary = certificates.get(instrument_id, {})
		if cert.is_empty():
			return { "traceable": false, "text": "%s: no certificate" % name }
		if sensor.relay_disciplined and standard_problem(instrument_id) == "":
			return { "traceable": true, "text": "%s <- %s <- %s" % [name, "relay lock" if is_relay_locked(instrument_id)
				else "holdover (good to day %d)" % sensor.cal_due_day,
				INTRINSIC_CHAIN_ROOT if intrinsic_standard else "OIRM time"] }
		if sensor.is_overdue(today):
			return { "traceable": false, "text": "%s <- %s %s" % [name, cert["id"], DriftingSensor.overdue_text(sensor.cal_due_day)] }
		if suspect_units.has(instrument_id):
			return { "traceable": false, "text": "%s <- %s: SUSPECT, recalled day %d" % [name, cert["id"], suspect_units[instrument_id]] }
		if _untraceable_since_cal.has(instrument_id):
			return { "traceable": false, "text": "%s <- %s: adjusted since without a traceable standard" % [name, cert["id"]] }
		var root: String = INTRINSIC_CHAIN_ROOT if intrinsic_standard else "OIRM"
		if cert.has("reference_id"):
			return { "traceable": true, "text": "%s <- %s (due day %d) <- %s (%s) <- %s" % [name, cert["id"], cert["due_day"],
				instrument_name(cert["reference_id"]), cert["reference_certificate"], root] }
		# A maker's certificate traces through the maker's own lab to OIRM.
		var via: String = "" if str(cert.get("issuer", "OIRM")) == "OIRM" else " <- " + str(cert["issuer"])
		return { "traceable": true, "text": "%s <- %s (due day %d)%s <- %s" % [name, cert["id"], cert["due_day"], via, root] }
	var record: Dictionary = _last_traceable_record(instrument_id)
	if record.is_empty():
		return { "traceable": false, "text": "%s: no traceable calibration on record" % name }
	var standard_name: String = instrument_name(record["standard_id"])
	var link: String = "%s <- %s (%s, day %d)" % [name, standard_name, record.get("standard_certificate", "?"), record["day"]]
	if suspect_units.has(instrument_id):
		return { "traceable": false, "text": "%s: SUSPECT, recalled day %d" % [link, suspect_units[instrument_id]] }
	if _untraceable_since_cal.has(instrument_id):
		return { "traceable": false, "text": "%s: adjusted since without a traceable standard" % link }
	if sensor.is_overdue(today):
		return { "traceable": false, "text": "%s: %s" % [link, sensor.overdue_words(today)] }
	return { "traceable": true, "text": link + " <- " + (INTRINSIC_CHAIN_ROOT if intrinsic_standard else "OIRM") }


## Whether a cal_log entry is whole enough to judge. A partial one is skipped,
## not the ones around it.
static func _is_judgeable_cal_record(record: Dictionary) -> bool:
	return _has_fields(record, ["standard_id", "instrument_id", "result"], ["day", "as_found", "mpe", "acceptance_limit"]) \
			and _optional_fields(record, ["certificate", "standard_certificate"], []) \
			and record.get("traceable", false) is bool and record.get("suspect", false) is bool


func _last_traceable_record(instrument_id: String) -> Dictionary:
	for i: int in range(cal_log.size() - 1, -1, -1):
		var record: Dictionary = cal_log[i]
		if _is_judgeable_cal_record(record) and record["instrument_id"] == instrument_id and record.get("traceable", false):
			return record
	return {}


# --- Ore and Bram ----------------------------------------------------------------

## The fissures in scenes/main_farm.tscn. Any other name would be ore for nothing.
const FISSURES: Array[StringName] = [&"FissureA", &"FissureB", &"FissureC", &"FissureD",
	&"FissureE", &"FissureF", &"FissureG", &"FissureH"]


## A mined fissure regrows `fissure_regrow_days` mornings later.
func is_fissure_available(fissure_id: StringName) -> bool:
	if not mined_fissures.has(fissure_id):
		return true
	var regrow: int = int(DataManager.get_number(ITEMS_TABLE, "crystal_ore/fissure_regrow_days", 1.0))
	return GameClock.get_day_index() >= int(mined_fissures[fissure_id]) + regrow


## How many fissures can be mined now.
func open_fissures() -> int:
	var open: int = 0
	for fissure: StringName in FISSURES:
		if is_fissure_available(fissure):
			open += 1
	return open


func mine_fissure(fissure_id: StringName, player_id: String = "") -> bool:
	if not fissure_id in FISSURES or not is_fissure_available(fissure_id):
		return false
	mined_fissures[fissure_id] = GameClock.get_day_index()
	crystal_ore += 1
	_award_xp("mine_fissure", player_id)
	ore_changed.emit(crystal_ore)
	fissures_changed.emit()
	_wear_own_rover(player_id, MechRules.DIG_WEAR)
	return true


## The boulders in scenes/main_farm.tscn.
const BOULDERS: Array[StringName] = [&"RockA", &"RockB", &"RockC", &"RockD"]
## Hits that break a boulder [PLACEHOLDER].
const BOULDER_HITS: int = 5


func is_boulder_broken(boulder_id: StringName) -> bool:
	return boulder_hits.get(boulder_id, 0) >= BOULDER_HITS


## Returns how often it has now been hit, or 0 if it can't be. A broken one stays
## broken. It costs nothing, and the hit that breaks it gives stone.
@warning_ignore("unused_parameter")
func hit_boulder(boulder_id: StringName, player_id: String = "") -> int:
	if not boulder_id in BOULDERS or is_boulder_broken(boulder_id):
		return 0
	boulder_hits[boulder_id] = boulder_hits.get(boulder_id, 0) + 1
	boulders_changed.emit()
	if is_boulder_broken(boulder_id):
		stone = mini(stone + StonePieces.PER_BOULDER, StonePieces.MAX_STONE)
		stone_changed.emit()
	return boulder_hits[boulder_id]


func treads_ore_cost() -> int:
	return int(DataManager.get_number(ITEMS_TABLE, "wide_treads/ore_cost", 6.0))


## Bram's trade. Returns "" on success, or the reason it can't happen.
func buy_wide_treads() -> String:
	if has_wide_treads:
		return "Already running wide treads."
	var cost: int = treads_ore_cost()
	if crystal_ore < cost:
		return "Needs %d crystal ore; carrying %d." % [cost, crystal_ore]
	crystal_ore -= cost
	has_wide_treads = true
	var mult: float = DataManager.get_number(ITEMS_TABLE, "wide_treads/usage_drift_multiplier", 0.5)
	steering.usage_drift_rate *= mult
	ore_changed.emit(crystal_ore)
	upgrades_changed.emit()
	post_phone("BRAM: Treads are on. Steering drift per meter is down %d %%. Don't till any boulders." % roundi((1.0 - mult) * 100.0))
	return ""


## Meters driven also wear the tire gauge, once it is in service.
func add_tire_usage(meters: float) -> void:
	if is_in_service(TIRE_ID):
		_wear_by_distance(TIRE_ID, meters)


## Metres on a gauge that is also due by distance. The phone says it once, as they run out.
func _wear_by_distance(instrument_id: String, meters: float) -> void:
	var sensor: DriftingSensor = get_sensor(instrument_id)
	var held: bool = not sensor.is_past_distance()
	sensor.add_usage(meters)
	if held and sensor.is_past_distance():
		if not is_tagged(instrument_id):
			post_phone("LAB: %s, %s m since its last calibration. It is OVERDUE from here on." % [ # [PLACEHOLDER]
				instrument_name(instrument_id), SP811.integer(roundi(sensor.distance_limit()))])
		_note_exposure(false, GameClock.get_day_index())


## Metres each driver has driven toward their next Driving XP (drive_distance's
## per_m), saved with the farm.
var _drive_m_left: Dictionary = {}


## Metres each walker has covered toward their next Stamina XP.
var _walk_m_left: Dictionary = {}


## Records the horizontal distance a player walked on the host.
func add_walk_distance(meters: float, player_id: String) -> void:
	_award_distance_xp("walk_on_foot", meters, player_id, _walk_m_left)


## Awards whole distance increments and carries the rest to the player's next move.
func _award_distance_xp(source: String, meters: float, player_id: String, remaining: Dictionary) -> void:
	var who: String = _player(player_id)
	if who == MANAGER_ID or not is_finite(meters) or meters <= 0.0:
		return
	var per_m: float = float(DataManager.get_record(SKILLS_TABLE, source, "xp_sources").get("per_m", 0.0))
	if not is_finite(per_m) or per_m <= 0.0:
		return
	var total: float = float(remaining.get(who, 0.0)) + meters
	var whole: int = floori(total / per_m)
	remaining[who] = total - whole * per_m
	if whole > 0:
		_award_xp(source, who, float(whole))


## Driving wears the shared steering encoder, tire gauge and fuel gauge,
## whichever rover drove. The driver's Driving skill spares the encoder
## (or Field Ops, which had it before, if higher).
## Every per_m metres the driver actually drives give Driving XP. `count_driving`
## is false for metres that are not driving: a flood shoving the rover, an ice
## skid's wear. Fast travel and the autopilot never call this.
func add_rover_usage(meters: float, player_id: String = "", rover_id: String = "", count_driving: bool = true) -> void:
	if FarmCommands.guest:
		return  # the host's rover wears the sensors
	if not is_finite(meters) or meters < 0.0:
		return
	# A vent's heat (zone_heat_trip) multiplies the wear that is already there, on the
	# instruments that ride the rover; the wheel nuts' count below is not wear.
	# Only the rover that is in the zone feels it: the field rover, or the farm rover while
	# lent. The farm rover on the farm never does.
	var zone_rover: bool = rover_id == TUNNEL_ROVER or (rover_lent and rover_id == lent_rover())
	# The vent spider's resin around the pack keeps the heat out (wrap_rover_pack).
	var heat: float = ZoneHazards.DRIFT_MULTIPLIER if zone_heat_trip and zone_rover and not pack_wrapped else 1.0
	# The Ice Caves' cold multiplies it the same way, for the driver, once the pack is past the threshold.
	if zone_rover and rover_zone == IceDepth.ZONE:
		heat *= IceDepth.drift_multiplier(cold_of(player_id if player_id != "" else local_player_id))
	var filaments: float = terracotta_usage_multiplier() if zone_rover and rover_zone == TUNNELS_ZONE else 1.0
	drain_rover_battery(rover_id, meters)
	drain_rover_fuel(rover_id, meters, player_id, meters * heat)
	if count_driving:
		_award_distance_xp("drive_distance", meters, player_id, _drive_m_left)
	steering.add_usage(meters * heat * skill_factor("steering_usage", player_id) * filaments)
	add_tire_usage(meters * heat)
	# The wheels that wear are the farm rover's: a field rover's metres are not
	# counted unless it is the farm rover lent to the zone.
	if not (rover_id == TUNNEL_ROVER and not rover_lent):
		var were_due: bool = wheels_due()
		wheel_meters += meters
		if wheels_due() and not were_due:
			post_phone("BRAM: Your wheel nuts are due a re-torque. Bring the rover by my bay when you pass.")
			wheels_changed.emit()
	# Condition is the last workshop write, so the bench hears it after the rest of this tick.
	if count_driving:
		# Each rover wears on its own (slice 380), the shared field rover too.
		MechRules.wear(self, "rover", meters * MechRules.ROVER_WEAR_PER_M, rover_id if rover_id != "" else rover_for(player_id))


## Meters between two wheel services [PLACEHOLDER].
func wheel_service_due_m() -> float:
	return DataManager.get_number(ITEMS_TABLE, "wheel_service/due_m", 1500.0)


## True once the rover has driven that far since its nuts were last torqued. It
## is a reason to visit Bram and nothing more: no wear, drift, speed or price
## reads it, and a rover never stops for it.
func wheels_due() -> bool:
	return wheel_meters >= wheel_service_due_m()


## The service button's words in Bram's bay.
func wheel_service_text() -> String:
	if wheels_due():
		return "RE-TORQUE WHEEL NUTS"
	return "WHEEL NUTS OK: %s m OF %s m" % [SP811.integer(floori(wheel_meters)), SP811.integer(roundi(wheel_service_due_m()))]


## Bram re-torques the rover's five wheel nuts, in star order. Returns "" or why
## not. It costs nothing and changes nothing but the meters counted, the
## player's Robotics XP and the lab's XP; a quest step may count it (the
## `service_wheels` source). Where the rover stands is the screen's to check, as
## for his treads.
## `score` is Torque to Spec's (docs/design/quests_levels_story.md section 7.1;
## MinigameScore.SKIPPED with no game). It is read in one place: the service's
## own XP and the lab's XP for it are times MinigameScore.xp_factor(score),
## which is 1.0 for a skip and a poor try. The meters, when the nuts are next
## due and the rover do not see it.
func service_wheels(player_id: String = "", score: int = MinigameScore.SKIPPED) -> String:
	if rover_is_away(rover_for(player_id)):
		return "The rover is %s. Bram's bay is up on the farm." % rover_place_phrase()
	if not wheels_due():
		return "The wheel nuts are not due: %s m driven of %s m." % [
			SP811.integer(floori(wheel_meters)), SP811.integer(roundi(wheel_service_due_m()))]
	wheel_meters = 0.0
	var xp_scale: float = MinigameScore.xp_factor(score)
	_award_xp("service_wheels", player_id, xp_scale)
	_award_lab_xp("lab_wheels", player_id, xp_scale)
	wheels_changed.emit()
	return ""


# --- Presence (zones doc section 12.2) ----------------------------------------

## Host: a player asks to cross the airlock to `place` (the farm, the dome, or
## the zone where a rover is live). `player_id` is filled in from the connection
## (FarmCommands). Returns "" on accept (recording the player in transit at once,
## so zone-empty checks, 02:00 recall, and rover release count them during the
## fade) or a refusal string.
func use_airlock(place: String, player_id: String = "") -> String:
	var who: String = _player(player_id)
	if who == "":
		return "No player is named."
	if Shuttle.is_away_place(place):
		return Shuttle.text("by_shuttle_text")
	if not ZonePresence.is_place(place):
		return "'%s' is not a place." % place
	if shuttle_trips.has(who) and Shuttle.is_away_place(place_of(who)):
		return Shuttle.text("home_by_console_text")
	var depth: int = 0
	if not place in [ZonePresence.FARM, ZonePresence.DOME]:
		if TunnelRecall.closed(GameClock.elapsed_days):
			return TunnelRecall.text("closed_text")
		if rover_zone != place:
			return AIRLOCK_NO_ROVER
		depth = rover_depth
		if place == PolarDepth.ZONE:
			var gate: String = polar_depth_problem(depth)
			if gate != "":
				return gate
		if place == VallesDepth.ZONE:
			var gate: String = valles_depth_problem(depth)
			if gate != "":
				return gate
	_in_transit[who] = [place, depth]
	return ""


## Where `player_id` is currently in transit to ([place, depth]), or [] if not
## crossing the airlock.
func in_transit_of(player_id: String) -> Array:
	return (_in_transit.get(player_id, []) as Array).duplicate()


## Host: a player says where they are. `player_id` is filled in from the
## connection (FarmCommands), never from the message. Returns "" or why not.
func report_place(place: String, depth: int, player_id: String = "") -> String:
	var here: Array[String] = []
	here.assign(CoopSession.players if not CoopSession.players.is_empty() else [local_player_id])
	var reason: String = ZonePresence.problem(place, depth, player_id, player_id, here)
	if reason != "":
		return reason
	if place == PolarDepth.ZONE and (place_of(player_id) != place or depth > depth_of(player_id)):
		reason = polar_depth_problem(depth)
		if reason != "":
			return reason
	if place == VallesDepth.ZONE and (place_of(player_id) != place or depth > depth_of(player_id)):
		reason = valles_depth_problem(depth)
		if reason != "":
			return reason
	# A moon or a long haul's camp is reached by booking the shuttle, never by a report.
	if Shuttle.is_away_place(place) and str((shuttle_trips.get(player_id, {}) as Dictionary).get("moon", "")) != place:
		return Shuttle.text("not_away_text")
	# The hatch command authorizes belt claim depths before the scene reports. The hub (depth 0)
	# is always allowed: it pauses suit air and gains nothing, and it repairs a lost hatch reply.
	if place == BeltDepth.ZONE and depth != 0 and depth != depth_of(player_id):
		if place_of(player_id) == BeltDepth.ZONE:
			return BeltDepth.step_refusal(depth_of(player_id))
		return Shuttle.text("belt_claim_step")
	# Moon depths: coming in from another zone is only at the hub; inside the zone every depth change
	# (the way back to the hub included) is one hatch at a time.
	if place == MoonDepth.ZONE:
		if place_of(player_id) != MoonDepth.ZONE:
			if depth != 0:
				return Shuttle.text("moon_depth_wrong")
		elif depth != depth_of(player_id) and absi(depth - depth_of(player_id)) != 1:
			return Shuttle.text("moon_depth_step")
		elif depth > depth_of(player_id):
			# The hard gate to the deep ice, host-checked (a guest's report is judged here too).
			var moon_gate: String = MoonDepth.deep_gate_problem(depth, lab_level(), is_lift_repaired(MoonDepth.ZONE, MoonDepth.LIFT_DEPTH))
			if moon_gate != "":
				return moon_gate
	if Shuttle.is_away_place(place) and place != BeltDepth.ZONE and place != MoonDepth.ZONE and depth != 0:
		return Shuttle.text("not_away_text")
	if not Shuttle.is_away_place(place) and shuttle_trips.has(player_id) and Shuttle.is_away_place(place_of(player_id)):
		# No free way home from a camp: the return morning or a paid recovery flight is the way.
		return Shuttle.text("haul_no_report_text" if Shuttle.is_long_haul(place_of(player_id)) else "home_by_console_text")
	var transit: Variant = _in_transit.get(player_id)
	var transit_in_zone: bool = transit is Array and not (transit as Array).is_empty() and str(transit[0]) == rover_zone
	var on_trip: bool = rover_zone != "" and (_trip_players.has(player_id) or transit_in_zone or (player_places.has(player_id) and place_of(player_id) == rover_zone))
	_in_transit.erase(player_id)
	_set_place(player_id, place, depth)
	# Walk areas send no place report. This one is the return to the rover in the hub.
	if place == VallesDepth.ZONE and depth == 0 and not in_elevator(player_id) and _walkers().has_method(&"forget_room"):
		_walkers().forget_room(player_id)
	QuestEngine.landed(self, _player(player_id), place)
	if not FarmCommands.guest and place != ZonePresence.FARM and place != ZonePresence.DOME and _report_is_credible(place, depth):
		# Everyone who arrives (the driver, a passenger, a walk-in) gets the visit and the depth,
		# but only for a place the farm has really opened and a depth the rover has really reached.
		_note_player_visit(_player(player_id), place)
		_note_player_depth(_player(player_id), place, depth)
	if place == ZonePresence.FARM:
		CoopWalkers.heard(player_id)  # a traveller back on foot has spoken: the silence clock starts
		_trip_players.erase(player_id)  # back on the farm: not on the trip
		# The last one off the trip (a guest in the dome after the rescue hour walks to the
		# farm): nobody is left to bring the rover back, so it goes home as for a drop.
		if on_trip and not FarmCommands.guest and _nobody_on_the_trip():
			bring_rover_home()
	else:
		# Down in a zone is not in bed: whoever goes below leaves it, as for any act.
		if place != ZonePresence.DOME:
			if rover_zone != "" and place == rover_zone:
				_trip_players[player_id] = true
			# A guest reporting a rover zone after 02:00 is about to be carried out to bed
			# (or was already rescued today and is finishing a late fade-in): do not wake them
			# from bed before _tick_recall runs.
			if not (player_id != local_player_id and _is_zone_place(place) and TunnelRecall.closed(GameClock.elapsed_days)):
				get_up(player_id)
			# A report after the hour (the clock parked at 05:59:59) is carried out now, not
			# at a tick that never comes.
			_tick_recall()
	return ""


## Host: puts a player at [place, depth], and starts or ends their cold with it.
func _set_place(player_id: String, place: String, depth: int) -> void:
	if place != place_of(player_id):
		_end_visit(player_id)
		_air_stay.erase(player_id)
		if _walkers().has_method(&"forget_room"):
			_walkers().forget_room(player_id)
	var was_place: String = _exposure_place(player_id)
	var dose_carried: bool = _dose_carried.erase(player_id)
	var climbing_out: bool = place == Shuttle.OUTER_MOONS and depth == 0 and place_of(player_id) == MoonDepth.ZONE and depth_of(player_id) >= 1
	_fold_moon_dose(player_id, place, depth)
	player_places[player_id] = [place, depth]
	if _left_below.get(player_id, place) != place:
		_left_below.erase(player_id)
	if player_id == local_player_id and _cold_opened_in != "":
		if place != _cold_opened_in:
			_cold_kept.erase(player_id)  # the farm opened somewhere else: nothing to go on from
			_air_stay.erase(player_id)
		_cold_opened_in = ""
	_track_cold(player_id, was_place)
	SurveyCase.arrived(self, place)  # slice 406: Orin's call
	HutCase.tidy(self)
	if place != MineDepth.ZONE and not FarmCommands.guest and bad_air_until.erase(player_id):
		mine_changed.emit()
	if place == Shuttle.OUTER_MOONS and depth == 0:
		if climbing_out and not FarmCommands.guest:
			badge_dose[player_id] = float((dose_state.get(player_id, DoseRules.fresh(0.0)) as Array)[0])  # the badge's dose, before the shelter clears it
		if not dose_carried:
			_reset_moon_dose(player_id)


## Host: folds `player_id`'s dose to now at the depth they are leaving (DoseRules.fold), and wears a
## pack instrument by what it took, scaled by the shielded bag. Only moves that involve the moon
## depths fold; arriving at depth 1 stamps now so the stale hub stamp never counts.
func _fold_moon_dose(player_id: String, to_place: String, to_depth: int) -> void:
	if FarmCommands.guest:
		return
	var was_depth: int = depth_of(player_id) if place_of(player_id) == MoonDepth.ZONE else 0
	if was_depth < 1 and not (to_place == MoonDepth.ZONE and to_depth >= 1):
		return
	var now: float = GameClock.elapsed_days
	var folded: Dictionary = DoseRules.fold(dose_state.get(player_id, DoseRules.fresh(now)), now, was_depth)
	var state: Array = folded["state"]
	var changed: bool = dose_state.get(player_id) != state
	dose_state[player_id] = state
	_wear_pack_from_dose(player_id, float(folded["taken"]))
	if changed:
		dose_changed.emit()


## Host: the first in-service instrument drifts by `taken` dose's wear, less the shielded bag.
func _wear_pack_from_dose(player_id: String, taken: float) -> void:
	var share: float = DoseRules.wear_from(taken, bag_factor(player_id))
	if share <= 0.0:
		return
	var ids: Array = sensors.keys()
	ids.sort()
	for id: Variant in ids:
		if is_in_service(str(id)):
			(sensors[id] as DriftingSensor).add_wear(share)
			return


## A player's dose now, 0 to DoseRules.LIMIT (the reading at the depth they are at).
func dose_of(player_id: String = "") -> float:
	var who: String = _player(player_id)
	if not dose_state.has(who):
		return 0.0
	var depth: int = depth_of(who) if place_of(who) == MoonDepth.ZONE else 0
	return DoseRules.reading(dose_state[who], GameClock.elapsed_days, depth)


## The shielded hub and camp clear a traveller's dose on the host.
func _reset_moon_dose(player_id: String) -> void:
	if FarmCommands.guest:
		return
	var reset: Array = DoseRules.shelter_reset(GameClock.elapsed_days)
	# Announce whenever the stored state changes (the stamp too: guests copy the whole
	# state through FarmSync on this signal); a repeat at the same instant is quiet.
	if dose_state.get(player_id) != reset:
		dose_state[player_id] = reset
		dose_changed.emit()


## Host: a player's cold stamp follows where they are. Coming into the caves stamps now (and
## replaces any stale stamp), unless they left within the grace: then the cold picks up where
## it was when they left (it pauses outside; Ryan, 2026-11-27), so the stamp moves on by the
## time they were away. Anywhere else has no stamp; leaving keeps it aside for the grace.
## Tells the guests when it changed.
func _track_cold(player_id: String, was_place: String) -> void:
	if FarmCommands.guest:
		return
	var now: float = GameClock.elapsed_days
	var here: String = _exposure_place(player_id)
	var in_caves: bool = _is_cold_place(here)
	var was_in_caves: bool = _is_cold_place(was_place)
	# Straight from one cold zone to the other: the cold is the zone's own, so it starts again.
	var switched: bool = in_caves and was_in_caves and here != was_place
	if was_place == OlympusDepth.ZONE and here != OlympusDepth.ZONE:
		# Leaving Olympus: if heat already hit 100 % before a tick ran, lose the trip's finds;
		# otherwise the player got out in time and those finds are banked.
		if cold_since.has(player_id) and not _olympus_overloaded.has(player_id) \
				and OlympusDepth.heat_is_out(OlympusDepth.heat_used(float(cold_since[player_id]), now)):
			_overload_olympus_player(player_id, GameClock.get_day_index())
		_olympus_trip_finds.erase(player_id)
	if in_caves and (not was_in_caves or not cold_since.has(player_id) or switched):
		var kept: Variant = _cold_kept.get(player_id)
		_cold_kept.erase(player_id)
		# The grace is the zone's own: a stamp kept from the other zone does not carry over.
		var back: bool = kept is Array and not switched and str(kept[2]) == here and _grace_of(here, float(kept[1]), now)
		cold_since[player_id] = now - maxf(float(kept[1]) - float(kept[0]), 0.0) if back else now
		if here == OlympusDepth.ZONE and not back:
			_olympus_overloaded.erase(player_id)
			_olympus_trip_finds.erase(player_id)
		ice_changed.emit()
	elif not in_caves and cold_since.has(player_id):
		_cold_kept[player_id] = [float(cold_since[player_id]), now, was_place]
		cold_since.erase(player_id)
		ice_changed.emit()


## Host (slice 531): a save made in the elevator opens out in the zone, so it needs the stamp stepping
## out now would give. In saves only: a guest's stamp in FarmSync would show air running in the elevator.
func _save_elevator_air(stamps: Dictionary) -> void:
	var who: String = local_player_id
	var zone: String = place_of(who)
	var kept: Variant = _cold_kept.get(who)
	if FarmCommands.guest or not kept is Array or not in_elevator(who):
		return
	var now: float = GameClock.elapsed_days
	if str(kept[2]) == zone and _grace_of(zone, float(kept[1]), now):
		stamps[who] = now - maxf(float(kept[1]) - float(kept[0]), 0.0)


## Host, as a farm opens: the stamp the host's own player was saved with, as _cold_kept holds one
## ([stamp, now, zone]), or []. The save has a stamp only for someone who was down there, so a rover
## that waits below while its player is home gives none. Nor does one of another day, or to come.
func _cold_left_with() -> Array:
	if FarmCommands.guest or not cold_since.has(local_player_id):
		return []
	var zone: String = rover_zone if rover_in_tunnels else ""
	if shuttle_trips.has(local_player_id):
		zone = str(shuttle_trips[local_player_id]["moon"])
	var since: float = cold_since[local_player_id]
	var now: float = GameClock.elapsed_days
	return [since, now, zone] if _is_cold_place(zone) and since <= now and floori(since) == floori(now) else []


## Host, as a farm opens: no time passes while the game is closed, so if the host's first place is the
## zone they were saved in, their cold goes on from where it was (_track_cold), as after a hop out.
## A trip's Olympus finds are not saved, so heat that runs out after this takes nothing back.
func _keep_cold_on_opening(left: Array) -> void:
	_cold_opened_in = ""
	if left.is_empty():
		return
	_cold_kept[local_player_id] = left
	_cold_opened_in = left[2]
	_olympus_overloaded.erase(local_player_id)
	_olympus_trip_finds.erase(local_player_id)


## Host: checks every player currently in the Olympus Mons caves for heat overload (100 %).
## Because take_find() pays rewards immediately (matching all other zones), an overload takes
## back the credits and crystal ore from that trip's finds. The finds stay taken: they are lost
## for the day, not put back to be taken again. Fires at most once per trip (_olympus_overloaded); guests do nothing.
func check_olympus_heat() -> void:
	if FarmCommands.guest:
		return
	var day: int = GameClock.get_day_index()
	var ids: Array = cold_since.keys()
	ids.sort()
	for raw_id: Variant in ids:
		var who: String = str(raw_id)
		if place_of(who) != OlympusDepth.ZONE:
			continue
		if _olympus_overloaded.has(who) or _campers.has(who):  # the camp cools a camper's suit (_warm_cold_campers)
			continue
		if not OlympusDepth.heat_is_out(cold_of(who)):
			continue
		_overload_olympus_player(who, day)


func _overload_olympus_player(who: String, day: int) -> void:
	_olympus_overloaded[who] = true
	var raw_finds: Variant = _olympus_trip_finds.get(who, [])
	_olympus_trip_finds.erase(who)
	if not raw_finds is Array or (raw_finds as Array).is_empty():
		return
	var lost_count: int = 0
	var lost_ore: int = 0
	var lost_credits: int = 0
	for entry: Variant in (raw_finds as Array):
		if not entry is Dictionary:
			continue
		var item: Dictionary = entry as Dictionary
		lost_count += 1
		lost_ore += int(item.get("crystal_ore", 0))
		lost_credits += int(item.get("credits", 0))
	if lost_count == 0:
		return
	if lost_ore > 0:
		var take_ore: int = mini(lost_ore, crystal_ore)
		if take_ore > 0:
			crystal_ore -= take_ore
			ore_changed.emit(crystal_ore)
	if lost_credits > 0:
		var take_cr: int = mini(lost_credits, credits)
		if take_cr > 0:
			add_credits(-take_cr)
	post_phone(OlympusDepth.heat_overload_text(lost_count))


## Host: drops the stamps of everyone who is not in the caves.
func _prune_cold() -> void:
	if FarmCommands.guest:
		return
	var kept: Dictionary = _cold_in_caves()
	if kept.size() != cold_since.size():
		cold_since = kept
		ice_changed.emit()


## Host: whoever slept at the Ice Caves or Polar Caps camp wakes warm, the camp's heater having run
## all night (the cold starts again from the morning), and at the Valles or Olympus camp with a full
## suit: a new trip, so yesterday's Olympus finds are banked [PLACEHOLDER].
func _warm_cold_campers() -> void:
	if FarmCommands.guest:
		return
	var warmed: bool = false
	for who: Variant in _campers:
		if cold_since.has(who) and place_of(str(who)) in [IceDepth.ZONE, PolarDepth.ZONE, VallesDepth.ZONE, OlympusDepth.ZONE]:
			cold_since[who] = GameClock.elapsed_days
			_olympus_overloaded.erase(who)
			_olympus_trip_finds.erase(who)
			warmed = true
	if warmed:
		ice_changed.emit()


## The cold stamps of the players the host has in the caves.
func _cold_in_caves() -> Dictionary:
	if FarmCommands.guest:
		return cold_since.duplicate()
	var kept: Dictionary = {}
	for who: Variant in cold_since:
		if _is_cold_place(_exposure_place(str(who))):
			kept[who] = cold_since[who]
	return kept


## A player's cold in the Ice Caves, 0 to 100 %: 0 for anyone not in them. The host knows who is
## in the caves; a guest reads the stamp the host sent (it has one only while in them).
func cold_of(player_id: String = "") -> float:
	var who: String = player_id if player_id != "" else local_player_id
	if not cold_since.has(who) or (not FarmCommands.guest and not _is_cold_place(_exposure_place(who))):
		return 0.0
	return ZoneExposure.used(place_of(who), float(cold_since[who]), GameClock.elapsed_days)  # cold, thin air or heat: the same stamp


## Where a player is; the farm for one the host has not heard from.
func place_of(player_id: String) -> String:
	return str(player_places.get(player_id, [ZonePresence.DEFAULT_PLACE, 0])[0])


func depth_of(player_id: String) -> int:
	return int(player_places.get(player_id, [ZonePresence.DEFAULT_PLACE, 0])[1])


## The players, in the order of `among`, who are in `place`.
func players_in(place: String, among: Array[String]) -> Array[String]:
	var found: Array[String] = []
	for player_id: String in among:
		if place_of(player_id) == place:
			found.append(player_id)
	return found


## Host: a player left, or dropped.
func forget_place(player_id: String) -> void:
	_end_visit(player_id)
	_last_talk.erase(player_id)
	_last_shift.erase(player_id)
	_air_stay.erase(player_id)
	MarmaladeRun.return_drum(self, rover_for(player_id))
	var was: String = place_of(player_id) if player_places.has(player_id) else ""
	var transit: Variant = _in_transit.get(player_id)
	var transit_place: String = str(transit[0]) if transit is Array and not (transit as Array).is_empty() else ""
	var on_trip: bool = _trip_players.has(player_id)
	# A guest who drops folds their dose to now at the depth they were at (slice 61, belt doc 5.5):
	# once they have no place they read at depth 0, so the time offline is never dosed at a depth rate.
	_fold_moon_dose(player_id, ZonePresence.FARM, 0)
	player_places.erase(player_id)
	_in_transit.erase(player_id)
	_belt_miss_at.erase(player_id)
	if _debris_judged.erase(player_id):
		debris_judged_changed.emit()
	_track_cold(player_id, was)
	if not FarmCommands.guest and bad_air_until.erase(player_id):
		mine_changed.emit()
	_coffee_forget(player_id)
	_campers.erase(player_id)  # a camper who drops is out of bed (CoopBeds drops them too)
	forget_car_bed(player_id)
	_console_arrivals.erase(player_id)
	_trip_players.erase(player_id)
	_left_below.erase(player_id)
	_phobos_wiped.erase(player_id)
	_on_phobos_deck.erase(player_id)
	_deimos_wiped.erase(player_id)
	_on_deimos_deck.erase(player_id)
	# Gone mid-trip: the day trip is over with them, and nothing is charged. The shuttle
	# is not the farm's rover, so nothing is sent home.
	# A long haul is kept: the traveller who drops is still away, and has no free way home by
	# disconnecting (let_in_guest puts them back in the camp).
	if not FarmCommands.guest and shuttle_trips.has(player_id) and not _haul_row_stays(player_id):
		shuttle_trips.erase(player_id)
		badge_dose.erase(player_id)
		shuttle_trips_changed.emit()
	if FarmCommands.guest or rover_zone == "" or not (was == rover_zone or transit_place == rover_zone or on_trip):
		return
	# The last one on the trip dropped (a quit, a lost link, in the zone, in transit to it,
	# or in the dome on the way): nobody is left to bring the rover back, and the host on
	# the farm cannot reach it. It goes home as it does for a rescue, so it is neither
	# stranded nor left with a stale heat trip (zones doc section 12.4) [PLACEHOLDER: home
	# free of charge].
	if _nobody_on_the_trip():
		bring_rover_home()


## A session starting or ending: only this screen's own player is known. A host whose
## session ends with the last one on the trip gone sends the rover home.
func clear_other_places() -> void:
	_clear_visits("" if FarmCommands.guest else local_player_id)
	var mine: Variant = player_places.get(local_player_id)
	var my_transit: Variant = _in_transit.get(local_player_id)
	var others: bool = false
	for who: Variant in player_places:
		others = others or (who != local_player_id and str(player_places[who][0]) == rover_zone)
	for who: Variant in _in_transit:
		others = others or (who != local_player_id and str(_in_transit[who][0]) == rover_zone)
	for who: Variant in _trip_players:
		others = others or who != local_player_id
	player_places.clear()
	_in_transit.clear()
	if not FarmCommands.guest:
		var staying: Dictionary = {}
		for who: Variant in shuttle_trips:
			if who == local_player_id or _haul_row_stays(str(who)):
				staying[who] = shuttle_trips[who]
		if staying.size() != shuttle_trips.size():
			for who: Variant in shuttle_trips:
				if not staying.has(who):
					badge_dose.erase(who)
			shuttle_trips = staying  # a trip of someone who is gone is over
			shuttle_trips_changed.emit()
	if mine != null:
		player_places[local_player_id] = mine
	if my_transit != null:
		_in_transit[local_player_id] = my_transit
	_prune_cold()
	var kept: bool = _trip_players.has(local_player_id)
	_trip_players.clear()
	if kept:
		_trip_players[local_player_id] = true
	if others and not FarmCommands.guest and _nobody_on_the_trip():
		bring_rover_home()


## The rover is below, and nobody is in its zone or on its trip.
func _nobody_on_the_trip() -> bool:
	return rover_zone != "" and _places_in(rover_zone).is_empty() and _trip_players.is_empty()


## Host: the rover below is on today's floor. Check rebuilt hubs on load as well,
## since an older save may park the rover on a blocked cell. A rover whose body is not on floor
## (every corner of its footprint, not just its middle) starts the depth again; one
## that is stays where it is. Never one that someone drives: that is left to the
## next check (`settle_due`, asked again by CoopRovers). A re-park is a new epoch.
## `refresh` asks the screen's rover where it is first (not on a load). Returns true
## if it was moved.
func settle_rover_depth(refresh: bool = true) -> bool:
	var loading_changed_hub: bool = not refresh and rover_depth == 0 and rover_zone in [MineDepth.ZONE, IceDepth.ZONE, AquiferDepth.ZONE]
	if FarmCommands.guest or (rover_depth <= 0 and not loading_changed_hub):
		settle_due = false
		return false
	if refresh:
		SaveGame.saving.emit()
	if CoopRovers.driver(TUNNEL_ROVER) != "":
		settle_due = true
		return false
	settle_due = false
	var map: PackedStringArray = ZoneDepth.grid_for(rover_depth, world_seed, GameClock.get_day_index(), rover_zone, basalt_cleared)
	if rover_transforms.has(TUNNEL_ROVER) and TunnelRock.holds_body_in(map, parked_rover_transform(TUNNEL_ROVER)):
		return false
	rover_transforms[TUNNEL_ROVER] = TUNNEL_START if loading_changed_hub else ZoneDepth.start_transform()
	rover_epoch += 1
	_emit_field_rover_changed()  # the field rover moved: a lease on the farm rover stays
	return true


## Host: the rover goes down a hatch (to the next depth) or up the way up (to the one
## above), for the player who drives it, or for the host or solo player when nobody
## does. `player_id` is filled in from the connection (FarmCommands). Returns "" or why
## not. The rover is in the Lava Tubes and, going down, within reach of the hatch (the
## hub's at depth 0, the trunk's at depths 1 and 2) or, going up, of the way up below
## (today's layout); the depth is one that exists and one step away (depth 3 has no way
## down). The rover then starts at the new depth (down: the start cell; up: beside the
## hatch it comes up by), and every screen rebuilds the tunnels from rover_depth.
func change_depth(target_depth: int, player_id: String = "") -> String:
	var reason: String = _rover_trip_problem(player_id)
	if reason != "":
		return reason
	var aquifer: bool = rover_zone == AquiferDepth.ZONE
	var mine: bool = rover_zone == MineDepth.ZONE
	var ice: bool = rover_zone == IceDepth.ZONE
	var valles: bool = rover_zone == VallesDepth.ZONE
	var olympus: bool = rover_zone == OlympusDepth.ZONE
	var polar: bool = rover_zone == PolarDepth.ZONE
	if target_depth < 0 or target_depth > ZoneDepth.max_depth_of(rover_zone) or absi(target_depth - rover_depth) != 1:
		return "There is no way there from here."
	var going_down: bool = target_depth > rover_depth
	if ice:
		if going_down:  # the way up is never gated
			reason = ice_depth_problem(target_depth)
	elif polar:
		if going_down:
			reason = polar_depth_problem(target_depth)
	elif valles:
		if going_down:
			reason = valles_depth_problem(target_depth)
	elif ZoneDepth.is_deep(target_depth):
		reason = deep_problem(rover_zone)
	if reason != "":
		return reason
	var hub_hatch: Vector3 = AquiferDepth.hatch_position() if aquifer else (MineDepth.hatch_position() if mine else (IceDepth.hatch_position() if ice else (VallesDepth.hatch_position() if valles else (OlympusDepth.hatch_position() if olympus else (PolarDepth.hatch_position() if polar else ZoneDepth.descent_position(0, rover_zone))))))
	var down_at: Vector3 = hub_hatch if rover_depth == 0 else ZoneDepth.descent_position(rover_depth, rover_zone)
	var there: Vector3 = down_at if going_down else ZoneDepth.ascent_position()
	reason = _rover_reach_problem(there, rover_zone)
	if reason != "":
		return reason
	var pose: Transform3D = ZoneDepth.arrival_pose(target_depth, going_down, false, rover_zone)
	if (aquifer or mine or ice or valles or olympus or polar) and not going_down and target_depth == 0:
		pose = Transform3D(Basis.IDENTITY, hub_hatch + Vector3(0.0, 0.05, TunnelRock.CELL_M))  # beside the Aquifer's or Mine's hatch
	_move_rover_to(target_depth, pose)
	_note_zone_depth(rover_zone, target_depth, player_id)
	if going_down and rover_zone == TUNNELS_ZONE and not FarmCommands.guest:
		_apply_basalt_knock(target_depth, player_id)
	return ""


## Host: first time each day each player's rover goes DOWN into a deep Lava depth whose
## loose basalt is not cleared today, steering takes a knock (BASALT_KNOCK_M [PLACEHOLDER]).
func _apply_basalt_knock(depth: int, player_id: String) -> void:
	if depth < ZoneDepth.FIRST_DEEP:
		return
	var day: int = GameClock.get_day_index()
	basalt_cleared = ZoneDepth.prune(basalt_cleared, day)
	basalt_knocked = ZoneDepth.prune(basalt_knocked, day)
	if ZoneDepth.basalt_cleared_today(basalt_cleared, day, depth):
		return
	var today: Dictionary = ZoneDepth.layout(world_seed, TUNNELS_ZONE, depth, day, false)  # uncleared on purpose: cleared returned above
	if (today.get("fall", {}) as Dictionary).is_empty():
		return
	var who: String = _player(player_id)
	if ZoneDepth.basalt_knocked_today(basalt_knocked, day, depth, who):
		return
	basalt_knocked = ZoneDepth.with_taken(basalt_knocked, ZoneDepth.ZONE, day, ZoneDepth.basalt_knock_id(depth, who))
	if steering != null:
		steering.add_usage(ZoneDepth.BASALT_KNOCK_M)
	var alone: bool = who == local_player_id and CoopSession.players.size() <= 1
	post_phone(ZoneDepth.basalt_knock_line("" if alone else CoopUI.player_name(who, self)))  # friends read it too: to them "your" is wrong
	lava_changed.emit()


## A loaded farm whose rover is below depth 3 of the Lava Tubes, the Flooded Aquifer or the
## Colony Mine while the way there is shut (an old or edited save: the lab level is low, the
## pump is gone, or the lift at depth 3 is broken) has it back up at depth 3's start: it loads, but the deep
## floors stay out of reach until the gate is met [PLACEHOLDER]. The Ice Caves, Valles Marineris and Polar Caps lab gates hold the rover above their deep floors.
func _hold_deep_rover() -> void:
	var lab_hold_depth: int = 0
	if rover_zone == IceDepth.ZONE and rover_depth >= IceDepth.DEEP_DEPTH and ice_deep_problem() != "":
		lab_hold_depth = IceDepth.DEEP_DEPTH - 1
	elif rover_zone == PolarDepth.ZONE and polar_depth_problem(rover_depth) != "":
		lab_hold_depth = PolarDepth.DEEP_DEPTH - 1
	elif rover_zone == VallesDepth.ZONE and valles_depth_problem(rover_depth) != "":
		lab_hold_depth = VallesDepth.DEEP_DEPTH - 1
	if lab_hold_depth > 0:
		rover_depth = lab_hold_depth
		rover_transforms[TUNNEL_ROVER] = ZoneDepth.start_transform()
		rover_epoch += 1
		return
	if not ZoneDepth.is_deep(rover_depth) or deep_problem(rover_zone) == "":
		return
	rover_depth = ZoneDepth.FIRST_DEEP - 1
	rover_transforms[TUNNEL_ROVER] = ZoneDepth.start_transform()  # always a valid pose, even under a live drive lease
	rover_epoch += 1


## "" if the farm may go below depth 3 of `zone`, or what is missing in plain words (a zone
## with no deep depths has no gate).
func deep_problem(zone: String) -> String:
	if zone == TUNNELS_ZONE:
		return lava_deep_problem()
	if zone == AquiferDepth.ZONE:
		return aquifer_deep_problem()
	if zone == MineDepth.ZONE:
		return mine_deep_problem()
	if zone == IceDepth.ZONE:
		return ice_depth_problem(ZoneDepth.FIRST_DEEP)
	return ""


## "" if the farm may go below depth 3 of the Flooded Aquifer, or what is missing in plain
## words: the lab level of the gate row AquiferDepth.DEEP_GATE, the farm's pump, and the lift
## at depth 3 repaired. Nothing is charged by asking.
func aquifer_deep_problem() -> String:
	var missing: PackedStringArray = []
	var level: String = lab_gate_problem(AquiferDepth.DEEP_GATE, "Depth 4 and below")
	if level != "":
		missing.append(level)
	if not pump_owned:
		missing.append("The farm has no pump.")
	if not is_lift_repaired(AquiferDepth.ZONE, ZoneDepth.LIFT_EVERY):
		missing.append("The lift at depth %d is not repaired." % ZoneDepth.LIFT_EVERY)
	if missing.is_empty():
		return ""
	return "The way below depth %d is shut. %s" % [ZoneDepth.FIRST_DEEP - 1, " ".join(missing)]


## "" if the farm may go below depth 3 of the Colony Mine, or what is missing in plain words:
## the lab level of the gate row MineDepth.DEEP_GATE and the lift at depth 3 repaired.
## Nothing is charged by asking.
func mine_deep_problem() -> String:
	var missing: PackedStringArray = []
	var level: String = lab_gate_problem(MineDepth.DEEP_GATE, "Depth 4 and below")
	if level != "":
		missing.append(level)
	if not is_lift_repaired(MineDepth.ZONE, ZoneDepth.LIFT_EVERY):
		missing.append("The lift at depth %d is not repaired." % ZoneDepth.LIFT_EVERY)
	if missing.is_empty():
		return ""
	return "The way below depth %d is shut. %s" % [ZoneDepth.FIRST_DEEP - 1, " ".join(missing)]


## "" if the farm may go below depth 3 of the Lava Tubes, or what is missing in plain
## words: the lab level of the gate row ZoneDepth.DEEP_GATE and the lift at depth 3 repaired.
func lava_deep_problem() -> String:
	var missing: PackedStringArray = []
	var level: String = lab_gate_problem(ZoneDepth.DEEP_GATE, "Depth 4 and below")
	if level != "":
		missing.append(level)
	if not is_lift_repaired(TUNNELS_ZONE, ZoneDepth.LIFT_EVERY):
		missing.append("The lift at depth %d is not repaired." % ZoneDepth.LIFT_EVERY)
	if missing.is_empty():
		return ""
	return "The way below depth %d is shut. %s" % [ZoneDepth.FIRST_DEEP - 1, " ".join(missing)]


## Host: the checks every move of the rover between depths has to pass: it is in the
## Lava Tubes, and `player_id` may take it. Nobody holds the lease (it ends half a
## second after the rover stops): the host and solo player, or a player who is in the
## tunnels at the rover's depth; or, while someone drives, that player. Returns "" or why.
func _rover_trip_problem(player_id: String) -> String:
	if not rover_zone in [TUNNELS_ZONE, AquiferDepth.ZONE, MineDepth.ZONE, IceDepth.ZONE, VallesDepth.ZONE, OlympusDepth.ZONE, PolarDepth.ZONE]:
		return "The rover is not in a zone."
	var driver: String = CoopRovers.driver(TUNNEL_ROVER)
	if driver == "":
		var here: bool = place_of(player_id) == rover_zone and depth_of(player_id) == rover_depth
		if not player_id in ["", local_player_id] and not here:
			return "Only someone with the rover can take it up or down."
	elif driver != player_id:
		return "Someone else is driving the rover."
	return ""


## Host: why the tunnel rover is not within reach of `there` (where the rover is now:
## what a guest's driver told, this screen's own live rover, or the kept pose), or "".
## No SaveGame.saving here: it would make a screen whose rover has not caught up yet
## overwrite the pose a guest has driven to.
## `want` is the zone the move is for; only change_depth passes the Aquifer.
func _rover_reach_problem(there: Vector3, want: String = TUNNELS_ZONE) -> String:
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	return ZoneDepth.reach_problem(there, rover_zone, at != null, at if at != null else Vector3.ZERO, want)


## Host: puts the rover at `target_depth` at `pose` and tells everyone.
func _move_rover_to(target_depth: int, pose: Transform3D) -> void:
	rover_depth = target_depth
	rover_transforms[TUNNEL_ROVER] = pose
	rover_epoch += 1
	_note_depth(rover_zone, target_depth)
	_emit_field_rover_changed()


## The deepest depth reached in `zone` grows to `depth` if it is deeper than before.
func _note_depth(zone: String, depth: int) -> void:
	if zone == "" or depth <= int(deepest_depth.get(zone, 0)):
		return
	deepest_depth[zone] = depth
	lifts_changed.emit()


## True if the farm has really been to `place` (and to `depth` in it), so a report may be credited
## to quests. A shuttle place was already judged by the trip checks in report_place. Anywhere else
## the zone must be in `zones_unlocked` and `depth` no deeper than `deepest_depth` (set by the rover).
func _report_is_credible(place: String, depth: int) -> bool:
	if Shuttle.is_away_place(place):
		return true
	return zones_unlocked.has(place) and depth <= int(deepest_depth.get(place, 0))


## Records a player's deepest depth in `zone` in `action_counts` (no XP, already saved/synced).
func _note_player_depth(who: String, zone: String, depth: int) -> void:
	if who == "" or who == MANAGER_ID or zone == "" or depth <= 0:
		return
	var counts: Dictionary = action_counts.get_or_add(who, {}) as Dictionary
	var entry: Dictionary = counts.get_or_add(DEPTH_PREFIX + zone, { "count": 0, "xp": 0 })
	if depth > int(entry["count"]):
		entry["count"] = depth


## Records `depth` for `acting_player` only. The rover's depth moves no one else: a passenger
## is credited when their own report_place arrives at that depth.
func _note_zone_depth(zone: String, depth: int, acting_player: String = "") -> void:
	if zone == "" or depth <= 0:
		return
	_note_player_depth(_player(acting_player), zone, depth)


## Records a first visit to `zone` (a ZoneData zone) for `who`, once; no XP.
func _note_player_visit(who: String, zone: String) -> void:
	if who == "" or who == MANAGER_ID or zone == "" or not ZoneData.has_zone(StringName(zone)):
		return
	if action_count(REACHED_PREFIX + zone, who) <= 0:
		_count_quest_action(who, REACHED_PREFIX + zone)


## True if the lift at `depth` of `zone` has been repaired.
func is_lift_repaired(zone: String, depth: int) -> bool:
	var depths: Variant = lifts_repaired.get(zone, [])
	return depths is Array and depth in (depths as Array)


## The deepest repaired lift of `zone` (the one the hub's lift goes to), or 0 if none.
func repaired_lift_depth(zone: String) -> int:
	var best: int = 0
	for depth: int in ZoneDepth.lift_depths():
		if is_lift_repaired(zone, depth):
			best = maxi(best, depth)
	return best


## Host: the farm's players fix the broken lift where the rover is: one time, for the
## whole farm, for good. `player_id` is filled in from the connection. Returns "" or why
## not. The player is in the Lava Tubes at a depth with a lift, the rover is there and
## within reach of the lift, the lift is not repaired yet, and the shared wallet and
## stock hold the cost (ZoneDepth.lift_cost: more at the deep lift, taken once).
func repair_lift(player_id: String = "") -> String:
	if player_id != "" and place_of(player_id) == BeltDepth.ZONE:
		return _repair_belt_station(player_id)  # the belt's lift is its tether station
	if player_id != "" and place_of(player_id) == MoonDepth.ZONE:
		return _repair_moon_lift(player_id)  # the moons' lift is at depth 3
	var depth: int = depth_of(player_id) if player_id != "" else rover_depth
	var zone: String = rover_zone if rover_zone in [TUNNELS_ZONE, AquiferDepth.ZONE, MineDepth.ZONE, IceDepth.ZONE] else TUNNELS_ZONE
	if player_id != "" and place_of(player_id) != zone:
		if zone == MineDepth.ZONE:
			return "The lift is below the Colony Mine."
		if zone == IceDepth.ZONE:
			return "The lift is below the Ice Caves."
		return "The lift is below the Lava Tubes." if zone == TUNNELS_ZONE else "The lift is below the Flooded Aquifer."
	if not ZoneDepth.is_lift_depth(depth, zone) or rover_zone != zone or rover_depth != depth:
		return "There is no lift to repair here."
	if is_lift_repaired(zone, depth):
		return "The lift is repaired already."
	var reason: String = ice_depth_problem(depth) if zone == IceDepth.ZONE else (deep_problem(zone) if ZoneDepth.is_deep(depth) else "")
	if reason != "":
		return reason
	reason = _rover_reach_problem(ZoneDepth.lift_position(depth), zone)
	if reason != "":
		return reason
	var cost: Vector2i = ZoneDepth.lift_cost(depth)
	if credits < cost.x or crystal_ore < cost.y:
		return ZoneDepth.repair_cost_text(depth) + " The farm does not have it yet."
	add_credits(-cost.x)
	crystal_ore -= cost.y
	ore_changed.emit(crystal_ore)
	var depths: Array = (lifts_repaired.get(zone, []) as Array).duplicate()
	depths.append(depth)
	lifts_repaired[zone] = depths
	lifts_changed.emit()
	post_phone("LIFT: repaired for good (depth %d). The hub's lift now comes here." % depth)
	return ""


## Host: the rover (and whoever is in the tunnels) takes the lift: from the hub down
## to the deepest repaired lift's entrance, or from a depth with a repaired lift up
## to the hub. Free once repaired. Same checks as change_depth (`_rover_trip_problem`),
## then the rover is within reach of the lift it takes. `target_depth` is where the
## screen means to go: a request that was raced by another move (the lift would take the
## rover somewhere else now) is refused rather than undone. Returns "" or why not.
func use_lift(target_depth: int, player_id: String = "") -> String:
	var reason: String = _rover_trip_problem(player_id)
	if reason != "":
		return reason
	if not rover_zone in [TUNNELS_ZONE, AquiferDepth.ZONE, MineDepth.ZONE, IceDepth.ZONE]:
		return "There is no lift here."
	if rover_zone == IceDepth.ZONE and rover_depth == 0:  # the way down is gated; the way up never is
		reason = ice_depth_problem(ZoneDepth.LIFT_EVERY)
		if reason != "":
			return reason
	var target: int = 0
	if rover_depth == 0:
		target = repaired_lift_depth(rover_zone)
		if target == 0:
			return "The lift is broken. Repair it from its far end first."
	elif not ZoneDepth.is_lift_depth(rover_depth, rover_zone):
		return "There is no lift here."
	elif not is_lift_repaired(rover_zone, rover_depth):
		return "The lift is broken."
	if target != target_depth:
		return "The rover has moved: look again."
	if ZoneDepth.is_deep(target):
		reason = deep_problem(rover_zone)
		if reason != "":
			return reason
	reason = _rover_reach_problem(ZoneDepth.lift_position(rover_depth), rover_zone)
	if reason != "":
		return reason
	var going_down: bool = target > rover_depth
	_move_rover_to(target, ZoneDepth.arrival_pose(target, target > 0, true))
	_note_zone_depth(rover_zone, target, player_id)
	if going_down and rover_zone == TUNNELS_ZONE and not FarmCommands.guest:
		_apply_basalt_knock(target, player_id)
	return ""


## The id of the rover the farm's real entrance deals with for `player_id`: the
## farm rover they would lend, or, while a farm rover is lent to a zone, the one it
## is in there. (A field rover that someone fast-travelled to is TUNNEL_ROVER, and
## the farm does not deal with it.)
func rover_here(player_id: String = "") -> String:
	return TUNNEL_ROVER if rover_lent else lender_rover_of(player_id)


## The farm rover `player_id` takes in by a zone's mouth: their own. A player the
## farm knows no rover of (an older farm, a guest before per-player rovers) has
## the host's ROVER, as before.
func lender_rover_of(player_id: String = "") -> String:
	var mine: String = rover_for(player_id)
	if mine == ROVER or rover_owners.has(mine) or rover_transforms.has(mine):
		return mine
	return ROVER


## The farm rover in a zone while one is lent (ROVER for an older farm), else "".
func lent_rover() -> String:
	if not rover_lent:
		return ""
	return rover_lent_from if rover_lent_from != "" else ROVER


## An older save (no unlock list) that shows any sign of the Lava Tubes having been
## visited: the rover is out, a field rover's pose was kept (the old way home kept
## it), something was found or a beacon placed there.
func _has_been_to_tunnels(data: Dictionary) -> bool:
	if rover_lent or rover_zone != "":
		return true
	var poses: Variant = data.get("rover_transforms", {})
	if poses is Dictionary and (poses as Dictionary).has(TUNNEL_ROVER):
		return true
	var taken: Variant = data.get("finds_taken", {})
	if taken is Dictionary and (taken as Dictionary).has(ZoneDepth.ZONE):
		return true
	var beacons: Variant = data.get("beacons_placed", [])
	if beacons is Array and not (beacons as Array).is_empty():
		return true
	# A trip that ended in a rescue left its phone lines (the rover pose was erased).
	var log: Variant = data.get("phone_log", [])
	if log is Array:
		var marks: Array[String] = []
		for key: String in ["rescue_text", "cost_text", "cost_none_text"]:
			marks.append(TunnelRecall.text(key).split("%s")[0])
		for line: Variant in log:
			for mark: String in marks:
				if line is String and mark != "" and (line as String).begins_with(mark):
					return true
	return false


## True if this is the rover's id in the place it is not in: the lent farm rover
## while it is lent, a zone's field rover while no zone is live.
func rover_is_away(rover_id: String) -> bool:
	if rover_id == TUNNEL_ROVER:
		return rover_zone == ""
	return rover_id != "" and rover_id == lent_rover()


## Takes the farm's rover into the tunnels or out, from the pad there (the real
## entrance, which lends it: `rover_lent`). Returns "" or why not. It comes in at
## the mouth and comes out where it went in. While a field rover is live in the
## tunnels (fast_travel) the farm rover cannot go in: there is one rover there.
func move_rover(into_tunnels: bool, player_id: String = "") -> String:
	return _move_rover(TUNNELS_ZONE if into_tunnels or rover_zone == "" else rover_zone, into_tunnels, player_id)


## Host: the same for the Flooded Aquifer's sinkhole (a pad south of the plateau):
## `into` takes the farm's rover down, false brings it home from the Aquifer's hub.
func move_rover_aquifer(into: bool, player_id: String = "") -> String:
	return _move_rover(AquiferDepth.ZONE, into, player_id)


## Host: the same for the Colony Mine's gate (on the plateau road). The gate has to be open
## (Bram's key quest); until then nothing goes in and nothing else happens.
func move_rover_mine(into: bool, player_id: String = "") -> String:
	if into and not mine_gate_open:
		return MineDepth.GATE_SEALED_TEXT
	return _move_rover(MineDepth.ZONE, into, player_id)


## Host: the same for the Ice Caves' ramp at the north edge. No key: below the zone band's first level (zones.json)
## the entrance only warns (main_farm); the rover goes in all the same.
func move_rover_ice(into: bool, player_id: String = "") -> String:
	return _move_rover(IceDepth.ZONE, into, player_id)


## Host: the same for the Valles Marineris canyon road at the east edge. No key (soft gate).
func move_rover_valles(into: bool, player_id: String = "") -> String:
	return _move_rover(VallesDepth.ZONE, into, player_id)


# --- Valles Marineris (zones doc section 11; slice 30) ----------------------------

## Whether leaving a cold zone at `left` is still within that zone's own grace at `now`.
func _grace_of(zone: String, left: float, now: float) -> bool:
	return ZoneExposure.within_grace(zone, left, now)


## Host (slice 531): `move` changes the walk area `player_id` is in; the suit clock follows, since
## the elevator has air of its own inside a place that has none.
func move_through_air(player_id: String, move: Callable) -> void:
	var was_place: String = _exposure_place(player_id)
	move.call()
	_track_cold(player_id, was_place)
	if FarmCommands.guest or not _is_cold_place(was_place) or not in_elevator(player_id) or not _cold_kept.has(player_id):
		return
	var kept: Array = _cold_kept[player_id]
	var now: float = kept[1]
	if not _air_stay.has(player_id):
		_air_stay[player_id] = now
	else:
		# Keep the air used, but date the grace from the first room.
		var first_in: float = _air_stay[player_id]
		_cold_kept[player_id] = [first_in - (now - float(kept[0])), first_in, kept[2]]


func in_elevator(player_id: String) -> bool:
	return ElevatorRooms.has(str((_walkers().in_area.get(player_id, {}) as Dictionary).get("area", "")))


## The pressurized belt hub and the elevator pause suit air. Claims share one air stamp.
func _exposure_place(player_id: String) -> String:
	if in_elevator(player_id):
		return ""
	var place: String = place_of(player_id)
	return "" if (place == BeltDepth.ZONE or place == MoonDepth.ZONE) and depth_of(player_id) == 0 else place


## Thin air and heat share the cold stamp: a place where time in the zone is the clock.
func _is_cold_place(place: String) -> bool:
	return ZoneExposure.is_place(place)


## Host: the first drive to a far site costs rover time [PLACEHOLDER]; later drives and fast
## travel cost nothing. Only the clock moves, and only at the host.
func _charge_first_drive(zone: String) -> void:
	if not ZoneExposure.is_far(zone) or FarmCommands.guest:
		return
	GameClock.advance(ZoneExposure.drive_hours(zone, zones_unlocked.has(zone)) / 24.0)


## True when a first drive would end after the closing hour or past the end of the day
## (the clock must not cross midnight inside a command).
func _first_drive_too_late(zone: String) -> bool:
	if not ZoneExposure.is_far(zone) or zones_unlocked.has(zone):
		return false
	var now: float = GameClock.elapsed_days
	var arrive: float = now + ZoneExposure.drive_hours(zone, false) / 24.0
	return TunnelRecall.closed(arrive) or floori(arrive) != floori(now)


## Host: a sediment core of wall band `band` counts for Layer by Layer when no one on the farm has
## cored that band since the quest opened (it is one set for the whole farm: the quest's counter
## adds every player's, so each band is credited once, to whoever cored it first). Only while the
## quest is open: cores taken before it was accepted, or after it is done, leave no mark.
func _note_valles_band(who: String, band: int) -> void:
	_note_distinct(who, VallesDepth.QUEST_ID, VallesDepth.BAND_MASK, VallesDepth.NEW_BAND, band)


## Host: item number `index` (0 and up) counts once for the farm for the quest `quest_id`: the first
## time anyone credits it while the quest is open, `new_counter` of that player goes up by one and
## `mask_counter` (a bitmask kept per player, read farm-wide) remembers it.
func _note_distinct(who: String, quest_id: String, mask_counter: String, new_counter: String, index: int) -> void:
	if who == MANAGER_ID or index < 0 or not _quest_open(quest_id):
		return
	var bit: int = 1 << index
	for other: Variant in action_counts:
		var other_mask: Variant = (action_counts[other] as Dictionary).get(mask_counter)
		if other_mask is Dictionary and int((other_mask as Dictionary)["count"]) & bit != 0:
			return
	var counts: Dictionary = action_counts.get_or_add(who, {}) as Dictionary
	var mask: Dictionary = counts.get_or_add(mask_counter, { "count": 0, "xp": 0 })
	mask["count"] = int(mask["count"]) | bit
	var fresh: Dictionary = counts.get_or_add(new_counter, { "count": 0, "xp": 0 })
	fresh["count"] = int(fresh["count"]) + 1


## Whether the quest has been accepted and is not done.
func _quest_open(quest_id: String) -> bool:
	var entry: Variant = quest_state.get(quest_id)
	return entry is Dictionary and int((entry as Dictionary).get("done", -1)) < 0


# --- Olympus Mons caves (zones doc section 11; slice 31) --------------------------

## Host: the same for the Olympus Mons caves' climb road at the south edge. No key (soft gate).
func move_rover_olympus(into: bool, player_id: String = "") -> String:
	return _move_rover(OlympusDepth.ZONE, into, player_id)


## Host: the same for the Polar Caps' track at the west edge. No key (soft gate).
func move_rover_polar(into: bool, player_id: String = "") -> String:
	return _move_rover(PolarDepth.ZONE, into, player_id)


## Host: the player leaves a marker where the rover stands on the depth they are on, so the field
## phone can point them back to the skylight there [PLACEHOLDER: one marker per player per depth per
## day]. `player_id` is filled in from the connection. Returns "" or why not.
func place_marker(player_id: String = "") -> String:
	var who: String = _player(player_id)
	var day: int = GameClock.get_day_index()
	if rover_zone != OlympusDepth.ZONE:
		return "The rover is not in the Olympus Mons caves."
	if place_of(who) != OlympusDepth.ZONE or depth_of(who) != rover_depth:
		return "Markers go where the rover is."
	if rover_depth < 1 or rover_depth > OlympusDepth.MAX_DEPTH:
		return "Markers go down in the tube, not in the hall under the skylight."
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)  # honours the told pose and the drive lease
	if at == null:
		return "The rover is not in the Olympus Mons caves."
	olympus_markers = OlympusDepth.prune_markers(olympus_markers, day)
	if OlympusDepth.has_marker(olympus_markers, who, rover_depth, day):
		return OlympusDepth.marker_refused_reply()
	var today: Dictionary = OlympusDepth.layout(world_seed, rover_depth, day)
	var cell: Vector2i = AquiferDepth.cell_in(today["grid"], at)
	olympus_markers = OlympusDepth.with_marker(olympus_markers, who, rover_depth, day, cell)
	_pay_building("marker:%d:%d,%d" % [rover_depth, cell.x, cell.y], who)
	olympus_changed.emit()
	return ""


## Host: a mineral vein sample of vein kind `vein` counts once for the farm for Three Veins, while it is open.
func _note_olympus_vein(who: String, vein: int) -> void:
	_note_distinct(who, OlympusDepth.QUEST_ID, OlympusDepth.VEIN_MASK, OlympusDepth.NEW_VEIN, vein)


## Where a zone's mouth is on the farm.
func _mouth_of(zone: String) -> Vector3:
	if zone == IceDepth.ZONE:
		return ICE_PAD
	if zone == VallesDepth.ZONE:
		return VALLES_PAD
	if zone == OlympusDepth.ZONE:
		return OLYMPUS_PAD
	if zone == PolarDepth.ZONE:
		return POLAR_PAD
	if zone == AquiferDepth.ZONE:
		return AQUIFER_PAD
	if zone == MineDepth.ZONE:
		return MINE_PAD
	return TUNNEL_PAD


## The one trip in or out for a zone with a mouth on the farm (the Lava Tubes' and the
## Aquifer's sinkhole): `zone` is the one the rover goes into, or comes out of.
func _move_rover(zone: String, into_tunnels: bool, player_id: String) -> String:
	if into_tunnels == rover_lent:
		return "The rover is already there."
	if not into_tunnels and rover_zone != zone:
		return "The rover is in another zone."
	if into_tunnels and TunnelRecall.closed(GameClock.elapsed_days):
		return TunnelRecall.text("closed_text")
	if into_tunnels and _first_drive_too_late(zone):
		return ZoneExposure.drive_too_late_text(zone)
	# Players in there on it, or still on the trip (a guest up in the dome): the mouth stays shut.
	if into_tunnels and rover_zone != "" and not (_places_in(rover_zone).is_empty() and _trip_players.is_empty()):
		return FastTravel.text("field_rover_out")
	var who: String = _player(player_id)
	var lender_rover: String = lender_rover_of(who)
	var active_rover: String = rover_here(who)
	if not CoopRovers.driver(active_rover) in ["", player_id]:
		return "Someone else is driving the rover."
	if who != local_player_id:
		# A guest asks from where it is: in at the farm's mouth, out from the hub.
		if into_tunnels and place_of(who) != ZonePresence.FARM:
			return "The rover goes in from the farm."
		if not into_tunnels and (place_of(who) != zone or depth_of(who) != 0):
			return "The way out is from the hub."
	var pad: Vector3 = _mouth_of(zone) if into_tunnels else TUNNEL_EXIT
	var at: Variant = _rover_pose_now(active_rover)  # honours the told pose: no save of this screen's rover over it
	if at == null or (at as Vector3).distance_to(pad) > TUNNEL_PAD_REACH_M:
		return "The rover is not on the pad."
	if not into_tunnels and rover_depth > 0:
		return "The rover must come up first."
	if into_tunnels:
		_console_arrivals.clear()  # a mouth entry starts a trip: the baseline is the mouth's
		if rover_zone != "":
			# Every refusal is behind us. Nobody is with the field rover: it goes, and the mouth is free.
			_release_field_rover()
			_emit_field_rover_changed()
		park_rover(TUNNEL_ROVER, TUNNEL_START)
		rover_epoch += 1  # a new pose: poses in flight from the last trip are old news
		_ore_at_entry = crystal_ore
		if not zones_unlocked.has(zone):
			_charge_first_drive(zone)
			zones_unlocked.append(zone)  # the first real visit opens it to the console
		if zone != "" and who != MANAGER_ID:
			_count_quest_action(who, REACHED_PREFIX + zone)
	rover_zone = zone if into_tunnels else ""
	var riders: Array[String] = []
	if into_tunnels:
		rover_lent_from = lender_rover
	rover_lent = into_tunnels
	if into_tunnels:
		# Said now, not when its screen reports: a drop in the fade still counts as below.
		_in_transit.erase(who)
		_set_place(who, zone, 0)
		_trip_players[who] = true
		if at is Vector3 and rover_transforms.has(lender_rover):
			var kept: Transform3D = rover_transforms[lender_rover]
			kept.origin = at as Vector3
			rover_transforms[lender_rover] = kept
	else:
		riders = _riders_out(zone, who)
		for id: Variant in player_places:
			if str(id) != who and not str(id) in riders and place_of(str(id)) == zone:
				_left_below[str(id)] = zone
		for gone: String in [who] + riders:
			_in_transit.erase(gone)
			_set_place(gone, ZonePresence.FARM, 0)
		_console_arrivals.clear()  # the trip is over
		_trip_players.clear()
		_ore_at_entry = -1  # no trip: a late rescue has nothing to take ore for
		_settle_orphaned_rover()
	var line: String = _crossing_line(zone, into_tunnels)
	if line != "":
		post_phone(line)
	for rider: String in riders:
		post_phone(TunnelRecall.text("rode_out_text") % CoopUI.player_name(rider, self))
	rover_place_changed.emit()
	return ""


## Host: who else rides home when `driver_id` drives the farm's rover out of `zone`: everyone there,
## at whatever depth the host last heard of, as every change of the rover's depth takes them all
## along. Not a player on foot in a crawlspace nor one asleep at the camp: they stay, and get home
## by E or by a free recall (rescue_from_tunnels).
func _riders_out(zone: String, driver_id: String) -> Array[String]:
	var riders: Array[String] = []
	for who: Variant in player_places.keys() + _in_transit.keys():
		var id: String = str(who)
		if id != driver_id and not id in riders and _effective_place(id) == zone and not is_camping(id) and not _walkers().is_in_area(id):
			riders.append(id)
	riders.sort()
	return riders


## The one phone line for the mouth: the zone's name going in, the surface biome
## at the mouth coming out. Underground the surface area check stays silent.
func _crossing_line(zone: String, into_tunnels: bool) -> String:
	var title: String = ""
	if into_tunnels:
		title = str(ZoneData.zone(StringName(zone)).get("name", ""))
	else:
		var mouth: Vector3 = _mouth_of(zone)
		title = BiomeData.display_name(BiomeData.biome_at(Vector2(mouth.x, mouth.z)))
	return "Entering %s." % title if title != "" else ""


# --- Fast travel (zones doc section 8.1, build step 7) ---------------------------

## Host: the player goes from the dome's console to a zone's field rover, in the
## zone. `zone_id` is a zone with a scene; `player_id` is filled in from the
## connection. Returns "" or why not (the screen then changes scene). The farm
## rover stays home. If no zone rover is live, a field rover is put at the zone's
## start; if one is, the player joins it where it is, unless it is left below with
## nobody below (FastTravel.arrival_plan): then it starts again at the hub, as a
## new epoch. Shut after the rescue hour, like the mouth.
func fast_travel(zone_id: String, player_id: String = "") -> String:
	if Shuttle.is_away_place(zone_id):
		return Shuttle.text("by_shuttle_text")  # a moon is reached by the shuttle alone
	if not ZoneData.is_playable(StringName(zone_id)) or not zones_unlocked.has(zone_id):
		return FastTravel.text("no_zone")
	if place_of(player_id) != ZonePresence.DOME:
		return FastTravel.text("console_in_dome")
	if TunnelRecall.closed(GameClock.elapsed_days):
		return TunnelRecall.text("closed_text")
	if rover_zone != "" and rover_zone != zone_id:
		return FastTravel.text("field_rover_out")
	var plan: String = FastTravel.arrival_plan(rover_zone != "", rover_depth, _places_in(zone_id, player_id))
	if plan == FastTravel.START:
		SaveGame.saving.emit()
		rover_transforms[TUNNEL_ROVER] = TUNNEL_START
		rover_zone = zone_id  # the farm rover stays where it is, home
		zone_heat_trip = false  # a new trip, even into the zone the rover already stood in
		_ore_at_entry = -1  # a fast-travel rescue takes credits only [PLACEHOLDER]: the farm's ore is not the zone's
		rover_epoch += 1
	elif plan == FastTravel.RE_PARK:
		if CoopRovers.driver(TUNNEL_ROVER) != "":
			return FastTravel.text("someone_driving")
		rover_depth = 0
		zone_heat_trip = false  # a new trip from the hub
		rover_transforms[TUNNEL_ROVER] = TUNNEL_START
		rover_epoch += 1
	if plan != FastTravel.JOIN and not rover_lent and not FarmCommands.guest and rover_fuel_liters(TUNNEL_ROVER) < FIELD_RESERVE_L:
		_fuel_dips.erase(TUNNEL_ROVER)
		_fuel_clues.erase(TUNNEL_ROVER)
		rover_fuel[TUNNEL_ROVER] = FIELD_RESERVE_L
		fuel_changed.emit()
	_in_transit.erase(player_id)
	_set_place(player_id, zone_id, rover_depth)
	if zone_id != "" and _player(player_id) != MANAGER_ID:
		_count_quest_action(_player(player_id), REACHED_PREFIX + zone_id)
	if rover_depth > 0:
		_note_player_depth(_player(player_id), zone_id, rover_depth)
	_trip_players[player_id] = true
	_console_arrivals[player_id] = true
	if plan != FastTravel.JOIN:
		_emit_field_rover_changed()  # a rover moved; joining moves none, so nobody's lease is lost
	return ""


## Host: the player goes from a zone to the dome, where the console is. The last
## one out of a zone whose field rover is its own (not the farm's, lent) lets it
## go: the next arrival starts one again. `player_id` is filled in from the
## connection. Returns "" or why not.
func leave_zone(player_id: String = "") -> String:
	var zone: String = place_of(player_id)
	if zone == ZonePresence.FARM or zone == ZonePresence.DOME:
		return "You are not in a zone."
	if Shuttle.is_away_place(zone):
		return Shuttle.text("home_by_console_text")  # the way home is the hub's return shuttle
	var leaving: String = _player(player_id)
	if rover_zone == zone and _zone_rover_empty():
		var at_pad: Variant = _rover_pose_now(TUNNEL_ROVER)
		var on_exit_pad: bool = not rover_lent and depth_of(player_id) == 0 and rover_depth == 0 \
				and at_pad != null and (at_pad as Vector3).distance_to(TUNNEL_EXIT) <= TUNNEL_PAD_REACH_M
		if not on_exit_pad:
			# The bill is paid and phoned inside rescue_from_tunnels, which does nothing on a
			# guest copy: only say it worked if the player was really carried out.
			rescue_from_tunnels(leaving)
			if place_of(player_id) == zone:
				return "The tow could not reach you. Try again."
			return ""
	if rover_lent:
		return FastTravel.text("use_the_mouth")  # the farm's rover is out: it comes home by the mouth
	if depth_of(player_id) != 0 or rover_depth != 0:
		return "The way home is from the hub."
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	if at == null or (at as Vector3).distance_to(TUNNEL_EXIT) > TUNNEL_PAD_REACH_M:
		return "The rover is not on the pad."
	_in_transit.erase(player_id)
	_set_place(player_id, ZonePresence.DOME, 0)
	_console_arrivals.erase(player_id)
	_trip_players.erase(player_id)
	if _nobody_on_the_trip():
		_release_field_rover()
		_emit_field_rover_changed()
	return ""


## The leases and poses the pad check reads; the CoopRovers autoload unless a test
## puts its own here.
var rovers_node: Node = null
## The walkers/crew state; the CoopWalkers autoload unless a test puts its own here.
var walkers_node: Node = null


func _walkers() -> Node:
	return walkers_node if walkers_node != null else CoopWalkers


## Where a rover is now, as a position, or null if it has none. Read without a
## side effect (nothing is parked). Someone else's drive wins: with a teammate on the
## farm, the pose the host last accepted or heard (CoopRovers) is the newest word,
## and the host's own controller, which may not have run yet, must not overwrite it.
## Only a rover this player drives (alone, or the host with nobody else driving) is
## asked of its controller, which knows better than the last parking.
func _rover_pose_now(rover_id: String) -> Variant:
	var rovers: Node = rovers_node if rovers_node != null else CoopRovers
	if rovers.together():
		var heard: Variant = rovers.told_pose(rover_id)
		if heard != null:
			return (heard as Transform3D).origin
	if rovers.driver(rover_id) in ["", local_player_id]:
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		for node: Node in tree.get_nodes_in_group(LIVE_ROVER_GROUP) if tree != null else []:
			if node.get("rover_id") == rover_id:
				var live: Variant = node.call("live_transform")
				if live != null:
					return (live as Transform3D).origin
	if not rover_transforms.has(rover_id):
		return null
	return parked_rover_transform(rover_id).origin


## The [place, depth] of everyone the host knows to be in `zone_id`, including
## players in transit to it (and excluding those already in transit out of it).
func _places_in(zone_id: String, except_player: String = "") -> Array:
	var found: Array = []
	var seen: Dictionary = {}
	for who: Variant in _in_transit:
		var id: String = str(who)
		seen[id] = true
		if id != except_player and str(_in_transit[who][0]) == zone_id:
			found.append(_in_transit[who])
	for who: Variant in player_places:
		var id: String = str(who)
		if not seen.has(id) and id != except_player and str(player_places[who][0]) == zone_id:
			found.append(player_places[who])
	return found


## rover_place_changed for the field rover alone: leases of other rovers stay.
func _emit_field_rover_changed() -> void:
	rover_place_scope = TUNNEL_ROVER
	rover_place_changed.emit()
	rover_place_scope = ""


## Where the rover is, in words for a refusal or a prompt: "in the tunnels" for the
## Lava Tubes, else in the zone's own name ("in Polar Ice Caves"): a cave zone is not the tunnels.
func rover_place_phrase() -> String:
	if rover_zone != "" and rover_zone != TUNNELS_ZONE:
		var zone_name: String = str(ZoneData.zone(StringName(rover_zone)).get("name", ""))
		if zone_name != "":
			return "in %s" % zone_name
	return "in the tunnels"


## Host: a field rover (not the farm's) goes away: the zone has none live. Nothing
## of the farm's moves.
func _release_field_rover() -> void:
	rover_transforms.erase(TUNNEL_ROVER)
	rover_zone = ""
	_ore_at_entry = -1
	_console_arrivals.clear()  # the trip is over
	_trip_players.clear()
	if not bad_air_until.is_empty():
		bad_air_until.clear()
		mine_changed.emit()
	rover_epoch += 1


# --- The recall (zones doc section 6.1) ---------------------------------------

## The day the warning, and the rescue, were last given for. Not saved: a farm
## that loads in the tunnels late in the night is warned, or rescued, once more.
var _recall_warned_day: int = 0
## The day each expedition traveller (player -> day) was last warned, and last put to bed or
## flown home, marked only when it happened to them. Not saved, like the tunnels' days.
var _expedition_warned_day: Dictionary = {}
var _expedition_rescued_day: Dictionary = {}
var _recall_rescued_day: int = 0
## The same for each guest (player -> day), for the guests the host sees below.
var _guest_warned_day: Dictionary = {}
var _guest_rescued_day: Dictionary = {}
## What the last rescues cost, said on the phone in the morning.
var _rescue_notes: Array[String] = []
## The crystal ore the farm held when the rover went into the tunnels (-1: not
## known, e.g. a farm that loaded in them). Ore gained since is what a rescue
## can take; the rest of the pile is the farm's and is never touched [ASSUMPTION].
var _ore_at_entry: int = -1
## Host: the players who came to the zone by the console on this trip. Their rescue
## takes credits only [PLACEHOLDER]: the ore baseline is the mouth entrant's. Not saved.
var _console_arrivals: Dictionary = {}
## Host: the players on this trip of the rover below: who took it in by the mouth or the
## console, until they leave the zone or the trip ends. A guest who steps into the dome
## from the tunnels is still on it. Not saved.
var _trip_players: Dictionary = {}
## Host: player -> the zone the farm's rover drove out of without them (_riders_out). Their recall
## is free while no rover is there and until they are anywhere else.
var _left_below: Dictionary = {}
## Only tests set it: where the local player is (true: in the tunnels).
var recall_in_tunnels: Callable = Callable()
## Only tests set it: stands in for CoopBeds, and makes the rescue run at once.
var recall_beds: Object = null
## Only tests set it: stands in for CoopSession.tell_recall(player_id, step).
var recall_told: Callable = Callable()


## The local player stands in the basalt tunnels. A guest's scene is the guest's own:
## the host knows where a guest is only from the place the guest reported
## (`player_places`, see _guests_below).
func _local_in_tunnels() -> bool:
	if recall_in_tunnels.is_valid():
		return bool(recall_in_tunnels.call())
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	return scene != null and SceneSwitcher.is_zone_scene(scene.scene_file_path)


## True if `place` is a rover zone (not farm, dome, empty, or a moon).
func _is_zone_place(place: String) -> bool:
	return place != "" and not place in [ZonePresence.DOME, ZonePresence.FARM] and not Shuttle.is_away_place(place)


## Where `player_id` is effectively located for host-side recall and zone checks:
## their in-transit destination while crossing the airlock, else their reported
## place (or "" if unknown).
func _effective_place(player_id: String) -> String:
	if _in_transit.has(player_id):
		return str(_in_transit[player_id][0])
	if player_places.has(player_id):
		return str(player_places[player_id][0])
	return ""


## Host: the guests the host has below (or in transit into a zone), in a zone and
## not on the farm or in the dome (the same rule as for the host itself), in a
## fixed order.
func _guests_below() -> Array[String]:
	var found: Array[String] = []
	var seen: Dictionary = {}
	for who: Variant in _in_transit:
		var id: String = str(who)
		seen[id] = true
		if id != local_player_id and _is_zone_place(str(_in_transit[who][0])):
			found.append(id)
	for who: Variant in player_places:
		var id: String = str(who)
		if not seen.has(id) and id != local_player_id and _is_zone_place(place_of(id)):
			found.append(id)
	found.sort()
	return found


## Host: warns each player in the tunnels at the warning hour and has them
## carried out at the rescue hour, once each a day (the host's own, and each guest's
## own, so one rescue never uses up another's). Guests never run this.
## Host: the recall for an expedition's travellers (zones step 18), once a day like the
## tunnels' [PLACEHOLDER]. Asleep at the camp, nothing: not warned, not rescued, not sent
## home. Awake, at 00:00 they are told to go to the camp; at 02:00 they are put to bed
## there with a night's supplies if the camp is open and one is held, else flown home
## with the normal rescue fee (TunnelRecall.cost, credits only) and put to bed on the farm.
func _tick_expeditions() -> void:
	if FarmCommands.guest or shuttle_trips.is_empty():
		return
	var day: int = GameClock.get_day_index()
	var warned: bool = false
	var due: Array[String] = []
	var ids: Array = shuttle_trips.keys()
	ids.sort()
	for id: String in ids:
		if not Shuttle.is_expedition(shuttle_trips[id]) or not Shuttle.is_moon(place_of(id)) or is_camping(id):
			continue  # not away on one, or asleep at the camp: nothing for them
		match TunnelRecall.phase(GameClock.elapsed_days, int(_expedition_warned_day.get(id, 0)), int(_expedition_rescued_day.get(id, 0))):
			TunnelRecall.WARN:
				_expedition_warned_day[id] = day
				warned = true
			TunnelRecall.RESCUE:
				due.append(id)  # their day is used up in _expedition_recall, when it happens to them
	if warned:
		post_phone(Shuttle.text("expedition_warn_text"))  # one shared line, as the phone is shared
	if due.is_empty():
		return
	if recall_beds != null:
		_expedition_recall(due)
	else:
		_expedition_recall.call_deferred(due)  # not inside the clock's own signal


## Host: the 02:00 step for the awake expedition travellers `ids` (see _tick_expeditions).
## All the bookkeeping first, then every bed, so the last into bed ends the day with the
## others already counted (as _carry_out does). One who turned in at the camp earlier tonight
## and got up (a paid night, `_campers`) is put back to bed free: no second supply, no second
## night counted, no fee. A traveller's day is used up only when they are put to bed or flown
## home, so one who slept through the hour is recalled if they get up after it.
func _expedition_recall(ids: Array[String]) -> void:
	var to_bed: Array[String] = []
	for id: String in ids:
		var trip: Variant = shuttle_trips.get(id)
		if not Shuttle.is_expedition(trip) or is_camping(id) or id in _beds().in_bed:
			continue  # home, asleep or in bed in the moment since the hour
		var moon: String = str((trip as Dictionary)["moon"])
		_expedition_warned_day[id] = GameClock.get_day_index()
		_expedition_rescued_day[id] = GameClock.get_day_index()
		if _campers.has(id):
			post_phone(Shuttle.text("expedition_bedded_text"))  # tonight is paid already
		elif camps_open.has(moon) and camp_supplies >= 1 and Camp.is_moon_camp(moon):
			update_quests([], false)  # the job's next step opens before the night is counted
			_camp_night(id, Camp.EXPEDITION_NIGHT_COUNT, false, true)
			post_phone(Shuttle.text("expedition_camped_text"))
		else:
			var fee: int = int(TunnelRecall.cost(credits, 0)["credits"])
			if fee > 0:
				add_credits(-fee)
			_return_traveller(id, Shuttle.text("expedition_flown_text") % [Shuttle.moon_name(moon), SP811.integer(fee)])
		to_bed.append(id)
	for id: String in to_bed:
		_beds().recall_to_bed(id)


func _tick_recall() -> void:
	if FarmCommands.guest:
		return
	var day: int = GameClock.get_day_index()
	var closed: bool = TunnelRecall.closed(GameClock.elapsed_days)
	if closed and not _walkers().riding.is_empty():
		_walkers().drop_passengers()
	var host_warned: bool = false
	var out: Array[String] = []
	# Rover not in the tunnels: the host walks out with E as today [ASSUMPTION].
	if rover_in_tunnels and _host_below() and not is_camping(local_player_id):
		match TunnelRecall.phase(GameClock.elapsed_days, _recall_warned_day, _recall_rescued_day):
			TunnelRecall.WARN:
				_recall_warned_day = day
				host_warned = true
				post_phone(TunnelRecall.text("warn_text"))
			TunnelRecall.RESCUE:
				out.append(local_player_id)
	for guest_id: String in _guests_below():
		if is_camping(guest_id):
			continue  # asleep at a camp: no warning, no rescue (zones doc 6.2)
		if closed:
			# At or after 02:00, no guest may be left in a rover zone — including a late
			# fade-in arriving after their earlier rescue today or after the rover went home.
			out.append(guest_id)
			continue
		if TunnelRecall.phase(GameClock.elapsed_days, int(_guest_warned_day.get(guest_id, 0)), int(_guest_rescued_day.get(guest_id, 0))) == TunnelRecall.WARN:
			_guest_warned_day[guest_id] = day
			# On their own phone: the shared log is everyone's. The host's own line
			# already reaches a guest through that log, so it is not told twice.
			if not host_warned:
				_tell_guest(guest_id, TunnelRecall.WARN)
	if not out.is_empty():
		_start_carry_out(out)


## The host is in the tunnels (out through the pad or airlock into the dome/farm
## while still fading out of the tunnels scene: already home).
func _host_below() -> bool:
	return _local_in_tunnels() and not _effective_place(local_player_id) in [ZonePresence.DOME, ZonePresence.FARM]


## Not inside the clock's own signal: the day may end and the scene change.
func _start_carry_out(players: Array[String]) -> void:
	if recall_beds != null:
		_carry_out(players)
	else:
		_carry_out.call_deferred(players)


## Host: says one guest the recall's step (CoopSession.tell_recall).
func _tell_guest(player_id: String, step: String) -> void:
	if recall_told.is_valid():
		recall_told.call(player_id, step)
	else:
		CoopSession.tell_recall(player_id, step)


## Still below, at the moment of the carrying: the host in the tunnels scene with the
## rover in a zone, or a guest in or in transit to any rover zone (even if an earlier
## rescue already brought the rover home).
func _carry_out_due(player_id: String) -> bool:
	if is_camping(player_id):
		return false
	if player_id == local_player_id:
		return rover_in_tunnels and _host_below()
	return _is_zone_place(_effective_place(player_id))


## The crew carries these players out of the tunnels, all of them as one act: each
## bill is paid and the rover comes home when nobody is left on the trip BEFORE any is
## put in bed (the last into bed ends the day, and a player still below then would be
## left under it). The farm is sent to the guests, then each is in bed (so the
## all-in-bed rule counts them), a guest is told to open the farm and the local
## player's farm scene opens. One who left the zone in the moment since the hour is not
## carried out or charged, and the day it would have been is not used up. A guest who
## arrives late after already being rescued today is carried out and put back to bed
## without billing a second time.
func _carry_out(players: Array[String]) -> void:
	var day: int = GameClock.get_day_index()
	var carried: Array[String] = []
	for player_id: String in players:
		if not _carry_out_due(player_id):
			continue
		if player_id == local_player_id:
			_recall_warned_day = day
			_recall_rescued_day = day
			rescue_from_tunnels(player_id)
		else:
			var already_rescued: bool = int(_guest_rescued_day.get(player_id, 0)) == day
			_guest_warned_day[player_id] = day
			_guest_rescued_day[player_id] = day
			if already_rescued:
				_evict_late_guest(player_id)
			else:
				rescue_from_tunnels(player_id)
		carried.append(player_id)
	if carried.is_empty():
		return
	if not FarmCommands.guest:
		CoopSync.send_farm()  # the guests see the bill and the rover before the words
	var beds: Object = recall_beds if recall_beds != null else CoopBeds
	for player_id: String in carried:
		beds.recall_to_bed(player_id)
	for player_id: String in carried:
		if player_id != local_player_id:
			_tell_guest(player_id, TunnelRecall.RESCUE)
		elif is_inside_tree():
			SceneSwitcher.go_to(SceneSwitcher.FARM_SCENE)


## Host: moves a guest who finished fading into a zone after their rescue today back
## to the farm, ending their trip/exposure/lease and bringing the rover home if empty,
## without charging the recovery fee a second time.
func _evict_late_guest(leaving: String) -> void:
	_in_transit.erase(leaving)
	if player_places.has(leaving) or rover_zone != "":
		_set_place(leaving, ZonePresence.FARM, 0)
	_cold_kept.erase(leaving)
	_air_stay.erase(leaving)
	_console_arrivals.erase(leaving)
	_trip_players.erase(leaving)
	var rovers: Node = rovers_node if rovers_node != null else CoopRovers
	if rovers.driver(TUNNEL_ROVER) == leaving:
		rovers.release(leaving)
	_walkers().leave_riding(leaving)
	_walkers().drop_passengers(rover_for(leaving))
	if _nobody_on_the_trip():
		bring_rover_home()


## Host: pays for a rescue and brings the rover home. Returns the cost
## ({ credits, ore, waived }, see TunnelRecall.cost). The wallet and the ore are
## the farm's, shared (there is no pack of one's own yet) [ASSUMPTION]. What a
## player found (tarantulas, blocks, parts, samples) is not touched, and nothing
## drifts for it. The morning's phone line says what it cost.
func rescue_from_tunnels(player_id: String = "") -> Dictionary:
	if FarmCommands.guest:
		return TunnelRecall.cost(0, 0)  # the host decides and applies it
	var who: String = performer_name(_player(player_id))
	var leaving: String = player_id if player_id != "" else local_player_id
	if who == LEGACY_LOCAL_PERFORMER and CoopSession.players.size() > 1:
		who = CoopUI.player_name(leaving, self)  # friends read this phone line too: to them "You" is wrong
	# A friend drove the rover off and none has come since: that was not their doing, so it is free.
	var left_behind: bool = _left_below.get(leaving, rover_zone) != rover_zone
	_in_transit.erase(leaving)
	if player_places.has(leaving) or rover_zone != "":
		_set_place(leaving, ZonePresence.FARM, 0)  # carried out, to bed
	_cold_kept.erase(leaving)  # a rescue ends the cold: no grace
	_air_stay.erase(leaving)
	var ore: int = 0 if _console_arrivals.has(leaving) else ore_carried_in()
	_console_arrivals.erase(leaving)
	_trip_players.erase(leaving)  # carried out: off the trip
	# A drive lease of theirs on the rover below ends with the trip.
	if CoopRovers.driver(TUNNEL_ROVER) == leaving:
		CoopRovers.release(leaving)
	_walkers().leave_riding(leaving)
	_walkers().drop_passengers(rover_for(leaving))
	var bill: Dictionary = TunnelRecall.cost(0, 0) if left_behind else TunnelRecall.cost(credits, ore)
	if bill["credits"] > 0:
		add_credits(-int(bill["credits"]))
	if bill["ore"] > 0:
		crystal_ore -= int(bill["ore"])
		ore_changed.emit(crystal_ore)
		# That ore is taken: the next one carried out of this trip is not charged for it
		# again, only for ore gained since [PLACEHOLDER].
		_ore_at_entry = crystal_ore
	# With nobody else recorded below (or in transit into the zone via use_airlock),
	# the rover goes: the farm's lent one comes home, a field one is released (else
	# the farm keeps rover_in_tunnels, and a save would send Continue and a second
	# rescue back down). While someone is still recorded or in transit there it stays.
	if _nobody_on_the_trip():
		bring_rover_home()  # lent: home; field: released with its scoped emit
	post_phone(TunnelRecall.text("rescue_text") % (who.to_lower() if who == LEGACY_LOCAL_PERFORMER else who))
	var line: String
	if bill["credits"] == 0 and bill["ore"] == 0:
		line = TunnelRecall.text("cost_none_text") % who
	else:
		line = TunnelRecall.text("cost_text") % [
			who, SP811.integer(int(bill["credits"])), SP811.integer(int(bill["ore"]))]
	if bill["waived"] > 0 and bill["credits"] > 0:
		line += " " + TunnelRecall.text("cost_waived_text") % SP811.integer(int(bill["credits"]))
	_rescue_notes.append(line)
	NpcMoods.event(self, "rescue", "", "")
	return bill


## The ore gained since the rover went into the tunnels: all a rescue can take.
func ore_carried_in() -> int:
	return maxi(crystal_ore - _ore_at_entry, 0) if _ore_at_entry >= 0 else 0


## The rover is on the farm pad where it went in, whatever it was doing in the
## tunnels (a rescue never strands it). A rover that is not in the tunnels (a
## guest drove it out) is left where it is.
func bring_rover_home() -> void:
	if FarmCommands.guest or not rover_in_tunnels:
		return
	if not rover_lent:
		# A field rover, not the farm's: it goes, and the farm rover is where it was.
		_release_field_rover()
		_emit_field_rover_changed()
		return
	var lent_id: String = lent_rover()
	var mouth: Vector3 = _mouth_of(rover_zone)  # the way it came in
	var home: Transform3D = parked_rover_transform(lent_id, Transform3D(Basis.IDENTITY, mouth))
	if home.origin.distance_to(mouth) > TUNNEL_PAD_REACH_M:
		home = Transform3D(Basis.IDENTITY, mouth)
	rover_transforms[lent_id] = home
	rover_transforms.erase(TUNNEL_ROVER)
	rover_in_tunnels = false
	_ore_at_entry = -1
	_console_arrivals.clear()  # the trip is over
	_trip_players.clear()
	if not bad_air_until.is_empty():
		bad_air_until.clear()
		mine_changed.emit()
	rover_epoch += 1
	_settle_orphaned_rover()
	rover_place_changed.emit()


## Remembers where a rover is parked, so it is still there when the farm scene
## loads again.
func park_rover(rover_id: String, at: Transform3D) -> void:
	if FarmCommands.guest:
		return  # it is where the host parked it
	if at.is_finite():
		rover_transforms[rover_id] = at


## Charge 0..1 of `rover_id`'s battery; a rover with no entry (or a non-finite one: NAN, INF, -INF) is full.
func rover_charge(rover_id: String) -> float:
	var charge: float = float(rover_battery.get(rover_id, 1.0))
	return clampf(charge, 0.0, 1.0) if is_finite(charge) else 1.0


## Fuel range factor for `rover_id` (slice 256), using the same pack-owner rule as
## RoverController.loadout_owner(): a guest's own farm rover uses its owner's Power Unit;
## otherwise `player_id` if given, else the active driver, else the host's own.
## Swapping drivers can change range without changing the liters in the tank.
func rover_capacity(rover_id: String, player_id: String = "") -> float:
	var who: String = ""
	if rover_id != TUNNEL_ROVER and rover_id != ROVER and rover_owners.has(rover_id):
		who = str(rover_owners[rover_id])
	elif player_id != "":
		who = player_id
	else:
		who = CoopRovers.driver(rover_id)
	# Both drain and the loop forecast divide by range. The grade follows the tank,
	# even when the driver brings a different power unit to a zone.
	var base: float = Loadout.capacity(loadout_of(who)["parts"]) * storm_range_factor()
	var fuel: float = DataManager.get_number(DriftingSensor.CONFIG_TABLE, "unit_grades/tractor_fuel/" + rover_grade(rover_id), 1.0)
	return base / fuel


## Slice 275: dust-storm days cut rover range. Derived only from the synced day and
## world seed, so host and guests agree with no message or save field.
const STORM_RANGE_FACTOR: float = 0.7 # [PLACEHOLDER]


## Evening phone line, once per day wherever the player is: a storm is due tomorrow. Every client
## derives it from the synced seed and day, so no message is needed.
func _post_storm_forecast() -> void:
	var day: int = GameClock.get_day_index()
	var line: String = StormForecast.announce_line(world_seed, day, GameClock.get_hour(), _storm_forecast_day)
	if line.is_empty():
		return
	_storm_forecast_day = day
	post_phone(line)


## Bedtime: a player who slept before 18:00 still hears tomorrow's storm forecast.
func _post_bedtime_forecast(day: int) -> void:
	var line: String = StormForecast.bedtime_line(world_seed, day, _storm_forecast_day)
	if line.is_empty():
		return
	_storm_forecast_day = day
	post_phone(line)


## Storm-morning phone line with the real range drop, once per storm day. It also reaches a player
## who slept before the evening forecast.
func _post_storm_dawn(day: int) -> void:
	if day == _storm_dawn_day or not Weather.storm_on(world_seed, day):
		return
	_storm_dawn_day = day
	var drop: int = roundi((1.0 - storm_range_factor(day)) * 100.0)
	post_phone("STORM TODAY: dust in the air. Rover range is down %s %%. Beacons are up." % SP811.integer(drop))


## 0.7 on a storm day, else 1.0.
func storm_range_factor(day: int = -1) -> float:
	if Weather.storm_on(world_seed, GameClock.get_day_index() if day < 0 else day):
		return STORM_RANGE_FACTOR
	return 1.0


## Host: `metres` driven take charge off `rover_id`. Tells everyone only when the
## reading the phone shows (a 0.1 V step) changes, so driving does not spam the net.
func drain_rover_battery(rover_id: String, metres: float, _player_id: String = "") -> void:
	if FarmCommands.guest or rover_id == "":
		return
	var before: float = rover_charge(rover_id)
	var after: float = RoverBattery.drained(before, metres)
	if after == before:
		return
	rover_battery[rover_id] = after
	var step_moved: bool = not is_equal_approx(RoverBattery.shown_voltage(before), RoverBattery.shown_voltage(after))
	# Colour and EMPTY can change without a voltage step.
	if step_moved or RoverBattery.band(before) != RoverBattery.band(after) or RoverBattery.is_empty(after):
		battery_changed.emit()


## The zone scene borrows the farm tank directly. The shared field tank stays parked.
func _tank_id(rover_id: String) -> String:
	return lent_rover() if rover_id == TUNNEL_ROVER and rover_lent else rover_id


func rover_fuel_liters(rover_id: String) -> float:
	var liters: float = float(rover_fuel.get(_tank_id(rover_id), RoverFuel.TANK_L))
	return clampf(liters, 0.0, RoverFuel.TANK_L) if is_finite(liters) else RoverFuel.TANK_L


func _can_rover_id(rover_id: String) -> String:
	return lent_rover() if rover_id == TUNNEL_ROVER and rover_lent else rover_id


func fuel_can_in_hand(player_id: String = "") -> float:
	var liters: float = float(fuel_in_hand.get(_player(player_id), 0.0))
	return liters if RoverFuel.holding(liters) else 0.0


func fuel_can_on_rover(rover_id: String) -> float:
	# The unlent field rover has no rack. A can cannot hide there.
	if rover_id == TUNNEL_ROVER and not rover_lent:
		return 0.0
	var liters: float = float(rover_cans.get(_can_rover_id(rover_id), 0.0))
	return liters if RoverFuel.holding(liters) else 0.0


func _flat_near(from: Vector3, to: Vector3, reach: float) -> bool:
	return Vector2(from.x, from.z).distance_to(Vector2(to.x, to.z)) <= reach


func _walker_point(player_id: String) -> Variant:
	var walkers: Node = _walkers()
	var pose: Array = walkers.pose_of(player_id)
	if pose.size() < 3:
		return null
	return walkers.spot(pose)


## On foot, beside this rover. The host uses its own poses, never a client's coordinates.
func fuel_actor_near(player_id: String, rover_id: String) -> bool:
	var walkers: Node = _walkers()
	if rover_id == "" or walkers.is_riding(player_id) or not walkers.is_out(player_id):
		return false
	var at: Variant = _walker_point(player_id)
	var there: Variant = _rover_pose_now(rover_id)
	if at == null or not there is Vector3:
		return false
	if walkers.is_in_zone(player_id):
		return rover_id == TUNNEL_ROVER and _flat_near(at, there, CoopWalkers.REACH_M)
	if not walkers.is_out_on_farm(player_id) or rover_is_away(rover_id):
		return false
	return _flat_near(at, there, CoopWalkers.REACH_M)


## On foot near Bram's bay, or aboard a rover parked in it. A parked rover does not
## shop for a player who is in the dome, a zone or a walk area.
func fuel_at_bram_bay(player_id: String) -> bool:
	var walkers: Node = _walkers()
	if walkers.is_in_zone(player_id) or walkers.is_in_area(player_id) or place_of(player_id) != ZonePresence.FARM:
		return false
	var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
	if walkers.is_out_on_farm(player_id):
		var at: Variant = _walker_point(player_id)
		return at != null and _flat_near(at, bay, RoverFuel.BAY_REACH_M)
	# A passenger is where the rover they ride is, not where their own is parked.
	var rid: String = walkers.riding_rover(player_id) if walkers.is_riding(player_id) else rover_for(player_id)
	if rid == "" or rover_is_away(rid):
		return false
	var parked: Variant = _rover_pose_now(rid)
	return parked is Vector3 and _flat_near(parked, bay, RoverFuel.BAY_INSIDE_M)


func _bram_fuel_line(section: String, fallback: String) -> String:
	var line: String = bram_line(section)
	return line if line != "" else fallback


## Nearest rover this player can pour into, or "".
func _fuel_beside(player_id: String) -> String:
	var walkers: Node = _walkers()
	if walkers.is_riding(player_id) or not walkers.is_out(player_id):
		return ""
	if walkers.is_in_zone(player_id):
		return TUNNEL_ROVER if fuel_actor_near(player_id, TUNNEL_ROVER) else ""
	var at: Variant = _walker_point(player_id)
	if at == null:
		return ""
	var best: String = ""
	var best_d: float = CoopWalkers.REACH_M + 1.0
	for rid: String in farm_rover_ids():
		if rover_is_away(rid):
			continue
		var there: Variant = _rover_pose_now(rid)
		if not there is Vector3:
			continue
		var distance: float = Vector2((at as Vector3).x, (at as Vector3).z).distance_to(Vector2((there as Vector3).x, (there as Vector3).z))
		if distance <= CoopWalkers.REACH_M and distance < best_d:
			best = rid
			best_d = distance
	return best


## Both tank keys target the nearest rover, including a teammate's. The host
## checks the stop, dip and standard again when the command arrives.
func fuel_gauge_target(player_id: String = "") -> Dictionary:
	var beside: String = _fuel_beside(_player(player_id))
	if beside == "":
		return {}
	return {"at": _rover_pose_now(beside), "rover_id": beside}


## What the fuel-can key will do, or {}. The verb is the action.
## rack_only (the menu's TAKE OR STOW row) never pours or buys.
func fuel_can_plan(player_id: String = "", rack_only: bool = false) -> Dictionary:
	var who: String = _player(player_id)
	var beside: String = _fuel_beside(who)
	if beside != "":
		var there: Variant = _rover_pose_now(beside)
		var at: Vector3 = there if there is Vector3 else Vector3.ZERO
		var space: float = RoverFuel.TANK_L - rover_fuel_liters(beside)
		var hand: bool = RoverFuel.holding(fuel_can_in_hand(who))
		var rack: bool = RoverFuel.holding(fuel_can_on_rover(beside))
		var rack_ok: bool = not (beside == TUNNEL_ROVER and not rover_lent)
		if not rack_only and space >= RoverFuel.POUR_MIN_SPACE_L and (hand or rack):
			return {"action": &"pour_fuel", "args": [beside], "verb": RoverFuel.VERB_POUR, "at": at}
		if hand and not rack and rack_ok:
			return {"action": &"stow_fuel_can", "args": [beside], "verb": RoverFuel.VERB_STOW, "at": at}
		if rack and not hand and rack_ok:
			return {"action": &"take_fuel_can", "args": [beside], "verb": RoverFuel.VERB_TAKE, "at": at}
	# Full hands cannot take another can, so the key must not offer a buy it will refuse.
	if not rack_only and fuel_at_bram_bay(who) and not RoverFuel.holding(fuel_can_in_hand(who)):
		return {"action": &"buy_fuel_can", "args": [], "verb": RoverFuel.verb_buy(), "at": RoverAutopilot.stop_position("bram_bay")}
	return {}


func buy_fuel_can(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "The host handles fuel cans."
	var who: String = _player(player_id)
	if not fuel_at_bram_bay(who):
		return "Walk to Bram's bay, or park the rover in it, then buy a can."
	if RoverFuel.holding(fuel_can_in_hand(who)):
		return "Your hands are full. Pour the can in or stow it on a rover first."
	var rid: String = rover_for(who)
	if credits >= RoverFuel.CAN_PRICE_CR:
		add_credits(-RoverFuel.CAN_PRICE_CR)
		fuel_in_hand[who] = RoverFuel.CAN_L
		fuel_changed.emit()
		post_phone("BRAM: " + _bram_fuel_line("fuel_can", "Ten liters, thirty credits. Pour it before you name the boulder."))
		return ""
	if int(_fuel_kind_day.get(who, -1)) == GameClock.get_day_index():
		return "Bram already gave you the small can today. Sell a crop, then come back tomorrow."
	if RoverFuel.holding(fuel_can_on_rover(rid)):
		return "There is already a can on your rover. Pour that in. The free can is for when you have nothing."
	# A needle near empty is as good as an empty tank to Bram. A tagged gauge has no say.
	if is_tagged(FUEL_GAUGE_ID):
		if rover_fuel_liters(rid) >= RoverFuel.KIND_BELOW_L:
			return "The free can is for a tractor under 1 L, and Bram heard yours slosh. Sell a crop and buy a full can." # [PLACEHOLDER]
	elif minf(rover_fuel_liters(rid), rover_fuel_reading(rid)) >= RoverFuel.KIND_BELOW_L:
		return "The free can is for a tractor under 1 L. Your gauge says %s. Sell a crop and buy a full can." % RoverFuel.text(rover_fuel_reading(rid))
	_fuel_kind_day[who] = GameClock.get_day_index()
	fuel_in_hand[who] = RoverFuel.KIND_CAN_L
	fuel_changed.emit()
	post_phone("BRAM: " + _bram_fuel_line("fuel_kindness", "Four liters, on the house. The tractor sounded worse than you."))
	return ""


func pour_fuel(rover_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "The host handles fuel cans."
	var who: String = _player(player_id)
	var target: String = _can_rover_id(rover_id)
	if rover_id == "" or target == "":
		return "There is no rover there."
	if _walkers().is_riding(who) or not _walkers().is_out(who):
		return "Get out of the rover before you pour."
	if not fuel_actor_near(who, rover_id):
		return "Stand on foot beside the rover before pouring."
	var tank: float = rover_fuel_liters(rover_id)
	var hand: float = fuel_can_in_hand(who)
	var rack: float = fuel_can_on_rover(rover_id)
	var from_hand: bool = RoverFuel.holding(hand)
	var can: float = hand if from_hand else rack
	var split: Dictionary = RoverFuel.pour_into(tank, can)
	if not bool(split["ok"]):
		if RoverFuel.TANK_L - tank < RoverFuel.POUR_MIN_SPACE_L:
			return "The tank is full."
		return "No can in your hands or on this rover."
	var left: float = float(split["can"])
	var before: float = rover_fuel_reading(rover_id)
	var tank_id: String = _tank_id(rover_id)
	_fuel_dips.erase(tank_id)
	_fuel_clues.erase(tank_id)
	rover_fuel[tank_id] = float(split["tank"])
	if from_hand:
		if RoverFuel.holding(left):
			fuel_in_hand[who] = left
		else:
			fuel_in_hand.erase(who)
	else:
		# 0 stays on the key so a used starter can does not come back.
		rover_cans[target] = left if RoverFuel.holding(left) else 0.0
	fuel_changed.emit()
	var poured: float = can - left
	post_phone("FUEL: %s poured into the tractor." % RoverFuel.text(poured))
	# A constant offset can be invisible mid-tank. Compare both the needle's
	# travel and the room it promised with what actually left the can.
	var gauge: DriftingSensor = get_sensor(FUEL_GAUGE_ID)
	if gauge != null and not is_tagged(FUEL_GAUGE_ID) and gauge.get_band() == DriftingSensor.Band.OUT_OF_TOLERANCE:
		var rise: float = rover_fuel_reading(rover_id) - before
		var room: float = RoverFuel.TANK_L - before
		var expected: float = room if split["tank"] == RoverFuel.TANK_L else minf(can, room)
		if absf(rise - poured) > gauge.resolution * 0.5 or absf(expected - poured) > gauge.resolution * 0.5:
			post_phone("TRACTOR: The can and the gauge disagree. Ask the dipstick for a second opinion.")
	return ""


func stow_fuel_can(rover_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "The host handles fuel cans."
	var who: String = _player(player_id)
	var target: String = _can_rover_id(rover_id)
	if rover_id == TUNNEL_ROVER and not rover_lent:
		return "The field rover has no rack, so the can stays in your hands."
	if target == "" or target == TUNNEL_ROVER or not rover_transforms.has(target):
		return "That rover has no rack here."
	if _walkers().is_riding(who) or not _walkers().is_out(who):
		return "Get out of the rover before you stow a can."
	if not fuel_actor_near(who, rover_id):
		return "Stand on foot beside the rover to stow its can."
	if not RoverFuel.holding(fuel_can_in_hand(who)):
		return "You have no can in your hands."
	if RoverFuel.holding(fuel_can_on_rover(rover_id)):
		return "The rack already has a can. Take it first."
	rover_cans[target] = fuel_in_hand[who]
	fuel_in_hand.erase(who)
	fuel_changed.emit()
	post_phone("FUEL: The can is on the rack.")
	return ""


func take_fuel_can(rover_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "The host handles fuel cans."
	var who: String = _player(player_id)
	var target: String = _can_rover_id(rover_id)
	if rover_id == TUNNEL_ROVER and not rover_lent:
		return "The field rover has no rack, so there is no can to take."
	if target == "" or target == TUNNEL_ROVER or not rover_transforms.has(target):
		return "That rover has no rack here."
	if _walkers().is_riding(who) or not _walkers().is_out(who):
		return "Get out of the rover before you take a can."
	if not fuel_actor_near(who, rover_id):
		return "Stand on foot beside the rover to take its can."
	if RoverFuel.holding(fuel_can_in_hand(who)):
		return "Your hands are full. Pour the can in or stow it first."
	var can: float = fuel_can_on_rover(rover_id)
	if not RoverFuel.holding(can):
		return "There is no can on that rack."
	fuel_in_hand[who] = can
	rover_cans[target] = 0.0
	fuel_changed.emit()
	post_phone("FUEL: You took the can off the rack.")
	return ""


## Gauge input for the phone, warnings and route planning: the true level plus
## the shared gauge's error, clamped to the tank and snapped to its resolution.
func rover_fuel_reading(rover_id: String) -> float:
	var liters: float = rover_fuel_liters(rover_id)
	var gauge: DriftingSensor = get_sensor(FUEL_GAUGE_ID)
	if gauge == null:
		return liters
	var shown: float = clampf(liters + gauge.error, 0.0, RoverFuel.TANK_L)
	return snappedf(shown, gauge.resolution)


## Last dip day by physical tank. Driving, pouring and loading invalidate it.
var _fuel_dips: Dictionary = {}


## Why `who` cannot work at `rover_id`'s tank on foot right now, or "".
func _fuel_tank_problem(rover_id: String, who: String) -> String:
	if FarmCommands.guest:
		return "The host handles the fuel tank."
	if rover_id == "" or _tank_id(rover_id) == "":
		return "There is no rover there."
	if _walkers().is_riding(who) or not _walkers().is_out(who):
		return "Get out of the rover first."
	if not fuel_actor_near(who, rover_id):
		return "Stand on foot beside the rover."
	return "" if rover_stopped(rover_id) else "Wait for the rover to stand still."


func rover_stopped(rover_id: String) -> bool:
	var rovers: Node = rovers_node if rovers_node != null else CoopRovers
	if absf(rovers.speed(rover_id)) >= CoopWalkers.STOPPED_MPS or is_autopilot_moving(rover_id):
		return false
	# A solo drive has no network pose. Its controller can still be coasting.
	if not rovers.together():
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		for node: Node in tree.get_nodes_in_group(LIVE_ROVER_GROUP):
			if node is RoverController and node.rover_id == rover_id and node.live_transform() != null and not node.is_stopped():
				return false
	return true


## Dips `rover_id`'s tank with the dipstick (slice 374). Costs FUEL_DIP_MINUTES.
## Returns a refusal string or { liters, gauge, text, band }.
## Counted in action_counts (FUEL_DIP_COUNT, no XP).
func dip_fuel_tank(rover_id: String, player_id: String = "") -> Variant:
	var who: String = _player(player_id)
	var problem: String = _fuel_tank_problem(rover_id, who)
	if problem == "" and not owned_standards.has(DIPSTICK_ID):
		problem = "The dipstick is not on the colony."
	if problem == "" and at_oirm.has(DIPSTICK_ID):
		problem = "The dipstick is at OIRM until day %d." % at_oirm[DIPSTICK_ID]
	if problem == "":
		problem = TagOut.refusal(self, DIPSTICK_ID)
	if problem == "" and GameClock.waits_within(FUEL_DIP_MINUTES / 1440.0):
		problem = NO_TIME_TONIGHT
	if problem != "":
		return problem
	GameClock.advance(FUEL_DIP_MINUTES / 1440.0)
	var liters: float = rover_fuel_liters(rover_id)
	var dip: DriftingSensor = get_sensor(DIPSTICK_ID)
	var dipped: float = snappedf(clampf(liters + dip.error, 0.0, RoverFuel.TANK_L), dip.resolution)
	var gauge: float = NAN if is_tagged(FUEL_GAUGE_ID) else rover_fuel_reading(rover_id)
	_fuel_dips[_tank_id(rover_id)] = GameClock.get_day_index()
	var off: float = gauge - dipped
	var line: String = "DIPSTICK: %s. The gauge says %s." % [SP811.number(dipped, 2) + " L", RoverFuel.text(gauge)]
	if is_nan(gauge):
		line = "DIPSTICK: %s. The gauge is tagged %s and has no opinion." % [SP811.number(dipped, 2) + " L", TagOut.TAG] # [PLACEHOLDER]
	elif is_zero_approx(off):
		line += " They agree."
	else:
		line += " It reads %s %s." % [SP811.number(absf(off), 2) + " L", "high" if off > 0.0 else "low"]
	var band: int = -1 if is_nan(gauge) else get_sensor(FUEL_GAUGE_ID).get_observed_band()
	_count_quest_action(who, FUEL_DIP_COUNT)
	post_phone(line)
	return { "liters": dipped, "gauge": gauge, "text": line, "band": band }


## Calibrates the shared fuel gauge against the dipstick beside `rover_id`, after
## a dip of that rover the same day with no driving or pouring since. Goes through
## calibrate(), so it leaves a normal record. Returns "" or the refusal.
func calibrate_fuel_gauge(rover_id: String, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var problem: String = _fuel_tank_problem(rover_id, who)
	if problem != "":
		return problem
	if _fuel_dips.get(_tank_id(rover_id), -1) != GameClock.get_day_index():
		return "Dip the tank first, so the gauge has something to match."
	var record: Dictionary = calibrate(FUEL_GAUGE_ID, who, true, 0.0, "", true)
	if record.is_empty():
		return "The fuel gauge could not be calibrated."
	if record.get("refused", false):
		return str(record.get("reason", "The fuel gauge could not be calibrated."))
	_fuel_dips.erase(_tank_id(rover_id))
	fuel_changed.emit()
	if record["traceable"]:
		post_phone("TRACTOR: Fuel gauge calibrated against the dipstick. Next due %s." % DriftingSensor.record_due_words(record))
	else:
		post_phone("TRACTOR: Fuel gauge adjusted. Not traceable (%s)." % record["standard_problem"])
	return ""


# --- Farm fuel tank and pump (slice 375) --------------------------------------

## True when `player_id` stands on foot on the farm within reach of the pump.
func farm_fuel_actor_near_pump(player_id: String = "") -> bool:
	var who: String = _player(player_id)
	var walkers: Node = _walkers()
	if walkers.is_riding(who) or not walkers.is_out_on_farm(who) or place_of(who) != ZonePresence.FARM:
		return false
	var at: Variant = _walker_point(who)
	return at != null and _flat_near(at, FarmFuel.PUMP_SPOT, FarmFuel.PUMP_REACH_M)


## True when `rover_id` is a parked farm rover at the pump and `player_id` is beside or aboard it.
func farm_fuel_tractor_near_pump(rover_id: String, player_id: String = "") -> bool:
	var who: String = _player(player_id)
	if rover_id == "" or rover_id == TUNNEL_ROVER or rover_is_away(rover_id) or place_of(who) != ZonePresence.FARM:
		return false
	var there: Variant = _rover_pose_now(rover_id)
	if not there is Vector3 or not _flat_near(there, FarmFuel.PUMP_SPOT, FarmFuel.PUMP_REACH_M):
		return false
	var walkers: Node = _walkers()
	if walkers.is_out(who):
		return farm_fuel_actor_near_pump(who)
	if walkers.is_riding(who):
		return walkers.riding_rover(who) == rover_id
	return rover_for(who) == rover_id


## Sight tube reading, pump book stock, pending delivery, temperature and clue flag.
func farm_fuel_status() -> Dictionary:
	return FarmFuel.status(farm_fuel_tank, farm_fuel_book, farm_fuel_pending, FarmFuel.ambient_temp_c(GameClock.get_hour()))


## Host: orders a 100 L bulk fuel delivery from Bram for 270 CR, delivered next morning.
func order_bulk_fuel(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "The host handles bulk fuel orders."
	var who: String = _player(player_id)
	if place_of(who) not in [ZonePresence.FARM, ZonePresence.DOME]:
		return "Order bulk fuel from the farm."
	if farm_fuel_pending > FarmFuel.RESIDUE:
		return "A bulk fuel delivery is already on the way."
	if FarmFuel.TANK_CAPACITY_L - farm_fuel_tank < FarmFuel.BULK_ORDER_L - FarmFuel.RESIDUE:
		return "The farm tank lacks room for %s L." % SP811.integer(int(FarmFuel.BULK_ORDER_L))
	if credits < FarmFuel.BULK_ORDER_PRICE_CR:
		return "Bulk fuel costs %s CR; balance %s CR." % [SP811.integer(FarmFuel.BULK_ORDER_PRICE_CR), SP811.integer(credits)]
	add_credits(-FarmFuel.BULK_ORDER_PRICE_CR)
	farm_fuel_pending = FarmFuel.BULK_ORDER_L
	farm_fuel_changed.emit()
	post_phone("BRAM: Bulk fuel order logged (%s L for %s CR). Delivery arrives tomorrow morning." % [
		SP811.integer(int(FarmFuel.BULK_ORDER_L)), SP811.integer(FarmFuel.BULK_ORDER_PRICE_CR)])
	return ""


## Morning delivery of pending bulk fuel. Partial room delivers what fits and keeps the rest.
func _deliver_farm_fuel() -> void:
	if FarmCommands.guest or farm_fuel_pending <= FarmFuel.RESIDUE:
		return
	var room: float = maxf(0.0, FarmFuel.TANK_CAPACITY_L - farm_fuel_tank)
	var delivered: float = minf(room, farm_fuel_pending)
	if delivered <= FarmFuel.RESIDUE:
		post_phone("BRAM: The farm fuel tank is full. %s L stays pending for tomorrow morning." % SP811.number(farm_fuel_pending, 1))
		return
	farm_fuel_tank = clampf(farm_fuel_tank + delivered, 0.0, FarmFuel.TANK_CAPACITY_L)
	farm_fuel_pending = maxf(0.0, farm_fuel_pending - delivered)
	if farm_fuel_pending < FarmFuel.RESIDUE:
		farm_fuel_pending = 0.0
	# Re-base the book on a new delivery so a stale clue does not stick forever.
	farm_fuel_book = farm_fuel_tank
	farm_fuel_changed.emit()
	if farm_fuel_pending <= 0.0:
		post_phone("BRAM: Delivered %s L to the farm fuel tank." % SP811.number(delivered, 1))
	else:
		post_phone("BRAM: Delivered %s L to the farm fuel tank; %s L stays pending for tomorrow morning." % [
			SP811.number(delivered, 1), SP811.number(farm_fuel_pending, 1)])


## Host: pours a held fuel can into the farm storage tank on foot at the pump.
func pour_into_farm_tank(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "The host handles the farm fuel tank."
	var who: String = _player(player_id)
	if not farm_fuel_actor_near_pump(who):
		return "Stand on foot beside the pump."
	var can: float = fuel_can_in_hand(who)
	var split: Dictionary = FarmFuel.pour_into_tank(farm_fuel_tank, can)
	if not bool(split["ok"]):
		if FarmFuel.TANK_CAPACITY_L - farm_fuel_tank < FarmFuel.POUR_MIN_SPACE_L:
			return "The farm tank is full."
		return "You have no fuel can in your hands."
	var left: float = float(split["can"])
	var poured: float = can - left
	farm_fuel_tank = float(split["tank"])
	farm_fuel_book = clampf(farm_fuel_book + poured, 0.0, FarmFuel.TANK_CAPACITY_L)
	if RoverFuel.holding(left):
		fuel_in_hand[who] = left
	else:
		fuel_in_hand.erase(who)
	fuel_changed.emit()
	farm_fuel_changed.emit()
	post_phone("FUEL: %s L poured into the farm tank." % SP811.number(poured, 1))
	return ""


## Host: pumps from the farm tank into a parked tractor within reach of the pump.
## `fill_up` = false pumps a preset 10 L as shown on the meter; true fills to capacity.
func pump_into_tractor(rover_id: String, fill_up: bool, player_id: String = "") -> Dictionary:
	if FarmCommands.guest:
		return { "ok": false, "reason": "The host handles the farm fuel pump." }
	var who: String = _player(player_id)
	if not farm_fuel_tractor_near_pump(rover_id, who):
		return { "ok": false, "reason": "Park the tractor beside the pump." }
	if is_tagged(PUMP_METER_ID):
		return { "ok": false, "reason": TagOut.refusal(self, PUMP_METER_ID) }
	var rovers: Node = rovers_node if rovers_node != null else CoopRovers
	if absf(rovers.speed(rover_id)) >= CoopWalkers.STOPPED_MPS or is_autopilot_moving(rover_id):
		return { "ok": false, "reason": "Wait for the tractor to stand still." }
	if farm_fuel_tank <= FarmFuel.RESIDUE:
		return { "ok": false, "reason": "The farm fuel tank is empty." }
	var tank_id: String = _tank_id(rover_id)
	var before_15: float = rover_fuel_liters(rover_id)
	var room_15: float = maxf(0.0, RoverFuel.TANK_L - before_15)
	if room_15 <= FarmFuel.RESIDUE:
		return { "ok": false, "reason": "The tractor tank is full." }
	var temp_c: float = FarmFuel.ambient_temp_c(GameClock.get_hour())
	var meter: DriftingSensor = get_sensor(PUMP_METER_ID)
	var err: float = meter.error if meter != null else 0.0
	var want_15: float = room_15 if fill_up else FarmFuel.liters_at_15_for_meter_reading(FarmFuel.PRESET_L, temp_c, err)
	var delivered_15: float = minf(want_15, minf(room_15, farm_fuel_tank))
	if delivered_15 <= FarmFuel.RESIDUE:
		return { "ok": false, "reason": "Nothing to pump." }
	farm_fuel_tank = maxf(0.0, farm_fuel_tank - delivered_15)
	rover_fuel[tank_id] = clampf(before_15 + delivered_15, 0.0, RoverFuel.TANK_L)
	_fuel_dips.erase(tank_id)
	_fuel_clues.erase(tank_id)
	var shown_l: float = FarmFuel.meter_reading_for_15(delivered_15, temp_c, err)
	farm_fuel_book = maxf(0.0, farm_fuel_book - FarmFuel.liters_at_15_from_temp(shown_l, temp_c))
	if meter != null and is_in_service(PUMP_METER_ID):
		meter.add_usage(delivered_15)
	fuel_changed.emit()
	farm_fuel_changed.emit()
	post_phone("PUMP: Meter %s L into tractor." % SP811.number(shown_l, 2))
	return { "ok": true, "shown_l": shown_l, "temp_c": temp_c, "reason": "" }


## Host: pumps from the farm tank into the player's can on foot at the pump.
func pump_into_can(fill_up: bool, player_id: String = "") -> Dictionary:
	if FarmCommands.guest:
		return { "ok": false, "reason": "The host handles the farm fuel pump." }
	var who: String = _player(player_id)
	if not farm_fuel_actor_near_pump(who):
		return { "ok": false, "reason": "Stand on foot beside the pump." }
	if is_tagged(PUMP_METER_ID):
		return { "ok": false, "reason": TagOut.refusal(self, PUMP_METER_ID) }
	if farm_fuel_tank <= FarmFuel.RESIDUE:
		return { "ok": false, "reason": "The farm fuel tank is empty." }
	var before_15: float = fuel_can_in_hand(who)
	var room_15: float = maxf(0.0, RoverFuel.CAN_L - before_15)
	if room_15 <= FarmFuel.RESIDUE:
		return { "ok": false, "reason": "Your can is full." }
	var temp_c: float = FarmFuel.ambient_temp_c(GameClock.get_hour())
	var meter: DriftingSensor = get_sensor(PUMP_METER_ID)
	var err: float = meter.error if meter != null else 0.0
	var want_15: float = room_15 if fill_up else FarmFuel.liters_at_15_for_meter_reading(FarmFuel.PRESET_L, temp_c, err)
	var delivered_15: float = minf(want_15, minf(room_15, farm_fuel_tank))
	if delivered_15 <= FarmFuel.RESIDUE:
		return { "ok": false, "reason": "Nothing to pump." }
	farm_fuel_tank = maxf(0.0, farm_fuel_tank - delivered_15)
	fuel_in_hand[who] = clampf(before_15 + delivered_15, 0.0, RoverFuel.CAN_L)
	var shown_l: float = FarmFuel.meter_reading_for_15(delivered_15, temp_c, err)
	farm_fuel_book = maxf(0.0, farm_fuel_book - FarmFuel.liters_at_15_from_temp(shown_l, temp_c))
	if meter != null and is_in_service(PUMP_METER_ID):
		meter.add_usage(delivered_15)
	fuel_changed.emit()
	farm_fuel_changed.emit()
	post_phone("PUMP: Meter %s L into fuel can." % SP811.number(shown_l, 2))
	return { "ok": true, "shown_l": shown_l, "temp_c": temp_c, "reason": "" }


## Host: runs a 10 L proving run into the prover can and returns the fuel to the tank (net zero).
func prove_pump_meter(player_id: String = "") -> Dictionary:
	if FarmCommands.guest:
		return { "ok": false, "reason": "The host handles the farm fuel pump." }
	var who: String = _player(player_id)
	if not farm_fuel_actor_near_pump(who):
		return { "ok": false, "reason": "Stand on foot beside the pump." }
	if not owned_standards.has(PROVER_ID):
		return { "ok": false, "reason": "The prover can is not on the colony." }
	if at_oirm.has(PROVER_ID):
		return { "ok": false, "reason": "The prover can is at OIRM until day %d." % at_oirm[PROVER_ID] }
	if is_tagged(PROVER_ID):
		return { "ok": false, "reason": TagOut.refusal(self, PROVER_ID) }
	var temp_c: float = FarmFuel.ambient_temp_c(GameClock.get_hour())
	var meter: DriftingSensor = get_sensor(PUMP_METER_ID)
	var meter_err: float = meter.error if meter != null else 0.0
	var nominal_15: float = FarmFuel.liters_at_15_for_meter_reading(FarmFuel.PROVER_NOMINAL_L, temp_c, meter_err)
	if farm_fuel_tank < maxf(FarmFuel.PROVER_MIN_TANK_L, nominal_15):
		return { "ok": false, "reason": "Need at least 10 L in the farm tank to prove the meter." }
	var meter_reading: float = FarmFuel.PROVER_NOMINAL_L
	var prover: DriftingSensor = get_sensor(PROVER_ID)
	var true_vol_at_t: float = FarmFuel.volume_at_temp(nominal_15, temp_c)
	var prover_reading: float = snappedf(maxf(0.0, true_vol_at_t + (prover.error if prover != null else 0.0)),
		prover.resolution if prover != null and prover.resolution > 0.0 else 0.05)
	if meter != null and is_in_service(PUMP_METER_ID):
		meter.add_usage(nominal_15)
	var today: int = GameClock.get_day_index()
	farm_fuel_proving = {
		"day": today,
		"meter_reading": meter_reading,
		"prover_reading": prover_reading,
		"temp_c": temp_c,
	}
	farm_fuel_changed.emit()
	var line: String = "PROVER: Meter %s L, prover %s L at %s °C." % [
		SP811.number(meter_reading, 2), SP811.number(prover_reading, 2), SP811.number(temp_c, 1)]
	post_phone(line)
	return { "ok": true, "meter_reading": meter_reading, "prover_reading": prover_reading, "temp_c": temp_c, "day": today, "text": line, "reason": "" }


## Host: adjusts the pump meter against the prover can after a same-day proving run.
func adjust_pump_meter(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "The host handles the farm fuel pump."
	var who: String = _player(player_id)
	if not farm_fuel_actor_near_pump(who):
		return "Stand on foot beside the pump."
	if farm_fuel_proving.is_empty() or int(farm_fuel_proving.get("day", -1)) != GameClock.get_day_index():
		return "Prove the pump meter first today."
	var record: Dictionary = calibrate(PUMP_METER_ID, who, true, 0.0, "", true)
	if record.is_empty():
		return "The pump meter could not be calibrated."
	if record.get("refused", false):
		return str(record.get("reason", "The pump meter could not be calibrated."))
	farm_fuel_proving = {}
	farm_fuel_book = farm_fuel_tank
	farm_fuel_changed.emit()
	if record["traceable"]:
		post_phone("PUMP: Meter calibrated against the prover can. Next due day %d." % record["due_day"])
	else:
		post_phone("PUMP: Meter adjusted. Not traceable (%s)." % record["standard_problem"])
	return ""


## Check for a band crossing from before the drive to after both fuel use and
## gauge wear. Like steering, the gauge wears only on add_rover_usage calls.
func drain_rover_fuel(rover_id: String, metres: float, player_id: String = "", gauge_metres: float = 0.0) -> void:
	if FarmCommands.guest:
		return
	var previous: float = rover_fuel_reading(rover_id)
	if gauge_metres > 0.0 and is_in_service(FUEL_GAUGE_ID):
		_wear_by_distance(FUEL_GAUGE_ID, gauge_metres)
	if rover_id == "":
		return
	var before: float = rover_fuel_liters(rover_id)
	var after: float = RoverFuel.drained(before, metres, rover_capacity(rover_id, player_id))
	if before == after:
		return
	var tank: String = _tank_id(rover_id)
	# A valid imported save can already be at the limit with stale ids.
	if not rover_fuel.has(tank) and rover_fuel.size() >= MAX_KNOWN_GUESTS + 2:
		var known: Array[String] = farm_rover_ids()
		for rid: String in rover_fuel.keys():
			if rid != TUNNEL_ROVER and rid != ROVER and rid != lent_rover() and not rid in known:
				rover_fuel.erase(rid)
				_fuel_clues.erase(rid)
		if rover_fuel.size() >= MAX_KNOWN_GUESTS + 2:
			return
	_fuel_dips.erase(tank)
	rover_fuel[tank] = after
	var reading: float = rover_fuel_reading(rover_id)
	var band: int = RoverFuel.band(reading)
	var tagged: bool = is_tagged(FUEL_GAUGE_ID)  # then nothing below may quote or judge the gauge
	var changed: bool = band != RoverFuel.band(previous) and not tagged
	if changed:
		if band == RoverFuel.WARN:
			post_phone("TRACTOR: Fuel low. Less than a quarter tank left.")
		elif band == RoverFuel.FAIL:
			post_phone("TRACTOR: Fuel critical. Less than a tenth of a tank left.")
	if after > 0.0 and (after <= RoverFuel.COUGH_L or RoverFuel.is_empty(reading)):
		var heard: int = _fuel_clues.get(tank, 0)
		if after <= RoverFuel.COUGH_L and not (heard & FUEL_COUGH):
			heard |= FUEL_COUGH
			_fuel_clues[tank] = heard
			if reading > RoverFuel.COUGH_L and not tagged:
				post_phone("TRACTOR: The engine coughed. The gauge says %s. One of them is wrong." % RoverFuel.text(reading))
			else:
				post_phone("TRACTOR: The engine coughed. Time to find a can.")
		if RoverFuel.is_empty(reading) and not tagged and not (heard & FUEL_ZERO):
			_fuel_clues[tank] = heard | FUEL_ZERO
			post_phone("TRACTOR: The gauge says empty. The engine has declined to comment.")
	if previous != reading or RoverFuel.is_empty(after):
		fuel_changed.emit()


## A dry field or lent rover can be towed home.
func _zone_rover_empty() -> bool:
	return rover_zone != "" and RoverFuel.is_empty(rover_fuel_liters(TUNNEL_ROVER))


## True when solar-flare interference holds farm autopilot routes.
## A whole Orbital Silk-Spinner spool seated in the relay lifts the hold.
func autopilot_holding() -> bool:
	return is_flare_day(GameClock.get_day_index()) \
			and (is_tagged(DISH_ID) or not has_relay_spool(AUTOPILOT_FLARE_SPECIES))


## Reason shown in the Loom roster on flare days, or "" on normal days.
func autopilot_flare_reason() -> String:
	if not is_flare_day(GameClock.get_day_index()):
		return ""
	if is_tagged(DISH_ID):
		return "Flare: autopilot holding, relay dish tagged %s" % TagOut.TAG # [PLACEHOLDER]
	return "Silk-Spinner link: autopilot on" if has_relay_spool(AUTOPILOT_FLARE_SPECIES) else "Flare: autopilot holding"


## True if `rover_id` has an active route and is not away or held by a flare.
func is_autopilot_moving(rover_id: String) -> bool:
	return rover_routes.has(rover_id) and not rover_is_away(rover_id) and not autopilot_holding() and CoopRovers.driver(rover_id) == "" \
			and not RoverFuel.is_empty(rover_fuel_liters(rover_id))


## Host command: sets or clears an autopilot loop route for `rover_id`.
func set_rover_route(rover_id: String, stops: Array, player_id: String = "") -> String:
	var who: String = _player(player_id)
	if rover_id == "" or rover_id == TUNNEL_ROVER:
		return "Only farm rovers can run autopilot routes."
	if not rover_id in farm_rover_ids():
		return "Unknown rover."
	if not can_drive_rover(who, rover_id):
		return "You can only route your own rover."
	if stops.is_empty():
		clear_rover_route(rover_id)
		return ""
	if rover_is_away(rover_id):
		return "Rover is away."
	if CoopRovers.driver(rover_id) != "":
		return "Someone is driving the rover."
	if stops.size() < RoverAutopilot.MIN_STOPS or stops.size() > RoverAutopilot.MAX_STOPS:
		return "Pick %d to %d stops for a route." % [RoverAutopilot.MIN_STOPS, RoverAutopilot.MAX_STOPS]
	var clean_stops: Array[String] = []
	for stop: Variant in stops:
		if not stop is String or not RoverAutopilot.is_known_stop(stop as String):
			return "Unknown farm stop."
		clean_stops.append(stop as String)
	if clean_stops.count(clean_stops[0]) == clean_stops.size():
		return "Pick at least two different stops."
	# Match step_toward's horizontal travel, including the approach and closing leg.
	var here: Vector3 = parked_rover_transform(rover_id, Transform3D(Basis.IDENTITY, ROVER_START_ORIGIN)).origin
	var metres: float = 0.0
	for i: int in range(clean_stops.size() + 1):
		var target: Vector3 = RoverAutopilot.stop_position(clean_stops[i % clean_stops.size()])
		target.y = here.y
		metres += here.distance_to(target)
		here = target
	if is_tagged(FUEL_GAUGE_ID):
		return TagOut.refusal(self, FUEL_GAUGE_ID)
	var needed: float = RoverFuel.liters_for(metres, rover_capacity(rover_id))
	var reading: float = rover_fuel_reading(rover_id)
	if reading < needed:
		var cost: String = RoverFuel.text(needed)
		var gauge: String = RoverFuel.text(reading)
		# Short loops can round both sides to the same tenth.
		if cost == gauge:
			cost = SP811.number(ceilf(needed * 100.0) / 100.0, 2) + " L"
			gauge = SP811.number(floorf(reading * 100.0) / 100.0, 2) + " L"
		return "Not enough fuel for one loop: it needs %s and the gauge reads %s." % [cost, gauge]
	rover_routes[rover_id] = { "stops": clean_stops, "index": 0 }
	routes_changed.emit()
	return ""


## Clears `rover_id`'s autopilot route on the host.
func clear_rover_route(rover_id: String) -> void:
	if FarmCommands.guest:
		return
	if rover_routes.erase(rover_id):
		routes_changed.emit()


## Host tick: advances every routed farm rover toward its next stop.
func step_autopilot(delta_s: float) -> void:
	if FarmCommands.guest or delta_s <= 0.0 or rover_routes.is_empty():
		return
	var known: Array[String] = farm_rover_ids()
	var holding: bool = autopilot_holding()
	for rover_id: String in rover_routes.keys():
		# A route for a rover that is gone, away or driven goes, even on a flare day.
		if not rover_id in known or rover_is_away(rover_id) or CoopRovers.driver(rover_id) != "":
			clear_rover_route(rover_id)
			continue
		# An empty rover waits where it is and keeps its route.
		if holding or RoverFuel.is_empty(rover_fuel_liters(rover_id)):
			continue
		var route: Dictionary = rover_routes[rover_id]
		var stops: Array = route["stops"]
		var idx: int = clampi(int(route["index"]), 0, stops.size() - 1)
		var target_pos: Vector3 = RoverAutopilot.stop_position(str(stops[idx]))
		var current: Transform3D = parked_rover_transform(rover_id, Transform3D(Basis.IDENTITY, ROVER_START_ORIGIN))
		var step_result: Dictionary = RoverAutopilot.step_toward(current, target_pos, delta_s)
		park_rover(rover_id, step_result["transform"] as Transform3D)
		var metres: float = current.origin.distance_to((step_result["transform"] as Transform3D).origin)
		drain_rover_battery(rover_id, metres)
		drain_rover_fuel(rover_id, metres)
		if RoverFuel.is_empty(rover_fuel_liters(rover_id)):
			post_phone("AUTOPILOT: Out of fuel. Waiting to resume the route.")
		if step_result["arrived"]:
			route["index"] = (idx + 1) % stops.size()
			routes_changed.emit()  # once per leg, so a guest's Loom follows


## Where `rover_id` was parked; `fallback` if it has not been parked yet.
func parked_rover_transform(rover_id: String, fallback: Transform3D = Transform3D.IDENTITY) -> Transform3D:
	return rover_transforms.get(rover_id, fallback)


## Canonical farm rover id for `player_id`: the host/solo player keeps ROVER
## ("rover_1") so old saves and existing tests keep working; every other player
## gets "rover_<player_id>".
static func rover_id_for(player_id: String) -> String:
	if player_id == "" or player_id == HOST_PLAYER_ID:
		return ROVER
	return "rover_" + player_id


## The farm rover id owned by `player_id` ("" = local player).
func rover_for(player_id: String = "") -> String:
	var who: String = _player(player_id)
	for rid: String in rover_owners:
		if str(rover_owners[rid]) == who:
			return rid
	return rover_id_for(who)


## The owner player id of `rover_id`, or "" for the shared zone trip rover
## (TUNNEL_ROVER) or an unrecognised id.
func owner_of_rover(rover_id: String) -> String:
	if rover_id == "" or rover_id == TUNNEL_ROVER:
		return ""
	if rover_owners.has(rover_id):
		return str(rover_owners[rover_id])
	if rover_id == ROVER:
		return HOST_PLAYER_ID
	if rover_id.begins_with("rover_"):
		return rover_id.trim_prefix("rover_")
	return ""


## True if `player_id` may drive `rover_id`. The shared zone trip rover
## (TUNNEL_ROVER) may be driven by anyone in the zone; each farm rover may only
## be driven by its owner.
func can_drive_rover(player_id: String, rover_id: String) -> bool:
	if player_id == "" or rover_id == "":
		return false
	if rover_id == TUNNEL_ROVER:
		return true
	var owner: String = owner_of_rover(rover_id)
	if owner == "":
		return player_id == local_player_id
	return owner == player_id


## Every known farm rover id (host's ROVER first, then others sorted stably).
## Never includes TUNNEL_ROVER.
func farm_rover_ids() -> Array[String]:
	var ids: Array[String] = []
	for rid: Variant in rover_owners:
		var s: String = str(rid)
		if s != "" and s != TUNNEL_ROVER and not s in ids:
			ids.append(s)
	for rid: Variant in rover_transforms:
		var s: String = str(rid)
		if s != "" and s != TUNNEL_ROVER and not s in ids:
			ids.append(s)
	var mine: String = rover_for(local_player_id)
	if mine != "" and mine != TUNNEL_ROVER and not mine in ids:
		ids.append(mine)
	ids.sort()
	if ROVER in ids:
		ids.erase(ROVER)
		ids.push_front(ROVER)
	return ids


## Ensures `player_id` owns a farm rover and that it is parked at a non-overlapping
## start transform near ROVER_START_ORIGIN if it has never been parked yet.
## Returns the player's rover id.
func ensure_player_rover(player_id: String) -> String:
	var who: String = _player(player_id)
	if who == "" or who == MANAGER_ID:
		return ROVER
	var rid: String = rover_for(who)
	var changed: bool = false
	if rid == _orphaned_rover:
		_orphaned_rover = ""  # its owner is back: keep it
	if rover_owners.get(rid, "") != who:
		rover_owners[rid] = who
		changed = true
	if not rover_transforms.has(rid):
		rover_transforms[rid] = _rover_spawn_transform(who)
		# A brand-new rover gets one full spare. A key already present, including 0,
		# is an explicit can (or an explicit none) and must not be refilled.
		if rid != TUNNEL_ROVER and not rover_cans.has(rid):
			rover_cans[rid] = RoverFuel.CAN_L
			fuel_changed.emit()
		changed = true
	if changed:
		rovers_changed.emit()
	return rid


## Picks a clear, non-overlapping spawn transform near ROVER_START_ORIGIN for `player_id`.
func _rover_spawn_transform(player_id: String) -> Transform3D:
	var preferred: int = 0
	if player_id != HOST_PLAYER_ID:
		if player_id.begins_with("player_"):
			var suffix: String = player_id.trim_prefix("player_")
			if suffix.is_valid_int() and suffix.to_int() >= 2:
				preferred = suffix.to_int() - 1
			else:
				preferred = maxi(rover_owners.size(), 1)
		else:
			preferred = maxi(rover_owners.size(), 1)
	var cols: int = ROVER_SPAWN_OFFSETS.size()
	for attempt: int in 64:
		var slot: int = preferred + attempt
		@warning_ignore("integer_division")
		var row: int = slot / cols
		var col: int = slot % cols
		var xz := Vector2(
			ROVER_START_ORIGIN.x + ROVER_SPAWN_OFFSETS[col],
			ROVER_START_ORIGIN.z + float(row) * ROVER_ROW_STEP_M
		)
		if maxf(absf(xz.x), absf(xz.y)) > Terrain.HALF_M - 3.0:
			continue
		if Terrain.is_deep(xz) or HillDressing.clear_of_rocks(xz) != xz:
			continue
		var overlaps: bool = false
		for existing_id: Variant in rover_transforms:
			var eid: String = str(existing_id)
			if eid == TUNNEL_ROVER or rover_is_away(eid):
				continue
			var pos: Vector3 = (rover_transforms[existing_id] as Transform3D).origin
			if Vector2(pos.x, pos.z).distance_to(xz) < ROVER_MIN_GAP_M:
				overlaps = true
				break
		if not overlaps:
			return Transform3D(Basis.IDENTITY, Vector3(xz.x, Terrain.height(xz, dug) + ROVER_START_ORIGIN.y, xz.y))
	var fallback_xz := Vector2(ROVER_START_ORIGIN.x + ROVER_SPAWN_OFFSETS[preferred % cols], ROVER_START_ORIGIN.z)
	return Transform3D(Basis.IDENTITY, Vector3(fallback_xz.x, Terrain.height(fallback_xz, dug) + ROVER_START_ORIGIN.y, fallback_xz.y))


## The OIRM account (section 1.7): opened by sending OIRM a standard that was
## bought, for its first calibration there.
func has_oirm_account() -> bool:
	for trip: Dictionary in oirm_trips:
		# The Long Recal's pick-up is no account: the lab gate still opens that.
		if is_sample_oirm_trip(trip) or trip.get("recal", false):
			continue
		var sensor: DriftingSensor = get_sensor(trip["standard_id"])
		if sensor != null and sensor.tier >= 1:
			return true
	return false


## Why this standard's tier is not open yet, or "": the condition the tier has
## always had, then its lab level (section 3.4). The contract's discount opens
## nothing early: the standard it is for waits for its tier like any other.
func tier_problem(standard_id: String) -> String:
	if _is_contract_stock(standard_id) and KEPT_CONTRACT_SALE in lab_gates_kept:
		return ""
	var problem: String = _tier_condition_problem(standard_id)
	if problem != "":
		return problem
	var tier: int = get_sensor(standard_id).tier
	return lab_gate_problem("tier%d" % tier, "Tier %d equipment" % tier)


## "needs lab level 18" if the lab level is all that keeps this standard's tier
## shut, for the seller's list. "" if it is open or waits for something else.
func tier_lab_note(standard_id: String) -> String:
	if _tier_condition_problem(standard_id) != "" or tier_problem(standard_id) == "":
		return ""
	return lab_gate_note("tier%d" % get_sensor(standard_id).tier)


## The conditions a tier had before the lab level, which stay (section 10, 4).
func _tier_condition_problem(standard_id: String) -> String:
	if not tier1_unlocked:
		return "Tier 1 equipment needs a clean audit on file first."
	var tier: int = get_sensor(standard_id).tier
	if tier < 2:
		return ""
	if not has_oirm_account():
		return "Tier %d equipment needs an OIRM account: send a standard you bought for its first OIRM calibration." % tier
	if tier >= 3 and not traceable_lab:
		return "Tier 3 equipment needs Vance's traceable lab sign-off: two clean audits in a row."
	if tier >= 3 and not _has_oirm_certified_tier2():
		return "Tier 3 equipment needs a Tier 2 standard with a current OIRM certificate."
	return ""


func _has_oirm_certified_tier2() -> bool:
	for id: String in standard_ids():
		if (sensors[id] as DriftingSensor).tier == 2 and not at_oirm.has(id) and standard_problem(id) == "" \
				and certificates[id].get("issuer", "") == "OIRM":
			return true
	return false


func _is_bram_stock(standard_id: String) -> bool:
	return (sensors[standard_id] as DriftingSensor).seller == "bram" or _is_contract_stock(standard_id)


## Standards Bram stocks, in data order (owned ones included). Tier 2 and up
## show once their old condition holds, with the lab level they still need
## (tier_lab_note); the contract's standard shows from the day it is earned.
func bram_catalog() -> Array[String]:
	var ids: Array[String] = []
	for id: String in all_standard_ids():
		if _is_bram_stock(id) and ((sensors[id] as DriftingSensor).tier < 2 or owned_standards.has(id)
				or _is_contract_stock(id) or _tier_condition_problem(id) == ""):
			ids.append(id)
	return ids


## The contract standard Bram can sell once the contract is complete (and
## keeps listing as on the colony after it is bought).
func _is_contract_stock(standard_id: String) -> bool:
	return standard_id == contract_standard_id() and contract_state in ["complete", "fulfilled"]


## Bram's price in credits, after the contract discount once it applies.
## After Bram's one-use discount too, if `player_id` ("" = the local player)
## holds one and the standard is Bram's.
func standard_price_credits(standard_id: String, player_id: String = "") -> int:
	var sensor: DriftingSensor = get_sensor(standard_id)
	if sensor == null:
		return 0
	var price: int = sensor.price_credits
	if _is_contract_stock(standard_id):
		price = _discounted(price)
	if sensor.seller == "kestrel" and not _is_contract_stock(standard_id):
		price = roundi(price * npc_price_scale("kestrel"))
	return price * (100 - standard_discount_pct(standard_id, player_id)) / 100


## The percent off Bram's one-use discount takes from this standard for
## `player_id` now: 0 for a standard that is not Bram's (Kestrel's has none) or
## when none is held. It lowers the price only: the gates still apply.
func standard_discount_pct(standard_id: String, player_id: String = "") -> int:
	if get_sensor(standard_id) == null or not _is_bram_stock(standard_id) or one_use_count(ONE_USE_DISCOUNT, player_id) < 1:
		return 0
	return clampi(QuestEngine.one_use_pct(ONE_USE_DISCOUNT), 0, 100)


func _discounted(price: int) -> int:
	return price * (100 - contract_discount_pct()) / 100


## "250 CR + 2 crystal ore" for a standard's price.
func standard_price_text(standard_id: String, player_id: String = "") -> String:
	var sensor: DriftingSensor = get_sensor(standard_id)
	if sensor == null:
		return ""
	var off: int = standard_discount_pct(standard_id, player_id)
	return "%s CR + %d crystal ore%s" % [SP811.integer(standard_price_credits(standard_id, player_id)), sensor.price_ore,
		"" if off == 0 else " (%d %% off, one use)" % off]


## Why Bram can't sell this standard right now, or "" if he can.
func standard_purchase_problem(standard_id: String, player_id: String = "") -> String:
	var sensor: DriftingSensor = get_sensor(standard_id)
	if sensor == null or sensor.role != "standard" or not _is_bram_stock(standard_id):
		return "Bram doesn't stock that."
	return _purchase_problem(standard_id, player_id)


func _purchase_problem(standard_id: String, player_id: String = "") -> String:
	var sensor: DriftingSensor = get_sensor(standard_id)
	if owned_standards.has(standard_id):
		return "The %s is already on the colony." % sensor.short_name
	var gate: String = tier_problem(standard_id)
	if gate != "":
		return gate
	if credits < standard_price_credits(standard_id, player_id) or crystal_ore < sensor.price_ore:
		return "Costs %s; you have %s CR and %d crystal ore." % [
			standard_price_text(standard_id, player_id), SP811.integer(credits), crystal_ore]
	return ""


## Buys a standard from Bram (section 1.7). Returns "" on success, or
## the reason it can't happen. It arrives with a maker's certificate traceable
## to OIRM, valid for its first interval, and puts the units it calibrates in
## service (due one interval from today, with no calibration on record yet).
func buy_standard(standard_id: String, player_id: String = "") -> String:
	player_id = _player(player_id)
	var problem: String = standard_purchase_problem(standard_id, player_id)
	if problem != "":
		return problem
	var sensor: DriftingSensor = get_sensor(standard_id)
	var today: int = GameClock.get_day_index()
	# Bram's one-use discount comes off this price and is used up with it.
	var off: int = standard_discount_pct(standard_id, player_id)
	# New from the maker: adjusted against their own OIRM-traceable reference.
	var zeroed: Dictionary = _take_standard(standard_id, player_id)
	if off > 0 and _spend_one_use(ONE_USE_DISCOUNT, player_id):
		post_phone(QuestEngine.one_use_used_line(ONE_USE_DISCOUNT))
	sensor.cal_due_day = today + sensor.cal_interval_days
	var prefix: String = sensor.certificate_prefix if sensor.certificate_prefix != "" else "MKR"
	var issuer: String = sensor.maker if sensor.maker != "" else "the maker"
	var cert: Dictionary = _issue_certificate(standard_id, today, null, zeroed["as_left"], false, issuer, prefix)
	var service: Array = _put_units_in_service(standard_id)
	var text: String = "BRAM: One %s, still in the crate. Certificate %s from %s, good to day %d." % [
		sensor.short_name, cert["id"], issuer, cert["due_day"]]
	if service[0] != "":
		text += " Calibrate the %s against it before Vance's next visit." % service[0]
	post_phone(text + service[1])
	if standard_id == contract_standard_id() and contract_state == "complete":
		contract_state = "fulfilled"
		credibility_changed.emit(credibility)
	_award_lab_xp("buy_standard", player_id, calibration_xp_scale(standard_id))
	upgrades_changed.emit()
	oirm_changed.emit()
	return ""


## Pays for a standard and puts it on the colony, reading true. Returns the
## zeroing.
func _take_standard(standard_id: String, player_id: String = "") -> Dictionary:
	var sensor: DriftingSensor = get_sensor(standard_id)
	add_credits(-standard_price_credits(standard_id, player_id))
	crystal_ore -= sensor.price_ore
	ore_changed.emit(crystal_ore)
	owned_standards[standard_id] = GameClock.get_day_index()
	sensor.cal_interval_days = sensor.initial_interval_days if sensor.initial_interval_days > 0 \
		else int(_interval_cfg("initial_days", 5.0))
	var zeroed: Dictionary = sensor.zero(0.0)
	sensor.last_cal_day = GameClock.get_day_index()
	return zeroed


## Puts the units a bought standard calibrates in service (due one interval
## from today). Returns their names, and a line about the units it takes over
## from another standard.
func _put_units_in_service(standard_id: String) -> Array:
	var today: int = GameClock.get_day_index()
	var units: PackedStringArray = []
	# A unit this standard takes over was already in service: it moves to the
	# new standard but keeps its due day.
	var taken: Array[String] = []
	var takes_over: Variant = DataManager.get_value(DRIFT_TABLE, "instruments/%s/takes_over" % standard_id, [])
	if typeof(takes_over) == TYPE_ARRAY:
		for unit_id: Variant in takes_over:
			var unit: DriftingSensor = get_sensor(str(unit_id))
			if unit != null and unit.role == "unit" and unit.calibrated_by != standard_id:
				var was_in_service: bool = is_in_service(str(unit_id))
				unit.calibrated_by = standard_id
				if was_in_service:
					taken.append(str(unit_id))
	for id: String in all_unit_ids():
		var unit: DriftingSensor = sensors[id]
		if unit.calibrated_by != standard_id or id in taken or robot_of(id) != "":
			continue
		unit.cal_due_day = today + unit.cal_interval_days
		# Put in service today: the first calibration is not interval evidence.
		unit.last_cal_day = today
		unit.usage_since_cal = 0.0
		units.append(_mid_sentence(unit.short_name))
	var taken_text: String = ""
	if not taken.is_empty():
		var taken_names: PackedStringArray = []
		for id: String in taken:
			taken_names.append(_mid_sentence(instrument_name(id)))
		taken_text = " The %s now calibrates against it." % " and the ".join(taken_names)
	return [" and the ".join(units), taken_text]


func bram_line(section: String) -> String:
	var lines: Variant = DataManager.get_value(DISPATCH_TABLE, "npcs/bram/" + section)
	if typeof(lines) != TYPE_ARRAY or (lines as Array).is_empty():
		return ""
	# Only words: a guest's copy of the generator is the host's to draw from.
	return str((lines as Array).pick_random() if FarmCommands.guest else _pick(lines as Array))


func _on_day_started_regrow() -> void:
	fissures_changed.emit()


## The longest interval a unit may earn, in days: calibration_interval/max_days, or
## less when its drift reaches the guard band sooner (DriftingSensor.interval_limit_days).
## `driven_per_day`: metres a day, which only count for a unit that is also due by distance.
func interval_limit_days(instrument_id: String, driven_per_day: float = 0.0) -> int:
	var longest: int = int(_interval_cfg("max_days", 15.0))
	var sensor: DriftingSensor = get_sensor(instrument_id)
	return sensor.interval_limit_days(int(_interval_cfg("min_days", 2.0)), longest, driven_per_day) if sensor != null else longest


func _interval_cfg(key: String, fallback: float) -> float:
	return DataManager.get_number(DRIFT_TABLE, "calibration_interval/" + key, fallback)


func _schedule(key: String, fallback: float) -> float:
	return DataManager.get_number(DRIFT_TABLE, "audit_schedule/" + key, fallback)


# --- Webbing & silk -------------------------------------------------------------

## Webbing only goes on while the hygrometer is within MPE (green or amber),
## and, once the FM-3 puts it in service, the terrarium thermometer too
## (Ryan, 2026-11-22: "Like humidity"). Both use the true error, not the display.
func is_molt_paused() -> bool:
	return climate_tag_reason() != "" or not molt_pause_causes().is_empty()


## The quantities holding the webbing back, in display order: "temperature",
## "relative humidity". Empty while she webs.
func molt_pause_causes() -> PackedStringArray:
	var causes: PackedStringArray = []
	if is_in_service(THERMOMETER_ID) and not is_tagged(THERMOMETER_ID) \
			and get_sensor(THERMOMETER_ID).get_band() == DriftingSensor.Band.OUT_OF_TOLERANCE:
		causes.append("temperature")
	if not is_tagged(HYGROMETER_ID) and hygrometer.get_band() == DriftingSensor.Band.OUT_OF_TOLERANCE:
		causes.append("humidity")
	return causes


## What holds her webbing when the displays read fine: no instrument, amount or direction.
const UNSETTLED: String = "she isn't settled"  # [PLACEHOLDER]


## Why nobody webs while a climate instrument is tagged, or "". It comes before any climate
## check, so it says nothing about how the tagged one reads.
func climate_tag_reason() -> String:
	var tagged: PackedStringArray = []
	for id: String in [THERMOMETER_ID, HYGROMETER_ID]:
		if is_in_service(id) and is_tagged(id):
			tagged.append(_mid_sentence(instrument_name(id)))
	return "" if tagged.is_empty() else "%s tagged %s" % [" and ".join(tagged), TagOut.TAG] # [PLACEHOLDER]


## "temperature and humidity out of range", or "" while she webs.
func molt_pause_reason() -> String:
	if climate_tag_reason() != "":
		return climate_tag_reason()
	return _out_of_range(molt_pause_causes())


static func _out_of_range(causes: PackedStringArray) -> String:
	return "" if causes.is_empty() else " and ".join(causes) + " out of range"


## What a screen may say holds a tank's webbing ("" is the main tank). molt_pause_reason() and
## enclosure_pause_reason() go by the true climate; this names a cause only when that instrument's
## display shows it too. Otherwise the spider is the clue (SpiderMood) and the words stay vague.
func shown_pause_reason(species_id: String = "") -> String:
	var main: bool = species_id == ""
	var why: String = molt_pause_reason() if main else enclosure_pause_reason(species_id)
	var causes: PackedStringArray = molt_pause_causes() if main else _enclosure_causes(species_id)
	if why == "" or why != _out_of_range(causes):
		return why  # nothing holds it, a tag, or a value not set
	var shown: PackedStringArray = []
	for row: Array in [["temperature", THERMOMETER_ID, "temp_tolerance_c"], ["humidity", HYGROMETER_ID, "humidity_tolerance_pct"]]:
		var sensor: DriftingSensor = get_sensor(row[1])
		var reads_out: bool = (sensor.get_observed_band() == DriftingSensor.Band.OUT_OF_TOLERANCE if main
			else not _tolerates(species_id, row[2], sensor.observed_error))
		if row[0] in causes and reads_out:
			shown.append(row[0])
	return UNSETTLED if shown.is_empty() else _out_of_range(shown)


## Nobody takes silk from one that is molting or still soft: it waits for her.
func is_spool_ready() -> bool:
	return molt_stage == MoltStage.MOLTED and not Molts.leave_her_be(self, String(dome_species_id))


## How long one spool of webbing takes. The spiders are the farm's, so the best Husbandry of any
## player the farm knows shortens it [ASSUMPTION], on the host and a guest alike.
func molt_days() -> float:
	return PLAYTEST_MOLT_DAYS * best_skill_factor("molt_time")


## One tank's webbing time: molt_days(), a little shorter on a bed its spider likes (slice 382).
func tank_molt_days(tank_key: String) -> float:
	var species: String = String(dome_species_id) if tank_key == "main" else tank_key
	return molt_days() * Substrates.factor(tank_substrates.get(tank_key, ""), species)


## The tank's bed as one more status line, or "" on bare soil.
func substrate_line(tank: String) -> String:
	if not tank_substrates.has(tank):
		return ""
	var label: String = Substrates.bed(tank_substrates[tank])["name"]
	var factor: float = tank_molt_days(tank) / molt_days()
	return "\n" + label + (" - " + Substrates.sooner(factor) if factor < 1.0 else "")


## Buys one bed from Lin for the farm's stock. "" when done, otherwise the reason.
func buy_substrate(id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host buys substrate."
	var problem: String = npc_reach_problem("lin", player_id)
	if problem != "":
		return problem
	var row: Dictionary = Substrates.bed(id)
	if row.is_empty():
		return "Lin does not sell that substrate."
	var price: int = int(row["price"])
	if credits < price:
		return "Needs %s CR; the wallet holds %s." % [SP811.integer(price), SP811.integer(credits)]
	add_credits(-price)
	substrate_stock[id] = substrate_stock.get(id, 0) + 1
	substrates_changed.emit()
	return ""


## Lays one bed from stock in a dome tank. "" when done, otherwise the reason.
func lay_substrate(tank: String, id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host lays substrate."
	if not Substrates.has_tank(tank, enclosures):
		return "That spider has no occupied tank in the dome."
	if Substrates.bed(id).is_empty():
		return "Unknown substrate."
	if tank_substrates.get(tank, "") == id:
		return "That substrate is already in this tank."
	var count: int = substrate_stock.get(id, 0)
	if count <= 0:
		return "None of that substrate is left in stock."
	if count == 1:
		substrate_stock.erase(id)
	else:
		substrate_stock[id] = count - 1
	tank_substrates[tank] = id  # The previous bed goes to compost.
	substrates_changed.emit()
	if id == "frontier_moss":
		_count_quest_action(_player(player_id), QuestEngine.LAY_FRONTIER_MOSS)
	_award_bed_xp(_player(player_id))
	return ""


## Beds cost only credits, so a player's Husbandry XP from laying them is capped per day, at a
## share of the XP between their level and the next. Past it a bed still counts as laid.
func _award_bed_xp(who: String) -> void:
	if who == MANAGER_ID:
		return
	var source: Dictionary = DataManager.get_record(SKILLS_TABLE, "lay_substrate", "xp_sources")
	var skill: String = str(source.get("skill", ""))
	var level: int = skill_level(skill, who)
	var cap: int = roundi((xp_for_level(level + 1) - xp_for_level(level)) * Substrates.xp_day_share())
	var day: int = GameClock.get_day_index()
	var today: Dictionary = (action_counts.get_or_add(who, {}) as Dictionary).get_or_add(BED_XP_TODAY, { "count": day, "xp": 0 })
	if int(today["count"]) != day:
		today["count"] = day
		today["xp"] = 0
	var gained: int = clampi(cap - int(today["xp"]), 0, int(source.get("xp", 0)))
	if gained == 0:
		_count_quest_action(who, "lay_substrate")
		return
	today["xp"] = int(today["xp"]) + gained
	add_skill_xp(who, skill, gained, "lay_substrate")


## "WEBBING  40 %", what pauses it, that the spool is ready, or that she is molting.
func molt_text() -> String:
	var molting: String = Molts.STATUS.get(Molts.stage(self, String(dome_species_id)), "")
	if molting != "":
		return molting
	var away: String = Pairing.busy_reason(self, String(dome_species_id))
	return _molt_line(molt_progress, molt_stage, away if away != "" else shown_pause_reason())


static func _molt_line(progress: float, at: MoltStage, pause_reason: String) -> String:
	if at == MoltStage.MOLTED:
		return "SILK READY: click the tank"
	return ("WEBBING PAUSED: " + pause_reason if pause_reason != ""
		else "WEBBING  %s %%" % SP811.number(progress * 100.0, 0))


static func _molt_stage_at(progress: float) -> MoltStage:
	if progress >= 1.0:
		return MoltStage.MOLTED
	return MoltStage.PRE_MOLT if progress >= PRE_MOLT_AT else MoltStage.ACTIVE


func _on_clock_ran_npc_rounds(delta_days: float) -> void:
	tick_npc_rounds(delta_days * GameClock.seconds_per_day)


## True while this character is somewhere to be seen: Kestrel only at the dome on a flare night.
func npc_present(id: String) -> bool:
	return NpcRounds.has(id) and (not NpcRounds.flare_only(id) or kestrel_present())


func _mark_npc_detours_dirty() -> void:
	_npc_detour_dirty = true


## A farm put in place brings figures that already stand right among its own buildings.
func _start_npc_detours_over() -> void:
	_npc_detour_dirty = true
	_npc_detour_key = []


## The character's way round what players built (NpcDetours), {} to walk as authored.
func npc_detour(id: String) -> Dictionary:
	_ensure_npc_detours()
	return _npc_detours.get(id, {})


## Goes up whenever a detour changes.
func npc_detour_revision() -> int:
	_ensure_npc_detours()
	return _npc_detour_revision


## Works the detours out again, but only once something they depend on has changed.
func _ensure_npc_detours() -> void:
	if not _npc_detour_dirty:
		return
	_npc_detour_dirty = false
	var broken: Array[StringName] = BOULDERS.filter(is_boulder_broken)
	var key: Array = [world_seed, broken, NpcDetours.built_cells(structures, stone_pieces)]
	if key == _npc_detour_key:
		return
	var fresh: bool = _npc_detour_key.is_empty()
	_npc_detour_key = key
	var built: Array[Rect2] = NpcDetours.built_rects(structures, stone_pieces)
	var fixed: Array[Rect2] = Structures.fixed_solids(world_seed, broken)
	var old: Dictionary = _npc_detours
	_npc_detours = {}
	for id: String in NpcRounds.ids():
		var detour: Dictionary = NpcDetours.compute(NpcRounds.route_points(id), built, fixed)
		if not detour.is_empty():
			_npc_detours[id] = detour
	if _npc_detours == old:
		return
	_npc_detour_revision += 1
	# A guest's figures come from the host, who has done this already.
	if fresh or FarmCommands.guest:
		return
	for id: String in npc_rounds:
		if npc_rounds[id] is Dictionary:
			npc_rounds[id] = NpcRounds.carried(npc_rounds[id], id, GameClock.get_hour(), old.get(id, {}), _npc_detours.get(id, {}))


## The farm figures' ground places, for building refusals.
func _npc_farm_places() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for id: String in NpcRounds.ids():
		var pose: Dictionary = npc_pose(id)
		if pose.get("zone") == NpcRounds.FARM:
			out.append(pose["at"])
	return out


# `keep` is a player whose screen stays open: a host opening or ending a session.
func _clear_visits(keep: String = "") -> void:
	for who: String in _coffee_shifts.keys():
		if who != keep:
			_coffee_forget(who)
	for held: Dictionary in [_last_shift, _talks, _last_talk, _prompts]:
		for who: String in held.keys():
			if who != keep:
				held.erase(who)
	for key: Array in _talk_times.keys():
		if keep == "" or key[1] not in ["", keep]:
			_talk_times.erase(key)


func _end_visit(who: String) -> void:
	if _coffee_shifts.has(who):
		_coffee_forget(who)
	_talks.erase(who)
	_prompts.erase(who)


# The dome is a point and click room. Everybody sees it from this camera.
func _listener(id: String, who: String) -> Vector2:
	var pose: Dictionary = npc_pose(id)
	if pose.is_empty() or place_of(who) != pose.zone or who not in players_present() or who == MANAGER_ID or robots.has(who) or _in_transit.has(who) or _walkers().is_in_area(who):
		return Vector2.INF
	if pose.zone == NpcRounds.DOME:
		return Vector2(0.0, 6.5)
	var at: Variant = standing_at(who)
	if at is Vector3:
		var here := Vector2(at.x, at.z)
		var slack: float = CoopWalkers.AREA_SLACK_M if who != local_player_id else 0.0
		if here.distance_to(pose.at) <= NpcRounds.TALK_M + slack:
			return here
	return Vector2.INF


## Whether this screen's player is near enough for `id` to wait for them. A phone call is not.
func npc_in_reach(id: String) -> bool:
	return _listener(id, local_player_id).is_finite()


# Saying the same prompt again changes nothing: it uses the usual bystander timer.
func npc_prompt(id: String, player_id: String) -> bool:
	if FarmCommands.guest:
		return false
	if id == "":
		return _prompts.erase(player_id)
	if not _walkers().is_out_on_farm(player_id) or place_of(player_id) != ZonePresence.FARM or not _listener(id, player_id).is_finite():
		return false
	_prompts[player_id] = id
	return true


# Zero opens a screen, increasing numbers refresh it, -1 closes only that screen.
func npc_conversation(id: String, token: int, pulse: int, player_id: String) -> bool:
	if FarmCommands.guest or token <= 0 or not NpcRounds.has(id):
		return false
	var talk: Dictionary = _talks.get(player_id, {})
	var now: int = Time.get_ticks_msec()
	if pulse == 0:
		# A newer screen takes over from one whose close was lost.
		if token <= _last_talk.get(player_id, 0):
			return false
		var at: Vector2 = _listener(id, player_id)
		if not at.is_finite():
			return false
		var until: int = _talk_until(id, player_id, now)
		if now >= until:
			return false
		_last_talk[player_id] = token
		talk = {"id": id, "token": token, "until": until, "at": at}
		_talks[player_id] = talk
		if not npc_rounds.has(id):
			var pose: Dictionary = npc_pose(id)
			npc_rounds[id] = {"s": pose.s, "side": pose.side, "held": 0.0, "day": GameClock.get_day_index(), "yaw": pose.yaw}
	elif talk.get("token") != token or talk.id != id:
		return false
	elif pulse == -1:
		return _talks.erase(player_id)
	elif pulse <= talk.pulse or not _still_talking(player_id, talk, now):
		return false
	talk.pulse = pulse
	talk.expiry = now + TALK_TIMEOUT_MS
	for key: Array in [[id, player_id], [id, ""]]:
		_talk_times[key].rest = now + TALK_REST_MS
	return true


# When a hold opened now must end. A new token goes on with the time of the last one.
func _talk_until(id: String, who: String, now: int) -> int:
	for key: Array in _talk_times.keys():
		if now >= _talk_times[key].rest:
			_talk_times.erase(key)
	var fresh: int = now + TALK_REST_MS
	var own: Dictionary = _talk_times.get_or_add([id, who], {"until": now + TALK_LIMIT_MS, "rest": fresh})
	var everybody: Dictionary = _talk_times.get_or_add([id, ""], {"until": now + TALK_LIMIT_ALL_MS, "rest": fresh})
	return mini(own.until, everybody.until)


# Lasts while the player is in reach, so a rover may still roll to a stop.
func _still_talking(who: String, talk: Dictionary, now: int) -> bool:
	if now >= talk.expiry or now >= talk.until:
		return false
	var at: Vector2 = _listener(talk.id, who)
	if at.is_finite():
		talk.at = at
	return at.is_finite()


func _talk_targets() -> Dictionary:
	var targets: Dictionary = {}
	if _talks.is_empty():
		return targets
	for who: String in _talks.keys():
		var talk: Dictionary = _talks[who]
		if not _still_talking(who, talk, Time.get_ticks_msec()):
			_talks.erase(who)
		else:
			targets.get_or_add(talk.id, who)
	return targets


## Host: walks Bram, Dr. Lin and Kestrel on by `seconds` of the running clock (so not
## while paused). Guests never do: theirs comes in the farm snapshot. It needs no scene:
## the figures walk on while the host is in the dome or away.
func tick_npc_rounds(seconds: float) -> void:
	if FarmCommands.guest or not is_finite(seconds) or seconds <= 0.0:
		return
	var hour: float = GameClock.get_hour()
	var day: int = GameClock.get_day_index()
	_ensure_npc_detours()  # a change of detour remaps the states before they step
	_npc_scan_in -= seconds
	var looked: bool = false
	var targets: Dictionary = _talk_targets()
	for id: String in NpcRounds.ids():
		if not npc_present(id):
			npc_rounds.erase(id)
			continue
		var before: Variant = npc_rounds.get(id)
		var state: Dictionary = before if before is Dictionary else {}
		if targets.has(id):
			# Keep the leg and side step across dawn. Resume toward the current
			# stop at walking speed, using the same detours and obstacle checks.
			var listener: String = targets[id]
			var way: Vector2 = _talks[listener].at - npc_pose(id).at
			state.day = day
			if not way.is_zero_approx():
				state.yaw = atan2(way.x, way.y)
			# The ordinary wait runs alongside a talk. Never skip a rover check.
			state.held = minf(NpcRounds.WAIT_S, state.held + seconds) if _walkers().is_out_on_farm(listener) else 0.0
			continue
		# Only a figure out on the farm has anything to step round.
		if not looked and not state.is_empty() and NpcRounds.point_at(id, float(state.get("s", 0.0)), npc_detour(id)).get("zone") == NpcRounds.FARM:
			looked = true
			if _npc_scan_in <= 0.0:
				_npc_scan_in = NPC_SCAN_S
				_look_for_npc_obstacles()
		var prompt := Vector2.INF
		for who: String in _prompts.keys():
			if _prompts[who] == id:
				if _walkers().is_out_on_farm(who):
					prompt = _listener(id, who)
				if prompt.is_finite():
					break
				_prompts.erase(who)
		npc_rounds[id] = NpcRounds.step(state, id, hour, day, seconds, _npc_vehicles, _npc_people, npc_detour(id), prompt)


## The farm rovers on the farm and the players on foot there, as (x, z). Riders and
## anyone walking a zone or an on-foot area are not in the figures' way.
func _look_for_npc_obstacles() -> void:
	_npc_vehicles.clear()
	_npc_people.clear()
	for rover_id: String in farm_rover_ids():
		if rover_is_away(rover_id):
			continue
		var at: Variant = _rover_pose_now(rover_id)
		if at is Vector3 and (at as Vector3).is_finite():
			_npc_vehicles.append(Vector2((at as Vector3).x, (at as Vector3).z))
	var out: Variant = _walkers().get("out")
	if not out is Dictionary:
		return
	for pose: Variant in (out as Dictionary).values():
		if pose is Array and (pose as Array).size() >= 3 and (pose[0] is float or pose[0] is int) and (pose[2] is float or pose[2] is int) \
				and is_finite(float(pose[0])) and is_finite(float(pose[2])):
			_npc_people.append(Vector2(float(pose[0]), float(pose[2])))


## Where to draw a character: { "zone": "farm" or "dome", "at": Vector2 (x, z), "s", "side",
## "walking": bool, "yaw" } (NpcRounds.pose). The hour's stop when it has not been walked
## yet; {} when it is not there (Kestrel off a flare night) or is no character.
func npc_pose(id: String) -> Dictionary:
	if not npc_present(id) or (id == "lin" and BurrowVisits.lin(self) != ""):
		return {}
	# The detour first: a change of detour remaps the state it then reads.
	var detour: Dictionary = npc_detour(id)
	var pose: Dictionary = NpcRounds.pose(npc_rounds.get(id), id, GameClock.get_hour(), detour)
	for talk: Dictionary in _talks.values():
		if talk.id == id:
			pose.walking = false
	return pose


func _on_clock_ran_coffee_truck(delta_days: float) -> void:
	tick_coffee_truck(delta_days * GameClock.seconds_per_day)


## Host: drives the iced coffee truck on by `seconds` of the running clock. Guests never do:
## theirs comes in the farm snapshot. A jump of the clock (sleep) is caught by the next tick.
func tick_coffee_truck(seconds: float) -> void:
	if FarmCommands.guest or not is_finite(seconds) or seconds <= 0.0:
		return
	if not _coffee_shifts.is_empty():
		_coffee_sweep()
		if CoffeeTruck.jumped(coffee_truck, GameClock.elapsed_days, seconds, GameClock.seconds_per_day):
			for who: String in _coffee_shifts.keys():
				_coffee_forget(who)
		elif not _coffee_shifts.is_empty():
			# Keep even a truck serving just short of the plaza exactly here.
			coffee_truck.clock = GameClock.elapsed_days
			return
	# Read every tick: a place half a second old is up to 2 m behind the truck.
	_truck_people.clear()
	_truck_vehicles.clear()
	for rover_id: String in farm_rover_ids():
		if rover_is_away(rover_id):
			continue
		var at: Variant = _rover_pose_now(rover_id)
		if at is Vector3 and (at as Vector3).is_finite():
			_truck_vehicles.append(Vector2((at as Vector3).x, (at as Vector3).z))
	var out: Variant = _walkers().get("out")
	if out is Dictionary:
		for pose: Variant in (out as Dictionary).values():
			if pose is Array and (pose as Array).size() >= 3 and (pose[0] is float or pose[0] is int) and (pose[2] is float or pose[2] is int) \
					and is_finite(float(pose[0])) and is_finite(float(pose[2])):
				_truck_people.append(Vector2(float(pose[0]), float(pose[2])))
	coffee_truck = CoffeeTruck.step(coffee_truck, GameClock.elapsed_days, seconds, _truck_people, _truck_vehicles, _npc_farm_places(), coffee_order_open(), GameClock.seconds_per_day)


## Where the truck is: { "at": Vector2, "yaw", "s", "lift", "driving", "held", "hopping", "stop",
## "serving": bool, "hatch": Vector2 } (CoffeeTruck.pose); {} when the route cannot be built.
func coffee_truck_pose() -> Dictionary:
	return CoffeeTruck.pose(coffee_truck, GameClock.get_hour())


## { "now": text, "next": text } for the timetable posts and the hatch sign.
func coffee_truck_status() -> Dictionary:
	var pose: Dictionary = coffee_truck_pose()
	var list: Array[Dictionary] = CoffeeTruck.stops()
	if pose.is_empty() or list.is_empty():
		return { "now": "", "next": "" }
	var here: Dictionary = {}
	var ahead: Dictionary = {}
	var day_now: float = CoffeeTruck.day_hour(GameClock.elapsed_days)
	for stop: Dictionary in list:
		if stop["id"] == pose["stop"]:
			here = stop
	# Held up or hopping on the road it is still on its way to the stop its pose names.
	var parked: bool = bool(pose["serving"]) or not (bool(pose["driving"]) or bool(pose["held"]) or bool(pose["hopping"]))
	for i: int in list.size():
		if list[i]["id"] == pose["stop"]:
			ahead = list[(i + 1) % list.size()] if parked else list[i]
	var now_text: String = "Driving to %s" % str(here.get("name", ""))
	if here.get("id", "") == CoffeeTruck.HOME and parked:
		now_text = "Home for the night at %s" % str(here.get("name", ""))
	elif bool(pose["serving"]):
		now_text = "Parked at %s until %s" % [str(here["name"]), _truck_clock(float(here["until"]))]
	elif bool(pose["hopping"]):
		now_text = "Hopping out of the way"
	var next_text: String = "Next: %s, about %s" % [str(ahead.get("name", "")), _truck_clock(float(ahead.get("arrive", 0.0)))] if not ahead.is_empty() and day_now >= 0.0 else ""
	return { "now": now_text, "next": next_text }


static func _truck_clock(hour: float) -> String:
	return CoffeeTruck.clock_text(hour)


func _tick_molt(delta_days: float) -> void:
	_tick_enclosures(delta_days)
	if molt_stage == MoltStage.MOLTED or is_molt_paused() or Pairing.is_busy(self, String(dome_species_id)):
		return
	molt_progress = minf(1.0, molt_progress + delta_days * SpiderCare.pace(self, SpiderCare.MAIN) / tank_molt_days("main"))
	molt_stage = _molt_stage_at(molt_progress)
	molt_changed.emit(molt_progress, molt_stage)


## Picks up the spool from a tank whose web is thick enough, and she starts over.
## With `by_robot` a robot does it to that player's program, which trains no
## one's hands: only Robotics XP [ASSUMPTION].
func collect_spool(player_id: String = "", by_robot: bool = false, damaged: bool = false) -> bool:
	if not is_spool_ready():
		return false
	_add_spool(dome_species_id, damaged)
	exuvia_until_day = 0
	molt_progress = 0.0
	molt_stage = MoltStage.ACTIVE
	_award_xp("robot_job" if by_robot else "collect_spool", player_id)
	_award_lab_xp("lab_spool", player_id)
	silk_changed.emit(optical_silk_spools)
	molt_changed.emit(molt_progress, molt_stage)
	return true


func _add_spool(species_id: StringName, damaged: bool = false) -> void:
	optical_silk_spools += 1
	_spool_species.append(species_id)
	_spool_damaged.resize(_spool_species.size())
	_spool_damaged[-1] = damaged


func _is_spool_damaged(index: int) -> bool:
	return index < _spool_damaged.size() and _spool_damaged[index]


func damaged_spools() -> int:
	return _spool_damaged.count(true)


## "3", or "3 (1 DAMAGED)".
func spool_count_text() -> String:
	if damaged_spools() == 0:
		return SP811.integer(optical_silk_spools)
	return "%s (%s DAMAGED)" % [SP811.integer(optical_silk_spools), SP811.integer(damaged_spools())]


## Takes a spool out of stock [ASSUMPTION]: a damaged one before a whole one and the
## least lag cut first, or whole and the most. Of those alike, the oldest.
## Returns its species and whether it is damaged.
func _take_spool(damaged_first: bool) -> Array:
	optical_silk_spools -= 1
	if _spool_species.is_empty():
		return [dome_species_id, false]
	var index: int = -1
	for i: int in _spool_species.size():
		if _is_spool_damaged(i) == damaged_first and (index < 0 or _is_taken_before(i, index, damaged_first)):
			index = i
	if index < 0:
		# Spools with no species listed are whole.
		if not damaged_first and _spool_species.size() <= optical_silk_spools:
			return [dome_species_id, false]
		index = 0
		for i: int in _spool_species.size():
			if _is_taken_before(i, index, damaged_first):
				index = i
	var taken: Array = [_spool_species[index], _is_spool_damaged(index)]
	_spool_species.remove_at(index)
	if index < _spool_damaged.size():
		_spool_damaged.remove_at(index)
	return taken


func _is_taken_before(index: int, other: int, least_first: bool) -> bool:
	var mult: float = _lag_mult_for(_spool_species[index], _is_spool_damaged(index))
	var other_mult: float = _lag_mult_for(_spool_species[other], _is_spool_damaged(other))
	return mult > other_mult if least_first else mult < other_mult


# --- Caught tarantulas ----------------------------------------------------------

## The one way a tarantula joins the dome: caught once, and kept for good. Not a
## farm command: only the host's own game decides a catch. False if it can't be caught.
func catch_species(species_id: String, origin: String = "") -> bool:
	if FarmCommands.guest or not StringName(species_id) in CATCHABLE or is_caught(species_id):
		return false
	enclosures[species_id] = { "molt_progress": 0.0, "molt_stage": int(MoltStage.ACTIVE), "exuvia_until_day": 0 }
	if (species_id == TERRACOTTA_KNEE and origin == ORIN_ORIGIN) or origin == KESTREL_ORIGIN:
		enclosure_origins[species_id] = origin
	enclosures_changed.emit()
	return true


## Today's caught strays as { "day", "ids" }, or {} when the record is another day's.
func _strays_today() -> Dictionary:
	if strays_caught.is_empty() or int(strays_caught.get("day", -1)) != GameClock.get_day_index():
		return {}
	return strays_caught.duplicate(true)


## The indices of the service-tunnel strays caught today.
func strays_caught_today() -> Array[int]:
	var out: Array[int] = []
	out.assign(_strays_today().get("ids", []))
	return out


## Host: the player catches one of today's strays in Phobos's service tunnel. `player_id` is
## filled in from the connection (FarmCommands). `stray_index` is the stray's spot
## (PhobosServiceTunnel.stray_indices_for_day) and `layout_day` the day the player's screen drew
## it from, so a screen still on yesterday's strays is refused. Returns "" or why not. The
## player must be away on Phobos (nothing tracks hub versus tunnel, and the tunnel is the only
## part of Phobos with strays [PLACEHOLDER]). One catch per stray per day, and the stray is
## gone for everyone. The first Runner caught goes to a tank of its own in the dome, marked as
## station stock; later catches find the tank already there (one tank a species, as for any
## find), so they are let go on the spot but still count, so every player's Strays quest can
## finish. A catch is counted for who made it (action_counts, STRAY_COUNT, with no XP).
func catch_stray(stray_index: int, layout_day: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host decides a catch."
	var who: String = _player(player_id)
	var day: int = GameClock.get_day_index()
	if place_of(who) != Shuttle.PHOBOS:
		return "Strays are in the Phobos service tunnel."
	if layout_day != day:
		return "That was yesterday's tunnel. Look again."
	if not stray_index in PhobosServiceTunnel.stray_indices_for_day(day):
		return "There is no stray there."
	if stray_index in strays_caught_today():
		return "That one is already caught."
	var ids: Array = _strays_today().get("ids", [])
	ids.append(stray_index)
	strays_caught = { "day": day, "ids": ids }
	if catch_species(String(RUNNER)):
		enclosure_origins[String(RUNNER)] = STATION_ORIGIN
		post_phone("A Banded Regolith Runner. %s. It is kept for the dome." % STATION_LINE)
	if who != MANAGER_ID:
		var done: Dictionary = (action_counts.get_or_add(who, {}) as Dictionary).get_or_add(STRAY_COUNT, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
		_count_quest_action(who, FIND_PREFIX + Shuttle.PHOBOS + ":" + String(RUNNER))
	strays_changed.emit()
	return ""


## Host: the three quests follow one another while the players are at the bench.
func hullabaloo_quests() -> void:
	if FarmCommands.guest:
		return
	if QuestEngine.update(self, players_present(), true, {}, HullabalooCase.QUESTS):
		quests_changed.emit()


func hullabaloo_talk(speaker: String, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var said: String = HullabalooCase.talk(self, speaker, who)
	if speaker == Hullabaloo.BUNTING and not FarmCommands.guest and place_of(who) == Shuttle.HULLABALOO:
		talk_to_npc(speaker, who)
	return said


func hullabaloo_take(piece_id: String, player_id: String = "") -> String:
	return HullabalooCase.take(self, piece_id, _player(player_id))


func hullabaloo_test(piece_id: String, test_id: String, answer: float, player_id: String = "") -> Dictionary:
	return HullabalooCase.test_piece(self, piece_id, test_id, answer, _player(player_id))


func loud_lend(player_id: String = "") -> String:
	return LoudCase.lend(self, _player(player_id))


func loud_correct(answer: float, player_id: String = "") -> Dictionary:
	return LoudCase.correct(self, answer, _player(player_id))


func loud_level(answer: float, player_id: String = "") -> Dictionary:
	return LoudCase.level(self, answer, _player(player_id))


func loud_power(pick: int, player_id: String = "") -> Dictionary:
	return LoudCase.power(self, pick, _player(player_id))


func loud_crowd(answer: float, player_id: String = "") -> Dictionary:
	return LoudCase.crowd(self, answer, _player(player_id))


func loud_show(player_id: String = "") -> String:
	return LoudCase.show_numbers(self, _player(player_id))


func knob_start(player_id: String = "") -> String:
	return KnobCase.start(self, _player(player_id))


func knob_read(pos: int, player_id: String = "") -> Dictionary:
	return KnobCase.read(self, pos, _player(player_id))


func knob_predict(value: float, player_id: String = "") -> Dictionary:
	return KnobCase.answer(self, "predict", value, _player(player_id))


func knob_label(value: float, player_id: String = "") -> Dictionary:
	return KnobCase.answer(self, "label", value, _player(player_id))


func knob_log(pos: int, player_id: String = "") -> Dictionary:
	return KnobCase.answer(self, "log", pos, _player(player_id))


func knob_turn(player_id: String = "") -> Dictionary:
	return KnobCase.turn(self, _player(player_id))


func knob_choose(pick: String, previous: String, player_id: String = "") -> Dictionary:
	return KnobCase.choose(self, pick, previous, _player(player_id))


func play_it_back(day: int, slot: int, notes: String, player_id: String = "") -> Dictionary:
	var who := _player(player_id)
	var walkers := _walkers()
	var pose: Variant = walkers.moon_poses(Shuttle.HULLABALOO).get(who)
	var reach := Chimes.REACH + (0.0 if who == HOST_PLAYER_ID else CoopWalkers.AREA_SLACK_M)
	if FarmCommands.guest or (who != HOST_PLAYER_ID and who not in guest_ids.values()) or walkers.is_riding(who) \
			or who in CoopBeds.in_bed or place_of(who) != Shuttle.HULLABALOO or depth_of(who) != 0 \
			or not CoopWalkers.is_pose(pose) or pose.size() != 5 \
			or not CoopWalkers.spot(pose).distance_to(HullabalooTown.spot(Chimes.AT)) <= reach:
		return {"ok": false, "reason": "Stand by the chimes."}
	var players: Dictionary = chimes.get("players", {}).duplicate()
	var row: Dictionary = players.get(who, {})
	if day < 0 or day != GameClock.get_day_index() or day < row.get("day", 0):
		return {"ok": false, "reason": Chimes.NEW_DAY}
	if slot < 0 or slot >= Chimes.LENGTHS.size() or notes.length() != Chimes.LENGTHS[slot] or notes != Chimes.tune(world_seed, day, slot):
		return {"ok": false, "reason": "Check the tune again."}
	var mask := Chimes.mask(row, day)
	if mask & (1 << slot):
		return {"ok": false, "reason": Chimes.SAVED}
	mask |= 1 << slot
	players[who] = {"day": day, "mask": mask, "count": row.get("count", 0) + 1, "sets": row.get("sets", 0) + int(mask == 7)}
	var next := {"total": chimes.get("total", 0) + 1, "players": players}
	if not Chimes.valid(next, guest_ids):
		return {"ok": false, "reason": "The book is full."}
	chimes = next
	var xp := int(DataManager.get_record(SKILLS_TABLE, "chimes_%d" % notes.length(), "xp_sources").xp)
	_walk_xp("relationships", xp, who)
	chimes_changed.emit()
	return {"ok": true, "xp": xp}


func mend_lamps(day: int, slot: int, actions: String, grade: String, player_id: String = "") -> Dictionary:
	var who := _player(player_id)
	var walkers := _walkers()
	var pose: Array = walkers.moon_poses(Shuttle.HULLABALOO).get(who, [])
	if FarmCommands.guest or place_of(who) != Shuttle.HULLABALOO or depth_of(who) != 0 or walkers.is_riding(who) \
			or pose.size() < 3 or not CoopWalkers.spot(pose).distance_to(HullabalooTown.spot(Lamps.AT)) <= Lamps.REACH:
		return {"ok": false, "reason": "Stand by the lamp crate."}
	if day != GameClock.get_day_index():
		return {"ok": false, "reason": Lamps.NEW_DAY}
	var mask := Lamps.today(lamp_strings, who, day)
	if slot < 0 or slot >= Lamps.DAILY or mask & (1 << slot):
		return {"ok": false, "reason": Lamps.GONE}
	var job := Lamps.new(Lamps.draw(world_seed, day, slot))
	if not job.replay(actions) or job.grade() != grade:
		return {"ok": false, "reason": "Check the string again."}
	var players: Dictionary = lamp_strings.get("players", {}).duplicate()
	var row: Dictionary = players.get(who, {})
	players[who] = {"day": day, "mask": mask | (1 << slot), "count": row.get("count", 0) + 1,
		"neat": row.get("neat", 0) + int(job.grade() == "neat")}
	var next := {"total": lamp_strings.get("total", 0) + 1, "players": players}
	if not Lamps.valid(next):
		return {"ok": false, "reason": "The book is full."}
	lamp_strings = next
	var xp := int(DataManager.get_record(SKILLS_TABLE, "lamp_" + job.grade(), "xp_sources").xp)
	_walk_xp("electrics", xp, who)
	lamps_changed.emit()
	return {"ok": true, "grade": job.grade(), "xp": xp}


## Host: digs one of today's finds out of Returns Mountain (CurioCase) into `player_id`'s hands,
## untested. One take per find per day, gone for everyone. Refuses yesterday's pile, a find taken
## already and a player whose hands are full. It pays nothing: a gadget has no price.
func take_hullabaloo_find(find_id: String, layout_day: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return CurioCase.line("host_only")
	var who: String = _player(player_id)
	var day: int = GameClock.get_day_index()
	if place_of(who) != Shuttle.HULLABALOO:
		return CurioCase.line("not_here")
	if layout_day != day:
		return CurioCase.line("yesterday")
	var index: int = CurioCase.find_index(find_id)
	if index < 0:
		return CurioCase.line("no_find")
	if find_id in PhobosDepth.taken_today(hullabaloo_finds_taken, day):
		return CurioCase.line("taken")
	if CurioCase.carried_ids(curios, who).size() >= CurioCase.carry_limit():
		return CurioCase.line("hands_full") % SP811.integer(CurioCase.carry_limit())
	hullabaloo_finds_taken = PhobosDepth.with_taken(hullabaloo_finds_taken, day, find_id)
	curios = CurioCase.with_carried(curios, CurioCase.curio_id(day, index), who)
	curios_changed.emit()
	return ""


## Host: `player_id` puts untested gadget `curio_id` through bench test `test_id` and enters
## `answer`. Anybody on Hullabaloo may test any untested gadget, whoever carries it.
## Refused, free of charge: { ok: false, refused: true, reason } (not there, no such gadget or
## test, a test that does not suit the kind, an answer that is no finite number, no hour left
## tonight for a wrong one).
## Wrong: { ok: true, right: false, mistake, hint, text } and CurioCase.wrong_minutes() pass.
## Right: { ok: true, right: true, lives_up, stamp, miss, boast (1 or 0: the day's cap), returned
## (the id of the gadget that left the full shelf, or ""), text }. The gadget goes on the shelf.
func test_curio(curio_id: String, test_id: String, answer: float, player_id: String = "") -> Dictionary:
	var why: String = ""
	var who: String = _player(player_id)
	if FarmCommands.guest:
		why = CurioCase.line("host_only")
	elif place_of(who) != Shuttle.HULLABALOO:
		why = CurioCase.line("not_here")
	elif not CurioCase.near_bench(_walkers(), who):
		why = CurioCase.line("near")
	elif not is_finite(answer):
		why = CurioCase.line("not_a_number")
	elif CurioCase.holder_of(curios, curio_id) == "":
		why = CurioCase.line("no_curio")
		if boasts.get("featured_day", -1) == GameClock.get_day_index() and curio_id in curios.get(CurioCase.SHELF, []):
			var old: Array = CurioCase.curio_parts(curio_id)
			if CurioCase.find(world_seed, old[0], old[1]).kind == CurioCase.featured(world_seed, GameClock.get_day_index()):
				why = CurioCase.line("already")
	elif not test_id in CurioCase.test_ids():
		why = CurioCase.line("no_test")
	if why != "":
		return { "ok": false, "refused": true, "reason": why }
	var parts: Array = CurioCase.curio_parts(curio_id)
	var piece: Dictionary = CurioCase.find(world_seed, parts[0], parts[1])
	var suits: String = str(CurioCase.kind(piece["kind"])["test"])
	if test_id != suits:
		var meant: String = ""
		for kind_id: String in CurioCase.KINDS:
			if str(CurioCase.kind(kind_id)["test"]) == test_id:
				meant = str(CurioCase.kind(kind_id)["name"])
		return { "ok": false, "refused": true, "reason": CurioCase.line("wrong_test") % [
				str(CurioCase.test(test_id)["name"]), meant, str(CurioCase.kind(piece["kind"])["name"]), str(CurioCase.test(suits)["name"])] }
	# Asked before the answer is judged, so a full evening gives nothing away.
	if GameClock.waits_within(CurioCase.wrong_minutes() / 1440.0):
		return { "ok": false, "refused": true, "reason": NO_TIME_TONIGHT }
	var judged: Dictionary = CurioCase.judge(piece, answer)
	if not bool(judged["right"]):
		GameClock.advance(CurioCase.wrong_minutes() / 1440.0)
		return { "ok": true, "right": false, "mistake": judged["mistake"], "hint": judged["hint"],
				"text": CurioCase.line("wrong") + " " + str(judged["hint"]) }
	var shelved: Array = CurioCase.with_shelved(curios, world_seed, curio_id)
	curios = shelved[0]
	var day: int = GameClock.get_day_index()
	var earned: int = 1 if CurioCase.boasts_left(boasts, day) > 0 else 0
	boasts = CurioCase.with_boast(boasts, day)
	var said: Dictionary = CurioCase.verdict(world_seed, curio_id)
	var text: String = str(said["text"]) + " " + (CurioCase.line("boast") if earned == 1 \
			else CurioCase.line("boast_capped") % SP811.integer(CurioCase.boasts_per_day()))
	if piece.kind == CurioCase.featured(world_seed, day):
		if not CurioCase.featured_open(boasts, day, piece.kind):
			text += " " + CurioCase.line("already")
		else:
			boasts.featured_day = day
			_award_xp("featured_box", who)
			text += " " + CurioCase.line("tested")
	if shelved[1] != "":
		var back: Dictionary = CurioCase.box(world_seed, shelved[1])
		text += " " + CurioCase.line("shelf_full") % [SP811.integer(CurioCase.shelf_size()), str(back["rarity_name"]), str(back["kind_name"])]
	curios_changed.emit()
	return { "ok": true, "right": true, "lives_up": said["lives_up"], "stamp": said["stamp"], "miss": said["miss"],
			"boast": earned, "returned": shelved[1], "text": text }


## Today's taken Phobos station finds as { "day", "ids" }, or {} when another day's.
func _phobos_finds_today() -> Dictionary:
	return PhobosDepth.prune(phobos_finds_taken, GameClock.get_day_index())


## The ids of Phobos station finds taken today, both decks.
func phobos_finds_taken_today() -> Array[String]:
	return PhobosDepth.taken_today(phobos_finds_taken, GameClock.get_day_index())


## True while `player_id` has Phobos dust clogging optics on their current trip down.
func is_phobos_dusty(player_id: String = "") -> bool:
	return not bool(_phobos_wiped.get(_player(player_id), false))


## "" when the lab gate is open, or what the hatch needs.
func phobos_deep_problem() -> String:
	return lab_gate_problem(PhobosDepth.DEEP_GATE, "The station deck")


## Host: marks a player's new trip down to Phobos depth 1 as dusty until wiped.
func enter_phobos_deep(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host tracks Phobos trips."
	var who: String = _player(player_id)
	if place_of(who) != Shuttle.PHOBOS:
		return "Station deck 1 is on Phobos."
	var problem: String = phobos_deep_problem()
	if problem != "":
		return problem
	if not _on_phobos_deck.has(who):  # the deck's scene asks again as it opens: no new trip, so a wipe stays
		_phobos_wiped.erase(who)
	_on_phobos_deck[who] = PhobosDepth.DEPTH
	return ""


## Host: clears a player's Phobos depth-1 deck flag when they climb up the hatch.
func leave_phobos_deep(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host tracks Phobos trips."
	var who: String = _player(player_id)
	_on_phobos_deck.erase(who)
	_phobos_wiped.erase(who)
	return ""


## Host: wipes Phobos dust for `player_id` on the current trip down, restoring full pay.
func wipe_phobos_dust(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host decides dust wipes."
	var who: String = _player(player_id)
	if place_of(who) != Shuttle.PHOBOS:
		return "The wipe stop is on Phobos."
	if not bool(_on_phobos_deck.get(who, false)):
		return "Go down to Station deck 1 first."
	_phobos_wiped[who] = true
	return ""


## Host: takes one of today's finds on Phobos depth 1 (Station deck 1). Pays credits
## into the shared wallet (cut by PhobosDepth.DUST_CUT_PCT while dusty). One take per
## find per day, gone for everyone, pruned to today and synced via phobos_finds_changed.
## Station deck 2's finds (d2_*) come through here too: presence stays at depth 1 down there,
## so being on the deck stands for either one, and `today` is always deck 1's layout.
func take_phobos_find(find_id: String, layout_day: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host decides a find."
	var who: String = _player(player_id)
	var day: int = GameClock.get_day_index()
	if place_of(who) != Shuttle.PHOBOS:
		return "Finds lie in the Phobos station decks."
	if not bool(_on_phobos_deck.get(who, false)):
		return "Go down to Station deck 1 first."
	if layout_day != day:
		return "That was yesterday's deck. Look again."
	var today: Dictionary = PhobosDepth.layout(world_seed, day)
	var on_deck_2: bool = PhobosDepth2.is_valid_find_id(find_id)
	var find: Dictionary = PhobosDepth.find_in(PhobosDepth2.layout(world_seed, day) if on_deck_2 else today, find_id)
	if find.is_empty():
		return "There is no '%s' here today." % find_id
	if find_id in phobos_finds_taken_today():
		return "That has been taken already."
	phobos_finds_taken = PhobosDepth.with_taken(phobos_finds_taken, day, find_id)
	var pay: int = PhobosDepth2.reward_credits(str(find["kind"]), is_phobos_dusty(who)) if on_deck_2 \
			else PhobosDepth.reward_credits(str(find["kind"]), is_phobos_dusty(who))
	if pay > 0:
		add_credits(pay)
	_count_quest_action(who, FIND_PREFIX + Shuttle.PHOBOS + ":" + str(find["kind"]))
	_prospect_xp(who, ProspectRules.find_activity(PhobosDepth.ZONE, str(find["kind"]), false, false, skill_level("prospecting", who)), find_id)
	if find_id == PhobosDepth.block_find_id(world_seed, today):
		_find_moon_block(Shuttle.PHOBOS, who)
	phobos_finds_changed.emit()
	return ""


# --- On-foot areas (slice 320) -----------------------------------------------------

## Slice 324: XP for on-foot puzzle work, once the slice 319 skills exist [PLACEHOLDER].
const WALK_XP_BREAKER: int = 15
const WALK_XP_KEYPAD: int = 20
const WALK_XP_BULKHEAD: int = 15
const WALK_XP_LOG: int = 10

func walk_area_state(area_id: String) -> WalkAreaState:
	var area: WalkArea = WalkArea.get_area(area_id)
	if area == null:
		return null
	var state := WalkAreaState.new(area, walk_areas.get(area_id, {}))
	# Breakers on other floors, for the cross-floor needs (slice 324).
	for other_id: Variant in walk_areas:
		if str(other_id) == area_id or not walk_areas[other_id] is Dictionary:
			continue
		for breaker_id: Variant in (walk_areas[other_id] as Dictionary).get("breakers", []):
			state.linked["%s:%s" % [other_id, breaker_id]] = true
	return state


## Host: saves an area's state and says so (slice 343), so guests are sent it at once.
func save_walk_area(area_id: String, state: WalkAreaState) -> void:
	walk_areas[area_id] = state.to_dict()
	walk_areas_changed.emit(area_id)


## The count of a found item in the farm's store (slice 324).
func colony_item_count(item_id: String) -> int:
	return int(walk_collectibles.get(item_id, 0))


## True when `cell` of `state`'s area can be walked to from its start now.
func _walk_reachable(state: WalkAreaState, cell: Vector2i) -> bool:
	return state.reachable(state.area.spawn_cell).has(cell)


## Host: throws a breaker of an on-foot area for good, once the breakers it needs are on. "" or why not.
func throw_walk_breaker(area_id: String, breaker_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host decides a breaker."
	var state: WalkAreaState = walk_area_state(area_id)
	if state == null:
		return "There is no such area."
	var breaker: Dictionary = state.area.breaker_in(breaker_id)
	if breaker.is_empty() or not _walk_reachable(state, breaker["cell"]):
		return "The breaker is inaccessible."
	var problem: String = state.throw_breaker(breaker_id)
	if problem == "":
		save_walk_area(area_id, state)
		_walk_xp("electrics", WALK_XP_BREAKER, player_id)
	return problem


## Host: tries a code on a keypad. A wrong code is refused with no lockout. "" or why not.
## The code itself is never sent to guests: they learn it from the logs.
func enter_walk_keypad(area_id: String, keypad_id: String, code: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host decides a keypad."
	var state: WalkAreaState = walk_area_state(area_id)
	if state == null:
		return "There is no such area."
	var keypad: Dictionary = state.area.keypad_in(keypad_id)
	if keypad.is_empty() or not _walk_reachable(state, keypad["cell"]):
		return "The keypad is inaccessible."
	var problem: String = state.enter_code(keypad_id, code)
	if problem == "":
		save_walk_area(area_id, state)
		_walk_xp("bypass", WALK_XP_KEYPAD, player_id)
	return problem


## Host: one heave on a jammed bulkhead; it opens for good after its presses. "" or why not.
func pry_walk_bulkhead(area_id: String, bulkhead_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host decides a bulkhead."
	var state: WalkAreaState = walk_area_state(area_id)
	if state == null:
		return "There is no such area."
	var bulkhead: Dictionary = state.area.bulkhead_in(bulkhead_id)
	if bulkhead.is_empty() or not _walk_reachable(state, bulkhead["cell"]):
		return "The bulkhead is inaccessible."
	var problem: String = state.press_bulkhead(bulkhead_id)
	if problem == "":
		save_walk_area(area_id, state)
		if state.bulkhead_open(bulkhead_id):
			_walk_xp("bypass", WALK_XP_BULKHEAD, player_id)
	return problem


## Host: collects a crew log once. Reading every log of the area's log set pays its reward
## once, saved under the set's own area. "" or why not.
func read_walk_log(area_id: String, log_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host decides a log."
	var state: WalkAreaState = walk_area_state(area_id)
	if state == null:
		return "There is no such area."
	var entry: Dictionary = state.area.log_in(log_id)
	if entry.is_empty() or not _walk_reachable(state, entry["cell"]):
		return "The log is inaccessible."
	var problem: String = state.read_log(log_id)
	if problem != "":
		return problem
	save_walk_area(area_id, state)
	_walk_xp("archaeology", WALK_XP_LOG, player_id)
	_reward_all_logs(state.area.log_set)
	old_std_found()
	return ""


## Skill XP for on-foot puzzle work (slice 319's skills). A skill not in data/skills.json gives nothing.
func _walk_xp(skill: String, amount: int, player_id: String) -> void:
	if not skill_ids().has(skill):
		return
	give_skill_xp(skill, amount, player_id if player_id != "" else local_player_id)


## Logs read and logs there are across every area of `log_set`: [read, total].
func walk_logs_count(log_set: String) -> Array[int]:
	var read: int = 0
	var total: int = 0
	for other_id: String in WalkArea.ids():
		var other: WalkArea = WalkArea.get_area(other_id)
		if log_set == "" or other.log_set != log_set:
			continue
		total += other.logs.size()
		var saved: Variant = walk_areas.get(other_id, {})
		read += (saved as Dictionary).get("logs", []).size() if saved is Dictionary else 0
	return [read, total]


func _reward_all_logs(log_set: String) -> void:
	var counts: Array[int] = walk_logs_count(log_set)
	if log_set == "" or counts[0] < counts[1]:
		return
	var home: WalkAreaState = walk_area_state(log_set)
	if home == null or home.logs_rewarded:
		return
	home.logs_rewarded = true
	save_walk_area(log_set, home)
	_pay_walk_reward(home.area.log_reward)


## Pays a cache or log reward: credits into the shared wallet, items into the farm's store.
func _pay_walk_reward(reward: Dictionary, player_id: String = "") -> void:
	add_credits(int(reward.get("credits", 0)))
	var items: Variant = reward.get("items", {})
	if not items is Dictionary:
		return
	for item: String in items:
		var count: int = int(items[item])
		match item:
			"gauge_blocks":
				for index: int in count:
					var cell: Variant = GaugeSet.cache_cell(world_seed, found_blocks, MineDepth.block_cells(world_seed))
					if cell is Vector2i:
						_find_block_at(cell, _player(player_id))
					else:
						add_credits(MineDepth.CASE_FALLBACK_CREDITS)
			"optical_silk_spool":
				for index: int in count:
					_add_spool(&"curlyhair")
				silk_changed.emit(optical_silk_spools)
			_:
				walk_collectibles[item] = walk_collectibles.get(item, 0) + count


## Host: pulls a lever of an on-foot area for good. "" or why not.
func pull_walk_lever(area_id: String, lever_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host decides a lever."
	var state: WalkAreaState = walk_area_state(area_id)
	if state == null:
		return "There is no such area."
	var lever := state.area.lever_in(lever_id)
	# A real lever must be reachable; a piece or door (slice 322) is checked by FarmCommands and its own XP is the scene's.
	if not lever.is_empty() and not state.reachable(state.area.spawn_cell).has(lever.cell):
		return "The lever is inaccessible."
	# The heater is the host's to track (slice 322): who picked it up in which area, this visit only.
	state.carrying = walk_heaters.get(player_id, "") == area_id
	var problem: String = state.pull_lever(lever_id)
	if problem == "":
		save_walk_area(area_id, state)
		if not lever.is_empty():
			WalkAreaXp.award("spelunking", 1, _player(player_id), self) # [PLACEHOLDER]
			WalkAreaXp.award("bypass", 1, _player(player_id), self) # [PLACEHOLDER]
		if state.carrying:
			walk_heaters[player_id] = area_id
		if state.solved.has(lever_id) and state.area.door_kind(lever_id) == "frozen":
			walk_heaters.erase(player_id)
	return problem


func visit_walk_area(area_id: String, player_id: String) -> void:
	var area := WalkArea.get_area(area_id)
	var companion := active_pet(player_id)
	if not FarmCommands.guest and area != null and companion != "" and pet_out_allowed(area, player_id):
		_award_pet_daily("outing", companion, player_id)
	var state := walk_area_state(area_id)
	if FarmCommands.guest or state == null or state.area.pieces.is_empty() or player_id in state.visitors:
		return
	state.visitors.append(player_id)
	save_walk_area(area_id, state)
	WalkAreaXp.award("spelunking", 1, player_id, self) # [PLACEHOLDER]
	WalkAreaXp.award("navigation", 1, player_id, self) # [PLACEHOLDER]


func use_walk_piece(area_id: String, piece_id: String, value: String, player_id: String = "") -> String:
	var state := walk_area_state(area_id)
	if state == null:
		return "There is no such area."
	if FarmCommands.guest:
		return "Only the host operates the mechanism."
	var before := state.solved.size()
	var result := state.use_piece(piece_id, value)
	# A wrong turn of a valve also changes the saved pressure.
	save_walk_area(area_id, state)
	if state.solved.size() > before:
		var kind: String = state.area.piece_in(piece_id).kind
		WalkAreaXp.award("spelunking", 1, _player(player_id), self) # [PLACEHOLDER]
		if kind in ["socket", "keypad"]:
			WalkAreaXp.award("bypass", 1, _player(player_id), self) # [PLACEHOLDER]
		if kind == "socket":
			WalkAreaXp.award("electrics", 1, _player(player_id), self) # [PLACEHOLDER]
	return result


func fab_craft(recipe_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can fabricate."
	return FabRules.craft(self, recipe_id, _player(player_id))


func hydro_plant(slot: int, crop_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host plants the trays."
	return HydroRules.plant(self, slot, crop_id, _player(player_id))


func hydro_tend(slot: int, treatment_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host tends the trays."
	return HydroRules.tend(self, slot, treatment_id, _player(player_id))


func hydro_harvest(slot: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host harvests the trays."
	return HydroRules.harvest(self, slot, _player(player_id))


func trade_buy(line_id: String, units: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host trades."
	var result: String = TradeRules.execute(self, line_id, "buy", units, _player(player_id))
	if result == "":
		NpcMoods.event(self, "trade", "", _player(player_id))
	return result


func trade_sell(line_id: String, units: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host trades."
	var result: String = TradeRules.execute(self, line_id, "sell", units, _player(player_id))
	if result == "":
		NpcMoods.event(self, "trade", "", _player(player_id))
	return result


func trade_barter(line_id: String, units: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host trades."
	var result: String = TradeRules.execute(self, line_id, "barter", units, _player(player_id))
	if result == "":
		NpcMoods.event(self, "trade", "", _player(player_id))
	return result


## Slice 328B: pays a prospecting activity's xp (ProspectRules). Host only; a repeat today pays nothing.
func _prospect_xp(player_id: String, activity: String, key: String, once: bool = false) -> void:
	if activity != "":
		ProspectRules.award(self, _player(player_id), activity, key, GameClock.get_day_index(), once)


## Wears `player_id`'s own rover by `amount` (slice 380), when the player has a farm rover:
## a player with none wears nothing (no shared value to fall back on).
func _wear_own_rover(player_id: String, amount: float) -> void:
	var rid: String = rover_for(player_id)
	if rid in farm_rover_ids():
		MechRules.wear(self, MechRules.ROVER_TARGET, amount, rid)


## Repairs `target` ("rover", "suit" or "robot"). `rover_id` names which rover (slice 380):
## "" is the repairing player's own, and anything else must be a farm rover or TUNNEL_ROVER.
## It sits before `player_id` because FarmCommands sends only what comes before the player.
func mech_repair(target: String, rover_id: String = "", player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can repair equipment."
	var player := _player(player_id)
	var rid: String = ""
	if target == MechRules.ROVER_TARGET:
		rid = rover_id if rover_id != "" else rover_for(player)
		if rover_id != "" and rover_id != TUNNEL_ROVER and not rover_id in farm_rover_ids():
			return "Unknown rover."
		if rid != TUNNEL_ROVER and not rid in farm_rover_ids():
			return "You have no rover."
	elif rover_id != "":
		return "Only a rover repair names a rover."
	var result: String = MechRules.apply(self, MechRules.service(self, target, player, rid), player, true, rid)
	if result == "":
		NpcMoods.event(self, "repair", "", player)
	return result


func mech_upgrade(target: String, upgrade_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can upgrade equipment."
	var upgrade: Dictionary = DataManager.get_record(&"upgrades", upgrade_id, "upgrades")
	if upgrade.get("target", "") != target or upgrade.is_empty():
		return "Unknown upgrade for this equipment."
	return MechRules.apply(self, upgrade, _player(player_id), false)


func walk_mine_node(area_id: String, node_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host can mine a deposit."
	return HandMining.mine(self, area_id, node_id, _player(player_id))


## Host: takes a cache of an on-foot area, once, paying its credits into the shared wallet. "" or why not.
func loot_walk_cache(area_id: String, cache_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host decides a cache."
	var state: WalkAreaState = walk_area_state(area_id)
	if state == null:
		return "There is no such area."
	var cache := state.area.cache_in(cache_id)
	if cache.is_empty() or not state.reachable(state.area.spawn_cell).has(cache.cell):
		return "The cache is inaccessible."
	var reward: Dictionary = state.loot(cache_id)
	if reward.is_empty():
		return "There is nothing left in it."
	save_walk_area(area_id, state)
	_pay_walk_reward(reward, player_id)
	WalkAreaXp.award("scavenging", 1, _player(player_id), self) # [PLACEHOLDER]
	_grant_walk_reward(reward, _player(player_id))
	old_std_found()
	return ""


## Slice 323: the rest of a cache's reward: rare standards, decor and the rare-find hook.
## Recipe cards from one-time caches are shared with every present player. Whoever is not
## there gets them the next time they come in (let_in_guest).
func _grant_walk_reward(reward: Dictionary, player_id: String = "") -> void:
	for player: String in players_present():
		for recipe_id: String in Cooking.reward_recipes(reward):
			learn_recipe(player, recipe_id)
	for standard_id: Variant in reward.get("standards", []):
		_grant_found_standard(str(standard_id))
	var decor: Array = reward.get("decor", [])
	for decor_id: String in decor:
		decor_found[decor_id] = decor_stock(decor_id) + 1
		post_phone("FOUND: %s, for the colony." % WalkPuzzles.decor_name(decor_id))
	if not decor.is_empty():
		house_changed.emit()
	if str(reward.get("find", "")) != "":
		_rare_find_hook(str(reward["find"]), player_id)


## Teaches `player_id` a recipe from a cache or quest. False when unknown or already learned.
func learn_recipe(player_id: String, recipe_id: String) -> bool:
	if not _write_recipe(_player(player_id), recipe_id):
		return false
	post_phone("RECIPE: %s." % Cooking.dish_name(recipe_id))
	cooking_changed.emit()
	return true


## Host: puts a recipe in a player's book, with no word on the phone. False when unknown or already there.
func _write_recipe(player: String, recipe_id: String) -> bool:
	if FarmCommands.guest or Cooking.recipe(recipe_id).is_empty():
		return false
	var book: Dictionary = recipes_known.get_or_add(player, {})
	if book.has(recipe_id):
		return false
	book[recipe_id] = 0
	return true


## Host: a cache opens once for the whole farm, so whoever was away that day, or joined later,
## gets the recipe cards of the opened ones here. Returns how many were new to `player`.
func _teach_found_recipes(player: String) -> int:
	var taught: int = 0
	for recipe_id: String in Cooking.found_recipes(self):
		if _write_recipe(player, recipe_id):
			taught += 1
	if taught > 0:
		cooking_changed.emit()
	return taught


## Host: cooks a recipe at the station for the player. { "ok", "text", ... } (Cooking.cook).
func cook_dish(recipe_id: String, player_id: String = "") -> Dictionary:
	if FarmCommands.guest:
		return { "ok": false, "text": "Only the host cooks." }
	return Cooking.cook(self, _player(player_id), recipe_id)


## Host: tries ingredients at the experiment bench (Cooking.experiment).
func experiment_dish(ingredients: Array, player_id: String = "") -> Dictionary:
	if FarmCommands.guest:
		return { "ok": false, "result": "refused", "text": "Only the host cooks." }
	return Cooking.experiment(self, _player(player_id), ingredients)


## Host: takes one dish from the player's hands. "" when eaten, else why not; the caller then
## gives the buff (MealBuffs.apply_dish) on the machine of the one who ate.
func eat_dish(dish_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host decides what is eaten."
	if not _take_dish(dish_id, _player(player_id)):
		return "You have no %s." % Cooking.dish_name(dish_id)
	cooking_changed.emit()
	return ""


## Host: takes one dish from `who`'s hands. False when they hold none. The caller emits cooking_changed.
func _take_dish(dish_id: String, who: String) -> bool:
	var held: Dictionary = dishes_held.get(who, {})
	if int(held.get(dish_id, 0)) <= 0:
		return false
	held[dish_id] = int(held[dish_id]) - 1
	if int(held[dish_id]) <= 0:
		held.erase(dish_id)
	return true


## The players who can take a plate from this one: with them in the dome, where the kitchen is.
## The host has nobody's spot inside the dome, so being in there is within reach [PLACEHOLDER].
func plate_friends(player_id: String = "") -> Array[String]:
	var who: String = _player(player_id)
	if place_of(who) != ZonePresence.DOME:
		return []
	var near: Array[String] = players_in(ZonePresence.DOME, players_present())
	near.erase(who)
	return near


## Host: hands one dish to a friend within reach. Everyone reads the line. "" or why not,
## and then the giver still has it.
func give_dish(dish_id: String, friend_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host passes plates."
	var who: String = _player(player_id)
	if Cooking.recipe(dish_id).is_empty():
		return "There is no such dish."
	if friend_id == who:
		return "You already have it."
	if not friend_id in plate_friends(who):
		return "They are not in the dome with you. You keep the plate." # [PLACEHOLDER]
	if not _take_dish(dish_id, who):
		return "You have no %s." % Cooking.dish_name(dish_id)
	var theirs: Dictionary = dishes_held.get_or_add(friend_id, {})
	theirs[dish_id] = int(theirs.get(dish_id, 0)) + 1
	post_phone("%s hands %s a plate: %s." % [CoopUI.player_name(who, self), CoopUI.player_name(friend_id, self), Cooking.dish_name(dish_id)]) # [PLACEHOLDER]
	cooking_changed.emit()
	return ""


## Slice 331 hook: a dish picked to show at home. Emits dish_displayed; nothing is placed yet.
func display_dish(dish_id: String, player_id: String = "") -> bool:
	if int((dishes_held.get(_player(player_id), {}) as Dictionary).get(dish_id, 0)) <= 0:
		return false
	dish_displayed.emit(dish_id)
	return true


func _rare_find_hook(find: String, player_id: String = "") -> void:
	## Slice 328B: it pays prospecting xp for the find (key = the find, daily).
	_prospect_xp(player_id, "rare_find", find)
	if find == "pet_rare" and grant_pet("crystal_weaver", "rare", player_id):
		post_phone("FOUND: A Crystal Weaver came home with you.") # [PLACEHOLDER]


## A standard found on the ground, free: what buy_standard does, with no price. One already
## owned pays its price back in credits instead. "" or why not.
func _grant_found_standard(standard_id: String, player_id: String = "") -> String:
	var sensor: DriftingSensor = get_sensor(standard_id)
	if sensor == null or sensor.role != "standard":
		return "There is no such standard."
	if owned_standards.has(standard_id):
		var refund: int = standard_price_credits(standard_id, player_id)
		add_credits(refund)
		post_phone("FOUND: a spare %s. You already have one: %s CR back." % [sensor.short_name, SP811.integer(refund)])
		return ""
	var today: int = GameClock.get_day_index()
	owned_standards[standard_id] = today
	sensor.cal_interval_days = sensor.initial_interval_days if sensor.initial_interval_days > 0 \
		else int(_interval_cfg("initial_days", 5.0))
	var zeroed: Dictionary = sensor.zero(0.0)
	sensor.last_cal_day = today
	sensor.cal_due_day = today + sensor.cal_interval_days
	var prefix: String = sensor.certificate_prefix if sensor.certificate_prefix != "" else "MKR"
	var issuer: String = sensor.maker if sensor.maker != "" else "the maker"
	var cert: Dictionary = _issue_certificate(standard_id, today, null, zeroed["as_left"], false, issuer, prefix)
	var service: Array = _put_units_in_service(standard_id)
	var text: String = "FOUND: a %s, still sealed. Certificate %s from %s, good to day %d." % [sensor.short_name, cert["id"], issuer, cert["due_day"]]
	if service[0] != "":
		text += " Calibrate the %s against it." % service[0]
	post_phone(text + service[1])
	# The contract's standard found closes the contract as buying it does (buy_standard, buy_from_kestrel).
	if standard_id == contract_standard_id() and contract_state in ["active", "complete"]:
		if contract_state == "active":
			post_phone("OIRM CONTRACT closed: the %s is already on the colony." % instrument_name(standard_id))
		contract_state = "fulfilled"
		credibility_changed.emit(credibility)
	upgrades_changed.emit()
	oirm_changed.emit()
	return ""


## Host: runs one puzzle step of an on-foot area and saves what it did. Not a guest's; the
## object must be one the walker could reach from the start. "" or why not.
func _walk_puzzle(area_id: String, object_id: String, action: StringName, step: Callable) -> String:
	if FarmCommands.guest:
		return "Only the host decides that."
	var state: WalkAreaState = walk_area_state(area_id)
	if state == null:
		return "There is no such area."
	var thing: Dictionary = WalkPuzzles.target(state.area, action, object_id)
	if thing.is_empty():
		return "There is no such object here."
	if not state.reachable(state.area.spawn_cell).has(thing["cell"]):
		return "It is out of reach."
	var answer: String = step.call(state)
	save_walk_area(area_id, state)
	return answer


## Host: turns a steam valve one step; a door whose valves now match is open for good.
func turn_walk_valve(area_id: String, valve_id: String) -> String:
	return _walk_puzzle(area_id, valve_id, &"turn_walk_valve", func(state: WalkAreaState) -> String: return WalkPuzzles.turn_valve(state, valve_id))


## Host: a walker stepped on a plate. The right order opens its door for good; a wrong plate answers "The plates click back."
func step_walk_plate(area_id: String, plate_id: String, player_id: String = "") -> String:
	player_id = _player(player_id)
	return _walk_puzzle(area_id, plate_id, &"step_walk_plate", func(state: WalkAreaState) -> String: return WalkPuzzles.step_plate(state, plate_id, player_id))


## Host: pulls one switch of a pair, held for WalkPuzzles.HOLD_S of the host's time. Both held at once open the door for good.
func pull_walk_switch(area_id: String, switch_id: String) -> String:
	var now_s: float = float(Time.get_ticks_msec()) / 1000.0
	return _walk_puzzle(area_id, switch_id, &"pull_walk_switch", func(state: WalkAreaState) -> String: return WalkPuzzles.pull_switch(state, switch_id, now_s))


# --- Deimos smuggler cache (zones.md §2, §5, §10.3) -----------------------------

## Deterministic 32-bit integer mix for Deimos cache rules (no floats, no randf).
static func _deimos_cache_hash(seed_value: int, day: int, tag: int) -> int:
	var h: int = (seed_value ^ (day * 0x9e3779b1) ^ (tag * 0x85ebca6b)) & 0x7fffffff
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0x7fffffff
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0x7fffffff
	return (h ^ (h >> 16)) & 0x7fffffff


## True on days when the Deimos cache's exterior label is wrong [PLACEHOLDER: 1 day in 3].
## Pure function of seed and day, so host, guests and reloads agree.
static func deimos_cache_wrong_label(seed_value: int, day: int) -> bool:
	return _deimos_cache_hash(seed_value, day, DEIMOS_CACHE_LABEL_TAG) % DEIMOS_CACHE_WRONG_LABEL_MOD == 0


## Whether today's (or `day`'s) Deimos cache has a wrong exterior label.
func is_deimos_cache_mislabeled(day: int = -1) -> bool:
	return deimos_cache_wrong_label(world_seed, GameClock.get_day_index() if day < 0 else day)


## Whether `player_id` holds Kestrel's proof for the Deimos smuggler cache.
## Accepting Kestrel's personal quest `a_quiet_crate` grants the proof (reusing
## player_quest_state, done or not, so future days stay open once earned).
func has_kestrel_proof(player_id: String = "") -> bool:
	var who: String = _player(player_id)
	var own: Variant = player_quest_state.get(who, {})
	return own is Dictionary and (own as Dictionary).has(CACHE_QUEST)


## Today's Deimos cache state (pruned to today's opened state while keeping farm-wide
## fallback_paid if set), or {} when unopened today and fallback not yet paid.
func _deimos_cache_today() -> Dictionary:
	var out: Dictionary = {}
	if not deimos_cache.is_empty() and int(deimos_cache.get("day", -1)) == GameClock.get_day_index() and bool(deimos_cache.get("opened", false)):
		out["day"] = int(deimos_cache["day"])
		out["opened"] = true
	if bool(deimos_cache.get("fallback_paid", false)):
		out["fallback_paid"] = true
	return out


## Whether today's Deimos smuggler cache has already been opened by the farm.
func deimos_cache_opened_today() -> bool:
	return bool(_deimos_cache_today().get("opened", false))


## Whether the one-time all-held credit fallback has already been paid for this farm.
func deimos_cache_fallback_paid() -> bool:
	return bool(deimos_cache.get("fallback_paid", false))


## Picks the first unheld species from DEIMOS_CACHE_SPECIES in its listed order,
## keeping the picker and the save check's allowed-id list in lockstep.
## Returns "" when every eligible species is already held.
static func pick_deimos_cache_species(_seed_value: int, held: Dictionary) -> String:
	for species: StringName in DEIMOS_CACHE_SPECIES:
		var id: String = String(species)
		if species in CATCHABLE and not held.has(id):
			return id
	return ""


## Host: the player opens today's Deimos smuggler cache. `player_id` comes from the
## connection (FarmCommands). Must be away on Deimos, must hold Kestrel's proof, and
## today's cache must not be opened yet (one cache a day for the farm [PLACEHOLDER]).
## Grants one unheld Deimos species through catch_species with origin `deimos_cache`,
## or a one-time credit sum [PLACEHOLDER] on the first all-held opening, then a short
## empty-crate line on later all-held openings. Counts `open_cache` per player (no XP).
## Returns "" on species catch, a reply string on fallback/empty, or the refusal reason.
func open_cache(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host opens a cache."
	var who: String = _player(player_id)
	if place_of(who) != Shuttle.DEIMOS:
		return "The smuggler cache is on Deimos."
	if not has_kestrel_proof(who):
		return DEIMOS_CACHE_LOCKED_LINE
	var day: int = GameClock.get_day_index()
	if deimos_cache_opened_today():
		return "Today's cache is already opened."
	var paid: bool = deimos_cache_fallback_paid()
	deimos_cache = { "day": day, "opened": true }
	if paid:
		deimos_cache["fallback_paid"] = true
	var reply: String = ""
	var species_id: String = pick_deimos_cache_species(world_seed, enclosures)
	if species_id != "" and catch_species(species_id):
		enclosure_origins[species_id] = CACHE_ORIGIN
		_count_quest_action(who, FIND_PREFIX + Shuttle.DEIMOS + ":" + species_id)
		var display_name: String = str(DataManager.get_record(SPECIES_TABLE, StringName(species_id)).get("common_name", species_id))
		var prefix: String = "Wrong label on the crate, warm inside. " if is_deimos_cache_mislabeled(day) else ""
		post_phone(prefix + "A %s. %s. It is kept for the dome." % [display_name, CACHE_LINE])
	elif not paid:
		deimos_cache["fallback_paid"] = true
		add_credits(DEIMOS_CACHE_FALLBACK_CREDITS)
		reply = "The warm crate held no new species: every Deimos morph is already in the dome. Found %s CR in smuggled spares." % SP811.integer(DEIMOS_CACHE_FALLBACK_CREDITS)
	else:
		reply = DEIMOS_CACHE_EMPTY_LINE
	if who != MANAGER_ID:
		var done: Dictionary = (action_counts.get_or_add(who, {}) as Dictionary).get_or_add(CACHE_COUNT, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
	deimos_cache_changed.emit()
	return reply


## Why a save's test_pod can't load, or "": the Deimos cache's rules, in this field's words.
static func _test_pod_problem(pod: Variant) -> String:
	return _deimos_cache_problem(pod, "test_pod")


## Today's Ice Caves test pod state (opened today, and the farm-wide fallback_paid if set), or
## {} when unopened today and the fallback not yet paid.
func _test_pod_today() -> Dictionary:
	var out: Dictionary = {}
	if int(test_pod.get("day", -1)) == GameClock.get_day_index() and bool(test_pod.get("opened", false)):
		out["day"] = int(test_pod["day"])
		out["opened"] = true
	if bool(test_pod.get("fallback_paid", false)):
		out["fallback_paid"] = true
	return out


## Whether today's Ice Caves test pod has already been opened by the farm.
func test_pod_opened_today() -> bool:
	return bool(_test_pod_today().get("opened", false))


## Whether the one-time all-held credit fallback has already been paid for this farm.
func test_pod_fallback_paid() -> bool:
	return bool(test_pod.get("fallback_paid", false))


## Host: `player_id` opens the terraform test pod in the Ice Caves hub. The id is the
## connection's (FarmCommands), and the player must be in the Ice Caves. One opening a day for
## the farm [PLACEHOLDER]. Gives the Rime Carapace Spinner through catch_species with origin
## `test_pod` when the farm does not hold it; else a one-time credit sum on the first all-held
## opening, then an empty line. Counts `test_pod:open` per player (no XP; the quest counts it).
## Returns "" on a catch, a reply string on fallback/empty, or the refusal reason.
func open_test_pod(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host opens the test pod."
	var who: String = _player(player_id)
	if place_of(who) != IceDepth.ZONE:
		return "The test pod is in the Ice Caves."
	if depth_of(who) != 0:
		return "The test pod is in the hub."
	if test_pod_opened_today():
		return "Today's opening is already used."
	var paid: bool = test_pod_fallback_paid()
	test_pod = { "day": GameClock.get_day_index(), "opened": true }
	if paid:
		test_pod["fallback_paid"] = true
	var reply: String = ""
	if catch_species(String(TEST_POD_SPECIES)):
		enclosure_origins[String(TEST_POD_SPECIES)] = TEST_POD_ORIGIN
		_count_quest_action(who, FIND_PREFIX + IceDepth.ZONE + ":" + String(TEST_POD_SPECIES))
		var display_name: String = str(DataManager.get_record(SPECIES_TABLE, TEST_POD_SPECIES).get("common_name", TEST_POD_SPECIES))
		post_phone("A %s. %s. It is kept for the dome." % [display_name, TEST_POD_LINE])
	elif not paid:
		test_pod["fallback_paid"] = true
		add_credits(TEST_POD_FALLBACK_CREDITS)
		reply = "The pod held nothing new: its Spinner is already in the dome. Found %s CR in the pod's spares." % SP811.integer(TEST_POD_FALLBACK_CREDITS)
	else:
		reply = TEST_POD_EMPTY_LINE
	_count_quest_action(who, TEST_POD_COUNT)
	test_pod_changed.emit()
	return reply


## One count of a quest action for a player (not the manager); no XP.
func _count_quest_action(who: String, counter: String) -> void:
	if who == MANAGER_ID:
		return
	var done: Dictionary = (action_counts.get_or_add(who, {}) as Dictionary).get_or_add(counter, { "count": 0, "xp": 0 })
	done["count"] = int(done["count"]) + 1


## Today's opened Deimos depth-1 crates as { "day", "ids" }, or {} when another day's.
func _deimos_crates_today() -> Dictionary:
	return DeimosDepth.prune(deimos_crates_opened, GameClock.get_day_index())


## The ids of Deimos depth-1 crates opened today.
func deimos_crates_opened_today() -> Array[String]:
	return DeimosDepth.opened_today(deimos_crates_opened, GameClock.get_day_index())


## True while `player_id` has Deimos dust clogging optics on their current trip down.
func is_deimos_dusty(player_id: String = "") -> bool:
	return not bool(_deimos_wiped.get(_player(player_id), false))


## "" when the lab gate is open, or what the hatch needs.
func deimos_deep_problem() -> String:
	return lab_gate_problem(DeimosDepth.DEEP_GATE, "The deep stores")


## Host: marks a player's new trip down to Deimos depth 1 as dusty until wiped.
func enter_deimos_deep(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host tracks Deimos trips."
	var who: String = _player(player_id)
	if place_of(who) != Shuttle.DEIMOS:
		return "Deep stores is on Deimos."
	var problem: String = deimos_deep_problem()
	if problem != "":
		return problem
	if not _on_deimos_deck.has(who):  # the deck's scene asks again as it opens: no new trip, so a wipe stays
		_deimos_wiped.erase(who)
	_on_deimos_deck[who] = true
	return ""


## Host: clears a player's Deimos depth-1 deck flag when they climb up the hatch.
func leave_deimos_deep(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host tracks Deimos trips."
	var who: String = _player(player_id)
	_on_deimos_deck.erase(who)
	_deimos_wiped.erase(who)
	return ""


## Host: wipes Deimos dust for `player_id` on the current trip down, restoring full pay.
func wipe_deimos_dust(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host decides dust wipes."
	var who: String = _player(player_id)
	if place_of(who) != Shuttle.DEIMOS:
		return "The wipe stop is on Deimos."
	if not bool(_on_deimos_deck.get(who, false)):
		return "Go down to Deep stores first."
	_deimos_wiped[who] = true
	return ""


## Host: opens one of today's crates in Deimos depth 1 (Deep stores). Locked crates
## require Kestrel's proof (`has_kestrel_proof`); mislabelled crates pay less; dust cuts
## pay by DeimosDepth.DUST_CUT_PCT until wiped. One open per crate per day, gone for
## everyone, pruned to today and synced via deimos_crates_changed.
func open_deimos_crate(crate_id: String, layout_day: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host opens a crate."
	var who: String = _player(player_id)
	var day: int = GameClock.get_day_index()
	if place_of(who) != Shuttle.DEIMOS:
		return "Crates lie in Deimos Deep stores."
	if not bool(_on_deimos_deck.get(who, false)):
		return "Go down to Deep stores first."
	if layout_day != day:
		return "That was yesterday's deck. Look again."
	var today: Dictionary = DeimosDepth.layout(world_seed, day)
	var crate: Dictionary = DeimosDepth.crate_in(today, crate_id)
	if crate.is_empty():
		return "There is no '%s' here today." % crate_id
	if crate_id in deimos_crates_opened_today():
		return "That crate has been opened already."
	var locked: bool = bool(crate.get("locked", false))
	if locked and not has_kestrel_proof(who):
		return DeimosDepth.LOCKED_REFUSAL_TEXT
	deimos_crates_opened = DeimosDepth.with_opened(deimos_crates_opened, day, crate_id)
	var pay: int = DeimosDepth.reward_credits(
		str(crate["kind"]),
		locked,
		bool(crate.get("mislabeled", false)),
		is_deimos_dusty(who)
	)
	if pay > 0:
		add_credits(pay)
	_count_quest_action(who, FIND_PREFIX + Shuttle.DEIMOS + ":" + str(crate["kind"]))
	if crate_id == DeimosDepth.block_crate_id(world_seed, today):
		_find_moon_block(Shuttle.DEIMOS, who)
	deimos_crates_changed.emit()
	return ""


func is_caught(species_id: String) -> bool:
	return enclosures.has(species_id)


## The tank's true relative humidity in percent: the species' ideal, off by the
## dome's one hygrometer's error [ASSUMPTION]. NAN while the ideal isn't set.
func enclosure_humidity(species_id: String) -> float:
	return _species_number(species_id, "ideal_humidity_pct") + hygrometer.error


## Each morning, once: is the Cobalt Sentinel out by the sump? Likelier each day it
## isn't met. From the saved generator, so a loaded farm gets the same mornings.
func _roll_sentinel() -> void:
	if FarmCommands.guest or is_caught(SENTINEL):
		return
	sentinel_out = rng.randf() < sentinel_chance()
	sentinel_sighted = false
	sentinel_days_unseen = mini(sentinel_days_unseen + 1, SENTINEL_DAYS_MAX)
	sentinel_changed.emit()


func sentinel_chance() -> float:
	return minf(1.0, SENTINEL_CHANCE * (1 + sentinel_days_unseen))


func set_rover_lights(on: bool, player_id: String = "") -> String:
	if not rover_in_tunnels:
		return "The rover is not in the tunnels."
	if not CoopRovers.driver(TUNNEL_ROVER) in ["", player_id]:
		return "Someone else is driving the rover."
	if _not_with_rover(player_id):
		return "The rover is not where you are."
	if on == rover_lights:
		return ""
	rover_lights = on
	rover_lights_changed.emit()
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)  # honours the told pose
	if at != null:
		watch_sentinel(TUNNEL_ROVER, at, 0.0)
	return ""


## Host: a guest asks from another place or depth than the rover's (the host's own screen is
## its own to check).
func _not_with_rover(player_id: String) -> bool:
	var who: String = _player(player_id)
	return who != local_player_id and (place_of(who) != rover_zone or depth_of(who) != rover_depth)


## Host: a beacon goes down at one of the Lava Tubes spots, for the player in the
## tunnels. `player_id` is filled in from the connection (FarmCommands). Returns ""
## or why not. The player is in the tunnels, Beacon Run is taken and not done, and
## the farm's tunnel rover is within reach of the spot. The host does not check that
## the player took a beacon from the rack [PLACEHOLDER]: that is the player's own
## screen's prompt.
func place_beacon(spot_id: String, player_id: String = "") -> String:
	var reason: String = LavaHub.place_problem(spot_id, beacons_placed, place_of(player_id))
	if reason == "" and (rover_depth != 0 or depth_of(player_id) != 0):
		reason = "Beacons go down in the hub, not below it."
	if reason == "":
		reason = LavaHub.job_problem(quest_state)
	if reason == "":
		var at: Variant = _rover_pose_now(TUNNEL_ROVER)  # honours the told pose and the drive lease
		reason = LavaHub.reach_problem(spot_id, rover_zone, at != null, at if at != null else Vector3.ZERO)
	if reason != "":
		return reason
	beacons_placed.append(spot_id)
	_award_xp("place_structure", player_id)
	beacons_changed.emit()
	return ""


## Host: a find is taken below the Lava Tubes (ZoneDepth, depth 1), for the player
## there. `player_id` is filled in from the connection (FarmCommands). Returns ""
## or why not. The player is at that depth, the find is one of today's and not
## taken, and the farm's tunnel rover, which is at that depth, is within reach of it.
## `layout_day` is the day the player's screen drew its finds from: after 06:00 a
## screen still on yesterday's layout has an id that is another find today, so a
## day that is not today is refused. It pays into the shared stock [PLACEHOLDER
## amounts].
func take_find(find_id: String, layout_day: int, player_id: String = "") -> String:
	return AquiferDepth.result_text(take_find_result(find_id, layout_day, player_id))


## Host: take_find, answered as fields (AquiferDepth.find_result) so a screen reads
## `ok`, `block` and `wet` and never the wording. The command the Aquifer screen sends.
func take_find_result(find_id: String, layout_day: int, player_id: String = "") -> Dictionary:
	var day: int = GameClock.get_day_index()
	if layout_day != day:
		return AquiferDepth.find_result(false, false, "", "That was yesterday's floor. Look again.")
	var zone: String = rover_zone if rover_zone in [AquiferDepth.ZONE, MineDepth.ZONE, IceDepth.ZONE, VallesDepth.ZONE, OlympusDepth.ZONE, PolarDepth.ZONE] else ZoneDepth.ZONE
	var aquifer: bool = zone == AquiferDepth.ZONE
	var mine: bool = zone == MineDepth.ZONE
	var ice: bool = zone == IceDepth.ZONE
	var valles: bool = zone == VallesDepth.ZONE
	var olympus: bool = zone == OlympusDepth.ZONE
	var polar: bool = zone == PolarDepth.ZONE
	finds_taken = ZoneDepth.prune(finds_taken, day)
	pools_drained = ZoneDepth.prune(pools_drained, day)
	valves_shut = ZoneDepth.prune(valves_shut, day)
	packs_wet = AquiferDepth.prune_packs_wet(packs_wet, day)
	rooms_shored = ZoneDepth.prune(rooms_shored, day)
	air_cleared = ZoneDepth.prune(air_cleared, day)
	charges_safe = ZoneDepth.prune(charges_safe, day)
	var today: Dictionary = {}
	if aquifer:
		today = AquiferDepth.layout(world_seed, rover_depth, day, AquiferDepth.drained_today(pools_drained, day), AquiferDepth.shut_today(valves_shut, day))
	elif mine:
		today = MineDepth.layout(world_seed, rover_depth, day, MineDepth.shored_today(rooms_shored, day, rover_depth), MineDepth.air_cleared_today(air_cleared, day, rover_depth), MineDepth.charges_safe_today(charges_safe, day, rover_depth))
	elif ice:
		today = IceDepth.layout(world_seed, rover_depth, day)
	elif valles:
		today = VallesDepth.layout(world_seed, rover_depth, day)
	elif olympus:
		today = OlympusDepth.layout(world_seed, rover_depth, day)
	elif polar:
		today = PolarDepth.layout(world_seed, rover_depth, day)
	else:
		today = ZoneDepth.layout(world_seed, ZoneDepth.ZONE, rover_depth, day, ZoneDepth.basalt_cleared_today(basalt_cleared, day, rover_depth))
		if not today.is_empty():
			today["finds"] = today["finds"] + ZoneHazards.samples_for(world_seed, ZoneDepth.ZONE, rover_depth, day)
	var taken: Array = ZoneDepth.taken_today(finds_taken, zone, day)
	var reason: String = ""
	if rover_depth < ZoneDepth.DEPTH or rover_depth > ZoneDepth.max_depth_of(zone):
		reason = "The rover is not down there."
	if reason == "" and depth_of(player_id) != rover_depth:
		reason = "Finds lie where the rover is."
	if reason == "" and (zone == ZoneDepth.ZONE or aquifer or mine) and ZoneDepth.is_deep(rover_depth):
		reason = deep_problem(zone)  # the deep floors pay only once the way there is open
	if reason == "" and ice:
		reason = ice_depth_problem(rover_depth)
	if reason == "" and polar:
		reason = polar_depth_problem(rover_depth)
	if reason == "" and valles:
		reason = valles_depth_problem(rover_depth)
	if reason == "":
		reason = ZoneDepth.take_problem(find_id, today.get("finds", []), taken, place_of(player_id), depth_of(player_id), zone)
	if reason == "" and mine:
		# Lockout, then rockfall (a rockfall buries its room until it is shored), then air.
		reason = MineDepth.find_problem(today, find_id, float(bad_air_until.get(_player(player_id), 0.0)), GameClock.elapsed_days)
		if reason == MineDepth.AIR_REFUSAL_TEXT:
			bad_air_until[_player(player_id)] = GameClock.elapsed_days + float(MineDepth.BAD_AIR_LOCKOUT_MIN) / 1440.0
			mine_changed.emit()
	var rover_at: Variant = null
	if reason == "":
		var find: Dictionary = ZoneDepth.find_in(today, find_id)
		rover_at = _rover_pose_now(TUNNEL_ROVER)  # honours the told pose and the drive lease
		reason = ZoneDepth.reach_problem(TunnelRock.at_in(today["grid"], find["cell"]), rover_zone, rover_at != null, rover_at if rover_at != null else Vector3.ZERO, zone)
		if reason == "" and aquifer:
			# Deep water is in the way as it is for the rover: a find past it waits for the pump.
			reason = AquiferDepth.water_problem(today["grid"], AquiferDepth.cell_in(today["grid"], rover_at), find["cell"])
		if reason == "" and aquifer:
			reason = AquiferDepth.seal_problem(today, find_id)
	if reason == "" and ZoneExposure.blocks_finds(zone) and ZoneExposure.is_out(zone, cold_of(_player(player_id))):
		if olympus:
			check_olympus_heat()
		reason = ZoneExposure.out_reply(zone)  # the suit's air or cooling is gone: the host takes no find
	if reason != "":
		return AquiferDepth.find_result(false, false, "", reason)
	var taken_find: Dictionary = ZoneDepth.find_in(today, find_id)
	var kind: String = str(taken_find["kind"])
	var pay: Dictionary = AquiferDepth.reward(kind, rover_depth) if aquifer else (MineDepth.reward(kind, rover_depth) if mine else (IceDepth.reward(kind, rover_depth) if ice else (VallesDepth.reward(kind, rover_depth) if valles else (OlympusDepth.reward(kind) if olympus else (PolarDepth.reward(kind, rover_depth) if polar else ZoneDepth.reward(kind, rover_depth))))))
	finds_taken = ZoneDepth.with_taken(finds_taken, zone, day, find_id)
	_count_quest_action(_player(player_id), FIND_PREFIX + zone + ":" + kind)
	var reply: String = ""
	var case_block: bool = false
	var wet_line: String = ""
	if ice and kind == "core":
		reply = _take_ice_core(pay, _player(player_id))
	elif ice and kind == "deep_core":
		reply = _take_deep_ice_core(pay, _player(player_id))
	elif polar and PolarDepth.is_core(kind):
		reply = _take_ice_core(pay, _player(player_id))  # an old-climate core is an ice core: the same stock
	else:
		if pay.has("crystal_ore"):
			crystal_ore += int(pay["crystal_ore"])
			ore_changed.emit(crystal_ore)
		if pay.has("credits"):
			add_credits(int(pay["credits"]))
	if olympus and not FarmCommands.guest:
		var who_olympus: String = _player(player_id)
		var ledger: Array = _olympus_trip_finds.get_or_add(who_olympus, []) as Array
		ledger.append({
			"id": find_id,
			"day": day,
			"crystal_ore": int(pay.get("crystal_ore", 0)),
			"credits": int(pay.get("credits", 0)),
		})
	if valles and kind == "sediment":
		_note_valles_band(_player(player_id), int(taken_find.get("band", -1)))
		if _player(player_id) != MANAGER_ID:
			var cored: Dictionary = (action_counts.get_or_add(_player(player_id), {}) as Dictionary).get_or_add(VALLES_CORE_COUNT, { "count": 0, "xp": 0 })
			cored["count"] = int(cored["count"]) + 1
	if olympus and OlympusDepth.is_vein(kind):
		_note_olympus_vein(_player(player_id), int(taken_find.get("vein", -1)))
	if aquifer and _player(player_id) != MANAGER_ID:
		var sampled: Dictionary = (action_counts.get_or_add(_player(player_id), {}) as Dictionary).get_or_add(AQUIFER_FIND_COUNT, { "count": 0, "xp": 0 })
		sampled["count"] = int(sampled["count"]) + 1
	if aquifer and AquiferDepth.crosses_drained_pool(today, taken_find["cell"]):
		_count_quest_action(_player(player_id), AquiferDepth.DRY_CROSSING_COUNT)
	if mine and _player(player_id) != MANAGER_ID:
		_count_quest_action(_player(player_id), MINE_FIND_COUNT)
	if mine and kind == MineDepth.CASE:
		var who_case: String = _player(player_id)
		var next_cell: Variant = GaugeSet.cache_cell(world_seed, found_blocks, MineDepth.block_cells(world_seed))
		if not (next_cell is Vector2i and _find_block_at(next_cell, who_case)):
			add_credits(MineDepth.CASE_FALLBACK_CREDITS)
			reply = MineDepth.case_fallback_reply()
		if who_case != MANAGER_ID:
			var opened: Dictionary = (action_counts.get_or_add(who_case, {}) as Dictionary).get_or_add(CASE_COUNT, { "count": 0, "xp": 0 })
			opened["count"] = int(opened["count"]) + 1
	if aquifer:
		if kind == AquiferDepth.CASE:
			var who_aquifer_case: String = _player(player_id)
			var cache: Variant = GaugeSet.cache_cell(world_seed, found_blocks, MineDepth.block_cells(world_seed))
			if cache is Vector2i and _find_block_at(cache, who_aquifer_case):
				case_block = true
		var find_cell: Vector2i = taken_find["cell"]
		var rover_cell: Vector2i = AquiferDepth.cell_in(today["grid"], rover_at)
		if AquiferDepth.wades_to(today, today.get("start", ZoneDepth.START_CELL), find_cell) \
				or AquiferDepth.wades_to(today, rover_cell, find_cell):
			var who: String = _player(player_id)
			if int(packs_wet.get(who, -1)) != day:
				packs_wet[who] = day
				var spoiled: bool = camp_supplies > 0
				if spoiled:
					camp_supplies = maxi(camp_supplies - AquiferDepth.RATIONS_SPOILED, 0)
					camps_changed.emit()
				wet_line = AquiferDepth.wet_pack_reply(spoiled)
	_prospect_xp(player_id, ProspectRules.find_activity(zone, kind, ZoneDepth.is_deep(rover_depth), (ice and kind in ["core", "deep_core"]) or (polar and PolarDepth.is_core(kind)), skill_level("prospecting", _player(player_id))), "%s:%s" % [zone, find_id])
	finds_changed.emit()
	return AquiferDepth.find_result(true, case_block, wet_line, reply)


## Host: Bram's key quest (or a test) opens the Colony Mine's gate for the farm. Only the
## host's farm does; opening it twice changes nothing. Returns "" or why not.
func open_mine_gate() -> String:
	if FarmCommands.guest:
		return "Only the host's farm opens the Mine's gate."
	if not mine_gate_open:
		mine_gate_open = true
		mine_changed.emit()
	return ""


## Host: the player buys a heater cartridge at the Ice Caves hub's crate: IceDepth.HEATER_COST_CREDITS
## from the farm's wallet [PLACEHOLDER], charged once, and their cold starts again from now.
## Returns "" or why not (IceDepth.heater_problem).
func buy_heater(player_id: String = "") -> String:
	var who: String = _player(player_id)
	if place_of(who) == MoonDepth.ZONE:
		# The base's shop sells the same cartridge; cold is paused at the hub, so it clears the kept cold.
		var moon_reason: String = MoonDepth.heater_problem(depth_of(who), credits) if not FarmCommands.guest and _on_moon_trip(who) else Shuttle.text("belt_gear_wrong")
		if moon_reason != "":
			return moon_reason
		add_credits(-IceDepth.HEATER_COST_CREDITS)
		_cold_kept.erase(who)
		_air_stay.erase(who)
		ice_changed.emit()
		post_phone(Shuttle.text("moon_heater_bought") % SP811.integer(IceDepth.HEATER_COST_CREDITS))
		return ""
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var near: bool = rover_zone == IceDepth.ZONE and rover_depth == 0 and at != null and IceDepth.near_crate(at)
	var here: String = place_of(who) if rover_zone == IceDepth.ZONE else ""
	var reason: String = IceDepth.heater_problem(here, depth_of(who), credits, near, cold_of(who))
	if reason != "":
		return reason
	add_credits(-IceDepth.HEATER_COST_CREDITS)
	cold_since[who] = GameClock.elapsed_days
	ice_changed.emit()
	return ""


## Host: the farm buys ice studs at Bram's bay: IceSlick.STUD_COST_CREDITS from the shared
## wallet [PLACEHOLDER], charged once, for the rover. Bram's bay is on the farm: not while the
## rover is lent to the tunnels, and not for someone who is away from it. Returns "" or why not.
func buy_ice_studs(player_id: String = "") -> String:
	var who: String = _player(player_id)
	# The studs are the farm's, one flag: not while any farm rover is in a zone.
	if rover_lent or rover_is_away(lender_rover_of(who)):
		return "The rover is %s. Bram's bay is up on the farm." % rover_place_phrase()
	if place_of(who) != ZonePresence.FARM:
		return "Bram's bay is on the farm."
	var reason: String = IceSlick.studs_problem(has_ice_studs, credits)
	if reason != "":
		return reason
	add_credits(-IceSlick.STUD_COST_CREDITS)
	has_ice_studs = true
	upgrades_changed.emit()
	post_phone(IceSlick.WORDS["studs"])
	return ""


## The last skid: [rover_epoch, day, cell] where the rover was put, or [] (not saved). Until the
## rover leaves that cell nothing more is charged for it.
var _skid_last: Array = []


## Host: the rover that `player_id` drives moved from `from` to `to` (cells of the Ice Caves'
## floor). If that rolled it onto a slick cell from a side cell, with no studs, it skids: the host
## parks it IceSlick.skid_target on, bumps rover_epoch so every PC snaps to the place (the jump is
## never driven distance: poses sent before the bump are old news) and adds the wear once through
## add_rover_usage. Only the rover's driver (or anyone when nobody drives) can cause one; a guest
## sends nothing for it. Returns true if the rover skidded.
func ice_rolled(player_id: String, from: Vector2i, to: Vector2i, heading: Basis = Basis.IDENTITY) -> bool:
	if FarmCommands.guest or rover_zone != IceDepth.ZONE or rover_depth != ZoneDepth.DEPTH or not rover_transforms.has(TUNNEL_ROVER):
		return false
	var rovers: Node = rovers_node if rovers_node != null else CoopRovers
	var who: String = _player(player_id)
	if not rovers.driver(TUNNEL_ROVER) in ["", who] or place_of(who) != IceDepth.ZONE:
		return false
	var day: int = GameClock.get_day_index()
	if not _skid_last.is_empty() and (_skid_last[0] != rover_epoch or _skid_last[1] != day or _skid_last[2] != to):
		_skid_last = []  # it has left that cell, or the place changed
	var dir: Vector2i = IceSlick.step_between(from, to)
	if has_ice_studs or dir == Vector2i.ZERO or not _skid_last.is_empty():
		return false
	var today: Dictionary = IceDepth.layout(world_seed, rover_depth, day)
	if today.is_empty() or not IceSlick.is_slick(IceSlick.slick_cells(world_seed, rover_depth, day), to):
		return false
	var finds: Array = []
	for find: Dictionary in today["finds"]:
		finds.append(find["cell"])
	var grid: PackedStringArray = today["grid"]
	var target: Vector2i = IceSlick.skid_target(grid, finds, to, dir)
	add_rover_usage(IceSlick.SKID_WEAR_M, who, TUNNEL_ROVER, false)
	# Parked square to the skid line (a driver's yaw could poke a corner into rock), and only where the body fits.
	var parked := Transform3D(Basis.looking_at(Vector3(dir.x, 0.0, dir.y)), TunnelRock.at_in(grid, target))
	if target != to and TunnelRock.holds_body_in(grid, parked):
		rover_transforms[TUNNEL_ROVER] = parked
		rover_epoch += 1
		_emit_field_rover_changed()
	_skid_last = [rover_epoch, day, to]
	return true


## Host: the farm buys shoring props at the Mine hub's crate, for the player there. Props
## cost crystal ore from the shared stock [PLACEHOLDER], as a lift repair does. Returns ""
## or why not (MineDepth.buy_problem).
func buy_mine_props(player_id: String = "") -> String:
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var near: bool = rover_zone == MineDepth.ZONE and rover_depth == 0 and at != null and MineDepth.near_crate(at)
	var here: String = place_of(player_id) if rover_zone == MineDepth.ZONE else ""
	var reason: String = MineDepth.buy_problem(here, depth_of(player_id), crystal_ore, near, mine_props)
	if reason != "":
		return reason
	crystal_ore -= MineDepth.PROP_COST_ORE
	ore_changed.emit(crystal_ore)
	mine_props += MineDepth.PROPS_PER_BUY
	mine_changed.emit()
	return ""


## Host: the rover shores `rockfall_id` for today, spending a prop, for the player at
## depth. Returns "" or why not (the deep gate at depths 4 to 6, then MineDepth.shore_problem). `layout_day` is the day the
## player's screen drew the rockfalls for.
func shore_room(rockfall_id: String, layout_day: int, player_id: String = "") -> String:
	var day: int = GameClock.get_day_index()
	if layout_day != day:
		return "That was yesterday's floor. Look again."
	if rover_zone != MineDepth.ZONE or rover_depth < 1 or depth_of(player_id) != rover_depth or place_of(player_id) != MineDepth.ZONE:
		return "Rockfalls are below the Colony Mine's hub, where the rover is."
	if ZoneDepth.is_deep(rover_depth):  # the deep floors work only once the way there is open
		var shut_reason: String = mine_deep_problem()
		if shut_reason != "":
			return shut_reason
	rooms_shored = ZoneDepth.prune(rooms_shored, day)
	var shored: Array = MineDepth.shored_today(rooms_shored, day, rover_depth)
	var today: Dictionary = MineDepth.layout(world_seed, rover_depth, day, shored)
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var reason: String = MineDepth.shore_problem(today, rockfall_id, shored, mine_props, at if at != null else Vector3(1.0e6, 0.0, 1.0e6))
	if reason != "":
		return reason
	mine_props -= MineDepth.PROPS_PER_ROOM
	rooms_shored = ZoneDepth.with_taken(rooms_shored, MineDepth.ZONE, day, MineDepth.storage_id(rover_depth, rockfall_id))
	var who: String = _player(player_id)
	if who != MANAGER_ID:
		var done: Dictionary = (action_counts.get_or_add(who, {}) as Dictionary).get_or_add(SHORE_COUNT, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
	_award_xp("place_structure", who)
	mine_changed.emit()
	return ""


## Host: the farm buys a fan at the Mine hub's crate, for the player there. Fans cost
## MineDepth.FAN_COST_CREDITS from the shared wallet [PLACEHOLDER]. Returns "" or why not.
func buy_mine_fan(player_id: String = "") -> String:
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var near: bool = rover_zone == MineDepth.ZONE and rover_depth == 0 and at != null and MineDepth.near_fan_crate(at)
	var here: String = place_of(player_id) if rover_zone == MineDepth.ZONE else ""
	var reason: String = MineDepth.buy_fan_problem(here, depth_of(player_id), credits, near, mine_fans)
	if reason != "":
		return reason
	add_credits(-MineDepth.FAN_COST_CREDITS)
	mine_fans += MineDepth.FANS_PER_BUY
	mine_changed.emit()
	return ""


## Host: the rover clears `pocket_id` with a fan for today, for the player at depth.
## Returns "" or why not (the deep gate at depths 4 to 6, then MineDepth.clear_air_problem).
func clear_bad_air(pocket_id: String, layout_day: int, player_id: String = "") -> String:
	var day: int = GameClock.get_day_index()
	if layout_day != day:
		return "That was yesterday's floor. Look again."
	if rover_zone != MineDepth.ZONE or rover_depth < 1 or depth_of(player_id) != rover_depth or place_of(player_id) != MineDepth.ZONE:
		return "Bad-air pockets are below the Colony Mine's hub, where the rover is."
	if ZoneDepth.is_deep(rover_depth):
		var shut_reason: String = mine_deep_problem()
		if shut_reason != "":
			return shut_reason
	rooms_shored = ZoneDepth.prune(rooms_shored, day)
	air_cleared = ZoneDepth.prune(air_cleared, day)
	var shored: Array = MineDepth.shored_today(rooms_shored, day, rover_depth)
	var cleared: Array = MineDepth.air_cleared_today(air_cleared, day, rover_depth)
	var today: Dictionary = MineDepth.layout(world_seed, rover_depth, day, shored, cleared)
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var reason: String = MineDepth.clear_air_problem(today, pocket_id, cleared, mine_fans, at if at != null else Vector3(1.0e6, 0.0, 1.0e6))
	if reason != "":
		return reason
	mine_fans -= MineDepth.FANS_PER_POCKET
	air_cleared = ZoneDepth.with_taken(air_cleared, MineDepth.ZONE, day, MineDepth.storage_id(rover_depth, pocket_id))
	mine_changed.emit()
	return ""


## Host: makes `charge_id` safe for today (slice 185, [ASSUMPTION]), for the player at depth.
## Costs nothing, records the "old_charges" find (spent detonator worth 12 credits * depth
## [PLACEHOLDER]), and counts "make_charge_safe" per player.
func make_charge_safe(charge_id: String, layout_day: int, player_id: String = "") -> String:
	var day: int = GameClock.get_day_index()
	if layout_day != day:
		return "That was yesterday's floor. Look again."
	if rover_zone != MineDepth.ZONE or rover_depth < 1 or depth_of(player_id) != rover_depth or place_of(player_id) != MineDepth.ZONE:
		return "Old charges are below the Colony Mine's hub, where the rover is."
	if ZoneDepth.is_deep(rover_depth):
		var shut_reason: String = mine_deep_problem()
		if shut_reason != "":
			return shut_reason
	rooms_shored = ZoneDepth.prune(rooms_shored, day)
	air_cleared = ZoneDepth.prune(air_cleared, day)
	charges_safe = ZoneDepth.prune(charges_safe, day)
	var shored: Array = MineDepth.shored_today(rooms_shored, day, rover_depth)
	var cleared: Array = MineDepth.air_cleared_today(air_cleared, day, rover_depth)
	var safe: Array = MineDepth.charges_safe_today(charges_safe, day, rover_depth)
	var today: Dictionary = MineDepth.layout(world_seed, rover_depth, day, shored, cleared, safe)
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var reason: String = MineDepth.make_safe_problem(today, charge_id, safe, at if at != null else Vector3(1.0e6, 0.0, 1.0e6))
	if reason != "":
		return reason
	charges_safe = ZoneDepth.with_taken(charges_safe, MineDepth.ZONE, day, MineDepth.storage_id(rover_depth, charge_id))
	var pay: int = MineDepth.charge_reward_credits(rover_depth)
	if pay > 0:
		add_credits(pay)
	var who: String = _player(player_id)
	_count_quest_action(who, FIND_PREFIX + MineDepth.ZONE + ":" + MineDepth.CHARGE_FIND_KIND)
	if who != MANAGER_ID:
		var done: Dictionary = (action_counts.get_or_add(who, {}) as Dictionary).get_or_add(MineDepth.CHARGE_COUNT, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
	mine_changed.emit()
	return ""


## Host: drills today's loose basalt clear at `rover_depth` in the Lava Tubes, spending
## ZoneDepth.BASALT_CLEAR_ORE crystal ore from the shared stock [PLACEHOLDER].
func clear_loose_basalt(layout_day: int, player_id: String = "") -> String:
	var day: int = GameClock.get_day_index()
	if layout_day != day:
		return "That was yesterday's floor. Look again."
	var who: String = _player(player_id)
	if rover_zone != ZoneDepth.ZONE or rover_depth < ZoneDepth.DEPTH or place_of(who) != ZoneDepth.ZONE or depth_of(who) != rover_depth:
		return "No loose basalt here."
	if ZoneDepth.is_deep(rover_depth):
		var shut_reason: String = lava_deep_problem()
		if shut_reason != "":
			return shut_reason
	basalt_cleared = ZoneDepth.prune(basalt_cleared, day)
	var cleared: bool = ZoneDepth.basalt_cleared_today(basalt_cleared, day, rover_depth)
	var today: Dictionary = ZoneDepth.layout(world_seed, ZoneDepth.ZONE, rover_depth, day, cleared)
	var fall: Dictionary = today.get("fall", {})
	if fall.is_empty():
		return "No loose basalt here."
	if cleared:
		return "Already cleared today."
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var there: Vector3 = TunnelRock.at_in(today["grid"], fall["beside"])
	if at == null or Vector2(there.x - (at as Vector3).x, there.z - (at as Vector3).z).length() > ZoneDepth.REACH_M + ZoneDepth.HOST_REACH_SLACK_M:
		return "Too far."
	if crystal_ore < ZoneDepth.BASALT_CLEAR_ORE:
		return "Not enough crystal ore."
	crystal_ore -= ZoneDepth.BASALT_CLEAR_ORE
	ore_changed.emit(crystal_ore)
	basalt_cleared = ZoneDepth.with_taken(basalt_cleared, ZoneDepth.ZONE, day, ZoneDepth.basalt_storage_id(rover_depth))
	if who != MANAGER_ID:
		var done: Dictionary = (action_counts.get_or_add(who, {}) as Dictionary).get_or_add(BASALT_CLEAR_COUNT, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
	lava_changed.emit()
	return ""


## Host: the farm buys the Flooded Aquifer's pump at the hub's crate, for the player
## there (`player_id` is filled in by FarmCommands). Returns "" or why not (AquiferDepth.
## buy_problem). One pump for the whole farm, paid once from the shared wallet.
func buy_pump(player_id: String = "") -> String:
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var near: bool = rover_zone == AquiferDepth.ZONE and rover_depth == 0 and at != null and AquiferDepth.near_crate(at)
	var here: String = place_of(player_id) if rover_zone == AquiferDepth.ZONE else ""
	var reason: String = AquiferDepth.buy_problem(here, depth_of(player_id), pump_owned, credits, near)
	if reason != "":
		return reason
	add_credits(-AquiferDepth.PUMP_COST_CREDITS)
	pump_owned = true
	pump_changed.emit()
	return ""


## Host: the pump drains `pool_id` for today, for the player at depth 1. Returns "" or
## why not (AquiferDepth.pump_problem). `layout_day` is the day the player's screen drew
## the pools for.
func use_pump(pool_id: String, layout_day: int, player_id: String = "") -> String:
	var day: int = GameClock.get_day_index()
	if layout_day != day:
		return "That was yesterday's floor. Look again."
	if rover_zone != AquiferDepth.ZONE or rover_depth < 1 or depth_of(player_id) != rover_depth or place_of(player_id) != AquiferDepth.ZONE:
		return "Pools are below the Flooded Aquifer's hub, where the rover is."
	if ZoneDepth.is_deep(rover_depth):  # the deep floors work only once the way there is open
		var shut_reason: String = aquifer_deep_problem()
		if shut_reason != "":
			return shut_reason
	pools_drained = ZoneDepth.prune(pools_drained, day)
	valves_shut = ZoneDepth.prune(valves_shut, day)
	var today: Dictionary = AquiferDepth.layout(world_seed, rover_depth, day, AquiferDepth.drained_today(pools_drained, day), AquiferDepth.shut_today(valves_shut, day))
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var reason: String = AquiferDepth.pump_problem(today, pool_id, AquiferDepth.drained_today(pools_drained, day), pump_owned, at if at != null else Vector3(1.0e6, 0.0, 1.0e6))
	if reason != "":
		return reason
	pools_drained = ZoneDepth.with_taken(pools_drained, AquiferDepth.ZONE, day, AquiferDepth.storage_id(rover_depth, pool_id))
	pump_changed.emit()
	return ""


## Host: shuts `seal_id`'s valve for today, for the player at depth 1 of the Aquifer. Costs
## nothing; returns "" or why not (AquiferDepth.valve_problem). `layout_day` is the day the
## player's screen drew the seal for.
func shut_valve(seal_id: String, layout_day: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host shuts a valve."
	var who: String = _player(player_id)
	var day: int = GameClock.get_day_index()
	if layout_day != day:
		return "That was yesterday's floor. Look again."
	if rover_zone != AquiferDepth.ZONE or rover_depth < 1 or depth_of(who) != rover_depth or place_of(who) != AquiferDepth.ZONE:
		return "Valves are below the Flooded Aquifer's hub, where the rover is."
	if ZoneDepth.is_deep(rover_depth):  # the deep floors work only once the way there is open
		var shut_reason: String = aquifer_deep_problem()
		if shut_reason != "":
			return shut_reason
	valves_shut = ZoneDepth.prune(valves_shut, day)
	var shut: Array = AquiferDepth.shut_today(valves_shut, day)
	var today: Dictionary = AquiferDepth.layout(world_seed, rover_depth, day, AquiferDepth.drained_today(pools_drained, day), shut)
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	var reason: String = AquiferDepth.valve_problem(today, seal_id, shut, at if at != null else Vector3(1.0e6, 0.0, 1.0e6))
	if reason != "":
		return reason
	valves_shut = ZoneDepth.with_taken(valves_shut, AquiferDepth.ZONE, day, AquiferDepth.storage_id(rover_depth, seal_id))
	pump_changed.emit()
	return ""


## Host: the rover is in a vent's cell (Lava Tubes, depths 1 to 3), for the player there.
## `player_id` is filled in from the connection (FarmCommands). Returns "" or why not.
## The host decides from its own state: the player is at that depth, the vent is one
## of today's and is hot at the HOST's clock (a guest's clock can differ by a few game
## minutes: a cool vent is refused, a harmless miss), and the host's copy of the tunnel
## rover is within reach of it. If it is, zone_heat_trip is set for the trip (once: a
## second blast in the same trip says nothing more) and the phone says so. The 20 game
## minutes of docs/design/zones.md section 5 are not built (follow-up): advancing the
## shared clock mid-trip meets the 02:00 recall and the other players' clocks.
func enter_vent(vent_id: String, layout_day: int, player_id: String = "") -> String:
	var day: int = GameClock.get_day_index()
	if layout_day != day:
		return "That was yesterday's floor. Look again."
	var vents: Array = ZoneHazards.vents_for(world_seed, ZoneDepth.ZONE, depth_of(player_id), day)
	var reason: String = ZoneHazards.entry_problem(vent_id, vents, GameClock.elapsed_days, place_of(player_id), depth_of(player_id), rover_depth)
	if reason == "":
		var today: Dictionary = ZoneDepth.layout(world_seed, ZoneDepth.ZONE, depth_of(player_id), day, ZoneDepth.basalt_cleared_today(basalt_cleared, day, depth_of(player_id)))
		var vent: Dictionary = ZoneHazards.vent_in(vents, vent_id)
		var at: Variant = _rover_pose_now(TUNNEL_ROVER)  # honours the told pose and the drive lease
		reason = ZoneHazards.reach_problem(TunnelRock.at_in(today["grid"], vent["cell"]), rover_zone, at != null, at if at != null else Vector3.ZERO)
	if reason != "":
		return reason
	if not zone_heat_trip:
		zone_heat_trip = true
		post_phone(VentSpider.WORDS["held"] if pack_wrapped else ZoneHazards.WORDS["struck"])
	return ""


## Host: the zone's rover is at `at`, driven by `player_id`. A vent it passes on the
## vent's cool half, with no blast on the trip so far, is counted for the driver
## (COOL_PASS_COUNT, no XP): Orin's Cool Hand. The host reads the poses it already has,
## so a guest sends nothing new and only the host's clock and rover decide.
func watch_vents(rover_id: String, at: Vector3, player_id: String = "") -> void:
	if FarmCommands.guest or rover_id != TUNNEL_ROVER:
		return
	if rover_zone != ZoneHazards.ZONE or not rover_depth in ZoneHazards.VENT_DEPTHS:
		_vent_pass = {}
		return
	_tell_vent_spider(at)
	var day: int = GameClock.get_day_index()
	var floor_key: String = "%d:%d:%d" % [world_seed, rover_depth, day]
	if _vent_pass.get("floor", "") != floor_key:
		_vent_pass_vents = ZoneHazards.vents_for(world_seed, rover_zone, rover_depth, day)
	if ZoneHazards.passed_cool(_vent_pass, floor_key, _vent_pass_vents, ZoneHazards.cell_of(at), GameClock.elapsed_days, zone_heat_trip, _player(player_id)):
		_count_quest_action(_player(player_id), COOL_PASS_COUNT)
		update_quests([], false)
	elif _vent_pass.get("spoiled", false):
		# The host's clock saw heat in the vent (a guest's clock may differ a little): the
		# phone, which every player hears, says so rather than leaving the pass silent.
		_vent_pass["spoiled"] = false
		post_phone(ZoneHazards.WORDS["spoiled"])


## How many of today's vent samples nobody has taken yet.
func vent_samples_left() -> int:
	var day: int = GameClock.get_day_index()
	return ZoneHazards.samples_left(world_seed, day, ZoneDepth.taken_today(finds_taken, ZoneHazards.ZONE, day))


## The rover's place and speed, from whoever drives it. Lit, fast or on top of it,
## it scares the Sentinel.
func watch_sentinel(rover_id: String, at: Vector3, speed_mps: float) -> void:
	if FarmCommands.guest or not sentinel_out or rover_id != TUNNEL_ROVER or rover_zone != TUNNELS_ZONE or rover_depth != 0:
		return  # the Sentinel is in the hub; below, its coordinates mean nothing
	var away: float = at.distance_to(SENTINEL_AT)
	if away > SENTINEL_SEES_M:
		return
	if not sentinel_sighted:
		# Once per sighting, before it can bolt, so the rules come first.
		sentinel_sighted = true
		post_phone(SENTINEL_HINT)
	if rover_lights:
		_scare_sentinel("The rover's lights were on.")
	elif absf(speed_mps) > SENTINEL_CALM_MPS:
		_scare_sentinel("The rover came too fast.")
	elif away < SENTINEL_CROWDED_M:
		_scare_sentinel("The rover came too close.")


func _scare_sentinel(why: String, extra: String = "") -> void:
	sentinel_out = false
	sentinel_sighted = false
	sentinel_days_unseen = 0
	sentinel_changed.emit()
	post_phone("SENTINEL: %s It bolted, and hides until another day.%s" % [why, " " + extra if extra != "" else ""])


## True if the cup reaches it from the rover's place.
func sentinel_in_reach(at: Vector3) -> bool:
	return sentinel_out and at.distance_to(SENTINEL_AT) <= SENTINEL_REACH_M


## Closes the cup with its relative humidity at `reading_pct` as the hygrometer
## shows it. What the air really is decides. Returns "" or why nothing was tried.
func catch_sentinel(reading_pct: float, player_id: String = "") -> String:
	if not is_finite(reading_pct) or reading_pct < 0.0 or reading_pct > 100.0:
		return "The cup can't hold that."
	if not rover_in_tunnels:
		return "The rover is not in the tunnels."
	if not CoopRovers.driver(TUNNEL_ROVER) in ["", player_id]:
		return "Someone else is driving the rover."
	if _not_with_rover(player_id) or rover_depth != 0:
		return "Nothing is in the cup's reach."
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)  # honours the told pose: no save of this screen's rover over it
	if at != null:
		watch_sentinel(TUNNEL_ROVER, at, 0.0)
	if is_caught(SENTINEL) or at == null or not sentinel_in_reach(at as Vector3):
		return "Nothing is in the cup's reach."
	if is_tagged(HYGROMETER_ID):
		return TagOut.refusal(self, HYGROMETER_ID)
	var off: float = reading_pct - hygrometer.error - _species_number(SENTINEL, "ideal_humidity_pct")
	if absf(off) <= CUP_TOLERANCE_PCT:
		sentinel_out = false
		sentinel_sighted = false
		catch_species(SENTINEL)
		_count_quest_action(_player(player_id), FIND_PREFIX + TUNNELS_ZONE + ":" + String(SENTINEL))
		sentinel_changed.emit()
		post_phone("SENTINEL: caught. It goes to its tank in the dome.")
	else:
		# The display was in the band: say where the fault is.
		var hint: String = ""
		if absf(reading_pct - _species_number(SENTINEL, "ideal_humidity_pct")) <= CUP_TOLERANCE_PCT:
			hint = "The hygrometer read %s %%. Was it right?" % SP811.number(reading_pct, 0)
		_scare_sentinel("The cup was too %s." % ("damp" if off > 0.0 else "dry"), hint)
	return ""


# --- The Spider in the Vent (VentSpider) -------------------------------------------

## The vent she keeps to today, or {}: not one of her days, the lab is not far enough, a wrong cup
## sent her down, or she is caught. Worked out from what every player has.
func vent_spider_vent() -> Dictionary:
	var day: int = GameClock.get_day_index()
	if vent_spider_lost_day == day or is_caught(VentSpider.SPECIES) or not lab_gate_open(VentSpider.GATE):
		return {}
	return VentSpider.vent_on(world_seed, day)


## Game minutes she still sits on the rim, or 0 while she is not there.
func vent_spider_minutes() -> int:
	return VentSpider.minutes_up(vent_spider_vent(), GameClock.elapsed_days)


## True if the cup reaches her from the rover's place, on her own level.
func vent_spider_in_reach(at: Vector3) -> bool:
	return vent_spider_minutes() > 0 and VentSpider.reaches(vent_spider_vent(), at)


## Her rules, once a day, when the rover first comes near her vent, whether or not she is up.
func _tell_vent_spider(at: Vector3) -> void:
	var day: int = GameClock.get_day_index()
	if rover_depth != VentSpider.DEPTH or _vent_spider_told_day == day:
		return
	var vent: Dictionary = vent_spider_vent()
	if not vent.is_empty() and at.distance_to(vent["at"]) <= VentSpider.SEES_M:
		_vent_spider_told_day = day
		post_phone(VentSpider.WORDS["rules"])


## Why the thermometer can't set the cup, or "".
func vent_cup_problem() -> String:
	if not is_in_service(THERMOMETER_ID):
		return VentSpider.WORDS["no_thermometer"] + _bench_problem(THERMOMETER_ID)
	return TagOut.refusal(self, THERMOMETER_ID)


## Closes the cup over her with its air at `reading_c` as the thermometer shows it. What the air
## really is decides, and it must be inside her own limit: the thermometer's MPE is wider. Returns
## "" or why nothing was tried.
func catch_vent_spider(reading_c: float, player_id: String = "") -> String:
	if not is_finite(reading_c) or reading_c < VentSpider.CUP_MIN_C or reading_c > VentSpider.CUP_MAX_C:
		return "The cup can't hold that."
	if not rover_in_tunnels:
		return "The rover is not in the tunnels."
	if not CoopRovers.driver(TUNNEL_ROVER) in ["", player_id]:
		return "Someone else is driving the rover."
	var at: Variant = _rover_pose_now(TUNNEL_ROVER)
	if _not_with_rover(player_id) or rover_zone != TUNNELS_ZONE or rover_depth != VentSpider.DEPTH \
			or at == null or not vent_spider_in_reach(at as Vector3):
		return "Nothing is in the cup's reach."
	var problem: String = vent_cup_problem()
	if problem != "":
		return problem
	var ideal: float = _species_number(VentSpider.SPECIES, "ideal_temp_c")
	var limit: float = _species_number(VentSpider.SPECIES, "temp_tolerance_c") + 1.0e-6
	var off: float = reading_c - get_sensor(THERMOMETER_ID).error - ideal
	if absf(off) <= limit:
		catch_species(VentSpider.SPECIES)
		_count_quest_action(_player(player_id), FIND_PREFIX + TUNNELS_ZONE + ":" + VentSpider.SPECIES)
		post_phone(VentSpider.WORDS["caught"])
	else:
		vent_spider_lost_day = GameClock.get_day_index()
		# The display was inside her limit: say where the fault is.
		var doubt: String = VentSpider.WORDS["doubt"] % SP811.number(reading_c, 1) if absf(reading_c - ideal) <= limit else ""
		post_phone(VentSpider.WORDS["lost"] % ("hot" if off > 0.0 else "cool") + doubt)
	vent_spider_changed.emit()
	return ""


## Spends one whole spool of her resin on the pack that rides the rover in the zones. For good.
func wrap_rover_pack(player_id: String = "") -> String:
	if pack_wrapped:
		return "The pack is already wrapped."
	if not rover_in_tunnels:
		return "The rover is not in the tunnels."
	if rover_zone != TUNNELS_ZONE:
		return "The pack is wrapped in the Lava Tubes."  # a guest's request from another zone spends nothing
	if not CoopRovers.driver(TUNNEL_ROVER) in ["", player_id]:
		return "Someone else is driving the rover."
	if _not_with_rover(player_id):
		return "The rover is not where you are."
	var index: int = _find_whole_spool(StringName(VentSpider.SPECIES))
	if index < 0:
		return "The pack needs one whole Basalt Thermal-Vent spool."
	_take_spool_at(index)
	pack_wrapped = true
	silk_changed.emit(optical_silk_spools)
	vent_spider_changed.emit()
	post_phone(VentSpider.WORDS["wrapped"])
	return ""


## enclosure_humidity() as the hygrometer shows it.
func enclosure_humidity_reading(species_id: String) -> float:
	return _species_number(species_id, "ideal_humidity_pct") + hygrometer.observed_error


## What holds this tank's webbing back, or "". The true values must be within the species'
## own tolerance, temperature too once the thermometer is in service [ASSUMPTION]. A
## value the data leaves unset holds it. Held back it only gives no silk: it never dies.
func enclosure_pause_reason(species_id: String) -> String:
	if climate_tag_reason() != "":
		return climate_tag_reason()
	if is_in_service(THERMOMETER_ID) and is_nan(_species_number(species_id, "ideal_temp_c")):
		return "temperature not set"
	if is_nan(enclosure_humidity(species_id)):
		return "humidity not set"
	return _out_of_range(_enclosure_causes(species_id))


## As molt_pause_causes(), by the species' own tolerances.
func _enclosure_causes(species_id: String) -> PackedStringArray:
	var causes: PackedStringArray = []
	if is_in_service(THERMOMETER_ID) and not _tolerates(species_id, "temp_tolerance_c", get_sensor(THERMOMETER_ID).error):
		causes.append("temperature")
	if not _tolerates(species_id, "humidity_tolerance_pct", hygrometer.error):
		causes.append("humidity")
	return causes


## False too if the tolerance isn't set.
func _tolerates(species_id: String, field: String, error: float) -> bool:
	return absf(error) <= _species_number(species_id, field)


## A number in the species' record, or NAN if it isn't set there.
func _species_number(species_id: String, field: String) -> float:
	var raw: Variant = DataManager.get_record(SPECIES_TABLE, StringName(species_id)).get(field)
	return float(raw) if raw is float or raw is int else NAN


func is_enclosure_spool_ready(species_id: String) -> bool:
	return is_caught(species_id) and not StringName(species_id) in NO_DOME_TANK and enclosures[species_id]["molt_stage"] == MoltStage.MOLTED \
		and not Molts.leave_her_be(self, species_id)


## As molt_text(), or "" before the catch.
func enclosure_text(species_id: String) -> String:
	if not is_caught(species_id):
		return ""
	var away: String = Pairing.busy_reason(self, species_id)
	var line: String = _molt_line(enclosures[species_id]["molt_progress"], enclosures[species_id]["molt_stage"],
		away if away != "" else shown_pause_reason(species_id))
	line = Molts.STATUS.get(Molts.stage(self, species_id), line)
	var bed: String = substrate_line(species_id) + silk_shelf_line(species_id)
	if species_id == VentSpider.SPECIES:
		return line + ". " + VentSpider.WORDS["tank"] + bed
	# One plain line says where it came from (no full stop: the caller ends the sentence).
	var origin: String = str(enclosure_origins.get(species_id, ""))
	if origin == ORIN_ORIGIN:
		return line + ". " + ORIN_LINE + bed
	if origin == STATION_ORIGIN:
		return line + ". " + STATION_LINE + bed
	if origin == TEST_POD_ORIGIN:
		return line + ". " + TEST_POD_LINE + bed
	if origin == CACHE_ORIGIN:
		return line + ". " + CACHE_LINE + bed
	if origin == BELT_ORIGIN:
		return line + ". " + BELT_LINE + bed
	if origin == PRESTIGE_ORIGIN:
		return line + ". " + PRESTIGE_LINE + bed
	if origin == KESTREL_ORIGIN:
		return line + ". " + KESTREL_LINE + bed
	return line + bed


func _tick_enclosures(delta_days: float) -> void:
	var webbed: bool = false
	for id: String in enclosures:
		var tank: Dictionary = enclosures[id]
		if StringName(id) in NO_DOME_TANK or tank["molt_stage"] == MoltStage.MOLTED or enclosure_pause_reason(id) != "" or Pairing.is_busy(self, id):
			continue
		tank["molt_progress"] = minf(1.0, tank["molt_progress"] + delta_days * SpiderCare.pace(self, id) / tank_molt_days(id))
		tank["molt_stage"] = int(_molt_stage_at(tank["molt_progress"]))
		webbed = true
	if webbed:
		enclosures_changed.emit()


## collect_spool() for a caught tarantula's tank, also in what `by_robot` and `damaged` do.
## The Terracotta Knee's quest counts what the players and the sitter collect, never a robot's.
## A robot's spool gives the lab no XP here: a full dome's worth would level it five times as
## fast as the first tank alone does [PLACEHOLDER].
func collect_enclosure_spool(species_id: String, player_id: String = "", by_robot: bool = false, damaged: bool = false) -> bool:
	if not is_enclosure_spool_ready(species_id):
		return false
	_add_spool(StringName(species_id), damaged)
	if species_id == TERRACOTTA_KNEE and not by_robot:
		var who: String = _player(player_id)
		_count_quest_action(local_player_id if who == MANAGER_ID else who, TERRACOTTA_COLLECT_COUNT)
	if species_id == VentSpider.SPECIES and not pack_wrapped and not by_robot:
		post_phone(VentSpider.WORDS["resin"])
	enclosures[species_id] = { "molt_progress": 0.0, "molt_stage": int(MoltStage.ACTIVE),
		"exuvia_until_day": 0 }
	_award_xp("robot_job" if by_robot else "collect_spool", player_id)
	if not by_robot:
		_award_lab_xp("lab_spool", player_id)
	silk_changed.emit(optical_silk_spools)
	enclosures_changed.emit()
	return true


## Host: puts a tarantula in the pairing tank, with a male on loan, and holds its readings at these set
## points. "" when done, otherwise why not (Pairing).
func start_pairing(mother: String, temp_c: float, humidity_pct: float) -> String:
	if FarmCommands.guest:
		return "Only the host starts a pairing."
	return Pairing.start(self, mother, temp_c, humidity_pct)


## Host: sells every sling in stock to Kestrel, their only buyer. "" when done, otherwise why not.
func sell_slings() -> String:
	if FarmCommands.guest:
		return "Only the host sells slings."
	return Pairing.sell(self)


## Host: offers the tarantula of this tank ("main" or a species id) a roach. "" when she takes it,
## otherwise why not (SpiderCare).
func feed_spider(tank: String) -> String:
	if FarmCommands.guest:
		return SpiderCare.line("guest")
	return SpiderCare.feed(self, tank)


## Host: fills every tarantula's dish. "" when done, otherwise why not.
func fill_dishes() -> String:
	if FarmCommands.guest:
		return SpiderCare.line("guest")
	return SpiderCare.fill(self)


## Whether the wrap is the farm's next step. Used by the rover's phone.
func terracotta_wrap_open() -> bool:
	if not _quest_open(TERRACOTTA_KNEE):
		return false
	var steps: Array = quest_state[TERRACOTTA_KNEE]["steps_done"]
	return "collect" in steps and not "wrap" in steps


## Host command: spend one whole spool and finish the farm's wrap step.
func wrap_steering_filaments(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Ask the host to wrap the encoder."
	if QuestEngine.is_done(self, TERRACOTTA_KNEE):
		return "The steering encoder is already wrapped."
	if not terracotta_wrap_open():
		return "Collect filaments from Orin's tank first."
	var index: int = _find_whole_spool(StringName(TERRACOTTA_KNEE))
	if index < 0:
		return "The encoder needs one whole Terracotta Knee spool."
	_take_spool_at(index)
	var who: String = _player(player_id)
	if who == MANAGER_ID:
		who = local_player_id
	_count_quest_action(who, TERRACOTTA_WRAP_COUNT)
	update_quests([who], false)
	silk_changed.emit(optical_silk_spools)
	return ""


## Usage multiplier on the zone rover in the Basalt Thermal Tunnels.
func terracotta_usage_multiplier() -> float:
	if not QuestEngine.is_done(self, TERRACOTTA_KNEE):
		return 1.0
	return clampf(DataManager.get_number(DRIFT_TABLE, "terracotta_filaments/usage_drift_multiplier", 1.0), 0.0, 1.0)


# --- Relay ----------------------------------------------------------------------

const GOSSAMER_QUEST_ID: String = "gossamer_link"
const GOSSAMER_SEAT_STEP_ID: String = "seat_silk"
const GOSSAMER_SPECIES: StringName = &"orbital_silk_spinner"
## Extra multiplicative lag cut while the Gossamer link is up [PLACEHOLDER].
const GOSSAMER_LAG_CUT_PCT: float = 20.0


## True while the relay holds a whole spool from `species_id` (or any whole spool if empty).
func has_relay_spool(species_id: StringName = &"") -> bool:
	return relay_slotted and not slotted_spool_damaged and (species_id == &"" or slotted_spool_species == species_id)


## Count of whole (undamaged) spools of `species_id` currently held in stock.
func whole_spools_of(species_id: StringName) -> int:
	var count: int = 0
	for i: int in _spool_species.size():
		if _spool_species[i] == species_id and not _is_spool_damaged(i):
			count += 1
	return count


## True once The Gossamer Link lab quest is done (derived from quest_state, no saved flag).
func gossamer_link_unlocked() -> bool:
	return QuestEngine.is_done(self, GOSSAMER_QUEST_ID)


## True when the Gossamer link is active: quest done AND a whole Silk-Spinner spool seated
## that isn't nearly spent.
func gossamer_link_up() -> bool:
	return gossamer_link_unlocked() and has_relay_spool(GOSSAMER_SPECIES) and relay_silk_fade_pct() < SILK_SPENT_PCT


## The lab gate the Loom console (and the phone Loom) sits behind.
const LOOM_GATE: String = "loom"


## Why the Loom cannot be opened from the field phone right now (lowercase, to follow
## "Loom"), or "". Requires both the Loom lab gate (level 40) and the relay dish linked
## (The Gossamer Link done).
func phone_loom_problem() -> String:
	var gate: String = lab_gate_note(LOOM_GATE)
	if gate != "":
		return gate
	if not gossamer_link_unlocked():
		return "needs The Gossamer Link, the relay dish"
	return ""


## Phone/HUD status text for the Gossamer link once unlocked, or "" before then.
func gossamer_status_text() -> String:
	if not gossamer_link_unlocked():
		return ""
	return "Gossamer link: up" if gossamer_link_up() else "Gossamer link: stuttering"


func _wants_gossamer_spool() -> bool:
	if not quest_state.has(GOSSAMER_QUEST_ID) or gossamer_link_unlocked():
		return false
	var entry: Variant = quest_state[GOSSAMER_QUEST_ID]
	if typeof(entry) != TYPE_DICTIONARY:
		return false
	var steps_done: Variant = (entry as Dictionary).get("steps_done", [])
	if typeof(steps_done) == TYPE_ARRAY and GOSSAMER_SEAT_STEP_ID in (steps_done as Array):
		return false
	return not has_relay_spool(GOSSAMER_SPECIES)


func _find_whole_spool(species_id: StringName) -> int:
	for i: int in _spool_species.size():
		if _spool_species[i] == species_id and not _is_spool_damaged(i):
			return i
	return -1


func _take_spool_at(index: int) -> Array:
	optical_silk_spools -= 1
	var taken: Array = [_spool_species[index], _is_spool_damaged(index)]
	_spool_species.remove_at(index)
	if index < _spool_damaged.size():
		_spool_damaged.remove_at(index)
	return taken


## A whole spool may take the place of a damaged one, which is thrown away, or of a
## whole one whose resulting lag multiplier is strictly higher, which goes back into
## stock [ASSUMPTION]. While The Gossamer Link is open and its seat_silk step is not
## done yet, a whole Silk-Spinner spool may also be seated to complete that step.
## The seated silk counts as faded as it is, so the same silk, fresh, may take its place, and a
## damaged spool that has faded may make way for a better damaged one.
func can_slot_spool() -> bool:
	if not relay_slotted:
		return optical_silk_spools > 0
	if slotted_spool_damaged:
		return optical_silk_spools > damaged_spools() or (relay_silk_fade_pct() > 0.0 and _has_stronger_spool(true))
	if _wants_gossamer_spool() and _find_whole_spool(GOSSAMER_SPECIES) >= 0:
		return true
	return _has_stronger_spool(false)


## Is there a damaged (or a whole) spool in stock that cuts more lag than the relay's silk does now?
func _has_stronger_spool(damaged: bool) -> bool:
	var current_mult: float = get_relay_lag_multiplier()
	for i: int in _spool_species.size():
		if _is_spool_damaged(i) == damaged and _lag_mult_for(_spool_species[i], damaged) < current_mult:
			return true
	return false


## `score` is Thread the Spool's (MinigameScore.SKIPPED with no game). It is
## read in one place: the seat's own XP and the lab's XP for it are times
## MinigameScore.xp_factor(score), which is 1.0 for a skip and a poor try. Which
## spool is taken, the lag and the relay do not see it. A whole spool that has faded goes back
## into stock damaged [ASSUMPTION], so taking it out never makes it fresh again.
func slot_spool_into_relay(player_id: String = "", score: int = MinigameScore.SKIPPED) -> bool:
	if not can_slot_spool():
		return false
	var gossamer_idx: int = _find_whole_spool(GOSSAMER_SPECIES) if _wants_gossamer_spool() else -1
	var taken: Array = _take_spool_at(gossamer_idx) if gossamer_idx >= 0 else _take_spool(false)
	if relay_slotted and not slotted_spool_damaged:
		_add_spool(slotted_spool_species, relay_silk_fade_pct() > 0.0)
	slotted_spool_species = taken[0]
	slotted_spool_damaged = taken[1]
	slotted_spool_fade_pct = 0.0
	relay_slotted = true
	var xp_scale: float = MinigameScore.xp_factor(score)
	_award_xp("slot_spool", player_id, xp_scale)
	_award_lab_xp("lab_spool", player_id, xp_scale)
	silk_changed.emit(optical_silk_spools)
	relay_changed.emit(relay_slotted)
	return true


## Resulting uplink lag multiplier if `species_id` (whole or damaged) is seated in the relay,
## with `fade_pct` of its silk's effect gone. The Gossamer link's own cut doesn't fade: it is
## there until the silk is nearly spent, and then it isn't.
func _lag_mult_for(species_id: StringName, damaged: bool, fade_pct: float = 0.0) -> float:
	var spool_pct: float = DataManager.get_number(ITEMS_TABLE, "optical_silk_spool/relay_lag_reduction_pct", 0.0)
	if damaged:
		spool_pct *= DataManager.get_number(ITEMS_TABLE, "optical_silk_spool/damaged_reduction_share", 1.0)
	var species_pct: float = _species_lag_pct(species_id)
	var mult: float = (1.0 - spool_pct / 100.0) * (1.0 - species_pct / 100.0)
	mult = lerpf(mult, 1.0, fade_pct / 100.0)
	if gossamer_link_unlocked() and not damaged and species_id == GOSSAMER_SPECIES and fade_pct < SILK_SPENT_PCT:
		mult *= (1.0 - GOSSAMER_LAG_CUT_PCT / 100.0)
	return clampf(mult, 0.0, 1.0)


## Multiplier applied to rover uplink lag (1.0 = no upgrade). The spool's base
## cut and the spinning species' lag_reduction_pct stack multiplicatively:
## (1 - spool%) * (1 - species%). Curlyhair: 0.40 * 0.95 = 0.38; Orbital
## Silk-Spinner: 0.40 * 0.70 = 0.28. A damaged spool gives only part of the
## base cut. Once The Gossamer Link is done and a whole Silk-Spinner spool
## stays seated, an extra 20 % cut stacks multiplicatively (0.28 * 0.80 = 0.224).
## Silk that has faded cuts less: Curlyhair's at its weakest gives 1 - 0.62 * 0.5 = 0.69.
func get_relay_lag_multiplier() -> float:
	if not relay_slotted:
		return 1.0
	return _lag_mult_for(slotted_spool_species, slotted_spool_damaged, relay_silk_fade_pct())


# --- Silk Fades When She Sulks ---
# The Fade of docs/design/story-acts/concept-fable.md: the relay's silk goes by how its spider
# is, not by what the display says.

## What one morning with its spider unwell takes from the relay silk, in % of a fresh spool's
## effect, and the most it ever loses. [PLACEHOLDER]
const SILK_FADE_PCT: float = 10.0
const SILK_FADE_MAX_PCT: float = 50.0
## From here on it is nearly spent, and the Gossamer link stutters. [PLACEHOLDER]
const SILK_SPENT_PCT: float = 40.0
## Said on a morning when it fades. No instrument, no amount and no direction. [PLACEHOLDER]
const SILK_FADES_LINE: String = "The relay silk is losing its hold. She isn't herself either."


## How much of its effect the relay's silk has lost, in % of fresh.
func relay_silk_fade_pct() -> float:
	return clampf(slotted_spool_fade_pct, 0.0, SILK_FADE_MAX_PCT) if relay_slotted else 0.0


## The state of the relay's silk in a word or two: "fresh", "tired" or "nearly spent" [PLACEHOLDER].
## "" with no silk in it, and for a damaged spool that hasn't faded: nobody would call that fresh.
func relay_silk_word() -> String:
	if relay_silk_fade_pct() >= SILK_SPENT_PCT:
		return "nearly spent"
	if relay_silk_fade_pct() > 0.0:
		return "tired"
	return "fresh" if relay_slotted and not slotted_spool_damaged else ""


## Host, each morning: silk whose spider is unwell loses a little more. It stops when she is
## content again, and only a fresh spool brings the effect back.
func _fade_relay_silk() -> void:
	if FarmCommands.guest or not relay_slotted or not _is_relay_spider_unwell():
		return
	var faded: float = minf(relay_silk_fade_pct() + SILK_FADE_PCT, SILK_FADE_MAX_PCT)
	if faded <= relay_silk_fade_pct():
		return
	slotted_spool_fade_pct = faded
	_rescue_notes.append(SILK_FADES_LINE)  # posted after the audit's lines
	relay_changed.emit(relay_slotted)


## Is the true climate more than the spider that spun the relay's silk stands? The same limits as
## SpiderMood.climate_out(), read from this farm's own sensors. A tag stops the reading and not the
## weather. A spider with no tank on this farm, or away in the pairing tank, is never unwell here.
func _is_relay_spider_unwell() -> bool:
	var species: String = String(slotted_spool_species)
	var main: bool = slotted_spool_species == dome_species_id
	if not main and (not is_caught(species) or slotted_spool_species in NO_DOME_TANK) or Pairing.in_tank(self, species):
		return false
	for row: Array in [[THERMOMETER_ID, "ideal_temp_c", "temp_tolerance_c"], [HYGROMETER_ID, "ideal_humidity_pct", "humidity_tolerance_pct"]]:
		if not is_in_service(row[0]):
			continue
		var sensor: DriftingSensor = get_sensor(row[0])
		var limit: float = sensor.mpe
		if not main:
			limit = NAN if is_nan(_species_number(species, row[1])) else _species_number(species, row[2])
		if absf(sensor.error) > limit:  # never true for a limit that isn't set
			return true
	return false


## The species' own cut. One not set (an undesigned morph) cuts nothing.
func _species_lag_pct(species_id: StringName) -> float:
	var pct: float = _species_number(species_id, "lag_reduction_pct")
	return 0.0 if is_nan(pct) else pct


func get_dome_species() -> Dictionary:
	return DataManager.get_record(SPECIES_TABLE, dome_species_id)


# --- Credibility and contracts (Ryan, 2026-11-22) -------------------------------

func _cred_number(key: String, fallback: float) -> float:
	return DataManager.get_number(ECONOMY_TABLE, "credibility/" + key, fallback)


func _cred_bands() -> Array[Dictionary]:
	var bands: Array[Dictionary] = []
	var raw: Variant = DataManager.get_value(ECONOMY_TABLE, "credibility/bands", [])
	if typeof(raw) == TYPE_ARRAY:
		for band: Variant in raw:
			if typeof(band) == TYPE_DICTIONARY:
				bands.append(band)
	if bands.is_empty():
		bands.append({ "name": "Provisional", "min_points": 0 })
	return bands


## Starting credibility, with no contract.
func reset_credibility() -> void:
	credibility = int(_cred_number("start_points", 10.0))
	_best_band = credibility_band_index()
	contract_state = ""
	contract_run = 0
	job_board.clear()
	active_jobs.clear()
	_board_day = -1
	_board_band = -1
	_board_taken.clear()


func credibility_band_index(points: int = -1) -> int:
	if points < 0:
		points = credibility
	var bands: Array[Dictionary] = _cred_bands()
	var index: int = 0
	for i: int in bands.size():
		if points >= int(bands[i].get("min_points", 0)):
			index = i
	return index


func credibility_band() -> String:
	return str(_cred_bands()[credibility_band_index()].get("name", ""))


## "TRUSTED, 40 % to ACCREDITED", or just the band at the top.
func credibility_text() -> String:
	var bands: Array[Dictionary] = _cred_bands()
	var index: int = credibility_band_index()
	var text: String = str(bands[index].get("name", "")).to_upper()
	if index + 1 < bands.size():
		var low: int = int(bands[index].get("min_points", 0))
		var high: int = int(bands[index + 1].get("min_points", 0))
		var pct: int = clampi(floori(100.0 * (credibility - low) / maxf(high - low, 1.0)), 0, 99)
		text += ", %d %% to %s" % [pct, str(bands[index + 1].get("name", "")).to_upper()]
	return text


## Settles the Drift Exposure tier. The host's alone: a guest is sent it. A robot's work at
## dawn waits for the morning's own step, so a round half done does not raise the tier.
func _note_exposure(morning: bool, day: int) -> void:
	if FarmCommands.guest or _morning:
		return
	var target: int = DriftExposure.tier_for(DriftExposure.of(self, day, tagged_out())["pct"])
	var next: Array[int] = DriftExposure.step(exposure_tier, exposure_calm_mornings, target, morning)
	exposure_tier = next[0]
	exposure_calm_mornings = next[1]
	RecoveryChain.offer(self, day)
	drift_exposure_changed.emit()
	CertaintyCase.warn(self)


## Instruments taken out of use, which count as zero in Drift Exposure.
func tagged_out() -> Array[String]:
	return tagged_instruments


func is_tagged(instrument_id: String) -> bool:
	return tagged_instruments.has(instrument_id)


## Hangs the red tag on an instrument in service, or takes it off. Any player may, from
## anywhere. Returns "" or why not. The phone names the instrument, never the player.
func set_tag_out(instrument_id: String, on: bool) -> String:
	if get_sensor(instrument_id) == null:
		return "No such instrument."
	if on == is_tagged(instrument_id):
		return "%s %s." % [instrument_name(instrument_id, true), "is already tagged" if on else "has no tag on it"]
	if on and not instrument_id in bench_unit_ids() + standard_ids():
		return "%s is not in use." % instrument_name(instrument_id, true)
	if on and at_oirm.has(instrument_id):
		return "%s is at OIRM until day %d." % [instrument_name(instrument_id, true), at_oirm[instrument_id]]
	if on:
		tagged_instruments.append(instrument_id)
		CertaintyCase.tagged(self, instrument_id)
		post_phone("TAG: %s tagged %s. %s" % [instrument_name(instrument_id, true), TagOut.TAG, TagOut.stops(self, instrument_id)])
		_note_exposure(false, GameClock.get_day_index())
	else:
		_lift_tag(instrument_id, "Back in use")
	return ""


## Takes the tag off, if there is one, and says so on the phone.
func _lift_tag(instrument_id: String, why: String) -> void:
	if not is_tagged(instrument_id):
		return
	tagged_instruments.erase(instrument_id)
	post_phone("TAG: %s. The tag is off the %s." % [why, instrument_name(instrument_id, true)]) # [PLACEHOLDER]
	_note_exposure(false, GameClock.get_day_index())


## "DRIFT: IN SPEC. Unverified dependence: 0 %" for the phone.
func exposure_text() -> String:
	return DriftExposure.text(self, GameClock.get_day_index(), exposure_tier, tagged_out())


## Moves credibility by `points` (kept between 0 and the maximum), announces a
## new best band, and offers the first contract once its band is reached.
func change_credibility(points: int, reason: String = "adjustment") -> void:
	if points == 0:
		return
	var before := credibility
	credibility = clampi(credibility + points, 0, int(_cred_number("max_points", 100.0)))
	var delta := credibility - before
	if delta != 0 and reason != "":
		post_phone("Trust %s%s: %s" % ["+" if delta > 0 else "", SP811.integer(delta), reason])
	credibility_changed.emit(credibility)
	var index: int = credibility_band_index()
	if index > _best_band:
		_best_band = index
		post_phone("OIRM: Lab credibility raised to %s." % credibility_band().to_upper())
	# A band change (up or down) changes the jobs on offer now, not next
	# morning; the morning builds its board after the audit.
	if index != _board_band and not _morning and _board_day >= 0:
		refresh_job_board(GameClock.get_day_index())
	if contract_state == "" and index >= _contract_offer_band_index():
		_offer_first_contract()


func _credibility_after_audit(report: Dictionary) -> void:
	if report.get("warning", false):
		change_credibility(int(_cred_number("warning_audit_points", -5.0)), "audit warning")
	elif report["passed"]:
		if not CertaintyCase.left_unjudged(report):
			change_credibility(int(_cred_number("clean_audit_points", 10.0)), "clean audit")
	else:
		change_credibility(int(_cred_number("failed_audit_points", -10.0)), "failed audit")


## Using an overdue standard costs trust. The contract counts a run of on-time,
## traceable calibrations by the player; a late or untraceable one restarts it.
## The manager's one-time favor counts for nothing either way.
func _credibility_after_calibration(record: Dictionary) -> void:
	if record.get("performed_by", "") == MANAGER_ID:
		return
	if record.get("standard_overdue", false):
		change_credibility(int(_cred_number("overdue_standard_used_points", -5.0)), "used an overdue standard")
	if is_commissioning(record["instrument_id"]):
		return  # not the colony's unit until its robot is released
	if contract_state != "active":
		return
	if record.get("programmed_by", "") != "":
		return  # a robot's work neither counts nor breaks the player's run
	if get_sensor(record["instrument_id"]).role == "standard":
		return  # the run counts the colony's units
	var needed: int = contract_run_needed()
	var good: bool = record.get("on_time", false) and record.get("traceable", false)
	# A repeat before the unit has run half its interval since its last
	# traceable calibration neither counts nor breaks the run. (Unlike
	# interval_evidence, an untraceable adjustment in between doesn't block it.)
	if good and not record_ran_half(record):
		return
	if good:
		contract_run += 1
		if contract_run >= needed:
			contract_state = "complete"
			var standard: String = contract_standard_id()
			post_phone("OIRM CONTRACT complete: %d on-time calibrations in a row. Bram can sell you the %s for %s (%d %% off)." % [
				needed, instrument_name(standard), standard_price_text(standard, MANAGER_ID), contract_discount_pct()])
			upgrades_changed.emit()
		else:
			post_phone("OIRM CONTRACT: %d of %d on-time calibrations in a row." % [contract_run, needed])
		credibility_changed.emit(credibility)
	elif contract_run > 0:
		contract_run = 0
		post_phone("OIRM CONTRACT: run restarted (%s). 0 of %d." % [
			"late calibration" if not record.get("on_time", false) else "not traceable", needed])
		credibility_changed.emit(credibility)


## The phone's contract row. In a `zone`, the deepest depth reached there under it (ZoneDepth.deepest_text);
## on the farm none, where the dome's fast travel panel has them all.
func contract_phone_text(zone: String = "") -> String:
	var deepest: String = ZoneDepth.deepest_text(deepest_depth, zone)
	var contract: String = contract_text()
	return contract if deepest == "" else (deepest if contract == "" else contract + "
" + deepest)


## The open contract objective for the phone, "" when there is none.
func contract_text() -> String:
	match contract_state:
		"active":
			var standard: String = contract_standard_id()
			return "OIRM CONTRACT: %d of %d in a row, on time, traceable\nA unit counts again once half its interval has passed\nReward: %s for %s" % [
				contract_run, contract_run_needed(),
				_model_name(standard), _contract_price_text(standard)]
		"complete":
			return "OIRM CONTRACT DONE: %s at Bram's" % _model_name(contract_standard_id())
	return ""


## The model part of a short name, e.g. "HB-700" from "HB-700 pressure controller".
func _model_name(instrument_id: String) -> String:
	return get_sensor(instrument_id).short_name.get_slice(" ", 0)


## The contract price, e.g. "800 CR + 4 crystal ore", even before it is earned.
func _contract_price_text(standard_id: String) -> String:
	var sensor: DriftingSensor = get_sensor(standard_id)
	return "%s CR + %d crystal ore" % [SP811.integer(_discounted(sensor.price_credits)), sensor.price_ore]


func contract_standard_id() -> String:
	return str(DataManager.get_value(ECONOMY_TABLE, "credibility/first_contract/standard_id", ""))


func contract_run_needed() -> int:
	return maxi(int(_cred_number("first_contract/on_time_calibrations", 5.0)), 1)


func contract_discount_pct() -> int:
	return clampi(int(_cred_number("first_contract/discount_pct", 50.0)), 0, 100)


func _contract_offer_band_index() -> int:
	return _band_index_named(str(DataManager.get_value(ECONOMY_TABLE, "credibility/first_contract/offer_band", "")))


## Index of the band called `band_name`; past the last band if unknown.
func _band_index_named(band_name: String) -> int:
	var bands: Array[Dictionary] = _cred_bands()
	for i: int in bands.size():
		if str(bands[i].get("name", "")) == band_name:
			return i
	return bands.size()


func _offer_first_contract() -> void:
	var standard: String = contract_standard_id()
	var sensor: DriftingSensor = get_sensor(standard)
	if sensor == null:
		return
	if owned_standards.has(standard):
		contract_state = "waived"
		credibility_changed.emit(credibility)
		post_phone("OIRM CONTRACT closed: the %s is already on the colony." % instrument_name(standard))
		return
	contract_state = "active"
	contract_run = 0
	credibility_changed.emit(credibility)
	# Short of the row's lab level, it is the provisional way through (section
	# 3.2.1): offered all the same, and its quest pays lab XP toward the level.
	var provisional: bool = not lab_gate_open("first_contract")
	post_phone("OIRM CONTRACT offered%s: make %d calibrations in a row on time and traceable, and Bram will sell you the %s for %s CR + %d crystal ore (%d %% off)%s. Calibrating a unit again before it has run half its interval doesn't count." % [
		" (provisional: OIRM asks for lab level %s and the lab is level %s, so finishing it also lifts the lab level)" % [
			SP811.integer(lab_gate_level("first_contract")), SP811.integer(lab_level())] if provisional else "",
		contract_run_needed(), instrument_name(standard), SP811.integer(_discounted(sensor.price_credits)),
		sensor.price_ore, contract_discount_pct(),
		" once Tier %d is open to the lab" % sensor.tier if tier_problem(standard) != "" else ""])


# --- Paid calibration jobs (Ryan, 2026-11-22) -------------------------------------

func _jobs_number(key: String, fallback: float) -> float:
	return DataManager.get_number(ECONOMY_TABLE, "jobs/" + key, fallback)


## Discipline -> ids of the standards that can do its jobs.
func job_disciplines() -> Dictionary:
	var raw: Variant = DataManager.get_value(ECONOMY_TABLE, "jobs/disciplines", {})
	return raw if typeof(raw) == TYPE_DICTIONARY else {}


func _job_templates() -> Array[Dictionary]:
	var templates: Array[Dictionary] = []
	var raw: Variant = DataManager.get_value(ECONOMY_TABLE, "jobs/templates", [])
	if typeof(raw) == TYPE_ARRAY:
		for entry: Variant in raw:
			if typeof(entry) == TYPE_DICTIONARY:
				templates.append(entry)
	return templates


## The lowest band any job opens at, e.g. "Trusted".
func jobs_open_band() -> String:
	var lowest: int = _cred_bands().size()
	for template: Dictionary in _job_templates():
		lowest = mini(lowest, _band_index_named(str(template.get("min_band", ""))))
	return str(_cred_bands()[lowest].get("name", "")) if lowest < _cred_bands().size() else ""


## Owned standards that can do `job` (its discipline, at its tier or better),
## best first: those that give a traceable result, then the higher tier.
func job_standards(job: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	var listed: Variant = job_disciplines().get(str(job.get("discipline", "")), [])
	if typeof(listed) != TYPE_ARRAY:
		return ids
	for raw_id: Variant in listed:
		var id: String = str(raw_id)
		var sensor: DriftingSensor = get_sensor(id)
		if sensor != null and owned_standards.has(id) and sensor.tier >= int(job.get("min_tier", 0)):
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var a_good: bool = standard_problem(a) == ""
		if a_good != (standard_problem(b) == ""):
			return a_good
		return get_sensor(a).tier > get_sensor(b).tier)
	return ids


## The lab-level gate a job of this band waits for: the board's, or the one for
## the band of the row accredited_jobs and above.
func job_gate_id(band_name: String) -> String:
	return "accredited_jobs" if _band_index_named(band_name) >= _gated_jobs_band_index() else "job_board"


## The band whose jobs wait for the row accredited_jobs ("band" in lab_gates).
## Past every band if the row names none.
func _gated_jobs_band_index() -> int:
	return _band_index_named(str(DataManager.get_record(SKILLS_TABLE, &"accredited_jobs", "lab_gates").get("band", "")))


## Why `job` can't be accepted now, or "".
func job_accept_problem(job: Dictionary) -> String:
	var band_name: String = str(job.get("min_band", ""))
	if _band_index_named(band_name) > credibility_band_index():
		return "Needs %s credibility." % band_name.to_upper()
	var gate: String = lab_gate_problem("job_board", "The job board")
	if gate == "":
		gate = lab_gate_problem(job_gate_id(band_name), "%s jobs" % band_name)
	if gate != "":
		return gate
	var area_problem: String = job_area_problem(job)
	if area_problem != "":
		return area_problem
	if job_standards(job).is_empty():
		var tier: int = int(job.get("min_tier", 0))
		return "Needs your own %s standard%s." % [job.get("discipline", "?"),
			" (Tier %s or better)" % SP811.integer(tier) if tier > 0 else ""]
	var standard: String = job_bench_standard(job)
	if standard == "":
		return job_bench_problem(job)
	# The customer wants a traceable result: the standard must be in date now.
	var chain: Dictionary = traceability_chain(standard)
	if not chain.get("traceable", false):
		return "Needs a traceable %s standard: %s." % [job.get("discipline", "?"), chain.get("text", "?")]
	return ""


## Takes offer `index` off the board. Returns "" or why it can't be taken.
func accept_job(index: int) -> String:
	if index < 0 or index >= job_board.size():
		return "That job is gone."
	var offer: Dictionary = job_board[index]
	var problem: String = job_accept_problem(offer)
	if problem != "":
		return problem
	job_board.remove_at(index)
	_board_taken.append(str(offer.get("id", "")))
	var today: int = GameClock.get_day_index()
	var job: Dictionary = offer.duplicate(true)
	job["job_id"] = "JOB-%04d" % _next_job_number
	_next_job_number += 1
	job["accepted_day"] = today
	job["due_day"] = today + maxi(int(offer.get("due_in_days", 2)), 0)
	active_jobs.append(job)
	post_phone("%s accepted: %s for %s. Calibrate it at the bench by day %s with a traceable standard for %s CR." % [
		job["job_id"], job.get("item", "?"), job.get("customer", "?"),
		SP811.integer(job["due_day"]), SP811.integer(int(job.get("pay", 0)))])
	jobs_changed.emit()
	return ""


func active_job(job_id: String) -> Dictionary:
	for job: Dictionary in active_jobs:
		if job["job_id"] == job_id:
			return job
	return {}


# --- A job handed out by a quest (quests_levels_story.md section 6, S3) -----------

## The mark on a job a quest handed out: the quest's id, on the job in
## active_jobs and on its row in job_log. A board job has none. Such a job is
## never on the board: the board is filled from data/economy.json's templates
## only, and this job comes from the quest (data/quests.json, `job`).
const QUEST_JOB: String = "quest"


## The accepted job `quest_id` handed out, or {}.
func quest_job(quest_id: String) -> Dictionary:
	for job: Dictionary in active_jobs:
		if quest_id != "" and str(job.get(QUEST_JOB, "")) == quest_id:
			return job
	return {}


## True once `quest_id` has handed out its job: it is in active_jobs, or it was
## done and has its row in job_log.
func has_quest_job(quest_id: String) -> bool:
	if quest_id == "":
		return false
	if not quest_job(quest_id).is_empty():
		return true
	for row: Dictionary in job_log:
		if str(row.get(QUEST_JOB, "")) == quest_id:
			return true
	return false


## Host, from the quests' look (QuestEngine): puts the job of `quest_id` in
## active_jobs, as accept_job does a board offer, unless this quest's job is
## there already or was done. Returns the job, or {} when none was handed out.
## Nothing is asked of the lab first (job_accept_problem): the envelope is under
## the airlock whether or not the lab can do it yet, and the bench says what is
## missing. It says nothing on the phone; the caller does (quest_job_text).
func issue_quest_job(quest_id: String, template: Dictionary) -> Dictionary:
	if quest_id == "" or has_quest_job(quest_id):
		return {}
	var today: int = GameClock.get_day_index()
	var job: Dictionary = template.duplicate(true)
	job[QUEST_JOB] = quest_id
	job["job_id"] = "JOB-%04d" % _next_job_number
	_next_job_number += 1
	job["accepted_day"] = today
	job["due_day"] = today + maxi(int(template.get("due_in_days", 2)), 0)
	active_jobs.append(job)
	jobs_changed.emit()
	return job


## "JOB-0004 is yours, not the board's: a gauge for Chet's customer. Calibrate
## it at the bench by day 9 with a traceable standard for 200 CR."
func quest_job_text(job: Dictionary) -> String:
	return "%s is yours, not the board's: %s for %s. Calibrate it at the bench by day %s with a traceable standard for %s CR." % [
		job.get("job_id", "?"), job.get("item", "?"), job.get("customer", "?"),
		SP811.integer(int(job.get("due_day", 0))), SP811.integer(int(job.get("pay", 0)))]


## The standard complete_job would use for `job` today: the best one not at
## OIRM, or "" if there is none.
func job_bench_standard(job: Dictionary) -> String:
	for id: String in job_standards(job):
		if not at_oirm.has(id) and not is_tagged(id):
			return id
	return ""


## What the job asks for when no suitable standard is owned: its tier and discipline.
func job_standard_needed_text(job: Dictionary) -> String:
	var tier: int = int(job.get("min_tier", 0))
	var discipline: String = str(job.get("discipline", "")).replace("_", " ")
	var kind: String = ("%s standard" % discipline) if discipline != "" else "standard"
	if tier > 0:
		return "You need a tier %s %s for this job." % [SP811.integer(tier), kind]
	return "You need a %s for this job." % kind


## Why `job` can't be done at the bench now, or "".
func job_bench_problem(job: Dictionary, player_id: String = "") -> String:
	if job_bench_standard(job) != "":
		var cutoff: int = int(job.get("due_day", 0)) + maxi(int(_jobs_number("late_grace_days", 3.0)), 0)
		if job_finish_day(job, player_id) > cutoff:
			return "Not enough time: %s cancels at 06:00 on day %s." % [job.get("customer", "?"), SP811.integer(cutoff + 1)]
		return ""
	var owned: Array[String] = job_standards(job)
	if owned.is_empty():
		return job_standard_needed_text(job)
	for id: String in owned:
		if is_tagged(id):
			return TagOut.refusal(self, id)
	return "The %s is at OIRM until day %s." % [instrument_name(owned[0], true), SP811.integer(int(at_oirm[owned[0]]))]


## Bench time of `job` for this player, after their Calibration skill.
func job_minutes(job: Dictionary, player_id: String = "") -> float:
	return float(job.get("bench_minutes", 0.0)) * skill_factor("bench_time", player_id)


## The day the bench work on `job` would end if the player started now.
func job_finish_day(job: Dictionary, player_id: String = "") -> int:
	return floori(GameClock.elapsed_days + job_minutes(job, player_id) / 1440.0) + 1


## The bench grade on `standard_id`'s current certificate ("Good", "Fine",
## "Reference"), or "" if it has none: a certificate from OIRM, or a bench
## calibration that was not graded, carries no grade.
func job_standard_grade(standard_id: String) -> String:
	return str(certificates.get(standard_id, {}).get("grade", ""))


## Calibrates the customer's item at the bench against the best standard for
## the job. The bench time passes first; the job is late if the work ends
## after due_day, and not traceable if the standard was overdue when the work
## began. Each cuts the pay and costs credibility; a clean, on-time job earns
## a little. Returns { ok, reason } on failure, else the result written to
## job_log.
func complete_job(job_id: String, player_id: String = "") -> Dictionary:
	var job: Dictionary = active_job(job_id)
	if job.is_empty():
		return { "ok": false, "reason": "No such job." }
	var problem: String = job_bench_problem(job, player_id)
	if problem != "":
		return { "ok": false, "reason": problem }
	var standard_id: String = job_bench_standard(job)
	var fault: String = standard_problem(standard_id)
	var traceable: bool = fault == ""
	# The work takes its time. The job stays active, marked at the bench, so a
	# morning during it neither cancels it nor offers it again.
	var minutes: float = job_minutes(job, player_id)
	if GameClock.waits_within(minutes / 1440.0):
		return { "ok": false, "reason": NO_TIME_TONIGHT }
	job["at_bench"] = true
	if minutes > 0.0:
		GameClock.advance(minutes / 1440.0)
	active_jobs.erase(job)
	# Taken today: a promotion from this payout must not offer it again. A
	# quest's job was never the board's to offer.
	if str(job.get(QUEST_JOB, "")) == "":
		_board_taken.append(str(job.get("id", "")))
	var today: int = GameClock.get_day_index()
	var on_time: bool = today <= int(job["due_day"])
	var offered: int = int(job.get("pay", 0))
	var pay: float = float(offered)
	var points: int = 0
	# A job that says flat_cut_pct (a quest's) is cut once by that much for late,
	# untraceable or both, in place of the board's two cuts.
	var flat: bool = job.has("flat_cut_pct")
	if flat and not (on_time and traceable):
		pay *= (100.0 - clampf(float(job["flat_cut_pct"]), 0.0, 100.0)) / 100.0
	if not on_time:
		if not flat:
			pay *= (100.0 - clampf(_jobs_number("late_pay_cut_pct", 50.0), 0.0, 100.0)) / 100.0
		points += int(_jobs_number("late_job_points", -3.0))
	if not traceable:
		if not flat:
			pay *= (100.0 - clampf(_jobs_number("untraceable_pay_cut_pct", 75.0), 0.0, 100.0)) / 100.0
		points += int(_jobs_number("untraceable_job_points", -5.0))
	if on_time and traceable:
		points = int(_jobs_number("clean_job_points", 2.0))
	# The bench grade of the standard's last calibration adds a share of the
	# offered pay (Fine +10 %, Reference +20 % [PLACEHOLDER]). Only a traceable
	# job: an overdue standard's grade vouches for nothing [ASSUMPTION].
	var grade: String = job_standard_grade(standard_id) if traceable else ""
	var bonus: int = roundi(offered * MinigameScore.job_bonus_for_grade(grade))
	pay += bonus
	var result: Dictionary = {
		"ok": true,
		"job_id": job_id,
		"customer": job.get("customer", ""),
		"item": job.get("item", ""),
		"standard_id": standard_id,
		"day": today,
		"on_time": on_time,
		"traceable": traceable,
		"standard_problem": fault,
		"offered": offered,
		"pay": roundi(pay),
		"points": points,
		"bench_minutes": minutes,
	}
	# Only a job that earned a grade bonus has these keys.
	if bonus > 0:
		result["grade"] = grade
		result["grade_bonus"] = bonus
	# A quest's job says so on its row, and only such a row has the key.
	if str(job.get(QUEST_JOB, "")) != "":
		result[QUEST_JOB] = str(job[QUEST_JOB])
	CertaintyCase.note_job(self, job, result)
	# The Long Recal: which recovery job it was, and the stamp on the customer's certificate.
	if job.get("recovery", false):
		result["recovery"] = str(job.get("id", ""))
	if traceable and RecoveryChain.certificate_day(self) >= 0:
		result["returned_to_spec"] = RecoveryChain.certificate_day(self)
	job_log.append(result)
	add_credits(result["pay"])
	_xp_after_job(result, player_id)
	# Report the change the score actually made (it stops at 0 and the maximum).
	var before: int = credibility
	change_credibility(points, "")  # The job receipt includes the trust reason.
	result["points"] = credibility - before
	post_phone(job_result_text(result))
	jobs_changed.emit()
	return result


## "JOB-0003 done for Lin: 100 CR, on time and traceable. Trust +2: job done."
func job_result_text(result: Dictionary) -> String:
	var problems: PackedStringArray = []
	if not result["on_time"]:
		problems.append("LATE")
	if not result["traceable"]:
		problems.append("NOT TRACEABLE (%s %s)" % [_model_name(result["standard_id"]), result.get("standard_problem", "overdue")])
	var points: int = result["points"]
	var bonus: String = ""
	if int(result.get("grade_bonus", 0)) > 0:
		bonus = " (+%s CR for a %s standard)" % [SP811.integer(int(result["grade_bonus"])), result.get("grade", "")]
	var trust := ""
	if points != 0:
		var reason := "job done"
		if not problems.is_empty():
			reason = "late job" if result["traceable"] else ("untraceable job" if result["on_time"] else "late, untraceable job")
		trust = " Trust %s%s: %s." % ["+" if points > 0 else "", SP811.integer(points), reason]
	if result.has("returned_to_spec"):
		trust += " " + RecoveryChain.line("stamped_job") % RecoveryChain.certificate_text(int(result["returned_to_spec"]))
	return "%s done for %s: %s CR%s%s.%s" % [
		result["job_id"], result["customer"], SP811.integer(result["pay"]),
		", on time and traceable" if problems.is_empty()
			else " of %s, %s" % [SP811.integer(result["offered"]), " and ".join(problems)],
		bonus, trust + ("" if not result.has("as_found_result") else " " + CertaintyCase.record_text(self, result))]


## Jobs left past their grace days are cancelled without a trust penalty.
func _expire_jobs(day: int) -> void:
	var grace: int = maxi(int(_jobs_number("late_grace_days", 3.0)), 0)
	for job: Dictionary in active_jobs.duplicate():
		if not job.get("at_bench", false) and day > int(job["due_day"]) + grace:
			active_jobs.erase(job)
			# A quest's job costs nothing when it runs out: the quest hands it out
			# again at its next look, this same morning. Said now, so the line is
			# before the one that brings it back: _morning_notes are posted after
			# that look, which would put "ran out" after the new job's line.
			if str(job.get(QUEST_JOB, "")) != "":
				post_phone("%s ran out: %s went back to %s." % [job["job_id"], job.get("item", "?"), job.get("customer", "?")])
				jobs_changed.emit()
				continue
			var note: String = "%s cancelled: %s took %s elsewhere." % [job["job_id"], job.get("customer", "?"), job.get("item", "?")]
			if _morning:
				_morning_notes.append(note)
			else:
				post_phone(note)
			jobs_changed.emit()


## Rows of lab_gates that each add one job to the board's base size, in order.
const BOARD_SLOT_GATES: Array[String] = ["board_4_jobs", "board_5_jobs"]
const BOARD_SLOT_WORDS: Array[String] = ["A fourth job", "A fifth job"]


## True if this extra-slot row is in the table, built, and open (a kept row counts).
func _board_slot_open(gate_id: String) -> bool:
	var row: Dictionary = DataManager.get_record(SKILLS_TABLE, StringName(gate_id), "lab_gates")
	return not row.is_empty() and row.get("built", true) and lab_gate_open(gate_id)


## How many jobs a board holds: economy `board_size`, plus one for each open
## extra-slot row (4th job at lab level 28, 5th at 65 [PLACEHOLDER]). Taken at
## the board refresh, so a slot that opens mid-day shows at the next one.
func job_board_size() -> int:
	var size: int = maxi(int(_jobs_number("board_size", 3.0)), 0)
	for gate: String in BOARD_SLOT_GATES:
		if _board_slot_open(gate):
			size += 1
	return size


## When the next slot opens, in the board note's words: "A fourth job at lab
## level 28." "" when the board is shut or every slot is open.
func job_board_slot_note() -> String:
	var open_band: String = jobs_open_band()
	if open_band == "" or credibility_band_index() < _band_index_named(open_band) or not lab_gate_open("job_board"):
		return ""
	for i: int in BOARD_SLOT_GATES.size():
		var row: Dictionary = DataManager.get_record(SKILLS_TABLE, StringName(BOARD_SLOT_GATES[i]), "lab_gates")
		if row.is_empty() or not row.get("built", true) or lab_gate_open(BOARD_SLOT_GATES[i]):
			continue
		return "%s at lab level %s." % [BOARD_SLOT_WORDS[i], SP811.integer(lab_gate_level(BOARD_SLOT_GATES[i]))]
	return ""


## Replaces today's offers with jobs the lab's band allows, rotating through
## them by day, skipping any already accepted.
func refresh_job_board(day: int) -> void:
	job_board.clear()
	if day != _board_day:
		_board_day = day
		_board_taken.clear()
	var band: int = credibility_band_index()
	_board_band = band
	if ZoneSign.is_up(self):
		jobs_changed.emit()
		return
	var eligible: Array[Dictionary] = []
	for template: Dictionary in _job_templates():
		var min_band: String = str(template.get("min_band", ""))
		if _band_index_named(min_band) > band or not lab_gate_open("job_board") or not lab_gate_open(job_gate_id(min_band)):
			continue
		var taken: bool = str(template.get("id", "")) in _board_taken
		for job: Dictionary in active_jobs:
			taken = taken or job.get("id", "") == template.get("id", "")
		if not taken:
			eligible.append(template)
	var count: int = mini(job_board_size(), eligible.size())
	if count > 0:
		var start: int = posmod(day * count, eligible.size())
		for i: int in count:
			job_board.append(eligible[(start + i) % eligible.size()].duplicate(true))
		var withdrawn: String = CertaintyCase.swap_offer(self, eligible, day)
		if withdrawn != "":
			post_phone(withdrawn)
		# A lab with a RETURNED TO SPEC stamp has its next recovery job in the last place that
		# Certainty Plus has not just filled.
		var recovery: Dictionary = RecoveryChain.next_job(self)
		var place: int = job_board.rfind_custom(func(job: Dictionary) -> bool: return not job.has("sticker"))
		if not recovery.is_empty() and place >= 0:
			job_board[place] = recovery
		post_phone("JOB BOARD: %s new calibration jobs from the domes and rover crews. Accept one on the phone." % SP811.integer(count))
	jobs_changed.emit()


## "Rover crew Scree: a tire pressure gauge (pressure), 150 CR, 2 days"
func job_offer_text(job: Dictionary) -> String:
	return "%s: %s (%s), %s CR, %s days" % [job.get("customer", "?"), job.get("item", "?"),
		job.get("discipline", "?"), SP811.integer(int(job.get("pay", 0))), SP811.integer(int(job.get("due_in_days", 0)))]


## "JOB-0003 Lin: a soil probe, due day 7, 100 CR"
func active_job_text(job: Dictionary) -> String:
	var late: bool = GameClock.get_day_index() > int(job["due_day"])
	return "%s %s: %s, %s day %s, %s CR" % [job["job_id"], job.get("customer", "?"), job.get("item", "?"),
		"LATE since" if late else "due", SP811.integer(int(job["due_day"]) + (1 if late else 0)),
		SP811.integer(int(job.get("pay", 0)))]


## One line when the board shows no offers.
func job_board_note() -> String:
	if ZoneSign.is_up(self):
		return ZoneSign.line("board")
	var open_band: String = jobs_open_band()
	if open_band == "":
		return ""
	if credibility_band_index() < _band_index_named(open_band):
		return "JOB BOARD opens at %s." % open_band.to_upper()
	if not lab_gate_open("job_board"):
		return "JOB BOARD %s." % lab_gate_problem("job_board").trim_suffix(".").to_lower()
	return "JOB BOARD: no new jobs today."


# --- Upgradeable lab (Ryan, 2026-11-22) --------------------------------------

func _lab_number(key: String, fallback: float) -> float:
	return DataManager.get_number(ECONOMY_TABLE, "lab/" + key, fallback)


func _lab_list(key: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var raw: Variant = DataManager.get_value(ECONOMY_TABLE, "lab/" + key, [])
	if typeof(raw) == TYPE_ARRAY:
		for entry: Variant in raw:
			if typeof(entry) == TYPE_DICTIONARY:
				list.append(entry)
	return list


## Lab sizes, smallest first.
func lab_sizes() -> Array[Dictionary]:
	return _lab_list("sizes")


## The record of size `index` (the lab's own size by default).
func lab_size_record(index: int = -1) -> Dictionary:
	var sizes: Array[Dictionary] = lab_sizes()
	if sizes.is_empty():
		return {}
	return sizes[clampi(lab_size if index < 0 else index, 0, sizes.size() - 1)]


func lab_size_name(index: int = -1) -> String:
	return str(lab_size_record(index).get("name", "Lab"))


## The next size up, or {} at the largest.
func lab_next_size() -> Dictionary:
	var sizes: Array[Dictionary] = lab_sizes()
	return sizes[lab_size + 1] if lab_size + 1 < sizes.size() else {}


## Spaces the lab has at its size.
func lab_spaces() -> int:
	return maxi(int(lab_size_record().get("areas", 0)), 0)


## Spaces given to disciplines, plus one being cleared.
func lab_used_spaces() -> int:
	var used: int = 0
	for discipline: Variant in lab_areas:
		used += int(lab_areas[discipline])
	if lab_build.get("kind", "") == "refit":
		used += 1
	return used


func lab_free_spaces() -> int:
	return maxi(lab_spaces() - lab_used_spaces(), 0)


## Spaces given to `discipline`: its area, and how many of its jobs fit at once.
func lab_space(discipline: String) -> int:
	return int(lab_areas.get(discipline, 0))


## The biggest area size ("small", "medium", "large") `spaces` reach, or "".
func lab_area_size(spaces: int) -> String:
	var best: String = ""
	var best_need: int = 0
	for entry: Dictionary in _lab_list("area_sizes"):
		var need: int = int(entry.get("spaces", 0))
		if spaces >= need and need >= best_need:
			best = str(entry.get("id", ""))
			best_need = need
	return best


## Spaces an area of size `size_id` needs (1 if it isn't listed).
func lab_area_spaces_needed(size_id: String) -> int:
	for entry: Dictionary in _lab_list("area_sizes"):
		if str(entry.get("id", "")) == size_id:
			return maxi(int(entry.get("spaces", 1)), 1)
	return 1


## The most spaces one area may have at the lab's size: the lab's largest
## area size reaches up to just below the next area size. Growing the lab is
## what opens the bigger areas, so clearing other areas can't skip a size.
func lab_max_area_spaces(index: int = -1) -> int:
	var record: Dictionary = lab_size_record(index)
	var largest: String = str(record.get("largest_area", ""))
	var limit: int = maxi(int(record.get("areas", 0)), 0)
	if largest == "":
		return limit
	var need: int = lab_area_spaces_needed(largest)
	for entry: Dictionary in _lab_list("area_sizes"):
		var spaces: int = int(entry.get("spaces", 0))
		if spaces > need:
			limit = mini(limit, spaces - 1)
	return maxi(limit, 1)


## ", in the large lab" when the lab is too small for an area of `need`
## spaces, naming the smallest lab size that holds one; else "".
func _lab_size_for_area_text(need: int) -> String:
	if lab_max_area_spaces() >= need:
		return ""
	for i: int in lab_sizes().size():
		if lab_max_area_spaces(i) >= need:
			return ", in the %s" % lab_size_name(i).to_lower()
	return ""


## The most spaces any one job of `discipline` in progress needs its area to keep.
func _lab_spaces_in_use(discipline: String) -> int:
	var keep: int = 0
	for job: Dictionary in active_jobs:
		if str(job.get("discipline", "")) != discipline or str(job.get(QUEST_JOB, "")) != "":
			continue
		var size_id: String = str(job.get("area", ""))
		keep = maxi(keep, lab_area_spaces_needed(size_id) if size_id != "" else 1)
	return keep


## Accepted board jobs of `discipline` (at the bench or waiting): the jobs that
## hold a space of its area. A quest's job holds none. It is handed out without
## asking the lab for room and complete_job asks for none, so it must not fill
## an area or keep one from being cleared while it cannot be done yet.
func jobs_in_progress(discipline: String) -> int:
	var count: int = 0
	for job: Dictionary in active_jobs:
		if str(job.get("discipline", "")) == discipline and str(job.get(QUEST_JOB, "")) == "":
			count += 1
	return count


## Why the lab has no room for `job` now, or "".
func job_area_problem(job: Dictionary) -> String:
	var discipline: String = str(job.get("discipline", ""))
	var spaces: int = lab_space(discipline)
	var size_id: String = str(job.get("area", ""))
	var need: int = lab_area_spaces_needed(size_id) if size_id != "" else 1
	if spaces <= 0 and need <= 1:
		return "Needs a %s area in the lab: plan one at the dome plan board." % discipline
	if spaces < need:
		return "Needs a %s %s area (%s spaces%s); yours has %s." % [size_id.to_upper(), discipline,
			SP811.integer(need), _lab_size_for_area_text(need), SP811.integer(spaces)]
	var busy: int = jobs_in_progress(discipline)
	if busy >= spaces:
		return "Your %s area is full: %s job%s in progress." % [discipline, SP811.integer(busy), "" if busy == 1 else "s"]
	return ""


## "600 CR + 4 crystal ore"
func lab_cost_text(cost_credits: int, cost_ore: int) -> String:
	var text: String = "%s CR" % SP811.integer(cost_credits)
	if cost_ore > 0:
		text += " + %s crystal ore" % SP811.integer(cost_ore)
	return text


func _lab_afford_problem(cost_credits: int, cost_ore: int) -> String:
	if credits < cost_credits or crystal_ore < cost_ore:
		return "Costs %s; you have %s CR and %s crystal ore." % [lab_cost_text(cost_credits, cost_ore),
			SP811.integer(credits), SP811.integer(crystal_ore)]
	return ""


func _lab_pay(cost_credits: int, cost_ore: int) -> void:
	add_credits(-cost_credits)
	crystal_ore -= cost_ore
	ore_changed.emit(crystal_ore)


## The build under way, e.g. "The medium lab is being built: ready the
## morning of day 9.", or "".
func lab_build_text() -> String:
	if lab_build.is_empty():
		return ""
	var ready_day: String = SP811.integer(int(lab_build.get("done_day", 0)))
	if lab_build.get("kind", "") == "grow":
		return "The %s is being built: ready the morning of day %s." % [
			lab_size_name(int(lab_build.get("size", 0))).to_lower(), ready_day]
	return "A %s space is being cleared: free the morning of day %s." % [lab_build.get("discipline", "?"), ready_day]


## Why the lab can't grow to the next size now, or "".
func lab_grow_problem() -> String:
	if not lab_build.is_empty():
		return lab_build_text()
	var next: Dictionary = lab_next_size()
	if next.is_empty():
		return "The lab is already at its largest."
	var gate: String = lab_gate_problem(lab_size_gate_id(next), "The %s" % str(next.get("name", "next size")).to_lower())
	if gate != "":
		return gate
	return _lab_afford_problem(int(next.get("credits", 0)), int(next.get("ore", 0)))


## The lab-level gate of a lab size: "medium_lab" for the size "medium".
func lab_size_gate_id(size: Dictionary) -> String:
	return "%s_lab" % size.get("id", "")


## Pays for the next size and starts building it. The new spaces are ready
## the morning build_days later; the lab's areas keep working meanwhile.
## Returns "" or why it can't start.
func start_lab_grow() -> String:
	var problem: String = lab_grow_problem()
	if problem != "":
		return problem
	var next: Dictionary = lab_next_size()
	_lab_pay(int(next.get("credits", 0)), int(next.get("ore", 0)))
	var days: int = maxi(int(next.get("build_days", 1)), 1)
	lab_build = { "kind": "grow", "size": lab_size + 1, "done_day": GameClock.get_day_index() + days }
	post_phone("LAB: %s Your areas keep working meanwhile." % lab_build_text())
	lab_changed.emit()
	return ""


## Why a free space can't be fitted out for `discipline` now, or "".
func lab_fit_problem(discipline: String) -> String:
	if not job_disciplines().has(discipline):
		return "No jobs come in for %s." % discipline
	if lab_free_spaces() <= 0:
		return "No free space: grow the lab or clear a space first."
	var limit: int = lab_max_area_spaces()
	if lab_space(discipline) >= limit:
		return "The %s holds areas of up to %s space%s: grow the lab for a bigger %s area." % [
			lab_size_name().to_lower(), SP811.integer(limit), "" if limit == 1 else "s", discipline]
	return ""


## Gives a free space to `discipline` (free of charge). Returns "" or why not.
func fit_lab_area(discipline: String, player_id: String = "") -> String:
	var problem: String = lab_fit_problem(discipline)
	if problem != "":
		return problem
	_sync_lab_layout()
	lab_areas[discipline] = lab_space(discipline) + 1
	_sync_lab_layout()
	var spaces: int = lab_space(discipline)
	var plural: String = "" if spaces == 1 else "s"
	post_phone("LAB: the %s area has %s space%s (%s): up to %s job%s at once." % [discipline,
		SP811.integer(spaces), plural, lab_area_size(spaces).to_upper(), SP811.integer(spaces), plural])
	if spaces > int(lab_areas_paid.get(discipline, 0)):
		# Only a space this area never had: clearing and fitting again gives none.
		lab_areas_paid[discipline] = spaces
		_award_lab_xp("lab_area", player_id)
		_award_xp("place_structure", player_id)
	lab_changed.emit()
	return ""


## The refit's credits and ore from the lab numbers, before any one-use token.
func _lab_refit_base_cost() -> Vector2i:
	return Vector2i(maxi(int(_lab_number("refit_credits", 0.0)), 0), maxi(int(_lab_number("refit_ore", 0.0)), 0))


## True when the farm holds a free refit and the refit would cost something.
func _lab_refit_is_free() -> bool:
	return one_use_count(ONE_USE_REFIT) > 0 and _lab_refit_base_cost() != Vector2i.ZERO


## Nothing while the farm holds a free refit (one_use_held) to use up.
func _lab_refit_cost() -> Vector2i:
	return Vector2i.ZERO if _lab_refit_is_free() else _lab_refit_base_cost()


func _lab_refit_days() -> int:
	return maxi(int(_lab_number("refit_days", 1.0)), 1)


## "200 CR + 1 crystal ore, 1 day"
func lab_refit_text() -> String:
	var cost: Vector2i = _lab_refit_cost()
	var days: int = _lab_refit_days()
	return "%s, %s day%s%s" % [lab_cost_text(cost.x, cost.y), SP811.integer(days), "" if days == 1 else "s",
		" (one-use free refit)" if _lab_refit_is_free() else ""]


## Why a space of `discipline` can't be cleared now, or "".
func lab_clear_problem(discipline: String) -> String:
	if not lab_build.is_empty():
		return lab_build_text()
	var spaces: int = lab_space(discipline)
	if spaces <= 0:
		return "The lab has no %s area." % discipline
	if jobs_in_progress(discipline) >= spaces:
		return "Every %s space has a job in progress: finish one first." % discipline
	if _lab_spaces_in_use(discipline) >= spaces:
		return "A %s job in progress needs this area at its size: finish it first." % discipline
	var cost: Vector2i = _lab_refit_cost()
	return _lab_afford_problem(cost.x, cost.y)


## Takes one space from `discipline` to fit out for another later. It costs
## refit credits and ore and is down for refit_days. Returns "" or why not.
func clear_lab_area(discipline: String) -> String:
	var problem: String = lab_clear_problem(discipline)
	if problem != "":
		return problem
	var cost: Vector2i = _lab_refit_cost()
	var free: bool = _lab_refit_is_free()
	_lab_pay(cost.x, cost.y)
	if free and _spend_one_use(ONE_USE_REFIT):
		post_phone(QuestEngine.one_use_used_line(ONE_USE_REFIT))
	_sync_lab_layout()
	var at: int = lab_layout.rfind(discipline)
	if at >= 0:
		lab_layout[at] = LAB_REFIT_SLOT
	if lab_space(discipline) <= 1:
		lab_areas.erase(discipline)
	else:
		lab_areas[discipline] = lab_space(discipline) - 1
	lab_build = { "kind": "refit", "discipline": discipline, "done_day": GameClock.get_day_index() + _lab_refit_days() }
	post_phone("LAB: %s" % lab_build_text())
	lab_changed.emit()
	return ""


## Each morning: a build that is due finishes.
func _finish_lab_build(day: int) -> void:
	if lab_build.is_empty() or day < int(lab_build.get("done_day", 0)):
		return
	var build: Dictionary = lab_build
	lab_build = {}
	if build.get("kind", "") == "grow":
		lab_size = clampi(int(build.get("size", 0)), 0, maxi(lab_sizes().size() - 1, 0))
		var free_spaces: int = lab_free_spaces()
		post_phone("LAB: the %s is ready. %s free space%s to fit out at the dome plan board." % [
			lab_size_name().to_lower(), SP811.integer(free_spaces), "" if free_spaces == 1 else "s"])
		_award_lab_xp("lab_grown", "", 1.0, false)
	else:
		post_phone("LAB: the %s space is cleared. Fit it out at the dome plan board." % build.get("discipline", "?"))
	_sync_lab_layout()
	lab_changed.emit()


## The lab starts small, with a space for each discipline the founding
## standards cover (Agent's proposal, flagged for Ryan: nothing is taken away).
func reset_lab() -> void:
	lab_size = 0
	lab_build = {}
	lab_areas = {}
	lab_layout = []
	var disciplines: Dictionary = job_disciplines()
	for discipline: Variant in disciplines:
		var listed: Variant = disciplines[discipline]
		if typeof(listed) != TYPE_ARRAY:
			continue
		for id: Variant in listed:
			if owned_standards.has(str(id)):
				lab_areas[str(discipline)] = 1
				break
	lab_areas_paid = lab_areas.duplicate()
	_sync_lab_layout()
	lab_changed.emit()


## The lab's spaces in wall order (see lab_layout), kept in step with
## lab_areas: each space keeps its place, a cleared space frees where it
## stood, and a new space goes beside its area if it can.
func lab_layout_slots() -> Array[String]:
	# Looking changes nothing: in co-op only the host changes the farm.
	var kept: Array[String] = lab_layout
	lab_layout = lab_layout.duplicate()
	_sync_lab_layout()
	var slots: Array[String] = lab_layout
	lab_layout = kept
	return slots


func _sync_lab_layout() -> void:
	var spaces: int = lab_spaces()
	if lab_layout.size() > spaces:
		lab_layout.resize(spaces)
	while lab_layout.size() < spaces:
		lab_layout.append("")
	var refitting: bool = lab_build.get("kind", "") == "refit"
	var have_refit: bool = false
	var counts: Dictionary = {}
	for i: int in lab_layout.size():
		var slot: String = lab_layout[i]
		if slot == LAB_REFIT_SLOT:
			if refitting and not have_refit:
				have_refit = true
			else:
				lab_layout[i] = ""
		elif slot != "":
			var have: int = int(counts.get(slot, 0))
			if have >= lab_space(slot):
				lab_layout[i] = ""
			else:
				counts[slot] = have + 1
	if refitting and not have_refit:
		var spot: int = lab_layout.find("")
		if spot >= 0:
			lab_layout[spot] = LAB_REFIT_SLOT
	for discipline: Variant in job_disciplines():
		var area_id: String = str(discipline)
		for i: int in maxi(lab_space(area_id) - int(counts.get(area_id, 0)), 0):
			var spot: int = _lab_free_slot_beside(area_id)
			if spot < 0:
				break
			lab_layout[spot] = area_id


## A free slot next to `discipline`'s area, else the first free slot, or −1.
func _lab_free_slot_beside(discipline: String) -> int:
	for i: int in lab_layout.size():
		if lab_layout[i] != "":
			continue
		if (i > 0 and lab_layout[i - 1] == discipline) or (i + 1 < lab_layout.size() and lab_layout[i + 1] == discipline):
			return i
	return lab_layout.find("")


# --- Crops and Lin (income milestone) ----------------------------------------

## Crop ids in data order.
func crop_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: StringName in DataManager.get_ids(CROPS_TABLE):
		ids.append(str(id))
	return ids


func crop(crop_id: String) -> Dictionary:
	return DataManager.get_record(CROPS_TABLE, StringName(crop_id))


func current_seed() -> String:
	var ids: Array[String] = crop_ids()
	if ids.is_empty():
		return ""
	return seed_crop_id if ids.has(seed_crop_id) else ids[0]


## Switches the next planting to the following crop; returns its id.
func cycle_seed() -> String:
	var ids: Array[String] = crop_ids()
	if ids.is_empty():
		return ""
	seed_crop_id = ids[(ids.find(current_seed()) + 1) % ids.size()]
	return seed_crop_id


func seed_cost(crop_id: String) -> int:
	# Ansel's trunk (slice 538b) has paid for the next plantings of one crop.
	if ElevatorLasts.paid_for(elevator_state, crop_id):
		return 0
	var pct: float = DataManager.get_number(ECONOMY_TABLE, "crops/seed_cost_pct", 0.0)
	return roundi(float(crop(crop_id).get("base_sell_credits", 0)) * pct / 100.0)


func crop_name(crop_id: String) -> String:
	return str(crop(crop_id).get("name", crop_id))


## The soil plot, in cells. FarmGrid draws it.
const PLOT: Rect2i = Rect2i(-6, -6, 12, 12)


## How many cells of the plot are still to till.
func untilled_cells() -> int:
	var tilled: int = 0
	for cell: Variant in tilled_cells:
		if cell is Vector3i and cell.y == 0 and PLOT.has_point(Vector2i(cell.x, cell.z)):
			tilled += 1
	return PLOT.get_area() - tilled


## Records a cell as tilled, so it stays tilled across scene swaps. Returns
## false if it already was, or is off the plot.
func till(cell: Vector3i, player_id: String = "") -> bool:
	if tilled_cells.has(cell) or cell.y != 0 or not PLOT.has_point(Vector2i(cell.x, cell.z)):
		return false
	tilled_cells[cell] = true
	_award_xp("till", player_id)
	soil_tilled.emit(cell)
	return true


## Whether an ore pocket not yet dug lies at this cell.
func is_live_pocket(at: Vector2i) -> bool:
	return not found_pockets.has(at) and (at in OrePocket.cells(world_seed) or at in new_pockets)


## Digs a cell of Terrain (y = 0) one step deeper. Returns "" or why not. It costs
## nothing [ASSUMPTION]. A block or an ore pocket there comes up once. The digger
## gets Earthworks XP for a step deeper than the cell has been, and for a block.
func dig(cell: Vector3i, player_id: String = "") -> String:
	var at := Vector2i(cell.x, cell.z)
	var problem: String = dig_problem(at) if cell.y == 0 else "This ground can't be dug."
	if problem == "":
		dug[at] = dug.get(at, 0) + 1
		if dug[at] > dug_paid.get(at, 0):
			dug_paid[at] = dug[at]
			_award_xp("dig", player_id)
		_set_seep(PitWater.seep(pit_seep, dug, 0.0), true)
		# The digging may have changed where the water ends, so look at it next step.
		_seep_full = false
		terrain_changed.emit()
		_find_block_at(at, player_id)
		if not found_pockets.has(at) and (at in OrePocket.cells(world_seed) or at in new_pockets):
			found_pockets[at] = true
			pocket_pending[at] = GameClock.get_day_index() + OrePocket.REGROW_DAYS
			crystal_ore += OrePocket.ORE
			pockets_changed.emit()
			ore_changed.emit(crystal_ore)
			_prospect_xp(player_id, "dig_pocket", "%d,%d" % [at.x, at.y])
		_wear_own_rover(player_id, MechRules.DIG_WEAR)
	return problem


## Records the buried reference block at `at` as found by `player_id` when one lies
## there and is not yet in `found_blocks`. Shared by digging and the Mine's cases.
func _find_block_at(at: Vector2i, player_id: String = "") -> bool:
	if found_blocks.has(at) or ReferenceBlock.at(world_seed, at).is_empty():
		return false
	found_blocks[at] = true
	_award_xp("find_block", player_id)
	blocks_changed.emit()
	return true


## Records the low-expansion block that a moon's find holds, beside the find's own pay.
## Nothing once the 81-piece set is full, as in the other zones' caches.
func _find_moon_block(moon: String, player_id: String) -> void:
	var cell: Variant = LowExpansionBlocks.next_cell(world_seed, moon, found_blocks)
	if cell is Vector2i:
		_find_block_at(cell, player_id)


const STONE_IN_THE_WAY: String = "Stone is built here. Take it up first."


## Why a cell can't be dug one step deeper now, or "". The one rule: dig() answers
## with it and the dig outline lights the cell by it, so the outline is teal exactly
## when the dig would work.
## `cached` (the outline, every frame) reuses the beside-the-pad answer, which
## copies the dug cells, until the ground, the stone or the pockets change.
func dig_problem(at: Vector2i, cached: bool = false) -> String:
	if SurveyNails.SITE.has_point(at):
		return SurveyNails.KEEP
	if ColonyRuin.on_footprint(at):  # slice 324: the entrance and pad are laid on undug ground
		return ColonyRuin.DIG_REFUSAL
	if MaybeShed.on_footprint(at):
		return MaybeShed.DIG_REFUSAL
	if ClaimPatch.on_footprint(at):  # slice 381
		return ClaimPatch.DIG_REFUSAL
	if GroundfallCamp.on_footprint(at):  # slice 416
		return GroundfallCamp.DIG_REFUSAL
	if BShiftHatch.on_footprint(at):  # slice 420
		return BShiftHatch.DIG_REFUSAL
	if QuietHouseDoor.on_footprint(at):  # slice 422
		return QuietHouseDoor.DIG_REFUSAL
	if BurrowEndDoor.on_footprint(at):  # slice 510
		return BurrowEndDoor.DIG_REFUSAL
	if UmbraCamp.on_footprint(at):  # slice 561
		return UmbraCamp.DIG_REFUSAL
	if CupboardCrack.on_footprint(at):
		return AiringCupboard.line("dig")
	if SnowBank.on_footprint(at):
		return WhiteWalk.line("dig")
	if QuillShip.on_footprint(at):  # slice 408
		return QuillShip.dig_refusal(at)
	if WellRig.on_pad(well_state, at):  # slice 384
		return WellRig.PAD_REFUSAL
	if RiverPumpSite.on_footprint(at):  # slice 389
		return RiverPumpSite.DIG_REFUSAL
	if stone_pieces.has(at):
		return STONE_IN_THE_WAY
	if Structures.covers_cell(at, structures):
		return Structures.TAKEN_DOWN
	var pocket: bool = not found_pockets.has(at) and (at in OrePocket.cells(world_seed) or at in new_pockets)
	var problem: String = Terrain.dig_problem(at, dug, world_seed, stone_pieces, pocket)
	if problem != "":
		return problem
	if not cached:
		return StonePieces.dig_beside_pad_problem(at, dug)
	if not _pad_problems.has(at):
		_pad_problems[at] = StonePieces.dig_beside_pad_problem(at, dug)
	return _pad_problems[at]


var _pad_problems: Dictionary[Vector2i, String] = {}


func _forget_pad_problems() -> void:
	_pad_problems.clear()


## Builds a piece of `kind` (StonePieces) on a cell of Terrain (y = 0), or with
## TAKE_UP takes up the one there for all its stone back. Returns "" or why not. The host works out where the rovers stand.
## A piece built gives the builder Building XP (place_structure).
func place_stone(cell: Vector3i, kind: int, player_id: String = "") -> String:
	var at := Vector2i(cell.x, cell.z)
	if cell.y != 0:
		return "Nothing can be built here."
	if kind == StonePieces.TAKE_UP:
		if not stone_pieces.has(at):
			return "Nothing is built here."
		stone = mini(stone + StonePieces.cost(stone_pieces[at]), StonePieces.MAX_STONE)
		stone_pieces.erase(at)
		_level_pads(true)
		stone_changed.emit()
		return ""
	SaveGame.saving.emit()  # rovers say where they are
	var rovers: Array[Transform3D] = []
	for id: String in rover_transforms:
		if id != TUNNEL_ROVER and not rover_is_away(id):  # a field rover's place is not here
			rovers.append(rover_transforms[id])
	var walkers: Array[Vector2] = []
	if not rover_lent:
		for pose: Array in CoopWalkers.out.values():
			walkers.append(Vector2(pose[0], pose[2]))
	walkers.append_array(_npc_farm_places())
	if ColonyRuin.on_footprint(at):
		return ColonyRuin.DIG_REFUSAL
	if MaybeShed.on_footprint(at):
		return MaybeShed.DIG_REFUSAL
	if ClaimPatch.on_footprint(at):  # slice 381
		return ClaimPatch.DIG_REFUSAL
	if GroundfallCamp.on_footprint(at):  # slice 416
		return GroundfallCamp.DIG_REFUSAL
	if BShiftHatch.on_footprint(at):  # slice 420
		return BShiftHatch.DIG_REFUSAL
	if QuietHouseDoor.on_footprint(at):  # slice 422
		return QuietHouseDoor.DIG_REFUSAL
	if BurrowEndDoor.on_footprint(at):  # slice 510
		return BurrowEndDoor.DIG_REFUSAL
	if UmbraCamp.on_footprint(at):  # slice 561
		return UmbraCamp.DIG_REFUSAL
	if CupboardCrack.on_footprint(at):
		return AiringCupboard.line("dig")
	if SnowBank.on_footprint(at):
		return WhiteWalk.line("dig")
	if QuillShip.on_footprint(at):  # slice 408
		return QuillShip.dig_refusal(at)
	if WellRig.on_pad(well_state, at):  # slice 384
		return WellRig.PAD_REFUSAL
	if RiverPumpSite.on_footprint(at):  # slice 389
		return RiverPumpSite.DIG_REFUSAL
	if Structures.covers_cell(at, structures):
		return Structures.TAKEN_DOWN
	var problem: String = StonePieces.problem(at, kind, stone_pieces, rovers, dug, world_seed, walkers)
	if problem != "":
		return problem
	if stone < StonePieces.cost(kind):
		return "Needs %d stone; carrying %d." % [StonePieces.cost(kind), stone]
	stone -= StonePieces.cost(kind)
	stone_pieces[at] = kind
	_level_pads(kind == StonePieces.PAD)
	_pay_building("stone:%d,%d" % [at.x, at.y], player_id)
	stone_changed.emit()
	return ""


## Why a structure of `kind` cannot go at `cell` (y = 0), or "". Does not spend
## and does not ask the rovers to report (the preview runs every frame).
func preview_structure(cell: Vector3i, kind: String, rot: int, player_id: String = "", skip: Vector2i = Structures.NO_ORIGIN) -> String:
	if cell.y != 0:
		return "Nothing can be built here."
	return _structure_problem(Vector2i(cell.x, cell.z), kind, rot, player_id, skip)


## Builds `kind` at a cell of Terrain (y = 0). Returns "" or why not. Building XP
## is paid once per kind and cell, from that kind's family source.
func place_structure(cell: Vector3i, kind: String, rot: int, player_id: String = "") -> String:
	if cell.y != 0:
		return "Nothing can be built here."
	var origin := Vector2i(cell.x, cell.z)
	SaveGame.saving.emit()
	if structures.size() >= Structures.MAX_STRUCTURES:
		return "The farm can hold no more."
	var why: String = _structure_problem(origin, kind, rot, player_id)
	if why != "":
		return why
	var cost: Dictionary = Structures.cost_of(kind)
	var poor: String = Structures.afford_problem(cost, stone, credits)
	if poor != "":
		return poor
	var record := {
		"kind": kind,
		"rot": rot,
		"day_built": GameClock.get_day_index(),
		"wear": 0,
		"upgraded": false,
		"repaired_day": -1,
	}
	structures[origin] = record
	_spend_structure(cost)
	if not Showpieces.has_kind(kind):  # money bought it: it is no practice in building
		_pay_building("struct:%s:%d,%d" % [kind, origin.x, origin.y], player_id, Structures.source_of(kind))
	structures_changed.emit()
	return ""


## Takes down the structure covering `cell` and refunds half its cost.
@warning_ignore("unused_parameter")
func remove_structure(cell: Vector3i, player_id: String = "") -> String:
	if cell.y != 0:
		return "Nothing is built here."
	var origin: Vector2i = Structures.find_origin(Vector2i(cell.x, cell.z), structures)
	if origin == Structures.NO_ORIGIN:
		return "Nothing is built here."
	var kind: String = str(structures[origin].get("kind", ""))
	structures.erase(origin)
	_refund_structure(Structures.refund_of(kind))
	structures_changed.emit()
	return ""


## Moves the structure covering `from_cell` onto `to_cell`. Refused as a whole:
## a bad spot puts it back, spends nothing and pays no XP. A move that lands is free and pays no XP.
func move_structure(from_cell: Vector3i, to_cell: Vector3i, rot: int, player_id: String = "") -> String:
	if from_cell.y != 0 or to_cell.y != 0:
		return "Nothing can be built here."
	var origin: Vector2i = Structures.find_origin(Vector2i(from_cell.x, from_cell.z), structures)
	if origin == Structures.NO_ORIGIN:
		return "Nothing is built here."
	var dest := Vector2i(to_cell.x, to_cell.z)
	var kept: Dictionary = (structures[origin] as Dictionary).duplicate()
	if dest == origin and rot == int(kept.get("rot", 0)):
		return "It is already there."
	var kind: String = str(kept.get("kind", ""))
	structures.erase(origin)
	SaveGame.saving.emit()
	var why: String = _structure_problem(dest, kind, rot, player_id)
	if why != "":
		structures[origin] = kept
		return why
	kept["rot"] = rot
	structures[dest] = kept
	structures_changed.emit()
	return ""


# --- Kestrel's Long List (Showpieces) ------------------------------------------

## Buys showpiece `id` for the farm from the shared wallet, for whoever asks. It goes to the shed;
## place_structure puts it up. "" or why not.
func buy_showpiece(id: String, player_id: String = "") -> String:
	var problem: String = Showpieces.buy_problem(id, showpieces, credits)
	if problem != "":
		return problem
	add_credits(-Showpieces.price(id))
	showpieces[id] = { "by": _player(player_id), "day": GameClock.get_day_index() }
	structures_changed.emit()
	post_phone(Showpieces.line("bought") % [Showpieces.title(id), SP811.integer(Showpieces.price(id))])
	return ""


## Host: paints the farm's name on its sign, once the farm has one. The name is the host's
## (FarmShelf), so it is sent with the sign.
func paint_farm_sign(farm_name: String) -> void:
	var text: String = Loadout.clean_name(farm_name)
	if FarmCommands.guest or not showpieces.has(Showpieces.SIGN) or str(showpieces[Showpieces.SIGN].get("text", "")) == text:
		return
	showpieces[Showpieces.SIGN]["text"] = text
	structures_changed.emit()


# --- Gifts to the station (StationGifts) ----------------------------------------

## Gives `id` to the station, paid from the shared wallet by whoever asks. It is a scaffold until
## the next morning, and it is never given back. "" or why not.
func give_to_station(id: String, player_id: String = "") -> String:
	var problem: String = StationGifts.give_problem(id, station_gifts, credits)
	if problem != "":
		return problem
	add_credits(-StationGifts.price(id))
	var others: Array = station_gifts.values()
	station_gifts[id] = { "by": _player(player_id), "day": GameClock.get_day_index(), "farm": "" if others.is_empty() else str(others[0]["farm"]) }
	station_gifts_changed.emit()
	return ""


## Host: puts the farm's name on the plates, all alike. The name is the host's (FarmShelf).
func name_station_gifts(farm_name: String) -> void:
	var text: String = Loadout.clean_name(farm_name)
	if FarmCommands.guest or station_gifts.values().all(func(kept: Dictionary) -> bool: return kept["farm"] == text):
		return
	for id: String in station_gifts:
		station_gifts[id]["farm"] = text
	station_gifts_changed.emit()


# --- Your own moon (OwnMoon) ---------------------------------------------------

## Puts one coin (OwnMoon.step(), or what is left to go) from the wallet into the jar, for whoever asks.
## "" or why not.
func put_in_moon_jar(player_id: String = "") -> String:
	var problem: String = _moon_page_problem()
	if problem == "":
		problem = OwnMoon.in_problem(own_moon, credits)
	if problem != "":
		return problem
	var coin: int = OwnMoon.next_in(own_moon)
	own_moon = { "jar": OwnMoon.jar_of(own_moon) + coin }
	add_credits(-coin)
	own_moon_changed.emit()
	if OwnMoon.next_in(own_moon) == 0:
		# Not again while it is still on the phone: a coin out and in fills the jar again.
		if not phone_log.has(TransferCase.signed_off(self, PlayerText.clean(OwnMoon.line("full")))):
			post_phone(OwnMoon.line("full"))
	return ""


## Takes one coin back out of the jar, into the wallet. "" or why not.
func take_from_moon_jar(player_id: String = "") -> String:
	var problem: String = _moon_page_problem()
	if problem == "":
		problem = OwnMoon.out_problem(own_moon)
	if problem != "":
		return problem
	var coin: int = OwnMoon.next_out(own_moon)
	var left: int = OwnMoon.jar_of(own_moon) - coin
	own_moon = { "jar": left } if left > 0 else {}
	add_credits(coin)
	own_moon_changed.emit()
	return ""


## The host signs for `rock` and names it, with a full jar. For good. "" or why not.
func sign_moon(rock: String, moon_name: String, player_id: String = "") -> String:
	var named: String = Loadout.clean_name(moon_name)
	var problem: String = _moon_page_problem()
	if problem == "":
		problem = OwnMoon.sign_problem(own_moon, rock, named, _player(player_id) == HOST_PLAYER_ID)
	if problem != "":
		return problem
	var today: int = GameClock.get_day_index()
	own_moon = { "jar": 0, "rock": rock, "name": named, "by": _player(player_id), "signed_day": today, "arrives_day": today + OwnMoon.days_to_come() }
	own_moon_changed.emit()
	post_phone(OwnMoon.line("sold") % [named, SP811.integer(int(own_moon["arrives_day"]))])
	return ""


## Flies the party at the terminal to the farm's own moon: its own booking, with the day trip's party rules
## (book_shuttle). No window, no level, no fare and no XP; the trip ends at the 02:00 recall. "" or why not.
func book_own_moon(party_ids: Array, player_id: String = "") -> String:
	var id: String = _player(player_id)
	var problem: String = _booking_problem(id, party_ids)
	if problem != "":
		return problem
	var party: Array[String] = shuttle_party(id)
	problem = OwnMoon.trip_problem(own_moon, lab_level(), shuttle_licensed, party.size(), GameClock.elapsed_days)
	if problem == "" and not ZoneData.is_playable(StringName(Shuttle.OWN)):
		problem = Shuttle.text("no_hub_text") % _place_word(Shuttle.OWN)
	if problem != "":
		return problem
	var ends_at: float = OwnMoon.trip_end(GameClock.elapsed_days)
	_fly_party(party, Shuttle.OWN, ends_at, false)
	post_phone(OwnMoon.line("booked") % [own_moon["name"], Shuttle.clock_text(GameClock.elapsed_days),
		SP811.integer(party.size()), Shuttle.clock_text(ends_at)])
	return ""


## Plants the flag, for whoever stands on the farm's own moon and presses first. The plaque keeps the day
## and the names of everybody who has set foot there by then, the one who planted it first. "" or why not.
func plant_moon_flag(player_id: String = "") -> String:
	var id: String = _player(player_id)
	if place_of(id) != Shuttle.OWN or not shuttle_trips.has(id) or not OwnMoon.is_signed(own_moon):
		return OwnMoon.line("flag_not_here")
	var first: Dictionary = OwnMoon.first_landing(own_moon)
	if not first.is_empty():
		return OwnMoon.line("flag_already") % SP811.integer(int(first["day"]))
	var landed: Array[String] = [id]
	for other: String in shuttle_trips.keys() + action_counts.keys():
		# Also who went home before the flag was up: they were in the party.
		if not other in landed and (place_of(other) == Shuttle.OWN or action_count(REACHED_PREFIX + Shuttle.OWN, other) > 0):
			landed.append(other)
	var names: Array = landed.map(func(who: String) -> String: return CoopUI.player_name(who, self))
	var made: Dictionary = own_moon.duplicate()
	made["first_landing"] = { "day": GameClock.get_day_index(), "who": OwnMoon.names_of(names) }
	own_moon = made
	own_moon_changed.emit()
	post_phone(OwnMoon.line("planted") % own_moon["name"])
	return ""


## Kestrel shows nobody the page before the farm can fly.
func _moon_page_problem() -> String:
	return "" if shuttle_licensed else OwnMoon.line("none")


# --- House (slice 331) ---------------------------------------------------------

## The house state with the checker's view House.problem() needs for `player_id`.
func _house_check(player_id: String, ignore: int = -1) -> Dictionary:
	var check: Dictionary = house_state.duplicate()
	check["stock"] = decor_found
	check["level"] = skill_level("decorating", player_id)
	check["ignore"] = ignore
	return check


## How many of `piece_id` the house stock holds (loot, crafting and the shop feed decor_found).
func decor_stock(piece_id: String) -> int:
	return int(decor_found.get(piece_id, 0))


## Host: buys one shop decor piece for credits from the shared wallet into stock. "" or why not.
func buy_decor(piece_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host buys decor."
	var row: Dictionary = House.piece(piece_id)
	if row.is_empty() or str(row.get("source", "")) != "shop":
		return "That is not sold in the house shop."
	var price: int = int(row.get("price", 0))
	if credits < price:
		return "Needs %s CR; the wallet holds %s." % [SP811.integer(price), SP811.integer(credits)]
	add_credits(-price)
	decor_found[piece_id] = decor_stock(piece_id) + 1
	house_changed.emit()
	return ""


## Host: places one stocked decor piece at `cell` (x, y, floor). Takes one from stock. "" or why not.
func place_decor(piece_id: String, cell: Vector3i, rot: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host places decor."
	var row: Dictionary = House.piece(piece_id)
	if not row.is_empty() and str(row.get("kind", "")) in ["trophy", "dish"]:
		return "Mount a fish or display a dish for that piece."
	var grid: Vector2i = Vector2i(cell.x, cell.y)
	var floor_idx: int = cell.z
	var stored_rot: int = House.placement_rot(piece_id, rot)
	var check: Dictionary = _house_check(player_id)
	var why: String = House.problem(piece_id, grid, stored_rot, check, floor_idx)
	if why != "":
		return why
	_take_decor_stock(piece_id)
	var entry: Dictionary = { "piece": piece_id, "cell": grid, "rot": stored_rot, "floor": floor_idx, "by": _player(player_id), "extra": {} }
	(house_state["pieces"] as Array).append(entry)
	if piece_id != Forage.FRIDGE:
		_award_house_xp(entry, player_id, int(check["level"]))
	house_changed.emit()
	return ""


## Host: moves the piece at `from_cell` (x, y, floor) to `to_cell`. Free, no XP. "" or why not.
func move_decor(from_cell: Vector3i, to_cell: Vector3i, rot: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host moves decor."
	var from_grid: Vector2i = Vector2i(from_cell.x, from_cell.y)
	var to_grid: Vector2i = Vector2i(to_cell.x, to_cell.y)
	var index: int = _house_index_at(from_grid, from_cell.z)
	if index < 0:
		return "Nothing is placed there."
	var entry: Dictionary = (house_state["pieces"] as Array)[index]
	var piece_id: String = str(entry["piece"])
	var stored_rot: int = House.moved_rot(piece_id, rot, int(entry.get("rot", 0)))
	var why: String = House.problem(piece_id, to_grid, stored_rot, _house_check(player_id, index), to_cell.z)
	if why != "":
		return why
	entry["cell"] = to_grid
	entry["rot"] = stored_rot
	entry["floor"] = to_cell.z
	house_changed.emit()
	return ""


## Host: takes the piece at `cell` (x, y, floor) back into stock.
## A mounted fish goes back to the player who hung it. A displayed dish was never taken from inventory.
func remove_decor(cell: Vector3i, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host removes decor."
	var index: int = _house_index_at(Vector2i(cell.x, cell.y), cell.z)
	if index < 0:
		return "Nothing is placed there."
	var entry: Dictionary = (house_state["pieces"] as Array)[index]
	var piece_id: String = str(entry["piece"])
	if House.piece(piece_id).get("kind") == "trophy":
		var extra: Dictionary = entry.get("extra", {})
		var uid: int = House.trophy_uid(extra)
		if uid > 0 and uid <= fish_next_id and not _fish_in_bags(uid):
			var who: String = str(entry["by"])
			var species: String = extra.get("species", "")
			var bags: Dictionary = fish_bags.get(who, {})
			var bag: Array = bags.get(species, [])
			if bag.size() >= Fishing.BAG_CAP:
				return "Make room in the fish bag before removing this trophy."
			bag.append([extra.get("length_cm"), extra.get("weight_kg"), extra.get("stars"), uid])
			bags[species] = bag
			fish_bags[who] = bags
	(house_state["pieces"] as Array).remove_at(index)
	decor_found[piece_id] = decor_stock(piece_id) + 1
	house_changed.emit()
	return ""


## Catch ids are shared by every player and species.
func _fish_in_bags(uid: int) -> bool:
	for bags: Dictionary in fish_bags.values():
		for bag: Array in bags.values():
			for fish: Array in bag:
				if int(fish[3]) == uid:
					return true
	return false


## The placed index covering `cell` on `floor_idx` (House.index_at), or -1.
func _house_index_at(cell: Vector2i, floor_idx: int) -> int:
	return House.index_at(house_state.get("pieces", []), Vector3i(cell.x, cell.y, floor_idx))


## Host: mounts a fish the player holds as a trophy at `cell` (x, y, floor). The fish leaves the bag (Fishing.take_fish); its species, length, weight and stars stay on the trophy. "" or why not.
func mount_trophy(fish_id: String, piece_id: String, cell: Vector3i, rot: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host mounts trophies."
	var who: String = _player(player_id)
	if House.piece(piece_id).get("kind") != "trophy":
		return "Choose a fish mount."
	var held: Dictionary = {}
	for row: Dictionary in Fishing.fish_items(self, who):
		if str(row.get("id", "")) == fish_id:
			held = row
	if held.is_empty():
		return "You hold no such fish."
	var grid: Vector2i = Vector2i(cell.x, cell.y)
	var floor_idx: int = cell.z
	var stored_rot: int = House.placement_rot(piece_id, rot)
	var check: Dictionary = _house_check(who)
	var why: String = House.problem(piece_id, grid, stored_rot, check, floor_idx)
	if why != "":
		return why
	var taken: Dictionary = Fishing.take_fish(self, who, fish_id)
	if taken.is_empty():
		return "You hold no such fish."
	_take_decor_stock(piece_id)
	var entry: Dictionary = { "piece": piece_id, "cell": grid, "rot": stored_rot, "floor": floor_idx, "by": who,
		"extra": { "fish_id": fish_id, "species": str(taken["species"]), "length_cm": float(taken["length_cm"]), "weight_kg": float(taken["weight_kg"]), "stars": int(taken["stars"]) } }
	(house_state["pieces"] as Array).append(entry)
	_award_house_xp(entry, who, int(check["level"]))
	house_changed.emit()
	return ""


## Host: displays a dish the player holds (the display_dish hook) on a dish stand at `cell` (x, y, floor). "" or why not.
func display_dish_at(dish_id: String, piece_id: String, cell: Vector3i, rot: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host displays dishes."
	var who: String = _player(player_id)
	if House.piece(piece_id).get("kind") != "dish":
		return "Choose a dish stand."
	if int((dishes_held.get(who, {}) as Dictionary).get(dish_id, 0)) <= 0:
		return "You hold no %s." % Cooking.dish_name(dish_id)
	var grid: Vector2i = Vector2i(cell.x, cell.y)
	var floor_idx: int = cell.z
	var stored_rot: int = House.placement_rot(piece_id, rot)
	var check: Dictionary = _house_check(who)
	var why: String = House.problem(piece_id, grid, stored_rot, check, floor_idx)
	if why != "":
		return why
	_take_decor_stock(piece_id)
	var entry: Dictionary = { "piece": piece_id, "cell": grid, "rot": stored_rot, "floor": floor_idx, "by": who, "extra": { "dish": dish_id } }
	(house_state["pieces"] as Array).append(entry)
	_award_house_xp(entry, who, int(check["level"]))
	display_dish(dish_id, who)
	house_changed.emit()
	return ""


## Takes a piece from stock after successful placement validation.
func _take_decor_stock(piece_id: String) -> void:
	var left: int = decor_stock(piece_id) - 1
	if left > 0:
		decor_found[piece_id] = left
	else:
		decor_found.erase(piece_id)


## True when the HOUSE panel can offer its pet swap action.
func pet_bed_placed() -> bool:
	for entry: Variant in house_state.get("pieces", []):
		if entry is Dictionary and str(House.piece(str((entry as Dictionary).get("piece", ""))).get("kind", "")) == "pet_bed":
			return true
	return false


## Host: buys the next house tier. Needs the earlier tier, both skills for its
## unlock (the refusal names BuildingGate.level_text) and its credit price. "" or why not.
func upgrade_house(tier: int, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host upgrades the house."
	if tier <= int(house_state.get("tier", 0)):
		return "The house has that already."
	if tier > int(house_state.get("tier", 0)) + 1 or tier >= House.TIER_PRICES.size():
		return "Build the earlier tier first."
	var unlock: String = House.TIER_UNLOCKS[tier]
	if not has_skill_unlock(unlock, _player(player_id)):
		var requires: Dictionary = DataManager.get_record(SKILLS_TABLE, StringName(unlock), "unlocks").get("requires", {})
		return "Needs %s." % BuildingGate.level_text(requires)
	var price: int = House.TIER_PRICES[tier]
	if credits < price:
		return "Needs %s CR; the wallet holds %s." % [SP811.integer(price), SP811.integer(credits)]
	add_credits(-price)
	house_state["tier"] = tier
	house_changed.emit()
	return ""


## Host: buys one of the rooms that cost credits alone (House.BOUGHT_ROOMS), in any order and at
## any level. It keeps who bought it and when. "" or why not.
func buy_house_room(room_id: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host buys rooms for the house."
	var room: Dictionary = House.BOUGHT_ROOMS.get(room_id, {})
	if room.is_empty():
		return "That room is not for sale."
	if House.bought(house_state).has(room_id):
		return "The house has that already."
	var price: int = int(room["price"])
	if credits < price:
		return "Needs %s CR; the wallet holds %s." % [SP811.integer(price), SP811.integer(credits)]
	add_credits(-price)
	(house_state.get_or_add("rooms", {}) as Dictionary)[room_id] = { "by": _player(player_id), "day": GameClock.get_day_index() }
	post_phone(House.ROOM_BOUGHT % [CoopUI.player_name(_player(player_id), self), room["name"], SP811.integer(price)])
	house_changed.emit()
	return ""


## Decorating XP for a placement: each eligible source pays once per player per day
## (house_state["xp"]), so moving, removing and re-placing the same day pay nothing.
func _award_house_xp(entry: Dictionary, player_id: String, level: int) -> void:
	var who: String = _player(player_id)
	if who == MANAGER_ID:
		return
	var row: Dictionary = House.piece(str(entry.get("piece", "")))
	var extra: Dictionary = entry.get("extra", {})
	var sources: Array[String] = []
	match str(row.get("kind", "")):
		"furniture":
			sources.append("decor_place_furniture")
		"wall":
			sources.append("decor_hang_wall")
		"floor":
			sources.append("decor_lay_floor")
		"light":
			sources.append("decor_light_room")
		"plant":
			sources.append("decor_place_plant")
		"keepsake":
			sources.append("decor_place_keepsake")
		"trophy":
			sources.append("decor_mount_trophy")
			if int(extra.get("stars", 0)) >= 5:
				sources.append("decor_trophy_five_star")
			var rarity: String = str(Fishing.species(str(extra.get("species", ""))).get("rarity", ""))
			if rarity == "rare":
				sources.append("decor_trophy_rare")
			if rarity == "legendary":
				sources.append("decor_trophy_legendary")
		"dish":
			sources.append("decor_display_dish")
			if not str(Cooking.recipe(str(extra.get("dish", ""))).get("tier", "basic")) in ["basic", "soup"]:
				sources.append("decor_display_rare_dish")
		"pet_bed":
			sources.append("decor_place_pet_bed")
	match str(row.get("source", "")):
		"shop":
			sources.append("decor_place_shop")
		"loot":
			sources.append("decor_place_loot")
		"ruin":
			sources.append("decor_place_ruin")
		"quest":
			sources.append("decor_place_quest")
		"craft":
			var craft_tier: int = clampi(int(row.get("tier", 0)), 1, 3)
			sources.append("decor_place_crafted_%d" % craft_tier)
	if int(row.get("slots", 0)) >= 3:
		sources.append("decor_place_large")
	if int(row.get("min_decorating_level", 1)) >= 80:
		sources.append("decor_masterpiece")
	if int(house_state.get("tier", 0)) >= 1 and int(entry.get("floor", 0)) == 0:
		sources.append("decor_decorate_bigger")
	if int(entry.get("floor", 0)) == 1:
		sources.append("decor_decorate_loft")
	if int(entry.get("floor", 0)) == 2:
		sources.append("decor_decorate_storey")
	# Whole-house firsts, read after this placement landed.
	var themes: Dictionary = {}
	var floors_seen: Dictionary = {}
	var theme_here: int = 0
	for placed: Variant in house_state.get("pieces", []):
		if not placed is Dictionary:
			continue
		var prow: Dictionary = House.piece(str((placed as Dictionary).get("piece", "")))
		themes[str(prow.get("theme", ""))] = true
		floors_seen[int((placed as Dictionary).get("floor", 0))] = true
		if int((placed as Dictionary).get("floor", 0)) == int(entry.get("floor", 0)) and str(prow.get("theme", "")) == str(row.get("theme", "")):
			theme_here += 1
	if theme_here >= 3:
		sources.append("decor_room_set")
	if themes.size() >= 3:
		sources.append("decor_three_themes")
	# "Every floor" and "a full house" are about the tier's floors. A bought room makes them
	# neither harder nor easier.
	if House.bought_room(int(entry.get("floor", 0))) == "":
		var built: Dictionary = House.rooms(int(house_state.get("tier", 0)))
		if built.size() > 1 and floors_seen.has_all(built.keys()):
			sources.append("decor_all_floors")
		if House.slots_used(house_state) >= House.slot_cap(level):
			sources.append("decor_fill_room")
	var ledger: Dictionary = (house_state.get("xp", {}) as Dictionary).get_or_add(who, {})
	if int(ledger.get("day", -1)) != GameClock.get_day_index():
		ledger.clear()
		ledger["day"] = GameClock.get_day_index()
		ledger["paid"] = []
	var paid: Array = ledger.get("paid", [])
	var awards: Array[String] = []
	for training: Dictionary in House.training():
		var source: String = training["source"]
		if int(training["min_level"]) <= level and source in sources and not source in paid:
			awards.append(source)
	paid.append_array(awards)
	ledger["paid"] = paid
	for source: String in awards:
		_award_xp(source, who)


## Spends the repair cost, clears wear and pays repair XP once per structure per day.
func repair_structure(cell: Vector3i, player_id: String = "") -> String:
	if cell.y != 0:
		return "Nothing is built here."
	var origin: Vector2i = Structures.find_origin(Vector2i(cell.x, cell.z), structures)
	if origin == Structures.NO_ORIGIN:
		return "Nothing is built here."
	var rec: Dictionary = structures[origin]
	var today: int = GameClock.get_day_index()
	if int(rec.get("repaired_day", -1)) == today:
		return "Already repaired today."
	if int(rec.get("wear", 0)) <= 0:
		return "It does not need repair."
	var kind: String = str(rec.get("kind", ""))
	var price: int = Structures.repair_cost(kind)
	if credits < price:
		return "Needs %s CR; carrying %s." % [SP811.integer(price), SP811.integer(credits)]
	add_credits(-price)
	rec["wear"] = 0
	rec["repaired_day"] = today
	_award_xp("repair_structure", _player(player_id))
	structures_changed.emit()
	return ""


## Upgrades in place (fence to a long fence, shed to a tool barn, small greenhouse
## to a big one). The target's level gates it. The cost is the difference. A spot
## the larger footprint cannot take is refused with nothing spent and no XP.
func upgrade_structure(cell: Vector3i, player_id: String = "") -> String:
	if cell.y != 0:
		return "Nothing is built here."
	var origin: Vector2i = Structures.find_origin(Vector2i(cell.x, cell.z), structures)
	if origin == Structures.NO_ORIGIN:
		return "Nothing is built here."
	var rec: Dictionary = structures[origin]
	var kind: String = str(rec.get("kind", ""))
	var target: String = Structures.upgrade_to(kind)
	if target == "":
		return "That cannot be upgraded."
	var rot: int = int(rec.get("rot", 0))
	SaveGame.saving.emit()
	var why: String = _structure_problem(origin, target, rot, player_id, origin)
	if why != "":
		return why
	var cost: Dictionary = Structures.upgrade_cost(kind)
	var poor: String = Structures.afford_problem(cost, stone, credits)
	if poor != "":
		return poor
	_spend_structure(cost)
	rec["kind"] = target
	rec["wear"] = 0
	rec["upgraded"] = true
	_pay_building("upgrade:%s:%d,%d" % [target, origin.x, origin.y], player_id, "upgrade_structure")
	structures_changed.emit()
	return ""


func _structure_problem(origin: Vector2i, kind: String, rot: int, player_id: String, skip: Vector2i = Structures.NO_ORIGIN) -> String:
	if Showpieces.has_kind(kind) and Showpieces.place_problem(kind, showpieces, structures, skip) != "":
		return Showpieces.place_problem(kind, showpieces, structures, skip)
	if Structures.has_kind(kind) and (rot == 0 or rot == 1):
		for cell: Vector2i in Structures.footprint(origin, kind, rot):
			if WellRig.on_pad(well_state, cell):  # slice 384
				return WellRig.PAD_REFUSAL
	var rovers: Array[Transform3D] = []
	for id: String in rover_transforms:
		if id != TUNNEL_ROVER and not rover_is_away(id):
			rovers.append(rover_transforms[id])
	var walkers: Array[Vector2] = []
	if not rover_lent:
		for pose: Array in CoopWalkers.out.values():
			if pose.size() >= 3:
				walkers.append(Vector2(pose[0], pose[2]))
	walkers.append_array(_npc_farm_places())
	return Structures.problem(origin, kind, rot, structures, stone_pieces, rovers, dug, world_seed, walkers, skill_level("building", _player(player_id)), skip)


func _spend_structure(cost: Dictionary) -> void:
	var need_stone: int = int(cost.get("stone", 0))
	if need_stone > 0:
		stone -= need_stone
		stone_changed.emit()
	var need_credits: int = int(cost.get("credits", 0))
	if need_credits > 0:
		add_credits(-need_credits)


func _refund_structure(back: Dictionary) -> void:
	var gained_stone: int = int(back.get("stone", 0))
	if gained_stone > 0:
		stone = mini(stone + gained_stone, StonePieces.MAX_STONE)
		stone_changed.emit()
	var gained_credits: int = int(back.get("credits", 0))
	if gained_credits > 0:
		add_credits(gained_credits)


## Levels the ground under the pads (Terrain.use_pads), in the autoload only: the
## ground is one for the whole game, a copy of a farm made for a check leaves it
## alone. `host` is true when this farm built or took up a pad: if the ground then
## changed, whoever is standing on it is lifted, the pit water works itself out
## again and everything is told. A guest is told by FarmSync.
func _level_pads(host: bool = false) -> void:
	if not is_inside_tree():
		return
	var before: Dictionary[Vector2i, float] = Terrain.level_points
	Terrain.use_pads(StonePieces.pad_cells(stone_pieces), dug)
	if not host or Terrain.level_points == before:
		return
	_lift_to_ground()
	_set_seep(PitWater.seep(pit_seep, dug, 0.0), true)
	_seep_full = false
	terrain_changed.emit()


## The rovers parked on the farm and the players on foot, as the host knows them,
## are no lower than the ground. A rover or a player on this screen lifts itself
## too, when it hears of the ground (the scene's _show_dug).
func _lift_to_ground() -> void:
	for id: Variant in rover_transforms:
		if rover_is_away(id):
			continue  # a pose in the tunnels is not on the farm
		if id == TUNNEL_ROVER:
			continue  # never lifted by the farm's ground, wherever it is
		var pose: Transform3D = rover_transforms[id]
		var ground_m: float = Terrain.highest_under(pose, dug)
		if pose.origin.y < ground_m:
			pose.origin.y = ground_m
			rover_transforms[id] = pose
	if rover_lent:
		return  # the players are in there too
	for pose: Array in CoopWalkers.out.values():
		pose[1] = maxf(pose[1], Terrain.height(Vector2(pose[0], pose[2]), dug))


## The cells that hold a channel, for water to run in.
func channel_cells() -> Array[Vector2i]:
	return StonePieces.channel_cells(stone_pieces)


## The gauge set the found blocks make (GaugeSet.pieces): size index -> best grade.
## Worked out from found_blocks, so it is the host's and nothing more is saved.
func gauge_pieces() -> Dictionary:
	return GaugeSet.pieces(world_seed, found_blocks.keys())


## The block a check uses: the last one found. {} with none.
func block_in_hand() -> Dictionary:
	var cells: Array[Vector2i] = found_blocks.keys()
	return ReferenceBlock.at(world_seed, cells.back()) if not cells.is_empty() else {}


## Puts an instrument against a block the farm has dug up, as ReferenceBlock.check()
## says, or { refused, reason }. A check, not a calibration: the instrument, its
## drift and the log stay as they were, and the block is kept. A check that gave
## a result is counted for who did it (action_counts, as BLOCK_CHECK_COUNT and
## the instrument, with no XP): a quest can count it, and nothing else reads it.
func check_with_block(instrument_id: String, player_id: String = "") -> Dictionary:
	var block: Dictionary = block_in_hand()
	if block.is_empty():
		return { "refused": true, "reason": "No reference block yet. Dig for one." }
	if is_tagged(instrument_id):
		return { "refused": true, "reason": TagOut.refusal(self, instrument_id) }
	var result: Dictionary = ReferenceBlock.check(get_sensor(instrument_id), block)
	if not result.get("refused", false) and _player(player_id) != MANAGER_ID:
		var done: Dictionary = (action_counts.get_or_add(_player(player_id), {}) as Dictionary).get_or_add(BLOCK_CHECK_COUNT + instrument_id, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
	return result


## A player reading the farm notice board (interact, on foot or with the rover by it).
## It is refused unless the player is on the farm and they, or the rover they are in
## (which must not be away), are near enough to the board (NoticeBoard.foot_near and
## farm_near, with HOST_REACH_SLACK_M to spare): the answer is then the reason, which
## never starts with "BOARD:". Otherwise the host takes up the starter jobs offered
## and not yet taken (no other quest is offered by a command) and answers with the
## board's lines, one to a line and with no key names in them (the player's own
## screen adds those). On the host only: the quests are the host's.
func read_farm_board(player_id: String = "") -> String:
	var who: String = _player(player_id)
	if place_of(who) != ZonePresence.FARM or _walkers().is_in_area(who):
		return "The farm notice board is on the farm."
	var foot: Vector2 = ClaimCase.foot_of(self, who)
	if foot.is_finite():
		# On foot (slice 444): standing in front of the board does as well as the rover on its pad.
		if not NoticeBoard.foot_near(foot, NoticeBoard.HOST_REACH_SLACK_M):
			return "Walk up to the farm notice board."
	else:
		var rover_id: String = rover_for(who)
		if rover_is_away(rover_id):
			return "The rover is away. Bring it back to the farm notice board."
		var pose: Variant = _rover_pose_now(rover_id)
		if not pose is Vector3 or not NoticeBoard.farm_near(pose):
			return "Drive the rover up to the farm notice board."
	if QuestEngine.offer_board(self, players_present()):
		quests_changed.emit()
	update_quests([], false)
	var own: Variant = player_quest_state.get(who, {})
	return "\n".join(NoticeBoard.farm_lines(QuestEngine.quests(), quest_state, own if own is Dictionary else {}))


## A player's read of the soil probe on the farm (a click on it in the plot, on
## foot or in the rover). Counted for who did it (action_counts, as
## READ_PROBE_COUNT, with no XP): the Read the Probe starter job counts it, and
## nothing else reads it. Returns "" or why not (the player must be on the farm).
func read_probe(player_id: String = "") -> String:
	var who: String = _player(player_id)
	if place_of(who) != ZonePresence.FARM:
		return "The soil probe is on the farm."
	if is_tagged(SOIL_PROBE_ID):
		return TagOut.refusal(self, SOIL_PROBE_ID)
	_count_quest_action(who, READ_PROBE_COUNT)
	return ""


## A player's read of the old station log on the research desk in the Phobos hub (slice 261).
## Counted for who did it (STATION_LOG_COUNT, no XP): The Station's Last Log counts it.
## Returns "" or why not (the player must be on Phobos).
func read_station_log(player_id: String = "") -> String:
	var who: String = _player(player_id)
	if place_of(who) != Shuttle.PHOBOS:
		return "The old station log is on Phobos."
	_count_quest_action(who, STATION_LOG_COUNT)
	return ""


## Checks the player's farm rover battery with the FM-3 handheld meter (slice 258).
## Farm-only; refuses without the FM-3 in service, off the farm, or while the rover
## is away. Returns { refused, volts, phone_volts, text, band } or { refused, reason }.
## Counted for who did it in action_counts (BATTERY_CHECK_COUNT, no XP).
func check_rover_battery(player_id: String = "") -> Dictionary:
	var who: String = _player(player_id)
	if not owned_standards.has(FM3_ID):
		return { "refused": true, "reason": "No FM-3 field meter on the colony yet." }
	if not is_in_service(FM3_ID):
		return { "refused": true, "reason": "The FM-3 is not in service right now." }
	if is_tagged(FM3_ID):
		return { "refused": true, "reason": TagOut.refusal(self, FM3_ID) }
	if place_of(who) != ZonePresence.FARM:
		return { "refused": true, "reason": "The rover battery check is done on the farm." }
	var rover_id: String = rover_for(who)
	if rover_is_away(rover_id):
		return { "refused": true, "reason": "The rover is away. Bring it back to the farm first." }
	var charge: float = rover_charge(rover_id)
	var fm3: DriftingSensor = get_sensor(FM3_ID)
	var volts: float = RoverBattery.fm3_reading(charge, fm3.error)
	var phone_volts: float = RoverBattery.shown_voltage(charge)
	var text: String = "FM-3 reads %s (phone %s)" % [RoverBattery.fm3_text(volts), RoverBattery.text(phone_volts)]
	_count_quest_action(who, BATTERY_CHECK_COUNT)
	return {
		"refused": false,
		"volts": volts,
		"phone_volts": phone_volts,
		"text": text,
		"band": RoverBattery.band(charge),
	}


## A player's read of the soil probe below ground in the Ice Caves. Never the
## farm's read_probe, so a late one from a player already carried out is refused.
## Counted for its zone and depth, and also for the lift when the rover is within
## reach of the repaired lift there (the probe_read quest check reads both). The
## host works out the place, the depth and the rover's position, and its answer
## says what it recorded: { ok, reason, depth, at_lift, lift_broken }.
func read_cave_probe(player_id: String = "") -> Dictionary:
	var who: String = _player(player_id)
	var zone: String = place_of(who)
	var depth: int = depth_of(who)
	var reason: String = ""
	if zone != IceDepth.ZONE or depth < 1 or rover_zone != zone or rover_depth != depth:
		reason = "Take the soil probe below ground in the Ice Caves, with the rover."
	elif not is_in_service(SOIL_PROBE_ID):
		reason = "The soil probe is out of service."
	elif is_tagged(SOIL_PROBE_ID):
		reason = TagOut.refusal(self, SOIL_PROBE_ID)
	if reason != "":
		return { "ok": false, "reason": reason }
	var place: String = "%s:%d" % [zone, depth]
	_count_quest_action(who, PROBE_DEPTH_PREFIX + place)
	var near: bool = ZoneDepth.is_lift_depth(depth, zone) \
			and _rover_reach_problem(ZoneDepth.lift_position(depth), zone) == ""
	var at_lift: bool = near and is_lift_repaired(zone, depth)
	if at_lift:
		_count_quest_action(who, PROBE_LIFT_PREFIX + place)
	return { "ok": true, "reason": "", "depth": depth, "at_lift": at_lift, "lift_broken": near and not at_lift }


## The length a player ("" = the local player) is asked to build from the gauge
## set today (GaugeStack.target), or {} with fewer than two pieces. Worked out
## from the farm's seed, the day, the player and the pieces held, so a guest's
## screen gets the host's answer and nothing is saved.
func block_stack_target(player_id: String = "") -> Dictionary:
	return GaugeStack.target(gauge_pieces().keys(),
		GaugeStack.stack_seed(world_seed, GameClock.get_day_index(), _player(player_id)))


## Builds today's length from the gauge set: { target, sizes, score }, or
## { refused, reason }. `score` is Wring the Blocks' (0 to 100), or
## MinigameScore.SKIPPED with no game: FarmCommands hands a graded one to the
## quests, and nothing here reads it. `target` is the length the player's screen
## showed. The day may have turned at 06:00, or a find reached the farm, while
## they played: then the length built is today's, the answer has `changed`, and
## the score is a skip's, as it was earned on another length. The blocks picked
## on the screen are not sent and not checked: picking is the game's own, and
## the host builds the length from the pieces it holds. A build is counted for who did it
## (action_counts, as BLOCK_STACK_COUNT, with no XP), and that count is all it
## changes: the blocks, every instrument and every log stay as they were, so a
## poor try and a skip leave the same farm.
func build_block_stack(target: int, score: int, player_id: String = "") -> Dictionary:
	var stack: Dictionary = block_stack_target(player_id)
	if stack.is_empty():
		return { "refused": true, "reason": "A stack takes two gauge blocks. Dig for more." }
	if _player(player_id) != MANAGER_ID:
		var done: Dictionary = (action_counts.get_or_add(_player(player_id), {}) as Dictionary).get_or_add(BLOCK_STACK_COUNT, { "count": 0, "xp": 0 })
		done["count"] = int(done["count"]) + 1
	var built: Dictionary = { "target": int(stack["target"]), "sizes": stack["sizes"],
		"score": clampi(score, MinigameScore.SKIPPED, MinigameScore.MAX_SCORE) }
	if target != int(stack["target"]):
		built["score"] = MinigameScore.SKIPPED
		built["changed"] = true
	return built


## Host: marks the start of a real mini-game round at `place` (a CoopWatch place).
## FarmCommands validates and records the round's helper on the host before
## returning; GameState stores nothing for it.
@warning_ignore("unused_parameter")
func start_minigame(place: String, helper_id: String, player_id: String = "") -> Dictionary:
	return { "ok": true, "helper": "" }


## Surveys for ore from where the player's rover is, as OrePocket.survey() says, or
## { refused, reason }. It changes nothing, and takes no word from a guest on where
## the rover is.
func survey_ore(player_id: String = "") -> Dictionary:
	var rover_id: String = rover_for(player_id)
	if rover_is_away(rover_id):
		return { "refused": true, "reason": "The rover is %s." % rover_place_phrase() }
	SaveGame.saving.emit()  # it says where it is
	if not rover_transforms.has(rover_id):
		return { "refused": true, "reason": "The rover's place is not known." }
	if is_tagged(STEERING_ID):
		return { "refused": true, "reason": TagOut.refusal(self, STEERING_ID) }
	var at: Vector3 = parked_rover_transform(rover_id).origin
	var who: String = _player(player_id)
	var level: int = skill_level("prospecting", who)
	var result: Dictionary = OrePocket.survey(get_sensor(STEERING_ID), world_seed, found_pockets, Vector2(at.x, at.z), new_pockets, ProspectRules.survey_range(level))
	return ProspectRules.on_survey(self, who, result, Vector2(at.x, at.z), GameClock.get_day_index())


## Fills a dug cell one step. Returns "" or why not.
@warning_ignore("unused_parameter")
func fill(cell: Vector3i, player_id: String = "") -> String:
	var at := Vector2i(cell.x, cell.z)
	var problem: String = Terrain.fill_problem(at, dug) if cell.y == 0 else "There is nothing to fill here."
	if stone_pieces.has(at):
		problem = STONE_IN_THE_WAY
	if problem == "":
		dug[at] -= 1
		if dug[at] == 0:
			dug.erase(at)
		_set_seep(PitWater.seep(pit_seep, dug, 0.0), true)
		# The digging may have changed where the water ends, so look at it next step.
		_seep_full = false
		terrain_changed.emit()
	return problem


## Plants `crop_id` (default: the current seed) on a tilled, empty cell.
## Returns "" or the reason not. With too few credits for the seed, Lin
## fronts it and takes its cost out of that crop's sale, so fines can't lock
## the player out of farming.
func plant_crop(cell: Vector3i, crop_id: String = "", offset_steps: int = OFFSET_CURRENT, player_id: String = "") -> String:
	if crop_id == "":
		crop_id = current_seed()
	if crop_id == "" or crop(crop_id).is_empty():
		return "No crops in the data."
	if not tilled_cells.has(cell):
		return "Till the soil first."
	if plantings.has(cell):
		return "Something is already growing here."
	var cost: int = seed_cost(crop_id)
	var from_trunk: bool = ElevatorLasts.paid_for(elevator_state, crop_id)
	var advance: int = 0
	if credits < cost:
		advance = cost
	# Write the planting before any signal, so listeners see the cell occupied.
	plantings[cell] = {
		"crop_id": crop_id,
		"planted_day": GameClock.get_day_index(),
		"planted_at": GameClock.elapsed_days,
		"days_grown": 0,
		"setpoint": clampf(float(crop(crop_id).get("soil_moisture_target", 0.0)) + (planting_offset_steps if offset_steps == OFFSET_CURRENT else offset_steps) * SETPOINT_STEP, 0.0, 1.0),
		"out_of_band_days": 0,
		"out_today": false,
		"advance": advance,
	}
	# Nothing can refuse it any more: one of Ansel's seeds is in the ground.
	if from_trunk:
		elevator_state["seeds"] = ElevatorLasts.seeds_left(elevator_state) - 1
	_note_soil_excursions(false)
	if advance > 0:
		post_phone("LIN: I'll front you the %s seed and take the %s CR out of what I pay for that crop." % [
			crop_name(crop_id), SP811.integer(advance)])
	else:
		add_credits(-cost)
	_award_xp("plant_crop", player_id)
	crops_changed.emit()
	if from_trunk:
		elevator_changed.emit()
	return ""


func is_crop_ready(cell: Vector3i) -> bool:
	if not plantings.has(cell):
		return false
	var planting: Dictionary = plantings[cell]
	return int(planting["days_grown"]) >= int(crop(planting["crop_id"]).get("growth_days", 1))


## The soil's true volumetric water content (fraction): irrigation holds the
## probe's reading at the set point, so the soil sits at set point minus the
## probe's error.
func soil_moisture(cell: Vector3i) -> float:
	var planting: Dictionary = plantings.get(cell, {})
	if planting.is_empty():
		return 0.0
	var probe: DriftingSensor = get_sensor(SOIL_PROBE_ID)
	var error_fraction: float = probe.error / 100.0 if probe != null else 0.0
	return clampf(float(planting["setpoint"]) - error_fraction, 0.0, 1.0)


## What the plot's soil probe reads at a cell, in percent water by volume:
## the true moisture plus the probe's error, to its resolution. Irrigation
## holds this at the set point (when the set point less the error stays within
## 0 % to 100 %), so a drifted probe still reads on target.
func soil_probe_reading(cell: Vector3i) -> float:
	var probe: DriftingSensor = get_sensor(SOIL_PROBE_ID)
	if probe == null:
		return soil_moisture(cell) * 100.0
	var reading: float = soil_moisture(cell) * 100.0 + probe.error
	return snappedf(reading, probe.resolution) if probe.resolution > 0.0 else reading


## Planted cells the soil probe's readout lists before "N more".
const SOIL_PROBE_TEXT_CELLS: int = 4


## The soil probe's readout for its inspect text: each planted cell's reading
## (the first few, then a count of the rest), then its drift and band and its
## calibration due day.
## "Reads beans (1, 2) 32.0 %. Drift +1.30 %, IN TOLERANCE. Cal due day 9."
func soil_probe_text() -> String:
	if is_tagged(SOIL_PROBE_ID):
		return TagOut.refusal(self, SOIL_PROBE_ID)
	var readings: PackedStringArray = []
	for cell: Vector3i in plantings:
		if readings.size() == SOIL_PROBE_TEXT_CELLS:
			readings.append("%s more" % SP811.integer(plantings.size() - SOIL_PROBE_TEXT_CELLS))
			break
		readings.append("%s (%s, %s) %s %%" % [
			crop_name(plantings[cell]["crop_id"]).to_lower(), SP811.integer(cell.x), SP811.integer(cell.z),
			SP811.number(soil_probe_reading(cell), 1)])
	var text: String = ("Nothing planted to read." if readings.is_empty()
		else "Reads %s." % ", ".join(readings))
	var probe: DriftingSensor = get_sensor(SOIL_PROBE_ID)
	if probe != null:
		# Like the dome's displays: the drift as the last reference saw it.
		text += " Drift %s, %s." % [probe.format_value(probe.observed_error),
			DriftingSensor.band_label(probe.get_observed_band())]
		text += (" CAL %s." % DriftingSensor.overdue_text(probe.cal_due_day) if probe.is_overdue(GameClock.get_day_index())
			else " Cal due day %d." % probe.cal_due_day)
	if plantings.keys().any(func(cell: Vector3i) -> bool: return Glitches.is_square(self, cell, GameClock.get_day_index())):
		text += " " + Glitches.corners_note(self, SOIL_PROBE_ID, GameClock.get_day_index())
	return text


func is_soil_in_band(cell: Vector3i) -> bool:
	var planting: Dictionary = plantings.get(cell, {})
	if planting.is_empty():
		return false
	var spec: Dictionary = crop(planting["crop_id"])
	var target: float = float(spec.get("soil_moisture_target", 0.0))
	return absf(soil_moisture(cell) - target) <= float(spec.get("tolerance_band", 0.0)) + BAND_EPSILON


## Marks each growing crop whose soil is out of its band right now. Runs
## whenever the probe drifts or is calibrated and when a set point changes, so
## an excursion between mornings still counts against that day. Signals
## crops_changed when it marks a crop, unless `notify` is false.
func _note_soil_excursions(notify: bool = true) -> void:
	if is_tagged(SOIL_PROBE_ID):
		return
	var changed: bool = false
	for cell: Variant in plantings:
		var planting: Dictionary = plantings[cell]
		if not planting.get("out_today", false) and not is_crop_ready(cell) and not is_soil_in_band(cell):
			planting["out_today"] = true
			changed = true
	if changed and notify:
		crops_changed.emit()


## Each morning: a growing crop counts a day out of band if its soil left the
## band at any time since the last morning, then grows a day once at least
## GROWTH_DAY_MIN of that day has passed since planting. A crop is ready within
## half a day of its stated growth time, however late in the day it went in.
## With no `water` (the cistern ran dry) that day's growth is skipped, so
## each crop grows again from the next morning, with nothing else lost.
func _grow_crops(water: bool = true, dawn: bool = true) -> void:
	if plantings.is_empty():
		return
	# With the soil probe tagged nothing is watered: the day adds no growth, and no new mark either.
	water = water and not is_tagged(SOIL_PROBE_ID)
	_note_soil_excursions()
	for cell: Variant in plantings:
		if is_crop_ready(cell):
			continue
		var planting: Dictionary = plantings[cell]
		if planting.get("out_today", false):
			planting["out_of_band_days"] = int(planting["out_of_band_days"]) + 1
			planting["out_today"] = false
		var morning: float = floorf(GameClock.elapsed_days)
		var age: float = morning - float(planting.get("planted_at", morning))
		if water and age >= float(planting["days_grown"]) + 1.0 - GROWTH_DAY_MIN:
			planting["days_grown"] = int(planting["days_grown"]) + 1
	if dawn:
		_note_dawn_soil()


## Soil out of band at 06:00 also counts against the new day, even if it
## drifts back in before anything checks again. The morning runs this last,
## after the robots and the lab sitter have trimmed, so their work counts.
func _note_dawn_soil() -> void:
	if plantings.is_empty():
		return
	_note_soil_excursions(false)
	crops_changed.emit()


## Plots that are still growing, which is what the irrigation waters.
func growing_plots() -> int:
	var count: int = 0
	for cell: Variant in plantings:
		if not is_crop_ready(cell):
			count += 1
	return count


## The cistern gives water for `delta_days` of irrigation. It never goes below
## empty; an empty one at the morning skips that day's growth. Time-based, so frame rate does not matter.
func _draw_cistern(delta_days: float) -> void:
	if cistern_liters <= 0.0:
		return
	var draw: float = float(growing_plots()) * CISTERN_DRAW_L_PER_PLOT_HOUR * delta_days * GameClock.HOURS_PER_DAY
	cistern_liters = maxf(cistern_liters - draw, 0.0)


## "Cistern: 420 L of 600 L."
func cistern_text() -> String:
	# Rounded up, so only an empty one reads 0 L.
	if cistern_liters > CISTERN_CAPACITY_L:
		# Clean water from the plant (slice 390) stands on top of the free refill until morning.
		return "Cistern: %s L, with clean water from the plant on top of the free %s L." % [
			SP811.integer(ceili(cistern_liters)), SP811.integer(roundi(CISTERN_CAPACITY_L))]
	var text: String = "Cistern: %s L of %s L." % [SP811.integer(ceili(cistern_liters)), SP811.integer(roundi(CISTERN_CAPACITY_L))]
	return text + " Empty. " + CISTERN_DRY_HINT if cistern_liters <= 0.0 else text


## Moves the irrigation offset new plantings start with by `steps` × 1 %.
## Returns the new offset in percent.
func adjust_planting_offset(steps: int) -> int:
	planting_offset_steps = clampi(planting_offset_steps + steps, -100, 100)
	return planting_offset_steps


## One line on the offset new plantings start with, for the phone.
func planting_offset_text() -> String:
	var sign: String = "+" if planting_offset_steps > 0 else ""
	return "New plantings start at their target moisture %s%s %%." % [
		sign, SP811.number(float(planting_offset_steps) * SETPOINT_STEP * 100.0, 0)]


## Moves a cell's irrigation set point by `steps` × 1 %. Returns the new set
## point, or -1.0 with nothing planted.
func adjust_setpoint(cell: Vector3i, steps: int) -> float:
	if not plantings.has(cell):
		return -1.0
	var planting: Dictionary = plantings[cell]
	planting["setpoint"] = clampf(snappedf(float(planting["setpoint"]) + steps * SETPOINT_STEP, SETPOINT_STEP), 0.0, 1.0)
	_note_soil_excursions()
	crops_changed.emit()
	return planting["setpoint"]


## Harvests a ready crop into the bin. Returns the bin entry, or {} if not ready.
## One in spec gives XP by what Lin pays for it.
func harvest_crop(cell: Vector3i, player_id: String = "") -> Dictionary:
	if FarmCommands.guest or not is_crop_ready(cell):
		return {}
	var planting: Dictionary = plantings[cell]
	var entry: Dictionary = {
		"crop_id": planting["crop_id"],
		"in_spec": int(planting["out_of_band_days"]) == 0 and not planting.get("out_today", false),
		"out_of_band_days": int(planting["out_of_band_days"]) + (1 if planting.get("out_today", false) else 0),
		"advance": int(planting.get("advance", 0)),
	}
	# Settled here, once: a turnip in the bin keeps its shape. One with corners is not in spec.
	if Glitches.is_square(self, cell, GameClock.get_day_index()):
		entry["square"] = true
		entry["in_spec"] = false
	# Settled here too: taking the sign down before the sale doesn't bring the full price back.
	if ZoneSign.is_up(self):
		entry["zone"] = true
	plantings.erase(cell)
	harvest_bin.append(entry)
	var byproduct: String = str(crop(planting["crop_id"]).get("substrate_byproduct", ""))
	if byproduct != "":
		feed_bin[byproduct] = int(feed_bin.get(byproduct, 0)) + 1
		animals_changed.emit()
	if entry["in_spec"]:
		_award_xp("harvest_in_spec", player_id, crop_sale_price(entry))
	NpcMoods.event(self, "harvest", "", "")
	crops_changed.emit()
	return entry


## What Lin pays for one bin entry: base price in spec, less the crop's
## out-of-spec penalty if its soil left the band on any growing day. One with
## corners brings its own lower share, whatever its soil was. One in spec that the
## Compliance Zone marks down (ZoneSign.marks_down) brings the off-spec price.
## Animal gift entries pay their fixed gift price from data/animals.json.
func crop_sale_price(entry: Dictionary) -> int:
	if entry.has("gift_id"):
		var group_id: String = str(entry.get("group_id", ""))
		if group_id != "" and animal_group_exists(group_id):
			return int(animal_group(group_id).get("gift_price", entry.get("gift_price", 0)))
		return int(entry.get("gift_price", 0))
	var spec: Dictionary = crop(entry.get("crop_id", ""))
	var base: int = int(spec.get("base_sell_credits", 0))
	if entry.get("square", false):
		return roundi(base * Glitches.square_share())
	if entry.get("in_spec", false) and not ZoneSign.marks_down(self, entry):
		return base
	return roundi(base * (1.0 - float(spec.get("out_of_spec_penalty_pct", 0)) / 100.0))


## What Lin pays `player_id` ("" = the local player) for one bin entry: its
## price, and more with the seller's Agronomy (the lin_price effect). Animal
## gifts get the same bonus as crops (Ryan, 2026-11-28).
func lin_pays(entry: Dictionary, player_id: String = "") -> int:
	return _lin_adjusted_price(entry, skill_factor("lin_price", player_id))


func _lin_adjusted_price(entry: Dictionary, agronomy_factor: float = 1.0) -> int:
	return roundi(crop_sale_price(entry) * agronomy_factor / npc_price_scale("lin"))


func lin_crop_quote(crop_id: String, player_id: String = "") -> String:
	var entry := { "crop_id": crop_id, "in_spec": true }
	var full := lin_pays(entry, player_id)
	entry["in_spec"] = false
	return "%s: %s CR each in spec, %s CR off spec." % [crop(crop_id).name, SP811.integer(full), SP811.integer(lin_pays(entry, player_id))]


## The base price, before any Agronomy bonus: what a quote may promise to a
## seller whose skills are not known yet (a quest offer).
func lin_base_quote(crop_id: String) -> String:
	var entry := { "crop_id": crop_id, "in_spec": true }
	var full := _lin_adjusted_price(entry)
	entry["in_spec"] = false
	return "%s: from %s CR each in spec, %s CR off spec (more with Agronomy)." % [crop(crop_id).name, SP811.integer(full), SP811.integer(_lin_adjusted_price(entry))]


## What Lin pays for one bin entry after taking out its seed advance.
func lin_net_pays(entry: Dictionary, player_id: String = "") -> int:
	return maxi(0, lin_pays(entry, player_id) - int(entry.get("advance", 0)))


## The gift's own name from data/animals.json ("Egg", "Goat cashmere").
func gift_item_name(entry: Dictionary) -> String:
	var group_id: String = str(entry.get("group_id", ""))
	if group_id != "" and animal_group_exists(group_id):
		var named: String = str(animal_group(group_id).get("gift_name", ""))
		if named != "":
			return named
	return str(entry.gift_id).capitalize()


func lin_bin_quote(player_id: String = "") -> String:
	if harvest_bin.is_empty():
		return "Nothing in your bin. " + lin_crop_quote("dust_turnip", player_id)
	var prices: Array[String] = []
	for entry: Dictionary in harvest_bin:
		var item: String = gift_item_name(entry) if entry.has("gift_id") else str(crop(entry.crop_id).name)
		if not entry.has("gift_id") and not entry.get("in_spec", false):
			item += " (square)" if entry.get("square", false) else " (off spec)"
		elif ZoneSign.marks_down(self, entry):
			item += " (%s)" % ZoneSign.line("priced")
		# What the seller is paid: net of any seed advance, so it adds up to the lot.
		var advance: int = mini(int(entry.get("advance", 0)), lin_pays(entry, player_id))
		var line := "%s %s CR each" % [item, SP811.integer(lin_net_pays(entry, player_id))]
		if advance > 0:
			line += " after the %s CR seed advance" % SP811.integer(advance)
		if not prices.has(line):
			prices.append(line)
	return ", ".join(prices) + "."


## What the bin brings if `player_id` ("" = the local player) sells it.
func harvest_bin_value(player_id: String = "") -> int:
	var total: int = 0
	for entry: Dictionary in harvest_bin:
		total += lin_net_pays(entry, player_id)
	return total


## Lin buys the whole bin. Returns the credits paid (0 if the bin was empty).
## The seller gets XP by the crops' price, before any fronted seed comes out
## and without what their Agronomy adds. Gift entries pay their gift price, with
## the same Agronomy bonus, and never count toward crops_sold_in_spec.
func sell_harvest_to_lin(player_id: String = "") -> int:
	if FarmCommands.guest or harvest_bin.is_empty():
		return 0
	var quote := lin_bin_quote(player_id)
	var total: int = harvest_bin_value(player_id)
	var count: int = harvest_bin.size()
	var crop_count: int = 0
	var gift_count: int = 0
	var off_spec: int = 0
	var square: int = 0
	var advanced: int = 0
	var priced: int = 0
	for entry: Dictionary in harvest_bin:
		if entry.has("gift_id"):
			gift_count += 1
			continue
		crop_count += 1
		priced += crop_sale_price(entry)
		if entry.get("square", false):
			square += 1
		elif not entry.get("in_spec", false):
			off_spec += 1
		else:
			var crop_id: String = str(entry.get("crop_id", ""))
			crops_sold_in_spec[crop_id] = int(crops_sold_in_spec.get(crop_id, 0)) + 1
		advanced += mini(int(entry.get("advance", 0)), lin_pays(entry, player_id))
	harvest_bin.clear()
	add_credits(total)
	if priced > 0:
		_award_xp("sell_crop", player_id, priced)
	crops_changed.emit()
	var note: String = ("" if off_spec == 0
		else " %s off spec, paid at the reduced price." % SP811.integer(off_spec))
	if square > 0:
		note += " %s %s square, paid at %s %% of the full price." % [ # [PLACEHOLDER]
			DataManager.get_value(&"dialogue_dispatches", "npcs/lin/corners_" + ("one" if square == 1 else "many"), ""),
			SP811.integer(square), SP811.number(Glitches.square_share() * 100.0, 0)]
	if advanced > 0:
		note += " That's after taking out the %s CR of seed I fronted you." % SP811.integer(advanced)
	var what: String = "crops" if gift_count == 0 else ("gifts" if crop_count == 0 else "items")
	post_phone("LIN: Bought %s %s for %s CR. %s%s" % [SP811.integer(count), what, SP811.integer(total), quote, note])
	NpcMoods.event(self, "sale", "", _player(player_id), "lin")
	return total


## One line on the crop in `cell`, for the phone.
func crop_status_text(cell: Vector3i) -> String:
	var planting: Dictionary = plantings.get(cell, {})
	if planting.is_empty():
		return ""
	var spec: Dictionary = crop(planting["crop_id"])
	var stage: String = ("ready to harvest" if is_crop_ready(cell)
		else "day %s of %s" % [SP811.integer(int(planting["days_grown"])), SP811.integer(int(spec.get("growth_days", 1)))])
	if Glitches.is_square(self, cell, GameClock.get_day_index()):
		stage += ", with corners (%s)" % Glitches.why(self, SOIL_PROBE_ID, GameClock.get_day_index()) # [PLACEHOLDER]
	if cistern_liters <= 0.0 and not is_crop_ready(cell):
		stage += ", not growing: the cistern is empty"
	return "%s, %s. Irrigation set point %s %%, target %s %%" % [
		crop_name(planting["crop_id"]), stage,
		SP811.number(float(planting["setpoint"]) * 100.0, 0),
		SP811.number(float(spec.get("soil_moisture_target", 0.0)) * 100.0, 0)]


# --- Wild animals (farm-owned, host-authoritative) ----------------------------

const ANIMALS_TABLE: StringName = &"animals"
const ANIMAL_FIND_TAG: int = 0x51a7b3


func animal_group_ids() -> Array[String]:
	var out: Array[String] = []
	for id: StringName in DataManager.get_ids(ANIMALS_TABLE, "groups"):
		out.append(String(id))
	return out


func animal_group(group_id: String) -> Dictionary:
	return DataManager.get_record(ANIMALS_TABLE, StringName(group_id), "groups")


func animal_group_exists(group_id: String) -> bool:
	return DataManager.has_record(ANIMALS_TABLE, StringName(group_id), "groups")


func animal_trust_rule(key: String, fallback: float) -> float:
	return DataManager.get_number(ANIMALS_TABLE, "trust/" + key, fallback)


func _default_animal_state() -> Dictionary:
	return {
		"trust": 0,
		"fed_today": false,
		"unfed_streak": 0,
		"gifts": 0,
		"find_pending": false,
	}


func _ensure_animal_state(group_id: String) -> Dictionary:
	if not animal_groups.has(group_id) or not animal_groups[group_id] is Dictionary:
		animal_groups[group_id] = _default_animal_state()
	return animal_groups[group_id] as Dictionary


func animal_state(group_id: String) -> Dictionary:
	if animal_groups.has(group_id) and animal_groups[group_id] is Dictionary:
		return (animal_groups[group_id] as Dictionary).duplicate()
	return _default_animal_state()


func animal_trust(group_id: String) -> int:
	return int(animal_state(group_id).get("trust", 0))


func animal_fed_today(group_id: String) -> bool:
	return bool(animal_state(group_id).get("fed_today", false))


func animal_unfed_streak(group_id: String) -> int:
	return int(animal_state(group_id).get("unfed_streak", 0))


func animal_gifts_waiting(group_id: String) -> int:
	return int(animal_state(group_id).get("gifts", 0))


func animal_find_pending(group_id: String) -> bool:
	return bool(animal_state(group_id).get("find_pending", false))


func feed_bin_total() -> int:
	var total: int = 0
	for count: Variant in feed_bin.values():
		total += maxi(0, int(count))
	return total


## Pure deterministic roll for a group's trust-4+ dawn find on `day`.
## Same world seed, group id and day always produce the same result.
static func animal_find_roll(seed_value: int, group_id: String, day: int, denom: int = 5) -> bool:
	if denom <= 0:
		return false
	var h: int = (seed_value ^ (day * 0x9e3779b1) ^ (hash(group_id) * 0x85ebca6b) ^ ANIMAL_FIND_TAG) & 0x7fffffff
	return h % denom == 0


## Takes 1 leftover from the shared feed bin and marks `group_id` fed today.
## Returns "" on success, or a short refusal reason.
func feed_animals(group_id: String, player_id: String = "") -> String:
	if not animal_group_exists(group_id):
		return "Unknown animal group."
	var st: Dictionary = _ensure_animal_state(group_id)
	if bool(st.get("fed_today", false)):
		return "Already fed today."
	var keys: Array = feed_bin.keys()
	keys.sort()
	var chosen: String = ""
	for key: Variant in keys:
		if int(feed_bin[key]) > 0:
			chosen = str(key)
			break
	if chosen == "":
		return "No feed in the bin."
	var remaining: int = int(feed_bin[chosen]) - 1
	if remaining <= 0:
		feed_bin.erase(chosen)
	else:
		feed_bin[chosen] = remaining
	st["fed_today"] = true
	var companion := Pets.for_animal(group_id)
	if companion != "":
		_award_pet_training_xp("feed", companion, player_id)
	animals_changed.emit()
	return ""


## Dawn step for wild animals: updates trust from yesterday's feeding, adds
## dawn gifts at trust >= gifts_min (capped at gift_cap_days days' worth without
## wiping waiting gifts if trust drops), rolls a deterministic find at trust >=
## finds_min when none is already pending, and clears the fed-today flags.
func _step_animals_dawn(day: int) -> void:
	var max_trust: int = int(animal_trust_rule("max", 5.0))
	var gain: int = int(animal_trust_rule("gain_per_fed_day", 1.0))
	var unfed_days: int = maxi(1, int(animal_trust_rule("unfed_days_to_drop", 3.0)))
	var drop: int = int(animal_trust_rule("drop_per_streak", 1.0))
	var gifts_min: int = int(animal_trust_rule("gifts_min", 2.0))
	var gift_cap_days: int = maxi(1, int(animal_trust_rule("gift_cap_days", 3.0)))
	var finds_min: int = int(animal_trust_rule("finds_min", 4.0))
	var find_denom: int = maxi(1, int(animal_trust_rule("find_chance_denom", 5.0)))
	for group_id: String in animal_group_ids():
		var st: Dictionary = _ensure_animal_state(group_id)
		var trust: int = int(st.get("trust", 0))
		if bool(st.get("fed_today", false)):
			trust = mini(max_trust, trust + gain)
			st["unfed_streak"] = 0
		else:
			var streak: int = int(st.get("unfed_streak", 0)) + 1
			if streak >= unfed_days:
				trust = maxi(0, trust - drop)
				streak = 0
			st["unfed_streak"] = streak
		st["trust"] = trust
		st["fed_today"] = false
		var spec: Dictionary = animal_group(group_id)
		if trust >= gifts_min:
			var gift_count: int = maxi(1, int(spec.get("gift_count", 1)))
			var waiting: int = maxi(0, int(st.get("gifts", 0)))
			st["gifts"] = mini(gift_count * gift_cap_days, waiting + gift_count)
		if not bool(st.get("find_pending", false)) and trust >= finds_min:
			st["find_pending"] = animal_find_roll(world_seed, group_id, day, find_denom)
	animals_changed.emit()


## Moves waiting gifts for `group_id` into harvest_bin and awards Agronomy XP
## to `player_id`. Returns the number of gifts collected (0 if none waiting).
func collect_animal_gifts(group_id: String, player_id: String = "") -> int:
	if not animal_group_exists(group_id):
		return 0
	var st: Dictionary = _ensure_animal_state(group_id)
	var count: int = int(st.get("gifts", 0))
	if count <= 0:
		return 0
	st["gifts"] = 0
	var spec: Dictionary = animal_group(group_id)
	var gift_id: String = str(spec.get("gift_id", ""))
	var gift_price: int = int(spec.get("gift_price", 0))
	for i: int in count:
		harvest_bin.append({
			"gift_id": gift_id,
			"group_id": group_id,
			"gift_price": gift_price,
		})
	_award_xp("collect_animal_gift", player_id)
	animals_changed.emit()
	crops_changed.emit()
	return count


## Collects a pending trust-4+ find for `group_id`. Pays once for known kinds
## (crystal_ore [PLACEHOLDER], credits). Unknown kinds pay nothing.
## Returns { ok, kind, amount } on success, or {} if no find is waiting or kind is unknown.
func collect_animal_find(group_id: String, player_id: String = "") -> Dictionary:
	var _actor: String = _player(player_id)
	if not animal_group_exists(group_id):
		return {}
	var st: Dictionary = _ensure_animal_state(group_id)
	if not bool(st.get("find_pending", false)):
		return {}
	var kind: String = str(DataManager.get_value(ANIMALS_TABLE, "find_reward/kind", "crystal_ore"))
	if not kind in DataManager.ANIMAL_FIND_KINDS:
		return {}
	st["find_pending"] = false
	var amount: int = maxi(1, int(DataManager.get_number(ANIMALS_TABLE, "find_reward/amount", 1.0)))
	if kind == "crystal_ore":
		crystal_ore += amount
		ore_changed.emit(crystal_ore)
	elif kind == "credits":
		add_credits(amount)
	animals_changed.emit()
	return { "ok": true, "kind": kind, "amount": amount }


const ANIMAL_WEIGHT_TAG: int = 0x3c6ef372


func max_animal_trust() -> int:
	var best: int = 0
	for group_id: String in animal_group_ids():
		best = maxi(best, animal_trust(group_id))
	return best


func animal_weighed_today() -> bool:
	return animal_weighed_day == GameClock.get_day_index()


## The survey quest has been offered (active or done): weighing is open from then on.
func wildlife_survey_offered() -> bool:
	return quest_state.has(WILDLIFE_SURVEY_QUEST)


func wildlife_survey_active() -> bool:
	if not quest_state.has(WILDLIFE_SURVEY_QUEST):
		return false
	return int((quest_state[WILDLIFE_SURVEY_QUEST] as Dictionary).get("done", -1)) < 0


## Pure deterministic true mass in kg for `group_id` on `day`, within ±spread_frac
## of `base_kg` ([PLACEHOLDER] ±10 %). Same world seed, group id and day always
## produce the same mass.
static func animal_true_weight_kg(seed_value: int, group_id: String, day: int, base_kg: float, spread_frac: float = 0.1) -> float:
	var h: int = (seed_value ^ (day * 0x9e3779b1) ^ (hash(group_id) * 0x85ebca6b) ^ ANIMAL_WEIGHT_TAG) & 0x7fffffff
	var frac: float = (float(h % 2001) / 1000.0) - 1.0
	return base_kg * (1.0 + frac * spread_frac)


## Weighs one trusting animal from `group_id` on the hanging field scale.
## Host-authoritative (one accepted weighing per farm per day [PLACEHOLDER]).
## Accepted only when the scale is within MPE (not red) and not overdue.
## A rejected weighing returns the reading and reason without consuming the day's weighing.
func weigh_animal(group_id: String, player_id: String = "") -> Dictionary:
	if not animal_group_exists(group_id):
		return { "ok": false, "accepted": false, "reason": "Unknown animal group." }
	var approach_min: int = int(animal_trust_rule("approach_min", 1.0))
	if animal_trust(group_id) < approach_min:
		return { "ok": false, "accepted": false, "reason": "Too shy to weigh. Build trust first." }
	var today: int = GameClock.get_day_index()
	if animal_weighed_day == today:
		return { "ok": false, "accepted": false, "reason": "Already logged a weighing today." }
	if is_tagged(HANGING_SCALE_ID):
		return { "ok": false, "accepted": false, "reason": TagOut.refusal(self, HANGING_SCALE_ID) }
	var spec: Dictionary = animal_group(group_id)
	var base_kg: float = float(spec.get("weight_kg", 1.0))
	var spread: float = DataManager.get_number(ANIMALS_TABLE, "survey/weight_spread_frac", 0.1)
	var true_kg: float = animal_true_weight_kg(world_seed, group_id, today, base_kg, spread)
	var scale: DriftingSensor = get_sensor(HANGING_SCALE_ID)
	var reading_kg: float = maxf(0.0, true_kg + (scale.error if scale != null else 0.0))
	var in_tolerance: bool = (scale != null
		and scale.get_band() != DriftingSensor.Band.OUT_OF_TOLERANCE
		and not scale.is_overdue(today))
	if not in_tolerance:
		return {
			"ok": false,
			"accepted": false,
			"group_id": group_id,
			"reading_kg": reading_kg,
			"true_kg": true_kg,
			"reason": "Scale out of tolerance. Calibrate it first.",
		}
	animal_weighed_day = today
	survey_weighings[group_id] = int(survey_weighings.get(group_id, 0)) + 1
	_award_xp("weigh_animal", player_id)
	animals_changed.emit()
	return {
		"ok": true,
		"accepted": true,
		"group_id": group_id,
		"reading_kg": reading_kg,
		"true_kg": true_kg,
		"reason": "",
	}


# --- Belt weighing (slice 53) --------------------------------------------------

## The pull at `place` (m/s^2) as a field scale feels it: the belt's is almost none, anywhere
## else the scale's own reference (it weighs true).
static func gravity_at(place: String) -> float:
	return BELT_G_MPS2 if place == BeltDepth.ZONE else SCALE_REF_G_MPS2


## What a hanging field scale reads (kg) for `true_kg` under `g_here`: a spring scale weighs the
## pull, so the reading falls with it; its own error rides on top. Never below zero.
static func scale_reading_kg(true_kg: float, g_here: float, scale_error: float) -> float:
	return maxf(0.0, true_kg * (g_here / SCALE_REF_G_MPS2) + scale_error)


## What the inertial balance reports (kg): the true mass, the timebase's fractional error (x 1e-6)
## twice over (the swing's period is squared in the mass), and the balance's own error.
static func balance_reading_kg(true_kg: float, balance_error: float, timebase_error_e6: float) -> float:
	return true_kg * (1.0 + 2.0 * timebase_error_e6 * 1e-6) + balance_error


## The belt sample's true mass on `day` (kg), the same for the whole farm [PLACEHOLDER].
static func belt_sample_true_kg(seed_value: int, day: int) -> float:
	return animal_true_weight_kg(seed_value, "belt_sample", day, 3.0, 0.2)


func belt_weighed_today() -> bool:
	return belt_weigh_day == GameClock.get_day_index()


## Host: weighs the day's belt sample at the outpost with `instrument_id` (the hanging field scale
## or the inertial balance). On a belt trip at the hub, not in a claim. The scale reads about
## nothing here and refuses. The balance is accepted only within MPE and not overdue, and so is
## the relay timebase once the colony has one in service (without one there is nothing to
## drift). One accepted weighing a farm a day; a refusal spends nothing.
func weigh_belt_sample(instrument_id: String, player_id: String = "") -> Dictionary:
	var who: String = _player(player_id)
	if FarmCommands.guest or not _on_belt_trip(who) or depth_of(who) != 0:
		return { "ok": false, "accepted": false, "reason": Shuttle.text("belt_weigh_wrong") }
	if not instrument_id in [HANGING_SCALE_ID, INERTIAL_BALANCE_ID]:
		return { "ok": false, "accepted": false, "reason": Shuttle.text("belt_weigh_unknown") }
	if is_tagged(instrument_id):
		return { "ok": false, "accepted": false, "reason": TagOut.refusal(self, instrument_id) }
	var today: int = GameClock.get_day_index()
	var true_kg: float = belt_sample_true_kg(world_seed, today)
	var sensor: DriftingSensor = get_sensor(instrument_id)
	if instrument_id == HANGING_SCALE_ID:
		var shown: float = scale_reading_kg(true_kg, gravity_at(BeltDepth.ZONE), sensor.error if sensor != null else 0.0)
		return { "ok": false, "accepted": false, "instrument_id": instrument_id, "reading_kg": shown,
			"true_kg": true_kg, "reason": Shuttle.text("belt_weigh_no_weight") }
	if belt_weigh_day == today:
		return { "ok": false, "accepted": false, "reason": Shuttle.text("belt_weigh_done") }
	if is_in_service(TIMEBASE_ID) and is_tagged(TIMEBASE_ID):
		return { "ok": false, "accepted": false, "reason": TagOut.refusal(self, TIMEBASE_ID) }
	var timebase: DriftingSensor = get_sensor(TIMEBASE_ID)
	var timed: bool = timebase != null and is_in_service(TIMEBASE_ID)
	var reading_kg: float = balance_reading_kg(true_kg, sensor.error if sensor != null else 0.0,
		timebase.error if timed else 0.0)
	var balance_ok: bool = (sensor != null and sensor.get_band() != DriftingSensor.Band.OUT_OF_TOLERANCE
		and not sensor.is_overdue(today))
	var timebase_ok: bool = (not timed or (timebase.get_band() != DriftingSensor.Band.OUT_OF_TOLERANCE
		and not timebase.is_overdue(today)))
	if not balance_ok or not timebase_ok:
		return { "ok": false, "accepted": false, "instrument_id": instrument_id, "reading_kg": reading_kg,
			"true_kg": true_kg, "reason": Shuttle.text("belt_weigh_balance_off" if not balance_ok else "belt_weigh_timebase_off") }
	belt_weigh_day = today
	_award_xp("weigh_belt_sample", who)
	belt_weigh_changed.emit()
	return { "ok": true, "accepted": true, "instrument_id": instrument_id, "reading_kg": reading_kg,
		"true_kg": true_kg, "reason": "" }


# --- The dose badge (slice 59) --------------------------------------------------

## What the badge shows (a dose, 0 to DoseRules.LIMIT) for a true dose of `true_dose`: the true dose and
## the badge's own error, never outside the scale.
static func badge_reading(true_dose: float, badge_error: float) -> float:
	return clampf(true_dose + badge_error, 0.0, DoseRules.LIMIT)


## Host: reads the dose badge at the shelter and logs it. The badge shows the dose this player carried
## up from the depths (the true accumulated dose, `badge_dose`) with the badge's own error, and the
## shelter's reference (the true dose) checks it: accepted only if the badge is in tolerance and not
## overdue. A reading is logged once: it is used up. A refusal spends nothing.
func log_dose_badge(player_id: String = "") -> Dictionary:
	var who: String = _player(player_id)
	if FarmCommands.guest or not _on_moon_trip(who) or depth_of(who) != 0:
		return { "ok": false, "accepted": false, "reason": Shuttle.text("moon_badge_wrong") }
	var reference: float = float(badge_dose.get(who, 0.0))
	if reference <= 0.0:
		return { "ok": false, "accepted": false, "reason": Shuttle.text("moon_badge_none") }
	if is_tagged(DOSE_BADGE_ID):
		return { "ok": false, "accepted": false, "reason": TagOut.refusal(self, DOSE_BADGE_ID) }
	var sensor: DriftingSensor = get_sensor(DOSE_BADGE_ID)
	var shown: float = badge_reading(reference, sensor.error if sensor != null else 0.0)
	var today: int = GameClock.get_day_index()
	var tolerance_ok: bool = (sensor != null and sensor.get_band() != DriftingSensor.Band.OUT_OF_TOLERANCE
		and not sensor.is_overdue(today))
	if not tolerance_ok:
		return { "ok": false, "accepted": false, "reading": shown, "reference": reference, "reason": Shuttle.text("moon_badge_off") }
	badge_dose.erase(who)
	_award_xp("log_dose_badge", who)
	return { "ok": true, "accepted": true, "reading": shown, "reference": reference, "reason": "" }


# --- Belt claims ---------------------------------------------------------------

func solve_false_weight(day: int, kind: int, named: int, proof: String, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var walkers: Node = _walkers()
	var entry: Dictionary = walkers.on_moon.get(who, {})
	# A guest's last step may arrive after the answer. The prompt keeps the plain reach.
	var reach: float = FalseWeight.REACH + (0.0 if who == HOST_PLAYER_ID else CoopWalkers.AREA_SLACK_M)
	if FarmCommands.guest or not _on_belt_trip(who) or depth_of(who) != 0 or walkers.is_riding(who) or CoopBeds.in_bed.has(who) \
			or entry.get("moon") != Shuttle.BELT or not walkers.spot(entry.pose).distance_to(FalseWeight.TABLE) <= reach:
		return "Stand beside the round table at the belt."
	if day != GameClock.get_day_index() or kind not in [0, 1]:
		return "The prospectors have brought fresh sets."
	var game := FalseWeight.new(kind, FalseWeight.answer(world_seed, day, kind))
	if not game.proves(named, proof):
		return "Those weighings do not prove it."
	var previous: Dictionary = FalseWeight.row(false_weights, who)
	if FalseWeight.receipt(previous, day, kind) >= 0:
		return FalseWeight.SAVED
	var next: Dictionary = FalseWeight.record(false_weights, who, day, kind, game.grade())
	if next.is_empty():
		return "No more sets for now."
	false_weights = next
	_award_xp("weight_" + game.grade(), who)
	false_weights_changed.emit()
	return ""


func _on_belt_trip(who: String) -> bool:
	return place_of(who) == BeltDepth.ZONE and str(shuttle_trips.get(who, {}).get("moon", "")) == BeltDepth.ZONE


func change_belt_depth(depth: int, player_id: String = "") -> String:
	var who: String = _player(player_id)
	if FarmCommands.guest or not _on_belt_trip(who):
		return Shuttle.text("belt_claim_wrong")
	if depth == depth_of(who):
		return ""  # already there: a repeat after a lost reply
	if depth < 0 or depth > BeltDepth.MAX_DEPTH or absi(depth - depth_of(who)) != 1:
		return Shuttle.text("belt_claim_step")
	if depth > depth_of(who):
		var gate: String = BeltDepth.deep_gate_problem(depth, lab_level(), is_lift_repaired(BeltDepth.ZONE, BeltHazards.STATION_DEPTH))
		if gate != "":
			return gate
	_set_place(who, BeltDepth.ZONE, depth)
	_note_player_visit(who, BeltDepth.ZONE)
	_note_player_depth(who, BeltDepth.ZONE, depth)
	return ""


func meetings_today() -> Dictionary:
	return animals_met if animals_met.get("day", -1) == GameClock.get_day_index() else {}


func met_today(id: String, who: String) -> bool:
	return id in meetings_today().get("players", {}).get(who, [])


func meeting_covered(at: Vector2) -> bool:
	for cell: Vector2i in FarmBorders._cells(at, Meetings.CLEAR, 0):
		if forage_covered(Vector2(cell * Terrain.CELL_M) + Vector2.ONE):
			return true
	return false


func meet_animal(id: String, layout_day: int, player_id: String = "") -> String:
	var who := _player(player_id)
	var words: Dictionary = DataManager.get_value(&"animals", "meetings")
	if FarmCommands.guest or layout_day != GameClock.get_day_index():
		return words.moved
	var room := Meetings.ROOMS.has(id)
	var inside := room or Meetings.CAVES.has(id)
	var today: Array[Dictionary]
	if room:
		today = Meetings.rooms_for_day(world_seed, layout_day)
	elif inside:
		today = Meetings.cave_for_day(world_seed, layout_day)
	else:
		today = Meetings.for_day(world_seed, layout_day)
	var meeting := ZoneDepth.find_in({"finds": today}, id)
	if meeting.is_empty() or (not inside and (Meetings.KINDS[meeting.kind].night != forage_night() or meeting_covered(meeting.at))):
		return words.moved
	if met_today(id, who):
		return words.met
	var walkers := _walkers()
	if inside:
		var area := WalkArea.get_area(meeting.area)
		if place_of(who) != (ZonePresence.FARM if room else area.hub_place) or not walkers.is_in_area(who, area.id):
			return words.closer
		if room and not Meetings.room_open(self, area.id):
			return words.closer
		var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
		if at.distance_to(meeting.at) > WalkArea.REACH_M or not walk_area_state(area.id).reachable(area.spawn_cell).has(area.world_to_cell(at)):
			return words.closer
	elif place_of(who) != ZonePresence.FARM or not walkers.is_out_on_farm(who) or walkers.is_riding(who):
		return words.closer
	elif ClaimCase.foot_of(self, who).distance_to(meeting.at) > Forage.REACH_M + Meetings.KINDS[meeting.kind].radius:
		return words.closer
	var players: Dictionary = meetings_today().get("players", {})
	var good: String = ""
	if meeting.gift != "" and not players.values().any(func(ids: Array) -> bool: return id in ids):
		good = "stone" if meeting.gift == "stone" else FabRules.COLLECTIBLE_INPUT + meeting.gift
		var full := TradeRules.room_problem(self, good, 1)
		if full != "":
			return full
	players.get_or_add(who, []).append(id)
	animals_met = {"day": layout_day, "players": players}
	var lines: Array = words[meeting.kind].lines
	var line: String = lines[posmod(layout_day - 1, lines.size())] if not lines.is_empty() else ""
	if good != "":
		TradeRules._add(self, good, 1)
		line += " " + words.gift.format({"good": TradeRules.good_name(good)})
		TradeRules._announce(self, good)
	_award_xp("meet_" + meeting.kind, who)
	meetings_changed.emit()
	return line


func chart_echo(day: int, which: int, drawing: int, player_id: String = "") -> String:
	var who := _player(player_id)
	var walkers := _walkers()
	var pose: Variant = walkers.area_poses(LavaCrawl.ID).get(who)
	var slack: float = 0.0 if who == HOST_PLAYER_ID else CoopWalkers.AREA_SLACK_M
	if FarmCommands.guest or (who != HOST_PLAYER_ID and who not in guest_ids.values()) or who in CoopBeds.in_bed \
			or place_of(who) != LavaHub.ZONE or depth_of(who) != 0 or walkers.is_riding(who) \
			or not walkers.is_pose(pose) or pose.size() != 5 or not EchoHoles.near(walkers.spot(pose), slack):
		return "Stand by the funnel in the lava crawl."
	var crawl := walk_area_state(LavaCrawl.ID)
	if not crawl.reachable(crawl.area.spawn_cell).has(crawl.area.world_to_cell(walkers.spot(pose))):
		return "The path is blocked."
	var row: Dictionary = echo_charts.get(who, {})
	# Never reopen an older day's holes if the clock goes back.
	if day != GameClock.get_day_index() or day < row.get("day", 0) or day > EchoHoles.LIMIT:
		return EchoHoles.OTHER_DAY
	if which < 0 or which >= EchoHoles.LEDGES.size() or drawing not in [0, 1, 2, 3] or echo_total >= EchoHoles.LIMIT:
		return "Check the hole and drawing."
	if drawing != EchoHoles.new(world_seed, day, which).right:
		return "That drawing doesn't match."
	var mask: int = row.mask if row.get("day") == day else 0
	if mask & (1 << which):
		return EchoHoles.ALREADY
	mask |= 1 << which
	echo_charts[who] = {"day": day, "mask": mask, "total": row.get("total", 0) + 1, "full": row.get("full", 0) + int(mask == 7)}
	echo_total += 1
	_award_xp("echo_%d" % EchoHoles.LEDGES[which], who)
	echo_changed.emit()
	return ""


func climb_slab(day: int, route: int, moves: String, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var walkers: Node = _walkers()
	var pose: Array = walkers.moon_poses(Shuttle.PHOBOS).get(who, [])
	var trip: Dictionary = shuttle_trips.get(who, {})
	if FarmCommands.guest or place_of(who) != Shuttle.PHOBOS or depth_of(who) != 0 or walkers.is_riding(who) \
			or trip.get("moon") != Shuttle.PHOBOS or trip.get("ends_at", 0.0) <= GameClock.elapsed_days \
			or not walkers.is_pose(pose) \
			or not PracticeSlab.in_reach(walkers.spot(pose)):
		return "Walk over to the slab on Phobos."
	if day != GameClock.get_day_index() or route not in [0, 1]:
		return "New routes are up."
	var row := PracticeSlab.today(slab_climbs.get(who, {}), day)
	var key: String = PracticeSlab.NAMES[route]
	if row[key] != 0:
		return PracticeSlab.ALREADY
	var grade: int = PracticeSlab.route(world_seed, day, route).replay(moves)
	if grade < 0 or slab_total >= PracticeSlab.MAX_COUNT:
		return "Check the route."
	row[key] = grade + 1
	row.total += 1
	row.smooth += int(grade == 2)
	slab_climbs[who] = row
	slab_total += 1
	_award_xp("slab_%d" % grade, who)
	slab_changed.emit()
	return ""


func open_stray_case(day: int, which: int, presses: String, claim: String, player_id: String = "") -> Dictionary:
	var who := _player(player_id)
	var walkers := _walkers()
	var poses: Dictionary = walkers.moon_poses(Shuttle.DEIMOS)
	# A guest's last step may arrive after the send. The prompt keeps the plain reach.
	var slack: float = 0.0 if who == HOST_PLAYER_ID else CoopWalkers.AREA_SLACK_M
	if FarmCommands.guest or (who != HOST_PLAYER_ID and who not in guest_ids.values()) or place_of(who) != Shuttle.DEIMOS \
			or depth_of(who) != 0 or walkers.is_riding(who) \
			or who in CoopBeds.in_bed or not poses.has(who) or not StrayCases.near(walkers.spot(poses[who]), slack):
		return {"ok": false, "reason": "Stand by the trolley on Deimos."}
	var players: Dictionary = stray_cases.get("players", {})
	var row: Dictionary = players.get(who, {})
	var mask := StrayCases.mask(row, day)
	if day != GameClock.get_day_index() or which not in [0, 1] or mask & (1 << which):
		return {"ok": false, "reason": "That case is no longer waiting."}
	var lock := StrayCases.new()
	lock.order = StrayCases.pins(world_seed, day, which)
	var total: int = stray_cases.get("total", 0)
	if not lock.replay(presses, claim) or total >= StrayCases.MAX_COUNT:
		return {"ok": false, "reason": "The lock record didn't match."}
	var opened: int = row.get("opened", 0)
	var inside := StrayCases.inside(world_seed, opened)
	players[who] = {"opened": opened + 1, "clean": int(row.get("clean", 0)) + int(claim == "clean"),
		"day": day, "mask": mask | (1 << which)}
	stray_cases = {"total": total + 1, "players": players}
	_award_xp("stray_" + claim, who)
	stray_cases_changed.emit()
	return {"ok": true, "grade": claim, "inside": inside}


func forage_taken_today() -> Array[String]:
	var ids: Array[String] = []
	var early: bool = Forage.early_dew()
	for id: String in Forage.prune(forage_taken, GameClock.get_day_index()).get("ids", []):
		if early and id.begins_with("dew_"):
			continue
		ids.append(id.trim_prefix("early_"))
	return ids


func forage_night() -> bool:
	return LabExterior.is_night(GameClock.get_hour(), DataManager.get_number(&"day_night", "dawn_hour", 4.5),
		DataManager.get_number(&"day_night", "dusk_hour", 19.5))


func forage_covered(at: Vector2) -> bool:
	var cell := Terrain.cell_at(at)
	return cell in stone_pieces or Vector3i(cell.x, 0, cell.y) in plantings or Structures.covers_cell(cell, structures)


func read_bottle(day: int, slot: int, bay: int, player_id: String = "") -> String:
	return Bottles.claim(self, _player(player_id), day, slot, bay)


func take_flat_stone(slot: int, day: int, player_id: String = "") -> String:
	return Skipping.take(self, _player(player_id), slot, day)


func skip_stone(slot: int, day: int, marker: float, player_id: String = "") -> String:
	return Skipping.toss(self, _player(player_id), slot, day, marker)


func mend_crockery(item: String, day: int, moves: String, grade: int, player_id: String = "") -> Dictionary:
	var who: String = _player(player_id)
	if FarmCommands.guest or who not in players_present() or not Crockery.near(self, who) \
			or day != GameClock.get_day_index() or day < 1 or day > Crockery.MAX_COUNT \
			or day < crockery.get("day", 0) or item not in Crockery.pair(world_seed, day) \
			or Crockery.paid(crockery, who, day).has(item) or grade < 0 or Crockery.replay(item, moves) != grade:
		return {"ok": false, "line": Crockery.REFUSED}
	if crockery.get("day") != day:
		crockery.merge({"day": day, "done": {}}, true)
	crockery.done.get_or_add(who, {})[item] = grade
	var shelf: Array = crockery.get_or_add("shelf", [])
	if item not in shelf:
		shelf.append(item)
	var counts: Dictionary = crockery.get_or_add("counts", {})
	counts[who] = mini(Crockery.MAX_COUNT, counts.get(who, 0) + 1)
	_walk_xp("archaeology", Crockery.PAY[grade], who)
	crockery_changed.emit()
	return {"ok": true, "grade": grade}




func patch_suit(day: int, slot: int, proof: String, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var deck: String = Shuttle.OUTER_MOONS
	var walk: Node = _walkers()
	var pose: Array = walk.moon_poses(deck).get(who, [])
	var reach: float = SuitPatches.REACH + (0.0 if who == local_player_id else CoopWalkers.AREA_SLACK_M)
	if FarmCommands.guest or (who != HOST_PLAYER_ID and who not in guest_ids.values()) or place_of(who) != deck or depth_of(who) != 0 \
			or shuttle_trips.get(who, {}).get("moon") != deck or walk.is_riding(who) or not walk.is_sane(pose) \
			or walk.spot(pose).distance_to(SuitPatches.AT) > reach:
		return "Stand by the suit rail at Frostline."
	if day != GameClock.get_day_index() or day < 0 or day > SuitPatches.LIMIT or slot not in [0, 1]:
		return SuitPatches.WRONG_DAY
	var row: Dictionary = suit_rows.get(who, {})
	if SuitPatches.paid(row, day) & (1 << slot):
		return SuitPatches.ALREADY
	var panel := SuitPatches.panel(world_seed, day, slot)
	var cloth: int = SuitPatches.covered(proof)
	if cloth < 0 or (cloth & panel.holes) != panel.holes:
		return "Cover every hole with separate patches."
	var grade := SuitPatches.grade(proof.length() / 4 - panel.fewest)
	if suits_mended >= SuitPatches.LIMIT or (not suit_rows.has(who) and suit_rows.size() >= MAX_KNOWN_GUESTS + 1):
		return "The sewing book is full."
	suit_rows[who] = SuitPatches.record(row, day, slot, grade == "neat")
	suits_mended += 1
	_award_xp("suit_" + grade, who)
	suits_changed.emit()
	return ""




func dig_survey_nail(slot: int, day: int, player_id: String = "") -> String:
	return SurveyNails.dig(self, slot, day, _player(player_id))


## The client names a slot. Only the host looks up its position and reward.
func take_forage(find_id: String, layout_day: int, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var day: int = GameClock.get_day_index()
	if FarmCommands.guest or place_of(who) != ZonePresence.FARM or not _walkers().is_out_on_farm(who):
		return "Walk over to pick it up."
	if day != layout_day:
		return "The ground has changed."
	var taken: Array[String] = forage_taken_today()
	if find_id in taken:
		return "Someone already picked it up."
	var layout: Dictionary = Forage.current(world_seed)
	var find: Dictionary = ZoneDepth.find_in(layout, find_id)
	if find.is_empty() or not Forage.available(find.kind, shopping_lists):
		return "There is nothing there."
	var spec: Dictionary = Forage.KINDS[find.kind]
	if find.kind == "dew" and Forage.dew_morning() < 0:
		return "The dew has dried." if GameClock.get_hour() >= GameClock.DAY_START_HOUR else "No dew yet."
	if spec.night and not forage_night():
		return spec.get("gone", "The frost has melted.")
	if forage_covered(find.at):
		return "It is covered up."
	if find_id in Forage.TRAIL and find_id != Forage.next_track(self, layout.finds, taken):
		return "Follow the paw prints first."
	if ClaimCase.foot_of(self, who).distance_to(find.at) > Forage.REACH_M:
		return "Walk a little closer."
	var good: String = Forage.good(find.kind)
	var full: String = TradeRules.room_problem(self, good, spec.count)
	if full != "":
		return full
	# Keep both mornings in the book if the farm was awake for both.
	if Forage.early_dew():
		taken.assign(Forage.prune(forage_taken, day).get("ids", []))
		if find.kind == "dew":
			find_id = "early_" + find_id
	# Close any covered gaps only after a successful pickup. Skipped prints pay nothing.
	if find_id in Forage.TRAIL:
		for id: String in Forage.TRAIL:
			if id == find_id:
				break
			if id not in taken:
				taken.append(id)
	taken.append(find_id)
	forage_taken = {"day": day, "ids": taken}
	if find.kind == "list":
		shopping_lists.append(Forage.next_list(world_seed, shopping_lists))
		if shopping_lists.size() == Forage.LIST_COUNT:
			decor_found[Forage.FRIDGE] = int(decor_found.get(Forage.FRIDGE, 0)) + 1
			house_changed.emit()
	elif good != "":
		TradeRules._add(self, good, spec.count)
	_award_xp("forage_" + find.kind, who)
	if good != "":
		TradeRules._announce(self, good)
	forage_changed.emit()
	return ""


func gnat_jar(day: int, slot: int, player_id: String) -> String:
	return Gnats.hold(self, player_id, day, slot)

func let_gnats_go(day: int, mask: int, player_id: String) -> String:
	return Gnats.release(self, player_id, day, mask)

func return_jar(who: String) -> void:
	if gnat_jars.erase(who):
		gnats_changed.emit()

func start_kite(id: String, player_id: String) -> String:
	if Kites.storm(self):
		return Kites.DUST
	if not Kites.allowed(self, player_id) or not Kites.owned(self, player_id, id) or kite_air.has(player_id):
		return "Pick one kite at the rack."
	var dusk: float = DataManager.get_number(&"day_night", "dusk_hour", 19.5)
	var twilight: float = DataManager.get_number(&"day_night", "twilight_hours", 0.75)
	kite_air[player_id] = {"id": id, "start": Time.get_ticks_msec(), "day": GameClock.get_day_index(),
		"wind": Kites.current(world_seed), "dusk": absf(GameClock.get_hour() - dusk) <= twilight, "side": 0, "height": 0}
	kites_changed.emit()
	return ""

func steer_kite(side: int, height: int, player_id: String) -> String:
	if not Kites.allowed(self, player_id) or not kite_air.has(player_id) or side < -100 or side > 100 or height < 0:
		return "Keep the line by the rack."
	var air: Dictionary = kite_air[player_id]
	var elapsed: float = (Time.get_ticks_msec() - air.start) * 0.001
	air.side = side
	air.height = mini(height, roundi(Kites.TOP[air.wind] * minf(1.0, elapsed / Kites.CLIMB)))
	kites_changed.emit()
	return ""

func stop_kite(player_id: String) -> String:
	if FarmCommands.guest or not kite_air.erase(player_id):
		return "No kite up."
	kites_changed.emit()
	return ""

func land_kite(high: int, player_id: String) -> String:
	var air: Dictionary = kite_air.get(player_id, {})
	if high < 0 or air.is_empty() or not Kites.allowed(self, player_id) or Time.get_ticks_msec() - air.start < Kites.SECONDS * 1000:
		return "Finish a flight at the rack first."
	var line: String = Kites.settle(self, player_id, air, mini(high, Kites.TOP[air.wind]))
	kites_changed.emit()
	return line

func _on_moon_trip(who: String) -> bool:
	return place_of(who) == MoonDepth.ZONE and str(shuttle_trips.get(who, {}).get("moon", "")) == MoonDepth.ZONE


## Host: a find at a moon depth. Refused for a guest, away from the depths, a stale or unknown
## find, one already taken or a spent suit (dose at the limit or the cold out). Slick ice without
## cleats slides the climb back first: the clock moves on.
func take_moon_find(find_id: String, layout_day: int, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var depth: int = depth_of(who)
	if FarmCommands.guest or not _on_moon_trip(who) or depth < 1:
		return Shuttle.text("moon_find_wrong")
	var day: int = GameClock.get_day_index()
	if layout_day != day:
		return Shuttle.text("moon_find_stale")
	var find: Dictionary = ZoneDepth.find_in(MoonDepth.layout(world_seed, depth, day), find_id)
	if find.is_empty():
		return Shuttle.text("moon_find_missing")
	if find_id in moon_finds_taken_today():
		return Shuttle.text("moon_find_taken")
	if DoseRules.is_spent(dose_of(who)):
		return MoonDepth.dose_out_reply()
	if ZoneExposure.is_out(MoonDepth.ZONE, cold_of(who)):
		return MoonDepth.cold_out_reply()
	if MoonDepth.slides(bool(find.get("slick", false)), has_gear(BeltHazards.ICE_CLEATS, who)):
		GameClock.advance(float(MoonDepth.slide_cost_min()) / (24.0 * 60.0))
		return Shuttle.text("moon_find_slid") % SP811.integer(MoonDepth.slide_cost_min())
	moon_finds_taken = PhobosDepth.with_taken(moon_finds_taken, day, find_id)
	add_credits(MoonDepth.reward_credits(depth))
	_count_quest_action(who, FIND_PREFIX + MoonDepth.ZONE + ":" + str(find.get("kind", "")))
	if MoonDepth.is_deep_core(find, depth):
		_award_xp("take_moon_core", who)  # counts for "Core for the Lab"
	_prospect_xp(who, ProspectRules.find_activity(MoonDepth.ZONE, str(find.get("kind", "")), false, MoonDepth.is_deep_core(find, depth), skill_level("prospecting", who)), find_id)
	moon_finds_changed.emit()
	return ""


func moon_finds_taken_today() -> Array[String]:
	return PhobosDepth.taken_today(moon_finds_taken, GameClock.get_day_index())


func take_belt_find(find_id: String, layout_day: int, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var depth: int = depth_of(who)
	if FarmCommands.guest or not _on_belt_trip(who) or depth < 1:
		return Shuttle.text("belt_claim_wrong")
	var day: int = GameClock.get_day_index()
	if layout_day != day:
		return Shuttle.text("belt_claim_stale")
	var belt_find: Dictionary = ZoneDepth.find_in(BeltDepth.layout(world_seed, depth, day), find_id)
	if belt_find.is_empty():
		return Shuttle.text("belt_claim_missing")
	if find_id in belt_finds_taken_today():
		return Shuttle.text("belt_claim_taken")
	if BeltDepth.air_is_out(cold_of(who)):
		return BeltDepth.air_out_reply()
	belt_finds_taken = PhobosDepth.with_taken(belt_finds_taken, day, find_id)
	add_credits(BeltDepth.reward_credits(depth))
	_count_quest_action(who, FIND_PREFIX + BeltDepth.ZONE + ":" + str(belt_find.get("kind", "")))
	_prospect_xp(who, ProspectRules.find_activity(BeltDepth.ZONE, str(belt_find.get("kind", "")), false, false, skill_level("prospecting", who)), find_id)
	belt_finds_changed.emit()
	return ""


## The latest day a save may name as the can's last catch [PLACEHOLDER: far past any real clock].
const BELT_SPIDER_DAY_MAX: int = 1000000


## Host: the player lifts the day's spider from the belt's sealed can. `player_id` comes from the
## connection (FarmCommands). The player must be at the can (the belt hub: on a belt trip, not in a
## claim; the walker's reach is checked on their screen, as for the shop). One a day for the farm:
## `belt_spider_day` is saved and synced, so a reload or a second player cannot take another.
## The Drifter goes into a dome habitat through catch_species like any caught animal; once the
## farm holds it the can has no new one to give and the day is not spent.
func catch_belt_spider(player_id: String = "") -> String:
	var who: String = _player(player_id)
	if FarmCommands.guest or not _on_belt_trip(who) or depth_of(who) != 0:
		return Shuttle.text("belt_can_wrong")
	if belt_spider_day == GameClock.get_day_index():
		return Shuttle.text("belt_can_taken")
	if is_caught(String(BELT_MORPH)):
		return Shuttle.text("belt_can_kept")
	if not catch_species(String(BELT_MORPH)):
		return Shuttle.text("belt_can_wrong")
	belt_spider_day = GameClock.get_day_index()
	enclosure_origins[String(BELT_MORPH)] = BELT_ORIGIN
	_count_quest_action(who, FIND_PREFIX + BeltDepth.ZONE + ":" + String(BELT_MORPH))
	# catch_species announced the tank before its origin was written: tell the dome again.
	enclosures_changed.emit()
	belt_spider_changed.emit()
	return ""


## Whether the player is at the lowest moon depth on a moon trip, where the prestige finds lie.
func _at_prestige_depth(who: String) -> bool:
	return not FarmCommands.guest and _on_moon_trip(who) and depth_of(who) == MoonDepth.MAX_DEPTH


## Host: the player lifts the prestige spider (a Frostline Ember-Knee) at the lowest moon depth. Refused
## for a guest, anywhere else, a spent suit, or when the farm already holds it (`enclosures` is keyed by
## species id, so it can never be held twice and a refused take changes nothing). It goes into a dome
## habitat through catch_species like any caught animal.
func take_prestige_spider(player_id: String = "") -> String:
	var who: String = _player(player_id)
	if not _at_prestige_depth(who):
		return Shuttle.text("prestige_wrong")
	if is_caught(String(PRESTIGE_MORPH)):
		return Shuttle.text("prestige_spider_kept")
	if DoseRules.is_spent(dose_of(who)):
		return MoonDepth.dose_out_reply()
	if ZoneExposure.is_out(MoonDepth.ZONE, cold_of(who)):
		return MoonDepth.cold_out_reply()
	if not catch_species(String(PRESTIGE_MORPH)):
		return Shuttle.text("prestige_wrong")
	enclosure_origins[String(PRESTIGE_MORPH)] = PRESTIGE_ORIGIN
	_count_quest_action(who, FIND_PREFIX + MoonDepth.ZONE + ":" + String(PRESTIGE_MORPH))
	# catch_species announced the tank before its origin was written: tell the dome again.
	enclosures_changed.emit()
	return ""


## Host: the player lifts the water triple-point cell at the lowest moon depth. Same refusals as the
## spider; the farm owns it once (`prestige_cell_owned`, saved and synced).
func take_prestige_cell(player_id: String = "") -> String:
	var who: String = _player(player_id)
	if not _at_prestige_depth(who):
		return Shuttle.text("prestige_wrong")
	if prestige_cell_owned:
		return Shuttle.text("prestige_cell_kept")
	if DoseRules.is_spent(dose_of(who)):
		return MoonDepth.dose_out_reply()
	if ZoneExposure.is_out(MoonDepth.ZONE, cold_of(who)):
		return MoonDepth.cold_out_reply()
	prestige_cell_owned = true
	_count_quest_action(who, FIND_PREFIX + MoonDepth.ZONE + ":prestige_cell")
	prestige_changed.emit()
	return ""


func belt_finds_taken_today() -> Array[String]:
	return PhobosDepth.taken_today(belt_finds_taken, GameClock.get_day_index())


## Real time in ms for the miss throttle. A test overrides `belt_clock` to step it.
var belt_clock: Callable = Callable()


func _now_ms() -> int:
	return int(belt_clock.call()) if belt_clock.is_valid() else Time.get_ticks_msec()


## Movement is local. The host accepts a miss only from a traveller in a claim
## and determines the clock cost from their current depth.
func miss_belt_catch(player_id: String = "") -> String:
	var who: String = _player(player_id)
	var depth: int = depth_of(who)
	if FarmCommands.guest or not _on_belt_trip(who) or depth < 1:
		return Shuttle.text("belt_claim_wrong")
	var now_ms: int = _now_ms()
	if _belt_miss_at.has(who) and now_ms - int(_belt_miss_at[who]) < BELT_MISS_GAP_MS:
		return Shuttle.text("belt_claim_miss_wait")
	_belt_miss_at[who] = now_ms
	GameClock.advance(float(BeltHazards.miss_cost_min(depth, has_gear(BeltHazards.ANCHOR_LINE, who))) / (24.0 * 60.0))
	# A miss lets go of a chunk of ore unless the suit clip holds it (host decides, not the client).
	if not has_gear(BeltHazards.SUIT_CLIP, who) and crystal_ore >= 1 \
			and not BeltHazards.is_full(floaters_today, GameClock.get_day_index()):
		drop_item("crystal_ore", who)
	return ""


# --- Belt hazards and gear (slice 52) ------------------------------------------

## The zone gear `player_id` owns, in the order the shop lists it. It lives in the player's loadout
## entry ("gear"), so a save from before the shop has none.
func gear_of(player_id: String = "") -> Array[String]:
	var kept: Variant = player_loadouts.get(_player(player_id), {})
	var listed: Variant = (kept as Dictionary).get("gear", []) if kept is Dictionary else []
	var out: Array[String] = []
	if listed is Array:
		for id: String in Loadout.all_gear_ids():
			if id in (listed as Array):
				out.append(id)
	return out


func has_gear(gear_id: String, player_id: String = "") -> bool:
	return gear_id in gear_of(player_id)


## What the shielded bag leaves of a fold's wear for `player_id` (DoseRules.wear_from's bag_factor):
## 1.0 without the bag. A debris knock is stopped outright by it (_debris_hit).
func bag_factor(player_id: String = "") -> float:
	return DoseRules.SHIELDED_BAG_FACTOR if has_gear(BeltHazards.SHIELDED_BAG, player_id) else 1.0


## Host: buys one piece of zone gear at the belt outpost's shop, for the player who asks, from the
## shared wallet. Refused away from the outpost, for an unknown or owned piece or a short wallet.
func buy_zone_gear(gear_id: String, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var at_hub: bool = (_on_belt_trip(who) or _on_moon_trip(who)) and depth_of(who) == 0
	if FarmCommands.guest or not at_hub:
		return Shuttle.text("belt_gear_wrong")
	# The belt outpost sells the belt's gear; the moon base sells the bag and the cleats.
	var sold: Array[String] = []
	if _on_belt_trip(who):
		sold.assign(Loadout.GEAR_IDS)
	else:
		sold.assign([BeltHazards.SHIELDED_BAG, BeltHazards.ICE_CLEATS])
	if not gear_id in sold:
		return Shuttle.text("belt_gear_unknown")
	if has_gear(gear_id, who):
		return Shuttle.text("belt_gear_owned")
	if not player_loadouts.has(who) and player_loadouts.size() > MAX_KNOWN_GUESTS:
		return "The farm knows too many players."
	var cost: int = BeltHazards.price(gear_id)
	if credits < cost:
		return Shuttle.text("belt_gear_short")
	add_credits(-cost)
	var entry: Dictionary = { "name": "", "parts": {} }
	var prev: Variant = player_loadouts.get(who, {})
	if prev is Dictionary and not (prev as Dictionary).is_empty():
		entry = (prev as Dictionary).duplicate(true)
	var owned: Array[String] = gear_of(who)
	owned.append(gear_id)
	entry["gear"] = owned
	player_loadouts[who] = entry
	loadouts_changed.emit()
	post_phone(Shuttle.text("belt_gear_bought") % [BeltHazards.gear_name(gear_id), SP811.integer(cost)])
	return ""


# --- Finishes for the tractor and the suit (FinishLook) -------------------------

## The finishes `player_id` owns, in the order they are sold. They live in the player's loadout
## record, so a save from before them has none. One this game doesn't know is not listed.
func finishes_of(player_id: String = "") -> Array[String]:
	var kept: Variant = player_loadouts.get(_player(player_id), {})
	var listed: Variant = (kept as Dictionary).get(FinishLook.OWNED_KEY, []) if kept is Dictionary else []
	var out: Array[String] = []
	if listed is Array:
		for one: Dictionary in FinishLook.all():
			if str(one["id"]) in (listed as Array):
				out.append(str(one["id"]))
	return out


## The finish `player_id` has on their tractor or suit (FinishLook.KINDS), FinishLook.PLAIN for none.
func finish_worn(kind: StringName, player_id: String = "") -> String:
	var kept: Variant = player_loadouts.get(_player(player_id), {})
	var worn: String = str((kept as Dictionary).get(FinishLook.WORN_KEYS[kind], "")) if kept is Dictionary else ""
	return worn if worn != "" and FinishLook.kind_of(worn) == kind and worn in finishes_of(player_id) else FinishLook.PLAIN[kind]


## Host: buys a finish for the player who asks, from the farm's wallet. It is theirs for good, and
## putting it on is a step of its own. Allowed anywhere, like the rest of the picker.
func buy_finish(finish_id: String, player_id: String = "") -> String:
	var who: String = _player(player_id)
	if FinishLook.entry(finish_id).is_empty():
		return FinishLook.UNKNOWN_TEXT
	if finish_id in finishes_of(who):
		return FinishLook.OWNED_TEXT
	if not player_loadouts.has(who) and player_loadouts.size() > MAX_KNOWN_GUESTS:
		return "The farm knows too many players."
	var cost: int = FinishLook.price(finish_id)
	var title: String = FinishLook.shown_name(finish_id)
	if credits < cost:
		return FinishLook.SHORT_TEXT % [title, SP811.integer(cost), SP811.integer(credits)]
	add_credits(-cost)
	var entry: Dictionary = _loadout_record(who)
	var owned: Array = (entry.get(FinishLook.OWNED_KEY, []) as Array).duplicate()
	owned.append(finish_id)
	entry[FinishLook.OWNED_KEY] = owned
	player_loadouts[who] = entry
	loadouts_changed.emit()
	post_phone(FinishLook.BOUGHT_TEXT % [Loadout.shown_name(str(loadout_of(who)["name"])), title, FinishLook.kind_of(finish_id), SP811.integer(cost)])
	return ""


## Host: puts on a finish the player owns, or takes one off again (FinishLook.PLAIN). Free.
func wear_finish(finish_id: String, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var kind: StringName = FinishLook.kind_of(finish_id)
	if kind == &"":
		return FinishLook.UNKNOWN_TEXT
	var plain: bool = finish_id == FinishLook.PLAIN[kind]
	if not plain and not finish_id in finishes_of(who):
		return FinishLook.NOT_OWNED_TEXT
	if finish_worn(kind, who) == finish_id:
		return ""
	var entry: Dictionary = _loadout_record(who)
	if plain:
		entry.erase(FinishLook.WORN_KEYS[kind])
	else:
		entry[FinishLook.WORN_KEYS[kind]] = finish_id
	player_loadouts[who] = entry
	loadouts_changed.emit()
	return ""


## A copy of a player's record to change, or a new one.
func _loadout_record(player_id: String) -> Dictionary:
	var kept: Variant = player_loadouts.get(player_id, {})
	return (kept as Dictionary).duplicate(true) if kept is Dictionary and not (kept as Dictionary).is_empty() else { "name": "", "parts": {} }


## Carries a player's finishes into a record made anew, those this game doesn't know too.
func _keep_finishes(entry: Dictionary, player_id: String) -> void:
	var kept: Variant = player_loadouts.get(player_id, {})
	if kept is Dictionary:
		for key: String in [FinishLook.OWNED_KEY] + FinishLook.WORN_KEYS.values():
			if (kept as Dictionary).has(key):
				entry[key] = kept[key]


func _carried_count(item_id: String) -> int:
	return crystal_ore if item_id == "crystal_ore" else 0


func _set_carried(item_id: String, count: int) -> void:
	if item_id == "crystal_ore":
		crystal_ore = maxi(count, 0)
		ore_changed.emit(crystal_ore)


## The kit drifting in the claims today, oldest first (copies).
func floaters_now() -> Array[Dictionary]:
	return BeltHazards.today(floaters_today, GameClock.get_day_index())


## Host: lets one of a stack go in a claim. It floats to rest beside one of today's grips (a place
## the host picks, so a guest cannot choose where) until it is fetched or 06:00 takes it. A suit
## clip holds it fast and quest items and gauge blocks are never let go.
func drop_item(item_id: String, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var depth: int = depth_of(who)
	if FarmCommands.guest or not _on_belt_trip(who) or depth < 1:
		return Shuttle.text("belt_claim_wrong")
	if BeltHazards.never_floats(item_id):
		return Shuttle.text("belt_float_exempt")
	if not item_id in BeltHazards.DROPPABLE:
		return Shuttle.text("belt_float_unknown")
	if has_gear(BeltHazards.SUIT_CLIP, who):
		return Shuttle.text("belt_float_clipped")
	if _carried_count(item_id) < 1:
		return Shuttle.text("belt_float_none")
	var day: int = GameClock.get_day_index()
	if BeltHazards.is_full(floaters_today, day):
		return Shuttle.text("belt_float_full")
	var serial: int = int(BeltHazards.prune(floaters_today, day).get("next", 0))
	var holds: Array = BeltDepth.layout(world_seed, depth, day)["holds"]
	var made: Array = BeltHazards.with_floater(floaters_today, day, depth, item_id, BeltHazards.rest_position(holds, depth, serial))
	floaters_today = made[0]
	_set_carried(item_id, _carried_count(item_id) - 1)
	floaters_changed.emit()
	return ""


## Host: picks a floater up in the claim it floats in. The stack goes back where it came from.
func fetch_floater(floater_id: String, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var depth: int = depth_of(who)
	if FarmCommands.guest or not _on_belt_trip(who) or depth < 1:
		return Shuttle.text("belt_claim_wrong")
	var day: int = GameClock.get_day_index()
	var floater: Dictionary = BeltHazards.find(floaters_today, day, floater_id)
	if floater.is_empty():
		return Shuttle.text("belt_float_missing")
	if int(floater["depth"]) != depth:
		return Shuttle.text("belt_float_far")
	if BeltDepth.air_is_out(cold_of(who)):
		return BeltDepth.air_out_reply()
	var item_id: String = str(floater["item"])
	floaters_today = BeltHazards.without(floaters_today, day, floater_id)
	_set_carried(item_id, _carried_count(item_id) + 1)
	floaters_changed.emit()
	return ""


## Host: judges the debris passes that crossed the claims in the last `delta_days`. Each player who
## was in a claim (by the place they last reported) is hit once by each pass at their claim; the
## pass itself is BeltHazards, a function of the clock. Nothing a guest sends is read here.
func _judge_debris(delta_days: float) -> void:
	if FarmCommands.guest or delta_days <= 0.0:
		return
	var now: float = GameClock.elapsed_days
	var changed: bool = false
	for who: String in player_places.keys():
		var depth: int = depth_of(who)
		if depth < 1 or depth > BeltDepth.MAX_DEPTH or not _on_belt_trip(who):
			continue
		var seen: Dictionary = _debris_judged.get(who, {})
		var last: int = seen.get(depth, -1)
		for index: int in BeltHazards.passes_between(depth, now - delta_days, now):
			if index > last:
				last = index
				seen[depth] = index
				_debris_judged[who] = seen
				changed = true
				_debris_hit(who, depth, index)
	if changed:
		debris_judged_changed.emit()


## Host: one pass strikes `who`'s pack. The shielded bag stops it; otherwise one instrument they
## carry that is in service drifts by a share of its MPE (wear shows at the bench).
func _debris_hit(who: String, depth: int, index: int) -> void:
	if has_gear(BeltHazards.SHIELDED_BAG, who):
		return
	for id: String in BeltHazards.knock_order(who, depth, index):
		if is_in_service(id):
			(sensors[id] as DriftingSensor).add_wear(BeltHazards.KNOCK_WEAR_MPE)
			post_phone(Shuttle.text("belt_debris_hit") % instrument_name(id, true))
			return


## Host: repairs the tether station at the last claim, for the credits and crystal ore it costs. It
## stands where a lift would, so the same record (lifts_repaired) keeps it and the lift is not here.
## Host: the Outer Moons' depth 3 lift, repaired for good for the whole farm. Standing at depth 3 of a
## moon trip; the shared wallet and stock hold the cost (MoonDepth.lift_cost). It is half of the gate
## to depths 5 and 6 (MoonDepth.deep_gate_problem).
func _repair_moon_lift(who: String) -> String:
	if FarmCommands.guest or not _on_moon_trip(who) or depth_of(who) != MoonDepth.LIFT_DEPTH:
		return Shuttle.text("moon_lift_wrong")
	if is_lift_repaired(MoonDepth.ZONE, MoonDepth.LIFT_DEPTH):
		return Shuttle.text("moon_lift_repaired")
	var cost: Vector2i = MoonDepth.lift_cost()
	if credits < cost.x or crystal_ore < cost.y:
		return Shuttle.text("moon_lift_short") % [SP811.integer(cost.x), SP811.integer(cost.y)]
	add_credits(-cost.x)
	crystal_ore -= cost.y
	ore_changed.emit(crystal_ore)
	lifts_repaired[MoonDepth.ZONE] = [MoonDepth.LIFT_DEPTH]
	lifts_changed.emit()
	post_phone(Shuttle.text("moon_lift_done"))
	return ""


func _repair_belt_station(who: String) -> String:
	if FarmCommands.guest or not _on_belt_trip(who) or depth_of(who) != BeltHazards.STATION_DEPTH:
		return Shuttle.text("belt_station_wrong")
	if is_lift_repaired(BeltDepth.ZONE, BeltHazards.STATION_DEPTH):
		return Shuttle.text("belt_station_repaired")
	var cost: Vector2i = BeltHazards.station_cost()
	if credits < cost.x or crystal_ore < cost.y:
		return Shuttle.text("belt_station_short") % [SP811.integer(cost.x), SP811.integer(cost.y)]
	add_credits(-cost.x)
	crystal_ore -= cost.y
	ore_changed.emit(crystal_ore)
	lifts_repaired[BeltDepth.ZONE] = [BeltHazards.STATION_DEPTH]
	lifts_changed.emit()
	post_phone(Shuttle.text("belt_station_done"))
	return ""


# --- The Maybe (slice 376) ----------------------------------------------------

func maybe_reach_problem(player_id: String = "") -> String:
	var who: String = _player(player_id)
	if who == MANAGER_ID or robots.has(who) or not _walkers().is_in_area(who, MaybeCase.AREA):
		return MaybeCase.WALK_IN
	return ""


# --- Downstream (slice 391) ---------------------------------------------------

## Rick is talked to face to face by the pump house, on foot or in a rover.
func rill_reach_problem(player_id: String = "") -> String:
	var who: String = _player(player_id)
	if who == MANAGER_ID or robots.has(who):
		return DownstreamCase.line("players_only")
	var at: Variant = standing_at(who)
	if not at is Vector3 or Vector2(at.x, at.z).distance_to(DownstreamCase.RILL_AT) > DownstreamCase.TALK_M:
		return DownstreamCase.line("too_far")
	return ""


func downstream_talk(beat: String, player_id: String = "") -> String:
	return DownstreamCase.tell(self, beat, _player(player_id))


func downstream_water(dest: String, player_id: String = "") -> String:
	return DownstreamCase.choose_water(self, dest, _player(player_id))


func downstream_old_one(choice: String, player_id: String = "") -> String:
	return DownstreamCase.choose_ending(self, choice, _player(player_id))


# --- Pucker Lake (slice 481) --------------------------------------------------

## Odile is talked to face to face at her chair by Pucker Lake, on foot or in a rover.
func pucker_reach_problem(player_id: String = "") -> String:
	var who: String = _player(player_id)
	if who == MANAGER_ID or robots.has(who):
		return PuckerCase.line("players_only")
	var at: Variant = standing_at(who)
	if not at is Vector3 or Vector2(at.x, at.z).distance_to(PuckerCase.ODILE_AT) > PuckerCase.TALK_M:
		return PuckerCase.line("too_far")
	return ""


func pucker_do(job: String, value: String = "", player_id: String = "") -> String:
	return PuckerCase.do_job(self, job, value, _player(player_id))


# --- What the Hygrometer Said: Greenhouse Four --------------------------------------

## Host: its quest may be offered or move on at once.
func hygro_quests() -> void:
	if FarmCommands.guest or hygro_stage == "":
		return
	if QuestEngine.update(self, players_present(), true, {}, HygrometerCase.QUESTS):
		quests_changed.emit()


func hygro_open(player_id: String = "") -> Dictionary:
	return HygrometerCase.open(self, _player(player_id))


func hygro_clue(id: String, player_id: String = "") -> Dictionary:
	return HygrometerCase.clue(self, _player(player_id), id)


func hygro_check(point: String, player_id: String = "") -> Dictionary:
	return HygrometerCase.check(self, _player(player_id), point)


func hygro_tie(answer: String, player_id: String = "") -> Dictionary:
	return HygrometerCase.tie(self, _player(player_id), answer)


func hygro_fix(way: String, player_id: String = "") -> Dictionary:
	return HygrometerCase.fix(self, _player(player_id), way)


func hygro_cause(answer: String, player_id: String = "") -> Dictionary:
	return HygrometerCase.name_cause(self, _player(player_id), answer)


func hygro_catch(answer: String, player_id: String = "") -> Dictionary:
	return HygrometerCase.catch_it(self, _player(player_id), answer)


# --- Orin's five survey pins (slice 406) ----------------------------------------

func survey_sight(player_id: String = "") -> Dictionary:
	return SurveyCase.sight(self, _player(player_id))


func survey_look(player_id: String = "") -> Dictionary:
	return SurveyCase.look(self, _player(player_id))


func survey_leave_out(pin: int, out: bool, player_id: String = "") -> Dictionary:
	return SurveyCase.leave_out(self, pin, out, _player(player_id))


func survey_answer(kind: String, player_id: String = "") -> Dictionary:
	return SurveyCase.answer(self, kind, _player(player_id))


func survey_dig(player_id: String = "") -> Dictionary:
	return SurveyCase.dig(self, _player(player_id))


# --- The Quills' ship and its clock (slice 408) ---------------------------------

func second_meet(crew: String, player_id: String = "") -> Dictionary:
	return SecondCase.meet(self, crew, _player(player_id))


func second_ask(what: String, player_id: String = "") -> Dictionary:
	return SecondCase.ask(self, what, _player(player_id))


func second_answer(pick: String, player_id: String = "") -> Dictionary:
	return SecondCase.answer(self, pick, _player(player_id))


# --- Breakfast at Sunset (slice 472) -------------------------------------------

func breakfast_talk(stage: String, player_id: String = "") -> String:
	return BreakfastCase.talk(self, stage, _player(player_id))


func breakfast_read(stage: String, player_id: String = "") -> Dictionary:
	return BreakfastCase.read_signal(self, stage, _player(player_id))


func breakfast_answer(short_s: float, gain_s: float, player_id: String = "") -> Dictionary:
	return BreakfastCase.answer(self, short_s, gain_s, _player(player_id))


func star_picture(picture_id: String, player_id: String = "") -> String:
	return StarPictures.report(self, _player(player_id), picture_id)


# --- Captain Quill's star scope (slice 453) -------------------------------------

func star_borrow(player_id: String = "") -> Dictionary:
	return StarCase.borrow(self, _player(player_id))


func star_sight(side: String, player_id: String = "") -> Dictionary:
	return StarCase.sight(self, side, _player(player_id))


func star_answer(pick: String, player_id: String = "") -> Dictionary:
	return StarCase.answer(self, pick, _player(player_id))


# --- The Quills' ping set and Nana Bea's pod (slice 455) ------------------------

func ping_borrow(player_id: String = "") -> Dictionary:
	return PingCase.borrow(self, _player(player_id))


## `slot`: PingCase.NEXT for a new post, or which one to move.
func ping_post(slot: int, player_id: String = "") -> Dictionary:
	return PingCase.post(self, slot, _player(player_id))


func ping_knob(delay_us: float, player_id: String = "") -> Dictionary:
	return PingCase.knob(self, delay_us, _player(player_id))


func ping_mark(x: float, z: float, player_id: String = "") -> Dictionary:
	return PingCase.mark(self, x, z, _player(player_id))


func ping_look(player_id: String = "") -> Dictionary:
	return PingCase.look(self, _player(player_id))


func ping_note(player_id: String = "") -> Dictionary:
	return PingCase.note(self, _player(player_id))


# --- The Kindest Liar (slice 456) ---------------------------------------------------

func liar_take(player_id: String = "") -> Dictionary:
	return LiarCase.take(self, _player(player_id))


## `lines`: how many of the page's lines hold the stud.
func liar_count(lines: int, player_id: String = "") -> Dictionary:
	return LiarCase.say_count(self, lines, _player(player_id))


func liar_read(player_id: String = "") -> Dictionary:
	return LiarCase.take_reading(self, _player(player_id))


## `times`: how many times too small the log's give or takes are.
func liar_factor(times: float, player_id: String = "") -> Dictionary:
	return LiarCase.say_times(self, times, _player(player_id))


func liar_ask(player_id: String = "") -> Dictionary:
	return LiarCase.ask(self, _player(player_id))


## `pick`: one of LiarCase.CHOICES.
func liar_choose(pick: String, player_id: String = "") -> Dictionary:
	return LiarCase.choose(self, pick, _player(player_id))


# --- Nana at Large (slice 460) ------------------------------------------------------

## Each is checked by NanaCase on the host: who, where they stand, which step, and every value.
func nana_call(player_id: String = "") -> Dictionary:
	return NanaCase.call_her(self, _player(player_id))


## `pick`: one of NanaCase.ROADS.
func nana_choose(pick: String, player_id: String = "") -> Dictionary:
	return NanaCase.choose(self, pick, _player(player_id))


func nana_listen(player_id: String = "") -> Dictionary:
	return NanaCase.listen(self, _player(player_id))


func nana_fix(player_id: String = "") -> Dictionary:
	return NanaCase.call_fix(self, _player(player_id))


## Whole meters: how far past the quick fix to aim, and how wide a circle to draw.
func nana_aim(ahead_m: int, give_m: int, player_id: String = "") -> Dictionary:
	return NanaCase.aim(self, ahead_m, give_m, _player(player_id))


func nana_look(player_id: String = "") -> Dictionary:
	return NanaCase.look(self, _player(player_id))


func pick_sock(place: int, player_id: String = "") -> String:
	return AiringCupboard.collect(self, _player(player_id), place)


## Into the Airing Cupboard by the camp's crack (slice 606). Checked by AiringCupboard on the host.
func cupboard_enter(player_id: String = "") -> Dictionary:
	return AiringCupboard.enter(self, _player(player_id))


func white_walk_enter(player_id: String = "") -> Dictionary:
	return WhiteWalk.enter(self, _player(player_id))


## The Society's rover to a standing stone (slice 565). Checked by UmbraStone on the host.
func umbra_ride(post: int, player_id: String = "") -> Dictionary:
	return UmbraStone.enter(self, _player(player_id), post)


func nought_enter(player_id: String = "") -> Dictionary:
	return NumberNought.enter(self, _player(player_id))


# --- The Singing Cave (slice 462) ---------------------------------------------------

## Each is checked by EchoCase on the host: who, where they stand, which step, and every value.
func echo_enter(player_id: String = "") -> Dictionary:
	return EchoCase.enter(self, _player(player_id))


func echo_listen(stone: int, player_id: String = "") -> Dictionary:
	return EchoCase.listen(self, stone, _player(player_id))


## `peak`: which ping to believe, or EchoCase.TOO_FAR for none of them.
func echo_mark(stone: int, peak: int, player_id: String = "") -> Dictionary:
	return EchoCase.mark(self, stone, peak, _player(player_id))


func echo_look(nook: int, player_id: String = "") -> Dictionary:
	return EchoCase.look(self, nook, _player(player_id))


func echo_tea(player_id: String = "") -> Dictionary:
	return EchoCase.tea(self, _player(player_id))


func echo_home(player_id: String = "") -> Dictionary:
	return EchoCase.home(self, _player(player_id))


# --- Somewhere to Be (slice 473) -------------------------------------------------

func somewhere_talk(player_id: String = "") -> Dictionary:
	return SomewhereCase.talk(self, _player(player_id))


func somewhere_collect(part: String, player_id: String = "") -> Dictionary:
	return SomewhereCase.collect(self, part, _player(player_id))


func somewhere_total(value: float, player_id: String = "") -> Dictionary:
	return SomewhereCase.say_total(self, value, _player(player_id))


func somewhere_improve(part: String, player_id: String = "") -> Dictionary:
	return SomewhereCase.improve(self, part, _player(player_id))


func somewhere_stone(player_id: String = "") -> Dictionary:
	return SomewhereCase.set_stone(self, _player(player_id))


func somewhere_choose(pick: String, player_id: String = "") -> Dictionary:
	return SomewhereCase.choose(self, pick, _player(player_id))


# --- R-1 Reads Light: the colony's old standards ---------------------------------

## Host: a cache or a log may have put R-1, or another of the three, on the tray.
func old_std_found() -> void:
	if old_std_stage != "":
		old_std_changed.emit()
		old_std_quests()


## Host: its quest may be offered or move on at once.
func old_std_quests() -> void:
	if FarmCommands.guest or old_std_stage == "":
		return
	if QuestEngine.update(self, players_present(), true, {}, OldStandards.QUESTS):
		quests_changed.emit()


func old_std_hear(player_id: String = "") -> Dictionary:
	return OldStandards.hear(self, _player(player_id))


func old_std_run(item: String, pass_id: String, player_id: String = "") -> Dictionary:
	return OldStandards.run(self, _player(player_id), item, pass_id)


func old_std_call(item: String, verdict: String, player_id: String = "") -> Dictionary:
	return OldStandards.call_it(self, _player(player_id), item, verdict)


func old_std_effect(answer: String, player_id: String = "") -> Dictionary:
	return OldStandards.effect(self, _player(player_id), answer)


func old_std_file(player_id: String = "") -> Dictionary:
	return OldStandards.file(self, _player(player_id))


# --- A line of your own, and the Standard-Bearer (slice 459) -----------------------

## Host: its quest may be offered or move on at once.
func line_quests() -> void:
	if FarmCommands.guest or line_stage == "":
		return
	if QuestEngine.update(self, players_present(), true, {}, SpiderLine.QUESTS):
		quests_changed.emit()


func line_measure(id: int, count: int, player_id: String = "") -> Dictionary:
	return SpiderLine.measure(self, _player(player_id), id, count)


func line_plan(dam: int, sire: int, player_id: String = "") -> Dictionary:
	return SpiderLine.plan(self, _player(player_id), dam, sire)


func line_name(id: int, player_id: String = "") -> Dictionary:
	return SpiderLine.name_it(self, _player(player_id), id)


# --- Give or Take, part 1: Calibrating Chet (slice 409) --------------------------

## Host: its quest may be offered or move on at once.
func chet_quests() -> void:
	if FarmCommands.guest or chet_stage == "":
		return
	if QuestEngine.update(self, players_present(), true, {}, ChetCase.QUESTS):
		quests_changed.emit()


func chet_hear(player_id: String = "") -> Dictionary:
	return ChetCase.hear(self, _player(player_id))


func chet_guess(thing: String, player_id: String = "") -> Dictionary:
	return ChetCase.guess(self, _player(player_id), thing)


func chet_name(answer: String, player_id: String = "") -> Dictionary:
	return ChetCase.name_it(self, _player(player_id), answer)


func chet_use(answer: String, player_id: String = "") -> Dictionary:
	return ChetCase.use(self, _player(player_id), answer)


func chet_judge(answer: String, player_id: String = "") -> Dictionary:
	return ChetCase.judge(self, _player(player_id), answer)


func chet_measure(player_id: String = "") -> Dictionary:
	return ChetCase.measure(self, _player(player_id))


func chet_notch(player_id: String = "") -> Dictionary:
	return ChetCase.notch(self, _player(player_id))


func chet_lever(player_id: String = "") -> Dictionary:
	return ChetCase.lever(self, _player(player_id))


# --- Give or Take, part 2: three shifts as Chet (scripts/quest/hut_case.gd) ---------

func hut_quests() -> void:
	if FarmCommands.guest or hut_stage == "":
		return
	if QuestEngine.update(self, players_present(), true, {}, HutCase.QUESTS):
		quests_changed.emit()


func hut_start(player_id: String = "") -> Dictionary:
	return HutCase.start(self, _player(player_id))


func hut_leave(player_id: String = "") -> Dictionary:
	return HutCase.leave(self, _player(player_id))


func hut_lever(player_id: String = "") -> Dictionary:
	return HutCase.lever(self, _player(player_id))


func hut_scale(job: String, player_id: String = "") -> Dictionary:
	return HutCase.scale(self, _player(player_id), job)


func hut_odd(index: int, player_id: String = "") -> Dictionary:
	return HutCase.odd(self, _player(player_id), index)


func hut_sum(answer: String, player_id: String = "") -> Dictionary:
	return HutCase.sum(self, _player(player_id), answer)


func hut_bag(count: int, player_id: String = "") -> Dictionary:
	return HutCase.bag(self, _player(player_id), count)


func hut_fan(answer: String, player_id: String = "") -> Dictionary:
	return HutCase.fan(self, _player(player_id), answer)


func hut_turn(by: int, player_id: String = "") -> Dictionary:
	return HutCase.turn(self, _player(player_id), by)


func hut_mark(job: String, player_id: String = "") -> Dictionary:
	return HutCase.mark(self, _player(player_id), job)


func hut_door(player_id: String = "") -> Dictionary:
	return HutCase.door(self, _player(player_id))


# --- The Long Recal (story acts, slices 7 and 8) ------------------------------

## Host: its quest may be offered or move on at once.
func recal_quests() -> void:
	if FarmCommands.guest or recal_stage == "":
		return
	if QuestEngine.update(self, players_present(), true, {}, RecoveryChain.QUESTS):
		quests_changed.emit()


## Takes it on. `left_in_use` are the overdue or recalled instruments that get no tag.
func recal_start(left_in_use: Array, player_id: String = "") -> Dictionary:
	return RecoveryChain.start(self, _player(player_id), left_in_use)


func recal_send(player_id: String = "") -> Dictionary:
	return RecoveryChain.send(self, _player(player_id))


func recal_ask(player_id: String = "") -> Dictionary:
	return RecoveryChain.ask(self, _player(player_id))


func recal_stop(player_id: String = "") -> Dictionary:
	return RecoveryChain.stop(self, _player(player_id))


# --- The Marmalade Patch (slice 381) ------------------------------------------

## Roz is talked to face to face: within ClaimCase.ROZ_TALK_M of her, on foot or in a rover.
func claim_reach_problem(player_id: String = "") -> String:
	var who: String = _player(player_id)
	if who == MANAGER_ID or robots.has(who):
		return "Only players can talk to characters."
	var at: Variant = standing_at(who)
	if not at is Vector3 or Vector2(at.x, at.z).distance_to(ClaimCase.ROZ_AT) > ClaimCase.ROZ_TALK_M:
		return "Roz is out at her claim. Walk up to her."  # [PLACEHOLDER]
	return ""


## Host: after the claim moves, its quests may be offered or move on at once.
func claim_quests() -> void:
	if FarmCommands.guest:
		return
	if QuestEngine.update(self, players_present(), true, {}, ClaimCase.QUESTS):
		quests_changed.emit()


func claim_scoop(player_id: String = "") -> String:
	return ClaimCase.scoop(self, _player(player_id))


func claim_hook(which: String, player_id: String = "") -> String:
	return ClaimCase.hook(self, which, _player(player_id))


func claim_weigh(answer_index: int, player_id: String = "") -> String:
	return ClaimCase.weigh(self, answer_index, _player(player_id))


func claim_survey(player_id: String = "") -> Dictionary:
	return ClaimCase.survey(self, _player(player_id))


func claim_plant(player_id: String = "") -> String:
	return ClaimCase.plant(self, _player(player_id))


func claim_pull(player_id: String = "") -> String:
	return ClaimCase.pull(self, _player(player_id))


# --- The Marmalade Patch drill rig (slice 384) ----------------------------------

func well_setup(player_id: String = "") -> Dictionary:
	return WellRig.setup(self, _player(player_id))


func well_bolt(player_id: String = "") -> Dictionary:
	return WellRig.bolt(self, _player(player_id))


func well_check(player_id: String = "") -> Dictionary:
	return WellRig.check_gauge(self, _player(player_id))


func well_trim(player_id: String = "") -> Dictionary:
	return WellRig.trim_gauge(self, _player(player_id))


func well_valve(notch: int, player_id: String = "") -> Dictionary:
	return WellRig.set_valve(self, notch, _player(player_id))


## `crew` is whether the screen showed both hands on the rig.
func well_listen(crew: bool = false, player_id: String = "") -> Dictionary:
	return WellRig.listen(self, _player(player_id), crew)


## `valve`, `pipes`, `depth` and `run` (a crewed section under way) are what the screen showed (a
## negative valve: nothing, a direct call).
func well_push(valve: int = -1, pipes: int = -1, depth: int = -1, run: bool = false, player_id: String = "") -> Dictionary:
	return WellRig.push(self, _player(player_id), [valve, pipes, depth] if valve >= 0 else [], run)


func well_pipe(player_id: String = "") -> Dictionary:
	return WellRig.add_pipe(self, _player(player_id))


## `valve`, `pipes` and `depth` are what the screen showed (a negative valve: nothing, a direct call).
func well_reset(valve: int = -1, pipes: int = -1, depth: int = -1, player_id: String = "") -> Dictionary:
	return WellRig.reset(self, _player(player_id), [valve, pipes, depth] if valve >= 0 else [])


## Two-player drilling: take the "drill" or the "valve", or let go ("").
func well_station(station: String, player_id: String = "") -> Dictionary:
	return WellRig.take_station(self, station, _player(player_id))


## The drill hand starts a crewed section; well_push finishes it.
func well_lean(valve: int = -1, pipes: int = -1, depth: int = -1, player_id: String = "") -> Dictionary:
	return WellRig.lean(self, _player(player_id), [valve, pipes, depth] if valve >= 0 else [])



# --- The river pump on the west bank (slice 389) --------------------------------

func river_power(on: bool, player_id: String = "") -> Dictionary:
	return RiverPump.power(self, on, _player(player_id))


func river_speed(speed: int, player_id: String = "") -> Dictionary:
	return RiverPump.speed(self, speed, _player(player_id))


func river_listen(player_id: String = "") -> Dictionary:
	return RiverPump.listen(self, _player(player_id))


func river_test(gauge: String, score: int, player_id: String = "") -> Dictionary:
	return RiverPump.test_gauge(self, gauge, score, _player(player_id))


func river_trim(gauge: String, player_id: String = "") -> Dictionary:
	return RiverPump.trim_gauge(self, gauge, _player(player_id))


func river_prove(seconds: float, player_id: String = "") -> Dictionary:
	return RiverPump.prove(self, seconds, _player(player_id))


func river_set_meter(player_id: String = "") -> Dictionary:
	return RiverPump.set_meter(self, _player(player_id))


# --- The clean water plant (slice 390) ------------------------------------------

func plant_filter_check(player_id: String = "") -> Dictionary:
	return WaterPlant.filter_check(self, _player(player_id))


func plant_filter_service(player_id: String = "") -> Dictionary:
	return WaterPlant.filter_service(self, _player(player_id))


func plant_feed(ma: int, player_id: String = "") -> Dictionary:
	return WaterPlant.feed(self, ma, _player(player_id))


func plant_set_range(urv: int, player_id: String = "") -> Dictionary:
	return WaterPlant.set_range(self, urv, _player(player_id))


func plant_dip(player_id: String = "") -> Dictionary:
	return WaterPlant.dip(self, _player(player_id))


func plant_zero_level(player_id: String = "") -> Dictionary:
	return WaterPlant.zero_level(self, _player(player_id))


func plant_balance(player_id: String = "") -> Dictionary:
	return WaterPlant.balance(self, _player(player_id))


func plant_deliver(dest: String, liters: int, player_id: String = "") -> Dictionary:
	return WaterPlant.deliver(self, dest, liters, _player(player_id))


# --- First Barrel (slice 385) --------------------------------------------------

## Pass the dial, span and two switches separately over co-op. A negative
## reading means a direct call with no stale check, as on the well.
func _barrel_seen(reads: float, span: int, weight: bool, pumping: bool) -> Array:
	return [] if reads < 0.0 else [reads, span, weight, pumping]


func barrel_setup(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BarrelCase.setup(self, player_id)


func barrel_weight(on: bool, reads: float = -1.0, span: int = 0, weight: bool = false, pumping: bool = false, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BarrelCase.weight(self, player_id, on, _barrel_seen(reads, span, weight, pumping))


func barrel_span(notch: int, reads: float = -1.0, span: int = 0, weight: bool = false, pumping: bool = false, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BarrelCase.span(self, player_id, notch, _barrel_seen(reads, span, weight, pumping))


func barrel_pump(on: bool, reads: float = -1.0, span: int = 0, weight: bool = false, pumping: bool = false, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BarrelCase.pump(self, player_id, on, _barrel_seen(reads, span, weight, pumping))


func barrel_wait(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BarrelCase.wait(self, player_id)


func barrel_drain(reads: float = -1.0, span: int = 0, weight: bool = false, pumping: bool = false, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BarrelCase.drain(self, player_id, _barrel_seen(reads, span, weight, pumping))


func barrel_sell(reads: float = -1.0, span: int = 0, weight: bool = false, pumping: bool = false, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BarrelCase.sell(self, player_id, _barrel_seen(reads, span, weight, pumping))


# --- Repeat barrels (slice 394) -----------------------------------------------

func marmalade_next(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return MarmaladeRun.next(self, player_id)


func marmalade_valve(notch: int, batch: int = -1, valve: int = 0, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return MarmaladeRun.valve(self, player_id, notch, [] if batch == -1 else [batch, valve])


func marmalade_check(batch: int = -1, valve: int = 0, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return MarmaladeRun.check(self, player_id, [] if batch == -1 else [batch, valve])


func marmalade_trim(batch: int = -1, valve: int = 0, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return MarmaladeRun.trim(self, player_id, [] if batch == -1 else [batch, valve])


func marmalade_listen(batch: int = -1, valve: int = 0, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return MarmaladeRun.listen(self, player_id, [] if batch == -1 else [batch, valve])


func marmalade_seal(batch: int = -1, reads: float = -1.0, span: int = 0, weight: bool = false, pumping: bool = false, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return MarmaladeRun.seal(self, player_id, [] if batch == -1 else [batch, reads, span, weight, pumping])


func marmalade_load(batch: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return MarmaladeRun.load_drum(self, player_id, [] if batch == -1 else [batch])


func marmalade_sell(batch: int = -1, carrier: String = "", player_id: String = HOST_PLAYER_ID) -> Dictionary:
	var sold: Dictionary = MarmaladeRun.sell(self, player_id, [] if batch == -1 else [batch, carrier])
	if sold.ok:
		claim_quests()  # The first drum is what makes Bram ask about the door (slice 405).
	return sold


## The dome door test (slice 405).
func door_hold(hours: float, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	var tagged: String = TagOut.refusal(self, DoorGrease.GAUGE_ID)
	if tagged != "":
		return { "ok": false, "line": tagged, "step": door_state.get("step", 0) }
	return DoorGrease.hold(self, player_id, hours, step)


func door_grease(step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return DoorGrease.grease(self, player_id, step)


func door_wipe(step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return DoorGrease.wipe(self, player_id, step)


## Form T-4, at the calibration bench in the dome (TransferCase).
func transfer_sign(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return TransferCase.sign_form(self, player_id)


func transfer_read(point: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return TransferCase.read_point(self, player_id, point)


func transfer_call(answer: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return TransferCase.call_it(self, player_id, answer)


func transfer_kettle(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return TransferCase.kettle(self, player_id)


func transfer_leave_out(instrument_id: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return TransferCase.leave_out(self, player_id, instrument_id)


## Form C-1, at the corkboard in the dome (FormC1).
func credential_sponsor(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return FormC1.sponsor(self, player_id)


func credential_lock(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return FormC1.keep_lock(self, player_id)


func credential_measure(score: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return FormC1.measure(self, player_id, score)


func credential_submit(choice: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return FormC1.submit(self, player_id, choice)


func credential_retake(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return FormC1.retake(self, player_id)


func credential_keep(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return FormC1.keep_concern(self, player_id)


## Host: its quest may move on at once. A new offer waits for the morning.
func transfer_quests() -> void:
	if not FarmCommands.guest and QuestEngine.update(self, players_present(), false):
		quests_changed.emit()


## Short Measure (slice 407), at BNH's meter by the notice board.
func short_hear(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ShortCase.hear(self, player_id)


func short_weigh(scale: String, load_id: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ShortCase.weigh(self, player_id, scale, load_id)


func short_read(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ShortCase.read_print(self, player_id)


func short_name(fault: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ShortCase.name_fault(self, player_id, fault)


func short_settle(way: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ShortCase.settle(self, player_id, way)


## The laundry pod's Air Card (slice 416): one job at the hatch, or one answer.
func groundfall_step(job: String, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return GroundfallCase.do_step(self, player_id, job, step)


func groundfall_answer(question: String, choice: String, ppm: int = 0, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return GroundfallCase.answer(self, player_id, question, choice, ppm, step)


## One job on the way to, or in, the B Shift room (slice 420).
func sticks_step(job: String, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return SticksCase.do_step(self, player_id, job, step)


func read_dial(id: String, day: int, choice: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return DailyDials.answer(self, player_id, id, day, choice)


func elevator_call(place: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ElevatorCar.start(self, player_id, place, true)


func elevator_go(place: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ElevatorCar.start(self, player_id, place, false)


func elevator_look(what: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ElevatorQuests.look(self, player_id, what)


func elevator_weigh(kg: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ElevatorQuests.weigh(self, player_id, kg)


func elevator_read(meter: String, port: bool, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ElevatorSheet.read(self, player_id, meter, port)


func elevator_answer(what: String, values: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ElevatorSheet.answer(self, player_id, what, values)


func elevator_leave(how: String, seen: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ElevatorBottom.leave(self, player_id, how, seen)


func elevator_match(pa: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ElevatorBottom.match_meters(self, player_id, pa)


func elevator_tape(place: String, top_at: int, line: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ElevatorBottom.tape(self, player_id, place, top_at, line)


## Top (slice 538a): dozing off in the elevator car.
func elevator_doze(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ElevatorTop.doze(self, player_id)


## The Tenants' Meeting (slice 536b): telling a floor, or a choice at Mrs. Bell's case.
## The top's plate and seat come this way too (ElevatorTop).
func elevator_do(what: String, choice: String, seen: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ElevatorMeeting.act(self, player_id, what, choice, seen)


## One job in the Quiet House (slice 422).
func quiet_step(job: String, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return QuietCase.do_step(self, player_id, job, step)


## At Burrow End's door (slice 510): "enter".
func burrow_step(job: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BurrowCase.do_step(self, player_id, job)


## At Taddy's bench (slice 511): "bury" a lead at `depth` cm, or "read" it. `seen`: the depth the player last
## saw it at, 0 when out.
func burrow_probe(job: String, lead: int, depth: int, seen: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BurrowSoil.do_probe(self, player_id, job, lead, depth, seen)


## The bed of `kind` (slice 511): depth in cm, water in half liters, pipe in °C.
func burrow_bed(kind: String, depth: int, water: int, pipe: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BurrowSoil.do_bed(self, player_id, kind, depth, water, pipe)


## Set one group in a Burrow End bay. The host takes the rack count atomically.
func burrow_settle(kind: String, count: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BurrowHomes.settle(self, player_id, kind, count)


## Let a settled group walk out at dusk, waiting for friends only when asked.
func burrow_walk(kind: String, go_ahead: bool, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BurrowHomes.walk(self, player_id, kind, go_ahead)


func burrow_round(kind: String, day: int, seen: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BurrowBook.count(self, player_id, kind, day, seen)


func burrow_order(number: int, kind: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BurrowBook.order(self, player_id, number, kind)


## The farm-wide sign at the calibration bench.
func burrow_zone_sign(up: bool, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return ZoneSign.set_up(self, player_id, up)


## The Dealer Agreement on the same board (slice 514). `people` is how many names the page showed.
func burrow_sign(people: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BurrowPaper.put_name(self, player_id, people)


func burrow_last(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BurrowVisits.sit(self, player_id)


## An answer at the Quiet House's meter: its deaf time, the most it can show, or its alarm.
func quiet_answer(question: String, value: int, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return QuietCase.answer(self, player_id, question, value, step)


## The camp radio and the ring (slice 417): one job, or one answer.
func ring_step(job: String, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return RingCase.do_step(self, player_id, job, step)


func ring_answer(question: String, choice: String, value: int = 0, doubt: int = 0, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return RingCase.answer(self, player_id, question, choice, value, doubt, step)


## One job at the cold gap or on the bridge (slice 421). See BridgeCase.do_step().
func bridge_step(job: String, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BridgeCase.do_step(self, player_id, job, step)


## What went wrong with the beam ("cause"), or how long to cut it ("span", in mm).
func bridge_answer(question: String, pick: String, mm: int = 0, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BridgeCase.answer(self, player_id, question, pick, mm, step)


## Whose meter the bridge keeps. It can change until the game day ends.
func bridge_choose(choice: String, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return BridgeCase.choose(self, player_id, choice, step)


## Slice 418: hears Quade or Dov at the camp table, or meets the first shuttle.
func vote_step(job: String, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return VoteCase.do_step(self, player_id, job, step)


## Slice 418: picks "stay" or "down" for the ring, or changes the pick while its day lasts.
func vote_choose(choice: String, step: int = -1, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return VoteCase.choose(self, player_id, choice, step)


func maybe_open(episode_id: String, player_id: String = "") -> String:
	return MaybeCase.open(self, episode_id, _player(player_id))


func maybe_hear(witness_id: String, player_id: String = "") -> String:
	return MaybeCase.hear(self, witness_id, _player(player_id))


func maybe_hold_bench(on: bool, player_id: String = "") -> String:
	return MaybeCase.hold_bench(self, on, _player(player_id))


func maybe_read(test_id: String, player_id: String = "") -> String:
	return MaybeCase.read(self, test_id, _player(player_id))


func maybe_compare(row_index: int, player_id: String = "") -> String:
	return MaybeCase.compare(self, row_index, _player(player_id))


func maybe_name_cause(cause_id: String, player_id: String = "") -> String:
	return MaybeCase.choose(self, cause_id, false, _player(player_id))


func maybe_fix(fix_id: String, player_id: String = "") -> String:
	return MaybeCase.choose(self, fix_id, true, _player(player_id))


func maybe_tea(player_id: String = "") -> String:
	return MaybeCase.tea(self, _player(player_id))


func maybe_sign_out(choice: String, player_id: String = "") -> String:
	return MaybeCase.sign_out(self, choice, _player(player_id))


# --- The Larder (docs/design/larder.md, slices 62–63) --------------------------------

## The colony the Larder asks for: this many whole Orbital Silk-Spinner spools in stock
## [PLACEHOLDER]. The game keeps no per-animal count, so the stock of whole spools stands in for
## the colony's size. The sealed crate records the same number as its own count (Ryan, question 8a).
const LARDER_COLONY_SIZE: int = 6
const LARDER_SPECIES: StringName = &"orbital_silk_spinner"
const QUEST_LARDER: String = "larder"
const QUEST_LARDER_EXPORT: String = "larder_export"
## Days after colony release until the first Larder harvest crate lands at the farm pad [PLACEHOLDER].
const LARDER_HARVEST_DAYS: int = LarderWing.HARVEST_DAYS
## One-time lump sale for the first certified silk export [PLACEHOLDER].
const LARDER_EXPORT_CREDITS: int = 3000
## The crate's states: none, sealed at the farm, unloaded at the Larder dock, consumed by the release.
const LARDER_CRATES: Array[String] = ["none", "sealed", "at_dock", "consumed"]
## The instruments the Larder's beds are calibrated with (slice 63) [PLACEHOLDER].
const LARDER_INSTRUMENTS: Array[String] = ["gauge", "thermometer", "scale"]
## Farm unit kinds from sensor_drift_config.json, matched by measurand [PLACEHOLDER]:
## dome atmosphere gauge (kPa), terrarium thermometer (degC), and either mass unit (kg): the field
## hanging scale or the inertial balance. Each entry lists the acceptable kinds; any one in service
## with a current calibration will do. Both mass units only enter service once their quest is offered.
const LARDER_REFERENCE_KINDS: Dictionary = {
	"gauge": ["dome_pressure"],
	"thermometer": ["terrarium_thermometer"],
	"scale": ["field_hanging_scale", "inertial_balance"],
}
## stage: 0 none, 1 colony raised, 2 crate sealed, 3 wing open and crate at dock, 4 calibrated,
## 5 released and crate consumed, 6 harvested, 7 exported.
const LARDER_STAGE_MAX: int = 7
const LARDER_COUNT_MAX: int = 64
const LARDER_HARVESTS_MAX: int = 1000000


## Why `raw` is not a larder_state, or "".
func larder_dict_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'larder_state' is not a dictionary."
	var state: Dictionary = raw
	# harvest_announced is optional: a slice 62-63 save has only the six keys.
	var required: Array[String] = ["stage", "crate", "crate_count", "calibrated", "released_day", "harvests_taken"]
	var extras: int = ["harvest_announced", "seal", "seal_told"].filter(func(key: String) -> bool: return state.has(key)).size()
	if state.size() != required.size() + extras:
		return "'larder_state' has the wrong keys."
	for key: String in required:
		if not state.has(key):
			return "'larder_state' has the wrong keys."
	if state.has("harvest_announced") and typeof(state["harvest_announced"]) != TYPE_BOOL:
		return "'larder_state' harvest_announced is not true or false."
	for key: String in ["stage", "crate_count", "released_day", "harvests_taken"]:
		if typeof(state[key]) != TYPE_INT:
			return "'larder_state' %s is not a whole number." % key
	if int(state["stage"]) < 0 or int(state["stage"]) > LARDER_STAGE_MAX:
		return "'larder_state' stage is out of range."
	if not state["crate"] is String or not str(state["crate"]) in LARDER_CRATES:
		return "'larder_state' crate is not a crate state."
	if int(state["crate_count"]) < 0 or int(state["crate_count"]) > LARDER_COUNT_MAX:
		return "'larder_state' crate_count is out of range."
	if (str(state["crate"]) == "none") != (int(state["crate_count"]) == 0) and str(state["crate"]) != "consumed":
		return "'larder_state' crate and crate_count disagree."
	if int(state["released_day"]) < -1 or int(state["released_day"]) > BELT_SPIDER_DAY_MAX:
		return "'larder_state' released_day is not a day."
	if int(state["harvests_taken"]) < 0 or int(state["harvests_taken"]) > LARDER_HARVESTS_MAX:
		return "'larder_state' harvests_taken is out of range."
	if not state["calibrated"] is Array:
		return "'larder_state' calibrated is not a list."
	var seen: Array[String] = []
	for id: Variant in state["calibrated"]:
		if not id is String or not str(id) in LARDER_INSTRUMENTS or str(id) in seen:
			return "'larder_state' calibrated holds an instrument it should not."
		seen.append(str(id))
	var stage_val: int = int(state["stage"])
	var harvests_val: int = int(state["harvests_taken"])
	if stage_val >= 5 and (str(state["crate"]) != "consumed" or int(state["released_day"]) < 0):
		return "'larder_state' stage %d requires a consumed crate and released_day." % stage_val
	if stage_val >= 6 and harvests_val < 1:
		return "'larder_state' stage %d requires harvests_taken >= 1." % stage_val
	if harvests_val > 0 and stage_val < 6:
		return "'larder_state' harvests_taken requires stage >= 6."
	if state.get("harvest_announced", false) and int(state["released_day"]) < 0:
		return "'larder_state' harvest_announced requires released_day."
	return OrangeSeal.state_problem(state)


## True while the colony's climate is inside the species' own band: the dome's thermometer and hygrometer
## errors within its tolerances (enclosure_pause_reason), which needs the set point to be in the data.
func larder_colony_in_tolerance(species_id: StringName = LARDER_SPECIES) -> bool:
	return larder_colony_held(species_id) and enclosure_pause_reason(String(species_id)) == ""


## True while the farm holds LARDER_COLONY_SIZE whole spools of the species. (The one Silk-Spinner
## Kestrel sells spins them all, so the spools stand for the colony's size.)
func larder_colony_held(species_id: StringName = LARDER_SPECIES) -> bool:
	return whole_spools_of(species_id) >= LARDER_COLONY_SIZE


## True once Odalys's `larder` quest is on this farm's books (offered at lab level 60, accepted at once):
## the soft gate. Only then can Lin seal a crate (larder.md section 3). The bench button follows it.
func larder_crate_open() -> bool:
	return quest_state.get(QUEST_LARDER, null) is Dictionary


## Host: Lin seals the colony and the substrate pallet into the Larder crate. `player_id` is filled in
## from the connection (FarmCommands). The farm must hold LARDER_COLONY_SIZE whole Silk-Spinner spools
## and its climate must be inside the species' band. The crate keeps its own count (the colony's size at
## sealing) and takes nothing out of the farm's stock: one crate holds the colony, the farm keeps
## its own. One crate at a time. The crate is farm state, never a pack item. Returns "" or why not.
func larder_crate(player_id: String = "") -> String:
	if FarmCommands.guest:
		return "Only the host seals the crate."
	var who: String = _player(player_id)
	if place_of(who) not in [ZonePresence.FARM, ZonePresence.DOME]:
		return "Lin seals crates at the farm."
	if not larder_crate_open():
		return "Odalys has not asked for a colony yet."
	var crate: String = str(larder_state.get("crate", "none"))
	if crate == "consumed":
		return "The Larder already has its colony."
	if crate != "none":
		return "The colony is already crated."
	var held: int = whole_spools_of(LARDER_SPECIES)
	if held < LARDER_COLONY_SIZE:
		return "Lin needs %d Orbital Silk-Spinner spools to crate; the farm holds %d." % [LARDER_COLONY_SIZE, held]
	var why: String = shown_pause_reason(String(LARDER_SPECIES))
	if why == UNSETTLED:
		return "Lin will not crate a colony that isn't settled."  # [PLACEHOLDER]
	if why != "":
		return "Lin will not crate a colony outside its climate band: %s." % why
	larder_state["crate"] = "sealed"
	larder_state["crate_count"] = LARDER_COLONY_SIZE
	larder_state["stage"] = maxi(int(larder_state["stage"]), 2)
	post_phone("LIN: Colony crated and sealed with the substrate pallet. It stays at the farm until you fly it to Phobos.")
	larder_changed.emit()
	return ""


## The moon walker reports crossing the bulkhead, as the deck scene reports hatch entry.
## This is trip presence, cleared by the existing deck exit, recall and disconnect paths.
func larder_wing_presence(inside: bool, player_id: String = "") -> String:
	var who: String = _player(player_id)
	var problem: String = _larder_site_problem(who)
	if problem != "":
		return problem
	if inside and not LarderWing.bulkhead_open(larder_crate_open(), str(larder_state["crate"])):
		return LarderWing.SEALED
	_on_phobos_deck[who] = PhobosDepth.DEPTH + int(inside)
	return ""


func _larder_site_problem(who: String, wing: bool = false) -> String:
	if FarmCommands.guest:
		return LarderWing.HOST_ONLY
	var deck_presence: int = int(_on_phobos_deck.get(who, 0))
	if place_of(who) != Shuttle.PHOBOS or deck_presence < PhobosDepth.DEPTH:
		return LarderWing.ON_DECK
	if wing and deck_presence == PhobosDepth.DEPTH:
		return LarderWing.INSIDE
	return ""


func larder_dock(player_id: String = "") -> String:
	var problem: String = _larder_site_problem(_player(player_id))
	if problem != "":
		return problem
	problem = LarderWing.dock_problem(larder_crate_open(), str(larder_state["crate"]))
	if problem != "":
		return problem
	larder_state["crate"] = "at_dock"
	larder_state["stage"] = maxi(int(larder_state["stage"]), 3)
	post_phone(LarderWing.DOCKED)
	larder_changed.emit()
	return ""


func larder_calibrate(instrument: String, player_id: String = "") -> String:
	var problem: String = _larder_site_problem(_player(player_id), true)
	if problem != "":
		return problem
	var calibrated: Array = larder_state["calibrated"]
	problem = LarderWing.calibration_problem(str(larder_state["crate"]), instrument, calibrated, LARDER_INSTRUMENTS)
	if problem != "":
		return problem
	var kinds: Array = LARDER_REFERENCE_KINDS[instrument]
	if not _larder_reference_ready(kinds):
		var tagged: String = _larder_reference(kinds, true)
		if tagged != "":
			return TagOut.refusal(self, tagged)
		var names: Array[String] = []
		for kind: String in kinds:
			names.append(instrument_name(kind))
		var missing: String = LarderWing.MISSING_REFERENCE % [" or ".join(names), instrument]
		if instrument == "scale":
			missing += " " + LarderWing.SCALE_HINT
		post_phone(missing)
		return missing
	calibrated.append(instrument)
	# The place table holds a moon at depth 0; the deck is tracked apart, so name it.
	_note_field_calibration(_player(player_id), PhobosDepth.DEPTH)
	if larder_all_calibrated():
		larder_state["stage"] = maxi(int(larder_state["stage"]), 4)
	post_phone(LarderWing.CALIBRATED % instrument)
	larder_changed.emit()
	return ""


func _larder_reference_ready(kinds: Array) -> bool:
	return _larder_reference(kinds, false) != ""


## The first calibrated unit of these kinds that is (or is not) tagged, or "".
func _larder_reference(kinds: Array, tagged: bool) -> String:
	var day: int = GameClock.get_day_index()
	for id: String in unit_ids():
		var unit: DriftingSensor = sensors[id]
		if unit.instrument_id in kinds and unit.last_cal_day >= 0 and not unit.is_overdue(day) and is_tagged(id) == tagged:
			return id
	return ""


func larder_all_calibrated() -> bool:
	return LarderWing.all_calibrated(larder_state["calibrated"], LARDER_INSTRUMENTS)


func larder_release(player_id: String = "") -> String:
	var problem: String = _larder_site_problem(_player(player_id), true)
	if problem != "":
		return problem
	problem = LarderWing.release_problem(str(larder_state["crate"]), larder_all_calibrated())
	if problem != "":
		return problem
	larder_state["crate"] = "consumed"
	larder_state["released_day"] = GameClock.get_day_index()
	larder_state["stage"] = maxi(int(larder_state["stage"]), 5)
	post_phone(LarderWing.RELEASED)
	larder_changed.emit()
	return ""


## True while the first Larder harvest crate is due and waiting at the farm landing pad.
## Pure function of larder_state and `day` (no tick required, so saves before the day work).
func larder_harvest_waiting(day: int = GameClock.get_day_index()) -> bool:
	return LarderWing.harvest_waiting(larder_state, day, LARDER_HARVEST_DAYS)


## Odalys's arrival call, once (harvest_announced covers the first and, in this slice, only harvest: harvest_waiting
## needs harvests_taken == 0, so a later crate would need the marker reset on collection). Posts when the crate is waiting on `day` and the persisted marker is
## unset, then sets it (so it syncs to guests through larder_changed). Run at every day start and after a
## load, so a skipped due day or a slice 63 save loaded late still gets the line, and never twice.
func _announce_larder_harvest(day: int) -> void:
	if FarmCommands.guest or not larder_harvest_waiting(day) or bool(larder_state.get("harvest_announced", false)):
		return
	larder_state["harvest_announced"] = true
	post_phone("ODALYS: %s" % QuestEngine.phone_line("npcs/odalys/quests/larder_harvest_waiting"))
	larder_changed.emit()


## Host: collects the waiting Larder harvest crate at the farm landing pad. Adds one whole
## Orbital Silk-Spinner spool (certified silk) to the farm's spool stock and advances stage to 6.
func larder_harvest(player_id: String = "") -> String:
	if FarmCommands.guest:
		return LarderWing.HOST_ONLY
	var who: String = _player(player_id)
	if place_of(who) != ZonePresence.FARM or not LarderWing.crate_near(standing_at(who), Shuttle.HOST_SLACK_M):
		return LarderWing.AT_PAD
	var problem: String = LarderWing.harvest_problem(larder_state, GameClock.get_day_index(), LARDER_HARVEST_DAYS)
	if problem != "":
		return problem
	larder_state["stage"] = maxi(int(larder_state["stage"]), 6)
	larder_state["harvests_taken"] = mini(int(larder_state.get("harvests_taken", 0)) + 1, LARDER_HARVESTS_MAX)
	# The yield is an ordinary whole Silk-Spinner spool (documented choice): it counts in silk_stock.
	# _add_spool cannot refuse (it returns nothing) and does not emit, so silk_changed is emitted here.
	_add_spool(LARDER_SPECIES, false)
	silk_changed.emit(optical_silk_spools)
	post_phone(LarderWing.HARVESTED)
	larder_changed.emit()
	OrangeSeal.announce(self)
	return ""


## Host: launches the one-time first export from the farm landing pad terminal (stage 6 -> 7).
## Pays LARDER_EXPORT_CREDITS (credits only, no zone XP) and sells any crops waiting in harvest_bin
## via sell_harvest_to_lin(). Logs the intrinsic silk standard chain; the larder_export quest posts
## Odalys's Project Sunsetting cancellation call.
func larder_export(player_id: String = "") -> String:
	if FarmCommands.guest:
		return LarderWing.HOST_ONLY
	var who: String = _player(player_id)
	if place_of(who) != ZonePresence.FARM or not Shuttle.terminal_near(standing_at(who), Shuttle.HOST_SLACK_M):
		return LarderWing.AT_PAD
	var problem: String = LarderWing.export_problem(larder_state)
	if problem != "":
		return problem
	# sell_harvest_to_lin never refuses (it returns the credits paid, 0 for an empty bin). The crops go
	# through the normal sale path, so its own LIN log line and crop sale XP apply on top of the lump;
	# the lump itself is credits only.
	var crops_sold: int = sell_harvest_to_lin(who) if not harvest_bin.is_empty() else 0
	add_credits(LARDER_EXPORT_CREDITS)
	larder_state["stage"] = maxi(int(larder_state["stage"]), 7)
	var with_crops: String = " with the crops on the same rocket" if crops_sold > 0 else ""
	var wax: String = OrangeSeal.sealed_with(larder_state)
	var keepsake: String = OrangeSeal.line("keepsake") % wax if wax != "" else ""
	post_phone("EXPORT: Lin sealed the certified silk%s, and Kestrel signed the manifest (%s CR). Chain: %s.%s" % [
		with_crops, SP811.integer(LARDER_EXPORT_CREDITS), INTRINSIC_CHAIN_ROOT, keepsake])
	larder_changed.emit()
	# One source for Odalys's Sunsetting call: the larder_export quest's reward. If the quest chain did not
	# complete it in that pass (never offered, or not yet in quest_state), complete it through the engine
	# here so the line posts exactly once whatever the quest state was.
	update_quests()
	if QuestEngine.complete_now(self, QUEST_LARDER_EXPORT, players_present()):
		quests_changed.emit()
	return ""


## Host: seals the first silk crate at the landing pad terminal with `wax` and the label beside it.
## Returns "" when sealed, Lin's kind answer when the label is the wrong one, else why not.
func larder_seal(wax: String, label: String, player_id: String = "") -> String:
	if FarmCommands.guest:
		return LarderWing.HOST_ONLY
	var who: String = _player(player_id)
	if place_of(who) != ZonePresence.FARM or not Shuttle.terminal_near(standing_at(who), Shuttle.HOST_SLACK_M):
		return LarderWing.AT_PAD
	return OrangeSeal.seal(self, wax, label)


# --- Pets --------------------------------------------------------------------

func _pet_record(player_id: String) -> Dictionary:
	return player_pets.get_or_add(player_id, { "owned": {}, "active": "", "help": false, "days": {} })


func owned_pets(player_id: String = "") -> Dictionary:
	return player_pets.get(_player(player_id), {}).get("owned", {}).duplicate()


func active_pet(player_id: String = "") -> String:
	return player_pets.get(_player(player_id), {}).get("active", "")


func pet_help_enabled(player_id: String = "") -> bool:
	return player_pets.get(_player(player_id), {}).get("help", false)


func pet_out_allowed(area: WalkArea = null, player_id: String = "") -> bool:
	return Pets.allows_out(area, shuttle_trips.has(_player(player_id)))


func pet_home_allowed(player_id: String = "") -> bool:
	var id := _player(player_id)
	if not pet_out_allowed(null, id):
		return false
	var where: Dictionary = _walkers().in_area.get(id, {})
	if not where.is_empty():
		var area := WalkArea.get_area(where["area"])
		return area != null and area.pet_bed and area.allows_pets()
	return place_of(id) in [ZonePresence.FARM, ZonePresence.DOME]


func grant_pet(species: String, source: String, player_id: String = "") -> bool:
	if FarmCommands.guest or Pets.species(species).is_empty() or source.is_empty():
		return false
	# A quest or rare grant must have its XP source; do not grant half a reward.
	if source in ["quest", "rare"] and not Pets.source_exists(source, species):
		return false
	var id := _player(player_id)
	var owned: Dictionary = _pet_record(id)["owned"]
	if owned.has(species):
		return false
	owned[species] = source
	if source in ["quest", "rare"] and Pets.source_exists(source, species):
		_award_xp(Pets.source(source, species), id)
	pets_changed.emit()
	return true


func set_active_pet(id: String, player_id: String = "") -> String:
	var who := _player(player_id)
	if not pet_home_allowed(who):
		return "Swap pets at home."
	if id != "" and not owned_pets(who).has(id):
		return "You do not own that pet."
	_pet_record(who)["active"] = id
	pets_changed.emit()
	return ""


func tame(species: String, player_id: String = "") -> String:
	var id := _player(player_id)
	var problem := Pets.level_problem(species, skill_level("taming", id))
	if problem != "":
		return problem
	if owned_pets(id).has(species):
		return "You already have this pet."
	if not pet_home_allowed(id):
		return "Tame animals at home."
	var row := Pets.species(species)
	var animal: String = row["source_animals"][0]
	var wild := animal_group_exists(animal)
	if wild:
		if place_of(id) != ZonePresence.FARM or not Pets.near_wild_group(animal, standing_at(id), self):
			return "Approach this animal's feeding spot."
	elif place_of(id) != ZonePresence.DOME or not enclosures.has(animal):
		return "Visit the animal's enclosure in the lab."
	var cost := int(row["cost"])
	if credits < cost:
		return "This attempt needs %s CR." % SP811.integer(cost)
	if not _award_pet_daily("tame", species, id):
		return "Try again tomorrow."
	add_credits(-cost)
	if wild and animal_trust(animal) < int(row["trust"]):
		return "The animal is still shy. Keep leaving feed."
	grant_pet(species, "taming", id)
	return ""


## Kestrel's Long List, the page PETS (SpecialPets): a companion for whoever asks, or a show tarantula
## for the farm, from the shared wallet. "" or why not.
func buy_pet(id: String, player_id: String = "") -> String:
	var problem: String = SpecialPets.buy_problem(self, id, _player(player_id))
	if problem != "" or FarmCommands.guest:
		return problem
	add_credits(-SpecialPets.price(id))
	if SpecialPets.is_companion(id):
		grant_pet(id, SpecialPets.BOUGHT, player_id)
	else:
		show_tarantulas[id] = { "by": _player(player_id), "day": GameClock.get_day_index() }
		show_tarantulas_changed.emit()
	post_phone(SpecialPets.sold_line(id))
	return ""


func set_pet_help(enabled: bool, player_id: String = "") -> String:
	if not pet_home_allowed(player_id):
		return "Change pet help at home."
	_pet_record(_player(player_id))["help"] = enabled
	pets_changed.emit()
	return ""


func pet_companion(player_id: String = "") -> String:
	var id := _player(player_id)
	var companion := active_pet(id)
	if companion.is_empty() or not pet_home_allowed(id):
		return "Bring out a pet at home first."
	if not _award_pet_daily("pet", companion, id):
		return "You already petted this companion today."
	return ""


func ask_pet_help(player_id: String = "") -> String:
	var id := _player(player_id)
	var companion := active_pet(id)
	var row := Pets.species(companion)
	if not pet_home_allowed(id) or not pet_help_enabled(id) or not row.has("help_id"):
		return "Bring out a pet with help enabled at home."
	var level := Pets.training_level(Pets.source("help", companion))
	if skill_level("taming", id) < level:
		return "This hint requires Taming level %d." % level
	if not _award_pet_daily("help", companion, id):
		return "You already asked this companion for help today."
	var line: String = row["help_text"]
	if row["help_id"] == "wild_find":
		var groups := PackedStringArray()
		for group: String in animal_group_ids():
			if animal_find_pending(group):
				groups.append(animal_group(group)["name"])
		# [PLACEHOLDER] A hint only. The normal pickup rules still apply.
		line += " No finds are waiting." if groups.is_empty() else " Check near %s." % ", ".join(groups)
	post_phone(line)
	return ""


func _award_pet_daily(activity: String, species: String, player_id: String) -> bool:
	var key := Pets.daily_key(activity, species)
	var days: Dictionary = _pet_record(player_id)["days"]
	var day := GameClock.get_day_index()
	if int(days.get(key, -1)) == day:
		return false
	# Below the training tier the activity is cosmetic and leaves the day open.
	var source := Pets.source(activity, species)
	if not Pets.source_exists(activity, species) or skill_level("taming", player_id) < Pets.training_level(source):
		return true
	days[key] = day
	_award_xp(source, player_id)
	pets_changed.emit()
	return true


func _award_pet_training_xp(activity: String, species: String, player_id: String) -> void:
	var source := Pets.source(activity, species)
	if skill_level("taming", player_id) >= Pets.training_level(source):
		_award_xp(source, player_id)


func pet_quest_complete(player_id: String) -> void:
	var companion := active_pet(player_id)
	if companion == "":
		return
	var where: Dictionary = _walkers().in_area.get(player_id, {})
	var area := WalkArea.get_area(where["area"]) if not where.is_empty() else null
	if not pet_out_allowed(area, player_id) or (area == null and not pet_home_allowed(player_id)):
		return
	var row := Pets.species(companion)
	# [PLACEHOLDER] The companion celebrates in the quest's phone log.
	post_phone("%s: %s" % [row["name"], row["speech"][0]])


## Certainty Plus, by the dome's radio (CertaintyCase): hear, subscribe or cancel.
func certainty_step(job: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return CertaintyCase.do_step(self, player_id, job)


## The walk-in at the airlock (CollapseCase): take what they brought, or decline.
func walk_in_step(job: String, day: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return CollapseCase.do_step(self, player_id, job, day)


## The colony's own instruments (OnBehalfCase): a talk with the caretaker, or a step at one of them.
func on_behalf_step(job: String, step: int, pick: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return OnBehalfCase.do_step(self, player_id, job, step, pick)


## Host: its quests may be offered or move on at once.
func certainty_quests() -> void:
	if FarmCommands.guest or certainty_stage == "":
		return
	if QuestEngine.update(self, players_present(), true, {}, CertaintyCase.QUESTS):
		quests_changed.emit()


# --- Side quests (slice 600) --------------------------------------------------

func side_quests() -> void:
	if FarmCommands.guest:
		return
	var ids: Array[String] = SideCase.KEYS.filter(func(id: String) -> bool:
		return DataManager.has_record(QuestEngine.TABLE, id, QuestEngine.SECTION))
	if not ids.is_empty() and QuestEngine.update(self, players_present(), true, {}, ids):
		quests_changed.emit()

func side_step(quest: String, step: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return SideCase.act(self, player_id, quest, "step", step)

func side_read(quest: String, thing: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return SideCase.act(self, player_id, quest, "read", thing)

func side_answer(quest: String, value: float, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return SideCase.act(self, player_id, quest, "answer", value)

func side_choose(quest: String, pick: String, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return SideCase.act(self, player_id, quest, "choose", pick)


# --- Slice 563: the Umbra Society's light meters --------------------------------------

## Mark one viewer at the Sun card; `seen` is the mark the player last saw.
func umbra_view(index: int, pass_it: bool, seen: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return UmbraMeters.do_view(self, player_id, index, pass_it, seen)


## Put a light meter out, or take it in.
func umbra_set(post: int, out: bool, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return UmbraMeters.do_set(self, player_id, post, out)


# --- Slice 564: the Umbra Society's first two quests ---------------------------------

func umbra_do(what: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return UmbraQuests.visit(self, player_id, what)


func umbra_answer(what: int, value: float, second: int, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return UmbraQuests.answer(self, player_id, what, value, second)


func umbra_match(player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return UmbraQuests.match_clocks(self, player_id)


func umbra_now(up: bool, at: float, player_id: String = HOST_PLAYER_ID) -> Dictionary:
	return UmbraQuests.press(self, player_id, up, at)
