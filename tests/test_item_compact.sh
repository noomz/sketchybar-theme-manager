#!/usr/bin/env bash
#
# bundles/items/compact (#30). Runs plugin.sh as SketchyBar would, against a
# fake `sketchybar` (canned --query answers, every other argv logged) and a
# fake `osascript` (canned NSScreen lines); then item.lua under Lua with a
# fake `sbar`. Never touches the real bar.

# shellcheck source=tests/helpers.sh
# shellcheck disable=SC1091
. "$(cd -- "$(dirname -- "$0")" && pwd)/helpers.sh"

setup_sandbox

BUNDLE="$REPO_ROOT/bundles/items/compact"
PLUGIN="$BUNDLE/plugin.sh"
FIX="$SANDBOX/fix"
SB_LOG="$SANDBOX/sketchybar.argv"
TMPD="$SANDBOX/tmp"
mkdir -p "$FIX" "$TMPD" "$SANDBOX/bin"

# Fake sketchybar: --query bar | displays | <item>... answered from $FIX
# (bar, displays, item.<name>); the call logged to $SB_LOG.queries. Any other
# call logs its argv, one word per line, then `--`.
cat >"$SANDBOX/bin/sketchybar" <<'EOF'
#!/bin/sh
if [ "$1" = --query ]; then
  printf 'query %s\n' "$*" >>"$SB_LOG.queries"
  case "$2" in
    bar | displays) [ -f "$FIX/$2" ] && cat "$FIX/$2" ;;
    *)
      while [ "$#" -gt 1 ]; do
        [ -f "$FIX/item.$2" ] && cat "$FIX/item.$2"
        shift 2
      done
      ;;
  esac
  exit 0
fi
printf '%s\n' "$@" -- >>"$SB_LOG"
EOF
# Fake osascript: logs the call, prints $OSA_OUT; $OSA_FAIL = exit 1.
cat >"$SANDBOX/osascript" <<'EOF'
#!/bin/sh
printf 'osascript %s %s\n' "$1" "$2" >>"$SB_LOG.queries"
[ -z "$OSA_FAIL" ] || exit 1
printf '%s\n' "$OSA_OUT"
EOF
chmod 755 "$SANDBOX/bin/sketchybar" "$SANDBOX/osascript"

UNITS="a:high:full short icon,b:normal:full icon,c:low:full short"

# bar <item>... — `sketchybar --query bar` as 2.24 prints it (trimmed).
bar() {
  printf '{\n\t"position": "top",\n\t"margin": 20,\n\t"padding_left": 4,\n\t"padding_right": 2,\n\t"y_offset": 6,\n\t"items": [\n'
  printf '\t\t "%s",\n' "$@" | sed '$ s/,$//'
  printf '\t]\n}\n'
}
# displays "<id> <x> <w> <h>"... — `sketchybar --query displays`.
displays() {
  local d first=1
  printf '[\n'
  for d in "$@"; do
    # shellcheck disable=SC2086  # "<id> <x> <w> <h>" split on purpose
    set -- $d
    [ "$first" = 1 ] || printf ',\n'
    first=0
    printf '\t{\n\t\t"arrangement-id":%s,\n\t\t"DirectDisplayID":%s,\n\t\t"UUID":"X",\n\t\t"frame":{\n\t\t"x":%s.0000,\n\t\t"y":0.0000,\n\t\t"w":%s.0000,\n\t\t"h":%s.0000\n\t\t}\n\t}' "$1" "$1" "$2" "$3" "$4"
  done
  printf '\n]\n'
}
# item <name> <position> <drawing> <type> ["<display> <x> <w>"...] — one
# `sketchybar --query <name>` answer into $FIX (geometry first, as 2.24).
item() {
  local n="$1" pos="$2" dr="$3" ty="$4" r first=1
  shift 4
  {
    printf '{\n\t"name": "%s",\n\t"type": "%s",\n\t"geometry": {\n\t\t"drawing": "%s",\n\t\t"position": "%s",\n\t\t"padding_left": 4,\n\t\t"background": {\n\t\t\t"drawing": "on",\n\t\t\t"image": {\n\t\t\t\t"value": "(null)"\n\t\t\t}\n\t\t}\n\t},\n\t"icon": {\n\t\t"value": "x",\n\t\t"drawing": "on"\n\t},\n\t"bounding_rects": {\n' "$n" "$ty" "$dr" "$pos"
    for r in "$@"; do
      # shellcheck disable=SC2086  # "<display> <x> <w>" split on purpose
      set -- $r
      [ "$first" = 1 ] || printf ',\n'
      first=0
      printf '\t\t"display-%s": {\n\t\t\t"origin": [ %s, 35.000000 ],\n\t\t\t"size": [ %s, 34.000000 ]\n\t\t}' "$1" "$2" "$3"
    done
    printf '\n\t}\n}\n'
  } >"$FIX/item.$n"
}

NOTCH="0 1728 1117 956.5"
# scene <a> <b> <b.icon> <c> <vpn> — one 1728 display; right items laid out
# right to left (stm.a rightmost) at those widths. Room: 1728 - 20 - 2 -
# (956.5 + 8) - vpn = 741.5 - vpn.
scene() {
  rm -f "$FIX"/item.*
  bar logo stm.a stm.b stm.b.icon stm.c stm.compact vpn stm.compact.row.0 stm.a.row.0 >"$FIX/bar"
  displays "1 0 1728 1117" >"$FIX/displays"
  item logo left on item "1 20 40"
  item stm.a right on item "1 1400.000000 $1.000000"
  item stm.b right on item "1 1200 $2"
  item stm.b.icon right on item "1 1170 $3"
  item stm.c right on item "1 900 $4"
  item vpn right on item "1 700 $5"
  # popup rows and the chevron are never queried: these would count.
  item stm.compact right on item "1 600 999"
  item stm.a.row.0 popup on item "1 600 999"
}

# run_plugin [VAR=value...] — argv sketchybar got in $SB, queries in $QUERIES.
SB=""
QUERIES=""
run_plugin() {
  rm -f "$SB_LOG" "$SB_LOG.queries"
  env -i HOME="$HOME" TMPDIR="$TMPD" PATH="$SANDBOX/bin:/bin:/usr/bin" SB_LOG="$SB_LOG" FIX="$FIX" \
    NAME=stm.compact SENDER=routine STM_OSASCRIPT="$SANDBOX/osascript" OSA_OUT="$NOTCH" \
    STM_COMPACT_UNITS="$UNITS" "$@" /bin/sh "$PLUGIN" >/dev/null 2>&1
  SB=$(cat "$SB_LOG" 2>/dev/null || true)
  QUERIES=$(cat "$SB_LOG.queries" 2>/dev/null || true)
}
fresh() {
  rm -f "$TMPD"/stm-compact.*
}
# trigger_of <a> <b> <c> — the argv of a stm_compact trigger with those forms.
trigger_of() {
  printf '%s\n' --trigger stm_compact "STM_FORM_A=$1" "STM_FORM_B=$2" "STM_FORM_C=$3" --
}
# triggers — every logged trigger call, argv one per line.
triggers() {
  printf '%s\n' "$SB" | awk '$0 == "--trigger" { on = 1 } on { print } $0 == "--" { on = 0 }'
}

# The own-name moves compact sends every run (V72), and what else it sent.
MOVE_CHEVRON=$(printf '%s\n' --move stm.compact after stm.c)
MOVE_PAGE=$(printf '%s\n' --move stm.compact after stm.c --move stm.compact.next before stm.a --move stm.compact.prev after stm.compact.next)
MOVE_CLICK=$(printf '%s\n' --move stm.compact.prev after stm.compact.next)
moves() { printf '%s\n' "$SB" | grep -c '^--move$'; }
sets() { printf '%s\n' "$SB" | grep -c -E '^--(set|trigger)$'; }

it "lint, manifest: position right, display + wake events, mode shrink|page|groups, grey (I.cmp, I.pg, I.grp, V4)"
STM_ROOT="$REPO_ROOT" run_stm --porcelain lint item:compact
assert_status 0
assert_eq 'version = "0.6.0"' "$(grep '^version' "$BUNDLE/item.toml")"
assert_eq 'default_position = "right"' "$(grep '^default_position' "$BUNDLE/item.toml")"
assert_eq 'events = ["display_change", "system_woke"]' "$(grep '^events' "$BUNDLE/item.toml")"
assert_eq 'update_freq = 30' "$(grep '^update_freq' "$BUNDLE/item.toml")"
assert_contains "$(grep '^colors' "$BUNDLE/item.toml")" '"grey"'
assert_eq '[options.mode]' "$(grep '^\[options' "$BUNDLE/item.toml")"
assert_eq '[options.mode]
values = ["shrink", "page", "groups"]
default = "shrink"' "$(grep -A 2 '^\[options\.mode\]' "$BUNDLE/item.toml")"
done_it

it "install: mode is shrink unless the config says page; a value outside shrink|page is refused (V9, I.pg)"
D="$SANDBOX/cfg"
make_lua_config "$D"
STM_ROOT="$REPO_ROOT" run_stm --dir "$D" --no-reload install item:compact
assert_status 0
assert_contains "$(cat "$D/items_generated.lua" 2>/dev/null || true)" '["mode"] = "shrink"'
printf '[item.compact]\nmode = "page"\n' >"$D/stm.config.toml"
STM_ROOT="$REPO_ROOT" run_stm --dir "$D" --no-reload install --force item:compact
assert_status 0
loader=$(cat "$D/items_generated.lua" 2>/dev/null || true)
assert_contains "$loader" '["mode"] = "page"'
printf '[item.compact]\nmode = "tabs"\n' >"$D/stm.config.toml"
STM_ROOT="$REPO_ROOT" run_stm --dir "$D" --no-reload install --force item:compact
assert_status 1
assert_contains "$STM_ERR" '"tabs"'
assert_eq "$loader" "$(cat "$D/items_generated.lua" 2>/dev/null || true)" "a bad mode leaves the loader as it was"
done_it

it "install: [groups] reaches the loader as bar names; an installed item is stm.<name> (I.grp, #35)"
D="$SANDBOX/grp"
make_lua_config "$D"
STM_ROOT="$REPO_ROOT" run_stm --dir "$D" --no-reload install --force item:compact
assert_status 0
STM_ROOT="$REPO_ROOT" run_stm --dir "$D" --no-reload install --force item:cpu
assert_status 0
STM_ROOT="$REPO_ROOT" run_stm --dir "$D" --no-reload install --force item:mem
assert_status 0
printf '[groups]
work = "cpu, mem, front_app"
media = "spotify"
' >"$D/stm.config.toml"
STM_ROOT="$REPO_ROOT" run_stm --dir "$D" --no-reload install --force item:cpu
assert_status 0
loader=$(cat "$D/items_generated.lua")
assert_contains "$loader" 'groups = { "work:stm.cpu,stm.mem,front_app", "media:spotify" },'
assert_not_contains "$loader" 'groups = { "media:spotify", "work:' "declaration order, not sorted"
done_it

