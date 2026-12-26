# The character rig: skinned bodies (0.54)

## The problem
The figures of 0.33–0.53 are cut-out parts, each pinned at one point. The parts were painted on different sheets, so
they barely overlap at the joints, and gaps open when a joint bends. 0.46 added a stopgap: `ArtFigure._seat_joints`
pushes elbows, wrists, knees, ankles and grips a few units into the parent's paint.

## The fix
0.54 skins the body inside `ArtFigure` (`scripts/ui/art_figure.gd`). The 0.47 plan for a separate
`Skeleton2D`/`Polygon2D` figure (`RigFigure`) was dropped. Instead, ArtFigure keeps its joints, poses, clips,
reactions and API, and only the way the body is drawn changes:

- **A body set** dresses the torso and skirt, both arms and both legs. It is five continuous paintings (layers):
  back arm, back leg, body, front leg and front arm.
- **Each layer is a grid mesh.** Every vertex is weighted to two of the figure's own joints. An elbow bend stretches
  the paint between the upper arm and the forearm instead of opening a gap.
- **Drawing:** the mesh is skinned on the CPU in `_draw` (linear-blend skinning, about 0.4 ms a frame for the largest
  set) and drawn with `RenderingServer.canvas_item_add_triangle_array`. Triangles are split per joint and drawn at that
  joint's depth, so the sword still sits between the forearm and the fist, and the far arm stays behind the body.
- **What stays as parts:** the head, hair, beard, headgear, cloak, shoulder guards, weapons and off-hand items, from
  the painted part library, as before.
- **Colours:** like the part library, each layer carries grey tone layers for the MAIN, ACCENT and skin keys, tinted
  by the look's body, trim and skin colours.
- **Setting:** Settings → Visuals → *Skinned figures* (`rig_bodies`, on by default). Off draws the old parts.

### How a set is laid onto the rig (`ArtFigure._skin_binds`)
- **Limb segments** (the torso, upper arm, forearm, thigh and shin) are laid from their joint to the child joint. The
  painted bone is stretched to the rig's length and keeps its painted width.
- **Ends** (the fist, the foot and the skirt) keep their painted size and point along a fixed direction in the joint's
  frame.
- `_seat_joints` still runs on the drawn parts first, so the joints sit where the composite expects them.

### Which set a figure wears (`ArtFigure.skin_set_for`)
Names are `<armor>_t<tier>_<build>` (an outfit sheet from Gemini) or `<armor>_<build>` (composed from the painted
library). The lookup order is:
1. the figure's own build, by tier (the same tier, then lower, then higher);
2. the other build, by tier, slimmed or widened by `CROSS_BUILD_W`;
3. the composed set for the build, then for the other build.

A tier-2 Gemini plate set therefore also dresses tier-0 and tier-1 plate until their own sheets arrive.

## Making sets

### Interim: composed from the painted library (`--library`)
```
godot --headless --path . -s res://tests/dump_rig_rest.gd     # where every part sits at rest -> art/rig/src/library_rest.json
python3 tools/cut_rig.py --library                            # -> assets/art/rig/<armor>_<m|f>.json + PNGs
```
This lays each armour's painted parts at rest into one picture per layer. It composites them in premultiplied
colour, with the same warp and scale the game uses. It builds the meshes and weights, and records which part owned
each pixel, so the triangles go to the right joints.

### From Gemini: outfit sheets
- **Templates:** `art/rig/templates/outfit_m.png` and `outfit_f.png`, written by `tools/make_rig_templates.py`.
  - Each has three grey pieces on flat green: **BODY** (neck to hem, no head), **ARM** (straight, fist closed) and
    **LEG** (straight, foot pointing right).
  - Landmarks are fractions of each piece's height and are listed in `outfit.json`: neck, hip and hem; shoulder,
    elbow, wrist and fist; hip, knee and ankle.
- **Prompts:** `docs/art/GEMINI_OVERHAUL.md`, batch 1.
- **Cutting:**
  1. Save a painted sheet as `art/rig/src/<armor>_t<tier>_<m|f>.png`.
  2. Run `python3 tools/cut_rig.py`, then `godot --headless --path . --import`.

  The cutter:
  - finds the three pieces (by area: body, then leg, then arm);
  - bridges thin breaks such as a copied guide line;
  - measures the sheet's scale from the arm and leg;
  - places the landmarks and builds the set.

  Help for a stubborn sheet goes in `art/rig/sheets.json`: a seed pixel per piece (`at`), moved landmarks, or
  `px_per_unit`.
- **Self-test:** `python3 tools/cut_rig.py --selftest` paints a synthetic sheet from the template, moves and scales
  its pieces, and checks that the cut bones come out at the rig's lengths.

### Mesh details (`tools/cut_rig.py`)
- A grid of 20 px cells clipped to the painted alpha, with 4 px per rig unit.
- Each vertex gets the two nearest bone segments. The weights are 1/(d + 12)^4, normalised, and the second weight
  is dropped below 0.03.
- Triangles go to the joint that owns most of their pixels (library), or to the nearest segment (sheets).

### Fitting the pieces to each other (0.72.4)
- `art/rig/sheets.json`, `"profile"` → `socket` names the painted shoulder of each sheet. `tools/cut_rig.py` fills
  painted armholes there, removes painted neck stumps, chins and legs under the hem, and writes the set's `fit`: the
  shoulder, the chest's front and back at that height, and the collar's top edge.
- `ArtFigure._fit_body` hangs the arms on that shoulder (the far one hidden behind the chest) and seats the head by that
  collar: the neck goes down inside it, drawn behind it, and the chin stays just clear of its edge.
- Heads end in a straight neck (`neck_column` in `tools/cut_parts.py`), not a flared bust.
- After a repaint, set the sheet's `socket` again, with `"heal": false` if the shoulder is painted closed, and drop the
  `neck`, `wipe`, `hem_y` and `leg_from` made for the old picture.

## Proportions
Every humanoid is about 6.5 heads tall. The rig lengths, in units, are:

| Segment | Length |
|---|---|
| upper arm → forearm | 50 |
| forearm → fist | 46 |
| thigh → shin | 64 |
| shin → foot | 60 |
| pelvis → head joint | 104 |

Builds differ in width (`BUILD_SHAPES`, and the template's `BUILDS`). A feminine figure is 0.97 the height.

## Tests
- `tests/test_v54.gd`:
  - every armour and build has a set;
  - the meshes are well formed: weights sum to 1, triangles use only known vertices, the pictures exist;
  - figures wear meshes in place of parts, with the weapon between the forearm and the fist;
  - skinned and part figures are the same height, and the feet stay on the ground;
  - no clip stretches a triangle edge past 2.5 times its length;
  - the fist stays on the grip;
  - a masculine set slims onto a feminine figure;
  - the Settings switch exists.
- **Shots:** `tests/v54_shots.gd` puts part-drawn and skinned figures side by side in four poses, with a close-up.
