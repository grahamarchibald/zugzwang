#!/usr/bin/env python3
"""Builds data/maps.json: the side-on exploration screens (exits, doors, NPCs, roaming foes).

    python3 tools/build_world.py

Every screen is one painting (art/scenes/<id>.svg, painted by tools/make_scenes.py, which reads the door rectangles
below so the painted doorways line up). Positions are in canvas pixels on the 1280 x 900 painting: x runs left to
right, y down; characters stand on the floor band (y ~640..790 by default) and walk anywhere inside `floor`.

Exits: "left" / "right" are the screen edges; "door" is a clickable rectangle [x, y, w, h] (a doorway, a stair, a
track). Where you arrive is worked out from the way back: through the other screen's matching door, or at its edge.
"requires" lists quests that must be done before the exit opens; "locked" is what the game says until then.

Story battles live in data/story.json ("map" = screen id, "at" = [x, y] on that screen). Unit tests check that every
NPC, foe, battle spot and door stands on (or reaches) the floor and that every screen can be reached.
"""
import collections
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "data", "maps.json")
CANVAS = [1280, 900]
FLOOR = [40, 640, 1240, 790]      # x0, y0, x1, y1: where characters may stand


def look(**kw):
    return kw


HALE = look(armor="plate", body="#7d8790", trim="#3d6b9a", helm="helm", main="sword", main_color="#c8ccd0", off="shield",
            off_color="#3d6b9a", skin="#d9b08c", hair="#4a3020", beard="moustache")
BENET = look(armor="cloth", body="#e4dccb", trim="#c9a24f", helm="bald", skin="#e8c39e", hair="#9a9a9a")
WENNA = look(armor="cloth", body="#6a7a52", trim="#e4dccb", helm="scarf", skin="#f1d2b6", hair="#a0622c", build="f",
             hair_style="braid")
ALDO = look(armor="cloth", body="#8a7a62", trim="#c9a24f", helm="bald", skin="#e0b892", hair="#5a3a22")
MAREN = look(armor="cloth", body="#5a6e8a", trim="#d0c080", skin="#e8c39e", hair="#8a8a8a", build="f", hair_style="low_bun")
PELL = look(armor="leather", body="#3e5a6a", trim="#c0b080", helm="none", skin="#c99872", hair="#d0d0d0", beard="full",
            hair_style="swept_back")
DOBBS = look(armor="cloth", body="#8a5a3a", trim="#e0d0a0", helm="bald", skin="#e8c39e", hair="#5a3a22", beard="short")
TULL = look(armor="leather", body="#7a5a3a", trim="#a08050", helm="straw", skin="#c99872", hair="#5a3a22", beard="short")
HESTER = look(armor="cloth", body="#7a4a5a", trim="#d0b090", helm="scarf", skin="#e8c39e", hair="#bcbcbc", build="f",
              hair_style="bun")
TAMSIN = look(armor="cloth", body="#b07a8a", trim="#f0e0c0", skin="#f1d2b6", hair="#c08040", build="f", hair_style="half_up")
ROB = look(armor="leather", body="#5a6a8a", trim="#c0a070", skin="#d9b08c", hair="#2a1d14", hair_style="tousled")
EDDA = look(armor="cloth", body="#9a6a4a", trim="#a04a3a", helm="scarf", skin="#e8c39e", hair="#5a3a22", build="f",
            hair_style="long")
CORRIE = look(armor="cloth", body="#4a5a7a", trim="#f0d890", helm="hood", skin="#e0b48c", hair="#e0e0e0", beard="full")
GUARD = look(armor="plate", body="#8a9098", trim="#3d6b9a", helm="helm", main="sword", off="shield", off_color="#3d6b9a",
             skin="#c99872", hair="#2a1d14")
