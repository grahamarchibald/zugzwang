# The character rig (0.47–0.49): spec and painting guide

The figures from 0.33–0.46 are cut-out parts, each pinned at one point. Parts were painted on different sheets, so
they barely overlap at the joints and gaps open when a joint bends. 0.46 adds a stopgap: `ArtFigure._seat_joints`
pushes elbows, wrists, knees, ankles and grips a few units into the parent's paint. The real fix is this new rig.

## Goals
- **No gaps, by construction.** Joints bend a skinned mesh, not two separate pictures.
- **One canon.** Every humanoid is 6.5 heads tall. Heads, hands and weapons are sized from that canon, never one by
  one.
- **Gear that fits.** Armour is painted on the same template as the body, so it bends with the body. Weapons and
  shields sit in fixed hand grips.
- **Two builds,** masculine and feminine, with different widths and slightly shorter legs for the feminine build. The
  same bones and sockets serve both.

## Canon proportions (side view, facing right; 1 head = 150 px on the templates)
| Landmark | Heads from the top |
|---|---|
| Chin | 1.0 |
| Shoulder socket | 1.3 |
| Hip socket | 2.9 (feminine 3.0) |
| Knee | 4.55 |
| Ankle | 6.1 |
| Sole | 6.5 |

Segment lengths and widths are in `tools/make_rig_templates.py` (`BUILDS`). The sheets' JSON files give the exact
pixel positions.

## Layers and bones
The figure is drawn in five layers, back to front:

| Layer | Bones | Notes |
|---|---|---|
| back arm | upper_arm, fore_arm, hand | darker (behind the body); offhand grip in the fist |
| back leg | thigh, shin, foot | |
| body | spine, neck, head | torso, neck and bald head as one piece; hair, beards and headgear ride on `head` |
| front leg | thigh, shin, foot | |
| front arm | upper_arm, fore_arm, hand | main-hand grip in the fist |

- Each layer is one `Polygon2D` with a mesh, weighted to its bones (`Skeleton2D`). A joint's vertices are shared by
  both bones, so bending stretches the paint instead of splitting it.
- **Overlap rule:** paint runs on past every joint by 0.18 head (the short dashed line on the templates), and the
  ends of limbs are round. The arm layers overlap the body at the shoulder socket; the leg layers overlap it at the
  hip socket.
- **Sockets:**
  - `grip_main` and `grip_off` are the centre of each fist.
  - `helm` is the top of the skull; `crown` is the hat line.
  - `cape` is between the shoulder blades.
  - `belt` is at the waist.
  - `back` is for a sheathed weapon or a quiver.

## Gear
- **Armour** is painted per layer on the body template: a breastplate on the body layer, sleeves and vambraces on the
  arm layers, greaves on the leg layers. Each piece uses the same mesh and weights as the skin under it.
- **Tiers** (roughspun → ornate) are separate paintings on the same silhouettes. Colours come from tone layers, as
  today: grey luminance tinted per figure.
- **Helmets, hats and hoods** sit on the `helm` socket. The head template shows the skull, so helmets are painted to
  fit it. Hair switches to its flat-front style under headgear, as now.
- **Weapons** come from `weapons.png` at canon scale (sword 3.4 heads, staff 6, bow 4.6...). Each weapon's grip circle
  sits on the fist socket. Two-handed weapons also mark where the second hand goes.
- **Cloaks** are their own mesh on the `cape` socket, with 3–4 bones so they sway.

## Painting with Gemini (the owner generates, the agent cuts and rigs)
1. Open `art/rig/templates/base_m.png` (or `base_f.png`) in Gemini and attach it with the prompt below.
2. One sheet per outfit: the bare body first (skin with simple underclothes), then each armour type and tier.
3. Send back the PNG. The agent keys out the green, cuts each layer by the template boxes, and builds the mesh from
   the JSON bones.

**Prompt, base body:**
> Paint over this template sheet. Each grey silhouette is one layer of a game character seen from the side, facing
> right. Paint a [masculine / feminine] human in plain linen underclothes, in a detailed storybook oil-painting style
> with dark ink outlines and warm light from the upper left. Keep every layer exactly inside its silhouette's
> position and size. Do not move, rotate or resize anything. Keep the joints round and let the paint run past each
> joint up to the short dashed line. Paint the back arm and back leg slightly darker. Leave the head bald. Keep the
> background flat pure green (#00FF00) with nothing else on it, and do not copy the dark-green guide lines or labels.

**Prompt, armour:**
> Same template and rules as before. Paint [leather armour, tier 2: studded jerkin, bracers, boots / plate armour,
> tier 3: engraved breastplate, pauldrons, gauntlets, greaves], worn by the same body, filling each silhouette.
> Keep colours neutral greys and browns (they are tinted in game). Flat pure-green background.

**Prompt, weapons:**
> Paint over this weapon template. Each grey box is one weapon at its real size; paint the named weapon inside its
> box, upright, in the same storybook oil-and-ink style. The dark-green circle is where the hand grips: put the handle
> there. Flat pure-green background; do not copy the guides or labels.

## Cutting a painted sheet (0.47)
```
python3 tools/cut_rig.py hero_m path/to/painted_base_m.png --build m
godot --headless --path . --import
xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tests/rig_shots.gd   # preview sheet
```
The set lands in `assets/art/rig/hero_m.json` and `assets/art/rig/hero_m/*.png`. `RigFigure.create("hero_m")` builds
it.

## Acceptance (0.47 tests)
- No pose in `data/anims.json` opens a gap: at every joint, both bones' paint covers the pivot by at least the
  overlap depth (the 0.46 checker, `ArtFigure.joint_gaps` / `solid_inset`, carries over).
- Head height is 1/6.5 of figure height within 3%, for both builds and every hair style and helmet.
- Weapon length matches the table within 5%, and the grip is on the fist socket in every pose.
