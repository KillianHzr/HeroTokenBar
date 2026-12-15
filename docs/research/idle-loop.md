# Idle beside work: the loop of games that run while you work (design reference)

What this is: how games that live beside a job, and the idle hero collectors that hold players for years, make the few
moments of attention count. It shapes HeroTokenBar's loop: a 440 x 720 menu bar panel, fed only by the tokens the coding
tools burn, where the player never launches a battle. Feeds `docs/design/3.0.md` (the steward, the programme, the screens).

Researched 2026-12-11 on the web. Sources are store pages, developer interviews, reviews that describe the screens,
official patch notes, guide sites, Kongregate's and Eric Guan's design writing, and two peer-reviewed papers (CHI 2018,
CHI PLAY 2019). Fandom wikis, the Melvor wiki, Prydwen, Destructoid and GameSkinny refused automated reads, so some numbers
come from guides or from search excerpts. Those are marked **(?)**. Free-to-play numbers move with patches.

## In one paragraph

The work-side games that people leave open all day do three things. They take a strip of the screen and show a small world
working. They ask nothing and cost nothing when ignored. When you do look, they give you one or two small things to do and
a visible sign of growth. The idle hero collectors add what we need. A wall stops progress until the team changes. A return
screen reports the time away. Decisions are made once and run for hours (a formation, a queue, an automation rule) instead
of being made every minute. The design writing agrees with the games. The player moves from playing to planning, the return
should feel like a small celebration, waiting is never punished, and there is always a way forward.

---

## 1. Games that sit beside your work

### Rusty's Retirement (Mister Morris Games, April 2024)

- **On screen:** a thin horizontal strip drawn over the desktop along the bottom of the screen: a pixel farm where Rusty
  and his helper robots plant, water and harvest. A vertical mode puts it on the side, and you can zoom out to make it
  less distracting (Steam, Wikipedia). The design came from the thin interface of the incremental game *Microcivilization*.
- **Attention:** the solo developer, Jordan Morris, wanted it fun at any level of concentration. He plays idle games
  because "Nothing bad happens if I have other things to attend to" (GameDiscover). He cut the core actions down to
  planting seeds and placing things that automate the farm.
- **What you do when you look:** plant or clear a crop, unlock a crop, place or upgrade a robot, decorate. Selling runs on
  its own. Reviewers admit to just watching the robots work (Siliconera).
- **How it reports progress:** the farm itself (more robots, more crops), two counters (biofuel and spare parts), and a robot,
  Pinion, that shows farm statistics (Siliconera).
- **How it avoids nagging:** no alerts described anywhere. A Focus Mode slows crop production so there is less to look at
  (Steam).
- **Weak point:** a reviewer got bored once everything was unlocked, until farm design gave a new goal (Siliconera).
- **Reach:** over 100,000 copies the first week, about 550,000 by July 2025 (Wikipedia). It started the 2024 to 2025 wave
  of "desktop companion" games.

### Ropuka's Idle Island (January 2025)

- **On screen:** a frog mowing grass on a tiny island, "a playable sticker for your desktop", placed anywhere and resized
  freely, with optional lofi music (Steam).
- **Loop:** grass is the currency: upgrade the frog's tools, improve the grass, decorate, complete the collection of
  buildings and plants (Steam).
- **Criticism (ComfyCozyGaming, 7/10):** progress happens only while the window is open, so it is "a literal waiting game".
  The six upgrade stats are never explained, payouts scale badly, and there is nothing left once the collection is done.
  The only interaction is choosing what the island looks like.
- **For us:** explain every upgrade in numbers, and never let the collection run out.

### Bongo Cat (March 2025, free)

- **On screen:** a cat on the taskbar that drums with every key press and click, "bong alongside every interaction"
  (GameGrin). The work itself is the input.
- **Reward clock:** every key press and click adds points, with no cap. Every 30 minutes the player may spend 1,000 points
  on a random hat or skin. Odds are 90% common, 9.5% uncommon, 0.49% rare, 0.01% epic, legendary 1 in 500,000 (Steam,
  GameGrin). Ten items of one rarity merge into one of the next.
- **What you do when you look:** dress the cat, save presets, trade on the Steam market. Limited-time cosmetics bring FOMO
  (GameGrin).
- **For us:** the closest model to tokens as fuel. The work drives a visible reaction at once, and a periodic draw, not a
  constant drip, turns the work into collectibles.

