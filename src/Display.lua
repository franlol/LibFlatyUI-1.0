-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Steps, progress, stats
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end
local I = lib.internal
local NewTick = I.NewTick

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent
    local Changed = P.Changed
    local Register = P.Register
    local Row = P.Row

    ---------------------------------------------------------------------------
    -- Steps: the steps of a guided setup in order, the current one lit.
    -- list = { { key, label }, ... }; get() -> current key; set(key) when the
    -- user clicks a step. Steps before the current one show a tick and can
    -- be clicked to go back; later ones only with opts.free = true.
    ---------------------------------------------------------------------------
    function UI.Steps(parent, list, get, set, opts)
        opts = opts or {}
        local r = Row(parent, 20, opts)
        r.steps = {}
        for i, s in ipairs(list) do
            local b = CreateFrame("Button", nil, r)
            b:SetHeight(20)
            b.key = s[1]
            b.box = CreateFrame("Frame", nil, b, "BackdropTemplate")
            b.box:SetSize(18, 18)
            b.box:SetPoint("LEFT")
            UI.Backdrop(b.box, T.field, T.border)
            b.num = UI.Text(b.box, tostring(i))
            b.num:SetPoint("CENTER", 0, 0)
            b.num:SetJustifyH("CENTER")
            b.tick = NewTick(b.box, T.text)
            b.label = UI.Text(b, s[2], T.titleFont)
            b.label:SetPoint("LEFT", b.box, "RIGHT", 8, 0)
            b.label:SetWordWrap(false)
            b.line = r:CreateTexture(nil, "ARTWORK")
            b.line:SetHeight(1)
            b:SetScript("OnClick", function(self)
                if not self.enabled then return end
                set(self.key)
                r.Refresh()
                Changed()
            end)
            b:SetScript("OnEnter", function(self)
                if self.enabled then
                    self.label:SetTextColor(unpack(T.text))
                    self.box:SetBackdropBorderColor(A[1], A[2], A[3], 1)
                end
            end)
            b:SetScript("OnLeave", function() r.Refresh() end)
            r.steps[i] = b
        end
        -- one cell per step; a line joins each label to the next step
        r.OnWidth = function(w)
            local n = #r.steps
            local cell = w / math.max(n, 1)
            for i, b in ipairs(r.steps) do
                b:ClearAllPoints()
                b:SetPoint("LEFT", r, "LEFT", (i - 1) * cell, 0)
                local labelW = math.max(1, math.min(b.label:GetStringWidth(), cell - 26 - (i < n and 30 or 0)))
                b.label:SetWidth(labelW)
                b:SetWidth(26 + labelW)
                b.line:ClearAllPoints()
                if i < n then
                    b.line:SetPoint("LEFT", b, "RIGHT", 10, 0)
                    b.line:SetPoint("RIGHT", r, "LEFT", i * cell - 10, 0)
                    b.line:Show()
                else
                    b.line:Hide()
                end
            end
        end
        r.Refresh = function()
            local cur, at = get(), 1
            for i, b in ipairs(r.steps) do
                if b.key == cur then at = i end
            end
            for i, b in ipairs(r.steps) do
                local done, now = i < at, i == at
                b.enabled = done or (opts.free and not now) or false
                if done then
                    b.box:SetBackdropColor(A[1], A[2], A[3], 1)
                    b.box:SetBackdropBorderColor(A[1], A[2], A[3], 1)
                    b.label:SetTextColor(0.85, 0.85, 0.88)
                elseif now then
                    b.box:SetBackdropColor(A[1] * 0.3, A[2] * 0.3, A[3] * 0.3, 1)
                    b.box:SetBackdropBorderColor(A[1], A[2], A[3], 1)
                    b.label:SetTextColor(unpack(T.text))
                else
                    b.box:SetBackdropColor(unpack(T.field))
                    b.box:SetBackdropBorderColor(unpack(T.border))
                    b.label:SetTextColor(unpack(T.muted))
                end
                b.num:SetTextColor(unpack(now and T.text or T.muted))
                b.num:SetShown(not done)
                b.tick:SetShown(done)
                if done then b.line:SetColorTexture(A[1], A[2], A[3], 0.6)
                else b.line:SetColorTexture(1, 1, 1, 0.12) end
            end
        end
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Progress: a label, a text on the right and a bar under them that eases
    -- to its value. get() -> value (0 to 1), text (optional, on the right).
    --   opts.color   bar color { r, g, b } (default the accent)
    -- The bar slides forward; going back (a new run) it jumps. For a value
    -- that changes often call row.Refresh() alone, not UI.RefreshAll().
    ---------------------------------------------------------------------------
    function UI.Progress(parent, label, get, opts)
        opts = opts or {}
        opts.label = label
        local r = Row(parent, T.rowHeight + 12, opts)
        r.value = UI.Text(r, "", T.labelFont, T.muted)
        r.value:SetPoint("TOPRIGHT", 0, -2)
        r.value:SetJustifyH("RIGHT")
        r.value:SetWordWrap(false)
        r.label = UI.Text(r, label)
        r.label:SetPoint("TOPLEFT", 0, -2)
        r.label:SetPoint("RIGHT", r.value, "LEFT", -8, 0)
        r.label:SetWordWrap(false)
        local track = CreateFrame("Frame", nil, r, "BackdropTemplate")
        track:SetPoint("BOTTOMLEFT")
        track:SetPoint("BOTTOMRIGHT")
        track:SetHeight(8)
        UI.Backdrop(track, T.fieldDark, T.border)
        local fill = track:CreateTexture(nil, "ARTWORK")
        fill:SetPoint("TOPLEFT", 1, -1)
        fill:SetPoint("BOTTOMLEFT", 1, 1)
        local c = opts.color or A
        fill:SetColorTexture(c[1], c[2], c[3], 1)
        local shown, goal = 0, 0
        local function Paint()
            local w = (track:GetWidth() - 2) * shown
            fill:SetWidth(math.max(1, w))
            fill:SetShown(w >= 1)
        end
        local function Ease(_, elapsed)
            shown = shown + (goal - shown) * math.min(1, elapsed * 8)
            if math.abs(goal - shown) < 0.002 then
                shown = goal
                track:SetScript("OnUpdate", nil)
            end
            Paint()
        end
        track:SetScript("OnSizeChanged", Paint)
        r.Refresh = function()
            local v, text = get()
            goal = math.max(0, math.min(1, v or 0))
            r.value:SetText(text or "")
            if goal < shown or not r:IsVisible() then
                shown = goal
                track:SetScript("OnUpdate", nil)
                Paint()
            else
                track:SetScript("OnUpdate", Ease)
            end
        end
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Stats: big numbers side by side, sharing the row width, each with a
    -- small label over it (totals of a session: gold, kills, deals).
    -- list = { { label, get, color }, ... }: get() -> the shown text;
    -- color = { r, g, b } or a function returning it (default white).
    -- A value that changes lights up in the accent and fades back. For values
    -- that change often call row.Refresh() alone, not UI.RefreshAll().
    ---------------------------------------------------------------------------
    local STAT_FLASH = 0.8
    local function StatStep(t, elapsed)
        t.flash = t.flash - elapsed / STAT_FLASH
        local b = t.base
        if t.flash <= 0 then
            t.flash = nil
            t.value:SetTextColor(b[1], b[2], b[3])
            t:SetScript("OnUpdate", nil)
            return
        end
        local k = t.flash
        t.value:SetTextColor(b[1] + (A[1] - b[1]) * k, b[2] + (A[2] - b[2]) * k, b[3] + (A[3] - b[3]) * k)
    end

    function UI.Stats(parent, list, opts)
        local r = Row(parent, 44, opts)
        local font = _G[T.labelFont] or GameFontHighlightSmall
        local file = font:GetFont() or STANDARD_TEXT_FONT
        r.tiles = {}
        for i, def in ipairs(list) do
            local t = CreateFrame("Frame", nil, r, "BackdropTemplate")
            t:SetHeight(44)
            UI.Backdrop(t, T.fieldDark, T.cardBorder)
            t.label = UI.Text(t, def[1], T.labelFont, T.muted)
            t.label:SetPoint("TOPLEFT", 8, -6)
            t.label:SetPoint("TOPRIGHT", -8, -6)
            t.label:SetWordWrap(false)
            t.value = t:CreateFontString(nil, "OVERLAY")
            t.value:SetFont(file, 17, "")
            t.value:SetPoint("BOTTOMLEFT", 8, 6)
            t.value:SetPoint("BOTTOMRIGHT", -8, 6)
            t.value:SetJustifyH("LEFT")
            t.value:SetWordWrap(false)
            t.def = def
            r.tiles[i] = t
        end
        r.OnWidth = function(w)
            local n = #r.tiles
            local tw = (w - (n - 1) * 6) / n
            for i, t in ipairs(r.tiles) do
                t:ClearAllPoints()
                t:SetPoint("LEFT", (i - 1) * (tw + 6), 0)
                t:SetWidth(tw)
            end
        end
        r.Refresh = function()
            for _, t in ipairs(r.tiles) do
                local text = t.def[2]() or ""
                local c = t.def[3]
                if type(c) == "function" then c = c() end
                t.base = c or T.text
                if t.text ~= nil and text ~= t.text and t:IsVisible() then
                    t.flash = 1
                    t:SetScript("OnUpdate", StatStep)
                end
                t.text = text
                t.value:SetText(text)
                if not t.flash then t.value:SetTextColor(t.base[1], t.base[2], t.base[3]) end
            end
        end
        return Register(r)
    end
end
