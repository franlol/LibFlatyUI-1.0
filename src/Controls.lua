-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Check, switch, check group, slider, segmented, tiles, anchor
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end
local I = lib.internal
local Animate, Jump = I.Animate, I.Jump
local NewTick = I.NewTick
local SetTextureOrAtlas = I.SetTextureOrAtlas

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent
    local Changed = P.Changed
    local Hover = P.Hover
    local Register = P.Register
    local Row = P.Row
    local LabeledRow = P.LabeledRow

    ---------------------------------------------------------------------------
    -- Check box (small square with a brand-color tick; the tick fades in/out)
    ---------------------------------------------------------------------------
    function UI.Check(parent, label, get, set, opts)
        opts = opts or {}
        opts.label = label
        local r = Row(parent, T.rowHeight, opts)
        local c = CreateFrame("Button", nil, r, "BackdropTemplate")
        c:SetSize(14, 14)
        c:SetPoint("LEFT")
        c.borderColor = T.border
        UI.Backdrop(c, T.field)
        c.mark = NewTick(c, A)
        local function Tick(a) c.mark:SetAlpha(a) end
        r.label = UI.Text(r, label)
        r.label:SetPoint("LEFT", c, "RIGHT", 6, 0)
        r.label:SetPoint("RIGHT")
        r.label:SetWordWrap(false)
        r.box = c
        r.OnWidth = function(w) c:SetHitRectInsets(0, -(w - 14), -2, -2) end
        r.Refresh = function(_, animate)
            local target = get() and 1 or 0
            if animate and c:IsVisible() then Animate(c, target, 0.12, Tick)
            elseif c.animGoal ~= target then Jump(c, target, Tick) end
        end
        c:SetScript("OnClick", function()
            set(not get())
            r.Refresh(r, true)
            Changed()
        end)
        c:SetScript("OnEnter", function(self) Hover(self, true) end)
        c:SetScript("OnLeave", function(self) Hover(self, false) end)
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Switch (on / off) with a sliding knob
    ---------------------------------------------------------------------------
    function UI.Switch(parent, label, get, set, opts)
        opts = opts or {}
        opts.label = label
        local r = Row(parent, T.rowHeight + 2, opts)
        r.label = UI.Text(r, label)
        r.label:SetPoint("LEFT")
        r.label:SetPoint("RIGHT", -40, 0)
        r.label:SetWordWrap(false)

        local W, H, K = 28, 14, 10
        local sw = CreateFrame("Button", nil, r, "BackdropTemplate")
        sw:SetSize(W, H)
        sw:SetPoint("RIGHT")
        sw.borderColor = T.border
        UI.Backdrop(sw)
        sw.knob = sw:CreateTexture(nil, "OVERLAY")
        sw.knob:SetSize(K, K)
        r.switch = sw
        r.OnWidth = function(w) sw:SetHitRectInsets(-(w - W), 0, -3, -3) end

        local travel = W - 4 - K
        local function Mix(a, b, t) return a + (b - a) * t end
        local function Paint(p)
            local t = p * p * (3 - 2 * p)
            sw.knob:ClearAllPoints()
            sw.knob:SetPoint("LEFT", 2 + travel * t, 0)
            sw.knob:SetColorTexture(Mix(T.muted[1], 1, t), Mix(T.muted[2], 1, t), Mix(T.muted[3], 1, t), 1)
            sw:SetBackdropColor(Mix(T.field[1], A[1] * 0.7, t), Mix(T.field[2], A[2] * 0.7, t), Mix(T.field[3], A[3] * 0.7, t), 1)
        end
        r.Refresh = function(_, animate)
            local target = get() and 1 or 0
            if sw.animGoal == target then return end
            if animate and sw.animGoal ~= nil and sw:IsVisible() then
                Animate(sw, target, 0.15, Paint)
            else
                Jump(sw, target, Paint)
            end
        end
        sw:SetScript("OnClick", function()
            set(not get())
            r.Refresh(r, true)
            Changed()
        end)
        sw:SetScript("OnEnter", function(self) Hover(self, true) end)
        sw:SetScript("OnLeave", function(self) Hover(self, false) end)
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Group of check boxes in columns (several on/off values at once)
    -- options = { { value, label }, ... }; get(value) -> bool; set(value, bool)
    ---------------------------------------------------------------------------
    function UI.CheckGroup(parent, label, options, get, set, opts)
        opts = opts or {}
        opts.label = label
        local columns = opts.columns or 2
        local rows = math.ceil(#options / columns)
        local r, y = LabeledRow(parent, label, rows * (T.rowHeight + 2), opts)
        r.items = {}
        for i, o in ipairs(options) do
            local value = o[1]
            local item = UI.Check(r, o[2], function() return get(value) end, function(v) set(value, v) end)
            r.items[i] = item
        end
        r.OnWidth = function(w)
            local cw = math.floor(w / columns)
            for i, item in ipairs(r.items) do
                local col = (i - 1) % columns
                local row = math.floor((i - 1) / columns)
                item:ClearAllPoints()
                item:SetPoint("TOPLEFT", col * cw, y - row * (T.rowHeight + 2))
                item:SetWidth(cw - 6)
                item.OnWidth(cw - 6)
            end
        end
        return r
    end

    ---------------------------------------------------------------------------
    -- Slider: label and value on top, track below. The < > buttons move it
    -- one step; clicking the value lets you type it.
    -- opts.format(value) -> text shown as the value
    ---------------------------------------------------------------------------
    function UI.Slider(parent, label, minV, maxV, step, get, set, opts)
        opts = opts or {}
        opts.label = label
        local fmt = opts.format
        local r = Row(parent, 34, opts)
        r.label = UI.Text(r, label)
        r.label:SetPoint("TOPLEFT")

        local value = CreateFrame("EditBox", nil, r)
        value:SetSize(70, 14)
        value:SetPoint("TOPRIGHT", 0, 1)
        value:SetFontObject(T.labelFont)
        value:SetJustifyH("RIGHT")
        value:SetAutoFocus(false)

        local s = CreateFrame("Slider", nil, r, "BackdropTemplate")
        s:SetOrientation("HORIZONTAL")
        s:SetPoint("TOPLEFT", 18, -17)
        s:SetPoint("TOPRIGHT", -18, -17)
        s:SetHeight(10)
        UI.Backdrop(s)
        local thumb = s:CreateTexture(nil, "OVERLAY")
        thumb:SetColorTexture(A[1], A[2], A[3], 1)
        thumb:SetSize(8, 12)
        s:SetThumbTexture(thumb)
        s:SetMinMaxValues(minV, maxV)
        s:SetValueStep(step)
        s:SetObeyStepOnDrag(true)

        local function Round(v)
            v = math.floor(v / step + 0.5) * step
            -- 4 decimals: drops float noise, keeps steps like 0.005
            if step < 1 then v = tonumber(("%.4f"):format(v)) end
            return math.min(maxV, math.max(minV, v))
        end
        local shown   -- the value on show (the track and the text)
        local function Show(v)
            shown = v
            value:SetText(fmt and fmt(v) or tostring(v))
        end
        local function Commit(v)
            v = Round(v)
            if v ~= get() then
                set(v)
                Changed()
            end
            s:SetValue(v)
            Show(v)
        end

        s:SetScript("OnValueChanged", function(_, v, user)
            v = Round(v)
            Show(v)
            if user and v ~= get() then set(v) end
        end)
        s:SetScript("OnMouseUp", Changed)
        -- no mouse wheel: it would catch the wheel meant to scroll the page
        -- (use the < > buttons, drag, or type the value)

        value:SetScript("OnEditFocusGained", function(self) self:SetText(tostring(get())) self:HighlightText() end)
        value:SetScript("OnEnterPressed", function(self)
            local n = tonumber(self:GetText())
            self:ClearFocus()
            if n then Commit(n) else Show(get()) end
        end)
        value:SetScript("OnEscapePressed", function(self) self:ClearFocus() Show(get()) end)
        value:SetScript("OnEditFocusLost", function() Show(Round(get() or minV)) end)

        local minus = UI.Button(r, "<", 14, 14, function() Commit((get() or minV) - step) end)
        minus:SetPoint("RIGHT", s, "LEFT", -3, 0)
        local plus = UI.Button(r, ">", 14, 14, function() Commit((get() or minV) + step) end)
        plus:SetPoint("LEFT", s, "RIGHT", 3, 0)

        r.Refresh = function()
            local v = Round(get() or minV)
            if v == shown then return end
            s:SetValue(v)   -- its OnValueChanged shows it
            Show(v)
        end
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Segmented control: a few exclusive options side by side
    -- options = { { value, label }, ... }
    ---------------------------------------------------------------------------
    function UI.Segmented(parent, label, options, get, set, opts)
        opts = opts or {}
        opts.label = label
        local r, top = LabeledRow(parent, label, 20, opts)
        r.buttons = {}
        for i, o in ipairs(options) do
            local b = UI.Button(r, o[2], 50, 20, function()
                set(o[1])
                r.Refresh()
                Changed()
            end)
            b.value = o[1]
            r.buttons[i] = b
        end
        r.OnWidth = function(w)
            local n = #r.buttons
            local bw = (w - (n - 1) * 2) / n
            for i, b in ipairs(r.buttons) do
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", (i - 1) * (bw + 2), top)
                b:SetWidth(bw)
            end
        end
        r.Refresh = function()
            local cur = get()
            for _, b in ipairs(r.buttons) do
                if b.value == cur then
                    b.borderColor = { A[1], A[2], A[3], 1 }
                    b:SetBackdropColor(unpack(T.selected))
                    b.text:SetTextColor(1, 1, 1)
                else
                    b.borderColor = T.border
                    b:SetBackdropColor(unpack(T.button))
                    b.text:SetTextColor(unpack(T.muted))
                end
                b:SetBackdropBorderColor(unpack(b.borderColor))
            end
        end
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Tiles: exclusive options shown as pictures (shapes, styles), each with
    -- its name under it, spread across the row.
    -- options = { { value, label, texture }, ... } or a function that returns
    -- it. texture: a file or an atlas; grey, and the brand color when picked.
    -- opts.size: the tile's side (default 40)
    -- opts.width, opts.height: a tile that is not square
    -- opts.draw(holder, value, picked): live tiles. Instead of a texture each
    --   tile shows what draw builds in holder (a frame filling the tile): a
    --   real sample such as a styled tooltip. Called on every refresh; keep
    --   what you build in holder and update it. Frames in it must not take
    --   the mouse, so the click reaches the tile. Tiles not picked are dimmed.
    ---------------------------------------------------------------------------
    local DIM = 0.55   -- live tiles not picked

    function UI.Tiles(parent, label, options, get, set, opts)
        opts = opts or {}
        opts.label = label
        local tw = opts.width or opts.size or 40
        local th = opts.height or opts.size or 40
        local draw = opts.draw
        local r, top = LabeledRow(parent, label, th + 18, opts)
        r.tiles = {}
        local width = 200

        local function List()
            return type(options) == "function" and options() or options
        end
        local function Paint(t, picked)
            local c = picked and A or T.muted
            t.borderColor = picked and { A[1], A[2], A[3], 1 } or T.border
            t:SetBackdropBorderColor(unpack(t.borderColor))
            if draw then
                t.holder:SetAlpha(picked and 1 or DIM)
            else
                t.pic:SetVertexColor(c[1], c[2], c[3], 1)
            end
            t.name:SetTextColor(unpack(picked and T.text or T.muted))
        end
        local function Tile(i)
            local t = r.tiles[i]
            if t then return t end
            t = CreateFrame("Button", nil, r, "BackdropTemplate")
            t:SetSize(tw, th)
            UI.Backdrop(t, T.field, T.border)
            t.pic = t:CreateTexture(nil, "ARTWORK")
            t.pic:SetPoint("TOPLEFT", 6, -6)
            t.pic:SetPoint("BOTTOMRIGHT", -6, 6)
            if draw then
                t.pic:Hide()
                t.holder = CreateFrame("Frame", nil, t)
                t.holder:SetPoint("TOPLEFT", 1, -1)
                t.holder:SetPoint("BOTTOMRIGHT", -1, 1)
                t.holder:SetFrameLevel(t:GetFrameLevel() + 1)
            end
            t.name = UI.Text(r, "")
            t.name:SetJustifyH("CENTER")
            t.name:SetWordWrap(false)
            t.name:SetPoint("TOP", t, "BOTTOM", 0, -3)
            t:SetScript("OnClick", function(self)
                set(self.value)
                r.Refresh()
                Changed()
            end)
            t:SetScript("OnEnter", function(self)
                Hover(self, true)
                if draw then self.holder:SetAlpha(1) end
            end)
            t:SetScript("OnLeave", function(self)
                Hover(self, false)
                if draw then self.holder:SetAlpha(self.value == get() and 1 or DIM) end
            end)
            r.tiles[i] = t
            return t
        end
        -- one cell per option, the tile in its middle
        local function Place()
            local n = #List()
            local cell = width / math.max(n, 1)
            for i = 1, n do
                local t = Tile(i)   -- the card can lay out before the first refresh
                t:ClearAllPoints()
                t:SetPoint("TOP", r, "TOPLEFT", cell * (i - 0.5), top)
                t.name:SetWidth(cell - 4)
            end
        end
        r.OnWidth = function(w)
            width = w
            Place()
        end
        r.Refresh = function()
            local list, cur = List(), get()
            for i, o in ipairs(list) do
                local t = Tile(i)
                t.value = o[1]
                t.name:SetText(o[2])
                if draw then
                    draw(t.holder, o[1], o[1] == cur)
                else
                    SetTextureOrAtlas(t.pic, o[3])
                end
                Paint(t, o[1] == cur)
                t:Show()
                t.name:Show()
            end
            for i = #list + 1, #r.tiles do
                r.tiles[i]:Hide()
                r.tiles[i].name:Hide()
            end
            Place()
        end
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Anchor: where one thing sits on another, picked on a small drawing of
    -- the other one. The 9 cells inside the drawing put the thing inside it
    -- (its point on the same point: TOPLEFT on TOPLEFT); the 16 cells around
    -- it put the thing outside, against that side or corner (BOTTOMLEFT on
    -- TOPLEFT: above, left edges in line).
    -- get() -> point, relativePoint; set(point, relativePoint)
    ---------------------------------------------------------------------------
    local BOX_W, BOX_H, CELL, GAP = 96, 30, 10, 4
    -- by column and row, -1 (outside, before) to 3 (outside, after):
    -- { point part, relative point part, x or y of the cell in the box }
    local COLS = {
        [-1] = { "RIGHT", "LEFT", -(CELL + GAP) }, [0] = { "LEFT", "LEFT", 3 },
        [1] = { "", "", (BOX_W - CELL) / 2 }, [2] = { "RIGHT", "RIGHT", BOX_W - CELL - 3 },
        [3] = { "LEFT", "RIGHT", BOX_W + GAP },
    }
    local ROWS = {
        [-1] = { "BOTTOM", "TOP", -(CELL + GAP) }, [0] = { "TOP", "TOP", 3 },
        [1] = { "", "", (BOX_H - CELL) / 2 }, [2] = { "BOTTOM", "BOTTOM", BOX_H - CELL - 3 },
        [3] = { "TOP", "BOTTOM", BOX_H + GAP },
    }
    local function Point(v, h) return (v .. h ~= "") and v .. h or "CENTER" end

    function UI.Anchor(parent, label, get, set, opts)
        opts = opts or {}
        opts.label = label
        local edge = CELL + GAP
        local r, top = LabeledRow(parent, label, BOX_H + edge * 2, opts)
        local box = CreateFrame("Frame", nil, r, "BackdropTemplate")
        box:SetSize(BOX_W, BOX_H)
        box:SetPoint("TOPLEFT", edge, top - edge)
        UI.Backdrop(box, T.button, T.border)
        r.cells = {}
        for row = -1, 3 do
            for col = -1, 3 do
                local c = CreateFrame("Button", nil, r, "BackdropTemplate")
                c:SetSize(CELL, CELL)
                c:SetPoint("TOPLEFT", box, "TOPLEFT", COLS[col][3], -ROWS[row][3])
                c:SetFrameLevel(box:GetFrameLevel() + 1)
                c.point = Point(ROWS[row][1], COLS[col][1])
                c.rel = Point(ROWS[row][2], COLS[col][2])
                UI.Backdrop(c, T.field, T.border)
                c:SetScript("OnClick", function(self)
                    set(self.point, self.rel)
                    r.Refresh()
                    Changed()
                end)
                c:SetScript("OnEnter", function(self) Hover(self, true) end)
                c:SetScript("OnLeave", function(self) Hover(self, false) end)
                r.cells[#r.cells + 1] = c
            end
        end
        r.Refresh = function()
            local point, rel = get()
            for _, c in ipairs(r.cells) do
                local on = c.point == point and c.rel == rel
                c.borderColor = on and { A[1], A[2], A[3], 1 } or T.border
                c:SetBackdropBorderColor(unpack(c.borderColor))
                if on then c:SetBackdropColor(A[1], A[2], A[3], 1)
                else c:SetBackdropColor(unpack(T.field)) end
            end
        end
        return Register(r)
    end
end
