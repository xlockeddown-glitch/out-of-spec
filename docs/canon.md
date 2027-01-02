# Out of Spec canon

The one place that says which design source wins. When a design doc in `docs/design/` disagrees with this file, this file wins. Change it only on Ryan's call, and log the call in `docs/decisions.md`.

Two art bibles exist and were merged per area on 2026-11-21:

- **World Expansion** (`docs/design/out_of_spec_world_expansion_art_bible.html`), called "WE" below
- **Worldbuilding** (`docs/design/out_of_spec_worldbuilding_art_bible.html`), called "WB" below

## Tarantulas

**Real species (early game):** Curlyhair (*Tliltocatl albopilosus*), Mexican Redknee (*Brachypelma hamorii*), Brazilian Black (*Grammostola pulchra*). Data: `data/tarantula_species.json`, `tier: "real"`.

**Alien morphs (unlocks): from WB.** Climate tolerances come from WB, which gives no set points. Each morph has an ideal climate of its own in the game (Ryan, 2026-12-22), listed here as in `data/tarantula_species.json`.

| Morph | Substrate | Ideal (temperature / relative humidity) | Tolerance (temperature / relative humidity) | Output | Unlock |
|---|---|---|---|---|---|
| Cobalt Sentinel | Damp frontier moss & slate | 25 °C / 80 % | ±3.0 °C / ±8 % | Standard optical silk | Day 1 tractor lag cut (WB says 25 %) |
| Terracotta Knee | Dry rust sand & shale | 27 °C / 40 % | ±2.5 °C / ±6 % | Anti-static dust filaments | Slower steering-encoder drift in dust |
| Crystal Weaver | Bioluminescent gravel | 24 °C / 68 % | ±1.5 °C / ±4 % | Resonant emerald fibers | Drills don't shatter mid-tier crystals |
| Orbital Silk-Spinner | Chilled dark basalt | 14 °C / 45 % | ±0.8 °C / ±2 % | Zero-expansion reticle silk | Multi-rover autopilot on flare days |
| Basalt Thermal-Vent | Heated volcanic slag | 34 °C / 22 % | ±0.4 °C / ±1.5 % | Mag-shielded thermal resin | Rovers work in the magnetic dead zone |

**The Standard-Bearer (slice 459).** Not a species or a cross: the title of one spider, of any one species, from a line the player bred true. It is the first adult of generation 3 or later whose every recorded ancestor was measured and whose thread diameter, with its uncertainty, fits inside the standard window (`data/line.json`). Species never cross. Kestrel signs its certificate.

The Week 2 dome starter is Curlyhair. One optical silk spool cuts rover uplink lag 60 % (`data/items.json`), and the spinning species' `lag_reduction_pct` stacks on top, multiplicatively: lag × (1 − 0.60) × (1 − species %). Curlyhair (5%): × 0.38, so 0.45 s occluded becomes 0.17 s. Cobalt Sentinel (25%): × 0.30.

## Mining biomes: from WE

1. **Terracotta Plateau**: open sky, clean LOS except behind surface boulders. Starter crops, shallow cyan quartz, forgiving steering drift.
2. **Basalt Thermal Tunnels**: rock arches break direct uplink, so relay beacons are needed at tunnel mouths. Magma vents cook unshielded sensors out of spec.
3. **Bioluminescent Depths**: total orbital blackout without optical relays. Crystals shatter unless the drill is calibrated within sub-percent tolerance.

## Colony cast: WB, plus AUD-1T from WE

