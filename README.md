# Duel RPG (working title)

A 2D turn-based PvE duel RPG with Warrior / Paladin / Mage classes, talent trees, gear and loot. **V1** is a
1v1 battle loop wrapped in **Chapter 1: Ash and Harvest**: 14 quests across two zones, with dialogue, branching quests,
choices that change later dialogue, and a boss at the end. Characters are paper dolls: your gear shows on them.
No premium currency, ever.

- Design: [docs/DESIGN.md](docs/DESIGN.md)
- Future plans (specializations at level 10, cap 30, co-op): [docs/ROADMAP.md](docs/ROADMAP.md)
- V1 build steps and status: [docs/V1_PLAN.md](docs/V1_PLAN.md)

![Story](docs/screenshots/10_story_choice.png)
![Battle](docs/screenshots/11_battle.png)

## Run it on macOS
1. Install **Godot 4.5** (standard build, not .NET): download from godotengine.org, or `brew install --cask godot`.
2. Open Godot → **Import** → choose this folder's `project.godot`.
3. Press **F5** (or ▶ in the top right) to play.

Works on Apple Silicon and Intel Macs. It uses the GL Compatibility renderer, the most reliable choice for 2D.

**Controls:** mouse, or number keys `1`–`0` for the action bar in battle. Hover an action for details. In dialogue, `Space`/`Enter` continues.
Use the Speed button in battle to play animations at 1x, 2x or 4x.

**Save file:** `~/Library/Application Support/Godot/app_userdata/Duel RPG/save_slot_1.json`

### Build a standalone .app
1. In Godot: **Editor → Manage Export Templates → Download and Install** (one time).
2. **Project → Export → macOS** (preset included) → **Export Project** → `builds/DuelRPG.zip`.
3. The app is ad-hoc signed, not notarized. The first time you open it, right-click the app and choose **Open**.

## Develop
All game content is in `data/*.json`: classes, skills, statuses, items, enemies, talents, story. Edit and re-run.
`tests/run_tests.gd` checks every reference in the data (skills, items, quests, flags, speakers).

| Folder | What |
|---|---|
| `scripts/core/` | Pure logic, no nodes: `GameDB` (data), `Fighter`, `BattleEngine`, `EnemyAI`, `AutoPilot`, `CharacterData`, `SaveSystem` |
| `scripts/ui/` | Screens built in code: `main_menu`, `hub` (quest log, patrols, character), `story`, `battle`, plus `ui_kit` (theme/widgets), `paper_doll` (gear-driven character rig) and `fighter_sprite` (creature shapes) |
| `scripts/game_state.gd` | `Game` autoload: current character and scene changes |
| `tests/` | Unit tests, UI smoke test, balance simulator, screenshot script |

### Tests and tools (command line)
```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot   # adjust if needed
$GODOT --headless --path . --import                   # first time only (builds the class cache)
$GODOT --headless --path . -s res://tests/run_tests.gd    # unit tests
$GODOT --headless --path . -s res://tests/smoke_ui.gd     # every screen; plays the first 5 quests per class
SIM_RUNS=200 $GODOT --headless --path . -s res://tests/sim_balance.gd   # win rate per class per story battle
$GODOT --path . -s res://tests/screenshots.gd             # PNGs of every screen in user://shots
```
The balance simulator's AutoPilot plays close to optimally and spends every stat and talent point, so real fights
are somewhat harder than its numbers suggest.
