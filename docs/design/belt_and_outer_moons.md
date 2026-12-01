# The asteroid belt and the outer moons: the last two zones (design proposal)

Status: **design, 2026-11-30, revised after review. Ryan answered §12 the same day (§12.1): every recommended option.** This PR changes no code and no data. Every number, name and rule below is a [PLACEHOLDER] or an [ASSUMPTION] until Ryan sets it.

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

Read from the code on main and checked again after review. I did not trace every path; [RISK] marks where I did not.

| Piece | Where | What it gives these zones |
|---|---|---|
| **Zone rows** | `data/zones.json` | `asteroid_belt` (band 70 to 85; hazards vacuum, drift, debris) and `outer_moons` (band 85 to 99; radiation, cold, long trip) already have rows with no hub scene. |
| **Seeded depths** | `ZoneDepth`, `IceDepth`, `OlympusDepth`, `VallesDepth`, `PhobosDepth`, `DeimosDepth` | Layout, finds and hazards come from the integer hash of (farm seed, zone, depth, day), reseed at 06:00, and the host saves only what was taken. |
| **Exposure clock** | `ZoneExposure`, `GameState.cold_since`, `cold_of` | One stamp per player (player id to the time they came in), saved and synced. The reading is a straight line from that stamp, so it only fits a constant rate. It reads as the Ice Caves' cold, Valles' thin air and Olympus' heat, with a grace on leaving (`_cold_kept`, not saved) and a "spent suit stops finds" rule. It holds **one** reading per player. |
| **Shuttle** | `Shuttle`, `book_shuttle` | License at lab 20, per-person fare from the shared wallet, windows that are a pure function of the clock (`cycle`, `is_open`, `next_window`, `closes_at`), a party of up to 4, each passenger on their own row in `shuttle_trips`. |
| **Moon hubs and low gravity** | `PhobosHub`, `DeimosHub`, `MoonGravity`, `PhobosWalker`, `PhobosDepth`, `DeimosDepth` | Box-built hubs with a landing, a return console and a notice board; a walker with hops, steering and a tether; depths on foot. |
| **Expeditions and camps** | `book_expedition`, `Camp`, `CampProps`, `economy.json` (`expedition_nights` 2) | A permit at lab 30, a camp in the hub, supplies bought at booking, no 02:00 rescue for a camp sleeper. The trip row is `{moon, ends_at, expedition: true}` and ends by itself at 06:00 on the last morning (`Shuttle.expedition_end`). `expedition_nights()` is one number clamped to 1 to 4, and `trip_shape_problem` refuses an expedition to any moon but Deimos. |
| **Recall** | `TunnelRecall`, `CoopBeds` | 00:00 warning, 02:00 rescue, 50 CR and some ore, finds kept. The wallet never goes below 0: the crew takes what there is and waives the rest. |
| **Lab cover** | `LabSitter`, `lab_sitter` | **Already books several days:** `max_days` is 3 in `economy.json`, 40 CR a day taken at booking, a cancel refunds days not started, booked from the dome console for the next day. The saved `lab_sitter` field already holds a multi-day booking. |
| **Audit cadence** | `next_audit_day`, `_excused_units` | The auditor comes every `cadence_days` (5) mornings. `_excused_units` already excuses units whose standard was away at OIRM. |
| **Hazard cycles** | `ZoneHazards` | Vents on a cycle that is a pure function of `GameClock.elapsed_days`. Debris can copy this. |
| **Tarantulas** | `data/tarantula_species.json`, `enclosures`, `enclosure_origins` | A species is a row; `enclosures` is keyed by species id. There is **no morph field**. `enclosure_origins` is checked against the Runner and the Deimos cache species only. |
| **Commands** | `FarmCommands.ACTIONS`, `BELOW_ONLY`, `NO_WAKE`, `ON_A_MOON` | Host-run commands take the player from the connection. `fast_travel` is already a command (for the far sites). |

