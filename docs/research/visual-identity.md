# A visual identity of our own

Researched on 2026-12-11. The question: what should HeroTokenBar look like so that it reads at a glance, feels like a game,
fits crisp pixel units on painted backdrops, suits a 440 by 720 point panel opened for a minute beside work, and is neither
RAID: Shadow Legends, AFK Arena nor Duelyst.

The owner's verdicts so far: the 2.x look (painted scenes full frame, big animated heroes, few frames) was "very beautiful but
nobody understands anything"; the first 3.0 kept it and was "a mess, unreadable"; the second 3.0 imitated RAID and AFK Arena
(navy panels with gold trim, gold gradient buttons, round side icons, a raised central tab, resource pills) and was "a
copy-paste". He wants mobile gacha clarity (big numbers, icons, portraits with rarity frames, few words) with an identity of
its own. He is color-blind on red and green.

Sources are listed at the end; each is quoted once at most.

## 1. What our own pictures say

**The art we have.** The backdrops (`Resources/Scenes/place/*.jpg`, `origin/*.jpg`) are loose painted concept art, very
saturated, built on warm light against cold shadow: amber shafts in blue caves (forge), cyan portals in teal ruins
(catacombs), a blue sky over green plains (wilds). Duelyst's concept artist names that rule himself: "A fight between warm and
cold tints". The citadel (`Resources/Town/base.jpg`) is violet-blue stone at night with amber windows, round-arched. The units
are crisp pixel art with dark outlines, about 100 px tall. The code already calls the menu bar hero's light a lantern
(`StatusItem`, `Ink.lantern` #FFCB7A).

So the color is in the art already. The chrome must stay out of its way and add one thing the art does not have: order.

**The rejected screen (chk-s1.jpg).** What makes it a copy is not one element but the whole kit: a slab of navy with gold
trim around every block, gold gradient buttons, a raised round central tab, pills of resources at the top, round icons on
the sides with red dots. It also has a second problem: every block is equally loud (gold everywhere), so a page has five or
six focal points and none wins.

**Mockup A, "chronicle".** The best hierarchy of the three: one big number, then the report, then three things to do, lots of
air. But it reads as a news app: the report is a sentence, no portrait, no game object, and the scene dissolves into a fade
with no edge. Keep its hierarchy and its calm; lose the sentence.

**Mockup B, "pixel frames".** The most game-like: stepped corners agree with the pixel units, the reward tiles (icon over
number) read at once, the orange active tab is clear. But every block wears the same violet frame on a violet ground: five
boxes of equal weight, no focal point, and it looks like a generic pixel UI kit rather than this game.

**Mockup C, "diorama".** The most beautiful, heroes big and alive. But text sits on the painting, so its contrast changes
with every place; the frosted cards are the look of an iOS widget, not ours; it is the 2.x layout again, which nobody
understood.

**What follows from the three.** The painting must be a bounded object (a window, a plate, a tapestry), never a background
behind text. The chrome needs a shape family of its own, not borrowed slabs. Each screen gets one focal point.

## 2. What other games teach

The Game UI Database (gameuidatabase.com, by Edd Coates) refused automated reading (HTTP 403), so its captures were not seen
for this note: open it in a browser to compare screens of the games below. What follows comes from the designers' words,
reviews and wikis.

| Game | What its interface does | What to take | What not to take |
|---|---|---|---|
| Into the Breach | Clarity decides the design: Subset would "sacrifice cool ideas for the sake of clarity every time"; mechanics too hard to show were cut; weapon tooltips are tiny animations, which Justin Ma found far better than text. | Show, do not tell: an effect as a small moving picture, a number on the thing it touches. | Its metal frames and mech palette. |
| Slay the Spire | Each enemy carries an icon of its next move with a number (intents); playtesters found the numbers made it more engaging. | The badge on the body: what someone will do, drawn over them, never in a list elsewhere. | Its hand-drawn card frames. |
| Sea of Stars | A caster shows a row of lock icons (one per damage type that breaks it) and a turn count; your skills carry the same icons. | One icon set used everywhere, so a match is seen, not read. | Its JRPG windows. |
| Balatro | The whole score is two big numbers in two colors (chips blue, mult red) that grow as you watch. | Big numbers that change in front of you. | Its felt, CRT and red: the owner cannot use red. |
| Hades | Boon rarity is the color of the boon's frame (common white, rare blue, epic purple, heroic red). | One frame family, repeated in every menu. | Rarity by color alone: it fails for the owner. |
| Darkest Dungeon | The art director also draws the UI ("draw UI art"), so frames, icons and heroes share one hand and one world. | Build the chrome from the game's own material (here: the citadel's stone and light). | Its gothic gloom. |
| Beastieball | One signature shape everywhere ("all parallelograms because they are the sportiest shape"), colors referenced from one small palette by index, game design restricted so the UI stays clear. | A signature shape that is ours, a palette held in one table. | The parallelogram: it is theirs. |
| Loop Hero | Dense pixel UI with a pixel font; praised for charm, but a reviewer found "Your eyes are constantly darting all around the screen". | Pixel crispness for icons. | A pixel font for reading, and many small panels at once. |
| Octopath Traveler | HD-2D: pixel sprites in lit 3D scenes; overseas demo players found its text hard to read and the team planned bigger text and more room. | Our exact mix (pixels in painted scenes) needs larger, plainer type than it seems. | Small ornate type on dark glass. |
| Dicey Dungeons | Bright and cartoon on purpose, "not a style you would probably associate with a roguelike"; every character the same die body, told apart by silhouette and color. | Daring to leave the genre's look; identity by silhouette. | Its candy palette. |
| 80 Days (inkle) | Jon Ingold: "UI design is a graphic design problem"; type and layout carry the identity. | Treat the panel as graphic design: grid, type scale, few colors. | Its travel-poster style. |
| Duelyst | Pixel units on painted, non-pixel battlefields and UI, a warm or cold palette per faction. | Nothing: we already use its units and backdrops, so its chrome would make us look like a re-skin. | Its dark glass panels, thin glowing lines, angular plates. |
| Rusty's Retirement, Ropuka's Idle Island | Idle games that live beside work: a "narrow horizontal bar" at the bottom of the desktop; "a playable sticker for your desktop" that you resize. Both are praised for being calm. | Proof that an idle game beside work wins by asking little; the screen says what happened, then gets out of the way. | Rusty's cramped UI, which reviewers asked to polish. |

