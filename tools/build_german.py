#!/usr/bin/env python3
"""Writes data/german.json: the vocabulary and sentences for the German reader mode.

The game weaves German into the English text a little at a time (see scripts/core/deutsch.gd):
- WORDS: English words or phrases that turn into German. Each has a CEFR level and `at`, the number of quests done
  when it starts to appear. Words at or below the player's starting level show from the start.
- LINES: whole lines of dialogue in German (the English is shown underneath while help is on).
- UI: a few buttons.

Word fields: en (regex, matched case-insensitively at word boundaries), de, g (m/f/n/pl for nouns, "" otherwise),
gloss (English shown in hints), cefr, at; optional de_f (when the hero is a woman), cs (case-sensitive match).
In a German line, {a|b} picks a for a male hero and b for a female one.
Each word also gets `freq` (its rank among the most common German words, 0 if not in the top 50,000; it sets the
word's starting colour) and `ipa` (pronunciation). Both come from tools/german_lookup.json, a cache this script fills
in for new words: ranks from FrequencyWords by Hermit Dave (German subtitles, 2018; content CC BY-SA 4.0), IPA from
espeak-ng, tidied. A new word needs network access (for the list) and espeak-ng (apt install espeak-ng) once.
Run: python3 tools/build_german.py
"""
import json
import os
import re
import shutil
import subprocess
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def w(en, de, g="", cefr="A1", at=0, gloss=None, **kw):
    d = {"en": en, "de": de, "g": g, "cefr": cefr, "at": at, "gloss": gloss or en.split("(")[0].replace("\\b", "")}
    d.update(kw)
    return d


NOT_POSS = r"(?!['’])"   # not "wolf's"


def wp(en, de, g, en_pl, de_pl, cefr="A1", at=0, **kw):
    """A noun and its plural, as two entries."""
    art = {"m": "der", "f": "die", "n": "das"}[g]
    return [w(en + NOT_POSS, de, g, cefr, at, gloss=en, **kw),
            w(en_pl + NOT_POSS, de_pl, "pl", cefr, at, gloss=en_pl, sg="%s %s" % (art, de))]

# Names in combat: (English, German, gender, CEFR, quests done when it starts, gloss).
COMBAT_NAMES = [
    # Everyone
    ("Strike", "Schlag", "m", "A1", 1, "strike, blow"), ("Shot", "Schuss", "m", "A2", 1, "shot"), ("Defend", "Abwehr", "f", "A2", 2, "defend, guard"),
    ("Health Potion", "Heiltrank", "m", "A2", 1, "health potion"), ("Bash", "Hieb", "m", "A2", 1, "bash, blow"),
    ("Catch Your Breath", "Durchatmen", "n", "A2", 2, "catching your breath"),
    # Warrior
    ("Charge", "Ansturm", "m", "B1", 5, "charge"), ("Heavy Blow", "Wuchtschlag", "m", "B1", 5, "heavy blow"),
    ("Rend", "Reißen", "n", "B1", 5, "rending, tearing"), ("Pummel", "Knaufschlag", "m", "B1", 5, "pommel blow"),
    ("Shield Wall", "Schildwall", "m", "A2", 5, "shield wall"), ("Battle Shout", "Schlachtruf", "m", "B1", 6, "battle shout"),
    ("Execute", "Hinrichtung", "f", "B1", 7, "execution"), ("Intimidating Shout", "Drohschrei", "m", "B1", 9, "threatening shout"),
    ("Bladestorm", "Klingensturm", "m", "B1", 7, "storm of blades"),
    # Paladin
    ("Righteous Strike", "Gerechter Schlag", "m", "A2", 5, "righteous strike"), ("Mending Light", "Heilendes Licht", "n", "A2", 5, "mending light"),
    ("Rebuke", "Zurechtweisung", "f", "B1", 5, "rebuke"), ("Divine Protection", "Göttlicher Schutz", "m", "A2", 5, "divine protection"),
    ("Judgment", "Urteil", "n", "A2", 5, "judgment"), ("Verdict", "Richtspruch", "m", "B1", 6, "verdict"), ("Hammer of Justice", "Hammer der Gerechtigkeit", "m", "B1", 6, "hammer of justice"),
    ("Consecration", "Weihe", "f", "B1", 7, "consecration"), ("Flash of Light", "Lichtblitz", "m", "A2", 9, "flash of light"),
    ("Divine Shield", "Göttlicher Schild", "m", "A2", 7, "divine shield"),
    # Mage
    ("Fireball", "Feuerball", "m", "A1", 5, "fireball"), ("Frostbolt", "Frostblitz", "m", "A2", 5, "frost bolt"),
    ("Frost Barrier", "Frostbarriere", "f", "A2", 5, "frost barrier"), ("Counterspell", "Gegenzauber", "m", "B1", 5, "counterspell"),
    ("Ice Block", "Eisblock", "m", "A1", 5, "block of ice"), ("Fire Blast", "Feuerstoß", "m", "A2", 6, "blast of fire"),
    ("Evocation", "Beschwörung", "f", "B1", 7, "evocation, summoning"), ("Arcane Missiles", "Arkane Geschosse", "pl", "B1", 9, "arcane missiles"),
    ("Arcane Surge", "Arkane Woge", "f", "B1", 7, "arcane surge"),
    # Specialisations
    ("Shield Bash", "Schildstoß", "m", "A2", 8, "shield bash"), ("Last Stand", "Letztes Gefecht", "n", "B1", 9, "last stand"),
    ("Unbroken", "Ungebrochen", "", "B1", 10, "unbroken"), ("Wergeld", "Wergeld", "n", "C1", 8, "blood-price, weregild"),
    ("Bloodletting", "Aderlass", "m", "B2", 9, "bloodletting"), ("Blood Shield", "Blutschild", "m", "B1", 8, "blood shield"),
    ("Rampage", "Raserei", "f", "B1", 9, "rampage, frenzy"), ("Aimed Shot", "Gezielter Schuss", "m", "A2", 8, "aimed shot"),
    ("Boarhound", "Saupacker", "m", "C1", 9, "boarhound"), ("Volley", "Salve", "f", "B1", 9, "volley"),
    ("Killing Thrust", "Fangstoß", "m", "C1", 8, "the hunter's killing thrust"), ("Spoor", "Fährte", "f", "B2", 8, "spoor, track"),
    ("Wolfsbane", "Eisenhut", "m", "B2", 9, "wolfsbane, monkshood"), ("Poison", "Gift", "n", "A2", 9, "poison"),
    ("Sidestep", "Ausweichschritt", "m", "B1", 9, "sidestep"), ("Twin Cuts", "Zwillingsschnitt", "m", "B1", 8, "twin cut"),
    ("Boar Spear", "Saufeder", "f", "C1", 10, "boar spear"), ("Hamstrung", "Gelähmt", "", "B1", 9, "lamed, hamstrung"),
    ("Thunder Verdict", "Donnerurteil", "n", "B1", 8, "thunder verdict"), ("Wings of Thunder", "Donnerschwingen", "pl", "B1", 9, "wings of thunder"),
    ("Storm Strike", "Sturmschlag", "m", "A2", 9, "storm strike"), ("Final Reckoning", "Letzte Abrechnung", "f", "B1", 10, "final reckoning"),
    ("Holy Shock", "Heiliger Schock", "m", "A2", 8, "holy shock"), ("Lay on Hands", "Handauflegen", "n", "B1", 9, "laying on of hands"),
    ("Dawnlight", "Morgenlicht", "n", "A2", 10, "dawn light"), ("Cleanse", "Reinigung", "f", "A2", 9, "cleansing"),
    ("Blessed Ward", "Gesegneter Schutz", "m", "B1", 10, "blessed ward"), ("Smite", "Niederstrecken", "n", "B1", 8, "smiting"),
    ("Searing Light", "Sengendes Licht", "n", "B1", 9, "searing light"), ("Penance", "Buße", "f", "B1", 9, "penance"),
    ("Sunbeam", "Sonnenstrahl", "m", "A2", 10, "sunbeam"), ("Sunna's Wrath", "Sunnas Zorn", "m", "B1", 10, "Sunna's wrath"),
    ("Binding Roots", "Bindende Wurzeln", "pl", "B1", 8, "binding roots"), ("Nettle Sting", "Nesselstich", "m", "B1", 9, "nettle sting"),
    ("Witch-shot", "Hexenschuss", "m", "B2", 8, "witch's shot (also: lumbago)"), ("Bark Skin", "Borkenhaut", "f", "B1", 10, "skin of bark"),
    ("Nightmare", "Alpdruck", "m", "B2", 9, "nightmare (an Alp pressing on the sleeper)"), ("Hex", "Fluch", "m", "B1", 8, "hex, curse"),
    ("Crescent Moon", "Mondsichel", "f", "B1", 9, "crescent moon"),
    ("Pyroblast", "Glutschlag", "m", "B1", 8, "blast of embers"), ("Combustion", "Entzündung", "f", "B1", 9, "combustion"),
    ("Living Ember", "Lebende Glut", "f", "B1", 10, "living ember"), ("Phoenix Flame", "Phönixflamme", "f", "A2", 10, "phoenix flame"),
    ("Frost Nova", "Frostring", "m", "A2", 8, "ring of frost"), ("Ice Lance", "Eislanze", "f", "A2", 9, "lance of ice"),
    ("Frozen Orb", "Frostkugel", "f", "A2", 9, "orb of frost"), ("Glacial Spike", "Gletscherdorn", "m", "B1", 10, "glacier spike"),
    ("Icy Veins", "Eisige Adern", "pl", "B1", 10, "icy veins"), ("Absolute Zero", "Absoluter Nullpunkt", "m", "B1", 10, "absolute zero"),
    # Enemies and what they do
    ("Kobold Digger", "Koboldgräber", "m", "B1", 1, "kobold digger"), ("Kobold Tunnel-boss", "Kobold-Stollenboss", "m", "B1", 3, "kobold tunnel boss"),
    ("Grey Wolf", "Grauer Wolf", "m", "A1", 1, "grey wolf"), ("Red Lantern Thug", "Schläger der Roten Laterne", "m", "A2", 5, "Red Lantern thug"),
    ("Red Lantern Captain", "Kapitänin der Roten Laterne", "f", "A2", 7, "Red Lantern captain"),
    ("Dust Jackal", "Staubschakal", "m", "B1", 7, "dust jackal"), ("Blighted Hollowman", "Fauler Hohlmann", "m", "B1", 8, "blighted hollow man"),
    ("Dustreach Raider", "Staubreich-Räuber", "m", "B1", 8, "Dustreach raider"), ("Choir Initiate", "Chornovize", "m", "B1", 10, "choir novice"),
    ("Stone Golem", "Steingolem", "m", "A2", 10, "stone golem"), ("Cinder Magus", "Aschenmagier", "m", "B1", 10, "cinder mage"),
    ("Troll", "Troll", "m", "A2", 11, "troll"), ("Golden God", "Goldener Gott", "m", "B1", 6, "golden god"),
    ("Rock Toss", "Steinwurf", "m", "A2", 1, "rock throw"), ("Pick Slam", "Hackenschlag", "m", "B1", 3, "pick slam"),
    ("Rouse the Warren", "Weckruf im Bau", "m", "B1", 3, "rousing the warren"), ("Cave-In", "Einsturz", "m", "B1", 3, "cave-in"),
    ("Savage Bite", "Wilder Biss", "m", "A2", 2, "savage bite"), ("Howl", "Heulen", "n", "A2", 2, "howl"),
    ("Dirty Kick", "Gemeiner Tritt", "m", "A2", 6, "dirty kick"), ("Twin Slash", "Doppelschnitt", "m", "A2", 7, "twin slash"),
    ("Envenom", "Vergiften", "n", "B1", 7, "poisoning"), ("Knife Flurry", "Messerwirbel", "m", "B1", 7, "flurry of knives"),
    ("Crushing Blow", "Zermalmender Schlag", "m", "B1", 7, "crushing blow"), ("Rally", "Sammeln", "n", "B1", 8, "rallying"),
    ("Blight Touch", "Fäulnisgriff", "m", "B1", 8, "touch of blight"), ("Scythe Sweep", "Sensenschwung", "m", "B1", 8, "sweep of a scythe"),
    ("Shadow Bolt", "Schattenblitz", "m", "A2", 10, "shadow bolt"), ("Dark Mend", "Dunkle Heilung", "f", "B1", 10, "dark mending"),
    ("Stone Slam", "Steinschlag", "m", "A2", 10, "stone slam"), ("Harden", "Verhärten", "n", "B1", 10, "hardening"),
    ("Flame Lash", "Flammenpeitsche", "f", "B1", 10, "lash of flame"), ("Pyre", "Scheiterhaufen", "m", "B1", 10, "pyre"),
    ("Maul", "Zerfleischen", "n", "B1", 11, "mauling"), ("Pine-trunk Swing", "Kiefernstammhieb", "m", "B1", 11, "pine-trunk blow"), ("Grave Cleave", "Grabhieb", "m", "B1", 14, "grave cleave"),
    ("Soul Drain", "Seelenraub", "m", "B1", 14, "soul drain"),
    # Conditions
    ("Bleeding", "Blutung", "f", "A2", 5, "bleeding"), ("Burning", "brennend", "", "A2", 5, "burning"),
    ("Chilled", "unterkühlt", "", "B1", 5, "chilled"), ("Frozen", "gefroren", "", "A2", 5, "frozen"),
    ("Stunned", "betäubt", "", "B1", 6, "stunned"), ("Poisoned", "vergiftet", "", "A2", 7, "poisoned"),
    ("Rooted", "verwurzelt", "", "B1", 9, "rooted"), ("Snared", "gefangen", "", "A2", 9, "snared, caught"),
]


