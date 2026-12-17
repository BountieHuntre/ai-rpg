# Aldgate's quests: the welcome chain and the cathedral's shipment

**Status:** built (2026-12-17). Where the build differs from the first draft, this page says what was built.

## What it is, and why
Aldgate is built but nobody sends you there and nothing happens in it. Harrowfield's levels end around 12, just when the city is reached through the west pass. These quests give the walk a reason: they draw players there from Wexford at about level 10, have them meet the King, and walk them past the places they'll keep coming back to (the cathedral, the trainers' halls, the inn, the Harbour).

The city has no creatures, so these are talk-to and delivery quests with modest XP, as classic's arrival quests in Stormwind are. Every name is the game's own.

## Where it goes
- **Giver:** Marshal Edric Thorne in Wexford. He is Harrowfield's main quest giver, with 7 quests.
- **Route:** Wexford, west over the pass, the Kings' Road, then the Gate of Kings, the King's Keep, and four stops round the city.
- **Levels:** taken from level 10, quest level 10-12.
- **Races:** the Alliance's (Humans, Dwarves, Gnomes, Wood Elves), as Aldgate is their capital.

## The quests

### 1. The welcome chain (seven quests in order, plus a class quest)

| # | Title | From | To | What you do | Reward |
|---|---|---|---|---|---|
| 1 | **Word for the Crown** | Marshal Edric Thorne (Wexford) | Captain Roland Ashe (Gate of Kings) | Carry the Marshal's sealed report on Harrowfield's troubles (the brigands, Grunmaw's gnolls, the mirefin) to the city's gate captain. | XP |
| 2 | **Through the Gate of Kings** | Captain Roland Ashe | Steward Corwyn Bask (the King's Keep) | Take the report up the Kings' Walk, past the statues, and up the stair to the Keep's steward. | XP |
| 3 | **An Audience with the King** | Steward Corwyn Bask | King Edmund Aldane (throne room) | Present the report to the King. He thanks you, says the crown will send men to Harrowfield, and asks you to know his city. | XP, 1 gold, and the **Stitched Satchel** (10-slot bag) |
| 4 | **The Dawn's Welcome** | King Edmund Aldane | Archbishop Oswin Hale (Cathedral of the Dawn) | The King asks you to receive the Archbishop's blessing in the cathedral. | XP |
| 5 | **A Room at the Gull** | Archbishop Oswin Hale | Marta Gull (the Gilded Gull) | The trainer sends you to the inn to rest. | XP |
| 6 | **Down to the Harbour** | Marta Gull | Harbourmaster Wenna Pike (the Harbour) | Marta sends you through the Harbour Gate to the Harbourmaster, who wants hands on the quay. | XP |
| 7 | **The King's Own** | Harbourmaster Wenna Pike | King Edmund Aldane | Report back to the King that you know his city. | XP, money, and a choice of three uncommon level-12 items (one cloth, one leather, one mail) from classic's item data |

**The class quest:** the Archbishop also gives **Halls of the Old Town**, which sends you to your own class's trainer: Ser Alys Hardwin in the Hall of Edges, Wystan Hawke in the Mews, or Morrow Quell in the Lamplit Crypt. For the Lanternbearer it is **The Lanternbearers' Lamps**, for Aldwin Lume in the cathedral itself.
- It is four quests, one per class (classic's `RequiredClasses`, `classes`), so each player sees only their own.
- It is a side quest beside A Room at the Gull, not a step of the chain. Bots leave class quests alone, so as a step it would have stopped them; as a side quest they can still finish the chain.

### 2. Shipment to Aldgate (from the vale)
This is classic Elwynn's **Shipment to Stormwind**, which was left out because the city didn't exist.
- In classic, William Pestle, who gives Kobold Candles, sends his brother a shipment. Here that giver is Ashford Vale's **Friar Osric**, after his Wax for the Chapel.
- He sends **Friar Osric's Shipment**, a crate of the priory's candles, to **Sister Maude Linden** in the Cathedral of the Dawn, not to the Harbourmaster. A friar's candles fit the cathedral better.
- It keeps classic's rules: quest level 7, from level 3, 3s 50c, and a choice of 15 Sparkcap Rockets, 5 Oil of Odric or 2 Elixirs of the Bull.
- It is independent of the welcome chain, so a player can do both.

## Example text
**Word for the Crown** (Marshal Edric Thorne):
> "You've done more for Harrowfield than half my watch. Now I need a rider I can trust.
>
> This report goes to the crown: brigands on the farms, gnolls in the hills, fish-men in the mere. Aldgate's walls are west over the pass, down the Kings' Road. Give it to Captain Roland Ashe at the Gate of Kings, into his hand and no other's."

**An Audience with the King** (King Edmund Aldane, on completing it):
> "Thorne's hand. He never writes unless the fire is already at the door.
>
> You'll have your soldiers, Marshal. And you, traveller, have my thanks. Stay a while. A kingdom is only words on a map until you've walked its streets."

## What it reuses, and what's new
**Reused:**
- `QuestDB`, `QuestLog`, the quest window, the quest log, the markers and the tracker;
- talk-to quests (the vale's Trouble in the Vale) and delivery quests (a letter given on taking, needed to hand in: `source_item` and `items`);
- class-only quests (`classes`);
- bots doing talk-to and delivery quests, and dropping ones whose ender they can't reach;
- the city's NPCs, which are already placed; the Harbourmaster is added to `aldgate.tscn` if missing.

**New:**
- **The game's own quest rules.** Every quest so far is a classic quest with the game's text, its rules exported from the classic database. No classic quest fits this chain, so:
  - a new file `data/own_quests.json` holds the rules for the game's own quests, ids from 960000, in the same fields as `data/classic/quests.json`;
  - `QuestDB` merges it as `ItemDB` merges `data/items.json`, and a mod can patch it.
- **The letter:** a quest item, **Marshal Thorne's Letter to the Crown** (960001), in `data/items.json`. It shows the sealed paper icon. It is given on taking each of the first three quests and taken on handing each in.
- **XP and money:** from classic's quest formulas at the quest's level (`QuestDB.xp_value`), as any quest's. The last quest pays about a level-12 quest's.
- **Shipment to Aldgate's rules** come from the classic database export (`QUESTS` in `extract.py`), with its item, the three reward items and their spells named in `renames.py`.
- **Icons by word** (`data/icons.tres`): shipment (a candle), elixir, oil of, rocket.

## Files and data it touches
- **New:** `data/own_quests.json`.
- **Changed:**
  - `data/quests.json` (the text);
  - `data/items.json` (the report);
  - `scripts/quests/quest_db.gd` (merging the own rules);
  - `tools/classic_db/extract.py` (`QUESTS` gains Shipment to Stormwind) and `renames.py`, then `data/classic/quests.json`;
  - `scenes/levels/aldgate/aldgate.tscn`, only if an NPC is missing;
  - item icons for the report;
  - `CLAUDE.md` and `TODO.md` (TODO's Aldgate line goes).

## How it's checked
- **Each quest, end to end,** in a scratch save at level 10, walked from Wexford over the pass and through every step. For each quest:
  - the "!" and "?" markers;
  - the tracker and the quest log;
  - the report taken on handing in;
  - XP, money and the item rewards;
  - quest 5 offering only your own class's trainer, tried with all four classes.
- **Shipment to Aldgate,** taken in Harrowfield and handed in at the Harbour.
- **Bots** take the chain and finish it on their own: a level 10 bot walks to Aldgate and hands in.
- **Bot chat:** a bot asked about the King or the Harbour answers from the layout.
- **Logs:** no errors.
