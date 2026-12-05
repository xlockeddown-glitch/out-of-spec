*Concept by Gemini 4 Hydrogen, 2026-12-05. It saw only the brief, not the repo.*

# Starter Quest Series: MASA Onboarding (Lab Levels 1–10)

## 1. The Sender

### Name Options
1. **MASA — Mars Aeronautical & Survey Administration** *(recommended)*: Immediately reads as "Mars NASA," grounded in civil-service earnestness.
2. **ARES — Aresian Research & Exploration Service**: Clean, realistic acronym; slightly less overtly comedic.
3. **MARSCOM — Mars Civil Survey & Orbital Operations**: Dry, mid-century agency vibe.

*(The texts below use **MASA**; any of the three swaps in without changing a beat.)*

### Who They Are & Relationship to BNH and OIRM
MASA is the cash-strapped public space agency that built Pavonis Shelf Station and still holds its surface-science mandate—but outsourced habitat operations and logistics to **BNH (Brightwell-Nonesuch Habitats)** under a 99-year lease. When BNH's fine print on page 47(b) turned your calibration certificate into a five-year metrology contract, MASA's **Field Liaison Desk (Desk 4)** quietly opened an onboarding thread on your phone.

- **BNH** owns the lease, runs the audits, and cares that every sticker is green.
- **OIRM** (Orbital Institute of Reference Measures) keeps the primary standards and is the metrology supreme court.
- **MASA** sits in the middle: polite, underfunded civil servants who respect OIRM's science, quietly roll their eyes at BNH's paperwork, and want you to understand the actual metrology before BNH's automated audits fine you for things nobody explained.

### Voice & Tone
Earnest, slightly apologetic public-sector bureaucracy. Dry humor about legacy hardware, budget cuts, and BNH's fine print. Never preachy, never mean—like a friendly civil servant slipping you the real manual under the table. Signs off simply (`— Desk 4, MASA`).

### Three Sample Texts
> **MASA [07:05]:** Welcome to Pavonis Shelf. BNH's contract says you're "fully briefed," which in our experience means nobody told you where the light switches are. Check the farm board and your controls guide before touching anything expensive. — Desk 4, MASA

> **MASA [11:20]:** Quick note on BNH's catch cup: it isn't broken. It's just trusting a hygrometer whose sticker expired before your shuttle landed. Calibrate the meter, not your expectations. — Desk 4, MASA

> **MASA [18:40]:** Budget memo: our rover steering encoders drift after about 130 m. BNH calls this "operator character." We call it a reason to use the phone zero in the field and the rotary table at home. — Desk 4, MASA

---

## 2. Quest-by-Quest Outline

*(Note on existing starters: This series **wraps** Lin's `first_water`, `read_the_probe`, and `first_calibration`; `a_clean_line`; Vance's `every_sticker_counts`; Odalys's `warmly_dispatch`; and Bram's `to_the_click`—sequencing them via phone context rather than replacing them. `missing_blocks` and `first_flare_night` are hooked at the end.)*

---

### Quest 1: Public-Lease Orientation
- **Trigger / Gate:** Day 1 morning, after the initial `"Notices are up on the farm board"` dispatch (Lab Level 1, 0 XP).
- **Opening Text (verbatim):**
  > **MASA:** Welcome to Pavonis Shelf. BNH's lease says you're "self-orienting," so here's the cheat sheet: open your controls guide if a tool's button isn't obvious, and check your quest log to track jobs. Start at the farm board—Dr. Lin left your first water and soil-probe notices there. — Desk 4, MASA
- **Player Steps:**
  1. Open the controls guide and quest log (soft check / hint acknowledgment).
  2. Visit the farm board and accept/complete Dr. Lin's `first_water` and `read_the_probe` (till, plant, water a crop plot, and read the Plot Soil-Moisture Probe).
