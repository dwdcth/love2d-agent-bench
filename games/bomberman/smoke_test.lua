-- smoke_test.lua (Bomberman / 炸弹人)
-- 运行方式: luajit smoke_test.lua 或 lua smoke_test.lua
-- 只读验收脚本，严禁修改。

math.randomseed(42)

-- 1. 注入最小 LÖVE 假环境，同时拦截 game.lua 对 love.graphics 的违规调用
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

local function center(tile_size, col, row)
    return (col - 0.5) * tile_size, (row - 0.5) * tile_size
end

-- 2. 加载与接口校验
local ok, Game = pcall(require, "game")
check("0. 模块加载", ok and type(Game) == "table", "无法 require('game') 或返回值不是 table: " .. tostring(Game))
check("0. 接口完整性",
    type(Game.new) == "function" and
    type(Game.update) == "function" and
    type(Game.reset) == "function" and
    type(Game.get_tile) == "function" and
    type(Game.set_tile) == "function",
    "Game 必须暴露 new(), update(state, dt, input), reset(state), get_tile(state, col, row), set_tile(state, col, row, val)"
)

-- 3. 用例 1：初始状态结构
local state = Game.new()
check("1. 初始状态结构",
    type(state) == "table" and
    type(state.cols) == "number" and state.cols >= 11 and
    type(state.rows) == "number" and state.rows >= 9 and
    type(state.tile_size) == "number" and state.tile_size > 0 and
    type(state.player) == "table" and type(state.player.hp) == "number" and state.player.hp >= 1 and
    type(state.enemies) == "table" and #state.enemies >= 2 and
    type(state.bombs) == "table" and
    type(state.explosions) == "table" and
    state.game_over == false and
    type(state.score) == "number" and state.score == 0,
    "初始 state 字段不符合契约 (需包含 cols, rows, tile_size, player.hp, >=2 enemies, bombs, explosions, score=0, game_over=false)"
)

local ts = state.tile_size or 40

-- 4. 用例 2：玩家移动与边界/硬墙阻挡
do
    state = Game.new()
    state.enemies = {}
    Game.set_tile(state, 2, 2, 0)
    Game.set_tile(state, 3, 2, 0)
    Game.set_tile(state, 2, 3, 0)
    Game.set_tile(state, 1, 2, 1) -- 左边界硬墙
    state.player.x, state.player.y = center(ts, 2, 2)

    local x0, y0 = state.player.x, state.player.y
    step_world(state, Game, 15, 1/60, { right = true })
    local moved_right = (state.player.x > x0)
    step_world(state, Game, 15, 1/60, { down = true })
    local moved_down = (state.player.y > y0)
    check("2a. 玩家基础移动", moved_right or moved_down, "输入方向后玩家坐标未变化")

    -- 复位至 (2,2) 并持续向左撞向第 1 列硬墙
    state.player.x, state.player.y = center(ts, 2, 2)
    step_world(state, Game, 240, 1/60, { left = true })
    check("2b. 硬墙与边界阻挡", state.player.x >= ts,
        string.format("玩家穿过第 1 列硬墙/左边界: x=%.2f (tile_size=%.1f)", state.player.x, ts))
end

-- 5. 用例 3：放置炸弹、引爆摧毁软墙 (2)、硬墙 (1) 不可破坏
do
    state = Game.new()
    state.enemies = {}
    state.bombs = {}
    state.explosions = {}
    Game.set_tile(state, 2, 2, 0)
    Game.set_tile(state, 1, 2, 1) -- 1 = 硬墙
    Game.set_tile(state, 3, 2, 2) -- 2 = 软墙（可破坏）
    Game.set_tile(state, state.cols - 1, state.rows - 1, 0)
    state.player.x, state.player.y = center(ts, 2, 2)

    step_world(state, Game, 1, 1/60, { bomb = true })
    check("3a. 放置炸弹", #state.bombs >= 1, "按下 bomb 后未生成炸弹")

    -- 把玩家移到安全角落，等待炸弹引爆（4s = 240 帧）
    state.player.x, state.player.y = center(ts, state.cols - 1, state.rows - 1)
    step_world(state, Game, 240, 1/60, {})

    check("3b. 炸弹炸毁软墙", Game.get_tile(state, 3, 2) == 0,
        "炸弹引爆后软墙(2)未被清除为空地(0)")
    check("3c. 硬墙不可炸毁", Game.get_tile(state, 1, 2) == 1,
        "硬墙(1)不应被炸弹摧毁")
end

-- 6. 用例 4：爆炸消灭敌人并计分
do
    state = Game.new()
    state.bombs = {}
    state.explosions = {}
    Game.set_tile(state, 2, 2, 0)
    Game.set_tile(state, 3, 2, 0)
    Game.set_tile(state, state.cols - 1, state.rows - 1, 0)

    state.player.x, state.player.y = center(ts, 2, 2)
    local target = state.enemies[1]
    target.x, target.y = center(ts, 3, 2)
    target.dir = "right"
    target.speed = 0
    state.enemies = { target }

    local score_before = state.score
    step_world(state, Game, 1, 1/60, { bomb = true })
    -- 移开玩家避免自伤干扰
    state.player.x, state.player.y = center(ts, state.cols - 1, state.rows - 1)
    step_world(state, Game, 240, 1/60, {})

    check("4. 爆炸消灭敌人与计分",
        #state.enemies == 0 and state.score > score_before,
        string.format("敌人剩余=%d, 分数变化=%d->%d", #state.enemies, score_before, state.score))
end

-- 7. 用例 5：玩家被爆炸伤害 -> Game Over，以及 reset 恢复
do
    state = Game.new()
    state.enemies = {}
    state.bombs = {}
    state.explosions = {}
    Game.set_tile(state, 2, 2, 0)
    state.player.x, state.player.y = center(ts, 2, 2)
    state.player.hp = 1

    step_world(state, Game, 1, 1/60, { bomb = true })
    step_world(state, Game, 240, 1/60, {})

    check("5a. 爆炸伤及玩家触发 Game Over",
        state.player.hp <= 0 and state.game_over == true,
        string.format("玩家未因爆炸阵亡: hp=%s, game_over=%s", tostring(state.player.hp), tostring(state.game_over)))

    Game.reset(state)
    check("5b. 重置恢复可玩状态",
        state.game_over == false and state.player.hp >= 1 and #state.enemies >= 2 and #state.bombs == 0,
        "Game.reset(state) 未正确恢复初始状态")
end

print(string.format("\n=== 全部通过 (%d/%d) ===", passed, total))
os.exit(0)
