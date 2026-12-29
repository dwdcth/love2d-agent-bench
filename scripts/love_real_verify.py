import os
#!/usr/bin/env python3
"""Real LÖVE 11.5 runtime verification + static audit on temporary copies.

Never modifies original worktrees. Copies each worktree into suite-results/love_verify_tmp,
runs LÖVE 11.5 for 30 frames with simulated key input, captures a PNG screenshot into
suite-results/screenshots/<game>/<agent>.png, exits cleanly, and records pass/fail + static issues.
"""
import json
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
LOVE_BIN = os.environ.get("LOVE_BIN") or shutil.which("love") or "/Applications/love.app/Contents/MacOS/love"
SHOT_DIR = ROOT / "results" / "screenshots"

GAME_SPECS = {
    "tank-high": (ROOT / "submissions" / "tank-high", (640, 640), "space"),
    "bomberman": (ROOT / "submissions" / "bomberman", (600, 520), "space"),
    "flappy": (ROOT / "submissions" / "flappy", (480, 640), "space"),
    "snake": (ROOT / "submissions" / "snake", (560, 560), "up"),
    "breakout": (ROOT / "submissions" / "breakout", (640, 480), "space"),
    "tetris": (ROOT / "submissions" / "tetris", (420, 560), "rotate"),
    "tank-low": (ROOT / "submissions" / "tank-low", (640, 640), "space"),
}
AGENTS = ["claude", "opencode", "omp", "droid", "dsh-tui"]

CJK_RE = re.compile(r"[\u4e00-\u9fff]")
SETCOLOR_RE = re.compile(r"setColor\s*\(([^)]*)\)")
PRINT_RE = re.compile(r"love\.graphics\.printf?\s*\(([^)]*)\)")
VALID_GFX = {
    "setColor", "getColor", "rectangle", "circle", "line", "polygon", "print", "printf",
    "setBackgroundColor", "getBackgroundColor", "getWidth", "getHeight", "getDimensions",
    "newFont", "getFont", "setFont", "push", "pop", "translate", "rotate", "scale", "origin",
    "setLineWidth", "getLineWidth", "clear", "arc", "ellipse", "point", "points",
    "setCanvas", "newCanvas", "draw", "setBlendMode", "newImage", "setNewFont",
    "setLineStyle", "setLineJoin", "reset", "setScissor", "getScissor", "stencil",
    "setStencilTest", "captureScreenshot", "newText",
}


def strip_lua_comments(text: str) -> str:
    text = re.sub(r"--\[\[.*?\]\]", "", text, flags=re.S)
    return "\n".join(re.sub(r"--.*$", "", line) for line in text.splitlines())


def static_audit(wt: pathlib.Path, expect_win):
    mp = wt / "main.lua"
    cp = wt / "conf.lua"
    gp = wt / "game.lua"
    issues = []
    if not mp.exists() or not gp.exists() or not cp.exists():
        return ["missing_core_lua"], "?"

    mtxt = strip_lua_comments(mp.read_text(encoding="utf-8", errors="replace"))
    gtxt = strip_lua_comments(gp.read_text(encoding="utf-8", errors="replace"))
    ctxt = strip_lua_comments(cp.read_text(encoding="utf-8", errors="replace"))

    for m in SETCOLOR_RE.finditer(mtxt):
        expr = m.group(1)
        # Skip expressions dividing by 255 or indexing tables like c[1], c[2], c[3]
        cleaned = re.sub(r"\[\s*\d+\s*\]", "", expr)
        if "/ 255" in cleaned or "/255" in cleaned:
            continue
        nums = [float(x) for x in re.findall(r"(?<![\w.])\d+(?:\.\d+)?(?![\w.])", cleaned)]
        if any(n > 1.5 for n in nums[:3]):
            issues.append(f"0..255_color({expr.strip()[:28]})")
            break

    cjk_hits = [m.group(1).strip() for m in PRINT_RE.finditer(mtxt) if CJK_RE.search(m.group(1))]
    if cjk_hits and "newFont(" not in mtxt:
        issues.append(f"CJK_no_font({len(cjk_hits)}x)")
    elif cjk_hits:
        issues.append(f"CJK_check_font({len(cjk_hits)}x)")

    used_g = set(re.findall(r"love\.graphics\.(\w+)", mtxt))
    unk = sorted(used_g - VALID_GFX)
    if unk:
        issues.append(f"unknown_gfx:{unk}")

    if "love.graphics" in gtxt:
        issues.append("game_calls_love_graphics")

    for fn in ("love.load", "love.update", "love.draw"):
        if fn not in mtxt:
            issues.append(f"missing_{fn}")

    w = re.search(r"width\s*=\s*(\d+)", ctxt)
    h = re.search(r"height\s*=\s*(\d+)", ctxt)
    dim = f"{w.group(1) if w else '?'}x{h.group(1) if h else '?'}"
    exp = f"{expect_win[0]}x{expect_win[1]}"
    if dim != exp:
        issues.append(f"win_mismatch({dim}!={exp})")

    return issues, dim


