# Small fry and the one that got away

The old catch log still takes 55 species to finish. Its awards, Odile's ten fish and the twelve deep fish keep their old lists. Small fry get a separate section. Each row appears already filled on the first catch, like a bottle note. Old books keep their full marks.

## What can bite

The host draws a tier and a species from the old pool, with the same level and streak lift. After the first three teaching casts, a common can become a fry. The tank and West River give up more of the cheaper commons to keep early pay steady. In calm spring water the share of unpromised commons is about 21 % at level 1 and 28 % from level 4 at the tank or level 6 on the river. The other waters use 26 % to 28 % after level 3 and 22 % before. Lake fry only enter clear open water after restocking.

Fry are worth 2 to 6 CR on the card. They earn 2 Fishing XP instead of the water's base award. First catches still earn 30 extra XP. Ordinary size and star bonuses still apply. The one wide mark gives no perfect reel bonus. Cooking uses the existing fish bag. Lake sales share the Pucker counter. Daily orders still use the old list. There is no separate fry requirement for shopping, tanks or quests.

## A small splash

The host protects the first river report, the Old One, Odile's sample, today's order and outstanding seasonal hints. There is no tournament or bait inventory in this build. A slip also needs a known common or uncommon fish, after the first five casts. It resolves before play and gives 1 Fishing XP. The next cast here can start after 550 ms instead of 2 s.

After an escape, six casts are safe. The next eligible cast has one chance in eight to slip, or one in 22 on Relaxed or Off. In a run of eligible bites that averages one in 14 or 28. The host uses its own setting because the guest sends only the spot. The seed, player, day and cast count fix the draw. The last cast request number and reply stay on the connection to answer duplicates.

A guest who waits too long for a cast lets go of the line. If that cast slipped on the host, the streak and the 1 XP stay as they were. If a fish was on the line, it gets away and the streak ends. The next press is a new cast.

The existing per-player action counts store the cast number and last escape. Missing counts read as zero. The game checks both on load. No command or save field was added. Protocol 225 stays pinned. Play with matching builds because older clients lack the new species.

## Balance per cast

Run `test_small_fry.gd` alone. Each cell shows mean CR before / after, then mean XP before / after for 2,000 paired casts at 75 % quality. These are repeat catches on a calm spring day, off the lake on the West River, with Pucker Lake restored. Rolls include junk and slips, with no streak, order, pole boosts or market adjustments. Locked waters have no legal casts.

| Water | Level 1 | Level 10 | Level 30 |
|---|---|---|---|
| Farm tank | 17.51 / 14.54 · 15.92 / 13.79 | 22.92 / 19.25 · 19.03 / 16.75 | 26.72 / 22.85 · 23.88 / 21.41 |
| West River | 14.92 / 12.23 · 15.92 / 13.69 | 21.34 / 17.27 · 18.56 / 16.10 | 22.00 / 17.78 · 19.63 / 17.06 |
| Pucker Lake | 7.77 / 6.33 · 15.92 / 13.70 | 18.05 / 14.97 · 19.14 / 16.61 | 24.03 / 20.75 · 25.31 / 22.77 |
| Aquifer pool | Locked | 20.10 / 16.47 · 24.29 / 20.86 | 31.84 / 28.30 · 34.84 / 31.61 |
| Listening pool | Locked | 18.42 / 17.02 · 23.98 / 22.15 | 38.00 / 36.27 · 33.68 / 31.91 |
| Cave pool | Locked | Locked | 35.74 / 33.43 · 39.13 / 36.56 |
| Canyon seep | Locked | Locked | 42.60 / 40.51 · 37.54 / 35.52 |
| Ice hole | Locked | Locked | 47.18 / 43.68 · 41.29 / 38.38 |
| Drill well | Locked | Locked | 34.22 / 31.62 · 40.38 / 37.30 |
| Frost Flats ice hole | Locked | Locked | Locked |
| Warm vent pool | Locked | Locked | Locked |
| Hot basalt pool | Locked | Locked | Locked |
