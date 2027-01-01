# Zugzwang

A 2D turn-based PvE duel RPG: you start as a Wanderer with a club and choose Warrior, Paladin or Mage at the Abbey; talent
trees, four stats (Strength, Constitution, Intellect, Agility), gear and loot, drawn in a storybook
oil-painting style. **V1** is **Chapter 1: Lights on the Rocks**: you click your way around 21 painted side-on screens
(an abbey on the cliffs, the harbour town of Mühlbach, farms, a gold mine, a wood and a lighthouse), talk to the
people there, and fight 1v1 battles across 15 quests, with branching quests, choices that change later dialogue, and a
boss at the end. Your gear shows on your character in the world and in battle. Health and mana carry over between
fights and come back slowly (or at once, at the inn or with a healer). At level 5 a **second piece of kit** makes
you a specialist: nine specialisations (three per class, from a shield-wall Warrior to Donar's thunder-hammer Paladin
and Frau Holle's frost Mage), each with a signature ability, a mastery, a capstone and three pick-one-of-three rows.
Talent trees hold your abilities: you start with two and a finisher, and every point after is a choice that shapes who your hero is. Beaten enemies leave loot to pick up. Rares and epics drop with bonus stats, a few epics have effects, and credits buy gear in Mühlbach's forge and market (haggle in German numbers). Every area has its own generated music and ambience (surf and gulls on the quay, birds in the fields). Three difficulties, Story, Normal and Hardcore (permanent death). After the chapter's end a barge
takes you to **Eisenfurt** and its **Duel Hall**: a ladder of duellists ranked like chess pieces (Bauer to
Großmeister), a rival, a weekly rule change, and Marken to spend at the quartermaster. No premium
currency, ever.

**Learn German as you play:** a reader mode weaves German into the story a little at a time, starting from the level
you choose (A1 by default). Every German word is coloured by how well you know it (known green, learning orange, new
purple), starting from how common it is; click one for its meaning, gender and pronunciation, right-click to change
its colour, and the Journal keeps a word list. Battles join in: skills, enemies and the battle log get one German
name each, and an **Übung** quiz after a fight practises the words you just met, and **Rast** heals you by the words you get right. A built-in German voice reads every word aloud. Make your hero with a choice of
build, hairstyle, hair colour, beard and skin.

## Download and play (Windows and Mac)
Every new version is built automatically and published on this repo's **Releases** page (right-hand side on GitHub):
`Zugzwang-<version>-Windows.zip` and `Zugzwang-<version>-Mac.zip`. No Godot needed. Unzip and double-click; the
first launch of each version asks once because the apps aren't signed (see [docs/HOW_TO_PLAY.txt](docs/HOW_TO_PLAY.txt),
which is also inside the Windows zip). Saves carry over between versions. The version shows in the corner of the title
screen. To make a new download, raise `config/version` in `project.godot` (it must match the newest DEVNOTES heading)
and push; `.github/workflows/release.yml` tests, builds and publishes it.

- Design: [docs/DESIGN.md](docs/DESIGN.md)
- Specialisations, priorities and future plans (class trials, co-op): [docs/ROADMAP.md](docs/ROADMAP.md)
- Every class and specialisation in detail: [docs/CLASSES_REFERENCE.md](docs/CLASSES_REFERENCE.md); how they
  balance (simulated): [docs/BALANCE.md](docs/BALANCE.md)
- V1 build steps and status: [docs/V1_PLAN.md](docs/V1_PLAN.md)
- Art direction, the style test and how to contribute art: [docs/ART.md](docs/ART.md)
- What changed in each update, with pictures: [docs/DEVNOTES.md](docs/DEVNOTES.md)

