# RAID: Shadow Legends, mechanics and numbers (design reference)

What this is: how RAID: Shadow Legends (Plarium, 2019) works, system by system, with its real numbers, so that we can build an
original idle gacha RPG for the menu bar that plays like it. Names, art and lore stay ours; only the systems are the model.
Feeds `docs/design/3.0.md`.

Researched 2026-12-10 on the web (Plarium's site, forum guides and patch notes, HellHades, ayumilove, DeadwoodJedi, InTeleria,
Gamer Empire, OneChilledGamer, BlueStacks, gestal.gg, gacha.gg, alucare). The fandom wiki, Reddit and Plarium's help center would
not load, so Reddit opinion comes through articles that quote it.

Confidence: a plain number was seen on at least one fetched page and agrees with a second source. **(?)** marks a number seen on one
source only, a conflict between sources, or a community fit with no official text. Plarium never publishes formulas: every formula
here is a community model. Many guides date from 2020 to 2024; Plarium retunes often.

---

## 1. Champions

### 1.1 The eight stats

| Stat | What it does | Default on almost every champion | Seen |
|---|---|---|---|
| HP | Health | by rarity and role | 8,595 (Common) to 27,000 (Legendary HP role) |
| ATK | Main damage scaler ("3.5 x ATK") | by rarity and role | 485 to 1,674 |
| DEF | Damage mitigation; some skills scale on it | by rarity and role | 650 to 1,600 |
| SPD | Fills the turn meter (3.1) | by role | 87 to 115 base; geared endgame 170 to 300+ |
| C.RATE | Crit chance | 15% (all 21 champions checked) | useful up to 100% |
| C.DMG | Crit bonus damage | 50% | 57% Rare attackers, 60% Epic attackers, 63% some Legendary/Mythical |
| RES | Resists debuffs (against ACC) | 30 | 40 to 50 on some defenders and supports |
| ACC | Lands debuffs (against RES) | 0 | 10 to 15 on a few supports |

ACC and RES are flat numbers, not percentages. Champions appear to be built from rarity + role templates, then tweaked: two Rare
Magic attackers of different factions (Kael, Galek) share the exact line 13,710 HP / 1,200 ATK / 914 DEF / 103 SPD.

### 1.2 Real base stats (6 stars, level 60, fully ascended, no gear)

| Champion | Rarity | Role | Aff. | HP | ATK | DEF | SPD | C.DMG | RES | ACC |
|---|---|---|---|---|---|---|---|---|---|---|
| Bandit | Common | Attack | Spirit | 8,595 | 980 | 650 | 98 | 50% | 30 | 0 |
| Warboy | Common | Defense | Magic | 13,215 | 584 | 738 | 91 | 50% | 30 | 0 |
| Archer | Uncommon | Attack | Magic | 13,050 | 1,156 | 727 | 97 | 50% | 30 | 0 |
| Armiger | Uncommon | Defense | Spirit | 15,195 | 793 | 947 | 92 | 50% | 30 | 0 |
| Kael | Rare | Attack | Magic | 13,710 | 1,200 | 914 | 103 | 57% | 30 | 0 |
| Coldheart | Rare | Attack | Void | 13,710 | 1,376 | 738 | 94 | 57% | 30 | 0 |
| Grinner | Rare | Support | Force | 14,370 | 936 | 1,134 | 110 | 50% | 30 | 0 |
| Royal Guard | Epic | Attack | Magic | 15,030 | 1,531 | 771 | 93 | 60% | 30 | 0 |
| Tayrel | Epic | Defense | Magic | 16,185 | 881 | 1,343 | 95 | 50% | 45 | 0 |
| Stag Knight | Epic | Support | Spirit | 20,970 | 859 | 1,046 | 107 | 50% | 30 | 0 |
| Ninja | Legendary | Attack | Magic | 16,845 | 1,509 | 947 | 100 | 63% | 30 | 10 |
| Valkyrie | Legendary | Defense | Spirit | 17,835 | 793 | 1,597 | 104 | 50% | 50 | 0 |
| Sir Nicholas | Legendary | HP | Void | 22,800 | 936 | 1,123 | 105 | 50% | 50 | 0 |
| Arbiter | Legendary | Support | Void | 21,135 | 1,068 | 1,101 | 110 | 50% | 30 | 10 |
| Siegfrund | Mythical | Attack (base form) | Magic | 16,350 | 1,663 | 1,101 | 110 | 63% | 30 | 0 |

All have C.RATE 15%. Sources: official champion pages (raidshadowlegends.com/champions/...) and InTeleria; a 2025 Plarium blog tier
list disagrees on several lines and was used for ranges only.

### 1.3 Ranges by rarity and role (6 stars, level 60, no gear)

| Rarity | Attack | Defense | HP | Support |
|---|---|---|---|---|
| Common | HP 8.6k, ATK 980, DEF 650 | HP 13.2k, ATK 580, DEF 740 | rare | rare |
| Uncommon | HP 13k, ATK 1,150, DEF 730 | HP 15.2k, ATK 790, DEF 950 | | |
| Rare | HP 13.7k to 14.7k, ATK 1,200 to 1,380, DEF 730 to 910, SPD 94 to 103 | | | HP 14.4k, ATK 940, DEF 1,130, SPD 110 |
| Epic | HP 12.4k to 15.5k, ATK 1,340 to 1,550, DEF 770 to 1,130 | HP 16k to 19k, ATK 680 to 880, DEF 1,190 to 1,450 | HP 20.5k to 23.5k, ATK 680 to 960 | HP 16k to 21k, SPD 89 to 111 |
| Legendary | HP 12k to 19.8k, ATK 1,400 to 1,670, DEF 690 to 1,270 | HP 17.8k to 20.6k, DEF 1,270 to 1,600 | HP 22k to 27k, DEF 960 to 1,530 | HP 16.7k to 22.6k, SPD 99 to 115 |
| Mythical | one sample: HP 16.4k, ATK 1,660, DEF 1,100, SPD 110 | | | |

Reading: the role decides which of HP, ATK, DEF is high (HP role about 1.5x the HP of an attacker; Defense role about 1.5x the DEF);
rarity scales the whole budget. The big jump is Common to Uncommon (+50% HP); from Rare upward each step adds only 5 to 15% base
stats, and Epic and Legendary overlap. **Rarity's real power is elsewhere**: more and better skills, auras, cooldown books, then
empowerment (+40% HP/ATK/DEF, 2.4) and awakening/blessings (2.8, 2.9) that only high rarities get. Supports are the fastest (108 to
115 base for top Legendary supports).

### 1.4 Roles

| Role ("type" in game) | Profile | Typical kit |
|---|---|---|
| Attack | High ATK, low HP/DEF, often extra C.DMG | nukes, multi-hits, Decrease DEF, Weaken |
| Defense | High DEF; some skills scale on DEF | debuffs and control (Decrease ATK, Stun, Freeze, TM reduction) |
| HP | Very high HP; some skills scale on HP | Taunt, Ally Protection, heals, Shields |
| Support | Balanced, fastest | heals, buffs, cleanses, TM boosts, revives, Increase SPD |

### 1.5 Rarities

| Rarity | Border | Rank at summon | Skills | Champions (2026-12-05) |
|---|---|---|---|---|
| Common | grey | 1 star | 1 active (cannot ascend) | 19 |
| Uncommon | green | 2 stars | 2 actives | 72 |
| Rare | blue | 3 stars | 3, sometimes an aura | 230 |
| Epic | purple | 4 stars | 3, often a passive and/or an aura | 298 |
| Legendary | gold | 5 stars | 3 to 4 + aura | 401 |
| Mythical | red | 6 stars | two forms, each 4 to 5 skills + aura (2.11) | 35 |
| Total | | | | 1,055 |

Counts: ayumilove, 2026-12-05 (HellHades, May 2025: "over 926"). Every champion can reach 6 stars level 60 whatever its rarity;
rarity sets the base stats, the kit and how much fodder it costs to get there. Each update usually adds a Mythical, a Void
Legendary, a standard Legendary, a fusion and a cheap "unity" champion.

### 1.6 Affinities

Triangle: **Magic beats Spirit, Spirit beats Force, Force beats Magic.** Void has no advantage and no weakness; same against same is
neutral. In game colors: Magic blue, Spirit green, Force red, Void purple (each with its own icon).

| Matchup | Effect | Confidence |
|---|---|---|
| Strong (attacker has the edge) | +15% C.RATE | confirmed |
| Strong | non-crit hits may become Strong Hits: +30% damage | +30% confirmed; chance 30% (HellHades 2026, InTeleria, alucare) or 50% (HellHades 2020) (?) |
| Weak (attacker at a disadvantage) | 35% chance of a Weak Hit: -30% damage, cannot crit, and the hit's debuffs are not placed whatever the ACC | confirmed (incl. a 1,000-battle test) |
| Weak | an extra flat -20% damage on all hits, listed by HellHades and BlueStacks | (?) never tested |
| Weak, -15% C.RATE | claimed by old guides, refuted by alucare and InTeleria | likely false |
| Void vs anything | neutral | confirmed |

Debuffs placed without an attack are not subject to Weak Hits. Bosses use the same rules. The Enfeeble debuff forces all of a target's
hits to be Weak Hits. Design effect: an off-affinity champion still works for damage but becomes unreliable for debuffs, which is
what makes rotating affinity content (keeps, Iron Twins, Clan Boss after 50%) demand a deep roster.

### 1.7 Factions (16) in four alliances

| Alliance | Factions (champions, 2026-12-05) | Total |
|---|---|---|
| Telerians | Banner Lords 85, High Elves 60, The Sacred Order 93, Barbarians 79 | 317 |
| Gaellen Pact | Ogryn Tribes 66, Lizardmen 59, Skinwalkers 59, Orcs 65 | 249 |
| The Corrupted | Demonspawn 64, Undead Hordes 73, Dark Elves 70, Knights Revenant 72 | 279 |
| Nyresan Union | Dwarves 68, Shadowkin 60, Sylvan Watchers 59, Argonites 23 | 210 |

Faction matters for: Faction Wars (one crypt per faction, faction-only teams, 5.7), faction-locked Banners/Rings/Amulets (4.1),
faction auras ("+X% in Faction Crypts"), Faction Guardians (2.10), and some event or Cursed City team rules. Alliances matter for a
few champion skills and auras and some event rules; they are mostly lore grouping. Argonites, the newest faction, has no crypt in
Faction Wars as far as sources show (?).

Sources: https://raidshadowlegends.com/champions/ ; https://www.inteleria.com/champion-list/ ; https://ayumilove.net/raid-shadow-legends-list-of-champions-by-rarity/ ;
https://ayumilove.net/raid-shadow-legends-list-of-champions-by-faction/ ; https://hellhades.com/how-affinity-works-in-raid-shadow-legends/ ;
https://hellhades.com/guide-to-affinity-raid-shadow-legends/ ; https://www.inteleria.com/raid-shadow-legends-affinity-guide/ ;
https://www.alucare.fr/en/wiki/guide-raid-shadow-legend/5-things-about-raid-shadow-legends-affinity/ ; https://hellhades.com/how-much-does-it-cost-to-collect-every-champion-in-raid/

---

## 2. Progression

Order of power, from cheapest to deepest: level, rank (stars), skill books, ascension, masteries, gear (section 4), empowerment,
awakening and blessing, account-wide bonuses (Great Hall, Faction Guardians).

### 2.1 Levels and XP

| Rank | Max level | XP from level 1 to max | Rank-up silver (to next rank) |
|---|---|---|---|
| 1 star | 10 | 22,761 (?) | 1,500 |
| 2 stars | 20 | 81,326 (?) | 4,000 |
| 3 stars | 30 | 200,681 (?) | 9,600 |
| 4 stars | 40 | 449,082 (?) | 22,400 |
| 5 stars | 50 | 963,806 | 35,200 |
| 6 stars | 60 | 2,010,669 | max |

- Max level = 10 x rank. Rank-up resets the champion to level 1 of the new rank. XP per rank roughly doubles (x2.1 to x3.6). A
  5-star Legendary to 6-star level 60 costs about 2.97M XP.
- Campaign XP is split between the 4 team slots (25% each; a max-level champion takes none and the rest is shared). Per champion per
  run: Normal 12-6 1,834; Hard 12-6 2,950; Brutal 12-3 4,326; Brutal 12-6 4,400; Nightmare 12-x 9,604 (?).
- XP multipliers: XP Boost item x2, RAID Card subscription +20% (multiplicative), Battle Pass level 100 +50% (?).
- Tavern feeding: eaten champion gives its base XP plus what it earned (a level 1 one-star gives 1,600 XP for 900 silver (?)).
  XP Brews per affinity (matching affinity x1.5), about 19,000 to 21,000 XP each (?). XP Barrel: sets a champion to its rank's max
  level. Feast: from max level of any rank straight to rank 6 level 1.
- Sparring Pit: up to 5 slots that give passive XP per hour (about 2,000 to 4,500 XP/h by slot level (?)), collected by hand: the
  only real idle XP in the game.

