-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Big button, spotlight, tile grid, stage
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end
local I = lib.internal
local FLAT = I.FLAT
local Gradient = I.Gradient
local NewTriangle = I.NewTriangle

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent
    local MiniChart = P.MiniChart
    local Register = P.Register
    local Row = P.Row

    -- A font string in the label font's file at size px
    local function SizedText(parent, size, color, layer)
        local fs = parent:CreateFontString(nil, layer or "OVERLAY")
        local font = _G[T.labelFont] or GameFontHighlightSmall
        fs:SetFont(font:GetFont() or STANDARD_TEXT_FONT, size, "")
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        local c = color or T.text
        fs:SetTextColor(c[1], c[2], c[3])
        return fs
    end

    -- A soft light of a color around frame that breathes (brighter, dimmer)
    -- while shown: glow:Set(color or nil)
    local function Breathing(frame)
        local sb = lib.ShapeBorder(frame)
        local anim = sb.frame:CreateAnimationGroup()
        anim:SetLooping("BOUNCE")
        local a = anim:CreateAnimation("Alpha")
        a:SetFromAlpha(1)
        a:SetToAlpha(0.3)
        a:SetDuration(0.9)
        local g = {}
        function g:Set(color)
            if color then
                sb:SetGlow({ color[1], color[2], color[3], color[4] or 0.5 })
                if not anim:IsPlaying() then anim:Play() end
            else
                sb:SetGlow(nil)
                anim:Stop()
            end
        end
        return g
    end

    -- Text colors on top of the brand color: dark, so they read on it
    local function OnAccent() return { A[1] * 0.15, A[2] * 0.15, A[3] * 0.15 } end

    ---------------------------------------------------------------------------
    -- BigButton: the one large button for the main action of a screen. It
    -- never moves, so the mouse can wait on it; it lights up (filled with
    -- the brand color) while there is something to do, with one quick flash
    -- as it lights.
    --   opts.height       row height (default 48)
    --   opts.fontSize     text size (default 16)
    --   opts.text()       -> its text
    --   opts.key()        -> a key that does the same ("SPACE"), shown in a
    --                        small cap before the text; nil: no cap
    --   opts.hot()        -> true: lit
    --   opts.enabled()    -> false: clicks do nothing (it stays readable)
    --   opts.onClick(button)
    ---------------------------------------------------------------------------
    function UI.BigButton(parent, opts)
        local h = opts.height or 48
        local r = Row(parent, h, opts)
        local b = CreateFrame("Button", nil, r, "BackdropTemplate")
        b:SetAllPoints()
        b:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
        r.button = b
        local cap = CreateFrame("Frame", nil, b, "BackdropTemplate")
        cap:SetBackdrop({ bgFile = FLAT })
        cap:SetHeight(math.floor(h * 0.45))
        cap.text = SizedText(cap, math.max(9, math.floor(h * 0.22)))
        cap.text:SetPoint("CENTER")
        local text = SizedText(b, opts.fontSize or 16)
        local flash = b:CreateTexture(nil, "OVERLAY", nil, 7)
        flash:SetAllPoints()
        flash:SetColorTexture(1, 1, 1, 1)
        flash:SetAlpha(0)
        local fade = flash:CreateAnimationGroup()
        local fa = fade:CreateAnimation("Alpha")
        fa:SetFromAlpha(0.7)
        fa:SetToAlpha(0)
        fa:SetDuration(0.3)
        fade:SetScript("OnFinished", function() flash:SetAlpha(0) end)
        local press = b:CreateTexture(nil, "ARTWORK", nil, 7)
        press:SetPoint("TOPLEFT", 1, -1)
        press:SetPoint("BOTTOMRIGHT", -1, 1)
        press:SetColorTexture(0, 0, 0, 0.3)
        press:Hide()

        -- cap and text centered together
        local function Layout()
            local tw = text:GetStringWidth()
            if cap:IsShown() then
                local cw = cap.text:GetStringWidth() + 16
                cap:SetWidth(cw)
                local left = -(cw + 10 + tw) / 2
                cap:ClearAllPoints()
                cap:SetPoint("LEFT", b, "CENTER", left, 0)
                text:ClearAllPoints()
                text:SetPoint("LEFT", cap, "RIGHT", 10, 0)
            else
                text:ClearAllPoints()
                text:SetPoint("CENTER")
            end
        end

        local hot, over
        local function Paint()
            local bg, border, fg, capBg, capFg
            if hot then
                local k = over and 1.12 or 1
                bg = { math.min(1, A[1] * k), math.min(1, A[2] * k), math.min(1, A[3] * k), 1 }
                border, fg, capBg, capFg = { A[1], A[2], A[3], 1 }, OnAccent(), OnAccent(), A
            else
                bg, fg, capBg, capFg = T.button, T.muted, T.fieldDark, T.muted
                border = over and { A[1], A[2], A[3], 1 } or T.border
            end
            b:SetBackdropColor(unpack(bg))
            b:SetBackdropBorderColor(unpack(border))
            text:SetTextColor(fg[1], fg[2], fg[3])
            cap:SetBackdropColor(capBg[1], capBg[2], capBg[3], 1)
            cap.text:SetTextColor(capFg[1], capFg[2], capFg[3])
        end

        b:SetScript("OnEnter", function() over = true Paint() end)
        b:SetScript("OnLeave", function() over = false press:Hide() Paint() end)
        b:SetScript("OnMouseDown", function() press:Show() end)
        b:SetScript("OnMouseUp", function() press:Hide() end)
        b:SetScript("OnClick", function(self)
            if opts.enabled and not opts.enabled() then return end
            if opts.onClick then opts.onClick(self) end
        end)

        r.Refresh = function()
            local now = opts.hot and opts.hot() and true or false
            if now and hot == false and r:IsVisible() then fade:Stop() fade:Play() end
            hot = now
            text:SetText(opts.text and opts.text() or "")
            local key = opts.key and opts.key()
            cap.text:SetText(key or "")
            cap:SetShown(key ~= nil and key ~= "")
            Paint()
            Layout()
        end
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Spotlight: one thing shown big (the best offer, the current target),
    -- in a box with a large icon.
    --   get() -> nil (shows opts.empty) or a view:
    --     icon, iconBorder = { r, g, b }     the icon's frame, with a soft
    --                                        light of the same color
    --     title, titleColor
    --     line1, line2                       two lines under the title
    --                                        (color codes allowed)
    --     value, valueColor                  big text on the right ("-26%")
    --     sub, subColor                      a line under value
    --     border = { r, g, b }               the box's frame (nil: the card's)
    --     timer = { start, length }          a bar on top that empties from
    --     timerColor                         start (GetTime()) over length s
    --   opts.height (default 120)
    --   opts.empty, opts.emptySub            texts (or functions) with nothing
    --   opts.tooltip(tip, view)              GameTooltip, owned and shown
    ---------------------------------------------------------------------------
    function UI.Spotlight(parent, get, opts)
        opts = opts or {}
        local h = opts.height or 120
        local r = Row(parent, h, opts)
        local box = CreateFrame("Frame", nil, r, "BackdropTemplate")
        box:SetAllPoints()
        UI.Backdrop(box, T.card, T.cardBorder)
        local pad = 14
        local isz = h - 2 * pad - 4
        local icon = CreateFrame("Frame", nil, box)
        icon:SetSize(isz, isz)
        icon:SetPoint("LEFT", pad + 2, 0)
        icon.tex = icon:CreateTexture(nil, "ARTWORK")
        icon.tex:SetAllPoints()
        icon.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local ring = lib.ShapeBorder(icon)
        local value = SizedText(box, math.floor(h * 0.3))
        value:SetPoint("TOPRIGHT", -pad, -pad - 4)
        value:SetJustifyH("RIGHT")
        local sub = SizedText(box, 13)
        sub:SetPoint("TOPRIGHT", value, "BOTTOMRIGHT", 0, -6)
        sub:SetJustifyH("RIGHT")
        local title = SizedText(box, 18)
        title:SetPoint("TOPLEFT", icon, "TOPRIGHT", pad, -2)
        title:SetPoint("RIGHT", value, "LEFT", -12, 0)
        local line1 = SizedText(box, 15)
        line1:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
        line1:SetPoint("RIGHT", value, "LEFT", -12, 0)
        local line2 = SizedText(box, 12, T.muted)
        line2:SetPoint("TOPLEFT", line1, "BOTTOMLEFT", 0, -6)
        line2:SetPoint("RIGHT", value, "LEFT", -12, 0)
        local emptyText = SizedText(box, 16)
        emptyText:SetPoint("CENTER", 0, 9)
        emptyText:SetJustifyH("CENTER")
        local emptySub = SizedText(box, 12, T.muted)
        emptySub:SetPoint("TOP", emptyText, "BOTTOM", 0, -8)
        emptySub:SetJustifyH("CENTER")
        -- the timer bar
        local track = box:CreateTexture(nil, "ARTWORK")
        track:SetPoint("TOPLEFT", 1, -1)
        track:SetPoint("TOPRIGHT", -1, -1)
        track:SetHeight(3)
        track:SetColorTexture(T.fieldDark[1], T.fieldDark[2], T.fieldDark[3], 1)
        local fill = box:CreateTexture(nil, "OVERLAY")
        fill:SetPoint("TOPLEFT", 1, -1)
        fill:SetHeight(3)

        local view
        local function Tick()
            local t = view and view.timer
            local left = t and 1 - (GetTime() - t.start) / t.length or 0
            if left <= 0 then
                fill:Hide()
                box:SetScript("OnUpdate", nil)
                return
            end
            fill:SetWidth(math.max(1, (box:GetWidth() - 2) * left))
            fill:Show()
        end

        local function Show(on)
            icon:SetShown(on) title:SetShown(on) line1:SetShown(on) line2:SetShown(on)
            value:SetShown(on) sub:SetShown(on)
            emptyText:SetShown(not on) emptySub:SetShown(not on)
        end
        local function Pick(v) if type(v) == "function" then return v() end return v end
        local function Color(fs, c) c = c or T.text fs:SetTextColor(c[1], c[2], c[3]) end

        box:EnableMouse(true)
        box:SetScript("OnEnter", function(self)
            if not (view and opts.tooltip) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            opts.tooltip(GameTooltip, view)
            GameTooltip:Show()
        end)
        box:SetScript("OnLeave", function() GameTooltip:Hide() end)

        r.Refresh = function()
            view = get()
            Show(view ~= nil)
            if not view then
                emptyText:SetText(Pick(opts.empty) or "")
                emptySub:SetText(Pick(opts.emptySub) or "")
                box:SetBackdropBorderColor(unpack(T.cardBorder))
                ring:SetBorder(0) ring:SetGlow(nil)
                fill:Hide()
                box:SetScript("OnUpdate", nil)
                return
            end
            icon.tex:SetTexture(view.icon or 134400)
            local q = view.iconBorder
            if q then
                ring:SetBorder(2, { q[1], q[2], q[3], 1 })
                ring:SetGlow({ q[1], q[2], q[3], 0.45 })
            else
                ring:SetBorder(1, T.border) ring:SetGlow(nil)
            end
            title:SetText(view.title or "") Color(title, view.titleColor)
            line1:SetText(view.line1 or "")
            line2:SetText(view.line2 or "")
            value:SetText(view.value or "") Color(value, view.valueColor)
            sub:SetText(view.sub or "") Color(sub, view.subColor)
            local bc = view.border
            if bc then box:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1)
            else box:SetBackdropBorderColor(unpack(T.cardBorder)) end
            local tc = view.timerColor or A
            fill:SetColorTexture(tc[1], tc[2], tc[3], 1)
            if view.timer then
                box:SetScript("OnUpdate", Tick)
                Tick()
            else
                fill:Hide()
                box:SetScript("OnUpdate", nil)
            end
        end
        r:HookScript("OnHide", function() box:SetScript("OnUpdate", nil) end)
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- TileGrid: items as tiles in columns. A tile has an icon and a title
    -- on top, a big value with a tag on its right, and a small chart in a
    -- darker band along the bottom. The wheel scrolls by rows.
    --   opts.items()                  -> list
    --   opts.columns (3), opts.tileHeight (96), opts.rows (rows shown, 3)
    --   opts.icon(item), opts.iconBorder(item) -> { r, g, b }
    --   opts.title(item), opts.titleColor(item)
    --   opts.value(item), opts.valueColor(item)
    --   opts.tag(item)                -> text, color, filled (a filled box
    --                                    of the color with dark text), arrow
    --                                    ("up" / "down": a triangle before it)
    --   opts.chart(item)              -> chart data (see Charts) or nil
    --   opts.border(item)             -> color: a 2 px frame (nil: the usual)
    --   opts.glow(item)               -> color: a soft light that breathes
    --   opts.mark(item)               -> color: a thin line along the top
    --   opts.onClick(item, button), opts.tooltip(item, tip)
    --   opts.empty                    text (or function) with no items
    ---------------------------------------------------------------------------
    function UI.TileGrid(parent, opts)
        local cols, th, rows = opts.columns or 3, opts.tileHeight or 96, opts.rows or 3
        local GAP = 6
        local r = Row(parent, rows * th + (rows - 1) * GAP, opts)
        local tiles, offset, list = {}, 0, {}
        local empty = UI.Text(r, "", T.labelFont, T.muted)
        empty:SetPoint("CENTER")

        local function Call(fn, item) if fn then return fn(item) end end

        local function NewTile()
            local t = CreateFrame("Button", nil, r, "BackdropTemplate")
            t:SetHeight(th)
            UI.Backdrop(t, T.card, T.cardBorder)
            t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            -- top: icon and title; middle: the value with the tag on its
            -- right; bottom: the chart, in its own band (no text over it)
            local holder = CreateFrame("Frame", nil, t)
            holder:SetSize(22, 22)
            holder:SetPoint("TOPLEFT", 10, -10)
            t.icon = holder:CreateTexture(nil, "ARTWORK")
            t.icon:SetAllPoints()
            t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            t.ring = lib.ShapeBorder(holder)
            t.title = UI.Text(t, "", T.titleFont)
            t.title:SetPoint("LEFT", holder, "RIGHT", 8, 0)
            t.title:SetPoint("RIGHT", -10, 0)
            t.title:SetWordWrap(false)
            t.value = SizedText(t, 17)
            t.value:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -8)
            t.tag = CreateFrame("Frame", nil, t, "BackdropTemplate")
            t.tag:SetBackdrop({ bgFile = FLAT })
            t.tag:SetHeight(18)
            -- placed from the tile and the icon only: the value leans on the
            -- tag, so the tag must not lean on the value
            t.tag:SetPoint("TOPRIGHT", t, "TOPRIGHT", -10, -39)
            t.tag.text = UI.Text(t.tag, "", T.labelFont)
            t.tag.text:SetPoint("RIGHT", t.tag, "RIGHT", 0, 0)
            t.tag.arrow = NewTriangle(t.tag)
            t.tag.arrow:SetPoint("LEFT")
            t.value:SetPoint("RIGHT", t.tag, "LEFT", -6, 0)
            local band = math.max(16, th - 66)
            t.band = t:CreateTexture(nil, "BACKGROUND", nil, 1)
            t.band:SetPoint("BOTTOMLEFT", 1, 1)
            t.band:SetPoint("BOTTOMRIGHT", -1, 1)
            t.band:SetHeight(band)
            t.band:SetColorTexture(0, 0, 0, 0.25)
            t.chart = MiniChart(t, band - 4)
            t.chart:SetPoint("BOTTOMLEFT", 1, 3)
            t.chart:SetPoint("BOTTOMRIGHT", -1, 3)
            t.hover = t:CreateTexture(nil, "BACKGROUND", nil, 2)
            t.hover:SetPoint("TOPLEFT", 1, -1)
            t.hover:SetPoint("BOTTOMRIGHT", -1, 1)
            t.hover:SetColorTexture(1, 1, 1, 0.04)
            t.hover:Hide()
            t.frame = CreateFrame("Frame", nil, t, "BackdropTemplate")
            t.frame:SetAllPoints()
            t.frame:SetBackdrop({ edgeFile = FLAT, edgeSize = 2 })
            t.top = t:CreateTexture(nil, "OVERLAY")
            t.top:SetPoint("TOPLEFT", 1, -1)
            t.top:SetPoint("TOPRIGHT", -1, -1)
            t.top:SetHeight(2)
            t.glow = Breathing(t)
            t:SetScript("OnEnter", function(self)
                self:SetBackdropBorderColor(A[1], A[2], A[3], 1)
                self.hover:Show()
                if opts.tooltip and self.item then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    opts.tooltip(self.item, GameTooltip)
                    GameTooltip:Show()
                end
            end)
            t:SetScript("OnLeave", function(self)
                self:SetBackdropBorderColor(unpack(T.cardBorder))
                self.hover:Hide()
                GameTooltip:Hide()
            end)
            t:SetScript("OnClick", function(self, button)
                if opts.onClick and self.item then opts.onClick(self.item, button) end
            end)
            return t
        end

        local function Fill(t, item)
            t.item = item
            t.icon:SetTexture(Call(opts.icon, item) or 134400)
            local q = Call(opts.iconBorder, item)
            t.ring:SetBorder(1, q and { q[1], q[2], q[3], 1 } or T.border)
            t.title:SetText(Call(opts.title, item) or "")
            local tc = Call(opts.titleColor, item) or T.text
            t.title:SetTextColor(tc[1], tc[2], tc[3])
            t.value:SetText(Call(opts.value, item) or "")
            local vc = Call(opts.valueColor, item) or T.text
            t.value:SetTextColor(vc[1], vc[2], vc[3])
            local text, color, filled, arrow
            if opts.tag then text, color, filled, arrow = opts.tag(item) end
            color = color or T.muted
            t.tag.text:SetText(text or "")
            if filled then arrow = nil end
            local aw = arrow and 10 or 0
            t.tag.text:ClearAllPoints()
            t.tag.text:SetPoint("RIGHT", t.tag, "RIGHT", filled and -5 or 0, 0)
            t.tag:SetWidth(math.max(1, t.tag.text:GetStringWidth() + (filled and 10 or 0) + aw))
            t.tag.arrow:SetVertexColor(color[1], color[2], color[3])
            t.tag.arrow:SetDirection(arrow)
            t.tag:SetShown(text ~= nil and text ~= "")
            if filled then
                t.tag:SetBackdropColor(color[1], color[2], color[3], 1)
                local d = { color[1] * 0.15, color[2] * 0.15, color[3] * 0.15 }
                t.tag.text:SetTextColor(d[1], d[2], d[3])
            else
                t.tag:SetBackdropColor(0, 0, 0, 0)
                t.tag.text:SetTextColor(color[1], color[2], color[3])
            end
            t.chart:SetData(Call(opts.chart, item))
            local bc = Call(opts.border, item)
            t.frame:SetShown(bc ~= nil)
            if bc then t.frame:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1) end
            t.glow:Set(Call(opts.glow, item))
            local mc = Call(opts.mark, item)
            t.top:SetShown(mc ~= nil)
            if mc then t.top:SetColorTexture(mc[1], mc[2], mc[3], 1) end
        end

        local function Layout()
            local w = r:GetWidth()
            if w <= 0 then return end
            local tw = (w - (cols - 1) * GAP) / cols
            for i = 1, rows * cols do
                local t = tiles[i]
                if t then
                    local row, col = math.floor((i - 1) / cols), (i - 1) % cols
                    t:ClearAllPoints()
                    t:SetPoint("TOPLEFT", col * (tw + GAP), -row * (th + GAP))
                    t:SetWidth(tw)
                end
            end
        end

        local function Draw()
            local maxOffset = math.max(0, math.ceil(#list / cols) - rows)
            offset = math.max(0, math.min(offset, maxOffset))
            for i = 1, rows * cols do
                local item = list[offset * cols + i]
                local t = tiles[i]
                if item then
                    if not t then
                        t = NewTile()
                        tiles[i] = t
                        Layout()
                    end
                    Fill(t, item)
                    t:Show()
                elseif t then
                    t.item = nil
                    t.glow:Set(nil)
                    t:Hide()
                end
            end
            local e = opts.empty
            if type(e) == "function" then e = e() end
            empty:SetText(#list == 0 and e or "")
        end

        r:EnableMouseWheel(true)
        r:SetScript("OnMouseWheel", function(_, d)
            offset = offset - d
            Draw()
        end)
        r.OnWidth = Layout
        r:SetScript("OnSizeChanged", Layout)
        r.Refresh = function()
            list = opts.items() or {}
            Draw()
        end
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Stage: a dark box that shows a live sample (a tooltip, a frame), with
    -- optional tabs above it to switch samples. It is a row, so it fits in a
    -- card; or place it yourself (for example in win:AddSide).
    --   opts.height            row height (default 200)
    --   opts.tabs = { { key, label }, ... }, opts.onTab(key)   tabs on top
    --   opts.refresh(body)     called on every refresh while it is visible
    --   stage.body             the frame the sample goes in
    --   stage.tabs             the tabs (stage.tabs:Select(key))
    -- The sample is yours: build it in body, keep it, update it in refresh.
    ---------------------------------------------------------------------------
    function UI.Stage(parent, opts)
        opts = opts or {}
        local r = Row(parent, opts.height or 200, opts)
        local top = 0
        if opts.tabs then
            r.tabs = UI.Tabs(r, opts.tabs, opts.onTab)
            r.tabs:SetPoint("TOPLEFT")
            r.tabs:SetPoint("TOPRIGHT")
            top = 26 + 8
        end
        local box = CreateFrame("Frame", nil, r, "BackdropTemplate")
        box:SetPoint("TOPLEFT", 0, -top)
        box:SetPoint("BOTTOMRIGHT")
        UI.Backdrop(box, T.fieldDark, T.cardBorder)
        -- a soft brand-color light rising from the bottom
        local light = box:CreateTexture(nil, "BORDER")
        light:SetPoint("TOPLEFT", 1, -1)
        light:SetPoint("BOTTOMRIGHT", -1, 1)
        Gradient(light, "VERTICAL", A, 0.1, 0)
        r.box = box
        r.body = CreateFrame("Frame", nil, box)
        r.body:SetPoint("TOPLEFT", 1, -1)
        r.body:SetPoint("BOTTOMRIGHT", -1, 1)
        if opts.refresh then
            r.Refresh = function()
                if r:IsVisible() then opts.refresh(r.body) end
            end
            r:HookScript("OnShow", r.Refresh)
            Register(r)
        end
        return r
    end
end
