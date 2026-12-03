# Making mods

A mod adds to the game or changes it through data: JSON files and PNG icons. You don't need
Godot or the game's source. Put the mod in the `mods` folder beside the launcher, then turn
it on for a profile in the launcher's **Mods**.

`mods/ember_knights` is a complete example, shipped off. It adds:

- a class, the Ember Knight, with three spells and a talent tree;
- a race, the Emberkin;
- a trainer in Ashford Vale;
- a sword with its own icon;
- a creature with its own look;
- a quest.

Copy it to start your own.

## A mod

A mod is a folder, or a `.zip` of one, holding a `mod.json`:

```json
{
	"id": "ember_knights",
	"name": "Ember Knights",
	"version": "1.0",
	"author": "You",
	"description": "What it adds.",
	"game": "0.28.2",
	"requires": []
}
```

| Field | What it's for |
|---|---|
| `id` | The mod's own name: letters, digits and `_` only. Other mods and saves use it. Never change it once people play with your mod. |
| `name`, `version`, `author`, `description` | Shown in the launcher. |
| `game` | The game version you made it for. The launcher notes it once the game is newer, and the game warns if the mod is made for a newer game than it is. |
| `requires` | The ids of mods it needs. They load first. Without them, the mod is left out (the launcher says "needs ..."). |

Laid out inside, every part optional:

```
mod.json
data/...              changes to the game's own data files, at the same paths
classes/<name>.json   new classes
races/<name>.json     new races
looks/creatures.json  how creatures look
zones/<zone>.json     NPCs, creature spawns, chests and things placed in a zone
icons/<key>.png       icons (128 by 128 looks best)
```

Older mods that are `.pck` packs of replacement files still load. Changing the game this way
breaks with its updates, so use data where you can.

## Changing the game's data

A file in `data/` changes the game's file at the same path. Write only what changes. These
files can be changed:

| File | What's in it |
|---|---|
| `data/classic/items.json` | Items, by number. |
| `data/items.json` | The game's own items, and what vendors add (`vendors`). |
| `data/classic/creatures.json` | Creatures: name, levels, health, damage, loot, faction, spells. |
| `data/classic/loot_tables.json` | What creatures and chests drop. |
| `data/classic/vendors.json` | What vendors sell. |
| `data/classic/quests.json` | Quests' rules: what to kill or bring, rewards, levels. |
| `data/quests.json` | Quests' title, text, giver and ender. |
| `data/classic/gameobjects.json` | Chests and things to use. |
| `data/designs/<class>.json` | A class's spells, talents and trainer: `spellsword` (the game's one class for now). See `docs/spells/FIELDS.md` in the game's source, or read the files in an install's data. |
| `data/designs/professions/<name>.json` | A profession's recipes, nodes and enchants. |
| `data/classic/characters.json` | Starting gear by race and class. |
| `data/classic/player_tables.json` | Stats by race, class and level. |
| `data/classic/factions.json` | Who fights whom. |
| `data/classic/creature_class_stats.json`, `creature_class_damage.json`, `durability.json` | Creatures' stats by level, and repair costs. |

How a change is laid over the game's file:

- **Objects** merge key by key. Keys you leave out stay as they were. `null` deletes a key.
- **Lists of objects that each have an `id`** merge by id: a spell group's ranks, talent
  trees and their talents. A list of objects with a `name` but no `id` merges by name: a
  design's spell groups. Objects with ids or names the list doesn't have are added.
- **Anything else** is replaced: numbers, text, and lists of plain values.

Making Spark's first rank cost less mana and hit harder is
`data/designs/spellsword.json`:

```json
{ "spells": [ { "name": "Spark", "ranks": [
	{ "id": 900015, "cost_percent": 8, "effects": [ { "type": "school_damage", "value": [16, 20], "target": "enemy" } ] }
] } ] }
```

When two mods change the same value, the one that loads later wins, and `mods.log` names
both.

## Naming new things

You never pick numbers for new things. Give each one a name starting with `@`, and the game
gives it a number when it starts:

```json
{ "@ember_blade": { "like": 25, "name": "Emberforged Blade", "Quality": 2 } }
```

Use the same name anywhere the game's files have a number: a loot table, a quest reward, a
vendor's list, a spell's id, a trainer entry, a talent's ranks, a starting kit. For example,
`"reward_items": [["@ember_blade", 1]]`.

