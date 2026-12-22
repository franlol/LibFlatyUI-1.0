-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Window, refresh and rebuild
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end
local I = lib.internal
local Gradient = I.Gradient

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent
    local Register = P.Register

    ---------------------------------------------------------------------------
    -- Window: header (logo, title, version, subtitle, buttons on the right),
    -- navigation buttons on the left, page area and an optional status line.
    --   opts = { name, title, version, width, height, navWidth (0: no
    --            navigation), logo (texture path), status (false: no status
    --            line) }
    --   The pages start level with the first navigation button (section
    --   titles above it push them down too).
    --   win:AddNav(key, label, build, dot)  build(container) runs on first open;
    --                                       dot() -> true/false shows a dot
    --   win:AddSection(label)               small caption in the navigation
    --   win:AddHeaderButton(label, onClick, isOn, tip)  isOn() lights it up
    --   win:AddSide(width, showIf)          a column on the right of the
    --       pages (for a UI.Stage); returns its frame. showIf() -> false
    --       hides it and gives its room back to the pages (checked on every
    --       page change and refresh)
    --   win:Select(key), win:SetSubtitle(text), win:SetStatus(text)
    --   win:Dock(frame, side, gap)          sits against another frame (a
    --       panel beside a game window), as tall as it, not draggable
    --   win:SetIndicator(text, color, pulse) live state dot + text in the
    --       header ("Scanning"); pulse: the dot breathes; nil text hides it
    ---------------------------------------------------------------------------
    function UI.Window(opts)
        local W, H = opts.width or 760, opts.height or 606
        local NAV_W = opts.navWidth or 130
        local LEFT = NAV_W > 0 and NAV_W + 10 + T.pageMargin or T.pageMargin
        local BOTTOM = opts.status ~= false and 26 or 8
        local win = CreateFrame("Frame", opts.name, UIParent, "BackdropTemplate")
        win:SetSize(W, H)
        win:SetPoint("CENTER")
        win:SetFrameStrata("DIALOG")
        win:SetToplevel(true)
        UI.Backdrop(win, T.window, T.windowBorder)
        win:EnableMouse(true)
        win:SetMovable(true)
        win:SetClampedToScreen(true)
        win:RegisterForDrag("LeftButton")
        win:SetScript("OnDragStart", win.StartMoving)
        win:SetScript("OnDragStop", win.StopMovingOrSizing)
        if opts.name then table.insert(UISpecialFrames, opts.name) end
        win:SetScript("OnHide", function() UI.CloseMenu() end)

        -- header: band with a soft brand-color glow from the left
        local header = CreateFrame("Frame", nil, win)
        header:SetPoint("TOPLEFT", 1, -1)
        header:SetPoint("TOPRIGHT", -1, -1)
        header:SetHeight(40)
        local hbg = header:CreateTexture(nil, "BACKGROUND")
        hbg:SetAllPoints()
        hbg:SetColorTexture(unpack(T.header))
        local glow = header:CreateTexture(nil, "BORDER")
        glow:SetAllPoints()
        Gradient(glow, "HORIZONTAL", A, 0.08, 0)
        local hline = header:CreateTexture(nil, "ARTWORK")
        hline:SetPoint("BOTTOMLEFT")
        hline:SetPoint("BOTTOMRIGHT")
        hline:SetHeight(1)
        hline:SetColorTexture(A[1], A[2], A[3], 0.35)

        -- logo: the given texture, or a brand-color diamond
        local logo = header:CreateTexture(nil, "ARTWORK")
        if opts.logo then
            logo:SetSize(24, 24)
            logo:SetTexture(opts.logo)
        else
            logo:SetSize(12, 12)
            logo:SetColorTexture(A[1], A[2], A[3], 1)
            logo:SetRotation(math.rad(45))
        end
        logo:SetPoint("CENTER", header, "LEFT", 22, 0)
        local title = header:CreateFontString(nil, "OVERLAY")
        title:SetFont(STANDARD_TEXT_FONT, 14, "")
        title:SetTextColor(1, 1, 1)
        title:SetText(opts.title or "")
        title:SetPoint("TOPLEFT", header, "TOPLEFT", 42, -6)
        -- release tags already carry the "v" (v1.2.3); a bare number gets one
        local ver = opts.version or ""
        if ver:find("^%d") then ver = "v" .. ver end
        local version = UI.Text(header, ver, "GameFontDisableSmall")
        version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 6, 1)
        local subtitle = UI.Text(header, "", T.labelFont, T.muted)
        subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
        function win:SetSubtitle(text) subtitle:SetText(text or "") end

        local close = UI.IconButton(header, "close", 20, function() win:Hide() end)
        close:SetPoint("RIGHT", -10, 0)
        local lastButton = close
        function win:AddHeaderButton(label, onClick, isOn, tip)
            local b = UI.Button(header, label, 110, 20, onClick)
            b:SetPoint("RIGHT", lastButton, "LEFT", -6, 0)
            lastButton = b
            if tip then UI.Tip(b, label, tip) end
            if isOn then
                b.Refresh = function()
                    if isOn() then
                        b.borderColor = { A[1], A[2], A[3], 1 }
                        b:SetBackdropColor(unpack(T.selected))
                    else
                        b.borderColor = T.border
                        b:SetBackdropColor(unpack(T.button))
                    end
                    b:SetBackdropBorderColor(unpack(b.borderColor))
                end
                Register(b)
            end
            return b
        end

        -- navigation and pages
        local navY = -50
        local navs, pages, builders, order = {}, {}, {}, {}
        -- top of the pages (and the side column): level with the first
        -- navigation button, under the section titles above it
        local pageTop = -50
        local area = CreateFrame("Frame", nil, win)
        area:SetPoint("TOPLEFT", LEFT, pageTop)
        area:SetPoint("BOTTOMRIGHT", -T.pageMargin, BOTTOM)

        local side
        local function PlaceSide()
            if not side then return end
            local on = not side.showIf or side.showIf() and true or false
            side:SetShown(on)
            area:SetPoint("BOTTOMRIGHT", -(T.pageMargin + (on and side:GetWidth() + T.cardGap or 0)), BOTTOM)
        end
        function win:AddSide(width, showIf)
            side = side or CreateFrame("Frame", nil, win)
            side:SetWidth(width)
            side:ClearAllPoints()
            side:SetPoint("TOPRIGHT", -T.pageMargin, pageTop)
            side:SetPoint("BOTTOMRIGHT", -T.pageMargin, BOTTOM)
            side.showIf = showIf
            PlaceSide()
            return side
        end

        function win:AddSection(label)
            local t = UI.Text(win, label, "GameFontDisableSmall")
            t:SetPoint("TOPLEFT", 14, navY - 6)
            navY = navY - 22
            if #order == 0 then
                pageTop = navY
                area:SetPoint("TOPLEFT", LEFT, pageTop)
                if side then side:SetPoint("TOPRIGHT", -T.pageMargin, pageTop) end
            end
        end

        local function PaintNav()
            PlaceSide()
            for key, nb in pairs(navs) do
                local on = key == win.current
                nb:SetBackdropColor(unpack(on and T.navSelected or T.nav))
                nb.text:SetTextColor(unpack(on and T.text or T.textSoft))
                if nb.dot then
                    local lit = nb.dotFn()
                    nb.dot:SetColorTexture(lit and A[1] or 0.3, lit and A[2] or 0.3, lit and A[3] or 0.35, 1)
                end
            end
        end

        function win:AddNav(key, label, build, dot)
            local nb = UI.Button(win, label, NAV_W, 26, function() win:Select(key) end)
            nb:SetPoint("TOPLEFT", 10, navY)
            nb.text:ClearAllPoints()
            nb.text:SetPoint("LEFT", 10, 0)
            if dot then
                nb.dot = nb:CreateTexture(nil, "OVERLAY")
                nb.dot:SetSize(6, 6)
                nb.dot:SetPoint("RIGHT", -9, 0)
                nb.dotFn = dot
            end
            navY = navY - 30
            navs[key] = nb
            builders[key] = build
            table.insert(order, key)
            return nb
        end

        function win:Select(key)
            UI.CloseMenu()
            self.current = key
            for k, p in pairs(pages) do p:SetShown(k == key) end
            if not pages[key] and builders[key] then
                local container = CreateFrame("Frame", nil, area)
                container:SetAllPoints()
                pages[key] = container
                builders[key](container)
            end
            if pages[key] then pages[key]:Show() end
            PaintNav()
            UI.RefreshAll()
        end

        -- status line at the bottom
        if opts.status ~= false then
            local status = UI.Text(win, "", T.labelFont, T.muted)
            status:SetPoint("BOTTOMLEFT", LEFT, 9)
            function win:SetStatus(text) status:SetText(text or "") end
        else
            function win:SetStatus() end
        end

        -- Dock: the window sits against another frame, as tall as it, and
        -- can no longer be dragged. side: "RIGHT" (default) or "LEFT"; gap
        -- in px (default 2). Showing and hiding it stays with the addon.
        function win:Dock(frame, side, gap)
            gap = gap or 2
            self:ClearAllPoints()
            if side == "LEFT" then
                self:SetPoint("TOPRIGHT", frame, "TOPLEFT", -gap, 0)
                self:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", -gap, 0)
            else
                self:SetPoint("TOPLEFT", frame, "TOPRIGHT", gap, 0)
                self:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", gap, 0)
            end
            self:SetMovable(false)
            self:RegisterForDrag()
            self.dockedTo = frame
        end

        -- Indicator: a dot and a short text in the header, left of its
        -- buttons, for a live state ("Scanning"). color { r, g, b } (default
        -- the accent); pulse = true makes the dot breathe. No text hides it.
        local ind
        local function Breathe(self, elapsed)
            self.t = self.t + elapsed
            self.dot:SetAlpha(0.6 + 0.4 * math.cos(self.t * 4))
        end
        function win:SetIndicator(text, color, pulse)
            if not ind then
                ind = CreateFrame("Frame", nil, header)
                ind:SetSize(1, 20)
                ind.text = UI.Text(ind, "", T.labelFont, T.muted)
                ind.text:SetPoint("RIGHT")
                ind.text:SetWordWrap(false)
                ind.dot = ind:CreateTexture(nil, "OVERLAY")
                ind.dot:SetSize(6, 6)
                ind.dot:SetPoint("RIGHT", ind.text, "LEFT", -6, 0)
                ind.t = 0
            end
            ind:ClearAllPoints()
            ind:SetPoint("RIGHT", lastButton, "LEFT", -12, 0)
            local c = color or A
            ind.text:SetText(text or "")
            ind.dot:SetColorTexture(c[1], c[2], c[3], 1)
            ind.dot:SetAlpha(1)
            ind:SetScript("OnUpdate", pulse and Breathe or nil)
            ind:SetShown(text ~= nil and text ~= "")
        end

        function win:Toggle()
            self:SetShown(not self:IsShown())
            if self:IsShown() then UI.RefreshAll() end
        end

        win.header = header
        win.area = area
        win.PaintNav = PaintNav
        UI.windows = UI.windows or {}
        table.insert(UI.windows, win)
        return win
    end

    ---------------------------------------------------------------------------
    -- Refresh every control (values, enabled state) and the visible pages
    ---------------------------------------------------------------------------
    function UI.RefreshAll()
        for _, p in ipairs(UI.pages) do
            if p:IsVisible() then p:HideGone() end
        end
        for _, w in ipairs(UI.widgets) do
            -- addons may add plain tables { Refresh = fn }: those always run
            if w.Refresh and (not w.IsVisible or w:IsVisible()) then w.Refresh(w) end
        end
        for _, p in ipairs(UI.pages) do
            if p:IsVisible() then p:Layout() end
        end
        for _, w in ipairs(UI.windows or {}) do w.PaintNav() end
        if UI.OnRefresh then UI.OnRefresh() end
    end

    -- Value formatters
    UI.pct = function(v) return ("%d%%"):format(v * 100 + 0.5) end
    UI.px = function(v) return ("%d px"):format(v) end
