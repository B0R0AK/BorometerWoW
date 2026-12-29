local ns = BoroUI_NS
local L = ns.L

-- Settings page "Profile": this profile, its backups, switch and copy, base profiles, import and export.
-- Overwriting and deleting ask with a second click; switching, copying, importing reload.
local P = {}
ns.ProfilesPage = P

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
    local b
    b = s.action(label, w, hint, function()
        if b.confirm.Click() then return end
        b.confirm.Arm(L(question), action, warning())
    end)
    b.confirm = ns.DesignKit.Confirm(b, label, 6, b.hintText)
    return b
end

-- A row that shows a value.
local function valueRow(s, f, label, ink, text)
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(ns.FlatRow.ROOM, 22)
    box.fs = ns.Theme:Text(box, nil, ink, ink == ns.Theme.color.inkHi and "labelBold" or "label")
    box.fs:SetAllPoints(box)
    box.fs:SetJustifyH("RIGHT")
    box.fs:SetWordWrap(false)
    function box:Refresh() self.fs:SetText(text()) end
    s.row(label, box)
    return box
end

-- A line "Genutzt von: …" over the whole width; the list of characters may be long.
local function usersLine(s, name, none)
    local line = s.text("")
    function line:Refresh()
        local n = name()
        self:SetText(n and L("Genutzt von: %s"):format(usersText(n)) or L(none))
    end
    s.watch(line)
    return line
end

-- Says below the buttons how it went.
local function answer(msg, ok, why, done)
    msg:SetText(L(ok and done or REASONS[why] or why or ""))
    return ok
end

local function thisProfile(s, f)
    local UI, Cfg = ns.UI, ns.Config
    local C = ns.Theme.color
    s.section("Dieses Profil", "Jeder Charakter nutzt ein Profil; darin stehen alle Einstellungen und Plätze")
    P.thisName = valueRow(s, f, "Name", C.inkHi, function() return Cfg:ProfileName() or "" end)
    P.resetBtn = guarded(s, "Profil zurücksetzen", 170, "Alle Einstellungen und Plätze dieses Profils gehen verloren; lädt sofort neu.",
        "Wirklich zurücksetzen?", function()
            return L("Noch einmal klicken: alles in „%s“ geht auf die Vorgabe zurück."):format(Cfg:ProfileName() or "")
        end, function() Cfg:Reset() end)
    P.thisUsers = usersLine(s, function() return Cfg:ProfileName() end)
    local msg
    local newName = s.row("Neues Profil", UI.Input(f, 160, "z. B. Heiler"))
    s.note("Dieser Charakter wechselt dorthin; die Oberfläche lädt neu")
    local function create(asCopy)
        local n = newName:GetText()
        if not Cfg.ValidProfileName(n) then answer(msg, false, "name")
        elseif Cfg:NewProfile(n, asCopy) then UI.AskReload(SWITCHED)
        else answer(msg, false, "exists") end
    end
    s.action("Als Kopie anlegen", 170, "Mit allen Einstellungen und Plätzen dieses Profils", function() create(true) end)
    s.action("Leer anlegen", 170, "Ein neues Profil mit BoroUIs Vorgaben", function() create(false) end)
    s.more(true)
    local input = s.row("Umbenennen in", UI.Input(f, 160, "Neuer Name"))
    local rename = s.action("Umbenennen", 120, "Gibt diesem Profil den Namen aus dem Feld „Umbenennen in“", function()
        local ok, why = Cfg:RenameProfile(Cfg:ProfileName(), input:GetText())
        if ok then
            input:SetText("")
            s.refresh()
        end
        answer(msg, ok, why, "Umbenannt.")
    end)
    s.more(false)
    msg = s.text("")
    P.thisMsg, P.rename = msg, { input = input, button = rename }  -- tests

    s.section("Sicherungen", "Vor jedem Zurücksetzen, Kopieren und Import legt BoroUI eine Kopie dieses Profils an")
    local backups = ns.ProfileBackups.List(s, f)
    s.custom(backups, 30)
    backups.msg = s.text("Höchstens fünf je Profil, die älteste fällt weg. Sie bleiben auch nach dem Neuladen.")
    P.backups = backups  -- tests
end

