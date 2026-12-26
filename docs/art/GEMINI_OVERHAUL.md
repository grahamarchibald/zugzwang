# Gemini art overhaul (0.54): every prompt, in order

The game draws every figure and scene itself, but the paintings come from Gemini: you generate them in the Gemini app,
save them in the repo (or send them in chat), and the agent cuts, rigs and checks them. This file holds every prompt.

Since 0.54 the game is ready for each picture before it exists:
- **Bodies** are skinned meshes (Settings → Visuals → *Skinned figures*). Today they are composed from the phase-1
  painted parts. An outfit sheet from Gemini replaces them armour by armour.
- **Scenes** take a painting per screen (`assets/art/painted_scenes/<id>.jpg`). Until one exists, the vector painting
  stays.
- **Weapons, shields, helmets, cloaks and creatures** take painted parts through the phase-1 library
  (`art/painted/library.json`). Until one exists, the drawn part stays.

So nothing breaks halfway, and you can stop after any batch.

## The order (most visible first)

| Batch | Sheets | Template to attach | Save as |
|---|---|---|---|
| 1. Outfits, masculine | 11 (homespun, cloak, robe × 3, leather × 3, plate × 3) | `art/rig/templates/outfit_m.png` | `art/rig/src/<armor>_t<tier>_m.png` |
| 2. Scene trial | 1 painting, 3 styles | none (see the scene section) | `art/gemini/scenes/tf_orchard.png` |
| 3. Scenes | 20 screens + 7 battle scenes | none | `art/gemini/scenes/<id>.png` |
| 4. Weapons and gear | 6 sheets | `art/painted/templates/<sheet>.png` | `art/painted/src/<sheet>.png` |
| 5. Creatures | 8 sheets | `art/painted/templates/<creature>.png` | `art/painted/src/<creature>.png` |
| 6. Outfits, feminine (optional) | 11 | `art/rig/templates/outfit_f.png` | `art/rig/src/<armor>_t<tier>_f.png` |

Batch 6 is optional: a masculine outfit also dresses feminine figures, made a little narrower at the shoulders and
waist. Paint a feminine sheet only where the cut or the drape should differ, for example the robes.

## By script (no copy and paste): `tools/gemini_paint.py`

Every prompt below is also a job for `tools/gemini_paint.py`. It sends the jobs one after another and saves each
picture where the cutters look. It skips pictures that already exist, so you can stop and start again at any time.
The chat setup message is sent with every picture, so each picture stands alone.

**Pick a way to run it:**

| Way | What you need | Cost | Notes |
|---|---|---|---|
| Gemini CLI (`--via cli`, the default) | `npm install -g @google/gemini-cli`, then `gemini extensions install https://github.com/gemini-cli-extensions/nanobanana` and `export NANOBANANA_API_KEY=...` | Billed per picture: a few cents each | The extension takes one input picture. Sheets get their template; the style comes from the words only. |
| Gemini API (`--via api`) | `pip3 install google-genai` and `export GEMINI_API_KEY=...` | The same | Sends the style references as well, and fixes the picture's shape. Closest to the existing art. |
| Antigravity agent | Open the repo in Antigravity and ask: "paint the outfits batch with tools/gemini_paint.py" | Your plan's image quota (the free plan included) | Slow if the quota is small. The agent follows AGENTS.md: `--next`, paint, `--done`. |

Get a key at aistudio.google.com/apikey. It stays in your shell; the script never stores it.

```
python3 tools/gemini_paint.py --list
python3 tools/gemini_paint.py --batch outfits --dry-run
python3 tools/gemini_paint.py --batch outfits --budget 3
python3 tools/gemini_paint.py --batch outfits --cut
python3 tools/gemini_paint.py --batch trial
python3 tools/gemini_paint.py --pick-style B
python3 tools/gemini_paint.py --batch scenes --cut
python3 tools/gemini_paint.py --batch gear
python3 tools/gemini_paint.py --batch creatures
godot --headless --path . --import
```
In order, these:
1. list every job (x = painted);
2. show exactly what would be sent, without sending it;
3. paint the first three outfits, so you can look at them;
4. paint the rest of the outfits and cut them into the game;
5. paint the orchard trial in styles A, B and C;
6. make your favourite trial the style for every scene;
7. paint the scenes and cut them in;
8. and 9. paint the gear and creature sheets;
10. import the new pictures into Godot.

Everything left, in order, in one go (pick the trial style first, or the scenes wait):
`caffeinate -i python3 tools/gemini_paint.py --batch all --via api --cut --budget 90`

Three new takes of one sheet, to choose from: `python3 tools/gemini_paint.py --only plate_t2_m --redo --takes 3`
(saved as `.takeN`). The commands carry no `#` comments on purpose: zsh on a Mac does not treat pasted `#` as a
comment.
- **Choosing between takes:** rename the take you like to the plain name (e.g. `plate_t2_m.png`) and delete the
  others.
- **Record:** `art/gemini/paint_log.json` lists each picture's job, model and time.
- **Model:** set `GEMINI_IMAGE_MODEL` to change it, e.g. `gemini-3-pro-image-preview` for the slower, finer model.

