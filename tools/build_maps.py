"""Builds data/maps.json: the overworld maps (ASCII ground rows, props, NPCs, exits, roaming foes).

Edit the maps here and run `python3 tools/build_maps.py`; then run the unit tests, which check that every spot, NPC and
exit is placed on walkable ground and can be reached. Battle spots for story steps live in data/story.json
("map", "at", "where" on each battle step). Legend at the bottom of this file.
"""
import collections, json, os, random

class Grid:
    def __init__(s, w, h, fill='.'):
        s.w, s.h = w, h
        s.g = [[fill]*w for _ in range(h)]
    def set(s, x, y, c):
        if 0 <= x < s.w and 0 <= y < s.h: s.g[y][x] = c
    def get(s, x, y): return s.g[y][x] if 0 <= x < s.w and 0 <= y < s.h else None
    def rect(s, x, y, w, h, c):
        for yy in range(y, y+h):
            for xx in range(x, x+w): s.set(xx, yy, c)
    def path(s, pts, c='=', width=2):
        for (x0,y0),(x1,y1) in zip(pts, pts[1:]):
            x, y = x0, y0
            while True:
                s.rect(x, y, width, width, c)
                if (x, y) == (x1, y1): break
                if x != x1: x += 1 if x1 > x else -1
                elif y != y1: y += 1 if y1 > y else -1
    def scatter(s, x, y, w, h, chars, density, rnd, only='.'):
        for yy in range(y, y+h):
            for xx in range(x, x+w):
                if s.get(xx, yy) in only and rnd.random() < density:
                    s.set(xx, yy, rnd.choice(chars))
    def border(s, c, gaps=()):
        for x in range(s.w):
            s.set(x, 0, c); s.set(x, s.h-1, c)
        for y in range(s.h):
            s.set(0, y, c); s.set(s.w-1, y, c)
        for (x, y, w, h, fill) in gaps: s.rect(x, y, w, h, fill)
    def rows(s): return [''.join(r) for r in s.g]

maps = collections.OrderedDict()

def look(**kw): return kw

HALE = look(armor="plate", body="#7d8790", trim="#3d6b9a", helm="helm", main="sword", main_color="#c8ccd0", off="shield", off_color="#3d6b9a", skin="#d9b08c", hair="#4a3020")
BENET = look(armor="cloth", body="#e4dccb", trim="#c9a24f", helm="bald", skin="#e8c39e", hair="#9a9a9a")
MAREN = look(armor="cloth", body="#5a6e8a", trim="#d0c080", skin="#e8c39e", hair="#8a8a8a")
TULL = look(armor="leather", body="#7a5a3a", trim="#a08050", helm="straw", skin="#c99872", hair="#5a3a22")
EDDA = look(armor="cloth", body="#9a6a4a", trim="#a04a3a", helm="scarf", skin="#e8c39e", hair="#5a3a22")
RECRUIT = look(armor="leather", body="#6f6a52", trim="#a08050", skin="#e0b892", hair="#2a1d14", main="club")
VILLAGER_A = look(armor="cloth", body="#7a6a8a", trim="#c0a070", skin="#f1d2b6", hair="#a0622c")
VILLAGER_B = look(armor="leather", body="#5a6a4a", trim="#a08050", skin="#9a6a46", hair="#2a1d14")
INNKEEP = look(armor="cloth", body="#8a5a3a", trim="#e0d0a0", helm="bald", skin="#e8c39e", hair="#5a3a22")
WARDEN = look(armor="plate", body="#8a9098", trim="#3d6b9a", helm="helm", main="sword", off="shield", off_color="#3d6b9a", skin="#c99872", hair="#2a1d14")

# ------------------------------------------------------------------ Ashford Priory
r = random.Random(11)
g = Grid(34, 22)
g.rect(0, 0, 34, 3, '^'); g.rect(0, 0, 3, 22, 'T'); g.rect(0, 21, 34, 1, 'T')
g.rect(5, 0, 2, 3, '=')                       # north gap to the quarry
g.rect(11, 7, 13, 3, '#')                      # priory yard
g.path([(5, 2), (5, 8), (11, 8)])              # path north
g.path([(16, 10), (16, 14), (33, 14)])         # path south and east
g.rect(3, 15, 5, 4, '~'); g.rect(4, 14, 3, 1, '~'); g.rect(4, 19, 3, 1, '~')   # pond
for x in range(21, 32, 3):
    for y in (17, 19):
        g.set(x, y, 'T')
