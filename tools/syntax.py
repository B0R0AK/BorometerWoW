#!/usr/bin/env python3
"""Syntax check (Lua 5.1) for every .lua file, plus: every file is listed in the TOC and vice versa.
Covers each addon folder of the repo (the TOC carries the folder's name)."""
import pathlib
import sys

from lupa import lua51

root = pathlib.Path(__file__).resolve().parent.parent
ADDONS = ("BoroUI", "BoroMedia")
lua = lua51.LuaRuntime()
check = lua.eval("function(p) local f, e = loadfile(p) return e end")
errors = []
report = []
for name in ADDONS:
    addon = root / name
    for path in sorted(addon.rglob("*.lua")):
        err = check(str(path))
        if err:
            errors.append(err)

    toc_name = name + ".toc"
    toc = [l.strip().replace("\\", "/") for l in (addon / toc_name).read_text().splitlines()
           if l.strip().endswith(".lua")]
    on_disk = {p.relative_to(addon).as_posix() for p in addon.rglob("*.lua") if not p.name.startswith("_")}
    for missing in sorted(on_disk - set(toc)):
        errors.append(f"{missing}: not in {toc_name}")
    for ghost in sorted(set(toc) - on_disk):
        errors.append(f"{ghost}: in {toc_name} but missing on disk")
    report.append(f"{len(on_disk)} files in {toc_name}")

if errors:
    sys.exit("\n".join(errors))
print("syntax ok, " + ", ".join(report))
