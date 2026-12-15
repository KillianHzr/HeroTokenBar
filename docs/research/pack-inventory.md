# The open-duelyst unit pack: inventory

Source: `open-duelyst/duelyst` at `df697549cad25dae6f7a2a863989e2e380841a5b`, `app/resources/units/` (696 plist and png pairs). Card data from `app/sdk/cards/factory/**`, `app/sdk/cosmetics/cosmeticsFactory.coffee` (skins), `app/data/resources.js` (which animation lives in which file) and `app/localization/locales/en/*.json`. One object per unit in `art/pack-inventory.json`.

- 696 units, 680 with a card (28 of them through a skin), 16 without.
- 228 already used by HeroTokenBar (`art/units.json`).
- 691 have idle, attack, hit and death; 463 of those are not used yet.

A unit's card is the one whose breathing pose it draws, preferring a visible card of its own faction over tutorial and boss copies (`card_ref`); the other cards drawn with it are in `other_cards`. Some cards borrow a hit or death pose from another unit (`poses_lent_to`). A skin gives the base card's numbers with the skin's name, rarity and words (`skin_of`).

## By faction

| Faction | Units |
|---|---|
| Neutral | 262 |
| Vanar | 69 |
| Vetruvian | 60 |
| Magmar | 60 |
| Abyssian | 59 |
| Songhai | 57 |
| Lyonar | 56 |
| Boss | 55 |
| (no card) | 16 |
| Tutorial | 2 |

## By rarity

| Rarity | Units |
|---|---|
| Basic | 113 |
| Common | 149 |
| Rare | 115 |
| Epic | 85 |
| Legendary | 141 |
| Mythron | 7 |
| Token | 70 |
| (no card) | 16 |

Basic is the game's `Fixed` rarity (starter cards, generals, bosses); Token is `TokenUnit` (summoned, never collected).

## By card type

| Type | Units |
|---|---|
| Minion | 597 |
| General | 55 |
| General skin | 22 |
| (no card) | 16 |
| Minion skin | 6 |

Tiles, spells and artifacts have no unit sprite. Structures are minions of the Structure tribe.

## By tribe

| Tribe | Units |
|---|---|
| (no tribe) | 533 |
| Arcanyst | 33 |
| Battle Pet | 26 |
| Golem | 24 |
| Structure | 20 |
| Mech | 18 |
| Vespyr | 18 |
| Dervish | 8 |

Counted over the 680 units with a card.

Warmaster is not a tribe in the data: it is the name of a monthly set (`m7_warmasters`) and of a few cards (Fenrir Warmaster).

## By card set

| Set | Units |
|---|---|
| Core Set | 378 |
| Denizens of Shim'Zar | 68 |
| Trials of Mythron | 64 |
| Immortal Vanguard | 61 |
| Unearthed Prophecy | 59 |
| Bloodbound Ancients | 47 |
| (no card) | 16 |
| Gauntlet Specials | 3 |

Monthly, boss, tutorial and gauntlet cards count as Core Set unless they say otherwise; `card_source` gives their file.

## Poses

| Pose | Units |
|---|---|
| breathing | 695 |
| idle | 695 |
| run | 672 |
| attack | 693 |
| hit | 692 |
| death | 693 |
| cast | 40 |
| projectile | 32 |
| explode | 2 |
| open | 1 |
| loop | 1 |

Spellings are folded: breathe, breath; move, movement, crawl; hurt, damage; die, death2; cast, casting, caststart, castloop, castend. `poses` keeps the file's own names and frame counts.

- Idle (breathing or idle) + attack + hit + death: **691**.
- The same with run as well: 669.
- Missing one of the four: `f2_pandabear`, `f2_twilightfox`, `f5_orphanoftheaspect`, `f6_gravitywell`, `prop_cranewisp`.
- Frame sizes: 100x100 (262), 80x80 (204), 130x130 (106), 120x120 (59), 110x110 (27), 140x140 (13), 125x125 (12), 115x115 (3), 90x90 (2), 120x110 (1), 134x134 (1), 100x80 (1), 150x150 (1), 114x114 (1), 110x100 (1), 200x200 (1), 66x36 (1). 20 files mix sizes.

## Units without a card