WORDS = [
    # Little words and greetings
    w("and", "und"), w("but", "aber", at=2), w("or", "oder", at=2), w("with", "mit", at=4),
    w("without", "ohne", cefr="A2", at=6),
    w(r"I(?!['’])", "ich", cs=True, at=6, gloss="I"),
    w(r"No(?=[.?!,])", "nein", cs=True, gloss="no"),
    w("thank you", "danke"), w("please", "bitte"), w("hello", "hallo"),
    w(r"Good(?=[,!.])", "gut", cs=True, gloss="good"),
    w(r"Fine(?=[.!,])", "na gut", cs=True, cefr="A2", at=4, gloss="fine, all right"),
    w("well done", "gut gemacht", cefr="A2", at=8),
    w("wonderful", "wunderbar", cefr="A2", at=2),
    w("now", "jetzt", at=3), w("here", "hier", at=3), w("always", "immer", at=5), w("never", "nie", at=6),
    w("again", "wieder", at=5), w("only", "nur", at=7), w("tonight", "heute Nacht", at=6),
    w("yesterday", "gestern", at=9), w("perhaps", "vielleicht", at=8), w("at last", "endlich", cefr="A2", at=6),
    # Numbers
    w(r"two(?!-)", "zwei", at=5, gloss="two"), w("three", "drei", at=2), w("four hundred", "vierhundert"),
    w("six", "sechs", at=11), w("twenty", "zwanzig", at=6), w("thirty", "dreißig", at=10),
    w("forty", "vierzig", at=7), w("sixty", "sechzig", at=8),
    # Time
    w("morning" + NOT_POSS, "Morgen", "m", gloss="morning"),
    w("night" + NOT_POSS, "Nacht", "f", at=1, gloss="night"), w("nights", "Nächte", "pl", at=1, sg="die Nacht"),
    w("day" + NOT_POSS, "Tag", "m", at=2, gloss="day"), w("days", "Tage", "pl", at=2, sg="der Tag"),
    w("year", "Jahr", "n", at=3), w("years", "Jahre", "pl", at=3, sg="das Jahr"),
    w("month", "Monat", "m", at=3), w("winter", "Winter", "m", at=8), w("noon", "Mittag", "m", cefr="A2", at=5),
    w("midsummer", "Mittsommer", "m", cefr="B1", at=2),
    # People
    w("brother" + NOT_POSS, "Bruder", "m", gloss="brother"), w("sister", "Schwester", "f"),
    w("father", "Vater", "m", at=8), w("grandfather", "Großvater", "m", at=8),
    w("family", "Familie", "f", at=10), w("children", "Kinder", "pl", at=8, sg="das Kind"),
    w("man" + NOT_POSS, "Mann", "m", at=2, gloss="man"), w("men", "Männer", "pl", at=2, sg="der Mann"),
    w("friend", "Freund", "m", at=5, de_f="Freundin"),
    w("Warden" + NOT_POSS, "Wächter", "m", cefr="A2", at=6, de_f="Wächterin", gloss="warden"),
    w("Wardens", "Wächter", "pl", cefr="A2", at=6, sg="der Wächter"),
    w("Warrior", "Krieger", "m", cefr="A2", at=4, de_f="Kriegerin"),
    w("Mage", "Magier", "m", cefr="A2", at=4, de_f="Magierin"),
    w("Captain", "Kapitänin", "f", cefr="A2", at=7, gloss="captain (a woman)"),
    w("Reeve", "Vögtin", "f", cefr="B1", at=7, gloss="reeve (a woman)"),
    w("crew", "Mannschaft", "f", cefr="B1", at=6),
    w(r"miners", "Bergleute", "pl", cefr="B1", at=3, sg="der Bergmann"),
    # The Abbey
    w("cellar", "Keller", "m"), w("door", "Tür", "f"), *wp("kitchen", "Küche", "f", "kitchens", "Küchen"),
    w("chapel", "Kapelle", "f", cefr="A2"), w("lamp oil", "Lampenöl", "n", cefr="A2"),
    w("oil", "Öl", "n", cefr="A2"), *wp("lamp", "Lampe", "f", "lamps", "Lampen", at=1),
    w("casks", "Fässer", "pl", cefr="A2", sg="das Fass"), *wp("barrel", "Fass", "n", "barrels", "Fässer", cefr="A2", at=5),
    *wp("jug", "Krug", "m", "jugs", "Krüge", cefr="B1"),
    *wp("cliff", "Klippe", "f", "cliffs", "Klippen", cefr="A2"),
    w("garden", "Garten", "m", at=1), w("wall", "Mauer", "f", cefr="A2", at=1),
    w("hole", "Loch", "n", cefr="A2", at=1), w("hens", "Hühner", "pl", cefr="A2", at=1, sg="das Huhn"),
    w("wolf", "Wolf", "m", cefr="A2", at=1), w("wolves", "Wölfe", "pl", cefr="A2", at=1, sg="der Wolf"),
    w("nettle tea", "Brennnesseltee", "m", cefr="B1", at=1), w("tea", "Tee", "m", at=1),
    w("bees", "Bienen", "pl", cefr="A2", at=1, sg="die Biene"),
    w("head", "Kopf", "m", at=1),
    *wp("kobold", "Kobold", "m", "kobolds", "Kobolde", cefr="A2"),
    w("gold", "Gold", "n", cefr="A2"), *wp("hill", "Hügel", "m", "hills", "Hügel", cefr="A2"),
    # Mühlbach
    w("letter", "Brief", "m", at=2), w("market square", "Marktplatz", "m", at=2), w("market", "Markt", "m", at=2),
    w("town gate", "Stadttor", "n", cefr="A2", at=2), w("town", "Stadt", "f", at=2),
    *wp("ship", "Schiff", "n", "ships", "Schiffe", at=2),
    w(r"(?<!I )light(?!s)", "Licht", "n", at=2, gloss="light"),
    w("red glass", "rotes Glas", "n", cefr="A2", at=2), w("glass", "Glas", "n", at=1),
    w("rocks", "Felsen", "pl", cefr="A2", at=2, sg="der Felsen"), w("rock", "Felsen", "m", cefr="A2", at=2),
    w("Mühlbach Quay", "Mühlbacher Kai", "m", cefr="B1", at=2), w("Mühlbach Gate", "Mühlbacher Tor", "n", cefr="A2", at=2),
    w("harbour", "Hafen", "m", cefr="A2", at=2), w("quay", "Kai", "m", cefr="B1", at=2),
    w("fish stew", "Fischeintopf", "m", cefr="B1", at=2), w("fish", "Fisch", "m", at=2),
    w("herring", "Hering", "m", cefr="B1", at=2), w("gulls", "Möwen", "pl", cefr="A2", at=2, sg="die Möwe"),
    w("salt", "Salz", "n", cs=True, at=2),
    w("window", "Fenster", "n", at=3), w("fire", "Feuer", "n", at=3), w("coast road", "Küstenstraße", "f", cefr="A2", at=3),
    w(r"(?<=the )mine|(?<=Goldberg )mine", "Bergwerk", "n", cefr="B1", at=3, gloss="mine"),
    # The armoury
    w("sword", "Schwert", "n", at=4), w("shield", "Schild", "m", cefr="A2", at=4), w("staff", "Stab", "m", cefr="A2", at=4),
    w("cloak", "Mantel", "m", at=4), w("table", "Tisch", "m", at=4), w("path", "Weg", "m", at=4),
    *wp("hand", "Hand", "f", "hands", "Hände", at=4),
    # The coast
    w("lighthouse", "Leuchtturm", "m", cefr="A2", at=5), w("bread", "Brot", "n", at=5),
    w(r"sea(?![- ]cave| chart|-worn)", "Meer", "n", at=5, gloss="sea"),
    # Dornfeld
    w("Acker Farm", "Ackerhof", "m", cefr="A2", at=6), w("farms", "Bauernhöfe", "pl", cefr="A2", at=6, sg="der Bauernhof"),
    w("farm", "Bauernhof", "m", cefr="A2", at=6), w("barn", "Scheune", "f", cefr="A2", at=6),
    w(r"grain(?!['’])", "Korn", "n", cefr="A2", at=6, gloss="grain"), *wp("cart", "Karren", "m", "carts", "Karren", cefr="B1", at=6),
    w("lane", "Weg", "m", at=6), w("road", "Straße", "f", at=6), w("weather", "Wetter", "n", at=6),
    w("mud", "Schlamm", "m", cefr="B1", at=6), w("sack", "Sack", "m", cefr="A2", at=6),
    w("wood road", "Waldweg", "m", at=7, gloss="forest path"), w(r"(?<=the )wood", "Wald", "m", at=7, gloss="wood, forest"),
    *wp("tree", "Baum", "m", "trees", "Bäume", at=7), w(r"(?<!-)knives", "Messer", "pl", at=7, sg="das Messer", gloss="knives"),
    w(r"(?<!-)knife", "Messer", "n", at=7, gloss="knife"), w("silver", "Silber", "n", cefr="A2", at=7),
    w("three feet", "drei Fuß", "", cefr="A2", at=8, gloss="three feet (Fuß stays singular in measurements)"),
    w("feet", "Füße", "pl", at=8, sg="der Fuß"), w("fence", "Zaun", "m", cefr="A2", at=8),
    w("pumpkin field", "Kürbisfeld", "n", cefr="B1", at=8), w("field", "Feld", "n", cefr="A2", at=8),
    w("beer", "Bier", "n", at=8), w("cake", "Kuchen", "m", at=8),
    w("scarecrows", "Vogelscheuchen", "pl", cefr="B1", at=9, sg="die Vogelscheuche"),
    w("scarecrow", "Vogelscheuche", "f", cefr="B1", at=9), w("straw", "Stroh", "n", cefr="B1", at=9),
    w("apple trees", "Apfelbäume", "pl", cefr="A2", at=9, sg="der Apfelbaum"),
    w("apples", "Äpfel", "pl", at=9, sg="der Apfel"), w(r"ash(?! wood)", "Asche", "f", cefr="B1", at=9, gloss="ash"),
    w("eyes", "Augen", "pl", at=9, sg="das Auge"), w("eye", "Auge", "n", at=9),
    # The wreckers
    *wp("tent", "Zelt", "n", "tents", "Zelte", cefr="A2", at=11), w("camp", "Lager", "n", cefr="A2", at=11),
    w("sea chart", "Seekarte", "f", cefr="B1", at=11), w("chart", "Karte", "f", at=11),
    w("sea cave", "Meereshöhle", "f", cefr="B1", at=11), *wp("cave", "Höhle", "f", "caves", "Höhlen", cefr="A2", at=11),
    *wp("crate", "Kiste", "f", "crates", "Kisten", cefr="A2", at=11), w("boxes", "Kisten", "pl", cefr="A2", at=14, sg="die Kiste"),
    w("box", "Kiste", "f", cefr="A2", at=14),
    w("bear", "Bär", "m", at=12), w("chains", "Ketten", "pl", cefr="A2", at=13, sg="die Kette"),
    w("low tide", "Ebbe", "f", cefr="B1", at=13), w("east road", "Oststraße", "f", cefr="A2", at=14),
    # Red Lanterns
    w("the Red Lanterns", "die Roten Laternen", "pl", cefr="A2", at=5, sg="die Laterne", gloss="the Red Lanterns"),
    w("Red Lanterns", "Rote Laternen", "pl", cefr="A2", at=5, sg="die Laterne"),
    w("Red Lantern", "Rote Laterne", "f", cefr="A2", at=5),
    w("lanterns", "Laternen", "pl", cefr="A2", at=5, sg="die Laterne"), w("lantern", "Laterne", "f", cefr="A2", at=5),
    # Places on signs
    w("Abbey Garden", "Klostergarten", "m", cefr="A2", at=1), w("Abbey Cellar", "Klosterkeller", "m", cefr="A2"),
    w("Abbey yard", "Klosterhof", "m", cefr="A2", at=1),
    w("Gallery", "Stollen", "m", cefr="B1", at=3, gloss="gallery (mine tunnel)"),
    # 0.71: the deep Eichwald (after Eisenfurt's quests)
    w(r"toll gate", "Zollschranke", "f", cefr="B1", at=40, gloss="toll gate"), w(r"(?<=the )toll(?! gate)", "Zoll", "m", cefr="B1", at=40, gloss="toll"),
    w(r"barrier(?!['’])", "Schranke", "f", cefr="B1", at=40, gloss="barrier"),
    w(r"goat(?!['’])", "Ziege", "f", cefr="A2", at=40), w(r"joke(?!['’])", "Witz", "m", cefr="A2", at=40),
    w(r"charcoal", "Holzkohle", "f", cefr="B1", at=41), w(r"kilns", "Meiler", "pl", cefr="B2", at=41, sg="der Meiler", gloss="charcoal kilns"),
    w(r"kiln(?!['’s])", "Meiler", "m", cefr="B2", at=41, gloss="charcoal kiln"),
    w(r"silver", "Silber", "n", cefr="A2", at=41), w(r"beech", "Buche", "f", cefr="B1", at=41),
    w(r"smithy", "Schmiede", "f", cefr="B1", at=42), w(r"(?<=the )smith(?!y)", "Schmied", "m", cefr="A2", at=42, gloss="smith"),
    w(r"anvil", "Amboss", "m", cefr="B1", at=42), w(r"hearth(?!['’])", "Herd", "m", cefr="B1", at=42, gloss="hearth"),
    w(r"midnight", "Mitternacht", "f", cefr="A2", at=42), w(r"tongs", "Zange", "f", cefr="B1", at=42, gloss="tongs"),
    w(r"(?<=the )moss(?!-)", "Moos", "n", cefr="B1", at=43, gloss="moss"), w(r"birch", "Birke", "f", cefr="B1", at=43),
    w(r"bark(?!['’])", "Rinde", "f", cefr="B1", at=43, gloss="bark (of a tree)"), w(r"(?<=the )spring(?!['’])", "Quelle", "f", cefr="B1", at=43, gloss="spring (water)"),
    w(r"standing stones", "Menhire", "pl", cefr="B2", at=43, sg="der Menhir"),
    # The Aschenberg (0.73): the Prior's game and the mountain's bells.
    w(r"chessboard", "Schachbrett", "n", cefr="A2", at=44), w(r"pawn(?!['’])", "Bauer", "m", cefr="B1", at=44, gloss="pawn (also: farmer)"),
    w(r"quiet move", "stiller Zug", "m", cefr="B1", at=44, gloss="quiet move"),
    w(r"portcullis", "Fallgitter", "n", cefr="B2", at=45), w(r"gatepost", "Torpfosten", "m", cefr="B2", at=45),
    w(r"rope(?!s|['’])", "Seil", "n", cefr="A2", at=46, gloss="rope"), w(r"winch", "Winde", "f", cefr="B1", at=46),
    w(r"throne", "Thron", "m", cefr="B1", at=46), w(r"mirrors", "Spiegel", "pl", cefr="A2", at=46, sg="der Spiegel", gloss="mirrors"),
    w(r"mirror(?!s|['’-])", "Spiegel", "m", cefr="A2", at=46, gloss="mirror"), w(r"clapper", "Klöppel", "m", cefr="B2", at=47),
    w(r"crater(?!['’])", "Krater", "m", cefr="B1", at=47, gloss="crater"),
    # Combat: the battle log (see BattleEngine), then names of skills, enemies and conditions (case-sensitive, so a
    # skill called "Strike" does not turn every "strike" in the story into German).
    *[w(en, de, g, cefr, at, cs=True, gloss=gl) for en, de, g, cefr, at, gl in COMBAT_NAMES],
    w(r"Round(?= \d)", "Runde", "f", cs=True, gloss="round (of a fight)"),
    w(r"The battle begins", "Der Kampf beginnt", "", at=1, cs=True, gloss="the battle begins"),
    w(r"damage(?!['’])", "Schaden", "m", at=1, gloss="damage"),
    w(r"(?<= )hits(?= )", "trifft", "", at=2, gloss="hits"), w(r"(?<= )uses(?= )", "benutzt", "", at=2, gloss="uses"),
    w(r"is defeated", "ist besiegt", "", at=3, gloss="is defeated"), w(r"critical", "kritisch", "", at=3),
    w(r"blocked", "geblockt", "", cefr="A2", at=4), w(r"deflected", "abgewehrt", "", cefr="B1", at=6),
    w(r"loses the turn", "verliert den Zug", "", cefr="A2", at=5), w(r"(?<= )fades(?=\.)", "vergeht", "", cefr="B1", at=6, gloss="fades"),
    w(r"is immune", "ist immun", "", cefr="A2", at=6), w(r"is interrupted", "wird unterbrochen", "", cefr="B1", at=7),
    w(r"(?<= )begins(?= )", "beginnt", "", cefr="A1", at=4, gloss="begins"),
    w(r"(?<=\d )magic(?= )", "magischen", "", cefr="A2", at=4, gloss="magic (damage)"),
    w(r"(?<=\d )holy(?= )", "heiligen", "", cefr="A2", at=5, gloss="holy (damage)"),
    w(r"(?<=\d )physical(?= )", "körperlichen", "", cefr="B1", at=6, gloss="physical (damage)"),
]

