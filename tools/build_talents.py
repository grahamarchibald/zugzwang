#!/usr/bin/env python3
"""Writes data/talents.json: each class's talent tree, where most of its abilities are learned.

    python3 tools/build_talents.py

A class starts with two abilities and its finisher (data/classes.json); everything else is a node here, so a build
is a set of choices: about 9 points by level 10 against some 25 ranks on offer.

Each tree has three themes (columns), each a way to play the class, and three tiers (rows) that open after 0, 3
and 6 points spent. A node is either
  - an ability ("skill"): the first point teaches it, further ranks upgrade it, or
  - a passive: every rank adds the same modifiers.
Every node says what it does ("desc"), when it is worth taking ("why") and what each rank brings ("ranks": text and
modifiers; CharacterData.talent_mods sums the modifiers of the ranks you hold). The talent screens show all of it,
plus how many points sit in each theme, so the tree reads as a choice of who the hero is.
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "data", "talents.json")
SKILLS = json.load(open(os.path.join(ROOT, "data", "skills.json"), encoding="utf-8"))


def m(t, value, key=None):
    d = {"type": t, "value": value}
    if key is not None:
        d[{"stat_flat": "stat", "stat_pct": "stat", "damage_kind_pct": "kind", "proc_chance": "proc"}.get(t, "skill")] = key
    return d


def ability(nid, skill, theme, tier, why, upgrades, requires=()):
    """An ability node: rank 1 teaches `skill`; each entry of `upgrades` is (text, [mods]) for ranks 2, 3..."""
    assert skill in SKILLS, skill
    ranks = [{"text": "Learn %s." % SKILLS[skill]["name"], "mods": []}]
    ranks += [{"text": t, "mods": list(mods)} for t, mods in upgrades]
    return {"id": nid, "name": SKILLS[skill]["name"], "kind": "ability", "skill": skill, "theme": theme, "tier": tier,
            "max_rank": len(ranks), "requires": list(requires), "desc": SKILLS[skill]["desc"], "why": why, "ranks": ranks}


def passive(nid, name, theme, tier, max_rank, per_rank, mods, why, requires=()):
    """A passive: `per_rank` is a format string for the running total, e.g. "+{0}% max HP" with {0} = 5 x rank."""
    ranks = []
    for r in range(1, max_rank + 1):
        ranks.append({"text": per_rank(r), "mods": list(mods)})
    return {"id": nid, "name": name, "kind": "passive", "theme": theme, "tier": tier, "max_rank": max_rank,
            "requires": list(requires), "desc": per_rank(1) + (" per rank." if max_rank > 1 else "."), "why": why,
            "ranks": ranks}


TREES = {}

# --------------------------------------------------------------------------- Warrior
TREES["warrior"] = {
    "name": "Warrior Talents",
    "tier_requirements": [0, 3, 6],
    "themes": [
        {"id": "bulwark", "name": "Bulwark", "de": "Bollwerk",
         "blurb": "Stand in the gap: block, brace and outlast whatever comes."},
        {"id": "bloodletter", "name": "Bloodletter", "de": "Aderlasser",
         "blurb": "Open wounds and keep the Rage flowing; finish what bleeds."},
        {"id": "warlord", "name": "Warlord", "de": "Heerführer",
         "blurb": "Command the fight: shouts, interrupts and Momentum for Bladestorm."},
    ],
    "nodes": [
        ability("w_shield_wall", "shield_wall", "bulwark", 0,
                "It does not use your turn, so there is no reason to save it for later: press it the moment the enemy's "
                "intent shows a heavy hit (red) or a wind-up you cannot interrupt, then attack as normal.",
                [("Iron Drill: Shield Wall's cooldown drops from 6 turns to 4.", [m("skill_cooldown", -2, "shield_wall")])]),
        passive("w_toughness", "Toughness", "bulwark", 0, 3, lambda r: "+%d%% max HP" % (5 * r),
                [m("stat_pct", 0.05, "max_hp")],
                "Plain safety: every point is more room for mistakes, fewer potions and fewer Defends. No damage at all."),
        ability("w_rend", "rend", "bloodletter", 0,
                "Cheap damage that keeps working: put it up early on anything with a lot of HP and renew it when the "
                "Bleed fades. Not worth it on a foe about to fall.",
                [("Deep Wounds: Rend and its Bleed deal +40% damage.", [m("skill_damage_pct", 0.4, "rend")])]),
        ability("w_pummel", "pummel", "warlord", 0,
                "Your answer to wind-ups: when an enemy 'begins' a big move, Pummel stops it and locks it out for two "
                "more turns. Against casters and bosses, keep 10 Rage for it.",
                [("Quick Pommel: cooldown 4 turns to 3, and it costs 5 less Rage.",
                  [m("skill_cooldown", -1, "pummel"), m("skill_cost", -5, "pummel")])]),
        passive("w_shield_mastery", "Shield Mastery", "bulwark", 1, 2, lambda r: "+%d%% block chance" % (4 * r),
                [m("block", 4)],
                "Blocks halve a physical hit and every block readies Revenge (a stronger Heavy Blow). Best with a shield.",
                requires=["w_toughness"]),
        passive("w_brutal_swings", "Brutal Swings", "bloodletter", 1, 3, lambda r: "+%d%% physical damage" % (4 * r),
                [m("damage_kind_pct", 0.04, "physical")],
                "Everything you swing hits harder: Strike, Heavy Blow, Rend, Execute and Bladestorm. Never wasted."),
        passive("w_anger_management", "Anger Management", "bloodletter", 1, 2, lambda r: "+%d Rage for each hit you land" % (3 * r),
                [m("rage_on_hit", 3)],
                "More Rage means more Heavy Blows and Executes in a row. Strongest when you hit often (Rend, Strike)."),
        ability("w_battle_shout", "battle_shout", "warlord", 1,
                "+20% Iron for 3 turns raises every physical hit. Shout first, then spend the next turns on Heavy Blows. "
                "Wasted in a fight that ends in two turns.",
                [("Rallying Cry: cooldown 5 turns to 3.", [m("skill_cooldown", -2, "battle_shout")])]),
        ability("w_intimidating_shout", "intimidating_shout", "bulwark", 2,
                "The enemy deals 30% less damage for 2 turns. Use it when a boss is about to hit hard and Shield Wall "
                "is cooling down, or stack both for a dangerous stretch.",
                [("Dread: cooldown 5 turns to 3.", [m("skill_cooldown", -2, "intimidating_shout")])]),
        ability("w_execute", "execute", "bloodletter", 2,
                "Only works below 25% HP, but then it is the hardest hit you have. Every long fight ends with it.",
                [("Headsman: Execute deals +30% damage.", [m("skill_damage_pct", 0.3, "execute")])]),
        passive("w_battle_trance", "Battle Trance", "bloodletter", 2, 1, lambda r: "Heavy Blow costs 10 less Rage",
                [m("skill_cost", -10, "heavy_blow")],
                "Heavy Blow at 20 Rage instead of 30: one more of them every few turns."),
        passive("w_unstoppable", "Unstoppable", "warlord", 2, 2, lambda r: "Momentum fills %d%% faster" % (20 * r),
                [m("momentum_pct", 0.2)],
                "Bladestorm sooner, and more than once in a long fight. Pairs with Riposte (the attack after Defend)."),
    ],
}

# --------------------------------------------------------------------------- Paladin
TREES["paladin"] = {
    "name": "Paladin Talents",
    "tier_requirements": [0, 3, 6],
    "themes": [
        {"id": "crusader", "name": "Crusader", "de": "Kreuzritter",
         "blurb": "Holy steel: hit harder, set the ground alight, crit."},
        {"id": "justicar", "name": "Justicar", "de": "Richter",
         "blurb": "Judge and stop the enemy: marks, interrupts and stuns."},
        {"id": "lightbearer", "name": "Lightbearer", "de": "Lichtträger",
         "blurb": "Heal through anything: wards, quick light and deep mana."},
    ],
    "nodes": [
        passive("p_divine_strength", "Divine Strength", "crusader", 0, 3, lambda r: "+%d Iron" % (2 * r),
                [m("stat_flat", 2, "iron")],
                "Iron is what your weapon hits with: Righteous Strike, Strike and Divine Shield all grow."),
        ability("p_judgment", "judgment", "justicar", 0,
                "A ranged hit that gives Holy Power and marks the target: the next hit it takes deals +15%. Open with "
                "it, then follow with your biggest strike.",
                [("Swift Judgment: cooldown 2 turns to 1.", [m("skill_cooldown", -1, "judgment")])]),
        ability("p_rebuke", "rebuke", "justicar", 0,
                "Stops a wind-up and locks the move out for two more turns. Keep 10 Mana for it against casters and "
                "bosses.",
                [("Stern Rebuke: cooldown 4 turns to 3.", [m("skill_cooldown", -1, "rebuke")])]),
        ability("p_divine_protection", "divine_protection", "lightbearer", 0,
                "Does not use your turn: press it when a heavy hit is announced or when you are Burning or Bleeding "
                "(it washes damage-over-time away), then act as normal.",
                [("Guardian's Grace: cooldown 6 turns to 4.", [m("skill_cooldown", -2, "divine_protection")])]),
        passive("p_devotion", "Devotion", "lightbearer", 0, 3, lambda r: "+%d%% max HP" % (5 * r),
                [m("stat_pct", 0.05, "max_hp")],
                "More HP for every heal to work on. Pure safety, no damage."),
        passive("p_righteous_fury", "Righteous Fury", "crusader", 1, 2, lambda r: "+%d%% holy damage" % (6 * r),
                [m("damage_kind_pct", 0.06, "holy")],
                "Righteous Strike, Judgment and Consecration all deal holy damage: this is your damage talent."),
        ability("p_hammer_of_justice", "hammer_of_justice", "justicar", 1,
                "Stuns for a turn and stops a spell being wound up. Use it to skip the enemy's heavy hit, or to buy a "
                "turn for Mending Light.",
                [("Heavy Hammer: cooldown 5 turns to 4, and it costs 5 less Mana.",
                  [m("skill_cooldown", -1, "hammer_of_justice"), m("skill_cost", -5, "hammer_of_justice")])]),
        ability("p_flash_of_light", "flash_of_light", "lightbearer", 1,
                "A heal paid in Mana, not Holy Power: use it when you are low and have no Holy Power for Mending Light.",
                [("Bright Flash: Flash of Light heals +25%.", [m("skill_heal_pct", 0.25, "flash_of_light")])]),
        passive("p_healing_light", "Healing Light", "lightbearer", 1, 2,
                lambda r: "Mending Light and Flash of Light heal +%d%%" % (15 * r),
                [m("skill_heal_pct", 0.15, "mending_light"), m("skill_heal_pct", 0.15, "flash_of_light")],
                "Every heal goes further, so you can spend more turns attacking."),
        ability("p_consecration", "consecration", "crusader", 2,
                "Holy fire now and for 3 turns. Best at the start of a long fight; renew it when it fades.",
                [("Hallowed Ground: Consecration deals +30% damage.", [m("skill_damage_pct", 0.3, "consecration")])]),
        passive("p_sanctified", "Sanctified Light", "crusader", 2, 1, lambda r: "+5% critical strike chance",
                [m("crit", 5)],
                "Crits deal 150% damage: more of your strikes turn into big ones."),
        passive("p_wisdom", "Wisdom", "lightbearer", 2, 2, lambda r: "+%d Mana each turn" % (2 * r),
                [m("resource_regen", 2)],
                "Mana for one more Flash of Light or Hammer every few turns. Long fights only.",
                requires=["p_devotion"]),
    ],
}

# --------------------------------------------------------------------------- Mage
TREES["mage"] = {
    "name": "Mage Talents",
    "tier_requirements": [0, 3, 6],
    "themes": [
        {"id": "frost", "name": "Frost", "de": "Frost",
         "blurb": "Slow, freeze and shrug off blows behind ice."},
        {"id": "fire", "name": "Fire", "de": "Feuer",
         "blurb": "Burn and blast: crits, flames and fast kills."},
        {"id": "arcane", "name": "Arcane", "de": "Arkan",
         "blurb": "Master the Mana: counterspells, Evocation and missiles."},
    ],
    "nodes": [
        ability("m_frost_barrier", "frost_barrier", "frost", 0,
                "An ice shield that soaks damage for 3 turns. Put it up before a heavy hit or whenever it is down in a "
                "long fight: the turn pays for itself.",
                [("Thick Ice: cooldown 4 turns to 3.", [m("skill_cooldown", -1, "frost_barrier")])]),
        passive("m_arcane_fortitude", "Arcane Fortitude", "frost", 0, 3, lambda r: "+%d%% max HP" % (6 * r),
                [m("stat_pct", 0.06, "max_hp")],
                "Mages are fragile: this is the cheapest way to survive one more hit."),
        ability("m_fire_blast", "fire_blast", "fire", 0,
                "Instant fire, and always a critical hit on a Burning target. Fireball sets them Burning, then Fire "
                "Blast cashes it in.",
                [("Searing Blast: Fire Blast deals +30% damage.", [m("skill_damage_pct", 0.3, "fire_blast")])]),
        ability("m_counterspell", "counterspell", "arcane", 0,
                "Stops a wind-up and Silences the enemy (no spells) for its next turn. Keep 15 Mana for it against "
                "casters and bosses.",
                [("Quick Counter: cooldown 5 turns to 4.", [m("skill_cooldown", -1, "counterspell")])]),
        passive("m_arcane_mind", "Arcane Mind", "arcane", 0, 3, lambda r: "+%d Flame" % (2 * r),
                [m("stat_flat", 2, "flame")],
                "Flame powers every spell and your crit chance. Your all-round damage talent."),
        passive("m_winters_chill", "Winter's Chill", "frost", 1, 2, lambda r: "Frostbolt deals +%d%% damage" % (15 * r),
                [m("skill_damage_pct", 0.15, "frostbolt")],
                "Frostbolt is cheap and freezes at 3 Chill: this makes your main spell hit harder."),
        ability("m_ice_block", "ice_block", "frost", 1,
                "Does not use your turn: immune to everything until your next turn and every debuff shattered. Press it "
                "on the turn a heavy hit is announced, then keep casting.",
                [("Glacial Ward: cooldown 7 turns to 5.", [m("skill_cooldown", -2, "ice_block")])]),
        passive("m_ignite", "Ignite", "fire", 1, 2, lambda r: "Fireball's Burn chance +%d%%" % (20 * r),
                [m("skill_status_chance", 0.2, "fireball")],
                "More Burns means more free damage over time and more guaranteed Fire Blast crits."),
        ability("m_evocation", "evocation", "arcane", 1,
                "Restores half your Mana for one turn. Use it below a quarter Mana, never at full.",
                [("Deep Evocation: cooldown 6 turns to 4.", [m("skill_cooldown", -2, "evocation")])]),
        passive("m_meditation", "Arcane Meditation", "arcane", 1, 2, lambda r: "+%d Mana each turn" % (2 * r),
                [m("resource_regen", 2)],
                "A steady trickle of Mana: one more Fireball every few turns.",
                requires=["m_arcane_mind"]),
        passive("m_cold_snap", "Cold Snap", "frost", 2, 1, lambda r: "Frost Barrier and Ice Block cooldowns -1 turn",
                [m("skill_cooldown", -1, "frost_barrier"), m("skill_cooldown", -1, "ice_block")],
                "More ice, more often: for a mage who lives behind barriers."),
        passive("m_critical_mass", "Critical Mass", "fire", 2, 1, lambda r: "+6% critical strike chance",
                [m("crit", 6)],
                "Crits deal 150% damage and feed Heating Up: the fire mage's capstone."),
        ability("m_arcane_missiles", "arcane_missiles", "arcane", 2,
                "Three missiles for 30 Mana: your biggest steady damage. Clearcasting makes them free.",
                [("Arcane Barrage: Arcane Missiles deal +25% damage.", [m("skill_damage_pct", 0.25, "arcane_missiles")])]),
    ],
}


def main() -> None:
    for cid, tree in TREES.items():
        themes = {t["id"] for t in tree["themes"]}
        ids = set()
        for n in tree["nodes"]:
            assert n["theme"] in themes and n["id"] not in ids, n["id"]
            ids.add(n["id"])
        for n in tree["nodes"]:
            for r in n["requires"]:
                assert r in ids, r
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(TREES, f, indent=1, ensure_ascii=False)
        f.write("\n")
    for cid, tree in TREES.items():
        ranks = sum(n["max_rank"] for n in tree["nodes"])
        print("%s: %d nodes, %d ranks" % (cid, len(tree["nodes"]), ranks))


if __name__ == "__main__":
    main()
