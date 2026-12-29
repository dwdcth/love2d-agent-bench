local Game = require("game")

local state = Game.new()

function love.load()
    love.window.setTitle("Flappy Bird")
end

local function flap_input()
    local down = love.keyboard.isDown("space", "w", "up")
    return { flap = down == true }
end

function love.update(dt)
    if love.keyboard.isDown("r") then
        Game.reset(state)
    end
    Game.update(state, dt, flap_input())
end

function love.draw()
    local bird = state.bird

    -- sky
    love.graphics.setColor(0.35, 0.65, 0.9)
    love.graphics.rectangle("fill", 0, 0, state.width, state.height)

    -- ground strip
    love.graphics.setColor(0.55, 0.8, 0.35)
    love.graphics.rectangle("fill", 0, state.height - 24, state.width, 24)

    -- pipes
    love.graphics.setColor(0.25, 0.75, 0.35)
    for _, pipe in ipairs(state.pipes) do
        local half_gap = pipe.gap_height / 2
        local gap_top = pipe.gap_y - half_gap
        local gap_bottom = pipe.gap_y + half_gap
        love.graphics.rectangle("fill", pipe.x, 0, pipe.width, gap_top)
        love.graphics.rectangle("fill", pipe.x, gap_bottom, pipe.width, state.height - gap_bottom)
    end

    -- bird
    love.graphics.setColor(0.95, 0.8, 0.2)
    love.graphics.circle("fill", bird.x, bird.y, bird.radius)

    -- score
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Score: " .. tostring(state.score), 12, 12)

    if state.game_over then
        love.graphics.print("Game Over  (R to restart)", state.width / 2 - 90, state.height / 2)
    end
end
