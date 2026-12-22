local _, ns = ...
local L = ns.L

-- Page "Allgemein": language, interface scale, size of BoroUI's windows.
local P = {}
ns.GeneralPage = P

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local pct = ns.Theme.Pct

-- The pixel perfect scale times `factor`, or nil.
function P.PixelScale(factor)
    local pp = ns.UIScale and ns.UIScale.PixelPerfect and ns.UIScale.PixelPerfect()
    if not pp then return nil end
    local v = pp * (factor or 1)
    if v > 1 then return nil end
    return v
end

-- Adds the cards to the sheet s of the page f.
function P.Sections(s, f)
    local UI = ns.UI

    -- Language: after /reload.
    s.section("Sprache", "Wirkt nach /reload")
    local startLang = ns.Config:Get("general").language
    local reloadLang
    local lang = s.row("Texte von BoroUI", UI.Choice(f, { { "auto", "Wie das Spiel" }, { "de", "Deutsch" },
        { "en", "English" } }, cfgGet("general", "language"), cfgSet("general", "language"), function()
            s.refresh()
        end))
    -- Hot only while a change waits for the reload.
    reloadLang = UI.Button(lang, "Neu laden", 120, ReloadUI)
    reloadLang:SetHot(true)
    reloadLang:SetPoint("LEFT", lang, "RIGHT", 12, 0)
    function reloadLang:Refresh() self:SetShown(ns.Config:Get("general").language ~= startLang) end
    s.watch(reloadLang)
    P.reloadLang = reloadLang  -- tests
    s.note("„Wie das Spiel“ nimmt Deutsch, wenn der Client deutsch ist, sonst Englisch.")

    -- One scale, set straight on the interface; quick picks for pixel perfect.
    s.section("Skalierung der Oberfläche", "Gilt für die ganze Benutzeroberfläche, auch für Blizzards Fenster")
    ns.ModulesPage.Switch(s, "UIScale", "BoroUI darf die Skalierung setzen")
    s.needs(function() return ns.ModulesPage.FeatureOn("UIScale") end)
    local function applyScale()
        if not ns.UIScale then return end
        if ns.Config:Get("uiscale").mode == "off" then ns.UIScale:Release() else ns.UIScale:Apply() end
    end
    local function setFixed(v)
        local o = ns.Config:Get("uiscale")
        o.value, o.mode = v, "fixed"
        applyScale()
        s.refresh()
    end
    s.row("Skalierung", UI.Stepper(f, function()
        local o = ns.Config:Get("uiscale")
        if o.mode == "fixed" then return o.value end
        return math.floor(UIParent:GetScale() * 100 + 0.5) / 100
    end, function(v)
        local o = ns.Config:Get("uiscale")
        o.value, o.mode = v, "fixed"
    end, 0.3, 1, 0.01, function(v) return ("%.2f"):format(v) end, function()
        s.refresh()
        applyScale()
    end, { edit = true }))
    -- Quick picks.
    local quick = CreateFrame("Frame", nil, f)
    quick:SetSize(s.inner - s.labelW, 26)
    quick.one = UI.Button(quick, "Pixelgenau", 110, function()
        local v = P.PixelScale(1)
        if v then setFixed(v) end
    end)
    quick.one:SetPoint("LEFT", 0, 0)
    quick.two = UI.Button(quick, "Doppelt", 90, function()
        local v = P.PixelScale(2)
        if v then setFixed(v) end
    end)
    quick.two:SetPoint("LEFT", quick.one, "RIGHT", 8, 0)
    quick.hint = ns.Theme:Text(quick, nil, ns.Theme.color.dimmer, "hint")
    quick.hint:SetPoint("LEFT", quick.two, "RIGHT", 12, 0)
    quick.hint:SetPoint("RIGHT", quick, "RIGHT", 0, 0)
    quick.hint:SetJustifyH("LEFT")
    function quick:Refresh()
        local one, two = P.PixelScale(1), P.PixelScale(2)
        self.one:SetShown(one ~= nil)
        self.two:SetShown(two ~= nil)
        self.hint:SetText(one and (two and L("Linien ein bzw. zwei Bildschirmpixel breit: %.2f, %.2f"):format(one, two)
            or L("Linien genau ein Bildschirmpixel breit: %.2f"):format(one)) or "")
    end
    function quick:SetEnabled(on)
        self.one:SetEnabled(on)
        self.two:SetEnabled(on)
    end
    s.row("Schnell wählen", quick)
    P.quick = quick  -- tests
    s.action("Blizzards Regler verwenden", 220, "Die Skalierung kommt wieder aus Blizzards Optionen (Grafik)", function()
        ns.Config:Get("uiscale").mode = "off"
        applyScale()
        s.refresh()
    end)
    local now = s.note("")
    function now:Refresh()
        local blizz = GetCVar("useUiScale") == "1" and tonumber(GetCVar("uiscale")) or nil
        local mode = ns.Config:Get("uiscale").mode
        self:SetText(mode == "off" and L("Jetzt bestimmt Blizzards Regler: %s"):format(blizz and ("%.2f"):format(blizz)
            or L("aus (automatisch)")) or L("Jetzt bestimmt BoroUI: %.2f"):format(UIParent:GetScale()))
    end
    s.watch(now)
    P.now = now  -- tests

    s.section("Dieses Fenster")
    local function sizes() if ns.UIScale then ns.UIScale:ApplyElements() end end
    s.row("Größe der Einstellungen", UI.Stepper(f, cfgGet("elementScale", "settings"), cfgSet("elementScale", "settings"),
        0.5, 2, 0.05, pct, sizes))
    s.note("Minimap und Addon-Tasche, Damage Meter, Einheitenfenster, Buffs und Leisten: auf ihren Seiten oder im Edit Mode")
end

function P.Build()
    local s, f = ns.PageHead.Sheet({ page = "general" })
    s.area("general", "Allgemein")
    P.Sections(s, f)
    return ns.PageHead.Finish(s, f, "general")
end
