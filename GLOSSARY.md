# Glossary

The words of the game, as the code and the screens use them. One word for one thing. When the screens use a plainer word
than the code, it is given in quotes: players read that one only, and `Topic` explains it to them.

| Word | French | What it is |
|---|---|---|
| Account | Compte | The player's whole game, saved together (`Account`, in `account.json`). Players read their guild's name. |
| Roster | Héros (l'index) | Everyone who may join, the same for every player (`Roster`, `HeroData`): every unit of the art pack. |
| Hero | Héros | Someone of the roster a player owns (`Hero`): its stars, level, ascension, skills, masteries and gear. Two of the same are two heroes. |
| Rarity | Rareté | Common, uncommon, rare, epic, legendary, mythic. Shown by color and always by pips. |
| Affinity | Affinité | Tide, ember, grove, void. Tide beats ember, ember beats grove, grove beats tide (`Affinity.edge`). Always with its symbol. |
| Role | Rôle | Attack, defense, health, support: what the hero's skills are made for. |
| Faction | Faction | One of thirteen peoples (`Faction`): its trial, its trinkets, its index bonus. |
| Stars | Étoiles | A hero's rank, 1 to 6; the level cap is ten a star. Gained by taking fodder at the cap. |
| Fodder, spirit | Fourrage, esprit | Heroes given to another to rank it up; a spirit counts as one hero of its stars. |
| Ascension | Ascension | Six steps of a little more of every stat, paid in potions of the hero's affinity. |
| Skill, book | Compétence, grimoire | Basic, active (with a cooldown), passive (`SkillData`). Books raise a skill's level. |
| Mastery, scroll | Maîtrise, parchemin | Three trees of six tiers; scrolls pay for them (`Mastery`). |
| Leader | Chef d'équipe | The first hero of a team: its `Lead` lifts everyone, in some places or everywhere. |
| Sheet | (no name) | A hero's numbers once everything is counted (`Sheet`), and its power. |
| Gear, piece, trinket | Équipement, pièce, bijou | Six pieces of armor and three trinkets bound to a faction (`Piece`, `Slot`). |
| Set | Set | Two or four pieces of the same family give a bonus or a power in battle (`GearSet`, `Power`). |
| Upgrade | Amélioration | A try at the next level of a piece, +0 to +16, for gold; it may fail. |
| Energy | Énergie | What the campaign, the dungeons and the keeps cost; made only from tokens (`Play.burn`). |
| Key, ticket | Clé, ticket | What the colossus, the spire, the trials and the arena cost; they come back with time. |
| Venue | (no name) | Where a battle is fought (`Venue`), with its own saved team. |
| Campaign, chapter, stage | Campagne, chapitre, étape | One road of 72 chapters of seven stages ("21-5": chapter 21 of the road, stage 5; `StageID.number`). |
| Act | Acte | Twelve chapters of the road, Act I to Act VI; each starts where the last ended (`Difficulty` in the code). |
| Week's goal | Objectif de la semaine | Where the steward sends the week's energy: balanced, growth, gear, potions or custom (`Programme.week`). |
| Wall | Mur, bloqué | A next stage lost three times over an hour; its card says why and offers a team that wins (`Wall`). |
| Built first | Construits en premier | Up to three heroes the steward grows before the others (`Account.focus`). |
| Dungeon | Donjon | Twenty-five stages with a boss at each end; the four gear dungeons give their sets, the labyrinth scrolls. |
| Keep | Sanctuaire | A dungeon of an affinity: its potions. |
| Colossus | Colosse | The boss that never falls; damage opens a chest. |
| Spire | Flèche | A hundred and twenty floors, a boss every ten, bosses changing each month (`Tower`). |
| Trial | Épreuve | Twenty-one stages of a faction, only its heroes. |
| Arena, rival, league | Arène, rival, ligue | Other guilds' defenses made by the game; the rating sets the league. |
| Shard, summon | Éclat, invocation | A shard calls a hero (`Summoning.call`). Its odds grow after a dry spell: the guarantee ("pity"). |
| Fusion | Fusion | Four epics of a month made into a legendary (`Fusion`). |
| Quest, mission | Quête, mission | Goals of the day, week and month; missions are the long list of goals done once. |
| Tournament | Tournoi | The week's theme: points, milestones, parts of the fusion (`EventState`). |
| Market | Marché | Six offers a day. |
| Hall | Hall | Stats of every hero of an affinity, raised with medals (`Hall`). |
| Index | Index | Every hero ever owned; a faction grows stronger as its heroes gather (`Index`). |
| Bench, training | Banc, entraînement | Heroes in no team learn a part of the campaign's experience; two training seats learn all of it. |
| Steward, programme | Intendant, programme | Spends energy and keys while the player works, as the programme says (`Steward`, `Programme`). |
| Tokens | Tokens | What the coding tools burn; French players say tokens too. Kept day by day, by tool, kind and model (`TokenBook`). |
| Deeds of a day | Ce qu'ils ont fait | Battles, wins, levels and summons a day's tokens were worth (`Deeds`). |
| Offering | (no name) | Tokens falling on the team the moment they are read (`StageModel.offer`). |
| Seat | Compte Claude | A Claude account of this Mac: its folder, its name, its key (`ClaudeSeat`). |
| Session key | Clé | What claude.ai gives a browser that signed in. With it, limits are read without the keychain (`SessionKeyStore`). |
| Pace | Rythme | The tokens a usual day burns. It sets what a unit of energy costs. |
