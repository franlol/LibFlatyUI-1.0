-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Scroll bar, dropdown and menu
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end
local I = lib.internal
local SetTextureOrAtlas = I.SetTextureOrAtlas

-- Only one dropdown list can be open at a time, for every instance
lib.openMenu = lib.openMenu
lib.closer = lib.closer or CreateFrame("Frame")
lib.closer:RegisterEvent("GLOBAL_MOUSE_DOWN")
lib.closer:SetScript("OnEvent", function()
    local m = lib.openMenu
    if not m then return end
    if m:IsMouseOver() or (m.owner and m.owner:IsMouseOver()) then return end
    m:Hide()
    lib.openMenu = nil
end)

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent
    local Changed = P.Changed
    local Register = P.Register
    local Row = P.Row

    ---------------------------------------------------------------------------
    -- Scroll bar: draggable, with a brand-color thumb.
    -- onScroll(position) is called when the user moves it.
    -- bar:SetRange(max, visibleFraction), bar:SetPos(position)
    ---------------------------------------------------------------------------
    -- Built by hand (not a Slider widget): the thumb follows the cursor and
    -- the top of the bar is always the top of the content, in every client.
    function UI.ScrollBar(parent, onScroll)
        local bar = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        bar:SetWidth(8)
        UI.Backdrop(bar, T.fieldDark, { 0.2, 0.2, 0.25, 1 })
        bar:EnableMouse(true)
        local thumb = CreateFrame("Frame", nil, bar)
        thumb:SetSize(6, 16)
        thumb:EnableMouse(true)
        thumb.tex = thumb:CreateTexture(nil, "OVERLAY")
        thumb.tex:SetAllPoints()
        thumb.tex:SetColorTexture(A[1], A[2], A[3], 0.9)
        bar.thumb = thumb
        bar.max, bar.cur = 0, 0

        local function Travel() return math.max(1, bar:GetHeight() - 2 - thumb:GetHeight()) end
        local function PlaceThumb()
            local f = bar.max > 0 and bar.cur / bar.max or 0
            thumb:ClearAllPoints()
            thumb:SetPoint("TOP", bar, "TOP", 0, -1 - f * Travel())
        end
        local function CursorY()
            local _, y = GetCursorPosition()
            return y / bar:GetEffectiveScale()
        end
        -- position from the cursor; grab = cursor distance from the thumb top
        local function MoveTo(y, grab)
            local offset = (bar:GetTop() - 1) - y - grab
            local v = math.floor(math.max(0, math.min(1, offset / Travel())) * bar.max + 0.5)
            if v ~= bar.cur then
                bar.cur = v
                PlaceThumb()
                onScroll(v)
            end
        end
        local function StartDrag(grab)
            thumb:SetScript("OnUpdate", function()
                if not IsMouseButtonDown("LeftButton") then
                    thumb:SetScript("OnUpdate", nil)
                    return
                end
                MoveTo(CursorY(), grab)
            end)
        end
        thumb:SetScript("OnMouseDown", function(_, button)
            if button ~= "LeftButton" then return end
            StartDrag(thumb:GetTop() - CursorY())
        end)
        thumb:SetScript("OnMouseUp", function() thumb:SetScript("OnUpdate", nil) end)
        -- click on the track: the thumb jumps there (centered) and can be dragged
        bar:SetScript("OnMouseDown", function(_, button)
            if button ~= "LeftButton" then return end
            local grab = thumb:GetHeight() / 2
            MoveTo(CursorY(), grab)
            StartDrag(grab)
        end)
        bar:SetScript("OnSizeChanged", PlaceThumb)

        function bar:SetRange(max, frac)
            self.max = math.max(0, math.floor((max or 0) + 0.5))
            thumb:SetHeight(math.max(16, (self:GetHeight() - 2) * math.min(1, frac or 1)))
            if self.cur > self.max then self.cur = self.max end
            PlaceThumb()
            self:SetShown(self.max > 0)
        end
        function bar:SetPos(v)
            self.cur = math.max(0, math.min(self.max, math.floor((v or 0) + 0.5)))
            PlaceThumb()
        end
        return bar
    end

    ---------------------------------------------------------------------------
    -- Dropdown: label above, button below; the list scrolls when long.
    -- options = { { value, label, font, texture }, ... } or a function that
    -- returns it. With font, the option is drawn in that font; with texture
    -- (a file path or an atlas name), a sample of it is shown behind the option.
    ---------------------------------------------------------------------------
    local MAX_ITEMS = 14

    function UI.CloseMenu()
        if lib.openMenu then
            lib.openMenu:Hide()
            lib.openMenu = nil
        end
    end

    -- both skip the work when nothing changed (dropdowns refresh often)
    local function ApplyFont(fs, font)
        if fs.flatyFont == (font or false) then return end
        fs.flatyFont = font or false
        if font then
            if not fs:SetFont(font, 12, "") then fs:SetFontObject(T.labelFont) end
        else
            fs:SetFontObject(T.labelFont)
        end
    end

    local function ApplyTexture(frame, tex)
        if frame.flatyTex == (tex or false) then return end
        frame.flatyTex = tex or false
        if not frame.preview then
            if not tex then return end
            frame.preview = frame:CreateTexture(nil, "BORDER")
            frame.preview:SetPoint("TOPLEFT", 1, -1)
            frame.preview:SetPoint("BOTTOMRIGHT", -1, 1)
            frame.preview:SetVertexColor(A[1] * 0.6, A[2] * 0.6, A[3] * 0.6, 1)
        end
        if tex then SetTextureOrAtlas(frame.preview, tex) end
        frame.preview:SetShown(tex ~= nil)
    end

    -- The list that drops under a button (dropdowns and menus). Clicking the
    -- same owner again closes it. list = { { value, label, font, texture }, ... }
    -- isCurrent(value) -> true marks the current choice (and the list opens
    -- scrolled to it); onPick(value) runs after the list closes.
    -- One list frame per instance, made on first use and filled on every
    -- open (frames are never freed: a new one per open would pile up).
    local ITEM_H = 18
    local menu
    local function MenuFrame()
        if menu then return menu end
        menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        UI.Backdrop(menu, { T.window[1], T.window[2], T.window[3], 1 }, { A[1], A[2], A[3], 1 })
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        menu:Hide()
        menu.items = {}
        menu.offset = 0
        function menu:Fill()
            local list, isCurrent = self.list, self.isCurrent
            for i = 1, self.shown do
                local o = list[i + self.offset]
                local it = self.items[i]
                it.value = o and o[1]
                ApplyFont(it.t, o and o[3])
                ApplyTexture(it, o and o[4])
                it.t:SetText(o and o[2] or "")
                it.sel:SetShown(o ~= nil and isCurrent ~= nil and isCurrent(o[1]) and true or false)
            end
        end
        function menu:ScrollTo(v)
            self.offset = math.max(0, math.min(self.maxOffset, math.floor(v + 0.5)))
            self:Fill()
            self.bar:SetPos(self.offset)
        end
        menu.bar = UI.ScrollBar(menu, function(v) menu:ScrollTo(v) end)
        menu.bar:SetPoint("TOPRIGHT", -3, -3)
        menu.bar:SetPoint("BOTTOMRIGHT", -3, 3)
        menu:SetScript("OnMouseWheel", function(self, d) self:ScrollTo(self.offset - d) end)
        return menu
    end
    local function MenuItem(m, i)
        local it = m.items[i]
        if it then return it end
        it = CreateFrame("Button", nil, m)
        it:SetHeight(ITEM_H)
        it:SetPoint("TOPLEFT", 2, -2 - (i - 1) * ITEM_H)
        local hl = it:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.1)
        it.sel = it:CreateTexture(nil, "ARTWORK")
        it.sel:SetAllPoints()
        it.sel:SetColorTexture(A[1], A[2], A[3], 0.2)
        it.t = UI.Text(it, "")
        it.t:SetPoint("LEFT", 4, 0)
        it.t:SetPoint("RIGHT", -4, 0)
        it.t:SetWordWrap(false)
        it:SetScript("OnClick", function(self)
            local v, pick = self.value, m.onPick
            UI.CloseMenu()
            pick(v)
        end)
        m.items[i] = it
        return it
    end

    local function OpenList(owner, list, isCurrent, onPick)
        if lib.openMenu then
            local was = lib.openMenu.owner
            UI.CloseMenu()
            if was == owner then return end
        end
        if #list == 0 then return end
        local m = MenuFrame()
        m.owner, m.list, m.isCurrent, m.onPick = owner, list, isCurrent, onPick
        m.shown = math.min(#list, MAX_ITEMS)
        m.maxOffset = math.max(0, #list - MAX_ITEMS)
        m.offset = 0
        local width = math.max(owner:GetWidth(), 150)
        m:SetSize(width, m.shown * ITEM_H + 4)
        -- under the owner; a small owner (icon button) gets the list aligned
        -- to its right edge, so it opens toward the window
        m:ClearAllPoints()
        if owner:GetWidth() < width then
            m:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -1)
        else
            m:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -1)
        end
        local itemW = width - 4 - (m.maxOffset > 0 and 12 or 0)
        for i = 1, m.shown do
            local it = MenuItem(m, i)
            it:SetWidth(itemW)
            it:Show()
        end
        for i = m.shown + 1, #m.items do m.items[i]:Hide() end
        local scrolls = m.maxOffset > 0
        m.bar:SetRange(m.maxOffset, m.shown / #list)
        m:EnableMouseWheel(scrolls)
        local start = 0
        if scrolls and isCurrent then
            for k, o in ipairs(list) do
                if isCurrent(o[1]) then start = k - math.ceil(m.shown / 2) break end
            end
        end
        m:ScrollTo(start)
        m:Show()
        lib.openMenu = m
    end

    ---------------------------------------------------------------------------
    -- Menu: a list of actions that drops under any button (an icon button
    -- in a card header, usually). items = { { value, label }, ... } or a
    -- function that returns it; onPick(value). Same look as a dropdown list;
    -- one open at a time, closes on a click outside or on the button again.
    --   card:AddHeaderButton("plus", function(self)
    --       UI.Menu(self, templates, AddFromTemplate)
    --   end, { tip = "Add" })
    ---------------------------------------------------------------------------
    function UI.Menu(owner, items, onPick)
        if type(items) == "function" then items = items() end
        OpenList(owner, items or {}, nil, function(v)
            onPick(v)
            Changed()
        end)
    end

    function UI.Dropdown(parent, label, options, get, set, opts)
        opts = opts or {}
        opts.label = label
        local yOff = label and -14 or 0
        local r = Row(parent, (label and 14 or 0) + 20, opts)
        if label then
            r.label = UI.Text(r, label)
            r.label:SetPoint("TOPLEFT")
        end
        local b = UI.Button(r, "", 150, 20)
        b:SetPoint("TOPLEFT", 0, yOff)
        b:SetPoint("TOPRIGHT", 0, yOff)
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", 6, 0)
        b.text:SetPoint("RIGHT", -16, 0)
        b.text:SetJustifyH("LEFT")
        b.text:SetWordWrap(false)
        -- the arrow: a thick chevron in the brand color
        b.arrow = CreateFrame("Frame", nil, b)
        b.arrow:SetSize(8, 5)
        b.arrow:SetPoint("RIGHT", -6, 0)
        for i, x in ipairs({ 0, 8 }) do
            local line = b.arrow:CreateLine(nil, "OVERLAY")
            line:SetThickness(2)
            line:SetColorTexture(A[1], A[2], A[3], 1)
            line:SetStartPoint("TOPLEFT", b.arrow, x, 0)
            line:SetEndPoint("BOTTOMLEFT", b.arrow, 4, 0)
            b.arrow[i] = line
        end
        r.button = b

        local function Opts() return type(options) == "function" and options() or options end

        r.Refresh = function()
            local cur = get()
            for _, o in ipairs(Opts()) do
                if o[1] == cur then
                    ApplyFont(b.text, o[3])
                    ApplyTexture(b, o[4])
                    b.text:SetText(o[2])
                    return
                end
            end
            ApplyFont(b.text, nil)
            ApplyTexture(b, nil)
            b.text:SetText(cur ~= nil and tostring(cur):match("([^\\]+)$") or "")
        end

        b:SetScript("OnClick", function()
            OpenList(b, Opts(), function(v) return v == get() end, function(v)
                set(v)
                r.Refresh()
                Changed()
            end)
        end)
        r:SetScript("OnHide", function()
            if lib.openMenu and lib.openMenu.owner == b then UI.CloseMenu() end
        end)
        return Register(r)
    end
end
