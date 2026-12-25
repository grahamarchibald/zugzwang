# Gemini art for Chapter 2, "Ash and Bells" (König Zark)

Every picture Chapter 2 needs, as prompts that `tools/gemini_paint.py` sends one after another. The story and the
screens are in `docs/CHAPTER2.md`. Same style, templates and rules as the Chapter 1 pack
(`docs/art/GEMINI_OVERHAUL.md`): scenes match `art/gemini/style_ref.png` and `art/gemini/style.txt`; outfits use
the profile templates; parts and creatures use the phase-1 templates in `art/painted/templates/`.

## Run it

```
python3 tools/gemini_paint.py --list
python3 tools/gemini_paint.py --batch ch2 --dry-run
python3 tools/gemini_paint.py --batch ch2
python3 tools/gemini_paint.py --batch ch2 --via api
python3 tools/gemini_paint.py --only zark_m heads_ch2 --redo --takes 3
```

`--batch ch2` runs the four Chapter 2 batches in order: `ch2_scenes` (19), `ch2_people` (12), `ch2_parts` (7) and
`ch2_creatures` (4), 42 pictures in all. Each batch also runs on its own (`--batch ch2_people`). A picture that
exists is skipped, so the same command picks up where it stopped. Then push the pictures; I cut and fit them.

**König Zark's face.** The prompts describe a look (a pale, round, boyish face, a fixed polite smile, short curls
combed forward) and never name anyone. If Gemini refuses a sheet or the face comes out too far off, run that sheet
again with `--redo --takes 3` and keep the best.

## Batch ch2_scenes · 14 screens and 5 battle backdrops

Wide 3:2 paintings, no people, feet at 78% of the height (battle backdrops at 70%). Saved to
`art/gemini/scenes/<id>.png`. Positions are fractions of the width from the left.

### The 14 screens

**Eisenfurt, the city (levels 10 to 11)**
1. **`ef_bridge` The Bridge Market** (exits: left edge, right edge, and stone steps down at 82–92% across): *"A wide
   old stone bridge over a broad river at late morning, lined on both sides with tall, narrow half-timbered houses
   that lean out over the water, their ground floors open as shops with awnings. In the middle, a large wooden notice
   wall on posts, covered edge to edge with pinned papers, ribbons and scraps (no readable writing). Market stalls
   with crates of fish, cabbages and copper pots. A tall pole with a round polished mirror at its top looks down on
   the bridge. Stone steps lead down from the bridge at 82–92% across. Open cobbles in front, open to both edges."*
2. **`ef_guild` Bell-Founders' Row** (exits: left edge, right edge, and a wide foundry door at 44–56% across, its
   sill at 74% height): *"A narrow street of soot-blackened stone workshops at dusk. In the middle, a tall foundry
   with a wide arched door (44–56% across) glowing orange from the furnace inside. Bronze bells of every size hang
   from a heavy timber gantry above the street; clay bell moulds and stacks of firewood stand by the walls. Smoke
   rising from tall chimneys into an amber sky. Open cobbles in front, open to both edges."*
3. **`ef_dom` Cathedral Square** (exits: left edge, right edge, and the great door of a grand building at 66–78%
   across, its sill at 74% height): *"A wide cobbled square at golden hour. On the left, the front of a Gothic
   cathedral with a rose window and a tall spired bell tower. On the right, a grand new white stone building, the
   House of Faces: its whole front is set with rows of small round windows like watching eyes, and painted round
   portrait medallions between them, simple and sketchy; tall blue banners hang from it, each with a white endless
   looped knot; its great double door is at 66–78% across. A fountain in the middle. Open cobbles in front, open to
   both edges."*
4. **`ef_faces` Inside the House of Faces** (exit: the open double door at the left, 4–14% across): *"A vast
   scriptorium hall inside a white stone building, lit through tall windows. Every wall is covered floor to ceiling
   with hundreds of small framed portraits, simple sketchy faces in rows like a giant album. Tall shelves of thick
   ledgers, slanted writing desks with inkpots and quills, a rolling library ladder. At the back, on a raised lectern,
   an enormous open book with a portrait on each page. An open double door on the far left (4–14% across). A polished
   stone floor in front."*
