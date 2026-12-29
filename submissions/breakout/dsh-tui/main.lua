-- main.lua: LÖVE callbacks, input, drawing only
local Game = require("game")

local state

local function currentInput()
    local lk = love.keyboard.isDown
    return {
        left = lk("left") or lk("a"),
        right = lk("right") or lk("d"),
        launch = lk("space"),
    }
end

local function newGame()
    state = Game.new()
end

function love.load()
    newGame()
end

function love.keypressed(key)
    if key == "r" then
        newGame()
    elseif key == "space" then
        -- immediate launch for responsiveness; update also handles it
        Game.update(state, 0, { launch = true })
    elseif key == "escape" then
        love.event.quit()
    end
end

function love.update(dt)
    if state then
        Game.update(state, dt, currentInput())
    end
end

function love.draw()
    if not state then return end

    -- background
    love.graphics.clear(0.08, 0.09, 0.12)

    -- bricks: color varies by row
    for _, b in ipairs(state.bricks) do
        if b.alive then
            local row = math.floor((b.y - 40) / (b.h + 4) + 0.5)
            love.graphics.setColor(0.2 + 0.15 * row, 0.6 - 0.08 * row, 0.8, 1)
            love.graphics.rectangle("fill", b.x, b.y, b.w, b.h)
        end
    end

    -- paddle
    love.graphics.setColor(1, 1, 1)
    love.graphics.rectangle("fill", state.paddle.x, state.paddle.y,
                            state.paddle.w, state.paddle.h)

    -- ball
    love.graphics.setColor(1, 0.85, 0.3)
    love.graphics.circle("fill", state.ball.x, state.ball.y, state.ball.r)

    -- HUD
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(string.format("Score: %d   Lives: %d",
        state.score, state.lives), 10, 10)

    if state.ball.stuck and not state.game_over then
        love.graphics.print("Space: launch   R: restart", 10, 26)
    end

    if state.won or state.game_over then
        love.graphics.print(state.won and "You Win! (R to restart)" or "Game Over (R to restart)",
            state.width / 2 - 100, state.height / 2)
    end
end