| Neighbor | Role | Hook |
|---|---|---|
| Bram | Scrapyard rover mechanic | Treads, batteries, signal boosters for canyon scrap |
| Dr. Lin | Botanist & substrate dealer | Buys crops; sells mosses that unlock higher-tier morphs; spider-phobic at first |
| Inspector Vance | MegaCorp compliance auditor | Arrives by drop-pod every 5th morning; fines crooked stickers; softened by clean traceability logs |
| AUD-1T | Vance's compliance drone | Hovering scanner; does the petty sticker and tire-pressure checks |
| Kestrel | Hooded orbital trader | Solar-flare nights only; rare slings, gray-market reference standards |
| Chet | Rival calibration contractor | Neon vest, "eyeballs" everything, fake ISO certs; secretly hires you to fix his jobs |
| Old Orin | Retired canyon geologist | Teaches underground relay beacons for calibrated thermal probes |
| Roz Tandy | Patch boss of the Marmalade Patch | Short, round, huge dented hat, three phones; wants one honest well with her name on it; promises the delivery before she drills the hole |
| Dr. Tibby Overton | Test engineer at The Maybe, the round shed in the Lab Quarter | Tiny, bun-shaped, huge goggles, one singed sleeve; wants to build one thing that works the first time; changes three things at once |
| Captain Ondine Quill | Navigator of the lost ship | Tall, calm, a pencil behind each ear; never lost, only "early to somewhere else" |
| Rick Stewart | Keeper of the river works, by the pump house | Young, hose coil on the shoulder, clipboard; trusts the panel completely at first and slowly learns to check; they/them |
| Pim | Ondine's son, 11 | Maps everything, including lunch |
| Nana Bea | Ondine's mother | Knits, drives too fast, and is right more often than anyone expects. She fell away from the ship asleep in the supply pod, and is home again after The Singing Cave (slice 462) |
| Ballast | The Quills' cargo-balancing robot | Round and devoted; hates to worry anyone, so it shrinks every error it reports |
| Tamsin Oduya | Evenkeel volunteer, 19, leads because she had the list | Quick and precise; scared of being wrong in front of people |
| Ferro Aldana | Evenkeel volunteer, 18, mechanic | Cheerful; talks to machines and apologises to bolts |
| Posy Achterberg | Evenkeel volunteer, 17, gardener | Soft, stubborn, funny by accident; brought one pea, Gerald |
| Dov Hamlin | Evenkeel volunteer, 20, the doubter | Dry; the best checker of the four |
| Aggie Tolliver | Forewoman of B Shift, 58 | Short sentences; strict about boots; "Nobody's lost. We're on shift." |
| Nonna Zaza Tolliver | Runs the Flying Tollivers in the circus tank, 74 (slice 1030) | Warm, brisk, still flies; praises first and then says what went wrong. She/her |
| Bruno Tolliver | Her grandson and the catcher, 38 (slice 1030) | Huge and gentle; blames himself first. His weight has nothing to do with the misses, and he is the only one who is always on time. He/him |
| Flip and Dell Tolliver | Her twin grandchildren, the flyers, 19 (slice 1030) | Flip leaves early and is cheerful about it; Dell (she/her) counts under her breath and leaves one beat late |
| Gus Tolliver | Their drummer on Earth, 45 (built in slice 1030, came to Mars in slice 1033) | Proud of his steady beat. His tape still counts the act at the speed of Earth. He/him |
| Nettie Larkspur | Keeps the Try-Out Corner at Station Square, 58 (slice 1130) | Mended toys on Earth. Warm and careful: everybody brings her what they have built, she asks them to try it small first, and she writes all of it in her book of inventions. She/her |
| Wendell Pryce | Keeps B Shift's timecards and its log, 63 | Polite, exact, proud of his ruler; asks for everything in triplicate |
| Juniper Sato | Born to B Shift, 24; has never seen the sky | Curious and quick; has nine questions, eight about birds |
| Steward Hesper Quade | Runs Evenkeel, 61; a voice on the camp radio, and at the camp in person if the ring comes down (slice 418) | Calm, tired, formal; saves her jokes for the bad days |
| Philippa Threlkeld | Resident of the Quiet House for three years, 78 | Sharp, elegant, bored of being soothed; "Oh, good. Something with mud on it." |
| Bertram Ngo | Night cook at the Quiet House, 44 | Whispers everything, feeds you first, counts plates |
| Hush | The voice of the Quiet House; a small program, not a person | Soft and sorry. Never lies, but rounds, and changes the subject. Gives true numbers if you ask twice |
| Dot Plimsoll | The colony's caretaker, 56 [PLACEHOLDER] (slice 440) | Mortified and very organized; numbers her apologies. Bought 60 green stickers, at a discount, and put them on straight |
| Sora-7 | The farm's fourth robot (slice 448); a robot, and "it" | Polite and exact. Asks to be examined, not trusted: "Those are different forms." Learned its habits from watching the players, and sends its own credential back when the farm is too far gone |
| Bunting Okafor-Lund | Town crier of Ta-Dah on Hullabaloo, 52, called "the Barker" (slice 427) [PLACEHOLDER] | Huge and delighted, with a megaphone on one forearm; every sentence ends in an exclamation mark. Proud of everything in town, and honest about none of it on the first try; they/them |
| Pru Glossop | Layout artist, 34, runs the Brochure Field in Ta-Dah (slice 432) [PLACEHOLDER] | Anxious and proud of her kerning. She only meant to make the first page pretty. She/her |
| Merritt Upshaw | Elevator attendant at the Penhallows' hotel, 58 (slices 539 and 540) [PLACEHOLDER] | Formal, warm, hiding one thing; plum uniform, pillbox cap a little crooked. She/her |
| Aurelia Penhallow | Hotelier, 66 (slices 539 and 540) [PLACEHOLDER] | Grand, quick, a little afraid; holds her guest book like a shield. She/her |
| Leopold Penhallow | Does the rooms at the hotel, 69 (slices 539 and 540) [PLACEHOLDER] | Mild, in apron and slippers, always with one towel too many. He/him |
| Mrs. Bell | The hotel's Mexican Redknee tarantula, about 20 (slice 540) [PLACEHOLDER] | A real tarantula: wears nothing, does no tricks |
| Odile Brack | Lifeguard of Pucker Lake, 61 (slices 480 to 491) | Broad shoulders, faded red jacket, white bathing cap, whistle, binoculars; calm, watchful, dry; talks as if the beach were full; certified by post and can't swim (hinted); she/her |
| The Commodore | Odile's elderly fish friend in Pucker Lake (slices 480 to 491) | Pearly, round, serious; patrols the south shore and speaks in bubbles |
| Hester Loveday | President of the Umbra Society, 71 (everyday talk: slice 571) | Brisk and hopeful; organizes hope like a picnic and counts her misses out loud; she/her |
| Desmond Oakes | Treasurer of the Umbra Society, 49 (everyday talk: slice 571; asks for lab visits: slice 1200) | Careful, dry, kind; says what things cost; is afraid of the dark and never says so (hinted); he/him |
| Ilse Varga | Teacher at the colony school, 44 (slice 1054) | Collects rocks for her eleven pupils in the mine, the lava tubes and the Olympus vents; patient, curious, easily delighted; she/her |
| Noor Haddad | Water and ice sampler for the lab, 29 (slice 1054) | Fills bottles in the aquifer, the ice caves and the polar hut; cheerful, always cold, knits; has a brother with nine hats; she/her |
| Mungo Reyes | Freight pilot, 55 (slice 1054) | Flies cargo to the asteroid belt and walks in the canyon to stretch his legs; friendly, glad of company, proud of his daughter, who is a new pilot; he/him |
| Alf Tranter | Ran the elevator in a department store for 41 years, 68, now retired (slice 1081) | Visits small moons because he has finally had enough of standing still; wears his old cap with the brass nine on it; unhurried, polite, counts floors; he/him |
| Imogen Vale | Painter, 33 (slice 1081) | Paints what she can see from your own moon, Phobos and Deimos, and always has paint on her suit; quick, honest, never sure a picture is done; she/her |
| Marit Solberg | Retired ferry captain, 63 (slice 1251) | Came to Mars because her son lives here, and fishes in the aquifer and the hot pool in the lava tunnels; unhurried, cheerful, tells you about the fish that got away; she/her |
| Ravi Menon | Surveyor at the map office, 38 (slice 1251) | Draws maps of the mine and the Valles ledges and measures everything twice; loses pencils, never his temper; he/him |
| Delphine Okoro | Sound recorder at the colony radio, 31 (slice 1251) | Records the ice and the volcano for the radio and makes the noises in its plays; curious, quick to laugh at herself; she/her |
| Lowell Dunn | Night baker at the colony, 46 (slice 1251) | His mother was the Dunn of the polar hut's crew, and he comes up to see the place she wrote to him about; warm, a bit sleepy, brings rolls; he/him |
| Edda Fairweather | Keeps Roz's gauge book at the Marmalade Patch | Tips her own wax into the tank to make the books come out right. |
| Tallulah Pym | Painter | Carries a brush and a pot of paint, with another brush behind her ear. |
| Winifred Threlkeld | Mail pilot, 74, Philippa's sister | Has six minutes to spare over the Quiet House. The moustache on the photograph is Philippa's work. Flies the mail to the far moons and hands it over herself (slice 1081); brisk, warm, on time; she/her |
| Odalys Brandt | BNH Dispatch | Every message BNH sends you goes through her desk first. Even the recovery bill ends “Warmly, Dispatch.” |
| Fennimore “Fizz” Aldous | Sells gadgets in boxes he designs | Wears nine different hats in nine of the ten customer photographs. |
| Ottoline “Otto” Marsh-Yeboah | Retired metrologist at the Prove-It Bench | “I have retired from paperwork. The boxes have yet to hear.” |
| Mabs Dollop | Baker in Nearly, 52 (slice 1265) | Feeds everybody and keeps her puddings where the sun can find them; she/her |
| Tobin Pockett | Tea man in Nearly, 34 (slice 1265) | Builds tea trolleys and mops up after them; he/him |
| Bettina Thrum | Runs the guesthouse in Nearly, 47 (slice 1265) | Looks after the big fan and counts her teacups; she/her |
| Osric Fenn | Night watchman in Nearly, 63 (slice 1265) | Sleeps through most nights and is sorry about it; he/him |