Cobalt Core, Chained Echoes, Eastward and Backpack Hero were on the list; no designer writing about their interfaces was found,
so they are left to a look in the Game UI Database.

The CCG lesson from a Game Developer blog applies to all of the above: "Great UI is not noticeable". A dark, quiet base lets
bright art and pixel units carry the color; bright chrome in the periphery steals the eye.

## 3. Principles for a small game panel

1. **One focal point per screen.** The eye lands on one thing: the day's tokens on the home, the hero on a sheet, the shard on
   the summon page. Apple's widget guidance says it plainly for a small surface: show "essential information at a glance",
   only what serves the main purpose. Everything else is a step quieter in size, weight or light.
2. **Three levels of type, no more.** A hero figure (44 to 48 pt), secondary figures (20 to 22 pt), labels (11 to 12 pt caps,
   spaced). Body text at 14 to 15 pt only where a sentence is unavoidable. Octopath shows that pixel art tempts small text;
   resist.
3. **Numbers are the words of the game.** Tabular digits (`.monospacedDigit()`), one decimal on short forms (37.9M, 38.2K),
   the unit or suffix smaller and lighter, a sign on every change (+120, -3), right-aligned in columns. A number that changes
   counts to its new value once, in front of the player (Balatro).
4. **An icon is a noun, a number its amount.** Icon over or before a number, always together. One icon family, one grid, one
   stroke weight; the same icon on the button, the reward and the cost (Sea of Stars). Draw icons on a pixel grid (12 or 16
   px, scaled by whole numbers) so they agree with the units.
5. **Text never sits on a painting.** Paintings live in a frame; text sits on a flat ground with known contrast (at least 4.5:1
   for text, 3:1 for icons and frames). The painting can be seen around the text, never under it.
6. **Fewer boxes.** Group with space and a hairline, not a frame around every block. A frame is a promise that something
   inside is a thing (a hero, an item, a place); a section is not a thing.