- **Teaching Beat:** Introduces the core loop (farm + instruments), shows where help lives (controls guide, quest log, phone), and surfaces the soil probe's questionable reading.
- **Reward:** 50 CR, 25 Lab XP, 15 Agronomy XP. *(Plus Lin's board rewards.)*
- **Lab Level at End:** **Level 2** (25 quest XP + ~25 from Lin's starter = ~50 XP; L2 requires 50 XP).
- **Fun / Surprise Moment:** MASA's casual admission that BNH's "self-orienting" clause is just a euphemism for no manual.
- **Hook:** Lin's probe reading looks off—leading straight into your first bench calibration.

---

### Quest 2: As-Found, Not As-Wished
- **Trigger / Gate:** Completing `read_the_probe` (Lab Level 2).
- **Opening Text (verbatim):**
  > **MASA:** Saw your soil-probe log. If that probe is out of spec, your crops can grow dry or waterlogged and sell to Dr. Lin for 15–40 % less. Head inside the dome to the cal bench. Freeze the as-found reading first—never guess what an instrument was doing before you touched it. — Desk 4, MASA
- **Player Steps:**
  1. Enter the habitat dome and take the **Plot Soil-Moisture Probe** to the cal bench.
  2. Open the instrument (freezes **as-found** reading), select a standard, and run **CALIBRATE** (optional *Set the Zero* / *Hold the Reading* mini-game).
  3. Review the **as-left** reading, tolerance band (green/amber/red), and 5-day interval.
- **Teaching Beat:** Core metrology: **as-found vs. as-left**, **tolerance**, **calibration intervals**, and **why an untrue instrument quietly costs you money** (crop sale penalty).
- **Reward:** 60 CR, 30 Lab XP, 25 Calibration XP, 15 Uncertainty XP.
- **Lab Level at End:** **Level 3** (50 + 25 cal + 30 quest = **105 XP**; L3 requires 105 XP, unlocking daily asks).
- **Fun / Surprise Moment:** Seeing the as-found error on the bench and realizing the probe wasn't "just a little off"—it was quietly taxing your harvest.
- **Hook:** MASA notes another instrument in the dome started Day 1 already expired.

---

### Quest 3: The Sticky Catch
- **Trigger / Gate:** Completing Quest 2, or inspecting the dome catch cup (Lab Level 3).
- **Opening Text (verbatim):**
  > **MASA:** One BNH "feature" we inherited: the Terrarium Hygrometer's sticker was already expired when you arrived. If the dome catch cup fails to collect water, don't kick the cup—bring the hygrometer to the bench with the MD-2P humidity generator. — Desk 4, MASA
- **Player Steps:**
  1. Check the dome catch cup / Terrarium Hygrometer (observing the expired red status).
  2. Calibrate the **Terrarium Hygrometer** against the **MD-2P humidity generator** at the cal bench.
  3. Return to the catch cup and run it successfully.
- **Teaching Beat:** **Expired stickers have real physical consequences** (the catch cup relies on true humidity data). Also introduces matching the right standard (MD-2P) to the instrument.
- **Reward:** 75 CR, 35 Lab XP, 25 Calibration XP; keepsake: *MASA Dampness Waiver (Void)*.
- **Lab Level at End:** **Level 4** (105 + 25 cal + 35 quest = **165 XP**; 1 XP shy of L4's 166 XP, or **166+ XP** if the player did any daily/extra cal).
- **Fun / Surprise Moment:** The catch cup immediately working once the hygrometer is green—making the "best lesson in the game" crystal clear instead of mysterious.
- **Hook:** You've fixed stationary dome gear; next, your rover starts pulling to one side.

---

### Quest 4: Pulling to Starboard
- **Trigger / Gate:** Rover drives ≥ 100 m total, or Steering Encoder turns amber/red (Lab Level 3–4).
- **Opening Text (verbatim):**
  > **MASA:** Rover pulling? The Steering Encoder drifts with distance and goes out of tolerance around 130 m. You can run ZERO STEERING on your phone for a quick field fix, but BNH doesn't count a field zero as a calibration. Bring it to the PX-1 rotary table when you're back. — Desk 4, MASA
- **Player Steps:**
  1. Use **ZERO STEERING** on the phone to straighten the rover in the field.
  2. Return to the dome and calibrate the **Rover Steering Encoder** on the **PX-1 rotary table**.
- **Teaching Beat:** **Usage-based drift** vs. daily drift, and the crucial metrology distinction between a **field zero/adjustment** (helps you drive) and a **traceable calibration** (logged against a standard with a real interval).
- **Reward:** 70 CR, 40 Lab XP, 25 Calibration XP, 20 Robotics XP.
- **Lab Level at End:** **Level 5** (166 + 25 cal + 40 quest = **231 XP**; with any single extra action/crop cal, hits **232 XP / L5**, unlocking the Lava Tubes and Tier 1 standards gate pending a clean audit).
- **Fun / Surprise Moment:** Watching the rover immediately stop fighting you after ZERO STEERING, then seeing the bench still show the encoder's true drift until calibrated.
- **Hook:** With the rover behaving, MASA asks you to check the station's lifeline: the spider-silk uplink.

---

### Quest 5: Silk in the Uplink *(wraps `a_clean_line`)*
- **Trigger / Gate:** Day 3 morning or completing Quest 4 (Lab Level 4–5).
- **Opening Text (verbatim):**
  > **MASA:** Our telemetry piggybacks on BNH's relay dish, and that dish runs on tarantula silk. When a spool wears down, uplink lag climbs toward 450 ms. Check your Curlyhair in the terrarium—if a molt or spool is ready, collect it and seat it at the relay dish. — Desk 4, MASA
- **Player Steps:**
  1. Inspect the Curlyhair tarantula in the dome terrarium (explaining molt timing & spool collection).
  2. Collect a silk spool and install it at the **Relay Dish** (optional *Thread the Spool* mini-game, completing `a_clean_line`).
  3. Inspect the **Relay Dish Azimuth** or **Relay Mast Timebase** status.
- **Teaching Beat:** Introduces **tarantula husbandry, molts, and silk spools**, and connects biological upkeep to **uplink latency (50–450 ms)**—making remote rover control feel snappy again.
- **Reward:** 80 CR, 45 Lab XP, 30 Husbandry XP, 20 Robotics XP.
- **Lab Level at End:** **Level 5** (232 + 45 quest = **277 XP**; L6 is 305 XP).
- **Fun / Surprise Moment:** The absurdity of high-precision Mars telemetry literally depending on a spider's silk spool—and the instant drop in lag when it's seated.
- **Hook:** Day 5 is approaching, and MASA warns that BNH's auditor is about to drop by.

---

### Quest 6: Audit Eve *(wraps `every_sticker_counts` & `warmly_dispatch`)*
- **Trigger / Gate:** Day 4 morning (or 1 day before first Day 5 audit).
- **Opening Text (verbatim):**
  > **MASA:** Heads-up: Inspector Vance and AUD-1T audit every 5th morning. Every overdue instrument costs 50 CR and credibility. Check your remaining gauges—atmosphere, thermometer, field scale—and get them green before 06:00 tomorrow. If you slip once, "the Manager" usually covers the first slip-up. — Desk 4, MASA
- **Player Steps:**
  1. Check all active station instruments (Dome Atmosphere Gauge, Terrarium Thermometer, Hanging Field Scale).
  2. Calibrate any amber/red instruments before the Day 5 morning audit.
  3. Complete the Day 5 audit with Inspector Vance & AUD-1T (`every_sticker_counts` / `warmly_dispatch`).
- **Teaching Beat:** **Audit cadence (every 5th morning)**, **credibility bands** (Provisional 0 → Trusted 30 → Accredited 60), and **why staying ahead of intervals beats paying 50 CR fines**. Also softens failure anxiety with the forgiving first-audit safety net.
- **Reward:** 100 CR, 35 Lab XP, 25 Uncertainty XP *(plus **250 Lab XP** if the Day 5 audit is clean!)*.
- **Lab Level at End:**
  - *Clean audit path:* 277 + 25 cal + 35 quest + 250 clean audit = **587 XP → Level 9** *(L8 is 474, L9 is 571; unlocks Certificate Wall & Flooded Aquifer)*.
  - *Forgiven first-audit path:* 277 + 25 cal + 35 quest = **337 XP → Level 6** *(L6 is 305; MASA texts a mug-ring joke and lets you earn the clean-audit XP on Day 10)*.
- **Fun / Surprise Moment:** Either AUD-1T's deadpan approval on a clean sweep, or Odalys's overnight mug ring if you missed one—fine-print comedy either way.
- **Hook:** With Tier 1 standards unlocked (or nearly unlocked), MASA sends you to Bram's scrapyard bay.

---

### Quest 7: Torque, Tires & Tier 1 *(wraps `to_the_click`)*
- **Trigger / Gate:** Completing Quest 6 (Lab Level 6–9).
- **Opening Text (verbatim):**
  > **MASA:** Now that you've survived an audit, swing by Bram's bay. Your rover wheels need re-torquing every 1500 m, and Bram carries Tier 1 standards once your lab is cleared for them. Watch how a tighter standard improves your TUR on the bench. — Desk 4, MASA
- **Player Steps:**
  1. Drive to **Bram's bay** and complete `to_the_click` (check Rover Tire Gauge / wheel torque, optional *Torque to Spec* mini-game).
  2. Browse Bram's Tier 1 standards; if Lab Level ≥ 5 and clean audit is done, buy a Tier 1 standard (or inspect the **traceability chain** & **TUR** at the bench).
- **Teaching Beat:** **Rover maintenance (1500 m wheel re-torque)**, **Traceability to OIRM**, and **Test Uncertainty Ratio (TUR)**—why better standards shrink measurement uncertainty.
- **Reward:** 100 CR, 40 Lab XP, 25 Earthworks/Robotics XP *(plus **75 Lab XP** if buying a Tier 1 standard and **100 Lab XP** if calibrating it)*.
- **Lab Level at End:**
  - *Clean-audit + Tier 1 buy:* 587 + 40 + 75 = **702 XP → Level 10** *(L10 is 679, unlocking Deeper Lava Tubes and the Job Board once Credibility reaches 30)*.
  - *Forgiven-audit path:* 337 + 40 = **377 XP → Level 6** (approaching L7 at 386 XP).
- **Fun / Surprise Moment:** Bram's blunt contrast between "guessing with a wrench" and feeling the real click on *Torque to Spec*.
- **Hook:** MASA points your newly serviced rover toward the rocks and the Lava Tubes.

---

### Quest 8: Below the Shelf *(hooks `missing_blocks`)*
- **Trigger / Gate:** Completing Quest 7 (Lab Level 5+ opens Lava Tubes).
- **Opening Text (verbatim):**
  > **MASA:** Field Ops memo: there are crystal-ore fissures and buried reference gauge blocks out past the shelf. Check your controls guide for the ore scanner and dig tools. If you enter the Lava Tubes, watch the clock—recall hits at 00:00, and a 02:00 rescue isn't free. — Desk 4, MASA
- **Player Steps:**
  1. Use the **ore survey** tool near a crystal-ore fissure and mine/dig a sample (using dig/fill controls).
  2. Visit the **Lava Tubes mouth** (and optionally speak to Old Orin for `missing_blocks`), then return above ground before **00:00**.
- **Teaching Beat:** Introduces **mining, digging/filling, buried reference blocks**, and **zone expedition hazards (00:00 recall / 02:00 rescue fee)**—surfacing previously hidden survey/dig controls.
- **Reward:** 90 CR, 40 Lab XP, 30 Field Ops XP, 25 Earthworks XP.
- **Lab Level at End:** **Level 7–10** (Forgiven-audit path: ~417 XP → **L7** [386 XP]; Clean-audit path: **L10+**).
- **Fun / Surprise Moment:** Uncovering a real reference artifact in the dirt—and realizing Old Orin's geology stories aren't entirely tall tales.
- **Hook:** Back on the surface, MASA has two last briefings: barnyard math and a very jumpy spider.

---

### Quest 9: Hens, Goats & Quiet Steps
- **Trigger / Gate:** Completing Quest 8.
- **Opening Text (verbatim):**
  > **MASA:** Two quick items before we close your file: the farm's Hanging Field Scale handles animals too (hens, goats, rabbits), and robot cards can automate watering, spools, and bench work. Also—if you spot the Sentinel tarantula outside, kill your lights and move slow. It bolts if startled. — Desk 4, MASA
- **Player Steps:**
  1. Weigh an animal with the **Hanging Field Scale** (or inspect/run a **Robot card**: `WATER`, `COLLECT SPOOL`, or `CALIBRATE`).
  2. Acknowledge MASA's **Sentinel field bulletin** (or approach the Sentinel area with lights off / slow speed without spooking it).
- **Teaching Beat:** Introduces **animals**, **robot automation cards**, and **the Sentinel's rules *before* the player accidentally triggers a bolt**.
- **Reward:** 85 CR, 35 Lab XP, 25 Husbandry XP, 20 Robotics XP.
- **Lab Level at End:** **Level 7–10** (Forgiven-audit path: ~452 XP → **L7**, approaching L8 at 474 XP; Clean-audit path: **L10+**).
- **Fun / Surprise Moment:** Weighing a fidgeting goat on a calibrated field scale while a robot politely waters your turnips.
- **Hook:** One final MASA memo prepares you for Day 10's solar flares and the open contract ahead.

---

### Quest 10: The Gray Frequency *(hooks `first_flare_night` & Job Board)*
- **Trigger / Gate:** Completing Quest 9 (or Day 9+).
- **Opening Text (verbatim):**
  > **MASA:** That wraps Desk 4's onboarding. Going forward: watch for solar flare nights starting around Day 10 (a trader named Kestrel uses the static), push your credibility to 30 for the Job Board, and aim for Lab Level 12 to open your OIRM account. Good luck out there. — Desk 4, MASA
- **Player Steps:**
  1. Review your **Certificate / Credibility** standing (check progress toward Trusted 30 and OIRM at L12).
  2. Complete any one calibration, crop sale, or daily ask to close out the MASA onboarding thread.
- **Teaching Beat:** Sets long-term horizons (**Solar Flare Nights / Kestrel**, **Credibility 30 Job Board**, **OIRM at L12**) without forcing a wait for Day 10.
- **Reward:** 120 CR, 50 Lab XP, 25 Calibration XP; keepsake: *MASA Honorary Field Intern Lanyard (Expired)*.
- **Lab Level at End:**
  - *Forgiven-audit path:* ~502 XP → **Level 8** *(474 XP; unlocks Certificate Wall & Flooded Aquifer)*.
  - *Clean-audit path:* ~750+ XP → **Level 10+** *(679 XP; Job Board & Deeper Lava Tubes ready)*.
- **Fun / Surprise Moment:** Your graduation keepsake from MASA is an *expired* lanyard—proof you now belong to BNH's sticker economy.
- **Hook:** Seamless handoff to dailies, Orin's `missing_blocks`, Kestrel's `first_flare_night` on Day 10, Chet's rivalry (`certified_in_three_fonts`), and the Job Board.

---

## 3. The Finale

By the end of Quest 10 (Lab Level 8–10, roughly 60–110 minutes of play), the player:
- **Understands metrology in practice:** as-found vs. as-left, tolerance bands, daily vs. usage drift, intervals, field zeroing vs. traceable calibration, TUR, and the quiet financial cost of out-of-spec tools.
- **Has touched every core loop:** farming, bench calibration, mini-games, rover maintenance, tarantula husbandry/spools, ore survey/digging, animals/robots, and zone awareness.
- **Hands off cleanly to the open game:** MASA steps back from active guidance (remaining a contact in the phone), leaving the player pointed directly at **Trusted Credibility (30)** for the Job Board, **Day 10 Flare Nights** with Kestrel, **Old Orin's missing blocks**, **Chet's rivalry**, and **OIRM at Lab Level 12**.

---

## 4. The Help and "Look Out For" Layer

Instead of wall-of-text tutorials, MASA distributes signposting across the first hour:
- **Help Discovery (Quest 1):** Never names keys in phone text; directs players to *"the controls guide"* and *"the quest log"*, reinforcing the existing `[E] verb` prompts and contextual tilling-style hints.
- **Future Hazards Without Lecturing:**
  - **Drift & Fines:** Taught through *consequence* (crop price drop in Q2, catch cup failure in Q3, steering pull in Q4, audit eve in Q6).
  - **Tunnel Recall (00:00 / 02:00 fee):** Mentioned naturally when you first get ore/tube clearance (Q8).
  - **The Sentinel:** Explained *before* first contact (Q9)—lights off, move slow.
  - **Solar Flare Nights & Kestrel:** Previewed as a "weather & gray-frequency advisory" right before Day 10 (Q10).

---

## 5. Fixes for the Playtest Pain Points

1. **Failed catch cup doesn't point at the hygrometer:** Quest 3 explicitly links the catch cup failure to the pre-expired Terrarium Hygrometer (and we can pair this with a one-line contextual hint on a failed cup check).
2. **Hidden keys (ore survey, dig/fill):** Quest 8 tells the player to check the controls guide for ore survey and dig tools right when those mechanics become relevant.
3. **Steering red becomes noise:** Quest 4 explains *why* it happens (130 m usage drift) and separates quick phone `ZERO STEERING` from real bench calibration.
4. **Sentinel rules explained only after it bolts:** Quest 9 delivers MASA's lights-off / slow-approach rule proactively.
5. **Molt and spool collection unclear:** Quest 5 walks the player into the terrarium to inspect molt/spool state and connect it directly to relay lag (50–450 ms).
6. **Fines feel small next to crop income:** Quest 2 highlights the **15–40 % crop penalty** from an untrue soil probe—making calibration matter to your wallet, not just to Vance's 50 CR fine.
7. **Days feel short:** Keeping quests short, phone-delivered, and farm-scoped eliminates wasted running back and forth to NPCs just to read exposition.

---

## 6. `[NEW]` List (Smallest First)

1. **`[NEW]` Sender field / contact tag on phone log:** Add a simple `sender` tag (e.g., `MASA`, `BNH`, `Vance`) and optional unread indicator to the existing 8-line dispatch card—no full chat UI needed.
2. **`[NEW]` Phone-triggered quest delivery:** Allow `data/quests.json` quests to trigger and advance via phone messages (farm-scope/player-scope safe for co-op) rather than requiring a physical board pickup.
3. **`[NEW]` Lightweight quest checks:** Add 3–4 simple state checks to `quests.json`: `opened_controls_guide` / `opened_quest_log`, `used_phone_zero_steering`, `inspected_catch_cup`, and `entered_zone_mouth` (Lava Tubes).
4. **`[NEW]` Contextual hint hooks (optional, 2 lines):** One hint when the catch cup fails while the hygrometer is red, and one when steering hits red for the first time, mirroring the existing tilling hint.

---

## 7. Your Single Best Idea

**Use MASA as the "translator" between BNH's fine print and real metrology, and turn the pre-expired Terrarium Hygrometer into Quest 3's "aha" moment.** Playtesters already called the catch cup failing under a bad hygrometer *"the game's best lesson"*—it only failed as a tutorial because nothing pointed at *why* the cup failed. By having MASA tip you off that BNH left the hygrometer expired before you even landed, the player experiences honest metrology firsthand: a silent sensor error breaks a real habitat system, fixing the sensor fixes the system, and the joke lands on BNH's paperwork rather than the player's frustration.

