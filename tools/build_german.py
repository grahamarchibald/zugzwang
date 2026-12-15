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
Run: python3 tools/build_german.py
"""
import json
import os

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
    w("copper", "Kupfer", "n", cefr="B1"), *wp("hill", "Hügel", "m", "hills", "Hügel", cefr="A2"),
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
    w(r"(?<=the )mine|(?<=Kupferberg )mine", "Bergwerk", "n", cefr="B1", at=3, gloss="mine"),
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
    w("wood road", "Waldweg", "m", at=7), w(r"(?<=the )wood", "Wald", "m", at=7, gloss="wood, forest"),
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
    ("The track up to Kupferberg leaves the road just here.",
     "Der Weg nach Kupferberg geht genau hier von der Straße ab.", "B1", 5),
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
    ("A kobold? They live in the copper hills. They never come this far down.",
     "Ein Kobold? Die leben in den Kupferhügeln. So weit herunter kommen sie nie.", "A2", 0),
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
    ("The kobolds came out of Kupferberg mine a month ago and the miners ran. Now the tunnels belong to them.",
     "Vor einem Monat kamen die Kobolde aus dem Bergwerk von Kupferberg, und die Bergleute sind weggelaufen. "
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
    ("One more job before you go cave-diving. There's a bear in the east of the wood - Old Bruin, the foresters call it.",
     "Noch eine Aufgabe, bevor du in Höhlen tauchst. Im Osten des Waldes lebt ein Bär - die Förster nennen ihn "
     "den alten Bruin.", "B1", 12),
    ("It's been a grumpy old thing for twenty years, but it never killed anyone. Now it's killed two. "
     "Something has driven it mad.",
     "Zwanzig Jahre lang war er ein grummeliger alter Kerl, aber er hat nie jemanden getötet. Jetzt hat er zwei "
     "getötet. Etwas hat ihn verrückt gemacht.", "B1", 12),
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

UI = {
    "Continue ▸": "Weiter ▸", "Continue": "Weiter", "Fight!": "Kämpfen!", "Not yet": "Noch nicht",
    "Your choice": "Deine Wahl", "Quest complete": "Aufgabe erledigt",
}

if __name__ == "__main__":
    for e in WORDS:
        assert e["gloss"] and not any(ch in e["gloss"] for ch in "\\[]?<>|"), "bad gloss for %s" % e["en"]
    out = {
        "words": WORDS,
        "lines": [{"en": en, "de": de, "cefr": cefr, "at": at} for en, de, cefr, at in LINES],
        "ui": UI,
    }
    path = os.path.join(ROOT, "data", "german.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print("wrote %s: %d words, %d lines" % (path, len(WORDS), len(LINES)))