it "install: mode groups needs [groups]; a hostile [groups] leaves the loader alone (I.grp, #35)"
D="$SANDBOX/grp2"
make_lua_config "$D"
STM_ROOT="$REPO_ROOT" run_stm --dir "$D" --no-reload install --force item:compact
assert_status 0
loader=$(cat "$D/items_generated.lua")
assert_contains "$loader" 'groups = { },' "no [groups]: the field is there and empty"
printf '[item.compact]
mode = "groups"
' >"$D/stm.config.toml"
STM_ROOT="$REPO_ROOT" run_stm --dir "$D" --no-reload install --force item:compact
assert_status 2
assert_contains "$STM_ERR" "needs at least one group"
assert_eq "$loader" "$(cat "$D/items_generated.lua")" "no groups: the loader is not rewritten"
for bad in \
  '[groups]
work = "cpu, cpu"
' \
  '[groups]
work = "cpu, mem"
media = "cpu"
' \
  '[groups]
Work = "cpu"
' \
  '[groups]
row = "cpu"
' \
  '[groups]
toggle = "cpu"
' \
  '[groups]
work = ""
' \
  '[groups]
work = "cpu;mem"
' \
  '[groups]
work = "stm.compact"
' \
  '[groups]
work = "cpu, ../x"
'; do
  printf '%s\n' "$bad" >"$D/stm.config.toml"
  STM_ROOT="$REPO_ROOT" run_stm --dir "$D" --no-reload install --force item:compact
  assert_status 2 "[$bad]"
  assert_eq "$loader" "$(cat "$D/items_generated.lua")" "[$bad]: the loader is not rewritten"
done
done_it

it "install: a palette cannot define [groups] (I.grp, #35)"
mkdir -p "$SANDBOX/pal"
printf 'slug = "grpbad"
name = "Bad Groups"
[groups]
work = "cpu"
' >"$SANDBOX/pal/grpbad.toml"
STM_ROOT="$REPO_ROOT" run_stm lint "$SANDBOX/pal/grpbad.toml"
assert_status 1
assert_contains "$STM_ERR" "unsupported table [groups]"
done_it

it "1728 notch: low steps to short first, then high; b has no short (V58)"
fresh
scene 300 200 30 250 100
run_plugin
assert_eq "$(trigger_of short full short)" "$(triggers)"
# Every unit's width cached for the form it was measured in.
assert_eq "a full 300
b full 230
c full 250" "$(cat "$TMPD/stm-compact.widths")"
done_it

it "same widths + room: the same forms, run twice (V58 determinism)"
fresh
run_plugin
one=$(triggers)
fresh
run_plugin
assert_eq "$one" "$(triggers)"
done_it

it "run budget: one query each for bar, displays, all items; one osascript; rows never queried (V64)"
assert_eq "query --query bar
query --query displays
query --query logo --query stm.a --query stm.b --query stm.b.icon --query stm.c --query vpn
osascript -l JavaScript" "$QUERIES"
done_it

it "no trigger when every form is what was last sent (after its one repeat); widths measured again (V60, V61)"
scene 150 200 30 125 100
run_plugin
assert_eq "$(trigger_of short full short)" "$(triggers)" "the one repeat"
run_plugin
assert_eq "" "$(triggers)"
run_plugin
assert_eq "" "$(triggers)"
assert_contains "$(cat "$TMPD/stm-compact.widths")" "a short 150"
assert_contains "$(cat "$TMPD/stm-compact.widths")" "c short 125"
done_it

it "a missed trigger heals: one repeat, widths cached only a run after the last trigger (V60, V61, B20)"
fresh
scene 300 200 30 250 100
run_plugin
assert_eq "$(trigger_of short full short)" "$(triggers)" "change"
# The units missed it: still full. The repeat re-sends; nothing cached.
run_plugin
assert_eq "$(trigger_of short full short)" "$(triggers)" "one repeat"
assert_not_contains "$(cat "$TMPD/stm-compact.widths")" "a short"
assert_not_contains "$(cat "$TMPD/stm-compact.widths")" "c short"
scene 150 200 30 125 100
run_plugin
assert_eq "" "$(triggers)" "no second repeat"
assert_not_contains "$(cat "$TMPD/stm-compact.widths")" "a short" "the run after a trigger caches nothing"
run_plugin
assert_eq "" "$(triggers)"
assert_contains "$(cat "$TMPD/stm-compact.widths")" "a short 150"
assert_contains "$(cat "$TMPD/stm-compact.widths")" "c short 125"
done_it

it "displays disagree on a unit's width: not cached, unsettled (V61, B20)"
fresh
printf 'form a full\nform b full\nform c full\nfreq 30\ncalm 5\nhid -\nsent 0\n' >"$TMPD/stm-compact.state"
displays "1 0 2560 1440" "2 -2560 2560 1440" >"$FIX/displays"
item logo left on item "1 20 40" "2 -2540 40"
item stm.a right on item "1 2200 300" "2 -360 250"
item stm.b right on item "1 2000 200" "2 -560 200"
item stm.b.icon right on item "1 1970 30" "2 -590 30"
item stm.c right on item "1 1700 250" "2 -860 250"
item vpn right on item "1 1500 100" "2 -1060 100"
run_plugin OSA_OUT="$(printf '0 2560 1440 -\n-2560 2560 1440 -')"
assert_not_contains "$(cat "$TMPD/stm-compact.widths")" "a full"
assert_contains "$(cat "$TMPD/stm-compact.widths")" "b full 230"
assert_contains "$(cat "$TMPD/stm-compact.state")" "calm 0"
done_it

it "an icon row as wide as full is dropped on read (B20)"
fresh
printf 'a full 300\na icon 300\nb full 230\nb icon 230\n' >"$TMPD/stm-compact.widths"
printf 'form a full\nform b full\nform c full\nfreq 30\ncalm 5\nhid -\nsent 0\n' >"$TMPD/stm-compact.state"
scene 300 200 30 250 100
run_plugin
assert_not_contains "$(cat "$TMPD/stm-compact.widths")" "a icon"
assert_not_contains "$(cat "$TMPD/stm-compact.widths")" "b icon"
# b icon at the guess (24), not 230: still short short + full b fits.
assert_eq "$(trigger_of short full short)" "$(triggers)"
done_it

it "only stm.compact* is ever set or moved (V60)"
assert_eq "" "$(printf '%s\n' "$SB" | awk 'prev == "--set" || prev == "--move" { print } { prev = $0 }' | grep -v '^stm\.compact\(\.row\.[0-9]*\)\{0,1\}$')"
done_it

it "settle: 2 s while widths move, 30 s after two calm runs (V61)"
fresh
scene 150 200 30 125 100
printf 'a full 300\na short 150\nb full 230\nc full 250\nc short 125\n' >"$TMPD/stm-compact.widths"
printf 'form a short\nform b full\nform c short\nfreq 2\ncalm 0\nhid -\nsent 0\n' >"$TMPD/stm-compact.state"
run_plugin
assert_contains "$(cat "$TMPD/stm-compact.state")" "freq 2"
assert_contains "$(cat "$TMPD/stm-compact.state")" "calm 1"
assert_eq "" "$(printf '%s\n' "$SB" | grep update_freq)" "no --set while the rate stays"
run_plugin
assert_contains "$(cat "$TMPD/stm-compact.state")" "freq 30"
assert_contains "$SB" "update_freq=30"
run_plugin
assert_eq 0 "$(sets)" "calm: nothing set"
assert_contains "$SB" "$MOVE_CHEVRON"
assert_eq 1 "$(moves)" "calm: the chevron's move only (V72)"
# A width that moves unsettles it again.
scene 160 200 30 125 100
run_plugin
assert_contains "$(cat "$TMPD/stm-compact.state")" "calm 0"
assert_contains "$SB" "update_freq=2"
done_it

it "stm_expand: persist freq 2 when the fit is unchanged, then two calm runs restore 30 (V61, V70)"
fresh
bar logo stm.a stm.b stm.b.icon stm.c stm.compact vpn >"$FIX/bar"
displays "1 0 2560 1440" >"$FIX/displays"
item logo left on item "1 20 40"
item stm.a right on item "1 2200 300"
item stm.b right on item "1 2000 200"
item stm.b.icon right on item "1 1970 30"
item stm.c right on item "1 1700 250"
item vpn right on item "1 1500 100"
run_plugin OSA_OUT="0 2560 1440 -"
run_plugin OSA_OUT="0 2560 1440 -"
run_plugin OSA_OUT="0 2560 1440 -"
assert_eq "freq 30" "$(grep '^freq ' "$TMPD/stm-compact.state")"
run_plugin SENDER=stm_expand
assert_eq "" "$(triggers)" "no form change of its own"
assert_eq "" "$QUERIES" "stm_expand does not measure"
assert_contains "$SB" "update_freq=2"
assert_contains "$(cat "$TMPD/stm-compact.state")" "freq 2"
assert_contains "$(cat "$TMPD/stm-compact.state")" "calm 0"
run_plugin OSA_OUT="0 2560 1440 -"
assert_contains "$(cat "$TMPD/stm-compact.state")" "freq 2"
assert_eq "" "$(printf '%s\n' "$SB" | grep update_freq)" "rate stays 2"
run_plugin OSA_OUT="0 2560 1440 -"
assert_contains "$SB" "update_freq=30"
done_it

it "stm_expand with no compact units restores update_freq 30 (V61)"
fresh
run_plugin SENDER=stm_expand STM_COMPACT_UNITS=""
assert_contains "$SB" "update_freq=30"
assert_eq "" "$(triggers)"
done_it

it "hysteresis: grow back only with 24 to spare, at a cached width (V59)"
# c short measures 240, full cached 250: one step up costs 10.
fresh
printf 'a full 300\na short 150\nb full 230\nc full 250\n' >"$TMPD/stm-compact.widths"
printf 'form a short\nform b full\nform c short\nfreq 30\ncalm 5\nhid -\n' >"$TMPD/stm-compact.state"
# need = 150 + 230 + 240 + 3 * 8 = 644; room = 741.5 - vpn.
scene 150 200 30 240 87.5 # room 654 = need + 10
run_plugin
assert_eq "" "$(triggers)" "Σ + 10: no step up"
printf 'form a short\nform b full\nform c short\nfreq 30\ncalm 5\nhid -\n' >"$TMPD/stm-compact.state"
scene 150 200 30 240 57.5 # room 684 = need + 40
run_plugin
assert_eq "$(trigger_of short full full)" "$(triggers)" "Σ + 40: c back to full, a stays"
done_it

it "grow skips a wider form never measured, to the next one cached (V59, B21)"
fresh
# a went full -> icon: its short was never drawn, so never measured.
printf 'a full 300\na icon 24\nb full 230\nc full 250\n' >"$TMPD/stm-compact.widths"
printf 'form a icon\nform b full\nform c full\nfreq 30\ncalm 5\nhid -\nsent 0\n' >"$TMPD/stm-compact.state"
scene 24 200 30 250 100
displays "1 0 2560 1440" >"$FIX/displays"
run_plugin OSA_OUT="0 2560 1440 -"
assert_eq "$(trigger_of full full full)" "$(triggers)"
done_it