- A name is your mod's own. Two mods can both have `@sword` without clashing.
- `@other_mod:name` names another mod's thing. That mod must be in your `requires`.
- The game's own things keep their numbers: write `25`, not a name.
- A name is made where it's a key (`"@ember_blade": {...}`) or an `id` (`"id": "@ember_strike_1"`).
  A name you use but never make is reported in `mods.log`.
- A key made of numbers joined by `-` can hold names: `"@emberkin-@ember_knight"`.
- To write text that really starts with `@`, write `@@`.

Numbers are given fresh each time the game starts, so mods never clash:

- Turning a mod off frees its numbers.
- A game update that uses a number a mod had gets it, and the mod's thing simply gets another.

Saves keep your things by name, so they always come back right.

### Copying with `like`

`"like"` starts a new thing as a copy of an existing one, with what you write laid over it:

- In a data file, `like` names a key in the same file (`"like": 25` copies item 25), or an
  entry with that `id`.
- In a class's spells, `like` can name any spell rank of the game's classes or any spell of the
  game's data, creatures' included (`"like": 879`), or
  another rank of yours (`"like": "@ember_strike_1"`).

A copy's `id` becomes the new one's. `null` removes a copied field, such as
`"creature_types": null`.

## A new class

`classes/<name>.json`:

```json
{
	"id": "@ember_knight",
	"name": "Ember Knight",
	"plural": "Ember Knights",
	"description": "Shown at character creation.",
	"like": "Spellsword",
	"trainer": "ember_knight",
	"stats": [1, 0, 0, -1, 0],
	"races": ["Human", "Dwarf", "@emberkin"],
	"roles": ["Tank", "Damage"],
	"kit": { "items": [["@ember_blade", 1], [45, 1]], "proficiencies": ["2:7", "4:4"] },
	"start_spells": ["@ember_strike_1"],
	"bot_trees": [0],
	"design": { "spells": [ ... ], "talents": [ ... ] }
}
```

| Field | What it does |
|---|---|
| `like` | The game class whose rules it follows: for now only the Spellsword (and the default). Those rules are its stats by level, health, mana or rage, crit and dodge, the armour and weapons it may learn, and its gear's stat weights. |
| `stats` | Added to its `like` class's Strength, Agility, Stamina, Intellect and Spirit. |
| `races` | The races that can be it, the game's by name and mods' by `@name`. Leave it out for those that can be its `like` class. |
| `power` | `"mana"` or `"rage"`, if not its `like` class's. |
| `kit` | Its starting gear and proficiencies, in place of its `like` class's. Proficiencies are `"class:subclass"` of items. |
| `trainer` | The trainer list's key. An NPC with this `trainer` teaches it. |
| `design` | Its spells, talent trees and trainer entries, in the spell design format (`docs/spells/FIELDS.md`). Ranks with a `trainer` entry are taught. A rank's `icon` picks an icon key, yours or the game's. Its `text` is its tooltip. |
| `start_spells` | What a new character of it knows. |
| `roles`, `bot_trees` | The roles its bots may take, and the talent trees they spend points in (0 is the first). |

A mod class's spells get a spell family of their own, so your talents' `affects` reach only
your spells. Give a group `"tags"` and name them in `affects`.

Bots of a mod class fight with what they know:

- they heal when someone is hurt;
- they keep their buffs up;
- they open with debuffs;
- then they cast their damage spells.

## A new race

`races/<name>.json`:

```json
{
	"id": "@emberkin",
	"name": "Emberkin",
	"description": "Shown at character creation.",
	"like": "Human",
	"side": "alliance",
	"model": "human",
	"scale": 1.04,
	"start_zone": "Ashford Vale",
	"stats": [1, 0, 1, -1, -1],
	"classes": ["Spellsword", "@ember_knight"],
	"look": {
		"skins": ["#b98a6e", "#9c6f55"],
		"hair_colors": ["#2b1a14", "#c25a22"],
		"eye_color": "#ff8a2a",
		"glowing_eyes": true
	}
}
```

