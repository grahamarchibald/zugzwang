# Balance report (0.30, December 2026)

What every class and specialisation can do is in [CLASSES_REFERENCE.md](CLASSES_REFERENCE.md) (generated from the
data). This page is how they perform, measured by simulation, and how 0.30's redesign moved the numbers (0.29 → 0.30).
How to run the sims again is at the end.

**How the sims play.** The balance AutoPilot plays the hero; stat points and talent points are spent by its fixed
priorities (talent-tree choices are **not** compared here, only the specialisation rows). A weak result can mean a weak
option **or** an option the AutoPilot plays badly (set-up moves, buffs): those are flagged ⚑. Win rates from small
samples move by ±5–10 points from run to run.

## Verdict

| | PvE (story, Normal) 0.29 → 0.30 | Duels, no ring tuning 0.29 → 0.30 | Verdict now |
|---|---|---|---|
| **Warrior** | 80% on the last bosses without a spec; with one 100% | **19% → 36%** | PvE fine; still the weakest dueller before ring tuning |
| · Shieldwall | 100% → 100% | 33% → 29% | Wall against warriors, loses to casters |
| · Berserker | **47% → 100%**, ends bosses at 45–65% health | **8% → 63%** | Fixed: lifesteal and Wergeld carry it |
| · Hunter: Longbow | 70% → 100% | 17% → 22% | PvE fixed; weakest raw dueller (ring +5%) |
| · Hunter: Hirschfänger | new: 100% | new: 30% | Fine in PvE; ring −4% |
| **Paladin** | 100% everywhere → loses now and then without a spec (Grave Warden 90%) | 64% → 55% | No longer flawless |
| · Donar's Hammer | 100% | 47% → 42% | |
| · Hospitaller | 100%, ending at about 70% health → 100%, about 55% health | **84% → 69%** | Nerfed; slow (25–44 rounds on bosses) but safe |
| · Sun-priest | 100% | 61% → 55% | |
| **Mage** | 94–100% with a spec | 70% → 64% | Strong in duels |
| · Root-witch | 100% → 99% | **86% → 77%** | Still the best raw dueller |
| · Hearthfire | 98% → 96% | 58% → 54% | |
| · Holle's Frost | 94% → 94% | 67% → 60% | |

Raw duel spread went from **8–86%** to **22–77%**. With the ring tuning every spec wins **49–54%** and every class
51–52%. The Normal PvE target is **75–90% wins against bosses**: most specs now sit at 100% with about half their
health left, so Normal has room to get harder (next difficulty pass).

**Early-game ramp (0.41):** On Normal and Hardcore, non-boss foes (plus the Tunnel-boss and Dornfeld captain) ramp
smoothly across foe levels 1–4 (`0.84–1.01×` HP, `0.82–1.22×` damage) to full `1.1× / 1.5×` at level 5+; dungeons, the
Duel Hall and real bosses are unchanged. Targets on Normal with average play: ≥97% on every story and on-level roaming
fight before Two-Knife Jörg (≥90% with unspent stats, ≥95% for `q_wolves` back to back with Wanderer second wind), and
55–80% average / ≥85% AutoPilot against Jörg for each class.

## PvE: the story on Normal

**Classes without a specialisation** (40 fights per cell; win % · health left). The late rows are fought with a spec
in the real game (from level 5):

| Battle (level) | Warrior | Paladin 0.29 → 0.30 | Mage |
|---|---|---|---|
| Blighted Hollow (6) | 100% · 44% | 100% · 46% → 100% · 45% | 85% · 43% |
| Bandit Captain (7) | 100% · 42% | 100% · 48% → 100% · 46% | 85% · 44% |
| Dire Bear (8) | **80%** · 25% | 100% · 47% → 100% · 46% | **72%** · 40% |
| Stone Golem (7) | 100% · 44% | 100% · 51% → 100% · 48% | **57%** · 40% |
| Cinder Magus (8) | 95% · 40% | 100% · 50% → **97%** · 46% | 100% · 64% |
| Grave Warden (9) | **80%** · 18% | 100% · 44% → **90%** · 34% | 90% · 39% |

**Specialisations on the late bosses** (20 fights each, first option in every row; win % · health left):

