-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Profiles: the store and its cards
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end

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

lib.parts[#lib.parts + 1] = function(UI, P)
    local S = P.S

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
end
