#!/usr/bin/env python3
"""Lists every player-facing English string of the game into i18n/_source.json:
{key: note}. The note tells translators where the text shows and how long it may be.

Sources: the data tables (creature names and traits, stones, maps, missions, ranks, reminder
notifications, game over lines) and the UI strings written in the scripts (UI_KEYS below, kept by
hand: add a key here when the code shows a new English text). Run from the repo root:
  python3 tools/i18n/extract.py
"""
import json, re, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
def read(p): return open(os.path.join(ROOT, p), encoding="utf-8").read()

out = {}
def add(k, note):
    if k not in out:
        out[k] = note

W = "In-run word popping over the stone: 1-2 words, short, CAPS, like a shout."
BTN = "Button label, CAPS, keep about as short as the English (fits a fixed button)."
TITLE = "Screen or window title on a plate, CAPS, short."
SMALL = "Small caption, CAPS, short."
LINE = "Game over reward line (left of a gold amount), CAPS, short."

UI = {
 # in-run words
 "PERFECT!": W, "EARLY": W, "LATE": W, "SPLASH!": W + " (stone tapped far too early and sank)",
 "SUNK!": W + " (no tap in time, stone sank)", "TOO HEAVY!": W + " (stone sank after too many misses)",
 "NICE LANDING!": W + " (landed a long flight)", "SAVED!": W + " (a PERFECT rescued a heavy stone)",
 "HEAVY!": W + " (stone got heavy after misses)", "LAST CHANCE!": W, "LONG!": W + " (next skip is a long one: wait)",
 "QUICK!": W + " (next skip comes quickly: tap sooner)", "SPEED UP!": W, "NEW BEST!": W + " also a ribbon on the game over card",
 "LEVEL {n}!": W + " {n} = map level number", "RUSH CLEAR!": W + " (survived a fast RUSH section)",
 "LIFTOFF!": W + " (stone takes off into a long flight)", "TAP!": W, "GOAL!": W + " (a daily mission completed)",
 "FLY": "Word on the flight gauge and the flight mechanic name, 1 word, CAPS. Also a game over line.",
 "READY!": "Word on the flight gauge when it is full, CAPS, 1 word.",
 "AT RISK": "Word on the flight gauge after a miss (charge may be lost), CAPS, 1-2 words.",
 "RUSH x2": "Tag shown during RUSH (points doubled), keep 'x2'. CAPS. RUSH is a game mechanic name (a fast section).",
 "TAILWIND": "Wind tag word (wind from behind), CAPS, 1 word.",
 "HEADWIND": "Wind tag word (wind against), CAPS, 1 word.",
 "COMBO x{n}": "HUD multiplier, keep x{n}. CAPS. 'COMBO' may stay English if that is usual in games.",
 "BEST {n}": "HUD line under the score: best score. CAPS.",
 "BEST  {n}": "Menu line: the player's best score. CAPS.",
 "{n} TO GO": "HUD line: points left to beat the best score. CAPS.",
 "NO RECORD YET": "Menu line when there is no best score yet. CAPS, short.",
 "BEST": "Small tag on the ghost stone that marks the player's best distance. CAPS, 1 word.",
 "wait for it": "First-time hint under LONG!, lowercase, 2-3 words.",
 "tap sooner": "First-time hint under QUICK!, lowercase, 2-3 words.",
 "PERFECTs fill it": "First-time hint under the FLY gauge: PERFECT skips fill it. Short. Keep the word PERFECT as the game's term.",
 "skip far here to level up": "One-time line on the WORLDS screen: skipping far on a map raises its level. lowercase, short.",
 "PERFECTs evolve your stone": "One-time line on the MASTERY screen: PERFECT skips make the stone's look evolve. short.",
 # title and menu
 "Time every skip. Beat your best.": "Tagline on the first-launch title screen. Two short sentences.",
 "TAP TO START": "Title screen call to action, CAPS.",
 "TAP TO THROW": "First run hint over the stone, CAPS.",
 "then tap again when it touches the water": "Hint line under TAP TO THROW, lowercase, short.",
 "then tap again the moment it touches the water": "Hint line under TAP TO THROW, lowercase, short.",
 "PLAY": BTN, "HOME": BTN, "RETRY": BTN, "SHOP": "Menu dock tab + shop title, CAPS, 1 word.",
 "WORLDS": "Menu dock tab + screen title (the maps/levels to play), CAPS, 1 word.",
 "ALBUM": "Menu dock tab + screen title (creature card collection), CAPS, 1 word.",
 "DAILY": "Menu dock tab + screen title (daily missions), CAPS, 1 word.",
 "PAUSED": TITLE, "SETTINGS": TITLE, "LICENSES": SMALL + " (legal notices)",
 "MUSIC": SMALL, "SOUND": SMALL + " (sound effects)", "REMINDERS": SMALL + " (notifications on/off)",
 "HOW TO PLAY": TITLE, "RATE US": TITLE, "PRIVACY": BTN + " (privacy policy)",
 "AD CHOICES": BTN + " (ad privacy/consent options)", "LANGUAGE": SMALL,
 "COLLECT": BTN + " (take a reward)", "DAILY GIFT": TITLE + " (daily login reward)",
 "DAY {n}": "Day number on a daily gift tile, CAPS, very short.",
 "CONTINUE?": "Big word over the revive offer after the stone sank, CAPS, 1 word.",
 "FREE": "Small word on a button (watch an ad / costs nothing), CAPS, 1 word.",
 "UNLOCK": BTN + " (buy a stone or map)", "NEW!": W + " (new creature discovered)",
 "NEW": "Small NEW mark/label, CAPS, 1 short word.",
 "WORLD {n} / {all}": SMALL,
 "TAP to throw the stone.": "How to play, line 1. Short sentence. TAP is emphasised.",
 "TAP again as it touches the water.\nThe gold ring is PERFECT.": "How to play, line 2. Two short lines, keep the line break. PERFECT is the game's term.",
 "PERFECTs build COMBO and FLY.\nFour misses in a row and it sinks!": "How to play, line 3. Two short lines, keep the line break. COMBO and FLY are game terms.",
 "MASTER": "Top stone mastery level / title, CAPS, 1 word.",
 "MASTERY": TITLE + " (stone mastery screen)", "MASTERY {n}": LINE + " (stone mastery level reached)",
 "BASE": "Caption under the first (base) look on the mastery path, CAPS, 1 word.",
 "{n} PERFECT": "Mastery count, e.g. '250 PERFECT' (PERFECT skips needed). CAPS.",
 "{n} / {all} PERFECT": "Mastery progress, e.g. '120 / 250 PERFECT'. CAPS.",
 "LEGENDARY": "Creature rarity, CAPS.", "EPIC": "Creature rarity, CAPS.", "RARE": "Creature rarity, CAPS.", "COMMON": "Creature rarity, CAPS.",
 "LEGENDARY x{n}": LINE, "COMPLETE ALBUM": SMALL + " (reward for finishing a map's album)",
 "SEEN {n}": "Album card: how many times the player passed this creature. CAPS.",
 "SET COMPLETE": LINE + " (all creatures of a rarity found)",
 "SCORE": LINE, "NEW BEST": LINE, "GOAL": LINE + " (daily mission done)",
 "LEVEL {n}": LINE + " (map level reached)", "LEVEL {a} > {b}": LINE + " (map level went from a to b)",
 "{what} {n} m": LINE + " e.g. 'WIND 120 m' ({what} is a translated word, m = metres)",
 "WIND": LINE, "QUICK": LINE, "LONG": LINE, "BOUNCE": LINE, "RUSH CLEAR": LINE, "DISTANCE": LINE,
 "{n} more to RANK {r}": "Daily screen: missions left to reach the next rank. Short.",
 "ALL 3 DONE": SMALL, "NEW GOALS IN {time}": "Daily screen: time until new missions, {time} like '5h 03m'. CAPS.",
 "{h}h {m}m": "Countdown hours and minutes, e.g. '5h 03m'. Use the language's usual short units.",
 "DONE": "Mission card stamp, CAPS, 1 word.", "SWAP": BTN + " (replace a mission)",
 "NO ADS": "Shop item: removes ads forever. CAPS.", "RESTORE PURCHASES": BTN + " (small)",
 "BUY?": "Shop button asking to confirm a purchase, CAPS, 1 word + ?",
 "RATE": BTN + " (rate the game in the store)", "Thanks for skipping!": "Line on the RATE US card, friendly, short.",
 "Thanks for\nskipping!": "Same line on two lines, keep the line break.",
 "NOT ENOUGH GOLD": TITLE, "TOP UP": "Word on the window that covers missing gold with diamonds, CAPS, 1-2 words.",
 "x2": "Keep as is.",
 "Reminders": "Android notification channel name (phone settings).",
 "Daily gift and mission reminders": "Android notification channel description (phone settings).",
}
for k, v in UI.items():
    add(k, v)

