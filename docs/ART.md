# Art direction and pipeline

**Direction (chosen, 0.32): W · Bilderbogen.** The figures look like a hand-coloured woodcut or a broadsheet print
(Bilderbogen): brown-black ink outlines, flat colour, a darker strip along each form's far side with ink hatching in it,
a pale edge on the lit side, a little print grain, and gold, embroidery and heraldry on finer gear. Germanic in dress:
tunics to the knee with embroidered hems, mail hauberks, surcoats with a cross pattée, sallets (Schaller) and nasal
helms, the hooded Gugel with its dagged shoulder cape, star-strewn robes, plank round shields and heraldic heaters with
an eagle. The look came from the owner's contact sheets (late-medieval costume plates).

Layout and presentation borrow from EpicDuel (big fighters, corner nameplates, two rows of square skill icons, a
Momentum bar along the bottom), but none of its art, icons or UI. The battle backdrops, screens and icons are still
in the earlier painted style (B · Oil Painting, below); they are next in line for the woodcut treatment.

**Route:** vector parts. Each character is a set of SVG parts (torso, head, upper arm, forearm, hand, thigh, shin, boot,
weapon, shield, cape…) hung on a simple rig. Gear swaps by swapping parts. Anyone can open a part in Inkscape,
Illustrator or Affinity and redraw it.

### Gear tiers

![Armour tiers](art/figures_tiers.jpg)

Armour, headgear, weapons and off-hands come in three finishes, chosen from the item (`ArtFigure.gear_tier`): **plain**
(level 1–3, common), **trimmed** (level 4+ or rare) and **ornate** (level 8+ or epic). Foes with a paper-doll look get
the tier of their level.

| | Plain | Trimmed | Ornate |
|---|---|---|---|
| Plate | mail hauberk, nasal helm with mail aventail, plank round shield | surcoat with a cross over mail, plate arms and legs, sallet, heater with a bend | gold-edged cross, embroidered hem, cape with a gilt border, plumed sallet, eagle shield |
| Leather | quilted gambeson | studded jerkin with laced front, tabbed skirt, bracers | long coat with gold stitching and buttons |
| Cloth | plain wool robe, rope belt | coloured borders, leather belt | star-strewn robe, embroidered borders, mantle, starred hat |
| Cloak | homespun under a travelling cloak | | cloak strewn with crosses, gilt hem and clasp |

Parts are named `<joint>_<armor>` (plain), `<joint>_<armor>_t1` and `_t2`; the game uses the highest tier drawn up to
the gear's own, and a missing plain part means nothing shows (a mail shirt has no shoulder plate or cape).

`tests/render_closeup.gd` draws heroes at twice battle size on paper and on dark ground (`CLOSE_SET=tiers` for the
table above).

## Figures (in the game)

![Battle figures](art/figures_enemies.jpg)

`tools/make_art.py` writes every figure part in style W:

- `art/figures/humanoid/`: the shared humanoid rig's parts in four outfits (`*_plate`, `*_leather`, `*_cloth`, and
  `*_homespun`: the starting linen shirt, leather britches and boots),
  the head, hair, headgear (`gear_helm`, `gear_crown_helm`, `gear_hood`, `gear_hat`, `gear_straw`, `gear_scarf`),
  weapons (`weapon_sword`, `_training_sword`, `_mace`, `_club`, `_dagger`, `_scythe`, `_staff`, `_wand`, `_branch`) and off-hands (`off_shield`,
  `off_tome`, `off_dagger`).
- `art/figures/<creature>/`: wolf, jackal, bear, golem, warden, burrowkin, scarecrow.
- `art/figures/rigs.json`: the rigs (joints, rest angles, draw order, which joint swings in an attack) and the recolour
  palette.
- `assets/art/figures.json`: all of the above in one file, which the game reads (`scripts/ui/art_figure.gd`).

**Drawing primitives** (in `make_art.py`): `s` a shaded shape (flat colour, shadow strip, hatching, grain, ink
outline; kinds `cloth`, `metal`, `fur`), `sp` the same without grain (faces), `l` a line (ink for seams, own colour
over ink for gold and rope), `lc` a coloured thread, `st` a stitched line, `ql` quilting or planks (parallel lines),
`pat` motifs strewn on cloth (`star`, `cross`, `lozenge`, `trefoil`, `lily`, `dot`), `mail` ring mail, `e` an ellipse,
`g` a glow.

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

- The layout (floor band, doors, edges, people, foes) lives in `data/maps.json`, edited by hand since 0.53. The paintings are in `tools/make_scenes.py`, one function per screen built from shared layers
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

In 0.9 the same hero, wolf, forest backdrop, five skill icons and a nameplate were drawn in three treatments and
rendered side by side (the generator and board were removed in 0.53, once style B had shipped).

![Style board](style_test/style_board.jpg)

| Variant | Look | Close-up |
|---|---|---|
| **A · Gilded Ink** | Bold dark outlines, banded light, gold trim. Closest to EpicDuel's legibility, in deeper colours. | [battle](style_test/style_a_gilded_ink.jpg) |
| **B · Oil Painting** | Soft coloured edges, smooth light, a cool rim light from the moon and a warm key light. The most WoW-like. | [battle](style_test/style_b_oil.jpg) |
| **C · Grim Engraving** | Heavy black ink, hatched shadows, ash-grey palette with ember accents. The darkest. | [battle](style_test/style_c_engraving.jpg) |

Heroes side by side: [style_heroes.jpg](style_test/style_heroes.jpg).

Roll-out order for B: battle figures (done) → battle backdrops (done) → the harbour town and overworld (done) → skill
icons (done) → side-on exploration screens and the HUD bar (done).

## Painted parts

