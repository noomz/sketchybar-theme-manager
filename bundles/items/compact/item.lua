-- stm.compact — compact mode. Installed by `stm install item:compact`; stm
-- owns this file and replaces it on `install --force`, so do not edit it.
--
-- plugin.sh measures the bar and sends one `stm_compact` event with the form
-- each item should draw; every item draws its own form. This item is only the
-- » chevron, shown while an item is hidden, with a popup row per hidden item.
-- With the option mode = "page" it adds the ‹ › arrows instead (see below).
-- Colours come only from `colors` (the active palette).
return function(sbar, opts, colors)
  local popup = type(colors.popup) == "table" and colors.popup or {}

  local function quote(s)
    return "'" .. (tostring(s):gsub("'", "'\\''")) .. "'"
  end

  -- How the items are fitted, from the validated manifest and option values;
  -- anything the generator did not offer is shrink.
  local opt_mode = (opts.options or {}).mode
  local mode = (opt_mode == "page" or opt_mode == "groups") and opt_mode or "shrink"

  local function hex(c)
    return type(c) == "number" and string.format("0x%08x", c) or ""
  end

  -- Every config load starts the items over, full; plugin.sh keeps its state
  -- in a file that outlives the load. The id tells it a new load from an old.
  local load_id = string.format("%d-%s", os.time(), tostring({}):lower():match("0x(%x+)") or "0")

  local env = "STM_COMPACT_UNITS=" .. quote(table.concat(opts.compact_units or {}, ","))
  if mode == "groups" then
    -- <group>:<item>,<item> per group, from the generator (validated names).
    env = env .. " STM_COMPACT_GROUPS=" .. quote(table.concat(opts.groups or {}, ";"))
    env = env .. " STM_BG1=" .. quote(hex(colors.bg1))
  end
  if mode == "page" or mode == "groups" then
    -- plugin.sh colours the arrows / the inactive pills: white, or grey.
    env = "STM_WHITE=" .. quote(hex(colors.white)) .. " STM_GREY=" .. quote(hex(colors.grey)) .. " " .. env
  end
  local plugin = quote(opts.plugin_dir .. "/compact.sh")
  -- The echo is for SbarLua, which can drop the callback of a run that prints
  -- nothing.
  local function command(sender, action)
    return table.concat({
      "STM_CMP_LOAD=" .. quote(load_id), "STM_CMP_MODE=" .. quote(mode), "STM_CMP_ACTION=" .. quote(action),
      env, "NAME=" .. quote(opts.name), "SENDER=" .. quote(sender), plugin,
    }, " ") .. "; echo done"
  end

  sbar.add("event", "stm_compact")
  sbar.add("event", "stm_expand")

  -- A bar that is still loading may not answer the first runs, and they then
  -- send nothing. So the item starts at 2 s, and the first answered run sets
  -- the rate. With nothing to fit or to group no run ever would.
  local work = #(opts.compact_units or {}) > 0 or (mode == "groups" and #(opts.groups or {}) > 0)

  -- Hidden until an item is hidden; plugin.sh shows it. A hidden item gets no
  -- events unless it asks for them (SketchyBar's default is when_shown).
  local item = sbar.add("item", opts.name, {
    position = "right",
    drawing = false,
    updates = true,
    update_freq = work and 2 or opts.update_freq,
    icon = { string = "»", color = colors.white },
    label = { drawing = false },
    background = { drawing = true, color = colors.bg1 },
    click_script = "sketchybar --set " .. quote(opts.name) .. " popup.drawing=toggle",
    popup = {
      align = "right",
      background = {
        color = colors.popup_bg or popup.bg,
        border_color = colors.popup_border or popup.border,
        border_width = 1,
        corner_radius = 6,
      },
    },
  })
  for i = 0, 15 do
    sbar.add("item", opts.name .. ".row." .. i, {
      position = "popup." .. opts.name,
      drawing = false,
      icon = { drawing = false },
      label = { string = "", color = colors.white },
    })
  end

  -- One plugin run at a time: every run reads and writes the one state file.
  -- Clicks wait in order, each its own run (the all pill is a toggle). Waiting
  -- updates become one, since a run reads the bar as it is by then; a forced
  -- one sends more, so it wins. A run that has not ended after RUN_LIMIT
  -- seconds stops holding the rest.
  local RUN_LIMIT = 15
  local rank = { forced = 2, stm_expand = 1 }
  local clicks, update = {}, nil
  local current, started
  local function start()
    local nxt = table.remove(clicks, 1)
    if not nxt then
      nxt, update = update, nil
    end
    if not nxt then
      return
    end
    local this = {}
    current, started = this, os.time()
    sbar.exec(command(nxt.sender, nxt.action), function()
      if current == this then
        current = nil
        start()
      end
    end)
  end

  local function run(e, action)
    local sender = (e and e.SENDER) or "forced"
    if action then
      clicks[#clicks + 1] = { sender = sender, action = action }
    elseif not update or (rank[sender] or 0) > (rank[update.sender] or 0) then
      update = { sender = sender, action = "" }
    end
    if not current or math.abs(os.time() - started) > RUN_LIMIT then
      start()
    end
  end

  -- page mode (#31): ‹ › slide the window of items the bar shows, one item a
  -- click. plugin.sh moves both to the right end of the bar, ‹ left of ›, so
  -- a step never moves them from under the pointer; it shows them while an
  -- item is out of the window and greys the one at its end. The » chevron
  -- stays hidden in this mode.
  if mode == "page" then
    for _, a in ipairs({ { "next", "›" }, { "prev", "‹" } }) do
      local arrow = sbar.add("item", opts.name .. "." .. a[1], {
        position = "right",
        drawing = false,
        icon = { string = a[2], color = colors.white },
        label = { drawing = false },
        background = { drawing = true, color = colors.bg1 },
      })
      arrow:subscribe("mouse.clicked", function(e)
        run(e, a[1])
      end)
    end
  end

  -- groups mode (#35): one pill per group per display slot. A bar item's click
  -- event carries no display id, so each display gets its own pill per group
  -- and the display is the slot in the item's name; plugin.sh draws a pill only
  -- while its slot is a live display, and names the group in the click.
  -- Hidden until then; a group's items appear on the display that picked it.
  if mode == "groups" then
    for _, gspec in ipairs(opts.groups or {}) do
      local gname = tostring(gspec):match("^([a-z][a-z0-9_-]*):")
      if gname then
        for d = 1, 8 do
          local pill = sbar.add("item", opts.name .. "." .. gname .. "." .. d, {
            position = "right",
            drawing = false,
            icon = { drawing = false },
            label = { string = gname, color = colors.grey },
            background = { drawing = false },
          })
          pill:subscribe("mouse.clicked", function(e)
            run(e, "select:" .. gname .. ":" .. d)
          end)
        end
      end
    end
    -- The all pill: one for every display (no slot), it ungroups the bar and
    -- groups it again. plugin.sh draws it and moves it to the left end.
    local toggle = sbar.add("item", opts.name .. ".toggle", {
      position = "right",
      drawing = false,
      icon = { drawing = false },
      label = { string = "all", color = colors.grey },
      background = { drawing = false },
    })
    toggle:subscribe("mouse.clicked", function(e)
      run(e, "toggle")
    end)
  end

  local events = { "routine", "forced" }
  for _, ev in ipairs(opts.events or {}) do
    events[#events + 1] = ev
  end
  item:subscribe(events, run)
  item:subscribe("mouse.exited.global", function()
    item:set({ popup = { drawing = false } })
  end)
  -- expand (#31): left items hide themselves. Do not change forms here;
  -- go unsettled so the next runs refit from the new edges (V61, V70).
  -- Run the plugin so it persists freq 2; else an unchanged fit leaves
  -- the live rate at 2 forever.
  item:subscribe("stm_expand", function()
    item:set({ update_freq = 2 })
    run({ SENDER = "stm_expand" })
  end)
  run()
end