SAILOR = look(armor="leather", body="#3a4a6a", trim="#d0c8b0", helm="scarf", skin="#9a6a46", hair="#d0d0d0", beard="full")
TRADER = look(armor="cloth", body="#7a6a8a", trim="#c0a070", skin="#f1d2b6", hair="#a0622c", build="f", hair_style="bob")
CARTER = look(armor="leather", body="#6a5238", trim="#b09060", helm="straw", skin="#d9a882", hair="#6a4a2a", beard="full")
FARMER = look(armor="leather", body="#5a6a4a", trim="#a08050", helm="straw", skin="#9a6a46", hair="#2a1d14")
MINER = look(armor="leather", body="#5a4a3a", trim="#a08050", helm="hood", main="club", skin="#d9b08c", hair="#2a1d14",
             beard="stubble")
SMITH = look(armor="leather", body="#4a3a2e", trim="#a0622c", main="warhammer", main_color="#8a8f96", skin="#d9b08c",
             hair="#7a2e1a", build="f", hair_style="warrior_braids")
DUELLIST = look(armor="leather", body="#2a2a30", trim="#e8e4dc", main="sword", main_color="#c8ccd0", skin="#e0b892",
                hair="#5a3a22", hair_style="topknot", beard="stubble")
ADELHEID = look(armor="plate", body="#3a3a42", trim="#e8e4dc", main="sword", main_color="#d0d4d8", skin="#d9b08c", hair="#bcbcbc",
                build="f", hair_style="crown_braid")
BERTRAM = look(armor="leather", body="#5a4a3a", trim="#e8e4dc", skin="#c99872", hair="#2a1d14", hair_style="long_curls", beard="full")
FALK = look(armor="leather", body="#4a5a6a", trim="#c0a070", skin="#d9b08c", hair="#5a3a22", hair_style="cropped", beard="stubble")
OTTILIE = look(armor="cloth", body="#e4dccb", trim="#3a6a8a", helm="scarf", skin="#e8c39e", hair="#a0622c", build="f", hair_style="bun")
BARGEMAN = look(armor="leather", body="#5a4a32", trim="#a08050", helm="straw", skin="#9a6a46", hair="#2a1d14", beard="full")
PEDDLER = look(armor="cloth", body="#6a4a7a", trim="#d0b060", helm="hood", skin="#e8c39e", hair="#5a3a22", beard="short")


def npc(who, x, y, face="left", lk=None, chatter=(), **kw):
    """`who` is a story speaker id (data/story.json) or, for a bystander, a display name with a capital letter."""
    d = {"speaker": who} if who[0].islower() else {"name": who}
    d.update({"at": [x, y], "facing": face, "look": lk or TRADER, "chatter": list(chatter)})
    d.update(kw)
    return d


def foe(enemy, level, x, y, wander=70, respawn=180):
    # Kept off the very front of the floor so the name plate stays clear of the HUD bar.
    return {"enemy": enemy, "level": level, "at": [x, min(y, 735)], "wander": wander, "respawn": respawn}


def rare(enemy, level, x, y, chance, respawn=300):
    """A rare named foe: out only some of the time (rolled each time it could respawn)."""
    d = foe(enemy, level, x, y, wander=50, respawn=respawn)
    d["rare_chance"] = chance
    return d


def door(to, rect, label, **kw):
    d = {"side": "door", "to": to, "rect": rect, "label": label}
    d.update(kw)
    return d


def edge(side, to, label, **kw):
    d = {"side": side, "to": to, "label": label}
    d.update(kw)
    return d


S = collections.OrderedDict()


def screen(sid, name, area, zone, grid, exits, npcs=(), foes=(), floor=None, dark=False):
    S[sid] = {"name": name, "area": area, "zone": zone, "grid": grid, "floor": floor or FLOOR, "exits": exits,
              "npcs": list(npcs), "foes": list(foes), "dark": dark}


# ------------------------------------------------------------------ Saint Wendel's Abbey
screen("abbey_garden", "Abbey Garden", "Saint Wendel's Abbey", "abbey_shore", [0, 1],
       [edge("right", "abbey_yard", "Abbey yard")],
       [npc("wenna", 860, 700, "left", WENNA, ["Mind the sage.", "Bees don't sting if you don't panic. Mostly."], heals=True)])
