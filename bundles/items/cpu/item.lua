-- stm.cpu — CPU load as a graph and a percentage. Installed by
-- `stm install item:cpu`; stm owns this file and replaces it on
-- `install --force`, so do not edit it.
return function(sbar, opts, colors)
  local o = opts.options
  local MONO_ADVANCE = 0.61

  local function hex(c)
    if type(c) ~= "number" then
      return ""
    end
    return string.format("0x%08x", c)
  end

  local function quote(s)
    return "'" .. (tostring(s):gsub("'", "'\\''")) .. "'"
  end

  local function fill_of(c)
    if type(c) ~= "number" then
      return nil
    end
    return (c & ((1 << 24) - 1)) | (0x40 << 24)
  end

  local env = table.concat({
    "STM_GREEN=" .. quote(hex(colors.green)),
    "STM_YELLOW=" .. quote(hex(colors.yellow)),
    "STM_ORANGE=" .. quote(hex(colors.orange)),
    "STM_RED=" .. quote(hex(colors.red)),
    "STM_GREY=" .. quote(hex(colors.grey)),
  }, " ")
  local plugin = quote(opts.plugin_dir .. "/cpu.sh")

  local icon = { string = "\u{F4BC}", color = colors.orange }
  local props = {
    position = opts.position,
    update_freq = opts.update_freq,
    -- compact mode may hide the item; a hidden item gets no events unless it
    -- asks for them (SketchyBar's default is when_shown).
    updates = true,
    icon = icon,
    label = { string = "--" },
    graph = { color = colors.grey, fill_color = fill_of(colors.grey), line_width = 1.0 },
  }

  local sub
  if o.shape == "pill" then
    props.background = { drawing = true, color = colors.bg1 }
  elseif o.shape == "split" then
    icon.color = colors.black
    sub = {
      position = opts.position,
      icon = icon,
      label = { drawing = false },
      background = { drawing = true, color = colors.orange },
    }
    props.icon = { drawing = false }
    props.background = { drawing = true, color = colors.bg1, padding_left = 0 }
  end

  -- Right items are laid out right to left, so on the right the graph goes in
  -- first.
  local icon_item
  if sub and opts.position ~= "right" then
    icon_item = sbar.add("item", opts.name .. ".icon", sub)
  end
  local item = sbar.add("graph", opts.name, 30, props)
  if sub and opts.position == "right" then
    icon_item = sbar.add("item", opts.name .. ".icon", sub)
  end

  -- A config batching its setup (sbar.begin_config) has not sent this item
  -- yet when it loads, so ask again on later runs until the bar answers.
  local metrics
  local function measure()
    if not metrics then
      local q = sbar.query(opts.name)
      local label = type(q) == "table" and q.label
      local size = type(label) == "table" and tonumber(tostring(label.font):match(":([%d.]+)$"))
      if size then
        local pad = (tonumber(label.padding_left) or 0) + (tonumber(label.padding_right) or 0)
        metrics = { string.format("%.2f", size * MONO_ADVANCE), string.format("%d", math.floor(pad)) }
      end
    end
    local m = metrics or { "", "" }
    return "STM_CPU_CW=" .. quote(m[1]) .. " STM_CPU_PAD=" .. quote(m[2])
  end

  local function run(e)
    local sender = (e and e.SENDER) or "forced"
    sbar.exec(string.format("%s %s NAME=%s SENDER=%s %s", env, measure(), quote(opts.name), quote(sender), plugin))
  end

  local events = { "routine", "forced" }
  for _, ev in ipairs(opts.events or {}) do
    events[#events + 1] = ev
  end
  -- compact mode (item:compact) sends the `stm_compact` event with
  -- STM_FORM_CPU: full | short (no label: the graph keeps its width) |
  -- hidden. Anything else is full.
  local forms = { full = true, short = true, hidden = true }
  local form = "full"
  local key = "STM_FORM_" .. opts.name:gsub("^stm%.", ""):gsub("[.-]", "_"):upper()
  local function draw_form()
    local shown = form ~= "hidden"
    if icon_item then
      icon_item:set({ drawing = shown })
    end
    item:set({ drawing = shown, label = { drawing = form == "full" } })
  end

  -- Hidden, the item skips its plugin run: nobody sees the value, and it runs
  -- as soon as it shows again.
  item:subscribe(events, function(e)
    if form ~= "hidden" or (e and e.SENDER) == "forced" then
      run(e)
    end
  end)

  sbar.add("event", "stm_compact")
  item:subscribe("stm_compact", function(e)
    local f = e and e[key]
    if not forms[f] then
      f = "full"
    end
    if f ~= form then
      local shows = form == "hidden"
      form = f
      draw_form()
      if shows then
        run(e)
      end
    end
  end)
  run()
end
