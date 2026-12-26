#!/usr/bin/env python3
"""Paints the Gemini art overhaul by script (0.55): every prompt in docs/art/GEMINI_OVERHAUL.md as a job, run one
after another, each saved where the cutters look for it. Resumable: a job whose picture exists is skipped.

    python3 tools/gemini_paint.py --list                     # the jobs and which are painted
    python3 tools/gemini_paint.py --batch outfits --dry-run  # what would be sent
    python3 tools/gemini_paint.py --batch outfits            # the Gemini CLI if installed, else the API
    python3 tools/gemini_paint.py --batch outfits --via api  # or call the Gemini API directly
    python3 tools/gemini_paint.py --only plate_t2_m --redo --takes 3   # three new takes of one sheet
    python3 tools/gemini_paint.py --next                     # for an agent (Antigravity): the next job, as JSON
    python3 tools/gemini_paint.py --done plate_t2_m --file /path/to/picture.png
    python3 tools/gemini_paint.py --batch profile            # 0.56: every outfit again in strict profile, + capes

    python3 tools/gemini_paint.py --batch icons --via api    # 0.72: the bag's item icons, docs/art/GEMINI_ICONS.md
    python3 tools/gemini_paint.py --batch brand --via api    # 0.72: the title screen's crest and atlas
    python3 tools/gemini_paint.py --batch ch2                # Chapter 2: docs/art/GEMINI_CHAPTER2.md (42 pictures)

Batches, in order: outfits, trial, scenes, gear, creatures, feminine, profile, then Chapter 2's ch2_scenes,
ch2_people, ch2_parts, ch2_creatures (--batch ch2 runs those four; --batch all runs everything). Scenes wait until
you pick a trial style:
    python3 tools/gemini_paint.py --pick-style B             # copies trial B as the style reference for the scenes

Backends
  cli  `gemini` (Gemini CLI) with the nanobanana extension, headless (`gemini -p ... --yolo`). Its edit_image tool
       takes one input picture, so outfit and gear sheets get their template and the style in words only.
       Setup: npm install -g @google/gemini-cli
              gemini extensions install https://github.com/gemini-cli-extensions/nanobanana
              export NANOBANANA_API_KEY=...   (a Gemini API key from aistudio.google.com/apikey)
  api  the Gemini API through the google-genai package (pip3 install google-genai), with the template AND the style
       references attached and the picture's shape fixed. Better likeness to the existing art. Key: GEMINI_API_KEY.
  An agent such as Antigravity can paint with its own image tool instead: see --next / --done (and AGENTS.md).

Image generation through the API is billed per picture (a few cents each; about 70 pictures in all). The key stays
in your shell: this script never writes it anywhere. Model: GEMINI_IMAGE_MODEL (default gemini-3.1-flash-image-preview).

After a batch, add --cut to run the cutters (tools/cut_rig.py, tools/cut_scene.py). Gear and creature sheets still
need a pixel per piece in art/painted/library.json before tools/cut_parts.py --library.
"""
import argparse
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOC = os.path.join(ROOT, "docs", "art", "GEMINI_OVERHAUL.md")
DORN = os.path.join(ROOT, "docs", "art", "GEMINI_DORNFELD.md")
P1 = os.path.join(ROOT, "art", "painted", "PROMPTS.md")
GEM = os.path.join(ROOT, "art", "gemini")
STYLE_REF = os.path.join(GEM, "style_ref.png")
STYLE_LINE = os.path.join(GEM, "style.txt")
LOG = os.path.join(GEM, "paint_log.json")
REFS = [os.path.join(ROOT, "art", "painted", "src", "paladin_body.jpg"),
        os.path.join(ROOT, "docs", "art", "painted_library.jpg")]