screen("abbey_yard", "Saint Wendel's Abbey", "Saint Wendel's Abbey", "abbey_shore", [1, 1],
       [edge("left", "abbey_garden", "Garden"), door("abbey_cellar", [318, 528, 96, 116], "Cellar"),
        edge("right", "mb_road", "Mühlbach")],
       [npc("benet", 720, 690, "left", BENET, ["The Abbey has stood on this cliff for four hundred years, {name}. It will stand a while longer.",
                                               "Sister Walburga in the garden will patch you up if you need it."], tells={"maps": ["mb_road"], "line": "Mühlbach is just east along the cliff road, {name}: a gate, a market, a quay, and more gossip than fish."}),
        npc("Konrad the Carter", 900, 726, "left", CARTER, ["Cart leaves when you're on it.", "Mind the wheel. It bites."], travel=True),
        npc("anselm", 1040, 712, "left", ALDO, ["I'm fine. They'll grow back.", "Have you ever smelled burnt eyebrow? Don't."])])
screen("abbey_cellar", "Abbey Cellar", "Saint Wendel's Abbey", "abbey_shore", [1, 2],
       [door("abbey_yard", [96, 470, 140, 172], "Up to the yard")], floor=[150, 650, 1180, 790], dark=True)

# ------------------------------------------------------------------ Mühlbach
screen("mb_road", "Mühlbach Gate", "Mühlbach", "abbey_shore", [2, 1],
       [edge("left", "abbey_yard", "Saint Wendel's"), door("mine_mouth", [400, 520, 120, 124], "Kupferberg track"),
        edge("right", "mb_square", "Market square")],
       [npc("hale", 700, 700, "left", HALE, ["Keep your blade clean and your boots cleaner, recruit.",
                                             "The track up to Kupferberg leaves the road just here."]),
        npc("Gate Guard", 1060, 690, "left", GUARD, ["Move along.", "Lovely day for standing still. Every day is."], tells={"maps": ["mb_square"], "line": "Market square's straight on. Peddler there sells sticks that go bang. Don't buy the sticks."}),
        npc("Hiltrud the Smith", 250, 712, "right", SMITH, ["Steel for the road?"], shop="smith")])
screen("mb_square", "Market Square", "Mühlbach", "abbey_shore", [3, 1],
       [edge("left", "mb_road", "Town gate"), door("tf_lane", [556, 500, 150, 144], "North road to Dornfeld"),
        edge("right", "mb_quay", "The quay")],
       [npc("maren", 880, 700, "left", MAREN, ["Mühlbach runs on fish, salt and gossip, {name}. Mostly gossip.",
                                               "If you see Ubbo, tell him the harbour dues are late. Again."], tells={"maps": ["mb_quay", "mb_inn"], "line": "Down on the quay you'll find the Tatzelwurm. Dobbs keeps a warm fire and asks for nothing."}),
        npc("Konrad the Carter", 640, 760, "right", CARTER, ["Cart leaves when you're on it.", "Mind the wheel. It bites."], travel=True),
        npc("Udo the Peddler", 420, 724, "right", PEDDLER, ["Charms, potions, sticks that go bang."], shop="market"),
        npc("grete", 260, 716, "right", TRADER, ["Herring! Fresh herring! Well. Fresh-ish.", "Mind the gulls, love. They steal."], tells={"maps": ["tf_lane"], "line": "My brother farms up the north road in Dornfeld. Turnips, mostly. And complaining."}),
        npc("tamsin", 1010, 720, "left", TAMSIN, ["We did it, Warden! Married at the harbour chapel!"], if_flag="feud_eloped"),
        npc("rob", 1080, 712, "left", ROB, ["Hedwig's furious. Worth it."], if_flag="feud_eloped")])
