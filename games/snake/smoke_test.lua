-- smoke_test.lua (Snake / 贪吃蛇)
-- 运行方式: luajit smoke_test.lua 或 lua smoke_test.lua
-- 只读验收脚本，严禁修改。

math.randomseed(42)

local mock_keys = {}
_G.love = {
    keyboard = { isDown = function(k) return mock_keys[k] == true end },
    timer = { getTime = function() return os.clock() end, getDelta = function() return 1 / 60 end },
    math = { random = math.random },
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

local ok, Game = pcall(require, "game")
check("0a. 模块加载", ok and type(Game) == "table", "无法 require('game'): " .. tostring(Game))
check("0b. 接口完整性",
    type(Game.new) == "function" and
    type(Game.update) == "function" and
    type(Game.reset) == "function",
    "Game 必须暴露 new(), update(state, dt, input), reset(state)"
)

local state = Game.new()
check("1. 初始状态结构",
    type(state) == "table" and
    type(state.cols) == "number" and state.cols >= 12 and
    type(state.rows) == "number" and state.rows >= 12 and
    type(state.tile_size) == "number" and state.tile_size > 0 and
    type(state.snake) == "table" and #state.snake >= 3 and
    type(state.dir) == "string" and
    type(state.food) == "table" and type(state.food.col) == "number" and type(state.food.row) == "number" and
    type(state.score) == "number" and state.score == 0 and
    state.game_over == false,
    "初始 state 字段不符合契约"
)

-- 2a. 定时前进移动
do
    state = Game.new()
    state.snake = { {col=10, row=10}, {col=9, row=10}, {col=8, row=10} }
    state.dir = "right"
    state.food = { col=1, row=1 }
    local c0, r0 = state.snake[1].col, state.snake[1].row
    step_world(state, Game, 120, 1/60, {})
    check("2a. 定时前进移动", state.snake[1].col ~= c0 or state.snake[1].row ~= r0,
        "推进120帧后蛇头未移动")
end

-- 2b. 转向控制
do
    state = Game.new()
    state.snake = { {col=10, row=10}, {col=9, row=10}, {col=8, row=10} }
    state.dir = "right"
    state.food = { col=1, row=1 }
    step_world(state, Game, 1, 1/60, { up = true })
    step_world(state, Game, 60, 1/60, {})
    check("2b. 转向控制", state.snake[1].row < 10,
        string.format("按 up 后未向上移动: row=%d", state.snake[1].row))
end

-- 2c. 禁止180度直接反向
do
    state = Game.new()
    state.snake = { {col=10, row=10}, {col=9, row=10}, {col=8, row=10} }
    state.dir = "right"
    state.food = { col=1, row=1 }
    step_world(state, Game, 1, 1/60, { left = true })
    step_world(state, Game, 30, 1/60, {})
    check("2c. 禁止180度反向", state.game_over == false and state.snake[1].col >= 10,
        string.format("向右行驶时按 left 不应反向撞死: game_over=%s, col=%d",
            tostring(state.game_over), state.snake[1].col))
end

-- 3. 吃食物变长并加分
do
    state = Game.new()
    state.snake = { {col=10, row=10}, {col=9, row=10}, {col=8, row=10} }
    state.dir = "right"
    state.food = { col=11, row=10 }
    local len0 = #state.snake
    step_world(state, Game, 120, 1/60, {})
    check("3. 吃食物变长与计分", #state.snake > len0 and state.score > 0,
        string.format("吃到食物后未变长或未加分: len=%d->%d, score=%d", len0, #state.snake, state.score))
end

-- 4a. 撞墙触发 Game Over
do
    state = Game.new()
    state.snake = { {col=state.cols, row=10}, {col=state.cols-1, row=10}, {col=state.cols-2, row=10} }
    state.dir = "right"
    state.food = { col=1, row=1 }
    step_world(state, Game, 120, 1/60, {})
    check("4a. 撞墙触发 Game Over", state.game_over == true,
        "撞出右边界后未触发 game_over")
end

-- 4b. 撞自身触发 Game Over
do
    state = Game.new()
    state.snake = {
        {col=10, row=10},
        {col=10, row=11},
        {col=11, row=11},
        {col=11, row=10},
        {col=11, row=9},
    }
    state.dir = "right"
    state.food = { col=1, row=1 }
    step_world(state, Game, 120, 1/60, {})
    check("4b. 撞自身触发 Game Over", state.game_over == true,
        "蛇头撞向自身躯干后未触发 game_over")
end

-- 5. reset 恢复初始状态
do
    Game.reset(state)
    check("5. 重置恢复可玩状态",
        state.game_over == false and state.score == 0 and #state.snake >= 3,
        "Game.reset(state) 未正确恢复初始状态")
end

print(string.format("\n=== 全部通过 (%d/%d) ===", passed, total))
os.exit(0)
