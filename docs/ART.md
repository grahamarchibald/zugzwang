# Art direction and pipeline

**Direction (chosen):** dark painterly fantasy: moodier, WoW-like palette, deeper colours, softer outlines, metal and
leather that read as materials. Layout and presentation borrow from EpicDuel (big fighters, corner nameplates, two rows
of square skill icons, a Momentum bar along the bottom), but none of its art, icons or UI.

**Route (chosen):** vector parts. Each character is a set of SVG parts (torso, head, upper arm, forearm, hand, thigh,
shin, boot, weapon, shield, cape…) hung on a simple rig. Gear swaps by swapping parts. Anyone can open a part in
Inkscape, Illustrator or Affinity and redraw it.

**Style (chosen): B · Oil Painting.** Soft coloured edges instead of black outlines, smooth light across each form, a
warm key light from the upper left, cool shade, and a cool rim light from behind. The starting town and the overworld
follow a coastal-harbour mood: cliff terraces, slate-blue and terracotta roofs, ink-and-wash parchment.

## Figures (in the game)

![Battle figures](art/figures_enemies.jpg)

`tools/make_art.py` writes every figure part in style B:

- `art/figures/humanoid/`: the shared humanoid rig's parts in four outfits (`*_plate`, `*_leather`, `*_cloth`, and
  `*_homespun`: the starting linen shirt, leather britches and boots),
  the head, hair, headgear (`gear_helm`, `gear_crown_helm`, `gear_hood`, `gear_hat`, `gear_straw`, `gear_scarf`),
  weapons (`weapon_sword`, `_training_sword`, `_mace`, `_club`, `_dagger`, `_scythe`, `_staff`, `_wand`, `_branch`) and off-hands (`off_shield`,
  `off_tome`, `off_dagger`).
- `art/figures/<creature>/`: wolf, jackal, bear, golem, warden, burrowkin, scarecrow.
- `art/figures/rigs.json`: the rigs (joints, rest angles, draw order, which joint swings in an attack) and the recolour
  palette.
- `assets/art/figures.json`: all of the above in one file, which the game reads (`scripts/ui/art_figure.gd`).

**Recolouring.** Parts are drawn in default colours. Colours that follow the character are tied to a slot:

| Slot | Default | Comes from |
|---|---|---|
| skin | `#cc946e` | character creation |
| hair | `#4a2d1b` | character creation |
| body | `#7f8a98` (plate), `#6a4a30` (leather), `#3e4a7a` (cloth) | the armour's colour; a creature's `color` (fur `#65605c`, stone `#7a756a`, mole `#7a6a50`, coat `#6a5a3a`) |
| trim | `#7e2420` | the class (tabard, cape, hems) |
| main | `#aab4c0` | the weapon's colour |
| off | `#203860` | the off-hand's colour |

Shades of a slot colour (the lit side, the shadow, the rim light, the outline) are listed in the palette with the recipe
that made them, so a red-armoured captain gets red highlights and red shadows. Any other colour (gold, leather straps,
wood, eyes) stays as drawn.

**Editing a part.** Open any SVG in `art/figures/` in Inkscape, Illustrator or Affinity and redraw it, keeping the joint
at (0, 0) (see below) and using the slot defaults above for anything that should follow the character's colours. When
you run the game from the Godot editor, `art/figures/*.svg` is read directly, so the change shows up on the next run.
Run `python3 tools/make_art.py --bundle` to pack your edits into `assets/art/figures.json` for exported builds. (Running
`make_art.py` without `--bundle` regenerates every part and overwrites hand edits.)

**Checking.** `tests/render_figures.gd` draws every class, gear combination and enemy, plus attack, hit and death poses:

![Heroes and gear](art/figures_heroes.jpg)

## Battle backdrops

![Battle backdrops](art/backdrops.jpg)

`tools/make_backdrops.py` paints the seven battle scenes in style B: `meadow` (Thornvale at golden hour), `town` (the
Mühlbach harbour at dusk, also behind the main menu), `forest` (Eichwald), `cave` (the Kobolds galleries),
`fields` (Greyfield and the Dustreach), `ruins` (the old chapel) and `crypt` (the Choir Crypt). It writes
`art/backdrops/<scene>.svg` (the editable source) and bundles them into `assets/art/backdrops.json`.

- Canvas 1280 × 900. The fighters' feet go on the **stand line, y = 635** (the painted road). The game scales the
  painting to cover the battle area and shifts it so the stand line meets the fighters' feet, so on a 16:9 screen
  about y 180–900 shows, and everything below y ≈ 650 sits behind the action bar. The extra sky at the top is for
  taller screens.
- Keep the band between the fighters (x ≈ 280–1000, y ≈ 270–640) calm; busy detail goes at the sides.
- Editing: as with figures, the editor reads `art/backdrops/*.svg` directly; run
  `python3 tools/make_backdrops.py --bundle` to pack your edits for exported builds (without `--bundle` it repaints
  every scene and overwrites hand edits).