| Field | What it does |
|---|---|
| `like` | The game race whose rules it follows: its stats, starting gear and who fights it. |
| `side` | `alliance` or `horde`. |
| `model` | The body it wears: `human`, `orc`, `dwarf`, `wood_elf`, `undead`, `hornkin`, `gnome` or `troll`. |
| `scale` | Its size, 0.5 to 2. |
| `start_zone` | Where new characters start. |
| `stats` | Added to its `like` race's stats. |
| `classes` | The classes it can be. Leave it out for its `like` race's. |
| `look` | Its own colours, over its model's: `skins`, `hair_colors`, `eye_color`, `tusk_color`, `paint`, `glowing_eyes`, and the names of its features (`feature_title`, `feature_names`, `marks_title`, `marks_names`). |

## How creatures look

`looks/creatures.json`, by creature:

```json
{ "@emberwolf": { "like": 299, "color": "#a8402a", "size": 0.85 } }
```

| Field | What it does |
|---|---|
| `like` | Starts from a game creature's look (by its number). |
| `model` | The model it uses: `wolf`, `boar`, `bear`, `tiger`, `spider`, `scorpion`, `crab`, `tallbird`, `owl`, `bat`, `raptor`, `harpy`, `centaur`... The game's `mods` command lists them all when one is wrong. Or a race (`human`, `orc`...) for people. |
| `size` | A number, or `[width, height, length]`. |
| `color`, `band` | Colours. |
| `dressed`, `main`, `off`, `helm`, `cloak` | For people: dressed in clothes, and what they hold and wear. |

## Adding to a zone

`zones/<zone>.json`, its name in lower case with `_` for spaces: `ashford_vale`,
`harrowfield`, `emberhollow`, `redsand_coast`. Positions are in yards from the world's middle.
To find one, stand where you want a thing, log out, and read `player.position` (x, y, z) in
your character's save, in the profile's saves folder. In a development build, the console's
`pos` command shows it.

```json
{
	"npcs": [ { "name": "Knight-Captain Vessa", "subname": "Ember Knight Trainer", "node": "KnightCaptainVessa",
		"x": 9, "z": 6, "facing": 200, "race": "human", "trainer": "ember_knight" } ],
	"spawns": [ { "creature": "@emberwolf", "x": 70, "z": 80, "radius": 18, "count": 6 } ],
	"chests": [ { "object": "@ember_cache", "x": 40, "z": -20, "radius": 5, "count": 1 } ],
	"quest_objects": [ { "object": "@shrine", "node": "EmberShrine", "x": 12, "z": 30, "facing": 90 } ]
}
```

- **NPCs** stand on the ground at `x`, `z`. Their fields:
  - `trainer`: a trainer list's key;
  - `vendor`: a creature in `vendors.json`;
  - `stable`;
  - `race` and `appearance`;
  - `creature_entry`.

  Quests name an NPC by its `node`.
- **Spawns** are creatures roaming a circle.
- **Chests** and **quest objects** are game objects from `gameobjects.json`.

## Quests

A quest has two parts:

- **Its rules** in `data/classic/quests.json`: `kills` [[creature, count]], `items` to bring,
  `reward_items`, `reward_choices`, `money`, `level`, `min_level`, `prev`, `races`, `classes`.
- **Its words** in `data/quests.json`: `title`, `giver`, `ender` (NPCs' nodes), `details`,
  `objectives`, `progress`, `completion`.

Give both the same `@name`.

## Icons

`icons/<key>.png` is the icon `<key>`:

- an item's own with `"icon": "<key>"`;
- a spell rank's with `"icon": "<key>"`.

A PNG named as one of the game's keys replaces the game's icon.

## Testing

- Turn the mod on for a profile in the launcher and play. Make a profile of its own for
  testing, so your main characters' saves stay out of it.
- `mods.log` in the profile's saves folder lists the mods loaded and every problem found:
  - bad JSON, with its line;
  - names used but never made;
  - a `like` that isn't there;
  - two mods changing the same value;
  - missing requirements.

  The launcher's Profile Options opens that folder. Character select says when there are
  problems.
- In a development build, the console's `mods` command shows the same.

## Turning a mod off

Nothing is lost:

- **Its items** move out of the bags and gear into **Mod Items**, a button in the bags. They
  wait there, greyed, until the mod is on again, then right-click them or Take All.
- **Its spells, talents, quests and pets** are kept in the save, and come back with it.
- **Characters of its class or race** show "Needs the ... mod" at character select.
- **Bots of its class or race** wait in the roster.

## What mods can't do yet

- New 3D models, or new kinds of spell behaviour (spells can do anything the game's spells
  already do: damage and healing of any school, auras, procs, areas).
- New zones.
- Scripts.
