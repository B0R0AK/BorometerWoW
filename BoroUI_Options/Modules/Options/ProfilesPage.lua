local ns = BoroUI_NS
local L = ns.L

-- Settings page "Profile": this profile and its backups, switch and copy, base profiles, import and export.
-- Overwriting and deleting ask with a second click; switching, copying, importing reload.
local P = {}
ns.ProfilesPage = P

P.AREAS = { { "this", "Dieses Profil" }, { "others", "Wechseln und kopieren" }, { "base", "Basisprofile" },
    { "share", "Import und Export" } }
P.area = "this"
P.other = nil  -- the profile picked under "Wechseln und kopieren"

local REASONS = { name = "Bitte einen Namen angeben (höchstens 40 Zeichen).",
    exists = "Diesen Namen gibt es schon.", used = "Ein anderer Charakter oder eine Spezialisierung nutzt dieses Profil.",
    empty = "Kein Text eingefügt.", size = "Der Text ist zu lang.", prefix = "Das ist kein BoroUI-Profil (BORO1:…).",
    broken = "Der Text ist beschädigt oder unvollständig.", noencoder = "Dieser Client kann keine Profile kodieren.",
    encode = "Export fehlgeschlagen.", missing = "Dieses Profil gibt es nicht mehr." }
local SWITCHED = "Das Profil ist gewechselt. Damit es wirkt, muss die Oberfläche neu geladen werden."

