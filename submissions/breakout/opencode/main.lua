-- main.lua: LÖVE 回调、输入与绘制
local Game = require("game")

local state

local function read_input()
    local kd = love.keyboard.isDown
    return {
        left = kd("left") or kd("a"),
        right = kd("right") or kd("d"),
        launch = kd("space"),
    }
end

function love.load()
    love.window.setMode(640, 480)
    state = Game.new()
end

function love.update(dt)
    if love.keyboard.isDown("r") then
        Game.reset(state)
        return
    end
    Game.update(state, math.min(dt, 1 / 30), read_input())
end

local ROW_COLORS = {
    { 0.95, 0.35, 0.35 }, { 0.95, 0.65, 0.30 }, { 0.95, 0.90, 0.35 },
    { 0.45, 0.85, 0.40 }, { 0.40, 0.65, 0.95 },
}

function love.draw()
    -- 背景
    love.graphics.clear(0.08, 0.09, 0.13)

    -- 砖块
    for _, b in ipairs(state.bricks) do
        if b.alive then
            local c = ROW_COLORS[((b.row - 1) % #ROW_COLORS) + 1]
            love.graphics.setColor(c[1], c[2], c[3])
            love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 3, 3)
            love.graphics.setColor(0.1, 0.1, 0.1, 0.5)
            love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 3, 3)
        end
    end

    -- 挡板
    local p = state.paddle
    love.graphics.setColor(0.85, 0.85, 0.9)
    love.graphics.rectangle("fill", p.x, p.y, p.w, p.h, 4, 4)

    -- 球
    local ball = state.ball
    love.graphics.setColor(1, 1, 1)
    love.graphics.circle("fill", ball.x, ball.y, ball.r)

    -- HUD
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(string.format("Score: %d    Lives: %d", state.score, state.lives), 10, 8)

    if state.game_over then
        local msg = state.won and "You Win!  (R to restart)" or "Game Over  (R to restart)"
        love.graphics.print(msg, state.width / 2 - 80, state.height / 2 - 10)
    elseif ball.stuck then
        love.graphics.print("Press SPACE to launch", state.width / 2 - 80, state.height / 2 + 20)
    end
end