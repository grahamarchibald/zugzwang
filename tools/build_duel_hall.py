#!/usr/bin/env python3
"""Writes data/duel_hall.json: the Duel Hall in Eisenfurt (ranks, duellists, the rival, weekly modifiers, the
quartermaster's stock).

    python3 tools/build_duel_hall.py

Ranks are named after chess pieces. Everyone joins as a Bauer (pawn). Each tier has three challengers and a
rank-holder: beat the three (any order), then the holder, and you are promoted to the next piece. The last tier is a
single bout against the Großmeister. scripts/core/duel_hall.gd reads this file.

Tier fields: level (offset from the hero's level, capped at the level cap), power (enemy health and damage; a holder
gets HOLDER_POWER on top), careless (how often they make a random move), gear (Playtest gear: story or shop),
marken (first win; a holder pays double).
Duellist fields: name, tier, holder, class, spec, style (DuelAI personality), look (paper doll), de/en (what they say
before the bout, German with English), win (their line when they beat you), lose (when you beat them).
The German lines are checked word by word against data/german.json by tools/build_german.py.
"""
import collections
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "data", "duel_hall.json")

TIERS = [
    {"id": "bauer", "de": "Bauer", "en": "Pawn", "level": -1, "power": 0.85, "careless": 0.3, "gear": "story", "marken": 10},
    {"id": "springer", "de": "Springer", "en": "Knight", "level": 0, "power": 0.88, "careless": 0.18, "gear": "story", "marken": 15},
    {"id": "laeufer", "de": "Läufer", "en": "Bishop", "level": 0, "power": 0.96, "careless": 0.08, "gear": "story", "marken": 20},
    {"id": "turm", "de": "Turm", "en": "Rook", "level": 1, "power": 0.97, "careless": 0.03, "gear": "shop", "marken": 25},
    {"id": "dame", "de": "Dame", "en": "Queen", "level": 1, "power": 1.0, "careless": 0.0, "gear": "shop", "marken": 30},
    {"id": "grossmeister", "de": "Großmeister", "en": "Grandmaster", "level": 1, "power": 1.0, "careless": 0.0, "gear": "shop",
     "marken": 60},
]
HOLDER_POWER = 0.04
RIVAL_POWER = 0.03
RIVAL_MARKEN = 15
PRACTICE_MARKEN = 3
WEEKLY_MARKEN = 20


def look(skin, hair, build="m", style="short", beard="none"):
    return {"skin": skin, "hair": hair, "build": build, "hair_style": style, "beard": beard}


def d(name, tier, cls, spec, style, lk, de, en, win, lose, holder=False):
    return {"name": name, "tier": tier, "holder": holder, "class": cls, "spec": spec, "style": style, "look": lk,
            "de": de, "en": en, "win": win, "lose": lose}


D = collections.OrderedDict()
# ------------------------------------------------------------------ Bauer (pawns)
D["hannes"] = d("Hannes Kiesel", 0, "warrior", "", "aggressive", look("#e8c39e", "#a0622c", style="cropped"),
                "Ich bin neu hier. Du auch?", "I'm new here. You too?",
                "Ha! My first win in the hall. I'm telling my mother.", "Fair. You hit like a cart.")
D["mira"] = d("Mira Holt", 0, "mage", "", "burst", look("#f1d2b6", "#2a1d14", "f", "ponytail"),
              "Feuer ist schnell. Bist du schnell?", "Fire is quick. Are you quick?",
              "Too slow, Warden.", "Quicker than me. Noted.")
D["bruno"] = d("Bruno Specht", 0, "paladin", "", "turtle", look("#c99872", "#5a3a22", beard="full"),
               "Mein Schild ist alt, aber gut.", "My shield is old, but good.",
               "The old shield holds!", "Hm. I need a new shield.")
D["greta"] = d("Greta Pfand", 0, "warrior", "berserker", "aggressive", look("#d9b08c", "#8a2a1e", "f", "braid"),
               "Die Bauern gehören mir.", "The pawns belong to me.",
               "Back to the end of the line, pawn.", "Take the pawns, then. Mind they don't take you.", holder=True)
# ------------------------------------------------------------------ Springer (knights)
D["lutz"] = d("Lutz Haber", 1, "warrior", "hunter:blade", "aggressive", look("#e0b892", "#5a3a22", beard="stubble"),
              "Ein Sprung, und du liegst.", "One jump, and you're down.",
              "Sideways and over. Every time.", "You saw the jump coming.")
