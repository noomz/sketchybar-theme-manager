# stm — SketchyBar Theme Manager

Switch [SketchyBar](https://github.com/FelixKratz/SketchyBar) colour themes with one command.

```console
$ stm apply catppuccin-mocha
Applied Catppuccin Mocha (catppuccin-mocha) -> ~/.config/sketchybar/colors_generated.lua
```

SketchyBar has no standard way to change colours. Everyone ends up hand-editing
`colors.lua` or `colors.sh`, keeping half-finished palettes in comments, or
writing a one-off script in their dotfiles. `stm` makes the palette a data file
and the switch a command.

It is a single bash script. No Node, no Python, no Lua, no package manager, no
runtime of any kind — just the tools already on a stock macOS install.

---

## Install

**One-liner**

```sh
curl -fsSL https://raw.githubusercontent.com/noomz/sketchybar-theme-manager/main/install.sh | sh
```

Installs to `~/.local` by default (`STM_PREFIX` to change it). It never uses
`sudo`, and it never edits your shell rc files — it just prints the `PATH` line
if you need one.

**Homebrew**

```sh
brew install noomz/tap/sketchybar-theme-manager
```

**Manual**

```sh
git clone https://github.com/noomz/sketchybar-theme-manager.git
cd sketchybar-theme-manager
ln -s "$PWD/bin/stm" ~/.local/bin/stm
```

The script finds its bundled palettes and [items](#items) relative to its own
location, so a symlink works fine. The installer and the formula put them in
`share/stm/palettes` and `share/stm/bundles/items`.

---

## Quick start

```sh
stm adopt                     # make an existing bar themeable (slug: mine)
stm list                      # what's available
stm preview nord              # look before you leap
stm apply nord                # write it and reload SketchyBar
stm current                   # nord
stm restore pre-adopt         # undo back to the frozen tree
```

---

## Commands

| Command | What it does |
| --- | --- |
| `stm list` | List available themes; `*` marks the active one |
| `stm apply <theme>` | Apply a theme, then run `sketchybar --reload` |
| `stm current` | Print the active theme slug |
| `stm init [--format lua\|bash]` | Scaffold `./palettes` and `./stm.config.toml` |
| `stm add <theme> <palette-file>` | Install a local palette file into your palette directory |
| `stm preview <theme>` | Print a theme's colour table — writes nothing |
| `stm lint [<file>|<slug>]` | Validate a palette — writes nothing |
| `stm lint item:<name>` | Validate a bundled item — writes nothing |
| `stm install <spec>` | Fetch one HTTPS `.toml`, lint it, and store it — does not apply |
| `stm install item:<name>` | Install a bar item bundled with stm — offline (see [Items](#items)) |
| `stm install item:[host/]owner/repo@<sha>/<dir> [--trust]` | Fetch a remote item pinned to a commit and print every file; written only with `--trust` (see [Remote items](#remote-items)) |
| `stm update [item:<name>]` | Refresh installed palettes you have not edited, and re-check remote items at their recorded commit — never applies |
| `stm search [query]` | Search the theme catalog (metadata only; does not fetch palettes) |
| `stm login` | Store a catalog token (`0600`; never printed) |
| `stm logout` | Remove stored catalog credentials |
| `stm publish <spec>` | Register a palette URL with the catalog (not an upload) |
| `stm uninstall <slug>` | Remove a user-installed palette (`remove` is an alias) |
| `stm uninstall item:<name>` | Remove an installed item (`remove item:<name>` also works) |
| `stm doctor [theme]` | Diagnose the config: format, dialect, key coverage |
| `stm verify` | Check that stm touched only the files it owns |
| `stm import [<file>]` | Turn an existing colours file into a palette |
| `stm export <theme>` | Print a theme as canonical palette TOML |
| `stm adopt [slug]` | Make an existing bar stm-compatible (default slug: `mine`) |
| `stm backup [name]` | Snapshot stm-owned files (pass `--all` for the whole config dir) |
| `stm restore [name]` | Restore a snapshot (latest auto snapshot if the name is omitted) |
| `stm backups` | List snapshots |
| `stm menubar status` | Show smart menu-bar config, displays and ownership — writes nothing (see [Smart menu bar](#smart-menu-bar)) |
| `stm menubar refresh [--dry-run]` | Reconcile the menu bar with `[menu_bar] smart_notch` |
| `stm menubar restore [--dry-run]` | Put back the menu-bar values stm still owns |
| `stm help` | Show usage |
| `stm version` | Print the version |

## Options

| Option | Meaning |
| --- | --- |
| `--dir <path>` | SketchyBar config dir (overrides `$SKETCHYBAR_CONFIG_DIR`) |
| `--palette-dir <path>` | Palette directory to search |
| `--config <path>` | Path to `stm.config.toml` |
| `--format <f>` | Force `lua`, `bash` or `config-sh` instead of auto-detecting |
| `--lua-dialect <d>` | `flat`, `nested` or `auto` (default: auto-detect) |
| `--no-manifest` | Don't record a checksum baseline on apply |
| `--backup-each` | Keep a timestamped backup before each destructive write |
| `--no-backup` | Don't take an auto snapshot on apply (or adopt) |
| `--no-wire` | (`adopt`) Skip the Lua `colors.lua` wrap |
| `--no-layout` | (`adopt`) Skip the conservative layout scrape |
| `--reset-layout` | Delete then rebuild the generated layout overlay on apply |
| `--all` | (`backup`) Snapshot the whole config dir, not just stm-owned files |
| `--out <file>` | Write `export` output to a file |
| `--slug <slug>` | Name for the palette `import` creates |
| `--base <slug>` | Make the imported palette inherit from `<slug>` |
| `--no-reload` | Don't run `sketchybar --reload` after applying |
| `--dry-run` | Show what would change; write nothing |
| `--force` | Let `add` / `import` / `adopt` / `install` overwrite |
| `--allow-host <host>` | Permit one extra HTTPS host for `install` |
| `--registry <url>` | Catalog base URL (`https` only; default `https://stm.noomz.space`) |
| `--append-missing` | (bash) Append palette keys that `colors.sh` doesn't have |
| `--porcelain` | Machine-readable output for `list`, `preview`, `lint` and `search` |
| `-v, --verbose` | Extra detail on stderr |
| `-q, --quiet` | Suppress non-error output |
| `-h, --help` | Show usage |
| `-V, --version` | Print the version |

---

## How it works

A palette is a language-neutral TOML file. On `apply`, `stm` translates it into
whichever form your config actually uses.

### Lua configs → `colors_generated.lua`

`stm` writes a **new** file, `colors_generated.lua`, and **never touches your
`colors.lua` on apply**. The one exception is `stm adopt`, which may rename
`colors.lua` to `colors_user.lua` once and leave a tiny overlay wrapper behind.
The generated file is a plain Lua module:

```lua
-- Generated by stm (sketchybar-theme-manager). DO NOT EDIT.
-- theme: tokyo-night
-- name: Tokyo Night

return {
  bar_bg = 0x001a1b26,
  bar_border = 0xff292e42,
  black = 0xff1a1b26,
  -- ...
}
```

Values are unquoted Lua number literals, which is what SketchyBar wants.

#### Two Lua shapes

Real configs consume colours in one of two shapes, and `stm` detects which one
your `colors.lua` uses.

**flat** — a single table of colours. This is the default, and what you get if
your config merges the generated table into your own defaults.

**nested** — `bar` and `popup` become sub-tables and a `with_alpha` helper is
included:

```lua
local with_alpha = function(color, alpha)
  if alpha > 1.0 or alpha < 0.0 then
    return color
  end
  return (color & 0x00ffffff) | (math.floor(alpha * 255.0) << 24)
end

return {
  black = 0xff1a1b26,
  transparent = 0x00000000,
  -- ...
  bar = { bg = 0x001a1b26, border = 0xff292e42 },
  popup = { bg = 0xc01f2335, border = 0xff565f89 },
  with_alpha = with_alpha,
}
```

You need `nested` if your `colors.lua` returns the generated table *wholesale*:

```lua
local ok, generated = pcall(require, "colors_generated")
if ok and generated then
  return generated          -- <- nothing of yours survives, so the generated
end                         --    table must be the complete shape
```

In that arrangement a flat table would make `colors.popup.bg` and
`colors.with_alpha` nil and the bar would fail to load. `stm` detects the shape
from the sub-tables in your own `colors.lua`; override with `--lua-dialect`.

`with_alpha` is emitted from a fixed, built-in definition inside `stm`. It is
never read from a palette — palettes carry data only, so installing someone
else's theme can change your colours and nothing else.

### Bash configs → in-place swap in `colors.sh`

`stm` rewrites the value of each `export NAME=0x...` line whose name matches a
palette key, and leaves everything else exactly as it found it — indentation,
`export` or not, single or double quotes, trailing comments, and any variables
of your own:

```diff
-export RED=0xffed8796            # accent red
+export RED=0xfff7768e            # accent red
-  export BG2=0xff363a4f          # indented on purpose
+  export BG2=0xff24283b          # indented on purpose
 export ICON_FONT="Hack Nerd Font:Bold:16.0"
```

Before the first edit it saves `colors.sh.stm-backup`, once. That backup always
holds your original file; switching themes later never overwrites it.

Both writers are atomic: the new content is written to a temp file in the same
directory and moved into place, so an interrupted run can't leave you with half
a config.

---

## Wiring `colors_generated.lua` into your config

This is the part worth reading carefully.

`stm` is **additive**. Your `colors.lua` stays yours and stays authoritative;
the generated file is an optional overlay. You wire the two together with a
`pcall`:

```lua
-- ~/.config/sketchybar/colors.lua

local defaults = {
  black = 0xff1a1b26,
  white = 0xffc0caf5,
  red = 0xfff7768e,
  green = 0xff9ece6a,
  blue = 0xff7aa2f7,
  yellow = 0xffe0af68,
  orange = 0xffff9e64,
  magenta = 0xffbb9af7,
  grey = 0xff565f89,
  bg1 = 0xff1f2335,
  bg2 = 0xff24283b,
  bar_bg = 0x001a1b26,
  bar_border = 0xff292e42,
  popup_bg = 0xc01f2335,
  popup_border = 0xff565f89,
}

-- If stm has written a generated palette, overlay it. If not, nothing happens.
local ok, generated = pcall(require, "colors_generated")
if ok and type(generated) == "table" then
  for k, v in pairs(generated) do
    defaults[k] = v
  end
end

return defaults
```

Then keep using `require("colors")` everywhere, exactly as before.

**Why `pcall` and a separate file, rather than rewriting `colors.lua`?**

- Your config works on a **fresh clone**, before `stm` has ever run. There is no
  generated file, `pcall` fails, your defaults are used. Nothing breaks.
- Your config works if you **delete `colors_generated.lua`**. That's the reset
  button: remove the file and you're back to your own palette.
- Your **defaults stay in version control** and the generated file doesn't. Your
  theme choice is machine-local state, not something you have to commit.
- `stm` never has to parse or modify hand-written Lua, so it can't mangle
  a config it doesn't fully understand.

Credit where it's due: this fallback pattern was inspired by the mechanism in
[NoamFav/sketchybar](https://github.com/NoamFav/sketchybar).

`stm init` prints this snippet for you when it detects a Lua config.

### SbarLua

The generated file is an ordinary Lua module returning a table, so it works
directly under [SbarLua](https://github.com/FelixKratz/SbarLua):

```lua
local colors = require("colors_generated")
sbar.bar({ color = colors.bar_bg })
```

---

## Bringing your own theme, or your whole dotfiles

`stm` does not require your config to look like anyone else's. Three things,
all plain files in your own tree, cover the gap:

**A palette** says what the colours are. **`[mapping]`** says what *you* call
them. **A template** says how they should be written out. You need the first
one; the other two only when your config's shape differs from the built-in
writers.

### Start from what you already have

```sh
stm import                       # reads your colors.lua or colors.sh
stm doctor                       # what resolves, what doesn't
stm apply imported
```

`import` reads your existing colours file and writes a palette from it. Lua
nesting is flattened (`bar.bg` becomes `bar_bg`), and in a `colors.sh`
reference lines like `export ITEM_BG_COLOR=$SURFACE0` are resolved so the
palette carries real values. Anything it cannot read — a function, a
non-colour — is listed rather than dropped quietly.

If your config names its colours its own way, it may have none of the fifteen
canonical keys. Inherit them:

```sh
stm import --slug mine --base tokyo-night
```

`stm export <theme>` is the reverse, and round-trips exactly — that is how you
turn a config you like into a palette worth sharing.

### Adopt an existing bar

`import` only writes a palette. `adopt` finishes the job: freeze the tree,
import colours, scrape bar chrome / item slots into the same palette, wire a
Lua overlay if needed, write a minimal `stm.config.toml` when one is missing,
and apply.

```sh
stm adopt                # default slug: mine
stm current              # mine
stm apply nord           # bar colours change
stm restore pre-adopt    # whole tree back to the frozen original
```

Lua: if `colors.lua` does not already mention `colors_generated`, adopt
renames it to `colors_user.lua` and writes a tiny trusted wrapper as
`colors.lua`. `require("colors")` keeps working. stm will not rewrite that
wrapper again. `--no-wire` skips the rename.

Bash: no wrap. `colors.sh` is already the apply target. `sketchybarrc` stays
a shell script — adopt never rewrites rc to SbarLua.

Layout scrape is conservative and data-only. It never edits item files. If
nothing matches, the `[layout]` / `[items]` sections are omitted.

`--dry-run` prints every step and writes nothing. `--no-backup` skips the
snapshot; that is allowed and unwise.

### Inheriting

```toml
name = "Gruvbox Red"
slug = "gruvbox-red"
base = "gruvbox"

[colors]
red = "#ff0000"
```

Everything not named here comes from `gruvbox`. Chains are allowed; cycles,
self-inheritance and chains deeper than eight are refused.

### Transparency — `[alpha]`

How see-through your bar is depends on your wallpaper and your taste, not on
which theme you picked. But a palette has to put *some* alpha byte on
`bar_bg`, and the bundled ones use `00` — a fully transparent bar. Applied to a
config that wanted a visible one, that makes the bar disappear.

`[alpha]` separates the two. The theme supplies the hue, you keep the alpha:

```toml
[alpha]
bar_bg = "60"        # ~38% opaque
bar_border = "60"
popup_bg = "ee"
```

Values are exactly two hex digits. Keys you don't list keep whatever the
palette says.

### Bar chrome — `[layout]` and `[item_defaults]`

Opacity is `[alpha]`. Blur and corners are not. Bundled palettes are colour-only,
so mocha and nord do not carry bar chrome. Put chrome you want to keep across
`stm apply nord` in `stm.config.toml`.

```toml
[layout]
blur_radius = "30"
corner_radius = "12"   # 0 = square bar

[item_defaults]
corner_radius = "5"    # 0 = square items
```

`[layout]` uses the same keys and values as a palette `[layout]` table: enums
and small integers, with `blur_radius` and `corner_radius` in 0-256. Config
wins per key. A palette may still ship theme geometry such as `height`.
`[item_defaults]` is config-only. A palette that contains that table is refused.

`item.corner_radius` is not a bar field. `default_bar.lua` reads
`layout.item.corner_radius` via `sbar.default`. stm does not edit that file.

### Renaming — `[mapping]`

```toml
[mapping]
gray = "grey"              # my config says gray; the canonical key is grey
brand = "#ff0000"          # my config says brand; pin it to a literal
```

The left side is the name your config and templates use. The right side is
either a canonical key or a literal colour. An unresolvable right side is an
error, not a silent skip.

`[mapping]` is applied *after* a palette is validated, so it can rename keys
for your config but cannot supply keys a palette is missing. Use `base =` for
that.

### Templates

When neither built-in writer matches your layout, write the file yourself and
let `stm` fill in the colours. Drop `stm/templates/lua.tpl` or
`stm/templates/bash.tpl` into your config dir and it replaces the built-in
writer entirely.

```lua
-- {{name}} ({{slug}}), generated {{generated}}
{{with_alpha}}

return {
{{colors_lua}}
{{children_lua}}
  with_alpha = with_alpha,
}
```

| Placeholder | Expands to |
| --- | --- |
| `{{<key>}}` | any colour, after `[mapping]` |
| `{{name}}` `{{slug}}` `{{variant_label}}` `{{generated}}` | metadata |
| `{{colors_lua}}` / `{{colors_bash}}` | every colour, as Lua fields or `export` lines |
| `{{extras_lua}}` / `{{extras_bash}}` | the same, `[extras]` only |
| `{{children_lua}}` | the `bar` / `popup` sub-tables |
| `{{with_alpha}}` | stm's built-in helper |
| `{{bar_position}}` `{{bar_height}}` … | a single layout value |
| `{{layout_lua}}` / `{{items_lua}}` / `{{layout_bash}}` | generated layout blocks |

Only `{{identifier}}` with a lower-case identifier substitutes. Anything else
after `{{` is literal text, so a real Lua constructor like `{{1,2},{3,4}}`
passes through untouched. Write `{{{{` for a literal `{{`. An unrecognised
identifier is a hard error — a half-substituted config is worse than none.

A template is yours and is trusted: it may contain whatever Lua or shell you
like. A palette is not trusted, and the only thing it contributes to a render
is a value already validated as eight hex digits. `stm` never installs a
template from a palette or fetches one from the network.

The one other kind of code `stm` writes is an [item](#items). Items come from
the bundles shipped inside `stm` itself (`stm install item:<name>`), or from a
remote repository pinned to one commit, printed in full and installed only
with `--trust` (`stm install item:owner/repo@<sha>/<dir> --trust`, see
[Remote items](#remote-items)). A palette, the catalog and
`stm install <url>` can never carry item code.

### Proving it didn't touch anything else

```console
$ stm verify
OK — 69 files unchanged; stm touched only what it owns
```

Each `apply` records a checksum of every file in your config dir that `stm`
does not own. `verify` re-checks them and reports anything changed, added or
removed. That is the non-destructiveness promise made checkable rather than
merely stated. `--no-manifest` turns it off.

### Backup and restore

`apply` writes an automatic snapshot of stm-owned files (the generated colour
and layout overlays, plus `.stm-state`) into `.stm-backups/` before it changes
anything, and keeps the newest five. Named snapshots are never pruned.

```sh
stm backup --all working      # whole config dir: items, plugins, sketchybarrc
stm backup before-experiment  # stm-owned files only
stm backups                   # list
stm restore                   # newest auto snapshot
stm restore working           # that named snapshot (scope is recorded)
```

`--all` is how you freeze a bar that already works, before the first `apply`.
Restore follows the snapshot's own scope — there is no second `--all` flag.
`.git/` and `.stm-backups/` are never copied into a snapshot, and a symlink
that points outside the config dir is skipped.

### Layout and item positions

A palette may optionally declare bar chrome and which slot each item sits in.
Chrome that should survive a colour-only switch belongs in `stm.config.toml`
(`[layout]` and `[item_defaults]` above). `stm` writes a generated overlay and
**never edits your item files**.

```toml
[layout]
position = "top"
height = "32"
padding_left = "8"
sticky = "on"

[items]
apple = "left"
spaces = "left"
clock = "right"
battery = "right"
```

Values are data: enums (`top`/`bottom`, `on`/`off`, `left`/`right`/`center`)
and small integers. Unknown keys are an error. Bundled palettes stay
colour-only — item names are not universal.

Lua configs get `layout_generated.lua`:

```lua
local layout = {}
local ok, generated = pcall(require, "layout_generated")
if ok and type(generated) == "table" then
  layout = generated
end

sbar.bar({
  position      = (layout.bar and layout.bar.position) or "top",
  height        = (layout.bar and layout.bar.height) or 32,
  blur_radius   = (layout.bar and layout.bar.blur_radius) or 0,
  corner_radius = (layout.bar and layout.bar.corner_radius) or 0,
  color         = colors.bar_bg,
})

-- default_bar.lua: item corners, not the bar's
sbar.default({
  background = {
    corner_radius = (layout.item and layout.item.corner_radius) or 0,
  },
})

local function pos(name, default)
  if layout.position_of and layout.position_of[name] then
    return layout.position_of[name]
  end
  return default
end

sbar.add("item", "clock", { position = pos("clock", "right") })
```

Bash configs get `layout.sh` (`BAR_POSITION`, `BAR_BLUR_RADIUS`,
`ITEM_DEFAULT_CORNER_RADIUS`, `ITEM_CLOCK`, `ITEM_ORDER_LEFT`, …).
A palette `[layout]` is optional theme geometry. Config `[layout]` is chrome
that should persist. Applying a colour-only theme with no config `[layout]`
leaves an existing overlay in place. `stm apply --reset-layout <theme>` deletes
it, then writes it again from the current records. If `stm.config.toml` has
`[layout]` or `[item_defaults]`, the overlay comes back.

### Items

`stm` also ships ready-made bar items. They are code, not data, so they live
inside the `stm` release (`bundles/items/`) and are never downloaded:

| Item | Shows | Position |
| --- | --- | --- |
| `ai` | how much of your AI providers' quota is used: one segment each for Claude, Codex, Gemini, Antigravity, Grok and OpenRouter, coloured by use, each with its own popup. Needs [Agents Usage Bar](https://github.com/noomz/agents_usage_bar) | `right` |
| `battery` | battery level, coloured by level; a bolt on power | `right` |
| `clock` | the time | `right` |
| `compact` | compact mode: fits the other items beside the notch. It shrinks them and a `»` lists the ones it hides, keeps them whole and `‹` `›` pages through them, or shows one group per display with a pill per group to choose | `right` (fixed) |
| `cpu` | CPU load: a graph and a percentage, coloured by load | `right` |
| `date` | the date | `right` |
| `disk` | how full the startup disk is, coloured by use | `right` |
| `expand` | experimental: a click asks your left items to hide, so compact can use that room on a display with no notch | `left` |
| `mem` | memory in use: a graph and a percentage, coloured by memory pressure | `right` |
| `menubar` | nothing: a hidden hook for [Smart menu bar](#smart-menu-bar) | `right` |
| `net` | the network link: Wi-Fi, Ethernet, VPN or offline | `right` |
| `netspeed` | download and upload rates: graphs and numbers | `right` |
| `spotify` | what Spotify is playing; a popup with the cover and playback controls | `center` |
| `tailscale` | whether Tailscale is up, your IP and exit node; a popup listing this device and its peers | `right` |
| `tokens` | how many tokens your AI tools used today, coloured green to red as the day goes on, with a flash on a burst; a popup per provider. Needs [Agents Usage Bar](https://github.com/noomz/agents_usage_bar) | `right` |

```console
$ stm install item:tailscale
installed item:tailscale -> ~/.config/sketchybar/items/stm/tailscale.lua
```

Then load stm's items once from your own config (for example at the end of
`items/init.lua`):

```lua
require("items_generated")
```

`stm doctor` warns while that line is missing and an item is installed.

`install item:<name>` takes a bundled name only — no path, URL or `@ref` — and
never touches the network. It writes only stm-owned files:

| File | What it is |
| --- | --- |
| `items/stm/<name>.lua` | the item |
| `plugins/stm/<name>.sh` | its plugin script (`0755`), if it has one |
| `items_generated.lua` | loader for every installed item — do not edit |
| `~/.config/stm/items` | item ledger (`$XDG_CONFIG_HOME/stm/items`) |

A remote item (below) also keeps its reviewed manifest as
`items/stm/<name>.toml`.

Your own items, plugins, `init.lua` and `sketchybarrc` are left alone. Items
need a Lua config; a shell bar is refused. The SketchyBar item is always
named `stm.<name>` (`netspeed` adds `stm.netspeed.up`, `stm.netspeed.rates`
and `stm.netspeed.pill`; `ai` is a hidden `stm.ai` that drives one segment per
provider, `stm.ai.<provider>`, with `stm.ai.<provider>.icon` and
`stm.ai.<provider>.pill` as its shape needs; `compact` adds the chevron
`stm.compact` and its popup rows, with `mode = "page"` the arrows
`stm.compact.prev` and `stm.compact.next`, and with `mode = "groups"` one pill
per group per display slot, `stm.compact.<group>.<display>`, plus the `all` pill
`stm.compact.toggle`; `expand` is `stm.expand`; `tokens` adds the popup rows
`stm.tokens.row.*`). These files are kept out of the `verify` baseline and go
into the owned `backup`.

**Colours** come from the active palette, so `stm apply <theme>` recolours the
item on reload. `apply` also regenerates `items_generated.lua`.

**Options** go in `stm.config.toml`, one key per option. An unknown key or
value is an error.

```toml
[item.tailscale]
exit_node = "on"   # on | off  — show the exit node
peers = "on"       # on | off  — show online/total devices, this one included
ip = "on"          # on | off  — show this machine's Tailscale IP
click = "popup"    # popup | app
icon = "text"      # text | nerd | app
# shape = "plain" # plain | pill | split — leave out to let the theme decide
```

**Position** is the palette's `[items]` slot for `stm.<name>`, else the item's
default (the table above):

```toml
[items]
stm.tailscale = "left"
```

**Themes can set options too.** A palette may carry the same `[item.<name>]`
tables, so switching theme can change how an item looks, not just its colours:

```toml
# ~/.config/sketchybar/palettes/my-kanagawa.toml
name = "My Kanagawa"
slug = "my-kanagawa"
base = "kanagawa-wave"

[colors]
red = "#e46876"

[item.tailscale]
icon = "nerd"
shape = "pill"
```

For each option, `stm.config.toml` wins, then the theme, then the item's
default — so leave an option out of your config if you want themes to decide
it. A theme without the option falls back to the default; the previous theme's
choice never lingers. `base =` inherits a parent's item options key by key.

A theme is someone else's file, so its options are checked the same way but
fail softly: an unknown key or value is a warning and is ignored, and `apply`
still succeeds. A theme never installs an item. If it names one you have not
installed, `apply` says so — `note: item:tailscale not installed (stm install
item:tailscale)` — and does nothing else; an item stm does not ship is noted as
such.

Bundled palettes stay colour-only — no `[layout]`, `[items]` or
`[item.<name>]` — so a theme that reshapes items is your own palette that
inherits one with `base =`, as above.

**Shape** is how an item is drawn. Every bundled item that offers a `shape`
option means the same three things by it, so one theme can reshape them all:

| `shape` | Looks like | Drawn as |
| --- | --- | --- |
| `plain` | `<icon> <text>` | stm adds no background (your `sbar.default` applies) |
| `pill` | `[ <icon> <text> ]` | one item on `bg1` |
| `split` | `[<icon>] [<text>]` | the icon on its own sub-item, `stm.<name>.icon`, filled with the item's accent or state colour, icon in `black`; the text on `bg1` |

The icon part of `split` is always left of the text, and clicking either part
does the same thing. Corner radius, height and padding come from your own
`sbar.default`, except that `split` zeroes the text part's left background
padding so the two parts sit one icon padding apart. `tailscale` defaults to
`plain`, which draws exactly what it did before shapes existed; `netspeed`
offers only `plain` and `pill` and defaults to `pill`; every other item
defaults to `split`.

The tailscale state colour is green when Running, yellow when Starting or
NeedsLogin, red when Stopped, and grey when the CLI is missing or `tailscale
status` does not answer within about three seconds. It looks for the CLI in
`/usr/local/bin`, the Tailscale app, `/opt/homebrew/bin`, then `PATH`;
`$STM_TAILSCALE` overrides that. `jq` is used when present, else `plutil`.

`icon` picks the icon: `text` is `TS`; `nerd` is the Nerd Font glyph
nf-md-dots_grid (Nerd Fonts have no Tailscale logo, so it needs a Nerd Font as
the icon font); `app` shows the Tailscale app's own icon, from the standalone
build or the App Store one, and falls back to `TS` when neither is installed.
The app icon keeps its colours, so with `icon = "app"` the state colour goes on
the label; with every label field off, a Running item has no label to colour.
With `shape = "split"` the state colour is the icon part's background instead,
for every `icon`, and an empty label hides the text part.

The other items' options, besides `shape`:

```toml
[item.clock]
hours = "24"     # 24 | 12  — 14:05 or 02:05 PM
seconds = "off"  # off | on — 14:05:09

[item.date]
format = "iso"   # iso | short — 2026-10-01 or Thu 01 Oct

[item.net]
label = "type"   # type | ip — Wi-Fi, Ethernet, VPN, offline; or the local IPv4 address

[item.spotify]
cover = "on"     # on | off — download the album cover for the popup
narrow = "right" # right | center | always — where to sit on a narrow screen

[item.netspeed]
view = "unified" # unified | separate — one graph for both rates, or one item each

[item.ai]
icon = "tag"        # tag | image — a text tag, or a provider image (below)
claude = "auto"     # auto | worst | 5h | 7d | sonnet | opus | windows | cost | off
codex = "auto"      # auto | worst | 5h | weekly | windows | cost | off
gemini = "auto"     # auto | worst | off
antigravity = "auto" # auto | worst | off
grok = "auto"       # auto | billing | off
openrouter = "auto" # auto | balance | quota | off
claude_accounts = "merged" # merged | split — one Claude segment, or one per account
codex_accounts = "merged"  # merged | split — the same for Codex
account_label = "short" # short | name | off — the account in front of a split segment
percent = "used"    # used | left — the share used, or 100 minus it
period = "on"       # on | off — the window after the number (" 7d")
reset = "off"       # off | on — the time to the window's reset after it

[item.tokens]
scale = "500m"      # 100m | 250m | 500m | 1b — the day's total that reads fully red
pulse = "1m"        # off | 250k | 500k | 1m | 5m — tokens per minute that flash the item
```

`ai` reads [Agents Usage Bar](https://github.com/noomz/agents_usage_bar), a
separate menu-bar app that polls your AI providers. Every minute the plugin
runs `aub usage --json` once, which reads the app's cache: stm makes no network
call and never reads a token, a key or the keychain, and it never runs
`aub --live`. It looks for `aub` in `~/.local/bin`, then inside the app in
`/Applications` and `~/Applications`, then `PATH`; `$STM_AUB` overrides that.
The JSON is read by one `osascript` (JavaScript) run, so nothing else needs
installing.

Each provider gets its own segment, always in the order Claude, Codex, Gemini,
Antigravity, Grok, OpenRouter from left to right, wherever the item sits. A
segment starts with a text tag — `CL`, `CX`, `GE`, `AG`, `GK`, `OR` — not a
logo, coloured by that provider's most used window: green, yellow from 50%,
red from 80% (the bands Agents Usage Bar uses). Click a segment, or its tag,
for its own popup.

stm ships no logos. With `icon = "image"`, each segment shows, first match
wins:

1. your own PNG, `icons/ai/<provider>.png` in your SketchyBar config folder
   (eg `~/.config/sketchybar/icons/ai/claude.png`), where `<provider>` is
   `claude`, `codex`, `gemini`, `antigravity`, `grok` or `openrouter`. Any
   square size works; it is drawn about 13 pt tall. It must be a plain file
   named exactly that (lower case, `.png`), not a symlink.
2. the installed app's icon: Claude for `claude`; Codex, then ChatGPT for
   `codex`; Antigravity for `antigravity`. Gemini, Grok and OpenRouter have
   no app.
3. the text tag.

The lookup runs when the bar reloads and when the Mac wakes, so reload the bar
(`sketchybar --reload`) after adding or removing a file. An image keeps its own
colours, so with `plain` and `pill` the provider's colour goes on the segment's
text instead; with `split` it stays behind the image.

One key per provider picks what its segment shows, or `off` for no segment at
all:

| Value | Shows |
| --- | --- |
| `auto` | the first metric after it in the list above (`worst`, `billing` or `balance`), and no segment while the provider has nothing to show — not signed in, or not in Agents Usage Bar |
| `worst` | the provider's most used window across its accounts, eg ` 76% 7d` (Codex's weekly window is `wk`; Antigravity's is `5h` or `7d`) |
| `5h` `7d` `sonnet` `opus` | that Claude window, the highest across accounts: ` 41% 5h`, ` 79% 7d`, ` 12% 7d-s`, ` 62% 7d-o` |
| `5h` `weekly` | that Codex window: ` 3% 5h`, ` 14% wk` |
| `billing` | Grok's billing window, eg ` 41%` |
| `quota` | the share of OpenRouter credit used, eg ` 96%` |
| `windows` | the 5h window over the 7d (Codex: weekly) one of the most used account, stacked in your label font 3 points smaller |
| `cost` | today's spend: `$4.20` under $10, then `$126`, then `$12k` |
| `balance` | OpenRouter's credit left: `$5.95` under $1000, then `$1500`, then `$12k` |

With `claude_accounts = "split"` (or `codex_accounts`), that provider gets one
segment per account that has windows, up to four, each with the provider's
metric for that account alone. Each provider is set on its own, so Claude can
split while Codex stays merged. Its popup lists that account's windows, under
a head with the account's full name and spend; the fourth segment's popup
counts any accounts left over. Gemini, Antigravity, Grok and OpenRouter have
no accounts and always keep one segment.
`account_label` sets what goes in front of each account's number:

- `short` (default): the shortest prefix, one to three letters, that no other
  account of that provider starts with, in capitals: `personal` and `work`
  give `P 79% 7d` and `W 33% 7d`; `pro` and `plus` give `PR` and `PL`. When
  two names share their first three letters (`work`, `work2`), every account
  of that provider gets its initial and segment number instead: `W1`, `W2`.
- `name`: the account's name, cut to 8 characters: `personal 79% 7d`.
- `off`: nothing; the popup still names the account.

Three more keys shape the number, merged or split. `percent = "left"` shows
what is left (100 minus the share used) on the bar, the stacked lines and the
popup bars; the colours still follow the share used, so red still means
nearly spent. `period = "off"` drops the window after the number (` 7d`,
` wk`); the stacked `windows` lines keep theirs. `reset = "on"` adds the time
until that window resets: `43m`, `2h13m`, `3d4h`, `0m` once it has passed,
`--` when Agents Usage Bar does not say. `cost` and `balance` are amounts, so
none of the three changes them, and `windows` has no room for a reset.

A metric you set yourself always shows: `sign in` when the provider is signed
out, `--` when there is no value for it. The data is only as fresh as the
app's polling (every 5 minutes by default): when the cache is more than 15
minutes old, every segment keeps its value but turns grey and the popups say
`stale`. With the app not running and no cache, the first segment shows `--`
and the rest hide; without `aub` it shows `no aub`. With every key `off` there
is nothing on the bar and `aub` is never run.

A popup starts with the provider's spend and tokens today and the time of the
data. Then, per account, a row with the account's spend (`no limit` for an
account without windows) and one row per window — a usage bar, the use and the
time to reset. Gemini lists its models. Antigravity lists each model group's
5h and 7d window, and the bar shows the fullest of those with `5h` or `7d`
after the number. Grok adds the credit used out of its limit, and OpenRouter
shows the credit used and left and its limit. The last
row opens Agents Usage Bar (or its download page when `aub` is missing).
Ollama Cloud has no segment.

`tokens` reads the same Agents Usage Bar cache, the same way as `ai` (one
`aub usage --json` and one `osascript` a minute, never `--live`, the same
`aub` lookup and `$STM_AUB`), and adds up today's tokens over every provider
that reports a count. The label is that total: `999`, then `25.8K`, `255.7M`,
`1.2B`. The icon is the Nerd Font glyph nf-md-counter. Its colour runs from
green at no tokens to yellow at half of `scale` and red at `scale`, blended in
between, so a slow day stays green and a heavy one turns red by evening.

The time of the data is when Agents Usage Bar last polled: the newest poll
time of the providers that report a count (not when `aub` ran). Going grey
when stale and the burst flash need Agents Usage Bar 0.1.31 or later,
which prints that poll time per provider; with an older one `tokens` shows
the total and its colour only, never goes stale, and has no rate.

Each time Agents Usage Bar takes a new sample, `tokens` works out the rate
since the one before: the tokens added per minute over the providers that
had a count both times. When that reaches `pulse` the colour flashes once,
brighter and back, in under a second. The first sample after the bar loads
has no rate; when a count goes down (the day rolled over) the rate is 0. The
previous sample is kept in the bar's memory only, so a reload starts over.
A reply older than the one shown is ignored.

Click the item for its popup: the total and the time of the data, one row
per provider, most tokens first, and the last rate (`1.3M/min`, or `--`).
When the newest poll is more than 15 minutes old the item turns grey, keeps its
number and never flashes; the popup says `stale`. With no counts it shows
`--`, and without `aub` it shows `no aub`.

`battery` reads `pmset`: green, yellow at 30% and below, red at 15% and below,
green with a bolt on power. Only the Mac's own battery counts, so on a desktop
(with or without a UPS) the item hides.

`clock` and `date` are drawn by the bar's own Lua, with no plugin script, and
redraw only when the text changes. Their accents are `yellow` and `blue`.

`net` cannot show the Wi-Fi name: macOS hides it from processes without
Location Services, which bar scripts are. It shows the link carrying the
default route instead — `magenta` while online, `red` offline. A VPN shows only
when it takes the default route (a full tunnel, such as a Tailscale exit node);
a split tunnel shows the physical link.

`spotify` updates when Spotify reports a change, and every 10 seconds. It never
starts Spotify, and hides while nothing is playing or paused. Click it for the
popup: cover, title, artist, album, and shuffle, back, play/pause, next and
repeat. The cover is downloaded only from Spotify's image host
(`i.scdn.co`), into your own temp folder; `cover = "off"` never downloads.
Its control glyphs are Nerd Font glyphs. A long title scrolls within 24
characters instead of growing into the items beside it. On a narrow main
display (under 1800 points wide — a laptop screen) a centred `spotify` moves
to the left end of the right items, its popup aligned right, and returns to the centre on a
wider one; the main display decides for every display the bar is on.
`narrow = "always"` puts it there on every display, whatever the width.
`narrow = "center"`, or a position of your own in `[items]`, keeps it put.

`cpu`, `mem`, `disk` and `netspeed` read stock macOS tools only, with no
helper to compile and nothing left running between updates. Their labels keep
a steady width: it changes only when the number of characters does, measured
from your own label font (any font; the width assumes a monospaced one).

`cpu` runs `iostat` every 2 seconds for a one-second sample of user + system
load. Its graph is green, yellow from 30%, orange from 60% and red from 80%;
the icon is `orange`.

`mem` shows the memory in use (100% minus the free percentage
`memory_pressure` reports), every 5 seconds. The graph takes the kernel's own
pressure level: green normal, yellow warning, red critical. The icon is
`blue`.

`disk` shows how full the Data volume is (the one your files are on), from
`df` every minute: green, yellow from 80%, red from 90%.

`netspeed` follows the link carrying the default route, as `net` does, and
measures it over one second every 2 seconds with `netstat`. Download is
`blue`, upload `magenta`; rates are in bytes per second, base 1000 (`999B`,
`56K`, `12M`, `1G`). The graphs are logarithmic, so 1 KB/s and 100 MB/s both
show. `view = "unified"` draws one graph with the upload line over the filled
download area, and both rates stacked beside it in your label font 3 points
smaller; `view = "separate"` draws a download item and an upload item, each
with its own graph. A VPN that does not take the default route is not counted
on its own, and an interface that resets its counters shows `--` once.

Whatever cannot be read shows `--`: `cpu` and `mem` then add nothing to the
graph, and the `cpu` graph and the `disk` icon turn grey.

#### Compact mode

On a MacBook with a notch the bar's right half is short: the notch takes the
middle, and stm items run under it and into your own items. `item:compact`
fits them into the room each display has:

```console
$ stm install item:compact
```

Installing it turns compact mode on; `stm uninstall item:compact` turns it off
and every item goes back to its full form. Every 30 seconds, and when a display
is added, removed or switched and when the Mac wakes, it measures the bar: the
room from the notch's right edge (or, on a display without a notch, the end of
the left items) to the bar's right edge, minus your own right items. stm never
changes your items; it only counts them. When the bar shows on several displays
at once, the tightest one decides, because an item looks the same everywhere. A
closed lid takes the built-in screen out.

When the items do not fit, they step down, one form at a time:

| Form | Looks like |
| --- | --- |
| `full` | the item as usual |
| `short` | a shorter label, or none |
| `icon` | the icon alone |
| `hidden` | not drawn; listed behind `»` |

Every item drops to `short` before any drops to `icon`, and to `icon` before
any is hidden. Within one step, `low` priority items go first, then `normal`,
then `high`, starting with the item farthest from the right edge. An item grows
back only when it would still fit with 24 points to spare, so the bar does not
flicker. While anything is hidden a `»` shows left of the stm items; click it
for the list of hidden items.

Each item offers the forms it can draw, and a `priority` option — `pin`,
`high`, `normal` or `low` — that `stm.config.toml` or a theme may set like any
other option. `pin` never leaves `full`.

| Item | `short` | `icon` | Default priority |
| --- | --- | --- | --- |
| `clock` | the time without the icon | — | `pin` |
| `battery` | — | the icon | `high` |
| `ai` | — | the tags, every segment at once | `normal` |
| `date` | the day of the month | the icon | `normal` |
| `tailscale` | — | the icon | `normal` |
| `cpu`, `mem` | the icon and the graph | — | `low` |
| `disk`, `net`, `tokens` | — | the icon | `low` |
| `netspeed` | the graphs | — | `low` |
| `spotify` | 12 characters | the icon | `low` |

```toml
[item.battery]
priority = "pin"   # pin | high | normal | low
```

Shrinking is the default. Set `mode = "page"` to keep every item whole and
page through them instead:

```toml
[item.compact]
mode = "page"   # shrink | page | groups
```

| Mode | When the items do not fit |
| --- | --- |
| `shrink` | items step down `full` > `short` > `icon` > `hidden`; `»` lists the hidden ones |
| `page` | items are `full` or `hidden`, never `short` or `icon`; `‹` `›` choose which ones show |
| `groups` | nothing is shrunk: each display shows one group of items, and a pill per group chooses which |

In `page` mode the bar shows as many items as fit, counted from the right
edge, and hides the rest. At least one item always shows, even one wider than
the room. While an item is hidden, `‹` and `›` show at the right end of the
bar, where they stay put however many items show: `‹` slides the shown items
one item to the left, `›` one item to the right. One click moves one item. At the end of the list that arrow turns grey and a
click on it does nothing. A `pin` item always stays in the bar; `high`,
`normal` and `low` mean nothing here, and the `»` is not used. The place you
paged to is kept when the bar reloads or a display changes.

A click on the bare bar, between two items, can make SketchyBar draw the bar
over its own items, so the bar looks empty (seen with SketchyBar 2.24 on
macOS 27). `compact` puts the items back on top every time it runs, in either
mode: within 30 seconds, and at once on the next click on `‹` or `›`.

#### Widget groups (`mode = "groups"`)

`groups` answers a different question than the other two modes. It does not
deal with items that are too wide; it decides *which items a display shows at
all*, so two displays can show different sets. Define the sets in
`stm.config.toml`:

```toml
[groups]
work  = "cpu, mem, disk, front_app"
media = "spotify, volume"
```

Names are bar items: an installed stm item by its bare name (`cpu` becomes
`stm.cpu`), or one of your own by its full name. One group per item — an item
listed in two groups is refused, because a display cannot choose both. An
installed item on the right that you list in no group shows with every group;
`apply`, `install` and `doctor` name it, in case you forgot it. Group
names are lower-case `[a-z][a-z0-9_-]`, at most 8 groups, at most 16 items
each. `compact` cannot be a member: it is the selector itself.

Each display gets one pill per group, at the right end of its bar, so the
pills stay put when you switch groups. The active group's pill is white with a box; the others are grey without one. A pill click
puts that display on that group: the group's members are put on the display and
every other member is taken off the bar. An installed stm item goes as a whole,
with its icon and other parts, and stays hidden through its own updates. One of
your own items is hidden with `drawing=off`, so a script of yours that sets
`drawing=on` shows it again until the next reload. List each part
of your own items, and the same goes for a part of an stm item listed without
the item itself, such as `stm.ai.claude.0`. The choice is remembered per display,
so a reload keeps it, and a display that has no choice yet — or whose group was
renamed away — gets the first group in the order you wrote them. Only the
displays your bar is on take part: with `display = "main"` the other displays
get no pill and claim no group, so no member is moved to a display with no bar.

Left of the pills sits one more pill, `all`. A click on it ungroups the bar:
every group shows on every display, `all` gets the box and the group pills go
grey. Click `all` again, or any group pill, to group the bar again; each
display goes back to the group it had (or to the one you clicked). `all` acts
on every display at once, and a reload keeps it. `toggle` is reserved and
cannot be a group name.

Nothing is measured in this mode: a group that is wider than the bar is clipped
by SketchyBar, so keep each group inside one display's width. `pin`/`high`,
`normal` and `low` mean nothing here, the `»` and the `‹` `›` arrows are not
used, and a display change costs `sketchybar --query displays`, one query of `stm.compact` and `--query bar` — a pill
click asks the bar nothing.

```toml
[item.compact]
mode = "groups"

[groups]
work  = "cpu, mem"
media = "spotify"
```

Leaving the mode — `mode = "shrink"`, `mode = "page"`, or `stm uninstall
item:compact` — puts every item the groups had claimed back on every live
display, and turns back on only what the groups had hidden.

The notch comes from macOS (`NSScreen`, one `osascript` run); widths come from
`sketchybar --query`. Measured widths are kept in your own temp folder, so the
first fit after a reload may take a second run. A centred `spotify` is not
counted until `narrow` moves it to the right. While an item is hidden its plugin
does not run (`ai`, `battery` and `spotify` excepted); it runs as soon as the
item shows again. The `cpu`, `mem` and `netspeed` graphs therefore skip the time
they were hidden. `stm.compact` has a fixed
position: a theme's `[items]` slot for it is an error.

#### Expander (experimental)

`item:expand` is a left-side toggle. A click fires the `stm_expand` event with
`STM_EXPAND` set to `on` or `off`. stm never hides another item. Left items
that should yield, such as workspace `space.*` items, subscribe in your own
file. Compact mode hears the event and refits from the new edges. The extra
room appears on a display with no notch. A notched built-in is bounded by the
notch, not by the left items.

```console
$ stm install item:expand
```

The toggle starts `off` and does not fire on load, so items start shown. There
is no plugin. Compact counts `stm.expand` as a foreign item and never hides it.
`shape` is `plain` or `pill` (default `plain`).

In your own `spaces.lua` (stm does not edit this file), subscribe and hide your
spaces again on each refresh while expanded. Returning early is not enough: a
script already running at the click can still turn a space back on, and only the
next refresh hides it again, so keep that refresh on a regular tick. Declare
`refresh` first. Do not subscribe on a `space.*` you hide: SketchyBar skips
events on hidden items unless `updates` is true, so use an item that stays
subscribed, such as one you already run `refresh` from:

```lua
sbar.add("event", "stm_expand")

local expand_on = false

local function hide_spaces()
  sbar.set("space.1", { drawing = false })
  sbar.set("space.2", { drawing = false })
  -- every space.* you own
end

local function refresh()
  if expand_on then
    hide_spaces()
    return
  end
  -- set drawing as you already do
end

local hold = sbar.add("item", "spaces_expand_hold", {
  drawing = false,
  updates = true,
})
hold:subscribe("stm_expand", function(env)
  expand_on = env.STM_EXPAND == "on"
  refresh()
end)
```

| Command | What it does |
| --- | --- |
| `stm lint item:<name>` | Check a bundled item — writes nothing |
| `stm install --force item:<name>` | Reinstall, e.g. after `doctor` says an update is available |
| `stm uninstall item:<name>` | Remove its files and ledger row, regenerate the loader |

### Remote items

An item can also come from someone else's repository. It is code from the
internet, so every remote install is pinned, reviewed and explicit:

```console
$ stm install item:alice/bar-items@0123456789abcdef0123456789abcdef01234567/widgets/weather
remote item:weather
  source  github.com/alice/bar-items/widgets/weather
  commit  0123456789abcdef0123456789abcdef01234567
  tree    sha256:…

==> item.toml (https://raw.githubusercontent.com/alice/bar-items/0123…/widgets/weather/item.toml) <==
…every file, in full…
stm: item:weather not installed: review the source above, then rerun with --trust to install exactly these bytes
$ stm install item:alice/bar-items@0123456789abcdef0123456789abcdef01234567/widgets/weather --trust
```

- **Spec.** `item:[<host>/]<owner>/<repo>@<sha>/<bundle-dir>`. The host is
  `github.com` (the default), `gitlab.com` or `codeberg.org`; `--allow-host`
  does not apply. The ref is a full 40-hex commit SHA — branches, tags and
  short SHAs are refused, as are a `.git` suffix and GitLab subgroups. The last
  part of `<bundle-dir>` is the item name and must equal the manifest `name`.
  A bare `item:<name>` stays bundled-only, and a remote item may not take the
  name of a bundled one.
- **Fetch.** `item.toml` first, from the raw URL at that commit, then exactly
  the files it lists (`item.lua`, optionally `plugin.sh`). Every redirect is
  refused. Each file is at most 64 KiB (192 KiB per bundle) and must be valid
  UTF-8; NUL, control (C0, DEL, C1, raw or encoded) and bidi-override bytes
  are refused before anything is printed. UTF-8 text such as Thai or emoji is
  fine. Nothing fetched runs.
- **Review.** Every file is printed to stdout with the canonical source, the
  commit and the tree hash — no pager, no prompt, the same on a terminal or a
  pipe, and `--quiet` does not hide it. Without `--trust` nothing is written
  and `stm` exits `4`. `--dry-run` prints the same review and exits `0`.
  With `--trust`, `stm` writes exactly the bytes it printed. `--trust` counts
  for that one install only; there is no allowlist.
- **Files.** As for a bundled item, plus the reviewed manifest at
  `items/stm/<name>.toml`, which `apply` and `doctor` read (offline) instead of
  a bundle. The ledger row records the source (`host/owner/repo/dir`), the
  tree hash and the commit.
- **Replacing.** Same source, new commit: `--force --trust`, which also prints
  a `diff -u` against the installed files. A different source with the same
  name is refused even with `--force`; uninstall the old one first. An
  installed file that would not pass the fetch byte check is not printed in
  the diff; a `not shown` line names it instead.
- **Dirs.** `items/`, `items/stm`, `plugins/` and `plugins/stm` must be real
  directories (the config dir itself may be a symlink). They are checked
  before the fetch, again after it, and before each file is written. A
  process running as you that swaps one for a symlink in the instant between
  that last check and the rename can still win; stm does not guard against
  your own account.

`stm update` refreshes what the ledgers recorded and never applies or reloads:

- Each installed palette is fetched again from its recorded URL, linted, and
  replaced only if your copy still matches the recorded hash; a file you
  edited is left alone and reported. A palette whose URL names a commit is
  pinned: different bytes there are an integrity error (exit `1`). Rows on a
  custom `--allow-host` host are skipped with a note. Each file is checked
  against its recorded hash again after every fetch, just before it is
  written, so an edit made while `update` runs is kept. The new palettes and
  the ledger are written as one unit: if the ledger cannot be written, the
  previous palette bytes are put back.
- `stm --dry-run update` fetches and checks the same way and reports
  `would update` for each palette, but writes nothing.
- Each remote item is fetched again at its recorded commit. The same tree is
  `unchanged`; a different tree is printed and refused (exit `1`), and nothing
  is written. `update` never moves an item to a new commit — install that
  commit with `--force --trust`. A bundled item is skipped with
  `stm install item:<name> --force`.
- `stm update item:<name>` checks only that item.
- An item ledger row that `stm install` could not have written (bad name,
  source or ref) is reported as an invalid ledger row and never printed or
  fetched; `update` and `doctor` exit non-zero.

### Smart menu bar

On a notched Mac, a bar at the top has to share the screen with the notch and
the native menu. Smart menu bar is opt-in. When a top bar is on a display with a
confirmed notch, stm sets the macOS menu bar to hide only in full screen, and
moves the bar below the native menu.

```toml
# stm.config.toml
[menu_bar]
smart_notch = "on"
```

```console
$ stm install item:menubar
$ sketchybar --reload
$ stm menubar status
```

`item:menubar` is a hidden item that runs `stm menubar refresh` at every config
load, on `display_change` and on `system_woke`. It works in Lua configs only. In
a bash config, run `stm menubar refresh` yourself after a display change. Run it
as well after you change `--bar display=` by hand, because that sends no event.

**What to expect:**

- The macOS menu bar setting is system-wide, so it changes for every display.
- One offset applies to the whole bar. With mixed displays, stm uses the largest
  clearance, so a display without a notch can get a few extra points of space.
- When no top bar is on a notched display, stm restores the values it still
  owns. A bar at the bottom is never touched.
- If a display cannot be read, stm warns and writes nothing. It does not treat
  an unknown display as one with no notch.
- If you change a value after stm set it, stm reports a conflict and keeps your
  value.
- With `topmost` off, app windows sit above the bar and take its clicks. stm
  does not change window gaps, so leave room in your window manager.

`stm.config.toml`, your bar files and your window manager config are never
rewritten. Originals are kept in
`${XDG_STATE_HOME:-$HOME/.local/state}/stm/menubar.state`.

**Supported systems.** This was tested on macOS 27 only, on one physical notched
Mac and in a VM. stm does not check the macOS version, and the preference keys
are undocumented. On other releases, start with `stm menubar refresh --dry-run`
and check the result with `stm menubar status`.

**To turn it off**, set `smart_notch = "off"`, then run `stm menubar refresh`.
This restores the values stm still owns. Then remove the hook:

```console
$ stm uninstall item:menubar
```

**To recover**, run `stm menubar restore`. It restores every value stm still
owns, whatever the config says, and deletes the state only after it verifies the
result. If `smart_notch` is still `on`, the next refresh applies the values
again, and stm warns you about this. If stm is gone, read the originals from the
state file, then choose **System Settings > Menu Bar > Automatically hide and
show the menu bar**. To reset the bar, reload SketchyBar.

### Config formats

| Detected | Behaviour |
| --- | --- |
| `colors.lua` or any `.lua` | writes `colors_generated.lua` |
| `colors.sh` | rewrites value lines in place |
| `config.sh` and nothing else | writes `config-examples/<theme>.sh` and prints the `source` line to add |

The third is for configs built around sourcing a snippet. Nothing existing is
modified at all — you point one `source` line at the generated file.

---

## Configuration

`stm.config.toml` is optional — the defaults are usually right.

```toml
sketchybar_dir = "~/.config/sketchybar"
format = "auto"          # auto | lua | bash | config-sh
lua_dialect = "auto"     # auto | flat | nested
palette_dir = "~/.config/sketchybar/palettes"
default_theme = "tokyo-night"

[output]
lua = "colors_generated.lua"     # a bare filename, inside the config dir
bash = "colors.sh"
template_dir = "stm/templates"

[mapping]
gray = "grey"

[alpha]
bar_bg = "60"            # keep my bar 38% opaque whatever the theme says

[layout]
blur_radius = "30"
corner_radius = "12"

[item_defaults]
corner_radius = "5"

[notes]
tokyo-night = "Matches my Ghostty theme"
```

`[output]` values are bare filenames and are validated as strictly as a theme
name: no paths, no leading dot, restricted charset, and `stm` refuses to be
pointed at your own `colors.lua` or at its own state files.

**Where `stm` looks for it**, first match wins:

1. `--config <path>`
2. `$STM_CONFIG`
3. `./stm.config.toml`
4. `<sketchybar_dir>/stm.config.toml` — next to the config it describes, so it
   travels with your dotfiles
5. `$XDG_CONFIG_HOME/stm/stm.config.toml` (or `~/.config/stm/stm.config.toml`)

**How the SketchyBar directory is resolved**, first match wins:

1. `--dir <path>`
2. `$SKETCHYBAR_CONFIG_DIR`
3. `sketchybar_dir` from the config file
4. `$XDG_CONFIG_HOME/sketchybar`, else `~/.config/sketchybar`

**Where palettes are searched**, in order — the first directory that has a
given slug wins, so your own palettes shadow the bundled ones:

1. `--palette-dir <path>` (when given, it is the only user directory consulted)
2. `$STM_PALETTE_DIR`
3. `palette_dir` from the config file
4. `<sketchybar_dir>/palettes`
5. the palettes bundled with `stm`

**How the format is decided**, first match wins:

1. `--format lua|bash`
2. `$STM_FORMAT`
3. `format` from the config file, when it isn't `auto`
4. auto-detection: a `colors.lua`, a `colors_generated.lua`, or any `.lua` file
   means `lua`; a `colors.sh` means `bash`

If a directory contains **both** a Lua file and a `colors.sh`, `stm` refuses to
guess and asks you to pass `--format`. Both writers modify files; guessing wrong
is worse than stopping.

Config values are read as literal strings. A leading `~` expands to your home
directory; nothing else is expanded, and the file is never sourced.

---

## Palette format

```toml
name = "Tokyo Night"
slug = "tokyo-night"
variant_label = "Tokyo Night"

[colors]
black = "0xff1a1b26"
white = "0xffc0caf5"
# ...
```

The file name must match the `slug`.

**Required colour keys** — all fifteen, in every palette:

`black` · `white` · `red` · `green` · `blue` · `yellow` · `orange` · `magenta` ·
`grey` · `bg1` · `bg2` · `bar_bg` · `bar_border` · `popup_bg` · `popup_border`

`transparent` is added automatically as `0x00000000` if a palette does not
declare it, because several real configs reference `colors.transparent`
unguarded. A palette may still override it.

Extra keys beyond these are allowed and are passed straight through to the
output, so you can carry your own `my_accent` if your config uses one.

### The bash Catppuccin dialect

Many shell-based configs name their colours with Catppuccin's 26-colour
vocabulary (`ROSEWATER`, `MAUVE`, `SURFACE0`, `CRUST`, …) rather than
`BLACK`/`WHITE`. Every bundled palette therefore also carries those keys, with
values taken from [AwesomeAdil/dotfiles](https://github.com/AwesomeAdil/dotfiles),
so a `colors.sh` written that way is themed correctly with no configuration.

Reference lines are left alone. Only literal `0x` values are rewritten, so a
line like `export ITEM_BG_COLOR=$SURFACE0` keeps pointing at whatever
`SURFACE0` now holds.

### Checking your config

```console
$ stm doctor
...
Key coverage (config vs palette "tokyo-night")
  used and provided        bg1 bg2 black blue green grey ...
  used but missing         (none)
  provided but unused      bar_bg bar_border
```

`doctor` reports the detected format and Lua dialect, then compares the colour
keys your config actually consumes against the ones the palette provides. In a
Lua config a key that neither the palette nor your own `colors.lua` (or
`colors_user.lua`) defines is an error: it resolves to `nil` and breaks the bar
in any file the bar loads, so `doctor` names the files using it. A key only your
defaults define is listed as `from colors.lua`, since it keeps that value on
every theme.
In a shell config it is only informational, since the variable keeps whatever
value it already had.

**Values** are `0xAARRGGBB` — exactly eight hex digits, alpha first — or
`#RRGGBB`, which is taken as fully opaque. `#rgb` and `#aarrggbb` are refused
rather than guessed at. `0xAARRGGBB` is SketchyBar's own colour format. `bar_bg` is usually given a `00` alpha for a
transparent bar; popups typically use `c0`.

Palettes are parsed by a deliberately small TOML reader: top-level strings,
`[colors]` / `[extras]` / `[layout]` / `[items]` / `[item.<name>]`, `key = "value"`
and comments. Arrays, other nested tables, multi-line strings and unquoted values are rejected
rather than ignored, so a typo is an error instead of a silently missing colour.

---

## Themes

Fifteen palettes ship with `stm`. Run `stm preview <theme>` to see them rendered
as true-colour swatches in your terminal.

### Tokyo Night — `tokyo-night`

| key | value |
| --- | --- |
| black | `0xff1a1b26` |
| white | `0xffc0caf5` |
| red | `0xfff7768e` |
| green | `0xff9ece6a` |
| blue | `0xff7aa2f7` |
| yellow | `0xffe0af68` |
| orange | `0xffff9e64` |
| magenta | `0xffbb9af7` |
| grey | `0xff565f89` |

### Catppuccin Mocha — `catppuccin-mocha`

| key | value |
| --- | --- |
| black | `0xff1e1e2e` |
| white | `0xffcdd6f4` |
| red | `0xfff38ba8` |
| green | `0xffa6e3a1` |
| blue | `0xff89b4fa` |
| yellow | `0xfff9e2af` |
| orange | `0xfffab387` |
| magenta | `0xffcba6f7` |
| grey | `0xff6c7086` |

### Catppuccin Macchiato — `catppuccin-macchiato`

| key | value |
| --- | --- |
| black | `0xff24273a` |
| white | `0xffcad3f5` |
| red | `0xffed8796` |
| green | `0xffa6da95` |
| blue | `0xff8aadf4` |
| yellow | `0xffeed49f` |
| orange | `0xfff5a97f` |
| magenta | `0xffc6a0f6` |
| grey | `0xff6e738d` |

### Catppuccin Latte — `catppuccin-latte` (light)

| key | value |
| --- | --- |
| black | `0xffeff1f5` |
| white | `0xff4c4f69` |
| red | `0xffd20f39` |
| green | `0xff40a02b` |
| blue | `0xff1e66f5` |
| yellow | `0xffdf8e1d` |
| orange | `0xfffe640b` |
| magenta | `0xff8839ef` |
| grey | `0xff9ca0b0` |

Latte is a light theme, so `black` is the light background and `white` is the
dark text colour. The slot names describe roles, not brightness.

### Catppuccin Frappe — `catppuccin-frappe`

| key | value |
| --- | --- |
| black | `0xff303446` |
| white | `0xffc6d0f5` |
| red | `0xffe78284` |
| green | `0xffa6d189` |
| blue | `0xff8caaee` |
| yellow | `0xffe5c890` |
| orange | `0xffef9f76` |
| magenta | `0xffca9ee6` |
| grey | `0xff737994` |

### Nord — `nord`

| key | value |
| --- | --- |
| black | `0xff2e3440` |
| white | `0xffd8dee9` |
| red | `0xffbf616a` |
| green | `0xffa3be8c` |
| blue | `0xff81a1c1` |
| yellow | `0xffebcb8b` |
| orange | `0xffd08770` |
| magenta | `0xffb48ead` |
| grey | `0xff4c566a` |

### Gruvbox Dark — `gruvbox`

| key | value |
| --- | --- |
| black | `0xff282828` |
| white | `0xffebdbb2` |
| red | `0xfffb4934` |
| green | `0xffb8bb26` |
| blue | `0xff83a598` |
| yellow | `0xfffabd2f` |
| orange | `0xfffe8019` |
| magenta | `0xffd3869b` |
| grey | `0xff928374` |

### Rose Pine — `rose-pine`

| key | value |
| --- | --- |
| black | `0xff191724` |
| white | `0xffe0def4` |
| red | `0xffeb6f92` |
| green | `0xff9ccfd8` |
| blue | `0xff31748f` |
| yellow | `0xfff6c177` |
| orange | `0xffebbcba` |
| magenta | `0xffc4a7e7` |
| grey | `0xff6e6a86` |

Rosé Pine has no dedicated green; `foam` fills that slot and `rose` fills orange.

### Kanagawa Wave — `kanagawa-wave`

| key | value |
| --- | --- |
| black | `0xff1f1f28` |
| white | `0xffdcd7ba` |
| red | `0xffe46876` |
| green | `0xff98bb6c` |
| blue | `0xff7e9cd8` |
| yellow | `0xffe6c384` |
| orange | `0xffffa066` |
| magenta | `0xff957fb8` |
| grey | `0xff727169` |

`red` is `waveRed`: Kanagawa's ANSI red (`autumnRed`) is too dark to read as a
status colour on the bar.

### Sonokai — `sonokai`

| key | value |
| --- | --- |
| black | `0xff2c2e34` |
| white | `0xffe2e2e3` |
| red | `0xfffc5d7c` |
| green | `0xff9ed072` |
| blue | `0xff76cce0` |
| yellow | `0xffe7c664` |
| orange | `0xfff39660` |
| magenta | `0xffb39df3` |
| grey | `0xff7f8490` |

### Sonokai Shusia — `sonokai-shusia`

| key | value |
| --- | --- |
| black | `0xff2d2a2e` |
| white | `0xffe3e1e4` |
| red | `0xfff85e84` |
| green | `0xff9ecd6f` |
| blue | `0xff7accd7` |
| yellow | `0xffe5c463` |
| orange | `0xffef9062` |
| magenta | `0xffab9df2` |
| grey | `0xff848089` |

### Sonokai Andromeda — `sonokai-andromeda`

| key | value |
| --- | --- |
| black | `0xff2b2d3a` |
| white | `0xffe1e3e4` |
| red | `0xfffb617e` |
| green | `0xff9ed06c` |
| blue | `0xff6dcae8` |
| yellow | `0xffedc763` |
| orange | `0xfff89860` |
| magenta | `0xffbb97ee` |
| grey | `0xff7e8294` |

### Sonokai Atlantis — `sonokai-atlantis`

| key | value |
| --- | --- |
| black | `0xff2a2f38` |
| white | `0xffe1e3e4` |
| red | `0xffff6578` |
| green | `0xff9dd274` |
| blue | `0xff72cce8` |
| yellow | `0xffeacb64` |
| orange | `0xfff69c5e` |
| magenta | `0xffba9cf3` |
| grey | `0xff828a9a` |

### Sonokai Maia — `sonokai-maia`

| key | value |
| --- | --- |
| black | `0xff273136` |
| white | `0xffe1e2e3` |
| red | `0xfff76c7c` |
| green | `0xff9cd57b` |
| blue | `0xff78cee9` |
| yellow | `0xffe3d367` |
| orange | `0xfff3a96a` |
| magenta | `0xffbaa0f8` |
| grey | `0xff82878b` |

### Sonokai Espresso — `sonokai-espresso`

| key | value |
| --- | --- |
| black | `0xff312c2b` |
| white | `0xffe4e3e1` |
| red | `0xfff86882` |
| green | `0xffa6cd77` |
| blue | `0xff81d0c9` |
| yellow | `0xfff0c66f` |
| orange | `0xfff08d71` |
| magenta | `0xff9fa0e1` |
| grey | `0xff90817b` |

The six Sonokai styles come from [sainnhe/sonokai](https://github.com/sainnhe/sonokai)
(MIT). `black` is Sonokai's `bg0`, the editor background, not its darker
`black` shade.

### Screenshots

There are no per-theme screenshots in this repo. A real one would mean booting
SketchyBar once per theme and capturing the menu bar, which isn't reproducible from
a checkout. `stm preview <theme>` renders each palette as true-colour swatches
in your terminal, which is the closer thing to a preview anyway.

---

## Adding your own theme

Write a `.toml` with the fifteen required keys, then lint it before installing:

```sh
stm lint ./mine.toml          # a file
stm lint nord                 # a slug (bundled or already installed)
stm lint                      # usage error (64)

stm add my-theme ./my-theme.toml
stm apply my-theme
```

`stm lint` writes nothing. Exit `0` if the palette is clean, `1` if it is
refused, `3` if a slug is not found, `64` if you omit the argument.
`--porcelain` prints `ok<TAB>slug` for CI. The check is fail-closed: bytes
(size ≤ 64 KiB, no NUL, no `#!`) → allowlist parse → slug rules → capability
scan → generate-and-grep of the Lua and bash writers in a private temp dir.

Or just drop the file into your palette directory. A user palette with the same
slug as a bundled one shadows it, so you can override `nord` with your own
version without deleting anything.

To fetch someone else's palette (one `.toml`, never a git clone):

```sh
stm search dracula
stm install dracula               # catalog slug → author's source_url
stm install alice/sketchy-themes/palettes/dracula.toml
stm install alice/sketchy-themes@v1.2.0/dracula
stm install https://github.com/alice/sketchy-themes/blob/main/palettes/dracula.toml
stm apply dracula                 # install does not apply and does not reload
stm uninstall dracula
```

`stm search` asks the catalog for metadata only (`GET /v1/themes?q=`) and
never downloads a palette. `--porcelain` prints
`slug<TAB>name<TAB>author<TAB>rating<TAB>installs`. A bare `stm install <slug>`
looks the slug up (`GET /v1/themes/<slug>`), then fetches the author's
`source_url` through the same lint-then-write path as a git spec. The catalog
does not host palette files; a listing with `broken=true` exits `3` and prints
the author URL so you can `stm install` that URL yourself. A successful slug
install then `POST`s `/v1/stats/install` (failures are ignored). Direct
`owner/repo/path` installs do not.

The default catalog is `https://stm.noomz.space`. Override with `--registry`,
`$STM_REGISTRY`, or `registry = "https://…"` in `stm.config.toml` (https only).

To list a palette you already host (a link, not an upload):

```sh
stm login                         # STM_TOKEN, or paste a portal token
stm publish alice/themes/palettes/nord.toml
stm logout
```

`stm login` verifies the token against the catalog and writes
`$XDG_CONFIG_HOME/stm/credentials` mode `0600`. The token is sent only to the
registry as `Authorization: Bearer` — never to `raw.githubusercontent.com`.
`--dry-run` on `login` / `logout` writes nothing (no POST, no credentials file
change). `stm publish` fresh-fetches the spec, runs `stm lint`, then
`POST /v1/themes` with `{ "source_url": "https://…" }` only — the URL that
actually fetched, for a locator spec, or the URL you passed if it was already
`https://`. A lint failure posts nothing. No credentials → exit `2` and a
prompt to `stm login`. `--dry-run` lints and prints the JSON that would be
posted.

Bare `owner/repo/path` is GitHub. Allowed hosts for palette fetches:
`github.com`, `raw.githubusercontent.com`, `gitlab.com`, `codeberg.org`.
Anything else needs `--allow-host <host>` and is still HTTPS-only. A spec with
`..`, `file://`, `http://`, or a non-toml path is refused before any request.
Fetch failures exit `5`. `stm add` stays the local-file command.

---

## Exit codes

| Code | Meaning |
| --- | --- |
| `0` | Success |
| `1` | Invalid palette |
| `2` | Config directory or format could not be resolved |
| `3` | Theme not found |
| `4` | Refusing to overwrite (pass `--force`), or a remote item printed without `--trust` |
| `5` | Network / host / fetch failure |
| `64` | Usage error |

---

## Requirements

- macOS (SketchyBar is macOS-only)
- bash 3.2 or newer — the `/bin/bash` that ships with macOS is fine
- [SketchyBar](https://github.com/FelixKratz/SketchyBar), for the `--reload`

No Node, no Python, no Lua, no extra runtime. A palette may arrive over the
network (`stm install`). It is still untrusted data: parsed by awk, never
`eval`'d, never `source`d. The only commands that may make an outbound request
are `install`, `search`, `login`, `logout`, `publish`, and `update` —
and `install item:<name>` is not one of them. Everything else is offline. Tests stub `STM_FETCH` and must not talk to the internet.

---

## Development

```sh
tests/run.sh                                    # against /bin/bash (3.2)
STM_BASH="$(brew --prefix)/bin/bash" tests/run.sh   # against bash 5.x
tests/run.sh test_apply_bash.sh                 # a single file

shellcheck -s bash bin/stm tests/*.sh
shellcheck -s sh install.sh bundles/items/*/plugin.sh
```

Every test runs in a `mktemp -d` sandbox with `HOME` redirected inside it, so
the suite can never touch your real `~/.config/sketchybar`.

See [CONTRIBUTING.md](CONTRIBUTING.md).

---

## License

MIT. See [LICENSE](LICENSE).
