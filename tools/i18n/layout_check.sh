#!/bin/bash
# Every screen, every phone shape, every language against English (and the overflow/overlap
# check of tests/screen_fit.gd in each language). Runs JOBS games at a time, each with its own
# user:// folder.   tools/i18n/layout_check.sh [out dir] [lang ...]
cd "$(dirname "$0")/../.."
OUT=${1:-/tmp/layout}; shift
LANGS=${*:-$(python3 -c "import re;print(' '.join(re.findall(r'^\t\[\"(\w+)\"', open('scripts/loc.gd').read(), re.M)))")}
JOBS=${JOBS:-6}
mkdir -p "$OUT"
one() {
	L=$1
	XDG_DATA_HOME="$OUT/home_$L" timeout 1500 godot --headless --fixed-fps 60 --path . --script res://tests/screen_fit.gd -- \
		--check --lang=$L --dump="$OUT/$L.json" > "$OUT/$L.log" 2>&1
	echo "$L: $(grep 'screen_fit:' "$OUT/$L.log")"
}
export -f one; export OUT
one en
printf '%s\n' $LANGS | grep -vx en | xargs -P "$JOBS" -I{} bash -c 'one {}'
python3 tools/i18n/compare_layout.py "$OUT" $(printf '%s\n' $LANGS | grep -vx en)
