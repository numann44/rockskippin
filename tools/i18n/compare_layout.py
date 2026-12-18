#!/usr/bin/env python3
"""Holds every language's screens against the English run (tests/screen_fit.gd --dump), label by
label, and fails on anything that differs from English:
  moved      a label's box is not where the English one is (more than 1 px)
  wraps      it takes more lines than in English
  spills     its letters run out of the button/plate/card it is written on (or off the screen)
  overlaps   its letters touch other text or a picture that the English ones do not touch
  shrunk     it had to be shrunk below 70% to fit, or below 22 px
  english    it shows an English text that has a translation
  missing    a label the English screen has is not there (or the other way round)
  python3 tools/i18n/compare_layout.py <dump dir> [lang ...]
<dump dir> holds en.json and <lang>.json from screen_fit.gd --dump. Exits 1 on any fault.
"""
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = json.load(open(os.path.join(ROOT, "i18n", "_source.json"), encoding="utf-8"))


def ov(a, b, m=3.0):
    x = min(a[0] + a[2], b[0] + b[2]) - max(a[0], b[0])
    y = min(a[1] + a[3], b[1] + b[3]) - max(a[1], b[1])
    return x > m and y > m


def onscreen(r):
    return r[0] + r[2] > 0 and r[0] < 1080 and r[1] + r[3] > 0


def grid_hit(a, b):
    """Does text ink a reach a drawn cell of picture b (its grid over b's used area)?"""
    g = b.get("grid")
    if not g:
        return True
    r = b["gink"]
    n = len(g)
    cw, ch = r[2] / n, r[3] / n
    for gy, row in enumerate(g):
        for gx, c in enumerate(row):
            if c == "1" and ov(a, [r[0] + gx * cw, r[1] + gy * ch, cw, ch], 1.0):
                return True
    return False


def order(path):
    return [int(x) for x in path.split("/") if x != ""]


def under_face(a, b):
    """Picture b is drawn before (under) the face label a is written on, and a's letters stay on
    that face: the face hides b where the letters are."""
    f = a.get("face")
    if not f or "face_path" not in a:
        return False
    i = a["ink"]
    inside = i[0] >= f[0] - 1 and i[1] >= f[1] - 1 and i[0] + i[2] <= f[0] + f[2] + 1 and i[1] + i[3] <= f[1] + f[3] + 1
    return inside and order(b["path"]) < order(a["face_path"])


def pairs(items):
    out = set()
    for i, a in enumerate(items):
        if "text" not in a or "ink" not in a or not onscreen(a["ink"]):
            continue
        for b in items:
            if b is a or b["path"].startswith(a["path"] + "/") or a["path"].startswith(b["path"] + "/"):
                continue
            r = b.get("ink", b["rect"])
            # A thin decoration (a dotted trail) may be grazed by an accent: a few pixels more allowed
            if ov(a["ink"], r, 5.0 if b.get("decor") else 3.0) and ("text" in b or (grid_hit(a["ink"], b) and not under_face(a, b))):
                out.add((a["path"], b["path"]))
    return out


