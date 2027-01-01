# Dev notes

One entry per update, oldest first. Pictures are from the build at that update (for 0.5 and 0.8, the next one, which first captured those screens).

## 0.1 · Design and battle engine (8f2e81d)
- Design doc, roadmap and V1 plan; three classes (Warrior, Paladin, Mage) with resources, skills and talent trees.
- Data-driven game data (`data/*.json`): classes, skills, statuses, talents, enemies, items.
- Turn-based 1v1 battle engine, enemy AI and an AutoPilot that plays the player's side; unit tests.

## 0.2 · Balance simulator (56da898)
- `tests/sim_balance.gd` plays thousands of fights per class per enemy and reports win rates.
- First tuning pass on damage, health and costs from its numbers.

## 0.3 · First playable UI (bd5dee3)
- Main menu, character creation, hub (talents, equipment) and battle screen; UI smoke test; macOS export preset.

<img src="devnotes/03_new_game.jpg" width="360"> <img src="devnotes/03_battle.jpg" width="360">

## 0.4 · Chapter 1 story and paper dolls (5426fc6)
- *Ash and Harvest*: 2 zones, 14 quests with dialogue, battles, choices and rewards; two branches; flags that change
  later dialogue.
- Paper-doll characters that show equipped gear; skin and hair picked at creation.
- Enemy level scaling, damage-type weaknesses, new enemies and items.

<img src="devnotes/04_dialogue.jpg" width="360"> <img src="devnotes/04_battle.jpg" width="360">

## 0.5 · Storybook look and combat reskin (05b2dba)
- Parchment, ink and terracotta palette; Cinzel and Alegreya fonts; paper-grain overlay.
- Ink-drawn battle backdrops; framed nameplates, round banner, parchment chronicle, wooden action bar with icons.
- Spellbook (K): abilities and talents, view only, in battle.

<img src="devnotes/05_battle.jpg" width="360"> <img src="devnotes/05_spellbook.jpg" width="360">

## 0.6 · The walkable world (e227fc6)
- Eight maps in 3/4 top-down view (`tools/build_maps.py`), y-sorted props, a walking doll that shows your gear.
- WASD or click-to-move, NPCs with ! / ? markers, battle spots, quest-gated exits, roaming foes, dark lit maps.
- The hub becomes the Journal (J). Tests check every map is walkable and reachable.

<img src="devnotes/06_world.jpg" width="360"> <img src="devnotes/06_dialogue.jpg" width="360">

## 0.7 · Combat depth (a28c064)
- Procs that make action buttons glow; the enemy's next move shown above its nameplate.
- Interrupts and defensive skills per class; bosses telegraph big moves a turn ahead.
- Sound effects and hit feedback.

<img src="devnotes/07_windup.jpg" width="360"> <img src="devnotes/07_proc.jpg" width="360">

## 0.8 · Character sheet, maps, bigger window (390e739)
- T: stats, the character large in the centre, and the talent tree as icon nodes.
- M: area map of the current map and a region map of how maps connect.
- The window opens maximized (F11 fullscreen); the map camera shows more, with wheel zoom.

<img src="devnotes/08_sheet.jpg" width="360"> <img src="devnotes/08_map.jpg" width="360">

## 0.9 · Combat layout and art style test (33b129f)
- Battle laid out after your references: big fighters, corner nameplates, two rows of square skills, Momentum bar.
- Style test: one hero, wolf, backdrop and five icons in three treatments (A Gilded Ink, B Oil Painting,
  C Grim Engraving). You picked **B**.

<img src="devnotes/09_battle.jpg" width="360"> <img src="devnotes/09_style_board.jpg" width="360">

## 0.10 · Battle figures in style B (99988d5)
- Every hero and enemy rebuilt from SVG parts on rigs (humanoid plus 7 creatures), with soft light and rim light.
- Gear swaps by swapping parts; colours follow the character (skin, hair, armour, class trim, weapon).
- Attack, cast, hit and death animations.

<img src="devnotes/10_heroes.jpg" width="360"> <img src="devnotes/10_enemies.jpg" width="360">

## 0.11 · Battle backdrops in style B (564d975)
- Seven painted scenes: meadow, harbour town (also the main menu), forest, cave, fields, ruins, crypt.
- Scaled to fill any screen, with the fighters' feet always on the painted road.

<img src="devnotes/11_backdrops.jpg" width="360"> <img src="devnotes/11_battle.jpg" width="360">

## 0.12 · Millbrook, the harbour town (4ecbd77)
- Millbrook rebuilt on three terraces where the brook meets the sea: hall and chapel, market, quay, piers, tidal
  mill, a ship, a mole with a tower, a lighthouse, gulls. Two new townsfolk.
- New tiles (sea, quay, piers, stone walls, stairs); slate and terracotta roofs; painted light and shade on every
  outdoor map.

<img src="devnotes/12_harbour.jpg" width="360"> <img src="devnotes/12_quay.jpg" width="360">

## 0.13 · Skill icons in style B (1fd6045)
- 32 painted icons (`tools/make_icons.py`) on the action bar, spellbook, talent tree and enemy intent.
- Sharp at any size; greyed when unusable; cooldown veil kept.

<img src="devnotes/13_icons.jpg" width="360"> <img src="devnotes/13_battle.jpg" width="360">

## 0.14 · The story starts in the harbour (8a344d5)
- A new game starts on Millbrook's quay, off the morning boat. Hale recruits you there and sends you up the west road
  to Ashford Priory for the first Burrowkin fight.
- Hale waits at the Priory after that first quest and returns to Millbrook after *Report to Millbrook*. The road between
  the two is open from the start.

## 0.15 · Side-on screens and a new Chapter 1 (88b8b0b)
- Exploring moves from the 3/4 tile maps to side-on painted screens with click-to-walk: 19 screens in six areas
  (Saint Ivo's Abbey, Millbrook, Copperhollow, Thornfield, Lantern Wood, Gull Point), two to four screens each. Walk off
  an edge or click a labelled door to move on. Figures walk with a stride.
- Click people to talk, click roaming foes to fight; foes wander and come back after a while.
- A HUD bar along the bottom: portrait, level, health, mana, experience, place, objective, credits, and buttons for
  Character, Journal, Map and Menu. The map shows every screen as a card.
- Health and mana now carry over between fights and refill over about a minute; Sister Wenna and Dobbs at the inn
  refill them at once. Losing leaves you at a quarter of your health.
- New original Chapter 1, *Lights on the Rocks*: 14 quests about wreckers luring ships onto the rocks off Gull Point,
  with the same branches and choices as before. Old saves restart at the Abbey.

<img src="devnotes/15_world.jpg" width="360"> <img src="devnotes/15_map.jpg" width="360">

## 0.16 · Humble beginnings and a cleaner finish (ca71b63)
- Every hero starts in a linen shirt, leather britches and boots, with a wooden training sword (Warrior), a knotted
  club (Paladin) or a crooked branch (Mage), and no shield or tome.
- The first quests fit you out, and the kit goes straight on: Sister Wenna gives a shield or a tome, Reeve Maren a
  squire's harness or robes, and the Tunnel-boss's hoard a real longsword, mace or staff. Each class gets its own lines.
- Cleaner art: about half the loose brushwork in the scenes and battle backdrops, much less paper grain over the
  screen, and softer shading on the figures.

<img src="devnotes/16_start.jpg" width="360"> <img src="devnotes/16_heroes.jpg" width="360">

## 0.17 · Iron, Salt, Flame and Tide; choose your path (4b28c11)
- Four new stats from the coast replace Might, Finesse, Arcana and Focus. **Iron**: weapon damage and a little armour.
  **Salt**: health, healing, resisting crits, poison and bleeding, faster recovery. **Flame**: spells, ward and crits.
  **Tide**: turn order, block and Momentum. Old saves keep their points.
- A new game starts as a classless **Wanderer** with a knotted club, Bash and Grit. After the cellar and the wolves,
  Prior Benet opens the old armoury: take the sword (Warrior), the shield (Paladin) or the staff (Mage). Skills and
  talents for your level open, and your attribute points come back to spend again. The road to Millbrook opens after.

<img src="devnotes/17_choice.jpg" width="360"> <img src="devnotes/17_sheet.jpg" width="360">

## 0.18 · A choice you earn
- The armoury now opens after you beat the Tunnel-boss of Copperhollow as a Wanderer (about 5-10 minutes later than
  before). Reeve Maren gives you a padded gambeson for the mine; the Tunnel-boss is tuned for a Wanderer.
- The Wanderer gains an interrupt on Bash and **Hold Fast** at level 3. The armoury fits out armour with the weapon;
  the second piece of kit comes from the lookout's stolen goods at Gull Point.
- The choices read "Warrior's sword", "Paladin's shield" and "Wizard's staff"; Wanderer talents just say "Locked".

<img src="devnotes/18_choice.jpg" width="360">

## 0.19 · Folklore names and the adventurer's cloak
- The cast and places now have names from German and Norse folklore. Saint Ivo's → **Saint Wendel's Abbey**,
  Millbrook → **Mühlbach**, Copperhollow → **Kupferberg**, Thornfield → **Dornfeld**, Lantern Wood → **Eichwald**,
  Gull Point → **Möwenspitz**, the Crooked Kettle → **the Tatzelwurm**, burrowkin → **kobolds**.
- People: Prior **Benedikt**, Sister **Walburga**, Brother **Anselm**, Reeve **Gerlinde Brandt**, Sergeant **Hagen**,
  Harbourmaster **Ubbo**, **Kuno** the innkeeper, **Ortwin** and **Liesl Acker**, **Hedwig** and **Ruprecht
  Eschbach**, **Edda Moor**, **Gerrit**, Keeper **Knut**, Captain **Ranna Venn**, Two-Knife **Jörg**, the **Irrlicht**
  (the Lamplighter), the **Draugr** (the Grave Warden) and the bear **Old Bruin**. Only text changed; ids did not.
- The armoury now gives your weapon and an **Adventurer's Cloak**, with no plate. Its pockets hold one more potion per
  fight (3 instead of 2). The cloak takes your class colour and has a hood down on the back.
- The staff choice reads "Mage's staff".

<img src="devnotes/19_names.jpg" width="360"> <img src="devnotes/19_cloak.jpg" width="360">

## 0.20 · Learn German as you play; make your hero
- **German reader mode.** German comes into the story a little at a time, like a graded reader. Choose how much you
  already know (off, beginner, **A1** by default, A2, B1), the pace and how much English help you want, on the new
  game screen, in the pause menu or in the Journal.
  - 186 words and phrases and 84 whole lines of German. Words drop into the English ("the Keller", "Lampenöl"); whole
    lines show in German with the English underneath.
  - Nouns are coloured by gender (der blue, die red, das green, plural brown). Hover any word for "der Keller =
    cellar"; new words show their English the first few times.
  - Signs, the objective and buttons join in (Garten, Marktplatz, Weiter, Kämpfen!). Words for you follow your hero:
    Wächter or Wächterin.
  - The Journal's new **Words** tab lists every word you've met.
- **Character creation.** Build (masculine or feminine face), 8 hairstyles, 10 hair colours, 5 beard options and 7
  skin tones. The women of the coast now have their own faces and hair, and some of the men have beards.
- **Specialisations, revised** (planned; see ROADMAP): Warrior: Shieldwall, Berserker, **Hunter** (bow or crossbow).
  Paladin: **Donar's Hammer** (Retribution-style), Hospitaller, **Sun-priest** (a holy damage caster). Mage:
  **Root-witch** (roots, poisons, thorns), Hearthfire, **Holle's Frost** (the Frost Mage).

<img src="devnotes/20_german.jpg" width="360"> <img src="devnotes/20_words.jpg" width="360"> <img src="devnotes/20_new_game.jpg" width="360">

## 0.21 · Known, learning, new: words coloured like a subtitle reader
- Every German word is now coloured by how well you know it: **known green, learning orange, new purple**. Words at
  your starting level begin known; new words are purple (with the English after them) for their first sightings,
  then orange, then green once you've met them often.
- **Click any German word** for its card: the word with der/die/das, the English, its level and how often you've met
  it, with buttons to mark it Known, Learning or New. Your marks always win and are saved.
- Whole German lines are coloured **word by word** too: about 300 more words from the lines (with their forms, so
  *bin, ist, sind, war* all count as *sein*) each have their colour and card. Names stay plain.
- The Journal's Words tab counts known / learning / new, filters by status and opens the same card. The new
  **Colours** setting switches back to the gender colours (der blue, die red, das green).

<img src="devnotes/21_line.jpg" width="360"> <img src="devnotes/21_card.jpg" width="360"> <img src="devnotes/21_words.jpg" width="360">

## 0.22 · Start from the most common words; pronunciation; right-click to change colour
- Words now **start by how common they are**: each has its rank in a list of the 50,000 most common German words.
  At A1 the 500 most common start green, the next 1,000 orange, the rest purple (other levels shift the bands).
- **Click** a word: its card now shows its **gender**, its **pronunciation** (IPA, and **Hear it** if your computer
  has a German voice) and how common it is ("common: #1,673").
- **Right-click** a word to cycle its colour: green → orange → purple → green. Works in dialogue and the Words tab.

<img src="devnotes/22_card.jpg" width="360"> <img src="devnotes/22_line.jpg" width="360">

## 0.23 · Specialisations, German in battle, music
- **Specialisations.** After Two-Knife Jörg, Benet's quest **The Second Piece** (level 5) lays out three pieces of
  kit for your class. The one you take makes you a specialist:
  - **Warrior**: Shieldwall (round shield), Berserker (bearded axe), Hunter (hunting bow).
  - **Paladin**: ★ Donar's Hammer (thunder warhammer), Hospitaller (Saint Wendel's reliquary), Sun-priest (Sunna's censer).
  - **Mage**: Root-witch (mandrake root), Hearthfire (ember brazier), ★ Holle's Frost (Frau Holle's snow-glass).
- Each gives its **signature ability** at once, a second at level 7 and a **capstone** at 9, a **mastery** that grows
  every level, and three **pick-one-of-three rows** (levels 6, 8, 10) that you can change any time. The Character
  screen (T) shows them under the class tree. The new weapons and charms have their own art.
- **German in battle.** With the reader on, skills, enemies and conditions have one German name each, everywhere
  (Wuchtschlag, Kobold-Stollenboss, Frostnova), and the battle log is German you can click, counted once per fight.
- **Übung.** A five-question practice quiz: from the victory screen ("words from this fight") or the Journal's Words
  tab. Right answers count as extra sightings; missed words go back to orange.
- **Music and ambience.** Generated tunes for the title, the abbey, Mühlbach, the fields and woods, the wild coast,
  the mine, battles and bosses, with surf and gulls on the quay, wind, birds, dripping caves and the inn's fire.
  Volume sliders on the main menu (Sound) and in the Journal's new Sound tab.
- Fixed: the main menu now names Chapter 1 correctly (Lights on the Rocks).

<img src="devnotes/23_specs.jpg" width="360"> <img src="devnotes/23_spec_sheet.jpg" width="360"> <img src="devnotes/23_battle_de.jpg" width="360">
<img src="devnotes/23_victory.jpg" width="360"> <img src="devnotes/23_uebung.jpg" width="360"> <img src="devnotes/23_sound.jpg" width="360">

## 0.24 · Shops and better loot
- **Two shops in Mühlbach.** **Hiltrud the Smith** stands by the town gate (weapons, shields, plate); **Udo the
  Peddler** is in the market square (potions, staves, tomes, robes, charms). Each shows what your class can use, up to
  two levels ahead, with how it compares to what you wear, and buys your spare gear at 30%.
- **Specials**: each shop has two items with bonus stats, new after every quest you finish.
- **Haggle in German.** Say *Zu teuer!* and the keeper offers a lower price in German words: *Für dich:
  dreiundachtzig.* Pick the number you heard (watch out: German says the units first, so that's 83, not 38). Get it
  right and the price drops 15%; get it wrong and they won't haggle over it again until the next quest.
- **Loot with bonus stats.** Rares and epics that drop now roll one or two bonus stats and a name to match:
  *Banded Iron Shield of the Oak* (+health), *Red Lantern Cutlass of the Tide*...
- **Effect epics.** The Warden's weapons gained effects, and there are four new epics: the **Gull Feather** (act first,
  big first hit; Udo sells it), the **Lindworm Scale** shield (Hiltrud), **Nixie's Mirror** for mages and the
  **Wrecker-King's Coat** (stronger as you're hurt) from the wilds.

<img src="devnotes/24_smith.jpg" width="360"> <img src="devnotes/24_shop.jpg" width="360"> <img src="devnotes/24_haggle.jpg" width="360"> <img src="devnotes/24_sell.jpg" width="360">

## 0.25 · Your abilities, your choice
Six changes from playtesting.
- **The German voice speaks German.** "Hear it" used to ask the computer for a German voice and often got an English
  one. The game now ships its own German recordings (about 1,100: every word with its article and forms, plus the
  pieces numbers are made of, so shop prices are spoken too). Settings → Sound → **German voice** can switch to your
  computer's voice; it will only ever pick a German one, and **Test** plays a sample. To get a better Mac voice:
  System Settings → Accessibility → Spoken Content → System Voice → Manage Voices → German → Anna.
