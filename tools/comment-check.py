#!/usr/bin/env python3
"""Proves that a change touched only comments: compares every Lua file under BoroUI/ and BoroUI_Options/
with the same file at a git revision, comments and blank lines removed.
Usage: python3 tools/comment-check.py <revision>   (exit 1 on any code difference)"""
import pathlib
import re
import subprocess
import sys

LONG = re.compile(r"\[(=*)\[")


def strip(src):
    out, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if c in "\"'":
            j = i + 1
            while j < n and src[j] != c:
                j += 2 if src[j] == "\\" else 1
            out.append(src[i:j + 1])
            i = j + 1
        elif src.startswith("--", i):
            m = LONG.match(src, i + 2)
            if m:
                end = src.find("]" + m.group(1) + "]", m.end())
                i = n if end < 0 else end + len(m.group(1)) + 2
            else:
                end = src.find("\n", i)
                i = n if end < 0 else end
        elif c == "[" and LONG.match(src, i):
            m = LONG.match(src, i)
            end = src.find("]" + m.group(1) + "]", m.end())
            end = n if end < 0 else end + len(m.group(1)) + 2
            out.append(src[i:end])
            i = end
        else:
            out.append(c)
            i += 1
    lines = [l.rstrip() for l in "".join(out).split("\n")]
    return [l for l in lines if l]


def main():
    rev = sys.argv[1]
    root = pathlib.Path(__file__).resolve().parent.parent
    bad = 0
    for path in sorted([*(root / "BoroUI").rglob("*.lua"), *(root / "BoroUI_Options").rglob("*.lua")]):
        rel = path.relative_to(root).as_posix()
        old = subprocess.run(["git", "show", f"{rev}:{rel}"], cwd=root, capture_output=True)
        if old.returncode != 0:
            print(f"NEW  {rel}")
            bad += 1
            continue
        a, b = strip(old.stdout.decode("utf-8")), strip(path.read_text(encoding="utf-8"))
        if a != b:
            bad += 1
            for k, (x, y) in enumerate(zip(a, b)):
                if x != y:
                    print(f"DIFF {rel}\n  old: {x}\n  new: {y}")
                    break
            else:
                print(f"DIFF {rel}: {len(a)} code lines before, {len(b)} now")
    print("comments only" if not bad else f"{bad} files with code changes")
    sys.exit(1 if bad else 0)


main()
