#!/usr/bin/env python3
"""Length budget: every translation must stay close to the width the English text has on screen,
because the layout was tuned to the English (user, 2026-12-17). Reads the widths that
tools/i18n/measure.gd wrote (rendered in each language's real font chain) and fails on any key
over its budget:
  in-run words (pop over the stone, gauge and wind words): at most 1.25x the English width (or the
      English plus about two letters, for very short words) and at most 2 words; never shrunk
  creature, stone and map names: at most the longest English name of that kind (they share one box)
  daily mission lines: at most 1.1x the longest English mission line
  phone notifications: no budget (the phone wraps them)
  everything else on screen: at most 1.35x the English width (or the English plus about three letters)
  A key with no shorter natural wording of the same meaning may be listed, with the reason, in
  i18n/_exceptions/<lang>.json ({"KEY": "reason"}); it then passes if it stays within 1.15x its
  budget (it must still fit on screen: tests/screen_fit.gd checks that).
  python3 tools/i18n/budget.py /tmp/widths.json [lang ...] [--json=out.json]
"""
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = json.load(open(os.path.join(ROOT, "i18n", "_source.json"), encoding="utf-8"))
NO_SPACES = {"ja", "zh_CN", "zh_TW", "th"}


def kind(note):
    if note.startswith("Phone notification"):
        return "notif"
    if note.startswith("In-run word") or note.startswith("Word on the flight gauge") or \
            note.startswith("Wind tag word") or note.startswith("Tag shown during RUSH") or \
            note.startswith("HUD multiplier") or note.startswith("First run hint over the stone"):
        return "inrun"
    if note.startswith("Creature name"):
        return "creature"
    if note.startswith("Name of a throwable"):
        return "stone"
    if note.startswith("Map (world) name"):
        return "map"
    if note.startswith("Daily mission line"):
        return "mission"
    return "ui"


def budgets(en):
    longest = {}
    for k, n in SRC.items():
        kd = kind(n)
        longest[kd] = max(longest.get(kd, 0), en[k])
    out = {}
    for k, n in SRC.items():
        kd = kind(n)
        if kd == "notif":
            continue
        if kd == "inrun":
            out[k] = (kd, max(en[k] * 1.25, en[k] + 110))
        elif kd in ("creature", "stone", "map"):
            out[k] = (kd, longest[kd])
        elif kd == "mission":
            out[k] = (kd, longest[kd] * 1.1)
        else:
            out[k] = (kd, max(en[k] * 1.35, en[k] + 160))
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    jout = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--json=")), None)
    w = json.load(open(args[0]))
    langs = args[1:] or [l for l in w if l != "en"]
    b = budgets(w["en"])
    report = {}
    bad_total = 0
    for L in langs:
        tr = json.load(open(os.path.join(ROOT, "i18n", L + ".json"), encoding="utf-8"))
        bad = []
        exc_p = os.path.join(ROOT, "i18n", "_exceptions", L + ".json")
        exc = json.load(open(exc_p, encoding="utf-8")) if os.path.exists(exc_p) else {}
        for k, (kd, lim) in b.items():
            if k in exc:
                lim *= 1.15
            v = tr.get(k, k)
            over = w[L][k] > lim + 0.5
            words = len(v.split()) if L not in NO_SPACES else 1
            if over or (kd == "inrun" and words > 2 and len(k.split()) <= 2):
                bad.append({"key": k, "text": v, "kind": kd, "width": w[L][k], "budget": round(lim, 1),
                            "english_width": w["en"][k], "words": words})
        report[L] = bad
        bad_total += len(bad)
        print("%-6s %3d/%d within budget%s" % (L, len(b) - len(bad), len(b), "" if not bad else "  OVER: " + ", ".join(x["key"] for x in bad[:6]) + (" ..." if len(bad) > 6 else "")))
    if jout:
        json.dump(report, open(jout, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    sys.exit(1 if bad_total else 0)


main()