### Spirit City: Lofi Sessions (Mooncube Games, April 2024)

- **On screen:** a cozy room with your avatar, lofi music and ambient sounds. Its tools are a to-do list, a focus timer with
  work and break intervals (it notifies when to switch), a habit tracker and a journal (Steam, Bonus Action).
- **Collection:** spirits appear depending on how the room is set up and what the avatar is doing. Before a session you set
  up the room to attract a particular spirit, and the Spirit Dex gives hints (Bonus Action). XP from good habits raises
  your rank, which unlocks cosmetics and more hints (Steam).
- **What you do on a break:** redecorate instead of scrolling, which makes breaks feel allowed "without feeling guilty"
  (GameGrin).
- **For us:** the decision comes before the work block and pays off during it. The reward is a discovery logged in a book,
  with a hint toward the next one.

### Desktop Heroes (Telazer, October 2025): an idle RPG above the taskbar

- **On screen:** a party of four pixel heroes questing and fighting in a strip just above the taskbar. Virtual Mode lets
  clicks pass through to the windows behind. Protect Mode hides the game when you share your screen (Steam).
- **Decisions:** class (wizard, warrior, hunter, assassin), gear, skills, party. Helpers buff, repair gear and craft potions
  on their own, and crafting and upgrades need only periodic check-ins (finalboss.io).
- **Anti-nag stance:** "No pop-ups, no distractions" (Steam). There are no daily-login prompts (finalboss.io).
- **For us:** the nearest genre match. Its two modes are cheap and matter at work: click-through, and hiding during screen
  sharing.

### The rest of the wave (2025)

- **Nanomon Virtual Pet:** about the size of a Slack notification. Its developer, Oscar Brittain, found it "important to
  visually represent the amount of your attention the game required" (The Star, reprinting a New York Times piece). The
  size of the window is a promise about attention.
- **Whimside:** Pokemon-like collecting and breeding in the spot where Teams alerts appear, for "the itch of wanting to do a
  small thing when you're working" (same article).
- **Cornerpond:** a fishing idler in a screen corner. It was balanced to need a look about once an hour, when the bait
  runs out, and players still said it "demands attention too frequently". The designer planned to cut the interaction
  (Push to Talk).
- **Tiny Pasture:** baby animals grow and drop coins that buy more pasture and creatures, along the bottom of the screen.
  It reached 5,640 concurrent players within hours of launch (Gamepressure).

### What these share

| | Footprint | Attention asked | What a look gives | Progress shown by | Nagging |
|---|---|---|---|---|---|
| Rusty's Retirement | strip, bottom or side | none required | plant, place a bot | the farm grows, 2 counters, a stats bot | none, plus Focus Mode |
| Ropuka | sticker, any size | none | buy an upgrade, decorate | grass count, collection | none |
| Bongo Cat | cat on taskbar | none, it reacts to you | a drop every 30 min | hats, a point total | none |
| Spirit City | a window | the timer you set | set the room, log a spirit | rank, Spirit Dex | timer alerts only |
| Desktop Heroes | strip above taskbar | periodic | gear, skills, party | loot, levels | none by design |
| Cornerpond | corner | once an hour, too much | refill bait, a minigame | catches | a chirp on big fish |

---

## 2. Idle hero collectors

### AFK Arena (Lilith Games, 2019)

- **Coming back:** the AFK chest on the campaign screen has filled with gold, hero XP, hero essence and gear. It holds 12
  hours at first (ludo.guide), later more **(?)**. One "fast rewards" a day gives 2 hours of chest at once, and more cost
  diamonds **(?)** (guides via search). A reviewer checks in for a few seconds to collect, but keeping up takes "about 30
  minutes a day" (148Apps).
- **Battles:** automatic. You may tap ultimates or leave them on auto (148Apps). Deconstructor of Fun calls the chest an
  "appointment mechanic", which drives the push notifications.
- **Decisions left:** the roster and the team of five, with a bonus for heroes of the same faction (Deconstructor). Which
  heroes go on bounties: quests require heroes of a given faction or rarity, a hero runs one quest at a time, and the board
  refreshes every 24 hours (Theria Games). Which relics to take in the labyrinth. When to push the next stage.
