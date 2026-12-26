# Chapter 2 · Asche und Glocken (Ash and Bells) · levels 10 to 15

Status: **draft for approval.** The art prompts are in `docs/art/GEMINI_CHAPTER2.md` and are painted with
`python3 tools/gemini_paint.py --batch ch2`.

## The story

The Ashen Choir's wax seals from Chapter 1 lead to **Eisenfurt**. Everything the Choir stole there was for one
man, **König Zark**: a young king who rules the whole Empire and spies on everyone in it.

Zark began as a clerk at the Eisenfurt college. He started the **Book of Faces** (*das Buch der Gesichter*), a
register where every subject's portrait is painted "so old friends can find each other". Everyone signed up. Then
he used what it knew to buy an army and take the crown. Now his round mirrors stand on poles at every crossroads,
his Face Guards wear mirrors for faces, and his criers shout everyone's business in the squares.

Seeing faces isn't enough for him: he wants to hear thoughts. The Choir is casting him the **Ash Bell** from the
ash of every hearth they could steal (the wrecked ships, robbed lamps and burned farms of Chapter 1). Rung from the
crater of the **Aschenberg**, its toll will carry into every home whose ash is in it. From then on Zark hears every
word said by those hearths and lifts every idea from sleeping heads. Some nights he already tests it: in Eisenfurt
people wake with their best ideas gone, and see them on the king's banners a week later.

You follow the ash from the city, through the deep forest, up the mountain to his fortress and the crater rim, and
break the bell.

### König Zark (the inside jokes, kept family-friendly)
- **Look:** ember-cracked black plate, a crown of iron spikes, short curls combed forward, a pale round boyish face,
  a polite smile, a stare that never blinks. A grey quilted hood shows under the armour (always the same one).