# map tags (WORLDS card) and gold line labels
mm = read("scripts/map_mix.gd")
for t in re.findall(r'"tag": "([^"]+)"', mm):
    add(t, "Map style tag on a WORLDS card (what this map has more of), CAPS, 1-2 words.")
for t in re.findall(r'"label": "([^"]+)"', mm):
    add(t, LINE)

# maps
for n in re.findall(r'"name": "([^"]+)"', read("scripts/themes.gd")):
    add(n, "Map (world) name. Title case like the English. Short, a place name in the game.")
# stones
for n in re.findall(r'"name": "([^"]+)"', read("scripts/throwables.gd")):
    add(n, "Name of a throwable the player skips (a stone or a funny object). Title case, short.")
# ranks
ms = read("scripts/missions.gd")
for n in re.findall(r'\[\d+, "([A-Z ]+)"\]', ms):
    add(n, "Player rank title (rises with daily missions), CAPS, 1-2 words, cute water/skipping theme.")
for n in re.findall(r'"text": "([^"]+)"', ms):
    add(n, "Daily mission line. {n} number, {thr} stone name, {map} map name: keep the braces. Short, imperative. PERFECT, FLY and RUSH are game terms (keep the game's words for them).")
add("FLY once", "Mission fragment variant: 'FLY {n} times' when n is 1. Must start the same way as your translation of 'FLY {n} times...' lines.")
for n in re.findall(r'"text": "(FLY \{n\} times[^"]*)"', ms):
    add(n.replace("FLY {n} times", "FLY once"), "Daily mission line, singular variant (n = 1). Keep {thr}/{map} braces.")
