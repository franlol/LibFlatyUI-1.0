-------------------------------------------------------------------------------
-- LibFlatyUI-1.0: Minimap button and the Addon card
-------------------------------------------------------------------------------
local lib = LibStub("LibFlatyUI-1.0")
if not lib.loading then return end

lib.parts[#lib.parts + 1] = function(UI, P)
    local A = UI.theme.accent
    local S = P.S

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
end
