# The asteroid belt and the outer moons: the last two zones (design proposal)

Status: **design, 2026-11-30. Nothing here is decided until Ryan answers §12.** This PR changes no code and no data. Every number, name and rule below is a [PLACEHOLDER] or an [ASSUMPTION] until Ryan sets it.

Slice 46. `docs/design/zones.md` §11 sketches both zones in one table row each and says "the doc does not design these yet". This doc designs them. They are the last two rows of the zone list.

Markers, as in `zones.md`, `biomes.md` and `larder.md`:

- **[ASSUMPTION]**: a design guess for Ryan to confirm or replace.
- **[PLACEHOLDER]**: a number or name with no source.
- **NEW**: something the game does not have today.
- **[RISK]**: technical or design risk.

Rules this doc keeps:

- **A zone is somewhere to go, never somewhere you must go.** Nothing a story beat needs lives here.
- **No story beat above lab level 60.** The belt (70 to 85) and the outer moons (85 to 99) are for repeatable work, prestige and cosmetics. The Larder at level 60 is the last beat.
- **The metrology stays honest.** A hazard can knock an instrument out of tolerance. It never changes a reading after the fact. You find out at the bench, as found.
- **No death.** A bad day costs time, items and wear (`zones.md` §5).
- **Gates warn, they do not wall,** except the deep depths and the permit (`zones.md` §7.2).
- **Reuse before inventing.** The shuttle, the expedition, the camp, the exposure clock and the seeded depths all exist. Most slices below are data plus one new rule.
- **Host decides.** Co-op commands run on the host (`FarmCommands`).

## 0. What exists to build on

Read from the code on main. I did not trace every path; [RISK] marks where I did not.

| Piece | Where | What it gives these zones |
|---|---|---|
| **Zone rows** | `data/zones.json` | `asteroid_belt` (band 70 to 85; hazards vacuum, drift, debris) and `outer_moons` (band 85 to 99; radiation, cold, long trip) already have rows with no hub scene. |
| **Seeded depths** | `ZoneDepth`, `IceDepth`, `OlympusDepth`, `VallesDepth`, `PhobosDepth`, `DeimosDepth` | Layout, finds and hazards come from the integer hash of (farm seed, zone, depth, day), reseed at 06:00, and the host saves only what was taken. |
| **Exposure clock** | `ZoneExposure`, `GameState.cold_since` | One stamp per player, saved and synced. It already reads as the Ice Caves' cold, Valles' thin air and Olympus' heat, with a grace on leaving and a "spent suit stops finds" rule. |
| **Shuttle** | `Shuttle`, `book_shuttle` | License at lab 20, per-person fare from the shared wallet, windows that are a pure function of the clock (`is_open`, `next_window`, `closes_at`), a party of up to 4, each passenger on their own trip. |
| **Moon hubs and low gravity** | `PhobosHub`, `DeimosHub`, `MoonGravity`, `PhobosWalker`, `PhobosDepth`, `DeimosDepth` | Box-built hubs with a landing, a return console and a notice board; a walker with hops, steering and a tether; depths on foot. |
| **Expeditions and camps** | `book_expedition`, `Camp`, `CampProps`, `economy.json` (`expedition_nights` 2) | A permit at lab 30, a camp in the hub, supplies bought at booking, no 02:00 rescue for a camp sleeper. Only Deimos uses it today. |
| **Recall** | `TunnelRecall`, `CoopBeds` | 00:00 warning, 02:00 rescue, 50 CR and some ore, finds kept. |
| **Lab cover** | `LabSitter` | A paid sitter waters and collects spools for one day. |
| **Hazard cycles** | `ZoneHazards` | Vents on a cycle that is a pure function of `GameClock.elapsed_days`. Debris can copy this. |

