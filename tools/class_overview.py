#!/usr/bin/env python3
"""Writes docs/CLASSES_REFERENCE.md: every class, its talent tree, and its specialisations, straight from the data
(data/classes.json, talents.json, skills.json, specs.json, statuses.json). Run it again after changing a class.

    python3 tools/class_overview.py
"""
import json
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "docs", "CLASSES_REFERENCE.md")


STAT_NAMES = {"iron": "Strength", "salt": "Constitution", "flame": "Intellect", "tide": "Agility"}   # as CharacterData


def stat_name(sid):
    return STAT_NAMES.get(sid, sid.capitalize())


def load(name):
    with open(os.path.join(ROOT, "data", name), encoding="utf-8") as f:
        return json.load(f)


CLASSES = load("classes.json")
TALENTS = load("talents.json")
SKILLS = load("skills.json")
SPECS = load("specs.json")
STATUSES = load("statuses.json")
SKILLS.update(SPECS.get("skills", {}))
STATUSES.update(SPECS.get("statuses", {}))
STATS = ["iron", "salt", "flame", "tide"]


def num(v):
    return ("%g" % round(v, 2)) if isinstance(v, (int, float)) else str(v)


def status_name(sid):
    return STATUSES.get(sid, {}).get("name", sid)


def effect_text(e):
    t = e.get("type", "")
    if t == "damage":
        parts = []
        if e.get("weapon"):
            parts.append("%s× weapon" % num(e["weapon"]))
        if e.get("base"):
            parts.append("%s" % num(e["base"]))
        if e.get("stat") and e.get("scale"):
            parts.append("%s× %s" % (num(e["scale"]), stat_name(e["stat"])))
        hits = (" ×%d hits" % e["hits"]) if e.get("hits", 1) > 1 else ""
        extra = []
        if e.get("per_charge"):
            extra.append("per charge spent")
        if e.get("per_dot_pct"):
            extra.append("+%s%% per DoT on the target" % num(100 * e["per_dot_pct"]))
        if e.get("lifesteal"):
            extra.append("heals %s%% of the damage" % num(100 * e["lifesteal"]))
        if e.get("unblockable"):
            extra.append("unblockable")
        if e.get("pierce"):
            extra.append("ignores %s%% armour" % num(100 * e["pierce"]))
        return "%s dmg (%s)%s%s" % (e.get("kind", "physical"), " + ".join(parts) or "?", hits,
                                    (", " + ", ".join(extra)) if extra else "")
    if t == "heal":
        parts = []
        if e.get("base"):
            parts.append(num(e["base"]))
        for k in ("pct", "pct_max_hp"):
            if e.get(k):
                parts.append("%s%% max HP" % num(100 * e[k]))
        if e.get("stat") and e.get("scale"):
            parts.append("%s× %s" % (num(e["scale"]), stat_name(e["stat"])))
        if e.get("per_charge"):
            parts.append("per charge spent")
        if e.get("recent_taken_pct"):
            parts.append("%s%% of damage taken in your last 2 turns" % num(100 * e["recent_taken_pct"]))
        return "heal (%s)" % (" + ".join(parts) or ", ".join("%s %s" % (k, num(v)) for k, v in e.items() if k != "type"))
    if t == "charges":
        return "%s+%s charges" % ("" if e.get("amount", 1) >= 0 else "", num(e.get("amount", e.get("value", 1))))
    if t == "apply_status":
        dur = e.get("duration", e.get("turns", ""))
        return "%s%s%s" % (status_name(e.get("status", "?")), (" %st" % dur) if dur != "" else "",
                           " (self)" if e.get("target") == "self" else "")
    return t.replace("_", " ")


def skill_line(sid):
    s = SKILLS.get(sid)
    if not s:
        return "`%s` (missing)" % sid
    cost = s.get("cost", {})
    bits = []
    if cost.get("resource"):
        bits.append("%s res" % num(cost["resource"]))
    if cost.get("charges"):
        bits.append("%s charges" % num(cost["charges"]))
    if s.get("cooldown"):
        bits.append("cd %s" % num(s["cooldown"]))
    if s.get("wind_up"):
        bits.append("wind-up")
    if s.get("free_action"):
        bits.append("free")
    fx = "; ".join(effect_text(e) for e in s.get("effects", []))
    return "**%s** (%s) · %s%s" % (s.get("name", sid), ", ".join(bits) or "no cost",
                                    s.get("desc", ""), ("  \n  _%s_" % fx) if fx else "")


