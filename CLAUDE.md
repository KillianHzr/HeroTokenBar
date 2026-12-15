# HeroTokenBar

A token tracker for the macOS menu bar with a hero collector in it, in the spirit of RAID: Shadow Legends but idle for the most
part: the tokens coding tools burn become the heroes' energy. Swift 6, SwiftPM, SwiftUI, macOS 14+.
Words: `GLOSSARY.md`. Use them in code, texts and PRs. The game's design: `docs/design/3.0.md`; how screens are written:
`docs/design/3.0-ui.md`; what Raid does, with its numbers: `docs/research/raid-mechanics.md`.

## Where things are

| Folder | What |
|---|---|
| `Sources/HeroTokenBar/Usage` | Reads the tools' local logs, and `Limits` their official limits. Knows nothing of the game. |
| `Sources/HeroRules` | The rules, a module of their own, pure and deterministic: no UI, no clock, no global state. `Battle` (turn meter, skills, effects), `Roster` (693 heroes, `Kit`, `Sheet`), `Gear`, `Progress`, `Modes`, `Summon`, `Meta` (quests, missions, events, market, hall, index), `Account` (`Play` changes an account, `Steward` spends energy). |
| `Sources/HeroRules/Data/roster.json` | Who every hero is, made by `scripts/make-roster.py` from `art/pack-inventory.json` and `art/roster-names.json`. |
| `Sources/HeroSim` | Months of play in seconds: `swift run -c release HeroSim <days> [tokens a day in millions] [seed]`. |
| `Sources/HeroTokenBar/Art` | Pictures by the game's own names. `Unit` is someone who moves, pose by pose (`u/<unit>` for every hero, made by `scripts/fetch-units.py`). `Town` is the citadel, in layers made by `art/town/layers.sh` (Blender). |
| `Sources/HeroTokenBar/UI` | SwiftUI. `Stage` is the battle as it is watched, `Pages` the rest, `Parts` the shared pieces. |
| `Sources/HeroTokenBar/App` | Menu bar item, panel, `AccountStore` and its save, notifications, the token ledger. |
| `Sources/HeroTokenBar/Lab` | Tools for us: pictures of every page (`--shots`), the panel check. |

## Rules of the code

- `Play` is the only thing that changes an account. Same account, same tokens, same moment, same result: every draw comes
  from `Dice`, never from a dictionary's order nor the system's randomness.
- The rules know no clock: the app gives them the moment (`Moment`).
- The save is read with tolerance (`SaveFile.decode`): a new field needs a default value, never a migration.
- The tokens come first: today's, the week's and the month's open the first page, in a block kept low. Charts and details are on the
  statistics page (the owner's choice).
- The limits are off until the player turns them on, and only a press may open the keychain: a read nobody asked for never does.
- The game must move on without the player: the steward spends energy and keys on the programme. Summons wait for the player.
- No meaning rests on red against green: blue for better, orange for worse, always with a sign or a word. A rarity shows
  its pips.
- A page has one subject and says what it is for. Every block answers three questions on the spot: what is it, what does it
  give me, what can I do. Nothing empty without saying how to fill it, nothing locked without saying when it opens, settings
  only in the settings. A word that needs explaining gets a `Topic` and its "i".
- A hero never owned is a black shape without a name, everywhere but on the founding screen. What the player owns comes first.
- Texts exist in every `Language`, in the same place (`Phrase`, `tr`). No em dash, no en dash, straight quotes.
- All names, creatures and pictures are original or public domain.
- Gear is for strength only: it never shows on a hero. The rarer a hero, the clearly stronger (the owner's choice).
- Every unit of the art pack is a hero, but for two drawings of other brands' characters (`art/units.json` `excluded`).

## Checks

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
CFFIXED_USER_HOME=$(mktemp -d) swift test                             # the suite, away from the real home
swift test --filter HeroRulesTests                                   # the rules alone, in seconds
swift run -c release HeroSim 30 300 7                                 # a month of play: where the account is, day by day
swift run HeroTokenBar --shots /tmp/shots 6 fr                        # a picture of every page, an account 6 days old
swift run HeroTokenBar --shots /tmp/shots account.json fr             # the same, with a save
```

- A change of numbers: run `HeroSim 180 300 <seed>` before and after, on a few seeds; it prints the longest stall of each
  track and the day each chapter is reached. The targets, at 300 M tokens a day (the owner's: "always moving on, never the
  same thing for days, never too easy either"): the campaign is one road of 72 chapters, chapter 12 in about a week, 24 in
  about a month, 72 in about six months, a new chapter every two or three days; no track stalls more than two or three days
  (a wall then shows its cause and a team that passes it); dungeons at stage 10 in two weeks; the first epic on the first
  day, the first legendary within two weeks (a primal shard on the login calendar's 14th day), a mythic in months; never a
  dead end.
- A change of screens: look at the pictures, in both languages.
- GitHub builds with an older Swift than a recent Xcode: a static member of a `View` called from outside the main actor compiles
  here and fails there.
- A defect: find why no test saw it, look for others of the same kind, add the test that fails without the fix.

## Shipping

- Work goes to `release`; `main` only moves on the owner's word, by a pull request merged with a merge commit, never a squash. One
  pull request is one version.
- Versions: 2.7.1 repairs, 2.8.0 brings something new, 3.0.0 changes the game for those who play it.
- `VERSION` and the first entry of `Changelog.swift` go together, in every language, written for players.
- A push to `main` with a new `VERSION` publishes it (`release.yml`, `scripts/release.sh`): installed games offer it within six
  hours. Every version is signed with the same certificate (`scripts/create-certificate.sh`, the repository's secrets): never change it.
  Homebrew's cask, in `KillianHzr/homebrew-tap`, always takes the latest release. To rehearse an update without GitHub: `DELVE_UPDATE_FEED=<folder>` with `release.json` and the archive.
- PR titles and bodies in English, Conventional Commits. Screens that change come with pictures.