- **Walls:** campaign boss stages jump in difficulty and give natural stopping points. The real wall is ascension, which
  needs duplicate heroes (Deconstructor). Losing costs nothing: retry with another strategy, or after the idle rewards have
  made the heroes stronger (ludo.guide). In the late campaign, players win stages hundreds of levels above their heroes with
  specific team compositions (afk.guide, "campaign formations"): team design, not raw level, breaks the wall. A
  "formations" button shows a few recent clears by players near your level and copies one in a press **(?)** (a 2023
  player report).
- **Less busywork:** the resonating crystal sets every other hero's level to that of your fifth-highest hero, so only five
  heroes are ever levelled by hand (Theria Games, afk.guide).

### AFK Journey (Farlight Games, 2024)

- **Coming back:** AFK rewards fill as before, and "Each stage you defeat lets you earn more rewards while you're idle"
  (Pocket Gamer). In version 1.2.3 (November 21, 2024) the storage cap went from 16 hours to 168 hours, a full week. A
  Quick Claim collects finished stages at once (afk.guide, quoting the official notes). One free "instant AFK" per day.
  Guides advise spending it just before the daily reset, because waiting may get you past a stuck stage first (GameLeap).
- **Less busywork, on purpose:** Jakub Remiar's analysis says AFK Journey removed UI management and choices to make room
  for other features (PocketGamer.biz). The resonating hall merges the hero list and level sharing: your five best heroes
  set everyone's level. Gear belongs to a class, not a hero. A hero can never be more than ten levels above the lowest of
  the five, an "error proof limit" that keeps new players from wasting resources.
- **Battle:** heroes are placed on a grid and fight on their own. You may choose where a power lands (Pocket Gamer).
  Each stage keeps a list of other players' clears, with their heroes, positions and replays **(?)** (Sportskeeda via search).
- **Walls:** exploration is more and more gated by team power, and idle generation works as a "speed bump"
  against rushing (Naavik). Seasons reset progression to a baseline every four months. That fits a competitive game, not
  ours.
- **How long until it is idle:** about 30 days of steady play before dailies and idle collection are the main activity
  (Naavik).

### Idle Champions of the Forgotten Realms (Codename Entertainment, 2017)

- **Formation is the game:** "the placement of your champions means everything", since many champions buff those next to
  or behind them (gamersdecide). Available slots change with the adventure.
- **Walls by rules:** variants block slots (a wagon, NPCs) or ban champions by their stats (Idle Champions wiki via
  search). Patrons restrict the whole roster: Mirt takes only good and evil champions, Vajra only those with CON 14 or
  more **(?)** (a 2024 player guide). Content that bans half your heroes makes the other half worth having.
- **Walls by numbers:** each run goes until the formation can no longer kill. Then you end the adventure and earn favor
  (it scales with the gold earned), and favor buys permanent blessings (gamersdecide). Guides advise resetting when favor
  gain per hour drops.
- **Automation as a decision:** familiars level champions and click for you. The Modron core loads a saved formation,
  sets its specializations and resets the run at an area you choose. The player still picks the formation and the reset
  area (gameplay.tips). The core needs opening about once a week **(?)** (players via search). The check-in becomes a
  review of the rules, not a series of clicks.
- **Away:** champions keep fighting when the game is closed (Steam). Bounty contracts grant the gold of a set number of
  offline hours (gamersdecide).

### Idle Heroes (DHGames, 2016)

- **Coming back:** "Set your heroes training while you're away" (App Store). Campaign auto-battle pays every 5 seconds and
  stops after 8 hours **(?)** (wiki via search). Eight worlds with five difficulties each. The player's account level can
  block the campaign whatever the team's strength **(?)** (wiki via search).
- **Decisions:** team and faction aura: several heroes of one faction give the team a bonus (Game-Maps guide).
- **Chores:** a 30-day login calendar ending in a 5-star hero, daily quests, ads for gems (BlueStacks). A player reports
  20 to 30 minutes a day (App Store). A subscription doubles auto-battle gold.

### Firestone Idle RPG (Holyday Studios)

- **The wall as a promise:** "A wall today becomes tomorrow's easy victory" (Steam). Five heroes in a formation push waves
  and bosses, and battles go on while you are away.
- **Many clocks:** map missions take squads for 30 minutes (scout), 1 hour (adventure), 2 hours (war), 4 hours (dragon)
  or 7 hours (monster, naval), the long ones needing two squads (Magic Game World). Research, guardians, war machines and
  guild expeditions add more timers (Steam).