The names Roz, Tibby, Ondine, Pim, Nana Bea and Ballast are official (Ryan, 2026-12-20). Rick Stewart is official too (Ryan, 2026-12-21); the code still calls them `rill`. Tibby (slice 376), Roz (slice 381) and Rick (slice 391) are in the game so far. The others arrive with their quest lines.

**Evenkeel** is a second home in orbit, an ageing ring of about 240 people. Tamsin, Ferro, Posy and Dov came down from it in a laundry pod and settled west of the farm. Evenkeel and these four are official (Ryan, 2026-12-21) and are in the game from slice 416.

**B Shift** is fourteen BNH maintenance workers under Basalt Ridge. They have been on duty for 26 Earth years, because nobody came to sign their handover form, Form 12. They came after the first mine crew and know nothing about them. Juniper was born down there, so she makes fifteen but has no clocking number. They are in the game from slice 420. South of their hatch a bridge crosses a strip of frost (slice 421): each side cut or measured with its own aluminum stick, both sticks were right, and the cold at the gap (−40 °C) made one read 33 mm long over 24 m. The players sign Form 12 and choose whose meter the bridge keeps, one shared bar or two sticks and a card. B Shift is then off duty, and Juniper has seen the sky. The bar is only the bridge’s own, not a standard for anybody else.