### 2.2 Ranking up (the fodder pyramid)

- The champion must be at its rank's max level. It eats **N champions of the same rank N**: 1 one-star to reach 2 stars, 2 two-stars
  for 3, 3 three-stars for 4, 4 four-stars for 5, 5 five-stars for 6. Fodder level does not matter. "Chickens" (dedicated fodder of
  1 to 5 stars, from offers, events, tournaments, the Tag Team Bazaar, the Clan Shop) count as champions of their rank.
- Pyramid for one 6-star from a 5-star with 3-star food: 5 five-stars, made from 25 four-stars (5 levelled + 20 at level 1), made from
  100 three-stars (25 levelled + 75 at level 1). From 1-star food: 720 one-stars; from 2-star food: 360.
- Silver to rank a champion from 1 to 6 stars: 72,700.
- This is RAID's main "food" loop: one AoE farmer carries 3 food champions in Brutal 12-3 on repeat (5.1), food is ranked up into
  higher food, and the summoned Commons/Uncommons are what gets eaten. Since 2024 an "Instant Rank Up" button picks fodder by rules.

### 2.3 Ascension (rank-bound, with affinity potions)

- One ascension per rank: ascension level never exceeds the rank; 6 at most. Commons cannot ascend.
- Cost: potions of the champion's affinity plus neutral Arcane potions, in Lesser, Greater, Superior grades, farmed in the Potion
  Keeps (5.4). Mixer: 10 Lesser + 20,000 silver = 1 Greater; 10 Greater + 100,000 silver = 1 Superior.

| Step | Uncommon | Rare | Epic | Legendary | Mythical |
|---|---|---|---|---|---|
| 0 to 1 | 2 L / 2 L | 4 L / 2 L | 4 G / 3 G | 1 S / 5 G | 3 S / 2 S |
| 1 to 2 | 2 L / 2 L | 6 L / 3 L | 7 G / 5 G | 2 S / 2 S | 4 S / 3 S |
| 2 to 3 | 3 L / 2 L | 2 G / 1 G | 9 G / 7 G | 3 S / 2 S | 5 S / 4 S |
| 3 to 4 | 3 L / 3 L | 2 G / 2 G | 3 S / 1 S | 4 S / 3 S | 6 S / 5 S |
| 4 to 5 | 5 L / 3 L | 5 G / 3 G | 3 S / 2 S | 5 S / 4 S | 7 S / 6 S |
| 5 to 6 | 5 L / 3 L | 6 G / 4 G | 4 S / 2 S | 6 S / 5 S (or 4 S) (?) | 8 S / 7 S |

(Affinity potions / Arcane potions; L Lesser, G Greater, S Superior.)

What it gives: higher base stats each step (mostly HP, ATK, DEF; at some steps SPD, ACC or RES; exact amounts undocumented (?)).
Ascension 3 unlocks or upgrades a skill on many champions; ascension 5 opens the Amulet slot, 6 the Banner slot (Ring at rank 4).
Awakening can never exceed ascension.

### 2.4 Empowerment (duplicates of the same Epic, Legendary or Mythical)

Four levels, one duplicate each (5 copies to max). Single-copy champions (Faction Wars or Doom Tower rewards) use a designated
surrogate champion. Bonuses are on base stats.

| Level | Legendary and Mythical | Epic (?) |
|---|---|---|
| 1 | HP/ATK/DEF +10%, ACC/RES +15 | +10%, ACC/RES +10 |
| 2 | +10%, ACC/RES +10, SPD +10 | +10%, ACC/RES +10, SPD +5, C.DMG +5% |
| 3 | +10%, ACC/RES +20 | +10%, ACC/RES +10 |
| 4 | +10%, ACC/RES +10, SPD +5, C.DMG +30%, C.RATE +10% | +10%, ACC/RES +10, SPD +5, C.DMG +10%, C.RATE +5% |
| Total | +40%, +55, +15 SPD, +30% C.DMG, +10% C.RATE | +40%, +40, +10 SPD, +15% C.DMG, +5% C.RATE |

Legendary empowerment came in 2021, Epic in 2024, "Unempowerment" (1 coin a month) in Nov 2026. This is the strongest single
reason duplicates matter, and the biggest pay-to-win lever.

### 2.5 Skill books (tomes)

- Tome kinds: Rare tomes (for Common, Uncommon, Rare), Epic, Legendary, Mythical. A tome, or a duplicate of the same champion, raises
  one random unfinished skill by one level.
- Upgrades per level: damage +5% / +10% / +15%, buff or debuff chance +5% to +15%, cooldown -1, heal or shield +%.
- Lower rarities have more, smaller steps; Legendaries fewer, bigger ones and cooldown cuts. Examples: Bandit (Common) 6 levels on its
  one skill; Kael (Rare) 14 tomes for 3 skills (A1: +5% dmg, +10% chance, +5% dmg, +10% chance, +10% dmg); Arbiter (Legendary) 9
  tomes, among them A4 revive cooldown 7 to 5 with two books.
- Books are scarce for Legendaries (Clan Boss chests, events, missions), so "fully booked" is a long goal and a cooldown book is a
  real turning point.

### 2.6 Masteries

- Three trees: **Offense, Defense, Support**; 6 tiers, 22 masteries each (tier 1: 2, tiers 2 to 6: 4), 66 in all. A champion uses
  2 trees, up to 15 masteries: tier 1 one per tree, tiers 2 to 5 up to 3 per tier across both trees (2 at most in one tree), tier 6
  one in total. A tier cannot exceed the champion's rank (tier 6 needs 6 stars).