LINES = [
    # Chatter
    ("Move along.", "Weitergehen!", "A1", 0),
    ("Morning.", "Morgen.", "A1", 0),
    ("Mind the sage.", "Pass auf den Salbei auf.", "A2", 1),
    ("I'm fine. They'll grow back.", "Mir geht's gut. Die wachsen nach.", "A2", 2),
    ("Herring! Fresh herring! Well. Fresh-ish.", "Hering! Frischer Hering! Na ja. Fast frisch.", "A2", 3),
    ("Mühlbach runs on fish, salt and gossip, {name}. Mostly gossip.",
     "Mühlbach lebt von Fisch, Salz und Klatsch, {name}. Vor allem von Klatsch.", "A2", 3),
    ("Sister Walburga in the garden will patch you up if you need it.",
     "Schwester Walburga im Garten verbindet dich, wenn du es brauchst.", "A2", 3),
    ("Mind the gulls, love. They steal.", "Pass auf die Möwen auf, Schatz. Die klauen.", "A2", 4),
    ("Deal you in? No? Wise.", "Spielst du mit? Nein? Klug.", "A2", 4),
    ("Lovely day for standing still. Every day is.", "Schöner Tag zum Stillstehen. Das ist jeder Tag.", "A2", 4),
    ("The Abbey has stood on this cliff for four hundred years, {name}. It will stand a while longer.",
     "Das Kloster steht seit vierhundert Jahren auf dieser Klippe, {name}. Es wird noch eine Weile stehen.", "B1", 4),
    ("I'm not going back in there. Not for double pay.", "Da gehe ich nicht mehr rein. Nicht für doppelten Lohn.", "B1", 4),
    ("The tide turns at noon. It always does.", "Mittags kommt die Flut. Wie immer.", "A2", 5),
    ("The track up to Goldberg leaves the road just here.",
     "Der Weg nach Goldberg geht genau hier von der Straße ab.", "B1", 5),
    ("The little devils took my lunch. Every day. For a month.",
     "Die kleinen Teufel haben mein Mittagessen geklaut. Jeden Tag. Einen Monat lang.", "B1", 5),
    ("Bees don't sting if you don't panic. Mostly.",
     "Bienen stechen nicht, wenn du nicht in Panik gerätst. Meistens.", "B1", 6),
    ("Lovely weather for mud.", "Schönes Wetter für Schlamm.", "A2", 6),
    ("Keep your blade clean and your boots cleaner, recruit.",
     "Halte deine Klinge sauber und deine Stiefel noch sauberer, {Rekrut|Rekrutin}.", "B1", 6),
    ("If you see Ubbo, tell him the harbour dues are late. Again.",
     "Wenn du Ubbo siehst, sag ihm, dass die Hafengebühren zu spät sind. Schon wieder.", "B1", 6),
    ("Sit by the fire, Warden. Rest your feet - it's on the house.",
     "Setz dich ans Feuer. Ruh deine Füße aus - das geht aufs Haus.", "B1", 7),
    ("Have you ever smelled burnt eyebrow? Don't.", "Hast du schon mal verbrannte Augenbrauen gerochen? Lass es.", "B1", 7),
    ("The Eschbachs? Don't talk to me about the Eschbachs.", "Die Eschbachs? Sprich mir nicht von den Eschbachs.", "A2", 8),
    ("Grain's grain. Can't eat a grudge.", "Korn ist Korn. Groll kann man nicht essen.", "B1", 8),
    ("Best fish stew on the coast. Only fish stew on the coast, but still.",
     "Der beste Fischeintopf an der Küste. Der einzige an der Küste, aber trotzdem.", "B1", 8),
    ("Hello. I'm just... picking apples. With Liesl. Separately.",
     "Hallo. Ich pflücke nur... Äpfel. Mit Liesl. Getrennt.", "A2", 9),
    ("We did it, Warden! Married at the harbour chapel!", "Wir haben es geschafft! Verheiratet, in der Hafenkapelle!", "A2", 9),
    ("Hedwig's furious. Worth it.", "Hedwig ist wütend. Das war es wert.", "A2", 9),
    ("Please don't tell Father you saw me here.", "Bitte sag Vater nicht, dass du mich hier gesehen hast.", "B1", 9),
    ("Three feet of fence, Warden. Three feet. Sixty years of sulking.",
     "Drei Fuß Zaun. Drei Fuß! Sechzig Jahre Schmollen.", "B1", 9),
    ("Every ship that sinks off the Point is a ship that doesn't pay harbour dues.",
     "Jedes Schiff, das vor der Spitze sinkt, zahlt keine Hafengebühren.", "B1", 9),
    ("The sea gives, the sea takes. Lately it mostly takes.",
     "Das Meer gibt, das Meer nimmt. In letzter Zeit nimmt es meistens.", "B1", 10),
    ("She's burning bright, Warden. Bright as a new penny.", "Sie brennt hell. Hell wie ein neuer Pfennig.", "A2", 14),
    ("Every night I light her, I think of you.", "Jede Nacht, wenn ich sie anzünde, denke ich an dich.", "B1", 14),
    # The story
    ("A kobold? They live in the gold hills. They never come this far down.",
     "Ein Kobold? Die leben in den Goldhügeln. So weit herunter kommen sie nie.", "A2", 0),
    ("You're the one who cleared the cellar? Then come and look at my wall.",
     "Hast du den Keller freigemacht? Dann komm und sieh dir meine Mauer an.", "A2", 1),
    ("There's one in the beds right now. Please don't trample the sage.",
     "Gerade ist einer in den Beeten. Bitte zertritt den Salbei nicht.", "A2", 1),
    ("If you're ever hurt, come and see me. Nothing's ever so bad that a cup of nettle tea won't help.",
     "Wenn du verletzt bist, komm zu mir. Nichts ist so schlimm, dass eine Tasse Brennnesseltee nicht hilft.", "B1", 1),
    ("Kobolds in my cellar, wolves in my garden, and red glass that nobody can explain. This is a job for the Reeve.",
     "Kobolde in meinem Keller, Wölfe in meinem Garten und rotes Glas, das niemand erklären kann. "
     "Das ist eine Aufgabe für die Vögtin.", "B1", 2),
    ("A letter from Benedikt? He only writes when something's wrong.",
     "Ein Brief von Benedikt? Er schreibt nur, wenn etwas nicht stimmt.", "A2", 2),
    ("...Red glass. Wonderful. Do you know what red glass is good for, {name}? Lanterns. Red lanterns.",
     "...Rotes Glas. Wunderbar. Weißt du, wofür rotes Glas gut ist, {name}? Für Laternen. Rote Laternen.", "A2", 2),
    ("The kobolds came out of Goldberg mine a month ago and the miners ran. Now the tunnels belong to them.",
     "Vor einem Monat kamen die Kobolde aus dem Bergwerk von Goldberg, und die Bergleute sind weggelaufen. "
     "Jetzt gehören die Stollen ihnen.", "B1", 3),
    ("Their leader is a big brute they call the Tunnel-boss. If anyone knows where that glass came from, it does.",
     "Ihr Anführer ist ein großer Rohling, den sie den Tunnelboss nennen. Wenn jemand weiß, woher das Glas kommt, "
     "dann er.", "B1", 3),
    ("Take one. Whichever one you pick up, it will teach you the rest. That's how it was with me.",
     "Nimm eins. Was du auch nimmst, es lehrt dich den Rest. So war es bei mir auch.", "A2", 4),
    ("A Warrior, then. Hit hard, take the blows, and let them make you angrier. Try not to enjoy it too much.",
     "{Ein Krieger|Eine Kriegerin} also. Schlag hart zu, steck die Schläge ein und lass dich davon wütender machen. "
     "Hab nicht zu viel Spaß daran.", "B1", 4),
    ("A Paladin. You'll stand in front of people, and you'll mend them when they fall. Keep the club - it's grown on you.",
     "{Ein Paladin|Eine Paladinin}. Du wirst vor den Menschen stehen und sie heilen, wenn sie fallen. "
     "Behalt die Keule - sie passt zu dir.", "B1", 4),
    ("A Mage. Brother Anselm will be delighted, and the hay loft will be terrified.",
     "{Ein Magier|Eine Magierin}. Bruder Anselm wird sich freuen, und der Heuboden wird zittern.", "B1", 4),
    ("Lantern panes? Red ones? Then I know what's been happening off the Point.",
     "Laternenscheiben? Rote? Dann weiß ich, was vor der Spitze passiert.", "A2", 5),
    ("And now the lighthouse itself is dark. Old Knut hasn't come down for his bread in three days. "
     "Möwenspitz is past the end of the quay. Please hurry.",
     "Und jetzt ist sogar der Leuchtturm dunkel. Der alte Knut ist seit drei Tagen nicht für sein Brot "
     "heruntergekommen. Möwenspitz liegt hinter dem Ende des Kais. Bitte beeil dich.", "A2", 5),
    ("Wardens! At last. Two nights running they've come for my grain - men in red scarves, with a cart.",
     "Wächter! Endlich. Zwei Nächte hintereinander sind sie wegen meines Korns gekommen - Männer mit roten Schals "
     "und einem Karren.", "A2", 6),
    ("They don't even take it to sell. They say they need it \"for the crew\". What crew? We're a farm!",
     "Sie verkaufen es nicht einmal. Sie sagen, sie brauchen es \"für die Mannschaft\". Welche Mannschaft? "
     "Wir sind ein Bauernhof!", "B1", 6),
    ("That's the one who's been giving the orders! Ha!", "Das ist der, der die Befehle gibt! Ha!", "A2", 6),
    ("Go east through Dornfeld and into the wood. Watch your back.",
     "Geh nach Osten durch Dornfeld und in den Wald. Pass auf dich auf.", "A2", 7),
    ("Forty silver, as promised. Jörg can tell his story to the Reeve.",
     "Vierzig Silber, wie versprochen. Jörg kann seine Geschichte der Vögtin erzählen.", "A2", 7),
    ("Warden! You're the one Hedwig sent? Please, help us. Ruprecht and I have a plan.",
     "{Wächter|Wächterin}! Hat Hedwig dich geschickt? Bitte hilf uns. Ruprecht und ich haben einen Plan.", "A2", 8),
    ("We'll run off to Mühlbach and get married at the harbour chapel. Then they'll have to make peace.",
     "Wir laufen nach Mühlbach und heiraten in der Hafenkapelle. Dann müssen sie Frieden schließen.", "A2", 8),
    ("Fine. They can marry. But the Eschbachs are paying for the beer.",
     "Na gut. Sie dürfen heiraten. Aber die Eschbachs bezahlen das Bier.", "A2", 8),
    ("Thank you! Here - it's not much, it's all we've got. We'll send you a slice of the cake.",
     "Danke! Hier - es ist nicht viel, aber alles, was wir haben. Wir schicken dir ein Stück vom Kuchen.", "A2", 8),
    ("Warden. I know how this sounds. The scarecrows are walking.",
     "{Wächter|Wächterin}. Ich weiß, wie das klingt. Die Vogelscheuchen laufen herum.", "A2", 9),
    ("They walk at dusk, up and down the rows. Yesterday one of them stood at my window. "
     "It didn't do anything. It just stood there.",
     "Sie laufen in der Dämmerung die Reihen auf und ab. Gestern stand eine an meinem Fenster. Sie hat nichts getan. "
     "Sie stand einfach nur da.", "B1", 9),
    ("Take it to Benedikt up at the Abbey. He'll know what it is. And thank you, Warden. I'll sleep tonight.",
     "Bring es zu Benedikt ins Kloster. Er weiß, was es ist. Und danke. Heute Nacht werde ich schlafen.", "A2", 9),
    ("You're a Warden? Then listen before you judge us.",
     "Du bist {ein Wächter|eine Wächterin}? Dann hör zu, bevor du über uns urteilst.", "B1", 10),
    ("My husband's boat went down off the Point. So did my brother's. We pick the wrecks because there's nothing else.",
     "Das Boot meines Mannes ist vor der Spitze gesunken. Das meines Bruders auch. Wir plündern die Wracks, "
     "weil es nichts anderes gibt.", "B1", 10),
    ("Thank you. I'll see he doesn't do it again. And Warden - the Red Lanterns have a camp in the wood. "
     "They pay gleaners to keep away from it.",
     "Danke. Ich passe auf, dass er das nicht wieder tut. Und - die Roten Laternen haben ein Lager im Wald. "
     "Sie bezahlen die Sammler, damit sie wegbleiben.", "B1", 10),
    ("Thirty silver from the town for stopping him. I'll see his family gets bread. "
     "It's not their fault the sea took their boats.",
     "Dreißig Silber von der Stadt, weil du ihn aufgehalten hast. Ich sorge dafür, dass seine Familie Brot bekommt. "
     "Es ist nicht ihre Schuld, dass das Meer ihre Boote genommen hat.", "B1", 10),
    ("We know who they are now, {name}. Captain Ranna Venn and her Red Lanterns.",
     "Jetzt wissen wir, wer sie sind, {name}. Kapitänin Ranna Venn und ihre Roten Laternen.", "A2", 11),
    ("Break it up. And bring me anything with Venn's name on it.",
     "Zerschlag es. Und bring mir alles, worauf Venns Name steht.", "B1", 11),
    ("The Choir? I don't know any choir. But I know where that cave is. Take the chart to Ubbo.",
     "Der Chor? Ich kenne keinen Chor. Aber ich weiß, wo diese Höhle ist. Bring die Karte zu Ubbo.", "A2", 11),
    ("One more job before you go cave-diving. There's a troll in the east of the wood.",
     "Noch eine Aufgabe, bevor du in Höhlen tauchst. Im Osten des Waldes lebt ein Troll.", "B1", 12),
    ("A troll named Rod.", "Ein Troll namens Rod.", "A2", 12),
    ("Its den is past the Red Lantern camp. Be careful, {name}. I mean it.",
     "Seine Höhle liegt hinter dem Lager der Roten Laternen. Sei vorsichtig, {name}. Ich meine es ernst.", "A2", 12),
    ("So that's the Hold. Under the Point the whole time, right under Knut's feet.",
     "Das ist also ihr Versteck. Die ganze Zeit unter der Spitze, direkt unter Knuts Füßen.", "B1", 13),
    ("The path down to the cave is round the back of the lighthouse. At low tide you can walk in. Bring Knut home, {name}.",
     "Der Weg hinunter zur Höhle ist hinter dem Leuchtturm. Bei Ebbe kann man hineingehen. "
     "Bring Knut nach Hause, {name}.", "A2", 13),
    ("Warden? Oh, thank the tides. Get these chains off me.",
     "{Wächter|Wächterin}? Oh, den Gezeiten sei Dank. Nimm mir diese Ketten ab.", "B1", 13),
    ("Get me up to my lamp. I've got spare glass. I'll have it burning by dark.",
     "Bring mich hoch zu meiner Lampe. Ich habe noch Glas. Bis es dunkel ist, brennt sie wieder.", "A2", 13),
    ("There. Look at her burn. No ship will mistake that for a red lantern.",
     "Da. Sieh, wie sie brennt. Kein Schiff wird das mit einer roten Laterne verwechseln.", "A2", 14),
    ("Go carefully, Warden.", "Pass auf dich auf.", "A1", 14),
    ("So you're the Warden who's been kicking my crew around the vale. I'm almost impressed.",
     "Du bist also {der Wächter, der|die Wächterin, die} meine Mannschaft durchs Tal jagt. Ich bin fast beeindruckt.",
     "B1", 14),
    ("Irrlicht! Put this one out.", "Irrlicht! Lösch {den|die} hier aus.", "A2", 14),
    ("...Fine. Fine! You win. Do you know who's been paying me? The Ashen Choir. Grey hoods, grey ash, grey eyes.",
     "...Na gut. Na gut! Du gewinnst. Weißt du, wer mich bezahlt? Der Aschene Chor. Graue Kapuzen, graue Asche, "
     "graue Augen.", "B1", 14),
    ("Fair enough. But keep me alive, Warden. When the Choir comes back for their boxes, you'll want to hear what I know.",
     "Na schön. Aber lass mich am Leben. Wenn der Chor wegen seiner Kisten zurückkommt, willst du hören, "
     "was ich weiß.", "B1", 14),
    ("Here - sixty silver, all I've got. You're a strange sort of Warden.",
     "Hier - sechzig Silber, alles, was ich habe. Du bist {ein seltsamer Wächter|eine seltsame Wächterin}.", "B1", 14),
    ("The light burns on Möwenspitz, the Red Lanterns are finished, and Mühlbach's boats can sail again. Well done, {name}.",
     "Das Licht brennt auf Möwenspitz, die Roten Laternen sind erledigt, und die Boote von Mühlbach können wieder "
     "fahren. Gut gemacht, {name}.", "A2", 14),
    ("But I've had a letter from the Abbey. Benedikt says the grey ash from the scarecrow is spreading. "
     "And there's talk of grey hoods on the east road.",
     "Aber ich habe einen Brief vom Kloster bekommen. Benedikt sagt, die graue Asche aus der Vogelscheuche breitet "
     "sich aus. Und man redet von grauen Kapuzen auf der Oststraße.", "B1", 14),
    ("End of Chapter 1. The Ashen Choir will return.", "Ende von Kapitel 1. Der Aschene Chor wird zurückkehren.", "A1", 14),
]