g.scatter(3, 3, 30, 18, ['T', 'Y', 'B'], 0.05, r)
g.scatter(3, 3, 30, 18, [','], 0.08, r)
g.rect(12, 3, 12, 4, '.'); g.rect(24, 4, 3, 4, '.'); g.rect(11, 10, 13, 2, '.'); g.rect(26, 12, 7, 4, '.')
g.rect(15, 10, 2, 5, '='); g.rect(17, 13, 17, 2, '=')
g.rect(33, 13, 1, 3, '=')
maps["ashford"] = {
    "name": "Ashford Priory", "zone": "thornvale", "scene": "meadow", "music": "", "rows": g.rows(),
    "spawn": [16, 11],
    "props": [
        {"kind": "hall", "at": [12, 3], "w": 7, "h": 4},
        {"kind": "tower", "at": [20, 3], "w": 2, "h": 3},
        {"kind": "casks", "at": [24, 5]}, {"kind": "casks", "at": [25, 6]}, {"kind": "crates", "at": [26, 5]},
        {"kind": "well", "at": [21, 8]},
        {"kind": "fence", "at": [20, 16], "to": [32, 16]},
        {"kind": "sign", "at": [7, 8], "text": "North: the Old Quarry"},
        {"kind": "sign", "at": [30, 13], "text": "East: Millbrook"},
        {"kind": "banner", "at": [11, 6]}, {"kind": "banner", "at": [23, 6]},
        {"kind": "haystack", "at": [9, 12]},
    ],
    "npcs": [
        {"speaker": "hale", "at": [15, 8], "facing": "down", "look": HALE, "requires": ["q_priory"], "unless": ["q_report"],
         "chatter": ["Keep your guard up, {name}. The Wardens watch Thornvale, and now you're one of us."]},
        {"speaker": "benet", "at": [18, 8], "facing": "down", "look": BENET,
         "chatter": ["The Priory has stood for three hundred years. Lamp oil is the least of what it has lost.", "Light keep you, {name}."]},
        {"name": "Recruit Wil", "at": [13, 9], "facing": "right", "look": RECRUIT,
         "chatter": ["Hale says I hold my club like a soup ladle. I think that's unfair to ladles."]},
    ],
    "exits": [
        {"at": [5, 0], "w": 2, "h": 1, "to": "quarry", "arrive": [5, 20], "label": "Old Quarry", "requires": ["q_priory"],
         "locked": "Hale wants you at the Priory until the thief is dealt with."},
        {"at": [33, 13], "w": 1, "h": 3, "to": "millbrook", "arrive": [1, 15], "label": "Millbrook"},
    ],
    "roamers": [
        {"enemy": "burrowkin_digger", "level": 1, "at": [28, 9], "radius": 3, "requires": ["q_priory"]},
        {"enemy": "grey_wolf", "level": 2, "at": [9, 18], "radius": 2, "requires": ["q_dig_site"]},
    ],
}