it "no cached width for the wider form: no step up (V59)"
fresh
printf 'form a short\nform b full\nform c short\nfreq 30\ncalm 5\nhid -\n' >"$TMPD/stm-compact.state"
scene 150 200 30 125 0 # plenty of room
run_plugin
assert_eq "" "$(triggers)"
done_it

it "other right items count against the room (V58 foreign)"
fresh
scene 300 200 30 250 300
run_plugin
assert_eq "$(trigger_of short icon short)" "$(triggers)"
done_it

it "hidden: chevron shown, a row per hidden unit, moved beside the last unit (V58, V63, V65)"
fresh
scene 300 200 30 250 600
run_plugin
assert_eq "$(trigger_of icon icon hidden)" "$(triggers)"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact drawing=on update_freq=2 --set stm.compact.row.0 label=c drawing=on --set stm.compact.row.1 drawing=off)"
# vpn sits between stm.c and the chevron: move it after stm.c.
bar logo stm.a stm.b stm.b.icon stm.c vpn stm.compact >"$FIX/bar"
fresh
run_plugin
assert_contains "$SB" "$(printf '%s\n' --move stm.compact after stm.c --)"
assert_contains "$(cat "$TMPD/stm-compact.state")" "hid c"
done_it

it "chevron already beside the last unit: moved all the same, which stacks the bar again (V63, V72, B22)"
fresh
scene 300 200 30 250 600
run_plugin
assert_contains "$SB" "$MOVE_CHEVRON"
assert_eq 1 "$(moves)"
done_it

it "pin never leaves full (V58)"
fresh
scene 300 200 30 250 600
run_plugin STM_COMPACT_UNITS="a:pin:full short icon,b:normal:full icon,c:low:full short"
# b hides too: a at full alone leaves no room for b's icon.
assert_eq "$(trigger_of full hidden hidden)" "$(triggers)"
done_it

it "no notch, 2560 wide: room from the left items, everything full, nothing sent (V58)"
fresh
scene 300 200 30 250 100
displays "1 0 2560 1440" >"$FIX/displays"
run_plugin OSA_OUT="0 2560 1440 -"
assert_eq "" "$(triggers)"
done_it

it "rects are global: a display not at x 0 measures its left items from its own edge (V58, B19)"
fresh
scene 300 200 30 250 100
# A 1478 external left of the main one, no notch: left items end at local 900.
displays "1 0 2560 1440" "3 -1478 1478 900" >"$FIX/displays"
item logo left on item "3 -1458 878"
item stm.a right on item "3 -500 300"
item stm.b right on item "3 -720 200"
item stm.b.icon right on item "3 -750 30"
item stm.c right on item "3 -1010 250"
item vpn right on item "3 -1110 100"
# room = 1478 - 22 - (900 + 8) - 100 = 448
run_plugin OSA_OUT="$(printf '0 2560 1440 -\n-1478 1478 900 -')"
assert_eq "$(trigger_of short icon short)" "$(triggers)"
done_it

it "two displays: the tightest wins (V58)"
fresh
scene 300 200 30 250 100
displays "1 0 2560 1440" "2 -1728 1728 1117" >"$FIX/displays"
# the same items on both displays, at the same widths
item stm.a right on item "1 2200 300" "2 -328 300"
item stm.b right on item "1 2000 200" "2 -528 200"
item stm.b.icon right on item "1 1970 30" "2 -558 30"
item stm.c right on item "1 1700 250" "2 -828 250"
item vpn right on item "1 1500 100" "2 -1028 100"
run_plugin OSA_OUT="$(printf '0 2560 1440 -\n-1728 1728 1117 -771.5')"
assert_eq "$(trigger_of short full short)" "$(triggers)"
done_it

it "a display the bar left keeps -9999 rects: not counted, the wide one decides (V73, B23)"
fresh
displays "1 0 2560 1440" "2 -1728 1728 1117" >"$FIX/displays"
# bar back on main after display=all: SketchyBar keeps a 1-wide rect at
# -9999 for the built-in in every item.
item logo left on item "1 20 40" "2 -9999 1"
item stm.a right on item "1 2200 300" "2 -9999 1"
item stm.b right on item "1 2000 200" "2 -9999 1"
item stm.b.icon right on item "1 1970 30" "2 -9999 1"
item stm.c right on item "1 1700 250" "2 -9999 1"
item vpn right on item "1 1500 100" "2 -9999 1"
run_plugin OSA_OUT="$(printf '0 2560 1440 -\n-1728 1728 1117 -771.5')"
assert_eq "" "$(triggers)"
# settled: the widths are cached, not taken for a unit mid-redraw
run_plugin OSA_OUT="$(printf '0 2560 1440 -\n-1728 1728 1117 -771.5')"
run_plugin OSA_OUT="$(printf '0 2560 1440 -\n-1728 1728 1117 -771.5')"
assert_eq "freq 30" "$(grep '^freq ' "$TMPD/stm-compact.state")"
done_it

it "lid closed: the built-in is gone from displays and rects, external decides (V58)"
fresh
displays "1 0 2560 1440" >"$FIX/displays"
item stm.a right on item "1 2200 300"
item stm.b right on item "1 2000 200"
item stm.b.icon right on item "1 1970 30"
item stm.c right on item "1 1700 250"
item vpn right on item "1 1500 100"
run_plugin OSA_OUT="0 2560 1440 -"
assert_eq "" "$(triggers)"
done_it

it "JXA fails or answers junk: no notch, left items rule (V62)"
fresh
scene 300 200 30 250 100
run_plugin OSA_FAIL=1
assert_eq "" "$(triggers)"
fresh
run_plugin OSA_OUT="$(printf '0 1728 1117 abc\nnotch\n0 1728 1117 956.5 9')"
assert_eq "" "$(triggers)"
done_it

it "empty or bad query: nothing sent, nothing written (V62)"
for b in "" "garbage" "{"; do
  fresh
  scene 300 200 30 250 100
  printf '%s' "$b" >"$FIX/bar"
  run_plugin
  assert_eq "" "$SB" "bar [$b]: nothing sent"
  assert_file_absent "$TMPD/stm-compact.state"
done
fresh
scene 300 200 30 250 100
: >"$FIX/displays"
run_plugin
assert_eq "" "$SB" "no displays: nothing sent"
done_it

it "cache rows checked on read: unknown unit or form, out of range, junk dropped (I.cmp)"
fresh
printf 'zz full 10\na tiny 10\na full 99999\na full 0\nb full -3\nb full abc\nc full 12 x\nc\n\na short 77\n' >"$TMPD/stm-compact.widths"
scene 300 200 30 250 100
run_plugin
assert_eq "a full 300
a short 77
b full 230
c full 250" "$(cat "$TMPD/stm-compact.widths")"
# a short is 77 (cached), not 150 (half of full): still short is enough.
assert_eq "$(trigger_of short full short)" "$(triggers)"
done_it

it "state rows checked on read; a bad form is full (I.cmp)"
fresh
printf 'form a bogus\nform b short\nform zz icon\nfreq 7\ncalm x\nhid a;b\n' >"$TMPD/stm-compact.state"
scene 300 200 30 250 100
run_plugin
assert_eq "$(trigger_of short full short)" "$(triggers)"
done_it

it "forced (bar reload): units are full again, trigger + chevron sent, no width cached (V60, V61)"
fresh
scene 300 200 30 250 100
run_plugin
scene 150 200 30 125 100
run_plugin
before=$(cat "$TMPD/stm-compact.widths")
# After a reload every unit is full again: the bar measures full widths.
scene 300 200 30 250 100
run_plugin SENDER=forced
assert_eq "$(trigger_of short full short)" "$(triggers)"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact drawing=off popup.drawing=off update_freq=2)"
assert_eq "$before" "$(cat "$TMPD/stm-compact.widths")"
done_it

it "units checked again in the plugin; none valid: no query at all (I.cmp)"
fresh
run_plugin STM_COMPACT_UNITS="Bad:high:full,x:urgent:full,y:low:short,compact:low:full,z:low:full icon short"
assert_eq "" "$QUERIES"
assert_eq "" "$SB"
done_it

it "a unit with no right item (not added, or centred) is left out (V58)"
fresh
scene 300 200 30 250 100
run_plugin STM_COMPACT_UNITS="$UNITS,d:low:full icon"
assert_contains "$(triggers)" "STM_FORM_D=full"
assert_eq "$(trigger_of short full short | sed '$d')" "$(triggers | grep -v STM_FORM_D | sed '$d')"
done_it

it "a unit drawing nothing of its own (not playing) is left as it is (V58)"
fresh
scene 300 200 30 250 100
scene 300 200 30 250 250
item stm.c right off item
run_plugin
# c takes no room and keeps its form: a to short is enough.
assert_eq "$(trigger_of short full full)" "$(triggers)"
done_it

# --- page mode (#31) -------------------------------------------------------
# Units stay full; the bar shows the window of them that fits, from the
# rightmost leftward, and the rest are hidden. Cost of a unit = its cached
# full width + 8; the arrows take 2 * 24 + 8 = 56 while a unit is out.

# page_seed [<cache row>...] — a settled bar with every unit full and those
# widths cached (default: a 300, b 230, c 250, as `scene 300 200 30 250`).
page_seed() {
  fresh
  [ "$#" -gt 0 ] || set -- "a full 300" "b full 230" "c full 250"
  printf '%s\n' "$@" >"$TMPD/stm-compact.widths"
  printf 'form a full\nform b full\nform c full\nfreq 30\ncalm 5\nhid -\nsent 0\n' >"$TMPD/stm-compact.state"
}
WHITE=0xffffffff
GREY=0xff7f8490
page() {
  run_plugin STM_CMP_MODE=page STM_WHITE="$WHITE" STM_GREY="$GREY" "$@"
}

it "page, 1728 notch: the window that fits stays full, the rest hidden (V66)"
page_seed
scene 300 200 30 250 100 # room 641.5: all three need 804; with arrows 585.5
page
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
page_seed
scene 300 200 30 250 300 # room 441.5, with arrows 385.5: a 308, a + b 546
page
assert_eq "$(trigger_of full hidden hidden)" "$(triggers)"
done_it

it "page never sends short or icon, also from forms shrink left behind (V66)"
assert_not_contains "$SB" "=short"
assert_not_contains "$SB" "=icon"
page_seed
printf 'form a short\nform b icon\nform c short\nfreq 30\ncalm 5\nhid -\nsent 0\n' >"$TMPD/stm-compact.state"
scene 150 200 30 125 300
page
assert_eq "$(trigger_of full hidden hidden)" "$(triggers)"
done_it

it "page, no notch, 2560 wide: every unit fits, all full, no arrows (V66)"
page_seed
scene 300 200 30 250 100
displays "1 0 2560 1440" >"$FIX/displays"
page OSA_OUT="0 2560 1440 -"
assert_eq "" "$(triggers)"
assert_not_contains "$SB" "drawing=on"
# Units shrink left short go back to full.
page_seed
printf 'form a short\nform b full\nform c short\nfreq 30\ncalm 5\nhid -\nsent 0\n' >"$TMPD/stm-compact.state"
scene 150 200 30 125 100
displays "1 0 2560 1440" >"$FIX/displays"
page OSA_OUT="0 2560 1440 -"
assert_eq "$(trigger_of full full full)" "$(triggers)"
assert_not_contains "$SB" "drawing=on"
done_it

