#!/usr/bin/env python3
"""Writes data/bestiary.json: the Journal's Bestiary (0.64), one entry per foe in the order you meet them, each with
its German name, the parts it is built from, one grammar point, a folklore or word-history note and an example
sentence. IPA comes from espeak-ng's German voice (tidied: no stress marks inside a compound's parts).
Edit the ENTRIES table below and rerun:  python3 tools/build_bestiary.py
"""
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

FAMILIES = [
    ["kobolds", "Kobolds", "die Kobolde"],
    ["beasts", "Beasts", "die Tiere"],
    ["lanterns", "The Red Lanterns", "die Rote Laterne"],
    ["dustreach", "Folk of the Dustreach", "die Leute aus dem Staubreich"],
    ["choir", "The Ashen Choir", "der Aschenchor"],
    ["unquiet", "The Unquiet and the Made", "Untote und Gebilde"],
    ["friends", "Mentors and Rivals", "Lehrer und Rivalen"],
    ["crown", "The King's Men", "des Königs Leute"],
]

# The name after der/die/das, where an adjective's ending changes.
AFTER_DER = {"grey_wolf": "Graue Wolf", "blighted_hollowman": "Faule Hohlmann"}

# Names said as they are, without an article.
PROPER_NAMES = {"falk_grudge", "hartmut_glockner", "koenig_zark", "kupferknopf", "dornfell", "two_knife_jory", "ediccar_spar", "old_greyjaw"}

