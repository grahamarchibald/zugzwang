# Gemini art for the bag: item icons, the crest and the atlas (0.72)

One hand-coloured woodcut for every item, sixteen to a sheet, and two pictures for the title screen.
`tools/gemini_paint.py` sends them; `tools/cut_icons.py` cuts them.

**Status: all ten sheets, the crest and the atlas are painted and cut (0.72.2).** New items go on a new sheet at the end.

## Run it

```
python3 tools/gemini_paint.py --batch icons --via api
python3 tools/cut_icons.py
godot --headless --path . --import
```

Ten icon sheets. `--batch brand` paints two more pictures, the crest and the atlas (cut by the same command). A sheet that exists is
skipped, so the same command picks up where it stopped. The game shows whatever is cut and keeps the drafts for the
rest, so you can stop after any sheet and look. If a sheet has a bad picture on it:

```
python3 tools/gemini_paint.py --only icons_03 --redo --takes 2 --via api
python3 tools/cut_icons.py --sheet icons_03 --take 1
python3 tools/cut_icons.py --sheet icons_03 --take 2 --only iron_shield turmwall
```

The first of those two cuts the whole sheet from take 1; the second then replaces only the named icons from take 2.

## Rules for every icon

The object alone, no frame, no tile, no rarity colour behind it: the game draws those. The background is one flat
pure green (#00FF00), keyed out by the cutter, so greens on an object stay dull and dark (moss, pine, bottle glass).

### Icon setup message

```
Draw a sheet of game inventory icons in the style of a 15th-century hand-coloured German woodcut (a Bilderbogen):
bold, slightly uneven black ink outlines, parallel hatching for the shadows, and flat watercolour washes in a limited
palette of vermilion, cobalt, ochre, pine green, warm brown, iron grey and unpainted paper white. No gradients, no
glossy digital shading, no 3D render.

Layout: a square sheet divided into a [N] x [N] grid of equal square cells, as in the attached template. One object in
each cell, centred, filling about 80% of the cell, with clear background on every side. Objects never touch each other
or cross into a neighbouring cell. Light from the upper left.

Every object is a single clear silhouette that can still be recognised at 40 pixels: few, large details, thick outer
contour. Weapons lie on the diagonal, the grip at the lower left and the business end at the upper right.

The whole background is one flat, pure, bright green (#00FF00) with no texture, shadow, ground, frame or grid line.
Never use bright green on an object: moss, leaves and glass are dull and dark. No letters, numbers, labels, borders or
people anywhere on the sheet.

The objects, reading left to right, top row first:
```

## Batch icons

**`icons_01`** · Blades and axes · 4x4
- `worn_longsword`: a plain old longsword, nicked grey blade, cracked brown leather grip, simple straight crossguard
- `bandit_cutlass`: a curved smuggler's cutlass with a brass knuckle guard and a scrap of red cloth tied to the hilt
- `ironbark_blade`: a heavy sword whose blade looks like dark ironwood bark with a bright steel edge, a root-shaped guard
- `wardens_greatblade`: a huge two-handed greatsword, blue-grey, with a skull on the crossguard and a wrapped long grip
- `eisenfurt_arming_sword`: a clean new arming sword with a small bell engraved on the blade and a round brass pommel
- `ash_steel_greatsword`: a broad greatsword of pale ash-grey steel with a wavy grain and a black leather grip
- `krone_sword`: a king's sword with a cobalt grip, a crown-shaped guard and a white endless-knot emblem on the pommel
- `hirschfanger`: a short forester's hunting hanger with a stag-horn grip and a small shell guard
- `roadwarden_hatchet`: a one-handed hatchet with a simple wooden haft and a cobalt cord wrapped below the head
- `bearded_axe`: a long-hafted battle axe with a hooked bearded blade
- `twin_plague`: a sinister bearded axe of dark green-black steel with a jagged edge and a black haft
- `throwing_axes`: two small throwing axes crossed, with leather-bound handles
- `ash_javelins`: three slim javelins with iron leaf-shaped points, tied together with cord
- `knotted_club`: a crude blackthorn club, dark and full of knots, thicker at the top
- `donars_hammer`: a two-handed warhammer with a massive square head carved with a spoked thunder-wheel
- `rusty_pick_head`: a broken rusty pickaxe head without its handle, pitted and orange-brown

**`icons_02`** · Maces, staves and wands · 4x4
- `squires_mace`: a small plain iron mace with a round flanged head and a wooden handle
- `captains_mace`: a six-flanged steel mace with a red leather grip and a brass ring
- `wardens_lightbringer`: a radiant golden mace whose head is a sun with short triangular rays
- `roadwarden_mace`: a flanged iron mace with a mill-wheel stamped on the round head
- `bellfounders_mace`: a mace whose head is an upside-down bronze church bell
- `mirror_mace`: a mace with a perfectly polished mirror-bright round head, showing white shine lines
- `apprentice_staff`: a simple straight walking staff of pale wood with a brown leather binding in the middle
- `magus_staff`: a charred black staff topped with a glowing orange cinder held in iron claws
- `wardens_staff`: a bone-white staff topped with a small skull breathing pale blue-green mist
- `damenstab`: an elegant tall white staff topped with a chess queen's crown in gold
- `ash_wood_staff`: a silver-grey ash-wood staff with a few new leaves sprouting from its curled top
- `crater_staff`: a dark staff with a jagged lump of glassy black-and-orange volcanic stone at its head
- `krone_sceptre`: a short royal cobalt-and-gold sceptre whose head is a little bell
- `acolyte_wand`: a thin black wand with a purple flame-shaped tip
- `roadwarden_rod`: a stout signal rod with a small lantern-like glass tip glowing yellow
- `hazel_wand`: a forked hazel twig with a few small sparks at the fork

**`icons_03`** · Wands, bows and shields · 4x4
- `rowan_wand`: a reddish rowan-wood wand with a sprig of red berries tied to it
- `irrlicht_wand`: a slender wand with a glass bulb at its tip holding a small blue will-o'-the-wisp
- `ember_wand`: a wand with a live glowing coal in a cage of twisted wire at the tip
- `shepherds_sling`: a leather sling pouch with two long cords and one round grey stone
- `kupfer_sling`: a finer leather sling with golden weights on its cords and a gold nugget in the pouch
- `hunting_shortbow`: a short simple ash-wood bow, strung, with one arrow laid across it
- `witch_bow`: a gnarled dark yew bow wrapped in roots, its arrow tip dripping dark purple sap
- `wild_hunt_bow`: a large black bow with antler tips and a string of white horsehair
- `aschenberg_longbow`: a tall elegant longbow of pale mountain yew with a red-wrapped grip
- `hunting_bow`: a yew hunting bow beside a small quiver of grey goose-feather arrows
- `light_crossbow`: a small plain wooden crossbow with an iron stirrup, seen from above
- `red_lantern_crossbow`: a crossbow with a red-painted stock and a tiny red lantern hanging from it
- `storm_crossbow`: a heavy steel crossbow with a cobalt stock and a bolt shaped like a lightning flash
- `bridgewatch_crossbow`: a sturdy military crossbow with a cobalt-and-white painted stock and brass fittings
- `wooden_shield`: a round shield of brown planks with an iron boss and rim
- `linden_shield`: a round lime-wood shield painted in red and white swirling quarters with an iron boss

**`icons_04`** · Shields, books and strange things for the left hand · 4x4
- `iron_shield`: a heater shield of grey iron bands with rows of rivets
- `oilblack_buckler`: a small round buckler, tarred pitch black, with a shiny iron boss
- `lindwurm_scale`: a shield made from one enormous dark green dragon scale, rimmed in iron
- `turmwall`: a tall rectangular tower shield painted with a white chess rook on black
- `ash_steel_kite`: a long kite shield of pale grey steel showing a bronze bell inside a ring of ash
- `black_sun`: a black kite shield with a golden sun, the paint worn away along the top edge
- `novice_tome`: a small plain brown leather book with one brass clasp
- `singed_prayerbook`: a prayer book with burnt, curled black edges and a red ribbon, a wisp of smoke above it
- `book_of_bells`: a thick old book with bronze corners and a large bell embossed on its cover
- `ediccar_journal`: a swollen travel journal bound in blue leather, a folded map sticking out, tied with cord
- `bog_orb`: a smoky grey-teal glass orb on a small iron claw stand
- `nixes_mirror`: an ornate hand mirror of dark river-green glass with a silver frame of water lilies
- `sunna_censer`: a brass censer on a chain, pierced with little suns, a curl of smoke rising
- `mandrake_root`: a brown mandrake root shaped like a grumpy little man, wrapped in a red cloth
- `ember_brazier`: a small three-legged iron brazier on a chain, filled with glowing coals
- `holle_snowglass`: a ball of clear pale-blue ice with snowflakes swirling inside, on a wooden foot

**`icons_05`** · Hats, helms and shoulders · 4x4
- `gravewatch_helm`: a closed iron great helm with narrow eye slits, frost on its edges
- `sunward_helm`: an open steel helm with a crown of golden sun rays
- `cinder_hat`: a very wide-brimmed soot-black pointed hat with a lamp wick stuck in the band like a feather
- `kupferknopf_cap`: a round brown leather miner's cap studded with gold buttons
- `erzwacht_helm`: a massive dark iron helm with gold seams running through it like ore
- `glockenwacht_crown`: a bronze helm shaped like a church bell, with a small gold crown around it
- `aschenmantel_hood`: a deep ash-grey hood with scorched edges and red stitching, empty inside
- `krone_crown`: a black iron crown of tall sharp spikes with a small round mirror set in the front
- `kupfer_spaulders`: a pair of iron shoulder plates with worn gilt rivets
- `bearfur_mantle`: a shaggy brown bear-fur shoulder mantle with two claws still hanging from it
- `ember_mantle`: a short dark red shoulder cape with a glowing, smouldering hem
- `erzwacht_pauldrons`: two heavy layered dark iron pauldrons with gilt edges
- `glockenwacht_mantle`: bell-bronze shoulder plates engraved with the tick marks of a clock face, white cloth beneath
- `aschenmantel_shawl`: a ragged grey silk shawl with glowing ember holes along its edge
- `krone_pauldron`: one large cobalt-and-gold shoulder plate stamped with a raised thumb emblem
- `moewenfeder`: a single large white gull feather bound at the quill with silver wire

**`icons_06`** · Coats and light armour, laid out flat from the front · 4x4
- `homespun_clothes`: a simple undyed linen shirt with a rope belt and brown breeches
- `watch_gambeson`: a quilted padded jacket in brown and ochre with diamond stitching
- `lurkerhide_vest`: a sleeveless vest of dark hairy hide laced with straw cord
- `jorys_cloak`: a dashing dark red leather coat with a high collar and a black sash
- `wreckers_coat`: a long black oilcloth sea coat over chain mail, with brass buttons and white salt stains
- `copperstud_jerkin`: a brown leather jerkin covered in rows of small gold studs
- `ash_hide_jerkin`: a smoke-grey leather jerkin with dark straps
- `ash_hide_brigandine`: a grey brigandine with neat rows of steel rivets and a red lining at the neck
- `apprentice_robes`: a plain blue wool robe with a rope belt
- `acolyte_robe`: a purple choir robe with a black flame embroidered on the chest
- `ash_silk_robe`: a pale grey silk robe with wide sleeves and a dark blue sash
- `ash_silk_vestments`: a rich silver-grey layered robe embroidered with white snowflakes
- `aschenmantel_robe`: a black-and-ash robe with glowing red lines of embroidery along the hem
- `squires_plate`: a simple dented breastplate with leather straps
- `golemstone_plate`: a breastplate made of grey slabs of stone bound with iron
- `ash_steel_cuirass`: a smooth blue-grey steel cuirass with a pointed waist

**`icons_07`** · Heavy armour and cloaks, hanging as if on a peg · 4x4
- `watch_plate`: a heavy honest steel breastplate with a cobalt-and-white sash
- `erzwacht_cuirass`: a massive dark iron cuirass veined with gold
- `glockenwacht_hauberk`: a knee-length chain-mail shirt with a bronze bell plate on the chest
- `adventurers_cloak`: a long pine-green travelling cloak with many small pockets and a round brooch
- `fishwife_shawl`: a knitted blue-grey shawl made of net twine with two cork floats at the corners
- `greyjaw_pelt`: a grey wolf pelt worn as a cloak, the wolf's head as a hood
- `kantor_shroud`: a dark violet hooded cloak stiff with white salt crystals at the hem
- `heron_cloak`: a pale blue cloak painted with a white heron standing before a mill
- `aschehund_mantle`: a smoke-grey dog-hide cloak with black scorch marks and a thick collar
- `erzwacht_cloak`: a slag-grey cloak with a bright gold lining
- `glockenwacht_cloak`: a white wool cloak with a small bronze bell sewn at each corner
- `aschenmantel_cloak`: an ash-black cloak with an ember-red lining
- `grossmeistermantel`: a black cloak thrown open to show a black-and-white chequered lining
- `krone_cape`: a royal cobalt cape with a white endless-knot emblem and a gold chain
- `leather_satchel`: a brown leather satchel with a brass buckle and a shoulder strap
- `travellers_pack`: a wooden-framed backpack with side pouches and a rolled blanket on top

**`icons_08`** · Trinkets I · 4x4
- `merchants_pack`: a large oiled-canvas merchant's pack on a willow frame, stuffed with rolls of cloth and a pan
- `health_potion`: a round glass flask of bright red liquid with a cork
- `wolf_fang_charm`: a white wolf fang on a leather cord with two wooden beads
- `golem_core`: a round grey stone cracked open to show a glowing blue heart
- `bear_totem`: an enormous yellowish troll molar tied on a leather thong
- `burrow_lantern`: a squat iron tunnel lantern with a candle stub and a big carrying ring
- `miners_lamp`: a brass oil lamp gone green with age, with a small bright flame
- `bauernstolz`: a worn wooden chess pawn on a cord
- `springergabel`: a silver chess knight, a horse's head, on a small ring
- `laeuferkreuz`: a bronze cross of two crossed diagonal bars with a chess bishop's notch in the middle
- `sorrel_sachet`: a small linen bag tied with string, dried herbs sticking out of the top
- `roadwarden_badge`: a slightly bent pewter badge with a mill-wheel on it
- `dornfell_fang`: a long yellow fang on a strip of hide wound with thorns
- `sesame_bell`: a small brass cat's bell on a red collar
- `doorstopper`: a ridiculously thick old novel with an arrow stuck in its cover
- `wendels_reliquary`: a small silver house-shaped reliquary box with a cross on its lid

**`icons_09`** · Trinkets II · 4x4
- `moss_wife_charm`: a knot of dark moss with one round blue bead on a string
- `criers_bell`: a town crier's brass hand-bell with a turned wooden handle
- `freundesring`: a wide finger ring, cobalt enamel with a white endless-knot emblem
- `massagestiefel`: a pair of silly padded boots tied together by their laces, covered in little round knobs
- `watch_badge`: a shield-shaped steel badge showing a bridge with two arches
- `bertls_bell`: one tiny rough-cast bronze bell on a loop of string
- `falks_towrope`: a thick coiled barge rope tied like a sash with a tasselled end
- `warm_pretzel`: a golden-brown baked pretzel with coarse salt and a little steam
- `koehlerkohle`: a black lump of charcoal wrapped in a green-brown oak leaf, faintly glowing in one crack
- `eberhards_tongs`: a pair of old blacksmith's tongs, black iron, slightly open
- `moss_ward`: a wreath of living dark-green moss around a smooth grey stone with a carved spiral
- `rods_toll_token`: a flat grey river stone with a very clumsily scratched picture of a bridge
- `prior_pawn`: one white wooden chess pawn, worn smooth at the shoulders, standing upright
- `venns_spyglass`: a dented brass telescope, half extended
- `torn_pelt`: a ragged strip of brown fur with torn edges
- `yellowed_fang`: one chipped old yellow animal tooth
- `frayed_rope`: a short length of old rope, both ends badly frayed

**`icons_10`** · Odds and ends · 3x3
- `chipped_dice`: two old bone dice, one corner chipped
- `bent_spoon`: a wooden-handled metal spoon bent almost double
- `stub_of_candle`: a melted stub of a tallow candle, just gone out, one curl of smoke
- `cracked_runestone`: a small standing stone with a carved rune, cracked across the middle
- `ash_stained_rag`: a crumpled dirty rag with black ash stains
- `cracked_vial`: a small cracked glass vial with a last glittering purple drop
- `rotten_straw`: a limp bundle of dark mouldy straw tied with twine
- `coins`: a small heap of gold and silver coins, the top one stamped with a chess knight
- `keyring`: an iron ring holding three old keys of different sizes

## Batch brand

**`crest`** · The Locked Knights · 1:1
```
A round heraldic emblem in the style of a 15th-century hand-coloured German woodcut: two armoured knights facing each
other in strict profile, waist up, their longswords crossed and locked in the middle at eye height. The left knight
wears a vermilion surcoat with a white cross and a vermilion plume; the right knight a cobalt surcoat with a golden
lion and a cobalt plume. Closed visors, plate armour with hatched shadows. They stand inside a ring of twisted rope; between the rope and the
picture runs a thin brass compass ring with small tick marks. Above the crossed blades the upper third inside the ring is
empty paper. Bold uneven black outlines, parallel hatching, flat washes of vermilion, cobalt, ochre and paper white.
Everything outside the rope ring is one flat pure bright green (#00FF00). No letters or numbers.
```

**`atlas`** · The map behind the title screen · 16:9
```
A wide 16th-century copperplate map on aged vellum, the backdrop of a game's title screen. Fine brown engraved lines
with light hand-colouring: slate blue along the coasts, pine green on the forests. In the west a sea with engraved wave
lines and two small ships, a cliff coast with a white lighthouse and an abbey, and a harbour town with a water mill. In the
middle, rolling farmland and a mining hill. In the north-east a deep forest and a city of many bridges over a river; behind
it a dark volcano with a castle on its slope and a plume of ash. Contour lines on the hills, thin straight rhumb lines
crossing the whole map, a large compass rose in the lower right and a small one in the upper left. A double ruled border
with a graduated scale. The centre of the map is calm and pale, with few details, because menus are laid over it.
No letters, words, numbers or people.
```
