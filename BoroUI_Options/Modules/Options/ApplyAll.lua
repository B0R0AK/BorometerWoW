local ns = BoroUI_NS
local L = ns.L

-- "Apply to all": a quiet button beside a settings row that gives its value to the row's
-- siblings (the other windows, bars or aura blocks with the same row).
local A = {}
ns.ApplyAll = A

A.W = 16   -- fits the free edge of a card, so no row gets narrower
A.SIGN, A.DONE = "»", "✓"

-- key: what the rows edit (a key or a function giving it); siblings(): the keys that exist.
-- Returns the key function the rows must use, and the spec for s.peers.
function A.Peers(label, key, siblings)
    local at  -- the sibling written to right now
    local function own() return type(key) == "function" and key() or key end
    local function now() return at or own() end
    return now, { label = label, each = function(run)
        local mine = own()
        for _, k in ipairs(siblings()) do
            if k ~= mine then
                at = k
                ns.Debug.Guard("ApplyAll", run)  -- an error must not leave the rows on the sibling
            end
        end
        at = nil
    end }
end

-- A choice can show a stored value that is none of its steps: that one is not handed on.
local function known(control)
    local v = control.get()
    local list = control.choices
    if type(list) == "function" then list = list() end
    if not list then return v ~= nil end
    for _, c in ipairs(list) do if c[1] == v then return true end end
    return false
end

-- control: has get, set and onChange. A setter that returns false left its sibling out.
function A.Button(parent, control, spec, refresh)
    local b
    local function tip(text)
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:SetText(text)
        GameTooltip:Show()
    end
    b = ns.UI.Glyph(parent, A.SIGN, function(self)
        if self.disabled or not known(control) then return end
        local v, n = control.get(), 0
        ns.UI.Edit(self, function()
            spec.each(function() if control.set(v) ~= false then n = n + 1 end end)
            if control.onChange then control.onChange() end
            refresh()
        end)
        self.sign:SetText(A.DONE)
        tip(L("Auf %d weitere angewendet: %s"):format(n, L(spec.label)))
    end)
    b:SetWidth(A.W)
    b.control = control  -- tests
    b:HookScript("OnEnter", function() tip(L("Diesen Wert auf alle anwenden: %s"):format(L(spec.label))) end)
    b:HookScript("OnLeave", function(self)
        self.sign:SetText(A.SIGN)
        GameTooltip:Hide()
    end)
    function b:SetEnabled(on)
        self.disabled = not on
        self:SetAlpha(on and 1 or ns.UI.DIM)
        self:EnableMouse(on and true or false)
    end
    b.Known = function() return known(control) end
    return b
end