# ------------------------------------------------------------------ Old Quarry
r = random.Random(12)
g = Grid(32, 22)
g.border('T', gaps=[(5, 21, 2, 1, '=')])
g.path([(5, 20), (5, 14), (12, 14), (12, 16), (23, 16), (23, 13)])
g.rect(17, 1, 14, 12, '^')                      # quarry walls
g.rect(19, 3, 10, 9, ':')                       # quarry floor
g.rect(22, 11, 4, 2, ':')                       # quarry mouth
g.rect(26, 3, 3, 2, ':')
g.rect(6, 7, 9, 6, '"')                         # bracken
g.scatter(1, 1, 16, 20, ['T', 'Y', 'B'], 0.1, r)
g.scatter(1, 1, 30, 20, [','], 0.06, r)
g.rect(5, 14, 2, 7, '='); g.rect(5, 14, 8, 2, '=')
g.rect(8, 9, 3, 3, '"')
maps["quarry"] = {
    "name": "The Old Quarry", "zone": "thornvale", "scene": "meadow", "rows": g.rows(), "spawn": [5, 19],
    "props": [
        {"kind": "cave_mouth", "at": [26, 3], "w": 3, "h": 1},
        {"kind": "rock", "at": [20, 5]}, {"kind": "rock", "at": [27, 9]}, {"kind": "rock", "at": [14, 18]},
        {"kind": "crates", "at": [20, 10]}, {"kind": "candles", "at": [24, 9]},
        {"kind": "sign", "at": [7, 18], "text": "South: Ashford Priory"},
    ],
    "npcs": [],
    "exits": [
        {"at": [5, 21], "w": 2, "h": 1, "to": "ashford", "arrive": [5, 2], "label": "Ashford Priory"},
        {"at": [26, 4], "w": 3, "h": 1, "to": "hollowdeep", "arrive": [14, 17], "label": "The Hollowdeep", "requires": ["q_dig_site"],
         "locked": "A cold draught blows from the tunnel. Report the dig site to Hale before going deeper."},
    ],
    "roamers": [
        {"enemy": "grey_wolf", "level": 2, "at": [10, 4], "radius": 3, "requires": ["q_priory"]},
        {"enemy": "burrowkin_digger", "level": 2, "at": [22, 6], "radius": 2, "requires": ["q_dig_site"]},
    ],
}

# ------------------------------------------------------------------ Hollowdeep
r = random.Random(13)
g = Grid(30, 20, 'X')
g.rect(7, 2, 16, 7, 'f')                        # great cavern
g.rect(13, 9, 4, 5, 'f'); g.rect(5, 12, 20, 3, 'f'); g.rect(4, 9, 4, 4, 'f'); g.rect(21, 9, 5, 4, 'f')
g.rect(14, 14, 2, 6, 'f'); g.rect(13, 16, 4, 3, 'f')
g.scatter(7, 2, 16, 7, ['X'], 0.03, r, only='f')
g.rect(13, 3, 5, 4, 'f')
maps["hollowdeep"] = {
    "name": "The Hollowdeep", "zone": "thornvale", "scene": "cave", "dark": True, "rows": g.rows(), "spawn": [14, 17],
    "props": [
        {"kind": "candles", "at": [9, 3]}, {"kind": "candles", "at": [20, 3]}, {"kind": "candles", "at": [11, 7]},
        {"kind": "candles", "at": [19, 7]}, {"kind": "candles", "at": [6, 13]}, {"kind": "candles", "at": [23, 13]},
        {"kind": "crates", "at": [8, 6]}, {"kind": "casks", "at": [21, 5]}, {"kind": "rock", "at": [5, 10]},
        {"kind": "rock", "at": [24, 10]}, {"kind": "lantern", "at": [15, 15]},
    ],
    "npcs": [],
    "exits": [{"at": [14, 19], "w": 2, "h": 1, "to": "quarry", "arrive": [27, 6], "label": "The Old Quarry"}],
    "roamers": [
        {"enemy": "burrowkin_digger", "level": 2, "at": [6, 13], "radius": 2, "requires": ["q_dig_site"]},
        {"enemy": "burrowkin_digger", "level": 3, "at": [22, 13], "radius": 2, "requires": ["q_hollowdeep"]},
    ],
}

# ------------------------------------------------------------------ Millbrook
# A harbour town on three terraces where the brook meets the sea: the Reeve's hall and the chapel up top, the
# market in the middle, the quay, piers and tidal mill at the bottom. Retaining walls (r) with stairs (n) between.
r = random.Random(14)
g = Grid(52, 36)
g.rect(0, 0, 52, 1, 'T'); g.rect(0, 0, 1, 36, 'T')
g.rect(51, 0, 1, 15, 'T')
g.scatter(1, 1, 38, 9, ['T', 'Y', 'B'], 0.05, r)
g.scatter(42, 1, 9, 13, ['T', 'T', 'Y'], 0.32, r)
g.scatter(42, 17, 9, 6, ['T', 'Y', 'B'], 0.12, r)
g.scatter(1, 1, 50, 34, [','], 0.04, r)
# Upper terrace: Tull's barley, the manor, the Reeve's hall and its court, the chapel.
g.rect(2, 2, 10, 6, 'w')
g.rect(13, 2, 7, 5, '.'); g.rect(20, 2, 9, 5, '.'); g.rect(30, 1, 7, 6, '.')
g.rect(19, 7, 11, 3, '#')                       # hall court
g.rect(13, 8, 6, 2, '='); g.rect(30, 7, 6, 2, '=')
# The brook, from the hills to the sea.
g.rect(40, 0, 2, 27, '~')
# Retaining walls between the terraces, with stairs.
g.rect(3, 10, 37, 2, 'r'); g.rect(13, 10, 2, 2, 'n'); g.rect(23, 10, 3, 2, 'n')
g.rect(3, 20, 37, 2, 'r'); g.rect(23, 20, 3, 2, 'n')
g.rect(1, 10, 2, 2, '.')
# Middle terrace: the road, the market square, houses.
for (x, y, w, h) in [(2, 12, 4, 3), (8, 12, 5, 3), (4, 17, 4, 3), (10, 17, 4, 3), (35, 12, 4, 3), (35, 17, 4, 3)]:
    g.rect(x, y, w, h, '.')
