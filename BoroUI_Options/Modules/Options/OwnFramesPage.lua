local ns = BoroUI_NS
local L = ns.L

-- What the pages "Spieler, Ziel, Fokus" (UnitPage.lua), "Gruppe und Raid" (GroupPage.lua) and
-- "Zauberleisten" (CastPage.lua) share.
local P = {}
ns.OwnFramesPage = P

P.NAMES = { player = "Spieler", target = "Ziel", tot = "Ziel des Ziels", focus = "Fokus", pet = "Begleiter",
    party = "Gruppe", boss = "Boss" }

-- Mover ids to areas.
local AREA_OF = { { "^Unit_player$", "player" }, { "^Unit_classpower$", "player" },
    { "^Unit_target$", "target" }, { "^Unit_tot$", "tot" }, { "^Unit_focus$", "focus" }, { "^Unit_pet$", "pet" },
    { "^Unit_party", "party" }, { "^Unit_raid", "raid" }, { "^Unit_boss", "boss" }, { "^RaidControl$", "tab" } }
function P.AreaOf(id)
    if type(id) ~= "string" then return nil end
    for _, a in ipairs(AREA_OF) do if id:find(a[1]) then return a[2] end end
end

-- The mover the button "Verschieben" selects for an area.
function P.MoverOf(area)
    if area == "raid" then return "Unit_" .. ns.OwnFramesModule.Raid.Picked() end
    return "Unit_" .. (P.NAMES[area] and area or "player")
end

-- Opens the page of a window with its stage.
function P.OpenDesigner(key) ns.OwnFramesModule.Designer.Open(key) end

-- "Kopieren von …" in the head of both pages: every other window and raid tier, whole or only its parts.
function P.CopyFrom(key, apply)
    local OF = ns.OwnFramesModule
    return { choices = function()
        local out = {}
        for _, c in ipairs(OF.Designer.Frames()) do
            if c[1] ~= key() then
                out[#out + 1] = { c[1] .. " all", c[2] }
                out[#out + 1] = { c[1] .. " elements", L("%s, nur die Teile"):format(L(c[2])) }
            end
        end
        return out
    end, run = function(v)
        local from, what = v:match("^(%S+) (%S+)$")
        OF.CopyFrame(from, key(), what)
        apply()
    end }
end

-- The last section of both pages. key(): the window shown; only: the picks that have one.
P.resetParts = {}
function P.Parts(s, key, only)
    local D = ns.OwnFramesModule.Designer
    s.section("Teile im Bild")
    s.only(only)
    s.action("Teile einstellen …", 200, "Texte, Symbole, Balken und Auren: im großen Fenster im Bild anklicken", function()
        ns.SettingsWindow.SetSmall(false)
    end)
    s.strip()
    -- Asks first: a second click within a few seconds resets.
    local ask
    local b = s.action("Alle Elemente zurücksetzen", 240, "Texte, Symbole, Balken und Auren dieses Fensters stehen wieder wie im Design",
        function()
            if not ask.Click() then ask.Arm(L("Wirklich alle zurücksetzen?"), function() D.With(key(), D.ResetAll) end) end
        end)
    ask = ns.DesignKit.Confirm(b, "Alle Elemente zurücksetzen")
    P.resetParts[only and "ownframes" or "groupframes"] = b  -- tests
end

-- Words the search finds for the parts of the stage: part, its name, words, the only windows.
local AURA_ROWS = { "Filter", "Je Reihe", "Reihen", "Symbolgröße", "An der Seite", "Wachsen nach" }
local PART_WORDS = {
    { "name", "Name", { "Name", "Schrift je Text", "Kontur je Text", "Ebene je Text" } },
    { "health", "Lebenstext", { "Lebenstext" } }, { "level", "Stufe", { "Stufe" } },
    { "power", "Kraft-Text", { "Kraft als Zahl" } }, { "text1", "Text 1", { "Freie Texte" } },
    { "role", "Rolle", { "Rollensymbol" } }, { "leader", "Gruppenleiter", { "Anführer" } },
    { "raidtarget", "Markierung", { "Zielmarkierung" } }, { "ready", "Bereitschaft", { "Bereitschaft" } },
    { "combat", "Im Kampf", { "Kampfsymbol" } }, { "resting", "Ausruhen", { "Ausruhen" } },
    { "buffbar", "Buff-Zeitleiste 1", { "Buff-Zeitleisten" } }, { "private", "Private Auren", { "Private Auren" } },
    { "debuffs", "Debuffs", { "Debuffs", "Eigene größer" } }, { "buffs", "Buffs", { "Buffs", "Buffs bis" } },
    { "debuffs", "Debuffs", { "Auren", "Debuffs an der Gruppe zeigen" }, { "party" } },
    { "buffs", "Buffs", { "Buffs an der Gruppe zeigen" }, { "party" } },
    { "debuffs", "Debuffs", { "Debuffs an den Raidkacheln zeigen" }, { "raid" } },
    { "buffs", "Buffs", { "Buffs an den Raidkacheln zeigen" }, { "raid" } },
    { "debuffs", "Debuffs", { "Auren an den Bossen", "Debuffs an den Bossen zeigen" }, { "boss" } },
    { "powerbar", "Kraftbalken", { "Kraftbalken" }, { "player", "target", "focus", "pet", "boss", "party", "raid" } },
    { "cast", "Zauberleiste", { "Zauberleiste zeigen", "Platz", "Abstand zum Fenster", "Zauberleiste gestalten" },
        { "player", "target", "focus", "pet", "boss" } },
}
function P.PartWords(s, f)
    -- Whether this page has one of the windows.
    local function here(keys)
        for _, a in ipairs(f.areas) do
            for _, k in ipairs(keys) do if a.key == k then return true end end
        end
    end
    for _, w in ipairs(PART_WORDS) do
        if not w[4] or here(w[4]) then
            s.only(w[4])
            s.part(w[1], w[2], w[3])
        end
    end
    s.only(nil)
    for kind, filters in pairs(ns.OwnFramesModule.AURA_FILTERS) do
        local name, words = kind == "buffs" and "Buffs" or "Debuffs", ns.Copy(AURA_ROWS)
        for _, f in ipairs(filters) do words[#words + 1] = f[2] end
        s.part(kind, name, words)
    end
end

-- Place of the class resources; shared with the quick settings (QuickSettings.lua).
P.CLASSPOWER_POS = { "Platz", { { "below", "Unter dem Spielerfenster" }, { "above", "Über dem Spielerfenster" },
    { "free", "Frei" } } }

-- Everything that shows whether the preview runs: calls its SetOn(on, "An" or "Aus").
local previews = {}
function P.WatchPreview(button)
    local OF = ns.OwnFramesModule
    previews[#previews + 1] = button
    OF.onPreview = function()
        local shown = OF.IsPreview and OF.IsPreview() and true or false
        for _, t in ipairs(previews) do t:SetOn(shown, shown and "An" or "Aus") end
    end
    OF.onPreview()
end
