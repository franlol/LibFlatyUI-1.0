-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Buttons and icon buttons
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end
local I = lib.internal
local GLYPHS = I.GLYPHS
local NewGlyph = I.NewGlyph
local SetTextureOrAtlas = I.SetTextureOrAtlas

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent
    local Hover = P.Hover
    local Register = P.Register
    local Row = P.Row
    local S = P.S

    ---------------------------------------------------------------------------
    -- Buttons
    ---------------------------------------------------------------------------
    -- style: nil, "accent" (filled with the brand color) or "danger"
    -- colors of a button style (also used to restyle a button later)
    local function StyleButton(b, style)
        if style == "accent" then
            b.borderColor = { A[1], A[2], A[3], 1 }
            UI.Backdrop(b, { A[1] * 0.4, A[2] * 0.4, A[3] * 0.4, 1 }, b.borderColor)
        else
            b.borderColor = T.border
            UI.Backdrop(b, T.button)
        end
        if b.text then b.text:SetTextColor(unpack(style == "danger" and T.danger or T.text)) end
    end

    function UI.Button(parent, text, w, h, onClick, style)
        local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
        b:SetSize(w or 100, h or 20)
        StyleButton(b, style)
        b.text = UI.Text(b, text, T.labelFont, style == "danger" and T.danger or nil)
        b.text:SetPoint("CENTER")
        b.text:SetJustifyH("CENTER")
        b:SetScript("OnEnter", function(self) Hover(self, true) end)
        b:SetScript("OnLeave", function(self) Hover(self, false) end)
        b:SetScript("OnClick", onClick)
        -- pressed: darker while the mouse button is held down
        local press = b:CreateTexture(nil, "ARTWORK", nil, 7)
        press:SetPoint("TOPLEFT", 1, -1)
        press:SetPoint("BOTTOMRIGHT", -1, 1)
        press:SetColorTexture(0, 0, 0, 0.35)
        press:Hide()
        b:HookScript("OnMouseDown", function() press:Show() end)
        b:HookScript("OnMouseUp", function() press:Hide() end)
        b:HookScript("OnLeave", function() press:Hide() end)
        b:HookScript("OnHide", function() press:Hide() end)
        return b
    end

    -- The one two-step click of the lib (every "confirm" uses it): the
    -- first click arms the button (show(true)), a second one within
    -- CONFIRM_TIME runs action. A double click does not count. It disarms
    -- by itself after CONFIRM_TIME and when the button hides. Only show()
    -- differs between controls: where "Click again to confirm" appears.
    -- b.armed is true while armed; b.Disarm() cancels.
    local CONFIRM_TIME, DOUBLE_CLICK = 3, 0.4
    local function TwoStep(b, action, show)
        local armedAt, token = 0, 0
        local function Disarm()
            if not b.armed then return end
            b.armed = nil
            show(false)
        end
        b:SetScript("OnClick", function(self, ...)
            if not self.armed then
                self.armed, armedAt = true, GetTime()
                show(true)
                token = token + 1
                local mine = token
                C_Timer.After(CONFIRM_TIME, function() if token == mine then Disarm() end end)
                return
            end
            if GetTime() - armedAt < DOUBLE_CLICK then return end
            Disarm()
            if action then action(self, ...) end
        end)
        b:HookScript("OnHide", Disarm)
        b.Disarm = Disarm
    end

    -- Text button: while armed its text reads "Click again to confirm"
    -- (or armedText). Buttons take it as a parameter: confirm = true.
    function UI.Confirm(b, armedText)
        local saved, r, g, bl
        TwoStep(b, b:GetScript("OnClick"), function(on)
            if on then
                saved = b.text:GetText()
                r, g, bl = b.text:GetTextColor()
                b.text:SetText(armedText or S("confirm"))
                b.text:SetTextColor(1, 0.8, 0.3)
            else
                b.text:SetText(saved)
                b.text:SetTextColor(r, g, bl)
            end
        end)
        return b
    end

    -- Row of buttons sharing the width. list = { { text, onClick, style, tip,
    -- confirm = true }, ... }; confirm: asks first (or confirm = "armed text")
    function UI.Buttons(parent, list, opts)
        local r = Row(parent, 20, opts)
        r.buttons = {}
        for i, def in ipairs(list) do
            local b = UI.Button(r, def[1], 80, 20, def[2], def[3])
            if def[4] then UI.Tip(b, def[1], def[4]) end
            if def.confirm then UI.Confirm(b, type(def.confirm) == "string" and def.confirm or nil) end
            r.buttons[i] = b
        end
        r.OnWidth = function(w)
            local n = #r.buttons
            local bw = (w - (n - 1) * 6) / n
            for i, b in ipairs(r.buttons) do
                b:ClearAllPoints()
                b:SetPoint("LEFT", (i - 1) * (bw + 6), 0)
                b:SetWidth(bw)
            end
        end
        return r
    end

    ---------------------------------------------------------------------------
    -- Icon button: a small square button with a drawn glyph ("plus",
    -- "minus", "close", "more", "up", "down", "left", "right") or any
    -- texture (file path or atlas name) for the rest.
    --   size        default 16 (20 fits next to 20 px controls)
    --   opts.tip    tooltip text
    --   opts.style  "danger": glyph in the danger color
    --   opts.isOn() -> true: lit with the accent, like a selected option
    --                  (a toggle: lock, eye...); refreshed with the others
    --   opts.confirm = true  asks first: red border and "Click again to
    --                  confirm" in a tooltip until the second click
    ---------------------------------------------------------------------------
    local GLYPH_COLOR = { 0.8, 0.8, 0.84 }

    function UI.IconButton(parent, icon, size, onClick, opts)
        opts = opts or {}
        size = size or 16
        local b = UI.Button(parent, "", size, size, onClick)
        local danger = opts.style == "danger"
        local base = danger and T.danger or GLYPH_COLOR
        if GLYPHS[icon] then
            b.glyph = NewGlyph(b, icon, math.floor(size * 0.5 + 0.5))
            b.glyph:SetFrameLevel(b:GetFrameLevel() + 1)
            b.glyph:SetColor(unpack(base, 1, 3))
            -- hover: the glyph brightens with the border
            b:HookScript("OnEnter", function()
                if not danger then b.glyph:SetColor(unpack(T.text, 1, 3)) end
            end)
            b:HookScript("OnLeave", function()
                if not (danger or (opts.isOn and opts.isOn())) then b.glyph:SetColor(unpack(base, 1, 3)) end
            end)
        else
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetPoint("TOPLEFT", 2, -2)
            b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
            SetTextureOrAtlas(b.icon, icon)
        end
        if opts.tip then UI.Tip(b, opts.tip) end
        if opts.isOn then
            b.Refresh = function()
                local on = opts.isOn()
                if on then
                    b.borderColor = { A[1], A[2], A[3], 1 }
                    b:SetBackdropColor(A[1] * 0.3, A[2] * 0.3, A[3] * 0.3, 1)
                else
                    b.borderColor = T.border
                    b:SetBackdropColor(unpack(T.button))
                end
                b:SetBackdropBorderColor(unpack(b.borderColor))
                if b.glyph and not danger then
                    b.glyph:SetColor(unpack((on or b:IsMouseOver()) and T.text or base, 1, 3))
                end
            end
            Register(b)
        end
        if opts.confirm then
            -- no room for text: the border turns red and a tooltip asks
            TwoStep(b, onClick, function(on)
                if on then
                    b.borderColor = { T.danger[1], T.danger[2], T.danger[3], 1 }
                    b:SetBackdropBorderColor(unpack(b.borderColor))
                    if b.glyph then b.glyph:SetColor(unpack(T.danger, 1, 3)) end
                    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
                    GameTooltip:SetText(S("confirm"), T.danger[1], T.danger[2], T.danger[3])
                    GameTooltip:Show()
                else
                    b.borderColor = T.border
                    b:SetBackdropBorderColor(unpack(T.border))
                    if b.glyph then b.glyph:SetColor(unpack(base, 1, 3)) end
                    if GameTooltip:GetOwner() == b then GameTooltip:Hide() end
                    if b.Refresh then b.Refresh() end
                end
            end)
        end
        return b
    end

    P.StyleButton = StyleButton
    P.CONFIRM_TIME = CONFIRM_TIME
    P.DOUBLE_CLICK = DOUBLE_CLICK
    P.TwoStep = TwoStep
end