Humanoid figures are painted pieces, generated with Gemini and hung on the same rig as the SVG parts, so every
animation plays unchanged. Settings → Visuals → "Painted figures" switches back to the drawn figures. `PAINTED=lib`
or `PAINTED=off` overrides the setting for one run.

<img src="art/painted_library.jpg" width="640">

<img src="art/painted_poses.jpg" width="640">

**What is painted (phase 1):**
- the homespun clothes, which the traveller's cloak outfit also wears
- the cloak
- the trimmed robe, studded leather, and surcoat over plate
- both heads, all 18 hairstyles (8 original plus 10 composed by `tools/make_hair.py`), the four beards
- the sallet, the crown helm, the hood and the wizard's hat

Plain and ornate gear borrow the trimmed pieces, so styles don't mix. Weapons, shields and creatures are still
drawn.

**The pipeline:**

1. `python3 tools/make_templates.py` writes `art/painted/templates/<sheet>.png`: each outfit's drawn parts as grey
   silhouettes on flat green, at one scale.
2. Gemini paints over them with the prompts in `art/painted/PROMPTS.md`. Results go in `art/painted/src/<sheet>.jpg`.
3. `art/painted/library.json` says which painted piece is which drawn part. Gemini rearranges the page, so each piece
   is named by a pixel on it (`at`). Options per piece:
   - `fit`: how it is laid onto the drawn part's outline. `h` matches the height (limbs, cloak). `w` matches the
     width (heads, hair, helmets). `box` stretches to the box (torsos, skirts, boots, shoulders). `hole` matches the
     height, then puts the fist's hole on the weapon grip.
   - `crop` trims mannequin knobs, e.g. the ball on top of a skirt.
   - `fill` paints over a three-quarter torso's open armhole.
   - `dx`, `dy` and `s` nudge a piece.
   - `slots` picks which look colour tints a key.
4. `python3 tools/cut_parts.py --library` cuts everything into `assets/art/painted/lib/` and `lib.json`. ArtFigure
   swaps a drawn part for its painted twin (`ArtFigure.library_twin`).
5. `python3 tools/make_hair.py` composes painted parts for the ten additional hairstyles (`sheet = "composed"`) directly
   from the 12 original painted hair PNGs by cropping, strand-edge masking with inked cut contours, warping, scaling,
   rotating, mirroring and layering, and updates only its own entries in `lib.json` (repeatable; never alters originals).
6. Check it with `CLOSE_SET=library` in `tests/render_closeup.gd`: drawn above painted, then painted mid-move.

**Recolouring:**
- Gemini paints dyeable cloth cobalt blue (MAIN), trim magenta (ACCENT), and hair and beards grey. Heads and bare
  hands are skin.
- The cutter saves each key as a grey tone layer next to the piece.
- The game draws the piece, then each layer tinted by the look's colour: MAIN with body, ACCENT with trim, hair
  with hair, skin with skin. The cloak swaps MAIN to trim, the cloak colour.
- The hatching survives because the layer keeps the painting's light and dark.

The paladin pilot (`art/painted/sets.json`, `CLOSE_SET=painted`) was hand-measured. It stays as an example of the
older per-set mode.

<img src="art/paint_templates.jpg" width="640">

## Skinned bodies and the Gemini overhaul (0.54)

- Bodies (torso, skirt, arms and legs) are skinned meshes that bend at the joints without gaps; heads, hair, gear and
  weapons stay painted parts. How it works: [art/CHARACTER_RIG.md](art/CHARACTER_RIG.md).
- Every Gemini prompt for the overhaul (outfit sheets, scenes, weapons and gear, creatures) is in
  [art/GEMINI_OVERHAUL.md](art/GEMINI_OVERHAUL.md). Painted scenes go in `art/gemini/scenes/` and are cut by
  `tools/cut_scene.py` into `assets/art/painted_scenes/`, which the game prefers over the vector paintings.

## How the parts work

- One SVG per part, drawn **with its joint at (0, 0)**: a thigh hangs down from the hip at (0, 0), a sword's grip
  centre is at (0, 0). Moving the drawing around the origin moves it around the joint.
- The rig (`rigs.json`; `manifest.json` in the style test) lists every joint: its parent, where its joint sits on the parent (`at`), its rest rotation in degrees
  (`rot`), its draw order (`z`) and whether it is on the far side (`back`, drawn darker).
- The game rasterizes each SVG at the size it is shown (sharp at any window size) and builds the rig at runtime.
- Facing: figures are drawn facing right; enemies are mirrored.
- **Body proportions (`ArtFigure.BUILD_SHAPES`).** Humanoids take per-build proportions (`"m"` and `"f"`, missing build
  means `"m"`; skipped for creatures and custom painted sets) from one table in `scripts/ui/art_figure.gd`:
  - `height` scales the whole rig uniformly about the feet (`y = 0`), keeping feet on the ground line (`f` is 0.97).
  - `offsets` nudge shoulder and hip joints in art units so arms and legs stay connected across every animation clip.
  - `scale` widens or slims individual limb/pauldron/collar boxes in local space at draw time without scaling joint
    nodes, so child parts (hands, weapons, shields, head, hair, helmets, boots) are never stretched or sheared.
  - `warp` maps joint-local `y` to horizontal width scale around `cx` for `torso`, `tabard` and `cape`, drawn as a
    12-strip column of textured quads (`draw_polygon`) so every armour type and tier tapers naturally in both drawn and
    painted modes.
  - Under headgear, `ArtFigure.FLAT_UNDER_HELM` swaps crown-height styles to a flat front (`cropped` or `flat_sleek`) so
    nothing pokes through helmets, hoods, hats or scarves while back hair still shows beneath the rim.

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