screen("mb_quay", "Mühlbach Quay", "Mühlbach", "abbey_shore", [4, 1],
       [edge("left", "mb_square", "Market square"), door("mb_inn", [236, 520, 110, 124], "The Tatzelwurm"),
        edge("right", "gp_cliffs", "Möwenspitz"),
        door("ef_quay", [800, 500, 170, 140], "Barge to Eisenfurt", requires=["q_venn"],
             locked="The barge master won't sail upriver while the Red Lanterns still wreck ships off the Point.")],
       [npc("pell", 760, 700, "left", PELL, ["Every ship that sinks off the Point is a ship that doesn't pay harbour dues.",
                                             "The tide turns at noon. It always does."]),
        npc("edda", 1050, 720, "left", EDDA, ["The sea gives, the sea takes. Lately it mostly takes."], requires=["q_scarecrows"]),
        npc("Old Sailor", 470, 728, "right", SAILOR, ["Red light at night, sailor's fright. That's not how it goes. It is now."], tells={"maps": ["gp_cliffs"], "line": "Past the quay the cliffs climb to Möwenspitz. There's a lighthouse up there. Used to be a good one."})])
screen("mb_inn", "The Tatzelwurm", "Mühlbach", "abbey_shore", [4, 2],
       [door("mb_quay", [92, 486, 120, 156], "Out to the quay")],
       [npc("dobbs", 780, 690, "left", DOBBS, ["Sit by the fire, Warden. Rest your feet - it's on the house.",
                                               "Best fish stew on the coast. Only fish stew on the coast, but still."], heals=True),
        npc("Travelling Duellist", 420, 730, "right", DUELLIST, ["Eisenfurt, upriver. The Duel Hall. Ranks named after chess pieces, and they mean it.",
                                                                  "Pawn, Knight, Bishop, Rook, Queen. I made Knight once. Once."],
            requires=["q_scarecrows"], tells={"maps": ["ef_quay", "ef_hall"], "line": "Ever heard of the Duel Hall at Eisenfurt? Up the river, where the bridges are. Everyone starts as a pawn. When the wreckers are dealt with, the barge will take you."}),
        npc("Card Player", 1040, 720, "left", SAILOR, ["Deal you in? No? Wise."], tells={"maps": ["mine_mouth"], "line": "Miners used to play cards here. Then the little diggers came up out of Kupferberg. Now nobody plays."})],
       floor=[150, 650, 1180, 790])

# ------------------------------------------------------------------ Kupferberg
screen("mine_mouth", "Kupferberg", "Kupferberg", "abbey_shore", [2, 2],
       [edge("left", "mb_road", "Mühlbach"), door("mine_gallery", [830, 470, 170, 172], "Into the mine")],
       [npc("gruff", 300, 712, "right", MINER, ["I'm not going back in there. Not for double pay.",
                                                      "The little devils took my lunch. Every day. For a month."], tells={"maps": ["mine_gallery", "mine_vein"], "line": "The gallery runs on to the Deep Vein. That's where the little devils nest."})],
       [foe("grey_wolf", 2, 560, 720, respawn=60), foe("burrowkin_digger", 2, 1120, 740, respawn=60),
        foe("grey_wolf", 2, 760, 700, respawn=60),
        rare("old_greyjaw", 3, 940, 700, 0.35)])
screen("mine_gallery", "Kupferberg Gallery", "Kupferberg", "abbey_shore", [2, 3],
       [door("mine_mouth", [70, 470, 150, 172], "Out of the mine"), edge("right", "mine_vein", "The Deep Vein")],
       [], [foe("burrowkin_digger", 3, 560, 710, respawn=60), foe("burrowkin_digger", 3, 930, 735, respawn=60),
            rare("kupferknopf", 4, 760, 690, 0.3)], dark=True)
screen("mine_vein", "The Deep Vein", "Kupferberg", "abbey_shore", [3, 3],
       [edge("left", "mine_gallery", "Gallery")],
       [npc("Old Hartmut", 1040, 712, "left", MINER, ["Down there's the deep Kupferberg. Nobody's been to the bottom since the Copper King moved in.",
             "Four galleries, and you won't rest between them. Take potions. Take a sling."], dungeon="kupferberg")],
       [foe("burrowkin_digger", 3, 420, 740)], dark=True)

