#!/usr/bin/env python3
"""Generate a rich GitHub README.md plus 4 crisp static SVG charts directly from
the sanitized benchmark JSON files under results/.
"""
import html
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
RES = ROOT / "results"
CHARTS = RES / "charts"

PRICE_IN = 1.19516
PRICE_CACHE_READ = 0.29879
PRICE_OUT = 4.18306

GAMES_LOW = ["bomberman", "flappy", "snake", "breakout", "tetris", "tank-low"]
GAMES_ALL = GAMES_LOW + ["tank-high"]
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
AGENT_COLOR = {
    "dsh-tui": "#2563eb",
    "droid": "#059669",
    "omp": "#d97706",
    "claude": "#7c3aed",
    "opencode": "#dc2626",
}
VISUAL_NOTES = {
    ("flappy", "opencode"): ("critical", "全白不可玩（0..255 色值）"),
    ("tetris", "claude"): ("critical", "崩溃（table.unpack nil）"),
    ("bomberman", "opencode"): ("warn", "中文缺字 □□（3x）"),
    ("flappy", "claude"): ("warn", "Game Over 中文缺字（1x）"),
    ("breakout", "omp"): ("warn", "中文 HUD 缺字（2x）"),
    ("tetris", "opencode"): ("warn", "中文 HUD 缺字 □□（9x）"),
    ("tetris", "omp"): ("warn", "中文 HUD 缺字（8x）"),
    ("bomberman", "dsh-tui"): ("minor", "敌人出生距玩家 2 格"),
    ("tetris", "droid"): ("minor", "右侧提示微裁"),
    ("tank-low", "droid"): ("minor", "底部 HUD 微裁"),
    ("tank-low", "opencode"): ("minor", "左上 SCORE 微重叠"),
}


def svg_wrap(w: int, h: int, title: str, body: str) -> str:
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" '
        f'font-family="-apple-system,BlinkMacSystemFont,Segoe UI,PingFang SC,Microsoft YaHei,sans-serif">\n'
        f'  <rect x="0.5" y="0.5" width="{w-1}" height="{h-1}" rx="12" fill="#ffffff" stroke="#e2e8f0"/>\n'
        f'  <text x="20" y="28" font-size="14" font-weight="700" fill="#0f172a">{html.escape(title)}</text>\n'
        f'{body}\n</svg>\n'
    )


def make_cost_breakdown_svg(aggs: list) -> None:
    W, H = 760, 260
    padL, padR, padT, padB = 96, 86, 52, 46
    plotW = W - padL - padR
    rowH = (H - padT - padB) / len(aggs)
    maxV = max(r["cost_all_avg"] for r in aggs) * 1.12
    parts = []
    # Legend
    leg = [("未缓存 Input", "#3b82f6"), ("Cache Read", "#94a3b8"), ("Output (含思考)", "#f59e0b")]
    lx = W - 335
    for name, color in leg:
        parts.append(f'  <rect x="{lx}" y="17" width="10" height="10" rx="2" fill="{color}"/>')
        parts.append(f'  <text x="{lx+14}" y="26" font-size="11.5" fill="#475569">{html.escape(name)}</text>')
        lx += 110 if "Output" not in name else 120
    # Grid
    for i in range(5):
        x = padL + plotW * i / 4
        dash = ' stroke-dasharray="3 3"' if i else ""
        parts.append(f'  <line x1="{x:.1f}" y1="{padT}" x2="{x:.1f}" y2="{H-padB}" stroke="#e2e8f0"{dash}/>')
        parts.append(f'  <text x="{x:.1f}" y="{H-padB+18}" text-anchor="middle" font-size="11" fill="#64748b">{maxV*i/4:.3f}</text>')
    # Bars
    for idx, r in enumerate(aggs):
        y = padT + idx * rowH + rowH * 0.22
        bh = rowH * 0.56
        parts.append(f'  <text x="{padL-10}" y="{y+bh/2+4:.1f}" text-anchor="end" font-size="12.5" font-weight="600" fill="#0f172a">{r["agent"]}</text>')
        cx = padL
        for val, color in [(r["cost_in_avg"], "#3b82f6"), (r["cost_cr_avg"], "#94a3b8"), (r["cost_out_avg"], "#f59e0b")]:
            bw = val / maxV * plotW
            parts.append(f'  <rect x="{cx:.1f}" y="{y:.1f}" width="{max(bw, 0.5):.1f}" height="{bh:.1f}" rx="2" fill="{color}"/>')
            cx += bw
        parts.append(f'  <text x="{cx+8:.1f}" y="{y+bh/2+4:.1f}" font-size="11.5" font-weight="700" fill="#0f172a">{r["cost_all_avg"]:.4f}</text>')
    parts.append('  <text x="20" y="246" font-size="10.5" fill="#64748b">单位：Magpie 统一计价 / 局（in=1.19516 · cache_read=0.29879 · out=4.18306 per 1M tokens）</text>')
    (CHARTS / "cost-breakdown.svg").write_text(svg_wrap(W, H, "6 游戏平均折算成本拆解（effort=low，升序）", "\n".join(parts)), encoding="utf-8")


