-- main.lua: LÖVE callbacks, input and drawing only.
local Game = require("game")

local state

function love.load()
    state = Game.new()
end

local function input()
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
    Game.update(state, dt, input())
end

function love.draw()
    local p = state.paddle
    local b = state.ball

    love.graphics.setColor(0.1, 0.1, 0.15)
    love.graphics.rectangle("fill", 0, 0, state.width, state.height)

    -- bricks
    for i = 1, #state.bricks do
        local br = state.bricks[i]
        if br.alive then
            local row = math.floor((br.y - 60) / 24)
            love.graphics.setColor(0.2, 0.6 + 0.1 * row, 0.9 - 0.15 * row)
            love.graphics.rectangle("fill", br.x, br.y, br.w, br.h)
        end
    end

    -- paddle
    love.graphics.setColor(1, 1, 1)
    love.graphics.rectangle("fill", p.x, p.y, p.w, p.h)

    -- ball
    love.graphics.setColor(1, 0.8, 0.3)
    love.graphics.circle("fill", b.x, b.y, b.r)

    -- HUD
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(string.format("Score: %d   Lives: %d", state.score, state.lives), 10, 6)
    if b.stuck then
        love.graphics.print("Press SPACE to launch", state.width / 2 - 90, state.height / 2)
    end
    if state.game_over then
        love.graphics.print(state.you_win and "YOU WIN!" or "GAME OVER", state.width / 2 - 60, state.height / 2)
        love.graphics.print("Press R to restart", state.width / 2 - 70, state.height / 2 + 20)
    end
end
