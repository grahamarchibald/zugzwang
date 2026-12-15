# Roadmap and future plans

## Versions
| Version | Scope |
|---|---|
| **V1** | 1v1 PvE battles. Warrior / Paladin / Mage with core kits (levels 1–9), class talent trees, stats, equipment, loot, Chapter 1 story (3 zones, 15 quests, 2 branches, choices with flags), a side-on click-to-walk world (19 painted screens, NPCs, roaming foes, health that recovers over time), painted look, paper-doll characters, save/load. Level cap 10. |
| **V2** | **Specializations at level 10**, spec talent trees, level cap raised toward 30, shop (credits), random bonus stats on rares, Chapter 2 story, real sprite art for the paper doll, action-bar loadout (pick 8 actives). |
| **V3** | Local co-op on one screen: 2 players vs 1–3 enemies, targeting UI, ally-target skills (heals, Blessings), taunt. Chapter 2. |
| **V4** | Online co-op (Godot high-level multiplayer; the host runs the seeded engine and clients send actions). Chapter 3, levels 20–30. |
| Later | Painted art and animation to replace the code-drawn shapes, music and recorded sound, more classes (e.g. Rogue, Priest, Hunter, Warlock archetypes), dual-spec, crafting. |

---

## Priorities (December 2026)
Chosen after a look over the whole game (0.22):

| Tier | Work | Why |
|---|---|---|
| **S** | **Specialisations after Two-Knife Jörg**: the nine specs below, each with a pick-1-of-3 spec talent tree | The biggest gameplay step; the Ret Paladin and Frost Mage fantasies arrive here |
| **S** | **German in combat**: skill names, enemy moves and the battle log join the reader; consistent German names on screen; an *Übung* (practice) quiz that recycles words you're learning | Battles are most of the playtime and were English-only |
| S (alongside) | **Music and ambience**: a generated loop per area, battle and boss, plus surf and gulls | Cheap, and the game is silent between sound effects |
| A | **Shop and loot**: smith and market in Mühlbach (German prices and haggling), rares with bonus stats, a few effect epics | Credits pile up with nothing to buy |
| A | **Difficulty**: Story / Normal / Hard, smarter enemy AI, tune Normal to about 75–90% wins | Fights win about 100% of the time in the simulation |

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
6. **Specializations at level 10** (designed below).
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
| 2 | Ranged slot and weapon skills; talent choice rows; stat thresholds; saved builds | Two players of the same class can play noticeably differently |
| 3 | Loot: item level, bonus stats, effect epics, sets, shop | Bosses are worth re-fighting |
| 4 | Duel Hall ladder; the Kupferberg mine as the first dungeon (1-vs-several battles) | Replayable after the story ends |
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

## Specializations (V2): the second piece of kit

### How they work
- After the class choice in the armoury, a **second piece of kit** chooses the specialisation: three per class, each
  leaning on one of the four traits (Iron, Salt, Flame, Tide). Proposed moment: after Two-Knife Jörg (about level 5),
  so you have played your class for a while first. It could also open that spec's talent tree.
- A spec gives you:
  1. the kit piece and a **signature ability** at once,
  2. a **mastery**: a passive that grows with level,
  3. a **spec talent tree** (about 10 nodes, 4 tiers),
  4. further spec abilities as you level, and a **capstone** at the level cap.
- The class's core kit stays. Specs add to it and change some of it.
- Two of them are made to suit a player who loves Retribution Paladins and Frost Mages: **Donar's Hammer** and
  **Holle's Frost** (marked ★).

