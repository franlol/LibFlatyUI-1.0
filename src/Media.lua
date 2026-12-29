-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Media and shapes
-------------------------------------------------------------------------------
local LOADER = ...   -- the addon whose TOC loads the lib (for the media path)
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end
local I = lib.internal
local FLAT = I.FLAT
local MAJOR = I.MAJOR
local SetTextureOrAtlas = I.SetTextureOrAtlas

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

-- Font of a font string or a font object (CreateFont) from a saved value; the
-- game's font when the file can't be used. A font object's SetFont returns
-- nothing: only false means that it failed.
function lib.SetFontFile(fs, path, size, flags)
    local p = lib.ResolveMedia(path) or STANDARD_TEXT_FONT
    if fs:SetFont(p, size, flags or "") == false then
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

lib.parts[#lib.parts + 1] = function(UI, P)
    local S = P.S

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
end
