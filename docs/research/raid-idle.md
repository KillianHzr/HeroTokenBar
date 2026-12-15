# Raid's decisions when battles play themselves

The question (2026-12-11): in RAID: Shadow Legends, which decisions make the game deep, and how does each stay meaningful in
HeroTokenBar, where the steward fights every battle and the owner only opens the panel now and then to look and decide?

Read with `docs/design/3.0.md` (our game) and `docs/research/raid-mechanics.md` (Raid's numbers). This file does not repeat the
numbers; it is about choices. Sources are listed at the end; reddit refuses automated readers, so "how players actually play"
comes from the Plarium forum, the guide sites' progression pages and their comment threads.

## In short

- **Raid's depth is not in battles.** Most players auto almost everything: Multi-Battle replays a won stage up to a count, a
  queue swaps in fresh food, auto-sell drops gear by rank, Quick Battle replays the Clan Boss without watching. What they decide
  is before the battle: whom to build, which team for which boss, which stats on whom, where the energy goes, when to open shards.
- **What makes those decisions matter is that the content refuses to be passed by power alone.** Every dungeon boss, Doom Tower
  boss and Faction Wars keeper has one mechanic that a specific effect, stat or roster answers (a shield broken by a number of hits,
  a boss that heals, damage reduction until MAX HP is destroyed, a Hex only Provoke stops, a faction-only team). A wall the player
  can grind past is not a decision; a wall only a different team, stat or hero passes is.
- **For us:** the steward should take every choice a rule can make without loss (energy routing, push or farm, keys, food, gear
  equip/upgrade/sell, masteries, books, ascension, hall, market, claims). The player keeps five: **whom to build next, which team
  answers a wall, what each built hero must reach (speed, accuracy), when to open shards, whether to commit to a fusion.** The
  panel's job on each check-in is to say where the steward is stuck, why, and what would pass it.
- **What we lack most:** bosses with named mechanics (ours are mostly stat checks, so every wall is "more power", which time solves
  on its own), a wall report that explains a loss, and a focus list. A simulated month (section 4) shows walls lasting days with no
  word on screen, a colossus level the steward never tries again once failed, and three gear dungeons the default programme never
  visits. What we have too much of: decisions that are not decisions (the simulated player in `HeroSim` makes all of them with
  one-line rules), and about twenty-five saved teams.

## 1. The decisions of a Raid player, ranked

Ranked by how much a wrong choice costs and how often guides and forum threads come back to it. "Rule?" says whether a fixed rule
makes it about as well as a good player.

| # | Decision | Why it matters | How often | Rule? |
|---|---|---|---|---|
| 1 | **Whom to build** (who gets the 6th star, the books, the masteries, the potions) | Every growth resource is scarce: one 6-star costs about 100 three-star food and 3,400 energy of XP. HellHades: build your first five rank 6 champions as one team, not in isolation; focus one carry first. Inteleria: early game is one starter brought to level 60, 6 stars and full masteries. Wrong picks cost weeks. | a few times a month | No: it is taste plus a forecast of which walls come next. A rule can rank candidates. |
| 2 | **Team for a given content** (role coverage, the boss's counter) | Every boss guide is a list of needed effects, not of needed power. The Fire Knight 17 thread (stuck for months) ended by swapping heroes (Alure, Coldheart, Ronda, Scyll, High Khatun), not by grinding. HellHades' core team covers damage, heal or protection, revive, speed and turn meter, control, Decrease ATK and DEF. | each new wall | Partly: a solver can propose; the player confirms because it moves resources. |
| 3 | **Gear: what stats each built hero must reach, and who gets the best pieces** | Speed decides who acts, and "more speed usually means more turns": 140 to 170 early, 180 to 220 mid, 250+ for arena openers (HellHades). Accuracy decides whether debuffs land (the FK thread aims at 220). Stats beat sets (HellHades tip 10; Inteleria's gear tier list). Players hand allocation to an optimizer that takes **minimum stats and priorities per champion**: the human decision is the target, the solver does the rest. | when a hero is built or a wall is stat-shaped | Allocation yes, targets no. |
| 4 | **Where the energy goes, and when to move on** | Food on Brutal 12-3, gear in dungeons, scrolls in the labyrinth, potions in keeps. HellHades: do not overfarm Dragon or low stages early; dedicated gear farming once the core clears stage 20; double-dip events. | weekly | Mostly: a goal ("gear", "growth") plus "safest won stage" covers it. |
| 5 | **Timing of scarce currencies** | Shards pulled outside 2x events waste value (HellHades mistakes); silver saved for gear-upgrade events; shards and silver saved for fusions (Inteleria mid game). | around events | A default "save for the summoning week" works; the opening itself is a ceremony. |
| 6 | **Keyed bosses: difficulty and team** (Clan Boss, Doom Tower, crypts) | The Clan Boss is a long puzzle: survive to turn 50, damage scales with every upgrade, its affinity changes at 50% HP (Spirit lowers speed, the hardest). Unkillable teams fail on "missing a single speed value" (DeadwoodJedi). | rarely changed, often looked at | Picking the difficulty, yes; building the team, no. |
| 7 | **What to keep** (heroes as food, gear to sell) | "Epics are different. Keep them." (niche skills such as Heal Reduction, Provoke matter later). Gear: sell flat main stats, 4 stars and below, epics with two flat sub-stats; roll to 12, keep only double rolls (HellHades cleansing). Players run RSL Helper mostly for its sell rules. | constantly | Yes, with "never feed" and "never sell" locks. |
| 8 | **Skills and masteries** | Book only the skills that matter (cooldown or debuff chance on the hero's job); full masteries on the first rank 6, Warmaster or Giant Slayer for the Clan Boss. Skill instructions (Opener, 1st to 3rd choice, Don't use) are the only control a player has over auto battle, and they matter for tunes. | when a hero is built | Yes, by role presets; instructions only for keyed bosses. |
| 9 | **Fusions** | A month of events turns into one Legendary; costs food, potions, silver. Commit or skip is a real choice; the doing is chores. | monthly | Commit: no. Doing: yes. |
| 10 | **Arena team and leader** | A speed race: the side that acts first usually wins; a speed aura on the leader adds about 20 to 30% (23% for the guide's example); the second hero must not be "cut in" (HellHades). | rarely | Mostly a consequence of decision 3. |

What players complain about tells what to automate: changing gear costs silver and time (HellHades' "silver wall"), dailies across
many modes feel like management, gear filters and presets are poor, and new players want explanations of speed, turn meter and
team building (EarlyGame's list of most requested changes). The things they defend are the team puzzles and the long build of a
roster.

## 2. How the content forces those decisions

Raid's walls come in five kinds. Only the last four ask for a decision; the first is passed by time.

| Kind | What passes it | Raid examples |
|---|---|---|
| **Power** | more levels, ranks, gear: time | Campaign difficulties; early dungeon stages; Doom Tower Normal (mainly a gear check, says Inteleria) |
| **Stat threshold** | a number on some heroes: speed, accuracy, resistance, HP | Clan Boss tiers (ACC 140 at Brutal, 220 at Ultra-Nightmare); Iron Twins (SPD 250 / ACC 375 / RES 505 at 13 to 15); Faction Wars 21 (about +300 RES); arena (act first) |
| **Mechanic** | a specific effect or way of hitting | Fire Knight's shield (10 hits at stage 20, 12 at 25); Spirit keep (heals 50% a turn: Heal Reduction); Scarab King (90% less damage until MAX HP destroyed: Destroy); Magma Dragon (Hex: Provoke); Nether Spider (unresistable Poison: cleanse); Dreadhorn (Bombs: Decrease ACC); Doom Tower Hard (a strategy check, says Inteleria) |
| **Roster width** | owning enough heroes of a kind | Faction Wars (only that faction, 5 seats for 3 stars, stage 14 a hard step and 13 the first useful target); Doom Tower secret rooms (only Rares, one affinity); Clan Boss affinity after 50% |
| **Tune** | turn order between heroes and the boss | Clan Boss unkillable teams (1:1, 4:3, 2:1 ratios); arena openers |

The boss mechanics, as the guides describe them today:

| Content | Mechanic | What it asks for | Kind |
|---|---|---|---|
| Dragon | Inhale drains a hero's turn meter and arms an AoE stun unless a damage bar breaks before its next turn; immune to speed and turn meter control | Burst damage in the window, Poison ("particularly effective against the Dragon"), Decrease DEF, sustain | Mechanic + damage |
| Ice Golem | Strikes the whole team at 80/60/45/30/15% HP; each living minion makes it worse; dead minions return | Poison and Burn (they do not trigger it), Decrease ATK, shields, revive, killing minions before a threshold | Mechanic |
| Fire Knight | Shield cuts damage 80% and blocks debuffs until broken by N hits; each of his turns with the shield up hurts and heals | Multi-hit heroes, ally attack, turn meter reduction, Decrease SPD, enough damage before the shield returns | Mechanic (the classic team wall) |
| Spider | Summons up to 10 spiderlings and eats them for +10% ATK and 3% HP each; immune to Heal Reduction | Turn meter control, Decrease SPD, HP Burn, controlling (not killing) the adds | Mechanic |
| Stage 21 to 25 | "Almighty" passives: MAX HP damage capped at 10% a hit, turn meter reduction halved | A strategy that worked at 20 stops working | Mechanic (late) |
| Clan Boss | Survive to turn 50; affinity debuff after 50% HP; stun on the weakest affinity | Damage over time, Decrease DEF and ATK, buff uptime timed to its turns | Stat + tune |
| Doom Tower | One named counter per boss (above), 10 floors between them | That counter, or no clear | Mechanic |
| Faction Wars | Faction-only teams; keepers at 7, 14, 21 (stun all but one, steal buffs and swap HP, minions you must not kill, burn when hit, Provoke and freeze on hit) | Five geared heroes of each faction, resistance | Roster + mechanic |
| Arena | The defense acts first if faster | Speed on the leader and the booster | Stat |

Why it works: every mechanic names its answer, so "what do I need for X" drives summoning, building and gear; old heroes with one
niche effect stay useful; and the player always knows what the next goal is. Mid-game advice says exactly that: "get
farming stage 13 with most factions asap" (forum), build teams for Spider 20 and Fire Knight 20 (Inteleria), then the
highest Clan Boss.

## 3. Each decision in an idle game

Principles first, from Raid and from idle games that already solved "the game plays itself":

- **Automate only what has been won.** Raid lets Multi-Battle replay only a stage already beaten, and unlocks Quick Battle on a
  Clan Boss difficulty only after one key reached the top chest. Our steward already falls back to the furthest won stage.
- **Push, fall back, try again.** Clicker Heroes' progression mode pushes to the next zone until a boss fails, then drops back one
  zone and farms. Our steward does this (`note(lost:)`, retries the campaign stage after 12 farm fights, the spire after a key's time); what is missing is saying
  so on screen.
- **Progress sets the income.** AFK Arena's idle chest pays by the highest stage cleared, so the next stage is always worth
  pushing. Ours: a higher won stage pays more per energy; the wall card should say what passing it is worth.
- **Show who wins where you lose.** AFK Journey's battle records show the teams and formations other players used on a stage, often
  at lower power. We have no other players, but the rules are deterministic: the steward can try candidate teams on the stage in
  simulation and propose the one that wins.
- **The player sets goals, the automation sets moves.** Idle Champions' Modron core resets "when you get to a level that you
  specify" with a saved formation; the HellHades optimizer takes minimum stats and priorities and finds the gear. Neither asks the
  player to move pieces.
- **Say whether waiting will pass a wall.** Idle-game writing on walls (Pecorella's "math of idle games", developer post-mortems)
  agrees that a slowdown the player cannot read becomes the moment he quits. The panel must say "time passes this in about two
  days" or "time will not pass this: it needs X".

### 3.1 Decision by decision

| Decision | The steward does | The player decides | The panel says on return |
|---|---|---|---|
| **Whom to build** (focus) | Gives XP (training seats), food, potions, books, scrolls and the best gear to the focus first, then the teams. Ranks fodder. Proposes candidates: heroes whose kit answers a current wall, by rarity and stars. | Picks up to three focus heroes; nothing else is needed. Default when he does not: the strongest team hero not yet at 6 stars. | "Focus: Ysolde 5 stars 47/50, a star in about 2 days. Next candidate: Bram (has Provoke: the spire's floor 40 needs it)." |
| **Team for a wall** | Composes every team by itself from owned heroes (best power plus the venue's counter). When walled, tries candidate teams in simulation (same `Dice` seed, so it is a fair test) and keeps the best. | Accepts or refuses a proposed swap when it takes a hero from another team or the focus; pins a hero he wants. | The wall card (3.2): where, since when, why, what would pass it, one button "Try this team". |
| **Stat targets** | Equips, upgrades and swaps gear to reach each built hero's targets, then maximises power. Sells by rules. | Picks a role preset per focus hero ("fast opener", "debuffer: accuracy", "tank", "damage") or edits two numbers (speed, accuracy). | On the hero: "Speed 176 / 190: two pieces short; the boots at +8 would give +9 at +12." |
| **Where energy goes** | Splits energy by goal, pushes then farms, uses keys before they overflow (already in `tend`). | One goal for the week: growth (food, XP), gear (a dungeon), potions, balanced. Optional per-mode shares for those who care. | "Since 9:10: 142 battles. Campaign Brutal 9-2 farmed 96 times; Cinders 11 cleared, 12 walled." |
| **Shards** | Keeps them by default when a summoning week is near; opens nothing. | Opens shards (the ceremony), or turns "save for the summoning week" off. Pity counters shown. | "12 Ancient shards. The summoning week starts Monday: odds double." |
| **Fusion** | Collects parts, ranks and ascends them once the player has committed. | Commits or skips; a default at the deadline (skip unless half the parts are owned). | "Fusion: 2 of 4 parts, 9 days left. Commit?" |
| **Keyed bosses** | Picks the colossus level that pays the best chest, climbs the spire one floor a key, runs trials by faction. | Nothing, unless walled. | "Colossus Brutal: chest 4 of 6, 1.9M of 2.4M. Your team dies at turn 31." |
| **Keep or sell** | Rules: never feed an epic or better unless the player allows; sell gear by stars, rarity and flat sub-stats; keep speed boots. | Locks a hero or a piece; changes the rule's threshold in settings. | Nothing, unless storage fills. |
| **Skills, masteries, ascension, hall** | Books cooldowns first on the focus and the teams; masteries by role preset; ascends when potions suffice; raises the hall for the teams' affinities, accuracy and resistance first. | Nothing by default; can change a hero's preset. | A line in the deeds, not a decision. |
| **Arena** | Fights the easiest rivals with tickets, refreshes the list. | Nothing. | "Arena: Silver 2, 7 of 10 lost: rivals act first (their lead 190 speed, yours 162)." |

### 3.2 The wall report

A venue has one of four states, shown on its card and on the home page: **climbing** (won a new stage recently), **farming** (by
the programme), **walled** (the next stage lost N times, since a given time), **waiting** (keys or energy out). A wall is declared
after three losses on the same stage at least an hour apart (or two keyed tries), when the team's power has not grown more than a
few percent between them. Only walled venues get a card, at most three on the home page, the oldest first.

The battle film (`BattleOutcome.beats`) already records skills used, damage, heals, effects placed and resisted, falls and turns:
five of the six causes below can be read from it; the mechanic flags need beats of their own. From the last losses on the stage,
score the six causes and show the top one or two:

| Cause | Measured from the battles | Fixes, in this order |
|---|---|---|
| **Out-lasted** (the team dies) | wiped at turn T; the foe skill that dealt most damage; heals and shields given | owned healer or shield not in the team; Decrease ATK on the boss; HP and DEF gear |
| **Damage short** (time out, or the boss heals more than it loses) | boss HP left; boss healing; damage per turn | a poisoner or a %HP hitter; Decrease DEF; Heal Reduction; ATK and crit gear |
| **Outpaced** | foe turns per team turn | speed targets on the leader and booster; a speed aura leader; turn meter reduction |
| **Resisted** | debuffs landed / tried, team ACC against foe RES | accuracy targets; the hall's accuracy; a hero whose debuff cannot be resisted |
| **Mechanic unanswered** | the boss's own flags: shield hits landed before it acted, adds eaten, threshold strikes, revives, marks | the named counter (multi-hit, turn meter control, Provoke, cleanse, Destroy...) |
| **Seats short** | heroes allowed in a locked venue < seats | heroes of that faction or rarity: owned but unbuilt first, then where they come from |

Each fix is ranked by what the player owns: a hero already owned (named), then gear or growth already possible (named), then what
to summon or fuse (an effect and where it comes from; never-owned heroes stay black shapes without a name, the owner's rule). Each
card ends with an estimate: **"power alone reaches this stage's tier in about N days at your pace"** (from the power trend), or
**"power alone will not pass this"** when the cause is a mechanic, a lock or a resisted debuff.

Examples of cards (the screen shows them in a few words with icons; the "i" holds the rest):

- "Campaign Brutal 9-3, walled 3 h (6 tries). The boss heals a third of its life each turn. Heal Reduction stops it: Thorn has it,
  not in the team. [Try Thorn] Meanwhile the steward farms 9-2."
- "Cinders 12, walled 1 day. His shield takes 8 hits; your team lands 5 before he acts. Multi-hit heroes: 2 owned (one at level
  20, can be the focus). Or slow him: Decrease SPD. Power alone will not pass this."
- "Spire floor 40. The boss marks a hero and ignores his defense; only Provoke stops it. You own no hero with Provoke: Ancient and
  Void shards can give one (4 shapes in the index)."
- "Trial of the Wanderers 14: 3 Wanderers for 5 seats. Each new Wanderer adds a seat; Ancient shards give them."
- "Colossus Brutal, chest 4 of 6: 1.9M of 2.4M. The team dies at turn 31, stunned healer first. +25% life or Decrease ATK would add
  about 8 turns."

The home page then reads: tokens first (unchanged), what the steward did since the last look (the deeds), the walls (0 to 3
cards), the ceremonies (shards, fusion), the focus. A check-in is "read, accept one suggestion, open shards": two to five minutes.

## 4. Our systems: too many, too fiddly, missing

What a simulated month shows today (`swift run -c release HeroSim 30 300 7`, one seed, 300 M tokens a day; the sim's player
checks in twice a day and never changes the programme):

- **Walls exist but say nothing.** The campaign goes from Hard 9-1 (day 7) to Hard 10-6 (day 21), twelve stages in two weeks, then
  reaches Brutal 6-4 by day 30. The spire stands at floor 39 from day 10 to day 14 and at floor 49 from day 21 to day 30 (boss
  floors 40 and 50). Nothing on screen tells the player why, or whether waiting will do.
- **One wall is never tested again.** The colossus record for Hard stays at no chest from day 2 to day 30. The steward tries a
  level once; if the best damage gives no chest, `tend` skips that level for good (`Steward.swift`, the colossus `last(where:)`),
  so a stronger team never gets a second try. A wall must be re-tried when the team's power has grown.
- **Most bosses are never met.** The default shares (campaign 0.6, wyrm 0.2, keeps 0.2) leave the golem, the knight, the swarm and
  the labyrinth at stage 0 after 30 days. Their bosses could carry the best mechanic walls, and the player never sees them unless
  he edits the shares. The weekly goal (3.1) should rotate the gear dungeons, or the steward should open each one.

### 4.1 Decisions that are not decisions

`Sources/HeroSim/main.swift` plays the "player" twice a day with one-line rules: open every shard, fuse, ascend and book and master
every campaign hero, build every hall level, put the four strongest in every team, train the two rarest. If a rule plays the
player's part at no loss, it is the steward's job, and `Decision.swift` should not list it as waiting for the player. Today it
lists ascension, books, the hall, a free training seat and rank-ups.

| System | Verdict | Why |
|---|---|---|
| Ascension, books, masteries, hall, training seats | **Steward** (role presets, focus first), a line in the deeds | A rule makes them as well as the player; Raid players follow fixed advice (cooldowns first, Warmaster for the boss). |
| Gear equip, upgrade, sell | **Steward**, by targets and rules; the gear page stays for those who like it | The most automated part of Raid by its own players (optimizer, RSL Helper); the most complained-about chore. |
| Market (6 offers a day) | **Steward** buys by rule (spirits, shards, books), or fewer offers | A daily shop is a chore in a check-in game. |
| About 25 saved teams (campaign, 5 dungeons, the keeps, colossus, spire, arena, 13 trials, training) | **Steward composes them all**; the player pins heroes only where he wants | 13 trial teams of 5 is Raid's widest roster puzzle, but choosing them by hand is bookkeeping; the decision is whom to build. |
| Four keeps and the labyrinth | **Steward**, under the weekly goal | They pay growth the steward spends itself. |
| Arena | **Steward**; keep as the medal source | Against generated rivals it is a speed check, no choice left once speed targets exist. |
| Quests, missions, calendar, tournaments | Already automatic; keep | They pay for what the steward does anyway, as in Raid. |
| Rank-ups of fodder | Already automatic; add "never feed epics" by default | "Epics are different. Keep them." |

What stays the player's: the focus, accepting a team for a wall, role presets of the focus, shards, fusions, the weekly goal.

### 4.2 Missing

1. **Bosses with named counters.** Ours are mostly stat checks: the dungeon bosses have one or two effects (`Dungeon.rules`: the
   wyrm's Defense Down, the golem's reflect and regeneration, the knight's Block Damage and counterattack, the swarm's poison and
   Heal Reduction), the spire's bosses are roster bosses with their own kits, the trials' bosses are faction heroes with a boss
   flag, the campaign has none. So every wall is a power wall, which the steward passes by waiting, and there is nothing to decide.
   Give each a mechanic in the effects we already have, and a counter already present in kits:
   - Knight: a shield of N hits (8 + stage / 3) that blocks damage and debuffs, back on each of his turns: multi-hit, turn meter.
   - Golem: strikes everyone at five HP thresholds, worse per living guard, guards return: poison, burn, Decrease ATK, revive.
   - Swarm: eats its brood each turn for ATK and HP: turn meter control, Decrease SPD, burn.
   - Wyrm: a damage bar each third turn, a team stun if not broken; immune to turn meter control: burst, poison.
   - Keeps: one healing keeper (Heal Reduction), one punishing heroes without buffs (a buffer).
   - Spire bosses every 10 floors, rotating monthly: Hex (Provoke), 90% less damage until 40% HP is destroyed (%HP hitters), revive
     (Block Revive or burn), unresistable poison (cleanse), bombs (Decrease ACC). Raid's list maps onto effects and actions we already have (hex, provoke,
     bomb, accuracy down, cleanse, revive, hits scaled on the target's health); only Block Revive is missing.
   - Trials: a keeper per stage 7, 14, 21 with Raid's crypt keepers' patterns (stun all but one; guards not to be killed).
   - Campaign: one chapter boss in three with a mechanic, so the first walls arrive in the first week.
   - Stages 21 to 25: Raid's "almighty" passives (turn meter reduction halved, %HP damage capped) for late walls that reshape teams.
2. **The wall report** (3.2): venue states, diagnosis from recorded battles, fixes ranked by what is owned, the time estimate.
3. **A focus list** and resources routed to it (today `tendGear` serves the campaign and wyrm teams, `bench` the training seats).
4. **Role presets and stat targets** for `outfit`, which today maximises `Sheet.power` only. A preset is a target speed and
   accuracy plus a weight; the solver is the existing outfit loop with a constraint.
5. **Team scouting**: when walled, simulate a handful of candidate teams on the stage (owned heroes with the counter effect swapped
   in) and keep the best. Deterministic, run in the background, bounded to a few fights per hour.
6. **A Colossus affinity switch at half life**, as Raid's, with its debuff (Spirit: Decrease SPD), so resistance and a second
   affinity of heroes matter for the daily boss.
7. **Never-feed defaults**: epics and up, and the only owned hero with a given counter effect (Provoke, Heal Reduction...).

Not to add, on purpose: exact speed tunes (a turn order puzzle needs a player at the board; targets cover most of it), skill
instructions (optional later, for the colossus only), live arena, clan duties, manual gear sets.

## 5. Sources

Raid, how players decide:

- HellHades, 10 early game progression tips: https://hellhades.com/10-early-game-progression-tips-in-raid/ ("Epics are different. Keep them.")
- HellHades, defining your stage of progression: https://hellhades.com/defining-your-stage-of-raid-shadow-legends-and-progress-priorities/
- Inteleria, artifact sets and gear tier list (search excerpt): https://www.inteleria.com/raid-shadow-legends-artifact-sets-and-gear-tier-list/
- Inteleria, stages and your account progress: https://www.inteleria.com/raid-stages-and-your-account-progress/ ("misidentifying their current stage of the game")
- HellHades, 5 common mistakes: https://hellhades.com/5-common-mistakes-in-raid-shadow-legends/
- HellHades, common beginner mistakes: https://hellhades.com/common-beginner-mistakes-in-raid-shadow-legends/ ("Storage space for gear is not endless")
- HellHades, how speed works: https://hellhades.com/how-speed-works-in-raid-shadow-legends/ ("More Speed usually means more turns.")
- HellHades, artifact cleansing: https://hellhades.com/?p=25622 ("Flat stats are bad, with the exception of HP.")
- HellHades, how to use the artefact optimizer (search excerpt): https://hellhades.com/how-to-use-the-artefact-optimizer-for-raid-shadow-legends/
- RSL Helper guide (search excerpt): https://sites.google.com/view/rsl-helperr/guide
- HellHades, speed-tuned Clan Boss teams: https://hellhades.com/what-is-a-speed-tuned-clan-boss-team-in-raid-shadow-legends/
- DeadwoodJedi, Clan Boss team troubleshooting: https://deadwoodjedi.com/?p=5411 ("missing a single speed value")
- HellHades, guide to Clan Boss (search excerpt, affinity at 50%): https://hellhades.com/hellhades-guide-to-clan-boss/
- HellHades, arena speed race: https://hellhades.com/arena-dont-lose-the-speed-race-in-raid-shadow-legends/
- Plarium forum, stuck on Fire Knight 17: https://forum.plarium.com/raid-shadow-legends/674_game-discussion/1434226_still-stuck-on-fire-knight-17 ("take a look at regearing some of your champions")
- Plarium forum, macro play for mid game: https://forum.plarium.com/raid-shadow-legends/674_game-discussion/1414411_need-guidance-on-macro-play-for-mid-game ("get farming stage 13 with most factions asap")
- Plarium forum, Multi-Battle guide: https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594622_guide-multi-battle
- Plarium forum, saved teams and skill instructions (search excerpt): https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594642_saved-teams---skill-instructions
- Plarium, patch notes 7.40 (Quick Battle): https://forum.plarium.com/raid-shadow-legends/843_news/42341_patch-notes--03-08-2023--update-7-40 ("they cannot interfere with the battle until it finishes")
- EarlyGame, most requested changes: https://earlygame.com/news/lootday/the-most-requested-changes-by-the-raid-shadow-legends-community ("Gear presets need to be a lot more user friendly.")
- HellHades, 3 urgent fixes Raid needs in 2025: https://hellhades.com/3-urgent-fixes-raid-needs-in-2025/

Raid, content and walls:

- HellHades, Dragon's mechanics: https://hellhades.com/understanding-the-dragons-lair-mechanics-in-raid-shadow-legends/ ("Poisons are particularly effective against the Dragon.")
- HellHades, Ice Golem's mechanics: https://hellhades.com/understanding-the-ice-golems-mechanics-in-raid-shadow-legends/
- HellHades, Fire Knight's mechanics: https://hellhades.com/understanding-the-fire-knights-mechanics-in-raid-shadow-legends/
- HellHades, Spider's Den mechanics: https://hellhades.com/understanding-the-spiders-den-mechanics-in-raid-shadow-legends/ ("Skavag is immune to Heal Reduction")
- HellHades, Doom Tower bosses: https://hellhades.com/doom-tower-bosses/ ("one of the toughest bosses in the Doom Tower")
- Plarium forum, Faction Wars guide: https://forum.plarium.com/raid-shadow-legends/673_guides-and-tutorials/594626_guide-faction-wars ("Champions can only enter Crypts belonging to their own Faction.")
- Ayumilove, Faction Wars guide: https://ayumilove.net/raid-shadow-legends-champion-ranking-in-faction-wars/
- HellHades, preparing for Hard Faction Wars: https://hellhades.com/how-to-prepare-for-hard-mode-faction-wars-in-raid/ ("Enemies will hit harder, resist more")
- Our own numbers and older sources: `docs/research/raid-mechanics.md`

Idle games:

- Clicker Heroes wiki, progression mode falling back on a failed boss: https://clickerheroes.fandom.com/wiki/Talk:Zones/@comment-45738661-20200509171759
- AFK Arena beginner guide (idle chest paid by the highest stage): https://afk.guide/afk-arena-beginner-guide/
- AFK Journey battle records (search excerpts): https://sportskeeda.com/esports/afk-journey-best-tips-team-progress-faster-afk-stages and https://dotgg.gg/afk-journey/beginners-guide/
- Idle Champions, Modron core: https://gameplay.tips/guides/idle-champions-of-the-forgotten-realms-guide-to-modron-core-and-speed.html ("automatically reset when you get to a level that you specify")
- Anthony Pecorella, the math of idle games: https://gamedeveloper.com/design/the-math-of-idle-games-part-i
- A developer on idle walls and prestige (search excerpt): https://dev.to/aguier/i-built-7-idle-games-in-30-days-what-i-learned-about-incremental-design-5d3f

"Search excerpt" marks pages seen only through a search engine's summary (the page itself refused the fetch or was not opened).
