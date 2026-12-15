# More art: what Duelyst's makers did next, and other free sources

Asked on 2026-12-10: the owner fears there are not enough heroes. Can we use later work by the people behind Duelyst's units,
and which other animated side-view pixel art may live in this public MIT repository? Nothing was downloaded for this note;
licences were read on the sellers' pages on 2026-12-10.

## Short answer

- **Nothing new from the original makers is usable.** Duelyst's units come from Counterplay Games' art team, led on the pixel
  side by Glauber Kotaki, with Hunter Russell and other animators. Everything they made afterwards is commercial and all rights
  reserved, Duelyst II included. Counterplay itself closed in January 2025.
- **The biggest untapped source is the pack we already have:** 463 Duelyst units with idle, attack, hit and death are not used
  yet (`docs/research/pack-inventory.md`). Same hand, same licence, no work on style.
- **Outside Duelyst**, the best fits are **chierit** (CC BY 4.0, about 21 large detailed characters, fantasy and cyberpunk)
  and **Luiz Melo** (CC0 on every page checked, about 75 fighters, free and paid). **Wesnoth** adds about 360 units under
  GPL / CC BY-SA, with strings attached and a weaker match.

## 1. Who made Duelyst's units, and what the CC0 release covers

**Studio.** Counterplay Games developed Duelyst (released 2016, servers shut in 2020). Keith Lee was CEO and creative director.