g.rect(17, 12, 17, 8, '#')                      # market square
g.rect(0, 15, 17, 2, '='); g.rect(34, 15, 6, 2, '='); g.rect(42, 15, 10, 2, '=')
g.rect(40, 15, 2, 2, 'b')
g.rect(45, 17, 2, 7, '=')                       # down to the headland
# The shore road down the west side to Lantern Wood.
g.rect(1, 15, 2, 21, '=')
# Harbour: the quay, the beach, the sea, the headland, the mole, the piers.
g.rect(3, 22, 37, 5, 'q')
g.rect(9, 27, 43, 9, 's')
g.rect(3, 27, 6, 9, ':'); g.rect(3, 33, 1, 3, '='); g.set(4, 35, ':')
g.rect(42, 21, 10, 12, '.'); g.rect(42, 22, 1, 6, ':'); g.rect(40, 27, 2, 1, 's')
g.scatter(43, 24, 8, 8, ['B', ','], 0.12, r)
g.rect(42, 32, 10, 1, '^')                      # headland cliff
g.rect(42, 28, 2, 2, ':'); g.rect(43, 30, 1, 2, ':')
g.rect(31, 30, 12, 2, 'q')                      # the mole
g.rect(12, 27, 2, 5, 'p'); g.rect(23, 27, 2, 6, 'p'); g.rect(36, 27, 2, 3, 'p')
g.rect(45, 23, 2, 2, '=')
g.rect(51, 17, 1, 15, 'T')
maps["millbrook"] = {
    "name": "Millbrook", "zone": "thornvale", "scene": "town", "rows": g.rows(), "spawn": [24, 25],   # a new game starts here, off the boat
    "props": [
        # Upper terrace
        {"kind": "hall", "at": [21, 3], "w": 7, "h": 4, "lit": True, "roof": "#4e5a74"},
        {"kind": "chapel", "at": [31, 2], "w": 5, "h": 4, "lit": True},
        {"kind": "house", "at": [14, 3], "w": 5, "h": 3, "lit": True, "roof": "#4e5a74"},
        {"kind": "fence", "at": [2, 8], "to": [10, 8]},
        {"kind": "scarecrow", "at": [6, 4]}, {"kind": "haystack", "at": [10, 3]},
        {"kind": "cypress", "at": [37, 7]}, {"kind": "cypress", "at": [37, 4]}, {"kind": "cypress", "at": [29, 4]},
        {"kind": "lantern", "at": [19, 7]}, {"kind": "lantern", "at": [29, 7]},
        {"kind": "banner", "at": [20, 6]}, {"kind": "banner", "at": [28, 6]},
        # Middle terrace
        {"kind": "house", "at": [2, 12], "w": 4, "h": 3, "roof": "#a8553a"},
        {"kind": "house", "at": [8, 12], "w": 5, "h": 3, "lit": True, "roof": "#4e5a74"},
        {"kind": "house", "at": [4, 17], "w": 4, "h": 3, "roof": "#4e5a74"},
        {"kind": "house", "at": [10, 17], "w": 4, "h": 3, "roof": "#a8553a"},
        {"kind": "house", "at": [35, 12], "w": 4, "h": 3, "lit": True, "roof": "#a8553a", "sign": "Wardens"},
        {"kind": "house", "at": [35, 17], "w": 4, "h": 3, "roof": "#4e5a74"},
        {"kind": "well", "at": [21, 17]},
        {"kind": "stall", "at": [18, 13], "color": "#b5532c"}, {"kind": "stall", "at": [28, 13], "color": "#3d6b9a"},
        {"kind": "stall", "at": [29, 18], "color": "#c9a24f"},
        {"kind": "casks", "at": [32, 13]}, {"kind": "crates", "at": [17, 18]},
        {"kind": "lantern", "at": [17, 12]}, {"kind": "lantern", "at": [33, 12]},
        {"kind": "lantern", "at": [22, 19]}, {"kind": "lantern", "at": [26, 19]},
        {"kind": "banner", "at": [34, 14]},
        {"kind": "sign", "at": [1, 14], "text": "West: Ashford Priory"},
        {"kind": "sign", "at": [49, 14], "text": "East: the Dustreach"},
        # Harbour
        {"kind": "house", "at": [4, 22], "w": 6, "h": 3, "lit": True, "roof": "#a8553a", "sign": "The Crooked Kettle"},
        {"kind": "warehouse", "at": [13, 22], "w": 6, "h": 3, "roof": "#4e5a74"},
        {"kind": "house", "at": [28, 22], "w": 5, "h": 3, "lit": True, "roof": "#4e5a74", "sign": "Harbourmaster"},
        {"kind": "mill", "at": [36, 22], "w": 4, "h": 3, "roof": "#a8553a"},
        {"kind": "crates", "at": [20, 23]}, {"kind": "casks", "at": [19, 22]}, {"kind": "casks", "at": [33, 23]},
        {"kind": "nets", "at": [10, 26]}, {"kind": "nets", "at": [26, 26]},
        {"kind": "bollard", "at": [16, 26]}, {"kind": "bollard", "at": [20, 26]}, {"kind": "bollard", "at": [30, 26]},
        {"kind": "bollard", "at": [34, 31]}, {"kind": "bollard", "at": [39, 31]},
        {"kind": "lantern", "at": [11, 25]}, {"kind": "lantern", "at": [22, 25]}, {"kind": "lantern", "at": [26, 25]},
        {"kind": "lantern", "at": [34, 25]}, {"kind": "lantern", "at": [24, 32]},
        {"kind": "ship", "at": [16, 29], "w": 5, "h": 2},
        {"kind": "boat", "at": [11, 29]}, {"kind": "boat", "at": [26, 28]}, {"kind": "boat", "at": [35, 28]},
        {"kind": "boat", "at": [7, 31], "beached": True},
        {"kind": "tower", "at": [31, 30], "w": 2, "h": 2, "lit": True, "roof": "#4e5a74"},
        {"kind": "lighthouse", "at": [47, 25], "w": 2, "h": 2},
        {"kind": "rock", "at": [44, 28]}, {"kind": "rock", "at": [50, 30]},
        {"kind": "sign", "at": [3, 32], "text": "South: Lantern Wood"},
        {"kind": "gulls", "at": [19, 28]}, {"kind": "gulls", "at": [38, 33]},
    ],
    "npcs": [
        {"speaker": "maren", "at": [22, 8], "facing": "down", "look": MAREN,
         "chatter": ["Millbrook doesn't run itself, {name}. Mostly it runs me."]},
        {"speaker": "tull", "at": [12, 5], "facing": "left", "look": TULL,
         "chatter": ["The barley knows when it's looked after. So does a man."]},
        {"speaker": "hale", "at": [26, 24], "facing": "left", "look": HALE, "unless": ["q_priory"],
         "chatter": ["The Priory's up the west road, {name}. Follow the wall and keep the sea on your left."]},
        {"speaker": "hale", "at": [33, 16], "facing": "left", "look": HALE, "requires": ["q_report"],
         "chatter": ["Half my Wardens are out on the road. The other half are pretending not to be in the inn."]},
        {"name": "Innkeeper Bram", "at": [8, 25], "facing": "down", "look": INNKEEP,
         "chatter": ["Rooms are cheap, the stew is cheaper. Don't ask what's in it, it's a Kettle tradition."]},
        {"name": "Trader Ilse", "at": [19, 14], "facing": "down", "look": VILLAGER_A,
         "chatter": ["No grain's come from the Dustreach in a month. Prices are climbing like ivy."]},
        {"name": "Miller Dob", "at": [38, 25], "facing": "up", "look": VILLAGER_B,
         "chatter": ["The tide turns the wheel, but there's nothing to grind. Strange times."]},
        {"name": "Harbourmaster Oona", "at": [30, 25], "facing": "down", "look": WARDEN | {"helm": "scarf", "body": "#3d5a6a", "trim": "#c9a24f", "main": "", "off": ""},
         "chatter": ["Fish come in, grain doesn't. I've never seen the granary this empty with the boats this full."]},
        {"name": "Fisher Pell", "at": [12, 30], "facing": "left", "look": VILLAGER_B | {"body": "#4a5a6a", "helm": "straw"},
         "chatter": ["Cod's running. Gulls know it, I know it, and now you know it."]},
    ],
    "exits": [
        {"at": [0, 15], "w": 1, "h": 2, "to": "ashford", "arrive": [32, 14], "label": "Ashford Priory"},
        {"at": [1, 35], "w": 2, "h": 1, "to": "lanternwood", "arrive": [16, 1], "label": "Lantern Wood", "requires": ["q_report"],
         "locked": "Speak with Reeve Maren Ashby before heading into Lantern Wood."},
        {"at": [51, 15], "w": 1, "h": 2, "to": "greyfield", "arrive": [1, 11], "label": "The Dustreach", "requires": ["q_road_east"],
         "locked": "The east road is closed. Maren's Wardens are turning travellers back."},
    ],
    "roamers": [],
}