| Spec | Dire Bear (8) | Stone Golem (7) | Cinder Magus (8) | Grave Warden (9) |
|---|---|---|---|---|
| Shieldwall | 100 · 48% | 100 · 50% | 100 · 42% | 100 · 48% |
| Berserker | 100 · 53% | 100 · 45% | 100 · 65% | 100 · 45% |
| Hunter: Longbow | 100 · 44% | 100 · 46% | 100 · 48% | 100 · 46% |
| Hunter: Hirschfänger | 95 · 46% | 100 · 51% | 100 · 42% | 95 · 39% |
| Donar's Hammer | 100 · 45% | 100 · 46% | 100 · 51% | 100 · 45% |
| Hospitaller | 100 · 51% | 100 · 56% | 100 · 54% | 100 · 56% (44 rounds) |
| Sun-priest | 100 · 46% | 100 · 43% | 100 · 56% | 100 · 43% |
| Root-witch | 100 · 49% | 100 · 43% | 100 · 64% | 100 · 46% |
| Hearthfire | 100 · 44% | 100 · 61% | 100 · 69% | 100 · 46% |
| Holle's Frost | 100 · 43% | **70** · 50% | 100 · 73% | 95 · 45% |

Across all 27 row combinations (6 fights each against Dire Bear, Cinder Magus and Grave Warden): every warrior and
paladin spec and both Hunter paths 100%, Root-witch 99%, Hearthfire 96%, Frost 94%. In 0.29 Berserker was 47% (0–94%
by build) and Hunter 70%.

## Duels: hero against hero

Level 10, shop gear, Duel Hall rules (full health, one potion). Each of the 270 builds (10 specs and paths × 27) fights
a pool of 30 (each with all rows on option 1, 2 or 3), from both sides.

**Without the ring tuning** (the classes as they are):

| Spec | 0.29 | 0.30 | Worst .. best build |
|---|---|---|---|
| Shieldwall | 33% | 29% | 13 .. 48 |
| Berserker | **8%** | **63%** | 38 .. 88 |
| Hunter: Longbow | 17% | 22% | 7 .. 43 |
| Hunter: Hirschfänger | – | 30% | 18 .. 43 |
| Donar's Hammer | 47% | 42% | 30 .. 60 |
| Hospitaller | **84%** | 69% | 50 .. 90 |
| Sun-priest | 61% | 55% | 40 .. 67 |
| Root-witch | **86%** | 77% | 57 .. 92 |
| Hearthfire | 58% | 54% | 12 .. 97 |
| Holle's Frost | 67% | 60% | 38 .. 78 |

Per class: **Warrior 19% → 36%, Paladin 64% → 55%, Mage 70% → 64%.**

Spec against spec (row beats column, %), no ring tuning:

| | Shield | Berser | Bow | Blade | Donar | Hospit | Sun | Root | Hearth | Frost |
|---|---|---|---|---|---|---|---|---|---|---|
| **Shieldwall** | 61 | 60 | 74 | 54 | 2 | 4 | 0 | 0 | 31 | 3 |
| **Berserker** | 40 | 55 | 98 | 60 | 75 | 3 | 85 | 81 | 79 | 58 |
| **Longbow** | 33 | 10 | 36 | 36 | 12 | 0 | 7 | 2 | 47 | 36 |
| **Hirschfänger** | 42 | 27 | 43 | 45 | 28 | 0 | 2 | 9 | 65 | 38 |
| **Donar** | 96 | 35 | 91 | 67 | 52 | 43 | 17 | 0 | 15 | 2 |
| **Hospitaller** | 100 | 98 | 100 | 99 | 51 | 44 | 85 | 25 | 64 | 27 |
| **Sun-priest** | 100 | 14 | 99 | 85 | 91 | 25 | 54 | 0 | 44 | 33 |
| **Root-witch** | 99 | 16 | 93 | 83 | 100 | 63 | 98 | 54 | 75 | 88 |
| **Hearthfire** | 73 | 25 | 67 | 51 | 86 | 56 | 59 | 16 | 54 | 54 |
| **Frost** | 94 | 36 | 89 | 43 | 98 | 70 | 80 | 1 | 45 | 40 |

The Berserker is now the warriors' answer to casters (it beats Sun-priest, Root-witch and Hearthfire about 80%) and
loses only to the Hospitaller, which out-heals it. The Hunters still lose to every paladin and to the Root-witch: their
damage is physical, and casters out-sustain it. Paladins beat warriors; mages beat paladins (Frost and Root-witch
almost always).

