# Translating Rock Skippin'

Rock Skippin' is a cute, funny mobile game: you skip a little stone (or a pancake, a pizza slice, a
rubber duck...) across a lake by tapping at the moment it touches the water. Players are all ages.
Tone: warm, playful, simple words a 10-year-old understands. Never stiff or formal.

## Files
- `_source.json`: every English string (the key) with a note saying where it shows and how long it may be.
- `<code>.json`: one file per language, `{ "English key": "translation" }`, the SAME keys as `_source.json`,
  every one filled. UTF-8, real characters (no \u escapes needed), valid JSON (escape `"` and keep `\n`).
- `_glossary/<code>.md`: the game terms you chose for this language (see below), one line each.

## Rules
1. Natural, correct, idiomatic. Write what a native game localiser would ship, not a word-for-word copy.
2. SHORT. Screens are small and the text has fixed room. Match the English length where you can;
   CAPS UI words and in-run words must stay about as short as the English (in-run words: 1-2 words).
   If the literal translation is long, pick a shorter natural wording with the same meaning.
3. Keep every `{placeholder}` exactly (`{n}`, `{thr}`, `{map}`, `{all}`, `{a}`, `{b}`, `{r}`, `{h}`,
   `{m}`, `{time}`, `{what}`, `{dia}`, `{best}`, `{last}`). Move them where the grammar needs them.
   Keep `\n` line breaks (same count). Keep `x2` / `x{n}` multipliers as they are.
4. CAPS: where the English is in CAPITALS, use capitals too if the script has them (Turkish/Azerbaijani:
   i -> İ, ı -> I). Scripts without capitals (CJK, Arabic, Hebrew, Indic, Thai): just write it normally.
5. Game terms: pick ONE word for each and use it everywhere (glossary): PERFECT (a perfectly timed
   skip), EARLY, LATE, FLY (long flight mechanic), RUSH (a fast section with double points), COMBO,
   LONG / QUICK (a long or a quick next skip), skip (verb and noun), stone, gold, diamonds, map/world,
   mastery, album, rank. It is fine to keep a term in English (e.g. COMBO) if that is what games in
   this language usually do, but be consistent.
6. Names: translate creature, stone and map names so they are fun and natural in the language (they
   are descriptive: "Sleepy Turtle", "Pizza Slice", "Morning Lake"). Pun/brand-like names may be
   adapted freely. Keep them short.
7. Phone notifications (notes say TITLE/BODY): friendly, short, no exclamation overload.
8. Never translate `Rock Skippin'` (the game's name). It does not appear in the strings anyway.
9. Numbers are inserted by the game; do not write numbers yourself.

When done, run `python3 tools/i18n/check.py <code>` and fix everything it reports.
