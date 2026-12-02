#!/usr/bin/env python3
"""Writes BoroUI/Skins/DetailsProfileData.lua from tools/details-profile.json (the Details! profile
template "BoroUI", Skins/DetailsProfile.lua).

The JSON holds only settings: a short list of profile keys (number format, update speed, segments,
window sizes, fades) and the two windows (instances) of the template with their look and place. It
was cleaned once from a player's own export ("D!ProfileV2-"): no playerData, no globaData, no names,
no runtime state of the windows (segment, session). This script refuses keys and strings that do
not belong in a template, so a later edit of the JSON cannot slip personal data in.

    python3 tools/gen-details-profile.py          write the Lua file
    python3 tools/gen-details-profile.py --check  exit 1 when the Lua file differs (tools/check.sh)

JSON to Lua: objects become tables, arrays sequences; keys made of digits become integer keys
(Details stores sides, menu anchors and row texts under numbers).
"""
import json
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parent.parent
SRC = root / "tools" / "details-profile.json"
OUT = root / "BoroUI" / "Skins" / "DetailsProfileData.lua"

# Profile keys the template may set (look and behaviour of the meter, nothing about the player).
PROFILE_KEYS = {
    "numerical_system", "numerical_system_symbols", "ps_abbreviation", "total_abbreviation", "time_type",
    "time_type_original", "update_speed", "segments_amount", "segments_amount_to_save",
    "segments_amount_boss_wipes", "remove_realm_from_name", "use_row_animations", "animate_scroll",
    "use_scroll", "scroll_speed", "instances_segments_locked", "profile_save_pos", "profile_keep_window_sizes",
    "new_window_size", "max_window_size", "window_clamp", "fade_speed", "row_fade_in", "row_fade_out",
    "windows_fade_in", "windows_fade_out", "use_self_color", "disable_window_groups", "disable_stretch_button",
    "disable_lock_ungroup_buttons", "disable_reset_button", "instances_menu_click_to_open",
    "instances_disable_bar_highlight", "track_item_level", "font_faces", "font_sizes",
}
# Keys that never go into the template, at any depth: the personal parts of an export, names of
# reports and chat targets, the window's runtime state.
FORBIDDEN = {
    "playerData", "globaData", "__char_profiles", "report_to_who", "report_where", "data_broker_text",
    "chat_tab_embed", "tab_name", "segmento", "segmento_user", "sessionId", "sessionId_user", "sessionType",
    "sessionType_user", "SegmentType", "tempId", "overallByUser", "StatusBarSaved", "run_code",
}
# Every string is a path, a BoroUI media name or one of Details' own tokens.
STRING_OK = re.compile(
    r"^(|Interface\\.*|Spells\\.*|World\\.*|BoroUI( (Anton|Text|Flach|Fläche|Kopf))?|"
    r"LOW|MEDIUM|BOTTOMRIGHT|BOTTOMLEFT|TOPRIGHT|TOPLEFT|Fade|all|icon|statusbar|left|right|top|middle|"
    r"in|out|auto|Friz Quadrata TT|[(),]|\{name\}|\{data[123]\}[ .(),%{}data123]*)$")

LUA_KEYWORDS = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local",
                "nil", "not", "or", "repeat", "return", "then", "true", "until", "while"}


def validate(data):
    errors = []
    if set(data) != {"profile", "instances"}:
        errors.append(f"top level must be profile and instances, is {sorted(data)}")
    for k in data.get("profile", {}):
        if k not in PROFILE_KEYS:
            errors.append(f"profile key not in the template list: {k}")

    def walk(x, path):
        if isinstance(x, dict):
            for k, v in x.items():
                if k in FORBIDDEN:
                    errors.append(f"forbidden key {path}.{k}")
                walk(v, f"{path}.{k}")
        elif isinstance(x, list):
            for i, v in enumerate(x):
                walk(v, f"{path}[{i + 1}]")
        elif isinstance(x, str) and not STRING_OK.match(x):
            errors.append(f"string not allowed in a template at {path}: {x!r}")
        elif x is None:
            errors.append(f"null at {path}")

    walk(data, "")
    if len(data.get("instances", [])) != 2:
        errors.append("the template has two windows")
    return errors


def lua_key(k):
    if k.isdigit():
        return f"[{int(k)}]"
    if re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", k) and k not in LUA_KEYWORDS:
        return k
    return "[" + lua_value(k) + "]"


def lua_value(x, ind=0):
    if isinstance(x, bool):
        return "true" if x else "false"
    if isinstance(x, (int, float)):
        return repr(x)
    if isinstance(x, str):
        return '"' + x.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if isinstance(x, list):
        items = [lua_value(v, ind + 1) for v in x]
    else:
        items = [lua_key(k) + " = " + lua_value(x[k], ind + 1) for k in sorted(x)]
    one = "{ " + ", ".join(items) + " }" if items else "{}"
    if len(one) + ind * 4 <= 110 and "\n" not in one:
        return one
    pad = "    " * (ind + 1)
    return "{\n" + "".join(pad + it + ",\n" for it in items) + "    " * ind + "}"


def render(data):
    head = ("-- GENERATED by tools/gen-details-profile.py from tools/details-profile.json. Do not edit:\n"
            "-- change the JSON and run the script (tools/check.sh compares both).\n"
            "-- The Details! profile template \"BoroUI\" (Skins/DetailsProfile.lua): settings only, no names.\n"
            "local _, ns = ...\n\n")
    return head + "ns.DetailsProfileData = " + lua_value(data) + "\n"


def main():
    data = json.loads(SRC.read_text(encoding="utf-8"))
    errors = validate(data)
    if errors:
        sys.exit("details-profile.json:\n  " + "\n  ".join(errors))
    text = render(data)
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            sys.exit("BoroUI/Skins/DetailsProfileData.lua differs from tools/details-profile.json: "
                     "run python3 tools/gen-details-profile.py")
        print("details profile data ok")
        return
    OUT.write_text(text, encoding="utf-8")
    print(f"wrote {OUT.relative_to(root)}")


if __name__ == "__main__":
    main()