- Godot's SVG renderer (ThorVG) skips SVG filters and text, and it can drop a filled path built from one long, nearly
  flat curve that bends both ways; split such a curve into several shorter ones.

## Exploration screens

![Eight of the nineteen screens](art/scenes.jpg)

Exploring happens on side-on painted screens (1280 x 900), one painting per screen: Saint Wendel's Abbey, Mühlbach's gate,
market square, quay and inn, the Kupferberg mine, Dornfeld's farms, Eichwald and Möwenspitz with its sea cave
and the wreckers' Hold.

- The layout (floor band, doors, edges, people, foes) lives in `tools/build_world.py`; run it to write
  `data/maps.json`. The paintings are in `tools/make_scenes.py`, one function per screen built from shared layers
  (sky, sea, hills, tree lines; cobbles, flagstones, planks, grass, rock floors; façades, timber frames, windows, doors,
  arches, stairs; barrels, crates, fences, lanterns, signposts; forest and cave backs). It reads door rectangles from
  the layout, so a painted door always sits where the game puts the clickable one.
- `python3 tools/make_scenes.py [ids]` repaints `art/scenes/<id>.svg`; add `--bundle` to pack them into
  `assets/art/scenes.json` for exported builds.
- To check a painting against its layout: `SCENE_GUIDES=1 SHOT_DIR=/tmp/s godot --headless --path . -s
  res://tests/render_scenes.gd` draws the floor band, doors, people (green), foes (red) and story fight spots (magenta)
  over each screen.
- The floor band sits between canvas y 640 and 790 (the cellar and cave start nearer the wall); characters are drawn
  a little bigger nearer the front. The world view keeps the bottom of the painting on screen and crops the sky on
  wide or short windows.
- Battles on a screen use that screen's painting as their backdrop.
- **Finish.** `CLEAN` in `tools/make_backdrops.py` sets how much loose brushwork the scenes and battle backdrops get
  (`count` and `alpha` multipliers; strokes at alpha 0.3 or more draw things like wheat and moss and are left alone).
  Lower it for a smoother, cleaner look; raise it toward 1 for the older, rougher oil texture. The paper grain over
  every screen is in `UiKit.PAPER_SHADER`.

## Skill icons

![Skill icons](art/icons.jpg)

`tools/make_icons.py` paints one 64 × 64 icon per glyph in style B: a steel frame, a dark ground lit from the upper
left in the glyph's colour family (steel, fire, frost, holy, arcane, life, blood, earth, guard), and the glyph shaded
like the figures. It writes `art/icons/<glyph>.svg` and bundles them into `assets/art/icons.json`.

- Skills map to glyphs in `SkillIcon.GLYPHS` (`scripts/ui/skill_icon.gd`); several skills can share one, talents pick
  one from what they modify, and enemy moves in the intent row use the same set. A skill with no entry gets one from
  its first effect (heal, holy, magic or physical damage).
- The game rasterizes each icon at the size it is shown (28 px in the intent row, 44–64 px on the action bar, larger
  on the talent tree), greys it when it can't be used and veils it with the turns left on a cooldown. A glyph with no
  SVG falls back to the old inked vector glyph.
- Editing: as with figures, the editor reads `art/icons/*.svg` directly; run `python3 tools/make_icons.py --bundle`
  to pack your edits (without `--bundle` it repaints every icon and overwrites hand edits). To add a glyph, add it to
  `ICONS` in the tool and to `GLYPHS`/`TINTS` in `skill_icon.gd`. `tests/render_icons.gd` draws the sheet above.

## Style test

`tools/make_style_test.py` draws the same hero, wolf, forest backdrop, five skill icons and a nameplate in three
treatments; `tests/style_board.gd` rigs the parts in Godot and renders them.

![Style board](style_test/style_board.jpg)

| Variant | Look | Close-up |
|---|---|---|
| **A · Gilded Ink** | Bold dark outlines, banded light, gold trim. Closest to EpicDuel's legibility, in deeper colours. | [battle](style_test/style_a_gilded_ink.jpg) |
| **B · Oil Painting** | Soft coloured edges, smooth light, a cool rim light from the moon and a warm key light. The most WoW-like. | [battle](style_test/style_b_oil.jpg) |
| **C · Grim Engraving** | Heavy black ink, hatched shadows, ash-grey palette with ember accents. The darkest. | [battle](style_test/style_c_engraving.jpg) |

Heroes side by side: [style_heroes.jpg](style_test/style_heroes.jpg).

Roll-out order for B: battle figures (done) → battle backdrops (done) → the harbour town and overworld (done) → skill
icons (done) → side-on exploration screens and the HUD bar (done).

## How the parts work

- One SVG per part, drawn **with its joint at (0, 0)**: a thigh hangs down from the hip at (0, 0), a sword's grip
  centre is at (0, 0). Moving the drawing around the origin moves it around the joint.
