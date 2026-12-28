local ADDON, ns = ...

ns.name = ADDON
-- The one global for BoroUI's tables: the files of BoroUI_Options read them from it (OptionsLoader.lua).
BoroUI_NS = ns
ns.version = C_AddOns and C_AddOns.GetAddOnMetadata(ADDON, "Version") or "dev"

-- Secret values exist from 12.0. The fallback keeps Core testable outside the client.
ns.IsSecret = issecretvalue or function() return false end
-- A usable plain value: not secret and not nil. A secret must never be compared, so that test is first.
function ns.QuietEvents(f)
    if type(f) ~= "table" or type(f.UnregisterAllEvents) ~= "function" then return false end
    return (pcall(f.UnregisterAllEvents, f)) and true or false
end

function ns.IsPlain(v) return not ns.IsSecret(v) and v ~= nil end

-- Sets a texture's tex coords (the part of the picture that is shown), unless it has a mask: a mask cuts
-- a texture into a shape, and the game throws an error on new tex coords for such a texture.
-- Returns false when it was left alone.
function ns.TexCoord(tex, ...)
    local masks = tex.GetNumMaskTextures and tex:GetNumMaskTextures()
    if type(masks) == "number" and masks > 0 then return false end
    tex:SetTexCoord(...)
    return true
end

-- Hides a Blizzard frame with the widget's own Hide.
function ns.HideBase(frame)
    local hide = rawget(frame, "HideBase") or frame.Hide
    return hide(frame)
end

-- A deep copy of plain settings (tables of tables, numbers, strings, booleans).
function ns.Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = ns.Copy(v) end
    return out
end

local modules, order = {}, {}
ns.modules = modules

local ModuleProto = {}
ModuleProto.__index = ModuleProto

function ModuleProto:IsEnabled()
    return self.enabled
end

function ns:NewModule(name)
    assert(not modules[name], "duplicate module " .. name)
    local m = setmetatable({ name = name, enabled = false }, ModuleProto)
    modules[name] = m
    order[#order + 1] = m
    return m
end

function ns:GetModule(name)
    return modules[name]
end

function ns:EnableModule(name)
    local m = modules[name]
    if not m or m.enabled then return end
    m.enabled = true
    if m.OnEnable then ns.Debug.Guard(name .. ":OnEnable", m.OnEnable, m) end
end

function ns:DisableModule(name)
    local m = modules[name]
    if not m or not m.enabled then return end
    m.enabled = false
    if m.OnDisable then ns.Debug.Guard(name .. ":OnDisable", m.OnDisable, m) end
end

-- Called once from Config after SavedVariables are ready.
function ns:StartModules()
    -- The global look first: modules build their frames from Theme's tokens.
    if ns.Look then ns.Debug.Guard("Look:Apply", ns.Look.Apply, ns.Look) end
    for _, m in ipairs(order) do
        if m.OnInitialize then ns.Debug.Guard(m.name .. ":OnInitialize", m.OnInitialize, m) end
    end
    for _, m in ipairs(order) do
        if ns.Config:IsModuleEnabled(m.name) then ns:EnableModule(m.name) end
    end
end