# ------------------------------------------------------------------ Lantern Wood
r = random.Random(15)
g = Grid(34, 24, 'T')
g.rect(1, 1, 32, 22, '.')
g.scatter(1, 1, 32, 22, ['T', 'Y', 'T', 'B'], 0.42, r)
g.rect(15, 0, 3, 24, '=')                       # north-south track
g.rect(1, 8, 32, 2, '~'); g.rect(15, 8, 3, 2, 'b')   # stream with a ford
g.rect(23, 11, 9, 7, '.'); g.rect(24, 12, 7, 5, '=')   # wagon clearing
g.rect(2, 13, 10, 8, '.'); g.rect(3, 14, 8, 6, ':')    # woodcutters' camp
g.path([(17, 14), (24, 14)]); g.path([(15, 16), (11, 16)])
g.rect(15, 0, 3, 2, '=')
g.scatter(1, 1, 32, 22, [','], 0.05, r)
g.rect(17, 19, 6, 3, '.')
maps["lanternwood"] = {
    "name": "Lantern Wood", "zone": "thornvale", "scene": "forest", "rows": g.rows(), "spawn": [16, 1],
    "props": [
        {"kind": "wagon", "at": [27, 13]}, {"kind": "casks", "at": [29, 15]}, {"kind": "crates", "at": [25, 12]},
        {"kind": "tent", "at": [4, 14]}, {"kind": "tent", "at": [8, 14]}, {"kind": "campfire", "at": [6, 17]},
        {"kind": "logs", "at": [9, 19]}, {"kind": "lantern", "at": [12, 15], "color": "#e0533a"},
        {"kind": "lantern", "at": [23, 13], "color": "#e0533a"}, {"kind": "lantern", "at": [18, 10], "color": "#e0533a"},
        {"kind": "sign", "at": [18, 2], "text": "North: Millbrook"},
    ],
    "npcs": [],
    "exits": [{"at": [15, 0], "w": 3, "h": 1, "to": "millbrook", "arrive": [2, 34], "label": "Millbrook"}],
    "roamers": [
        {"enemy": "bandit_thug", "level": 3, "at": [20, 20], "radius": 2, "requires": ["q_report"]},
        {"enemy": "grey_wolf", "level": 3, "at": [8, 4], "radius": 3, "requires": ["q_report"]},
    ],
}

