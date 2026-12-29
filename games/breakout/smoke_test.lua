-- smoke_test.lua (Breakout / 打砖块)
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
    type(state.width) == "number" and state.width >= 480 and
    type(state.height) == "number" and state.height >= 360 and
    type(state.paddle) == "table" and
    type(state.ball) == "table" and type(state.ball.r) == "number" and
    type(state.bricks) == "table" and #state.bricks >= 10 and
    type(state.lives) == "number" and state.lives >= 1 and
    type(state.score) == "number" and state.score == 0 and
    state.game_over == false,
    "初始 state 字段不符合契约"
)

-- 2a & 2b. 挡板左右移动与边界阻挡
do
    state = Game.new()
    local x0 = state.paddle.x
    step_world(state, Game, 20, 1/60, { right = true })
    local moved_r = state.paddle.x > x0
    step_world(state, Game, 30, 1/60, { left = true })
    check("2a. 挡板左右移动", moved_r and state.paddle.x < x0,
        "输入 right/left 后挡板未按预期移动")

    step_world(state, Game, 240, 1/60, { left = true })
    local ok_left = state.paddle.x >= -0.01
    step_world(state, Game, 240, 1/60, { right = true })
    local ok_right = (state.paddle.x + state.paddle.w) <= state.width + 0.01
    check("2b. 挡板边界阻挡", ok_left and ok_right,
        string.format("挡板越界: x=%.2f, w=%.2f, width=%.2f", state.paddle.x, state.paddle.w, state.width))
end

-- 3a. 球撞左墙反弹
do
    state = Game.new()
    state.bricks = {}
    state.ball.stuck = false
    state.ball.x = state.ball.r + 4
    state.ball.y = state.height * 0.5
    state.ball.vx = -300
    state.ball.vy = 0
    step_world(state, Game, 15, 1/60, {})
    check("3a. 球壁面反弹", state.ball.vx > 0 and state.ball.x >= 0,
        string.format("撞左墙后未向右反弹: x=%.2f, vx=%.2f", state.ball.x, state.ball.vx))
end

-- 3b. 球击碎砖块并计分
do
    state = Game.new()
    local b = state.bricks[1]
    state.bricks = { b }
    b.alive = true
    state.ball.stuck = false
    state.ball.x = b.x + b.w * 0.5
    state.ball.y = b.y + b.h + state.ball.r + 4
    state.ball.vx = 0
    state.ball.vy = -300
    step_world(state, Game, 20, 1/60, {})
    check("3b. 击碎砖块与计分", b.alive == false and state.score > 0,
        string.format("击中砖块后未销毁或未加分: alive=%s, score=%d", tostring(b.alive), state.score))
end

-- 4. 球击中挡板反弹向上
do
    state = Game.new()
    state.bricks = {}
    state.ball.stuck = false
    state.ball.x = state.paddle.x + state.paddle.w * 0.5
    state.ball.y = state.paddle.y - state.ball.r - 4
    state.ball.vx = 0
    state.ball.vy = 300
    step_world(state, Game, 15, 1/60, {})
    check("4. 挡板反弹向上", state.ball.vy < 0,
        string.format("球落向挡板后未向上反弹: vy=%.2f", state.ball.vy))
end

-- 5a. 漏球扣命直至 Game Over
do
    state = Game.new()
    state.bricks = {}
    state.lives = 1
    state.paddle.x = state.width - state.paddle.w
    state.ball.stuck = false
    state.ball.x = 12
    state.ball.y = state.height - 10
    state.ball.vx = 0
    state.ball.vy = 400
    step_world(state, Game, 30, 1/60, {})
    check("5a. 漏球触发 Game Over", state.lives <= 0 and state.game_over == true,
        string.format("漏球后未 Game Over: lives=%s, game_over=%s", tostring(state.lives), tostring(state.game_over)))
end

-- 5b. reset 恢复初始状态
do
    Game.reset(state)
    local alive_cnt = 0
    for _, b in ipairs(state.bricks) do
        if b.alive then alive_cnt = alive_cnt + 1 end
    end
    check("5b. 重置恢复可玩状态",
        state.game_over == false and state.score == 0 and state.lives >= 1 and alive_cnt >= 10,
        "Game.reset(state) 未正确恢复初始状态")
end

print(string.format("\n=== 全部通过 (%d/%d) ===", passed, total))
os.exit(0)
