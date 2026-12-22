*Concept from Claude Fable 5.2, 2026-12-05, asked through the local AI router (hard_architect route, where Fable is first) with the brief in [README.md](README.md#sources). Kept as the model wrote it; not checked line by line. See the README for the fact check and the recommended path.*

# Out of Spec, Acts II to IV: design concepts

**Through-line:** every new system is an old one pointed somewhere new. Rogue is the thirsty probe at farm scale, the Certainty Plus collapse is a recall, the colony clean-up is the Long Recal done for someone else, and a pedigree is a traceability chain.

All invented names are marked (proposed). All numbers are [PLACEHOLDER].

---

## 1. The rogue lab state and its glitches

### What the player sees and does

1. One evening the phone gains a line under the credibility band: "Unverified dependence: 12 %". Nothing else happens yet.
2. At 23:00 with four instruments due, each overdue instrument offers two honest options: **Tag out** (hang a red DO NOT USE tag and lose the function until it is calibrated) or **Use anyway**.
3. Use anyway and the number climbs. The first glitch arrives on the thing that instrument feeds, and its as-found log names the cause.
4. The spiders react before the phone does (see below).
5. Calibrate the instrument and its glitch stops that morning. There is no cooldown.

### How it works

**Drift Exposure** (proposed) is a derived number that the host recomputes each morning and after every calibration. It is not a stored meter.

`exposure = Σ over instruments in use: severity × dependents`

- **Severity** is the larger of the overdue fraction (days overdue ÷ interval) and the out-of-tolerance fraction (as-drifted error ÷ tolerance), capped at 3 [PLACEHOLDER].
- **Dependents** is a count of what consumes the reading: irrigation zones, the rover, tanks on that climate loop, robots, plus every calibration it performed as a reference. The last term walks the same graph the recall uses for `suspect_units`.
- A tagged-out instrument contributes zero. This is real practice, and it is the key fairness rule: being overdue is not rogue, *using* overdue is.

The phone shows exposure as a percentage of total dependents. There are four tiers (names proposed), with hysteresis so a tier needs two mornings to drop.

| Tier | Exposure [PLACEHOLDER] | What happens |
|---|---|---|
| IN SPEC | under 10 % | Nothing |
| WOBBLY | 10 % to 30 % | Cosmetic glitches only |
| WONKY | 30 % to 60 % | Functional glitches; spiders sulk; Lin stops fronting money and says why, once |
| ROGUE | over 60 % | All glitches; spiders build; ACCREDITED-track content locks |

**Glitches belong to instruments, not to the tier.** Each instrument class has one glitch that appears on its own dependents once severity passes a threshold. The tier only gates how many glitch types may be active. So every glitch is a diagnostic clue: the joke points at the fix.

| Instrument class | Glitch | Build order |
|---|---|---|
| Phone timebase (any 3 overdue) | Clock text hedges: "It is probably morning." | 1 (string formatting) |
| Any stickered instrument | Its sticker slowly rotates; AUD-1T chimes in distress | 1 (transform tween) |
| Rover steering encoder | Pull to one side (exists) becomes full inversion past severity 2 | 1 (extends existing drift) |
| Soil probe | Dust Turnips on that zone grow square; they sell as novelties at 60 % [PLACEHOLDER] | 2 |
| Bench hygrometer or MD-2P | It rains in a column over the bench only | 2 (particles; bench games get a wet-hands wobble) |
| Robot's own calibration | Jig stickers rocks and Bram's toaster IN SPEC | 3 (needs piece 4's naming) |

Start with clock, stickers and rover inversion. They are the cheapest, the most visible, and one already exists.

### The spiders notice first

The conservatory climate loop trusts its own hygrometer and thermometer. When those drift, the *displayed* tank climate stays in band while the *true* climate leaves it. This is the thirsty probe again, and it is why spiders react before the phone does. A sulking spider is an as-found reading.

1. **Sulk:** the spider stops spinning (molts already pause out of band). The phone still says "in band".
2. **Fade:** silk spools slotted in equipment lose effect by 10 % per day [PLACEHOLDER] while their source spider sulks. Rover lag creeps back and the Gossamer link stutters. A fresh spool restores it.
3. **Squat (WONKY):** webs appear over the sensors with the highest severity. A webbed sensor reads nothing until brushed. Brushing yields "wild silk" (proposed), which is uncertified and novelty-priced.
4. **Hoard (ROGUE):** a Curlyhair takes stickers off instruments into its hide. You can retrieve them, and they are void.

### Co-op

Exposure is one farm number. The phone names the instrument, never the player who skipped it. Any player can tag out or calibrate. Glitches are deterministic from synced sensor state plus the day seed, so the glitch layer needs no new sync.

### Cost

- **Code:** exposure calculator (reuses the recall graph), tag-out flag, glitch table, spider stages.
- **[NEW]:** red tag prop, square turnip mesh, rain column particles, web decal, wild silk item, sticker hoard prop.
- **PROTOCOL Y:** tag-out flag, stored tier (for hysteresis), spool fade value, webbed-sensor flag.

### Sample lines

- **Dispatch:** "It is probably 06:00. Unverified dependence: 34 %. Soil probe SP-3 feeds 4 zones and is 6 d overdue. Warmly, Dispatch."
- **Lin:** "This turnip has corners. I am not fronting money to a lab that grows corners. That is the whole reason."
- **AUD-1T:** "Sticker rotation detected: 14°. Chime. Sticker rotation now 15°. Chime."
- **Conservatory:** "Curlyhair enclosure: in band. She disagrees. She has your stickers."
- **Tag text:** "DO NOT USE. Overdue 2 d. This tag is the most accurate thing on the farm."

### Risks

- An inverted rover can stop being funny quickly. Cap inversion to the rover with the worst encoder and show a dashboard card reading "L = R".
- Hidden true climate could feel unfair. The spider's sulk animation must be readable from the doorway.
- Exposure favours small farms. That is fine thematically, but tune the thresholds on a large-lab save.

---

## 2. The Long Recal and the "Returned to Spec" stamp

### What the player sees and does

1. At WONKY or worse, a quest card is permanently offered: **The Long Recal**. Accepting it tags out everything overdue at once. Glitches stop escalating that minute, so the relief comes first.
2. **Verify the top.** The Tier 0 standards go up in Vance's pod (1 d round trip [PLACEHOLDER]), or are intercompared against Kestrel's references on a flare night.
3. **Work down the chain.** An instrument cannot be calibrated until its reference is clean. The phone's chain view greys out children until the parent is done. This is the only new rule, and it is the lesson.
4. **Clear the suspects.** Every as-found out of tolerance auto-lists what it touched (existing recall). Redoing those clears them (existing).
5. **Request the audit.** Vance arrives the next 06:00. There is no grace and no guard-band leniency. He checks every chain end to end.
6. If he finds something, you get a punch list and the normal fine for those items only, and you can request again the next morning. If he finds nothing, you get the stamp.

### How long

A minimum of 3 d, typically 4 to 6 d [PLACEHOLDER], scaling with instrument count. Co-op crews parallelise across benches, and solo players get Jig fetching. It is a weekend of chores with a clear bar filling up. It is not a punishment.

### How it reads on the phone

There are no threads, so it is one pinned quest card that updates in place:

`LONG RECAL · Tier 0: verified · Chain: 11 of 19 · Suspect: 7 · Audit: not requested`

### Mechanics and cost

- The quest steps are mostly existing checks: `count` over calibration logs since the quest start, `colony_in_tolerance`-style in-tolerance checks, `state_is`, `flag`.
- **New code:** the top-down ordering rule, tag-all on accept, an audit on request with a `strict` flag (reuses the audit routine and skips `_apply_audit_grace`), and the stamp.
- **Build it as a generic "recovery chain" over any instrument set.** Piece 3 reuses it for the colony.
- **PROTOCOL Y:** recal progress, the strict-audit request, stamp count.

### What the stamp does

- It prints on every certificate issued afterwards: "RETURNED TO SPEC, day 212", with a tally if earned more than once. AUD-1T reads the tally aloud.
- It unlocks **recovery jobs** (proposed) on the job board: other outfits pay 1.5× [PLACEHOLDER] for a lab with a corrective-action record. A documented recovery is worth more than an untested clean record, which is true in real accreditation.
- It is not a mark of shame and not rogue-only. A clean lab earns the same stamp in Act III by running the Long Recal on the colony's instruments (piece 3). Its stamp reads "RETURNED TO SPEC (on behalf of: Canteen)". No player has to go rogue to see this content.

### Sample lines

- **Dispatch:** "Long Recal accepted. 19 instruments tagged out. Nothing is getting worse. This is new. Warmly, Dispatch."
- **Vance:** "No grace applies. I checked. There is a form for checking."
- **Phone:** "SP-3 cannot be calibrated: its reference MD-2P is unverified. Start higher."
- **Vance (pass):** "Nineteen chains, nineteen ends. I am stamping this myself. AUD-1T, do not help."

### Risks

- Players may farm the stamp on purpose. Recovery jobs pay less than a clean streak does over the same days [PLACEHOLDER tuning].
- Tag-all on a large farm stalls irrigation. Auto-switch the zones to manual with a clear banner.

---

## 3. Certainty Plus and Chet's arc

### Beats, in play

**Act II end: the stickers arrive.**

1. Colony instruments in the hub gain glossy Certainty Plus stickers: holographic, three fonts, with the due date printed as "N/A".
2. Job board entries start arriving cancelled: "Withdrawn: presumed in tolerance". Offset this with a few better-paid contract jobs so the wallet does not suffer. The joke is the board, not poverty.
3. **Chet offers the farm a subscription** (proposed): 40 credits per day [PLACEHOLDER]. Overdue instruments are auto-stickered each morning, and the phone shows them green.

**The subscription is the temptation, made mechanical.** It changes the sticker and the phone colour. It does not change drift, and exposure keeps accumulating out of sight. In Act II, AUD-1T accepts the stickers at routine audits, because stickers are all BNH lets Vance check. It really does work, for a while.

**Act II, optional: the evidence folder.** Calibrate any Certainty Plus-stickered instrument (a paid job, or your own) and the as-found log gains a line: "Sticker: IN SPEC. As-found: out of tolerance by 3.1 %". A quest, **Presumed Innocent** (proposed), counts these to 8 [PLACEHOLDER]. Vance never asks for it. He starts arriving early.

**Act III: it goes wonky.** One morning Certainty Plus is treated as *a standard found bad*. This is the existing recall with a new source: every instrument it stickered becomes suspect at once.

- In the colony, hub props run the glitch table from piece 1. The airlock opens to the wrong side with a spoken "After you". The canteen scale displays "approx." Other people's rovers turn left.
- If the farm never subscribed, exposure is low and the farm is the green island. **Walk-ins** begin: job customers physically queue at the lab door carrying instruments (the canteen scale on a trolley, an airlock sensor in a bucket).
- **Colony recovery:** a Long Recal run on the colony instrument set, tracked by the existing `colony_in_tolerance` check. It earns the stamp.
- If the farm did subscribe, its own instruments go suspect too. There is no lockout: the Long Recal is right there, and the walk-ins start the morning after the farm passes.

**Master audit.** Vance holds up a sticker and peels it. If the evidence folder is complete, he peels it from an instrument the player logged and reads the as-found aloud. If not, he peels a generic one. The beat is the same and the credit is smaller.

**After the fold: Chet's errands.** Chet becomes a courier on the job board, carrying out-of-scope instruments to OIRM and back (story §6). Every delivery includes his eyeball estimate, logged beside the true value in a **Chet's Guess** (proposed) record.

His arc pays off on the 10th errand [PLACEHOLDER], when the estimate arrives with an honest uncertainty: "About 4 kg, give or take 4 kg". He is still wrong by eye, but he has learned to say how wrong. That is a valid measurement statement, and Sora-7 concedes it.

### Cost

- **Data-only:** sticker texts, withdrawn job entries, Chet errand jobs, quest lines, walk-in job definitions. Customers already exist as job givers.
- **Code:** sticker variant on instruments, subscription toggle and daily charge, the UI mask (green on the phone while truly overdue), collapse trigger feeding the existing recall, hub glitch props, door queue for walk-ins, and a log filter field `sticker_source` so the `count` check can see Certainty Plus as-founds.
- **[NEW]:** sticker art, Chet's bigger vest, airlock voice line, "approx." scale display, trolley and bucket props.
- **PROTOCOL Y:** subscription flag, per-instrument sticker source, collapse flag.

### Sample lines

- **Chet:** "Great news, I'm a Regional Certainty Lead. Your gauges are fine. All gauges are fine. That's the product."
- **Certainty Plus sticker:** "PRESUMED IN TOLERANCE. Next due: N/A. Every Sticker Counts."
- **Canteen scale:** "Mass: approx. Please enjoy your approx. 300 g of stew."
- **Vance:** "BNH instructs me to accept this sticker. I accept it. As evidence."
- **Chet (errand):** "Delivered. I'd say 4 kg, give or take 4 kg. Sora says that's my first true statement."

### Risks

- Hiding the overdue state on the phone breaks the game's own honesty unless there is a tell. Keep the real due date one tap deeper in the chain view, and let the spiders sulk regardless.
- A subscriber who never notices could hit the Act III collapse cold. Lin delivers one warning line when exposure passes WOBBLY under subscription.

---

## 4. Jig-2's propose/accept tap

### What the player sees and does

1. **Teaching:** run a calibration by hand with Jig-2 parked at the bench. After 3 [PLACEHOLDER] per instrument class, that class is "taught".
2. A robot on a calibrate program card now does the bench steps itself and raises a **proposal card**, at the bench or on the phone:

   `SP-3 · as-found 41.2 % · ref MD-2P 40.0 % · tol ±2.0 % · U ±0.5 % · TUR 4:1 · PROPOSE: PASS, no adjust`

   Below it sit a small trace of the reading settling, and the chain line.
3. Tap **Accept** (your signature goes on the certificate) or **Reject** (Jig re-measures, which costs a few minutes).
4. Proposals queue up to 6 [PLACEHOLDER]. With a full queue Jig idles and announces it in monotone.

### When the robot is wrong on purpose

It is never wrong by dice. Each error has an honest cause and a visible tell on the card, so the tap is a skill, not a toll.

| Cause | Tell on the card | Correct tap |
|---|---|---|
| Reading inside tolerance but inside the guard band | Value within U of the limit; verdict says PASS | Reject (adjust) |
| Reading taken before it settled | Trace still sloping | Reject |
| Reference overdue or suspect, or poor TUR | Chain line amber; TUR under 4:1 | Reject |
| Jig's own eye or encoders drifting | Several proposals in a row biased the same way | Reject, then calibrate Jig |
| Under ROGUE: wrong object | Asset ID reads "TOASTER" | Reject, laughing |

The error rate comes from state: Jig's own calibration age, the freshness of its silk eye spool, and whether its reference is clean. A well-kept Jig is right about 95 % of the time [PLACEHOLDER]. A neglected one makes the tap matter constantly.

- **Accepting a wrong proposal** issues a real certificate with a wrong result. It surfaces later as a glitch or an audit finding and enters the existing recall. No extra punishment is needed.
- **Rejecting a right proposal** costs only time.

### The interlock

Jig refuses to propose when its own calibration is overdue or its reference is suspect. This is the existing safety interlock. With a full queue and a blocked robot, the override is right there: "Accept all, skip review". It costs credits at the next audit and blocks the master audit for 7 d, exactly as built.

### Scaling to Jig-3

Jig-3 stops asking for every tap and uses **acceptance sampling**: you review 1 in 5 [PLACEHOLDER], plus every proposal Jig itself marks as an exception. The plan switches like a real one:

- A rejected sample tightens it to 1 in 2 for the next 10.
- A clean run of 20 loosens it to 1 in 10.

The plan is shown on the phone as "Review plan: normal / tightened / reduced". This is why the Jig-3 self-quarantine at the master audit reads as earned: it is the exception flag working at full scale.

### Cost

- **Data-only:** the names Jig-1, Jig-2, Jig-3 and Sora-7, and the monotone lines.
- **Code:** proposal queue, card UI, cause-based error generator, teaching counters, sampling plan.
- **[NEW]:** proposal card UI, settle-trace widget.
- **PROTOCOL Y:** queue, taught classes, plan state, signer ID per certificate. In co-op any player may tap, and the certificate records who.

**Rule conflict to flag:** the Jig-3 beat fires in the master audit at lab 52, but `robot_3` gates at lab 65. I recommend that Jig-N be a **trust grade** of the Trellis frame (fetch, propose, sampled), unlocked by band and teaching. `robot_1..4` would stay as the robot count. See the open questions.

### Sample lines

- **Jig-2:** "Proposal 4 of 6. Soil probe SP-3. Pass. Awaiting human. I will wait. I am waiting."
- **Jig-2:** "Rejection logged. Re-measuring. No feelings were recorded, as none are installed."
- **Jig-2 (interlock):** "I am 1 d overdue. I decline to propose. This is the safest I have ever been."
- **Phone (Jig-3):** "Review plan: tightened, 1 in 2. Cause: your rejection of proposal 31. It was a good rejection."

### Risks

- Tap fatigue. The queue, phone access and the Jig-3 sampling plan are the relief valves. Jig-2 must be a phase, not a lifestyle.
- The tells must be legible on a phone-sized card in co-op chaos. Test with the amber chain line alone first.

---

## 5. Sora-7's credential choice

### Beats

1. Late in Act IV, Sora-7 hands you a printed request: OIRM Form C-1 (proposed), completed, with "Sponsor signature" blank. It notes it has had the form ready for 11 d and did not wish to interrupt a calibration.
2. The choice is **Sponsor** or **Keep the lock**. The request does not expire. It sits pinned on the lab corkboard.
3. If you sponsor, the exam is a **proficiency test**, not a quiz. OIRM sends a blind artefact, and you and Sora-7 each measure it and state an uncertainty. The pass condition is the real one: an En score of 1 or less, where En is the difference between the two results divided by the combined uncertainty. Sora can fail because *you* were overconfident. Retakes are free after 2 d [PLACEHOLDER].
4. On a pass, Sora-7 signs its own certificates.

### What each side gives

| | Sponsored | Locked |
|---|---|---|
| Your taps | None on Sora's work | Sampled review continues (Jig-3 plan) |
| Blast radius | A Sora error has no sample to catch it, so recalls are bigger | Samples catch errors early |
| New behaviour | **The tap reverses.** Sora-7 peer-reviews 1 in 10 [PLACEHOLDER] of *your* calibrations and can raise "a mild concern" with the same tells | You gain "Supervising signatory" (proposed): each reviewed sample pays a small fee |
| The Larder | Sora signs on site and the remote latency queue shortens | Larder proposals queue to your phone |
| Who calibrates Sora | You, or Jig-3 on your instruction (Sora finds this humbling) | You |

Throughput is tuned roughly equal [PLACEHOLDER]. The difference is texture: a colleague who can check you, or a tool you supervise. Neither locks story content.

### Reversible? One-way for the player, never permanent in state

- **Lock to sponsor:** allowed at any time. The form stays on the corkboard, deliberately echoing Odalys's two-year draft.
- **Sponsor to lock:** the player cannot revoke it. A credential belongs to OIRM and the holder, not the sponsor. A toggle would make it a settings menu, and a revoke button would let the player do something unkind for convenience, which is off-tone.
- **The honest ways back:** OIRM suspends the credential automatically if Sora-7 fails a periodic proficiency round or is used overdue. Sora-7 will also hand it back itself if the farm reaches WONKY: "I should not be signing in this building". The Long Recal plus a retake restores it.

So the choice carries weight because you cannot take it back on a whim, and there is no permanent failure because honest mechanisms can still undo it.

**Co-op:** the sponsor signature needs every signatory's tap, as with closing the day.

### Cost

- **Code:** choice state, exam (two measurements and the En calculation, reusing the bench games), reverse review, suspension rules.
- **[NEW]:** form prop, corkboard pin, blind artefact item, En readout.
- **PROTOCOL Y:** credential state, exam state.

### Sample lines

- **Sora-7:** "I would like to be examined. I would not like to be trusted. Those are different forms."
- **Sora-7 (kept locked):** "Understood. The form will remain on the board. It is in tolerance with my expectations."
- **OIRM:** "Proficiency result: En = 0.4. Satisfactory. Credential issued to SORA-7. Calibration of SORA-7 remains somebody else's problem."
- **Sora-7 (reverse tap):** "A mild concern. Your reading was taken 3 s early. I learned to notice that from you."

### Risks

- Reverse review could feel like nagging. Cap it, and make every concern correct. Sora never bluffs.
- En may be too abstract. Show it as two bars with error whiskers that either overlap or do not.

---

## 6. Breeding, the Standard-Bearer and the endings

### Breeding: honest about cost

This is the largest new system in the brief. The design below is deliberately small.

**What the player does**

1. Place two adults in a **pairing tank** (proposed).
2. Hold its climate inside the **overlap** of both parents' bands for 2 d [PLACEHOLDER].
3. An egg sac appears. Hold the band another 3 d [PLACEHOLDER].
4. Slings hatch and molt to adulthood through the existing molt system.

**The metrology hook:** the usable window is the band overlap *minus the uncertainty of the tank's climate sensors on each side*. That is guard banding applied to biology. With a sloppy hygrometer the phone reports "No conformant window" and pairing cannot start. With a tight chain, a sliver opens. Better metrology literally makes room to breed.

**Inheritance: one species, bred true (as built, slices 458 and 459)**

Species do not cross. Tarantula species do not interbreed in any useful way, so the pairing tank takes two of one species, and the Standard-Bearer is a **line of one species**, kept and measured over generations.

- **The trait:** each spider has a true thread diameter, a few micrometers, that the game never shows. A sling's is the midpoint of its parents', pulled a little toward the species' middle, plus chance. Bought spiders vary the most.
- **Pedigree:** every spider raised at the tank gets a card: mother, father, generation (bought stock is generation 0). The line page prints the family as a chain, `daughter <- mother × father`, exactly as an instrument's chain reads.
- **Measuring:** one thread is held in red laser light on the player's own PX-1 rotary table, and the table reads the angle to the first dark band: width = wavelength / sin(angle). The table has to be at the farm and in calibration, and its error shifts every reading the same way. The card shows the mean, (value ± U) µm at k = 2 and the number of readings. More readings shrink the scatter; they never touch the table's and the laser's own error.
- **Choosing:** the player picks which two adults go in next and sees both readings and whether they are brother and sister, or half brother and half sister. That is warned about and allowed.
- **Males:** a grown male pairs for about 14 game days [PLACEHOLDER] and then retires, as a real one's short adult life would have it. His card, his reading and his place in the family stay; he can still be measured and is never harmed or sent away for it. Kestrel's male on loan is always there, so a line can't get stuck.

**The route to the Standard-Bearer**

- Raise a clutch, measure the adults, pair like with like. Three generations [PLACEHOLDER].
- The first adult of generation 3 or later whose whole recorded line was measured, and whose reading **with all of its doubt** fits inside (4.00 ± 0.30) µm [PLACEHOLDER], can be named. That is the guard-banded decision again, applied to a pedigree.
- A keeper who measures well narrows the line each generation. One who pairs by eye hardly moves it. Good metrology is what makes the line.

That is roughly 36 d [PLACEHOLDER] of game time from the first pairing to a grown third generation.

**Nothing is lost by a wrong pick.** No spider is culled or harmed. One that is off the standard is still a fine spider and still spins; extra ones go to other keepers with their cards.

**Failure:** if the tank leaves the window, the sac is lost and the parents rest 2 d [PLACEHOLDER]. Nothing else is lost. Kestrel always sells replacement stock.

**Payoff in play**

- The Standard-Bearer sits in its own case by the pairing tank with a name plate and a pale band on two legs.
- Spools of its species read "from a proven line".
- Kestrel signs a certificate for the dome's certificate wall.

**Cost**

- **Code:** a card per raised spider (parents, generation, readings), the host-only true values, three commands (measure, plan a pair, name), the cards screen, one quest stage.
- **Art:** none new. The case, plate and leg bands are made in code.
- **PROTOCOL Y:** the cards are synced; the true values never leave the host.

### The endings: four frames on the lab wall

The endings are **Certificates of Record** (proposed), not exclusive branches. The large lab has four empty frames from the day it opens, which is the hint. Each ending is a 60 s to 90 s in-engine vignette, a framed certificate and one phone entry. Then the morning continues as normal. One save can fill all four.

| Ending | Trigger | Vignette | After |
|---|---|---|---|
| **The Silk Standard** | First Export quest done (exists) | Launch, Lin sealing crates, Kestrel with the sling crate; queues piece 7 | Export jobs repeat |
| **The Ultimate Breed** | A Standard-Bearer named: generation 3 or later of one species, every card behind it measured, inside the window with its doubt counted | CLADEUS reads the pedigree chain to its end and has no objection | Its species' spools read "from a proven line" |
| **The Breeder** | At TRUSTED, before the master audit is passed: all five morphs bred and 40 slings [PLACEHOLDER] sold; Kestrel offers a dealer agreement to sign | Kestrel's pod leaves full; the colony gets by | Sling contracts on the job board; Act III stays available |
| **The Spiders Run the Dome** | ROGUE with spider stage 4 for 5 d [PLACEHOLDER] | Webs over every sensor; BNH's certificate; Lin's note | See below |

**The Breeder** is the landing for players who stop at Act II by taste. It requires a signature, so nobody gets it by accident.

**The rogue ending is a soft floor.** Once BNH certifies the "wildlife compliance zone", routine audits are out of Vance's scope and **fines stop**. The dome becomes cozy in its own strange way: wild silk and square turnips sell as novelties, and spiders wander. ACCREDITED-track content stays locked. The Long Recal card sits pinned on the phone, and accepting it ends the zone. The misery ends at the bottom, not the money.

**Endings cost**

- **Code:** frame and vignette trigger system (small), wildlife zone state, dealer agreement.
- **Data:** vignette scripts, texts.
- **PROTOCOL Y:** certificates earned, zone flag.

### Sample lines

- **Conservatory:** "Pairing tank: conformant window 0.6 °C wide. It was 0.0 °C wide yesterday. Your hygrometer thanks you."
- **Kestrel:** "Slings under my own name again. Your pedigree prints longer than my old certificate."
- **BNH:** "Congratulations! Your dome is now a Wildlife Compliance Zone. No further stickers are required or possible."
- **Lin (rogue note):** "They have the dome. They seem content. I left turnips at the door. The recal is still on your phone."
- **CLADEUS:** "I traced her lineage to a takeout box. I have no objection. I checked twice."

### Risks

- A player who never measures can still pair for ever and never narrow the line. The cards say why, and Kestrel's hint points at the rotary table.
- The wildlife zone could become the optimal lazy state. Keep novelty income below a clean TRUSTED farm's [PLACEHOLDER].

---

## 7. Odalys's transfer-request epilogue

### When

It starts after the Silk Standard vignette, on the first morning following the next audit. It is not gated on lab 99.

### Beats

1. A Dispatch text arrives with an attachment "sent in error": **Form T-4, Transfer Request** (proposed). Its status is "Draft, last edited 2 y ago". One field is blank: "Receiving lab signatory".
2. The player can **countersign**. This needs ACCREDITED (existing `credibility` check). In co-op every signatory taps.
3. A courier pod delivers a small case with no note. Inside is her personal reference thermometer from her bench days, 6 y overdue [PLACEHOLDER].
4. **The player calibrates it.** The as-found is in tolerance. It held. The phone gives the honest reading of that result: "Found in tolerance after 6 y. Interval extension justified". This is the emotional beat, and it is delivered as an as-found.
5. The night before the following audit, at 05:40, the bench light is on. Odalys is at the bench she once fixed in the dark. She sets her mug down on the logbook, on the ring.
6. There is no dialogue choice about the ring. Neither of you mentions it. The only prompt is **Put the kettle on**.

### What it gives

- **A resident second signatory.** Leave one overdue instrument on the night bench and it is calibrated by morning, 1 per night [PLACEHOLDER], logged under her initials with a clean chain. The one-time grace becomes a visible, daily, modest kindness. It is not a second grace: it does nothing at audit time, and the original stays unique.
- **Her sign-off changes** from "Warmly, Dispatch" to "O."
- **Dispatch is replaced** by an automated system that signs "Regards, Dispatch (automated)" and is slightly worse at everything. That is the joke, and it shows what she was.
- **In solo play** she fills the co-op bench role.

### Cost

- **Data-only:** the quest, using `quest_done`, `credibility`, `count` over logs and `flag`; all texts.
- **Code:** her NPC and the 05:40 scene, the night bench routine (a scripted calibrate reusing robot calibrate logic), the sign-off swap.
- **[NEW]:** Odalys model, thermometer item, form prop.
- **PROTOCOL Y:** resident flag.
- **Conflict:** the lab 99 mug delivery assumes she is still in orbit. If she is resident, change that beat so she leaves a second mug on *your* side of the bench.

### Sample lines

- **Dispatch:** "Attachment sent in error. Please disregard Form T-4. It is not finished. It has not been finished for 2 y. Warmly, Dispatch."
- **Phone:** "Reference thermometer OB-1: as-found +0.02 °C. In tolerance after 6 y. Interval extension justified."
- **Odalys:** "You moved the torque drivers back. I had them better."
- **O.:** "Night bench: SP-3 done. As-left in your log. Tea is in the wrong cupboard. O."
- **Dispatch (automated):** "Good [TIME_OF_DAY]! Inspector [NAME] lands at 06:00. Regards, Dispatch (automated)."

### Risks

- The night bench could trivialise upkeep. One instrument per night is small on a large lab.
- The scene relies on restraint. Resist adding a speech.

---

## Recommended order and slices

The order front-loads cheap, visible comedy and builds the shared systems before the things that reuse them.

| # | Slice | Adds | Kind | PROTOCOL |
|---|---|---|---|---|
| 1 | Names and voices | Jig-1/2/3 and Sora-7 naming, monotone lines, Certainty Plus texts | Data | N |
| 2 | Drift Exposure | Derived score, phone line, tiers with hysteresis | Code | Y (stored tier) |
| 3 | Tag out | DO NOT USE tag and function switch-off | Code | Y |
| 4 | Glitch pack A | Hedging clock, rotating stickers, rover inversion | Code | N (derived from synced state) |
| 5 | Spider stages 1 and 2 | True vs displayed climate, sulk, spool fade | Code | Y |
| 6 | Glitch pack B | Square turnips and novelty sale, bench rain, webs, hoard | Code | Y |
| 7 | Recovery chain | Top-down rule, tag-all, pinned card; generic over an instrument set | Code | Y |
| 8 | Strict audit and stamp | Audit on request with no grace, stamp, recovery jobs | Code plus data | Y |
| 9 | Proposal tap | Queue, card, teaching, cause-based errors, interlock hook | Code | Y |
| 10 | Sampling plan | Jig-3 review plan with switching rules | Code | Y |
| 11 | Certainty Plus stickers | Sticker source, subscription, phone mask, withdrawn jobs | Code plus data | Y |
| 12 | The collapse | Recall from Certainty Plus, hub glitch props, walk-ins, colony recovery (slice 7), evidence quest, Vance's peel | Code plus data | Y |
| 13 | Chet's errands | Courier jobs, guess log, the uncertainty payoff | Data, small code | N |
| 14 | Breeding core | Spider instance data, pairing tank, guard-banded window, sac | Code | Y |
| 15 | Lineage | Trait union, band shrink, hybrid spools, pedigree in chain view | Code | Y |
| 16 | Standard-Bearer | Final cross, unique look, `lineage_traits` check | Code plus data | Y |
| 17 | Frames and vignettes | Four certificates, triggers, Silk Standard and Ultimate Breed scenes | Code plus data | Y |
| 18 | Breeder and wildlife zone | Dealer agreement, zone state with fines off, Lin's note | Code plus data | Y |
| 19 | Sora-7's credential | Form, En exam, reverse review, suspension | Code | Y |
| 20 | Form T-4 | Odalys quest, thermometer, 05:40 scene, night bench | Data plus code | Y |

Slices 9, 12 and 14 are each at the upper edge of 3 d. Slice 12 can split into "collapse and props" and "walk-ins and evidence" if needed.

To cut the count of PROTOCOL changes, batch the save changes into four versions: 2 to 6, 7 to 12, 14 to 18, and 19 to 20.

---

## Open questions for Ryan

1. **Is Jig-N a robot slot or a trust grade?** The Jig-3 audit beat at lab 52 conflicts with `robot_3` at lab 65. *Recommended:* trust grade on the Trellis frame, with `robot_1..4` staying as the robot count.
2. **Does the Certainty Plus subscription really pass routine audits in Act II?** *Recommended:* yes. The temptation only means something if it works for a while, and the Act III collapse is the bill.
3. **Are the endings exclusive?** *Recommended:* no. Four frames, one save, any order the triggers allow.
4. **Can the player revoke Sora-7's credential?** *Recommended:* no. Only OIRM suspension or Sora-7's own surrender undoes it, and the Long Recal plus a retake restores it.
5. **Do fines stop inside the wildlife compliance zone?** *Recommended:* yes. It keeps "funny first" true at the very bottom, with the ACCREDITED lock as the real cost.
6. **How is a hybrid's band set: true intersection or midpoint-and-shrink?** *Recommended:* midpoint-and-shrink. It is tunable and does not depend on 14 species' bands happening to overlap.

---

## My single best idea

Make the breeding window the parents' band overlap minus the dome's own measurement uncertainty, so the Standard-Bearer can only be bred by a lab whose metrology is good enough to prove the window exists.
