-- main.lua: LÖVE 回调、输入与绘制
local Game = require("game")

local state
local brickColors = {
    { 0.9, 0.3, 0.3 }, { 0.9, 0.6, 0.2 }, { 0.3, 0.8, 0.3 },
    { 0.3, 0.5, 0.9 }, { 0.8, 0.4, 0.8 },
}

function love.load()
    math.randomseed(os.time())
    state = Game.new()
end

local function read_input()
    local kd = love.keyboard.isDown
    return {
        left = kd("left") or kd("a"),
        right = kd("right") or kd("d"),
        launch = kd("space"),
    }
end

function love.update(dt)
    if love.keyboard.isDown("r") then
        Game.reset(state)
        return
    end
    Game.update(state, dt, read_input())
end

function love.draw()
    local g = love.graphics
    g.setBackgroundColor(0.08, 0.08, 0.12)

    -- 砖块
    for i, b in ipairs(state.bricks) do
        if b.alive then
            g.setColor(brickColors[((i - 1) % #brickColors) + 1])
            g.rectangle("fill", b.x, b.y, b.w, b.h)
        end
    end

    -- 挡板
    g.setColor(0.9, 0.9, 0.95)
    g.rectangle("fill", state.paddle.x, state.paddle.y, state.paddle.w, state.paddle.h)

    -- 球
    if not state.game_over then
        g.setColor(1, 1, 1)
        g.circle("fill", state.ball.x, state.ball.y, state.ball.r)
    end

    -- HUD
    g.setColor(1, 1, 1)
    g.print(string.format("Score: %d   Lives: %d", state.score, state.lives), 10, 10)
    if state.game_over then
        local msg = state.won and "You Win! Press R to restart" or "Game Over! Press R to restart"
        g.print(msg, state.width / 2 - 90, state.height / 2)
    elseif state.ball.stuck then
        g.print("Press Space to launch", state.width / 2 - 80, state.height / 2)
    end
end