- **Caps:** some offline gains stop at 10 hours, 12 with an upgrade. The community advises prestiging only for at least
  +100% firestones (Steam community FAQ).
- **For us:** many short clocks reward the frequent checker and tax the worker. A work-side game should hand that juggling
  to the steward.

### Melvor Idle (Games by Malcs, published by Jagex)

- **One action at a time:** you train one active skill at a time. Passive skills such as farming run alongside (Steam
  community). The whole decision is what runs during your absence, and 20+ skills feed each other (Steam).
- **Coming back:** "always something interesting to come back to" (GamingOnLinux). An offline screen reports what was
  gained. The cap was 12 hours in 2020 (v0.16.2 notes); guides now say 18 **(?)**.
- **Risk while away:** combat runs offline if you bring food. Dying loses a random item from the equipped set (Melvor wiki
  FAQ via search). This is the opposite of a safe idle.
- **Depth without prestige:** no resets. Depth comes from systems that touch each other, which reviewers praise for build
  variety (IncrementalDB).

---

## 3. What the design writing says

- **Anthony Pecorella (Kongregate), GDC 2015:** idle games have "a natural energy system without the need for an energy
  currency". The longer you are away, the stronger the pull to come back, and every check-in pays off (Game Developer).
- **Pecorella, "Idle Chatter", GDC 2016 (slides):** no lose conditions. The return "Creates a celebratory moment every time
  you return". Smooth curves are boring, so make progress bumpy. Rather than capping offline time, compute it like online
  time and let exponential costs be the soft limit, since well-made games without caps still retain. Prestige is valuable
  because it is a strategic choice. If players need auto-clickers, that is a design error: automate what is repetitive.
  Choosing which subset of heroes is active adds strategy.
- **Pecorella, "The Math of Idle Games, Part I" (2016):** costs grow exponentially and production polynomially, so every
  run reaches a point where the next purchase takes too long. That is the wall, and prestige lets the next run go further.
- **Eric Guan, "Idle Game Design Principles" (2025):** design for how often players return, with "clocks" that fill and
  then stop: cows about 20 minutes, creameries 5 hours, shipyards 2 days. Frequent players tend the short ones, occasional
  players the long ones, and nobody can catch them all. Growth should be exponential because people perceive change in
  ratios.
- **Alharthi et al., "Playing to Wait", CHI 2018 (66 idle games studied):** idle games "move players from playing to
  planning". The longer you stay away, the more options you have on return. Returning has a cognitive cost: remember the
  plan, read the state, act. So the paper recommends queues that hold the plan, and tooltips that give real-world time
  (Kittens Game shows how long until a resource is full). Bonus events reward attention but never punish its absence.
  Features unlock gradually, and the game always says what comes next.
- **Spiel et al., "It Started as a Joke", CHI PLAY 2019 (six idle designers interviewed):** the game "gets to a certain
  point and then waits until you're ready" (Jake Hollands). Hitting a wall is when you think about what to upgrade next
  (Lucas Mills). A game should never reach a state from which progress is impossible. Players must be able to disengage
  at any point without real consequences, and a poor allocation should be recoverable through time. New systems layered
  in over time are the story (Frank Lantz). Several designers want an ending that tells the player it is fine to stop now.
- **Deconstructor of Fun on AFK Arena (2019):** the chest is an appointment mechanic, boss stages are the stopping points,
  and features unlock by campaign progress, not account level.
- **GameAnalytics (2025):** idle players average 5.3 sessions a day of about 8 minutes. A push should carry something
  specific (a mission done, special loot), not a generic "come back".

---

## 4. Patterns we should take

1. **The return is a report, not a chore list.** One screen says what happened since the last look: battles, stages,
   levels, loot, with one highlight on top, and it is already applied. From the AFK chest, Pecorella's celebration on
   return, Melvor's offline screen, Rusty's counters. *For us:* the "deeds" since the last opening, at the top of Home.
   No collect button is needed to receive the rewards.
2. **Decide once, run for hours.** The meaningful choice is a standing rule: a formation, a queue, a reset point. From the
   Modron core, Melvor's single action, Spirit City's room set before a session, and the queues in Alharthi et al. *For
   us:* the programme is the game. Every choice in it should change what the steward does for days, and show what it
   changed.
