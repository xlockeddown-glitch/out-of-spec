# Zones: level-banded areas away from the farm (design proposal)

Status: **design, 2026-11-26; Ryan answered the open questions too (§14.1). Ryan answered twelve questions the same day (§1); they are decisions for this feature and are logged in `docs/decisions.md`.** This PR changes no code and no data table. Every number and name below is a [PLACEHOLDER] or an [ASSUMPTION] until Ryan sets it.

Ryan's idea, in his words: stage areas to be almost level specific. Underground, for lab levels about 5 to 20, you deal with things that suit the quests of those levels. From about 21 to 50 you are somewhere else, such as Phobos or Deimos, searching for rare tarantulas and getting past obstacles, and you still come home to tend the lab. In co-op, one player can stay and the other go, like mining in Stardew. There can be several areas that cover the same or overlapping levels. "Not one way to do it."

Markers used throughout:

- **[ASSUMPTION]**: a design guess that Ryan should confirm or replace.
- **[PLACEHOLDER]**: a number or name with no source. It only shows the shape of a table.
- **NEW**: a feature the game does not have today.

Four rules run through the whole doc:

- **A zone is somewhere to go, never somewhere you must go.** A farm that stays home still plays. No zone holds the only copy of anything the story needs [ASSUMPTION].
- **The metrology stays honest.** A hazard can knock an instrument out of tolerance. It never changes a reading after the fact. You find out at the bench, as found, like everything else.
- **No death.** A bad day away costs time, items and wear (§5).
- **Small PRs.** The first slice is a rule and a hub, not a planet (§13).

## 0. What exists today

Written against main at `c094966`, from the code.

### 0.1 Underground and digging

- **One away-scene exists: the basalt tunnels** (`scenes/basalt_tunnels.tscn`, `scripts/basalt_tunnels.gd`, `scripts/world/tunnel_rock.gd`). The map is a hand-written grid of characters: rock, floor, arches, crystals, magma and deep water. A parking pad at the mouth (`ExitPad`) takes the rover in and out. The scene holds no rules of its own.
- **You need the rover.** On foot a player only walks, looks, clicks props, opens panels and goes to bed. The farm, the dome and the tunnels need the rover (`docs/decisions.md`, co-op). **The rover is in one place:** in the tunnels it is gone from the farm, and the host keeps and saves where it is.
- **The tunnels hold:** the wild Cobalt Sentinel at a fixed spot (`GameState.SENTINEL_AT`, 10 % daily chance out [PLACEHOLDER]; a player creeps up with the lights low and catches it with the cup), crystal ore, magma and a pool of deep water. The story names the tunnels as Act II's unlock ("Terracotta Knee opens the Tunnels", `story.md`).
- **On the farm:** ore fissures on the Terracotta Plateau (mined from the rover, regrow on a later morning); buried ore pockets from the farm's seed (`OrePocket`, 6 at a time, regrow after 3 days); buried gauge blocks, each one piece of the 81-piece inch set, size and grade from the seed (`GaugeSet`, `ReferenceBlock`); digging in 0.5 m steps (`Terrain.DIG_STEP_M`); stone pieces; **pit water** (`PitWater`): a pit 3 steps deep or more seeps to the water table, 0.5 m at three steps and 1 m at four, a rover wades shallow water and stops at deep water.
- **Everything buried comes from the farm's seed**, so every PC agrees. The save keeps only what changed: the cells found, `new_pockets` and `pocket_pending` for ore, and `pit_seep` for the ground water. §12 reuses that pattern.
- **The game runs one current scene** (`SceneSwitcher`): farm, dome or tunnels. The rover's place is one saved flag (`rover_in_tunnels`).
- **There is no hazard system.** Nothing in the rover or the tunnels costs time, items or wear except steering drift and the uplink (line of sight and lag). No heat, no cold, no air.

### 0.2 Day, night and sleep

- A game day is 720 s of real time (`GameClock.DEFAULT_SECONDS_PER_DAY`); the clock runs 24 hours, a day starts at 06:00, and **the day goes over at 06:00 on its own.** Dawn 04:30, dusk 19:30 (`data/day_night.json`).
- Bed is on the farm only. `CoopBeds.scene_refusal` says "Go to bed from the farm, not the dome, the tunnels or a menu." Alone, going to bed ends the day at once. With friends the day ends when everyone is in bed, and the clock waits one game second short of 06:00 for whoever is up (`CoopBeds`, `GameClock.morning_waits`).
- **There is no rescue and no passing out.** A player in the tunnels at 06:00 simply sees the day turn over there. This doc adds the rescue (§6).

### 0.3 The lab, OIRM, Bram and the cast

- Instruments drift with the clock; an out-of-tolerance as-found starts a recall. Plants need water. The auditor comes every 5th morning. Robots exist (`data/robots.json`: water, collect spool and calibrate cards are built, `equipment_skills_robots.md`).
- **No sprinkler or hired helper exists.** The Pavonis irrigation model is a prop only.
- **OIRM:** `GameState.at_oirm`, `oirm_trips`, `certificates`, the drop pod on audit mornings. A trip takes days.
- **Cast:** Lin (greenhouse, buys crops), Bram (garage, sells standards, ore), Old Orin (surveyor, beacons), Odalys Brandt (dispatcher), Kestrel (the contractor before you, sells slings off-world), Chet (rival, later an errand runner), Vance (inspector). Lines come from `data/dialogue_dispatches.json`.
- **Species** (`data/tarantula_species.json`): Curlyhair, Mexican Redknee, Brazilian Black, Cobalt Sentinel, Terracotta Knee, Crystal Weaver, Orbital Silk-Spinner, Basalt Thermal-Vent. Only the three real ones and the Cobalt Sentinel carry temperature and humidity numbers: 23 to 25 °C and 54 to 68 % relative humidity for the real ones, 25 °C and 80 % relative humidity for the Sentinel. Terracotta Knee, Crystal Weaver, Orbital Silk-Spinner and Basalt Thermal-Vent have none yet (null). The story already puts a Phobos site (the Larder) at the end.
- **Quests:** the engine, the one-use rewards (`one_use_rewards` in `data/quests.json`: id, name, holder player or farm, a percent, lines), the lab-level gates (`lab_gates` in `data/skills.json`) and the 99-level curve are built. Lab quests and the lab level are shared; personal quests belong to a player (`quests_levels_story.md`).
- **Co-op:** host-authoritative. The host saves; a guest's personal skills live in the guest's own file. Players can already be in different scenes (farm, dome, tunnels): the host refuses a command that needs the rover in a scene where the rover is not. I have not traced how a guest's tunnels scene is fed beyond that, so §12 treats "several areas at once" as new work.

## 1. Ryan's decisions (2026-11-26)

1. **Getting there: both.** A real entrance the first visit (walk or drive to it), then fast travel from a terminal afterwards.
2. **Night away:** you are rescued with a small cost, like passing out in Stardew. Certain quest lines can have camp-out spots where staying the night makes sense.
3. **Co-op split: anyone, anywhere.** Any player, host or guest, may be in any zone. No "host stays home" rule.
4. **Danger: no death.** Hazards cost time, items and instrument wear.
5. **Layout:** fixed hubs (hand-made entry areas with NPCs and landmarks) and changing depths (generated or shuffled deeper parts).
6. **Going early:** a soft gate. You can enter with a warning. Some deep parts, and the shuttle license, need a lab level.
7. **Finds: all of** rare tarantulas, ore and minerals, lost gear and gauge blocks (toward the 81-piece set) and robot parts, and samples and data for OIRM.
8. **Underground areas: all four.** Lava tubes, a flooded aquifer, an abandoned colony mine and polar ice caves. Bands overlap.
9. **Moon tarantula hook** (they cannot live wild on a moon): all three, in different areas. Escaped stock from an abandoned research station adapted in warm service tunnels; smuggler caches; terraform test pods.
10. **Shuttle: both.** Day trips for a fee normally (Phobos orbits Mars about three times a day, so launch windows can matter), and longer multi-day expeditions for certain quest lines.
11. **The lab while away:** it drifts as it does now. Robots, sprinklers or a friend at home cover it. **Plus** a quest reward, or paying an NPC to tend the lab for a day.
12. **Lab levels 50 to 99:** far Mars sites (Valles Marineris, Olympus Mons caves, the polar caps), the asteroid belt and the outer moons (Europa and Ganymede style ice). All three, sketched lightly (§11).

## 2. The zones and their level bands

Bands overlap on purpose. Ryan's anchors: underground about 5 to 20, the moons about 21 to 50. Within them the numbers are mine [PLACEHOLDER]. The band is the lab level the content is *tuned for*; the gate is separate (§7).

| Zone | Lab level band | Theme | Main hazards | Signature finds | Tarantula hook | Entrance (first visit) |
|---|---|---|---|---|---|---|
| **Lava Tubes** (the basalt tunnels, grown) | 5 to 20 | Real Mars lava tubes: long dark tubes with skylight pits (Pavonis Mons has them, and the station is named for it) | Heat near vents, loose basalt, dark | Crystal ore, basalt glass, vent samples for OIRM | Thermal-vent morph near the warm vents [ASSUMPTION] | The tunnel mouth the rover already drives into |
| **Flooded Aquifer** | 8 to 24 | Ice-cemented caverns where ground water seeps, a cousin of `PitWater` | Water depth, pressure drops, slow wading | Water and brine samples, drowned gear, sealed gauge-block cases | None (too wet), or a damp-moss morph [PLACEHOLDER] | A sinkhole south of the plateau, reached by rover |
| **Abandoned Colony Mine** | 12 to 30 | The first colonists' ore mine, shored up with kit that was never inspected | Collapses, bad air pockets, old charges | Ore, lost gear, robot parts, gauge blocks | None | A sealed gate on the plateau road, opened by a key quest |
| **Polar Ice Caves** | 18 to 35 | Layered water-ice and CO₂ ice under the cap, with climate records in the layers | Cold, slick ice, white-out dust | Ice cores (OIRM samples), minerals, frozen probes | **Terraform test pods**: a sealed, heated trial pod left under the ice, still warm and wet inside [ASSUMPTION] | A long drive north, then a ramp |
| **Phobos** | 21 to 40 | Dark, crumbly moon; Stickney crater; an abandoned research station | Very low gravity, dust, the launch window | Station data, robot parts, **escaped station stock** | Escaped stock adapted in warm service tunnels | Shuttle from the pad (§8) |
| **Deimos** | 26 to 50 | Smaller, smoother, quieter; a back-of-beyond hideout | Low gravity, dust, long days between windows | Smuggled crates, lost standards, **smuggler caches** | Cached tarantulas in warm crates | Shuttle from the pad (§8) |
| **Hullabaloo** | after Phobos | Mars's third moon, inked like a leaflet; one small town under a dome, Ta-Dah [PLACEHOLDER] | None yet | Nothing yet | None | Shuttle from the pad, every day from 09:00 to 13:00 |
| Far Mars, belt and outer moons | 48 to 75 (slice 1180; was 50 to 99) | Sketched in §11 | | | | |

[PLACEHOLDER] Phobos and Deimos as distinct places:

| | Phobos | Deimos |
|---|---|---|
| Real fact | Orbits in about 7 h 39 min, faster than Mars turns, so from the ground it crosses the sky about every 11 h (about twice a sol); surface gravity about 1/1700 of Earth's | Orbits in about 30 h, slower than Mars turns, so it is up for about 2.5 sols, then down for about 2.5 (a cycle of about 5.4 sols); smaller, smoother surface |
| Feel | Busy, loud, ruined: a research station that someone left in a hurry | Quiet, tidy, odd: a place that was hidden on purpose |
| Giver [ASSUMPTION] | Odalys, who knows the station from her orbital desk | Kestrel, who sells slings off-world and knows who else does |
| Tarantula hook | Station stock, escaped and breeding where the service tunnels are warm | Smuggler caches in warm crates |
| Launch windows | About every 11 game hours [PLACEHOLDER] (§8.2) | Open for about 2.5 days, shut for about 2.5 (§8.2) |
| Obstacle shape | Low gravity jumps and dust; getting back before the window shuts | Locked crates, wrong labels, people who do not want visitors |