# Every other word in the German lines, so each word of a line can be coloured and looked up like the woven words.
# One row per word: German ; English ; CEFR ; gender (m/f/n/pl for nouns) ; the forms that appear in the lines.
# A row whose German is also a WORDS entry just adds its forms to that word ("Korns" to "Korn").
LEXICON_ROWS = """
der, die, das ; the (also: that, which) ; A1 ; ; der die das den dem des
ein ; a, an ; A1 ; ; ein eine einem einen einer
eins ; one ; A1 ; ; eins
kein ; no, not a ; A1 ; ; kein keine keinen
mir, mich ; me ; A1 ; ; mir mich
mein ; my ; A1 ; ; mein meine meinem meiner meines meinen
du ; you ; A1 ; ; du
dich, dir ; you (object) ; A1 ; ; dich dir
dein ; your ; A1 ; ; deine
er ; he, it ; A1 ; ; er
ihn, ihm ; him, it ; A1 ; ; ihn ihm
sie ; she, they ; A1 ; ; sie
ihr ; her, their ; A1 ; ; ihr ihre
ihnen ; them ; A2 ; ; ihnen
es ; it ; A1 ; ; es s
wir ; we ; A1 ; ; wir
uns ; us ; A1 ; ; uns
sein ; his, its ; A1 ; ; sein seine seiner
sich ; oneself, himself, herself ; A2 ; ; sich
man ; one, you, people ; A2 ; ; man
jemand ; someone ; A2 ; ; jemand jemanden
niemand ; no one ; A2 ; ; niemand
etwas ; something ; A1 ; ; etwas
nichts ; nothing ; A1 ; ; nichts
alles ; everything, all ; A1 ; ; alles allem
was ; what ; A1 ; ; was
wer ; who ; A1 ; ; wer
wie ; how, like, as ; A1 ; ; wie
wo ; where ; A1 ; ; wo
woher ; where from ; A2 ; ; woher
wofür ; what for ; B1 ; ; wofür
worauf ; on what ; B1 ; ; worauf
welche ; which, what ; A2 ; ; welche
dass ; that ; A2 ; ; dass
wenn ; if, when ; A2 ; ; wenn
weil ; because ; A2 ; ; weil
bevor ; before ; B1 ; ; bevor
damit ; so that ; B1 ; ; damit
also ; so, then ; A2 ; ; also
dann ; then ; A1 ; ; dann
da ; there, then ; A1 ; ; da
so ; so, as ; A1 ; ; so
auch ; also, too ; A1 ; ; auch
noch ; still, yet, another ; A1 ; ; noch
schon ; already ; A1 ; ; schon
mal ; once, ever, just ; A2 ; ; mal
einmal ; once (nicht einmal: not even) ; A2 ; ; einmal
mehr ; more ; A1 ; ; mehr
viel ; much, a lot ; A1 ; ; viel
fast ; almost ; A2 ; ; fast
sogar ; even ; B1 ; ; sogar
trotzdem ; anyway, all the same ; B1 ; ; trotzdem
einfach ; simply, just ; A2 ; ; einfach
genau ; exactly, right ; A2 ; ; genau
gerade ; just now, right now ; A2 ; ; gerade
direkt ; right, directly ; A2 ; ; direkt
meistens ; mostly ; A2 ; ; meistens
hintereinander ; in a row ; B1 ; ; hintereinander
ja ; yes, well ; A1 ; ; ja
oh ; oh ; A1 ; ; oh
ha ; ha ; A1 ; ; ha
nicht ; not ; A1 ; ; nicht
zu ; to, too ; A1 ; ; zu
zum, zur ; to the ; A1 ; ; zum zur
im ; in the ; A1 ; ; im
ins ; into the ; A1 ; ; ins
am, ans ; at the, to the ; A1 ; ; am ans
aufs ; on the, onto the ; A2 ; ; aufs
durchs ; through the ; A2 ; ; durchs
vom ; from the, of the ; A1 ; ; vom
in ; in, into ; A1 ; ; in
an ; at, on ; A1 ; ; an
auf ; on, up ; A1 ; ; auf
aus ; out, out of, from ; A1 ; ; aus
bei ; at, with, by ; A1 ; ; bei
bis ; until, by ; A1 ; ; bis
durch ; through ; A2 ; ; durch
für ; for ; A1 ; ; für
hinter ; behind ; A2 ; ; hinter
nach ; to, after ; A1 ; ; nach
seit ; since, for ; A2 ; ; seit
unter ; under ; A2 ; ; unter
über ; about, over ; A2 ; ; über
von ; from, of ; A1 ; ; von
vor ; in front of, before, ago ; A2 ; ; vor
wegen ; because of ; B1 ; ; wegen
ab ; off, down (auf und ab: up and down) ; A2 ; ; ab
herum ; around ; B1 ; ; herum
herunter ; down ; B1 ; ; herunter
hinunter ; down ; B1 ; ; hinunter
hoch ; up ; A2 ; ; hoch
rein ; in, inside ; A2 ; ; rein
daran ; about it, in it ; B1 ; ; daran
davon ; from it, of it ; B1 ; ; davon
dafür ; for it ; B1 ; ; dafür
diese ; this, these ; A2 ; ; diese dieser
jede ; each, every ; A2 ; ; jede jeden jeder jedes
ganze ; whole ; A2 ; ; ganze
einzige ; only ; B1 ; ; einzige
letzte ; last (in letzter Zeit: lately) ; B1 ; ; letzter
anderes ; other, else ; A2 ; ; anderes
weit ; far ; A2 ; ; weit
spät ; late ; A1 ; ; spät
lang ; long, for ; A1 ; ; lang
hart ; hard ; A2 ; ; hart
hell ; bright ; A2 ; ; hell
dunkel ; dark ; A1 ; ; dunkel
sauber ; clean ; A2 ; ; sauber sauberer
frisch ; fresh ; A2 ; ; frisch frischer
schön ; beautiful, nice ; A1 ; ; schön schöner schönes
rot ; red ; A1 ; ; rote roten rotes
heute ; today ; A1 ; ; heute
na ; well ; A2 ; ; na
alt ; old ; A1 ;  ; alte alten alter alt
neu ; new ; A1 ;  ; neuer neu
groß ; big ; A1 ; ; großer
klein ; small, little ; A1 ; ; kleinen
grau ; grey ; A2 ; ; graue grauen
seltsam ; strange ; B1 ; ; seltsame seltsamer
wütend ; angry ; B1 ; ; wütend wütender
verrückt ; mad, crazy ; B1 ; ; verrückt
klug ; clever, wise ; A2 ; ; klug
schlimm ; bad ; A2 ; ; schlimm
beste ; best ; A1 ; ; beste
ernst ; serious ; B1 ; ; ernst
vorsichtig ; careful ; A2 ; ; vorsichtig
grummelig ; grumpy ; B1 ; ; grummeliger
aschen ; ashen ; B1 ; ; aschene
doppelt ; double ; B1 ; ; doppelten
beeindruckt ; impressed ; B1 ; ; beeindruckt
verheiratet ; married ; A2 ; ; verheiratet
verletzt ; hurt ; A2 ; ; verletzt
wert ; worth ; B1 ; ; wert
erledigt ; done, finished ; B1 ; ; erledigt
mittags ; at noon ; A2 ; ; mittags
sein ; to be ; A1 ; ; bin bist ist sind sei war
haben ; to have ; A1 ; ; hab habe haben hast hat
werden ; will, to become ; A2 ; ; werde wird wirst
können ; can ; A1 ; ; kann können
müssen ; must, have to ; A1 ; ; müssen
dürfen ; may, to be allowed ; A2 ; ; dürfen
wollen ; to want ; A1 ;  ; willst will
wissen ; to know ; A2 ; ; weiß weißt wissen
kennen ; to know (a person, a place) ; A2 ; ; kenne
gehen ; to go ; A1 ; ; geh gehe geht
kommen ; to come ; A1 ;  ; komm kommen kommt kamen gekommen kommst
sehen ; to see ; A1 ;  ; sieh siehst gesehen sehe sehen sieht
geben ; to give (es gibt: there is) ; A1 ; ; gibt
nehmen ; to take ; A1 ; ; nimm nimmst nimmt genommen
machen ; to make, to do ; A1 ; ; machen gemacht
sagen ; to say ; A1 ; ; sag sagen sagt
tun ; to do ; A2 ; ; tut getan
lassen ; to let, to leave ; A2 ; ; lass
bringen ; to bring ; A1 ; ; bring
brauchen ; to need ; A1 ; ; brauchen brauchst
stehen ; to stand ; A1 ;  ; stehen steht stand stehe
liegen ; to lie, to be (somewhere) ; A2 ;  ; liegt liegst
leben ; to live (am Leben: alive) ; A1 ; ; leben lebt
laufen ; to run, to walk ; A1 ;  ; laufen läufst
fahren ; to go, to sail ; A1 ; ; fahren
essen ; to eat ; A1 ; ; essen
schlafen ; to sleep ; A1 ; ; schlafen
hören ; to hear, to listen ; A1 ;  ; hör hören hört
sprechen ; to speak ; A1 ;  ; sprich spricht
reden ; to talk ; A2 ; ; redet
erzählen ; to tell ; A2 ; ; erzählen
erklären ; to explain ; A2 ; ; erklären
spielen ; to play ; A1 ; ; spielst
helfen ; to help ; A1 ; ; hilf hilft
heilen ; to heal ; B1 ; ; heilen
heiraten ; to marry ; A2 ; ; heiraten
bezahlen ; to pay ; A2 ; ; bezahlen bezahlt
zahlen ; to pay ; A2 ; ; zahlt
verkaufen ; to sell ; A2 ; ; verkaufen
bekommen ; to get ; A2 ; ; bekommen bekommt
schicken ; to send ; A2 ; ; schicken geschickt
schreiben ; to write ; A1 ; ; schreibt
denken ; to think ; A2 ; ; denke
passen ; to fit (aufpassen: to watch out) ; A2 ; ; pass passe passt
passieren ; to happen ; A2 ; ; passiert
stimmen ; to be right ; B1 ; ; stimmt
klingen ; to sound ; B1 ; ; klingt
halten ; to hold, to keep ; A2 ; ; halte
aufhalten ; to stop, to hold up ; B1 ; ; aufgehalten
behalten ; to keep ; B1 ; ; behalt
setzen ; to sit (sich setzen) ; A2 ; ; setz
ausruhen ; to rest ; B1 ; ; ruh
schließen ; to close, to make (peace) ; B1 ; ; schließen
wachsen ; to grow ; A2 ; ; wachsen
brennen ; to burn ; A2 ; ; brennt
anzünden ; to light ; B1 ; ; anzünde
löschen ; to put out ; B1 ; ; lösch
fallen ; to fall ; A2 ;  ; fallen fällt
gehören ; to belong ; A2 ; ; gehören
jagen ; to hunt, to chase ; B1 ;  ; jagt jage
klauen ; to pinch, to steal ; B1 ; ; klauen geklaut
plündern ; to loot ; B1 ; ; plündern
stechen ; to sting ; B1 ; ; stechen
zittern ; to shake ; B1 ; ; zittern
schmollen ; to sulk ; B1 ; ; schmollen
stillstehen ; to stand still ; B1 ; ; stillstehen
weitergehen ; to move along ; A1 ; ; weitergehen
wegbleiben ; to stay away ; B1 ; ; wegbleiben
weglaufen ; to run away ; B1 ; ; weggelaufen
zurückkehren ; to return ; B1 ; ; zurückkehren
zurückkommen ; to come back ; B1 ; ; zurückkommt
hineingehen ; to go in ; B1 ; ; hineingehen
herunterkommen ; to come down ; B1 ; ; heruntergekommen
freimachen ; to clear ; B1 ; ; freigemacht
sich beeilen ; to hurry ; A2 ; ; beeil
sich freuen ; to be glad ; A2 ; ; freuen
sorgen ; to make sure, to look after ; B1 ; ; sorge
verbinden ; to bandage ; B1 ; ; verbindet
urteilen ; to judge ; B1 ; ; urteilst
verwechseln ; to mistake for ; B1 ; ; verwechseln
zertreten ; to trample ; B1 ; ; zertritt
zerschlagen ; to smash ; B1 ; ; zerschlag
schlagen ; to hit, to strike ; A2 ; ; schlag
stecken ; to put (einstecken: to take) ; B1 ; ; steck
tauchen ; to dive ; B1 ; ; tauchst
gewinnen ; to win ; A2 ; ; gewinnst
töten ; to kill ; B1 ; ; getötet
sinken ; to sink ; B1 ; ; sinkt gesunken
trennen ; to separate ; B1 ; ; getrennt
riechen ; to smell ; B1 ; ; gerochen
schaffen ; to manage, to make it ; A2 ; ; geschafft
geraten ; to get into ; B1 ; ; gerätst
versprechen ; to promise ; B1 ; ; versprochen
verbrennen ; to burn ; B1 ; ; verbrannte
lehren ; to teach ; B1 ; ; lehrt
pflücken ; to pick ; B1 ; ; pflücke
nennen ; to call, to name ; B1 ; ; nennen
sich ausbreiten ; to spread ; B1 ; ; breitet
Anführer ; leader ; B1 ; m ; anführer
Aufgabe ; task, job ; A2 ; f ; aufgabe
Augenbrauen ; eyebrows ; B1 ; pl ; augenbrauen
Beete ; flower beds ; B1 ; pl ; beeten
Befehle ; orders ; B1 ; pl ; befehle
Boot ; boat ; A2 ; n ; boot
Boote ; boats ; A2 ; pl ; boote
Bruder ; brother ; A1 ; m ; bruders
Chor ; choir ; B1 ; m ; chor
Dank ; thanks ; A2 ; m ; dank
Dämmerung ; dusk ; B1 ; f ; dämmerung
Ende ; end ; A2 ; n ; ende
Flut ; high tide ; B1 ; f ; flut
Frieden ; peace ; B1 ; m ; frieden
Förster ; foresters ; B1 ; pl ; förster
Füße ; feet ; A1 ; pl ; füßen
Fuß ; foot ; A1 ; m ; fuß
Geschichte ; story ; A2 ; f ; geschichte
Gezeiten ; tides ; B1 ; pl ; gezeiten
Groll ; grudge ; B1 ; m ; groll
Hafengebühren ; harbour dues ; B1 ; pl ; hafengebühren
Hafenkapelle ; harbour chapel ; B1 ; f ; hafenkapelle
Haus ; house (nach Hause: home) ; A1 ; n ; haus hause
Heuboden ; hayloft ; B1 ; m ; heuboden
Jahre ; years ; A1 ; pl ; jahren
Kai ; quay ; B1 ; m ; kais
Kapitel ; chapter ; A2 ; n ; kapitel
Kapuzen ; hoods ; B1 ; pl ; kapuzen
Kerl ; fellow ; B1 ; m ; kerl
Keule ; club ; A2 ; f ; keule
Klatsch ; gossip ; B1 ; m ; klatsch
Klinge ; blade ; B1 ; f ; klinge
Kloster ; abbey ; A2 ; n ; kloster
Korn ; grain ; A2 ; n ; korns
Goldhügel ; gold hills ; B1 ; pl ; goldhügeln
namens ; named, called ; B1 ;  ; namens
Küste ; coast ; A2 ; f ; küste
Laternenscheiben ; lantern panes ; B1 ; pl ; laternenscheiben
Lohn ; pay ; B1 ; m ; lohn
Mann ; man ; A1 ; m ; mannes
Menschen ; people ; A2 ; pl ; menschen
Mittagessen ; lunch ; A1 ; n ; mittagessen
Name ; name ; A1 ; m ; name
Osten ; east ; A2 ; m ; osten
Panik ; panic ; B1 ; f ; panik
Pfennig ; penny ; B1 ; m ; pfennig
Plan ; plan ; A2 ; m ; plan
Rekrut ; recruit ; B1 ; m ; rekrut rekrutin
Reihen ; rows ; B1 ; pl ; reihen
Rest ; rest ; A2 ; m ; rest
Rohling ; brute ; B1 ; m ; rohling
Salbei ; sage ; B1 ; m ; salbei
Sammler ; gatherers ; B1 ; pl ; sammler
Schals ; scarves ; B1 ; pl ; schals
Schatz ; treasure, dear ; B1 ; m ; schatz
Schläge ; blows ; B1 ; pl ; schläge
Schuld ; fault ; B1 ; f ; schuld
Spaß ; fun ; A2 ; m ; spaß
Spitze ; point ; B1 ; f ; spitze
Stiefel ; boots ; A2 ; pl ; stiefel
Stück ; piece ; A2 ; n ; stück
Tag ; day ; A1 ; m ; tagen
Tal ; valley ; A2 ; n ; tal
Tasse ; cup ; A1 ; f ; tasse
Teufel ; devils ; B1 ; pl ; teufel
Versteck ; hideout ; B1 ; n ; versteck
Wald ; wood, forest ; A1 ; m ; waldes
Weile ; while ; B1 ; f ; weile
Wracks ; wrecks ; B1 ; pl ; wracks
Zeit ; time ; A1 ; f ; zeit
Paladin ; paladin ; A2 ; m ; paladin paladinin
Tunnelboss ; Tunnel-boss ; A2 ; m ; tunnelboss
Irrlicht ; will-o'-the-wisp ; B1 ; n ; irrlicht
alle ; all, everyone ; A1 ; ; alle
Bauer ; farmer, pawn (chess) ; A1 ; m ; bauer bauern
Dame ; lady, queen (chess) ; A2 ; f ; dame
Springer ; jumper, knight (chess) ; B1 ; m ; springer
Läufer ; runner, bishop (chess) ; B1 ; m ; läufer
Turm ; tower, rook (chess) ; A2 ; m ; turm
Großmeister ; grandmaster ; B1 ; m ; großmeister
Zug ; move, train ; A2 ; m ; zug züge
Zugzwang ; zugzwang: having to move when every move hurts ; C1 ; m ; zugzwang
Woche ; week ; A1 ; f ; woche
Brandwoche ; Fire Week ; B1 ; f ; brandwoche
Eisenwoche ; Iron Week ; B1 ; f ; eisenwoche
Flutwoche ; Flood Week ; B1 ; f ; flutwoche
Glückswoche ; Lucky Week ; B1 ; f ; glückswoche
Blutmond ; blood moon ; B1 ; m ; blutmond
still ; quiet, silent ; A2 ; ; stille
Donar ; Donar, the thunder god ; B1 ; m ; donar
diesmal ; this time ; A2 ; ; diesmal
Fehler ; mistake ; A1 ; m ; fehler
Geduld ; patience ; B1 ; f ; geduld
Hammer ; hammer ; A2 ; m ; hammer
heiß ; hot ; A1 ; ; heiß
Jahr ; year ; A1 ; n ; jahren
kalt ; cold ; A1 ; ; kalt kälter
Kampf ; fight ; A2 ; m ; kampf
kämpfen ; to fight ; A2 ; ; kämpfe
kosten ; to cost ; A1 ; ; kostet
müde ; tired ; A1 ; ; müde
schnell ; fast ; A1 ; ; schnell
Sonne ; sun ; A1 ; f ; sonne
Sprung ; jump, leap ; B1 ; m ; sprung
voraus ; ahead ; B1 ; ; voraus
warten ; to wait ; A1 ; ; warte
Waffe ; weapon ; A2 ; f ; waffe
wohin ; where to ; A1 ; ; wohin
zehn ; ten ; A1 ; ; zehn
ziehen ; to pull, to move (a piece) ; A2 ; ; zieht
zuerst ; first ; A2 ; ; zuerst
"""

