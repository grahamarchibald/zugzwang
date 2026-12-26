# Design document

**Zugzwang** (German, from chess: the position where any move you make weakens you; renamed from the working title *Duel RPG* in 0.27). This is a 2D, turn-based, story-driven PvE RPG. Its battles are inspired by the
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
Four stats: **Strength**, **Constitution**, **Intellect** and **Agility**, each with a chess piece for its emblem (the
rook, the king, the bishop and the knight). From 0.17 to 0.73 they were called Iron, Salt, Flame and Tide: the code, the
data files and the saves still use `iron`, `salt`, `flame` and `tide`, and `CharacterData.stat_name(id)` gives the name
to show. Never show a player a raw id.

| Stat | Increases | Contests |
|---|---|---|
| **Strength** | Weapon damage, +0.5 Armor per point | Attacker's side of block |
| **Constitution** | +3 max HP per point, healing, −1% damage from poison, bleeding and burns per 1.5 points (max −30%), +1% recovery out of combat per point | Defender's side of crit |
| **Intellect** | Spell damage, +0.5 Ward per point, crit chance | Attacker's side of crit; deflect (both sides) |
| **Agility** | Turn order, +1% Momentum gained per point | Defender's side of block |

Derived stats:
- **Max HP** = class base + growth × (level − 1) + 3 × Constitution + gear, then × (1 + talent %).
- **Armor** (gear + 0.5 × Strength) reduces physical damage; **Ward** (gear + 0.5 × Intellect) reduces holy and magic damage.
- **Resource** (Rage, Grit or Mana) depends on the class (see §5).

### Stat thresholds (0.34, `scripts/core/stat_thresholds.gd`)
At 15, 30 and 45 points (final stats, gear and talents included) each stat unlocks an effect on top of its per-point
gains. Heroes and duellists only. The character sheet shows them as pips after each stat; hover for details.

| Stat | 15 | 30 | 45 |
|---|---|---|---|
| **Strength** | *Heavy Hand*: Strike and Shot +12% | *Sunder*: physical crits give −25% Armor for 2 turns | *Unstoppable*: physical hits ignore 20% Armor |
| **Constitution** | *Hardy*: Defend heals 5% max HP | *Second Wind*: once a fight, below 35% HP, a shield of 15% max HP | *Unyielding*: +15% healing taken, −15% from DoTs |
| **Intellect** | *Kindled*: +3% crit | *Searing*: crits burn for 3 turns (15% of the hit per turn) | *Wildfire*: crit damage +25% |
| **Agility** | *Quick Draw*: +1 Shot per fight | *First Move*: act first in round 1 | *Light-footed*: 8% dodge |

A class's main stat reaches its own steps by levelling (a Mage's Intellect, a Warrior's Strength); the off-stats are where
points buy a different way to play (a Warrior with Agility 30 opens every fight; a Mage with Constitution 30 survives a burst).

### Formulas (all in `scripts/core/battle_engine.gd`)
```
miss %    = 3 at equal level; +3 per level target > attacker (cap 25), −1 per level target < attacker (floor 1)
            (direct attacks only, 1 roll/skill; never on Wanderer hero, heals, buffs, DoTs, finishers, unblockables,
            or interrupts vs a wind-up; a miss applies no damage/status/proc and refunds 50% resource spent)
damage    = (base + weapon_damage × weapon_mult + stat × scale) × modifiers × random(0.9–1.1)
mitigated = damage × 100 / (100 + armor)        # or Ward for holy/magic
crit %    = clamp(5 + (atkIntellect − defConstitution) / 4 + bonuses, 0, 40)       → ×1.5   (heals: 5 + Intellect / 4)
block %   = clamp(5 + (defAgility − atkStrength) / 3 + bonuses, 0, 35)        → physical only, ×0.5
            (+25 while Defending, cap 60)
deflect % = clamp(5 + (defIntellect − atkIntellect) / 3 + bonuses, 0, 35)      → holy/magic only, ×0.5
```
Each chance is a contest of "my stat vs yours", and every chance is capped, so no single stat can dominate.

## 3. Turn structure
1. **Round order:** living fighters sorted by Agility; the player's team wins ties. With co-op this becomes a per-round initiative list.
2. **Start of turn:** resource regen → cooldowns tick → damage-over-time ticks → if Stunned or Frozen, the turn is lost
   → status durations count down.
3. **A pending wind-up spell resolves automatically** (see §4). Otherwise the fighter **chooses one action**.
   Enemies follow the **intent** they announced (see §8).
4. Resolve the action: roll crit, then block or deflect, apply mitigation, shields and effects.
5. **Momentum** (0–100, players only): +8 per hit dealt, +4 more on a crit, +5 per hit taken (Agility adds a little to
   every gain; a Riposte hit builds double). At 100 the class **finisher** is ready; every class has its finisher from
   the moment you choose it. The bar's tooltip in battle explains all this.
6. Check for victory or defeat.

There is **no turn timer** in PvE.

### Universal actions (every class)
| Action | Cost | Effect |
|---|---|---|
| **Strike** | free | Weapon hit, scales with the weapon's stat. |
| **Defend** (*Abwehr*) | free, uses your turn | **Brace**: 50% less damage until your next turn, regain about a third of your resource (Rage 30, Mana 30–45), and **Riposte**: your next attack deals +40% and builds double Momentum. |
| **Health Potion** | consumable | Heal 35% max HP. At most 2 items per fight (3 with a pocketed cloak). |
| **Finisher** | 100 Momentum | Class ultimate, from the start. |

**Why Defend works this way (0.25).** It used to be "take 40% less and block more", which only paid off if the enemy
happened to hit hard that turn, so it felt like skipping a turn. Now it is a trade you can read: the enemy's next move
is shown on its nameplate, so when a heavy hit or a wind-up is coming, Defend halves it, refills a third of your Rage or
Mana, and turns your next attack into a **Riposte** (+40% and double Momentum). Brace, then punish. **Hold Fast**, the
Wanderer's second guard that did nearly the same, is gone. The class **defensives** (Shield Wall, Divine Protection, Ice
Block) are now **free actions**: they do not use your turn, so they are a reaction you add on top of an attack, not a
second "skip a turn" button. They live in the talent tree.

## 4. Status effects
Statuses are the building blocks of skills. Each has a kind, duration (in turns), stacks and magnitude.

| Kind | Examples | Behaviour |
|---|---|---|
| `dot` | Bleeding, Burning, Consecrated, Poisoned | Damage at the start of the victim's turn; ignores mitigation; can be absorbed or blocked by immunity |
| `skip` | Stunned, Frozen | Lose your turn; **interrupts a wind-up** when applied |
| `stat_mod` | Battle Shout (+20% Strength), Chill (−3 Agility per stack) | Changes a stat |
| `stack → on_max` | Chill ×3 → Frozen | Turns into another status at max stacks |
| `defend` | Defending | 40% damage reduction, +25% block |
| `absorb` | Frost Barrier | Shield that soaks damage before HP |
| `vulnerable` | Judged | Next direct hit takes +15%, then the status is consumed |
| `immune` | Divine Shield, Ice Block | No damage, no new debuffs |
| `damage_dealt_mod` / `damage_taken_mod` | Intimidated, Enraged, Hardened, Shield Wall (−50%), Divine Protection (−40%) | Damage multipliers |
| `spell_empower` | Arcane Surge | Next N spells cost nothing and deal +50% |
| `silence` | Silenced | No skills tagged `spell` |
| `proc` | Revenge, Brain Freeze, ... | Empowers the listed skills once (see §5 Procs), then is consumed |
| `evasion` | Sidestep (50%) | Chance to dodge a direct hit (with the `evade` modifier; capped at 35% in total). Unblockable hits can't be dodged |
| `imbue` | Wolfsbane coat | Each of your physical hits applies another status (`apply`, `apply_turns`), e.g. a stacking poison |
| `dot_amp` | Walpurgisnacht | Your damage-over-time ticks deal +pct |
| `absorb` (overheal) | Blood Shield | Healing past full health becomes a shield (mod `overheal_shield`), up to 25% of max health, 3 turns |