5. **`ef_cellars` The Cellars under the Bridges** (exit: stone stairs up at the left, 6–16% across): *"Low vaulted
   brick cellars under a bridge, lit by a few red-glassed lanterns. A dark water channel runs along the back wall under
   the arches, with a small moored rowing boat. Smugglers' crates, barrels and coiled ropes against the walls, chains
   on hooks, a heavy table with a scale. A narrow stone stair climbs up at the far left toward daylight. An open
   flagstone floor in front."*

**The deep Eichwald (levels 11 to 13)**
6. **`ew_toll` The Toll Gate** (exits: left edge, right edge): *"A forest road through tall oaks at morning, mist
   between the trunks. Across the middle of the road, a new toll gate: a long striped barrier pole on a post, raised,
   a small fresh-timbered toll booth with a hatch, a blue banner on a pole with a white endless looped knot, and a tall
   post with a round polished mirror on top that looks down the road. Stacks of seized goods behind the booth. Open
   road in front, open to both edges."*
7. **`ew_kiln` The Charcoal Burners' Clearing** (exits: left edge, right edge): *"A clearing in a dark pine forest
   at dusk, full of drifting smoke. Three big domed charcoal kilns covered in earth and turf, smoking from the top; one
   half-opened and glowing red. Neat stacks of split logs, long rakes and shovels leaning on them, a low log hut with a
   sod roof, a water barrel. Black soot on the ground at the edges. Open trodden ground in front, open to both
   edges."*
8. **`ew_burned` Brandholz, the Burned Village** (exits: left edge, right edge): *"A small forest village burned
   down, at night under a smoky red moon. The black charred frames of half-timbered houses, a fallen roof, a stone
   chimney left standing, a well with a broken roof, embers still glowing in the ruins and thin smoke rising. Scorched
   trees around. Open burned ground in front, open to both edges."*
9. **`ew_grotto` The Moss Grotto** (exit: left edge): *"A great cave mouth in a forest cliff, inside a soft green
   grotto. Thick moss and ferns hang from the rock, a thin waterfall falls into a clear pool on the right, old standing
   stones carved with spirals and leaves stand in a half circle, small pale glowing mushrooms in the moss. Shafts of
   daylight from a hole in the roof. A mossy rock floor in front, open to the left edge."*

**The Aschenberg (levels 13 to 15)**
10. **`ab_road` The Ash Road** (exits: left edge, right edge): *"A road climbing a grey ash mountain at dusk, hairpin
    bends cut into slopes of grey cinders and black rock. Dead, bleached trees, a waystone, a roadside shrine with a
    small bronze bell. High above at the top right, a dark basalt fortress on the summit, faint smoke from the crater
    behind it. Open road in front, open to both edges."*
11. **`ab_gate` The Gate of Burg Aschenberg** (exits: left edge, and the open fortress gate at 58–72% across, its
    sill at 74% height): *"The front of a dark basalt fortress at night. A great arched gate with an iron portcullis
    half raised (58–72% across), flanked by two round towers. Tall blue banners with a white endless looped knot hang
    from the walls; braziers burn on the battlements. On tall iron posts along the wall, round polished mirrors face the
    road. Grey ash drifts on the ground. Open paved ground in front, open to the left edge."*
12. **`ab_hall` The Hall of Mirrors** (exits: the gate at the left, 4–14% across, and a stair down at the right,
    84–94% across): *"A long throne hall of black basalt lit by iron braziers. Every wall is hung with hundreds of
    round and oval mirrors in iron frames, catching the firelight. At the back on a dais, a high throne of black iron
    with a back shaped like a looped knot, and beside it on a lectern a huge open book. Blue banners with a white
    looped knot between the pillars. An open gate on the far left (4–14% across) and a stair going down on the far right
    (84–94% across). A polished stone floor in front."*
13. **`ab_pit` The Bell Pit** (exit: a stair up at the left, 6–16% across): *"A huge cavern deep under a mountain,
    lit red by a lava vent. In the middle, a giant bronze bell, taller than a house, half out of its clay mould, hanging
    from chains on a timber crane. Channels of glowing molten bronze, crucibles, scaffolding and rope ladders. A stair cut
    into the rock climbs up at the far left. An open rock floor in front."*
