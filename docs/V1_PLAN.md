# V1 build plan

**Goal:** a playable 1v1 PvE loop: create a Warrior, Paladin or Mage, fight an encounter ladder, level up, spend stat and
talent points, equip loot, beat the level-9 boss. Runs on macOS, Windows and Linux.

**Tech:** Godot 4.5 (GDScript), GL Compatibility renderer (best for 2D, works on Apple Silicon and Intel Macs).

## Steps
1. **Project skeleton**: `project.godot`, folders, `.gitignore`, docs. ✅
2. **Data files** (`data/*.json`): classes, skills, statuses, items, enemies, talents, encounters. ✅
3. **Data loader** (`GameDB`): loads and caches JSON, with a validation test that checks every reference. ✅
4. **Fighter model**: the runtime battle copy of a character or enemy (stats with status effects applied, resources, cooldowns). ✅
5. **Battle engine**: rounds and turn order, start-of-turn processing, action checks, costs and cooldowns, the damage
   pipeline (crit → block/deflect → mitigation → defend → vulnerable → absorb), heals, statuses, wind-ups and
   interrupts, Momentum, boss phases, victory/defeat. Emits events with log text. ✅
6. **Enemy AI**: rule list plus best-damage fallback. **AutoPilot** for simulated players (balance testing). ✅
7. **Character progression**: stats from class + growth + allocation + gear + talents; XP and levels; talent rules;
   equipment rules; battle rewards and loot. ✅
8. **Save/load**: JSON in `user://` (on macOS: `~/Library/Application Support/Godot/app_userdata/Duel RPG/`). ✅
9. **Tests and balance simulation**: headless unit tests; a simulator that runs each class against each encounter many times
   and reports win rate, turns taken and HP left. Tune the data until fights at your own level win about 75–95% of the time. ✅
10. **Main menu**: Continue / New Game (class picker + name). ✅
11. **Hub**: tabs for Adventure (encounter ladder), Character (stats), Talents, Equipment, Abilities. ✅
12. **Battle screen**: fighter panels (HP / resource / Holy Power / Momentum / statuses), placeholder figures with
    lunge, flash and floating numbers, action bar (number-key shortcuts, tooltips, cooldowns), combat log, result screen. ✅
13. **macOS export**: export preset and instructions (`README.md`). ✅ (preset written; not yet exported on a Mac)
14. **Playtest pass**: you play through and we tune numbers. ⏳ next
15. **Polish after playtest**: real sprites/animation, sound, a short story intro, shop. (Some of this moves into V2.)

## Status notes
- Unit tests: 36 passing. UI smoke test passes (all screens, one full battle per class through the real battle scene).
- Balance simulation (AutoPilot, level = enemy level, starting gear): Warrior and Paladin win 100%, Mage wins 99–100% except
  the Dire Bear (about 63%, a physical heavy-hitter vs cloth, so a gear check). With typical drops, every class wins 100%.
  Fights last 6–19 rounds. The AutoPilot plays near-optimally, so expect real fights to be harder. Tune after playtesting.

## Definition of done
- `godot --headless -s res://tests/run_tests.gd` passes.
- The balance simulation shows each class can clear each encounter at the recommended level.
- A full run from level 1 to the Grave Warden can be played without errors on macOS.