end

lib.parts[#lib.parts + 1] = function(UI, P)
    ---------------------------------------------------------------------------
    -- UI.Rebuild(win, build): the window again, after a language change.
    -- On the next frame (the click that asked for it ends first) the old
    -- window hides and its controls are forgotten (they would keep
    -- refreshing); build() makes and returns the new one, which opens on the
    -- same page, in the same place.
    ---------------------------------------------------------------------------
    local function Inside(frame, root)
        while frame do
            if frame == root then return true end
            frame = frame.GetParent and frame:GetParent()
        end
        return false
    end
    local function Forget(list, root)
        for i = #list, 1, -1 do
            if Inside(list[i], root) then table.remove(list, i) end
        end
    end

    function UI.Rebuild(old, build)
        C_Timer.After(0, function()
            local page, shown = old.current, old:IsShown()
            local point, rel, relPoint, x, y = old:GetPoint(1)
            UI.CloseMenu()
            old:Hide()
            Forget(UI.widgets, old)
            Forget(UI.pages, old)
            Forget(UI.inputs, old)
            Forget(UI.windows or {}, old)
            local win = build()
            if point then
                win:ClearAllPoints()
                win:SetPoint(point, rel, relPoint, x, y)
            end
            if page then win:Select(page) end
            win:SetShown(shown)
            UI.RefreshAll()
        end)
    end
end
