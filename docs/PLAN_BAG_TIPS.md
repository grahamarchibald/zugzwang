# 0.65 plan · Bag improvements and first-time tips

Status: **plan for approval.** Nothing here is built yet.

## Where the bag is now
- **Size:** 16 slots to start; bigger bags are bought at Udo's and in Eisenfurt. Potions stack to 20 and junk to 10.
- **Order:** fixed. Gear goes in slot order with the best first, then everything else by id.
- **Selecting an item** shows its stats, a comparison with what you wear, and **Equip** and **Drop** buttons.
- **Selling:** only at shops, one item at a time, apart from "Sell all junk".
- **When the bag is full:** the loot window lists your five cheapest things to drop. Whatever doesn't fit is lost
  when you walk on.
- **Not there yet:** a key to open the bag, a stash, buyback, protection for favourite items, and filters.

## Bag: what to add, best first

### Tier 1: the big wins
1. **B opens the bag** (the Equipment tab) from anywhere on the map, and the HUD gets a small bag icon with
   `12/16` on it. The icon turns amber at two free slots and red when full, so you know before a fight, not after.
2. **Quick actions on an item:**
   - right-click or double-click a piece of gear to equip it;
   - shift-click to drop it, with a confirm step for blue and better;
   - hover shows the comparison straight away (it already does on the paper doll; this brings it to the bag
     squares).
3. **Filter tabs and sorting** above the grid.
   - Tabs: *All · Gear · For me · Upgrades · Potions & Junk*. "For me" hides what your class can't wear;
     "Upgrades" shows only items with a green arrow.
   - A sort button cycles through *Slot · Item level · Value · Newest*, and the choice is remembered.
4. **Lock an item** (a padlock on its square, toggled with L or a button). A locked item:
   - is never offered in "make room" lists;
   - can't be dropped by accident;
   - is never sold by "Sell all".

   Equipped heirlooms and set pieces lock themselves.
5. **A better "bag full" loot window.**
   - **Swap:** pick the loot item and the bag item it replaces in one click.
   - **Take upgrades** next to Take all.
   - Coins and potions always go in, since they never need a slot.
   - It says exactly what will be left behind before you leave.

### Tier 2: make selling and space painless
6. **Outgrown gear:** anything strictly worse than what you wear, in every stat that matters to you, gets a faint
   "outgrown" mark. Shops get one button: **Sell junk and outgrown (+N credits)**, which never touches locked items.
7. **Buyback:** each shop keeps the last 10 things you sold for this visit, at the price you got. Mis-sells can be
   undone.
8. **The stash** (*die Truhe*): a chest in the Tatzelwurm inn and one in Eisenfurt.
   - 40 slots, one shared store reachable from either chest.
   - **Shared by every hero on the computer,** so a hero can pass a good item to a new one.
   - It opens next to the bag; click moves an item between them.
9. **The key ring:** quest items (seals, letters, keys) go on a separate ring that takes no bag slots. It shows as
   a row under the bag.

### Tier 3: polish
10. **"Equip best"** for a slot when it's empty or you pick a new class or specialisation. It's a suggestion; you
    confirm it.
11. **Item names in German** in the bag tooltip under the English (*das Schwert, der Helm*), coloured by gender and
    spoken on click, like the word cards.
12. **Bag upgrade reminders:** the next bag's price shows on the bag panel ("Next bag: 24 slots, 300 credits at
    Udo's").

I'd build all of Tiers 1 and 2. Tier 3 is optional (11 is cheap and fits the German side of the game).

## First-time tips

### How they work
- **Each tip shows once, the first time something happens:** a small parchment card with an arrow pointing at the
  thing it explains.
  - It has a title, one or two short sentences, and a German word that fits (e.g. *die Tasche*, the bag), coloured
    and spoken like the rest of the game.
  - Buttons: **Got it**, and **Turn tips off**.
- **They never block play:**
  - Battle tips wait for your turn.
  - Dialogue tips wait until the talk ends.
  - Only one card at a time; the rest queue, with at least 20 seconds between cards.
- **Settings → Help:** *First-time tips on/off*, and *Show all tips again*.
- **Old saves:** tips are switched off by default for heroes that are already past level 3, so you and your brother
  aren't flooded.
- **Seen tips** are stored with the hero, so a new hero gets them again (the stash is the only thing shared). There's
  also a **Tips page in the Journal** listing every tip you've seen, to re-read.
- **Words:** each tip's text lives in `data/tips.json`, so wording is easy to change without touching code.

### The tips (about 26, in rough order of meeting)
| When | Tip |
|---|---|
| Start, first move | Click the ground to walk; WASD and the arrow keys work too. |
| First NPC with ! | ! means a quest; talk to accept it. It then shows on the tracker. |
| First quest accepted | The tracker on the right; T sets which quest is shown; J is the Journal. |
| First German word | Coloured words are German: hover to read, click for the word card. Colours mean gender. |
| First battle | Turn order, your resource bar, and the ability bar; hover any ability to read it. |
| First proc glow | A glowing button means a free or empowered move; use it before it fades. |
| First foe intent | The icon over a foe says what it'll do next; red means a big hit is coming. |
| First low health | Potions: up to 2 per fight. |
| First win and loot | The loot window: take all, or pick. |
| First NEW item | NEW squares in the bag; green arrows mean upgrades; B opens the bag. |
| First bag nearly full | The bag icon is amber: sell at a shop, or lock what you want to keep. |
| First level up | Stat points (Strength, Constitution, Intellect, Agility) and talent points; T opens the hero screen. |
| Class choice (Abbey) | What each class does, and that talents can be reset later. |
| Specialisation choice | Specs change your core ability; reading the cards first is worth it. |
| First shop | Haggling in German, and selling junk. |
| First Rast (campfire) | R to rest: answer words to heal. |
| First Übung | The quiz: words you miss come back sooner. |
| First map open | M: Area and Region tabs, fog, quest markers. |
| First hearth or travel | Travelling home, and where the hearth is set. |
| First foe roaming | Foes on the map: walk into them to fight; stronger ones have a red name. |
| First bounty board | Daily contracts for Marken and renown, after level 10. |
| First Duel Hall | The ladder, Marken, and the practice ring. |
| First dungeon / delve | Health carries over between rooms; delve tiers. |
| First Bestiary page | J → Bestiary; beat a foe 5 times to master it. |
| First stash | Shared chest between heroes. |
| Renown | XP past the level cap fills renown ranks. |

### Tests
- Every tip has a trigger that fires in a real playthrough (a test replays each trigger).
- A tip never shows while dialogue or a menu is open.
- Turning tips off stops every one.
- "Show all again" resets them.
- Old saves start with tips off past level 3.
- The fuzz runs see no tip errors.

## Size and order
- **About two sessions of work as 0.65:** bag Tiers 1 and 2 first, then the tip system and all its tips, then
  tests and docs.
- **Version and saves:** both go in one version, with a save-format bump that adds locked items, the stash and seen
  tips, and loads old saves safely.