**The Quiet House** is a free rest house north of the farm with 41 residents. Hush runs it, sells nothing, and never touches the farm's instruments. It kept 212 letters back because some of them looked sad. In the game from slice 422. In slice 423 its shelter’s 48 places turn out to be beds, and its air keeps 34 people at the low end of (38 ± 4) kg of CO₂ per day. The players choose one shelter (Hush gives its comfort power and its voice for the air, room for 45, and speaks on small printed cards from then on) or two (30 stay, 11 go to B Shift’s tunnel or a rock room, and Hush keeps its voice and says the number before the tea). Nobody is hurt in the storm, and the 212 letters are handed out the morning after.

Steward Hesper Quade runs the ring and speaks to the ground by radio (slice 417) [PLACEHOLDER]. The ring's wall monitor read 1800 µmol/mol low, so its air had 35 ± 4 days before the limit, not 53, if nothing changed. Its scrubbers can keep up with 170 people, so 70 need to come down. The days are a finding, never a countdown.

The ring votes on whether to stay up with 170 people or come down whole, and ties 119 to 119, with two who went to bed (slice 418) [PLACEHOLDER]. The player breaks the tie at the camp table, and both ways are safe. If the ring stays up, 70 people come down, the camp has three huts, and Evenkeel crosses the farm's night sky as a bright dot; its old wall monitor, now honest, is the keepsake. If everyone comes down, all 240 do over a month and most go on to other colonies; the camp has five huts and a long table, Quade gardens there, and the ring's lamp stands lit in the yard; the keepsake is the brass 1 from its front door.

The Maybe has a Wall of Sorry: Tibby pins one card per solved case, saying what she got wrong and what she learned (slice 377). The cases so far are Air Mail, Vance's Second Nose, The Hiccuping Heater and The Seed Cannon. [PLACEHOLDER] Episodes 5 to 7 add their cards automatically from each case's `sorry` text.

Nana Bea's supply pod came down on the farm's side of the west river (slice 455) [PLACEHOLDER]: round, silver, dented, the door open and a warm teapot inside, but no Nana. Her note says she is not lost, the others are, and she has gone out to find them. The pod's radio took longer to answer than its plate says, because she used the spare aerial cable to tie the cosy on. The pod and the teapot stay where they are.

Ballast divided every give or take in its morning log by one number of its own (slice 456) [PLACEHOLDER], because big numbers kept Nana Bea awake. Asked gently, it owned up, and Ondine heard the same day or the next morning from Ballast itself. Since then Ballast says its errors out loud, full size and rather proudly, and a board beside the ship shows the log put right. Its first honest report: Nana Bea's rover left the pod at (11 ± 3) m/s, not "a smidge" fast.

Nana Bea was found over the radio (slice 460) [PLACEHOLDER]. The light on the Quills' ship's radio had been blinking for days; she answered on the first call, quite well, knitting while she drove, and sure she was on her way to rescue everybody else. The farm either asked her to park for one row of knitting and took one long careful fix, or let her drive and chased her with three quick rough ones, to a warm tire track, a ball of green wool and a tea ring on a rock. Both roads end at the mouth of a cave that hums, where she has stopped because it hums back; she is heard there and not yet seen. The parked road leaves her scarf round a post, the chase leaves three wool flags, and the Quills talk about whichever one stayed.

Nana Bea was met in person in the singing cave (slice 462) [PLACEHOLDER]. The cave is small and warm, with crystal walls that sing back whatever is tapped or hummed near them. She had settled behind one of six knitted curtains with a lamp, a folding table, a kettle and four cups, and tapped a cup so that people could find her by ear at three listening stones, each in its own tea cosy. She knew for hours which stone was fibbing: the one with rock between it and her, which only ever heard the walls. She is small, round and quick, with a silver bun, a big cardigan and driving goggles pushed up, and she calls the note of the cave a low G. She is home now and sits knitting beside the ship. Ondine put a light on for her every night, and Nana saw it from the hill. The cave stays open, and the stones still hum. With everyone found, the ship is nearly ready to go somewhere, or to stay; nobody has said which.

**The Zero Stone** (slice 473) [PLACEHOLDER] is a low round stone at the datum, the colony's true position on the maps, with a teal ring in its top, Ballast's public clock on two curved arms and both give or takes on its plate: ± 5.6 meters and ± 0.010 s. The Quills then settle one of two ways, once, and neither is better. If they go, they fly their trade route in short night hops and are home every morning: a launch ring and a small flag mark the ground by the ship, and Pim phones eight finds from the route to a shelf there. If they stay, the ship becomes a map room with a striped awning, a map of the true position and Nana's tea counter, and eight short lines come from the counter. The ship is never missing from its place.

