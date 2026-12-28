local ns = BoroUI_NS
local L = ns.L

-- Settings page "Allgemein": interface scale, language, size of this window; then the sections of
-- ToolsPage.lua: edit mode, layouts, Blizzard's parts, dragging windows, commands and diagnosis.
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

-- A changed language waits for a reload. start: the language when the page was built; nothing else changes it.
local start
function P.Pending() return start ~= nil and ns.Config:Get("general").language ~= start end

-- One scale, set straight on the interface; quick picks for pixel perfect.
local function scale(s, f)
    local UI = ns.UI
    local function o() return ns.Config:Get("uiscale") end
    s.section("UI-Skalierung", "Gilt für die ganze Benutzeroberfläche, auch für Blizzards Fenster")
    ns.ModulesPage.Switch(s, "UIScale", "BoroUI darf die Skalierung setzen")
    s.needs(function() return ns.ModulesPage.FeatureOn("UIScale") end, "BoroUI darf die Skalierung setzen")
    local function apply()
        if not ns.UIScale then return end
        if o().mode == "off" then ns.UIScale:Release() else ns.UIScale:Apply() end
    end
    local function setFixed(v) o().value, o().mode = v, "fixed" end
    local step = s.row("Skalierung", UI.Stepper(f, function()
        if o().mode == "fixed" then return o().value end
        return math.floor(UIParent:GetScale() * 100 + 0.5) / 100
    end, setFixed, 0.3, 1, 0.01, function(v) return ("%.2f"):format(v) end, function()
        s.refresh()
        apply()
    end, { edit = true }))
    step.late = true
    s.note("Gilt für die ganze Benutzeroberfläche, auch für Blizzards Fenster")
    -- Changed: BoroUI sets the scale. The default is Blizzard's slider.
    s.mark({ get = function() return o().mode ~= "off" and o().value or false end,
        set = function() o().mode = "off" end, onChange = apply })

    local quick = CreateFrame("Frame", nil, f)
    quick:SetSize(280, 26)
    local function pick(label, w, value)
        return UI.Button(quick, label, w, function()
            local v = value()
            if not v then return end
            setFixed(v)
            apply()
            s.refresh()
        end)
    end
    quick.one = pick("Pixelgenau", 96, function() return P.PixelScale(1) end)
    quick.two = pick("Doppelt", 72, function() return P.PixelScale(2) end)
    -- A scale that reads well on this screen; BoroUI only sets it on this click.
    quick.best = pick("Empfohlen", 96, function() return ns.UIScale and ns.UIScale.Recommended() end)
    quick.best:SetPoint("RIGHT", 0, 0)
    quick.one:SetPoint("RIGHT", quick.best, "LEFT", -8, 0)
    quick.two:SetPoint("RIGHT", quick.one, "LEFT", -8, 0)
    function quick:SetEnabled(on)
        for _, b in ipairs({ self.one, self.two, self.best }) do b:SetEnabled(on) end
    end
    local hint
    function quick:Refresh()
        local one, two = P.PixelScale(1), P.PixelScale(2)
        self.one:SetShown(one ~= nil)
        self.two:SetShown(two ~= nil)
        local best = ns.UIScale and ns.UIScale.Recommended()
        self.best:SetShown(best ~= nil)
        local text = one and (two and L("Linien ein bzw. zwei Bildschirmpixel breit: %.2f, %.2f"):format(one, two)
            or L("Linien genau ein Bildschirmpixel breit: %.2f"):format(one)) or ""
        if best then
            local w, h = GetPhysicalScreenSize()
            text = text .. (text ~= "" and " · " or "") .. L("Empfohlen für %d × %d: %.2f"):format(w, h, best)
        end
        if hint then hint:SetText(text) end
    end
    s.row("Schnellwahl", quick)
    s.wide()
    s.search("Pixelgenau", step)
    hint = s.text("")
    quick.hint = hint
    P.quick = quick  -- tests

    s.action("Blizzards Regler verwenden", 220, "Die Skalierung kommt wieder aus Blizzards Optionen (Grafik)", function()
        o().mode = "off"
        apply()
        s.refresh()
    end)
    local now = s.text("")
    function now:Refresh()
        local blizz = GetCVar("useUiScale") == "1" and tonumber(GetCVar("uiscale")) or nil
        self:SetText(o().mode == "off" and L("Jetzt bestimmt Blizzards Regler: %s"):format(blizz and ("%.2f"):format(blizz)
            or L("aus (automatisch)")) or L("Jetzt bestimmt BoroUI: %.2f"):format(UIParent:GetScale()))
    end
    s.watch(now)
    P.now = now  -- tests
end

function P.Build()
    local UI, T = ns.UI, ns.ToolsPage
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    scale(s, f)

    s.section("Sprache", "Wirkt nach /reload")
    start = start or ns.Config:Get("general").language
    P.language = s.row("Texte von BoroUI", UI.Choice(f, { { "auto", "Wie das Spiel" }, { "de", "Deutsch" }, { "en", "English" } },
        cfgGet("general", "language"), cfgSet("general", "language"), function()
            s.refresh()
            ns.Settings.RefreshNav()
        end))
    s.note("„Wie das Spiel“ nimmt Deutsch, wenn der Client deutsch ist, sonst Englisch.")
    s.reload()

    s.section("Dieses Fenster")
    s.row("Größe der Einstellungen", UI.Stepper(f, cfgGet("elementScale", "settings"), cfgSet("elementScale", "settings"),
        0.5, 2, 0.05, pct, function() if ns.UIScale then ns.UIScale:ApplyElements() end end)).late = true
    s.note("Minimap und Addon-Tasche, Damage Meter, Einheitenfenster, Buffs und Leisten: auf ihren Seiten oder im Edit Mode")

    T.EditMode(s, f)
    T.Presets(s)
    T.Parts(s, f)
    T.Windows(s, f)
    T.Help(s, f)
    ns.FlatHead.Attach(s, f, { title = "Allgemein" })
    return s.finish()
end