![Mühlbach quay](docs/screenshots/05_world_quay.jpg)
![Choosing a path in the Abbey armoury](docs/screenshots/03b_world_armoury.jpg)
![Dialogue, with German woven in](docs/screenshots/04_world_dialogue.jpg)
![The Journal's word list](docs/screenshots/06b_journal_words.jpg)
![Übung: a practice quiz](docs/screenshots/06d_uebung.jpg)
![Talents: three themes, every ability a choice](docs/devnotes/25_journal_talents.jpg)
![Rast: rest over German words](docs/devnotes/25_rast.jpg)
![Loot the enemy](docs/devnotes/25_loot.jpg)
![Hiltrud's forge](docs/screenshots/22_shop.jpg)
![Haggling in German](docs/screenshots/22b_haggle.jpg)
![Making a hero](docs/screenshots/02_new_game.jpg)
![Difficulty: Story, Normal, Hardcore](docs/devnotes/28_difficulty.jpg)
![Playtest mode (F9)](docs/devnotes/28_playtest.jpg)
![The Duel Hall in Eisenfurt](docs/devnotes/29_hall.jpg)
![The ladder of chess ranks](docs/devnotes/29_ladder.jpg)
![Battle](docs/screenshots/15_battle.jpg)
![A telegraphed boss move](docs/screenshots/b2_windup.jpg)
![Character and talents (T)](docs/screenshots/20_character_sheet.jpg)
![Map (M)](docs/screenshots/21_map.jpg)

## Run it on macOS
1. Install **Godot 4.5** (standard build, not .NET): download from godotengine.org, or `brew install --cask godot`.
2. Open Godot → **Import** → choose this folder's `project.godot`.
3. Press **F5** (or ▶ in the top right) to play.

Works on Apple Silicon and Intel Macs. It uses the GL Compatibility renderer, the most reliable choice for 2D.

**Controls**
- **Exploring:** click where you want to walk. Click someone to walk over and talk; click a foe to walk over and
  fight it. Walk off the left or right edge, or click a door, track or stair (they have labels), to go to the next
  screen. `WASD` / arrow keys walk too and `E` talks to whoever is nearest. The bar along the bottom shows your health,
  mana, the current objective and four buttons: `T` your character and talent tree (spend points here), `J` the
  Journal (quests, equipment, abilities), `M` the map of every screen, `Esc` the menu.
- **Health:** what a fight leaves you with stays with you. Out of combat health and mana come back from empty to full
  in about a minute. Sister Walburga in the Abbey garden and Kuno at the Tatzelwurm inn refill them at once. Lose a
  fight and you limp away with a quarter of your health; Retry starts the fight again as it was.
- **Difficulty:** Story, Normal or Hardcore, picked when you make a hero. On Hardcore death is permanent (fleeing
  still works). Story and Normal can be switched in the pause menu.
- **Playtest mode** (only when you run the project, not in the download): `F9` on the title screen builds a test hero of any class and level and opens an arena to fight any
  enemy; `F9` in the world opens the test tools. It never touches your three characters.
- **Duel Hall:** in Eisenfurt (the barge from Mühlbach quay, after *The Irrlicht*). Gerlinde has the ladder, Bertram
  the quartermaster, Falk is your rival. Bouts cost nothing and nobody dies there.
- **Window:** opens maximized; `F11` (or `Ctrl`+`Cmd`+`F` on a Mac) toggles fullscreen.
- **Markers:** a gold **!** is a new quest, a silver **?** is a quest to continue, crossed swords mark the foe of the next
  story battle. Roaming foes (red names) wander about; beaten ones come back after a minute and a half.
- **In dialogue:** `Space` / `Enter` / `E` continues.
- **In battle:** mouse, or keys `1`–`0`, `-`, `=` for the actions: the big button is your basic attack, the two rows
  hold the rest. Hover an action and the strip above the bar says what it will do. `K` opens the Spellbook (abilities, procs, live cooldowns), `T` your
  character and talents (view only). The Momentum bar runs along the bottom. Speed plays animations at 1x, 2x or 4x.
- **Reading a fight:** under the enemy's name is its next move ("Next: Pick Slam ~42 dmg", **HEAVY** for big hits).
  When it **winds up** a big move, a red banner appears and your interrupt (Pummel / Rebuke / Counterspell) glows red:
  interrupt it, or brace with your defensive cooldown or Defend. A button that **glows gold** has a proc: it is free or
  empowered for the next 2 turns.

**Save files:** up to three characters, `save_slot_1.json` to `save_slot_3.json` in `~/Library/Application Support/Godot/app_userdata/Zugzwang/` (slot 1 is the old single save, so it carries over; saves from when the game was called Duel RPG are copied over the first time it starts)

### Build a standalone .app
1. In Godot: **Editor → Manage Export Templates → Download and Install** (one time).
2. **Project → Export → macOS** (preset included) → **Export Project** → `builds/Zugzwang.zip`.
3. The app is ad-hoc signed, not notarized. The first time you open it, right-click the app and choose **Open**.

## Develop
All game content is in `data/*.json`: classes, skills, statuses, items, enemies, talents, story, maps, battle animations (`anims.json`). Edit and re-run.
`data/maps.json` (the screens: exits, doors, people, roaming foes) is edited by hand (its old generator,
`tools/build_world.py`, fell out of date and was retired in 0.53); each screen's painting comes from `python3 tools/make_scenes.py`. `tests/run_tests.gd` checks every
reference in the data (skills, items, quests, flags, speakers), that everyone stands on a screen's floor, that every
exit has a way back and that every screen can be reached.

| Folder | What |
|---|---|
| `scripts/core/` | Pure logic, no nodes: `GameDB` (data), `Fighter`, `BattleEngine`, `EnemyAI`, `AutoPilot`, `CharacterData`, `SaveSystem`, `Deutsch` (German reader), `Loot` (bonus stats, prices, shops, haggling) |
| `scripts/world/` | Exploring: `world` (one side-on screen: click-to-move, exits and doors, talking, roaming foes, health regen), `screen_actor` (a figure with its name label and quest marker), `world_hud` (the bottom bar), `story_panel` (dialogue), `world_map_view` (M: every screen), `shop_panel` (the Mühlbach shops) |
| `scripts/ui/` | Screens built in code: `main_menu`, `journal` (quest log, character, talents and spec, equipment, abilities, words, sound), `battle`, `uebung` (the practice quiz), `word_card` (German word look-up), `music` (music and ambience) and `sound_settings`, `character_sheet` (T: stats, character, `talent_tree_view`), plus `ui_kit` (theme, fonts, widgets), `ink` (the ink-drawing kit), `scenery` (backdrops and screen paintings from `assets/art/backdrops.json` and `scenes.json`), `art_figure` (battle figures rigged from the SVG parts in `assets/art/figures.json` and the painted library, with skinned bodies from `assets/art/rig/` since 0.54, and their clip player), `anim_lib` and `battle_fx` (battle animation: which clip and effect each skill plays, from `data/anims.json`, and the effects themselves) and `skill_icon` |
| `assets/fonts/` | Cinzel and Alegreya (SIL Open Font License, licences included) |
| `tools/german_lookup.json` | German word frequency ranks (from FrequencyWords by Hermit Dave, CC BY-SA 4.0) and espeak-ng pronunciations for the reader's words |
| `assets/art/` | `figures.json`: every figure part (SVG), the rigs and the recolour palette (`tools/make_art.py`); `backdrops.json`: the battle backdrops (`tools/make_backdrops.py`); `scenes.json`: the screen paintings (`tools/make_scenes.py`); `rig/`: skinned body sets (`tools/cut_rig.py`); `painted_scenes/`: Gemini scene paintings (`tools/cut_scene.py`; prompts in `docs/art/GEMINI_OVERHAUL.md`) |
| `assets/sfx/` | Sound effects, synthesized from scratch by `tools/make_sounds.py` (played by `scripts/ui/sfx.gd`) |
| `assets/music/` | Music and ambience loops (Ogg), generated by `tools/make_music.py` (needs numpy and ffmpeg; played by `scripts/ui/music.gd`) |
| `tools/` | `make_scenes.py`, which paints the screens (`art/scenes/`); `make_sounds.py`, which writes `assets/sfx/*.wav`; `make_music.py`, which writes `assets/music/*.ogg`; `build_specs.py` and `build_german.py`, which write `data/specs.json` and `data/german.json`; `make_art.py`, `make_backdrops.py` and `make_icons.py`, which write the figure parts (`art/figures/`), the battle backdrops (`art/backdrops/`) and the skill icons (`art/icons/`) and bundle them; `make_style_test.py`, which writes the art style test |
| `art/` | Source art: `figures/` (one editable SVG per figure part, see docs/ART.md), `backdrops/` (one painting per battle scene), `scenes/` (one painting per screen) and `style_test/` (the three candidate styles). `art/reference/` is for reference images and is not committed |
| `scripts/game_state.gd` | `Game` autoload: current character and scene changes |
| `tests/` | Unit tests, UI smoke test, balance simulator, screenshot script |

### Tests and tools (command line)
```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot   # adjust if needed
$GODOT --headless --path . --import                   # first time only (builds the class cache)
$GODOT --headless --path . -s res://tests/run_tests.gd    # unit tests
$GODOT --headless --path . -s res://tests/smoke_ui.gd     # clicks through the world and plays the first 8 quests per class (through The Second Piece and a spec)
SIM_RUNS=200 $GODOT --headless --path . -s res://tests/sim_balance.gd   # win rate per class per story battle (SIM_ONLY=enemy_id,... for a subset; SIM_SPECS=all or spec ids, SIM_PICK=0|1|2 for the row option)
$GODOT --path . -s res://tests/screenshots.gd             # PNGs of every screen in user://shots
$GODOT --path . -s res://tests/battle_shots.gd            # combat feedback: intent, wind-up warning, proc glow (SHOT_SPEC=frost, SHOT_GERMAN=2)
$GODOT --path . -s res://tests/ui_shots.gd                # T (character & talents) and M (the map)
$GODOT --path . -s res://tests/shop_shots.gd              # the smith, her stock, haggling, selling
$GODOT --path . -s res://tests/ui_jitter.gd              # hovers every button on every screen: panels that change size, text cut off, off-screen (needs a window; JITTER_SIZE=1280x800, JITTER_SHOTS=dir)
$GODOT --path . -s res://tests/anim_sheet.gd             # battle animation clips as strips of poses (ANIM_ROWS=look:clip,...)
$GODOT --path . -s res://tests/fx_sheet.gd                # every battle effect, frozen mid-flight
$GODOT --path . -s res://tests/battle_anim_shots.gd       # skills filmed in a battle (ANIM_SKILLS=fireball,e:pick_slam; SHOT_CLASS, SHOT_SPEC)
python3 tools/make_art.py && $GODOT --path . -s res://tests/render_figures.gd   # every battle figure, plus attack/hit/death poses
$GODOT --path . -s res://tests/render_closeup.gd   # heroes at twice size (CLOSE_SET=tiers: gear finishes; CLOSE_SET=library: drawn vs painted heroes)
python3 tools/make_backdrops.py && $GODOT --path . -s res://tests/backdrop_shots.gd   # a battle on each backdrop
python3 tools/make_icons.py && $GODOT --path . -s res://tests/render_icons.gd   # every skill icon: large, action-bar size, dimmed, on cooldown
python3 tools/make_scenes.py && SCENE_GUIDES=1 $GODOT --headless --path . -s res://tests/render_scenes.gd   # every screen painting, with floor, doors and people marked
```
The balance simulator's AutoPilot plays close to optimally and spends every stat and talent point, so real fights
are somewhat harder than its numbers suggest.