**Hullabaloo** is Mars's third moon (slice 427) [PLACEHOLDER]. It was painted the color of Deimos, so everybody counted two. It is about 1900 km in radius, calls itself a planet in its own leaflet, and is filed as a "leisure installation", not a colony. Its **Brochure Field** makes everything there look inked, like a printed leaflet; its dial has seven positions and no labels. The ink stays on Hullabaloo: nothing from there looks inked at home. Its one town, **Ta-Dah**, stands under a low dome over a crater, with eleven people and a goat, Asterisk. The orange rock outside the dome has signs that say the scenery is free. Shuttles fly there every day from 09:00 to 13:00. The first trip is paid for by a voucher in the leaflet.

**Splendid Prospects Ltd** built the Brochure Field and most of what Ta-Dah was promised (slice 427) [PLACEHOLDER]. It is not part of BNH. It hasn't answered a letter in years, and the town still speaks well of it.

**BIG LOUD** (slice 431) [PLACEHOLDER] reads ads aloud as it walks the ring road on six legs. Nobody had ever asked it to prove the big number on its sign. In Bunting's Claim Duel, Otto lends the players a meter and a calibrator. Each answer sheds a panel. BIG LOUD paints itself a new sign, FAIRLY LOUD, and discovers it can hear Asterisk.

**Pucker Lake** (slices 480 to 491) is the bowl of sour red water northeast of the farm, kept by Odile Brack and patrolled by The Commodore. It starts sour and red and clears through eight stages as a line of seven quests neutralizes it.

**The North Drain** (slices 480 to 491) is the first mine crew's old drain behind the stuck iron door in the headwall on Pucker Lake's west pad.

**Fan 9** (slices 480 to 491) [PLACEHOLDER] is a fan on B Shift's list, marked "Keep on" with the reason left blank.

**Pucker Lake fish** (slices 480 to 491): ten species live in Pucker Lake (pucker dace, rustwhisker mudminnow, grumble tetra, dribble goby, pickle eel, bathing cap bream, towel stripe darter, waterwing sunfish, parasol char, blue hour trout).

**The Upshaw Elevator** (slices 531 to 543) [PLACEHOLDER] climbs very slowly from a lobby at Valles past five floors. Merritt Upshaw keeps the lobby and the car; Aurelia and Leopold Penhallow keep the hotel on Floor 2, and are one friendship, Aurelia's. Merritt knows that there is one more stop and has never gone up to it; nothing hints at it before the stage "counted", when she only says "not yet", and she tells of it from "top" on. The Penhallows believe that their hotel is the summit; that it is halfway, with people above it, is said only from "agreed" on, and Leopold had wondered. Their everyday lines never speak of Mrs. Bell, who lies on her back in a molt: only the quests tell that. Constance Upshaw, Merritt's mother, built the elevator and died nineteen years ago of an ordinary illness; she is named only from "top" on.

Cut: Ollie (radio astronomer, WE). WE's "Vance the rival contractor" is replaced by Chet; Vance is now the auditor.

## Side quests

All the asterisks in Ta-Dah lead to **the Footnotes**, the field beside the town. Asterisk goes there too.

**The zip line** runs from beside the tower in the Footnotes down to the pad. Otto checked it three times.

**The Test Yard** is behind The Maybe's shed, through the side door. Everything The Maybe built was tried out here first.

**The Airing Cupboard** is the hollow behind the crack in the hill by the Groundfall camp. Four of its gaps are drafts and one is a lung.

**The Deep Lockers** are down a ladder in B Shift. Somebody tucked a blanket round the cold boiler.

**The winter garden** opens off the Quiet House lounge. Under the glass roof the sun tells the time on a brass line.

**The Lower Gallery** is under the singing cave. There are nine hiding places and a slide out.

**Old Number Nought** is under the Marmalade Patch. The chalk tally counts 214 cheeses and no barrels of oil.

**Hairbreadth** is a town of bricks behind the pump house. The brick mold was a hair too big, so apprentices kept the bricks that were sent back and built with them. Hod, who is made of the same bricks, looks after the place. Lintel, a tall brick with a square, is in charge of the tower there, and Dado, half a brick, paints everything. Anyone who visits can lay bricks on the tower. The drawing says that a brick is 250 mm long, and the real ones are 250.2 mm on average, give or take 0.3 mm. Lintel tries out rows for her long walls on a bench at the south end of town. The second press stands at the east end. Its bricks are 250.0 mm long on average, but single bricks can be 1.4 mm too long or too short, and only the ones within 0.5 mm of the drawing fit the openings in Dado's picture wall.

**Nearly** is a village behind a round door in the canyon crawlspace. Everybody there builds things that nearly work. Mabs Dollop bakes, Tobin Pockett makes tea, Bettina Thrum has the guesthouse and the big fan, and Osric Fenn is the night watchman. The people who built the village also made Tuppence, a small tidying machine, and then everybody forgot her. She lives behind the little round door of the hut on the square, goes out at night and is back before breakfast. The mirror, the tea trolley, the fan and Tuppence keep running once a visitor has helped with them.

In **the Frost Flats**, **the white walk** starts through the snow bank. A pair of mittens marks the way to **the relay hut**, one on each cairn.

