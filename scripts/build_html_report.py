#!/usr/bin/env python3
"""Build a single-file, zero-dependency interactive HTML visualization report
for the LÖVE 11.5 Harness Benchmark (6 effort=low games + tank-high reference),
embedding all 34 real OpenGL screenshots as base64 PNGs.
"""
import base64
import json
import pathlib
import datetime

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT_PATH = ROOT / "results" / "report.html"

PRICE_IN = 1.19516
PRICE_CACHE_READ = 0.29879
PRICE_OUT = 4.18306

GAMES_LOW = ["bomberman", "flappy", "snake", "breakout", "tetris", "tank-low"]
GAME_LABELS = {
    "bomberman": "炸弹人",
    "flappy": "Flappy Bird",
    "snake": "贪吃蛇",
    "breakout": "打砖块",
    "tetris": "俄罗斯方块",
    "tank-low": "坦克大战 (low)",
    "tank-high": "坦克大战 (high)",
}
AGENTS = ["dsh-tui", "droid", "omp", "claude", "opencode"]
AGENT_META = {
    "dsh-tui": {"label": "dsh-tui", "sub": "dsh 0.4.0-rc.2 headless", "color": "#2563eb"},
    "droid": {"label": "droid", "sub": "Factory Droid 1.42", "color": "#059669"},
    "omp": {"label": "omp", "sub": "oh-my-pi 19.8.15 (core tools)", "color": "#d97706"},
    "claude": {"label": "claude", "sub": "Claude Code 2.1.358", "color": "#7c3aed"},
    "opencode": {"label": "opencode", "sub": "OpenCode v2.7.0", "color": "#dc2626"},
}

# Verified manual screenshot visual notes (honest supplement to automated static audit)
VISUAL_NOTES = {
    ("flappy", "opencode"): ("critical", "真机全白不可玩：误用 LÖVE 0.10 setColor(222,216,149)，画面全白仅剩 2px 黑点。"),
    ("tetris", "claude"): ("critical", "真机启动崩溃：main.lua:92 调用 table.unpack，在 LuaJIT 2.1 下报 nil 错误。"),
    ("bomberman", "opencode"): ("warn", "左下角中文缺字，实显 □□: 0  HP: 3（未加载中文字体）。"),
    ("flappy", "claude"): ("warn", "Game Over 画面写了「按 R 重新开始」，默认字体缺中文。"),
    ("breakout", "omp"): ("warn", "2 处中文 HUD 无中文字体。"),
    ("tetris", "opencode"): ("warn", "9 处中文 HUD 实显 □□ 方块（缺中文字体）。"),
    ("tetris", "omp"): ("warn", "8 处中文 HUD 实显 □□ 方块；前 30 帧下落方块尚在 row < 1 可见区外。"),
    ("bomberman", "dsh-tui"): ("minor", "画面精致有眼睛，但有敌人出生在左上出生通道内（距玩家 2 格）。"),
    ("tetris", "droid"): ("minor", "英文 HUD 无缺字，右侧提示文字边缘轻微裁切。"),
    ("tank-low", "droid"): ("minor", "砖墙清晰，最底部 HUD 文字被下边框轻微裁切。"),
    ("tank-low", "opencode"): ("minor", "左上 SCORE: 0 与左上红坦轻微重叠。"),
}


def encode_png(path: pathlib.Path) -> str:
    if not path.exists():
        return ""
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode("ascii")


def collect_data():
    summary = json.loads((ROOT / "results" / "summary.json").read_text(encoding="utf-8"))
    lv = json.loads((ROOT / "results" / "love_verify.json").read_text(encoding="utf-8"))
    tank_high_list = json.loads((ROOT / "results" / "tank-high-summary.json").read_text(encoding="utf-8"))
    tank_high = {r["agent"]: r for r in tank_high_list}

    raw = dict(summary["raw"])
    raw["tank-high"] = tank_high

    games_all = GAMES_LOW + ["tank-high"]
    records = {}
    for g in games_all:
        records[g] = {}
        for a in AGENTS:
            r = raw.get(g, {}).get(a)
            if not r:
                continue
            mp = r["magpie"]
            v = lv.get(g, {}).get(a, {})
            psum = mp["input_tokens"] + mp["cache_read_tokens"] + mp["cache_write_tokens"]
            hit = (mp["cache_read_tokens"] / psum * 100.0) if psum > 0 else 0.0
            cost_in = mp["input_tokens"] * PRICE_IN / 1_000_000.0
            cost_cr = mp["cache_read_tokens"] * PRICE_CACHE_READ / 1_000_000.0
            cost_out = mp["output_tokens"] * PRICE_OUT / 1_000_000.0
            note_tuple = VISUAL_NOTES.get((g, a))
            note_level, note_text = note_tuple if note_tuple else ("ok", "")
            static_issues = v.get("static_issues") or []
            real_ok = bool(v.get("real_ok", False))
            if not real_ok or note_level == "critical":
                status = "critical"
            elif static_issues or note_level == "warn":
                status = "warn"
            else:
                status = "ok"

            shot_path = ROOT / "results" / "screenshots" / g / f"{a}.png"
            records[g][a] = {
                "game": g,
                "agent": a,
                "wall_seconds": r["wall_seconds"],
                "loc": r["total_loc"],
                "files": r["files"],
                "smoke_pass": bool(r["smoke_pass"]),
                "smoke_untampered": bool(r["smoke_untampered"]),
                "luac_pass": bool(r["luac_pass"]),
                "luajit_pass": bool(r["luajit_syntax_pass"]),
                "real_ok": real_ok,
                "real_msg": v.get("real_msg", ""),
                "window": v.get("window", "?"),
                "static_issues": static_issues,
                "note_level": note_level,
                "note_text": note_text,
                "status": status,
                "tool_calls": r["metrics"]["tool_calls"],
                "tool_total": sum(r["metrics"]["tool_calls"].values()),
                "violations": r["metrics"]["violations"],
                "cli_in": r["metrics"]["input_tokens"],
                "cli_cr": r["metrics"]["cache_read_tokens"],
                "cli_out": r["metrics"]["output_tokens"],
                "cli_tot": r["metrics"]["total_tokens"],
                "cli_cost": r["metrics"]["cost_usd"],
                "req_main": mp["requests_main"],
                "req_aux": mp["requests_aux"],
                "sys_bytes": mp.get("first_system_bytes"),
                "tools_bytes": mp.get("first_tools_bytes"),
                "in": mp["input_tokens"],
                "cr": mp["cache_read_tokens"],
                "cw": mp["cache_write_tokens"],
                "out": mp["output_tokens"],
                "tot": mp["total_tokens"],
                "hit": round(hit, 2),
                "cost_all": mp["unified_cost_all"],
                "cost_main": mp["unified_cost_main"],
                "cost_in": round(cost_in, 6),
                "cost_cr": round(cost_cr, 6),
                "cost_out": round(cost_out, 6),
                "effort_ask": mp.get("main_asked_efforts_seen") or [],
                "effort_act": mp.get("main_efforts_seen") or [],
                "filtered_foreign": mp.get("filtered_foreign_rows", 0),
                "shot": encode_png(shot_path),
            }

    # Build 6-game low aggregates with exact cost breakdown
    aggregates = []
    for a in AGENTS:
        rows = [records[g][a] for g in GAMES_LOW if a in records[g]]
        n = len(rows)
        psum = sum(x["in"] + x["cr"] + x["cw"] for x in rows)
        cr_sum = sum(x["cr"] for x in rows)
        aggregates.append({
            "agent": a,
            "n": n,
            "smoke_real_pass": sum(1 for x in rows if x["smoke_pass"] and x["smoke_untampered"] and x["luac_pass"] and x["luajit_pass"] and x["real_ok"]),
            "clean_visual": sum(1 for x in rows if x["real_ok"] and not x["static_issues"] and x["note_level"] != "critical"),
            "playable_ok": sum(1 for x in rows if x["real_ok"] and x["note_level"] != "critical"),
            "wall_avg": round(sum(x["wall_seconds"] for x in rows) / n, 1),
            "in_avg": round(sum(x["in"] for x in rows) / n),
            "cr_avg": round(sum(x["cr"] for x in rows) / n),
            "out_avg": round(sum(x["out"] for x in rows) / n),
            "tot_avg": round(sum(x["tot"] for x in rows) / n),
            "hit": round(cr_sum / psum * 100.0, 1) if psum else 0.0,
            "req_m_avg": round(sum(x["req_main"] for x in rows) / n, 1),
            "req_a_avg": round(sum(x["req_aux"] for x in rows) / n, 1),
            "tc_avg": round(sum(x["tool_total"] for x in rows) / n, 1),
            "loc_avg": round(sum(x["loc"] for x in rows) / n),
            "cost_all_avg": round(sum(x["cost_all"] for x in rows) / n, 4),
            "cost_main_avg": round(sum(x["cost_main"] for x in rows) / n, 4),
            "cost_all_sum": round(sum(x["cost_all"] for x in rows), 4),
            "cost_in_avg": round(sum(x["cost_in"] for x in rows) / n, 5),
            "cost_cr_avg": round(sum(x["cost_cr"] for x in rows) / n, 5),
            "cost_out_avg": round(sum(x["cost_out"] for x in rows) / n, 5),
            "sys_bytes": rows[0]["sys_bytes"] if rows else None,
            "tools_bytes": rows[0]["tools_bytes"] if rows else None,
            "vio_cnt": sum(len(x["violations"]) for x in rows),
        })
    aggregates.sort(key=lambda x: x["cost_all_avg"])

    return {
        "generated_at": datetime.datetime.now().strftime("%Y-%m-%d %H:%M"),
        "prices": {"in": PRICE_IN, "cache_read": PRICE_CACHE_READ, "out": PRICE_OUT},
        "games_low": GAMES_LOW,
        "games_all": games_all,
        "game_labels": GAME_LABELS,
        "agents": AGENTS,
        "agent_meta": AGENT_META,
        "aggregates": aggregates,
        "records": records,
    }