D["sabine"] = d("Sabine Raue", 1, "mage", "hearthfire", "burst", look("#e8c39e", "#c0803a", "f", "long"),
                "Es wird heiß hier.", "It's getting hot in here.",
                "Mind the embers on your way out.", "I'll bank the fire. For now.")
D["otto"] = d("Otto Steg", 1, "paladin", "donar", "aggressive", look("#c99872", "#ecd9a0", beard="short"),
              "Donar hört mich.", "Donar hears me.",
              "The thunder agrees with me.", "Donar is busy today, it seems.")
D["konrad"] = d("Ritter Konrad", 1, "paladin", "hospitaller", "turtle", look("#d9b08c", "#9a9a9a", beard="moustache"),
                "Geduld ist meine Waffe.", "Patience is my weapon.",
                "Patience, Warden. It always wins in the end.", "More patient than I am. I didn't think that possible.",
                holder=True)
# ------------------------------------------------------------------ Läufer (bishops)
D["agathe"] = d("Agathe Kreuz", 2, "mage", "frost", "control", look("#f1d2b6", "#e8e4dc", "f", "short"),
                "Kalt. Und dann kälter.", "Cold. And then colder.",
                "Stay frozen a while. It suits you.", "You thawed faster than I planned.")
D["veit"] = d("Veit Lerch", 2, "warrior", "shieldwall", "turtle", look("#9a6a46", "#2a1d14", beard="full"),
              "Du kommst nicht durch.", "You won't get through.",
              "Told you. Nobody gets through.", "Through, then. Shut the gate behind you.")
D["imma"] = d("Schwester Imma", 2, "paladin", "sunpriest", "balanced", look("#e8c39e", "#d8b468", "f", "braid"),
              "Die Sonne sieht alles.", "The sun sees everything.",
              "The sun saw that one too.", "The sun is kind to you today.")
D["wendt"] = d("Magister Wendt", 2, "mage", "rootwitch", "control", look("#e0b892", "#9a9a9a", beard="full"),
               "Ich sehe drei Züge voraus.", "I see three moves ahead.",
               "Three moves. As I said.", "Four moves ahead, then. I shall study.", holder=True)
# ------------------------------------------------------------------ Turm (rooks)
D["arnulf"] = d("Arnulf Stein", 3, "warrior", "shieldwall", "turtle", look("#c99872", "#7a4a2a", beard="short"),
                "Ein Turm fällt nicht.", "A rook does not fall.",
                "Stone stands. Stone always stands.", "So stone can fall. Who knew.")
D["frieda"] = d("Frieda Asch", 3, "mage", "hearthfire", "aggressive", look("#d9b08c", "#2a1d14", "f", "cropped"),
                "Am Ende brennt alles.", "In the end, everything burns.",
                "Ash to ash, Warden.", "Not everything burns, it turns out.")
D["gunther"] = d("Gunther Wall", 3, "paladin", "donar", "burst", look("#e8c39e", "#5a3a22", beard="full"),
                 "Der Hammer spricht.", "The hammer speaks.",
                 "The hammer has spoken.", "The hammer has nothing more to say.")
D["odila"] = d("Wehrmeisterin Odila", 3, "warrior", "berserker", "aggressive", look("#9a6a46", "#e8e4dc", "f", "bun"),
               "Ich stehe hier seit zehn Jahren.", "I have stood here for ten years.",
               "Ten years, and you thought you'd move me?", "Ten years. Then you. Take the rook's tower, Warden.",
               holder=True)
# ------------------------------------------------------------------ Dame (queens)
D["isolde"] = d("Isolde Fahr", 4, "mage", "frost", "control", look("#f1d2b6", "#ecd9a0", "f", "long"),
                "Jeder Zug ist ein Fehler.", "Every move is a mistake.",
                "You see? Every one.", "Not every move, then. Only mine.")
D["eckhart"] = d("Eckhart Lind", 4, "paladin", "hospitaller", "turtle", look("#e0b892", "#a0622c", beard="moustache"),
                 "Ich werde nicht müde.", "I do not get tired.",
                 "I could go all night.", "...Perhaps a little tired.")
D["ragna"] = d("Ragna Wolff", 4, "warrior", "hunter", "aggressive", look("#d9b08c", "#c0803a", "f", "braid"),
               "Ich jage. Du läufst.", "I hunt. You run.",
               "Run faster next time.", "The hunter goes home hungry.")
D["rote_dame"] = d("Die Rote Dame", 4, "mage", "hearthfire", "burst", look("#e8c39e", "#8a2a1e", "f", "long"),
                   "Die Dame zieht, wohin sie will.", "The queen moves wherever she likes.",
                   "Anywhere I like. Including over you.", "A queen for a queen. The board is yours.", holder=True)