### Warrior (sword)
| Spec | Kit piece | Trait | Fantasy | Signature | Mastery | Later |
|---|---|---|---|---|---|---|
| **Shieldwall** | Round shield | Salt | Tank: blocks, counters, outlasting | **Shield Bash**: hit + interrupt, guaranteed block next turn | Block chance and block strength | Shield Wall upgrade, Revenge (counter after a block), Last Stand, capstone **Unbroken** |
| **Berserker** | Bearded axe | Flame | Frenzy: more damage the more hurt you are | **Bloodrage**: costs 10% HP, +Rage and +crit for 2 turns | Damage grows as your HP falls | Rampage (Rage dump), bleeds on crits, Wolf-coat (heal on kill), capstone **Berserkergang** |
| **Hunter (Jäger)** | Hunting bow or crossbow | Tide | Ranged: act first, snares and aimed shots | **Aimed Shot**: wind-up, then a big crit-heavy hit | First strike: you act first and your first shot hits harder | Snare Trap (enemy loses its next melee attack), Volley, Hound (a hunting dog bites each turn), capstone **Freischütz** (the marksman's magic bolt never misses) |

### Paladin (shield + club)
| Spec | Kit piece | Trait | Fantasy | Signature | Mastery | Later |
|---|---|---|---|---|---|---|
| ★ **Donar's Hammer** | Two-handed warhammer | Iron | Holy melee, Retribution-style: build Holy Power, spend it on a thunderclap finisher | **Thunder Verdict**: big holy hit, spends 3 Holy Power | Holy damage and Judgment strength | Wings of Thunder (+damage, +healing), Storm Strike (hits twice), Final Reckoning (wind-up nuke), capstone **Donnerkeil** |
| **Hospitaller** | Saint Wendel's reliquary | Salt | Healer and protector: mends, cleanses, shields | **Holy Shock**: damage an enemy or heal yourself, +1 Holy Power | Heals are stronger the lower your HP | Lay on Hands (1 per fight), Cleanse, Blessed Ward, capstone **Dawnlight** |
| **Sun-priest (Sunna's Voice)** | Sun censer or prayer book | Flame | Holy caster: damage from range, burning light | **Smite**: holy bolt, +1 Holy Power | Holy fire burns longer and harder | Sunbeam (channel), Penance (three bolts), Searing Light (burn), capstone **Sunna's Wrath** |

### Mage (staff)
| Spec | Kit piece | Trait | Fantasy | Signature | Mastery | Later |
|---|---|---|---|---|---|---|
| **Root-witch (Moosweib)** | Mandrake root (Alraune) | Salt | Nature and earth: roots that bind, poisons, thorns | **Binding Roots**: the enemy is Rooted (its next attack misses or it loses a turn) | Poison and nettle damage over time | Nettle Sting (stacking poison), Thornskin (reflect), Bark Skin, Mandrake Scream (stun), capstone **Wildwood** |
| **Hearthfire** | Ember brazier | Flame | Burst fire and burning | **Pyroblast**: wind-up nuke | Burn damage and crit damage | Ignite (crits spread burns), Living Ember, Combustion, capstone **Phoenix Flame** |
| ★ **Holle's Frost** | Frau Holle's snow-glass | Tide | Frost Mage: Chill, Freeze, Shatter, safety | **Frost Nova**: Freeze the enemy | Shatter: bonus damage to Chilled and Frozen targets | Ice Lance, Frozen Orb, Glacial Spike, Icy Veins (faster casts), capstone **Absolute Zero** |

### Engine work specs need
- `spec_id` on `CharacterData`; `specs.json` (signature, mastery formula, unlock levels); spec trees in `talents.json`.
- New modifier and effect types: `heal_reduction`, `buff_strip`, `interrupt_lock`, `ally_or_enemy` targeting,
  mastery scaling (`per_level`), dual-wield (an off-hand weapon adds a 50% follow-up hit to Strike).
- An action-bar loadout limit (8) once kits grow past what fits on screen.

## Co-op notes (V3+)
- The engine already stores teams as arrays and orders turns per round; it needs target selection in the UI and AI target
  choice (lowest HP, or a taunting player first).
- Boss scaling for 2 players: about 1.8× HP, +1 add or an extra phase.
- Shared loot: each player rolls separately (no competition for drops).
- Online: one peer runs `BattleEngine` (seeded) and the others send `{actor, skill, target}` and replay the event stream.
