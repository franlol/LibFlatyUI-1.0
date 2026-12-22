-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Texts, registration and basics of an instance
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end
local I = lib.internal
local FLAT = I.FLAT

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent

    -- Texts the library shows on its own; replace them to translate
    UI.strings = {
        confirm = "Click again to confirm",
        search = "Search...",
        accept = "Accept",
        cancel = "Cancel",
        reset = "Reset",
        undo = "Undo this change",
        none = "None",
        pressKey = "Press a key",
        notBound = "Not bound",
        -- profile cards (UI.ProfileCards, UI.ShareCard)
        thisCharacter = "This character",
        thisCharacterSub = "Each character uses one profile. Several characters can share it.",
        profileInUse = "Profile in use",
        newProfile = "New profile",
        newProfileTip = "Type a name and press Enter: a new profile with the default settings.",
        copyAndReset = "Copy and reset",
        copyFrom = "Copy from",
        copy = "Copy",
        replaceAsk = "This replaces every setting of the profile in use. Continue?",
        resetProfile = "Reset this profile",
        deleteProfile = "Delete profile",
        delete = "Delete",
        deleteAsk = "Delete the profile \"%s\"?",
        share = "Share",
        shareSub = "Export this profile as text, or paste one to import it.",
        export = "Export",
        import = "Import",
        copied = "Copied to the box: press Ctrl+C.",
        imported = "Profile imported.",
        notProfile = "This is not a %s profile.",
        damaged = "The text is damaged.",
        profilePerSpec = "Profile per spec",
        primarySpec = "Primary spec",
        secondarySpec = "Secondary spec",
        -- addon card and minimap button (UI.AddonCard, UI.MinimapButton)
        addon = "Addon",
        minimapButton = "Minimap button",
        language = "Language",
        click = "Click",
        rightClick = "Right click",
        openOptions = "Open the options",
    }
    local ENGLISH = {}
    for k, v in pairs(UI.strings) do ENGLISH[k] = v end
    -- an addon's own UI.strings may lack the newer keys: English then
    local function S(key) return UI.strings[key] or ENGLISH[key] end

    -- Every text the library shows goes through L: L["Cancel"] -> the
    -- translation (an addon's locale table, falling back to the English key)
    function UI.Translate(L)
        UI.strings = setmetatable({}, { __index = function(_, key)
            local en = ENGLISH[key]
            return en and L[en]
        end })
    end

    -- Controls read their values when they show, and on UI.RefreshAll()
    -- while shown. A hidden control (a hidden card, a closed page) never
    -- reads, so its getters only run when what they read exists.
    -- a row's tooltip also shows over its controls
    local function PassHover(f)
        for _, c in ipairs({ f:GetChildren() }) do
            c:SetPropagateMouseMotion(true)
            PassHover(c)
        end
    end

    local function Changed()
        if UI.OnChange then UI.OnChange() end
    end

    -- opts.own: a setting that can come from a level above (see Row). The
    -- label takes the accent while the value is set here, with a small
    -- button after it that goes back to the inherited one.
    local function PaintOwn(r)
        local on = r.own.is() and true or false
        r.label:SetTextColor(unpack(on and A or T.text, 1, 3))
        if on and not r.undo then
            r.undo = UI.IconButton(r, "close", 12, function()
                r.own.clear()
                if r.Refresh then r.Refresh(r) end
                Changed()
            end, { tip = S("undo") })
            r.undo:SetFrameLevel(r:GetFrameLevel() + 10)
        end
        local from = not on and r.own.from and r.own.from()
        if from and not r.from then r.from = UI.Text(r, "", T.labelFont, T.dim) end
        if r.from then
            r.from:SetText(from or "")
            r.from:SetPoint("LEFT", r.label, "LEFT", r.label:GetStringWidth() + 6, 0)
        end
        if r.undo then
            r.undo:SetPoint("LEFT", r.label, "LEFT", r.label:GetStringWidth() + 6, 0)
            r.undo:SetShown(on)
        end
    end

    local function Register(w)
        table.insert(UI.widgets, w)
        if w.own and w.label then
            local refresh = w.Refresh
            w.Refresh = function(...)
                if refresh then refresh(...) end
                PaintOwn(w)
            end
        end
        if w.hasTip then PassHover(w) end
        w:HookScript("OnShow", function(self)
            if self.Refresh then self.Refresh(self) end
        end)
        return w
    end

    ---------------------------------------------------------------------------
    -- Basics
    ---------------------------------------------------------------------------
    function UI.Backdrop(f, bg, border)
        f:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
        f:SetBackdropColor(unpack(bg or T.field))
        f:SetBackdropBorderColor(unpack(border or T.border))
    end

    -- Font string. fontObject: a font object name (theme label font by default)
    function UI.Text(parent, text, fontObject, color)
        local fs = parent:CreateFontString(nil, "OVERLAY", fontObject or T.labelFont)
        fs:SetJustifyH("LEFT")
        fs:SetText(text or "")
        if color then fs:SetTextColor(unpack(color)) end
        return fs
    end

    -- Tooltip with a title and an optional wrapped description
    function UI.Tip(f, title, text)
        if not title and not text then return end
        f:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(title or "", 1, 1, 1)
            if text then GameTooltip:AddLine(text, T.muted[1], T.muted[2], T.muted[3], true) end
            GameTooltip:Show()
        end)
        f:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end

    local function Hover(f, on)
        if on then f:SetBackdropBorderColor(A[1], A[2], A[3], 1)
        else f:SetBackdropBorderColor(unpack(f.borderColor or T.border)) end
    end

    -- Base frame of every control.
    -- opts.own = { is = fn, clear = fn }: for a value that can be inherited
    -- (a default and what changes it). is() -> true: set here, so the label
    -- takes the accent and an x after it runs clear(). from() -> text (or
    -- nil): where an inherited value comes from, grey after the label.
    local function Row(parent, height, opts)
        local r = CreateFrame("Frame", nil, parent)
        r:SetSize(200, height)
        opts = opts or {}
        r.showIf, r.enableIf, r.sub, r.own = opts.showIf, opts.enableIf, opts.sub, opts.own
        if opts.tip then
            r:EnableMouse(true)
            r:SetMouseClickEnabled(false)
            UI.Tip(r, opts.label, opts.tip)
            r.hasTip = true
        end
        return r
    end
    UI.Row = Row

    -- A row with its label above the control. height: the control's.
    -- Returns the row and the y of the control (under the label).
    local LABEL_H = 16
    local function LabeledRow(parent, label, height, opts)
        local top = label and LABEL_H or 0
        local r = Row(parent, top + height, opts)
        if label then
            r.label = UI.Text(r, label)
            r.label:SetPoint("TOPLEFT")
        end
        return r, -top
    end

    -- Grey and unclickable, without changing the layout
    function UI.SetEnabled(w, on)
        w:SetAlpha(on and 1 or 0.35)
        if not w.blocker then
            if on then return end
            w.blocker = CreateFrame("Frame", nil, w)
            w.blocker:SetAllPoints()
            w.blocker:EnableMouse(true)
            -- a greyed row still says what it is for
            w.blocker:SetPropagateMouseMotion(true)
        end
        w.blocker:SetFrameLevel(w:GetFrameLevel() + 30)
        w.blocker:SetShown(not on)
    end

    P.S = S
    P.PassHover = PassHover
    P.Register = Register
    P.Changed = Changed
    P.Hover = Hover
    P.Row = Row
    P.LabeledRow = LabeledRow
end
