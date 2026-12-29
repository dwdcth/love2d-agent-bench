#!/usr/bin/env python3
"""Verify all checked-in Lua submissions against each game's smoke_test.lua, luac, and LuaJIT."""
import json
import pathlib
import shutil
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
GAMES = {
    "tank-high": "tank",
    "tank-low": "tank",
    "bomberman": "bomberman",
    "flappy": "flappy",
    "snake": "snake",
    "breakout": "breakout",
    "tetris": "tetris",
}
AGENTS = ["dsh-tui", "droid", "omp", "claude", "opencode"]

for g, gdir in GAMES.items():
    smoke = ROOT / "games" / gdir / "smoke_test.lua"
    for a in AGENTS:
        sub = ROOT / "submissions" / g / a
        if not sub.exists():
            continue
        files = sorted(p.name for p in sub.glob("*.lua"))
        with tempfile.TemporaryDirectory() as tmp:
            td = pathlib.Path(tmp)
            for f in files:
                shutil.copy2(sub / f, td / f)
            shutil.copy2(smoke, td / "smoke_test.lua")
            sr = subprocess.run(["luajit", "smoke_test.lua"], cwd=td, capture_output=True, text=True)
            lc = subprocess.run(["luac", "-p"] + files, cwd=td, capture_output=True, text=True)
            files_lua = ",".join(json.dumps(f) for f in files)
            expr = f"for _,f in ipairs({{{files_lua}}}) do assert(loadfile(f)) end"
            lj = subprocess.run(["luajit", "-e", expr], cwd=td, capture_output=True, text=True)
            ok = sr.returncode == 0 and lc.returncode == 0 and lj.returncode == 0
            print(f"[{g:10s}] {a:9s} smoke={'OK' if sr.returncode==0 else 'FAIL'} luac={'OK' if lc.returncode==0 else 'FAIL'} luajit={'OK' if lj.returncode==0 else 'FAIL'} {'PASS' if ok else 'FAIL'}")