- The rig (`rigs.json`; `manifest.json` in the style test) lists every joint: its parent, where its joint sits on the parent (`at`), its rest rotation in degrees
  (`rot`), its draw order (`z`) and whether it is on the far side (`back`, drawn darker).
- The game rasterizes each SVG at the size it is shown (sharp at any window size) and builds the rig at runtime.
- Facing: figures are drawn facing right; enemies are mirrored.

Style-test folders: `art/style_test/<variant>/` holds `hero/`, `wolf/`, `icons/`, `backdrop.svg`, `nameplate.svg` and
`manifest.json`. Godot ignores the folder (`.gdignore`); the style board reads the SVGs directly.

## Battle animation

Combat motion is data, separate from the drawings, so it survives a restyle: redraw the parts and every move still
works. Three pieces:

- **Clips** (`data/anims.json` → `clips`, played by `ArtFigure.play_clip`): keyframed poses on the rig's joints. A key
  lists degrees added to joints' rest angles, plus `x` / `y` (a step, a hop), `lean` (the whole body), `flip` (a spin)
  and `aim` (point the weapon on screen: 0 = up, 90 = forward, whatever its angle in the hand). Clips start and end at
  rest; `hits` mark when a blow lands or a spell leaves the hand, `dash` runs at the target, `trail` draws the weapon's
  swoosh. Four-legged rigs use `name@quad` versions.
  - Weapons: `slash`, `bash`, `cleave` (heavy, overhead), `thrust`, `flurry` (2–4 quick hits), `whirl` (spin), `sweep`
    (scythe), `kick`, `shield_bash`, `shoot` / `shoot_aimed` / `shoot_volley` (bow).
  - Spells: `cast_push` (bolts), `point` (wand flicks, hexes), `cast_raise` (big spells from above), `channel`
    (missiles, beams), `throw`.
  - Self: `buff` (a roar), `heal` (prayer, then arms up), `guard`, `drink`, `evade`.
  - Reactions: `hit`, `hit_heavy` (stagger), `block`, `evade`, `charge` (held while winding up), `victory` (held).
  - Beasts: `bite`, `pounce`, `maul` (the bear rears), `howl`.
- **Families** map each weapon to its clips (`blade`, `blunt`, `dagger`, `reaper`, `bow`, `staff`, `wand`, `fist`,
  `quad`): a skill can ask for a role (`@attack`, `@heavy`, `@multi`, `@stab`, `@cast`) and gets the right swing for
  whatever its user holds. A Mage's Strike bashes with the staff; a Hunter's Strike looses an arrow.
- **Effects** (`scripts/ui/battle_fx.gd`, presets in `anims.json` → `fx`): projectiles (orb, shard, missile, arrow,
  blob, rock, hammer, hex sigil, thorn, crescent moon, phoenix), beams (light, drain), strikes from above (pillar,
  lightning, hammer, rockfall), ground effects (frost nova, consecration glow, roots, ice spikes, dust), impacts (slash,
  pierce, crush, bite, claw, fire, frost, arcane, holy, shadow, hex, splash, thorns, blood, lightning, stun) and caster
  effects (motes, aura, bubble, ice block, roar, flames, sparks, gather, pillar). All drawn in code with simple
  particles: no textures, so they follow whatever palette a restyle picks.

`anims.json` → `skills` gives every class, spec and talent skill its own clip and effect (Fireball: `cast_push` +
`fire_bolt`; Donnerkeil: `cast_raise` + lightning from the sky). Skills not listed get a default from their tags and
damage kind. Damage-over-time ticks show their status (`dots`: embers for Burning, bubbles for Poison, drops for a
bleed). The battle screen sequences it all (`battle.gd` → `_skill_visual`): the clip, a dash for melee, the hand glow
while a spell gathers, the projectile, the impact on a hit (an evade on a dodge, a raised guard on a block), a stagger
on big hits, and a held pose while the enemy winds up.

To check motion without playing: `tests/anim_sheet.gd` (every clip as a strip of poses), `tests/fx_sheet.gd` (every
effect frozen mid-flight) and `tests/battle_anim_shots.gd` (chosen skills filmed in a real battle, four frames each).
`tests/test_anims.gd` checks the data: every skill resolves to a clip and an effect, every clip's keys and hits are in
order, the thrust really points the blade at the enemy.

## How to help with art

1. **References**: put them in `art/reference/` (not committed to git, since they may be copyrighted) or attach them
   in chat, grouped by purpose: characters, settings, UI, palette. For each one, a line on what to take ("the
   shoulder armour shapes", "this dusk palette") and what to avoid.
2. **Your own parts**: redraw any part SVG and keep the joint at (0, 0). Bold outlines and gradients both work; avoid
   SVG filters (blur, drop shadow) and text, which the game's renderer does not support. Clip paths, gradients and
   transparency are fine.
3. **Feedback on a test**: name the variant and what to change ("C, but less hatching on faces").
