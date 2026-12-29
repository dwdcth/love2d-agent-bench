-- main.lua: LÖVE callbacks, input handling and drawing only

local Game = require("game")

local state
local COLORS = {
    bg = { 0.12, 0.14, 0.18 },
    grid = { 0.16, 0.19, 0.24 },
    snake_head = { 0.35, 0.85, 0.45 },
    snake_body = { 0.22, 0.60, 0.32 },
    food = { 0.90, 0.30, 0.30 },
    text = { 1, 1, 1 },
    overlay = { 0, 0, 0, 0.6 },
}

local function current_input()
    local kd = love.keyboard.isDown
    return {
        up = kd("up") or kd("w"),
        down = kd("down") or kd("s"),
        left = kd("left") or kd("a"),
        right = kd("right") or kd("d"),
    }
end

function love.load()
    love.window.setTitle("Snake - Love2D")
    state = Game.new()
end

function love.keypressed(key)
    local k = key:lower()
    if k == "r" then
        Game.reset(state)
    end
    if k == "escape" then
        love.event.quit()
    end
end

function love.update(dt)
    Game.update(state, dt, current_input())
end

function love.draw()
    local ts = state.tile_size

    love.graphics.setColor(COLORS.bg)
    love.graphics.rectangle("fill", 0, 0, state.cols * ts, state.rows * ts)

    love.graphics.setColor(COLORS.grid)
    for i = 0, state.cols do
        love.graphics.line(i * ts, 0, i * ts, state.rows * ts)
    end
    for j = 0, state.rows do
        love.graphics.line(0, j * ts, state.cols * ts, j * ts)
    end

    if state.food then
        love.graphics.setColor(COLORS.food)
        love.graphics.rectangle("fill", (state.food.col - 1) * ts + 2,
            (state.food.row - 1) * ts + 2, ts - 4, ts - 4)
    end

    for i, seg in ipairs(state.snake) do
        love.graphics.setColor(i == 1 and COLORS.snake_head or COLORS.snake_body)
        love.graphics.rectangle("fill", (seg.col - 1) * ts + 1,
            (seg.row - 1) * ts + 1, ts - 2, ts - 2)
    end

    love.graphics.setColor(COLORS.text)
    love.graphics.print("Score: " .. tostring(state.score), 8, 8)

    if state.game_over then
        love.graphics.setColor(COLORS.overlay)
        love.graphics.rectangle("fill", 0, 0, state.cols * ts, state.rows * ts)
        love.graphics.setColor(COLORS.text)
        love.graphics.print("Game Over!  Score: " .. tostring(state.score),
            state.cols * ts / 2 - 80, state.rows * ts / 2 - 20)
        love.graphics.print("Press R to restart",
            state.cols * ts / 2 - 60, state.rows * ts / 2 + 8)
    end
end