# People and places in the German lines: left in plain ink, never coloured.
NAMES = set("anselm benedikt bruin dornfeld eschbachs hedwig jörg knut knuts goldberg liesl möwenspitz mühlbach "
            "ranna rod ruprecht ubbo venn venns walburga".split())


def build_lexicon():
    """Rows to entries; rows naming a WORDS entry add their forms to it instead."""
    by_de = {}
    for e in WORDS:
        by_de.setdefault(e["de"], e)
    out = []
    for row in LEXICON_ROWS.strip().splitlines():
        de, gloss, cefr, g, forms = [x.strip() for x in row.split(";")]
        forms = forms.split()
        if de in by_de:
            word = by_de[de]
            word["forms"] = sorted(set(word.get("forms", [])) | set(forms))
            continue
        out.append({"de": de, "gloss": gloss, "cefr": cefr, "g": g, "forms": forms})
    return out


LOOKUP = os.path.join(ROOT, "tools", "german_lookup.json")
FREQ_URL = "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/de/de_50k.txt"
FREQ_SOURCE = ("Ranks: FrequencyWords by Hermit Dave, German subtitles 2018 (OpenSubtitles), content CC BY-SA 4.0, "
               "https://github.com/hermitdave/FrequencyWords. IPA: espeak-ng (raw here; tidied by tools/build_german.py).")
