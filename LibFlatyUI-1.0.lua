-------------------------------------------------------------------------------
-- LibFlatyUI-1.0
--
-- Flat, dark controls for addon settings windows, built only from plain
-- frames, textures and font strings (no Blizzard UI templates other than
-- BackdropTemplate), so the look does not change between game versions.
--
-- COMPONENTS.md (next to this file) lists every component, when to use
-- each one, and the design rules. Read it before building a window.
--
-- Usage
--   local UI = LibStub("LibFlatyUI-1.0"):New({ accent = { 0.7, 0.55, 1 } })
--   local win = UI.Window({ name = "MyAddonOptions", title = "MyAddon" })
--   win:AddNav("general", "General", function(container)
--       local page = UI.Page(container, 2)
--       local card = page:Add(1, UI.Card(page.content, "Look"))
--       card:Add(UI.Check(card, "Enable", getter, setter))
--   end)
--   win:Select("general")
--
-- Instances
--   :New(theme) returns an independent instance with its own colors and its
--   own list of controls. Every constructor of an instance is a plain
--   function (UI.Button(...), not UI:Button(...)).
--
-- Controls
--   Every control is a "row": a frame that takes the width its card gives
--   it. Rows accept an options table:
--     showIf()   -> the row is hidden when it returns false (the card closes
--                   the gap)
--     enableIf() -> the row is greyed out and ignores clicks when false
--     tip        -> help text shown in a tooltip when hovering the row
--     sub        -> a sub-option: sits close under the row before it
--   get/set pairs read and write the value the control shows. After a user
--   change the instance calls UI.OnChange(), if defined (usually to call
--   UI.RefreshAll()). A control reads its getters only while shown: when it
--   shows, and on UI.RefreshAll(). Getters of a hidden card never run.
-------------------------------------------------------------------------------

local LOADER = ...   -- the addon whose TOC loads this file (for the media path)
local MAJOR, MINOR = "LibFlatyUI-1.0", 41
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

local FLAT = "Interface\\Buttons\\WHITE8X8"

-- A file path, file ID or atlas name on a texture
local function SetTextureOrAtlas(tex, path)
    if type(path) == "string" and C_Texture.GetAtlasInfo(path) then
        tex:SetAtlas(path)
    else
        tex:SetTexture(path)
    end
end

-- One color fading along a texture, from alpha a1 to a2 (HORIZONTAL: left
-- to right; VERTICAL: bottom to top)
local function Gradient(tex, orientation, c, a1, a2)
    tex:SetColorTexture(1, 1, 1, 1)
    tex:SetGradient(orientation, CreateColor(c[1], c[2], c[3], a1), CreateColor(c[1], c[2], c[3], a2))
end

-------------------------------------------------------------------------------
-- Theme
-------------------------------------------------------------------------------
lib.defaultTheme = {
    accent = { 0.27, 0.75, 0.45 },          -- brand color: marks, thumbs, focus
    window = { 0.06, 0.06, 0.08, 0.97 },
    windowBorder = { 0.2, 0.2, 0.25, 1 },
    header = { 0.08, 0.1, 0.15, 1 },
    nav = { 0.1, 0.1, 0.12, 1 },
    navSelected = nil,                      -- (nil: a dark shade of the accent)
    button = { 0.15, 0.15, 0.18, 1 },
    border = { 0.25, 0.25, 0.3, 1 },
    field = { 0.05, 0.05, 0.06, 1 },
    fieldDark = { 0.03, 0.03, 0.04, 1 },
    card = { 0.095, 0.095, 0.118, 1 },
    cardBorder = { 0.19, 0.19, 0.235, 1 },
    text = { 1, 1, 1 },
    muted = { 0.65, 0.65, 0.65 },
    danger = { 1, 0.45, 0.35 },
    success = { 0.42, 0.84, 0.42 },
    labelFont = "GameFontHighlightSmall",
    titleFont = "GameFontNormal",
    rowHeight = 18,        -- height of a one-line control
    gap = 10,              -- space between rows of a card
    cardGap = 20,          -- space between cards, columns and split panes
    subGap = 2,            -- space above a sub-option (opts.sub) under its row
    pad = 10,              -- inner margin of a card
    pageMargin = 16,       -- space left and right of the cards (to the navigation and the window edge)
}

local function Merge(base, over)
    local t = {}
    for k, v in pairs(base) do t[k] = v end
    for k, v in pairs(over or {}) do t[k] = v end
    return t
end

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

-------------------------------------------------------------------------------
-- Media: bar textures, backgrounds, borders, fonts and shapes shipped in the
-- Media folder, so an addon always has a basic set without SharedMedia.
--
-- The files are read from the copy that runs: the standalone addon
-- (AddOns\LibFlatyUI-1.0\Media) or the copy embedded in the addon that
-- loaded it, which must sit in <Addon>\Libs\LibFlatyUI-1.0.
--
-- Every item is named "Flaty: <name>" and registered in LibSharedMedia-3.0
-- when an addon loads it, so other addons can pick them too.
-------------------------------------------------------------------------------
local MEDIA = (LOADER == nil or LOADER == MAJOR)
    and "Interface\\AddOns\\LibFlatyUI-1.0\\Media\\"
    or ("Interface\\AddOns\\%s\\Libs\\LibFlatyUI-1.0\\Media\\"):format(LOADER)
lib.mediaPath = MEDIA
local PREFIX = "Flaty: "

-- Ours, by LibSharedMedia type: { name, file in the Media folder }
local OWN = {
    statusbar = {
        { "Smooth", "Bars\\Smooth" },
        { "Gradient", "Bars\\Gradient" },
        { "Gradient reverse", "Bars\\GradientReverse" },
        { "Soft", "Bars\\Soft" },
        { "Dark", "Bars\\Dark" },
        { "Striped", "Bars\\Striped" },
    },
    background = {
        { "Gradient up", "Backgrounds\\GradientUp" },
        { "Gradient down", "Backgrounds\\GradientDown" },
        { "Gradient left", "Backgrounds\\GradientLeft" },
        { "Gradient right", "Backgrounds\\GradientRight" },
    },
    border = {
        { "Pixel", "Borders\\Pixel" },
        { "Glow", "Borders\\Glow" },
        { "Shadow", "Borders\\Shadow" },
    },
    font = {
        { "Inter", "Fonts\\Inter-SemiBold.ttf" },
        { "Roboto Condensed", "Fonts\\RobotoCondensed-Bold.ttf" },
        { "Rubik", "Fonts\\Rubik-Medium.ttf" },
        { "Oswald", "Fonts\\Oswald-Medium.ttf" },
        { "Manrope", "Fonts\\Manrope-SemiBold.ttf" },
        { "Nunito", "Fonts\\Nunito-SemiBold.ttf" },
    },
}

