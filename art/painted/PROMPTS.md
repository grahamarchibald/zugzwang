# Painted parts: Gemini prompts, phase 1

Phase 1 replaces the drawn hero with painted pieces: five outfits (homespun, traveller's cloak, trimmed robe, studded
leather, surcoat over plate), heads, beards, hair and helmets. That is 12 sheets.

## How to run it

1. Start one new Gemini chat and keep every sheet in it, so the style stays the same.
2. Send the **setup message** with two style references attached:
   - `art/painted/src/paladin_body.jpg` (your first Gemini sheet)
   - one of your woodcut contact sheets
3. For each sheet, attach its template, `art/painted/templates/<sheet>.png`, and send its message. Wait for the
   picture before sending the next one.
4. Download each result at full size and name it after its sheet (`plate_body.png` and so on). Send them back in
   chat, or put them in `art/painted/src/`.
5. If a sheet comes back wrong, reply in the same chat with what is wrong, e.g. "keep each piece inside its grey
   outline" or "no green inside the pieces". Re-roll if needed.

Then name each painted piece in `art/painted/library.json` (a pixel on it) and run
`python3 tools/cut_parts.py --library`. Gemini rearranges the page rather than painting in place, so the cutter
fits each piece to its drawn part's outline from the template.

**Lessons from round 1, for the next sheets:**
- Ask for torsos **exactly side-on with the armhole closed**. Gemini drew three-quarter torsos with open
  armholes, which `fill` has to paint over.
- Gemini adds mannequin knobs at joint ends. They mostly hide under the next piece, but on skirts and necks they
  need `crop`. Add "no mannequin or joint balls" to the prompt.
- It kept every colour key correctly. Keep that part of the setup message as it is.

---

## Setup message (attach the two style references)

```
I am making a 2D side-view RPG. Its characters are jointed paper puppets (like a German Hampelmann): every body part is a separate cut-out piece that the game hangs on a skeleton and animates. Please paint those pieces for me.

STYLE: a hand-coloured late-medieval German woodcut print (Bilderbogen), like the attached references: firm dark-brown ink outlines, fine parallel hatching in the shadows, flat muted watercolour fills, pale paper-white highlights. No gradients, no airbrush, no 3D-render look, no photo realism.

With each message I will attach a TEMPLATE: a flat green page with grey silhouettes. Paint over the template:
1. Replace every grey silhouette with the piece named in the small dark-green label above it. Keep each piece in exactly the same place, at the same size and with the same outline as its silhouette. Never move, enlarge or shrink a piece.
2. Keep the background flat pure green (#00FF00) everywhere else: no shadow, ground, texture, frame or text. Pieces must not touch each other.
3. Leave out the labels and any thin dark-green head outlines. They are only guides.
4. Every piece is seen from the side, the figure facing right, hanging straight down, as a single cut-out piece. Never paint a whole person, a body or a mannequin inside the clothes.
5. Colour rules, so the game can recolour the pieces:
   - MAIN cloth: bright cobalt blue (#2050E0), with normal shading and hatching.
   - ACCENT cloth and trim: bright magenta (#E020C0).
   - Hair and beards: neutral grey only, no colour at all.
   - Skin: one natural medium skin tone.
   - Everything else in natural colours: steel, brass and gold, brown leather, undyed cream linen, dark wood.
   - Never use any green inside a piece.

Reply only "ready". I will send the first template next.
```

---

## 1 · homespun (attach templates/homespun.png)

```
Template "homespun": plain homespun peasant clothes, the starting outfit. Worn, patched, humble.
- chest and back: a loose wool tunic in MAIN, laced at the neck with a cord, one sewn-on patch, a rope belt at the waist.
- skirt / coat tail: the tunic's lower part, down to mid-thigh, in MAIN, with a frayed hem.
- thigh: undyed linen hose.
- lower leg: undyed linen hose wrapped in criss-cross linen leg wraps.
- boot: a simple ankle-high soft leather turnshoe.
- upper arm: the tunic sleeve in MAIN.
- forearm: the sleeve rolled up, bare skin at the wrist.
- hand / glove: a bare hand closed in a fist around an invisible round handle. Leave the hole through the fist as green background.
```

## 2 · cloak (attach templates/cloak.png)

```
Template "cloak": a traveller's cloak, worn over the homespun clothes.
- cloak, hanging behind: a long, heavy wool cloak seen from the side, hanging down the back, in MAIN, with two sewn patches in ACCENT. At the top, the rolled-down hood bunched at the shoulder.
- shoulder: the cloak's short shoulder cape over the near shoulder, in MAIN, with a brass ring brooch.
```

## 3 · robe_body (attach templates/robe_body.png)

