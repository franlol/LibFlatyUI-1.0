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
--
-- Files
--   LibFlatyUI-1.0.xml loads this file (the library, its theme and
--   lib:New), then src/: each file adds one group of components to every
--   instance (lib.parts), in load order. Helpers shared between files live
--   in lib.internal (file level) and in P (inside an instance).
-------------------------------------------------------------------------------

local MAJOR, MINOR = "LibFlatyUI-1.0", 42
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then
    -- an older copy: its other files skip too
    LibStub(MAJOR).loading = nil
    return
end
-- the files of this copy fill these again (an older copy may have run)
lib.loading = true
lib.internal = {}
lib.parts = {}
local I = lib.internal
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

-- A value that moves to goal at a steady pace on frame's OnUpdate (time:
-- seconds for a 0 to 1 run), calling draw(value) on every frame.
-- Animate(frame, goal, time, draw, from): from where it is (from: there).
-- Jump(frame, value, draw): straight to value, stopping any run.
-- frame.animGoal is where it goes (or is).
-- Text color on a fill of color c: a dark shade of it, so it reads
local function DarkOn(c) return { c[1] * 0.15, c[2] * 0.15, c[3] * 0.15 } end

local function AnimStep(self, elapsed)
    local v, goal = self.animValue, self.animGoal
    local d = elapsed / self.animTime
    v = goal > v and math.min(goal, v + d) or math.max(goal, v - d)
    self.animValue = v
    self.animDraw(v)
    if v == goal then self:SetScript("OnUpdate", nil) end
end
local function Animate(frame, goal, time, draw, from)
    frame.animGoal, frame.animTime, frame.animDraw = goal, time, draw
    frame.animValue = from or frame.animValue or goal
    frame:SetScript("OnUpdate", AnimStep)
end
local function Jump(frame, value, draw)
    frame:SetScript("OnUpdate", nil)
    frame.animValue, frame.animGoal = value, value
    draw(value)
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
    textSoft = { 0.85, 0.85, 0.88 },        -- names in lists, labels of steps and navigation
    dim = { 0.55, 0.55, 0.6 },              -- column titles, secondary values
    disabled = { 0.45, 0.45, 0.45 },        -- items turned off
    selected = nil,                         -- (nil: a dark shade of the accent)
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
-- New instance: the parts (one per file, in load order) add its components
-------------------------------------------------------------------------------
function lib:New(theme)
    local T = Merge(lib.defaultTheme, theme)
    local A = T.accent
    T.selected = T.selected or { A[1] * 0.3, A[2] * 0.3, A[3] * 0.3, 1 }
    T.navSelected = T.navSelected or T.selected
    local UI = { theme = T, widgets = {}, pages = {}, inputs = {} }
    local P = {}   -- what the parts of this instance share
    for _, part in ipairs(lib.parts) do part(UI, P) end
    return UI
end

-- for the other files of the lib
I.MAJOR, I.FLAT = MAJOR, FLAT
I.SetTextureOrAtlas, I.Gradient = SetTextureOrAtlas, Gradient
I.Animate, I.Jump, I.DarkOn = Animate, Jump, DarkOn
