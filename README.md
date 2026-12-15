<p align="center">
  <img src="assets/readme/banner.webp" width="100%" alt="HeroTokenBar. Your tokens burn, your heroes fight: embers fall from the menu bar onto four heroes facing a phoenix.">
</p>

<p align="center">
  <b>A token tracker for your Mac's menu bar, with a hero collector living in it.</b><br>
  Every token your coding tools burn is counted, priced, and turned into energy for 693 heroes who fight turn by turn while you work.
</p>

<p align="center">
  <a href="../../releases/latest"><img src="assets/readme/download.png" width="226" alt="Download for macOS 14 or later, Apple silicon and Intel"></a>
</p>

<p><img src="assets/readme/how.webp" width="100%" alt="One: you work. Two: your tokens feed the flame. Three: your heroes fight."></p>

<h2><img src="assets/readme/by-tokens.webp" height="36" alt=""> Your tokens, first</h2>

<p align="center">
  <img src="assets/readme/v3-home.webp" width="32%" alt="The first page: the battle being fought, the energy, today's tokens, this week and this month, and what waits for you">
  <img src="assets/readme/statistics.webp" width="32%" alt="The statistics page: the month day by day, its price and the official limits">
  <img src="assets/readme/models.webp" width="32%" alt="Further down: tools, kinds of tokens, models, and six months at a glance">
</p>

- **Today, this week, this month**, with their price, the moment you open the panel.
- **They become energy as you burn them**: every answer falls on your team as embers, and the steward spends the energy on the
  battles you chose. No work, no battles: the team waits by the lantern.
- **Statistics** by week, month or year: by tool, by model, by kind (cache, input, output), with your records and six months at a
  glance.
- **Official limits**, if you turn them on: the 5-hour and weekly windows of each of your accounts, when they start again, and whether
  you will run out first.

It reads the local logs of the tools you already use, with nothing to set up:

> Claude Code · Codex · Gemini CLI · Cursor · Copilot CLI · Antigravity · OpenCode · Grok · Kiro · Devin · Kimi Code · Hermes · pi · omp · omo · Aside

<h2><img src="assets/readme/by-heroes.webp" height="44" alt=""> 693 heroes</h2>

<p><img src="assets/readme/roster.webp" width="100%" alt="Every hero of the game, faction by faction, the rarest first"></p>

Every unit of the OpenDuelyst art pack is a hero: thirteen factions, four affinities (tide beats ember, ember beats grove, grove
beats tide; void stands apart), common to mythic. The rarer, the stronger. Each has its skills: a basic attack, skills that come back
after a few turns, a passive for the rarest, and a gift for the team when it leads.

<p align="center">
  <img src="assets/readme/v3-hero.webp" width="32%" alt="A hero's page: stars, level, power, affinity, role, faction and stats">
  <img src="assets/readme/v3-summon.webp" width="32%" alt="The summoning portal: shards, odds and the guarantee">
  <img src="assets/readme/v3-ceremony.webp" width="32%" alt="An epic hero arrives">
</p>

- **Summon** with shards: quartz for fodder, ancient for rare to legendary, void for the heroes of the void, sacred for epic and up,
  primal for legends and myths. A dry spell makes the rarer ones likelier, until they come.
- **Grow them**: stars (fodder of the same stars), levels, six ascensions paid in potions of their affinity, skill books, three trees
  of masteries. Heroes on the bench keep learning a little; two training seats bring a newcomer up to the team.
- **Fusions** each month, the **index** of every hero ever owned (a whole faction grows stronger as you gather it), and the fifty-five
  bosses of the pack, who join you once you have beaten them enough.

<h2><img src="assets/readme/by-road.webp" height="44" alt=""> Turn by turn</h2>

<p><img src="assets/readme/v3-battle.webp" width="100%" alt="A battle as the game plays it: waves, skills, damage, effects resisted"></p>

Speed fills a turn meter; whoever reaches the top acts. Skills hit, heal, shield, poison, stun, slow, strip buffs, steal turns;
accuracy fights resistance, a strong affinity crits more, a weak one misses its debuffs. Every battle is fought by the rules and played
back in the panel, and any of the last ones can be watched again.