3. **Walls that ask for a different team, not more time.** Progress stops at a boss whose kit beats the current team, and
   the fix is a different hero, affinity or position. From AFK Arena's boss stages and its late campaign won by team
   design, Firestone's wall framing, Lucas Mills. *For us:* when the steward stops at a wall, it says why in game words
   ("its boss resists ember, two tide heroes would help") and goes back to farming meanwhile.
4. **Content that bans part of the roster.** Modes that accept only one faction, one affinity or one rarity make the whole
   collection useful and give old heroes a job. From Idle Champions' patrons and variants, AFK Arena's bounty
   requirements, Idle Heroes' faction auras. *For us:* faction trials and keeps already do this. Show on every hero card
   where that hero is the one needed.
5. **Few clocks, and long ones.** Rhythm comes from a daily and a weekly beat, not hourly timers. From Eric Guan's rising
   clocks, Cornerpond's lesson (once an hour was too often), and Firestone as the counter-example. *For us:* keys and
   tickets are spent by the steward, and the player's own beat is "once a day, a few minutes".
6. **Nothing is lost by staying away.** No cap that wastes tokens, no penalty for days off, no expiring choice without a
   default. From AFK Journey moving its cap from 16 hours to a week, Pecorella's case against caps, Spiel et al. on leaving
   at any point, Desktop Heroes. *For us:* energy has no cap already. A summon or choice left alone takes its default by its
   deadline.
7. **A small world visibly working, sized to the attention it asks.** The resting view shows heroes doing something, not a
   menu. From Rusty's strip, Ropuka's sticker, Nanomon's window sized as a promise, Desktop Heroes. *For us:* the menu bar
   icon and the stage at the top of the panel. The panel never asks more than its size promises.
8. **The work shows at once.** Each burst of tokens produces an immediate, visible reaction. From Bongo Cat's drum on every
   key and Spirit City's XP for focus. *For us:* the offering falling on the team as tokens are read, and a menu bar icon
   that stirs when a tool is burning.
9. **Periodic draws, not a constant drip, for the collection.** New heroes arrive in moments, framed as events. From Bongo
   Cat's 30-minute drop, Spirit City's spirit sightings with hints, Melvor's rare drops. *For us:* summons stay a ceremony
   that waits for the player. A token milestone ("a billion this month") may grant a shard.
10. **Level a few, lift the rest.** The player never levels heroes one by one. From AFK Arena's resonating crystal and AFK
    Journey's resonating hall with its error proof limit. *For us:* training seats and the bench already move this way.
    A new hero should fight at a useful level the day it arrives.
11. **Show a team that wins.** When stuck, the game offers a team from the player's own heroes that would clear the wall,
    adopted in a press. From AFK Arena's formations button and AFK Journey's records and replays. *For us:* the steward
    proposes, the player accepts or edits. That is a real decision with no battle to fight.
12. **Every wait in real time, at your pace.** "The next spire floor in about 2 days at your pace" beats a percentage. From
    Kittens' tooltips in Alharthi et al. and Pecorella's case for clear goals. *For us:* convert energy needs to days of
    the player's own token pace.
13. **Unlock in beats, always say what is next.** Systems arrive one at a time over weeks, and each locked thing says when
    it opens. From Alharthi et al. on unlocking, Lantz's layering, Pecorella's bumpy curves, and the counter-example of
    Ropuka's unexplained upgrades. *For us:* matches the rule "nothing locked without saying when it opens".
14. **Notify only what the player alone can do.** A summon waiting, a wall needing a team decision, the weekly result.
    Never "come back", never a full chest. From Desktop Heroes' zero interruptions, Rusty's silence, GameAnalytics on
    specific pushes, and the counter-example of AFK Arena's chest appointments. *For us:* at most one notification a day,
    grouped, and off unless the player turns it on.
15. **Work-safe by default.** Click-through, hide during screen sharing, no sound unless asked. From Desktop Heroes'
    Virtual and Protect modes and Rusty's Focus Mode. *For us:* a menu bar panel is already discreet. Keep the icon
    neutral when the screen is shared.

## 5. Traps to avoid

- **Asking attention too often.** Cornerpond's once-an-hour bait was too much for its players. Firestone's many timers
  reward the frequent checker. A user review of AFK Dungeon complains of a collect prompt on every screen change.