What does **not** exist: a way to float (the walker always has a floor), any trip longer than four nights (the code clamps at four), a species with a vacuum or radiation rule, a prestige item of any kind, and nothing beyond the polar caps (Polar Caps is built in slice 44, PR #313, not yet merged; this doc treats it as done).

Note: the Ice Caves, Valles and Olympus are the built far sites. Valles and Olympus are first reached by a long rover drive (`FAR_SITES`). The belt and moons cannot be driven, so they join `ZoneExposure.PLACES` but not `FAR_SITES`.

## 1. The idea in two lines

- **The belt** is a working outpost between the rocks: a ring of tin cans and tethers where nothing weighs anything. The new thing is **weightlessness**, and what it does to a calibration lab: a scale that measures weight reads about nothing here.
- **The outer moons** are the end of the line: ice shells over oceans, a hard sun of radiation from the giant planet next door, cold, and a trip that takes days. The new thing is **distance and dose**: you plan the whole trip before you go.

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

[ASSUMPTION] Both zones use the existing shuttle booking, the expedition permit and the camp. The new rule is a **long haul**: a trip that is nights, not hours. It has an **outbound window** and a separate **return window**.

| | Belt | Outer moons |
|---|---|---|
| How | Pad terminal, new row "Asteroid belt". Needs the expedition permit and an open outbound window. | Pad terminal, new row "Outer moons". Same permit, rarer window. |
| Stay | **3 nights** [PLACEHOLDER] in the camp. You are home at 06:00 on the return morning. | **4 nights** [PLACEHOLDER]. |
| Outbound window | Open 3 game days in every 9 [PLACEHOLDER], a pure function of the clock like `Shuttle.is_open`. Miss it and wait for the next. | Open 3 game days in every 15 [PLACEHOLDER]. |
| Return window | The same shape, **shifted by the stay**: cycle days 4 to 6 of 9 if the outbound is days 1 to 3. | Cycle days 5 to 7 of 15 if the outbound is days 1 to 3. |
| Fare | 150 CR per person [PLACEHOLDER], plus camp supplies per night, shown before booking. | 300 CR per person [PLACEHOLDER]. |

- **Why the stay and the windows agree.** The return window is the outbound window moved on by the stay, with the same width. Leave on any open day and your return morning is exactly the stay later, which always lands inside the return window. Belt: leave on day 1, 2 or 3, home on day 4, 5 or 6. Moons: leave on day 1, 2 or 3, home on day 5, 6 or 7. So the stay is fixed and nobody misses a window by planning. A test walks every open hour and checks the return morning is inside a return window.
- **The terminal shows each person's own return day** before they pay, as a date and a time (06:00 that morning). A party that leaves together comes home together.
- **A pure function, again.** Both windows come from the elapsed game time, so nothing is stored or sent. The trip row is the existing one (`expedition: true`, `ends_at`), so the return is already saved. The row check must accept the two new places and a longer `ends_at`.
- **The flight is an instant fade, with no transit state.** You arrive at the hub the moment you book, like the moon shuttles. The days are the nights in the camp. At the day's end a traveller is in the camp or at home, never "in transit". [ASSUMPTION] No transit gameplay (Question 4).
- **Never by accident.** The terminal shows length, cost, return day and what the lab does while you are gone (§3.3), then asks once.
- **Fast travel is dropped here on purpose.** `zones.md` §11 says these zones reuse "fast travel after the first visit". This doc does not: every trip is a booked long haul, as the moons already are. The pointer in `zones.md` now says so (Question 5).
- **Nothing is bookable until its hub exists.** The terminal rows stay hidden while `hub_scene` is empty in `zones.json` (§10).

### 3.2 Camps and the nights

Each hub has a camp (the `Camp` rule: supplies bought at booking, no rescue fee, counts as a bed). A day in the zone is like any other zone day: work, then sleep at the camp. [ASSUMPTION] No new rule for the nights themselves.

### 3.3 The lab at home

A 3 or 4 night trip is the longest absence in the game. The lab keeps drifting, robots water and collect spools, and the sitter covers the days you book. Three things the existing rules do not answer:

- **The auditor comes every 5th morning.** A 4 night trip can span one. [ASSUMPTION] Recommended: **the audit waits** (Question 7). Rules, so it cannot be abused:
  - It holds only when **every** player is away on the audit morning. If anyone is at the farm, the audit runs as usual.
  - A held audit runs the morning after the first player is home.
  - Each audit can be held **once**. A second trip cannot push it again.
  - The hold is a saved farm field (`audit_held_day`, §8). `_excused_units` is a precedent for excusing the audit.
- **A recall due at home** keeps its clock. The trip simply ends with a to-do list.
- **The sitter exists already** and books up to `max_days` days (3 today). A 4 night trip needs `max_days` 4 [PLACEHOLDER], a data change. The sitter is still booked from the dome console, so the pad terminal **warns** when no sitter covers the nights and offers nothing else. No new saved field.

## 4. The Asteroid Belt (lab band 70 to 85)

### 4.1 The idea

An outpost, "Slag Row" [PLACEHOLDER name]: a string of tin cans on tethers around one big rock, with a dock, a bar that is a closet, and a notice board. You hang off handholds, push off, and drift to a work site. The belt is **a place where positioning is the hazard**, not temperature.

### 4.2 The hub

A hand-made scene built from boxes, like `phobos_hub.tscn`.

| Hub piece | What it is |
|---|---|
| **Dock** | The shuttle arrives and leaves here. The terminal shows the return day and the way home. |
| **Notice board** | The belt's repeatable quests (§4.7). |
| **Giver** [ASSUMPTION] | One existing voice who "works a long claim out here now". |
| **Camp** | The nights (§3.2). |
| **Tin-can farm** | The spider farm (§4.6), in one can on the ring. |
| **Hub shop** | Suit clip, anchor line, shielded gear (§4.4). |
| **Hatch to the claims** | Where depth 1 starts. |
| **Thruster pack stand** | Stands where the rover pad stands elsewhere. There is no rover in free fall [ASSUMPTION]. |

The hub is fixed. Givers and the return terminal never move, and the hub is never level-gated.

### 4.3 Depths by seed

Each depth is a **claim**: a different rock, further out. Seeded by (farm seed, zone, depth, day), reseeded at 06:00, so every PC sees the same rock that day.

- **Depths 1 to 6** [PLACEHOLDER].
- **Deeper means farther:** a longer tether run, fewer handholds, richer finds. Depth 1 is the outpost's own rock; depth 6 is reached on a long coast.
- **Built from hand-made pieces** (crater, ridge, wreck, ore seam) stitched by the seed (`zones.md` §3.2).
- **A tether station** every third depth replaces the lift [ASSUMPTION]; repairing it costs parts and credits (`zones.md` §3.3), through the existing repair command.
- **Hard gate:** depths 4 to 6 need lab level 78 [PLACEHOLDER] and the depth 3 station repaired.

### 4.4 Hazards (time, items, wear)

| Hazard | What happens | Cost | The way out |
|---|---|---|---|
| **Drift** | A push-off that misses the handhold carries you past it. | **Time:** about 15 game min to catch the tether and come back. | The tether (full steering, flat steps, as `PhobosWalker`'s tether). |
| **Floating items** | A dropped tool or sample drifts off. | **Items:** the stack floats where it went; fetchable until 06:00, then gone. | A suit clip from the hub shop, 10 CR [PLACEHOLDER]. |
| **Vacuum** | Suit air is a clock, the same stamp as the Ice Caves' cold or Valles' thin air (a constant rate fits it). A spent suit stops finds. | **Time:** about 6 game hours of air [PLACEHOLDER]. | Refill at the hub; a grace on leaving. |
| **Debris pass** | A cloud of small rock crosses a work area on a cycle that is a pure function of the clock, like a vent. | **Wear:** an exposed pack instrument takes a knock and extra drift. | Shelter behind the rock for the 20 game min pass [PLACEHOLDER], or a shield loadout item. |
| **Long coast** | Deep claims need a longer push. | **Time:** about 30 game min per miss at depth 4 and below [PLACEHOLDER]. | An anchor line from the hub shop. |

- **Wear lands at the bench,** not at the moment. A debris knock adds drift to an instrument; the lab's calibration rules decide what that means at the next check.
- **The host decides who was hit.** The pass is a pure function of the clock. At the pass the host reads each player's last reported position and whether they hold a shield, and applies the wear. A guest never reports a knock, so a guest cannot skip one. [RISK] I did not trace how vents read position today; the debris slice settles it.
- **Floating items are saved.** A dropped stack is a saved, synced record (zone, depth, item, position, day), pruned to today, so a mid-day save keeps it and 06:00 clears it. Quest items and gauge blocks never float (`zones.md` §5).

### 4.5 The calibration twist: a lab with almost no gravity

The sketch says the belt is "a different calibration problem (almost no gravity)". Concretely:

- **A scale reads weight, so it reads about nothing.** The hanging field scale and any force instrument go quiet. That is not a fault; its reference no longer exists. In plain words: **weigh without weight**.
- **A new tool: the inertial balance** [ASSUMPTION]. It measures mass by timing a spring swing. That is a **time measurement**, so it is calibrated against the relay timebase and a standard mass, not against a reference weight.
- **What the player does:** time a standard mass's swing, time the sample's, compare, log. At the bench the usual rules apply: the balance can be out of tolerance, and the timebase can have drifted.
- **Why it works as a puzzle:** the player has to *notice* that the farm's own scale cannot be trusted here and pick the other instrument. That is a metrology idea, not a trick.
- **Honesty rule:** the balance drifts like every other instrument. It is not a free win.
- **Scope:** one new instrument and one calibration job, not a new instrument family (Question 9). [RISK] I did not trace how a new instrument is saved and synced; its slice settles that first.

### 4.6 The spider farm in a tin can

The sketch says "a spider farm in a tin can [ASSUMPTION]". It is still an assumption. Three readings (Question 10):

- **a. A farm you visit.** A sealed can on the ring holds tarantulas bred at the outpost. You catch one a day for the farm and bring it to a dome habitat. The animal is **a belt morph of an existing species**. The code has no morph field: a species is a row in `data/tarantula_species.json`, and `enclosures` is keyed by species id. So a morph is **a new species row that copies its base species' climate and silk numbers** and changes the name and look. No new climate numbers, no stat edge. This fits the rule in `zones.md`: a moon tarantula is never in the open, it is in a sealed, warm place someone built.
- **b. A farm you keep.** A second habitat in the can, a standing satellite farm. Needs new state and a way to feed animals from afar. Larger.
- **c. Flavour only.** The can is a prop and a line.

[ASSUMPTION] Recommended: **a**. The Orbital Silk-Spinner already has a space theme but is the Larder's animal, so the belt animal is a different morph (for example a pale, long-legged "Tin-Can Drifter" [PLACEHOLDER]) of an existing species.

- **One a day is a saved farm flag** (`belt_spider_day`, §8), so a reload or a second player cannot catch a second one.
- **The origin check grows.** `enclosure_origins` accepts only the Runner and the Deimos cache species today. The belt morph row must be added to that check.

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
| 70 [PLACEHOLDER] | Belt hub (warning below 70) | permit, an open outbound window, the license | NEW |
| 78 [PLACEHOLDER] | Belt depths 4 to 6 | depth 3 station repaired | NEW, hard gate |
| 80 [PLACEHOLDER] | The tin-can farm catch | a first visit | NEW, soft |

Warning wording at the terminal under level 70 [PLACEHOLDER]:

> "Recommended lab level 70. You are level 52. It is three nights out and a long way to ask for help. Go anyway?"

Yes goes in. It is information, not a wall.

## 5. The Outer Moons (lab band 85 to 99)

### 5.1 The idea

Two ice worlds, one trip. **Ganymede-style** is the safe landing: a quiet ice plain, a base, a magnetic field that keeps the worst radiation off. **Europa-style** is the deep work: a cracked shell over a salt ocean, where the surface dose is high and the work is shielded below it. [ASSUMPTION] Both are one zone with one hub and one depth family (Question 12).

### 5.2 The hub

"Frostline Base" [PLACEHOLDER] at the Ganymede-style landing.

| Hub piece | What it is |
|---|---|
| **Dock and terminal** | Return day and the way home. |
| **Notice board** | Repeatable quests (§5.7). |
| **Giver** [ASSUMPTION] | One existing voice on the long-haul desk. |
| **Camp** | The nights. |
| **Hub shop** | Cleats, heater cartridges, shielded instrument bag. |
| **Shelter** | A shielded bay with **zero dose**. Where the player resets a dose reading. |
| **Depth hatch** | Down into the ice. |

### 5.3 Depths by seed

Seeded like every other depth. Radiation **falls with depth** (ice shields), so this zone's shape is the opposite of the others:

- **Depth 1 is the surface:** highest dose, brightest, best surface finds.
- **Depths 2 to 6** [PLACEHOLDER] go down through the shell: lower dose each step, steady cold, slick ice, deep-ice finds (cores, sealed cavities, salts).
- **Depth 6 is the lowest:** a sealed window onto ocean water (a view, **not a swim**). No dose, longest climb back.
- **Why the inversion:** a high dose for a short rich surface run, or a safe slow dig below. Both are fair [ASSUMPTION].
- **A lift** every third depth, as everywhere. Depths 5 and 6 need lab level 94 [PLACEHOLDER] and the depth 3 lift repaired.

### 5.4 Hazards (time, items, wear): radiation, cold and the long trip home

| Hazard | What happens | Cost | The way out |
|---|---|---|---|
| **Radiation dose** | A per-player **accumulated dose**. It climbs fast on the surface and slowly in shallow ice, and stops in the shelter and on depth 6. At the limit a spent suit stops finds. | **Time:** about 2 game hours of surface work per full reading [PLACEHOLDER]. | The shelter (dose back to zero), or go deeper. |
| **Electronics wear** | Radiation upsets electronics (real). A pack instrument gets extra **drift** per dose taken. | **Wear:** lands at the bench, as found. | A shielded instrument bag, 40 CR [PLACEHOLDER]. |
| **Cold** | A steady cold stamp, slower than the Ice Caves'. | **Time:** a heater cartridge buys a few hours. | Cartridge, or the shelter. |
| **Slick ice** | A slide down a slope. | **Time:** back to the foot of it. | Cleats from the hub shop. |
| **The long trip home** | You come home on the return morning only. | **Credits:** leaving early is the recovery flight. | Plan the trip (§3, §5.5). |

- **Why dose is not a `cold_since` stamp.** The cold stamp is one time and the reading is a straight line from it, so it only fits a constant rate. Dose changes rate with depth and pauses in the shelter. So dose is **an accumulated value plus an update stamp, per player**: `dose_state`, player id to `[dose, stamp]`. The reading is `dose + rate(depth) * (now - stamp)`. The host **folds** it (`dose` takes the reading, `stamp` takes now) on every depth change, on entering or leaving the shelter, and on leaving the zone. Rates per depth are data: high on depth 1, lower on 2 to 5, zero on 6 [PLACEHOLDER].
- **Two readings, two fields.** Cold keeps the existing `cold_since` stamp (a constant rate fits it; `outer_moons` joins its zone branches). Dose uses `dose_state`. Both use the `used` / `is_out` / `blocks_finds` shape of `ZoneExposure`. Sleeping in the camp clears dose to zero [ASSUMPTION]. There is no grace on leaving, because the shelter is the reset.
- **Wear comes from the fold.** Each fold adds drift to the pack instrument in proportion to the dose taken since the last fold. A shielded bag scales it down. The host folds, so a guest cannot skip it.
- **Quest items and gauge blocks are exempt** from item loss.

### 5.5 Rescue and the long trip home

The 02:00 recall covers day trips. A camp sleeper has none (existing rule). The return morning is fixed (§3.1), so nobody misses a window by planning. Two things can still happen: someone wants home early, or a guest drops.

- **No death, no stranding.** Home before the return morning is a **recovery flight** [ASSUMPTION]: twice the fare, and you land at 06:00 the next morning. A bill, not shame (Question 13).
- **A short wallet is waived.** The crew takes what the shared wallet holds and waives the rest. It never takes the wallet below 0. This is the rule the 02:00 rescue already uses. You are never stuck for want of credits.
- **A guest who drops mid-trip keeps their trip.** The row is in `shuttle_trips` on the host, so on reconnect the host puts them back in the hub camp, not at home. The return morning still brings them home. They cannot disconnect their way home early; the recovery flight is the only early way. On disconnect the host folds the guest's `dose_state` and pauses it, so offline time is never dosed at a depth rate; reconnect puts them in the camp, where dose does not build.
- **There is no rover to strand.** The thruster pack and field kit belong to the hub.

### 5.6 The calibration side

Not a twist like the belt, a theme: **dose and time are the hazards, so the jobs are about counting.** [ASSUMPTION] A repeatable "Count the Dose" job: carry a dose badge, read it at the shelter, log it; the badge drifts like any instrument. It reuses the existing check-and-log flow with one more item.

**The badge does not replace the dose reading.** The badge reads the accumulated dose the player actually took (`dose_state`), with its own instrument error, and the job checks it against the shelter's reference. So the job works with the recommended option in Question 14. If Ryan picks the badge alone (option b), the badge becomes the only dose display and the job is the whole feature.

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

The sketch says "a prestige tarantula" and "a prestige standard" and nothing more. My reading, for Ryan to confirm (Questions 11 and 15):

- **The prestige tarantula.** A cosmetic morph of an existing species, found once per farm at the lowest depth, kept in a dome habitat like any animal. The morph is a new species row that copies its base species' numbers (§4.6), so it has **no stat advantage** [ASSUMPTION], and a rare animal cannot make a farm easier. Once per farm needs no new flag: `enclosures` is keyed by species id, so the farm cannot hold it twice. Option b is a new species with real climate numbers (needs species data and a habitat check).
- **The prestige standard.** A **water triple-point cell**: sealed pure water whose temperature is fixed by physics at 0.01 °C. A real intrinsic standard, like the silk standard from slice 34 (`intrinsic_standard` is an existing saved field), and it fits ice. [ASSUMPTION] Recommended: a display and a plaque in the lab, no stat. Owning it is a saved flag (`prestige_cell_owned`, §8). Option b gives it a small real use as a stable check for the terrarium thermometer. Option c adds a rung to the traceability chain.
- Neither bends the metrology. Neither is needed.

### 5.9 Soft gates and warning rows

| Lab level | Opens | Also needs | Status |
|---:|---|---|---|
| 85 [PLACEHOLDER] | Outer Moons hub (warning below 85) | permit, an open outbound window, the license | NEW |
| 94 [PLACEHOLDER] | Depths 5 to 6 | depth 3 lift repaired | NEW, hard gate |
| 95 [PLACEHOLDER] | The prestige finds | a first visit | NEW, soft |

Warning wording under 85 [PLACEHOLDER]:

> "Recommended lab level 85. You are level 60. Four nights out, hard radiation on the surface, and the window out opens every two weeks. Go anyway?"

## 6. Why two zones and not one

They test different things. The belt asks **how you move and measure with no gravity**; the moons ask **how well you plan**. They share a trip system, a hub shape and an exposure clock, so the second costs less than the first (Question 16 is the order).

## 7. Co-op and host authority

2 to 4 players are one contractor: one wallet, one rating, one host farm. The existing rules carry.

- **Anyone, anywhere.** Any player may take the trip, party up to `party_most` (4). One may stay and mind the lab.
- **Per-passenger trips.** Each passenger has their own trip row and returns alone (existing `shuttle_party`).
- **The day's end.** A traveller in a camp counts as in bed (`CoopBeds`). There is **no in-transit state** (§3.1), so no new bed rule.
- **Host runs every command.** Each is a host-run `FarmCommands.ACTIONS` entry, with the player taken from the connection, extra arguments refused, and checked on the host. This is the `take_phobos_find` pattern. The place lists matter: a command that needs the player away is in the `ON_A_MOON` style list, and one that must not wake a sleeper is in `NO_WAKE`.

| Command | Checked on the host |
|---|---|
| `book_long_haul` | permit, license, open outbound window, party, fare and supplies, return day |
| `call_recovery_flight` | the player has an open long-haul row; fee waived to what the wallet holds |
| `take_belt_find`, `take_moon_find` | zone open, find exists, player is there, not already taken |
| `catch_belt_spider` | player is at the can, `belt_spider_day` is not today |
| `drop_item`, `fetch_floater` | player is in a belt claim; quest items and gauge blocks refused |
| `buy_zone_gear` | at the hub shop; suit clip, anchor line, shielded bag |
| `repair_lift` (existing) | also used for the belt tether station and the moon lift |

Cleats and heater cartridges reuse the existing ice-cave gear [RISK: I did not trace whether it fits the moons as is].

| State | Kind |
|---|---|
| A debris pass, a dose rate | Pure function of the clock; not stored |
| A dose reading | **Saved and synced**: `dose_state`, per player, `[dose, stamp]` (§5.4) |
| Air and cold readings | The existing per-player `cold_since` stamp, saved and synced |
| A dropped item floating in a claim | **Saved and synced** while occupied: `floaters_today`, pruned to today; 06:00 clears them |
| A taken find | **Saved** per zone per day, pruned to today |
| The daily spider catch | **Saved and synced**: `belt_spider_day` |
| The audit hold | **Saved**: `audit_held_day` (0 for none) |
| Hub gear | The player's loadout [RISK: whether it takes three new items without a format change] |
| A repaired station or lift, a first visit, a camp used | **Saved**, permanent |
| Prestige tarantula, water cell | The tarantula is a species row in `enclosures`; the cell is a saved flag |

- **A guest who drops mid-trip** keeps the trip (§5.5). Finds were kept at pickup. No free way home.
- **Late join:** the farm sends the taken-finds list, the floaters and each player's dose at join, as it does today for finds and the cold stamp.
- [RISK] **A split party with different return days.** The terminal shows each person's own return day.
- [RISK] **The audit hold** needs the host to know every player is away (rules in §3.3).

## 8. Save and PROTOCOL impact

New saved fields, all with defaults, so old saves load as is:

- **`shuttle_trips`** (existing) accepts the belt and moons as places and a longer `ends_at`. `trip_shape_problem` must be loosened (today it allows Deimos only for an expedition).
- **`dose_state`** (per player, `[dose, stamp]`), synced through a new `FarmSync` key, as the cold stamp is.
- **`floaters_today`**, **`belt_spider_day`**, **`audit_held_day`**, **`belt_finds_taken`**, **`moon_finds_taken`** (finds per zone per day, pruned to today, in `SAVED_LATER`, synced like the Phobos list).
- **Gear** in the loadout, **station and lift repair flags** (following `lifts_repaired`) and **first-visit flags**.
- **`prestige_cell_owned`** (permanent). The tarantulas need species rows in `data/tarantula_species.json` and the origin check in `enclosure_origins` extended. There is no morph field to add.
- **`camps_open`** gains `asteroid_belt` and `outer_moons` (existing field).
- **No change** to the sitter fields: `lab_sitter` already holds a multi-day booking. `max_days` and the `expedition_nights` lookup are data.
- **Validators** in the style of the other farm checks, one per new field, so a bad file is refused cleanly. Each slice in §10 lists its own.
- `SaveGame.VERSION` stays 1.
- **`CoopSession.PROTOCOL`** is 60 on main today. Each slice that adds a synced field or command bumps it by 1. The Larder's slices also plan bumps, so **final numbers are set when the slices are built, from whatever main holds then** [PLACEHOLDER]. Each slice below says whether it bumps.
- No new autoload [ASSUMPTION].

## 9. Reuse and what is new

| Reuse as is | Change a little | New |
|---|---|---|
| Seeded depth pattern and integer hash | `Shuttle`: places, longer stay, a return window beside the outbound one | **A free-float walker** (`DriftWalker`): no floor, push-off, tether, a missed catch costs time |
| Shuttle booking, fares, party, windows as a pure clock | `book_expedition`: more nights, per-zone camps; `trip_shape_problem` | **Inertial balance** and its calibration job |
| Expedition permit, camp, supplies | `ZoneExposure.PLACES` and its per-zone branches | **Debris cycle** (a copy of the vent cycle) |
| Exposure stamp, grace, spent suit stops finds | `LabSitter`: `max_days` 3 to 4 (data only) | **Radiation dose reading** (`dose_state`) |
| Hubs from boxes (`PhobosHub`, `DeimosHub`) | The audit rule: it can wait, once | **Recovery flight** and its fee |
| Host-run find commands | `enclosure_origins` check | **Two hubs, two depth families** |
| `zones.json` rows and level gates; `lab_sitter` field | | **Prestige items** (cosmetic) and **belt and moon species rows** |

[RISK] `ZoneExposure` branches per zone in several functions. Two more zones add more branches. A small clean-up (a table, not an `if` chain) is cheaper than more `if`s and belongs at the start of the first slice.

## 10. Proposed code slices: "47 and up" is a placeholder

These numbers are **placeholders**. The final numbers are set when Ryan answers §12. Each slice follows the `oos-slice` pipeline, stays small and leaves the game playable. **Nothing is bookable until its hub exists:** the terminal rows stay hidden while `hub_scene` is empty in `zones.json`, so slices 47 and 48 cannot strand anyone. Every slice names its save, co-op and `PROTOCOL` effect and its tests. 15 slices, 47 to 61.

1. **Slice 47: long-haul rules (pure).** `Shuttle` extension: belt and moon places, per-zone stay, outbound and return windows, fares, the permit check, the recovery-flight price with the short-wallet rule, the loosened `trip_shape_problem`. `ZoneExposure` table clean-up. No scene. **Save:** none new (row check only). **Co-op/PROTOCOL:** none. **Tests:** every open outbound hour returns inside a return window; fare and supplies; a short wallet is waived and never goes below 0; the validator accepts the new rows and rejects a malformed row or a bad `ends_at`; save round-trip.
2. **Slice 48: booking, early return and the audit hold.** Host-run `book_long_haul` and `call_recovery_flight` (hidden until a hub exists); a dropped guest's trip is restored on reconnect; the audit hold with its rules; `max_days` 4. **Save:** `audit_held_day`. **PROTOCOL:** +1. **Tests:** the host refuses extra arguments, a duplicate, a closed window and a player already away; the hold applies only when everyone is away, once per audit, and survives save and reload; a reconnecting guest lands in the camp, never at home; a recovery flight with an empty wallet.
3. **Slice 49: belt hub.** `belt_hub.tscn` from boxes: dock, terminal row appears, board, camp, return console. **Save:** `camps_open` belt, first visit. **PROTOCOL:** none. **Tests:** arrive, sleep in camp, come home on the return morning, a guest in the hub, the terminal's sitter warning.
4. **Slice 50: `DriftWalker`.** The free-float walker alone: push-off, tether, a missed catch costs time. Tested in a bare room. It lands before any belt depth uses it. **Save and co-op:** none. **Tests:** pure motion and catch rules; a missed catch costs the set time.
5. **Slice 51: belt depths 1 to 3.** `BeltDepth` (seeded), host-run `take_belt_find`, the air stamp on `cold_since`. One find kind. **Save:** `belt_finds_taken`. **PROTOCOL:** +1. **Tests:** the same layout from the same seed; the host rejects an out-of-zone, a duplicate and an already-taken find; save round-trip and prune to today; a spent suit stops finds.
6. **Slice 52: belt hazards and gear.** The debris cycle with host-decided wear, floating items (`drop_item`, `fetch_floater`), suit clip, anchor line and the shielded bag (`buy_zone_gear`; the Belt shop sells it, §4.2, so it lands here rather than in 58), the tether station through `repair_lift`. **Save:** `floaters_today`, gear in the loadout. **PROTOCOL:** +1. **Tests:** floaters survive a mid-day save and reload and clear at 06:00; quest items and gauge blocks never float; the host, not the guest, applies a debris knock; a shielded player takes none.
7. **Slice 53: belt calibration twist.** The inertial balance, the weighing job, the quest. **Save and co-op:** whatever a new instrument needs [RISK: not traced]; settle it first. **Tests:** the balance drifts like any instrument; the scale reads near zero here.
8. **Slice 54: tin-can farm.** The sealed can, `catch_belt_spider`, the belt species row, the habitat link. **Save:** `belt_spider_day`, the `enclosure_origins` check extended. **PROTOCOL:** +1. **Tests:** a second catch the same day is refused, also after a reload and from a second player; the validator rejects a bad origin.
9. **Slice 55: belt deep.** Depths 4 to 6, the long coast, the hard gate. **Save:** repair flag. **PROTOCOL:** none. **Tests:** the gate refuses under level 78 or without the station.
10. **Slice 56: Outer Moons hub.** `moon_hub.tscn`, shelter, camp, board, the terminal row. **Save:** `camps_open`, first visit. **PROTOCOL:** none. **Tests:** as slice 49, plus the shelter reads zero dose.
11. **Slice 57: dose and wear rules (pure).** `dose_state`, the depth rate table, the fold, the shelter reset, wear from the fold. No scene. **Save:** `dose_state`. **PROTOCOL:** +1. **Tests:** a walk across depths gives the same dose however the folds are split; save round-trip; the validator rejects a bad pair; late join sends dose.
12. **Slice 58: moon depths.** `MoonDepth` (seeded), host-run `take_moon_find`, dose and cold in the depths, cleats, heater (the shielded bag already exists from slice 52). **Save:** `moon_finds_taken`. **PROTOCOL:** +1. **Tests:** the host rejects an out-of-zone and a duplicate find; a spent suit stops finds; the shielded bag lowers wear.
13. **Slice 59: moon deep and the dose job.** Depths 5 to 6, the lift, the hard gate, "Core for the Lab" and "Count the Dose". **Save:** repair flag. **PROTOCOL:** none. **Tests:** the gate; the badge reads the true dose within its error.
14. **Slice 60: prestige.** The prestige tarantula row and the water cell. **Save:** `prestige_cell_owned`, the origin check. **PROTOCOL:** +1. **Tests:** the farm cannot hold the tarantula twice; the cell flag survives a reload.
15. **Slice 61: co-op hardening.** Two-PC test: players in different zones, late join, a guest dropping mid-trip and coming back (still in the camp), the audit hold with a split party. **Highest risk; second reviewer.**

The order assumes the belt first (Question 16). If the moons go first, 56 to 60 move up, and 47 and 48 still come first.

## 11. Contradictions and gaps found in existing docs

- **`zones.md` §11 says these zones reuse "fast travel after the first visit".** This doc **deliberately drops that** for the two zones (§3.1, Question 5). The pointer in `zones.md` §11 flags it. The moons already use the shuttle, not `fast_travel`.
- Polar Caps (hub and depth 1) is built in slice 44, PR #313, which is not merged yet. This doc assumes it lands first; the belt and outer moons are the next unfilled zones after it.
- `zones.md` describes expeditions as 2 to 3 days and `economy.json` has `expedition_nights` 2. A 4 night trip is outside that; the number must become per-zone. `trip_shape_problem` also refuses any expedition but Deimos.
- The auditor comes every 5th morning and a 4 night trip can span one. No doc says what happens (§3.3).
- The sitter already books several days (`max_days` 3). An earlier draft of this doc said one.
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

3. **How do the transfer windows work with a fixed stay?**
   - a. A separate outbound and return window, the return one shifted by the stay, and the return day shown at booking (recommended: the stay is fixed and nobody misses a window by planning).
   - b. One window, and a missed one means days of waiting. The stay stops being fixed.
   - c. No windows; leave any day. Loses "plan the trip".

4. **Does the flight take days?**
   - a. No: an instant fade. The days are the nights in the camp, and nobody is in transit at the day's end (recommended: simplest, and no co-op rule for someone who is at no place).
   - b. The flight takes game days and a traveller is in transit. Needs a transit state and a co-op rule for it.

5. **Do these zones keep "fast travel after the first visit" from `zones.md`?**
   - a. No: every trip is a booked long haul, as the moons already are (recommended: distance is the point; `zones.md` is flagged as changed).
   - b. Yes: a free fast travel to the hub after the first visit. Undoes the long trip.
   - c. Only the belt, with a shorter trip. Two systems to build.

6. **What permit is needed?**
   - a. The expedition permit (lab 30) you already have, plus a soft warning under the band's level (recommended: reuses what exists).
   - b. A new deep-space permit at lab level 70.
   - c. No permit; the shuttle license is enough.

7. **What happens to the auditor on a long trip?**
   - a. The audit waits when every player is away, once per audit, and runs the morning after the first player is home (recommended: a trip you planned cannot fail an audit you could not attend, and it cannot be chained).
   - b. The auditor comes anyway and the sitter covers it.
   - c. The audit comes on its own day and counts as failed if the lab is empty.

8. **How do you move in the belt?**
   - a. A free-float walker: push off, drift to a handhold, a tether that gives full steering (recommended: it is the belt's whole feel, and `PhobosWalker`'s tether is a start).
   - b. The Phobos low-gravity hop, with a tether.
   - c. A fixed grid with a "tether" button and no real floating.

9. **What is the belt's calibration twist?**
   - a. A new inertial balance and a calibration job: weigh without weight by timing a spring swing (recommended: real science, ties to the relay timebase, one instrument).
   - b. The existing scale gets a "zero-g mode" and nothing new.
   - c. Flavour only: a phone line, no instrument.

10. **What is the spider farm in a tin can?**
    - a. A sealed can at the outpost: catch one belt-morph tarantula a day and bring it home (recommended: follows "a moon tarantula lives in a sealed, warm place someone built").
    - b. A second habitat you keep and feed at the belt. Needs new state.
    - c. Flavour only; no animal.

11. **What is the prestige tarantula?**
    - a. A cosmetic morph of an existing species (a new species row copying its base's numbers), once per farm at the lowest depth, no stat edge (recommended: keeps habitat rules and cannot make a farm easier).
    - b. A new species with real climate numbers. Needs species data and a habitat check.
    - c. One prestige animal per moon (needs two moons; see Question 12).

12. **Is the outer moons one zone or two?**
    - a. One zone, one hub, with a safe side and a deep side (recommended: one hub to build and one gate).
    - b. Two hubs, Ganymede-style and Europa-style, sharing depth rules.

13. **What if someone wants home before the return morning?**
    - a. A recovery flight home for twice the fare, landing next morning; if the wallet is short the crew takes what is there and waives the rest, never below 0 (recommended: a bill, not a death; nobody is stranded or stuck for credits).
    - b. The usual 50 CR rescue at 02:00, as everywhere. Camp sleepers have none today.
    - c. No early home; you wait for the return morning.

14. **How is radiation shown?**
    - a. An accumulated dose per player with an update stamp, a shelter that resets it, and a deeper-is-safer shape; "Count the Dose" is a separate badge job that reads that dose with its own error (recommended: it fits a rate that changes with depth, and matches why ice is a shield).
    - b. A "dose badge" item you read and log, and nothing else. The badge becomes the only display.
    - c. Just more cold: one stamp with a different word. It cannot show a changing rate.

15. **What is the prestige standard?**
    - a. A water triple-point cell: a display and a plaque in the lab, no stat (recommended: a real intrinsic standard, fits ice, keeps "prestige and cosmetics").
    - b. The same cell with a small real use: a stable check for the terrarium thermometer.
    - c. A new rung on the traceability chain.

16. **Which zone first?**
    - a. The belt first, then the moons (recommended: a shorter trip, adds the free-float walker, and the moons reuse that work).
    - b. The moons first.
    - c. Both hubs together, then both depths.

### 12.1 Ryan's answers (2026-11-30)

Ryan chose the recommended option for every question on 2026-11-30. These answers replace the matching [ASSUMPTION] markers above; numbers stay [PLACEHOLDER] until tuned.

| # | Question | Ryan's answer |
|---|---|---|
| 1 | How you get there | a. Long-haul trips on the existing shuttle and expedition system, booked at the pad terminal. |
| 2 | Trip length | a. Belt 3 nights, outer moons 4. |
| 3 | Windows with a fixed stay | a. Separate outbound and return windows; the return day is shown at booking. |
| 4 | Does the flight take days? | a. No: an instant fade. Nobody is in transit at the day's end. |
| 5 | Fast travel after the first visit | a. No: every trip is a booked long haul. `zones.md` §11 changes. |
| 6 | Permit | a. The existing expedition permit (lab 30), plus a soft warning under the band's level. |
| 7 | Auditor on a long trip | a. The audit waits when every player is away, once per audit, and runs the morning after the first player is home. |
| 8 | Moving in the belt | a. A free-float walker: push off, drift to a handhold, a tether with full steering. |
| 9 | Belt calibration twist | a. A new inertial balance and calibration job (timed spring swing). |
| 10 | Spider farm in a tin can | a. A sealed can at the outpost: catch one belt-morph tarantula a day and bring it home. |
| 11 | Prestige tarantula | a. A cosmetic morph (a species row copying its base), once per farm at the lowest depth, no stat edge. |
| 12 | Outer moons: one zone or two | a. One zone, one hub, a safe side and a deep side. |
| 13 | Going home early | a. A recovery flight at twice the fare, landing next morning; a short wallet is waived, never below 0. |
| 14 | Radiation display | a. An accumulated dose per player with an update stamp, a shelter that resets it, deeper is safer; "Count the Dose" is a separate badge job. |
| 15 | Prestige standard | a. A water triple-point cell: a display and a plaque, no stat. |
| 16 | Which zone first | a. The belt first, then the moons. |

## 13. Assumptions in one place

- Both zones use the existing shuttle, expedition permit and camp; trips of 3 and 4 nights, with an outbound and a return window (§3).
- The flight is an instant fade; no transit state (§3.1).
- The audit holds only when everyone is away, once per audit (§3.3).
- Slag Row and Frostline Base are working names.
- Each hub has an existing voice as giver (§4.2, §5.2).
- The belt has a thruster pack and no rover (§4.2).
- A tether station replaces the lift on the belt's third depth (§4.3).
- The inertial balance is one new instrument (§4.5).
- Belt animals are a new species row that copies an existing species (§4.6).
- Moon radiation falls with depth, so the surface is the high-dose, high-pay run (§5.3).
- Dose is an accumulated value with an update stamp per player, not a `cold_since` stamp (§5.4).
- The recovery flight costs twice the fare and lands next morning; a short wallet is waived, never below 0 (§5.5).
- A dropped guest keeps their trip (§5.5).
- The prestige tarantula and standard are cosmetic (§5.8).
- No story beat sits above level 60; everything here is repeatable.
- Every number in this doc is a [PLACEHOLDER] unless Ryan has already given it. Ryan gave only the bands (70 to 85 and 85 to 99) and the idea of each zone.
