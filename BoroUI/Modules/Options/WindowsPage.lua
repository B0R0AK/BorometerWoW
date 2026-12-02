local _, ns = ...
local L = ns.L

-- The page "Fenster" (key "windows"; redesign 02.12.2026 like the pages of "Boroframes", wishes:
-- "dass jeder Button klar ist, was er macht" and "warum muss ich in mehreren Bereichen klicken"):
-- Blizzard's windows and those of other addons in BoroUI's look (Skins/Look.lua, Character.lua).
-- A head with the skins' main switch and a tile that opens a window to look at, then areas by the
-- thing edited: Aussehen (all windows, one window on its own, quest and character window).
local P = {}
ns.WindowsPage = P

P.AREAS = { { "look", "Aussehen" } }
P.area = "look"
P.window = nil   -- the window shown in "Ein Fenster eigens" (a name of Skin.WindowNames)

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end
local function pt(v) return ("%s pt"):format(v) end

local BORDER = { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } }

-- Aussehen: the look of every skinned window, one window with values of its own, and the two
-- windows with settings of their own.
local function lookArea(s, f)
    local UI, Skin = ns.UI, ns.Skin
    local function applyLook() Skin.ApplyAllLooks() s.refresh() end

    s.section("Alle Fenster", "Fläche, Rand und Titel jedes Fensters mit BoroUI-Skin")
    s.row("Deckkraft", UI.Stepper(f, cfgGet("skinLook", "alpha"), cfgSet("skinLook", "alpha"), 0.3, 1, 0.05, pct, applyLook))
    s.row("Rahmenfarbe", UI.Choice(f, BORDER, cfgGet("skinLook", "border"), cfgSet("skinLook", "border"), applyLook))
    s.row("Titelgröße", UI.Stepper(f, cfgGet("skinLook", "titleSize"), cfgSet("skinLook", "titleSize"), 12, 24, 0.5, pt,
        applyLook))
    s.row("Kontrast", UI.Choice(f, { { "normal", "Normal" }, { "high", "Hoch" } },
        cfgGet("skinLook", "contrast"), cfgSet("skinLook", "contrast"), applyLook))
    s.note("„Hoch“ legt die Fenster auf den dunkelsten Grund und zieht den feinen Rand kräftiger nach.")

    -- One window on its own: values of its own over those of "Alle Fenster".
    s.section("Ein Fenster eigens", "Deckkraft, Rand und Titel nur für ein Fenster")
    local function names() return Skin.WindowNames() end
    local function current()
        local list = names()
        for _, n in ipairs(list) do if n == P.window then return n end end
        P.window = list[1]
        return P.window
    end
    local function own(create)
        local n = current()
        if not n then return nil end
        local per = ns.Config:Get("skinLook").per
        if create and not per[n] then per[n] = {} end
        return per[n]
    end
    local function get(key)
        return function()
            local n = current()
            if n then return Skin.LookValue(n, key) end
            return ns.Config:Get("skinLook")[key]
        end
    end
    local function set(key) return function(v) local o = own(true) if o then o[key] = v end end end
    s.row("Fenster", UI.Dropdown(f, 240, function()
        local out = {}
        for _, n in ipairs(names()) do
            out[#out + 1] = { n, ns.SkinLabels and ns.SkinLabels:Get(n) or n }
        end
        if #out == 0 then out[1] = { "-", "(noch kein Fenster offen gewesen)" } end
        return out
    end, function() return current() or "-" end, function(v) if v ~= "-" then P.window = v end end,
        function() s.refresh() end))
    s.row("Deckkraft", UI.Stepper(f, get("alpha"), set("alpha"), 0.3, 1, 0.05, pct, applyLook))
    s.row("Rahmenfarbe", UI.Choice(f, BORDER, get("border"), set("border"), applyLook))
    s.row("Titelgröße", UI.Stepper(f, get("titleSize"), set("titleSize"), 12, 24, 0.5, pt, applyLook))
    s.action("Eigene Werte löschen", 170, "Das Fenster folgt wieder „Alle Fenster“", function()
        local n = current()
        if n then ns.Config:Get("skinLook").per[n] = nil end
        applyLook()
    end)
    local state = s.note("")
    function state:Refresh()
        local n = current()
        if not n then
            self:SetText(L("Die Liste zeigt die Fenster, die seit dem Laden einmal offen waren."))
        elseif own(false) then
            self:SetText(L("Dieses Fenster hat eigene Werte."))
        else
            self:SetText(L("Dieses Fenster folgt „Alle Fenster“; eine Änderung hier gibt ihm eigene Werte."))
        end
    end
    s.watch(state)

    s.section("Quest- und Gesprächsfenster", "Questtext, Gespräche mit NPCs, Bücher und Briefe")
    s.check("Dunkel mit heller Schrift (statt Pergament)", cfgGet("skinLook", "questDark"), cfgSet("skinLook", "questDark"),
        function() Skin.ApplyQuestDark() end)
    s.check("BoroUI-Schrift in Questtexten (Ausschalten wirkt nach dem Neuladen)", cfgGet("skinLook", "questFont"),
        cfgSet("skinLook", "questFont"), function() Skin.ApplyQuestFonts() end)
    s.note("Nutzt Blizzards Barrierefreiheits-Einstellung „Questtext-Kontrast“; ausgeschaltet kehrt dein alter Wert zurück. "
        .. "Fenster, die schon offen waren, zeigen den Hintergrund nach dem Neuladen richtig.")

    s.section("Charakterfenster", "Die Plätze der Ausrüstung")
    local function character() if Skin.ApplyCharacter then Skin.ApplyCharacter() end end
    s.check("Rahmen der Ausrüstung in Qualitätsfarbe", cfgGet("character", "qualityRing"), cfgSet("character", "qualityRing"),
        character)
    s.check("Gegenstandsstufe auf der Ausrüstung", cfgGet("character", "itemLevel"), cfgSet("character", "itemLevel"),
        character)
end

function P.Build()
    local Head = ns.PageHead
    local s, f = Head.Sheet({
        page = "windows", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        switch = { label = "Fenster im BoroUI-Look",
            get = function() return ns.Config:IsModuleEnabled("Skins") end,
            set = function(v) ns.Config:SetModuleEnabled("Skins", v) end,
            hint = "Alle Skins auf einmal: Blizzards Fenster und die unterstützter Addons in BoroUIs Aussehen. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "open", "Charakterfenster öffnen", "Das Aussehen gleich an einem Fenster ansehen",
                function()
                    Head.CloseSettings()
                    if ToggleCharacter then ns.Combat:Defer(ToggleCharacter, "PaperDollFrame") end
                end },
        },
    })
    s.area("look", "Aussehen")
    lookArea(s, f)
    return Head.Finish(s, f, P.area)
end