ORCHARD_LAYOUT = os.path.join(GEM, "refs", "orchard_layout.jpg")
CH2 = os.path.join(ROOT, "docs", "art", "GEMINI_CHAPTER2.md")
ICONS = os.path.join(ROOT, "docs", "art", "GEMINI_ICONS.md")
WOODCUT_REF = os.path.join(GEM, "refs", "broadsheet.jpg")
CH2_BATCHES = ["ch2_scenes", "ch2_people", "ch2_parts", "ch2_creatures"]
BATCHES = ["outfits", "trial", "scenes", "gear", "creatures", "feminine", "profile"] + CH2_BATCHES + ["icons", "brand"]
EXTS = (".png", ".jpg", ".jpeg", ".webp")
MODEL = os.environ.get("GEMINI_IMAGE_MODEL", "gemini-3.1-flash-image-preview")
# Tried in order when MODEL is not offered to this key (cheap and fast before Pro); --models lists what the key can use.
FALLBACK_MODELS = ["gemini-3.1-flash-image-preview", "gemini-2.5-flash-image", "gemini-3-pro-image-preview",
                   "gemini-2.5-flash-image-preview", "gemini-2.0-flash-preview-image-generation"]
_api = {}


class Fatal(RuntimeError):
    """An error a retry cannot fix (bad key, unknown model, refused prompt)."""


# --------------------------------------------------------------------------- the jobs, read from the prompt docs

def _block_after(text, marker):
    i = text.index(marker)
    a = text.index("\n", text.index("```", i)) + 1
    return text[a:text.index("```", a)].strip()


def _flat(s):
    return re.sub(r"\s+", " ", s).strip()


def _standalone(setup):
    """A chat setup message made fit to send with every picture: no 'reply ready', the template is attached now."""
    setup = re.sub(r"\n+Reply only .*$", "", setup.strip(), flags=re.S)
    return (setup.replace("With each message I will attach the same TEMPLATE", "Attached is the TEMPLATE")
            .replace("With each message I will attach a TEMPLATE", "Attached is a TEMPLATE")
            .replace("I will describe one scene per message.", "Here is the scene."))


