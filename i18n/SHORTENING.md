# Shortening pass: keep every translation close to the English length

The layout was tuned to the English text. A translation much wider than the English looks bad on
screen (crowded, shrunk, or touching other things). The owner's rule: stay close to the English
length; where a translation is longer, use a shorter wording with the SAME meaning. Never lose or
change the meaning to save space.

## Budgets (tools/i18n/budget.py)
Widths are measured in the real game font chain at the same size, so a wide alphabet counts as wide.
- In-run words (PERFECT!, EARLY, LATE, SAVED!, SPEED UP!, GOAL!, wind/gauge words...): at most
  1.25x the English width (or English + about 2 letters for very short words) and at most 2 words.
  They are never shrunk on screen, so this matters most. Think of a sports or arcade game shout.
- Creature / stone / map names: at most the longest English name of that kind.
- Daily mission lines: at most 1.1x the longest English mission line.
- Everything else on screen: at most 1.35x the English width (or English + about 3 letters).
- Phone notifications: no budget.

## How to work
1. Read i18n/TRANSLATING.md, your language's i18n/_glossary/<code>.md, and the notes in
   i18n/_source.json for each key you touch.
2. Make your own temp folder: `T=$(mktemp -d)`. Never write in a shared /tmp path.
3. Measure: `cd /home/user/rockskippin && godot --headless --path . --script res://tools/i18n/measure.gd -- --out=$T/w.json`
   then `python3 tools/i18n/budget.py $T/w.json <codes> --json=$T/over.json`. The JSON lists each
   key over budget with its width, budget and English width.
4. For each key over budget, find a shorter wording with the same meaning that a native player
   would find natural: a shorter synonym, a common game abbreviation, dropping a filler word,
   a shorter grammatical form. Keep glossary terms consistent: if you shorten a glossary term,
   change it everywhere it is used in that language and update the glossary.
5. If, and only if, no shorter natural wording of the same meaning exists, list the key in
   i18n/_exceptions/<code>.json as {"KEY": "short reason in English"}. An exception still has to be
   within 1.15x the budget, so it must be near the limit anyway. Do not use exceptions for
   convenience: the owner reads the count.
6. Edit i18n/<code>.json with Python (json.load / json.dump with ensure_ascii=False, indent=1).
   Keep placeholders ({n}, {map}...) and \n exactly.
7. Re-measure until `budget.py` reports every key within budget for your languages, then run
   `python3 tools/i18n/check.py <codes>`.
8. Touch only i18n/<code>.json, i18n/_glossary/<code>.md and i18n/_exceptions/<code>.json for your
   languages. No git.

Report per language: how many keys shortened, the most important ones (English -> old -> new),
and every exception with its reason.