DoT statuses can carry `drain` (the source heals that share of what the tick takes; plus the `dot_drain` modifier).
Every fighter remembers the damage taken in its last two turns (`taken_log`), which `recent_taken_pct` heals (Wergeld).

**Wind-up skills** (`"wind_up": true`) spend one turn gathering power and fire at the start of the caster's next turn.
This is the core of PvE tactics: bosses warn you before big attacks, and you get exactly one turn to answer.
- The enemy nameplate shows "Winding up: X", a warning banner under the round counter names your counters, and the
  interrupt button glows ember-red.
- **Counters:** an **interrupt** (`{"type": "interrupt", "lockout": 2}`) cancels the wind-up and adds 2 turns to that
  move's cooldown; Counterspell also Silences. Stuns and freezes cancel it too. Or brace: a defensive cooldown, a shield or Defend.
- Every boss has at least one (checked by `test_every_boss_telegraphs`):

| Enemy | Telegraphed move | What it does |
|---|---|---|
| Kobold Tunnel-boss (boss) | **Cave-In** | 280% weapon hit, 50% stun |
| Two-Knife Jörg (boss) | **Knife Flurry** | 4 cuts + Bleeding |
| Draugr (boss, phase 2) | **Doom** | Huge magic hit |
| Stone Golem | Stone Slam | 260% weapon hit |
| Cinder Magus | Pyre | Huge fire hit |
| Cult Acolyte, Cinder Magus | Dark Mend | A self-heal that lands next turn: interrupt it |

## 5. Classes
| Class | Role | Main stats | Resource |
|---|---|---|---|
| **Warrior** | Melee, durable | Strength, Constitution | **Rage**: starts at 0, +12 per hit dealt, +30% of damage taken (max 20 per hit), no regeneration |
| **Paladin** | Melee + healing | Strength, Constitution | **Mana** (100, +8/turn) + **Holy Power** (0–3 charges) |
| **Mage** | Ranged magic, control, fragile | Intellect, Constitution | **Mana** (150, +7/turn), largest pool, low HP |

### Starting kits (0.25)
Choosing a class gives **two abilities and the finisher**, nothing more. Every other ability is learned in the talent
tree (§6), one point at a time, so you meet each one on its own and choose it.

| | Warrior | Paladin | Mage |
|---|---|---|---|
| Starter | **Heavy Blow**: 30 Rage, 160% weapon hit | **Righteous Strike**: hit, +1 Holy Power | **Frostbolt**: hit + Chill (3 stacks → Frozen) |
| Starter | **Charge**: opener, +20 Rage, 30% stun, first turn only | **Mending Light**: spend all Holy Power, heal per charge | **Fireball**: big magic hit, 25% Burn |
| Finisher | **Bladestorm**: 3 strikes | **Divine Shield**: immune 1 turn + 3 Holy Power | **Arcane Surge**: next 2 spells free, +50% |

**Interrupts and defensives** are tier-I abilities in the tree (so you can have both from level 2–3 if you want them):
Pummel / Rebuke / Counterspell interrupt a wind-up; Shield Wall / Divine Protection / Ice Block are free actions
(they do not use your turn).

### Procs
A proc is a lucky trigger (`classes.json` → `"procs"`) that grants a short buff of kind `proc` (`statuses.json`). While
it is up, the empowered skill's button **glows gold** and the skill is free, stronger, off cooldown or freed from
its requirement, depending on the proc. The buff lasts 2 turns and is consumed on use.
Triggers: `hit` (one of your skills dealt direct damage; filter with `from` skill ids, `tags`, `exclude`), `block`, `deflect`.
`chance` per trigger; `crit_chance` replaces it when the hit was critical. Talents can add chance with `proc_chance`.

| Class | Proc (level) | Trigger | Effect |
|---|---|---|---|
| Warrior | **Revenge** (1) | You block a hit | Next Heavy Blow free, +40% damage |
| Warrior | **Sudden Death** (6) | Your attacks hit, 10% | Execute usable at any HP, free |
| Paladin | **Divine Purpose** (1) | Righteous Strike hits, 20% | Next Mending Light needs no Holy Power, heals as if 3 |
| Paladin | **Grand Crusader** (3) | You block or deflect | Judgment off cooldown and free |
| Mage | **Brain Freeze** (1) | Frostbolt hits, 25% | Next Fireball free, +40% damage |
| Mage | **Heating Up** (4) | Fireball hits, 15% (always on a crit) | Fire Blast off cooldown and free |
| Mage | **Clearcasting** (8) | Your spells hit, 12% | Arcane Missiles off cooldown and free |

### Specialisations (from level 5)
After Two-Knife Jörg, the quest **The Second Piece** (Benet, level 5) offers three pieces of kit for your class; the
one you take is your **specialisation** (`data/specs.json`, written by `tools/build_specs.py`; the full list and the
design are in [ROADMAP.md](ROADMAP.md)).

| Class | Specs (kit piece) |
|---|---|
| Warrior | **Shieldwall** (round shield), **Berserker** (bearded axe, two-handed; blood and lifesteal), **Hunter**, one of two paths: **Longbow** (hunting bow, two-handed) or **Hirschfänger** (hunting hanger, nimble melee) |
| Paladin | **Donar's Hammer** (warhammer, two-handed), **Hospitaller** (Saint Wendel's reliquary, trinket), **Sun-priest** (Sunna's censer) |
| Mage | **Root-witch** (mandrake root; hexes, drains and moon), **Hearthfire** (ember brazier), **Holle's Frost** (Frau Holle's snow-glass) |

- **What a spec gives**: its kit piece (equipped at once; only that spec can wear it), the **signature ability** at
  once, and a **mastery** passive worth `value + per_level × (level − 5)`. The spec's second ability and its
  **capstone** are no longer automatic (0.25): they are options in the level-8 and level-10 rows, against passives,
  so taking them is a choice.