## How to run a batch by hand

1. Start **one new Gemini chat per batch** and keep the whole batch in it, so the style holds.
2. Send the batch's **setup message** with the style references attached. Gemini replies "ready".
3. For each sheet, attach its template and send its message. Wait for the picture before you send the next one.
4. Download every result **at full size** and save it under the name in the table. Commit it, or send it in chat.
5. If a sheet comes back wrong, reply in the same chat with what is wrong (the fixes are listed under each batch), or
   re-roll it.

**Then the agent runs** (you can too):
```
python3 tools/cut_rig.py                  # outfit sheets  -> assets/art/rig/
python3 tools/cut_scene.py                # scene paintings -> assets/art/painted_scenes/
python3 tools/cut_parts.py --library      # gear and creature sheets (after naming the pieces in art/painted/library.json)
godot --headless --path . --import
```
The cutters find each piece on the page by themselves, measure the sheet's scale, and line the scene's ground up
with the floor. Help for a stubborn sheet goes in `art/rig/sheets.json`, `art/gemini/scenes.json` or
`art/painted/library.json`.

**Style references** (attach to every setup message):
- `art/painted/src/paladin_body.jpg`: the first Gemini sheet, the brushwork to match.
- `docs/art/painted_library.jpg`: the phase-1 painted heroes in game.

**Lessons from phase 1** (already written into the prompts below):
- Gemini rearranges the page rather than painting in place. That is fine: the cutters fit each piece to its template.
- It draws three-quarter torsos with open armholes and adds mannequin knobs at joint ends. The prompts ask for exactly
  side-on, closed armholes and no mannequin.
- It copies the dark-green guide lines. The cutters now bridge those breaks, but ask it to leave them out.
- It kept the colour keys (cobalt, magenta, grey hair) perfectly. Keep that part as it is.

---

## Batch 1 · Outfit sheets (skinned bodies)

Each outfit sheet has three pieces: the **body** (neck to hem, no head), **one arm** (hanging straight, fist
closed) and **one leg** (hanging straight, foot pointing right). The game bends each piece at the elbow, wrist, knee
and ankle, so paint them **continuous**: one sleeve, one trouser leg, not separate segments. The one arm and leg serve
both sides; the game darkens the far ones.

### Setup message (attach the two style references and `art/rig/templates/outfit_m.png`)

```
I am making a 2D side-view RPG. Its characters are skinned paper puppets: the game bends one continuous painted arm at the elbow and wrist, one painted leg at the knee and ankle, and hangs a separate head on the neck. Please paint the clothing for them.

STYLE: a hand-coloured late-medieval German woodcut print (Bilderbogen), like the attached references: firm dark-brown ink outlines, fine parallel hatching in the shadows, flat muted watercolour fills, pale paper-white highlights. No gradients, no airbrush, no 3D-render look, no photo realism.

With each message I will attach the same TEMPLATE: a flat green page with three grey silhouettes, BODY, ARM and LEG, of a man seen exactly from the side, facing right. Paint over it:
1. Replace each grey silhouette with that piece of the named outfit, worn on the body. Keep each piece in the same place, at the same size and with the same outline. Never move, enlarge or shrink a piece.
2. BODY: from the neck down to the hem. No head: stop at the neck, with the collar. Exactly side-on, with the armhole closed (the arm is painted separately). Below the hip line, the tunic, coat or skirt hangs down to the hem line; under it the legs are not shown.
3. ARM: the whole sleeve from the shoulder down, hanging straight, as ONE continuous piece. At the bottom, the hand closed in a solid fist (no hole through it: the game draws the weapon in the hand).
4. LEG: the whole leg from the hip down, hanging straight, as ONE continuous piece, ending in the boot or shoe with the toe pointing right.
5. No mannequin, no joint balls, no bare body inside the clothes, no head, no seams across the elbow or knee.
6. Keep the background flat pure green (#00FF00) everywhere else: no shadow, ground, texture, frame or text. Pieces must not touch each other. Leave out the dark-green guide lines and labels; they are only guides.
7. Colour rules, so the game can recolour the pieces:
   - MAIN cloth: bright cobalt blue (#2050E0), with normal shading and hatching.
   - ACCENT cloth and trim: bright magenta (#E020C0).
   - Skin (neck, hands, bare wrists): one natural medium skin tone.
   - Everything else in natural colours: steel, brass and gold, brown leather, undyed cream linen, dark wood.
   - Never use any green inside a piece.

Reply only "ready". I will send the first outfit next.
```

### The 11 outfits (attach `outfit_m.png` to each)

**1 · `homespun_t0_m`: homespun clothes**
```
Outfit "homespun": plain homespun peasant clothes, the starting outfit. Worn, patched, humble.
- BODY: a loose wool tunic in MAIN, laced at the neck with a cord, one sewn-on patch, a rope belt at the waist; the tunic hangs to mid-thigh (above the hem line) with a frayed edge.
- ARM: the tunic sleeve in MAIN, rolled up to the forearm; bare skin at the wrist; a bare fist.
- LEG: undyed linen hose wrapped in criss-cross linen leg wraps below the knee; a simple ankle-high soft leather turnshoe.
```

