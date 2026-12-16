# Balance report (0.29, December 2026)

What every class and specialisation can do is in [CLASSES_REFERENCE.md](CLASSES_REFERENCE.md) (generated from the
data). This page is how they perform, measured by simulation. How to run the sims again is at the end.

**How the sims play.** The balance AutoPilot plays the hero; stat points and talent points are spent by its fixed
priorities (talent-tree choices are **not** compared here, only the specialisation rows). A weak result can mean a weak
option **or** an option the AutoPilot plays badly (set-up moves, traps, buffs): those are flagged below. Win rates
from small samples move by ±5–10 points from run to run.

## Verdict

| | PvE (story, Normal) | Duels (Duel Hall, no ring tuning) | Verdict |
|---|---|---|---|
| **Warrior** | 80% on the last bosses without a spec | **19%** | **Underpowered**, badly in duels |
| · Shieldwall | 100% | 33% | Fine in PvE; beats warriors, loses to every caster |
| · Berserker | **47%** on the last three bosses (0–94% by build) | **8%** | **Most underpowered spec** |
| · Hunter | 70% (33–100% by build) | 17% | Underpowered; one row option decides it |
| **Paladin** | **100% everywhere**, ends bosses at about half health | 64% | **Overpowered in PvE** |
| · Donar's Hammer | 100% | 47% | Strong PvE, middling duels |
| · Hospitaller | 100%, ends at about 70% health | **84%** | **Most overpowered spec** |
| · Sun-priest | 100% | 61% | Overpowered in PvE |
| **Mage** | 57–90% on late fights without a spec, 94–100% with one | 70% | Fine in PvE, strong in duels |
| · Root-witch | 100% | **86%** | **Overpowered** |
| · Hearthfire | 98% | 58% | Close to right |
| · Holle's Frost | 94% (76% against the Stone Golem) | 67% | Close to right |

The Normal target set in 0.28 is **75–90% wins against bosses**. Story is 100% for everyone (by design).
In the Duel Hall, the ring tuning (0.29) pulls every spec to 47–57%, so the hall plays fair; the "no ring tuning"
column is the classes as they really are against each other.

## PvE: the story on Normal

Each story battle at its own level, story gear from earlier battles, 40 fights per cell (classes) or 30 (specs).
Win % and average health left.

**Classes without a specialisation** (the late rows are fought with a spec in the real game from level 5):

| Battle (level) | Warrior | Paladin | Mage |
|---|---|---|---|
| Blighted Hollow (6) | 100% · 44% hp | 100% · 46% | 85% · 43% |
| Bandit Captain (7) | 100% · 42% | 100% · 48% | 85% · 44% |
| Dire Bear (8) | **80%** · 25% | 100% · 47% | **72%** · 40% |
| Stone Golem (7) | 100% · 44% | 100% · 51% | **57%** · 40% |
| Cinder Magus (8) | 95% · 40% | 100% · 50% | 100% · 64% |
| Grave Warden (9) | **80%** · 18% | 100% · 44% | 90% · 39% |

Everything before level 6 is 92–100% for all three. Paladins never lose a story battle.

**Specialisations on the last three bosses** (Dire Bear 8, Cinder Magus 8, Grave Warden 9), every one of the 27
builds per spec:

| Spec | Average | Worst build .. best build |
|---|---|---|
| Shieldwall | 100% | 100 .. 100 |
| Berserker | **47%** | **0** .. 94 |
| Hunter | 70% | 33 .. 100 |
| Donar's Hammer | 100% | 100 .. 100 |
| Hospitaller | 100% | 100 .. 100 |
| Sun-priest | 100% | 100 .. 100 |
| Root-witch | 100% | 100 .. 100 |
| Hearthfire | 98% | 94 .. 100 |
| Holle's Frost | 94% | 94 .. 94 |

With all rows on the same option: Berserker wins the Grave Warden 43% / 6% / 6% (options 1 / 2 / 3), Hunter 20% /
90% / 90%. Health left against the Grave Warden: Hospitaller 69–72%, Shieldwall 48%, Donar 44–48%, Berserker 6–24%.

**Row options that decide a PvE spec** (average over the 9 builds that take each option):
- Berserker L6: Deep Cuts **76%**, Keen Edge 46%, Hot Blood **19%**. L8: Rampage 56%, Savagery 57%, Wolf-coat **28%**.
  Bloodrage costs 10% of your health each time; Hot Blood and Wolf-coat shorten its cooldown, so you bleed more.
- Hunter L8: Ambush **93%**, Quick Draw 85%, Snare Trap **33%** (Snare Trap deals no damage itself; possibly also
  played badly).
- Every other spec's options are all 94–100%: in PvE nothing else is close enough to matter.

## Duels: hero against hero

Level 10, shop gear, Duel Hall rules (full health, one potion). Each of the 243 builds (9 specs × 27) fights a pool of
27 (each spec with all rows on option 1, 2 or 3), from both sides.

**Without the ring tuning** (the classes as they are):

| Spec | Win % | Worst .. best build |
|---|---|---|
| Shieldwall | 33% | 22 .. 43 |
| Berserker | **8%** | 0 .. 17 |
| Hunter | 17% | 6 .. 28 |
| Donar's Hammer | 47% | 37 .. 63 |
| Hospitaller | **84%** | 78 .. 91 |
| Sun-priest | 61% | 50 .. 72 |
| Root-witch | **86%** | 69 .. 98 |
| Hearthfire | 58% | 20 .. 83 |
| Holle's Frost | 67% | 43 .. 98 |