<p align="center">
  <img src="assets/readme/v3-battles.webp" width="32%" alt="Every place to fight, with what it gives and where you are">
  <img src="assets/readme/v3-chapter.webp" width="32%" alt="A chapter of the campaign: seven stages, their foes and your team">
  <img src="assets/readme/v3-programme.webp" width="32%" alt="The steward's programme: where the energy goes">
</p>

- **The campaign**: twelve chapters of seven stages, in four difficulties.
- **Gear dungeons** and the **labyrinth**: twenty-five stages, a boss at the end of each, the pieces of their sets or mastery scrolls.
- **Keeps** for ascension potions, the **colossus** that never falls (damage opens a chest), the **spire** and its hundred and twenty
  floors, the **trials** where only a faction's heroes may go, and the **arena** against other guilds' defenses.
- **Gear**: six pieces and three trinkets, eighteen sets, sub-stats that roll as you upgrade up to +16.
- **The steward** spends your energy and keys as you say while you work; quests of the day, the week and the month, missions, a
  tournament every week, a market and a login calendar keep something new every day.

<h2><img src="assets/readme/by-panel.webp" height="34" alt=""> What leaves your Mac</h2>

Almost nothing. Logs are read on your Mac and stay on it. The exceptions, all of them:

| Who is asked | What for | When |
|---|---|---|
| Cursor | its token counts, which it keeps on its own server | if you use Cursor, with your own session |
| GitHub | whether a newer version is out | every six hours, unless you turn it off |
| Anthropic, OpenAI, and the other tools you are signed in to | your official limits | only if you turn the limits on |

No account, no analytics, no ads.

<h2><img src="assets/readme/by-build.webp" height="52" alt=""> Install it</h2>

With [Homebrew](https://brew.sh):

```sh
brew tap killianhzr/tap
brew trust --cask killianhzr/tap/hero-token-bar
brew install --cask killianhzr/tap/hero-token-bar
```

Homebrew 7 installs a cask from outside its own repositories only once you trust it: that is the second line.

Or by hand: [download the latest version](../../releases/latest), unzip it, and move HeroTokenBar to Applications. The app is not
notarized by Apple, so macOS stops it the first time you open it: go to System Settings, Privacy & Security, and choose
**Open Anyway**.

Then choose your first hero, and get back to work. Either way, updates take one press.

<details>
<summary><b>Build it yourself</b></summary>
<br>

Xcode 16 or later.

```sh
./scripts/build-app.sh --install   # builds HeroTokenBar.app and puts it in /Applications
swift test                         # the suite
```

`DELVE_NATIVE_ONLY=1` builds for this Mac only, twice as fast. [CLAUDE.md](CLAUDE.md) says how the code is laid out and which rules
it follows, [GLOSSARY.md](GLOSSARY.md) what its words mean.

</details>

<details>
<summary><b>Change the art</b></summary>
<br>

The game asks for pictures by its own names: `u/<unit>` for every hero. `art/pack-inventory.json` lists every unit of the pack with
its card, `scripts/make-roster.py` turns it into the roster, and `scripts/fetch-units.py` cuts the pictures. To try other pictures
without building anything, drop files under the same names in `~/Library/Application Support/HeroTokenBar/Art`.

</details>

Something broken, or an idea? [Open an issue](../../issues/new/choose). To lend a hand, read [CONTRIBUTING.md](CONTRIBUTING.md).

<h2><img src="assets/readme/by-credits.webp" height="44" alt=""> Thank you</h2>

This game exists because other people gave their work away.

| | |
|---|---|
| **[OpenDuelyst](https://github.com/open-duelyst/duelyst)** | Every hero and every place. Counterplay Games released the art of Duelyst to the public domain (CC0), and it is magnificent. |
| **chattymin** | The reading of the tools' logs started from their MIT code. |
| **[Marcellus](https://fonts.google.com/specimen/Marcellus)** and **[Barlow](https://github.com/jpt/barlow)** | The letters, by Astigmatic and Jeremy Tribby (SIL Open Font License). |
| **[Blender](https://www.blender.org)** | The citadel was built and lit in it. |

The code is under the [MIT license](LICENSE). HeroTokenBar is not affiliated with any of them, nor with the makers of the tools it
reads.

<p><img src="assets/readme/chase.webp" width="100%" alt=""></p>