# id, family, German name, gender of the name (m/f/n), plural, parts [[de, en]], grammar, note, [example de, example en]
ENTRIES = [
    ["burrowkin_digger", "kobolds", "Koboldgräber", "m", "die Koboldgräber",
     [["der Kobold", "kobold, a house or mine spirit"], ["der Gräber", "digger, from graben (to dig)"]],
     "Add -er to a verb and you get the person who does it: graben → der Gräber, schlagen → der Schläger, "
     "wandern → der Wanderer.",
     "Kobolds are the spirits of German houses and mines. Miners blamed them for ore that wouldn't smelt, and the "
     "metal cobalt is named after them.",
     ["Der Kobold gräbt einen Tunnel unter der Mauer.", "The kobold digs a tunnel under the wall."]],
    ["grey_wolf", "beasts", "Grauer Wolf", "m", "graue Wölfe",
     [["grau", "grey"], ["der Wolf", "wolf (plural: die Wölfe)"]],
     "Adjective endings show the gender when there is no der: ein grauer Wolf, but der graue Wolf, and in the "
     "plural graue Wölfe.",
     "Many short masculine nouns take an umlaut in the plural: Wolf → Wölfe, Fuchs → Füchse, Bart → Bärte.",
     ["Ein grauer Wolf heult im Wald.", "A grey wolf howls in the forest."]],
    ["old_greyjaw", "beasts", "Alter Graukiefer", "m", "",
     [["alt", "old"], ["grau", "grey"], ["der Kiefer", "jaw"]],
     "Same word, different gender, different meaning: der Kiefer is a jaw, but die Kiefer is a pine tree. "
     "Learn every noun with its der, die or das!",
     "German nicknames for old animals often start with Alter or Alte, like the English 'Old'.",
     ["Der alte Graukiefer kennt jede Falle.", "Old Greyjaw knows every trap."]],
    ["kupferknopf", "kobolds", "Goldknopf", "m", "",
     [["das Gold", "gold"], ["der Knopf", "button, stud (plural: die Knöpfe)"]],
     "Goldknopf is masculine because der Knopf is: the last part of a compound decides the gender, even when the "
     "first part is das Gold.",
     "When the Goldberg was still a copper mine he was called Kupferknopf: das Kupfer is copper.",
     ["Goldknopf pfeift, und alle Kobolde rennen.", "Goldknopf whistles, and all the kobolds run."]],
    ["burrowkin_tunnelboss", "kobolds", "Kobold-Stollenboss", "m", "",
     [["der Kobold", "kobold"], ["der Stollen", "mine tunnel, gallery"], ["der Boss", "boss (from English)"]],
     "German borrows English words and gives each a gender: der Boss, das Handy (mobile phone), der Computer.",
     "Stollen is also a Christmas fruit loaf dusted with sugar. One story says it is shaped like a snowy mine "
     "tunnel; another, like a swaddled baby.",
     ["Der Stollenboss trägt einen Topf als Helm.", "The tunnel boss wears a pot as a helmet."]],
    ["pit_bat", "beasts", "Grubenfledermaus", "f", "die Grubenfledermäuse",
     [["die Grube", "pit, mine"], ["die Fledermaus", "bat: literally a 'flutter-mouse'"]],
     "Fledermaus is feminine because die Maus is, and it shares her plural: Maus → Mäuse, Fledermaus → "
     "Fledermäuse.",
     "Die Fledermaus is also a famous Viennese operetta by Johann Strauss.",
     ["Eine Fledermaus fliegt über deinen Kopf.", "A bat flies over your head."]],
    ["copper_king", "kobolds", "Der Goldene Gott", "m", "",
     [["golden", "golden"], ["der Gott", "god (plural: die Götter)"]],
     "After der the adjective ends in -e (der goldene Gott); after ein it shows the gender with -er (ein goldener "
     "Gott).",
     "Old miners' tales tell of mine spirits who guard the richest veins and lead greedy miners astray.",
     ["Der Goldene Gott glaubt seinen eigenen Liedern.", "The Golden God believes its own hymns."]],
    ["bandit_thug", "lanterns", "Schläger der Roten Laterne", "m", "die Schläger der Roten Laterne",
     [["der Schläger", "thug, brawler, from schlagen (to hit)"], ["der Roten Laterne", "of the Red Lantern"]],
     "The genitive means 'of': die Rote Laterne → der Roten Laterne. Feminine nouns take der in the genitive, and "
     "the adjective ends in -en.",
     "A Schläger is anything that hits: a tennis racket, a bat, a whisk, or a thug.",
     ["Der Schläger tritt nach dir!", "The thug kicks at you!"]],
    ["bandit_captain", "lanterns", "Kapitänin der Roten Laterne", "f", "die Kapitäninnen",
     [["die Kapitänin", "captain (a woman); der Kapitän for a man"], ["der Roten Laterne", "of the Red Lantern"]],
     "-in makes a feminine word for a person: Kapitän → Kapitänin, Wächter → Wächterin, Lehrer → Lehrerin. The "
     "plural doubles the n: Kapitäninnen.",
     "Red lanterns on the rocks were the wreckers' trick: ships steered for the light and ran aground.",
     ["Die Kapitänin ruft ihre Bande zusammen.", "The captain rallies her gang."]],
    ["two_knife_jory", "lanterns", "Zwei-Messer-Jörg", "m", "",
     [["zwei", "two"], ["das Messer", "knife (plural: die Messer)"], ["Jörg", "a short form of Georg (George)"]],
     "Hyphens join a phrase into one name: Zwei-Messer-Jörg. Messer is neuter, and its plural doesn't change: "
     "ein Messer, zwei Messer.",
     "Nouns ending in -er often keep the same form in the plural: das Messer, der Lehrer, der Wanderer.",
     ["Zwei-Messer-Jörg wirft ein Messer nach dir.", "Two-Knife Jörg throws a knife at you."]],
    ["dust_jackal", "beasts", "Staubschakal", "m", "die Staubschakale",
     [["der Staub", "dust"], ["der Schakal", "jackal"]],
     "Sch is one sound, like English sh: Schakal, Schwert, Schild. St at the start of a word sounds like 'scht': "
     "Staub, Stein, Stadt.",
     "Staubsauger, a 'dust-sucker', is the German word for a vacuum cleaner.",
     ["Die Staubschakale jagen im Rudel.", "The dust jackals hunt in a pack."]],
    ["blighted_hollowman", "unquiet", "Fauler Hohlmann", "m", "faule Hohlmänner",
     [["faul", "rotten (also: lazy)"], ["hohl", "hollow"], ["der Mann", "man (plural: die Männer)"]],
     "faul means both rotten and lazy: ein fauler Apfel (a rotten apple), ein fauler Schüler (a lazy pupil).",
     "A scarecrow is eine Vogelscheuche, a 'bird-shooer', from der Vogel (bird) and scheuchen (to shoo away).",
     ["Der Hohlmann ist voller grauer Asche.", "The hollowman is full of grey ash."]],
    ["dustreach_raider", "dustreach", "Staubreich-Räuber", "m", "die Staubreich-Räuber",
     [["der Staub", "dust"], ["das Reich", "realm, empire"], ["der Räuber", "robber, from rauben (to rob)"]],
     "When -er makes a person, the vowel often takes an umlaut: rauben → der Räuber, graben → der Gräber.",
     "Die Räuber (The Robbers) is a famous play by Friedrich Schiller, about a nobleman who becomes a robber.",
     ["Der Räuber hat nur eine Sense und Hunger.", "The raider has only a scythe and hunger."]],
    ["dornfell", "beasts", "Dornfell", "n", "",
     [["der Dorn", "thorn (plural: die Dornen)"], ["das Fell", "fur, pelt"]],
     "Dornfell is neuter because das Fell is, even though the wolf is male: the last part wins.",
     "Dornröschen, 'little thorn-rose', is the German name for Sleeping Beauty, asleep behind her hedge of thorns.",
     ["Dornfell schleicht zwischen den Eichen.", "Dornfell creeps between the oaks."]],
    ["rod_troll", "beasts", "Ein Troll namens Rod", "m", "die Trolle",
     [["der Troll", "troll (plural: die Trolle)"], ["namens", "named, by the name of"]],
     "namens ('by the name of') is an old genitive of der Name, used like a preposition: ein Hund namens Bello.",
     "Trolls come from Norse folklore: huge, slow, fond of caves, and in many tales turned to stone by daylight.",
     ["Ein Troll namens Rod wohnt jetzt in der Höhle.", "A troll named Rod lives in the cave now."]],
    ["cult_acolyte", "choir", "Chornovize", "m", "die Chornovizen",
     [["der Chor", "choir (Ch said like k)"], ["der Novize", "novice"]],
     "Ch is said like k in words from Greek: Chor, Charakter, Chronik. Elsewhere it is soft (ich) or throaty "
     "(Buch).",
     "The Ashen Choir is der Aschenchor. A Novize is a beginner in a holy order, from Latin novus, new.",
     ["Der Chornovize murmelt ein dunkles Lied.", "The Choir initiate mutters a dark song."]],
    ["aschekantor", "choir", "Aschenkantor", "m", "die Aschenkantoren",
     [["die Asche", "ash"], ["der Kantor", "cantor: the leader of a church choir"]],
     "Asche + Kantor: a linking -n joins them (Aschen-). Many compounds have a linking sound: Sonnenlicht, "
     "Hundehütte, Liebesbrief.",
     "Kantor comes from Latin cantor, 'singer'. Johann Sebastian Bach was the Thomaskantor of Leipzig.",
     ["Der Kantor singt mit heiserer Stimme.", "The cantor sings in a hoarse voice."]],
    ["stone_golem", "unquiet", "Steingolem", "m", "die Steingolems",
     [["der Stein", "stone"], ["der Golem", "golem"]],
     "Words borrowed from other languages often make the plural with -s: der Golem → die Golems, das Auto → "
     "die Autos.",
     "In Jewish folklore from Prague, the golem is a figure of clay brought to life to protect its makers.",
     ["Der Steingolem hebt langsam die Fäuste.", "The stone golem slowly raises its fists."]],
    ["cinder_magus", "choir", "Aschenmagier", "m", "die Aschenmagier",
     [["die Asche", "ash"], ["der Magier", "mage, magician"]],
     "Magier keeps the same form in the plural, like most nouns ending in -er: ein Magier, zwei Magier.",
     "In Chapter 1 he is the Irrlicht: a will-o'-the-wisp, the false light that leads travellers into the marsh "
     "(irren, to stray + das Licht, light).",
     ["Der Aschenmagier ruft Feuer aus der Asche.", "The cinder magus calls fire out of the ash."]],
    ["grave_warden", "unquiet", "Der Draugr", "m", "die Draugar",
     [["der Draugr", "Old Norse: a dead man who walks"], ["der Wiedergänger", "German: a revenant, 'one who walks again'"]],
     "wieder (again) + gehen (to walk) → der Wiedergänger. Don't mix up wieder (again) with wider (against).",
     "Draugar guard their burial mounds and treasure. Heroes in the Icelandic sagas wrestle them, because steel "
     "alone won't do.",
     ["Der Draugr erhebt sich aus dem Wrack.", "The draugr rises from the wreck."]],
    ["blkpally_spar", "friends", "Der Schwarze Paladin", "m", "",
     [["schwarz", "black"], ["der Paladin", "paladin, a holy knight"]],
     "schwarz changes its ending like every adjective: der schwarze Paladin, ein schwarzer Paladin, mit dem "
     "schwarzen Paladin.",
     "The first paladins were the twelve knights of Charlemagne's court in the old French songs.",
     ["Der Schwarze Paladin heilt sich, wenn du ihn lässt.", "The Black Paladin heals himself if you let him."]],
    ["falk_grudge", "friends", "Falk Treidler", "m", "",
     [["der Falke", "falcon"], ["der Treidler", "a barge-hauler, who pulls boats upriver on a towrope"]],
     "treideln is the verb (to tow a boat from the bank); add -er and you get the person who does it: der Treidler, "
     "like backen, der Bäcker.",
     "Before steam, barges were hauled upriver by people and horses on towpaths. Eisenfurt's river still has them.",
     ["Falk schickt dem König den Ring zurück.", "Falk sends the King his ring back."]],
    ["ediccar_spar", "friends", "Ediccar", "m", "",
     [["der Magier", "mage"], ["der Priester", "priest"], ["halb", "half"]],
     "halb needs no article in 'halb Magier, halb Priester' (half mage, half priest), just as in English.",
     "Two c's. He learned his fire in Azeroth.",
     ["Ediccar betet über allem, was er anzündet.", "Ediccar prays over everything he sets alight."]],
    ["blackplaguez", "friends", "Die Schwarze Pest", "f", "",
     [["schwarz", "black"], ["die Pest", "plague"]],
     "die Pest stays feminine even as a man's nickname: Er ist die Schwarze Pest. Grammar gender is not about "
     "who someone is.",
     "Der Schwarze Tod (the Black Death) swept Europe in the 1340s. Blackplaguez is Deadlyplaguez's long-lost "
     "brother.",
     ["Die Schwarze Pest trägt einen Schal vor dem Mund.", "The Black Plague wears a scarf over his mouth."]],
    # 0.66: Chapter 2
    ["bridge_thief", "lanterns", "Brückendieb", "m", "die Brückendiebe",
     [["die Brücke", "bridge"], ["der Dieb", "thief (plural: die Diebe)"]],
     "A compound takes the gender of its last part: die Brücke + der Dieb = der Brückendieb. The first part only "
     "says what kind.",
     "Eisenfurt's bridges carry whole streets of houses, like the Krämerbrücke in Erfurt, which still has shops and "
     "homes along it.",
     ["Der Brückendieb schneidet dir den Geldbeutel ab.", "The bridge thief cuts off your purse."]],
    ["face_guard", "crown", "Gesichtswächter", "m", "die Gesichtswächter",
     [["das Gesicht", "face"], ["der Wächter", "guard, watchman, from wachen (to keep watch)"]],
     "A linking -s joins many compounds: das Gesicht + der Wächter = der Gesichtswächter, like Geburtstag and "
     "Arbeitsplatz.",
     "König Zark's guards wear mirrors for faces, so whoever looks at them sees only themselves.",
     ["Der Gesichtswächter schaut in jedes Fenster.", "The Face Guard looks into every window."]],
    ["choir_cantor", "choir", "Chorsänger", "m", "die Chorsänger",
     [["der Chor", "choir (Ch said like k)"], ["der Sänger", "singer, from singen (to sing)"]],
     "Add -er to a verb for the person who does it: singen → der Sänger. For a woman, add -in: die Sängerin.",
     "The Choir's hymn is 'Gefällt mir!' (it pleases me): the words on the Like button in German.",
     ["Der Chorsänger läutet seine kleine Glocke.", "The choir singer rings his little bell."]],
    ["ash_hound", "beasts", "Aschehund", "m", "die Aschehunde",
     [["die Asche", "ash"], ["der Hund", "dog (plural: die Hunde)"]],
     "Most masculine nouns of one syllable make the plural with -e: der Hund → die Hunde, der Tag → die Tage.",
     "In old tales, black dogs with burning eyes walk lonely roads at night, and travellers who meet one hurry home.",
     ["Der Aschehund schnüffelt an der kalten Feuerstelle.", "The ash-hound sniffs at the cold hearth."]],
    ["coal_golem", "unquiet", "Kohlengolem", "m", "die Kohlengolems",
     [["die Kohle", "coal, charcoal"], ["der Golem", "golem"]],
     "Kohle + Golem joins with a linking -n: der Kohlengolem, like der Aschenkantor. Charcoal is die Holzkohle: wood "
     "coal.",
     "A Köhler, a charcoal burner, lived deep in the woods for weeks tending smoking kilns. In fairy tales the "
     "Köhler is often the poor, honest man who helps the hero.",
     ["Der Kohlengolem glüht von innen.", "The coal golem glows from inside."]],
    ["bell_gargoyle", "unquiet", "Glockenwasserspeier", "m", "die Glockenwasserspeier",
     [["die Glocke", "bell"], ["das Wasser", "water"], ["der Speier", "spitter, from speien (to spew)"]],
     "Three words in one: Glocke + n + Wasser + Speier. The last part, der Speier, decides the gender.",
     "A Wasserspeier, 'water-spitter', is German for a gargoyle: a stone drain spout carved as a beast, spitting rain "
     "off a church roof.",
     ["Der Glockenwasserspeier hockt auf dem Dach.", "The bell gargoyle crouches on the roof."]],
    ["hartmut_glockner", "crown", "Hartmut Glockner", "m", "",
     [["hart", "hard"], ["der Mut", "courage"], ["der Glockner", "bell-founder, from die Glocke (bell)"]],
     "Many German surnames are old jobs: Glockner (bell-maker), Müller (miller), Schmidt (smith), Becker (baker).",
     "Bells were cast in pits dug in the ground, often right beside the church they were for. A crack in the casting "
     "meant breaking the bell up and starting again.",
     ["Hartmut Glockner gießt eine Glocke für den König.", "Hartmut Glockner is casting a bell for the King."]],
    ["faceguard_captain", "crown", "Hauptmann der Gesichtswache", "m", "die Hauptleute",
     [["der Hauptmann", "captain: literally 'head man'"], ["die Wache", "guard, watch"],
      ["das Gesicht", "face"]],
     "Hauptmann has an odd plural: die Hauptleute (head people), like der Kaufmann → die Kaufleute (merchants).",
     "Der Hauptmann von Köpenick was a shoemaker who, in 1906, put on a captain's uniform, took over a town hall with "
     "a squad of real soldiers and walked off with the town's cash.",
     ["Der Hauptmann hebt seinen Spiegelschild.", "The captain raises his mirror shield."]],
    ["feuermann", "unquiet", "Feuermann", "m", "die Feuermänner",
     [["das Feuer", "fire"], ["der Mann", "man (plural: die Männer)"]],
     "der Mann → die Männer: -er with an umlaut. Every compound on -mann does the same: Feuermann → Feuermänner.",
     "In German folk belief a Feuermann is a burning ghost seen in fields at night: the soul of someone who "
     "moved a boundary stone or did some other wrong, doomed to wander until it is set right.",
     ["Der Feuermann geht nachts durch das Dorf.", "The fire-man walks through the village at night."]],
    ["arch_cantor", "choir", "Erzkantor", "m", "die Erzkantoren",
     [["erz-", "arch-, chief"], ["der Kantor", "cantor: the leader of a choir"]],
     "erz- means arch- or chief: der Erzbischof (archbishop), der Erzengel (archangel), der Erzfeind (arch-enemy). "
     "Das Erz on its own is ore: a different word that sounds the same.",
     "The Choir sings for a king who wants to be liked. Its hymn, 'Gefällt mir!', is the word on the Like button in "
     "German.",
     ["Der Erzkantor singt das letzte Lied.", "The Arch-Cantor sings the last song."]],
    ["koenig_zark", "crown", "König Zark", "m", "",
     [["der König", "king (plural: die Könige)"], ["Zark", "his name"]],
     "A title before a name takes no article: König Zark, Prior Benedikt, Frau Weber. With an adjective it does: "
     "der junge König Zark.",
     "'Ich bin dann mal weg' (I'm off, then) is what Germans say on leaving; it is also the title of a famous "
     "book about walking the Way of St James.",
     ["König Zark will, dass alle mithören.", "King Zark wants everyone to listen in."]],
]