```
Template "robe_body": a trimmed robe for a mage or priest (level 4+).
- chest and back: a wool robe in MAIN with an embroidered ACCENT border down the front opening and around the collar. A leather belt with a brass buckle and a small pouch.
- skirt / coat tail: the robe's lower part, ankle length, in MAIN, with straight folds and a wide ACCENT border at the hem.
- thigh and lower leg: the robe's cloth falling over the leg, in MAIN, with straight vertical folds.
```

## 4 · robe_arms (attach templates/robe_arms.png)

```
Template "robe_arms": the same trimmed robe, arms and shoe.
- upper arm: a wide robe sleeve in MAIN.
- forearm: the sleeve widening into a bell cuff with an ACCENT border.
- hand / glove: a bare hand closed in a fist around an invisible round handle. Leave the hole through the fist as green.
- shoulder: a short, rounded shoulder mantle in MAIN with an ACCENT edge.
- boot: a soft, slightly pointed leather shoe.
```

## 5 · leather_body (attach templates/leather_body.png)

```
Template "leather_body": studded leather armour for a hunter or rogue (level 4+). The leather stays its natural dark brown, with rows of brass studs.
- chest and back: a studded leather jerkin with a diagonal strap across the chest. An ACCENT wool undertunic shows at the collar.
- skirt / coat tail: the jerkin's lower part, split into hanging studded leather strips, with the ACCENT undertunic hem showing below.
- thigh: dark brown wool trousers.
- lower leg: a tall leather boot shaft with two straps and buckles.
```

## 6 · leather_arms (attach templates/leather_arms.png)

```
Template "leather_arms": the same studded leather, arms and boot.
- upper arm: a studded leather sleeve.
- forearm: a leather bracer laced with cord.
- hand / glove: a fingerless leather glove closed in a fist around an invisible round handle. Leave the hole through the fist as green.
- shoulder: a layered, studded leather shoulder guard.
- boot: the foot of a leather boot with a low heel and a buckle.
```

## 7 · plate_body (attach templates/plate_body.png)

```
Template "plate_body": a knight's surcoat over mail and plate (level 4+).
- chest and back: an undyed cream linen surcoat with a large cross pattée in ACCENT on the chest. Mail shows at the armhole and neck. A leather belt.
- skirt / coat tail: the surcoat's lower part, to the knee, in cream linen with an ACCENT band at the hem. Mail shows below.
- thigh: a steel cuisse (thigh plate) over mail.
- lower leg: a steel greave with a domed knee cop at the top.
```

## 8 · plate_arms (attach templates/plate_arms.png)

```
Template "plate_arms": the same knight, arms and foot.
- upper arm: a mail sleeve with a steel upper-arm plate.
- forearm: a steel vambrace with a small elbow cop at the top.
- hand / glove: a steel gauntlet closed in a fist around an invisible round handle. Leave the hole through the fist as green.
- shoulder: a round steel spaulder of three overlapping plates.
- boot: a steel sabaton (armoured shoe) with a pointed toe.
```

## 9 · heads (attach templates/heads.png)

```
Template "heads": heads and beards.
- head (masculine) and head (feminine): BALD heads, because hair is a separate piece. Side profile facing right. Inked eye, eyebrow, nose, lips and ear, with a short neck at the bottom. A man in his thirties with a firm jaw; a woman in her twenties with a softer jaw. Eyebrows dark grey.
- beard pieces (stubble, short, full, moustache): only the beard hair, in neutral grey, sitting where the dark-green outline shows the face. Never paint the face itself.
```

## 10 · hair_a (attach templates/hair_a.png)

```
Template "hair_a": hairstyles in neutral grey only, no colour. Each one sits on the scalp where the dark-green head outline shows. Paint only the hair, never the face or head.
- short, cropped, curly, bun, long: the hair seen from the side.
- hair, back: long: the part of long hair that hangs behind the head and neck.
```

## 11 · hair_b (attach templates/hair_b.png)

```
Template "hair_b": more hairstyles, same rules: neutral grey only, paint only the hair.
- ponytail, braid, braids: the hair on the head seen from the side, tied back.
- hair, back pieces: what hangs behind the head. A ponytail, one long single braid, or two braids.
```

## 12 · headgear (attach templates/headgear.png)

```
Template "headgear": helmets and hoods, each fitting the head where the dark-green outline shows. Leave the face opening empty (green).
- helm: a steel sallet with a narrow eye slit and a flared tail at the back.
- crown helm: a steel cap with a gold crown circlet and a mail curtain (aventail) hanging over the neck.
- hood: a medieval Gugel hood in MAIN, with a dagged (zigzag-cut) shoulder cape and a long pointed tail at the back.
- hat: a tall pointed wizard's hat in MAIN with a wide brim and an ACCENT band.
```