What does **not** exist: a way to float (the walker always has a floor), any trip longer than two nights, a species with a vacuum or radiation rule, a prestige item of any kind, and nothing beyond the polar caps (Polar Caps is built in slice 44, PR #313, not yet merged; this doc treats it as done).

Note: the Ice Caves, Valles and Olympus are the built far sites. Valles and Olympus are first reached by a long rover drive (`FAR_SITES`). The belt and moons cannot be driven, so they join `ZoneExposure.PLACES` but not `FAR_SITES`.

## 1. The idea in two lines

- **The belt** is a working outpost between the rocks: a ring of tin cans and tethers where nothing weighs anything. The new thing is **weightlessness**, and what it does to a calibration lab: a scale that measures weight reads about nothing here.
- **The outer moons** are the end of the line: ice shells over oceans, a hard sun of radiation from the giant planet next door, cold, and a trip home that takes days. The new thing is **distance and dose**: you plan the whole trip before you go.

Both are repeatable. You can go again every week, and each trip is a fresh day of finds. Neither ends anything.

## 2. Science, lightly

- **Belt rocks are far apart.** The belt holds millions of rocks but they are millions of kilometres from each other. The biggest (Ceres, Vesta) have a few percent of Earth's gravity; a rock a kilometre wide has about a hundred-thousandth. On the small ones you do not stand, you hang on.
- **Weight is a force, mass is an amount.** A spring or load-cell scale measures weight, so in free fall it reads near zero. A mass can still be measured by how hard it is to shake: put it on a spring and time the swing (heavier means slower). It is a **time measurement**, so it hangs off the relay timebase the game already has.
- **Spiders do spin in orbit.** Two garden spiders, Arabella and Anita, spun webs on Skylab in 1973. The webs were odd at first and settled with practice. So "a spider farm in a tin can" is believable.
- **Jupiter's moons sit in its radiation belts.** Europa's surface gets a dose that would be dangerous in days; Ganymede is much milder because it has its own magnetic field. Ice is a good shield, so a few metres down the dose falls fast. Surface temperature is about minus 170 °C.
- **Distance versus delay.** Jupiter is tens of light-minutes away, so radio delay is minutes. **Travel** is the long part. The belt sits between Mars and Jupiter, so it is the shorter trip.

Everything else (names, outposts, ownership) is fiction.

## 3. How you get there

**Radio is fast but travel is slow, so a trip is a plan, not an errand.** Today the farthest places are 6 h moon trips and a 2 to 3 h drive. These two are days.

### 3.1 Reuse the shuttle and the expedition

[ASSUMPTION] Both zones use the existing shuttle booking, the expedition permit and the camp. The new rule is a **long haul**: a trip that is nights, not hours.

| | Belt | Outer moons |
|---|---|---|
| How | Pad terminal, new row "Asteroid belt". Needs the expedition permit and an open transfer window. | Pad terminal, new row "Outer moons". Same permit, rarer window. |
| Trip | **3 nights** [PLACEHOLDER] at the outpost, plus the flights. | **4 nights** [PLACEHOLDER]. |
| Transfer window | Open 3 game days in every 9 [PLACEHOLDER], a pure function of the clock like `Shuttle.is_open`. Miss it and wait. | Open 3 game days in every 15 [PLACEHOLDER]. |
| Fare | 150 CR per person [PLACEHOLDER], plus camp supplies per night, shown before booking. | 300 CR per person [PLACEHOLDER]. |

- **A pure function, again.** Windows come from the elapsed game time, so nothing is stored or sent. The terminal shows the next window and the return day before the player pays.
- **No new vehicle scenes.** The trip is a fade, like the moon shuttles. [ASSUMPTION] No transit gameplay.
- **Never by accident.** The terminal shows length, cost and what the lab does while you are gone (§3.3), then asks once.

### 3.2 Camps and the nights

Each hub has a camp (the `Camp` rule: supplies bought at booking, no rescue fee, counts as a bed). A day in the zone is like any other zone day: work, then sleep at the camp. [ASSUMPTION] No new rule for the nights themselves.

### 3.3 The lab at home

A 3 or 4 night trip is the longest absence in the game. The lab keeps drifting, robots water and collect spools, and the sitter covers **one day**. Three things the existing rules do not answer:

- **The auditor comes every 5th morning.** A 4 night trip can span one. [ASSUMPTION] Recommended: **the audit waits one day** after you land, so a planned trip never costs an audit you could not attend (Question 4).
- **A recall due at home** keeps its clock. The trip simply ends with a to-do list.
- **The sitter.** [ASSUMPTION] Booking the sitter for N nights costs N days of the fee. This reuses `LabSitter` with a longer booking.

## 4. The Asteroid Belt (lab band 70 to 85)

### 4.1 The idea

An outpost, "Slag Row" [PLACEHOLDER name]: a string of tin cans on tethers around one big rock, with a dock, a bar that is a closet, and a notice board. You hang off handholds, push off, and drift to a work site. The belt is **a place where positioning is the hazard**, not temperature.

### 4.2 The hub

A hand-made scene built from boxes, like `phobos_hub.tscn`.

| Hub piece | What it is |
|---|---|
| **Dock** | The shuttle arrives and leaves here. The terminal shows the window and the way home. |
| **Notice board** | The belt's repeatable quests (§4.7). |
| **Giver** [ASSUMPTION] | One existing voice who "works a long claim out here now". |
| **Camp** | The nights (§3.2). |
| **Tin-can farm** | The spider farm (§4.6), in one can on the ring. |
| **Hatch to the claims** | Where depth 1 starts. |
| **Thruster pack stand** | Stands where the rover pad stands elsewhere. There is no rover in free fall [ASSUMPTION]. |

The hub is fixed. Givers and the return terminal never move, and the hub is never level-gated.

### 4.3 Depths by seed

Each depth is a **claim**: a different rock, further out. Seeded by (farm seed, zone, depth, day), reseeded at 06:00, so every PC sees the same rock that day.

- **Depths 1 to 6** [PLACEHOLDER].
- **Deeper means farther:** a longer tether run, fewer handholds, richer finds. Depth 1 is the outpost's own rock; depth 6 is reached on a long coast.
- **Built from hand-made pieces** (crater, ridge, wreck, ore seam) stitched by the seed (`zones.md` §3.2).
- **A tether station** every third depth replaces the lift [ASSUMPTION]; repairing it costs parts and credits (`zones.md` §3.3).
- **Hard gate:** depths 4 to 6 need lab level 78 and the depth 3 station repaired [PLACEHOLDER].

### 4.4 Hazards (time, items, wear)

| Hazard | What happens | Cost | The way out |
|---|---|---|---|
| **Drift** | A push-off that misses the handhold carries you past it. | **Time:** about 15 game min to catch the tether and come back. | The tether (full steering, flat steps, as `PhobosWalker`'s tether). |
| **Floating items** | A dropped tool or sample drifts off. | **Items:** the stack floats where it went; fetchable, risk again. | A suit clip from the hub shop, 10 CR [PLACEHOLDER]. |
| **Vacuum** | Suit air is a clock, the same stamp as the Ice Caves' cold or Valles' thin air. A spent suit stops finds. | **Time:** about 6 game hours of air [PLACEHOLDER]. | Refill at the hub; a grace on leaving. |
| **Debris pass** | A cloud of small rock crosses a work area on a cycle that is a pure function of the clock, like a vent. | **Wear:** an exposed pack instrument takes a knock and extra drift. | Shelter behind the rock for the 20 game min pass [PLACEHOLDER]. |
| **Long coast** | Deep claims need a longer push. | **Time:** about 30 game min per miss at depth 4 and below [PLACEHOLDER]. | An anchor line from the hub shop. |

- **Wear lands at the bench,** not at the moment. A debris knock adds drift to an instrument; the lab's calibration rules decide what that means at the next check.
- **Quest items and gauge blocks are exempt** from item loss (`zones.md` §5).

### 4.5 The calibration twist: a lab with almost no gravity

The sketch says the belt is "a different calibration problem (almost no gravity)". Concretely:

- **A scale reads weight, so it reads about nothing.** The hanging field scale and any force instrument go quiet. That is not a fault; its reference no longer exists. In plain words: **weigh without weight**.
- **A new tool: the inertial balance** [ASSUMPTION]. It measures mass by timing a spring swing. That is a **time measurement**, so it is calibrated against the relay timebase and a standard mass, not against a reference weight.
- **What the player does:** time a standard mass's swing, time the sample's, compare, log. At the bench the usual rules apply: the balance can be out of tolerance, and the timebase can have drifted.
- **Why it works as a puzzle:** the player has to *notice* that the farm's own scale cannot be trusted here and pick the other instrument. That is a metrology idea, not a trick.
- **Honesty rule:** the balance drifts like every other instrument. It is not a free win.
- **Scope:** one new instrument and one calibration job, not a new instrument family (Question 6).

### 4.6 The spider farm in a tin can

The sketch says "a spider farm in a tin can [ASSUMPTION]". It is still an assumption. Three readings (Question 7):

- **a. A farm you visit.** A sealed can on the ring holds tarantulas bred at the outpost. You catch one a day for the farm and bring it to a dome habitat. The animals are **an existing species in a belt morph** (a look and a name), so no new climate numbers are needed. This fits the rule in `zones.md`: a moon tarantula is never in the open, it is in a sealed, warm place someone built.
- **b. A farm you keep.** A second habitat in the can, a standing satellite farm. Needs new state and a way to feed animals from afar. Larger.
- **c. Flavour only.** The can is a prop and a line.

[ASSUMPTION] Recommended: **a**. The Orbital Silk-Spinner already has a space theme but is the Larder's animal, so the belt animal is a different morph (for example a pale, long-legged "Tin-Can Drifter" [PLACEHOLDER]) of an existing species.

### 4.7 Finds and rewards

Repeatable, a handful per depth per day [PLACEHOLDER], from the seed.

| Find | What it is | Goes to |
|---|---|---|
| **Metal samples** | Nickel-iron and a rare metal from metal-rich rocks (real). | The shared stock; Bram buys at a better price than farm ore [PLACEHOLDER]. |
| **Carbonaceous rock** | Dark, water- and carbon-rich (real). | An OIRM sample; water ice for the stock. |
| **Lost gear** | A prospector's drifting kit. | Robot parts, cheaper builds. |
| **Gauge blocks** | A sealed case on a wreck. | `found_blocks`, as elsewhere. |
| **Belt tarantula** | From the tin-can farm (§4.6 a). | A dome habitat. |

Quests are **repeatable** [ASSUMPTION]: "A claim for the board" (bring 3 metal samples) and a weekly inertial-balance calibration job. No story beat. Names and numbers are [PLACEHOLDER].

### 4.8 Soft gates and warning rows

| Lab level | Opens | Also needs | Status |
|---:|---|---|---|
| 30 | Expedition permit | | exists |
| 70 | Belt hub (warning below 70) | permit, an open window, the license | NEW |
| 78 | Belt depths 4 to 6 | depth 3 station repaired | NEW, hard gate |
| 80 | The tin-can farm catch | a first visit | NEW, soft |

Warning wording at the terminal under level 70 [PLACEHOLDER]:

> "Recommended lab level 70. You are level 52. It is three nights out and a long way to ask for help. Go anyway?"

Yes goes in. It is information, not a wall.

## 5. The Outer Moons (lab band 85 to 99)

### 5.1 The idea

Two ice worlds, one trip. **Ganymede-style** is the safe landing: a quiet ice plain, a base, a magnetic field that keeps the worst radiation off. **Europa-style** is the deep work: a cracked shell over a salt ocean, where the surface dose is high and the work is shielded below it. [ASSUMPTION] Both are one zone with one hub and one depth family (Question 8).

### 5.2 The hub

"Frostline Base" [PLACEHOLDER] at the Ganymede-style landing.

| Hub piece | What it is |
|---|---|
| **Dock and terminal** | Window, return day, the way home. |
| **Notice board** | Repeatable quests (§5.7). |
| **Giver** [ASSUMPTION] | One existing voice on the long-haul desk. |
| **Camp** | The nights. |
| **Shelter** | A shielded bay with **zero dose**. Where the player waits out a dose limit. |
| **Depth hatch** | Down into the ice. |

### 5.3 Depths by seed

Seeded like every other depth. Radiation **falls with depth** (ice shields), so this zone's shape is the opposite of the others:

- **Depth 1 is the surface:** highest dose, brightest, best surface finds.
- **Depths 2 to 6** [PLACEHOLDER] go down through the shell: lower dose each step, steady cold, slick ice, deep-ice finds (cores, sealed cavities, salts).
- **Depth 6 is the lowest:** a sealed window onto ocean water (a view, **not a swim**). No dose, longest climb back.
- **Why the inversion:** a high dose for a short rich surface run, or a safe slow dig below. Both are fair [ASSUMPTION].
- **A lift** every third depth, as everywhere. Depths 5 and 6 need lab level 94 and the depth 3 lift repaired [PLACEHOLDER].

### 5.4 Hazards (time, items, wear): radiation, cold and the long trip home

| Hazard | What happens | Cost | The way out |
|---|---|---|---|
| **Radiation dose** | A per-player reading on the exposure clock. It climbs on the surface and slowly in shallow ice. At the limit a spent suit stops finds. | **Time:** about 2 game hours of surface work per full reading [PLACEHOLDER]. | The shelter, or go deeper. A grace on leaving. |
| **Electronics wear** | Radiation upsets electronics (real). A pack instrument gets extra **drift** per dose taken. | **Wear:** lands at the bench, as found. | A shielded instrument bag, 40 CR [PLACEHOLDER]. |
| **Cold** | A steady cold stamp, slower than the Ice Caves'. | **Time:** a heater cartridge buys a few hours. | Cartridge, or the shelter. |
| **Slick ice** | A slide down a slope. | **Time:** back to the foot of it. | Cleats from the hub shop. |
| **The long trip home** | The return window is the constraint. | **Time:** miss it and wait days for the next one. | Plan the trip (§3, §5.5). |

- **Two readings, one clock** [ASSUMPTION]. Dose and cold both use the `used` / `within_grace` / `blocks_finds` shape of `ZoneExposure`. [RISK] I have not traced how a second reading would be saved per player; slice 53 must settle it before any code.
- **Quest items and gauge blocks are exempt** from item loss.

### 5.5 Rescue and the long trip home

The 02:00 recall covers day trips. A camp sleeper has none (existing rule). The open question is when something goes wrong: broke, a missed window, or a guest drops.

- **No death, no stranding.** A player stuck with no window and no supplies gets a **recovery flight** home [ASSUMPTION]: twice the fare and one extra day. A bill, not shame (Question 9).
- **A missed window means more days there,** not a penalty. Supplies run out, then it is the recovery flight.
- **There is no rover to strand.** The thruster pack and field kit belong to the hub.

### 5.6 The calibration side

Not a twist like the belt, a theme: **dose and time are the hazards, so the jobs are about counting.** [ASSUMPTION] A repeatable "dose badge" check: carry a badge, read it at the shelter, log it; the badge drifts like any instrument. It reuses the existing check-and-log flow with one more item. Question 10 asks whether dose is a clock or a badge.

### 5.7 Finds and rewards

| Find | What it is | Goes to |
|---|---|---|
| **Ice cores** | Layered shell ice, sealed in the cold box. | OIRM trips, paid when the certificate returns. |
| **Frost minerals and salts** | Surface salts and brine crusts. | The stock and Bram. |
| **Lost standards** | A reference standard from a dead surface probe (named in `zones.json`). | The lab's standards. |
| **Probe data** | A dead lander's log. | OIRM samples. |
| **Prestige items** | §5.8. | Cosmetic, once. |

Quests are **repeatable** [ASSUMPTION]: "Core for the Lab" (a sealed core from depth 4 or lower) and "Count the Dose" (the badge check). No story beat.

### 5.8 Prestige: the tarantula and the standard

The sketch says "a prestige tarantula" and "a prestige standard" and nothing more. My reading, for Ryan to confirm (Questions 8 and 11):

- **The prestige tarantula.** A cosmetic morph of an existing species, found once per farm at the lowest depth, kept in a dome habitat like any animal. **No stat advantage** [ASSUMPTION], so a rare animal cannot make a farm easier. Option b is a new species with real climate numbers (needs species data and a habitat check). Option c is one per moon.
- **The prestige standard.** A **water triple-point cell**: sealed pure water whose temperature is fixed by physics at 0.01 °C. A real intrinsic standard, like the silk standard from slice 34, and it fits ice. [ASSUMPTION] Recommended: a display and a plaque in the lab, no stat. Option b gives it a small real use as a stable check for the terrarium thermometer. Option c adds a rung to the traceability chain.
- Neither bends the metrology. Neither is needed.

### 5.9 Soft gates and warning rows

| Lab level | Opens | Also needs | Status |
|---:|---|---|---|
| 85 | Outer Moons hub (warning below 85) | permit, an open window, the license | NEW |
| 94 | Depths 5 to 6 | depth 3 lift repaired | NEW, hard gate |
| 95 | The prestige finds | a first visit | NEW, soft |

Warning wording under 85 [PLACEHOLDER]:

> "Recommended lab level 85. You are level 60. Four nights out, hard radiation on the surface, and the window home opens every two weeks. Go anyway?"

## 6. Why two zones and not one

They test different things. The belt asks **how you move and measure with no gravity**; the moons ask **how well you plan**. They share a trip system, a hub shape and an exposure clock, so the second costs less than the first (Question 12 is the order).

## 7. Co-op and host authority

2 to 4 players are one contractor: one wallet, one rating, one host farm. The existing rules carry.

- **Anyone, anywhere.** Any player may take the trip, party up to `party_most` (4). One may stay and mind the lab.
- **Per-passenger trips.** Each passenger has their own trip and returns alone (existing `shuttle_party`).
- **The day's end.** A traveller in a camp counts as in bed (`CoopBeds`). A traveller in transit counts as in bed too [ASSUMPTION]; transit is one more line in the same rule.
- **Host runs every command.** `take_belt_find`, `take_moon_find`, `book_long_haul` and `catch_belt_spider` are host-run `FarmCommands.ACTIONS`, with the player taken from the connection, extra arguments refused, and checked on the host: zone open, find exists, player is there, not already taken. This is the `take_phobos_find` pattern.

| State | Kind |
|---|---|
| A debris pass, a dose cycle | Pure function of the clock; not stored |
| A dropped item floating in a claim | **Synced** while occupied, **daily reset** |
| A taken find | **Saved** per zone per day, pruned to today |
| A repaired station or lift, a first visit, a camp used | **Saved**, permanent |
| Dose and air readings | The per-player exposure stamp, saved and synced as the cold stamp is |

- **A guest who drops mid-trip:** the host forgets their place. Finds were kept at pickup.
- **Late join:** the farm sends the taken-finds list at join, as it does today.
- [RISK] **A split party with different return days.** The terminal must show each person's own return day.
- [RISK] **The audit rule** needs the host to hold the audit while the lab is empty (Question 4).

## 8. Save and PROTOCOL impact

- **`shuttle_trips`** (existing) gains the belt and moons as places and a longer trip length; the trip-shape check must accept them. Old saves load as is.
- **`belt_finds_taken`, `moon_finds_taken`** (per zone per day, pruned to today), in `SAVED_LATER` and synced, like the Phobos list.
- **Station and lift repair flags** and **first-visit flags** (saved, permanent), following the Lava Tubes' repair pattern.
- **A second exposure reading per player** for the moons. [RISK] The one real save-format question; slice 53 settles it.
- **`camps_open`** gains `asteroid_belt` and `outer_moons` (existing field).
- **Validators** in the style of the other farm checks, so a bad file is refused cleanly.
- `SaveGame.VERSION` stays 1. New fields load with defaults.
- **`CoopSession.PROTOCOL`** is 60 on main today. Each slice that adds a synced field or command bumps it by 1. The Larder's slices also plan bumps, so **final numbers are set when the slices are built, from whatever main holds then** [PLACEHOLDER].
- No new autoload [ASSUMPTION].

## 9. Reuse and what is new

| Reuse as is | Change a little | New |
|---|---|---|
| Seeded depth pattern and integer hash | `Shuttle`: places, longer trips, belt and moon windows | **A free-float walker** (`DriftWalker`): no floor, push-off, tether, a missed catch costs time |
| Shuttle booking, fares, party, windows as a pure clock | `book_expedition`: more nights, per-zone camps | **Inertial balance** and its calibration job |
| Expedition permit, camp, supplies | `ZoneExposure.PLACES` and its per-zone branches | **Debris cycle** (a copy of the vent cycle) |
| Exposure stamp, grace, spent suit stops finds | `LabSitter`: a booking of N days | **Radiation dose reading** |
| Hubs from boxes (`PhobosHub`, `DeimosHub`) | `CoopBeds`: transit counts as in bed | **Recovery flight** and its fee |
| Host-run find commands | The audit rule: it can wait | **Two hubs, two depth families** |
| `zones.json` rows and level gates | | **Prestige items** (cosmetic) |

[RISK] `ZoneExposure` branches per zone in several functions. Two more zones add more branches. A small clean-up (a table, not an `if` chain) is cheaper than more `if`s and belongs at the start of the first slice.

## 10. Proposed code slices: "47 and up" is a placeholder

These numbers are **placeholders**. The final numbers are set when Ryan answers §12. Each slice follows the `oos-slice` pipeline, stays small and leaves the game playable.

1. **Slice 47: long-haul rules.** Pure `Shuttle` extension: belt and moon rows, the long window, trip length, fares, the permit check, the audit hold. Data gains numbers. `ZoneExposure` table clean-up. No scene. Tests of windows, fare and trip length.
2. **Slice 48: Belt hub.** `belt_hub.tscn` from boxes. Dock, terminal, board, camp, return console. The terminal books and arrives; nothing below yet.
3. **Slice 49: Belt depths 1 to 3.** `BeltDepth` (seeded), host-run `take_belt_find`, the drift hazard, the air stamp, the debris cycle. One find kind.
4. **Slice 50: Belt calibration twist.** The inertial balance, the weighing job and the quest. `DriftWalker` here if not before.
5. **Slice 51: Tin-can farm.** The sealed can, the one-a-day catch, the morph, the habitat link.
6. **Slice 52: Belt deep.** Depths 4 to 6, the tether station, the hard gate.
7. **Slice 53: Outer Moons hub.** `moon_hub.tscn`, shelter, camp, board. The second-reading save question is settled and written here.
8. **Slice 54: Moon depths and dose.** `MoonDepth` (seeded), the dose reading, the cold stamp, the shelter, pack-instrument wear, the surface-first shape.
9. **Slice 55: Moon deep and prestige.** Depths 5 to 6, the hard gate, the prestige tarantula and standard.
10. **Slice 56: The long trip home.** Recovery flight, missed-window rules, the split-party return-day display.
11. **Slice 57: Co-op hardening.** Two-PC test: players in different zones, late join, a guest dropping mid-trip, a guest in transit at the day's end. **Highest risk; second reviewer.**

The order assumes the belt first (Question 12). If the moons go first, 53 to 55 move up.

## 11. Contradictions and gaps found in existing docs

- Polar Caps (hub and depth 1) is built in slice 44, PR #313, which is not merged yet. This doc assumes it lands first; the belt and outer moons are the next unfilled zones after it.
- `zones.md` describes expeditions as 2 to 3 days and `economy.json` has `expedition_nights` 2. A 4 night trip is outside that; the number must become per-zone.
- The auditor comes every 5th morning and a 4 night trip can span one. No doc says what happens.
- `ZoneExposure` treats a far site as a rover drive. The belt and moons are not drives (§0).
- The tarantula hooks in `zones.json` ("a spider farm in a tin can [ASSUMPTION]", "a prestige tarantula [PLACEHOLDER]") are still open.
- The Larder's own plan used slice numbers 44 to 46. This doc is slice 46, so the numbers overlap; the final numbers are set at build time.

## 12. Questions for Ryan

Each has a recommended option. Pick one, or say something else.

1. **How do you get to the belt and the outer moons?**
   - a. Long-haul trips on the existing shuttle and expedition system, booked at the pad terminal (recommended: reuses the permit, camp and windows; nothing new to learn).
   - b. A rover drive, like Valles and Olympus. You cannot drive to a rock in space; not advised.
   - c. Both: a long drive to a launch site, then the shuttle.

2. **How long is the trip?**
   - a. Belt 3 nights, outer moons 4 (recommended: far enough to feel far, short enough for a sitter to cover).
   - b. Both 2 nights, like the Deimos expedition.
   - c. A day trip with a camp. Not far enough.

3. **What permit is needed?**
   - a. The expedition permit (lab 30) you already have, plus a soft warning under the band's level (recommended: reuses what exists).
   - b. A new deep-space permit at lab level 70.
   - c. No permit; the shuttle license is enough.

4. **What happens to the auditor on a long trip?**
   - a. The audit waits one day after you land (recommended: a trip you planned cannot fail an audit you could not attend).
   - b. The auditor comes anyway and the sitter covers it.
   - c. The audit comes on its own day and counts as failed if the lab is empty.

5. **How do you move in the belt?**
   - a. A free-float walker: push off, drift to a handhold, a tether that gives full steering (recommended: it is the belt's whole feel, and `PhobosWalker`'s tether is a start).
   - b. The Phobos low-gravity hop, with a tether.
   - c. A fixed grid with a "tether" button and no real floating.

6. **What is the belt's calibration twist?**
   - a. A new inertial balance and a calibration job: weigh without weight by timing a spring swing (recommended: real science, ties to the relay timebase, one instrument).
   - b. The existing scale gets a "zero-g mode" and nothing new.
   - c. Flavour only: a phone line, no instrument.

7. **What is the spider farm in a tin can?**
   - a. A sealed can at the outpost: catch one belt-morph tarantula a day and bring it home (recommended: follows "a moon tarantula lives in a sealed, warm place someone built").
   - b. A second habitat you keep and feed at the belt. Needs new state.
   - c. Flavour only; no animal.

8. **What is the prestige tarantula, and is the outer moons one zone or two?**
   - a. A cosmetic morph of an existing species, once per farm at the lowest depth, no stat edge; one zone with a safe and a deep side (recommended: keeps habitat rules and cannot make a farm easier).
   - b. A new species with real climate numbers. Needs species data and a habitat check.
   - c. One prestige animal per moon, two hubs (Ganymede-style and Europa-style).

9. **What happens if you are stuck on the moons with no window or no money?**
   - a. A recovery flight home for twice the fare and one extra day (recommended: a bill, not a death; nobody is stranded).
   - b. The usual 50 CR rescue at 02:00, as everywhere.
   - c. No rescue; you wait for the window.

10. **How is radiation shown?**
    - a. A dose reading on the same exposure clock as cold and thin air, with a shelter that resets it and a deeper-is-safer shape (recommended: reuses `ZoneExposure`, and matches why ice is a shield).
    - b. A "dose badge" item you read and log (a calibration job only).
    - c. Just more cold: one stamp with a different word.

11. **What is the prestige standard?**
    - a. A water triple-point cell: a display and a plaque in the lab, no stat (recommended: a real intrinsic standard, fits ice, keeps "prestige and cosmetics").
    - b. The same cell with a small real use: a stable check for the terrarium thermometer.
    - c. A new rung on the traceability chain.

12. **Which zone first?**
    - a. The belt first, then the moons (recommended: a shorter trip, adds the free-float walker, and the moons reuse that work).
    - b. The moons first.
    - c. Both hubs together, then both depths.

## 13. Assumptions in one place

- Both zones use the existing shuttle, expedition permit, camp and windows; trips of 3 and 4 nights (§3).
- Slag Row and Frostline Base are working names.
- Each hub has an existing voice as giver (§4.2, §5.2).
- The belt has a thruster pack and no rover (§4.2).
- A tether station replaces the lift on the belt's third depth (§4.3).
- The inertial balance is one new instrument (§4.5).
- Belt animals are an existing species in a new morph (§4.6).
- Moon radiation falls with depth, so the surface is the high-dose, high-pay run (§5.3).
- Dose is a second reading on the exposure stamp (§5.4; [RISK] save format).
- The recovery flight costs twice the fare and one day (§5.5).
- The prestige tarantula and standard are cosmetic (§5.8).
- Transit counts as in bed for the day's end (§7).
- No story beat sits above level 60; everything here is repeatable.
- Every number in this doc is a [PLACEHOLDER] unless Ryan has already given it. Ryan gave only the bands (70 to 85 and 85 to 99) and the idea of each zone.