**2 · `cloak_t0_m`: the traveller's clothes (worn under the cloak)**
```
Outfit "traveller": what a traveller wears under a heavy cloak: sturdier than the homespun clothes, still plain.
- BODY: a thick wool tunic in MAIN with a high collar, a leather belt with a brass buckle and a small pouch, the tunic to mid-thigh with ACCENT edging at the hem.
- ARM: the long tunic sleeve in MAIN, a leather wrist-wrap; a bare fist.
- LEG: dark wool trousers, wound with ACCENT leg wraps from ankle to knee; worn leather ankle boots.
```

**3 · `cloth_t0_m`: the plain robe**
```
Outfit "robe, plain": a novice scholar's robe.
- BODY: a long robe in MAIN from neck to the long-robe hem line (the dashed line near the bottom), with a cream linen collar and a plain cord belt.
- ARM: the wide robe sleeve in MAIN, flaring a little at the wrist; a bare fist.
- LEG: the whole leg from hip to shoe, even though the robe hides most of it: dark linen hose and soft leather shoes.
```

**4 · `cloth_t1_m`: the trimmed robe**
```
Outfit "robe, trimmed": a mage's travelling robe.
- BODY: a long robe in MAIN to the long-robe hem line, a broad ACCENT band down the front and around the hem, a leather belt with a brass clasp and a small book on a chain.
- ARM: the robe sleeve in MAIN with an ACCENT cuff; a bare fist.
- LEG: the whole leg from hip to shoe: dark hose and soft leather shoes.
```

**5 · `cloth_t2_m`: the ornate robe**
```
Outfit "robe, ornate": a master mage's robe.
- BODY: a long robe in MAIN to the long-robe hem line, an embroidered ACCENT stole with gold star and moon motifs, gold-thread hem, a wide sash belt.
- ARM: the robe sleeve in MAIN with a deep ACCENT cuff embroidered in gold; a bare fist with a gold ring.
- LEG: the whole leg from hip to shoe: dark hose and pointed soft leather shoes.
```

**6 · `leather_t0_m`: plain leather**
```
Outfit "leather, plain": a hunter's simple leathers.
- BODY: a brown leather jerkin laced at the side over a MAIN wool shirt (the shirt shows at the collar and below the jerkin), a belt with a knife sheath, to mid-thigh.
- ARM: the MAIN shirt sleeve with a brown leather bracer on the forearm; a bare fist.
- LEG: brown leather trousers and soft brown boots to mid-calf.
```

**7 · `leather_t1_m`: studded leather**
```
Outfit "leather, studded": a scout's studded leather armour.
- BODY: a studded dark-brown leather jerkin with MAIN panels, ACCENT stitching, a baldric across the chest, to mid-thigh.
- ARM: a leather sleeve with a riveted bracer and ACCENT lacing; a fingerless leather glove on the fist.
- LEG: leather trousers with a studded knee guard; tall laced boots.
```

**8 · `leather_t2_m`: ornate leather**
```
Outfit "leather, ornate": a master hunter's tooled leather armour.
- BODY: a tooled leather cuirass with leaf patterns over a MAIN gambeson, an ACCENT sash at the waist, a short split skirt of leather strips to mid-thigh.
- ARM: a tooled leather sleeve with an engraved bracer and a brass buckle; a dark leather glove on the fist.
- LEG: leather trousers, a tooled knee cop, tall cuffed boots with brass buckles.
```

**9 · `plate_t0_m`: plain plate**
```
Outfit "plate, plain": a footsoldier's plain steel.
- BODY: a plain steel breastplate over a MAIN padded gambeson; the gambeson skirt hangs below to the hem line; a leather belt.
- ARM: a MAIN gambeson sleeve with a plain steel vambrace on the forearm; a steel-backed leather gauntlet on the fist.
- LEG: MAIN gambeson thigh, a steel knee cop, plain steel greaves, steel sabatons pointing right.
```

**10 · `plate_t1_m`: surcoat over plate**
```
Outfit "plate, surcoat": a knight's plate with a surcoat.
- BODY: a MAIN surcoat over a steel breastplate, an ACCENT cross-band on the chest, a sword belt, the surcoat split skirt to the hem line.
- ARM: articulated steel arm plates over a mail sleeve; a steel gauntlet on the fist.
- LEG: steel cuisses, a knee cop with a small fan, greaves and sabatons.
```

**11 · `plate_t2_m`: ornate plate**
```
Outfit "plate, ornate": a champion's engraved plate.
- BODY: an engraved steel breastplate with gold trim and a MAIN tabard with an ACCENT border, a gilt belt, tassets over a MAIN skirt to the hem line.
- ARM: engraved steel arm plates with gold edging, a fluted elbow cop; an engraved gauntlet on the fist.
- LEG: engraved cuisses and greaves with gold edging, a fluted knee cop, pointed sabatons.
```

