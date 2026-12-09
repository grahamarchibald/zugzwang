# Design document

Working title: **Duel RPG** (placeholder). This is a 2D, turn-based, story-driven PvE RPG. Its battles are inspired by the
duel format of mid-2000s browser games, and its classes follow the classic Warrior / Paladin / Mage archetypes.
It is single-player first, with 2-player co-op planned. **There is no premium currency and no pay-to-win**: credits
are earned in play, and every item can be earned in the game.

All names, art and setting are original. We take genre conventions, not another game's content.

---

## 1. Design rules
1. **Logic and presentation are separate.** The combat engine (`scripts/core/`) is plain code with no rendering:
   it takes a battle state and an action and returns a list of events. Scenes only play back events.
2. **Battles are N vs M.** Fighters sit in teams. V1 uses 1v1, and co-op (2 players vs a boss) needs no engine rewrite.
3. **The game is driven by data.** Classes, skills, statuses, items, enemies and talents live in `data/*.json`.
4. **The random-number generator is seeded.** A seed reproduces a fight exactly, for bug reports, balance simulations and co-op sync later.

## 2. Stats
| Stat | Increases | Contests |
|---|---|---|
| **Might** | Melee / weapon damage, +2 max HP per point | Attacker's side of block |
| **Finesse** | Turn order | Defender's side of block |
| **Arcana** | Spell damage, +0.5 Ward per point | Deflect (both sides) |
| **Focus** | Crit chance, healing | Crit (both sides) |

Derived stats:
- **Max HP** = class base + growth × (level − 1) + 2 × Might + gear, then × (1 + talent %).
- **Armor** reduces physical damage; **Ward** reduces holy and magic damage.
- **Resource** (Rage or Mana) depends on the class (see §5).

### Formulas (all in `scripts/core/battle_engine.gd`)
```
damage    = (base + weapon_damage × weapon_mult + stat × scale) × modifiers × random(0.9–1.1)
mitigated = damage × 100 / (100 + armor)        # or Ward for holy/magic
crit %    = clamp(5 + (atkFocus − defFocus) / 4 + bonuses, 0, 40)      → ×1.5
block %   = clamp(5 + (defFinesse − atkMight) / 3 + bonuses, 0, 35)    → physical only, ×0.5
            (+25 while Defending, cap 60)
deflect % = clamp(5 + (defArcana − atkArcana) / 3 + bonuses, 0, 35)    → holy/magic only, ×0.5
```
Each chance is a contest of "my stat vs yours", and every chance is capped, so no single stat can dominate.

## 3. Turn structure
1. **Round order:** living fighters sorted by Finesse; the player's team wins ties. With co-op this becomes a per-round initiative list.
2. **Start of turn:** resource regen → cooldowns tick → damage-over-time ticks → if Stunned or Frozen, the turn is lost
   → status durations count down.
3. **A pending wind-up spell resolves automatically** (see §4). Otherwise the fighter **chooses one action**.
4. Resolve the action: roll crit, then block or deflect, apply mitigation, shields and effects.
5. **Momentum** (0–100, players only): +8 per hit dealt, +4 per crit, +5 per hit taken. At 100 the class finisher unlocks (level 5+).
6. Check for victory or defeat.

There is **no turn timer** in PvE.

### Universal actions (every class)
| Action | Cost | Effect |
|---|---|---|
| **Strike** | free | Weapon hit, scales with the weapon's stat. |
| **Defend** | free | 40% less damage and +25% block until your next turn; regain some resource. |
| **Health Potion** | consumable | Heal 35% max HP. At most 2 items per fight. |
| **Finisher** | 100 Momentum | Class ultimate, unlocked at level 5. |

## 4. Status effects
Statuses are the building blocks of skills. Each has a kind, duration (in turns), stacks and magnitude.

| Kind | Examples | Behaviour |
|---|---|---|
| `dot` | Bleeding, Burning, Consecrated, Poisoned | Damage at the start of the victim's turn; ignores mitigation; can be absorbed or blocked by immunity |
| `skip` | Stunned, Frozen | Lose your turn; **interrupts a wind-up** when applied |
| `stat_mod` | Battle Shout (+20% Might), Chill (−3 Finesse per stack) | Changes a stat |
| `stack → on_max` | Chill ×3 → Frozen | Turns into another status at max stacks |
| `defend` | Defending | 40% damage reduction, +25% block |
| `absorb` | Frost Barrier | Shield that soaks damage before HP |
| `vulnerable` | Judged | Next direct hit takes +15%, then the status is consumed |
| `immune` | Divine Shield | No damage, no new debuffs |
| `damage_dealt_mod` / `damage_taken_mod` | Intimidated, Enraged, Hardened | Damage multipliers |
| `spell_empower` | Arcane Surge | Next N spells cost nothing and deal +50% |

**Wind-up skills** (`"wind_up": true`) spend one turn gathering power and fire at the start of the caster's next turn.
The UI shows a warning when one starts. Stuns and freezes cancel it. This is the core of PvE tactics:
bosses warn you before big attacks, and you can Defend, shield or interrupt.

## 5. Classes
| Class | Role | Main stats | Resource |
|---|---|---|---|
| **Warrior** | Melee, durable | Might, Finesse | **Rage**: starts at 0, +12 per hit dealt, +30% of damage taken (max 20 per hit), no regeneration |
| **Paladin** | Melee + healing | Might, Focus | **Mana** (100, +8/turn) + **Holy Power** (0–3 charges) |
| **Mage** | Ranged magic, control, fragile | Arcana, Focus | **Mana** (150, +7/turn), largest pool, low HP |