# ------------------------------------------------------------------ Greyfield
r = random.Random(16)
g = Grid(36, 24, 'd')
g.border('Y', gaps=[(0, 11, 1, 2, '='), (35, 11, 1, 2, '=')])
g.rect(20, 2, 13, 7, 'w')                       # north field
g.rect(2, 18, 10, 4, 'w')
g.path([(0, 11), (35, 11)])
g.path([(16, 11), (16, 9)]); g.path([(26, 13), (26, 17)])
for (x, y, w, h) in [(3, 15, 3, 2), (21, 9, 3, 2), (11, 1, 4, 2), (29, 9, 3, 1)]:
    g.rect(x, y, w, h, ':')                 # bare earth
g.scatter(1, 1, 34, 22, ['B'], 0.03, r, only='d')
g.rect(28, 17, 7, 6, '.'); g.scatter(28, 17, 7, 6, ['T', 'T', 'Y'], 0.5, r, only='.')
g.rect(30, 19, 3, 3, '.')
for (x, y, w, h) in [(14, 5, 5, 3), (24, 14, 5, 3), (7, 14, 3, 3)]:
    g.rect(x - 1, y - 1, w + 2, h + 2, 'd')
g.rect(0, 11, 36, 2, '='); g.rect(16, 8, 2, 3, '='); g.rect(26, 13, 2, 5, '=')
maps["greyfield"] = {
    "name": "Greyfield Steading", "zone": "dustreach", "scene": "fields", "rows": g.rows(), "spawn": [1, 11],
    "props": [
        {"kind": "house", "at": [14, 5], "w": 5, "h": 3},
        {"kind": "barn", "at": [24, 14], "w": 5, "h": 3},
        {"kind": "windmill", "at": [7, 14], "w": 3, "h": 3},
        {"kind": "fence", "at": [5, 3], "to": [11, 3]}, {"kind": "fence", "at": [5, 8], "to": [11, 8]},
        {"kind": "scarecrow", "at": [23, 4]}, {"kind": "scarecrow", "at": [30, 6]},
        {"kind": "haystack", "at": [20, 15]}, {"kind": "casks", "at": [30, 15]},
        {"kind": "deadtree", "at": [4, 10]}, {"kind": "deadtree", "at": [12, 20]}, {"kind": "deadtree", "at": [21, 20]},
        {"kind": "sign", "at": [2, 10], "text": "West: Millbrook"},
        {"kind": "sign", "at": [33, 10], "text": "East: Sunken Hollow"},
    ],
    "npcs": [
        {"speaker": "edda", "at": [16, 9], "facing": "down", "look": EDDA,
         "chatter": ["Dust in the bread, dust in the well. You get used to it. You shouldn't have to."]},
        {"speaker": "cael", "at": [22, 12], "facing": "down", "requires": ["q_raiders"], "if_flag": "spared_raider",
         "look": look(armor="leather", body="#6a5a42", trim="#8a7a5a", skin="#c99872", hair="#2a1d14"),
         "chatter": ["Edda put me to work mending fences. It's more than I deserved."]},
    ],
    "exits": [
        {"at": [0, 11], "w": 1, "h": 2, "to": "millbrook", "arrive": [50, 15], "label": "Millbrook"},
        {"at": [35, 11], "w": 1, "h": 2, "to": "sunken_hollow", "arrive": [1, 10], "label": "Sunken Hollow", "requires": ["q_raiders"],
         "locked": "Edda needs you at the steading. The ruins can wait a little longer."},
    ],
    "roamers": [
        {"enemy": "dust_jackal", "level": 5, "at": [10, 19], "radius": 3, "requires": ["q_greyfield"]},
        {"enemy": "blighted_hollowman", "level": 6, "at": [31, 3], "radius": 2, "requires": ["q_hollowmen"]},
    ],
}

