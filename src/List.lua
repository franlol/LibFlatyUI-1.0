-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: List
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end
local I = lib.internal
local DarkOn = I.DarkOn
local Animate, Jump = I.Animate, I.Jump
local FLAT = I.FLAT
local Gradient = I.Gradient
local NewChevron = I.NewChevron
local NewTick = I.NewTick
local NewTriangle = I.NewTriangle

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent
    local CONFIRM_TIME = P.CONFIRM_TIME
    local Changed = P.Changed
    local DOUBLE_CLICK = P.DOUBLE_CLICK
    local Hover = P.Hover
    local Register = P.Register
    local Row = P.Row
    local S = P.S
    local StyleButton = P.StyleButton

    ---------------------------------------------------------------------------
    -- List: one widget for every list. A dark box that always shows `rows`
    -- rows (it does not shrink to its content) and scrolls when longer.
    --
    --   Row:  [box] [lead] Name ................ secondary  TAG  [x]
    --
    -- Every piece but the name is optional:
    --   opts.items()               -> the rows (already flattened, see groups)
    --   opts.label(item, i)        -> name text
    --   opts.off(item)             -> true: name dimmed (hidden / disabled item)
    --   opts.lead                  = "icon" | "swatch" | "dot"
    --   opts.icon(item)            -> texture             (lead = "icon")
    --   opts.color(item)           -> { r, g, b } or nil  (lead = "swatch"/"dot")
    --   opts.secondary(item)       -> grey text on the right (ID, count...)
    --   opts.tag(item)             -> text, { r, g, b }: short label in its own
    --                                 column (as wide as the longest, up to
    --                                 opts.tagWidth, default 90)
    --   opts.columns               = { name, secondary, tag }: column titles
    --                                 in a strip on top (adds height)
    --   opts.selected(item, i)     -> true for the selected row (returning the
    --                                 selected index also works)
    --   opts.onSelect(i, item)
    --   opts.checked(item)         -> true | false | "partial": check box on
    --                                 each row; on a group header "partial"
    --                                 shows a dash (some of the group);
    --                                 nil: no box on that row (the space
    --                                 stays, so the names line up)
    --   opts.onCheck(item, value)  without onSelect, a row click toggles too
    --   opts.onRemove(i, item)     red x on every row. The first click marks
    --                                 the row ("Click again to confirm", it
    --                                 wins the space over name and tag); the
    --                                 second removes it. A double click does
    --                                 not count; after 3 s it goes back.
    --                                 The addon keeps its own selection right.
    --   opts.canRemove(item)       -> false: no x on that row (built-in
    --                                 items, children of a group...)
    --   opts.confirmRemove = false x removes at once
    --   opts.onReorder(from, to)   rows can be dragged; the others slide
    --   opts.onDropOn(from, to)    with onReorder: rows can also be dropped
    --                                 on a row. While dragging, the other
    --                                 rows stay still: over the middle half
    --                                 of a row it lights up (drop on it);
    --                                 over its top or bottom quarter an
    --                                 accent line marks the gap (move there)
    --   opts.canDropOn(item, target) -> false: that row is not a target
    --   opts.indent(item)          -> levels (0 or nil: none): the row sits
    --                                 14 px in per level, with a thin elbow
    --                                 joining it to the row above (a part
    --                                 of the row above, like joined lines)
    --   opts.spell(item)           -> spell ID: spell tooltip on hover; Ctrl or
    --                                 Shift click with the chat open links it
    --   opts.link(item)            -> an item link: a modified click does what
    --                                 it does on a bag item (Shift: into the
    --                                 open chat, else the auction house
    --                                 search; Ctrl: try it on)
    --   opts.empty                 text shown when there are no rows (or a
    --                                 function that returns it)
    --   opts.rows                  visible rows (default 8)
    --   opts.rowHeight             default 20
    --   opts.decorate(row, item, i) extra pieces per row (row.name, alias
    --                                 row.text)
    -- Live lists (a feed of found things: auctions, loot...):
    --
    --   Row:  [icon] Name ......... secondary  cell  cell  TAG  [Action]
    --                sub line
    --
    --   opts.nameColor(item)       -> { r, g, b }: name color (item quality)
    --   opts.sub(item)             -> grey second line under the name (give
    --                                 the list a rowHeight of 30 or more)
    --   opts.iconSize              icon side (default 16)
    --   opts.iconBorder(item)      -> { r, g, b } or nil: 1 px frame around it
    --   opts.cells = { { title, width, text = fn(item), color = fn(item) or
    --                  { r, g, b } }, ... }: value columns, right-aligned,
    --                                 left to right after the secondary; the
    --                                 titles go in the columns strip.
    --                                 A cell with chart = fn(item) -> data
    --                                 (see UI.Chart) draws a small chart
    --                                 instead (a trend); height optional.
    --                                 A cell with check = fn(item) -> true,
    --                                 false or nil (a dash: not possible) and
    --                                 onCheck = fn(item, value) is a check
    --                                 box; dim = fn(item) -> true: it dims
    --                                 (on, but something else turns it off)
    --   opts.tag(item)             a third return true draws the tag filled
    --                                 (a pill in its color, dark text)
    --   opts.action = { text = fn(item) -> label or nil (no button),
    --                   onClick(i, item), style = fn(item) -> "accent" or nil,
    --                   enabled = fn(item), width (default 56) }
    --                                 a button at the end of the row. Its
    --                                 click is a real mouse click (allowed
    --                                 for actions the game protects)
    --   opts.faded(item)           -> true: the row's texts dim (done, gone)
    --   opts.glow(item)            -> true: accent frame and a soft light
    --                                 from the left (the best one)
    --   opts.flash(item)           -> true: the row lights up once, the first
    --                                 time the list shows that item
    --   opts.tooltip(item, tip)    fills the tooltip (GameTooltip, owned and
    --                                 shown for you) when hovering the row
    -- Groups: rows { header = true, label, count, closed, off } open and
    -- close with a chevron (opts.onToggle(item) changes `closed`); the
    -- items under an open header follow it in items(). Opening and closing
    -- slides the rows.
    -- opts.richHeaders = true: a header is a full row too (a thing that
    -- opens to show its parts): label(), lead, secondary(), tag, check box,
    -- x and spell tooltip like any row, with the chevron in front. A header
    -- with leaf = true has nothing to open (no chevron).
    -- Texts that do not fit end in "..." and show whole on hover. The name
    -- keeps at least 80 px; the secondary takes at most 40% of the row.
    ---------------------------------------------------------------------------
    function UI.List(parent, opts)
        local h = opts.rowHeight or 20
        local shown = opts.rows or 8
        local hh = opts.columns and 18 or 0   -- column titles strip
        local r = Row(parent, shown * h + 2 + hh, opts)
        local box = CreateFrame("Frame", nil, r, "BackdropTemplate")
        box:SetAllPoints()
        UI.Backdrop(box, T.fieldDark, T.border)
        box:SetFrameLevel(r:GetFrameLevel())
        r:SetClipsChildren(true)   -- sliding rows stay inside

        local offset, lines = 0, {}
        local grouped = false
        local inset = 1                   -- right margin of the rows (12 with the scroll bar)
        local tagW = 0                    -- fits the longest tag (set on refresh)
        local rowW = 200                  -- width the card gives the list
        local RIGHT0 = opts.onRemove and 25 or 6   -- space kept for the x
        local MIN_NAME = 80
        local ICON = opts.iconSize or 16
        local CELLS = opts.cells or {}
        local ACT = opts.action
        local ACT_W = ACT and (ACT.width or 56) or 0
        local seen = setmetatable({}, { __mode = "k" })   -- items already flashed
        local function CellColor(c, item)
            local col = c.color
            if type(col) == "function" then col = col(item) end
            return col or T.text
        end
        local HEADER_X, ITEM_X = 22, 32   -- grouped rows sit 10 px in from their header
        local INDENT = 14                 -- one level of opts.indent
        local rowsNow = {}                -- the rows of the last refresh

        local function IsSelected(item, i)
            if not opts.selected then return false end
            local s = opts.selected(item, i)
            if type(s) == "number" then return s == i end
            return s and true or false
        end

        -- width of a text without limits; the measuring string sits in an
        -- invisible frame (its own alpha resets when its font changes)
        local meterHolder = CreateFrame("Frame", nil, r)
        meterHolder:SetSize(1, 1)
        meterHolder:SetPoint("TOPLEFT")
        meterHolder:SetAlpha(0)
        local meter = meterHolder:CreateFontString(nil, "OVERLAY", T.labelFont)
        meter:SetPoint("TOPLEFT")
        -- widths already measured: a refresh measures the tag of every item
        -- (the tag column fits the longest); emptied when it grows too big
        local widths, nWidths = {}, 0
        local function Measure(text)
            if not text or text == "" then return 0 end
            local w = widths[text]
            if w then return w end
            meter:SetText(text)
            w = math.ceil(meter:GetStringWidth())
            if nWidths >= 1000 then widths, nWidths = {}, 0 end
            widths[text], nWidths = w, nWidths + 1
            return w
        end

        -- column titles
        local cols
        if opts.columns then
            cols = CreateFrame("Frame", nil, r)
            cols:SetPoint("TOPLEFT", 1, -1)
            cols:SetPoint("TOPRIGHT", -1, -1)
            cols:SetHeight(hh)
            cols:SetFrameLevel(box:GetFrameLevel() + 2)
            local bg = cols:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, 0.04)
            local line = cols:CreateTexture(nil, "BORDER")
            line:SetPoint("BOTTOMLEFT")
            line:SetPoint("BOTTOMRIGHT")
            line:SetHeight(1)
            line:SetColorTexture(unpack(T.cardBorder))
            cols.name = UI.Text(cols, opts.columns.name or "", T.labelFont, T.dim)
            cols.sec = UI.Text(cols, opts.columns.secondary or "", T.labelFont, T.dim)
            cols.sec:SetJustifyH("RIGHT")
            cols.tag = UI.Text(cols, opts.columns.tag or "", T.labelFont, T.dim)
            for _, fs in ipairs({ cols.name, cols.sec, cols.tag }) do fs:SetWordWrap(false) end
            cols.cells = {}
            for i, c in ipairs(CELLS) do
                local fs = UI.Text(cols, c[1] or "", T.labelFont, T.dim)
                fs:SetJustifyH(c.check and "CENTER" or "RIGHT")
                fs:SetWordWrap(false)
                cols.cells[i] = fs
            end
        end

        local bar = UI.ScrollBar(r, function(v)
            offset = v
            r.Refresh()
        end)
        bar:SetPoint("TOPRIGHT", -2, -2 - hh)
        bar:SetPoint("BOTTOMRIGHT", -2, 2)
        bar:SetFrameLevel(box:GetFrameLevel() + 6)
        r:EnableMouseWheel(true)
        r:SetScript("OnMouseWheel", function(_, d)
            if r.dragging then return end
            offset = offset - d
            r.Refresh()
        end)

        local empty = UI.Text(r, "", T.labelFont, T.muted)
        empty:SetPoint("LEFT", 12, -hh / 2)
        empty:SetPoint("RIGHT", -12, -hh / 2)
        empty:SetJustifyH("CENTER")
        empty:SetWordWrap(true)

        -- row slot i, moved down by `shift` pixels (animations)
        local function PlaceLine(line, i, shift)
            local y = -1 - hh - (i - 1) * h - (shift or 0)
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", 1, y)
            line:SetPoint("TOPRIGHT", -inset, y)
        end

        -- Opening or closing a group: each row starts where its item was
        -- (prevPos) and eases to its place; new rows come out from under
        -- their header and fade in.
        local prevPos, prevOffset, toggled = {}, 0, nil
        local slider = CreateFrame("Frame", nil, r)
        local function Slide(_, elapsed)
            local k = math.min(1, elapsed * 14)
            local busy = false
            for i, line in ipairs(lines) do
                if line:IsShown() and ((line.shift or 0) ~= 0 or line:GetAlpha() < 1) then
                    line.shift = line.shift - line.shift * k
                    if math.abs(line.shift) < 0.5 then line.shift = 0 end
                    line:SetAlpha(math.min(1, line:GetAlpha() + elapsed / 0.2))
                    PlaceLine(line, i, line.shift)
                    busy = true
                end
            end
            if not busy then slider:SetScript("OnUpdate", nil) end
        end

        -- remove: the row waiting for the second click. Same rules as the
        -- shared two-step click (TwoStep), but the armed state belongs to the
        -- item, not to a button: rows are reused while the list scrolls.
        local armed, armToken, armedAt = nil, 0, 0
        r:HookScript("OnHide", function() armed = nil end)

        -- Drag to reorder. The mouse is followed by hand from the press until
        -- the button is released (OnDragStart/Stop start late, so the row
        -- jumped, and a missed stop left it stuck).
        -- Plain lists: the other rows slide to show where the row will land.
        -- Lists with opts.onDropOn: the other rows stay still so each one can
        -- be reached. Over the middle half of a row, that row lights up (drop
        -- on it); over its top or bottom quarter, an accent line shows the gap
        -- the row will land in.
        local dragFrom, dragLine, grab, press
        local function CursorY()
            local _, cy = GetCursorPosition()
            return cy / r:GetEffectiveScale()
        end
        -- the dragged row's top, in pixels below the first visible row; with
        -- onDropOn it may go half a row past both ends (to reach the gaps
        -- before the first row and after the last)
        local function DragTop()
            local n = math.min(shown, #rowsNow - offset)
            local slack = opts.onDropOn and h / 2 or 0
            local y = (r:GetTop() - 1 - hh) - CursorY() - grab
            return math.max(-slack, math.min((n - 1) * h + slack, y))
        end
        local function DropIndex()
            local i = math.floor((DragTop() + h / 2) / h) + 1 + offset
            return math.max(1, math.min(#rowsNow, i))
        end
        -- where the dragged row lands: on (a row index to drop on) or to (the
        -- index it takes when moved), and gap (the entry it lands before)
        local function Target()
            if not opts.onDropOn then return nil, DropIndex() end
            local list = rowsNow   -- no refresh while dragging: the shown rows
            local n = #list
            local rel = (DragTop() + h / 2) / h
            local slot = math.floor(rel)
            local frac = rel - slot
            local idx = slot + 1 + offset
            local gap
            if idx < 1 + offset then
                gap = 1 + offset           -- above the first visible row
            elseif idx > n then
                gap = n + 1                -- below the last row
            else
                local target = list[idx]
                if frac >= 0.25 and frac <= 0.75 and idx ~= dragFrom
                    and not (type(target) == "table" and target.header)
                    and (not opts.canDropOn or opts.canDropOn(list[dragFrom], target)) then
                    return idx
                end
                gap = frac < 0.5 and idx or idx + 1
            end
            local to = gap > dragFrom and gap - 1 or gap
            return nil, math.max(1, math.min(n, to)), gap
        end
        local function DropMark(line, on)
            if on and not line.dropMark then
                line.dropMark = line:CreateTexture(nil, "ARTWORK")
                line.dropMark:SetAllPoints()
                line.dropMark:SetColorTexture(A[1], A[2], A[3], 0.3)
            end
            if line.dropMark then line.dropMark:SetShown(on) end
        end
        local gapMark
        local function GapMark(gap)
            if gap and not gapMark then
                gapMark = r:CreateTexture(nil, "OVERLAY")
                gapMark:SetHeight(2)
                gapMark:SetColorTexture(A[1], A[2], A[3], 1)
            end
            if not gapMark then return end
            gapMark:SetShown(gap ~= nil)
            if gap then
                local y = -1 - hh - (gap - 1 - offset) * h + 1
                gapMark:ClearAllPoints()
                gapMark:SetPoint("TOPLEFT", 6, y)
                gapMark:SetPoint("TOPRIGHT", -inset - 6, y)
            end
        end
        local function DragUpdate(elapsed)
            PlaceLine(dragLine, 1, DragTop())
            local on, to, gap = Target()
            if opts.onDropOn then
                GapMark(not on and to ~= dragFrom and gap or nil)
                for i, line in ipairs(lines) do
                    if line ~= dragLine and line:IsShown() then
                        DropMark(line, i + offset == on)
                        line.shift = 0
                        PlaceLine(line, i)
                    end
                end
                return
            end
            local k = math.min(1, elapsed * 14)
            for i, line in ipairs(lines) do
                if line ~= dragLine and line:IsShown() then
                    local idx = i + offset
                    local target = 0
                    if dragFrom < to and idx > dragFrom and idx <= to then target = -h
                    elseif dragFrom > to and idx >= to and idx < dragFrom then target = h end
                    line.shift = (line.shift or 0) + (target - (line.shift or 0)) * k
                    if math.abs(line.shift - target) < 0.5 then line.shift = target end
                    PlaceLine(line, i, line.shift)
                end
            end
        end
        local function StartDrag(line)
            grab = line:GetTop() - press.y   -- keeps the grab point: no jump
            dragFrom, dragLine = line.index, line
            r.dragging = true
            line:SetFrameLevel(box:GetFrameLevel() + 4)
            line.bg:SetColorTexture(A[1], A[2], A[3], 0.35)
        end
        local function FinishDrag()
            r:SetScript("OnUpdate", nil)
            press = nil
            if not r.dragging then return end
            local on, to = Target()
            local from, line = dragFrom, dragLine
            dragFrom, dragLine, r.dragging = nil, nil, nil
            line:SetFrameLevel(box:GetFrameLevel() + 2)
            line.justDropped = true   -- the click that follows the release is ignored
            for _, l in ipairs(lines) do
                l.shift = 0
                DropMark(l, false)
            end
            GapMark(nil)
            if on then
                opts.onDropOn(from, on)
            elseif to ~= from then
                opts.onReorder(from, to)
            end
            Changed()
            r.Refresh()
        end
        local function Watch(_, elapsed)
            if not IsMouseButtonDown("LeftButton") then FinishDrag() return end
            if not r.dragging then
                if math.abs(CursorY() - press.y) < 4 then return end
                StartDrag(press.line)
            end
            DragUpdate(elapsed)
        end

        local function Toggle(item, value)
            opts.onCheck(item, value)
            Changed()
        end

        -- a check box in a value column; a dash where there is none
        local function CheckCell(line, c)
            local cell = CreateFrame("Frame", nil, line)
            cell:SetHeight(h)
            local box = CreateFrame("Button", nil, cell, "BackdropTemplate")
            box:SetSize(14, 14)
            box:SetPoint("CENTER")
            box:SetHitRectInsets(-10, -10, -3, -3)
            box.borderColor = T.border
            UI.Backdrop(box, T.field)
            box.mark = NewTick(box, A)
            box:SetScript("OnEnter", function(self) Hover(self, true) end)
            box:SetScript("OnLeave", function(self) Hover(self, false) end)
            box:SetScript("OnClick", function()
                if not line.item then return end
                c.onCheck(line.item, not c.check(line.item))
                Changed()
            end)
            cell.none = UI.Text(cell, "-", T.labelFont, T.disabled)
            cell.none:SetPoint("CENTER")
            function cell:Paint(item)
                local state = c.check(item)
                box:SetShown(state ~= nil)
                self.none:SetShown(state == nil)
                box.mark:SetShown(state and true or false)
                box:SetAlpha(c.dim and c.dim(item) and 0.4 or 1)
            end
            return cell
        end

        local function NewLine(i)
            local line = CreateFrame("Button", nil, r)
            line:SetHeight(h)
            PlaceLine(line, i)
            line:SetFrameLevel(box:GetFrameLevel() + 2)
            line.bg = line:CreateTexture(nil, "BACKGROUND")
            line.bg:SetAllPoints()
            local hl = line:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.07)
            line.bar = line:CreateTexture(nil, "ARTWORK")
            line.bar:SetPoint("TOPLEFT")
            line.bar:SetPoint("BOTTOMLEFT")
            line.bar:SetWidth(2)
            line.bar:SetColorTexture(A[1], A[2], A[3], 1)
            -- faint line above a group header (not above the first row)
            line.sep = line:CreateTexture(nil, "BORDER")
            line.sep:SetPoint("TOPLEFT", 6, 0)
            line.sep:SetPoint("TOPRIGHT", -6, 0)
            line.sep:SetHeight(1)
            line.sep:SetColorTexture(1, 1, 1, 0.06)
            line.exp = NewChevron(line, T.dim)
            line.exp:SetPoint("LEFT", 6, 0)
            if opts.checked then
                local c = CreateFrame("Button", nil, line, "BackdropTemplate")
                c:SetSize(14, 14)
                c.borderColor = T.border
                UI.Backdrop(c, T.field)
                c.mark = NewTick(c, A)
                c:SetScript("OnEnter", function(self) Hover(self, true) end)
                c:SetScript("OnLeave", function(self) Hover(self, false) end)
                c:SetScript("OnClick", function(self)
                    local l = self:GetParent()
                    if l.item then Toggle(l.item, opts.checked(l.item) ~= true) end
                end)
                line.check = c
            end
            line.lead = line:CreateTexture(nil, "ARTWORK")
            line.name = UI.Text(line, "")
            line.name:SetWordWrap(false)
            line.sec = UI.Text(line, "", T.labelFont, T.muted)
            line.sec:SetJustifyH("RIGHT")
            line.sec:SetWordWrap(false)
            line.tag = UI.Text(line, "")
            line.tag:SetWordWrap(false)
            line.tagBg = line:CreateTexture(nil, "ARTWORK", nil, -1)
            line.tagBg:SetPoint("TOPLEFT", line.tag, "TOPLEFT", -4, 3)
            line.tagBg:SetPoint("BOTTOMLEFT", line.tag, "BOTTOMLEFT", -4, -3)
            line.tagBg:Hide()
            if opts.sub then
                line.sub = UI.Text(line, "", T.labelFont, T.muted)
                line.sub:SetWordWrap(false)
            end
            if opts.iconBorder then
                line.leadBorder = line:CreateTexture(nil, "BORDER")
                line.leadBorder:SetPoint("TOPLEFT", line.lead, "TOPLEFT", -1, 1)
                line.leadBorder:SetPoint("BOTTOMRIGHT", line.lead, "BOTTOMRIGHT", 1, -1)
            end
            line.cells = {}
            for i, c in ipairs(CELLS) do
                if c.chart then
                    line.cells[i] = UI.MiniChart(line, c.height or math.min(18, h - 6))
                elseif c.check then
                    line.cells[i] = CheckCell(line, c)
                else
                    local fs = UI.Text(line, "")
                    fs:SetJustifyH("RIGHT")
                    fs:SetWordWrap(false)
                    line.cells[i] = fs
                    if c.arrow then fs.arrow = NewTriangle(line) end
                end
            end
            if opts.glow then
                -- accent frame plus a light that fades out to the right
                line.light = line:CreateTexture(nil, "BACKGROUND", nil, 1)
                line.light:SetAllPoints()
                Gradient(line.light, "HORIZONTAL", A, 0.25, 0)
                line.frame = CreateFrame("Frame", nil, line, "BackdropTemplate")
                line.frame:SetAllPoints()
                line.frame:SetBackdrop({ edgeFile = FLAT, edgeSize = 1 })
                line.frame:SetBackdropBorderColor(A[1], A[2], A[3], 1)
            end
            if opts.flash then
                line.flashTex = line:CreateTexture(nil, "BACKGROUND", nil, 2)
                line.flashTex:SetAllPoints()
                line.flashTex:SetColorTexture(A[1], A[2], A[3], 1)
                line.flashTex:SetAlpha(0)
                line.flashPaint = function(k) line.flashTex:SetAlpha(0.35 * k) end
            end
            if ACT then
                line.act = UI.Button(line, "", ACT_W, math.min(22, h - 4), function(self)
                    local l = self:GetParent()
                    if not l.item or (ACT.enabled and not ACT.enabled(l.item)) then return end
                    ACT.onClick(l.index, l.item)
                    Changed()
                end)
                line.act:SetPoint("RIGHT", -RIGHT0, 0)
            end

            if opts.onRemove then
                line.remove = UI.IconButton(line, "close", 16, function(self)
                    local l = self:GetParent()
                    if not l.item then return end
                    -- a double click is not a confirmation
                    if armed == l.item and GetTime() - armedAt < DOUBLE_CLICK then return end
                    if opts.confirmRemove ~= false and armed ~= l.item then
                        armed, armedAt = l.item, GetTime()
                        armToken = armToken + 1
                        local mine = armToken
                        C_Timer.After(CONFIRM_TIME, function()
                            if armToken == mine and armed then
                                armed = nil
                                r.Refresh()
                            end
                        end)
                        r.Refresh()
                        return
                    end
                    armed = nil
                    opts.onRemove(l.index, l.item)
                    Changed()
                end, { style = "danger" })
                line.remove:SetPoint("RIGHT", -3, 0)
            end

            line:SetScript("OnClick", function(self)
                local item = self.item
                if self.justDropped then
                    self.justDropped = nil
                    return
                end
                if not item then return end
                -- an item row: a modified click as on a bag item
                local link = opts.link and IsModifiedClick() and not (type(item) == "table" and item.header)
                    and opts.link(item)
                if link and HandleModifiedItemClick(link) then return end
                -- a spell row, modified click with the chat open: its link
                local id = opts.spell and not (type(item) == "table" and item.header) and opts.spell(item)
                if id and (IsControlKeyDown() or IsShiftKeyDown()) and ChatFrameUtil
                    and ChatFrameUtil.GetActiveWindow() then
                    local link = C_Spell.GetSpellLink(id)
                    if link then ChatFrameUtil.InsertLink(link) end
                    return
                end
                if type(item) == "table" and item.header then
                    if item.leaf then return end
                    toggled = item   -- the next refresh slides the rows
                    if opts.onToggle then opts.onToggle(item) end
                    Changed()
                elseif opts.onSelect then
                    opts.onSelect(self.index, item)
                    Changed()
                elseif opts.checked then
                    local state = opts.checked(item)
                    if state ~= nil then Toggle(item, state ~= true) end
                end
            end)
            -- tooltip: the spell, and the full texts when they were cut
            line:SetScript("OnEnter", function(self)
                if not self.item then return end
                if opts.tooltip and not (type(self.item) == "table" and self.item.header and not opts.richHeaders) then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    opts.tooltip(self.item, GameTooltip)
                    GameTooltip:Show()
                    return
                end
                local id = (not (type(self.item) == "table" and self.item.header) or opts.richHeaders) and opts.spell and opts.spell(self.item)
                if not id and not self.cut then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if id then
                    GameTooltip:SetSpellByID(id)
                else
                    GameTooltip:SetText(self.fullName or "", 1, 1, 1)
                end
                if self.cut and self.fullSec and self.fullSec ~= "" then
                    GameTooltip:AddLine(self.fullSec, T.muted[1], T.muted[2], T.muted[3], true)
                end
                GameTooltip:Show()
            end)
            line:SetScript("OnLeave", function() GameTooltip:Hide() end)
            if opts.onReorder then
                line:SetScript("OnMouseDown", function(self, button)
                    self.justDropped = nil
                    if button ~= "LeftButton" or not self.item or (type(self.item) == "table" and self.item.header) then return end
                    press = { line = self, y = CursorY() }
                    r:SetScript("OnUpdate", Watch)
                end)
                line:SetScript("OnMouseUp", function()
                    if press or r.dragging then FinishDrag() end
                end)
            end
            lines[i] = line
            return line
        end

        -- check box at x; returns where the next piece starts (a row without
        -- a box keeps its space, so the names line up)
        local function PaintCheck(line, item, x)
            local c = line.check
            if not c then return x end
            local state = opts.checked(item)
            c:SetShown(state ~= nil)
            c:ClearAllPoints()
            c:SetPoint("LEFT", x, 0)
            c.mark:SetPartial(state == "partial")
            c.mark:SetShown(state and true or false)
            return x + 14 + 6
        end

        -- The tag column, then the value cells, leftwards from right (a row
        -- and the titles strip share it). tagOn false: the tag takes no room;
        -- cellsOn false: the cells hide. Returns the next free right edge.
        local function PlaceColumns(tag, cells, right, tagOn, cellsOn)
            tag:ClearAllPoints()
            tag:SetPoint("RIGHT", -right, 0)
            tag:SetWidth(math.max(1, tagW))
            if tagW > 0 and tagOn then right = right + tagW + 8 end
            for i = #CELLS, 1, -1 do
                local fs, cw = cells[i], CELLS[i][2] or 50
                fs:ClearAllPoints()
                fs:SetPoint("RIGHT", -right, 0)
                fs:SetWidth(cw)
                fs:SetShown(cellsOn)
                if cellsOn then right = right + cw + 8 end
            end
            return right
        end

        -- Shares the row from the right: [x], tag column, secondary (up to
        -- 40%, never leaving the name under MIN_NAME), then the name.
        -- doomed (waiting for the second click on x): the message wins, the
        -- tag hides and the name gives up the space the message needs.
        local function Fit(line, nameX, secText, tagText, doomed, cellsOn)
            local W = rowW - 1 - inset
            local right = RIGHT0
            if ACT then right = right + ACT_W + 8 end
            line.tag:SetText(doomed and "" or (tagText or ""))
            if line.tagBg:IsShown() then line.tagBg:SetWidth(Measure(tagText) + 8) end
            right = PlaceColumns(line.tag, line.cells, right, not doomed, cellsOn and not doomed and true or false)
            for _, fs in ipairs(line.cells) do
                if fs.arrow and not fs:IsShown() then fs.arrow:Hide() end
            end

            local sw = Measure(secText)
            local avail = W - right - nameX - 8
            local secW
            if doomed then
                secW = math.min(sw, math.max(0, avail))
            else
                secW = math.min(sw, math.max(0, math.min(math.floor(W * 0.4), avail - MIN_NAME)))
            end
            line.sec:ClearAllPoints()
            line.sec:SetPoint("RIGHT", -right, 0)
            line.sec:SetWidth(math.max(1, secW))
            line.sec:SetText(secText or "")
            line.sec:SetShown(secW > 0)
            if secW > 0 then right = right + secW + 8 end

            local nw = W - right - nameX
            local subOn = line.sub and line.sub:GetText() ~= nil and line.sub:GetText() ~= ""
            line.name:ClearAllPoints()
            line.name:SetPoint("LEFT", nameX, subOn and 6 or 0)
            line.name:SetWidth(math.max(1, nw))
            line.name:SetShown(nw >= 12)
            if line.sub then
                line.sub:ClearAllPoints()
                line.sub:SetPoint("LEFT", nameX, -7)
                line.sub:SetWidth(math.max(1, nw))
                line.sub:SetShown(subOn and nw >= 12)
            end
            line.fullName, line.fullSec = line.name:GetText(), secText
            line.cut = Measure(line.fullName) > nw or sw > secW
        end

        -- Group headers are structure, not state: same small font as the
        -- rows and neutral colors (the accent is for selection and checks);
        -- the chevron, the separator and the indent carry the hierarchy.
        -- faded rows: every text and the icon dim (the action stays readable)
        local function SetDim(line, a)
            line.name:SetAlpha(a)
            line.sec:SetAlpha(a)
            line.tag:SetAlpha(a)
            line.tagBg:SetAlpha(a)
            line.lead:SetAlpha(a)
            if line.sub then line.sub:SetAlpha(a) end
            if line.leadBorder then line.leadBorder:SetAlpha(a) end
            for _, fs in ipairs(line.cells) do fs:SetAlpha(a) end
        end

        local function PaintHeader(line, item)
            SetDim(line, 1)
            line.bg:SetColorTexture(1, 1, 1, 0)
            line.sep:SetShown(line.index > 1)
            line.bar:Hide()
            line.lead:Hide()
            -- animated only when this same group was toggled (not when the
            -- row slot now shows another group)
            local same = line.expItem == item
            line.expItem = item
            line.exp:SetOpen(not item.closed, same)
            line.exp:Show()
            line.name:SetText(item.label or "")
            if item.off then line.name:SetTextColor(unpack(T.disabled))
            else line.name:SetTextColor(unpack(T.textSoft)) end
            line.sec:SetTextColor(unpack(T.dim))
            line.tagBg:Hide()
            if line.sub then line.sub:SetText("") end
            if line.leadBorder then line.leadBorder:Hide() end
            if line.act then line.act:Hide() end
            if line.light then line.light:Hide() line.frame:Hide() end
            if line.flashTex then Jump(line, 0, line.flashPaint) end
            Fit(line, PaintCheck(line, item, HEADER_X), item.count, nil, false)
            if line.remove then line.remove:Hide() end
        end

        -- the row lights up and fades out once
        local FLASH_TIME = 1.5

        -- a row; with opts.richHeaders also a group header (chevron in front)
        local function PaintItem(line, item, i)
            local head = type(item) == "table" and item.header
            local on = IsSelected(item, i)
            local doomed = armed == item
            if doomed then
                line.bg:SetColorTexture(T.danger[1], T.danger[2], T.danger[3], 0.15)
            else
                line.bg:SetColorTexture(A[1], A[2], A[3], on and 0.22 or 0)
            end
            line.bar:SetShown(on)
            if head then
                local same = line.expItem == item
                line.expItem = item
                line.exp:SetOpen(not item.closed, same)
                line.exp:SetShown(not item.leaf)
                line.sep:SetShown(line.index > 1)
            else
                line.exp:Hide()
                line.sep:Hide()
            end
            local x = head and HEADER_X or (grouped and ITEM_X or 8)
            -- indent: the row moves in, a thin elbow joins it to the row
            -- above; it goes on down when the next row is indented too
            local level = not head and opts.indent and opts.indent(item) or 0
            if level > 0 then
                if not line.elbowV then
                    line.elbowV = line:CreateTexture(nil, "ARTWORK")
                    line.elbowH = line:CreateTexture(nil, "ARTWORK")
                    line.elbowV:SetWidth(1)
                    line.elbowH:SetHeight(1)
                end
                local ex = x + (level - 1) * INDENT + 7   -- under the box of the row above
                local v, hz = line.elbowV, line.elbowH
                v:SetColorTexture(T.muted[1], T.muted[2], T.muted[3], 0.5)
                hz:SetColorTexture(T.muted[1], T.muted[2], T.muted[3], 0.5)
                local nextItem = rowsNow[i + 1]
                local goesOn = nextItem and not (type(nextItem) == "table" and nextItem.header)
                    and (opts.indent(nextItem) or 0) >= level
                v:ClearAllPoints()
                v:SetPoint("TOPLEFT", ex, 0)
                if goesOn then
                    v:SetPoint("BOTTOMLEFT", ex, 0)
                else
                    v:SetPoint("BOTTOMLEFT", line, "LEFT", ex, 0)
                end
                hz:ClearAllPoints()
                hz:SetPoint("LEFT", ex, 0)
                hz:SetWidth(INDENT - 9)
                x = x + level * INDENT
            end
            if line.elbowV then
                line.elbowV:SetShown(level > 0)
                line.elbowH:SetShown(level > 0)
            end
            x = PaintCheck(line, item, x)
            local lead = line.lead
            lead:ClearAllPoints()
            lead:SetTexCoord(0, 1, 0, 1)
            if line.leadBorder then line.leadBorder:Hide() end
            if opts.lead == "icon" then
                lead:SetSize(ICON, ICON)
                lead:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                lead:SetTexture(opts.icon(item) or 134400)
                lead:SetPoint("LEFT", x, 0)
                lead:Show()
                local edge = line.leadBorder and opts.iconBorder(item)
                if edge then
                    line.leadBorder:SetColorTexture(edge[1], edge[2], edge[3], 1)
                    line.leadBorder:Show()
                end
                x = x + ICON + 6
            elseif opts.lead == "swatch" or opts.lead == "dot" then
                local s = opts.lead == "swatch" and 8 or 6
                local c = opts.color(item)
                lead:SetSize(s, s)
                lead:SetPoint("LEFT", x + (8 - s) / 2, 0)
                if c then lead:SetColorTexture(c[1], c[2], c[3], 1) end
                lead:SetShown(c ~= nil)
                x = x + 8 + 6
            else
                lead:Hide()
            end
            line.name:SetText(opts.label(item, i) or "")
            if opts.off and opts.off(item) then line.name:SetTextColor(unpack(T.disabled))
            else line.name:SetTextColor(unpack(opts.nameColor and opts.nameColor(item) or T.text, 1, 3)) end
            if line.sub then line.sub:SetText(opts.sub(item) or "") end
            for k, c in ipairs(CELLS) do
                local fs = line.cells[k]
                if c.chart then
                    fs:SetData(c.chart(item))
                elseif c.check then
                    fs:Paint(item)
                else
                    fs:SetText(c.text and c.text(item) or "")
                    local cc = CellColor(c, item)
                    fs:SetTextColor(unpack(cc, 1, 3))
                    if fs.arrow then
                        -- the triangle sits just before the right-aligned text
                        fs.arrow:ClearAllPoints()
                        fs.arrow:SetPoint("RIGHT", fs, "RIGHT", -fs:GetStringWidth() - 3, 0)
                        fs.arrow:SetVertexColor(cc[1], cc[2], cc[3])
                        fs.arrow:SetDirection(fs:IsShown() and c.arrow(item) or nil)
                    end
                end
            end
            local secText
            if doomed then
                secText = S("confirm")
                line.sec:SetTextColor(unpack(T.danger))
            else
                secText = opts.secondary and opts.secondary(item) or ""
                line.sec:SetTextColor(unpack(T.muted))
            end
            local tagText, tagColor, filled
            if opts.tag then tagText, tagColor, filled = opts.tag(item) end
            filled = filled and tagText and tagText ~= "" and not doomed
            if filled then
                local c = tagColor or A
                line.tagBg:SetColorTexture(c[1], c[2], c[3], 1)
                line.tag:SetTextColor(unpack(DarkOn(c)))
            else
                line.tag:SetTextColor(unpack(tagColor or T.muted))
            end
            line.tagBg:SetShown(filled and true or false)
            Fit(line, x, secText, tagText, doomed, true)
            if line.remove then
                local b = line.remove
                b.borderColor = doomed and { T.danger[1], T.danger[2], T.danger[3], 1 } or T.border
                b:SetBackdropBorderColor(unpack(b.borderColor))
                b:SetShown(not opts.canRemove or opts.canRemove(item) and true or false)
            end
            if line.act then
                local b = line.act
                local text = not doomed and ACT.text(item)
                if text then
                    b.text:SetText(text)
                    local style = ACT.style and ACT.style(item) or "plain"
                    if b.style ~= style then
                        b.style = style
                        StyleButton(b, style)
                    end
                    UI.SetEnabled(b, not ACT.enabled or ACT.enabled(item) and true or false)
                end
                b:SetShown(text and true or false)
            end
            -- faded: every text and the icon dim; the action stays readable
            SetDim(line, opts.faded and opts.faded(item) and 0.45 or 1)
            if line.light then
                local hot = opts.glow(item) and not doomed
                line.light:SetShown(hot)
                line.frame:SetShown(hot)
            end
            if line.flashTex then
                if line.flashItem ~= item then
                    line.flashItem = item
                    Jump(line, 0, line.flashPaint)
                end
                if not seen[item] and opts.flash(item) then
                    seen[item] = true
                    Animate(line, 0, FLASH_TIME, line.flashPaint, 1)
                end
            end
            if opts.decorate then opts.decorate(line, item, i) end
        end

        r.OnWidth = function(w)
            empty:SetWidth(w - 24)
            if w ~= rowW then
                rowW = w
                r.Refresh()
            end
        end

        r.Refresh = function()
            if r.dragging then return end
            local list = opts.items() or {}
            rowsNow = list
            local n = #list
            local maxOff = math.max(0, n - shown)
            offset = math.max(0, math.min(offset, maxOff))
            bar:SetRange(maxOff, n > 0 and shown / n or 1)
            bar:SetPos(offset)
            grouped = false
            for _, item in ipairs(list) do
                if type(item) == "table" and item.header then grouped = true break end
            end
            inset = maxOff > 0 and 12 or 1
            if opts.tag then
                local w = Measure(opts.columns and opts.columns.tag)
                for _, item in ipairs(list) do
                    if not (type(item) == "table" and item.header) then w = math.max(w, Measure((opts.tag(item)))) end
                end
                tagW = math.min(w, opts.tagWidth or 90)
            end
            if cols then
                -- titles over their columns (the rows narrow with the scroll bar)
                local nameX = grouped and ITEM_X or 8
                if opts.checked then nameX = nameX + 20 end
                if opts.lead == "icon" then nameX = nameX + ICON + 6
                elseif opts.lead then nameX = nameX + 14 end
                local right = RIGHT0 + inset - 1
                if ACT then right = right + ACT_W + 8 end
                right = PlaceColumns(cols.tag, cols.cells, right, true, true)
                local secW = math.min(Measure(cols.sec:GetText()), math.floor((rowW - 2) * 0.4))
                cols.sec:ClearAllPoints()
                cols.sec:SetPoint("RIGHT", -right, 0)
                cols.sec:SetWidth(math.max(1, secW))
                cols.sec:SetShown(secW > 0)
                if secW > 0 then right = right + secW + 8 end
                cols.name:ClearAllPoints()
                cols.name:SetPoint("LEFT", nameX, 0)
                cols.name:SetPoint("RIGHT", -right, 0)
            end
            -- after a group was opened or closed: where each row starts sliding
            local slide = toggled
            toggled = nil
            local headerSlot = slide and ((prevPos[slide] or 1) - prevOffset)
            local moving = false
            for i = 1, shown do
                local line = lines[i] or NewLine(i)
                local idx = i + offset
                local item = list[idx]
                line.item, line.index = item, idx
                if item then
                    line.shift = 0
                    line:SetAlpha(1)
                    if slide then
                        local old = prevPos[item]
                        if old then
                            line.shift = (old - prevOffset - i) * h
                        else
                            line.shift = (headerSlot - i) * h
                            line:SetAlpha(0)
                        end
                        line.shift = math.max(-shown * h, math.min(shown * h, line.shift))
                        if line.shift ~= 0 or line:GetAlpha() < 1 then moving = true end
                    end
                    PlaceLine(line, i, line.shift)
                    if type(item) == "table" and item.header and not opts.richHeaders then PaintHeader(line, item)
                    else PaintItem(line, item, idx) end
                    line:Show()
                else
                    line:Hide()
                end
            end
            if n == 0 then
                local e = opts.empty
                if type(e) == "function" then e = e() end
                empty:SetText(e or "")
            end
            empty:SetShown(n == 0)
            slider:SetScript("OnUpdate", moving and Slide or nil)
            prevPos, prevOffset = {}, offset
            for i, item in ipairs(list) do prevPos[item] = i end
        end
        return Register(r)
    end
end
