# LibFlatyUI-1.0 components

Every component, what it is for, and how to pick one. The comments in
`src/` above each constructor list every option; this file is
the map. The [Flaty Gallery](https://github.com/franlol/FlatyGallery) addon (`/flaty`) shows every component in every
state, so look there when you're unsure how something looks.

## Contents

1. [Setup](#setup)
2. [Picking a component](#picking-a-component)
3. [Design rules](#design-rules)
4. [Rows: what every control shares](#rows-what-every-control-shares)
5. [Components](#components)
6. [Media](#media)
7. [Theme](#theme)

## Setup

```lua
local UI = LibStub("LibFlatyUI-1.0"):New({ accent = { 0.7, 0.55, 1 } })
UI.OnChange = function() UI.RefreshAll() end   -- after any user change

local win = UI.Window({ name = "MyAddonOptions", title = "MyAddon", version = "1.0" })
win:AddNav("general", "General", function(container)
    local page = UI.Page(container, 2)
    local card = page:Add(1, UI.Card(page.content, "Look"))
    card:Add(UI.Check(card, "Show health", function() return db.health end,
        function(v) db.health = v end))
    page:Layout()
end)
win:Select("general")
```

- `:New(theme)` returns an independent instance with its own colors. Its
  constructors are plain functions: `UI.Check(...)`, not `UI:Check(...)`.
- Controls read their value through `get` and write it through `set`. They
  never store it themselves.
- `UI.RefreshAll()` re-reads every shown control, re-applies `showIf`/`enableIf`
  and lays out the visible pages. Call it after changing data from code. A
  control also reads its values when it shows; a hidden one never reads, so
  the getters of a hidden card only run once what they read exists.
- `UI.OnRefresh` (optional) runs at the end of every `RefreshAll`. Use it to
  update texts that are not controls (a card title, a note).
- `UI.strings` holds the texts the lib shows on its own (`confirm`, `search`,
  `accept`, `cancel`, the profile cards...). `UI.Translate(L)` sends every one
  through a locale table (`L["Cancel"]`), before building the window. A text
  an addon leaves out shows in English.

## Picking a component

| You need | Use | Not |
|---|---|---|
| An option that is on or off | `Check` | `Segmented` with Yes/No |
| The main on/off of a whole feature or card (top of the card) | `Switch` | `Check` |
| Several on/off values of the same kind (which units, which auras) | `CheckGroup` | many `Check` rows |
| A number in a range | `Slider` | `Input` |
| One choice of 2 or 3 | `Segmented` | `Dropdown` |
| One choice of 4 or more, or a list that changes | `Dropdown` | `Segmented` |
| A font or texture | `Dropdown` with `UI.MediaList(kind)` | your own list of paths |
| A sound | `Dropdown` with `UI.MediaList("sound")` and `play` | picking it to hear it |
| One choice that is best seen (a shape, a style) | `Tiles` | `Dropdown` with names only |
| A choice best seen as the real thing (a styled tooltip, a bar) | `Tiles` with `draw` | a picture of it |
| A live sample of what the settings change | `Stage` (in a card, or in `win:AddSide`) | a screenshot texture |
| A guided setup in a few steps (first run) | `Steps` + `Buttons` (Back / Next) | `Tabs` |
| Placing something on the screen | `Mover` | X / Y sliders alone |
| Where one thing sits on another (a part around a bar) | `Anchor` + X / Y `Slider`s | two dropdowns of point names |
| A color | `Swatch` | |
| A key the addon reacts to (buy, toggle) | `KeyBind` | an `Input` the user types a key name in |
| The profile page (use, new, copy, reset, delete, export, import) | `ProfileCards` | your own cards |
| Saved profiles (per character, per spec, import) | `lib.Profiles` + `ProfileCards{store}` | your own profile code |
| Minimap button, language and other addon-wide options (General page) | `AddonCard` + `MinimapButton` | your own LibDBIcon code |
| Export and import of settings as text | `ShareCard` (or `Encode` / `Decode`) | `loadstring` |
| A short text (name, label) | `Input` | `CodeBox` |
| Long or multi-line text (code, import string) | `CodeBox` | `Input` |
| Filtering a list | `SearchBox` | `Input` |
| An action (reset, copy, test) | `Buttons` | a dropdown plus an Apply button |
| A destructive action | `Buttons` with `"danger"` and `confirm = true` (or `Dialog` for big ones) | a plain button, or your own confirm |
| A small action next to a title or in a toolbar (add, remove, more) | `IconButton` / `card:AddHeaderButton` | a text button |
| An action with a few variants (add from a template) | a button that opens `Menu` | a `Dropdown` plus an Add button |
| Undoing one value back to its default | `default` on the control (`Swatch`) | a Reset button per card |
| A collection the user picks from, orders, checks or removes | `List` | many `Check` rows |
| A live feed of found things with an action per row (auctions, loot) | `List` with `action`, `cells`, `flash`, `glow` | your own rows of buttons |
| How far a long task is (a scan, an import) | `Progress` | a `Note` with a percent |
| Session totals at a glance (gold, kills, deals) | `Stats` | `Note` rows with numbers |
| Values over time (a price, a running total) | `Chart` | a list of numbers |
| A small trend in each row of a list | `List` with a `chart` cell | a text arrow alone |
| The one thing that matters now, big (the best offer, the target) | `Spotlight` | a list row with a bigger font |
| The main action of a screen, done fast and often (buy, accept) | `BigButton` | a normal `Button` that moves with its row |
| A few things to watch at a glance, each with its trend | `TileGrid` | a `List` with many columns |
| Explaining something the label can't say | `Note` (or `tip` on the row) | a note that repeats the label |
| The same few on/off values for every item of a table | `List` with `check` cells | a `CheckGroup` per item |
| A setting that comes from a default until it is changed | any control with `own` | a "Default" choice in its list |
| Grouping related options | `Card` | |
| Splitting one card into named groups | `Heading` | a second card with 1 row |
| Splitting one card without a name | `Separator` | an empty `Note` |
| Grouping cards on a page under a title | `page:AddSection` | a card that only holds a title |
| A card that needs the full width (big list, code box) | `page:Add(col, card, span)` | a one-column page just for it |
| A rarely used card that should not take room | `Card` with `fold = true` | hiding it |
| One item picked from a list, with its settings beside it | `Split` | two cards side by side |
| A few views inside one card or page | `Tabs` | separate nav pages for tiny views |
| A question before something irreversible | `Dialog` | `confirm = true` alone, when the loss is big |
| Top-level areas of the settings | `win:AddNav` (+ `win:AddSection` for groups) | `Tabs` |
| A panel beside a game window (the auction house, a trade window) | `Window` with `navWidth = 0` and `win:Dock` | anchoring it by hand |
| A live state of the addon (scanning, paused) | `win:SetIndicator` | a status line message |

## Design rules

These keep every window built with the lib consistent. Follow them unless the
user asks otherwise.

- **Grey out, don't hide.** An option that does not apply right now uses
  `enableIf`, so the layout doesn't jump and the user sees it exists. Use
  `showIf` only for structure: the rows of a tab, rows behind a "Show
  advanced" switch, or settings of another kind of item.
- **Units on every slider:** `format = UI.px`, `UI.pct`, or a function such
  as `("%.1f s"):format(v)`. Plain counts need no unit.
- **Every color picker has opacity** (`alpha = true`), unless the color is
  used where opacity cannot apply.
- **Up to 3 choices: `Segmented`. More, or a list that changes: `Dropdown`.**
- **Actions are buttons.** No "pick something, then press Apply". An action
  with variants opens a `Menu`.
- **Reset and destructive actions:** `"danger"` style and `confirm = true`
  (two clicks), or `UI.Dialog` when a lot is lost. Even a single value (the
  Reset of a `Swatch` with `default`) asks first. Never write your own
  confirm: use the parameter.
- **No filler text.** No notes or tooltips that repeat the label. A subtitle or
  note must say something the controls don't.
- **Same thing, same control.** If an option exists for several kinds of
  items, it uses the same control, label and place for all of them.
- **Labels are short, in sentence case**, without a final period.
- **Nothing outside the lib** in a settings window. Add the missing piece to
  the lib (and to the gallery) instead of building one-off widgets.
- **Accent color is for state and titles:** selection, checks, card titles. Not
  for plain text.

## Rows: what every control shares

Every control except `Button`, `IconButton`, `EditBox`, `Tabs`, `Dialog` and
`ScrollBar` is a **row**: a frame that takes the width its card gives it.
Rows take an `opts` table with:

| Option | Effect |
|---|---|
| `showIf()` | false: the row is hidden and the card closes the gap |
| `enableIf()` | false: the row is greyed out and ignores clicks |
| `tip` | tooltip text when hovering the row or its controls, also when greyed (title = the label) |
| `sub = true` | a sub-option: sits close under the row before it |
| `own = { is, from }` | the value can be inherited from a level above: while `is()` is true (set here) the label takes the accent; else `from()` (optional) names where the value comes from, grey after the label |

Pass a new `opts` table to each control: constructors write into it.

To build your own row: `UI.Row(parent, height, opts)`, then set
`row.OnWidth = function(w) ... end` to lay out its parts. Refresh it from
`UI.OnRefresh`.

## Components

### Buttons

**`UI.Buttons(parent, list, opts)`** (row): buttons sharing the row width.
`list = { { text, onClick, style, tip, confirm = true }, ... }`. Style: `nil`,
`"accent"` (the main action) or `"danger"`. `confirm = true` makes it ask
first (or `confirm = "armed text"`). The buttons are `row.buttons[i]`.

```lua
card:Add(UI.Buttons(card, {
    { "Test", Test },
    { "Reset", Reset, "danger", confirm = true },
}))
```

**Confirm (two clicks)**: one behavior everywhere, turned on with
`confirm = true` on `Buttons`, `IconButton` and `card:AddHeaderButton`, and
built into `Swatch` reset and the `List` remove x. The first click arms it and
shows "Click again to confirm"; a second click within 3 s runs it. A double
click does not count; it goes back after 3 s or when hidden. Where the message
shows: the button text (text buttons), a tooltip and a red border (icon
buttons), or the row (swatch, list).

**`UI.Confirm(button, armedText)`**: the same, for a single `UI.Button` you
placed yourself.

**`UI.Button(parent, text, w, h, onClick, style)`**: a single button that you
place yourself (not a row). For card rows, use `Buttons`.

**`UI.IconButton(parent, icon, size, onClick, opts)`**: small square button.
`icon` is a drawn glyph (`"plus"`, `"minus"`, `"close"`, `"more"`, `"up"`,
`"down"`, `"left"`, `"right"`, `"play"`) or any texture path or atlas. Size 16 (default)
or 20. `opts.tip`, `opts.style = "danger"`, `opts.isOn()` lights it with the
accent (a toggle such as lock or pin), `opts.confirm = true` asks first. Not
a row; inside a card use `card:AddHeaderButton` or place it in a `UI.Row`.

**`UI.Menu(owner, items, onPick)`**: a list of actions that drops under any
button. `items = { { value, label }, ... }` or a function that returns it;
`onPick(value)` runs after it closes. Same look as a dropdown list; one open
at a time; a click outside or on the button again closes it. Under a small
button (an icon) it opens aligned to the button's right edge.

```lua
card:AddHeaderButton("plus", function(self)
    UI.Menu(self, templates, AddFromTemplate)
end, { tip = "Add" })
```

### On / off

**`UI.Check(parent, label, get, set, opts)`**: check box. The default for any
option that is on or off.

**`UI.Switch(parent, label, get, set, opts)`**: sliding switch, label on the
left. For the main on/off of a feature, usually the first row of its card.

**`UI.CheckGroup(parent, label, options, get, set, opts)`**: check boxes in
columns. `options = { { value, label }, ... }`, `get(value)`,
`set(value, on)`, `opts.columns` (default 2). `label` can be nil.

### Values

**`UI.Slider(parent, label, min, max, step, get, set, opts)`**: drag, `< >`
buttons, or click the value to type it. `opts.format(v)` returns the shown
text. No mouse wheel, so the page keeps scrolling.

**`UI.Segmented(parent, label, options, get, set, opts)`**: 2 or 3 exclusive
choices side by side. `options = { { value, label }, ... }`. `label` can be nil.

**`UI.Tiles(parent, label, options, get, set, opts)`**: exclusive choices shown
as pictures with their name under them, spread across the row (shapes,
styles). `options = { { value, label, texture }, ... }` or a function that
returns it; `texture` is a file or atlas, grey and the brand color when picked.
`opts.size` is the tile's side (40); `opts.width` and `opts.height` make it
not square.

**Live tiles:** with `opts.draw(holder, value, picked)` a tile shows a real
sample instead of a texture. `holder` is a frame filling the tile; build the
sample in it the first time and update it on later calls (it runs on every
refresh). Tiles not picked are dimmed and light up on hover. Frames in the
holder must not take the mouse.

```lua
card:Add(UI.Tiles(card, "Look", { { "flat", "Flat" }, { "blizzard", "Blizzard" } },
    function() return db.look end, function(v) db.look = v end,
    { width = 150, height = 70, draw = function(holder, value)
        holder.tip = holder.tip or MakeSampleTooltip(holder)
        StyleTooltip(holder.tip, value)
    end }))
```

**`UI.Dropdown(parent, label, options, get, set, opts)`**: a list of choices.
`options = { { value, label, font, texture }, ... }` or a function that
returns it (re-read on every open and refresh). With `font`, the choice is
drawn in that font; with `texture` (path or atlas), a sample shows behind it.
Over 14 choices it scrolls and opens on the current value. A value not in the
list shows its file name. `opts.play(value)` puts a small play button on every
choice, and on the closed dropdown for the current one (sounds): the list stays
open, so several can be heard before picking. `opts.button = { icon, onClick,
tip }` puts an icon button beside the dropdown.

**`UI.Anchor(parent, label, get, set, opts)`**: where one thing sits on
another, picked on a small drawing of the other one. The 9 cells inside the
drawing put it inside (its point on the same point: `TOPLEFT` on `TOPLEFT`);
the 16 around it put it outside, against that side or corner (`BOTTOMLEFT` on
`TOPLEFT`: above, left edges in line). `get()` returns `point, relativePoint`;
`set(point, relativePoint)`. Pair it with X / Y `Slider`s for the offset.

```lua
card:Add(UI.Anchor(card, "Place", function() return s.point, s.rel end,
    function(point, rel) s.point, s.rel = point, rel end))
```

**`UI.Swatch(parent, label, getColor, onChange, opts)`**: color box that opens
the color picker. `getColor()` returns a `{ r, g, b, a }` table that the picker
edits in place; `nil` shows an empty swatch that does not open.
`opts.alpha = true` edits opacity too. `opts.default = { r, g, b, a }` (or a
function that returns it) adds a red Reset button on the right, shown only
while the color differs from the default. It asks first: "Click again to
confirm" shows in place of the label.

**`UI.KeyBind(parent, label, get, set, opts)`**: a field that shows a key
and records a new one, read the way the game's Key Bindings window reads it.
Click it ("Press a key"), then press a key: Alt, Ctrl and Shift held count
(`"SHIFT-B"`), a modifier alone waits for its key, and middle or side mouse
buttons count too. Escape, a left or right click, or hiding cancels; one field
of the instance listens at a time. An x clears it (`set(nil)`). `get` and
`set` use the game's binding names; binding the key is up to the addon (for
example `SetOverrideBinding` while a window is open).

### Text

**`UI.Input(parent, label, get, set, opts)`**: one-line input. Saves on Enter;
`opts.saveOnBlur = true` also saves when focus leaves. Escape cancels. Tab
moves to the next input of the instance.

**`UI.SearchBox(parent, hint, onChange, opts)`**: grey hint while empty, an
x to clear it, `onChange(text)` on every key. The edit box is `row.edit`.

**`UI.CodeBox(parent, height, opts)`**: multi-line text with its own scroll.
Set and read the text through `row.edit`. `opts.oneCode`: the box holds
one pasted code (an export): a long paste replaces its text and arrives at once,
with no freeze however long it is (`ShareCard` uses it).

**`UI.EditBox(parent, w, h)`**: a bare themed edit box (not a row), for
building your own controls.

**`UI.Note(parent, text, opts)`**: grey text that wraps to the width.
`note:SetText(text)` changes it (then lay out the page).

### Dividers inside a card

**`UI.Heading(parent, text, opts)`**: small grey title with a line after it,
to name a group of rows inside a card. **`UI.Separator(parent, opts)`**: just
the line. `opts.accent = true` colors the line with the accent. The card hides
a divider that would sit alone: a heading with no visible row under it, or a
separator without visible rows on both sides.

### List

**`UI.List(parent, opts)`**: one widget for every list. A dark box that always
shows `opts.rows` rows (default 8) and scrolls when longer.

```
[box] [lead] Name ............... secondary  TAG  [x]
```

| Option | Meaning |
|---|---|
| `items()` | the rows, already flattened (see groups) |
| `label(item, i)` | name text (required) |
| `off(item)` | true: name dimmed (hidden or disabled item) |
| `lead` + `icon(item)` / `color(item)` | `"icon"`, `"swatch"` or `"dot"` before the name |
| `secondary(item)` | grey text on the right (ID, count) |
| `tag(item)` | `text, {r,g,b}`: short label in its own column |
| `columns` | `{ name, secondary, tag }` column titles |
| `selected(item, i)` + `onSelect(i, item)` | one selected row |
| `checked(item)` + `onCheck(item, v)` | check box per row; `"partial"` on a group header |
| `onRemove(i, item)` | red x, two clicks; `canRemove(item)` limits it |
| `onReorder(from, to)` | drag rows to reorder |
| `onDropOn(from, to)` + `canDropOn(item, target)` | with `onReorder`: rows can also be dropped on a row. While dragging, the other rows stay still; the middle half of a row lights it up (drop on it), its top or bottom quarter shows an accent line at the gap (move there) |
| `indent(item)` | levels: the row sits 14 px in per level, with a thin elbow to the row above (parts of it, like joined lines) |
| `spell(item)` | spell ID: spell tooltip on hover |
| `link(item)` | item link: a modified click does what it does on a bag item (Shift: into the open chat, else the auction house search; Ctrl: try it on) |
| `empty` | text when there are no rows |
| `onToggle(item)` | opens and closes group headers |
| `richHeaders = true` | headers are full rows (lead, secondary, select) |

**Live lists** (a feed of found things, with an action per row):

```
[icon] Name ......... secondary  cell  cell  TAG  [Action]
       sub line
```

| Option | Meaning |
|---|---|
| `nameColor(item)` | `{r,g,b}`: name color (item quality) |
| `sub(item)` | grey second line under the name; give the list `rowHeight` 30+ |
| `iconSize`, `iconBorder(item)` | icon side (16); `{r,g,b}` 1 px frame around it |
| `cells` | `{ { title, width, text = fn(item), color = fn or {r,g,b} }, ... }`: right-aligned value columns; titles go in the `columns` strip. A cell with `chart = fn(item)` draws a small chart of that data (see `Chart`) instead of a text. `arrow = fn(item)` returning "up" or "down" puts a solid triangle of the cell color before its text (a trend). A cell with `check = fn(item)` and `onCheck(item, value)` is a check box in its column; `check` returning nil shows a dash (not possible for that item), `dim = fn(item)` dims it (on, but turned off elsewhere) |
| `tag(item)` | a third return `true` draws the tag filled (a pill) |
| `action` | `{ text = fn(item), onClick(i, item), style = fn(item), enabled = fn(item), width }`: a button at the end of the row; `text` nil: no button. Its click is a real mouse click, so it may run actions the game protects (buying) |
| `faded(item)` | the row's texts dim (done, gone) |
| `glow(item)` | accent frame and a soft light from the left (the best row) |
| `flash(item)` | lights up once, the first time the list shows the item |
| `tooltip(item, tip)` | fills `GameTooltip` (owned and shown for you) on hover |

Groups: put `{ header = true, label, count, closed, off }` rows in `items()`,
followed by their items when open. `leaf = true` on a rich header has nothing
to open. The list does not change your data: `onRemove` and `onReorder` must
do it, and keep your selection right.

### Live values

**`UI.Progress(parent, label, get, opts)`** (row): label, a text on the right
and a bar under them. `get()` returns the value (0 to 1) and the text. The
bar slides forward and jumps back (a new run). `opts.color` overrides the
accent.

**`UI.Stats(parent, list, opts)`** (row): big numbers side by side, each with
a small label. `list = { { label, get, color }, ... }`, `get()` returns the
text, `color` is `{r,g,b}` or a function. A value that changes lights up in
the accent and fades back.

**`UI.Chart(parent, get, opts)`** (row): values over time in a dark box,
value labels on the right with their grid lines. `get()` returns the data:

| Field | Meaning |
|---|---|
| `series` | `{ { pts = { x1, y1, x2, y2, ... }, color, width, gap, fill, down }, ... }`: lines. `gap`: points further apart in x are not joined (a pause). `fill`: alpha of the area between the line and `base`. `down`: color of the parts under `base` (a total that can go negative) |
| `lines` | `{ { y, color, dash = true, width, below = alpha }, ... }`: level lines (a limit, zero); `below` shades a band under it |
| `marks` | `{ { x, y, color }, ... }`: dots (an event, a purchase) |
| `base` | the y of `fill` and `down` (default 0) |
| `x0`, `x1`, `y0`, `y1` | the range (default: fits everything) |

Options: `height` (140), `yFormat(v)` (value label text), `xLabels(x0, x1)`
returning `{ { x, text }, ... }` under the box, `tooltip(tip, x, y)` (the
hover follows the first series: a line at the nearest point and the tooltip),
`empty` (text when there is nothing to draw). Many points are thinned to the
lowest and highest per 2 px, so dips and peaks stay.

**`UI.Spotlight(parent, get, opts)`** (row): one thing shown big in a box: a
large icon with a frame and a soft light of its color, a title, two lines
under it, a big value on the right with a line under it, and an optional bar
on top that empties over a time. `get()` returns nil (the box shows
`opts.empty` and `opts.emptySub`) or a view: `icon`, `iconBorder`, `title`,
`titleColor`, `line1`, `line2` (color codes allowed), `value`, `valueColor`,
`sub`, `subColor`, `border` (the box's frame), `timer = { start, length }`
(GetTime() and seconds) and `timerColor`. Options: `height` (120),
`tooltip(tip, view)`.

**`UI.BigButton(parent, opts)`** (row): the one large button for the main
action of a screen. Put it where it never moves, so the mouse can wait on it.
It lights up (filled with the accent, one quick flash) while `opts.hot()` is
true. `opts.text()`, `opts.key()` (a key shown in a small cap before the
text, nil for none), `opts.enabled()`, `opts.onClick(button)`, `height`
(48), `fontSize` (16).

**`UI.TileGrid(parent, opts)`** (row): items as tiles in columns (`columns`
3, `tileHeight` 96, `rows` shown 3; the wheel scrolls by rows). A tile has
`icon(item)` with `iconBorder(item)`, `title(item)` with `titleColor`, a tag
on the right (`tag(item)` returns text, color, filled: a filled box with
dark text, and arrow: "up" or "down" for a triangle before an unfilled tag), a big `value(item)` with `valueColor` (the tag sits on its right), and `chart(item)` (Chart
data) in a darker band along the bottom. `border(item)` gives a 2 px frame,
`glow(item)` a soft light that breathes, `mark(item)` a thin line along the
top (all colors, nil for none). `onClick(item, button)`, `tooltip(item,
tip)`, `empty`.

All of these change often: call `row.Refresh()` on each change, not `UI.RefreshAll()`.

```lua
card:Add(UI.Stats(card, {
    { "Profit", function() return Gold(db.profit) end, { 0.42, 0.84, 0.42 } },
    { "Deals", function() return tostring(db.deals) end },
}))
local scan = UI.Progress(card, "Full scan", function()
    return done / total, ("%d%%"):format(done / total * 100)
end)
card:Add(scan)
card:Add(UI.Chart(card, function()
    return { series = { { pts = prices, gap = 300 } },
        lines = { { dealPrice, { 0.42, 0.84, 0.42 }, dash = true } } }
end, { yFormat = Gold }))
```

### Containers

**`UI.Card(parent, title, subtitle, opts)`**: box with an accent title. Add
rows with `card:Add(row)`; they stack top to bottom.
- `opts.fold = true`: the title bar folds the card. `opts.summary()` is the
  grey text shown when folded (else the subtitle). `opts.store` + `opts.key`
  keep the folded state (pass a saved table to keep it after reload).
  `opts.folded = true` starts folded.
- `opts.hover`: any value. `UI.OnHover(value)` runs when the mouse comes
  into the card and `UI.OnHover(nil)` when it leaves; moving between its rows
  changes nothing. For a `Stage` that points at what the card changes.
- `card:AddHeaderButton(icon, onClick, opts)`: icon buttons on the right of
  the title, added right to left. They stay visible while folded.
- `card.showIf = function() ... end` hides the whole card.

**`UI.Page(container, columns)`**: scrolling area with columns of cards.
- `page:Add(col, card, span)`: adds a card to a column. `span` (default 1)
  makes it take several columns; it starts under the lowest of them.
- `page:AddSection(label, opts)`: a title across the page; the cards added
  after it go below it. No label: just a line. `opts.accent = true` colors the
  line. A section with no visible cards hides its title.
- `page:Layout()` after building. Cards are parented to `page.content`.

**`UI.Split(parent, leftWidth, columns)`**: returns two pages, a fixed-width
one on the left (usually a `List` to pick from) and the rest on the right.
`columns` is for the right page (default 1).

**`UI.Tabs(parent, list, onSelect)`**: text tabs with an accent underline.
`list = { { key, label, dot = fn }, ... }`, `tabs:Select(key)`. `dot()` returning
true shows a small accent dot after the label (something new there, like an
unread count); it updates on every refresh. Not a row: inside a card,
put it in a `UI.Row(card, 26)` and give the rows of each tab a `showIf`.

**`UI.Steps(parent, list, get, set, opts)`** (row): the steps of a guided
setup, numbered, joined by a line. `list = { { key, label }, ... }`, `get()`
returns the current step. Steps before it show a tick and can be clicked to
go back (`set(key)`); later steps only with `opts.free = true`. Put the Back /
Next buttons in a `Buttons` row and show each step's rows with `showIf`.

**`UI.Stage(parent, opts)`** (row): a dark box with a soft accent light, for
a live sample of what the settings change (a tooltip, a bar). Build the
sample in `stage.body` and update it in `opts.refresh(body)`, which runs on
every refresh while the stage is visible. `opts.tabs = { { key, label } }` +
`opts.onTab(key)` add tabs on top to switch samples (`stage.tabs`).
`opts.height` (200) sets its height in a card. To point at the part of the
sample a card changes, give cards `hover = key` and set `UI.OnHover(key)`. To
keep it beside every page, put it in `win:AddSide`:

```lua
local side = win:AddSide(260)
local stage = UI.Stage(side, { tabs = SAMPLES, onTab = ShowSample, refresh = UpdateSample })
stage:SetAllPoints()
```

### Window and dialogs

**`UI.Window(opts)`**: the settings window: header, navigation on the left,
page area, status line. `opts = { name, title, version, width, height,
navWidth, logo, status = false }`. With `name`, Escape closes it.
- `win:AddNav(key, label, build, dot)`: `build(container)` runs the first time
  the page opens; `dot()` lights a dot next to the label.
- `win:AddSection(label)`: small caption between nav buttons. Every button
  goes under a titled group; the pages start level with the first button.
- `win:AddHeaderButton(label, onClick, isOn, tip)`: button in the header;
  `isOn()` lights it.
- `win:AddSide(width, showIf)`: a column on the right of the pages, usually
  for a `Stage`. `showIf()` false hides it and gives its room back to the
  pages; it is checked on every page change and refresh.
- `navWidth = 0`: no navigation, for a small window such as a first-run
  setup.
- `win:Select(key)`, `win:Toggle()`, `win:SetSubtitle(text)`,
  `win:SetStatus(text)`.
- `UI.Rebuild(win, build)`: the window again after a language change, on the
  same page and in the same place. `build()` makes and returns the new one;
  the old window's controls are forgotten. No /reload needed.
- `win:Dock(frame, side, gap)`: the window sits against another frame
  (`"RIGHT"` by default, 2 px gap), as tall as it, and can't be dragged.
  Showing and hiding it is up to the addon (the frame's events).
- `win:SetIndicator(text, color, pulse)`: a dot and a short text in the
  header, left of its buttons. `pulse = true`: the dot breathes. No text
  hides it.

**`UI.Mover(opts)`**: a box on the screen that the user drags to place
something, such as a fixed anchor. It shows its label and the offset.
Arrow keys move it 1 px (Shift: 10); Escape, Enter or its x finish.
`opts = { label, width, height, point, get, set, onDone }`: `point` is the
point that is saved (default `"CENTER"`), `get()` returns its `x, y` offset
from the same point of the screen, `set(x, y)` runs on every move. Call
`mover:Show()` from a button.

**`UI.Dialog(text, acceptText, onAccept, cancelText)`**: centered question
that darkens the screen. Escape or Cancel closes it.

### Profiles

**`lib.Profiles(db, opts)`**: the saved profiles, the same in every addon.
Call it at `PLAYER_LOGIN` with the addon's saved table: it keeps
`db.profiles[name]`, `db.profileOf[character]` and, with `bySpec`,
`db.specOf[character]`. The character's key is `lib.CharacterKey()`
("Name Surname - Realm"). `complete(p)` fills a profile (defaults,
migrations) every time one loads, `loaded(p, name)` says which is in use
(point `ns.P` at it), `apply()` runs after every change. `default` is the
profile of a new character ("Default"; `false`: one named after it), and
`formerKey` moves the choice saved under an older key. `bySpec` gives a
profile per spec and follows spec changes. The store has `key`, `name`,
`data`, and `:Use(name)`, `:Copy(from)`, `:Reset()`, `:Delete(name)`,
`:Replace(data)`, `:Names()`.

```lua
ns.profiles = LibStub("LibFlatyUI-1.0").Profiles(MyAddonDB, {
    complete = function(p) Fill(p, DEFAULTS) end,
    loaded = function(p, name) ns.P, ns.profileName = p, name end,
    apply = function() ns.ApplyAll() end,
})
```

**`UI.ProfileCards(page, opts)`**: the standard profile page. "This
character" (profile in use, new profile) and "Copy and reset" (copy from,
reset, delete; each asks first) go in column `opts.col` (1), "Share" in
`opts.shareCol` (2). With `store` (a `lib.Profiles` store) it needs only
`share = { tag, name }`, and shows the profile per spec rows when the store
goes by spec. Without it the addon gives its own functions: `names()`,
`current()`, `use(name)`, `copy(from)`, `reset()`, `delete(name)`, and
`share` (the `ShareCard` options). Any of them given wins over the store's.
`rows(card)` adds rows under "Profile in use". Every action calls
`UI.RefreshAll()`.

**`UI.ShareCard(page, col, opts)`**: export and import of one profile, for
addons whose profiles work differently. `tag` ("MYADDON1") starts the text,
`name` goes in "This is not a <name> profile.", `get()` returns the table to
export, `set(t)` puts an imported table in place (return `false, message` to
refuse it). The text is read before the question shows: a wrong or damaged
text never asks.

**Settings as text**: `lib.Serialize(value)` / `lib.Deserialize(text)` and
`lib.Encode(tag, value)` / `lib.Decode(tag, text)` (`lib` is `LibStub("LibFlatyUI-1.0")`). The reader is a parser,
not `loadstring`: it reads tables, strings, numbers, true, false and nil
only, so a pasted text can't run code. `Decode` returns the value, or nil
and `"other"` (another tag) or `"damaged"`.

### Addon card and minimap button

**`UI.MinimapButton(opts)`**: the addon's minimap button, the same in every
addon. It needs LibDBIcon and LibDataBroker embedded by the addon. Call it at
`PLAYER_LOGIN`, once the saved settings exist. `name`, `version`, `icon`,
`db` (LibDBIcon's saved table), `onClick()`, and optional `rightClick =
{ label, func }`, `info()` (lines under the title, such as the profile in
use) and `onToggle()`. The tooltip shows the name and version, the `info`
lines, then what each click does. Returns `:IsShown()`, `:SetShown(on)`,
`:Refresh()`.

**`UI.AddonCard(page, col, opts)`**: the "Addon" card of the General page:
`minimap` (the `MinimapButton` object) gives a "Minimap button" check,
`language = { get, set }` an English / Español choice (in `set`, change the
language and call `UI.Rebuild`), `rows(card)` more rows.

### Helpers

| Function | Use |
|---|---|
| `UI.Row(parent, height, opts)` | base of a custom row |
| `UI.Text(parent, text, font, color)` | font string with the theme font |
| `UI.Backdrop(frame, bg, border)` | flat 1 px border background |
| `UI.Tip(frame, title, text)` | tooltip on any frame |
| `UI.SetEnabled(frame, on)` | grey out any frame without moving it |
| `UI.ScrollBar(parent, onScroll)` | the themed scroll bar (`SetRange`, `SetPos`) |
| `UI.CloseMenu()` | close the open dropdown list |
| `UI.pct`, `UI.px` | slider formats |

## Media

The lib ships a basic set of textures, fonts and shapes in `Media/`, so an
addon never depends on SharedMedia. Every item is named `Flaty: <name>` and
is registered in LibSharedMedia-3.0 when an addon loads it.

| Type (`kind`) | Flaty items | The game's, also listed |
|---|---|---|
| `statusbar` | Smooth, Gradient, Gradient reverse, Soft, Dark, Striped | Flat, Blizzard, Raid frames, Arena frames, Pet battles, Gloss, Skills |
| `background` | Gradient up, down, left, right | Solid, Raid frames · background |
| `border` (backdrop edge files) | Pixel, Glow, Shadow | Tooltip, Dialog |
| `font` | Inter, Roboto Condensed, Rubik, Oswald, Manrope, Nunito | Friz Quadrata, Arial Narrow, Skurri, Morpheus |
| shapes | Square, Slightly rounded, Rounded square, Round, and a rounded square for every percent from 0 (square) to 100 (round) | |

All textures are white, so a color tints them (use black for a shadow). Fonts are
under the SIL Open Font License (`Media/Fonts/LICENSES`).

**Embedding:** the files are read from the copy that runs, found from the
addon that loads it. Embed the lib at `Libs\LibFlatyUI-1.0` in your addon.

| Function | Use |
|---|---|
| `UI.MediaList(kind, { none = true })` | dropdown options: ours, the game's, then SharedMedia's; fonts drawn in their font, bars and backgrounds with a sample |
| `UI.Media(kind, name)` | path of an item by its shown name, for defaults: `UI.Media("statusbar", "Flaty: Smooth")` |
| `UI.ResolveMedia(path)` | a saved path ready to use; nil when its addon is not loaded. Use it in dropdown getters too |
| `UI.SetBarTexture(bar, path)` | status bar texture; `"none"` hides the fill |
| `UI.SetBgTexture(tex, path)` | texture or atlas; `"none"` hides it |
| `UI.SetFontFile(fs, path, size, flags)` | font with the game's font as fallback |
| `UI.ShapeList()`, `UI.GetShape(key)` | shapes: `{ key, name, mask, glow, hole }` |
| `UI.ShapeEdge(key, angle, halfW, halfH, extra)` | x, y of the shape's edge in a direction (degrees, 0 right, 90 up), plus `extra` px past it: icons around a minimap |
| `UI.Rounded(pct)` | key of the rounded square with `pct`% round corners (`"r0"`-`"r100"`), for a Corners slider |
| `UI.SetShapeMask(texture, key)` | cut a texture to a shape |
| `UI.SetShapeRing(texture, key, size)` | cut a texture to the shape's outline, `size` px thick and empty inside: a border under a see-through background. Size the texture first |
| `UI.ShapeBorder(frame)` | border and glow of a shape behind a frame: `:SetShape(key)`, `:SetBorder(size, color)`, `:SetGlow(color)` |
| `LibStub("LibFlatyUI-1.0").RegisterShape(def)` | add a shape: `{ key, name, mask, glow, hole }` (`hole` optional) |

Save the path the dropdown gives. A path into another addon's copy of the lib
still works: `ResolveMedia` finds the file in the copy that runs.

```lua
card:Add(UI.Dropdown(card, "Texture", function() return UI.MediaList("statusbar") end,
    function() return UI.ResolveMedia(db.texture) end,
    function(v) db.texture = v end))
UI.SetBarTexture(myBar, db.texture)
```

A shape's mask works with `Minimap:SetMaskTexture(UI.GetShape(key).mask)`.
Its glow file holds the shape in its middle 3/4; `ShapeBorder` places it.
Its hole file holds the shape inside out in its middle half; `SetShapeRing`
places it (`tools/make-holes.mjs` makes them from the masks).

`ShapeBorder` draws the border as a filled shape behind the frame, so it
needs an opaque frame. Under a see-through background, use a ring:

```lua
local bg = f:CreateTexture(nil, "BACKGROUND", nil, 1)
bg:SetTexture(UI.GetShape(key).mask)
bg:SetVertexColor(0, 0, 0, 0.4)         -- see-through
local edge = f:CreateTexture(nil, "BACKGROUND", nil, 2)
edge:SetTexture("Interface\\Buttons\\WHITE8X8")
edge:SetVertexColor(1, 1, 1, 1)
edge:SetSize(w, h)
UI.SetShapeRing(edge, key, 1)           -- 1 px border, nothing inside
```

## Theme

Pass any of these to `:New(theme)`. Colors are `{ r, g, b[, a] }`.

| Key | Default | Use |
|---|---|---|
| `accent` | green | brand color: titles, checks, selection, thumbs |
| `window`, `windowBorder`, `header`, `nav`, `navSelected` | dark | window parts (`navSelected`: `selected`) |
| `selected` | a dark shade of the accent | the fill of what is picked or on (a segment, an icon button, the current step) |
| `button`, `border`, `field`, `fieldDark` | dark | controls |
| `card`, `cardBorder` | dark | cards |
| `text`, `muted`, `danger`, `success` | | text colors |
| `textSoft`, `dim`, `disabled` | greys | names in lists and navigation; column titles and secondary values; items turned off |
| `labelFont`, `titleFont` | `GameFontHighlightSmall`, `GameFontNormal` | fonts |
| `rowHeight` | 18 | height of a one-line control |
| `gap` | 10 | space between rows of a card |
| `cardGap` | 20 | space between cards and columns |
| `subGap` | 2 | space above a sub-option |
| `pad` | 10 | inner margin of a card |
| `pageMargin` | 16 | space left and right of the cards in a window |
