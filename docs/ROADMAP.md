# Roadmap and future plans

## Versions
| Version | Scope |
|---|---|
| **V1** | 1v1 PvE battles. Warrior / Paladin / Mage with core kits (levels 1–9), class talent trees, stats, equipment, loot, Chapter 1 story (3 zones, 15 quests, 2 branches, choices with flags), a side-on click-to-walk world (19 painted screens, NPCs, roaming foes, health that recovers over time), painted look, paper-doll characters, save/load. Level cap 10. |
| **V2** | Specialisations (built early, in 0.23: from level 5, after Two-Knife Jörg), level cap raised toward 30, shop and random bonus stats on rares (built early, 0.24), Chapter 2 story, real sprite art for the paper doll, action-bar loadout (pick 8 actives). |
| **V3** | Local co-op on one screen: 2 players vs 1–3 enemies, targeting UI, ally-target skills (heals, Blessings), taunt. Chapter 2. |
| **V4** | Online co-op (Godot high-level multiplayer; the host runs the seeded engine and clients send actions). Chapter 3, levels 20–30. |
| Later | Painted art and animation to replace the code-drawn shapes, recorded music and sound (generated loops are in, 0.23), more classes (e.g. Rogue, Priest, Hunter, Warlock archetypes), dual-spec, crafting. |

---

## Priorities (December 2026)
Chosen after a look over the whole game (0.22):