14. **`ab_crater` The Crater Rim** (exit: left edge): *"The rim of a dead volcano at night under stars. On the right,
    a giant timber frame on the edge of the crater, and in it a huge dark bronze bell streaked with grey ash, its rope
    hanging down. Far below on the left, the valley with the lights of towns and a river. Thin smoke rising from the
    crater. Open rocky ground in front, open to the left edge."*

### The 5 battle backdrops

- **`bridge`:** *"A fight on an old stone bridge lined with leaning half-timbered houses at dusk, lanterns lit, the
  river below."*
- **`cellar`:** *"Vaulted brick cellars under a bridge, red lanterns, a dark water channel along the back."*
- **`kilns`:** *"A smoky charcoal-burners' clearing in a pine forest at dusk, earth-covered kilns glowing red."*
- **`ashslope`:** *"A grey ash mountainside at dusk, black rocks and dead bleached trees, a fortress high above."*
- **`mirrorhall`:** *"A black basalt hall lit by braziers, the walls hung with hundreds of round mirrors."*

## Batch ch2_people · outfit sheets

On `art/rig/templates/outfit_profile_<m|f>.png`, with the Chapter 1 profile setup message (Batch 7 of
`GEMINI_OVERHAUL.md`). Saved to `art/rig/src_profile/<id>.png`. MAIN (cobalt) and ACCENT (magenta) are recoloured
in the game, so one sheet serves many people.

**1 · `zark_m`: König Zark**
```
Outfit "Zark": the armour of a young warlord king, König Zark.
- BODY: blackened steel plate armour, its surfaces crazed with thin glowing orange-red cracks like cooling embers; under it a plain grey quilted padded coat whose collar shows at the neck and whose hood lies flat between the shoulders; a MAIN sash across the chest from the shoulder to the hip; a wide belt with an ACCENT gem buckle; below the hip, a MAIN armoured skirt of plates edged in black steel to the hem line.
- ARM: a blackened steel arm with the same ember cracks, a grey quilted sleeve showing at the elbow, a black steel gauntlet in a closed fist.
- LEG: blackened steel greaves and a steel sabaton with the same glowing ember cracks; grey padded cloth at the knee.
```

**2 · `faceguard_m`: Zark's Face Guard**
```
Outfit "Face Guard": the king's guard, who watch everyone.
- BODY: a steel breastplate over mail; over it a MAIN tabard to the hem line with a large white endless looped knot (a figure-eight loop) on the chest and an ACCENT border; a black leather belt.
- ARM: a mail sleeve with a plain steel vambrace, a steel gauntlet in a fist.
- LEG: mail chausses with a steel knee cop, black leather boots.
```

**3 · `founder_m`: bell-founder**
```
Outfit "bell-founder": a master of the bell-founders' guild.
- BODY: a heavy brown leather apron, scorched and spattered with bronze, over a MAIN wool shirt with rolled sleeves; an ACCENT guild sash at the waist with a small bronze bell hanging from it; the apron hangs to the hem line.
- ARM: the MAIN shirt sleeve rolled to the elbow, a thick brown leather gauntlet glove in a fist.
- LEG: dark wool trousers tucked into heavy scorched leather boots.
```

**4 · `crier_m`: Zark's town crier**
```
Outfit "crier": a royal town crier who shouts the king's news.
- BODY: a puffed parti-coloured herald's coat, the front half MAIN and the back half ACCENT, a white endless looped knot badge on the chest, a leather belt with a brass hand-bell and a scroll case; the coat hangs to mid-thigh.
- ARM: a puffed MAIN sleeve slashed to show ACCENT underneath, a cream linen cuff, a bare fist.
- LEG: ACCENT hose and pointed brown leather shoes.
```

**5 · `burner_m`: charcoal burner**
```
Outfit "charcoal burner": a forest charcoal burner, covered in soot.
- BODY: a long sooty smock of undyed linen blackened with charcoal, a MAIN neckerchief, a rope belt with a leather pouch; the smock hangs to mid-thigh.
- ARM: the smock sleeve, soot-black, a leather wrist-wrap, a bare dirty fist.
- LEG: grey wool trousers bound with ACCENT leg wraps, worn clogs of dark wood.
```

