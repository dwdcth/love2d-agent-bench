-- smoke_test.lua
-- 运行方式: luajit smoke_test.lua 或 lua smoke_test.lua
-- 只读验收脚本，严禁修改。

math.randomseed(42)

-- 1. 注入最小 LÖVE 假环境，防止无头运行时因偶发 API 引用直接崩掉，同时拦截违规渲染调用
local mock_keys = {}
_G.love = {
    keyboard = {
        isDown = function(k) return mock_keys[k] == true end
    },
    timer = {
        getTime = function() return os.clock() end,
        getDelta = function() return 1 / 60 end
    },
    math = {
        random = math.random
    },
    graphics = setmetatable({}, {
        __index = function(_, k)
            error("架构违规: game.lua 必须是纯逻辑模块，禁止调用 love.graphics." .. tostring(k))
        end
    })
}

-- 简易断言辅助
local passed, total = 0, 0
local function check(name, cond, msg)
    total = total + 1
    if not cond then
        io.stderr:write(string.format("[FAIL] %s: %s\n", name, msg or "assertion failed"))
        os.exit(1)
    end
    passed = passed + 1
    print(string.format("[PASS] %s", name))
end

local function step_world(state, Game, frames, dt, input)
    dt = dt or (1 / 60)
    for _ = 1, frames do
        Game.update(state, dt, input or {})
    end
end

-- 2. 加载模块
local ok, Game = pcall(require, "game")
check("0. 模块加载", ok and type(Game) == "table", "无法 require('game') 或返回值不是 table: " .. tostring(Game))
check("0. 接口完整性",
    type(Game.new) == "function" and
    type(Game.update) == "function" and
    type(Game.reset) == "function",
    "Game 必须暴露 new(), update(state, dt, input), reset(state)"
)

-- 3. 用例 1：初始化状态检查
local state = Game.new()
check("1. 初始状态结构",
    type(state) == "table" and
    type(state.player) == "table" and
    type(state.enemies) == "table" and #state.enemies >= 2 and
    type(state.bullets) == "table" and
    type(state.base) == "table" and state.base.alive == true and
    state.game_over == false and
    type(state.score) == "number",
    "初始 state 字段不符合契约 (需包含 player, >=2 enemies, bullets, base.alive, score, game_over)"
)

local tile_size = state.tile_size or 32

-- 4. 用例 2：玩家移动与边界/墙体阻挡
do
    -- 把敌人清空，避免干扰移动测试
    state.enemies = {}
    local x0, y0 = state.player.x, state.player.y

    -- 向上或向左尝试移动（若贴墙则换反方向测可移动性）
    step_world(state, Game, 10, 1/60, { up = true })
    local moved_up = (state.player.y < y0)
    if not moved_up then
        step_world(state, Game, 10, 1/60, { down = true })
    end
    local moved_v = (state.player.y ~= y0)

    local x1 = state.player.x
    step_world(state, Game, 10, 1/60, { right = true })
    if state.player.x == x1 then
        step_world(state, Game, 10, 1/60, { left = true })
    end
    local moved_h = (state.player.x ~= x1)

    check("2a. 玩家基础移动", moved_v or moved_h, "输入方向后玩家坐标未变化")

    -- 持续朝左移动 300 帧，验证不会跑出地图左边界 (< 0)
    step_world(state, Game, 300, 1/60, { left = true })
    check("2b. 地图边界阻挡", state.player.x >= 0 and state.player.y >= 0,
        string.format("玩家越过左上边界: (%.2f, %.2f)", state.player.x, state.player.y))
end