| Tier | Work | Why |
|---|---|---|
| **S** ✅ | **Specialisations after Two-Knife Jörg**: the nine specs below, each with a pick-1-of-3 spec talent tree | **Built in 0.23** |
| **S** ✅ | **German in combat**: skill names, enemy moves and the battle log join the reader; consistent German names on screen; an *Übung* (practice) quiz that recycles words you're learning | **Built in 0.23** |
| S (alongside) ✅ | **Music and ambience**: a generated loop per area, battle and boss, plus surf and gulls | **Built in 0.23** |
| A ✅ | **Shop and loot**: smith and market in Mühlbach (German prices and haggling), rares with bonus stats, a few effect epics | **Built in 0.24** |
| A ✅ | **Playtest fixes**: German voice, Rast (heal by vocabulary), Defend/Riposte and free defensives, abilities moved into themed talent trees, map that shows what you know, a loot window | **Built in 0.25** |
| A ✅ | **Difficulty**: Story / Normal / Hardcore, smarter enemy AI, Normal tuned toward 75–90% wins on bosses | **Built in 0.28** (Paladin's pass came in 0.30) |
| A ✅ | **Playtest mode** (F9 on the title screen): any class, level, spec, gear and talents; an arena against any enemy | **Built in 0.28** |
| A ✅ | **Duel Hall** in Eisenfurt, the first city (after Chapter 1, level 10): chess-rank ladder, rival, weekly modifiers, Marken, quartermaster, practice ring | **Built in 0.29** (class trials and cosmetics still to come; see below) |
| A ✅ | **Spec redesign and class balance**: blood Berserker, Hunter with a Longbow or Hirschfänger path, hexing Root-witch, Paladin healing cut; duels retuned | **Built in 0.30** (ideas still open: an Eclipse cycle for the Root-witch, Life Tap, more paths) |

## Art overhaul (0.54 →)
The game skins its figures' bodies (0.54) and is ready for Gemini paintings of every outfit, scene, weapon and
creature. Every prompt is in [art/GEMINI_OVERHAUL.md](art/GEMINI_OVERHAUL.md), in the order that shows most: outfits,
then the scene trial and the scenes, then gear, then creatures. Each batch replaces its art as it arrives.

## Next: 0.46 → 0.50 (done)
Clear multi-foe targeting and stopgap figure fixes (0.46), then a rebuilt character rig: skinned 2D bodies with one
standard proportion and gear painted on shared templates (0.47–0.49), then a content milestone (0.50: second dungeon
and dungeon map, boss gear sets, Duel Hall class trials). Details in `AGENTS.md` ("What's next").

## Gameplay plan: WoW meets EpicDuel
The aim is combat that feels like WoW (class fantasy, procs, telegraphed boss mechanics, loot chase) inside EpicDuel's
quick 1v1 duels (build variety, gear that changes your action bar, duelling rivals). We build depth first, then content.

### The eight pillars
1. **Procs and lit-up buttons.** Lucky triggers that change your next move (Revenge, Sudden Death, Divine Purpose,
   Brain Freeze, Hot Streak...). The button glows; you react instead of repeating a rotation.
2. **Enemy intent and counterplay.** Every enemy shows its next move; heavy hits and casts are flagged. Each class has an
   interrupt and a defensive cooldown, so a telegraph is a decision, not a surprise.
3. **A ranged slot with its own attack.** Bow, crossbow, thrown axes or wand: a second basic attack with a different stat,
   and weapons that grant skills (EpicDuel's primary / sidearm / auxiliary, classic WoW's ranged slot).
4. **Loot that changes how you play.** Item level, random bonus stats on rares, epics with effects, boss set bonuses,
   transmog, and a shop for credits.
5. **Build identity.** Talent choice rows (pick 1 of 3), stat thresholds that make hybrid builds real, and saved builds.
6. **Specialisations** from level 5 (built in 0.23; see below).
7. **Dungeons.** 3–5 fights in a row with HP and mana carried over, bosses with adds, phases and enrage timers. Needs
   1-vs-several battles, which also prepares co-op.
8. **The Duel Hall.** A ladder of NPC duelists who use the player classes with real builds, weekly modifiers, class trials
   and titles: the EpicDuel PvP fantasy, kept PvE.

Throughout: sound and game feel (hit sounds, spell cues, screen shake, hit-stop, bigger crits).

### Phases (Path A: combat depth first)
| Phase | What | Done when |
|---|---|---|
| 0 | Playtest the current version; tune numbers and maps | Fights feel fair at the recommended level |
| **1 ✓** | Procs and button glow; enemy intent display; an interrupt and a defensive cooldown per class; telegraphed boss moves; first sound effects and hit feedback | Every boss has at least one telegraphed move with a real counter. **Done**: see below |
| **2 ✓** | Ranged slot and weapon skills; talent choice rows; stat thresholds; saved builds | Two players of the same class can play noticeably differently. **0.34: ranged slot, Shot and stat thresholds; 0.43: 12 weapon-granted skills and 3 saved build slots. Done** |
| 3 | Loot: item level, bonus stats, effect epics, sets, shop | Bosses are worth re-fighting |
| 4 (started) | Duel Hall ladder; the Kupferberg mine as the first dungeon (1-vs-several battles) | Replayable after the story ends. **0.29: Duel Hall; 0.34: packs, targeting and the Deep Kupferberg (4 rooms, boss with an enrage timer); 0.45: adds a boss calls in mid-fight**. Next: more dungeons, a dungeon map |
| 5 | Specializations at level 10, level cap raised, Chapter 2 | |
| 6 | Local co-op: 2 players vs bosses with adds; tank, healer and damage roles | |

**Phase 1, as built** (details in [DESIGN.md](DESIGN.md) §4, §5, §8):
- 7 procs (2–3 per class) with gold-glowing buttons; proc text in the log and over the hero.
- Enemy intent under the nameplate ("Next: Pick Slam ~42 dmg", HEAVY flag), honoured on the enemy's turn.
- Pummel / Rebuke / Counterspell at level 2 and Shield Wall / Divine Protection / Ice Block at level 3. The action bar
  now fits 12 buttons (hotkeys 1–0, -, =).
- New telegraphs: Cave-In (Tunnel-boss), Knife Flurry (Jörg); Dark Mend became an interruptible wind-up heal. While an
  enemy winds up, a warning banner names your counters and the interrupt button glows red.
- 22 original sound effects (`tools/make_sounds.py`), screen shake and hit-stop on crits.
- Tests: proc, intent, interrupt, silence, cleanse and defensive rules; "every boss telegraphs"; "intents are honest".

**Presentation pass** (between Phase 1 and 2): `T` character & talent screen and `M` area/region map; a maximized window
with a wider view around the player; a combat layout after EpicDuel's (big fighters, corner nameplates with level
badges, round banner and whose turn, two rows of square actions, Momentum bar along the bottom). Art: the direction is
*dark painterly fantasy* built from SVG parts; three candidate treatments are in [ART.md](ART.md), waiting for a pick.