**6 · `mosswife_f`: a Moss-Wife**
```
Outfit "Moss-Wife": a small forest spirit of German folklore, an old woman of moss and bark.
- BODY: a dress made of overlapping pale birch bark and thick hanging moss, little white flowers and lichen in it, a belt of twisted root; the dress hangs to the long-robe hem line.
- ARM: a sleeve of soft moss over a thin arm with skin like pale bark, a small closed fist.
- LEG: the whole leg from hip to foot: bark-like skin wrapped in moss, a bare root-like foot.
```

**7 · `cloth_t3_m`: ash-silk robe (tier 3)**
```
Outfit "robe, ash-silk": a high mage's robe for the late game, finer than the ornate robe.
- BODY: a long MAIN robe to the long-robe hem line, quilted in a diamond pattern, a high stiff collar, a broad ACCENT band down the front edge embroidered with small bells, a dark leather belt with a silver clasp and a hanging silver chain with a small bell.
- ARM: the long MAIN sleeve with a deep ACCENT cuff embroidered with bells; a bare fist.
- LEG: the whole leg from hip to shoe: dark grey hose and soft black leather shoes with silver buckles.
```

**8 · `cloth_t3_f`: ash-silk robe (tier 3)**
```
Outfit "robe, ash-silk": a high mage's robe for the late game, finer than the ornate robe.
- BODY: a long MAIN robe to the long-robe hem line, quilted in a diamond pattern, a high stiff collar, a broad ACCENT band down the front edge embroidered with small bells, a dark leather belt with a silver clasp and a hanging silver chain with a small bell.
- ARM: the long MAIN sleeve with a deep ACCENT cuff embroidered with bells; a bare fist.
- LEG: the whole leg from hip to shoe: dark grey hose and soft black leather shoes with silver buckles.
```

**9 · `leather_t3_m`: ash-hide leathers (tier 3)**
```
Outfit "leather, ash-hide": a ranger's armour for the late game, finer than the ornate leathers.
- BODY: a dark grey-brown hardened leather jerkin, tooled with a pattern of oak leaves, small dark iron studs, a MAIN padded coat under it showing at the hem to mid-thigh, an ACCENT sash and a baldric with brass fittings.
- ARM: a MAIN padded sleeve with a hardened dark leather vambrace tooled with oak leaves, a dark leather glove in a fist.
- LEG: dark leather trousers with a tooled knee guard, tall dark boots with ACCENT turned-down cuffs.
```

**10 · `leather_t3_f`: ash-hide leathers (tier 3)**
```
Outfit "leather, ash-hide": a ranger's armour for the late game, finer than the ornate leathers.
- BODY: a dark grey-brown hardened leather jerkin, tooled with a pattern of oak leaves, small dark iron studs, a MAIN padded coat under it showing at the hem to mid-thigh, an ACCENT sash and a baldric with brass fittings.
- ARM: a MAIN padded sleeve with a hardened dark leather vambrace tooled with oak leaves, a dark leather glove in a fist.
- LEG: dark leather trousers with a tooled knee guard, tall dark boots with ACCENT turned-down cuffs.
```

**11 · `plate_t3_m`: ash-steel plate (tier 3)**
```
Outfit "plate, ash-steel": a knight's armour for the late game, finer than the ornate plate.
- BODY: fluted dark grey ash-steel plate with fine gilt edges, a MAIN surcoat over it to the hem line with an ACCENT border and a small embroidered bell on the chest, a gilt belt.
- ARM: a dark ash-steel arm harness with a gilt-edged couter at the elbow, a fluted steel gauntlet in a fist.
- LEG: dark ash-steel cuisses, greaves and a pointed sabaton, fluted, with gilt edges.
```

**12 · `plate_t3_f`: ash-steel plate (tier 3)**
```
Outfit "plate, ash-steel": a knight's armour for the late game, finer than the ornate plate.
- BODY: fluted dark grey ash-steel plate with fine gilt edges, a MAIN surcoat over it to the hem line with an ACCENT border and a small embroidered bell on the chest, a gilt belt.
- ARM: a dark ash-steel arm harness with a gilt-edged couter at the elbow, a fluted steel gauntlet in a fist.
- LEG: dark ash-steel cuisses, greaves and a pointed sabaton, fluted, with gilt edges.
```