def make_prompt_bytes_svg(raw: dict) -> None:
    W, H = 760, 260
    padL, padR, padT, padB = 96, 86, 52, 46
    plotW = W - padL - padR
    rows = []
    for a in AGENTS:
        mp = raw["bomberman"][a]["magpie"]
        rows.append((a, mp["first_system_bytes"] or 0, mp["first_tools_bytes"] or 0))
    rows.sort(key=lambda x: x[1] + x[2])
    maxV = max(x[1] + x[2] for x in rows) * 1.12
    rowH = (H - padT - padB) / len(rows)
    parts = []
    parts.append('  <rect x="520" y="17" width="10" height="10" rx="2" fill="#6366f1"/>')
    parts.append('  <text x="534" y="26" font-size="11.5" fill="#475569">System Prompt</text>')
    parts.append('  <rect x="635" y="17" width="10" height="10" rx="2" fill="#0ea5e9"/>')
    parts.append('  <text x="649" y="26" font-size="11.5" fill="#475569">Tools Schema</text>')
    for i in range(5):
        x = padL + plotW * i / 4
        dash = ' stroke-dasharray="3 3"' if i else ""
        parts.append(f'  <line x1="{x:.1f}" y1="{padT}" x2="{x:.1f}" y2="{H-padB}" stroke="#e2e8f0"{dash}/>')
        parts.append(f'  <text x="{x:.1f}" y="{H-padB+18}" text-anchor="middle" font-size="11" fill="#64748b">{round(maxV*i/4/1000)} KB</text>')
    for idx, (a, sys_b, tool_b) in enumerate(rows):
        y = padT + idx * rowH + rowH * 0.22
        bh = rowH * 0.56
        w1 = sys_b / maxV * plotW
        w2 = tool_b / maxV * plotW
        tot = sys_b + tool_b
        parts.append(f'  <text x="{padL-10}" y="{y+bh/2+4:.1f}" text-anchor="end" font-size="12.5" font-weight="600" fill="#0f172a">{a}</text>')
        parts.append(f'  <rect x="{padL}" y="{y:.1f}" width="{w1:.1f}" height="{bh:.1f}" rx="2" fill="#6366f1"/>')
        parts.append(f'  <rect x="{padL+w1:.1f}" y="{y:.1f}" width="{w2:.1f}" height="{bh:.1f}" rx="2" fill="#0ea5e9"/>')
        parts.append(f'  <text x="{padL+w1+w2+8:.1f}" y="{y+bh/2+4:.1f}" font-size="11.5" font-weight="700" fill="#0f172a">{tot/1024:.1f} KB</text>')
    parts.append('  <text x="20" y="246" font-size="10.5" fill="#64748b">取自 Magpie up_parts 首轮请求体积（omp 为裁剪核心工具集后体积，Claude 含内置完整工具定义）</text>')
    (CHARTS / "prompt-bytes.svg").write_text(svg_wrap(W, H, "首轮 Prompt 字节构成（System vs Tools Schema）", "\n".join(parts)), encoding="utf-8")