# ------------------------------------------------------------------ Sunken Hollow
r = random.Random(17)
g = Grid(32, 22, '.')
g.border('^', gaps=[(0, 10, 1, 2, '=')])
g.rect(1, 1, 6, 6, '^'); g.rect(25, 1, 6, 3, '^'); g.rect(1, 17, 5, 4, '^')
g.rect(10, 4, 16, 14, ':')                      # ruin floor
g.path([(0, 10), (12, 10)])
g.scatter(1, 1, 30, 20, ['B', 'Y'], 0.04, r)
g.scatter(1, 1, 30, 20, [','], 0.04, r)
g.rect(10, 4, 16, 14, ':'); g.rect(0, 10, 12, 2, '=')
maps["sunken_hollow"] = {
    "name": "Sunken Hollow", "zone": "dustreach", "scene": "ruins", "rows": g.rows(), "spawn": [1, 10],
    "props": [
        {"kind": "column", "at": [11, 5]}, {"kind": "column", "at": [11, 15]}, {"kind": "column", "at": [24, 15]},
        {"kind": "column", "at": [17, 4], "broken": True}, {"kind": "column", "at": [13, 9], "broken": True},
        {"kind": "column", "at": [22, 9], "broken": True}, {"kind": "arch", "at": [16, 13], "w": 3, "h": 1},
        {"kind": "stairs", "at": [23, 4], "w": 2, "h": 1}, {"kind": "statue", "at": [19, 16]},
        {"kind": "lantern", "at": [21, 7], "color": "#9fd0c0"}, {"kind": "rock", "at": [8, 14]}, {"kind": "rock", "at": [27, 12]},
    ],
    "npcs": [],
    "exits": [
        {"at": [0, 10], "w": 1, "h": 2, "to": "greyfield", "arrive": [34, 11], "label": "Greyfield"},
        {"at": [23, 4], "w": 2, "h": 1, "to": "choir_crypt", "arrive": [13, 17], "label": "The Choir Crypt", "requires": ["q_ruins"],
         "locked": "The stairs are sealed by a cold blue glow. Something here still guards them."},
    ],
    "roamers": [
        {"enemy": "cult_acolyte", "level": 7, "at": [27, 16], "radius": 2, "requires": ["q_ruins"]},
        {"enemy": "stone_golem", "level": 7, "at": [8, 16], "radius": 1, "requires": ["q_ruins"]},
    ],
}

