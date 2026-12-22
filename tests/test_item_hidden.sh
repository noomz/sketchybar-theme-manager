#!/usr/bin/env bash
#
# Items that compact mode hid (#30, V108): no plugin run while hidden, one at
# once when the item shows again. Runs each item.lua under Lua with a fake
# `sbar` that counts the commands it is asked to run.

# shellcheck source=tests/helpers.sh
# shellcheck disable=SC1091
. "$(cd -- "$(dirname -- "$0")" && pwd)/helpers.sh"

setup_sandbox

LUA_BIN=$(command -v lua 2>/dev/null || true)
if [ -z "$LUA_BIN" ]; then
  printf '# SKIP item.lua probe: no lua\n'
  finish
fi

cat >"$SANDBOX/probe.lua" <<'EOF'
local item_lua, name, options = ...
local opts = {}
for k, v in options:gmatch("(%w+)=(%w+)") do opts[k] = v end
local handlers, runs = {}, 0
local sbar = setmetatable({}, { __index = function() return function() end end })
function sbar.add()
  return {
    subscribe = function(_, events, fn)
      if type(events) == "string" then events = { events } end
      for _, e in ipairs(events) do handlers[e] = handlers[e] or fn end
    end,
    set = function() end,
  }
end
function sbar.exec() runs = runs + 1 end
local colors = setmetatable({}, { __index = function() return 1 end })
dofile(item_lua)(sbar, { name = "stm." .. name, position = "right", update_freq = 2, plugin_dir = "/p",
  events = { "wifi_change", "system_woke" }, options = opts }, colors)
local function ran(event, form)
  local before = runs
  handlers[event]({ SENDER = event, ["STM_FORM_" .. name:upper()] = form })
  return runs - before
end
print("shown", ran("routine"))
ran("stm_compact", "hidden")
print("hidden", ran("routine"), ran("wifi_change"), ran("system_woke"))
print("hidden forced", ran("forced"))
print("still hidden", ran("stm_compact", "hidden"))
print("shows", ran("stm_compact", "full"))
print("shown again", ran("routine"))
EOF
probe() { "$LUA_BIN" "$SANDBOX/probe.lua" "$REPO_ROOT/bundles/items/$1/item.lua" "$1" "$2" 2>&1; }

for spec in cpu:shape=split mem:shape=pill disk:shape=split net:shape=plain,label=type \
  netspeed:shape=pill,view=unified netspeed:shape=plain,view=separate tailscale:shape=pill,icon=text \
  tokens:shape=pill,scale=500m,pulse=off; do
  it "item:${spec%%:*} (${spec#*:}): no plugin run while hidden, one when it shows (V108)"
  assert_eq "shown	1
hidden	0	0	0
hidden forced	1
still hidden	0
shows	1
shown again	1" "$(probe "${spec%%:*}" "${spec#*:}")"
  done_it
done

it "battery: its plugin draws the hide, so it keeps running while hidden (V79, V108)"
assert_contains "$(probe battery shape=pill)" "hidden	1	1	1"
done_it

it "items that poll within 10 s do not subscribe to system_woke; the slower ones do (V108)"
for n in clock cpu mem net netspeed; do
  assert_not_contains "$(grep '^events' "$REPO_ROOT/bundles/items/$n/item.toml")" system_woke "$n"
done
for n in date disk tailscale battery ai tokens spotify compact menubar; do
  assert_contains "$(grep '^events' "$REPO_ROOT/bundles/items/$n/item.toml")" system_woke "$n"
done
done_it

finish