# ------------------------------------------------------------------ Großmeister
D["aurel"] = d("Großmeister Aurel", 5, "warrior", "shieldwall", "balanced", look("#e0b892", "#e8e4dc", beard="full"),
               "Zugzwang. Jeder Zug kostet dich.", "Zugzwang. Every move costs you.",
               "Every move, Warden. Come back when you have a better one.",
               "Well played. The chair is yours, Großmeister. Sit in it badly and I will be back.", holder=True)

# ------------------------------------------------------------------ the rival
# Falk came down the river on the same barge. His class is never yours (RIVAL_CLASS); his spec grows by tier.
RIVAL = {
    "id": "falk", "name": "Falk Treidler", "style": "balanced", "look": look("#d9b08c", "#5a3a22", style="cropped",
                                                                             beard="stubble"),
    "class_for": {"warrior": "paladin", "paladin": "mage", "mage": "warrior", "wanderer": "warrior"},
    "spec_for": {"warrior": "hunter", "paladin": "donar", "mage": "frost"}, "pick_for": {"warrior": 1, "paladin": 0, "mage": 2},
    "bouts": [
        {"de": "Nur einer von uns.", "en": "Only one of us.",
         "intro": "Falk. I came down the river on the same barge as you. Only one of us makes Springer first.",
         "win": "Lucky me. See you at the next rank, if you get there.", "lose": "Lucky you. See you at the next rank."},
        {"de": "Ich kämpfe für meinen Vater.", "en": "I fight for my father.",
         "intro": "My father hauled barges up this river for thirty years. The Marken from this ladder will buy him his own.",
         "win": "One more barge plank for Father.", "lose": "Father can wait a week. He's waited thirty years."},
        {"de": "Diesmal denke ich zuerst.", "en": "This time I think first.",
         "intro": "The Bishops fight with their heads. I've been watching them. And you.",
         "win": "Thinking first. It works.", "lose": "Thinking first. Still learning."},
        {"de": "Ich warte nicht mehr.", "en": "I'm not waiting any more.",
         "intro": "They say a Rook never moves first. I've stopped waiting for my turn.",
         "win": "There. My turn.", "lose": "Fine. Your turn. Again."},
        {"de": "Heute sehen alle zu.", "en": "Today everyone is watching.",
         "intro": "Two Queens on one board. The hall has never seen it. Let's give them something to remember.",
         "win": "They'll remember that.", "lose": "They'll remember that. Mostly you."},
        {"de": "Dieser Kampf ist nur für mich.", "en": "This fight is just for me.",
         "intro": "I bought Father his barge last week. This one isn't for him. It's for me.",
         "win": "Mine. Just this once.",
         "lose": "You'll take the chair. Good. I'd rather lose it to you than to anyone."},
    ],
}

# ------------------------------------------------------------------ weekly modifiers
# Changes every Monday (by the real date). mods are added to both fighters' talent mods; potions overrides the limit.
MODIFIERS = [
    {"id": "brandwoche", "de": "Brandwoche", "en": "Fire Week", "desc": "Every hit deals 20% more damage, yours and theirs.",
     "mods": {"difficulty_damage_pct": 0.2}},
    {"id": "eisenwoche", "de": "Eisenwoche", "en": "Iron Week", "desc": "No potions in the ring.", "potions": 0},
    {"id": "stille", "de": "Stille Woche", "en": "Quiet Week", "desc": "Interrupts come back a turn sooner.",
     "mods": {"skill_cooldown": {"pummel": -1, "rebuke": -1, "counterspell": -1, "shield_bash": -1, "hammer_of_justice": -1}}},
    {"id": "blutmond", "de": "Blutmond", "en": "Blood Moon", "desc": "Every hit heals the attacker for 10% of the damage.",
     "mods": {"lifesteal": 0.1}},
    {"id": "glueckswoche", "de": "Glückswoche", "en": "Lucky Week", "desc": "+10% critical strike chance for both of you.",
     "mods": {"crit": 10}},
    {"id": "flutwoche", "de": "Flutwoche", "en": "Tide Week", "desc": "Rage, Mana and Energy come back 4 a turn faster.",
     "mods": {"resource_regen": 4}},
]

# ------------------------------------------------------------------ the quartermaster
# Which option of each specialisation row a duellist took (0..2). Chosen with the ring sim: the pick of each spec
# whose win rate is nearest the spec's average, so a tier's power alone sets how hard its duellists are.
PICKS = {"greta": 0, "lutz": 1, "sabine": 2, "otto": 0, "konrad": 1, "agathe": 2, "veit": 1, "imma": 1, "wendt": 1, "arnulf": 1, "frieda": 2, "gunther": 0, "odila": 0, "isolde": 2, "eckhart": 1, "ragna": 2, "rote_dame": 2, "aurel": 0}

