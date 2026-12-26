local _, ns = ...

-- Backups: a copy of a profile, made before a big reset or overwrite. They live in
-- BorometerDB.backups[profile name], oldest first, and survive a reload.
local Config = ns.Config

local MAX = 5     -- backups per profile; the oldest goes
local QUIET = 60  -- seconds in which the same reason makes no second backup

local function list(name, make)
    local d = BorometerDB
    if make then d.backups = d.backups or {} end
    local all = d.backups
    if not all then return nil end
    if make then all[name] = all[name] or {} end
    return all[name]
end

-- why: the reason as a German text ("vor: ..."), arg: a name that text mentions.
-- name: the profile; without it the one this character uses.
function Config:Backup(why, arg, name)
    name = name or self:ProfileName()
    local p = name and BorometerDB.profiles[name]
    if type(p) ~= "table" then return false end
    local now = time and time() or 0
    local l = list(name, true)
    for _, b in ipairs(l) do
        if b.why == why and b.arg == arg and math.abs(now - b.at) < QUIET then return false end
    end
    -- db: the data's version, so a later BoroUI can bring an old backup up to date.
    l[#l + 1] = { at = now, why = why, arg = arg, db = Config.DB_VERSION, p = ns.Copy(p) }
    while #l > MAX do table.remove(l, 1) end
    return true
end

-- The backups of a profile, oldest first (read only).
function Config:Backups(name)
    return list(name or self:ProfileName()) or {}
end

-- The profile becomes backup i again; what it holds now is backed up first.
-- The session still writes into the old table: reload at once after this.
function Config:RestoreBackup(i, name)
    name = name or self:ProfileName()
    local b = self:Backups(name)[i]
    if not b then return false end
    self:Backup("vor: Sicherung zurückholen", nil, name)
    local p = ns.Copy(b.p)
    if type(b.db) == "number" and b.db < Config.DB_VERSION then self:MigrateProfile(p, b.db) end
    BorometerDB.profiles[name] = p
    return true
end

function Config:DeleteBackup(i, name)
    name = name or self:ProfileName()
    local l = list(name)
    if not (l and l[i]) then return false end
    table.remove(l, i)
    if #l == 0 then BorometerDB.backups[name] = nil end
    return true
end
