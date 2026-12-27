local ns = BoroUI_NS
local L = ns.L

-- The list of backups on the settings page "Profile" (the backups themselves: Core/Backups.lua).
local B = {}
ns.ProfileBackups = B

-- The backups of this profile, newest first: when and why, bring back, delete.
function B.List(s, f)
    local UI, Cfg, Theme, K = ns.UI, ns.Config, ns.Theme, ns.DesignKit
    local ROW, count, rows = 30, 0, {}
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(s.inner, ROW)
    box.minWidth = 440
    local empty = Theme:Text(box, nil, Theme.color.dimmer, "hint")
    empty:SetPoint("LEFT", 0, 0)
    empty:SetText(L("Noch keine Sicherung. Die erste entsteht vor dem nächsten Zurücksetzen, Kopieren oder Import."))
    local function row(i)
        if rows[i] then return rows[i] end
        local r = CreateFrame("Frame", nil, box)
        r:SetHeight(ROW - 4)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
        r:SetPoint("RIGHT", box, "RIGHT", 0, 0)
        r.delete = UI.Button(r, "Löschen", 120, function()
            if r.delete.confirm.Click() then return end
            r.delete.confirm.Arm(L("Wirklich löschen?"), function()
                Cfg:DeleteBackup(r.index)
                box:Refresh()
            end)
        end)
        r.delete:SetPoint("RIGHT", 0, 0)
        r.delete.confirm = K.Confirm(r.delete, "Löschen", 6)
        r.restore = UI.Button(r, "Zurückholen", 156, function()
            if r.restore.confirm.Click() then return end
            r.restore.confirm.Arm(L("Wirklich zurückholen?"), function()
                -- Like the base profiles: not in combat (combat lockdown: the game locks its frames).
                if InCombatLockdown() then
                    box.msg:SetText(L("Im Kampf geht das nicht; nach dem Kampf noch einmal."))
                    return
                end
                -- At once, without "later": the session still writes into the table that was just replaced.
                if Cfg:RestoreBackup(r.index) then ReloadUI() end
            end, L("Noch einmal klicken: „%s“ wird wieder wie in dieser Sicherung. Der jetzige Stand wird vorher gesichert; lädt sofort neu."):format(Cfg:ProfileName() or ""))
        end)
        r.restore:SetPoint("RIGHT", r.delete, "LEFT", -6, 0)
        r.restore.confirm = K.Confirm(r.restore, "Zurückholen", 6, box.msg)
        r.text = Theme:Text(r, nil, Theme.color.inkSoft, "label")
        r.text:SetPoint("LEFT", 0, 0)
        r.text:SetPoint("RIGHT", r.restore, "LEFT", -8, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        rows[i] = r
        return r
    end
    function box:Refresh()
        local list, was = Cfg:Backups(), count
        count = #list
        for i = 1, count do
            local r, b = row(i), list[count - i + 1]
            r.index = count - i + 1
            -- date: the player's local time.
            r.text:SetText(date(L("%d.%m.%Y"), b.at) .. " " .. date("%H:%M", b.at) .. " · "
                .. (b.arg and L(b.why):format(b.arg) or L(b.why)))
            r:Show()
        end
        for i = count + 1, #rows do rows[i]:Hide() end
        empty:SetShown(count == 0)
        self:SetHeight(self:DynHeight())
        if count ~= was and f.Relayout then f.Relayout() end
    end
    function box:FitWidth(w) self:SetWidth(w) end
    function box:DynHeight() return math.max(1, count) * ROW end
    box.rows, box.empty = rows, empty  -- tests
    return box
end
