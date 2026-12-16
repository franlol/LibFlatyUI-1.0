-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Marks drawn from bars and lines: tick, chevron, glyphs, triangle
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end
local I = lib.internal

-------------------------------------------------------------------------------
-- Flat marks drawn from rotated bars (no image files, sharp at any scale)
-------------------------------------------------------------------------------
-- Tick for a 14x14 check box, and a dash for "some" (a group with part of
-- its items on). A frame, so it fades with SetAlpha. f:SetPartial(on)
local function NewTick(box, color)
    local f = CreateFrame("Frame", nil, box)
    f:SetAllPoints()
    f:SetFrameLevel(box:GetFrameLevel() + 1)
    local function Bar(w, h, x, y, deg)
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(color[1], color[2], color[3], 1)
        t:SetSize(w, h)
        t:SetPoint("CENTER", x, y)
        if deg then t:SetRotation(math.rad(deg)) end
        return t
    end
    -- tick corners (from the box center): (-3.5, 0) -> (-1, -2.5) -> (4, 3)
    f.short = Bar(4.6, 2, -2.25, -1.25, -45)
    f.long = Bar(8.4, 2, 1.5, 0.25, 47.7)
    f.dash = Bar(8, 2, 0, 0)
    function f:SetPartial(on)
        self.short:SetShown(not on)
        self.long:SetShown(not on)
        self.dash:SetShown(on and true or false)
    end
    f:SetPartial(false)
    return f
end

-- Chevron, 10x10: ">" closed, "v" open; turning rotates it a quarter turn.
-- f:SetOpen(open, animate), f:SetColor(r, g, b)
local TURN = 0.15
local function NewChevron(parent, color)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(10, 10)
    local a = f:CreateTexture(nil, "OVERLAY")
    local b = f:CreateTexture(nil, "OVERLAY")
    a:SetSize(6.4, 2)
    b:SetSize(6.4, 2)
    function f:SetColor(r, g, bl)
        a:SetColorTexture(r, g, bl, 1)
        b:SetColorTexture(r, g, bl, 1)
    end
    -- p = 0: ">" (bars from (-2, 4) and (-2, -4) to (2, 0)); p = 1: turned
    -- 90 degrees clockwise
    local function Draw(p)
        p = p * p * (3 - 2 * p)   -- smooth start and end
        local th = -math.pi / 2 * p
        local c, s = math.cos(th), math.sin(th)
        local function Put(tex, x, y, deg)
            tex:ClearAllPoints()
            tex:SetPoint("CENTER", x * c - y * s, x * s + y * c)
            tex:SetRotation(math.rad(deg) + th)
        end
        Put(a, 0, 2, -45)
        Put(b, 0, -2, 45)
    end
    local function Step(self, elapsed)
        local d = elapsed / TURN
        if self.goal > self.p then self.p = math.min(self.goal, self.p + d)
        else self.p = math.max(self.goal, self.p - d) end
        Draw(self.p)
        if self.p == self.goal then self:SetScript("OnUpdate", nil) end
    end
    -- the first call, and any call while hidden, jumps straight to the state
    function f:SetOpen(open, animate)
        local goal = open and 1 or 0
        if self.goal == goal then return end
        local first = self.goal == nil
        self.goal = goal
        if first or not animate or not self:IsVisible() then
            self.p = goal
            self:SetScript("OnUpdate", nil)
            Draw(goal)
            return
        end
        self:SetScript("OnUpdate", Step)
    end
    -- hidden mid-turn (a reused list row): finish, or it stays crooked
    f:SetScript("OnHide", function(self)
        if self.goal and self.p ~= self.goal then
            self.p = self.goal
            self:SetScript("OnUpdate", nil)
            Draw(self.goal)
        end
    end)
    f:SetColor(color[1], color[2], color[3])
    return f
end

-- Small flat glyph for icon buttons, drawn from bars like the tick:
-- "plus", "minus", "close", "more", "up", "down", "left", "right".
-- g = size of the glyph box. f:SetColor(r, g, b)
local GLYPHS = { plus = true, minus = true, close = true, more = true,
    up = true, down = true, left = true, right = true }
local function NewGlyph(parent, kind, g)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(g, g)
    f:SetPoint("CENTER")
    f.bars = {}
    local function Bar(w, h, x, y, deg)
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetSize(w, h)
        t:SetPoint("CENTER", x, y)
        if deg then t:SetRotation(math.rad(deg)) end
        table.insert(f.bars, t)
        return t
    end
    if kind == "plus" then
        Bar(g, 2, 0, 0)
        Bar(2, g, 0, 0)
    elseif kind == "minus" then
        Bar(g, 2, 0, 0)
    elseif kind == "close" then
        Bar(g * 1.2, 2, 0, 0, 45)
        Bar(g * 1.2, 2, 0, 0, -45)
    elseif kind == "more" then
        local s = math.max(3, math.floor(g / 3 + 0.5))
        for _, x in ipairs({ -s, 0, s }) do Bar(2, 2, x, 0) end
    else
        -- chevron pointing right, turned to its direction (same shape as
        -- the fold chevron, scaled to the box)
        local th = math.rad(({ right = 0, down = -90, left = 180, up = 90 })[kind])
        local c, s = math.cos(th), math.sin(th)
        local len, off = 0.64 * g, 0.2 * g
        for _, p in ipairs({ { off, -45 }, { -off, 45 } }) do
            local y, deg = p[1], p[2]
            Bar(len, 2, -y * s, y * c, deg + math.deg(th))
        end
    end
    function f:SetColor(r, gr, b)
        for _, t in ipairs(self.bars) do t:SetColorTexture(r, gr, b, 1) end
    end
    return f
end

-- Solid triangle (a rising or falling trend): a square texture with two
-- corners pulled together. t:SetDirection("up" | "down" | nil: hidden)
local function NewTriangle(parent, w, h)
    local t = parent:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(1, 1, 1, 1)
    t:SetSize(w or 7, h or 6)
    t:Hide()
    function t:SetDirection(dir)
        if not dir then self:Hide() return end
        local half = self:GetWidth() / 2
        for v = 1, 4 do self:SetVertexOffset(v, 0, 0) end
        -- vertices: 1 top left, 2 bottom left, 3 top right, 4 bottom right
        if dir == "up" then
            self:SetVertexOffset(1, half, 0)
            self:SetVertexOffset(3, -half, 0)
        else
            self:SetVertexOffset(2, half, 0)
            self:SetVertexOffset(4, -half, 0)
        end
        self:Show()
    end
    return t
end

-- for the other files of the lib
I.NewTick = NewTick
I.NewChevron = NewChevron
I.GLYPHS = GLYPHS
I.NewGlyph = NewGlyph
I.NewTriangle = NewTriangle