# ------------------------------------------------------------------ Choir Crypt
r = random.Random(18)
g = Grid(28, 20, 'W')
g.rect(11, 14, 6, 6, 'k'); g.rect(4, 8, 20, 6, 'k'); g.rect(11, 2, 6, 6, 'k'); g.rect(3, 13, 6, 4, 'k'); g.rect(19, 13, 6, 4, 'k')
maps["choir_crypt"] = {
    "name": "The Choir Crypt", "zone": "dustreach", "scene": "crypt", "dark": True, "rows": g.rows(), "spawn": [13, 17],
    "props": [
        {"kind": "iron_door", "at": [13, 2], "w": 2, "h": 1},
        {"kind": "candles", "at": [11, 3]}, {"kind": "candles", "at": [16, 3]}, {"kind": "candles", "at": [5, 9]},
        {"kind": "candles", "at": [22, 9]}, {"kind": "candles", "at": [4, 15]}, {"kind": "candles", "at": [23, 15]},
        {"kind": "sarcophagus", "at": [6, 11]}, {"kind": "sarcophagus", "at": [20, 11]}, {"kind": "statue", "at": [9, 9]},
        {"kind": "statue", "at": [18, 9]}, {"kind": "lantern", "at": [14, 15], "color": "#9fd0c0"},
    ],
    "npcs": [],
    "exits": [{"at": [13, 19], "w": 2, "h": 1, "to": "sunken_hollow", "arrive": [23, 6], "label": "Sunken Hollow"}],
    "roamers": [{"enemy": "cult_acolyte", "level": 8, "at": [5, 15], "radius": 1, "requires": ["q_magus"]}],
}

legend = {
    ".": "grass", ",": "flowers", "\"": "bracken", "=": "path", "#": "cobbles", ":": "sand", "w": "wheat", "d": "dry grass",
    "~": "water (blocks)", "b": "bridge / ford", "^": "cliff (blocks)", "T": "tree (blocks)", "Y": "cypress (blocks)",
    "B": "bush (blocks)", "s": "sea (blocks)", "q": "quay flagstones", "p": "pier planks", "r": "retaining wall (blocks)",
    "n": "stone stairs", "f": "cave floor", "X": "cave wall (blocks)", "k": "crypt floor", "W": "crypt wall (blocks)",
}
out = collections.OrderedDict([("tile", 48), ("legend", legend), ("maps", maps)])
# Compact JSON: rows one per line, everything else pretty.
txt = json.dumps(out, indent=2, ensure_ascii=False)
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', 'maps.json'), 'w').write(txt + "\n")
for k, m in maps.items():
    print(k, len(m["rows"][0]), "x", len(m["rows"]))
    assert all(len(row) == len(m["rows"][0]) for row in m["rows"])
