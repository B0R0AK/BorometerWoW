#!/usr/bin/env python3
"""Runs the smoke tests under Lua 5.1 (the client's dialect) via lupa: smoke_core.lua (BoroUI
without BoroUI_Options, a fresh Lua state per mode), then smoke_test.lua (both addons)."""
import pathlib
import sys

from lupa import lua51

root = pathlib.Path(__file__).resolve().parent.parent


def run(name, *args):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute("print = print")
    try:
        chunk = lua.eval("loadfile")(str(root / "tools" / name))
        if chunk is None:
            sys.exit(f"cannot load {name}")
        chunk(str(root), *args)
    except lua51.LuaError as exc:
        sys.exit(str(exc))


for mode in ("core", "welcome", "first"):
    run("smoke_core.lua", mode)
if "--core" not in sys.argv:
    run("smoke_test.lua")