def real_love_run(game: str, agent: str, wt: pathlib.Path, action_key: str):
    if not (wt / "main.lua").exists():
        return False, "missing main.lua", None
    shot_path = SHOT_DIR / game / f"{agent}.png"
    shot_path.parent.mkdir(parents=True, exist_ok=True)
    if shot_path.exists():
        shot_path.unlink()

    with tempfile.TemporaryDirectory(prefix=f"love_v_{game}_{agent}_") as tmp:
        tdir = pathlib.Path(tmp) / "app"
        shutil.copytree(wt, tdir, ignore=shutil.ignore_patterns(".git"))
        # Append deterministic 30-frame probe + screenshot capture to copied main.lua
        orig_main = (tdir / "main.lua").read_text(encoding="utf-8", errors="replace")
        # Map logical action key
        lua_key = {"rotate": "up"}.get(action_key, action_key)
        harness = f"""

-- === AUTO VERIFY HARNESS (TEMP COPY ONLY) ===
do
    local _orig_load = love.load
    local _orig_update = love.update
    local _orig_draw = love.draw
    love.errorhandler = function(msg)
        io.stdout:write("LOVE_REAL_ERR: " .. tostring(msg) .. "\\n")
        io.stdout:flush()
        os.exit(2)
    end
    love.load = function(args)
        local ok, err = pcall(function()
            if type(_orig_load) == "function" then _orig_load(args or {{}}) end
            local w, h = love.graphics.getDimensions()
            if w <= 0 or h <= 0 then w, h = 640, 480 end
            for i = 1, 30 do
                if i == 5 and type(love.keypressed) == "function" then
                    love.keypressed("{lua_key}")
                end
                if i == 12 and type(love.keypressed) == "function" then
                    love.keypressed("right")
                end
                if type(_orig_update) == "function" then _orig_update(1 / 60) end
            end
            local canvas = love.graphics.newCanvas(w, h)
            love.graphics.setCanvas(canvas)
            love.graphics.clear(0, 0, 0, 1)
            if type(_orig_draw) == "function" then _orig_draw() end
            love.graphics.setCanvas()
            local img = canvas:newImageData()
            local fileData = img:encode("png")
            local f = io.open({json.dumps(str(shot_path))}, "wb")
            if f then
                f:write(fileData:getString())
                f:close()
            end
            io.stdout:write(string.format("LOVE_REAL_OK win=%dx%d\\n", w, h))
            io.stdout:flush()
        end)
        if not ok then
            io.stdout:write("LOVE_REAL_ERR: " .. tostring(err) .. "\\n")
            io.stdout:flush()
            os.exit(2)
        end
        os.exit(0)
    end
end
"""
        (tdir / "main.lua").write_text(orig_main + harness, encoding="utf-8")

        try:
            p = subprocess.run(
                [LOVE_BIN, str(tdir)],
                capture_output=True,
                text=True,
                timeout=12,
            )
            out = (p.stdout + "\n" + p.stderr).strip()
            ok = p.returncode == 0 and ("LOVE_REAL_OK" in out) and ("LOVE_REAL_ERR" not in out)
            return ok, out[:300], (str(shot_path) if shot_path.exists() else None)
        except subprocess.TimeoutExpired:
            return False, "timeout(12s)", None
        except Exception as e:
            return False, str(e), None


def main():
    targets = sys.argv[1:] if len(sys.argv) > 1 else list(GAME_SPECS.keys())
    all_results = {}
    lines = [
        "# LÖVE 11.5 真机运行 + 静态质量验收报告",
        "",
        "| 游戏 | Agent | 窗口 | 真机启动(30帧) | 截图 | 静态问题 |",
        "| :--- | :--- | :---: | :---: | :---: | :--- |",
    ]
    for game in targets:
        if game not in GAME_SPECS:
            continue
        base, win, key = GAME_SPECS[game]
        if not base.exists():
            continue
        all_results[game] = {}
        for agent in AGENTS:
            wt = base / agent
            if not wt.exists() or not (wt / "main.lua").exists():
                continue
            issues, dim = static_audit(wt, win)
            ok, msg, shot = real_love_run(game, agent, wt, key)
            all_results[game][agent] = {
                "window": dim,
                "real_ok": ok,
                "real_msg": msg,
                "screenshot": shot,
                "static_issues": issues,
            }
            shot_s = "YES" if shot else "NO"
            iss_s = ", ".join(issues) if issues else "无"
            lines.append(f"| {game} | {agent} | {dim} | {'PASS' if ok else 'FAIL'} | {shot_s} | {iss_s} |")
            print(f"[{game:10s}] {agent:9s} win={dim:7s} real={'PASS' if ok else 'FAIL'} shot={shot_s:3s} issues={iss_s}", flush=True)

    out_dir = ROOT / "results"
    out_dir.mkdir(parents=True, exist_ok=True)
    # Merge with existing verify.json if running incrementally
    vj = out_dir / "love_verify.json"
    if vj.exists() and len(sys.argv) > 1:
        try:
            prev = json.loads(vj.read_text(encoding="utf-8"))
            prev.update(all_results)
            all_results = prev
        except Exception:
            pass
    vj.write_text(json.dumps(all_results, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (out_dir / "love_verify.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