**Fixes to send when a sheet comes back wrong:**
- "Keep the arm in ONE piece from shoulder to fist, hanging straight down."
- "Exactly side-on, the armhole closed. No head."
- "No green inside the pieces, not even through the fist."
- "Paint over the three grey silhouettes only, same places and sizes."

### Batch 6 (optional): feminine outfits
Same chat or a new one with the setup message, but attach `art/rig/templates/outfit_f.png` and say "a woman" in
place of "a man". Reuse the 11 outfit messages and save as `<armor>_t<tier>_f.png`.

### Batch 7 (0.56): profile repaint

The first outfit sheets came back painted three-quarter or front-on (front lacing, both shoulders, a deep chest)
while the heads are pure profile, so the heads sat ahead of the bodies, collars showed at the throat and cloaks and
shoulder capes stood off the back. This batch paints every outfit again on `outfit_profile_<m|f>.png`: the same
pieces at the same landmarks, but the body drawn as a true side view. Since 0.72.4 the body carries a plain grey
head and has no ring for the arm's socket, which used to come back painted as an armhole. The pictures go to
`art/rig/src_profile/`, which the cutter prefers over `art/rig/src/`, so the old sheets stay until each new one is in.
The cloak and shoulder-piece sheets are painted again too (`capes_p`, `pauldrons_p`).

```
python3 tools/gemini_paint.py --batch profile --dry-run
python3 tools/gemini_paint.py --batch profile
python3 tools/gemini_paint.py --only p_cloth_t1_m --redo --takes 3
```

#### Profile setup message (sent with every outfit picture in this batch)

```
I am making a 2D side-view RPG. Its characters are skinned paper puppets: the game bends one continuous painted arm at the elbow and wrist, one painted leg at the knee and ankle, and hangs a separate head, drawn in exact profile, on the neck. Please paint the clothing for them, in exact profile too.

STYLE: a hand-coloured late-medieval German woodcut print (Bilderbogen), like the attached references: firm dark-brown ink outlines, fine parallel hatching in the shadows, flat muted watercolour fills, pale paper-white highlights. No gradients, no airbrush, no 3D-render look, no photo realism.

Attached is the TEMPLATE: a flat green page with three grey silhouettes, BODY, ARM and LEG, of a man seen EXACTLY from the side, facing right, like a figure on a coin. Paint over it:
1. Replace each grey silhouette with that piece of the named outfit, worn on the body. Keep each piece in the same place, at the same size and with the same outline. Never move, enlarge or shrink a piece.
2. BODY, a strict side view: the chest faces right, the back faces left, and we see ONE side only. Show nothing that is only seen from the front: no front lacing, no buttons or clasp down the middle, no second shoulder, no V of a collar opening towards us. Laces, clasps and the front edge of a coat sit on the right-hand outline, seen edge-on.
3. The plain grey head only shows the size and place of a head. Leave it flat grey, exactly as it is: no face, no hair, no chin, no skin. The clothing ends in a close collar around the neck, one clean edge running all the way round, with nothing painted above it.
4. The side of the body towards us is ONE UNBROKEN SURFACE of cloth, leather or steel, from the back edge to the chest and from the collar to the belt. The arm is on the page as its own piece and the game lays it on top. So on the body paint no arm, no sleeve, no shoulder guard, no armhole, no hole, no circle, no ring and no seam around a shoulder. Below the hip line, the tunic, coat or skirt hangs down to the hem line and ends in one clean hem; paint no leg, foot or stocking under it.
5. ARM: the whole sleeve from the shoulder down, hanging straight, as ONE continuous piece, seen from the side. At the bottom, the hand closed in a solid fist (no hole through it: the game draws the weapon in the hand).
6. LEG: the whole leg from the hip down, hanging straight, as ONE continuous piece, ending in the boot or shoe with the toe pointing right.
7. No mannequin, no joint balls, no bare body inside the clothes, no seams across the elbow or knee.
8. Keep the background flat pure green (#00FF00) everywhere else: no shadow, ground, texture, frame or text. Pieces must not touch each other. Leave out the dark-green guide lines and the labels; they are only guides.
9. Colour rules, so the game can recolour the pieces:
   - MAIN cloth: bright cobalt blue (#2050E0), with normal shading and hatching.
   - ACCENT cloth and trim: bright magenta (#E020C0).
   - Skin (neck, hands, bare wrists): one natural medium skin tone.
   - Everything else in natural colours: steel, brass and gold, brown leather, undyed cream linen, dark wood.
   - Never use any green inside a piece.
```

#### Extra lines per armour (added after the outfit's own message from Batch 1)

- **`homespun`:** The neck cord ties at the right-hand edge of the collar, seen side-on.
- **`cloak`:** No cloak and no hood on this sheet: only the clothes worn under it.
- **`cloth`:** The robe is one long garment from the neck to the long-robe hem line (the dashed line near the bottom of the page): it covers the legs to the ankles, so only the tips of the shoes would show below it. No undershirt at the throat; no shoulder cape (the game adds it). It hangs straight down, falling a little forward of the body at the hem, never swept back.
- **`leather`:** The jerkin is laced at the side or at the right-hand edge, never down a front we can see.
- **`plate`:** The breastplate is seen in profile: its curve bulges to the right; the backplate is flat on the left.