Other paths considered: *content first* (Chapter 2 and more zones now; faster to "more game" but every fight stays shallow and
later combat changes mean rebalancing more content) and *co-op first* (most WoW-like, but the biggest UI change, and more fun
once classes have procs, defensives and specs).

---

## The Duel Hall (built in 0.29; trials and cosmetics to come)

**Built in 0.29** (rules in [DESIGN.md](DESIGN.md) §16): Eisenfurt (quay and hall, by barge after *The Irrlicht*), the
six chess ranks with 21 duellists, titles, Falk the rival, the weekly modifier, Marken, the quartermaster's potions and
six side-grades, the practice ring, and ring tuning by class and spec. The inn hook became a travelling duellist rather
than a poster. **Still to do:** class trials (step 2 below), quartermaster cosmetics (step 3, needs a cosmetic layer
on the paper doll), and Falk's Chapter 2 side plot beyond his six bouts. When the level cap rises past 10, the ranks'
level offsets (Bauer −1, Turm and above +1) start to matter again.

The original design follows.

### Where and when
Chapter 1 has **no city**: Mühlbach is a harbour town, and the chapter ends at the level cap of 10. The first real city
comes at the start of **Chapter 2 (levels 10–15)**, so the Duel Hall opens when you arrive there, at about **level 10**.
Working name for the city: **Eisenfurt** (a river-ford city of guilds and bridges; name open to change). Two small hooks
in Chapter 1 point at it without opening it early:
- a duelling poster in the Tatzelwurm inn ("The Hall at Eisenfurt seeks challengers"), from about level 7;
- after Two-Knife Jörg (level 4–5), he mutters that he once "made Springer at Eisenfurt" before he turned bandit.

### What it is
A ladder of **NPC duellists who fight like players**: each one is a real hero build (class, specialisation, talents,
gear) made with the same code as the playtest heroes (`Playtest.build`) and played by the AutoPilot with a personality
(aggressive, turtle, burst, control). It is the EpicDuel PvP fantasy, kept PvE, and the place where class-vs-class
counterplay (interrupts, walls, wind-ups) matters most.