-- Characters using a profile, this one first.
function P.Users(name)
    local list, me = {}, false
    for char, used in pairs(BorometerDB.profileKeys or {}) do
        if used == name then
            if char == ns.charKey then me = true else list[#list + 1] = char end
        end
    end
    table.sort(list)
    return list, me
end
local function usersText(name)
    if not name then return "" end
    local list, me = P.Users(name)
    local shown = {}
    for i = 1, math.min(3, #list) do shown[i] = list[i] end
    local rest = #list > 3 and (" " .. L("und %d weitere"):format(#list - 3)) or ""
    if me and #list == 0 then return L("Nur dieser Charakter") end
    if me then return L("Dieser Charakter, %s"):format(table.concat(shown, ", ")) .. rest end
    if #list == 0 then return L("Kein Charakter") end
    return table.concat(shown, ", ") .. rest
end

-- The other profiles.
local function others()
    local out, cur = {}, ns.Config:ProfileName()
    for _, n in ipairs(ns.Config:ProfileList()) do if n ~= cur then out[#out + 1] = n end end
    return out
end
local function pickedOther()
    local list = others()
    for _, n in ipairs(list) do if n == P.other then return n end end
    P.other = list[1]
    return P.other
end

-- A button that asks first.
local function guarded(s, label, w, hint, question, warning, action)
    local K = ns.DesignKit
    local b
    b = s.action(label, w, hint, function()
        if b.confirm.Click() then return end
        b.confirm.Arm(L(question), action, type(warning) == "function" and warning() or L(warning))
    end)
    b.confirm = K.Confirm(b, label, 6, b.hintText)
    return b
end

-- A row that shows a value.
local function valueRow(s, f, label, ink, text)
    local Theme = ns.Theme
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(s.inner - s.labelW, 22)
    box.fs = Theme:Text(box, nil, ink, ink == Theme.color.inkHi and "labelBold" or "label")
    box.fs:SetPoint("LEFT", 0, 0)
    box.fs:SetPoint("RIGHT", 0, 0)
    box.fs:SetJustifyH("LEFT")
    function box:Refresh() self.fs:SetText(text()) end
    s.row(label, box, 26)
    return box
end

-- A name field with buttons beside it.
local function nameBar(s, f, placeholder, buttons)
    local UI = ns.UI
    local bar = CreateFrame("Frame", nil, f)
    bar:SetSize(s.inner - s.labelW, 26)
    bar.input = UI.Input(bar, 200, placeholder)
    bar.input:SetPoint("LEFT", 0, 0)
    local prev = bar.input
    bar.buttons = {}
    for _, b in ipairs(buttons) do
        local btn = UI.Button(bar, b[1], b[2], function() b[3](bar.input) end)
        btn:SetPoint("LEFT", prev, "RIGHT", 8, 0)
        bar.buttons[#bar.buttons + 1] = btn
        s.search(b[1], btn)
        prev = btn
    end
    return bar
end

local function thisArea(s, f)
    local UI, Cfg, Theme = ns.UI, ns.Config, ns.Theme
    local C = Theme.color
    s.area("this", "Dieses Profil")
    s.section("Dieses Profil", "Jeder Charakter nutzt ein Profil; darin stehen alle Einstellungen und Plätze")
    P.thisName = valueRow(s, f, "Name", C.inkHi, function() return Cfg:ProfileName() or "" end)
    valueRow(s, f, "Genutzt von", C.inkSoft, function() return usersText(Cfg:ProfileName()) end)
    local msg
    local rename = nameBar(s, f, "Neuer Name", { { "Umbenennen", 120, function(input)
        local n = input:GetText()
        local ok, why = Cfg:RenameProfile(Cfg:ProfileName(), n)
        if ok then
            input:SetText("")
            s.refresh()
            msg:SetText(L("Umbenannt."))
        else msg:SetText(L(REASONS[why] or why or "")) end
    end } })
    s.row("Umbenennen in", rename)
    msg = s.note("")
    P.thisMsg, P.rename = msg, rename  -- tests

    s.section("Neues Profil", "Dieser Charakter wechselt dorthin; die Oberfläche lädt neu")
    local newName = UI.Input(f, 200, "z. B. Heiler")
    s.row("Name", newName)
    local newMsg
    local function create(asCopy)
        local n = newName:GetText()
        if not Cfg.ValidProfileName(n) then newMsg:SetText(L(REASONS.name)) return end
        if Cfg:NewProfile(n, asCopy) then UI.AskReload(SWITCHED) else newMsg:SetText(L(REASONS.exists)) end
    end
    s.action("Leer anlegen", 170, "Ein neues Profil mit BoroUIs Vorgaben", function() create(false) end)
    s.action("Als Kopie anlegen", 170, "Mit allen Einstellungen und Plätzen dieses Profils", function() create(true) end)
    newMsg = s.note("")

    s.section("Zurücksetzen", "Dieses Profil auf BoroUIs Vorgaben")
    P.resetBtn = guarded(s, "Profil zurücksetzen", 170, "Alle Einstellungen und Plätze dieses Profils gehen verloren; lädt sofort neu.",
        "Wirklich zurücksetzen?", function()
            return L("Noch einmal klicken: alles in „%s“ geht auf die Vorgabe zurück."):format(Cfg:ProfileName() or "")
        end, function() Cfg:Reset() end)

    s.section("Sicherungen", "Vor jedem Zurücksetzen, Kopieren und Import legt BoroUI eine Kopie dieses Profils an")
    local backups = ns.ProfileBackups.List(s, f)
    s.custom(backups, 30)
    backups.msg = s.note("Höchstens fünf je Profil, die älteste fällt weg. Sie bleiben auch nach dem Neuladen.")
    P.backups = backups  -- tests
end

local function othersArea(s, f)
    local UI, Cfg, Theme = ns.UI, ns.Config, ns.Theme
    local C = Theme.color
    s.area("others", "Wechseln und kopieren")
    s.section("Anderes Profil", "Ein Profil wählen, dann wechseln, hierher kopieren, umbenennen oder löschen")
    local msg
    local pick = s.row("Profil", UI.Dropdown(f, 240, function()
        local out = {}
        for _, n in ipairs(others()) do out[#out + 1] = { n, n } end
        if #out == 0 then out[1] = { "-", "(kein anderes Profil)" } end
        return out
    end, function() return pickedOther() or "-" end, function(v) if v ~= "-" then P.other = v end end,
        function() s.refresh() end))
    P.otherUsers = valueRow(s, f, "Genutzt von", C.inkSoft, function()
        local n = pickedOther()
        return n and usersText(n) or L("Noch kein anderes Profil: leg unter „Dieses Profil“ eines an oder wähl ein Basisprofil.")
    end)
    s.action("Zu diesem Profil wechseln", 200, "Dieser Charakter nutzt dann das gewählte Profil; lädt neu", function()
        local n = pickedOther()
        if not n then msg:SetText(L(REASONS.missing)) return end
        if Cfg:UseProfile(n) then UI.AskReload(SWITCHED) end
    end)
    P.copyBtn = guarded(s, "Hierher kopieren", 200, "Die Einstellungen des gewählten Profils ersetzen die von diesem; lädt neu",
        "Wirklich hierher kopieren?", function()
            return L("Noch einmal klicken: alles in „%s“ wird durch „%s“ ersetzt."):format(Cfg:ProfileName() or "",
                pickedOther() or "")
        end, function()
            local n = pickedOther()
            -- At once, without "later": the session still writes into the table that was just replaced.
            if n and Cfg:CopyProfile(n) then ReloadUI() else msg:SetText(L(REASONS.missing)) end
        end)
    local bar = nameBar(s, f, "Neuer Name", {
        { "Umbenennen", 110, function(input)
            local n = pickedOther()
            if not n then msg:SetText(L(REASONS.missing)) return end
            local ok, why = Cfg:RenameProfile(n, input:GetText())
            if ok then
                P.other = input:GetText()
                input:SetText("")
                s.refresh()
                msg:SetText(L("Umbenannt."))
            else msg:SetText(L(REASONS[why] or why or "")) end
        end },
        { "Kopie anlegen", 120, function(input)
            local n = pickedOther()
            if not n then msg:SetText(L(REASONS.missing)) return end
            local ok, why = Cfg:DuplicateProfile(n, input:GetText())
            if ok then
                input:SetText("")
                s.refresh()
                msg:SetText(L("Kopie angelegt."))
            else msg:SetText(L(REASONS[why] or why or "")) end
        end },
    })
    s.row("Neuer Name", bar)
    P.deleteBtn = guarded(s, "Profil löschen", 200, "Geht nur bei Profilen, die kein Charakter nutzt",
        "Wirklich löschen?", function()
            return L("Noch einmal klicken: „%s“ ist danach weg, mit allen Einstellungen und Plätzen."):format(pickedOther() or "")
        end, function()
            local n = pickedOther()
            if not n then msg:SetText(L(REASONS.missing)) return end
            local ok, why = Cfg:DeleteProfile(n)
            if ok then
                P.other = nil
                s.refresh()
                msg:SetText(L("Gelöscht."))
            else msg:SetText(L(REASONS[why or "used"])) end
        end)
    msg = s.note("")
    P.othersMsg, P.pick, P.nameBar = msg, pick, bar  -- tests

    -- A profile per specialization of this character.
    s.section("Profil je Spezialisierung", "Beim Wechsel der Spezialisierung bietet BoroUI an, mit dem gewählten Profil neu zu laden")
    valueRow(s, f, "Gerade aktiv", C.inkSoft, function()
        local slot = ns.Spec.Slot()
        return slot and L("Spezialisierung %d"):format(slot) or L("Unbekannt")
    end)
    P.specRows = {}
    for slot = 1, ns.Spec.Slots() do
        P.specRows[slot] = s.row(L("Spezialisierung %d"):format(slot), UI.Dropdown(f, 240, function()
            local out = { { "-", "Kein eigenes Profil" } }
            for _, n in ipairs(Cfg:ProfileList()) do out[#out + 1] = { n, n } end
            return out
        end, function() return Cfg:SpecProfile(slot) or "-" end, function(v)
            Cfg:SetSpecProfile(slot, v ~= "-" and v or nil)
        end, function()
            ns.SpecProfile.Follow()
            s.refresh()
        end))
    end
    s.note("Die Zuordnung gilt nur für diesen Charakter. Ein Profil wirkt erst nach /reload, darum fragt BoroUI nach dem Wechsel der Spezialisierung nach, statt mitten im Spiel umzubauen. Wechselst du das Profil von Hand, gilt es auch für die gerade aktive Spezialisierung. Welche Zauber auf den Leisten liegen, tauscht das Spiel selbst.")
end

-- Base profiles: a tile per role; the first click asks.
local function baseArea(s, f)
    local UI, W, K = ns.UI, ns.Welcome, ns.DesignKit
    s.area("base", "Basisprofile")
    s.section("Basisprofile", "Fertige Profile je Rolle; alle Charaktere mit derselben Rolle teilen sie")
    if not W then
        s.note("Die Basisprofile fehlen in dieser Version.")
        return
    end
    local GAP, TH = 10, 76
    local row = CreateFrame("Frame", nil, f)
    row:SetSize(s.inner, TH)
    local tw = math.floor((s.inner - 2 * GAP) / 3)
    local warn
    row.tiles = {}
    for i, role in ipairs({ "tank", "dps", "healer" }) do
        local p = W.PRESETS[role]
        local tile
        tile = UI.ActionTile(row, tw, TH, p.title, p.points and p.points[1] or "", function()
            if tile.confirm.Click() then return end
            tile.confirm.Arm(L("Wirklich %s?"):format(L(p.title)), function() W.Choose(role, true) end,
                L("Noch einmal klicken: „%s“ bekommt die Plätze und Einstellungen der Rolle neu, dieser Charakter wechselt dorthin."):format(W.ProfileName(role)))
            -- The question needs the tile's width.
            tile.state:SetText("")
        end)
        tile:SetPoint("TOPLEFT", row, "TOPLEFT", (i - 1) * (tw + GAP), 0)
        tile.label = tile.title
        tile.role = role
        row.tiles[role] = tile
        s.search(p.title, tile, p.points and p.points[1] or nil)
    end
    function row:Refresh()
        local cur, suggested = ns.Config:ProfileName(), W.SuggestedRole and W.SuggestedRole()
        for role, tile in pairs(self.tiles) do
            if cur == W.ProfileName(role) then tile:SetOn(true, "In Gebrauch")
            elseif role == suggested then tile:SetOn(false, "Deine Spezialisierung")
            else tile:SetOn(false, "") end
        end
    end
    s.custom(row, TH + 10)
    warn = s.note("Was das Basisprofil nicht nennt, bleibt, wie du es geändert hast. Erst der zweite Klick wählt; dann lädt die Oberfläche neu.")
    for _, tile in pairs(row.tiles) do
        local c = K.Confirm(tile, W.PRESETS[tile.role].title, 6, warn)
        local disarm = c.Disarm
        function c.Disarm()
            disarm()
            row:Refresh()
        end
        tile.confirm = c
    end
    s.action("Willkommen-Fenster zeigen", 200, "Das Fenster vom ersten Start mit den drei Rollen", function()
        if W.Open then W.Open() end
    end)
    P.baseTiles, P.baseWarn = row.tiles, warn  -- tests

    s.section("HUD ohne Platten", "Chat, Quest-Tracker und Minimap ohne Fläche, schmale Leisten, als eigenes Profil")
    s.action("Testprofil anlegen und laden", 240, "Kopiert dein Profil nach „Ruhig“ und lädt die Oberfläche neu", function()
        if InCombatLockdown() then return end
        if ns.Config:ProfileWith(ns.LookPage.TEST_NAME, ns.LookPage.TestData()) then ReloadUI() end
    end)
    s.note("Dein jetziges Profil bleibt, wie es ist. Zurück geht es unter „Wechseln und kopieren“: dort dein altes Profil wählen.")
end

local function shareArea(s, f)
    local UI, Cfg = ns.UI, ns.Config
    s.area("share", "Import und Export")
    s.section("Export", "Kurz wie im Edit Mode: nur, was von der Vorgabe abweicht")
    local scope = "all"
    s.row("Bereich", UI.Dropdown(f, 240, Cfg.EXPORT_SCOPES, function() return scope end, function(v) scope = v end))
    local out = UI.TextArea(f, s.inner, 70)
    local outMsg
    s.action("Text erzeugen", 150, "Danach ins Feld klicken und Strg+C drücken", function()
        local ok, str, why = pcall(Cfg.ExportProfile, Cfg, scope)
        if not ok then outMsg:SetText(L("Export fehlgeschlagen: ") .. tostring(str)) return end
        if not str then outMsg:SetText(L(REASONS[why] or why or "")) return end
        out:SetText(str)
        out.box:SetFocus()
        outMsg:SetText(L("Text erzeugt (%d Zeichen)."):format(#str))
    end)
    s.custom(out, 80)
    outMsg = s.note("")

    s.section("Import", "Den Text eines BoroUI-Profils einfügen (Strg+V)")
    local inp = UI.TextArea(f, s.inner, 70)
    s.custom(inp, 80)
    local iname = s.row("Name", UI.Input(f, 200, "z. B. Von Freund"))
    local inMsg
    s.action("Als neues Profil anlegen", 200, "Dieser Charakter wechselt dorthin; lädt neu", function()
        local ok, why = Cfg:ImportProfile(inp.box:GetText(), iname:GetText())
        if ok then UI.AskReload(SWITCHED) else inMsg:SetText(L(REASONS[why] or why or "")) end
    end)
    P.mergeBtn = guarded(s, "In dieses Profil übernehmen", 200, "Ändert nur, was der Text enthält; der Rest bleibt",
        "Wirklich übernehmen?", function()
            return L("Noch einmal klicken: was der Text enthält, ersetzt die Werte in „%s“."):format(Cfg:ProfileName() or "")
        end, function()
            local ok, why = Cfg:MergeIntoCurrent(inp.box:GetText())
            if ok then UI.AskReload("Die Werte sind übernommen. Damit sie wirken, muss die Oberfläche neu geladen werden.") else inMsg:SetText(L(REASONS[why] or why or "")) end
        end)
    inMsg = s.note("")
    P.exportArea, P.importArea, P.exportMsg, P.importMsg = out, inp, outMsg, inMsg  -- tests
end

function P.Build()
    local Head = ns.PageHead
    local s, f = Head.Sheet({
        page = "profiles", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
    })
    thisArea(s, f)
    othersArea(s, f)
    baseArea(s, f)
    shareArea(s, f)
    return Head.Finish(s, f, P.area)
end