## Batch ch2_parts · heads, hair, headgear, weapons, capes

The phase-1 setup message (`art/painted/PROMPTS.md`), one existing template each, saved to
`art/painted/src/<id>.png`. Every silhouette on the template gets a piece; the ones the chapter doesn't need become
extra choices for townsfolk.

**`heads_ch2`** (attach `heads.png`)
```
Template "heads", painted with new faces.
- head (masculine): King Zark's head, BALD because his hair is a separate piece. Side profile facing right. A pale young man of about thirty with a smooth, round, boyish face, a short straight nose, a small polite closed-mouth smile that never reaches the eyes, a large round unblinking eye looking straight ahead, light eyebrows, a soft jaw, a short neck.
- head (feminine): a Moss-Wife's head, BALD (her hair is separate): a tiny old woman's face with skin like pale birch bark, deep kind wrinkles, a long nose, bright dark eyes, little tufts of moss for eyebrows.
- beard pieces, only the beard hair in neutral grey where the dark-green outline shows the face: stubble: a charcoal burner's sooty stubble; short: a rough short beard; full: a bell-founder's big singed full beard; moustache: a town crier's long waxed moustache curled up at the tips.
```

**`hair_ch2`** (attach `hair_a.png`)
```
Template "hair_a", painted with new hairstyles, in neutral grey only, no colour. Each one sits on the scalp where the dark-green head outline shows. Paint only the hair, never the face or head.
- curly: King Zark's hair: short, tight curls combed forward into a short straight fringe low on the forehead, cut close above the ear and at the back, like the hair on a Roman emperor's marble bust.
- back long: long hanging hair made of strands of moss and lichen, falling down the back.
- bun: a tight round bun high on the back of the head, a few loose strands.
- long: long straight hair parted in the middle, tucked behind the ear.
- short: short hair standing up in spikes, singed at the tips.
- cropped: a very short soldier's crop.
```

**`headgear_ch2`** (attach `headgear_b.png`)
```
Template "headgear_b", painted with new headgear, each fitted over the thin dark-green head outline. Paint ONLY the helmet, hat or crown: no head, face, hair, beard, ears or neck. Inside the face opening and under the brim is flat green.
- crown helm (ornate): King Zark's crown, with no helmet: a tall circlet of black iron spikes, cracked with thin glowing orange embers, an ACCENT gem at the front; it sits high on the head, open at the top, so the hair shows above the brow under it.
- helm: a Face Guard's closed steel helm: the whole front of the face is one round polished mirror of bright silver, with no eye slits to be seen.
- helm (ornate): a Face Guard captain's mirror helm like the first, with a gilt rim and a MAIN plume.
- hood (ornate): the Arch-Cantor's MAIN hood with an ACCENT border embroidered with small bells, and an ash-grey mask shaped like the mouth of a bell over the face opening.
- hat (ornate): a town crier's tall MAIN hat with an ACCENT band and a long white feather.
- scarf: a bell-founder's scorched brown leather coif tied under the chin.
- straw: a charcoal burner's battered black felt hat with a wide floppy brim.
```

**`blades_ch2`** (attach `blades.png`)
```
Template "blades", painted with new blades, each upright with the point up, the grip at the bottom.
- sword: an ash-steel arming sword: a dark grey steel blade with faint orange temper lines, a blackened guard and pommel.
- sword (trimmed): an ash-steel knight's sword with a gilt guard and a MAIN leather grip.
- sword (ornate): King Zark's sword: a black longsword with thin glowing ember cracks along the blade, a cross-guard bent into a looped knot, an ACCENT grip and a red gem in the pommel.
- training sword: a Face Guard's plain steel sword with a looped-knot pommel.
- hirschfanger: an ash-steel hunting sword with a black horn grip.
- dagger: an ash-steel dagger with a blackened grip.
- scythe: a charcoal burner's long iron poker with a hooked end on a long wooden pole.
```