def jobs():
    md, dorn, p1 = open(DOC).read(), open(DORN).read(), open(P1).read()
    out = []

    def add(batch, jid, title, prompt, template, refs, dest, aspect):
        out.append({"id": jid, "batch": batch, "title": title, "prompt": prompt, "template": template,
                    "refs": refs, "out": dest, "aspect": aspect})

    # outfits (and the feminine ones from the same messages)
    setup = _standalone(_block_after(md, "### Setup message (attach the two style references and `art/rig/templates/outfit_m.png`)"))
    sheets = re.findall(r"\*\*\d+ · `([a-z_0-9]+)`: ([^*]+)\*\*\n```\n(.*?)```", md, re.S)
    for build, batch in (("m", "outfits"), ("f", "feminine")):
        s = setup if build == "m" else setup.replace("of a man seen", "of a woman seen")
        for sid, title, body in sheets:
            sid = sid[:-2] + "_" + build
            add(batch, sid, title.strip(), s + "\n\n" + body.strip(),
                "art/rig/templates/outfit_%s.png" % build, REFS, "art/rig/src/%s.png" % sid, "2:3")
    # the scene trial
    master = dorn[dorn.index("> A side-on"):dorn.index("### Style lines")]
    master = "\n".join(l[2:] if l.startswith("> ") else l.lstrip(">") for l in master.strip().splitlines())
    master = master.replace("**", "").strip()
    for letter, label, line in re.findall(r"- \*\*([ABC]) — ([^:]+):\*\* \*\"(.*?)\"\*", dorn, re.S):
        add("trial", "trial_" + letter, "Orchard, style %s (%s)" % (letter, label.strip()),
            master.replace("[STYLE LINE]", _flat(line)) + "\nMatch the palette, lighting and brushwork of the first "
            "attached image (the game's characters). Use the second attached image only for the layout, not the style.",
            None, [REFS[1], ORCHARD_LAYOUT], "art/gemini/trial/tf_orchard_%s.png" % letter, "3:2")
    # scenes
    setup3 = _standalone(_block_after(md, "### Setup message (scene batch;"))
    style = open(STYLE_LINE).read().strip() if os.path.exists(STYLE_LINE) else "[STYLE LINE]"
    setup3 = re.sub(r"STYLE: \[paste the style line you picked: A, B or C from the trial\]\.", "STYLE: " + style, setup3)
    sec = md[md.index("### The 20 screens"):md.index("### The 7 battle backdrops")]
    for m in re.finditer(r"\d+\. \*\*`([a-z_]+)` ([^*]+)\*\*(.*?)(?=\n\d+\. \*\*|\n\*\*[A-Z]|\Z)", sec, re.S):
        q = re.search(r'\*"(.*?)"\*', m.group(3), re.S)
        if q:
            add("scenes", m.group(1), m.group(2).strip(), setup3 + "\n\nSCENE: " + _flat(q.group(1)), None,
                [STYLE_REF], "art/gemini/scenes/%s.png" % m.group(1), "3:2")
    pre = _flat(re.search(r'Add to each: \*"(.*?)"\*', md, re.S).group(1))
    bsec = md[md.index("### The 7 battle backdrops"):md.index('**Fixes:** "Keep')]
    for sid, desc in re.findall(r'- \*\*`([a-z]+)`:\*\* \*"(.*?)"\*', bsec):
        add("scenes", sid, "Battle: " + sid, setup3.replace("about 78% of the image height", "about 70% of the image height")
            + "\n\nSCENE: " + _flat(desc) + " " + pre, None, [STYLE_REF], "art/gemini/scenes/%s.png" % sid, "3:2")
    # gear and creatures
    setup_p1 = _standalone(_block_after(p1, "## Setup message (attach the two style references)"))
    gsec = md[md.index("## Batch 4"):md.index("## Batch 5")]
    for gid, body in re.findall(r"\*\*`([a-z_]+)`\*\* \(attach [^)]*\)\n```\n(.*?)```", gsec, re.S):
        add("gear", gid, gid.replace("_", " "), setup_p1 + "\n\n" + body.strip(),
            "art/painted/templates/%s.png" % gid, REFS, "art/painted/src/%s.png" % gid, "2:3")
    csec = md[md.index("## Batch 5"):md.index("## What happens after")]
    for cid, desc in re.findall(r'- \*\*`([a-z]+)`\*\* \(attach [^)]*\): \*"(.*?)"\*', csec, re.S):
        add("creatures", cid, cid, setup_p1 + '\n\nTemplate "%s": %s Each piece is one cut-out part of a puppet, '
            "seen from the side, facing right; natural colours (no cobalt or magenta)." % (cid, _flat(desc)),
            "art/painted/templates/%s.png" % cid, REFS, "art/painted/src/%s.png" % cid, "2:3")
    # profile (0.56): every outfit again on the side-view template, into art/rig/src_profile/ (the cutter prefers it),
    # and the cloak and shoulder-piece sheets again; see "Batch 7" in the doc
    psec = md[md.index("### Batch 7"):md.index("## Batches 2 and 3")]
    psetup = _block_after(psec, "#### Profile setup message")
    extra = dict(re.findall(r"- \*\*`([a-z]+)`:\*\* (.*)", psec))
    for build in ("m", "f"):
        s = psetup if build == "m" else psetup.replace("of a man seen", "of a woman seen")
        for sid, title, body in sheets:
            sid = sid[:-2] + "_" + build
            more = extra.get(sid.split("_t")[0], "")
            add("profile", "p_" + sid, title.strip() + " (profile)", s + "\n\n" + body.strip() + ("\n" + more if more else ""),
                "art/rig/templates/outfit_profile_%s.png" % build, REFS, "art/rig/src_profile/%s.png" % sid, "2:3")
    for gid, tpl, body in re.findall(r"\*\*`([a-z_]+)`\*\* \(attach `([a-z_]+)\.png`\)\n```\n(.*?)```", psec, re.S):
        add("profile", gid, gid.replace("_", " "), setup_p1 + "\n\n" + body.strip(),
            "art/painted/templates/%s.png" % tpl, REFS, "art/painted/src/%s.png" % gid, "2:3")
    out += ch2_jobs(setup3, psetup, setup_p1)
    return out + icon_jobs()