7. **Color is the third cue, never the first.** The Game Accessibility Guidelines: "use colour as a back-up for another means
   of communicating the information"; Okabe and Ito: "Do not convey information in color only." For the owner's eyes there are
   roughly two hues left, blue and yellow, plus lightness. Checked with the Machado simulation for protanopia and
   deuteranopia: violet becomes blue (epic looks like rare), teal becomes grey (grove looks like void), amber, gold and
   orange collapse into one yellow (an action, a legendary and a loss look alike). So every meaning gets a shape or glyph
   first, a position second, a color third:
   - better and worse: blue and orange, with a sign or an arrow, always;
   - rarity: pips (the owner's rule), a frame material, then a color spread in lightness;
   - affinity: the glyph (wave, flame, leaf, eye) in its own badge shape, then the color.
   Test every screen with Sim Daltonism (a free Mac app) before showing it.
8. **Clarity limits design.** Into the Breach and Beastieball both cut mechanics the UI could not show. If a rule needs a
   paragraph on the panel, move it behind its "i" or simplify the rule.
9. **Pixels stay pixels.** Units drawn at whole-number scale only (one sprite pixel is 2, 3 or 4 screen pixels), no smoothing
   (`.interpolation(.none)`), on a flat or dark ground so their outlines read. Chrome is either crisp vector or true pixel,
   never a blurred mix.

## 4. Living in the menu bar

- **Calm.** Amber Case's calm technology: "Technology should make use of the periphery". Tara Matthews's research on
  glanceable displays asks for reading with "minimal interruption to their primary task". The game runs on the steward; the
  panel is a place to look, not a place that calls.
- **The first three seconds answer two questions:** what happened while I worked, and what waits for me. Everything else is
  one press away. Rusty and Ropuka prove the model: the idle part is the show, the decisions are few.
- **Update only on change.** Apple's Live Activities rule: "Update a Live Activity only when new content is available."
  Here: numbers count up once when the panel opens (from the last value seen), not continuously while it is open.
- **Motion with a budget.** Apple keeps widget and Live Activity animations within two seconds, to show a change. One
  constant motion at a time on screen: the heroes' idle loop. Lights and counts animate once. Everything still honors Reduce
  Motion.
- **The menu bar item** is already the first hero walking while tokens burn. Keep it a single figure; at most one extra
  state (a small lantern when something waits for a choice with a deadline). Apple asks for a plain symbol that works on
  light and dark bars, and the bar is 24 pt high: no numbers ticking there unless the player turns them on.
- **No alarm for what the steward can do.** A notification only for what truly waits on the player (a summon with a
  deadline), as Apple advises for alerts on Live Activities.

## 5. Three directions

All three keep the fonts (Marcellus, Barlow Condensed), the pixel units and the painted backdrops, respect the owner's rules
(tokens first in a low block, blue better and orange worse with a sign, rarity pips, black shapes for heroes never owned), and
drop RAID's kit: no gold trim, no gradient buttons, no pills, no raised round tab, no round side icons, no red dots.

### Direction 1: Lit Windows (recommended)

**The idea.** The panel is the citadel at night: dark stone and lit windows, and a lit window always means "something here is
for you".

**Palette.**

| Role | Hex | Use |
|---|---|---|
| Night | #120E1A | the page ground |
| Stone | #1D1829 | panels, the tab bar |
| Raised stone | #282138 | cards, pressed state |
| Mortar | #3B3250 | 1 pt hairlines, empty frames |
| Moonlight | #F3EFE7 | numbers, names, main text (15.1:1 on stone) |
| Mist | #ABA4BE | labels, secondary text (7.2:1) |
| Dusk | #6E6684 | disabled, decoration only (3.2:1, never small text) |
| Lamp | #FFD27A | the one action, what waits (12.1:1); text on it in #1A1222 (12.8:1) |
| Lamp glow | #FF9F43 at 35% | halo behind a lit thing, never a fill |
| Better | #58B6FF | with "+" or an up arrow (7.9:1) |
| Worse | #FF7A3A | with "-" or a down arrow (6.7:1) |

**Signature shape: the arch.** A round arch from the citadel's windows. The scene is an arched window; a hero's portrait is an
arched niche; the active tab sits in a small lit arch. Everything else is a plain rectangle with 4 pt corners. No ornament.

- **Panels**: few. Sections are separated by space and a Mortar hairline; a card (Raised stone, 4 pt corners) only for a
  thing you can press.
- **Buttons**: flat. The main action is a Lamp fill with dark text and its cost inside ("Summon ✦1"), plus a soft Lamp glow
  behind it: one per screen. Others: Raised stone with Moonlight text. Pressed: the fill darkens 8%, no bevel, no gradient.
- **Tabs**: five pixel glyphs with a word under each, on Stone. The active one sits in a lit arch (Lamp, its glyph in dark
  ink). Something waiting: a small lamp flame by the glyph, not a dot.
- **Portrait frame, the niche**: 72 by 92 (5 a row) or 92 by 116 (4 a row). A rectangle with a full round-arch top; the hero
  stands on the niche's floor at whole scale; rarity pips as small diamonds under the arch's crown; stars and level along the
  floor ("5★ 40"); the affinity badge in the lower left corner, the role glyph lower right. A hero never owned: a black shape
  in an empty Mortar niche, no name.
- **Rarity is metal, never light.** The niche's 2 pt outline and its crown take the rarity's metal, with a faint wash of it
  inside (12% at the top fading to none): common stone #6F6B7E (1 pip), uncommon bronze #B97E4A (2), rare steel blue #62C6FF
  (3), epic amethyst #7B4FE0 (4), legendary gold #E8B84A (5), mythic opal #FFFFFF with a pale sheen (6). These six stay at
  least 29 apart (CIE Lab) in simulated deuteranopia and protanopia, mostly by lightness; the pips carry it anyway. Glow is
  reserved for the lamp, so a legendary never looks like a button.
- **Affinity**: glyph in a shape: tide a wave in a circle (#4FA9FF), ember a flame in an upward triangle (#FF8A3D), grove a
  leaf in a lozenge (#5EE0C0), void an eye in a hollow ring (#7D7590, darker so it parts from grove by lightness).
- **Typography**: Marcellus for place names, hero names and page titles (sentence case, never for numbers); Barlow Condensed
  Bold for figures with tabular digits; Barlow Condensed SemiBold caps at 11 to 12 pt, spaced 8%, for labels; Barlow
  Condensed Medium 15 pt for the rare line of text.
- **Motion**: the heroes' idle loops are the only constant motion. When the panel opens: figures count to their value (up to
  1.2 s), new lit things light once (0.4 s fade of the glow). Tab change: a 0.15 s crossfade. Reduce Motion: none of it.

**The home (440 by 720).**

```
  0 ┌────────────────────────────────────────────┐
    │ 37.9M                      187M      523M  │  tokens, kept low: 44 pt, then 20 pt
    │ TOKENS TODAY               WEEK     MONTH  │  labels: 11 pt caps, Mist
 72 ├────────────────────────────────────────────┤  a hairline, no frame
    │     ╭────────────[ 9-3 ]────────────╮      │  the window, 416 by 224: a shallow arch,
    │     │    painted place, cropped     │      │  the stage in its keystone
    │     │    the team on the sill, x2   │      │
    │     │ The Crystal Depths       ⚡38 │      │  sill band: Marcellus 17, energy
296 │     └───────────────────────────────┘      │
    │ WHILE YOU WORKED · 2 h 14                  │
    │  ⚔ 12/14   ⛰ 9-1 to 9-3   ◉ +38.2K   ↑ +3  │  icon then figure, 22 pt, no sentence
400 │ FOR YOU                                    │
    │ ┌ ✦ 6 shards to open                   › ┐ │  lit: the one glow on the page
    │ ┌ ◆ Nocturne can gain a star           › ┐ │  Lamp icon, no glow
    │ ┌ ✓ 2 quests to claim                  › ┐ │
650 ├────────────────────────────────────────────┤
    │   ⌂       ☗       ⚔       ✦       ♜        │  tabs: the active glyph in a lit arch
720 └────────────────────────────────────────────┘
```

Nothing waits: the "For you" block says what comes next and when ("Daily quests return in 8 h"), in Mist, no glow anywhere.

**Learns from, without copying.** Darkest Dungeon (the chrome made of the game's own world, here the citadel); Beastieball (one
signature shape, one palette table); Slay the Spire and Sea of Stars (icon and number on the thing); Apple's widgets and calm
technology (one purpose, periphery); Duelyst's warm and cold rule (the art fights warm against cold, the UI stays neutral
violet stone and adds a single warm light).

**Risks.** Arches can turn churchy if decorated: keep them bare. The lamp is amber like RAID's gold buttons: it stays flat,
without trim, bevel or gradient, and only one per screen. Lamp, gold and orange collapse for the owner's eyes: they never
share a role (the lamp is a fill or a glow, gold a thin outline with pips, orange a signed number).

### Direction 2: Counters

**The idea.** The panel is a board game on a dark table: tokens become counters (the word means both), heroes are miniatures
on round bases, everything is punched cardboard with an ink outline.

**Palette.**

| Role | Hex | Use |
|---|---|---|
| Table | #221A17 | the ground, dark walnut |
| Card | #EFE4CC | tiles and cards, cream cardboard |
| Card shade | #DCCFB2 | secondary tiles, empty slots |
| Ink | #241C26 | text and outlines on card (13.1:1) |
| Soft ink | #6B5E5A | labels on card (4.9:1) |
| Shadow | #0E0A0A at 60% | hard offset shadow, 3 pt down and right, no blur |
| Saffron | #F2A93B | the main action, ink text on it (8.3:1) |
| Better on card | #1F5FB8 | with a sign (4.9:1) |
| Worse on card | #9E4514 | with a sign (5.0:1) |
| Counters | gold #F2C14E, crystal #62C6FF, energy #FFE27A | resource chips |

- **Panels**: cream tiles, 4 pt corners, 2 pt Ink outline, the hard offset shadow. Dark text on light reads best at small sizes,
  and few gacha games use it.
- **Buttons**: a tile in Saffron; pressed, it drops onto its shadow (moves 2 pt down-right, the shadow shrinks).
- **Tabs**: five round counters lying on the table along the bottom; the active one is flipped (filled Saffron, glyph in Ink).
- **Portrait frame, the miniature**: a cream card; the hero stands on an elliptical base whose rim takes the rarity color,
  pips printed on the base's front; the affinity is a small round counter at the top left with its glyph; level at the top
  right; stars along the card's foot. A hero never owned: a black shape on a bare grey base.
- **Rarity**: the base rim and pips, same six metals as Direction 1 but darkened to read on cream.
- **Affinity**: glyph on a colored counter, the counter's edge notched differently per affinity (smooth, toothed, scalloped,
  hollow) so it reads by touch-like shape.
