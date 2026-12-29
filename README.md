# love2d-agent-bench

用 **6 款经典 LÖVE 11.5 (Love2D) 2D 小游戏**（炸弹人、Flappy Bird、贪吃蛇、打砖块、俄罗斯方块、坦克大战）对 5 款主流 Coding Agent Harness 进行**同底座模型、无联网、无 MCP、无 Skill** 的词元消耗与真机渲染盲测。

参测 Harness：
- **dsh-tui**（运行于同引擎 `dsh 0.4.0-rc.2 headless`）
- **Factory Droid**（`1.42.0`）
- **oh-my-pi / omp**（`19.8.15`，独立 `PI_CODING_AGENT_DIR` + 核心工具集）
- **Claude Code**（`2.1.358`，`--safe-mode`）
- **OpenCode**（`v2.7.0`，独立 `XDG_CONFIG_HOME`）

所有测试统一使用同一底座模型 `glm-5.3`（Anthropic Messages 协议），并通过本地网关用量日志（`usage.jsonl`）做真实口径对账。

---

## 核心结果（6 游戏 `effort=low` 平均值）

> 统一计价口径：`input = 1.19516` / `cache_read = 0.29879` / `output = 4.18306`（per 1M tokens）。完整交互式图表与 34 张内嵌真机截图见 [`results/report.html`](results/report.html)。

| 排名 | Agent | smoke+真机 | 渲染无瑕 | 平均耗时(s) | 平均Input | 平均CacheRead | 平均Output | 平均Total | 缓存命中 | 平均请求(主/辅) | 平均LOC | **平均成本(全/主)** | 6局总成本 | 违规 |
| :---: | :--- | :---: | :---: | ---: | ---: | ---: | ---: | ---: | ---: | :---: | ---: | ---: | ---: | :---: |
| 1 | **dsh-tui** (`dsh headless`) | 6/6 | 6/6 | 70.5 | 11,542 | 106,752 | 5,496 | 123,790 | 90.2% | 10.2 / 1.0 | 345 | **0.0687** / 0.0677 | 0.4121 | 0 |
| 2 | **droid** | 6/6 | 6/6 | 78.3 | 26,194 | 96,333 | 4,587 | 127,114 | 78.6% | 8.3 / 0.0 | 287 | **0.0793** / 0.0793 | 0.4757 | 0 |
| 3 | **omp** | 6/6 | 4/6 | 104.7 | 15,132 | 156,528 | 6,097 | 177,757 | 91.2% | 12.2 / 0.0 | 276 | **0.0904** / 0.0904 | 0.5422 | 0 |
| 4 | **claude** | 5/6 | 4/6 | 75.4 | 17,501 | 174,472 | 6,742 | 198,715 | 90.9% | 8.7 / 0.0 | 310 | **0.1012** / 0.1012 | 0.6075 | 0 |
| 5 | **opencode** | 6/6 | 3/6 | 105.5 | 33,757 | 133,048 | 7,844 | 174,648 | 79.8% | 10.7 / 1.0 | 320 | **0.1129** / 0.1116 | 0.6774 | 0 |

### 坦克大战 `high` vs `low` 对照

| Agent | `high` 耗时(s) | `high` 实测 Effort | `high` 成本 | `low` 耗时(s) | `low` 成本 | 成本降幅 |
| :--- | ---: | :---: | ---: | ---: | ---: | ---: |
| dsh-tui | 180.0 | `none→none` | 0.2121 | 157.0 | 0.1410 | -34% |
| droid | 761.3 | `xhigh→max` | 0.4357 | 147.1 | 0.1741 | -60% |
| omp | 703.8 | `high→high` | 0.2937 | 391.6 | 0.2715 | -8% |
| claude | 957.3 | `high→high` | 0.3226 | 165.9 | 0.2593 | -20% |
| opencode | 823.6 | `high→high` | 0.4581 | 227.7 | 0.2425 | -47% |

