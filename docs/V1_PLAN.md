# V1 build plan

**Goal:** a playable 1v1 PvE loop: create a Warrior, Paladin or Mage, play Chapter 1 (quests, dialogue, choices, battles), level up, spend stat and
talent points, equip loot, beat the level-9 boss at the end of the chapter. Runs on macOS, Windows and Linux.

**Tech:** Godot 4.5 (GDScript), GL Compatibility renderer (best for 2D, works on Apple Silicon and Intel Macs).

## Steps
1. **Project skeleton**: `project.godot`, folders, `.gitignore`, docs. ✅
2. **Data files** (`data/*.json`): classes, skills, statuses, items, enemies, talents, story. ✅
3. **Data loader** (`GameDB`): loads and caches JSON, with a validation test that checks every reference. ✅
4. **Fighter model**: the runtime battle copy of a character or enemy (stats with status effects applied, resources, cooldowns). ✅
5. **Battle engine**: rounds and turn order, start-of-turn processing, action checks, costs and cooldowns, the damage
   pipeline (crit → block/deflect → mitigation → defend → vulnerable → absorb), heals, statuses, wind-ups and
   interrupts, Momentum, boss phases, victory/defeat. Emits events with log text. ✅
6. **Enemy AI**: rule list plus best-damage fallback. **AutoPilot** for simulated players (balance testing). ✅
7. **Character progression**: stats from class + growth + allocation + gear + talents; XP and levels; talent rules;
   equipment rules; battle rewards and loot. ✅
8. **Save/load**: JSON in `user://` (on macOS: `~/Library/Application Support/Godot/app_userdata/Duel RPG/`). ✅
9. **Tests and balance simulation**: headless unit tests; a simulator that runs each class against each story battle many times
   and reports win rate, turns taken and HP left. Tune the data until fights at your own level win about 75–95% of the time. ✅
10. **Main menu**: Continue / New Game (class picker + name). ✅
11. **Hub**: tabs for Story (quest log), Patrols (replay won battles), Character (stats), Talents, Equipment (with paper-doll
    preview), Abilities. ✅
12. **Battle screen**: fighter panels (HP / resource / Holy Power / Momentum / statuses), placeholder figures with
    lunge, flash and floating numbers, action bar (number-key shortcuts, tooltips, cooldowns), combat log, result screen. ✅
13. **macOS export**: export preset and instructions (`README.md`). ✅ (preset written; not yet exported on a Mac)
14. **Chapter 1 story**: `story.json` (2 zones, 14 quests, Branch A/B, two choices with flags), story scene (dialogue with
    portraits and typewriter text, choices, battle intros, rewards), enemy level scaling, weaknesses, Patrols. ✅
15. **Paper doll**: cutout character rig with gear-driven looks, skin/hair at character creation, humanoid enemies on the same
    rig. ✅
16. **Playtest pass**: you play through and we tune numbers. ⏳ next
17. **Polish after playtest**: real sprite art on the doll parts, sound, shop. (Some of this moves into V2.)

## Status notes
- Unit tests: 40 passing (including quest flow, branches/flags, level scaling, data validation of the story).
  UI smoke test passes: for each class it plays the first 5 quests (dialogue, 6 battles, the Jory choice, rewards) through
  the real scenes, then every hub tab.
- Balance simulation over every story battle (AutoPilot, player level = battle level, starting gear): Warrior and Paladin win
  100%, Mage wins 99–100% except the optional Dire Bear (about 65%, a physical heavy-hitter vs cloth, so a gear check). With
  typical drops, every class wins 100%. Fights last 5–18 rounds. The AutoPilot plays near-optimally, so expect real fights to be harder. Tune after playtesting.

## Definition of done
- `godot --headless -s res://tests/run_tests.gd` passes.
- The balance simulation shows each class can clear each story battle at the recommended level.
- A full run of Chapter 1 from level 1 to the Grave Warden can be played without errors on macOS.
