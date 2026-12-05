*Concept by Gemini 4 Neon, 2026-12-05. It could read the repo (CLI).*

# Starter Quest Series Concept Brief — *Out-of-Spec*

## 1. The Sender: Mars's Public Space Agency

### Name Options
1. **MASA — Mars Aeronautics and Space Administration** *(working name used below)*: Immediately reads as "Mars NASA," sets up dry civil-service comedy and legacy form numbers (`MASA-104-B`).
2. **ARSA — Areological Research & Space Administration**: Grounded sci-fi using the real term *areology*; feels slightly older and more academic than MASA.
3. **MSO — Mars Surface Office**: Modest, underfunded public-servant energy—sounds like one desk, a humming CRT, and a 2031 laminator.

### Who They Are & How They Fit Beside BNH and OIRM
Before **BNH (Brightwell-Nonesuch Habitats)** leased Pavonis Shelf Station under a 99-year "Public-Private Continuity Charter," **MASA** built the outpost as a public science station. MASA no longer owns the lease—BNH holds your five-year contract—and MASA does not keep the primary standards (**OIRM** does, in orbit, and won't open an account for you until Lab Level 12).

What MASA still has is a statutory mandate from 2036 to send a **Field Custodian Onboarding Packet** to every new operator on the Shelf. Because their orbital brochure server was decommissioned years ago, **MASA Field Liaison (Desk 4B)** sends it as short text messages to your phone. They are the third corner of the triangle:
- **BNH** owns your paperwork and bills you for breathing out of tolerance.
- **OIRM** owns the truth and waits for you to earn a seat at the table.
- **MASA** roots for you, quietly apologizes for BNH's fine print, and cares deeply about honest measurement.

### Voice & Tone
Warm, nerdy, slightly apologetic civil servants who love real science and are gently embarrassed by their own legacy forms. Short phone-sized messages (2–4 sentences), zero lecturing, dry bureaucratic humor. Never names raw keyboard keys—refers to *the controls guide*, *the quest log*, or *your dome link*.

### Three Sample Texts
> **MASA Field Desk:** Welcome to Pavonis Shelf. BNH says you signed page 47(b), which legally makes you our new Station Custodian. We are required by the 2036 Charter to orient you, and also we genuinely want your turnips to survive.

> **MASA Field Desk:** Quick heads-up: BNH's compliance drone logs overdue stickers at 50 CR each. Our 2036 budget does not cover your fines, though we can send you a very encouraging PDF once the printer cools down.

> **MASA Field Desk:** You passed a traceable calibration with a clean uncertainty ratio. Desk 4B clapped. There are two of us, and one was holding a mug, so it was mostly a tap, but it was sincere.

---

## 2. Quest-by-Quest Outline (10 Quests, Lab L1 → L10)

### Integration with Existing Quests
- **Replaced:** Lin's three terse Day 1 farm-board stubs (`first_water`, `read_the_probe`, `first_calibration`) are folded into **Q1–Q3** so the player gets one coherent phone thread instead of duplicate prompts, while still meeting Dr. Lin on Day 1.
- **Reused & wrapped:** `thirsty_probe` (Lin), `warmly_dispatch` (Odalys), `every_sticker_counts` (Vance), `a_clean_line` (Odalys), `to_the_click` (Bram), `missing_blocks` (Orin), `beacon_run` (Orin), `certified_in_three_fonts` (Chet), and `colony_wildlife_survey` (OIRM) stay intact—MASA hands off into them naturally.

> **XP Note:** Cumulative Lab XP below tracks MASA quest rewards + required action XP (calibrating 25, spool 25, Tier 1 buy 113, Tier 1 cal 38) plus `warmly_dispatch` (100). On a **Day 5 clean audit**, the repo's existing `lab_clean_audit` (250) + `every_sticker_counts` (250) adds +500 Lab XP immediately—see the tuning note in Section 3.

---

### Quest 1: Welcome to Pavonis Shelf (`masa_01_orientation`, `player`)
- **Trigger / Gate:** Day 1 morning (auto-offered; replaces `first_water`).
- **Opening Text:** *"MASA Field Desk: Morning, Custodian. You are driving a remote rover over a satellite link while BNH bills the lease. Open your controls guide if the wheel feels strange, till one plot cell, and drop a seed—the cistern waters planted ground at dawn."*
- **Steps:** Open the controls guide `[NEW: counter controls_opened]` (optional/auto-completes if already opened), till a cell (`till`), plant a seed (`plant_crop`).
- **Teaching Beat:** Core premise (remote rover + satellite link), where basic help lives (controls guide, quest log, phone), and dawn cistern watering.
- **Reward:** 25 CR, 25 Lab XP, 15 Agronomy XP.
- **Lab Level at End:** **L1** (25 / 50 XP).
- **Fun / Surprise Moment:** Closing text notes that BNH has already classified your first tilled row as *"agricultural infrastructure (provisional)."*
- **Hook:** *"Now switch over to the dome. Something on your bench expired before breakfast."*

### Quest 2: The Sticker That Expired at 03:00 (`masa_02_hygrometer`, `farm`)
- **Trigger / Gate:** After Q1 (replaces `first_calibration`).
- **Opening Text:** *"MASA Field Desk: Your dome catch cup will fail until the Terrarium Hygrometer is back in spec—its gold sticker expired at 03:00. Step into the dome, open the hygrometer at the cal bench, and calibrate it against the MD-2P humidity generator."*
- **Steps:** Calibrate `terrarium_hygrometer` at the bench (`cal_log`, `traceable: true`, `not_performed_by: "Manager"`). Optional bench mini-game (`hold_the_reading` or `set_the_zero` per instrument data).
- **Teaching Beat:** **What calibration is**: opening freezes the **as-found** reading; comparing against a reference standard judges pass/indeterminate/fail and sets **as-left**; green (≤ 80 % MPE), amber (≤ 100 %), red (out of tolerance). Explicitly links the failed catch cup to the hygrometer.
- **Reward:** 50 CR, 25 Lab XP (+25 from cal = 50), 25 Calibration XP.
- **Lab Level at End:** **L2** (75 / 105 XP).
- **Fun / Surprise Moment:** The catch cup immediately works afterward; MASA texts: *"See? The water was fine. The dome just refuses to trust an expired sticker."*
- **Hook:** *"Dr. Lin is eyeing your soil probe outside. She says the turnips know something your rover does not."*

### Quest 3: Trust the Turnip (`masa_03_quiet_cost`, `farm`)
- **Trigger / Gate:** After Q2 / Day 2 (replaces `read_the_probe`; wraps Lin's `thirsty_probe`).
- **Opening Text:** *"MASA Field Desk: An out-of-spec soil probe never throws an alarm—it just quietly costs you 15 % to 40 % at Dr. Lin's crate. Read the plot's soil probe, calibrate it with your gravimetric kit, and sell Lin one in-spec crop."*
- **Steps:** Read soil probe (`read_probe`), calibrate `soil_probe` against `gravimetric_kit` (`cal_log`, optional `set_the_zero` mini-game—MASA notes you can skip mini-games anytime, or play for tighter as-left error and +10 %/+20 % credits), sell 1 in-spec crop (`crops_sold_in_spec`).
- **Teaching Beat:** **Why calibration matters economically** (silent revenue loss from bad data, not loud failure) + optional mini-games.
- **Reward:** 60 CR, 25 Lab XP (+25 from cal = 50), 25 Agronomy XP.
- **Lab Level at End:** **L3** (125 / 166 XP — **Daily asks unlock!**).
- **Fun / Surprise Moment:** If the player hits Reference on `set_the_zero`, MASA relays that Dr. Lin *"weighed the turnip twice out of spite and found nothing wrong."*
- **Hook:** *"Speaking of quiet drift—check your rover's steering after a lap or two."*

### Quest 4: Pulling to Starboard (`masa_04_drift_and_field`, `player`)
- **Trigger / Gate:** After Q3.
- **Opening Text:** *"MASA Field Desk: Everything drifts daily, and the steering encoder drifts with every meter you drive—usually red past 130 m. Use ZERO STEERING on your phone for a quick field zero, then run an ore survey to mine 1 crystal-ore fissure and dig 1 cell."*
- **Steps:** Use `ZERO STEERING` on the phone `[NEW: counter zero_steering]`, mine 1 fissure (`mine_fissure`, with step prompt showing the ore-survey action), dig 1 cell (`dig`, with step prompt showing the dig action).
- **Teaching Beat:** **Usage drift vs. time drift** and **field zero vs. bench calibration** (ZERO STEERING stops the pull in two seconds, but does not replace a traceable bench sticker). Naturally teaches the "hidden" ore-survey and dig controls via contextual prompts.
- **Reward:** 50 CR, 25 Lab XP, 25 Field Ops XP, 25 Earthworks XP.
- **Lab Level at End:** **L3** (150 / 166 XP).
- **Fun / Surprise Moment:** MASA warns that BNH calls diagonal tire tracks *"unapproved artistic expression."*
- **Hook:** *"If the rover felt sluggish out there, your uplink lag is climbing. Time to meet your coworker indoors."*

### Quest 5: Eight Legs, Lower Latency (`masa_05_spiders_and_silk`, `farm`)
- **Trigger / Gate:** After Q4 (bridges directly into Odalys's `a_clean_line`).
- **Opening Text:** *"MASA Field Desk: Your Curlyhair tarantula spins optical silk that drops uplink lag from 450 ms down toward 50 ms. Check the terrarium in the dome to track its molt, collect a silk spool when it drops, and seat it at the relay dish. (Also: Dr. Lin will not enter the dome. Respect the boundary.)"*
- **Steps:** Inspect terrarium `[NEW: counter inspect_tarantula]` (displays clear molt-progress hint and notes Husbandry 3 puts molt status on the phone), collect 1 silk spool (`collect_spool`). *(Seating it triggers Odalys's `a_clean_line` for another +100 Lab XP & `thread_the_spool`!)*
- **Teaching Beat:** Tarantula husbandry, molt-to-spool cycle, uplink lag (50–450 ms), and an early **Sentinel warning** in the completion text: *"If you ever spot a Sentinel tarantula later, lights off and walk slow—they bolt before you can apologize."*
- **Reward:** 50 CR, 30 Lab XP (+25 from spool = 55), 50 Husbandry XP *(lifts player to Husbandry 2–3, near phone molt-tracking)*.
- **Lab Level at End:** **L4** (205 / 232 XP).
- **Fun / Surprise Moment:** Completion text notes BNH's bio-security bot tried to issue the spider an employee badge.
- **Hook:** *"Check the calendar: Inspector Vance and AUD-1T land on Day 5 morning."*

### Quest 6: Before the Drone Lands (`masa_06_audit_prep`, `farm`)
- **Trigger / Gate:** Day 4 morning or after Q5 (bridges into Vance's `every_sticker_counts` and Odalys's `warmly_dispatch`).
- **Opening Text:** *"MASA Field Desk: Inspector Vance audits every 5th morning—50 CR per overdue sticker, plus a credibility hit. Calibrate one instrument on the bench, inspect its traceability chain and TUR, and survive your first audit. Passes lengthen your 5 d intervals; fails shorten them."*
- **Steps:** Complete 1 traceable calibration (`cal_log`), have 1 audit on file (`audit_log`, `ever: true`).
- **Teaching Beat:** **Audits, calibration intervals, traceability chains, TUR, and credibility** (Provisional 0 → Trusted 30 → Accredited 60). If the player uses the one-time Manager's grace, MASA's alternate ending `[existing endings system]` laughs gently about the mug ring on the bench—confirming there is no permanent failure.
- **Reward:** 75 CR, 25 Lab XP (+25 cal + 100 from `warmly_dispatch` = 150 on grace path).
- **Lab Level at End:** **L6** (355 / 386 XP on grace path; **L11** if Day 5 was a clean audit—see Section 3).
- **Fun / Surprise Moment:** Two endings: clean audit earns Desk 4B's "sincere tap"; grace audit earns *"Wait—is that Odalys's mug ring on your bench? Do not mention it to BNH."*
- **Hook:** *"Bram's bay is open down the road. He sells Tier 1 standards once you have a clean audit—and he knows what is buried under your dirt."*

### Quest 7: Shop Talk & Buried Steel (`masa_07_bram_and_blocks`, `player`)
- **Trigger / Gate:** After Q6 (bridges into Bram's `to_the_click` and Orin's `missing_blocks`).
- **Opening Text:** *"MASA Field Desk: Drop by Bram's bay to see his Tier 1 standards and rover bay—your wheels will need re-torquing every 1500 m. While you are digging on the farm, keep an eye out for buried reference gauge blocks from the original survey."*
- **Steps:** Visit Bram's bay `[NEW: counter visit_bram]` and unearth 1 buried reference block (`blocks_found`, `ever: true`).
- **Teaching Beat:** **Standard tiers** (Tier 0 → Tier 1 from Bram at L5 + clean audit → OIRM at L12), rover wheel maintenance (`1500 m`), and Earthworks/buried gauge blocks.
- **Reward:** 60 CR, 35 Lab XP, 35 Earthworks XP, 25 Robotics XP.
- **Lab Level at End:** **L7** (390 / 474 XP).
- **Fun / Surprise Moment:** MASA admits the buried gauge blocks were *"misplaced during the 2037 handover—please do not tell OIRM we lost a whole case in a turnip field."*
- **Hook:** *"You have more than turnips out here. Check the scale, the animals, and your daily asks."*

### Quest 8: Neighbors, Livestock & Future Hands (`masa_08_station_life`, `farm`)
- **Trigger / Gate:** After Q7 (bridges into `colony_wildlife_survey`, daily asks, and future Job Board / robots).
- **Opening Text:** *"MASA Field Desk: Metrology is not just crops. Calibrate the hanging field scale and weigh a hen, goat, or rabbit—OIRM only trusts calibrated weights. Also check the farm board for daily asks; once you reach Trusted credibility (30) and Lab Level 10, paid calibration jobs open up."*
- **Steps:** Calibrate `hanging_field_scale` (`cal_log`, `traceable: true`), weigh 1 animal (`weigh_animal`).
- **Teaching Beat:** Animals & field scales, daily asks (L3+), why **credibility** matters (unlocks paid jobs at Trusted 30, later Accredited 60), and a tease of **robots** (`WATER`, `COLLECT SPOOL`, `CALIBRATE` cards) once the lab grows.
- **Reward:** 75 CR, 30 Lab XP (+25 cal = 55), 30 Agronomy XP, `xp_certificate: 25` *(introduces spendable XP certificates)*.
- **Lab Level at End:** **L7** (445 / 474 XP).
- **Fun / Surprise Moment:** Completion text notes the goat tried to eat the hanging scale's calibration tag.
- **Hook:** *"One last briefing before we close your file: the tunnel mouth and the sky."*

### Quest 9: Into the Dark (And Back Before 00:00) (`masa_09_zones_and_hazards`, `player`)
- **Trigger / Gate:** Lab L5+ and after Q8 (bridges into Orin's `beacon_run`, `two_sunsets`, and Kestrel's `first_flare_night`).
- **Opening Text:** *"MASA Field Desk: The Lava Tubes are open at the tunnel mouth. Drive in, mine 1 fissure or place 1 beacon, and get back before 00:00—past 02:00, recovery charges a rescue fee. Also mark Day 10: solar flare nights bring out Kestrel's gray market. Cheap standards, zero traceability."*
- **Steps:** Enter Lava Tubes (`reached_lava_tubes` or mine 1 fissure inside `mine_fissure`), return to the surface/dome `[NEW: counter return_from_zone]` (completes even if rescued, with a dry joke about the tow bill).
- **Teaching Beat:** **Zones & future hazards**: tunnel midnight recall (`00:00`) / `02:00` rescue fee, **Solar Flare nights** (Day 10+) and Kestrel's gray-market trade-off (cheap vs. untraceable), and why the **Flooded Aquifer** opens at L8.
- **Reward:** 80 CR, 35 Lab XP, 30 Field Ops XP.
- **Lab Level at End:** **L8** (480 / 572 XP — **Certificate Wall & Flooded Aquifer unlock!**).
- **Fun / Surprise Moment:** If the player actually triggers the `02:00` rescue, MASA's alternate ending says: *"We saw the tow invoice. Technically you returned. Form 104-B accepts 'returned by winch.'"*
- **Hook:** *"Your certificate wall just went up. One final signature closes Form 104-B."*

### Quest 10: Sign-Off on Form 104-B (`masa_10_graduation`, `farm`)
- **Trigger / Gate:** After Q9 (requires L5 + clean audit for Bram's Tier 1 stock).
- **Opening Text:** *"MASA Field Desk: Last step of the 2036 Charter. Buy any Tier 1 standard from Bram and log one traceable calibration with it. Do that, and Desk 4B stamps your onboarding complete—and stops texting you before coffee."*
- **Steps:** Own/buy any Tier 1 standard (`counter: buy_standard`, `ever: true`), complete 1 traceable calibration (`cal_log`, `traceable: true`).
- **Teaching Beat:** **Upgrading the traceability chain** (Tier 0 → Tier 1 lowers uncertainty and raises TUR), tying together audits, standards, and the road to L10 (Job Board + Deeper Lava Tubes) and L12 (OIRM account).
- **Reward:** 100 CR, 50 Lab XP (+113 Tier 1 buy + 38 Tier 1 cal = 201), 50 Uncertainty XP, **Keepsake:** `masa_pocket_rule` (*"MASA Pocket Steel Rule — Stamped 2036, calibration expired 2037. Desk 4B kept it anyway."*).
- **Lab Level at End:** **L10** (681 / 679 XP — **Job Board & Deeper Lava Tubes unlock!**).
- **Fun / Surprise Moment:** MASA's final message signs off with *"Warmly—no, sorry, that is BNH's thing. Sincerely, Desk 4B."*

---

## 3. The Finale (Lab L7–L10) & Handoff to the Open Game

By the end of **Q10**, a brand-new player has spent ~1–2 hours on Pavonis Shelf and concretely experienced every pillar of *Out-of-Spec*:
- **Metrology:** As-found vs. as-left, tolerance bands, daily vs. usage drift, intervals, TUR, traceability chains, standard tiers, and why an out-of-spec instrument quietly bleeds money or breaks equipment.
- **Station life:** Farming, mining, digging/gauge blocks, rover service, spiders/silk/lag, animals, daily asks, and zone expeditions—plus knowing robots, paid jobs, and OIRM sit just ahead.
- **Open-game handoff:** Q10 lands right as the **Certificate Wall (L8)**, **Flooded Aquifer (L8)**, **Job Board (L10 + Trusted 30)**, and **Deeper Lava Tubes (L10)** open, with **OIRM (L12)** two levels away. MASA's thread goes quiet (archiving cleanly), leaving the player with active hooks into Chet (`certified_in_three_fonts`), Orin (`beacon_run`, `missing_blocks`), Bram (`to_the_click`), Kestrel (`first_flare_night`), and OIRM (`paperwork_from_orbit`).

> **XP Tuning Note:** In the current repo, a player who gets a **clean audit on Day 5** receives +250 (`lab_clean_audit`) + 250 (`every_sticker_counts`) = +500 Lab XP in one morning, jumping from L4 to L11 during Q6. That is still fine (no quest breaks), *or* trimming `every_sticker_counts` from 250 to 100 Lab XP keeps both Day 5 clean-audit players and Day 5 grace-path players landing squarely in **L8–L10** at Q10.

---

## 4. The Help & "Look Out For" Layer

- **Help without lecturing:** Q1 points once at *the controls guide* (F1) and *the quest log* (O) inside natural onboarding text; Q4 and Q7 rely on the existing `step.prompt` field so the UI dynamically renders the player's actual bound key for ore survey (`V`) and dig (`G/H`) next to the step—matching the tilling hint playtesters loved, without ever hardcoding keys in saved phone text.
- **Hazards foretold before they bite:**
  - **Audits & drift:** Q2–Q6 teach green/amber/red, intervals, and the 5-day audit schedule *before* Day 5 lands.
  - **Sentinel tarantula:** Q5's completion text gives the rule (*lights off, walk slow*) **before** the player ever encounters one.
  - **Tunnel recall (`00:00` / `02:00`) & Solar Flare nights (Day 10+):** Q9 introduces both as operational notes, never scolding, with zero permanent loss.
  - **Credibility:** Q6 and Q8 tie credibility directly to **Trusted (30) → Job Board**, giving players a clear reason to care about clean audits beyond the 50 CR fine.

---

## 5. Fixes for Playtest Pain Points

| Playtest Pain Point | How This Series Fixes It |
|---|---|
| **Hidden keys (ore survey, dig, etc.)** | Q1 surfaces the controls guide; Q4 & Q7 attach `step.prompt` to ore survey and dig so the HUD shows live key prompts just like the beloved tilling hint. |
| **Sentinel rules explained only after it bolts** | Q5 delivers the lights-off / slow-approach rule as a friendly tip from Desk 4B before the player ever meets a Sentinel. |
| **Failed catch cup doesn't point at hygrometer** | Q2 explicitly pairs the failed catch cup with the expired hygrometer sticker—and a small `[NEW]` catch-cup failure tooltip reinforces it in-world. |
| **Steering red becomes noise** | Q4 contrasts 2-second field `ZERO STEERING` against bench calibration so players learn to treat steering red as a quick habit, not an ignored alarm. |
| **Molt and spool collection unclear** | Q5 walks the player into the dome to inspect the terrarium, explains the molt-to-spool cycle, and rewards 50 Husbandry XP to bring Husbandry 3 (phone molt tracker) within easy reach. |
| **Fines barely matter next to crop income** | Q6 & Q8 spotlight **credibility** (needed for Trusted 30 / Job Board) and **interval shortening** (more bench time), framing audits around reputation and time rather than just 50 CR. |
| **Days feel short** | Every quest is 1–2 short actions that piggyback on normal daily chores (never forcing wasted days), and Q9 teaches midnight recall so players plan tunnel runs calmly. |

---

## 6. `[NEW]` List (Smallest First)

1. **New cast/sender ID (`masa`)** in `data/dialogue_dispatches.json` and `data/quests.json` (plus 1 keepsake `masa_pocket_rule`).
2. **Catch-cup failure hint line `[NEW]`**: One line of UI text when the dome catch cup fails while the hygrometer is out of spec (*"Catch cup aborted—Terrarium Hygrometer out of tolerance"*).
3. **Five lightweight quest counters `[NEW]`** in `GameState.action_counts` (zero XP, tracked like `read_probe`): `controls_opened`, `zero_steering`, `inspect_tarantula`, `visit_bram`, `return_from_zone`.
4. **Phone sender label & collapsible thread/tab `[NEW]`**: Upgrade the 8-line plain dispatch log to show a **sender tag** (`MASA`, `BNH`, `LIN`, etc.) and an unread dot/filter so MASA's onboarding texts stay readable alongside daily BNH dispatches and never get scrolled off-screen.

---

## 7. Single Best Idea

**Make MASA's texts come from an earnest, underfunded *public* space agency trapped in a 2036 handover charter with BNH.** Positioning MASA as the warm, nerdy third corner between BNH's corporate fine print and OIRM's lofty orbital standards gives the player an ally who *wants* them to understand real metrology—so every tutorial beat feels like a sympathetic civil servant slipping you the real manual under the counter, rather than a game system lecturing you. And when Desk 4B stamps Form 104-B at Lab Level 10 and politely signs off, the player feels like they graduated into the real station rather than having the training wheels yanked off.

