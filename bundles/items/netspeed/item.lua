-- stm.netspeed — download and upload rates of the network link, as graphs
-- and numbers. Installed by `stm install item:netspeed`; stm owns this file
-- and replaces it on `install --force`, so do not edit it.
return function(sbar, opts, colors)
  local o = opts.options
  local name = opts.name
  local GRAPH_WIDTH = 30
  local MONO_ADVANCE = 0.61
  local RATES_SMALLER = 3
  local RATES_MIN_SIZE = 8

  local function quote(s)
    return "'" .. (tostring(s):gsub("'", "'\\''")) .. "'"
  end

  local function fill_of(c)
    if type(c) ~= "number" then
      return nil
    end
    return (c & ((1 << 24) - 1)) | (0x40 << 24)
  end

  local plugin = quote(opts.plugin_dir .. "/netspeed.sh")

  -- Right items are laid out right to left, so on the right the last one goes
  -- in first.
  local function add(list)
    local first, last, step = 1, #list, 1
    if opts.position == "right" then
      first, last, step = #list, 1, -1
    end
    local added = {}
    for i = first, last, step do
      local e = list[i]
      if e.kind == "graph" then
        added[e.name] = sbar.add("graph", e.name, GRAPH_WIDTH, e.props)
      else
        added[e.name] = sbar.add("item", e.name, e.props)
      end
    end
    return added
  end

  local measured, small
  local items, pill
  if o.view == "separate" then
    local function rate(icon, color, extra)
      local props = {
        position = opts.position,
        icon = { string = icon, color = color },
        label = { string = "--" },
        graph = { color = color, fill_color = fill_of(color), line_width = 1.0 },
      }
      if o.shape == "pill" then
        props.background = { drawing = true, color = colors.bg1 }
      end
      for k, v in pairs(extra or {}) do
        props[k] = v
      end
      return props
    end
    items = add({
      { name = name, kind = "graph", props = rate("\u{F01DA}", colors.blue, { update_freq = opts.update_freq, updates = true }) },
      { name = name .. ".up", kind = "graph", props = rate("\u{F0552}", colors.magenta) },
    })
    measured = name
  else
    -- The download item's right padding of minus the graph width pulls the
    -- upload graph back over it. Both rates stack in one text item: upload in
    -- its zero-width icon slot, download in its label.
    items = add({
      { name = name, kind = "graph", props = {
        position = opts.position,
        update_freq = opts.update_freq,
        -- compact mode may hide the item; a hidden item gets no events unless
        -- it asks for them (SketchyBar's default is when_shown).
        updates = true,
        icon = { string = "\u{F06F3}", color = colors.blue },
        label = { drawing = false },
        graph = { color = colors.blue, fill_color = fill_of(colors.blue), line_width = 1.0 },
        -- SketchyBar applies background padding only while the background
        -- draws, and the overlay's negative padding_right needs it, so these
        -- transparent backgrounds stay drawn.
        background = { drawing = true, color = 0, padding_right = -GRAPH_WIDTH },
      } },
      { name = name .. ".up", kind = "graph", props = {
        position = opts.position,
        icon = { drawing = false },
        label = { drawing = false },
        graph = { color = colors.magenta, fill_color = 0, line_width = 1.5 },
        background = { drawing = true, color = 0, padding_left = 0 },
      } },
      { name = name .. ".rates", kind = "item", props = {
        position = opts.position,
        icon = { string = "\u{2191}--", color = colors.magenta, width = 0, padding_left = 0, padding_right = 0, y_offset = 6 },
        label = { string = "\u{2193}--", color = colors.blue, padding_left = 0, y_offset = -5 },
        background = { drawing = true, color = 0 },
      } },
    })
    if o.shape == "pill" then
      pill = sbar.add("bracket", name .. ".pill", { name, name .. ".up", name .. ".rates" }, {
        background = { drawing = true, color = colors.bg1 },
      })
    end
    measured = name .. ".rates"
    small = items[measured]
  end

  -- A config batching its setup (sbar.begin_config) has not sent these items
  -- yet when it loads, so ask again on later runs until the bar answers.
  local metrics
  local function measure()
    if not metrics then
      local q = sbar.query(measured)
      local label = type(q) == "table" and q.label
      local family, style, size
      if type(label) == "table" then
        family, style, size = tostring(label.font):match("^(.*):([^:]*):([%d.]+)$")
        size = tonumber(size)
      end
      if size then
        local pad = (tonumber(label.padding_left) or 0) + (tonumber(label.padding_right) or 0)
        if small then
          size = math.max(RATES_MIN_SIZE, size - RATES_SMALLER)
          local font = string.format("%s:%s:%.1f", family, style, size)
          small:set({ icon = { font = font }, label = { font = font } })
        end
        metrics = { string.format("%.2f", size * MONO_ADVANCE), string.format("%d", math.floor(pad)) }
      end
    end
    local m = metrics or { "", "" }
    return "STM_NS_CW=" .. quote(m[1]) .. " STM_NS_PAD=" .. quote(m[2])
  end

  local function run(e)
    local sender = (e and e.SENDER) or "forced"
    sbar.exec(string.format("STM_NS_VIEW=%s %s NAME=%s SENDER=%s %s",
      quote(o.view), measure(), quote(name), quote(sender), plugin))
  end

  local events = { "routine", "forced" }
  for _, ev in ipairs(opts.events or {}) do
    events[#events + 1] = ev
  end

  -- compact mode (item:compact) sends the `stm_compact` event with
  -- STM_FORM_NETSPEED: full | short (the graphs alone: no rates, no labels) |
  -- hidden. Anything else is full.
  local forms = { full = true, short = true, hidden = true }
  local form = "full"
  local key = "STM_FORM_" .. name:gsub("^stm%.", ""):gsub("[.-]", "_"):upper()
  local function draw_form()
    local shown = form ~= "hidden"
    if o.view == "separate" then
      for _, n in ipairs({ name, name .. ".up" }) do
        items[n]:set({ drawing = shown, label = { drawing = form == "full" } })
      end
    else
      items[name]:set({ drawing = shown })
      items[name .. ".up"]:set({ drawing = shown })
      items[name .. ".rates"]:set({ drawing = form == "full" })
      if pill then
        pill:set({ drawing = shown })
      end
    end
  end

  -- Hidden, the item skips its plugin run: nobody sees the value, and it runs
  -- as soon as it shows again.
  items[name]:subscribe(events, function(e)
    if form ~= "hidden" or (e and e.SENDER) == "forced" then
      run(e)
    end
  end)

  sbar.add("event", "stm_compact")
  items[name]:subscribe("stm_compact", function(e)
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