sys.path.insert(0, str(ROOT / "tools"))
from build_german import IPA_FIX, VOWELS, tidy_ipa  # noqa: E402

# Compounds and names espeak-ng stresses or splits wrongly.
FIX = {
    "Koboldgräber": "ˈkoːbɔltˌɡʁɛːbɐ", "Graukiefer": "ˈɡʁaʊˌkiːfɐ", "Goldknopf": "ˈɡɔltˌknɔpf",
    "Grubenfledermaus": "ˈɡʁuːbənˌfleːdɐmaʊs", "Fledermaus": "ˈfleːdɐmaʊs", "Hohlmann": "ˈhoːlˌman",
    "Dornfell": "ˈdɔʁnˌfɛl", "Aschenkantor": "ˈaʃənˌkantoːɐ̯", "Kantor": "ˈkantoːɐ̯", "Draugr": "ˈdʁaʊɡɐ",
    "Zwei-Messer-Jörg": "ˌtsvaɪˈmɛsɐˌjœʁk", "Stollenboss": "ˈʃtɔlənˌbɔs", "Ediccar": "ˈɛdɪkaʁ",
    "Kobold": "ˈkoːbɔlt", "Brückendieb": "ˈbʁʏkənˌdiːp", "Gesichtswächter": "ɡəˈzɪçtsˌvɛçtɐ",
    "Chorsänger": "ˈkoːɐ̯ˌzɛŋɐ", "Aschehund": "ˈaʃəˌhʊnt", "Kohlengolem": "ˈkoːlənˌɡoːlɛm",
    "Glockenwasserspeier": "ˈɡlɔkənˌvasɐʃpaɪɐ", "Kobolde": "ˈkoːbɔldə", "Hohlmänner": "ˈhoːlˌmɛnɐ", "Staubschakale": "ˈʃtaʊpʃaˌkaːlə",
    "Chornovize": "ˈkoːɐ̯noˌviːtsə", "murmelt": "ˈmʊʁməlt", "Troll": "ˈtʁɔl", "Glockner": "ˈɡlɔknɐ", "Zark": "ˈtsaʁk", "Erzkantor": "ˈɛʁtsˌkantoːɐ̯", "Feuermann": "ˈfɔɪ̯ɐˌman", "Gesichtswache": "ɡəˈzɪçtsˌvaxə", "Spiegelschild": "ˈʃpiːɡl̩ˌʃɪlt", "namens": "ˈnaːməns", "Rod": "ˈʁɔt",
}