it "page: pin is always full, its width off the room first (V66)"
page_seed
scene 300 200 30 250 300
# room 441.5 - a 308 = 133.5: b and c page; b is in though wider than that.
page STM_COMPACT_UNITS="a:pin:full short icon,b:normal:full icon,c:low:full short"
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
done_it

it "page: a unit wider than the room is still shown, the window is never empty (V66)"
page_seed
scene 300 200 30 250 600 # room 141.5
page
assert_eq "$(trigger_of full hidden hidden)" "$(triggers)"
done_it

it "page: a unit that draws nothing costs nothing, not even its gap (V66)"
page_seed "a full 300" "c full 250"
scene 300 200 30 250 170 # room 571.5: a + c need 566
item stm.b right off item
item stm.b.icon right off item
page
assert_eq "" "$(triggers)"
assert_not_contains "$SB" "drawing=on"
done_it

it "page: a width not cached yet costs nothing; fitted once it is (V66, V61)"
page_seed "a full 300" "c full 250"
scene 300 200 30 250 170 # room 571.5; b is drawn at 230, not cached
page
assert_eq "" "$(triggers)" "b uncached: 566 fits"
assert_contains "$(cat "$TMPD/stm-compact.widths")" "b full 230"
# Now a + b + c need 804; with arrows 515.5 holds a alone (a + b 546).
page
assert_eq "$(trigger_of full hidden hidden)" "$(triggers)"
done_it

it "page: same widths + room + offset: the same forms, run twice (V66 determinism)"
page_seed
scene 300 200 30 250 100
page
one=$(triggers)
page_seed
page
assert_eq "$one" "$(triggers)"
assert_eq "$(trigger_of full full hidden)" "$one"
done_it

it "mode shrink, unset or not a mode: step 1f argv; page + budget rows ignored (V69, V68)"
for mode in shrink "" bogus PAGE; do
  page_seed
  printf 'page 3\nbudget 500\n' >>"$TMPD/stm-compact.state"
  scene 300 200 30 250 100
  run_plugin STM_CMP_MODE="$mode"
  assert_eq "$(trigger_of short full short)" "$(triggers)" "mode [$mode]"
done
done_it

# page_bar <right item>... — the scene's bar with those items after stm.c.
page_bar() {
  bar logo stm.a stm.b stm.b.icon stm.c "$@" stm.a.row.0 >"$FIX/bar"
}

it "page: arrows at the right end of the bar, prev left of next; chevron after the last unit; own names only (V63, V71, I.pg)"
page_seed
scene 300 200 30 250 100
page_bar vpn stm.compact stm.compact.row.0 stm.compact.next stm.compact.prev
page
assert_contains "$SB" "$MOVE_PAGE"
assert_eq 3 "$(moves)"
# prev before next: the arrows would read › ‹.
page_seed
page_bar stm.compact stm.compact.prev stm.compact.next vpn
page
assert_contains "$SB" "$MOVE_PAGE"
# a foreign item between the arrows
page_seed
page_bar stm.compact stm.compact.next vpn stm.compact.prev
page
assert_contains "$SB" "$MOVE_PAGE"
assert_eq 3 "$(moves)"
assert_not_contains "$SB" "$(printf '%s\n' --move vpn)"
done_it

it "page: nothing changed: the same moves again; shrink never moves the arrows (V72, V69)"
page_seed
scene 300 200 30 250 100
page_bar stm.compact stm.compact.row.0 stm.compact.next stm.compact.prev vpn
page
page
page
assert_eq 0 "$(sets)"
assert_contains "$SB" "$MOVE_PAGE"
assert_eq 3 "$(moves)"
# shrink: the arrows are not its items (a bar still holding them from page).
page_seed
page_bar stm.compact stm.compact.prev stm.compact.next vpn
run_plugin
assert_eq "$MOVE_CHEVRON" "$(printf '%s\n' "$SB" | grep -A 3 '^--move$')"
page_seed
page_bar vpn stm.compact stm.compact.next stm.compact.prev
run_plugin
assert_eq "$MOVE_CHEVRON" "$(printf '%s\n' "$SB" | grep -A 3 '^--move$')"
done_it

# --- page mode: offset, arrows, clicks (#31) ---------------------------------
# Default widths: a 308, b 238, c 258 with their gaps, a rightmost.

ST="$TMPD/stm-compact.state"
# page_scene <vpn> — the scene with the arrows in place (no --move).
page_scene() {
  scene 300 200 30 250 "$1"
  page_bar stm.compact stm.compact.row.0 stm.compact.next stm.compact.prev vpn
}
# page_state <a> <b> <c> [<row>...] — those forms last sent, then those rows.
page_state() {
  printf 'form a %s\nform b %s\nform c %s\nfreq 30\ncalm 5\nhid -\nsent 0\n' "$1" "$2" "$3" >"$ST"
  shift 3
  [ "$#" -eq 0 ] || printf '%s\n' "$@" >>"$ST"
}
# click prev|next [VAR=value...] — a click on that arrow.
click() {
  local a="$1"
  shift
  page STM_CMP_ACTION="$a" SENDER=mouse.clicked "$@"
}
# arrows <prev colour> <next colour> — the argv that draws both arrows.
arrows() {
  printf '%s\n' --set stm.compact.prev drawing=on "icon.color=$1" --set stm.compact.next drawing=on "icon.color=$2"
}

it "page: a full run writes the offset and the room; arrows drawn, next grey at offset 0; never the chevron (V67, V68, I.pg)"
page_seed
page_scene 100 # room 641, with arrows 585: a + b 546
page
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
assert_eq "form a full
form b full
form c hidden
freq 2
calm 0
hid -
sent 2
page 0
budget 641" "$(cat "$ST")"
assert_contains "$SB" "$(arrows "$WHITE" "$GREY")"
assert_not_contains "$SB" "$(printf '%s\n' stm.compact drawing=on)"
done_it

it "page click prev: the window slides one unit left; no osascript, no query; one trigger, one batch, one state write (V67, V68)"
click prev
assert_eq "" "$QUERIES"
assert_eq "$(trigger_of hidden full full)" "$(triggers)"
assert_contains "$SB" "$(arrows "$GREY" "$WHITE")"
assert_eq 2 "$(printf '%s\n' "$SB" | grep -c '^--$')"
assert_eq "form a hidden
form b full
form c full
freq 2
calm 0
hid -
sent 2
page 1
budget 641" "$(cat "$ST")"
assert_eq "stm-compact.state
stm-compact.widths" "$(ls "$TMPD")"
done_it

it "page click on the arrow at its end: no trigger, no set, no state write, prev moved beside next; the other way steps back (V67, V71, V72)"
before=$(cksum <"$ST")
click prev
assert_eq "$MOVE_CLICK" "$(printf '%s\n' "$SB" | grep -A 3 '^--move$')"
assert_eq 0 "$(sets)"
assert_eq "" "$QUERIES"
assert_eq "$before" "$(cksum <"$ST")"
click next
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
assert_contains "$SB" "$(arrows "$WHITE" "$GREY")"
assert_contains "$(cat "$ST")" "page 0"
# A step sends the arrows nowhere new: prev beside next, as they are.
assert_eq "$MOVE_CLICK" "$(printf '%s\n' "$SB" | grep -A 3 '^--move$')"
before=$(cksum <"$ST")
click next
assert_eq 0 "$(sets)"
assert_eq 1 "$(moves)"
assert_eq "$before" "$(cksum <"$ST")"
done_it

it "page: an offset past the last window is clamped to it; a bad page row is 0 (V67, I.pg)"
page_seed
page_state full full hidden "page 9"
page_scene 100
page
assert_eq "$(trigger_of hidden full full)" "$(triggers)"
assert_contains "$(cat "$ST")" "page 1"
for row in "page 64" "page -1" "page x" "page 1 2" "page 1.5"; do
  page_seed
  page_state full full hidden "$row"
  page
  assert_eq "" "$(triggers)" "[$row]"
  assert_contains "$(cat "$ST")" "page 0" "[$row]"
done
done_it

it "page click with no budget row, a bad one or no cached width: a full run with the click applied (V68)"
for row in "" "budget 10001" "budget x" "budget -5" "budget 6 4"; do
  page_seed
  page_state full full hidden "page 0"
  [ -z "$row" ] || printf '%s\n' "$row" >>"$ST"
  page_scene 100
  click prev
  assert_contains "$QUERIES" "osascript -l JavaScript" "[$row]"
  assert_eq "$(trigger_of hidden full full)" "$(triggers)" "[$row]"
  assert_contains "$(cat "$ST")" "page 1" "[$row]"
  assert_contains "$(cat "$ST")" "budget 641" "[$row]"
done
page_seed
: >"$TMPD/stm-compact.widths"
page_state full full hidden "page 0" "budget 641"
click prev
assert_contains "$QUERIES" "osascript -l JavaScript"
assert_contains "$(cat "$TMPD/stm-compact.widths")" "a full 300"
done_it

it "page: an action outside prev|next is a plain run; shrink ignores a click (V68)"
page_seed
page_state full full hidden "page 0" "budget 641"
page_scene 100
page STM_CMP_ACTION=bogus SENDER=mouse.clicked
assert_contains "$QUERIES" "osascript -l JavaScript"
assert_eq "" "$(triggers)"
assert_contains "$(cat "$ST")" "page 0"
page_seed
page_state full full full "page 0" "budget 641"
scene 300 200 30 250 100
run_plugin STM_CMP_ACTION=prev SENDER=mouse.clicked
assert_contains "$QUERIES" "osascript -l JavaScript"
assert_eq "$(trigger_of short full short)" "$(triggers)"
assert_not_contains "$(cat "$ST")" "page"
assert_not_contains "$(cat "$ST")" "budget"
done_it

it "page click steps on past a unit that costs nothing; next is grey once only such units are right of the window (V67)"
page_seed "b full 230" "c full 250"
page_scene 435 # room 306, with arrows 250: one of b, c at a time
item stm.a right off item
page
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
assert_contains "$SB" "$(arrows "$WHITE" "$GREY")"
# prev: past a (dropping it shows no change), then past b.
click prev
assert_eq "$(trigger_of hidden hidden full)" "$(triggers)"
assert_contains "$(cat "$ST")" "page 2"
assert_contains "$SB" "$(arrows "$GREY" "$WHITE")"
click next
assert_eq "$(trigger_of hidden full hidden)" "$(triggers)"
assert_contains "$(cat "$ST")" "page 1"
assert_contains "$SB" "$(arrows "$WHITE" "$GREY")"
before=$(cksum <"$ST")
click next
assert_eq 0 "$(sets)"
assert_eq "$before" "$(cksum <"$ST")"
done_it