- **Rast.** When you are hurt, a campfire button (**R**) appears in the bar. Sit down and go over five German words:
  each right answer restores 15% of health and mana, 5% more for every right answer before it in a row (five in a row
  is a full rest). A wrong answer restores nothing and breaks the streak, and nothing recovers on its own while you sit.
  A new hero starts with the commonest A1 words.
- **Abwehr (Defend) makes sense now.** Brace: take half damage until your next turn, get back about a third of your
  Rage or Mana, and your next attack is a **Riposte** (+40% damage, double Momentum). Read the enemy's next move on
  its nameplate; when a big hit is coming, Defend, then punish. **Hold Fast** is gone. The class defensives (Shield
  Wall, Divine Protection, Ice Block) **no longer use your turn**. The **Momentum** bar's tooltip explains how it fills
  (+8 per hit, +4 more on a crit, +5 when you're hit, double on a Riposte); every class has its finisher from the start.
- **Abilities live in the talent tree.** A class starts with two abilities and its finisher. Everything else, the
  interrupt and the defensive too, is learned in the tree, which has three themes per class (Warrior: Bulwark,
  Bloodletter, Warlord; Paladin: Crusader, Justicar, Lightbearer; Mage: Frost, Fire, Arcane). Every node says what it
  does, **why you'd take it**, and what each rank adds. 9 points by level 10 against about 25 ranks: you build one
  fighter, and the Character screen names your path ("Bloodletter-Bulwark"). Specialisations give their signature at
  once; their second ability and capstone are now choices in the level-8 and level-10 rows. **Old saves get their
  talent points back** to spend in the new tree.
- **The map shows what you know.** Places you've visited, the ones next door (dashed, "? unexplored"), places people
  mention ("New on your map"), and quest places. A legend explains the icons: **!** new quest, gold **?** hand it in
  here, grey **?** where an under-way quest goes back to, a sword on a red badge for a story fight, and a paw print where foes
  roam (replacing the red ✕). Quests now end by going back to whoever gave them.
- **Loot the enemy.** After a win the enemy glints and **✦ Loot** opens what it left: coins and sometimes a piece of
  gear for your class. **Take** or **Take all**: it goes into your bag, never onto you, and is marked **NEW** in
  Equipment with how it compares (the Journal button gets a dot). Anything you leave is picked up when you Continue.

<img src="devnotes/25_talents.jpg" width="360"> <img src="devnotes/25_journal_talents.jpg" width="360"> <img src="devnotes/25_map.jpg" width="360"> <img src="devnotes/25_rast.jpg" width="360"> <img src="devnotes/25_loot.jpg" width="360"> <img src="devnotes/25_voice.jpg" width="360">

## 0.26 · Three characters
- **Up to three heroes.** The title screen lists your characters, each with a small portrait, level, class (and
  specialisation) and where they are, plus **Play** and **Delete** (press Delete twice to confirm). **Continue** opens the
  one you played last, and **New Game** fills the first empty slot; when all three are taken, delete one to make room.
  Your existing save is slot 1, so nothing is lost.

<img src="devnotes/26_characters.jpg" width="480">

## 0.27 · Zugzwang
- **The game has a name: Zugzwang.** German, from chess: the position where every move you can make weakens you. It's
  on the title screen, the window and the Mac menu bar. Godot keeps saves in a folder named after the game, so the
  first time Zugzwang starts it copies your characters and settings over from the old *Duel RPG* folder (the old
  files are left where they were).

<img src="devnotes/27_title.jpg" width="480">

## 0.28 · Difficulty and playtest mode
- **Three difficulties**, picked when you make a hero. **Story**: enemies have 20% less health, hit 25% softer and now
  and then waste a turn. **Normal**: tougher (+10% health, +50% damage), and enemies play smart: they finish you when
  they can, wait out Shield Wall or Ice Block instead of hitting into it, and wind up big moves when your interrupt is
  on cooldown. **Hardcore**: Normal, but death is permanent. Lose once and the hero's slot becomes a memorial on the
  title screen († name, "Fell at level 8 to the Dire Bear", *Lay to rest*). Fleeing still saves you. Story and Normal
  can be switched in the pause menu. Existing heroes are on Normal, which is **harder than before**: switch to Story
  in the pause menu if it's too much.
- **Balance:** Mage is sturdier (more health per level), Flash of Light heals less and has a 2-turn cooldown, Mending
  Light heals a little less, Paladin gains a little less health per level.
- **Playtest mode (F9 on the title screen):** a tester's bench. Build any class at level 1–10 with a specialisation,
  gear and talents; explore with it (F9 again in the world: heal, credits, level up or down, travel anywhere), or fight
  any enemy at any level in the arena and read a report afterwards: rounds, health left, potions, damage by ability.
  *Sim ×20* runs twenty automatic fights for a win rate. Your three characters are never touched.
- **Duel Hall** designed (see ROADMAP): it opens in the first city, at the start of Chapter 2 (level 10+).

<img src="devnotes/28_difficulty.jpg" width="360"> <img src="devnotes/28_fallen.jpg" width="360"> <img src="devnotes/28_playtest.jpg" width="360">

## 0.29 · The Duel Hall of Eisenfurt
- **Eisenfurt, the first city.** Finish *The Irrlicht* and the barge master on Mühlbach quay takes you upriver to
  Eisenfurt: a river quay (Bargewoman Wilma, Sister Ottilie who heals, the Hall Crier) and the **Duel Hall**, a stone
  hall with a chequered ring. Earlier hints: a travelling duellist at the Tatzelwurm inn puts Eisenfurt on your map,
  and Two-Knife Jörg, if you take him alive, says he once made Springer there.
- **A ladder of chess ranks.** Talk to Hall-Mistress Gerlinde. Everyone starts as a **Bauer** (pawn) and climbs to
  **Springer**, **Läufer**, **Turm**, **Dame** and **Großmeister**: beat two of a rank's three challengers (skip the one who counters you), then its holder,
  to be promoted. Your rank is your title ("Springer of Eisenfurt") on the HUD, the character sheet and the title
  screen. 21 duellists are heroes like you, with a class, a specialisation, talents, gear and a fighting style
  (aggressive, turtle, burst, control). They don't show their next move: they decide on their turn, as you do. Each
  says a line of German before the bout (click the words). Großmeister Aurel studies you first and picks
  a different build against each class.
- **Falk Treidler, the rival**, is never your class and has one bout per rank, with a small story about his family's
  barge.
- **Rules of the ring:** full health, one potion from the hall, and nothing to lose: no XP, credits or health outside
  the ring, and **nobody dies, even on Hardcore**. Lose and retry.
- **This week's modifier** (changes every Monday): Brandwoche (every hit +20%), Eisenwoche (no potions), Stille Woche
  (interrupts one turn sooner), Blutmond (lifesteal), Glückswoche (more crits), Flutwoche (more resource).
- **Marken** for every win (more for holders, Falk, and the week's first win) buy potions and six **side-grades** from
  Quartermaster Bertram, each with a minus as well as a plus and a rank to reach first, up to the Grandmaster's Mantle
  (*Zugzwang*: you always act first). No premium currency. The **practice ring** rematches anyone you've beaten.
- **Balance:** in the ring each class and specialisation gets a health, damage and healing adjustment so hero against
  hero is fair (simulated until every spec wins about half its duels; Shieldwall and Hospitaller turtles would
  otherwise never lose, Warriors never win). It only applies in the hall. Item cards now show minus stats too.
- **Not yet:** class trials and hall cosmetics (see ROADMAP).

<img src="devnotes/29_eisenfurt.jpg" width="360"> <img src="devnotes/29_hall.jpg" width="360"> <img src="devnotes/29_ladder.jpg" width="360"> <img src="devnotes/29_quartermaster.jpg" width="360"> <img src="devnotes/29_duel.jpg" width="360">

## 0.30 · Specs redesigned: blood, hex and two kinds of hunter
- **Berserker is now a blood warrior** (lifesteal and self-healing, in the spirit of a blood knight). Mastery *Wolf's
  Blood*: lifesteal on every hit, and healing past full health becomes a **Blood Shield** (up to a quarter of your
  health). Signature **Wergeld**: a hit that heals you for a share of the damage you took in the last two turns, so
  it is best right after a big blow. New options: **Bloodletting** (Aderlass, a bleed that heals you as it ticks),
  **Thick Blood**, **Blood Price**, **Red Mist**. Bloodrage (which cost health) is gone.
- **The Hunter chooses a path** at *The Second Piece*: Benet lays out a fourth piece for warriors.
  - **Longbow**: Aimed Shot is now instant and pierces half the armour; **Boarhound** (Saupacker) lames the target and
    a hound worries it (replaces Snare Trap); **Freischütz** never misses, always crits and ignores all armour.
  - **Hirschfänger** (a short hunting hanger, nimble melee): every hit adds **Spoor** (up to 5);
    **Killing Thrust** spends it all. **Twin Cuts**, **Wolfsbane** (coats the blade: each hit poisons, stacking),
    **Sidestep** (dodge half of what comes for 2 turns), **Light Feet**, and once a fight the **Boar Spear**
    (Saufeder): an unblockable thrust that pins the target and refills Spoor. Fleet-foot: you dodge 12% of hits.
- **Root-witch is a hexer and moon-caller.** Signature **Witch-shot** (Hexenschuss) lays a Hex; DoTs drain life back
  to you; **Nightmare** (Alpdruck) hits harder for every DoT on the target and heals you for half; **Crescent Moon**
  crits hexed targets; **Walpurgisnacht** doubles your DoTs for two turns. Binding Roots is once per fight.
- **Paladin healing nerfed** (they never lost a story battle): Mending Light and Flash of Light heal less, Divine
  Shield gives 1 Holy Power (was 3), Hospitaller's Mercy, Holy Shock, Lay on Hands (40%), Dawnlight, First Light and
  Martyr all trimmed. A Paladin without a spec now loses a fight now and then (Grave Warden 90%).
- **Mage tweaks:** Absolute Zero and Living Ember weaker, Combustion stronger.
- **Fixed:** damage-over-time from a weapon-scaled status (the old Snare Trap hound) scaled off nothing.
- **Duels:** before, warriors won 19% of hero duels and Hospitaller / Root-witch 84–86%. Now (no ring tuning)
  every spec is 22–77% and warriors 36%; the ring tuning is retuned (warriors +30% health / +20% damage, paladins heal
  30% less, mages −20% damage, then by spec) so every spec wins 51–54% in the hall. Aurel now picks a Shieldwall
  against Paladins; Lutz fights with the Hirschfänger.
- The engine learned recent-damage healing, overheal shields, dodging, weapon coatings, spec charges, armour pierce,
  DoT amplify and DoT drain (see DESIGN §4–5). Saves move to version 11 (old saves load; picks that no longer exist
  are dropped, so check your spec rows).

<img src="devnotes/30_hirschfanger.jpg" width="360"> <img src="devnotes/30_berserker.jpg" width="360">

## 0.30.1 · Windows that stay put
- **The character sheet (T) no longer jumps in height** when you hover a spell or talent. The description now sits
  in a fixed box under your character (it scrolls if a text is ever too long), and the whole sheet keeps one size
  in the world and in battle. On a taller window (a MacBook's 16:10) it uses the extra room.
- **New check, `tests/ui_jitter.gd`**: it opens every screen for three heroes (title, sheet, all journal tabs, map,
  pause, shops, Duel Hall, a story panel, a battle and ten turns of it), hovers every button and reports panels that
  change size or move, text that is cut off, and anything off-screen. It needs a window (it can't run headless).
  What it found, all fixed:
  - In battle, the hover line under the action bar grew to three lines and pushed the buttons down; it is now a
    fixed two lines.
  - An enemy nameplate grew when the intent ("Winding up…") wrapped to two lines.
  - The Journal's Equipment tab was wider than the screen at level 10 (long "vs yours" lines); they now wrap.
- **Small fixes found on the way:**
  - Hirschfänger abilities said "spends charges"; they now say "spends Spoor".
  - "Does not use your turn" no longer appears twice in a description.
  - The Journal's stats still talked about "Focus"; crit is your Flame vs their Salt, block your Tide vs their Iron.
  - "Max level (V1 cap 15)" is now "Max level (15 for now)".
  - Two women were called Gerlinde: the Hall-Mistress of Eisenfurt is now **Adelheid** (Reeve Gerlinde Brandt in
    Mühlbach keeps her name).
  - With every quest done, the objective line said nothing; it now points you to the barge, the Duel Hall ladder
    (with your rank), or says Chapter 2 is to come.
  - On the map, the barge line from Mühlbach Quay to Eisenfurt cut diagonally across Dornfeld Lane and Market
    Square; it now runs along the gap between the rows.

<img src="devnotes/30_1_sheet.jpg" width="560">

## 0.31 · Battles that move
- **Every skill has its own motion and effect.** Fighters used to lunge, glow or flinch the same way whatever they
  did; now each class, spec and talent skill plays a move that fits the weapon in hand and an effect that fits the
  spell. A sword slashes from over the shoulder, a mace bashes, a dagger stabs, a scythe sweeps; Heavy Blow and the
  like are two-handed overhead cleaves; Bladestorm spins; the Hunter draws and looses (and Volley arcs three arrows
  in from the sky); Fireball, Frostbolt and Shadow Bolt fly from the staff's head; Arcane Missiles and Penance are
  channelled; Consecration glows on the ground; Judgment drops a golden hammer; Donnerkeil is a lightning bolt;
  Frost Nova rings out from the target's feet; Binding Roots grow up its legs; Ice Block encases you; wolves bite,
  pounce and howl, and the bear rears up to maul.
- **Melee fighters close the distance** and strike, with a trail behind the blade, then step back.
- **Targets react**: a flinch, a stagger on big hits, a raised guard and sparks on a block, a hop back on a dodge,
  stars on an interrupt. Damage over time shows what it is (embers, poison bubbles, blood, a hex sigil). Heals give off
  motes. The enemy holds a gathering pose while it winds up, and the winner raises their weapon at the end.
- All of it is data (`data/anims.json`) on the existing rig, so it carries over to any new art style: see ART.md
  "Battle animation". New tools: `tests/anim_sheet.gd`, `tests/fx_sheet.gd` and `tests/battle_anim_shots.gd` make
  contact sheets of the clips, the effects and skills filmed in a battle; `tests/test_anims.gd` checks the data.

<img src="devnotes/31_warrior.jpg" width="640"> <img src="devnotes/31_frost.jpg" width="640">

## 0.32 · Woodcut figures
- **A new look for every fighter, from the owner's contact sheets.** Figures are now drawn like a hand-coloured
  woodcut: ink outlines, flat colour, hatched shadow along the far side of each form, a pale lit edge and a little
  print grain. Heads are smaller and faces are drawn in profile with inked eyes, brows and mouths, so figures stand
  taller.
- **Gear that looks its level.** Armour comes in three finishes. Plain (levels 1–3): a mail hauberk with a nasal helm
  and a plank round shield, a quilted gambeson, a wool robe with a rope belt. Trimmed (level 4+ or rare): a surcoat
  with a cross over mail and plate limbs under a sallet, a studded leather jerkin, a robe with coloured borders.
  Ornate (level 8+ or epic): gold-edged crosses, embroidered hems, capes with gilt borders, a plumed sallet, an eagle
  shield, a star-strewn robe with a mantle, a gold-stitched long coat. Swords and staves get gilt hilts and fittings
  at epic. Foes dress for their level.
- **The leather hood is now a Gugel** with a dagged shoulder cape and a long tail.
- **Drinking a potion with a shield** no longer puts the shield in front of the face: the shield swings aside.
- All the battle moves from 0.31 carry over unchanged, since they live on the joints, not the drawings.
- Backdrops, screens and icons are still in the painted style; they are next.

<img src="devnotes/32_heroes.jpg" width="640">

<img src="devnotes/32_battle.jpg" width="640">


## 0.32.1 · Painted-parts pilot
- **A test of image-generated art on the existing rig.** Four sheets of separate paladin pieces were painted with
  Gemini on a flat green background: torso, skirt, head, helm, thigh, shin, boot, upper arm, forearm, gauntlet,
  pauldron, mace, shield and cape. `tools/cut_parts.py` cuts each piece out, keys out the green, and saves it with its
  joint points. The game hangs the pieces on the same rig, so every battle move from 0.31 plays unchanged.
- **Try it:** `PAINTED=paladin godot --path .` dresses your hero in the painted paladin, whatever they wear. Without
  `PAINTED`, nothing changes.
- The painted set has one look: it does not recolour or change with gear tiers yet.

<img src="devnotes/32_1_painted.jpg" width="640">

## 0.32.2 · Templates for painted parts
- **Template sheets for Gemini.** Each one shows every piece of an outfit as a grey outline at its real size.
  Gemini paints over the outline, so all pieces share one scale, and `tools/cut_parts.py --templates` fits them to
  the rig without hand measuring. There are 12 sheets for phase 1: five outfits, heads, beards, hair and helmets.
  The prompts are in `art/painted/PROMPTS.md`.
- **A painted part library.** `PAINTED=lib` swaps any drawn part that has a painted twin. It stays empty until the
  sheets come back.

## 0.33 · Painted heroes
- **Every hero and humanoid foe is now painted.** Gemini painted 12 sheets: five outfits, two heads, eight
  hairstyles, four beards and four helmets. They hang on the same skeleton as before, so all the battle moves play
  as they did. Plain and ornate gear borrow the trimmed paintings for now; weapons, shields and beasts are still
  drawn.
- **Your colours still apply.** The painted cloth, trim, hair and skin take each character's colours, so dyes,
  class trims, hair colours and skin tones from character creation all show.
- **Switch it off** under Settings → Sound → "Painted figures" to get the drawn figures back.
- Tools: `tools/cut_parts.py --library` with `art/painted/library.json`, and `CLOSE_SET=library` for the side-by-side
  check.

<img src="art/painted_library.jpg" width="640">

<img src="devnotes/33_battle.jpg" width="640"> <img src="devnotes/33_quay.jpg" width="640">

## 0.33.1 · Woodcut look
- **The painted parts look more like old prints.** The cutter now mutes and darkens the painted colours, flattens
  faces to two tones with hatched shadows, deepens the ink lines and adds a little print grit. Your chosen cloth and
  trim colours stay bright. Turn it off with `"_style": {"woodcut": false}` in `art/painted/library.json` and re-run
  `python3 tools/cut_parts.py --library`.

## 0.34 · Ranged slot, stat thresholds and the Deep Kupferberg
- **A ranged slot.** Every hero now carries a sling, bow, crossbow, throwing axes or a wand, and gets **Shot** (key 2)
  next to Strike: three a fight, the first an opening volley. Shots ignore thorns and hit flying foes in full. 13 new
  weapons in shops and drops; the Root-witch may take a bow, and her witch-bow hexes with every shot. The Hunter carries
  one more shot.
- **Stat thresholds.** At 15, 30 and 45 points each stat unlocks something new (Sunder, Salt-crust, Searing, First
  Wave...). Pips after each stat on the character sheet; hover for the list. Table in DESIGN §2.
- **Packs and the first dungeon.** Battles can now hold up to three foes: click a foe or its nameplate (or Tab) to aim.
  Old Hartmut at the Deep Vein lowers you into the **Deep Kupferberg**: four rooms back to back with a breather between,
  Pit Bats that fly, and the Copper King, who grows frantic from round 15. First clear: coins and a Copper-weighted Sling.
  ![The Bat Roost](devnotes/34_dungeon.jpg)

## 0.34.1 · Heads on shoulders
- **No more floating heads.** The painted heads were drawn with longer necks than the rig expects, so a strip of bare
  neck showed between collar and chin. They now sit 10 units lower (with their hair, beards and helmets). The drawn
  figures (Settings → Visuals → *Painted figures* off) are unchanged.

## 0.35 · Item level, gear comparison, Settings
- **Item level.** Every piece of gear has an *iLvl*, one number for how strong it is: 5 per required level, plus
  rarity (uncommon +2, rare +4, epic +8) and +2 for each rolled bonus stat. It shows next to what you wear and in every
  item's details line.
- **Clearer comparison, WoW-style.** In the bag, the loot window, the shops and the Duel Hall quartermaster, each
  piece says what it would replace (with its iLvl), gives a verdict (▲ Upgrade +N iLvl, ▼ −N, or same level), and
  lists every stat change in green (gain) or red (loss). A two-handed weapon counts the shield or tome it would take
  off too. A ▲ / ▼ beside the name shows at a glance.
- **Bag sorted** like the Equipped column (by slot), best item level first.
- **Thresholds on the Character tab.** Each stat now shows its pips (◆◆◇), what it has reached and the next one (for
  example *Next at 30, Salt-crust: …*). Hover for all three.
- **Settings tab** (was Sound): *Sound* (volumes, German voice) and *Visuals*: painted or drawn figures, fullscreen,
  screen shake on or off, and the battle speed fights start at (the Speed button in a fight remembers your choice).
  The title screen's Sound button is now Settings too.

  ![Comparison in the bag](devnotes/35_compare.jpg)

## 0.36 · Slower, deeper progression; head, shoulders, back
- **One talent point at class choice.** Levels before the Abbey no longer bank points: you get 1 point on choosing a
  class (level 4), then 1 per level, so 7 by level 10 against some 30 on offer. Every point is a decision.
- **One core ability per class.** Warrior starts with Heavy Blow, Paladin with Righteous Strike, Mage with Frostbolt.
  Charge, Mending Light and Fireball (and everything else) now come from tier I talents, each with a second rank.
- **Paladin: no more Urteil / Gerechter Schlag spam.** Righteous Strike builds Holy Power; at 3 it *becomes*
  **Verdict** (Richtspruch) on the same button, glowing: one big holy blow, and a Judged target's mark counts double.
  Judgment costs more and waits 3 turns; Paladin mana regen is lower. Donar's Hammer turns Righteous Strike into its
  own, harder Thunder Verdict instead.
- **Tiers follow the column.** A tier II talent needs a tier I talent in the same column (and so on), for every class.
  Tiers open at 2 / 4 points spent; the tree labels say what is missing.
- **Keystones (tier IV, level 10, pick one).** Warrior: Unbroken, Red Harvest, Simmering Rage. Paladin: Final
  Verdict, Iron Law, Dawn Ward. Mage: Deep Winter (every 3rd Frostbolt freezes), Firestorm, Ley Well. Rows at 15 and 20
  will come with later chapters.
- **New gear slots: Head, Shoulders, Chest, Back.** "Armor" is now Chest; cloaks have their own Back slot. Shoulders
  first drop around level 7 (Copper King, Dire Bear, Cinder Magus), helms at 8 (the Draugr, one per class); none
  are sold in shops. The doll and battle figures wear them.
- **Cloaks no longer float.** Drawn cloaks hang from a collar at the shoulders and drape close to the back; painted
  cloaks are cut tighter and take the item's colour.
- **Slower pace.** Levels need 40% more XP; story foes, items and the Kupferberg (now level 6) moved down a level
  from level 4 on, to match; drops are thinner (20% per fight, 60% from bosses).
- **Equipment tab** fits all eight slots; **old saves** keep their gear (armor → Chest, cloak → Back) and get their
  talent points back to spend under the new rules.
- Balance: the sim's autopilot now values a first heal; Mage HP up slightly; the Draugr a little softer.

  ![Talents with column gating](devnotes/36_talents.jpg)

## 0.37 · A bag with a bottom, things to buy, foes that notice you
- **The bag holds 16 slots.** Gear takes a slot each; potions stack 20 to a slot, junk 10. The Journal shows
  *Bag 13 / 16*, and every bag item has a **Drop** button.
- **Bigger bags at Udo's:** Leather Satchel (20 slots, 60 credits), Traveller's Pack (24, from level 5, 200), Merchant's
  Pack (28, from level 8, 520). You wear the bag; it doesn't take a slot itself.
- **A full bag matters.** In the loot window a piece that doesn't fit says *Bag full*, and *Make room* lists your
  cheapest things to drop. Going on the first time opens the window to warn you; after that, what doesn't fit is
  left behind. Shops and the Duel Hall quartermaster won't sell into a full bag. (Old saves keep everything, but can't
  loot until there is room again.)
- **Junk.** Most foes leave a bit of something to sell: pelts and fangs from beasts, dice and rope from bandits, a
  cracked runestone from golems. Junk sells for its full worth; any trader has *Sell all junk*.
- **Hiltrud's Hone & Reforge** (new tab at the smith):
  - **Hone** any piece, worn or carried, up to +3. Each step gives +10% damage or armour/ward, +1 of the weapon's stat
    (or +5 max HP on armour) and +2 item level. Each step costs more.
  - **Reforge** re-rolls a rare or epic's bonus stats; the honing stays.
- **Talent resets cost money** after the first free one: 6 credits a level, more each time (up to five times that).
- **Roaming foes notice you, by level** (their name is coloured like WoW's):

  | Colour | Level | Behaviour |
  |---|---|---|
  | grey | 3+ below | never bothers you |
  | green | 1–2 below | only if you walk into it |
  | yellow | same level | notices you close by, chases for a moment |
  | orange | one above | notices you from further, chases until it catches you |
  | red | two+ above | the same as orange, from further still |

  - Close to a foe, a faint ring on the ground shows how near you can go; depth counts triple, so walking along the
    back of the field is a real way past.
  - A "!" shows when it has seen you.
  - You get 2.5 seconds' grace on arriving or after a fight. Story difficulty shrinks the rings, Hardcore widens them.
  - Roamers now take 3 minutes to come back.
- **Look fixes.**
  - Figures take on the light of the scene they stand in.
  - Exit signs fade while you stand in front of them.
  - The place name at the top no longer gets cut off.
  - Foes stay clear of the HUD bar.
  - The orchard's two scarecrows are two different scarecrows now.
- **Painted scenes, next:** `docs/art/GEMINI_DORNFELD.md` has the Gemini prompts for a trial of the Eschbach Orchard
  in three styles.

  ![A yellow jackal's notice ring](devnotes/37_aggro_ring.jpg)
  ![Loot with a full bag](devnotes/37_loot_full.jpg)

## 0.38 · Quest hubs, rares, the carter and the hearth stone
- **Quest engine.**
  - Quests can have goals: kill N of a foe, collect drops (a chance per kill, optionally only on certain maps),
    search glinting spots, or visit a place.
  - Several quests run at once. The tracker shows up to three, main story first.
  - Finished goals send you back to the giver, who shows a gold **?**.
  - Some rewards let you pick one item. Hover a choice to compare it with what you wear.
- **Hubs.**
  - **Saint Wendel's Abbey:** after the cellar, Sister Walburga (wild sorrel) and Brother Anselm (stolen lamp oil)
    offer side quests next to the wolves.
  - **Mühlbach:** after the letter, Captain Hale (road bounty), Fishwife Grete (lost nets) and Miner Gruff (copper
    nuggets) offer side quests beside the main road to Kupferberg. Take them all, go out, hand them in together.
  - More foes roam the mine mouth, the gallery and the cliffs, and they come back faster.
- **Rare named foes.** Old Greyjaw (mine mouth) and Kupferknopf (mine gallery) sometimes appear instead of an
  ordinary foe. Their names are violet. Each always drops its own piece, and each counts as its kind for quests.
- **Konrad the Carter** waits at the Abbey, Mühlbach, Dornfeld and Eisenfurt. He drives you to any stop you have
  seen, for 4 + 2 × level credits.
- **Hearth stone (H, or the Esc menu).** It takes you back to the last healer you spoke to, once every 5 minutes.

  ![Three quests in the tracker, search glints in the garden](devnotes/38_tracker_search.jpg)
  ![Pick one reward](devnotes/38_reward_choice.jpg)

## 0.39 · Equipment screen and bag grid
- **Equipment screen (Journal → Equipment).**
  - Your hero stands in the middle with all 8 gear slots arranged around them: Head, Shoulders, Chest and Back on the
    left; Main Hand, Off Hand, Ranged and Trinket on the right. Each slot shows an inked item icon and a rarity border,
    or a dimmed silhouette when empty.
  - Click any gear slot to list the items in your bag that fit it, click one to equip it (the slot stays selected), or
    unequip what you wear.
- **Bag grid.**
  - Your bag is now a grid of square cells (16–28 slots, matching your bag size), showing stack counts, upgrade
    arrows, NEW marks and dimmed icons for gear you cannot equip yet.
  - Click any bag square to inspect, equip or drop it. One-for-one swaps work even with a full bag; equipping a
    two-handed weapon over main hand + off hand or unequipping explains when you need a free slot.
- **Rich comparison tooltips.** Hover any gear slot, bag square or slot-list item for its stats, requirements and a
  coloured comparison against what you wear.

## 0.40 · Dornfeld, Eichwald and Wild Coast hubs
- **Dornfeld and Eichwald rebuilt as a quest hub (levels 3–6).**
  - Two hub moments where main and side quests open together: on arrival at Acker Farm (**The Stolen Grain**,
    **Spilled Grain**, **Hides for the Fence** beside **Two-Knife Jörg**) and after the feud (**Things in the Straw**,
    **Marks in the Straw**, **Wolves of the Eichwald**, **Clear the Wood Road**).
  - **Farmhand Henning** at Acker Farm now offers work alongside Ortwin Acker and Hedwig Eschbach.
  - **The Stolen Grain** and **Two Farms, One Fence** now use multi-foe goals in Dornfeld Lane and Eschbach Orchard
    while keeping their named bosses, choices and flags intact.
- **The Wild Coast rebuilt as a quest hub (levels 6–8).**
  - Two hub moments in Mühlbach: before the camp (**The Wreckers' Camp**, **Red Glass in the Wood**, **A Pot for the
    Quay** from Kuno of the Tatzelwurm) and before the sea cave (**The Keeper in the Cave**, **Old Bruin**, **The Grey
    Hoods**, **Tokens of the Drowned**).
  - **The Wreckers' Camp** now opens with a guard-clearing goal before the quartermaster fight.
- **Pick-one rewards and balanced pacing.** New side-quest rewards offer usable gear for every class while keeping
  shoulders boss-only, and XP is tuned so main-only heroes stay on level and completionists reach level 10 only during
  or after **The Irrlicht**.
- **Two new rare foes:**
  - **Dornfell** (level 5, Eichwald): a briar-matted elder wolf that counts as a grey wolf and drops **Dornfell's Fang**.
  - **Ashen Cantor** (level 7, The Sea Cave): a Choir precentor that counts as a Choir initiate and drops **Cantor's
    Salt-Cloak** (a cloak with a potion pocket).
- **Spacious roamer layouts** across Dornfeld, Eichwald and the Wild Coast on 45–60 second respawns, keeping rares,
  exits and search glints clear of one another.
- **Save safety:** mid-quest saves keep their step positions on changed quests, and out-of-range indices or mismatched
  goal progress are repaired on load without touching completed quests.

## 0.41 · A fair early game
- **Early-game difficulty ramp.** On Normal and Hardcore, non-boss foes (plus the Kupferberg Tunnel-boss and Dornfeld
  bandit captain) at levels 1–4 now ease smoothly up to full Normal numbers at level 5. Level 5+ foes, real bosses,
  dungeons and the Duel Hall are unchanged, and Story remains gentler at every level.
- **Second wind before choosing a path.** While a Wanderer, winning a fight restores 40% of your max health so early
  chains such as **Wolves at the Wall** can be fought back to back without stopping.
- **Fair retries.** Pressing **Retry** after losing a world or story fight now starts from full health and mana. The
  Duel Hall, dungeons and Hardcore permadeath keep their existing rules.
- **Balanced first boss.** Two-Knife Jörg and early Paladin/Mage stats and starting gear (`Squire's Mace`,
  `Apprentice Staff`, `Novice's Tome`) are tuned so every class has a fair fight before Jörg and a genuine test against
  him.
- **Foes that notice you.**
  - Story battle foes now show their notice ring and **!** and step toward you to start their fight (without chasing
    across the screen or skipping any intro text).
  - Green foes now have a modest, usable notice range; grey foes still ignore you.
  - No loops or traps: after a loss, flight, return or decline, a foe stays calm until you step out of its range once,
    and no foe notices you while a panel or dialogue is open.
- **Sea Cave and Wreckers' Camp polish.** Separated the rare **Ashen Cantor** from the **Stone Golem** spot in the Sea
  Cave, kept story battle spots clear of exits, NPCs and roamers, and raised low search spots so their labels stay above
  the bottom bar.

## 0.42 · Distinct hero builds and ten new hairstyles
- **Masculine and Feminine silhouettes.** Heroes, NPCs and duellists now show clearly different body proportions across
  every armour type (homespun, cloth, leather, plate and cloaks), in both painted and drawn modes: masculine builds have
  broader shoulders and heavier arms, while feminine builds are slightly shorter with narrower shoulders, a gentle waist
  and slimmer limbs. Hands, weapons, shields and heads stay unstretched, and feet remain planted on the ground.
- **Ten new hairstyles (18 total).** Added **Shoulder bob**, **Low bun**, **Topknot**, **Half-up**, **Crown braid**,
  **Warrior braids**, **Loose waves**, **Long curls**, **Swept back** and **Tousled**, each with matching painted and
  drawn parts, available to both builds in every hair colour. Several named NPCs across Mühlbach, Dornfeld and Eisenfurt
  wear the new styles.
- **No more bald strip.** Long, ponytail and braided styles, old and new, no longer show bare scalp behind the front hair.
- **Clean fit under headgear.** Styles with crown height switch automatically to a flat front under helmets, hoods, hats
  and scarves so nothing pokes through, while long hair continues to trail naturally beneath the rim.
- **Breathing room after fights.** Raised the post-arrival/post-battle notice grace (`AGGRO_GRACE`) from 0.4s to 1.5s so
  a wounded hero returning to a screen has a moment before a nearby roaming foe notices them.

## 0.43 · Weapon skills and saved builds
- **Twelve rare and epic weapons now grant their own combat skill while worn.** Common and uncommon weapons stay plain so
  finding a rare or epic blade, staff, bow or wand changes how your hero fights:
  - **Main hand:** **Bandit Cutlass** (*Strandrecht*), **Captain's Ironshod Mace** (*Sturmglocke*), **Ironbark Blade**
    (*Eisenborke*), **Ash-Choir Wand** (*Aschenzoll*), **Staff of the Cinder Magus** (*Glutzeichen*), **Warden's
    Greatblade** (*Totenstreich*), **Lightbringer** (*Bannstrahl*), **Gravewhisper Staff** (*Grabeshauch*) and **Queen's
    Staff** (*Schachgebot*).
  - **Ranged:** **Storm Crossbow** (*Donnerbolzen*), **Bow of the Wild Hunt** (*Hetzpfeil*) and **Irrlicht Wand**
    (*Sumpflicht*).
- **Clear weapon-skill tooltips and action bar fit.** Bag, shop, loot and equipment panels show `Grants: <skill>` and its
  effect in item summaries and comparisons; the Abilities tab marks weapon skills with their source item; and the combat
  action bar scales cleanly to fit up to 19 buttons with hotkeys at 1280×720.
- **Saved builds (three slots per hero).** Save, load, rename and clear up to three loadouts (talents, specialisation
  row picks, spent attributes and worn gear) from the Journal's Talents tab or the Character Sheet.
  - Swapping between already-saved builds out of battle, dungeons and duels is free, while changing talents by hand still
    respects the normal reset cost.
  - Loading validates against your current level, specialisation and talent tree all-or-nothing, leaves newly gained
    points unspent, keeps current pieces when a saved item is missing, never loses or duplicates gear (even with a full
    bag or a two-handed swap), and clamps health and mana to the new maximum without refilling them.
- **Battle safety.** `BattleEngine` and `DuelHall.quick_duel` now reject missing fighters immediately with a single clear
  error instead of looping.

## 0.44 · Misses, stuns you can feel and quest foe markers
- **Direct attacks can miss across a level gap.**
  - At equal level, direct attacks by hero or foe have a 3% chance to miss (+3% per level the target is higher up to
    25%, −1% per level lower down to 1%), rolled once per skill use.
  - Heals, buffs, damage over time, finishers, unblockable attacks, interrupts against a wind-up and a Wanderer's own
    attacks before choosing a class never miss.
  - A miss deals no damage, applies no status or on-hit proc, refunds half the resource spent, plays a passing swing or
    shot with a light whoosh and floating **Miss**, and shows hit chance on skill tooltips and the foe's nameplate
    whenever it drops below 95%.
- **Stuns and freezes you can feel.**
  - Landing **Stunned** or **Frozen** triggers a short hit-stop, screen shake (when enabled), a burst at the head, big
    **STUNNED!** or **FROZEN!** floating text and its own layered sound.
  - While active, stunned fighters slump and sway beneath circling stars, frozen fighters turn icy with frost locked
    around their feet, the nameplate wears a turns-left badge, and enemy intent reads **Stunned: loses its turn** (or
    **Frozen: loses its turn**).
  - Losing a turn holds a clear beat on hero and foe alike (**"<Name> is stunned and loses the turn!"**) before passing,
    and clears cleanly on expiry, cleanse or death even in multi-foe fights.
- **Quest foe markers.** Roaming foes (including rares via their base foe) that count toward an unfinished kill or
  collect goal on the current map wear a small gilt-and-iron **!** crest beside their name label, distinct from
  quest-giver and red notice markers and clearing as soon as the goal is met; the same crest appears on battle
  nameplates with goal progress on hover.
- **Talent buttons and weapon-skill polish.** Every first-rank talent button now says **Learn** (keeping **Rank N** for
  later ranks), item comparisons show `+ Grants: <skill>` without repeating the full description, and **Glutzeichen**
  (*Staff of the Cinder Magus*) now burns for 1 turn on a 5-turn cooldown so Root-witch stays balanced in the Duel Hall.

## 0.45 · Bosses call for help
- **Bosses summon helpers mid-fight.** At a health threshold a boss calls a helper into the battle. The helper runs in
  from the right with its own nameplate, joins the turn order from the next round, and can be targeted (click its
  nameplate or press Tab).
  - **The Tunnel-boss** (Kupferberg) shouts for a digger at half health.
  - **The Copper King** (Deep Kupferberg) rings the ore-cart bell at half health, adding a second digger to his
    bodyguard.
  - **The Grave Warden** calls a cult acolyte out of the barrow at three-quarters health, before its own half-health
    phase.
- **Kill the boss and the helpers flee.** When a boss falls, the helpers it called run off and the fight is won.
  Helpers give no loot or XP of their own.
- **Balance.** Helpers are weaker than ordinary foes, and each boss lost some health to make room for them: the
  Tunnel-boss 155 → 145, the Copper King 560 → 490 and the Grave Warden 540 → 420. Simulated win rates hold for the
  Grave Warden (Normal, found gear: Warrior 83%, Paladin 96%, Mage 100%) and rise for the weakest specs in the Deep
  Kupferberg (Sun Priest 2 → 15 of 20 clears, Donar 3 → 9, Frost 6 → 10). The early Wanderer targets still pass.
- **Simulations aim like a player.** The simulated hero now hits a foe winding up a cast first, then the weakest foe
  (`AutoPilot.aim`), in single fights as well as dungeon rooms.

  ![The Copper King calls a digger](devnotes/45_summon.jpg)

## 0.46 · Clear targets, seated limbs and the new-rig plan
- **Picking a target is clear in fights with several foes.**
  - Hovering a foe lights it up and shows a hand cursor.
  - Your target stands in a pulsing gold ring under a ▼, and its nameplate gets a bold gold frame and a
    **◆ TARGET** tag.
  - A line under "Your turn" reads "Target: <name> · Tab or click a foe to switch".
  - Action tooltips show expected damage and hit chance against the current target ("vs Kobold Digger: ~39 dmg ·
    Hit 99%").
  - When your target falls, the next foe becomes the target with a gold "Target" flash.
  - The first time you face more than one foe, the chronicle explains how to switch (shown once).
- **Hands, feet and weapons stay attached (stopgap).**
  - Elbows, wrists, knees, ankles and weapon grips used to sit right at the edge of their parts, so bending a
    joint opened a gap; weapons often hung beside the hand rather than in it.
  - Each figure now seats those joints at least 5 units into the parent part's paint (measured on the painted and
    drawn pictures themselves), puts grips on the most solid point of the fist, and lowers the pelvis so the feet
    stay on the ground.
  - The new rig in 0.47 replaces this.
- **The new character rig is specified.**
  - `docs/art/CHARACTER_RIG.md` sets out the plan: one canon of 6.5 heads, masculine and feminine master bodies,
    five skinned layers, joint overlaps, sockets for grips, helms and cloaks, and gear painted on the body templates.
  - `tools/make_rig_templates.py` draws the template sheets for Gemini (`art/rig/templates/base_m.png`, `base_f.png`,
    `weapons.png`, with JSON bone data), and the spec includes ready-to-use prompts.
- **Fix:** a dungeon room that opened with several foes could fail to build its nameplates (a 0.45 regression).

  ![Choosing a target](devnotes/46_target.jpg)
  ![Seated limbs and grips](devnotes/46_seated.jpg)
  ![The masculine rig template](devnotes/46_rig_template.jpg)

## 0.47 (part 1) · The rig engine
Characters are moving to a skinned rig. This first part is the engine; the game still uses the 0.46 figures until the
painted bodies arrive.
- **`RigFigure`** (`scripts/ui/rig_figure.gd`) builds a figure from a cut set:
  - a `Skeleton2D` of 16 bones (pelvis, spine, neck, head; upper arm, forearm and hand, then thigh, shin and foot, on
    each side);
  - five `Polygon2D` layers (back arm, back leg, body, front leg, front arm) whose mesh points are weighted to those
    bones, so a bent elbow or knee stretches the paint instead of splitting it;
  - sockets for both fists, the helmet and the cloak.
  It plays the existing battle clips from `data/anims.json` (each old joint maps to a new bone) on a rest stance that
  matches today's figures.
- **`tools/cut_rig.py`** turns a Gemini sheet painted on `art/rig/templates/base_m.png` or `base_f.png` into a set:
  it keys out the green, cuts the five layers, meshes them (12 px grid) and weights every point by its distance to
  the layer's bones. `--placeholders` makes plain skin-coloured sets from the templates, so the engine can be built
  and tested before the art exists.
- **Tests:** every mesh point is fully weighted, and no slash, bash, cast, hit, block or shot pose stretches the mesh
  more than 2.5× (no tears). Grips follow the hands.
- **Not done yet (needs the painted bodies):** swapping `RigFigure` into battles, the world and the equipment screen,
  hair and helmets on the `helm` socket, weapons at canon size on the grips, and armour layers (0.48).

  ![The rig engine with placeholder bodies](devnotes/47_rig_engine.jpg)

## 0.48 · Your quest log, one hero screen, readable fights
The S tier and the first A items from `docs/REVIEW_0.47.md`.
- **Side quests are offered, not forced on you.**
  - A giver tells you about the job, then you choose **Accept** or **Not now**; the offer shows the reward.
  - The Journal's Quests tab has filters (All · Main story · Side quests · Offered · Done), **Your log** with
    **Track / Untrack** for every quest and **Abandon** for side quests (asks twice). Abandoning keeps your progress;
    the giver offers it again with "Take it up again".
  - The tracker shows three quests: the ones you pinned first, then your log (main story first) minus the ones you
    untracked. Main story quests can't be dropped.
  - Old saves: side quests you had begun stay in your log; the others become offers.
  - A healer heals you first, then makes their offer.
- **One hero screen.** `T` opens Character · Talents · Equipment · Abilities; `J` opens Quests · Words · Settings.
  They are two halves of one book: J and T switch between them, and the open one's key closes it. (In battle, T
  still shows the read-only summary.)
- **Readable statuses and foes.** Buffs and debuffs are chips with a mark, name, stacks and turns left; hovering one
  says what it does and who put it there. Hovering a foe or its nameplate shows level, rank, armour and ward as damage
  cut, weaknesses, its moves (wind-ups flagged) and whether it changes as it weakens.
- **A fight report** on the results screen: rounds, damage dealt and taken, your damage by ability, biggest hits,
  crits, wind-ups broken, potions, and what hurt you most. On a loss, one tip (level gap, an unbroken wind-up, unspent
  points, unused potions, or Story difficulty).
- **Faster fights.** Settings → Visuals: *Quick enemy turns* (4×) and *Quick own actions* (3×). Against foes at least
  two levels below you (no bosses, no duels), **⏩ Make short work of it (G)** lets the hero finish alone, fast, with
  XP and loot as usual.
- **The Chronicle** filters to All · Me · Foes · Effects, opens large with ⤢ or `L`, and hovering a hit shows how it
  came to its number (before armour, armour or ward taken off, Defend, shields).
- **Attribute points wait for Confirm.** + and − plan points with a live preview (new totals, thresholds reached,
  combat stats "was …"); **Recommended** plans the class's usual spread (main stat to 45, then the second stat's next
  threshold). Nothing changes until you confirm.
- **Safer saves.** A save is written to a temp file and then put in place, and the save before it is kept as `.bak`.
  If a save can't be read, the backup loads and the game says so.

  ![A side quest offered](devnotes/48_offer.jpg)
  ![The quest log](devnotes/48_quests.jpg)
  ![Planned points](devnotes/48_hero.jpg)
  ![Status chips, inspect and auto-finish](devnotes/48_battle.jpg)
  ![The big Chronicle](devnotes/48_chronicle.jpg)
  ![The fight report](devnotes/48_report.jpg)

## 0.48.1 · The rest of the S and A items, and a play clock
- **Hide untracked side quests** (a checkbox on the Quests tab): no ! or ? over givers of side quests you aren't
  tracking, on the screen or the map (M). Main story markers always show.
- **The hero screen in battle**: T now opens the same Character · Talents · Equipment · Abilities book as on the map,
  view only (nothing can be spent, equipped or saved mid-fight).
- **Status icons**: every chip has a drawn icon (bleed, poison, burn, holy fire, chill, frozen, stun, sundered, judged,
  silence, wards, Shield Wall, buffs/debuffs, procs). `tools/make_status_icons.py` draws them.
- **Fight report**: also counts interrupts that landed against ones that hit nothing, and lists the next three things
  that hurt you after the worst.
- **Make short work of it** is now one click: the fight resolves at once (under a second) and the Chronicle still has
  every line. Full XP and coins; no random gear or junk is rolled, so it can't be used to farm.
- **Hit breakdowns** name the statuses that changed a hit ("statuses: Shield Wall −40%, Judged +15%").
- **"✓ Saved"** shows in the corner after a save, at most once a minute.
- **Play clock**: the save counts the time you actually play (map and battle, with the window focused; two minutes
  without input counts as idle) in all and per level. The Character tab's Record shows "Played", "this level so far"
  and "Time per level". This is how we'll check the pacing target (about 5–6 hours for Chapter 1 doing everything).

  ![The hero screen in battle](devnotes/48_battle_hero.jpg)

## 0.49 · The level-10 loop: bounty board, delve tiers, renown ranks
- **Renown** (`Renown`): at level 10, XP counts as renown. Ten ranks (cost 1600 + 400 per rank, about 26,000 in all,
  roughly 4–5 hours of level-10 play). Each rank gives a sideways reward, not more power: a title (Wandersmann,
  Grenzgänger … Meister), +4 bag slots twice, the hearth stone cools in half the time, +10% coins, a fourth contract
  on the board, +25% bounty Marken, 10% off the quartermaster, a bigger breather between delve rooms, and a gold
  name. The hero screen shows the ranks; at the cap the XP bar becomes the renown bar.
- **The Wardens' board** (`Bounties`, `data/bounties.json`, `BountyPanel`): Warden Eckhard in Mühlbach square and
  Warden Irmgard on Eisenfurt quay. From level 10: three contracts (four at renown 5), out of 16. Contracts you
  haven't taken are replaced every 30 minutes of play. Collect at either board.
  - *Hunts* (five wolves, bandits …): while you hold one, those foes come at your level − 1 ("Emboldened").
  - *Rare hunts*: the rare always shows while you hold it.
  - *Elites* (Grimmzahn, Rotbart, Schlackenfaust, Sandläufer): a named foe at level 10 with much more health and
    damage waits on its screen while you hold the contract.
  - *Challenges*: win three fights against level 7+ foes without a potion / losing under a quarter of your health /
    in four rounds or fewer (Auto-finish wins don't count).
  - *Delve*: clear the Deep Kupferberg at tier II or higher.
  - Contract foes wear the quest crest; the tracker shows held bounties under the quests; the Journal lists them.
- **Delve tiers** (`Delve`): after a clear at level 10, the Deep Kupferberg can be entered at tiers I–V. Each tier
  adds foe levels and health and a rule on top of the ones before: II weaker healing on you, III a frenzy from round
  12, IV only half a breather, V +15% foe damage. A clear pays coins, Marken and renown by tier; the first clear of a
  tier gives a boss-grade item and opens the next. The tier is chosen at the ladder.
- **Balance** (`tests/sim_dungeon.gd` with `TIER=n LEVEL=10`, story gear, 10 runs each): tier I is cleared by every
  spec; II by most (Berserker 2/10, Donar 6/10); III–IV by the tanky specs and the casters; V only by Shieldwall,
  Root-witch and Hospitaller in story gear. Better gear from tiers and the shops is meant to close that gap.
- Tests: `tests/test_v49.gd` (8 tests, 284 in all). Shots: `tests/v49_shots.gd`.

  ![The Wardens' board](devnotes/49_board.jpg)
  ![A bounty elite with emboldened wolves](devnotes/49_elite.jpg)
  ![The delve tier picker](devnotes/49_delve.jpg)
  ![Renown on the hero screen](devnotes/49_renown.jpg)

## 0.50 · Smarter foes and boss gear sets
- **Breakable shells**: at a set health mark, a boss hides behind a shell (10–16% of its health) with a countdown of
  its own turns (shown under its nameplate). Break the shell in time and the boss **staggers**: it loses its next turn
  and takes +25% damage for two turns. If the shell holds, it sheds the shell and uses a heavy move (Mother Lode,
  Headsman's Blow), announced the turn before. Used by the Copper King and Kupferknopf, and by the elites Rotbart and
  Schlackenfaust.
- **Guards**: a helper called with "guard" makes its master take 60% less damage while it stands. When one arrives,
  your target switches to it (Tab switches back). Used by the Grave Warden's acolyte, Dornfell's young wolf and
  Grimmzahn's den-wolf. Sandläufer calls two jackals.
- **New cast**: the Ash Cantor starts the Ash Requiem at 60% health: a big wind-up spell with a burn. Interrupt it.
- **Resistances and immunities**: stone golems resist physical (−10%), take +15% magic and ignore poison. Cinder magi
  resist magic. Dornfell resists physical. Pit bats take more magic. Hollowmen and the Grave Warden ignore poison. All
  of it shows when you inspect a foe, together with guards and shells.
- The early bosses keep their tuning: Jörg and the Tunnel-boss keep their wind-ups and no guards; Old Greyjaw is
  unchanged.
- **Boss gear sets** (`data/sets.json`, `GearSets`): one four-piece epic set per class, level 10, in head, shoulders,
  chest and cloak.
  - Warrior, **Ore-Watch**: 2 pieces give +30 health and +3 Iron; 4 pieces give +25% crit damage and a 10% shield
    once a fight below 35% health.
  - Paladin, **Bell-Watch**: 2 pieces give +25 health and +3 Salt; 4 pieces give +12% healing and 4% lifesteal.
  - Mage, **Ash-Mantle**: 2 pieces give +20 health and +5 Flame; 4 pieces give +25% crit damage and +2 mana a turn.
  - Pieces come from delve tier clears (65% at tier I, rising to 100% at tier IV and V) and from collecting an elite
    bounty (50%). Missing pieces always come first. They never roll random bonus stats. Tooltips show the set and
    which bonuses are on.
- **Legendary rarity** (orange): reserved for hand-made heirlooms (`data/heirlooms.json`, see `docs/HEIRLOOMS.md`).
  Each drops once per hero from a chosen foe and shows a lore line in its tooltip. The file is empty until the first
  ones are written.
- Balance (`tests/sim_dungeon.gd`, 20 runs, story gear): the plain delve matches 0.49 within noise, apart from Sun
  Priest (15 → 10 clears of 20). Delve tier II is close to before (Berserker 1/10, Hunter 6/10). In solo fights, the
  Grave Warden, Ash Cantor and Dornfell still win 100% for the specs tested.
- Tests: `tests/test_v50.gd` (8 tests, 292 in all). Shots: `tests/v50_shots.gd`.

  ![The Copper King's shell](devnotes/50_shell.jpg)
  ![The Grave Warden's guard, auto-targeted](devnotes/50_guard.jpg)
  ![The Ore-Watch set on the Equipment tab](devnotes/50_set.jpg)

## 0.51 · The gold mine, the Golden God, and a troll named Rod

- **Kupferberg is now Goldberg.** Every copper mention in the mine line is now gold: area and map names, the track sign, the
  dungeon ("The Deep Goldberg", "The Golden Throne"), items (Gold-weighted Sling, Gilt-riveted Spaulders, Gilt-stud Jerkin,
  Goldknopf's Cap), the Ore-Watch set text, bounties, and the German lines (Gold, Goldhügel). Internal ids (`copper_king`,
  `kupferberg`, `kupfer_*`, `q_copper`) are unchanged, so saves carry over.
- **The Golden God** replaces the Copper King, and the quest line reveals it step by step:
  Gruff notices the diggers carry their gold *down*, "like they're paying someone", and finds a nugget licked smooth.
  Maren's runaway miner heard hymns "to something that shines". The Tunnel-boss's hoard holds a little gold idol with its arms
  flung wide and two words scratched in its base. Old Hartmut says the diggers go down with gold and come back without it.
  In the delve, the first gallery has singing, the cart line has the idol painted on every prop, and the final room names it:
  "I AM A GOLDEN GOD!" Its shell and summon lines ("Behold me!", "Worship me!") are new too.
- **A Troll Named Rod** replaces Old Bruin in Hagen's quest (`q_bear`, now "A Troll Named Rod"). The new enemy `rod_troll`
  is a humanoid with green skin, a mossy beard and a pine-trunk club, at 1.3× size (a new `size` key in the look, read by
  ArtFigure). It ate Old Bruin and took the den. It keeps the bear's stats and gains one telegraphed move, Pine-trunk Swing
  (wind-up, may stun). A 30-run sim per spec at level 7 matches Old Bruin (all wins, 46–52% hp left either way).
  Bear Totem is now Rod's Tooth.
- German: new words Troll, Goldener Gott, Kiefernstammhieb and namens; Rod is a name. The voice pack was re-recorded.
- Tests 292/0, smoke OK. Shots: tests/v51_shots.gd.

  ![Rod in the den; the Golden God on its throne](devnotes/51_rod_god.jpg)

## 0.52 · Inside Jokes I: mentors, chess masters, scholars

- **Foe labels** on the map show only name and level (0.51.1), and quest-fight spots no longer add "Boss".
- **Three class mentors**, all visible after the class choice, each with chatter about questing in faraway Azeroth with a
  night-elf warrior and a druid. Benedikt points you to yours when you choose:
  - **The Blk Pally** (der Schwarze Paladin), Abbey yard: dark skin, long ponytail, black and gold. "The vowels slowed me down."
  - **Ediccar**, Mühlbach quay: "Two c's."
  - **Deadlyplaguez** (Tödliche Seuchen), Mühlbach gate, whose long-lost brother is **Blackplaguez** (die Schwarze Pest).
- **Mentor quests** (side, level 6, after the second piece, only for your class: new quest key `if_class`, see
  `CharacterData.quest_for_me`): spar the Blk Pally in the Abbey garden, spar Ediccar in the Abbey cellar, or find
  Blackplaguez in the Deep Vein (he leaves a message for his brother and vanishes, a hook for later). Each gives a
  **legendary heirloom**: The Black Sun (paladin shield), Ediccar's Far Journal (mage tome), The Twin Plague (warrior axe).
  Sims at level 6, 40 runs per spec: all wins, 47–59% health left (Rod is 46–52%).
- **Duel Hall chess names:** Mieses, Sonja Graf, Kurt Richter, Vera Menchik; Nimzowitsch, Pähtz, Tarrasch, Steinitz; Hou,
  Petrosjan, Nona, Anderssen; Rubinstein, Polgár, Tal, Maia; Keymer, Lasker, Nakamura, Die Rote Dame; Großmeister Carlsen.
  Crier Gustafsson announces outside. Ids unchanged.
- **Scholars as townsfolk:** Surveyor Gauss (Mühlbach gate), Brother Riemann (Abbey garden), August Möbius (Mühlbach quay),
  Gottfried Leibniz (Duel Hall, keeping the odds).
- **Famous folk we never meet (yet):** Herr Kant's clockwork walks in Eisenfurt, Chancellor Merkel ("Wir schaffen das") on the
  Reeve's letters and the bounty board, Marx's pamphlets in the miners' huts, Nietzsche writing "God is dead" about the
  diggers' god, Hegel calling the Acker–Eschbach fence a synthesis.
- **Jake and Amir snippets:** Apprentice Amandus in the Tatzelwurm with his scrolls ("Use your own name!", "It's a hub!",
  "Thoughts on the list?"), and lines for Kuno, Grete, the carter, Hagen and Gruff. **Rotem**, an elite bounty war-hound in the
  Wreckers' Hold: "She is an angry dog. But she is calm."
- Plate can't take a colour yet (only cloth does), so the Blk Pally wears black-and-gold robes until the art overhaul.
- Tests 292/0 (story tests now count only the quests open to the hero's class), smoke OK. Shots: tests/v52_shots.gd.

  ![The Blk Pally, Deadlyplaguez and Gauss, Ediccar and Möbius, and Blackplaguez](devnotes/52_mentors.jpg)

## 0.53 · Housekeeping, and Alicia

**For your brother's girlfriend**
- **Teacher Alicia** in the Abbey garden teaches the novices and the village children. Her chatter: Sesame and Toby, a fae
  court with very good cheekbones and very bad decisions (book four), a man who writes faster than she can read, refereeing
  Fußball in favour of whoever is losing, Sunday volleyball under Möwenspitz, and nouns with a capital letter.
- **Sesame and Toby** (`sq_cats`, side, level 2, after the letter): her cats escape the basket. Sesame is on a fish crate on
  the quay; Toby is asleep by Kuno's fire. Reward: Sesame's Bell or The Doorstopper (trinkets anyone can wear). Kuno has a
  new line about Toby.
- **Ediccar** is now fair-skinned and blond, in white and gold robes: half mage, half priest. He casts **Dawn Prayer**, a
  heal that winds up and can be interrupted. Spar sims at level 6, 100 runs: all wins, 60–66% health left.
- Azeroth is named outright; the night-elf warrior and druid stay unnamed. Your brother names his own hero, and Alicia
  greets him by that name. Every name's source is now listed in docs/NAMES.md.

**Housekeeping (the one-off routines)**
- **Dead code removed:**
  - 8 unused functions;
  - the 0.9 style-test generator and board;
  - the painted-paladin pilot set (1.7 MB the game shipped but never showed);
  - 19 old per-version screenshot scripts (v25–v50) and the two drawn-versus-painted comparison renders.
  - Also retired: `tools/build_world.py` and `tools/build_duel_hall.py`, which had stopped matching the data in 0.42.
    Running either would have erased ten versions of maps and duellists. `data/maps.json` and `data/duel_hall.json`
    are now edited by hand, and `make_scenes.py` reads the doors from `data/maps.json`.
- **Experiment inlined:** the "Painted figures" switch is gone from Settings. Figures are always painted. The drawn parts
  remain only as the fallback for pieces with no painted version, such as weapons.
- **Flaky tests:** each test now starts from its own fixed random seed. The battle, loot, shop and foe generators take
  their seed from the global one, so a test run never passes or fails on luck. The suite passed under 7 different seed
  shifts (`TEST_SEED`). The game itself stays random.
- **Fuzz test** (`tests/fuzz_play.gd`): a monkey player presses random buttons, keys and spots for 3,000 steps per seed.
  It found one real bug: a battle left mid-animation, by fleeing or by the game moving on, kept waiting on a screen that
  was gone and threw an error. Fixed in `Battle._wait` and `_release`.
- **Docs:** DESIGN, BALANCE, README, ART and AGENTS now use the current names (Goldberg, the Golden God, Rod, the chess
  duellists). A weekly scheduled docs check (Saturdays) keeps them current.
- Tests 296/0 (new `tests/test_v53.gd`), smoke OK, fuzz clean on 5 seeds.

  ![Teacher Alicia in the Abbey garden; the new Ediccar on the quay and in his spar](devnotes/53_alicia_ediccar.jpg)

## 0.54 · Skinned bodies and the Gemini prompt pack

**Figures bend without gaps**
- Heroes, foes and townsfolk now wear **skinned bodies**. The torso, skirt, arms and legs are each one continuous
  painting that bends at the elbow, wrist, knee and ankle, so no gap opens at a joint in any move.
- The heads, hair, helmets, cloaks, shoulder guards and weapons stay as painted parts. The sword still sits between
  the forearm and the fist.
- For now the bodies are composed from the phase-1 painted parts, so they look as before, only joined up.
- **Settings → Visuals → Skinned figures** switches them off to compare (on by default).

**Ready for Gemini**
- `docs/art/GEMINI_OVERHAUL.md` has every prompt for the art overhaul, in batches:
  1. 11 outfit sheets (homespun, the traveller, and three tiers each of robe, leather and plate);
  2. the scene trial;
  3. all 20 world screens and the 7 battle backdrops;
  4. weapons, shields, helmets, cloaks and shoulder guards;
  5. the 8 creatures;
  6. feminine outfits (optional).
- New templates:
  - the outfit sheets `art/rig/templates/outfit_m.png` and `outfit_f.png` (body, arm, leg);
  - 14 part sheets in `art/painted/templates/`.
- **The cutters need no hand measuring:**
  - `tools/cut_rig.py` finds the body, arm and leg on an outfit sheet, bridges copied guide lines, and measures the
    sheet's scale itself;
  - `tools/cut_scene.py` lines a painted scene's ground up with the floor the figures walk on.
  - Save a sheet under its name and it is picked up.
- Scenes, outfits, gear and creatures switch over one by one as the paintings arrive. Until then the current art
  stays, so nothing ever shows as a hole.

**Removed:** the 0.47 `RigFigure` experiment and its placeholder art; the skinning now lives inside the figure the
whole game already uses.

- Tests 301/0 (new `tests/test_v54.gd`), smoke OK, fuzz clean. `python3 tools/cut_rig.py --selftest` and
  `python3 tools/cut_scene.py --selftest` check the cutters.

  ![Drawn parts (left) and skinned bodies (right) in four poses; below, a skinned mage against Ediccar](devnotes/54_skinned.jpg)

## 0.54.1 · Painting by script

- `tools/gemini_paint.py` sends every prompt of the Gemini art overhaul to Gemini by itself, one after another, and
  saves each picture where the cutters look for it.
- It can stop and pick up where it left off, retries a failed picture, and can make several takes of a sheet to choose
  from. It can stop after a set number of pictures, as a budget.
- **Three ways to run it:**
  - the Gemini CLI with the nanobanana extension;
  - the Gemini API directly, which also sends the style pictures;
  - an Antigravity agent using its own image quota, through `--next` and `--done` (steps in AGENTS.md).
- The scene trial ends with `--pick-style A|B|C`. Your favourite becomes the style reference for every scene.
- Checked with stand-ins for the CLI and the API. The cutters picked up both outfit sheets and both scenes they made.

## 0.54.2 · The first painted outfits

![The first three Gemini outfit sheets in the game: before (old outfits) above, after below](devnotes/55_first_sheets.jpg)

- The first three outfit sheets from Gemini are in the game: homespun, the cloaked tunic and the plain robe (masculine).
  A feminine hero wears them too, narrowed to her build, until her own sheets are painted.
- `gemini_paint.py --via api` now asks for the v1beta API, lists the image models a key can use (`--models`), falls
  back to one it can, and stops at once on errors a retry cannot fix (a bad key, no image quota on a free key).
- The cutter learned four things from these sheets:
  - it tells the arm from the leg by the foot (a leg widens at the bottom), not by size;
  - a leg painted as only a shoe under a robe is grown into a whole leg of hose;
  - a hole painted through the fist is filled with the hand around it;
  - the hip sits a fixed distance below the neck, so a long robe hangs longer instead of riding up.
- Skinned bodies draw the chest over the front thigh, so the top of the trousers no longer shows at the hip.
- The outfit prompts now ask for a solid fist and, under robes, the whole leg.
- `tests/v55_shots.gd` renders each outfit in six poses, to compare before and after cutting new sheets.


## 0.55 · The Gemini overhaul in the game

![Before and after: the quay in the old drawing and the Gemini painting; a forest battle and the crypt; the painted creatures; the painted weapons](devnotes/55_painted_world.jpg)

- All 66 Gemini pictures are in: 22 outfit sheets, 27 scenes and battle backdrops, 6 gear sheets and 8 creatures, in
  style B (the woodcut line, `art/gemini/style.txt`).
- Fixed a blank-screen bug: a painted scene's texture was loaded but nothing kept hold of it, so Godot freed it and the
  world and battles showed plain paper. The scenery now caches the paintings and each backdrop holds its own.
- Doors moved onto the painted doors (the abbey cellar, the inn, the mine, the sea cave, the Duel Hall), and the
  hero arrives in front of them.
- Outfit cutting, for the full set of sheets:
  - leg and arm are told apart by the toe (`toe_out`), the arm being the highest plain piece;
  - leather outfits keep their colour: skin is keyed from the fist's own colour, and a leather glove has none;
  - grey template patches left by Gemini are taken out;
  - a sheet that cannot be cut is reported and skipped instead of stopping the run.
- Scenes: letterbox bars Gemini added (the inn, the mine gallery) are trimmed before cutting.
- Weapons, shields, capes, shoulder guards and all eight creatures use painted parts. `tools/mark_library.py`
  matches each template box to its painted piece, so no pixel needs measuring by hand. Shields and the tome take the
  off-hand colour, as drawn.
- Still drawn on purpose: the brazier, censer, root and snow-glass (their glow reads better than the small painted
  ones), and the helmets and hats of `headgear_b`, whose first take painted mannequin heads under them. Its prompt
  now says so plainly, ready for a re-roll.
- A weapon trail whose band folds over itself (the painted weapons' new tip and grip points) is no longer filled, so
  it can't raise a triangulation error.
- New check shots: `tests/v55_world_shots.gd` (every world screen), `tests/v55_gear_shots.gd` (weapons, off-hands,
  capes, creatures) and `tests/v55_all_shots.gd` (every outfit in three poses).

## 0.55.1 · The re-rolls

![The new helmets and hats, plain and ornate (left); the re-rolled feminine leather outfits in three poses (right)](devnotes/55_1_rerolls.jpg)

- The re-rolled `headgear_b` sheet has no heads under the helmets, so the plain helm, the ornate helm, crown helm,
  hood and wizard's hat, the scarf and the straw hat are painted now. The straw hat is lifted and scaled up
  (`s`, `dy` in `art/painted/library.json`) so its brim sits above the eyes.
- `cut_parts.py` treats the template's thin dark-green guide lines as background, so a head outline Gemini leaves in
  never hangs off a helmet.
- The re-rolled feminine leather outfits replace the split-leg plain one and the trimmed one with a grey patch.
- `tests/v55_gear_shots.gd` gains a page of helmets and hats.

## 0.55.2 · Figures to the scale of the paintings

![The cellar before and after; the Wreckers' Hold after; the wolf with one head](devnotes/55_2_scale.jpg)

- Each world screen has a figure scale (`fig_scale` in `data/maps.json`, read as `ScreenActor.map_scale`). Gemini
  framed some paintings much closer than the old scenes, so the hero was half the height of a barrel. The cellar and
  the Wreckers' Hold use 1.7, the inn and the mine gallery 1.5, the Duel Hall 1.45. Open landscapes stay near 1.05 to
  1.15.
- Exit signs no longer fade to a ghost when you stand under them. They rise above the hero's head instead, and two
  raised signs stack instead of overlapping.
- In a window narrower than the painting (a square window, say), the view follows the hero, so the side exits stay
  in sight.
- The wolf had two heads: Gemini painted its body with the neck and head still on. `cut_parts.py` takes a `mask`
  (a box or a polygon in sheet pixels), which keeps part of a piece at the whole piece's size and place, and the wolf's
  own head is moved down onto the neck. The other seven creatures were checked large, at rest and attacking.
- `tests/v55_gear_shots.gd` gains two pages of large creatures; tests in `tests/test_v55.gd`.

## 0.55.3 · Shoulders, cowls and the inn

![The monk's cowl and cape before and after; the hero's shoulder and cloak before and after; the inn](devnotes/55_3_fixes.jpg)

- The front arm hangs from the shoulder, not from under the chin, and the cloak hangs from the back of the neck
  instead of behind it. The painted bodies are drawn in profile, so the shoulder, pauldron and cloak joints move in
  (`ArtFigure.PAINTED_JOINT_SHIFT`).
- The grey "beard" on bald monks was their robe's shoulder mantle sitting under the chin. It now lies on the
  shoulders as a lowered cowl.
- The painted cloth cape no longer stands on the grey rocker Gemini painted under it (a `mask` in
  `art/painted/library.json`). That rocker was the hook at the monks' heels.
- The inn's tables and benches are a no-walk area (`no_walk` in `data/maps.json`): you walk in front of them, not
  through them. Toby's spot moves to the fire, where his text says he is.
- Attribute points planned with + are kept when you close the hero screen, switch tabs or save. Before, closing
  without pressing Confirm threw the plan away, which looked as if your points had been reset.

## 0.55.4 · The talent tree on the hero screen

![The hero screen's Talents tab: three theme trees of icons and the picked talent's card](devnotes/55_4_talents.jpg)

- The Talents tab (T) shows the class tree as icons instead of a long column of cards: the three themes side by side,
  each a dark panel with its name, German name and points spent; tiers I–IV in rows, shut tiers shaded; gold links with
  arrowheads from a talent to the ones it opens; rank badges; abilities marked with a gold corner.
- Click an icon to read it: its full card (what it does, why take it, every rank, its cost) sits on the right with the
  Learn / Rank button. The screen opens on a talent you can learn now. Hovering an icon names it and its rank.
- Saved builds move below the tree and the specialisation.
- `TalentTreeView` gains `select_mode` (click picks, `selected` signal), `node_size`, `top` and the panel look; the
  battle spellbook keeps its compact version.

## 0.55.5 · Arms in their sockets

![The hero before and after: the arm now hangs from the shoulder socket painted on the jerkin](devnotes/55_5_shoulder.jpg)

- The front arm hangs from the round shoulder socket painted on every outfit's torso, below and behind the collar,
  instead of from just under the chin (`ArtFigure.PAINTED_JOINT_SHIFT`). Pauldrons ride on that shoulder too.
- An outfit whose socket is painted elsewhere moves its own arm there: `joint_shift` in `art/rig/sheets.json`, written
  into the set by `tools/cut_rig.py` and applied in `ArtFigure._dress`. The ornate robe (cloth tier 2) no longer shows
  a dark armhole behind the arm.
- The painting template's grey mannequin necks are gone: from the three capes (`drop_grey` in
  `art/painted/library.json`, which keeps the cloak's silver brooch) and from the tier-1 robe collars (`erase` polygons
  in `art/rig/sheets.json`, which keep the coloured collar).

## 0.56 · Re-fitted figures, the monks' tonsure, and the profile repaint

![The hero with the head set back and the cloak hanging flat, the two Abbey monks with the tonsure, and the new profile template](devnotes/56_refit.jpg)

- Brother Anselm and Brother Benet wear a tonsure: a ring of hair round the back and sides, the crown shaved
  (`hair_tonsure`, composed from the painted short cut in `tools/make_hair.py`, with a drawn twin in
  `tools/make_art.py`). They no longer wear the mage's gold-edged cape over the habit.
- A bald head is cleanly bald: the drawn fringe that showed as a dark lump at the back of the skull is gone.
- Empty-handed figures (townsfolk, monks) let their arms hang at their sides instead of holding two fists up at the
  chest (`ArtFigure.RELAXED_ARMS`).
- Painted heads sit further back over the shoulders and a touch larger, and painted beards are smaller, shrunk about
  the jaw so they keep their place (`PAINTED_JOINT_SHIFT["head"]`, `PAINTED_HEAD_SCALE`, `PAINTED_BEARD_SCALE`).
- The patched traveller's cloak hangs from the shoulders: its hood lump and the sliver in front of the throat are cut
  away, it sits lower on the back, and its sewn-on patches take the cloak's colour, so they no longer show as brown
  rags beside the jerkin.
- **Gemini, batch 7 "profile"** (`docs/art/GEMINI_OVERHAUL.md`): the outfit sheets were painted three-quarter while the
  heads are pure profile, which is what puts heads ahead of bodies, collars at the throat and capes off the back. The
  new templates `art/rig/templates/outfit_profile_m|f.png` draw a true side-view torso with the arm socket ringed, and
  a stricter setup message asks for one shoulder, no front lacing and a collar that wraps the neck. 24 jobs: all 22
  outfits (into `art/rig/src_profile/`, which `tools/cut_rig.py` prefers, so the old sheets stay until each new one is
  in) plus `capes_p` and `pauldrons_p` (hood lying flat, a cowl that wraps the neck).
  `python3 tools/gemini_paint.py --batch profile`.

**Not done yet:** the robe's undershirt bib, its mid-calf length and the flat shoulder mantle are painted into the
current sheets; they go with the profile repaint. `capes_p` and `pauldrons_p` need an `at` pixel per piece in
`art/painted/library.json` once painted.

## 0.56.1 · No more screen jolt on a stun

- Stunning or freezing a fighter no longer shakes the screen. It used to shake the whole battle window, HUD and all,
  and pause in slow motion at the same moment, which froze the window part-way out of place and then snapped it back.
  The stun burst, the "STUNNED!" shout and the sound remain.
- Other shakes (crits, staggers, a boss's phase) move only the battlefield (backdrop, fighters, effects), like a
  camera knock. The bars, action bar and log stay still. A shake is now a short, smooth, fading wobble, capped at
  7 px; a new one replaces the one running, and it runs on real time, so a hit-stop can't freeze it.
- The battle backdrop is painted a few pixels past the screen edges (`Scenery.bleed`), so a shake never shows a bare
  strip.

## 0.57 · Menus, Settings and screen-fit audit

![0.57](devnotes/57_audit.jpg)

- **Name plates** no longer print over each other when figures stand close (three thugs on the cliff, the hero beside
  a townsperson on the quay). The nearest figure keeps its plate under its feet; the others slide a little sideways
  or one row up or down (`World.spread_plates`, `ScreenActor.plate_shift`).
- **Settings** is one page (`SettingsView`), the same in the journal and on the title screen: Sound, Visuals and a new
  **Controls** list of every key, in the world and in a fight. On the title screen it opens as its own window
  (Close or Esc) instead of unfolding inside the menu, where it ran off a 720-high screen and hid Visuals and Quit.
- **Check boxes** look the same ticked or not, light lettering on dark wood, with a light-rimmed empty box. Unticked
  boxes used to take a pale plaque with dark text and looked greyed out. The box names are short; hover one for the
  full explanation.
- **Map (M)** centres the screens you know instead of the whole grid, so early on the map no longer sits in a corner
  of an empty board.
- **Exit signs** for the side roads stay on screen in a narrow or 4:3 window; before, "MÜHLBACH ▶" was cut off at the
  edge.
- **Equipment**, with nothing picked, lists what you wear in every slot (name, rarity colour, item level, stats); click
  a row to open that slot. The bag is nine squares wide, filling its panel.
- **Battle bar fix:** at level 10 on a 1280-wide screen, the bar was 18 px too wide and pushed Spellbook, Character,
  Speed and Flee half off the right edge. The action squares now size to the window, and the Chronicle's filter
  buttons are slimmer (`Battle.bar_slot_px`).

**For a look by eye:** dialogue portraits (most speakers show a staff icon or a letter), crowding on Mühlbach Quay,
the title screen's "New Game" button next to each slot's "New character", the ultrawide crop of the world, and
tutorial toasts sitting over name plates near the bottom of the screen.

## 0.58 · Real dialogue portraits; no separate New Game button

![0.58](devnotes/58_portraits.jpg)

- **Dialogue portraits** show the speaker's own painted figure, head and shoulders, in the gilt medallion, facing
  their words, instead of a letter or the quill. Everyone has one: townsfolk as they stand in the world, monks with
  their tonsure, and speakers you never meet on a screen (Captain Venn has her own look; Jörg and Blackplaguez are
  drawn as the foes you fight). The narrator keeps the quill.
- A **battle intro** shows the foe you are about to fight, and **"Your choice"** shows your own hero.
- Townsfolk who are not story speakers (the Old Sailor, the card player) show their own figure in their one-liners.
- How it works: `Portrait` (`scripts/ui/portrait.gd`) paints the figure in a small offscreen view and cuts it into a
  circle. `Portrait.look_for` finds a speaker's figure: a `look` on the speaker in `data/story.json`, else their NPC's
  `look` in `data/maps.json`, else the foe named by the speaker's `enemy`.
- **Title screen:** the separate "New Game" button is gone; each empty slot has its own "New character". With every
  slot full, the heading says to delete one to make room.

## 0.59 · Room on the quay; toasts up top

![0.59](devnotes/59_quay_toasts.jpg)

- **Mühlbach Quay** is no longer crowded. The five people there used to stand in one line along the back of the pier,
  so anyone walking up landed in a huddle. Now the Old Sailor leans by the tavern's bollard, August Möbius stands
  in front of the steps, Harbourmaster Ubbo by the barge, Ediccar at the lamp post and Edda Moor by the boat, clear
  of the "Möwenspitz" sign. Nobody on any screen stands so far forward that their name hides under the bar.
- **Toasts** ("4 talent points to spend…", "Healed.", locked doors and so on) appear near the top of the screen under
  the place name, over the sky and rooftops. They used to sit just above the bar, over the names of anyone standing
  at the front.

## 0.60 · The world on ultrawide screens

![0.60](devnotes/60_ultrawide.jpg)

- On a screen wider than 16:9 (21:9, 32:9) the world used to zoom in until the painting filled the width. That cut
  off the top 40% of every scene (sky, roofs, exit signs) and made everyone huge. Now it keeps the same framing as a
  16:9 screen, and the sides show the scene carrying on, blurred and dimmed, with a soft shadow at the painting's
  edges. Exit signs stay on the painting.
- 16:9, 16:10 and 4:3 screens look exactly as before.
- How it works: `World.world_scale` caps the zoom so at most `MAX_TOP_CROP` (180 px, what 16:9 cuts) leaves the top;
  `Backdrop.side_room` drives `_draw_sides` and `_draw_edge_shadows`.

## 0.61 · A captain's hat, smaller heads, and everyone standing somewhere sensible

![0.61](devnotes/61_venn_places.jpg)

- **Captain Venn** dresses like a ship's captain: a black fore-and-aft bicorne with gold edging and a cockade, a navy
  coat with gold trim, a dark cloak, and her sword. The hat is new (`helm: "captain"`): a drawn part in
  `tools/make_art.py` and a painted twin from `tools/make_hat.py`. Portraits move tall hats down a little so the crown
  stays in the frame.
- **Heads are 10% smaller** on every painted figure, in the world, in battle and in portraits
  (`ArtFigure.PAINTED_HEAD_SCALE` 1.07 → 0.96). Portraits now centre the head.
- **Nobody stands on scenery.** Every screen with people on it was checked against its painting:
  - Mühlbach Quay: Harbourmaster Ubbo stood at the water's edge, Ediccar on the rope coil and Edda Moor on the bollard.
    All five now stand on the open stones between the tavern and the coil, clear of the search spots (nets, the cat).
    You can no longer walk out over the water either (the floor starts at the pier's edge), and arriving off the barge
    or out of the tavern puts you on the stones.
  - The Tatzelwurm: Kuno stood in the fireplace's hearth; he now stands in front of it. The travelling duellist steps
    clear of the bench.
  - Eschbach Orchard: Liesl and Ruprecht stood on top of the painted figure by the scarecrow; they now stand by the
    fence with Hedwig, away from the jackals.
  - Eisenfurt: Bargewoman Wilma stood on the gangway stairs; she now stands beside them.
  - Möwenspitz: the cliff top's walkable ground stops short of the sea.
  - The other screens (garden, yard, road, square, farm, mine, vein, Duel Hall) were already fine.
- A new test checks that no NPC stands on a quest search spot or where you arrive on a screen.

## 0.62 · Windows and Mac apps

- Zugzwang now comes as apps: **`Zugzwang-<version>-Windows.zip`** (one `Zugzwang.exe`) and
  **`Zugzwang-<version>-Mac.zip`** (`Zugzwang.app`, for Intel and Apple Silicon). No Godot needed. They are on the
  repo's **Releases** page on GitHub.
- A GitHub workflow (`.github/workflows/release.yml`) builds them. On every push to `main` it reads
  `config/version` from `project.godot`; if that version has no release yet, it runs all the tests, exports both apps
  and publishes a release named after the version, with that version's DEVNOTES as its notes. "Run workflow" in the
  Actions tab rebuilds the current version.
- `docs/HOW_TO_PLAY.txt` (also inside the Windows zip) explains the one-time "Windows protected your PC" and macOS
  "Open" steps (the apps aren't signed), where saves live, and how to update. Saves carry over between versions.
- The title screen shows the version in its bottom-right corner. A test keeps `config/version` equal to the newest
  DEVNOTES heading, so each version gets its own download.
- Export presets leave out tests, art sources, docs and tools; the Mac build needed the ETC2/ASTC texture setting
  for Apple Silicon. Checked here: both exports build, and the smoke test passes inside the exported game.

## 0.63 · Walking round things

![Marked props and the way round them](devnotes/63_walkable.jpg)

- Every screen now marks the props painted on its floor: the quay's rope coil, bollards, lobster pots and crates, the
  inn's table and bar, the square's well and market stalls, the camp's crates, fire and tents, the mine's cart and
  rock piles, the lane's hedge, Eisenfurt's gangway steps and bales, and so on across all 21 screens
  (`no_walk` in `data/maps.json`, as rects or polygons).
- People walk **round** them now, instead of through them or onto them. A click on a prop walks you to the nearest
  spot beside it (in front when that is as near). The path takes the shortest way round over the props' corners
  (`scripts/world/walkable.gd`), so on the quay you go between the coil and the pots, not through the coil.
- Roaming foes do the same: they wander, chase and walk home round the props. Keys slide you along a prop's edge, and
  you can still leave a screen by an edge with a rock beside it.
- Low props can be passed behind (a figure only draws upward from its feet, so it never covers them); tall ones you
  pass in front of. Standing behind tall things (a counter, a cart) needs foreground layers cut from the paintings,
  which is a separate job (B2 on the list).
- Moved to free ground: the arrival from Möwenspitz onto the quay (now in front of the crates), the tangled-net search
  spot, the Travelling Duellist and the Card Player in the inn, the arrivals into the sea cave and the smugglers' hold,
  and Bargewoman Wilma. Coming off the barge in Eisenfurt you now arrive at the foot of the gangway, not halfway up it.
- The Windows and Mac builds now take their version number from `project.godot`.
- Tests (`tests/test_v63.gd`): nobody stands in a prop, every NPC, spot, door, edge and bounty can be reached from
  every arrival on its screen, routes bend round props without long detours, a walking hero and a roaming foe never
  step into one, and a route is quick enough to replan for chasing foes.

## 0.64 · The Bestiary

![The Bestiary in the Journal](devnotes/64_bestiary.jpg)

- A new **Bestiary** tab in the Journal (J): a numbered page for each of the 23 foes, grouped by kind (Kobolds,
  Beasts, the Red Lanterns, the Dustreach, the Ash Choir, the Unquiet and the Made, Mentors and Rivals).
- Cards start as dark silhouettes. Fighting a foe opens its page; beating it fills in the field notes (level,
  health, weaknesses, moves, where it is found, what it drops); beating it 5 times masters it (a gold star) and shows
  its drop chances. Beaten pages you haven't read yet say NEW, and the tab counts them.
- Every page teaches the foe's German name: with its article and gender colour (der Graue Wolf, die
  Grubenfledermaus), its plural, its IPA, a "Hear it" button, the words it is built from (linked to the word list
  where the game already teaches them), one grammar point, a note on folklore or word history (Kobold, Draugr,
  Fledermaus, Golem, Kantor...) and an example sentence with its IPA, a play button and the English.
- Every name and example is in the recorded voice pack (`assets/voice/`).
- Saves keep which foes you've met and which pages you've read; old saves count every foe you've beaten as met.
- Page data lives in `data/bestiary.json`, written by `tools/build_bestiary.py` (IPA from espeak-ng, tidied like
  the word list's). Field notes are read from the game's own data, so they stay right when foes change.
- Tests (`tests/test_v64.gd`): every foe has a full page, numbering has no gaps, articles and adjective endings are
  right, every name and example can be heard, fights and wins fill pages, saves keep them, the tab shows them.

## 0.65 · A better bag, the stash and first-time tips

![The bag, a full-bag swap, a tip and the stash](devnotes/65_bag_tips.jpg)

- **B opens the bag** (the Equipment tab), from the map or from the hero book. A new bag button on the bar shows
  how full it is: amber with two slots left, red when full.
- **Quick actions on bag squares:** double-click or right-click to put a thing on; shift-click to drop it (rare and
  better ask "Really drop?" first); L locks the square under the mouse. Hovering still compares with what you wear.
- **Filters and sorting:** All · Gear · For me (what your class can wear) · Upgrades · Junk & other, and a sort button
  that cycles Slot, Item level, Value and Newest. Both are remembered with the hero.
- **Potions ride in your belt now:** they take no bag slot (the line under the bag counts them).
- **Locks:** a padlock on the square. Locked things can't be dropped, sold, swapped away or sold by any "sell all"
  button, and are never offered to make room. Set pieces and heirlooms lock themselves when they come in; you can
  unlock them.
- **The loot window with a full bag:** each item that doesn't fit has **Swap…**, which lists what you could leave in
  its place (unlocked things, junk and outgrown gear first) and swaps in one click. **Take upgrades** takes the coins,
  potions and anything better than what you wear. A line says what would be left behind if you went on now.
- **Outgrown gear** (a small mark on the square): worse than what you wear in every way that counts, or gear your
  class can never wear. Shops have one button for **Sell junk and outgrown (+N)**, which skips anything locked.
- **Buy back:** what you sold at a shop this visit, the last ten things, at the price you got for them, rolled bonus
  stats and all. The list is forgotten when you leave.
- **Die Truhe, the stash:** a chest in the Tatzelwurm and one on the Eisenfurt quay. 40 slots, shared by every hero
  on the computer, so one hero can put something away for another. Click a square to move it across.
- **The key ring:** quest pickups in progress (jugs of lamp oil, pelts...) listed under the bag. They never take a slot.
- **First-time tips:** 26 small parchment cards, each shown once per hero the first time it matters (your first fight,
  a glowing ability, a foe's intent, low health, loot, a shop, a full bag, the class choice, the stash, renown...).
  Each has an arrow at what it explains, a German word to hear (die Tasche, der Laden, die Truhe...), **Got it** and
  **Turn tips off**. One at a time, at least 20 seconds apart, never during a dialogue, a menu or the foe's turn (the
  class and spec tips show over their choice). Settings has a Help row (tips on/off, Show all tips again) and the
  Journal has a **Tips** page for the ones you've seen. Heroes from older saves past level 3 start with tips off.
- The words for every tip are in `data/tips.json`; the new German words are in the voice pack.
- Saves are version 18: locks, the bag's filter and sort, and tips. Older saves load as before.
- Tests (`tests/test_v65.gd`): locks, filters, sorting, outgrown gear, sell and buy back, the stash (shared, saved, 40
  slots), the key ring, swap and take upgrades, the bag screen's quick actions, every tip complete and triggered, the
  tip queue, tips off and reset, old saves, and the tip card.

## 0.65.1 — Chapter 2's paintings cut and fitted

![König Zark, the town crier, the Moss-Wife, the four new creatures and four Chapter 2 screens](devnotes/66_chapter2_art.jpg)

Everything painted for Chapter 2 is cut and in the game's files, ready for the Chapter 2 maps (0.66).

- **Heroes look better now:** every outfit was repainted in strict profile, and those paintings replace the first
  ones. Four of them had a bare skin armhole that showed when the arm swung; it is painted over in the cloth now. The
  plate tier-2 masculine repaint couldn't be cut (its leg is painted joined to the body), so that outfit keeps its first
  painting.
- **Tier-3 gear:** ash-steel plate, ash-leather and ash-silk robes for both builds. Level 11+ gear wears them.
- **Chapter 2's people:** König Zark (curls under an open crown of black spikes, ember-cracked plate), the Face Guard
  and their captain, the bell-founder, the town crier, the charcoal burner and the Moss-Wife, each with their own
  outfit, and new heads, hair, hats and helms, weapons, off-hands, capes and pauldrons. Their looks are ready in
  `data/looks_ch2.json`.
- **Four new creatures:** the ashhound, the coal golem, the gargoyle and the Feuermann.
- **19 Chapter 2 scenes:** Eisenfurt's bridge, guild hall, cathedral square, Wall of Faces and cellars; the toll house,
  kilns, burned farm and grotto of the Ember Wood; the road, gate, Mirror Hall, pit and crater of the Ashen Barrow;
  and five battle backdrops.
- Tests (`tests/test_v66.gd`): the scenes, outfits, pieces, kits and creatures are all there and are worn.

## 0.66 — Chapter 2's maps

![Six of the new screens and the Chapter 2 map](devnotes/66b_chapter2_maps.jpg)

Chapter 2's 14 screens are built and walkable, with their people and roaming foes. Its quests and bosses come next.

- **The way in:** once Captain Venn's quest (the end of Chapter 1) is done, the bridge at the right of Eisenfurt Quay
  opens. Before then, the Watch turns you back.
- **Eisenfurt:** the Bridge Market (the Pinnwand, the Himmelsmarkt stall, steps down to the cellars), Cathedral Square
  (the door of the House of Faces), Bell-Founders' Row, the House of Faces and the Cellars under the Bridges.
- **The deep Eichwald:** the Toll Gate, the Charcoal Burners, Brandholz and the Moss Grotto. The grotto's cave is the
  old path up the mountain.
- **The Aschenberg:** the Ash Road, the Gate of Burg Aschenberg, the Hall of Mirrors, the Bell Pit and the Crater Rim.
- **People to talk to:** Selma of the Himmelsmarkt, Watch Captain Odila Stahl, Crier Hannes, Sexton Pankraz, Ignaz the
  Painter, Köhler Matthes and Köhler Ulf, the Registrar and the Court Painter, Toll-Keeper Kasimir, Old Hilde, two
  Moss-Wives, and König Zark's Face Guards. Liesl and Ruprecht move from Mühlbach to Cathedral Square after Chapter 1.
- **Six new foes**, each with a Bestiary page, its German name and a spoken example:
  - Bridge Thief (der Brückendieb);
  - Face Guard (der Gesichtswächter);
  - Choir Cantor (der Chorsänger);
  - Ash-Hound (der Aschehund);
  - Coal Golem (der Kohlengolem);
  - Bell Gargoyle (der Glockenwasserspeier).

  They are levels 10 and 11 for now. They move up when the level cap rises to 15.
- **Battles** in Chapter 2 are fought in front of its own backdrops: the bridge, the cellar, the kilns, the ash slope
  and the Hall of Mirrors. Every new screen has its own music and ambience.
- **The map (M)** has a board for each chapter. It opens on the chapter you are in; once you know both, buttons at the
  top switch between them. Eisenfurt Quay and the Duel Hall show on both boards.
- **Fixed:** the map no longer stops drawing when a path leads to a screen on the other chapter's board.
- Tests (`tests/test_v66.gd`):
  - every Chapter 2 screen is on its board and can be walked to from the quay;
  - the bridge waits for Chapter 1;
  - Liesl and Ruprecht move;
  - the new foes exist and have pages;
  - every screen has music and its battle backdrop;
  - the map boards switch and fit.

### Not done yet
- Chapter 2's quests (0.67 to 0.69) and its bosses: Hartmut Glockner, the Feuermann, the Arch-Cantor and König Zark,
  plus the Face Guard Captain.
- Level cap 15, the new talent row and abilities. Until then, Chapter 2's foes stay at levels 10 and 11.
- The foundry has no inside yet, so Bell-Founders' Row has no door.

## 0.67 — Level cap 15

![The six-row talent tree on the hero screen and in the battle spellbook](devnotes/67_level_cap_15.jpg)

The groundwork for Chapter 2: heroes can now reach level 15. Chapter 2's quests and bosses come next.

- **The cap is 15.** XP from 10 to 15 follows the same curve as before. The hero gets one more talent point per level
  (12 at 15) and three stat points per level, as always.
- **What opens at 10 stays at 10, and grows with you:**
  - delve tiers, the bounty board and boss-set drops still open at level 10;
  - a delve tier's foes gain a level for every level you have past 10, so a tier is as hard at 14 as it was at 10;
  - delve rewards drop at your level.
- **Renown now starts at 15.** Below 15, renown from bounties and delves is paid as plain XP, and the boards say so.
  Heroes from older saves who were already level 10 keep their renown ranks and rewards, carry on levelling from 10
  with no XP, and earn renown again at 15. The journal's renown box says so.
- **Talent row V (opens at 11).** Each column gets one ability and one passive (two ranks each). Like every row, it
  needs a point in its column in the row above; the keystone row is skipped, so the keystone is never required.
  - **Warrior:**
    - Bulwark: *Rallying Cry* (heal 12% and take 25% less damage for 2 turns), *Iron Hide* (+8% Armor a rank);
    - Bloodletter: *Bloodbath* (a heavy hit, +50% against bleeding or poisoned foes, then Bleed), *Bloodlust*
      (3% lifesteal a rank);
    - Warlord: *War Banner* (+35 Momentum and 15 Rage, free), *Veteran* (+2 Iron and +2 Tide a rank).
  - **Paladin:**
    - Crusader: *Holy Wrath* (holy hit, +25% against Judged, 1 Holy Power), *Zealotry* (+15% crit damage a rank);
    - Justicar: *Chains of Light* (holy hit, the foe deals 25% less for 2 turns), *Stern Judge* (Judgment +15% a rank);
    - Lightbearer: *Beacon of Dawn* (a heal and a shield for 3 turns), *Grace* (+6% healing a rank).
  - **Mage:**
    - Frost: *Cone of Cold* (frost hit and two Chill), *Permafrost* (+10% Ward a rank);
    - Fire: *Flamestrike* (a big fire hit and Burn), *Scorching Heat* (+4% magic damage a rank);
    - Arcane: *Arcane Barrage* (a free arcane hit that gives 10 Mana back), *Arcane Potency* (+3% crit a rank).
- **Row VI: capstones (level 15).** One per column, and you can only take one, like the keystones. You need 11 points in
  the tree and a point in that column's row V.
  - **Warrior:** *Living Fortress* (+10% HP, +5% block, Shield Wall cooldown −2), *Blood Feud* (+10% physical damage,
    +40% crit damage), *Field Marshal* (Momentum +40%, start with 20 Rage, +2 Rage a hit).
  - **Paladin:** *Avenging Light* (+10% holy damage, +6% crit), *High Judge* (Judgment +20%, a stronger Verdict
    mark, Hammer of Justice cooldown −1), *Eternal Dawn* (+15% healing, +3 Mana a turn, +5% HP).
  - **Mage:** *Eternal Winter* (Frostbolt +25%, Frost Barrier cooldown −1, +10% HP), *Living Flame* (+10% magic
    damage, +40% crit damage), *Archmage* (+4 Mana a turn, Arcane Missiles +30%, Evocation cooldown −2).
- **Every specialisation gets an ability at 12 and a fourth row at 14** (one of three: more damage, a shorter cooldown
  or a passive):
  - Shieldwall: *Shield Charge* (a heavy hit, then Spiked for 2 turns; needs a shield);
  - Berserker: *Blood Oath* (a huge axe blow that heals for half the damage);
  - Hunter, longbow: *Arrow Storm* (four arrows at 55%);
  - Hunter, Hirschfänger: *Wolf's Dance* (two quick cuts, then dodge half of all hits until your next turn);
  - Donar's Hammer: *Thunderclap* (holy hit, 35% chance to Thunderstrike, 1 Holy Power);
  - Hospitaller: *Sanctuary* (cleanse, heal 15%, take 30% less damage for 2 turns);
  - Sun-priest: *Solar Flare* (holy hit, Sunburn and Dazzle);
  - Root-witch: *Wild Hunt* (+30% for every damage-over-time on the foe, and a fresh Hex);
  - Hearthfire: *Falling Star* (wind-up: enormous fire damage and Burn);
  - Holle's Frost: *Holle's Blizzard* (three hits of snow and two Chill).
- **Tier-3 gear (levels 11 to 15),** 19 pieces in the Eisenfurt smith's and market's stock and in drops from level-11+
  foes: ash-steel swords and plate, a bell-founder's mace, ash-wood and crater staffs, ash-hide leather, ash-silk
  robes, an ash-steel kite shield, the Book of Bells, crossbows, a longbow, an ember wand and two trinkets. They wear
  the tier-3 outfits cut in 0.66.
- **Chapter 2's foes are now 11 to 15:** Eisenfurt 10 to 11, the deep Eichwald 11 to 13, the Aschenberg 13 to 15.
- **The talent tree** packs six rows into the hero screen and the battle spellbook.
- Balance: in a simulation every spec at levels 11 to 15 against same-level Chapter 2 foes wins about as often, in
  about as many rounds and with about as much HP left as at level 10 against level-10 foes.
- Tests (`tests/test_v67.gd`):
  - the cap, the talent points and XP turning into renown at 15;
  - old level-10 saves keep their renown;
  - row V waits for 11 and skips the keystone row;
  - one capstone, at 15;
  - every tree has its row V and capstones, every spec its level-12 ability and level-14 row;
  - every new skill has an icon and an animation;
  - War Banner fills Momentum;
  - Armor and Ward percent talents;
  - delve lift;
  - tier-3 gear in shops and drops, and Chapter 2's foe levels.

### Not done yet
- Zark's fight engine (the "counters your last move" phase), the bosses, and Chapter 2's quests (0.68 to 0.70).
- The boss set *Des Königs Krönung* and the moss charm.
- The new abilities use existing icons and effects; they may get their own later.

## 0.68 — Chapter 2's bosses

![König Zark after the Ash Bell: the move he heard is marked on the bar](devnotes/68_chapter2_bosses.jpg)

Chapter 2's five bosses and the fight mechanics they need. The quests that lead to them come in 0.69 to 0.71; until
then they can be fought from Playtest (F9 on the title screen).

- **Hartmut Glockner** (level 11, the bell foundry). Guildmaster of the bell-founders. *Molten Bronze* is a wind-up
  that splashes and keeps burning, so interrupt it. *Great Toll* weakens you. At 60% he hides under the half-cast bell:
  break the shell in three turns or it falls on you. At 30% he kicks over the crucible and casts bronze more often.
- **The Face Guard Captain** (level 12, the toll gate). His *Mirror Shield* turns a third of every spell back at its
  caster for two turns (steel goes through). *Schlagbaum* lifts the toll-gate bar for a heavy blow next turn. At half
  health he whistles up a Face Guard to guard him.
- **The Feuermann** (level 13, the burned village). A burning ghost, once the village smith. His embers set anyone who
  strikes him in melee Burning (shots and spells are safe). Fire can't burn him, holy light hurts him more and steel
  less. *Firestorm* is his wind-up. Below 40% his coals flare and heal him once.
- **The Arch-Cantor** (level 14, the Hall of Mirrors). Two choir singers come with him and sing *Gefällt mir!*, a
  wind-up that heals him: interrupt it or bring the singers down. *Hush* silences you for a turn; *Requiem* is his
  big wind-up. At half health a third singer steps out of the mirrors.
- **König Zark** (level 15, the crater rim). Two singers keep him healed. He pokes you (*Anstupsen*: the next hit
  deals 25% more), cracks your armour (*Schnell sein und Dinge zerbrechen*) and sends a *Freundschaftsanfrage* that
  costs your turn, unless you declined his friend request in Eisenfurt (the Eisenfurt quests in 0.69 set that up).
  **At half health he rings the Ash Bell: "Alle hören mit!"** From then on he hears the last move you used on him. Use
  the same move on him again and it does nothing, and he answers with *Daumen runter*, a blow you can't block. The
  move he heard is marked **Heard!** on your bar (and Auto skips it). Stun him and he hears nothing that turn.
  *Daumensiegel* is his new wind-up. When he falls he steps into his mirror: *"Ich bin dann mal im Metaversum."*
- **Des Königs Krönung (The King's Crowning)**, a legendary set from the Chapter 2 bosses: the Crown of the Book
  (Arch-Cantor), the Pauldron of the Raised Thumb (Glockner), the Cape of the Endless Knot (Feuermann), and Zark's
  Blade or Sceptre (Zark, always). Two pieces: +40 health and +4 Tide; four: +5% crit and 5% lifesteal.
- **Bestiary pages and German voice for all five:** Hartmut Glockner, der Hauptmann der Gesichtswache, der Feuermann,
  der Erzkantor and König Zark, with their word parts and a note each.
- **Fixes from your screenshots:**
  - **The quest tracker** on the bottom bar no longer runs off the bottom of the screen. It shows two lines and
    scrolls with the wheel. Click a quest name to open the Journal on that quest, framed in gold; click "+N more" to
    open the log.
  - **Painted outfits:** nine outfits had their feet pointing backwards (the paintings show the foot pointing left; the
    cutter now mirrors such a leg). The homespun clothes (the very first outfit) and the cloth_t1 robe had bare legs
    or a foot painted under the hem, which poked out beside the real legs; these are trimmed. The homespun collar now
    sits up around the neck, so the head no longer floats above it. All of this shows on the character creation
    screen.
- Balance (12 Auto fights per spec, shop gear, at the boss's level, Normal): most specs win 60–100%. The weakest
  pairings are Shieldwall against the Arch-Cantor (about 40%), Shieldwall against the Feuermann (about 50%) and the
  Hunter against Zark (about 33%; a Hunter who declines his friend request does better).

## 0.68.1 — First-time tips off

- **First-time tips are off.** New heroes start without them, and saves from before 0.68.1 have them switched off once.
  Journal → Tips (or Settings) turns them back on, and "Show all again" replays them.

## 0.69 — Earned intent: learn a foe's habits

![A grey wolf before and after you know its habits](devnotes/69_earned_intent.jpg)

Seeing every foe's next move made fights easy to read but odd in the story (how does a farmhand know what a kobold
will do?). Now you have to earn it, through the Bestiary.

- **A foe you don't know shows "Next: ?"** under its name, with how many wins you still need. Beat that kind of foe
  **3 times** and you know its habits: its next move (and its damage) shows from then on. The win that teaches it says
  so on the victory screen, and its Bestiary page says "You know its habits" (or how many wins are left).
- **Wind-ups always show.** A raised hammer is something anyone can see: "Winding up: …!" and the warning banner
  still appear for every foe, so interrupts work as before. Glockner's bell-shell countdown still shows too.
- **Bosses never show their everyday moves**, however often you beat them. Only their wind-ups give them away.
- **A Hunter reads tracks:** one win is enough to learn a foe's habits.
- **On Story difficulty every next move shows**, bosses included.
- Helpers (Zark's singers, a summoned Face Guard) follow the same rule as any other foe.
- Auto only braces for a big hit it can see.
- Balance: Chapter 1's story fights barely change (the Mage against Rod the troll drops from 97% to 92%). The Chapter 2
  bosses got harder without their moves on show, so Hartmut Glockner and the Feuermann were eased: Glockner hits a
  little softer, and the Feuermann has less health and a weaker ember aura.

## 0.70 — Eisenfurt's quests

![König Zark meets you in Cathedral Square](devnotes/70_eisenfurt.jpg)

Chapter 2 begins. Once Chapter 1 is done (The Irrlicht), the bridge from Eisenfurt Quay leads into the city, and
eleven quests wait there (levels 10 to 11).

**The main story (6 quests)**
1. **Ein Brief für die Wache:** take the Reeve's letter and the Choir's grey wax to Watch Captain Odila Stahl on the
   Bridge Market, and find out who buys the wax: the bell-founders' guild.
2. **Der verschwundene Lehrling:** the apprentice Bertl has been missing for three weeks. Follow the sooty footprints
   from Bell-Founders' Row to the cellar steps.
3. **Unter den Brücken:** fight through the Cellars under the Bridges and free Bertl from the Choir. If you brought
   Two-Knife Jörg in alive in Chapter 1, he sends word of a secret door, and you skip the thieves.
4. **Das Haus der Gesichter:** get into the House of Faces (queue for your portrait, or go round the back at night
   past a Face Guard), find the King's bell order and read your own page in the Book of Faces. It remembers your
   Chapter 1 choices.
5. **Der Glockengießer:** Guildmaster Hartmut Glockner, in his foundry (the 0.68 boss fight).
6. **Die Freundschaftsanfrage:** König Zark himself comes to Cathedral Square, pokes you, knows all about you and
   holds out his friendship ring.
   - **Decline:** his Freundschaftsanfrage can never cost you a turn in his fight.
   - **Accept:** you get the **Freundesring**, a good ring that can't be sold. But at his fight he already knows
     you: he hears your moves from turn 1, not from half health.

   After this the forest road from Bell-Founders' Row opens. (The Eichwald's quests come next.)

**Side quests (5)**
- **Zehn Millionen stark:** collect signatures for Ambrosius Blumenkohl's petition. Nobody signs. You also find his
  secret watchword on the Pinnwand. Reward: Massagestiefel.
- **Das Bild im Kopf:** Ignaz dreamed a painting, and now it's on the King's banners. Find his dated sketchbook.
  Reward: the Heron Cloak.
- **Asche im Ofen:** Liesl and Ruprecht's new bakery loses its oven ash every night. Catch the grey hood.
- **Falks Freundschaftsanfrage:** your Duel Hall rival got a friend request too. If you declined Zark, you can talk
  Falk round; otherwise it's a grudge match. Reward: Falk's Towrope.
- **Konto löschen:** only if you accepted the ring. Fill in Form Seven-B, collect three stamps around the city, and
  answer "are you sure?" several times; the Registrar takes the ring back. (You still never declined him.)

**Under the hood**
- Quests, steps and choices can now depend on story flags and items you carry. A step that doesn't apply to you is
  skipped (that's how Jörg's door and the queue-or-night choice work). Choices and rewards can give and take back
  items and clear flags.
- A quest fight can bring more than one foe.
- The Bridge Market and Bell-Founders' Row no longer have roaming thieves (the Watch patrols there now); the cellars
  keep one.
- Bestiary page and German voice for Falk.

## 0.70.1 — Fighters stand on the floor

![Before and after: the cellar and Bell Pit fights](devnotes/70_1_battle_floor.jpg)

Fights on a place's own painting (the Eisenfurt cellars, the Bell Pit, the abbey cellar, the crater rim...) put
everyone in the wrong spot. The painting was stretched to fill the whole window, so its real floor ended up hidden
under the action bar, and the fighters' feet landed on whatever was painted higher up: the cellar's boat and
crates, the great bell, the crater's edge. People were also drawn bigger than the doors and barrels next to them.

- **Feet on the floor.** A battle now frames each painting so the fighters stand near the front of that place's
  floor, at the size people have when you walk around there. It picks the first row and view where nobody stands in
  a painted prop (a pool, a boat, a cart), and checks again with one, two or three foes.
- **Ultrawide windows** keep the same group spacing as 16:9, so the foes don't drift out to the edges.
- **Fixed by hand:** the Moss Grotto (its pool's outline was too small, so foes stood in the water) and the old
  battle-only backdrops (Crypt, Kilns, Meadow, Fields).
- **Foe nameplates in pack fights** stay one line tall (just "Next: ?"), so the stacked plates no longer cover the
  heads of the foes standing under them. The leader's plate still tells you how many wins are left to learn its
  habits.

**Every world screen checked** (all 35, with every person, roaming foe and quest fight placed at once):
- Cathedral Square: the bakery's Choir Cantor no longer stands inside Ignaz and König Zark (Ignaz and Zark moved
  over a little).
- House of Faces: the Face Guard who catches you at night waits by the door, not inside the Registrar.
- The Duel Hall: Falk steps out while his grudge match waits in the ring, so there aren't two of him.
- The Charcoal Burners: the Ash-Hound's patrol no longer runs through Köhler Ulf.
- Möwenspitz: a thug's patrol no longer runs through Keeper Knut.

## 0.71 — The deep Eichwald

![Rod at König Zark's toll gate, and the Feuermann in Brandholz](devnotes/71_eichwald.jpg)

The forest road from Bell-Founders' Row now has its story: four main quests, three side quests, and the moss charm.

- **Sieben Taler pro Durchgang.** König Zark has put a toll gate across the old forest road. Toll-Keeper Kasimir
  offers four ways through: pay (40 credits), sail round with Captain Venn (if you set her free in Chapter 1), show
  Zark's Freundesring (if you accepted his friend request), or lift the barrier yourself and fight the Face Guard
  Captain.
- **Die Köhler.** Köhler Ulf's kiln has been taken over by a coal golem. Search the camp for the charred door, the
  grey sacks and the King's silver, then break the golem. The Köhler give you their best coal and the ash from the
  old smith's hearth.
- **Brandholz.** Hilde of the burned village asks you to deal with the Feuermann, the old smith burning at
  midnight. Fight him, or (with the hearth ash) lay him to rest, and he leaves you his tongs.
- **Die Moosweibchen.** Rautgund and Walburga, the Moss-Wives of the grotto, need three things from the forest to
  weave a ward against the mountain's ash. Then the ash-hounds follow you in. You leave with the **Moss-Ward**
  trinket, and the old path up the Aschenberg opens.
- **Ash-born foes.** Ash-hounds, the coal golem, the Feuermann, the bell gargoyle, the Arch-Cantor, König Zark and his
  choir are ash-born now: the Moss-Ward takes 20% off their hits (the Inspect card says so).
- **Side quests:** *Rods Brücke* (Rod the troll has moved his toll to Zark's gate: pay with a joke, or fetch Ulf's
  goat), *Aschenhunde* (thin the pack in Brandholz, then its leader, for a smoked hide), *Venns Flusskarten* (Venn
  waits on Eisenfurt Quay for her charts, if she sailed).
- **Balance:** the Feuermann and the Face Guard Captain are a little softer (warriors and mages lost them too often),
  and the Eisenfurt cellars' second foes are weaker (a younger thief, and a Choir Initiate instead of a second
  Cantor). The balance sim now counts a fight's extra foes.
- 21 new German words (Zoll, Schranke, Meiler, Amboss, Moos, Birke, Quelle...) and voice lines for the new people.

## 0.72 — Broadsheet and atlas

![The compass rose, the bag and the title screen](devnotes/72_broadsheet.jpg)

A new look, starting with three screens: old German broadsheets and engraved sea charts.

- **The compass rose.** Your four stats are now the points of a compass: Iron north, Salt east, Flame south, Tide
  west. The points grow as you spend, the rings are the milestones at 15, 30 and 45, and every milestone you reach is
  stamped with a wax seal.
- **Plan, then seal.** Points you place are only pencilled in: the rose shows them in red and the numbers beside it
  show what would change. *Besiegeln* makes them count. Undo and reset are still free.
- **What a point does.** The combat numbers now include what a Strike deals, what Flame adds to spells, and your crit
  and block chances, so each of the four stats visibly moves something.
- **Real pictures in the bag.** Weapons, shields, books, helms, armour and cloaks show the piece your hero wears, also
  in loot, shops and the Duel Hall. Epics and legendaries carry a wax seal. Trinkets and junk still show the old
  shapes: every item gets its own woodcut with the next set of paintings (docs/art/GEMINI_ICONS.md).
- **The title screen.** A map of the game's lands, the crest of the Locked Knights, one red seal to carry on playing,
  the last hero's map and gear a click away, and this Chronik.
- **An app icon.** The crest on Windows and Mac, and a white chess knight where the icon is tiny.
- Under the hood: `Brand` (scripts/ui/brand.gd) holds the palette, the woodcut panels and the buttons. A screen joins
  the new look by using `Brand.make_theme()`; the other screens follow later.

## 0.72.1 — A calmer title screen

- **A calmer title screen.** Only the map, the crest, the red seal that continues your last hero, and your other
  characters. *Die Chronik* now opens from its own button.
- The Weltkarte and Rüstkammer buttons are gone: M and B open the map and the bag in the game.

## 0.72.2 — Every item its own woodcut

![Some of the new item pictures](devnotes/72_icons.jpg)

- **Every item its own woodcut.** All 151 items have a hand-coloured picture of their own, wherever they are shown.
  Coins and the key ring have one too.
- **A painted map.** The title screen shows a proper engraved chart of the game's lands, with its towns named.
- **The Locked Knights.** The crest is two knights with crossed swords under a silver chess knight, also on the app icon.
- Fixed: fleeing at the very moment a heavy blow landed could leave the game in slow motion.

## 0.72.3 — Gutenberg's letters

- **Gutenberg's letters.** The game's name is drawn in upright Textura, like the first printed Bibles, and the other
  old-style headings match it. The curly Fraktur letters are gone.

## 0.72.4 — Heads on shoulders

![The first clothes, before and after](devnotes/724_figures.jpg)

- **Heads sit in their collars.** Every neck now goes down inside the clothes instead of hovering over them, on all 34
  painted outfits, men and women, heroes and townsfolk.
- **Arms belong to their shoulders.** The dark armholes behind the sleeves are gone, and the far arm no longer shows
  through the chest.
- **Better proportions.** Heads are a little smaller, robes end above the ground, and nobody has a third leg any more.
- **Softer shadows** under everyone's feet.
- König Zark and the Face Guards wear the grey fur collars they were painted with.

## 0.72.5 — The lamp goes out

![The mountain wakes](devnotes/725_opening.jpg)

- **An opening.** The first time you start the game, the map comes to life for half a minute: ships sail in by the
  lighthouse, the lamp goes dark, and the view travels inland to the mountain before the seal comes down on the title.
- **Any key skips it.** Settings on the title screen plays it again.
- **Fixed:** your name plate no longer jumps in a fight when you carry a lot of effects.

## 0.72.6 — Facing the right way

![Before and after](devnotes/726_figures.jpg)

- **The homespun woman faces forward.** Her tunic had been painted facing the other way, so her back was where her
  front should be. The homespun man's legs were back to front too.
- **Women are slighter.** Narrower shoulders, a waist, and slimmer arms and legs in all 14 outfits.
- **Fixed:** a hole in the collar of the ranger's oak-leaf leathers.

## 0.73 — Zugzwang

![Prior Benedikt's chessboard, and the Ash Road](devnotes/73_board.jpg)

- **The end of Chapter 2.** The Aschenberg is open, for levels 13 to 15: seven main quests up the Ash Road, through
  König Zark's fortress of mirrors, down into the Bell Pit and up to the crater rim, and then home again.
- **A game of chess.** Before you climb, Prior Benedikt has a position to show you, and it's your move. Click a piece
  and then a square, or drag it. What he teaches you is yours for good, whatever your class.
- **Friends remember.** There are up to four ways into the fortress, depending on who you helped along the way.
- **The world notices.** Once the chapter is over, people all over the country have something new to say.
- **The Bell Pit.** A new delve with four rooms and every tier of difficulty, for after the story.
- Two side quests on the mountain, four new bounty contracts, and twelve new German words to collect.
- **Fixed:** a foe's name plate no longer jumps when it carries a lot of effects.

## 0.73.1 — Rook, King, Bishop, Knight

![The compass with its four chessmen](devnotes/731_stats.jpg)

- **The four stats have plain names.** Iron, Salt, Flame and Tide are now **Strength**, **Constitution**, **Intellect**
  and **Agility**. They do exactly what they did before, and your hero keeps every point.
- **Each has its chess piece,** pressed into the wax seals and standing beside its name: the rook for Strength, the king
  for Constitution, the bishop for Intellect and the knight for Agility. The stat's card shows its German name too.
- **New names for five milestones:** Hardy, Second Wind and Unyielding (Constitution), First Move and Light-footed (Agility).
- **Found gear follows suit:** a blade "of the Tide" is now "of the Knight", and there are Rooks, Kings and Bishops as well.

## 0.73.2 — A sharper axe

- The Berserker's **Bearded Axe** gives +3 Strength instead of +3 Intellect.

## 0.73.3 — Easier to report, easier to update

- **Updates and bugs,** a new part of Settings, on the title screen and in the Journal. **Copy bug report** puts your
  version, your hero, where you are and the latest errors on the clipboard, ready to paste into a message; the game
  sends nothing by itself. **Look for update** opens the download page, and **Save folder** shows your save files.
- **Tips, if you want them.** Making a new hero now asks whether to show tips as you play. It's ticked for your first
  hero. For a hero you already have, the switch is in the Journal, under Settings.
- **A fairer fight.** Late in Chapter 2, a captain who comes with a guard no longer calls in a second one. Three against
  one was much harder than anything around it.

## 0.73.4 — Steady hands, walking feet

- **Walking on the keyboard looks like walking.** With WASD or the arrow keys your hero now moves their legs and turns
  the right way. Before, only clicking did that.
- **Names and signs stay put.** Place signs and people's name plates no longer shift when you come near. If your own
  name would cover someone else's, yours fades out until you step away.
- **One place for what an action does.** Hover an action and the strip above the bar tells you, and nothing pops up over
  the other buttons. The first line says what it will do now: cost, cooldown, expected damage or healing, chance to hit,
  and why you can't use it if you can't. The second line says how it works.
- **No more jolt when someone is stunned.** A blow that stuns, freezes, staggers or interrupts doesn't shake the screen,
  and the "loses the turn" banner no longer pushes the top of the screen down.
- **Fixed:** the costs on the action buttons were dark on dark. They're gold again.

## 0.73.5 — A level worth gaining

- **Gaining a level is a moment now.** Light gathers at your hero's feet, a compass rose opens on the ground, and a shaft
  of gold goes up with sparks winding round it, under a new sound of horns, choir and bells. The new level stands over
  it, with what it brought. After a fight, a click or a key moves on to the spoils.
- **No more scrolling on the hero's pages.** Character, Talents and Abilities each show everything on one screen. On
  Talents, one card explains whatever you point at, and your specialisation and saved builds sit beside and below the
  tree. The Spellbook in battle shows the same pages.
- **Signs are buttons.** Click anywhere on a place's sign to go there. Before, only the door under it counted, or a thin
  strip at the screen's edge. The sign and the door light up under the mouse, and signs hang in front of people.
- **E goes through doors,** as the list of keys always said. A door's sign gets a gold edge when you stand close enough.