def class_section(cid):
    c = CLASSES[cid]
    out = ["## %s" % c["name"], "", c.get("description", ""), ""]
    b, g = c["base"], c.get("growth", {})
    out.append("| | HP | Strength | Constitution | Intellect | Agility |")
    out.append("|---|---|---|---|---|---|")
    for lv in (1, 5, 10):
        out.append("| Level %d | %d | %s |" % (lv, round(b["hp"] + g.get("hp", 0) * (lv - 1)),
                                            " | ".join(num(b.get(s, 0) + g.get(s, 0) * (lv - 1)) for s in STATS)))
    out.append("")
    out.append("_Before gear, stat points and talents. Growth per level: HP %s, %s._" % (
        num(g.get("hp", 0)), ", ".join("%s %s" % (stat_name(s), num(g.get(s, 0))) for s in STATS)))
    out.append("")
    r = c["resource"]
    extra = []
    for k, label in [("regen", "regen/turn"), ("on_hit", "on hit"), ("on_taken_pct", "from damage taken ×"),
                     ("defend_gain", "from Defend")]:
        if r.get(k):
            extra.append("%s %s" % (label, num(r[k])))
    out.append("- **Resource:** %s (max %s, start %s; %s)" % (r["name"], num(r["max"]), num(r.get("start", 0)), ", ".join(extra)))
    out.append("- **Starting abilities:**")
    for s in c.get("skills", []):
        out.append("  - " + skill_line(s["id"]))
    if c.get("finisher"):
        out.append("- **Finisher (Momentum):** " + skill_line(c["finisher"]))
    for p in c.get("procs", []):
        on = p.get("on")
        out.append("- **Proc:** %s from level %d, %s%% on %s%s" % (status_name(p["id"]), p.get("level", 1),
                   num(100 * p.get("chance", 1)), "/".join(on) if isinstance(on, list) else on,
                   (" (from %s)" % ", ".join(SKILLS.get(x, {}).get("name", x) for x in p["from"])) if p.get("from") else ""))
    out.append("")
    if cid in TALENTS:
        t = TALENTS[cid]
        out.append("### Talent tree (tiers open at %s points)" % ", ".join(str(x) for x in t.get("tier_requirements", [])))
        out.append("")
        for th in t["themes"]:
            out.append("**%s** (%s): %s" % (th["name"], th.get("de", ""), th.get("blurb", "")))
            out.append("")
            for n in [n for n in t["nodes"] if n["theme"] == th["id"]]:
                kind = "ability" if n.get("kind") == "ability" else n.get("kind", "passive")
                out.append("- T%d %s **%s** (%s, %d rank%s): %s" % (n["tier"], "◆" if kind == "ability" else "·", n["name"],
                           kind, n["max_rank"], "s" if n["max_rank"] > 1 else "", n.get("desc", "")))
                if n.get("skill"):
                    out.append("  - " + skill_line(n["skill"]))
                for i, rk in enumerate(n.get("ranks", [])[1:], 2):
                    if kind == "ability":
                        out.append("  - rank %d: %s" % (i, rk.get("text", "")))
            out.append("")
    for sid, sp in SPECS["specs"].items():
        if sp["class"] != cid:
            continue
        paths = sp.get("paths", {})
        if not paths:
            out += spec_section(sid, sp)
        for pid, pth in paths.items():
            # A spec's own content is its default path; another path replaces what it lists.
            out += spec_section(sid if pid == sp.get("default_path") else "%s:%s" % (sid, pid), dict(sp, **pth))
    return out


def spec_section(sid, sp):
    out = ["### Spec: %s (%s)" % (sp["name"], sp.get("de", "")), "",
           "%s Trait stat: **%s**. Kit: %s. `%s`" % (sp.get("desc", ""), stat_name(sp["trait"]), sp.get("kit", ""), sid), ""]
    m = sp.get("mastery", {})
    vals = []
    for md in m.get("mods", []):
        v = md.get("value", 0)
        vals.append(("%s%%" % num(100 * v)) if md.get("fmt") == "pct" else num(v))
    desc = m.get("desc", "")
    for i, v in enumerate(vals):
        desc = desc.replace("{%d}" % i, v)
    out.append("- **Mastery: %s.** %s _(grows each level)_" % (m.get("name", ""), desc))
    if sp.get("charges"):
        out.append("- **Charges:** %s, up to %d (this path only)." % (sp["charges"]["name"], sp["charges"]["max"]))
    for s in sp.get("skills", []):
        out.append("- **Signature (level %d):** %s" % (s.get("level", 5), skill_line(s["id"])))
    for r in sp["rows"]:
        out.append("- **Level %d, pick one:**" % r["level"])
        for i, o in enumerate(r["options"]):
            out.append("  %d. **%s**: %s" % (i + 1, o["name"], o.get("desc", "")))
            if o.get("skill"):
                out.append("     - " + skill_line(o["skill"]))
    out.append("")
    return out


def main():
    lines = ["# Classes and specialisations: reference", "",
             "Generated by `tools/class_overview.py` from the data files; do not edit by hand (edit "
             "`tools/build_specs.py`, `data/classes.json`, `data/talents.json`, `data/skills.json`, then run it again). "
             "Balance results are in [BALANCE.md](BALANCE.md).", "",
             "Stats: **Strength** (weapon damage, armour, beats block), **Constitution** (+3 HP a point, healing, resists bleeds and "
             "burns, resists crits), **Intellect** (spell damage, ward, crit), **Agility** (turn order, Momentum, resists "
             "block). ◆ = an ability you learn, · = a passive.", ""]
    for cid in ["warrior", "paladin", "mage", "wanderer"]:
        if cid in CLASSES:
            lines += class_section(cid)
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines).rstrip() + "\n")
    print("wrote", OUT)


if __name__ == "__main__":
    main()