#### Cloaks and shoulder pieces (same setup message as Batch 4)

**`capes_p`** (attach `capes.png`)
```
Template "capes", painted again in exact profile, facing right, to hang on a puppet seen from the side. Each cloak hangs from the shoulders straight down the back and falls in a few soft vertical folds, close to the body: it is not a stiff flat board and does not stand off the back. A hood, where there is one, lies flat down the back between the shoulders, folded, below the neck line: never bunched up behind the head. Nothing of the cloak shows in front of the throat: the brooch or clasp sits on the shoulder, seen edge-on.
- traveller's cloak (ornate): heavy MAIN wool, ACCENT lining showing at the edge, a silver brooch.
- mage's mantle (ornate): MAIN with an embroidered ACCENT border of stars.
- knight's cape (ornate): MAIN with a gold-fringed hem.
- shoulder pieces (ornate): cloak cape with a brooch; robe mantle with ACCENT embroidery; tooled leather spaulder; engraved steel pauldron with gold edging.
```
**`pauldrons_p`** (attach `pauldrons.png`)
```
Template "pauldrons", painted again in exact profile, facing right: shoulder pieces as they sit on ONE shoulder seen from the side, curving down over the top of the arm, not flat shelves. - robe mantle: a short MAIN cowl that wraps round the neck like a collar and falls over the shoulder in soft folds to the upper arm, round at the front and the back alike (not a flap on the back half of the shoulder). - leather: a brown leather spaulder with rivets, domed over the shoulder; any fur trim lies flat along its top edge. - plate: a plain steel pauldron with one lame, domed over the shoulder.
```

---

## Batches 2 and 3 · Scenes

The world has 20 screens and the battles 7 backdrops. Each becomes one wide painting with no people in it.

**Start with the trial** in `docs/art/GEMINI_DORNFELD.md`: the Eschbach Orchard in three styles. Pick the style you
like (A, B or C) and use that style line for every scene below. Save the trial winner as
`art/gemini/scenes/tf_orchard.png`.

### How the game uses a scene
- **Canvas:** the game shows 1280 × 900. Ask for **wide 3:2**; the cutter scales and crops.
- **Ground:** figures stand on open ground between **71% and 88% of the height**, feet at about **78%**. Nothing tall
  stands in that band. (Battle backdrops: feet at **70%**, an open road across.)
- **The bottom 10%** sits under the HUD bar; keep it plain.
- **Exits:** a side exit needs open ground to that edge. A door, gate or stair must be where the prompt says, at
  ground level. After cutting, the agent moves the clickable door onto the painted one.
- **No people, animals, text, signs with words, borders or frames.** The game adds them.

### Setup message (scene batch; attach the two style references and the trial painting you liked)

```
I am making a 2D side-view RPG with a painted background for every screen. I will describe one scene per message. Paint each one in the same style as the attached painting.

STYLE: [paste the style line you picked: A, B or C from the trial].

RULES for every scene:
1. A side-on view, like a stage set seen from the front: a wide landscape image, 3:2.
2. The lower third is open, flat, walkable ground running left to right, with the characters' feet at about 78% of the image height. Nothing tall stands on it; the bottom tenth is plain ground.
3. No people, no animals, no text or lettering, no frame or border.
4. Keep the side edges open at ground level where I say there is an exit.
5. Even, readable shapes; high detail in the middle band, calmer sky and calmer ground.
6. Original style, not resembling any video game.

Reply only "ready".
```

### The 20 screens

Positions are fractions of the width from the left (0% left edge, 100% right edge).

**Saint Wendel's Abbey**
1. **`abbey_garden` Abbey Garden** (exit: right edge): *"The walled herb garden of a small stone abbey at dawn. A low
   mossy wall across the back, raised beds of herbs and cabbages, a stone bench, a little well, a pear tree trained
   against the wall, beehives in straw skeps. The abbey church's apse and a bell tower rise behind the wall on the
   right. Soft pink-gold dawn sky. Open grass and gravel paths in front, open to the right edge."*
2. **`abbey_yard` Saint Wendel's Abbey** (exits: left edge, right edge, and a cellar door at 25–32% across, its sill at
   72% height): *"The cobbled yard of a small whitewashed stone abbey at golden hour. In the middle, the church front
   with a round rose window and an arched oak door; on the right, a slim bell tower with a slate spire; on the left, a
   low stone house with a small arched cellar door at ground level (25–32% across). A well with a little roof, two
   barrels, a cart wheel against the wall. Peach and gold sky with long soft clouds. Open cobbles in front, open to
   both edges."*
3. **`abbey_cellar` Abbey Cellar** (exit: stone stairs up at the left, 8–18% across): *"A vaulted stone wine cellar lit
   by two lanterns: low round arches, wine barrels racked along the back wall, sacks of grain, cobwebs, a narrow stone
   stair climbing up at the far left toward a square of daylight. Dark and warm. An open flagstone floor in front."*