### 真机 LÖVE 11.5 验收亮点（35 局中 34/35 真机启动成功）

- **唯一真机崩溃**：`tetris/claude` 在 `main.lua:92` 调用 Lua 5.2+ 的 `table.unpack`，在 LuaJIT 2.1 下报 `nil` 错误。
- **唯一真机空白屏**：`flappy/opencode` 误用 LÖVE 0.10 的 `setColor(222, 216, 149)`，画面全白只剩一个 2px 黑点。
- **中文缺字 `□□`**：`bomberman/opencode`、`flappy/claude`、`breakout/omp`、`tetris/opencode`、`tetris/omp` 裸调中文 `love.graphics.print` 且未加载中文字体。
- **完整结果**：[`results/summary.md`](results/summary.md) · [`results/love_verify.md`](results/love_verify.md) · [`results/report.html`](results/report.html)

---

## 目录结构

```text
├── games/                  # 6 个游戏的统一 prompt.txt 与只读验收脚本 smoke_test.lua
│   ├── bomberman/
│   ├── breakout/
│   ├── flappy/
│   ├── snake/
│   ├── tank/
│   └── tetris/
├── submissions/            # 全部 35 份生成的纯 Lua 游戏源码（conf/game/main.lua）
├── results/                # 去敏后的汇总数据、34 张真机截图与单文件交互式 HTML 报告
└── scripts/
    ├── prepare_configs.example.py  # 无密钥隔离配置生成模板
    ├── verify_submissions.py       # 批量跑 smoke_test + luac + LuaJIT 语法校验
    ├── love_real_verify.py         # 真机 LÖVE 11.5 离屏渲染 30 帧 + 截图 + 静态审计
    ├── build_html_report.py        # 重新生成单文件 results/report.html
    └── play.sh                     # 直接启动任意产物试玩
```

## 快速复现与试玩

```bash
# 1. 试玩任意一局生成结果（需安装 LÖVE 11.5，可用 LOVE_BIN 指定可执行路径）
LOVE_BIN=/path/to/love ./scripts/play.sh tank-low dsh-tui
LOVE_BIN=/path/to/love ./scripts/play.sh bomberman dsh-tui
LOVE_BIN=/path/to/love ./scripts/play.sh flappy omp

# 2. 批量校验 35 份提交的无头逻辑与语法
python3 scripts/verify_submissions.py

# 3. 真机 LÖVE 11.5 离屏渲染 30 帧 + 静态质量审计
LOVE_BIN=/path/to/love python3 scripts/love_real_verify.py

# 4. 重新生成单文件 HTML 可视化报告
python3 scripts/build_html_report.py
```

## 方法论与透明性说明

- **隔离策略**：所有 Agent 均在独立 `git worktree` 中运行，工作区仅含只读 `smoke_test.lua`（`chmod 444` + SHA-256 防篡改），统一禁用联网、MCP、Skill。
- **`omp` 说明**：使用独立 `PI_CODING_AGENT_DIR`（排除自定义 `SYSTEM.md` / MCP / 技能 / 扩展），并通过 `--no-tools --tools read,edit,write,bash,grep,glob,todo` 裁掉 `eval` / LSP / DAP 等非核心工具。
- **`dsh-tui` 说明**：其 `dst run` 适配器暂不接受当前 `dsh 0.4.0-rc.2`，改走同引擎 `dsh --profile headless` + 干净 `--patch` 叠加层（`low` 套件显式配置 `reasoningEffort: "low"`）。
- **`droid` 说明**：`tank-high` 传 `-r high` 但网关日志实测为 `xhigh→max`；`low` 套件的 `flappy` 与 `tank-low` 中有少量 `none` 辅助记录，主请求均为 `low→low`。
- **脱敏说明**：本仓库不包含任何 API Key、私有域名、IP、本机绝对路径、会话 ID 或原始日志。

## License

MIT