# Clusters a stress mark may move in front of inside a word (German syllable onsets), longest first.
ONSETS = sorted("ʃtr ʃpr ʃpl tsv pfl pfr ʃt ʃp ʃl ʃm ʃn ʃr ʃv ts pf tʃ dʒ br bl dr fr fl ɡr ɡl kr kl kn kv pr pl tr "
                "ʁ ʃʁ bʁ dʁ fʁ ɡʁ kʁ pʁ tʁ ʃtʁ ʃpʁ pfʁ".split() + list("bdfɡhjklmnprstvzʃçxŋʒ"), key=len, reverse=True)
VOWELS = set("aeiouyøœɛɪʊɔəɐɜæɑʏ")


def tidy_ipa(ipa):
    """espeak-ng's German IPA in dictionary style: stress marks before the syllable (espeak puts them before the
    vowel), ʁ for r, a for ɑ, ɔʏ for eu, ɐ for a final -er, and the short ü and ö as ʏ and œ."""
    ipa = ipa.replace("ɜ", "ɐ").replace("ɑ", "a").replace("ɔø", "ɔʏ").replace("ɾ", "ʁ").replace("r", "ʁ")
    ipa = re.sub("y(?!ː)", "ʏ", ipa)
    ipa = re.sub("ø(?!ː)", "œ", ipa)
    out = []
    for word in ipa.split():
        chars = list(word)
        i = 0
        while i < len(chars):
            if chars[i] in "ˈˌ":
                mark = chars.pop(i)
                j = i
                if not any(ch in VOWELS for ch in chars[:i]):
                    j = 0                                    # first syllable: before the whole onset
                else:
                    before = "".join(chars[:i])
                    for on in ONSETS:
                        if before.endswith(on) and len(before) > len(on):
                            j = i - len(on)
                            break
                chars.insert(j, mark)
                i += 1
            i += 1
        out.append("".join(chars))
    return " ".join(out)