**Mühlbach (a harbour town)**
4. **`mb_road` Mühlbach Gate** (exits: left edge, right edge, and a track to the mine at 31–40% across): *"The landward
   gate of a small walled harbour town at golden hour: a stout stone gatehouse with an open wooden gate on the right,
   the town's roofs behind the wall. On the left, a smithy with a glowing forge under a lean-to roof. Between them, a
   rutted cart track turns off uphill into the hills (31–40% across) toward a distant mine headframe. A milestone,
   a hay cart, a water trough. Open cobbled road in front, open to both edges."*
5. **`mb_square` Market Square** (exits: left edge, right edge, and the north road at 43–55% across): *"The market
   square of a half-timbered harbour town at midday: tall timber-framed houses with steep red-tiled roofs, market
   stalls with striped awnings selling vegetables, cloth and pots, a stone well with a wooden roof in the middle-left,
   a town notice board. Between two houses in the middle (43–55% across), an open street leads away north to green
   fields and a far road. Pigeons on the roofs only. Open cobbles in front, open to both edges."*
6. **`mb_quay` Mühlbach Quay** (exits: left edge, right edge, the inn door at 18–27% across, and a river barge mooring
   at 62–76% across): *"A harbour quay at sunset. On the left, a half-timbered inn with a painted wooden sign of a
   coiled wyrm (no lettering) and a warm-lit door at 18–27% across. In the middle-right (62–76% across), a flat river
   barge moored at wooden steps, ready to cast off. Behind, the calm sea with a sailing cog and, far off on a
   headland at the right, a red-and-white lighthouse. Bollards, coiled rope, crates, lobster pots, a lamp post. Open
   quay stones in front, open to both edges."*
7. **`mb_inn` The Tatzelwurm** (exit: the door at the left, 7–17% across): *"Inside a cosy timber-beamed harbour inn at
   night: a long bar with barrels and tankards on the right, a big stone fireplace with a fire in the middle back, a
   carved wyrm over the mantel, tables and benches pushed to the back, lanterns hanging from the beams, the street
   door at the far left with blue dusk outside. Warm firelight. An open plank floor in front."*

**Goldberg (the mine)**
8. **`mine_mouth` Goldberg** (exits: left edge, and the mine entrance at 65–78% across): *"The mouth of a gold mine
   in a rocky hillside at dusk. A timber headframe with a winch wheel, ore carts on rails running into a dark timbered
   tunnel entrance (65–78% across), lanterns on posts, spoil heaps, a miners' hut on the left. Purple-orange sky over
   rocky hills. Open trampled ground in front, open to the left edge."*
9. **`mine_gallery` Goldberg Gallery** (exits: the way out at the left, 5–17% across, and the right edge, deeper in):
   *"A mine gallery deep underground, lit by lanterns on timber props: rough rock walls with veins of gold glinting,
   rail tracks along the floor, an ore cart, picks and buckets, dripping water, a faint blue glow of crystals. A
   timbered passage back to daylight at the far left. An open rocky floor in front, open to the right edge."*
10. **`mine_vein` The Deep Vein** (exit: left edge): *"The deepest chamber of a gold mine: a huge cavern whose walls
    run thick with gold veins, a rough shrine of gold nuggets and candles at the back as if someone worships here,
    old timber scaffolds, a black underground pool, stalactites. Lit by gold glints and a few candles; deep shadows.
    An open rock floor in front, open to the left edge."*

**Dornfeld (farmland)**
11. **`tf_lane` Dornfeld Lane** (exits: both edges): *"A country lane between hedgerows and fields under a big sky in
    the afternoon: a wayside shrine on a post, a stone bridge over a brook in the middle distance, wheat fields and
    hay stooks, a windmill on a low hill, poplars. Open dirt lane across the front, open to both edges."*
12. **`tf_tull` Acker Farm** (exits: both edges): *"A farmyard at golden hour: a big timber-framed barn with an open
    door and hay inside, a farmhouse with a thatched roof, a hay wagon, a chicken coop, a plough against the fence, a
    vegetable patch, a dovecote. Fields beyond. Open packed earth in front, open to both edges."*
13. **`tf_orchard` Eschbach Orchard**: the trial scene (`docs/art/GEMINI_DORNFELD.md`).

**Eichwald (the forest)**
14. **`lw_path` Eichwald** (exits: both edges): *"A forest road entering an old oak and beech wood in late
    afternoon: huge mossy trunks, ferns, shafts of light through the canopy, a fallen log at the side, a wayside stone
    carved with a sun wheel. Green-gold light. An open earth road across the front, open to both edges."*
15. **`lw_camp` The Wreckers' Camp** (exits: both edges): *"A rough outlaw camp in a forest clearing at dusk: two
    patched canvas tents, a campfire with a cooking pot, crates and barrels of stolen ship's cargo, a rope line of
    red lanterns between the trees, a weapon rack, a lookout platform up an oak. Open trampled clearing in front,
    open to both edges."*