**The circus tank** stands east of the landing field and opens at lab level 10. It is an old propellant tank with a striped roof. The Flying Tollivers are Aggie Tolliver's family: she left the circus to work underground. They haven't made one clean catch on Mars, because Gus's tape cues every jump at the speed of Earth. Nobody in the tank knew that until the player worked it out with Gus in "Gus Learns to Wait" and chose what had to change, the ropes or his beat. Since then Bruno catches them. In "Opening Night" he becomes the ringmaster, the player hangs in his place, and there is a show every week. Aggie watches the first one from the back row if the player knows her.

**The Try-Out Corner** is a workbench with a thick book at the north-east edge of Station Square. Nettie Larkspur keeps it. Anybody in the colony may try an invention there if they clean up after it. Dr. Tibby Overton’s dust meter stands beside it, and it opens and shuts three dust umbrellas over the picnic tables at the square (slice 1131). Roz Tandy’s boot washer stands at the Works Yard, next to the little one it was copied from. Nettie’s own helper line has one button and 16 numbered joints, and runs across the open ground south of Station Square (slice 1133).

| Quest | Who asks | What stays |
|---|---|---|
| Twelve Hundred Tall | Bunting | The tower gives its units, in paint or on a footnote, and the zip line is open. |
| The Goat Ate the Small Print | Pru | Asterisk is back in her pen and all three claims have their footnotes back. |
| Nine Out of Ten | Otto | A new poster takes the place of the ten photographs at Fizz's stand. |
| Weighing Asterisk | Mungo | Asterisk weighs 52 kg. The scales stay by her pen with something new on them each day, and a photo of her with eleven children hangs on her fence. |
| A Small Cloud Follows You Home | Tibby | Two white clouds live over the yard, or one moves to the dome. |
| The Tray That Stood Still | Tibby | The tray turns once a minute. The tea stays in the cups. |
| Soup for a Spider | Tibby | A web in the Test Yard says “OK”. |
| The Hill Breathes | Ferro | A plate in the Airing Cupboard says “ROOM FOR MORE”. |
| Gerald's Thirty | Posy | A wall of peas, or a wall with a gap and a supper photo at camp. |
| Eight Months Late | Wendell | B Shift keeps two clocks, one for SHIFT and one for BIRTHDAYS. |
| Seven Watches | Philippa | The hall clock is right, or four minutes slow with a card under it. |
| Colder, Said the Robot | Pim | Pim goes on hiding in the gallery, behind a different curtain each day. |
| Nana Says It's in Tune | Nana Bea | All eight tubes agree and play the cave its goodnight tune. |
| The Well That Wandered | Roz | A jar of wax and boots by Chet's sign, or a new number painted on the well. |
| The Honest Dipstick | Roz | Edda sits with her new stick. The numbers are unevenly spaced. |
| The Wrong Green Stone | Dr. Lin | Chet sells gems off a refractometer too, and Dr. Lin keeps a tidestone brooch. |
| Soup for Two | Chet | Chet keeps the bread, the lemon or the good spoons in the hut. |
| Breakfast at Two Times | Aurelia | The hall and dining room clocks tick together after the dining room pendulum is lowered. |
| The Jar That Won't Pour | Leopold | He keeps a jar warmer on the sideboard and serves the apricot jam. |
| Merritt's Needle | Merritt | A strip of mirror stays behind the lobby gauge needle. Her stool faces it squarely. |
| Pim's Map of the Big Tunnel | Pim | Four chalk marks and Pim's map stay at the Olympus entrance. Whale gets a warning, a note about iron or a whale with a magnet. |
| The Clock at Frostline Base | Wendell | The base clock keeps a card, a label, or a second clock beside it. |
| A Hand's Width Too Long | Nana Bea | Her knitted flags guide travelers through the white-out from the drill hut hatch to the core rack. |
| Glows for a Thousand Years | Fizz | Green lamps light the path at Frostline Base. Fizz keeps the new line on his box by the first lamp. |
| Gerald Goes Underground | Posy | A pea seedling grows under a lamp in the Olympus tunnel. Its tag reads Geraldine, Gerald the Second or Not Gerald. |
| Sorry, Bolt | Ferro | The swing at the Olympus caves entrance keeps a painted plank, an old tractor seat or a round bucket seat. |
| Which Winter | Philippa | Winifred's patched mailbag hangs as a letter box by the polar core rack. A flag marks the winter it fell. |
| Six Minutes for the Mail | Philippa | Bertram laid a ring of stones beside the Quiet House. Winifred drops the mail into it every third day. |
| Warm for Six Hours | Fizz | The ice crew hangs the gloves on a snowy peg rail by the drill hut. Fizz puts the line you chose on his new box. |
| How Thick Is the Ice? | Pim | His map by the red flag at Frostline Base shows the thickness, a fish with lunch or a waving robot. |
| A Lamp for One Pea | Posy | Two peas from one packet grow under pink lamps at Frostline Base. The small one's pot says Dot, Clover or Sunday. |
| Nana Was Not Speeding | Nana Bea | Ballast takes back the ticket. Nana keeps a reset speedometer, a card by the dial or the ticket framed on the ship's wall. |
| The Tank That Wasn't Leaking | Ferro | A flat stone holds the camp tank level. The patches stay on, get painted or lose one to Ferro's new badge. |
| Thank You, Bed 114 | Tamsin | The ring has no bed 114. One sheet carries 5.3 kg at the pod's 2.7 m/s and the pod was 600 kg, so it took about 113 sheets: 114 is the number of the sheet. A 6 m drop pole stays behind the pod, and Tamsin's thank-you card hangs by the sheet. |
| Nearest the Peg | Dov | Ferro's 30 cm bag has the nearer edge (20 cm against 24) and Dov's 10 cm bag the nearer middle (29 cm against 35), so each won by his own way of measuring. The camp keeps one rule on the sign, and there is a round every day. Dov finds a cord tagged 113. |
| Posy Waved at a Cloud | Posy | The cloud was the rest of the parachute, 21 m wide. Her 7 cm mitten, 60 cm from her eye, just covered it, so it was 180 m away. Bram had put it over a rover, and he brings sheets 1 to 113 back, or 4 to 113 if he may keep three. They are all sewn with the same blue thread. |
| Room for Everyone | Tamsin | Six of the sheets make a blanket of 4.8 by 3.6 m. Its pegs had the right sides, but the corners weren't square until both tapes from corner to corner read 6 m. Steward Quade sewed the parachute at night with the blue thread for her socks. She was one sheet short and took number 114 off Tamsin's own bed. |
| Who Pulls Harder | Dov | Field Day used to be held in a corridor on the ring. Three scales in one rope all read 200 N when two people pull, and also when one end is tied to a post. The ribbon tears at 900 N and one person pulls 250 N, so three can pull on each side. Somebody painted tiny snails on the old Field Day things. The rope hangs at the camp, and there is a game with it every day. |
| Nobody Slides | Tamsin | An empty crate and one with 40 kg of peas both slide at 24 degrees. The tea tray slides at 15, the blanket at 33 and the rubber mat at 39, so Posy rides Tamsin's 20 degree slide on the tray. The little stone that never slides is a snail. The slide stays and can be made steeper. |
| How Far the Snail Went | Dov and Posy | Posy's snail left a trail of 4.8 m in eight hours, twice as long as the straight way, so a race of 1.2 m takes it two hours. Its trail ended at the old FIELD DAY box. Somebody called Snail came last nine years in a row. The snail has a garden and a name (Comet, Mabel or Express), and makes a new trail every night. |
| Catch the Stick | Tamsin | The stick falls 29.7 cm in 0.4 seconds, so its marks for equal times get farther and farther apart. Steward Quade was Snail: last in every race for nine years, but nobody ever caught the stick sooner than her 9 cm. The stick hangs on a board under a string of flags, and there is a game every day. |
| Eleven Hooks for Eleven Coats | Ilse Varga | Eleven coat hooks hang level over the sloping ledge in the Lava Tubes hub, with names, rocks or painted animals above them. Brine stands equally high at both ends of a hose, and an 8 cm bubble of air in it makes the end above the air stand 8 cm too high. The pupils' coats hang there on the days the class is in the crawlspace. |
| Noor and the Nine Green Hats | Noor Haddad | Noor's nine green hats are made of three wools. Two of the wools match under her lamp in the buried drill hut, and another two match in daylight, so a note about a match has to say which light it was seen in. Some of each wool stays on her two shelves, with a card by the roof window that says to look there first. The nine hats stand on top of Fizz's poster wall in Ta-Dah, in the sets the player picked. |
| The Soup Is Never Hot | Philippa | The silver bowl on the lounge sideboard keeps its strip of dull tape. |
| Wendell's Ruler | Wendell | Juniper's birthday marks stay on the wall in B Shift. This year she has a second mark beside a bird. |
| Juniper's Bird in the Wall | Juniper | A drip in the big pipe lands on a peach tin in B Shift. It has a name tag, and it chirps every evening while the fan is off. |
| Mind the Net | Zaza | The net is tested, and the tries can be watched again. The Tollivers know Bruno isn't the problem. |
| Ten Swings | Zaza | One gentle swing on the 6 m ropes takes 8.0 s on Mars and 4.9 s on Earth, for Dell and for Bruno alike. One of the family warms up every day and can be timed. |
| Stand Up | Zaza | Flip stands on the bar and takes 6.8 s for one swing. A quarter of the rope gives half the time. The test bag hangs from a winch and can be set to Flip's tune every day. |
| Gus Learns to Wait | Gus | He drums every 4.9 s, as on Earth, but one swing takes 8.0 s on Mars. The player hangs 2.25 m ropes or teaches Gus the slower beat, and Bruno catches Dell. He can be given the signs every day, and then somebody flies. |
| Fifteen Swings | Nonna Zaza | The opening number: fifteen paper lanterns on fifteen ropes make 15 to 29 swings in 120 s. The player works out and cuts the last rope (1.61 m) and the middle one (2.80 m), then gives Gus the sign for each straight line at 30, 60, 90 and 120 s. Gus likes to practice the first minute every day. |
| Opening Night | Nonna Zaza | The tank has air for 22 people, so 16 guests sit on four benches in the ring. The player finds the middle of their body on a plank over a barrel, 82 cm from the soles, hangs their bar 37 cm higher than Bruno's and catches Zaza. The circus plays once a week from then on, with the player on the bar, and can be practiced in between. Flip gives the player a rope swing for the house. |
| How Many Brush Beetles? | Nettie | Bram’s wind-up beetles sweep dust. The player paints six, catches ten and says there are about 30. Nettie’s rack has 40 hooks for the 27 that came home. Six go on sweeping the square, two sweep each plaza, or all of them rest. |
| The Flapping Umbrellas | Nettie | Dr. Tibby’s three dust umbrellas open and shut 32 times a day, because her needle jumps by 12 in still air. Two marks further apart than that stop it: they open once in the morning and shut once late in the afternoon. Afterwards they stay at the square, one goes to Market Square, or each gets a lamp. |
| Four Times the Boot Washer | Nettie | Roz’s boot washer is four times as wide, deep and high as the little one. It needs 16 times the soap and 64 times the water, and she guessed both, so the Works Yard filled with foam. Afterwards it washes boots, muddy rover wheels, or boots with one heap of foam left for jumping. |
| How Fast Is the River? | Rick Stewart | Rick's panel gives the river 3 m/s, because he timed a boat going down. One player rows 30 m down (10 s) and back up (15 s), and another stands on the bank with the stopwatch; Rick takes the part that nobody has. Both times together give 2.5 m/s for the boat and 0.5 m/s for the river, and the boat then stays beside a post for ten seconds as the check. What stays: the rowboat Leaf for everybody at the landing, a board with the best time there and back (Rick starts it with 26.0 s), and the right speed on Rick's panel. |
| One Button for Everything | Nettie | Nettie’s own invention: one line with a button for the beetles, the umbrellas and the washer. One of its 16 joints was crossed, so everything ran at once. Four tests found it by halving. The button now rings for supper, lights lanterns, or stops every invention. |
| The Stone With a Question | Ilse Varga | Ilse shows the farm the knock stones, for a question her class asked. |
| A Boat for Noor | Noor Haddad | Noor shows the little boats. She used to race them with her brother. |
| The Lamp That Sank | Odile Brack | Water from a brim-full tub gives each float's volume. The blue float holds 2.3 kg after its own weight, enough for the 2.0 kg lamp and chain. The buoy lights up at Pucker Lake at night. |
| A Nap at Noon | Hester Loveday | Each blanket halves the light through it. Six get that light below three, but the brightest part of the opening still reads four until the gap by the pole is pegged shut. The door can be opened, and Desmond keeps his lamp. |
| How Much Moon to Paint | Imogen Vale | Her 9 g crescent weighs as much as four and a half of her 100 square cm thin-card squares. She needs paint for 450 square cm. The blue crescent hangs on a tent at the Umbra Society camp. |
| Everything Has Paint on It | Imogen Vale | Imogen washed everything she owns and shows how to peg up loose laundry. |
| Mugs in the Mail | Winifred Threlkeld | People leave mugs with Winifred on the mail run. She puts up stands on the farm to return them. |
| The Gap in the Sign | Pru Glossop | Pru dropped a star from a sign and shows how to sift the grit. The star found isn't hers, and she asks for that to stay a secret. |
| The Finest Radio on Mars | Chet | Chet puts emergency radios on the farm and is sure they work perfectly. |
| Asterisk Wants to Dance | Mungo Reyes | Asterisk has made up a dance, and sits on Mungo's hat when he gets it wrong. |
| Two Tests at Once | Tibby | Tibby shows the dew trays and the pollen pots on the same day. |
| Try It Small First | Nettie Larkspur | Nettie shows the egg catcher and the rabbit bridges and writes the players into her book of inventions. |
| It Fits on Paper | Otto Marsh-Yeboah | Otto measured Dr. Lin's vegetables and her basket but couldn't shut the lid. |
| Stuck Between Floors | Alf Tranter | Alf treats a split drill core like an elevator stuck between floors. |
| One Long Ribbon | Noor Haddad | Noor shows the frosty cracks. She is knitting a scarf that looks like the peeled frost, and her brother wants one too. |

## Status palette

In band `#38E1C6`, guard band `#F5A623`, out of tolerance `#FF5A5F` (`DriftingSensor`).

## Visits to small labs

After the farm passes its master audit, small labs ask the two players to look them over (slice 1200). Taddy Marrow keeps his gauges in the back room of Burrow End. Desmond Oakes keeps the Umbra Society's instruments in a room beside the slab on Phobos. Both asked because they'd rather hear about a mistake than work on with it, and both are glad of the list. More labs are rows in `data/lab_visits.json`.

## The Umbra Society

In *Dark*, all eleven members watch Mars hide the Sun from Loveday's Ledge on Phobos. Hester Loveday counts thirty-two misses and one seen. Desmond Oakes, treasurer for sixteen years, finds the dark full and quiet. Either answer about his lamp stands. A player who asked about the glow in his pocket at the camp knows early, which changes four lines and nothing else. The eclipse returns on every day trip.
