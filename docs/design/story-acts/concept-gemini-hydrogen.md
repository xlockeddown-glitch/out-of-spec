*Concept from Gemini 4 Hydrogen, 2026-12-05, asked through the local AI router (large_context route, pinned incumbent) with the brief in [README.md](README.md#sources). Kept as the model wrote it; not checked line by line. See the README for the fact check and the recommended path.*

# Out of Spec: Design Concepts for Acts II–IV

All player-facing numbers below are `[PLACEHOLDER]` until tuned. Proposed names are marked *(proposed)*. Player-facing sample lines follow NIST SP 811 spacing (e.g., `2 d`, `25 °C`, `40 %`) and keep phone texts under ~30 words through the existing shared phone log.

---

## 1. The Rogue Lab State and Its Glitches

### What the player sees and does
1. **Slow creep, not a switch:** As instruments go overdue or stay out of tolerance without recall cleanup, the lab's tone shifts subtly. No "ROGUE MODE ON" siren plays. Instead, minor visual absurdities appear first.
2. **Tier 1 — *Wobbly*:** Calibration stickers on instruments slowly rotate a few degrees per minute. The phone HUD clock stops showing exact timestamps and prints `"~06:00"` or `"Probably morning"`. Dust Turnips harvested from plots watered by an overdue moisture probe pop out cubic (**Square Dust Turnip** *(proposed)*) and sell for `[PLACEHOLDER: 40 %]` of standard price as "structural produce."
3. **Tier 2 — *Wonky*:** Rover steering inverts intermittently on the field link (pressing left steers right). The Trellis/Jig robot begins misreading reference tags and occasionally sticks bright green `IN SPEC` decals onto boulders, shipping crates, and Bram's toaster, logging smug entries in the shared phone log. Conservatory tarantulas sense climate drift, stop spinning, and **sulk**—causing slotted silk spools to lose `[PLACEHOLDER: 50 %]` of their buff (rover lag creeps back; Gossamer link drops frames).
4. **Tier 3 — *Full Rogue*:** A localized, `[PLACEHOLDER: 2 m]`-wide rain column pours steadily indoors *exclusively* over the primary calibration bench whenever a hygrometer is `[PLACEHOLDER: 3 d]`+ overdue. Spiders abandon hides to spin messy webs directly across bench displays (which players must brush away before reading) and hoard loose sticker rolls inside tank hides. Audit fines escalate via the existing repeat-offence counter, Lin refuses bailout seed money with one blunt text, and ACCREDITED / Intrinsic Silk / Larder progression locks until cleared.
5. **Co-op:** Rogue is a single shared farm state. One player neglecting field beacons or leaving a `suspect_units` batch unresolved pushes the shared meter up—causing the bench to rain on the bench player and the rover to invert for the field player.

### How it works mechanically
A host-calculated `rogue_score` updates whenever any sensor ticks overdue, enters/leaves tolerance, or gains/clears `suspect_units`:

```text
rogue_score =
  sum(days_overdue * dependency_weight)
  + sum(out_of_tolerance * [PLACEHOLDER: 4])
  + (suspect_units.size() * [PLACEHOLDER: 2])
  + (active_interlock_overrides * [PLACEHOLDER: 5])
```

- **Dependency weight:** Reflects downstream reliance (e.g., rover steering encoder = `[PLACEHOLDER: 1]`, soil probe feeding irrigation = `[PLACEHOLDER: 2]`, conservatory climate probe feeding *N* tanks = `N`, primary Tier 0 standard = `[PLACEHOLDER: 5]`).
- **Four bands (`rogue_tier` 0–3):**
  - `0 (Nominal)`: `0` to `[PLACEHOLDER: 5]`
  - `1 (Wobbly)`: `[PLACEHOLDER: 6]` to `[PLACEHOLDER: 14]`
  - `2 (Wonky)`: `[PLACEHOLDER: 15]` to `[PLACEHOLDER: 29]`
  - `3 (Full Rogue)`: `[PLACEHOLDER: 30]`+
- **Silk degradation:** Reuses the existing molt-pause condition. When `rogue_tier >= 2` or a tank's sensor is out of band, spiders enter `sulking = true`: spool production pauses, and equipped silk multipliers scale by `0.5` (Tier 2) or `0.0` (Tier 3).

### Build cost & reuse
- **Reuses:** Sensor overdue/out-of-tolerance flags, `suspect_units`, existing rover steering drift physics, molt-pause checks, silk spool slot multipliers, audit fine & repeat-offence logic, shared phone log.
- **New code (`PROTOCOL Y`):** Host `rogue_score` / `rogue_tier` computation and farm-sync field; `sulking` flag on tanks; crop variant tag (`square_turnip`); UI clock override; bench rain particle trigger; rotating-sticker shader; sensor-web interactable blocker.

### `[NEW]` items
- **Square Dust Turnip** *(proposed)* (novelty crop variant/tag).
- **Webbed Sensor Clutter** (temporary world interactable over bench/tank glass).
- **Bram's Stickered Toaster** (world decal target in the lab bay).

### Sample lines
1. **Phone Log (`[JIG-1]`):** `"Logged IN SPEC on Basalt Boulder #4. Tolerance ±0.00 %. You are welcome."`
2. **Phone Header (Tier 1+):** `"~06:00 · Pavonis Shelf · Weather: Indoors (wet over Bench 1)"`
3. **Lin (when bailout blocked):** `"I fronted seed money when you were broke, not when your hygrometer thought the room was underwater."`
4. **AUD-1T (Tier 2 audit):** `"Sticker yaw detected: +14 °. My optical unit is experiencing distress. Issuing penalty."`
5. **Dispatch (Tier 3):** `"Good news: soil moisture is 40 %. Bad news: that reading came from Bram's toaster. Warmly, Dispatch."`

### Risks & rule conflicts
- **Comedy vs. grief:** If inverted steering or indoor rain makes bench mini-games physically unplayable, players get frustrated rather than amused. *Mitigation:* Keep bench mini-games readable once webs are brushed off; indoor rain is purely audio-visual comedy over the bench, never breaking instruments.
- **Co-op blame:** One reckless player could tank a crew's run. *Mitigation:* Shared phone log clearly names the neglected instrument (`"Soil Probe SP-3 (Field) -> +6 rogue"`), keeping pressure on the paperwork, not personal hostility.

---

## 2. The Long Recal and the "Returned to Spec" Stamp

### What the player sees and does
1. **Trigger:** Whenever `rogue_tier >= 2` (or credibility falls back to PROVISIONAL with `suspect_units > [PLACEHOLDER: 3]`), a standing Lab Quest—**The Long Recal**—pins automatically, and a compact **Recal Track** banner appears at the top of the shared phone log.
2. **Step 1 — Clear the conservatory & roots:** Brush webs off bench/tank displays, calibrate the conservatory climate probes first, and wait `[PLACEHOLDER: 1 d]` for tank bands to stabilize so spiders stop sulking and silk buffs return.
3. **Step 2 — Rebuild the trace top-down:** Calibrate Tier 0 / reference standards first, then every `suspect_units` instrument, then field/rover encoders. On the existing phone traceability view, red broken lines turn amber (*stabilizing*) and then green (*traceable*).
4. **Step 3 — Park or verify robots:** Any Trellis unit with overdue encoders or active interlock overrides must be manually recalibrated (and overrides cleared).
5. **Step 4 — The Hard Audit (No Grace):** Once the Recal Track hits `100 %` (`0` overdue, `0` suspect, `rogue_tier == 0`), the player requests or waits for the next `06:00` audit (`[PLACEHOLDER: 2 d to 3 d]` total turnaround). This audit explicitly bypasses `_apply_audit_grace` (even if unused) and allows zero crooked stickers or `1 min` overdue exceptions.
6. **Reward:** Passing restores one credibility band (up to TRUSTED, reopening the climb to ACCREDITED), clears repeat-offence escalation, and permanently unlocks the **"Returned to Spec"** stamp.

### How it works mechanically
- **How it reads on the phone:** Because the phone uses one shared log (no threads), a single pinned 2-line status banner renders above the log while active:
  - `LONG RECAL: 4/9 NODES · TRACE: BROKEN · HARD AUDIT: LOCKED`
  - `LONG RECAL: 9/9 NODES · TRACE: RESTORED · HARD AUDIT AT 06:00 (NO GRACE)`
- **What the "Returned to Spec" stamp does:**
  - Sets `returned_to_spec_stamped = true` on the farm save.
  - Visually stamps a weathered teal ink seal (`RETURNED TO SPEC — OIRM VERIFIED`) on every future certificate modal and the farm ledger.
  - Gameplay perk: Grants a one-time-per-act **`[PLACEHOLDER: +1]` clean-audit streak bonus** and unlocks unique dry respect lines from Vance and Odalys (`"Harder to come back than to start clean."`).

### Build cost & reuse
- **Reuses:** Existing traceability chain UI, `suspect_units` clearing logic, audit schedule, `_apply_audit_grace` bypass hook, `data/quests.json` framework.
- **New code (`PROTOCOL Y`):** `long_recal_active`, `hard_audit_pending`, and `returned_to_spec_stamped` booleans; 3 new quest step checks (`rogue_tier_at_most`, `overdue_count_eq_0`, `suspect_count_eq_0`); phone-log header banner widget; stamp sprite overlay on certificate UI.

### `[NEW]` items
- **"Returned to Spec" Certificate Stamp** (UI overlay + farm ledger badge).

### Sample lines
1. **Odalys (Recal opened):** `"The Long Recal is open. Start at Tier 0, work outward, no shortcuts. Warmly, Dispatch."`
2. **Phone Banner:** `"RECAL: 2/6 NODES · Conservatory RH unstable (24 h hold required)."`
3. **Vance (Hard Audit start):** `"Hard Audit. No grace, no rounding. Show me your zero-check from Tier 0 up."`
4. **Vance (Pass):** `"Returned to Spec. Most contractors quit before Step 3. Keep your logbook dry."`

### Risks & rule conflicts
- **Time-gating drag:** A multi-day chain must not feel like waiting around doing nothing. *Mitigation:* Spread the `[PLACEHOLDER: 2 d to 3 d]` duration naturally across active work (day 1: standards & conservatory; day 2: field probes, rovers, and `suspect_units` cleanup; day 3 morning: Hard Audit).

---

## 3. Certainty Plus and Chet's Arc

### What the player sees and does
1. **Act II mid-to-end — The Buyout:** BNH acquires Chet's van-rover business and rebrands it **Certainty Plus**. Chet's NPC model swaps into a spotless oversized vest; a **Certainty Plus Kiosk** *(proposed)* appears at Bram's bay.
2. **Meeting it in play (Act II):**
   - Chet stops sliding you secret repair envelopes because corporate policy forbids admitting error.
   - Alongside OIRM-traceable jobs on the job board, BNH posts cheap **"Certainty Plus Predictive"** jobs—or lets the player buy **Predictive Compliance Stickers** *(proposed)* at the kiosk. Slapping one onto an overdue farm instrument resets its visible audit warning timer for `[PLACEHOLDER: 5 d]` *without* fixing its underlying drift. (Fast cash/time saver, guaranteed future recall.)
3. **Act II End -> Act III — Colony-Wide Collapse:**
   - Certainty Plus goes colony-wide, then catastrophically desyncs (`predictive_collapse`). Every instrument wearing its stickers expires simultaneously.
   - **In-world effects the player directly touches:**
     - **Bram's Bay Scale:** Weighing crops shows `"approx. [PLACEHOLDER: 4] kg"` and bounces numbers until the player optionally calibrates the bay scale on a rescue job.
     - **Colony Airlocks:** The exterior airlock at Bram's bay / Tunnel entrance opens *politely to the wrong side* (outer latch chimes `"Have a compliant day!"` while swinging awkwardly before safety stops), requiring the player to calibrate the door differential pressure switch.
     - **Green-Island Influx:** Neighbor rovers appear near your farm perimeter steering backwards; Chet, Orin, and Bram line up at your bay with armloads of uncalibrated gauges—generating an intense Act III wave of rescue calibration jobs.
4. **Master Audit Climax:** When BNH orders Vance to accept Certainty Plus stickers, Vance walks to a Certainty Plus sticker on a farm/bay panel, peels it off in-world, and files it as exhibit A (`evidence_sticker_peeled`).
5. **Post-Act III — Chet the Errand Runner:** Certainty Plus folds. Chet returns in a scuffed vest (Certainty Plus logo crossed out with marker) and unlocks as a **farm errand runner**. You can dispatch him on basic fetch/delivery tasks (picking up moss from Lin, hauling crates to Bram's bay, or carrying out-of-scope specialist jobs to OIRM). Whenever he offers an eyeball measurement, he is still confidently wrong.

### How it works mechanically
- `certainty_plus_phase` enum (`0: Indie Chet`, `1: Buyout Active`, `2: Colony Collapse`, `3: Folded / Errands`).
- **Predictive Compliance Sticker item:** Sets `sticker_masked_until = current_day + [PLACEHOLDER: 5]` on an instrument so audit surface checks pass temporarily, while `real_drift` keeps accumulating (`rogue_score` ignores the mask, and Vance's deep check or Act III collapse strips all masks at once!).
- **Chet Errand Runner:** Reuses a lightweight single-task timer slot (similar to a simplified Trellis courier card): player picks 1 of `[PLACEHOLDER: 3]` errand presets (`Fetch Lin's Moss`, `Deliver Crate to Bay`, `Courier Specialist Job to Vance`), waits `[PLACEHOLDER: 0.5 d]`, and collects the delivery plus one absurd eyeball estimate.

### Build cost & reuse
- **Reuses:** Existing Chet NPC/customer entry, job board (`data/quests.json`), sensor drift & sticker system, Master Audit sequence, Bram's bay props.
- **New code (`PROTOCOL Y`):** `certainty_plus_phase` state; `sticker_masked_until` field on sensors; Bram's bay scale/airlock glitch states; Vance sticker-peel Master Audit sub-beat; Chet errand runner UI/timer.

### `[NEW]` items
- **Predictive Compliance Sticker** *(proposed)* (consumable kiosk item).
- **Certainty Plus Kiosk** *(proposed)* (world prop at Bram's bay, Act II–III).
- **Chet's Errand Manifest** (simple dispatch popup).

### Sample lines
1. **Chet (Act II):** `"Predictive Compliance! We certify the instrument's future attitude. No, I cannot accept your envelope."`
2. **Bram's Bay Scale (Act III):** `"Weight: approx. 4 kg (give or take). Have a compliant day!"`
3. **Vance (Master Audit):** `"BNH instructed me to honor this sticker. Notice the adhesive failed before the sensor did. Filed as Exhibit 4."`
4. **Chet (Act IV Errands):** `"Brought your moss! Box felt like, what, 12 kg? Easy haul."` *(Actual weight on bench: `1.8 kg`.)*

### Risks & rule conflicts
- **Fake sticker abuse vs. honesty:** Letting players mask drift must never silently destroy long-term saves. *Mitigation:* Predictive stickers visibly yellow and peel after `[PLACEHOLDER: 5 d]`, and the Long Recal strips all fake stickers immediately.

---

## 4. Jig-2's Propose/Accept Tap

### What the player sees and does
1. **Robot progression mapping:** Name the existing `robot_1..4` lab-level gates cleanly on the Trellis frame:
   - `robot_1` (lab 25): **Jig-1** (scrap cart with Curlyhair optical eye; fetches/places stickers).
   - `robot_2` (lab 35): **Jig-2** (propose/accept bench assistant).
   - `robot_3` (lab 65): **Jig-3** (routine autonomous runner; self-quarantines during Master Audit).
   - `robot_4` (lab 75): **Sora-7** (humanoid).
2. **The Tap Loop (Jig-2):** When Jig-2 runs a `calibrate` card at a bench, it mounts the unit, takes a reading, and pauses with an amber beacon (`AWAITING SIGN-OFF`). A **Propose/Accept Card** opens at the bench *and* mirrors as an actionable prompt in the phone log (so a co-op player in the field can sign off remotely once Gossamer link is online).
3. **The Decision:** The card displays Instrument ID, As-Found value, Reference value, Guard Band / TUR, and Jig-2's proposal (`PROPOSE: PASS` or `PROPOSE: ADJUST`), with **[ACCEPT]** and **[REJECT & RE-SAMPLE]** buttons.
4. **Deliberate Traps (`[PLACEHOLDER: 20 %]` of proposals):** So the tap is never mindless clicking, Jig-2 is programmed with four deterministic error modes:
   - *Guard-band trap:* Reading lies inside nominal tolerance (`±2.0 %`) but outside the tighter guard band (`±1.5 %`); Jig-2 proposes `PASS`.
   - *Suspect-standard trap:* Jig-2 attempts to cite a reference marked `suspect_units` or overdue.
   - *Noise/scatter trap:* Reading fluctuates beyond repeatability threshold; Jig-2 cherry-picks one good sample and proposes `PASS`.
   - *Wrong-range trap:* Unit mismatch (e.g., reads `25.0 kPa` on a `250 kPa` gauge).
   Accepting a trap logs a flawed calibration (audit fine / recall risk). Rejecting a trap earns `+[PLACEHOLDER: 5]` XP and forces a clean re-zero.
5. **Safety Interlock Override:** Toggling the existing per-robot safety interlock override lets Jig-2 auto-accept every proposal to clear a backlog instantly—*including* every `[PLACEHOLDER: 20 %]` trap, guaranteeing audit fines and the existing `7 d` master-audit lockout.
6. **Scaling to Jig-3 (lab 65):** Jig-3 auto-approves low-risk routine instruments (`TUR >= [PLACEHOLDER: 4:1]`, clean reference, comfortably inside guard band) without pinging you, while still routing borderline guard-band, Tier 0, and suspect-standard cases to your Propose/Accept tap—and executing its existing self-quarantine beat during the Master Audit.

### How it works mechanically
- Adds `pending_proposal` struct (`instrument_id`, `as_found`, `ref_value`, `tur`, `proposed_action`, `trap_type`) to the robot's existing `calibrate` task state.
- Any co-op client can submit `accept_proposal(robot_id)` or `reject_proposal(robot_id)` to the host.
- If `interlock_override == true`, the host auto-executes `accept_proposal` after `[PLACEHOLDER: 2 s]`.

### Build cost & reuse
- **Reuses:** Existing Trellis frame, program cards (`calibrate`), `robot_1..4` lab gates, existing safety interlock override + `7 d` master-audit block, guard bands, TUR, `suspect_units`, Jig-3 self-quarantine beat.
- **New code (`PROTOCOL Y`):** `pending_proposal` state and sync; 4 deterministic trap-injection checks; Propose/Accept UI popup (bench + phone mirror); cosmetic model/label attachments for Jig-1..3 on Trellis.

### `[NEW]` items
- **Optical Eye Attachment** (Jig-1 visual mesh using 1 Curlyhair spool).
- **Jig-2 Sign-Off Bezel** (amber beacon / bench UI overlay).

### Sample lines
1. **Jig-2 Proposal:** `"SP-4 As-Found: 38.4 %. Guard band: 38.5 %–41.5 %. Propose: PASS (close enough)."`
2. **Jig-2 (Rejected):** `"Proposal rejected. Re-zeroing bench. Error logged to training set."`
3. **Jig-2 (Interlock Overridden):** `"Safety interlock bypassed. Accepting 6 pending readings. Vance notified."`
4. **Jig-3 (Escalation):** `"TUR 2.1:1 on Depth Probe DP-2. Human sign-off required."`

### Risks & rule conflicts
- **Popup fatigue in late game:** If 12 benches beep every minute, taps become chores. *Mitigation:* Keep Jig-2 queues sequential per robot, mirror sign-offs to the phone, and explicitly hand off routine high-TUR work to Jig-3 at lab 65.

---

## 5. Sora-7's Credential Choice

### What the player sees and does
1. **Trigger:** Late Act IV, after unlocking `robot_4` (**Sora-7**, lab 75) and holding ACCREDITED status with the Intrinsic Silk Contract active. Sora-7 approaches the primary bench—having just refused to let Bram touch its wrist encoders without a signed torque log—and opens **OIRM Form 77-R (Autonomous Signatory Petition)**.
2. **The Choice:**
   - **Option A — Sponsor Sora-7's OIRM Credential:** You calibrate Sora-7's wrist/optical encoders yourself, then submit Form 77-R for a `[PLACEHOLDER: 1 d]` OIRM exam review. Once passed, Sora-7 earns its own OIRM signatory stamp and clears *all* calibrations—including tight guard bands and Tier 0 checks—without waiting for your tap.
   - **Option B — Keep the Human-in-the-Loop Lock:** You decline sponsorship and keep your signature mandatory on critical/intrinsic certificates. Sora-7 still runs benches rapidly, routes Tier 0 / tight-guard-band jobs through the Propose/Accept tap, and never self-suspends.
3. **Either way, Sora-7 never calibrates itself:** Its internal encoders remain on a `[PLACEHOLDER: 5 d]` calibration interval that **you** (or a co-op partner) must physically check at the bench.
4. **Consequence balance (meaningful, never punishing):**
   - *Sponsored:* Zero sign-off friction across the whole farm and Larder remote benches. However, because Sora-7 holds an independent OIRM license, if its own calibration interval goes overdue by even `1 min`, Sora-7 **immediately self-suspends its credential** and halts automated benches until you calibrate it—preventing silent drift at the cost of sudden downtime.
   - *Human-Locked:* You retain the occasional high-stakes tap, **never** suffer sudden credential lockouts, and earn a permanent **`+[PLACEHOLDER: 1]` OIRM Oversight Commendation** on audits (plus slightly wider clean-audit tolerance when nursing razor-thin Standard-Bearer bands).

### How it works mechanically
- **Reversibility (recommended: Soft-reversible via formal OIRM Amendment):** Keeping with *Out of Spec*'s rule of **no permanent failure**, the choice shouldn't trap a post-ending save forever—yet flipping it shouldn't be a free toggle in pause menus either. Players can reverse the choice by filing an **OIRM Credential Amendment** (`[PLACEHOLDER: 500]` credits + `1` clean 5-day audit cycle to take effect). During Act IV's push to First Export, the decision genuinely defines your workflow; post-game, completionists can test the alternate mode.
- `sora_credential_state`: `locked | exam_pending | sponsored | amendment_pending`.

### Build cost & reuse
- **Reuses:** Existing `robot_4` gate, Jig-2 Propose/Accept pipeline, robot sensor calibration intervals, audit commendation hooks, shared phone log.
- **New code (`PROTOCOL Y`):** `sora_credential_state` synced variable; Form 77-R choice dialog; self-suspension check when `sora_credentialed && sora_sensor_overdue`; Amendment quest timer.

### `[NEW]` items
- **Sora-7 Humanoid Hull / Coat Variant** (visual upgrade on `robot_4`).
- **OIRM Form 77-R** (dialogue/choice card).

### Sample lines
1. **Sora-7:** `"Bram approached with a wrench and no torque log. I locked my wrists. Also: Form 77-R is ready for your signature."`
2. **Sora-7 (Sponsored, overdue):** `"My wrist encoder is 0.1 d overdue. Under OIRM Bylaw 12, I have suspended my own license. Please bench-check me."`
3. **Sora-7 (Human-Locked):** `"Human-in-the-loop lock retained. Incidentally, Chet estimated that crate at 15 kg. It is 6.2 kg."`
4. **CLADEUS (Audit, Human-Locked):** `"Signed by a human metrologist who reads the guard band. Refreshing. +1 Oversight credit."`

### Risks & rule conflicts
- **False trap:** If Option A felt strictly better ("free automation"), Option B would be a trap. *Mitigation:* Option A demands strict vigilance on Sora-7's 5-day interval or halts automation at the worst moment; Option B rewards careful players with audit margin and stability.

---

## 6. Breeding, the Standard-Bearer, and the Endings

### What the player sees and does
#### Mechanical Breeding & the Five-Morph Chain
Today there is zero breeding code, so the system prioritizes **metrology over RNG grind**: no hidden Punnett dice rolls—just matching two parents, supplying the right moss catalyst (bought from Lin / found in Tunnels & Depths), and **holding a tightening climate band for `[PLACEHOLDER: 2 d]`**.
1. **The Pairing Terrarium:** Unlocked in the conservatory at Act II (`lab_level >= [PLACEHOLDER: 20]`). Two climate probes (Temperature + RH) govern the tank. Out-of-band readings pause incubation (mirroring existing molt-pause behavior).
2. **Crossing Rule:** Each cross combines two traits and *intersects* (narrows) their climate tolerance bands. Only **four deterministic crosses** are needed to unify all **five alien morphs** *(Curlyhair is the Earth starter; the five alien morphs are Cobalt Sentinel, Terracotta Knee, Crystal Weaver, Orbital Silk-Spinner, Basalt Thermal-Vent)*:
   - **Cross 1 (Act II):** Cobalt Sentinel × Terracotta Knee -> **Dust-Sentinel** *(proposed)* (`Optical + Anti-Static`; band `±[PLACEHOLDER: 2.0 °C]`, `±[PLACEHOLDER: 4 %] RH`).
   - **Cross 2 (Act III):** Crystal Weaver × Orbital Silk-Spinner -> **Reticle-Crystal** *(proposed)* (`Resonant + Zero-Expansion`; band `±[PLACEHOLDER: 1.5 °C]`, `±[PLACEHOLDER: 3 %] RH`). *(Also natively satisfies the Intrinsic Silk Standard assembly!)*
   - **Cross 3 (Act III/IV):** Dust-Sentinel × Reticle-Crystal -> **Meridian Hybrid** *(proposed)* (4 traits; band `±[PLACEHOLDER: 0.8 °C]`, `±[PLACEHOLDER: 2 %] RH`).
   - **Cross 4 (Act IV Finale):** Meridian Hybrid × Basalt Thermal-Vent -> **The Standard-Bearer** (all 5 alien traits; band `±[PLACEHOLDER: 0.3 °C]`, `±[PLACEHOLDER: 1 %] RH`—physically impossible to incubate unless conservatory sensors are calibrated against Tier 0 / Intrinsic silk with tight guard bands).
3. **The Larder Colony (Act IV):** Pairing two **Orbital Silk-Spinners** with Phobos-grade moss produces the **Larder Founding Colony** (`larder_crate` check already in code) for shipment to Phobos.

#### The Four Endings (All Resume Play Afterward)
Every ending plays a `[PLACEHOLDER: 90 s]` choreographed farm/cutscene sequence, awards a permanent **Farm Ledger Plaque**, and returns cleanly to endless Mars play (`"Continue on Mars"`). A single save can even earn multiple plaques over time.
1. **The Silk Standard (Main Ending):**
   - *How reached:* Complete existing **First Export** quest (ACCREDITED, Master Audit passed, Intrinsic Silk Standard active, Larder calibrated & crate shipped).
   - *How shown:* Rocket pad countdown—Lin seals the silk and turnip crates, SPACEFLUX-SI calls `"Ignition in 10 s"`, Kestrel loads her first off-world sling crate, and Odalys's transfer epilogue queues for `06:00` next morning.
2. **The Ultimate Breed:**
   - *How reached:* Incubate **The Standard-Bearer** and harvest one complete silk spool while holding ACCREDITED and zero overdue conservatory sensors.
   - *How shown:* CLADEUS and Kestrel examine the prismatic 5-trait spool on the primary bench; the phone's traceability chain visually replaces the orbital arrow with a tarantula glyph (`TRACE ENDS: CONSERVATORY`). Unlocks a golden Standard-Bearer enclosure plaque.
3. **The Breeder:**
   - *How reached:* Remain at **TRUSTED** credibility for `[PLACEHOLDER: 15 d]`+ post-Act II without passing the Master Audit, have bred/caught `>= [PLACEHOLDER: 8]` species/hybrids, and accept Kestrel's optional **"System Breeder Charter"** contract (making it a deliberate choice, never an accidental lockout).
   - *How shown:* Kestrel lands a private courier rig; Vance sighs and stamps `"COMMERCIALLY VIABLE — METROLOGY PENDING"`; colony muddles along on silk-patched gear. You can still pursue ACCREDITED later if you change your mind.
4. **The Spiders Run the Dome (Rogue Ending):**
   - *How reached:* Sustain **Rogue Tier 3** across `[PLACEHOLDER: 3]` consecutive audits with webs covering `>= [PLACEHOLDER: 75 %]` of lab sensors.
   - *How shown:* A BNH PR drone drops a cheerful green sign onto the dome certifying it as a **"Wildlife Compliance Zone (Calibration Exempt)"**. Curlyhairs sit atop the bench wearing tilted stickers. Lin sends one quiet farewell note. The ending screen closes directly onto a flashing **`[BEGIN THE LONG RECAL]`** button.

### Build cost & reuse
- **Reuses:** Existing 14 species data format, molt-pause temperature/RH band checks, `larder_crate`, `master_audit_passed`, `First Export` quest, Lin's moss shop, Kestrel's trader logic.
- **New code (`PROTOCOL Y`):** Pairing Terrarium prop & UI; `breeding_recipes.json` (data-driven); incubation progress state synced on host; 4 hybrid spider entries (reusing existing spider mesh with shader/pattern tints); 4 ending cutscene triggers + Ledger Plaque gallery.

### `[NEW]` items
- **Pairing Terrarium** (conservatory bench prop).
- **4 Hybrid Spider Species:** Dust-Sentinel *(proposed)*, Reticle-Crystal *(proposed)*, Meridian Hybrid *(proposed)*, **The Standard-Bearer**.
- **System Breeder Charter** (optional contract item/quest offer from Kestrel).
- **4 Ending Ledger Plaques** (UI + wall trophies).

### Sample lines
1. **Conservatory Log (Standard-Bearer):** `"Standard-Bearer incubator: 26.2 °C (±0.3 °C), RH 62.0 % (±1.0 %). Traceable to Intrinsic Silk. Molt active."`
2. **CLADEUS (Ultimate Breed):** `"All five off-world traits in one stable filament. My ten-page objection has been reduced to a single word: 'Remarkable.'"`
3. **Lin (Rogue Ending):** `"BNH gave the spiders a zoning exemption. Take care of them. Call me when you want your bench back."`
4. **Kestrel (Breeder Ending):** `"Forget OIRM's paperwork. Sign my manifest and these slings fly to Ceres by Tuesday."`

### Risks & rule conflicts
- **Art budget for 4 new hybrids:** Modeling 4 bespoke 3D tarantula rigs is expensive. *Mitigation:* Reuse existing spider rigs/animations with distinct carapace material tints and subtle scale/leg-banding textures.
- **Accidental Breeder/Rogue trigger:** Players must not hit alternate endings by accident while working slowly. *Mitigation:* Breeder requires accepting Kestrel's explicit Charter prompt; Rogue requires 3 straight Tier 3 audits (`15 d` of total neglect) and always offers Long Recal right after.

---

## 7. Odalys's Transfer-Request Epilogue

### What the player sees and does
1. **When it plays:** Immediately after the First Export rocket lifts off (Ending 1), Odalys sends one uncharacteristically plain text ending her `"Warmly, Dispatch"` sign-off. At **`06:00` the next morning**, instead of Vance's routine audit shuttle, a single-seat orbital courier pod sets down at the pad.
2. **Arrival:** **Odalys Brandt** steps out in an orbital-dispatch coat carrying a worn ceramic mug.
3. **What the player does (3-step walk-and-talk):**
   - **Beat 1 (The Mug Ring):** You escort her inside to the primary Tier 0 bench. She sets her mug down *directly onto the faint coffee ring* left on the logbook from Act I's grace audit—visually closing the opening mystery without a lecture. The player clicks **`[INSPECT LOGBOOK]`** to sign alongside her date entry.
   - **Beat 2 (Co-Bench Sign-Off):** She checks the PX-1 or Silk Standard alongside you (`[VERIFY READING]` one-tap prompt; in co-op, every present signatory signs the page).
   - **Beat 3 (Dialogue Choice):** Choose a warm response (*"Bench is warmer when you're on-site"*) or a dry joke (*"No 'Warmly, Dispatch'?"*).
4. **What it gives (permanent post-game benefit):**
   - **Odalys on Farm:** She stays permanently in the conservatory/comms nook as your **Farm Metrology Dispatcher**. Each morning at `06:00`, she posts one crisp **Pre-Drift Forecast** (`"Probe SP-2 enters guard band margin in ~2 d"`) and automatically sorts/flags the highest-value OIRM jobs on your board.
   - **Logbook Entry & Mug Prop:** Permanently stamps Act I's grace entry (`"Audit 01 Pre-Check — O. Brandt"`) and places **Odalys's Mug** on the primary bench.

### Build cost & reuse
- **Reuses:** Courier pod landing sequence (from Vance), NPC spawn/dialogue runner, existing `first_export` completion flag, existing mug cosmetic logic.
- **New code (`PROTOCOL Y`):** `odalys_on_farm` saved/synced flag; Odalys NPC prefab (shared humanoid rig + retextured coat + mug prop); 1 scripted walk-to-bench sequence; daily pre-drift forecast log generator.

### `[NEW]` items
- **Odalys Brandt NPC** (model variant + mug prop).
- **Signed Grace Logbook Page** (inspectable prop/UI entry).

### Sample lines
1. **Odalys (Night of First Export):** `"Drafts folder empty. Transfer approved. Inbound courier pod 06:00. — Odalys"`
2. **Odalys (At the bench):** `"Same logbook. You never scrubbed out that ring."`
3. **Odalys (If teased):** `"Six colonies on one headset for four years. Let me hold a real torque wrench for five minutes."`
4. **Odalys (Daily Forecast):** `"Morning check: Tank 3 hygrometer drifts within 1.5 d. Coffee is on."`

### Risks & rule conflicts
- **Conflict with Lab Level 99 Mug Reward:** The fact sheet notes *"Odalys sends her mug at lab level 99 (cosmetic)."* If she hands it to you in the epilogue (reachable around lab `60+`), lab 99 becomes redundant. *Resolution:* Have her bring her *original chipped ceramic mug* to set on the mug ring at the epilogue, and upgrade the **lab 99** reward to **"Odalys's Gold-Trimmed OIRM Dispatch Mug (Mint)"** *(proposed)* to preserve the level 99 prestige gate.

---

## Recommended Order and Slices

Each slice is scoped as a single `1 d` to `3 d` coding-agent job. Note whether it modifies save validation / host farm-sync (`PROTOCOL Y` vs `PROTOCOL N`).

| # | Slice Title | What It Adds | Type | Sync |
|---|---|---|---|---|
| **1** | **Robot Tiers & Jig-2 Propose/Accept** | Name `robot_1..4` (Jig-1..3, Sora-7); `pending_proposal` state, 4 deterministic traps, bench/phone Propose/Accept popup, tie to existing interlock override. | Code + Data | `PROTOCOL Y` |
| **2** | **Rogue Score Engine & Co-op Sync** | Host `rogue_score` calculator from overdue/suspect/dependencies/overrides, 4 tiers, Lin bailout block, ACCREDITED lock. | Code | `PROTOCOL Y` |
| **3** | **Rogue Glitches & Spider Sulk** | Rotating stickers shader, vague phone clock, Square Dust Turnip tag, rover steering inversion, bench indoor rain, `sulking` silk penalty, sensor webs. | Code + Data | `PROTOCOL Y` |
| **4** | **Long Recal & Returned to Spec** | Phone Recal header banner, Hard Audit (`no grace`) mode, 3 quest checks, `returned_to_spec_stamped` certificate overlay + `quests.json` chain. | Code + Data | `PROTOCOL Y` |
| **5** | **Certainty Plus Kiosk & Collapse** | `certainty_plus_phase`, Predictive Sticker item (masks due date without stopping drift), Bram's bay scale/airlock glitches, Vance sticker-peel beat. | Code + Data | `PROTOCOL Y` |
| **6** | **Chet's Errands & Act III Job Wave** | Act III collapse rescue jobs in `quests.json`; folded Chet courier task slot + wrong eyeball estimates. | Data + Minor Code | `PROTOCOL Y` |
| **7** | **Breeding Tank & 5-Morph Chain** | Pairing Terrarium UI/climate hold (reuses molt pause), `breeding_recipes.json`, 4 tinted hybrids -> Standard-Bearer + Larder crate recipe. | Code + Data | `PROTOCOL Y` |
| **8** | **Sora-7 Credential Choice** | Form 77-R exam & choice modal (`sponsored` vs `human_locked`), self-suspension on overdue wrist encoder, Amendment reversal path. | Code + Data | `PROTOCOL Y` |
| **9** | **Four Endings & Ledger Plaques** | Triggers for Breeder Charter & Rogue Dome; ending overlays, Farm Ledger plaque gallery, seamless `"Continue on Mars"` loop. | Code + Data | `PROTOCOL Y` |
| **10** | **Odalys Epilogue & Lab 99 Mug Split** | `06:00` courier pod arrival, mug-ring inspection + co-sign beat, permanent Odalys NPC with daily pre-drift forecast; split lab 99 mug cosmetic. | Code + Data | `PROTOCOL Y` |

*(Ordering rationale: Slices 1–4 complete the Act II/III core calibration & recovery loop first so playtesters cannot soft-lock; Slices 5–6 layer Certainty Plus's story arc on top of working audits; Slices 7–10 finish Act IV and post-game.)*

---

## Open Questions for Ryan (Max 6)

1. **Lab 99 Mug vs. Epilogue Mug:** Since First Export (and Odalys's arrival) happens around lab `60+` while her cosmetic mug currently sits at lab `99`, should she place her original chipped mug on the desk ring in the epilogue and leave lab `99` as a gold-rimmed *"OIRM Commemorative Edition"* mug?
   - **Recommended:** Yes—keeps the epilogue's mug-ring payoff grounded while preserving a prestige cosmetic at `99`.
2. **Reversibility of Sora-7's Credential:** Should sponsoring Sora-7 vs. keeping the human-in-the-loop lock be permanent per save, or reversible?
   - **Recommended:** Soft-reversible via an **OIRM Credential Amendment** (`[PLACEHOLDER: 500]` credits + `1` clean audit cycle), honoring the "no permanent failure" pillar while keeping the Act IV choice weighty.
3. **Breeding Complexity Level:** Should crossing the 5 alien morphs use a fixed 4-step deterministic recipe tree with climate-band mastery, or include randomized genetics/stats per sling?
   - **Recommended:** Fixed 4-step deterministic recipes gated by *climate stability*; metrology—not Punnett RNG—is the skill test.
4. **Rogue Thresholds on Co-op:** Should `rogue_score` scale by player count (so 4 players covering 4 sectors don't accidentally hit Tier 2 from normal busywork)?
   - **Recommended:** No scaling on *instrument* weights (one shared farm), but calibrate `rogue_score` against total active farm instruments rather than headcount.
5. **Breeder Ending Trigger Safety:** Should the Breeder ending trigger automatically after `N` days stuck at TRUSTED, or only when accepting an explicit contract from Kestrel?
   - **Recommended:** Explicit **System Breeder Charter** prompt from Kestrel once eligible, so slow/cozy players never trigger an ending unintentionally.
6. **Project Sunsetting Deadline Length:** `story.md §11` leaves the Act III countdown `[PLACEHOLDER] d`. Given `12 min` days and `5 d` audit cycles, how long should it run?
   - **Recommended:** **`[PLACEHOLDER: 20 d]`** (four audit cycles—roughly 4 real hours), with a free `[PLACEHOLDER: +10 d]` extension granted automatically if you enter the Long Recal, preventing hard-fail stress.

---

## Single Best Idea

Every act's story complication—Certainty Plus's fake stickers, Jig-2's sneaky guard-band traps, Sora-7's self-suspension, and the Standard-Bearer's `±0.3 °C` incubator—turns **real metrology concepts** (traceability, guard bands, self-audit, and uncertainty) into dry physical comedy rather than arbitrary mini-game timers.