it "page: a unit that stops drawing loses its cached width, so a click run counts nothing for it (V66, V67)"
page_seed
scene 300 200 30 250 170 # room 571: a + c need 566
item stm.b right off item
item stm.b.icon right off item
page
assert_eq "" "$(triggers)"
assert_eq "a full 300
c full 250" "$(cat "$TMPD/stm-compact.widths")"
done_it

it "page click: pin stays full, its width off the room on the click run too (V66, V68)"
PIN="a:pin:full short icon,b:normal:full icon,c:low:full short"
page_seed
page_scene 300 # room 441 - a 308 = 133, with arrows 77: b or c
page STM_COMPACT_UNITS="$PIN"
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
click prev STM_COMPACT_UNITS="$PIN"
assert_eq "" "$QUERIES"
assert_eq "$(trigger_of full hidden full)" "$(triggers)"
click next STM_COMPACT_UNITS="$PIN"
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
done_it

it "page: the window grows only with 24 to spare and shrinks at once (V69, V59)"
page_seed
page_state full hidden hidden "page 0"
scene 300 200 30 250 130 # with arrows 555: a + b 546, 9 to spare
page
assert_eq "" "$(triggers)"
page_seed
page_state full hidden hidden "page 0"
scene 300 200 30 250 110 # with arrows 575: 29 to spare
page
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
page_seed
page_state full full hidden "page 0"
scene 300 200 30 250 160 # with arrows 525
page
assert_eq "$(trigger_of full hidden hidden)" "$(triggers)"
# The arrows go only when every unit fits with 24 to spare (all need 704).
page_seed "a full 300" "b full 230" "c full 150"
page_state full full hidden "page 0"
scene 300 200 30 150 30 # room 711
page
assert_eq "" "$(triggers)"
page_seed "a full 300" "b full 230" "c full 150"
page_state full full hidden "page 0"
scene 300 200 30 150 10 # room 731
page
assert_eq "$(trigger_of full full full)" "$(triggers)"
done_it

it "page: a display change and a reload keep the offset; a reload sets the arrows again, chevron off (V69, V67)"
page_seed
page_state hidden full full "page 1" "budget 641"
page_scene 100
page SENDER=display_change
assert_eq "" "$(triggers)"
assert_contains "$(cat "$ST")" "page 1"
page SENDER=forced
assert_eq "$(trigger_of hidden full full)" "$(triggers)"
assert_contains "$(cat "$ST")" "page 1"
assert_contains "$SB" "$(arrows "$GREY" "$WHITE")"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact drawing=off popup.drawing=off)"
done_it

it "page: a change is sent once more on the next run and the forms held till a run sent nothing (V60, V69)"
page_seed
page_state full full hidden "page 0" "budget 641"
page_scene 100
click prev
assert_eq "$(trigger_of hidden full full)" "$(triggers)"
page_scene 600 # the room shrank to 141: held
page
assert_eq "$(trigger_of hidden full full)" "$(triggers)" "the one repeat"
page
assert_eq "" "$(triggers)" "held"
page
assert_eq "$(trigger_of hidden full hidden)" "$(triggers)" "fitted again, offset kept"
assert_contains "$(cat "$ST")" "page 1"
done_it

it "page, empty or bad query: nothing sent, state and offset as they were (V62)"
page_seed
page_state hidden full full "page 1" "budget 641"
page_scene 100
before=$(cksum <"$ST")
printf '{' >"$FIX/bar"
page
assert_eq "" "$SB"
assert_eq "$before" "$(cksum <"$ST")"
done_it

# --- groups mode (#35) ------------------------------------------------------
# The bar shows one group per display: a member is shown on the displays whose
# group contains it (`--set <item> display=<adid>,...`), hidden from the rest
# (`drawing=off`). The pills select the group; the display is the slot in the
# pill's name, because a click event carries no display id. No fit math here.

GRP="work:stm.a,stm.b;media:stm.c"
BG1=0xff1e1e2e
# The pill chain starts before the first bar item that is not compact's own or
# a popup row (logo in gbar), the all pill last: the right end of the bar.
MOVE_GROUPS=$(printf '%s\n' --move stm.compact.work.1 before logo --move stm.compact.media.1 after stm.compact.work.1 --move stm.compact.toggle after stm.compact.media.1 --)
# gbar — the bar for the groups scenes: a pill and a popup row after vpn, as
# the live bar has them once the pills moved.
gbar() { bar logo stm.a stm.b stm.c stm.compact vpn stm.compact.work.1 stm.compact.toggle stm.a.row.0 >"$FIX/bar"; }

# groups [VAR=value...] — one plugin run in groups mode.
groups() {
  run_plugin STM_COMPACT_UNITS= STM_CMP_MODE=groups STM_COMPACT_GROUPS="$GRP" \
    STM_WHITE="$WHITE" STM_GREY="$GREY" STM_BG1="$BG1" "$@"
}

# gpill <slot> <group> <white|grey|off> — the argv that draws one pill.
gpill() {
  local n="stm.compact.$2.$1"
  case "$3" in
    off) printf '%s\n' --set "$n" drawing=off ;;
    white) printf '%s\n' --set "$n" drawing=on "label=$2" "label.color=$WHITE" "background.drawing=on" "background.color=$BG1" "display=$1" ;;
    grey) printf '%s\n' --set "$n" drawing=on "label=$2" "label.color=$GREY" "background.drawing=off" "display=$1" ;;
  esac
}
# gclick <slot> <group> [VAR=value...] — a click on that pill.
gclick() {
  local slot="$1" g="$2"
  shift 2
  groups STM_CMP_ACTION="select:$g:$slot" SENDER=mouse.clicked "$@"
}
# gstate <row>... — the state file, after the groups rows this mode owns.
gstate() {
  printf '%s\n' "$@" >"$ST"
}

# --- groups with bundled units: forms carry the hide, sub-items follow the mask
# Codex review on #36: a hidden battery came back on its next update, and a
# split item's icon stayed outside its group.

# ugroups [VAR=value...] — groups mode where stm.a, stm.b and stm.c are bundled.
ugroups() { groups STM_COMPACT_UNITS="$UNITS" "$@"; }
ubar() {
  fresh
  displays "$@" >"$FIX/displays"
  rm -f "$FIX"/item.*
  bar logo stm.a stm.b stm.b.icon stm.c stm.compact stm.a.row.0 stm.bx >"$FIX/bar"
}

it "groups: a bundled member is hidden by its form, not by drawing=off"
ubar "1 0 1728 1117"
ugroups
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
assert_not_contains "$SB" "$(printf '%s\n' --set stm.c drawing=off)"
assert_contains "$(cat "$ST")" "form c hidden"
done_it

it "groups: a bundled member's sub-item follows its mask; popup rows and lookalikes do not"
assert_contains "$SB" "$(printf '%s\n' --set stm.b.icon display=1)"
assert_not_contains "$SB" "stm.a.row.0"
assert_not_contains "$SB" "$(printf '%s\n' --set stm.bx)"
assert_contains "$QUERIES" "query --query bar"
done_it

it "groups: the same scene twice sends no trigger and no set, so a member's own updates decide nothing"
ugroups
assert_eq "" "$(triggers)"
assert_eq 0 "$(sets)"
done_it

it "groups: a reload sends the forms again, because reloaded items start full"
ugroups SENDER=forced
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
done_it

it "groups: a pill click swaps the forms and masks the sub-item without asking the bar"
gclick 1 media STM_COMPACT_UNITS="$UNITS"
assert_eq "$(trigger_of hidden hidden full)" "$(triggers)"
assert_contains "$SB" "$(printf '%s\n' --set stm.c display=1)"
assert_eq "" "$QUERIES"
gclick 1 work STM_COMPACT_UNITS="$UNITS"
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
assert_contains "$SB" "$(printf '%s\n' --set stm.b.icon display=1)"
assert_eq "" "$QUERIES"
done_it

it "groups: two displays on different groups give the sub-item only its group's display"
ubar "1 0 1728 1117" "2 1728 2560 1440"
ugroups
gclick 1 media STM_COMPACT_UNITS="$UNITS"
assert_eq "$(trigger_of full full full)" "$(triggers)"
assert_contains "$SB" "$(printf '%s\n' --set stm.b.icon display=2)"
assert_contains "$SB" "$(printf '%s\n' --set stm.c display=1)"
done_it

it "groups: a listed sub-item of a listed member is one member, not two"
ubar "1 0 1728 1117"
ugroups STM_COMPACT_GROUPS='work:stm.a,stm.b,stm.b.icon;media:stm.c'
assert_eq 1 "$(printf '%s\n' "$SB" | grep -c '^stm\.b\.icon$')"
gclick 1 media STM_COMPACT_UNITS="$UNITS" STM_COMPACT_GROUPS='work:stm.a,stm.b,stm.b.icon;media:stm.c'
assert_not_contains "$SB" "$(printf '%s\n' --set stm.b.icon drawing=off)"
done_it

it "groups: your own item in the same group keeps the direct hide"
ubar "1 0 1728 1117"
ugroups STM_COMPACT_GROUPS='work:stm.a;media:stm.c,front_app'
assert_contains "$SB" "$(printf '%s\n' --set front_app drawing=off)"
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
done_it

it "leaving groups: the reload shows a hidden unit again, and the sub-item gets every display back"
ubar "1 0 1728 1117"
ugroups
gclick 1 media STM_COMPACT_UNITS="$UNITS"
scene 100 100 30 100 10
run_plugin SENDER=forced
assert_contains "$SB" "$(printf '%s\n' --set stm.b.icon display=1)"
assert_not_contains "$(triggers)" "=hidden"
assert_not_contains "$(cat "$ST")" "memb "
done_it

it "groups: the real battery plugin stays hidden through its updates (Codex review on #36)"
ubar "1 0 1728 1117"
ugroups STM_COMPACT_UNITS="battery:high:full icon,a:high:full" STM_COMPACT_GROUPS='work:stm.a;power:stm.battery'
form=$(printf '%s\n' "$SB" | sed -n 's/^STM_FORM_BATTERY=//p')
assert_eq hidden "$form"
cat >"$SANDBOX/pmset" <<'EOF'
#!/bin/sh
printf ' -InternalBattery-0 (id=1)\t80%%; discharging\n'
EOF
chmod 755 "$SANDBOX/pmset"
rm -f "$SB_LOG"
env -i HOME="$HOME" PATH="$SANDBOX/bin:/bin:/usr/bin" SB_LOG="$SB_LOG" FIX="$FIX" NAME=stm.battery \
  SENDER=routine STM_FORM="$form" STM_PMSET="$SANDBOX/pmset" \
  /bin/sh "$(dirname "$PLUGIN")/../battery/plugin.sh" >/dev/null 2>&1
assert_contains "$(cat "$SB_LOG")" "$(printf '%s\n' --set stm.battery drawing=off)"
assert_not_contains "$(cat "$SB_LOG")" "drawing=on"
done_it

