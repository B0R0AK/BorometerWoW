local _, ns = ...

-- Build stamp: `git archive` replaces the placeholder with the commit.
local stamp = "$Format:%h$"
ns.build = stamp:find("Format", 1, true) and "dev" or stamp