**Artists.** No complete credit roll could be read (MobyGames and IGDB refuse automated reads; the roll is at
https://www.mobygames.com/game/86284/duelyst/credits/windows/). What the sources agree on:

| Person | Role on Duelyst | Source |
|---|---|---|
| Glauber Kotaki | Lead pixel artist: "character design, art and animation", "icon design, art and animation" | his site; MobyGames and press call him lead artist |
| Christophe Ha | Lead character artist (concept designs, ex-Blizzard) | launch press release, MobyGames |
| Hunter Russell | "Character, VFX animation", 2014 to 2016 | his site |
| Anton Fadeev | Lead environment artist (painted backgrounds, not units) | 80.lv, Wikipedia infobox |
| "CANNONBREED" (Tumblr, name not given) | Joined in 2015 as a unit animator | their Tumblr post |
| Adam Kling | Named "Duelyst Character Animator" in a ModDB thank-you; not confirmed elsewhere | ModDB |

**Release.** Counterplay's lead producer Richard "Dick" Heyne announced the release in a video; "On January 10, 2023, the
complete source code and assets for the game were uploaded to GitHub under the CC0 license" (Wikipedia). The repository
`open-duelyst/duelyst` carries one licence for everything, "Creative Commons Zero v1.0 Universal" (its `LICENSE` file dates
from the repository's creation on 2022-03-23; it was opened in January 2023). There is no separate art licence and no carve-out.

**What it covers.** The whole repository: code, and in `app/resources/` the 696 animated units (plist and png sheets; a small
unit has 80x80 frames with breathing, idle, run, attack, hit and death), icons, effects, 672 sound effects, the music, the UI,
emotes, profile icons and codex art. Two limits:

- CC0 waives copyright, not trademarks: "No trademark or patent rights held by Affirmer are waived" (CC0 1.0, section 4a).
  We may use the pictures, not the name "Duelyst" or Counterplay's logos as our brand. Crediting OpenDuelyst, as the README
  does, is fine.
- **Duelyst II** (Dream Sloth Games, Steam, December 2022) runs under a separate licence from Counterplay. Its new cards and
  art, and the 2025 "Mechaz0r Rising" board game, are not covered by the CC0. Not usable.

## 2. What the makers did afterwards

| Who | Later work | Licence | Usable here |
|---|---|---|---|
| Counterplay Games | Godfall (2020, 3D), then work for hire; reported closed in January 2025 | Proprietary | No |
| Glauber Kotaki | Vampire Survivors (art direction, character design and animation, icons), 30XX, Unsighted, Astalon, Full Metal Furies; before Duelyst: Rogue Legacy, Chasm | All rights reserved; no asset pack, itch.io page or free release found | No |
| Hunter Russell | Ikenfell (enemy design and animation), Katana Zero, River City Girls, Flynn: Son of Crimson, TMNT: Shredder's Revenge, Cross Blitz (a pixel card battler, close in look), Blasphemous 2, Ninja Gaiden: Ragebound, Scott Pilgrim EX, Songs of Conquest DLC | All rights reserved; no pack found | No |
| Christophe Ha, Anton Fadeev | Concept and environment painting | All rights reserved, not pixel units | No |
| Dream Sloth Games | Duelyst II and its expansions | Proprietary | No |

The only free work by these hands is Duelyst itself. More of their style would take a commission, not a download.

## 3. Usable sources, ranked by fit

"Fit" is honest: Duelyst has one hand, saturated colour, heavy shading and many frames; any outside pack will read as
another artist. Sizes are the character's height unless a canvas is named. "?" means the seller's page does not say.

| # | Source | Licence | Animated characters | Poses | Size | Fit with Duelyst | Credit |
|---|---|---|---|---|---|---|---|
| 0 | [OpenDuelyst, unused units](https://github.com/open-duelyst/duelyst) (Counterplay Games) | CC0 1.0 | 463 not used yet (of 696), among them 29 generals and skins and 36 boss sheets | breathing, idle, run, attack, hit, death | 80x80 frames for small units, larger for big ones | Identical | Already in the README; not required |
| 1 | [chierit](https://chierit.itch.io/) | CC BY 4.0 (free and full versions alike) | About 21: 10 Elementals, 4 bosses, 3 cyberpunk, 3 "MC" heroes, Cthulu (plus 59 tiny 32x32 NPCs) | idle, run or walk, 3 attacks, special, defend, take hit, death; Elementals' full version adds a second form | 42 to 48 px tall on a 288x128 canvas (Elementals), 160x96 canvas (cyberpunk); bosses bigger | Good: detailed shading, strong silhouettes, side view; a little smaller and darker | Required: "Characters by chierit (chierit.itch.io), CC BY 4.0", link to the licence, say if changed |
| 2 | [Luiz Melo](https://luizmelo.itch.io/) | CC0 1.0 (14 pages checked, free and paid, all CC0) | About 75 fighters: about 26 free, about 49 paid; plus about 12 pets | idle, run or walk, 1 to 3 attacks, take hit, death; often jump and fall | 26 to 81 px (Dark Knight 26x51, Evil Wizard 3 33x53, Fantasy Creatures 52 to 81); Monsters Creatures Fantasy 2 smaller (40 to 51 px) | Medium: clean side view, flatter shading, platformer proportions; dark fantasy only, no sci-fi | Not required; "Luiz Melo (luizmelo.itch.io), CC0" as thanks |
| 3 | [Battle for Wesnoth](https://github.com/wesnoth/wesnoth) | GPL 2.0 or later (most art); CC BY-SA 4.0 (new contributions) | About 360 base unit sprites (327 unit files), 7,192 frames | stand, melee and ranged attack, defend (hit); drawn death for about 110 units; idle for few | 72x72 frames | Medium-low: three-quarter top-down hex view, muted palette, fewer frames | Required: "Units from The Battle for Wesnoth (wesnoth.org), GPL 2.0 or later / CC BY-SA 4.0, by the artists listed in data/core/about.cfg", plus the licence texts (see notes) |
| 4 | [Calciumtrice](https://opengameart.org/content/animated-warrior) (OpenGameArt) | CC BY 3.0 | About 20: warrior, ranger and rogue (male and female), orcs, goblins, slimes, minotaur, skeleton, snake, cleric, wizard | idle, gesture, walk, attack, death (skeleton lacks death) | 32x32 | Low: small and simple, would need 2x or 3x | Required: "Calciumtrice, CC BY 3.0" per sprite |
| 5 | [Admurin, Enemy Galore I to VI](https://admurin.itch.io/) | itch.io terms: any project, "DO NOT resell or redistribute AS A GAME ASSET, it has to be part of a project". Enemy Galore I is listed on OpenGameArt as CC BY 4.0 (not read directly) | 53 enemies (12, 8, 9, 10, 8, 6) | idle, run, 1 to 3 attacks, ability, hit, death | 32x32 (64x64 with effects) | Low-medium: lively animation, too small | Use only the OpenGameArt CC BY 4.0 copy, or ask the author in writing |
| 6 | [hensji, "71 monsters animations"](https://opengameart.org/content/71-monsters-animations) (OpenGameArt, 2024) | CC0 | 71 monsters | ? | ? | To inspect before anything | Not required |
| 7 | [ansimuz, Gothicvania Patreon's Collection](https://opengameart.org/content/gothicvania-patreons-collection) (OpenGameArt) | CC0 | A handful of creatures (hell beast, hell hound, nightmare...) | ? | ? | Medium-low: dark platformer style | Not required |
| 8 | [Pixel Frog](https://pixelfrog-assets.itch.io/) (Pixel Adventure 1 and 2, Kings and Pigs, Treasure Hunters) | CC0 | 20 enemies in Pixel Adventure 2 alone, more in the others | idle, run, hit and more | About 32 px | Poor: cute cartoon | Not required |
| 9 | [GrafxKid, Sprite Packs](https://grafxkid.itch.io/sprite-pack-8) | CC0 | 7 per pack (pack 8: space explorer, robot, cloned dinosaur...) | ? | Small | Poor, but one of the few sci-fi casts | Not required |
| 10 | [Universal LPC Spritesheet Generator](https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator) | Per piece: CC0, CC BY, CC BY-SA, OGA-BY, GPL 3.0 | Hundreds of combinable bodies and outfits, plus LPC monsters | walk, slash, thrust, spellcast, shoot, hurt (run, jump, climb only partly drawn) | 64x64 frames, 4 directions | Poor: top-down JRPG proportions | Required: the `CREDITS.csv` lines of every piece used |
| 11 | [Valyria Tear](https://github.com/ValyriaTear/ValyriaTear) | Per file (`LICENSES.txt`): GPL 2/3, CC BY 3.0, CC BY-SA 3.0, CC0 | 31 battle enemies, a few heroes | side-view battle poses | Mixed | Low | Per file |
| 12 | [Kenney](https://kenney.nl/support) | CC0 | No detailed animated side-view fighter near this size | | | Poor | Not required |
| 13 | [0x72, DungeonTileset II](https://0x72.itch.io/dungeontileset-ii) | CC0 | A few dozen | idle, run | 16x16 to 16x28 | Poor | Not required |
| 14 | [JaydenIrwin, Sci-Fi Soldiers and Sci-Fi Robots](https://jaydenirwin.itch.io/sci-fi-soldiers) | CC0 | 20+ and 15+ | ? | ? (likely small) | Poor; listed because CC0 sci-fi humans are rare | Not required |

## 4. Paid packs

Allowed (the licence itself permits redistribution):

- **Luiz Melo**, every paid page checked is CC0: Dark Knight ($8), Enemies Fantasy ($12, 4 characters), Fantasy Creatures ($15,
  4), Fantasy Creatures 2 ($17.50, 4), Fantasy Martial Characters ($5, 6). The whole paid catalogue of fighters costs about $212.
  Check the licence line of any other page before buying.
- **chierit**, full versions at $7 to $8 each (Elementals Bundle: $50 for the 10), CC BY 4.0. "Please don't resell" is a
  request that does not touch our use.
- **Pixel Frog**, Pixel Adventure 2 ($5), CC0.

Excluded (their terms forbid redistribution, or say nothing that allows it):

| Seller | Why |
|---|---|
| Clembod (Bringer of Death, Cultist pack...) | "You can NOT redistribute or resell it." |
| Creativekind (NightBorne Warrior) | "It is prohibited to distribute or resell this asset." |
| rvros (Animated Pixel Hero) | "You cannot do: Resell/redistribute this asset." |
| aamatniekss (Fantasy Knight) | "You may not redistribute or resell the assets on their own." |
| Elthen | Author: "they are not redistributed, resold"; terms on Patreon |
| Craftpix | "You can not redistribute the art or modified version of the art." |
| Szadi Art | Forbids resale; no permission to redistribute |
| Penusbmic | Informal terms in comments, nothing written that allows redistribution |
| ansimuz's newer itch.io packs (Warped enemies, Tiny RPG battlers) | No licence on the page; author: "you cannot sell the assets as assets". His older OpenGameArt packs are CC0 and fine |
| Sven Thole | No licence text found |
| Duelyst II, the artists' later games | Proprietary |

## Notes

**Licence mechanics in this repository** (not legal advice):

- CC0: nothing is owed. Keep a line with the source anyway, as for OpenDuelyst.
- CC BY: credit the author, link to the licence, say what was changed (a recolour, a re-cut sheet), in the README's "Thank you"
  table and in the app's credits.
- GPL and CC BY-SA (Wesnoth, LPC, Valyria Tear): keep those pictures in their own folder with their licence texts and credits.
  Any edit of them (recolour, re-cut, palette swap) stays under the same licence. The usual reading is that pictures shipped next
  to a program are an aggregate, so the code can stay MIT, but that reading is not settled for art compiled into the app. CC BY-SA
  also forbids adding technical protection to the art: fine on GitHub and for the notarized download, a question for a Mac App
  Store release. If the owner wants no doubt at all, use only CC0 and CC BY.

**Making outside art sit next to Duelyst.** Give each outside source its own corner of the world (chierit's cyberpunk trio and
GrafxKid's robots as a "machine" region, Luiz Melo's undead as their own layer) rather than mixing them in one fight. Recolour
toward Duelyst's palette (allowed by CC0 and CC BY, with a change note). Scale by whole numbers only. A Duelyst small unit is
about 50 px tall in an 80x80 frame: chierit (42 to 48) and the larger Luiz Melo packs match it at 1x; 32x32 packs need 2x and
will look coarser.

**Not verified.** OpenGameArt, MobyGames and IGDB refuse automated reads: the OpenGameArt licences above come from their listings
as shown by search, and must be read on the page before importing. Frame sizes the sellers do not state are marked "?". Counts
for Luiz Melo are from his store page (48 products) and should be recounted on import.

## Sources

- OpenDuelyst repository and licence: https://github.com/open-duelyst/duelyst
- Wikipedia, Duelyst (release date, artists): https://en.wikipedia.org/wiki/Duelyst
- Game World Observer, release announcement by Dick Heyne: https://gameworldobserver.com/2023/01/11/duelyst-open-source-counterplay-games-source-code
- GameFromScratch, scope of the release: https://gamefromscratch.com/?p=27101
- CC0 1.0 legal code (section 4a): https://creativecommons.org/publicdomain/zero/1.0/legalcode
- Glauber Kotaki: https://glauberkotaki.com/duelyst, https://glauberkotaki.com/more, https://glauberkotaki.com/vampire-survivors
- Hunter Russell: https://www.hrpixelart.com/
- Medium, "Take Notes from the Awesome Pixel Art in Duelyst": https://medium.com/astromono-english/take-notes-from-the-awesome-pixel-art-in-duelyst-974d94a0a38e
- CANNONBREED, animator post: http://cannonbreedpixels.tumblr.com/post/112169315708/so-im-a-new-animator-working-on-duelyst-these
- ModDB mention of Adam Kling: https://www.moddb.com/news/wizards-of-unica-improved-pixel-art
- 80.lv, Anton Fadeev: https://80.lv/articles/anton-fadeev-the-art-of-duelyst
- Counterplay's closure: https://www.videogameschronicle.com/news/godfall-studio-counterplay-games-has-reportedly-disbanded
- Duelyst II on Steam: https://store.steampowered.com/app/2004320/Duelyst_II
- chierit: https://chierit.itch.io/elementals-fire-knight, https://chierit.itch.io/elementals-water-priestess, https://chierit.itch.io/boss-demon-slime, https://chierit.itch.io/cyberpunk-character-ion-reaver, https://chierit.itch.io/mc-003-werewolf, https://chierit.itch.io/free-cthulu, https://chierit.itch.io/elementals-shadow-stalker
- Luiz Melo: https://luizmelo.itch.io/monsters-creatures-fantasy, https://luizmelo.itch.io/monsters-creatures-fantasy-2, https://luizmelo.itch.io/martial-hero, https://luizmelo.itch.io/hero-knight, https://luizmelo.itch.io/evil-wizard-3, https://luizmelo.itch.io/fire-worm, https://luizmelo.itch.io/medieval-king-pack-2, https://luizmelo.itch.io/huntress-2, https://luizmelo.itch.io/pet-dogs-pack, https://luizmelo.itch.io/dark-knight, https://luizmelo.itch.io/enemies-fantasy, https://luizmelo.itch.io/fantasy-creatures, https://luizmelo.itch.io/fantasy-creatures-2, https://luizmelo.itch.io/fantasy-martial-characters
- Wesnoth licence (README "License" section) and credits: https://github.com/wesnoth/wesnoth
- Universal LPC generator licensing: https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator
- Admurin, Enemy Galore I terms: https://admurin.itch.io/enemy-galore-1
- Calciumtrice: https://opengameart.org/content/animated-warrior, https://opengameart.org/content/animated-goblins
- Pixel Frog, Pixel Adventure 2: https://pixelfrog-assets.itch.io/pixel-adventure-2
- GrafxKid, Sprite Pack 8: https://grafxkid.itch.io/sprite-pack-8
- 0x72: https://0x72.itch.io/dungeontileset-ii
- Kenney licence: https://kenney.nl/support
- Excluded sellers' terms: https://clembod.itch.io/bringer-of-death-free, https://creativekind.itch.io/nightborne-warrior, https://rvros.itch.io/animated-pixel-hero, https://aamatniekss.itch.io/fantasy-knight-free-pixelart-animated-character, https://elthen.itch.io/2d-pixel-art-porcupine-sprites, https://craftpix.net/file-licenses/, https://szadiart.itch.io/, https://ansimuz.itch.io/warped-enemies-pack-2