it "groups work with only user items and no compact units"
fresh
displays "1 0 1728 1117" >"$FIX/displays"
groups STM_COMPACT_UNITS= STM_COMPACT_GROUPS='work:front_app;media:volume'
assert_contains "$SB" "$(printf '%s\n' --set front_app display=1)"
assert_contains "$SB" "$(printf '%s\n' --set volume drawing=off)"
assert_contains "$SB" "$(gpill 1 work white)"
fresh
done_it

it "groups, one display: first group shown, other group hidden, pills drawn (I.grp, #35)"
displays "1 0 1728 1117" >"$FIX/displays"
gbar
groups
assert_contains "$SB" "$(printf '%s\n' --set stm.a display=1)"
assert_contains "$SB" "$(printf '%s\n' --set stm.b display=1)"
assert_contains "$SB" "$(printf '%s\n' --set stm.c drawing=off)"
assert_contains "$SB" "$(gpill 1 work white)"
assert_contains "$SB" "$(gpill 1 media grey)"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact.toggle drawing=on label=all "label.color=$GREY" background.drawing=off)"
assert_contains "$SB" "$MOVE_GROUPS"
done_it

it "groups: three queries (displays, its own item for the bar's displays, the bar), no osascript (I.grp, #35)"
assert_eq "query --query displays
query --query stm.compact
query --query bar" "$QUERIES"
assert_eq 0 "$(printf '%s\n' "$SB" | grep -c -E '^--trigger$')" "no trigger: the masks are the message"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact update_freq=30)" "nothing to wait for: the first bar item is the anchor"
assert_eq "freq 30
head logo
tog 0
hid -
disp 1
group 1 work
memb stm.a
memb stm.b
memb stm.c
mask stm.a 1
mask stm.b 1
off stm.c
pill 1 work 1
pill 1 media 0" "$(cat "$ST")"
done_it

it "groups: the same scene twice sends the pill moves and nothing else, which stacks the bar again (V72, B27)"
groups
assert_eq "$MOVE_GROUPS" "$SB"
assert_eq "query --query displays
query --query stm.compact
query --query bar" "$QUERIES"
done_it

it "groups: a click on the pill already selected stacks the bar again, without asking it (V72, V68, B27)"
gclick 1 work
assert_eq "$MOVE_GROUPS" "$SB"
assert_eq "" "$QUERIES"
done_it

it "groups: reload reapplies member visibility even when selection is unchanged"
groups SENDER=forced
assert_contains "$SB" "$(printf '%s\n' --set stm.a display=1)"
assert_contains "$SB" "$(printf '%s\n' --set stm.b display=1)"
assert_contains "$SB" "$(printf '%s\n' --set stm.c drawing=off)"
done_it

it "groups: a pill click selects that group on that display, without asking the bar (I.grp, #35)"
gclick 1 media
assert_eq "" "$QUERIES"
assert_contains "$SB" "$(gpill 1 media white)"
assert_contains "$SB" "$(gpill 1 work grey)"
assert_contains "$SB" "$(printf '%s\n' --set stm.c display=1 drawing=on)"
assert_contains "$SB" "$(printf '%s\n' --set stm.a drawing=off)"
assert_contains "$SB" "$(printf '%s\n' --set stm.b drawing=off)"
assert_contains "$(cat "$ST")" "group 1 media"
assert_contains "$(cat "$ST")" "off stm.a"
assert_contains "$(cat "$ST")" "mask stm.c 1"
done_it

it "groups: a display the bar is not on gets no pill and no group (bar display=main, #35)"
fresh
displays "1 0 2560 1707" "2 -1728 1728 1117" >"$FIX/displays"
# SketchyBar lists a bar item's bounding_rects only for the bar's displays,
# hidden items too (2.24, probed with display=main/all/1/2).
item stm.compact right off item "1 -9999 1"
gstate "freq 30" "hid -" "disp 1" "disp 2" "group 1 work" "group 2 media" \
  "memb stm.a" "memb stm.b" "memb stm.c" "mask stm.a 1" "mask stm.b 1" "mask stm.c 2" \
  "pill 1 work 1" "pill 1 media 0" "pill 2 work 0" "pill 2 media 1"
groups
assert_contains "$(cat "$SB_LOG.queries")" "query --query stm.compact"
assert_contains "$SB" "$(printf '%s\n' --set stm.c drawing=off)" "media is not chosen on the bar's display"
assert_not_contains "$SB" "display=2" "nothing is sent to display 2"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact.work.2 drawing=off)" "the slot-2 pills go off"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact.media.2 drawing=off)"
assert_not_contains "$(cat "$ST")" "disp 2"
assert_not_contains "$(cat "$ST")" "group 2 "
rm -f "$FIX/item.stm.compact"
fresh
done_it

it "groups: the bar on every display keeps a pill and a group per display (#35)"
fresh
displays "1 0 2560 1707" "2 -1728 1728 1117" >"$FIX/displays"
item stm.compact right off item "1 -9999 1" "2 -9999 1"
groups
assert_contains "$SB" "$(gpill 1 work white)"
assert_contains "$SB" "$(gpill 2 work white)"
assert_contains "$(cat "$ST")" "disp 2"
rm -f "$FIX/item.stm.compact"
fresh
done_it

it "groups, two displays: each keeps its own group; a member is on the displays that chose it (I.grp, #35)"
displays "1 0 1728 1117" "2 -1728 1728 1117" >"$FIX/displays"
gstate "freq 30" "hid -" "disp 1" "disp 2" "group 1 work" "group 2 media" \
  "memb stm.a" "memb stm.b" "memb stm.c" "mask stm.a 1" "mask stm.b 1" "off stm.c" \
  "pill 1 work 1" "pill 1 media 0" "pill 2 work 0"
groups
assert_contains "$SB" "$(printf '%s\n' --set stm.c display=2 drawing=on)"
assert_contains "$SB" "$(gpill 2 media white)" "display 2 pill must be restricted to display 2"
assert_contains "$(cat "$ST")" "disp 2"
assert_contains "$(cat "$ST")" "group 2 media"
assert_contains "$(cat "$ST")" "pill 2 media 1"
assert_eq 0 "$(printf '%s\n' "$SB" | grep -c -E '^--set stm\.a$')" "a already on display 1"
done_it

it "groups: a display with no valid choice gets the first group in file order (I.grp, #35)"
displays "1 0 1728 1117" >"$FIX/displays"
gstate "freq 30" "hid -" "disp 1" "group 1 nosuch" "memb stm.a" "memb stm.b" "memb stm.c" \
  "mask stm.c 1" "off stm.a" "off stm.b" "pill 1 work 0" "pill 1 media 1"
groups
assert_contains "$(cat "$ST")" "group 1 work"
assert_contains "$SB" "$(printf '%s\n' --set stm.a display=1 drawing=on)"
assert_contains "$SB" "$(printf '%s\n' --set stm.b display=1 drawing=on)"
assert_contains "$SB" "$(printf '%s\n' --set stm.c drawing=off)"
assert_contains "$(cat "$ST")" "pill 1 work 1"
assert_contains "$(cat "$ST")" "pill 1 media 0"
done_it

it "groups: bad group rows are dropped, and none valid means no query at all (I.grp, #35)"
displays "1 0 1728 1117" >"$FIX/displays"
for bad in "Work:stm.a" "work:Stm/a" "work:compact" "work:stm.compact.next" "row:stm.a"; do
  gstate "freq 30" "hid -"
  groups STM_COMPACT_GROUPS="$bad"
  assert_eq "" "$QUERIES" "[$bad]"
  assert_eq "" "$SB" "[$bad]"
done
gstate "freq 30" "hid -"
groups STM_COMPACT_GROUPS="work:stm.a;work:stm.b"
assert_contains "$(cat "$ST")" "memb stm.a" "the first group of a repeated name stands"
assert_not_contains "$(cat "$ST")" "memb stm.b" "a repeated group name adds no second group"

gstate "freq 30" "hid -"
groups STM_COMPACT_GROUPS="work:stm.a,stm.a,bad:;x:stm.b"
assert_contains "$(cat "$ST")" "mask stm.a 1"
assert_not_contains "$(cat "$ST")" "memb bad" "a junk member name is dropped"
assert_contains "$(cat "$ST")" "memb stm.b"
done_it

it "groups: pill colours that are not 0xAARRGGBB are never sent (I.grp, V14)"
gstate "freq 30" "hid -"
groups STM_WHITE="red" STM_GREY="grey" STM_BG1='0xff1e1e2e drawing=off'
assert_contains "$SB" "$(printf '%s\n' --set stm.compact.work.1 drawing=on label=work)"
assert_not_contains "$SB" "label.color"
assert_not_contains "$SB" "background.color"
done_it

it "groups: the chevron and a faster rate are reset once (I.grp, #35)"
gbar
gstate "freq 2" "hid c" "head logo"
groups
assert_contains "$SB" "$(printf '%s\n' --set stm.compact drawing=off popup.drawing=off update_freq=30)"
assert_contains "$(cat "$ST")" "freq 30"
assert_contains "$(cat "$ST")" "hid -"
done_it

it "groups: leaving the mode puts every claimed item back on all displays (I.grp, #35)"
gstate "freq 30" "hid -" "disp 1" "group 1 media" "memb stm.a" "memb stm.b" "memb stm.c" "memb --bar" "memb stm.bad;evil" "mask stm.c 1" "off stm.a" "off stm.b" "pill 1 media 1"
scene 300 200 30 250 100
displays "1 0 1728 1117" "2 -1728 1728 1117" >"$FIX/displays"
run_plugin STM_CMP_MODE=shrink
assert_contains "$SB" "$(printf '%s\n' --set stm.a display=1,2 drawing=on)"
assert_contains "$SB" "$(printf '%s\n' --set stm.c display=1,2)"
assert_not_contains "$SB" '--bar' "invalid cached member must not reach the bar"
assert_not_contains "$SB" 'stm.bad;evil' "invalid cached member must not reach the bar"
assert_not_contains "$(cat "$ST")" "memb"
assert_not_contains "$(cat "$ST")" "off stm"
done_it

it "groups: a display that goes away stops being named, and its pills go off (I.grp, #35)"
gstate "freq 30" "hid -" "disp 1" "disp 2" "group 1 work" "group 2 media" "memb stm.a" "memb stm.c" "mask stm.a 1" "mask stm.c 2" "pill 1 work 1" "pill 2 media 1"
displays "1 0 1728 1117" >"$FIX/displays"
groups
assert_contains "$SB" "$(printf '%s\n' --set stm.c drawing=off)"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact.media.2 drawing=off)"
assert_not_contains "$(cat "$ST")" "disp 2"
assert_not_contains "$(cat "$ST")" "group 2"
done_it

it "groups: a click on the all pill ungroups every display, without asking the bar; selections stay (I.grp, toggle)"
fresh
displays "1 0 1728 1117" >"$FIX/displays"
gbar
groups
groups
groups STM_CMP_ACTION=toggle SENDER=mouse.clicked
assert_eq "" "$QUERIES"
assert_contains "$SB" "$(printf '%s\n' --set stm.c display=1 drawing=on)"
assert_contains "$SB" "$(gpill 1 work grey)"
assert_contains "$SB" "$(gpill 1 media grey)"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact.toggle drawing=on label=all "label.color=$WHITE" background.drawing=on "background.color=$BG1")"
assert_contains "$SB" "$MOVE_GROUPS" "a click run anchors on the cached first bar item"
assert_contains "$(cat "$ST")" "ungrouped 1"
assert_contains "$(cat "$ST")" "group 1 work"
assert_contains "$(cat "$ST")" "mask stm.c 1"
assert_not_contains "$(cat "$ST")" "off stm."
done_it