- **His livery** is blue with a white endless looped knot. His seal is a raised thumb (*Daumensiegel*).
- **The Book of Faces** (*das Buch der Gesichter*), plus the copy in the House of Faces in Eisenfurt.
- **The Pinnwand** (German Facebook's name for the Wall): the notice wall on the Bridge Market.
- **Criers** shout *Neuigkeiten* (German Facebook's "News Feed").
- **The Choir** sings *"Gefällt mir!"* ("it pleases me", German Facebook's "Like").
- **His motto** on the banners: *Schnell sein und Dinge zerbrechen* ("Be quick and break things").
- **His toll on the forest road:** "seven Taler a crossing".
- **The Himmelsmarkt** (Skymall), a catalogue stall that buys stolen portraits for kickbacks. It sells Massage
  Boots (*Massagestiefel*), a joke trinket.
- **Ambrosius Blumenkohl**, a paranoid townsman (after Amir). He runs petitions like "Ten million strong against
  the new crier" that only he has signed, and keeps pinning his secret watchword to the Pinnwand by mistake. He is
  sure King Zark climbs into his head at night to steal paintings, and he's right.
- **The ending:** beaten on the crater rim, Zark steps into his tall mirror and is gone (*"Ich bin dann mal im
  Metaversum"*). That leaves him for a later chapter. (Decided: the mirror escape, not a trial.)

## Chapter 1 choices that carry over (all approved)
- **Captain Venn:** if you let her sail, her ship takes you up the river past Zark's toll and gets you into the
  fortress by the cliff road. If you didn't, you go the long way.
- **Two-Knife Jörg:** if you brought him in alive, he knows the bridge cellars and opens a smugglers' way in. If not,
  you fight through.
- **Liesl and Ruprecht:** they have moved to Eisenfurt and give a side quest.
- **Rod the troll:** he charges his own toll at a forest bridge, in competition with Zark's ("I was here first").
- **Falk:** your Duel Hall rival gets a friend request from the King.

## Screens (14 new, plus the 2 already in Eisenfurt)
| Area | Screen | What's there |
|---|---|---|
| Eisenfurt | `ef_quay`, `ef_hall` | existing: the quay and the Duel Hall |
| | `ef_bridge` The Bridge Market | the Pinnwand, a mirror pole, the Himmelsmarkt stall, steps down to the cellars |
| | `ef_guild` Bell-Founders' Row | foundry door, bells on a gantry |
| | `ef_dom` Cathedral Square | the cathedral and the House of Faces |
| | `ef_faces` House of Faces | the scriptorium of portraits and the Book |
| | `ef_cellars` Cellars under the Bridges | smugglers, the Red Lanterns' leftovers |
| Deep Eichwald | `ew_toll` The Toll Gate | Zark's barrier, booth and mirror |
| | `ew_kiln` Charcoal Burners' Clearing | smoking kilns |
| | `ew_burned` Brandholz | the burned village at night |
| | `ew_grotto` The Moss Grotto | the Moss-Wives |
| Aschenberg | `ab_road` The Ash Road | mountain road, shrine bells |
| | `ab_gate` Gate of Burg Aschenberg | the fortress gate |
| | `ab_hall` Hall of Mirrors | throne, the original Book |
| | `ab_pit` The Bell Pit | the delve dungeon, the bell being cast |
| | `ab_crater` The Crater Rim | the final fight |

Battle backdrops: `bridge`, `cellar`, `kilns`, `ashslope`, `mirrorhall`.

## Quest list

### Eisenfurt (levels 10 to 11)
**Main**
1. **Ein Brief für die Wache:** take Reeve Brandt's letter and the wax seals to Watch Captain **Odila Stahl** on the
   Bridge Market. The Choir's wax is bought by the bell-founders' guild.
2. **Der verschwundene Lehrling:** the bell-founder's apprentice Bertl is missing. Ask along Bell-Founders' Row and
   follow sooty footprints to the cellar steps.
3. **Unter den Brücken:** fight through bridge thieves and Choir initiates in the cellars (or take Jörg's way in).
   Free Bertl, who was chained there casting small bells. He says Guildmaster **Hartmut Glockner** is casting a great
   bell for "the King".
4. **Das Haus der Gesichter:** get into the House of Faces (with a forged pass, or at night) and find your own page
   in the Book. It knows everything you did in Chapter 1. Find the bell order under the King's thumb seal.
5. **Der Glockengießer** (mid-chapter boss): Glockner in his foundry, with his molten bronze.
   **Then König Zark arrives:** he speaks in Cathedral Square, "pokes" you (*anstupsen*), knows your name and your
   home town, and sends you a **friend request** (*Freundschaftsanfrage*). Choice: accept or decline.
   - **Decline** sets `zark_declined`: his Freundschaftsanfrage can't cost you a turn in his fight.
   - **Accept** sets `zark_friend` and gives the **Freundesring**, a genuinely good ring that can't be sold. The
     catch: at his fight he "already knows you". He listens from turn 1 (not from half health), and his friend
     request still costs you turns.
   - **Konto löschen** (side quest): you can be rid of the ring, but it takes a small quest, a joke about how hard
     deleting an account is. Removing it clears `zark_friend`; it does not set `zark_declined`.
   The ash has gone to the
   Aschenberg by the forest road.

**Side**
- **Zehn Millionen stark:** collect three signatures for Ambrosius's petition (everyone refuses, comically).
  Reward: Massage Boots. You also find his watchword on the Pinnwand and can tell him (or use it later to open his
  chest).
- **Das Bild im Kopf:** a painter, Ignaz, dreamed a painting and now it's on the King's new banner. Find his
  sketchbook as proof. This is the first sign of the bell stealing dreams.
- **Liesl and Ruprecht:** Liesl's new bakery has its oven ash stolen nightly. Catch the thief (a Choir initiate).
- **Falks Freundschaftsanfrage:** Falk is tempted by the King's offer. Beat him in a grudge duel at the Duel Hall,
  or talk him round.
- **Bounties:** new city contracts on the existing bounty board.

### The deep Eichwald (levels 11 to 13)
**Main**
6. **Sieben Taler pro Durchgang:** Zark's toll gate on the forest road. Pay, sneak (with Venn's boat), or fight the
   Face Guards.
7. **Die Köhler:** the charcoal burners are being paid to burn the wrong things (house beams and stolen hearth
   ash). Fight the charcoal golem they built from a kiln, and win them over.
8. **Brandholz:** the burned village. At night the **Feuermann** (boss, a burning ghost from folklore) walks it.
   He was the village smith, burned when the Choir took his hearth. Beat him, or with the right item lay him to rest
   (a choice with different rewards).
9. **Die Moosweibchen:** the Moss-Wives in the grotto ward you against the mountain's ash (a moss charm that lowers
   the ash damage up top) and show you the old path to the Aschenberg.

**Side**
- **Rods Brücke:** Rod the troll's rival toll bridge. Pay him in jokes, or in goats.
- **Aschenhunde:** a pack hunt for ash-hounds (bounty).
- **Venn's cargo:** if she is with you, fetch her stolen river charts from the toll booth.

### The Aschenberg (levels 13 to 15)
**Main**
10. **Der Aschenweg:** the mountain road, with bell gargoyles and Choir pilgrims.
11. **Das Tor:** get into Burg Aschenberg. There are four ways: Venn's cliff road, Jörg's smugglers, the
    Moss-Wives' old path, or the front gate the hard way.
12. **Der Spiegelsaal:** the Hall of Mirrors. Zark has already gone up to the crater. Burn the original Book of
    Faces and fight the **Arch-Cantor** (*Erzkantor*), the Choir's leader (boss).
13. **Die Glockengrube:** the Bell Pit, a delve dungeon of four rooms with delve tiers like the Goldberg. You're too
    late to stop the casting; the bell is hauled up as you fight.
14. **König Zark** (final boss, crater rim), in two phases.
    - **Phase 1:**
      - *Anstupsen* (Poke): a tiny hit that marks you.
      - *Freundschaftsanfrage* (Friend Request): you lose a turn, unless you declined his request in Eisenfurt.
      - *Schnell sein und Dinge zerbrechen*: armour break.
      - The Choir's *"Gefällt mir!"* hymn heals him until you silence the singers.
    - **Phase 2:** he rings the Ash Bell (*"Alle hören mit"*, "everyone's listening") and starts reading your moves.
      Whatever ability you used last turn, he counters next turn, so you have to keep changing what you do.
    - **The end:** the bell cracks, the stolen ideas fly home, and Zark steps into his mirror.

**Afterwards:** the Bell Pit stays open as a repeatable delve, the bounty board gets mountain contracts, and Renown
ranks start after level 15.

## New foes (about 11, all get Bestiary pages)
| Foe | German | Where | Art |
|---|---|---|---|
| Bridge Thief | Brückendieb | cellars, bridge | existing leather outfit, recoloured |
| Face Guard | Gesichtswächter | toll, fortress | `faceguard_m` + mirror helm |
| Face Guard Captain | Wachhauptmann | toll gate (mini-boss) | captain's mirror helm |
| Choir Cantor | Chorsänger | everywhere | existing robe + handbell |
| Hartmut Glockner | der Glockengießer | foundry (boss) | `founder_m` + forge hammer |
| Ash-Hound | Aschehund | forest, mountain | `ashhound` (wolf rig) |
| Charcoal Golem | Kohlengolem | kilns | `coalgolem` (golem rig) |
| The Feuermann | der Feuermann | Brandholz (boss) | `feuermann` (warden rig) |
| Bell Gargoyle | Glockenwasserspeier | mountain | `gargoyle` (bat rig) |
| Arch-Cantor | der Erzkantor | Hall of Mirrors (boss) | robe + bell-mask hood |
| König Zark | König Zark | crater rim (final boss) | `zark_m`, his head, hair, crown, sword, cape |

## Systems Chapter 2 needs
- **Level cap 15 (done in 0.67):**
  - a new talent row (opens at 11) and one capstone per column at 15 (one only);
  - one new ability per specialisation at level 12, and a fourth spec row at 14;
  - Renown ranks moved to start at 15; delves, bounties and boss sets still open at 10 and scale with your level.
- **Gear tier 3:**
  - ash-silk, ash-hide and ash-steel armour (`cloth_t3`, `leather_t3`, `plate_t3`) (done in 0.67);
  - ash-steel weapons and shields (done in 0.67), and cloaks;
  - a boss gear set, **Des Königs Krönung**: Zark's crown, his pauldron, his cape and his sword. The other bosses
    drop pieces too.
- **New mechanics:** the "counters your last move" boss phase, the friend-request choice flag, and the moss charm
  against ash damage.
- **German:** about 60 new words in context, all spoken. The Facebook words are real German UI terms, so they're
  genuinely useful: *Gefällt mir*, *teilen*, *Freundschaftsanfrage*, *anstupsen*, *Pinnwand*, *Neuigkeiten*,
  *Profilbild*.

## Build order
1. **0.65:** bag improvements and first-time tips (`docs/PLAN_BAG_TIPS.md`). **0.65.1:** the art is cut.
2. **0.66 (done):** the 14 screens, their people, six roaming foes with Bestiary pages, and the map's chapter boards.
3. **0.67 (done):** the groundwork: level cap 15, talent row V and capstones, a level-12 ability and level-14 row per
   spec, tier-3 gear, Chapter 2's foes at 11 to 15.
4. **0.68 (done):** Zark's fight engine (escorts, the hymn, "Alle hören mit!", the friend request flag
   `zark_declined`, mirror shield, ember aura, phase heals, defeat lines), the five bosses and *Des Königs Krönung*.
5. **0.69 (done):** earned intent (a foe's next move shows once you know its habits from the Bestiary).
6. **0.70 (done):** Eisenfurt's quests: the six main quests to Zark's friend request (the Freundesring or
   `zark_declined`) and five side quests, including *Konto löschen*. The forest road opens after it.
7. **0.71 (done):** the deep Eichwald: Zark's toll gate (pay, Venn's boat, the Freundesring or the Face Guard
   Captain), the Köhler's kiln golem, the Feuermann (fight him, or lay him to rest with his smithy's ash), and the
   Moss-Wives' ward (the moss charm, `moss_ward`: 20% less from ash-born foes). Side quests: Rod's toll, the
   ash-hound pack, Venn's river charts. The Aschenberg path opens from the Moss Grotto after it.
8. **0.73 (done):** the Aschenberg and the finale: Prior Benedikt's lesson (`q_ab_prior`), the Ash Road, four ways
   into the fortress, the Arch-Cantor and the Book, the Bell Pit, König Zark's last stand, and the end of the Prior's
   game (`q_ab_home`). Side quests: Kunhild's handbells, Dietmar's face. Delve `glockengrube`.
9. **Later:** chess techniques everyone learns through the story (fork, pin, skewer, castling, promotion), then chess
   puzzles in the Duel Hall, eased in.

**Still open:** Benedikt's unseen friend has no name on purpose.