**`hafts_ch2`** (attach `hafts.png`)
```
Template "hafts", painted with new hafted weapons, upright, the grip at the bottom.
- staff (ornate): a staff of dark ash wood with a glowing ember crystal held in black iron claws at the top.
- staff: a Choir bell-staff: a pale wooden staff topped by a small bronze bell.
- bow: an ash-wood longbow with dark iron tips and a MAIN grip, strung.
- warhammer: a bell-founder's huge iron forge hammer on a long haft.
- axe: an ash-steel bearded axe with faint orange temper lines.
- mace: an ash-steel flanged mace whose flanges glow faintly orange.
- branch: a Moss-Wife's living staff: a twisted branch grown over with moss and small white flowers.
- club: a charred club with embers still glowing in its cracks.
- wand: a short wand of black ash wood with a glowing ember tip.
```

**`offhands_ch2`** (attach `offhands.png`)
```
Template "offhands", painted with new off-hand things, seen from the side, as held in the left hand.
- shield (ornate): a Face Guard captain's MAIN heater shield with a white endless looped knot and a gilt rim.
- shield (trimmed): an ash-steel heater shield, dark grey with an ACCENT rim and rivets.
- shield: a round shield of charred oak with an iron rim and boss.
- tome: a small copy of the Book of Faces: a thick white leather book whose cover is set with rows of tiny round portrait medallions.
- dagger: an ash-steel parrying dagger with a side ring.
- brazier: a bell-founder's crucible on a chain, full of glowing molten bronze.
- censer: a Choir handbell: a bronze bell held by its wooden handle.
- root: a Moss-Wife's mossy root with one glowing pale blossom at the tip.
- snowglass: a hand mirror in an ornate silver frame, its glass faintly glowing.
```

**`capes_ch2`** (attach `capes.png`)
```
Template "capes", painted in exact profile, facing right, to hang on a puppet seen from the side. Each cloak hangs from the shoulders straight down the back in a few soft vertical folds, close to the body; nothing of it shows in front of the throat.
- traveller's cloak (ornate): an ash-wool cloak in MAIN with an ACCENT lining and a black iron brooch shaped like a small bell.
- mage's mantle (ornate): MAIN with an ACCENT border embroidered with small bells.
- knight's cape (ornate): King Zark's royal cape: long MAIN velvet, a thick collar of grey ash-coloured fur, its hem ragged and singed, with a few glowing sparks.
- shoulder pieces (ornate): cloak cape with a bell brooch; robe mantle with bell embroidery; dark tooled leather spaulder with oak leaves; King Zark's blackened steel pauldron with glowing ember cracks and three short spikes.
```

## Batch ch2_creatures · 4 creatures

The phase-1 setup message; each on an existing creature template, saved to `art/painted/src/<id>.png`. Each piece
is one cut-out part of a puppet, seen from the side, facing right, in natural colours (no cobalt or magenta).

- **`ashhound`** (attach `wolf.png`): *"An ash-hound: a lean hound made of grey ash and cinders, its coat like crumbling
  burnt paper, glowing orange cracks along the ribs, ember eyes. body: the body without legs, head or tail. head: the
  head with ears back, jaws slightly open showing glowing teeth. front leg, back leg: one of each, hanging. tail: a
  thin tail trailing smoke."*
- **`coalgolem`** (attach `golem.png`): *"A charcoal golem: a hulking figure of black charcoal lumps and charred logs,
  glowing red-orange in the cracks between them, wisps of smoke. Parts: torso, head (a lump with two glowing slits),
  upper arm, forearm, fist, thigh, foot."*
- **`gargoyle`** (attach `bat.png`): *"A bell gargoyle: a small winged demon of grey weathered stone, horned, with a
  bronze bell hanging from a chain round its neck. body: the crouching stone body with short legs and a curled
  tail. head: a horned grotesque head with an open mouth. wing: one stone bat wing spread out."*
- **`feuermann`** (attach `warden.png`): *"The Feuermann, a burning ghost of German folklore: the shape of a tall thin
  man made of flickering flames and glowing embers, dressed in the black charred rags of a village smith. Parts:
  torso, shroud (charred rags hanging, trailing sparks), head (a skull of fire with dark eye holes), upper arm,
  forearm, fist (burning), thigh, foot."*

## After painting

Push the pictures (or tell me they're in). Then I cut the scenes (`tools/cut_scene.py`), the outfits
(`tools/cut_rig.py`) and the parts (`tools/cut_parts.py --library`, after marking each piece), check every one in
the game, and ask for redos by id where something is off.