-- The game's own: always there. A value is a file path or an atlas name.
local GAME = {
    statusbar = {
        { "Flat", FLAT },
        { "Blizzard", "Interface\\TargetingFrame\\UI-StatusBar" },
        { "Raid frames", "RaidFrame-Hp-Fill" },
        { "Raid frames · resource", "_RaidFrame-Resource-Fill" },
        { "Arena frames", "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
        { "Pet battles", "Interface\\RaidFrame\\Raid-Bar-Resource-Fill" },
        { "Gloss", "Interface\\TargetingFrame\\BarFill2" },
        { "Skills", "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar" },
    },
    background = {
        { "Solid", FLAT },
        { "Raid frames · background", "raidframe-hp-bg-white" },
    },
    border = {
        { "Tooltip", "Interface\\Tooltips\\UI-Tooltip-Border" },
        { "Dialog", "Interface\\DialogFrame\\UI-DialogBox-Border" },
    },
    font = {
        { "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
        { "Arial Narrow", "Fonts\\ARIALN.TTF" },
        { "Skurri", "Fonts\\skurri.ttf" },
        { "Morpheus", "Fonts\\MORPHEUS.ttf" },
    },
}

local function LSM()
    return LibStub("LibSharedMedia-3.0", true)
end

-- Path of an item by its shown name ("Flaty: Smooth", "Blizzard"), or nil
function lib.Media(kind, name)
    for _, e in ipairs(OWN[kind] or {}) do
        if PREFIX .. e[1] == name then return MEDIA .. e[2] end
    end
    for _, e in ipairs(GAME[kind] or {}) do
        if e[1] == name then return e[2] end
    end
    local lsm = LSM()
    return lsm and lsm:IsValid(kind, name) and lsm:Fetch(kind, name, true) or nil
end

-- A saved path, ready to use. Our files are found in the running copy even
-- when the path points to another addon's copy. A file in the folder of an
-- addon that is not loaded (a SharedMedia texture, in an imported profile)
-- gives nil: the caller uses its fallback. Atlas names pass through.
function lib.ResolveMedia(path)
    if type(path) ~= "string" or path == "" then return nil end
    local unified = path:gsub("/", "\\")
    local low = unified:lower()
    local s, e = low:find("\\libflatyui-1.0\\media\\", 1, true)
    if s then return MEDIA .. unified:sub(e + 1) end
    local addon = low:match("^interface\\addons\\([^\\]+)\\")
    if addon then
        local real = unified:match("^[^\\]+\\[^\\]+\\([^\\]+)\\")
        if not C_AddOns.IsAddOnLoaded(real) then return nil end
    end
    return path
end

-- Dropdown options for a media type: ours, the game's, then the rest of
-- LibSharedMedia (when an addon loads it), each path once.
-- kind = "statusbar", "background", "border" or "font"
-- opts.none = true: "None" first (value "none"); opts.noneLabel names it.
-- Fonts are drawn in their font; bars and backgrounds show a sample.
function lib.MediaList(kind, opts)
    opts = opts or {}
    local out, seen = {}, {}
    local sample = kind == "statusbar" or kind == "background"
    local function Add(value, label)
        local key = value:lower()
        if seen[key] then return end
        seen[key] = true
        out[#out + 1] = { value, label, kind == "font" and value or nil, sample and value or nil }
    end
    for _, e in ipairs(OWN[kind] or {}) do Add(MEDIA .. e[2], PREFIX .. e[1]) end
    for _, e in ipairs(GAME[kind] or {}) do Add(e[2], e[1]) end
    local lsm = LSM()
    if lsm then
        local extra = {}
        for name, path in pairs(lsm:HashTable(kind)) do
            if type(path) == "string" and name:sub(1, #PREFIX) ~= PREFIX then
                extra[#extra + 1] = { path, name }
            end
        end
        table.sort(extra, function(a, b) return a[2] < b[2] end)
        for _, e in ipairs(extra) do Add(e[1], e[2]) end
    end
    if opts.none then
        table.insert(out, 1, { "none", opts.noneLabel or "None" })
    end
    return out
end

local function IsNone(path) return path == nil or path == "" or path == "none" end

-- Bar texture from a saved value; "none" keeps the bar but hides the fill
function lib.SetBarTexture(bar, path)
    local none = IsNone(path)
    bar:SetStatusBarTexture(not none and lib.ResolveMedia(path) or FLAT)
    local t = bar:GetStatusBarTexture()
    if t then t:SetAlpha(none and 0 or 1) end
end

-- Plain texture (background) from a saved value: a file or an atlas;
-- "none" hides it
function lib.SetBgTexture(tex, path)
    local none = IsNone(path)
    local p = not none and lib.ResolveMedia(path) or FLAT
    SetTextureOrAtlas(tex, p)
    tex:SetShown(not none)
end

-- Font from a saved value; the game's font when the file can't be used
function lib.SetFontFile(fs, path, size, flags)
    local p = lib.ResolveMedia(path) or STANDARD_TEXT_FONT
    if not fs:SetFont(p, size, flags or "") then
        fs:SetFont(STANDARD_TEXT_FONT, size, flags or "")
    end
end

-- Register ours in LibSharedMedia once, as soon as an addon brings it
-- (now, or when a later addon loads); then stop listening
lib.mediaEvents = lib.mediaEvents or CreateFrame("Frame")
local function RegisterLSM()
    local lsm = LSM()
    if not lsm then return end
    for kind, list in pairs(OWN) do
        for _, e in ipairs(list) do lsm:Register(kind, PREFIX .. e[1], MEDIA .. e[2]) end
    end
    lib.mediaEvents:UnregisterAllEvents()
end
lib.mediaEvents:RegisterEvent("ADDON_LOADED")
lib.mediaEvents:SetScript("OnEvent", RegisterLSM)
RegisterLSM()

-------------------------------------------------------------------------------
-- Shapes: a mask (white shape that fills its file) and a glow (the same
-- shape filling the middle 3/4 of its file, fading out to the edges).
-- Masks work with Minimap:SetMaskTexture and with mask textures.
--
-- Rounded squares come in every percent of roundness, from 0 (square) to
-- 100 (circle): key "r0" ... "r100", or lib.Rounded(pct) for the key. The
-- named shapes are some of them. Addons can add more:
-- lib.RegisterShape({ key, name, mask, glow, hole }) (hole: optional, the
-- mask inside out at half size in the middle of its file, for rings).
-------------------------------------------------------------------------------
lib.shapes = lib.shapes or {}

function lib.RegisterShape(def)
    for i, s in ipairs(lib.shapes) do
        if s.key == def.key then
            lib.shapes[i] = def
            return
        end
    end
    lib.shapes[#lib.shapes + 1] = def
end

-- Key of the rounded square with pct% round corners (0-100)
function lib.Rounded(pct)
    pct = math.max(0, math.min(100, math.floor((tonumber(pct) or 0) + 0.5)))
    return "r" .. pct
end

local rounded = {}
local function RoundedShape(pct, name)
    if not rounded[pct] then
        local file = ("Rounded\\R%03d"):format(pct)
        rounded[pct] = { key = "r" .. pct, name = name or (PREFIX .. pct .. "%"), corners = pct,
            mask = MEDIA .. "Masks\\" .. file, glow = MEDIA .. "Glows\\" .. file,
            hole = MEDIA .. "Holes\\" .. file }
    end
    return rounded[pct]
end

for _, s in ipairs({
    { "square", "Square", 0 },
    { "slightly", "Slightly rounded", 8 },
    { "rounded", "Rounded square", 20 },
    { "round", "Round", 100 },
}) do
    local r = RoundedShape(s[3])
    lib.RegisterShape({ key = s[1], name = PREFIX .. s[2], corners = s[3], mask = r.mask, glow = r.glow })
end

-- Where the edge of a shape is, in a direction from its center: x, y
-- offsets for a frame of half width halfW and half height halfH (the shape
-- stretches to the frame). angle in degrees: 0 right, 90 up. extra: the
-- distance past the edge (negative: inside). For icons around a minimap.
-- Shapes without corners (added by addons) count as squares.
function lib.ShapeEdge(key, angle, halfW, halfH, extra)
    local rc = (lib.GetShape(key).corners or 0) / 100
    local a = math.rad(angle)
    local c, s = math.cos(a), math.sin(a)
    -- signed distance to the rounded square of half size 1
    local function SD(x, y)
        local qx, qy = math.abs(x) - (1 - rc), math.abs(y) - (1 - rc)
        local ox, oy = math.max(qx, 0), math.max(qy, 0)
        return math.sqrt(ox * ox + oy * oy) + math.min(math.max(qx, qy), 0) - rc
    end
    -- the edge along the ray (between 1 for a circle and 1.42 for a corner)
    local lo, hi = 0, 1.5
    for _ = 1, 24 do
        local m = (lo + hi) / 2
        if SD(c * m, s * m) > 0 then hi = m else lo = m end
    end
    local t = (lo + hi) / 2
    extra = extra or 0
    return c * (t * halfW + extra), s * (t * halfH + extra)
end

-- A shape by key (a named one or "r0"-"r100"); the square for an unknown key
function lib.GetShape(key)
    local pct = type(key) == "string" and tonumber(key:match("^r(%d+)$"))
    if pct and pct <= 100 then return RoundedShape(pct) end
    for _, s in ipairs(lib.shapes) do
        if s.key == key then return s end
    end
    return lib.shapes[1]
end

-- Dropdown options: { key, name }
function lib.ShapeList()
    local out = {}
    for _, s in ipairs(lib.shapes) do out[#out + 1] = { s.key, s.name } end
    return out
end

-- Cut a texture to a shape (a mask texture, made once per texture)
function lib.SetShapeMask(tex, key)
    if not tex.flatyMask then
        tex.flatyMask = tex:GetParent():CreateMaskTexture()
        tex.flatyMask:SetAllPoints(tex)
        tex:AddMaskTexture(tex.flatyMask)
    end
    tex.flatyMask:SetTexture(lib.GetShape(key).mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
end

-- Cut a texture to the outline of a shape: a ring size px thick along its
-- edge, empty inside (a border that stays a border under a see-through
-- background). Two masks: the shape, and its hole file over the inside.
-- Size the texture first (SetSize); call again after it changes size.
-- Shapes without a hole file get the plain shape.
--   tex:SetTexture("Interface\\Buttons\\WHITE8X8")
--   tex:SetVertexColor(r, g, b, a)
--   lib.SetShapeRing(tex, key, 1)
function lib.SetShapeRing(tex, key, size)
    local shape = lib.GetShape(key)
    lib.SetShapeMask(tex, key)
    if not tex.flatyHole then
        tex.flatyHole = tex:GetParent():CreateMaskTexture()
    end
    local w, h = tex:GetSize()
    local iw, ih = w - 2 * size, h - 2 * size
    local ring = shape.hole and iw > 0 and ih > 0
    if ring ~= tex.flatyHoleOn then
        if ring then tex:AddMaskTexture(tex.flatyHole) else tex:RemoveMaskTexture(tex.flatyHole) end
        tex.flatyHoleOn = ring
    end
    if not ring then return end
    -- the shape's hole fills the middle half of the file: the file spans
    -- twice the inside, centered, and stays white past the outside
    tex.flatyHole:SetTexture(shape.hole, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    tex.flatyHole:ClearAllPoints()
    tex.flatyHole:SetPoint("CENTER", tex, "CENTER")
    tex.flatyHole:SetSize(2 * iw, 2 * ih)
end

-- Border and glow of a shape around a frame, drawn behind it. The frame's
-- content is cut by its owner (Minimap:SetMaskTexture or SetShapeMask).
--   local sb = lib.ShapeBorder(frame)
--   sb:SetShape(key)
--   sb:SetBorder(size, { r, g, b, a })   size 0 or no color: no border
--   sb:SetGlow({ r, g, b, a })           nil: no glow; it reaches 1/6 of
--                                        the size past the border
function lib.ShapeBorder(frame)
    local holder = CreateFrame("Frame", nil, frame:GetParent() or UIParent)
    holder:SetFrameStrata(frame:GetFrameStrata())
    holder:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    holder:SetAllPoints(frame)
    local glow = holder:CreateTexture(nil, "BACKGROUND", nil, 0)
    local border = holder:CreateTexture(nil, "BACKGROUND", nil, 1)
    local sb = { frame = holder, key = "square", size = 1 }

    local function Layout()
        local shape = lib.GetShape(sb.key)
        local b = (sb.borderColor and sb.size or 0)
        border:SetTexture(shape.mask)
        border:ClearAllPoints()
        border:SetPoint("TOPLEFT", frame, "TOPLEFT", -b, b)
        border:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", b, -b)
        border:SetShown(b > 0)
        if sb.borderColor then border:SetVertexColor(unpack(sb.borderColor)) end
        -- the glow's solid middle (3/4 of its file) covers frame and border
        local gx = (frame:GetWidth() + 2 * b) / 6
        local gy = (frame:GetHeight() + 2 * b) / 6
        glow:SetTexture(shape.glow)
        glow:ClearAllPoints()
        glow:SetPoint("TOPLEFT", frame, "TOPLEFT", -b - gx, b + gy)
        glow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", b + gx, -b - gy)
        glow:SetShown(sb.glowColor ~= nil)
        if sb.glowColor then glow:SetVertexColor(unpack(sb.glowColor)) end
    end
    frame:HookScript("OnSizeChanged", Layout)

    function sb:SetShape(key) self.key = key Layout() end
    function sb:SetBorder(size, color) self.size, self.borderColor = size or 0, color Layout() end
    function sb:SetGlow(color) self.glowColor = color Layout() end
    Layout()
    return sb
end

-------------------------------------------------------------------------------
-- Settings as text (profile export / import)
--
--   lib.Serialize(value)   -> text: a Lua table constructor with sorted keys
--   lib.Deserialize(text)  -> value, or nil and "damaged"
--   lib.Encode(tag, value) -> "TAG:" .. text
--   lib.Decode(tag, text)  -> value, or nil and "other" (no "TAG:" at the
--                             start) or "damaged"
--
-- Deserialize is a parser, not loadstring: it reads tables, strings,
-- numbers, true, false and nil, and nothing else. A pasted text can't run
-- code. Values that are not data (functions, frames) and loops back to a
-- table already written are left out.
-------------------------------------------------------------------------------
local MAX_DEPTH = 100

local function KeyOrder(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    if ta == "number" or ta == "string" then return a < b end
    return tostring(a) < tostring(b)
end

local function WriteNumber(v, out)
    if v ~= v then
        out[#out + 1] = "nil"
    elseif v == math.huge then
        out[#out + 1] = "1e999"
    elseif v == -math.huge then
        out[#out + 1] = "-1e999"
    else
        out[#out + 1] = ("%.14g"):format(v)
    end
end

local function IsData(v)
    local t = type(v)
    return t == "table" or t == "string" or t == "number" or t == "boolean"
end

local function Write(v, out, open)
    local t = type(v)
    if t == "table" then
        if open[v] then out[#out + 1] = "nil" return end
        open[v] = true
        out[#out + 1] = "{"
        local keys = {}
        for k, x in pairs(v) do
            local kt = type(k)
            if (kt == "string" or kt == "boolean" or (kt == "number" and k == k)) and IsData(x) then
                keys[#keys + 1] = k
            end
        end
        table.sort(keys, KeyOrder)
        for _, k in ipairs(keys) do
            out[#out + 1] = "["
            Write(k, out, open)
            out[#out + 1] = "]="
            Write(v[k], out, open)
            out[#out + 1] = ","
        end
        out[#out + 1] = "}"
        open[v] = nil
    elseif t == "string" then
        -- %q breaks a line with a backslash and the line break: "\n" keeps
        -- the text on one line
        out[#out + 1] = (("%q"):format(v):gsub("\n", "n"))
    elseif t == "number" then
        WriteNumber(v, out)
    elseif t == "boolean" then
        out[#out + 1] = v and "true" or "false"
    else
        out[#out + 1] = "nil"
    end
end

function lib.Serialize(value)
    local out = {}
    Write(value, out, {})
    return table.concat(out)
end

local ESCAPES = { a = "\a", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", v = "\v",
    ["\\"] = "\\", ['"'] = '"', ["'"] = "'", ["\n"] = "\n" }

-- The parser: s is the text, pos the next character to read. Each Read*
-- returns the value and the position after it, or raises "damaged".
local function Fail() error("damaged", 0) end

local function Skip(s, pos)
    return s:find("[^%s]", pos) or #s + 1
end

local function ReadString(s, pos)
    local quote = s:sub(pos, pos)
    local parts, i = {}, pos + 1
    while true do
        local j = s:find("[\\\n" .. quote .. "]", i)
        if not j then Fail() end
        local c = s:sub(j, j)
        parts[#parts + 1] = s:sub(i, j - 1)
        if c == quote then
            return table.concat(parts), j + 1
        elseif c == "\n" then
            Fail()
        end
        -- an escape
        local e = s:sub(j + 1, j + 1)
        if ESCAPES[e] then
            parts[#parts + 1] = ESCAPES[e]
            i = j + 2
        else
            local digits = s:match("^%d%d?%d?", j + 1)
            if not digits or tonumber(digits) > 255 then Fail() end
            parts[#parts + 1] = string.char(tonumber(digits))
            i = j + 1 + #digits
        end
    end
end

local function ReadNumber(s, pos)
    -- the whole token (digits, letters, dots), and the exponent's sign
    local text = s:match("^%-?[%d%.][%w%.]*", pos)
    if text and text:match("[eE]$") then
        local exp = s:match("^[%+%-]%d+", pos + #text)
        if exp then text = text .. exp end
    end
    local n = text and tonumber(text)
    if not n then Fail() end
    return n, pos + #text
end

local WORDS = { ["true"] = true, ["false"] = false, inf = math.huge }

local ReadValue

local function ReadTable(s, pos, depth)
    if depth > MAX_DEPTH then Fail() end
    local t, n = {}, 0
    pos = Skip(s, pos + 1)
    while s:sub(pos, pos) ~= "}" do
        local c = s:sub(pos, pos)
        local key, value
        if c == "" then Fail() end
        if c == "[" then
            key, pos = ReadValue(s, Skip(s, pos + 1), depth + 1)
            pos = Skip(s, pos)
            if s:sub(pos, pos) ~= "]" then Fail() end
            pos = Skip(s, pos + 1)
            if s:sub(pos, pos) ~= "=" then Fail() end
            value, pos = ReadValue(s, Skip(s, pos + 1), depth + 1)
            if key == nil or key ~= key then Fail() end
        else
            local name = s:match("^[%a_][%w_]*", pos)
            local after = name and Skip(s, pos + #name)
            if name and s:sub(after, after) == "=" and s:sub(after + 1, after + 1) ~= "=" then
                key = name
                value, pos = ReadValue(s, Skip(s, after + 1), depth + 1)
            else
                n = n + 1
                key = n
                value, pos = ReadValue(s, pos, depth + 1)
            end
        end
        t[key] = value
        pos = Skip(s, pos)
        local sep = s:sub(pos, pos)
        if sep == "," or sep == ";" then
            pos = Skip(s, pos + 1)
        elseif sep ~= "}" then
            Fail()
        end
    end
    return t, pos + 1
end

function ReadValue(s, pos, depth)
    local c = s:sub(pos, pos)
    if c == "{" then return ReadTable(s, pos, depth) end
    if c == '"' or c == "'" then return ReadString(s, pos) end
    if c == "-" and s:match("^%-inf", pos) and not s:match("^%-inf[%w_]", pos) then
        return -math.huge, pos + 4
    end
    if c:match("[%d%.%-]") then return ReadNumber(s, pos) end
    local word = s:match("^[%a_][%w_]*", pos)
    if word == "nil" then return nil, pos + 3 end
    if word and WORDS[word] ~= nil then return WORDS[word], pos + #word end
    Fail()
end

function lib.Deserialize(text)
    if type(text) ~= "string" then return nil, "damaged" end
    local ok, value, pos = pcall(ReadValue, text, Skip(text, 1), 1)
    if not ok or Skip(text, pos) <= #text then return nil, "damaged" end
    return value
end

function lib.Encode(tag, value)
    return tag .. ":" .. lib.Serialize(value)
end

function lib.Decode(tag, text)
    local body = type(text) == "string" and text:match("^%s*(.-)%s*$")
    if not body or body:sub(1, #tag + 1) ~= tag .. ":" then return nil, "other" end
    return lib.Deserialize(body:sub(#tag + 2))
end

-------------------------------------------------------------------------------
-- Profiles: named settings shared by characters, the same in every addon.
--
-- lib.CharacterKey() -> "Name Surname - Realm" (Forever characters have a
-- surname, so it is part of the key)
--
-- lib.Profiles(db, opts) -> store. Call it at PLAYER_LOGIN (the character's
-- name is known then). db is the addon's saved table:
--   db.profiles  = { [name] = settings }
--   db.profileOf = { [character] = name }
--   db.specOf    = { [character] = { primary's name, secondary's name } }
--                  (opts.bySpec, only characters with a profile per spec)
--   opts.default      profile of a character with none yet ("Default");
--                     false: one named after the character
--   opts.formerKey    an earlier key of this character: its choice moves
--                     to the current key
--   opts.complete(p)  fills a profile (defaults, migrations), on every load
--   opts.loaded(p, name)  the profile in use is p now (point ns.P at it)
--   opts.apply()      after any change (not at creation): apply the settings
--   opts.bySpec       a profile per spec: follows spec changes by itself
-- store.key, store.name (profile in use), store.data (its table)
-- store:Use(name) (a new name: a new profile), :Copy(from), :Reset(),
-- :Delete(name), :Replace(data) (an import), :Names() (sorted)
-- With bySpec: :SpecOn(), :SetSpecOn(on), :SpecProfile(group),
-- :SetSpecProfile(group, name), :HasDualSpec()
-------------------------------------------------------------------------------
function lib.CharacterKey()
    local name, surname = UnitName("player")
    if surname and surname ~= "" then name = name .. " " .. surname end
    return (name or "?") .. " - " .. (GetRealmName() or "?")
end

local function CopyTable(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = CopyTable(v) end
    return c
end

local function SpecGroup()
    return C_SpecializationInfo.GetActiveSpecGroup() == 2 and 2 or 1
end

function lib.Profiles(db, opts)
    db.profiles = db.profiles or {}
    db.profileOf = db.profileOf or {}
    if opts.bySpec then db.specOf = db.specOf or {} end
    local key = lib.CharacterKey()
    local of = db.profileOf
    if opts.formerKey and opts.formerKey ~= key and of[opts.formerKey] then
        of[key] = of[key] or of[opts.formerKey]
        of[opts.formerKey] = nil
    end
    local default = opts.default
    if default == nil then default = "Default" elseif default == false then default = key end

    local store = { key = key }
    local function Specs() return opts.bySpec and db.specOf[key] end

    -- name becomes the profile in use (created if it does not exist)
    local function Load(name)
        local p = db.profiles[name]
        if not p then p = {} db.profiles[name] = p end
        store.name, store.data = name, p
        opts.complete(p)
        opts.loaded(p, name)
    end
    local function Apply() if opts.apply then opts.apply() end end
    local function Chosen()
        local specs = Specs()
        return specs and specs[SpecGroup()] or of[key] or default
    end

    function store:Names()
        local list = {}
        for name in pairs(db.profiles) do list[#list + 1] = name end
        table.sort(list)
        return list
    end

    -- remembered for the active spec when profiles go by spec
    function store:Use(name)
        local specs = Specs()
        if specs then specs[SpecGroup()] = name else of[key] = name end
        Load(name)
        Apply()
    end

    function store:Replace(data)
        wipe(store.data)
        for k, v in pairs(data) do store.data[k] = v end
        Load(store.name)
        Apply()
    end

    function store:Copy(from)
        local src = db.profiles[from]
        if not src or from == store.name then return end
        store:Replace(CopyTable(src))
    end

    function store:Reset()
        wipe(store.data)
        Load(store.name)
        Apply()
    end

    -- characters that used it go back to their default
    function store:Delete(name)
        if name == store.name then return end
        db.profiles[name] = nil
        for char, p in pairs(of) do
            if p == name then of[char] = nil end
        end
        for _, specs in pairs(db.specOf or {}) do
            for group, p in pairs(specs) do
                if p == name then specs[group] = nil end
            end
        end
    end

    if opts.bySpec then
        function store:HasDualSpec()
            return (GetNumSpecGroups() or 1) > 1
        end
        function store:SpecOn() return Specs() ~= nil end
        -- on: each spec starts with the profile in use; off: it stays
        function store:SetSpecOn(on)
            if on then
                db.specOf[key] = { store.name, store.name }
            else
                db.specOf[key] = nil
                of[key] = store.name
            end
        end
        function store:SpecProfile(group)
            local specs = Specs()
            return specs and (specs[group] or of[key] or default)
        end
        function store:SetSpecProfile(group, name)
            local specs = Specs()
            if not specs then return end
            specs[group] = name
            if group == SpecGroup() and name ~= store.name then
                Load(name)
                Apply()
            end
        end
        -- at login the spec may not be known yet: checked again on entering
        -- the world
        local ev = CreateFrame("Frame")
        ev:RegisterEvent("PLAYER_ENTERING_WORLD")
        ev:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
        ev:SetScript("OnEvent", function()
            if not Specs() then return end
            local name = Chosen()
            if name ~= store.name then
                Load(name)
                Apply()
            end
        end)
    end

    Load(Chosen())
    return store
end

-------------------------------------------------------------------------------
-- New instance
-------------------------------------------------------------------------------
function lib:New(theme)
    local T = Merge(lib.defaultTheme, theme)
    local A = T.accent
    T.navSelected = T.navSelected or { A[1] * 0.3, A[2] * 0.3, A[3] * 0.3, 1 }
    local UI = { theme = T, widgets = {}, pages = {}, inputs = {} }

    -- Texts the library shows on its own; replace them to translate
    UI.strings = {
        confirm = "Click again to confirm",
        search = "Search...",
        accept = "Accept",
        cancel = "Cancel",
        reset = "Reset",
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
    local function Register(w)
        table.insert(UI.widgets, w)
        w:HookScript("OnShow", function(self)
            if self.Refresh then self.Refresh(self) end
        end)
        return w
    end

    local function Changed()
        if UI.OnChange then UI.OnChange() end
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

    -- Base frame of every control
    local function Row(parent, height, opts)
        local r = CreateFrame("Frame", nil, parent)
        r:SetSize(200, height)
        opts = opts or {}
        r.showIf, r.enableIf, r.sub = opts.showIf, opts.enableIf, opts.sub
        if opts.tip then
            r:EnableMouse(true)
            r:SetMouseClickEnabled(false)
            UI.Tip(r, opts.label, opts.tip)
        end
        return r
    end
    UI.Row = Row

    -- Grey and unclickable, without changing the layout
    function UI.SetEnabled(w, on)
        w:SetAlpha(on and 1 or 0.35)
        if not w.blocker then
            if on then return end
            w.blocker = CreateFrame("Frame", nil, w)
            w.blocker:SetAllPoints()
            w.blocker:EnableMouse(true)
        end
        w.blocker:SetFrameLevel(w:GetFrameLevel() + 30)
        w.blocker:SetShown(not on)
    end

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

    ---------------------------------------------------------------------------
    -- Check box (small square with a brand-color tick; the tick fades in/out)
    ---------------------------------------------------------------------------
    local function FadeTo(region, target, duration)
        region.fadeTarget = target
        local holder = region.fadeHolder
        if not holder:IsVisible() then region:SetAlpha(target) return end
        holder:SetScript("OnUpdate", function(self, elapsed)
            local a = region:GetAlpha()
            local step = elapsed / duration
            a = a < target and math.min(target, a + step) or math.max(target, a - step)
            region:SetAlpha(a)
            if a == target then self:SetScript("OnUpdate", nil) end
        end)
    end

    function UI.Check(parent, label, get, set, opts)
        opts = opts or {}
        opts.label = label
        local r = Row(parent, T.rowHeight, opts)
        local c = CreateFrame("Button", nil, r, "BackdropTemplate")
        c:SetSize(14, 14)
        c:SetPoint("LEFT")
        c.borderColor = T.border
        UI.Backdrop(c, T.field)
        c.mark = NewTick(c, A)
        c.mark.fadeHolder = c
        r.label = UI.Text(r, label)
        r.label:SetPoint("LEFT", c, "RIGHT", 6, 0)
        r.label:SetPoint("RIGHT")
        r.label:SetWordWrap(false)
        r.box = c
        r.OnWidth = function(w) c:SetHitRectInsets(0, -(w - 14), -2, -2) end
        r.Refresh = function(_, animate)
            local target = get() and 1 or 0
            if animate then FadeTo(c.mark, target, 0.12)
            elseif c.mark.fadeTarget ~= target or not c:GetScript("OnUpdate") then
                c:SetScript("OnUpdate", nil)
                c.mark.fadeTarget = target
                c.mark:SetAlpha(target)
            end
        end
        c:SetScript("OnClick", function()
            set(not get())
            r.Refresh(r, true)
            Changed()
        end)
        c:SetScript("OnEnter", function(self) Hover(self, true) end)
        c:SetScript("OnLeave", function(self) Hover(self, false) end)
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Switch (on / off) with a sliding knob
    ---------------------------------------------------------------------------
    function UI.Switch(parent, label, get, set, opts)
        opts = opts or {}
        opts.label = label
        local r = Row(parent, T.rowHeight + 2, opts)
        r.label = UI.Text(r, label)
        r.label:SetPoint("LEFT")
        r.label:SetPoint("RIGHT", -40, 0)
        r.label:SetWordWrap(false)

        local W, H, K = 28, 14, 10
        local sw = CreateFrame("Button", nil, r, "BackdropTemplate")
        sw:SetSize(W, H)
        sw:SetPoint("RIGHT")
        sw.borderColor = T.border
        UI.Backdrop(sw)
        sw.knob = sw:CreateTexture(nil, "OVERLAY")
        sw.knob:SetSize(K, K)
        r.switch = sw
        r.OnWidth = function(w) sw:SetHitRectInsets(-(w - W), 0, -3, -3) end

        local travel = W - 4 - K
        local function Mix(a, b, t) return a + (b - a) * t end
        local function Paint(p)
            local t = p * p * (3 - 2 * p)
            sw.knob:ClearAllPoints()
            sw.knob:SetPoint("LEFT", 2 + travel * t, 0)
            sw.knob:SetColorTexture(Mix(T.muted[1], 1, t), Mix(T.muted[2], 1, t), Mix(T.muted[3], 1, t), 1)
            sw:SetBackdropColor(Mix(T.field[1], A[1] * 0.7, t), Mix(T.field[2], A[2] * 0.7, t), Mix(T.field[3], A[3] * 0.7, t), 1)
        end
        local function Animate(self, elapsed)
            local step = elapsed / 0.15
            self.pos = self.pos < self.target and math.min(self.target, self.pos + step) or math.max(self.target, self.pos - step)
            Paint(self.pos)
            if self.pos == self.target then self:SetScript("OnUpdate", nil) end
        end
        r.Refresh = function(_, animate)
            local target = get() and 1 or 0
            if sw.target == target and sw:GetScript("OnUpdate") then return end
            sw.target = target
            if animate and sw.pos and sw:IsVisible() then
                sw:SetScript("OnUpdate", Animate)
            else
                sw:SetScript("OnUpdate", nil)
                sw.pos = target
                Paint(target)
            end
        end
        sw:SetScript("OnClick", function()
            set(not get())
            r.Refresh(r, true)
            Changed()
        end)
        sw:SetScript("OnEnter", function(self) Hover(self, true) end)
        sw:SetScript("OnLeave", function(self) Hover(self, false) end)
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Group of check boxes in columns (several on/off values at once)
    -- options = { { value, label }, ... }; get(value) -> bool; set(value, bool)
    ---------------------------------------------------------------------------
    function UI.CheckGroup(parent, label, options, get, set, opts)
        opts = opts or {}
        opts.label = label
        local columns = opts.columns or 2
        local top = label and 16 or 0
        local rows = math.ceil(#options / columns)
        local r = Row(parent, top + rows * (T.rowHeight + 2), opts)
        if label then
            r.label = UI.Text(r, label)
            r.label:SetPoint("TOPLEFT")
        end
        r.items = {}
        for i, o in ipairs(options) do
            local value = o[1]
            local item = UI.Check(r, o[2], function() return get(value) end, function(v) set(value, v) end)
            r.items[i] = item
        end
        r.OnWidth = function(w)
            local cw = math.floor(w / columns)
            for i, item in ipairs(r.items) do
                local col = (i - 1) % columns
                local row = math.floor((i - 1) / columns)
                item:ClearAllPoints()
                item:SetPoint("TOPLEFT", col * cw, -top - row * (T.rowHeight + 2))
                item:SetWidth(cw - 6)
                item.OnWidth(cw - 6)
            end
        end
        return r
    end

    ---------------------------------------------------------------------------
    -- Slider: label and value on top, track below. The < > buttons move it
    -- one step; clicking the value lets you type it.
    -- opts.format(value) -> text shown as the value
    ---------------------------------------------------------------------------
    function UI.Slider(parent, label, minV, maxV, step, get, set, opts)
        opts = opts or {}
        opts.label = label
        local fmt = opts.format
        local r = Row(parent, 34, opts)
        r.label = UI.Text(r, label)
        r.label:SetPoint("TOPLEFT")

        local value = CreateFrame("EditBox", nil, r)
        value:SetSize(70, 14)
        value:SetPoint("TOPRIGHT", 0, 1)
        value:SetFontObject(T.labelFont)
        value:SetJustifyH("RIGHT")
        value:SetAutoFocus(false)

        local s = CreateFrame("Slider", nil, r, "BackdropTemplate")
        s:SetOrientation("HORIZONTAL")
        s:SetPoint("TOPLEFT", 18, -17)
        s:SetPoint("TOPRIGHT", -18, -17)
        s:SetHeight(10)
        UI.Backdrop(s)
        local thumb = s:CreateTexture(nil, "OVERLAY")
        thumb:SetColorTexture(A[1], A[2], A[3], 1)
        thumb:SetSize(8, 12)
        s:SetThumbTexture(thumb)
        s:SetMinMaxValues(minV, maxV)
        s:SetValueStep(step)
        s:SetObeyStepOnDrag(true)

        local function Round(v)
            v = math.floor(v / step + 0.5) * step
            -- 4 decimals: drops float noise, keeps steps like 0.005
            if step < 1 then v = tonumber(("%.4f"):format(v)) end
            return math.min(maxV, math.max(minV, v))
        end
        local shown   -- the value on show (the track and the text)
        local function Show(v)
            shown = v
            value:SetText(fmt and fmt(v) or tostring(v))
        end
        local function Commit(v)
            v = Round(v)
            if v ~= get() then
                set(v)
                Changed()
            end
            s:SetValue(v)
            Show(v)
        end

        s:SetScript("OnValueChanged", function(_, v, user)
            v = Round(v)
            Show(v)
            if user and v ~= get() then set(v) end
        end)
        s:SetScript("OnMouseUp", Changed)
        -- no mouse wheel: it would catch the wheel meant to scroll the page
        -- (use the < > buttons, drag, or type the value)

        value:SetScript("OnEditFocusGained", function(self) self:SetText(tostring(get())) self:HighlightText() end)
        value:SetScript("OnEnterPressed", function(self)
            local n = tonumber(self:GetText())
            self:ClearFocus()
            if n then Commit(n) else Show(get()) end
        end)
        value:SetScript("OnEscapePressed", function(self) self:ClearFocus() Show(get()) end)
        value:SetScript("OnEditFocusLost", function() Show(Round(get() or minV)) end)

        local minus = UI.Button(r, "<", 14, 14, function() Commit((get() or minV) - step) end)
        minus:SetPoint("RIGHT", s, "LEFT", -3, 0)
        local plus = UI.Button(r, ">", 14, 14, function() Commit((get() or minV) + step) end)
        plus:SetPoint("LEFT", s, "RIGHT", 3, 0)

        r.Refresh = function()
            local v = Round(get() or minV)
            if v == shown then return end
            s:SetValue(v)   -- its OnValueChanged shows it
            Show(v)
        end
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Segmented control: a few exclusive options side by side
    -- options = { { value, label }, ... }
    ---------------------------------------------------------------------------
    function UI.Segmented(parent, label, options, get, set, opts)
        opts = opts or {}
        opts.label = label
        local top = label and -16 or 0
        local r = Row(parent, (label and 16 or 0) + 20, opts)
        if label then
            r.label = UI.Text(r, label)
            r.label:SetPoint("TOPLEFT")
        end
        r.buttons = {}
        for i, o in ipairs(options) do
            local b = UI.Button(r, o[2], 50, 20, function()
                set(o[1])
                r.Refresh()
                Changed()
            end)
            b.value = o[1]
            r.buttons[i] = b
        end
        r.OnWidth = function(w)
            local n = #r.buttons
            local bw = (w - (n - 1) * 2) / n
            for i, b in ipairs(r.buttons) do
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", (i - 1) * (bw + 2), top)
                b:SetWidth(bw)
            end
        end
        r.Refresh = function()
            local cur = get()
            for _, b in ipairs(r.buttons) do
                if b.value == cur then
                    b.borderColor = { A[1], A[2], A[3], 1 }
                    b:SetBackdropColor(A[1] * 0.3, A[2] * 0.3, A[3] * 0.3, 1)
                    b.text:SetTextColor(1, 1, 1)
                else
                    b.borderColor = T.border
                    b:SetBackdropColor(unpack(T.button))
                    b.text:SetTextColor(unpack(T.muted))
                end
                b:SetBackdropBorderColor(unpack(b.borderColor))
            end
        end
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Tiles: exclusive options shown as pictures (shapes, styles), each with
    -- its name under it, spread across the row.
    -- options = { { value, label, texture }, ... } or a function that returns
    -- it. texture: a file or an atlas; grey, and the brand color when picked.
    -- opts.size: the tile's side (default 40)
    -- opts.width, opts.height: a tile that is not square
    -- opts.draw(holder, value, picked): live tiles. Instead of a texture each
    --   tile shows what draw builds in holder (a frame filling the tile): a
    --   real sample such as a styled tooltip. Called on every refresh; keep
    --   what you build in holder and update it. Frames in it must not take
    --   the mouse, so the click reaches the tile. Tiles not picked are dimmed.
    ---------------------------------------------------------------------------
    local DIM = 0.55   -- live tiles not picked

    function UI.Tiles(parent, label, options, get, set, opts)
        opts = opts or {}
        opts.label = label
        local tw = opts.width or opts.size or 40
        local th = opts.height or opts.size or 40
        local draw = opts.draw
        local top = label and -16 or 0
        local r = Row(parent, (label and 16 or 0) + th + 18, opts)
        if label then
            r.label = UI.Text(r, label)
            r.label:SetPoint("TOPLEFT")
        end
        r.tiles = {}
        local width = 200

        local function List()
            return type(options) == "function" and options() or options
        end
        local function Paint(t, picked)
            local c = picked and A or T.muted
            t.borderColor = picked and { A[1], A[2], A[3], 1 } or T.border
            t:SetBackdropBorderColor(unpack(t.borderColor))
            if draw then
                t.holder:SetAlpha(picked and 1 or DIM)
            else
                t.pic:SetVertexColor(c[1], c[2], c[3], 1)
            end
            t.name:SetTextColor(unpack(picked and T.text or T.muted))
        end
        local function Tile(i)
            local t = r.tiles[i]
            if t then return t end
            t = CreateFrame("Button", nil, r, "BackdropTemplate")
            t:SetSize(tw, th)
            UI.Backdrop(t, T.field, T.border)
            t.pic = t:CreateTexture(nil, "ARTWORK")
            t.pic:SetPoint("TOPLEFT", 6, -6)
            t.pic:SetPoint("BOTTOMRIGHT", -6, 6)
            if draw then
                t.pic:Hide()
                t.holder = CreateFrame("Frame", nil, t)
                t.holder:SetPoint("TOPLEFT", 1, -1)
                t.holder:SetPoint("BOTTOMRIGHT", -1, 1)
                t.holder:SetFrameLevel(t:GetFrameLevel() + 1)
            end
            t.name = UI.Text(r, "")
            t.name:SetJustifyH("CENTER")
            t.name:SetWordWrap(false)
            t.name:SetPoint("TOP", t, "BOTTOM", 0, -3)
            t:SetScript("OnClick", function(self)
                set(self.value)
                r.Refresh()
                Changed()
            end)
            t:SetScript("OnEnter", function(self)
                Hover(self, true)
                if draw then self.holder:SetAlpha(1) end
            end)
            t:SetScript("OnLeave", function(self)
                Hover(self, false)
                if draw then self.holder:SetAlpha(self.value == get() and 1 or DIM) end
            end)
            r.tiles[i] = t
            return t
        end
        -- one cell per option, the tile in its middle
        local function Place()
            local n = #List()
            local cell = width / math.max(n, 1)
            for i = 1, n do
                local t = Tile(i)   -- the card can lay out before the first refresh
                t:ClearAllPoints()
                t:SetPoint("TOP", r, "TOPLEFT", cell * (i - 0.5), top)
                t.name:SetWidth(cell - 4)
            end
        end
        r.OnWidth = function(w)
            width = w
            Place()
        end
        r.Refresh = function()
            local list, cur = List(), get()
            for i, o in ipairs(list) do
                local t = Tile(i)
                t.value = o[1]
                t.name:SetText(o[2])
                if draw then
                    draw(t.holder, o[1], o[1] == cur)
                else
                    SetTextureOrAtlas(t.pic, o[3])
                end
                Paint(t, o[1] == cur)
                t:Show()
                t.name:Show()
            end
            for i = #list + 1, #r.tiles do
                r.tiles[i]:Hide()
                r.tiles[i].name:Hide()
            end
            Place()
        end
        return Register(r)
    end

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

    ---------------------------------------------------------------------------
    -- List: one widget for every list. A dark box that always shows `rows`
    -- rows (it does not shrink to its content) and scrolls when longer.
    --
    --   Row:  [box] [lead] Name ................ secondary  TAG  [x]
    --
    -- Every piece but the name is optional:
    --   opts.items()               -> the rows (already flattened, see groups)
    --   opts.label(item, i)        -> name text
    --   opts.off(item)             -> true: name dimmed (hidden / disabled item)
    --   opts.lead                  = "icon" | "swatch" | "dot"
    --   opts.icon(item)            -> texture             (lead = "icon")
    --   opts.color(item)           -> { r, g, b } or nil  (lead = "swatch"/"dot")
    --   opts.secondary(item)       -> grey text on the right (ID, count...)
    --   opts.tag(item)             -> text, { r, g, b }: short label in its own
    --                                 column (as wide as the longest, up to
    --                                 opts.tagWidth, default 90)
    --   opts.columns               = { name, secondary, tag }: column titles
    --                                 in a strip on top (adds height)
    --   opts.selected(item, i)     -> true for the selected row (returning the
    --                                 selected index also works)
    --   opts.onSelect(i, item)
    --   opts.checked(item)         -> true | false | "partial": check box on
    --                                 each row; on a group header "partial"
    --                                 shows a dash (some of the group);
    --                                 nil: no box on that row (the space
    --                                 stays, so the names line up)
    --   opts.onCheck(item, value)  without onSelect, a row click toggles too
    --   opts.onRemove(i, item)     red x on every row. The first click marks
    --                                 the row ("Click again to confirm", it
    --                                 wins the space over name and tag); the
    --                                 second removes it. A double click does
    --                                 not count; after 3 s it goes back.
    --                                 The addon keeps its own selection right.
    --   opts.canRemove(item)       -> false: no x on that row (built-in
    --                                 items, children of a group...)
    --   opts.confirmRemove = false x removes at once
    --   opts.onReorder(from, to)   rows can be dragged; the others slide
    --   opts.onDropOn(from, to)    with onReorder: rows can also be dropped
    --                                 on a row. While dragging, the other
    --                                 rows stay still: over the middle half
    --                                 of a row it lights up (drop on it);
    --                                 over its top or bottom quarter an
    --                                 accent line marks the gap (move there)
    --   opts.canDropOn(item, target) -> false: that row is not a target
    --   opts.indent(item)          -> levels (0 or nil: none): the row sits
    --                                 14 px in per level, with a thin elbow
    --                                 joining it to the row above (a part
    --                                 of the row above, like joined lines)
    --   opts.spell(item)           -> spell ID: spell tooltip on hover; Ctrl or
    --                                 Shift click with the chat open links it
    --   opts.link(item)            -> an item link: a modified click does what
    --                                 it does on a bag item (Shift: into the
    --                                 open chat, else the auction house
    --                                 search; Ctrl: try it on)
    --   opts.empty                 text shown when there are no rows (or a
    --                                 function that returns it)
    --   opts.rows                  visible rows (default 8)
    --   opts.rowHeight             default 20
    --   opts.decorate(row, item, i) extra pieces per row (row.name, alias
    --                                 row.text)
    -- Live lists (a feed of found things: auctions, loot...):
    --
    --   Row:  [icon] Name ......... secondary  cell  cell  TAG  [Action]
    --                sub line
    --
    --   opts.nameColor(item)       -> { r, g, b }: name color (item quality)
    --   opts.sub(item)             -> grey second line under the name (give
    --                                 the list a rowHeight of 30 or more)
    --   opts.iconSize              icon side (default 16)
    --   opts.iconBorder(item)      -> { r, g, b } or nil: 1 px frame around it
    --   opts.cells = { { title, width, text = fn(item), color = fn(item) or
    --                  { r, g, b } }, ... }: value columns, right-aligned,
    --                                 left to right after the secondary; the
    --                                 titles go in the columns strip.
    --                                 A cell with chart = fn(item) -> data
    --                                 (see UI.Chart) draws a small chart
    --                                 instead (a trend); height optional
    --   opts.tag(item)             a third return true draws the tag filled
    --                                 (a pill in its color, dark text)
    --   opts.action = { text = fn(item) -> label or nil (no button),
    --                   onClick(i, item), style = fn(item) -> "accent" or nil,
    --                   enabled = fn(item), width (default 56) }
    --                                 a button at the end of the row. Its
    --                                 click is a real mouse click (allowed
    --                                 for actions the game protects)
    --   opts.faded(item)           -> true: the row's texts dim (done, gone)
    --   opts.glow(item)            -> true: accent frame and a soft light
    --                                 from the left (the best one)
    --   opts.flash(item)           -> true: the row lights up once, the first
    --                                 time the list shows that item
    --   opts.tooltip(item, tip)    fills the tooltip (GameTooltip, owned and
    --                                 shown for you) when hovering the row
    -- Groups: rows { header = true, label, count, closed, off } open and
    -- close with a chevron (opts.onToggle(item) changes `closed`); the
    -- items under an open header follow it in items(). Opening and closing
    -- slides the rows.
    -- opts.richHeaders = true: a header is a full row too (a thing that
    -- opens to show its parts): label(), lead, secondary(), tag, check box,
    -- x and spell tooltip like any row, with the chevron in front. A header
    -- with leaf = true has nothing to open (no chevron).
    -- Texts that do not fit end in "..." and show whole on hover. The name
    -- keeps at least 80 px; the secondary takes at most 40% of the row.
    ---------------------------------------------------------------------------
    function UI.List(parent, opts)
        local h = opts.rowHeight or 20
        local shown = opts.rows or 8
        local hh = opts.columns and 18 or 0   -- column titles strip
        local r = Row(parent, shown * h + 2 + hh, opts)
        local box = CreateFrame("Frame", nil, r, "BackdropTemplate")
        box:SetAllPoints()
        UI.Backdrop(box, T.fieldDark, T.border)
        box:SetFrameLevel(r:GetFrameLevel())
        r:SetClipsChildren(true)   -- sliding rows stay inside

        local offset, lines = 0, {}
        local grouped = false
        local inset = 1                   -- right margin of the rows (12 with the scroll bar)
        local tagW = 0                    -- fits the longest tag (set on refresh)
        local rowW = 200                  -- width the card gives the list
        local RIGHT0 = opts.onRemove and 25 or 6   -- space kept for the x
        local MIN_NAME = 80
        local ICON = opts.iconSize or 16
        local CELLS = opts.cells or {}
        local ACT = opts.action
        local ACT_W = ACT and (ACT.width or 56) or 0
        local seen = setmetatable({}, { __mode = "k" })   -- items already flashed
        local function CellColor(c, item)
            local col = c.color
            if type(col) == "function" then col = col(item) end
            return col or T.text
        end
        local HEADER_X, ITEM_X = 22, 32   -- grouped rows sit 10 px in from their header
        local INDENT = 14                 -- one level of opts.indent
        local rowsNow = {}                -- the rows of the last refresh

        local function IsSelected(item, i)
            if not opts.selected then return false end
            local s = opts.selected(item, i)
            if type(s) == "number" then return s == i end
            return s and true or false
        end

        -- width of a text without limits; the measuring string sits in an
        -- invisible frame (its own alpha resets when its font changes)
        local meterHolder = CreateFrame("Frame", nil, r)
        meterHolder:SetSize(1, 1)
        meterHolder:SetPoint("TOPLEFT")
        meterHolder:SetAlpha(0)
        local meter = meterHolder:CreateFontString(nil, "OVERLAY", T.labelFont)
        meter:SetPoint("TOPLEFT")
        -- widths already measured: a refresh measures the tag of every item
        -- (the tag column fits the longest); emptied when it grows too big
        local widths, nWidths = {}, 0
        local function Measure(text)
            if not text or text == "" then return 0 end
            local w = widths[text]
            if w then return w end
            meter:SetText(text)
            w = math.ceil(meter:GetStringWidth())
            if nWidths >= 1000 then widths, nWidths = {}, 0 end
            widths[text], nWidths = w, nWidths + 1
            return w
        end

        -- column titles
        local cols
        if opts.columns then
            cols = CreateFrame("Frame", nil, r)
            cols:SetPoint("TOPLEFT", 1, -1)
            cols:SetPoint("TOPRIGHT", -1, -1)
            cols:SetHeight(hh)
            cols:SetFrameLevel(box:GetFrameLevel() + 2)
            local bg = cols:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, 0.04)
            local line = cols:CreateTexture(nil, "BORDER")
            line:SetPoint("BOTTOMLEFT")
            line:SetPoint("BOTTOMRIGHT")
            line:SetHeight(1)
            line:SetColorTexture(unpack(T.cardBorder))
            local grey = { 0.55, 0.55, 0.6 }
            cols.name = UI.Text(cols, opts.columns.name or "", T.labelFont, grey)
            cols.sec = UI.Text(cols, opts.columns.secondary or "", T.labelFont, grey)
            cols.sec:SetJustifyH("RIGHT")
            cols.tag = UI.Text(cols, opts.columns.tag or "", T.labelFont, grey)
            for _, fs in ipairs({ cols.name, cols.sec, cols.tag }) do fs:SetWordWrap(false) end
            cols.cells = {}
            for i, c in ipairs(CELLS) do
                local fs = UI.Text(cols, c[1] or "", T.labelFont, grey)
                fs:SetJustifyH("RIGHT")
                fs:SetWordWrap(false)
                cols.cells[i] = fs
            end
        end

        local bar = UI.ScrollBar(r, function(v)
            offset = v
            r.Refresh()
        end)
        bar:SetPoint("TOPRIGHT", -2, -2 - hh)
        bar:SetPoint("BOTTOMRIGHT", -2, 2)
        bar:SetFrameLevel(box:GetFrameLevel() + 6)
        r:EnableMouseWheel(true)
        r:SetScript("OnMouseWheel", function(_, d)
            if r.dragging then return end
            offset = offset - d
            r.Refresh()
        end)

        local empty = UI.Text(r, "", T.labelFont, T.muted)
        empty:SetPoint("LEFT", 12, -hh / 2)
        empty:SetPoint("RIGHT", -12, -hh / 2)
        empty:SetJustifyH("CENTER")
        empty:SetWordWrap(true)

        -- row slot i, moved down by `shift` pixels (animations)
        local function PlaceLine(line, i, shift)
            local y = -1 - hh - (i - 1) * h - (shift or 0)
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", 1, y)
            line:SetPoint("TOPRIGHT", -inset, y)
        end

        -- Opening or closing a group: each row starts where its item was
        -- (prevPos) and eases to its place; new rows come out from under
        -- their header and fade in.
        local prevPos, prevOffset, toggled = {}, 0, nil
        local slider = CreateFrame("Frame", nil, r)
        local function Slide(_, elapsed)
            local k = math.min(1, elapsed * 14)
            local busy = false
            for i, line in ipairs(lines) do
                if line:IsShown() and ((line.shift or 0) ~= 0 or line:GetAlpha() < 1) then
                    line.shift = line.shift - line.shift * k
                    if math.abs(line.shift) < 0.5 then line.shift = 0 end
                    line:SetAlpha(math.min(1, line:GetAlpha() + elapsed / 0.2))
                    PlaceLine(line, i, line.shift)
                    busy = true
                end
            end
            if not busy then slider:SetScript("OnUpdate", nil) end
        end

        -- remove: the row waiting for the second click. Same rules as the
        -- shared two-step click (TwoStep), but the armed state belongs to the
        -- item, not to a button: rows are reused while the list scrolls.
        local armed, armToken, armedAt = nil, 0, 0
        r:HookScript("OnHide", function() armed = nil end)

        -- Drag to reorder. The mouse is followed by hand from the press until
        -- the button is released (OnDragStart/Stop start late, so the row
        -- jumped, and a missed stop left it stuck).
        -- Plain lists: the other rows slide to show where the row will land.
        -- Lists with opts.onDropOn: the other rows stay still so each one can
        -- be reached. Over the middle half of a row, that row lights up (drop
        -- on it); over its top or bottom quarter, an accent line shows the gap
        -- the row will land in.
        local dragFrom, dragLine, grab, press
        local function CursorY()
            local _, cy = GetCursorPosition()
            return cy / r:GetEffectiveScale()
        end
        -- the dragged row's top, in pixels below the first visible row; with
        -- onDropOn it may go half a row past both ends (to reach the gaps
        -- before the first row and after the last)
        local function DragTop()
            local n = math.min(shown, #rowsNow - offset)
            local slack = opts.onDropOn and h / 2 or 0
            local y = (r:GetTop() - 1 - hh) - CursorY() - grab
            return math.max(-slack, math.min((n - 1) * h + slack, y))
        end
        local function DropIndex()
            local i = math.floor((DragTop() + h / 2) / h) + 1 + offset
            return math.max(1, math.min(#rowsNow, i))
        end
        -- where the dragged row lands: on (a row index to drop on) or to (the
        -- index it takes when moved), and gap (the entry it lands before)
        local function Target()
            if not opts.onDropOn then return nil, DropIndex() end
            local list = rowsNow   -- no refresh while dragging: the shown rows
            local n = #list
            local rel = (DragTop() + h / 2) / h
            local slot = math.floor(rel)
            local frac = rel - slot
            local idx = slot + 1 + offset
            local gap
            if idx < 1 + offset then
                gap = 1 + offset           -- above the first visible row
            elseif idx > n then
                gap = n + 1                -- below the last row
            else
                local target = list[idx]
                if frac >= 0.25 and frac <= 0.75 and idx ~= dragFrom
                    and not (type(target) == "table" and target.header)
                    and (not opts.canDropOn or opts.canDropOn(list[dragFrom], target)) then
                    return idx
                end
                gap = frac < 0.5 and idx or idx + 1
            end
            local to = gap > dragFrom and gap - 1 or gap
            return nil, math.max(1, math.min(n, to)), gap
        end
        local function DropMark(line, on)
            if on and not line.dropMark then
                line.dropMark = line:CreateTexture(nil, "ARTWORK")
                line.dropMark:SetAllPoints()
                line.dropMark:SetColorTexture(A[1], A[2], A[3], 0.3)
            end
            if line.dropMark then line.dropMark:SetShown(on) end
        end
        local gapMark
        local function GapMark(gap)
            if gap and not gapMark then
                gapMark = r:CreateTexture(nil, "OVERLAY")
                gapMark:SetHeight(2)
                gapMark:SetColorTexture(A[1], A[2], A[3], 1)
            end
            if not gapMark then return end
            gapMark:SetShown(gap ~= nil)
            if gap then
                local y = -1 - hh - (gap - 1 - offset) * h + 1
                gapMark:ClearAllPoints()
                gapMark:SetPoint("TOPLEFT", 6, y)
                gapMark:SetPoint("TOPRIGHT", -inset - 6, y)
            end
        end
        local function DragUpdate(elapsed)
            PlaceLine(dragLine, 1, DragTop())
            local on, to, gap = Target()
            if opts.onDropOn then
                GapMark(not on and to ~= dragFrom and gap or nil)
                for i, line in ipairs(lines) do
                    if line ~= dragLine and line:IsShown() then
                        DropMark(line, i + offset == on)
                        line.shift = 0
                        PlaceLine(line, i)
                    end
                end
                return
            end
            local k = math.min(1, elapsed * 14)
            for i, line in ipairs(lines) do
                if line ~= dragLine and line:IsShown() then
                    local idx = i + offset
                    local target = 0
                    if dragFrom < to and idx > dragFrom and idx <= to then target = -h
                    elseif dragFrom > to and idx >= to and idx < dragFrom then target = h end
                    line.shift = (line.shift or 0) + (target - (line.shift or 0)) * k
                    if math.abs(line.shift - target) < 0.5 then line.shift = target end
                    PlaceLine(line, i, line.shift)
                end
            end
        end
        local function StartDrag(line)
            grab = line:GetTop() - press.y   -- keeps the grab point: no jump
            dragFrom, dragLine = line.index, line
            r.dragging = true
            line:SetFrameLevel(box:GetFrameLevel() + 4)
            line.bg:SetColorTexture(A[1], A[2], A[3], 0.35)
        end
        local function FinishDrag()
            r:SetScript("OnUpdate", nil)
            press = nil
            if not r.dragging then return end
            local on, to = Target()
            local from, line = dragFrom, dragLine
            dragFrom, dragLine, r.dragging = nil, nil, nil
            line:SetFrameLevel(box:GetFrameLevel() + 2)
            line.justDropped = true   -- the click that follows the release is ignored
            for _, l in ipairs(lines) do
                l.shift = 0
                DropMark(l, false)
            end
            GapMark(nil)
            if on then
                opts.onDropOn(from, on)
            elseif to ~= from then
                opts.onReorder(from, to)
            end
            Changed()
            r.Refresh()
        end
        local function Watch(_, elapsed)
            if not IsMouseButtonDown("LeftButton") then FinishDrag() return end
            if not r.dragging then
                if math.abs(CursorY() - press.y) < 4 then return end
                StartDrag(press.line)
            end
            DragUpdate(elapsed)
        end

        local function Toggle(item, value)
            opts.onCheck(item, value)
            Changed()
        end

        local function NewLine(i)
            local line = CreateFrame("Button", nil, r)
            line:SetHeight(h)
            PlaceLine(line, i)
            line:SetFrameLevel(box:GetFrameLevel() + 2)
            line.bg = line:CreateTexture(nil, "BACKGROUND")
            line.bg:SetAllPoints()
            local hl = line:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.07)
            line.bar = line:CreateTexture(nil, "ARTWORK")
            line.bar:SetPoint("TOPLEFT")
            line.bar:SetPoint("BOTTOMLEFT")
            line.bar:SetWidth(2)
            line.bar:SetColorTexture(A[1], A[2], A[3], 1)
            -- faint line above a group header (not above the first row)
            line.sep = line:CreateTexture(nil, "BORDER")
            line.sep:SetPoint("TOPLEFT", 6, 0)
            line.sep:SetPoint("TOPRIGHT", -6, 0)
            line.sep:SetHeight(1)
            line.sep:SetColorTexture(1, 1, 1, 0.06)
            line.exp = NewChevron(line, { 0.55, 0.55, 0.6 })
            line.exp:SetPoint("LEFT", 6, 0)
            if opts.checked then
                local c = CreateFrame("Button", nil, line, "BackdropTemplate")
                c:SetSize(14, 14)
                c.borderColor = T.border
                UI.Backdrop(c, T.field)
                c.mark = NewTick(c, A)
                c:SetScript("OnEnter", function(self) Hover(self, true) end)
                c:SetScript("OnLeave", function(self) Hover(self, false) end)
                c:SetScript("OnClick", function(self)
                    local l = self:GetParent()
                    if l.item then Toggle(l.item, opts.checked(l.item) ~= true) end
                end)
                line.check = c
            end
            line.lead = line:CreateTexture(nil, "ARTWORK")
            line.name = UI.Text(line, "")
            line.name:SetWordWrap(false)
            line.sec = UI.Text(line, "", T.labelFont, T.muted)
            line.sec:SetJustifyH("RIGHT")
            line.sec:SetWordWrap(false)
            line.tag = UI.Text(line, "")
            line.tag:SetWordWrap(false)
            line.tagBg = line:CreateTexture(nil, "ARTWORK", nil, -1)
            line.tagBg:SetPoint("TOPLEFT", line.tag, "TOPLEFT", -4, 3)
            line.tagBg:SetPoint("BOTTOMLEFT", line.tag, "BOTTOMLEFT", -4, -3)
            line.tagBg:Hide()
            if opts.sub then
                line.sub = UI.Text(line, "", T.labelFont, T.muted)
                line.sub:SetWordWrap(false)
            end
            if opts.iconBorder then
                line.leadBorder = line:CreateTexture(nil, "BORDER")
                line.leadBorder:SetPoint("TOPLEFT", line.lead, "TOPLEFT", -1, 1)
                line.leadBorder:SetPoint("BOTTOMRIGHT", line.lead, "BOTTOMRIGHT", 1, -1)
            end
            line.cells = {}
            for i, c in ipairs(CELLS) do
                if c.chart then
                    line.cells[i] = UI.MiniChart(line, c.height or math.min(18, h - 6))
                else
                    local fs = UI.Text(line, "")
                    fs:SetJustifyH("RIGHT")
                    fs:SetWordWrap(false)
                    line.cells[i] = fs
                    if c.arrow then fs.arrow = NewTriangle(line) end
                end
            end
            if opts.glow then
                -- accent frame plus a light that fades out to the right
                line.light = line:CreateTexture(nil, "BACKGROUND", nil, 1)
                line.light:SetAllPoints()
                Gradient(line.light, "HORIZONTAL", A, 0.25, 0)
                line.frame = CreateFrame("Frame", nil, line, "BackdropTemplate")
                line.frame:SetAllPoints()
                line.frame:SetBackdrop({ edgeFile = FLAT, edgeSize = 1 })
                line.frame:SetBackdropBorderColor(A[1], A[2], A[3], 1)
            end
            if opts.flash then
                line.flashTex = line:CreateTexture(nil, "BACKGROUND", nil, 2)
                line.flashTex:SetAllPoints()
                line.flashTex:SetColorTexture(A[1], A[2], A[3], 1)
                line.flashTex:SetAlpha(0)
            end
            if ACT then
                line.act = UI.Button(line, "", ACT_W, math.min(22, h - 4), function(self)
                    local l = self:GetParent()
                    if not l.item or (ACT.enabled and not ACT.enabled(l.item)) then return end
                    ACT.onClick(l.index, l.item)
                    Changed()
                end)
                line.act:SetPoint("RIGHT", -RIGHT0, 0)
            end

            if opts.onRemove then
                line.remove = UI.Button(line, "x", 16, 16, function(self)
                    local l = self:GetParent()
                    if not l.item then return end
                    -- a double click is not a confirmation
                    if armed == l.item and GetTime() - armedAt < DOUBLE_CLICK then return end
                    if opts.confirmRemove ~= false and armed ~= l.item then
                        armed, armedAt = l.item, GetTime()
                        armToken = armToken + 1
                        local mine = armToken
                        C_Timer.After(CONFIRM_TIME, function()
                            if armToken == mine and armed then
                                armed = nil
                                r.Refresh()
                            end
                        end)
                        r.Refresh()
                        return
                    end
                    armed = nil
                    opts.onRemove(l.index, l.item)
                    Changed()
                end)
                line.remove.text:SetTextColor(unpack(T.danger))
                line.remove:SetPoint("RIGHT", -3, 0)
            end

            line:SetScript("OnClick", function(self)
                local item = self.item
                if self.justDropped then
                    self.justDropped = nil
                    return
                end
                if not item then return end
                -- an item row: a modified click as on a bag item
                local link = opts.link and IsModifiedClick() and not (type(item) == "table" and item.header)
                    and opts.link(item)
                if link and HandleModifiedItemClick(link) then return end
                -- a spell row, modified click with the chat open: its link
                local id = opts.spell and not (type(item) == "table" and item.header) and opts.spell(item)
                if id and (IsControlKeyDown() or IsShiftKeyDown()) and ChatFrameUtil
                    and ChatFrameUtil.GetActiveWindow() then
                    local link = C_Spell.GetSpellLink(id)
                    if link then ChatFrameUtil.InsertLink(link) end
                    return
                end
                if type(item) == "table" and item.header then
                    if item.leaf then return end
                    toggled = item   -- the next refresh slides the rows
                    if opts.onToggle then opts.onToggle(item) end
                    Changed()
                elseif opts.onSelect then
                    opts.onSelect(self.index, item)
                    Changed()
                elseif opts.checked then
                    local state = opts.checked(item)
                    if state ~= nil then Toggle(item, state ~= true) end
                end
            end)
            -- tooltip: the spell, and the full texts when they were cut
            line:SetScript("OnEnter", function(self)
                if not self.item then return end
                if opts.tooltip and not (type(self.item) == "table" and self.item.header and not opts.richHeaders) then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    opts.tooltip(self.item, GameTooltip)
                    GameTooltip:Show()
                    return
                end
                local id = (not (type(self.item) == "table" and self.item.header) or opts.richHeaders) and opts.spell and opts.spell(self.item)
                if not id and not self.cut then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if id then
                    GameTooltip:SetSpellByID(id)
                else
                    GameTooltip:SetText(self.fullName or "", 1, 1, 1)
                end
                if self.cut and self.fullSec and self.fullSec ~= "" then
                    GameTooltip:AddLine(self.fullSec, T.muted[1], T.muted[2], T.muted[3], true)
                end
                GameTooltip:Show()
            end)
            line:SetScript("OnLeave", function() GameTooltip:Hide() end)
            if opts.onReorder then
                line:SetScript("OnMouseDown", function(self, button)
                    self.justDropped = nil
                    if button ~= "LeftButton" or not self.item or (type(self.item) == "table" and self.item.header) then return end
                    press = { line = self, y = CursorY() }
                    r:SetScript("OnUpdate", Watch)
                end)
                line:SetScript("OnMouseUp", function()
                    if press or r.dragging then FinishDrag() end
                end)
            end
            lines[i] = line
            return line
        end

        -- check box at x; returns where the next piece starts (a row without
        -- a box keeps its space, so the names line up)
        local function PaintCheck(line, item, x)
            local c = line.check
            if not c then return x end
            local state = opts.checked(item)
            c:SetShown(state ~= nil)
            c:ClearAllPoints()
            c:SetPoint("LEFT", x, 0)
            c.mark:SetPartial(state == "partial")
            c.mark:SetShown(state and true or false)
            return x + 14 + 6
        end

        -- Shares the row from the right: [x], tag column, secondary (up to
        -- 40%, never leaving the name under MIN_NAME), then the name.
        -- doomed (waiting for the second click on x): the message wins, the
        -- tag hides and the name gives up the space the message needs.
        local function Fit(line, nameX, secText, tagText, doomed, cellsOn)
            local W = rowW - 1 - inset
            local right = RIGHT0
            if ACT then right = right + ACT_W + 8 end
            line.tag:ClearAllPoints()
            line.tag:SetPoint("RIGHT", -right, 0)
            line.tag:SetWidth(math.max(1, tagW))
            line.tag:SetText(doomed and "" or (tagText or ""))
            if line.tagBg:IsShown() then line.tagBg:SetWidth(Measure(tagText) + 8) end
            if tagW > 0 and not doomed then right = right + tagW + 8 end
            for i = #CELLS, 1, -1 do
                local fs, c = line.cells[i], CELLS[i]
                fs:ClearAllPoints()
                fs:SetPoint("RIGHT", -right, 0)
                fs:SetWidth(c[2] or 50)
                fs:SetShown(cellsOn and not doomed)
                if fs.arrow and not fs:IsShown() then fs.arrow:Hide() end
                if cellsOn and not doomed then right = right + (c[2] or 50) + 8 end
            end

            local sw = Measure(secText)
            local avail = W - right - nameX - 8
            local secW
            if doomed then
                secW = math.min(sw, math.max(0, avail))
            else
                secW = math.min(sw, math.max(0, math.min(math.floor(W * 0.4), avail - MIN_NAME)))
            end
            line.sec:ClearAllPoints()
            line.sec:SetPoint("RIGHT", -right, 0)
            line.sec:SetWidth(math.max(1, secW))
            line.sec:SetText(secText or "")
            line.sec:SetShown(secW > 0)
            if secW > 0 then right = right + secW + 8 end

            local nw = W - right - nameX
            local subOn = line.sub and line.sub:GetText() ~= nil and line.sub:GetText() ~= ""
            line.name:ClearAllPoints()
            line.name:SetPoint("LEFT", nameX, subOn and 6 or 0)
            line.name:SetWidth(math.max(1, nw))
            line.name:SetShown(nw >= 12)
            if line.sub then
                line.sub:ClearAllPoints()
                line.sub:SetPoint("LEFT", nameX, -7)
                line.sub:SetWidth(math.max(1, nw))
                line.sub:SetShown(subOn and nw >= 12)
            end
            line.fullName, line.fullSec = line.name:GetText(), secText
            line.cut = Measure(line.fullName) > nw or sw > secW
        end

        -- Group headers are structure, not state: same small font as the
        -- rows and neutral colors (the accent is for selection and checks);
        -- the chevron, the separator and the indent carry the hierarchy.
        -- faded rows: every text and the icon dim (the action stays readable)
        local function SetDim(line, a)
            line.name:SetAlpha(a)
            line.sec:SetAlpha(a)
            line.tag:SetAlpha(a)
            line.tagBg:SetAlpha(a)
            line.lead:SetAlpha(a)
            if line.sub then line.sub:SetAlpha(a) end
            if line.leadBorder then line.leadBorder:SetAlpha(a) end
            for _, fs in ipairs(line.cells) do fs:SetAlpha(a) end
        end

        local function PaintHeader(line, item)
            SetDim(line, 1)
            line.bg:SetColorTexture(1, 1, 1, 0)
            line.sep:SetShown(line.index > 1)
            line.bar:Hide()
            line.lead:Hide()
            -- animated only when this same group was toggled (not when the
            -- row slot now shows another group)
            local same = line.expItem == item
            line.expItem = item
            line.exp:SetOpen(not item.closed, same)
            line.exp:Show()
            line.name:SetText(item.label or "")
            if item.off then line.name:SetTextColor(0.45, 0.45, 0.45)
            else line.name:SetTextColor(0.85, 0.85, 0.88) end
            line.sec:SetTextColor(0.5, 0.5, 0.55)
            line.tagBg:Hide()
            if line.sub then line.sub:SetText("") end
            if line.leadBorder then line.leadBorder:Hide() end
            if line.act then line.act:Hide() end
            if line.light then line.light:Hide() line.frame:Hide() end
            if line.flashTex then line.flashTex:SetAlpha(0) line:SetScript("OnUpdate", nil) end
            Fit(line, PaintCheck(line, item, HEADER_X), item.count, nil, false)
            if line.remove then line.remove:Hide() end
        end

        -- the row lights up and fades out once
        local FLASH_TIME = 1.5
        local function FlashStep(line, elapsed)
            line.flashLeft = line.flashLeft - elapsed
            if line.flashLeft <= 0 then
                line.flashTex:SetAlpha(0)
                line:SetScript("OnUpdate", nil)
            else
                line.flashTex:SetAlpha(0.35 * line.flashLeft / FLASH_TIME)
            end
        end

        -- a row; with opts.richHeaders also a group header (chevron in front)
        local function PaintItem(line, item, i)
            local head = type(item) == "table" and item.header
            local on = IsSelected(item, i)
            local doomed = armed == item
            if doomed then
                line.bg:SetColorTexture(T.danger[1], T.danger[2], T.danger[3], 0.15)
            else
                line.bg:SetColorTexture(A[1], A[2], A[3], on and 0.22 or 0)
            end
            line.bar:SetShown(on)
            if head then
                local same = line.expItem == item
                line.expItem = item
                line.exp:SetOpen(not item.closed, same)
                line.exp:SetShown(not item.leaf)
                line.sep:SetShown(line.index > 1)
            else
                line.exp:Hide()
                line.sep:Hide()
            end
            local x = head and HEADER_X or (grouped and ITEM_X or 8)
            -- indent: the row moves in, a thin elbow joins it to the row
            -- above; it goes on down when the next row is indented too
            local level = not head and opts.indent and opts.indent(item) or 0
            if level > 0 then
                if not line.elbowV then
                    line.elbowV = line:CreateTexture(nil, "ARTWORK")
                    line.elbowH = line:CreateTexture(nil, "ARTWORK")
                    line.elbowV:SetWidth(1)
                    line.elbowH:SetHeight(1)
                end
                local ex = x + (level - 1) * INDENT + 7   -- under the box of the row above
                local v, hz = line.elbowV, line.elbowH
                v:SetColorTexture(T.muted[1], T.muted[2], T.muted[3], 0.5)
                hz:SetColorTexture(T.muted[1], T.muted[2], T.muted[3], 0.5)
                local nextItem = rowsNow[i + 1]
                local goesOn = nextItem and not (type(nextItem) == "table" and nextItem.header)
                    and (opts.indent(nextItem) or 0) >= level
                v:ClearAllPoints()
                v:SetPoint("TOPLEFT", ex, 0)
                if goesOn then
                    v:SetPoint("BOTTOMLEFT", ex, 0)
                else
                    v:SetPoint("BOTTOMLEFT", line, "LEFT", ex, 0)
                end
                hz:ClearAllPoints()
                hz:SetPoint("LEFT", ex, 0)
                hz:SetWidth(INDENT - 9)
                x = x + level * INDENT
            end
            if line.elbowV then
                line.elbowV:SetShown(level > 0)
                line.elbowH:SetShown(level > 0)
            end
            x = PaintCheck(line, item, x)
            local lead = line.lead
            lead:ClearAllPoints()
            lead:SetTexCoord(0, 1, 0, 1)
            if line.leadBorder then line.leadBorder:Hide() end
            if opts.lead == "icon" then
                lead:SetSize(ICON, ICON)
                lead:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                lead:SetTexture(opts.icon(item) or 134400)
                lead:SetPoint("LEFT", x, 0)
                lead:Show()
                local edge = line.leadBorder and opts.iconBorder(item)
                if edge then
                    line.leadBorder:SetColorTexture(edge[1], edge[2], edge[3], 1)
                    line.leadBorder:Show()
                end
                x = x + ICON + 6
            elseif opts.lead == "swatch" or opts.lead == "dot" then
                local s = opts.lead == "swatch" and 8 or 6
                local c = opts.color(item)
                lead:SetSize(s, s)
                lead:SetPoint("LEFT", x + (8 - s) / 2, 0)
                if c then lead:SetColorTexture(c[1], c[2], c[3], 1) end
                lead:SetShown(c ~= nil)
                x = x + 8 + 6
            else
                lead:Hide()
            end
            line.name:SetText(opts.label(item, i) or "")
            if opts.off and opts.off(item) then line.name:SetTextColor(0.45, 0.45, 0.45)
            else line.name:SetTextColor(unpack(opts.nameColor and opts.nameColor(item) or T.text, 1, 3)) end
            if line.sub then line.sub:SetText(opts.sub(item) or "") end
            for k, c in ipairs(CELLS) do
                local fs = line.cells[k]
                if c.chart then
                    fs:SetData(c.chart(item))
                else
                    fs:SetText(c.text and c.text(item) or "")
                    local cc = CellColor(c, item)
                    fs:SetTextColor(unpack(cc, 1, 3))
                    if fs.arrow then
                        -- the triangle sits just before the right-aligned text
                        fs.arrow:ClearAllPoints()
                        fs.arrow:SetPoint("RIGHT", fs, "RIGHT", -fs:GetStringWidth() - 3, 0)
                        fs.arrow:SetVertexColor(cc[1], cc[2], cc[3])
                        fs.arrow:SetDirection(fs:IsShown() and c.arrow(item) or nil)
                    end
                end
            end
            local secText
            if doomed then
                secText = S("confirm")
                line.sec:SetTextColor(unpack(T.danger))
            else
                secText = opts.secondary and opts.secondary(item) or ""
                line.sec:SetTextColor(unpack(T.muted))
            end
            local tagText, tagColor, filled
            if opts.tag then tagText, tagColor, filled = opts.tag(item) end
            filled = filled and tagText and tagText ~= "" and not doomed
            if filled then
                local c = tagColor or A
                line.tagBg:SetColorTexture(c[1], c[2], c[3], 1)
                line.tag:SetTextColor(0.05, 0.05, 0.06)
            else
                line.tag:SetTextColor(unpack(tagColor or T.muted))
            end
            line.tagBg:SetShown(filled and true or false)
            Fit(line, x, secText, tagText, doomed, true)
            if line.remove then
                local b = line.remove
                b.borderColor = doomed and { T.danger[1], T.danger[2], T.danger[3], 1 } or T.border
                b:SetBackdropBorderColor(unpack(b.borderColor))
                b:SetShown(not opts.canRemove or opts.canRemove(item) and true or false)
            end
            if line.act then
                local b = line.act
                local text = not doomed and ACT.text(item)
                if text then
                    b.text:SetText(text)
                    local style = ACT.style and ACT.style(item) or "plain"
                    if b.style ~= style then
                        b.style = style
                        StyleButton(b, style)
                    end
                    UI.SetEnabled(b, not ACT.enabled or ACT.enabled(item) and true or false)
                end
                b:SetShown(text and true or false)
            end
            -- faded: every text and the icon dim; the action stays readable
            SetDim(line, opts.faded and opts.faded(item) and 0.45 or 1)
            if line.light then
                local hot = opts.glow(item) and not doomed
                line.light:SetShown(hot)
                line.frame:SetShown(hot)
            end
            if line.flashTex then
                if line.flashItem ~= item then
                    line.flashItem = item
                    line.flashTex:SetAlpha(0)
                    line:SetScript("OnUpdate", nil)
                end
                if not seen[item] and opts.flash(item) then
                    seen[item] = true
                    line.flashLeft = FLASH_TIME
                    line:SetScript("OnUpdate", FlashStep)
                end
            end
            if opts.decorate then opts.decorate(line, item, i) end
        end

        r.OnWidth = function(w)
            empty:SetWidth(w - 24)
            if w ~= rowW then
                rowW = w
                r.Refresh()
            end
        end

        r.Refresh = function()
            if r.dragging then return end
            local list = opts.items() or {}
            rowsNow = list
            local n = #list
            local maxOff = math.max(0, n - shown)
            offset = math.max(0, math.min(offset, maxOff))
            bar:SetRange(maxOff, n > 0 and shown / n or 1)
            bar:SetPos(offset)
            grouped = false
            for _, item in ipairs(list) do
                if type(item) == "table" and item.header then grouped = true break end
            end
            inset = maxOff > 0 and 12 or 1
            if opts.tag then
                local w = Measure(opts.columns and opts.columns.tag)
                for _, item in ipairs(list) do
                    if not (type(item) == "table" and item.header) then w = math.max(w, Measure((opts.tag(item)))) end
                end
                tagW = math.min(w, opts.tagWidth or 90)
            end
            if cols then
                -- titles over their columns (the rows narrow with the scroll bar)
                local nameX = grouped and ITEM_X or 8
                if opts.checked then nameX = nameX + 20 end
                if opts.lead == "icon" then nameX = nameX + ICON + 6
                elseif opts.lead then nameX = nameX + 14 end
                local right = RIGHT0 + inset - 1
                if ACT then right = right + ACT_W + 8 end
                cols.tag:ClearAllPoints()
                cols.tag:SetPoint("RIGHT", -right, 0)
                cols.tag:SetWidth(math.max(1, tagW))
                if tagW > 0 then right = right + tagW + 8 end
                for i = #CELLS, 1, -1 do
                    local fs, cw = cols.cells[i], CELLS[i][2] or 50
                    fs:ClearAllPoints()
                    fs:SetPoint("RIGHT", -right, 0)
                    fs:SetWidth(cw)
                    right = right + cw + 8
                end
                local secW = math.min(Measure(cols.sec:GetText()), math.floor((rowW - 2) * 0.4))
                cols.sec:ClearAllPoints()
                cols.sec:SetPoint("RIGHT", -right, 0)
                cols.sec:SetWidth(math.max(1, secW))
                cols.sec:SetShown(secW > 0)
                if secW > 0 then right = right + secW + 8 end
                cols.name:ClearAllPoints()
                cols.name:SetPoint("LEFT", nameX, 0)
                cols.name:SetPoint("RIGHT", -right, 0)
            end
            -- after a group was opened or closed: where each row starts sliding
            local slide = toggled
            toggled = nil
            local headerSlot = slide and ((prevPos[slide] or 1) - prevOffset)
            local moving = false
            for i = 1, shown do
                local line = lines[i] or NewLine(i)
                local idx = i + offset
                local item = list[idx]
                line.item, line.index = item, idx
                if item then
                    line.shift = 0
                    line:SetAlpha(1)
                    if slide then
                        local old = prevPos[item]
                        if old then
                            line.shift = (old - prevOffset - i) * h
                        else
                            line.shift = (headerSlot - i) * h
                            line:SetAlpha(0)
                        end
                        line.shift = math.max(-shown * h, math.min(shown * h, line.shift))
                        if line.shift ~= 0 or line:GetAlpha() < 1 then moving = true end
                    end
                    PlaceLine(line, i, line.shift)
                    if type(item) == "table" and item.header and not opts.richHeaders then PaintHeader(line, item)
                    else PaintItem(line, item, idx) end
                    line:Show()
                else
                    line:Hide()
                end
            end
            if n == 0 then
                local e = opts.empty
                if type(e) == "function" then e = e() end
                empty:SetText(e or "")
            end
            empty:SetShown(n == 0)
            slider:SetScript("OnUpdate", moving and Slide or nil)
            prevPos, prevOffset = {}, offset
            for i, item in ipairs(list) do prevPos[item] = i end
        end
        return Register(r)
    end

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

        function card:Add(w)
            w:SetParent(self)
            table.insert(self.rows, w)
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
        bar:SetScript("OnClick", function()
            card.animFrom, card.animT = card:GetHeight(), 0
            store[key] = not Folded()
            card:SetScript("OnUpdate", function(self, elapsed)
                self.animT = self.animT + elapsed
                if self.animT >= FOLD_TIME then
                    self.animFrom = nil
                    self:SetScript("OnUpdate", nil)
                end
                Relayout()
            end)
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
                local t = math.min(1, self.animT / FOLD_TIME)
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
                head.text = UI.Text(head, label, T.titleFont, { 0.85, 0.85, 0.88 })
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
    -- gap as between cards. Returns leftPage, rightPage.
    ---------------------------------------------------------------------------
    function UI.Split(parent, leftWidth)
        local left = CreateFrame("Frame", nil, parent)
        left:SetPoint("TOPLEFT")
        left:SetPoint("BOTTOMLEFT")
        left:SetWidth(leftWidth)
        local right = CreateFrame("Frame", nil, parent)
        right:SetPoint("TOPLEFT", left, "TOPRIGHT", T.cardGap, 0)
        right:SetPoint("BOTTOMRIGHT")
        return UI.Page(left, 1), UI.Page(right, 1)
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

    ---------------------------------------------------------------------------
    -- Steps: the steps of a guided setup in order, the current one lit.
    -- list = { { key, label }, ... }; get() -> current key; set(key) when the
    -- user clicks a step. Steps before the current one show a tick and can
    -- be clicked to go back; later ones only with opts.free = true.
    ---------------------------------------------------------------------------
    function UI.Steps(parent, list, get, set, opts)
        opts = opts or {}
        local r = Row(parent, 20, opts)
        r.steps = {}
        for i, s in ipairs(list) do
            local b = CreateFrame("Button", nil, r)
            b:SetHeight(20)
            b.key = s[1]
            b.box = CreateFrame("Frame", nil, b, "BackdropTemplate")
            b.box:SetSize(18, 18)
            b.box:SetPoint("LEFT")
            UI.Backdrop(b.box, T.field, T.border)
            b.num = UI.Text(b.box, tostring(i))
            b.num:SetPoint("CENTER", 0, 0)
            b.num:SetJustifyH("CENTER")
            b.tick = NewTick(b.box, T.text)
            b.label = UI.Text(b, s[2], T.titleFont)
            b.label:SetPoint("LEFT", b.box, "RIGHT", 8, 0)
            b.label:SetWordWrap(false)
            b.line = r:CreateTexture(nil, "ARTWORK")
            b.line:SetHeight(1)
            b:SetScript("OnClick", function(self)
                if not self.enabled then return end
                set(self.key)
                r.Refresh()
                Changed()
            end)
            b:SetScript("OnEnter", function(self)
                if self.enabled then
                    self.label:SetTextColor(unpack(T.text))
                    self.box:SetBackdropBorderColor(A[1], A[2], A[3], 1)
                end
            end)
            b:SetScript("OnLeave", function() r.Refresh() end)
            r.steps[i] = b
        end
        -- one cell per step; a line joins each label to the next step
        r.OnWidth = function(w)
            local n = #r.steps
            local cell = w / math.max(n, 1)
            for i, b in ipairs(r.steps) do
                b:ClearAllPoints()
                b:SetPoint("LEFT", r, "LEFT", (i - 1) * cell, 0)
                local labelW = math.max(1, math.min(b.label:GetStringWidth(), cell - 26 - (i < n and 30 or 0)))
                b.label:SetWidth(labelW)
                b:SetWidth(26 + labelW)
                b.line:ClearAllPoints()
                if i < n then
                    b.line:SetPoint("LEFT", b, "RIGHT", 10, 0)
                    b.line:SetPoint("RIGHT", r, "LEFT", i * cell - 10, 0)
                    b.line:Show()
                else
                    b.line:Hide()
                end
            end
        end
        r.Refresh = function()
            local cur, at = get(), 1
            for i, b in ipairs(r.steps) do
                if b.key == cur then at = i end
            end
            for i, b in ipairs(r.steps) do
                local done, now = i < at, i == at
                b.enabled = done or (opts.free and not now) or false
                if done then
                    b.box:SetBackdropColor(A[1], A[2], A[3], 1)
                    b.box:SetBackdropBorderColor(A[1], A[2], A[3], 1)
                    b.label:SetTextColor(0.85, 0.85, 0.88)
                elseif now then
                    b.box:SetBackdropColor(A[1] * 0.3, A[2] * 0.3, A[3] * 0.3, 1)
                    b.box:SetBackdropBorderColor(A[1], A[2], A[3], 1)
                    b.label:SetTextColor(unpack(T.text))
                else
                    b.box:SetBackdropColor(unpack(T.field))
                    b.box:SetBackdropBorderColor(unpack(T.border))
                    b.label:SetTextColor(unpack(T.muted))
                end
                b.num:SetTextColor(unpack(now and T.text or T.muted))
                b.num:SetShown(not done)
                b.tick:SetShown(done)
                if done then b.line:SetColorTexture(A[1], A[2], A[3], 0.6)
                else b.line:SetColorTexture(1, 1, 1, 0.12) end
            end
        end
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Progress: a label, a text on the right and a bar under them that eases
    -- to its value. get() -> value (0 to 1), text (optional, on the right).
    --   opts.color   bar color { r, g, b } (default the accent)
    -- The bar slides forward; going back (a new run) it jumps. For a value
    -- that changes often call row.Refresh() alone, not UI.RefreshAll().
    ---------------------------------------------------------------------------
    function UI.Progress(parent, label, get, opts)
        opts = opts or {}
        opts.label = label
        local r = Row(parent, T.rowHeight + 12, opts)
        r.value = UI.Text(r, "", T.labelFont, T.muted)
        r.value:SetPoint("TOPRIGHT", 0, -2)
        r.value:SetJustifyH("RIGHT")
        r.value:SetWordWrap(false)
        r.label = UI.Text(r, label)
        r.label:SetPoint("TOPLEFT", 0, -2)
        r.label:SetPoint("RIGHT", r.value, "LEFT", -8, 0)
        r.label:SetWordWrap(false)
        local track = CreateFrame("Frame", nil, r, "BackdropTemplate")
        track:SetPoint("BOTTOMLEFT")
        track:SetPoint("BOTTOMRIGHT")
        track:SetHeight(8)
        UI.Backdrop(track, T.fieldDark, T.border)
        local fill = track:CreateTexture(nil, "ARTWORK")
        fill:SetPoint("TOPLEFT", 1, -1)
        fill:SetPoint("BOTTOMLEFT", 1, 1)
        local c = opts.color or A
        fill:SetColorTexture(c[1], c[2], c[3], 1)
        local shown, goal = 0, 0
        local function Paint()
            local w = (track:GetWidth() - 2) * shown
            fill:SetWidth(math.max(1, w))
            fill:SetShown(w >= 1)
        end
        local function Ease(_, elapsed)
            shown = shown + (goal - shown) * math.min(1, elapsed * 8)
            if math.abs(goal - shown) < 0.002 then
                shown = goal
                track:SetScript("OnUpdate", nil)
            end
            Paint()
        end
        track:SetScript("OnSizeChanged", Paint)
        r.Refresh = function()
            local v, text = get()
            goal = math.max(0, math.min(1, v or 0))
            r.value:SetText(text or "")
            if goal < shown or not r:IsVisible() then
                shown = goal
                track:SetScript("OnUpdate", nil)
                Paint()
            else
                track:SetScript("OnUpdate", Ease)
            end
        end
        return Register(r)
    end

    ---------------------------------------------------------------------------
    -- Stats: big numbers side by side, sharing the row width, each with a
    -- small label over it (totals of a session: gold, kills, deals).
    -- list = { { label, get, color }, ... }: get() -> the shown text;
    -- color = { r, g, b } or a function returning it (default white).
    -- A value that changes lights up in the accent and fades back. For values
    -- that change often call row.Refresh() alone, not UI.RefreshAll().
    ---------------------------------------------------------------------------
    local STAT_FLASH = 0.8
    local function StatStep(t, elapsed)
        t.flash = t.flash - elapsed / STAT_FLASH
        local b = t.base
        if t.flash <= 0 then
            t.flash = nil
            t.value:SetTextColor(b[1], b[2], b[3])
            t:SetScript("OnUpdate", nil)
            return
        end
        local k = t.flash
        t.value:SetTextColor(b[1] + (A[1] - b[1]) * k, b[2] + (A[2] - b[2]) * k, b[3] + (A[3] - b[3]) * k)
    end

    function UI.Stats(parent, list, opts)
        local r = Row(parent, 44, opts)
        local font = _G[T.labelFont] or GameFontHighlightSmall
        local file = font:GetFont() or STANDARD_TEXT_FONT
        r.tiles = {}
        for i, def in ipairs(list) do
            local t = CreateFrame("Frame", nil, r, "BackdropTemplate")
            t:SetHeight(44)
            UI.Backdrop(t, T.fieldDark, T.cardBorder)
            t.label = UI.Text(t, def[1], T.labelFont, T.muted)
            t.label:SetPoint("TOPLEFT", 8, -6)
            t.label:SetPoint("TOPRIGHT", -8, -6)
            t.label:SetWordWrap(false)
            t.value = t:CreateFontString(nil, "OVERLAY")
            t.value:SetFont(file, 17, "")
            t.value:SetPoint("BOTTOMLEFT", 8, 6)
            t.value:SetPoint("BOTTOMRIGHT", -8, 6)
            t.value:SetJustifyH("LEFT")
            t.value:SetWordWrap(false)
            t.def = def
            r.tiles[i] = t
        end
        r.OnWidth = function(w)
            local n = #r.tiles
            local tw = (w - (n - 1) * 6) / n
            for i, t in ipairs(r.tiles) do
                t:ClearAllPoints()
                t:SetPoint("LEFT", (i - 1) * (tw + 6), 0)
                t:SetWidth(tw)
            end
        end
        r.Refresh = function()
            for _, t in ipairs(r.tiles) do
                local text = t.def[2]() or ""
                local c = t.def[3]
                if type(c) == "function" then c = c() end
                t.base = c or T.text
                if t.text ~= nil and text ~= t.text and t:IsVisible() then
                    t.flash = 1
                    t:SetScript("OnUpdate", StatStep)
                end
                t.text = text
                t.value:SetText(text)
                if not t.flash then t.value:SetTextColor(t.base[1], t.base[2], t.base[3]) end
            end
        end
        return Register(r)
    end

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
        UI.Backdrop(m, { A[1] * 0.3, A[2] * 0.3, A[3] * 0.3, 0.75 }, { A[1], A[2], A[3], 1 })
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
        local subtitle = UI.Text(header, "", T.labelFont, { 0.6, 0.64, 0.71 })
        subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
        function win:SetSubtitle(text) subtitle:SetText(text or "") end

        local close = UI.Button(header, "X", 22, 20, function() win:Hide() end)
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
                        b:SetBackdropColor(A[1] * 0.3, A[2] * 0.3, A[3] * 0.3, 1)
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
                nb.text:SetTextColor(unpack(on and T.text or { 0.85, 0.85, 0.88 }))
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

    ---------------------------------------------------------------------------
    -- Profile cards: the same profile page in every addon.
    --
    -- UI.ShareCard(page, col, opts): export / import of one profile.
    --   opts.tag      text before the ":" of an export ("MYADDON1")
    --   opts.name     addon name, for "This is not a <name> profile."
    --   opts.get()    -> the table to export
    --   opts.set(t)   puts an imported table in place (the text is already
    --                 read: t is plain data). Return false, message to refuse it.
    --   opts.ask      question before importing (default: replaceAsk)
    --   opts.height   height of the text box (160)
    --
    -- UI.ProfileCards(page, opts): "This character" and "Copy and reset" in
    -- column opts.col (1), "Share" in opts.shareCol (2; false = none).
    --   opts.names()        -> sorted list of profile names
    --   opts.current()      -> the profile in use
    --   opts.use(name)      makes name the profile in use (a new name: a new
    --                       profile with the default settings)
    --   opts.copy(from), opts.reset(), opts.delete(name)
    --   opts.subtitle       subtitle of "This character" (default: thisCharacterSub)
    --   opts.rows(card)     adds more rows under "Profile in use" (e.g. a
    --                       profile per spec)
    --   opts.share          ShareCard options (tag, name, get, set)
    --   opts.store          a lib.Profiles store: gives names, current,
    --                       use, copy, reset, delete and share get / set
    --                       (any of them given in opts wins), and the
    --                       profile per spec rows when it goes by spec
    -- Every action calls UI.RefreshAll() after it. Returns a table with the
    -- cards: character, manage, share.
    ---------------------------------------------------------------------------
    local OK_COLOR, ERR_COLOR = "|cff6bd66b", "|cffff6b61"

    function UI.ShareCard(page, col, opts)
        local card = page:Add(col, UI.Card(page.content, S("share"), S("shareSub")))
        local box = card:Add(UI.CodeBox(card, opts.height or 160, { oneCode = true }))
        -- the message line is always there (empty or not): no layout jumps
        local status = card:Add(UI.Note(card, " "))
        local function Say(text) status:SetText(text) page:Layout() end
        card:Add(UI.Buttons(card, {
            { S("export"), function()
                box.edit:SetText(lib.Encode(opts.tag, opts.get()))
                box.edit:SetFocus()
                box.edit:HighlightText()
                Say(S("copied"))
            end, "accent" },
            { S("import"), function()
                local data, why = lib.Decode(opts.tag, box.edit:GetText())
                if type(data) ~= "table" then
                    Say(ERR_COLOR .. (why == "other" and S("notProfile"):format(opts.name) or S("damaged")) .. "|r")
                    return
                end
                UI.Dialog(opts.ask or S("replaceAsk"), S("import"), function()
                    local ok, err = opts.set(data)
                    if ok == false then
                        Say(ERR_COLOR .. (err or S("damaged")) .. "|r")
                    else
                        Say(OK_COLOR .. S("imported") .. "|r")
                    end
                    UI.RefreshAll()
                end)
            end },
        }))
        card.box, card.status = box, status
        return card
    end

    -- "Profile per spec" and one profile choice per spec (lib.Profiles bySpec)
    local function SpecRows(card, store, choices)
        card:Add(UI.Check(card, S("profilePerSpec"), function() return store:SpecOn() end, function(v)
            store:SetSpecOn(v)
            UI.RefreshAll()
        end))
        for group, label in ipairs({ S("primarySpec"), S("secondarySpec") }) do
            card:Add(UI.Dropdown(card, label, choices,
                function() return store:SpecProfile(group) or store.name end,
                function(v) store:SetSpecProfile(group, v) UI.RefreshAll() end,
                { sub = true, enableIf = function()
                    return store:SpecOn() and (group == 1 or store:HasDualSpec())
                end }))
        end
    end

    function UI.ProfileCards(page, opts)
        local store = opts.store
        if store then
            local o = {
                names = function() return store:Names() end,
                current = function() return store.name end,
                use = function(name) store:Use(name) end,
                copy = function(from) store:Copy(from) end,
                reset = function() store:Reset() end,
                delete = function(name) store:Delete(name) end,
            }
            for k, v in pairs(opts) do o[k] = v end
            if opts.share then
                o.share = {
                    get = function() return store.data end,
                    set = function(t) store:Replace(t) end,
                }
                for k, v in pairs(opts.share) do o.share[k] = v end
            end
            opts = o
        end
        local col = opts.col or 1
        local function List(others)
            local out = {}
            for _, name in ipairs(opts.names()) do
                if not (others and name == opts.current()) then out[#out + 1] = { name, name } end
            end
            return out
        end
        local function HasOthers() return #List(true) > 0 end
        local cards = {}

        local card = page:Add(col, UI.Card(page.content, S("thisCharacter"), opts.subtitle or S("thisCharacterSub")))
        card:Add(UI.Dropdown(card, S("profileInUse"), function() return List(false) end,
            opts.current, function(v) opts.use(v) UI.RefreshAll() end))
        if store and store.SpecOn then SpecRows(card, store, function() return List(false) end) end
        if opts.rows then opts.rows(card) end
        local newName = ""
        card:Add(UI.Input(card, S("newProfile"), function() return newName end, function(v)
            v = strtrim(v or "")
            if v == "" then return end
            opts.use(v)
            newName = ""
            UI.RefreshAll()
        end, { tip = S("newProfileTip") }))
        cards.character = card

        -- actions, no pick-then-apply: the button lists the other profiles,
        -- the one picked is confirmed in a dialog (it replaces or removes a lot)
        card = page:Add(col, UI.Card(page.content, S("copyAndReset")))
        card:Add(UI.Buttons(card, {
            { S("copyFrom") .. "...", function(self)
                UI.Menu(self, List(true), function(name)
                    UI.Dialog(S("replaceAsk"), S("copy"), function()
                        opts.copy(name)
                        UI.RefreshAll()
                    end)
                end)
            end },
        }, { enableIf = HasOthers }))
        card:Add(UI.Buttons(card, {
            { S("resetProfile"), function() opts.reset() UI.RefreshAll() end, "danger", confirm = true },
        }))
        card:Add(UI.Buttons(card, {
            { S("deleteProfile") .. "...", function(self)
                UI.Menu(self, List(true), function(name)
                    UI.Dialog(S("deleteAsk"):format(name), S("delete"), function()
                        opts.delete(name)
                        UI.RefreshAll()
                    end)
                end)
            end, "danger" },
        }, { enableIf = HasOthers }))
        cards.manage = card

        if opts.share and opts.shareCol ~= false then
            cards.share = UI.ShareCard(page, opts.shareCol or 2, opts.share)
        end
        return cards
    end

    ---------------------------------------------------------------------------
    -- Minimap button and the "Addon" card: the same in every addon.
    --
    -- UI.MinimapButton(opts): the addon's button on the minimap (LibDBIcon
    -- and LibDataBroker, embedded by the addon; nothing happens without
    -- them). Call it once the saved settings are loaded (at PLAYER_LOGIN).
    --   opts.name        the addon (LibDBIcon's key)
    --   opts.title       name in the tooltip (default: name)
    --   opts.version     shown beside it
    --   opts.icon        texture path
    --   opts.color       title color (default: the accent)
    --   opts.db          LibDBIcon's saved table (minimapPos, hide, lock)
    --   opts.onClick()   left click (open the options)
    --   opts.rightClick  optional { label or label(), func }
    --   opts.info()      -> optional { { label, value }, ... } lines under
    --                    the title (the profile in use)
    --   opts.onToggle()  optional: runs after the button is shown or hidden
    --                    (default: LibDBIcon's Refresh)
    -- Returns an object: :IsShown(), :SetShown(on), :Refresh().
    --
    -- UI.AddonCard(page, col, opts): the "Addon" card of the General page.
    --   opts.minimap     the UI.MinimapButton object: a "Minimap button" check
    --   opts.language    optional { get, set }: English / Español
    --   opts.rows(card)  optional: more rows at the end
    ---------------------------------------------------------------------------
    function UI.MinimapButton(opts)
        local DBI = LibStub("LibDBIcon-1.0", true)
        local LDB = LibStub("LibDataBroker-1.1", true)
        local db = opts.db
        local mb = { db = db }
        function mb:Refresh()
            if DBI and DBI:IsRegistered(opts.name) then DBI:Refresh(opts.name, db) end
        end
        function mb:IsShown() return not db.hide end
        function mb:SetShown(on)
            db.hide = not on
            if opts.onToggle then opts.onToggle() else mb:Refresh() end
        end
        if not (DBI and LDB) then return mb end

        local rc = opts.rightClick
        local obj = LDB:GetDataObjectByName(opts.name)
            or LDB:NewDataObject(opts.name, { type = "launcher", icon = opts.icon })
        obj.OnClick = function(_, button)
            if button == "RightButton" and rc then rc[2]() else opts.onClick() end
        end
        obj.OnTooltipShow = function(tt)
            local c = opts.color or A
            tt:AddDoubleLine(opts.title or opts.name, opts.version or "", c[1], c[2], c[3], 0.5, 0.5, 0.5)
            for _, l in ipairs(opts.info and opts.info() or {}) do
                tt:AddDoubleLine(l[1], l[2] or "?", 0.7, 0.7, 0.7, 1, 1, 1)
            end
            tt:AddLine(" ")
            tt:AddDoubleLine(S("click"), S("openOptions"), 1, 0.82, 0, 1, 1, 1)
            if rc then
                local label = type(rc[1]) == "function" and rc[1]() or rc[1]
                tt:AddDoubleLine(S("rightClick"), label, 1, 0.82, 0, 1, 1, 1)
            end
        end
        if not DBI:IsRegistered(opts.name) then DBI:Register(opts.name, obj, db) end
        return mb
    end

    function UI.AddonCard(page, col, opts)
        local card = page:Add(col, UI.Card(page.content, S("addon")))
        if opts.minimap then
            card:Add(UI.Check(card, S("minimapButton"), function() return opts.minimap:IsShown() end,
                function(v) opts.minimap:SetShown(v) end))
        end
        if opts.language then
            card:Add(UI.Segmented(card, S("language"), { { "enUS", "English" }, { "esES", "Español" } },
                opts.language.get, opts.language.set))
        end
        if opts.rows then opts.rows(card) end
        return card
    end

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

    -- Media and shapes (see the Media section above lib:New)
    UI.Media, UI.ResolveMedia = lib.Media, lib.ResolveMedia
    UI.SetBarTexture, UI.SetBgTexture, UI.SetFontFile = lib.SetBarTexture, lib.SetBgTexture, lib.SetFontFile
    UI.GetShape, UI.ShapeList, UI.SetShapeMask, UI.ShapeBorder = lib.GetShape, lib.ShapeList, lib.SetShapeMask, lib.ShapeBorder
    UI.SetShapeRing = lib.SetShapeRing
    UI.Rounded, UI.ShapeEdge = lib.Rounded, lib.ShapeEdge
    function UI.MediaList(kind, opts)
        opts = opts or {}
        if opts.none and not opts.noneLabel then
            opts = { none = true, noneLabel = S("none") }
        end
        return lib.MediaList(kind, opts)
    end

    return UI
end
