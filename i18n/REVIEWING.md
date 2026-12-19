# Review pass (second translator)

You review translations someone else made. Read i18n/TRANSLATING.md (the rules) and the language's
glossary i18n/_glossary/<code>.md, then read EVERY entry of i18n/<code>.json next to the English key
and its note in i18n/_source.json.

Look for, and fix directly in i18n/<code>.json:
1. Wrong meaning. Main risks: game words taken in the wrong sense. "skip" = a stone bouncing on water
   (not "to skip/omit"), RUSH = a fast section with double points (not hurry/crowd), FLY = the stone's
   long flight (not the insect), PERFECT = a perfectly timed bounce, LONG!/QUICK! = the next bounce
   is long (wait) / quick (tap sooner), TAILWIND/HEADWIND, AT RISK (the flight gauge may be lost),
   SAVED!, HEAVY!, stone names (Pancake, Frisbee, Vinyl Record are objects you throw), creature names
   (real animals should use the language's real common name when one exists), map names.
2. Unnatural or stiff wording, grammar errors, wrong agreement, typos, wrong capitalisation rules.
3. Inconsistency with the glossary (the same game term must be the same word everywhere).
4. Too long for the place (notes say where it shows): shorten without losing the meaning.
5. Placeholders and \n kept exactly.
Keep everything that is already good: do not rewrite for taste. Work in your own temp folder
(mktemp -d), never a shared /tmp path. Edit with a Python script (json load, change values, json.dump
ensure_ascii=False, indent=1). Then run `python3 tools/i18n/check.py <code>` until OK.
If you change a glossary term, update i18n/_glossary/<code>.md and every string using it.