def make_per_game_cost_svg(all_raw: dict) -> None:
    W, H = 960, 320
    padL, padR, padT, padB = 58, 22, 56, 54
    plotW = W - padL - padR
    plotH = H - padT - padB
    maxV = max(all_raw[g][a]["magpie"]["unified_cost_all"] for g in GAMES_ALL for a in AGENTS) * 1.12
    parts = []
    # Legend
    lx = W - 405
    for a in AGENTS:
        parts.append(f'  <rect x="{lx}" y="17" width="10" height="10" rx="2" fill="{AGENT_COLOR[a]}"/>')
        parts.append(f'  <text x="{lx+14}" y="26" font-size="11.5" fill="#475569">{a}</text>')
        lx += 78
    # Grid
    for i in range(5):
        y = padT + plotH - plotH * i / 4
        dash = ' stroke-dasharray="3 3"' if i else ""
        parts.append(f'  <line x1="{padL}" y1="{y:.1f}" x2="{W-padR}" y2="{y:.1f}" stroke="#e2e8f0"{dash}/>')
        parts.append(f'  <text x="{padL-8}" y="{y+4:.1f}" text-anchor="end" font-size="11" fill="#64748b">{maxV*i/4:.2f}</text>')
    gw = plotW / len(GAMES_ALL)
    innerW = gw * 0.78
    bw = innerW / len(AGENTS)
    for gi, g in enumerate(GAMES_ALL):
        gx = padL + gi * gw
        if g == "tank-high":
            parts.append(f'  <rect x="{gx+2:.1f}" y="{padT}" width="{gw-4:.1f}" height="{plotH}" rx="4" fill="#f1f5f9"/>')
        for ai, a in enumerate(AGENTS):
            v = all_raw[g][a]["magpie"]["unified_cost_all"]
            bh = v / maxV * plotH
            x = gx + (gw - innerW) / 2 + ai * bw + 1
            y = padT + plotH - bh
            parts.append(f'  <rect x="{x:.1f}" y="{y:.1f}" width="{max(bw-2, 2):.1f}" height="{bh:.1f}" rx="2" fill="{AGENT_COLOR[a]}"/>')
        parts.append(f'  <text x="{gx+gw/2:.1f}" y="{H-28}" text-anchor="middle" font-size="12" font-weight="600" fill="#0f172a">{html.escape(GAME_LABELS[g])}</text>')
        if g == "tank-high":
            parts.append(f'  <text x="{gx+gw/2:.1f}" y="{H-12}" text-anchor="middle" font-size="10.5" fill="#64748b">（参考对照）</text>')
    (CHARTS / "per-game-cost.svg").write_text(svg_wrap(W, H, "分游戏折算成本对比（6 局 low + 坦克大战 high 对照）", "\n".join(parts)), encoding="utf-8")


def make_tank_compare_svg(tank_low: dict, tank_high: dict) -> None:
    W, H = 960, 260
    parts = []
    # Two panels side-by-side: cost & wall seconds
    panels = [
        (20, 445, "折算成本（high vs low）", lambda r: r["magpie"]["unified_cost_all"], lambda v: f"{v:.4f}"),
        (495, 445, "耗时秒数（high vs low）", lambda r: r["wall_seconds"], lambda v: f"{v:.0f}s"),
    ]
    parts.append('  <rect x="756" y="17" width="10" height="10" rx="2" fill="#94a3b8"/>')
    parts.append('  <text x="770" y="26" font-size="11.5" fill="#475569">high (参考)</text>')
    parts.append('  <rect x="850" y="17" width="10" height="10" rx="2" fill="#2563eb"/>')
    parts.append('  <text x="864" y="26" font-size="11.5" fill="#475569">low (对齐)</text>')
    for px, pw, ptitle, getter, fmt in panels:
        padL, padR, padT, padB = 72, 92, 72, 24
        plotW = pw - padL - padR
        parts.append(f'  <text x="{px}" y="58" font-size="12.5" font-weight="600" fill="#334155">{html.escape(ptitle)}</text>')
        vals = [(a, getter(tank_high[a]), getter(tank_low[a])) for a in AGENTS]
        maxV = max(max(h, l) for _, h, l in vals) * 1.12
        rowH = (H - padT - padB) / len(AGENTS)
        for idx, (a, hi, lo) in enumerate(vals):
            y0 = padT + idx * rowH + 4
            bh = (rowH - 11) / 2
            wHi = hi / maxV * plotW
            wLo = lo / maxV * plotW
            drop = (1 - lo / hi) * 100
            parts.append(f'  <text x="{px+padL-8}" y="{y0+bh+4:.1f}" text-anchor="end" font-size="11.5" font-weight="600" fill="#0f172a">{a}</text>')
            parts.append(f'  <rect x="{px+padL}" y="{y0:.1f}" width="{wHi:.1f}" height="{bh-1:.1f}" rx="2" fill="#94a3b8"/>')
            parts.append(f'  <rect x="{px+padL}" y="{y0+bh:.1f}" width="{wLo:.1f}" height="{bh-1:.1f}" rx="2" fill="{AGENT_COLOR[a]}"/>')
            parts.append(f'  <text x="{px+padL+wHi+5:.1f}" y="{y0+bh-2:.1f}" font-size="10" fill="#64748b">{fmt(hi)}</text>')
            parts.append(f'  <text x="{px+padL+wLo+5:.1f}" y="{y0+bh*2-1:.1f}" font-size="10" font-weight="700" fill="#0f172a">{fmt(lo)} (-{drop:.0f}%)</text>')
    (CHARTS / "tank-high-vs-low.svg").write_text(svg_wrap(W, H, "坦克大战降档收益：high vs low（high 局中 droid=xhigh→max，dsh=none→none）", "\n".join(parts)), encoding="utf-8")


