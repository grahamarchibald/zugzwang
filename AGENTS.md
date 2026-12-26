# AGENTS.md: how to work on Zugzwang

Read this file in full before you change anything. It applies to every AI coding agent (Gemini/Antigravity, Codex,
Claude) and to people. `GEMINI.md` points here.

## What the game is
Zugzwang is an original 2D, turn-based PvE duel RPG made in **Godot 4 with GDScript**. You walk painted side-on
screens, take quests and fight 1v1 battles, and German is woven in as you play. Start with `README.md`. Further detail:
- `docs/DESIGN.md`: the design.
- `docs/ROADMAP.md`: plans and priorities.
- `docs/DEVNOTES.md`: what changed in each version (newest at the bottom).
- `docs/CLASSES_REFERENCE.md`: every class and specialisation (generated).
- `docs/BALANCE.md`: how the classes balance.
- `docs/ART.md`: art direction.

## Rules that must never be broken
- **No premium currency**, ever. Credits and Marken are earned in play only.
- **Everything original.** Never copy names, characters, art, music, text or UI layouts from EpicDuel, World of
  Warcraft or any other game. Mechanics may be *inspired* by WoW, such as quest hubs, rares or a hearth, but every
  name is our own.
- **Names have a Germanic or folklore flavour:** Mühlbach, Goldberg, Donar, Frau Holle, Konrad the Carter. Real-world names are reserved for the inside jokes and references (see docs/NAMES.md).
- **German reader mode:** player-facing English text may be partly replaced by German at run time. Write clear, plain
  English sentences.
- **Do not delete or rewrite git history.** Do not force-push.

## Setup (macOS)
- Godot **4.7** (the owner uses 4.7.2), with `godot` on the PATH.
- Python 3 for the generators in `tools/`. Some need `numpy` and `pillow`, installed with
  `pip3 install numpy pillow`.