it "groups: ungrouped survives a reload (I.grp, toggle)"
groups SENDER=forced
assert_contains "$SB" "$(printf '%s\n' --set stm.c display=1)"
assert_eq 0 "$(printf '%s\n' "$SB" | grep -c '^drawing=off$')" "no member is hidden"
assert_contains "$(cat "$ST")" "ungrouped 1"
done_it

it "groups: a second click on the all pill groups the bar again on the kept selection (I.grp, toggle)"
groups STM_CMP_ACTION=toggle SENDER=mouse.clicked
assert_eq "" "$QUERIES"
assert_contains "$SB" "$(printf '%s\n' --set stm.c drawing=off)"
assert_contains "$SB" "$(gpill 1 work white)"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact.toggle drawing=on label=all "label.color=$GREY" background.drawing=off)"
assert_not_contains "$(cat "$ST")" "ungrouped"
assert_contains "$(cat "$ST")" "tog 0"
done_it

it "groups: a group pill click while ungrouped groups the bar on that group (I.grp, toggle)"
groups STM_CMP_ACTION=toggle SENDER=mouse.clicked
gclick 1 media
assert_contains "$SB" "$(gpill 1 media white)"
assert_contains "$SB" "$(printf '%s\n' --set stm.a drawing=off)"
assert_not_contains "$(cat "$ST")" "ungrouped"
assert_contains "$(cat "$ST")" "group 1 media"
done_it

it "groups: ungrouped, every bundled unit draws full and its sub-items get every display (I.grp, toggle)"
ubar "1 0 1728 1117" "2 1728 2560 1440"
ugroups
ugroups STM_CMP_ACTION=toggle SENDER=mouse.clicked
assert_eq "$(trigger_of full full full)" "$(triggers)"
assert_contains "$SB" "$(printf '%s\n' --set stm.c display=1,2)"
assert_contains "$(cat "$ST")" "mask stm.b.icon 1,2" "already on both displays: kept, not sent again"
done_it

it "groups: the pills never anchor on an item of compact or a popup row, so nothing is moved onto itself (I.grp)"
fresh
displays "1 0 1728 1117" >"$FIX/displays"
bar stm.compact.work.1 stm.compact.media.1 stm.compact.toggle stm.compact.row.0 stm.x.row.1 logo stm.compact vpn >"$FIX/bar"
groups
assert_contains "$SB" "$(printf '%s\n' --move stm.compact.work.1 before logo)"
assert_eq "" "$(printf '%s\n' "$SB" | awk '$0 == "--move" { n = 1; next } n == 1 { a = $0; n = 2; next } n == 2 { n = 3; next } n == 3 { if ($0 == a) print a; n = 0 }')" "no --move X after X"
bar stm.compact stm.compact.work.1 stm.compact.toggle >"$FIX/bar"
fresh
groups
assert_contains "$SB" "$(printf '%s\n' --move stm.compact.work.1 after stm.compact)" "no foreign item: after compact itself"
assert_not_contains "$(cat "$ST")" "head "
done_it

it "groups: a cached first bar item that names compact or is not a name is never used (I.grp)"
for bad in "head stm.compact.work.1" "head stm.compact" "head --bar" "head a;b" "tail vpn"; do
  gstate "freq 30" "hid -" "disp 1" "group 1 work" "$bad"
  groups STM_CMP_ACTION=toggle SENDER=mouse.clicked
  assert_contains "$SB" "$(printf '%s\n' --move stm.compact.work.1 after stm.compact)" "[$bad]"
  assert_not_contains "$SB" "--bar" "[$bad]"
  assert_not_contains "$SB" "a;b" "[$bad]"
done
fresh
done_it

it "groups: items added after compact never move the pills: the anchor is the first bar item (V104)"
fresh
displays "1 0 1728 1117" >"$FIX/displays"
gbar
groups
bar stm.compact.work.1 stm.compact.media.1 stm.compact.toggle logo stm.a stm.b stm.c stm.compact vpn stm.late >"$FIX/bar"
groups
assert_eq "$MOVE_GROUPS" "$SB"
done_it

# A config load starts every item over: full, on every display. The state file
# outlives it, so each load has an id and the first run that sees a new one
# sends everything (V106, B38).
it "groups: the first run after a config load sends everything, whatever its sender (V106, B38)"
ubar "1 0 1728 1117"
ugroups STM_CMP_LOAD=100-a SENDER=forced
ugroups STM_CMP_LOAD=100-a
ugroups STM_CMP_LOAD=100-a
assert_eq "" "$(triggers)" "same load, healed: nothing"
assert_eq 0 "$(sets)"
assert_contains "$(cat "$ST")" "load 100-a"
ugroups STM_CMP_LOAD=200-b
assert_eq "$(trigger_of full full hidden)" "$(triggers)" "a routine run of a new load"
assert_contains "$SB" "$(printf '%s\n' --set stm.a display=1)"
assert_contains "$SB" "$(gpill 1 work white)"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact update_freq=2)"
assert_contains "$(cat "$ST")" "load 200-b"
done_it

it "groups: everything goes once more on the next full run, so a lost first send heals (V106, B38)"
ugroups STM_CMP_LOAD=200-b
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
assert_contains "$SB" "$(printf '%s\n' --set stm.compact update_freq=30)"
assert_not_contains "$(cat "$ST")" "heal"
ugroups STM_CMP_LOAD=200-b
assert_eq "" "$(triggers)"
assert_eq 0 "$(sets)"
done_it

it "groups: a click between the two keeps the second send owed (V106)"
ubar "1 0 1728 1117"
ugroups STM_CMP_LOAD=300-c SENDER=forced
gclick 1 media STM_COMPACT_UNITS="$UNITS" STM_CMP_LOAD=300-c
assert_eq "" "$QUERIES"
assert_contains "$(cat "$ST")" "heal 1"
assert_contains "$(cat "$ST")" "freq 2"
ugroups STM_CMP_LOAD=300-c
assert_eq "$(trigger_of hidden hidden full)" "$(triggers)"
assert_not_contains "$(cat "$ST")" "heal"
done_it

it "groups: a click as the first run of a load is a full run with the click applied (V106)"
ugroups STM_CMP_LOAD=300-c
gclick 1 work STM_COMPACT_UNITS="$UNITS" STM_CMP_LOAD=400-d
assert_contains "$QUERIES" "query --query bar"
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
assert_contains "$(cat "$ST")" "group 1 work"
groups STM_COMPACT_UNITS="$UNITS" STM_CMP_LOAD=500-e STM_CMP_ACTION=toggle SENDER=mouse.clicked
assert_eq "$(trigger_of full full full)" "$(triggers)" "every form is sent, also when none is hidden"
assert_contains "$(cat "$ST")" "ungrouped 1"
done_it

it "groups: a bar that does not answer leaves the load unseen, so the next run still sends everything (V106)"
ubar "1 0 1728 1117"
ugroups STM_CMP_LOAD=100-a
rm -f "$FIX/displays"
ugroups STM_CMP_LOAD=600-f
assert_eq "" "$SB"
assert_contains "$(cat "$ST")" "load 100-a"
displays "1 0 1728 1117" >"$FIX/displays"
ugroups STM_CMP_LOAD=600-f
assert_eq "$(trigger_of full full hidden)" "$(triggers)"
done_it

it "a load id that is not one is ignored: no row, no forced run (V106)"
for bad in "" "x;y" "100 a" "$(printf '%070d' 1)"; do
  ubar "1 0 1728 1117"
  ugroups STM_CMP_LOAD="$bad"
  ugroups STM_CMP_LOAD="$bad"
  assert_eq "" "$(triggers)" "[$bad]"
  assert_not_contains "$(cat "$ST")" "load" "[$bad]"
done
done_it

it "shrink: the first run after a config load sends the forms again (V106)"
fresh
scene 300 200 30 250 100
run_plugin STM_CMP_LOAD=100-a
run_plugin STM_CMP_LOAD=100-a
run_plugin STM_CMP_LOAD=100-a
assert_eq "" "$(triggers)" "settled"
run_plugin STM_CMP_LOAD=200-b
assert_contains "$(triggers)" "stm_compact"
assert_contains "$(cat "$ST")" "load 200-b"
fresh
done_it

it "page: arrow colours that are not 0xAARRGGBB are never sent (V14)"
page_seed
page_scene 100
page STM_WHITE="red" STM_GREY='0xff7f8490 drawing=off'
assert_contains "$SB" "$(printf '%s\n' --set stm.compact.prev drawing=on --set stm.compact.next drawing=on)"
assert_not_contains "$SB" "icon.color"
done_it

LUA_BIN=$(command -v lua 2>/dev/null || true)
if [ -n "$LUA_BIN" ]; then
  cat >"$SANDBOX/probe.lua" <<'EOF'