# Where espeak-ng gets it wrong (mostly compounds, loanwords and long o in Kloster): dictionary pronunciations.
IPA_FIX = {
    # Combat names
    "Durchatmen": "ˈdʊʁçˌʔaːtmən", "Ansturm": "ˈanˌʃtʊʁm", "Klingensturm": "ˈklɪŋənˌʃtʊʁm", "Urteil": "ˈʊʁtaɪl", "Richtspruch": "ˈʁɪçtˌʃpʁʊx",
    "Donnerurteil": "ˈdɔnɐˌʔʊʁtaɪl", "Sturmschlag": "ˈʃtʊʁmˌʃlaːk", "Bindende Wurzeln": "ˈbɪndəndə ˈvʊʁtsəln",
    "Turm": "tʊʁm", "Steinwurf": "ˈʃtaɪnˌvʊʁf", "Einsturz": "ˈaɪnˌʃtʊʁts", "verwurzelt": "fɛʁˈvʊʁtsəlt",
    "Steingolem": "ˈʃtaɪnˌɡoːləm", "Gegenzauber": "ˈɡeːɡənˌtsaʊbɐ", "Drohschrei": "ˈdʁoːˌʃʁaɪ",
    "Alraunenschrei": "ˈalʁaʊnənˌʃʁaɪ", "Schreckensbär": "ˈʃʁɛkənsˌbɛːʁ", "Staubschakal": "ˈʃtaʊpʃaˌkaːl",
    "Aschenmagier": "ˈaʃənˌmaːɡi̯ɐ", "Kobold-Stollenboss": "ˈkoːbɔltˌʃtɔlənˌbɔs",
    "Kapitänin der Roten Laterne": "kapiˈtɛːnɪn dɛʁ ˈʁoːtən laˈtɛʁnə",
    "Schläger der Roten Laterne": "ˈʃlɛːɡɐ dɛʁ ˈʁoːtən laˈtɛʁnə", "Frostbarriere": "ˈfʁɔstbaˌʁi̯eːʁə",
    "Handauflegen": "ˈhantʔaʊfˌleːɡən", "Raserei": "ʁaːzəˈʁaɪ", "Zurechtweisung": "tsuˈʁɛçtˌvaɪzʊŋ",
    "Staubreich-Räuber": "ˈʃtaʊpʁaɪçˌʁɔʏbɐ", "Schildstoß": "ˈʃɪltˌʃtoːs", "Feuerstoß": "ˈfɔʏɐˌʃtoːs",
    "Nesselstich": "ˈnɛsəlˌʃtɪç", "Sonnenstrahl": "ˈzɔnənˌʃtʁaːl", "Niederstrecken": "ˈniːdɐˌʃtʁɛkən",
    "Frostring": "ˈfʁɔstˌʁɪŋ", "Chornovize": "ˈkoːɐ̯noˌviːtsə", "Glutschlag": "ˈɡluːtˌʃlaːk",
    "Blutrausch": "ˈbluːtˌʁaʊʃ", "Grabhieb": "ˈɡʁaːpˌhiːp", "Hinrichtung": "ˈhɪnˌʁɪçtʊŋ",
    "Leuchtturm": "ˈlɔʏçtˌtʊʁm", "durch": "ˈdʊʁç", "durchs": "ˈdʊʁçs", "urteilen": "ˈʊʁtaɪlən",
    "Magier": "ˈmaːɡi̯ɐ", "Stadttor": "ˈʃtatˌtoːʁ", "Laterne": "laˈtɛʁnə", "Laternen": "laˈtɛʁnən",
    "Rote Laterne": "ˈʁoːtə laˈtɛʁnə", "Rote Laternen": "ˈʁoːtə laˈtɛʁnən", "die Roten Laternen": "diː ˈʁoːtən laˈtɛʁnən",
    "Laternenscheiben": "laˈtɛʁnənˌʃaɪbən", "Lampenöl": "ˈlampənˌʔøːl", "Brennnesseltee": "ˈbʁɛnnɛsəlˌteː",
    "Mittagessen": "ˈmɪtaːkˌʔɛsən", "Mittsommer": "ˈmɪtˌzɔmɐ", "Kapitänin": "kapiˈtɛːnɪn",
    "Küstenstraße": "ˈkʏstənˌʃtʁaːsə", "Oststraße": "ˈɔstˌʃtʁaːsə", "Fischeintopf": "ˈfɪʃʔaɪnˌtɔpf",
    "Hafenkapelle": "ˈhaːfənkaˌpɛlə", "Hafengebühren": "ˈhaːfənɡəˌbyːʁən", "Kloster": "ˈkloːstɐ",
    "Klosterkeller": "ˈkloːstɐˌkɛlɐ", "Klostergarten": "ˈkloːstɐˌɡaʁtən", "Klosterhof": "ˈkloːstɐˌhoːf",
    "Dämmerung": "ˈdɛməʁʊŋ", "grummelig": "ˈɡʁʊməlɪç", "Paladin": "ˈpaladiːn", "vorsichtig": "ˈfoːʁzɪçtɪç",
    "verheiratet": "fɛʁˈhaɪʁaːtət", "heiraten": "ˈhaɪʁaːtən", "hintereinander": "ˌhɪntɐʔaɪˈnandɐ",
    "beeindruckt": "bəˈʔaɪndʁʊkt", "sich beeilen": "zɪç bəˈʔaɪlən", "einfach": "ˈaɪnfax", "einmal": "ˈaɪnmaːl",
    "zurückkehren": "tsuˈʁʏkkeːʁən", "zurückkommen": "tsuˈʁʏkkɔmən", "Kapitel": "kaˈpɪtəl", "Kapuzen": "kaˈpuːtsən",
    "Rekrut": "ʁeˈkʁuːt", "Rekrutin": "ʁeˈkʁuːtɪn", "Salbei": "ˈzalbaɪ", "Förster": "ˈfœʁstɐ", "Vögtin": "ˈføːktɪn",
    "Panik": "ˈpaːnɪk", "etwas": "ˈɛtvas", "wachsen": "ˈvaksən", "Waldweg": "ˈvaltˌveːk", "Bergwerk": "ˈbɛʁkˌvɛʁk",
    "vierhundert": "ˈfiːʁˌhʊndɐt", "vierzig": "ˈfɪʁtsɪç", "wofür": "voˈfyːʁ", "woher": "voˈheːʁ", "worauf": "voˈʁaʊf",
    "damit": "daˈmɪt", "daran": "daˈʁan", "davon": "daˈfɔn", "dafür": "daˈfyːʁ", "sogar": "zoˈɡaːʁ", "also": "ˈalzo",
    "direkt": "diˈʁɛkt", "hallo": "haˈloː", "Familie": "faˈmiːli̯ə", "Monat": "ˈmoːnat", "vor": "ˈfoːʁ",
    "er": "ˈeːʁ", "der, die, das": "deːʁ, diː, das", "mir, mich": "miːʁ, mɪç", "dich, dir": "dɪç, diːʁ",
    "zum, zur": "tsʊm, tsuːʁ", "am, ans": "am, ans", "ihn, ihm": "iːn, iːm", "Großvater": "ˈɡʁoːsˌfaːtɐ",
    "Seekarte": "ˈzeːˌkaʁtə", "Heuboden": "ˈhɔʏˌboːdən", "Wächterin": "ˈvɛçtəʁɪn", "Kriegerin": "ˈkʁiːɡəʁɪn",
    "Magierin": "ˈmaːɡi̯əʁɪn",
}