- **Caps that punish absence.** Idle Heroes stops at 8 hours **(?)**, Melvor at 12 to 18, Firestone's meteorites at 10.
  AFK Journey raised its cap to a week, which shows that the big games are moving away from short caps.
- **A collect button that blocks progress.** Clicker Heroes makes offline gold wait for a manual collect, which can stall
  levelling and prestige (a fan blog). If something must be collected, the steward collects it.
- **Upgrades whose effect is unexplained.** Ropuka's six stats were the main complaint of a positive review.
- **Running out.** Ropuka ends with the collection, and Rusty went flat once everything was unlocked. Melvor shows the
  alternative: systems that touch each other and goals that never end. Records, tiers and months of collection must stay
  open.
- **Loss while away.** Melvor takes an equipped item on death. The steward must never risk what the player owns: it
  fights only what it is sure to win when farming, and a lost battle costs only the energy.
- **Daily chores.** Login calendars (Idle Heroes), dailies that take half an hour a day (AFK Arena), FOMO cosmetics
  (Bongo Cat). Beside work, the steward must do the dailies. The player's day may simply be "open, read, close".
- **Making the idle rate a lever.** Paid speed-ups (Idle Heroes' subscription, AFK Arena's diamond fast rewards) and
  seasonal resets (AFK Journey) belong to competitive free-to-play, not to a solo game fed by work.
- **Decision overload and inventory busywork.** AFK Journey's lesson is to remove management screens, not add them. A
  choice that does not change what happens over the next days should not be a choice.
- **A dead end.** No state where progress is impossible (Spiel et al.). Every wall has at least two ways through (team,
  gear, level), and farming continues meanwhile.
- **A battle the player must fight.** None of the work-side games asks for it, and the collectors that hold players
  longest made battles automatic first. Watching may stay. Playing a battle must never be required (the owner's verdict on
  earlier versions).

---

## Sources

Work-side games:
- Rusty's Retirement, Steam: https://store.steampowered.com/app/2666510/Rustys_Retirement/
- Rusty's Retirement, Wikipedia: https://en.wikipedia.org/wiki/Rusty%27s_Retirement
- GameDiscover, "How Rusty's Retirement idle farmed": https://newsletter.gamediscover.co/p/how-rustys-retirement-idle-farmed
- Siliconera review of Rusty's Retirement: https://www.siliconera.com/review-rustys-retirement-offers-a-calming-and-simplistic-respite/
- Ropuka's Idle Island, Steam: https://store.steampowered.com/app/3416070/Ropukas_Idle_Island/
- ComfyCozyGaming review of Ropuka's Idle Island: https://comfycozygaming.com/?p=5874
- Bongo Cat, Steam: https://store.steampowered.com/app/3419430/Bongo_Cat/
- GameGrin review of Bongo Cat: https://www.gamegrin.com/reviews/bongo-cat-review
- Spirit City: Lofi Sessions, Steam: https://store.steampowered.com/app/2113850/Spirit_City_Lofi_Sessions/
- Bonus Action on Spirit City: https://bonus-action.com/review/spirit-city-lofi-sessions-is-the-perfect-cozy-gaming-productivity-hack/
- GameGrin, using Spirit City as a productivity tool: https://gamegrin.com/articles/my-experiences-using-spirit-city-lofi-sessions-a-productivity-tool
- Desktop Heroes, Steam: https://store.steampowered.com/app/3734200
- finalboss.io on Desktop Heroes: https://finalboss.io/desktop-heroes-brings-idle-action-to-your-workday
- The Star (New York Times reprint), "These video games want only some of your attention": https://www.thestar.com.my/tech/tech-news/2025/10/30/these-video-games-want-only-some-of-your-attention
- Push to Talk, "The Idle Joys of Games You Don't Play" (Cornerpond): https://www.pushtotalk.gg/p/the-idle-joys-of-games-you-dont-play
- Gamepressure, the new wave of desktop buddies: https://www.gamepressure.com/newsroom/from-rustys-retirement-to-tiny-pasture-the-new-wave-of-desktop-bu/z679b4