- Cost in scrolls (Minotaur's Labyrinth, 5.3):

| Tier | Scroll | Per mastery | Taken | Spent |
|---|---|---|---|---|
| 1 | Basic | 5 | 2 | 10 |
| 2 | Basic | 30 | 3 | 90 |
| 3 | Advanced | 80 | 3 | 240 |
| 4 | Advanced | 120 | 3 | 360 |
| 5 | Divine | 200 | 3 | 600 |
| 6 | Divine | 350 | 1 | 350 |
| Total | | | 15 | 100 Basic + 600 Advanced + 950 Divine |

  Scrolls are earned per champion in the team; Advanced only drop once a champion has 100 Basic, Divine once it has 600 Advanced.
  About 150 to 160 Minotaur stage-15 runs (about 2,100 to 2,240 energy) per champion, or about 800 gems (?). First reset free, then
  150 gems (?).

Tier 1 and tier 6 flat masteries: Blade Disciple +75 ATK, Deadly Precision +5% C.RATE, Tough Skin +75 DEF, Defiant +10 RES,
Steadfast +810 HP, Pinpoint Accuracy +10 ACC; Iron Skin +200 DEF, Unshakeable +50 RES, Elixir of Life +3,000 HP, Eagle-Eye +50 ACC.

Notable masteries:

| Mastery | Tree, tier | Effect |
|---|---|---|
| Warmaster | Offense 6 | 60% chance, once per skill, of bonus damage = 10% of target MAX HP (4% vs bosses) |
| Giant Slayer | Offense 6 | 30% chance per hit of bonus damage = 7.5% of target MAX HP (3% vs bosses) |
| Helmsmasher | Offense 6 | 50% chance to ignore 25% of target DEF |
| Flawless Execution | Offense 6 | +20% C.DMG |
| Keen Strike | Offense 2 | +10% C.DMG |
| Single Out | Offense 3 | +8% damage vs targets under 40% HP |
| Bring It Down | Offense 4 | +6% damage vs targets with more MAX HP |
| Methodical | Offense 5 | A1 damage +2% per use in a battle, max +10% |
| Kill Streak | Offense 5 | +6% damage per kill in Arena (+3% elsewhere), max +12% |
| Wisdom of Battle | Defense 3 | 30% chance of Block Debuffs 1 turn when a Stun/Sleep/Fear/Freeze/Petrification expires |
| Delay Death | Defense 4 | -0.75% damage taken from an enemy per hit it lands, max -6% |
| Stubbornness | Defense 4 | +10 RES per debuff on self, max +30 |
| Retribution | Defense 5 | 50% chance to counter after losing 25%+ HP to one skill |
| Deterrence | Defense 5 | 20% chance to counter an enemy that crowd-controls an ally |
| Arcane Celerity | Support 3 | 30% chance of +10% TM when one of this champion's debuffs expires or is removed |
| Lore of Steel | Support 4 | basic set stat bonuses +15% (Speed set 12% becomes 13.8%) |
| Cycle of Magic | Support 4 | 5% chance each turn start to cut a random cooldown by 1 |
| Master Hexer | Support 5 | 30% chance to extend each placed debuff by 1 turn (not hard CC) |

### 2.7 Great Hall (account-wide, by affinity, paid in Arena medals)

Six stats (HP, ATK, DEF, C.DMG, RES, ACC) x four affinities = 24 tracks of 10 levels; each boosts every champion of that affinity
in every mode, on base stats. Opens at account level 6.

| Level | HP/ATK/DEF | C.DMG | RES/ACC | Cost |
|---|---|---|---|---|
| 1 | +2% | +2% | +5 | 50 Bronze |
| 2 | +3% | +4% | +10 | 150 Bronze |
| 3 | +4% | +6% | +15 | 300 Bronze |
| 4 | +6% | +8% | +20 | 400 Silver |
| 5 | +8% | +10% | +30 | 500 Silver |
| 6 | +10% | +12% | +40 | 600 Silver |
| 7 | +12% | +15% | +50 | 700 Gold |
| 8 | +14% | +18% | +60 | 800 Gold |
| 9 | +17% | +21% | +70 | 900 Gold |
| 10 | +20% | +25% | +80 | 1,000 Gold |

1 Gold = 2 Silver = 4 Bronze medal. One track = 500 Bronze + 1,500 Silver + 3,400 Gold; the full hall = 12,000 Bronze + 36,000
Silver + 81,600 Gold. A 2020 forum calculation at 5 wins a day gave 71 years: a bottomless sink by design. A second tab, Area
Bonuses (account level 50, paid with Live Arena crests), adds per-location stats (incl. Ignore DEF 2% to 20%) for keeps, gear
dungeons, Clan Boss and Hydra.

### 2.8 Awakening (since 2022)

- Rare, Epic, Legendary and Mythical champions. Awakening 1 to 6, never above ascension. Material: Souls of that exact champion.
  A Perfect Soul of N stars sets awakening to N at once; Split Souls add one level at a time.
- Souls come from Soulstones (Mortal, Immortal, Eternal) summoned with Soul Coins, and from the Soul Merchant (Split Souls for Soul
  Essence, restocks twice a day). Coins and Essence drop in Iron Twins Fortress (5.5). A 9-champion wishlist (3 Rare, 3 Epic, 3
  Legendary) raises the odds x8.
- Gives: the right to a Blessing and its level, and since 2024 flat stats by awakening level (2.9).

### 2.9 Blessings

- One per champion, chosen free at awakening 1; first swap free, then gems. Rare champions take Rare blessings, Epic Rare or Epic,
  Legendary any. Five "divinities" (Light, Dark, War, Chaos, Harmony) x 6 blessings (2 Rare, 2 Epic, 2 Legendary) = 30.
- Each blessing is a passive that scales with awakening level: for example Polymorph 5% (level 1) to 20% (level 6) chance to turn a
  target into a sheep; Cruelty -1% DEF per hit (max 10%) up to -4% per hit (max 40%); Survival Instinct +5% to +10% TM.
- Flat stats granted by awakening level since 2024 (?) (single garbled source):

| Awakening | Rare | Epic | Legendary | Mythical |
|---|---|---|---|---|
| 1 | HP +2,250 | HP +4,500 | HP +7,500 | HP +10,500 |
| 2 | ATK +450 | ATK +600 | ATK +750 | ATK +900 |
| 3 | DEF +300 | DEF +450 | DEF +600 | DEF +750 |
| 4 | HP +1,000, C.DMG +23% | +1,000, +30% | +1,000, +38% | +1,000, +45% |
| 5 | RES/ACC +40 | +60 | +75 | +90 |
| 6 | SPD +7 | SPD +10 | SPD +15 | SPD +20 |

### 2.10 Faction Guardians and the Index (collection layer)

- Faction Guardians (2021): per faction, three rarity rows (Rare, Epic, Legendary) x 5 chambers x 2 slots. A chamber takes two
  copies of the same champion and boosts every champion of that faction and rarity in every battle; chambers fill in order.
  "Commissioning" a guardian deletes it and makes its bonus permanent. Chamber bonuses (?): 1 HP +10%, 2 ATK +10%, 3 RES/ACC +7
  (Rare) / +15 (Epic) / +30 (Legendary), 4 DEF +10%, 5 SPD +3 / +6 / +10.
- The Champion Index lists every champion by faction and shows how many of each faction you have unlocked; no stat bonus for
  collection milestones was found. There is no "Hall of Fame".

### 2.11 Mythical champions

Added September 2023. Summoned at 6 stars from Primal Shards. Two forms (Base and Alternate) with their own look, kit and often a
different role; a battle always starts in Base. The Metamorph skill (usually 4-turn cooldown, not reducible) switches form, grants
an extra turn and resets other cooldowns; buffs, debuffs, HP% carry over. Each form may carry its own aura. Gear and masteries are
shared; books are bought per form with Mythical tomes.

Sources: https://forum.plarium.com/en/raid-shadow-legends/673_guides-and-tutorials/594608_basic-guide-the-tavern/ ;
https://ayumilove.net/raid-shadow-legends-champion-leveling-guide/ ; https://onechilledgamer.com/raid-champion-ranking-guide ;
https://hellhades.com/raid/guide-to-champion-ascension/ ; https://gamerempire.net/raid-shadow-legends-ascension-guide/ ;
https://ayumilove.net/raid-shadow-legends-champion-empowerment-guide/ ; https://forum.plarium.com/raid-shadow-legends/843_news/42896_update-highlights-8-50 ;
https://ayumilove.net/raid-shadow-legends-champion-mastery-guide/ ; https://onechilledgamer.com/raid-shadow-legends-masteries-guide ;
https://onechilledgamer.com/raid-shadow-legends-great-hall-guide ; https://gamerempire.net/raid-shadow-legends-great-hall-guide/ ;
https://hellhades.com/raid-shadow-legends-awakening-preview-core-mechanics/ ; https://ayumilove.net/raid-shadow-legends-champion-blessings-guide/ ;
https://hellhades.com/blessing-rebalance-raid-shadow-legends/ ; https://www.alucare.fr/en/ring-de-gardien-raid-shadow-legends/ ;
https://hellhades.com/raid-update-preview-mythical-champions/

---

## 3. Battle

### 3.1 Turn meter and speed

| Rule | Value | Confidence |
|---|---|---|
| Turn meter (TM) to act | 100% | confirmed (official site, HellHades) |
| Gain per tick | **SPD x 0.07 TM points** per tick, all units on the same tick (100 SPD = 7% a tick) | (?) three community tools agree, nothing official |
| Linearity | 200 SPD fills exactly twice as fast as 100 SPD | confirmed |
| Overflow | TM can pass 100%; not shown in the UI | confirmed |
| Several units past 100% on one tick | the greatest overflow acts first | official |
| Exact tie | leftmost champion first | (?) |
| After acting | TM back to 0, overflow lost | (?) the calculators model it so |
| Battle start | everyone at 0 in all calculators; opening order = SPD + opening TM boosts | (?) |

Ticks to act with the 0.07 rule (whole ticks): SPD 90: 16; 100: 15; 120: 12; 150: 10; 170: 9; 190: 8; 200: 8; 250: 6; 300: 5.

Modifiers:
- Increase SPD +15% / +30% and Decrease SPD -15% / -30% multiply in-battle SPD (aura included); a second Increase SPD does not stack.
- Speed aura (leader only): % of **base** SPD, from battle start, kept if the leader dies.
- Increase TM ("TM boost"): flat points added at once (typical 10 to 30%; team boosts 15 to 30%). Decrease TM: flat points removed
  (15 to 30% per hit typical). Both are instant effects: Block Debuffs does not stop a TM reduction, Shield and Stone Skin do.
  TM steal moves points from target to user. Ensnare debuff cuts TM gains by 50% / 100%.
- Extra Turn: acts again at once, nobody else gains TM, cooldowns tick as for a full turn.
- Counterattacks and "ally attacks" are not turns and do not touch TM.
- Speed sets add a % of base SPD (Speed set +12%, Perception +5%; Lore of Steel mastery makes Speed 13.8%), so true SPD has decimals
  the UI rounds. This is why "speed tuning" (exact SPD windows so a team acts in a set order against a boss) is a whole sub-game.

### 3.2 Damage

Community formula (structure agreed by HellHades, gestal.gg, gacha.gg):

```
hit = Stat x SkillMult x (1 + books) x HitType x (1 + passives, masteries, sets) x (1 + Weaken) x (1 - Strengthen and other reductions)
      x DefTerm x Random
Stat     = total ATK in battle, or DEF / HP / SPD / enemy MAX HP for skills that say so
HitType  = 1 + C.DMG on a crit ; 1.30 Strong Hit ; 0.70 Weak Hit ; 1 otherwise
DefTerm  = 1 - 0.85 x (1 - exp(-DEF_eff / 1500))          (?) community fit; DEF can remove at most 85% (confirmed)
DEF_eff  = target DEF x (1 - Decrease DEF) x (1 - Ignore DEF)
Random   = 0.90 to 1.10, whole-percent steps               (?)
```

| Effective DEF | Damage taken (exp fit) |
|---|---|
| 0 | 100% |
| 500 | 76% |
| 1,000 | 59% |
| 1,500 | 46% |
| 2,000 | 37% |
| 3,000 | 27% |
| 4,000 | 21% |
| 5,000 | 18% |
| 7,500 | 16% |

Two other fits exist (DEF / (600 + DEF) on raid.guru, DEF / (DEF + 4000) on an EHP calculator) and disagree; the exp fit is the only
one that respects the 85% cap and the community advice that DEF past about 4,200 to 4,500 is wasted. Reference enemy DEF used by
HellHades: Clan Boss 1,520, Arena 4,000, Hydra 6,259; reference enemy HP 100k (low) to 250k (high content).

- Skill multipliers: A1 single target about 3 to 3.5 x ATK (often 2 hits of 1.8); A2/A3 AoE about 2.2 to 4.65 x ATK; multi-hit
  skills 4 x 1.5; nukers 6 to 7.7 x ATK. Damage books add +5% or +10% each (Kael A1 +20% when maxed).
- Crit: base C.RATE 15%, C.DMG 50% (some attackers 57 to 63%). A crit deals 100% + C.DMG. C.RATE matters up to 100%; a geared
  endgame damage dealer sits at 100% C.RATE and about 200% C.DMG.
- Ignore DEF: from skills, Savage set (25%), Helmsmasher (50% chance of 25%), Shatter buff (+7.5 / +15%); countered by Fortify.
- Bombs: damage when the countdown ends, from the caster's ATK, cannot crit, ignore DEF.
- Bosses cap "% of MAX HP" damage (often at 10% of boss HP per hit; Warmaster 4%, Giant Slayer 3% vs bosses) so cheap tricks do not
  scale against them.

### 3.3 Affinity in battle

See 1.6. Per hit: a strong attacker rolls crit at C.RATE + 15%, and a non-crit may become a Strong Hit (+30%, chance 30% or 50% (?));
a weak attacker has 35% Weak Hits (-30%, no crit, no debuffs from that hit).

### 3.4 Accuracy against resistance

ACC and RES are flat. Champion base RES is usually 30, ACC 0; gear, sets, auras and Great Hall add 100 to 400. Landing chance as a
function of d = ACC - RES (gestal.gg model (?), reproduces its own published example):

```
d > -30 : P = 0.97 - 0.27 x exp(-6 x (d/100 + 0.3))
d <= -30: P = 0.03 + 0.67 x exp( 3 x (d/100 + 0.3))
```

| ACC - RES | -200 | -100 | -50 | -30 | -10 | 0 | +20 | +50 | +100 |
|---|---|---|---|---|---|---|---|---|---|
| Lands | 3% | 11% | 40% | 70% | 89% | 92.5% | 96% | 97% | 97% |

- Floor 3% and ceiling 97% are confirmed by players (a 0 ACC unit still lands 3% on 1,000 RES; 800 ACC still fails 3% on 100 RES).
  Rule of thumb: ACC = enemy RES + 25.
- The skill's own "X% chance" rolls first, then ACC against RES (so about X% x P) (?).
- No ACC check: buffs, heals, TM boosts on allies, Block Revive, effects written "cannot be resisted". Weak Hits never place debuffs.
- Content scales by RES: Faction Wars stage 21 asks for about +300 RES over enemies; Iron Twins stage 13 enemies have 505 RES.

### 3.5 Skills, cooldowns, auras

- **A1**: no cooldown; also used by counterattacks and ally attacks; the only skill allowed under Provoke or Block Active Skills.
- **A2, A3, A4**: actives with cooldowns, typically A2 3 to 4 turns, A3 4 to 5, revive or ultimate up to 7. Books can cut a cooldown
  by 1 (Arbiter's revive 7 to 5).
- Cooldowns tick on the owner's turns. Stun, Freeze, Sleep skip the turn, so cooldowns do not tick; under Block Active Skills they
  do. Extra turns tick them. "Increase Skill Cooldown" and "Decrease Skill Cooldown" (usually 1) exist as effects.
- **Passives**: always on unless Block Passive Skills.
- **Leader skill (aura)**: only the champion in slot 1. ATK, DEF, HP, SPD auras are % of base stat; ACC and RES flat; C.RATE flat %.
  Each aura has a location: All Battles, Arena, Dungeons, Campaign, Faction Crypts, Doom Tower (Clan Boss, Hydra and Siege take only
  All Battles auras).

| Aura | Values seen |
|---|---|
| SPD | All Battles 15 to 20%; Dungeons 16%; Faction 16 to 20%; Arena 20 to 30% |
| ATK | All Battles 22 to 33%; Arena 33%; Dungeons 30 to 33%; Doom Tower 25 to 43% |
| DEF | All Battles 17 to 25%; Arena 27 to 33%; Dungeons 21 to 40% |
| HP | All Battles 15 to 30% |
| ACC (flat) | All Battles 40 to 60; Dungeons 80 |
| RES (flat) | All Battles 30 to 80; Arena 90 to 100 |
| C.RATE | All Battles 25% |

### 3.6 Waves (rounds)

Campaign stages and most dungeons are 3 rounds (two waves of minions, then the boss); Arena and Clan Boss are 1. Between rounds:
buffs and debuffs clear, cooldowns drop by 1, champions heal "a little" (official, no value); whether TM carries over is not stated.
"Opener" skills fire on each champion's first turn of a round. Teams: 4 (Campaign, Classic Arena), 5 (dungeons, Faction Wars, Clan Boss,
Doom Tower, Chimera), 6 (Hydra).

### 3.7 Auto battle and its AI

- Every PvE mode has Auto. Since 2021 each skill takes an instruction: Default, Don't Use, 1st / 2nd / 3rd Choice, plus one Opener
  per champion. 1st Choice is used whenever ready; Don't Use never on auto. Saved per team, applied in Multi-Battle too.
- The player can tap an enemy during auto and the whole team focuses it.
- Default targeting is not documented; players observe it prefers affinity-favoured targets, enemies it can kill (about 15% HP or
  less), then debuff and control skills, otherwise the strongest skill on the lowest-HP enemy (?).
- Enemy AI example, the Clan Boss stun (?): a champion it can surely kill, then the affinity weak to it, avoiding counterattackers and
  then Block Damage holders, then lowest HP %, then lowest slot.
- Arena defense teams are played by this same AI, which is why defense teams lean on passives, counters and "on enemy turn" effects.

### 3.8 Buffs

Values from a Plarium admin list (Aug 2024) cross-checked with ayumilove, HellHades, gacha.gg. Two numbers = the two strengths.

| Buff | Value | Effect and notes |
|---|---|---|
| Increase ATK | +25% / +50% | multiplies battle ATK |
| Increase DEF | +30% / +60% | multiplies battle DEF |
| Increase SPD | +15% / +30% | multiplies battle SPD; does not stack |
| Increase C.RATE | +15% / +30% | additive |
| Increase C.DMG | +15% / +30% | additive (one guide: 25%) (?) |
| Increase ACC / RES | +25% / +50% | multiplies the stat |
| Continuous Heal | 7.5% / 15% MAX HP | at the holder's turn start; several stack |
| Strengthen | -15% / -25% damage taken | |
| Shield | per skill (usually % of caster stat) | absorbs damage; blocks TM reduction and the debuffs of absorbed hits |
| Block Damage | 100% | immune to all damage incl. Poison; cannot be extended |
| Block Debuffs | | no new debuffs; instant effects (TM reduction, cooldown increase) still land |
| Unkillable | | HP cannot fall below 1; cannot be extended |
| Counterattack | 75% damage | answers each attack with the A1; no counter to a counter |
| Ally Protection | 25% / 50% | the caster takes that share of direct damage aimed at the holder, with its own DEF |
| Reflect Damage | 15% / 30% | attacker takes that share back |
| Revive on Death | 30% HP, 0% TM | stopped by Block Revive |
| Veil / Perfect Veil | -7.5% / -15% AoE damage | untargetable by single-target skills; Veil breaks when attacking |
| Taunt | | enemies must target the holder with single-target skills |
| Intercept | stacks | each stack blocks one crowd-control debuff |
| Stone Skin | DEF up + extra HP | removes and blocks debuffs (not Bomb, HP Burn), immune to TM reduction |
| Poison Cloud | | blocks Poison damage |
| Fortify / Shatter | -15 / -25% enemy Ignore DEF ; +7.5 / +15% own Ignore DEF | |
| Fervor | +10% damage dealt, -10% taken | |
| Stacking buffs | Bone Armor (3), Lightning Orb (3), Total Guard, Immutable, Stormcall (5) | each stack blocks or adds one thing |

### 3.9 Debuffs

| Debuff | Value | Effect and notes |
|---|---|---|
| Decrease ATK | -25% / -50% | only ATK-scaling damage |
| Decrease DEF | -30% / -60% | the core damage enabler |
| Decrease SPD | -15% / -30% | |
| Decrease ACC / RES | -25% / -50% | |
| Decrease C.RATE | -15% / -30% | can zero a 15% boss |
| Decrease C.DMG | -15% / -25% | (one guide: 30%) (?) |
| Weaken | +15% / +25% damage taken | flat multiplier |
| Poison | 2.5% / 5% MAX HP | at the holder's turn start; many stack; bosses cap each tick (Clan Boss top tiers 50,000) |
| Poison Sensitivity | +25% / +50% Poison damage | |
| HP Burn | 3% MAX HP | the holder and all its allies take 3% of their own MAX HP; one per target |
| Bomb | per skill | countdown, then damage that ignores DEF and cannot crit |
| Stun | | skips turns; cooldowns do not tick |
| Freeze | | skips turns; target takes 75% of damage as written (?) |
| Sleep | | skips turns; broken by damage |
| Provoke | | forced to use the A1 on the provoker |
| Fear / True Fear | 50% | each skill use may fail; True Fear also puts the skill on cooldown |
| Block Buffs | | no buffs; instant heals and TM boosts still work |
| Block Active / Passive Skills | | A1 only / passives off |
| Block Revive | | no ACC check |
| Heal Reduction | -50% / -100% healing received | |
| Leech | 18% | attackers heal 18% of damage dealt to the holder |
| Hex | 2% (AoE) / 10% (single) | holder takes that share of damage dealt to its allies, ignoring DEF |
| Necrosis | 5% MAX HP per stack | a stack per enemy death |
| Petrification | 40% damage taken, Bomb +300% | skips turn, blocks buffs |
| Sheep (Polymorph) | | only a weak attack; returns at 50% HP |
| Ensnare | -50% / -100% TM gains | |
| Enfeeble | | all the holder's hits are Weak Hits |
| Others | Fatigue, Berserk, Infest, Siphon, Pain Link, Smite, Seal | added through the years for new bosses |

Rules and limits:
- Durations count down at the end of the holder's turn; damage over time and Continuous Heal fire at its start.
- Hard control (Stun, Freeze, Sleep, Provoke, Fear, Petrification, Sheep) cannot be extended or spread; Block Damage, Unkillable,
  Revive on Death, Taunt cannot be extended.
- Same stat buff twice does not stack; Poisons and heals over time stack. 10 debuffs at most is confirmed on the Clan Boss; a universal
  10 buffs / 10 debuffs cap is likely but not confirmed (?).
- Protected effects (yellow border) cannot be removed unless a skill says so. Stolen buffs keep their duration.
- Bosses: immune to hard control and TM reduction (Clan Boss also to Decrease SPD), caps on Poison, HP Burn and MAX HP damage, and
  "Almighty" passives at the top stages. Clan Boss damage ramps from turn 10, faster from 20, and from turn 50 it ignores Block Damage
  and Unkillable: the classic "Unkillable team" survives exactly to turn 50.

Sources: https://hellhades.com/how-turn-meter-works-in-raid-shadow-legends/ ; https://hellhades.com/how-speed-works-in-raid-shadow-legends/ ;
https://www.gacha.gg/raid-shadow-legends/mechanics ; https://minislop.studio/en/raid-sl/clan-boss ; https://raidshadowlegends.com/?p=61 ;
https://hellhades.com/how-your-damage-is-actually-calculated-in-raid-shadow-legends/ ; https://hellhades.com/how-damage-is-graded/ ;
https://gestal.gg/raid/calculators ; https://raid.guru/en/guide/damage-formula ; https://forum.plarium.com/raid-shadow-legends/674_game-discussion/1605789_accuracy-vs-resistance/ ;
https://hellhades.com/raid-digest-buff-debuff-rules-relic-accuracy/ ; https://hellhades.com/raid-shadow-legends-patch-4-30/ ;
https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594642_saved-teams---skill-instructions ; https://hellhades.com/raid/auras/ ;
https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/1700953_list-of-buffs-and-debuffs ; https://ayumilove.net/raid-shadow-legends-buffs-debuffs-guide/ ;
https://hellhades.com/raid/buffs/ ; https://hellhades.com/raid/debuffs/ ; https://hellhades.com/ultimate-clan-boss-guide-everything-you-need-to-know/

---

## 4. Gear (artifacts and accessories)

### 4.1 Slots and main stats

Six artifacts and three accessories per champion.

| Slot | Main stat | Unlock |
|---|---|---|
| Weapon | flat ATK only (substats never DEF) | always |
| Helmet | flat HP only | always |
| Shield | flat DEF only (substats never ATK) | always |
| Gauntlets | HP, HP%, ATK, ATK%, DEF, DEF%, **C.RATE, C.DMG** | always |
| Chestplate | HP, HP%, ATK, ATK%, DEF, DEF%, **ACC, RES** | always |
| Boots | HP, HP%, ATK, ATK%, DEF, DEF%, **SPD** | always |
| Ring | flat HP, ATK, DEF | champion rank 4 |
| Amulet | flat HP, ATK, DEF, C.DMG | rank 5 (and ascension 5) |
| Banner | flat HP, ATK, DEF, ACC, RES | rank 6 (and ascension 6) |

Accessories carry a faction and only fit champions of that faction. A substat never repeats the main stat. Substat pool: HP, HP%,
ATK, ATK%, DEF, DEF%, SPD, C.RATE, C.DMG, ACC, RES (minus forbidden ones per slot; rings roll only HP/ATK/DEF and their %).

### 4.2 Rarity, stars and substats

Two independent axes. **Stars (rank) 1 to 6** set the size of the main stat and of substat rolls. **Rarity** sets how many substats
start open. Neither changes later. Max level +16; every level raises the main stat; only the milestones +4, +8, +12, +16 touch
substats: each opens a new line (until 4 lines) or boosts a random existing line.

| Rarity | Lines at +0 | +4 | +8 | +12 | +16 | Substat rolls in all |
|---|---|---|---|---|---|---|
| Common | 0 | opens 1 | opens 2 | opens 3 | opens 4 | 4 |
| Uncommon | 1 | opens 2 | opens 3 | opens 4 | boost | 5 |
| Rare | 2 | opens 3 | opens 4 | boost | boost | 6 |
| Epic | 3 | opens 4 | boost | boost | boost | 7 |
| Legendary | 4 | boost | boost | boost | boost | 8 |
| Mythical (Hydra, 2021) | 4, one pre-boosted | boost | boost | boost | boost | 9 |

Substat roll sizes (HellHades (?), assumed the same for boosts):

| Substat | 5-star roll | 6-star roll |
|---|---|---|
| SPD | 4 to 5 | 5 to 6 |
| ACC, RES | 8 to 11 | 9 to 12 |
| HP%, ATK%, DEF% | 4 to 6% | 5 to 7% |
| flat HP | 135 to 450 | 200 to 565 |
| flat ATK, DEF | 12 to 23 | 15 to 30 |

So a 6-star Legendary whose four boosts all hit SPD shows about 25 to 30 SPD on one piece: the jackpot players chase. Flat ATK/DEF/HP
lines are "dead" rolls, the main reason gear gets sold.

### 4.3 Main stat at +16

| Main stat at +16 | 3 stars | 4 stars | 5 stars | 6 stars |
|---|---|---|---|---|
| HP%, ATK%, DEF% | 30% | 40% | 50% | 60% |
| SPD (boots) | | 35 | 40 | 45 |
| C.RATE (gauntlets) | | | 50% | 60% |
| C.DMG (gauntlets) | | | 65% | 80% |
| ACC, RES (chest, banner) | | | 78 (?) | 96 (?) |
| C.DMG (amulet) | | | 33% (?) | 40% (?) |

At +0 a % main stat is about a seventh of its +16 value. Flat main values (weapon ATK, helmet HP) were not found in text (?).

### 4.4 Upgrading (the silver sink and the gamble)

- Each attempt costs silver; a failure keeps the level and loses the silver. Success falls with level; rarity and stars do not change
  the odds (?), but cost rises with level and stars.
- Bands (OneChilledGamer): +1 to +4 certain, +5 to +7 high, +8 to +10 medium, +11 to +13 low, +14 to +16 minimal. Community-tracked
  samples (?): 4 to 5 about 77 to 90%, 7 to 8 46%, 10 to 11 25%, 12 to 13 21%, 13 to 14 15%, 14 to 15 20%, 15 to 16 5%.
- Average silver per 5 or 6-star piece: about 50k to 100k to reach +8, 200k to 400k to +12, 1.5M to 2M to +16.
- Players' rule: take Rare to +8 then +12, Epic and Legendary to +12, judge the substats, only then push to +16. "Instant upgrade"
  (account level 40) just repeats attempts.

### 4.5 Sets

Set bonuses stack: three Life sets on six pieces = +45% HP. About 69 sets in 2026: 5 one-piece (accessory), 25 two-piece, 26
four-piece, 13 variable (1 to 9 pieces, accessories count).

Two-piece:

| Set | Bonus | Source |
|---|---|---|
| Life / Offense / Defense | +15% HP / ATK / DEF | Campaign, Ice Golem |
| Speed | +12% SPD | Campaign, Dragon |
| Critical Rate | +12% C.RATE | Campaign, Ice Golem |
| Critical Damage | +20% C.DMG | Fire Knight |
| Accuracy / Resistance | +40 ACC / +40 RES | Campaign, Dragon / Ice Golem |
| Retaliation | 15% chance to counter when hit | Ice Golem |
| Cruel | +15% ATK, ignore 5% DEF | Clan Boss only |
| Immortal | +15% HP, heal 3% MAX HP per turn | Clan Boss only |
| Divine Life / Offense / Crit Rate / Speed | the base bonus + a 15% HP self shield for 3 turns | Arena chests |
| Resilience, Perception, Fatal, Frostbite, Fortitude | +10% HP +10% DEF; +40 ACC +5% SPD; +15% ATK +5% C.RATE; Freeze counter; +10% DEF +40 RES | Forge (Faction Wars, Doom Tower materials) |
| Defiant, Righteous, Impulse, Zeal, Killstroke | +10% DEF -15% AoE taken; +10% SPD +40 RES; +12% SPD 12% cooldown cut; +20% C.DMG HP scaling; +20% C.DMG +5% SPD | Forge Pass, Live Arena, clan |

Four-piece:

| Set | Bonus | Source |
|---|---|---|
| Lifesteal | heal 30% of damage dealt | Campaign, Dragon |
| Destroy | cut target MAX HP by 40% of damage (max 8% per hit) | Campaign, Dragon |
| Fury | +10 / +25 / +50% damage as own HP falls (100-75 / 75-51 / under 50%) | Campaign, Fire Knight |
| Curing | +20% healing | Campaign, Fire Knight |
| Toxic | 75% chance of 2.5% Poison, 2 turns | Dragon |
| Frost | 20% chance to Freeze the attacker | Dragon |
| Daze | 25% chance of Sleep | Dragon |
| Avenging | 45% counter when a debuff lands on the wearer | Dragon |
| Stalwart | -30% AoE damage taken | Dragon |
| Reflex | 40% chance to cut a cooldown by 1 | Ice Golem |
| Cursed | 50% chance of Hex | Ice Golem |
| Taunting | 30% chance of Provoke | Ice Golem |
| Immunity | Block Debuffs 2 turns at round start | Fire Knight |
| Shield | allies get a Shield of 30% of wearer HP at round start | Fire Knight |
| Frenzy | +5% TM per debuff received | Fire Knight |
| Regeneration | heal 15% MAX HP each turn | Fire Knight |
| Stun | 18% chance to Stun | Fire Knight |
| Savage | ignore 25% DEF | Fire Knight |
| Relentless | 18% chance of an extra turn (repeats 45% less likely) | tournament top places |
| Untouchable, Affinitybreaker, Guardian, Bloodthirst, Lethal | Block Debuffs + 40 RES; +30% C.DMG and weak hits may crit (20 or 50% (?)); share damage + heal; +12% C.RATE lifesteal 30%; +10% C.RATE ignore 25% DEF | Doom Tower bosses (Forge) |
| Bolster, Instinct | shield + heal; +12% SPD ignore 20% DEF | Forge Pass |

Variable sets (1 to 9 pieces): odd pieces add stats, pieces 4, 6 and 9 add effects. Examples:

| Set | 1 | 2 | 3 | 4 | 6 | 9 | Source |
|---|---|---|---|---|---|---|---|
| Stone Skin | +8% HP | +40 RES | +15% DEF | Stone Skin 1 turn | Stone Skin 2 turns | Stone Skin shield 75% HP | Hydra |
| Protection | +20 RES | +15% HP | +12% SPD | 25% Protected | 50% Protected | 75%, allies +5% dmg per buff | Hydra |
| Merciless | +10% ATK | +15% C.DMG | +5% SPD | cooldown effect | +35% ignore DEF | 15% extra turn | Cursed City |
| Supersonic | +20 RES | +15% HP | +10% SPD | +2% TM per enemy buff | -30% TM reduction taken | +30% TM boosts | Cursed City |
| Swift Parry | +15% C.DMG | +8% SPD | +15% C.DMG | +10% SPD, 50% Unkillable | -15% single-target dmg | ignore 50% DEF | Arena Platinum |
| Mercurial | +20 RES | +15% HP | +8% SPD | 1 Total Guard a round | 2 Total Guard | 3 Total Guard | Grim Forest |

Others of this kind: Slayer, Feral, Pinpoint, Stonecleaver, Rebirth, Chronophage, Deflection.

Accessory sets (1 piece each, stack up to 3): Refresh (5/10/15% a skill skips its cooldown), Cleansing (8/16/24% to remove a debuff
each turn), Bloodshield (shield 5/10/15% of damage dealt), Reaction (25/50/75% to turn a crit taken into a normal hit before the first
turn), Revenge (5/10/15% counter when hit).

### 4.6 Where gear comes from

| Source | Sets |
|---|---|
| Campaign | the basics, one set per chapter: Life, Offense, Defense, Critical Rate, Accuracy, Speed, Resistance, Lifesteal, Destroy, Retaliation, Fury, Curing; capped at 5 stars below Nightmare; accessories only from chapter 12 stage 7 |
| Ice Golem's Peak | Life, Offense, Defense, Critical Rate, Resistance, Retaliation, Reflex, Cursed, Taunting |
| Dragon's Lair | Speed, Accuracy, Lifesteal, Destroy, Toxic, Frost, Daze, Avenging, Stalwart |
| Fire Knight's Castle | Critical Damage, Fury, Curing, Immunity, Shield, Frenzy, Regeneration, Stun, Savage |
| Spider's Den | accessories (rings, amulets, banners) of every faction |
| Hard mode of those dungeons | Mythical rarity pieces |
| Clan Boss | Cruel, Immortal |
| Hydra | Stone Skin, Protection, Mythical gear |
| Doom Tower | Forge materials for its 8 sets |
| Classic Arena | Divine sets; Platinum: Swift Parry, Deflection |
| Tournaments, Forge Pass, Cursed City, Grim Forest | Relentless; Pass sets; Merciless, Supersonic; Mercurial |

Drop quality in gear dungeons (?): 6 stars appear from stage 16, about 27% of drops at stage 20 and 30 to 32% at 24 to 25. One player
log at Dragon 20: Rare 67%, Epic 25%, Legendary 7.5%, Ancient shard 0.5%.

### 4.7 Glyphs

Nine kinds, one per substat (flat HP, ATK, DEF, SPD, RES, ACC, HP%, ATK%, DEF%; none for crit), 6 ranks; a glyph goes on a piece of
its rank or higher and adds a random value to a matching substat. A new glyph on the same line replaces the old bonus only if
higher. Ranges overall (?): HP 75 to 750, % stats 1 to 8%, flat ATK/DEF 4 to 40, SPD 1 to 8, ACC/RES 1 to 16. Mostly from Faction
Wars, also Doom Tower and events. They turn "almost good" gear into good gear: a late-game sink.

### 4.8 Forge, gear ascension, relics, selling

- **Forge**: craft Rare to Legendary pieces of a chosen Forge set from materials (Magisteel from Classic Arena for all; Faction Wars and
  Doom Tower materials per set). Without charms a 5/6-star craft is 75% 5-star, 25% 6-star; rarity 67.5% Rare, 25% Epic, 7.5%
  Legendary (?). Charms shift the odds (e.g. 50% 6-star, 15% Legendary) or pick the slot.
- **Gear ascension** (2022): pieces of 4 stars and +12 or more ascend as many times as their stars; the first ascension adds a random
  bonus stat, later ones raise it (about +1,224 HP on a 6-star weapon, +20% HP or +12 SPD on boots (?)). Oils from Sand Devil
  (artifacts), Extracts from Phantom Shogun (accessories); rerolls with Chaos Dust (3, 4, 5... per try).
- **Relics** (Dec 2024): a separate slot giving stats + one passive, rarities with 1 to 4 gem sockets, levels 3 per rank, ranked up by
  feeding relics; crafted in the Forge from mode-specific materials.
- **Storage and selling**: unequipped pieces sit in storage (about 2,000 slots (?)); sell value grows with stars and rarity (an Epic
  banner about 70,000 silver (?)). Multi-Battle and Quick Craft can auto-sell by rules (stars, rarity, set, main stat). Swapping gear
  between champions costs silver.

Sources: https://ayumilove.net/raid-shadow-legends-artifact-and-accessory-guide/ ; https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594614_basic-guide-artifacts-overview ;
https://onechilledgamer.com/raid-shadow-legends-artifact-guide ; https://gamerempire.net/raid-shadow-legends-artifacts-guide/ ; https://hellhades.com/zero-2-hero-step-1-the-big-cleanse/ ;
https://hellhades.com/how-to-cleanse-your-artifacts-in-raid-shadow-legends/ ; https://rsltools.fr/en/catalogue/artifacts ; https://hellhades.com/artifact-set-rebalance-raid-shadow-legends/ ;
https://forum.plarium.com/raid-shadow-legends/843_news/43605_update-highlights-11-30-0 ; https://www.inteleria.com/gear-list/ ; https://www.inteleria.com/raid-shadow-legends-artifact-enhancement-event-guide/ ;
https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/198839_guide-glyphs ; https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594628_guide-artifact-forge ;
https://gamerempire.net/raid-shadow-legends-forge-guide/ ; https://hellhades.com/artifact-and-accessory-ascension-guide/ ; https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/1714521_relics

---

## 5. Modes

Each mode owns one resource gate and one family of rewards. Energy pays for Campaign and every dungeon; special modes use their own
keys, refilled by time, by day or by week, and usually spent only on a win.

| Mode | Gate | Main reward |
|---|---|---|
| Campaign | energy 4 / 6 / 8 / 16 | XP, silver, basic sets, Mystery shards |
| Gear dungeons (Dragon, Ice Golem, Fire Knight, Spider) | energy 8 to 20 | their 9 sets each; Spider: accessories |
| Minotaur's Labyrinth | energy (14 at stage 15) | mastery scrolls |
| Potion Keeps (5) | energy | ascension potions, one affinity per weekday |
| Iron Twins Fortress | energy + 6 keys a day | soul coins and essence (awakening) |
| Sand Devil, Phantom Shogun | energy | gear ascension oils and extracts |
| Clan Boss | 1 key per 6 h, 2 stored | shards, books, Cruel/Immortal sets |
| Hydra / Chimera | 3 / 2 keys a week | Mythical sets, clan currency, Primal Quartz |
| Faction Wars | 12 keys per crypt when it opens | glyphs, Forge materials, a Legendary for 3 stars everywhere |
| Doom Tower | 10 gold + 10 silver keys a day | shards (first clears), exclusive Forge sets, champions from fragments |
| Classic Arena | 1 token per hour, 10 stored | medals (Great Hall), Magisteel, weekly chest |
| Tag Team / Live Arena | 10 tokens a day / 5 a day | Gold Bars (Bazaar) / crests, seasonal sets |
| Cursed City, Grim Forest | 8 keys a day / 30 energy of its own a day | Mythical variable sets, Mythical champions |

### 5.1 Campaign

- 12 chapters x 7 stages, replayed on 4 difficulties: Normal, Hard, Brutal, Nightmare. Stage 7 of a chapter is its boss. Each stage
  is 3 rounds. 1 to 3 stars per stage (3 = nobody died); star totals pay energy, silver, shards, gems.
- Energy per run: **Normal 4, Hard 6, Brutal 8, Nightmare 16** (a few early stages 5).
- Each chapter drops one basic set (see 4.6); stages 1 to 6 each drop a fixed slot, stage 7 a random one. Stage 3 drops
  shields, which sell best.

| Difficulty | Artifact | Mystery shard | Rare champion | Common/Uncommon champion |
|---|---|---|---|---|
| Normal | 67% | 25% | 1% | 7% |
| Hard | 70% | 22% | 1.5% | 6.5% |
| Brutal | 72% | 20% | 2% | 6% |
| Nightmare | 87% | 0% | 3% | 10% |

- XP per champion per run (4 in team): Normal 12-6 1,834; Hard 12-6 2,950; Brutal 12-3 4,326; Brutal 12-6 4,400; Nightmare 9,604 (?).
  Silver: Normal 12-3 about 5,800 a run (?); Brutal 12-7 about 11,700 (?).
- **The farm stage**: Brutal 12-3. 8 energy, near-best XP per energy (Nightmare is 11 to 15% better per energy but slower and
  riskier), enemies slow and weak, so one AoE "farmer" clears it in 6 to 10 seconds while carrying 3 food champions, and it drops
  shields. Maxing a 6-star 1 to 60 takes 457 Brutal runs (3,656 energy) or 210 Nightmare runs (3,360 energy).
- Enemy levels and gear stars per difficulty: not found (campaign gear is weaker than dungeon gear; 5 stars max below Nightmare).

### 5.2 Gear dungeons

- 25 stages each (2 waves, then the boss), plus Hard mode (2023): 10 more stages unlocked by stage 25, a "tainted" boss with new
  skills, Mythical drops. Stages 21 to 25 add "Almighty" passives (MAX HP damage capped at 10% of boss HP per hit; TM reduction 50%
  weaker on Golem and Spider).
- Energy: stage 20 = 16, stage 25 = 20, Hard 1 to 10 = 20; pattern about +2 every 4 to 5 stages (stage 3: 8, 7: 10, 11: 12, 16: 14,
  24: 18 (?)).
- Gear by stage (?): 1 to 5 3-4 stars mostly Rare; 6 to 10 4-5 stars; 11 to 15 5 stars; 16 to 19 5-6 stars; 20 to 25 6 stars Epic and
  Legendary appear.

| Dungeon | Boss mechanic (the one thing it tests) | Drops |
|---|---|---|
| Dragon's Lair | Inhale drains a champion's TM and arms an AoE stun unless enough damage is dealt; poisons, Decrease ATK; immune to SPD and TM debuffs | Speed, Accuracy, Lifesteal, Destroy, Toxic, Frost, Daze, Avenging, Stalwart |
| Ice Golem's Peak | Retaliates on the whole team at 80/60/45/30/15% HP; each living minion makes it worse; minions revive | Life, Offense, Defense, C.Rate, Resistance, Retaliation, Reflex, Cursed, Taunting |
| Fire Knight's Castle | A shield broken by a **number of hits** (5 to 12 by stage), then deny his turns with TM control | C.Damage, Fury, Curing, Immunity, Shield, Frenzy, Regeneration, Stun, Savage |
| Spider's Den | Summons spiderlings, eats them for +10% ATK each and heals: kill the adds fast | accessories (all factions); best late silver farm |

### 5.3 Minotaur's Labyrinth (masteries)

15 stages, stage 15 = 14 energy. Scrolls go to the champions in the team: Basic, then Advanced once a champion has its 100 Basic,
then Divine once it has its 600 Advanced. Stage 15 gives 24 to 32 Basic, 11 to 16 Advanced or 6 to 12 Divine per run (?), plus about
7,400 silver. About 150 to 160 runs (2,100 to 2,240 energy) to master one champion fully.

### 5.4 Potion Keeps (ascension)

| Keep | Open |
|---|---|
| Arcane (neutral potions) | every day |
| Spirit | Monday, Thursday |
| Force | Tuesday, Friday |
| Magic | Wednesday, Saturday |
| Void | Sunday |

Lesser, Greater, Superior potions of the keep's affinity; target stage 20 (Lesser leaves the pool there) (?). Bosses test one counter:
the Spirit keep boss heals 50% HP a turn (needs Heal Reduction), the Arcane one punishes unbuffed champions.

### 5.5 Iron Twins Fortress (awakening)

Unlocks at level 42 (2022). One affinity a day, 15 stages per affinity, Sunday Void with double rewards. Costs energy **and** a key:
6 keys a day (one gem refill), a loss costs energy only. Drops Soul Coins and Soul Essence (2.8). Stat checks grow from SPD 150 /
ACC 150 / RES 205 at stages 1 to 6 to SPD 250 / ACC 375 / RES 505 at 13 to 15.

### 5.6 Sand Devil's Necropolis and Phantom Shogun's Grove (gear ascension)

25 stages each. Sand Devil sleeps under a counter that each non-debuff hit lowers (16 at early stages down to 8 at 21 to 25 (?)) and
wakes with +50% TM; Phantom Shogun gains stacks from weak hits and his crits that unlock immunities at 10/20/30/40/50 (base SPD 350).
Drops: oils and extracts (4.8), Chaos Dust/Powder at stage 25.

### 5.7 Faction Wars

- One crypt per faction (14 in 2022, probably 15 today (?)), 21 stages, bosses at 7, 14, 21. **Only champions of that faction**, team
  of up to 5.
- Crypts open 24 h on a rotation (each crypt once in a 6 or 7-day cycle (?)); 12 crypt keys when a crypt opens, spent only on a win.
- Stars: 1 clear, 2 with 3+ champions and no death, 3 with 5 champions and no death. Star totals pay one-time rewards (one Sacred
  shard at 655 stars).
- Rewards: glyphs, Forge materials (Resilience, Perception sets). Final: **Lydia the Deathsiren (Legendary) for 3 stars on every
  stage of every crypt**. Hard Mode (2025): another 21 stages per crypt, about 945 stars, better glyphs, a Mythical-tier reward.
- Why it matters: stage 21 asks for about +300 RES and a full, geared 5-champion team in each faction, so every faction's champions
  keep value and the player must build wide, not only deep.

### 5.8 Doom Tower

- Level 40. Normal and Hard towers, 120 floors each; floors are 3 waves, every 10th floor a boss (12 boss floors). Rotation about
  every 30 days: new bosses, enemies and secret rooms; you climb again.
- Keys shared by both towers: **10 gold + 10 silver a day**, spent only on a win. Gold: first clear of any floor (so 12 days minimum
  per tower per rotation). Silver: secret rooms and replays of beaten boss floors (the farm).
- 8 bosses, 4 per rotation, 3 rotations: Magma Dragon (Hex, needs Provoke), Nether Spider (unresistable poisons, adds), Frost Spider
  (revives, high RES), Scarab King (takes 90% less damage until its MAX HP is destroyed), Celestial Griffin (stacks that pierce
  shields and Unkillable), Eternal Dragon (punishes skills on cooldown), Dreadhorn (bombs), Dark Fae (mirrors your champions).
- Rewards: one-time floor rewards up to Sacred shards (Hard gives about 2 Sacred a rotation); boss farming drops Forge materials for 8
  exclusive sets. 12 secret rooms per difficulty, each with a team rule (only Rares, one faction, one affinity); a clear gives 2
  silver keys (net +1) and 3 champion fragments once per rotation, 100 fragments = 1 champion (about one per 3 rotations).

### 5.9 Clan Boss (Demon Lord)

- One shared HP pool per clan per difficulty, reset daily (10:00 UTC). Six difficulties: Easy, Normal, Hard, Brutal, Nightmare,
  Ultra-Nightmare; killing one (as a clan) unlocks the next for good; every unlocked difficulty can be hit each day.
- **Keys: 1 every 6 hours, 2 stored**: 4 fights a day if you check in twice. Extra key 100 gems.
- Reward: one chest per difficulty, chosen by **your total damage of the day** on it; if the clan kills the boss, every participant gets
  a second chest. Chest tiers sit at about 25%, 33%, 67% and 100% of the top threshold:

| Difficulty | Boss SPD | Chest 1 | Chest 2 | Chest 3 | Top chest from |
|---|---|---|---|---|---|
| Easy | 90 (?) | 286k | 381k | 761k | 1.14M |
| Normal | 120 (?) | 810k | 1.21M | 2.43M | 3.64M |
| Hard | 140 (?) | 2.91M | 3.88M | 7.77M | 11.65M |
| Brutal | 160 | 5.42M | 7.23M | 14.46M | 21.69M |
| Nightmare | 170 | 9.79M | 13.06M | 26.11M | 39.17M |
| Ultra-Nightmare | 190 | 17.57M | 23.43M | 46.85M | 70.27M |

- Boss kit: a 3-skill cycle (AoE hitting 4 times + Increase ATK; AoE + an affinity debuff: Poison, Decrease ATK, Decrease ACC or
  Decrease SPD; a single-target Stun that scales with the target's MAX HP). It starts Void and, below 50% HP, takes a random other
  affinity until reset (official); no fixed day calendar found. Damage ramps from turn 10 and from turn 50 it ignores Unkillable
  and Block Damage. Immune to control and TM reduction; Poison capped at 50,000 a tick at the top tiers.
- Team guide (stats to aim for): Easy ACC 20 / DEF 1,000 / HP 22.5k; Brutal ACC 140 / DEF 2,700 / HP 32.5k; Ultra-Nightmare ACC 220 /
  DEF 3,500 / HP 42.5k.
- Chests: Ancient, Void, Sacred shards (Sacred from Brutal up), Rare to Legendary books, Cruel and Immortal sets (only here), gems,
  brews, potions, silver. The top Ultra-Nightmare chest rolls about 5 of 6 reward groups and always gives a book or a shard.
- Why it works: two check-ins a day, a damage number that grows with every upgrade, a clear next threshold, and a group bonus.

### 5.10 Hydra and Chimera (weekly clan bosses)

- **Hydra** (level 45): 4 difficulties, 3 keys a week, 6-champion teams, each champion usable once a week (18 champions for 3 keys).
  Several heads, each with its own trick; cutting a head exposes its neck (200% damage) until it regrows. Weekly damage chests (Normal
  1.67M to Nightmare 36.6M (?)); clan kill doubles. Only source of Stone Skin and Protection sets; top clans earn Primal Quartz.
- **Chimera** (level 33): 6 difficulties, 2 keys a week, 5 champions, 65-turn limit; the boss changes form every 5 turns with a 28-day
  affinity rotation; 8 chest tiers (Ultra-Nightmare top from 112.5M); relic materials.

### 5.11 Arenas

- **Classic Arena** (asynchronous): your team of up to 4 against another player's saved defense team, played by the AI. Tokens: 1 per
  battle, 1 back per hour, 10 stored. Opponent list refresh free every 15 minutes (or gems). Tiers Bronze I-IV, Silver I-IV, Gold I-V,
  Platinum (top 500). Weekly reset on Monday with a chest by tier (Divine sets; Platinum adds Swift Parry, Deflection, shards). Each
  win: medals for the Great Hall (Bronze tiers 1 to 2 bronze, Silver 1 to 3 silver, Gold 2 to 4 gold, Platinum 5 gold) and Magisteel.
- **Tag Team Arena** (level 35): best of 3 battles, 3 defense teams of up to 4 (12 champions); 10 tokens a day; Gold Bars per win buy
  items in the Bazaar (300 energy = 1,000 bars, Ancient shard 1,200 once a week, Epic tome 13,000, Legendary tome 25,000, Sacred
  shard 30,000).
- **Live Arena** (level 50): real-time 4v4 draft with bans and a leader pick, timed turns, daily time windows, 5 tokens a day, 4-week
  seasons; crests buy Area Bonuses (2.7), seasonal sets, a champion from fragments.

### 5.12 Briefly: Cursed City, Grim Forest, Siege

- **Cursed City** (2023): a monthly 100-stage map in 4 districts, 8 keys a day spent only on a win, team rules per stage (faction,
  rarity, awakened); bosses drop Mythical Merciless and Supersonic pieces; a Mythical champion for the hard path.
- **Grim Forest** (2025): monthly roguelike under fog of war, its own 30 "distorted energy" a day, a fixed deck of champions for the
  run; source of the Mercurial set.
- **Siege** (clan vs clan, every 2 weeks): 12 days to prepare, 2 days of battle on a fortress of posts and towers defended by members'
  teams; attack scrolls limit fights; rewards a Legendary, a variable set, clan relics.

### 5.13 What the modes teach

- Every boss tests one counter: hit count (Fire Knight), HP thresholds (Ice Golem), killing adds (Spider), TM denial (Dragon), Heal
  Reduction (Spirit keep), Destroy MAX HP (Scarab King), surviving to turn 50 (Clan Boss). So champions with niche skills stay
  useful, and "what do I need for X" drives summoning and building.
- Rewards are **separated by mode**: you cannot farm everything in one place, so the week has a shape.
- Time gates come in four forms: continuous energy, regenerating keys with a small cap (Clan Boss), daily key grants (Doom Tower,
  Iron Twins, Cursed City, crypts), weekly grants (Hydra, Chimera), plus weekday rotations (keeps, Iron Twins, crypts).
- Damage-threshold chests (Clan Boss, Hydra, Chimera) turn "how strong am I" into a number that climbs, with a group bonus on top.

Sources: https://ayumilove.net/raid-shadow-legends-campaign-xp-silver-guide/ ; https://ayumilove.net/raid-shadow-legends-loot-table-and-drop-rates/ ;
https://www.inteleria.com/raid-dungeon-drop-rates/ ; https://hellhades.com/?p=3413 ; https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594622_guide-multi-battle ;
https://raidshadowlegends.com/clans/ ; https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594612_guide-clans ; https://deadwoodjedi.com/?p=3472 ;
https://ayumilove.net/raid-shadow-legends-champion-ranking-in-clan-boss/ ; https://theriagames.com/guide/raid-shadow-legends-clan-boss/ ;
https://www.bluestacks.com/blog/game-guides/raid-shadow-legends/rsl-hydra-guide-en.html ; https://hellhades.com/chimera-rewards-breakdown/ ;
https://hellhades.com/understanding-the-dragons-lair-mechanics-in-raid-shadow-legends/ ; https://hellhades.com/understanding-the-ice-golems-mechanics-in-raid-shadow-legends/ ;
https://hellhades.com/understanding-the-fire-knights-mechanics-in-raid-shadow-legends/ ; https://hellhades.com/understanding-the-spiders-den-mechanics-in-raid-shadow-legends/ ;
https://raidshadowlegends.com/news/hard-mode-dungeons/ ; https://hellhades.com/gems-vs-farming-minotaurs-labyrinth/ ; https://hellhades.com/raid/boss-guide/spirit-potion-keep/ ;
https://hellhades.com/iron-twins-fortress-guide/ ; https://hellhades.com/understanding-the-sand-devils-mechanics-in-raid-shadow-legends ;
https://hellhades.com/understanding-phantom-shoguns-mechanics-in-raid-shadow-legends/ ; https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594626_guide-faction-wars ;
https://ayumilove.net/raid-shadow-legends-champion-ranking-in-faction-wars/ ; https://hellhades.com/doom-tower/ ; https://hellhades.com/doom-tower-bosses/ ;
https://forum.plarium.com/en/raid-shadow-legends/673_guides-and-tutorials/594635_guide-doom-tower/ ; https://gamerempire.net/raid-shadow-legends-arena-guide/ ;
https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594588_guide-tag-team-arena ; https://forum.plarium.com/raid-shadow-legends/843_news/42158_live-arena-is-here ;
https://www.inteleria.com/bazaar-guide-item-values/ ; https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/1714533_cursed-city ;
https://hellhades.com/grim-forest-feature-preview/ ; https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/1714524_siege

---

## 6. Summoning

### 6.1 Shards and odds (official)

| Shard | Common | Uncommon | Rare | Epic | Legendary | Mythical | Pool |
|---|---|---|---|---|---|---|---|
| Mystery (green) | 74.2% | 24.4% | 1.4% | | | | Common to Rare, no Void champions; no mercy |
| Ancient (blue) | | | 91.5% | 8% | 0.5% | | Magic, Force, Spirit champions |
| Void (purple) | | | 91.5% | 8% | 0.5% | | Void champions only (no other shard gives them) |
| Sacred (gold) | | | | 94% | 6% | | Epic and up |
| Primal (red, 2023) | | | 82.5% | 16% | 1% | 0.5% | the only source of Mythicals |
| Prism (2023, event pools) | | | 60% | 37% | 3% | | a fixed list of champions, equal odds inside a rarity |

Each summon also costs a little silver. Shards stack in inventory, so players save them for events (6.3). No "Remnant" shard exists
in any source.

### 6.2 Mercy (pity)

Plarium confirms mercy exists (past a number of shards without a rarity, its chance rises with every shard; it resets when that
rarity comes) but publishes no numbers; these are the community's, agreed across sources. Counters are per shard type and per
rarity, hidden in game, never shared.

| Shard | Rarity | Mercy starts after | Then each shard adds | Certain at pull |
|---|---|---|---|---|
| Ancient, Void (separate counters) | Epic | 20 without one | +2% (8, 10, 12...) | 66 |
| Ancient, Void | Legendary | 200 without one | +5% (0.5, 5.5, 10.5...) | 220 |
| Sacred | Legendary | 12 | +2% (6, 8, 10...) | 59 |
| Primal | Legendary | 75 | +1% | 174 |
| Primal | Mythical | 200 | +1% (or +10%) (?) | about 300 (or 210) |
| Mystery | none | | | |

Effective rates with mercy (my calculation from the table): about **1 Legendary per 128 Ancient shards** (0.78% instead of 0.5%),
1 Epic per 11 Ancient; 1 Legendary per 12 Sacred (8.5% instead of 6%); 1 Legendary per about 59 Primal. Mercy mostly cuts the bad
tail: 37% of players reach pull 200 on Ancient without a Legendary, and then get one within about 5 more.

### 6.3 Summon events

| Event | Effect | Notes |
|---|---|---|
| 2x | doubles Epic and Legendary odds on one shard type (Ancient 8 to 16% / 0.5 to 1%; Sacred 6 to 12%) | usually 72 h over a weekend; in 2022 every second weekend, rotating Ancient, Void, Sacred (?) |
| 10x | rarity odds unchanged, but one named champion is 10 times as likely as each other one of its rarity | |
| Progressive x15 to x25 (2025) | pick one champion per rarity; its weight rises x15, then x20 after your first pull of that rarity, x25 after the second | |
| Extra Legendary | each Legendary pulled gives a second one | |
| Guaranteed champion | the last shard of a set count gives a named champion | |
| Summon Rush (tournament) | points per shard opened, whatever comes out: Mystery 1, Ancient 20, Void 120, Primal 200, Sacred 500 | 48 h; 12 milestones from 50 points (50 gems) to 7,500 (a Mythical tome) |
| Champion Chase (tournament) | points per champion gained from any source: Rare 10, Epic 250, Legendary 500 (Void: 50 / 350 / 650) | |

Players hoard shards for a 2x plus Summon Rush weekend: the event both raises odds and pays tournament points, so the same shards are
worth about twice as much. This hoard-and-release rhythm is a big part of the game's pulse.

### 6.4 Fusions

About one a month, each 11 to 16 days, alternating kinds:

- **Traditional**: 4 Epics (each rank 5, level 50, ascended 5 times) fuse into a Legendary; often each Epic is itself fused from 4
  Rares (rank 4, level 40, 4 ascensions): 16 Rares + 4 Epics in all. The ingredients come as milestone rewards of that fusion's
  events and tournaments, and the clock runs. It costs about 48 rank-3 and 16 rank-4 chickens' worth of food, many potions and two
  10M+ silver gear events.
- **Fragment**: collect 100 fragments to summon the champion; about 110 to 115 are offered, so you may skip one or two events;
  fragments never expire. Example (Sept 2024): 15 days, 8 events + 8 tournaments of 3 to 4 days at 25 fragments each, plus a bonus
  Summon Rush worth 50.
- **Hybrid**: fragments give the Epics, then a traditional fuse.
- Permanent fusions exist too (no clock), including the first Mythical fusion (2023): 4 champions each fused from 4 you must summon
  yourself, plus 24 rank-3, 40 rank-4 and 10 rank-5 chickens.
- Since 2024 "Titan" events add a meta currency across all events of a fusion window (e.g. 1,000 points guarantee the champion,
  1,750 max).

Fusions are the free player's main road to Legendaries and the reason to do every event: they turn the whole calendar into one goal.

### 6.5 Where free shards come from

| Source | Shards |
|---|---|
| Shop daily gift, daily playtime | 1 Mystery a day each |
| Shop weekly gift | 1 Ancient every 7 days |
| Market | up to 5 Ancient a month at 200,000 silver each; Mystery often |
| Weekly quests (all done) | 1 Ancient |
| Monthly quests | 1 Void (claim all dailies 30 times); 1 Sacred for all monthly quests |
| Doom Tower Hard | about 2 Sacred per rotation; Ancient and Void on floors |
| Login calendar | first Sacred on day 78, then about 1 a month |
| Clan Boss chests | Ancient and Void; Sacred chance from Brutal up |
| Classic Arena | Platinum chests: Sacred chance; weekly Platinum: Primal |
| Faction Wars | 1 Sacred at 655 stars (once) |
| Account level | Sacred at 60 and 100, Void at 75 (once) |
| Primal Quartz | 100 quartz = 1 Primal (Hydra Clash, Live Arena chests) |
| Events and tournaments | milestone shards of every kind |
| Tag Team Bazaar | Ancient (1,200 bars, weekly), Sacred (30,000 bars) |

Estimates for a steady free player per month (?): Mystery 30 to 60, Ancient about 9 plus events, Void 1 to 3, Sacred about 3 (up to
13 late game). Combined with mercy that is roughly one Legendary every month or two from shards alone, plus fusions and login
champions: matching the design target of "the first legendary after a month or two".

Sources: https://raidshadowlegends.com/champions/ ; https://ayumilove.net/raid-shadow-legends-mercy-system-explained/ ; https://hellhades.com/primal-shards-are-live-raid-shadow-legends/ ;
https://metammo.com/guides/raid-shadow-legends-shard-drop-rates-mercy-system ; https://hellhades.com/prism-shards-raid-shadow-legends/ ; https://hellhades.com/how-to-get-legendary-champions-in-raid-shadow-legends/ ;
https://hellhades.com/how-summon-events-work-in-raid-shadow-legends/ ; https://hellhades.com/weekend-progressive-summons/ ;
https://gameleap.com/articles/raid-shadow-legends-summon-rush-event-full-guide-how-to-play-and-rewards ; https://hellhades.com/raid-shadow-legends-what-are-fusion-events/ ;
https://forum.plarium.com/raid-shadow-legends/843_news/43016_-thor-s-fusion-event ; https://hellhades.com/lady-mikage-fusion-raid-shadow-legends/ ;
https://ayumilove.net/raid-shadow-legends-champion-fusion-guide/ ; https://hellhades.com/tea-party-titan-event-guide-raid-shadow-legends/ ; https://hellhades.com/all-ways-to-get-shards-and-more/ ;
https://gamerempire.net/raid-shadow-legends-how-to-get-shards/

---

## 7. Economy and retention

### 7.1 Energy

| Item | Value |
|---|---|
| Regeneration | 1 every 3 minutes (20 an hour, 480 a day) while under the cap |
| Cap | grows with account level, 130 from level 60 (level 1: 18 (?)); 0 to full in 6.5 h |
| Overflow | regeneration stops at the cap; a night's sleep loses 30 to 90 energy (common complaint) |
| Level up | refills the cap and raises it |
| Gem refill | 40 gems for a full cap (about 130); no price escalation documented (?) |
| Free extras a day | refill for 5 Classic Arena fights (daily quest); refill after 60 min of play; Tag Team Bazaar 300 energy for 1,000 bars; star rewards, quests (50 each), mail and clan chests (?) |
| Free player total | about **790 energy a day** (480 regen + 2 refills + 50), about 25,000 a month (HellHades 2021) |

What 790 energy buys: about 99 Brutal 12-3 runs, or about 49 stage-20 dungeon runs, or 56 Minotaur runs. A dungeon tournament (about
140 stage-20 runs, 2,240 energy) is about 3 days of a free player's energy; spenders refill with gems and "never run out".

**Multi-Battle** (the auto-replay): repeats a stage already won, up to a chosen count; 30 free attempts a day for Campaign and
dungeons (100 to 170 with the paid RAID Card; clan levels add some), Doom Tower and Faction Wars limited by their keys. Stops on: out
of attempts, a loss (unless "continue if you lose"), out of energy (unless "use gems"), all food at max level (Campaign), a manual stop.
A 20-champion queue swaps in fresh food automatically; auto-sell drops gear by rules. **Super Raid** (2022 to 2025, now in most modes):
one battle for 2x energy and 2x rewards (x3 in Hard Faction Wars), counting as 2 battles for quests. Since 2026 Multi-Battle can run in
the background while you play another mode; Hydra has 5 "quick battles" a week.

### 7.2 Currencies

| Currency | Earned | Spent on |
|---|---|---|
| Silver | Campaign (12-3), dungeons (Spider late), quests, events, selling gear | rank-ups, gear upgrades (+16 = 1.5M to 2M), Market, potion mixing, summons, gear swaps. New players start with about 7M and hit a "silver wall"; a gear-upgrade event costs 20 to 25M |
| Gems (premium) | daily quests (10), tournaments, Clan Boss chests, login calendar (100 to 200 per 30 days), missions, Gem Mine | energy refills (40), Market slots and refreshes, masteries, extra keys, resets; sold at about 2,140 gems for $10 a month (daily pack) |
| Arena tokens, medals | 1 token an hour, 10 stored; medals per win | Great Hall (2.7) |
| Gold Bars | Tag Team Arena | Bazaar: energy, shards, tomes, chickens |
| Clan Gold | clan quests | Clan Shop: shards, chickens, energy, tomes, sets |
| Keys | per mode (section 5) | that mode only |
| Forge materials, glyphs, potions, oils, souls, scrolls | their modes | their systems |

### 7.3 Quests, missions, calendar

- **Daily quests** (each +100 account XP and silver; all done: +10 gems): fight 5 Classic Arena battles (also an energy refill), summon 3
  champions, use 50 energy, level a champion in the Tavern 3 times, make 4 gear upgrade attempts, beat Campaign 7 times or a boss 3
  times, buy something in the Market.
- **Weekly** (all done: 1 Ancient shard): claim all dailies 5 times, summon 25 champions, ascend 1 champion, rank one to 4 stars, a
  piece to +12, beat a dungeon boss 15 times.
- **Monthly**: all dailies 30 times (1 Void shard), rank one to 5 stars, 2 pieces to +16, 150 Classic Arena fights, 500 Campaign wins
  (some give 200 energy; all done: 1 Sacred).
- **Advanced Quests**: a one-time tutorial checklist (5 gems, 50 energy, silver, keys per step; an energy refill at the end).
- **Missions**: a long one-time path (286 missions in 4 parts, from "clear Kaerok Castle 7" to "6-star a champion of each affinity")
  that pays gems, a Sacred shard, Legendary tomes and ends with a Legendary champion; then further paths with two more Legendaries.
  Not all are retroactive.
- **Login rewards** (cumulative days, not a streak as far as sources show (?)): a champion every 30 days: day 30, 60, 90, 120, 150 Epics,
  day 180 a Legendary, 210, 240 Epics, 270 a Legendary; then fragments of further champions until day 810; filler of silver, energy
  (500 to 1,000 a block), gems (100 to 200), tomes, shards, keys. 27 months of scheduled rewards.
- **Market**: 12 slots (4 free at first, the rest bought with gems and silver) selling shards, champions, gear for silver; refreshes
  every hour (?). **Shop**: free daily pack (Mystery shard), free weekly Ancient, paid packs.
- **Gem Mine**: buy 500 gems, then two upgrades of 500: 15 gems a day at max (about 450 a month, pays back in about 100 days).
- **Sparring Pit**: up to 5 slots of passive XP per hour.
- **Plarium Points**: points for up to 120 minutes of play a day, spent in a reward shop (a Legendary at 25,000 points).

### 7.4 Events and tournaments

- **Event**: a personal points ladder; every player who reaches a threshold gets its reward. **Tournament**: the same plus a
  leaderboard inside a bracket, with extra prizes for top places (sometimes the main prize needs 1st place and a minimum score).
  Tournaments are shorter (2 to 4 days) and tied to one task. In a fusion window, 1 to 3 start every day.

| Event | Scoring |
|---|---|
| Summon Rush | per shard opened: Mystery 1, Ancient 20, Void 120, Primal 200, Sacred 500 |
| Champion Training | per level gained: rank 1-2: 1, 3: 2, 4: 3, 5: 6, 6: 8; per rank-up: to 2: 5, 3: 15, 4: 50, 5: 100, 6: 300; ascensions and tomes also score (?) |
| Champion Chase | per champion gained (6.3) |
| Artifact Enhancement | per gear level reached, rising steeply (+16 worth hundreds to thousands (?)); top threshold about 4,750; costs 20 to 25M silver |
| Dungeon tournaments | per gear piece dropped by stars and rarity (1 star 2 points to 6 stars 21; Epic +1, Legendary +4) (?); thresholds 250 to 2,500 |
| Dungeon Divers | per dungeon run, more for higher stages; stage 20 is the best points per energy; top thresholds 3,700 to 4,450 |
| Classic Arena Takedown | 1 point per medal won; typical target 390 points (about 30 wins over 72 h at Gold) |
| Clan vs Clan | points per in-game action (summons, ranks, campaign, dungeons, Faction Wars, arena, gear, 1 point per gem spent) |

The point of this design: every event pays for something the player already does (summon, level, rank, upgrade, run dungeons), so
each day's ordinary play counts toward a named reward, and the calendar nudges which activity to do this week.

### 7.5 Clan

30 members (leader, 5 deputies, 10 lieutenants). **Daily activity stars**, up to 3 per member: check in; 30 minutes of play + 1 Clan
Boss fight + 10 Campaign/dungeon fights + 6 arena fights; 90 minutes + 2 Clan Boss + 20 + 12. At 90 clan stars, every member gets a
Clan Chest. Weekly clan quests (3 per member, exclusive once taken) pay Clan Gold for the Clan Shop. Clan levels (30 since 2025) add
campaign silver, Multi-Battle attempts, shop slots. Clan vs Clan every 2 weeks, Hydra Clash, Siege. Social obligation is a major
retention tool: a shared kill doubles everyone's chest.

### 7.6 Food loops

The levelling economy is a closed loop that runs mostly on Multi-Battle:

1. One farmer clears Brutal 12-3 (8 energy) with 3 food champions; with an XP boost (x2) and the RAID Card, about 10,000 to 12,500 XP
   per food per run. Runs to max food: 1 star 6, 2 stars 19, 3 stars 46, 4 stars 103, 5 stars 220 (Brutal 12-6, no boost).
2. Maxed food is ranked up with more food into higher food (2.2): the free Commons and Uncommons from Mystery shards are the raw input.
3. Chickens (pre-ranked fodder from events, the Bazaar, the Clan Shop) shortcut the pyramid; brews and barrels shortcut XP.
4. One 6-star from a 5-star = 5 five-stars = about 25 four-stars = about 100 three-stars of food, plus about 3,400 energy of XP.

### 7.7 What keeps players for years, and what they hate

Keeps them: a collection of 1,000+ champions with something new every two weeks; a fusion a month; login champions for 27 months;
long mission paths; Great Hall and gear measured in years; team puzzles (Clan Boss damage teams, Hydra, Doom Tower Hard, Faction Wars
for Lydia, Live Arena); clan duty (activity stars, quests, shared kills); an event starting almost every day; and for some, the slow
grind itself.

Complaints: energy limits (free players about 790 a day, spenders unlimited); the silver wall; chores and time gates (players ask for
3x speed, instant clears, more quick battles); pay to win at the top (empowerment, Mythicals, relics, blessings, Platinum arena); gear
clutter (hundreds of pieces, weak filters); events announced too late to plan.

Sources: https://hellhades.com/beginners-energy-guide-raid-shadow-legends/ ; https://gamerempire.net/raid-shadow-legends-energy-guide/ ;
https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594622_guide-multi-battle ; https://hellhades.com/super-raids-events-in-raid-shadow-legends/ ;
https://hellhades.com/update-10-20-highlights-raid-shadow-legends/ ; https://hellhades.com/patch-11-60-quality-of-life-updates/ ; https://ayumilove.net/raid-shadow-legends-quest-guide/ ;
https://hellhades.com/raid-shadow-legends-daily-login-champions/ ; https://ayumilove.net/raid-shadow-legends-daily-login-rewards-guide/ ; https://hellhades.com/arbiter-missions-raid-shadow-legends/ ;
https://hellhades.com/raid-shadow-legends-is-the-gem-mine-worth-it-in-2022/ ; https://ayumilove.net/raid-shadow-legends-tournament-event-guide/ ;
https://gameleap.com/articles/raid-shadow-legends-champion-training-tournament-full-guide ; https://hellhades.com/2023-clan-vs-clan-tournament-guide/ ;
https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594612_guide-clans ; https://hellhades.com/how-to-get-chicken-in-raid-shadow-legends/ ;
https://earlygame.com/news/lootday/the-most-requested-changes-by-the-raid-shadow-legends-community ; https://hellhades.com/3-urgent-fixes-raid-needs-in-2025/ ;
https://hellhades.com/is-raid-shadow-legends-pay-to-win/

---

## 8. Idle comparison: how offline progress is handled

| Game | Offline accrual | Cap | Instant top-up | Notes |
|---|---|---|---|---|
| AFK Arena | an AFK chest fills with gold, hero XP, essence, gear at a rate set by the highest campaign stage cleared | 12 h | Fast Rewards: 2 h of AFK loot at once, 1 free a day then 50 / 80 / 100 diamonds; VIP adds uses and +5% to +170% AFK gold/XP | pushing a stage raises the income: progress is the multiplier |
| Idle Heroes | the campaign keeps fighting offline for gold, XP, spirit; better stage = better income | 8 to 10 h (?) | not found | same "stage sets the rate" model |
| RAID | **no offline combat or loot**; only timers run: energy (to 130, 6.5 h), arena tokens (10, 10 h), Clan Boss keys (2, 12 h), daily key grants, Gem Mine, Sparring Pit XP | every timer has a hard cap; overflow is lost | gem refills equal to one cap; free refills from quests and playtime | automation is "attended": Multi-Battle and Super Raids compress taps, but someone must start them |

Lessons for energy paid by tokens:
- Every reference game bounds absence with a cap (6.5 h to 12 h). Tokens are different: they are earned by working, not by waiting,
  so a burst day should not be wasted. Spending tokens as they come (no cap, the steward spends) keeps that promise; time-based keys
  (Clan Boss style) keep a daily rhythm for light users.
- Raid's budget gives the scale: a free player gets about 790 energy a day = about 100 farm runs or 50 top dungeon runs, and a "big"
  goal (a dungeon tournament) costs about 3 days of it. Our reference pace should buy a comparable day.
- Idle games sell time as "hours of accrual" (Fast Rewards = 2 h); Raid sells energy as "one cap". A token-fed game can express a bonus
  the same way: "a refill" = one day's energy at the player's pace.
- Raid's second throttle is the Multi-Battle count (30 a day); with tokens it is not needed, but per-mode keys keep variety.
- AFK Arena's "progress sets the income rate" is what makes the next stage worth pushing; in a token game the equivalent is that a
  stronger team spends the same energy on richer stages.

Sources: https://gamerempire.net/afk-arena-guide-tips-tricks-strategy/ ; https://afk.guide/afk-arena-beginner-guide/ ; https://afk.guide/afk-arena-vip-ranks ;
https://www.bluestacks.com/blog/game-guides/idle-heroes/idle-heroes-level-heroes-faster-en.html ; Raid sources as in section 7.

---

## 9. What an idle token-driven version must keep

The 25 systems that matter most for the feel of Raid, ranked, with how each adapts to a game paid by tokens instead of energy.

| # | System | How to adapt it to tokens |
|---|---|---|
| 1 | Turn-meter combat: SPD x 0.07 per tick, overflow decides, extra turns, TM boosts and reductions | Resolve each fight instantly from `Dice` with the same tick rule; replay the last fight in the panel on demand, so SPD stays the stat everyone chases. |
| 2 | Summoning with fixed rarity odds and per-shard, per-rarity mercy | Shards come from token-paid content and quests; show the mercy counters openly (Raid hides them), and let the steward keep shards for summon weekends unless told otherwise. |
| 3 | Gear: 6 slots + 3 faction accessories, main stat by slot, sets, substats opened or boosted at +4/+8/+12/+16 with falling success | The steward upgrades by the player's rules (everything to +12, +16 only with SPD or two good lines, sell flat-line pieces); silver pays and fails, so the gamble stays. |
| 4 | Stars and levels: cap 10 x stars, rank-up eats N heroes of rank N | The food loop runs itself: cheap shards' commons are levelled on the farm stage and eaten by rule; the player only marks who is never food. |
| 5 | Buffs and debuffs with fixed two-tier values (Decrease DEF 30/60, Weaken 15/25, Poison 2.5/5%, Stun, Unkillable...) | Keep the vocabulary and the values; every icon carries a sign or a word, never color alone; the battle log names them. |
| 6 | Affinity triangle plus a neutral fourth (crit +15%, Strong Hit +30%, Weak Hit -30% and no debuff) | Glyph plus color; content that rotates affinity (keeps by weekday, the daily boss's second half) makes a broad roster pay. |
| 7 | Energy-priced stages with fixed costs (4/6/8/16; dungeons 8 to 20) and one best farm stage | Energy = tokens / cost(pace), no cap, nothing wasted; the steward spends it on the programme the player chose; costs stay Raid-like so ratios carry over. |
| 8 | Skill kits: A1, cooldown skills, passives, books that cut cooldowns, auto AI with skill instructions | Skill instructions (first choice, never, opener) are one of the few battle choices; a cooldown book is a visible milestone. |
| 9 | Campaign ladder: chapters x 7 stages x 4 difficulties, 3 stars, star chests, a boss every 7th stage | First clears and star chests are the early spine; the steward pushes the next stage when its win odds pass a threshold and farms otherwise. |
| 10 | Gear dungeons with 25 stages (+ hard), their own set families and one boss mechanic each | The player picks the dungeon of the week; the steward picks the stage by win rate; each boss tests one counter so niche heroes matter. |
| 11 | Daily keyed boss with damage-threshold chests (Clan Boss) | Keys refill by time (1 per 6 h, 2 stored, or 2 a day) not by tokens, so light users keep a rhythm; chests at 25/33/67/100% of the top; a personal record to beat. |
| 12 | Masteries: 3 trees, 15 picks, 100/600/950 scrolls | Scrolls from one scroll dungeon; role presets the steward applies after a deadline; respec cheap. |
| 13 | Ascension with affinity potions from weekday keeps | The weekday rotation shapes the week even when idle; on each day the steward farms that day's keep by default. |
| 14 | Daily, weekly, monthly quests paying shards and gems | Count only what tokens already pay for, so an ordinary coding day completes them; all dailies done = a shard. |
| 15 | Events and tournaments scored by ordinary activity (Summon Rush 1/20/120/500, Champion Training, Dungeon Divers, gear upgrades) | One or two a week, points from what the steward already does; brackets of simulated rivals from `Dice`, the same for every guild. |
| 16 | Fusions: a hero built from a period's event rewards (100 fragments, about 115 offered) | One a month over about two weeks, with a margin so a light week can be skipped; fragments never expire. |
| 17 | Doom Tower: 120 floors, monthly rotation, daily keys, secret rooms with team rules, boss floors for exclusive sets | 10 climb keys a day spent only on wins; the steward climbs; secret-room rules (only rares, one faction) bring old heroes back. |
| 18 | Faction Wars: one crypt per faction, faction-only teams, a legendary for full stars | Crypts open on rotation and wait for the player; the final hero rewards building wide; the steward fields the best team of that faction. |
| 19 | Duplicates that matter: empowerment (+40% base stats) and awakening with a blessing | No duplicate is trash: it awakens (our Awakening and Crests) or empowers; a wished hero's pity makes the target reachable. |
| 20 | Leader auras by location (+15 to 33%, flat ACC/RES) | The leader slot is a real choice; the aura's location (all battles, dungeons, arena, tower) tells where a hero shines. |
| 21 | Asynchronous arena against AI-played defenses: tiers, weekly chest, medals for an account-wide hall by affinity | Tickets refill by time; opponents are generated (or other players' saved teams later); medals feed a Great Hall-like sink measured in months. |
| 22 | Login calendar with a hero every 30 days (Legendary at 180 and 270) | Count days with tokens burned, cumulative not a streak; the long promise is part of the hook. |
| 23 | Multi-Battle with stop rules, a food queue and auto-sell | This is the steward: its rules (stop on loss, sell below X, replace maxed food) are the settings page. |
| 24 | Silver with deep sinks (rank-ups, +16 gear, potion mixing) | Silver comes with every battle; the sinks make the farm stage and selling matter; keep the silver wall mild because there are no gems to buy around it. |
| 25 | A long missions path ending in a Legendary, and an index per faction | A checklist that teaches each system in order and pays a hero; the index shows what is owned per faction (shapes for the rest). |

Left out or postponed on purpose: real-time Live Arena and Siege (need players online), clan-only bosses (Hydra, Chimera: keep the
idea of weekly keys and damage chests, drop the clan), gem refills and paid shortcuts (there is no shop), hidden mercy, and the
gear clutter Raid players complain about (auto-sell by default).

---

## 10. Numbers still uncertain

Check before building on them.

- Turn meter: SPD x 0.07 per tick (community tools only), TM reset to 0 after a turn, starting TM, exact-tie rule.
- Damage: the DEF curve (exp fit with a 1,500 constant preferred; two other fits disagree); the +/-10% roll.
- Affinity: Strong Hit chance 30% or 50%; an extra flat -20% damage for the weak side.
- ACC against RES: the curve shape (only the 3% floor and 97% ceiling are confirmed) and how the skill chance combines.
- Increase C.DMG and Decrease C.DMG strong values (25% or 30%); a universal 10 buffs / 10 debuffs cap.
- Default auto-battle targeting.
- XP to max for ranks 1 to 4; XP per brew; stats gained per ascension step; Epic empowerment per level; blessing stats by awakening;
  Faction Guardian values; mastery reset and purchase costs.
- Gear: upgrade success per level and silver per level; flat main stat values; ACC/RES and amulet C.DMG main values; sell prices;
  glyph ranges per rank; Forge odds; Affinitybreaker 20% or 50%.
- Summoning: Primal Mythical mercy step (+1% or +10%); current 2x cadence; free Sacred shards a month (3 to 13).
- Modes: dungeon energy except stages 20 and 25; Clan Boss speeds on Easy to Hard; Faction Wars crypt count and rotation; Hydra
  thresholds; Minotaur drops per run; arena medals and rewards per tier; keep energy; campaign enemy levels.
- Economy: gem refill escalation; arena token regeneration (1 an hour, from a help-center snippet); hourly Market refresh; daily quest
  rewards (one source); whether the login counter is a streak; Idle Heroes' offline cap (8 or 10 h).