# ------------------------------------------------------------------ Dornfeld
screen("tf_lane", "Dornfeld Lane", "Dornfeld", "thornfield", [3, 0],
       [edge("left", "mb_square", "Mühlbach"), edge("right", "tf_tull", "Acker Farm")],
       [], [foe("dust_jackal", 3, 360, 700, respawn=60), foe("bandit_thug", 3, 640, 725, respawn=60),
            foe("bandit_thug", 3, 940, 700, respawn=60)])
screen("tf_tull", "Acker Farm", "Dornfeld", "thornfield", [4, 0],
       [edge("left", "tf_lane", "Dornfeld Lane"), edge("right", "tf_orchard", "Eschbach Orchard")],
       [npc("tull", 560, 700, "right", TULL, ["The Eschbachs? Don't talk to me about the Eschbachs.", "Grain's grain. Can't eat a grudge."]),
        npc("Konrad the Carter", 730, 745, "left", CARTER, ["Cart leaves when you're on it.", "Mind the wheel. It bites."], travel=True),
        npc("henning", 300, 730, "right", FARMER, ["Morning.", "Lovely weather for mud."], tells={"maps": ["tf_orchard"], "line": "Eschbach orchard's just past the fence. Don't mention the fence."})])
screen("tf_orchard", "Eschbach Orchard", "Dornfeld", "thornfield", [5, 0],
       [edge("left", "tf_tull", "Acker Farm"), edge("right", "lw_path", "Eichwald")],
       [npc("hester", 240, 730, "right", HESTER, ["Three feet of fence, Warden. Three feet. Sixty years of sulking."], tells={"maps": ["lw_path"], "line": "Past my trees the Eichwald begins. Wolves in there. Bigger than the fence, and twice as stubborn."}),
        npc("tamsin", 1010, 716, "left", TAMSIN, ["Please don't tell Father you saw me here."], unless=["q_feud"]),
        npc("rob", 1090, 706, "left", ROB, ["Hello. I'm just... picking apples. With Liesl. Separately."], unless=["q_feud"])],
       [foe("dust_jackal", 4, 680, 700, respawn=60), foe("dust_jackal", 4, 850, 705, respawn=60)])

# ------------------------------------------------------------------ Eichwald
screen("lw_path", "Eichwald", "Eichwald", "thornfield", [6, 0],
       [edge("left", "tf_orchard", "Eschbach Orchard"), edge("right", "lw_camp", "Deeper in")],
       [], [foe("grey_wolf", 4, 480, 700, 60, respawn=45),
            rare("dornfell", 5, 800, 685, 0.35),
            foe("bandit_thug", 5, 970, 720, 60, respawn=45)])
screen("lw_camp", "The Wreckers' Camp", "Eichwald", "wild_coast", [7, 0],
       [edge("left", "lw_path", "The wood road"), edge("right", "lw_den", "The old den")],
       [], [foe("bandit_thug", 5, 370, 700, respawn=60), foe("bandit_thug", 5, 570, 710, respawn=60),
            foe("bandit_thug", 6, 770, 700, respawn=60)])
screen("lw_den", "Old Bruin's Den", "Eichwald", "wild_coast", [8, 0],
       [edge("left", "lw_camp", "The camp")], [],
       [foe("grey_wolf", 6, 420, 705, respawn=60), foe("grey_wolf", 6, 980, 710, respawn=60)])

# ------------------------------------------------------------------ Möwenspitz
screen("gp_cliffs", "Möwenspitz", "Möwenspitz", "wild_coast", [5, 1],
       [edge("left", "mb_quay", "Mühlbach Quay"),
        door("gp_cave", [1060, 520, 150, 124], "Down to the sea cave", requires=["q_camp"],
             locked="The tide is in. Find out where the Hold is first.")],
       [npc("corrie", 520, 700, "right", CORRIE, ["She's burning bright, Warden. Bright as a new penny.",
                                                  "Every night I light her, I think of you."], requires=["q_lamp"])],
       [foe("bandit_thug", 3, 660, 725, respawn=75), foe("bandit_thug", 3, 820, 700, respawn=75)])
