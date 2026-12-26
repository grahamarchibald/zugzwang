#!/usr/bin/env python3
"""Writes data/specs.json: the nine specialisations (three per class) with their skills, statuses and kit.

    python3 tools/build_specs.py

A spec is chosen in "The Second Piece" (data/story.json, after Two-Knife Jörg). It brings:
  - a kit piece (given and put on at once),
  - a signature skill at once,
  - a mastery: modifiers that grow with level (value + per_level x (level - 5)),
  - three pick-one-of-three rows at levels 6, 8 and 10 (free picks; an option may grant a skill), and since 0.67 a
    level-12 ability given outright and a fourth row at level 14 (late() below). The spec's second
    skill is one of the three options at level 8 and its capstone one of the three at level 10, so each is a choice
    against an upgrade, not a gift. (Each is written below with its skills; spec() moves them into the rows.)
A spec may have paths (path() below): the Hunter's bow (the spec's own content, its default path) and blade (its own
kit, mastery, charges, signature and rows). The path is chosen with the spec ("hunter:blade"); see
GameDB.get_spec_variant.
GameDB merges "skills", "statuses" and "items" from this file into its own tables, so the rest of the game
treats spec content like any other.

Modifier types are the talent ones (see CharacterData.talent_mods and Fighter.mod) plus these spec ones:
  block_strength, low_hp_damage, low_hp_heal, opening_damage_pct, initiative, dot_pct, dot_turns, crit_damage,
  shatter_pct, overheal_shield (healing past full HP becomes a Blood Shield), dot_drain (your DoTs heal you),
  evade (chance in % to dodge a direct hit), charges_on_hit / charges_on_crit (spec charges such as Spoor).
Effect extras: "when" {self_hp_below | self_hp_at_least}, "self_damage" {pct}, damage "crit_bonus", "always_crit",
  "unblockable", "pierce" (share of armour or ward ignored), "bonus_vs" {statuses, pct}, "per_dot_pct" (more per DoT on the target), "lifesteal"; heal
  "recent_taken_pct" (a share of the damage taken over your last two turns: Wergeld).
Status kinds: reflect, crit_mod, imbue (each physical hit applies `apply`), evasion (pct), dot_amp (your DoTs deal
  +pct); a dot may "drain" (heal its source a share of what it deals).
AI hints ("ai"): hp_below, hp_above, self_missing, target_missing, self_debuffed, recent_taken_above, charges_at_least,
  target_dots_at_least (see AutoPilot._hinted).
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "data", "specs.json")

SIGNATURE_LEVEL = 5
ROW_LEVELS = [6, 8, 10]


def dmg(kind="physical", **kw):
    d = {"type": "damage", "kind": kind}
    d.update(kw)
    return d


def status(sid, duration, **kw):
    d = {"type": "apply_status", "status": sid, "duration": duration}
    d.update(kw)
    return d


def mod(t, value, key=None, per_level=0.0, fmt="num"):
    d = {"type": t, "value": value}
    if key is not None:
        d[{"stat_flat": "stat", "stat_pct": "stat", "damage_kind_pct": "kind", "proc_chance": "proc"}.get(t, "skill")] = key
    if per_level:
        d["per_level"] = per_level
    if fmt != "num":
        d["fmt"] = fmt
    return d


def opt(oid, name, desc, mods=(), skill=None, icon=None):
    o = {"id": oid, "name": name, "desc": desc, "mods": list(mods)}
    if skill:
        o["skill"] = skill
    if icon:
        o["icon"] = icon
    return o


SKILLS = {}
STATUSES = {}
ITEMS = {}
SPECS = {}


# Sounds (tools/make_sounds.py) by icon, for spells; melee skills swing.
SOUNDS = {"snow": "frost", "ice": "frost", "barrier": "frost", "flame": "fire", "burst": "fire", "sun": "holy",
          "holy_bolt": "holy", "halo": "holy", "scales": "holy", "aegis": "holy", "mana": "buff", "moon": "frost",
          "hex": "buff"}


def skill(sid, name, desc, effects, icon, target="enemy", tags=("attack",), cost=None, cooldown=0, ai=None, **kw):
    s = {"name": name, "desc": desc, "target": target, "tags": list(tags), "cost": cost or {}, "cooldown": cooldown,
         "effects": effects, "icon": icon}
    if icon in SOUNDS and "attack" not in tags:
        s["sound"] = SOUNDS[icon]
    if ai:
        s["ai"] = ai
    s.update(kw)
    SKILLS[sid] = s
    return sid


def stat_def(sid, name, kind, debuff, **kw):
    d = {"name": name, "kind": kind, "debuff": debuff, "stacking": kw.pop("stacking", "refresh")}
    d.update(kw)
    STATUSES[sid] = d
    return sid


def item(iid, name, slot, typ, cls, spec, color, desc, **kw):
    d = {"name": name, "slot": slot, "type": typ, "rarity": "rare", "level": 3, "classes": [cls], "spec": spec,
         "color": color, "desc": desc}
    d.update(kw)
    ITEMS[iid] = d
    return iid


def _as_option(spec_id, sid):
    sk = SKILLS[sid]
    return opt("%s_%s" % (spec_id[:2], sid), sk["name"], "Learn %s: %s" % (sk["name"], sk["desc"]), skill=sid)


def _swap_in(spec_id, row, sid):
    """Puts skill `sid` into a row in place of the option that upgrades it (else the last option)."""
    at = len(row) - 1
    for i, o in enumerate(row):
        if any(md.get("skill") == sid for md in o["mods"]):
            at = i
    row[at] = _as_option(spec_id, sid)


def spec(sid, cls, name, de, trait, kit, blurb, mastery, skills, rows, pick_text):
    assert len(skills) == 3 and len(rows) == 3 and all(len(r) == 3 for r in rows), sid
    _swap_in(sid, rows[1], skills[1])   # the second skill: a choice at level 8
    _swap_in(sid, rows[2], skills[2])   # the capstone: a choice at level 10
    SPECS[sid] = {"class": cls, "name": name, "de": de, "trait": trait, "kit": kit, "desc": blurb, "mastery": mastery,
                  "skills": [{"id": skills[0], "level": SIGNATURE_LEVEL}],
                  "rows": [{"level": lv, "options": r} for lv, r in zip(ROW_LEVELS, rows)], "pick": pick_text}


def path(sid, pid, name, de, skills=None, rows=None, pick_text=None, **kw):
    """A path of a spec (the Hunter: bow or blade). The spec's own content is its default path (a path given no
    skills); another path's keys replace the spec's when it is taken (GameDB.get_spec_variant)."""
    sp = SPECS[sid]
    p = {"name": name, "de": de}
    p.update({k: v for k, v in kw.items() if v is not None})
    if skills:
        assert len(skills) == 3 and len(rows) == 3 and all(len(r) == 3 for r in rows), (sid, pid)
        prefix = sid[0] + pid[0]
        _swap_in(prefix, rows[1], skills[1])
        _swap_in(prefix, rows[2], skills[2])
        p["skills"] = [{"id": skills[0], "level": SIGNATURE_LEVEL}]
        p["rows"] = [{"level": lv, "options": r} for lv, r in zip(ROW_LEVELS, rows)]
    else:
        sp["default_path"] = pid
    if pick_text:
        p["pick"] = pick_text
    sp.setdefault("paths", {})[pid] = p


# --------------------------------------------------------------------------- shared statuses

stat_def("shield_set", "Shield Set", "guaranteed_block", False, desc="Every physical hit is blocked.")
stat_def("spiked", "Spiked Rim", "reflect", False, pct=0.3, desc="Reflects 30% of direct damage taken.")
stat_def("berserkergang", "Berserkergang", "damage_dealt_mod", False, pct=0.35, lifesteal=0.25,
         desc="+35% damage dealt; hits heal you for 25% of the damage.")
stat_def("blood_shield", "Blood Shield", "absorb", False, desc="Healing past full HP, hardened: absorbs damage.")
stat_def("let_blood", "Bloodletting", "dot", True, damage_kind="physical", drain=0.5,
         desc="Bleeds each turn; the blood heals the one who opened the vein.")
stat_def("hamstrung", "Hamstrung", "damage_dealt_mod", True, pct=-0.3, desc="Deals 30% less damage.")
stat_def("hounded", "Boarhound", "dot", True, damage_kind="physical", desc="A boarhound bites each turn.")
stat_def("wolfsbane_coat", "Wolfsbane", "imbue", False, apply="poison_wolfsbane", apply_turns=3,
         desc="Every physical hit poisons.")
stat_def("poison_wolfsbane", "Poison", "dot", True, damage_kind="physical", stacking="stack", max_stacks=5,
         desc="Wolfsbane poison, stacks up to 5 times.")
stat_def("sidestep", "Sidestep", "evasion", False, pct=0.5, desc="Dodges half of all direct hits.")
stat_def("pinned", "Pinned", "skip", True, desc="Pinned by the boar spear: loses the turn.")
stat_def("wings_of_thunder", "Wings of Thunder", "damage_dealt_mod", False, pct=0.3, desc="+30% damage dealt.")
stat_def("thunderstruck", "Thunderstruck", "skip", True, desc="Loses the turn.")
stat_def("blessed_ward", "Blessed Ward", "absorb", False, desc="Absorbs damage.")
stat_def("sun_burn", "Sunburn", "dot", True, damage_kind="holy", desc="Holy fire burns each turn.")
stat_def("dazzled", "Dazzled", "damage_dealt_mod", True, pct=-0.25, desc="Deals 25% less damage.")
stat_def("rooted", "Rooted", "skip", True, desc="Held fast by roots: loses the turn.")
stat_def("nettles", "Nettles", "dot", True, damage_kind="magic", stacking="stack", max_stacks=5,
         desc="Stinging nettle poison, stacks up to 5 times.")
stat_def("hexed", "Hex", "dot", True, damage_kind="magic", desc="A festering hex: magic damage each turn.")
stat_def("walpurgisnacht", "Walpurgisnacht", "dot_amp", False, pct=0.6, desc="Your damage over time deals 60% more.")
stat_def("bark_skin", "Bark Skin", "damage_taken_mod", False, pct=-0.3, desc="Takes 30% less damage.")
stat_def("combustion", "Combustion", "crit_mod", False, crit=50, desc="+50% critical strike chance.")
stat_def("icy_veins", "Icy Veins", "damage_dealt_mod", False, pct=0.25, desc="+25% damage dealt.")

# --------------------------------------------------------------------------- Warrior

item("linden_shield", "Linden Round Shield", "off_hand", "shield", "warrior", "shieldwall", "#9a6a3a",
     "Lime-wood boards under a rawhide face, the kind a shield-wall locks together. Light, and it bites back.",
     armor=26, stats={"block": 7, "salt": 3, "max_hp": 20})
spec("shieldwall", "warrior", "Shieldwall", "Schildwall", "salt", "linden_shield",
     "Plant your feet and let them break on you: blocks, bashes and outlasting the enemy.",
     {"name": "Bulwark", "desc": "+{0} block chance; blocked hits lose {1} more of their damage.",
      "mods": [mod("block", 4, per_level=1), mod("block_strength", 0.1, per_level=0.02, fmt="pct")]},
     [skill("shield_bash", "Shield Bash", "Slam your shield into the enemy: interrupts a wind-up, and your shield is set: "
            "every physical hit against you is blocked for 2 turns.",
            [dmg(weapon=0.8, stat="iron", scale=0.6), {"type": "interrupt", "lockout": 1}, status("shield_set", 2, target="self")],
            "shield", cost={"resource": 15}, cooldown=3, requires={"offhand": "shield"}, ai={"self_missing": "shield_set"}),
      skill("last_stand", "Last Stand", "Dig in: restore 25% of your max HP. Costs no Rage.",
            [{"type": "heal", "pct_max_hp": 0.25}], "heal", target="self", tags=["defensive"], cooldown=7,
            ai={"hp_below": 0.4}),
      skill("unbroken", "Unbroken", "Capstone. For 3 turns every physical hit against you is blocked and 30% of the damage "
            "you take is thrown back. Once per fight.",
            [status("shield_set", 3), status("spiked", 3), {"type": "resource", "amount": 30}], "tower", target="self",
            tags=["defensive"], once_per_fight=True, ai={"hp_below": 0.7})],
     [[opt("sw_iron_rim", "Iron Rim", "Shield Bash deals +40% damage.", [mod("skill_damage_pct", 0.4, "shield_bash")]),
       opt("sw_quick_bash", "Quick Bash", "Shield Bash cooldown -1.", [mod("skill_cooldown", -1, "shield_bash")]),
       opt("sw_stout", "Stout Heart", "+10% max HP.", [mod("stat_pct", 0.1, "max_hp")])],
      [opt("sw_vengeance", "Vengeance", "Heavy Blow deals +25% damage (Revenge makes it hit harder still).",
           [mod("skill_damage_pct", 0.25, "heavy_blow")]),
       opt("sw_hold_line", "Hold the Line", "Shield Wall cooldown -2.", [mod("skill_cooldown", -2, "shield_wall")]),
       opt("sw_bracing", "Bracing", "+4 block and +3 deflect.", [mod("block", 4), mod("deflect", 3)])],
      [opt("sw_last_bastion", "Last Bastion", "Last Stand heals 50% more.", [mod("skill_heal_pct", 0.5, "last_stand")]),
       opt("sw_iron_wall", "Wall of Iron", "+5 Constitution and +3 Strength.", [mod("stat_flat", 5, "salt"), mod("stat_flat", 3, "iron")]),
       opt("sw_angry_wall", "Grudge", "+4 Rage for every hit you deal.", [mod("rage_on_hit", 4)])]],
     "The linden shield: Shieldwall (Constitution). Block, bash, outlast.")

item("bearded_axe", "Bearded Axe", "main_hand", "axe", "warrior", "berserker", "#b8bec6",
     "A long-hafted axe with a hooked beard. Swung two-handed, it is all edge.",
     damage=19, scaling="iron", two_handed=True, stats={"flame": 3, "crit": 4, "max_hp": 20})
spec("berserker", "warrior", "Berserker", "Berserker", "iron", "bearded_axe",
     "Blood for blood: every wound they give you, you take back. Wergeld heals, the axe drinks, and what overflows "
     "hardens into a Blood Shield.",
     {"name": "Wolf's Blood", "desc": "Your hits heal you for {0} of the damage dealt. Healing past full HP becomes a "
      "Blood Shield ({1} of the overflow, up to a quarter of your max HP).",
      "mods": [mod("lifesteal", 0.05, per_level=0.01, fmt="pct"), mod("overheal_shield", 0.5, per_level=0.05, fmt="pct")]},
     [skill("wergeld", "Wergeld", "The blood-price: a heavy blow, and you heal for 30% of the damage you took over your "
            "last two turns (at least 6% of your max HP).",
            [dmg(weapon=1.1, stat="iron", scale=0.6),
             {"type": "heal", "pct_max_hp": 0.06, "recent_taken_pct": 0.3, "target": "self"}],
            "scales", cost={"resource": 25}, ai={"recent_taken_above": 0.15}),
      skill("aderlass", "Bloodletting", "Open a vein: the enemy Bleeds for 4 turns, and the blood is yours - the bleed "
            "heals you for half of its damage.",
            [dmg(weapon=0.6, stat="iron", scale=0.3), status("let_blood", 4, base=4, stat="iron", scale=0.4)], "bleed",
            cost={"resource": 20}, cooldown=3, ai={"target_missing": "let_blood"}),
      skill("berserkergang", "Berserkergang", "Capstone. Go berserk: +35% damage for 3 turns, every hit you land heals you "
            "for 25% of the damage, and 40 Rage. Once per fight.",
            [status("berserkergang", 3, target="self"), {"type": "resource", "amount": 40}], "skull", target="self", tags=["buff"],
            once_per_fight=True, ai={"self_missing": "berserkergang"})],
     [[opt("bz_blood_price", "Blood Price", "Wergeld heals 30% more.", [mod("skill_heal_pct", 0.3, "wergeld")]),
       opt("bz_deep_cut", "Deep Cuts", "Rend and its Bleed deal +60% damage.", [mod("skill_damage_pct", 0.6, "rend")]),
       opt("bz_wolfpelt", "Wolf-pelt", "+10% max HP.", [mod("stat_pct", 0.1, "max_hp")])],
      [opt("bz_thick_blood", "Thick Blood", "Blood Shield: +60% of the overflow, and Wergeld heals 10% more.",
           [mod("overheal_shield", 0.6, fmt="pct"), mod("skill_heal_pct", 0.1, "wergeld")]),
       opt("bz_rampage", "Rampage", "Learn Rampage: four furious axe blows, each at 55% weapon damage.",
           skill=skill("rampage", "Rampage", "Four furious axe blows, each at 55% weapon damage.",
                       [dmg(weapon=0.55, stat="iron", scale=0.3, hits=4)], "whirl", cost={"resource": 40}, cooldown=2)),
       opt("bz_let_more", "Open Veins", "Bloodletting bleeds 40% harder.", [mod("skill_damage_pct", 0.4, "aderlass")])],
      [opt("bz_gang", "Long Gang", "Berserkergang lasts...", [mod("skill_damage_pct", 0.0, "berserkergang")]),
       opt("bz_thirst", "Bloodthirst", "Your hits heal you for 5% more of the damage.", [mod("lifesteal", 0.05)]),
       opt("bz_red_mist", "Red Mist", "Up to +30% damage as your HP falls (the full bonus near death).",
           [mod("low_hp_damage", 0.3, fmt="pct")])]],
     "The bearded axe: Berserker (Strength). Blood for blood.")

item("hunting_bow", "Yew Hunting Bow", "main_hand", "bow", "warrior", "hunter", "#7a5530",
     "A forester's yew bow and a quiver of grey-goose arrows. Draws on Agility: quick hands and a steady eye.",
     damage=18, scaling="tide", two_handed=True, stats={"tide": 6, "crit": 3, "max_hp": 30})
spec("hunter", "warrior", "Hunter", "Jäger", "tide", "hunting_bow",
     "Strike first from range: aimed shots, a boarhound at your heel and the marksman's magic bolt. "
     "A Hunter reads tracks: one win teaches you a foe's habits (its next move).",
     {"name": "First Strike", "desc": "+{0} Agility, you act first each round, and your opening turn deals +{1} damage. "
              "A Hunter carries one more Shot per fight and looses a harder opening volley (+{4}).",
      "mods": [mod("stat_flat", 6, "tide", per_level=1), mod("initiative", 100),
               mod("opening_damage_pct", 0.5, per_level=0.05, fmt="pct"), mod("shots", 1),
               mod("volley_pct", 0.25, fmt="pct")]},
     [skill("aimed_shot", "Aimed Shot", "Loose a heavy broadhead: +30% crit chance, and it ignores half the target's armour.",
            [dmg(weapon=2.3, stat="weapon", scale=1.1, crit_bonus=30, pierce=0.5)], "missiles", cost={"resource": 20}, cooldown=2),
      skill("saupacker", "Boarhound", "Loose the boarhound: it goes for the legs and bites each turn for 4 turns, and the "
            "enemy is Hamstrung (-30% damage) for 3 turns.",
            [status("hamstrung", 3), status("hounded", 4, base=6, stat="weapon", scale=0.5)], "claw", cost={"resource": 15},
            cooldown=4, ai={"target_missing": "hounded"}),
      skill("freischutz", "Freischütz", "Capstone. The marksman's magic bolt: it cannot be blocked, ignores armour and "
            "always strikes true (critical). Once per fight.",
            [dmg(weapon=2.6, stat="weapon", scale=1.3, always_crit=True, unblockable=True, pierce=1.0)], "charge", cost={"resource": 30},
            once_per_fight=True)],
     [[opt("hu_volley", "Volley", "Learn Volley: three quick arrows at 75% weapon damage each.",
           skill=skill("volley", "Volley", "Three quick arrows, each at 75% weapon damage.",
                       [dmg(weapon=0.75, stat="weapon", scale=0.4, hits=3)], "missiles", cost={"resource": 25}, cooldown=1)),
       opt("hu_steady", "Steady Aim", "Aimed Shot deals +30% damage.", [mod("skill_damage_pct", 0.3, "aimed_shot")]),
       opt("hu_fletcher", "Fletcher", "+3 crit chance and +3 Agility.", [mod("crit", 3), mod("stat_flat", 3, "tide")])],
      [opt("hu_hound", "Hound", "placeholder", [mod("skill_damage_pct", 0.0, "saupacker")]),
       opt("hu_ambush", "Ambush", "Your opening turn deals +40% more damage.", [mod("opening_damage_pct", 0.4, fmt="pct")]),
       opt("hu_quick_draw", "Quick Draw", "Aimed Shot cooldown -1 and costs 10 less Rage.",
           [mod("skill_cooldown", -1, "aimed_shot"), mod("skill_cost", -10, "aimed_shot")])],
      [opt("hu_silver", "Silver Bolt", "Freischütz deals +40% damage.", [mod("skill_damage_pct", 0.4, "freischutz")]),
       opt("hu_hunters_eye", "Hunter's Eye", "Critical hits deal +25% more damage.", [mod("crit_damage", 0.25)]),
       opt("hu_pack_leader", "Pack Leader", "The boarhound bites 60% harder.", [mod("skill_damage_pct", 0.6, "saupacker")])]],
     "The yew bow: Hunter (Agility). Strike first, from range.")

item("hirschfanger", "Hirschfänger", "main_hand", "hirschfanger", "warrior", "hunter", "#c9c2b0",
     "A forester's short hanger with a stag-horn grip, and a boar spear slung across the back. Close work, and quick.",
     damage=16, scaling="tide", stats={"tide": 6, "crit": 4, "max_hp": 15})
path("hunter", "bow", "Hunter: Longbow", "Jäger: Langbogen")
path("hunter", "blade", "Hunter: Hirschfänger", "Jäger: Hirschfänger", kit="hirschfanger",
     desc="Close and quick, like a rogue in the woods: every hit leaves Spoor, the Killing Thrust spends it, the blade is "
          "poisoned and you are hard to hit.",
     charges={"max": 5, "name": "Spoor"},
     mastery={"name": "Fleet-foot", "desc": "+{0} Agility, you act first each round, {2}% chance to dodge a direct hit, and "
              "every hit you land leaves {1} Spoor (up to 5).",
              "mods": [mod("stat_flat", 6, "tide", per_level=1), mod("charges_on_hit", 1), mod("evade", 12, per_level=1),
                       mod("initiative", 100)]},
     skills=[skill("fangstoss", "Killing Thrust", "The hunter's last stab: spend all Spoor for a thrust that deals more "
                   "damage for every Spoor spent.",
                   [dmg(weapon=0.85, stat="weapon", scale=0.5, per_charge=True)], "sword",
                   cost={"resource": 10, "charges": "all", "min_charges": 1}, ai={"charges_at_least": 4}),
             skill("wolfsbane", "Wolfsbane", "Coat the blade in wolfsbane: for 4 turns every physical hit you land adds a "
                   "stack of Poison (up to 5, for 3 turns).",
                   [status("wolfsbane_coat", 4, base=3, stat="tide", scale=0.18)], "flask", target="self", tags=["buff"],
                   cost={"resource": 15}, cooldown=5, ai={"self_missing": "wolfsbane_coat"}),
             skill("saufeder", "Boar Spear", "Capstone. Brace the boar spear and lunge: a thrust that cannot be blocked or "
                   "dodged, heavy damage, and the enemy is Pinned and loses its next turn. 3 Spoor. Once per fight.",
                   [dmg(weapon=2.4, stat="weapon", scale=1.1, unblockable=True), status("pinned", 1),
                    {"type": "charges", "amount": 3}], "spear", cost={"resource": 30}, once_per_fight=True)],
     rows=[[opt("hb_twin", "Twin Cuts", "Learn Twin Cuts: two quick cuts at 55% weapon damage (2 Spoor).",
                skill=skill("twin_cuts", "Twin Cuts", "Two quick cuts, each at 55% weapon damage.",
                            [dmg(weapon=0.55, stat="weapon", scale=0.35, hits=2)], "daggers", cost={"resource": 10})),
            opt("hb_sharp", "Sharp Fang", "The Killing Thrust deals +25% damage.", [mod("skill_damage_pct", 0.25, "fangstoss")]),
            opt("hb_keen", "Keen Edge", "+6% crit chance.", [mod("crit", 6)])],
           [opt("hb_poison", "Poison", "placeholder", [mod("skill_damage_pct", 0.0, "wolfsbane")]),
            opt("hb_sidestep", "Sidestep", "Learn Sidestep: dodge half of all direct hits for 2 turns. Does not use your turn.",
                skill=skill("sidestep", "Sidestep", "Light on your feet: dodge half of all direct hits for 2 enemy turns. "
                            "Does not use your turn.", [status("sidestep", 2, target="self")], "counter", target="self",
                            tags=["defensive"], cost={"resource": 15}, cooldown=6, free_action=True,
                            ai={"hp_below": 0.75, "self_missing": "sidestep"})),
            opt("hb_light_feet", "Light Feet", "+6% chance to dodge.", [mod("evade", 6)])],
           [opt("hb_spear", "Spear", "placeholder", [mod("skill_damage_pct", 0.0, "saufeder")]),
            opt("hb_bone", "Cut to the Bone", "Critical hits deal +30% more damage, and a critical hit leaves 1 more Spoor.",
                [mod("crit_damage", 0.3), mod("charges_on_crit", 1)]),
            opt("hb_venom", "Strong Venom", "Poison and other damage over time deal +50% damage.", [mod("dot_pct", 0.5, fmt="pct")])]],
     pick_text="The Hirschfänger: Hunter (Agility). Close, quick and poisoned.")

# --------------------------------------------------------------------------- Paladin

item("donars_hammer", "Donar's Hammer", "main_hand", "warhammer", "paladin", "donar", "#c8a24a",
     "A two-handed warhammer with a thunder-wheel on the head, from the shrine of the old storm god at the Abbey wall.",
     damage=22, scaling="iron", two_handed=True, stats={"iron": 4, "crit": 2})
spec("donar", "paladin", "Donar's Hammer", "Donars Hammer", "iron", "donars_hammer",
     "Holy thunder in both hands: build Holy Power, then bring the verdict down.",
     {"name": "Stormcaller", "desc": "+{0} holy damage and Thunder Verdict deals +{1} damage.",
      "mods": [mod("damage_kind_pct", 0.15, "holy", per_level=0.03, fmt="pct"),
               mod("skill_damage_pct", 0.2, "thunder_verdict", per_level=0.04, fmt="pct")]},
     [skill("thunder_verdict", "Thunder Verdict", "Donar's Verdict: at 3 Holy Power your Righteous Strike becomes this thunderclap, harder than a plain Verdict (the Judged mark counts double too).",
            [dmg("holy", base=24, weapon=2.2, stat="iron", scale=1.5, mark_mult=2.0)], "hammer", cost={"charges": 3}),
      skill("wings_of_thunder", "Wings of Thunder", "Storm-wings of light: +30% damage for 3 turns and 2 Holy Power.",
            [status("wings_of_thunder", 3, target="self"), {"type": "charges", "amount": 2}], "halo", target="self",
            tags=["buff"], cost={"resource": 20}, cooldown=6, ai={"self_missing": "wings_of_thunder"}),
      skill("donnerkeil", "Donnerkeil", "Capstone. Call down Donar's thunderbolt (wind-up): huge holy damage, and the enemy "
            "is Thunderstruck and loses its next turn. Once per fight.",
            [dmg("holy", base=30, weapon=2.2, stat="iron", scale=1.4), status("thunderstruck", 1)], "holy_bolt",
            cost={"resource": 30}, wind_up=True, once_per_fight=True)],
     [[opt("dh_storm_strike", "Storm Strike", "Learn Storm Strike: two quick hammer blows and 1 Holy Power.",
           skill=skill("storm_strike", "Storm Strike", "Two quick hammer blows (70% weapon damage each). Grants 1 Holy Power.",
                       [dmg(weapon=0.7, stat="iron", scale=0.4, hits=2), {"type": "charges", "amount": 1}], "hammer",
                       cost={"resource": 15}, cooldown=2)),
       opt("dh_verdict", "Heavy Verdict", "Thunder Verdict deals +25% damage.", [mod("skill_damage_pct", 0.25, "thunder_verdict")]),
       opt("dh_zeal", "Zeal", "Righteous Strike deals +25% damage.", [mod("skill_damage_pct", 0.25, "righteous_strike")])],
      [opt("dh_reckoning", "Final Reckoning", "Learn Final Reckoning: wind up, then a holy blast that leaves the enemy Judged.",
           skill=skill("final_reckoning", "Final Reckoning", "Wind up, then a holy blast that leaves the enemy Judged.",
                       [dmg("holy", base=16, weapon=1.4, stat="iron", scale=1.0), status("judged", 2)], "scales",
                       cost={"resource": 25}, cooldown=4, wind_up=True)),
       opt("dh_long_wings", "Long Wings", "Wings of Thunder cooldown -2.", [mod("skill_cooldown", -2, "wings_of_thunder")]),
       opt("dh_purpose", "Divine Purpose", "Divine Purpose procs 15% more often.", [mod("proc_chance", 0.15, "divine_purpose")])],
      [opt("dh_thunderhead", "Thunderhead", "Donnerkeil deals +40% damage.", [mod("skill_damage_pct", 0.4, "donnerkeil")]),
       opt("dh_might", "Hammer-arm", "+6 Strength.", [mod("stat_flat", 6, "iron")]),
       opt("dh_storm_crit", "Eye of the Storm", "+5% crit chance and critical hits deal +20% more damage.",
           [mod("crit", 5), mod("crit_damage", 0.2)])]],
     "Donar's hammer: Donar's Hammer (Strength). Holy thunder, two-handed.")

item("wendels_reliquary", "Saint Wendel's Reliquary", "trinket", "trinket", "paladin", "hospitaller", "#e0c080",
     "A silver box no bigger than a fist, holding a splinter of the Saint's crook. It is warm on cold nights.",
     stats={"salt": 5, "max_hp": 30, "resource_regen": 1})
spec("hospitaller", "paladin", "Hospitaller", "Hospitaliter", "salt", "wendels_reliquary",
     "Mend, shield and outlast: Holy Shock strikes the enemy or heals you, whichever is needed.",
     {"name": "Mercy", "desc": "Heals are up to +{0} stronger the lower your HP.",
      "mods": [mod("low_hp_heal", 0.25, per_level=0.03, fmt="pct")]},
     [skill("holy_shock", "Holy Shock", "A burst of holy light: below 60% HP it heals you, otherwise it strikes the enemy. "
            "Grants 1 Holy Power.",
            [dmg("holy", base=16, stat="salt", scale=1.3, when={"self_hp_at_least": 0.6}),
             {"type": "heal", "base": 5, "stat": "salt", "scale": 0.7, "target": "self", "when": {"self_hp_below": 0.6}},
             {"type": "charges", "amount": 1}], "holy_bolt", tags=["spell"], cost={"resource": 15}, cooldown=1),
      skill("lay_on_hands", "Lay on Hands", "Restore 40% of your max HP. Once per fight.",
            [{"type": "heal", "pct_max_hp": 0.4}], "heal", target="self", tags=["heal"], once_per_fight=True,
            ai={"hp_below": 0.3}),
      skill("dawnlight", "Dawnlight", "Capstone. Dawn breaks over you: heal 25% of your max HP, cleanse every debuff and "
            "raise a Blessed Ward that absorbs damage. Once per fight.",
            [{"type": "heal", "pct_max_hp": 0.25}, {"type": "cleanse", "what": "debuff"},
             status("blessed_ward", 4, base=20, stat="salt", scale=1.5)], "sun", target="self", tags=["heal"],
            once_per_fight=True, ai={"hp_below": 0.5})],
     [[opt("ho_cleanse", "Cleanse", "Learn Cleanse: remove every debuff from yourself and heal a little.",
           skill=skill("cleanse", "Cleanse", "Remove every debuff from yourself and heal a little.",
                       [{"type": "cleanse", "what": "debuff"}, {"type": "heal", "base": 8, "stat": "salt", "scale": 0.5}],
                       "aegis", target="self", tags=["heal"], cost={"resource": 15}, cooldown=3, ai={"self_debuffed": True})),
       opt("ho_shock", "Bright Shock", "Holy Shock heals and hurts 30% more.",
           [mod("skill_damage_pct", 0.3, "holy_shock"), mod("skill_heal_pct", 0.3, "holy_shock")]),
       opt("ho_devout", "Devout", "+6 Constitution.", [mod("stat_flat", 6, "salt")])],
      [opt("ho_ward", "Blessed Ward", "Learn Blessed Ward: a shield of light that absorbs damage for 4 turns.",
           skill=skill("blessed_ward", "Blessed Ward", "A shield of light that absorbs damage for 4 turns.",
                       [status("blessed_ward", 4, base=15, stat="salt", scale=1.2)], "barrier", target="self",
                       tags=["defensive"], cost={"resource": 20}, cooldown=4, ai={"self_missing": "blessed_ward"})),
       opt("ho_mending", "Deep Mending", "Mending Light heals 25% more.", [mod("skill_heal_pct", 0.25, "mending_light")]),
       opt("ho_plate", "Shield-bearer", "+12% max HP and +3 block.", [mod("stat_pct", 0.12, "max_hp"), mod("block", 3)])],
      [opt("ho_dawn", "First Light", "Dawnlight heals 30% more.", [mod("skill_heal_pct", 0.3, "dawnlight")]),
       opt("ho_spring", "Spring of Grace", "+3 Mana each turn.", [mod("resource_regen", 3)]),
       opt("ho_martyr", "Martyr", "Mercy grows: up to +20% more healing at low HP.", [mod("low_hp_heal", 0.2, fmt="pct")])]],
     "The reliquary: Hospitaller (Constitution). Mend, shield, outlast.")

item("sunna_censer", "Sunna's Censer", "off_hand", "censer", "paladin", "sunpriest", "#d8a040",
     "A brass censer on a chain, pierced with suns. The smoke smells of resin and summer, and it glows when you pray.",
     ward=10, stats={"flame": 8, "resource_max": 20})
spec("sunpriest", "paladin", "Sun-priest", "Sonnenpriester", "flame", "sunna_censer",
     "Sunna's voice: holy bolts from range and burning light that will not go out.",
     {"name": "Midsummer", "desc": "+{0} Intellect, holy fire burns {1} harder, and +{2} holy damage.",
      "mods": [mod("stat_flat", 4, "flame", per_level=1), mod("dot_pct", 0.2, per_level=0.04, fmt="pct"),
               mod("damage_kind_pct", 0.1, "holy", per_level=0.02, fmt="pct")]},
     [skill("smite", "Smite", "A bolt of sunlight. Grants 1 Holy Power.",
            [dmg("holy", base=18, stat="flame", scale=1.2), {"type": "charges", "amount": 1}], "sun", tags=["spell"],
            cost={"resource": 15}),
      skill("searing_light", "Searing Light", "Holy light that sears: damage now and Sunburn for 4 turns.",
            [dmg("holy", base=8, stat="flame", scale=0.6), status("sun_burn", 4, base=5, stat="flame", scale=0.45)], "flame",
            tags=["spell"], cost={"resource": 20}, cooldown=2, ai={"target_missing": "sun_burn"}),
      skill("sunnas_wrath", "Sunna's Wrath", "Capstone. Open the sky (wind-up): a pillar of sunfire that Dazzles the enemy "
            "(-25% damage) and leaves it burning. Once per fight.",
            [dmg("holy", base=30, stat="flame", scale=1.8), status("dazzled", 3), status("sun_burn", 4, base=6, stat="flame", scale=0.5)],
            "burst", tags=["spell"], cost={"resource": 35}, wind_up=True, once_per_fight=True)],
     [[opt("sp_penance", "Penance", "Learn Penance: three bolts of light.",
           skill=skill("penance", "Penance", "Three bolts of light, each at 45% of a Smite. Grants 1 Holy Power.",
                       [dmg("holy", base=7, stat="flame", scale=0.5, hits=3), {"type": "charges", "amount": 1}], "missiles",
                       tags=["spell"], cost={"resource": 25}, cooldown=2)),
       opt("sp_smite", "Hallowed Smite", "Smite deals +25% damage.", [mod("skill_damage_pct", 0.25, "smite")]),
       opt("sp_choir", "Choir", "+20 max Mana and +2 Mana each turn.", [mod("resource_max", 20), mod("resource_regen", 2)])],
      [opt("sp_sunbeam", "Sunbeam", "Learn Sunbeam: a long beam (wind-up) that stuns.",
           skill=skill("sunbeam", "Sunbeam", "Wind up a beam of sunlight that deals holy damage and Stuns the enemy.",
                       [dmg("holy", base=14, stat="flame", scale=1.0), status("stun", 1)], "sun", tags=["spell"],
                       cost={"resource": 25}, cooldown=5, wind_up=True)),
       opt("sp_long_summer", "Long Summer", "Sunburn lasts 2 turns longer.", [mod("dot_turns", 2)]),
       opt("sp_bright", "Brightness", "+6% crit chance.", [mod("crit", 6)])],
      [opt("sp_wrath", "Sunna's Fury", "Sunna's Wrath deals +40% damage.", [mod("skill_damage_pct", 0.4, "sunnas_wrath")]),
       opt("sp_purge", "Purging Fire", "Searing Light and Sunburn deal +40% damage.", [mod("skill_damage_pct", 0.4, "searing_light")]),
       opt("sp_halo", "Halo", "Mending Light heals 30% more.", [mod("skill_heal_pct", 0.3, "mending_light")])]],
     "The censer: Sun-priest (Intellect). Holy fire from range.")

# --------------------------------------------------------------------------- Mage

item("mandrake_root", "Mandrake Root", "off_hand", "root", "mage", "rootwitch", "#8a6a4a",
     "An Alraune, dug at midnight under a gallows-oak, swaddled in red cloth. It is shaped like a little man, and it mutters.",
     stats={"salt": 4, "flame": 4, "max_hp": 20})
spec("rootwitch", "mage", "Root-witch", "Moosweib", "salt", "mandrake_root",
     "The forest's patience and the witch's spite: hexes that fester, nettles that sting, moonlight that cuts, and the "
     "Alp that drinks from the sleeper.",
     {"name": "Wild Growth", "desc": "Damage over time deals +{0} damage and heals you for {1} of it. +{2} Constitution.",
      "mods": [mod("dot_pct", 0.2, per_level=0.04, fmt="pct"), mod("dot_drain", 0.06, per_level=0.01, fmt="pct"),
               mod("stat_flat", 3, "salt", per_level=1)]},
     [skill("hexenschuss", "Witch-shot", "The witch's shot: a stab of magic, and a Hex that festers for 5 turns.",
            [dmg("magic", base=6, stat="flame", scale=0.45), status("hexed", 5, base=3, stat="flame", scale=0.3)], "hex",
            tags=["spell"], cost={"resource": 15}, ai={"target_missing": "hexed"}),
      skill("alpdruck", "Nightmare", "The Alp sits on the enemy's chest and drinks: magic damage, +25% for every damage-over-"
            "time effect on it, and you heal for half the damage.",
            [dmg("magic", base=12, stat="flame", scale=0.85, per_dot_pct=0.25, lifesteal=0.5)], "skull", tags=["spell"],
            cost={"resource": 20}, cooldown=1),
      skill("walpurgisnacht", "Walpurgisnacht", "Capstone. Witches' night: for 2 turns your damage over time deals 60% more, "
            "the enemy is Hexed anew and stung by 2 Nettles. Once per fight.",
            [status("walpurgisnacht", 2, target="self"), status("hexed", 5, base=3, stat="flame", scale=0.3),
             status("nettles", 4, base=3, stat="flame", scale=0.25, stacks=2)], "star", tags=["spell"],
            cost={"resource": 30}, once_per_fight=True, ai={"target_missing": "nettles"})],
     [[opt("rw_nettles", "Nettle Sting", "Learn Nettle Sting: a lash of nettles that stacks (up to 5).",
           skill=skill("nettle_sting", "Nettle Sting", "A lash of stinging nettles: adds a stack of Nettles (up to 5) and refreshes them.",
                       [dmg("magic", base=7, stat="flame", scale=0.45), status("nettles", 4, base=3, stat="flame", scale=0.3)], "bleed",
                       tags=["spell"], cost={"resource": 12})),
       opt("rw_roots", "Binding Roots", "Learn Binding Roots: once a fight, the enemy is Rooted (loses its next turn) and stung by nettles.",
           skill=skill("binding_roots", "Binding Roots", "Roots burst from the ground: the enemy is Rooted (loses its next "
                       "turn) and poisoned by nettles. Once per fight.",
                       [dmg("magic", base=6, stat="flame", scale=0.4), status("rooted", 1),
                        status("nettles", 3, base=3, stat="flame", scale=0.25)],
                       "claw", tags=["spell"], cost={"resource": 20}, once_per_fight=True, ai={"target_missing": "rooted"})),
       opt("rw_sharp_hex", "Sharper Hex", "Witch-shot and its Hex deal +30% damage.", [mod("skill_damage_pct", 0.3, "hexenschuss")])],
      [opt("rw_moon", "Crescent Moon", "Learn Crescent Moon: a blade of moonlight (wind-up), always critical on a Hexed enemy.",
           skill=skill("mondsichel", "Crescent Moon", "Wind up a blade of moonlight: heavy magic damage, always critical "
                       "against a Hexed enemy.",
                       [dmg("magic", base=20, stat="flame", scale=1.3, crit_if_target_status=["hexed"])], "moon",
                       tags=["spell"], cost={"resource": 30}, cooldown=3, wind_up=True)),
       opt("rw_bark", "Bark Skin", "Learn Bark Skin: take 30% less damage for 3 turns.",
           skill=skill("bark_skin", "Bark Skin", "Your skin turns to oak bark: take 30% less damage for 3 turns.",
                       [status("bark_skin", 3)], "tower", target="self", tags=["defensive"], cost={"resource": 20}, cooldown=6,
                       ai={"hp_below": 0.7, "self_missing": "bark_skin"})),
       opt("rw_alp", "Alp", "placeholder", [mod("skill_damage_pct", 0.0, "alpdruck")])],
      [opt("rw_night", "Night", "placeholder", [mod("skill_damage_pct", 0.0, "walpurgisnacht")]),
       opt("rw_old_growth", "Old Growth", "Damage over time deals +30% more.", [mod("dot_pct", 0.3, fmt="pct")]),
       opt("rw_blood_moss", "Blood-moss", "Your damage over time heals you for 10% more of it.", [mod("dot_drain", 0.1, fmt="pct")])]],
     "The mandrake root: Root-witch (Constitution). Hexes, nettles, moonlight.")

item("ember_brazier", "Ember Brazier", "off_hand", "brazier", "mage", "hearthfire", "#e06a2a",
     "A little iron brazier on a chain, its coals lit from the Abbey's Easter fire. They have not gone out since.",
     stats={"flame": 7, "crit": 4})
spec("hearthfire", "mage", "Hearthfire", "Herdfeuer", "flame", "ember_brazier",
     "Burst fire: long wind-ups, huge crits and burns that spread.",
     {"name": "Kindling", "desc": "Burns deal +{0} damage and critical hits +{1} more.",
      "mods": [mod("dot_pct", 0.25, per_level=0.05, fmt="pct"), mod("crit_damage", 0.15, per_level=0.03, fmt="pct")]},
     [skill("pyroblast", "Pyroblast", "Gather a ball of fire the size of a cart-wheel (wind-up), then hurl it: huge fire damage "
            "and Burning.",
            [dmg("magic", base=26, stat="flame", scale=1.8), status("burn", 3, base=5, stat="flame", scale=0.35)], "flame",
            tags=["spell"], cost={"resource": 35}, cooldown=2, wind_up=True),
      skill("combustion", "Combustion", "Your blood runs hot: +50% crit chance for 3 turns and 30 Mana back.",
            [status("combustion", 3, target="self"), {"type": "resource", "amount": 30}], "burst", target="self", tags=["buff"],
            cooldown=5, ai={"self_missing": "combustion"}),
      skill("phoenix_flame", "Phoenix Flame", "Capstone. A phoenix of fire tears through the enemy, setting it Burning, and "
            "you heal 20% of your max HP. Once per fight.",
            [dmg("magic", base=28, stat="flame", scale=1.8, crit_bonus=20), status("burn", 4, base=6, stat="flame", scale=0.4),
             {"type": "heal", "pct_max_hp": 0.2, "target": "self"}], "flame", tags=["spell"], cost={"resource": 30},
            once_per_fight=True)],
     [[opt("hf_ignite", "Ignite", "Fireball sets the target Burning 50% more often.",
           [mod("skill_status_chance", 0.5, "fireball")]),
       opt("hf_hot_hands", "Hot Hands", "Pyroblast costs 10 less Mana.", [mod("skill_cost", -10, "pyroblast")]),
       opt("hf_blast", "Scorch", "Fire Blast deals +30% damage.", [mod("skill_damage_pct", 0.3, "fire_blast")])],
      [opt("hf_living_ember", "Living Ember", "Learn Living Ember: a small spirit of fire that burns the enemy for 4 turns.",
           skill=skill("living_ember", "Living Ember", "Release a living ember: the enemy Burns for 4 turns.",
                       [status("burn", 4, base=5, stat="flame", scale=0.32)], "burst", tags=["spell"], cost={"resource": 15},
                       cooldown=4, ai={"target_missing": "burn"})),
       opt("hf_long_burn", "Long Burn", "Combustion cooldown -2.", [mod("skill_cooldown", -2, "combustion")]),
       opt("hf_pyro", "Greater Pyroblast", "Pyroblast deals +25% damage.", [mod("skill_damage_pct", 0.25, "pyroblast")])],
      [opt("hf_phoenix", "Rebirth", "Phoenix Flame deals +40% damage.", [mod("skill_damage_pct", 0.4, "phoenix_flame")]),
       opt("hf_inferno", "Inferno", "Critical hits deal +30% more damage.", [mod("crit_damage", 0.3)]),
       opt("hf_heat", "Heat Shimmer", "+6% crit chance.", [mod("crit", 6)])]],
     "The ember brazier: Hearthfire (Intellect). Burst fire.")

item("holle_snowglass", "Frau Holle's Snow-glass", "off_hand", "snowglass", "mage", "frost", "#bfe6f5",
     "A ball of clear ice that never melts. Shake it and snow falls inside - and, some say, outside as well.",
     stats={"flame": 5, "tide": 4, "resource_regen": 2})
spec("frost", "mage", "Holle's Frost", "Frau Holles Frost", "tide", "holle_snowglass",
     "Frau Holle shakes her pillows: Chill, Freeze, then Shatter what is frozen.",
     {"name": "Shatter", "desc": "+{0} damage to Chilled targets, twice that to Frozen ones. +{1} Agility.",
      "mods": [mod("shatter_pct", 0.3, per_level=0.05, fmt="pct"), mod("stat_flat", 3, "tide", per_level=1)]},
     [skill("frost_nova", "Frost Nova", "A ring of frost: the enemy is Frozen and loses its next turn.",
            [dmg("magic", base=6, stat="flame", scale=0.4), status("frozen", 1)], "snow", tags=["spell"],
            cost={"resource": 20}, cooldown=4, ai={"target_missing": "frozen"}),
      skill("ice_lance", "Ice Lance", "A quick lance of ice: cheap, and it deals triple damage to Frozen targets.",
            [dmg("magic", base=7, stat="flame", scale=0.5, bonus_vs={"statuses": ["frozen"], "pct": 2.0})], "ice",
            tags=["spell"], cost={"resource": 10}),
      skill("absolute_zero", "Absolute Zero", "Capstone. The air itself freezes: very heavy frost damage, and the enemy is "
            "Frozen for a turn. Once per fight.",
            [dmg("magic", base=30, stat="flame", scale=1.9), status("frozen", 1)], "snow", tags=["spell"],
            cost={"resource": 35}, once_per_fight=True)],
     [[opt("fr_frozen_orb", "Frozen Orb", "Learn Frozen Orb: a rolling orb that hits 3 times and Chills.",
           skill=skill("frozen_orb", "Frozen Orb", "A rolling orb of frost: three hits that Chill the enemy.",
                       [dmg("magic", base=5, stat="flame", scale=0.35, hits=3), status("chill", 3, stacks=2)], "barrier",
                       tags=["spell"], cost={"resource": 30}, cooldown=3)),
       opt("fr_winter", "Long Winter", "Frost Nova cooldown -1.", [mod("skill_cooldown", -1, "frost_nova")]),
       opt("fr_bitter", "Bitter Cold", "Frostbolt deals +30% damage.", [mod("skill_damage_pct", 0.3, "frostbolt")])],
      [opt("fr_glacial", "Glacial Spike", "Learn Glacial Spike: a great spike of ice (wind-up), crit against Chilled targets.",
           skill=skill("glacial_spike", "Glacial Spike", "Wind up a great spike of ice: heavy damage, always critical against "
                       "Chilled or Frozen targets.",
                       [dmg("magic", base=22, stat="flame", scale=1.4, crit_if_target_status=["chill", "frozen"])], "ice",
                       tags=["spell"], cost={"resource": 30}, cooldown=3, wind_up=True)),
       opt("fr_icy_veins", "Icy Veins", "Learn Icy Veins: +25% damage for 3 turns and 30 Mana back.",
           skill=skill("icy_veins", "Icy Veins", "Ice in your veins: +25% damage for 3 turns and 30 Mana back.",
                       [status("icy_veins", 3), {"type": "resource", "amount": 30}], "mana", target="self", tags=["buff"],
                       cooldown=6, ai={"self_missing": "icy_veins"})),
       opt("fr_lance", "Splintering Lance", "Ice Lance deals +40% damage.", [mod("skill_damage_pct", 0.4, "ice_lance")])],
      [opt("fr_zero", "Deep Freeze", "Absolute Zero deals +40% damage.", [mod("skill_damage_pct", 0.4, "absolute_zero")]),
       opt("fr_shatter", "Shatterpoint", "Shatter bonus +25%.", [mod("shatter_pct", 0.25, fmt="pct")]),
       opt("fr_snowfall", "Snowfall", "+3 Mana each turn and +4 Agility.", [mod("resource_regen", 3), mod("stat_flat", 4, "tide")])]],
     "The snow-glass: Holle's Frost (Agility). Chill, Freeze, Shatter.")

# --------------------------------------------------------------------------- Level 12 and 14 (0.67)
# Chapter 2 raises the cap to 15: every spec (and the Hunter's blade path) gains an ability of its own at level 12, given
# outright like the signature, and a fourth pick-one-of-three row at level 14 that shapes it.
LATE_SKILL_LEVEL = 12
LATE_ROW_LEVEL = 14
stat_def("sanctuary", "Sanctuary", "damage_taken_mod", False, pct=-0.3, desc="Under the church's protection: takes 30% less damage.")


def late(sid, skill_id, row, pid=None):
    v = SPECS[sid] if pid is None else SPECS[sid]["paths"][pid]
    assert len(row) == 3 and skill_id in SKILLS, (sid, pid)
    v["skills"] = v["skills"] + [{"id": skill_id, "level": LATE_SKILL_LEVEL}]
    v["rows"] = v["rows"] + [{"level": LATE_ROW_LEVEL, "options": row}]


late("shieldwall", skill("shield_charge", "Shield Charge", "Run in behind your shield: a heavy hit, and the rim's iron "
                         "spikes reflect 30% of direct damage back for 2 turns.",
                         [dmg(weapon=1.2, stat="iron", scale=0.7), status("spiked", 2, target="self")], "shield",
                         cost={"resource": 20}, cooldown=4, requires={"offhand": "shield"}, ai={"self_missing": "spiked"}),
     [opt("sw_iron_charge", "Iron Charge", "Shield Charge deals +40% damage.", [mod("skill_damage_pct", 0.4, "shield_charge")]),
      opt("sw_thorned", "Thorned Rim", "Shield Charge cooldown -1.", [mod("skill_cooldown", -1, "shield_charge")]),
      opt("sw_steadfast", "Steadfast", "+8% max HP and +3% block.", [mod("stat_pct", 0.08, "max_hp"), mod("block", 3)])])
late("berserker", skill("blood_oath", "Blood Oath", "Swear on your own blood: a huge axe blow that heals you for half "
                        "the damage it deals.",
                        [dmg(weapon=1.5, stat="iron", scale=0.9, lifesteal=0.5)], "bleed", cost={"resource": 30}, cooldown=3),
     [opt("be_oathbound", "Oathbound", "Blood Oath deals +30% damage.", [mod("skill_damage_pct", 0.3, "blood_oath")]),
      opt("be_hungry_axe", "Hungry Axe", "Heal for 5% of all damage you deal.", [mod("lifesteal", 0.05)]),
      opt("be_thick_hide", "Bear-hide", "+10% max HP.", [mod("stat_pct", 0.1, "max_hp")])])
late("hunter", skill("arrow_storm", "Arrow Storm", "Empty half the quiver into the sky: four arrows fall, each at 55% "
                     "weapon damage.",
                     [dmg(weapon=0.55, stat="weapon", scale=0.35, hits=4)], "missiles", cost={"resource": 30}, cooldown=3),
     [opt("hu_heavy_arrows", "Heavy Arrows", "Arrow Storm deals +30% damage.", [mod("skill_damage_pct", 0.3, "arrow_storm")]),
      opt("hu_full_quiver", "Full Quiver", "Arrow Storm cooldown -1.", [mod("skill_cooldown", -1, "arrow_storm")]),
      opt("hu_eagle_eye", "Eagle Eye", "+5% critical strike chance.", [mod("crit", 5)])])
late("hunter", skill("wolfs_dance", "Wolf's Dance", "Two quick cuts and a step aside: 70% weapon damage twice, and you "
                     "dodge half of all direct hits until your next turn.",
                     [dmg(weapon=0.7, stat="weapon", scale=0.4, hits=2), status("sidestep", 1, target="self")], "daggers",
                     cost={"resource": 25}, cooldown=4, ai={"self_missing": "sidestep"}),
     [opt("hb_pack", "Pack Hunter", "Wolf's Dance deals +30% damage.", [mod("skill_damage_pct", 0.3, "wolfs_dance")]),
      opt("hb_light_feet", "Light on the Feet", "Wolf's Dance cooldown -1.", [mod("skill_cooldown", -1, "wolfs_dance")]),
      opt("hb_grey_coat", "Grey Coat", "+5% chance to dodge direct hits.", [mod("evade", 5)])], pid="blade")
late("donar", skill("thunderclap", "Thunderclap", "Clap Donar's hammer to the ground: holy damage, a 35% chance the "
                    "enemy is Thunderstruck and loses its turn, and 1 Holy Power.",
                    [dmg("holy", base=14, weapon=0.8, stat="iron", scale=0.9), status("thunderstruck", 1, chance=0.35),
                     {"type": "charges", "amount": 1}], "holy_bolt", cost={"resource": 25}, cooldown=4),
     [opt("do_rolling", "Rolling Thunder", "Thunderclap deals +30% damage.", [mod("skill_damage_pct", 0.3, "thunderclap")]),
      opt("do_storm_front", "Storm Front", "Thunderclap cooldown -1.", [mod("skill_cooldown", -1, "thunderclap")]),
      opt("do_blessing", "Donar's Blessing", "+4 Strength and +4 Constitution.", [mod("stat_flat", 4, "iron"), mod("stat_flat", 4, "salt")])])
late("hospitaller", skill("sanctuary", "Sanctuary", "Claim the church's protection: wash away every harmful effect, heal "
                          "15% of your max HP, and take 30% less damage for 2 turns.",
                          [{"type": "cleanse", "what": "debuff"}, {"type": "heal", "pct_max_hp": 0.15},
                           status("sanctuary", 2)], "aegis", target="self", tags=["defensive", "heal"], cost={"resource": 30},
                          cooldown=6, ai={"hp_below": 0.55}),
     [opt("ho_hallowed", "Hallowed Ground", "Sanctuary heals 40% more.", [mod("skill_heal_pct", 0.4, "sanctuary")]),
      opt("ho_open_doors", "Open Doors", "Sanctuary cooldown -2.", [mod("skill_cooldown", -2, "sanctuary")]),
      opt("ho_pilgrim", "Pilgrim's Strength", "+10% max HP.", [mod("stat_pct", 0.1, "max_hp")])])
late("sunpriest", skill("solar_flare", "Solar Flare", "Sunna flares: holy damage, Sunburn for 3 turns, and the enemy is "
                        "Dazzled (25% less damage) for 2.",
                        [dmg("holy", base=16, stat="flame", scale=1.1), status("sun_burn", 3, base=5, stat="flame", scale=0.35),
                         status("dazzled", 2)], "sun", tags=["spell"], cost={"resource": 30}, cooldown=4),
     [opt("su_high_noon", "High Noon", "Solar Flare deals +30% damage.", [mod("skill_damage_pct", 0.3, "solar_flare")]),
      opt("su_midsummer", "Midsummer", "Your damage over time deals 25% more.", [mod("dot_pct", 0.25, fmt="pct")]),
      opt("su_radiance", "Radiance", "Solar Flare cooldown -1.", [mod("skill_cooldown", -1, "solar_flare")])])
late("rootwitch", skill("wild_hunt", "Wild Hunt", "Call the Wild Hunt across the sky: magic damage, +30% for every "
                        "damage-over-time effect on the enemy, and a fresh Hex.",
                        [dmg("magic", base=12, stat="flame", scale=0.8, per_dot_pct=0.3),
                         status("hexed", 3, base=3, stat="flame", scale=0.3)], "hex", tags=["spell"], cost={"resource": 25},
                        cooldown=3),
     [opt("ro_riders", "Riders in the Storm", "Wild Hunt deals +30% damage.", [mod("skill_damage_pct", 0.3, "wild_hunt")]),
      opt("ro_endless", "Endless Night", "Your damage-over-time effects last a turn longer.", [mod("dot_turns", 1)]),
      opt("ro_moss_cloak", "Moss Cloak", "+10% max HP.", [mod("stat_pct", 0.1, "max_hp")])])
late("hearthfire", skill("falling_star", "Falling Star", "Pull a falling star out of the night (wind-up): enormous fire "
                         "damage and Burning.",
                         [dmg("magic", base=30, stat="flame", scale=1.9), status("burn", 3, base=6, stat="flame", scale=0.4)],
                         "burst", tags=["spell"], cost={"resource": 40}, cooldown=4, wind_up=True),
     [opt("he_bright_star", "Bright Star", "Falling Star deals +30% damage.", [mod("skill_damage_pct", 0.3, "falling_star")]),
      opt("he_star_shower", "Star Shower", "Falling Star cooldown -1.", [mod("skill_cooldown", -1, "falling_star")]),
      opt("he_kindled", "Kindled Soul", "+5% critical strike chance.", [mod("crit", 5)])])
late("frost", skill("blizzard", "Holle's Blizzard", "Frau Holle shakes out every pillow at once: three hits of driving "
                    "snow and two stacks of Chill.",
                    [dmg("magic", base=7, stat="flame", scale=0.45, hits=3), status("chill", 3, stacks=2)], "snow",
                    tags=["spell"], cost={"resource": 35}, cooldown=4),
     [opt("fr_heavy_snow", "Heavy Snow", "Holle's Blizzard deals +30% damage.", [mod("skill_damage_pct", 0.3, "blizzard")]),
      opt("fr_white_winter", "White Winter", "Holle's Blizzard cooldown -1.", [mod("skill_cooldown", -1, "blizzard")]),
      opt("fr_frost_ward", "Frost Ward", "+12% Ward.", [mod("stat_pct", 0.12, "ward")])])


def check():
    for sid, s in SPECS.items():
        assert s["kit"] in ITEMS, sid
        for e in s["skills"]:
            assert e["id"] in SKILLS, e
        for v in [s] + list(s.get("paths", {}).values()):
            assert v.get("kit", s["kit"]) in ITEMS, sid
            for r in v.get("rows", []):
                for o in r["options"]:
                    assert o.get("skill", "") == "" or o["skill"] in SKILLS, o
                    assert o.get("desc") != "placeholder", (sid, o["id"])
    for k, sk in SKILLS.items():
        for e in sk["effects"]:
            if e["type"] == "apply_status":
                assert e["status"] in STATUSES or e["status"] in ("judged", "stun", "frozen", "chill", "burn"), (k, e)
    for k, st in STATUSES.items():
        if st["kind"] == "imbue":
            assert st["apply"] in STATUSES, k
    assert len(SPECS) == 9


def main():
    check()
    data = {"_about": "Written by tools/build_specs.py - edit that, not this.", "signature_level": SIGNATURE_LEVEL,
            "specs": SPECS, "skills": SKILLS, "statuses": STATUSES, "items": ITEMS}
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print("wrote %s: %d specs, %d skills, %d statuses, %d items" % (OUT, len(SPECS), len(SKILLS), len(STATUSES), len(ITEMS)))


if __name__ == "__main__":
    main()