### V1 core kits (levels 1–9)
| Lvl | Warrior | Paladin | Mage |
|---|---|---|---|
| 1 | **Charge**: opener, +20 Rage, 30% stun, first turn only | **Righteous Strike**: hit, +1 Holy Power | **Fireball**: big magic hit, 25% Burn |
| 1 | **Heavy Blow**: 30 Rage, 160% weapon hit | **Mending Light**: spend all Holy Power, heal per charge | **Frostbolt**: hit + Chill (3 stacks → Frozen) |
| 2 | **Rend**: Bleed over 3 turns | — | **Frost Barrier**: damage shield |
| 3 | — | **Judgment**: ranged holy hit, +1 HP, Judged (+15% next hit) | — |
| 4 | **Battle Shout**: +20% Might, 3 turns | **Hammer of Justice**: stun (interrupts) | **Fire Blast**: always crits Burning targets |
| 5 | Finisher **Bladestorm**: 3 strikes | Finisher **Divine Shield**: immune 1 turn + 3 Holy Power | Finisher **Arcane Surge**: next 2 spells free, +50% |
| 6 | **Execute**: huge hit, target < 25% HP | **Consecration**: holy hit + burn over time | **Evocation**: restore 50% Mana |
| 8 | **Intimidating Shout**: enemy deals −30%, 2 turns | **Flash of Light**: Mana heal | **Arcane Missiles**: 3 hits |

**Specializations** (Arms/Fury/Protection, Holy/Protection/Retribution, Fire/Frost/Arcane) unlock at level 10 and are
described in [ROADMAP.md](ROADMAP.md).

## 6. Talents
- **1 talent point per level from level 2.**
- **Class tree** (V1): about 7 nodes in 3 tiers. Tiers unlock after **0 / 3 / 6 points** spent in the tree.
  Nodes have ranks (1–3) and grant modifiers (stat bonuses, skill damage %, cost or cooldown reductions,
  crit, Rage per hit, Momentum gain, and so on).
- **Spec tree** (V2): opens at level 10; points from then on can go into either tree. By level 30 there are 29 points, fewer than
  needed to fill both trees, so the player has to choose.
- Respec is **free** in V1.

Modifier types (`talents.json` → `CharacterData.talent_mods()` → engine):
`stat_flat, stat_pct, crit, block, deflect, rage_on_hit, resource_max, resource_regen, momentum_pct, potion_pct,
skill_damage_pct, skill_heal_pct, skill_cost, skill_cooldown, skill_status_chance, damage_kind_pct`.

## 7. Equipment
Slots: **Main Hand** (powers Strike and weapon skills), **Off Hand** (shield = armor/block and enables shield skills;
tome = Arcana/Mana), **Armor** (plate: Warrior/Paladin; cloth: Mage; some drops wearable by all), **Trinket**.
Items have a level requirement, allowed classes, base numbers (damage + scaling stat, armor, ward), stat bonuses and a rarity
(common / rare / epic). V1 has fixed stats; random bonus stats come later.

## 8. Enemies and AI
Enemies are fighters built from `enemies.json` with the same stat system as players. The AI is an **ordered rule list**
(`{"use": skill, "if": [conditions]}`), with **best expected damage** as the fallback.
Conditions: `self_hp_below/above, target_hp_below, target_has/lacks_status, self_has/lacks_status, chance,
target_casting, self_resource_above, turn_at_least`.
**Phases:** at an HP threshold a boss gains skills, gets new AI rules and announces it in a line of story text.

## 9. Progression and economy
- XP to next level = `60 × L + 20 × L²`. XP from enemies far below your level is reduced, down to a minimum of 25%.
- **Each level:** +3 stat points (free respec), +1 talent point, class growth, new skills at set levels.
- **Rewards:** XP, credits, loot (per-enemy drop table, filtered by class).
- **Credits:** saved in V1; the shop arrives in V2. **No premium currency, ever.**
- V1 level cap is **10**; the final cap is **30**.

## 10. Story layer (V2+)
Chapters are lists of nodes: dialogue → battle → choice → reward. Dialogue is JSON (speaker, line, portrait,
optional branches setting flags). V1 has a linear encounter ladder in place of the story.

## 11. Data model
```
ClassDef     { name, base{}, growth{}, resource{}, charges?, skills[{id,level}], finisher, starting_gear{}, stat_priority[] }
SkillDef     { name, desc, target, tags[], cost{resource|charges}, cooldown, wind_up?, once_per_fight?,
               first_turn_only?, requires{target_hp_below|offhand}, momentum_cost?, consumable?, effects[] }
EffectDef    damage{kind,base,weapon,stat,scale,hits,per_charge,crit_if_target_status,lifesteal}
             heal{base,stat,scale,pct_max_hp,per_charge} | apply_status{status,chance,duration,base,stat,scale}
             resource{amount} | resource_pct{pct} | defend_regain | charges{amount}
StatusDef    { name, kind, debuff, stacking(refresh|stack), max_stacks, on_max, stat, pct, per_stack, damage_kind }
ItemDef      { name, slot, type, rarity, level, classes[], damage, scaling, armor, ward, stats{} }
EnemyDef     { name, level, shape, color, hp, stats…, weapon{}, resource{}, skills[], ai[], phases[], xp, credits, loot[] }
Character    { name, class_id, level, xp, credits, stat_alloc{}, talents{}, equipped{}, inventory{}, victories{} }
Fighter      runtime battle copy: hp, resource, charges, momentum, statuses[], cooldowns{}, casting{}
```