screen("gp_cave", "The Sea Cave", "Möwenspitz", "wild_coast", [5, 2],
       [door("gp_cliffs", [70, 450, 150, 192], "Up to the Point"),
        edge("right", "gp_hold", "The Hold", requires=["q_lamp"], locked="The Red Lanterns guard the way. Free the keeper first.")],
       [], [foe("cult_acolyte", 6, 350, 700, respawn=60),
            rare("aschekantor", 7, 700, 685, 0.35),
            foe("cult_acolyte", 7, 860, 710, respawn=60)], dark=True)
screen("gp_hold", "The Wreckers' Hold", "Möwenspitz", "wild_coast", [6, 2],
       [edge("left", "gp_cave", "The sea cave")], [], [], dark=True)


# ------------------------------------------------------------------ Eisenfurt (Chapter 2's city; for now the Duel Hall)
screen("ef_quay", "Eisenfurt", "Eisenfurt", "eisenfurt", [2, 0],
       [door("mb_quay", [70, 500, 190, 140], "Barge to Mühlbach"), door("ef_hall", [900, 470, 150, 172], "The Duel Hall")],
       [npc("Konrad the Carter", 1120, 740, "left", CARTER, ["Cart leaves when you're on it.", "Mind the wheel. It bites."], travel=True), npc("Hall Crier", 760, 712, "left", BARGEMAN, ["Duels today! Pawns at noon, Queens at dusk!",
                                                       "Everyone starts as a Bauer. Most of them stay one."]),
        npc("Bargewoman Wilma", 330, 724, "right", TRADER, ["Mühlbach whenever you like. The river does the work."]),
        npc("Sister Ottilie", 600, 700, "right", OTTILIE, ["Bruised from the ring? Sit a moment.",
                                                          "The hall sends me more patients than the plague did."], heals=True)])
screen("ef_hall", "The Duel Hall", "Eisenfurt", "eisenfurt", [1, 0],
       [door("ef_quay", [96, 470, 140, 172], "Out to the city")],
       [npc("Hall-Mistress Adelheid", 560, 700, "left", ADELHEID, [], hall="ladder"),
        npc("Quartermaster Bertram", 1100, 712, "left", BERTRAM, [], hall="quartermaster"),
        npc("Falk Treidler", 860, 724, "left", FALK, [], hall="rival")],
       floor=[150, 650, 1180, 790])

# ------------------------------------------------------------------ arrivals

def door_foot(d, floor):
    x, y, w, h = d["rect"]
    return [x + w // 2, max(floor[1] + 10, min(floor[3] - 10, y + h + 14))]


def arrival(src_id, dst_id):
    """Where you appear on dst when you come from src: through dst's way back to src, else its middle."""
    dst = S[dst_id]
    fl = dst["floor"]
    mid_y = (fl[1] + fl[3]) // 2
    for e in dst["exits"]:
        if e["to"] != src_id:
            continue
        if e["side"] == "left":
            return [fl[0] + 70, mid_y]
        if e["side"] == "right":
            return [fl[2] - 70, mid_y]
        return door_foot(e, fl)
    return [(fl[0] + fl[2]) // 2, mid_y]


def build():
    for sid, s in S.items():
        for e in s["exits"]:
            assert e["to"] in S, "%s: exit to unknown screen %s" % (sid, e["to"])
            e["arrive"] = arrival(sid, e["to"])
    out = collections.OrderedDict([
        ("canvas", CANVAS),
        ("start", {"map": "abbey_yard", "at": [560, 720]}),
        ("areas", {"Saint Wendel's Abbey": "#c9a24f", "Mühlbach": "#5a8aa8", "Kupferberg": "#b0703a", "Dornfeld": "#8aa04a",
                   "Eichwald": "#4a7a4a", "Möwenspitz": "#7a8ab8",
                   "Eisenfurt": "#9a9aa8"}),
        ("maps", S),
    ])
    with open(OUT, "w") as fh:
        json.dump(out, fh, indent=1)
        fh.write("\n")
    print("wrote %s: %d screens" % (os.path.relpath(OUT), len(S)))


if __name__ == "__main__":
    build()