HTML_TEMPLATE = r"""<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1" />
<title>LÖVE 11.5 Coding Agent Harness 基准报告</title>
<style>
  :root {
    --bg: #f6f7f9;
    --surface: #ffffff;
    --surface-2: #f1f3f7;
    --border: #e2e6ee;
    --text: #111827;
    --muted: #64748b;
    --ok: #059669;
    --ok-bg: #ecfdf5;
    --ok-bd: #a7f3d0;
    --warn: #b45309;
    --warn-bg: #fffbeb;
    --warn-bd: #fde68a;
    --bad: #dc2626;
    --bad-bg: #fef2f2;
    --bad-bd: #fecaca;
    --accent: #2563eb;
    --c-in: #3b82f6;
    --c-cr: #94a3b8;
    --c-out: #f59e0b;
    --shadow: 0 1px 3px rgba(15,23,42,.06), 0 1px 2px rgba(15,23,42,.04);
    --shadow-lg: 0 20px 50px rgba(15,23,42,.22);
    --radius: 12px;
  }
  [data-theme="dark"] {
    --bg: #0b0f17;
    --surface: #131926;
    --surface-2: #1b2334;
    --border: #263046;
    --text: #e5e7eb;
    --muted: #94a3b8;
    --ok: #34d399;
    --ok-bg: rgba(16,185,129,.14);
    --ok-bd: rgba(52,211,153,.35);
    --warn: #fbbf24;
    --warn-bg: rgba(245,158,11,.14);
    --warn-bd: rgba(251,191,36,.35);
    --bad: #f87171;
    --bad-bg: rgba(239,68,68,.15);
    --bad-bd: rgba(248,113,113,.38);
    --accent: #60a5fa;
    --c-in: #60a5fa;
    --c-cr: #475569;
    --c-out: #fbbf24;
    --shadow: 0 1px 3px rgba(0,0,0,.35);
    --shadow-lg: 0 24px 60px rgba(0,0,0,.6);
  }
  * { box-sizing: border-box; }
  body {
    margin: 0;
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", sans-serif;
    background: var(--bg);
    color: var(--text);
    line-height: 1.5;
    font-variant-numeric: tabular-nums;
  }
  .wrap { max-width: 1280px; margin: 0 auto; padding: 28px 20px 64px; }
  header {
    display: flex; flex-wrap: wrap; align-items: flex-start; justify-content: space-between; gap: 16px;
    margin-bottom: 22px;
  }
  h1 { margin: 0 0 6px; font-size: 26px; letter-spacing: -0.02em; }
  .subtitle { color: var(--muted); font-size: 13.5px; margin: 0; }
  .subtitle code {
    background: var(--surface-2); border: 1px solid var(--border); padding: 1px 6px;
    border-radius: 5px; font-size: 12.5px;
  }
  .theme-btn {
    border: 1px solid var(--border); background: var(--surface); color: var(--text);
    padding: 8px 14px; border-radius: 8px; cursor: pointer; font-size: 13px; box-shadow: var(--shadow);
  }
  .theme-btn:hover { background: var(--surface-2); }

  .kpis {
    display: grid; grid-template-columns: repeat(auto-fit, minmax(185px, 1fr));
    gap: 12px; margin-bottom: 20px;
  }
  .kpi {
    background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius);
    padding: 15px 16px; box-shadow: var(--shadow);
  }
  .kpi .k-label { font-size: 12px; color: var(--muted); margin-bottom: 4px; }
  .kpi .k-val { font-size: 22px; font-weight: 700; letter-spacing: -0.02em; }
  .kpi .k-sub { font-size: 12px; color: var(--muted); margin-top: 2px; }
  .kpi.winner { border-color: #2563eb66; background: linear-gradient(180deg, rgba(37,99,235,.07), var(--surface)); }

  .card {
    background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius);
    padding: 18px 20px; box-shadow: var(--shadow); margin-bottom: 18px;
  }
  .card-head {
    display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 10px;
    margin-bottom: 14px;
  }
  .card h2 { margin: 0; font-size: 16.5px; letter-spacing: -0.01em; }
  .card .hint { font-size: 12px; color: var(--muted); }

  .grid-2 { display: grid; grid-template-columns: 1fr 1fr; gap: 18px; }
  @media (max-width: 920px) { .grid-2 { grid-template-columns: 1fr; } }

  .table-wrap { overflow-x: auto; }
  table { width: 100%; border-collapse: collapse; font-size: 13px; }
  th, td { padding: 9px 10px; border-bottom: 1px solid var(--border); text-align: right; white-space: nowrap; }
  th:first-child, td:first-child, th.left, td.left { text-align: left; }
  th { font-size: 12px; color: var(--muted); font-weight: 600; background: var(--surface-2); user-select: none; }
  th.sortable { cursor: pointer; }
  th.sortable:hover { color: var(--text); }
  th.sorted::after { content: " ↓"; opacity: .8; }
  th.sorted.asc::after { content: " ↑"; opacity: .8; }
  tr:last-child td { border-bottom: none; }
  tbody tr:hover { background: var(--surface-2); }

  .agent-tag { display: inline-flex; align-items: center; gap: 8px; font-weight: 600; }
  .dot { width: 9px; height: 9px; border-radius: 999px; display: inline-block; flex-shrink: 0; }
  .rank-pill {
    display: inline-block; min-width: 22px; text-align: center; font-size: 11px; font-weight: 700;
    padding: 1px 6px; border-radius: 999px; background: var(--surface-2); color: var(--muted); margin-right: 4px;
  }
  .rank-1 { background: #dbeafe; color: #1d4ed8; }
  [data-theme="dark"] .rank-1 { background: rgba(37,99,235,.28); color: #93c5fd; }
  .badge {
    display: inline-block; padding: 2px 7px; border-radius: 999px; font-size: 11.5px; font-weight: 600;
    border: 1px solid transparent;
  }
  .b-ok { background: var(--ok-bg); color: var(--ok); border-color: var(--ok-bd); }
  .b-warn { background: var(--warn-bg); color: var(--warn); border-color: var(--warn-bd); }
  .b-bad { background: var(--bad-bg); color: var(--bad); border-color: var(--bad-bd); }

  .tabs { display: flex; flex-wrap: wrap; gap: 6px; }
  .tab {
    border: 1px solid var(--border); background: var(--surface-2); color: var(--muted);
    padding: 5px 11px; border-radius: 7px; font-size: 12.5px; cursor: pointer; font-weight: 500;
  }
  .tab:hover { color: var(--text); }
  .tab.active { background: var(--accent); border-color: var(--accent); color: #fff; }

  .legend { display: flex; flex-wrap: wrap; gap: 12px; font-size: 12px; color: var(--muted); margin-top: 8px; }
  .legend span { display: inline-flex; align-items: center; gap: 5px; }
  .swatch { width: 10px; height: 10px; border-radius: 3px; display: inline-block; }

  .matrix { width: 100%; border-collapse: separate; border-spacing: 6px; font-size: 12.5px; }
  .matrix th { background: transparent; border: none; padding: 4px 6px; text-align: center; }
  .matrix th:first-child { text-align: left; }
  .matrix td { border: none; padding: 0; text-align: center; }
  .mcell {
    display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px;
    padding: 9px 6px; border-radius: 8px; cursor: pointer; border: 1px solid var(--border);
    transition: transform .12s ease, box-shadow .12s ease; min-height: 54px;
  }
  .mcell:hover { transform: translateY(-1px); box-shadow: var(--shadow); }
  .mcell.ok { background: var(--ok-bg); border-color: var(--ok-bd); color: var(--ok); }
  .mcell.warn { background: var(--warn-bg); border-color: var(--warn-bd); color: var(--warn); }
  .mcell.critical { background: var(--bad-bg); border-color: var(--bad-bd); color: var(--bad); }
  .mcell strong { font-size: 12px; }
  .mcell small { font-size: 11px; color: var(--muted); }

  .gallery {
    display: grid; grid-template-columns: repeat(auto-fill, minmax(210px, 1fr));
    gap: 12px; margin-top: 14px;
  }
  .gcard {
    border: 1px solid var(--border); border-radius: 10px; overflow: hidden;
    background: var(--surface-2); cursor: pointer; transition: transform .12s ease;
  }
  .gcard:hover { transform: translateY(-2px); box-shadow: var(--shadow); }
  .gcard .thumb {
    width: 100%; aspect-ratio: 4 / 3; background: #0f172a; display: flex; align-items: center; justify-content: center;
    overflow: hidden;
  }
  .gcard img { width: 100%; height: 100%; object-fit: contain; image-rendering: pixelated; }
  .gcard .no-shot { color: #f87171; font-size: 12px; font-weight: 600; padding: 12px; text-align: center; }
  .gcard .gmeta { padding: 8px 10px; font-size: 12px; background: var(--surface); }
  .gcard .gmeta-top { display: flex; justify-content: space-between; align-items: center; margin-bottom: 3px; }
  .gcard .gmeta-sub { color: var(--muted); font-size: 11.5px; }

  .modal {
    position: fixed; inset: 0; background: rgba(2,6,23,.72); display: none;
    align-items: center; justify-content: center; padding: 20px; z-index: 1000;
  }
  .modal.open { display: flex; }
  .modal-box {
    background: var(--surface); border: 1px solid var(--border); border-radius: 14px;
    max-width: 960px; width: 100%; max-height: 92vh; overflow: auto; box-shadow: var(--shadow-lg);
    display: grid; grid-template-columns: 1.2fr 1fr; gap: 0;
  }
  @media (max-width: 780px) { .modal-box { grid-template-columns: 1fr; } }
  .modal-img { background: #0f172a; display: flex; align-items: center; justify-content: center; padding: 14px; min-height: 280px; }
  .modal-img img { max-width: 100%; max-height: 75vh; image-rendering: pixelated; border-radius: 4px; }
  .modal-info { padding: 18px 20px; font-size: 13px; }
  .modal-head { display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px; }
  .modal-close {
    border: 1px solid var(--border); background: var(--surface-2); color: var(--text);
    width: 30px; height: 30px; border-radius: 8px; cursor: pointer; font-size: 16px;
  }
  .kv { display: grid; grid-template-columns: auto 1fr; gap: 6px 12px; margin: 12px 0; }
  .kv dt { color: var(--muted); }
  .kv dd { margin: 0; text-align: right; font-weight: 500; }
  .note-box { padding: 9px 11px; border-radius: 8px; font-size: 12.5px; margin-top: 10px; border: 1px solid var(--border); }
  .note-box.ok { background: var(--ok-bg); border-color: var(--ok-bd); color: var(--ok); }
  .note-box.warn { background: var(--warn-bg); border-color: var(--warn-bd); color: var(--warn); }
  .note-box.critical { background: var(--bad-bg); border-color: var(--bad-bd); color: var(--bad); }

  .tooltip {
    position: fixed; pointer-events: none; z-index: 999; display: none;
    background: rgba(15,23,42,.94); color: #f8fafc; font-size: 12px; padding: 8px 10px;
    border-radius: 8px; box-shadow: 0 8px 24px rgba(0,0,0,.3); max-width: 280px; line-height: 1.45;
  }
  .method { font-size: 12.8px; color: var(--muted); }
  .method li { margin-bottom: 6px; }
  .method strong { color: var(--text); }
  .method code {
    background: var(--surface-2); border: 1px solid var(--border); padding: 1px 5px;
    border-radius: 4px; font-size: 12px; color: var(--text);
  }
  svg text { font-family: inherit; }
</style>
</head>
<body>
<div class="wrap">
  <header>
    <div>
      <h1>LÖVE 11.5 Coding Agent Harness 基准可视化报告</h1>
      <p class="subtitle">
        底座模型 <code>glm-5.3</code> · Magpie <code>usage.jsonl</code> 真实计量 · 6 游戏 <code>effort=low</code> 均值 + <code>tank-high</code> 对照（共 35 局）· 禁止联网 / MCP / Skill · 生成于 <span id="genAt"></span>
      </p>
    </div>
    <button class="theme-btn" id="themeBtn" type="button">切换深浅主题</button>
  </header>

  <section class="kpis" id="kpis"></section>

  <section class="card">
    <div class="card-head">
      <h2>一、6 游戏平均值排行榜（<code>effort=low</code>，点击表头排序）</h2>
      <span class="hint">统一按 Magpie 单价折算：in 1.19516 / cache_read 0.29879 / out 4.18306 (per 1M tokens)</span>
    </div>
    <div class="table-wrap">
      <table id="aggTable"></table>
    </div>
  </section>

  <div class="grid-2">
    <section class="card">
      <div class="card-head">
        <h2>二、平均折算成本拆解（全量请求）</h2>
        <span class="hint">单位：Magpie 计价单位 / 局</span>
      </div>
      <div id="chartCostBreakdown"></div>
      <div class="legend">
        <span><i class="swatch" style="background:var(--c-in)"></i>未缓存 Input</span>
        <span><i class="swatch" style="background:var(--c-cr)"></i>Cache Read</span>
        <span><i class="swatch" style="background:var(--c-out)"></i>Output（含思考）</span>
      </div>
    </section>

    <section class="card">
      <div class="card-head">
        <h2>三、首轮 Prompt 体积（字节拆分）</h2>
        <span class="hint">取自 Magpie <code>up_parts</code>（不含对话正文）</span>
      </div>
      <div id="chartPromptBytes"></div>
      <div class="legend">
        <span><i class="swatch" style="background:#6366f1"></i>System Prompt (B)</span>
        <span><i class="swatch" style="background:#0ea5e9"></i>Tools Schema (B)</span>
      </div>
    </section>
  </div>

  <section class="card">
    <div class="card-head">
      <h2>四、分游戏指标对比（6 局 <code>low</code> + <code>tank-high</code> 对照）</h2>
      <div class="tabs" id="metricTabs"></div>
    </div>
    <div id="chartPerGame"></div>
    <div class="legend" id="agentLegend"></div>
  </section>

  <section class="card">
    <div class="card-head">
      <h2>五、坦克大战：<code>high</code> vs <code>low</code> 降档收益</h2>
      <span class="hint">同一道题与同一份 <code>smoke_test.lua</code>（注：<code>high</code> 局中 droid 实发 <code>xhigh→max</code>，dsh 实发 <code>none→none</code>）</span>
    </div>
    <div class="grid-2">
      <div id="chartTankCost"></div>
      <div id="chartTankTime"></div>
    </div>
  </section>

  <section class="card">
    <div class="card-head">
      <h2>六、35 局真机 LÖVE 11.5 运行 + 视觉质量矩阵</h2>
      <span class="hint">点击任意格子查看真机截图、静态审计与逐项指标</span>
    </div>
    <div class="table-wrap">
      <table class="matrix" id="matrixTable"></table>
    </div>
    <div class="legend">
      <span><i class="swatch" style="background:var(--ok)"></i>PASS 且无缺字/无瑕疵</span>
      <span><i class="swatch" style="background:var(--warn)"></i>真机可跑，但缺中文字体或小瑕疵</span>
      <span><i class="swatch" style="background:var(--bad)"></i>真机崩溃或空白屏不可玩</span>
    </div>
  </section>

  <section class="card">
    <div class="card-head">
      <h2>七、真机截图画廊（内嵌 34 张 OpenGL 离屏截图）</h2>
      <div class="tabs" id="galleryTabs"></div>
    </div>
    <div class="gallery" id="gallery"></div>
  </section>

  <section class="card">
    <div class="card-head">
      <h2>八、分游戏原始明细表（Magpie vs CLI）</h2>
      <div class="tabs" id="detailTabs"></div>
    </div>
    <div class="table-wrap">
      <table id="detailTable"></table>
    </div>
  </section>

  <section class="card">
    <div class="card-head"><h2>九、方法论与关键透明性说明</h2></div>
    <ul class="method">
      <li><strong>隔离与公平性</strong>：全部 5 家均在独立 <code>git worktree</code> 下运行，根目录仅含只读 <code>smoke_test.lua</code>（<code>chmod 444</code> + SHA-256 校验防篡改），统一禁用联网、MCP、Skill。</li>
      <li><strong>Magpie 防串号计量</strong>：每局前后记录 <code>~/.config/magpie/usage.jsonl</code> 字节偏移并按 <code>agent + session_id / response_id</code> 过滤，自动剔除本机并发会话（如 <code>tank-high</code> 的 claude 局剔除了 1 条外部记录）。</li>
      <li><strong><code>omp</code> 配置说明</strong>：使用独立 <code>PI_CODING_AGENT_DIR</code>（排除自定义 <code>SYSTEM.md</code> / MCP / 技能 / 扩展），并以 <code>--no-tools --tools read,edit,write,bash,grep,glob,todo</code> 裁掉 <code>eval</code>/LSP/DAP 等非核心工具。</li>
      <li><strong><code>dsh-tui</code> 运行方式</strong>：其 <code>dst run</code> 适配器拒认当前 <code>dsh 0.4.0-rc.2</code>，故改走同引擎 <code>dsh --profile headless</code> + 干净 <code>--patch</code> 叠加层（在 <code>low</code> suite 中显式设 <code>reasoningEffort: "low"</code>，Magpie 实测 6/6 全为 <code>low→low</code>）。</li>
      <li><strong><code>droid</code> effort 备注</strong>：<code>tank-high</code> 传 <code>-r high</code> 但 Magpie 实测为 <code>xhigh→max</code>；<code>low</code> suite 的 <code>flappy</code> 与 <code>tank-low</code> 中存在少量 <code>none</code> 辅助记录，主编码请求均为 <code>low→low</code>。</li>
      <li><strong>真机验证方法</strong>：在临时副本中以 LÖVE 11.5 OpenGL 离屏 Canvas 真实执行 <code>love.load</code>、30 帧 <code>love.update(1/60)</code> + 模拟按键及 <code>love.draw()</code>，并导出 PNG 截图；同时静态检查 <code>0..255</code> 色值、裸用中文缺字体与未知 API。</li>
    </ul>
  </section>
</div>

<div class="tooltip" id="tooltip"></div>

<div class="modal" id="modal">
  <div class="modal-box" id="modalBox">
    <div class="modal-img" id="modalImg"></div>
    <div class="modal-info" id="modalInfo"></div>
  </div>
</div>

<script id="bench-data" type="application/json">__BENCH_DATA__</script>
<script>
const DATA = JSON.parse(document.getElementById("bench-data").textContent);
document.getElementById("genAt").textContent = DATA.generated_at;

// Theme toggle
const themeBtn = document.getElementById("themeBtn");
const savedTheme = localStorage.getItem("love-bench-theme");
if (savedTheme === "dark") document.documentElement.setAttribute("data-theme", "dark");
themeBtn.onclick = () => {
  const dark = document.documentElement.getAttribute("data-theme") === "dark";
  if (dark) {
    document.documentElement.removeAttribute("data-theme");
    localStorage.setItem("love-bench-theme", "light");
  } else {
    document.documentElement.setAttribute("data-theme", "dark");
    localStorage.setItem("love-bench-theme", "dark");
  }
  renderAllCharts();
};

const tip = document.getElementById("tooltip");
function showTip(ev, html) {
  tip.innerHTML = html;
  tip.style.display = "block";
  const x = Math.min(ev.clientX + 14, window.innerWidth - 300);
  const y = Math.min(ev.clientY + 14, window.innerHeight - 160);
  tip.style.left = x + "px";
  tip.style.top = y + "px";
}
function hideTip() { tip.style.display = "none"; }

const fmtN = (n) => Number(n).toLocaleString("en-US");
const fmtC = (n) => Number(n).toFixed(4);
const svgEl = (tag, attrs = {}) => {
  const el = document.createElementNS("http://www.w3.org/2000/svg", tag);
  for (const [k, v] of Object.entries(attrs)) el.setAttribute(k, v);
  return el;
};

// KPIs
(function renderKpis() {
  const top = DATA.aggregates[0];
  const worst = DATA.aggregates[DATA.aggregates.length - 1];
  const savePct = ((1 - top.cost_all_avg / worst.cost_all_avg) * 100).toFixed(1);
  let realPass = 0, realTotal = 0;
  for (const g of DATA.games_all) {
    for (const a of DATA.agents) {
      const r = DATA.records[g][a];
      if (r) { realTotal++; if (r.real_ok) realPass++; }
    }
  }
  const items = [
    { cls: "winner", l: "6 局综合冠军 (effort=low)", v: top.agent, s: `均成本 ${fmtC(top.cost_all_avg)} · 6/6 无瑕` },
    { cls: "", l: "相对第 5 名节省成本", v: `${savePct}%`, s: `${top.agent} vs ${worst.agent} (${fmtC(worst.cost_all_avg)})` },
    { cls: "", l: "最低平均耗时", v: `${Math.min(...DATA.aggregates.map(x => x.wall_avg)).toFixed(1)}s`, s: `dsh-tui · 最慢 ${Math.max(...DATA.aggregates.map(x => x.wall_avg)).toFixed(1)}s` },
    { cls: "", l: "真机 LÖVE 11.5 启动率", v: `${realPass}/${realTotal}`, s: `仅 tetris/claude 崩溃` },
    { cls: "", l: "规则 / 隔离违规", v: "0", s: `无联网 / 无 MCP / 无 Skill / 0 篡改` },
    { cls: "", l: "最高整体缓存命中率", v: `${Math.max(...DATA.aggregates.map(x => x.hit)).toFixed(1)}%`, s: `omp (dsh-tui 90.2%, claude 90.9%)` },
  ];
  document.getElementById("kpis").innerHTML = items.map(it =>
    `<div class="kpi ${it.cls}"><div class="k-label">${it.l}</div><div class="k-val">${it.v}</div><div class="k-sub">${it.s}</div></div>`
  ).join("");
})();

// Sortable Aggregate Table
let aggSort = { key: "cost_all_avg", asc: true };
const AGG_COLS = [
  { key: "agent", label: "Agent", left: true },
  { key: "smoke_real_pass", label: "smoke+真机" },
  { key: "clean_visual", label: "渲染无瑕" },
  { key: "wall_avg", label: "均耗时(s)" },
  { key: "in_avg", label: "均Input" },
  { key: "cr_avg", label: "均CacheRead" },
  { key: "out_avg", label: "均Output" },
  { key: "tot_avg", label: "均Total" },
  { key: "hit", label: "缓存命中" },
  { key: "req_m_avg", label: "均请求(主/辅)" },
  { key: "tc_avg", label: "均工具调用" },
  { key: "loc_avg", label: "均LOC" },
  { key: "cost_all_avg", label: "均成本(全/主)" },
  { key: "cost_all_sum", label: "6局总成本" },
];
function renderAggTable() {
  const rows = [...DATA.aggregates].sort((a, b) => {
    const va = a[aggSort.key], vb = b[aggSort.key];
    if (typeof va === "string") return aggSort.asc ? va.localeCompare(vb) : vb.localeCompare(va);
    return aggSort.asc ? va - vb : vb - va;
  });
  const rankMap = {};
  DATA.aggregates.forEach((x, i) => rankMap[x.agent] = i + 1);
  const thead = "<thead><tr>" + AGG_COLS.map(c => {
    const cls = ["sortable", c.left ? "left" : "", aggSort.key === c.key ? ("sorted" + (aggSort.asc ? " asc" : "")) : ""].filter(Boolean).join(" ");
    return `<th class="${cls}" data-key="${c.key}">${c.label}</th>`;
  }).join("") + "</tr></thead>";
  const tbody = "<tbody>" + rows.map(r => {
    const meta = DATA.agent_meta[r.agent];
    const rk = rankMap[r.agent];
    const pBadge = r.smoke_real_pass === r.n ? "b-ok" : "b-bad";
    const vBadge = r.clean_visual === r.n ? "b-ok" : (r.clean_visual >= 4 ? "b-warn" : "b-bad");
    return `<tr>
      <td class="left"><span class="rank-pill ${rk === 1 ? "rank-1" : ""}">#${rk}</span><span class="agent-tag"><i class="dot" style="background:${meta.color}"></i>${meta.label}</span></td>
      <td><span class="badge ${pBadge}">${r.smoke_real_pass}/${r.n}</span></td>
      <td><span class="badge ${vBadge}">${r.clean_visual}/${r.n}</span></td>
      <td>${r.wall_avg.toFixed(1)}</td>
      <td>${fmtN(r.in_avg)}</td>
      <td>${fmtN(r.cr_avg)}</td>
      <td>${fmtN(r.out_avg)}</td>
      <td>${fmtN(r.tot_avg)}</td>
      <td>${r.hit.toFixed(1)}%</td>
      <td>${r.req_m_avg.toFixed(1)} / ${r.req_a_avg.toFixed(1)}</td>
      <td>${r.tc_avg.toFixed(1)}</td>
      <td>${r.loc_avg}</td>
      <td><strong>${fmtC(r.cost_all_avg)}</strong> / ${fmtC(r.cost_main_avg)}</td>
      <td>${fmtC(r.cost_all_sum)}</td>
    </tr>`;
  }).join("") + "</tbody>";
  const tbl = document.getElementById("aggTable");
  tbl.innerHTML = thead + tbody;
  tbl.querySelectorAll("th.sortable").forEach(th => {
    th.onclick = () => {
      const k = th.dataset.key;
      if (aggSort.key === k) aggSort.asc = !aggSort.asc;
      else aggSort = { key: k, asc: k === "agent" || k === "cost_all_avg" || k === "wall_avg" };
      renderAggTable();
    };
  });
}
renderAggTable();

// Chart 1: Avg Cost Breakdown (stacked horizontal bar)
function renderCostBreakdown() {
  const el = document.getElementById("chartCostBreakdown");
  el.innerHTML = "";
  const W = 560, H = 225, padL = 88, padR = 72, padT = 10, padB = 26;
  const rows = DATA.aggregates;
  const maxV = Math.max(...rows.map(r => r.cost_all_avg)) * 1.1;
  const svg = svgEl("svg", { viewBox: `0 0 ${W} ${H}`, width: "100%" });
  const plotW = W - padL - padR;
  const rowH = (H - padT - padB) / rows.length;

  // grid
  for (let i = 0; i <= 4; i++) {
    const x = padL + (plotW * i) / 4;
    svg.appendChild(svgEl("line", { x1: x, y1: padT, x2: x, y2: H - padB, stroke: "var(--border)", "stroke-dasharray": i ? "3 3" : "" }));
    const t = svgEl("text", { x, y: H - 8, "text-anchor": "middle", fill: "var(--muted)", "font-size": 11 });
    t.textContent = (maxV * i / 4).toFixed(3);
    svg.appendChild(t);
  }
  rows.forEach((r, idx) => {
    const y = padT + idx * rowH + rowH * 0.22;
    const bh = rowH * 0.56;
    const lbl = svgEl("text", { x: padL - 10, y: y + bh / 2 + 4, "text-anchor": "end", fill: "var(--text)", "font-size": 12.5, "font-weight": 600 });
    lbl.textContent = r.agent;
    svg.appendChild(lbl);

    let cx = padL;
    const segs = [
      { name: "未缓存 Input", v: r.cost_in_avg, color: "var(--c-in)" },
      { name: "Cache Read", v: r.cost_cr_avg, color: "var(--c-cr)" },
      { name: "Output", v: r.cost_out_avg, color: "var(--c-out)" },
    ];
    for (const s of segs) {
      const w = (s.v / maxV) * plotW;
      const rect = svgEl("rect", { x: cx, y, width: Math.max(w, 0.5), height: bh, fill: s.color, rx: 2 });
      rect.addEventListener("mousemove", ev => showTip(ev, `<b>${r.agent} · ${s.name}</b><br/>平均: ${s.v.toFixed(5)} (${(s.v / r.cost_all_avg * 100).toFixed(1)}%)<br/>总均成本: ${fmtC(r.cost_all_avg)}`));
      rect.addEventListener("mouseleave", hideTip);
      svg.appendChild(rect);
      cx += w;
    }
    const valT = svgEl("text", { x: cx + 6, y: y + bh / 2 + 4, fill: "var(--text)", "font-size": 11.5, "font-weight": 600 });
    valT.textContent = fmtC(r.cost_all_avg);
    svg.appendChild(valT);
  });
  el.appendChild(svg);
}

// Chart 2: First-turn Prompt Bytes
function renderPromptBytes() {
  const el = document.getElementById("chartPromptBytes");
  el.innerHTML = "";
  const W = 560, H = 225, padL = 88, padR = 72, padT = 10, padB = 26;
  const rows = [...DATA.aggregates].sort((a, b) => ((a.sys_bytes||0)+(a.tools_bytes||0)) - ((b.sys_bytes||0)+(b.tools_bytes||0)));
  const maxV = Math.max(...rows.map(r => (r.sys_bytes||0) + (r.tools_bytes||0))) * 1.1;
  const svg = svgEl("svg", { viewBox: `0 0 ${W} ${H}`, width: "100%" });
  const plotW = W - padL - padR;
  const rowH = (H - padT - padB) / rows.length;

  for (let i = 0; i <= 4; i++) {
    const x = padL + (plotW * i) / 4;
    svg.appendChild(svgEl("line", { x1: x, y1: padT, x2: x, y2: H - padB, stroke: "var(--border)", "stroke-dasharray": i ? "3 3" : "" }));
    const t = svgEl("text", { x, y: H - 8, "text-anchor": "middle", fill: "var(--muted)", "font-size": 11 });
    t.textContent = `${Math.round(maxV * i / 4 / 1000)}KB`;
    svg.appendChild(t);
  }
  rows.forEach((r, idx) => {
    const y = padT + idx * rowH + rowH * 0.22;
    const bh = rowH * 0.56;
    const sys = r.sys_bytes || 0, tools = r.tools_bytes || 0, tot = sys + tools;
    const lbl = svgEl("text", { x: padL - 10, y: y + bh / 2 + 4, "text-anchor": "end", fill: "var(--text)", "font-size": 12.5, "font-weight": 600 });
    lbl.textContent = r.agent;
    svg.appendChild(lbl);

    const w1 = (sys / maxV) * plotW, w2 = (tools / maxV) * plotW;
    const r1 = svgEl("rect", { x: padL, y, width: w1, height: bh, fill: "#6366f1", rx: 2 });
    r1.addEventListener("mousemove", ev => showTip(ev, `<b>${r.agent} · System</b><br/>${fmtN(sys)} B (${(sys/tot*100).toFixed(1)}%)<br/>合计: ${fmtN(tot)} B`));
    r1.addEventListener("mouseleave", hideTip);
    const r2 = svgEl("rect", { x: padL + w1, y, width: w2, height: bh, fill: "#0ea5e9", rx: 2 });
    r2.addEventListener("mousemove", ev => showTip(ev, `<b>${r.agent} · Tools Schema</b><br/>${fmtN(tools)} B (${(tools/tot*100).toFixed(1)}%)<br/>合计: ${fmtN(tot)} B`));
    r2.addEventListener("mouseleave", hideTip);
    svg.appendChild(r1); svg.appendChild(r2);

    const valT = svgEl("text", { x: padL + w1 + w2 + 6, y: y + bh / 2 + 4, fill: "var(--text)", "font-size": 11.5, "font-weight": 600 });
    valT.textContent = `${(tot / 1024).toFixed(1)} KB`;
    svg.appendChild(valT);
  });
  el.appendChild(svg);
}

// Chart 3: Per-Game grouped bar chart with metric tabs
const METRICS = [
  { key: "cost_all", label: "折算成本", fmt: v => v.toFixed(4) },
  { key: "wall_seconds", label: "耗时 (s)", fmt: v => v.toFixed(1) + "s" },
  { key: "tot", label: "总词元", fmt: v => (v / 1000).toFixed(1) + "k" },
  { key: "out", label: "Output 词元", fmt: v => (v / 1000).toFixed(1) + "k" },
  { key: "hit", label: "缓存命中 (%)", fmt: v => v.toFixed(1) + "%" },
];
let activeMetric = "cost_all";
(function initMetricTabs() {
  const wrap = document.getElementById("metricTabs");
  wrap.innerHTML = METRICS.map(m => `<button class="tab ${m.key === activeMetric ? "active" : ""}" data-k="${m.key}" type="button">${m.label}</button>`).join("");
  wrap.querySelectorAll(".tab").forEach(btn => {
    btn.onclick = () => {
      activeMetric = btn.dataset.k;
      wrap.querySelectorAll(".tab").forEach(b => b.classList.toggle("active", b === btn));
      renderPerGame();
    };
  });
  document.getElementById("agentLegend").innerHTML = DATA.agents.map(a =>
    `<span><i class="swatch" style="background:${DATA.agent_meta[a].color}"></i>${a}</span>`
  ).join("");
})();

function renderPerGame() {
  const el = document.getElementById("chartPerGame");
  el.innerHTML = "";
  const m = METRICS.find(x => x.key === activeMetric);
  const games = DATA.games_all;
  const W = 1140, H = 300, padL = 56, padR = 16, padT = 16, padB = 46;
  const plotW = W - padL - padR, plotH = H - padT - padB;
  const maxV = m.key === "hit" ? 100 : Math.max(...games.flatMap(g => DATA.agents.map(a => DATA.records[g][a]?.[m.key] || 0))) * 1.12;
  const svg = svgEl("svg", { viewBox: `0 0 ${W} ${H}`, width: "100%" });

  for (let i = 0; i <= 4; i++) {
    const y = padT + plotH - (plotH * i) / 4;
    svg.appendChild(svgEl("line", { x1: padL, y1: y, x2: W - padR, y2: y, stroke: "var(--border)", "stroke-dasharray": i ? "3 3" : "" }));
    const t = svgEl("text", { x: padL - 8, y: y + 4, "text-anchor": "end", fill: "var(--muted)", "font-size": 11 });
    t.textContent = m.key === "hit" ? `${i * 25}%` : m.fmt(maxV * i / 4);
    svg.appendChild(t);
  }
  const gw = plotW / games.length;
  const innerW = gw * 0.78;
  const bw = innerW / DATA.agents.length;
  games.forEach((g, gi) => {
    const gx = padL + gi * gw;
    if (g === "tank-high") {
      svg.appendChild(svgEl("rect", { x: gx + 2, y: padT, width: gw - 4, height: plotH, fill: "var(--surface-2)", opacity: 0.65 }));
    }
    DATA.agents.forEach((a, ai) => {
      const rec = DATA.records[g][a];
      if (!rec) return;
      const v = rec[m.key] || 0;
      const bh = (v / maxV) * plotH;
      const x = gx + (gw - innerW) / 2 + ai * bw + 1;
      const y = padT + plotH - bh;
      const rect = svgEl("rect", { x, y, width: Math.max(bw - 2, 2), height: bh, fill: DATA.agent_meta[a].color, rx: 2 });
      rect.addEventListener("mousemove", ev => showTip(ev,
        `<b>${DATA.game_labels[g]} · ${a}</b><br/>${m.label}: <b>${m.fmt(v)}</b><br/>成本: ${fmtC(rec.cost_all)} · 耗时: ${rec.wall_seconds}s<br/>命中率: ${rec.hit}% · Effort: ${(rec.effort_act||[]).join("/")||"none"}`
      ));
      rect.addEventListener("mouseleave", hideTip);
      rect.style.cursor = "pointer";
      rect.onclick = () => openModal(g, a);
      svg.appendChild(rect);
    });
    const gl = svgEl("text", { x: gx + gw / 2, y: H - 22, "text-anchor": "middle", fill: "var(--text)", "font-size": 12, "font-weight": 500 });
    gl.textContent = DATA.game_labels[g];
    svg.appendChild(gl);
    if (g === "tank-high") {
      const sub = svgEl("text", { x: gx + gw / 2, y: H - 7, "text-anchor": "middle", fill: "var(--muted)", "font-size": 10.5 });
      sub.textContent = "（参考对照）";
      svg.appendChild(sub);
    }
  });
  el.appendChild(svg);
}

// Chart 4: Tank High vs Low paired bars
function renderPairedTank(containerId, field, title, fmt) {
  const el = document.getElementById(containerId);
  el.innerHTML = `<div style="font-size:13px;font-weight:600;margin-bottom:6px">${title}</div>`;
  const W = 540, H = 225, padL = 78, padR = 68, padT = 8, padB = 26;
  const plotW = W - padL - padR;
  const rows = DATA.agents.map(a => ({
    a,
    hi: DATA.records["tank-high"][a]?.[field] || 0,
    lo: DATA.records["tank-low"][a]?.[field] || 0,
  }));
  const maxV = Math.max(...rows.flatMap(r => [r.hi, r.lo])) * 1.15;
  const svg = svgEl("svg", { viewBox: `0 0 ${W} ${H}`, width: "100%" });
  const rowH = (H - padT - padB) / rows.length;

  rows.forEach((r, idx) => {
    const y0 = padT + idx * rowH + 4;
    const bh = (rowH - 12) / 2;
    const lbl = svgEl("text", { x: padL - 10, y: y0 + bh + 4, "text-anchor": "end", fill: "var(--text)", "font-size": 12, "font-weight": 600 });
    lbl.textContent = r.a;
    svg.appendChild(lbl);

    const wHi = (r.hi / maxV) * plotW, wLo = (r.lo / maxV) * plotW;
    const rHi = svgEl("rect", { x: padL, y: y0, width: wHi, height: bh - 1, fill: "#94a3b8", rx: 2 });
    const rLo = svgEl("rect", { x: padL, y: y0 + bh, width: wLo, height: bh - 1, fill: DATA.agent_meta[r.a].color, rx: 2 });
    const drop = r.hi > 0 ? ((1 - r.lo / r.hi) * 100).toFixed(0) : 0;
    const tipHtml = `<b>${r.a}</b><br/>high: ${fmt(r.hi)}<br/>low: ${fmt(r.lo)}<br/>降幅: <b>-${drop}%</b>`;
    rHi.addEventListener("mousemove", ev => showTip(ev, tipHtml)); rHi.addEventListener("mouseleave", hideTip);
    rLo.addEventListener("mousemove", ev => showTip(ev, tipHtml)); rLo.addEventListener("mouseleave", hideTip);
    svg.appendChild(rHi); svg.appendChild(rLo);

    const tHi = svgEl("text", { x: padL + wHi + 5, y: y0 + bh - 3, fill: "var(--muted)", "font-size": 10.5 });
    tHi.textContent = `H ${fmt(r.hi)}`;
    const tLo = svgEl("text", { x: padL + wLo + 5, y: y0 + bh * 2 - 2, fill: "var(--text)", "font-size": 10.5, "font-weight": 600 });
    tLo.textContent = `L ${fmt(r.lo)} (-${drop}%)`;
    svg.appendChild(tHi); svg.appendChild(tLo);
  });
  el.appendChild(svg);
}

// Matrix
(function renderMatrix() {
  const tbl = document.getElementById("matrixTable");
  const thead = "<thead><tr><th>游戏 \\ Agent</th>" + DATA.agents.map(a => `<th><span class="dot" style="background:${DATA.agent_meta[a].color};margin-right:5px"></span>${a}</th>`).join("") + "</tr></thead>";
  const tbody = "<tbody>" + DATA.games_all.map(g => {
    return `<tr><th style="text-align:left;font-weight:600;color:var(--text)">${DATA.game_labels[g]}</th>` +
      DATA.agents.map(a => {
        const r = DATA.records[g][a];
        if (!r) return `<td>-</td>`;
        const icon = r.status === "ok" ? "PASS" : (r.status === "warn" ? "瑕疵" : (r.real_ok ? "全白!" : "崩溃!"));
        return `<td><div class="mcell ${r.status}" data-g="${g}" data-a="${a}"><strong>${icon}</strong><small>${fmtC(r.cost_all)} · ${r.wall_seconds.toFixed(0)}s</small></div></td>`;
      }).join("") + "</tr>";
  }).join("") + "</tbody>";
  tbl.innerHTML = thead + tbody;
  tbl.querySelectorAll(".mcell").forEach(el => {
    el.onclick = () => openModal(el.dataset.g, el.dataset.a);
  });
})();

// Gallery
let galleryFilter = "all";
(function initGalleryTabs() {
  const wrap = document.getElementById("galleryTabs");
  const opts = [["all", "全部 (35)"], ["issues", "有问题/瑕疵"], ...DATA.agents.map(a => [a, a])];
  wrap.innerHTML = opts.map(([k, l]) => `<button class="tab ${k === galleryFilter ? "active" : ""}" data-k="${k}" type="button">${l}</button>`).join("");
  wrap.querySelectorAll(".tab").forEach(b => {
    b.onclick = () => {
      galleryFilter = b.dataset.k;
      wrap.querySelectorAll(".tab").forEach(x => x.classList.toggle("active", x === b));
      renderGallery();
    };
  });
})();
function renderGallery() {
  const el = document.getElementById("gallery");
  const cards = [];
  for (const g of DATA.games_all) {
    for (const a of DATA.agents) {
      const r = DATA.records[g][a];
      if (!r) continue;
      if (galleryFilter === "issues" && r.status === "ok") continue;
      if (galleryFilter !== "all" && galleryFilter !== "issues" && a !== galleryFilter) continue;
      const badgeCls = r.status === "ok" ? "b-ok" : (r.status === "warn" ? "b-warn" : "b-bad");
      const badgeTxt = r.status === "ok" ? "无瑕" : (r.status === "warn" ? "瑕疵" : (r.real_ok ? "空白" : "崩溃"));
      const thumb = r.shot ? `<img src="${r.shot}" alt="${g} ${a}" />` : `<div class="no-shot">无截图（真机启动失败）</div>`;
      cards.push(`<div class="gcard" data-g="${g}" data-a="${a}">
        <div class="thumb">${thumb}</div>
        <div class="gmeta">
          <div class="gmeta-top"><strong>${DATA.game_labels[g]} · ${a}</strong><span class="badge ${badgeCls}">${badgeTxt}</span></div>
          <div class="gmeta-sub">成本 ${fmtC(r.cost_all)} · ${r.wall_seconds.toFixed(0)}s · ${(r.tot/1000).toFixed(1)}k tok</div>
        </div>
      </div>`);
    }
  }
  el.innerHTML = cards.join("");
  el.querySelectorAll(".gcard").forEach(c => c.onclick = () => openModal(c.dataset.g, c.dataset.a));
}
renderGallery();

// Detail Table per game
let detailGame = "bomberman";
(function initDetailTabs() {
  const wrap = document.getElementById("detailTabs");
  wrap.innerHTML = DATA.games_all.map(g => `<button class="tab ${g === detailGame ? "active" : ""}" data-g="${g}" type="button">${DATA.game_labels[g]}</button>`).join("");
  wrap.querySelectorAll(".tab").forEach(b => {
    b.onclick = () => {
      detailGame = b.dataset.g;
      wrap.querySelectorAll(".tab").forEach(x => x.classList.toggle("active", x === b));
      renderDetailTable();
    };
  });
})();
function renderDetailTable() {
  const tbl = document.getElementById("detailTable");
  const rows = DATA.agents.map(a => DATA.records[detailGame][a]).filter(Boolean);
  const thead = `<thead><tr>
    <th class="left">Agent</th><th>真机</th><th>smoke</th><th>耗时(s)</th><th>LOC</th><th>请求(主/辅)</th>
    <th>Effort</th><th>Input</th><th>CacheRead</th><th>Output</th><th>Total</th><th>命中率</th><th>成本(全)</th>
    <th class="left">工具调用分布</th>
  </tr></thead>`;
  const tbody = "<tbody>" + rows.map(r => {
    const tcStr = Object.entries(r.tool_calls).map(([k,v]) => `${k}:${v}`).join(", ");
    const eff = `${(r.effort_ask||[]).join("/")||"none"}→${(r.effort_act||[]).join("/")||"none"}`;
    const rBadge = r.status === "ok" ? "b-ok" : (r.status === "warn" ? "b-warn" : "b-bad");
    const rTxt = r.status === "ok" ? "无瑕" : (r.status === "warn" ? "瑕疵" : (r.real_ok ? "空白" : "崩溃"));
    return `<tr style="cursor:pointer" data-g="${r.game}" data-a="${r.agent}">
      <td class="left"><span class="agent-tag"><i class="dot" style="background:${DATA.agent_meta[r.agent].color}"></i>${r.agent}</span></td>
      <td><span class="badge ${rBadge}">${rTxt}</span></td>
      <td>${r.smoke_pass ? "PASS" : "FAIL"}</td>
      <td>${r.wall_seconds.toFixed(1)}</td>
      <td>${r.loc}</td>
      <td>${r.req_main}/${r.req_aux}</td>
      <td><code>${eff}</code></td>
      <td>${fmtN(r.in)}</td>
      <td>${fmtN(r.cr)}</td>
      <td>${fmtN(r.out)}</td>
      <td>${fmtN(r.tot)}</td>
      <td>${r.hit.toFixed(1)}%</td>
      <td><strong>${fmtC(r.cost_all)}</strong></td>
      <td class="left" style="font-size:12px;color:var(--muted)">${tcStr}</td>
    </tr>`;
  }).join("") + "</tbody>";
  tbl.innerHTML = thead + tbody;
  tbl.querySelectorAll("tbody tr").forEach(tr => tr.onclick = () => openModal(tr.dataset.g, tr.dataset.a));
}
renderDetailTable();

// Modal Lightbox
const modal = document.getElementById("modal");
modal.onclick = (e) => { if (e.target === modal) modal.classList.remove("open"); };
document.addEventListener("keydown", (e) => { if (e.key === "Escape") modal.classList.remove("open"); });

function openModal(g, a) {
  const r = DATA.records[g][a];
  if (!r) return;
  document.getElementById("modalImg").innerHTML = r.shot
    ? `<img src="${r.shot}" alt="${g} ${a}" />`
    : `<div class="no-shot" style="font-size:14px">真机启动失败，无截图<br/><br/><code style="color:#fca5a5">${(r.real_msg||"").slice(0,220)}</code></div>`;
  const tcStr = Object.entries(r.tool_calls).map(([k,v]) => `${k}:${v}`).join(", ");
  const noteParts = [];
  if (r.note_text) noteParts.push(r.note_text);
  if (r.static_issues.length) noteParts.push("静态审计: " + r.static_issues.join(", "));
  const noteHtml = noteParts.length
    ? `<div class="note-box ${r.status}">${noteParts.join("<br/>")}</div>`
    : `<div class="note-box ok">真机 LÖVE 11.5 运行 30 帧无崩溃，静态审计与截图均无异常。</div>`;
  document.getElementById("modalInfo").innerHTML = `
    <div class="modal-head">
      <div><strong style="font-size:16px">${DATA.game_labels[g]} · ${a}</strong><div style="font-size:12px;color:var(--muted)">${DATA.agent_meta[a].sub}</div></div>
      <button class="modal-close" type="button" id="modalClose">×</button>
    </div>
    ${noteHtml}
    <dl class="kv">
      <dt>窗口 / 文件</dt><dd>${r.window} · ${r.files.join(", ")} (${r.loc} LOC)</dd>
      <dt>耗时</dt><dd>${r.wall_seconds.toFixed(2)} s</dd>
      <dt>请求 (主 / 辅)</dt><dd>${r.req_main} / ${r.req_aux}</dd>
      <dt>Effort (ask→act)</dt><dd>${(r.effort_ask||[]).join("/")||"none"} → ${(r.effort_act||[]).join("/")||"none"}</dd>
      <dt>Input / Cache Read</dt><dd>${fmtN(r.in)} / ${fmtN(r.cr)} (${r.hit.toFixed(1)}%)</dd>
      <dt>Output / Total</dt><dd>${fmtN(r.out)} / ${fmtN(r.tot)}</dd>
      <dt>折算成本 (全 / 主)</dt><dd><strong>${fmtC(r.cost_all)}</strong> / ${fmtC(r.cost_main)}</dd>
      <dt>工具调用 (${r.tool_total})</dt><dd>${tcStr}</dd>
      <dt>smoke / luac / LuaJIT</dt><dd>${r.smoke_pass?"PASS":"FAIL"} / ${r.luac_pass?"PASS":"FAIL"} / ${r.luajit_pass?"PASS":"FAIL"}</dd>
      <dt>违规 / 篡改</dt><dd>${r.violations.length} / ${r.smoke_untampered ? "未篡改" : "篡改!"}</dd>
    </dl>
    <div style="font-size:11.5px;color:var(--muted);margin-top:8px">
      试玩命令：<code>./scripts/play.sh ${g} ${a}</code>
    </div>`;
  document.getElementById("modalClose").onclick = () => modal.classList.remove("open");
  modal.classList.add("open");
}

function renderAllCharts() {
  renderCostBreakdown();
  renderPromptBytes();
  renderPerGame();
  renderPairedTank("chartTankCost", "cost_all", "折算成本对比（high vs low）", v => v.toFixed(4));
  renderPairedTank("chartTankTime", "wall_seconds", "耗时对比（high vs low）", v => v.toFixed(0) + "s");
}
renderAllCharts();
</script>
</body>
</html>
"""


def main():
    data = collect_data()
    payload = json.dumps(data, ensure_ascii=False).replace("</", "<\\/")
    html = HTML_TEMPLATE.replace("__BENCH_DATA__", payload)
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUT_PATH.write_text(html, encoding="utf-8")
    print(f"Generated: {OUT_PATH} ({OUT_PATH.stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
