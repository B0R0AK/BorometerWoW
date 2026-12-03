local _, ns = ...

-- Language: setting "general.language" = auto | de | en; auto follows the client.
ns.Config:Register("general", { language = "auto" })

local EN = {}
ns.LocaleEN = EN

-- The client's language does not change in a session: asked once.
local client
local function language()
    local o = ns.Config.ready and ns.Config:Get("general")
    local pick = o and o.language or "auto"
    if pick == "de" or pick == "en" then return pick end
    if client == nil then
        if not GetLocale then return "en" end
        client = GetLocale() == "deDE" and "de" or "en"
    end
    return client
end

local L = setmetatable({}, {
    __index = function(_, key)
        if language() == "en" then
            if EN[key] then return EN[key] end
            -- Tests (and /boro debug) collect texts without translation here.
            if ns.LocaleMisses then ns.LocaleMisses[key] = true end
        end
        return key
    end,
    __call = function(self, key)
        if type(key) ~= "string" then return key end
        return self[key]
    end,
})
ns.L = L
ns.Language = language
