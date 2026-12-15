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

## Specializations (V2), unlocked at level 10, cap 30

### How they work
- At **level 10** the player picks one of three specs from a trainer, and can switch for a small credit fee. Dual-spec comes later.
- A spec gives you:
  1. a **signature ability** immediately at level 10,
  2. a **mastery**: a passive that grows with level,
  3. a **spec talent tree** (about 10 nodes, 4 tiers, about 30 ranks),
  4. further spec abilities at levels **14, 18, 22, 26** and a **capstone at 30**,
  5. optionally, an upgraded finisher at level 20.
- The class's core kit from levels 1–9 stays. Specs add to it and change some of it (e.g. Fury can dual-wield).
- Talent points: 1 per level from level 2, **29 total at level 30**. From level 10 points can go into the class tree or the spec tree,
  and there are not enough to finish both.
- Level brackets map to story chapters: **Ch1 1–10, Ch2 10–20, Ch3 20–30.**

### Warrior
| Spec | Fantasy | Signature (L10) | Mastery | Later abilities (14–30) |
|---|---|---|---|---|
| **Arms** | Big single hits with a two-handed weapon, bleeds | **Mortal Wound**: heavy hit, target's healing −50% for 3 turns | Bleeds and Execute deal more | Overpower (bonus vs Defending), Sweeping Strikes (co-op cleave), Colossal Smash (armor break), capstone **Warbreaker** |
| **Fury** | Dual-wield, speed, sustain | **Bloodlust Strike**: hit that heals 20% of damage dealt | **Enrage**: crits grant +15% damage for 2 turns | Raging Blow, Recklessness (+crit), Rampage (Rage dump), capstone **Unbound Fury** |
| **Protection** | Shield tank, built for co-op | **Shield Slam**: hit + strip one enemy buff | Block chance and block strength | Shield Block (guaranteed block, so Revenge always procs), Last Stand, Taunt (co-op), capstone **Unbreakable** |

### Paladin
| Spec | Fantasy | Signature (L10) | Mastery | Later abilities |
|---|---|---|---|---|
| **Holy** | Healer and support (strongest in co-op) | **Holy Shock**: damage an enemy *or* heal an ally, +1 Holy Power | Heals are stronger on low-HP targets | Lay on Hands (full heal, 1/fight), Blessings (ally buffs), Beacon (co-op heal link), capstone **Dawnlight** |
| **Protection** | Holy tank | **Avenger's Shield**: thrown shield, interrupts a wind-up | Damage reduction while above 50% Holy Power | Devotion Aura, Guardian's Oath (big damage reduction), Taunt (co-op), capstone **Bastion of Light** |
| **Retribution** | Holy melee damage | **Verdict**: big hit, spends 3 Holy Power | Holy damage + Judgment strength | Wings of Wrath (+damage and +healing), Divine Storm, Final Reckoning (wind-up nuke), capstone **Crusade** |

### Mage
| Spec | Fantasy | Signature (L10) | Mastery | Later abilities |
|---|---|---|---|---|
| **Fire** | Burst damage, burning | **Pyroblast**: wind-up nuke | Burn damage and crit damage | Kindling (crits empower the next Pyroblast to be instant), Combustion (burns can crit), Living Bomb, capstone **Phoenix Flame** |
| **Frost** | Control and safety | **Frost Nova**: Freeze | Bonus damage to Chilled and Frozen targets (Shatter) | Ice Block (immune 1 turn, can't act), Frozen Orb, Glacial Spike, capstone **Absolute Zero** |
| **Arcane** | Mana as a weapon | **Arcane Charges**: each Arcane spell builds charges that boost the next | Damage grows with current Mana | Counterspell (interrupt + lock), Arcane Barrage, Arcane Power, capstone **Arcane Singularity** |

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