**On the moons the hook is one rule:** a tarantula needs warmth and humidity, so a wild one on a moon is never in the open. It is in a sealed, warm place that someone built or left (station tunnels, a smuggler's crate, a terraform pod, which sits in the Ice Caves). On Mars it is different: the Cobalt Sentinel is already wild in the natural tunnels. The three real species and the Sentinel already carry the needed temperature and humidity; a find from a moon is a habitat problem the player solves back in the dome (§10).

## 3. Hubs and depths

Ryan chose fixed hubs with changing depths (decision 5).

### 3.1 A hub

A hub is a hand-made scene, like the farm and the dome are. Every zone has one.

| A hub has | Why |
|---|---|
| A **landing** (parking pad or shuttle dock) and the **terminal** for fast travel (§8) | Where you arrive, and the way home |
| One **named NPC** with landmark props (Orin's beacon rack, a station desk, a smuggler's stall) | The zone's quest giver and its voice |
| A **notice board** with the zone's quests (§10) | Quests are given here, so they are found |
| A **warning sign** when the player is under the band (§7) | The soft gate |
| The **elevator** or lift to the depths | §3.2 |
| A safe **camp spot** (only where a quest line gives one, §6) | Staying the night |
| A small **shop or crate** (spare cells, a heater cartridge, rope) [ASSUMPTION] | The cost of a trip is paid in supplies |

The existing basalt tunnels scene is the natural first hub. It already has the pad, the rock and the Sentinel; it grows by a lift and a terminal, not by a rewrite (§13).

### 3.2 Depths

Each zone has a stack of depths below its hub. Depths are numbered 1, 2, 3 and so on; the depth count a zone has is a [PLACEHOLDER] (about 6 to 10).

- **How they change: reseeded every game day** [ASSUMPTION; Ryan's own words were "generated or shuffled"]. The layout, the finds and the hazards come from the farm's seed, the zone, the depth and the day, the way `OrePocket` and the daily asks already work. Two reasons: every player in a co-op farm sees the same depth that day (so "find the cache at depth 3" works for a team), and nothing needs saving but what was found and taken.
- **Not per visit.** A per-visit reroll would let a player re-roll a bad depth by leaving and returning, and would make two friends see two different depths.
- **A depth is built from hand-made rooms** (pieces like "a vent room", "a collapsed shaft", "a cache alcove") stitched by the seed. Hand-made pieces keep it looking designed; the seed keeps it fresh. [ASSUMPTION]
- **The hub never changes.** Quest NPCs and fast travel live there.

### 3.3 Checkpoints (so progress is kept)

- Every third depth has a **lift station**. Reaching it unlocks it **for the farm** (shared, like the mines in Stardew), and the lift runs hub to station both ways.
- Taking the lift down starts you at that depth's entrance. Taking it up needs no fee.
- A lift station needs a one-time **repair**: a few parts and credits [PLACEHOLDER 100 CR, 2 ore]. That is the money sink and the "I did this" mark.
- Finds are kept the moment you pick them up, **except** that a rescue can cost some (§6).
- The deepest depth reached is shown on the QUESTS view and the phone (NEW).

## 4. What is in a zone (finds)

Ryan chose all of these (decision 7).

| Find | What it is | Where it goes | Notes |
|---|---|---|---|
| **Rare tarantulas** | A caught animal (the catch cup, as the Cobalt Sentinel today) | A dome habitat (§10) | Real habitat limits apply |
| **Ore and minerals** | Crystal ore, basalt glass, brine and ice | The shared wallet and stock (`crystal_ore` today) | Zone ore is richer than farm fissures [ASSUMPTION] |
| **Lost gear and gauge blocks** | Dropped kit, sealed cases, a colonist's gauge set | Blocks to `found_blocks` toward the 81-piece set | See §10 for the one open code question |
| **Robot parts** | Sensors, joints, an optical eye | Robot builds (`equipment_skills_robots.md`) | Cheaper builds or a card |
| **Samples and data for OIRM** | Ice cores, vent gas, rock, a station logbook | A trip to OIRM with the pod (`oirm_trips`) | Paid in credits and lab XP when a certificate comes back [ASSUMPTION] |

Finds are placed by the seed per depth and day, so a daily layout holds a handful of each [PLACEHOLDER].

## 5. Hazards and costs (no death)

Ryan chose: no death; hazards cost time, items and instrument wear (decision 4). The rule for every hazard is **a small, visible cost you can see coming, and always a way out.**

| Cost | What it means in play |
|---|---|
| **Time** | You are slowed, locked in a short wait (waiting for a vent to cool, for a pump), or must go round. Game minutes pass; the lab keeps drifting (§9). |
| **Items** | A stack of ore, a find or a supply is dropped or spoiled. It is lost, or lying where you dropped it (then it can be fetched, risk again). Never the quest items or the gauge blocks you hold: those are exempt [ASSUMPTION], so a hazard can't undo a long search. |
| **Instrument wear** | The instruments in your pack (a field meter, a gauge) take extra **drift** or a knock. You find out at the bench, as found, and the lab's calibration rules decide what it means. The rover takes steering wear. |

Examples per area [PLACEHOLDER numbers]:

| Zone | Hazard | What happens | Cost | The way out |
|---|---|---|---|---|
| Lava Tubes | **Heat** near a vent | Your field meter reads high; pass the vent in the pause window or take the long way | 20 game min, pack instruments drift ×2 for the trip | Wait for the cool half of the vent's cycle |
| Lava Tubes | **Loose basalt** | A short rockfall blocks the way you came | The rover's steering takes a knock (wear) | Another passage, or clear it with the drill (ore spent) |
| Aquifer | **Water depth** | Deep water stops a rover (as `PitWater` does today); wading slows a walker | Time; a wet pack spoils a ration | Pump or ford; the hub sells a pump |
| Aquifer | **Pressure drop** when a seal opens | A hiss, a short flood in a low room | One find drifts to the floor | Shut the valve (a short action) |
| Colony Mine | **Collapse** where old props gave way | A rockfall blocks a side room | The room's finds are lost for the day | Shore it with the hub's props (ore spent) |
| Colony Mine | **Bad air** pocket | Your lamp dims, you must step back | 15 game min | Fan, or another route |
| Ice Caves | **Cold** | Your batteries sag, instruments read slow | Cells lose charge; pack instruments drift | Heater cartridge, or warm up at the lift |
| Ice Caves | **Slick ice** | The rover slides; you skid | A bump (wear) or a lost minute | Studs from Bram |
| Phobos | **Low gravity** | Walks are bouncy; a jump carries you past your mark | Time to come back; a dropped item floats off a step [ASSUMPTION] | Tether; short, deliberate steps |
| Phobos | **Dust** | The lens and the encoder clog (a real dust problem, like the tunnels' anti-static filament) | Instruments read worse until wiped | A wipe stop in each depth |
| Phobos | **The window** | The shuttle only leaves when Phobos is overhead | A long wait or a rescue (§6) | Plan for it (§8) |
| Deimos | **Dust and low gravity** | As Phobos, slower | As Phobos | As Phobos |
| Deimos | **Locked crates** and wrong labels | You can't open a cache without a key or a proof | A wasted trip | The quest gives the key |

**Instrument wear is the metrology hook.** A zone is a rough place to carry a calibrated instrument. The game already says what to do with an instrument that may have drifted: check it against a standard, record the as-found, recalibrate. A zone trip makes that routine real, without a new system. [ASSUMPTION] The extra drift is a multiplier on the existing drift while the instrument is in a zone, not a new mechanism.

## 6. Night away and rescue

Today there is no rescue (§0.2). Ryan chose a small cost, like Stardew passing out, plus camp-outs for certain quest lines (decision 2).

### 6.1 The recall

| Moment | What happens |
|---|---|
| 00:00 [PLACEHOLDER] | A phone warning: "Recall at 02:00. Get to a lift or the landing." (Dispatch voice: Odalys.) |
| 02:00 | **You are rescued.** A recovery crew carries you out. You wake in your bed at 06:00. |
| Cost [PLACEHOLDER] | A rescue fee of 50 CR from the shared wallet, plus part of the **ore** in your pack (about a third [PLACEHOLDER]) left at the spot. Finds (a tarantula, a block, a part, a sample) are kept. No extra drift hit. |
| Quests | Quest progress is kept. A "be back by" step simply fails for the day and offers again. |

- The crew **brings the rover home** to the farm pad, so a rescue never strands it in a zone. [ASSUMPTION; ties to "the rover is in one place", §8.1]
- Rescue is **not shame**, it is a small bill. It must never leave the player worse off than a day lost.
- **Co-op:** the rescued player counts as "in bed" for the day's end, so the all-in-bed rule still holds (§12.4).

### 6.2 Camp-outs

Certain quest lines can put a **camp spot** in a zone. Staying the night there:

- ends the day for that player with **no rescue fee**, as if they had gone to bed;
- needs **camp supplies** from the hub shop (a heater cartridge, a ration) [PLACEHOLDER 30 CR];
- shows as a bed to the day's end rule, so a friend on the farm in a real bed and a player at a camp can finish the day together;
- is for the lines where it makes sense: a multi-day dig, a survey of a shaft that takes two sunsets, a stay on a moon where the window is the next morning.

**Rule:** the camp is a quest feature, not a general way to avoid the recall. The lab drifts at home either way (§9).

## 7. Soft gates

Ryan chose: you can enter early with a warning; some deep parts and the shuttle license need a lab level (decision 6).

### 7.1 The warning

At a hub's terminal or lift, a player whose **lab level is under the band's start** sees:

> "Recommended lab level 12. You are level 6. The mine is rough below depth 2. Go anyway?" [PLACEHOLDER words]

Yes goes in. It is not a wall, it is information. The warning shows what is rough: "Deeper levels need a lab level of 18" (a hard gate), or "The hazards here are harder than you are used to" (a soft one).

### 7.2 What needs a lab level

Table in the style of `quests_levels_story.md` §3.4. "Also needs" is a condition that exists or is a quest step; a thing opens when the level is reached **and** that holds.

| Lab level | Opens | Also needs | Status |
|---:|---|---|---|
| 5 | Lava Tubes hub (warning below 5), depth 1 to 3 | the rover | partly exists (the tunnels) |
| 8 | Aquifer hub (warning below 8) | | NEW |
| 10 | Lava Tubes depth 4 and below | a lift repaired at depth 3 | NEW (built 2026-11-27, feat/lava-deep: a hard gate, see step 9) |
| 12 | Colony Mine hub (warning below 12) | the gate-key quest | NEW |
| 14 | Aquifer depth 4 and below | a pump | BUILT (feat/aquifer-deep): lab 14, the pump, and the depth 3 lift repaired |
| 18 | Ice Caves hub (warning below 18) | | NEW |
| 20 | **Shuttle license**: day trips to Phobos | OIRM account | NEW |
| 24 | Mine depth 5 and below | lift repaired at depth 4 | NEW |
| 26 | Deimos hub (warning below 26) | the shuttle license | NEW |
| 30 | **Expedition permit** (multi-day trips, §8.3) | | NEW |
| 35 | Ice Caves deep cores | | NEW |
| 40 | Phobos deep station | | NEW |
| 45 | Deimos deep stores | | NEW |

- **A second way through each gate** (rule from the main design): a gated part may have a quest version that opens it early, like the provisional way through a lab-level gate (`quests_levels_story.md` §3.2.1). [ASSUMPTION]
- **No story beat sits above lab level 60** (a rule from the same doc). Zones past 60 (§11) are for repeatable work, prestige and cosmetics. [ASSUMPTION]
- **Hubs are never hard-gated by level.** Below a band's start a hub shows the §7.1 warning and lets you in. Only the deep parts and the shuttle license are hard gates. Two named exceptions, neither a level wall: the **moons** need the shuttle license (Deimos below level 26 is a warning, but still behind the license), and the **Colony Mine's entrance** needs the gate-key quest (the level 12 there is a warning).
- Every number in this table is a [PLACEHOLDER] except the band starts Ryan gave (5 and 21), and "a lift every third depth" is too.
- **Bands against the hour budget.** Lab level 20 is about 5 hours of play and 40 about 20 hours (`quests_levels_story.md`). So most zone play happens while the lab level is still low, and trips feed the traveller's **personal** skills and quest points more than shared lab XP (§9.5).

## 8. Travel

Ryan chose both: a real entrance the first visit, then fast travel from a terminal (decision 1), and for the moons, day trips with a fee plus longer expeditions (decision 10).

### 8.1 Entrance, then fast travel

| Visit | How |
|---|---|
| **First time** | A real entrance: drive the rover to it, or walk where the zone allows it. Reaching the hub's pad unlocks the zone for the farm (shared). |
| **After that** | A **terminal** at the dome pad (or the farm's parking pad) opens a list of unlocked hubs. Pick one; a short fade. You arrive **on foot**, and each zone has its own **field rover** at its pad [ASSUMPTION; Open question 7]. |

**Why not "the farm rover goes with the fast-traveller":** the rover is one saved place today (`rover_in_tunnels`). If it travels, the friend who stays home is stranded without it, which breaks decisions 3 (anyone, anywhere) and 11 (a friend covers the lab). A field rover per zone costs one more vehicle and no new rule about who owns it. §12.3 names the save and protocol change.

An unlocked list is per farm. A guest who joins sees what the farm has opened; a guest does **not** get a free skip of the first visit for a zone the farm has not opened.

### 8.2 The shuttle (day trips)

- **Shuttle license** at lab level 20 (§7.2). A real quest step gives it (a short exam at the bench with Vance) [PLACEHOLDER].
- **The fee:** a fare per person for a day trip, about 40 CR [PLACEHOLDER].
- **Launch windows** (real science, lightly): Phobos orbits Mars in 7 h 39 min, faster than Mars turns, so it crosses the sky about every 11 hours, about twice a sol. Deimos is slow: it stays up for about 2.5 sols, then is down for about 2.5, a cycle of about 5.4 sols. A shuttle can only leave and land with its moon up. [ASSUMPTION] The terminal shows the next window.
  - **Phobos**: a window about every 11 game hours, so about two a day, at times that drift [PLACEHOLDER].
  - **Deimos**: open for about 2.5 days, then shut for about 2.5. A trip must be planned inside the open spell. [PLACEHOLDER]
  - **Hullabaloo** (slice 427): open every day from 09:00 to 13:00, 6 h there and back, after someone on the farm has been to Phobos. [PLACEHOLDER]
  - Ryan's decision text stays as he said it (day trips with a fee, plus expeditions); this is the in-game reading of it.
- **Missing a window** means waiting for the next one (a Deimos miss may mean days: plan, or camp, §6.2): more time away, not a penalty, and at night the recall (§6) fetches you from the surface if you are inside it.
- A day trip cannot run past the recall (02:00). A trip that does should be an expedition.

### 8.3 Expeditions (multi-day)

- For certain quest lines (a long search, a site survey, a transport job for OIRM), an **expedition permit** (lab level 30 [PLACEHOLDER]) opens a trip of 2 to 3 days [PLACEHOLDER] with a camp spot (§6.2).
- The quest sets the length and the supplies. The lab keeps drifting at home (§9) so the trip must be planned.
- **Never by accident.** The player always sees the length and the cost, and the quest can be abandoned at the camp.

## 9. The lab while you're away

Ryan chose: the lab drifts as it does now; robots, sprinklers or a friend at home cover it; plus a quest reward or paying an NPC to tend it for a day (decision 11).

### 9.1 What drifts

The same things as today: instrument drift (the clock runs), plants needing water, the 5-day audit, recalls. **Nothing about the lab pauses for a trip.** That keeps the metrology honest and gives the trip a cost. A zone day of 12 game hours means a few instruments will come due. [ASSUMPTION]

### 9.2 What covers it

| Cover | Does | Does not |
|---|---|---|
| **A friend at home** (co-op) | Anything a player does | |
| **Robots** | Water, collect spool, calibrate, per their cards (`data/robots.json`, `equipment_skills_robots.md`) | Anything they have no card for; they never calibrate themselves |
| **Sprinklers** [ASSUMPTION, NEW] | Water the plot on a timer, so the plants live while you are away | Anything else; a cost per day in water |
| **The helper (§9.3)** | Waters, collects spools (feeding the spiders waits for a code path) | Calibrate: a helper's bench check is **not traceable** [ASSUMPTION] |

### 9.3 Hire a helper

- **Who:** a new hire, the lab sitter: a new character, name and look [PLACEHOLDER]. Not Lin and not Chet (Ryan, section 14.1).
- **Cost:** about 40 CR a day [PLACEHOLDER], paid from the shared wallet, from the dome console's "tend the lab" line.
- **What she does** for one game day: waters the plants, feeds the spiders, collects the day's spools and logs "kept in good order". **She does not calibrate**: a traceable calibration needs a person at the bench, and the as-found must be honest.
- **She is not a robot and has no body.** She is booked from a terminal. She says something; you get a phone line at the end of the day (Dispatch voice).
- **Tie to quests:** several lines can give a **free helper day** as a reward (next).

### 9.4 A quest reward version

The one-use rewards system already holds the shape: `one_use_rewards` in `data/quests.json` (id, name, holder, a percent, lines). A new reward **`lab_sitter`**, holder **farm**, text "(the sitter) minds the lab for one day, free", used when the helper is booked [PLACEHOLDER]. It needs no percent. This is a data change plus one more kind of use, which the data check (`one_use`) would learn. [ASSUMPTION] It is a good prize for the first deep quest of a zone, since it is the thing a first trip most needs.

### 9.5 Co-op at home and away

- One friend stays and tends the lab; the other goes (Ryan's "like mining in Stardew"). Nothing in the lab depends on who is where.
- Lab XP (shared) is fed by the home player's bench work; a zone trip feeds the **traveller's** personal skills (Earthworks for digging, Husbandry for a tarantula, Field Ops for driving) and **quest points**.
- Credits are shared (shared wallet) so the traveller's finds pay for the home player's work. This matches the existing rule.

## 10. Rewards and quest tie-ins

### 10.1 Coming home

| Find | Where it goes at home |
|---|---|
| **Rare tarantulas** | A **dome habitat**: a terrarium sized for the species, with temperature and humidity set to its needs (`ideal_temp_c`, `ideal_humidity_pct`). A moon-adapted tarantula may have a *wider* band [PLACEHOLDER] since it adapted in service tunnels. |
| **Gauge blocks** | Toward the 81-piece set. Today `found_blocks` lists farm cells and each piece's size and grade come from the farm's seed. **Decided and built (slice 192, `[ASSUMPTION]`):** `GaugeSet.cache_cell(world_seed, found, candidates)` picks the first unfound buried block among the caller's candidates (`MineDepth.block_cells`, sorted `(x, y)`), returning `null` once all 81 sizes are held (no duplicate or grade upgrade is claimed). Exotic low-expansion blocks (§14.1 answer 11) are **built** for finding: `LowExpansionBlocks` puts them in one find a day at most on Phobos and Deimos depth 1. Their longer interval is a number in `data/gauge_blocks.json` that nothing acts on, because no gauge block comes due for calibration (Ryan, 2026-12-21: keep them as they are). |
| **Robot parts** | The robot builder (`build_robot`). Parts are a discount, or a card. |
| **OIRM samples** | A pod trip to OIRM; a certificate when it comes back (`certificates`). |
| **Ore and minerals** | The shared stock. |

### 10.2 Quest kinds and zones

Using the four kinds (story, lab, personal, daily) from `quests_levels_story.md` §5. The new checks a zone needs (`zone_visited`, `depth_reached`, `find_in_zone`) are NEW; a zone adds them to the engine's list (§5.3 there).

| Kind | What a zone gives it |
|---|---|
| **Story** | The tunnels already open Act II. A story beat may *start* in a zone but should have a version open without it [ASSUMPTION]. **Exceptions to say out loud:** the story puts the Larder on Phobos, and `quests_levels_story.md` §3.4 puts it at lab level 60, above the Phobos band (21 to 40) and level with the late-game zones. Either the Larder gets a non-Phobos way in, or it is an exception (Open question 10). The Station's Last Log and The Test Pod below are the same: each needs a non-zone version, or is an exception. |
| **Lab** | A job for the lab: bring back a sample, run a field calibration at depth. Shared lab XP and credits. |
| **Personal** | A favor or a challenge for one player: catch a tarantula, reach a depth, find a block. Personal XP, quest points, keepsakes. |
| **Daily** | A small ask per zone per day: "bring back 3 vent samples" [PLACEHOLDER]. |

**Bands for the two deep places (slice 62).** Phobos deep station takes the Phobos band (21 to 40, `zones.json`). The Larder is not a zone: it is a lab-level area at lab level 60 (`larder.md` section 2), so it follows the lab level, not the Phobos band, and gives **no zone XP**. Its quest (`larder`) is a lab quest paying lab XP (about one level at 60) and credits [PLACEHOLDER]. The band table above is unchanged.

### 10.3 Example quests per band [PLACEHOLDER names and numbers]

| Band | Kind | Example | Giver | Reward |
|---|---|---|---|---|
| Lava Tubes (5 to 20) | Story | **Beacon Run.** Place three beacons in the tubes so the rover can hold line of sight (Orin's penance) | Orin | Quest point, XP certificate |
| | Personal | **Cool Hand.** Pass a vent twice without losing instrument drift | Orin | Field Ops XP |
| | Daily | Three vent samples | Orin | Credits |
| Aquifer (8 to 24) | Lab | **The Sump Sample.** Bring brine for OIRM and take it there | Vance | Lab XP, a certificate |
| | Personal | **Dry Boots.** Cross the flooded depth with the pump | Vance | Earthworks XP |
| Mine (12 to 30) | Lab | **Old Props.** Shore the first depth, repair the lift | Bram | Lab XP, a **helper day** |
| | Personal | **The Colonist's Set.** Find three blocks the farm has not found | Bram | Earthworks XP, a keepsake |
| Ice Caves (18 to 35) | Lab | **A Core to Certify.** Bring a layered ice core to OIRM | Vance | Lab XP, certificate |
| | Personal | **Cold Calibration.** Check a probe at depth, then at the lift | Odalys | Calibration XP |
| Phobos (21 to 40) | Story | **The Station's Last Log.** Reach the old research desk (zone-only: an exception, see §10.2) | Odalys | Quest point, XP certificate |
| | Personal | **Strays.** Catch one escaped station tarantula in a warm service tunnel | Odalys | Husbandry XP, a new species |
| | Lab | **Window Dressing.** Bring back a field-calibrated gauge before the window | Vance | Lab XP |
| Deimos (26 to 50) | Personal | **A Quiet Crate.** Open a smuggler's cache with Kestrel's proof | Kestrel | Husbandry XP, a new species |
| | Story | **The Test Pod.** Find the terraform pod whose air is still warm and wet (zone-only: an exception, see §10.2) | Kestrel | Quest point |
| Camp-out line (any) | Personal | **Two Sunsets.** Survey the shaft over a night at the camp | Orin | XP certificate |

Each quest names a giver already in the cast. The one with no easy home (Phobos escapee and the pod) is the part Ryan most wants to tune.

## 11. Late game: lab levels 50 to 99

Ryan chose all three: far Mars sites, the asteroid belt and the outer moons (decision 12). Sketched lightly. **No story beat sits above 60**; these are for repeatable work, prestige and cosmetics.

| Area | Lab level band | One-line idea | Hazard flavor | Find flavor |
|---|---|---|---|---|
| **Valles Marineris** | 50 to 62 | A canyon system; layered rock on both walls | Wind, long drives, thin air | Old sediment samples, layered rock. Built, slice 30 (hub and depths 1-2), depths 3-4, slice 122 |
| **Olympus Mons caves** | 55 to 70 | Lava tubes at a larger scale, a cousin of the Lava Tubes | Heat, scale, getting lost | Mineral veins, big skylights |
| **Polar caps** | 60 to 72 | The cap itself: spiral troughs, layered ice | Cold, white-out | Ice cores of old climate. Built, slice 44 (hub and depth 1), depths 2-3, slice 121 |
| **Asteroid belt** | 48 to 62 (slice 1180; was 70 to 85) | A mining outpost between rocks; a different calibration problem (almost no gravity) | Drift in the real sense, vacuum, debris | Metal samples, a spider farm in a tin can [ASSUMPTION] |
| **Outer moons** (Europa/Ganymede-style ice) | 57 to 75 (slice 1180; was 85 to 99) | Ice shells over oceans, radiation, a long way from home | Radiation, cold, a long trip home | A prestige tarantula and a prestige standard [PLACEHOLDER] |

- Real science, lightly: belt rocks are very far apart and gravity there is almost none. Europa and Ganymede are real ice-covered worlds. Jupiter is about 35 to 55 light-minutes from Mars, so radio delay is minutes, not days; **travel time** is a separate thing and is long, so these trips are multi-day by nature (expeditions, §8.3). Shallow liquid groundwater on Mars is speculative; the Aquifer is fiction in that sense.
- Everything here is **optional** and reuses the zone frame: a hub, depths by seed, hazards as time/items/wear, soft gates, fast travel after the first visit.
- The doc does not design these yet. §13 ends with them on purpose.
- The belt and the outer moons are now designed in `docs/design/belt_and_outer_moons.md` (slice 46, a proposal until Ryan answers its questions). **Deliberate change to the fast travel line above:** they do not get fast travel after the first visit. Every trip is a booked long haul with an outbound window and a return window (see §3.1 and Question 5 of that doc).

## 12. Technical approach and co-op

Ryan chose: anyone, anywhere (decision 3). That means **the host must simulate several areas at once**, with players in different zones.

### 12.1 The hard point

Today a co-op farm keeps one farm scene running on the host. Guests in other scenes (the dome, the tunnels) are supported by simple rules (§0.3), but nothing runs two *worlds* with their own rules (hazards, finds, depths) side by side.

### 12.2 Proposed approach [ASSUMPTION]

- **Plainly:** the game runs **one current scene** per PC (`SceneSwitcher`). Several live 3D zones on one PC would need separate `World3D`s or `SubViewport`s, which nothing here does. So the host does **not** run zone worlds. It runs **pure zone rules** (is the zone open, does the find exist, is it taken, what does the hazard cost), like the Sentinel catch is guarded in `GameState`, plus **seed functions** for layout. The 3D scene for a zone exists only on the PC of whoever is standing in it.
- **A zone is its own scene** (a hub) plus generated depths, loaded **only on the PC of a player who is in it.** The host's rules know every player's zone and depth; its 3D scene is only its own player's.
- **Everything is derived from the seed**, as `OrePocket`, `PitWater` and the daily asks already do: the layout, the finds and the hazards come from (farm seed, zone, depth, day). Every PC computes the same zone from the same inputs. The host does not need to send a world.
- **Commands go to the host**, like `dig` and `till` do today: a guest in a zone sends "take find 7 at depth 3" and the host checks it (the zone is open, the find exists, the player is there, the find is not taken) and answers. This is the existing farm-command pattern, with a zone and a depth added to the address.
- **Layout uses the project's own integer hash, not Godot's RNG**, so every PC builds the same depth.
- **What the host saves:** which finds were taken (per zone, per day), the lifts repaired, the camps used, what is unlocked, who is where. Nothing else.
- **Hazard state, one by one:**

| State | Kind |
|---|---|
| A dropped item lying in a depth | **Synced** while the depth is occupied; **daily-reset** (gone at 06:00) |
| A collapsed room, a flooded low room | **Daily-reset**, from the seed; no save |
| A cleared rockfall, a shored room, a shut valve | **Synced** to others in the depth; **daily-reset** |
| A taken find | **Saved** (per zone per day) |
| A repaired lift, an unlock, a used camp | **Saved** (permanent for the farm) |
| A vent cycle | Pure function of the clock; not stored |

- **A cap:** at most a few zones occupied at once [ASSUMPTION], because a farm has a few players.
- **Presence:** the host tracks each player's place (`farm`, `dome`, `zone_id` plus depth). **This model comes before the first depth** (§13).

### 12.3 Technical risk (marked clearly)

| Risk | Why | Mitigation |
|---|---|---|
| **Host load** with players in 2 or 3 zones | Rules and seed work per zone; no extra 3D world on the host | Pure host-side rules; the 3D scene only on the occupant's PC; a cap on occupied zones |
| **Consistency** between PCs | Procedural depths can drift if any input differs | Seed only; no float chance in the layout; the same rule as `PitWater` ("no chance in it") |
| **A guest drops mid-trip** | They are in a zone that is not theirs | The host forgets their place; the guest's finds were kept at pickup |
| **Join late** | A guest joins while a friend is in a zone | The farm sends the zone's taken-finds list at join, as it sends the farm's |
| **The rover is in one place** | Today one saved flag, `rover_in_tunnels`, says where it is | A **field rover per zone** at its pad, or on foot [ASSUMPTION]. This means **generalizing `rover_in_tunnels` to a zone id**: a **save change and a protocol change** (it is a synced and saved field). "The farm rover goes with the fast-traveller" would strand the home player (§8.1). **Open question 7** |
| **Save size** | Taken finds per zone per day grow | Keep only today's list and the permanent unlocks |

### 12.4 The day's end with players in different places

The all-in-bed rule stands (`CoopBeds`): the day ends when everyone is in bed, and waits just short of 06:00 for whoever is up.

- A player **in a zone at 02:00** is rescued (§6) and counted in bed.
- A player **at a camp** is in bed when they choose to sleep (§6.2).
- A player **on the farm** goes to bed as now.
- `CoopBeds.scene_refusal` must learn two things: a camp is a bed, and a zone's recall is an auto-bed. This is the one change to the existing rule. [ASSUMPTION]
- Alone, going to bed in a zone is refused except at a camp; the recall does the rest.
- When someone drives the farm's rover out of a zone, everyone there rides home with it, at whatever depth they were. A player on foot in a crawlspace or asleep at the camp stays: they get home with E, and if 02:00 finds them there the recall is free, since the rover was driven off without them. [PLACEHOLDER]

## 13. Build order (small PRs, one job each, smallest first)

Each PR logs its decisions in `docs/decisions.md` and names its placeholders.

1. **The recall.** The 02:00 rescue (50 CR plus some carried ore, finds kept, rover brought home) and a 00:00 warning, working in the **existing tunnels**. A phone line; the player wakes in bed. Tests for the cost and the day's end. No new area. (The whole first rule of Ryan's decision 2; it works today.)

   *Built 2026-11-26 (feat/tunnel-rescue):* `TunnelRecall` plus `GameState` hooks and `CoopBeds.recall_to_bed`; numbers in `economy.json` `tunnel_recall` [PLACEHOLDER]. Host and solo only at first; guests are now rescued too (see the guest rescue note below). See decisions.md, 2026-11-26.
2. **Zone data.** `data/zones.json`: id, name, band, hazards, finds, hub scene, entrance. A data check. No scene. The tunnels get a row.

   *Built 2026-11-26 (feat/zone-data):* `data/zones.json` (11 rows: the six zones of §2 and the five far sites of §11, bands as in the doc) read by `ZoneData` (`scripts/world/zone_data.gd`: `ids`, `zone`, `band`, `zones_for_level`, `hub_scene`, and a `problems` check); `tests/test_zones.gd` runs the check. The tunnels row is `lava_tubes`, hub `res://scenes/basalt_tunnels.tscn`; the other hub scenes are empty. Ids, hazard and find words and the far-site entrances are [PLACEHOLDER]. See decisions.md, 2026-11-26.
3. **Soft-gate warning.** The terminal and lift line from §7.1, and the lab-level rows of §7.2 in `lab_gates`. Works on the tunnels.

   *Built 2026-11-26 (feat/zone-soft-gate):* `ZoneData.warning_text(zone_id, lab_level)` (pure; `warning_for(row, level, deep_level)` underneath) gives the section 7.1 line or "". At the tunnel mouth the first E under lab level 5 shows it on the phone log and a second E (or leaving the pad) answers; a guest is asked on its own screen before the command is sent, so no protocol change. The 13 section 7.2 rows are in `lab_gates`, all `built:false`. Words in `data/zones.json` `warning` [PLACEHOLDER]. See decisions.md, 2026-11-26.
4. **Zone address and presence model.** The host tracks each player's place (`farm`, `dome`, `zone_id`, depth); the phone shows it; `rover_in_tunnels` becomes a zone id (a save and protocol change). Pure rules, no new scene. **Needs a second reviewer.** Everything below depends on it.

   *Built 2026-11-26 (feat/zone-presence):* `GameState.rover_zone` ("" = farm, else a `data/zones.json` id) is saved and synced; `rover_in_tunnels` stays as a computed yes/no over it (not saved). `ZonePresence` (`scripts/world/zone_presence.gd`) holds the pure rules: `problem(place, depth, about, sender, players)`, `for_scene`, `label`. A player reports its place with the `report_place` command when its scene changes; the host keeps `GameState.player_places` (not saved), forgets a player who leaves, and sends the table to guests inside the clock. The F7 co-op page says where each player is. `CoopSession.PROTOCOL` 16 to 17. The recall still rescues host and solo only; presence now makes a guest rescue possible (next PR). See decisions.md, 2026-11-26.
5. **Lava Tubes hub.** The tunnel mouth stays the entrance. Orin's beacon rack, a notice board and the quest Beacon Run. No generated depth yet.
   *Built 2026-11-26 (feat/lava-tubes-hub):* In the existing tunnels scene, no new scene. `LavaHub` (`scripts/world/lava_hub.gd`, pure) holds the rack, board and three beacon spots (cells of `TunnelRock`) and the one `place_problem` rule; `LavaHubProps` draws them from primitive meshes. `GameState.beacons_placed` is saved (SAVED_LATER, so old saves load with none) and shown to guests through `FarmSync.SHOWN_BY`; the host-run `place_beacon` command checks the spot and that the player is in `lava_tubes`. Beacon Run (`data/quests.json`, story, Orin, farm scope, lab level 5) uses the new `beacons_placed` check; the board only reads the quest, since quests accept themselves. `CoopSession.PROTOCOL` 17 to 18; the host also checks Beacon Run is taken and the rover is in reach. The rover's uplink and line-of-sight rules are not touched. All numbers and Orin's lines are [PLACEHOLDER]. See decisions.md, 2026-11-26.
6. **First depth generator.** Depth 1 from the integer hash (farm seed, zone, depth, day); taken finds saved per day. This is the first full PR a player sees.

   *Built 2026-11-26 (feat/lava-depth-one):* `ZoneDepth` (`scripts/world/zone_depth.gd`, pure) makes depth 1 of `lava_tubes` from a 32-bit integer mix of (farm seed, zone, depth, day), never Godot's random numbers: three room slots, each a hand-made 7x5 piece picked and maybe mirrored by the hash, a landing by the way in, and a trunk with two side passages whose height the hash moves, so a new day is a new map. Two finds in each room and one on the landing (ore, minerals and samples only), always on floor, reachable and never on the start. The way down is a hatch in the hub (cell 8,16); the way up is the existing exit pad, now "WAY UP" below. The depth reuses the tunnels scene built from `TunnelRock.grid()`, so no new scene and no new art (`ZoneDepthProps`, primitive meshes). `take_find(find_id)` is a host-run command (zone and depth by `place_of`/`depth_of`, the find is there today and not taken, the shared rover is in reach with 1.5 m of slack); the reward goes to the shared stock. `GameState.finds_taken` (`{zone: {day, ids}}`) is a SAVED_LATER field, pruned to today, shown to guests on `finds_changed`. `CoopSession.PROTOCOL` 18 to 19; `ZonePresence.MAX_DEPTH` 0 to 1. See decisions.md, 2026-11-26 (Zones step 6). Not yet: hazards, lifts, depths 2 and 3, fast travel, rescuing a guest left below.
7. **Fast-travel terminal.** The list of unlocked hubs, after a first visit. **Depends on Open question 7** (field rover per zone, or on foot); no rover answer is built before Ryan picks.
   - **Built (step 7).** The terminal is the dome console (`FastTravelConsole`, a `FastTravelUI` overlay like the quest board). Fast travel uses a field rover (`TUNNEL_ROVER`) and leaves the farm rover home; the way home is the dome (`leave_zone`). The first real-entrance visit still lends the farm rover (`rover_lent`); that is an open question for Ryan. A player who quits in a zone continues in the zone. Guests in a zone at 02:00 are not yet rescued (the next change). Arrival choices (re-park when nobody is below, the soft-gate warning) are [PLACEHOLDER]. Protocol 21.
8. **Hazard system.** Time, items, wear; heat in the Lava Tubes (vent cycle, instrument drift multiplier). One hazard.

   - **Built (step 8).** `ZoneHazards` (`scripts/world/zone_hazards.gd`, pure): one or two vents on depths 1 to 3 of `lava_tubes` (`VENT_DEPTHS`, updated from depth 1 only in later slices), on floor in the trunk's two-wide stretch (cells x 11 to 12, y 7 to 12 on depth 1; x 11 to 12, y 5 to 11 on depths 2 and 3, `DEEP_TRUNK`), from the same integer hash as the depth (tags 300 and up), never on the start, the way up or a find, never in neighbouring rows, and only where a BFS with the vents shut still reaches every floor cell. A vent never blocks: the rover can drive through it. Its cycle is a pure function of `GameClock.elapsed_days` (hot 40 game min, cool 60, a per-vent phase from the hash), so nothing of it is stored or sent. A primitive vent prop glows by the cycle (full while hot, half in the last 10 min before it heats) and `ZoneHazards.hint()` / `BasaltTunnels._watch_vents()` (`scripts/basalt_tunnels.gd`) log "hot, cools in N min" as the rover nears. Entering a hot vent sends the host-run `enter_vent(vent_id, layout_day)`: the host checks `place_of`, `depth_of`, `rover_depth`, the vent is one of today's and hot at the host's clock, and its copy of the tunnel rover is in the vent's cell (1.5 m of slack). It sets `GameState.zone_heat_trip` (host-only, not saved) and the phone says so once. While it is on, `add_rover_usage` feeds the steering encoder and the tire gauge twice the metres: only the wear that is already there is multiplied, no reading is changed and there is no new instrument. The wheel nuts' count is not wear and is not multiplied. The trip flag clears whenever `rover_zone` changes (the mouth out, `bring_rover_home`, the last one out by `leave_zone`, a released field rover, the rescue, a new trip) and on a load. A leave or rescue while another player stays below leaves the rover where it is, so the flag stays: it is per rover trip. `CoopSession.PROTOCOL` 21 to 22 (a new command). **Not built (follow-up): the 20 game minute time cost of section 5.** Advancing the shared clock mid-trip meets the 02:00 recall, `waits_within` and the other players' clocks; only the drift half is built. Every number is a [PLACEHOLDER]; see decisions.md, 2026-11-26 (Zones step 8).
9. **Depths 2 and 3, the lift and the checkpoint.** The repair, the daily reseed, the lift (once, not repeated elsewhere).
   - **Built (step 9).** `lava_tubes` has depths 1 to 3 (`ZoneDepth.MAX_DEPTH`, `ZonePresence.MAX_DEPTH`). `ZoneDepth.layout` is data-driven (`PLANS`: room slots, carved passages and cross passages per depth) from the same integer hash of (farm seed, zone, depth, day); depth 1 is byte for byte what it was (pinned in `tests/test_zone_depths.gd`) and depths 2 and 3 are different floors on the same day. Finds are `d<depth>_f<n>`, so `finds_taken` needed no migration. Each depth but the last has a hatch (cell 11,13) and every depth a WAY UP pad that goes up one depth (depth 1's to the hub); `change_depth` is host-run, one step at a time, the rover goes with you. Depth 3 is the lift depth (every third, `LIFT_EVERY`): a primitive lift prop at its entrance and at the hub, broken until `repair_lift` (host-run, one time, 100 CR and 2 ore from the shared wallet and stock, refused if short or if the player is not at depth 3 by the lift). `lifts_repaired` (zone -> depths) is saved (SAVED_LATER), shown by FarmSync (`lifts_changed`) and permanent. Repaired, `use_lift` takes the rover from the hub straight to depth 3's entrance and from depth 3 up to the hub, free, with the same host checks as `change_depth`. `deepest_depth` (zone -> depth) is saved and synced and shows as one line on the phone's contract row. Depths 2 and 3 reseed at 06:00 like depth 1 (the settle and the scene resync were already depth-generic) and the 02:00 rescue works from them. Vents were first on depth 1 only; they later spread to depths 2 and 3 (`ZoneHazards.VENT_DEPTHS`, see step 8). `CoopSession.PROTOCOL` 22 to 23. Every number is a [PLACEHOLDER]; see decisions.md, 2026-11-26 (Zones step 9).
   - **Built 2026-11-27 (feat/lava-deep, deep Lava Tubes).** Depths 4 to 6 [PLACEHOLDER] of `lava_tubes` (`ZoneDepth.MAX_DEPTH` and `ZonePresence.MAX_DEPTH` 6 for the Lava Tubes only; other zones have their own most and the moons 0). New `PLANS` rows from the same integer hash; depths 1 to 3 are byte for byte as before (pinned in `tests/test_zone_depths.gd` and `tests/test_lava_deep.gd`), except depth 3 now has a hatch (cell 11,13). Depth 6 is the last (no hatch) and has the second lift (`LIFT_EVERY`), broken until `repair_lift` (200 CR and 4 ore [PLACEHOLDER]); repaired, `use_lift` goes hub to 6 (it skips 3). **Hard gate (section 7.2 row 10):** `change_depth` (to any deep depth, either way among them), `use_lift`, `repair_lift` at 6 and `take_find` below 3 refuse unless the lab level is at least 10 (the existing `lava_tubes_deep` row, now `built: true`) and the depth 3 lift is repaired; the reply says what is missing and nothing moves. Deep finds pay more: per level below 3, +1 crystal ore on ore, +8 credits on a mineral, a sample +1 ore every second level and +4 credits [PLACEHOLDER], through the existing `take_find`. **Loose basalt (updated 2026-12-06, slice 188, `[ASSUMPTION]`):** each day the hash drops one rockfall across a side passage on depths 4 to 6; a rockfall that would cut floor off is skipped (BFS), and every room has two passages to the trunk. Going down (`change_depth`) into a deep Lava depth whose fall is not cleared today knocks the rover's steering once per player per depth per day (`BASALT_KNOCK_M = 400.0` [PLACEHOLDER], `basalt_knocked` saved/pruned, host-only); `clear_loose_basalt` drills it clear at `"beside"` for `BASALT_CLEAR_ORE = 2` crystal ore [PLACEHOLDER] (`basalt_cleared` saved per depth, synced via `lava_changed`, prompt `"Drill it clear (2 ore)"`), opening the cells back to floor for the day (`ZoneDepth.layout(..., cleared)`). Depths 4 to 6 have no vents (`VENT_DEPTHS` is `[1, 2, 3]`). `CoopSession.PROTOCOL` 99. See decisions.md, 2026-11-27 (feat/lava-deep) and 2026-12-06 (feat/lava-loose-basalt).
   - **Built 2026-11-28 (feat/olympus, slice 31; breakdown blocks slice 111).** The Olympus Mons caves are a built zone (`scripts/world/olympus_depth.gd`, `scripts/world/olympus_hub.gd`): a huge skylit hall, depths 1 to 2 by seed (`OlympusDepth.MAX_DEPTH = 2`), breakdown blocks from depth 2, heat on the shared exposure clock (`ZoneExposure`), a marker and a "back to skylight" phone heading, a 3 h first drive, a soft gate at level 55 and the lab quest "Three Veins" (`data/quests.json`). See decisions.md. All numbers are [PLACEHOLDER].
   - **Built 2026-11-28 (feat/valles, slice 30; depths 3–4 slice 122).** Valles Marineris is a built zone (`scripts/world/valles_depth.gd`, `scripts/world/valles_hub.gd`): hub scene, depths 1 to 4 by seed (`VallesDepth.MAX_DEPTH = 4`, no lifts), depths 3–4 behind `valles_deep` (lab level 56, `built: true` in `data/skills.json`), wind, thin air (reuses `ZoneExposure`), a 2 h first drive, a soft gate at level 50, the lab quest "Layer by Layer", and daily ask `daily_vance_core` (`data/quests.json`). See decisions.md. All numbers are [PLACEHOLDER].
   - **Built (slices 44 and 121).** Polar Caps (`scripts/world/polar_depth.gd`, `scripts/world/polar_hub.gd`): hub of spiral troughs, depths 1 to 3 (`PolarDepth.MAX_DEPTH = 3`, no lifts), depths 2–3 behind `polar_caps_deep` (lab level 66, `built: true` in `data/skills.json`), cold (`ZoneExposure`), white-out (`PolarDepth`), and a 4 h first drive. All numbers are [PLACEHOLDER].
10. **Co-op hardening.** Two-PC test of players in different zones, late join, a guest dropping mid-trip. **Highest-risk PR; second reviewer and a two-PC test.**
   - **Built (step 10).** The host-run zone commands were audited for players in different places, a late joiner and a guest who drops. Fixed: a guest who drops while the last one in a zone sends the rover home (`forget_place` calls `bring_rover_home`: the lent rover to the pad, a console field rover released, its heat trip and lease gone), where before the rover stayed out with nobody on the farm able to reach it; and `take_find` and `place_beacon` now read the rover from `_rover_pose_now` like the vents and the lift, not from a save of the host's own rover. Tests in `tests/test_zone_coop.gd` (real loopback sessions): different depths at once, a late guest told the finds, lifts, deepest depth, beacons, rover and places, and a guest dropping with the lease, the place, the rover and the beds. `docs/playtest.md` has a two-PC checklist. Review round 1 added: the rover also comes home when the last one on the trip drops from the dome or the host stops hosting, guest `move_rover`, `catch_sentinel` and `set_rover_lights` are held to the sender's place, a rover pose with an old epoch is dropped, and the day waits for the rover to be home. No protocol change (stays 23). **Not covered:** the real two-PC run, which is still to do.
   - **Built (guest rescue).** At 00:00 and 02:00 the host also handles every guest its `player_places` table has in a zone: a warning on that guest's own phone (the new `RECALL` message), and at 02:00 `rescue_from_tunnels(guest)` plus `CoopBeds.recall_to_bed(guest)`, then the guest's screen leaves the zone for the farm. Once a day per player; 50 CR per rescued player [PLACEHOLDER]; ore taken once per trip (the baseline moves after a take) [ASSUMPTION]; the rover comes home only when nobody is left on the trip, and a guest in the dome on the trip also keeps the mouth shut. A guest who left the zone since the warning, or dropped, is not charged. `CoopSession.PROTOCOL` 23 to 24. Tests in `tests/test_guest_rescue.gd`. See decisions.md, 2026-11-26 (the 02:00 rescue for guests).
11. **Helper and the reward.** The new-hire lab sitter tends the lab; the `lab_sitter` one-use reward.
   - **Built (step 11).** The sitter is data (`data/economy.json` `lab_sitter`: name "Dana Pike" [PLACEHOLDER], fee 40 CR [PLACEHOLDER], every line of text) and `LabSitter` (`scripts/world/lab_sitter.gd`: the pure rules). `book_lab_sitter` is a host-run command a guest can send (`FarmCommands.ACTIONS`), from the dome console panel. It refuses away from the dome, when she is already booked, and when the shared wallet is short; it takes the fee once, or spends a held `lab_sitter` reward instead (free), and books her for the next day [ASSUMPTION]. The booking (`GameState.lab_sitter`: day, watered, spools) is saved (`SAVED_LATER`, old saves have none) and shown to guests (`FarmSync.SHOWN_BY`). On the booked day she waters (a set-point trim to each plot's target, the code robots and players use, `adjust_setpoint`) and collects spools (`collect_spool`, `collect_enclosure_spool`, as the Manager, no skill XP; the shared lab XP still counts). At the next rollover she does it once more, a Dispatch-voice phone line says what was done and the booking clears. She never calibrates and never touches a drift or as-found reading. **Left out:** feeding the spiders, since no code path feeds a spider today (to do when one exists). `lab_sitter` is in `one_use_rewards` (farm, no percent) and the one-use data check now knows it (`QuestEngine.one_use_problem`); no quest pays it yet (Beacon Run is not an obvious fit). `CoopSession.PROTOCOL` 24 to 25. **Several days (`feat/sitter-days`, docs/decisions.md 2026-11-28):** one booking may cover 1 to 3 days in a row [PLACEHOLDER], 40 CR a day [PLACEHOLDER] all taken at booking with no longer-run discount [PLACEHOLDER]; the booking is `{ day, days, paid, watered, spools }` (old saves mean one day); she tends at each booked 06:00 and reports once after the last day. The host-run `cancel_lab_sitter` refunds the full fee of each day not yet started [PLACEHOLDER], never a worked day and never the free reward day. The reward is still one free day and cannot stack. `CoopSession.PROTOCOL` 45 to 47.
12. **Camp-outs.** The camp spot, supplies, and `CoopBeds` learning that a camp is a bed.
   - **Built (step 12).** `Camp` (`scripts/world/camp.gd`, pure) holds a zone-to-cell table (`CELLS`: `lava_tubes` has (16, 12) on the hub, depth 0, which the 06:00 reseed never touches; a later zone adds one line), the rules and the words. `CampProps` (`scripts/world/camp_props.gd`) is a primitive tent, mat, bedroll and heater, shown only while the camp is open. The camp is shut until `camps_open` (zone ids, saved in `SAVED_LATER`, synced) holds its zone: a quest opens it. Two Sunsets (Orin, personal, lab level 5) carries a new `camp` key, so taking it calls the host-run `GameState.open_camp`, and its one step is the counter `camp_night` (a player's nights at a camp, no XP); it pays a 30 XP certificate. Supplies are bought with the host-run `buy_camp_supplies` at the hub (30 CR from the shared wallet, rover near the camp, at most 3 nights held; `camp_supplies` is saved and synced). Going to bed in a zone is now `GameState._go_to_camp_bed`: refused unless the camp is open, the player is at depth 0 of its zone with the farm rover parked near the camp (the host's check, with 1.5 m of slack) and a supply is held; it uses one supply and counts the night, then goes through `CoopBeds.go_to_bed`. Alone the day ends at once, with no fee and nobody moved; with friends in the camper counts in `in_bed`. A camper (`GameState.is_camping`: host-only `_campers` and in bed) is not warned at 00:00 and not carried out at 02:00, while everyone else below still is. `_campers` clears at 06:00, so the camper wakes at the camp, at depth 0, with the rover there; the depth reseed and the lab's drift at home are as for any night. A guest who drops while camped is forgotten by `forget_place`; a late joiner is given `camps_open` and the supplies with the farm. Going to bed elsewhere in a zone is refused as before, and `CoopBeds.scene_refusal` lets only an open camp's hub (first depth) through. The buy and the bed are used from the rover with the interact key at the camp. `CoopSession.PROTOCOL` 35 to 36 (a new command and the synced fields). **Built later (2026-11-28, feat/camps-aquifer-ice):** the Aquifer and Ice Caves camps (`Camp.CELLS` lines, `CampProps` in both hubs, per-zone night counters, the Ice Caves cold rule, Vance's The Sump Sample and Orin's A Night on the Ice). **Built later (2026-12-06, feat/camps-mine-polar, slice 189):** the Colony Mine `(14, 13)` and Polar Caps `(13, 16)` camps (`Camp.CELLS`, `CampProps` in `ColonyMine` and `PolarHub`, `take_mine_find`, Bram's `night_shift_in_the_mine` and Orin's `a_night_at_the_pole`, no cold rule for Polar Caps). **Left out:** a moon camp (one line in `Camp.CELLS`, with a prop), and a camp story beat. Every number is a [PLACEHOLDER]; see `docs/decisions.md` (2026-11-27, Camp-outs).
13. **Flooded Aquifer.** One PR: hub, depth 1, pump, water hazard.
   - **Built (step 13).** The Aquifer hub and depth 1, built from primitives (`scenes/flooded_aquifer.tscn`, `FloodedAquifer`, a subclass of the Lava scene through the `_build_zone` and `_zone_id` hooks). The sinkhole is built in code on the farm (`main_farm.gd`), not in the farm's .tscn, and works like the tunnel mouth (soft-gate warning under lab level 8, `rover_zone` set). `AquiferDepth` is separate from `ZoneDepth`, and the Lava Tubes are unchanged. Depths 1 to 6 (`AquiferDepth.MAX_DEPTH = 6`, `scripts/world/aquifer_depth.gd`, `scripts/world/flooded_aquifer.gd`, `feat/aquifer-deep`; the permanent basins on 2 to 6 are slice 89) come from the integer hash, reseed at 06:00, carve permanent flooded room basins on depths 2 to 6 (`_carve_chambers`), have lifts at depths 3 and 6 (100 CR / 2 ore at 3, 200 CR / 4 ore at 6), put depths 4 to 6 behind `aquifer_deep` (`built: true` in `data/skills.json`: lab level 14, pump, depth 3 lift), and finds go through the host-run `take_find`, which refuses a find across deep water. The pump is bought at the hub crate with a host-run buy and owned by the farm; pools are drained per day, saved (`pump_owned`, `pools_drained` in `SAVED_LATER`) and synced. **Pressure drop and wet pack are now built too (`feat/aquifer-pressure`):** each day every depth places one open seal (`"seals"`, `"s0"`..`"s2"`) at a side room's doorway from the integer hash; while open, `take_find` refuses that room's finds (checking reach and deep water first) until the host-run `shut_valve` closes it for today (free, within the pump's reach and host slack; `valves_shut` in `SAVED_LATER`, pruned to today and synced on `pump_changed`; drawn in `FloodedAquifer` from primitives with a valve wheel on a pipe stub, a thin water jet and a shallow floor sheet, cleared when shut, no colliders). When `take_find` succeeds in the Aquifer on a find that could only be reached by wading (`AquiferDepth.wades_to`, false once the shallow pool is pumped dry), the taker's first wet pack of the day (`packs_wet`, host-side in `SAVED_LATER`, pruned to today) spoils one shared `camp_supplies` ration if any are held and replies so to the taker. `CoopSession.PROTOCOL` 39 to 40. The Aquifer camp (`Camp.CELLS["flooded_aquifer"]`, `scripts/world/camp.gd`) and Vance's lab quest `the_sump_sample` (`data/quests.json`) are built. Vance's personal quest `dry_boots` is built too: take a find that can only be reached because a deep pool was pumped dry that day (`AquiferDepth.crosses_drained_pool`). **Left out (not built):** walkers in the Aquifer, and the time cost of pressure drops or a find drifting to the floor. FastTravel lists the Aquifer automatically after the first visit. The dome-console field rover reuses the existing leave path. The 00:00 warning and 02:00 recall cover the Aquifer. Every number is [PLACEHOLDER]; see `docs/decisions.md` (2026-11-27).
   - **Built 2026-11-27 (feat/aquifer-deep, PR 266, Aquifer depths 2 to 6; the permanent room basins are slice 89, `_carve_chambers`).** `AquiferDepth.MAX_DEPTH` 6 [PLACEHOLDER], from the same integer hash. Depths 2 and 3 are open; depth 3 has the lift to the hub (100 CR and 2 ore [PLACEHOLDER]), broken until `repair_lift`. Depths 4 to 6 are behind the `aquifer_deep` gate (now `built: true`; lab level 14 [PLACEHOLDER], the pump, and the depth 3 lift repaired), checked in `change_depth` both ways among them, `use_lift`, `repair_lift` at 6 (200 CR and 4 ore [PLACEHOLDER], needs the lift at 3 first) and `take_find` below 3; a saved rover found there with the gate shut loads at depth 3's start. Pools, valves and seals are stored by depth (`AquiferDepth.storage_id`: plain at depth 1, `d<n>_<id>` below), so one depth's pump leaves the others wet; the save shape is unchanged. Water is deeper and more common going down; finds pay more the deeper, and depths 4 to 6 add a sealed gauge-block case. **Built 2026-12-06 (slice 192, `[ASSUMPTION]`):** taking a deep sealed `"case"` now also claims the next missing set piece via `GaugeSet.cache_cell` (through `_find_block_at`, replying `"The case holds a gauge block your set was missing."` [PLACEHOLDER], combined with the wet-pack reply if wading) in addition to its ore and credits, and pays only ore and credits once all 81 sizes are held; exotic low-expansion blocks are **not built**. One wet pack per player per day across depths [PLACEHOLDER]. Look: the Aquifer's own primitives, the lamp 8 % dimmer a level (floor 50 %) and an extra mineral streak every second level, no new lights. No new command or field, so `CoopSession.PROTOCOL` stays 42. See decisions.md, 2026-11-27 (feat/aquifer-deep).
14. **Abandoned Colony Mine.** One PR: hub, gate key quest, collapse hazard.
   - **Built 2026-11-27 (feat/mine-deep, Mine depths 2 to 6).** `MineDepth.MAX_DEPTH` 6 [PLACEHOLDER]. Depths 2 and 3 are open; depth 3 has the lift to the hub (100 CR and 2 ore [PLACEHOLDER]). Depths 4 to 6 are behind the `mine_deep` gate (lab level 24 [PLACEHOLDER] and the depth 3 lift), following the every-third-depth lift rule. More rockfalls going down, finds pay more, the decor a little darker each depth, all [PLACEHOLDER]. Shored rooms and the case are kept per depth. See decisions.md.
   - **Built (step 14).** The sealed gate on the plateau road is built in code in `main_farm.gd` (pad `MINE_PAD`). Sealed, it says so and does nothing else. Open, it gives the soft warning under lab level 12 [PLACEHOLDER] that still lets you in, sets `rover_zone`, and the Mine joins FastTravel after the first visit. One field, `mine_gate_open`, is saved (`SAVED_LATER`) and synced. Bram's gate-key quest, The Gate Key (kind lab, lab level 10 [PLACEHOLDER], one step: mine two fissures; reward 80 CR, 150 lab XP and a `mine_gate` key [PLACEHOLDER]), opens it through the host-run `open_mine_gate()`, which is also the tested fallback. The hub and depths 1 to 6 (`MineDepth.MAX_DEPTH = 6`, `scripts/world/mine_depth.gd`, `scripts/world/colony_mine.gd`, `feat/mine-deep`) are `scenes/colony_mine.tscn` and `ColonyMine`, a subclass of the Lava scene (as the Aquifer is), built from primitives; the separate `MineDepth` class holds the rules, so the Lava Tubes and the Aquifer are unchanged. Depths 1 to 6 come from the integer hash and reseed at 06:00; depths 2 to 6 carve two-wide shafts and room pillars; the Mine has lifts at depths 3 and 6, depths 4 to 6 sit behind `mine_deep` (`built: true` in `data/skills.json`), and the finds go through the host-run `take_find`. The hazard: each day one or two of the three side rooms at depths 1–3 (two at depths 4–5, all three at depth 6) are behind a rockfall (from the hash), and the host refuses a blocked room's finds. The hub crate sells shoring props for crystal ore (2 ore each [PLACEHOLDER], shared stock), and `shore_room` spends one prop at the rockfall to clear that room for the day. Props (`mine_props`), the shored rooms (`rooms_shored`, like `pools_drained`) and the gate are saved and synced; shoring resets at 06:00 (`rooms_shored` is pruned on save, load, take and shore, and readers filter by day, so a stale day never shows as shored). Refusals say why: no props, too far from the rockfall, already shored. The 00:00 warning and the 02:00 recall cover the Mine, and the rover comes home to the gate. PROTOCOL 36 to 37, once, for the new commands (`buy_mine_props`, `shore_room`, `move_rover_mine`) and the synced fields. The hub reuses the Lava hub grid for now. **Old Props and The Colonist's Set are now built too (`feat/mine-quests`):** `old_props` (lab, Bram, farm scope, `zone: "colony_mine"`, gated on lab level 12 [PLACEHOLDER] and `the_gate_key` done) counts two rockfalls shored across the farm (`shore_room` in `action_counts`, `whose: "farm"`), then wants the depth 3 lift repaired (step `lift`, check `lift_repaired`, slice 216; an earlier repair counts), and pays 300 lab XP [PLACEHOLDER] and a `lab_sitter` one-use helper day. Each depth now places at most one colonist's case (`MineDepth.CASE`) in a side room on 1 day in 2 [PLACEHOLDER] from the integer hash (`CASE_DAY_TAG = 400`, `CASE_SLOT_TAG = 401`), drawn in `ColonyMine` from primitives as a small latched crate with zero colliders; `take_find` refuses it behind an unshored rockfall, else claims the next missing set piece via `GaugeSet.cache_cell` (slice 192, `[ASSUMPTION]`, delegating from `MineDepth.next_block_cell`) in sorted `(x, y)` cell order through the shared `_find_block_at` path (`found_blocks`, `find_block` XP, `blocks_changed`, `blocks_found`), or pays 15 credits [PLACEHOLDER] with `case_fallback_reply()` once all 81 sizes are held (or no unfound block remains), and counts `open_colonist_case` per player. Exotic low-expansion blocks (§14.1 answer 11) are **not built**. `colonists_set` (personal, Bram, player scope, `zone: "colony_mine"`, `any_gate`: Earthworks 5 [PLACEHOLDER] or `the_gate_key` done) counts three cases opened by that player and pays 150 Earthworks XP [PLACEHOLDER] and the `colonists_case` keepsake; the hub notice sign now lists the Mine's `zone` quests (`PROTOCOL` stays 40). **Bad air is now built too (slice 184, `feat/mine-bad-air`):** each day a depth places at most one bad-air pocket (`"bad_air"`, `"a0"`) in an unblocked side room (`AIR_DAY_TAG = 410`, `AIR_SLOT_TAG = 411`; 1 day in 2 at depths 1–2, every day at 3–5, none at depth 6 where all rooms are blocked); `take_find` refuses finds in an uncleared pocket with `"Bad air: your lamp dims and you have to step back."` and locks that player out of Mine finds for 15 game min (`bad_air_until`, synced, not saved, cleared on 02:00 recall, leaving the Mine, and 06:00); the hub crate sells fans for 30 CR (`buy_mine_fan`, `mine_fans` saved) and `clear_bad_air` spends one at the pocket edge to clear it for the day (`air_cleared` saved per depth); `ColonyMine` draws a greenish-yellow haze box or running fan prop (zero colliders) and `MineAmbience` multiplies `BAD_AIR_LAMP_MULT = 0.5` onto depth dimming (`PROTOCOL` 96). **Old charges are now built too (slice 185, `feat/mine-old-charges`, `[ASSUMPTION]`):** each day a depth places 0–1 old charges at depths 1–2 and 1–2 at depth 3+ [PLACEHOLDER] on floor cells inside side rooms not blocked by a rockfall (the pocket's room is allowed, not its pocket cell; with none left, on the carved corridors' floor outside the landing, so depths 3 to 6 always get 1 to 2; hash-only, unaffected by shoring or clearing) (`CHARGE_DAY_TAG = 420`, `CHARGE_SLOT_TAG = 421`, never on a find cell); `take_find` refuses finds within `CHARGE_REACH_CELLS = 1` (Chebyshev, diagonals count) of an unsafe charge (`"An old charge sits by it, wires bare. Make it safe first."`, no lockout) after rockfall and bad-air checks; host-run `make_charge_safe` (free, within `SHORE_REACH_M`) marks it safe for the day per depth (`charges_safe` saved in `SAVED_LATER` and synced on `mine_changed`), pays a spent detonator worth `12 * depth` credits [PLACEHOLDER], and records `"old_charges"` find and `"make_charge_safe"` action count; `ColonyMine` draws a dull-red cylinder bundle with a wire stub (unsafe) or grey capped bundle (safe) with zero colliders (`PROTOCOL` 97). **Lost gear and robot parts are now built too (slice 186, `feat/mine-finds`, `[ASSUMPTION]`):** in `MineDepth._finds()`, each `"scrap"` find is redrawn with `GEAR_TAG = 430 + index` over 4 (`0 -> "lost_gear"`, `1 -> "robot_parts"` at depth 2+, `2-3 -> "scrap"`) before the colonist-case override (`PROTOCOL` 98; `gauge_blocks` is a later slice). `ColonyMine._build_gear()` draws each its own primitive pile with its own name label and no collider (a slumped pack with a rust strap and brass rod; a grey casing with an arm stub and a teal sensor eye) [PLACEHOLDER]; scrap keeps the shared plinth. **Not built (later PRs):** a Mine camp (`colony_mine` is not in `Camp.CELLS` in `scripts/world/camp.gd`). Every number and look is a [PLACEHOLDER] (docs/decisions.md, 2026-11-27).
15. **Polar Ice Caves.** One PR: hub, cold hazard.
   - **Built (step 15).** The Ice Caves ramp at the north edge of the farm is built in code in `main_farm.gd` (pad `GameState.ICE_PAD`). There is no key: under lab level 18 [PLACEHOLDER] it only warns and still lets you in; it sets `rover_zone`, and FastTravel lists the Ice Caves after the first visit. The hub and depth 1 are `scenes/ice_caves.tscn` and `IceCaves`, a subclass of the Lava scene (as the Mine is), built from primitives; `IceDepth` holds the rules, so the Lava Tubes, the Aquifer and the Mine are unchanged. New colours are in `scripts/world/ice_look.gd` (`IceLook`); `tunnel_look.gd` is not edited. The hub has pale layered ice walls, a notice board reading "Vance: [later]" and a heater crate. Depth 1 comes from the integer hash, reseeds at 06:00, had no lift and no depth 2 when this step was built (both exist now, see "Built later" below), and its finds (ice cores, minerals, a frozen probe) go through the host-run `take_find`. The one hazard is the cold. It is per player and host-run: `GameState.cold_since` holds the clock stamp a player's cold counts from (set when they come in or buy a heater), and the cold is a pure function of it, 10 % per game hour up to 100 % [PLACEHOLDER]. Guests read it from the synced stamp. Past 50 % the pack is drifting: the steering encoder's and the tire gauge's wear on a rover driven in the caves is multiplied by 1.5 (the same place the Lava vents multiply it), and nothing else changes; a log line on the HUD says so (the HUD has no status line). A heater cartridge costs 40 credits from the shared wallet [PLACEHOLDER], is bought at the hub crate with the host-run `buy_heater` (rover near the crate), and starts the cold again. Leaving the caves, or the 02:00 recall, erases the stamp. `cold_since` is saved (`SAVED_LATER`, old saves have none), shown to guests (`FarmSync`, `ice_changed`) and sent to a late joiner with the farm. The 00:00 warning and the 02:00 recall cover the Ice Caves. `CoopSession.PROTOCOL` 37 to 38, once, for the new commands (`buy_heater`, `move_rover_ice`) and the synced field. **Built later:** depth 2 (`feat/ice-caves-depth2`), depths 3–4 and the depth 3 lift (`feat/ice-depth-4`, slice 120, `IceDepth.MAX_DEPTH = 4` in `scripts/world/ice_depth.gd`), and slick ice & white-out on depth 1 (`IceSlick`, `scripts/world/ice_slick.gd`). **Left out on purpose:** dedicated non-primitive art. The hub reuses the Lava hub grid. Every number and look is a [PLACEHOLDER] (docs/decisions.md, 2026-11-27). **Cold grace and heater floor (feat/ice-cold-grace):** back in the caves within 1 game hour [PLACEHOLDER] of leaving keeps the cold where it was when you left (it pauses outside, Ryan 2026-11-27, feat/cold-pause); later, a rescue, or a new day starts it from 0. The crate refuses a heater below 10 % cold [PLACEHOLDER]. **Ice core samples and A Core to Certify built 2026-11-28 (feat/ice-cores):** taking an ice core now stores it in `GameState.ice_cores_held` (cap 5 [PLACEHOLDER], saved in `SAVED_LATER`, synced under `oirm_changed`; at the cap it pays the old credits instead); host-run `send_ice_core` sends one on the OIRM pod (50 CR [PLACEHOLDER] + courier surcharge when away, same OIRM account gate as `send_to_oirm`) from the bench's `"Send an ice core (N held)"` button, recording a `sample_kind: "ice_core"` trip in `oirm_trips` that standard code ignores; on return it pays 140 CR and 80 lab XP [PLACEHOLDER] once, posts an OIRM phone line, and bumps `ice_core_certified`. Vance's lab quest `a_core_to_certify` (`zone: "ice_caves"`, offered after `reached_ice_caves >= 1`, steps `take_ice_core` then `ice_core_certified`, rewards 300 lab XP and a 50 XP certificate [PLACEHOLDER]) is listed on the hub notice board in place of `"Vance: [later]"`. `CoopSession.PROTOCOL` 44 to 45. See decisions.md, 2026-11-28. *Built 2026-11-28 (feat/test-pod):* the terraform test pod stands in the Ice Caves hub (cell 5,12); `open_test_pod` gives the Rime Carapace Spinner once a day, with a 30 CR [PLACEHOLDER] one-time fallback; Kestrel's story quest The Test Pod (1 quest point) has a non-zone way, a Kestrel purchase. PROTOCOL 49.
   - **Built 2026-11-30 (feat/ice-caves-depth2, Ice Caves depth 2).** `IceDepth.MAX_DEPTH` 2 [PLACEHOLDER]. A hatch at depth 1 (the trunk cell (11, 13)) goes down to depth 2 once the lab is level 35 [PLACEHOLDER] (`ice_caves_cores`, `GameState.ice_deep_problem`, which a shut hatch shows in plain words and which `lab_gates_kept` opens). Depth 2 is laid out from the same hash as depth 1, never blocks the way up, and has the same cold rules; no lift. Its deep ice cores (`deep_core` finds, once a day) are held apart (`deep_ice_cores_held`), send on the drop pod like any core, and pay 320 CR and 200 lab XP on return [PLACEHOLDER]. New saved and synced field `deep_ice_cores_held`; `CoopSession.PROTOCOL` 61. See `docs/decisions.md`.
   - **Built 2026-12-05 (feat/ice-depth-4, Ice Caves depths 3 and 4 and the lift).** The Ice Caves have four depths [PLACEHOLDER]. The lab level 35 gate still opens depth 2 and governs every deeper floor. Depth 3 has a lift to the hub. It costs 100 CR and 2 crystal ore [PLACEHOLDER] to repair once for the farm and is free both ways afterward. The repair also opens the hatch to depth 4 [ASSUMPTION]. The deeper caverns use the daily layout hash and add 25% of the depth-2 credit reward and one ore on mineral finds per level below depth 2 [PLACEHOLDER]. Cold applies throughout. Co-op protocol is 92.
16. **Shuttle and license.** The pad, the fee, launch windows, the exam.
    *Parties built 2026-11-27 (feat/shuttle-party):* one booking flies everyone on the farm at the pad's terminal who is not already on a trip (`GameState.shuttle_party`), the fare is per person from the shared wallet, each passenger has their own trip and goes home alone, and every passenger's screen follows to the hub (`SceneSwitcher.reconcile_trip`, now for the host as well). The terminal shows the party and the total. `CoopSession.PROTOCOL` 40 to 41. [PLACEHOLDER]s: the new texts, `party_most` 4, the 40 CR fare. See decisions.md.
    *Built 2026-11-27 (feat/shuttle):* the rules half: `Shuttle` (windows, fare, license, trip reasons), the saved and shown license, Vance's exam, and `book_shuttle`, which always refuses until the moons have a hub. The pad and its terminal come with biomes step 12.
    *Pad half built 2026-11-27 (feat/landing-pad):* the Landing Field has its slab, edge lights, gantry and a terminal that shows the windows and sends `book_shuttle` (at the terminal, no more people than are here); every booking still ends at "no hub yet" until step 17.
17. **Phobos hub,** with the station and the escapee hook. Then **Deimos hub,** with the cache and test-pod hooks.
    *Built 2026-11-27 (feat/phobos-hub):* the Phobos half. `scenes/phobos_hub.tscn` (`PhobosHub`, built in code from boxes, no art files): a dark grey cratered deck under a black sky with a flat-shaded Mars, the parked shuttle, a station module, the return console, the notice board and a shut service-tunnel hatch ("Service tunnels: sealed. [later]"). On foot only, and no low gravity yet. The escapee hook is the board's station log line and one inspectable sign (a shed skin by a torn grille); no new species, finds or quest, which are later PRs. `book_shuttle` now works for Phobos (one passenger; the fare once; `shuttle_trips`, saved and shown to guests), `shuttle_home` and the trip's end bring the player back free to the Landing pad; the 00:00 warning and 02:00 rescue never touch a moon's traveller. Deimos still ends at "no hub yet" and is next. `PROTOCOL` 31 to 32.
    *Built 2026-11-27 (feat/deimos-hub):* the Deimos half. `scenes/deimos_hub.tscn` (`DeimosHub`, extends `PhobosHub`, built in code from boxes and drums, no art files): a paler, smoother, dustier deck under a black sky with Mars, the parked shuttle, a small cream outpost hab, the return console, the notice board, one locked smuggler cache and the terraform test pod. The cache ("Locked. Needs a key or a proof. [later]") and the pod ("Sealed. [later]") are inspectable signs only: no crate opens, no species, find or quest, no low gravity. `book_shuttle` now works for Deimos inside its open spell only (the same `Shuttle.is_open` rule, fare, one passenger, trip home and 00:00/02:00 rule as Phobos); a shut spell is refused with the window line, and the board says where the window stands. Booking, the way home, the trip's end and the guest following the host are `PhobosHub`'s, which now has small overridable hooks (`_moon`, `_title`, `_spots`, `_board_text`). `shuttle_trips` in a save accepts "deimos"; old saves load unchanged. `CoopSession.PROTOCOL` 33 to 34 so an old guest cannot be left on the farm by a Deimos trip it rejects. See decisions.md, 2026-11-27.
    *Built 2026-11-28 (feat/deimos-cache):* Deimos smuggler cache and Kestrel's personal quest `a_quiet_crate` (kind `personal`, giver `kestrel`, scope `player`, zone `deimos`, offered after `reached_deimos >= 1`, one `open_cache` step, reward 150 Husbandry XP [PLACEHOLDER] and phone line). Accepting `a_quiet_crate` grants Kestrel's proof (`GameState.has_kestrel_proof` over `player_quest_state`). Clicking the cache sends host-run `open_cache` (allowed on a moon, no client args): requires being on Deimos, holding proof (else `"Locked. Kestrel would know who has the proof."` [PLACEHOLDER]), and today's cache unopened (one a day for the farm [PLACEHOLDER]; `deimos_cache` `{day, opened}` saved, pruned to today on save/load, synced via `deimos_cache_changed`). Deterministically walks `DEIMOS_CACHE_SPECIES` (`low_g_titan_carapace`, then `brass_glint_reticle`) in list order to pick the first unheld species through `catch_species` with `enclosure_origins` `"deimos_cache"` (`"Smuggled stock, found in a warm crate on Deimos"`), or pays a one-time 30 CR [PLACEHOLDER] fallback per farm (`deimos_cache["fallback_paid"]`) when all are held (later all-held openings return an empty-crate line with no credits). Wrong-label days (1 in 3 [PLACEHOLDER], integer hash of seed+day) note the mislabeled stencil in text while opening still works. `DeimosHub` switches the crate between shut and opened primitive looks (palette constants only); the test pod stays a sign. `CoopSession.PROTOCOL` 42 to 43. Built 2026-11-28 (feat/test-pod): the terraform test pod and The Test Pod quest (see decisions.md, 2026-11-28, feat/test-pod). Left out: Deimos low gravity, Deimos deep. See decisions.md, 2026-11-28.
    *Built 2026-11-27 (feat/phobos-strays):* Phobos part 2, the stray in the warm service tunnel. Clicking a stray asks the host (`FarmCommands` `catch_stray`, allowed on a moon): the player must be away on Phobos (nothing tracks hub versus tunnel, so being on Phobos stands in for being in the tunnel), the stray must be one of today's (`PhobosServiceTunnel.stray_indices_for_day`, and the day the screen drew it from must be today), and not already caught today. One catch per stray per day; a caught stray vanishes for everyone (`strays_caught`, `{day, ids}`, pruned to today on save and load, shown to guests by `strays_changed`). The first Runner caught goes to a tank of its own in the dome through `catch_species` (one tank a species, as for the Sentinel); later catches take the stray out and count for the catcher but add no second tank. The tank is marked station stock in `enclosure_origins` (species id to `phobos_station`), kept beside the record because a tank is exactly three fields, and the enclosure line ends "Station stock, caught in a Phobos service tunnel". No new art. Odalys's personal quest `strays` is offered once a player has reached Phobos (`reached_<moon>`, counted in `book_shuttle`, so an old save is offered it after its next trip) and is done by that player's first catch (`catch_stray`, counted per player, no XP); it pays 100 Husbandry XP and she says her done line. Protocol 38 to 39: one new command. Left out: smuggler caches, terraform pods, Deimos strays, breeding moon stock, any new look, and a habitat tank of its own in the dome scene (the Runner is held in the record; a tank to look at is habitat content).
    *Built 2026-11-28 (feat/low-gravity):* low gravity on foot at the Phobos and Deimos hubs and the Phobos service tunnel (`MoonGravity`, `PhobosWalker`). Moon pull is a game value (Phobos 1.6 m/s2, Deimos 2.0), each step is a small hop of the body (a look only), Space jumps (`rover_till`) well past the mark, in the air the walker steers only a little, and a tether (T, D-pad left) makes steps flat and steering full. Deimos walks slower. Local to this screen: nothing saved, bought or sent, no protocol change. See docs/decisions.md.
    *Built 2026-11-28 (feat/phobos-deep):* Phobos depth 1 ("Station deck 1") under a hatch at the east end of the service tunnel (`PhobosDepth`, `PhobosDeep`, `scenes/phobos_deep.tscn`). A 15 × 13 grid of box-built rooms (no art files, palette constants only) laid out from the integer hash of farm seed and day, reseeded at 06:00, always reachable on foot with `PhobosWalker` and low gravity. 3 to 5 daily finds [PLACEHOLDER] (`station_data` 24 CR, `robot_parts` 32 CR) taken through host-run `take_phobos_find` (`phobos_finds_taken` in `SAVED_LATER`, pruned to today, synced via `phobos_finds_changed`). Each trip down starts dusty (25 % less find pay [PLACEHOLDER]) and logs `"Dusty"` on the HUD until cleared at the wipe stop by the hatch (`wipe_phobos_dust`, `enter_phobos_deep`, host-run, never blocks leaving). `CoopSession.PROTOCOL` 45 to 46. See docs/decisions.md (2026-11-28, feat/phobos-deep).
    *Built 2026-11-28 (feat/deimos-deep):* Deimos depth 1 ("Deep stores") under a hatch in the Deimos hub at `(15, 0, 6)` (off the camp, cache, pod, and shuttle pad; `DeimosDepth`, `DeimosDeep`, `scenes/deimos_deep.tscn`). A 15 × 12 grid of store rooms built from boxes and drums (no art files, palette constants only) laid out from the integer hash of farm seed and day, reseeded at 06:00, always reachable on foot with `PhobosWalker` and Deimos low gravity. 2 to 4 daily crates [PLACEHOLDER] (`lost_standard` 32 CR, `station_stock` 24 CR; at least one locked crate per day with +12 CR bonus needing Kestrel's proof via `GameState.has_kestrel_proof`; on 1 day in 2 one crate is mislabelled and pays 50 % of its labelled value, revealed only once opened) taken through host-run `open_deimos_crate` (`deimos_crates_opened` in `SAVED_LATER`, pruned to today, synced via `deimos_crates_changed`). Each trip down starts dusty (15 % less crate pay [PLACEHOLDER], "as Phobos, slower") until cleared at the wipe stop by the hatch (`wipe_deimos_dust`, `enter_deimos_deep`, `leave_deimos_deep`, host-run; leaving is never blocked and never waits on a reply). `CoopSession.PROTOCOL` 46 to 48 (47 was taken by the sitter days). See docs/decisions.md (2026-11-28, feat/deimos-deep).
18. **Expeditions.** A multi-day quest line with a camp.
    *Built 2026-11-27 (feat/expeditions):* the permit (lab level 30 [PLACEHOLDER]) is built. A second camp in the Deimos hub (reusing `Camp` and `CampProps`) opens with Vance's Deimos Survey. Booking an expedition at the pad terminal's Deimos row (host-run `book_expedition`) needs the permit and the quest, costs the fare per person plus the nights' supplies bought at booking, and shows the length, return day and total first. It ends 2 nights [PLACEHOLDER] later free; no day-end send-home and no 02:00 rescue for a camp sleeper, and an awake traveller is put to bed at the camp (supply held) or flown home for the usual fee. `shuttle_home` abandons it. `PROTOCOL` 41 to 42. See decisions.md, 2026-11-27.
19. **Late game zones** (§11), one per PR.
    - **Built (all 5 far sites):** Valles Marineris (`scripts/world/valles_depth.gd`, `scripts/world/valles_hub.gd`, depths 1–4), Olympus Mons caves (`scripts/world/olympus_depth.gd`, `scripts/world/olympus_hub.gd`, depths 1–2), Polar Caps (`scripts/world/polar_depth.gd`, `scripts/world/polar_hub.gd`, depths 1–3), Asteroid belt (`scripts/world/belt_depth.gd`, `scripts/world/belt_hub.gd`, `scenes/belt_hub.tscn`, claims 1–6), and Outer moons (`scripts/world/moon_depth.gd`, `scenes/moon_hub.tscn`, depths 1–6).
    - **Built (slice 170, §10.2 quest zone checks):** `zone_visited`, `depth_reached`, and `find_in_zone` in `QuestEngine` (`scripts/quests/quest_engine.gd` `CHECKS`, `data_problem()`, `check_value()`, `progress_text()`) backed by `GameState.action_counts` (`scripts/autoload/GameState.gd`).

## 14. Open questions for Ryan

Each has a recommended option first.

1. **How often do depths change?**
   - (a) Every game day, the same for everyone (recommended: co-op friends see the same depth, and nothing but the finds needs saving).
   - (b) Every visit.
   - (c) Every few days.
2. **Who tends the lab for hire?**
   - (a) Lin (recommended: she already runs the greenhouse).
   - (b) Chet, once he is an errand runner.
   - (c) A new hire. (Ryan chose this one, section 14.1.)
3. **What does the rescue cost?**
   - (a) 50 CR plus some carried ore [PLACEHOLDER], finds kept, no extra drift hit, the crew brings the rover home (recommended: small, as you asked; the same as §6.1).
   - (b) 50 CR only.
   - (c) A bigger fee and one random item.
4. **Can a helper calibrate?**
   - (a) No: only a person at the bench makes a traceable calibration (recommended: keeps the metrology honest).
   - (b) A non-traceable "bench check" only.
   - (c) Yes, at a cost.
5. **Are lift stations shared across the farm, or per player?**
   - (a) Per farm (recommended: like Stardew's mines; a friend starts where the team reached).
   - (b) Per player.
6. **Which area first after the Lava Tubes?**
   - (a) The Flooded Aquifer (recommended: it builds on `PitWater`, which exists).
   - (b) The Colony Mine.
   - (c) The Polar Ice Caves.
7. **How does the rover work in zones?**
   - (a) Each zone has its own field rover at its pad (or you go on foot), so friends can be in several zones at once (recommended: keeps decisions 3 and 11; needs `rover_in_tunnels` generalized to a zone id).
   - (b) On foot, no rover, in the hubs.
   - (c) The farm rover goes with whoever fast-travels. Not recommended: it strands the home player and breaks decisions 3 and 11.
8. **Do the moons' escaped tarantulas get their own species?**
   - (a) New moon-adapted forms with a wider climate band (recommended: the hook is "they adapted", so they should be different).
   - (b) The existing alien species, found in a new place.
   - (c) Both.
9. **How much does a shuttle day trip cost?**
   - (a) About 40 CR a person (recommended: noticeable, not a wall).
   - (b) A flat fee per trip.
   - (c) A season pass bought once a game year (a cheap way to stop paying each trip).
10. **Should the zone hubs gate the story at all?**
    - (a) No: every story beat has a version open without a zone (recommended; matches "nothing is a wall"). This means the Larder needs a non-Phobos way in, or it is an exception; level 60 sits above the Phobos band (21 to 40).
    - (b) Phobos is required for the Larder only (an exception).
    - (c) Some beats are zone-only (the Station's Last Log and the Test Pod are today).
11. **Which gauge-block pieces does a zone cache hold?**
    - (a) Only pieces the farm has not found, so each fills a gap in the 81-piece set (recommended).
    - (b) Random pieces; duplicates become credits.
    - (c) A separate zone set.

### 14.1 Ryan's answers (2026-11-26)

Ryan answered all eleven the same day. They are decisions and override the text above where they differ.

1. Depths change **every game day**, the same for everyone.
2. The lab sitter is **a new hire**, a new character (name and look [PLACEHOLDER]); not Lin or Chet.
3. Rescue costs **50 CR plus some carried ore** [PLACEHOLDER numbers]; finds kept, no extra drift, the crew brings the rover home.
4. The sitter **cannot calibrate**: only a person at the bench makes a traceable calibration.
5. Lift stations are **per farm**.
6. The second area is the **Flooded Aquifer**.
7. **A field rover per zone** (or on foot); the farm rover stays home.
8. The moons' escaped tarantulas are **new moon-adapted forms** with a wider climate band.
9. A shuttle day trip costs **about 40 CR a person** [PLACEHOLDER].
10. **The Larder on Phobos is the only story exception.** Every other story beat has a way without a zone, so the Station's Last Log and the Test Pod (§10.3) need a non-zone version, or move to lab/personal quests, when they are built.
11. A zone cache holds **only pieces the farm has not found**, each filling a gap in the 81-piece set. Ryan added: **on other planets and moons you can find exotic-material blocks** whose low coefficient of thermal expansion means they **need calibration less often**. (Real gauge blocks come in steel, ceramic and carbide with different expansion; a low-expansion exotic grade is a game idea. How much longer the interval runs is [PLACEHOLDER].)

## 15. Assumptions in one place

All of these are [ASSUMPTION]s unless noted.

- Underground 5 to 20 and moons 21 to 50 are Ryan's. Every other band, level, fee, cost and time is a [PLACEHOLDER].
- Depths reseed every game day and are the same for everyone that day (§3.2).
- Lift stations are shared by the farm and need a one-time repair (§3.3).
- Quest items and gauge blocks are exempt from item loss (§5).
- Extra drift in a zone is a multiplier on the existing drift, not a new mechanism (§5).
- The rescue is at 02:00, with a 00:00 warning, and costs 50 CR and some carried ore; finds are kept; no drift hit (§6).
- The crew brings the rover home after a rescue (§6.1). Each zone has a field rover, or you go on foot, until Ryan answers Open question 7 (§8.1).
- A camp counts as a bed and is a quest feature (§6.2).
- Phobos launch windows come about every 11 hours (about two a day); Deimos is open about 2.5 days, then shut about 2.5 (§8.2).
- Hubs are never hard-gated by level; the moons need the license and the Mine hub needs the gate-key quest (§7.2).
- Every number in §7.2 and "a lift every third depth" are [PLACEHOLDER]s.
- The shuttle license needs lab level 20 and an OIRM account; an expedition permit needs 30 (§7.2).
- A new-hire sitter (name and look [PLACEHOLDER]) tends the lab for about 40 CR a day, cannot calibrate, and a free helper day is a `lab_sitter` one-use reward (§9).
- Sprinklers are a future item (§9.2).
- Cast placement: Orin in the Lava Tubes, Vance in the Aquifer and Ice Caves, Bram in the Mine, Odalys on Phobos, Kestrel on Deimos (§2, §10.3).
- Real tarantulas only live in sealed warm places; the thermal-vent morph near the warm vents and a damp-moss or cold morph are guesses (§2).
- A zone's gauge-block cache holds blocks the farm has not found yet (§10.1).
- The host runs pure zone rules and seed functions, not zone worlds; the 3D scene lives only on the occupant's PC (§12.2).
- `CoopBeds.scene_refusal` learns two exceptions: a camp and the recall (§12.4).
- No story beat sits above lab level 60 (§7.2, §11).
- Zone content is optional: no zone holds the only copy of anything the story needs.

Facts used lightly and checked against the usual references: Phobos orbits Mars in about 7 h 39 min (it crosses the sky about every 11 h) and Deimos in about 30 h (up about 2.5 sols, down about 2.5); both have a surface gravity far below 1/1000 of Earth's (Phobos about 1/1700); Mars has real lava tubes (skylights near Pavonis Mons); Europa and Ganymede are real ice-covered moons; a real tarantula needs warmth and humidity.