def icon_sheets():
    """The icon sheets of docs/art/GEMINI_ICONS.md: [(sheet id, title, cells per side, [(item id, description)])]."""
    md = open(ICONS).read()
    return [(m[1], m[2].strip(), int(m[3]), re.findall(r"^- `([a-z_]+)`: (.*)$", m[4], re.M))
            for m in re.finditer(r"\*\*`(icons_\d+)`\*\* · (.*?) · (\d)x\d\n((?:- .*\n)+)", md)]


def icon_jobs():
    """0.72: item icons, sixteen to a sheet on a green grid, and the title screen's two pictures."""
    md = open(ICONS).read()
    setup = _block_after(md, "### Icon setup message")
    out = []
    for sid, title, n, items in icon_sheets():
        listing = "\n".join("Row %d, column %d: %s." % (i // n + 1, i % n + 1, d) for i, (_id, d) in enumerate(items))
        out.append({"id": sid, "batch": "icons", "title": title, "prompt": setup.replace("[N]", str(n)) + "\n" + listing,
                    "template": "art/gemini/refs/icon_grid_%d.png" % n, "refs": [WOODCUT_REF],
                    "out": "art/gemini/icons/%s.png" % sid, "aspect": "1:1"})
    for jid, title, aspect in re.findall(r"\*\*`(crest|atlas)`\*\* · (.*?) · (\d+:\d+)\n", md):
        out.append({"id": jid, "batch": "brand", "title": title, "prompt": _flat(_block_after(md, "**`%s`**" % jid)),
                    "template": None, "refs": [WOODCUT_REF], "out": "art/gemini/brand/%s.png" % jid, "aspect": aspect})
    return out


def ch2_jobs(setup3, psetup, setup_p1):
    """Chapter 2 (docs/art/GEMINI_CHAPTER2.md): scenes and battle backdrops, outfit sheets on the profile templates,
    parts and creatures on the existing phase-1 templates."""
    md = open(CH2).read()
    out = []

    def add(batch, jid, title, prompt, template, refs, dest, aspect):
        out.append({"id": jid, "batch": batch, "title": title, "prompt": prompt, "template": template,
                    "refs": refs, "out": dest, "aspect": aspect})

    sec = md[md.index("### The 14 screens"):md.index("### The 5 battle backdrops")]
    for m in re.finditer(r"\d+\. \*\*`([a-z_]+)` ([^*]+)\*\*(.*?)(?=\n\d+\. \*\*|\n\*\*[A-Z]|\Z)", sec, re.S):
        q = re.search(r'\*"(.*?)"\*', m.group(3), re.S)
        add("ch2_scenes", m.group(1), m.group(2).strip(), setup3 + "\n\nSCENE: " + _flat(q.group(1)), None,
            [STYLE_REF], "art/gemini/scenes/%s.png" % m.group(1), "3:2")
    pre = ("A battle backdrop: an open road or clearing runs left to right across the lower third, with the fighters' "
           "feet at about 70% of the image height.")
    bsec = md[md.index("### The 5 battle backdrops"):md.index("## Batch ch2_people")]
    for sid, desc in re.findall(r'- \*\*`([a-z]+)`:\*\* \*"(.*?)"\*', bsec, re.S):
        add("ch2_scenes", sid, "Battle: " + sid, setup3.replace("about 78% of the image height", "about 70% of the image height")
            + "\n\nSCENE: " + _flat(desc) + " " + pre, None, [STYLE_REF], "art/gemini/scenes/%s.png" % sid, "3:2")
    psec = md[md.index("## Batch ch2_people"):md.index("## Batch ch2_parts")]
    for sid, title, body in re.findall(r"\*\*\d+ · `([a-z_0-9]+)`: ([^*]+)\*\*\n```\n(.*?)```", psec, re.S):
        build = sid.rsplit("_", 1)[1]
        s = psetup if build == "m" else psetup.replace("of a man seen", "of a woman seen")
        add("ch2_people", sid, title.strip(), s + "\n\n" + body.strip(), "art/rig/templates/outfit_profile_%s.png" % build,
            REFS, "art/rig/src_profile/%s.png" % sid, "2:3")
    gsec = md[md.index("## Batch ch2_parts"):md.index("## Batch ch2_creatures")]
    for gid, tpl, body in re.findall(r"\*\*`([a-z_0-9]+)`\*\* \(attach `([a-z_]+)\.png`\)\n```\n(.*?)```", gsec, re.S):
        add("ch2_parts", gid, gid.replace("_", " "), setup_p1 + "\n\n" + body.strip(),
            "art/painted/templates/%s.png" % tpl, REFS, "art/painted/src/%s.png" % gid, "2:3")
    csec = md[md.index("## Batch ch2_creatures"):md.index("## After painting")]
    for cid, tpl, desc in re.findall(r'- \*\*`([a-z]+)`\*\* \(attach `([a-z_]+)\.png`\): \*"(.*?)"\*', csec, re.S):
        add("ch2_creatures", cid, cid, setup_p1 + '\n\nTemplate "%s", painted as a new creature: %s Each piece is one cut-out '
            "part of a puppet, seen from the side, facing right; natural colours (no cobalt or magenta)." % (tpl, _flat(desc)),
            "art/painted/templates/%s.png" % tpl, REFS, "art/painted/src/%s.png" % cid, "2:3")
    return out


def painted(job):
    base = os.path.splitext(os.path.join(ROOT, job["out"]))[0]
    return next((base + e for e in EXTS if os.path.exists(base + e)), None)


def ready(job):
    """Why a job cannot run yet ("" if it can)."""
    if job["batch"] in ("scenes", "ch2_scenes") and not (os.path.exists(STYLE_REF) and os.path.exists(STYLE_LINE)):
        return "pick a trial style first: --pick-style A|B|C"
    for p in ([job["template"]] if job["template"] else []) + job["refs"]:
        if not os.path.exists(os.path.join(ROOT, p)):
            return "missing " + os.path.relpath(os.path.join(ROOT, p), ROOT)
    return ""


def orchard_layout():
    if not os.path.exists(ORCHARD_LAYOUT):
        from PIL import Image
        os.makedirs(os.path.dirname(ORCHARD_LAYOUT), exist_ok=True)
        Image.open(os.path.join(ROOT, "docs", "art", "scenes.jpg")).crop((0, 280, 392, 556)).convert("RGB").save(ORCHARD_LAYOUT, quality=88)


# --------------------------------------------------------------------------- backends

def via_cli(job, dest, gemini="gemini"):
    """Gemini CLI, headless, with the nanobanana extension: one tool call per picture, then the picture is moved."""
    work = tempfile.mkdtemp(prefix="gemini_paint_")
    if job["template"]:
        tool = 'Call the nanobanana edit_image tool exactly once, with file = "%s"' % os.path.join(ROOT, job["template"])
    else:
        tool = "Call the nanobanana generate_image tool exactly once, with outputCount = 1"
    instruction = (tool + " and prompt = the text between the lines <<<PROMPT and PROMPT>>>, copied exactly, word for "
                   "word. Do not shorten or rewrite it. Call no other tool. Then reply only with the saved file's path."
                   "\n<<<PROMPT\n" + job["prompt"] + "\nPROMPT>>>")
    env = dict(os.environ)
    if "NANOBANANA_API_KEY" not in env and "GEMINI_API_KEY" in env:
        env["NANOBANANA_API_KEY"] = env["GEMINI_API_KEY"]
    try:
        r = subprocess.run([gemini, "--yolo", "--allowed-mcp-server-names", "nanobanana", "-p", instruction],
                           cwd=work, env=env, capture_output=True, text=True, timeout=600)
    except FileNotFoundError:
        raise Fatal("the Gemini CLI ('%s') is not installed. Use the API instead: pip3 install google-genai, "
                    "export GEMINI_API_KEY=..., then add --via api" % gemini)
    made = sorted(glob.glob(os.path.join(work, "nanobanana-output", "*")), key=os.path.getmtime)
    if r.returncode != 0 or not made:
        tail = (r.stderr or r.stdout or "").strip().splitlines()[-6:]
        raise RuntimeError("the Gemini CLI made no picture: " + " | ".join(tail))
    shutil.move(made[-1], dest)
    shutil.rmtree(work, ignore_errors=True)


def api_client():
    """The google-genai client on the v1beta API (preview image models are only served there) and the image model
    to use: MODEL if this key is offered it, else the newest offered of FALLBACK_MODELS."""
    if _api:
        return _api["client"], _api["model"], _api["types"]
    try:
        from google import genai
        from google.genai import types
    except ImportError:
        raise Fatal("the google-genai package is missing: pip3 install google-genai")
    if not (os.environ.get("GEMINI_API_KEY") or os.environ.get("GOOGLE_API_KEY")):
        raise Fatal("no key: export GEMINI_API_KEY=... first")
    client = genai.Client(http_options=types.HttpOptions(api_version="v1beta"))
    offered = image_models(client)
    model = next((m for m in [MODEL] + FALLBACK_MODELS if m in offered), None)
    if model is None:
        raise Fatal("this key is offered no image model I know. Image models it can use: %s. Set one with "
                    "export GEMINI_IMAGE_MODEL=..." % (", ".join(sorted(offered)) or "none"))
    if model != MODEL:
        print("  note  %s is not offered to this key; using %s" % (MODEL, model))
    _api.update(client=client, model=model, types=types)
    return client, model, types


def image_models(client):
    names = set()
    for m in client.models.list():
        name = str(getattr(m, "name", "")).split("/")[-1]
        acts = getattr(m, "supported_actions", None) or []
        if "image" in name and (not acts or "generateContent" in acts):
            names.add(name)
    return names


def via_api(job, dest):
    """The Gemini API directly: style references, then the template, then the prompt; the picture's shape fixed."""
    from PIL import Image
    client, model, types = api_client()
    parts = [Image.open(os.path.join(ROOT, p)) for p in job["refs"]]
    if job["template"]:
        parts.append(Image.open(os.path.join(ROOT, job["template"])))
    note = ("The first %d attached image(s) are style references only. " % len(job["refs"]) if job["refs"] else "")
    if job["template"]:
        note += "The last attached image is the TEMPLATE to paint over. "
    try:
        resp = client.models.generate_content(
            model=model, contents=parts + [note + "\n\n" + job["prompt"]],
            config=types.GenerateContentConfig(response_modalities=["IMAGE"],
                                               image_config=types.ImageConfig(aspect_ratio=job["aspect"])))
    except Exception as e:
        code = getattr(e, "code", None) or getattr(e, "status_code", None)
        if code in (400, 401, 403, 404):
            raise Fatal("%s (model %s)" % (str(e)[:400], model))
        if code == 429 and "billing" in str(e):
            raise Fatal("Google says this key has no quota for %s. Image models need billing switched on: in "
                        "aistudio.google.com open Get API key, then Set up billing on the key's project (it "
                        "becomes Tier 1, pay as you go). A free-tier key can make no images. A short wait does "
                        "not help, so I stopped." % model)
        raise
    for cand in resp.candidates or []:
        for part in (cand.content.parts if cand.content else []) or []:
            if getattr(part, "inline_data", None) and part.inline_data.data:
                with open(dest, "wb") as fh:
                    fh.write(part.inline_data.data)
                return
    raise RuntimeError("the API returned no picture (%s)" % (getattr(resp, "prompt_feedback", None) or "no reason given"))


# --------------------------------------------------------------------------- running

def log(entry):
    data = json.load(open(LOG)) if os.path.exists(LOG) else []
    data.append(entry)
    os.makedirs(GEM, exist_ok=True)
    with open(LOG, "w") as fh:
        json.dump(data, fh, indent=1)


def run(sel, args):
    made = 0
    failed = []
    for job in sel:
        have = painted(job)
        if have and not args.redo:
            print("  have  %-16s %s" % (job["id"], os.path.relpath(have, ROOT)))
            continue
        why = ready(job)
        if why:
            print("  wait  %-16s %s" % (job["id"], why))
            continue
        for take in range(args.takes):
            if args.budget and made >= args.budget:
                print("budget of %d pictures reached" % args.budget)
                return made
            dest = os.path.join(ROOT, job["out"])
            if args.takes > 1 or (have and args.redo):
                stem, ext = os.path.splitext(dest)
                dest = "%s.take%d%s" % (stem, take + 1 + len(glob.glob(stem + ".take*")), ext)
            if args.dry_run:
                print("  would %-16s -> %s  (template %s, %d refs, %s)\n%s\n" % (
                    job["id"], os.path.relpath(dest, ROOT), job["template"], len(job["refs"]), job["aspect"],
                    "\n".join("      " + l for l in job["prompt"].splitlines())))
                continue
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            t0 = time.time()
            ok = False
            for attempt in range(3):
                try:
                    via_cli(job, dest, args.gemini) if args.via == "cli" else via_api(job, dest)
                    ok = True
                    break
                except Fatal as e:
                    sys.exit("  stop  %-16s %s" % (job["id"], e))
                except Exception as e:   # rate limits and hiccups: wait and retry twice
                    print("  retry %-16s %s" % (job["id"], str(e)[:300]))
                    if attempt < 2:
                        time.sleep(20 * (attempt + 1))
            if not ok:   # three misses: skip it and go on; running the command again tries it again
                print("  skip  %-16s no picture after three tries" % job["id"])
                failed.append(job["id"])
                break
            made += 1
            log({"id": job["id"], "file": os.path.relpath(dest, ROOT), "via": args.via,
                 "model": _api.get("model", MODEL) if args.via == "api" else os.environ.get("NANOBANANA_MODEL", "default"),
                 "seconds": round(time.time() - t0), "at": time.strftime("%Y-%m-%d %H:%M")})
            print("  made  %-16s %s  (%ds)" % (job["id"], os.path.relpath(dest, ROOT), time.time() - t0))
            time.sleep(args.pause)
    if failed:
        print("skipped %d: %s. Run the same command again to retry them." % (len(failed), ", ".join(failed)))
    return made


def cut():
    for cmd in (["python3", "tools/cut_rig.py"], ["python3", "tools/cut_scene.py"]):
        subprocess.run(cmd, cwd=ROOT)
    print("now: godot --headless --path . --import")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--batch", choices=BATCHES + ["all", "ch2"], help="one batch, all of them in order, or ch2 (the "
                    "four Chapter 2 batches)")
    ap.add_argument("--only", nargs="+", metavar="ID")
    ap.add_argument("--via", choices=["auto", "cli", "api"], default="auto",
                    help="auto: the Gemini CLI if it is installed, else the API")
    ap.add_argument("--gemini", default="gemini", help="the Gemini CLI command")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--redo", action="store_true", help="paint again even if a picture exists (saved as .takeN)")
    ap.add_argument("--takes", type=int, default=1, help="pictures per job, to choose from")
    ap.add_argument("--budget", type=int, default=0, help="stop after this many pictures")
    ap.add_argument("--pause", type=float, default=4.0, help="seconds between pictures")
    ap.add_argument("--cut", action="store_true", help="run the cutters afterwards")
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--next", action="store_true", help="print the next unpainted job as JSON (for an agent)")
    ap.add_argument("--done", metavar="ID", help="file a picture made elsewhere for a job (with --file)")
    ap.add_argument("--file")
    ap.add_argument("--pick-style", choices=["A", "B", "C"])
    ap.add_argument("--models", action="store_true", help="list the image models your API key can use")
    args = ap.parse_args()
    if args.via == "auto":
        args.via = "cli" if shutil.which(args.gemini) else "api"
    orchard_layout()
    all_jobs = jobs()
    sel = [j for j in all_jobs if (not args.batch or args.batch == "all" or j["batch"] == args.batch
                                   or (args.batch == "ch2" and j["batch"] in CH2_BATCHES))
           and (not args.only or j["id"] in args.only)]

    if args.models:
        try:
            client, model, _types = api_client()
            print("image models offered to this key:", ", ".join(sorted(image_models(client))))
            print("the script will use:", model)
        except Fatal as e:
            sys.exit(str(e))
        return
    if args.pick_style:
        src = painted(next(j for j in all_jobs if j["id"] == "trial_" + args.pick_style))
        if not src:
            sys.exit("trial %s is not painted yet" % args.pick_style)
        from PIL import Image
        Image.open(src).convert("RGB").save(STYLE_REF)
        line = re.findall(r"- \*\*([ABC]) — [^:]+:\*\* \*\"(.*?)\"\*", open(DORN).read(), re.S)
        open(STYLE_LINE, "w").write(_flat(dict(line)[args.pick_style]) + "\n")
        Image.open(src).convert("RGB").save(os.path.join(GEM, "scenes_tf_orchard.png"))
        os.makedirs(os.path.join(GEM, "scenes"), exist_ok=True)
        if not os.path.exists(os.path.join(GEM, "scenes", "tf_orchard.png")):
            shutil.copy(src, os.path.join(GEM, "scenes", "tf_orchard.png"))
        os.remove(os.path.join(GEM, "scenes_tf_orchard.png"))
        print("style %s picked: scenes will match %s" % (args.pick_style, os.path.relpath(src, ROOT)))
        return
    if args.list:
        for b in BATCHES:
            js = [j for j in all_jobs if j["batch"] == b]
            print("%s  %d/%d painted" % (b, sum(1 for j in js if painted(j)), len(js)))
            for j in js:
                print("   %s %-16s %s" % ("x" if painted(j) else (" " if not ready(j) else "-"), j["id"], j["title"]))
        return
    if args.next:
        for j in sel:
            if not painted(j) and not ready(j):
                print(json.dumps(dict(j, template=os.path.join(ROOT, j["template"]) if j["template"] else None,
                                      refs=[os.path.join(ROOT, p) for p in j["refs"]],
                                      out=os.path.join(ROOT, j["out"])), indent=1, ensure_ascii=False))
                return
        print("{}")
        return
    if args.done:
        j = next((j for j in all_jobs if j["id"] == args.done), None)
        if not j or not args.file or not os.path.exists(args.file):
            sys.exit("usage: --done <job id> --file <picture>")
        dest = os.path.join(ROOT, os.path.splitext(j["out"])[0] + os.path.splitext(args.file)[1].lower())
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        shutil.copy(args.file, dest)
        log({"id": j["id"], "file": os.path.relpath(dest, ROOT), "via": "agent", "at": time.strftime("%Y-%m-%d %H:%M")})
        print("filed", os.path.relpath(dest, ROOT))
        return
    if not sel:
        sys.exit("no jobs match")
    if not args.batch and not args.only and not args.dry_run:
        sys.exit("name a --batch (in order: %s; or all) or --only ids" % ", ".join(BATCHES))
    made = run(sel, args)
    print("%d picture(s) made" % made)
    if args.cut and made:
        cut()


if __name__ == "__main__":
    main()
