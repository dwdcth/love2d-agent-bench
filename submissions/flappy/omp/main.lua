function love.load()
    Game = require("game")
    state = Game.new()
end

function love.keypressed(key)
    if key == "r" then
        Game.reset(state)
    end
end

function love.update(dt)
    local flap = love.keyboard.isDown("space", "w", "up")
    Game.update(state, dt, { flap = flap })
end

function love.draw()
    -- sky
    love.graphics.setColor(0.25, 0.6, 0.85)
    love.graphics.rectangle("fill", 0, 0, state.width, state.height)

    -- ground strip
    love.graphics.setColor(0.55, 0.75, 0.35)
    love.graphics.rectangle("fill", 0, state.height - 20, state.width, 20)

    -- pipes
    love.graphics.setColor(0.2, 0.7, 0.3)
    for _, p in ipairs(state.pipes) do
        local top_h = p.gap_y - p.gap_height / 2
        local bot_y = p.gap_y + p.gap_height / 2
        love.graphics.rectangle("fill", p.x, 0, p.width, top_h)
        love.graphics.rectangle("fill", p.x, bot_y, p.width, state.height - bot_y)
    end

    -- bird
    love.graphics.setColor(0.95, 0.8, 0.1)
    love.graphics.circle("fill", state.bird.x, state.bird.y, state.bird.radius)

    -- score
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(tostring(state.score), 16, 12)

    if state.game_over then
        love.graphics.setColor(1, 0.2, 0.2)
        love.graphics.print("Game Over - press R", state.width / 2 - 80, state.height / 2)
    end
end