**With the ring tuning** (the Duel Hall as it plays): every spec **49–54%**, every class 51–52%.

**Row options in duels** (ring tuning on, average over the 9 builds that take each):

| Strongest | | Weakest | |
|---|---|---|---|
| Hearthfire L10 Phoenix Flame | **81%** | Donar L8 Wings of Thunder | **29%** ⚑ |
| Root-witch L10 Walpurgisnacht | 70% | Root-witch L6 Nettle Sting | 31% |
| Hearthfire L8 Living Ember | 70% | Root-witch L10 Blood-moss | 35% |
| Shieldwall L8 Last Stand | 69% | Hearthfire L10 Heat Shimmer | 36% |
| Berserker L8 Bloodletting | 66% | Hearthfire L8 Combustion | 37% ⚑ |
| Frost L10 Absolute Zero | 64% | Hospitaller L6 Cleanse | 37% |
| Hospitaller L6 Devout | 63% | Berserker L8 Rampage | 39% |
| Donar L8 Final Reckoning | 63% | Donar L10 Donnerkeil | 40% |

In 0.29 the top was 85% (Nettle Sting, Living Ember) and the bottom 28% (Snare Trap). Living Ember was nerfed and
Walpurgisnacht cut to +60% (from double) in the last tuning step; Combustion went to +50% crit. Rows still more than
25 points apart: Hearthfire L10 (45), Root-witch L10 (35), Donar L8 (34), Hearthfire L8 (33), Root-witch L6 (31).

### The Duel Hall ladder (hero win %, Normal, level 10, the AutoPilot playing each spec at option 1)

| Hero | Bauer | Springer | Läufer | Turm | Dame | Großmeister |
|---|---|---|---|---|---|---|
| Warrior | 99 | 83 | 76 | 57 | 52 | 63 |
| Paladin | 99 | 76 | 68 | 57 | **35** | 72 |
| Mage | 93 | 86 | **96** | 78 | 72 | 61 |

Changes: Großmeister Carlsen (formerly Aurel) now picks a Shieldwall against Paladins (the old Berserker was too weak), Nakamura (formerly Ragna) fights with a third
option, and the Rote Dame takes Long Burn against Paladins. Still uneven: the Dame rank has two mages, so it is hard
for Paladins (beat Lasker and Nakamura, then the Dame at about a third); Mage heroes find Läufer and Turm easy.

## What stands out

1. **Berserker is fixed**: 47% → 100% in PvE, 8% → 63% in raw duels. Self-healing gives warriors their first answer
   to casters.
2. **Paladin is no longer untouchable** in PvE, and the Hospitaller dropped from 84% to 69% in duels, but it still
   ends bosses with more health than anyone, just slowly.
3. **The Hunters are the weakest raw duellers** (22% and 30%); they are fine in PvE. The ring tuning carries them in
   the hall. Next: pierce on more Longbow shots, or a self-heal for the Hirschfänger.
4. **Root-witch** is still the best raw dueller (77%), but no longer wins nearly everything.
5. **Normal PvE is now easy for every spec** (100% with about half health left): the next difficulty pass can raise it.

## Run the sims again

All from the project folder, with Godot on the path as `godot`:

```
# Every class (or spec) against every story battle, on Normal, with gear from earlier battles
SIM_DIFFICULTY=normal SIM_GEAR=drops SIM_RUNS=40 godot --headless --path . -s res://tests/sim_balance.gd
SIM_DIFFICULTY=normal SIM_GEAR=drops SIM_RUNS=30 SIM_SPECS=all SIM_PICK=0 godot --headless --path . -s res://tests/sim_balance.gd

# Every spec and Hunter path with all 27 row combinations: PvE on the last bosses, and duels (with and without the ring tuning)
SIM_MODE=pve godot --headless --path . -s res://tests/sim_specs.gd
SIM_MODE=pvp godot --headless --path . -s res://tests/sim_specs.gd
SIM_MODE=pvp SIM_RING=0 godot --headless --path . -s res://tests/sim_specs.gd
```

Each takes a few minutes. After changing a class or spec, run `python3 tools/build_specs.py` (specs) and
`python3 tools/class_overview.py` (the reference page). If the classes change a lot, the Duel Hall's ring tuning
(the duellists' stats in `data/duel_hall.json`) should be retuned so the hall stays fair.