# Ring tuning by class: hero against hero is not hero against monster (a mage's magic goes round a warrior's armour,
# a paladin heals through a duel), so in the hall each class gets these health / damage / healing adjustments, applied
# to the hero and to duellists of that class alike. Tuned with a class-against-class sim at level 10 (every spec
# pairing, both sides played by the AutoPilot): each class wins about half its bouts across all opponents.
RING_CLASS = {
    "warrior": {"hp": 0.3, "damage": 0.2},
    "paladin": {"hp": 0.05, "damage": 0.1, "heal": -0.3},
    "mage": {"hp": 0.0, "damage": -0.2},
}
# On top of the class: by specialisation (the turtles, Shieldwall and Hospitaller, would otherwise never lose a duel).
# Tuned spec against spec (each spec at all three talent picks, 27 builds against 27) until every spec wins about
# half its bouts.
RING_SPEC = {
    "shieldwall": {"hp": 0.01, "damage": 0.01},
    "berserker": {"hp": -0.25, "damage": -0.25},
    "hunter": {"hp": 0.05, "damage": 0.05},
    "hunter:blade": {"hp": -0.04, "damage": -0.04},
    "donar": {"hp": 0.19, "damage": 0.19},
    "hospitaller": {"hp": 0.03, "damage": 0.03},
    "sunpriest": {"hp": 0.07, "damage": 0.07},
    "rootwitch": {"hp": -0.14, "damage": -0.14},
    "hearthfire": {"hp": 0.2, "damage": 0.2},
    "frost": {"hp": 0.16, "damage": 0.16},
}

# Hall items live in data/items.json (no shop); here: price in Marken and the rank needed to buy.
STOCK = [
    {"item": "health_potion", "marken": 6, "rank": 0},
    {"item": "bauernstolz", "marken": 25, "rank": 0},
    {"item": "springergabel", "marken": 45, "rank": 1},
    {"item": "laeuferkreuz", "marken": 60, "rank": 2},
    {"item": "turmwall", "marken": 80, "rank": 3},
    {"item": "damenstab", "marken": 100, "rank": 4},
    {"item": "grossmeistermantel", "marken": 140, "rank": 5},
]


def build():
    tiers = [dict(t, title="%s of Eisenfurt" % t["de"]) for t in TIERS]
    for i in range(len(TIERS)):
        ids = [k for k, v in D.items() if v["tier"] == i]
        holders = [k for k in ids if D[k]["holder"]]
        assert len(holders) == 1, "tier %d needs one holder" % i
        assert len(ids) == (1 if i == len(TIERS) - 1 else 4), "tier %d has %d duellists" % (i, len(ids))
        tiers[i]["challengers"] = [k for k in ids if not D[k]["holder"]]
        tiers[i]["holder"] = holders[0]
    for k, p in PICKS.items():
        D[k]["pick"] = p
    # The Großmeister studies you and picks his weapon: a build per hero class (class, spec, talent pick), chosen with
    # the ring sim so the last bout is about as hard whichever class you play.
    # The Red Lady burns paladins out with her default build (8% hero wins): against them she trades burst for Long Burn.
    D["rote_dame"]["build_for"] = {"paladin": ["mage", "hearthfire", 1]}
    D["aurel"]["build_for"] = {"warrior": ["warrior", "hunter", 1], "paladin": ["warrior", "shieldwall", 0],
                               "mage": ["mage", "frost", 2], "wanderer": ["warrior", "shieldwall", 0]}
    assert len(RIVAL["bouts"]) == len(TIERS)
    out = collections.OrderedDict([
        ("tiers", tiers), ("holder_power", HOLDER_POWER), ("rival_power", RIVAL_POWER), ("rival_marken", RIVAL_MARKEN),
        ("practice_marken", PRACTICE_MARKEN), ("challengers_needed", 2), ("weekly_marken", WEEKLY_MARKEN), ("ring_class", RING_CLASS), ("ring_spec", RING_SPEC),
        ("duellists", D), ("rival", RIVAL), ("modifiers", MODIFIERS), ("stock", STOCK),
    ])
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(out, fh, indent=1, ensure_ascii=False)
        fh.write("\n")
    print("wrote %s: %d tiers, %d duellists, %d modifiers" % (os.path.relpath(OUT), len(tiers), len(D), len(MODIFIERS)))


if __name__ == "__main__":
    build()
