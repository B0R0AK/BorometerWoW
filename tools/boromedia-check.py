#!/usr/bin/env python3
"""BoroMedia: loads Media.lua under Lua 5.1 with a LibStub stand-in and checks it against the files.

- with and without LibSharedMedia at load time (retry on ADDON_LOADED), for both screen tiers
- every registered path is a file in BoroUI/BoroMedia/Textures, spelled exactly; no file is left unregistered
- every bar exists in each tier folder, in the size tools/gen-boromedia.py writes
- frames, spark and glows exist in each tier folder too, in their own sizes
"""
import ast
import pathlib
import re
import struct
import sys

from lupa import lua51

root = pathlib.Path(__file__).resolve().parent.parent
addon = root / "BoroUI" / "BoroMedia"
textures = addon / "Textures"
PREFIX = "Interface\\AddOns\\BoroUI\\BoroMedia\\Textures\\"

gen = (root / "tools" / "gen-boromedia.py").read_text()
TIERS = ast.literal_eval(re.search(r"^TIERS = (\{.*\})", gen, re.M).group(1))
BAR_EXT = ast.literal_eval(re.search(r"^BAR_EXT = (.*)$", gen, re.M).group(1))
EXTRA_SIZES = ast.literal_eval(re.search(r"^EXTRA_SIZES = (\{.*\})$", gen, re.M).group(1))

HARNESS = """
local path, screenHeight, withLib = ...
local registered, frames = {}, {}
local lsm = { Register = function(_, kind, name, file)
    registered[#registered + 1] = { kind = kind, name = name, file = file }
    return true
end }
local function install() LibStub = function(name, silent) return name == "LibSharedMedia-3.0" and lsm or nil end end
LibStub, BorometerMedia, BoroMedia = nil, nil, nil
if withLib then install() end
GetPhysicalScreenSize = screenHeight and function() return screenHeight * 16 / 9, screenHeight end or nil
CreateFrame = function()
    local f = { events = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:SetScript(_, fn) self.handler = fn end
    frames[#frames + 1] = f
    return f
end
local ns = {}
assert(loadfile(path))("BoroMedia", ns)
assert(BoroMedia == BorometerMedia and ns.media == BorometerMedia, "both globals name one table")
if not withLib then
    assert(#registered == 0 and #frames == 1 and frames[1].events.ADDON_LOADED, "waits for the library")
    frames[1].handler(frames[1], "ADDON_LOADED", "Other")
    assert(#registered == 0 and frames[1].events.ADDON_LOADED, "keeps waiting")
    install()
    frames[1].handler(frames[1], "ADDON_LOADED", "Plater")
    assert(#registered > 0 and not frames[1].events.ADDON_LOADED, "registers once the library is there")
else
    assert(#frames == 0, "no frame when the library is already loaded")
end
local out = {}
for i, r in ipairs(registered) do
    assert(BorometerMedia[r.kind][r.name] == r.file, "registered path equals the global table: " .. r.name)
    out[i] = r.kind .. "\\t" .. r.name .. "\\t" .. r.file
end
local all = {}
for dpi, set in pairs(BorometerMedia.paths) do
    for kind, list in pairs(set) do
        for name, file in pairs(list) do all[#all + 1] = dpi .. "\\t" .. kind .. "\\t" .. name .. "\\t" .. file end
    end
end
return BorometerMedia.dpi, table.concat(out, "\\n"), table.concat(all, "\\n")
"""


def size(path):
    data = path.read_bytes()
    if path.suffix == ".png":
        assert data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR", f"{path.name}: not a PNG"
        w, h, depth, colour, _, _, interlace = struct.unpack(">IIBBBBB", data[16:29])
        assert (depth, colour, interlace) == (8, 6, 0), f"{path.name}: not 8-bit RGBA, non-interlaced"
        return w, h
    kind, w, h, bpp = data[2], *struct.unpack("<HH", data[12:16]), data[16]
    assert (kind, bpp) == (2, 32), f"{path.name}: not an uncompressed 32-bit TGA"
    assert len(data) == 18 + w * h * 4, f"{path.name}: wrong length"
    return w, h


def main():
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    run = lua.eval("function(src, ...) return assert(loadstring(src))(...) end")
    errors = []
    on_disk = {p.relative_to(textures).as_posix() for p in textures.rglob("*") if p.is_file()}
    seen = set()
    names = None
    for height, expect in ((None, 96), (1080, 96), (1439, 96), (1440, 144), (2160, 144)):
        for with_lib in (True, False):
            dpi, reg, every = run(HARNESS, str(addon / "Media.lua"), height, with_lib)
            if dpi != expect:
                errors.append(f"screen height {height}: tier {dpi}, expected {expect}")
            rows = [line.split("\t") for line in reg.split("\n")]
            if names is None:
                names = sorted((k, n) for k, n, _ in rows)
            elif names != sorted((k, n) for k, n, _ in rows):
                errors.append("the registered names differ between tiers or load orders")
            for kind, name, file in rows:
                if "\\DPI" in file and f"\\DPI{dpi}\\" not in file:
                    errors.append(f"{name}: {file} is not from tier {dpi}")
            for line in every.split("\n"):
                tier, kind, name, file = line.split("\t")
                if not file.startswith(PREFIX):
                    errors.append(f"{name}: path outside the addon: {file}")
                    continue
                rel = file[len(PREFIX):].replace("\\", "/")
                seen.add(rel)
                if rel not in on_disk:
                    errors.append(f"{name}: {rel} missing in BoroUI/BoroMedia/Textures")
    for extra in sorted(on_disk - seen):
        errors.append(f"{extra}: in BoroUI/BoroMedia/Textures but not registered")

    bars = None
    for dpi, want in sorted(TIERS.items()):
        folder = textures / f"DPI{dpi}"
        files = sorted(p for p in folder.glob("*") if p.is_file())
        stems = {p.name for p in files}
        if bars is None:
            bars = stems
        elif bars != stems:
            errors.append(f"DPI{dpi}: other bars than the first tier: {sorted(bars ^ stems)}")
        for p in files:
            if p.suffix != "." + BAR_EXT:
                errors.append(f"DPI{dpi}/{p.name}: bars are .{BAR_EXT}")
            elif size(p) != tuple(EXTRA_SIZES.get(p.stem, {}).get(dpi, want)):
                errors.append(f"DPI{dpi}/{p.name}: {size(p)}, expected {tuple(EXTRA_SIZES.get(p.stem, {}).get(dpi, want))}")
        for p in files:
            if not p.stem.endswith("_hg") and p.stem not in ("absorb", "heilung", "hintergrund") \
                    and p.stem not in EXTRA_SIZES \
                    and p.stem + "_hg" + p.suffix not in stems:
                errors.append(f"DPI{dpi}/{p.name}: no matching _hg background")
    if sorted(p.name for p in textures.iterdir() if p.is_dir()) != sorted(f"DPI{d}" for d in TIERS):
        errors.append("tier folders do not match TIERS in tools/gen-boromedia.py")
    for p in sorted(textures.glob("*")):
        if p.is_dir():
            continue
        errors.append(f"{p.name}: every texture belongs in a tier folder")
    if errors:
        sys.exit("\n".join(dict.fromkeys(errors)))
    print(f"boromedia ok, {len(names)} names, {len(on_disk)} files, tiers {sorted(TIERS)}")


if __name__ == "__main__":
    main()
