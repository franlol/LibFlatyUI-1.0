-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Dialog and mover
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent
    local S = P.S

    ---------------------------------------------------------------------------
    -- Confirmation dialog over the screen (darkens what is behind)
    ---------------------------------------------------------------------------
    function UI.Dialog(text, acceptText, onAccept, cancelText)
        local d = UI.dialog
        if not d then
            d = CreateFrame("Frame", nil, UIParent)
            d:SetAllPoints()
            d:SetFrameStrata("FULLSCREEN_DIALOG")
            d:EnableMouse(true)
            local dim = d:CreateTexture(nil, "BACKGROUND")
            dim:SetAllPoints()
            dim:SetColorTexture(0, 0, 0, 0.55)
            d.box = CreateFrame("Frame", nil, d, "BackdropTemplate")
            d.box:SetSize(340, 120)
            d.box:SetPoint("CENTER")
            UI.Backdrop(d.box, T.window, { A[1], A[2], A[3], 1 })
            d.text = UI.Text(d.box, "", T.labelFont)
            d.text:SetPoint("TOPLEFT", 16, -16)
            d.text:SetPoint("TOPRIGHT", -16, -16)
            d.text:SetJustifyH("CENTER")
            d.text:SetWordWrap(true)
            d.accept = UI.Button(d.box, "", 120, 22, nil, "accent")
            d.accept:SetPoint("BOTTOMRIGHT", d.box, "BOTTOM", -4, 14)
            d.cancel = UI.Button(d.box, "", 120, 22, function() d:Hide() end)
            d.cancel:SetPoint("BOTTOMLEFT", d.box, "BOTTOM", 4, 14)
            d:EnableKeyboard(true)
            d:SetScript("OnKeyDown", function(self, key)
                if key == "ESCAPE" then
                    self:SetPropagateKeyboardInput(false)
                    self:Hide()
                else
                    self:SetPropagateKeyboardInput(true)
                end
            end)
            UI.dialog = d
        end
        d.text:SetText(text)
        d.box:SetHeight(math.max(110, d.text:GetStringHeight() + 70))
        d.accept.text:SetText(acceptText or S("accept"))
        d.cancel.text:SetText(cancelText or S("cancel"))
        d.accept:SetScript("OnClick", function()
            d:Hide()
            if onAccept then onAccept() end
        end)
        d:Show()
        return d
    end

    ---------------------------------------------------------------------------
    -- Mover: a box on the screen that the user drags to place something (a
    -- fixed anchor). Arrow keys move it 1 px (Shift: 10 px). Escape, Enter
    -- or its close button finish.
    --   opts = { label, width, height,
    --            point,       the point that is saved (default "CENTER")
    --            get(),       -> x, y: offset of that point from the same
    --                            point of the screen
    --            set(x, y),   on every move
    --            onDone() }   when it closes
    --   local mover = UI.Mover(opts); mover:Show()
    ---------------------------------------------------------------------------
    local function PointXY(f, point)
        local left, bottom, w, h = f:GetRect()
        local x = point:find("LEFT") and left or point:find("RIGHT") and left + w or left + w / 2
        local y = point:find("TOP") and bottom + h or point:find("BOTTOM") and bottom or bottom + h / 2
        return x, y
    end

    function UI.Mover(opts)
        local point = opts.point or "CENTER"
        local m = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        m:SetSize(opts.width or 200, opts.height or 80)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetClampedToScreen(true)
        UI.Backdrop(m, { T.selected[1], T.selected[2], T.selected[3], 0.75 }, { A[1], A[2], A[3], 1 })
        m:EnableMouse(true)
        m:SetMovable(true)
        m:RegisterForDrag("LeftButton")
        m:Hide()
        local name = UI.Text(m, opts.label or "", T.titleFont, T.text)
        name:SetPoint("CENTER", 0, 7)
        name:SetJustifyH("CENTER")
        local coords = UI.Text(m, "", T.labelFont, T.muted)
        coords:SetPoint("TOP", name, "BOTTOM", 0, -4)
        coords:SetJustifyH("CENTER")
        local close = UI.IconButton(m, "close", 16, function() m:Hide() end)
        close:SetPoint("TOPRIGHT", -4, -4)

        local function Place(x, y)
            x, y = math.floor(x + 0.5), math.floor(y + 0.5)
            m:ClearAllPoints()
            m:SetPoint(point, UIParent, point, x, y)
            coords:SetText(("%d, %d"):format(x, y))
            return x, y
        end
        local function Save()
            local mx, my = PointXY(m, point)
            local px, py = PointXY(UIParent, point)
            local x, y = Place(mx - px, my - py)
            if opts.set then opts.set(x, y) end
        end
        m:SetScript("OnDragStart", m.StartMoving)
        m:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            Save()
        end)
        m:EnableKeyboard(true)
        m:SetScript("OnKeyDown", function(self, key)
            local step = IsShiftKeyDown() and 10 or 1
            local dx = (key == "LEFT" and -step) or (key == "RIGHT" and step) or 0
            local dy = (key == "DOWN" and -step) or (key == "UP" and step) or 0
            if dx ~= 0 or dy ~= 0 then
                self:SetPropagateKeyboardInput(false)
                local mx, my = PointXY(m, point)
                local px, py = PointXY(UIParent, point)
                local x, y = Place(mx - px + dx, my - py + dy)
                if opts.set then opts.set(x, y) end
            elseif key == "ESCAPE" or key == "ENTER" then
                self:SetPropagateKeyboardInput(false)
                self:Hide()
            else
                self:SetPropagateKeyboardInput(true)
            end
        end)
        m:SetScript("OnShow", function()
            local x, y = 0, 0
            if opts.get then x, y = opts.get() end
            Place(x or 0, y or 0)
        end)
        m:SetScript("OnHide", function()
            m:StopMovingOrSizing()
            if opts.onDone then opts.onDone() end
        end)
        return m
    end
end
