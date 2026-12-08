# HeroTokenBar

A hero RPG that lives in your Mac's menu bar and runs on your work.

Your coding tools burn tokens. The tokens feed a lantern, and a team of four conquers one region after the other: they
fight, loot, dress and learn on their own while you work. You come back to choose, to raise your citadel, and to call the
next hero.

![Four pages of the game](assets/screens/pages.png)

## The game

- **Seventy-two heroes to call.** Each has a face, a name, a trade and gifts of their own; the legendary and mythic ones
  have a signature nobody else can play. About one flame a day: the best are rare, and worth the wait. Make a wish, read
  the odds, count the calls left before a sure legend.
- **A campaign and its map.** Thirteen painted regions to conquer, ten steps each, a boss on the last one and a bonus for good
  behind it. Beaten, the team comes back stronger for its revenge. After the thirteenth, the same road again, harder.
- **A citadel that grows.** Eight buildings, painted, each with its own light. The ones you can improve shine; all of them
  change their looks as they rise.
- **Teams that fit together.** Twelve classes, four skills and twelve talents each, and seven origins that resonate when two
  heroes share one.
- **A bestiary to fill**: a hundred and fifty-six creatures, some met every day, others once in a season, and each can be
  strange, gilded or prismatic. Hunting trips go back for the ones you miss.
- **Loot worth a second look**: six rarities, rolled properties, forty unique items, eleven sets, thirty-four relics that
  grow each time they are found again.
- **Choices, not chores.** A fork every five steps, a blessing for each region, a relic behind each new boss, a talent now
  and then. What you leave open, the steward settles after the delay you set.
- **And then**: daily bounties, omens that change every week, a weekly Rift to measure yourself in, and new ages for
  those who want to start again stronger.

![Two battles](assets/screens/battles.png)

## What feeds it

HeroTokenBar reads the local logs of the tools you already use: Claude Code, Codex, Gemini CLI, Cursor, Copilot CLI,
Antigravity, OpenCode, Grok, Kiro, Devin, Kimi Code, Hermes, pi, omp, omo and Aside. Nothing to set up.

A room costs more for those who burn more, but not in proportion: a heavy day goes further, and a light one still goes
somewhere. Everything stays on your Mac; only Cursor, which keeps its counts on its server, is asked there with your own
session, and GitHub is asked now and then whether a newer version is out (a switch in the settings). Nothing is for sale: flames are earned, never bought.

## Build it

macOS 14 or later, Xcode 16 or later.

```sh
./scripts/build-app.sh --install   # builds HeroTokenBar.app and puts it in /Applications
```

Once installed, the game updates itself in one press. `DELVE_NATIVE_ONLY=1` builds for this Mac only, twice as fast. The game speaks English and French.

## Change the art

The game asks for pictures by its own names: `hero/solenne`, `monster/cheeseRat`, `item/sword2`. `art/units.json` says where
everyone who moves comes from, with the places and the skills, and `scripts/fetch-units.py` cuts them; `art/tiles.json` and
`scripts/fetch-art.py` do the same for items and icons. To try other pictures without building anything, drop files under the
same names in `~/Library/Application Support/HeroTokenBar/Art`.

## Credits

Heroes, creatures, places and skills: the art Counterplay Games released with
[OpenDuelyst](https://github.com/open-duelyst/duelyst), public domain (CC0). Items and icons:
[Dungeon Crawl Stone Soup tiles](https://github.com/crawl/tiles), public domain (CC0). Letters: Marcellus by Astigmatic and
Barlow Condensed by Jeremy Tribby, SIL Open Font License. Code: MIT, see [LICENSE](LICENSE). HeroTokenBar is not affiliated with
any of them.
