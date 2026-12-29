-- smoke_test.lua (Flappy Bird)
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
    type(state.width) == "number" and state.width >= 320 and
    type(state.height) == "number" and state.height >= 400 and
    type(state.bird) == "table" and
    type(state.bird.x) == "number" and type(state.bird.y) == "number" and
    type(state.bird.vy) == "number" and type(state.bird.radius) == "number" and
    type(state.pipes) == "table" and
    type(state.score) == "number" and state.score == 0 and
    state.game_over == false,
    "初始 state 字段不符合契约"
)

-- 2a. 重力下落
do
    state = Game.new()
    state.pipes = {}
    local y0 = state.bird.y
    step_world(state, Game, 20, 1/60, {})
    check("2a. 重力下落", state.bird.y > y0 and state.bird.vy > 0,
        string.format("无输入20帧后未下落: y0=%.2f -> y=%.2f, vy=%.2f", y0, state.bird.y, state.bird.vy))
end

-- 2b. 跳跃上升
do
    state = Game.new()
    state.pipes = {}
    state.bird.y = state.height * 0.5
    state.bird.vy = 0
    local y_before = state.bird.y
    step_world(state, Game, 1, 1/60, { flap = true })
    local vy_after_flap = state.bird.vy
    step_world(state, Game, 5, 1/60, {})
    check("2b. 跳跃上升", vy_after_flap < 0 and state.bird.y < y_before,
        string.format("flap后未上升: vy=%.2f, y=%.2f->%.2f", vy_after_flap, y_before, state.bird.y))
end

-- 3a. 管道生成与向左滚动
do
    state = Game.new()
    local initial_pipe = nil
    local start_x = nil
    local saw_move = false
    for _ = 1, 240 do
        state.bird.y = state.height * 0.5
        state.bird.vy = 0
        if #state.pipes > 0 then
            if not initial_pipe then
                initial_pipe = state.pipes[1]
                start_x = initial_pipe.x
            elseif initial_pipe.x < start_x then
                saw_move = true
                break
            end
        end
        Game.update(state, 1/60, {})
    end
    check("3a. 管道生成与滚动", initial_pipe ~= nil and saw_move,
        "240帧内未观察到管道生成并向左移动")
end

-- 3b. 通过管道计分
do
    state = Game.new()
    local gap_y = state.height * 0.5
    state.bird.y = gap_y
    state.bird.vy = 0
    state.pipes = {{
        x = state.bird.x + 12,
        width = 52,
        gap_y = gap_y,
        gap_height = 180,
        passed = false,
    }}
    local score0 = state.score
    for _ = 1, 150 do
        state.bird.y = gap_y
        state.bird.vy = 0
        Game.update(state, 1/60, {})
    end
    check("3b. 通过管道计分", state.score > score0,
        string.format("通过管道后分数未增加: %d -> %d", score0, state.score))
end

-- 4a. 撞管触发 Game Over
do
    state = Game.new()
    state.bird.y = state.height * 0.65
    state.bird.vy = 0
    state.pipes = {{
        x = state.bird.x - 10,
        width = 60,
        gap_y = 80,
        gap_height = 100,
        passed = false,
    }}
    step_world(state, Game, 2, 1/60, {})
    check("4a. 撞管触发 Game Over", state.game_over == true,
        "小鸟位于下管道实体内却未触发 game_over")
end

-- 4b. 落底触发 Game Over
do
    state = Game.new()
    state.pipes = {}
    step_world(state, Game, 300, 1/60, {})
    check("4b. 落底触发 Game Over", state.game_over == true,
        "自由落体300帧后未触发 game_over")
end

-- 5. reset 恢复初始状态
do
    Game.reset(state)
    check("5. 重置恢复可玩状态",
        state.game_over == false and state.score == 0 and
        state.bird.y > 0 and state.bird.y < state.height,
        "Game.reset(state) 未正确恢复初始状态")
end

print(string.format("\n=== 全部通过 (%d/%d) ===", passed, total))
os.exit(0)