16. **`lw_den` Old Bruin's Den** (exit: left edge): *"Deep in the forest at dusk, a dark den under the roots of an
    enormous fallen oak: gnawed bones, scratched bark, a crude troll's seat of stacked stones, a big wooden club
    leaning on it, a smoky fire pit. Gloomy green light. Open muddy ground in front, open to the left edge."*

**Möwenspitz (the coast)**
17. **`gp_cliffs` Möwenspitz** (exits: left edge, and stone steps down to a sea cave at 83–94% across): *"A grassy
    headland above the sea at sunset: a tall red-and-white striped lighthouse on the left with a lamp burning, the
    keeper's small cottage, wind-bent grass and sea thrift, a lantern post, and on the right (83–94% across) a stair
    cut into the rock leading down toward the waves. Wide sea and sky. Open turf in front, open to the left edge."*
18. **`gp_cave` The Sea Cave** (exits: steps up at the left, 5–17% across, and the right edge into the hold): *"Inside a
    sea cave: a great rock arch opening onto a sunset sea in the middle back, wet rocks, tide pools, seaweed, a
    smugglers' rowing boat pulled up, rope and lanterns; stone steps climbing up at the far left. Cool blue shadows
    and warm light from the arch. Open wet sand and rock in front, open to the right edge."*
