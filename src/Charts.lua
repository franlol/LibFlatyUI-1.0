-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Charts
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end

lib.parts[#lib.parts + 1] = function(UI, P)
    local T = UI.theme
    local A = UI.theme.accent
    local Hover = P.Hover
    local Register = P.Register
    local Row = P.Row

    ---------------------------------------------------------------------------
    -- Charts: values over time (prices, totals), drawn with plain lines and
    -- textures. A chart shows a data table:
    --   data.series = { { pts = { x1, y1, x2, y2, ... } (x growing),
    --                     color = { r, g, b }   (default white),
    --                     width                 line width (default 2),
    --                     gap = n               points further apart in x
    --                                           are not joined (a pause),
    --                     fill = alpha          area between the line and base,
    --                     down = { r, g, b }    color of the parts under base
    --                                           (a total that can go negative)
    --                   }, ... }               the first series is the one
    --                                           the hover follows
    --   data.lines  = { { y, color, dash = true, width (default 1),
    --                     below = alpha (a band of its color under it) }, ... }
    --                                           level lines (a limit, zero)
    --   data.marks  = { { x, y, color }, ... }  dots (events: a purchase)
    --   data.base   = y of fill and down (default 0)
    --   data.x0, x1, y0, y1                     the range (default: fits all)
    -- Many points are thinned to two per 2 px (the lowest and the highest),
    -- so dips and peaks stay.
    ---------------------------------------------------------------------------
    local function NewPlot(f)
        local p = { f = f, lines = {}, texs = {}, nl = 0, nt = 0 }
        function p:Line(x1, y1, x2, y2, w, c, a, layer)
            self.nl = self.nl + 1
            local l = self.lines[self.nl]
            if not l then
                l = f:CreateLine(nil, "ARTWORK")
                self.lines[self.nl] = l
            end
            l:SetDrawLayer(layer or "ARTWORK")
            l:SetStartPoint("BOTTOMLEFT", f, x1, y1)
            l:SetEndPoint("BOTTOMLEFT", f, x2, y2)
            l:SetThickness(w)
            l:SetColorTexture(c[1], c[2], c[3], a or 1)
            l:Show()
        end
        function p:Rect(x, y, w, h, c, a, layer, sub)
            if w <= 0 or h <= 0 then return end
            self.nt = self.nt + 1
            local t = self.texs[self.nt]
            if not t then
                t = f:CreateTexture(nil, "BORDER")
                self.texs[self.nt] = t
            end
            t:SetDrawLayer(layer or "BORDER", sub or 0)
            t:ClearAllPoints()
            t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, y)
            t:SetSize(w, h)
            t:SetColorTexture(c[1], c[2], c[3], a or 1)
            t:Show()
        end
        function p:Begin() self.nl, self.nt = 0, 0 end
        function p:End()
            for i = self.nl + 1, #self.lines do self.lines[i]:Hide() end
            for i = self.nt + 1, #self.texs do self.texs[i]:Hide() end
        end
        return p
    end

    -- The range of everything in data (with a little room above and below)
    local function ChartRange(data)
        local x0, x1, y0, y1 = data.x0, data.x1, data.y0, data.y1
        local lx0, lx1, ly0, ly1
        local function Take(x, y)
            if x then
                lx0 = (lx0 == nil or x < lx0) and x or lx0
                lx1 = (lx1 == nil or x > lx1) and x or lx1
            end
            if y then
                ly0 = (ly0 == nil or y < ly0) and y or ly0
                ly1 = (ly1 == nil or y > ly1) and y or ly1
            end
        end
        for _, s in ipairs(data.series or {}) do
            local pts = s.pts or {}
            for i = 1, #pts - 1, 2 do Take(pts[i], pts[i + 1]) end
            if s.fill or s.down then Take(nil, data.base or 0) end
        end
        for _, l in ipairs(data.lines or {}) do Take(nil, l[1]) end
        for _, m in ipairs(data.marks or {}) do Take(m[1], m[2]) end
        if not lx0 or not ly0 then return nil end
        x0, x1 = x0 or lx0, x1 or lx1
        if x1 <= x0 then x1 = x0 + 1 end
        if not (y0 and y1) then
            local pad = (ly1 - ly0) * 0.08
            if pad == 0 then pad = math.abs(ly1) * 0.1 + 1 end
            y0, y1 = y0 or ly0 - pad, y1 or ly1 + pad
        end
        if y1 <= y0 then y1 = y0 + 1 end
        return x0, x1, y0, y1
    end

    -- Round steps for the value labels: about n of them between lo and hi
    local function NiceTicks(lo, hi, n)
        local span = hi - lo
        if span <= 0 then return {} end
        local step = 10 ^ math.floor(math.log(span / n) / math.log(10))
        for _, m in ipairs({ 1, 2, 2.5, 5, 10 }) do
            if span / (step * m) <= n then step = step * m break end
        end
        local out, v = {}, math.ceil(lo / step) * step
        while v <= hi + step * 1e-6 and #out < 12 do
            out[#out + 1] = v
            v = v + step
        end
        return out
    end

    -- Draws data in a w x h area of plot p (origin bottom left). Returns the
    -- x and y mappings, for the hover.
    local DOT = 6
    local function DrawChart(p, data, w, h, ox, oy)
        ox, oy = ox or 0, oy or 0
        local x0, x1, y0, y1 = ChartRange(data)
        if not x0 then return nil end
        local function X(x) return ox + (x - x0) / (x1 - x0) * w end
        local function Y(y) return oy + (y - y0) / (y1 - y0) * h end
        local base = data.base or 0
        local baseY = math.max(oy, math.min(oy + h, Y(base)))

        -- level lines (and their bands) under the series
        for _, l in ipairs(data.lines or {}) do
            local c, y = l.color or l[2] or T.muted, Y(l[1])
            if y >= oy - 0.5 and y <= oy + h + 0.5 then
                if l.below then p:Rect(ox, oy, w, y - oy, c, l.below, "BORDER", 1) end
                local lw = l.width or 1
                if l.dash then
                    local x = ox
                    while x < ox + w do
                        p:Rect(x, y - lw / 2, math.min(4, ox + w - x), lw, c, 1, "ARTWORK", 1)
                        x = x + 7
                    end
                else
                    p:Rect(ox, y - lw / 2, w, lw, c, 1, "ARTWORK", 1)
                end
            end
        end

        for _, s in ipairs(data.series or {}) do
            local pts, up = s.pts or {}, s.color or T.text
            local down, lw = s.down, s.width or 2
            -- thin out: per 2 px keep the lowest and the highest point, in order
            local px, py, n = {}, {}, 0
            local bucket, loX, loY, hiX, hiY
            local function Flush()
                if not bucket then return end
                local ax, ay, bx, by = loX, loY, hiX, hiY
                if ax > bx then ax, ay, bx, by = bx, by, ax, ay end
                n = n + 1
                px[n], py[n] = ax, ay
                if ax ~= bx or ay ~= by then
                    n = n + 1
                    px[n], py[n] = bx, by
                end
                bucket = nil
            end
            local lastX
            for i = 1, #pts - 1, 2 do
                local x = pts[i]
                local gx, gy = X(x), Y(pts[i + 1])
                local broken = s.gap and lastX and x - lastX > s.gap
                local b = math.floor((gx - ox) / 2)
                if broken or b ~= bucket then
                    Flush()
                    if broken then
                        n = n + 1
                        px[n], py[n] = false, false
                    end
                    bucket, loX, loY, hiX, hiY = b, gx, gy, gx, gy
                else
                    if gy < loY then loX, loY = gx, gy end
                    if gy > hiY then hiX, hiY = gx, gy end
                end
                lastX = x
            end
            Flush()
            local function Piece(xa, ya, xb, yb)
                local c = (down and (ya + yb) / 2 < baseY) and down or up
                p:Line(xa, ya, xb, yb, lw, c, 1, "OVERLAY")
                if s.fill then
                    local m = (ya + yb) / 2
                    if m >= baseY then p:Rect(xa, baseY, xb - xa, m - baseY, c, s.fill, "BORDER", 2)
                    else p:Rect(xa, m, xb - xa, baseY - m, c, s.fill, "BORDER", 2) end
                end
            end
            for i = 2, #px do
                local xa, ya, xb, yb = px[i - 1], py[i - 1], px[i], py[i]
                if xa and xb then
                    -- a part crossing base: split there, each half its color
                    if down and (ya - baseY) * (yb - baseY) < 0 then
                        local xc = xa + (xb - xa) * (baseY - ya) / (yb - ya)
                        Piece(xa, ya, xc, baseY)
                        Piece(xc, baseY, xb, yb)
                    else
                        Piece(xa, ya, xb, yb)
                    end
                end
            end
            -- a lone point (nothing to join) still shows
            for i = 1, #px do
                if px[i] and not px[i - 1] and not px[i + 1] then
                    p:Rect(px[i] - lw, py[i] - lw, lw * 2, lw * 2, up, 1, "OVERLAY")
                end
            end
        end

        for _, m in ipairs(data.marks or {}) do
            local mx, my = X(m[1]), Y(m[2])
            local c = m.color or m[3] or A
            p:Rect(mx - DOT / 2 - 1, my - DOT / 2 - 1, DOT + 2, DOT + 2, T.fieldDark, 1, "OVERLAY", 3)
            p:Rect(mx - DOT / 2, my - DOT / 2, DOT, DOT, c, 1, "OVERLAY", 4)
        end
        return X, Y, x0, x1, y0, y1
    end

    ---------------------------------------------------------------------------
    -- Chart: a row with a dark box that draws get() -> data (see above),
    -- with value labels on the right and their grid lines.
    --   opts.height             row height (default 140)
    --   opts.yFormat(v)         -> text of a value label (default the number)
    --   opts.xLabels(x0, x1)    -> { { x, text }, ... } under the box
    --   opts.tooltip(tip, x, y) the hover follows the first series: a line
    --                           at the nearest point, and the tooltip
    --                           (GameTooltip, owned and shown for you)
    --   opts.empty              text when there is nothing to draw (or a
    --                           function that returns it)
    -- For data that changes often call row.Refresh() alone.
    ---------------------------------------------------------------------------
    local CHART_LABEL_W = 46
    function UI.Chart(parent, get, opts)
        opts = opts or {}
        local xh = opts.xLabels and 14 or 0
        local r = Row(parent, opts.height or 140, opts)
        local box = CreateFrame("Frame", nil, r, "BackdropTemplate")
        box:SetPoint("TOPLEFT")
        box:SetPoint("BOTTOMRIGHT", 0, xh)
        UI.Backdrop(box, T.fieldDark, T.cardBorder)
        r.box = box
        local canvas = CreateFrame("Frame", nil, box)
        canvas:SetPoint("TOPLEFT", 1, -1)
        canvas:SetPoint("BOTTOMRIGHT", -1, 1)
        local plot = NewPlot(canvas)
        local labels, xlabels = {}, {}
        local empty = UI.Text(box, "", T.labelFont, T.muted)
        empty:SetPoint("CENTER")
        local cross = canvas:CreateTexture(nil, "OVERLAY", nil, 5)
        cross:SetColorTexture(T.muted[1], T.muted[2], T.muted[3], 0.8)
        cross:SetWidth(1)
        local dotRing = canvas:CreateTexture(nil, "OVERLAY", nil, 6)
        dotRing:SetColorTexture(unpack(T.fieldDark))
        dotRing:SetSize(DOT + 2, DOT + 2)
        local dot = canvas:CreateTexture(nil, "OVERLAY", nil, 7)
        dot:SetSize(DOT, DOT)
        cross:Hide() dotRing:Hide() dot:Hide()

        local view   -- what the last draw mapped: X, Y, the range, the points
        local function Label(list, i)
            local fs = list[i]
            if not fs then
                fs = UI.Text(r, "", T.labelFont, T.muted)
                fs:SetWordWrap(false)
                list[i] = fs
            end
            fs:Show()
            return fs
        end

        local function Draw()
            plot:Begin()
            local data = get() or {}
            local W, H = canvas:GetWidth() - CHART_LABEL_W, canvas:GetHeight()
            view = nil
            local nl, nx = 0, 0
            if W > 10 and H > 10 then
                local x0, x1, y0, y1 = ChartRange(data)
                if x0 then
                    -- grid and value labels first, then the data over them
                    for _, v in ipairs(NiceTicks(y0, y1, math.max(2, math.floor(H / 40)))) do
                        local y = 6 + (v - y0) / (y1 - y0) * (H - 12)
                        plot:Rect(0, y, W, 1, T.cardBorder, 0.6, "BACKGROUND", 2)
                        nl = nl + 1
                        local fs = Label(labels, nl)
                        fs:ClearAllPoints()
                        fs:SetPoint("LEFT", canvas, "BOTTOMLEFT", W + 6, y)
                        fs:SetWidth(CHART_LABEL_W - 8)
                        fs:SetText(opts.yFormat and opts.yFormat(v) or tostring(v))
                    end
                    local X, Y = DrawChart(plot, data, W - 4, H - 12, 2, 6)
                    view = { X = X, Y = Y, base = data.base or 0, s = data.series and data.series[1], W = W }
                    if opts.xLabels then
                        for _, xl in ipairs(opts.xLabels(x0, x1) or {}) do
                            nx = nx + 1
                            local fs = Label(xlabels, nx)
                            fs:ClearAllPoints()
                            local px = X(xl[1])
                            if px < 20 then
                                fs:SetJustifyH("LEFT")
                                fs:SetPoint("TOPLEFT", box, "BOTTOMLEFT", px, -2)
                            elseif px > W - 20 then
                                fs:SetJustifyH("RIGHT")
                                fs:SetPoint("TOPRIGHT", box, "BOTTOMLEFT", px + 1, -2)
                            else
                                fs:SetJustifyH("CENTER")
                                fs:SetPoint("TOP", box, "BOTTOMLEFT", px + 1, -2)
                            end
                            fs:SetText(xl[2])
                        end
                    end
                end
            end
            for i = nl + 1, #labels do labels[i]:Hide() end
            for i = nx + 1, #xlabels do xlabels[i]:Hide() end
            plot:End()
            local text = opts.empty
            if type(text) == "function" then text = text() end
            empty:SetText(view and "" or (text or ""))
        end

        -- the nearest point of the first series under the cursor
        local function Hover()
            local s = view and view.s
            local pts = s and s.pts
            if not (pts and #pts >= 2) then return end
            local scale = canvas:GetEffectiveScale()
            local cx = GetCursorPosition() / scale - canvas:GetLeft()
            if cx < 0 or cx > view.W then
                cross:Hide() dotRing:Hide() dot:Hide()
                GameTooltip:Hide()
                return
            end
            -- x grows along pts: the nearest point by halving
            local lo, hi = 1, math.floor(#pts / 2)
            while hi - lo > 1 do
                local mid = math.floor((lo + hi) / 2)
                if view.X(pts[mid * 2 - 1]) < cx then lo = mid else hi = mid end
            end
            local a, b = lo * 2 - 1, hi * 2 - 1
            local best = math.abs(view.X(pts[a]) - cx) <= math.abs(view.X(pts[b]) - cx) and a or b
            local x, y = pts[best], pts[best + 1]
            if r.hoverX == x and GameTooltip:IsOwned(canvas) then return end
            r.hoverX = x
            local px, py = view.X(x), view.Y(y)
            cross:ClearAllPoints()
            cross:SetPoint("TOP", canvas, "TOPLEFT", px, 0)
            cross:SetPoint("BOTTOM", canvas, "BOTTOMLEFT", px, 0)
            cross:Show()
            local c = s.color or T.text
            if s.down and y < view.base then c = s.down end
            dot:SetColorTexture(c[1], c[2], c[3], 1)
            dot:ClearAllPoints()
            dot:SetPoint("CENTER", canvas, "BOTTOMLEFT", px, py)
            dotRing:ClearAllPoints()
            dotRing:SetPoint("CENTER", dot)
            dot:Show() dotRing:Show()
            if opts.tooltip then
                GameTooltip:SetOwner(canvas, "ANCHOR_CURSOR_RIGHT", 12, 0)
                opts.tooltip(GameTooltip, x, y)
                GameTooltip:Show()
            end
        end
        canvas:EnableMouse(true)
        canvas:SetMouseClickEnabled(false)
        canvas:SetScript("OnEnter", function()
            r.hoverX = nil
            canvas:SetScript("OnUpdate", Hover)
        end)
        canvas:SetScript("OnLeave", function()
            canvas:SetScript("OnUpdate", nil)
            cross:Hide() dotRing:Hide() dot:Hide()
            r.hoverX = nil
            if GameTooltip:IsOwned(canvas) then GameTooltip:Hide() end
        end)
        canvas:SetScript("OnSizeChanged", function() if r:IsVisible() then Draw() end end)
        r.Refresh = function()
            if not r:IsVisible() then return end
            Draw()
            r.hoverX = nil
        end
        return Register(r)
    end

    -- A small chart with no labels (a trend in a list row): see opts.cells
    local function MiniChart(parent, height)
        local f = CreateFrame("Frame", nil, parent)
        f:SetHeight(height or 18)
        local plot = NewPlot(f)
        local data
        local function Draw()
            plot:Begin()
            local w, h = f:GetWidth(), f:GetHeight()
            if data and w > 4 and h > 4 then DrawChart(plot, data, w - 2, h - 2, 1, 1) end
            plot:End()
        end
        function f:SetData(d)
            data = d
            Draw()
        end
        f:SetScript("OnSizeChanged", Draw)
        -- a cell answers like a text cell
        function f:SetText() end
        function f:SetTextColor() end
        return f
    end
    UI.MiniChart = MiniChart

    P.MiniChart = MiniChart
end