- `f1_xylestormblade`: attack 10, breathing 12, death 12, hurt 4, idle 8, run 6
- `f2_pandabear`: breathing 10, idle 10, run 8; older drawing, replaced by `f2_pandabear02`
- `f3_zodiac`: attack 22, breathing 14, death 20, hit 3, idle 15, run 10; older drawing, replaced by `f3_zodiac02`; used as monster/brassSentinel
- `neutral_mercmelee1`: attack 6, breathing 14, death 9, hit 3, idle 8, run 6; used as monster/hiredDigger
- `neutral_mercmelee4`: attack 5, breathing 14, death 9, hit 3, idle 9, run 6; used as monster/maskedButcher
- `neutral_mercpiratebeast`: attack 12, breathing 12, death 8, hit 3, idle 6, run 6; only lends its hit and death to Storm Aratha
- `neutral_mercranged1`: attack 8, breathing 14, death 10, hit 3, idle 8, projectile 3, run 6
- `neutral_monster_explodingdemon`: attack 8, breathing 14, death 7, explode 19, hit 3, idle 12, run 8
- `neutral_shadow2`: attack 10, breathing 14, death 8, hit 3, idle 12, run 6; used as monster/manyTeeth
- `neutral_shadow3`: attack 10, breathing 14, death 8, hit 3, idle 10, run 6; used as monster/thatLooks
- `neutral_shadowranged`: attack 12, breathing 14, death 9, hit 3, idle 12, run 12; used as monster/inkSerpent
- `neutral_tribalmelee1`: attack 9, breathing 14, death 7, hit 3, idle 10, run 8; used as hero/skara
- `neutral_tribalmelee4`: attack 9, breathing 14, death 8, hit 3, idle 12, run 8
- `neutral_tribalranged2`: attack 11, breathing 14, death 8, hit 3, idle 13, projectile 5, run 8
- `neutral_xho`: attack 34, breathing 14, death 17, hit 3, idle 13, run 8
- `prop_cranewisp`: loop 8; a prop: one 8-frame flying loop

## Brand and crossover units

| Unit | Card | Brand | What it shows | Risk |
|---|---|---|---|---|
| `boss_decepticle` | D3C | name pun | original robot | low (rename) |
| `boss_decepticlechassis` | Core of D3cepticle | name pun | original robot | low (rename) |
| `boss_decepticlehelm` | Reticle of D3cepticle | name pun | original robot | low (rename) |
| `boss_decepticleprime` | D3cepticle | name pun | original robot | low (rename) |
| `boss_decepticlesword` | Blade of D3cepticle | name pun | original robot | low (rename) |
| `boss_decepticlewings` | Thrusters of D3cepticle | name pun | original robot | low (rename) |
| `f1_general_skinroguelegacy` | Rogue Legacy skin | Rogue Legacy (Cellar Door Games) | Argeon drawn as the knight hero of Rogue Legacy: plumed helm, red cape, long blue sword | high |
| `f2_general_skindogehai` | Dogehai | Doge meme (Shiba Inu) | Kaleos as a Shiba Inu dog carrying his two scythes | medium |
| `neutral_deceptib0t` | DECEPTIB0T | name pun | original robot | low (rename) |
| `neutral_envybaer` | Envybaer | streamer tribute | blue armored bear-brute with a rainbow fire fist | low |
| `neutral_grincher` | Grincher | streamer tribute | bat-like imp riding a golden sword | low |
| `neutral_healingmysticbandainamco` | Healing Mystic Bandai Namco | Bandai Namco | Healing Mystic in orange | low (name only) |
| `neutral_healingmystictwitch` | Healing Mystic Twitch | Twitch | Healing Mystic in Twitch purple | low (name only) |
| `neutral_pennyarcade01` | Wood-Wen | Penny Arcade | red-maned shelled beast | medium |
| `neutral_pennyarcade02` | Elkowl | Penny Arcade | white antlered owl-beast | medium |
| `neutral_pennyarcade03` | Grove Lion | Penny Arcade | lion with a leafy green mane | medium |
| `neutral_pennyarcade04` | Sphynx | Penny Arcade | winged green lion-bodied sphinx | medium |
| `neutral_shirodogdragon` | Shiro Puppydragon | streamer tribute | puppy with a long dragon tail | low |
| `neutral_thescientist` | The Scientist | streamer tribute | hooded caster with floating cubes | low |

The descriptions come from looking at the sprites. The four Penny Arcade units are creatures drawn for the Penny Arcade collaboration (monthly set m11), not Penny Arcade's own characters (Gabe, Tycho); the repository does not say who owns their design. The streamer cards (monthly set m9) are original creatures named for or with streamers. Nothing else in the pack depicts a third-party character: Santaur, the Haunts and Candy Panda are the game's own seasonal bosses.

## Licence

`LICENSE` and `COPYING` are the same CC0 1.0 Universal text; the README says "OpenDuelyst is licensed under the Creative Commons Zero v1.0 Universal license." No file separates art from code: the waiver covers the whole repository, sprites, code, card names and card texts alike. Two limits in the CC0 text matter here:

- It applies only "to the extent that he or she is an owner of Copyright and Related Rights in the Work": art the Affirmer did not own (a collaboration's design) is not waived by it.
- "No trademark or patent rights held by Affirmer are waived, abandoned, surrendered, licensed or otherwise affected by this document." (section 4a). Trademarks such as the name Duelyst are not released, and third-party marks (Bandai Namco, Twitch, Penny Arcade, Rogue Legacy) were never the Affirmer's to give.

So: the original units and their names are free to use; leave out the Rogue Legacy and Doge skins, keep the brand names out of the game, and treat the Penny Arcade creatures with care.