- `.godot/` (Godot's class cache) is gitignored. After a pull that adds a new `class_name` script, run
  `godot --headless --path . --import` once. Otherwise you get `Identifier "X" not declared`.

## Commands (run from the repo root)
| What | Command |
|---|---|
| Re-import (after new class_name scripts) | `godot --headless --path . --import` |
| **All tests** (must end `N tests, 0 failure(s)`) | `godot --headless --path . -s res://tests/run_tests.gd` |
| UI smoke test (must print `smoke test: OK`) | `godot --headless --path . -s res://tests/smoke_ui.gd` |
| Play | `godot --path .` |
| Fuzz test (random buttons, keys, clicks; must end `0 distinct error(s)`) | `FUZZ_SEED=1 FUZZ_STEPS=3000 godot --headless --path . -s res://tests/fuzz_play.gd` |
| Seed check for flaky tests (shifts every test's seed) | `TEST_SEED=101 godot --headless --path . -s res://tests/run_tests.gd` |
| Paint the Gemini jobs by script (needs an API key, or an agent's image tool) | `python3 tools/gemini_paint.py --list` / `--batch outfits` / `--next` |
| Art cutters (after Gemini sheets arrive; see docs/art/GEMINI_OVERHAUL.md) | `python3 tools/cut_rig.py`, `python3 tools/cut_scene.py`, `python3 tools/cut_parts.py --library`, then the import step |
| Balance sims (only after balance changes) | `godot --headless --path . -s res://tests/sim_balance.gd` (also `sim_specs.gd`, `sim_dungeon.gd`) |

In `-s` (script) mode the `Game` autoload is not compiled into scripts, so you will see harmless
`Identifier not found: Game` lines from world/UI scripts. Only failures reported by the test runner count.

## Project layout
- `scripts/core/`: pure game logic with no UI. Examples: `character_data.gd` (the hero, quests, bag, gear, save
  data), `battle_engine.gd`, `fighter.gd`, `loot.gd`, `aggro.gd`, `game_db.gd` (loads `data/*.json`),
  `deutsch.gd` (German weave), `duel_hall.gd`, `playtest.gd`, `bestiary.gd` (0.64: foe pages, met/beaten/mastered
  state from `foes_seen` and `victories`; page text in `data/bestiary.json` from `tools/build_bestiary.py`, which
  fails if a foe in enemies.json has no entry: add one there for every new foe, then rerun `tests/dump_speech.gd`
  and `tools/make_voice.py`), `bag.gd` (0.65: locks, bag filters and sorting, outgrown gear, buyback, the stash
  shared by every hero in `stash.json` beside the save slots, the key ring, the loot window's swap) and `tips.gd`
  (0.65: first-time tips from `data/tips.json`; `Tips.trigger(c, id)` queues one, a `TipHost` in the world or the
  battle screen shows it when nothing else is open; a new tip needs an entry there and a trigger, which
  `tests/test_v65.gd` checks; its German word goes in the voice pack through `tests/dump_speech.gd`).
  **Put new logic here** so tests can reach it.
- `scripts/world/`: the walkable world. Includes `world.gd` (screens, actors, interact, travel, hearth),
  `world_hud.gd` (bottom bar and quest tracker), `story_panel.gd` (dialogue, choices, rewards),
  `screen_actor.gd`, `walkable.gd` (0.63: the floor minus the props painted on it, from maps.json `no_walk` rects
  or polygons; `route()` paths round them, and setting an actor's `goal` follows that route) and `shop_panel.gd`.
  When a screen's painting changes, re-mark its props and run `tests/test_v63.gd` (nobody inside a prop, every place
  reachable from every arrival).
- `scripts/ui/`: menus, battle screen, character sheet, journal, loot window, figures, music and sound.
- `scripts/game_state.gd`: the `Game` autoload (current character, travel, save).
- `data/*.json`: all content. `scenes/`, `assets/`, `art/`: scenes and generated art.
- `tests/`: `test_*.gd` suites run by `run_tests.gd`. Files named `*_shots.gd` and `render_*.gd` are screenshot
  scripts that need a display.

## Data files: generated vs. hand-edited
**Generated: edit the Python script, run it, and commit both. Never hand-edit the output.**

| Script | Writes |
|---|---|
| `tools/build_specs.py` | `data/specs.json` |
| `tools/build_talents.py` | `data/talents.json` |
| `tools/build_german.py` | `data/german.json`: the German vocabulary |
| `tools/class_overview.py` | `docs/CLASSES_REFERENCE.md` (rerun after class, skill or talent changes) |
| `tools/make_scenes.py <name>` | painted scene SVGs and `assets/art/scenes.json` |
| `tools/make_art.py`, `make_icons.py`, `make_backdrops.py` | figure, icon and backdrop art |
| `tools/make_rig_templates.py` | outfit sheet templates `art/rig/templates/outfit_m|f.png`, `outfit_profile_m|f.png` (0.56) + `outfit.json` |
| `tools/make_templates.py [sheet ...]` | part sheet templates in `art/painted/templates/` |
| `tools/cut_rig.py` (`--library`) | body sets in `assets/art/rig/` |
| `tools/cut_scene.py` | Gemini scene paintings in `assets/art/painted_scenes/` |
| `tools/make_hat.py` | the painted captain's bicorne `assets/art/painted/lib/gear_captain.png` and its `sheet = "drawn_hat"` entry in `lib.json` (0.61) |
| `tools/make_hair.py` | composed painted hair PNGs in `assets/art/painted/lib/` and `sheet = "composed"` entries in `lib.json` |

**Hand-edited JSON:** `data/items.json`, `enemies.json` and `skills.json` (written with 2-space indent and
`ensure_ascii=False`, trailing newline), `data/story.json` (1-space indent) and `data/classes.json` (edit as text and
keep its layout). If you edit them with a script, keep these formats so diffs stay small.

## GDScript conventions (warnings are errors here)
- Type everything that could be a Variant: `var full: bool = x > 3`, `for f: Dictionary in foes:`. If the type
  cannot be inferred, `:=` fails to compile.
- Don't shadow built-ins or class members (`name`, `size`, `position`, and so on) with locals.
- Tabs for indentation. Small functions, with a `##` doc comment on new classes.
- New `class_name` script: run the import step, or other scripts can't see it.
- Logic that tests must reach must not reference the `Game` autoload. Pass the character in instead.
- Inside `-s` test scripts, load world/UI scripts at run time with `load("res://...")` and reach the autoload with
  `root.get_node("Game")`.

## The quest system (as of 0.38)
Quests live in `data/story.json` under `chapters[].zones[]`. A zone lists quests in order. Each quest has `id`,
`name`, `level`, `requires` (quest ids), `giver` (speaker id), optional `"side": true`, `summary` and `steps`.

Step types:
- `dialogue`: `lines` of `{speaker, text}`, plus optional `npc` (the speaker you must talk to).
- `choice`: two or more `options`.
- `battle`: one fight.
- `goals`: several objectives at once.
- `reward`: `xp`, `credits`, `items`, or `choose`, a list of items where the player picks one; class-unusable items
  are hidden.

`goals` step example (Miner Gruff, `sq_ore`):
```json
{"type": "goals", "where": "Kupferberg mine", "goals": [
  {"kind": "collect", "name": "Copper nuggets", "count": 5, "from": ["burrowkin_digger"], "chance": 0.55,
   "maps": ["mine_mouth", "mine_gallery", "mine_vein"]}]}
```
Goal kinds:
- `kill`: `enemy`, `count`, optional `maps`.
- `collect`: drops from the `from` foes at `chance`.
- `search`: `spots: [{map, at:[x,y]}]`, which show as a gold glint.
- `visit`: `map`.

A rare foe counts as its `base_enemy`. The engine is in `scripts/core/character_data.gd`: see `credit_kill`,
`search`, `goal_count`, `objectives`, `reward_choices`, `claim_reward` and `_repair_quest_state`. A **hub** is a town
where, once one main quest is done, the main quest plus 2–4 side quests are offered together, so the player can take
them all, go out, and hand them in together. All three Chapter 1 zones (`abbey_shore`, `thornfield` and `wild_coast`)
now follow this hub layout. Every enemy a goal needs must roam (or be fought) on the goal's maps; set that up in
`data/maps.json` (edited by hand since 0.53). A rare is a foe entry with `rare_chance`.

## Workflow for every change
1. `git pull` first: other agents also push to `main`.
2. Make the change in small steps. After each step, run the **tests** (and the smoke test if you touched UI).
3. Add tests for new behaviour in a new suite, `tests/test_vNN.gd` (NN is the version; copy the shape of
   `tests/test_v38.gd`), and add it to `SUITES` in `tests/run_tests.gd`.
4. Play-check anything visual with `godot --path .`. Describe what you checked.
5. Add a section to the bottom of `docs/DEVNOTES.md`: `## 0.NN · Title`, with short player-facing bullets. Update
   `README.md` only for big features.
6. Commit with a message starting with the version, e.g. `0.39: equipment screen with 8 slots around the hero`.
   Push to `main` only when all tests pass.
7. If something is unfinished, say so in DEVNOTES under "Not done yet" so the next agent can pick it up.

## What's next (plan agreed with the owner)
The current version is **0.46**: clear multi-foe targeting (`scripts/ui/battle.gd`: `_is_target`, `_set_hover`,
`TargetRing`, target line, per-target tooltips, auto-retarget, one-time tip saved as `tip_targeting` in VisualSettings),
joint seating for today's figures (`ArtFigure._seat_joints`, `solid_inset`, `solid_distance`, `part_mask`), and the
new-rig spec and templates (`docs/art/CHARACTER_RIG.md`, `tools/make_rig_templates.py`, `art/rig/templates/`).

- **0.39 (done):** equipment screen (`scripts/ui/equipment_view.gd`, wired into `scripts/ui/journal.gd`) and bag/equip
  helpers in `scripts/core/character_data.gd`.
- **0.40 (done):** Dornfeld/Eichwald (`thornfield`) and Wild Coast (`wild_coast`) hubs in `data/story.json` and
  `tools/build_world.py`, rare foes `dornfell` and `aschekantor`, save migration/repair in `character_data.gd`, and
  general hub/spacing/level-curve tests in `tests/test_v40.gd`.
- **0.41 (done):** early Difficulty ramp (`scripts/core/difficulty.gd`), Wanderer second wind and Retry health
  (`scripts/core/character_data.gd`, `scripts/game_state.gd`), Jörg and early class/gear tuning, story-foe & green-foe
  aggro state machine (`scripts/core/aggro.gd`, `scripts/world/world.gd`), `gp_cave`/`lw_camp` spot fixes, and
  `tests/test_v41.gd` + `tests/v41_shots.gd`.
- **0.42 (done):** per-build body proportions and height-warped torso/tabard/cape in `scripts/ui/art_figure.gd`, ten new
  hairstyles composed in `tools/make_hair.py` with drawn equivalents in `tools/make_art.py`, flat-under-helm rule,
  `main_menu.gd` STYLES, NPC hair variety in `tools/build_world.py`, `AGGRO_GRACE = 1.5`, and `tests/test_v42.gd` +
  `tests/v42_shots.gd`.
- **0.43 (done):** 12 rare/epic weapon-granted skills (`data/items.json`, `data/skills.json`, `when.target_casting` in
  `scripts/core/battle_engine.gd`), `Grants: <name>` item summaries/comparisons (`scripts/ui/ui_kit.gd`,
  `scripts/core/loot.gd`, `scripts/ui/character_views.gd`), 19-button 1280×720 action bar (`scripts/ui/battle.gd`),
  3 saved build slots with reset-cost lineage protection (`scripts/core/character_data.gd`,
  `scripts/ui/character_views.gd`, `scripts/ui/journal.gd`, `scripts/ui/character_sheet.gd`), missing-fighter guards in
  `BattleEngine`/`DuelHall`, and `tests/test_v43.gd` + `tests/v43_shots.gd`.
- **0.44 (done):** level-gap direct-attack misses with 50% resource refund (`scripts/core/battle_engine.gd`,
  `scripts/ui/battle.gd`), stun & freeze poses/FX/badges/lost-turn beat (`scripts/ui/art_figure.gd`,
  `scripts/ui/battle_fx.gd`, `scripts/ui/sfx.gd`, `scripts/ui/battle.gd`), active-quest foe markers in world and battle
  (`scripts/core/character_data.gd`, `scripts/core/fighter.gd`, `scripts/ui/ui_kit.gd`, `scripts/world/screen_actor.gd`,
  `scripts/world/world.gd`), plain `Learn` buttons (`scripts/ui/character_views.gd`), `+ Grants: <name>` comparison dedup
  (`scripts/core/loot.gd`), `Glutzeichen` PvP tuning (`data/skills.json`), and `tests/test_v44.gd` + `tests/v44_shots.gd`.
- **0.45 (done):** boss summons and fleeing helpers (`scripts/core/battle_engine.gd`, `scripts/core/fighter.gd`),
  helpers running in and out on the battle screen (`_summon_view` / `_flee_view` in `scripts/ui/battle.gd`), summons
  on the Tunnel-boss, the Copper King and the Grave Warden with HP compensation, `AutoPilot.aim` for simulated
  targeting (`scripts/core/auto_pilot.gd`, `scripts/core/playtest.gd`, `tests/sim_balance.gd`), and
  `tests/test_v45.gd` + `tests/v45_shots.gd`.
- **0.46 (done):** see the current-version note above; tests in `tests/test_v46.gd`, shots in `tests/v46_shots.gd`.

- **0.47 part 1 (superseded in 0.54):** a separate `RigFigure` (Skeleton2D). Retired: the skinning moved into
  `ArtFigure` instead.

- **Review after 0.47:** `docs/REVIEW_0.47.md` ranks function, QoL and fun work (quests, menus, combat, stats) in
  S/A/B/C tiers, apart from the art overhaul.

- **0.48 (done):** S1–S4, A1–A3 and A6 from `docs/REVIEW_0.47.md`. Quest offers, abandon and tracking live in
  `CharacterData` (`quests_taken`, `track_pin`, `track_off`, `accept_quest`, `abandon_quest`, `tracked_objectives`,
  `offered_quests`; `quest_status` returns "offered" for side quests not taken) and `StoryPanel._show_offer`. The
  hero screen is `Journal` in mode "hero" (`set_mode`, `show_tab`). Battle: `_status_chip`, `_inspect_text`,
  `_report_text`/`_defeat_hint`, `_pace` with `VisualSettings.fast_foes/fast_self`, `can_auto`/`_start_auto`, the
  chronicle (`LOG_FILTERS`, `_toggle_big_log`; damage events carry `why` from `BattleEngine._breakdown`). Planned
  points: `CharacterData.stats_with`, `recommended_points`, `Journal.pending_stats`. Saves: `SaveSystem.save` writes
  `.tmp` then renames, keeps `.bak`; `restored_from_backup`. Tests in `tests/test_v48.gd`, shots `tests/v48_shots.gd`.
  0.48.1: `CharacterData.quest_marker` (the hide-untracked setting), `Journal.new("hero", true)` is the view-only hero
  screen in battle, status icons in `assets/art/ui/status` (`Battle.status_icon`), instant auto-finish
  (`_play_instant`, `Game.quick_win` → `apply_battle_result(..., quick)`), `Game.saved` signal, and the play clock
  (`Game._process` → `CharacterData.add_play_time`; `play_seconds`, `level_seconds`).
- **0.49 (done): the level-10 loop.** `Renown` (ranks, rewards as small multipliers read by Loot, DuelHall, world
  hearth, Bounties, Delve; `CharacterData.renown_xp`, XP at the cap goes there in `add_xp`). `Bounties` + 
  `data/bounties.json` (state in `CharacterData.bounty`: posted, taken, recent, posted_at, claimed; hooks:
  `credit_kill` from `apply_battle_result`, `credit_fight` from `Game.finish_battle` with `Game.last_fight`,
  `foe_level`/`forces_rare`/`elites_on` in `World._sync_foes`/`_sync_elites`, elite stats in `Battle._ready`).
  `BountyPanel` opens from NPCs with `"board": true`. `Delve` (tiers on `Game.dungeon["tier"]`, `room_foes`,
  `apply_foe`/`apply_player`, `reward_clear` from `Game._dungeon_progress`; `CharacterData.delve_best`). Tests in
  `tests/test_v49.gd`, shots `tests/v49_shots.gd`, tier sim `TIER=n tests/sim_dungeon.gd`.
- **0.54 (done): skinned bodies and the Gemini prompt pack.** `ArtFigure` skins body sets (`assets/art/rig/<set>.json`)
  on its own joints: `skin_set_for`, `load_skin`, `_dress`, `_skin_binds`, `_skin_deform`, `_draw_skin`; setting
  `rig_bodies` (`ArtFigure.skins_setting` overrides it in tests). Sets come from `tools/cut_rig.py` (`--library`
  composes them from the painted library via `tests/dump_rig_rest.gd`; plain runs cut Gemini outfit sheets from
  `art/rig/src/`). Scenes: `Scenery.painted_path` prefers `assets/art/painted_scenes/<id>.jpg` from
  `tools/cut_scene.py`. Creature parts take painted twins named `wolf_front_leg` and so on. Spec:
  `docs/art/CHARACTER_RIG.md`. **All prompts: `docs/art/GEMINI_OVERHAUL.md`.** When the owner sends sheets, cut them,
  check them with `tests/v54_shots.gd`, and adjust `art/rig/sheets.json`, `art/gemini/scenes.json` or
  `art/painted/library.json` (part sheets need an `at` pixel per piece there). Then move the clickable door rects in
  `data/maps.json` onto the painted doors. Tests: `tests/test_v54.gd`.
- **0.66: Chapter 2's art is cut, waiting for its maps.** 19 scenes and battle backdrops in
  `assets/art/painted_scenes/` (`art/gemini/scenes.json` may give a painting a `crop` box and `pad`, which blurs its
  edges out to the canvas, for a picture painted inside a letterbox); 12 tier-3 and NPC outfits (`art/rig/sheets.json`
  `"outfit": true`) and the profile repaints of every outfit. A profile entry may `patch` a seed pixel: a bare armhole
  is repainted in the cloth around it. In `ArtFigure`: level 11+ gear is tier 3 (`MAX_SKIN_TIER`); a look's `outfit`
  names a body set outright; a look's `kit` ("ch2", or {joint: "ch2"}) swaps library pieces for `<piece>_ch2`
  (`_kit_twin`); `CREATURE_KITS` dresses new creatures (ashhound, coalgolem, gargoyle, feuermann) on an existing rig
  with their own pieces. `art/painted/library.json` sheets may name a `_template` and give pieces `as` (the template
  piece they stand for). Ready-made looks for the Chapter 2 people: `data/looks_ch2.json`. Tests: `tests/test_v66.gd`.
- **0.66: Chapter 2's maps.** 14 screens in `data/maps.json` with `"board": "ch2"`. The map (`WorldMapView`) has one
  board per chapter (`BOARD_NAMES`, `board_of`, `grid_of`, `boards_here`, `default_board`). Grid cells are unique per
  board. A screen may also stand on another board through `"boards": {"ch2": [x, y]}` (Eisenfurt Quay and the Duel
  Hall do). A map's `"battle_scene"` names the backdrop for its roaming fights (a Gemini painting such as `bridge`,
  `cellar`, `kilns`, `ashslope` or `mirrorhall`); without it, the screen's own painting is used. The quay's bridge
  needs `q_venn`. New foes: `bridge_thief`, `face_guard`, `choir_cantor`, `ash_hound`, `coal_golem` and
  `bell_gargoyle`, at levels 10 to 11 until the cap rises. Music for every screen is in `Music.MAPS`. Tests:
  `tests/test_v66.gd`.
- **0.67: level cap 15.** `CharacterData.MAX_LEVEL` is 15; `ENDGAME_LEVEL` (10) is where delve tiers, the bounty board
  and boss-set drops open. `Delve.lift(c, tier)` adds a level to a tier's foes for every hero level past 10; renown
  (`Renown.add`) only starts at MAX_LEVEL, and older saves keep their `renown_xp`. Talent trees have six rows
  (`tier_requirements` [0, 2, 4, 6, 8, 11]): row V (index 4) is built with `late()` in `tools/build_talents.py`
  (`min_level` 11), row VI holds `capstone()` nodes (`min_level` 15, one only, like `keystone`). Column gating goes
  through `CharacterData.gate_tier(theme, tier)`, which skips rows that hold only keystones; `TalentTreeView` uses it
  too. `stat_pct` mods also scale `armor` and `ward`; a skill effect `{"type": "momentum", "amount": n}` adds Momentum.
  Specs get a skill at 12 and a fourth row at 14 through `late()` in `tools/build_specs.py`. Tier-3 gear is level 11
  to 15 in `data/items.json`. Tests: `tests/test_v67.gd`.
- **0.68: Chapter 2's bosses.** `hartmut_glockner`, `faceguard_captain`, `feuermann`, `arch_cantor`, `koenig_zark`
  (not placed on maps yet). Enemy keys: `escort` (summon calls made at `start()`), `start_statuses`
  ([{status, duration, magnitude}]), `counter_skill`, `defeat_text`; phase keys `listen`, `heal_pct`/`heal_name`.
  A listening boss (`Fighter.listens`) records the hero's `last_used` move (only moves aimed at it) in `heard_skill`
  after its turn; the same move next turn goes to `BattleEngine._counter`. Status kinds `mirror` (pct of non-physical
  direct hits turned back) and `aura` (`on_hit_apply` to melee attackers, physical only). Skill effects take
  `"target": "leader"` (heal the summoner), `when` keys `target_has_flag`/`target_lacks_flag` (the hero's
  `CharacterData.flags`, copied to the fighter) and `else_text`. AI conds `leader_hp_below`, `target_has_flag`,
  `target_lacks_flag`. Set `krone` (class "any"). `tools/cut_rig.py` mirrors legs whose foot points left and, per
  sheet, `trim_hem` on the body piece. Tests: `tests/test_v68.gd`.
- **0.69: earned intent.** `Fighter.habits_known` (on a foe) is set by `BattleEngine._read_habits` at `start()` and
  on every summon, from the opposing hero's `sees_all` (Story, or a fighter built without a character) and
  `known_foes` (`Bestiary.known_foes`: `victories` ≥ `Bestiary.habits_need`, 3, or 1 for the Hunter spec; bosses
  never). The battle UI shows "Next: ?" for a hidden intent (wind-ups and shells still show); AutoPilot only braces
  for a readable intent. `apply_battle_result` sets `result["habits"]` on the win that teaches. Tests:
  `tests/test_v69.gd`.
- **0.70: Eisenfurt's quests.** Chapter 2 is `story.json` chapters[1] (`ch2`, zone `eisenfurt`): `q_ef_letter`,
  `q_ef_apprentice`, `q_ef_cellars`, `q_ef_faces`, `q_ef_glockner`, `q_ef_zark` and side quests `sq_ef_petition`,
  `sq_ef_painting`, `sq_ef_bakery`, `sq_ef_falk`, `sq_ef_delete`. Story keys: `if_flag` / `unless_flag` (a flag or a
  list) and `if_item` on quests, choice options and steps (`CharacterData.flags_allow`; steps that don't apply are
  skipped by `advance_quest`); choice options and reward steps take `set_flags`, `clear_flags`, `give_items`,
  `take_items` (`take_item` also takes it off the hero). Battle steps take `adds` ([[enemy, level]],
  `CharacterData.quest_adds`, used by `Game.start_battle`). Enemy key `listens_if_flag` (König Zark and
  `zark_friend`). Flags: `zark_friend` / `zark_declined`, `eisenfurt_done`, `falk_saved`, `faces_queue` /
  `faces_night`. The `ef_guild` exit to `ew_toll` needs `q_ef_zark`. Tests: `tests/test_v70.gd`.
- **0.71: the deep Eichwald.** Zone `deep_eichwald` in Chapter 2: `q_ew_toll`, `q_ew_kiln`, `q_ew_burned`,
  `q_ew_moss`, side `sq_ew_rod`, `sq_ew_hounds`, `sq_ew_charts`. Flags: `toll_paid` / `toll_boat` / `toll_ring` /
  `toll_fight`, `smith_ash` (opens the Feuermann's rest option), `feuermann_rest` / `feuermann_fought`,
  `rod_joke` / `rod_goat`, `venn_charts`, `eichwald_done`. Choice options take `if_credits` (hidden when the hero
  has less; `CharacterData.flags_allow`). NPCs take `away_during` [[quest, step]] (hidden while that quest is at
  that step). Enemy key `ashen` (`Fighter.ashen`) and mod `ash_ward` (damage from an ashen foe is cut by it, at most
  60%; the Moss-Ward is 0.2). Exits gated: `ew_toll`→`ew_kiln` needs `q_ew_toll`, `ew_grotto`→`ab_road` needs
  `q_ew_moss`. `tests/sim_balance.gd` now fights a battle step's `adds` too (as minions). Tests: `tests/test_v71.gd`.
- **0.72: broadsheet and atlas.** `scripts/ui/brand.gd` (`Brand`) is the design system: palette, 9-slice woodcut
  pieces in `assets/art/ui/brand/` (drawn by `tools/make_brand.py`), `Brand.make_theme()`, `panel(kind)`, `title()`,
  `dress(button)`. Moved over so far: the hero book/Journal and the title screen; the rest still use `UiKit.make_theme()`.
  Blackletter (`UiKit.font("black")`) only for screen titles, never all capitals.
  `StatRose` is the character page's compass (planned points in red until Besiegeln; leaving the page also seals).
  `ItemIcon` draws every item: `assets/art/items/<id>.png` (Gemini), else `items/draft/<id>.png` (baked by
  `tools/bake_item_icons.gd` from the painted gear), else the inked shape. **A new item needs a line in
  `docs/art/GEMINI_ICONS.md`** (test_v72 checks) and a re-bake. Sheets: `tools/gemini_paint.py --batch icons`, then
  `tools/cut_icons.py`. Title: `tools/make_atlas.py`, `tools/make_crest.py` (crest and app icons in `assets/icon/`).
  **Every release:** after writing DEVNOTES run `python3 tools/make_chronik.py` (the title's Chronik card; test_v72
  checks its version). `TEST_SHARD=1/3` splits the test run.
  0.72.1: the owner wants the title screen minimal (map, crest, seal, other heroes); don't add panels to it.
  0.72.2: all 151 items are painted (the drafts are gone; the bake tool still makes one for a new item until its sheet is
  painted). The title's map is the Gemini painting lettered by `tools/letter_atlas.py`; `cut_icons.py` runs it.
  0.72.3: blackletter is a Textura (Manufacturing Consent), never Fraktur (no looped z); the logo is drawn
  (`art/brand/zugzwang_logo.svg`, `tools/make_logo.py`).
  0.72.4: figures are fitted by measurement: each painted set's `fit` (from `tools/cut_rig.py`, `socket` in
  `art/rig/sheets.json`) places arms and head in `ArtFigure._fit_body`; see "Fitting the pieces" in
  `docs/art/CHARACTER_RIG.md`. Never mark an arm socket on a Gemini template: it comes back as a hole.
  0.72.5: the opening is `MapIntro` (`scripts/ui/map_intro.gd`), a function of time (`seek(t)`) over the title's map;
  pieces from `tools/make_intro.py` (after `tools/letter_atlas.py`). It plays once (`intro_seen` in settings.cfg), never
  headless or in `-s` scripts.
  0.72.6: Gemini sometimes paints a piece facing left; `tests/test_v726.gd` finds a body cut that way ("mirror" in
  sheets.json turns it). Feminine sets are narrowed by the cutter (`SLIM` in `tools/cut_rig.py`), not in the game.
- **0.73: the Aschenberg and the zugzwang finale.** Zone `aschenberg` in Chapter 2: `q_ab_prior`, `q_ab_road`,
  `q_ab_gate`, `q_ab_hall`, `q_ab_pit`, `q_ab_zark`, `q_ab_home`, side `sq_ab_song`, `sq_ab_face`. Flags: `quiet_move`
  (+20% Riposte, `riposte_bonus` in `CharacterData.to_fighter`), `gate_*`, `falk_castled`, `book_*`, `zark_beaten`,
  `pawn_*`, `chapter2_complete`.
  Chess: `ChessRules` (FEN, legal moves; no castling or en passant yet), `ChessBoard` (`scripts/ui/chess_board.gd`,
  men from `tools/make_chess.py`). Story lines take `board` (FEN, "" clears it), `move` ("d8c7 e6e7", promotion
  "d7d8Q"), `ask` {moves or any, show, wrong {square or "*"}, replies {move or "*"}} and `card` {over, title, sub};
  a choice step takes `board`; a reward step takes `learned`. test_v73 plays every board through and checks it's legal.
  Enemy key `zugzwang` {at, bite, board, losing, text, tries, move}: the boss can't go below `at` of its health; there it
  is `cornered` (`BattleEngine._corner`, `_turned_back`, `_cornered_turn`) and only falls after a quiet move (one not
  aimed at it). Events `corner`, `waits`, `zugzwang`.
  Maps: NPC `after` [{quest or flag, lines}] replaces its chatter (`CharacterData.chatter_of`); a map's `repainted`
  [{quest, scene}] changes its painting (`scene_of`; `ab_crater_after` is made by `tools/make_crater_after.py`).
  Bounty contracts take `requires`; dungeons take `again`.
  The test runner now fails a test that hits a script error (it used to count as a pass).
  DEVNOTES are read by the player this game is a gift for: never spoil the finale there.
- **0.70.1: battle framing.** `scripts/ui/battle_frame.gd` (`BattleFrame`): `frame(scene, k, size, feet, low, foes)`
  picks how a battle shows its painting: for a screen painting, the row of the floor the feet stand on (`stand`),
  the zoom (so a fighter is as tall as `ScreenActor.scale_at(row, fig_scale)` there) and the view's centre (`cx`),
  trying rows forward, then views out from the centre, then a closer zoom, until `frame_clear` (no fighter's feet in
  a `no_walk` shape, 1..`foes`). Battle-only backdrops use `BACKDROP_FRAMES`. Per-screen overrides: maps.json
  `"battle": {"stand", "cx", "zoom"}`. `fighter_spots(foes)` / `spot_x` place the group across a 16:9 band. Scenery
  takes `zoom`, `frame_stand`, `frame_cx`, `cover_to` (`Scenery.layout`). NPC key `away_during` [[quest, step]]
  hides someone while that quest waits on that step. Tests: `tests/test_v70_1.gd` (floor, coverage, scale, and
  people on a screen keeping apart).
- **0.54.1: painting by script.** `tools/gemini_paint.py` turns every prompt in `docs/art/GEMINI_OVERHAUL.md` into a
  job and paints the jobs through the Gemini CLI with the nanobanana extension (`--via cli`) or the Gemini API
  (`--via api`). Each picture is saved where the cutters look. **If you are an agent with an image tool (Antigravity),
  paint jobs like this:**
  1. Run `python3 tools/gemini_paint.py --batch <batch> --next`. It prints one job as JSON: `prompt`, `template` (the
     picture to paint over, or null), `refs` (style pictures) and `out`.
  2. Generate one picture with your image tool. Give it the template and the refs as input images, and the prompt
     word for word.
  3. Run `python3 tools/gemini_paint.py --done <id> --file <your picture>`.
  4. Repeat until `--next` prints `{}`, or your quota runs out.

  Rules:
  - Never rewrite a prompt.
  - Never paint a job whose `out` file already exists.
  - Never commit an API key.

  Batch order: outfits, trial (the owner then picks a style with `--pick-style`), scenes, gear, creatures, feminine, profile (0.56: every outfit again in strict profile into `art/rig/src_profile/`, plus `capes_p` and `pauldrons_p`).
- **0.53 (done): housekeeping and Alicia.** Teacher Alicia (speaker `alicia`, Abbey garden) and `sq_cats`; Ediccar's new look and `dawn_prayer`. Figures are always painted (`ArtFigure.use_library` and the Settings switch are gone). Each test runs from `seed(hash(test name) + TEST_SEED)`; other generators take `randi()` from it. `tests/fuzz_play.gd` catches script errors through a `Logger`. `tools/build_world.py` and `tools/build_duel_hall.py` were retired: edit `data/maps.json` and `data/duel_hall.json` directly. Names and their sources: `docs/NAMES.md`.
- **0.52 (done): inside jokes I.** Mentor speakers blkpally/ediccar/plaguez (+ blackplaguez) with class-gated side quests (`if_class` on a quest, `CharacterData.quest_for_me`) giving heirlooms in data/heirlooms.json; Duel Hall duellists renamed for chess masters (ids unchanged); scholar NPCs and offstage figures are chatter only.
- **0.51 (done): gold mine and troll.** Kupferberg shows as Goldberg (ids unchanged); copper_king is "The Golden God", revealed through the quest texts; `rod_troll` replaces dire_bear in q_bear; ArtFigure reads appearance `size`.
- **0.50 (done): smarter foes and boss sets.** Engine: `Fighter.immune_to`, `Fighter.guard` (`BattleEngine.guard_of`,
  `GUARD_CUT`), `Fighter.shell` (`raise_shell`, `_stagger`, `SHELL_STATUS` "iron_shell"; the countdown lives in
  `_end_turn`, the forced move is shown as an intent). Phases can carry `"shield"` and summons can carry `"guard"`;
  bounty elites carry `phases` in `data/bounties.json`. Sets: `data/sets.json` + `GearSets` (bonuses enter
  `final_stats`/`talent_mods`; `grant` gives missing pieces first, from `Delve.reward_clear` and `Bounties.claim`).
  Legendary heirlooms: `data/heirlooms.json` is merged by `GameDB`; `Loot.heirloom_drops` is called from
  `apply_battle_result`; see `docs/HEIRLOOMS.md`. Tests `tests/test_v50.gd`, shots `tests/v50_shots.gd`.

### Plan 0.46 → 0.50 (agreed with the owner, December 2026)
Decisions: characters are **rebuilt as a skinned 2D rig** (not patched, not 3D); the new art comes from **Gemini
sheets painted on our templates** (the owner generates them, the agent cuts and rigs); the "Chronicle" whole-UI look is
**on hold**.
- **0.46: clear targeting, stopgap figure fixes, new-rig spec.**
  - Targeting in multi-foe battles: hover highlight on foes, a gold ring at the target's feet, a gold-framed
    **TARGET** nameplate, a "▶ Target: <name> · Tab to switch" line above the action bar, tooltips with damage and hit
    chance against the current target, automatic switch (with a flash) when the target dies, and a one-time tip in the
    first multi-foe fight. Code: `scripts/ui/battle.gd` (`_set_target`, `_place_target_mark`, `_unhandled_input`).
  - Stopgap: a gap/proportion checker for today's figures (`scripts/ui/art_figure.gd`): every part's attach point
    must sit inside its parent in every pose; one weapon scale table; fix the worst floating parts and head/weapon
    sizes.
  - Spec for the new rig in `docs/art/CHARACTER_RIG.md` (canon: about 6.5 heads tall; masculine and feminine master
    bodies; bone list; joint overlaps; grip and helm/cloak sockets; layer order; gear drawn on the body template),
    plus template sheets and Gemini prompts in `docs/art/` (`tools/make_templates.py`).
- **0.47: the new rig.** Godot `Skeleton2D` + `Polygon2D` mesh skinning, the two master bodies, poses and battle
  animations (`data/anims.json`) moved over, and a test that no pose opens a gap.
- **0.48: gear on the new rig.** Armour tiers, helmets, cloaks; weapons in fixed hand grips with a size table; the
  paper doll and equipment screen on the new rig.
- **0.49: everyone on the new rig.** NPCs, duellists and creatures; animation timing; painted and woodcut finishes.
- **0.50: content milestone.** A second dungeon and a dungeon map; boss gear sets (2- and 4-piece bonuses) so bosses
  are worth re-fighting; Duel Hall class trials.

1. **Art:** `docs/art/GEMINI_OVERHAUL.md` holds every Gemini prompt (outfits, scenes, gear, creatures). The game and
   the cutters are ready; the paintings are the owner's to generate.

### Releases (0.62)
Windows and Mac apps are built by `.github/workflows/release.yml` on push to `main` whenever
`project.godot`'s `config/version` has no GitHub Release yet. Bump that version with every DEVNOTES heading
(`tests/test_v62.gd` enforces it); the workflow runs the tests, exports both presets and publishes
`Zugzwang-<version>-Windows.zip` / `-Mac.zip` with the version's DEVNOTES as release notes.
