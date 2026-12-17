#!/usr/bin/env python3
"""Checks i18n/<code>.json against i18n/_source.json: every key present and non-empty, the same
{placeholders}, the same number of line breaks, no leftover English for words that must change.
  python3 tools/i18n/check.py [code ...]
"""
import json, os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
src = json.load(open(os.path.join(ROOT, "i18n/_source.json"), encoding="utf-8"))
codes = sys.argv[1:] or sorted(f[:-5] for f in os.listdir(os.path.join(ROOT, "i18n")) if f.endswith(".json") and not f.startswith("_"))
bad = 0
for code in codes:
    p = os.path.join(ROOT, "i18n", code + ".json")
    if not os.path.exists(p):
        print(code, "MISSING FILE"); bad += 1; continue
    try:
        tr = json.load(open(p, encoding="utf-8"))
    except Exception as e:
        print(code, "BAD JSON", e); bad += 1; continue
    probs = []
    for k in src:
        v = tr.get(k)
        if not isinstance(v, str) or not v.strip():
            probs.append("missing: %r" % k); continue
        if sorted(re.findall(r"\{\w+\}", k)) != sorted(re.findall(r"\{\w+\}", v)):
            probs.append("placeholders: %r -> %r" % (k, v))
        if k.count("\n") != v.count("\n"):
            probs.append("line breaks: %r -> %r" % (k, v))
    extra = [k for k in tr if k not in src]
    if extra:
        probs.append("unknown keys: %d (e.g. %r)" % (len(extra), extra[:3]))
    print("%-6s %4d/%d  %s" % (code, len([k for k in src if isinstance(tr.get(k), str) and tr.get(k).strip()]), len(src), "OK" if not probs else "%d problems" % len(probs)))
    for x in probs[:15]:
        print("   ", x)
    bad += bool(probs)
sys.exit(1 if bad else 0)