def _syllables(w: str) -> int:
    runs, inside = 0, False
    for ch in w.replace("ː", "").replace("\u032f", ""):
        v = ch in VOWELS
        runs += 1 if v and (not inside or ch in "ɐə") else 0   # Mau-er, grau-er: a schwa is its own syllable
        inside = v
    return runs


def ipa(text: str) -> str:
    words = []
    for raw in text.split():
        core = raw.strip(".,!?")
        fixed = FIX.get(core) or IPA_FIX.get(core)
        if fixed is None:
            out = subprocess.run(["espeak-ng", "-v", "de", "-q", "--ipa", core], check=True, capture_output=True,
                                 text=True).stdout
            fixed = tidy_ipa(" ".join(out.split()).replace("_", ""))
        words.append(fixed)
    if len(words) > 1:   # in a phrase, one-syllable words (der, ein, Wolf) carry no stress mark of their own
        words = [w.lstrip("ˈ") if _syllables(w) <= 1 else w for w in words]
    return " ".join(words)


def main() -> None:
    enemies = json.loads((ROOT / "data" / "enemies.json").read_text(encoding="utf-8"))
    families = {f[0] for f in FAMILIES}
    out = []
    for no, (eid, fam, de, g, pl, parts, grammar, note, say) in enumerate(ENTRIES, 1):
        assert eid in enemies, eid
        assert fam in families, fam
        row = {"id": eid, "no": no, "family": fam, "de": de, "g": g, "plural": pl, "ipa": ipa(de),
                    "parts": [{"de": p[0], "en": p[1]} for p in parts], "grammar": grammar, "note": note,
                    "say": {"de": say[0], "en": say[1], "ipa": ipa(say[0])}}
        if eid in AFTER_DER:
            row["def"] = AFTER_DER[eid]   # the adjective's ending after der: ein grauer Wolf, der graue Wolf
        if eid in PROPER_NAMES:
            row["name"] = True   # said without der/die/das
        out.append(row)
    missing = sorted(set(enemies) - {e["id"] for e in out})
    assert not missing, f"foes without a bestiary entry: {missing}"
    data = {"families": [{"id": f[0], "name": f[1], "de": f[2]} for f in FAMILIES], "entries": out}
    (ROOT / "data" / "bestiary.json").write_text(json.dumps(data, indent=1, ensure_ascii=False) + "\n",
                                                 encoding="utf-8")
    print(f"{len(out)} bestiary entries")


if __name__ == "__main__":
    main()