**Ranks named after chess pieces**, to match *Zugzwang* and teach the German: **Bauer** (pawn) → **Springer** (knight) →
**Läufer** (bishop) → **Turm** (rook) → **Dame** (queen) → **Großmeister** (grandmaster, the hall's champion). Each rank
has 3 duellists and a rank-holder; beat the rank-holder to move up and earn the title ("Springer of Eisenfurt" under your
name). About 20 named duellists in all, a mix of the three classes and nine specs, each with a line of German
trash talk for the reader (*Du bist am Zug!* "Your move!").

**Rules of the ring:** you start every bout at full health and mana; one potion; no XP or credits lost on a defeat;
**nobody dies**, so Hardcore permadeath does not apply in the hall (duels end at a yield). Duellists level with you
within their rank, so the ladder stays a test.

### Things to do there
1. **The ladder** (above): the main thread, about 20 bouts.
2. **The rival**: one duellist of another class who turns up at every rank, remembers your last bout, and has a small
   story of their own (a Chapter 2 side plot).
3. **Weekly modifier** (changes every Monday by the real date): e.g. *Brandwoche* (fire damage +25%), *Eisenwoche* (no
   potions), *Stille* (interrupts cost nothing), *Blutmond* (every hit heals the attacker a little). Bouts in a
   modifier week pay a bonus.
4. **Class trials**: one set-piece bout per specialisation that teaches it (a Shield-Wall Warrior must survive five
   telegraphed hammer blows; a Frost Mage must keep a fast enemy frozen). Reward: a cosmetic for that spec.
5. **Practice ring**: fight any duellist you have beaten again, any time, at any level (a public version of the
   playtest arena).

### Rewards (no premium currency, ever)
- **Marken** (duel tokens) for every bout won, more for first wins and modifier weeks. Earned only by playing.
- The **hall quartermaster** sells for Marken: cosmetics (tabards, banners, weapon glows, a duellist's cloak), titles,
  potions, and a few **side-grade** items with unusual bonus stats (not straight upgrades over dungeon and quest gear).
- Titles from ranks and trials show on the character sheet and the title screen.

### What it needs in the engine
- An NPC hero type in `data/duellists.json`: name, class, spec, level offset, talent picks, gear, personality, German
  lines. Built with `Playtest.build`, fought with `Fighter` from `CharacterData.to_fighter`.
- AutoPilot personalities (weights on damage, defence and healing; when to use the finisher).
- Hall state on the character: rank, beaten duellists, rival progress, Marken, titles; weekly modifier from the date.
- A hall screen in the city: ladder board, quartermaster, practice ring. Duel backdrop: an indoor ring.

### Build order (once Chapter 2's city exists)
1. City stub (one or two screens) + the hall screen + ladder of 6 ranks + Marken + titles.
2. Rival, weekly modifiers, class trials.
3. Quartermaster cosmetics (needs the cosmetic layer on the paper doll).

Answered: chess ranks yes; the hall opens at the end of Chapter 1 (the barge after *The Irrlicht*).

### Difficulty and revival (notes)
Difficulty was built in 0.28 (see [DESIGN.md](DESIGN.md) §8). **Revival is not built.** Hooks for later chapters: a
rare revival ability or item (one use, then gone), and a story NPC before a brutal boss who can bring a fallen
Hardcore hero back **once** (stored on the character so it can never be used twice).

---

## Specialisations: the second piece of kit (built in 0.23)

### How they work (as built)
- After the class choice in the armoury, a **second piece of kit** chooses the specialisation: three per class, each
  leaning on one of the four traits (Strength, Constitution, Intellect, Agility). It comes from the quest **The Second Piece** (Benet,
  level 5, after Two-Knife Jörg): Benet lays out your class's three pieces and you take one. Specs are data
  (`data/specs.json`, written by `tools/build_specs.py`).
- A spec gives you:
  1. the kit piece (equipped at once) and its **signature ability** at once,
  2. a **mastery**: a passive that grows by a step with each level from 5,
  3. **three pick-one-of-three rows** at levels **6, 8 and 10** (free, and changeable any time out of combat); some
     options teach a further skill (Volley, Frozen Orb, Glacial Spike...). Since 0.25 the spec's second ability is an
     option in the level-8 row and its **capstone** an option in the level-10 row, so both are choices.
- The class's core kit and class tree stay. Specs add to them. Change spec by starting a new hero for now.
- Two of them are made to suit a player who loves Retribution Paladins and Frost Mages: **Donar's Hammer** and
  **Holle's Frost** (marked ★).
- Balance (simulator, gear from drops, first option of each row): every spec wins every Chapter 1 fight; Donar's
  Hammer is the fastest, the Hospitaller the slowest but safest. The Difficulty work (A tier) will tighten this.

### Warrior (sword)
| Spec | Kit piece | Trait | Fantasy | Signature | Mastery | Later |
|---|---|---|---|---|---|---|
| **Shieldwall** | Round shield | Constitution | Tank: blocks, counters, outlasting | **Shield Bash**: hit + interrupt, guaranteed block next turn | Block chance and block strength | Shield Wall upgrade, Revenge (counter after a block), Last Stand, capstone **Unbroken** |
| **Berserker** | Bearded axe | Strength | Blood warrior (0.30): lifesteal, self-healing, a shield from overhealing | **Wergeld**: a hit that heals you for a share of the damage you took in the last two turns | Wolf's Blood: lifesteal; overhealing becomes a Blood Shield | Bloodletting (draining bleed), Thick Blood, Rampage, Red Mist, capstone **Berserkergang** |
| **Hunter (Jäger)** | Longbow **or** Hirschfänger (two paths, 0.30) | Agility | Longbow: act first, armour-piercing shots, a boarhound. Hirschfänger: nimble melee, dodging, poison, combo points | Longbow **Aimed Shot** (instant, pierces armour); Hirschfänger **Killing Thrust** (spends Spoor) | First Strike / Fleet-foot (every hit adds Spoor; dodge 12%) | Volley, Boarhound, capstone **Freischütz**; Twin Cuts, Wolfsbane, Sidestep, capstone **Boar Spear** |

### Paladin (shield + club)
| Spec | Kit piece | Trait | Fantasy | Signature | Mastery | Later |
|---|---|---|---|---|---|---|
| ★ **Donar's Hammer** | Two-handed warhammer | Strength | Holy melee, Retribution-style: build Holy Power, spend it on a thunderclap finisher | **Thunder Verdict**: big holy hit, spends 3 Holy Power | Holy damage and Judgment strength | Wings of Thunder (+damage, +healing), Storm Strike (hits twice), Final Reckoning (wind-up nuke), capstone **Donnerkeil** |
| **Hospitaller** | Saint Wendel's reliquary | Constitution | Healer and protector: mends, cleanses, shields | **Holy Shock**: damage an enemy or heal yourself, +1 Holy Power | Heals are stronger the lower your HP | Lay on Hands (1 per fight), Cleanse, Blessed Ward, capstone **Dawnlight** |
| **Sun-priest (Sunna's Voice)** | Sun censer or prayer book | Intellect | Holy caster: damage from range, burning light | **Smite**: holy bolt, +1 Holy Power | Holy fire burns longer and harder | Sunbeam (channel), Penance (three bolts), Searing Light (burn), capstone **Sunna's Wrath** |

### Mage (staff)
| Spec | Kit piece | Trait | Fantasy | Signature | Mastery | Later |
|---|---|---|---|---|---|---|
| **Root-witch (Moosweib)** | Mandrake root (Alraune) | Constitution | Hexer and moon-caller (0.30): curses, draining DoTs, moonfire | **Witch-shot**: a magic hit that lays a Hex | Wild Growth: stronger DoTs that drain life back | Nettle Sting, Binding Roots (once a fight), Crescent Moon, Nightmare, Bark Skin, capstone **Walpurgisnacht** |
| **Hearthfire** | Ember brazier | Intellect | Burst fire and burning | **Pyroblast**: wind-up nuke | Burn damage and crit damage | Ignite (crits spread burns), Living Ember, Combustion, capstone **Phoenix Flame** |
| ★ **Holle's Frost** | Frau Holle's snow-glass | Agility | Frost Mage: Chill, Freeze, Shatter, safety | **Frost Nova**: Freeze the enemy | Shatter: bonus damage to Chilled and Frozen targets | Ice Lance, Frozen Orb, Glacial Spike, Icy Veins (faster casts), capstone **Absolute Zero** |

### As built: abilities and rows
What the game has, generated from `data/specs.json` with every number, is in [CLASSES_REFERENCE.md](CLASSES_REFERENCE.md);
how each performs is in [BALANCE.md](BALANCE.md).

### Engine work for specs (done)
- `spec_id` and `spec_picks` on `CharacterData` (save version 8); `data/specs.json` merged into the game's tables
  (skills, statuses and items of the specs), mastery `per_level` scaling.
- New modifiers: block strength, low-HP damage and healing, opening-hit damage, initiative, damage-over-time strength
  and length, crit damage, Shatter, lifesteal. New effect fields: `when` (by your HP), self-damage, unblockable,
  always-crit, crit against a status, bonus against statuses; statuses that reflect damage or add crit.
- Two-handed weapons (the axe, bow and warhammer take the off-hand too).
- Still open: `heal_reduction`, `buff_strip`, `ally_or_enemy` targeting (co-op), dual-wield, and an action-bar
  loadout limit (8) once kits grow past what fits on screen (the worst case now is 19 buttons, which still fit at
  1280×720).

## Co-op notes (V3+)
- The engine already stores teams as arrays and orders turns per round; it needs target selection in the UI and AI target
  choice (lowest HP, or a taunting player first).
- Boss scaling for 2 players: about 1.8× HP, +1 add or an extra phase.
- Shared loot: each player rolls separately (no competition for drops).
- Online: one peer runs `BattleEngine` (seeded) and the others send `{actor, skill, target}` and replay the event stream.