19. **`gp_hold` The Wreckers' Hold** (exit: left edge): *"A smugglers' den hollowed in the sea cliffs: rough timber
    walls and rock, stacked loot from wrecked ships (chests, a figurehead, coils of rope, a ship's bell), a captain's
    table with charts and a lantern, false signal lanterns on hooks, a barred gate. Dim, torch-lit. Open plank and
    rock floor in front, open to the left edge."*

**Eisenfurt (the city)**
20. **`ef_quay` Eisenfurt** (exits: the barge back at the left, 5–20% across, and the Duel Hall door at 70–82% across):
    *"The river quay of a prosperous walled city at noon: a barge landing with wooden steps at the far left, a wide
    stone quay, tall stone and timber houses with stepped gables, and on the right a grand hall of grey stone with a
    black-and-white chequered banner and a great arched door (70–82% across). A crane, bales, banners. Open paving in
    front."*
21. **`ef_hall` The Duel Hall** (exit: the door at the left, 7–18% across): *"Inside a grand duelling hall: a floor of
    large black and white flagstones like a chessboard, stone columns, galleries with wooden benches, banners with
    chequered patterns and carved chess pieces on the pillars, tall arched windows with daylight, the great door at
    the far left. An open chequered floor in front."*

### The 7 battle backdrops (feet at 70% height, an open road across)
Add to each: *"A battle backdrop: an open road or clearing runs left to right across the lower third, with the
fighters' feet at about 70% of the image height."* Save as `art/gemini/scenes/<scene>.png`.
- **`meadow`:** *"A flowering meadow below a priory on a cliff at morning, cypress trees, a far blue sea."*
- **`town`:** *"A street between half-timbered houses at dusk, lanterns lit, a church tower behind."*
- **`forest`:** *"A deep forest road under oaks at dusk, shafts of light, ferns and mossy stones."*
- **`cave`:** *"A mine cavern with timber props, lanterns and glinting gold veins."*
- **`fields`:** *"Dry stubble fields and dust under a hot evening sky, a lone dead tree, distant scarecrows."*
- **`ruins`:** *"The broken walls and arches of an old chapel at sunset, ivy and fallen stones."*
- **`crypt`:** *"A vaulted crypt with stone coffins, candles and cold blue light."*

**Fixes:** "Keep the lower third open and flat, nothing tall on it." · "No people or animals." · "Keep the
door/stair at the same place: [x]% across."

---

## Batch 4 · Weapons, shields, helmets, cloaks, shoulder guards

These are rigid parts (they don't bend), on the phase-1 style of template: grey silhouettes on green, each labelled.

### Setup message (attach the two style references)
Use the phase-1 setup message from `art/painted/PROMPTS.md` unchanged (it is the one Gemini already knows). Then send
one message per sheet.

**`blades`** (attach `art/painted/templates/blades.png`)
```
Template "blades": swords, daggers and a scythe, each upright with the point up, the grip at the bottom.
- sword: a plain arming sword, steel blade, brown leather grip, iron cross-guard and round pommel.
- sword (trimmed): a knight's sword with a brass guard and a MAIN leather grip.
- sword (ornate): an engraved longsword with a gilt guard, an ACCENT grip and a gem in the pommel.
- training sword: a wooden practice sword, pale wood with a cord-wrapped grip.
- hirschfanger: a short hunting sword with a stag-horn grip and a shell guard.
- dagger: a plain steel dagger with a wooden grip.
- scythe: a farmer's scythe, curved steel blade on a long wooden snath.
```
**`hafts`** (attach `hafts.png`)
```
Template "hafts": maces, axes, clubs and staves, upright, the grip at the bottom.
- staff: a plain wooden quarterstaff with iron caps. - staff (ornate): a mage's staff of dark wood with a carved ACCENT crystal held in silver claws at the top.
- bow: a wooden longbow with a leather grip, strung. - warhammer: a steel war hammer on an iron-banded haft.
- axe: a broad-bladed steel axe on a wooden haft. - mace: a flanged iron mace with a leather grip.
- branch: a crooked tree branch with a few leaves, used as a club. - club: a heavy knotted wooden club.
- wand: a short carved wand of pale wood with a MAIN gem at the tip.
```
**`offhands`** (attach `offhands.png`)
```
Template "offhands": off-hand things, seen from the side, as held in the left hand.
- shield: a round wooden shield with an iron boss and rim, painted MAIN. - shield (trimmed): a heater shield, MAIN with an ACCENT chevron. - shield (ornate): a steel-rimmed heater shield, MAIN with a gold sun emblem and ACCENT border.
- tome: a thick leather-bound book with brass corners and an ACCENT ribbon. - dagger: a parrying dagger with a side ring.
- brazier: a small iron fire basket on a chain, with glowing coals. - censer: a brass incense censer on a chain, smoking.
- root: a gnarled living root with small leaves and a glow at the tip. - snowglass: a pale blue ice crystal in a silver cage.
```
**`headgear_b`** (attach `headgear_b.png`)
```
Template "headgear_b": helmets and hats, each fitted over the thin dark-green head outline. Paint ONLY the helmet or hat:
no head, face, hair, beard, ears or neck, and no mannequin. Inside the face opening and under the brim is flat green.
- helm: a plain round steel cap with a nasal bar. - helm (ornate): a crested steel helm with gold edging and MAIN plume.
- crown helm (ornate): a steel helm ringed by a gilt crown. - hood (ornate): a MAIN hood with an ACCENT embroidered edge and a short cape.
- hat (ornate): a tall pointed wizard's hat in MAIN with ACCENT stars and a wide brim.
- scarf: a MAIN wool scarf wrapped over the head and tied. - straw: a wide-brimmed straw hat.
```
**`capes`** (attach `capes.png`)
```
Template "capes": cloaks hanging down the back, side view, and their matching shoulder pieces.
- traveller's cloak (ornate): heavy MAIN wool, ACCENT lining showing at the edge, a silver brooch.
- mage's mantle (ornate): MAIN with an embroidered ACCENT border of stars.
- knight's cape (ornate): MAIN with a gold-fringed hem.
- shoulder pieces (ornate): cloak cape with a brooch; robe mantle with ACCENT embroidery; tooled leather spaulder; engraved steel pauldron with gold edging.
```
**`pauldrons`** (attach `pauldrons.png`)
```
Template "pauldrons": plain shoulder guards, side view. - robe mantle: a short MAIN shoulder cape. - leather: a brown leather spaulder with rivets. - plate: a plain steel pauldron with one lame.
```

---

## Batch 5 · Creatures

Same setup message as batch 4, then one sheet per creature. Each piece is one cut-out part of a puppet: paint only
that part, seen from the side, facing right. Creatures use natural colours (no cobalt or magenta keys).

- **`wolf`** (attach `wolf.png`): *"A lean grey wolf, shaggy winter coat, pale belly. body: the body without legs,
  head or tail. head: the head with ears up, mouth closed. front leg, back leg: one of each, hanging. tail: bushy,
  hanging."*
- **`jackal`** (attach `jackal.png`): *"A dust jackal: sandy coat, big ears, thin legs. Same parts as the wolf."*
- **`bear`** (attach `bear.png`): *"A big brown bear. body: the bulky body without legs or head. head: snout forward.
  leg: one thick leg with claws. tail: a stub."*
- **`bat`** (attach `bat.png`): *"A huge cave bat. body: furry body. head: big ears, small fangs. wing: one leathery
  wing spread out."*
- **`golem`** (attach `golem.png`): *"A stone golem made of mossy grey boulders bound with glowing blue runes. Parts:
  torso, head, upper arm, forearm, fist, thigh, foot."*
- **`warden`** (attach `warden.png`): *"The Grave Warden, an armoured undead guardian: rusted black plate, a tattered
  grave shroud, cold blue eyes in a skull helm. Parts: torso, shroud (hanging cloth), head, upper arm, forearm, fist,
  thigh, foot."*
- **`burrowkin`** (attach `burrowkin.png`): *"A burrowkin: a stocky mole-like miner, dark velvet fur, a long pink
  snout, a candle-lit miner's helmet, a leather apron. Parts: torso, head, upper arm, forearm, hand (with claws),
  thigh, foot, pick (a miner's pick)."*
- **`scarecrow`** (attach `scarecrow.png`): *"A blighted hollowman: a scarecrow come alive, sackcloth head with
  stitched eyes and a pointed hat, a ragged coat with straw poking out, stick limbs. Parts: torso, head, upper arm,
  forearm, hand (straw fingers), thigh, shin, foot, scythe."*

---

## What happens after you send pictures

1. The agent cuts them, checks them in game (battle, world, character screens, every animation), and shows you
   before/after shots.
2. Anything off gets a one-line fix prompt for Gemini, or a nudge in the cutter's config.
3. Each batch goes in as a new version. The old art stays as the fallback, so a missing sheet never shows as a hole.
