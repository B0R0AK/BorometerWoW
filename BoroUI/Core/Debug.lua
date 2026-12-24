local _, ns = ...

local Debug = {}
ns.Debug = Debug

local seen = {}
-- Caught errors in the order they first came: { text, n } (/boro status).
Debug.errors = {}

-- The first argument is translated (ns.L); formatted texts translate their pattern before format.
function Debug.Print(first, ...)
    if type(first) == "string" and ns.L then first = ns.L(first) end
    print(ns.Theme and ns.Theme:Code(ns.Theme.color.gold) .. "BoroUI|r" or "BoroUI", first, ...)
end

-- Runs fn in an error boundary. One broken module or skin must not stop the rest.
function Debug.Guard(label, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        local key = label .. tostring(err)
        local known = seen[key]
        if known then
            known.n = known.n + 1
        else
            known = { text = "[" .. label .. "] " .. tostring(err), n = 1 }
            seen[key] = known
            Debug.errors[#Debug.errors + 1] = known
            -- With BugGrabber installed the error goes to it, like any other addon's error.
            local handler = rawget(_G, "BugGrabber") and type(geterrorhandler) == "function" and geterrorhandler()
            if handler then
                pcall(handler, "BoroUI [" .. label .. "]: " .. tostring(err))
            else
                Debug.Print("|cffe0644fError|r in " .. label .. ": " .. tostring(err))
            end
        end
    end
    return ok
end

-- Wall-clock cost of fn over n calls, in ms. Use with /run for hot-path experiments.
function Debug.Profile(label, fn, n)
    n = n or 1000
    local t0 = debugprofilestop()
    for _ = 1, n do fn() end
    local ms = debugprofilestop() - t0
    Debug.Print(("%s: %.3f ms total, %.4f ms/call"):format(label, ms, ms / n))
    return ms
end