def main() -> None:
    CHARTS.mkdir(parents=True, exist_ok=True)
    summary = json.loads((RES / "summary.json").read_text(encoding="utf-8"))
    lv = json.loads((RES / "love_verify.json").read_text(encoding="utf-8"))
    th_list = json.loads((RES / "tank-high-summary.json").read_text(encoding="utf-8"))
    tank_high = {r["agent"]: r for r in th_list}

    all_raw = dict(summary["raw"])
    all_raw["tank-high"] = tank_high

    # Enrich aggregates with cost breakdown
    aggs = []
    for agg in summary["aggregates"]:
        a = agg["agent"]
        rows = [all_raw[g][a]["magpie"] for g in GAMES_LOW]
        n = len(rows)
        item = dict(agg)
        item["cost_in_avg"] = sum(m["input_tokens"] for m in rows) / n * PRICE_IN / 1_000_000.0
        item["cost_cr_avg"] = sum(m["cache_read_tokens"] for m in rows) / n * PRICE_CACHE_READ / 1_000_000.0
        item["cost_out_avg"] = sum(m["output_tokens"] for m in rows) / n * PRICE_OUT / 1_000_000.0
        aggs.append(item)

    make_cost_breakdown_svg(aggs)
    make_prompt_bytes_svg(all_raw)
    make_per_game_cost_svg(all_raw)
    make_tank_compare_svg(all_raw["tank-low"], tank_high)

    # Build README.md
    top = aggs[0]
    worst = aggs[-1]
    save_pct = (1 - top["cost_all_avg"] / worst["cost_all_avg"]) * 100

    L = [
        '<div align="center">',
        "",
        "# LÖVE 11.5 Coding Agent Harness Benchmark",
        "",
        "**6 款经典 2D 小游戏 × 5 款主流 Coding Agent · 同模型 · 禁联网 / MCP / Skill · 网关真实用量对账 · 真机 OpenGL 截图验收**",
        "",
        "![Model](https://img.shields.io/badge/Model-glm--5.3-2563eb) "
        "![Engine](https://img.shields.io/badge/Engine-L%C3%96VE%2011.5-ea580c) "
        "![Runs](https://img.shields.io/badge/Total%20Runs-35-059669) "
        "![Real%20Boot](https://img.shields.io/badge/Real%20L%C3%96VE%20Pass-34%2F35-059669) "
        "![Violations](https://img.shields.io/badge/Violations-0-0f172a) "
        "![License](https://img.shields.io/badge/License-MIT-64748b)",
        "",
        "[交互式 HTML 报告](results/report.html) · [数据汇总 Markdown](results/summary.md) · [真机验收表](results/love_verify.md) · [全部 35 份源码](submissions/) · [测试题面与验收脚本](games/)",
        "",
        "</div>",
        "",
        "> **提示**：克隆仓库后直接打开 [`results/report.html`](results/report.html) 可体验带悬停提示、表头排序、深浅主题切换、34 张内嵌真机截图灯箱的完整交互报告（单文件 263 KB，零外部依赖）。",
        "",
        "---",
        "",
        "## 核心指标一览",
        "",
        "| 🏆 6 局综合冠军 (`low`) | 💰 相对第 5 名省钱 | ⚡ 最低平均耗时 | 🖥️ 真机启动通过率 | ♻️ 最高缓存命中 | 🛡️ 隔离违规 |",
        "| :---: | :---: | :---: | :---: | :---: | :---: |",
        f"| **`{top['agent']}`**<br/>均成本 `{top['cost_all_avg']:.4f}` · 6/6 无瑕 | **`-{save_pct:.1f}%`**<br/>`dsh-tui` vs `opencode` | **`{top['wall_avg']:.1f}s`**<br/>`dsh-tui` (最慢 `105.5s`) | **`34 / 35`**<br/>仅 `tetris/claude` 崩溃 | **`91.2%`**<br/>`omp` (`claude` 90.9%) | **`0`**<br/>零联网 / 零 MCP / 零篡改 |",
        "",
        "## 参测 Harness",
        "",
        "| Agent | 版本 | 运行模式 | 隔离方式 |",
        "| :--- | :--- | :--- | :--- |",
        "| **dsh-tui** | `0.22.2` (`dsh 0.4.0-rc.2`) | `dsh --profile headless --patch ... --json` | 禁用 `skill*` / `web*` / `mcp-resources` / `hooks-cc` / `agent-instructions` |",
        "| **Factory Droid** | `1.42.0` | `droid exec -r low --auto high --only-tools ...` | `--disable-builtin-skills` + `--require-folder-trust` + 白名单工具集 |",
        "| **oh-my-pi (`omp`)** | `19.8.15` | `omp --thinking low --no-tools --tools read,edit,write,bash,grep,glob,todo` | 独立 `PI_CODING_AGENT_DIR` + `--no-skills --no-extensions --no-rules --offline` |",
        "| **Claude Code** | `2.1.358` | `claude --safe-mode --effort low --dangerously-skip-permissions` | `--strict-mcp-config --disable-slash-commands --disallowedTools WebSearch,WebFetch` |",
        "| **OpenCode** | `v2.7.0` | `opencode run --standalone --auto --model ...#low` | 独立 `XDG_CONFIG_HOME`（零 MCP / 零 Skill / 零 AGENTS.md），`webfetch`/`websearch`/`skill` 设为 `deny` |",
        "",
        "---",
        "",
        "## 一、6 游戏平均值排行榜（`effort=low`）",
        "",
        "> 涵盖：**炸弹人**、**Flappy Bird**、**贪吃蛇**、**打砖块**、**俄罗斯方块**、**坦克大战 (`low`)**；统一按网关日志 `usage.jsonl` 计价（`in=1.19516` / `cache_read=0.29879` / `out=4.18306` per 1M tokens）。",
        "",
        "| 排名 | Agent | smoke+真机 | 渲染无瑕 | 均耗时(s) | 均Input | 均CacheRead | 均Output | 均Total | 缓存命中 | 均请求(主/辅) | 均工具调用 | 均LOC | **均成本(全/主)** | 6局总成本 | 违规 |",
        "| :---: | :--- | :---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :---: | ---: | ---: | ---: | ---: | :---: |",
    ]

    for idx, x in enumerate(aggs, 1):
        medal = {1: "🥇", 2: "🥈", 3: "🥉"}.get(idx, f"#{idx}")
        L.append(
            f"| {medal} | **`{x['agent']}`** | {x['passes']}/{x['n']} | {x['clean_visual']}/{x['n']} | "
            f"{x['wall_avg']:.1f} | {x['in_avg']:,.0f} | {x['cr_avg']:,.0f} | {x['out_avg']:,.0f} | {x['tot_avg']:,.0f} | "
            f"{x['hit']:.1f}% | {x['req_m_avg']:.1f}/{x['req_a_avg']:.1f} | {x['tc_avg']:.1f} | {x['loc_avg']:.0f} | "
            f"**{x['cost_all_avg']:.4f}** / {x['cost_main_avg']:.4f} | {x['cost_all_sum']:.4f} | {x['vio_cnt']} |"
        )

    L += [
        "",
        "### 核心结论",
        "",
        "1. **多局均值反转单局印象**：前 5 个简单游戏里 `omp`（`0.0541`）与 `dsh-tui`（`0.0542`）几乎打平；但一到多轮调试的 `tank-low`，`omp` 触发了 **28 轮 / 29 次工具调用**（`0.2715`，`391.6s`），而 **`dsh-tui` 仅 14 轮**（`0.1410`，`157.0s`）。综合 6 局，`dsh-tui` 拿下**均成本最低、均总词元最少、均耗时最快、6/6 渲染无瑕**。",
        "2. **`droid` 是最稳第二名**：同样 **6/6 渲染无瑕**，请求与工具调用数最少（**8.3 轮 / 8.0 次**），均成本 `0.0793`（仅比 `dsh-tui` 贵 15%）。",
        "3. **缓存命中率与 Output 直接决定账单**：`opencode` 平均总词元（`174.6k`）甚至低于 `omp`（`177.8k`）和 `claude`（`198.7k`），但因缓存命中率仅 `79.8%` 且 Output 最高（`7,844`），最终成本最贵（`0.1129`）。",
        "4. **降档 `low` 收益巨大**：同题坦克大战从 `high` 切到 `low` 后，成本普遍下降 **20%–60%**、耗时缩短 **1.8×–5.8×**。",
        "",
        "---",
        "",
        "## 二、成本、Prompt 体积与分游戏可视化",
        "",
        "![6 游戏平均折算成本拆解](results/charts/cost-breakdown.svg)",
        "",
        "![首轮 Prompt 字节构成](results/charts/prompt-bytes.svg)",
        "",
        "![分游戏折算成本对比](results/charts/per-game-cost.svg)",
        "",
        "![坦克大战 high vs low 对比](results/charts/tank-high-vs-low.svg)",
        "",
        "---",
        "",
        "## 三、35 局真机 LÖVE 11.5 运行与视觉质量矩阵",
        "",
        "> ✅ 真机启动 30 帧无崩溃且无缺字/无瑕疵 · ⚠️ 可运行但缺中文字体或边缘轻微裁切 · ❌ 真机崩溃或全白不可玩",
        "",
        "| 游戏 \\ Agent | `dsh-tui` | `droid` | `omp` | `claude` | `opencode` |",
        "| :--- | :---: | :---: | :---: | :---: | :---: |",
    ]

    for g in GAMES_ALL:
        cells = []
        for a in AGENTS:
            v = lv[g][a]
            r = all_raw[g][a]
            note = VISUAL_NOTES.get((g, a))
            cost_s = f"{r['magpie']['unified_cost_all']:.4f}"
            if not v["real_ok"]:
                cells.append(f"❌ 崩溃<br/><sub>`{cost_s}`</sub>")
            elif note and note[0] == "critical":
                cells.append(f"[❌ 全白!](results/screenshots/{g}/{a}.png)<br/><sub>`{cost_s}`</sub>")
            elif v["static_issues"] or (note and note[0] == "warn"):
                cells.append(f"[⚠️ 瑕疵](results/screenshots/{g}/{a}.png)<br/><sub>`{cost_s}`</sub>")
            else:
                cells.append(f"[✅ PASS](results/screenshots/{g}/{a}.png)<br/><sub>`{cost_s}`</sub>")
        L.append(f"| **{GAME_LABELS[g]}** | " + " | ".join(cells) + " |")

    L += [
        "",
        "### 仅靠无头 `smoke_test.lua` 抓不到的真实问题",
        "",
        "- **❌ `tetris/claude` 真机崩溃**：通过 `smoke_test` 10/10，但 `main.lua:92` 调用 Lua 5.2+ 的 `table.unpack`，在 LuaJIT 2.1 / LÖVE 11.5 下直接报 `attempt to call field 'unpack' (a nil value)`。",
        "- **❌ `flappy/opencode` 全白不可玩**：通过 `smoke_test` 10/10，但误用 LÖVE 0.10 的 `setColor(222, 216, 149)`，真机画面全白只剩一个 2px 黑点。",
        "- **⚠️ 中文缺字 `□□`**：`bomberman/opencode`（3 处）、`flappy/claude`（1 处）、`breakout/omp`（2 处）、`tetris/opencode`（9 处）、`tetris/omp`（8 处）裸调中文 `love.graphics.print` 且未加载中文字体。",
        "- **ℹ️ 轻微瑕疵（可玩）**：`bomberman/dsh-tui` 有个敌人出生在左上通道距玩家 2 格；`tetris/droid` 右侧提示边缘微裁；`tank-low/droid` 底部 HUD 微裁；`tank-low/opencode` 左上 `SCORE: 0` 与红坦微重叠；`tetris/omp` 前 30 帧下落方块尚在 `row < 1` 可见区外。",
        "",
        "---",
        "",
        "## 四、真机截图对照精选",
        "",
        "### 反面 vs 正面案例",
        "",
        "| `flappy/opencode` ❌ 全白（0..255 色值） | `flappy/omp` ✅ 正常 | `tetris/opencode` ⚠️ 中文 □□ | `tetris/dsh-tui` ✅ 清晰英文 HUD |",
        "| :---: | :---: | :---: | :---: |",
        "| <img src=\"results/screenshots/flappy/opencode.png\" width=\"190\"/> | <img src=\"results/screenshots/flappy/omp.png\" width=\"190\"/> | <img src=\"results/screenshots/tetris/opencode.png\" width=\"190\"/> | <img src=\"results/screenshots/tetris/dsh-tui.png\" width=\"190\"/> |",
        "",
        "### 坦克大战 (`tank-low`) 五家画面同台对比",
        "",
        "| `dsh-tui` (`0.1410`) | `droid` (`0.1741`) | `opencode` (`0.2425`) | `claude` (`0.2593`) | `omp` (`0.2715`) |",
        "| :---: | :---: | :---: | :---: | :---: |",
        "| <img src=\"results/screenshots/tank-low/dsh-tui.png\" width=\"165\"/> | <img src=\"results/screenshots/tank-low/droid.png\" width=\"165\"/> | <img src=\"results/screenshots/tank-low/opencode.png\" width=\"165\"/> | <img src=\"results/screenshots/tank-low/claude.png\" width=\"165\"/> | <img src=\"results/screenshots/tank-low/omp.png\" width=\"165\"/> |",
        "",
        "<details>",
        "<summary><b>展开查看全部 34 张真机截图（按游戏分组）</b></summary>",
        "",
    ]

    for g in GAMES_ALL:
        L.append(f"#### {GAME_LABELS[g]} (`{g}`)")
        L.append("")
        L.append("| " + " | ".join(f"`{a}`" for a in AGENTS) + " |")
        L.append("| " + " | ".join(":---:" for _ in AGENTS) + " |")
        img_cells = []
        for a in AGENTS:
            p = f"results/screenshots/{g}/{a}.png"
            if (ROOT / p).exists():
                img_cells.append(f'<img src="{p}" width="160"/>')
            else:
                img_cells.append("❌ 无截图<br/>（真机崩溃）")
        L.append("| " + " | ".join(img_cells) + " |")
        L.append("")

    L += [
        "</details>",
        "",
        "---",
        "",
        "## 五、分游戏完整数据明细",
        "",
        "<details>",
        "<summary><b>展开查看 6 局 <code>low</code> + <code>tank-high</code> 全部原始统计表</b></summary>",
        "",
    ]

    for g in GAMES_ALL:
        L.append(f"### {GAME_LABELS[g]} (`{g}`)")
        L.append("")
        L.append("| Agent | 真机 | smoke | 耗时(s) | LOC | 请求(主/辅) | Effort | Input | CacheRead | Output | Total | 命中率 | 成本(全) | 工具调用分布 |")
        L.append("| :--- | :---: | :---: | ---: | ---: | :---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |")
        for a in AGENTS:
            r = all_raw[g][a]
            mp = r["magpie"]
            v = lv[g][a]
            psum = mp["input_tokens"] + mp["cache_read_tokens"] + mp["cache_write_tokens"]
            hit = mp["cache_read_tokens"] / psum * 100 if psum else 0.0
            eff = f"{'/'.join(mp['main_asked_efforts_seen']) or 'none'}→{'/'.join(mp['main_efforts_seen']) or 'none'}"
            tc = ", ".join(f"{k}:{val}" for k, val in r["metrics"]["tool_calls"].items())
            note = VISUAL_NOTES.get((g, a))
            real_s = "❌ 崩溃" if not v["real_ok"] else ("❌ 全白" if (note and note[0] == "critical") else ("⚠️ 瑕疵" if (v["static_issues"] or (note and note[0] == "warn")) else "✅ PASS"))
            L.append(
                f"| `{a}` | {real_s} | {'PASS' if r['smoke_pass'] else 'FAIL'} | {r['wall_seconds']:.1f} | {r['total_loc']} | "
                f"{mp['requests_main']}/{mp['requests_aux']} | `{eff}` | {mp['input_tokens']:,} | {mp['cache_read_tokens']:,} | "
                f"{mp['output_tokens']:,} | {mp['total_tokens']:,} | {hit:.1f}% | **{mp['unified_cost_all']:.4f}** | `{tc}` |"
            )
        L.append("")

    L += [
        "</details>",
        "",
        "---",
        "",
        "## 六、目录结构与快速复现",
        "",
        "```text",
        "├── games/                  # 6 个游戏的统一 prompt.txt 与只读验收脚本 smoke_test.lua",
        "│   ├── bomberman/  breakout/  flappy/  snake/  tank/  tetris/",
        "├── submissions/            # 全部 35 份生成的纯 Lua 游戏源码（conf/game/main.lua）",
        "├── results/",
        "│   ├── report.html         # 单文件交互式可视化报告（263 KB，内嵌 34 张截图）",
        "│   ├── summary.md / .json  # 去敏后的 6 游戏均值与分游戏指标",
        "│   ├── love_verify.md/.json# 真机 LÖVE 11.5 验证与静态审计结果",
        "│   ├── charts/             # README 引用的 4 张静态矢量 SVG 图表",
        "│   └── screenshots/        # 全部 34 张 OpenGL 离屏渲染 PNG 截图",
        "└── scripts/",
        "    ├── prepare_configs.example.py  # 无密钥隔离配置生成模板",
        "    ├── verify_submissions.py       # 批量校验 smoke_test + luac + LuaJIT 语法",
        "    ├── love_real_verify.py         # 真机 LÖVE 11.5 离屏渲染 30 帧 + 截图 + 静态审计",
        "    ├── build_html_report.py        # 重新生成 results/report.html",
        "    ├── build_readme.py             # 重新生成本 README 与 SVG 图表",
        "    └── play.sh                     # 直接启动任意产物试玩",
        "```",
        "",
        "```bash",
        "# 1. 试玩任意一局生成结果（需安装 LÖVE 11.5）",
        "LOVE_BIN=/path/to/love ./scripts/play.sh tank-low dsh-tui",
        "LOVE_BIN=/path/to/love ./scripts/play.sh bomberman dsh-tui",
        "LOVE_BIN=/path/to/love ./scripts/play.sh flappy omp",
        "",
        "# 2. 批量校验全部 35 份提交的无头逻辑与语法",
        "python3 scripts/verify_submissions.py",
        "",
        "# 3. 真机 LÖVE 11.5 离屏渲染 30 帧 + 静态审计 + 重新生成图表/报告",
        "LOVE_BIN=/path/to/love python3 scripts/love_real_verify.py",
        "python3 scripts/build_html_report.py && python3 scripts/build_readme.py",
        "```",
        "",
        "## 方法论与透明性说明",
        "",
        "- **隔离与防作弊**：所有 Agent 均在独立 `git worktree` 中运行，工作区仅含只读 `smoke_test.lua`（`chmod 444` + SHA-256 防篡改），统一禁用联网、MCP、Skill。",
        "- **网关防串号计量**：每局前后记录本地网关 `usage.jsonl` 字节偏移，按 `agent + session_id / response_id` 过滤并发外部会话（如 `tank-high` 的 claude 局自动剔除了 1 条外部记录）。",
        "- **`omp` 配置说明**：使用独立 `PI_CODING_AGENT_DIR`（排除自定义 `SYSTEM.md` / MCP / 技能 / 扩展），并通过 `--no-tools --tools read,edit,write,bash,grep,glob,todo` 裁掉 `eval` / LSP / DAP 等非核心工具。",
        "- **`dsh-tui` 说明**：其 `dst run` 适配器暂不接受当前 `dsh 0.4.0-rc.2`，改走同引擎 `dsh --profile headless` + 干净 `--patch` 叠加层（`low` 套件显式配置 `reasoningEffort: \"low\"`，6/6 实测均为 `low→low`）。",
        "- **`droid` 说明**：`tank-high` 传 `-r high` 但网关日志实测为 `xhigh→max`；`low` 套件的 `flappy` 与 `tank-low` 中有少量 `none` 辅助记录，主请求均为 `low→low`。",
        "- **脱敏说明**：本仓库不包含任何 API Key、私有域名、IP、本机绝对路径、会话 ID 或原始日志。",
        "",
        "## License",
        "",
        "[MIT](LICENSE)",
        "",
    ]

    (ROOT / "README.md").write_text("\n".join(L), encoding="utf-8")
    print("Generated README.md and 4 SVG charts under results/charts/")


if __name__ == "__main__":
    main()
