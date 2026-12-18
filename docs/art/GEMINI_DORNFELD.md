# Gemini prompts: Dornfeld trial scene (Eschbach Orchard)

This is a trial for painted world scenes. We generate **one** screen, *Eschbach Orchard* (`tf_orchard`, area Dornfeld),
in three candidate styles. You pick one style, and that style then sets how the other ~20 screens are made.

You make the images in Gemini; I do the cutting, line up the horizon and match the colours (`tools/cut_parts.py` and
the scene loader).

## How the game uses a scene

- **Canvas:** 1280 × 900. Ask Gemini for a **wide landscape, about 3:2**. I crop and scale it.
- **Horizon:** the far hills meet the field at **about 62% of the height** (y ≈ 556 of 900).
- **Walkable ground strip:** figures walk on a band from **71% to 88% of the height** (y 640–790).
  - The band must be open, flat ground: grass, a path, scattered pumpkins at the edges.
  - Nothing tall stands in it.
- **The HUD bar** covers the bottom ~11%, so nothing important goes there.
- **Left and right edges** are exits (to Acker Farm on the left, to the Eichwald forest on the right). Keep the
  ground strip open at both sides.
- **People:** none. No people, animals, text, signs, borders or frames. The game adds the characters and labels.

## Layers (best) or one flat image (quicker)

**Layers are best.** Each layer is a separate image:

| Layer | What | Background |
|---|---|---|
| `sky` | sky, clouds, low sun | full frame |
| `far` | distant hills, the forest edge, a faint farm far off | flat #00FF00 green (for cutting) |
| `mid` | the cottage, apple trees, the two scarecrows, the fence | flat #00FF00 green |
| `ground` | the field and path, including the walkable strip | full frame |
| `front` | a thin strip of tall grass and two fence posts along the very bottom | flat #00FF00 green |

With layers, scenes get a bit of parallax, and figures can walk behind the front strip.

**A single flat image works too** for the trial. The layer prompts below are optional.

## Attach these to every prompt

1. **A painted-hero reference**, so palette and brushwork match the characters: `docs/art/painted_battle.jpg`. Add
   one line to the prompt: *"Match the palette, lighting and brushwork of the attached character art."*
2. **The current vector scene**, for layout only: `docs/art/scenes.jpg` (the orchard tile). Add one line to the
   prompt: *"Use the attached image only for the layout, not the style."*

---

## Master prompt (one flat image)

Use it once with each style line A, B and C below, so you get three images.

> A side-on 2D game background, a wide landscape painting, no people or animals, no text.
> **Scene:** an old family orchard at the edge of farmland in a northern Germanic countryside, at golden hour on an
> autumn evening.
> - **Left:** the end wall of a whitewashed stone cottage with a slate-blue roof and a chimney. One small window
>   glows warm.
> - **Middle:** rows of round apple trees heavy with red apples, and a low split-rail fence.
> - **Middle distance:** two scarecrows that look nothing alike.
>   - One stands upright in a pointed hat, with a crow on its arm.
>   - One is older and leans on its post, in a wide-brimmed hat and a ragged coat with straw poking out.
> - **Right:** the dark edge of an oak and beech forest begins, with a path leading into it.
> - **Background:** low hills under a big sky going from deep blue to peach and gold, a hazy low sun on the right,
>   long soft clouds.
> - **Foreground:** a flat, open grass field with a worn dirt path running left to right across the lower third.
>   Pumpkins lie scattered at the edges of the field, never in the middle of the path.
>
> **Composition:** the horizon sits at 62% of the image height. The lower third is open, flat ground for characters to
> walk on. Keep both side edges open at ground level. Even, readable shapes; nothing tall in the lower third.
> **[STYLE LINE]**
> Wide 3:2, high detail in the middle band, calmer detail in the sky and the walkable ground.

### Style lines (the three candidates)

- **A — Storybook gouache (closest to the painted heroes):** *"Hand-painted gouache storybook illustration, soft
  visible brush strokes, warm limited palette of ochre, moss green, slate blue and brick red, gentle rim light from
  the low sun, slightly desaturated distance, matte paper texture."*
- **B — Ink and woodcut wash (closest to the drawn figures):** *"Ink-outlined illustration with flat colour fills
  and light hatching in the shadows, like a hand-coloured woodcut print, muted earthy palette, crisp silhouettes,
  subtle paper grain."*
- **C — Soft oil landscape (moodier):** *"Painterly oil landscape, loose impressionistic brushwork, rich evening
  light and long shadows, atmospheric haze, deep greens and warm golds, calm and melancholy mood."*

**Avoid:** naming any existing game, studio or artist. If Gemini drifts towards a known game look, add: *"original
style, not resembling any video game"*.

---

## Layer prompts (optional, after you pick a style)

Add the chosen style line and *"Wide 3:2, same camera, same lighting as the attached master image"* to each prompt,
and attach the master image you liked.

1. **sky:** *"Only the sky of this scene: deep blue fading to peach and gold near the horizon, a hazy low sun on the
   right, long soft clouds. Nothing on the ground; the bottom 40% is plain warm haze."*
2. **far:** *"Only the far distance of this scene, on a flat pure green (#00FF00) background: low rolling hills along
   a horizon at 62% height, the dark edge of an oak and beech forest at the right, a tiny farmstead far off at the
   left. No sky, no foreground."*
3. **mid:** *"Only the middle-ground objects of this scene, on a flat pure green (#00FF00) background:
   - at the far left, the end wall of a whitewashed stone cottage with a slate roof, a chimney and one warm-lit window;
   - three round apple trees heavy with red apples, spaced across the width;
   - a low split-rail fence;
   - the two different scarecrows (the upright one in a pointed hat with a crow on its arm, the older one leaning in
     a wide-brimmed hat).
   
   The bases of everything stand on a line at 70% height. No ground, no sky, no shadows on the background."*
4. **ground:** *"Only the ground of this scene: a flat grass field seen side-on from the horizon at 62% height down to
   the bottom, with a worn dirt path running left to right across the lower third, a few pumpkins at the edges, some
   clover and tufts. Even and open; no tall objects."*
5. **front:** *"Only a thin foreground strip along the bottom 12% of the frame, on a flat pure green (#00FF00)
   background: tall grass tufts, a few wildflowers and two weathered fence posts at the far left and far right. The
   middle is mostly empty."*

---

## What to send back

- **Where to save them:** `art/gemini/scenes/tf_orchard/` in the repo, or upload them here.
- **File names:**
  - master images: `A_master.png`, `B_master.png`, `C_master.png`;
  - later, for the chosen style: `A_sky.png`, `A_far.png` and so on.
- **Which image you like best, and why.** For example, "A, but the trees in B".

**What I do next:**
1. Cut the green layers.
2. Line up the horizon and ground strip.
3. Match the colour to the painted heroes.
4. Add the slow parallax and the front strip that figures can walk behind.
5. Show it in the game next to the current vector scene.
6. If you like it, write the prompts for the other screens from the same template.