def lookup_table(tokens, texts):
    """Ranks for `tokens` and IPA for `texts`, from the cache; fetches what's missing."""
    table = {"freq": {}, "ipa": {}}
    if os.path.exists(LOOKUP):
        with open(LOOKUP, encoding="utf-8") as f:
            table.update(json.load(f))
    table["_source"] = FREQ_SOURCE
    need_freq = sorted(t for t in tokens if t not in table["freq"])
    if need_freq:
        print("fetching word frequencies for %d words" % len(need_freq))
        ranks = {}
        with urllib.request.urlopen(FREQ_URL) as r:
            for n, line in enumerate(r.read().decode("utf-8").splitlines(), 1):
                ranks.setdefault(line.split(" ")[0], n)
        for t in need_freq:
            table["freq"][t] = ranks.get(t, 0)
    need_ipa = sorted(t for t in texts if t not in table["ipa"])
    if need_ipa:
        assert shutil.which("espeak-ng"), "espeak-ng is needed for new words' pronunciation (apt install espeak-ng)"
        print("pronouncing %d words with espeak-ng" % len(need_ipa))
        for t in need_ipa:
            raw = subprocess.run(["espeak-ng", "-v", "de", "-q", "--ipa", t.replace(",", "")], capture_output=True,
                                 text=True, check=True).stdout
            table["ipa"][t] = " ".join(raw.split())
    table["freq"] = dict(sorted(table["freq"].items()))
    table["ipa"] = dict(sorted(table["ipa"].items()))
    with open(LOOKUP, "w", encoding="utf-8") as f:
        json.dump(table, f, indent=0, ensure_ascii=False)
        f.write("\n")
    return table


def add_freq_and_ipa(entries):
    """Every entry gets freq (best rank of its forms; a phrase takes its rarest word) and ipa (and ipa_f)."""
    def toks(text):
        return [t.lower() for t in re.findall(r"[A-Za-zÄÖÜäöüß]+", text)]
    tokens, texts = set(), set()
    for e in entries:
        tokens.update(toks(e["de"]))
        tokens.update(e.get("forms", []))
        for k in ("de", "de_f"):
            if k in e:
                texts.add(e[k])
    table = lookup_table(tokens, texts)
    rank = lambda t: table["freq"].get(t, 0) or 10 ** 6
    for e in entries:
        words = toks(e["de"])
        if len(words) > 1 and len(e["de"].split()) > 1 and "," not in e["de"]:
            best = max(rank(t) for t in words)               # "rotes Glas": as common as its rarer word
        else:
            best = min([rank(t) for t in words + e.get("forms", [])])
        e["freq"] = best if best < 10 ** 6 else 0
        e["ipa"] = IPA_FIX.get(e["de"]) or tidy_ipa(table["ipa"][e["de"]])
        if "de_f" in e:
            e["ipa_f"] = IPA_FIX.get(e["de_f"]) or tidy_ipa(table["ipa"][e["de_f"]])
        assert "?" not in e["ipa"] + e.get("ipa_f", ""), "espeak-ng could not say %s: add it to IPA_FIX" % e["de"]


def line_tokens(de):
    """The words of a German line, lower case, with {a|b} choices opened up and {name} left out."""
    de = re.sub(r"\{([^{}|]*)\|([^{}|]*)\}", r"\1 \2", de).replace("{name}", " ")
    return [t.lower() for t in re.findall(r"[A-Za-zÄÖÜäöüß]+", de)]


UI = {
    "Continue ▸": "Weiter ▸", "Continue": "Weiter", "Fight!": "Kämpfen!", "Not yet": "Noch nicht",
    "Your choice": "Deine Wahl", "Quest complete": "Aufgabe erledigt",
    "Your turn": "Du bist dran", "Next:": "Als Nächstes:", "Flee": "Fliehen", "Victory!": "Sieg!", "Victory": "Sieg", "Defeat": "Niederlage", "Retry": "Nochmal", "Round": "Runde",
    "Übung": "Übung", "Check": "Prüfen", "Right!": "Richtig!", "Not quite.": "Nicht ganz.", "Next word": "Nächstes Wort",
    "Done": "Fertig",
}

if __name__ == "__main__":
    for e in WORDS:
        assert e["gloss"] and not any(ch in e["gloss"] for ch in "\\[]?<>|"), "bad gloss for %s" % e["en"]
    lexicon = build_lexicon()
    for e in lexicon:
        assert e["gloss"] and not any(ch in e["gloss"] for ch in "\\[]?<>|"), "bad gloss for %s" % e["de"]
    known = set(NAMES)
    for e in WORDS:
        known.add(e["de"].lower())
        if "de_f" in e:
            known.add(e["de_f"].lower())
        known.update(e.get("forms", []))
    for e in lexicon:
        known.update(e["forms"])
    hall = json.load(open(os.path.join(ROOT, "data", "duel_hall.json"), encoding="utf-8"))
    hall_lines = [d["de"] for d in hall["duellists"].values()] + [b["de"] for b in hall["rival"]["bouts"]]
    hall_lines += [m["de"] for m in hall["modifiers"]] + [t["de"] for t in hall["tiers"]]
    missing = sorted({t for de in [l[1] for l in LINES] + hall_lines for t in line_tokens(de)} - known)
    assert not missing, "words in the German lines with no entry: %s" % " ".join(missing)
    add_freq_and_ipa(WORDS + lexicon)
    out = {
        "words": WORDS,
        "lexicon": lexicon,
        "names": sorted(NAMES),
        "source": FREQ_SOURCE,
        "lines": [{"en": en, "de": de, "cefr": cefr, "at": at} for en, de, cefr, at in LINES],
        "ui": UI,
    }
    path = os.path.join(ROOT, "data", "german.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print("wrote %s: %d words, %d more from the lines, %d lines" % (path, len(WORDS), len(lexicon), len(LINES)))
