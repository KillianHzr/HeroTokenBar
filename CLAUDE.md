# HeroTokenBar

A token tracker for the macOS menu bar with a dungeon crawler in it, fed by the tokens coding tools burn. Swift 6, SwiftPM, SwiftUI, macOS 14+.
Words: `GLOSSARY.md`. Use them in code, texts and PRs.

## Where things are

| Folder | What |
|---|---|
| `Sources/HeroTokenBar/Usage` | Reads the tools' local logs, and `Limits` their official limits. Knows nothing of the game. |
| `Sources/HeroTokenBar/Game` | The rules, pure and deterministic: no UI, no clock, no global state. |
| `Sources/HeroTokenBar/Game/Content` | What the game is made of: the cast, classes, creatures, layers, relics, routes. Data, not code. |
| `Sources/HeroTokenBar/Art` | Pictures by the game's own names, from any source. `Unit` is someone who moves, pose by pose. `Town` is the citadel, in layers made by `art/town/layers.sh` (Blender). |
| `Sources/HeroTokenBar/UI` | SwiftUI. `Stage` is the animated scene, `Pages` the rest, `Parts` the shared pieces. |
| `Sources/HeroTokenBar/App` | Menu bar item, panel, saving, notifications, the token ledger. |
| `Sources/HeroTokenBar/Lab` | Tools for us: balance, pictures, films, the app visiting itself. |
| `art/readme` | The README's films, made by `make.sh` from the sprites and from the game (`--reel`). |

## Rules of the code

- `Delver` is the only thing that changes a guild during the descent. Same guild, same tokens, same result: every draw
  comes from `Dice`, never from a dictionary's order nor the system's randomness.
- Every bonus is a `Perk`. A new idea is a new list of perks before it is a new mechanism.
- The save is read with tolerance (`SaveFile.decode`): a new field needs a default value, never a migration.
- The tokens come first: today's, the week's and the month's open the first page, in a block kept low. Charts and details are on the
  statistics page (the owner's choice).
- The limits are off until the player turns them on, and only a press may open the keychain: a read nobody asked for never does.
- The game must move on without the player. A choice never blocks the descent: it has a deadline and a steward.
- No meaning rests on red against green: blue for better, orange for worse, always with a sign or a word. A rarity shows
  its pips.
- A page has one subject and says what it is for. Every block answers three questions on the spot: what is it, what does it
  give me, what can I do. Nothing empty without saying how to fill it, nothing locked without saying when it opens, settings
  only in the settings. A word that needs explaining gets a `Topic` and its "i".
- A hero not summoned yet is a black shape without a name, everywhere but on the summoning page, whose star is shown in full
  (the owner's choice: leave that page as it is). What the player owns comes first.
- Texts exist in every `Language`, in the same place (`Phrase`, `tr`). No em dash, no en dash, straight quotes.
- All names, creatures and pictures are original or public domain.
- Gear is for strength only: it never shows on a hero. A creature's variants are dyes of the same drawing (`Sheen`, `Dye`).

## Checks

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
CFFIXED_USER_HOME=$(mktemp -d) swift test                             # the suite, away from the real home
swift run -c release HeroTokenBar --balance 90 100 engaged              # months of play in seconds (or passive, classes)
swift run HeroTokenBar --shots /tmp/shots 8 fr                          # a picture of every page, 8 days in
swift run HeroTokenBar --shots /tmp/shots guild.json fr                 # the same, with a save: look at a young guild too
open -n --env DELVE_STATE_DIR=/tmp/guild --env DELVE_TOUR=/tmp/tour build/HeroTokenBar.app   # the app visits itself
```

- A change of numbers: run the balance before and after. The target, at a hundred rooms a day: two regions on the first day or
  two, nine or so after a week, the first campaign in two weeks, the second in six. `--balance 45 100 walls` shows how each boss
  resists: won at first sight two times in three at the beginning, one in three around region 7, then after three or four tries.
  Heroes are rare on purpose: about one call a day, four or five heroes on the first day, the first legendary one after a
  month or two, a mythic one after half a year.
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