- **Typography**: Marcellus in Ink on cream for names and titles; Barlow Bold in Ink for figures; Barlow SemiBold caps in Soft
  ink for labels.
- **Motion**: rewards drop onto the table as counters and stack (0.25 s, one small bounce), once on open; a tab counter flips
  (0.2 s). Heroes idle.

**The home.** Tokens on the first tile: a stack-of-counters icon and 37.9M in Ink, week and month on two small counters at the
right. Then the place printed as a board tile (the painting with a 6 pt cream margin and an Ink outline), the team standing on
bases along its foot, the stage on a round counter in its corner. Then the report as four counters dropped in a row (wins,
stage, gold, levels). Then "Your move": up to three cards, the first with the Saffron button. Five counters at the bottom.

**Learns from, without copying.** Board games (physical, legible objects); Balatro (tactile chunky controls, numbers that
grow); Dicey Dungeons (leaving the genre's dark look on purpose); Slay the Spire (badges on bodies). Not Balatro's felt nor
its CRT.

**Risks.** Cream is bright in a dark menu bar at night: it would need a dimmer night variant (Card #CFC3A8). It can look like
a toy; the painted plates must stay large to keep the fantasy. More to draw (outlines, shadows on every tile).

### Direction 3: Banners

**The idea.** Every hero and faction flies its colors: the interface is heraldry, flat tinctures and cloth, with color always
doubled by the hatching heralds invented to print colors without ink.

**Palette.**

| Role | Hex | Use |
|---|---|---|
| Sable | #141218 | the ground |
| Cloth | #23202B | banners, panels |
| Argent | #F1EEE8 | text (13.8:1 on cloth) |
| Dim argent | #A9A3B5 | labels (6.5:1) |
| Or | #F0B43C | the main action, Sable text on it (9.8:1) |
| Azure | #5AA2F0 | tide, better (6.0:1), hatched with horizontal lines |
| Tenné | #E8843A | ember, worse (5.9:1) |
| Vert | #3FC7A6 | grove (7.6:1) |
| Purpure | #8E6BD1 | epic, accents (3.9:1, not for text) |

- **The rule of tincture as a contrast rule**: heralds forbid "metal should not be put on metal, nor colour on colour", so
  that arms stay identifiable. Here: light (Or, Argent) only on dark cloth, dark only on Or.
- **Hatching doubles color**: the Petra Sancta system (1638) shows tinctures as patterns: dots for gold, horizontal lines
  for blue, and so on. Large affinity and faction fields carry their hatch at 1 px on the pixel grid; small badges keep only
  the glyph.
- **Panels**: hanging cloths: a thin rod line on top, straight sides, a notched (swallowtail) bottom edge for things you can
  open, straight for plain sections.
- **Buttons**: a short Or pennant whose swallowtail points right, "go"; others in Cloth with an Argent outline.
- **Tabs**: a rod across the bottom with five short flags; the active one hangs longer and turns Or.
- **Portrait frame, the gonfalon**: a vertical banner on a rod; the hero stands in the cloth; the two tails below the feet hold
  the affinity glyph (left) and role glyph (right); rarity pips are studs on the rod; the cloth's edge stripe is the rarity's
  tincture. A hero never owned: a black shape on a furled grey banner.
- **Typography**: Marcellus caps, spaced, for titles (it reads like an inscription); Marcellus sentence case for names; Barlow
  for figures and labels.
- **Motion**: a banner unfurls once when its page opens (0.3 s); the active tab's flag stirs once when chosen. No constant
  sway.

**The home.** Tokens on a long horizontal standard at the top, figures in Argent. The place as a tapestry hanging from a rod,
the stage on a small pennant at its corner, the team in front of it. The report as four small hatched fields with icon and
figure. "For you" as Or pennants pointing right. The rod of five flags at the bottom.

**Learns from, without copying.** Heraldry itself (centuries of identity read at a distance); the Game Accessibility
Guidelines (pattern with color); Beastieball (a signature shape, here the swallowtail); Darkest Dungeon (a period material,
not a generic one).

**Risks.** Fantasy cliché, and shields or banners are common in clan screens: keep to gonfalons and pennants, never shields.
Hatching at small sizes is noise: only on fields larger than 24 pt. Thirteen factions need thirteen distinct banners, which
is work.

## 6. The choice

**Recommended: Lit Windows.** Why:

1. It grows from our own art: the citadel already is violet stone with amber windows, and the menu bar hero already walks by a
   lantern. Nothing in it comes from RAID, AFK Arena or Duelyst.
2. Its one metaphor solves the reading problem: light means "for you". On any page the eye goes to the one lit thing; the rest
   is calm stone. That is the focal point the three mockups and the rejected screen lacked.
3. Dark stone suits a panel opened beside a dark editor at any hour, and makes the pixel units' outlines and the saturated
   paintings stand out without frames around everything.
4. It keeps mockup A's hierarchy, mockup B's crisp edges (pixel glyphs, whole-scale units) and mockup C's presence of the scene,
   but bounded in a window.
5. It is the lightest to build in SwiftUI: an arch `Shape`, hairlines, one glow, flat fills. It replaces `.slab()`,
   `.stone(.main)`, `Heading` and `ResourceBar` rather than adding to them.

Counters is the bold alternative if the owner wants something more toy-like and the highest text contrast; Banners if he wants
more fantasy color. Both are original; both cost more drawing.

**Its six rules.**

1. Light means "for you": only what waits for the player glows, in Lamp; one lit thing leads each screen; the rest is unlit
   stone.
2. The arch is the signature: the scene window, the hero niches, the active tab. No trim, no gradient, no pills, no frames
   around sections.
3. A painting is always inside a window, never under text; text sits on stone.
4. Numbers speak first: one 44 to 48 pt figure per screen in Barlow with tabular digits, then 20 to 22 pt, then 11 to 12 pt
   caps labels; every change signed, blue better, orange worse.
5. Rarity is metal plus pips, never light; affinity is glyph plus shape (wave circle, flame triangle, leaf lozenge, eye ring),
   color third. Checked in simulated deuteranopia and protanopia.
6. Calm motion: only the heroes move all the time; figures count and lights come on once when the panel opens (1.2 s at
   most); Reduce Motion turns it all off.

**Next step.** Draw the home and the heroes grid in Lit Windows (both languages, `--shots`), next to Counters' home, and show
the owner both before touching other pages.

## Sources

- Into the Breach, Justin Ma on UI: https://www.gamedeveloper.com/design/-i-into-the-breach-i-dev-on-ui-design-sacrifice-cool-ideas-for-the-sake-of-clarity-every-time-
- Beastieball's visual language (Gregory Lobanov): https://www.gamedeveloper.com/art/deep-dive-developing-a-clear-and-consistent-visual-language-in-the-ui-of-beastieball
- inkle on 80 Days' interface: https://www.vice.com/en/article/the-makers-of-mobile-hit-80-days-on-the-importance-of-amazing-ui-852
- Darkest Dungeon II, Chris Bourassa's role: https://www.gamedeveloper.com/design/how-a-theme-of-a-road-trip-from-hell-would-shape-darkest-dungeon-ii
- Slay the Spire, intents: https://en.wikipedia.org/wiki/Slay_the_Spire
- Sea of Stars, locks: https://seaofstars.fandom.com/wiki/Combat
- Balatro, chips and mult colors: https://pixeltwelve.com/guides/balatro-chips-mult-scoring-guide
- Hades, boon rarities: https://hades.wiki.fextralife.com/Boons
- Loop Hero preview (Impulse Gamer): https://www.impulsegamer.com/loop-hero-preview-a-loop-of-intrigue/
- Octopath Traveler demo feedback (Famitsu, translated): https://nintendoeverything.com/project-octopath-traveler-devs-on-the-games-origins-demo-feedback-and-improvements-more/
- Dicey Dungeons, Road to the IGF: https://www.gamedeveloper.com/disciplines/road-to-the-igf-cavanagh-houston-dobbe-s-i-dicey-dungeons-i-
- Anton Fadeev, the art of Duelyst: https://80.lv/articles/anton-fadeev-the-art-of-duelyst
- Duelyst review (PC Gamer): https://www.pcgamer.com/duelyst-review/
- Contrast and focus in a CCG's UI: https://www.gamedeveloper.com/design/contrast-and-user-focus-in-ui-design-for-an-online-ccg
- Rusty's Retirement: https://en.wikipedia.org/wiki/Rusty%27s_Retirement
- Rusty's Retirement review (GAMINGbible): https://www.gamingbible.com/reviews/rustys-retirement-review-240318-20240426
- Ropuka's Idle Island: https://store.steampowered.com/app/3416070
- Calm technology principles (Amber Case): https://calmtech.com/
- Matthews, Forlizzi, Rohrbach, Designing Glanceable Peripheral Displays (2006): https://www2.eecs.berkeley.edu/Pubs/TechRpts/2006/EECS-2006-113.html
- Apple HIG, widgets: https://developer.apple.com/design/human-interface-guidelines/widgets
- Apple HIG, Live Activities: https://developer.apple.com/design/human-interface-guidelines/live-activities
- Apple HIG, the menu bar: https://developer.apple.com/design/human-interface-guidelines/the-menu-bar
- Game Accessibility Guidelines, color: https://gameaccessibilityguidelines.com/ensure-no-essential-information-is-conveyed-by-a-colour-alone/
- Okabe and Ito, Color Universal Design: https://jfly.uni-koeln.de/color/
- Sim Daltonism: https://michelf.ca/projects/sim-daltonism/
- Rule of tincture: https://en.wikipedia.org/wiki/Rule_of_tincture
- Hatching in heraldry: https://en.wikipedia.org/wiki/Hatching_(heraldry)
- Game UI Database: https://www.gameuidatabase.com/
- Contrast ratios and color-blind separations in this note were computed with the WCAG 2 luminance formula and the Machado
  (2009) simulation matrices at full severity, CIE Lab distances.
