-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Color, text input, key binding, help text, dividers
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent
    local Changed = P.Changed
    local Hover = P.Hover
    local Register = P.Register
    local Row = P.Row
    local S = P.S
    local TwoStep = P.TwoStep

    ---------------------------------------------------------------------------
    -- Color swatch: color box on the left, label on the right.
    -- getColor() returns a { r, g, b, a } table that the picker edits.
    -- opts.alpha: the picker also edits the opacity
    -- opts.default = { r, g, b, a } (or a function that returns it): a red
    -- Reset button on the right, shown only while the color differs from
    -- it. It asks first ("Click again to confirm" in place of the label).
    ---------------------------------------------------------------------------
    local function SameColor(c, d)
        local function Near(x, y) return math.abs((x or 1) - (y or 1)) < 0.002 end
        return Near(c.r, d.r) and Near(c.g, d.g) and Near(c.b, d.b) and Near(c.a, d.a)
    end

    local function OpenColorPicker(c, hasAlpha, onChange)
        local prev = { r = c.r, g = c.g, b = c.b, a = c.a }
        local function Apply()
            c.r, c.g, c.b = ColorPickerFrame:GetColorRGB()
            if hasAlpha then c.a = ColorPickerFrame:GetColorAlpha() end
            onChange()
        end
        local function Cancel()
            c.r, c.g, c.b, c.a = prev.r, prev.g, prev.b, prev.a
            onChange()
        end
        ColorPickerFrame:SetupColorPickerAndShow({
            r = c.r, g = c.g, b = c.b, opacity = c.a or 1, hasOpacity = hasAlpha,
            swatchFunc = Apply, opacityFunc = Apply, cancelFunc = Cancel,
        })
    end

    function UI.Swatch(parent, label, getColor, onChange, opts)
        opts = opts or {}
        opts.label = label
        local r = Row(parent, T.rowHeight, opts)
        local s = CreateFrame("Button", nil, r, "BackdropTemplate")
        s:SetSize(28, 14)
        s:SetPoint("LEFT")
        s.borderColor = { 0.6, 0.6, 0.6, 1 }
        UI.Backdrop(s, { 1, 1, 1, 1 }, s.borderColor)
        r.label = UI.Text(r, label)
        r.label:SetPoint("LEFT", s, "RIGHT", 6, 0)
        s:SetScript("OnEnter", function(self) Hover(self, true) end)
        s:SetScript("OnLeave", function(self) Hover(self, false) end)
        -- no color (nothing saved yet): the swatch shows empty, the rest of
        -- the window keeps refreshing
        local function Default()
            local d = opts.default
            if type(d) == "function" then d = d() end
            return d
        end
        -- Reset asks first (the shared two-step click); while armed,
        -- "Click again to confirm" shows in place of the label
        if opts.default then
            r.reset = UI.Button(r, S("reset"), 40, 16, nil, "danger")
            r.reset:SetWidth(math.max(40, math.ceil(r.reset.text:GetStringWidth()) + 14))
            r.reset:SetPoint("RIGHT")
            r.label:SetPoint("RIGHT", r.reset, "LEFT", -6, 0)
            r.label:SetWordWrap(false)
            r.msg = UI.Text(r, S("confirm"), T.labelFont, T.danger)
            r.msg:SetPoint("LEFT", s, "RIGHT", 6, 0)
            r.msg:SetPoint("RIGHT", r.reset, "LEFT", -6, 0)
            r.msg:SetWordWrap(false)
            r.msg:Hide()
            TwoStep(r.reset, function()
                local c, d = getColor(), Default()
                if not (c and d) then return end
                c.r, c.g, c.b, c.a = d.r, d.g, d.b, d.a
                r.Refresh()
                if onChange then onChange() end
                Changed()
            end, function(on)
                r.msg:SetShown(on)
                r.label:SetShown(not on)
                r.reset.borderColor = on and { T.danger[1], T.danger[2], T.danger[3], 1 } or T.border
                r.reset:SetBackdropBorderColor(unpack(r.reset.borderColor))
            end)
        end
        r.Refresh = function()
            local c = getColor()
            if c then s:SetBackdropColor(c.r, c.g, c.b, 1) else s:SetBackdropColor(0, 0, 0, 0) end
            if r.reset then
                local d = Default()
                local differs = c ~= nil and d ~= nil and not SameColor(c, d)
                if not differs then r.reset.Disarm() end
                r.reset:SetShown(differs)
            end
        end
        s:SetScript("OnClick", function()
            local c = getColor()
            if not c then return end
            OpenColorPicker(c, opts.alpha, function()
                r.Refresh()
                if onChange then onChange() end
            end)
        end)
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Text input
    ---------------------------------------------------------------------------
    -- Plain one-line edit box with the theme look. Tab moves to the next
    -- visible input of the instance, Shift+Tab to the previous one.
    function UI.EditBox(parent, w, h)
        local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
        e:SetSize(w or 120, h or 20)
        e.borderColor = T.border
        UI.Backdrop(e, T.fieldDark)
        e:SetFontObject(ChatFontNormal)
        e:SetTextInsets(5, 5, 0, 0)
        e:SetAutoFocus(false)
        e:SetScript("OnEscapePressed", e.ClearFocus)
        e:HookScript("OnEditFocusGained", function(self) Hover(self, true) end)
        e:HookScript("OnEditFocusLost", function(self) Hover(self, false) end)
        e:SetScript("OnTabPressed", function(self)
            local list = UI.inputs
            local dir = IsShiftKeyDown() and -1 or 1
            local at
            for i, other in ipairs(list) do if other == self then at = i break end end
            if not at then return end
            for k = 1, #list do
                local other = list[((at - 1 + k * dir) % #list) + 1]
                if other:IsVisible() then
                    other:SetFocus()
                    return
                end
            end
        end)
        table.insert(UI.inputs, e)
        return e
    end

    -- Labelled input: the value is saved on Enter (or when focus leaves, if
    -- opts.saveOnBlur)
    function UI.Input(parent, label, get, set, opts)
        opts = opts or {}
        opts.label = label
        local top = label and -14 or 0
        local r = Row(parent, (label and 14 or 0) + 20, opts)
        if label then
            r.label = UI.Text(r, label)
            r.label:SetPoint("TOPLEFT")
        end
        local e = UI.EditBox(r, 150)
        e:SetPoint("TOPLEFT", 0, top)
        e:SetPoint("TOPRIGHT", 0, top)
        local function Save()
            set(e:GetText())
            Changed()
        end
        e:SetScript("OnEnterPressed", function(self)
            Save()
            self:ClearFocus()
        end)
        e:HookScript("OnEditFocusLost", function(self)
            if opts.saveOnBlur then Save() else self:SetText(get() or "") end
        end)
        r.Refresh = function()
            local text = get() or ""
            if not e:HasFocus() and e:GetText() ~= text then e:SetText(text) end
        end
        r.edit = e
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Key binding: a field that shows a key ("Shift-B") and records a new
    -- one. get() / set(key) use the game's binding names ("SHIFT-B",
    -- "BUTTON4"; nil: none). Keys are read as the game's own Key Bindings
    -- window reads them:
    --   click        starts listening ("Press a key"); one field of the
    --                instance listens at a time
    --   a key        sets it, with Alt / Ctrl / Shift held. A modifier
    --                alone waits for the key that goes with it.
    --   middle or side mouse button   sets it
    --   Escape, a left or right click, or the field hiding: cancels
    --   x            clears the key (shown while one is set)
    -- The field only records a key: binding it is up to the addon.
    ---------------------------------------------------------------------------
    local listening   -- the key field of this instance waiting for a key

    function UI.KeyBind(parent, label, get, set, opts)
        opts = opts or {}
        opts.label = label
        local top = label and -14 or 0
        local r = Row(parent, (label and 14 or 0) + 20, opts)
        if label then
            r.label = UI.Text(r, label)
            r.label:SetPoint("TOPLEFT")
        end
        local b = UI.Button(r, "", 150, 20)
        b:SetPoint("TOPLEFT", 0, top)
        b:SetPoint("TOPRIGHT", 0, top)
        b:RegisterForClicks("AnyUp")
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", 6, 0)
        b.text:SetPoint("RIGHT", -22, 0)
        b.text:SetJustifyH("LEFT")
        b.text:SetWordWrap(false)
        local clear = UI.Button(b, "x", 16, 16)
        clear:SetPoint("RIGHT", -2, 0)
        r.button = b

        local function Show()
            local key = get()
            if listening == r then
                b.text:SetText(S("pressKey"))
                b.text:SetTextColor(A[1], A[2], A[3])
            elseif key then
                b.text:SetText(GetBindingText(key))
                b.text:SetTextColor(unpack(T.text))
            else
                b.text:SetText(S("notBound"))
                b.text:SetTextColor(unpack(T.muted))
            end
            clear:SetShown(key ~= nil and listening ~= r)
            b.borderColor = listening == r and { A[1], A[2], A[3], 1 } or T.border
            b:SetBackdropBorderColor(unpack(b.borderColor))
        end

        local function Stop()
            if listening ~= r then return end
            listening = nil
            b:EnableKeyboard(false)
            Show()
        end

        local function Listen()
            if listening then listening.StopListening() end
            listening = r
            b:EnableKeyboard(true)
            Show()
        end

        local function Record(key)
            Stop()
            set(CreateKeyChordStringUsingMetaKeyState(key))
            Show()
            Changed()
        end

        b:SetScript("OnKeyDown", function(_, key)
            key = GetConvertedKeyOrButton(key)
            if key == "ESCAPE" then Stop() return end
            if IsKeyPressIgnoredForBinding(key) then return end
            Record(key)
        end)
        b:SetScript("OnClick", function(_, button)
            local key = GetConvertedKeyOrButton(button)
            if listening == r and not (IsLeftMouseButton(button) or IsRightMouseButton(button)) then
                Record(key)
            elseif listening == r then
                Stop()
            elseif IsLeftMouseButton(button) then
                Listen()
            end
        end)
        clear:SetScript("OnClick", function()
            set(nil)
            Show()
            Changed()
        end)
        r:HookScript("OnHide", Stop)

        r.StopListening = Stop
        r.Refresh = Show
        return Register(r)
    end

    -- Search box: grey hint while empty, a clear button, and onChange(text)
    -- called on every keystroke
    function UI.SearchBox(parent, hint, onChange, opts)
        local r = Row(parent, 20, opts)
        local e = UI.EditBox(r, 150)
        e:SetAllPoints()
        e:SetTextInsets(5, 20, 0, 0)
        local placeholder = UI.Text(e, hint or S("search"), T.labelFont, T.muted)
        placeholder:SetPoint("LEFT", 6, 0)
        local clear = UI.Button(e, "x", 16, 16, function()
            e:SetText("")
            e:ClearFocus()
        end)
        clear:SetPoint("RIGHT", -2, 0)
        clear:Hide()
        e:SetScript("OnTextChanged", function(self)
            local text = self:GetText()
            placeholder:SetShown(text == "")
            clear:SetShown(text ~= "")
            if onChange then onChange(text) end
        end)
        e:SetScript("OnEnterPressed", e.ClearFocus)
        r.edit = e
        return r
    end

    -- Multi-line text box with its own scroll (code, long text).
    -- height = visible height; the edit box is row.edit
    -- opts.oneCode: the box holds one pasted code (an export): a long paste
    -- replaces its text and arrives at once, however long
    function UI.CodeBox(parent, height, opts)
        local r = Row(parent, height, opts)
        local box = CreateFrame("Frame", nil, r, "BackdropTemplate")
        box:SetAllPoints()
        box.borderColor = T.border
        UI.Backdrop(box, T.fieldDark)
        local sf = CreateFrame("ScrollFrame", nil, box)
        sf:SetPoint("TOPLEFT", 6, -6)
        sf:SetPoint("BOTTOMRIGHT", -14, 6)
        local e = CreateFrame("EditBox", nil, sf)
        e:SetMultiLine(true)
        e:SetAutoFocus(false)
        e:SetFontObject(ChatFontNormal)
        e:SetWidth(200)
        sf:SetScrollChild(e)
        local bar = UI.ScrollBar(box, function(v) sf:SetVerticalScroll(v) end)
        bar:SetPoint("TOPRIGHT", -3, -3)
        bar:SetPoint("BOTTOMRIGHT", -3, 3)
        local function Update()
            local max = math.max(0, e:GetHeight() - sf:GetHeight())
            bar:SetRange(max, sf:GetHeight() / math.max(1, e:GetHeight()))
            bar:SetPos(sf:GetVerticalScroll())
        end
        sf:EnableMouseWheel(true)
        sf:SetScript("OnMouseWheel", function(self, d)
            local max = math.max(0, e:GetHeight() - self:GetHeight())
            self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - d * 30)))
            Update()
        end)
        -- A paste arrives one character at a time in the same frame, and the
        -- game lays out the whole text again for each one: a long paste
        -- freezes it for seconds. The scroll follows once per frame.
        -- With oneCode the characters of a frame are kept aside too. Up to
        -- CHUNK of them (typing, a short paste) the game's own insert stays;
        -- past it, it is a long paste: the box is emptied every CHUNK
        -- characters so each insert stays cheap, and the next frame puts the
        -- pasted text in at once.
        local CHUNK = 64
        local cursorY, lineHeight
        local pasted, count = {}, 0
        local settle = CreateFrame("Frame", nil, box)
        settle:Hide()
        if opts and opts.oneCode then
            e:SetScript("OnChar", function(self, c)
                count = count + 1
                pasted[count] = c
                if count % CHUNK == 0 then self:SetText("") end
                settle:Show()
            end)
        end
        settle:SetScript("OnUpdate", function(self)
            self:Hide()
            if count >= CHUNK then
                local text = table.concat(pasted, "", 1, count)
                count = 0
                e:SetText(text)
                e:SetCursorPosition(0)
                sf:SetVerticalScroll(0)
                cursorY = nil
            end
            count = 0
            if cursorY then
                local top, view = sf:GetVerticalScroll(), sf:GetHeight()
                if cursorY < top then sf:SetVerticalScroll(cursorY)
                elseif cursorY + lineHeight > top + view then sf:SetVerticalScroll(cursorY + lineHeight - view) end
                cursorY = nil
            end
            Update()
        end)
        e:SetScript("OnCursorChanged", function(_, _, y, _, h)
            cursorY, lineHeight = -y, h
            settle:Show()
        end)
        e:SetScript("OnTextChanged", function() settle:Show() end)
        e:SetScript("OnEscapePressed", e.ClearFocus)
        e:HookScript("OnEditFocusGained", function() Hover(box, true) end)
        e:HookScript("OnEditFocusLost", function() Hover(box, false) end)
        box:EnableMouse(true)
        box:SetScript("OnMouseDown", function() e:SetFocus() end)
        r.OnWidth = function(w) e:SetWidth(w - 20) end
        r.edit = e
        return r
    end

    ---------------------------------------------------------------------------
    -- Help text: grey, wraps to the row width. row:SetText(text) changes it.
    ---------------------------------------------------------------------------
    function UI.Note(parent, text, opts)
        local r = Row(parent, 14, opts)
        r.text = UI.Text(r, text, T.labelFont, T.muted)
        r.text:SetPoint("TOPLEFT")
        r.text:SetWordWrap(true)
        r.OnWidth = function(w)
            r.text:SetWidth(w)
            r:SetHeight(math.max(12, r.text:GetStringHeight() + 2))
        end
        r.SetText = function(_, t)
            r.text:SetText(t)
            r.OnWidth(r:GetWidth())
        end
        return r
    end

    ---------------------------------------------------------------------------
    -- Dividers inside a card. Separator: a thin line between groups of rows.
    -- Heading: a small grey title with the line after it, a little more
    -- space above. A card hides a divider that would sit alone: a heading
    -- with no visible row under it (before the next divider), a separator
    -- also with none above it.
    -- opts.accent = true: the line takes the brand color (as faint as the
    -- line under a card title)
    ---------------------------------------------------------------------------
    local function DividerLine(r, accent)
        local line = r:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        if accent then line:SetColorTexture(A[1], A[2], A[3], 0.3)
        else line:SetColorTexture(unpack(T.cardBorder)) end
        return line
    end

    function UI.Separator(parent, opts)
        local r = Row(parent, 9, opts)
        r.divider = "line"
        r.line = DividerLine(r, opts and opts.accent)
        r.line:SetPoint("LEFT", 0, 0)
        r.line:SetPoint("RIGHT", 0, 0)
        return r
    end

    function UI.Heading(parent, text, opts)
        local r = Row(parent, 14, opts)
        r.divider = "heading"
        r.spaceAbove = 6
        r.text = UI.Text(r, text, T.labelFont, T.muted)
        r.text:SetPoint("LEFT")
        r.text:SetWordWrap(false)
        r.line = DividerLine(r, opts and opts.accent)
        r.line:SetPoint("LEFT", r.text, "RIGHT", 8, 0)
        r.line:SetPoint("RIGHT")
        return r
    end
end
