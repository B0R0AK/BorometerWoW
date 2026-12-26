#!/usr/bin/env python3
"""Syntax check (Lua 5.1) for every .lua file of both addons, plus: every file is listed in its
TOC and vice versa, both TOCs agree on version and client, and the two addons meet only where
they should (BoroUI_Options reads BoroUI's tables from BoroUI_NS; BoroUI reaches the options
through its loader)."""
import pathlib
import re
import sys

from lupa import lua51

root = pathlib.Path(__file__).resolve().parent.parent
ADDONS = ["BoroUI", "BoroUI_Options"]
# Core files that name a table of BoroUI_Options: inside ns.WithOptions, or after a test for nil.
# A new file here means a new way from the core into the options; keep it going through the loader.
OPTIONS_CALLERS = {
    "Core/Mover.lua", "Core/MoverFit.lua", "Core/MoverSnap.lua", "Core/Slash.lua", "Modules/DamageMeterSkin/DetailsLook.lua",
    "Modules/Options/Hub.lua", "Modules/Options/Widgets.lua", "Modules/OwnFrames/AuraRoles.lua",
    "Modules/RaidControl/Card.lua", "Modules/Skins/Skins.lua", "Modules/XPBar/Tooltip.lua",
}

lua = lua51.LuaRuntime()
check = lua.eval("function(p) local f, e = loadfile(p) return e end")
errors = []
files, heads = {}, {}
for name in ADDONS:
    addon = root / name
    for path in sorted(addon.rglob("*.lua")):
        err = check(str(path))
        if err:
            errors.append(err)
    lines = (addon / f"{name}.toc").read_text().splitlines()
    heads[name] = {k: v.strip() for k, v in (l[3:].split(":", 1) for l in lines if l.startswith("## ") and ":" in l)}
    toc = [l.strip().replace("\\", "/") for l in lines if l.strip().endswith(".lua")]
    on_disk = {p.relative_to(addon).as_posix() for p in addon.rglob("*.lua") if not p.name.startswith("_")}
    for missing in sorted(on_disk - set(toc)):
        errors.append(f"{missing}: not in {name}.toc")
    for ghost in sorted(set(toc) - on_disk):
        errors.append(f"{ghost}: in {name}.toc but missing on disk")
    if len(toc) != len(set(toc)):
        errors.append(f"{name}.toc lists a file twice")
    files[name] = {rel: (addon / rel).read_text() for rel in on_disk}

core, options = heads["BoroUI"], heads["BoroUI_Options"]
for key in ("Interface", "Version"):
    if core.get(key) != options.get(key):
        errors.append(f"## {key} differs between BoroUI.toc and BoroUI_Options.toc")
if options.get("LoadOnDemand") != "1" or options.get("Dependencies") != "BoroUI" or "SavedVariables" in options:
    errors.append("BoroUI_Options.toc: needs LoadOnDemand 1 and Dependencies BoroUI, and no SavedVariables")

# One shared table, one way to it.
for rel, text in sorted(files["BoroUI_Options"].items()):
    if text.split("\n", 1)[0] != "local ns = BoroUI_NS":
        errors.append(f"BoroUI_Options/{rel}: first line must be 'local ns = BoroUI_NS'")
for rel, text in sorted(files["BoroUI"].items()):
    if "BoroUI_NS" in text and rel not in ("Core/Init.lua", "Core/OptionsLoader.lua"):
        errors.append(f"BoroUI/{rel}: only Core/Init.lua sets BoroUI_NS; core files use their own ns")

# Tables only BoroUI_Options defines must not be named by new core files.
assign = re.compile(r"^ns\.(\w+)\s*=", re.M)
only_options = {n for t in files["BoroUI_Options"].values() for n in assign.findall(t)}
only_options -= {n for t in files["BoroUI"].values() for n in assign.findall(t)}
uses = re.compile(r"\bns\.(%s)\b" % "|".join(sorted(only_options)))
for rel, text in sorted(files["BoroUI"].items()):
    found = sorted(set(uses.findall(text)))
    if found and rel not in OPTIONS_CALLERS and not rel.startswith("Locale/"):
        errors.append(f"BoroUI/{rel}: names {', '.join('ns.' + n for n in found)} of BoroUI_Options; "
                      "open it through ns.WithOptions (Core/OptionsLoader.lua), then list the file in tools/syntax.py")
for rel in sorted(OPTIONS_CALLERS):
    if not uses.search(files["BoroUI"].get(rel, "")):
        errors.append(f"tools/syntax.py: {rel} no longer names a table of BoroUI_Options; drop it from OPTIONS_CALLERS")

if errors:
    sys.exit("\n".join(errors))
print("syntax ok, " + ", ".join(f"{len(files[n])} files in {n}.toc" for n in ADDONS))