local function otherProfiles(s, f)
    local UI, Cfg = ns.UI, ns.Config
    s.section("Wechseln und kopieren", "Ein Profil wählen, dann wechseln, hierher kopieren, umbenennen oder löschen")
    local msg
    P.pick = s.row("Anderes Profil", UI.Dropdown(f, 240, function()
        local out = {}
        for _, n in ipairs(others()) do out[#out + 1] = { n, n } end
        if #out == 0 then out[1] = { "-", "(kein anderes Profil)" } end
        return out
    end, function() return pickedOther() or "-" end, function(v) if v ~= "-" then P.other = v end end,
        function() s.refresh() end))
    s.note("Ein Profil wählen, dann wechseln, hierher kopieren, umbenennen oder löschen")
    s.mark(nil)
    P.otherUsers = usersLine(s, pickedOther, "Noch kein anderes Profil: leg unter „Dieses Profil“ eines an oder wähl ein Basisprofil.")
    s.action("Zu diesem Profil wechseln", 200, "Dieser Charakter nutzt dann das gewählte Profil; lädt neu", function()
        local n = pickedOther()
        if not n then answer(msg, false, "missing")
        elseif Cfg:UseProfile(n) then UI.AskReload(SWITCHED) end
    end)
    P.copyBtn = guarded(s, "Hierher kopieren", 200, "Die Einstellungen des gewählten Profils ersetzen die von diesem; lädt neu",
        "Wirklich hierher kopieren?", function()
            return L("Noch einmal klicken: alles in „%s“ wird durch „%s“ ersetzt."):format(Cfg:ProfileName() or "",
                pickedOther() or "")
        end, function()
            local n = pickedOther()
            -- At once, without "later": the session still writes into the table that was just replaced.
            if n and Cfg:CopyProfile(n) then ReloadUI() else answer(msg, false, "missing") end
        end)
    s.more(true)
    local input = s.row("Neuer Name", UI.Input(f, 160, "Neuer Name"))
    s.note("Für „Umbenennen“ und „Kopie anlegen“")
    local function named(label, hint, method, done)
        return s.action(label, 170, hint, function()
            local n, name = pickedOther(), input:GetText()
            if not n then answer(msg, false, "missing") return end
            local ok, why = Cfg[method](Cfg, n, name)
            if ok then
                if method == "RenameProfile" then P.other = name end
                input:SetText("")
                s.refresh()
            end
            answer(msg, ok, why, done)
        end)
    end
    P.otherRename = named("Umbenennen", "Gibt dem gewählten Profil den neuen Namen", "RenameProfile", "Umbenannt.")
    P.otherCopy = named("Kopie anlegen", "Legt das gewählte Profil ein zweites Mal unter dem neuen Namen an", "DuplicateProfile", "Kopie angelegt.")
    P.deleteBtn = guarded(s, "Profil löschen", 200, "Geht nur bei Profilen, die kein Charakter nutzt",
        "Wirklich löschen?", function()
            return L("Noch einmal klicken: „%s“ ist danach weg, mit allen Einstellungen und Plätzen."):format(pickedOther() or "")
        end, function()
            local n = pickedOther()
            if not n then answer(msg, false, "missing") return end
            local ok, why = Cfg:DeleteProfile(n)
            if ok then
                P.other = nil
                s.refresh()
            end
            answer(msg, ok, why or "used", "Gelöscht.")
        end)
    s.more(false)
    msg = s.text("")
    P.othersMsg, P.otherName = msg, input  -- tests

    -- A profile per specialization of this character.
    s.more(true)
    s.sub("Profil je Spezialisierung")
    valueRow(s, f, "Gerade aktiv", ns.Theme.color.inkSoft, function()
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
        s.mark(nil)
        s.note("Beim Wechsel der Spezialisierung bietet BoroUI an, mit dem gewählten Profil neu zu laden")
        s.note("Die Zuordnung gilt nur für diesen Charakter. Ein Profil wirkt erst nach /reload, darum fragt BoroUI nach dem Wechsel der Spezialisierung nach, statt mitten im Spiel umzubauen. Wechselst du das Profil von Hand, gilt es auch für die gerade aktive Spezialisierung. Welche Zauber auf den Leisten liegen, tauscht das Spiel selbst.")
    end
    s.more(false)
end

-- Base profiles: a tile per role and a wide one for each "Plakat"; the first click asks.
local function baseProfiles(s, f)
    local UI, W, K = ns.UI, ns.Welcome, ns.DesignKit
    s.section("Basisprofile", "Fertige Profile je Rolle; alle Charaktere mit derselben Rolle teilen sie")
    if not W then
        s.text("Die Basisprofile fehlen in dieser Version.")
        return
    end
    local GAP, TH = 10, 76
    local row = CreateFrame("Frame", nil, f)
    row:SetSize(s.inner, 3 * TH + 2 * GAP)
    local tw = math.floor((s.inner - 2 * GAP) / 3)
    local warn
    row.tiles = {}
    for i, role in ipairs({ "tank", "dps", "healer", "poster", "poster2" }) do
        local p, wide = W.PRESETS[role], i > 3
        local tile
        tile = UI.ActionTile(row, wide and s.inner or tw, TH, p.title, p.points and p.points[1] or "", function()
            if tile.confirm.Click() then return end
            tile.confirm.Arm(L("Wirklich %s?"):format(L(p.title)), function() W.Choose(role, true) end,
                L(not wide and "Noch einmal klicken: „%s“ bekommt die Plätze und Einstellungen der Rolle neu, dieser Charakter wechselt dorthin."
                    or BorometerDB.profiles[W.ProfileName(role)] and "Noch einmal klicken: das Profil „%s“ gibt es schon, es bekommt Design, Maße und Plätze der Vorlage neu. Eine Sicherung davon bleibt."
                    or "Noch einmal klicken: das neue Profil „%s“ wird angelegt, dieser Charakter wechselt dorthin. Dein jetziges bleibt."):format(W.ProfileName(role)))
            -- The question needs the tile's width.
            tile.state:SetText("")
        end)
        -- The three roles side by side, the wide tiles below them, each at the left edge.
        tile:SetPoint("TOPLEFT", row, "TOPLEFT", wide and 0 or (i - 1) * (tw + GAP), wide and -(TH + GAP) * (i - 3) or 0)
        if wide then
            local pic = ns.TilePictures.New(tile, i == 4 and "Poster" or "Poster2")
            pic:SetPoint("LEFT", 10, 0)
            pic:Draw()
            tile.picture = pic
            tile.title:ClearAllPoints()
            tile.title:SetPoint("TOPLEFT", ns.TilePictures.W + 24, -11)
        end
        tile.label = tile.title
        tile.role = role
        row.tiles[role] = tile
        s.search(p.title, tile, p.points and p.points[1] or nil)
    end
    function row:Refresh()
        local cur, suggested = ns.Config:ProfileName(), W.SuggestedRole and W.SuggestedRole()
        for role, tile in pairs(self.tiles) do
            if cur == W.ProfileName(role) then tile:SetOn(true, "In Gebrauch")
            elseif role == suggested then tile:SetOn(false, "Deine Rolle")  -- short: it stands beside the title of a narrow tile
            else tile:SetOn(false, "") end
        end
    end
    s.custom(row, 3 * TH + 2 * GAP + 6)
    warn = s.text("Was das Basisprofil nicht nennt, bleibt, wie du es geändert hast. Erst der zweite Klick wählt; dann lädt die Oberfläche neu.")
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
    s.more(true)
    s.sub("HUD ohne Platten")
    s.action("Testprofil anlegen und laden", 240, "Chat, Quest-Tracker und Minimap ohne Fläche, schmale Leisten, als eigenes Profil", function()
        if InCombatLockdown() then return end
        if ns.Config:ProfileWith(ns.LookPage.TEST_NAME, ns.LookPage.TestData()) then ReloadUI() end
    end)
    s.note("Kopiert dein Profil nach „Ruhig“ und lädt die Oberfläche neu")
    s.note("Dein jetziges Profil bleibt, wie es ist. Zurück geht es unter „Wechseln und kopieren“: dort dein altes Profil wählen.")
    s.more(false)
end

local function share(s, f)
    local UI, Cfg = ns.UI, ns.Config
    local function field()
        local area = UI.TextArea(f, s.inner, 70)
        area.minWidth = 0
        function area:FitWidth(w)
            self:SetWidth(w)
            self.box:SetWidth(w - 16)
        end
        return area
    end
    s.section("Import und Export", "Kurz wie im Edit Mode: nur, was von der Vorgabe abweicht")
    local scope = "all"
    s.row("Bereich", UI.Dropdown(f, 240, Cfg.EXPORT_SCOPES, function() return scope end, function(v) scope = v end))
    s.note("Kurz wie im Edit Mode: nur, was von der Vorgabe abweicht")
    s.mark(nil)
    local out, outMsg = field(), nil
    s.action("Text erzeugen", 150, "Danach ins Feld klicken und Strg+C drücken", function()
        local ok, str, why = pcall(Cfg.ExportProfile, Cfg, scope)
        if not ok then outMsg:SetText(L("Export fehlgeschlagen: ") .. tostring(str)) return end
        if not str then outMsg:SetText(L(REASONS[why] or why or "")) return end
        out:SetText(str)
        out.box:SetFocus()
        outMsg:SetText(L("Text erzeugt (%d Zeichen)."):format(#str))
    end)
    s.custom(out, 78)
    outMsg = s.text("")

    s.sub("Import")
    s.text("Den Text eines BoroUI-Profils einfügen (Strg+V)")
    local inp = field()
    s.custom(inp, 78)
    local name = s.row("Name", UI.Input(f, 160, "z. B. Von Freund"))
    local inMsg
    s.action("Als neues Profil anlegen", 200, "Dieser Charakter wechselt dorthin; lädt neu", function()
        local ok, why = Cfg:ImportProfile(inp.box:GetText(), name:GetText())
        if ok then UI.AskReload(SWITCHED) else answer(inMsg, false, why) end
    end)
    P.mergeBtn = guarded(s, "In dieses Profil übernehmen", 200, "Ändert nur, was der Text enthält; der Rest bleibt",
        "Wirklich übernehmen?", function()
            return L("Noch einmal klicken: was der Text enthält, ersetzt die Werte in „%s“."):format(Cfg:ProfileName() or "")
        end, function()
            local ok, why = Cfg:MergeIntoCurrent(inp.box:GetText())
            if ok then UI.AskReload("Die Werte sind übernommen. Damit sie wirken, muss die Oberfläche neu geladen werden.")
            else answer(inMsg, false, why) end
        end)
    inMsg = s.text("")
    P.exportArea, P.importArea, P.exportMsg, P.importMsg = out, inp, outMsg, inMsg  -- tests
end

function P.Build()
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    thisProfile(s, f)
    otherProfiles(s, f)
    baseProfiles(s, f)
    share(s, f)
    ns.FlatHead.Attach(s, f, { title = "Profile", reset = false })
    return s.finish()
end