local item_lua, mode, hold = ...
local function dump(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = k .. "=" .. dump(v[k]) end
  return "{" .. table.concat(parts, " ") .. "}"
end
local handlers, clicks = {}, {}
local sbar = {}
function sbar.add(kind, n, props)
  print("add " .. kind .. " " .. n .. " " .. dump(props))
  return {
    subscribe = function(_, events, fn)
      if type(events) == "string" then events = { events } end
      print("subscribe " .. table.concat(events, " "))
      for _, e in ipairs(events) do
        if e == "mouse.clicked" then clicks[n] = fn else handlers[e] = fn end
      end
    end,
    set = function(_, p) print("set " .. n .. " " .. dump(p)) end,
  }
end
-- The load id differs every time: print it as LOAD. A run ends at once, or
-- with `hold` when finish() is called.
local loads, held = {}, {}
function sbar.exec(cmd, cb)
  local id = cmd:match("STM_CMP_LOAD='([^']*)'")
  loads[id or "none"] = true
  print("exec " .. cmd:gsub("STM_CMP_LOAD='[0-9]+%-[0-9a-f]+'", "STM_CMP_LOAD=LOAD"))
  if hold then held[#held + 1] = cb else cb("done\n") end
end
local function finish(i) table.remove(held, i or 1)("done\n") end
dofile(item_lua)(sbar, { name = "stm.compact", position = "left", update_freq = 30, plugin_dir = "/p/plugins/stm",
  events = { "display_change", "system_woke" }, compact_units = { "ai:normal:full short icon", "clock:pin:full short" },
  groups = { "work:stm.cpu,stm.mem", "media:spotify" },
  options = { mode = mode } }, { white = 1, grey = 5, bg1 = 2, popup_bg = 3, popup_border = 4 })
if hold then
  local real, now = os.time, os.time()
  os.time = function() return now end
  handlers["routine"]({ SENDER = "routine" })
  handlers["forced"]({ SENDER = "forced" })
  handlers["routine"]({ SENDER = "routine" })
  clicks["stm.compact.toggle"]({ SENDER = "mouse.clicked" })
  clicks["stm.compact.work.1"]({ SENDER = "mouse.clicked" })
  for i = 1, 4 do print("finish " .. i) finish() end
  print("idle " .. #held)
  handlers["routine"]({ SENDER = "routine" })
  clicks["stm.compact.toggle"]({ SENDER = "mouse.clicked" })
  print("lost")
  now = now + 60
  handlers["routine"]({ SENDER = "routine" })
  print("late")
  finish(1)
  print("in flight " .. #held)
  os.time = real
  return
end
handlers["mouse.exited.global"]({})
handlers["display_change"]({ SENDER = "display_change" })
if handlers["stm_expand"] then
  print("expand")
  handlers["stm_expand"]({ SENDER = "stm_expand", STM_EXPAND = "on" })
end
for _, n in ipairs({ "stm.compact.prev", "stm.compact.next", "stm.compact.work.3", "stm.compact.media.1", "stm.compact.toggle" }) do
  if clicks[n] then clicks[n]({ SENDER = "mouse.clicked" }) end
end
EOF
  it "item.lua: event, chevron pinned right + hidden + updates, 16 rows, units to the plugin (I.cmp, V42, V63, V65)"
  out=$("$LUA_BIN" "$SANDBOX/probe.lua" "$BUNDLE/item.lua" shrink 2>&1)
  assert_contains "$out" "add event stm_compact"
  assert_contains "$out" "add item stm.compact {background={color=2 drawing=true} click_script=sketchybar --set 'stm.compact' popup.drawing=toggle drawing=false icon={color=1 string=»} label={drawing=false} popup={align=right background={border_color=4 border_width=1 color=3 corner_radius=6}} position=right update_freq=2 updates=true}" "2 s until a run got an answer from the bar (V106)"
  assert_contains "$out" "add item stm.compact.row.0 {drawing=false icon={drawing=false} label={color=1 string=} position=popup.stm.compact}"
  assert_contains "$out" "add item stm.compact.row.15 "
  assert_not_contains "$out" "stm.compact.row.16"
  assert_contains "$out" "subscribe routine forced display_change system_woke"
  assert_contains "$out" "set stm.compact {popup={drawing=false}}"
  assert_contains "$out" "exec STM_CMP_LOAD=LOAD STM_CMP_MODE='shrink' STM_CMP_ACTION='' STM_COMPACT_UNITS='ai:normal:full short icon,clock:pin:full short' NAME='stm.compact' SENDER='forced' '/p/plugins/stm/compact.sh'; echo done"
  assert_contains "$out" "SENDER='display_change'"
  done_it

  it "item.lua groups: one hidden pill per group per display slot 1..8; a click names group and slot (I.grp, #35)"
gout=$("$LUA_BIN" "$SANDBOX/probe.lua" "$BUNDLE/item.lua" groups 2>&1)
assert_eq 16 "$(printf '%s\n' "$gout" | grep -c '^add item stm\.compact\.\(work\|media\)\.[1-8] {')" "2 groups x 8 display slots"
assert_not_contains "$gout" "stm.compact.work.9 " "no slot beyond 8"
assert_eq 16 "$(printf '%s\n' "$gout" | grep -c '^add item stm\.compact\.\(work\|media\)\.[1-8] {.*drawing=false')" "every pill starts hidden"
assert_eq 16 "$(printf '%s\n' "$gout" | grep -c '^add item stm\.compact\.\(work\|media\)\.[1-8] {.*position=right')" "pills sit on the right"
assert_contains "$gout" "label={color=5 string=work}" "the pill's label is the group name, grey"
assert_contains "$gout" "STM_CMP_MODE='groups'"
assert_contains "$gout" "STM_COMPACT_GROUPS='work:stm.cpu,stm.mem;media:spotify'"
assert_contains "$gout" "STM_WHITE='0x00000001' STM_GREY='0x00000005'" "pill colours come from the palette"
assert_contains "$gout" "STM_BG1='0x00000002'" "active pill background comes from the palette"
assert_eq "exec STM_CMP_LOAD=LOAD STM_CMP_MODE='groups' STM_CMP_ACTION='select:work:3' STM_WHITE='0x00000001' STM_GREY='0x00000005' STM_COMPACT_UNITS='ai:normal:full short icon,clock:pin:full short' STM_COMPACT_GROUPS='work:stm.cpu,stm.mem;media:spotify' STM_BG1='0x00000002' NAME='stm.compact' SENDER='mouse.clicked' '/p/plugins/stm/compact.sh'; echo done" "$(printf '%s\n' "$gout" | grep "STM_CMP_ACTION='select:work:3'")"
assert_contains "$gout" "STM_CMP_ACTION='select:media:1'" "a pill click names its group and its display slot"
assert_eq 3 "$(printf '%s\n' "$gout" | grep -c "SENDER='mouse.clicked'")" "only the two clicked pills and the all pill ran"
assert_contains "$gout" "STM_CMP_ACTION='toggle'" "the all pill click"
assert_contains "$gout" "add item stm.compact.toggle {background={drawing=false} drawing=false icon={drawing=false} label={color=5 string=all} position=right}" "one all pill, no slot, grey, hidden"
assert_eq 1 "$(printf '%s\n' "$gout" | grep -c '^add item stm\.compact\.toggle')"
assert_not_contains "$out" "stm.compact.toggle" "shrink adds no all pill"
done_it

  it "item.lua: with nothing to fit or to group the plugin sends no rate, so the item starts at its own (V106)"
  sed -e 's/compact_units = {[^}]*}/compact_units = {}/' "$SANDBOX/probe.lua" >"$SANDBOX/probe-none.lua"
  assert_contains "$("$LUA_BIN" "$SANDBOX/probe-none.lua" "$BUNDLE/item.lua" shrink 2>&1)" "position=right update_freq=30 updates=true}"
  assert_contains "$("$LUA_BIN" "$SANDBOX/probe-none.lua" "$BUNDLE/item.lua" groups 2>&1)" "position=right update_freq=2 updates=true}"
  done_it

  it "item.lua: one plugin run at a time; clicks keep their order, waiting updates become one, forced wins (V107)"
  hout=$("$LUA_BIN" "$SANDBOX/probe.lua" "$BUNDLE/item.lua" groups hold 2>&1 |
    sed -n -e "s/^exec .*STM_CMP_ACTION='\([^']*\)'.*SENDER='\([^']*\)'.*/run \2 \1/p" -e '/^finish/p' -e '/^idle/p' -e '/^lost/p' -e '/^late/p' -e '/^in flight/p')
  assert_eq "run forced 
finish 1
run mouse.clicked toggle
finish 2
run mouse.clicked select:work:1
finish 3
run forced 
finish 4
idle 0
run routine 
lost
run mouse.clicked toggle
late
in flight 1" "$hout" "a run whose end never comes stops holding the queue; its late end starts nothing"
  done_it

  it "item.lua: stm_expand goes unsettled, runs the plugin, no form trigger (V61, V70)"
  assert_contains "$out" "add event stm_expand"
  assert_contains "$out" "subscribe stm_expand"
  assert_contains "$out" "expand"
  assert_contains "$out" "set stm.compact {update_freq=2}"
  assert_contains "$out" "SENDER='stm_expand'"
  assert_eq "" "$(printf '%s\n' "$out" | grep -i trigger)" "lua must not fire stm_compact"
  done_it

  it "item.lua shrink, no mode or a bad one: no arrows, only stm.compact + its rows (V10, I.pg)"
  for m in shrink "" tabs; do
    o=$("$LUA_BIN" "$SANDBOX/probe.lua" "$BUNDLE/item.lua" "$m" 2>&1)
    assert_eq "$out" "$o" "mode [$m]"
  done
  assert_not_contains "$out" "stm.compact.prev"
  assert_not_contains "$out" "stm.compact.next"
  assert_not_contains "$out" "STM_CMP_MODE='page'"
  assert_eq "" "$(printf '%s\n' "$out" | grep '^add item ' | grep -v -e '^add item stm\.compact {' -e '^add item stm\.compact\.row\.[0-9]* {')"
  done_it

  it "item.lua page: arrows next then prev on the right, hidden, palette colours; chevron off (V10, V14, V63, V67, I.pg)"
  out=$("$LUA_BIN" "$SANDBOX/probe.lua" "$BUNDLE/item.lua" page 2>&1)
  assert_eq "add item stm.compact.next {background={color=2 drawing=true} drawing=false icon={color=1 string=›} label={drawing=false} position=right}
add item stm.compact.prev {background={color=2 drawing=true} drawing=false icon={color=1 string=‹} label={drawing=false} position=right}" \
    "$(printf '%s\n' "$out" | grep -e '^add item stm\.compact\.next ' -e '^add item stm\.compact\.prev ')"
  assert_contains "$out" "add item stm.compact {background={color=2 drawing=true} click_script=sketchybar --set 'stm.compact' popup.drawing=toggle drawing=false "
  assert_eq "" "$(printf '%s\n' "$out" | grep '^add item ' | grep -v -e '^add item stm\.compact {' -e '^add item stm\.compact\.row\.[0-9]* {' -e '^add item stm\.compact\.next {' -e '^add item stm\.compact\.prev {')"
  assert_eq 0 "$(grep -cE '0x[0-9a-fA-F]{6,8}' "$BUNDLE/item.lua")" "no hex literal in item.lua"
  done_it

  it "item.lua page: a click runs the plugin as stm.compact with the action, the mode and the arrow colours (I.pg, V14)"
  units="STM_COMPACT_UNITS='ai:normal:full short icon,clock:pin:full short' NAME='stm.compact'"
  pre="STM_WHITE='0x00000001' STM_GREY='0x00000005' $units"
  assert_contains "$out" "exec STM_CMP_LOAD=LOAD STM_CMP_MODE='page' STM_CMP_ACTION='' $pre SENDER='forced' '/p/plugins/stm/compact.sh'; echo done"
  assert_contains "$out" "exec STM_CMP_LOAD=LOAD STM_CMP_MODE='page' STM_CMP_ACTION='' $pre SENDER='display_change' '/p/plugins/stm/compact.sh'; echo done"
  assert_eq "exec STM_CMP_LOAD=LOAD STM_CMP_MODE='page' STM_CMP_ACTION='prev' $pre SENDER='mouse.clicked' '/p/plugins/stm/compact.sh'; echo done
exec STM_CMP_LOAD=LOAD STM_CMP_MODE='page' STM_CMP_ACTION='next' $pre SENDER='mouse.clicked' '/p/plugins/stm/compact.sh'; echo done" \
    "$(printf '%s\n' "$out" | grep "SENDER='mouse.clicked'")"
  done_it
else
  printf '# SKIP item.lua probe: no lua\n'
fi

it "shellcheck: plugin.sh (V20)"
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck -s sh "$PLUGIN"
  assert_eq 0 "$?"
fi
done_it

finish