Per class: **Warrior 19%, Paladin 64%, Mage 70%.**

Spec against spec (row beats column, %), no ring tuning:

| | Shield | Berser | Hunter | Donar | Hospit | Sun | Root | Hearth | Frost |
|---|---|---|---|---|---|---|---|---|---|
| **Shieldwall** | 61 | 100 | 100 | 0 | 1 | 0 | 0 | 28 | 3 |
| **Berserker** | 0 | 47 | 11 | 0 | 0 | 0 | 2 | 14 | 2 |
| **Hunter** | 0 | 87 | 40 | 0 | 0 | 0 | 0 | 24 | 4 |
| **Donar** | 100 | 100 | 100 | 49 | 23 | 26 | 0 | 20 | 9 |
| **Hospitaller** | 100 | 100 | 100 | 95 | 50 | 94 | 40 | 93 | 89 |
| **Sun-priest** | 100 | 100 | 100 | 85 | 12 | 56 | 2 | 54 | 42 |
| **Root-witch** | 100 | 99 | 100 | 100 | 51 | 99 | 57 | 86 | 77 |
| **Hearthfire** | 80 | 92 | 89 | 82 | 7 | 59 | 16 | 53 | 48 |
| **Frost** | 94 | 93 | 99 | 100 | 32 | 65 | 22 | 54 | 44 |

Warriors lose to every caster: a mage's magic goes round their armour (Ward is low), paladins heal through them, and
they deal much less damage per turn (in the logged fights, about half a mage's). Hospitaller and Root-witch win almost everything.

**With the ring tuning** (the Duel Hall as it plays): every spec 47–57%, every class 50–55%. Hard counters remain
(Shieldwall beats Berserker and Hunter 98% and loses to every paladin 9–17%; Hunter beats Hearthfire and Frost
about 80%; Root-witch is never below 36%),
which is why the hall asks for two of three challengers.

**Row options in duels** (ring tuning on, average over the 9 builds that take each):

| Strongest | | Weakest | |
|---|---|---|---|
| Root-witch L8 Nettle Sting | **85%** | Hunter L8 Snare Trap | **28%** ⚑ |
| Hearthfire L8 Living Ember | **85%** | Donar L8 Wings of Thunder | **30%** ⚑ |
| Frost L10 Absolute Zero | **84%** | Hearthfire L8 Combustion | **30%** ⚑ |
| Root-witch L10 Wildwood | 74% | Berserker L6 Hot Blood | 35% |
| Hearthfire L10 Phoenix Flame | 71% | Root-witch L8 Bark Skin | 36% ⚑ |
| Donar L8 Divine Purpose | 68% | Frost L10 Shatterpoint | 37% |
| Root-witch L6 Deep Roots | 66% | Berserker L10 Berserkergang | 39% |
| Donar L8 Final Reckoning | 65% | Hospitaller L8 Blessed Ward | 41% ⚑ |
| Hunter L8 Ambush | 63% | Berserker L8 Wolf-coat | 42% |

⚑ = a set-up move (trap, buff, shield) the AutoPilot may misplay; check by hand before changing it.
A row is balanced when its three options are within about 10 points of each other. Rows that fail that badly: Hunter
L8, Root-witch L8, Hearthfire L8, Frost L10, Donar L8.

## What stands out

1. **Paladin never loses in PvE.** Holy Power heals, Flash of Light, Divine Protection and a finisher (Divine Shield)
   that makes you immune *and* refills Holy Power: too much sustain. Hospitaller adds more on top.
2. **Warrior is the weakest class**, and **Berserker** is the weakest spec in both PvE and duels. Its core move
   (Bloodrage) costs health every time, and the options that let you use it more often make it worse.
3. **Hunter** hinges on one choice: Ambush or Quick Draw at level 8 is fine, Snare Trap is a trap.
4. **Root-witch and Hospitaller** dominate duels before tuning; **Nettle Sting, Living Ember and Absolute Zero** are
   the must-pick options.
5. Mages without a spec struggle at levels 6–8 (Stone Golem 57%), but every mage spec fixes that.

## Run the sims again

All from the project folder, with Godot on the path as `godot`:

```
# Every class (or spec) against every story battle, on Normal, with gear from earlier battles
SIM_DIFFICULTY=normal SIM_GEAR=drops SIM_RUNS=40 godot --headless --path . -s res://tests/sim_balance.gd
SIM_DIFFICULTY=normal SIM_GEAR=drops SIM_RUNS=30 SIM_SPECS=all SIM_PICK=0 godot --headless --path . -s res://tests/sim_balance.gd

# Every spec with all 27 row combinations: PvE on the last bosses, and duels (with and without the ring tuning)
SIM_MODE=pve godot --headless --path . -s res://tests/sim_specs.gd
SIM_MODE=pvp godot --headless --path . -s res://tests/sim_specs.gd
SIM_MODE=pvp SIM_RING=0 godot --headless --path . -s res://tests/sim_specs.gd
```

Each takes a few minutes. After changing a class or spec, run `python3 tools/build_specs.py` (specs) and
`python3 tools/class_overview.py` (the reference page). If the classes change a lot, the Duel Hall's ring tuning
(`tools/build_duel_hall.py`, `RING_CLASS` and `RING_SPEC`) should be retuned so the hall stays fair.