Idle hero collectors:
- Deconstructor of Fun, AFK Arena: https://www.deconstructoroffun.com/blog/2019/6/6/afk-arena-puts-lilith-into-the-billionaire-club
- 148Apps review of AFK Arena: http://www.148apps.com/reviews/afk-arena-review/
- ludo.guide, AFK Arena core mechanics: https://www.ludo.guide/guide/afk-arena/core-game-mechanics-afk-rewards-progression
- afk.guide, AFK Arena campaign formations: https://afk.guide/?p=2890
- Theria Games, AFK Arena bounty board: https://theriagames.com/guide/afk-arena-bounty-board-guide/
- Theria Games, AFK Arena resonating crystal: https://theriagames.com/guide/afk-arena-resonating-crystal-guide/
- Pocket Gamer review of AFK Journey: https://www.pocketgamer.com/afk-journey/review/
- afk.guide, AFK Journey 1.2.3 patch notes: https://afk.guide/?p=15934
- GameLeap, AFK Journey AFK rewards: https://gameleap.com/articles/afk-journey-best-afk-rewards-tips-for-fast-progression
- PocketGamer.biz, Jakub Remiar, the evolution of idle RPG systems (2024): https://www.pocketgamer.biz/game-analysis-the-evolution-of-idle-rpg-systems/
- Naavik, lessons learned from AFK Journey: https://naavik.co/digest/lessons-learned-from-afk-journey/
- afk.guide, AFK Journey beginner's guide: https://afk.guide/afk-journey-beginners-guide
- Sportskeeda, AFK Journey stage tips (search excerpt only): https://sportskeeda.com/esports/afk-journey-best-tips-team-progress-faster-afk-stages
- Idle Champions, Steam: https://store.steampowered.com/app/627690/Idle_Champions_of_the_Forgotten_Realms/
- gamersdecide, Idle Champions tips: https://gamersdecide.com/articles/idle-champions-of-the-forgotten-realms-tips
- gameplay.tips, Idle Champions Modron core: https://gameplay.tips/guides/idle-champions-of-the-forgotten-realms-guide-to-modron-core-and-speed.html
- Idle Champions wiki, variants (search excerpt only): https://idlechampions.fandom.com/wiki/Variants
- Idle Heroes, App Store: https://apps.apple.com/us/app/idle-heroes-idle-games/id1153461915
- BlueStacks, Idle Heroes tips: https://www.bluestacks.com/blog/game-guides/idle-heroes/idle-heroes-tips-tricks-en.html
- Game-Maps, Idle Heroes guide: https://game-maps.com/Idle-Heroes/Idle-Heroes-Game-Guide.asp
- Firestone, Steam: https://store.steampowered.com/app/1013320/Firestone_Idle_RPG/
- Firestone community FAQ, Steam: https://steamcommunity.com/app/1013320/discussions/0/3272435584435565900
- Magic Game World, Firestone missions: https://www.magicgameworld.com/?p=40386
- Melvor Idle, Steam: https://store.steampowered.com/app/1267910/Melvor_Idle/
- GamingOnLinux on Melvor Idle: https://www.gamingonlinux.com/2021/06/melvor-idle-is-probably-one-of-the-best-idle-games-around/
- IncrementalDB review of Melvor Idle: https://www.incrementaldb.com/community/review/3568
- Melvor wiki, v0.16.2 notes (search excerpt only): https://wiki.melvoridle.com/w/V0.16.2
- Clicker Heroes fan blog on offline progression: https://blog.clickerheroes.com/?p=1902

Design writing:
- Game Developer, report of Pecorella's GDC 2015 talk: https://gamedeveloper.com/design/the-rise-of-games-you-mostly-don-t-play
- Pecorella, "Idle Chatter", GDC 2016 slides: https://www.slideshare.net/slideshow/idle-chatter-gdc-2016-59734260/59734260
- Pecorella, "The Math of Idle Games, Part I": https://www.gamedeveloper.com/design/the-math-of-idle-games-part-i
- GDC Vault, "Quest for Progress: The Math and Design of Idle Games": https://gdcvault.com/play/1023876/Quest-for-Progress-The-Math
- Eric Guan, "Idle Game Design Principles": https://ericguan.substack.com/p/idle-game-design-principles
- Alharthi et al., "Playing to Wait: A Taxonomy of Idle Games", CHI 2018: https://par.nsf.gov/servlets/purl/10061230
- Spiel et al., "It Started as a Joke: On the Design of Idle Games", CHI PLAY 2019: https://par.nsf.gov/servlets/purl/10174274
- GameAnalytics, keeping players coming back to an idle game: https://www.gameanalytics.com/blog/how-to-keep-players-engaged-and-coming-back-to-your-idle-game