def compare(en, lo, tr):
    faults = []
    for key, eitems in en.items():
        litems = lo.get(key)
        if litems is None:
            faults.append((key, "missing", "screen not captured"))
            continue
        E = {x["path"]: x for x in eitems}
        L = {x["path"]: x for x in litems}
        for p in E.keys() - L.keys():
            if "text" in E[p]:
                faults.append((key, "missing", "label \"%s\" not shown" % E[p]["shown"]))
        for p in L.keys() - E.keys():
            # (a word English has baked in its picture is written as a label in other languages)
            if "text" in L[p] and not L[p].get("extra"):
                faults.append((key, "missing", "extra label \"%s\"" % L[p]["shown"]))
        for p in E.keys() & L.keys():
            e, l = E[p], L[p]
            if "text" not in l:
                continue
            name = "\"%s\"" % l["shown"].replace("\n", " ")[:40]
            # Up and down: exactly where English is. Sideways: a label in a row (HBox) moves with the
            # width of its neighbours' words, so only a label on its own must keep its box.
            # In-run words follow the stone, which can sit a pixel or two apart between runs.
            # (An in-run word follows the stone, so there only its own spills and touches count.)
            tol = 3.0 if key.endswith(" run") else 1.0
            if " word_" in key:
                tol = 1e9
            # Up and down the line's middle must stay; a label shrunk to fit may be lower than the English
            # one, an in-run word lifted clear of its points (lift, measured from its own letters) may be
            # higher by exactly that
            dy = (l["box"][1] + l["box"][3] / 2) - (e["box"][1] + e["box"][3] / 2) + l.get("lift", 0)
            vert = abs(dy) > tol or (l["fs"] >= l["base"] and abs(e["box"][3] - l["box"][3]) > tol)
            # (a left-aligned label's letters start at its left edge: a narrower box, stopping before
            # something drawn beside it, moves nothing)
            narrower = l.get("halign") == 0 and l["box"][2] < e["box"][2]
            side = not l.get("in_box") and (abs(e["box"][0] - l["box"][0]) > tol or (abs(e["box"][2] - l["box"][2]) > tol and not narrower))
            if vert or side:
                faults.append((key, "moved", "%s box %s, English %s" % (name, l["box"], e["box"])))
            if l["lines"] > max(e["lines"], l.get("max_lines", 0)):
                faults.append((key, "wraps", "%s %d lines, English %d" % (name, l["lines"], e["lines"])))
            # Out of the button, plate or card it is written on (a label without one: off the screen)
            def spill(x):
                f = x.get("face") or [0, -1e9, 1080, 2e9]
                i = x["ink"]
                return max(f[0] - i[0], (i[0] + i[2]) - (f[0] + f[2]), f[1] - i[1], (i[1] + i[3]) - (f[1] + f[3]))
            if onscreen(l["ink"]) and spill(l) > max(0.0, spill(e)) + 2.0:
                faults.append((key, "spills", "%s %.0f px out of %s" % (name, spill(l), "its face" if l.get("face") else "the screen")))
            # Room left between the letters and the sides of their button or card: at least what
            # English leaves, up to 14 px (letters run up to the edge only where English does too)
            def side_room(x):
                f, i = x.get("face"), x["ink"]
                return min(i[0] - f[0], (f[0] + f[2]) - (i[0] + i[2])) if f else 1e9
            # (on a big panel the room is counted from its outer edge, rim included: about 74 px)
            need = 74.0 if l.get("face") and l["face"][2] >= 540 and l["face"][3] >= 540 else 14.0
            if l.get("face") and e.get("face") and onscreen(l["ink"]) and side_room(l) < min(side_room(e), need) - 1.0:
                faults.append((key, "spills", "%s %.0f px from the side of its face (English %.0f)" % (name, side_room(l), side_room(e))))
            if l.get("broken"):
                faults.append((key, "spills", "%s has a word cut across two lines" % name))
            if l.get("trimmed"):
                faults.append((key, "spills", "%s cut short (does not fit even small)" % name))
            if l["base"] and (l["fs"] / l["base"] < 0.70 or (l["fs"] < 22 and l["fs"] < l["base"])):
                faults.append((key, "shrunk", "%s to %d%%" % (name, round(100 * l["fs"] / l["base"]))))
            s = l["shown"]
            if s in SRC and tr.get(s, s) != s:
                faults.append((key, "english", "%s shown in English" % name))
        new = pairs(litems) - pairs(eitems)
        new = {tuple(sorted(x)) if (x[1], x[0]) in new and "text" in L.get(x[1], {}) else x for x in new}
        for a, b in sorted(new):
            if a in L and b in L:
                faults.append((key, "overlaps", "\"%s\" touches %s" % (L[a].get("shown", "")[:30].replace("\n", " "),
                               "\"%s\"" % L[b]["shown"][:30].replace("\n", " ") if "shown" in L[b] else "a picture")))
    return faults


def main():
    d = sys.argv[1]
    langs = sys.argv[2:] or sorted(f[:-5] for f in os.listdir(d) if f.endswith(".json") and f != "en.json")
    en = json.load(open(os.path.join(d, "en.json")))
    total = 0
    report = {}
    for L in langs:
        p = os.path.join(d, L + ".json")
        if not os.path.exists(p):
            print("%-6s no run" % L)
            total += 1
            continue
        tp = os.path.join(ROOT, "i18n", L + ".json")
        tr = json.load(open(tp, encoding="utf-8")) if os.path.exists(tp) else {}
        f = compare(en, json.load(open(p)), tr)
        report[L] = f
        total += len(f)
        checked = sum(len([x for x in v if "text" in x]) for v in en.values())
        print("%-6s %5d labels on %d screens checked, %d faults" % (L, checked, len(en), len(f)))
        for k, kind, msg in f[:400]:
            print("   %s  %-8s %s" % (k, kind, msg))
    json.dump(report, open(os.path.join(d, "report.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    sys.exit(1 if total else 0)


main()