for n in re.findall(r'"text": "(Clear \{n\} RUSH[^"]*)"', ms):
    add(n.replace("Clear {n} RUSH", "Clear a RUSH"), "Daily mission line, singular variant (n = 1). Keep {map} braces.")
out.pop("FLY once", None)

# creatures and traits
ar = read("scripts/album_roster.gd")
for n in re.findall(r'"name": "([^"]+)"', ar):
    add(n, "Creature name on an album card (cute creature that appears on the water or flies by). Title case, short, playful.")
for t in sorted(set(re.findall(r'\["([a-z]+)", \d\]', ar))):
    add(t.upper(), "Creature trait on an album card (a stat with 1-5 marks), CAPS, 1 short word.")
for t in re.findall(r'"(LEGENDARY|EPIC|RARE|COMMON)"', read("scripts/album_screen.gd")):
    pass

# reminders (phone notifications)
rm = read("scripts/reminders.gd")
for a, b in re.findall(r'\["((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)"\]', rm):
    add(a.replace("\\'", "'"), "Phone notification TITLE. Friendly, short. Keep {n} {dia} {map} {best} {last} braces.")
    add(b.replace("\\'", "'"), "Phone notification BODY line. Friendly, short. Keep braces.")
add("The lake", "Fallback map name in a notification ('{last} misses you').")

os.makedirs(os.path.join(ROOT, "i18n"), exist_ok=True)
json.dump(out, open(os.path.join(ROOT, "i18n/_source.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(out), "strings")