- **Spec rows**: at levels 6, 8 and 10 pick one of three options (free, and changeable any time out of combat; the
  Character screen (T) shows them as a strip of icons under the class tree, the Journal's Talents tab as cards).
  Options are modifiers, and some teach a skill.
- **New engine pieces**: modifiers `block_strength, low_hp_damage, low_hp_heal, opening_damage_pct, initiative,
  dot_pct, dot_turns, crit_damage, shatter_pct, lifesteal`; effect fields `when` ({self_hp_below | self_hp_at_least}),
  `self_damage`, `unblockable`, `always_crit`, `crit_bonus`, `crit_if_target_status` (one or a list), `bonus_vs`
  ({statuses, pct}); status kinds `reflect` and `crit_mod`, and a `lifesteal` field on statuses. Two-handed weapons
  (`two_handed`) take the off-hand slot too. Skills can carry `ai` hints (`hp_below`, `hp_above`, `self_missing`,
  `target_missing`, `self_debuffed`) that the AutoPilot (balance simulator) follows.
- **Spec paths (0.30)**: a spec can have more than one path (`paths` in specs.json). Each path is its own kit piece
  and overrides the spec's kit, signature, mastery, charges and rows; the key is `spec:path` (`hunter:blade`), the
  default path is the bare id (`hunter` is the Longbow). `GameDB.get_spec_variant(key)`, `specs_for(class)` lists each
  path as an entry, `CharacterData.spec_path` (save version 11).
- **More engine pieces (0.30)**: modifiers `overheal_shield, dot_drain, evade, charges_on_hit, charges_on_crit`;
  effect fields `pierce` (0..1 of armour / ward ignored), `per_dot_pct` (+pct per distinct DoT on the target),
  heal `recent_taken_pct`; spec `charges` (the Hirschfänger's Spoor, spent by `per_charge` finishers); a `dodge`
  battle event. AI hints `recent_taken_above`, `charges_at_least`, `target_dots_at_least`.

## 6. Talents
The tree is where you **build your hero's identity** (0.25). Each point is a decision you can read in full.
- **1 talent point per level from level 2**: 9 points by level 10, against about 25 ranks per tree, so you
  fill perhaps a third of it.
- **Three themes per class**, shown as three columns: Warrior **Bulwark** (block, brace, outlast) / **Bloodletter**
  (bleeds, Rage, Execute) / **Warlord** (shouts, interrupts, Momentum); Paladin **Crusader** / **Justicar** /
  **Lightbearer**; Mage **Frost** / **Fire** / **Arcane**. Your top themes name you on the Character screen: "Your
  path: Bloodletter", or "Bulwark-Warlord" when two are close.
- **Two kinds of node**: an **ability** (gold corner) whose first rank teaches the skill and later ranks upgrade it,
  and a **passive** whose ranks add modifiers. Every node says what it does, **why you would take it** (when it helps,
  what it pairs with) and exactly what each rank adds, with the skill's numbers.
- **Tiers** I / II / III open after **0 / 3 / 6 points** spent in the tree; a few nodes need another first.
- Old saves (before save version 10) get their talent points back to spend in the new trees.
- Data: `data/talents.json`, written by `tools/build_talents.py` (nodes with `kind`, `skill`, `desc`, `why`,
  `ranks[{text, mods}]`, `theme`, `tier`, `requires`).
- **Spec tree** (V2): opens at level 10; points from then on can go into either tree. By level 30 there are 29 points, fewer than
  needed to fill both trees, so the player has to choose.
- Respec is **free** in V1.

Modifier types (`talents.json` → `CharacterData.talent_mods()` → engine):
`stat_flat, stat_pct, crit, block, deflect, rage_on_hit, resource_max, resource_regen, momentum_pct, potion_pct,
skill_damage_pct, skill_heal_pct, skill_cost, skill_cooldown, skill_status_chance, damage_kind_pct, proc_chance`.

**Saved builds (0.43)**: each hero has **three build slots** (`CharacterData.saved_builds`, save version 15; UI in the
Journal's Talents tab and the Character Sheet). A slot stores an editable `name` (defaulting to `identity()`), `talents`,
`spec_picks`, `stat_alloc` and `equipped` gear ids — never the specialisation itself, level, credits, quests or bag
contents. Loading is free out of battle, dungeon runs and duels, and is validated all-or-nothing against the current
talent tree, level, points available and specialisation (points gained since saving stay unspent; incompatible builds
explain why in plain words and change nothing). Owned, allowed gear is equipped safely without losing or duplicating
items (including two-handed swaps and full bags), while missing pieces are listed and the current piece in that slot
stays. Current HP and Mana are clamped to the new maximum and never refilled. Committed talent trees (`paid_trees`) are
tracked so swapping saved builds is free without bypassing `talent_reset_cost()` for manual respecs.

## 7. Equipment
Slots: **Main Hand** (powers Strike and weapon skills), **Off Hand** (shield = armor/block and enables shield skills;
tome = Intellect/Mana), **Armor** (plate: Warrior/Paladin; cloth: Mage; some drops wearable by all), **Trinket**.
Items have a level requirement, allowed classes, base numbers (damage + scaling stat, armor, ward), stat bonuses and a rarity
(common / rare / epic).

**Looting** (0.25): after a won fight the enemy glints and a **✦ Loot** button opens what it left: a few coins and
sometimes a piece of gear (30% of fights, 75% of bosses; shop gear your class can use, up to three levels below the
enemy, mostly common). **Take** one row or **Take all**. Everything goes **into the bag, never onto the hero**, and is
marked **NEW** there (with how it compares to what you wear); the Journal button gets a gold dot until you look.
Anything you leave is gathered up when you press Continue, so nothing is lost. Battle credits now arrive this way.

**Loot with bonus stats** (`scripts/core/loot.gd`, 0.24): a rare or epic that drops in battle (or sits among a shop's
specials) comes with **bonus stats**: one (30% of the time two) on a rare, two on an epic, each with a name suffix
(*of the Rook* Strength, *of the King* Constitution, *of the Bishop* Intellect, *of the Knight* Agility, *of the Falcon* crit, *of the
Oak* health, *of the Wall* block on shields, *of the Spring* mana regeneration). Amounts grow with item level (core
stats 1 at level 1 to 3 at level 7; health 6 + 3 per level). Each rolled item is an instance `<base>#<hex>` saved on
the character (`rolled`) and registered in the item table under that id; quest rewards stay fixed.

**Effect epics**: epics carry `mods` (the talent modifier types) and an `effect` line. The Warden's three weapons
(Heartseeker +30% crit damage; Lightwell lifesteal and stronger heals when hurt; Gravefire stronger, longer damage over
time), the **Gull Feather** trinket (act first, +40% on your first hit; Udo, 360 credits), the **Lindworm Scale**
shield (blocked hits softened a further 15%; Hiltrud), **Nixie's Mirror** (mage off-hand; Cinder Magus) and the
**Wrecker-King's Coat** (up to +30% damage as your health falls; Rod the troll).

**Weapon-granted skills (0.43)**: rare and epic weapons may carry `"skill": "<id>"` in `data/items.json` (common and
uncommon weapons carry none). While equipped (including rolled `<base>#<hex>` instances), the skill appears once in
`known_skills()` and on the combat action bar with no talent required; unequipping removes it. All twelve rare/epic
weapons grant tactical sidegrades (3–5 turn cooldowns, costs compatible with every class/spec allowed to wield them):
*Strandrecht* (`bandit_cutlass`), *Sturmglocke* (`captains_mace`, bonus damage and Dazzle on `when.target_casting`),
*Eisenborke* (`ironbark_blade`), *Aschenzoll* (`acolyte_wand`), *Glutzeichen* (`magus_staff`), *Totenstreich*
(`wardens_greatblade`), *Bannstrahl* (`wardens_lightbringer`), *Grabeshauch* (`wardens_staff`), *Schachgebot*
(`damenstab`), *Donnerbolzen* (`storm_crossbow`), *Hetzpfeil* (`wild_hunt_bow`) and *Sumpflicht* (`irrlicht_wand`).
Item summaries in the bag, shop, loot window and equipment screen show `Grants: <name> — <desc>` once while comparisons
show `+ Grants: <name>`, the Abilities tab marks them `Weapon` (`From <item>`), and the action bar scales square buttons
to fit the 19-button worst case at 1280×720 with 20 hotkeys (`1–0, -, =, Q, W, E, R, A, S, D, F`).

**Humble beginnings.** A new game starts as a classless **Wanderer** in homespun clothes (a linen shirt, leather
britches and boots) with a Knotted Club: Strike, Defend, **Bash** (150% weapon damage, interrupts, 25% stun), **Catch
Your Breath** (a small heal, level 2), paid for with **Grit**,
which builds as you trade blows. The Wanderer clears the Abbey cellar and garden, takes Benedikt's letter to Reeve Gerlinde
(who hands over a watchman's gambeson) and beats the Tunnel-boss of Goldberg. Then *A Path of Your Own* (Prior
Benedikt) opens the Abbey's old armoury: the **Warrior's sword**, the **Paladin's shield** (kept beside the club) or the
**Mage's staff** (Mage), together with an **Adventurer's Cloak** (no plate yet: its pockets allow one more
potion per fight). The class's skills for your level unlock, talents open with
every point banked so far, and all attribute points come back to spend again. Below the lighthouse in *Lights on the
Rocks*, the lookout's stolen goods give the second piece (a shield, a squire's mace or a tome). Kit handed to you goes
straight on. A class made directly (tests, the simulator) starts as if it had just chosen.

**Figures:** characters are cutout rigs of SVG parts (`scripts/ui/art_figure.gd`, parts from `tools/make_art.py`, see
docs/ART.md): thighs, shins, boots, torso, tabard, cape, head, hair, headgear, upper arms, forearms, hands, pauldron, a
weapon and an off-hand, each with its own joint, so attacks swing the arm and gear is visible. The look comes from
gear (`CharacterData.doll_appearance()`): armor type and color, a helm chosen by armor type, the weapon shape (sword, mace, club,
dagger, scythe, staff, wand, and the wooden training sword and branch), the off-hand (shield, tome, dagger), plus skin and hair picked at character creation.
Parts are recoloured per character (skin, hair, armour, trim, weapon and off-hand colours). Humanoid enemies give an
`appearance` block in `enemies.json` and use the same rig; creatures name a `rig` (wolf, jackal, bear, golem, warden,
burrowkin, scarecrow) and are recoloured from their `color`. The overworld shows creatures with the same figures.

### The ranged slot (0.34)
A fifth slot beside main hand, off hand, armour and trinket. A ranged weapon gives a second basic attack, **Shot**
(hotkey 2, right after Strike): weapon damage + 0.6 × the weapon's stat.

| Type | Stat | Kind | Who | Examples |
|---|---|---|---|---|
| Sling | Agility | physical | everyone (every hero starts with one; a Mage with a hazel wand) | Shepherd's Sling, Copper-weighted Sling |
| Bow | Agility (witch-bow: Intellect) | physical | Warrior; the Root-witch | Hunting Shortbow, Yew Witch-bow, Bow of the Wild Hunt |
| Crossbow | Agility | physical | Warrior, Paladin | Light / Red Lantern / Storm Crossbow |
| Thrown | Strength | physical | Warrior, Paladin | Throwing Axes, Ash Javelins |
| Wand | Intellect | magic | Mage | Hazel / Rowan / Irrlicht Wand |

- **Three shots per fight** (+1 at Agility 15, +1 for the Hunter, +1 on some epics). The first is an **opening volley**
  (+25%; the Hunter +50%, the Bow of the Wild Hunt +50% more).
- Shots are never thrown back by thorns or spiked shields, and they hit **flying** foes (bats) in full, where melee
  attacks deal half. Spells hit flyers in full too.
- Some ranged weapons leave a status with each shot (`on_shot`): the witch-bow a Hex, the Wild Hunt bow bleeding, the
  Irrlicht Wand a burn.
- Old saves get a sling (a Mage a hazel wand) when loaded (save version 12).

## 8. Enemies and AI
Enemies are fighters built from `enemies.json` with the same stat system as players. The AI is an **ordered rule list**
(`{"use": skill, "if": [conditions]}`), with **best expected damage** as the fallback.
**Level scaling:** a story step can fight an enemy at a level other than its base level. Each level up adds +12% HP and
+8% stats, weapon damage and armor; XP and credits rise 25% per level. **Weaknesses** (`weak_to`, e.g. holy +25% vs the
undead) multiply damage of that kind after mitigation.
Conditions: `self_hp_below/above, target_hp_below, target_has/lacks_status, self_has/lacks_status, chance,
target_casting, self_resource_above, turn_at_least`.
**Phases:** at an HP threshold a boss gains skills, gets new AI rules and announces it in a line of story text.

**Intent.** At the start of a battle, and at the end of each of its turns, an enemy picks its next move with the same
rules (looking one turn ahead: cooldowns one tick lower, one turn of regen) and announces it. The nameplate shows
"Next: Pick Slam ~42 dmg", flagged **HEAVY** at 20% or more of your max HP, or "(heal)", "(self buff)", "(winds up first)".
On its turn it uses that move if it still can; an interrupt or silence makes it plan again. `test_intent_is_always_usable_when_the_turn_comes`
plays every enemy against every class to check that intents are honest.

**Feel.** Every battle event has a sound (`scripts/ui/sfx.gd` plays `assets/sfx/*.wav`, made from scratch by
`tools/make_sounds.py`). Crits shake the screen and add a short hit-stop; big hits, interrupts, boss phases and landing
Stunned or Frozen shake it too. Stunned fighters slump and sway under circling stars while Frozen fighters stop still in
ice with frost at their feet; nameplates show a turns-left badge and `"Stunned/Frozen: loses its turn"`, and a lost turn
holds a 0.8s banner beat (`"<Name> is stunned and loses the turn!"`) for hero and foe alike. Misses swing or fly past
the target with a light whoosh and `"Miss"`, and hit chance is shown on skill tooltips and the foe's nameplate below 95%.

**Difficulty** (0.28, `scripts/core/difficulty.gd`), chosen when you make a hero and shown on the title screen:
| | Enemy health | Enemy damage | AI | Death |
|---|---|---|---|---|
| **Story** | ×0.8 | ×0.75 | plain rules; 30% of turns a random move | lose and Retry |
| **Normal** (default; old saves) | ×1.1 | ×1.5 | smart | lose and Retry |
| **Hardcore** | ×1.1 | ×1.5 | smart | **permanent** |

The *smart* AI (`EnemyAI.smart_choice`, before the rule list): takes a kill when one of its moves would finish you;
waits out a wall (immunity, a 35%+ damage cut, or a shield worth 15% of your health) with a move that deals no damage
instead of hitting into it; and starts a wind-up more often when your interrupt is on cooldown. Story and Normal can
be switched in the pause menu; Hardcore cannot. **Hardcore:** a lost fight ends the hero (`CharacterData.fallen`: who,
where, when, at what level). Fleeing is not a death. The slot stays on the title screen as a memorial (greyed, †, *Lay to
rest* to delete), and Continue skips it. No revival yet (see ROADMAP).

Balance sim on Normal (20 runs per fight, drop gear): Warrior and Mage win 95–100% of ordinary fights and 60–90% of the
bosses (Dire Bear, Stone Golem, Grave Warden); Paladin still wins all of them with about half its health left, and needs
its own pass. On Story every class wins every fight.

**Playtest mode** (F9 on the title screen; for testing, not the story; `scripts/core/playtest.gd`,
`scripts/ui/playtest_panel.gd`): build a hero of any class, level 1–10, specialisation, gear (starting clothes, the
story's gear for that level, or the best in the shops), talents (spent automatically or left to you) and difficulty.
**Explore** with it (F9 in the world: heal, +500 credits, level ±1, travel to any screen, back), or fight any enemy at
any level in the **arena**: *Fight* is one real battle, then a report (result, rounds, health left, potions, damage by
ability); *Sim ×20* plays twenty fights with the AutoPilot. The test hero is saved in `playtest.json`, never in a
character slot, and never stays fallen.

### Dungeons and packs (0.34)
A dungeon (`data/dungeons.json`) is a chain of rooms fought back to back. Health, mana and potions carry over, with a
**breather** (+30% health and mana) between rooms; climbing out ends the run, and it starts again from the top.
Rooms hold packs: every foe after the first is a **minion** (60% HP, 75% damage). In a pack you choose your target
(click a foe or its nameplate, or Tab); interrupts always go to whoever is winding up. The first clear pays a reward.

**The Deep Goldberg** (Old Hartmut at the Deep Vein; level 6+, tuned for 7): the Flooded Drift (two diggers), the
Bat Roost (three Pit Bats, flying), the Ore-cart Line (a golem and a digger), the Golden Throne (the Golden God and a
bodyguard). The King is a boss with Cave-In and an **enrage timer**: from round 15 he is Frenzied (+50% damage).
Simulated on Normal with story gear, every spec clears it (`tests/sim_dungeon.gd`): from about 55% (Berserker) to 100%
(Shieldwall, Hospitaller, Sun-priest, Root-witch).

## 9. Progression and economy
- XP to next level = `60 × L + 20 × L²`. XP from enemies far below your level is reduced, down to a minimum of 25%.
- **Each level:** +3 stat points (free respec), +1 talent point (new abilities come from the tree), class growth.
- **Rewards:** quest rewards (XP, credits, items) give most of the XP; battles add XP, credits and loot (per-enemy drop
  table, filtered by class). Doing every quest keeps you at the recommended level; the critical path alone leaves you about one
  level under for the last fights of each zone.
- **Roaming foes:** each map has visible enemies that wander near home and chase you when you come close. Beaten ones stay
  gone until you leave the map and come back, so they are the way to pick up extra XP, credits and loot.
- **Credits and shops** (0.24): credits buy gear and potions in Mühlbach. **Hiltrud's Forge** (by the town gate:
  weapons, shields, plate) and **Udo's Wares** (market square: potions at 12, staves, tomes, robes, charms, the Gull
  Feather). Stock: the shop's items (`"shop"` in `items.json`) your class can use, up to two levels ahead, plus **two
  specials** with bonus stats, new after every finished quest. **Prices**: rarity value (common 6, rare 14, epic 45) ×
  (level + 3), +30% per bonus stat; shops buy at 30%. Each row compares the item with what you wear.
- **Haggling in German**: once per item per restock, *Zu teuer!* The keeper offers 15% off, saying the price in
  German words (*Für dich: dreiundachtzig*), and you pick the number you heard from four: the right one, its digits
  swapped (German says units first, so *dreiundachtzig* is 83, not 38), and ten either way. Right: the lower price
  holds until the next restock. Wrong: no more haggling over it until then. **No premium currency, ever.**
- V1 level cap is **10**; the final cap is **30**.

## 10. Story
All story content is in `data/story.json`: speakers (name, color) and chapters → zones → quests → steps.
- **Step types:** `dialogue` (lines from speakers), `battle` (enemy + level), `choice` (options that set flags, give credits and
  have follow-up lines), `reward` (XP, credits, items, `class_items` per class, optional flag). A dialogue line can carry `if_class` (a list of
  classes) or `if_flag` / `unless_flag`. A choice option can carry `set_class` (the armoury).
- **Unlocking:** `requires` (all of these quests done) or `requires_any` (at least one). Branches are two quests that share
  a prerequisite and both unlock the next quest; you can do either or both.
- **Flags:** choices and rewards set flags; any line can have `if_flag` / `unless_flag`, so later dialogue remembers what you did.
  `{name}` and `{class}` in a line are filled in.
- **In the world:** see section 12. Each step is played where it happens: the quest giver's dialogue when you talk to them,
  a battle at its spot on the map, and the dialogue, choice and reward after a battle as soon as you are back on the map.
  The Journal's Quests tab is the quest log (status, giver, level, and what to do next).

### Chapter 1: Lights on the Rocks (levels 1–10)
An original story in a classic "first zone" shape: a quiet abbey and a harbour town, small vermin, bandits, then
something darker underneath. The villains are the Red Lanterns, wreckers who hang red lanterns on the rocks off
Möwenspitz so ships steer onto them, and behind them the Ashen Choir (the teaser for Chapter 2).

**Names.** The cast and places take their names from German and Norse folklore: Saint Wendel's Abbey, the harbour
town of Mühlbach, the Goldberg gold mine (Kupferberg, a copper mine, until 0.51) and its kobolds (the mine spirits of German folklore), the farms of
Dornfeld, the oaks of the Eichwald, the Möwenspitz lighthouse, the Tatzelwurm inn, the Irrlicht (a will-o'-the-wisp,
who lights the false lamps), a draugr in the Hold, and Rod, a troll who took over Old Bruin's den (a bear until 0.51). Only names in text change; ids in the data
stay as they were (`benet`, `q_copper`, `burrowkin_digger`, ...).

**Saint Wendel's and Mühlbach (L1–4).** You start at Saint Wendel's Abbey on the cliffs above Mühlbach.
1. *Something in the Cellar* (Prior Benedikt): a kobold drinking the lamp oil, wearing red glass beads. 2. *Wolves at the
Wall* (Sister Walburga): wolves through a kobold tunnel under the garden wall. 3. *A Letter for the Reeve*: Reeve Gerlinde
Brandt in the market square; three ships wrecked off Möwenspitz. 4. *Goldberg*: the kobold Tunnel-boss in the mine,
hoarding oil and red lantern panes. 4b. *A Path of Your Own* (Prior Benedikt): back at the Abbey, the Wanderer chooses a
class in the old armoury. 5. *Lights on the Rocks* (Harbourmaster Ubbo): the lighthouse is dark and its keeper
missing; a Red Lantern lookout below it.

**Dornfeld and Eichwald (L4–6).** 6. **Branch A**: *The Stolen Grain* (Ortwin Acker): a Red Lantern and their
captain robbing Acker Farm (reward: the captain's mace). **Branch B**: *Bounty: Two-Knife Jörg* (Sergeant Hagen): **choose**
to bring him in alive or collect the bounty. 7. *Two Farms, One Fence* (Hedwig Eschbach, needs either branch): jackals in the
pumpkins, then **choose**: talk Ortwin round, or help Liesl and Ruprecht elope to Mühlbach (they then live in the market
square). 8. *Things in the Straw*: walking scarecrows with grey ash inside (weak to holy). 9. *Hungry Men* (Edda Moor):
a starving gleaner turned robber; **choose** to let him go or hand him to the Reeve.

**The Wild Coast (L7–9).** 10. *The Wreckers' Camp*: break up the Red Lantern camp; a chart of the false lights and the
Hold under Möwenspitz. 11. *A Troll Named Rod* (optional: the troll in Old Bruin's den, rewards Rod's Tooth). 12. *The Keeper in the Cave*: a
sea-worn stone guardian and a Choir initiate; free Keeper Knut, who relights the lamp. 13. *The Irrlicht*: Captain
Ranna Venn's Hold; the Irrlicht (the Cinder Magus), then the Draugr the Choir woke from a wreck; **choose** to
hand Venn to the Reeve or let her sail away. End of Chapter 1.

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
EnemyDef     { name, level, shape, color, appearance?{}, weak_to?{}, hp, stats…, weapon{}, resource{}, skills[], ai[],
               phases[], xp, credits, loot[] }
QuestDef     { id, name, giver, level, summary, requires[], requires_any[], branch?, steps[] }
StepDef      dialogue{lines[{speaker,text,if_flag?,unless_flag?}]} | battle{enemy,level,intro} |
             choice{prompt,options[{text,set_flag?,set_class?,credits?,lines[]}]} | reward{xp,credits,items[],class_items{class:[]}?,set_flag?}
Character    { name, class_id, level, xp, credits, stat_alloc{}, talents{}, equipped{}, inventory{}, victories{},
               quest_steps{}, quests_done[], flags{}, appearance{skin,hair} }
Fighter      runtime battle copy: hp, resource, charges, momentum, statuses[], cooldowns{}, casting{}
```

## 12. The world and the look
**Look.** Style B, Oil Painting (docs/ART.md): painted SVG scenes and figures, parchment panels, iron-and-gilt bars,
Cinzel for titles and Alegreya for text, and a paper-grain overlay on every screen.

**Exploring.** Side-on painted screens, like the towns of classic browser duel games: each screen is one painting
(1280 x 900, `art/scenes/`, painted by `tools/make_scenes.py`) with a floor band the characters walk on, nearer ones
drawn a little bigger. Click to walk; click someone to walk over and talk; click a foe to walk over and fight; walk off a
side edge or click a labelled door, track or stair to change screens. Nineteen screens in six areas, laid out in
`data/maps.json`:

| Area | Screens | What happens there |
|---|---|---|
| Saint Wendel's Abbey | Abbey Garden, Saint Wendel's Abbey (the yard, where you start), Abbey Cellar | Prior Benedikt, Sister Walburga (heals), the first kobold |
| Mühlbach | Mühlbach Gate, Market Square, Mühlbach Quay, The Tatzelwurm (inn) | Sergeant Hagen, Reeve Gerlinde, Harbourmaster Ubbo, Kuno the innkeeper (rest) |
| Goldberg | Goldberg (the mine mouth), the Gallery, the Deep Vein | Roaming wolves and kobolds; the Tunnel-boss |
| Dornfeld | Dornfeld Lane, Acker Farm, Eschbach Orchard | Ortwin Acker, Hedwig Eschbach, Liesl and Ruprecht; jackals and scarecrows |
| Eichwald | Eichwald, The Wreckers' Camp, Old Bruin's Den | Jörg, the gleaner, the camp, Rod the troll |
| Möwenspitz | Möwenspitz (the lighthouse), The Sea Cave, The Wreckers' Hold | The lookout, Keeper Knut, Captain Venn |

- **A screen** (`data/maps.json`): `name`, `area`, story `zone`, `grid` (its cell on the map), `floor` [x0, y0, x1, y1],
  `exits` (`left` / `right` edges, or a `door` rectangle; `requires` quests and a `locked` line; `arrive` is filled in by
  the builder from the way back), `npcs` (`speaker` or a bystander `name`, `at`, `facing`, `look`, `chatter`, `heals`,
  `requires` / `unless` / `if_flag`), and roaming `foes` (`enemy`, `level`, `at`, `wander`, `respawn` seconds).
- **People** can depend on the story: Keeper Knut is back at his lighthouse once freed; Liesl and Ruprecht live in the
  market square if they eloped.
- **Story routing:** each quest step has an owner. Dialogue step 0 belongs to the quest giver; a step can name another
  `npc`, or `"@spot"` (it plays when you confront the next battle's foe). Battle steps have `map` (the screen), `at`
  (where the foe stands) and `where` (for the objective text), and are fought on that screen's own painting. Steps after
  a battle play on their own when you are back.
- **Markers:** gold **!** for a new quest, silver **?** to continue one, crossed swords over the foe of a story battle,
  and a small gilt-and-iron diamond **!** crest beside the name label (and battle nameplate, with goal count on hover) of
  any roaming or rare foe that counts toward an unfinished active kill or collect goal on that screen.
  Everyone has a name label under their feet; roaming foes show theirs in red with their level.
- **Health and mana** carry over between fights and come back from empty to full in about a minute out of combat; the
  healer and the inn refill them at once. Losing leaves you at a quarter of your health; Retry restarts the fight from
  where it began. Rage always starts empty. Beaten roaming foes come back after their `respawn` time.
- **The bar** along the bottom: your portrait (your own figure), level badge, name, health, mana and experience, the
  screen's name, the current objective, credits and potions, and round buttons for Character (`T`, with a gold dot when
  there are points to spend), **Rast** (`R`, a campfire, only while you are hurt), Journal (`J`, a gold dot for new
  items), Map (`M`) and Menu (`Esc`).
- **Rast** (0.25): rest over German words instead of waiting. Five questions like the Übung; each right answer restores
  15% of health and mana, 5% more for every right answer before it in a row (five in a row is a full rest); a wrong
  answer restores **nothing** and ends the streak. Health does not recover on its own while you sit, so all wrong
  means no rest. Works for a new hero too (it starts from the commonest A1 words).
- **Battles** use the painting of the screen the fight is on (or, for older content, one of the seven battle backdrops,
  see docs/ART.md). After a battle, **Continue** takes you back to where you stood.
- **The Journal** (`J`) replaces the old camp screen: Quests, Character, Talents, Equipment and Abilities. In battle the
  **Spellbook** (`K`) shows your abilities and talents read-only.
- **Character & talents** (`T`): stats on the left (with gear bonuses in green and + buttons for attribute points), the
  character large in the centre, the talent tree on the right as icon nodes in tiers with connecting lines and rank
  badges ("2/3", "MAX"). Editable on the map, view only in battle (the battle waits while it is open).
- **Map** (`M`): screens as cards on a grid, coloured by area and joined where you can walk between them. Since 0.25 it
  shows **only what you know**: screens you have visited, screens next to where you stand (a dashed card, "?
  unexplored"), and places people tell you about (talk to the gate guard, the fishwife or the old sailor, and "New on
  your map" lists what they mentioned), plus the places of quests you have taken. Icons, with a legend: **!** a quest
  to pick up, **?** (gold) where to hand one in, **?** (grey) where it will be handed in once done, a **sword** badge for a
  story fight, a **paw print** for roaming foes (this replaces the old red ✕), and a marker for where you are.
- **Battle screen:** nameplates in the top corners (level badge, health, resource, statuses; the enemy's next move),
  the round number and whose turn it is between them, fighters at about twice the paper doll's size, then a description
  strip and the action bar: the chronicle (combat log) on the left, the basic attack as one big button, the other actions
  in two rows of squares (hotkey, cost or cooldown, name), menu buttons on the right and the Momentum bar along the
  bottom.

## 13. Learning German as you play
The game can work like a graded reader: German words, then whole lines, come into the English text a little at a time.
- **Settings** (new game screen, the pause menu, and the Journal's Words tab): **German** off, Beginner (A0), **A1**
  (the default), A2 or B1: the German the player already knows. **Pace**: gentle, normal or quick. **Help**: more
  (English after a new word for its first three sightings, English under German lines) or less (once, then on hover).
- **Data**: `data/german.json`, written by `tools/build_german.py`. *Words* are English words or phrases (regex) with
  their German, gender, CEFR level and `at` (quests done when they start to appear). *Lines* are whole lines of
  dialogue in German, matched by their exact English. *UI* translates a few buttons (Weiter, Kämpfen!).
- **When something shows** (`scripts/core/deutsch.gd`): at or below your level, from the start. Above it, once
  quests done × pace reaches `at`, plus two quests per extra level. So an A1 player sees A1 words at once, A2 words as
  the story reaches them and B1 words a little later; whole lines follow the same rule.
- **How it reads**: the English sentence keeps its grammar and the German noun drops in with its capital ("the
  Keller"), with phrases taking priority ("lamp oil" is "Lampenöl", "on the wood road" "on the Waldweg"). Hovering
  a word shows "der Keller = cellar" and, for plurals, the singular. Words for the hero follow the hero's build: Wächter or Wächterin, Krieger or Kriegerin,
  and German lines can carry `{male|female}` choices. Possessives ("wolf's"), names and the stat names stay English.
- **Word status, like a subtitle reader** (inspired by language-learning browser extensions): every German word is
  coloured by how well the player knows it: **known green, learning orange, new purple**. A word **starts by how
  common it is** in German: each word has its rank in a 50,000-word frequency list of German subtitles (`freq`). The
  starting level sets the bands: Beginner knows the 50 most common words and is learning the next 150; A1 500 and
  1,000 more; A2 1,500 and 1,500 more; B1 3,000 and 3,000 more. Words outside the list (Lampenöl, place names)
  start new. From there, a new word turns learning after 3 sightings (the English follows it until then) and any
  word turns known after 12.
- **Looking words up**: **click** any German word for its card: the word with its article, its gender (in the
  gender colour), its pronunciation in IPA with a **Hear it** button, the English, how common it is ("common: #1,673"), its CEFR level and how often it was met, and
  Known / Learning / New buttons. **Right-click** a word to cycle its colour, green → orange → purple → green. A
  colour set by hand always wins and is saved. The **Colours** setting switches the text to gender colours (der
  blue, die red, das green, plural brown).
- **Pronunciation and frequency data** (`tools/german_lookup.json`, filled by `tools/build_german.py` for new words):
  frequency ranks from FrequencyWords by Hermit Dave (German subtitles, 2018; content CC BY-SA 4.0); IPA from
  espeak-ng, put into dictionary style (stress before the syllable, ʁ, ɐ), with hand corrections in `IPA_FIX` where
  espeak-ng gets compounds and loanwords wrong.
- **Whole German lines, word by word**: `german.json`'s *lexicon* holds every other word that appears in the lines
  (about 300, with their forms: "bin, bist, ist, sind, sei, war" all count as *sein*, to be), so each word of a line
  has its colour, hint and card. Names stay plain ink. The builder checks that every word of every line is covered.
- **Where**: dialogue, battle intros, choices, quest names and summaries, the objective in the HUD, screen names and
  exit signs. The Journal's **Words** tab lists every word met, with its article, meaning and how often it was seen,
  counts known / learning / new, filters by status, and opens the same card on click.
- **In battle** (0.23): skill, enemy and condition names have **one German name** each, used everywhere they appear
  (action bar, Spellbook, the Journal, nameplates, the enemy's next move, map foes, battle intros): "Heavy Blow" is
  always *Wuchtschlag*. They are case-sensitive words in `german.json` (`cs`), so ordinary English ("a heavy blow")
  is left alone. Each name arrives at its CEFR level like any word. The **battle log** is woven and clickable too
  ("Runde 3", "trifft", "Schaden", "kritisch", "geblockt"), and counts each word **once per fight**, so a long fight
  does not flood the counts. Buttons and labels follow (Du bist dran, Als Nächstes, Fliehen, Sieg, Weiter). Skill
  tooltips show the German name with the English after it.
- **The voice** (0.25): **Hear it** used to ask the computer for "a German voice" and on many Macs got an English one
  reading German. Now the game ships its own **German recordings** (`assets/voice/de.ogg` and `de.json`, about 1,100
  clips: every word with its article and forms, and the pieces numbers are built from, so prices are spoken too), made
  by `tools/make_voice.py` with espeak-ng's German voice. Settings → Sound → **Voice** can switch to *This computer's
  voice*; it then only ever picks a voice whose language is German (preferring de-DE and enhanced voices), and says
  how to install one on a Mac (System Settings → Accessibility → Spoken Content → System Voice → Manage Voices →
  German, e.g. Anna). Code: `scripts/ui/speech.gd`.
- **Übung (practice)**: a five-question quiz: a German word with its article (in its colour, with IPA and Hear it)
  and four English meanings. It draws first on the words of the last fight (the victory screen's **Übung: words from
  this fight**), otherwise on words still being learned, fewest sightings first (the Words tab's **Übung** button).
  A right answer counts as three sightings; a miss sends the word back to learning (a common word that started known
  is marked learning). Colours set by hand are never changed. Logic in `Deutsch.practice_round` / `practice_answer`,
  the panel in `scripts/ui/uebung.gd`.

## 14. Character creation
Name, build (masculine or feminine face), hairstyle (short, cropped, long, ponytail, braid, two braids, bun, curly),
hair colour (10), beard (none, stubble, short, full, moustache) and skin (7), with a live preview. The townsfolk use the
same options (the `look` of each NPC in `data/maps.json`). The figure parts are `head` / `head_f`, `hair_<style>` over the
head, `hair_back_<style>` behind the body (a `hair_back` joint) and `beard_<style>` (a `beard` joint).

## 15. Music and sound
- **Sound effects**: synthesized by `tools/make_sounds.py` into `assets/sfx/*.wav`, played by `Sfx`. Spec skills
  carry a `sound` (set from their icon) so a frost spell sounds like frost.
- **Music and ambience** (`tools/make_music.py` → `assets/music/*.ogg`, played by `scripts/ui/music.gd`): all
  generated, no third-party audio. A small seeded composer writes each tune from a mode and a chord progression
  (melody phrases in an A A' B A form, chord tones on the strong beats), played by additive instruments (harp and lute
  plucks, flute, pads, organ, strings, bells, frame drums). Every loop is rendered **circularly** (notes, reverb tails
  and noise swells wrap round), so it loops without a seam.
- **Tunes**: *title* (A aeolian), *abbey* (D dorian, organ), *town* (G mixolydian, lute and frame drum), *wilds*
  (F lydian, harp and flute), *coast* (A dorian, strings), *mine* (E phrygian drone and bells), *battle* (D harmonic
  minor, 132 bpm) and *boss* (C phrygian, organ, 144 bpm).
- **Ambience**: *surf* (waves and gulls), *wind*, *drips* (caves), *birds*, *hearth* (the inn's fire). Each screen
  picks a tune, an ambience and its loudness (`Music.MAPS`); battles play the battle or boss tune over the place's
  ambience at half loudness. Tunes crossfade between areas and keep playing between screens of the same area.
- **Volumes**: music, ambience and effects sliders on the main menu (Settings) and in the Journal's Settings tab, saved
  in `user://settings.cfg` (not in the hero's save).

## 16. The Duel Hall (Eisenfurt)
Built in 0.29 (`scripts/core/duel_hall.gd`, `scripts/world/duel_hall_panel.gd`, data `data/duel_hall.json`). The design and what is still to come are in [ROADMAP.md](ROADMAP.md).

- **Getting there.** Eisenfurt is two screens (the river quay and the hall), reached by the **barge** from Mühlbach
  quay once *The Irrlicht* is done (the end of Chapter 1, about level 9–10). Two hooks point at it earlier: a
  travelling duellist at the Tatzelwurm inn (from *Things in the Straw*, about level 6) puts both screens on your
  map, and Two-Knife Jörg, if you take him alive, says he once made Springer there.
- **People.** *Hall-Mistress Adelheid* runs the ladder, *Quartermaster Bertram* sells for Marken, and *Falk Treidler*,
  the rival, waits by the ring. Sister Ottilie on the quay heals.
- **The ladder.** Six ranks named after chess pieces: **Bauer** (pawn) → **Springer** (knight) → **Läufer** (bishop) →
  **Turm** (rook) → **Dame** (queen) → **Großmeister** (grandmaster). Each rank has three challengers and a
  rank-holder (the last has only Großmeister Carlsen). Beat **two of the three** challengers, then the holder, to be promoted
  (some matchups are hard counters, e.g. a Frost Mage against a Paladin; the one you skip stays open, and pays its
  first win, after promotion). The
  rank you fight in is your title, "Springer of Eisenfurt", shown on the HUD, the character sheet and the title screen.
- **Duellists** are heroes like you: class, specialisation, a chosen talent pick per spec row, auto-spent talents and
  gear for their rank (`Playtest.build` at your level plus the rank's offset, capped at the level cap). Each has a
  personality on top of the AutoPilot: *aggressive* (rather hits than heals), *turtle* (walls up when hurt), *burst*
  (saves up, then spends), *control* (likes leaving debuffs) or *balanced*. **Duellists do not telegraph**: unlike
  monsters they show no intent and choose when their turn comes. Each says a German line before the bout (coloured
  reader words, clickable, with the English after it) and a line when they win or lose.
  **Großmeister Carlsen studies you and picks his weapon**: a build per
  hero class (`build_for`: a Longbow Hunter against Warriors, a Shieldwall against Paladins, a Frost Mage against
  Mages), chosen with the sim so the last bout is about as hard for everyone.
- **Rank strength.** A rank scales its duellists' health and damage by its *power* (0.85, 0.88, 0.96, 0.97, 1.0, 1.0;
  holders +0.04, Falk +0.03) and makes the lower ranks careless now and then (Bauer 30% of turns, Springer 18%, Läufer
  8%, Turm 3%). Story difficulty softens duellists like monsters; Normal and Hardcore don't add to them. Simulated on
  Normal at level 10 (the AutoPilot playing every spec; 0.30), the hero wins 93–99% of bouts at Bauer, 76–86% at
  Springer, 68–96% at Läufer, 57–78% at Turm, 35–72% at Dame (Paladins lowest: two of its duellists are mages) and
  61–72% against the Großmeister; on Story 85–100% throughout. Any duellist can carry a `build_for` (Carlsen has one per
  class; the Rote Dame one against Paladins). Single matchups still range widely (a Paladin beats Meister Keymer, a Frost Mage, under 10% of the time), which
  is why two of three challengers are enough.
- **The rival.** Falk is never your class (Warrior → a Paladin Falk, Paladin → Mage, Mage → Warrior) and has one bout
  per rank, which opens once you have beaten a challenger of that rank and stays open if you are promoted first. Each
  bout has its own lines: his family's barge, his father, and wanting to be seen.
- **Rules of the ring.** Both sides start at full health and resource with **one potion** from the hall (your own
  potions stay in your bag). A bout costs nothing: no XP, credits, loot or wounds, and your health outside the ring is
  left as it was. **Nobody dies in the hall, Hardcore included.** Lose and you may retry or go back to the hall.
- **Ring tuning.** Hero against hero plays very differently from hero against monster (a mage's magic goes round a
  warrior's armour; a paladin heals through a duel; Shieldwall and Hospitaller turtles never lose), so the hall adds a
  health / damage / healing adjustment by class (`ring_class`) and by specialisation (`ring_spec`), the same for you and
  for duellists. Warriors +30% health and +20% damage, Paladins +5% health, +10% damage and heal 30% less, Mages
  −20% damage, then per spec as health and damage both (0.30: Hearthfire +15%, Donar +19%, Frost +16%, Hunter +5%,
  Hospitaller +3%, Sun-priest +7%, Shieldwall +1%, Hirschfänger −4%, Root-witch −15%, Berserker −25%). Tuned with a
  spec-against-spec sim (30 builds: every spec and path at each of its three
  talent picks) until each specialisation wins about half its bouts. Healing reduction is a general `heal_done_pct`
  modifier. Outside the hall nothing changes.
- **The weekly modifier** changes every Monday (00:00 UTC) by the real date and applies to both sides: *Brandwoche*
  (every hit +20%), *Eisenwoche* (no potions), *Stille Woche* (interrupts one turn sooner), *Blutmond* (10%
  lifesteal), *Glückswoche* (+10% crit), *Flutwoche* (+4 resource a turn).
- **Marken** (duel tokens), earned only by winning bouts: a rank's first wins pay 10/15/20/25/30/60, a holder double,
  Falk his rank's plus 15, a practice rematch 3, and the **first win of each week +20**. Spent with Bertram.
- **The quartermaster** sells health potions (6 Marken) and six **side-grades**, each with a minus as well as a plus,
  gated by rank: *Pawn's Pride* (Bauer: +45 health, −2 Strength, −2 Intellect), *Knight's Fork* (Springer: +6% crit, +3 Agility,
  −20 health), *Bishop's Cross* (Läufer: +6 Constitution, +4 Intellect, −3 Strength), *Rook's Wall* (Turm: a heavy shield, −4 Agility),
  *Queen's Staff* (Dame: a mage epic; *Queen's Gambit*, your first hit +30%; −25 health) and the *Grandmaster's Mantle*
  (Großmeister: an epic cloak, +1 potion pocket; *Zugzwang*, you always act first). One of each.
- **Practice ring.** Rematch anyone you have beaten, Falk included, at any time.
- **State** lives on the character (`duel`: joined, rank, rival bouts done, Marken, wins, losses, last paid week, beaten
  counts) and is saved with it. A bout is `{"kind": "ladder" | "rival" | "practice", "id": duellist}` in
  `Game.duel`; the battle scene builds both fighters with `DuelHall`, and after the result *Back to the hall* reopens
  the ladder.