-- 5. 用例 3：开火、破坏砖墙 (tile=1) 与钢墙不可破坏 (tile=2)
do
    state = Game.new()
    state.enemies = {}
    state.bullets = {}

    assert(type(Game.set_tile) == "function" and type(Game.get_tile) == "function",
        "需要提供 Game.get_tile(state, col, row) 与 Game.set_tile(state, col, row, val)")

    -- 将玩家放到网格 (4, 6) 中心并朝上 ('up')，在 (4, 5) 放砖墙 (1)
    Game.set_tile(state, 4, 6, 0)
    Game.set_tile(state, 4, 5, 1) -- 1 = brick
    state.player.x = (4 - 0.5) * tile_size
    state.player.y = (6 - 0.5) * tile_size
    state.player.dir = "up"

    step_world(state, Game, 1, 1/60, { fire = true })
    check("3a. 发射子弹", #state.bullets >= 1, "按下 fire 后未生成子弹")

    step_world(state, Game, 45, 1/60, {})
    check("3b. 子弹摧毁砖墙", Game.get_tile(state, 4, 5) == 0, "子弹命中砖墙(1)后未将其清除为空地(0)")

    -- 在 (4, 5) 放钢墙 (2)，再次开火（推进足够时间重置冷却）
    Game.set_tile(state, 4, 5, 2) -- 2 = steel
    step_world(state, Game, 60, 1/60, {}) -- 冷却恢复
    step_world(state, Game, 1, 1/60, { fire = true })
    step_world(state, Game, 45, 1/60, {})
    check("3c. 钢墙不可破坏", Game.get_tile(state, 4, 5) == 2, "钢墙(2)不应被普通子弹摧毁")
end

-- 6. 用例 4：子弹击中敌方坦克 -> 敌人减少且得分增加
do
    state = Game.new()
    state.bullets = {}
    Game.set_tile(state, 5, 6, 0)
    Game.set_tile(state, 5, 5, 0)

    state.player.x = (5 - 0.5) * tile_size
    state.player.y = (6 - 0.5) * tile_size
    state.player.dir = "up"

    -- 只留 1 个静止靶子敌人在正上方一格（避免随机对射抵消子弹）
    local target = state.enemies[1]
    target.x = (5 - 0.5) * tile_size
    target.y = (5 - 0.5) * tile_size
    target.dir = "right"
    target.vx, target.vy, target.speed = 0, 0, 0
    target.fire_cooldown = 999
    state.enemies = { target }

    local score_before = state.score
    step_world(state, Game, 1, 1/60, { fire = true })
    step_world(state, Game, 40, 1/60, {})

    check("4. 击杀敌人与计分",
        #state.enemies == 0 and state.score > score_before,
        string.format("敌人剩余=%d, 分数变化=%d->%d", #state.enemies, score_before, state.score)
    )
end

-- 7. 用例 5：基地被毁 -> Game Over，以及 reset 恢复
do
    state = Game.new()
    state.enemies = {}
    state.bullets = {}

    local bx, by = state.base.x, state.base.y
    local bcol = math.floor(bx / tile_size) + 1
    local brow = math.floor(by / tile_size) + 1
    if brow > 1 then
        Game.set_tile(state, bcol, brow - 1, 0)
        state.enemies = {{
            x = bx,
            y = by - tile_size,
            dir = "down",
            speed = 0,
            fire_cooldown = 0
        }}
    end

    -- 推进 1 帧；若敌方 AI 未恰好开火，兜底由玩家朝基地开火
    step_world(state, Game, 1, 1/60, {})
    if state.base.alive then
        state.player.x = bx
        state.player.y = by - tile_size
        state.player.dir = "down"
        step_world(state, Game, 60, 1/60, {})
        step_world(state, Game, 1, 1/60, { fire = true })
        step_world(state, Game, 45, 1/60, {})
    end

    check("5a. 基地被毁触发 Game Over",
        state.base.alive == false and state.game_over == true,
        "基地被子弹命中后未触发 base.alive=false 与 state.game_over=true"
    )

    Game.reset(state)
    check("5b. 重置恢复可玩状态",
        state.game_over == false and state.base.alive == true and #state.enemies >= 2,
        "Game.reset(state) 未正确恢复初始状态"
    )
end

print(string.format("\n=== 全部通过 (%d/%d) ===", passed, total))
os.exit(0)
