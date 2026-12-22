-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Card, page, split, tabs
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end
local I = lib.internal
local Animate = I.Animate
local NewChevron = I.NewChevron

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent
    local Register = P.Register
    local PassHover = P.PassHover
    local shared = P   -- P.hoverCard: the card the mouse is in

    ---------------------------------------------------------------------------
    -- Card: box with a brand-color title and a line under it; its rows are
    -- stacked top to bottom. card:Add(row), card:Layout(width)
    --   opts.fold = true  the title bar folds the card down to its title:
    --                     the height slides, a chevron on the right turns,
    --                     and a folded card shows a grey summary after its
    --                     title (opts.summary() or the subtitle)
    --   opts.store, opts.key  where the folded state is kept (store[key] =
    --                     true while folded; pass a saved table to keep it
    --                     after /reload; key defaults to the title)
    --   opts.folded = true    starts folded (until store says otherwise)
    --   opts.hover        any value: UI.OnHover(value) runs when the mouse
    --                     comes into the card, UI.OnHover(nil) when it
    --                     leaves it (moving between its rows changes
    --                     nothing). For a preview that points at what the
    --                     card changes.
    ---------------------------------------------------------------------------
    local FOLD_TIME = 0.15

    function UI.Card(parent, title, subtitle, opts)
        opts = opts or {}
        local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        UI.Backdrop(card, T.card, T.cardBorder)
        card.rows = {}
        local P = T.pad
        card.title = UI.Text(card, title, T.titleFont, A)
        card.title:SetPoint("TOPLEFT", P, -P)
        card.line = card:CreateTexture(nil, "ARTWORK")
        card.line:SetHeight(1)
        card.line:SetColorTexture(A[1], A[2], A[3], 0.3)
        if subtitle then
            card.subtitle = UI.Text(card, subtitle, T.labelFont, T.muted)
            card.subtitle:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
            card.subtitle:SetWordWrap(true)
        end

        -- the card's hover: its rows and controls pass the mouse on to it
        local function Hover(on)
            if on and shared.hoverCard ~= card then
                shared.hoverCard = card
                if UI.OnHover then UI.OnHover(opts.hover) end
            elseif not on and shared.hoverCard == card then
                shared.hoverCard = nil
                if UI.OnHover then UI.OnHover(nil) end
            end
        end
        local function PassOn(w)
            if opts.hover == nil then return end
            w:SetPropagateMouseMotion(true)
            PassHover(w)
        end
        if opts.hover ~= nil then
            card:EnableMouse(true)
            card:SetMouseClickEnabled(false)
            card:SetScript("OnEnter", function() Hover(true) end)
            -- into one of its rows is not out of the card
            card:SetScript("OnLeave", function(self) if not self:IsMouseOver() then Hover(false) end end)
            card:HookScript("OnHide", function() Hover(false) end)
        end

        function card:Add(w)
            w:SetParent(self)
            table.insert(self.rows, w)
            PassOn(w)
            return w
        end

        -- Icon buttons on the right of the title, right to left (on a
        -- folding card, before the chevron; they stay while folded).
        -- Same arguments as UI.IconButton, size 16.
        function card:AddHeaderButton(icon, onClick, bopts)
            local b = UI.IconButton(self, icon, 16, onClick, bopts)
            b:SetFrameLevel(self:GetFrameLevel() + 6)
            if self.lastHeaderButton then
                b:SetPoint("RIGHT", self.lastHeaderButton, "LEFT", -4, 0)
            elseif self.chev then
                b:SetPoint("RIGHT", self.chev, "LEFT", -8, 0)
            else
                b:SetPoint("RIGHT", self, "TOPRIGHT", -P, -P - 7)
            end
            self.lastHeaderButton = b
            if self.summary then
                self.summary:SetPoint("RIGHT", b, "LEFT", -10, 0)
            end
            return b
        end

        -- rows and line under the title; returns the full height. A row is
        -- sized (OnWidth) and placed only when its width or place changes:
        -- a page lays out on every refresh, and while a card folds on
        -- every frame.
        local subW, subH
        local function LayoutContent(self, width)
            self:SetWidth(width)
            local inner = width - 2 * P
            local top = P + 16
            if self.subtitle then
                if subW ~= inner then
                    subW = inner
                    self.subtitle:SetWidth(inner)
                    subH = self.subtitle:GetStringHeight()
                end
                top = top + subH + 4
            end
            if self.lineTop ~= top then
                self.lineTop = top
                self.line:ClearAllPoints()
                self.line:SetPoint("TOPLEFT", P, -(top + 2))
                self.line:SetPoint("TOPRIGHT", -P, -(top + 2))
            end
            local y = -(top + 10)
            local first = true
            local rows, vis = self.rows, {}
            for i, w in ipairs(rows) do vis[i] = (not w.showIf or w.showIf()) and true or false end
            -- no divider alone: a heading needs a visible row under it, a
            -- separator also one above it
            local above = false
            for i, w in ipairs(rows) do
                if w.divider then
                    if vis[i] then
                        local below = false
                        for k = i + 1, #rows do
                            if rows[k].divider then break end
                            if vis[k] then below = true break end
                        end
                        vis[i] = below and (w.divider == "heading" or above)
                    end
                elseif vis[i] then
                    above = true
                end
            end
            for i, w in ipairs(rows) do
                local visible = vis[i]
                w:SetShown(visible)
                if visible then
                    if w.enableIf then UI.SetEnabled(w, w.enableIf() and true or false) end
                    if w.laidW ~= inner then
                        w.laidW = inner
                        w:SetWidth(inner)
                        if w.OnWidth then w.OnWidth(inner) end
                    end
                    -- a sub-option sits close under the row it depends on
                    -- (not under the title, when that row is hidden)
                    if w.sub and not first then y = y + T.gap - T.subGap end
                    if w.spaceAbove and not first then y = y - w.spaceAbove end
                    first = false
                    if w.laidY ~= y then
                        w.laidY = y
                        w:ClearAllPoints()
                        w:SetPoint("TOPLEFT", P, y)
                    end
                    y = y - w:GetHeight() - T.gap
                end
            end
            return -y - T.gap + P
        end

        if not opts.fold then
            function card:Layout(width)
                self:SetHeight(LayoutContent(self, width))
            end
            return card
        end

        -- folding card
        local store = opts.store or {}
        local key = opts.key or title
        local function Folded()
            local v = store[key]
            if v == nil then return opts.folded and true or false end
            return v
        end
        local FOLDED_H = P * 2 + 14
        card:SetClipsChildren(true)   -- content slides under the edge
        local chev = NewChevron(card, A)
        chev:SetPoint("RIGHT", card, "TOPRIGHT", -P - 2, -P - 7)
        card.chev = chev
        card.summary = UI.Text(card, "", T.labelFont, T.muted)
        card.summary:SetPoint("LEFT", card.title, "RIGHT", 10, 0)
        card.summary:SetPoint("RIGHT", chev, "LEFT", -10, 0)
        card.summary:SetWordWrap(false)

        -- the title bar is the button; on hover the title and chevron brighten
        local bar = CreateFrame("Button", nil, card)
        bar:SetPoint("TOPLEFT", 1, -1)
        bar:SetPoint("TOPRIGHT", -1, -1)
        bar:SetHeight(P + 18)
        bar:SetFrameLevel(card:GetFrameLevel() + 5)
        local function Paint(k)
            local r, g, b = A[1] + (1 - A[1]) * k, A[2] + (1 - A[2]) * k, A[3] + (1 - A[3]) * k
            card.title:SetTextColor(r, g, b)
            chev:SetColor(r, g, b)
        end
        bar:SetScript("OnEnter", function() Paint(0.45) end)
        bar:SetScript("OnLeave", function() Paint(0) end)

        -- every frame of the slide: its page places the cards under it too
        local function Relayout()
            if card.page then card.page:Layout() else card:Layout(card:GetWidth()) end
        end
        local function Slide(t)
            if t == 1 then card.animFrom = nil end
            Relayout()
        end
        bar:SetScript("OnClick", function()
            card.animFrom = card:GetHeight()
            store[key] = not Folded()
            Animate(card, 1, FOLD_TIME, Slide, 0)
            Relayout()
        end)

        function card:Layout(width)
            local folded = Folded()
            local moving = self.animFrom ~= nil
            chev:SetOpen(not folded, true)
            self.summary:SetText(folded and ((opts.summary and opts.summary()) or subtitle or "") or "")
            -- while sliding the content stays (clipped); hidden once folded
            local content = not folded or moving
            if self.subtitle then self.subtitle:SetShown(content) end
            self.line:SetShown(content)
            local target
            if content then
                local full = LayoutContent(self, width)
                target = folded and FOLDED_H or full
            else
                self:SetWidth(width)
                for _, w in ipairs(self.rows) do w:Hide() end
                target = FOLDED_H
            end
            if moving then
                local t = self.animValue
                t = 1 - (1 - t) * (1 - t)   -- ease out
                self:SetHeight(self.animFrom + (target - self.animFrom) * t)
            else
                self:SetHeight(target)
            end
        end
        return card
    end

    ---------------------------------------------------------------------------
    -- Page: vertical scroll area with columns of cards.
    -- page:Add(column, card), page:Layout(). A card with card.showIf hides.
    -- The cards take the whole width; only while the page scrolls they make
    -- room on the right for the scroll bar.
    -- page:AddSection(label) starts a section: a title (or, with no label,
    -- just a line) across every column; the cards added after it go below,
    -- the columns starting level again. A section with no visible card
    -- hides its title. page:AddSection(label, { accent = true }): the line
    -- takes the brand color.
    ---------------------------------------------------------------------------
    local function BarRoom() return 1 + 8 + T.pad end   -- edge, scroll bar, space to the cards
    local SECTION_SPACE = 8   -- extra space above a section title (not at the top)

    function UI.Page(parent, columns)
        local page = CreateFrame("Frame", nil, parent)
        page:SetAllPoints()
        local sf = CreateFrame("ScrollFrame", nil, page)
        sf:SetPoint("TOPLEFT")
        sf:SetPoint("BOTTOMRIGHT")
        local content = CreateFrame("Frame", nil, sf)
        content:SetSize(10, 10)
        sf:SetScrollChild(content)
        page.content = content
        local nCols = columns or 2
        local function NewBand(head)
            local band = { head = head, cols = {}, cards = {} }   -- cards: in the order added
            for i = 1, nCols do band.cols[i] = {} end
            return band
        end
        page.bands = { NewBand(nil) }
        page.cols = page.bands[1].cols   -- columns of the current section

        local bar = UI.ScrollBar(page, function(v) sf:SetVerticalScroll(v) end)
        bar:SetPoint("TOPRIGHT", -1, 0)
        bar:SetPoint("BOTTOMRIGHT", -1, 0)
        local function UpdateBar()
            local h, view = content:GetHeight(), sf:GetHeight()
            local max = math.max(0, h - view)
            if sf:GetVerticalScroll() > max then sf:SetVerticalScroll(max) end
            bar:SetRange(max, h > 0 and view / h or 1)
            bar:SetPos(sf:GetVerticalScroll())
        end
        sf:EnableMouseWheel(true)
        sf:SetScript("OnMouseWheel", function(self, d)
            local max = math.max(0, content:GetHeight() - self:GetHeight())
            self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - d * 40)))
            bar:SetPos(self:GetVerticalScroll())
        end)

        -- span: how many columns the card takes, from col to the right
        -- (default 1)
        function page:Add(col, card, span)
            card:SetParent(self.content)
            card.page = self   -- a folding card lays out its page while it slides
            card.col = col
            card.span = math.max(1, math.min(span or 1, nCols - col + 1))
            table.insert(self.cols[col], card)
            table.insert(self.bands[#self.bands].cards, card)
            return card
        end

        function page:AddSection(label, sopts)
            local head = CreateFrame("Frame", nil, content)
            head:SetHeight(label and 16 or 1)
            head.line = head:CreateTexture(nil, "ARTWORK")
            head.line:SetHeight(1)
            if sopts and sopts.accent then head.line:SetColorTexture(A[1], A[2], A[3], 0.3)
            else head.line:SetColorTexture(1, 1, 1, 0.12) end
            head.line:SetPoint("RIGHT")
            if label then
                head.text = UI.Text(head, label, T.titleFont, T.textSoft)
                head.text:SetPoint("LEFT")
                head.text:SetWordWrap(false)
                head.line:SetPoint("LEFT", head.text, "RIGHT", 10, 0)
            else
                head.line:SetPoint("LEFT")
            end
            local band = NewBand(head)
            table.insert(self.bands, band)
            self.cols = band.cols
            return head
        end

        -- lays the cards out in a width; returns the height they take
        local function Place(self, w)
            content:SetWidth(w)
            local gap = T.cardGap
            local cw = math.floor((w - (nCols - 1) * gap) / nCols)
            local y = 0
            for _, band in ipairs(self.bands) do
                local vis, any = {}, false
                for _, card in ipairs(band.cards) do
                    vis[card] = (not card.showIf or card.showIf()) and true or false
                    if vis[card] then any = true end
                end
                if band.head then
                    band.head:SetShown(any)
                    if any then
                        if y < 0 then y = y - SECTION_SPACE end
                        band.head:ClearAllPoints()
                        band.head:SetPoint("TOPLEFT", 0, y)
                        band.head:SetWidth(w)
                        y = y - band.head:GetHeight() - T.gap
                    end
                end
                -- in the order added: each card goes under the lowest of the
                -- columns it takes; a wide card levels them below it
                local cy = {}
                for i = 1, nCols do cy[i] = y end
                for _, card in ipairs(band.cards) do
                    card:SetShown(vis[card])
                    if vis[card] then
                        local first, last = card.col, card.col + card.span - 1
                        local top = cy[first]
                        for i = first + 1, last do top = math.min(top, cy[i]) end
                        card:Layout(cw * card.span + gap * (card.span - 1))
                        card:ClearAllPoints()
                        card:SetPoint("TOPLEFT", (first - 1) * (cw + gap), top)
                        local below = top - card:GetHeight() - gap
                        for i = first, last do cy[i] = below end
                    end
                end
                local low = y
                for i = 1, nCols do low = math.min(low, cy[i]) end
                y = low
            end
            -- the last card has no gap under it
            return math.max(0, -y - gap)
        end

        -- Hides the cards and rows whose showIf is now false. A refresh does
        -- this before the controls read their values: a hidden one never reads.
        function page:HideGone()
            for _, band in ipairs(self.bands) do
                for _, card in ipairs(band.cards) do
                    if card.showIf and not card.showIf() then
                        card:Hide()
                    else
                        for _, w in ipairs(card.rows or {}) do
                            if w.showIf and not w.showIf() then w:Hide() end
                        end
                    end
                end
            end
        end

        local busy, scrolls = false, false
        function page:Layout()
            local w, view = page:GetWidth(), page:GetHeight()
            if w <= 0 or busy then return end
            busy = true
            -- as wide as last time (with or without room for the bar); again
            -- only when that changes whether it scrolls
            local h = Place(self, scrolls and w - BarRoom() or w)
            if (h > view) ~= scrolls then
                scrolls = h > view
                h = Place(self, scrolls and w - BarRoom() or w)
            end
            sf:SetPoint("BOTTOMRIGHT", scrolls and -BarRoom() or 0, 0)
            -- scrolled to the end, a little space under the last card
            content:SetHeight(scrolls and h + T.pad + 4 or h)
            busy = false
            UpdateBar()
        end
        page:SetScript("OnSizeChanged", function() page:Layout() end)
        table.insert(UI.pages, page)
        return page
    end

    ---------------------------------------------------------------------------
    -- Split: two one-column pages side by side, a fixed-width one on the left
    -- (usually a list to pick from) and the rest on the right, with the same
    -- gap as between cards. columns: of the right page (default 1).
    -- Returns leftPage, rightPage.
    ---------------------------------------------------------------------------
    function UI.Split(parent, leftWidth, columns)
        local left = CreateFrame("Frame", nil, parent)
        left:SetPoint("TOPLEFT")
        left:SetPoint("BOTTOMLEFT")
        left:SetWidth(leftWidth)
        local right = CreateFrame("Frame", nil, parent)
        right:SetPoint("TOPLEFT", left, "TOPRIGHT", T.cardGap, 0)
        right:SetPoint("BOTTOMRIGHT")
        return UI.Page(left, 1), UI.Page(right, columns or 1)
    end

    ---------------------------------------------------------------------------
    -- Tabs: a row of text tabs with a brand-color underline.
    -- list = { { key, label, dot = fn }, ... }; onSelect(key). tabs:Select(key)
    -- dot() -> true shows a small accent dot after the label (something new
    -- to see there); it updates on every refresh.
    ---------------------------------------------------------------------------
    function UI.Tabs(parent, list, onSelect)
        local bar = CreateFrame("Frame", nil, parent)
        bar:SetHeight(26)
        bar.buttons = {}
        local x, dots = 0, false
        for _, t in ipairs(list) do
            local key = t[1]
            local b = CreateFrame("Button", nil, bar)
            b.text = UI.Text(b, t[2], T.titleFont, T.muted)
            b.text:SetPoint("CENTER")
            local w = b.text:GetStringWidth() + 22
            if t.dot then
                -- room for the dot; the label moves left to keep it centered
                w = w + 8
                b.text:SetPoint("CENTER", -4, 0)
                b.dot = b:CreateTexture(nil, "OVERLAY")
                b.dot:SetSize(5, 5)
                b.dot:SetPoint("LEFT", b.text, "RIGHT", 4, 3)
                b.dot:SetColorTexture(A[1], A[2], A[3], 1)
                b.dotFn = t.dot
                dots = true
            end
            b:SetSize(w, 26)
            b:SetPoint("TOPLEFT", x, 0)
            x = x + w
            b.line = b:CreateTexture(nil, "OVERLAY")
            b.line:SetPoint("BOTTOMLEFT", 5, 0)
            b.line:SetPoint("BOTTOMRIGHT", -5, 0)
            b.line:SetHeight(2)
            b.line:SetColorTexture(A[1], A[2], A[3], 1)
            b:SetScript("OnEnter", function(self) if bar.current ~= key then self.text:SetTextColor(unpack(T.text)) end end)
            b:SetScript("OnLeave", function(self) if bar.current ~= key then self.text:SetTextColor(unpack(T.muted)) end end)
            b:SetScript("OnClick", function() bar:Select(key) end)
            bar.buttons[key] = b
        end
        function bar.Refresh()
            for _, b in pairs(bar.buttons) do
                if b.dot then b.dot:SetShown(b.dotFn() and true or false) end
            end
        end
        if dots then
            Register(bar)
            bar.Refresh()
        end
        local sep = bar:CreateTexture(nil, "ARTWORK")
        sep:SetPoint("BOTTOMLEFT")
        sep:SetPoint("BOTTOMRIGHT")
        sep:SetHeight(1)
        sep:SetColorTexture(1, 1, 1, 0.07)
        function bar:Select(key)
            self.current = key
            for k, b in pairs(self.buttons) do
                b.line:SetShown(k == key)
                b.text:SetTextColor(unpack(k == key and T.text or T.muted))
            end
            if onSelect then onSelect(key) end
            self.Refresh()
        end
        return bar
    end
end
