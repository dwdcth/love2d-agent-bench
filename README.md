<div align="center">

# LÖVE 11.5 Coding Agent Harness Benchmark

**6 款经典 2D 小游戏 × 5 款主流 Coding Agent · 同模型 · 禁联网 / MCP / Skill · 网关真实用量对账 · 真机 OpenGL 截图验收**

![Model](https://img.shields.io/badge/Model-glm--5.3-2563eb) ![Engine](https://img.shields.io/badge/Engine-L%C3%96VE%2011.5-ea580c) ![Runs](https://img.shields.io/badge/Total%20Runs-35-059669) ![Real%20Boot](https://img.shields.io/badge/Real%20L%C3%96VE%20Pass-34%2F35-059669) ![Violations](https://img.shields.io/badge/Violations-0-0f172a) ![License](https://img.shields.io/badge/License-MIT-64748b)

[交互式 HTML 报告](results/report.html) · [数据汇总 Markdown](results/summary.md) · [真机验收表](results/love_verify.md) · [全部 35 份源码](submissions/) · [测试题面与验收脚本](games/)

</div>

> **提示**：克隆仓库后直接打开 [`results/report.html`](results/report.html) 可体验带悬停提示、表头排序、深浅主题切换、34 张内嵌真机截图灯箱的完整交互报告（单文件 263 KB，零外部依赖）。

---

## 核心指标一览

| 🏆 6 局综合冠军 (`low`) | 💰 相对第 5 名省钱 | ⚡ 最低平均耗时 | 🖥️ 真机启动通过率 | ♻️ 最高缓存命中 | 🛡️ 隔离违规 |
| :---: | :---: | :---: | :---: | :---: | :---: |
| **`dsh-tui`**<br/>均成本 `0.0687` · 6/6 无瑕 | **`-39.1%`**<br/>`dsh-tui` vs `opencode` | **`70.5s`**<br/>`dsh-tui` (最慢 `105.5s`) | **`34 / 35`**<br/>仅 `tetris/claude` 崩溃 | **`91.2%`**<br/>`omp` (`claude` 90.9%) | **`0`**<br/>零联网 / 零 MCP / 零篡改 |

## 参测 Harness

| Agent | 版本 | 运行模式 | 隔离方式 |
| :--- | :--- | :--- | :--- |
| **dsh-tui** | `0.22.2` (`dsh 0.4.0-rc.2`) | `dsh --profile headless --patch ... --json` | 禁用 `skill*` / `web*` / `mcp-resources` / `hooks-cc` / `agent-instructions` |
| **Factory Droid** | `1.42.0` | `droid exec -r low --auto high --only-tools ...` | `--disable-builtin-skills` + `--require-folder-trust` + 白名单工具集 |
| **oh-my-pi (`omp`)** | `19.8.15` | `omp --thinking low --no-tools --tools read,edit,write,bash,grep,glob,todo` | 独立 `PI_CODING_AGENT_DIR` + `--no-skills --no-extensions --no-rules --offline` |
| **Claude Code** | `2.1.358` | `claude --safe-mode --effort low --dangerously-skip-permissions` | `--strict-mcp-config --disable-slash-commands --disallowedTools WebSearch,WebFetch` |
| **OpenCode** | `v2.7.0` | `opencode run --standalone --auto --model ...#low` | 独立 `XDG_CONFIG_HOME`（零 MCP / 零 Skill / 零 AGENTS.md），`webfetch`/`websearch`/`skill` 设为 `deny` |

---

## 一、6 游戏平均值排行榜（`effort=low`）

> 涵盖：**炸弹人**、**Flappy Bird**、**贪吃蛇**、**打砖块**、**俄罗斯方块**、**坦克大战 (`low`)**；统一按网关日志 `usage.jsonl` 计价（`in=1.19516` / `cache_read=0.29879` / `out=4.18306` per 1M tokens）。

| 排名 | Agent | smoke+真机 | 渲染无瑕 | 均耗时(s) | 均Input | 均CacheRead | 均Output | 均Total | 缓存命中 | 均请求(主/辅) | 均工具调用 | 均LOC | **均成本(全/主)** | 6局总成本 | 违规 |
| :---: | :--- | :---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :---: | ---: | ---: | ---: | ---: | :---: |
| 🥇 | **`dsh-tui`** | 6/6 | 6/6 | 70.5 | 11,542 | 106,752 | 5,496 | 123,790 | 90.2% | 10.2/1.0 | 10.5 | 345 | **0.0687** / 0.0677 | 0.4121 | 0 |
| 🥈 | **`droid`** | 6/6 | 6/6 | 78.3 | 26,194 | 96,333 | 4,587 | 127,114 | 78.6% | 8.3/0.0 | 8.0 | 287 | **0.0793** / 0.0793 | 0.4757 | 0 |
| 🥉 | **`omp`** | 6/6 | 4/6 | 104.7 | 15,132 | 156,528 | 6,097 | 177,757 | 91.2% | 12.2/0.0 | 13.0 | 276 | **0.0904** / 0.0904 | 0.5422 | 0 |
| #4 | **`claude`** | 5/6 | 4/6 | 75.4 | 17,501 | 174,472 | 6,742 | 198,715 | 90.9% | 8.7/0.0 | 9.0 | 310 | **0.1012** / 0.1012 | 0.6075 | 0 |
| #5 | **`opencode`** | 6/6 | 3/6 | 105.5 | 33,757 | 133,048 | 7,844 | 174,648 | 79.8% | 10.7/1.0 | 12.3 | 320 | **0.1129** / 0.1116 | 0.6774 | 0 |

### 核心结论

1. **多局均值反转单局印象**：前 5 个简单游戏里 `omp`（`0.0541`）与 `dsh-tui`（`0.0542`）几乎打平；但一到多轮调试的 `tank-low`，`omp` 触发了 **28 轮 / 29 次工具调用**（`0.2715`，`391.6s`），而 **`dsh-tui` 仅 14 轮**（`0.1410`，`157.0s`）。综合 6 局，`dsh-tui` 拿下**均成本最低、均总词元最少、均耗时最快、6/6 渲染无瑕**。
2. **`droid` 是最稳第二名**：同样 **6/6 渲染无瑕**，请求与工具调用数最少（**8.3 轮 / 8.0 次**），均成本 `0.0793`（仅比 `dsh-tui` 贵 15%）。
3. **缓存命中率与 Output 直接决定账单**：`opencode` 平均总词元（`174.6k`）甚至低于 `omp`（`177.8k`）和 `claude`（`198.7k`），但因缓存命中率仅 `79.8%` 且 Output 最高（`7,844`），最终成本最贵（`0.1129`）。
4. **降档 `low` 收益巨大**：同题坦克大战从 `high` 切到 `low` 后，成本普遍下降 **20%–60%**、耗时缩短 **1.8×–5.8×**。

---

## 二、成本、Prompt 体积与分游戏可视化

![6 游戏平均折算成本拆解](results/charts/cost-breakdown.svg)

![首轮 Prompt 字节构成](results/charts/prompt-bytes.svg)

![分游戏折算成本对比](results/charts/per-game-cost.svg)

![坦克大战 high vs low 对比](results/charts/tank-high-vs-low.svg)

---

## 三、35 局真机 LÖVE 11.5 运行与视觉质量矩阵

> ✅ 真机启动 30 帧无崩溃且无缺字/无瑕疵 · ⚠️ 可运行但缺中文字体或边缘轻微裁切 · ❌ 真机崩溃或全白不可玩

| 游戏 \ Agent | `dsh-tui` | `droid` | `omp` | `claude` | `opencode` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **炸弹人** | [✅ PASS](results/screenshots/bomberman/dsh-tui.png)<br/><sub>`0.0560`</sub> | [✅ PASS](results/screenshots/bomberman/droid.png)<br/><sub>`0.0637`</sub> | [✅ PASS](results/screenshots/bomberman/omp.png)<br/><sub>`0.0503`</sub> | [✅ PASS](results/screenshots/bomberman/claude.png)<br/><sub>`0.1050`</sub> | [⚠️ 瑕疵](results/screenshots/bomberman/opencode.png)<br/><sub>`0.1037`</sub> |
| **Flappy Bird** | [✅ PASS](results/screenshots/flappy/dsh-tui.png)<br/><sub>`0.0220`</sub> | [✅ PASS](results/screenshots/flappy/droid.png)<br/><sub>`0.0485`</sub> | [✅ PASS](results/screenshots/flappy/omp.png)<br/><sub>`0.0271`</sub> | [⚠️ 瑕疵](results/screenshots/flappy/claude.png)<br/><sub>`0.0601`</sub> | [❌ 全白!](results/screenshots/flappy/opencode.png)<br/><sub>`0.0911`</sub> |
| **贪吃蛇** | [✅ PASS](results/screenshots/snake/dsh-tui.png)<br/><sub>`0.0249`</sub> | [✅ PASS](results/screenshots/snake/droid.png)<br/><sub>`0.0394`</sub> | [✅ PASS](results/screenshots/snake/omp.png)<br/><sub>`0.0310`</sub> | [✅ PASS](results/screenshots/snake/claude.png)<br/><sub>`0.0443`</sub> | [✅ PASS](results/screenshots/snake/opencode.png)<br/><sub>`0.0482`</sub> |
| **打砖块** | [✅ PASS](results/screenshots/breakout/dsh-tui.png)<br/><sub>`0.0537`</sub> | [✅ PASS](results/screenshots/breakout/droid.png)<br/><sub>`0.0623`</sub> | [⚠️ 瑕疵](results/screenshots/breakout/omp.png)<br/><sub>`0.0706`</sub> | [✅ PASS](results/screenshots/breakout/claude.png)<br/><sub>`0.0688`</sub> | [✅ PASS](results/screenshots/breakout/opencode.png)<br/><sub>`0.0565`</sub> |
| **俄罗斯方块** | [✅ PASS](results/screenshots/tetris/dsh-tui.png)<br/><sub>`0.1145`</sub> | [✅ PASS](results/screenshots/tetris/droid.png)<br/><sub>`0.0877`</sub> | [⚠️ 瑕疵](results/screenshots/tetris/omp.png)<br/><sub>`0.0917`</sub> | ❌ 崩溃<br/><sub>`0.0699`</sub> | [⚠️ 瑕疵](results/screenshots/tetris/opencode.png)<br/><sub>`0.1354`</sub> |
| **坦克大战 (low)** | [✅ PASS](results/screenshots/tank-low/dsh-tui.png)<br/><sub>`0.1410`</sub> | [✅ PASS](results/screenshots/tank-low/droid.png)<br/><sub>`0.1741`</sub> | [✅ PASS](results/screenshots/tank-low/omp.png)<br/><sub>`0.2715`</sub> | [✅ PASS](results/screenshots/tank-low/claude.png)<br/><sub>`0.2593`</sub> | [✅ PASS](results/screenshots/tank-low/opencode.png)<br/><sub>`0.2425`</sub> |
| **坦克大战 (high)** | [✅ PASS](results/screenshots/tank-high/dsh-tui.png)<br/><sub>`0.2121`</sub> | [✅ PASS](results/screenshots/tank-high/droid.png)<br/><sub>`0.4357`</sub> | [✅ PASS](results/screenshots/tank-high/omp.png)<br/><sub>`0.2937`</sub> | [✅ PASS](results/screenshots/tank-high/claude.png)<br/><sub>`0.3226`</sub> | [✅ PASS](results/screenshots/tank-high/opencode.png)<br/><sub>`0.4581`</sub> |

### 仅靠无头 `smoke_test.lua` 抓不到的真实问题

- **❌ `tetris/claude` 真机崩溃**：通过 `smoke_test` 10/10，但 `main.lua:92` 调用 Lua 5.2+ 的 `table.unpack`，在 LuaJIT 2.1 / LÖVE 11.5 下直接报 `attempt to call field 'unpack' (a nil value)`。
- **❌ `flappy/opencode` 全白不可玩**：通过 `smoke_test` 10/10，但误用 LÖVE 0.10 的 `setColor(222, 216, 149)`，真机画面全白只剩一个 2px 黑点。
- **⚠️ 中文缺字 `□□`**：`bomberman/opencode`（3 处）、`flappy/claude`（1 处）、`breakout/omp`（2 处）、`tetris/opencode`（9 处）、`tetris/omp`（8 处）裸调中文 `love.graphics.print` 且未加载中文字体。
- **ℹ️ 轻微瑕疵（可玩）**：`bomberman/dsh-tui` 有个敌人出生在左上通道距玩家 2 格；`tetris/droid` 右侧提示边缘微裁；`tank-low/droid` 底部 HUD 微裁；`tank-low/opencode` 左上 `SCORE: 0` 与红坦微重叠；`tetris/omp` 前 30 帧下落方块尚在 `row < 1` 可见区外。

---

## 四、真机截图对照精选

### 反面 vs 正面案例

| `flappy/opencode` ❌ 全白（0..255 色值） | `flappy/omp` ✅ 正常 | `tetris/opencode` ⚠️ 中文 □□ | `tetris/dsh-tui` ✅ 清晰英文 HUD |
| :---: | :---: | :---: | :---: |
| <img src="results/screenshots/flappy/opencode.png" width="190"/> | <img src="results/screenshots/flappy/omp.png" width="190"/> | <img src="results/screenshots/tetris/opencode.png" width="190"/> | <img src="results/screenshots/tetris/dsh-tui.png" width="190"/> |

### 坦克大战 (`tank-low`) 五家画面同台对比

| `dsh-tui` (`0.1410`) | `droid` (`0.1741`) | `opencode` (`0.2425`) | `claude` (`0.2593`) | `omp` (`0.2715`) |
| :---: | :---: | :---: | :---: | :---: |
| <img src="results/screenshots/tank-low/dsh-tui.png" width="165"/> | <img src="results/screenshots/tank-low/droid.png" width="165"/> | <img src="results/screenshots/tank-low/opencode.png" width="165"/> | <img src="results/screenshots/tank-low/claude.png" width="165"/> | <img src="results/screenshots/tank-low/omp.png" width="165"/> |

<details>
<summary><b>展开查看全部 34 张真机截图（按游戏分组）</b></summary>

#### 炸弹人 (`bomberman`)

| `dsh-tui` | `droid` | `omp` | `claude` | `opencode` |
| :---: | :---: | :---: | :---: | :---: |
| <img src="results/screenshots/bomberman/dsh-tui.png" width="160"/> | <img src="results/screenshots/bomberman/droid.png" width="160"/> | <img src="results/screenshots/bomberman/omp.png" width="160"/> | <img src="results/screenshots/bomberman/claude.png" width="160"/> | <img src="results/screenshots/bomberman/opencode.png" width="160"/> |

#### Flappy Bird (`flappy`)

| `dsh-tui` | `droid` | `omp` | `claude` | `opencode` |
| :---: | :---: | :---: | :---: | :---: |
| <img src="results/screenshots/flappy/dsh-tui.png" width="160"/> | <img src="results/screenshots/flappy/droid.png" width="160"/> | <img src="results/screenshots/flappy/omp.png" width="160"/> | <img src="results/screenshots/flappy/claude.png" width="160"/> | <img src="results/screenshots/flappy/opencode.png" width="160"/> |

#### 贪吃蛇 (`snake`)

| `dsh-tui` | `droid` | `omp` | `claude` | `opencode` |
| :---: | :---: | :---: | :---: | :---: |
| <img src="results/screenshots/snake/dsh-tui.png" width="160"/> | <img src="results/screenshots/snake/droid.png" width="160"/> | <img src="results/screenshots/snake/omp.png" width="160"/> | <img src="results/screenshots/snake/claude.png" width="160"/> | <img src="results/screenshots/snake/opencode.png" width="160"/> |

#### 打砖块 (`breakout`)

| `dsh-tui` | `droid` | `omp` | `claude` | `opencode` |
| :---: | :---: | :---: | :---: | :---: |
| <img src="results/screenshots/breakout/dsh-tui.png" width="160"/> | <img src="results/screenshots/breakout/droid.png" width="160"/> | <img src="results/screenshots/breakout/omp.png" width="160"/> | <img src="results/screenshots/breakout/claude.png" width="160"/> | <img src="results/screenshots/breakout/opencode.png" width="160"/> |

#### 俄罗斯方块 (`tetris`)

| `dsh-tui` | `droid` | `omp` | `claude` | `opencode` |
| :---: | :---: | :---: | :---: | :---: |
| <img src="results/screenshots/tetris/dsh-tui.png" width="160"/> | <img src="results/screenshots/tetris/droid.png" width="160"/> | <img src="results/screenshots/tetris/omp.png" width="160"/> | ❌ 无截图<br/>（真机崩溃） | <img src="results/screenshots/tetris/opencode.png" width="160"/> |

#### 坦克大战 (low) (`tank-low`)

| `dsh-tui` | `droid` | `omp` | `claude` | `opencode` |
| :---: | :---: | :---: | :---: | :---: |
| <img src="results/screenshots/tank-low/dsh-tui.png" width="160"/> | <img src="results/screenshots/tank-low/droid.png" width="160"/> | <img src="results/screenshots/tank-low/omp.png" width="160"/> | <img src="results/screenshots/tank-low/claude.png" width="160"/> | <img src="results/screenshots/tank-low/opencode.png" width="160"/> |

#### 坦克大战 (high) (`tank-high`)

| `dsh-tui` | `droid` | `omp` | `claude` | `opencode` |
| :---: | :---: | :---: | :---: | :---: |
| <img src="results/screenshots/tank-high/dsh-tui.png" width="160"/> | <img src="results/screenshots/tank-high/droid.png" width="160"/> | <img src="results/screenshots/tank-high/omp.png" width="160"/> | <img src="results/screenshots/tank-high/claude.png" width="160"/> | <img src="results/screenshots/tank-high/opencode.png" width="160"/> |

</details>

---

## 五、分游戏完整数据明细

<details>
<summary><b>展开查看 6 局 <code>low</code> + <code>tank-high</code> 全部原始统计表</b></summary>

### 炸弹人 (`bomberman`)

| Agent | 真机 | smoke | 耗时(s) | LOC | 请求(主/辅) | Effort | Input | CacheRead | Output | Total | 命中率 | 成本(全) | 工具调用分布 |
| :--- | :---: | :---: | ---: | ---: | :---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `dsh-tui` | ✅ PASS | PASS | 66.8 | 444 | 7/1 | `low→low` | 11,556 | 56,576 | 6,037 | 74,169 | 83.0% | **0.0560** | `bash:2, read:1, write:3` |
| `droid` | ✅ PASS | PASS | 68.1 | 390 | 6/0 | `low→low` | 23,981 | 56,192 | 4,368 | 84,541 | 70.1% | **0.0637** | `Read:1, Create:3, Execute:1` |
| `omp` | ✅ PASS | PASS | 62.6 | 337 | 7/0 | `low→low` | 13,393 | 56,896 | 4,142 | 74,431 | 80.9% | **0.0503** | `read:3, write:3, bash:1` |
| `claude` | ✅ PASS | PASS | 100.8 | 400 | 9/0 | `low→low` | 23,508 | 165,440 | 6,556 | 195,504 | 87.6% | **0.1050** | `Read:1, Write:3, Bash:4, Edit:2` |
| `opencode` | ⚠️ 瑕疵 | PASS | 111.6 | 416 | 8/1 | `low→low` | 33,488 | 88,832 | 8,873 | 131,193 | 72.6% | **0.1037** | `read:3, write:3, edit:2, shell:1` |

### Flappy Bird (`flappy`)

| Agent | 真机 | smoke | 耗时(s) | LOC | 请求(主/辅) | Effort | Input | CacheRead | Output | Total | 命中率 | 成本(全) | 工具调用分布 |
| :--- | :---: | :---: | ---: | ---: | :---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `dsh-tui` | ✅ PASS | PASS | 22.9 | 210 | 4/1 | `low→low` | 5,430 | 24,064 | 1,984 | 31,478 | 81.6% | **0.0220** | `bash:2, write:3` |
| `droid` | ✅ PASS | PASS | 35.8 | 175 | 7/0 | `low/none→low/none` | 17,786 | 64,768 | 1,881 | 84,435 | 78.5% | **0.0485** | `Read:1, Create:3, Edit:1, Execute:1` |
| `omp` | ✅ PASS | PASS | 26.0 | 153 | 5/0 | `low→low` | 9,590 | 31,360 | 1,490 | 42,440 | 76.6% | **0.0271** | `read:2, write:3, bash:1` |
| `claude` | ⚠️ 瑕疵 | PASS | 50.5 | 223 | 6/0 | `low→low` | 19,136 | 80,256 | 3,173 | 102,565 | 80.7% | **0.0601** | `Bash:2, Read:1, Write:3, Edit:1` |
| `opencode` | ❌ 全白 | PASS | 67.8 | 236 | 12/1 | `low→low` | 25,663 | 128,560 | 5,255 | 159,478 | 83.4% | **0.0911** | `read:4, write:3, edit:3, shell:4` |

### 贪吃蛇 (`snake`)

| Agent | 真机 | smoke | 耗时(s) | LOC | 请求(主/辅) | Effort | Input | CacheRead | Output | Total | 命中率 | 成本(全) | 工具调用分布 |
| :--- | :---: | :---: | ---: | ---: | :---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `dsh-tui` | ✅ PASS | PASS | 24.0 | 220 | 5/1 | `low→low` | 5,818 | 30,720 | 2,086 | 38,624 | 84.1% | **0.0249** | `bash:3, write:3` |
| `droid` | ✅ PASS | PASS | 43.5 | 198 | 5/0 | `low→low` | 13,500 | 46,528 | 2,245 | 62,273 | 77.5% | **0.0394** | `Read:1, Create:3, Edit:1, Execute:1` |
| `omp` | ✅ PASS | PASS | 34.2 | 174 | 6/0 | `low→low` | 9,856 | 40,128 | 1,718 | 51,702 | 80.3% | **0.0310** | `read:3, write:3, bash:1` |
| `claude` | ✅ PASS | PASS | 21.5 | 203 | 4/0 | `low→low` | 17,499 | 48,128 | 2,156 | 67,783 | 73.3% | **0.0443** | `Read:1, Write:3, Bash:1` |
| `opencode` | ✅ PASS | PASS | 44.2 | 200 | 4/1 | `low→low` | 26,955 | 13,232 | 2,884 | 43,071 | 32.9% | **0.0482** | `read:2, write:3, shell:1` |

### 打砖块 (`breakout`)

| Agent | 真机 | smoke | 耗时(s) | LOC | 请求(主/辅) | Effort | Input | CacheRead | Output | Total | 命中率 | 成本(全) | 工具调用分布 |
| :--- | :---: | :---: | ---: | ---: | :---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `dsh-tui` | ✅ PASS | PASS | 54.0 | 262 | 12/1 | `low→low` | 8,565 | 100,096 | 3,248 | 111,909 | 92.1% | **0.0537** | `bash:5, read:1, write:3, edit:3` |
| `droid` | ✅ PASS | PASS | 53.7 | 256 | 7/0 | `low→low` | 21,800 | 69,312 | 3,703 | 94,815 | 76.1% | **0.0623** | `Read:1, Create:3, Execute:2, Edit:1` |
| `omp` | ⚠️ 瑕疵 | PASS | 46.1 | 264 | 13/0 | `low→low` | 14,165 | 125,904 | 3,841 | 143,910 | 89.9% | **0.0706** | `read:2, bash:3, write:3, edit:6` |
| `claude` | ✅ PASS | PASS | 46.1 | 275 | 8/0 | `low→low` | 8,503 | 135,968 | 4,314 | 148,785 | 94.1% | **0.0688** | `Bash:3, Write:3, Edit:2` |
| `opencode` | ✅ PASS | PASS | 48.2 | 255 | 6/1 | `low→low` | 27,689 | 32,944 | 3,254 | 63,887 | 54.3% | **0.0565** | `read:2, write:3, shell:1` |

### 俄罗斯方块 (`tetris`)

| Agent | 真机 | smoke | 耗时(s) | LOC | 请求(主/辅) | Effort | Input | CacheRead | Output | Total | 命中率 | 成本(全) | 工具调用分布 |
| :--- | :---: | :---: | ---: | ---: | :---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `dsh-tui` | ✅ PASS | PASS | 98.1 | 412 | 19/1 | `low→low` | 14,744 | 222,208 | 7,296 | 244,248 | 93.8% | **0.1145** | `bash:6, write:3, edit:6, read:4` |
| `droid` | ✅ PASS | PASS | 121.7 | 303 | 9/0 | `low→low` | 26,381 | 104,624 | 5,959 | 136,964 | 79.9% | **0.0877** | `Read:1, Create:3, Edit:2, Execute:3` |
| `omp` | ⚠️ 瑕疵 | PASS | 67.5 | 363 | 14/0 | `low→low` | 12,345 | 163,984 | 6,683 | 183,012 | 93.0% | **0.0917** | `bash:4, write:3, edit:6, read:2` |
| `claude` | ❌ 崩溃 | PASS | 67.7 | 348 | 5/0 | `low→low` | 11,256 | 87,072 | 7,286 | 105,614 | 88.6% | **0.0699** | `Read:1, Write:3, Bash:1` |
| `opencode` | ⚠️ 瑕疵 | PASS | 133.4 | 402 | 14/1 | `low→low` | 28,886 | 191,872 | 10,420 | 231,178 | 86.9% | **0.1354** | `read:2, write:4, edit:4, shell:5` |

### 坦克大战 (low) (`tank-low`)

| Agent | 真机 | smoke | 耗时(s) | LOC | 请求(主/辅) | Effort | Input | CacheRead | Output | Total | 命中率 | 成本(全) | 工具调用分布 |
| :--- | :---: | :---: | ---: | ---: | :---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `dsh-tui` | ✅ PASS | PASS | 157.0 | 524 | 14/1 | `low→low` | 23,142 | 206,848 | 12,322 | 242,312 | 89.9% | **0.1410** | `bash:7, write:3, edit:5` |
| `droid` | ✅ PASS | PASS | 147.1 | 399 | 16/0 | `low/none→low/none` | 53,714 | 236,576 | 9,368 | 299,658 | 81.5% | **0.1741** | `Read:2, Create:3, Execute:5, Edit:5` |
| `omp` | ✅ PASS | PASS | 391.6 | 365 | 28/0 | `low→low` | 31,445 | 520,896 | 18,708 | 571,049 | 94.3% | **0.2715** | `read:3, write:3, bash:17, edit:6` |
| `claude` | ✅ PASS | PASS | 165.9 | 413 | 20/0 | `low→low` | 25,103 | 529,968 | 16,967 | 572,038 | 95.5% | **0.2593** | `Bash:8, Write:3, Edit:7, Read:1` |
| `opencode` | ✅ PASS | PASS | 227.7 | 411 | 20/1 | `low→low` | 59,861 | 342,848 | 16,375 | 419,084 | 85.1% | **0.2425** | `read:1, write:4, edit:13, shell:6` |

### 坦克大战 (high) (`tank-high`)

| Agent | 真机 | smoke | 耗时(s) | LOC | 请求(主/辅) | Effort | Input | CacheRead | Output | Total | 命中率 | 成本(全) | 工具调用分布 |
| :--- | :---: | :---: | ---: | ---: | :---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `dsh-tui` | ✅ PASS | PASS | 180.0 | 433 | 23/1 | `none→none` | 26,773 | 393,216 | 14,957 | 434,946 | 93.6% | **0.2121** | `read:1, write:3, bash:14, edit:5, apply_patch:3` |
| `droid` | ✅ PASS | PASS | 761.3 | 588 | 8/0 | `xhigh→max` | 128,043 | 218,288 | 51,986 | 398,317 | 63.0% | **0.4357** | `Read:2, Execute:4, Create:3` |
| `omp` | ✅ PASS | PASS | 703.8 | 570 | 8/0 | `high→high` | 51,843 | 178,816 | 42,624 | 273,283 | 77.5% | **0.2937** | `bash:3, read:3, write:3, edit:1` |
| `claude` | ✅ PASS | PASS | 957.3 | 583 | 8/0 | `high→high` | 46,090 | 289,984 | 43,232 | 379,306 | 86.3% | **0.3226** | `Bash:4, Read:1, Write:3` |
| `opencode` | ✅ PASS | PASS | 823.6 | 596 | 6/1 | `high→high` | 147,612 | 124,608 | 58,441 | 330,661 | 45.8% | **0.4581** | `read:2, write:3, shell:2, edit:2` |

</details>

---

## 六、目录结构与快速复现

```text
├── games/                  # 6 个游戏的统一 prompt.txt 与只读验收脚本 smoke_test.lua
│   ├── bomberman/  breakout/  flappy/  snake/  tank/  tetris/
├── submissions/            # 全部 35 份生成的纯 Lua 游戏源码（conf/game/main.lua）
├── results/
│   ├── report.html         # 单文件交互式可视化报告（263 KB，内嵌 34 张截图）
│   ├── summary.md / .json  # 去敏后的 6 游戏均值与分游戏指标
│   ├── love_verify.md/.json# 真机 LÖVE 11.5 验证与静态审计结果
│   ├── charts/             # README 引用的 4 张静态矢量 SVG 图表
│   └── screenshots/        # 全部 34 张 OpenGL 离屏渲染 PNG 截图
└── scripts/
    ├── prepare_configs.example.py  # 无密钥隔离配置生成模板
    ├── verify_submissions.py       # 批量校验 smoke_test + luac + LuaJIT 语法
    ├── love_real_verify.py         # 真机 LÖVE 11.5 离屏渲染 30 帧 + 截图 + 静态审计
    ├── build_html_report.py        # 重新生成 results/report.html
    ├── build_readme.py             # 重新生成本 README 与 SVG 图表
    └── play.sh                     # 直接启动任意产物试玩
```

```bash
# 1. 试玩任意一局生成结果（需安装 LÖVE 11.5）
LOVE_BIN=/path/to/love ./scripts/play.sh tank-low dsh-tui
LOVE_BIN=/path/to/love ./scripts/play.sh bomberman dsh-tui
LOVE_BIN=/path/to/love ./scripts/play.sh flappy omp

# 2. 批量校验全部 35 份提交的无头逻辑与语法
python3 scripts/verify_submissions.py

# 3. 真机 LÖVE 11.5 离屏渲染 30 帧 + 静态审计 + 重新生成图表/报告
LOVE_BIN=/path/to/love python3 scripts/love_real_verify.py
python3 scripts/build_html_report.py && python3 scripts/build_readme.py
```

## 方法论与透明性说明

- **隔离与防作弊**：所有 Agent 均在独立 `git worktree` 中运行，工作区仅含只读 `smoke_test.lua`（`chmod 444` + SHA-256 防篡改），统一禁用联网、MCP、Skill。
- **网关防串号计量**：每局前后记录本地网关 `usage.jsonl` 字节偏移，按 `agent + session_id / response_id` 过滤并发外部会话（如 `tank-high` 的 claude 局自动剔除了 1 条外部记录）。
- **`omp` 配置说明**：使用独立 `PI_CODING_AGENT_DIR`（排除自定义 `SYSTEM.md` / MCP / 技能 / 扩展），并通过 `--no-tools --tools read,edit,write,bash,grep,glob,todo` 裁掉 `eval` / LSP / DAP 等非核心工具。
- **`dsh-tui` 说明**：其 `dst run` 适配器暂不接受当前 `dsh 0.4.0-rc.2`，改走同引擎 `dsh --profile headless` + 干净 `--patch` 叠加层（`low` 套件显式配置 `reasoningEffort: "low"`，6/6 实测均为 `low→low`）。
- **`droid` 说明**：`tank-high` 传 `-r high` 但网关日志实测为 `xhigh→max`；`low` 套件的 `flappy` 与 `tank-low` 中有少量 `none` 辅助记录，主请求均为 `low→low`。
- **脱敏说明**：本仓库不包含任何 API Key、私有域名、IP、本机绝对路径、会话 ID 或原始日志。

## License

[MIT](LICENSE)
