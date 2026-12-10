# Art direction and pipeline

**Direction (chosen):** dark painterly fantasy: moodier, WoW-like palette, deeper colours, softer outlines, metal and
leather that read as materials. Layout and presentation borrow from EpicDuel (big fighters, corner nameplates, two rows
of square skill icons, a Momentum bar along the bottom), but none of its art, icons or UI.

**Route (chosen):** vector parts. Each character is a set of SVG parts (torso, head, upper arm, forearm, hand, thigh,
shin, boot, weapon, shield, cape…) hung on a simple rig. Gear swaps by swapping parts. Anyone can open a part in
Inkscape, Illustrator or Affinity and redraw it.

## Style test: pick one

`tools/make_style_test.py` draws the same hero, wolf, forest backdrop, five skill icons and a nameplate in three
treatments; `tests/style_board.gd` rigs the parts in Godot and renders them.

![Style board](style_test/style_board.jpg)

| Variant | Look | Close-up |
|---|---|---|
| **A · Gilded Ink** | Bold dark outlines, banded light, gold trim. Closest to EpicDuel's legibility, in deeper colours. | [battle](style_test/style_a_gilded_ink.jpg) |
| **B · Oil Painting** | Soft coloured edges, smooth light, a cool rim light from the moon and a warm key light. The most WoW-like. | [battle](style_test/style_b_oil.jpg) |
| **C · Grim Engraving** | Heavy black ink, hatched shadows, ash-grey palette with ember accents. The darkest. | [battle](style_test/style_c_engraving.jpg) |

Heroes side by side: [style_heroes.jpg](style_test/style_heroes.jpg). Mixing is fine ("B's shading with A's outlines").

Once a variant is picked, it is rolled out in this order: battle backdrops → battle figures (all classes, gear parts,
enemies) → skill icons → HUD frames → map tiles and props. The generator is only for the test: the chosen variant's
SVGs become the hand-editable source files.

## How the parts work

- One SVG per part, drawn **with its joint at (0, 0)**: a thigh hangs down from the hip at (0, 0), a sword's grip
  centre is at (0, 0). Moving the drawing around the origin moves it around the joint.
- `manifest.json` lists every part: its parent, where its joint sits on the parent (`at`), its rest rotation in degrees
  (`rot`), its draw order (`z`) and whether it is on the far side (`back`, drawn darker).
- The game rasterizes each SVG at the size it is shown (sharp at any window size) and builds the rig at runtime.
- Facing: figures are drawn facing right; enemies are mirrored.

Folders: `art/style_test/<variant>/` holds `hero/`, `wolf/`, `icons/`, `backdrop.svg`, `nameplate.svg` and
`manifest.json`. Godot ignores the folder (`.gdignore`); the style board reads the SVGs directly.

## How to help with art

1. **References**: put them in `art/reference/` (not committed to git, since they may be copyrighted) or attach them
   in chat, grouped by purpose: characters, settings, UI, palette. For each one, a line on what to take ("the
   shoulder armour shapes", "this dusk palette") and what to avoid.
2. **Your own parts**: redraw any part SVG and keep the joint at (0, 0). Bold outlines and gradients both work; avoid
   SVG filters (blur, drop shadow) and text, which the game's renderer does not support. Clip paths, gradients and
   transparency are fine.
3. **Feedback on a test**: name the variant and what to change ("C, but less hatching on faces").
