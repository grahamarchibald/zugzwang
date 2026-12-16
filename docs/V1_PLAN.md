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
10. **Main menu**: Continue / up to three characters (Play, Delete) / New Game (name and looks; the class is chosen at the Abbey in the story). ✅
11. **Hub**: tabs for Story (quest log), Patrols (replay won battles), Character (stats), Talents, Equipment (with paper-doll
    preview), Abilities. ✅ Replaced in step 18 by the Journal (`J`) over the world map.
12. **Battle screen**: fighter panels (HP / resource / Holy Power / Momentum / statuses), placeholder figures with
    lunge, flash and floating numbers, action bar (number-key shortcuts, tooltips, cooldowns), combat log, result screen. ✅
13. **macOS export**: export preset and instructions (`README.md`). ✅ (preset written; not yet exported on a Mac)
14. **Chapter 1 story**: `story.json` (2 zones, 14 quests, Branch A/B, two choices with flags), story scene (dialogue with
    portraits and typewriter text, choices, battle intros, rewards), enemy level scaling, weaknesses, Patrols. ✅
15. **Paper doll**: cutout character rig with gear-driven looks, skin/hair at character creation, humanoid enemies on the same
    rig. ✅
16. **Storybook look**: parchment and wood theme, Cinzel and Alegreya fonts, paper-grain overlay, painted battle backdrops
    per scene, reskinned battle screen, in-battle **Spellbook** (`K`, view-only abilities and talents). ✅
17. **Overworld**: side-on painted screens with click-to-walk (and WASD), walking figures with gear, NPCs with quest
    markers, story fights and roaming foes you click, doors and edges (some quest-gated), a HUD bar with health, mana,
    experience and the objective, health that recovers over time, healers, dialogue over the scene. Nineteen screens for
    Chapter 1 (first built as eight 3/4 tile maps, replaced in 0.15). ✅
18. **Journal**: the hub becomes an overlay on the map (`J`): Quests (with objective hints), Character, Talents, Equipment,
    Abilities. Patrols are replaced by roaming foes. ✅
19. **Combat depth** (Phase 1 of the gameplay plan in [ROADMAP.md](ROADMAP.md)): procs with glowing buttons, enemy intent,
    an interrupt and a defensive cooldown per class, telegraphed boss moves with a warning banner, sound effects, screen
    shake and hit-stop. ✅
20. **Playtest pass**: you play through and we tune numbers and map layouts. ⏳ next
21. **Polish after playtest**: painted art to replace the code-drawn shapes, music, shop. (Some of this moves into V2.)

## Status notes
- Unit tests: 61 passing (including procs, intent, interrupts, silence, cleanse and defensives; quest flow, branches/flags, level scaling, data validation of the story, and map checks:
  every NPC, battle spot and exit is on walkable ground and reachable, and the whole chapter can be played from the world).
  UI smoke test passes: for each class it walks the world with click-to-move and plays the first 5 quests (dialogue,
  6 battles, the Jörg choice, rewards) through the real scenes; it also fights a roaming foe and opens every Journal tab.
- Balance simulation over every story battle (AutoPilot, player level = battle level, starting gear): Warrior and Paladin win
  100%. The Mage wins 98–100%, except the optional Dire Bear (about 80%, a physical heavy-hitter against cloth, so a gear
  check) and the Draugr (about 92%). With typical drops, every class wins 98–100%. Fights last 5–19 rounds. The
  AutoPilot interrupts every telegraph it can and spends procs at once. The AutoPilot plays near-optimally, so expect real fights to be harder. Tune after playtesting.

## Definition of done
- `godot --headless -s res://tests/run_tests.gd` passes.
- The balance simulation shows each class can clear each story battle at the recommended level.
- A full run of Chapter 1 from level 1 to the Draugr can be played without errors on macOS.
