local _, ns = ...

-- Build stamp: `git archive` replaces the placeholder with the commit (see .gitattributes,
-- export-subst), so a test package shows which commit it is (settings window, /bm version).
-- In a checkout the placeholder stays; then the stamp reads "dev".
local stamp = "$Format:%h$"
ns.build = stamp:find("Format", 1, true) and "dev" or stamp
